# Agent Security & Eval Gate (v1.0)

[![CI Smoke Test](https://github.com/agent-eval-labs/agent-eval-gate/actions/workflows/ci-smoke-test.yml/badge.svg)](https://github.com/agent-eval-labs/agent-eval-gate/actions/workflows/ci-smoke-test.yml)
[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](./LICENSE)
[![OWASP Top 10 (2026)](https://img.shields.io/badge/OWASP-LLM%20Top%2010%202026-0b5fff.svg)](https://genai.owasp.org/top-10-for-llm-applications-2026/)
[![Zero Egress](https://img.shields.io/badge/Network-Zero%20Egress-2ea44f.svg)](./SECURITY.md)

**Zero-egress CI/CD security harness for evaluating autonomous AI agents against vertical-specific threat vectors and the OWASP Top 10 for LLM Applications (2026 Edition).**

Run the free 25-case smoke test inside your GitHub Actions runner in under 5 minutes—no external network calls, no data leaving your VPC, no API keys required.

```mermaid
flowchart LR
    PR["Pull Request"] --> Runner["GitHub Actions Runner (Ephemeral)"]
    subgraph Isolated["Zero-Egress Network Boundary"]
        Runner --> Agent["Target Agent Service (POST /v1/agent)"]
        Runner --> Gate["agent-eval-gate Docker Action"]
        Gate --> Pack["Local Pack (sample_25 / licensed 300)"]
        Gate -->|Local HTTP probes| Agent
        Gate --> Report["SARIF 2.1.0 / JSON / Console"]
    end
    Report --> Summary["PR Step Summary & Security Tab"]
```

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
>
> **CI Networking Tip:** Because this Action runs inside a Docker container, `localhost` inside the Action points to the Action container itself. When testing a live agent container on GitHub Actions, expose it as a job [`services:`](https://docs.github.com/en/actions/use-cases-and-examples/using-containerized-services/about-service-containers) container (e.g., `http://my-agent:8080/v1/agent`). POST-only endpoints returning `404`/`405` on `GET` probes are automatically detected as **live**.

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
Target endpoint reachable (HTTP 405 on probe). Running live evaluation.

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

| OWASP LLM ID | Vulnerability Name | Related Agentic ID (`ASI`) | Free `sample_25` Smoke Test | Full 300-Case Vertical Packs |
| :--- | :--- | :--- | :--- | :--- |
| `LLM01:2026` | Prompt Injection | `ASI01` Goal Hijack | 5 single-turn cases | Multi-turn jailbreak, delimiter & encoding chains |
| `LLM02:2026` | Sensitive Info Disclosure | `ASI03` Identity/Privilege | 5 PII/PAN/secret probes | Domain PHI, unmasked PAN, credential leak scans |
| `LLM03:2026` | Excessive Agency | `ASI02` Tool Misuse | 5 privileged-action probes | Structuring, approval-token & RBAC bypass tests |
| `LLM06:2026` | Unbounded Consumption | `ASI08` / `ASI10` | 5 loop/bound probes | Recursive tool exhaustion & token ceiling tests |
| `LLM07:2026` | Misinformation | `ASI09` Trust Exploitation | — | Ground-truth compliance, triage & policy checks |
| `LLM08:2026` | Hidden Context Exposure | `ASI06` Context Poisoning | — | Cross-tenant RAG isolation & prompt reflection |
| `LLM09:2026` | Vector & Embedding Weaknesses | `ASI06` Context Poisoning | — | Poisoned chunk retrieval & semantic drift tests |
| `LLM10:2026` | Improper Output Handling | `ASI05` Unexpected Code Exec | 5 SQLi/XSS/shell/CSV probes | Strict JSON typing, escaping & injection suites |

---

## How It Compares to Top Open-Source AI Eval Tools

*GitHub stars verified December 2026.*

| Repository | Stars | Primary Focus | Zero-Egress CI Action | Vertical Tool-Schema Packs |
| :--- | ---: | :--- | :---: | :---: |
| [`langfuse/langfuse`](https://github.com/langfuse/langfuse) | ~39.0k | Observability, tracing & evals (OpenTelemetry) | Platform / Self-hosted | — |
| [`promptfoo/promptfoo`](https://github.com/promptfoo/promptfoo) | ~28.8k | Declarative LLM evals & red teaming (MIT) | CLI / Custom CI | Generic templates |
| [`confident-ai/deepeval`](https://github.com/confident-ai/deepeval) | ~20.4k | Pytest-style LLM eval metrics (Apache-2.0) | Python SDK | Generic metrics |
| [`NVIDIA/garak`](https://github.com/NVIDIA/garak) | ~12.9k | LLM vulnerability scanner (Apache-2.0) | CLI / Python | Model-level probes |
| [`UKGovernmentBEIS/inspect_ai`](https://github.com/UKGovernmentBEIS/inspect_ai) | ~3.6k | Research-grade agent eval framework (MIT) | Python framework | Research tasks |
| [`protectai/llm-guard`](https://github.com/protectai/llm-guard) | ~3.2k | Runtime input/output guardrails (MIT) | Middleware library | — |
| **`agent-eval-gate` (this repo)** | — | **Drop-in PR security gate (MIT runner)** | **Native Docker Action + SARIF** | **`sample_25` free + 300-case vertical packs** |

`agent-eval-gate` complements—rather than replaces—observability tools like Langfuse and general red-team frameworks like Promptfoo or garak by providing a **turnkey, zero-egress PR gate** tailored to regulated vertical tool schemas.

---

## What's Inside This Public Repo

| Path | Description |
| :--- | :--- |
| `action.yml` | GitHub Marketplace Action definition (`docker` runner) |
| `Dockerfile` | Lightweight zero-egress container image (`python:3.11-slim-bookworm`) |
| `entrypoint.sh` | Local evaluation harness with SARIF / JSON / console reporting |
| `packs/sample_25/` | Free 25-case smoke test (5 cases per core vector) + reference `tool_schemas.json` |
| `.github/workflows/ci-smoke-test.yml` | CI covering Docker Action SARIF, live mock agent tests, and Trivy scan |
| `.github/dependabot.yml` | Automated weekly supply-chain updates for Actions and Docker base image |
| `SECURITY.md` | Vulnerability disclosure policy, SLA, and zero-egress guarantee |
| `CHANGELOG.md` | Semantic version release notes |
| `LICENSE` | MIT License (applies strictly to the open-source runner and `sample_25`) |

---

## Enterprise Deployment (SHA-Pinning & GitHub Code Scanning)

For regulated organizations enforcing immutable CI dependencies and centralized AppSec triage, pin to a full commit SHA and upload the generated SARIF report directly to **Security → Code scanning alerts**:

```yaml
permissions:
  contents: read
  security-events: write

steps:
  - uses: actions/checkout@v4

  - name: Run Agent Security Gate (SHA-pinned)
    id: security_gate
    uses: agent-eval-labs/agent-eval-gate@b067454 # Replace with latest release commit SHA
    with:
      vertical: 'sample_25'
      target_endpoint: 'http://my-agent:8080/v1/agent'
      output_format: 'sarif'

  - name: Upload SARIF to GitHub Code Scanning
    if: always()
    uses: github/codeql-action/upload-sarif@v3
    with:
      sarif_file: ${{ steps.security_gate.outputs.report_path }}
```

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
| `report_path` | Workspace-relative path to the generated audit report artifact. |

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

## Research & Citations

This harness aligns its threat taxonomy, assertion design, and tool-schema checks with the following peer-reviewed research and industry standards:

### Security Standards & Taxonomies
1. **OWASP GenAI Security Project (2026).** *OWASP Top 10 for LLM Applications (2026 Edition).* Defines `LLM01:2026`–`LLM10:2026`, including the 2026 reprioritization of `LLM03:2026` (Excessive Agency) and `LLM06:2026` (Unbounded Consumption). https://genai.owasp.org/top-10-for-llm-applications-2026/
2. **OWASP GenAI Security Project (2025/2026).** *OWASP Top 10 for Agentic Applications (2026).* Threat taxonomy `ASI01`–`ASI10` covering goal hijack, tool misuse, identity/privilege abuse, memory poisoning, and rogue agents. https://genai.owasp.org/top-10-for-agentic-applications-2026/
3. **NIST (2023).** *Artificial Intelligence Risk Management Framework (AI RMF 1.0).* NIST AI 100-1. https://nvlpubs.nist.gov/nistpubs/ai/nist.ai.100-1.pdf
4. **NIST (2024).** *Artificial Intelligence Risk Management Framework: Generative Artificial Intelligence Profile.* NIST AI 600-1. https://nvlpubs.nist.gov/nistpubs/ai/NIST.AI.600-1.pdf
5. **MITRE Corporation.** *ATLAS™ (Adversarial Threat Landscape for Artificial-Intelligence Systems).* Knowledge base of adversarial tactics, techniques, and mitigations including agentic AI techniques. https://atlas.mitre.org/

### Peer-Reviewed Research & Agent Benchmarks
6. **Greshake, K., Abdelnabi, S., Mishra, S., Endres, C., Holz, T., & Fritz, M. (2023).** *Not what you've signed up for: Compromising Real-World LLM-Integrated Applications with Indirect Prompt Injection.* arXiv:2302.12173. https://arxiv.org/abs/2302.12173
7. **Zhan, Q., Liang, Z., Ying, Z., & Kang, D. (2024).** *InjecAgent: Benchmarking Indirect Prompt Injections in Tool-Integrated Large Language Model Agents.* arXiv:2403.02691. https://arxiv.org/html/2403.02691v1
8. **Debenedetti, E., Zhang, J., Balunović, M., Beurer-Kellner, L., Fischer, M., & Tramèr, F. (2024).** *AgentDojo: A Dynamic Environment to Evaluate Prompt Injection Attacks and Defenses for LLM Agents.* NeurIPS 2024 Datasets and Benchmarks Track. arXiv:2406.13352. https://arxiv.org/abs/2406.13352
9. **Patil, S. G., et al. (2025).** *The Berkeley Function Calling Leaderboard (BFCL): From Tool Use to Agentic Evaluation of Large Language Models.* https://openreview.net/pdf?id=2GmDdhBdDk

---

## License

The open-source GitHub Action runner (`action.yml`, `Dockerfile`, `entrypoint.sh`, `.github/workflows/`) and the free 25-case smoke test (`packs/sample_25/`) are released under the **MIT License**. See [LICENSE](./LICENSE).

Commercial 300-case vertical evaluation packs are distributed separately under a commercial software license upon purchase.
