#!/usr/bin/env bash
# Exercises scripts/install.sh in every mode against throwaway folders and a throwaway HOME.
set -uo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT="$(cd "${HERE}/.." && pwd)"
# shellcheck source=tests/lib.sh
source "${HERE}/lib.sh"
INSTALL="${ROOT}/scripts/install.sh"
SRC="${ROOT}/skills/claude-ready/SKILL.md"

TMP="$(mktemp -d)"
trap 'rm -rf -- "$TMP"' EXIT
FAKE_HOME="$TMP/home dir"
mkdir -p "$FAKE_HOME"

echo "argument handling"
expect_code 0 "-h prints help" "$INSTALL" -h
expect_code 1 "no mode is an error" "$INSTALL"
expect_code 1 "unknown flag is an error" "$INSTALL" --bogus
expect_code 1 "--repo without a path is an error" "$INSTALL" --repo
expect_code 1 "--symlink without a path is an error" "$INSTALL" --symlink
expect_code 1 "two modes at once is an error" "$INSTALL" --global --repo "$TMP"
expect_code 1 "missing target folder is an error" "$INSTALL" --repo "$TMP/does-not-exist"
expect_code 1 "missing symlink target folder is an error" "$INSTALL" --symlink "$TMP/does-not-exist"

echo "--global"
expect_code 0 "--global --dry-run succeeds" env HOME="$FAKE_HOME" "$INSTALL" --global --dry-run
if [[ -e "$FAKE_HOME/.claude" ]]; then fail "--global --dry-run writes nothing"; else pass "--global --dry-run writes nothing"; fi
expect_code 0 "--global installs" env HOME="$FAKE_HOME" "$INSTALL" --global
if cmp -s "$SRC" "$FAKE_HOME/.claude/skills/claude-ready/SKILL.md"; then pass "--global copies SKILL.md unchanged"; else fail "--global copies SKILL.md unchanged"; fi
expect_code 0 "--global re-run is idempotent" env HOME="$FAKE_HOME" "$INSTALL" --global
expect_code 1 "unset HOME is an error" env -u HOME "$INSTALL" --global

echo "--repo"
R="$TMP/my repo"; mkdir -p "$R"
expect_code 0 "--repo --dry-run succeeds" "$INSTALL" --repo "$R" --dry-run
if [[ -e "$R/.claude" ]]; then fail "--repo --dry-run writes nothing"; else pass "--repo --dry-run writes nothing"; fi
expect_code 0 "--repo installs into a path with spaces" "$INSTALL" --repo "$R"
if cmp -s "$SRC" "$R/.claude/skills/claude-ready/SKILL.md"; then pass "--repo copies SKILL.md unchanged"; else fail "--repo copies SKILL.md unchanged"; fi
count="$(find "$R/.claude" -type f | wc -l | tr -d ' ')"
if [[ "$count" == "1" ]]; then pass "--repo writes exactly one file"; else fail "--repo writes exactly one file (found $count)"; fi
expect_code 0 "--repo with a trailing slash works" "$INSTALL" --repo "$R/"
expect_code 0 "--repo re-run is idempotent" "$INSTALL" --repo "$R"

echo "--symlink"
L="$TMP/link repo"; mkdir -p "$L"
expect_code 0 "--symlink --dry-run succeeds" "$INSTALL" --symlink "$L" --dry-run
if [[ -e "$L/.claude" ]]; then fail "--symlink --dry-run writes nothing"; else pass "--symlink --dry-run writes nothing"; fi
expect_code 0 "--symlink installs" "$INSTALL" --symlink "$L"
if [[ -L "$L/.claude/skills/claude-ready" && -f "$L/.claude/skills/claude-ready/SKILL.md" ]]; then pass "symlink resolves to the skill"; else fail "symlink resolves to the skill"; fi
expect_code 0 "--symlink re-run replaces the link" "$INSTALL" --symlink "$L"
expect_code 1 "--repo refuses to copy over a symlinked install" "$INSTALL" --repo "$L"
C="$TMP/copied repo"; mkdir -p "$C"; "$INSTALL" --repo "$C" >/dev/null
expect_code 1 "--symlink refuses to replace a copied install" "$INSTALL" --symlink "$C"

echo "hostile repo layout"
V="$TMP/victim"; mkdir -p "$V"
H1="$TMP/hostile one"; mkdir -p "$H1"; ln -s "$V" "$H1/.claude"
expect_code 1 "--repo refuses a symlinked .claude" "$INSTALL" --repo "$H1"
expect_code 1 "--symlink refuses a symlinked .claude" "$INSTALL" --symlink "$H1"
H2="$TMP/hostile two"; mkdir -p "$H2/.claude"; ln -s "$V" "$H2/.claude/skills"
expect_code 1 "--repo refuses a symlinked .claude/skills" "$INSTALL" --repo "$H2"
expect_code 1 "--symlink refuses a symlinked .claude/skills" "$INSTALL" --symlink "$H2"
if [[ -z "$(ls -A "$V")" ]]; then pass "nothing written outside the repo"; else fail "nothing written outside the repo"; fi
expect_code 1 "--repo refuses the filesystem root" "$INSTALL" --repo /
expect_code 1 "--repo rejects an option as its path" "$INSTALL" --repo --dry-run
expect_code 1 "--symlink rejects an option as its path" "$INSTALL" --symlink --dry-run

finish "installer tests"
