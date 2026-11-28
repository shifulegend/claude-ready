---
paths:
  - "src/api/**/*.{ts,tsx}"
  - "tests/api/**/*.test.ts"
---

# API Rules
- Validate all request bodies with Zod schemas in `src/api/schemas/`.
- Add an OpenAPI entry in `openapi.yaml` for every new endpoint (CI fails without it).
- Return structured errors using `ApiError` from `src/lib/errors.ts`.
