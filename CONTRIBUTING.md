# Contributing to claude-ready

Keep changes small, practical, and easy to verify.

## Rules for changes

* Keep `skills/claude-ready/SKILL.md` under 120 lines and manual-only (`disable-model-invocation: true`).
* Keep `templates/CLAUDE.md` under 200 lines.
* Never add wildcarded execution wrappers (`Bash(npx *)`, `Bash(devbox run *)`, `Bash(docker exec *)`) to any `settings*.json` template.
* Always include `Read(./.env)` and `Edit(./.env)` in `permissions.deny` in every settings template.
* Do not add custom skills for workflows Claude Code already bundles (`/init`, `/doctor`, `/verify`, `/code-review`, `/ship`).

## Before opening a pull request

Run the validator locally:

```bash
bash scripts/validate.sh
```

It also runs the shell tests in `tests/`. If you change a template hook, `install.sh`, or a validator rule, add or update a test there.

If you change `SKILL.md` behavior, update `evals/evals.json` and test `/claude-ready` against at least one real repo.
