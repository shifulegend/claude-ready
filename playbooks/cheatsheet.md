# Claude Code Cheat Sheet

Quick reference for terminal shortcuts, plain-English prompts, headless `claude -p` scripts, and parallel `--worktree` sessions.

## One-Time Machine Setup

Run once inside any Claude Code session:

* `/terminal-setup` (enables `Shift+Enter` for newlines)
* `/theme` (light, dark, or daltonized theme)
* `/install-github-app` (enables `@claude` on GitHub issues and PRs)
* `/sandbox` (OS-level shell confinement on macOS, Linux, WSL2)

On macOS, enable **System Settings > Accessibility > Dictation** and double-tap the dictation key to speak prompts instead of typing them.

## Terminal Shortcuts

| Key / Command | Action |
| --- | --- |
| `Shift+Tab` | Cycle permission / auto-accept edits mode |
| `#` | Save a rule or correction into memory (`CLAUDE.md`) |
| `!` | Run a bash command locally and inject its output into context |
| `@` | Add a file or folder directly into your prompt |
| `Esc` (once) | Stop Claude safely mid-action so you can redirect it |
| `Esc` (twice) | Rewind in conversation history |
| `Ctrl+O` | Toggle verbose / full tool output |
| `claude --resume` | Pick a previous session to continue |
| `claude --continue` | Resume the most recent session |

## Plain-English Prompt Patterns

* Spec interview before coding: `"I want to add [feature] but haven't pinned down the edge cases. Interview me with multiple-choice questions until you can write SPEC.md, then stop."`
* Plan before editing: `"Before editing anything, read src/auth/ and git history, propose a plan, and wait for my approval."`
* Git archaeology: `"Find where ClassName is instantiated and check git log to explain why funcName has these parameters."`
* Verification loop: `"Fix [bug]. Write a failing test first, fix it, run [single test command], show the raw output, and iterate until it passes."`
* UI mock implementation: Drag-and-drop or paste a screenshot into the terminal, ask Claude to build it, screenshot the rendered page with Playwright/Puppeteer, and iterate until it matches.
* Weekly standup: `"Check git log for my commits over the last 7 days and summarize what I shipped in 4 bullets."`

## Headless Scripts (`claude -p`)

Always set `--max-turns` and `--max-budget-usd` on unattended runs:

```bash
# Triage a log file and parse JSON output
cat error.log | claude -p "Find the root cause and top 3 fixes" \
  --output-format json \
  --max-turns 3 \
  --max-budget-usd 0.50 | jq -r '.result'

# Check uncommitted changes with tightly scoped tools
git status | claude -p "Flag risky uncommitted changes" \
  --allowedTools "Bash(git diff *)" \
  --output-format json \
  --max-turns 3 \
  --max-budget-usd 0.25
```

## Parallel Sessions (`--worktree`)

Run concurrent sessions on the same repo without edit collisions:

```bash
# Terminal 1
claude --worktree feature-auth

# Terminal 2
claude --worktree fix-billing
```

A gitignored `CLAUDE.local.md` only exists in the worktree where you created it. To share personal notes across worktrees, import a home-directory file (`@~/.claude/my-project-notes.md`).
