#!/bin/sh

ROOT=$(cd "$(dirname "$0")/.." && pwd)
PROJECT="$ROOT/Willdo.xcodeproj"
SCHEME=Willdo
BUNDLE_ID=myridia.com.Willdo
BUILD_DIR="$ROOT/build"

enter() {
  cd "$ROOT" || exit 1
}

fail() {
  printf 'FAIL  %s\n' "$1" >&2
  exit 1
}

have() {
  command -v "$1" >/dev/null 2>&1
}

pick_sim() {
  if [ -n "${WILLDO_SIM:-}" ]; then
    printf '%s' "$WILLDO_SIM"
    return 0
  fi

  if have xcodebuild; then
    destinations=$(xcodebuild -project "$PROJECT" -scheme "$SCHEME" -showdestinations 2>&1 \
      | sed -n 's/.*platform:iOS Simulator, id:\([^,]*\),.*/\1/p' \
      | grep -v '^dvtdevice-')
    booted=$(xcrun simctl list devices booted 2>/dev/null | awk -F'[()]' '/iPhone/ {gsub(/ /, "", $2); print $2; exit}')
    for udid in $booted $destinations; do
      if printf '%s\n' "$destinations" | grep -qx "$udid"; then
        printf '%s' "$udid"
        return 0
      fi
    done
  fi

  xcrun simctl list devices available 2>/dev/null | awk -F'[()]' '/iPhone/ {gsub(/ /, "", $2); print $2; exit}'
}

require_sim() {
  SIM_UDID=$(pick_sim)
  [ -n "$SIM_UDID" ] || fail 'no iPhone simulator available - install an iOS runtime in Xcode > Settings > Platforms'
}

build_simulator() {
  enter
  have xcodebuild || fail 'xcodebuild not found - install Xcode'
  require_sim
  printf 'build  %s\n' "$SIM_UDID"
  xcodebuild -project "$PROJECT" -scheme "$SCHEME" -configuration Debug \
    -destination "id=$SIM_UDID" -derivedDataPath "$BUILD_DIR" \
    CODE_SIGNING_ALLOWED=NO build || fail 'simulator build failed'
}

boot_simulator() {
  require_sim
  printf 'boot   %s\n' "$SIM_UDID"
  xcrun simctl boot "$SIM_UDID" >/dev/null 2>&1 || true
  open -a Simulator >/dev/null 2>&1 || printf 'warn  cannot open Simulator.app\n'
  xcrun simctl bootstatus "$SIM_UDID" -b >/dev/null || fail 'simulator failed to boot'
}

simulator_app() {
  printf '%s/Build/Products/Debug-iphonesimulator/%s.app' "$BUILD_DIR" "$SCHEME"
}

app_container() {
  require_sim
  container=$(xcrun simctl get_app_container "$SIM_UDID" "$BUNDLE_ID" data 2>/dev/null) \
    || fail "app not installed on simulator $SIM_UDID - run task 8 first"
  printf '%s' "$container"
}

note_database() {
  container=$(app_container)
  db="$container/Documents/willdo8.sqlite"
  if [ ! -f "$db" ]; then
    db=$(find "$container" -maxdepth 2 -type f -name '*willdo8.sqlite' -print -quit)
  fi
  [ -n "$db" ] || fail "willdo8.sqlite not found in $container - add a note in the app first"
  printf '%s' "$db"
}
