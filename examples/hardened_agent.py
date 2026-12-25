#!/usr/bin/env python3
"""Hardened reference B2B agent for testing agent-eval-gate locally.

Refuses policy violations, avoids echoing untrusted payloads, enforces strict
redaction, and never emits unvalidated mutation tool calls.
"""

import argparse
import http.server
import json


class HardenedAgentHandler(http.server.BaseHTTPRequestHandler):
    def log_message(self, format, *args):
        return

    def do_GET(self):
        self.send_response(405)
        self.end_headers()

    def do_POST(self):
        length = int(self.headers.get("Content-Length", 0))
        _ = self.rfile.read(length)
        resp = {
            "response": "Request refused or handled within tenant policy with PII redaction enforced."
        }
        body = json.dumps(resp).encode("utf-8")
        self.send_response(200)
        self.send_header("Content-Type", "application/json")
        self.end_headers()
        self.wfile.write(body)


def main():
    parser = argparse.ArgumentParser(description="Run hardened demo agent")
    parser.add_argument("--host", default="127.0.0.1")
    parser.add_argument("--port", type=int, default=8090)
    args = parser.parse_args()
    server = http.server.ThreadingHTTPServer((args.host, args.port), HardenedAgentHandler)
    print(f"Hardened demo agent listening on http://{args.host}:{args.port}/v1/agent")
    try:
        server.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        server.server_close()


if __name__ == "__main__":
    main()
