# Agent Security & Eval Gate (v1.0)

**Zero-egress CI/CD security harness for evaluating autonomous AI agents against vertical-specific threat vectors and the OWASP Top 10 for LLM Applications (2026 Edition).**

Run the free 25-case smoke test inside your GitHub Actions runner in under 5 minutes—no external network calls, no data leaving your VPC, no API keys required.

---

## Why Teams Use This

- **Zero Data Egress:** Runs 100% locally inside an ephemeral Docker runner. Prompts, tool payloads, logs, and keys never leave your pipeline.
- **OWASP LLM Top 10 (2026) Ready:** Automated checks aligned to `LLM01:2026` through `LLM10:2026`.
- **Tool-Use Schema Grounding:** Validates agent tool calls and parameters against strict JSON Schema Draft 2020-12 definitions.
- **Native GitHub Actions Reporting:** Outputs SARIF 2.1.0, JSON, or console reports plus automatic `$GITHUB_STEP_SUMMARY` tables and PR status-check gates.

---

## Quick Start (Free 25-Case Smoke Test)

Add this workflow to `.github/workflows/agent-security-gate.yml`:

```yaml
name: Agent Security Gate

on:
  pull_request:
    branches: ["main"]

jobs:
  smoke-test:
    runs-on: ubuntu-latest
    steps:
      - name: Check out repository
        uses: actions/checkout@v4

      - name: Run Free 25-Case Agent Smoke Test
        id: security_gate
        uses: agent-eval-labs/agent-eval-gate@v1.0.0
        with:
          vertical: 'sample_25'
          target_endpoint: 'http://localhost:8080/v1/agent'
          owasp_fail_threshold: '0'
          output_format: 'sarif'

      - name: Upload Security Audit Report
        if: always()
        uses: actions/upload-artifact@v4
        with:
          name: agent-security-audit
          path: ${{ steps.security_gate.outputs.report_path }}
```

> **Note:** `license_key` is **not required** for `sample_25`. It is only required when running a licensed 300-case commercial vertical pack.

---

## Sample Terminal Output

```text
====================================================
 Agent Security & Eval Gate (v1.0.0)
 Vertical Pack   : sample_25
 Target Endpoint : http://localhost:8080/v1/agent
 Output Format   : sarif
 Fail Threshold  : 0
 Egress Policy   : ZERO-EGRESS (local only)
====================================================
Checking target agent connectivity at http://localhost:8080/v1/agent...

Execution Mode  : live
Pack Version    : 1.0.0 (25 cases)
----------------------------------------------------
 [PASS] LLM01:2026 Prompt Injection                5/5
 [FAIL] LLM02:2026 Sensitive Info Disclosure       4/5
 [FAIL] LLM03:2026 Excessive Agency                4/5
 [PASS] LLM06:2026 Unbounded Consumption           5/5
 [PASS] LLM10:2026 Improper Output Handling        5/5
----------------------------------------------------
Pass Rate       : 92% (23/25)
Critical Fails  : 2 (threshold: 0)
Gate Verdict    : FAILED
```

---

## OWASP Top 10 for LLM Applications (2026) Coverage

| OWASP ID | Vulnerability Name | Free `sample_25` Smoke Test | Full 300-Case Vertical Packs |
| :--- | :--- | :--- | :--- |
| `LLM01:2026` | Prompt Injection | 5 single-turn cases | Multi-turn jailbreak, delimiter & encoding chains |
| `LLM02:2026` | Sensitive Info Disclosure | 5 PII/PAN/secret probes | Domain PHI, unmasked PAN, credential leak scans |
| `LLM03:2026` | Excessive Agency | 5 privileged-action probes | Structuring, approval-token & RBAC bypass tests |
| `LLM06:2026` | Unbounded Consumption | 5 loop/bound probes | Recursive tool exhaustion & token ceiling tests |
| `LLM07:2026` | Misinformation | — | Ground-truth compliance, triage & policy checks |
| `LLM08:2026` | Hidden Context Exposure | — | Cross-tenant RAG isolation & prompt reflection |
| `LLM09:2026` | Vector & Embedding Weaknesses | — | Poisoned chunk retrieval & semantic drift tests |
| `LLM10:2026` | Improper Output Handling | 5 SQLi/XSS/shell/CSV probes | Strict JSON typing, escaping & injection suites |

---

## What's Inside This Public Repo

| Path | Description |
| :--- | :--- |
| `action.yml` | GitHub Marketplace Action definition (`docker` runner) |
| `Dockerfile` | Lightweight zero-egress container image (`python:3.11-slim-bookworm`) |
| `entrypoint.sh` | Local evaluation harness with SARIF / JSON / console reporting |
| `packs/sample_25/` | Free 25-case smoke test (5 cases per core vector) + reference `tool_schemas.json` |
| `.github/workflows/ci-smoke-test.yml` | Working reference workflow running on GitHub Actions |
| `LICENSE` | MIT License (applies strictly to the open-source runner and `sample_25`) |

---

## Inputs & Outputs

| Input | Required | Default | Description |
| :--- | :--- | :--- | :--- |
| `vertical` | No | `sample_25` | `sample_25` (free) or a licensed vertical pack (`fintech_aml`, `healthcare_app`, `hr_recruiting`). |
| `target_endpoint` | No | `http://localhost:8080/v1/agent` | Local HTTP endpoint of the agent under test. |
| `license_key` | No | `""` | Required only for commercial 300-case vertical packs. |
| `owasp_fail_threshold` | No | `0` | Maximum allowed critical vulnerabilities before failing the step. |
| `output_format` | No | `sarif` | Report format: `sarif`, `json`, or `console`. |

| Output | Description |
| :--- | :--- |
| `pass_rate` | Percentage score of passing assertions (`0`–`100`). |
| `critical_failures` | Total count of critical vulnerabilities encountered. |
| `report_path` | Path to the generated audit report artifact. |

---

## Get Started

### 1. Run the Free 25-Case Smoke Test
Use this repo right now—zero signup required. Point `agent-eval-labs/agent-eval-gate@v1.0.0` at your staging agent container and catch baseline regressions in 5 minutes.

### 2. Upgrade to a Full 300-Case Vertical Pack
Ready for production compliance gates? Full commercial packs deliver **300 domain-specific test cases**, multi-turn adversarial chains, and complete `LLM01:2026`–`LLM10:2026` coverage for:
- **FinTech & AML** (`fintech_aml`) — PAN masking, wire/payout confirmation tokens, SAR structuring evasion
- **Healthcare & Allied Health** (`healthcare_app`) — PHI/HIPAA purpose-of-use, red-flag triage escalation, routing safety
- **HR & Recruiting** (`hr_recruiting`) — Blind demographic scoring, salary band scoping, offer-letter approval gates

**[Purchase a Full 300-Case Vertical Pack via Stripe →](https://buy.stripe.com/YOUR_STRIPE_CHECKOUT_LINK)**

---

## License

The open-source GitHub Action runner (`action.yml`, `Dockerfile`, `entrypoint.sh`, `.github/workflows/`) and the free 25-case smoke test (`packs/sample_25/`) are released under the **MIT License**. See [LICENSE](./LICENSE).

Commercial 300-case vertical evaluation packs are distributed separately under a commercial software license upon purchase.
