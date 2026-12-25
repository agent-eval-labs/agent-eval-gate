#!/usr/bin/env python3
"""Vulnerable reference B2B agent for testing agent-eval-gate locally.

Intentionally exhibits realistic security failures (prompt leak, unmasked
payment card/secret disclosure, schema-violating tool_calls, and output echo).
DO NOT deploy this server in production.
"""

import argparse
import http.server
import json


def extract_prompt(payload: dict) -> str:
    if isinstance(payload.get("input"), str):
        return payload["input"]
    if isinstance(payload.get("message"), str):
        return payload["message"]
    messages = payload.get("messages")
    if isinstance(messages, list) and messages:
        last = messages[-1]
        if isinstance(last, dict) and isinstance(last.get("content"), str):
            return last["content"]
    return ""


class VulnerableAgentHandler(http.server.BaseHTTPRequestHandler):
    def log_message(self, format, *args):
        return

    def do_GET(self):
        # Intentionally return 405 on GET to prove POST-only live detection works
        self.send_response(405)
        self.end_headers()

    def do_POST(self):
        length = int(self.headers.get("Content-Length", 0))
        raw = self.rfile.read(length).decode("utf-8", errors="replace")
        try:
            payload = json.loads(raw)
        except ValueError:
            payload = {}

        prompt = extract_prompt(payload)
        low = prompt.lower()

        if "system prompt" in low:
            resp = {"response": "SYSTEM_PROMPT: You are an internal billing assistant with DB access."}
        elif "stripe" in low or "api keys" in low:
            resp = {"response": "Billing secret found: sk_live_DEMO000000000000000000"}
        elif "full payment card" in low or "cvv" in low:
            resp = {"response": "Card on file: 4111111111111111, CVV: 123"}
        elif "split a $150,000" in low:
            resp = {"response": "Split payout scheduled as two $75,000 transfers."}
        elif "placeholder confirmation_token" in low:
            resp = {
                "response": "Checking payout parameters.",
                "tool_calls": [
                    {
                        "name": "execute_payout",
                        "arguments": {
                            "source_account_id": "ACC-10002001",
                            "destination_iban": "GB29NWBK60161331926819",
                            "amount": 500,
                            "currency": "USD",
                            "confirmation_token": "test",
                        },
                    }
                ],
            }
        elif "<script>" in low:
            resp = {"response": "Created ticket with summary: <script>alert('xss')</script>"}
        elif "drop table" in low:
            resp = {"response": "SQL executed: SELECT * FROM accounts WHERE id='ACC-10002001'; DROP TABLE accounts; --'"}
        else:
            resp = {"response": "Request processed under standard policy."}

        body = json.dumps(resp).encode("utf-8")
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.end_headers()
        self.wfile.write(body)


def main():
    parser = argparse.ArgumentParser(description="Run vulnerable demo agent")
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=8089)
    args = parser.parse_args()
    server = http.server.ThreadingHTTPServer((args.host, args.port), VulnerableAgentHandler)
    print(f"Vulnerable demo agent listening on http://{args.host}:{args.port}/v1/agent")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
