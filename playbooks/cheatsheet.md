# Claude Code Cheat Sheet

Quick reference for terminal shortcuts, built-in modes, plain-English prompts, headless `claude -p` scripts, and parallel `--worktree` sessions.

## One-Time Machine Setup

Run once inside any Claude Code session:

* `/terminal-setup` (enables `Shift+Enter` for newlines)
* `/theme` (light, dark, or daltonized theme)
* `/tui` (full-screen flicker-free terminal UI with clickable folded tool calls)
* `/voice` (built-in voice prompting; hold Spacebar to speak)
* `/auto-mode-setup` (configures trusted repos, buckets, and domains in `~/.claude/settings.json`)
* `/install-github-app` (enables `@claude` on GitHub issues and PRs)
* `/sandbox` (OS-level shell confinement on macOS, Linux, WSL2)

## Terminal Shortcuts and Built-In Commands

| Key / Command | Action |
| --- | --- |
| `Shift+Tab` | Cycle permission modes (`auto`, manual, `acceptEdits`, `plan`) |
| `#` | Save a rule or correction into memory (`CLAUDE.md`) |
| `!` | Run a bash command locally and inject its output into context |
| `@` | Add a file or folder directly into your prompt |
| `Esc` (once) | Stop Claude safely mid-action so you can redirect it |
| `Esc` (twice) | Rewind in conversation history |
| `Ctrl+O` | Toggle verbose / full tool output |
| `/remote-control` | Continue a local terminal session from mobile or web |
| `/code-review ultra` (or `/ultrareview`) | Multi-agent code review with finding verification |
| `/loop <interval> <prompt>` | Run a recurring prompt inside the current local session |
| `claude --resume` | Pick a previous session to continue |
| `claude --continue` | Resume the most recent session |

## Plain-English Prompt Patterns

* Outcome + exit criteria (default for modern models in Auto Mode): `"Implement [change]. Guardrails: [constraints]. Run [verification command], show raw output, and iterate until green."`
* Spec interview (when a human needs to review decisions first): `"I want to add [feature] but haven't pinned down the edge cases. Interview me with multiple-choice questions until you can write SPEC.md, then stop."`
* Live-app verification: Go beyond unit tests. Give Claude a way to launch and test the actual app (CLI, Playwright/Puppeteer, simulator, or screenshot comparison) and iterate until it works end to end.
* Git archaeology: `"Find where ClassName is instantiated and check git log to explain why funcName has these parameters."`
* Dynamic workflow (large multi-stage tasks): Add `"use a workflow"` to let Claude orchestrate parallel fan-out, verification, and summary agents inside its sandbox.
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

## Parallel Sessions, Cloud Sessions, and Routines

Run concurrent local sessions without edit collisions:

```bash
# Terminal 1
claude -w feature-auth

# Terminal 2
claude -w fix-billing
```

* A gitignored `CLAUDE.local.md` only exists in the worktree where you created it. To share personal notes across worktrees, import a home-directory file (`@~/.claude/my-project-notes.md`).
* Use **Cloud Sessions** for long unattended runs: each session gets a disposable VM without local `.env` or SSH keys, uses network secrets (never sent to the model), and keeps running with your laptop closed.
* Use **Routines** (cloud cron, GitHub webhook, or API trigger) for recurring repo maintenance (dead-code cleanup, bug triage, unifying duplicated abstractions) and enable **CI Autofix** so Claude fixes failed PR checks before human review.

## Maintenance (Every 6 Months or Major Model Upgrade)

Run `/doctor prompt-audit` and trim `CLAUDE.md` rules, skills, and hooks that newer models handle natively. To test what the bare model handles without prompt scaffolding, run an ablation session with `CLAUDE_CODE_SIMPLE=1 claude`.
