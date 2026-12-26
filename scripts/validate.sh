#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_ROOT="$(cd "${SCRIPT_DIR}/.." && pwd)"

echo "Validating claude-ready repository at ${REPO_ROOT}..."

# 1. Bash syntax checks
bash -n "${REPO_ROOT}/scripts/install.sh"
bash -n "${REPO_ROOT}/scripts/validate.sh"
for t in "${REPO_ROOT}"/tests/*.sh; do bash -n "$t"; done
echo "[OK] Bash syntax valid"

# 2. Structural, JSON, YAML frontmatter, permissions, hooks, line-count, and link checks
python3 - "$REPO_ROOT" <<'PY'
import json
import re
import subprocess
import sys
from pathlib import Path

root = Path(sys.argv[1])
errors = []

RESERVED_NAMES = {"synced", "anthropic-skills", "ship", "ship-local", "steward"}
BAD_WRAPPER_RE = re.compile(
    r"^Bash\((npx|devbox run|docker exec|mise exec|direnv exec|sudo|bash|sh|env)( |:\*|\*)"
)
VALID_HOOK_EVENTS = {
    "PreToolUse", "PostToolUse", "PostToolUseFailure", "PostToolBatch",
    "PermissionRequest", "PermissionDenied", "Stop", "StopFailure",
    "SessionStart", "SessionEnd", "UserPromptSubmit", "Notification",
    "TaskCreated", "TaskCompleted", "TeammateIdle", "SubagentStart", "SubagentStop",
}

required = [
    "README.md",
    "LICENSE",
    "CONTRIBUTING.md",
    "SECURITY.md",
    ".gitignore",
    "skills/claude-ready/SKILL.md",
    "templates/CLAUDE.md",
    "templates/settings.json",
    "templates/settings.python.json",
    "templates/rules/api.md",
    "templates/docs/PRODUCT.md",
    "templates/docs/DESIGN.md",
    "templates/docs/SECURITY.md",
    "playbooks/cheatsheet.md",
    "evals/evals.json",
]
for rel in required:
    if not (root / rel).is_file():
        errors.append(f"Missing required file: {rel}")

claude_md = root / "templates/CLAUDE.md"
claude_md_text = claude_md.read_text(encoding="utf-8") if claude_md.is_file() else ""
references_env_example = ".env.example" in claude_md_text

# Glob all templates/settings*.json + evals/evals.json
settings_files = sorted((root / "templates").glob("settings*.json"))
json_files = settings_files + [root / "evals/evals.json"]

for p in json_files:
    rel = str(p.relative_to(root))
    if not p.is_file():
        continue
    try:
        data = json.loads(p.read_text(encoding="utf-8"))
    except Exception as exc:
        errors.append(f"Invalid JSON in {rel}: {exc}")
        continue

    if p.name == "evals.json":
        ids = [e.get("id") for e in data.get("evals", [])]
        if not ids or len(ids) != len(set(ids)):
            errors.append("evals/evals.json ids must be present and unique")
        for e in data.get("evals", []):
            if not e.get("turns") or not e.get("assertions"):
                errors.append(f"evals/evals.json entry '{e.get('id')}' needs turns and assertions")

    if p in settings_files:
        if "autoMode" in data:
            errors.append(f"{rel} must not set top-level 'autoMode' (ignored by Claude Code in project settings)")

        perms = data.get("permissions", {})
        for rule in perms.get("allow", []):
            if BAD_WRAPPER_RE.match(rule):
                errors.append(f"Unsafe wrapper wildcard in {rel}: {rule}")
            # Catch missing space before trailing *, e.g. Bash(pnpm lint*)
            if re.match(r"^Bash\(.*[^ :]\*\)$", rule):
                errors.append(f"Missing space before trailing * in {rel}: {rule}")
            # Catch wildcard before subcommand, e.g. Bash(git * main), while allowing file globs like tests/*.py
            if re.match(r"^Bash\([^)]*\*\s+[^)]+\)$", rule):
                errors.append(f"Wildcard before subcommand in {rel}: {rule}")
        deny = perms.get("deny", [])
        env_names = (".env", ".env.local", ".env.development", ".env.production", ".env.staging", ".env.test")
        must_denies = [f"{tool}({prefix}{name})" for tool in ("Read", "Edit") for prefix in ("./", "**/") for name in env_names]
        must_denies += ["Read(./secrets/**)", "Edit(./secrets/**)"]
        for must_deny in must_denies:
            if must_deny not in deny:
                errors.append(f"{rel} must deny {must_deny}")
        if "Bash(git push *)" not in perms.get("ask", []):
            errors.append(f"{rel} must ask before Bash(git push *)")
        for rule in deny:
            if rule.startswith("Write("):
                errors.append(f"{rel} contains no-op Write() rule '{rule}' (use Edit() which covers Edit, Write, and NotebookEdit)")
        if references_env_example:
            for blocking_rule in ("Read(./.env.*)", "Read(**/.env.*)", "Read(./.env.example)", "Read(**/.env.example)"):
                if blocking_rule in deny:
                    errors.append(f"{rel} denies {blocking_rule}, which blocks .env.example referenced in templates/CLAUDE.md")

        # Validate hooks structure and shell syntax
        hooks = data.get("hooks", {})
        for event, entries in hooks.items():
            if event not in VALID_HOOK_EVENTS:
                errors.append(f"Unknown hook event '{event}' in {rel}")
            if not isinstance(entries, list):
                errors.append(f"Hook event '{event}' in {rel} must be a list")
                continue
            for entry in entries:
                for h in entry.get("hooks", []):
                    if h.get("type") == "command":
                        cmd = h.get("command", "")
                        if not cmd.strip():
                            errors.append(f"Empty hook command in {rel} ({event})")
                        else:
                            res = subprocess.run(["sh", "-n", "-c", cmd], capture_output=True, text=True)
                            if res.returncode != 0:
                                errors.append(f"Invalid shell syntax in {rel} ({event}): {res.stderr.strip()}")
                        if event == "Stop":
                            if "stop_hook_active" not in cmd:
                                errors.append(f"Stop hook in {rel} must guard against stop_hook_active")
                            for needed in ("git diff --quiet", "git diff --cached --quiet", "ls-files --others"):
                                if needed not in cmd:
                                    errors.append(f"Stop hook in {rel} must skip when working tree is clean (missing '{needed}')")

# Validate SKILL.md frontmatter & size
skill_path = root / "skills/claude-ready/SKILL.md"
if skill_path.is_file():
    lines = skill_path.read_text(encoding="utf-8").splitlines()
    if len(lines) > 120:
        errors.append(f"SKILL.md too long ({len(lines)} lines; max 120)")
    if not lines or lines[0].strip() != "---":
        errors.append("SKILL.md must start with YAML frontmatter '---' on line 1")
    else:
        try:
            end_idx = lines.index("---", 1)
            fm = "\n".join(lines[1:end_idx])
            name_m = re.search(r"^name:\s*(\S+)\s*$", fm, re.M)
            desc_m = re.search(r"^description:\s*(.+)$", fm, re.M)
            dmi_m = re.search(r"^disable-model-invocation:\s*true\s*$", fm, re.M)
            if not name_m:
                errors.append("SKILL.md frontmatter missing 'name'")
            else:
                sname = name_m.group(1).strip()
                if sname.lower() in RESERVED_NAMES or sname.lower().startswith("anthropic-skills:"):
                    errors.append(f"SKILL.md uses reserved name: {sname}")
                if not re.match(r"^[a-z0-9-]+$", sname):
                    errors.append(f"SKILL.md name '{sname}' must match ^[a-z0-9-]+$")
                if sname != skill_path.parent.name:
                    errors.append(f"SKILL.md name '{sname}' does not match folder '{skill_path.parent.name}'")
            if not desc_m:
                errors.append("SKILL.md frontmatter missing 'description'")
            if not dmi_m:
                errors.append("SKILL.md must set disable-model-invocation: true")
        except ValueError:
            errors.append("SKILL.md frontmatter missing closing '---'")

# Claude Code rejects a grouped !`...` command, and then the whole skill fails to load
if skill_path.is_file():
    for cmd in re.findall(r"!`([^`]+)`", skill_path.read_text(encoding="utf-8")):
        if re.search(r"(^|[;&|]\s*)[({]", cmd):
            errors.append(f"SKILL.md shell command uses a ( ) or {{ }} group, which fails the permission check: {cmd}")

# Security scanners read a home dotfile path in the skill as sensitive file access
if skill_path.is_file() and "~/" in skill_path.read_text(encoding="utf-8"):
    errors.append("SKILL.md names a path under the home directory (~/), which security audits flag")

# Validate optional principles templates stay short starters
for doc in sorted((root / "templates/docs").glob("*.md")):
    n = len(doc.read_text(encoding="utf-8").splitlines())
    if n > 40:
        errors.append(f"{doc.relative_to(root)} has {n} lines (starters must stay at or under 40)")

# Validate templates/CLAUDE.md line count
if claude_md.is_file():
    nlines = len(claude_md_text.splitlines())
    if nlines >= 200:
        errors.append(f"templates/CLAUDE.md has {nlines} lines (must be <200)")

# Validate rules frontmatter has only 'paths' and at least one glob entry
for rule_file in sorted((root / "templates/rules").glob("*.md")):
    rel = str(rule_file.relative_to(root))
    lines = rule_file.read_text(encoding="utf-8").splitlines()
    if not lines or lines[0].strip() != "---":
        errors.append(f"{rel} missing YAML frontmatter")
    else:
        try:
            end_idx = lines.index("---", 1)
        except ValueError:
            errors.append(f"{rel} frontmatter missing closing '---'")
            continue
        fm_lines = lines[1:end_idx]
        top_keys = [l.split(":")[0].strip() for l in fm_lines if re.match(r"^[A-Za-z0-9_-]+:", l)]
        if top_keys != ["paths"]:
            errors.append(f"{rel} frontmatter keys must only be ['paths'], got {top_keys}")
        glob_entries = [l.strip() for l in fm_lines if l.strip().startswith("- ")]
        if not glob_entries:
            errors.append(f"{rel} 'paths:' list must include at least one glob entry")

# Validate relative links in all top-level and playbook Markdown files
for md_rel in ["README.md", "CONTRIBUTING.md", "SECURITY.md", "playbooks/cheatsheet.md", "skills/claude-ready/SKILL.md"]:
    md_path = root / md_rel
    if not md_path.is_file():
        continue
    md_text = md_path.read_text(encoding="utf-8")
    for label, target in re.findall(r"\[([^\]]+)\]\(([^)]+)\)", md_text):
        if target.startswith(("http://", "https://", "#", "mailto:")):
            continue
        target_no_frag = target.split("#", 1)[0]
        if not target_no_frag:
            continue
        if not (md_path.parent / target_no_frag).exists():
            errors.append(f"Broken relative link in {md_rel}: [{label}]({target})")

# Docs hygiene: no em dashes, slash commands only from the checked list, no "free" claim for auto mode
DOC_FILES = ["README.md", "CONTRIBUTING.md", "SECURITY.md", "playbooks/cheatsheet.md",
             "skills/claude-ready/SKILL.md", "templates/CLAUDE.md"] + \
            [str(p.relative_to(root)) for p in sorted((root / "templates/docs").glob("*.md"))]
# Built-in commands confirmed in the Claude Code commands reference (checked 24 Dec 2026).
KNOWN_COMMANDS = {
    "auto-mode-setup", "autofix-pr", "claude-ready", "code-review", "context", "doctor",
    "init", "install-github-app", "loop", "mcp", "permissions", "remote-control", "run",
    "run-skill-generator", "sandbox", "schedule", "ship", "simplify", "skills", "steward",
    "teleport", "terminal-setup", "theme", "tp", "tui", "verify", "voice",
}
for doc_rel in DOC_FILES:
    doc = root / doc_rel
    if not doc.is_file():
        continue
    text = doc.read_text(encoding="utf-8")
    if "\u2014" in text:
        errors.append(f"{doc_rel} contains an em dash; use a comma, colon, or new sentence")
    for cmd in re.findall(r"`/([a-z][a-z0-9-]*)", text):
        if cmd not in KNOWN_COMMANDS:
            errors.append(f"{doc_rel} mentions /{cmd}, which is not in the checked command list (scripts/validate.sh KNOWN_COMMANDS)")
    for line in text.splitlines():
        low = line.lower()
        if "auto mode" in low and re.search(r"\bfree\b", low):
            errors.append(f"{doc_rel} calls auto mode free; the docs only say it is available on all plans")

if errors:
    for e in errors:
        print(f"[FAIL] {e}", file=sys.stderr)
    sys.exit(1)

print("[OK] All JSON, frontmatter, permission, hook, line-count, and link checks passed")
PY

# 3. Smoke-test install.sh across --global --dry-run, --repo, and --symlink (including spaces in path)
TMP_TEST_DIR="$(mktemp -d)"
trap 'rm -rf -- "$TMP_TEST_DIR"' EXIT
SPACE_REPO="${TMP_TEST_DIR}/my sample repo"
mkdir -p -- "$SPACE_REPO"

"${REPO_ROOT}/scripts/install.sh" --global --dry-run >/dev/null
"${REPO_ROOT}/scripts/install.sh" --repo "$SPACE_REPO" >/dev/null
test -f "${SPACE_REPO}/.claude/skills/claude-ready/SKILL.md"

SPACE_LINK_REPO="${TMP_TEST_DIR}/my symlink repo"
mkdir -p -- "$SPACE_LINK_REPO"
"${REPO_ROOT}/scripts/install.sh" --symlink "$SPACE_LINK_REPO" >/dev/null
test -L "${SPACE_LINK_REPO}/.claude/skills/claude-ready"
echo "[OK] scripts/install.sh smoke tests passed (global dry-run, repo, symlink, spaces in path)"

# 4. Shell tests for hooks, the installer, and the validator itself (skipped inside mutation tests)
if [[ "${VALIDATE_SKIP_TESTS:-0}" != "1" ]]; then
  if command -v jq >/dev/null 2>&1; then
    bash "${REPO_ROOT}/tests/run.sh" >/dev/null 2>"${TMP_TEST_DIR}/tests.err" || { cat "${TMP_TEST_DIR}/tests.err" >&2; echo "[FAIL] tests/run.sh failed (run it directly for details)" >&2; exit 1; }
    echo "[OK] tests/ passed (hooks, installer, validator mutations)"
  else
    echo "[SKIP] tests/ need jq; install jq to run them"
  fi
fi
