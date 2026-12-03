<img src="willdo.svg" alt="willdo" width="120">

# willdo

A small note-taking app for iPhone and iPad, written in SwiftUI. Notes have a
title and content, are stored locally in SQLite, and a settings screen holds the
connection details for a CouchDB server.

**Status: early prototype.** Local create / edit / delete works. CouchDB sync and
the "free account with App Store purchase" promised in earlier versions of this
README are **not implemented yet** — the settings form only persists values.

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
- Settings form for hostname, username, password (secure field) and a sync
  toggle, stored with `@AppStorage` (UserDefaults).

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

## Layout

| Path | Purpose |
|------|---------|
| `Willdo/WilldoApp.swift` | `@main` entry point, shows `NoteView` |
| `Willdo/NoteView.swift` | Note list, search, toolbar, undo banner, detail editor |
| `Willdo/NoteViewModel.swift` | SQLite document store, add/update/delete/restore, pending count, title fallback |
| `Willdo/SettingView.swift` | CouchDB connection form (`@AppStorage`, `SecureField`) |
| `Willdo/Note.swift` | `Note` UI model: `String` id, `title`, `content` |
| `Willdo/Document.swift` | `Document` sync row and `NoteDocument` JSON body |
| `Willdo/NotesViewModel.swift` | Empty placeholder, not part of the Xcode target |
| `Willdo/Assets.xcassets` | Accent color and app icon catalog |
| `Willdo.xcodeproj` | Xcode project (one app target, iOS + iPadOS) |
| `ask.sh` | Task menu |
| `ask.d/` | One script per task; `lib.sh` holds shared helpers |
| `pages/public/` | App page (`index.html`, `style.css`, `img/willdo.svg`) |
| `.github/workflows/pages.yml` | Deploys `pages/public` to GitHub Pages |

## Data storage

- SQLite file created from the Documents URL with
  `appendingPathExtension("willdo8.sqlite")`, which yields
  `Documents.willdo8.sqlite` next to the Documents directory (not inside it).
  Task 10 prints the exact path in the simulator container.
- Table `documents(_id TEXT PRIMARY KEY, _rev TEXT, type TEXT, doc TEXT, seq INTEGER, pending INTEGER, deleted INTEGER, updated_at INTEGER)`.
- `_id` is a lowercase UUID document id; `doc` holds the JSON body, for example
  `{"type":"note","schema":1,"title":"…","content":"…"}`. `_rev` stores the
  CouchDB revision after a push, `pending` marks unpushed changes, and `seq`
  holds the last `_changes` sequence.
- Deletes are tombstones (`deleted = 1, pending = 1`), so a sync can propagate
  them. While pre-release, schema changes are squashed into the baseline instead
  of kept as migrations and the old `willdo` table is dropped; once the app is in
  test or production, schema changes ship as incremental migrations that preserve
  user data.

## Known gaps

- No CouchDB client: nothing reads `host`, `user`, `password` or `sync_data`.
- The CouchDB password is stored in plain UserDefaults, not the Keychain.
- `NotesViewModel.swift` is empty and not in the Xcode target, so editing it has
  no effect until it is added to `project.pbxproj`.
- The `aheze/Setting` Swift package is declared in the project but not linked to
  the target, so it is unused.
- No tests, no CI, and the app icon set has no image assigned yet.

## App page

`pages/public/index.html` is the project page: features, what works today,
what is still missing, and the build steps. `.github/workflows/pages.yml`
deploys that directory to GitHub Pages.

## License

GPL-3.0 — see `LICENSE`.
