#!/usr/bin/env bash
# Runs every shell test in tests/. Called by scripts/validate.sh.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
status=0
for t in "$HERE"/test_*.sh; do
  echo "== $(basename "$t")"
  bash "$t" || status=1
done
exit "$status"
