# Security Policy

## Reporting a vulnerability

If you find a shell-injection bug in `scripts/install.sh`, an unsafe permission pattern in `templates/settings*.json`, or a prompt-injection flaw in `skills/claude-ready/SKILL.md`, report it privately via GitHub Security Advisories rather than opening a public issue.

## Safety model notes

* `permissions.deny` rules such as `Read(./.env)` and `Read(./.env.*)` block Claude Code's `Read` tool and common shell reads like `cat .env`, but do not stop arbitrary scripts from opening files directly. Include `**/.env` and `**/.env.*` for nested directories, and pair `deny` rules with `/sandbox` (strict mode for sensitive repos).
* Command hooks (`PostToolUse`, `PreToolUse`, `Stop`) run **outside `/sandbox`** with full user privileges. Review every hook command in `.claude/settings.json` before trusting a repository workspace.
