//
//  FinishSessionSheet.swift
//  Superset
//
//  Log or discard the session. When nothing was ticked, discarding becomes
//  the suggested choice, so empty sessions don't pollute history. Discarding
//  logged sets asks once more in a sheet of its own, because they can't be
//  brought back. Logging does too when the workout no longer matches the plan.
//

import SwiftUI

/// Which of the sheets is open.
enum FinishStep: Identifiable, Hashable {
    case choose, confirmDiscard
    case updatePlan([PlanChange])
    var id: Self { self }
}

enum FinishChoice { case log, logAndUpdatePlan, discard }

struct FinishSessionSheet: View {
    let hasLoggedSets: Bool
    let onChoose: (FinishChoice) -> Void

    var body: some View {
        QuestionSheet(
            title: "Finish session",
            message: hasLoggedSets ? "Log or discard this session" : "You haven't logged any sets yet"
        ) {
            // The suggested choice is primary (white): Log normally, Discard when empty.
            Button("Discard session", role: .destructive) { onChoose(.discard) }
                .buttonStyle(ActionButtonStyle(prominence: hasLoggedSets ? .secondary : .primary))
            Button("Log session") { onChoose(.log) }
                .buttonStyle(ActionButtonStyle(prominence: hasLoggedSets ? .primary : .secondary))
        }
    }
}

struct DiscardSessionSheet: View {
    let onAnswer: (_ discards: Bool) -> Void

    var body: some View {
        QuestionSheet(title: "Discard session?", message: "The sets you checked off will be lost.") {
            Button("Keep session") { onAnswer(false) }
                .buttonStyle(ActionButtonStyle(prominence: .outline))
            Button("Discard session", role: .destructive) { onAnswer(true) }
                .buttonStyle(ActionButtonStyle(isDestructive: true))
        }
    }
}

struct UpdatePlanSheet: View {
    let changes: [PlanChange]
    let onAnswer: (_ updates: Bool) -> Void

    var body: some View {
        QuestionSheet(title: "Update the plan?", message: changes.summary) {
            Button("Keep plan") { onAnswer(false) }
                .buttonStyle(ActionButtonStyle(prominence: .secondary))
            Button("Update plan") { onAnswer(true) }
                .buttonStyle(ActionButtonStyle(prominence: .primary))
        }
    }
}

/// The layout of a short sheet that asks something.
struct QuestionSheet<Buttons: View>: View {
    let title: String
    let message: String
    @ViewBuilder let buttons: Buttons

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text(title)
                    .textStyle(.panelTitle)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text(message)
                    .textStyle(.body)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
            VStack(spacing: Theme.Spacing.sm) { buttons }
        }
        .padding(.horizontal, Theme.Spacing.screenMargin)
    }
}

#Preview("Both steps") {
    @Previewable @State var step: FinishStep?
    Color.clear.onAppear { step = .choose }.bottomSheet(item: $step) { current in
        switch current {
        case .choose: FinishSessionSheet(hasLoggedSets: true) { _ in step = .confirmDiscard }
        case .confirmDiscard: DiscardSessionSheet { _ in step = nil }
        case .updatePlan(let changes): UpdatePlanSheet(changes: changes) { _ in step = nil }
        }
    }
    .preferredColorScheme(.dark)
}

#Preview("Update plan") {
    @Previewable @State var isPresented = false
    Color.clear.onAppear { isPresented = true }.bottomSheet(isPresented: $isPresented) {
        UpdatePlanSheet(changes: [.added("Dips"), .setCount(1, of: "Single-arm dumbbell overhead press"), .order]) { _ in }
    }
    .preferredColorScheme(.dark)
}

#Preview("Nothing logged") {
    @Previewable @State var isPresented = false
    Color.clear.onAppear { isPresented = true }.bottomSheet(isPresented: $isPresented) {
        FinishSessionSheet(hasLoggedSets: false) { _ in }
    }
    .preferredColorScheme(.dark)
}
