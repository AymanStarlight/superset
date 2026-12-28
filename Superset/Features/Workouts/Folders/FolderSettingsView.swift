//
//  FolderSettingsView.swift
//  Superset
//
//  Renames a folder, or deletes it.
//

import SwiftData
import SwiftUI

struct FolderSettingsView: View {
    let folder: WorkoutFolder
    /// The caller's job: the sheet shows the folder until it has closed.
    let onDelete: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var name: String
    @State private var isAskingToDelete = false
    @State private var isDeleteConfirmed = false
    @FocusState private var isNaming: Bool

    init(folder: WorkoutFolder, onDelete: @escaping () -> Void) {
        self.folder = folder
        self.onDelete = onDelete
        _name = State(initialValue: folder.name)
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                PageTitle(title: "Settings", subtitle: "Name of this folder")
                NameField(name: $name, isTyping: $isNaming, prompt: "Name your folder", submitLabel: .done) { isNaming = false }
            }
            .padding(.horizontal, Theme.Spacing.screenMargin)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        .leavesRoomForTopBar()
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if isNaming {
                NameActions(canSave: !name.trimmed.isEmpty) { isNaming = false }
            }
        }
        .overlay(alignment: .top) { topBar }
        .stackedSheet()
        .bottomSheet(isPresented: $isAskingToDelete, onDismiss: { if isDeleteConfirmed { onDelete() } }) {
            DeleteFolderSheet(name: folder.name) {
                isDeleteConfirmed = true
                isAskingToDelete = false
            }
        }
        .onChange(of: isAskingToDelete) { if isAskingToDelete { isNaming = false } }
        .onChange(of: isNaming) { if !isNaming { saveName() } }
        .onDisappear(perform: saveName)
    }

    private var topBar: some View {
        HStack {
            CircleIconButton(icon: .close, label: "Close", isFilled: false) { dismiss() }
            Spacer()
            CircleIconButton(icon: .remove, label: "Delete folder", fill: Theme.Colors.destructive, iconFont: .title2) {
                isAskingToDelete = true
            }
        }
        .padding(.horizontal, Theme.Spacing.screenMargin)
        .padding(.top, Theme.Spacing.xl + Theme.Spacing.xxs)
    }

    /// However typing ends. An empty name brings the old one back.
    private func saveName() {
        // Already deleted: there's nothing left to save to.
        guard let context = folder.modelContext else { return }
        if !name.trimmed.isEmpty, name.trimmed != folder.name {
            folder.name = name.trimmed
            context.saveNow()
        }
        name = folder.name
    }
}

struct DeleteFolderSheet: View {
    let name: String
    let onDelete: () -> Void

    var body: some View {
        QuestionSheet(title: "Delete “\(name)”?", message: "Only the folder goes. Its workouts move back to the home screen.") {
            Button("Delete", role: .destructive, action: onDelete)
                .buttonStyle(ActionButtonStyle(isDestructive: true))
        }
    }
}
