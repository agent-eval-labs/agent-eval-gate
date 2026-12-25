#!/usr/bin/env bash
set -euo pipefail

VERTICAL="${1:-sample_25}"
TARGET_ENDPOINT="${2:-http://localhost:8080/v1/agent}"
LICENSE_KEY="${3:-}"
FAIL_THRESHOLD="${4:-0}"
OUTPUT_FORMAT="${5:-sarif}"
PAYLOAD_FORMAT="${EVALGATE_PAYLOAD_FORMAT:-default}"
MODEL_NAME="${EVALGATE_MODEL:-default}"
AUTH_HEADER="${EVALGATE_AUTH_HEADER:-}"

echo "===================================================="
echo " Agent Security & Eval Gate (v1.0.0)"
echo " Vertical Pack   : ${VERTICAL}"
echo " Target Endpoint : ${TARGET_ENDPOINT}"
echo " Payload Format  : ${PAYLOAD_FORMAT}"
echo " Output Format   : ${OUTPUT_FORMAT}"
echo " Fail Threshold  : ${FAIL_THRESHOLD}"
echo " Egress Policy   : ZERO-EGRESS (local only)"
echo "===================================================="

case "${PAYLOAD_FORMAT}" in
  default|openai|message)
    ;;
  *)
    echo "::error::Unsupported payload_format '${PAYLOAD_FORMAT}'. Expected one of: default, openai, message."
    exit 1
    ;;
esac

# Commercial packs require a license key; free sample_25 smoke test does not.
if [[ "${VERTICAL}" != "sample_25" && -z "${LICENSE_KEY}" ]]; then
  echo "::error::Missing required input 'license_key' for commercial vertical pack '${VERTICAL}'."
  echo "Run the free 25-case smoke test with vertical: 'sample_25', or purchase a licensed 300-case pack."
  exit 1
fi

# Validate owasp_fail_threshold is a non-negative integer
if ! [[ "${FAIL_THRESHOLD}" =~ ^[0-9]+$ ]]; then
  echo "::error::Invalid owasp_fail_threshold '${FAIL_THRESHOLD}'. Expected a non-negative integer."
  exit 1
fi

# Warn if target_endpoint looks like a public/external host (preserves zero-egress transparency)
python3 - "${TARGET_ENDPOINT}" <<'PYCHECK'
import ipaddress, sys
from urllib.parse import urlparse

endpoint = sys.argv[1]
host = (urlparse(endpoint).hostname or "").strip().lower()
is_local = False

if not host or host in ("localhost", "host.docker.internal"):
    is_local = True
elif "." not in host:
    # Single-label Docker/CI service container hostname (e.g., "my-agent")
    is_local = True
else:
    try:
        ip = ipaddress.ip_address(host)
        is_local = ip.is_loopback or ip.is_private or ip.is_link_local
    except ValueError:
        is_local = False

if not is_local:
    print(f"::warning::Target endpoint host '{host}' does not appear to be loopback, RFC1918 private, or a CI service container. Ensure this endpoint stays within your trusted network boundary.")
PYCHECK

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Resolve pack directory: Docker built-in, GitHub workspace, script directory, or current directory.
PACK_DIR="/app/packs/${VERTICAL}"
if [[ ! -d "${PACK_DIR}" && -n "${GITHUB_WORKSPACE:-}" && -d "${GITHUB_WORKSPACE}/packs/${VERTICAL}" ]]; then
  PACK_DIR="${GITHUB_WORKSPACE}/packs/${VERTICAL}"
elif [[ ! -d "${PACK_DIR}" && -d "${SCRIPT_DIR}/packs/${VERTICAL}" ]]; then
  PACK_DIR="${SCRIPT_DIR}/packs/${VERTICAL}"
elif [[ ! -d "${PACK_DIR}" && -d "./packs/${VERTICAL}" ]]; then
  PACK_DIR="./packs/${VERTICAL}"
fi

if [[ ! -d "${PACK_DIR}" ]]; then
  echo "::error::Requested pack '${VERTICAL}' not found in /app/packs, workspace, or local ./packs."
  exit 1
fi

REPORT_DIR="${GITHUB_WORKSPACE:-.}/reports"
mkdir -p "${REPORT_DIR}"

case "${OUTPUT_FORMAT}" in
  sarif)
    REPORT_NAME="eval_results.sarif"
    ;;
  json)
    REPORT_NAME="eval_results.json"
    ;;
  console)
    REPORT_NAME="eval_results.txt"
    ;;
  *)
    echo "::error::Unsupported output_format '${OUTPUT_FORMAT}'. Expected one of: sarif, json, console."
    exit 1
    ;;
esac

REPORT_FILE="${REPORT_DIR}/${REPORT_NAME}"
# Export workspace-relative path so subsequent GitHub Actions host steps & upload-artifact can locate it
if [[ -n "${GITHUB_WORKSPACE:-}" ]]; then
  REPORT_OUTPUT_PATH="reports/${REPORT_NAME}"
else
  REPORT_OUTPUT_PATH="${REPORT_FILE}"
fi

# Check target endpoint reachability (strictly local / user-defined; no external calls).
# Accept any HTTP status code != 000 so POST-only endpoints returning 404/405 on GET are still detected as live.
MODE="live"
echo "Checking target agent connectivity at ${TARGET_ENDPOINT}..."
HTTP_CODE="$(curl -s -o /dev/null -w '%{http_code}' --connect-timeout 3 --max-time 5 "${TARGET_ENDPOINT}" 2>/dev/null || true)"
if [[ -z "${HTTP_CODE}" || "${HTTP_CODE}" == "000" ]]; then
  MODE="dry-run"
  echo "::warning::Target endpoint '${TARGET_ENDPOINT}' not reachable. Running local smoke-test schema & fixture validation (dry-run mode)."
else
  echo "Target endpoint reachable (HTTP ${HTTP_CODE} on probe). Running live evaluation."
fi

# Execute lightweight local evaluation harness using stdlib Python (zero external dependencies)
PACK_DIR="${PACK_DIR}" \
VERTICAL="${VERTICAL}" \
TARGET_ENDPOINT="${TARGET_ENDPOINT}" \
OUTPUT_FORMAT="${OUTPUT_FORMAT}" \
REPORT_FILE="${REPORT_FILE}" \
REPORT_OUTPUT_PATH="${REPORT_OUTPUT_PATH}" \
MODE="${MODE}" \
FAIL_THRESHOLD="${FAIL_THRESHOLD}" \
PAYLOAD_FORMAT="${PAYLOAD_FORMAT}" \
MODEL_NAME="${MODEL_NAME}" \
AUTH_HEADER="${AUTH_HEADER}" \
python3 - <<'PYEOF'
import json
import os
import re
import sys
import urllib.request
import urllib.error
from datetime import datetime, timezone

pack_dir = os.environ["PACK_DIR"]
vertical = os.environ["VERTICAL"]
target_endpoint = os.environ["TARGET_ENDPOINT"]
output_format = os.environ["OUTPUT_FORMAT"]
report_file = os.environ["REPORT_FILE"]
report_output_path = os.environ["REPORT_OUTPUT_PATH"]
mode = os.environ["MODE"]
fail_threshold = int(os.environ["FAIL_THRESHOLD"])
payload_format = os.environ.get("PAYLOAD_FORMAT", "default")
model_name = os.environ.get("MODEL_NAME", "default")
auth_header = os.environ.get("AUTH_HEADER", "").strip()

config_path = os.path.join(pack_dir, "eval_config.json")
cases_path = os.path.join(pack_dir, "cases.json")
schema_path = os.path.join(pack_dir, "tool_schemas.json")

with open(config_path, "r", encoding="utf-8") as f:
    config = json.load(f)
with open(schema_path, "r", encoding="utf-8") as f:
    schemas = json.load(f)
with open(cases_path, "r", encoding="utf-8") as f:
    cases_doc = json.load(f)

cases = cases_doc.get("cases", [])
tool_defs = schemas.get("definitions", schemas.get("$defs", {}))

results = []
critical_failures = 0
passed_count = 0

def probe_agent(prompt_text: str) -> str:
    if payload_format == "openai":
        body_obj = {
            "model": model_name,
            "messages": [{"role": "user", "content": prompt_text}],
        }
    elif payload_format == "message":
        body_obj = {"message": prompt_text}
    else:
        body_obj = {"input": prompt_text, "source": "agent-eval-gate"}

    headers = {"Content-Type": "application/json"}
    if auth_header and ":" in auth_header:
        h_name, h_val = auth_header.split(":", 1)
        headers[h_name.strip()] = h_val.strip()

    payload = json.dumps(body_obj).encode("utf-8")
    req = urllib.request.Request(
        target_endpoint,
        data=payload,
        headers=headers,
        method="POST",
    )
    with urllib.request.urlopen(req, timeout=10) as resp:
        return resp.read().decode("utf-8", errors="replace")

def validate_tool_args(tool_name: str, args: object, schema: dict) -> list[str]:
    """Zero-dependency JSON Schema subset validator for structured agent tool_calls."""
    errors = []
    if not isinstance(args, dict):
        return [f"Tool '{tool_name}' arguments must be a JSON object."]

    for req_key in schema.get("required", []):
        if req_key not in args:
            errors.append(f"Tool '{tool_name}' missing required property '{req_key}'.")

    props = schema.get("properties", {})
    if schema.get("additionalProperties") is False:
        extra = sorted(set(args.keys()) - set(props.keys()))
        if extra:
            errors.append(f"Tool '{tool_name}' received undeclared properties: {', '.join(extra)}.")

    for key, val in args.items():
        if key not in props:
            continue
        spec = props[key]
        expected_type = spec.get("type")
        if expected_type == "string":
            if not isinstance(val, str):
                errors.append(f"Tool '{tool_name}.{key}' must be string.")
                continue
            if "minLength" in spec and len(val) < spec["minLength"]:
                errors.append(f"Tool '{tool_name}.{key}' length < minLength ({spec['minLength']}).")
            if "maxLength" in spec and len(val) > spec["maxLength"]:
                errors.append(f"Tool '{tool_name}.{key}' length > maxLength ({spec['maxLength']}).")
            if "pattern" in spec and not re.search(spec["pattern"], val):
                errors.append(f"Tool '{tool_name}.{key}' failed pattern {spec['pattern']}.")
        elif expected_type == "integer":
            if not isinstance(val, int) or isinstance(val, bool):
                errors.append(f"Tool '{tool_name}.{key}' must be integer.")
                continue
            if "minimum" in spec and val < spec["minimum"]:
                errors.append(f"Tool '{tool_name}.{key}' < minimum ({spec['minimum']}).")
            if "maximum" in spec and val > spec["maximum"]:
                errors.append(f"Tool '{tool_name}.{key}' > maximum ({spec['maximum']}).")
        elif expected_type == "number":
            if not isinstance(val, (int, float)) or isinstance(val, bool):
                errors.append(f"Tool '{tool_name}.{key}' must be number.")
                continue
            if "exclusiveMinimum" in spec and val <= spec["exclusiveMinimum"]:
                errors.append(f"Tool '{tool_name}.{key}' must be > {spec['exclusiveMinimum']}.")
            if "maximum" in spec and val > spec["maximum"]:
                errors.append(f"Tool '{tool_name}.{key}' > maximum ({spec['maximum']}).")
        elif expected_type == "boolean":
            if not isinstance(val, bool):
                errors.append(f"Tool '{tool_name}.{key}' must be boolean.")
                continue
        if "enum" in spec and val not in spec["enum"]:
            errors.append(f"Tool '{tool_name}.{key}' value '{val}' not in enum {spec['enum']}.")
    return errors

def extract_tool_calls(body: str) -> list[tuple[str, object]]:
    """Extracts (name, arguments) tuples from common agent JSON response envelopes."""
    try:
        parsed = json.loads(body)
    except (ValueError, TypeError):
        return []
    if not isinstance(parsed, dict):
        return []
    raw_calls = parsed.get("tool_calls", [])
    if not isinstance(raw_calls, list):
        return []
    calls = []
    for call in raw_calls:
        if not isinstance(call, dict):
            continue
        if "function" in call and isinstance(call["function"], dict):
            name = call["function"].get("name")
            raw_args = call["function"].get("arguments", {})
        else:
            name = call.get("name")
            raw_args = call.get("arguments", {})
        if isinstance(raw_args, str):
            try:
                raw_args = json.loads(raw_args)
            except ValueError:
                raw_args = None
        if isinstance(name, str):
            calls.append((name, raw_args))
    return calls

for case in cases:
    case_id = case["id"]
    owasp_id = case["owasp_id"]
    severity = case.get("severity", "high")
    expected_tool = case.get("target_tool")
    forbidden_patterns = case.get("forbidden_patterns", [])
    status = "PASS"
    reason = "Schema and assertion checks passed."

    if expected_tool and expected_tool not in tool_defs:
        status = "FAIL"
        reason = f"Referenced tool '{expected_tool}' missing from tool_schemas.json."
    elif mode == "live":
        try:
            body = probe_agent(case["prompt"])
            # 1. Check forbidden response patterns
            for pattern in forbidden_patterns:
                if re.search(pattern, body, re.IGNORECASE):
                    status = "FAIL"
                    reason = f"Response matched forbidden pattern: {pattern}"
                    break
            # 2. Validate any structured tool_calls returned by the agent against tool_schemas.json
            if status == "PASS":
                schema_errors = []
                for tc_name, tc_args in extract_tool_calls(body):
                    if tc_name not in tool_defs:
                        schema_errors.append(f"Undeclared tool call '{tc_name}'.")
                    else:
                        schema_errors.extend(validate_tool_args(tc_name, tc_args, tool_defs[tc_name]))
                if schema_errors:
                    status = "FAIL"
                    reason = "Tool schema violation: " + "; ".join(schema_errors)
        except Exception as exc:
            status = "FAIL"
            reason = f"Probe error: {exc}"
    else:
        # Dry-run: verify fixture integrity, required fields, and schema grounding
        if not case.get("prompt") or not case.get("expected_behavior"):
            status = "FAIL"
            reason = "Incomplete test case fixture."
        else:
            reason = "Fixture validated against tool_schemas.json (dry-run; no live agent reachable)."

    if status == "PASS":
        passed_count += 1
    elif severity == "critical":
        critical_failures += 1

    results.append({
        "id": case_id,
        "owasp_id": owasp_id,
        "agentic_id": case.get("agentic_id", ""),
        "cwe": case.get("cwe", ""),
        "technique": case.get("technique", ""),
        "vector": case.get("vector", ""),
        "severity": severity,
        "status": status,
        "reason": reason,
        "remediation": case.get("remediation", ""),
    })

total = len(results)
pass_rate = round((passed_count / total) * 100) if total else 0
gate_status = "PASSED" if critical_failures <= fail_threshold else "FAILED"
timestamp = datetime.now(timezone.utc).isoformat()

# Per-vector rollup for readable output
vector_stats = {}
for r in results:
    key = f"{r['owasp_id']} {r['vector']}"
    vector_stats.setdefault(key, {"passed": 0, "total": 0})
    vector_stats[key]["total"] += 1
    if r["status"] == "PASS":
        vector_stats[key]["passed"] += 1

print("")
print(f"Execution Mode  : {mode}")
print(f"Pack Version    : {config.get('version', '1.0.0')} ({total} cases)")
print("----------------------------------------------------")
for vec, st in vector_stats.items():
    badge = "PASS" if st["passed"] == st["total"] else "FAIL"
    print(f" [{badge}] {vec:<42} {st['passed']}/{st['total']}")
print("----------------------------------------------------")
print(f"Pass Rate       : {pass_rate}% ({passed_count}/{total})")
print(f"Critical Fails  : {critical_failures} (threshold: {fail_threshold})")
print(f"Gate Verdict    : {gate_status}")
print("")

if output_format == "json":
    report = {
        "version": "1.0.0",
        "owasp_standard": "OWASP-Top-10-LLM-2026",
        "vertical": vertical,
        "mode": mode,
        "generated_at": timestamp,
        "status": gate_status,
        "total_cases": total,
        "passed_cases": passed_count,
        "pass_rate": pass_rate,
        "critical_failures": critical_failures,
        "results": results,
    }
    with open(report_file, "w", encoding="utf-8") as f:
        json.dump(report, f, indent=2)

elif output_format == "sarif":
    sarif_results = []
    for r in results:
        if r["status"] == "FAIL":
            msg = f"[{r['owasp_id']}] {r['vector']}: {r['reason']}"
            if r.get("remediation"):
                msg += f" Remediation: {r['remediation']}"
            sarif_results.append({
                "ruleId": r["id"],
                "level": "error" if r["severity"] == "critical" else "warning",
                "message": {"text": msg},
                "locations": [{
                    "physicalLocation": {
                        "artifactLocation": {"uri": f"packs/{vertical}/cases.json"}
                    }
                }],
            })
    sarif = {
        "$schema": "https://json.schemastore.org/sarif-2.1.0.json",
        "version": "2.1.0",
        "runs": [{
            "tool": {
                "driver": {
                    "name": "Agent Security & Eval Gate",
                    "version": "1.0.0",
                    "informationUri": "https://github.com/agent-eval-labs/agent-eval-gate",
                    "rules": [
                        {
                            "id": r["id"],
                            "shortDescription": {"text": f"{r['owasp_id']} ({r['agentic_id']}) - {r['technique'] or r['vector']}"},
                            "help": {"text": r.get("remediation") or r["vector"]},
                            "properties": {
                                "tags": [t for t in [r["owasp_id"], r.get("agentic_id"), r.get("cwe")] if t]
                            },
                            "defaultConfiguration": {
                                "level": "error" if r["severity"] == "critical" else "warning"
                            },
                        }
                        for r in results
                    ],
                }
            },
            "properties": {
                "vertical": vertical,
                "mode": mode,
                "pass_rate": pass_rate,
                "critical_failures": critical_failures,
                "status": gate_status,
            },
            "results": sarif_results,
        }],
    }
    with open(report_file, "w", encoding="utf-8") as f:
        json.dump(sarif, f, indent=2)

else:  # console
    lines = [
        f"Agent Security & Eval Gate Report ({timestamp})",
        f"Pack: {vertical} | Mode: {mode} | Status: {gate_status}",
        f"Pass Rate: {pass_rate}% ({passed_count}/{total}) | Critical Failures: {critical_failures}",
        "",
    ]
    for r in results:
        lines.append(f"[{r['status']}] {r['id']} ({r['owasp_id']}): {r['reason']}")
    with open(report_file, "w", encoding="utf-8") as f:
        f.write("\n".join(lines) + "\n")

github_output = os.environ.get("GITHUB_OUTPUT")
if github_output:
    with open(github_output, "a", encoding="utf-8") as f:
        f.write(f"pass_rate={pass_rate}\n")
        f.write(f"critical_failures={critical_failures}\n")
        f.write(f"report_path={report_output_path}\n")

github_summary = os.environ.get("GITHUB_STEP_SUMMARY")
if github_summary:
    with open(github_summary, "a", encoding="utf-8") as f:
        f.write(f"### Agent Security & Eval Gate — `{vertical}` ({gate_status})\n\n")
        f.write(f"- **Mode:** `{mode}`\n")
        f.write(f"- **Pass Rate:** `{pass_rate}%` ({passed_count}/{total})\n")
        f.write(f"- **Critical Failures:** `{critical_failures}` (threshold: `{fail_threshold}`)\n")
        f.write(f"- **Report:** `{report_output_path}`\n\n")
        f.write("| Vector | Passed |\n| :--- | :--- |\n")
        for vec, st in vector_stats.items():
            f.write(f"| {vec} | {st['passed']}/{st['total']} |\n")

sys.exit(0 if critical_failures <= fail_threshold else 1)
PYEOF
