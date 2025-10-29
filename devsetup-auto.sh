#!/usr/bin/env bash
set -euo pipefail

# Merolizz DevSetup (Linux/macOS) – Full Auto
# - Profiles: Full (native) / Light (client+containers)
# - Optional Docker stack (Docker + kubectl)
# - Base tools: git, python3, node, yarn, pnpm, VS Code (macOS)
# - Dev runtimes: JDK 17+21, gradle, flutter, android studio/sdk
# - Web tools: Postman, Chrome, Firefox
# - Databases (native): PostgreSQL, Redis, MongoDB
# - Docker Compose DB stack (Light): writes .env and docker-compose.yml
# - Verification: --verify

ts() { date '+%Y-%m-%d %H:%M:%S'; }
log() { printf '[%s][%s] %s\n' "$(ts)" "$1" "$2"; }
info(){ log INFO "$*"; }
warn(){ log WARN "$*"; }
err() { log ERROR "$*"; }

FULL=false LIGHT=false YES=false DRYRUN=false WITH_DOCKER=false SKIP_ANDROID=false SKIP_VS=false VERIFY=false
DB_USER="devuser" DB_PASS="devpass" DB_NAME="devdb" MONGO_USER="devroot" MONGO_PASS="devpass" PG_PORT=5432 REDIS_PORT=6379 MONGO_PORT=27017

while [[ $# -gt 0 ]]; do
  case "$1" in
    -f|--full) FULL=true ;;
    -l|--light) LIGHT=true ;;
    -y|--yes) YES=true ;;
    --dry-run) DRYRUN=true ;;
    --with-docker) WITH_DOCKER=true ;;
    --skip-android) SKIP_ANDROID=true ;;
    --skip-vsbuildtools) SKIP_VS=true ;;
    --verify) VERIFY=true ;;
    --db-user) DB_USER="$2"; shift ;;
    --db-pass) DB_PASS="$2"; shift ;;
    --db-name) DB_NAME="$2"; shift ;;
    --mongo-user) MONGO_USER="$2"; shift ;;
    --mongo-pass) MONGO_PASS="$2"; shift ;;
    --pg-port) PG_PORT="$2"; shift ;;
    --redis-port) REDIS_PORT="$2"; shift ;;
    --mongo-port) MONGO_PORT="$2"; shift ;;
    *) warn "Unknown arg: $1" ;;
  esac
  shift
done

echo "Merolizz DevSetup full auto installer (Linux/macOS)"
echo "Usage: ./devsetup-auto.sh [--verify] [--with-docker] [--skip-android] [--full|--light] [--yes] [--dry-run]"

OS=unknown PKG=unknown SUDO=sudo
if [[ "$(uname)" == "Darwin" ]]; then OS=macos; PKG=brew; SUDO=""; fi
if [[ -f /etc/os-release ]]; then . /etc/os-release; case "$ID" in
  ubuntu|debian) OS=linux; PKG=apt ;;
  fedora|rhel|centos|rocky|almalinux) OS=linux; PKG=dnf ;;
  arch|manjaro) OS=linux; PKG=pacman ;;
  opensuse*|sles) OS=linux; PKG=zypper ;;
  *) OS=linux; PKG=apt ;;
esac; fi

run() { if $DRYRUN; then info "[DryRun] $*"; else bash -c "$*"; fi }
have() { command -v "$1" >/dev/null 2>&1; }

pkg_install() {
  local name="$1"; shift
  info "Installing $name"
  case "$PKG" in
    brew)
      for p in "$@"; do
        [[ -z "$p" ]] && continue
        if [[ "$p" == cask:* ]]; then run "brew install --cask ${p#cask:}" && return 0; else run "brew install $p" && return 0; fi
      done ;;
    apt)
      run "$SUDO apt-get update -y" || true
      for p in "$@"; do [[ -n "$p" ]] && run "$SUDO apt-get install -y $p" && return 0; done ;;
    dnf)
      for p in "$@"; do [[ -n "$p" ]] && run "$SUDO dnf install -y $p" && return 0; done ;;
    pacman)
      run "$SUDO pacman -Sy --noconfirm" || true
      for p in "$@"; do [[ -n "$p" ]] && run "$SUDO pacman -S --noconfirm $p" && return 0; done ;;
    zypper)
      for p in "$@"; do [[ -n "$p" ]] && run "$SUDO zypper --non-interactive install $p" && return 0; done ;;
  esac
  warn "Install failed/fallbacks exhausted: $name"
  return 1
}

ensure_base_tools() {
  info "Ensuring base tools"
  have git || pkg_install "Git" git git-core
  have python3 || pkg_install "Python 3" python3 python
  if ! have node; then
    case "$PKG" in
      brew) pkg_install "Node.js" node ;;
      apt|dnf|pacman|zypper) pkg_install "Node.js" nodejs npm ;;
    esac
  fi
  if have corepack; then run "corepack enable" || true; fi
  have pnpm || { if have corepack; then run "corepack prepare pnpm@latest --activate"; else pkg_install "pnpm" pnpm; fi }
  have yarn || { if have corepack; then run "corepack prepare yarn@stable --activate"; else pkg_install "Yarn" yarn; fi }
  if [[ "$OS" == "macos" ]]; then pkg_install "VS Code" cask:visual-studio-code || true; fi
}

ensure_docker_stack() {
  $WITH_DOCKER || { warn "Docker stack skipped (--with-docker to include)"; return 0; }
  info "Ensuring Docker stack"
  if [[ "$OS" == "macos" ]]; then
    pkg_install "Docker Desktop" cask:docker || true
  else
    have docker || pkg_install "Docker" docker.io docker docker-ce
    have systemctl && run "$SUDO systemctl enable --now docker" || true
  fi
  have kubectl || pkg_install "kubectl" kubectl kubernetes-client || true
}

ensure_web_tools() {
  info "Ensuring web tools"
  if [[ "$OS" == "macos" ]]; then
    pkg_install "Postman" cask:postman || true
    pkg_install "Chrome" cask:google-chrome || true
    pkg_install "Firefox" cask:firefox || true
  else
    pkg_install "Postman" postman || true
    pkg_install "Chrome" google-chrome-stable chromium-browser || true
    pkg_install "Firefox" firefox || true
  fi
}

ensure_dev_runtimes() {
  info "Ensuring dev runtimes (JDK, Gradle, Flutter)"
  if [[ "$OS" == "macos" ]]; then
    brew tap homebrew/cask-versions || true
    pkg_install "OpenJDK 17" openjdk@17 || true
    pkg_install "OpenJDK 21" openjdk@21 || true
    pkg_install "Gradle" gradle || true
    pkg_install "Flutter" flutter || true
    $SKIP_ANDROID || pkg_install "Android Studio" cask:android-studio || true
  else
    pkg_install "OpenJDK 17" openjdk-17-jdk java-17-openjdk || true
    pkg_install "OpenJDK 21" openjdk-21-jdk java-21-openjdk || true
    pkg_install "Gradle" gradle || true
    pkg_install "Flutter" flutter || true
    $SKIP_ANDROID || pkg_install "Android Studio" android-studio || true
  fi
}

configure_android() {
  $SKIP_ANDROID && { warn "Android setup skipped"; return 0; }
  info "Configuring Android SDK"
  local sdk="$HOME/Android/Sdk"
  mkdir -p "$sdk"
  export ANDROID_HOME="$sdk"
  export ANDROID_SDK_ROOT="$sdk"
  local paths=("$sdk/platform-tools" "$sdk/emulator" "$sdk/cmdline-tools/latest/bin")
  for p in "${paths[@]}"; do [[ ":$PATH:" == *":$p:"* ]] || PATH="$PATH:$p"; done
  if command -v sdkmanager >/dev/null 2>&1; then
    run "yes | sdkmanager --sdk_root=$sdk 'cmdline-tools;latest' 'platform-tools' 'platforms;android-34' 'build-tools;34.0.0' 'emulator'"
    run "yes | sdkmanager --licenses --sdk_root=$sdk" || true
  else
    warn "sdkmanager not found; ensure Android Studio installs Command-line Tools."
  fi
  local profile
  if [[ -n "${ZSH_VERSION-}" ]]; then profile="$HOME/.zshrc"; else profile="$HOME/.bashrc"; fi
  if ! grep -q 'ANDROID_SDK_ROOT' "$profile" 2>/dev/null; then
    cat >>"$profile" <<EOF
# Merolizz DevSetup Android SDK
export ANDROID_HOME="$sdk"
export ANDROID_SDK_ROOT="$sdk"
export PATH="\$PATH:\$ANDROID_SDK_ROOT/platform-tools:\$ANDROID_SDK_ROOT/emulator:\$ANDROID_SDK_ROOT/cmdline-tools/latest/bin"
EOF
    info "Android SDK environment persisted to $profile"
  fi
}

configure_flutter() {
  if ! have flutter; then warn "Flutter not found in PATH"; return 0; fi
  run "flutter config --enable-web"
  case "$OS" in
    macos) run "flutter config --enable-macos-desktop" ;;
    linux) run "flutter config --enable-linux-desktop" ;;
  esac
  run "flutter precache --web" || true
  run "flutter doctor -v" || true
}

install_databases_native() {
  info "Installing databases (native)"
  pkg_install "PostgreSQL" postgresql postgresql-16 || true
  pkg_install "Redis" redis redis-server || true
  pkg_install "MongoDB" mongodb-community mongodb || true
}

compose_write_env() {
  local file=".env"
  [[ -f "$file" ]] || cat >"$file" <<EOF
POSTGRES_USER=$DB_USER
POSTGRES_PASSWORD=$DB_PASS
POSTGRES_DB=$DB_NAME
PG_PORT=$PG_PORT
REDIS_PORT=$REDIS_PORT
MONGO_INITDB_ROOT_USERNAME=$MONGO_USER
MONGO_INITDB_ROOT_PASSWORD=$MONGO_PASS
MONGO_PORT=$MONGO_PORT
TZ=UTC
LANG=C.UTF-8
EOF
  info ".env written"
}

compose_write_dbs() {
  cat > docker-compose.yml <<'YML'
services:
  postgres:
    image: postgres:16-alpine
    container_name: postgres
    environment:
      POSTGRES_USER: ${POSTGRES_USER}
      POSTGRES_PASSWORD: ${POSTGRES_PASSWORD}
      POSTGRES_DB: ${POSTGRES_DB}
    ports:
      - "${PG_PORT}:5432"
    volumes:
      - pgdata:/var/lib/postgresql/data
  redis:
    image: redis:7-alpine
    container_name: redis
    ports:
      - "${REDIS_PORT}:6379"
  mongo:
    image: mongo:7
    container_name: mongo
    environment:
      MONGO_INITDB_ROOT_USERNAME: ${MONGO_INITDB_ROOT_USERNAME}
      MONGO_INITDB_ROOT_PASSWORD: ${MONGO_INITDB_ROOT_PASSWORD}
    ports:
      - "${MONGO_PORT}:27017"
    volumes:
      - mongodata:/data/db
volumes:
  pgdata:
  mongodata:
YML
  info "docker-compose.yml written"
}

compose_up() {
  if have docker; then run "docker compose up -d" || run "docker-compose up -d"; else warn "Docker CLI not found; skipping compose up."; fi
}

verify_env() {
  echo "\n=== Verification ==="
  for c in git node npm pnpm yarn; do command -v "$c" >/dev/null && echo "[ OK ] $c" || echo "[FAIL] $c"; done
  if java -version >/dev/null 2>&1; then echo "[ OK ] Java"; else echo "[FAIL] Java"; fi
  command -v gradle >/dev/null 2>&1 && echo "[ OK ] Gradle" || echo "[FAIL] Gradle"
  command -v dotnet >/dev/null 2>&1 && echo "[ OK ] .NET SDK" || echo "[FAIL] .NET SDK"
  command -v flutter >/dev/null 2>&1 && echo "[ OK ] Flutter" || echo "[FAIL] Flutter"
  [[ -n "${ANDROID_SDK_ROOT-}${ANDROID_HOME-}" ]] && echo "[ OK ] Android SDK" || echo "[FAIL] Android SDK"
  command -v adb >/dev/null 2>&1 && echo "[ OK ] ADB" || echo "[FAIL] ADB"
}

profile_full() {
  ensure_base_tools
  ensure_docker_stack
  ensure_web_tools
  install_databases_native
  ensure_dev_runtimes
  configure_android
  configure_flutter
}

profile_light() {
  ensure_base_tools
  ensure_docker_stack
  ensure_web_tools
  compose_write_env
  compose_write_dbs
  compose_up
}

if $VERIFY; then verify_env; exit 0; fi

if ! $FULL && ! $LIGHT; then
  if $YES; then FULL=true; else echo "Select profile: 1) Full  2) Light"; read -r -p "Choice (1/2): " CH; [[ "$CH" == "2" ]] && LIGHT=true || FULL=true; fi
fi

if $FULL; then profile_full; else profile_light; fi
verify_env
echo "\nDone. Open a new shell for PATH changes to take effect if needed."

