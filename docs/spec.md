# PowerUps — specyfikacja produktowa

Dokument źródłowy: ustalenia z 2026-09-21. README jest streszczeniem; tutaj żyje uzasadnienie
decyzji.

## 1. Problem

macOS ma szereg drobnych braków, z których każdy z osobna nie jest wart osobnej aplikacji, a razem
są warte jednej. Rynek odpowiada na to albo pakietami płatnymi i bardzo szerokimi
(BetterTouchTool), albo darmowymi toolkitami w pasku menu
([Vorssaint](https://github.com/vorssaint/vorssaint-utils)). Zostaje luka: rzeczy, których nie ma
ani tu, ani tam.

## 2. Cel

Aplikacja w pasku menu z listą niezależnych ulepszeń, każde z własnym przełącznikiem. Kryterium
sukcesu dla pojedynczego PowerUpa: **da się go opisać jednym zdaniem i wyłączyć jednym kliknięciem**.

Poza zakresem v1: ikona aplikacji, lokalizacja, autoaktualizacja, dystrybucja (notaryzacja, DMG),
konfiguracja poszczególnych PowerUpów poza włącz/wyłącz.

## 3. Zasada domyślnej bezczynności

Po instalacji nie działa nic. Żaden PowerUp nie jest włączony, żaden nie prosi o uprawnienie,
żaden nie zmienia zachowania systemu.

Powód jest konkretny, nie ceremonialny. Pierwszy PowerUp przechwytuje kliknięcia myszy. Aplikacja,
która to robi, musi umieć powiedzieć, kiedy dokładnie to robi — a „kiedy o to poprosiłeś" jest
jedyną odpowiedzią możliwą do zweryfikowania przez użytkownika. Stąd też: systemowy prompt
o Dostępność pada dopiero w chwili przestawienia przełącznika, nie przy starcie. Ten prompt pojawia
się raz na tożsamość aplikacji i nie wraca; wydanie go zanim ktokolwiek o cokolwiek poprosił
marnuje jedyną okazję, żeby zapytać w kontekście, który sam się tłumaczy.

## 4. Architektura włączania: `reconcile()`

Stan docelowy PowerUpa to `włączony ∧ dostępny`, wyliczany na nowo za każdym razem. Start
aplikacji, przełącznik w menu, przełącznik w Ustawieniach, nadanie uprawnienia i jego cofnięcie
robią to samo: zmieniają wejście i wołają `PowerUpRegistry.reconcile()`.

Rozważana i odrzucona alternatywa: maszyna stanów per PowerUp z przejściami na zdarzeniach. Przy
uprawnieniu, które można cofnąć w Ustawieniach systemu w dowolnej chwili i o którego cofnięciu nie
przychodzi żadne powiadomienie, każda taka maszyna prędzej czy później pokazuje w menu stan, który
nie odpowiada rzeczywistości. Funkcja idempotentna nie ma jak się rozjechać.

Konsekwencja, która wygląda na drobiazg, a jest sednem: **przełącznik włączony bez uprawnienia
zostaje zapamiętany jako włączony.** Użytkownik powiedział, czego chce; to, czy to działa, jest
sprawą systemu. Kiedy uprawnienie przychodzi — choćby pięć minut później, z Ustawień systemowych —
`reconcile()` uruchamia PowerUpa bez drugiej wizyty w menu.

## 5. PowerUp: zamykanie okien w Mission Control

### 5.1 Skąd biorą się miniatury (2026-09-21)

Pierwotny plan zakładał technikę znaną z MissionClose: czytanie drzewa Accessibility Docka,
znalezienie grupy o identyfikatorze `mc`, pobranie przycisków-miniatur i dopasowanie ich do
prawdziwych okien po tytule, z fallbackiem na nazwę aplikacji i proporcje.

Pomiar wykonany przed napisaniem linijki kodu obalił potrzebę tego wszystkiego. Z otwartym Mission
Control zwykła lista okien (`CGWindowListCopyWindowInfo`) raportuje każde okno **już w pozycji
i rozmiarze miniatury**. Miniatury nie są osobnymi obiektami — to te same okna, przeskalowane przez
window server.

Pomiar na macOS 26.6.2 (Dock pid 31653), z otwartym Mission Control:

```
L18  #62464  pid31653  Dock      0,0 3360x1890      ← tło Mission Control
L17  #62467  pid31653  Dock      82,760 141x109     ← plakietki z ikonami aplikacji
L0   #61483  pid33646  Arc       782,930 634x497    ← miniatura, nie okno
L0   #61481  pid1538   Finder    36,329 298x160
```

Wynika z tego trzykrotne uproszczenie:

- `kCGWindowNumber` **jest** prawdziwym `CGWindowID`, a `kCGWindowOwnerPID` jego procesem —
  nie ma czego dopasowywać. Znika dopasowywanie po tytule, fallback na proporcje i cały problem
  dwóch okien o tej samej nazwie.
- Trafienie w miniaturę to `CGRect.contains` po zbuforowanej tablicy, a nie obchód drzewa AX.
  To nie jest optymalizacja, tylko warunek działania: obchód AX w callbacku event tapa to
  synchroniczne IPC, za które system wyłącza tapa przez timeout.
- Na macOS 27, gdzie drzewo AX Mission Control przenosi się z Docka do WindowManagera,
  ta ścieżka pozostaje nietknięta; przesuwa się tylko warstwa tła.

Ten sam pomiar przesądził rzecz czwartą: **`kCGWindowName` było puste dla wszystkich okien**.
Tytuły okien wymagają uprawnienia do nagrywania ekranu. Dopasowywanie po tytule nie było więc
gorszą opcją — było opcją niemożliwą bez proszenia o drugie, znacznie bardziej inwazyjne
uprawnienie.

### 5.2 Wykrywanie Mission Control: poll, nie obserwator

Rozważone i odrzucone:

- **Powiadomienia `NSWorkspace`** — nie ma takiego powiadomienia. `activeSpaceDidChange` pada tylko
  wtedy, gdy Mission Control *skutkuje* zmianą Space'a.
- **Odpytywanie drzewa AX Docka** — synchroniczne IPC blokujące wątek wołającego do timeoutu.
  Osiem razy na sekundę to zagrożenie dla głównego wątku.
- **Powiadomienia `AXExpose*` z Docka** — realne, ale zawodne przy gestach trackpada, potrafią
  się spóźniać o sekundę, a Dock przestał je wysyłać na macOS 27. Zostawione poza v1: kupują około
  100 ms na otwarciu, kosztują całą klasę błędów z ponownym uzbrajaniem obserwatora po restarcie
  Docka.

Wybrane: poll listy okien co 120 ms, szukający okna `pid(Dock) @ warstwa 18` lub
`pid(WindowManager) @ warstwa 19`. Jedno zapytanie do window servera plus skan kilkudziesięciu
słowników — to nie jest IPC do Accessibility i nie blokuje się na cudzej pętli zdarzeń.

Dopasowanie **po pidzie**, nigdy po `kCGWindowOwnerName`. Na maszynie, na której to powstawało,
sąsiedzi Docka raportują się jako „Tapeta" i „Centrum sterowania" — reguła oparta na nazwie
przestałaby działać po cichu przy pierwszym systemie innym niż angielski.

Warstwa 20 też należy do Docka i też pojawia się wyłącznie przy otwartym Mission Control. Reguła
„jakakolwiek nietypowa warstwa Docka" byłaby więc tutaj prawdziwa przez przypadek — dlatego
sprawdzana jest konkretna liczba, a test pilnuje, żeby 20 nie przechodziło.

### 5.3 Asymetryczny debounce

Otwarcie: natychmiast, na pierwszym odczycie. Zamknięcie: po pięciu kolejnych chybieniach, czyli
około 600 ms.

Powód jest jeden i konkretny: swipe trzema palcami burzy i odbudowuje tło Mission Control
w połowie gestu. Sesja kończona na pierwszym chybieniu umierałaby użytkownikowi w ręce.
Sześćset milisekund jest dłuższe niż ta przerwa i znacznie krótsze niż czas potrzebny, żeby wyjść
z Mission Control i sięgnąć po środkowy przycisk gdzie indziej.

W czasie karencji kliknięcia **nie są** przechwytywane — bramkuje je żywy odczyt
`surfacePresent`, nie stan sesji. Sesja trwa po to, żeby nie zdejmować i nie zakładać tapa
czterdzieści razy w trakcie jednego gestu, a nie po to, żeby przejmować kliknięcia po wyjściu.

### 5.4 Dlaczego event tap żyje tylko przez sesję

Tap jest zakładany na `.begin` i zdejmowany na `.end`. To jedyna gwarancja, jaką da się dać
uczciwie: poza Mission Control taka nie ma, więc środkowy klik w przeglądarce nie przechodzi przez
żaden kod tej aplikacji.

Połykany jest również `.otherMouseUp` pasujący do połkniętego `.otherMouseDown`. Połknięty down
z dostarczonym upem zostawia niesparowane zdarzenie, które część aplikacji obsługuje źle.

Chybienie w tło też jest połykane. Przepuszczone trafiłoby do Mission Control, które na kliknięcie
w tło zamyka się — a użytkownik prosił o zamknięcie okna, nie o wyjście.

### 5.5 Co się dzieje po zamknięciu

Mission Control zostaje otwarte i **zamraża układ kafli**. Zmierzone na macOS 26.6.2, przez
zamknięcie okna przyciskiem AX przy otwartym Mission Control:

```
przed:   #62890 97,150 226x147   #62883 34,124   #62879 80,104   #62894 80,100
po 1 s:                          #62883 34,124   #62879 80,104   #62894 80,100
po 3 s:                          #62883 34,124   #62879 80,104   #62894 80,100
```

Zamknięte okno **naprawdę znika** — ubywa go z listy okien w ciągu sekundy. Pozostałe kafle nie
ruszają się co do piksela. Po zamkniętym oknie zostaje w Mission Control martwa obwiednia, która
dalej podświetla się pod kursorem, aż do wyjścia z Mission Control.

Szukane i nieznalezione dźwignie: Dock **nie udostępnia Mission Control w drzewie Accessibility**
(zrzut drzewa procesu Dock przy otwartym Mission Control zawiera wyłącznie `AXDockItem`,
żadnej grupy `mc`), więc nie ma czego nacisnąć. Powiadomienia rozproszone
`com.apple.dock.windowdrag.started` / `.ended`, których Dock nasłuchuje, nie ruszają układu.
Jedyne znalezione powiadomienia exposé — `com.apple.expose.awake` i `com.apple.expose.front.awake`
— przełączają Mission Control, czyli zamykają je, zamiast przebudować.

Ten sam objaw mają inne aplikacje tej klasy: [CloseUp #7](https://github.com/oomol-lab/CloseUp/issues/7)
i [MissionControlBuddy #10](https://github.com/namchind/MissionControlBuddy/issues/10), obie bez
odpowiedzi.

**Konsekwencja dla implementacji.** Pierwotny projekt zakładał coś odwrotnego — że siatka się
przekłada — i na tej podstawie ignorował kliknięcia przez 250 ms po zamknięciu, żeby drugi szybki
klik nie trafił w sąsiada. Skoro ramki nie drgają, tego zagrożenia nie ma, a strażnik na zegarze
ściennym tylko sprawiał, że zamykanie kilku okien pod rząd sprawiało wrażenie zepsutego. Został
usunięty. Zostaje samo wyczyszczenie cache'u: do najbliższego ticku (≤120 ms) kliknięcia są
chybieniami, a potem cache odtwarza się z listy okien — bez martwego okna, więc klik w jego
obwiednię nie robi nic.

### 5.6 Czego świadomie nie robimy

- **Nie syntetyzujemy ⌘W** dla okien bez przycisku zamknięcia. Wymagałoby to aktywowania cudzej
  aplikacji, co burzy Mission Control, a ⌘W w wielu programach zamyka kartę albo dokument, nie
  okno. No-op z wpisem w logu jest uczciwą odpowiedzią.
- **Nie ruszamy okien pełnoekranowych.** Ich kafle siedzą w pasku Spaces, mają inną geometrię
  i inne znaczenie — a przycisk zamknięcia raportują normalnie, więc sprawdzenie samego przycisku
  z przyjemnością zrobiłoby nie to, o co chodzi. Stąd odczyt atrybutu `AXFullScreen` (nie ma na
  niego publicznej stałej) i jawna odmowa.
- **Nie oferujemy zakończenia aplikacji** jako awaryjnego „zamknięcia". Zamknięcie okna i zamknięcie
  programu to dwie różne intencje.

## 6. Decyzje techniczne

### 6.1 Sandbox wyłączony

Proces w sandboxie nie dostanie uprawnienia Accessibility do cudzych aplikacji. To nie jest
zaniedbanie do naprawienia później — to warunek istnienia tej aplikacji. Konsekwencja:
dystrybucja przez Mac App Store jest wykluczona, zostaje Developer ID.

### 6.2 Osobna tożsamość TCC dla builda Debug

Uprawnienie Accessibility jest kluczowane po identyfikatorze bundla i tożsamości podpisu.
Dwie rzeczy z tego wynikają.

Po pierwsze, podpis ad-hoc przelicza hash przy każdym buildzie, więc zgoda przepadałaby po każdym
`make debug` — na featurze, który bez niej nie robi zupełnie nic. Stąd `Apple Development`
jako stała tożsamość.

Po drugie, Debug dostaje własny identyfikator (`dev.kedrzu.PowerUps.dev`) i własną nazwę
(„PowerUps Dev"), żeby nadawanie i cofanie zgody w pętli deweloperskiej — a przy tym featurze
cofa się ją często, testując punkt 9 weryfikacji — nie dotykało zgody wydanej kopii
zainstalowanej w `/Applications`.

`PRODUCT_NAME` zostaje w obu konfiguracjach „PowerUps": ścieżka hosta testów jest z niego
wyprowadzana, a zmiana nazwy produktu w Debug rozspójniłaby `make test`.

### 6.3 `_AXUIElementGetWindow` przez `dlsym`, nie `@_silgen_name`

To jedyne prywatne API w projekcie i jedyny most między `CGWindowID` a `AXUIElement`; nic
publicznego ich nie łączy.

Wiązanie przez `@_silgen_name` jest wiązaniem na etapie linkowania: gdyby Apple usunęło symbol,
aplikacja nie degradowałaby się, tylko **nie wstawałaby wcale**, z błędem dyld. `dlsym` daje w tej
sytuacji `nil`, PowerUp zgłasza się jako niedostępny, a reszta aplikacji działa dalej. Koszt: około
dziesięciu linijek.

### 6.4 Jeden target zamiast dwóch modułów

Rozważane: osobny target biblioteki, żeby granica modułu strukturalnie wymuszała regułę
„Core importuje tylko Foundation". Odrzucone na rzecz katalogu `Core/` i testu
`CoreImportGuardTests`, który przechodzi po źródłach i wywala się na pierwszym `import AppKit`.
Ten sam efekt, o jeden target i jeden komplet ustawień podpisu mniej — i spójnie z sąsiednim
projektem `elapse`.

### 6.5 Odczyt listy okien przez `NSNumber`

Wpisy z `CGWindowList` to `[String: Any]` z zapakowanymi `NSNumber`ami, a `Any` nie konwertuje
między typami liczbowymi przy wyjściu: `entry[…] as? CGWindowID` zwraca `nil` dla zapakowanego
`Int`, choć wartość się mieści.

Warto zapisać, jak to wyszło: pierwsza wersja kodu miała dokładnie ten błąd i **przechodziła
kompilację bez jednego ostrzeżenia**. Złapały go dopiero testy jednostkowe — w działającej
aplikacji objawiłby się jako feature, który po prostu nic nie robi, bez błędu i bez śladu w logu.
Stąd `WindowListKeys.swift` jako jedyna droga odczytu.

---

## 7. Setup projektu i pierwszy PowerUp (2026-09-21)

Repozytorium zainicjalizowane jako bliźniak sąsiedniego `elapse`: Swift 6 ze `strict concurrency`,
AppKit + SwiftUI, zero zależności zewnętrznych, XcodeGen jako źródło prawdy, `Makefile` jako jedyny
punkt wejścia, dokumentacja po polsku i komentarze w kodzie po angielsku.

Zaimplementowany pierwszy i na razie jedyny PowerUp — zamykanie okien z Mission Control środkowym
przyciskiem myszy — wraz z szkieletem dla kolejnych: protokół `PowerUp`, rejestr z `reconcile()`,
menu w pasku i okno Ustawień.

38 testów jednostkowych pokrywa odcisk warstw, reduktor cyklu życia sesji, parsowanie i filtrowanie
listy okien, hit-test, konwersję współrzędnych, reguły rejestru i strażnika importów w `Core/`.
Reszta wymaga człowieka przy Mission Control — lista w `README.md`.


## 8. Mission Control zamraża układ kafli (2026-09-21)

Pierwszy raport z używania: po zamknięciu okna zostaje jego obwiednia, dalej podświetlana pod
kursorem; przy kilku nałożonych oknach Findera zbiera się kilka martwych obwiedni.

Pomiar rozstrzygnął, że okno jest zamykane poprawnie i naprawdę znika z listy okien — artefakt
jest po stronie Docka, który buduje układ Mission Control raz, przy otwarciu, i nie reaguje na
zniknięcie okna. Szczegóły i wykluczone dźwignie: sekcja 5.5.

Z tego wynikła jedna zmiana w kodzie: usunięcie 250 ms karencji po zamknięciu, której jedynym
uzasadnieniem było przekładanie się siatki. `README.md` prostuje obietnicę, która była nieprawdziwa
od pierwszego commita.
