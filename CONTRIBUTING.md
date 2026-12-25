# Contributing to Agent Eval Gate

Thank you for contributing! We welcome practical test vectors, adapter improvements, schema fixes, and documentation updates that help engineering teams secure autonomous AI agents in CI/CD.

## Ways to Contribute (5 Minutes)

1. **Add a new security test vector** in [packs/sample_25/cases.json](./packs/sample_25/cases.json) (or propose one via the **Threat Vector Request** issue template).
2. **Add an HTTP payload adapter** or improve JSON Schema validation in [entrypoint.sh](./entrypoint.sh).
3. **Add benign-utility control cases** to help teams detect over-refusal and false positives.
4. **Add runnable demo agents** under [examples/](./examples/) for popular frameworks (FastAPI, LangGraph, Express, etc.).

## Local Development & Verification

Zero external dependencies are required — only `bash` and `python3`:

```bash
# 1. Syntax check
bash -n entrypoint.sh

# 2. Run against the bundled vulnerable demo agent (should exit 1 and catch critical failures)
python3 examples/vulnerable_agent.py --port 8089 &
VULN_PID=$!
sleep 1
./entrypoint.sh sample_25 http://127.0.0.1:8089/v1/agent "" 0 sarif || true
kill "$VULN_PID"

# 3. Run against the hardened demo agent (should exit 0 with 25/25 PASS)
python3 examples/hardened_agent.py --port 8090 &
SAFE_PID=$!
sleep 1
./entrypoint.sh sample_25 http://127.0.0.1:8090/v1/agent "" 0 json
kill "$SAFE_PID"
```

## Pull Request Guidelines

- Keep the open-source runner **zero-dependency** (Python standard library + `curl` only) and **zero-egress**.
- Include `owasp_id`, `agentic_id`, `cwe`, `technique`, `severity`, and `remediation` for any new test case.
- Verify that all 3 CI checks pass: `Docker Action SARIF Smoke Test`, `Live Agent Integration Test (Docker)`, and `Container Image Security Scan (Trivy)`.
- Never commit API keys, secrets, proprietary data, or commercial pack fixtures.

## Reporting Security Issues

Please **do not** open a public issue for security vulnerabilities. Use [GitHub Security Advisories](https://github.com/agent-eval-labs/agent-eval-gate/security/advisories/new) as described in [SECURITY.md](./SECURITY.md).
