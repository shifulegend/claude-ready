#!/usr/bin/env bash
# Shared helpers for the claude-ready shell tests.
PASS=0
FAIL=0

pass() { PASS=$((PASS + 1)); printf '  ok   %s\n' "$1"; }
fail() { FAIL=$((FAIL + 1)); printf '  FAIL %s\n' "$1" >&2; }

# expect_code <expected> <name> <command...>: run a command and compare its exit code.
expect_code() {
  local want="$1" name="$2" got=0
  shift 2
  "$@" >/dev/null 2>&1 || got=$?
  if [[ "$got" == "$want" ]]; then pass "$name"; else fail "$name (exit $got, wanted $want)"; fi
}

finish() {
  printf '%s: %d passed, %d failed\n' "$1" "$PASS" "$FAIL"
  [[ "$FAIL" -eq 0 ]]
}
