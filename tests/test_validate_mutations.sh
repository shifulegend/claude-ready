#!/usr/bin/env bash
# Breaks one thing per copy of the repo and checks that scripts/validate.sh catches it.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "${HERE}/.." && pwd)"
# shellcheck source=tests/lib.sh
source "${HERE}/lib.sh"

TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT

copy_repo() {
  local d="$TMP/$1"
  mkdir -p "$d"
  (cd "$ROOT" && tar --exclude=.git -cf - .) | (cd "$d" && tar -xf -)
  printf '%s' "$d"
}

# mutate <name> <expected message fragment> <python snippet editing files under cwd>
mutate() {
  local name="$1" want="$2" code="$3" d out
  d="$(copy_repo "m$((PASS + FAIL))")"
  (cd "$d" && python3 -c "$code") || { fail "$name (mutation did not apply)"; return; }
  out="$(VALIDATE_SKIP_TESTS=1 bash "$d/scripts/validate.sh" 2>&1)" && { fail "$name (validator passed)"; return; }
  if grep -qF -- "$want" <<<"$out"; then pass "$name"; else fail "$name (message missing: $want)"; fi
}

J='import json,pathlib
def edit(path, fn):
    p = pathlib.Path(path); d = json.loads(p.read_text()); fn(d); p.write_text(json.dumps(d, indent=2))
'
T='import pathlib
def sub(path, old, new):
    p = pathlib.Path(path); s = p.read_text(); assert old in s, old; p.write_text(s.replace(old, new, 1))
'

expect_code 0 "unmodified repo passes" env VALIDATE_SKIP_TESTS=1 bash "$ROOT/scripts/validate.sh"

mutate "wildcard wrapper in allow" "Unsafe wrapper wildcard" "$J
edit('templates/settings.json', lambda d: d['permissions']['allow'].append('Bash(npx *)'))"
mutate "missing space before trailing *" "Missing space before trailing" "$J
edit('templates/settings.json', lambda d: d['permissions']['allow'].append('Bash(pnpm lint*)'))"
mutate "autoMode in a template" "must not set top-level 'autoMode'" "$J
edit('templates/settings.python.json', lambda d: d.update(autoMode={}))"
mutate "Write() deny rule" "no-op Write() rule" "$J
edit('templates/settings.json', lambda d: d['permissions']['deny'].append('Write(./.env)'))"
mutate ".env.* wildcard deny blocks .env.example" "blocks .env.example" "$J
edit('templates/settings.json', lambda d: d['permissions']['deny'].append('Read(./.env.*)'))"
mutate "missing .env deny" "must deny Read(./.env)" "$J
edit('templates/settings.json', lambda d: d['permissions']['deny'].remove('Read(./.env)'))"
mutate "unknown hook event" "Unknown hook event" "$J
edit('templates/settings.json', lambda d: d['hooks'].update(BeforeEverything=[]))"
mutate "Stop hook without stop_hook_active guard" "must guard against stop_hook_active" "$T
sub('templates/settings.json', 'stop_hook_active', 'stop_active')"
mutate "Stop hook without clean-tree guard" "must skip when working tree is clean" "$T
sub('templates/settings.python.json', 'git diff --quiet', 'git diff --stat')"
mutate "SKILL.md over 120 lines" "SKILL.md too long" "$T
p = pathlib.Path('skills/claude-ready/SKILL.md'); p.write_text(p.read_text() + 'x\n' * 130)"
mutate "SKILL.md without disable-model-invocation" "disable-model-invocation: true" "$T
sub('skills/claude-ready/SKILL.md', 'disable-model-invocation: true', 'disable-model-invocation: false')"
mutate "reserved skill name" "reserved name" "$T
sub('skills/claude-ready/SKILL.md', 'name: claude-ready', 'name: steward')"
mutate "broken relative link" "Broken relative link" "$T
p = pathlib.Path('README.md'); p.write_text(p.read_text() + '\n[gone](playbooks/missing.md)\n')"
mutate "rule file with extra frontmatter key" "frontmatter keys must only be" "$T
sub('templates/rules/api.md', 'paths:', 'description: x\npaths:')"
mutate "invalid JSON" "Invalid JSON" "$T
p = pathlib.Path('evals/evals.json'); p.write_text(p.read_text()[:-5])"
mutate "missing required file" "Missing required file" "$T
pathlib.Path('SECURITY.md').unlink()"

mutate "em dash in docs" "contains an em dash" "$T
p = pathlib.Path('playbooks/cheatsheet.md'); p.write_text(p.read_text() + '\nA line \u2014 with a dash.\n')"
mutate "unchecked slash command in docs" "not in the checked command list" "$T
p = pathlib.Path('README.md'); p.write_text(p.read_text() + '\nRun \x60/made-up-command\x60 now.\n')"
mutate "auto mode called free" "calls auto mode free" "$T
p = pathlib.Path('SECURITY.md'); p.write_text(p.read_text() + '\nAuto mode is free on every plan.\n')"
mutate "principles starter too long" "starters must stay at or under 40" "$T
p = pathlib.Path('templates/docs/DESIGN.md'); p.write_text(p.read_text() + '- x\n' * 40)"
mutate "missing principles starter" "Missing required file: templates/docs/SECURITY.md" "$T
pathlib.Path('templates/docs/SECURITY.md').unlink()"

mutate "dropped production env deny" "must deny Read(**/.env.production)" "$J
edit('templates/settings.json', lambda d: d['permissions']['deny'].remove('Read(**/.env.production)'))"
mutate "push no longer asks" "must ask before Bash(git push *)" "$J
edit('templates/settings.json', lambda d: d['permissions']['ask'].remove('Bash(git push *)'))"
mutate "stop hook ignores staged changes" "missing 'git diff --cached --quiet'" "$T
sub('templates/settings.json', 'git diff --cached --quiet && ', '')"
mutate "duplicate eval ids" "ids must be present and unique" "$J
edit('evals/evals.json', lambda d: d['evals'][1].__setitem__('id', d['evals'][0]['id']))"
mutate "eval without assertions" "needs turns and assertions" "$J
edit('evals/evals.json', lambda d: d['evals'][0].__setitem__('assertions', []))"

mutate "grouped shell command in SKILL.md" "fails the permission check" "$T
sub('skills/claude-ready/SKILL.md', '!\x60git status --short', '!\x60(git status --short)')"

mutate "home dotfile path in SKILL.md" "under the home directory" "$T
p = pathlib.Path('skills/claude-ready/SKILL.md'); p.write_text(p.read_text() + 'See ~/.claude/settings.json.\n')"

finish "validator mutation tests"
