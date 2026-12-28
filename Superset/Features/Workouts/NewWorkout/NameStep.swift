//
//  NameStep.swift
//  Superset
//
//  The name, filled in from the type. The keyboard is up right away: with a good
//  suggestion the next tap is Continue.
//

import SwiftUI

struct NameStep: View {
    @Bindable var draft: WorkoutDraft
    let position: PagePosition
    @FocusState private var isTyping: Bool
    /// The keyboard only comes up by itself the first time, not when coming back here.
    @State private var hasOpenedKeyboard = false

    private var isNamed: Bool { !draft.name.trimmed.isEmpty }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxxl) {
                PageTitle(title: "Name", subtitle: draft.suggestedName.isEmpty ? "What do you want to call it?" : "Keep this one or make it your own")
                NameField(name: $draft.name, isTyping: $isTyping, submitLabel: .continue, onSubmit: goOn)
            }
            .padding(.horizontal, Theme.Spacing.screenMargin)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        .leavesRoomForTopBar()
        .stepActions(alignment: .trailing, bottom: Theme.Spacing.sm) {
            HStack(spacing: Theme.Spacing.md) {
                if isTyping { HideKeyboardButton { isTyping = false } }
                StepButton(title: "Continue", action: goOn)
                    .disabled(!isNamed)
            }
        }
        // Bringing up the keyboard keeps the app busy for a moment, so not while the page
        // slides in: everything that moves along with it would hang. And until the page
        // stands still, the keyboard slides in sideways, over the buttons.
        .onChange(of: position.value == 1) { _, isInPlace in
            guard isInPlace, !hasOpenedKeyboard else { return }
            hasOpenedKeyboard = true
            isTyping = true
        }
    }

    private func goOn() {
        guard isNamed else { return }
        // Otherwise iOS brings the keyboard back by itself on the way back, without telling
        // SwiftUI, and it covers the buttons.
        isTyping = false
        draft.goOn()
    }
}

/// Also used in the settings of a workout, and for folders.
struct NameField: View {
    @Binding var name: String
    @FocusState.Binding var isTyping: Bool
    var prompt = "Name your workout"
    let submitLabel: SubmitLabel
    let onSubmit: () -> Void

    var body: some View {
        VStack(spacing: Theme.Spacing.md) {
            TextField(
                "Name", text: $name,
                prompt: Text(prompt).fontWeight(.regular).foregroundStyle(Theme.Colors.textTertiary)
            )
            .textStyle(.title3)
            .foregroundStyle(Theme.Colors.textPrimary)
            .focused($isTyping)
            .submitLabel(submitLabel)
            .onSubmit(onSubmit)
            Theme.Colors.accent
                .frame(height: Theme.Size.border)
        }
        .padding(.vertical, Theme.Spacing.md)
        .contentShape(.rect)
        .onTapGesture { isTyping = true }
    }
}
