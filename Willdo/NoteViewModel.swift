//
//  NoteViewModel.swift
//  Willdo
//
//  Created by veto on 29/1/2567 BE.
//
import Foundation
import SwiftUI
import SQLite3

class NoteViewModel: ObservableObject {
    @Published var notes: [Note] = []
    @Published var pendingCount = 0
    var db: OpaquePointer?
    var path: String = "willdo8.sqlite"

    init() {
        self.db = createDB()
        self.createTable()
        self.read()
        self.refresh_pending()
    }

    func createDB() -> OpaquePointer? {
        let filePath = try! FileManager.default.url(for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: false).appendingPathExtension(path)
        var db: OpaquePointer? = nil
        if sqlite3_open(filePath.path, &db) != SQLITE_OK {
            print("There is error in creating DB")
            return nil
        }
        print("Database has been created with path \(path)")
        return db
    }

    func execute(_ query: String) {
        var statement: OpaquePointer? = nil
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            if sqlite3_step(statement) != SQLITE_DONE {
                print("statement failed")
            }
        } else {
            print("preparation failed")
        }
        sqlite3_finalize(statement)
    }

    func createTable() {
        execute("""
        CREATE TABLE IF NOT EXISTS documents(
          _id TEXT PRIMARY KEY,
          _rev TEXT,
          type TEXT NOT NULL,
          doc TEXT NOT NULL,
          seq INTEGER,
          pending INTEGER NOT NULL DEFAULT 0,
          deleted INTEGER NOT NULL DEFAULT 0,
          updated_at INTEGER NOT NULL
        );
        """)
        execute("CREATE INDEX IF NOT EXISTS documents_type ON documents(type, deleted);")
        execute("DROP TABLE IF EXISTS willdo;")
    }

    @discardableResult
    func insert_note(id: String, title: String, content: String, pending: Bool) -> Int64 {
        let note = NoteDocument(type: "note", schema: 1, title: title, content: content)
        guard let data = try? JSONEncoder().encode(note),
              let doc = String(data: data, encoding: .utf8) else {
            print("cannot encode note")
            return 0
        }
        let now = Int64(Date().timeIntervalSince1970)
        let query = "INSERT OR REPLACE INTO documents (_id, _rev, type, doc, seq, pending, deleted, updated_at) VALUES (?,?,?,?,?,?,?,?);"
        var statement: OpaquePointer? = nil
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            sqlite3_bind_text(statement, 1, (id as NSString).utf8String, -1, nil)
            sqlite3_bind_text(statement, 2, ("" as NSString).utf8String, -1, nil)
            sqlite3_bind_text(statement, 3, ("note" as NSString).utf8String, -1, nil)
            sqlite3_bind_text(statement, 4, (doc as NSString).utf8String, -1, nil)
            sqlite3_bind_null(statement, 5)
            sqlite3_bind_int(statement, 6, pending ? 1 : 0)
            sqlite3_bind_int(statement, 7, 0)
            sqlite3_bind_int64(statement, 8, now)
            if sqlite3_step(statement) != SQLITE_DONE {
                print("Data is not inserted in table")
            }
        } else {
            print("Query is not as per requirement")
        }
        sqlite3_finalize(statement)
        return now
    }

    func refresh_pending() {
        let query = "SELECT count(*) FROM documents WHERE pending=1;"
        var statement: OpaquePointer? = nil
        var count = 0
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            if sqlite3_step(statement) == SQLITE_ROW {
                count = Int(sqlite3_column_int(statement, 0))
            }
        }
        sqlite3_finalize(statement)
        pendingCount = count
    }

    func read() {
        notes.removeAll()
        let query = "SELECT _id, doc, updated_at FROM documents WHERE type='note' AND deleted=0 ORDER BY updated_at DESC;"
        var statement: OpaquePointer? = nil
        guard sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK else { return }
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let idText = sqlite3_column_text(statement, 0),
                  let docText = sqlite3_column_text(statement, 1) else { continue }
            let id = String(cString: idText)
            let doc = String(cString: docText)
            let updatedAt = sqlite3_column_int64(statement, 2)
            guard let data = doc.data(using: .utf8),
                  let note = try? JSONDecoder().decode(NoteDocument.self, from: data) else { continue }
            notes.append(Note(id: id, title: note.title, content: note.content, updatedAt: updatedAt))
        }
        sqlite3_finalize(statement)
    }

    func mark_deleted(_ id: String) {
        let query = "UPDATE documents SET deleted=1, pending=1, updated_at=? WHERE _id=?;"
        var statement: OpaquePointer? = nil
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            sqlite3_bind_int64(statement, 1, Int64(Date().timeIntervalSince1970))
            sqlite3_bind_text(statement, 2, (id as NSString).utf8String, -1, nil)
            if sqlite3_step(statement) != SQLITE_DONE {
                print("Data is not deleted in table")
            }
        }
        sqlite3_finalize(statement)
    }

    func add_note(_ title: String, _ content: String) {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return }
        let title = normalizedTitle(title, content: content)
        let id = UUID().uuidString.lowercased()
        let now = insert_note(id: id, title: title, content: content, pending: true)
        notes.insert(Note(id: id, title: title, content: content, updatedAt: now), at: 0)
        refresh_pending()
    }

    func update_note(id: String, title: String, content: String) {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return }
        let title = normalizedTitle(title, content: content)
        let note = NoteDocument(type: "note", schema: 1, title: title, content: content)
        guard let data = try? JSONEncoder().encode(note),
              let doc = String(data: data, encoding: .utf8) else {
            print("cannot encode note")
            return
        }
        let now = Int64(Date().timeIntervalSince1970)
        let query = "UPDATE documents SET doc=?, pending=1, updated_at=? WHERE _id=? AND type='note';"
        var statement: OpaquePointer? = nil
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            sqlite3_bind_text(statement, 1, (doc as NSString).utf8String, -1, nil)
            sqlite3_bind_int64(statement, 2, now)
            sqlite3_bind_text(statement, 3, (id as NSString).utf8String, -1, nil)
            if sqlite3_step(statement) != SQLITE_DONE {
                print("Data is not updated in table")
            }
        } else {
            print("Query is not as per requirement")
        }
        sqlite3_finalize(statement)
        if let index = notes.firstIndex(where: { $0.id == id }) {
            notes[index] = Note(id: id, title: title, content: content, updatedAt: now)
            notes.sort { $0.updatedAt > $1.updatedAt }
        } else {
            read()
        }
        refresh_pending()
    }

    func delete(_ notes: [Note]) {
        for note in notes {
            mark_deleted(note.id)
        }
        let ids = Set(notes.map { $0.id })
        self.notes.removeAll { ids.contains($0.id) }
        refresh_pending()
    }

    func restore(_ notes: [Note]) {
        let query = "UPDATE documents SET deleted=0, pending=1, updated_at=? WHERE _id=?;"
        for note in notes {
            var statement: OpaquePointer? = nil
            if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
                sqlite3_bind_int64(statement, 1, note.updatedAt)
                sqlite3_bind_text(statement, 2, (note.id as NSString).utf8String, -1, nil)
                if sqlite3_step(statement) != SQLITE_DONE {
                    print("Data is not restored in table")
                }
            }
            sqlite3_finalize(statement)
        }
        read()
        refresh_pending()
    }

    private func normalizedTitle(_ title: String, content: String) -> String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty { return trimmed }
        let first = content.components(separatedBy: "\n")
            .map { $0.trimmingCharacters(in: .whitespaces) }
            .first { !$0.isEmpty } ?? "Untitled"
        if first.count > 25 {
            let end = first.index(first.startIndex, offsetBy: 25)
            return String(first[..<end]) + "..."
        }
        return first
    }
}
