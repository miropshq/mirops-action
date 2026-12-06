#!/usr/bin/env bash
# Ends the action with the scan's exit code, saying in one line why the step failed — the
# details are in the scan step's output, the annotations and the job summary.
set -uo pipefail

rc="${RC:-2}"
case "$rc" in
  0) echo "mirops scan passed." ;;
  1) echo "mirops scan exited 1: the change breaks something running — see the ✗ BLOCK annotations and the job summary." ;;
  *) echo "mirops scan exited ${rc}: it couldn't evaluate the change — see the error in the scan step and the job summary." ;;
esac
exit "$rc"
