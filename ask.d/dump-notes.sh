#!/bin/sh
# id: 11
# group: DATA
# desc: Data - dump willdo8.sqlite documents and sync state
. "$(dirname "$0")/lib.sh"

have sqlite3 || fail 'sqlite3 not found'
db=$(note_database)
printf 'database   %s\n' "$db"
sqlite3 "$db" '.tables' || fail 'cannot read tables'
printf '\n'
sqlite3 -header -column "$db" 'SELECT _id, _rev, type, pending, deleted, updated_at, doc FROM documents ORDER BY updated_at DESC;' || fail 'cannot read documents'
printf '\n'
sqlite3 -header -column "$db" 'SELECT key, value FROM sync_state;' || fail 'cannot read sync state'
