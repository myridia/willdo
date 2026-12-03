#!/bin/sh
# id: 8
# group: RUN
# desc: Run - build, boot, install, launch
. "$(dirname "$0")/lib.sh"

build_simulator
boot_simulator
app=$(simulator_app)
[ -d "$app" ] || fail "app not found at $app"
xcrun simctl install "$SIM_UDID" "$app" || fail 'install failed'
xcrun simctl launch "$SIM_UDID" "$BUNDLE_ID" || fail 'launch failed'
printf 'ok    launched %s on %s\n' "$BUNDLE_ID" "$SIM_UDID"
