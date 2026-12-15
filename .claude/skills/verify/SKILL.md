---
name: verify
description: >-
    Prove a change in PowerUps works: the scoped checks while iterating and the full protocol before done (Swift
    lint and tests, tooling typecheck, lint, format, tests), plus the manual pass a feature needs. The dev pipeline
    relies on it; use it when asked to verify or make it green.
---

# Verify

This is the dev plugin's `verify` contract (Scoped and Full).

## The laws

- **No completion claim without fresh evidence** from commands run in this session.
- **Every red is yours:** make it green, or stop and ask when the fix is out of scope.
- **An implausibly fast green is not green:** a 0 s run did not run anything; read the log.
- **A feature is not verified by tests.** After a change in `Sources/PowerUps/Features/` or `System/`, run
  `make install` and ask Michał to go through "Manual verification" in `README.md`; until someone has clicked, say
  it is untested by hand.

Wrap every check in `bun nzyme quiet-run <command>`: one line on success, the errors and a tail on failure, the full
log in `.context/cmd-logs/`. A fresh checkout runs `zsh setup.sh` first.

## Scoped — after each task

By what the change touched:

- **Swift** (`Sources/`, `Tests/`, `project.yml`): `bun run format` (rewrites, never hand-format), then
  `bun nzyme quiet-run make lint` and `bun nzyme quiet-run make test`. After a `project.yml` change, `make gen`
  first.
- **TypeScript** (`packages/`, `scripts/`): `bun nzyme quiet-run bun run typecheck`,
  `bun nzyme quiet-run bun run tests`, and `bun run lint` (fixes) on the changed files' area.
- **The design file** (`design/*.pen`): `bun nzyme quiet-run bun pen check`.
- **Markdown, config only:** `bun nzyme quiet-run bun run lint:check` and `bun nzyme quiet-run bun run format:check`.

## Full — once, when all work is done

CI's two jobs (`.github/workflows/build.yml`), in order; fix each failure before moving on:

1. `bun nzyme quiet-run bash setup.build.sh`
2. `bun nzyme quiet-run bun run typecheck`
3. `bun nzyme quiet-run bun run lint:check` — fix with `bun run lint`; never disable a rule to pass.
4. `bun nzyme quiet-run bun run format:check` — fix with `bun run format`.
5. `bun nzyme quiet-run bun run tests:full`
6. `bun nzyme quiet-run make lint`
7. `bun nzyme quiet-run make test`

Then the manual pass above when a feature changed, and `git status --porcelain`: nothing generated
(`PowerUps.xcodeproj`, `tsconfig.json`) may appear, and formatting fixes must be committed.

## Troubleshooting

- Accessibility grant stuck on the Debug build: `tccutil reset Accessibility dev.kedrzu.PowerUps.dev`.
- Phantom TypeScript errors: `bun x tsgo --build --clean && bun run typecheck`.
- Dependency trouble: `bun run reinstall`.
