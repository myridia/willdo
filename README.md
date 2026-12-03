<img src="willdo.svg" alt="willdo" width="120">

# willdo

A small note-taking app for iPhone and iPad, written in SwiftUI. Notes have a
title and content, are stored locally in SQLite, and a settings screen holds the
connection details for a CouchDB server.

**Status: early prototype.** Local add / read / delete works. CouchDB sync and
the "free account with App Store purchase" promised in earlier versions of this
README are **not implemented yet** — the settings form only persists values.

## Features

- Add a note with title and content. The title is optional; when empty it is
  taken from the first line of the content, cut to 25 characters.
- Tap a note in the list to load its content into the editor.
- Swipe to delete a note; the row is removed from SQLite.
- Settings form for hostname, username, password and a sync toggle, stored with
  `@AppStorage` (UserDefaults).

## Requirements

- macOS with Xcode 15.3 or newer
- iOS 15.1+ deployment target (project default is 17.4)
- No third-party packages are required to build

## Build and run

Open `Willdo.xcodeproj` in Xcode, pick the `Willdo` scheme and run on a
simulator or device. Signing is automatic with team `UTDH89K28Q`; change
`DEVELOPMENT_TEAM` to your own team for device builds. There is no `ask.sh` —
the project is driven from Xcode.

There are no tests.

## Layout

| Path | Purpose |
|------|---------|
| `Willdo/WilldoApp.swift` | `@main` entry point, shows `NoteView` |
| `Willdo/NoteView.swift` | Main screen: note list, editor, title field, add button |
| `Willdo/NoteViewModel.swift` | SQLite access, in-memory `notes`, JSON helpers |
| `Willdo/SettingView.swift` | CouchDB connection form (`@AppStorage`) |
| `Willdo/Note.swift` | `Note` model: `UUID`, `title`, `content`, `Codable` |
| `Willdo/NotesViewModel.swift` | Empty placeholder, not part of the Xcode target |
| `Willdo/Assets.xcassets` | Accent color and app icon catalog |
| `Willdo.xcodeproj` | Xcode project (one app target, iOS + iPadOS) |

## Data storage

- SQLite database `willdo8.sqlite` in the app's Documents directory.
- Table: `willdo(id INTEGER PRIMARY KEY AUTOINCREMENT, _id TEXT, _rev TEXT, doc TEXT)`.
- `_id` holds the note title, `doc` holds the content, `_rev` is reserved for
  CouchDB revisions and is always empty today.
- `NoteViewModel` also has `Note` ⇄ JSON helpers (`s2j`, `j2s`) for a future
  CouchDB document round-trip; the results are currently printed and discarded.

## Known gaps

- No CouchDB client: nothing reads `host`, `user`, `password` or `sync_data`.
- The CouchDB password is stored in plain UserDefaults, not the Keychain.
- `NotesViewModel.swift` is empty and not in the Xcode target, so editing it has
  no effect until it is added to `project.pbxproj`.
- The `aheze/Setting` Swift package is declared in the project but not linked to
  the target, so it is unused.
- `read()` checks `sqlite3_column_type(statement, 2)` for all three columns
  instead of 0 / 1 / 2.
- `delete(_id:)` builds SQL by string interpolation instead of a bound parameter.
- No tests, no CI, and the app icon set has no image assigned yet.

## License

GPL-3.0 — see `LICENSE`.
