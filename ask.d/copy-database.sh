#!/bin/sh
# id: 12
# group: DATA
# desc: Data - copy database into build/
. "$(dirname "$0")/lib.sh"

db=$(note_database)
mkdir -p "$BUILD_DIR"
dest="$BUILD_DIR/willdo8.sqlite"
cp "$db" "$dest" || fail 'copy failed'
printf 'ok    %s\n' "$dest"
