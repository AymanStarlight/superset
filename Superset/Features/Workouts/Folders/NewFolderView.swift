//
//  NewFolderView.swift
//  Superset
//
//  Names the folder that comes from dropping one workout onto another. Until then nothing
//  has changed, so closing this leaves everything as it was.
//

import SwiftData
import SwiftUI

/// The workouts that go in, in order.
struct FolderRequest: Identifiable {
    let id = UUID()
    let workouts: [Workout]
}

struct NewFolderView: View {
    let request: FolderRequest
    /// Of this sheet. The keyboard waits until it stands still.
    let openness: SheetOpenness

    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var name = ""
    @State private var hasOpenedKeyboard = false
    @FocusState private var isTyping: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxxl) {
                PageTitle(title: "New folder", subtitle: subtitle)
                NameField(name: $name, isTyping: $isTyping, prompt: "Name your folder", submitLabel: .done, onSubmit: create)
            }
            .padding(.horizontal, Theme.Spacing.screenMargin)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        .leavesRoomForTopBar()
        .stepActions(alignment: .trailing, bottom: Theme.Spacing.sm) {
            HStack(spacing: Theme.Spacing.md) {
                if isTyping { HideKeyboardButton { isTyping = false } }
                StepButton(title: "Create", pointsDown: true, action: create)
                    .disabled(name.trimmed.isEmpty)
            }
        }
        .overlay(alignment: .topLeading) {
            CircleIconButton(icon: .close, label: "Close", isFilled: false) { dismiss() }
                .padding(.horizontal, Theme.Spacing.screenMargin)
                .padding(.top, Theme.Spacing.xl + Theme.Spacing.xxs)
        }
        .stackedSheet()
        .onChange(of: openness.isFullyOpen, initial: true) {
            guard openness.isFullyOpen, !hasOpenedKeyboard else { return }
            hasOpenedKeyboard = true
            isTyping = true
        }
    }

    private var subtitle: String {
        let names = request.workouts.map(\.name)
        return "\(names.formatted(.list(type: .and).locale(Locale(identifier: "en_US")))) \(names.count == 1 ? "goes" : "go") in here"
    }

    private func create() {
        guard !name.trimmed.isEmpty else { return }
        WorkoutFolder.make(named: name.trimmed, with: request.workouts, in: context)
        context.saveNow()
        dismiss()
    }
}

#Preview {
    let container = PreviewData.makeContainer()
    let workouts = try! container.mainContext.fetch(FetchDescriptor<Workout>())
    let openness = SheetOpenness()
    Color.clear
        .sheet(isPresented: .constant(true)) {
            NewFolderView(request: FolderRequest(workouts: workouts), openness: openness).reportsOpenness(to: openness)
        }
        .modelContainer(container)
        .preferredColorScheme(.dark)
}
