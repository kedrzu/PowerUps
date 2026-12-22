# Dependency Health

Last full review: 2026-12-22

Direct dependencies of this repository's own workspaces that were deprecated, renamed or abandoned, found
by the registry `deprecated` check or the monthly full review. The update run never migrates one; it raises
each finding until the owner decides. One `###` per package with the fields below. A decided finding is
raised again only when its situation changes; a `pending` one goes into every run report. nzyme's
dependencies are reviewed in `nzyme/docs/dependency-health.md`.

### @typescript/native-preview

- **Found**: 2026-12-22 — full review
- **Used in**: the root (`tsgo`, the whole typecheck)
- **Evidence**: its repository `microsoft/typescript-go` is archived, and the last release is
  `7.0.0-dev.20260707.2`.
- **Successor**: `typescript` 7.x
- **Recommendation**: follow nzyme, whose pin sets this version.
- **Decision**: keep (decided in `nzyme/docs/dependency-health.md` → "@typescript/native-preview", which
  holds the conditions for revisiting it)
