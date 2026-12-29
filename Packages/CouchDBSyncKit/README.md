# CouchDBSyncKit

Small Swift library with the reusable CouchDB pieces extracted from Willdo.

## Includes

- `CouchDBConfig` — base URL/database/user/password + URL building + host validation (`https` by default, plain `http` allowed only for localhost/local network).
- `CouchDBClient` — CouchDB HTTP client for `ensureDatabase()`, `changes(since:)`, `get(id:)`, and `bulkDocs(_:)`.
- `CouchDBError` — simple localized error.
- `couchdbJSONInt64` / `couchdbJSONSeq` — small JSON helpers.

## Notes

- Transport only: no local database/schema, no conflict UI, no app-specific persistence.
- App code decides how to store documents, track pending changes, and resolve conflicts.
- Willdo keeps its app-specific config loading (UserDefaults/Keychain) in `Willdo/Sync.swift`.
