# Security Policy

## Reporting a vulnerability

If you find a shell-injection bug in `scripts/install.sh`, an unsafe permission pattern in `templates/settings*.json`, or a prompt-injection flaw in `skills/claude-ready/SKILL.md`, report it privately via GitHub Security Advisories rather than opening a public issue.

## Safety model notes

* **`permissions.deny` runs before Auto Mode:** In Anthropic's August 2026 evaluation, humans caught 14% of clearly dangerous commands and Auto Mode's classifier blocked 89%. `permissions.deny` rules are checked deterministically before the Auto Mode classifier sees the tool call. Use `permissions.deny` for any action you cannot roll back (such as reading a secret into the session transcript).
* **`.env` deny rules vs. `.env.example`:** The default templates deny explicit secret variants (`.env`, `.env.local`, `.env.development`, `.env.production`, `.env.staging`, `.env.test`, and `**/` equivalents) using `Read(...)` and `Edit(...)` so `.env.example` stays readable (`Edit(path)` covers `Edit`, `Write`, and `NotebookEdit`; `Write(path)` is a no-op warning in Claude Code). These rules block Claude Code's built-in file tools and common shell reads like `cat .env`, but do not stop arbitrary scripts or test dependencies from opening files directly.
* **Local `/sandbox` and SSH keys:** Pair `permissions.deny` with `/sandbox` (strict mode for sensitive repos) so the OS enforces read/write/network limits on child processes (such as `npm test` or `pytest`). On local machines, also deny read access to `~/.ssh/**` if needed, or run long autonomous sessions in Cloud Sessions with network secrets.
* **Hooks run outside `/sandbox`:** Command hooks (`PreToolUse`, `PostToolUse`, `TaskCompleted`, `Stop`) run outside `/sandbox` with your full user privileges. Review every hook command in `.claude/settings.json` before trusting a repository workspace.
* **`autoMode` scope boundary:** Claude Code intentionally ignores `autoMode` blocks in repo `.claude/settings.json` and `.claude/settings.local.json` so untrusted repos cannot inject allow rules. Configure `autoMode` only in `~/.claude/settings.json` (or via `/auto-mode-setup`).
* **Self-scheduled loops:** If your team does not want Claude creating background `/loop` cron jobs autonomously, disable the `CronCreate` tool in settings.
