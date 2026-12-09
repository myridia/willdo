<img src="willdo.svg" alt="willdo" width="120">

# willdo

A small note-taking app for iPhone and iPad, written in SwiftUI. Notes have a
title and content, are stored locally in SQLite, and sync to a CouchDB database
over HTTP. Documents are general JSON bodies with a `type`, so more document
types can be added later; notes are the first type.

**Status: working prototype.** Local create / edit / search / delete and CouchDB
sync are implemented. The "free account with App Store purchase" promised in
earlier versions of this README is still **not implemented**.

## Features

- Create a note with title and content. The title is optional; when empty it is
  taken from the first non-empty line of the content, cut to 25 characters.
- Browse notes grouped into Today / This Week / Earlier, each row showing the
  title, a body snippet and a relative date.
- Tap a note to edit its title and body; Save updates the existing document.
- Search filters notes by title and content.
- A toolbar badge shows how many notes are waiting to sync (every local change is
  `pending` until sync clears it).
- Swipe to delete a note, with an Undo banner; the document is marked deleted
  for sync, not removed.
- Settings form for hostname, database, username, password and a sync toggle.
  The password lives in the Keychain; the rest uses `@AppStorage` (UserDefaults).
- **CouchDB sync**: pushes pending documents with `_bulk_docs`, pulls changes
  with `_changes?since=…&include_docs=true`, stores the last sequence in
  `sync_state`, and syncs on launch, on returning to the foreground, or from
  **Settings → Sync Now**.
- Conflict rule: a locally pending document is not overwritten by a pull. On a
  push conflict, the body with the newer `updated_at` wins; on a tie the local
  edit wins. Deletions are pushed as tombstones.

## Requirements

- macOS with Xcode 15.2 or newer
- iOS 15.1+ deployment target (project default is 17.4)
- No third-party packages are required to build

## Build and run

```sh
./ask.sh
```

The task menu drives Xcode from the terminal:

| Task | What it does |
|------|--------------|
| 1 | Check Xcode, simulators and sqlite3 |
| 2 | Open `Willdo.xcodeproj` in Xcode |
| 3 | List available simulators |
| 4 | Resolve Swift packages |
| 5 | Build for the simulator |
| 6 | Build for a device (signing required) |
| 7 | Create a Release `.xcarchive` |
| 8 | Build, boot, install and launch on the simulator |
| 9 | Boot the simulator only |
| 10–12 | Show the app container, dump documents, copy the database |
| 13 | Uninstall the app and delete its database |
| 14 | Remove `build/` and `Willdo` DerivedData |

Simulator selection: the first booted simulator that `xcodebuild` lists, otherwise
the first listed one. Set `WILLDO_SIM=<udid>` to pin a specific simulator.

Build environment: verified on this machine with Xcode 15.2 (15C500b) on macOS
13.7.8. `simctl` also lists iPhone 6s devices on iOS 15.0, but Xcode 15.2 does
not offer them as destinations, so the menu skips anything `xcodebuild` does not
list. The buildable destinations here are `X` (iOS 16.4), `iphone14` and
`iphone15` (iOS 17.2).

You can also open the project directly: pick the `Willdo` scheme and run on a
simulator or device. Signing is automatic with team `UTDH89K28Q`; change
`DEVELOPMENT_TEAM` to your own team for device builds.

There are no tests.

## Continuous integration

`.github/workflows/control.yml` runs on pushes to `main` and on tags. It resolves
one release tag (a pushed tag, the optional `tag` input, or `v0.1.0`) and calls:

- `pages.yml` — deploys `pages/public` to GitHub Pages. In the repository
  settings, set **Pages → Build and deployment → Source** to **GitHub Actions**.
- `iphone.yml` — on `macos-14`, resolves Swift packages, builds the simulator
  app with code signing disabled, creates an unsigned device `.xcarchive`, and
  packages `Willdo-unsigned.ipa` plus the simulator `.app` and `.dSYM` zip.
  These are uploaded as the `willdo-ios` workflow artifact; the IPA and simulator
  zip are attached to the resolved release when one is set.

The IPA is **unsigned**, so it cannot be installed on a device as-is. Signing it
needs Apple Developer secrets (certificate, provisioning profile and team id)
that are not in this repository. The unsigned archive is still useful for
inspection and can be re-signed later. The two workflows can also be run alone
from **Actions → Run workflow**.

The build jobs are skipped on forks by `github.repository_owner == 'veto8'`;
change or remove that guard if the repository is renamed.

## Layout

| Path | Purpose |
|------|---------|
| `Willdo/WilldoApp.swift` | `@main` entry point, shows `NoteView` |
| `Willdo/NoteView.swift` | Note list, search, toolbar, undo banner, detail editor, auto-sync trigger |
| `Willdo/NoteViewModel.swift` | SQLite document store, add/update/delete/restore, pending count, sync push/pull and conflict handling |
| `Willdo/SettingView.swift` | CouchDB form (`@AppStorage`, `SecureField`), Keychain password, Sync Now, Remove Server Settings, privacy/support links |
| `Willdo/Sync.swift` | Keychain helper, `CouchDBConfig`, `CouchDBClient` (`ensureDatabase`, `changes`, `bulkDocs`, `get`) |
| `Willdo/Note.swift` | `Note` UI model: `String` id, `title`, `content` |
| `Willdo/Document.swift` | `Document` sync row and `NoteDocument` JSON body |
| `Willdo/NotesViewModel.swift` | Empty placeholder, not part of the Xcode target |
| `Willdo/Assets.xcassets` | Accent color and app icon catalog |
| `Willdo.xcodeproj` | Xcode project (one app target, iOS + iPadOS) |
| `ask.sh` | Task menu |
| `ask.d/` | One script per task; `lib.sh` holds shared helpers |
| `pages/public/` | App page (`index.html`, `style.css`, `img/willdo.svg`) |
| `.github/workflows/control.yml` | Orchestrates Pages and iPhone builds |
| `.github/workflows/pages.yml` | Deploys `pages/public` to GitHub Pages |
| `.github/workflows/iphone.yml` | Builds the simulator app and unsigned device archive/IPA |
| `Willdo.xcodeproj/xcshareddata/xcschemes/Willdo.xcscheme` | Shared scheme used by Xcode and CI |

## Data storage

- SQLite file is stored inside the app's Documents directory as
  `Documents/willdo8.sqlite`. On upgrade, an older `Documents.willdo8.sqlite`
  file stored next to the Documents directory is migrated once. Task 10 prints
  the exact path in the simulator container.
- Table `documents(_id TEXT PRIMARY KEY, _rev TEXT, type TEXT, doc TEXT, seq INTEGER, pending INTEGER, deleted INTEGER, updated_at INTEGER)`.
- `_id` is a lowercase UUID document id; `doc` holds the JSON body, for example
  `{"type":"note","schema":1,"title":"…","content":"…","updated_at":1733318400}`.
  `_rev` stores the CouchDB revision after a push, `pending` marks unpushed
  changes, and `seq` is reserved for a per-row `_changes` sequence (the global
  cursor is kept in `sync_state` instead).
- Table `sync_state(key TEXT PRIMARY KEY, value TEXT)` stores `last_seq` (the
  opaque CouchDB `_changes` sequence, as text) and `last_sync_at` (Unix seconds).
- Deletes are tombstones (`deleted = 1, pending = 1`), so a sync can propagate
  them. While pre-release, schema changes are squashed into the baseline instead
  of kept as migrations and the old `willdo` table is dropped; once the app is in
  test or production, schema changes ship as incremental migrations that preserve
  user data.

## CouchDB document schema

The database name is configurable (default `willdo`) and is created on the first
sync if it does not exist. Each note is one CouchDB document; a stored document
looks like this:

```json
{
  "_id": "8f14e45f-ceea-467f-a8e7-118c1e0e0f0f",
  "_rev": "3-7a1d9c2b4e6f8a0c1d3e5f7a9b1c3d5e",
  "type": "note",
  "schema": 1,
  "title": "Groceries",
  "content": "Milk\neggs\nbread",
  "updated_at": 1733318400
}
```

| Field | Type | Meaning |
|-------|------|---------|
| `_id` | string | Document id. App-created notes use a lowercase UUID. Never part of the local `doc` body. |
| `_rev` | string | CouchDB revision, assigned by the server. Never part of the local `doc` body. |
| `type` | string | Document kind. Currently only `note`. Future document types add new values, not new tables. |
| `schema` | integer | Body schema version. Currently `1`. |
| `title` | string | Display title. The app fills it from the first non-empty content line when the user leaves it blank. |
| `content` | string | Note body, plain text with `\n` line breaks. |
| `updated_at` | integer | Unix seconds, set locally when the document changes. The conflict rule compares this. |

A deletion is a tombstone, not a real delete:

```json
{
  "_id": "8f14e45f-ceea-467f-a8e7-118c1e0e0f0f",
  "_rev": "4-0b2e4d6f8a0c2e4f6a8b0c2d4e6f8a0b",
  "_deleted": true
}
```

Sync details:

- Push: `POST /{db}/_bulk_docs` with `{"docs":[...]}`. Each doc carries `_id`,
  `_rev` when known, the body fields, and `_deleted: true` for tombstones.
  Returned revisions are written back to `documents._rev`, and `pending` is
  cleared only if the local row did not change during the sync.
- Pull: `GET /{db}/_changes?include_docs=true&since={last_seq}`. Locally pending
  documents are skipped so they can be resolved by the push. Design documents
  (`_design/…`) and local documents (`_local/…`) are ignored.
- Conflict (`409`): fetch the remote document, compare `updated_at`; a strictly
  newer remote body replaces the local row, otherwise the local body is retried
  over the remote `_rev`. Ties keep the local edit.
- A remote document without `updated_at` falls back to the local timestamp (or
  now), so it does not appear dated 1970.
- `last_seq` is opaque: it may be a number or a string, so it is stored as text.

### First-time setup

1. Create the CouchDB user/database with whatever admin tooling you prefer. The
   app can create the database itself if the user is allowed to.
2. In the app: **Settings**, set the host (use `https://…` for a remote server;
   plain `http://` is only accepted for localhost/local-network addresses), the
   database name, username and password, then turn on **Sync Data**.
3. Tap **Sync Now**. The toolbar shows an activity indicator while syncing and a
   badge with the number of documents still pending.
4. The password is stored in the Keychain (service `myridia.com.Willdo`, account
   `couchdb.password`); a legacy `@AppStorage("password")` value is migrated once
   and removed.

## Known gaps

- Sync is manual/foreground only: launch, returning to the foreground, or **Sync
  Now**. There is no background scheduler or continuous `_changes` feed.
- Conflicts use whole-document last-write-wins on second-resolution `updated_at`;
  there is no field-level merge or revision history.
- Remote servers must use HTTPS. Plain `http://` is only accepted for
  localhost/local-network addresses; no broad ATS exception is configured.
- `NotesViewModel.swift` is empty and not in the Xcode target, so editing it has
  no effect until it is added to `project.pbxproj`.
- The `aheze/Setting` Swift package is declared in the project but not linked to
  the target, so it is unused.
- No unit or UI tests. CI produces an unsigned IPA only; signed
  App Store/TestFlight builds are not configured.
- App Store publishing checklist and status: `publish_requirements.md`.

## App page

`pages/public/index.html` is the project page: features, the CouchDB document
schema, what works today, what is still missing, and the build steps.
`.github/workflows/pages.yml` deploys that directory to GitHub Pages; it is
called by `control.yml` and can also be dispatched on its own.

## License

GPL-3.0 — see `LICENSE`.
