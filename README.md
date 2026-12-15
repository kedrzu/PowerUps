# PowerUps

A collection of small macOS improvements, each switched on and off separately, all behind one icon
in the menu bar. Things the system lacks and that are missed, but not enough to buy a separate
app for each.

```
╭─────────────────────────────────────────────╮
│  ⚡︎ PowerUps                                 │
│                                             │
│  Close windows in Mission Control       ◉──  │
│  Middle mouse button on a thumbnail          │
│  closes the window.                          │
│                                             │
│  Esc does not leave full screen         ──◉  │
│  A window that Esc took out of full          │
│  screen goes straight back.                  │
╰─────────────────────────────────────────────╯
```

## Install

```sh
brew tap kedrzu/tap
brew trust --cask kedrzu/tap/powerups
brew install --cask kedrzu/tap/powerups
```

Homebrew 7 loads a cask from a third-party tap only once it is trusted, hence `brew trust`.
`brew upgrade` then keeps it current. Without Homebrew: download `PowerUps-<version>.zip` from
[Releases](https://github.com/kedrzu/PowerUps/releases), unpack it and move `PowerUps.app` to
`/Applications`. Either way it is signed with Developer ID and notarized, so it opens without a
warning. Requires macOS 26.

The first switch you turn on asks for the Accessibility permission. Updating to a newer release
keeps it. A copy already in `/Applications` (installed by hand or by `make install`) blocks the cask:
remove it first, or install with `--force`.

## Guiding principle

**By default nothing runs.** After installation every PowerUp is off, none asks for a permission
and none changes system behavior. Only flipping a switch turns on one specific thing, and only that
thing.

This is not caution for its own sake. An app that intercepts mouse clicks must be able to say
exactly when it does so, and "when you asked for it" is the only answer that can be verified.

## PowerUps

### Close windows in Mission Control

You open Mission Control and middle-click a window thumbnail. The window closes and Mission Control
stays open. You can go through twenty windows without entering any of them.

**What it will not do:**

- It does not touch a full-screen window. Its tile sits in the Spaces bar at the top, which is a
  different geometry and a different meaning; a middle click there does nothing.
- It does not close a window that has no close button (panels, HUDs, some Electron and Java
  windows). There is no fallback ⌘W: it would require activating someone else's app, which would
  tear down Mission Control, and in many programs ⌘W closes a tab or a document, not the window.
  Nothing happens, and that is all.
- It does not touch middle clicks **outside** Mission Control. The event tap is installed for the
  duration of one Mission Control session and removed after it. Outside a session it physically
  does not exist, so closing tabs in a browser and opening links in a new tab work unchanged.

**Why it needs the Accessibility permission.** Two things at once: intercepting the click before
Mission Control sees it, and pressing the close button in someone else's window. Both are behind
that permission and neither can be done any other way.

### Esc does not leave full screen

A window in native full screen (the green button, its own Space) no longer drops out of it when you
press Esc somewhere that does not use the key. Esc keeps doing everything else: it closes the find
bar, the dialog, the menu, the web page's modal.

This is the AppKit default, not a setting: when no view in the window handles Esc, the window
itself turns it into "exit full screen". Measured on macOS 26.7.3, TextEdit, Preview, Notes and
Safari do this; Finder, Terminal, Chrome, Slack and Linear do not. There is no system switch for
it.

**How it does it.** It does not intercept Esc. Whether an app will use the key is decided inside
the app, after delivery, and cannot be known from outside; any filter that swallowed Esc on a guess
would sooner or later eat one meant for a dialog. So the key always arrives, and when the window
that was in full screen is seen leaving it within half a second of a bare Esc, PowerUps puts it
back.

**What it costs.** The round trip is visible: the window animates out of full screen and back in,
about 1.5 s in total, because AppKit refuses to re-enter full screen before the exit animation
ends.

**What it will not do:**

- It does not touch apps built on a browser engine (Chrome, Arc, Electron apps, Firefox). They
  never take this exit, and in them an Esc that leaves full screen is a web page ending its own
  full screen, a video for example, which must stay possible.
- It does not react to Esc with a modifier (⌥⎋, ⇧⎋, ⌘⎋), or to leaving full screen any other way:
  the green button, ⌃⌘F, the menu.
- It does not bring a window back if you switched to another app in the meantime.

## How Close windows in Mission Control works

macOS has no public API for Mission Control. It does have one property on which this whole feature
stands: **while Mission Control is open, the ordinary window list reports every window already at
the position and size of its thumbnail.** The thumbnails are not separate objects; they are the
same windows, scaled by the window server.

Measured on macOS 26.6.2: an Arc window, usually half the screen, reports as `782,930 634x497`
with Mission Control open; a Finder window as `36,329 298x160`. These are the grid cells.

The simplicity of the rest follows from this. `kCGWindowNumber` **is** the real window identifier,
and `kCGWindowOwnerPID` its process, so there is no matching of a thumbnail to a window by title,
no fallbacks on aspect ratio, no guessing with two windows of the same name. A hit is
`CGRect.contains`. (It could not have been otherwise: in the same measurement the window titles
were empty for all windows, because titles require the screen recording permission, which
PowerUps does not ask for and does not intend to.)

Detecting that Mission Control is open is a check whether the Dock has a window on layer 18. This
is the only versioned constant in the whole project and it lives in one file
(`Core/MissionControl/MissionControlSurface.swift`), because on macOS 27 the surface moves from
the Dock to WindowManager. Both generations are checked at once.

## Permissions and privacy

One permission: **Accessibility**. No screen recording, no network, and there is no network code
in the binary. The only thing the app writes is the state of the switches in `UserDefaults`.

The event tap sees only the middle mouse button, and only when Mission Control is open. It is not
installed at launch, not installed for a disabled PowerUp, and does not outlive the closing of
Mission Control.

"Esc does not leave full screen" is the only part that looks at the keyboard, and only while it is
on. It uses a listen-only monitor, which cannot block, delay or change a key; it ignores every key
except Esc, and nothing it sees is stored or logged.

**When the menu says the permission does not work** („Uprawnienie Dostępność nie działa"), System
Settings lists PowerUps as allowed but macOS refuses it anyway, usually because the stored grant
belongs to an older signature of the app. "Otwórz Ustawienia systemowe → Dostępność…" in the menu
fixes it: it drops the dead row (`tccutil reset Accessibility dev.kedrzu.PowerUps`), adds PowerUps to
the list again and opens System Settings on it, where it only needs switching on. When that fails,
remove PowerUps with "−" by hand and switch the PowerUp on from the menu.

## Known limitations

- **It relies on undocumented behavior.** Neither the Mission Control background window layer nor
  the fact that the window list reports thumbnail frames is anything Apple has promised. A system
  update can break it, and one already moved it (macOS 27 moved the surface to another process).
  When it stops working, one line in the log is enough to see where it moved.
- **One bridge through a private API.** `_AXUIElementGetWindow` is the only connection between the
  `CGWindowID` world and the Accessibility world; nothing public links them. It is looked up via
  `dlsym`, so if it disappeared, the PowerUp reports itself as unavailable instead of crashing the
  whole app at launch.
- **Windows from other Spaces** are not visible in the main Mission Control grid and cannot be hit.
- **A closed window leaves an empty outline in Mission Control.** The window really disappears (it
  drops out of the window list within a second), but Mission Control freezes the tile layout at the
  moment of opening and does not rebuild it. A dead area remains that still highlights under the
  cursor until Mission Control is exited.

  Measured on macOS 26.6.2: after a close, the remaining tiles stay exactly where they were, to the
  pixel, after 1 s and after 3 s, and the Dock does not expose Mission Control in the Accessibility
  tree, so there is nothing to press to force a rebuild. Other apps of this class show the same
  symptom
  ([CloseUp #7](https://github.com/oomol-lab/CloseUp/issues/7),
  [MissionControlBuddy #10](https://github.com/namchind/MissionControlBuddy/issues/10)).

  PowerUps itself does not target dead tiles: hits are computed from the window list, so a middle
  click on the outline of a closed window does nothing, and does not close a neighbor either.

## Development

Requires macOS 26+, Xcode 26+, [XcodeGen](https://github.com/yonaskolb/XcodeGen) and
[Bun](https://bun.sh) (the repo's tooling: lint, format, the design file's `pen` commands).

```sh
zsh setup.sh    # once per clone or worktree: nzyme submodule, tooling, PowerUps.xcodeproj
bunx pen login  # once per machine, for design rounds in design/powerups.pen
```

```sh
make gen        # generate PowerUps.xcodeproj from project.yml (the project is not in git)
make test       # unit tests
make install    # build Release and install to /Applications
make run        # Debug build, separate TCC identity ("PowerUps Dev")
bun run release:signed  # signed, notarized zip in dist/ (secrets from the store)
make lint       # swift-format, strict (`make format` rewrites)
```

How the repo is built, checked and worked on: `ARCHITECTURE.md`. Signing, notarization and
releases: `docs/RELEASING.md`.

The `Makefile` sets `DEVELOPER_DIR` itself, so there is no need to switch `xcode-select` and break
the rest of the tooling.

The Debug build has a separate bundle identifier (`dev.kedrzu.PowerUps.dev`) and a separate name,
so it appears in System Settings as its own row. This way granting and revoking the permission in
the development loop does not touch the consent given to the installed copy.

## Manual verification

Unit tests cover parsing, geometry and the enabling rules. The rest can only be checked by hand on
a mouse and a keyboard; these lists are run after every change in `Features/` or `System/`.

### Close windows in Mission Control

1. **PowerUp off:** a middle click on a browser tab closes the tab. Nothing has changed.
2. **Turn the PowerUp on**, open several windows in several apps. F3, then a middle click on a
   thumbnail: the window disappears and Mission Control stays open. An empty outline remains where
   the tile was; that is expected, see "Known limitations".
3. Immediately a second middle click on another thumbnail: the **right** window closes, not a
   neighbor. A click on the outline of an already closed window: nothing happens.
4. Left click on a thumbnail: normal switch to the window. Middle click on empty background:
   nothing happens and Mission Control does **not** go away. Esc: exits normally.
5. Outside Mission Control: a middle click on a tab closes the tab, a middle click on a link opens
   it in a new tab.
6. Enter Mission Control with a three-finger swipe, switch Spaces in the middle, then middle
   click: it still works.
7. Tile of a full-screen app in the top bar: nothing happens.
8. `killall Dock`, wait a moment, repeat step 2.
9. Revoke Accessibility in System Settings: the menu entry changes to „Wymaga uprawnienia
   Dostępność" ("Requires the Accessibility permission") within ~2 s, and a middle click in
   Mission Control does nothing. Grant it again: it comes back without touching the switch.
10. Remove PowerUps from the Accessibility list with "−", then click „Otwórz Ustawienia systemowe →
    Dostępność…" in the menu: System Settings opens with PowerUps back on the list, switched off.
    Switch it on: the PowerUp starts working within ~2 s, no "+" and no relaunch.

### Esc does not leave full screen

1. **PowerUp off:** TextEdit, new document, green button, then Esc: the window leaves full screen.
   Nothing has changed.
2. **Turn the PowerUp on**, repeat: the window animates out and back into full screen by itself,
   and the text cursor is still where it was.
3. Same in Preview (an image), Notes and Safari on a plain page.
4. Esc that has a job stays untouched, in full screen: ⌘F in TextEdit then Esc closes the find bar
   and the window stays put (no animation at all); ⌘S then Esc closes the save sheet; a menu opened
   from the menu bar closes on Esc; in Safari, Esc in the address bar cancels editing.
5. Leaving full screen on purpose still works: the green button, ⌃⌘F, View → Exit Full Screen. The
   window stays windowed.
6. Chrome (or Arc): play a YouTube video, press `f` for video full screen, then Esc: the video
   leaves full screen and the browser window is **not** put into full screen.
7. Esc in a window that is not in full screen, and Esc in Terminal or vim in full screen: no
   animation, no change, the key does what it always did.
8. Press Esc in TextEdit in full screen and immediately ⌘Tab to another app: TextEdit is not pulled
   back into full screen behind your back.
9. Turn the PowerUp off: step 1 behaves as before again.

## Architecture

`Sources/PowerUps/Core/` imports **only Foundation and CoreGraphics**: no AppKit, no
Accessibility. Everything that touches the system goes through injected protocols from
`Core/Seams.swift`, which makes it possible to test the Mission Control logic without Mission
Control. A test enforces this.

```
Sources/PowerUps/
  App/          bootstrap, delegate, composition root
  Core/         PowerUp protocol, registry, pure logic of each PowerUp
  System/       event tap, Accessibility, window list, permissions, preferences
  Features/     one session and one PowerUp per feature
  UI/           menu bar, Settings window
```

The heart of the on/off part is one method: `PowerUpRegistry.reconcile()`. The target state is
`enabled ∧ available`, and app launch, flipping a switch, granting the permission and revoking it
only change the inputs and call it again. There is no state machine that could drift from what the
menu shows, because there is no state machine.
