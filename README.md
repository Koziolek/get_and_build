# get_and_build (gab)

Samodzielna funkcja bash do automatycznego `git pull` + wykrywania systemu budowania + budowania projektu.

Skrypt działa jako biblioteka — nie jest samowykonywalny. Eksportuje jedną publiczną funkcję `get_and_build`,
dostępną w sesji po załadowaniu pliku przez `source`. Nie wymaga żadnych zewnętrznych zależności — kolory
i logowanie są wbudowane.

## Struktura projektu

```
gab/
├── get_and_build            # główny skrypt (biblioteka)
├── test_get_and_build.sh    # testy (shunit2)
├── plugins/                 # katalog pluginów
│   ├── 10-maven.sh
│   ├── 20-gradle.sh
│   ├── 30-mix.sh
│   ├── 40-npm.sh
│   └── 50-cargo.sh
└── README.md
```

## Instalacja

```bash
# Załaduj funkcję w bieżącej sesji:
source /ścieżka/do/gab/get_and_build

# Lub dodaj do ~/.bashrc żeby była zawsze dostępna:
echo 'source /ścieżka/do/gab/get_and_build' >> ~/.bashrc
source ~/.bashrc
```

Katalog `plugins/` musi znajdować się obok pliku `get_and_build` — ścieżka
jest rozwiązywana automatycznie względem lokalizacji skryptu.

## Użycie

```bash
# W katalogu projektu — pull + wykryj + zbuduj:
get_and_build

# Wskazanie katalogu projektu:
get_and_build /ścieżka/do/projektu

# Pomiń git pull:
get_and_build -s
get_and_build --skip-pull

# Tylko wykryj system budowania (dry run), nie buduj:
get_and_build -d
get_and_build --dry-run

# Wylistuj załadowane pluginy:
get_and_build -l
get_and_build --list

# Użyj alternatywnego katalogu pluginów:
get_and_build -p /ścieżka/do/pluginów

# Pokaż pomoc:
get_and_build -h
get_and_build --help

# Połączenie flag:
get_and_build --skip-pull --dry-run /ścieżka/do/projektu
```

## System pluginów

Pluginy znajdują się w katalogu `plugins/` obok pliku `get_and_build`.
Każdy plugin to plik `.sh` definiujący 3 zmienne:

```bash
PLUGIN_NAME="nazwa"           # Nazwa systemu budowania
PLUGIN_DETECT="plik.xyz"      # Plik(i) do wykrycia (separator: |)
PLUGIN_CMD="polecenie build"  # Komenda budowania
```

### Wbudowane pluginy

| Priorytet | Nazwa  | Wykrywanie                           | Komenda                     |
|-----------|--------|--------------------------------------|-----------------------------|
| 10        | maven  | `pom.xml`                            | `mvn clean verify`          |
| 20        | gradle | `build.gradle` \| `build.gradle.kts` | `gradle clean check`        |
| 30        | mix    | `mix.exs`                            | `mix clean && mix test`     |
| 40        | npm    | `package.json`                       | `npm ci && npm test`        |
| 50        | cargo  | `Cargo.toml`                         | `cargo clean && cargo test` |

### Konwencja nazewnicza

Pliki pluginów: `NN-nazwa.sh`, gdzie `NN` to priorytet (niższy = sprawdzany wcześniej).

Przykład: jeśli projekt ma zarówno `pom.xml` jak i `package.json`,
plugin `10-maven.sh` wygra z `40-npm.sh`.

### Dodawanie nowego systemu budowania

```bash
# plugins/60-sbt.sh
PLUGIN_NAME="sbt"
PLUGIN_DETECT="build.sbt"
PLUGIN_CMD="sbt clean test"
```

Gotowe. Żadnych zmian w skrypcie głównym.

### Detekcja wielu plików

Jeśli system budowania może mieć różne pliki konfiguracyjne, rozdziel je znakiem `|`:

```bash
PLUGIN_DETECT="build.gradle | build.gradle.kts"
```

Wystarczy, że jeden z nich istnieje w katalogu projektu.

## Testy

Testy korzystają z frameworka [shunit2](https://github.com/kward/shunit2).

### Uruchamianie testów

```bash
cd gab
./test_get_and_build.sh
```

Skrypt automatycznie szuka `shunit2` w zmiennej `$WORKSPACE_TOOLS/shunit2/shunit2`.

### Co jest testowane

| Grupa                    | Opis                                                                    |
|--------------------------|-------------------------------------------------------------------------|
| `--help`                 | Kod powrotu, obecność elementów w tekście pomocy                        |
| Nieznana opcja           | Kod błędu, komunikat o nieznanej opcji                                  |
| `--list`                 | Wyświetlanie pluginów, pusty katalog, nieistniejący katalog             |
| Ładowanie pluginów       | Pomijanie niekompletnych pluginów, kolejność alfabetyczna               |
| Detekcja systemu         | Pojedynczy plik, wieloplikowy detect, brak systemu, priorytet pluginów  |
| `--skip-pull`            | Działanie bez repozytorium git                                          |
| Git pull                 | Błąd dla katalogu niebędącego repozytorium                             |
| Build                    | Dry-run nie uruchamia, rzeczywiste wykonanie, obsługa błędu, sukces     |
| Samodzielność            | Definicje kolorów i logowania obecne, funkcja wyeksportowana            |

Wszystkie testy używają katalogów tymczasowych (`mktemp`), które są czyszczone w `tearDown` po każdym teście.
