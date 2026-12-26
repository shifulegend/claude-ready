# claude-ready

Ships one manual Claude Code skill (`/claude-ready`) plus the templates it scaffolds into other repos. There is no build step and no runtime code.

## Commands
- Validate everything (a few seconds; there is no CI, run it before every push): `bash scripts/validate.sh`
- Lint shell: `shellcheck scripts/install.sh scripts/validate.sh`
- Preview an install without writing: `bash scripts/install.sh --global --dry-run`

## Conventions
- `templates/` holds example output for OTHER repos (pnpm, Prettier, `src/api/`). It is not this repo's config; this repo's real config is `.claude/settings.json`.
- Keep `.claude/settings.json` (this repo) separate from `templates/settings*.json`; changes to one do not imply changes to the other.
- Keep README, cheatsheet and SKILL.md in sync when behavior or version changes (`evals/evals.json` carries the version).
