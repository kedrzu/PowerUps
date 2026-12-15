---
name: ui-design
description: >-
    Use before changing design/powerups.pen (the menu-bar menu, the Settings window, permission prompts) in the Pen
    app, its MCP or the pen CLI — components, screen codes, variants, colour variables, design rounds.
---

# Design

## Paths

- `design/powerups.pen` — the whole app. Created by the first design round.
- Design logs: `design/<feature>.md`, next to the file.
- The screens are built in Swift under `Sources/PowerUps/UI/` (menu bar: `MenuBarController.swift`, Settings:
  `SettingsView.swift`).

## Screen codes

A code is the area's letter and a number (`S3`); the screen's name is `<code> · <title>`, e.g.
`S3 · Settings · Accessibility missing`.

|Letter|Area|
|-|-|
|`M`|the menu-bar menu|
|`S`|the Settings window|
|`P`|system permission flows (Accessibility prompt, revoked grant)|

A new area gets a letter no other uses, added to this table.

## Decisions

- **Native macOS look.** SF Pro, SF Symbols, system colours and materials, light and dark appearance; colours come
  from the file's variables named after the macOS semantic colours (`$label`, `$secondaryLabel`, `$accent`), never
  a raw hex. The app adds no brand palette.
- **User-facing copy is Polish**, as in the app (`developmentLanguage: pl`); frame names and logs are English.
- The repo designs in Pen: `ARCHITECTURE.md#stack`.

## Commands

- `bun pen check` — runs in `bun run lint` and `bun run lint:check`; run it after every round and conflict resolution.
- `bunx pen …` — the repo's pinned pen.dev CLI; `bunx pen login` once per machine (`README.md`, Development).

If the practice document isn't inlined below, read `nzyme/docs/practice/design.md` before changing the design.

Links in the document below are relative to `nzyme/docs/practice/`; package READMEs are `nzyme/packages/<pkg>/README.md`.

!`cat nzyme/docs/practice/design.md`
