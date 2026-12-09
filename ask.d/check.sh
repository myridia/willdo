#!/bin/sh
# id: 1
# group: SETUP
# desc: Check - Xcode, simulators, sqlite3
. "$(dirname "$0")/lib.sh"

enter
missing=0

if have xcodebuild; then
  version=$(xcodebuild -version 2>/dev/null | awk '/^Xcode/ {print $2}')
  printf 'ok    xcodebuild %s\n' "$version"
else
  printf 'miss  xcodebuild\n'
  missing=1
fi

if have xcrun && xcrun simctl help >/dev/null 2>&1; then
  printf 'ok    simctl\n'
else
  printf 'miss  simctl\n'
  missing=1
fi

if have open; then
  printf 'ok    open\n'
else
  printf 'miss  open\n'
  missing=1
fi

printf 'info  developer dir %s\n' "$(xcode-select -p 2>/dev/null)"

sims=$(xcrun simctl list devices available 2>/dev/null | grep -c 'iPhone')
if [ "$sims" -gt 0 ]; then
  printf 'ok    iphone simulators (%s)\n' "$sims"
else
  printf 'miss  iphone simulator - Xcode > Settings > Platforms\n'
  missing=1
fi

if have sqlite3; then
  printf 'ok    sqlite3\n'
else
  printf 'warn  sqlite3 - data tasks will not work\n'
fi

team=$(sed -n 's/.*DEVELOPMENT_TEAM = \(.*\);.*/\1/p' "$PROJECT/project.pbxproj" | head -n1)
printf 'info  signing team %s\n' "$team"

if [ "$missing" -eq 0 ]; then
  printf 'ok    requirements\n'
else
  printf 'FAIL  requirements missing\n'
  exit 1
fi
