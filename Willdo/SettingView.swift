//
//  SettingView.swift
//  Willdo
//
//  Created by veto on 29/1/2567 BE.
//

import SwiftUI
import UIKit
import UniformTypeIdentifiers

struct SettingView: View {
    @ObservedObject var vm: NoteViewModel

    @AppStorage("host") var host = ""
    @AppStorage("database") var database = "willdo"
    @AppStorage("user") var user = ""
    @AppStorage("sync_data") var sync_data = false
    @AppStorage("database_auto") private var autoDatabase = ""
    @State private var password = ""
    @State private var showPassword = false
    @State private var showRemoveConfirm = false
    @State private var showExporter = false
    @State private var showImporter = false
    @State private var exportDoc = JSONDocumentFile()
    @State private var dataMessage = ""

    private var statusText: String {
        if vm.isSyncing { return "Syncing" }
        if !sync_data { return "Off" }
        if vm.pendingCount > 0 { return "\(vm.pendingCount) pending" }
        return "Up to date"
    }

    private var lastSyncText: String {
        guard vm.lastSyncAt > 0 else { return "Never" }
        let date = Date(timeIntervalSince1970: TimeInterval(vm.lastSyncAt))
        let formatter = DateFormatter()
        formatter.dateStyle = .short
        formatter.timeStyle = .short
        return formatter.string(from: date)
    }

    private func databaseName(for username: String) -> String {
        let trimmed = username.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        let hex = trimmed.utf8.map { String(format: "%02x", $0) }.joined()
        return "userdb-\(hex)"
    }

    var body: some View {
        Form {
            Section(
                header: Text("CouchDB Server"),
                footer: Text("Use an https:// host for a remote server. Plain http:// is only allowed for localhost or a local network address. The database is created on first sync if it does not exist. Leave Database empty and it is filled from the username as userdb-hex.")
            ) {
                TextField("Hostname", text: $host)
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                TextField("Username", text: $user)
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                TextField("Database", text: $database)
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                HStack {
                    if showPassword {
                        TextField("Password", text: $password)
                            .textInputAutocapitalization(.never)
                            .disableAutocorrection(true)
                    } else {
                        SecureField("Password", text: $password)
                    }
                    Button {
                        showPassword.toggle()
                    } label: {
                        Image(systemName: showPassword ? "eye.slash" : "eye")
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(showPassword ? "Hide password" : "Show password")
                }
            }

            Section(
                header: Text("Sync"),
                footer: Text("Local changes are pushed first, then remote changes are pulled. If both sides changed a note, the newer edit wins; a newer local edit overwrites the remote. Deletions are kept as tombstones. Sync connects only to the server you configure.")
            ) {
                Toggle("Sync Data", isOn: $sync_data)
                Button {
                    savePassword()
                    let override = password.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !override.isEmpty { vm.cachedPassword = override }
                    Task { await vm.sync(passwordOverride: override.isEmpty ? nil : override) }
                } label: {
                    HStack {
                        Text(vm.isSyncing ? "Syncing…" : "Sync Now")
                        Spacer()
                        if vm.isSyncing {
                            ProgressView()
                        }
                    }
                }
                .disabled(vm.isSyncing)
            }

            Section(header: Text("Status")) {
                HStack {
                    Text("State")
                    Spacer()
                    Text(statusText)
                        .foregroundColor(.secondary)
                }
                HStack {
                    Text("Last sync")
                    Spacer()
                    Text(lastSyncText)
                        .foregroundColor(.secondary)
                }
                HStack {
                    Text("Pending")
                    Spacer()
                    Text("\(vm.pendingCount)")
                        .foregroundColor(vm.pendingCount > 0 ? Color.orange : Color.secondary)
                }
            }

            Section(
                header: Text("Server Settings"),
                footer: Text("Removes the configured server address, database, username, password and sync setting from this device. Your local notes stay on this device. Notes already stored on your CouchDB server are not deleted.")
            ) {
                Button("Remove Server Settings", role: .destructive) {
                    showRemoveConfirm = true
                }
                .confirmationDialog(
                    "Remove Server Settings?",
                    isPresented: $showRemoveConfirm,
                    titleVisibility: .visible
                ) {
                    Button("Remove Server Settings", role: .destructive) {
                        removeServerSettings()
                    }
                    Button("Cancel", role: .cancel) {}
                } message: {
                    Text("This clears the server configuration from this device. It does not delete local notes or data on your server.")
                }
            }

            Section(
                header: Text("Data"),
                footer: Text("Export saves all local documents (including deleted tombstones) as a JSON file. Import adds/replaces documents from a Willdo JSON export and marks them for sync.")
            ) {
                Button("Export Docs as JSON") {
                    do {
                        exportDoc = JSONDocumentFile(data: try vm.exportDocumentsData())
                        dataMessage = ""
                        showExporter = true
                    } catch {
                        dataMessage = "Export failed: \(error.localizedDescription)"
                    }
                }
                Button("Import Docs from JSON") {
                    dataMessage = ""
                    showImporter = true
                }
                if !dataMessage.isEmpty {
                    Text(dataMessage)
                        .font(.footnote)
                        .foregroundColor(.secondary)
                }
            }

            Section(header: Text("About")) {
                Link("Privacy Policy", destination: URL(string: "https://veto8.github.io/willdo/privacy.html")!)
                Link("Support", destination: URL(string: "https://veto8.github.io/willdo/support.html")!)
                HStack {
                    Text("Version")
                    Spacer()
                    Text(Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.0")
                        .foregroundColor(.secondary)
                }
            }

            Section(header: Text("Message")) {
                if vm.syncMessage.isEmpty {
                    Text("No sync message yet.")
                        .foregroundColor(.secondary)
                } else {
                    Text(vm.syncMessage)
                        .font(.footnote)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .textSelection(.enabled)
                        .padding(.vertical, 4)
                    HStack {
                        Button("Copy Message") {
                            UIPasteboard.general.string = vm.syncMessage
                        }
                        Spacer()
                        Button("Clear") {
                            vm.syncMessage = ""
                        }
                    }
                }
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            Keychain.migrateLegacyPassword()
            let stored = UserDefaults.standard.string(forKey: "password")
                ?? Keychain.read(Keychain.passwordKey)
                ?? ""
            if !stored.isEmpty {
                password = stored
                vm.cachedPassword = stored
                UserDefaults.standard.set(stored, forKey: "password")
            } else if !vm.cachedPassword.isEmpty {
                password = vm.cachedPassword
            }
        }
        .onChange(of: password) { value in
            let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
            UserDefaults.standard.set(trimmed, forKey: "password")
            if !trimmed.isEmpty {
                vm.cachedPassword = trimmed
                Keychain.write(trimmed, for: Keychain.passwordKey)
            } else {
                Keychain.delete(Keychain.passwordKey)
            }
        }
        .onChange(of: user) { value in
            let current = database.trimmingCharacters(in: .whitespacesAndNewlines)
            guard autoDatabase.isEmpty || current == autoDatabase else { return }
            let name = databaseName(for: value)
            database = name
            autoDatabase = name
        }
        .fileExporter(
            isPresented: $showExporter,
            document: exportDoc,
            contentType: .json,
            defaultFilename: "willdo-docs.json"
        ) { result in
            switch result {
            case .success:
                dataMessage = "Exported docs."
            case .failure(let error):
                dataMessage = "Export failed: \(error.localizedDescription)"
            }
        }
        .fileImporter(
            isPresented: $showImporter,
            allowedContentTypes: [.json]
        ) { result in
            do {
                let url = try result.get()
                let scoped = url.startAccessingSecurityScopedResource()
                defer { if scoped { url.stopAccessingSecurityScopedResource() } }
                let data = try Data(contentsOf: url)
                let count = try vm.importDocumentsData(data)
                dataMessage = "Imported \(count) document(s)."
            } catch {
                dataMessage = "Import failed: \(error.localizedDescription)"
            }
        }
    }

    private func savePassword() {
        let value = password.trimmingCharacters(in: .whitespacesAndNewlines)
        UserDefaults.standard.set(value, forKey: "password")
        if !value.isEmpty {
            vm.cachedPassword = value
            Keychain.write(value, for: Keychain.passwordKey)
        } else {
            Keychain.delete(Keychain.passwordKey)
        }
    }

    private func removeServerSettings() {
        host = ""
        database = "willdo"
        user = ""
        password = ""
        sync_data = false
        autoDatabase = ""
        UserDefaults.standard.removeObject(forKey: "password")
        Keychain.delete(Keychain.passwordKey)
        vm.cachedPassword = ""
        vm.resetSyncCursor(message: "Server settings removed.")
    }
}

struct JSONDocumentFile: FileDocument {
    static var readableContentTypes: [UTType] { [.json] }
    var data: Data

    init(data: Data = Data("{}".utf8)) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        self.data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: data)
    }
}
