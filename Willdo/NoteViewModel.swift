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
    var db: OpaquePointer?
    var path: String = "willdo8.sqlite"

    init() {
        self.db = createDB()
        self.createTable()
        self.read()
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

    func insert_note(id: String, title: String, content: String, pending: Bool) {
        let note = NoteDocument(type: "note", schema: 1, title: title, content: content)
        guard let data = try? JSONEncoder().encode(note),
              let doc = String(data: data, encoding: .utf8) else {
            print("cannot encode note")
            return
        }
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
            sqlite3_bind_int64(statement, 8, Int64(Date().timeIntervalSince1970))
            if sqlite3_step(statement) != SQLITE_DONE {
                print("Data is not inserted in table")
            }
        } else {
            print("Query is not as per requirement")
        }
        sqlite3_finalize(statement)
    }

    func read() {
        notes.removeAll()
        let query = "SELECT _id, doc FROM documents WHERE type='note' AND deleted=0 ORDER BY updated_at DESC;"
        var statement: OpaquePointer? = nil
        guard sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK else { return }
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let idText = sqlite3_column_text(statement, 0),
                  let docText = sqlite3_column_text(statement, 1) else { continue }
            let id = String(cString: idText)
            let doc = String(cString: docText)
            guard let data = doc.data(using: .utf8),
                  let note = try? JSONDecoder().decode(NoteDocument.self, from: data) else { continue }
            notes.append(Note(id: id, title: note.title, content: note.content))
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
        if content == "" { return }
        var title = title
        if title == "" {
            let first = content.components(separatedBy: "\n")[0]
            if first.count > 25 {
                let end = first.index(first.startIndex, offsetBy: 25)
                title = String(first[..<end]) + "..."
            } else {
                title = first
            }
        }
        let id = UUID().uuidString.lowercased()
        insert_note(id: id, title: title, content: content, pending: true)
        notes.insert(Note(id: id, title: title, content: content), at: 0)
    }

    func delete_item(at id: IndexSet) {
        guard let index = id.first, notes.indices.contains(index) else { return }
        mark_deleted(notes[index].id)
        notes.remove(atOffsets: id)
    }
}
