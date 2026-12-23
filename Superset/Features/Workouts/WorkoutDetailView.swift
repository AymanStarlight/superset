//
//  WorkoutDetailView.swift
//  Superset
//
//  A plan's exercises and the Start button. Presented as a sheet.
//

import SwiftData
import SwiftUI

struct WorkoutDetailView: View {
    let workout: Workout
    /// Starting is the caller's job: it has to wait for this sheet to close (ADR 0007).
    let onStart: () -> Void

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxl) {
                VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                    topBar
                    header
                }
                exerciseList
            }
            .padding(.horizontal, Theme.Spacing.screenMargin)
            .padding(.top, Theme.Spacing.xl + Theme.Spacing.xxs)
        }
        .stackedSheet()
    }

    private var exerciseList: some View {
        let exercises = workout.orderedExercises

        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(exercises.enumerated()), id: \.element.id) { index, row in
                ListRow(title: row.exercise?.name ?? "Exercise", subtitle: Self.summary(of: row.plannedSets)) {
                    RowBadge(icon: .check, style: .muted)
                }
                if index + 1 < exercises.count {
                    SupersetLink(
                        isLinked: exercises.isLinked(after: index),
                        names: (row.exercise?.name ?? "Exercise", exercises[index + 1].exercise?.name ?? "Exercise")
                    ) {
                        exercises.toggleLink(after: index)
                        workout.modelContext?.saveNow()
                    }
                }
            }
        }
    }

    private var topBar: some View {
        HStack(spacing: Theme.Spacing.md) {
            CircleIconButton(icon: .close, label: "Close", isFilled: false) { dismiss() }
            Spacer()
            // Not wired up yet: what they open still has to be decided.
            CircleIconButton(icon: .settings, label: "Workout settings") {}
            CircleIconButton(icon: .notes, label: "Workout notes") {}
            Button("Start", action: onStart)
                .buttonStyle(PillButtonStyle(prominence: .primary))
                .disabled(workout.exercises.isEmpty)
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text(workout.name)
                .textStyle(.headline)
                .foregroundStyle(Theme.Colors.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text(workout.exercises.isEmpty
                 ? "Set up this workout by adding some exercises to it"
                 : exerciseCount)
                .textStyle(.caption)
                .foregroundStyle(Theme.Colors.textPrimary)
        }
    }

    private var exerciseCount: String {
        workout.exercises.count == 1 ? "1 exercise" : "\(workout.exercises.count) exercises"
    }

    /// "1 warm-up · 2 sets · 1 drop"
    static func summary(of kinds: [SetKind]) -> String {
        let parts: [(SetKind, String, String)] = [
            (.warmup, "warm-up", "warm-ups"),
            (.normal, "set", "sets"),
            (.drop, "drop", "drops"),
        ]
        return parts.compactMap { kind, one, many in
            let count = kinds.count { $0 == kind }
            guard count > 0 else { return nil }
            return "\(count) \(count == 1 ? one : many)"
        }
        .joined(separator: " · ")
    }
}

#Preview {
    let container = PreviewData.makeContainer()
    let workout = try! container.mainContext.fetch(FetchDescriptor<Workout>()).first!

    Color.clear
        .sheet(isPresented: .constant(true)) {
            WorkoutDetailView(workout: workout) {}
        }
        .modelContainer(container)
        .preferredColorScheme(.dark)
}
