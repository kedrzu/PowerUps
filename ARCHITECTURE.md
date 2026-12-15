# PowerUps architecture

PowerUps is a macOS menu-bar app with small, separately switchable improvements to macOS, for one
person's own machine. The app is Swift, built by Xcode; around it the repo keeps a small Bun workspace
that is only tooling (lint, format, the design file's commands) and never ships with the app. How each
PowerUp works and why: `README.md` and `docs/spec.md`.

## Stack

- **App:** Swift 6 with complete strict concurrency, AppKit + SwiftUI, macOS 26+, no external
  dependencies.
- **Project:** XcodeGen; `project.yml` is the source of truth and `PowerUps.xcodeproj` is generated
  and gitignored. The `Makefile` is the entry point for every Xcode action.
- **Tooling:** Bun workspaces with TypeScript (ESM), the `@nzyme/*` packages built from source from
  the `nzyme/` git submodule, Nx to build them.
- **Design:** designed in Pen, in `design/powerups.pen` (created by the first design round), merged
  node by node by the `bun pen merge` driver and checked by `bun pen check` in lint.

## Layout

|Path|Owns|
|-|-|
|`Sources/PowerUps`|the app: `App/` composition root, `Core/` pure logic (Foundation and CoreGraphics only, guarded by a test), `System/`, `Features/`, `UI/`|
|`Tests/PowerUpsTests`|XCTest unit tests, hosted by the app|
|`packages/cli`|`@powerups/cli`, the `powerups` binary: registers nzyme's `pen` and `secrets` commands, run as `bun pen …` and `bun secrets …`; no build step|
|`scripts/`|repo checks run with the TypeScript tests (the Nx inputs guard); `dist.sh`, the signed and notarized release build|
|`design/`|the Pen file and the design logs (`design/<feature>.md`)|

## Tooling and workflow

- **Setup:** `zsh setup.sh` — registers the Pen merge driver, catches a worktree up with
  `origin/main`, checks out the nzyme submodule at its pin, runs `setup.build.sh` (install, nzyme CLI,
  generated tsconfigs, `tsgo --build`), generates the Xcode project, installs the Claude Code plugins
  and builds the code index. Paseo runs it for every worktree (`paseo.json`).
- **Checks:**
  - Swift: `make lint` (swift-format, strict, rules in `.swift-format`), `make test`; `bun run format`
    also runs `make format`.
  - Tooling: `bun run typecheck`, `bun run lint:check` (oxlint, ESLint for Markdown and
    `package.json`, `bun pen check`), `bun run format:check` (oxfmt, Markdown), `bun run tests:full`.
  - CI (`.github/workflows/build.yml`) runs on every pull request: `Build` on Ubuntu runs the tooling
    checks, `Swift` on a macOS 26 runner runs `make lint`, `make test` and a
    Release build, unsigned.
  - Releases (`.github/workflows/release.yml`, on every push to `main`): the version from the
    Conventional Commits, Developer ID, notarized, published on GitHub Releases and in the Homebrew
    tap; `pr-title.yml` guards the PR title that decides it. Steps and secrets: `docs/RELEASING.md`.
- **Manual verification:** a feature lives in other processes, so a change in `Features/` or
  `System/` is done only after `make install` and the "Manual verification" list in `README.md`,
  clicked through by a person.
- **Git:** every change goes through a pull request, squash-merged; Conventional Commits in English,
  and the PR title becomes the squash commit. The nzyme pin moves only inside a task's PR.
- **Package updates:** a Paseo schedule on this machine runs `/dev:update-packages` every Tuesday
  at 09:00 (Europe/Warsaw), following `.claude/schedules/update-packages.md`. It is created per
  machine.
- **Agents:** `CLAUDE.md`, the skills under `.claude/skills/` (`ui-design` for the Pen file,
  `code-conventions` for the TypeScript tooling), and the plugins enabled in `.claude/settings.json`.

## Decisions

- **Bun and nzyme are tooling only, never the app's runtime.** The app is a native Mac app; the
  workspace exists for the repo's lint, format, design and agent tooling shared with the other repos.
- **The Swift code is formatted and linted by swift-format,** the formatter that ships with Xcode,
  with 4-space indentation and 120-column lines to match the rest of the repo.
- **CI runs the Swift tests on a macOS runner.** Xcode exists only on macOS; the job builds unsigned,
  since the Accessibility grant that needs a stable signature matters only on a real machine.
- **The designated requirement names the team, not the certificate,** so the Accessibility grant
  survives certificate renewal: `docs/decisions/team-scoped-designated-requirement.md`.
- **Release secrets live in the secret store** (`bun secrets`, Bitwarden, prefix `POWERUPS_`), the
  only readable copy; the GitHub secrets are set from it.
- **No branch protection on GitHub.** The repo is private on the free plan, which has no rulesets;
  agents are kept off `main` by `.claude/git.json`.
- **Repo skills cover only design and TypeScript conventions.** nzyme's `ioc`, `logging` and
  `testing` practices are for TypeScript application code, which this repo does not have.
- **Code, comments, docs and commits are in English; the app's user-facing strings are Polish**
  (`developmentLanguage: pl`).
- **The `discord` and `gmail` plugins are not enabled.** They are personal tools, not this project's.
