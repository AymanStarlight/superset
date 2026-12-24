//
//  NewWorkoutView.swift
//  Superset
//
//  Makes a workout in a few short steps: what it's for, its name, and how often. Each is
//  a page of its own; the arrow and the progress bar stay put above them.
//

import SwiftData
import SwiftUI

struct NewWorkoutView: View {
    @Environment(\.modelContext) private var context
    @Environment(\.dismiss) private var dismiss
    @State private var draft = WorkoutDraft()
    /// One per page: a page that gets covered leaves the screen and stops reporting.
    @State private var positions = [PagePosition(), PagePosition(), PagePosition()]

    var body: some View {
        @Bindable var draft = draft
        NavigationStack(path: $draft.path) {
            KindStep(draft: draft)
                .newWorkoutPage()
                .allowsSwipeBack()
                .navigationDestination(for: WorkoutDraft.Step.self) { step in
                    NewWorkoutPage(step: step, draft: draft, position: positions[position(of: step)], save: save)
                }
        }
        .overlay(alignment: .top) { topBar }
        .stackedSheet()
        // Pulling down later on would lose what was filled in.
        .interactiveDismissDisabled(!draft.path.isEmpty)
    }

    private func position(of step: WorkoutDraft.Step) -> Int {
        switch step {
        case .muscles: 0
        case .name: 1
        case .schedule: 2
        }
    }

    /// Turns along with the first page on top, and stays turned under any after that.
    private var arrowTurn: CGFloat {
        let first = draft.kind == .custom ? 0 : 1
        let isDeeper = positions[(first + 1)...].contains { $0.value > 0 }
        return isDeeper ? 1 : positions[first].value
    }

    private var topBar: some View {
        HStack(spacing: Theme.Spacing.md) {
            CircleIconButton(
                icon: .close, label: draft.path.isEmpty ? "Close" : "Back", isFilled: false,
                rotation: .degrees(90 * arrowTurn)
            ) {
                if draft.path.isEmpty { dismiss() } else { draft.path.removeLast() }
            }
            ProgressTrack(value: draft.progress)
            // As wide as the arrow, so the bar is centered.
            Color.clear.frame(width: Theme.Size.iconButton, height: 1)
        }
        .padding(.horizontal, Theme.Spacing.screenMargin)
        .padding(.top, Theme.Spacing.xl + Theme.Spacing.xxs)
    }

    private func save() {
        draft.save(in: context)
        context.saveNow()
        dismiss()
    }
}

private struct ProgressTrack: View {
    let value: Double

    var body: some View {
        Capsule()
            .fill(Theme.Colors.accentTrack)
            .overlay {
                GeometryReader { track in
                    Capsule()
                        .fill(Theme.Colors.accent)
                        .frame(width: track.size.width * value)
                }
            }
            .frame(height: 4)
            .animation(Theme.Motion.slow, value: value)
            .accessibilityElement()
            .accessibilityLabel("Progress")
            .accessibilityValue(Text(value, format: .percent.precision(.fractionLength(0))))
    }
}

/// A view of its own that only holds stable things: see `AddExercisesPage`.
private struct NewWorkoutPage: View {
    let step: WorkoutDraft.Step
    let draft: WorkoutDraft
    let position: PagePosition
    let save: () -> Void

    var body: some View {
        Group {
            switch step {
            case .muscles: MusclesStep(draft: draft) { StepButton(title: "Continue", action: draft.goOn) }
            case .name: NameStep(draft: draft, position: position)
            case .schedule: ScheduleStep(draft: draft) { StepButton(title: "Add workout", pointsDown: true, action: save) }
            }
        }
        .newWorkoutPage()
        .reportsPosition(to: position)
    }
}

extension View {
    fileprivate func newWorkoutPage() -> some View {
        containerBackground(Theme.Colors.canvas, for: .navigation)
            .toolbarVisibility(.hidden, for: .navigationBar)
    }
}

/// The white button that leads to the next step, with our own arrow.
struct StepButton: View {
    let title: String
    /// Our arrow points down. Adding drops the workout onto the home screen.
    var pointsDown = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: Theme.Spacing.sm) {
                Icon.close.image
                    .font(.body.weight(.semibold))
                    .rotationEffect(.degrees(pointsDown ? 0 : -90))
                    .fitsFixedBox()
                    .accessibilityHidden(true)
                Text(title)
            }
        }
        .buttonStyle(PillButtonStyle(prominence: .primary))
    }
}

/// The big title at the top of a step.
struct StepTitle: View {
    let title: String
    let subtitle: String

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text(title)
                .textStyle(.headline)
                .accessibilityAddTraits(.isHeader)
            Text(subtitle)
                .textStyle(.caption)
        }
        .foregroundStyle(Theme.Colors.textPrimary)
    }
}

#Preview {
    Color.clear
        .sheet(isPresented: .constant(true)) { NewWorkoutView() }
        .modelContainer(PreviewData.makeContainer())
        .preferredColorScheme(.dark)
}
