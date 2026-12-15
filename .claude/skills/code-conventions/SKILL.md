---
name: code-conventions
description: >-
    Use before writing or changing TypeScript in this repo (packages/cli, scripts/) — organization, naming, types,
    JSDoc. Not for the Swift app under Sources/, whose rules are in CLAUDE.md.
---

# Code conventions

## Paths

- `packages/cli` — `@powerups/cli`, the `powerups` binary. Bun runs `src/cli.ts` directly; there is no build step.
- `scripts/` — repo checks run by `bun run tests` (the Nx inputs guard).

## Decisions

- TypeScript is only tooling here; the product is Swift: `ARCHITECTURE.md#stack`.

## Commands

- `bun run typecheck`, `bun run lint:check`, `bun run format:check`, `bun run tests`.

Links in the document below are relative to `nzyme/docs/practice/`; package READMEs are `nzyme/packages/<pkg>/README.md`.

!`cat nzyme/docs/practice/code-conventions.md`
