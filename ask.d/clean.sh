#!/bin/sh
# id: 14
# group: MAINTENANCE
# desc: Clean - build/ and Willdo DerivedData
. "$(dirname "$0")/lib.sh"

enter
rm -rf "$BUILD_DIR"
rm -rf "$HOME/Library/Developer/Xcode/DerivedData/Willdo-"*
printf 'ok    removed build/ and Willdo DerivedData\n'
