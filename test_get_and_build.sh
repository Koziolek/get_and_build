#!/usr/bin/env bash

# ============================================================================
# Testy dla get_and_build
# Uruchomienie:  ./test_get_and_build.sh
# Wymaga:        shunit2 w PATH lub w ../shunit2/shunit2
# ============================================================================

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# Załaduj bibliotekę
# shellcheck source=get_and_build
. "${SCRIPT_DIR}/get_and_build"

# --- Katalogi tymczasowe ---

_TEST_TMPDIR=""
_TEST_PLUGINS_DIR=""
_TEST_PROJECT_DIR=""

setUp() {
  _TEST_TMPDIR="$(mktemp -d)"
  _TEST_PLUGINS_DIR="${_TEST_TMPDIR}/plugins"
  _TEST_PROJECT_DIR="${_TEST_TMPDIR}/project"
  mkdir -p "$_TEST_PLUGINS_DIR" "$_TEST_PROJECT_DIR"
}

tearDown() {
  rm -rf "$_TEST_TMPDIR"
}

# --- Pomocnicze ---

_create_plugin() {
  local name="$1" detect="$2" cmd="$3" file="${4:-10-${name}.sh}"
  cat > "${_TEST_PLUGINS_DIR}/${file}" <<EOF
PLUGIN_NAME="${name}"
PLUGIN_DETECT="${detect}"
PLUGIN_CMD="${cmd}"
EOF
}

_init_git_repo() {
  git -C "$_TEST_PROJECT_DIR" init --quiet
  git -C "$_TEST_PROJECT_DIR" commit --allow-empty -m "init" --quiet
}

# ============================================================================
# Testy: --help
# ============================================================================

test_help_returns_zero() {
  local output
  output=$(get_and_build --help 2>&1)
  assertEquals "--help powinien zwrócić 0" 0 $?
}

test_help_shows_usage() {
  local output
  output=$(get_and_build --help 2>&1)
  assertContains "powinien wyświetlić 'get_and_build'" "$output" "get_and_build"
  assertContains "powinien wyświetlić '--skip-pull'" "$output" "--skip-pull"
  assertContains "powinien wyświetlić '--dry-run'" "$output" "--dry-run"
  assertContains "powinien wyświetlić '--list'" "$output" "--list"
}

# ============================================================================
# Testy: nieznana opcja
# ============================================================================

test_unknown_option_returns_error() {
  local output
  output=$(get_and_build --nonexistent 2>&1)
  assertNotEquals "nieznana opcja powinna zwrócić błąd" 0 $?
}

test_unknown_option_shows_error_message() {
  local output
  output=$(get_and_build --nonexistent 2>&1)
  assertContains "powinien wyświetlić komunikat o błędzie" "$output" "Nieznana opcja"
}

# ============================================================================
# Testy: --list
# ============================================================================

test_list_shows_loaded_plugins() {
  _create_plugin "maven" "pom.xml" "mvn clean verify"
  _create_plugin "npm" "package.json" "npm test" "40-npm.sh"

  local output
  output=$(get_and_build --list -p "$_TEST_PLUGINS_DIR" 2>&1)
  assertEquals "--list powinien zwrócić 0" 0 $?
  assertContains "powinien wyświetlić maven" "$output" "maven"
  assertContains "powinien wyświetlić npm" "$output" "npm"
  assertContains "powinien wyświetlić pom.xml" "$output" "pom.xml"
}

test_list_with_no_plugins_returns_error() {
  # pusty katalog pluginów
  local output
  output=$(get_and_build --list -p "$_TEST_PLUGINS_DIR" 2>&1)
  assertNotEquals "--list bez pluginów powinien zwrócić błąd" 0 $?
}

test_list_with_nonexistent_dir_returns_error() {
  local output
  output=$(get_and_build --list -p "${_TEST_TMPDIR}/nonexistent" 2>&1)
  assertNotEquals "nieistniejący katalog powinien zwrócić błąd" 0 $?
  assertContains "komunikat o błędzie" "$output" "nie istnieje"
}

# ============================================================================
# Testy: ładowanie pluginów
# ============================================================================

test_incomplete_plugin_is_skipped() {
  # Plugin bez PLUGIN_CMD
  cat > "${_TEST_PLUGINS_DIR}/10-broken.sh" <<'EOF'
PLUGIN_NAME="broken"
PLUGIN_DETECT="broken.txt"
EOF
  _create_plugin "good" "good.txt" "echo ok" "20-good.sh"

  local output
  output=$(get_and_build --list -p "$_TEST_PLUGINS_DIR" 2>&1)
  assertEquals 0 $?
  assertContains "powinien ostrzec o niekompletnym pluginie" "$output" "niekompletny"
  assertContains "powinien załadować poprawny plugin" "$output" "good"
}

test_plugins_loaded_in_alphabetical_order() {
  _create_plugin "second" "b.txt" "echo b" "20-second.sh"
  _create_plugin "first" "a.txt" "echo a" "10-first.sh"

  local output
  output=$(get_and_build --list -p "$_TEST_PLUGINS_DIR" 2>&1)

  # first powinien pojawić się przed second
  local pos_first pos_second
  pos_first=$(echo "$output" | grep -n "first" | head -1 | cut -d: -f1)
  pos_second=$(echo "$output" | grep -n "second" | head -1 | cut -d: -f1)
  assertTrue "first (linia ${pos_first}) powinien być przed second (linia ${pos_second})" \
    "[ $pos_first -lt $pos_second ]"
}

# ============================================================================
# Testy: detekcja systemu budowania
# ============================================================================

test_detect_maven_project() {
  _create_plugin "maven" "pom.xml" "echo BUILD_MAVEN"
  touch "${_TEST_PROJECT_DIR}/pom.xml"
  _init_git_repo

  local output
  output=$(get_and_build --dry-run --skip-pull -p "$_TEST_PLUGINS_DIR" "$_TEST_PROJECT_DIR" 2>&1)
  assertEquals 0 $?
  assertContains "powinien wykryć maven" "$output" "maven"
  assertContains "powinien informować o dry-run" "$output" "dry-run"
}

test_detect_gradle_with_multiple_detect_files() {
  _create_plugin "gradle" "build.gradle | build.gradle.kts" "echo BUILD_GRADLE"
  touch "${_TEST_PROJECT_DIR}/build.gradle.kts"
  _init_git_repo

  local output
  output=$(get_and_build --dry-run --skip-pull -p "$_TEST_PLUGINS_DIR" "$_TEST_PROJECT_DIR" 2>&1)
  assertEquals 0 $?
  assertContains "powinien wykryć gradle przez kts" "$output" "gradle"
}

test_no_build_system_detected_returns_error() {
  _create_plugin "maven" "pom.xml" "echo BUILD_MAVEN"
  _init_git_repo
  # brak pom.xml w projekcie

  local output
  output=$(get_and_build --skip-pull -p "$_TEST_PLUGINS_DIR" "$_TEST_PROJECT_DIR" 2>&1)
  assertNotEquals "brak systemu powinien zwrócić błąd" 0 $?
  assertContains "komunikat o błędzie" "$output" "Nie rozpoznano"
}

test_first_matching_plugin_wins() {
  _create_plugin "maven" "pom.xml" "echo MAVEN_WINS" "10-maven.sh"
  _create_plugin "npm" "package.json" "echo NPM_WINS" "40-npm.sh"
  touch "${_TEST_PROJECT_DIR}/pom.xml"
  touch "${_TEST_PROJECT_DIR}/package.json"
  _init_git_repo

  local output
  output=$(get_and_build --dry-run --skip-pull -p "$_TEST_PLUGINS_DIR" "$_TEST_PROJECT_DIR" 2>&1)
  assertEquals 0 $?
  assertContains "maven (priorytet 10) powinien wygrać" "$output" "maven"
}

# ============================================================================
# Testy: --skip-pull
# ============================================================================

test_skip_pull_does_not_require_git_repo() {
  _create_plugin "npm" "package.json" "echo ok"
  touch "${_TEST_PROJECT_DIR}/package.json"
  # brak git init!

  local output
  output=$(get_and_build --skip-pull --dry-run -p "$_TEST_PLUGINS_DIR" "$_TEST_PROJECT_DIR" 2>&1)
  assertEquals "--skip-pull nie powinien wymagać repo git" 0 $?
  assertContains "powinien poinformować o pominięciu" "$output" "Pomijam git pull"
}

# ============================================================================
# Testy: git pull (bez --skip-pull)
# ============================================================================

test_non_git_dir_returns_error() {
  _create_plugin "npm" "package.json" "echo ok"
  touch "${_TEST_PROJECT_DIR}/package.json"
  # brak git init

  local output
  output=$(get_and_build -p "$_TEST_PLUGINS_DIR" "$_TEST_PROJECT_DIR" 2>&1)
  assertNotEquals "nie-repo powinno zwrócić błąd" 0 $?
  assertContains "komunikat o braku repo" "$output" "nie jest repozytorium Git"
}

# ============================================================================
# Testy: budowanie (--dry-run vs rzeczywiste)
# ============================================================================

test_dry_run_does_not_execute_build() {
  local marker="${_TEST_TMPDIR}/build_was_run"
  _create_plugin "test" "marker.txt" "touch ${marker}"
  touch "${_TEST_PROJECT_DIR}/marker.txt"
  _init_git_repo

  get_and_build --dry-run --skip-pull -p "$_TEST_PLUGINS_DIR" "$_TEST_PROJECT_DIR" >/dev/null 2>&1
  assertFalse "dry-run nie powinien uruchomić komendy build" "[ -f '$marker' ]"
}

test_build_executes_plugin_command() {
  local marker="${_TEST_TMPDIR}/build_was_run"
  _create_plugin "test" "marker.txt" "touch ${marker}"
  touch "${_TEST_PROJECT_DIR}/marker.txt"
  _init_git_repo

  get_and_build --skip-pull -p "$_TEST_PLUGINS_DIR" "$_TEST_PROJECT_DIR" >/dev/null 2>&1
  assertTrue "build powinien uruchomić komendę (utworzyć plik marker)" "[ -f '$marker' ]"
}

test_build_failure_returns_error() {
  _create_plugin "fail" "fail.txt" "false"
  touch "${_TEST_PROJECT_DIR}/fail.txt"
  _init_git_repo

  local output
  output=$(get_and_build --skip-pull -p "$_TEST_PLUGINS_DIR" "$_TEST_PROJECT_DIR" 2>&1)
  assertNotEquals "nieudany build powinien zwrócić błąd" 0 $?
  assertContains "komunikat o nieudanym budowaniu" "$output" "nie powiodło się"
}

test_build_success_shows_ok_message() {
  _create_plugin "good" "good.txt" "true"
  touch "${_TEST_PROJECT_DIR}/good.txt"
  _init_git_repo

  local output
  output=$(get_and_build --skip-pull -p "$_TEST_PLUGINS_DIR" "$_TEST_PROJECT_DIR" 2>&1)
  assertEquals 0 $?
  assertContains "komunikat o sukcesie" "$output" "zakończone pomyślnie"
}

# ============================================================================
# Testy: kolory i logowanie (samodzielność)
# ============================================================================

test_log_functions_defined_after_source() {
  assertTrue "_gab_log_info powinna być zdefiniowana" "declare -F _gab_log_info >/dev/null"
  assertTrue "_gab_log_warn powinna być zdefiniowana" "declare -F _gab_log_warn >/dev/null"
  assertTrue "_gab_log_error powinna być zdefiniowana" "declare -F _gab_log_error >/dev/null"
  assertTrue "_gab_log_ok powinna być zdefiniowana" "declare -F _gab_log_ok >/dev/null"
}

test_color_variables_defined_after_source() {
  assertTrue "_GAB_BOLD powinna być ustawiona" "[ -n \"\${_GAB_BOLD+x}\" ]"
  assertTrue "_GAB_NC powinna być ustawiona" "[ -n \"\${_GAB_NC+x}\" ]"
  assertTrue "_GAB_RED powinna być ustawiona" "[ -n \"\${_GAB_RED+x}\" ]"
}

test_function_exported() {
  local exported
  exported=$(declare -Fx get_and_build 2>&1)
  assertContains "get_and_build powinna być wyeksportowana" "$exported" "get_and_build"
}

# ============================================================================
# Załaduj shunit2
# ============================================================================

. $WORKSPACE_TOOLS/shunit2/shunit2
