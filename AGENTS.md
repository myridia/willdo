# AGENTS.md — willdo

## What this is
SwiftUI note-taking app for iPhone/iPad. Notes have a title and content and are
stored locally in SQLite. A settings screen holds CouchDB connection details,
but **no sync code exists yet** — treat sync as unbuilt.

## Stack
- Swift 5.0, SwiftUI, iOS 15.1+ (project-level default 17.4)
- Xcode 15.3+ project, single app target `Willdo`
- SQLite3 accessed directly (`import SQLite3`), no ORM
- No third-party package is actually linked

## Build and run
The user runs `./ask.sh` (task menu) or opens `Willdo.xcodeproj` in Xcode
(scheme `Willdo`). Automatic signing, team `UTDH89K28Q`, bundle id
`myridia.com.Willdo`. No test target.

`ask.d/` holds one script per task, selected by its `# id:` metadata; `lib.sh`
holds shared helpers and the simulator selection (`WILLDO_SIM` overrides it).

Agent rule: edit files only. Do not run `xcodebuild`, `swift`, `git`, or any
`ask.sh` task.

## Structure
- `Willdo/WilldoApp.swift` — `@main`, window shows `NoteView`
- `Willdo/NoteView.swift` — list, `TextEditor`, title `TextField`, add button,
  swipe-to-delete, gear link to settings
- `Willdo/NoteViewModel.swift` — `ObservableObject`; creates `willdo8.sqlite`
  in Documents, table `willdo(id, _id, _rev, doc)`, CRUD and JSON helpers
- `Willdo/SettingView.swift` — CouchDB form bound to `@AppStorage` keys `host`,
  `user`, `password`, `sync_data`; nothing consumes them
- `Willdo/Note.swift` — `Identifiable, Codable` model (`id: UUID`, `title`,
  `content`)
- `Willdo/NotesViewModel.swift` — empty placeholder, **not in the Xcode
  target**; edits to it do nothing until added to `project.pbxproj`
- `Willdo/Assets.xcassets` — AccentColor, AppIcon (icon has no image assigned)
- `ask.sh` — menu; `ask.d/<task>.sh` — one file per task, `ask.d/lib.sh` shared

## Data model
- Table `willdo`: `id` autoincrement, `_id` = note title, `_rev` = reserved for
  CouchDB revisions (always empty), `doc` = note content.
- The file is built with `appendingPathExtension` on the Documents URL, so it
  lands as `Documents.willdo8.sqlite` next to Documents; task 10 finds it.
- The `Note` struct plus `s2j`/`j2s` are CouchDB scaffolding; encoded JSON is
  printed and thrown away.
- Title fallback: first line of content, 25 chars plus `...` if longer.

## Conventions and pitfalls
- No comments in code unless asked.
- Keep SQLite schema changes backward-compatible; there is no migration layer.
- Bind SQL parameters for new queries; `delete(_id:)` currently interpolates.
- CouchDB credentials belong in the Keychain once sync is implemented, not in
  `@AppStorage`.
- `read()` uses column index 2 for all NULL checks instead of 0/1/2.
- The `aheze/Setting` package reference is unused; do not build new code on it
  without linking it to the target first.
- README logo (`willdo.svg`) is in place; keep it the first line of the README.
