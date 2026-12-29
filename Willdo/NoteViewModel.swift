//
//  NoteViewModel.swift
//  Willdo
//
//  Created by veto on 29/1/2567 BE.
//
import Foundation
import SwiftUI
import SQLite3
import CouchDBSyncKit

private let sqliteTransient = unsafeBitCast(-1, to: sqlite3_destructor_type.self)

class NoteViewModel: ObservableObject {
    @Published var notes: [Note] = []
    @Published var pendingCount = 0
    @Published var isSyncing = false
    @Published var syncMessage = ""
    @Published var lastSyncAt: Int64 = 0
    @Published var cachedPassword: String = ""
    var db: OpaquePointer?
    var path: String = "willdo8.sqlite"

    init() {
        self.db = createDB()
        self.createTable()
        self.read()
        self.refresh_pending()
        self.lastSyncAt = Int64(syncState("last_sync_at") ?? "") ?? 0
    }

    func createDB() -> OpaquePointer? {
        let documents = try! FileManager.default.url(for: .documentDirectory, in: .userDomainMask, appropriateFor: nil, create: true)
        let fileURL = documents.appendingPathComponent(path)
        migrateLegacyDatabase(to: fileURL)
        var db: OpaquePointer? = nil
        if sqlite3_open(fileURL.path, &db) != SQLITE_OK {
            print("There is error in creating DB")
            return nil
        }
        print("Database has been created with path \(fileURL.path)")
        return db
    }

    private func migrateLegacyDatabase(to destination: URL) {
        let fm = FileManager.default
        guard !fm.fileExists(atPath: destination.path) else { return }
        let documents = destination.deletingLastPathComponent()
        let legacy = documents.deletingLastPathComponent().appendingPathComponent("Documents.\(path)")
        guard fm.fileExists(atPath: legacy.path) else { return }
        do {
            try fm.moveItem(at: legacy, to: destination)
            print("Migrated legacy database to \(destination.path)")
        } catch {
            print("Legacy database migration failed: \(error)")
        }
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

    private func bindText(_ statement: OpaquePointer?, _ index: Int32, _ value: String) {
        sqlite3_bind_text(statement, index, (value as NSString).utf8String, -1, sqliteTransient)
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
        execute("""
        CREATE TABLE IF NOT EXISTS sync_state(
          key TEXT PRIMARY KEY,
          value TEXT NOT NULL
        );
        """)
        execute("DROP TABLE IF EXISTS willdo;")
    }

    @discardableResult
    func insert_note(id: String, title: String, content: String, pending: Bool) -> Int64 {
        let now = Int64(Date().timeIntervalSince1970)
        let note = NoteDocument(type: "note", schema: 1, title: title, content: content, updated_at: now)
        guard let data = try? JSONEncoder().encode(note),
              let doc = String(data: data, encoding: .utf8) else {
            print("cannot encode note")
            return 0
        }
        let query = "INSERT OR REPLACE INTO documents (_id, _rev, type, doc, seq, pending, deleted, updated_at) VALUES (?,?,?,?,?,?,?,?);"
        var statement: OpaquePointer? = nil
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            bindText(statement, 1, id)
            bindText(statement, 2, "")
            bindText(statement, 3, "note")
            bindText(statement, 4, doc)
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
            bindText(statement, 2, id)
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
        autosync()
    }

    func update_note(id: String, title: String, content: String) {
        let trimmed = content.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty { return }
        let title = normalizedTitle(title, content: content)
        let now = Int64(Date().timeIntervalSince1970)
        let note = NoteDocument(type: "note", schema: 1, title: title, content: content, updated_at: now)
        guard let data = try? JSONEncoder().encode(note),
              let doc = String(data: data, encoding: .utf8) else {
            print("cannot encode note")
            return
        }
        let query = "UPDATE documents SET doc=?, pending=1, updated_at=? WHERE _id=? AND type='note';"
        var statement: OpaquePointer? = nil
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            bindText(statement, 1, doc)
            sqlite3_bind_int64(statement, 2, now)
            bindText(statement, 3, id)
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
        autosync()
    }

    func delete(_ notes: [Note]) {
        for note in notes {
            mark_deleted(note.id)
        }
        let ids = Set(notes.map { $0.id })
        self.notes.removeAll { ids.contains($0.id) }
        refresh_pending()
        autosync()
    }

    func restore(_ notes: [Note]) {
        let query = "UPDATE documents SET deleted=0, pending=1, updated_at=? WHERE _id=?;"
        for note in notes {
            var statement: OpaquePointer? = nil
            if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
                sqlite3_bind_int64(statement, 1, note.updatedAt)
                bindText(statement, 2, note.id)
                if sqlite3_step(statement) != SQLITE_DONE {
                    print("Data is not restored in table")
                }
            }
            sqlite3_finalize(statement)
        }
        read()
        refresh_pending()
        autosync()
    }

    private func autosync() {
        Task { await syncIfEnabled() }
    }

    private func jsonInt64(_ value: Any?) -> Int64? {
        if let n = value as? Int64 { return n }
        if let n = value as? Int { return Int64(n) }
        if let n = value as? Double { return Int64(n) }
        if let n = value as? NSNumber { return n.int64Value }
        if let s = value as? String { return Int64(s) }
        return nil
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

    func allDocuments() -> [Document] {
        var rows: [Document] = []
        let query = "SELECT _id,_rev,type,doc,seq,pending,deleted,updated_at FROM documents ORDER BY updated_at DESC;"
        var statement: OpaquePointer? = nil
        guard sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK else { return rows }
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let idText = sqlite3_column_text(statement, 0),
                  let typeText = sqlite3_column_text(statement, 2),
                  let docText = sqlite3_column_text(statement, 3) else { continue }
            let seq: Int64? = sqlite3_column_type(statement, 4) == SQLITE_NULL ? nil : sqlite3_column_int64(statement, 4)
            rows.append(Document(
                id: String(cString: idText),
                rev: sqlite3_column_text(statement, 1).map { String(cString: $0) } ?? "",
                type: String(cString: typeText),
                doc: String(cString: docText),
                seq: seq,
                pending: sqlite3_column_int(statement, 5) != 0,
                deleted: sqlite3_column_int(statement, 6) != 0,
                updatedAt: sqlite3_column_int64(statement, 7)
            ))
        }
        sqlite3_finalize(statement)
        return rows
    }

    func exportDocumentsData() throws -> Data {
        let docs = allDocuments().map { row -> [String: Any] in
            var body: Any = row.doc
            if let data = row.doc.data(using: .utf8),
               let parsed = try? JSONSerialization.jsonObject(with: data) {
                body = parsed
            }
            return [
                "_id": row.id,
                "_rev": row.rev,
                "type": row.type,
                "doc": body,
                "deleted": row.deleted,
                "updated_at": row.updatedAt
            ]
        }
        let payload: [String: Any] = [
            "format": "willdo.export.v1",
            "exported_at": Int64(Date().timeIntervalSince1970),
            "documents": docs
        ]
        return try JSONSerialization.data(withJSONObject: payload, options: [.prettyPrinted, .sortedKeys])
    }

    @discardableResult
    func importDocumentsData(_ data: Data) throws -> Int {
        let object = try JSONSerialization.jsonObject(with: data)
        let items: [[String: Any]]
        if let dict = object as? [String: Any], let docs = dict["documents"] as? [[String: Any]] {
            items = docs
        } else if let docs = object as? [[String: Any]] {
            items = docs
        } else {
            throw CouchDBError(message: "Invalid import file format")
        }

        var imported = 0
        for item in items {
            guard let id = item["_id"] as? String, !id.isEmpty else { continue }
            let type = item["type"] as? String ?? "note"
            let rev = item["_rev"] as? String ?? ""
            let deleted = (item["deleted"] as? Bool) ?? false
            let updatedAt = jsonInt64(item["updated_at"]) ?? Int64(Date().timeIntervalSince1970)
            let docValue = item["doc"] ?? item
            let docData: Data
            if let dict = docValue as? [String: Any] {
                var body = dict
                body["updated_at"] = updatedAt
                body["type"] = body["type"] as? String ?? type
                docData = (try? JSONSerialization.data(withJSONObject: body)) ?? Data("{}".utf8)
            } else if let str = docValue as? String {
                docData = Data(str.utf8)
            } else {
                docData = Data("{}".utf8)
            }
            let doc = String(data: docData, encoding: .utf8) ?? "{}"

            let query = "INSERT OR REPLACE INTO documents (_id,_rev,type,doc,seq,pending,deleted,updated_at) VALUES (?,?,?,?,NULL,1,?,?);"
            var statement: OpaquePointer? = nil
            if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
                bindText(statement, 1, id)
                bindText(statement, 2, rev)
                bindText(statement, 3, type)
                bindText(statement, 4, doc)
                sqlite3_bind_int(statement, 5, deleted ? 1 : 0)
                sqlite3_bind_int64(statement, 6, updatedAt)
                if sqlite3_step(statement) == SQLITE_DONE {
                    imported += 1
                }
            }
            sqlite3_finalize(statement)
        }

        read()
        refresh_pending()
        if imported > 0 {
            autosync()
        }
        return imported
    }
}

extension NoteViewModel {
    func syncState(_ key: String) -> String? {
        let query = "SELECT value FROM sync_state WHERE key=?;"
        var statement: OpaquePointer? = nil
        var value: String? = nil
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            bindText(statement, 1, key)
            if sqlite3_step(statement) == SQLITE_ROW,
               let text = sqlite3_column_text(statement, 0) {
                value = String(cString: text)
            }
        }
        sqlite3_finalize(statement)
        return value
    }

    func setSyncState(_ key: String, _ value: String) {
        let query = "INSERT OR REPLACE INTO sync_state (key, value) VALUES (?,?);"
        var statement: OpaquePointer? = nil
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            bindText(statement, 1, key)
            bindText(statement, 2, value)
            sqlite3_step(statement)
        }
        sqlite3_finalize(statement)
    }

    func clearSyncState(_ key: String) {
        let query = "DELETE FROM sync_state WHERE key=?;"
        var statement: OpaquePointer? = nil
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            bindText(statement, 1, key)
            sqlite3_step(statement)
        }
        sqlite3_finalize(statement)
    }

    @MainActor
    func resetSyncCursor(message: String = "") {
        clearSyncState("last_seq")
        clearSyncState("last_sync_at")
        clearSyncState("last_server")
        lastSyncAt = 0
        if !message.isEmpty {
            syncMessage = message
        }
    }

    func isPending(_ id: String) -> Bool {
        let query = "SELECT pending FROM documents WHERE _id=?;"
        var statement: OpaquePointer? = nil
        var pending = false
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            bindText(statement, 1, id)
            if sqlite3_step(statement) == SQLITE_ROW {
                pending = sqlite3_column_int(statement, 0) != 0
            }
        }
        sqlite3_finalize(statement)
        return pending
    }

    func localUpdatedAt(_ id: String) -> Int64? {
        let query = "SELECT updated_at FROM documents WHERE _id=?;"
        var statement: OpaquePointer? = nil
        var value: Int64? = nil
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            bindText(statement, 1, id)
            if sqlite3_step(statement) == SQLITE_ROW {
                value = sqlite3_column_int64(statement, 0)
            }
        }
        sqlite3_finalize(statement)
        return value
    }

    func localType(_ id: String) -> String? {
        let query = "SELECT type FROM documents WHERE _id=?;"
        var statement: OpaquePointer? = nil
        var value: String? = nil
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            bindText(statement, 1, id)
            if sqlite3_step(statement) == SQLITE_ROW,
               let text = sqlite3_column_text(statement, 0) {
                value = String(cString: text)
            }
        }
        sqlite3_finalize(statement)
        return value
    }

    func pendingDocuments() -> [Document] {
        var rows: [Document] = []
        let query = "SELECT _id,_rev,type,doc,seq,pending,deleted,updated_at FROM documents WHERE pending=1;"
        var statement: OpaquePointer? = nil
        guard sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK else { return rows }
        while sqlite3_step(statement) == SQLITE_ROW {
            guard let idText = sqlite3_column_text(statement, 0),
                  let typeText = sqlite3_column_text(statement, 2),
                  let docText = sqlite3_column_text(statement, 3) else { continue }
            let seq: Int64? = sqlite3_column_type(statement, 4) == SQLITE_NULL ? nil : sqlite3_column_int64(statement, 4)
            rows.append(Document(
                id: String(cString: idText),
                rev: sqlite3_column_text(statement, 1).map { String(cString: $0) } ?? "",
                type: String(cString: typeText),
                doc: String(cString: docText),
                seq: seq,
                pending: sqlite3_column_int(statement, 5) != 0,
                deleted: sqlite3_column_int(statement, 6) != 0,
                updatedAt: sqlite3_column_int64(statement, 7)
            ))
        }
        sqlite3_finalize(statement)
        return rows
    }

    func setRev(id: String, rev: String, expectedUpdatedAt: Int64) {
        let query = "UPDATE documents SET _rev=?, pending=CASE WHEN updated_at<=? THEN 0 ELSE pending END WHERE _id=?;"
        var statement: OpaquePointer? = nil
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            bindText(statement, 1, rev)
            sqlite3_bind_int64(statement, 2, expectedUpdatedAt)
            bindText(statement, 3, id)
            sqlite3_step(statement)
        }
        sqlite3_finalize(statement)
    }

    func clearPending(_ id: String) {
        let query = "UPDATE documents SET pending=0 WHERE _id=?;"
        var statement: OpaquePointer? = nil
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            bindText(statement, 1, id)
            sqlite3_step(statement)
        }
        sqlite3_finalize(statement)
    }

    func applyRemote(_ remote: [String: Any], fallbackID: String, force: Bool) {
        let id = remote["_id"] as? String ?? fallbackID
        if !force && isPending(id) { return }
        let rev = remote["_rev"] as? String ?? ""
        let deleted = remote["_deleted"] as? Bool ?? false
        let type = remote["type"] as? String ?? localType(id) ?? "note"
        let updatedAt = jsonInt64(remote["updated_at"]) ?? localUpdatedAt(id) ?? Int64(Date().timeIntervalSince1970)
        var body = remote
        body.removeValue(forKey: "_id")
        body.removeValue(forKey: "_rev")
        body.removeValue(forKey: "_deleted")
        guard let data = try? JSONSerialization.data(withJSONObject: body),
              let doc = String(data: data, encoding: .utf8) else { return }

        let query = "INSERT OR REPLACE INTO documents (_id,_rev,type,doc,seq,pending,deleted,updated_at) VALUES (?,?,?,?,NULL,0,?,?);"
        var statement: OpaquePointer? = nil
        if sqlite3_prepare_v2(db, query, -1, &statement, nil) == SQLITE_OK {
            bindText(statement, 1, id)
            bindText(statement, 2, rev)
            bindText(statement, 3, type)
            bindText(statement, 4, doc)
            sqlite3_bind_int(statement, 5, deleted ? 1 : 0)
            sqlite3_bind_int64(statement, 6, updatedAt)
            sqlite3_step(statement)
        }
        sqlite3_finalize(statement)
    }

    @MainActor
    func push(_ client: CouchDBClient) async throws {
        let pending = pendingDocuments()
        guard !pending.isEmpty else { return }

        var byID: [String: Document] = [:]
        var bodyByID: [String: [String: Any]] = [:]
        var docs: [[String: Any]] = []

        for row in pending {
            byID[row.id] = row
            var body: [String: Any] = [:]
            if let data = row.doc.data(using: .utf8),
               let parsed = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                body = parsed
            }
            if body["type"] == nil { body["type"] = row.type }
            body["updated_at"] = row.updatedAt
            body["_id"] = row.id
            if !row.rev.isEmpty { body["_rev"] = row.rev }
            if row.deleted { body["_deleted"] = true }
            bodyByID[row.id] = body
            docs.append(body)
        }

        let results = try await client.bulkDocs(docs)
        var retry: [[String: Any]] = []

        var pushErrors: [String] = []
        for result in results {
            guard let id = result["id"] as? String, let row = byID[id] else { continue }
            if let rev = result["rev"] as? String, (result["ok"] as? Bool) == true {
                setRev(id: id, rev: rev, expectedUpdatedAt: row.updatedAt)
                continue
            }
            let err = result["error"] as? String ?? "unknown"
            guard err == "conflict" else {
                let reason = result["reason"] as? String
                if let reason = reason {
                    pushErrors.append("\(err): \(reason)")
                } else {
                    pushErrors.append(err)
                }
                continue
            }

            if let remote = try await client.get(id: id), let remoteRev = remote["_rev"] as? String {
                let remoteUpdated = jsonInt64(remote["updated_at"]) ?? 0
                if remoteUpdated > row.updatedAt {
                    applyRemote(remote, fallbackID: id, force: true)
                } else {
                    var body = bodyByID[id] ?? ["_id": id]
                    body["_rev"] = remoteRev
                    retry.append(body)
                }
            } else {
                if row.deleted {
                    clearPending(id)
                } else {
                    var body = bodyByID[id] ?? ["_id": id]
                    body.removeValue(forKey: "_rev")
                    retry.append(body)
                }
            }
        }

        if !retry.isEmpty {
            let second = try await client.bulkDocs(retry)
            for result in second {
                guard let id = result["id"] as? String, let row = byID[id] else { continue }
                if let rev = result["rev"] as? String, (result["ok"] as? Bool) == true {
                    setRev(id: id, rev: rev, expectedUpdatedAt: row.updatedAt)
                } else {
                    let err = result["error"] as? String ?? "unknown"
                    let reason = result["reason"] as? String
                    if let reason = reason {
                        pushErrors.append("\(err): \(reason)")
                    } else {
                        pushErrors.append(err)
                    }
                }
            }
        }

        if !pushErrors.isEmpty {
            let unique = Array(Set(pushErrors)).sorted()
            throw CouchDBError(message: "Push failed for \(pending.count) pending document(s): \(unique.joined(separator: "; "))")
        }
    }

    @MainActor
    func pull(_ client: CouchDBClient) async throws {
        let since = syncState("last_seq")
        let (results, lastSeq) = try await client.changes(since: since)

        for change in results {
            guard let id = change["id"] as? String else { continue }
            if id.hasPrefix("_design/") || id.hasPrefix("_local/") { continue }
            if isPending(id) { continue }
            var remote = change["doc"] as? [String: Any] ?? [:]
            if (change["deleted"] as? Bool) == true {
                remote["_deleted"] = true
            }
            if remote.isEmpty { continue }
            applyRemote(remote, fallbackID: id, force: false)
        }

        if !lastSeq.isEmpty {
            setSyncState("last_seq", lastSeq)
        }
    }

    @MainActor
    func sync(passwordOverride: String? = nil) async {
        guard !isSyncing else { return }
        Keychain.migrateLegacyPassword()
        let override = (passwordOverride ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let effectiveOverride = override.isEmpty ? (cachedPassword.isEmpty ? nil : cachedPassword) : override
        let config: CouchDBConfig
        do {
            config = try CouchDBConfig.load(passwordOverride: effectiveOverride)
        } catch {
            syncMessage = error.localizedDescription
            return
        }
        if !config.password.isEmpty {
            cachedPassword = config.password
        }

        let serverKey = config.baseURL.absoluteString + "|" + config.database
        if syncState("last_server") != serverKey {
            resetSyncCursor()
        }
        setSyncState("last_server", serverKey)

        isSyncing = true
        if !config.user.isEmpty && config.password.isEmpty {
            syncMessage = "Syncing… (username is set but password is empty)"
        } else {
            syncMessage = "Syncing…"
        }
        let client = CouchDBClient(config: config)

        do {
            try await client.ensureDatabase()
            var pushError: Error? = nil
            do {
                try await push(client)
            } catch {
                pushError = error
            }
            try await pull(client)
            let now = Int64(Date().timeIntervalSince1970)
            setSyncState("last_sync_at", String(now))
            lastSyncAt = now
            read()
            refresh_pending()
            if let pushError = pushError {
                syncMessage = "Pulled remote changes, but push failed: \(pushError.localizedDescription)\n\n\(client.lastRequestInfo)"
            } else {
                syncMessage = (pendingCount == 0 ? "Synced" : "Synced — \(pendingCount) pending") + "\n\n\(client.lastRequestInfo)"
            }
        } catch {
            syncMessage = error.localizedDescription
            read()
            refresh_pending()
        }

        isSyncing = false
    }

    @MainActor
    func syncIfEnabled() async {
        guard CouchDBConfig.syncEnabled else { return }
        await sync()
    }
}
