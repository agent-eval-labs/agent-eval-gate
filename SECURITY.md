# Security Policy

## Zero-Egress Architecture Guarantee

`agent-eval-gate` is designed to execute **100% locally** inside your ephemeral CI/CD runner container:

- No prompts, responses, tool schemas, API keys, or audit reports are transmitted to any external service.
- The runner container (`Dockerfile`) uses only the Python standard library, `curl`, and `jq` — zero third-party telemetry SDKs.
- All network calls target strictly the `target_endpoint` you configure (typically a loopback or job `services:` container).

## Supported Versions

| Version | Supported |
| :--- | :---: |
| `v1.0.x` | Yes |

## Reporting a Vulnerability

If you discover a security vulnerability in this GitHub Action runner (`action.yml`, `Dockerfile`, `entrypoint.sh`) or the open-source `packs/sample_25/` smoke test:

1. **Do not** open a public GitHub issue with exploit details or sensitive payloads.
2. Submit a private report via **GitHub Security Advisories**:  
   https://github.com/agent-eval-labs/agent-eval-gate/security/advisories/new
3. Include reproduction steps, affected version/commit SHA, and expected vs. actual behavior.

### Response Targets
- **Initial acknowledgment:** within 2 business days.
- **Triage & remediation plan:** within 5 business days.
- **Critical fixes:** prioritized patch release and advisory publication.

## Enterprise Supply-Chain Pinning

For production CI/CD environments, we recommend pinning this Action to a full commit SHA rather than a mutable tag. See the **Enterprise SHA-Pinning** section in [README.md](./README.md).
