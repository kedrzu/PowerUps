# PowerUps — product specification

Source document: decisions of 2026-09-21. The README is a summary; the rationale for decisions
lives here.

## 1. Problem

macOS has a number of small gaps, none of which is worth a separate app on its own, but which
together are worth one. The market answers with either paid, very broad suites (BetterTouchTool) or
free menu-bar toolkits ([Vorssaint](https://github.com/vorssaint/vorssaint-utils)). A gap remains:
things that are in neither.

## 2. Goal

A menu-bar app with a list of independent improvements, each with its own switch. The success
criterion for a single PowerUp: **it can be described in one sentence and turned off with one
click**.

Out of scope for v1: localization, an in-app updater, configuration of individual PowerUps beyond
on/off. Distribution was added in December 2026 (section 6.6): a notarized Developer ID zip on
GitHub Releases and a Homebrew cask that updates it, `docs/RELEASING.md`.

## 3. Default inactivity principle

After installation nothing runs. No PowerUp is enabled, none asks for a permission, none changes
system behavior.

The reason is concrete, not ceremonial. The first PowerUp intercepts mouse clicks. An app that does
this must be able to say exactly when it does so, and "when you asked for it" is the only answer
the user can verify. Hence also: the system prompt for Accessibility appears only at the moment a
switch is flipped, not at launch. That prompt appears once per app identity and does not return;
spending it before anyone has asked for anything wastes the only opportunity to ask in a context
that explains itself.

## 4. Enabling architecture: `reconcile()`

The target state of a PowerUp is `enabled ∧ available`, recomputed every time. App launch, the menu
switch, the Settings switch, granting the permission and revoking it all do the same thing: change
the input and call `PowerUpRegistry.reconcile()`.

Considered and rejected alternative: a per-PowerUp state machine with transitions on events. With a
permission that can be revoked in System Settings at any moment and whose revocation produces no
notification, every such machine sooner or later shows in the menu a state that does not match
reality. An idempotent function has no way to drift.

A consequence that looks minor and is the crux: **a switch turned on without the permission stays
remembered as on.** The user said what they want; whether it works is the system's business. When
the permission arrives, even five minutes later from System Settings, `reconcile()` starts the
PowerUp without a second visit to the menu.

## 5. PowerUp: closing windows in Mission Control

### 5.1 Where thumbnails come from (2026-09-21)

The original plan assumed the technique known from MissionClose: read the Dock's Accessibility
tree, find the group with identifier `mc`, fetch the thumbnail buttons and match them to real
windows by title, with a fallback on app name and aspect ratio.

A measurement taken before writing a line of code removed the need for all of this. With Mission
Control open, the ordinary window list (`CGWindowListCopyWindowInfo`) reports every window **already
at the position and size of its thumbnail**. The thumbnails are not separate objects; they are the
same windows, scaled by the window server.

Measurement on macOS 26.6.2 (Dock pid 31653), with Mission Control open:

```
L18  #62464  pid31653  Dock      0,0 3360x1890      ← tło Mission Control
L17  #62467  pid31653  Dock      82,760 141x109     ← plakietki z ikonami aplikacji
L0   #61483  pid33646  Arc       782,930 634x497    ← miniatura, nie okno
L0   #61481  pid1538   Finder    36,329 298x160
```

(Annotations in the block: "Mission Control background", "app icon badges", "thumbnail, not the
window".)

This gives a threefold simplification:

- `kCGWindowNumber` **is** the real `CGWindowID`, and `kCGWindowOwnerPID` its process, so there is
  nothing to match. Title matching, the aspect-ratio fallback and the whole problem of two windows
  with the same name disappear.
- A hit on a thumbnail is `CGRect.contains` over a cached array, not a walk of the AX tree. This
  is not an optimization but a condition for working: an AX walk inside an event tap callback is
  synchronous IPC, for which the system disables the tap on timeout.
- On macOS 27, where the Mission Control AX tree moves from the Dock to WindowManager, this path
  stays untouched; only the background layer shifts.

The same measurement settled a fourth point: **`kCGWindowName` was empty for all windows**. Window
titles require the screen recording permission. Matching by title was therefore not a worse option;
it was an option impossible without asking for a second, far more invasive permission.

### 5.2 Detecting Mission Control: poll, not observer

Considered and rejected:

- **`NSWorkspace` notifications**: there is no such notification. `activeSpaceDidChange` fires only
  when Mission Control *results in* a Space change.
- **Polling the Dock's AX tree**: synchronous IPC that blocks the caller's thread until timeout.
  Eight times a second is a threat to the main thread.
- **`AXExpose*` notifications from the Dock**: real, but unreliable with trackpad gestures, can be
  late by a second, and the Dock stopped sending them on macOS 27. Left out of v1: they buy about
  100 ms on opening and cost a whole class of bugs around re-arming the observer after a Dock
  restart.

Chosen: poll the window list every 120 ms, looking for a window `pid(Dock) @ layer 18` or
`pid(WindowManager) @ layer 19`. One query to the window server plus a scan of a few dozen
dictionaries; this is not IPC to Accessibility and does not block on someone else's event loop.

Matching is **by pid**, never by `kCGWindowOwnerName`. On the machine where this was developed, the
Dock's neighbors report themselves as „Tapeta" ("Wallpaper") and „Centrum sterowania" ("Control
Center"), because the system is localized; a rule based on the name would silently stop working on
the first non-English system.

Layer 20 also belongs to the Dock and also appears only with Mission Control open. A rule "any
unusual Dock layer" would therefore be true here by accident; that is why a specific number is
checked, and a test ensures that 20 does not pass.

### 5.3 Asymmetric debounce

Opening: immediately, on the first read. Closing: after five consecutive misses, that is about
600 ms.

There is one concrete reason: a three-finger swipe tears down and rebuilds the Mission Control
background in the middle of the gesture. A session ended on the first miss would die in the user's
hand. Six hundred milliseconds is longer than that gap and much shorter than the time needed to
leave Mission Control and reach for the middle button elsewhere.

During the grace period clicks are **not** intercepted: they are gated by the live `surfacePresent`
read, not by session state. The session persists so that the tap is not removed and installed forty
times during a single gesture, not to take over clicks after exit.

### 5.4 Why the event tap lives only for the session

The tap is installed on `.begin` and removed on `.end`. This is the only guarantee that can be
given honestly: outside Mission Control there is no tap, so a middle click in a browser does not
pass through any code of this app.

The `.otherMouseUp` matching a swallowed `.otherMouseDown` is also swallowed. A swallowed down with
a delivered up leaves an unpaired event, which some apps handle badly.

A miss on the background is swallowed too. Passed through, it would reach Mission Control, which
closes on a click on the background, and the user asked to close a window, not to exit.

### 5.5 What happens after closing

Mission Control stays open and **freezes the tile layout**. Measured on macOS 26.6.2, by closing a
window with the AX button while Mission Control is open:

```
przed:   #62890 97,150 226x147   #62883 34,124   #62879 80,104   #62894 80,100
po 1 s:                          #62883 34,124   #62879 80,104   #62894 80,100
po 3 s:                          #62883 34,124   #62879 80,104   #62894 80,100
```

(Row labels: "przed" is before, "po 1 s" is after 1 s, "po 3 s" is after 3 s.)

The closed window **really disappears**: it drops out of the window list within a second. The
remaining tiles do not move by a single pixel. A dead outline remains in Mission Control where the
closed window was, and it keeps highlighting under the cursor until Mission Control is exited.

Levers searched for and not found: the Dock **does not expose Mission Control in the Accessibility
tree** (a dump of the Dock process tree with Mission Control open contains only `AXDockItem`, no
`mc` group), so there is nothing to press. The distributed notifications
`com.apple.dock.windowdrag.started` / `.ended`, which the Dock listens to, do not move the layout.
The only exposé notifications found, `com.apple.expose.awake` and `com.apple.expose.front.awake`,
toggle Mission Control, that is, close it instead of rebuilding.

Other apps of this class show the same symptom: [CloseUp #7](https://github.com/oomol-lab/CloseUp/issues/7)
and [MissionControlBuddy #10](https://github.com/namchind/MissionControlBuddy/issues/10), both
unanswered.

**Consequence for the implementation.** The original design assumed the opposite, that the grid
reflows, and on that basis ignored clicks for 250 ms after a close so that a second quick click
would not hit a neighbor. Since the frames do not move, that threat does not exist, and the
wall-clock guard only made closing several windows in a row feel broken. It was removed. What
remains is clearing the cache: until the next tick (≤120 ms) clicks are misses, and then the cache
is rebuilt from the window list, without the dead window, so a click on its outline does nothing.

### 5.6 What we deliberately do not do

- **We do not synthesize ⌘W** for windows without a close button. It would require activating
  someone else's app, which tears down Mission Control, and in many programs ⌘W closes a tab or a
  document, not the window. A no-op with a log entry is the honest answer.
- **We do not touch full-screen windows.** Their tiles sit in the Spaces bar, have a different
  geometry and a different meaning, and they report the close button normally, so checking the
  button alone would happily do the wrong thing. Hence the read of the `AXFullScreen` attribute
  (there is no public constant for it) and the explicit refusal.
- **We do not offer quitting the app** as an emergency "close". Closing a window and quitting a
  program are two different intents.

## 6. Technical decisions

### 6.1 Sandbox disabled, hardened runtime on

A sandboxed process will not get the Accessibility permission for other apps. This is not an
oversight to fix later; it is a condition of this app's existence. Consequence: distribution through
the Mac App Store is ruled out, Developer ID remains.

Hardened runtime, on the other hand, is on (since December 2026), because notarization requires it
and it costs this app nothing. It restricts what a process does to itself: JIT and unsigned
executable memory, `DYLD_*` variables, loading libraries signed by another team, being attached to
by a debugger, and access to the camera, microphone, location, contacts, calendars, photos and Apple
Events unless an entitlement asks for them. PowerUps uses none of those. What it does use sits
outside the runtime's reach:

- AX calls into other applications and the session-level event tap are governed by TCC's
  Accessibility grant, not by a runtime exception; notarized apps of this class (Rectangle,
  alt-tab, Hammerspoon) run hardened.
- `_AXUIElementGetWindow` is looked up with `dlsym(RTLD_DEFAULT, …)` in HIServices, an Apple
  framework already loaded; library validation concerns loading images, and nothing is loaded.
- `SMAppService` (launch at login) needs no entitlement.

If a future PowerUp needs one of the restricted capabilities, it gets the specific
`com.apple.security.cs.*` entitlement, not a disabled runtime.

### 6.2 Separate TCC identity for the Debug build

The Accessibility permission is keyed by the app's designated requirement, which TCC stores at
grant time. Two things follow.

First, an ad-hoc signature recomputes its hash on every build, so the consent would be lost after
every `make debug`, on a feature that does nothing at all without it. Hence `Apple Development` as
a fixed identity. The designated requirement names the bundle identifier and the team, not the
certificate, so the grant survives a renewed certificate and the switch to Developer ID
(`docs/decisions/team-scoped-designated-requirement.md`).

Second, Debug gets its own identifier (`dev.kedrzu.PowerUps.dev`) and its own name
("PowerUps Dev"), so that granting and revoking consent in the development loop (and with this
feature it is revoked often, testing step 9 of Manual verification) does not touch the consent
given to the copy installed in `/Applications`.

`PRODUCT_NAME` stays "PowerUps" in both configurations: the test host path is derived from it, and
renaming the product in Debug would make `make test` inconsistent.

### 6.3 `_AXUIElementGetWindow` via `dlsym`, not `@_silgen_name`

This is the only private API in the project and the only bridge between `CGWindowID` and
`AXUIElement`; nothing public links them.

Binding through `@_silgen_name` is binding at link time: if Apple removed the symbol, the app would
not degrade but **would not start at all**, with a dyld error. `dlsym` yields `nil` in that
situation, the PowerUp reports itself as unavailable, and the rest of the app keeps working. Cost:
about ten lines.

### 6.4 One target instead of two modules

Considered: a separate library target, so that the module boundary structurally enforces the rule
"Core imports only Foundation". Rejected in favor of the `Core/` directory and the
`CoreImportGuardTests` test, which walks the sources and fails on the first `import AppKit`. The
same effect, with one target and one set of signing settings fewer, and consistent with the
neighboring `elapse` project.

### 6.5 Reading the window list through `NSNumber`

`CGWindowList` entries are `[String: Any]` with boxed `NSNumber`s, and `Any` does not convert
between numeric types on the way out: `entry[…] as? CGWindowID` returns `nil` for a boxed `Int`,
even though the value fits.

It is worth recording how this surfaced: the first version of the code had exactly this bug and
**compiled without a single warning**. Only the unit tests caught it; in the running app it would
have shown up as a feature that simply does nothing, with no error and no trace in the log. Hence
`WindowListKeys.swift` as the only read path.

---

### 6.6 Distribution: Developer ID, notarized, from GitHub Releases (2026-12)

With the repository public, PowerUps is installable by others: a zip of the app, signed with
Developer ID, notarized and stapled, attached to a GitHub release. Not the Mac App Store (6.1), not
a DMG: a zip is what `notarytool` takes and what Finder unpacks without a step in between.

Every merge to `main` releases itself, with no draft and no approval: the version follows from the
PR titles, which are Conventional Commits (`feat` minor, `fix` and `perf` patch, breaking major, the
rest nothing). A first version cut releases through a hand-published draft; it was dropped before the
first release, because the review it bought repeated the pull request's, and the owner wanted every
change out as soon as it builds. What still stands between a merge and users: the PR's CI, and the
release run's own `make test` and notarization.

Updates go through a Homebrew cask in `kedrzu/homebrew-tap`, pushed after each release:
`brew upgrade` is the update mechanism. No in-app updater (Sparkle): it would be the app's first
external dependency, with its own signing key and appcast, for users who all install through
Homebrew anyway. The Accessibility grant survives the replacement, because the designated
requirement names the team, not the certificate.

The secrets that sign live in the secret store (`bun secrets`), the only readable copy, and the
GitHub secrets are set from it; a signed build is possible on any machine logged in to the store,
with no certificate in its keychain. The procedure: `docs/RELEASING.md`.

## 7. Project setup and the first PowerUp (2026-09-21)

The repository was initialized as a twin of the neighboring `elapse`: Swift 6 with strict
concurrency, AppKit + SwiftUI, zero external dependencies, XcodeGen as the source of truth,
`Makefile` as the only entry point, documentation in Polish and code comments in English.

The first and so far only PowerUp is implemented, closing windows from Mission Control with the
middle mouse button, together with the scaffolding for further ones: the `PowerUp` protocol, the
registry with `reconcile()`, the menu-bar menu and the Settings window.

38 unit tests cover the layer fingerprint, the session lifecycle reducer, parsing and filtering of
the window list, hit-testing, coordinate conversion, the registry rules and the import guard in
`Core/`. The rest requires a human at Mission Control: the list in `README.md`.

## 8. Mission Control freezes the tile layout (2026-09-21)

The first report from use: after closing a window its outline remains, still highlighted under the
cursor; with several stacked Finder windows, several dead outlines accumulate.

A measurement established that the window is closed correctly and really disappears from the window
list; the artifact is on the Dock's side, which builds the Mission Control layout once, at opening,
and does not react to the window disappearing. Details and excluded levers: section 5.5.

One code change followed: removal of the 250 ms grace period after closing, whose only
justification was the grid reflowing. `README.md` corrects a promise that had been false since the
first commit.

## 9. PowerUp: Esc does not leave full screen (2026-12-15)

The request: pressing Esc must stop taking a window out of native full screen. There is no system
setting for it on macOS 26.7.

### 9.1 Where the exit comes from

AppKit's own default, not a shortcut. A test app on macOS 26.7.3 showed the path:
`-[NSWindow keyDown:]` → `_NSPostProcessKeyboardUIKey` → `-[_NSFullScreenSpace startTransition:]`.
`NSWindow.keyDown:` is reached only when no view in the window handled the key, so the exit happens
exactly when nothing else wanted that Esc. The keyboard-UI action table in AppKit is static; no
`NSUserDefaults` key gates it (the shared cache holds `NSFullScreenWindowForceFailToExitFullScreen`,
which blocks every exit, the green button included, so it is no answer).

Measured per app, with the window in native full screen and one Esc sent to it:

|App|Focused element|Leaves full screen|
|-|-|-|
|TextEdit|text area|yes|
|Preview|image|yes|
|Notes|note list|yes|
|Safari|page, nothing focused|yes|
|Finder|outline|no|
|Terminal|text area|no|
|Chrome|page, nothing focused|no|
|Slack (Electron)|text area|no|
|Linear (Electron)|group|no|

The focused role predicts nothing: a text area exits in TextEdit and stays in Terminal.

### 9.2 Intercept or react

Considered and rejected: **an event tap that swallows Esc** when the frontmost window is in full
screen and "nothing else would use it" (no sheet, menu, popover or text input). Whether a view
handles Esc is decided inside the app after delivery; from outside it can only be guessed, and the
table above shows the guess is wrong in both directions. A wrong guess eats an Esc that was meant
to close a web page's dialog, a find bar or a completion list, which is exactly what the request
forbids. The tap would also be a permanent active tap on the keyboard path, where one stall of the
main thread delays every keystroke system-wide.

Chosen: **react after the fact.** A listen-only `NSEvent` global monitor sees a bare Esc; if the
frontmost window was in full screen and leaves it within 0.6 s, PowerUps sets `AXFullScreen` back
to `true`. The Esc is always delivered, so everything it does elsewhere keeps working, and an Esc
that was handled never causes an exit, so there is nothing to undo.

The cost is visible. Measured in TextEdit and Preview: `AXFullScreen` reads `false` 82–119 ms after
the Esc; a request to re-enter during the exit animation flips the attribute to `true` for ~10 ms
and is dropped (AppKit gates entering during exit behind the per-app
`NSFullScreenAllowEnterDuringExit` default, which is not ours to write); the attempt ~700 ms after
the Esc takes. The window animates out and back, about 1.5 s. Hence retries every 250 ms for up to
3 s, and two `true` readings 150 ms apart before calling it restored.

**Reversal:** the switch. If the round trip proves worse than the exit, the intercept option above
is the only other one, and its failure mode is a lost Esc.

### 9.3 Knowing the state before the Esc

The first design read the focused window when the Esc arrived. Measured: that read is answered
only after the app has handled the key and already says windowed, so it could not tell "just left
full screen" from "never was". The session therefore keeps the frontmost app's focused window and
its full-screen state, read 0.8 s after every Space change and app switch (entering and leaving
full screen both change the Space). The cache is cleared the moment either event fires, so an Esc
during a transition does nothing, which is the safe side: a stale "full screen" would pull back a
window the user had just taken out with the green button.

### 9.4 Browser engines are left alone

Chrome turns the whole window into native full screen for a web page's element full screen
(measured with `requestFullscreen()`: the same `AXStandardWindow` reports `AXFullScreen = true`),
and Esc ends it. Putting that window back would trap the user in a full-screen browser after
closing a video. These apps never take the AppKit exit anyway (Chrome, Slack, Linear above), so
skipping them costs nothing. Safari's element full screen is a separate window, so the watched
window never changes and Safari needs no exception.

They are recognised by bundle shape, not by a list of identifiers: every Chromium app (Chrome, Arc,
Dia, Vivaldi, Opera, Electron, CEF) ships a `… Helper (Renderer).app`, every Gecko app (Firefox,
Zen) a `XUL` library. Checked against `/Applications` on this machine. Firefox and Zen were not
measured in full screen; skipping them is a precaution, not a measured need.

**Reversal:** dropping `WebEngineSignature` turns the power-up on in those apps, with the video
problem above.
