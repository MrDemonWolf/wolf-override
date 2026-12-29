#!/usr/bin/env bash
# Usage: scripts/ci-time.sh LABEL COMMAND [ARGS...]
# Record execution time (excluding runner queueing) in GITHUB_STEP_SUMMARY, even on failure.
set -euo pipefail
label="${1:?missing timing label}"
shift
: "${1:?missing command}" "${GITHUB_STEP_SUMMARY:?missing job summary}"
SECONDS=0
trap 'printf "**%s** took %s seconds.\n\n" "$label" "$SECONDS" >> "$GITHUB_STEP_SUMMARY"' EXIT
"$@"
