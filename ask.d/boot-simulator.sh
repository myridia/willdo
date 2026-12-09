#!/bin/sh
# id: 9
# group: RUN
# desc: Boot - simulator only
. "$(dirname "$0")/lib.sh"

boot_simulator
printf 'ok    booted %s\n' "$SIM_UDID"
