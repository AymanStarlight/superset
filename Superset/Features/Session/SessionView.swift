//
//  SessionView.swift
//  Superset
//
//  The workout in progress: session clock, its exercises, an "Up next" bar,
//  and Finish. Shown full-screen by the app root while a session is
//  unfinished (ADR 0007).
//

import SwiftData
import SwiftUI

struct SessionView: View {
    let session: Session

    /// The navigation stack as plain data: empty = the exercise list,
    /// `[bench]` = bench press's logging screen. "Next" just replaces it.
    @State private var path: [SessionExercise] = []
    @State private var isFinishing = false
    /// Chosen in the finish sheet; carried out once the sheet has closed.
    @State private var pendingEnd: FinishSessionSheet.Choice?

    var body: some View {
        NavigationStack(path: $path) {
            ScrollView {
                VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                    topBar
                    header
                    exerciseList
                }
                .padding(.horizontal, Theme.Spacing.screenMargin)
                .padding(.top, Theme.Spacing.lg)
                .padding(.bottom, Theme.Spacing.xxxl)
            }
            .background(Theme.Colors.canvas)
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(for: SessionExercise.self) { entry in
                ExerciseLogView(entry: entry)
            }
        }
        // Outside the stack, so the bar stays put on every pushed screen.
        .safeAreaInset(edge: .bottom, spacing: 0) {
            UpNextBar(next: upNext, isOnList: path.isEmpty, onNext: goToNext) {
                isFinishing = true
            }
        }
        .sheet(isPresented: $isFinishing, onDismiss: endIfChosen) {
            FinishSessionSheet(hasLoggedSets: session.hasCompletedSets) { choice in
                pendingEnd = choice
                isFinishing = false
            }
        }
    }

    // MARK: - Sections

    private var topBar: some View {
        HStack {
            Spacer()
            Button("Finish") { isFinishing = true }
                .buttonStyle(PillButtonStyle(prominence: .outline))
        }
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            // Redraws once a second; the time is derived from `startedAt`, so
            // nothing has to be stored or kept running in the background.
            TimelineView(.periodic(from: session.startedAt, by: 1)) { context in
                Text(Self.elapsed(from: session.startedAt, to: context.date))
                    .textStyle(.displayL)
                    .foregroundStyle(Theme.Colors.textPrimary)
            }
            .accessibilityLabel("Workout time")

            Text("\(Text(session.title).fontWeight(.semibold)) · In progress")
                .textStyle(.body)
                .foregroundStyle(Theme.Colors.textPrimary)
                .accessibilityAddTraits(.isHeader)
        }
    }

    private var exerciseList: some View {
        let exercises = session.orderedExercises

        return VStack(alignment: .leading, spacing: 0) {
            ForEach(Array(exercises.enumerated()), id: \.element.id) { index, entry in
                NavigationLink(value: entry) {
                    row(for: entry)
                }
                .buttonStyle(.plain)

                if index + 1 < exercises.count, Self.areSuperset(entry, exercises[index + 1]) {
                    SupersetLink()
                }
            }
        }
    }

    private func row(for entry: SessionExercise) -> some View {
        let done = entry.sets.count { $0.isCompleted }
        return ListRow(title: entry.exercise?.name ?? "Exercise", subtitle: "\(done) of \(entry.sets.count) sets") {
            RowBadge(systemImage: "checkmark", style: entry.isComplete ? .filled : .muted)
        } trailing: {
            Image(systemName: "chevron.right")
                .foregroundStyle(Theme.Colors.textTertiary)
                .accessibilityHidden(true)
        }
        .padding(.vertical, Theme.Spacing.xxs)
        .accessibilityValue(entry.isComplete ? "Complete" : "")
    }

    // MARK: - Up next

    private var current: SessionExercise? { path.last }

    /// The first unfinished exercise that isn't the one on screen.
    private var upNext: SessionExercise? {
        session.orderedExercises.first { $0 !== current && !$0.isComplete }
    }

    /// Replaces the stack instead of pushing, so Back always returns to the list.
    private func goToNext() {
        guard let upNext else { return }
        path = [upNext]
    }

    // MARK: - Ending

    private func endIfChosen() {
        guard let choice = pendingEnd, let context = session.modelContext else { return }
        pendingEnd = nil
        switch choice {
        case .log:
            session.finish()
        case .discard:
            // Cascades to its exercises and sets (ADR 0002).
            context.delete(session)
        }
        // Either way the root's query stops matching and the cover closes.
        do {
            try context.save()
        } catch {
            assertionFailure("Saving the session failed: \(error)")
        }
    }

    // MARK: - Helpers

    static func areSuperset(_ a: SessionExercise, _ b: SessionExercise) -> Bool {
        a.supersetGroup != nil && a.supersetGroup == b.supersetGroup
    }

    /// "32:08", or "1:04:10" past an hour.
    static func elapsed(from start: Date, to now: Date) -> String {
        let seconds = max(0, Int(now.timeIntervalSince(start)))
        let pattern: Duration.TimeFormatStyle.Pattern = seconds >= 3_600 ? .hourMinuteSecond : .minuteSecond
        return Duration.seconds(seconds).formatted(.time(pattern: pattern))
    }
}

/// The chain icon between two exercises done as a superset.
private struct SupersetLink: View {
    var body: some View {
        Image(systemName: "link")
            // The symbol is drawn diagonally; a quarter-turn back makes it vertical.
            .rotationEffect(.degrees(-45))
            .font(.body.weight(.semibold))
            .foregroundStyle(Theme.Colors.textTertiary)
            .frame(width: Theme.Size.chipHeight, height: Theme.Spacing.lg)
            .accessibilityLabel("Superset with the next exercise")
    }
}

/// Bottom bar: the next unfinished exercise and a Next button.
private struct UpNextBar: View {
    let next: SessionExercise?
    let isOnList: Bool
    let onNext: () -> Void
    let onFinish: () -> Void

    var body: some View {
        HStack(spacing: Theme.Spacing.md) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(next?.exercise?.name ?? "All exercises done")
                    .textStyle(.title3)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .lineLimit(1)
                if next != nil {
                    Text("Up next")
                        .textStyle(.body)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: Theme.Spacing.xs)

            if next != nil {
                // → pushes from the list; ↓ swaps the exercise you're on.
                Button(action: onNext) {
                    Label("Next", systemImage: isOnList ? "arrow.right" : "arrow.down")
                }
                .buttonStyle(PillButtonStyle())
            } else {
                Button("Finish", action: onFinish)
                    .buttonStyle(PillButtonStyle(prominence: .primary))
            }
        }
        .padding(.horizontal, Theme.Spacing.screenMargin)
        .padding(.vertical, Theme.Spacing.md)
        .background(Theme.Colors.surface)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Theme.Colors.borderSubtle)
                .frame(height: Theme.Size.border)
        }
    }
}

#Preview {
    let container = PreviewData.makeContainer()
    SessionView(session: PreviewData.activeSession(in: container.mainContext))
        .modelContainer(container)
        .preferredColorScheme(.dark)
}
