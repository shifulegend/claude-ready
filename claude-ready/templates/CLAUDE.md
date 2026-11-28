<!-- Keep under 200 lines. Only include facts Claude cannot infer by reading the codebase. -->

# Commands
- Install: `pnpm install`
- Single test: `pnpm vitest run path/to/file.test.ts`
- Full test suite: `pnpm test`
- Typecheck: `pnpm tsc --noEmit`
- Lint: `pnpm lint`

# Conventions
- Use error helpers in `src/lib/errors.ts`; never throw raw strings.
- `src/legacy/` is still live; do not copy its patterns into new code.

# Gotchas
- Integration tests require `DATABASE_URL` (see `.env.example`).
- Never hand-edit generated files in `src/gen/`; run `pnpm codegen`.
