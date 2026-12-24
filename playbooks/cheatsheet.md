# Claude Code Cheat Sheet

Quick reference for terminal shortcuts, built-in commands, plain-English prompts, headless `claude -p` scripts, cloud sessions and Projects, scheduled tasks, and review.

Commands below were checked against the Claude Code docs on 24 Dec 2026. Features marked beta or preview change often, and some need a particular plan.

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
| `Shift+Tab` | Cycle permission modes (`auto`, `default`, `acceptEdits`, `plan`; the order and the modes offered depend on your version and settings) |
| `!` | Run a bash command locally and inject its output into context |
| `@` | Add a file or folder directly into your prompt |
| `Esc` (once) | Stop Claude safely mid-action so you can redirect it |
| `Esc` (twice) | Clear the prompt draft, or rewind when the prompt is empty |
| `Ctrl+O` | Open the transcript viewer with full tool output |
| `/remote-control` | Continue a local terminal session from mobile or web |
| `/code-review <low\|medium\|high\|xhigh\|max\|ultra>` | Review the current diff at that effort (`--fix` applies findings, `--comment` posts them on a PR) |
| `/permissions` | Manage allow, ask, and deny rules, and review recent auto mode denials to fix wrong blocks |
| `/teleport` (or `/tp`) | Pull a cloud session into this terminal |
| `/schedule <description>` | Create or update a cloud scheduled task conversationally |
| `/loop <interval> <prompt>` | Run a recurring prompt inside the current local session |
| `claude --resume` | Pick a previous session to continue |
| `claude --continue` | Resume the most recent session |

## Plain-English Prompt Patterns

* Outcome + exit criteria (a good default for modern models): `"Implement [change]. Guardrails: [constraints]. Run [verification command], show raw output, and iterate until green."`
* Coworker brief, not a step list: state the goal, the scope, where the evidence lives, how thorough to be, how often, and how you will know it is done. Example: instead of scripting "run every test 5 times, write a results file, then ask me", say `"Find and fix the root causes of our flaky tests using CI history. Be exhaustive, open one PR per root cause, and do this weekly."` High level is not vague: keep guardrails and off-limits paths explicit.
* Measurable optimisation: `"Get p90 CI time under [target]. Profile first, change one thing at a time, show before and after numbers, and add a check so it does not regress."` Pair it with a verify step, and watch for a metric being gamed (for example, skipping tests to make CI faster).
* Explainer: `"Make an interactive explainer of how [system] works: main parts, data flow, key decisions and tradeoffs. Then answer my follow-up questions."` For a review, ask what changed, what could break, and what to review first. Fluent explanations can be wrong, so check claims against the code and the diff.
* Spec interview (when a human needs to review decisions first): `"I want to add [feature] but haven't pinned down the edge cases. Interview me with multiple-choice questions until you can write SPEC.md, then stop."`
* Live-app verification: Go beyond unit tests. Give Claude a way to launch and test the actual app (CLI, Playwright/Puppeteer, the Claude Chrome extension, a simulator, or a Docker service) and iterate until it works end to end. Run `/verify`: it records the steps as a `verify` skill in `.claude/skills/verify/SKILL.md` (per package in a monorepo, and you can keep several, nested). Ask for an evidence report: what ran, what it showed, what failed.
* Git archaeology: `"Find where ClassName is instantiated and check git log to explain why funcName has these parameters."`
* Ask bigger: instead of fixing one test, fix all of them and keep them fixed; instead of one bug, work through the bug queue and verify each fix; instead of one component, design the whole system and check with you on key architecture decisions. Keep a list of prompts that failed and retry them every month or two, because newer models often succeed.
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

## Projects, Cloud Sessions, and Tag

* **Projects (availability depends on your plan and admin; check the Projects item at claude.ai/code):** one conversation that runs a stream of related tasks as parallel cloud threads, which come back to you only when blocked. Start one from the Projects item at claude.ai/code or in the desktop app's Code tab. Where it is offered, an organization Owner may need to turn it on. It needs code on github.com with push access and the Claude GitHub App installed. A project uses your plan faster than one session.
* **Cloud sessions:** `claude --cloud "<task>"` starts one from the terminal (`--remote` is the old name), and `claude --teleport` or `/tp` pulls one back. The cloud clones your GitHub remote, so push first. Sessions keep running with your laptop closed, which removes the local pain points: keeping the laptop open, juggling checkouts and stale worktrees, and parallel builds crashing the machine. Keep local sessions for jobs tied to your machine.
* **Tag (Claude Tag in Slack):** set up by a workspace admin. Availability depends on your plan; check with your admin.

What cloud threads, cloud sessions, and scheduled tasks load from the repo:

| Loaded | Not loaded |
| --- | --- |
| `CLAUDE.md`, `.claude/CLAUDE.md`, `.claude/rules/` (path-scoped rules load when matching files are read) | `.mcp.json` servers (use claude.ai connectors instead) |
| Skills, agents, and commands committed under `.claude/` | `.claude/settings.json` permission rules, hooks, and `env` |

So put rules that must hold everywhere in `CLAUDE.md`, set secrets and network access in the cloud environment (never in the repo), and give cloud work only the connectors it needs.

## Parallel Local Sessions

Run concurrent local sessions without edit collisions:

```bash
# Terminal 1
claude -w feature-auth

# Terminal 2
claude -w fix-billing
```

* A gitignored `CLAUDE.local.md` only exists in the worktree where you created it. To share personal notes across worktrees, import a home-directory file (`@~/.claude/my-project-notes.md`).
* The older style of five terminal tabs, each with its own checkout, still works, but Projects and cloud sessions are often a better fit for long or parallel work.

## Scheduled Tasks (formerly Routines)

Research preview on Pro, Max, Ultra, Team, and Enterprise. Create them at claude.ai/code/routines, in the desktop app, or with `/schedule`. Triggers: a schedule, an API call, or a GitHub event. Runs count against your usage, all your connectors are included by default (remove the ones a task does not need), and Claude works on `claude/` branches. Use `/loop` instead for a repeating prompt inside an open local session.

Write each prompt so it stands alone: scope, evidence, done check, and "open a PR, never merge". Click **Run now** once and read the result before you trust the schedule. Weekly maintenance ideas:

| Task | Prompt sketch |
| --- | --- |
| Dead code | Find unused exports and files with evidence (no references, no dynamic imports), remove them in one PR with tests green. |
| Fuzzing | Fuzz [entry point] for crashes, reduce each crash to a failing test, fix it, one PR per root cause. |
| Shipped experiments | Inline flags that have been fully on for 30 days, delete the off paths, keep tests green. |
| Flaky tests | Use CI history to find flaky tests, fix root causes rather than adding retries, report what changed. |
| CI speed | Profile the slowest CI jobs, cut p90 time with caching or splitting, show before and after timings. |
| Bundle size | Measure the bundle, remove or lazy-load the largest avoidable parts, show the size diff. |
| Docs drift | Compare merged PRs since the last run with the docs, open a PR fixing stale pages. |

## Review Ladder

1. `/code-review <effort>` in your session before you push (`low` for a quick pass).
2. `/ship` to open the PR, review it, and watch checks and comments; `/steward` to watch a PR that is already open. Both run locally (Claude Code v2.1.333+ for GitHub) and count toward your usage. `/ship` can push even when `Bash(git push *)` is an ask rule; only a deny rule stops it.
3. Claude Ship for a whole organization: Code Review on every PR, plus PR Steward and Claude Approvals. An admin sets it up. Availability, tiers, and billing vary, so ask your admin before relying on it.

Automated review is a strong first pass, not a sign-off. A person still checks risky or high-stakes changes and does the merge.

## Context: MCP and Principles

* When Claude makes a wrong call, ask what context it was missing, then connect that source (issue tracker, logs, metrics, docs, chat). Start read-only, and treat content from tickets, chat, docs, and logs as untrusted input.
* Local sessions use `.mcp.json` (HTTP servers need `"type": "http"`; keep secrets in environment references, never literal). Cloud threads and scheduled tasks use your claude.ai connectors instead.
* Optional principles files help teammates and Claude make the same calls: `docs/PRODUCT.md`, `docs/DESIGN.md`, and `docs/SECURITY.md` as a threat model, so Claude neither takes risky shortcuts nor acts overly cautious. Starters live in `templates/docs/`. Update them when scope changes.

## Unattended Work

* Use cloud sessions or scheduled tasks for long unattended runs: each cloud session gets a disposable VM without your local `.env` or SSH keys, uses network secrets that are never sent to the model, and keeps running with your laptop closed.
* Use `/autofix-pr` to have a cloud session watch a PR and push fixes when CI fails or reviewers comment.

## Maintenance (Every 6 Months or Major Model Upgrade)

Run `/doctor prompt-audit` and trim `CLAUDE.md` rules, skills, and hooks that newer models handle natively. To test what the bare model handles without prompt scaffolding, run an ablation session with `CLAUDE_CODE_SIMPLE=1 claude`. A bolder option, reported from the Claude Code team: delete the scaffolding and turn off MCP servers you rarely use, then add back only what fixes a failure you see more than once.

## Then and Now

How the advice from the Claude Code team moved between January and December 2026 (Boris Cherny's threads of 2 Jan and 23 Dec 2026; paraphrased):

| January 2026 | December 2026 |
| --- | --- |
| Five terminal tabs, each with its own checkout | A few Projects, each with one big task; Tag in Slack for the rest; local CLI only for machine-tied jobs |
| Plan mode first, then auto-accept edits | Auto mode in repos you trust, with `/permissions` to correct wrong blocks; default or plan mode in repos you do not control, and plan when the work is risky |
| Custom slash commands and checker subagents | Built-in skills (`/verify`, `/code-review`, `/ship`) and orchestrated threads |
| Long tasks in a background agent | Cloud sessions and scheduled tasks |
| Verify your work | Still the most important habit: a `verify` skill per surface |
| A shared `CLAUDE.md`, add a rule after each mistake | Still applies, plus regular pruning |

He notes there is no single right setup, and many colleagues still prefer the CLI.
