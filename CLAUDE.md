# PowerUps — instrukcje dla agenta

Zbiór drobnych ulepszeń macOS-a, każde osobno włączane. Swift 6
(`SWIFT_STRICT_CONCURRENCY: complete`), AppKit + SwiftUI, XcodeGen, zero zależności zewnętrznych.

Produkt i architektura: `README.md`. Uzasadnienia decyzji projektowych: `docs/spec.md`.
Tu jest tylko to, czego z samego kodu nie widać.

## Featurea nie zweryfikujesz sam

`make test` sprawdza arytmetykę i parsowanie. Tego, czy środkowy klik naprawdę zamyka okno,
nie sprawdza nic — feature żyje w cudzych procesach i wymaga człowieka, który otworzy
Mission Control i kliknie. Po zmianie w `Features/` albo `System/` zrób `make install`
i **poproś Michała o przejście listy z sekcji „Weryfikacja ręczna" w `README.md`**.
Nie pisz, że działa, dopóki ktoś nie kliknie.

Podgląd na żywo, bez builda debugowego:

```bash
log stream --predicate 'subsystem == "dev.kedrzu.PowerUps"' --level debug
```

## Komendy

| Komenda | Co robi |
|---|---|
| `make test` | Testy jednostkowe (XCTest host to sama apka) |
| `make install` | Release → `/Applications/PowerUps.app` + restart. **Tak Michał widzi zmiany.** |
| `make run` | Debug, osobna tożsamość TCC — patrz pułapki |
| `make gen` | Regeneruje `PowerUps.xcodeproj` z `project.yml` |
| `make uninstall` | Usuwa apkę; uprawnienie w Ustawieniach systemu trzeba cofnąć ręcznie |

## Pułapki

- **Uprawnienie Accessibility jest przypięte do tożsamości bundla, nie do procesu.**
  Release to `dev.kedrzu.PowerUps` („PowerUps"), Debug to `dev.kedrzu.PowerUps.dev`
  („PowerUps Dev") — dwa osobne wiersze w Ustawieniach systemu, żeby pętla deweloperska nie
  kasowała zgody wydanej wersji. Gdy TCC się zaklinuje:
  `tccutil reset Accessibility dev.kedrzu.PowerUps.dev`. Podpisywanie jest `Apple Development`,
  a nie ad-hoc, właśnie dlatego: ad-hoc przelicza hash przy każdym buildzie i unieważnia zgodę.
- **Sandbox i hardened runtime są wyłączone celowo.** Proces w sandboxie nie dostanie dostępu AX
  do cudzych aplikacji, czyli do wszystkiego, co ta apka robi. Nie „naprawiać".
- **W callbacku event tapa nie wolno nic poza arytmetyką.** Jedno wywołanie AX na tej ścieżce
  i system wyłączy tapa przez timeout — feature przestanie działać po cichu, w środku sesji.
  Zamykanie leci `Task.detached` **po** zwróceniu werdyktu.
- **Nigdy `NSEvent.mouseLocation` na ścieżce hit-testu.** `kCGWindowBounds` i `CGEvent.location`
  są w tej samej przestrzeni (CG global, lewy górny róg, +Y w dół), `NSEvent` w odwróconej.
  Konwersja mieszka w `ScreenGeometry` i nic na ścieżce kliknięcia jej nie woła.
- **Wpisy z `CGWindowList` czyta się przez `NSNumber`.** `entry[…] as? CGWindowID` na `Any`
  z zapakowanym `Int` zwraca `nil` — bez wyjątku, bez ostrzeżenia, po prostu zero okien
  i feature, który nic nie robi. Od tego jest `WindowListKeys.swift`.
- **Dopasowania procesów systemowych robimy po pidzie, nigdy po nazwie.** `kCGWindowOwnerName`
  jest zlokalizowane — na tej maszynie sąsiedzi Docka raportują się jako „Tapeta"
  i „Centrum sterowania".
- **Pidy Docka i WindowManagera odczytuje się co tick.** `killall Dock` daje nowy pid,
  a zbuforowany oślepiłby wykrywanie do końca sesji.
- **`project.yml` jest źródłem prawdy.** `PowerUps.xcodeproj` jest generowany i gitignorowany —
  nie edytuj go; zmiany wnoś do `project.yml` i rób `make gen`.
- **`DEVELOPER_DIR` jest przypięty w `Makefile`** — Xcode stoi poza aktywnym developer dir
  na tej maszynie, `xcode-select -s` nie jest potrzebne.
- **`Core/` importuje tylko Foundation i CoreGraphics**, i pilnuje tego `CoreImportGuardTests`.
  Cała logika, którą da się sprawdzić bez Maca, ma tam zostać.
- Komunikaty commitów i dokumentacja są po polsku, komentarze w kodzie po angielsku.
