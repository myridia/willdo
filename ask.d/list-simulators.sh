#!/bin/sh
# id: 3
# group: SETUP
# desc: List - available simulators
. "$(dirname "$0")/lib.sh"

have xcrun || fail 'xcrun not found - install Xcode'
xcrun simctl list devices available || fail 'cannot list simulators'
printf '\nset WILLDO_SIM=<udid> to choose a simulator\n'
