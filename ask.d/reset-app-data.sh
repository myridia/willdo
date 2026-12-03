#!/bin/sh
# id: 13
# group: DATA
# desc: Data - uninstall app and delete database
. "$(dirname "$0")/lib.sh"

require_sim
printf 'This uninstalls %s from simulator %s and deletes its database.\n' "$BUNDLE_ID" "$SIM_UDID"
printf 'Type y to continue: '
read answer || exit 0
case "$answer" in
  y|Y) ;;
  *)
    printf 'canceled\n'
    exit 0
    ;;
esac
xcrun simctl uninstall "$SIM_UDID" "$BUNDLE_ID" || fail 'uninstall failed'
printf 'ok    app and data removed\n'
