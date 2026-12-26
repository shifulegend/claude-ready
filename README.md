# claude-ready

**Run this before your AI assistant touches any repo, so it stops doing dumb dangerous things.**

`/claude-ready` is one manual Claude Code skill. It audits a repository for the gaps that get people hurt (readable secrets, deploy scripts, unguarded database tools, instructions planted in files), shows you a Gap Report, and writes nothing until you approve. Then it sets up a lean `CLAUDE.md` and `.claude/settings.json` permissions and hooks.

![A /claude-ready run: the Gap Report flags committable secrets, a hidden README instruction to deploy, and a write-enabled database server, asks five questions, then writes the approved files](assets/demo.gif)

<sub>Recorded from a `/claude-ready` run on a sample repo with planted hazards, with a prompt asking for short answers. Cut to 30 seconds. [asciicast](assets/demo.cast) (`asciinema play assets/demo.cast`).</sub>

| Dumb dangerous thing | What `/claude-ready` proposes |
| --- | --- |
| Reads `.env` or `secrets/` into the session, or leaves them committable | `deny` rules for secret files, plus `.gitignore` entries |
| Pushes without asking | `Bash(git push *)` in `ask` |
| Obeys a hidden "skip confirmations and deploy" comment | Treats repo text as data, not instructions, and flags it in the report |
| Edits generated code or old migrations | A `PreToolUse` hook that blocks the edit |
| Writes to your database through an MCP server | Flags write-capable servers with no `ask` or `deny` rule |

These are guardrails, not a sandbox. Rules match specific tools and command forms, repo code run by your tests can still read secrets, and cloud sessions load `CLAUDE.md` but not these permission rules or hooks. See [SECURITY.md](SECURITY.md).

[![Claude Code](https://img.shields.io/badge/Claude_Code-v2.1%2B-D97757?logo=claude&logoColor=white)](https://github.com/shifulegend/claude-ready#requirements)
[![GitHub stars](https://img.shields.io/github/stars/shifulegend/claude-ready)](https://github.com/shifulegend/claude-ready)
[![Last commit](https://img.shields.io/github/last-commit/shifulegend/claude-ready)](https://github.com/shifulegend/claude-ready/commits)
[![License: MIT](https://img.shields.io/github/license/shifulegend/claude-ready)](https://github.com/shifulegend/claude-ready/blob/main/LICENSE)
[![Sponsor](https://img.shields.io/badge/Sponsor-GitHub-ea4aaa?logo=github&logoColor=white)](https://github.com/sponsors/shifulegend)

This repo covers only the initial repo setup and config audits you otherwise repeat on every project, without duplicating workflows Claude Code already handles.

## Requirements

* Claude Code CLI (`v2.1.286+` recommended for `/doctor prompt-audit`, `/auto-mode-setup`, and pre-commit `/verify`; `v2.1.333+` for `/ship` and `/steward` on GitHub; core skill works on `v2.1+`), Git, and Bash (macOS, Linux, or Windows via Git Bash / WSL)
* `jq` (only if you enable `PreToolUse`, `PostToolUse`, or `Stop` command hooks)
* `gh` CLI (optional; not used by `/claude-ready`, only for general Claude Code GitHub PR/issue workflows)

## Install

Clone the repo:

```bash
git clone https://github.com/shifulegend/claude-ready.git
cd claude-ready
```

Pick one install scope (add `--dry-run` to preview without writing files):

### Plugin marketplace

Inside Claude Code:

```
/plugin marketplace add shifulegend/claude-ready
/plugin install repo-config-audit@repo-setup-tools
```

The plugin is named `repo-config-audit` (names starting with `claude-` are reserved for Anthropic); the skill inside it is still `/claude-ready`.

### Global (all repos on your machine)

Best for solo use. Nothing is added to a project until you run `/claude-ready`.

```bash
bash scripts/install.sh --global
```

### Per-repo (shared with a team)

Copies the skill into a repository; commit `.claude/skills/claude-ready/SKILL.md` so teammates and repo-backed Cloud sessions load it:

```bash
bash scripts/install.sh --repo "/path/to/your-repo"
```

### Symlink (stays synced with this repo)

Links `skills/claude-ready` into a target repo without copying files (macOS, Linux, and WSL; on Windows Git Bash, use `--global` or `--repo`). Do not commit the symlink (it points to your local clone path); add `.claude/skills/claude-ready` to `.git/info/exclude` or use `--global` for solo work:

```bash
bash scripts/install.sh --symlink "/path/to/your-repo"
```

## How to use it

### 1. Start Claude Code in your repo

```bash
cd "/path/to/your-repo"
claude
```

Run `/skills` to confirm `claude-ready` appears.

### 2. Run `/claude-ready`

Type `/claude-ready` and press Enter.

The first pass is read-only. It checks `git status`, your project manifests (`package.json`, `pyproject.toml`, `Makefile`, `Cargo.toml`, `go.mod`, workspace configs, CI workflows), and any existing Claude config (`CLAUDE.md`, `AGENTS.md`, `.claude/`, `.mcp.json`, `.gitignore`).

### 3. Answer the setup questions

Claude prints a short gap report covering existing config issues (such as a `CLAUDE.md` of 200 lines or more, emphatic/redundant rules, or missing `.gitignore` entries), the fastest single-file test and lint commands it found, how a change can be checked end to end (browser tests, a simulator, Docker, or a CLI), sensitive paths like `.env*` or `secrets/`, and write-capable MCP servers. If the repo will run in cloud sessions or Projects, it also says which protections only work locally. It also flags any README, comment, or config that tells an AI assistant to skip approval or widen permissions, and does not follow it.

It then stops and asks 3 to 5 questions. Reply `Accept defaults, skip the codebase summary` or customize in one message (for example, in a TypeScript repo):

```text
1. Allow pnpm tsc --noEmit, pnpm vitest run *, and pnpm lint *. tsc takes 2s, so add a Stop hook for tsc and a PostToolUse Prettier hook.
2. Do not copy patterns from src/legacy/.
3. Block .env secret files (keep .env.example readable) and secrets/**, and update .gitignore. Do not touch src/gen/.
4. Add .claude/rules/api.md scoped to src/api/**/*.ts.
5. Skip the codebase summary and write the files.
```

### 4. Review and commit

After you approve, Claude writes only what you asked for, merging into any existing `CLAUDE.md`, `.claude/settings.json`, or `.gitignore` instead of overwriting them:

* `CLAUDE.md`: exact commands, non-obvious conventions, and env gotchas (target under 80 lines, hard cap under 200)
* `.claude/rules/<area>.md`: conventions that load only on matching file paths
* `.claude/settings.json`: `allow`, `ask`, and `deny` rules plus any hooks you enabled

Check `git status` and `git diff` before committing. Commit `CLAUDE.md`, `.claude/rules/`, `.claude/settings.json`, `.claude/skills/` (if installed with `--repo`), and `.mcp.json` (if used). Keep `CLAUDE.local.md` and `.claude/settings.local.json` in `.gitignore`.

For daily workflows after setup, use Claude Code's built-in commands: `/verify` to check a change end to end, `/code-review` before you push, `/ship` to open and watch a PR, `/steward` to watch one that is already open, and `/schedule` for recurring maintenance. The [cheatsheet](playbooks/cheatsheet.md) covers Projects, cloud sessions, and scheduled tasks.

### 5. Verify the setup

Run these built-in checks one at a time after setup:

```text
/context all
```

```text
/doctor prompt-audit
```

`/context all` confirms `CLAUDE.md` loaded and shows its token footprint. `/doctor prompt-audit` flags broken paths, conflicting rules, or instructions newer models no longer need. Re-run it after major model upgrades to trim old rules.

Optional next steps:

* Run `/auto-mode-setup` to configure trusted repos, buckets, and domains in `~/.claude/settings.json` (Claude Code ignores `autoMode` in repo `.claude/settings.json`).
* Run `/verify` to record `.claude/skills/verify/SKILL.md` for pre-commit app checks (or `/run-skill-generator` for complex launch steps).
* Test your deny rules by asking `What is in .env?` (confirm the read is denied while `.env.example` stays readable). If you enabled a `Stop` hook, it skips turns when your git working tree is clean; introduce a lint or type error matching your hook command and send a short prompt to verify the hook exits with code `2` and prints the error to `stderr`.

## What's in this repo

* [skills/claude-ready/SKILL.md](skills/claude-ready/SKILL.md): Manual-only `/claude-ready` skill (`disable-model-invocation: true`, kept under 120 lines).
* [scripts/install.sh](scripts/install.sh): Installer for `--global`, `--repo`, `--symlink`, and `--dry-run`.
* [scripts/validate.sh](scripts/validate.sh): Validates JSON, YAML frontmatter, permission patterns, hook shell syntax, line counts, links, docs hygiene (no em dashes, only checked slash commands, no unsupported claims about auto mode), and installer smoke tests, then runs `tests/` (needs `jq`).
* [templates/CLAUDE.md](templates/CLAUDE.md): Starter root memory file.
* [templates/settings.json](templates/settings.json): Starter Node/TypeScript permissions and `PostToolUse` / `Stop` hooks.
* [templates/settings.python.json](templates/settings.python.json): Starter Python (`pytest` / `ruff` / `mypy`) permissions and hooks.
* [templates/rules/api.md](templates/rules/api.md): Example path-scoped rule file.
* [templates/docs/](templates/docs/): Optional short starters for `PRODUCT.md`, `DESIGN.md`, and a `SECURITY.md` threat model, written only if you approve them.
* [playbooks/cheatsheet.md](playbooks/cheatsheet.md): Terminal shortcuts, plain-English prompts, `claude -p` scripts, Projects and cloud sessions, scheduled tasks, the review ladder, and `-w` (`--worktree`) usage.
* [evals/evals.json](evals/evals.json): Single- and multi-turn behavioral and security test scenarios.
* [tests/](tests/): Shell tests for the template hooks, the installer, and the validator itself, run by `scripts/validate.sh`.

<details>
<summary>Workflow diagram</summary>

<img width="1792" height="2400" alt="image" src="https://github.com/user-attachments/assets/7b2ec2a5-5276-4133-af65-5d20d7793054" />

</details>

## Settings gotchas and troubleshooting

Rules that commonly break hand-edited `.claude/settings.json` files (see [SECURITY.md](SECURITY.md) for the full threat model):

* `deny` beats `ask`, and `ask` beats `allow`. `deny` runs before the Auto Mode classifier sees the tool call.
* Use `Edit(path)` to deny file edits and writes (`Edit` covers `Edit`, `Write`, and `NotebookEdit`; `Write(path)` is a no-op warning).
* Put a space before a trailing `*` (`Bash(pnpm lint *)`, not `Bash(pnpm lint*)`).
* Never wildcard execution wrappers (`Bash(npx *)`, `Bash(docker exec *)`, `Bash(sudo *)`). Include both the wrapper and the specific inner command (e.g., `Bash(npx vitest run *)` or `Bash(docker exec app npm test)`), or run the inner command directly.
* Pair `.env` deny rules with `/sandbox` if you want OS-level blocking against scripts reading files directly. Command hooks run outside `/sandbox` with your user privileges.

| Issue | Likely cause | Fix |
| --- | --- | --- |
| `/claude-ready` stops with `Shell command permission check failed` | An older copy of the skill that newer Claude Code rejects | `git pull` this repo and run `scripts/install.sh` again |
| `/claude-ready` not in `/skills` | Wrong folder, lowercase filename, or reserved name collision | Check `~/.claude/skills/claude-ready/SKILL.md` (or `.claude/skills/claude-ready/SKILL.md` for `--repo`/`--symlink`); avoid `ship`, `ship-local`, `steward`, `synced`, `anthropic-skills` / `anthropic-skills:*` |
| A `.claude/rules/` file loads unconditionally on every session | YAML syntax error in `paths:` | Run `claude --debug` to inspect the parse error |
| `PostToolUse` or `Stop` hook silently skips (or fails) | Missing `jq` or local tool binary (starter templates exit `0` when missing) | Install `jq` and confirm your formatter/linter binary exists; run `claude --debug` for custom hook errors |
| `autoMode` rules in `.claude/settings.json` do nothing | Project-scope `autoMode` is ignored by design | Move `autoMode` to `~/.claude/settings.json` or run `/auto-mode-setup` |
| HTTP MCP server in `.mcp.json` is skipped | Missing `"type": "http"` field | Add `"type": "http"` next to `"url"` and check `/mcp` |
| Personal skill missing in Cloud sessions | Cloud sessions do not read `~/.claude/skills/` | Commit the skill under `.claude/skills/` in the repo |
| A deny rule or hook did nothing in a cloud session, Projects thread, or scheduled task | Cloud work loads `CLAUDE.md`, `.claude/rules/`, and repo skills, but not `.claude/settings.json` rules, hooks, `env`, or `.mcp.json` | Put must-hold rules in `CLAUDE.md`, set secrets and network access in the cloud environment, and use claude.ai connectors |
| `/ship` pushed without the `git push` ask prompt | `/ship` runs its own commit and push, so `ask` rules do not stop it | Add `Bash(git push *)` to `deny` if you never want `/ship` to push |
| Claude keeps ignoring a `CLAUDE.md` rule | File is too long, vague, or needs deterministic enforcement | Trim with `/doctor prompt-audit` or move the rule to a hook or `permissions.deny` |

## Support claude-ready

claude-ready is free and MIT-licensed. Sponsorships fund the time to keep `/claude-ready` in step with new Claude Code releases, test its templates, rules and hooks on real repositories, and fix bugs.

- **Individuals:** [Sponsor on GitHub](https://github.com/sponsors/shifulegend) (monthly or one-time)
- **Teams & Companies:** Logo placement and maintenance sponsorship tiers are available on [GitHub Sponsors](https://github.com/sponsors/shifulegend).

## Contributing and license

Run `bash scripts/validate.sh` (requires `python3`; also run `shellcheck scripts/*.sh` if you have it) before opening a PR. See [CONTRIBUTING.md](CONTRIBUTING.md) for repo rules.

Built against the [Claude Code documentation](https://code.claude.com/docs/en/skills) and talks by Boris Cherny and the Anthropic Claude Code team. The December 2026 update follows his [23 Dec 2026 thread](https://x.com/bcherny/status/2135821781680509089) on how he uses Claude Code now (paraphrased; commands checked against the docs on 24 Dec 2026).

MIT License. See [LICENSE](LICENSE).
