# get_and_build

Skrypt do automatycznego pull + budowania projektów z auto-detekcją systemu budowania.

## Instalacja

```bash
# Skopiuj katalog get_and_build gdziekolwiek chcesz
# Dodaj do PATH:
echo 'export PATH="$HOME/get_and_build:$PATH"' >> ~/.bashrc
source ~/.bashrc
```

## Użycie

```bash
# W katalogu projektu:
get_and_build

# Wskazanie katalogu:
get_and_build /ścieżka/do/projektu

# Bez git pull:
get_and_build --skip-pull

# Tylko detekcja (dry run):
get_and_build --dry-run

# Lista dostępnych pluginów:
get_and_build --list
```

## System pluginów

Pluginy znajdują się w katalogu `plugins/` obok skryptu głównego.
Każdy plugin to plik `.sh` eksportujący 3 zmienne:

```bash
PLUGIN_NAME="nazwa"           # Nazwa systemu budowania
PLUGIN_DETECT="plik.xyz"      # Plik(i) do wykrycia (separator: |)
PLUGIN_CMD="polecenie build"  # Komenda budowania
```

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

Jeśli system budowania może mieć różne pliki konfiguracyjne:

```bash
PLUGIN_DETECT="build.gradle | build.gradle.kts"
```

Wystarczy, że jeden z nich istnieje.
