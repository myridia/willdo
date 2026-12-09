#!/bin/sh
# id: 10
# group: DATA
# desc: Data - show app container and database path
. "$(dirname "$0")/lib.sh"

container=$(app_container)
printf 'container  %s\n' "$container"
db="$container/Documents/willdo8.sqlite"
if [ ! -f "$db" ]; then
  db=$(find "$container" -maxdepth 2 -type f -name '*willdo8.sqlite' -print -quit)
fi
if [ -n "$db" ]; then
  printf 'database   %s\n' "$db"
else
  printf 'database   not created yet - add a note in the app\n'
fi
