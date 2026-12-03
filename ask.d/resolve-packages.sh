#!/bin/sh
# id: 4
# group: SETUP
# desc: Resolve - Swift package dependencies
. "$(dirname "$0")/lib.sh"

enter
have xcodebuild || fail 'xcodebuild not found - install Xcode'
xcodebuild -resolvePackageDependencies -project "$PROJECT" -scheme "$SCHEME" \
  || fail 'package resolution failed'
printf 'ok    packages resolved\n'
