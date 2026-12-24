<!-- Keep under 200 lines. Only include facts Claude cannot infer by reading the codebase. -->
<!-- Cloud sessions, Projects threads, and scheduled tasks read this file but skip .claude/settings.json rules and hooks, so put rules that must hold everywhere here. -->
<!-- Every six months, delete what newer models no longer need and add back only rules for failures that recur. -->

# Commands
- Install: `pnpm install`
- Single test: `pnpm vitest run path/to/file.test.ts`
- Full test suite: `pnpm test`
- Typecheck: `pnpm tsc --noEmit`
- Lint: `pnpm lint`
- Verify end to end: run `/verify`; its steps live in `.claude/skills/verify/SKILL.md`.

# Conventions
- Use error helpers in `src/lib/errors.ts`; never throw raw strings.
- `src/legacy/` is still live; do not copy its patterns into new code.

# Gotchas
- Integration tests require `DATABASE_URL` (see `.env.example`).
- Never hand-edit generated files in `src/gen/`; run `pnpm codegen`.

<!-- Optional, only if you created them:
# Principles
- Product principles: `docs/PRODUCT.md`
- Design principles: `docs/DESIGN.md`
- Threat model: `docs/SECURITY.md`
-->
