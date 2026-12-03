#!/bin/sh
# id: 10
# group: DATA
# desc: Data - show app container and database path
. "$(dirname "$0")/lib.sh"

container=$(app_container)
printf 'container  %s\n' "$container"
db=$(find "$container" -maxdepth 2 -type f -name '*willdo8.sqlite' -print -quit)
if [ -n "$db" ]; then
  printf 'database   %s\n' "$db"
else
  printf 'database   not created yet - add a note in the app\n'
fi
