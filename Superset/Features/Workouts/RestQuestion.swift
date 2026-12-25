//
//  RestQuestion.swift
//  Superset
//
//  The first time an exercise gets a rest, this asks whether it wants one of its own.
//  The rest is already running then; an answer changes it on the spot.
//

import SwiftData
import SwiftUI

extension View {
    func asksAboutRest(in session: Session?) -> some View { modifier(RestQuestionModifier(session: session)) }
}

private struct RestQuestion: Identifiable {
    enum Step { case ask, pick }
    let entry: SessionExercise
    var step = Step.ask
    var id: Step { step }
}

/// A modifier of its own, so starting a rest doesn't redraw the whole workout.
private struct RestQuestionModifier: ViewModifier {
    let session: Session?
    @Environment(\.restSetting) private var setting
    @State private var question: RestQuestion?
    /// Outlasts `question`, for when the sheet is closed without an answer.
    @State private var asked: SessionExercise?

    func body(content: Content) -> some View {
        content
            .task(id: session?.restStartedAt) { await askIfNew() }
            // Edge to edge, because the wheel needs its own drags.
            .bottomSheet(item: $question, isEdgeToEdge: true, onDismiss: settle) { question in
                sheet(for: question)
                    .padding(.top, Theme.Spacing.xxxl)
                    .padding(.bottom, Theme.Spacing.lg)
            }
    }

    private func askIfNew() async {
        guard question == nil, needsAnswer != nil else { return }
        // First the check mark, and in a superset the slide to the next exercise.
        do {
            try await Task.sleep(for: .milliseconds(450))
            // A number may have been tapped right after the check mark.
            while BottomSheets.isAnyOpen { try await Task.sleep(for: .milliseconds(200)) }
        } catch { return }
        guard let entry = needsAnswer else { return }
        asked = entry
        question = RestQuestion(entry: entry)
    }

    /// The exercise this rest belongs to, if it was never asked about.
    private var needsAnswer: SessionExercise? {
        guard let session, session.isActive, session.restElapsed() != nil,
              let entry = session.lastWorkedOn, !entry.isRestChosen else { return nil }
        return entry
    }

    @ViewBuilder private func sheet(for question: RestQuestion) -> some View {
        let entry = question.entry
        let name = entry.exercise?.name ?? "Exercise"
        let shared = session?.restSeconds(after: entry, setting: setting) ?? setting.seconds

        switch question.step {
        case .ask:
            // No screenshot shows this one, so it borrows the words of the rest timer pages.
            QuestionSheet(
                title: "Rest timer",
                message: "\(name) uses the default rest time, \(RestSetting.text(shared)) min. You can override it for this exercise."
            ) {
                Button("Override default") { self.question?.step = .pick }
                    .buttonStyle(ActionButtonStyle(prominence: .secondary, isOnSurface: true))
                Button("Use default") { answer(nil, for: entry) }
                    .buttonStyle(ActionButtonStyle(prominence: .primary))
            }
        case .pick:
            RestPicker(name: name, seconds: shared) { answer($0, for: entry) }
        }
    }

    private func answer(_ seconds: Int?, for entry: SessionExercise) {
        session?.chooseRest(seconds, for: entry)
        question = nil
    }

    /// Closing the sheet means it's fine as it is, so it isn't asked again.
    private func settle() {
        defer { asked = nil }
        guard let asked, let context = asked.modelContext else { return }
        if !asked.isRestChosen { session?.chooseRest(nil, for: asked) }
        context.saveNow()
    }
}

private struct RestPicker: View {
    let name: String
    @State var seconds: Int
    let onPick: (Int) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text("Rest timer")
                    .textStyle(.panelTitle)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text(name)
                    .textStyle(.body)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
            .padding(.horizontal, Theme.Spacing.screenMargin)
            RestLengthWheel(seconds: $seconds)
            Button("Update") { onPick(seconds) }
                .buttonStyle(ActionButtonStyle(prominence: .primary))
                .padding(.horizontal, Theme.Spacing.screenMargin)
        }
    }
}

#Preview {
    let container = PreviewData.makeContainer()
    let session = PreviewData.activeSession(in: container.mainContext)
    Button("Check off a set") {
        let entry = session.orderedExercises[0]
        if let set = entry.orderedSets.first(where: { !$0.isCompleted }) { entry.setCompleted(true, set) }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Theme.Colors.canvas)
    .asksAboutRest(in: session)
    .modelContainer(container)
    .preferredColorScheme(.dark)
}
