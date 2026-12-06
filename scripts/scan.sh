#!/usr/bin/env bash
# Runs `mirops scan` with the action's inputs, writes the job summary and annotations,
# and records the exit code. The step itself always succeeds; action.yml fails afterwards
# on a non-zero code, so the exit-code output is set either way.
set -uo pipefail

# Only non-empty inputs become MIROPS_* variables, so values set on the job still apply.
setenv() { if [ -n "$2" ]; then export "$1=$2"; fi; }
setenv MIROPS_SOURCE "${IN_SOURCE:-}"
setenv MIROPS_FILE "${IN_FILE:-}"
setenv MIROPS_NAMESPACE "${IN_NAMESPACE:-}"
setenv MIROPS_UPGRADE "${IN_UPGRADE:-}"
setenv MIROPS_UPGRADE_SOURCE "${IN_UPGRADE_SOURCE:-}"
setenv MIROPS_ENFORCE "${IN_ENFORCE:-}"
setenv MIROPS_ENFORCE_LEVEL "${IN_ENFORCE_LEVEL:-}"
setenv MIROPS_MAX_MIRROR_AGE "${IN_MAX_MIRROR_AGE:-}"
setenv MIROPS_OUTPUT "${IN_OUTPUT:-}"

out="$(mktemp)"
mirops scan 2>&1 | tee "$out"
rc="${PIPESTATUS[0]}"
echo "exit-code=${rc}" >> "$GITHUB_OUTPUT"

# One annotation per blocker, so it shows on the pull request's checks: an error when the
# scan failed the step (enforce), a warning when it only reported.
level=warning
title="mirops: this change breaks something (not enforced)"
if [ "$rc" = 1 ]; then level=error; title="mirops blocked this change"; fi
escape() { local s="$1"; s="${s//'%'/'%25'}"; s="${s//$'\r'/'%0D'}"; printf '%s' "${s//$'\n'/'%0A'}"; }
while IFS= read -r line; do
  case "$line" in
    *"✗ BLOCK "*) echo "::${level} title=${title}::$(escape "${line#*✗ BLOCK }")" ;;
  esac
done < "$out"

# Exit 2 (or anything but 0 and 1): the CLI couldn't evaluate the change. Surface its reason — the
# first "Error: …" line — as an annotation, so it shows on the run and the pull request.
if [ "$rc" != 0 ] && [ "$rc" != 1 ]; then
  reason="$(grep -m1 '^Error: ' "$out" | sed 's/^Error: //')"
  echo "::error title=mirops couldn't evaluate the change::$(escape "${reason:-mirops scan exited ${rc} — see the scan output}")"
fi

if [ "${IN_SUMMARY:-true}" = "true" ] && [ -n "${GITHUB_STEP_SUMMARY:-}" ]; then
  case "$rc" in
    0) title="✅ mirops: passed" ;;
    1) title="❌ mirops: blocked" ;;
    *) title="⚠️ mirops: couldn't evaluate (exit ${rc})" ;;
  esac
  {
    echo "### ${title}"
    echo
    if [ "${IN_OUTPUT:-${MIROPS_OUTPUT:-table}}" = "json" ]; then echo '```json'; else echo '```text'; fi
    cat "$out"
    echo '```'
  } >> "$GITHUB_STEP_SUMMARY"
fi

rm -f "$out"
exit 0
