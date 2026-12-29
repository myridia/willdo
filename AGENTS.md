# AGENTS.md — willdo

## What this is
SwiftUI note-taking app for iPhone/iPad. Notes have a title and content, are
stored locally in SQLite, and sync to CouchDB. Documents are general JSON bodies
with a `type`, so more document types can be added later; notes are the first.

## Stack
- Swift 5.0, SwiftUI, iOS 15.1+ (project-level default 17.4)
- Xcode 15.2+ (project created with 15.3), single app target `Willdo`
- SQLite3 accessed directly (`import SQLite3`), no ORM
- `Security` framework for Keychain password storage
- HTTP and JSON via `URLSession` + `JSONSerialization`, no CouchDB library
- No third-party package is actually linked

## Build and run
The user runs `./ask.sh` (task menu) or opens `Willdo.xcodeproj` in Xcode
(scheme `Willdo`). Automatic signing, team `UTDH89K28Q`, bundle id
`myridia.com.Willdo`. No test target.

`ask.d/` holds one script per task, selected by its `# id:` metadata; `lib.sh`
holds shared helpers and the simulator selection (`WILLDO_SIM` overrides it).
Selection reads `xcodebuild -showdestinations` (it writes to stderr), keeps only
IDs Xcode lists, and prefers a booted one; devices that `simctl` shows but Xcode
does not support (iOS 15.0 iPhone 6s here) are never selected.

Build environment: Xcode 15.2 (15C500b), macOS 13.7.8. Buildable destinations:
`X` (iOS 16.4), `iphone14`, `iphone15` (iOS 17.2).

Agent rule: edit files only. Do not run `xcodebuild`, `swift`, `git`, or any
`ask.sh` task.

## CI
- `control.yml` runs on `main` pushes and tags, resolves a tag (`inputs.tag`,
  the pushed tag, or `v0.1.0`), and calls `pages.yml` and `iphone.yml` with
  `secrets: inherit`. Jobs are guarded by `github.repository_owner == 'veto8'`.
- `pages.yml` deploys `./pages/public`; repository Pages source must be
  **GitHub Actions**.
- `iphone.yml` runs on `macos-14`, resolves Swift packages, builds the simulator
  app with `CODE_SIGNING_ALLOWED=NO`, archives for `generic/platform=iOS`
  unsigned, packages `Willdo-unsigned.ipa`, the simulator `.app` and the dSYM,
  uploads the `willdo-ios` artifact, and attaches the IPA/simulator zip to the
  release tag when present.
- No Apple signing secrets are configured. The IPA is unsigned and not
  installable on a device; do not claim signed or App Store builds. If signing
  is added later, keep the unsigned artifact path as a fallback.
- The tag release is overwritten on each run (`overwrite: true`), mirroring the
  `mctext` workflows.

## Structure
- `Willdo/WilldoApp.swift` — `@main`, window shows `NoteView`
- `Willdo/NoteView.swift` — note list grouped Today/This Week/Earlier, search,
  toolbar `+`, sync spinner, pending badge, swipe delete with Undo,
  `NoteDetailView` (add/edit + Save), auto-sync on launch/foreground
- `Willdo/NoteViewModel.swift` — `ObservableObject`; opens `willdo8.sqlite`,
  creates `documents` and `sync_state`, add/update/delete/restore notes,
  publishes pending count, sync status and last-sync time, and implements push,
  pull and conflict handling
- `Willdo/SettingView.swift` — CouchDB form bound to `@AppStorage` keys `host`,
  `database`, `user`, `sync_data`; fields in the order host, user, database,
  password; it follows the username as `userdb-<hex of its UTF-8 bytes>` until
  the database is edited by hand (`database_auto` remembers the generated
  value); password in Keychain; **Sync Now**, status,
  **Remove Server Settings**, and privacy/support links
- `Willdo/Sync.swift` — `Keychain`, `CouchDBConfig`, `CouchDBClient`
  (`ensureDatabase`, `changes`, `bulkDocs`, `get`), `CouchDBError`, `jsonInt64`;
  remote hosts default to `https://` and plain `http://` is only allowed for
  localhost/private-network addresses
- `Willdo/Note.swift` — `Identifiable` UI model (`id: String`, `title`,
  `content`); `id` is the document `_id`
- `Willdo/Document.swift` — `Document` sync row and `NoteDocument` JSON body
  (`type`, `schema`, `title`, `content`, `updated_at`)
- `Willdo/NotesViewModel.swift` — empty placeholder, **not in the Xcode
  target**; edits to it do nothing until added to `project.pbxproj`
- `Willdo/PrivacyInfo.xcprivacy` — privacy manifest (`UserDefaults` CA92.1, no tracking)
- `Willdo/Assets.xcassets` — AccentColor and AppIcon (1024×1024, no alpha)
- `ask.sh` — menu; `ask.d/<task>.sh` — one file per task, `ask.d/lib.sh` shared
- `pages/public/` — static app page (`index.html`, `style.css`, `img/willdo.svg`)
- `.github/workflows/control.yml` — resolves the release tag, calls Pages and iPhone
- `.github/workflows/pages.yml` — deploys `pages/public` to GitHub Pages
- `.github/workflows/iphone.yml` — macOS simulator build, unsigned device archive
  and IPA, artifact upload and optional release
- `Willdo.xcodeproj/xcshareddata/xcschemes/Willdo.xcscheme` — shared `Willdo`
  scheme; CI needs it, so keep it in sync with the target

## Data model
- Table `documents`: `_id` (lowercase UUID, primary key), `_rev`, `type`, `doc`
  (JSON body), `seq`, `pending`, `deleted`, `updated_at`.
- Table `sync_state`: `key` (primary key), `value`. Keys are `last_seq` (opaque
  CouchDB sequence, stored as text) and `last_sync_at` (Unix seconds as text).
- A note is one document:
  `{"type":"note","schema":1,"title":"…","content":"…","updated_at":1733318400}`.
  `Note` is only the UI decoding of that body; `id` is the `_id`. `_id`/`_rev`
  never appear inside `doc`.
- Deletes are tombstones: `deleted=1, pending=1`; never remove the row. Undo
  clears the tombstone and restores the original `updated_at`. Unpushed changes
  have `pending=1`; `seq` is reserved for a per-row `_changes` sequence and is
  currently unused (the global cursor is `sync_state.last_seq`).
- Edits call `update_note`, which rewrites `doc`, sets `pending=1` and bumps
  `updated_at`; new notes get a lowercase UUID. `insert_note`/`update_note` write
  `updated_at` into both the column and the JSON body.
- Before release (prototype/dev), schema changes are squashed into the baseline;
  no migration layer is kept. Once the app is in test or production, schema
  changes must ship as incremental migrations that preserve user data. The old
  `willdo` table is dropped on launch while still pre-release.
- The DB lives inside Documents as `Documents/willdo8.sqlite`. On launch the app
  migrates a legacy `Documents.willdo8.sqlite` file that was stored next to
  Documents. Task 10 finds it.
- Title fallback: first line of content, 25 chars plus `...` if longer.

## CouchDB document schema
- Database name from `@AppStorage("database")`, default `willdo`, created with
  `PUT /{db}` on first sync (HTTP 412 means it already exists).
- Stored note document:
  ```json
  {
    "_id": "lowercase-uuid",
    "_rev": "3-…",
    "type": "note",
    "schema": 1,
    "title": "Groceries",
    "content": "Milk\neggs",
    "updated_at": 1733318400
  }
  ```
  `type` selects the document kind (`note` today); `schema` is the body version
  (`1`); `updated_at` is Unix seconds and drives conflict resolution. New
  document types add `type` values, not SQLite tables.
- Tombstone on the wire: `{"_id":"…","_rev":"…","_deleted":true}`.
- Push: `POST /{db}/_bulk_docs` with `{"docs":[...]}`; include `_rev` when known,
  add `_deleted: true` for tombstones, and backfill `type`/`updated_at` into old
  bodies that lack them. Write returned `rev` back and clear `pending` only if
  `updated_at` did not change during the sync.
- Pull: `GET /{db}/_changes?include_docs=true&since={last_seq}`. Skip ids with
  local `pending=1` so the push resolves them; ignore `_design/` and `_local/`.
  Apply remote docs only when the local row is not pending, except on a conflict
  where the remote body is strictly newer. Save `last_seq` after the loop.
- Conflict: fetch the remote doc and compare `updated_at`. Remote strictly newer
  replaces the local row (`force`); local newer or equal retries the local body
  over the remote `_rev`. A missing remote doc (404) clears `pending` when the
  local row is a tombstone, otherwise retries without `_rev`.
- `last_seq` may be a number or a string, so persist it as text.
- Password: Keychain service `myridia.com.Willdo`, account `couchdb.password`;
  `Keychain.migrateLegacyPassword()` moves an old `@AppStorage("password")` once.

## Conventions and pitfalls
- No comments in code unless asked.
- Keep the document shape: `_id` is never the title, and `doc` never contains
  `_id`/`_rev`.
- Never hard-delete a synced document; mark it deleted so the tombstone can be
  pushed.
- Add new document types as `type` values, not new SQLite tables.
- Bind SQL parameters for new queries.
- CouchDB password belongs in the Keychain (`Keychain.passwordKey`), never in
  `@AppStorage`. Host, database, user and the sync toggle stay in UserDefaults.
- Sync mutates the database and `@Published` state on the main actor (`sync`,
  `push`, `pull` are `@MainActor`). Keep it that way.
- Do not clear `pending` blindly after a push; use `setRev(id:rev:expectedUpdatedAt:)`
  so an edit made during the sync stays pending.
- Never overwrite a locally pending document during a pull unless conflict
  resolution explicitly chooses the remote body because it is newer.
- When server settings are removed, reset `sync_state.last_seq`/`last_sync_at`/
  `last_server`. Before syncing, if the configured URL+database differs from
  `last_server`, reset the cursor so a different server does not inherit an old
  cursor.
- The `aheze/Setting` package reference is unused; do not build new code on it
  without linking it to the target first.
- README logo (`willdo.svg`) is in place; keep it the first line of the README.
- Keep the app page honest: sync exists, but it runs on launch, foreground or
  **Sync Now** only and uses whole-document last-write-wins conflicts.
- Keep the shared scheme name `Willdo` and its `BlueprintIdentifier`
  (`DEEC03FE2B67AB81006D219B`) aligned with the target; both CI workflows pass
  `-scheme Willdo`.
- CI builds must stay signing-free by default. Add signing only behind secrets,
  and never commit certificates or provisioning profiles.
- Keep `publish_requirements.md` as the publishing checklist/status source of
  truth; update it when submission blockers change.
