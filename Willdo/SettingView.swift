//
//  ContentView.swift
//  Willdo
//
//  Created by veto on 29/1/2567 BE.
//

import SwiftUI

struct SettingView: View {
    @AppStorage("host") var host = ""
    @AppStorage("user") var user = ""
    @AppStorage("password") var password = ""
    @AppStorage("sync_data") var sync_data = false

    var body: some View {
        Form {
            Section(
                header: Text("CouchDB Server"),
                footer: Text("Sync is not implemented yet. These values are stored locally.")
            ) {
                TextField("Hostname", text: $host)
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                TextField("Username", text: $user)
                    .textInputAutocapitalization(.never)
                    .disableAutocorrection(true)
                SecureField("Password", text: $password)
            }

            Section(header: Text("Sync")) {
                Toggle("Sync Data", isOn: $sync_data)
            }

            Section(header: Text("Status")) {
                HStack {
                    Text("Status")
                    Spacer()
                    Text(sync_data ? "Waiting for sync code" : "Off")
                        .foregroundColor(.secondary)
                }
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
    }
}
