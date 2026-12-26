---
paths:
  - "templates/**"
---

# Template Rules
- These files are shipped examples for target repos, not live config for this repo.
- Keep `templates/CLAUDE.md` under 200 lines.
- Every `templates/settings*.json` must deny `Read(./.env)` and `Edit(./.env)` (plus the other `.env` variants and `./secrets/**`).
- Never add wildcarded execution wrappers (`Bash(npx *)`, `Bash(devbox run *)`, `Bash(docker exec *)`, `Bash(sudo *)`, `Bash(bash *)`, `Bash(sh *)`, `Bash(env *)`).
- Hook commands must exit `0` when `jq` or the tool is missing, and use `--` before `"$f"`.
