#!/usr/bin/env bash
# Runs each template's PostToolUse and Stop hook with crafted input in throwaway git repos.
# Tool binaries (pnpm, ruff, prettier) are stubs, so no real toolchain is needed.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "${HERE}/.." && pwd)"
# shellcheck source=tests/lib.sh
source "${HERE}/lib.sh"

TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT

hook_cmd() { jq -r --arg e "$2" '.hooks[$e][0].hooks[0].command' "${ROOT}/templates/$1"; }

# make_stub <dir> <name> <exit-code>: a fake tool that logs its args and exits with a fixed code.
make_stub() {
  mkdir -p "$1"
  printf '#!/bin/sh\necho "%s $*" >> "%s/calls.log"\necho "%s failed" >&2\nexit %s\n' "$2" "$1" "$2" "$3" > "$1/$2"
  chmod +x "$1/$2"
}

new_repo() {
  local d="$TMP/$1"
  mkdir -p "$d" && git -C "$d" init -q && git -C "$d" -c user.name=t -c user.email=t@t commit -q --allow-empty -m init
  printf '%s' "$d"
}

# run_hook <template> <event> <repo> <stdin> <path-dirs>: prints the exit code.
run_hook() {
  local code=0
  (cd "$3" && printf '%s' "$4" | PATH="$5" sh -c "$(hook_cmd "$1" "$2")") 2>"$TMP/stderr" || code=$?
  echo "$code"
}

# A minimal PATH without jq, so "jq missing" can be tested on any machine.
BASE_PATH="$TMP/mini"; mkdir -p "$BASE_PATH"
for b in cat sh; do ln -s "$(command -v "$b")" "$BASE_PATH/$b"; done
JQ_DIR="$TMP/jqbin"; mkdir -p "$JQ_DIR"; ln -s "$(command -v jq)" "$JQ_DIR/jq"
GIT_DIR_BIN="$TMP/gitbin"; mkdir -p "$GIT_DIR_BIN"; ln -s "$(command -v git)" "$GIT_DIR_BIN/git"

check() { # check <name> <want> <got>
  if [[ "$3" == "$2" ]]; then pass "$1"; else fail "$1 (exit $3, wanted $2)"; fi
}

for tpl in settings.json:pnpm settings.python.json:ruff; do
  file="${tpl%%:*}"; tool="${tpl##*:}"
  echo "${file} Stop hook"
  FAILING="$TMP/fail-$tool"; make_stub "$FAILING" "$tool" 1
  PASSING="$TMP/pass-$tool"; make_stub "$PASSING" "$tool" 0
  P_FAIL="$FAILING:$JQ_DIR:$GIT_DIR_BIN:$BASE_PATH"
  P_PASS="$PASSING:$JQ_DIR:$GIT_DIR_BIN:$BASE_PATH"

  r="$(new_repo "clean-$tool")"
  check "clean tree exits 0" 0 "$(run_hook "$file" Stop "$r" '{"stop_hook_active":false}' "$P_FAIL")"
  if [[ -f "$FAILING/calls.log" ]]; then fail "clean tree must not run $tool"; else pass "clean tree does not run $tool"; fi

  r="$(new_repo "dirty-$tool")"; echo x > "$r/new.txt"
  check "dirty tree with failing check exits 2" 2 "$(run_hook "$file" Stop "$r" '{"stop_hook_active":false}' "$P_FAIL")"
  if grep -q "$tool failed" "$TMP/stderr"; then pass "failure text reaches stderr"; else fail "failure text reaches stderr"; fi
  check "dirty tree with passing check exits 0" 0 "$(run_hook "$file" Stop "$r" '{"stop_hook_active":false}' "$P_PASS")"
  check "stop_hook_active true exits 0" 0 "$(run_hook "$file" Stop "$r" '{"stop_hook_active":true}' "$P_FAIL")"
  check "missing stop_hook_active field still runs check" 2 "$(run_hook "$file" Stop "$r" '{}' "$P_FAIL")"
  check "missing $tool exits 0" 0 "$(run_hook "$file" Stop "$r" '{}' "$JQ_DIR:$GIT_DIR_BIN:$BASE_PATH")"
  check "missing jq exits 0" 0 "$(run_hook "$file" Stop "$r" '{}' "$FAILING:$GIT_DIR_BIN:$BASE_PATH")"

  r="$(new_repo "staged-$tool")"; echo y > "$r/s.txt"; git -C "$r" add s.txt
  check "staged-only change runs check" 2 "$(run_hook "$file" Stop "$r" '{}' "$P_FAIL")"

  nr="$TMP/nogit-$tool"; mkdir -p "$nr"
  check "outside a git repo runs check" 2 "$(run_hook "$file" Stop "$nr" '{}' "$P_FAIL")"
done

echo "settings.json PostToolUse hook"
r="$(new_repo post-ts)"; mkdir -p "$r/node_modules/.bin"
printf '#!/bin/sh\nprintf "%%s\\n" "$@" > "%s/prettier.args"\nexit 1\n' "$r" > "$r/node_modules/.bin/prettier"; chmod +x "$r/node_modules/.bin/prettier"
P="$JQ_DIR:$GIT_DIR_BIN:$BASE_PATH"
check "empty file_path exits 0" 0 "$(run_hook settings.json PostToolUse "$r" '{"tool_input":{}}' "$P")"
if [[ -f "$r/prettier.args" ]]; then fail "empty file_path must not call prettier"; else pass "empty file_path does not call prettier"; fi
check "failing formatter does not block" 0 "$(run_hook settings.json PostToolUse "$r" '{"tool_input":{"file_path":"-rf my file.ts"}}' "$P")"
if [[ "$(tail -n1 "$r/prettier.args" 2>/dev/null)" == "-rf my file.ts" ]] && grep -qx -- '--' "$r/prettier.args"; then
  pass "dash-leading path with spaces is passed after --"
else
  fail "dash-leading path with spaces is passed after --"
fi
r2="$(new_repo post-ts-noprettier)"
check "missing prettier exits 0" 0 "$(run_hook settings.json PostToolUse "$r2" '{"tool_input":{"file_path":"a.ts"}}' "$P")"

echo "settings.python.json PostToolUse hook"
RUFF="$TMP/ruff-post"; mkdir -p "$RUFF"
printf '#!/bin/sh\nprintf "%%s\\n" "$@" > "%s/ruff.args"\nexit 1\n' "$RUFF" > "$RUFF/ruff"; chmod +x "$RUFF/ruff"
r="$(new_repo post-py)"
check "non-Python file is skipped" 0 "$(run_hook settings.python.json PostToolUse "$r" '{"tool_input":{"file_path":"notes.md"}}' "$RUFF:$P")"
if [[ -f "$RUFF/ruff.args" ]]; then fail "non-Python file must not call ruff"; else pass "non-Python file does not call ruff"; fi
check "failing ruff format does not block" 0 "$(run_hook settings.python.json PostToolUse "$r" '{"tool_input":{"file_path":"-x a.py"}}' "$RUFF:$P")"
if grep -qx -- '--' "$RUFF/ruff.args" && [[ "$(tail -n1 "$RUFF/ruff.args")" == "-x a.py" ]]; then pass "Python path is passed after --"; else fail "Python path is passed after --"; fi
check "missing jq exits 0" 0 "$(run_hook settings.python.json PostToolUse "$r" '{"tool_input":{"file_path":"a.py"}}' "$RUFF:$GIT_DIR_BIN:$BASE_PATH")"

finish "hook tests"
