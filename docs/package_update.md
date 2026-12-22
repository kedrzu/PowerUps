# Package Update Notes

Last updated: 2026-12-22

The scope of the scheduled run is in `.claude/schedules/update-packages.md`. Constraints on nzyme's own
dependencies are in `nzyme/docs/package_update.md`.

## General Rules

Persistent constraints that hold whatever the version: couplings ("update only together with Y",
"must match the version X bundles"), the reason behind each root `overrides` entry, and the
project's own procedures — how to collapse duplicate dependency trees, which bumps need a rebuild or
a restart. A version pinned outside the package manager and how to bump it goes in `UPDATES.md`,
not here. One `###` per package. Remove an entry only when its constraint is gone.

### The toolchain shared with nzyme

`@types/bun` (with its `overrides` entry, the `bun-types` patch and `packageManager`),
`@typescript/native-preview`, `oxlint`, `oxlint-tsgolint`, `oxfmt`, `eslint` and `nx` stay at the
versions the pinned nzyme's root `package.json` declares, and move only with the `nzyme` pin. How the
Bun set moves in lockstep: `nzyme/docs/package_update.md` → "@types/bun / bun-types /
`packageManager`".

### eslint-plugin-package-json

Only this root declares it here, so it moves on its own, but nzyme's lint resolves this copy too. After
a bump, also run `eslint .` in `nzyme/`. `bun run lint:nzyme` cannot finish: nzyme's `lint:check` ends
with `knip`, which only nzyme's root installs (`knip: command not found`, seen 2026-12-22), after its
oxlint and ESLint steps have run.

### Never a bare `bun update`

It moves the locked versions of nzyme's packages as well, past the walls recorded in nzyme's notebook.
Edit the version in the root `package.json` and run `bun install`.

## Known Issues

Version-specific failures from past attempts. Never retry a listed version; delete the entry when a
newer version fixes it. One `###` per package and attempted version, with the fields **Problem**,
**Error**, **Status** (skip | needs-migration | regression-bug | incompatible | blocked-by-<dep> |
blocked-by-nzyme) and **Notes**.
