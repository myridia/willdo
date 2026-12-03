#!/bin/sh
# id: 11
# group: DATA
# desc: Data - dump willdo8.sqlite notes
. "$(dirname "$0")/lib.sh"

have sqlite3 || fail 'sqlite3 not found'
db=$(note_database)
printf 'database   %s\n' "$db"
sqlite3 "$db" '.tables' || fail 'cannot read tables'
printf '\n'
sqlite3 -header -column "$db" 'SELECT id, _id, _rev, doc FROM willdo;' || fail 'cannot read notes'
