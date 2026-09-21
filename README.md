# PowerUps

Zbiór drobnych ulepszeń macOS-a, każde osobno włączane i wyłączane, wszystkie za jedną ikoną
w pasku menu. Rzeczy, których w systemie nie ma, a których brakuje — nie na tyle, żeby kupować
na każdą osobną aplikację.

```
╭─────────────────────────────────────────────╮
│  ⚡︎ PowerUps                                 │
│                                             │
│  Zamykanie okien w Mission Control      ◉──  │
│  Środkowy przycisk myszy na miniaturze       │
│  zamyka okno.                                │
╰─────────────────────────────────────────────╯
```

## Zasada naczelna

**Domyślnie nie działa nic.** Po instalacji każdy PowerUp jest wyłączony, żaden nie prosi
o uprawnienie i żaden nie zmienia zachowania systemu. Dopiero przestawienie przełącznika
włącza jedną konkretną rzecz — i tylko ją.

To nie jest ostrożność dla samej ostrożności. Aplikacja, która przechwytuje kliknięcia myszy,
musi umieć powiedzieć dokładnie, kiedy to robi, a „kiedy o to poprosiłeś" jest jedyną odpowiedzią,
którą da się sprawdzić.

## PowerUpy

### Zamykanie okien w Mission Control

Otwierasz Mission Control, klikasz środkowym przyciskiem myszy w miniaturę okna — okno się zamyka,
a Mission Control zostaje otwarte. Można przelecieć przez dwadzieścia okien bez wchodzenia do
żadnego z nich.

**Czego nie zrobi:**

- nie ruszy okna pełnoekranowego — jego kafel siedzi w pasku Spaces na górze, to inna geometria
  i inne znaczenie; środkowy klik tam nie robi nic,
- nie zamknie okna, które nie ma przycisku zamknięcia (panele, HUD-y, część okien Electrona
  i Javy). Nie ma tu awaryjnego ⌘W: wymagałby aktywowania cudzej aplikacji, co zburzyłoby
  Mission Control, a w wielu programach ⌘W zamyka kartę albo dokument, nie okno. Nic się nie
  dzieje i tyle,
- nie tknie środkowego kliknięcia **poza** Mission Control. Event tap jest zakładany na czas
  jednej sesji Mission Control i zdejmowany po niej — poza nią fizycznie go nie ma, więc
  zamykanie kart w przeglądarce i otwieranie linków w nowej karcie działa bez zmian.

**Dlaczego wymaga uprawnienia Dostępność.** Dwie rzeczy naraz: przechwycenie kliknięcia, zanim
zobaczy je Mission Control, i naciśnięcie przycisku zamknięcia w cudzym oknie. Obie są za tym
uprawnieniem i obu nie da się zrobić inaczej.

## Jak to w ogóle działa

macOS nie ma publicznego API do Mission Control. Ma za to jedną właściwość, na której cały ten
feature stoi: **kiedy Mission Control jest otwarte, zwykła lista okien raportuje każde okno już
w pozycji i rozmiarze jego miniatury.** Miniatury nie są osobnymi obiektami — to te same okna,
przeskalowane przez window server.

Zmierzone na macOS 26.6.2: okno Arca, zwykle na pół ekranu, z otwartym Mission Control zgłasza
się jako `782,930 634x497`; okno Findera jako `36,329 298x160`. To są komórki siatki.

Z tego wynika cała prostota reszty. `kCGWindowNumber` **jest** prawdziwym identyfikatorem okna,
a `kCGWindowOwnerPID` jego procesem — więc nie ma tu żadnego dopasowywania miniatury do okna po
tytule, żadnych fallbacków na proporcje, żadnego zgadywania przy dwóch oknach o tej samej nazwie.
Trafienie to `CGRect.contains`. (Inaczej zresztą być nie mogło: w tym samym pomiarze tytuły okien
były puste dla wszystkich — tytuły wymagają uprawnienia do nagrywania ekranu, o które PowerUps
nie prosi i prosić nie zamierza.)

Samo wykrycie, że Mission Control jest otwarte, to sprawdzenie, czy Dock ma okno na warstwie 18.
To jedyna wersjonowana stała w całym projekcie i mieszka w jednym pliku
(`Core/MissionControl/MissionControlSurface.swift`), bo na macOS 27 powierzchnia przenosi się
z Docka do WindowManagera. Obie generacje są sprawdzane naraz.

## Uprawnienia i prywatność

Jedno uprawnienie: **Dostępność**. Nie ma nagrywania ekranu, nie ma monitorowania klawiatury,
nie ma sieci — w binarce nie ma kodu sieciowego. Jedyne, co aplikacja zapisuje, to stan
przełączników w `UserDefaults`.

Event tap widzi wyłącznie środkowy przycisk myszy i wyłącznie wtedy, gdy Mission Control jest
otwarte. Nie jest zakładany przy starcie, nie jest zakładany dla wyłączonego PowerUpa i nie
przeżywa zamknięcia Mission Control.

## Znane ograniczenia

- **Opiera się na nieudokumentowanym zachowaniu.** Ani warstwa okna tła Mission Control, ani to,
  że lista okien raportuje ramki miniatur, nie są niczym obiecanym przez Apple. Aktualizacja
  systemu może to zepsuć — i raz już przesunęła (macOS 27 przeniósł powierzchnię do innego
  procesu). Kiedy przestanie działać, jedna linijka w logu wystarczy, żeby zobaczyć, gdzie się
  przeniosła.
- **Jeden most przez prywatne API.** `_AXUIElementGetWindow` to jedyne połączenie między światem
  `CGWindowID` a światem Accessibility; nic publicznego ich nie łączy. Wyszukiwany przez `dlsym`,
  więc gdyby zniknął, PowerUp zgłasza się jako niedostępny, zamiast wywalać całą aplikację przy
  starcie.
- **Okna z innych Spaces** nie są widoczne w głównej siatce Mission Control i nie da się ich trafić.
- **Zamknięte okno zostawia w Mission Control pustą obwiednię.** Okno naprawdę znika — z listy
  okien ubywa go w ciągu sekundy — ale Mission Control zamraża układ kafli w chwili otwarcia
  i nie przebudowuje go. Zostaje martwy obszar, który dalej podświetla się pod kursorem, aż do
  wyjścia z Mission Control.

  Zmierzone na macOS 26.6.2: pozostałe kafle po zamknięciu stoją co do piksela w tych samych
  miejscach po 1 s i po 3 s, a Dock nie udostępnia Mission Control w drzewie Accessibility, więc
  nie ma czego nacisnąć, żeby wymusić przebudowę. Ten sam objaw mają inne aplikacje tej klasy
  ([CloseUp #7](https://github.com/oomol-lab/CloseUp/issues/7),
  [MissionControlBuddy #10](https://github.com/namchind/MissionControlBuddy/issues/10)).

  PowerUps sam w martwe kafle nie celuje: trafienia liczone są z listy okien, więc środkowy klik
  w obwiednię zamkniętego okna nie robi nic — nie zamyka też sąsiada.

## Budowanie

Wymaga macOS 26+, Xcode 26+ i [XcodeGen](https://github.com/yonaskolb/XcodeGen).

```sh
make gen        # wygeneruj PowerUps.xcodeproj z project.yml (projekt nie jest w gicie)
make test       # testy jednostkowe
make install    # zbuduj Release i zainstaluj do /Applications
make run        # wersja Debug, osobna tożsamość TCC („PowerUps Dev")
```

`Makefile` sam ustawia `DEVELOPER_DIR`, więc nie trzeba przestawiać `xcode-select` i psuć reszty
toolingu.

Build Debug ma osobny identyfikator bundla (`dev.kedrzu.PowerUps.dev`) i osobną nazwę, więc
pojawia się w Ustawieniach systemu jako własny wiersz. Dzięki temu nadawanie i cofanie uprawnienia
w pętli deweloperskiej nie dotyka zgody wydanej zainstalowanej kopii.

## Weryfikacja ręczna

Testy jednostkowe pokrywają parsowanie, geometrię i reguły włączania. Reszty nie da się sprawdzić
inaczej niż ręką na myszy — tę listę przechodzi się po każdej zmianie w `Features/` lub `System/`:

1. **PowerUp wyłączony:** środkowy klik na kartę w przeglądarce zamyka kartę. Nic się nie zmieniło.
2. **Włącz PowerUp**, otwórz kilka okien w kilku aplikacjach. F3 → środkowy klik na miniaturę →
   okno znika, Mission Control zostaje otwarte. Po kafelku zostaje pusta obwiednia — tak ma być,
   patrz „Znane ograniczenia".
3. Od razu drugi środkowy klik na inną miniaturę → zamyka się **właściwe** okno, nie sąsiad.
   Klik w obwiednię już zamkniętego okna → nic się nie dzieje.
4. Lewy klik na miniaturę → normalne przejście do okna. Środkowy klik w puste tło → nic się nie
   dzieje i Mission Control **nie** znika. Esc → wychodzi normalnie.
5. Poza Mission Control: środkowy klik na kartę zamyka kartę, środkowy klik na link otwiera go
   w nowej karcie.
6. Wejście do Mission Control swipem trzema palcami, przełączenie Spaces w środku, potem środkowy
   klik → dalej działa.
7. Kafel aplikacji pełnoekranowej w górnym pasku → nic się nie dzieje.
8. `killall Dock`, odczekaj chwilę, powtórz punkt 2.
9. Cofnij Dostępność w Ustawieniach systemu → wpis w menu przechodzi w „Wymaga uprawnienia
   Dostępność" w ciągu ~2 s, środkowy klik w Mission Control nic nie robi. Nadaj z powrotem →
   wraca bez dotykania przełącznika.

## Architektura

`Sources/PowerUps/Core/` importuje **wyłącznie Foundation i CoreGraphics** — bez AppKit, bez
Accessibility. Wszystko, co dotyka systemu, idzie przez wstrzykiwane protokoły z `Core/Seams.swift`,
co pozwala testować logikę Mission Control bez Mission Control. Pilnuje tego test.

```
Sources/PowerUps/
  App/          bootstrap, delegat, korzeń kompozycji
  Core/         protokół PowerUp, rejestr, czysta logika Mission Control
  System/       event tap, Accessibility, lista okien, uprawnienia, preferencje
  Features/     sesja Mission Control i sam PowerUp
  UI/           menu bar, okno Ustawień
```

Sercem części „włączone/wyłączone" jest jedna metoda: `PowerUpRegistry.reconcile()`. Stan docelowy
to `włączony ∧ dostępny`, a start aplikacji, przestawienie przełącznika, nadanie uprawnienia
i jego cofnięcie tylko zmieniają wejścia i wołają ją ponownie. Nie ma maszyny stanów, która mogłaby
rozjechać się z tym, co widać w menu — bo nie ma maszyny stanów.
