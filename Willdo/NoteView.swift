//
//  ContentView.swift
//  Willdo
//
//  Created by veto on 29/1/2567 BE.
//

import Foundation
import SwiftUI

struct NoteView: View {
    @StateObject private var vm = NoteViewModel()
    @Environment(\.scenePhase) private var scenePhase
    @State private var search = ""
    @State private var showingNew = false
    @State private var deletedNotes: [Note] = []
    @State private var showUndo = false

    var body: some View {
        NavigationView {
            List {
                ForEach(sections) { section in
                    Section(header: Text(section.title)) {
                        ForEach(section.notes) { note in
                            NavigationLink(destination: NoteDetailView(vm: vm, note: note)) {
                                NoteRow(note: note)
                            }
                        }
                        .onDelete { offsets in
                            delete(section.notes, at: offsets)
                        }
                    }
                }
            }
            .listStyle(.insetGrouped)
            .navigationTitle("Will Do")
            .navigationBarTitleDisplayMode(.inline)
            .searchable(
                text: $search,
                placement: .navigationBarDrawer(displayMode: .always),
                prompt: "Search notes"
            )
            .toolbar {
                ToolbarItem(placement: .principal) {
                    HStack(spacing: 6) {
                        Image(systemName: "tortoise.fill")
                            .symbolRenderingMode(.hierarchical)
                            .foregroundColor(.accentColor)
                        Text("Will Do")
                            .font(.headline)
                    }
                }
                ToolbarItem(placement: .navigationBarLeading) {
                    NavigationLink(destination: SettingView(vm: vm)) {
                        Image(systemName: "gearshape.fill")
                    }
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    HStack(spacing: 12) {
                        if vm.isSyncing {
                            ProgressView()
                                .scaleEffect(0.7)
                                .accessibilityLabel("Syncing")
                        }
                        if vm.pendingCount > 0 {
                            Text("\(vm.pendingCount)")
                                .font(.caption2.weight(.bold))
                                .foregroundColor(.orange)
                                .padding(.horizontal, 7)
                                .padding(.vertical, 3)
                                .background(Capsule().fill(Color.orange.opacity(0.15)))
                                .accessibilityLabel("\(vm.pendingCount) notes waiting to sync")
                        }
                        Button {
                            showingNew = true
                        } label: {
                            Image(systemName: "plus")
                        }
                    }
                }
            }
            .overlay {
                if filteredNotes.isEmpty {
                    EmptyNotesView(
                        searching: !search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                    )
                }
            }
            .overlay(alignment: .bottom) {
                if showUndo {
                    undoBanner
                }
            }
            .sheet(isPresented: $showingNew) {
                NavigationView {
                    NoteDetailView(vm: vm, note: nil)
                }
                .navigationViewStyle(.stack)
            }
            .task {
                await vm.syncIfEnabled()
            }
            .onChange(of: scenePhase) { phase in
                if phase == .active {
                    Task { await vm.syncIfEnabled() }
                }
            }
        }
    }

    private struct NoteSection: Identifiable {
        let id: String
        let title: String
        let notes: [Note]
    }

    private var filteredNotes: [Note] {
        let query = search.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !query.isEmpty else { return vm.notes }
        return vm.notes.filter {
            $0.title.localizedCaseInsensitiveContains(query) ||
            $0.content.localizedCaseInsensitiveContains(query)
        }
    }

    private var sections: [NoteSection] {
        let calendar = Calendar.current
        var today: [Note] = []
        var week: [Note] = []
        var earlier: [Note] = []

        for note in filteredNotes {
            let date = Date(timeIntervalSince1970: TimeInterval(note.updatedAt))
            if calendar.isDateInToday(date) {
                today.append(note)
            } else if let days = calendar.dateComponents([.day], from: date, to: Date()).day, days < 7 {
                week.append(note)
            } else {
                earlier.append(note)
            }
        }

        return [
            NoteSection(id: "today", title: "Today", notes: today),
            NoteSection(id: "week", title: "This Week", notes: week),
            NoteSection(id: "earlier", title: "Earlier", notes: earlier)
        ].filter { !$0.notes.isEmpty }
    }

    private var undoBanner: some View {
        HStack {
            Text(deletedNotes.count == 1 ? "Note deleted" : "\(deletedNotes.count) notes deleted")
                .font(.subheadline)
            Spacer()
            Button("Undo") {
                withAnimation {
                    vm.restore(deletedNotes)
                    showUndo = false
                }
            }
            .font(.subheadline.weight(.semibold))
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 12)
        .background(.ultraThinMaterial, in: Capsule())
        .padding()
        .transition(.move(edge: .bottom).combined(with: .opacity))
    }

    private func delete(_ notes: [Note], at offsets: IndexSet) {
        let removed = offsets.compactMap { notes.indices.contains($0) ? notes[$0] : nil }
        guard !removed.isEmpty else { return }
        withAnimation {
            vm.delete(removed)
        }
        deletedNotes = removed
        withAnimation {
            showUndo = true
        }
        DispatchQueue.main.asyncAfter(deadline: .now() + 4) {
            withAnimation {
                showUndo = false
            }
        }
    }
}

private struct NoteRow: View {
    let note: Note

    private var dateText: String {
        let date = Date(timeIntervalSince1970: TimeInterval(note.updatedAt))
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: Date())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 3) {
            Text(note.title)
                .font(.headline)
                .lineLimit(1)
            if !note.content.isEmpty {
                Text(note.content)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }
            Text(dateText)
                .font(.caption)
                .foregroundColor(.secondary)
        }
        .padding(.vertical, 2)
    }
}

private struct EmptyNotesView: View {
    let searching: Bool

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: searching ? "magnifyingglass" : "tortoise.fill")
                .font(.system(size: 40))
                .foregroundColor(.secondary)
            Text(searching ? "No results" : "No notes yet")
                .font(.headline)
            if !searching {
                Text("Tap + to write your first note.")
                    .font(.subheadline)
                    .foregroundColor(.secondary)
            }
        }
        .padding()
    }
}

struct NoteDetailView: View {
    @ObservedObject var vm: NoteViewModel
    let note: Note?

    @Environment(\.dismiss) private var dismiss
    @State private var title: String
    @State private var content: String
    @FocusState private var contentFocused: Bool

    init(vm: NoteViewModel, note: Note?) {
        self.vm = vm
        self.note = note
        _title = State(initialValue: note?.title ?? "")
        _content = State(initialValue: note?.content ?? "")
    }

    private var isNew: Bool { note == nil }
    private var canSave: Bool {
        !content.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(spacing: 0) {
            TextField("Title (optional)", text: $title)
                .font(.title2.weight(.semibold))
                .textFieldStyle(.plain)
                .padding(.horizontal)
                .padding(.vertical, 12)
                .submitLabel(.next)
                .onSubmit {
                    contentFocused = true
                }
            Divider()
            ZStack(alignment: .topLeading) {
                TextEditor(text: $content)
                    .focused($contentFocused)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 8)
                if content.isEmpty {
                    Text("Write your note…")
                        .foregroundColor(.secondary)
                        .padding(.horizontal, 9)
                        .padding(.vertical, 16)
                        .allowsHitTesting(false)
                }
            }
        }
        .navigationTitle(isNew ? "New Note" : "Edit Note")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .cancellationAction) {
                if isNew {
                    Button("Cancel") {
                        dismiss()
                    }
                }
            }
            ToolbarItem(placement: .confirmationAction) {
                Button("Save") {
                    save()
                }
                .disabled(!canSave)
            }
        }
        .onAppear {
            if isNew {
                contentFocused = true
            }
        }
    }

    private func save() {
        if let note = note {
            vm.update_note(id: note.id, title: title, content: content)
        } else {
            vm.add_note(title, content)
        }
        dismiss()
    }
}

#Preview {
    NoteView()
}
