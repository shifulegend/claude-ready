<!-- Starter threat model. Writing down what you do and do not worry about helps Claude avoid both risky shortcuts and needless caution. -->

# Threat model

## What we protect
- Data and systems that matter (for example: customer PII, payment tokens, production database).

## Who we defend against
- Realistic attackers and mistakes (for example: an untrusted pull request, a leaked API key, a curious user).

## Trust boundaries
- Where untrusted input enters (requests, uploads, webhooks, MCP and connector content) and where it is checked.

## Accepted risks
- Risks we knowingly accept, and why, so they are not "fixed" by accident.

## Rules that always hold
- For example: secrets never in the repo, all SQL parameterised, every new endpoint authenticated.
