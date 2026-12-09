//
//  SettingView.swift
//  Willdo
//
//  Created by veto on 29/1/2567 BE.
//

import SwiftUI

struct SettingView: View {
    @ObservedObject var vm: NoteViewModel

    @AppStorage("host") var host = ""
    @AppStorage("database") var database = "willdo"
    @AppStorage("user") var user = ""
    @AppStorage("sync_data") var sync_data = false
    @State private var password = ""
    @State private var showRemoveConfirm = false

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

    var body: some View {
        Form {
            Section(
                header: Text("CouchDB Server"),
                footer: Text("Use an https:// host for a remote server. Plain http:// is only allowed for localhost or a local network address. The database is created on first sync if it does not exist.")
            ) {
                TextField("Hostname", text: $host)
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                TextField("Database", text: $database)
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                TextField("Username", text: $user)
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                SecureField("Password", text: $password)
            }

            Section(
                header: Text("Sync"),
                footer: Text("Local changes are pushed first, then remote changes are pulled. If both sides changed a note, the newer edit wins; a newer local edit overwrites the remote. Deletions are kept as tombstones. Sync connects only to the server you configure.")
            ) {
                Toggle("Sync Data", isOn: $sync_data)
                Button {
                    Task { await vm.sync() }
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
                if !vm.syncMessage.isEmpty {
                    Text(vm.syncMessage)
                        .font(.footnote)
                        .foregroundColor(.secondary)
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
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            Keychain.migrateLegacyPassword()
            password = Keychain.read(Keychain.passwordKey) ?? ""
        }
        .onChange(of: password) { value in
            if value.isEmpty {
                Keychain.delete(Keychain.passwordKey)
            } else {
                Keychain.write(value, for: Keychain.passwordKey)
            }
        }
    }

    private func removeServerSettings() {
        host = ""
        database = "willdo"
        user = ""
        password = ""
        sync_data = false
        Keychain.delete(Keychain.passwordKey)
        vm.resetSyncCursor(message: "Server settings removed.")
    }
}
