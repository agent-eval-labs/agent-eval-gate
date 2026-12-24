# Changelog

All notable changes to this project will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.1.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.0.0] - 2026-12-24

### Added
- Zero-egress Docker GitHub Action runner (`action.yml`, `Dockerfile`, `entrypoint.sh`).
- Free MIT-licensed 25-case smoke test pack (`packs/sample_25/`) covering 5 core OWASP Top 10 for LLM Applications (2026) vectors (`LLM01:2026`, `LLM02:2026`, `LLM03:2026`, `LLM06:2026`, `LLM10:2026`) with reference B2B `tool_schemas.json`.
- SARIF 2.1.0, JSON, and console report generation with automatic `$GITHUB_STEP_SUMMARY` tables.
- Cross-mapping to OWASP Top 10 for Agentic Applications (2026) (`ASI01`–`ASI10`).
- Live-mode POST-only endpoint detection (accepts HTTP `404`/`405` on initial probe as reachable).
- Strict non-negative integer validation for `owasp_fail_threshold` and commercial `license_key` guard for non-`sample_25` packs.
- Workspace-relative `report_path` output compatible with GitHub Actions host steps and `actions/upload-artifact`.
- Enterprise governance files (`SECURITY.md`, `CHANGELOG.md`, `.github/dependabot.yml`, issue templates).
- CI verification covering Docker Action SARIF output, live safe/vulnerable mock agent tests, and Trivy container image scanning.
- Verified Research & Citations section and open-source tool comparison matrix in `README.md`.
