#!/bin/sh
# id: 2
# group: SETUP
# desc: Open - Willdo.xcodeproj
. "$(dirname "$0")/lib.sh"

enter
open "$PROJECT" || fail 'cannot open Xcode project'
printf 'ok    opened %s\n' "$PROJECT"
