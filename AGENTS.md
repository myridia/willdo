# AGENTS.md — willdo

## What this is
SwiftUI note-taking app for iPhone/iPad. Notes have a title and content and are
stored locally in SQLite. A settings screen holds CouchDB connection details,
but **no sync code exists yet** — treat sync as unbuilt.

## Stack
- Swift 5.0, SwiftUI, iOS 15.1+ (project-level default 17.4)
- Xcode 15.2+ (project created with 15.3), single app target `Willdo`
- SQLite3 accessed directly (`import SQLite3`), no ORM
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

## Structure
- `Willdo/WilldoApp.swift` — `@main`, window shows `NoteView`
- `Willdo/NoteView.swift` — note list grouped Today/This Week/Earlier, search,
  toolbar `+` and pending badge, swipe delete with Undo, and `NoteDetailView`
  (add/edit + Save)
- `Willdo/NoteViewModel.swift` — `ObservableObject`; opens `willdo8.sqlite`,
  creates the `documents` table, add/update/delete/restore notes and publishes a
  pending count
- `Willdo/SettingView.swift` — CouchDB form bound to `@AppStorage` keys `host`,
  `user`, `password`, `sync_data`; password uses `SecureField`, nothing consumes
  the values yet
- `Willdo/Note.swift` — `Identifiable` UI model (`id: String`, `title`,
  `content`); `id` is the document `_id`
- `Willdo/Document.swift` — `Document` sync row and `NoteDocument` JSON body
  (`type`, `schema`, `title`, `content`)
- `Willdo/NotesViewModel.swift` — empty placeholder, **not in the Xcode
  target**; edits to it do nothing until added to `project.pbxproj`
- `Willdo/Assets.xcassets` — AccentColor, AppIcon (icon has no image assigned)
- `ask.sh` — menu; `ask.d/<task>.sh` — one file per task, `ask.d/lib.sh` shared
- `pages/public/` — static app page (`index.html`, `style.css`, `img/willdo.svg`)
- `.github/workflows/pages.yml` — deploys `pages/public` to GitHub Pages

## Data model
- Table `documents`: `_id` (lowercase UUID, primary key), `_rev`, `type`, `doc`
  (JSON body), `seq`, `pending`, `deleted`, `updated_at`.
- A note is one document: `{"type":"note","schema":1,"title":"…","content":"…"}`.
  `Note` is only the UI decoding of that body; `id` is the `_id`.
- Deletes are tombstones: `deleted=1, pending=1`; never remove the row. Undo
  clears the tombstone and restores the original `updated_at`. Unpushed changes
  have `pending=1`; `seq` is for `_changes`.
- Edits call `update_note`, which rewrites `doc`, sets `pending=1` and bumps
  `updated_at`; new notes get a lowercase UUID.
- Before release (prototype/dev), schema changes are squashed into the baseline;
  no migration layer is kept. Once the app is in test or production, schema
  changes must ship as incremental migrations that preserve user data. The old
  `willdo` table is dropped on launch while still pre-release.
- The file is built with `appendingPathExtension` on the Documents URL, so it
  lands as `Documents.willdo8.sqlite` next to Documents; task 10 finds it.
- Title fallback: first line of content, 25 chars plus `...` if longer.

## Conventions and pitfalls
- No comments in code unless asked.
- Keep the document shape: `_id` is never the title, and `doc` never contains
  `_id`/`_rev`.
- Never hard-delete a synced document; mark it deleted so the tombstone can be
  pushed.
- Add new document types as `type` values, not new SQLite tables.
- Bind SQL parameters for new queries.
- CouchDB credentials belong in the Keychain once sync is implemented, not in
  `@AppStorage`.
- The `aheze/Setting` package reference is unused; do not build new code on it
  without linking it to the target first.
- README logo (`willdo.svg`) is in place; keep it the first line of the README.
- Keep the app page honest: CouchDB sync stays "not implemented" until network
  code actually reads the stored settings.
