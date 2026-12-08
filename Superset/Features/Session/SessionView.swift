//
//  SessionView.swift
//  Superset
//
//  The workout in progress: session clock, its exercises, and Finish.
//  Shown full-screen by the app root while a session is unfinished (ADR 0007).
//  Stand-in layout until the reference screenshots for this screen arrive.
//

import SwiftData
import SwiftUI

struct SessionView: View {
    let session: Session
    @State private var confirmingFinish = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                    topBar
                    header
                    VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                        ForEach(Array(session.orderedExercises.enumerated()), id: \.element.id) { index, entry in
                            NavigationLink {
                                ExerciseLogView(entry: entry)
                            } label: {
                                row(for: entry, number: index + 1)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                }
                .padding(.horizontal, Theme.Spacing.screenMargin)
                .padding(.top, Theme.Spacing.lg)
            }
            .background(Theme.Colors.canvas)
            .toolbar(.hidden, for: .navigationBar)
        }
        .confirmationDialog("Finish this workout?", isPresented: $confirmingFinish, titleVisibility: .visible) {
            // Setting `endedAt` is all it takes: the root's query stops matching
            // and the full-screen cover closes by itself.
            Button("Finish workout", action: finish)
        }
    }

    private var topBar: some View {
        HStack {
            Spacer()
            Button("Finish") { confirmingFinish = true }
                .buttonStyle(PillButtonStyle(prominence: .primary))
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Text(session.title)
                .textStyle(.headline)
                .foregroundStyle(Theme.Colors.textPrimary)
                .accessibilityAddTraits(.isHeader)
            // Redraws once a second; the time itself is derived from `startedAt`,
            // so nothing has to be stored or kept running in the background.
            TimelineView(.periodic(from: session.startedAt, by: 1)) { context in
                Text(Self.elapsed(from: session.startedAt, to: context.date))
                    .textStyle(.metric)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
            .accessibilityLabel("Workout time")
        }
    }

    private func row(for entry: SessionExercise, number: Int) -> some View {
        let done = entry.sets.count { $0.isCompleted }
        let total = entry.sets.count
        let isComplete = total > 0 && done == total

        return ListRow(title: entry.exercise?.name ?? "Exercise", subtitle: "\(done) of \(total) sets done") {
            RowBadge(text: "\(number)", systemImage: isComplete ? "checkmark" : nil, isFilled: isComplete)
        } trailing: {
            Image(systemName: "chevron.right")
                .foregroundStyle(Theme.Colors.textTertiary)
                .accessibilityHidden(true)
        }
    }

    private func finish() {
        session.finish()
        do {
            try session.modelContext?.save()
        } catch {
            assertionFailure("Saving the finished session failed: \(error)")
        }
    }

    /// "32:08", or "1:04:10" past an hour.
    static func elapsed(from start: Date, to now: Date) -> String {
        let seconds = max(0, Int(now.timeIntervalSince(start)))
        let pattern: Duration.TimeFormatStyle.Pattern = seconds >= 3_600 ? .hourMinuteSecond : .minuteSecond
        return Duration.seconds(seconds).formatted(.time(pattern: pattern))
    }
}

#Preview {
    let container = PreviewData.makeContainer()
    SessionView(session: PreviewData.activeSession(in: container.mainContext))
        .modelContainer(container)
        .preferredColorScheme(.dark)
}
