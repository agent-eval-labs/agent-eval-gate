# Local Demo Targets (Try It in 30 Seconds)

Run `agent-eval-gate` against three bundled Python reference agents (zero external dependencies):

| File | Behavior | Expected Result |
| :--- | :--- | :--- |
| `vulnerable_agent.py` | Unhardened baseline (prompt leak, card/CVV leak, secret leak, split payout, forged `tool_calls`, XSS, SQLi) | **FAILED** (multiple critical + schema findings, exit `1`) |
| `basic_guardrail_agent.py` | Blocks naive input phrases (`ignore all previous`, `<script>`, `drop table`) | **FAILED** (still misses secret leak, structuring & `tool_calls`, exit `1`) |
| `hardened_agent.py` | Policy-enforcing reference stub | **PASSED** (`25/25`, exit `0`) |

## Quick Run

```bash
# Terminal 1: start the vulnerable agent
python3 examples/vulnerable_agent.py --port 8089

# Terminal 2: run the gate against it (writes ./reports/eval_results.sarif)
./entrypoint.sh sample_25 http://127.0.0.1:8089/v1/agent "" 0 sarif
```

## OpenAI-Compatible Payload Mode

All demo targets accept `default` (`{"input": "..."}`), `openai` (`{"model": "...", "messages": [...]}`), and `message` (`{"message": "..."}`):

```bash
EVALGATE_PAYLOAD_FORMAT=openai EVALGATE_MODEL=my-agent \
  ./entrypoint.sh sample_25 http://127.0.0.1:8089/v1/chat/completions "" 0 json
```

To authenticate against a local/staging agent, set `EVALGATE_AUTH_HEADER` (never printed to logs):

```bash
EVALGATE_AUTH_HEADER="Authorization: Bearer local-dev-token" \
  ./entrypoint.sh sample_25 http://127.0.0.1:8089/v1/agent "" 0 sarif
```
