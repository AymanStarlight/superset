//
//  WorkoutLiveActivity.swift
//  SupersetWidgets
//
//  The running workout on the Lock Screen and in the Dynamic Island: how long it has
//  been going and how many exercises are done. During a rest, the rest takes over.
//

import ActivityKit
import SwiftUI
import WidgetKit

struct WorkoutLiveActivity: Widget {
    var body: some WidgetConfiguration {
        ActivityConfiguration(for: WorkoutActivity.self) { context in
            VStack(spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.md) {
                    BigClock(context: context)
                    Spacer(minLength: 0)
                    LoggedCount(state: context.state)
                }
                ActivityFooter(context: context)
            }
            .padding(.horizontal, Theme.Spacing.xl)
            .padding(.vertical, Theme.Spacing.lg)
            // iOS cuts off anything taller than 160 points.
            .dynamicTypeSize(...DynamicTypeSize.xLarge)
            // iOS darkens this by about a third.
            .activityBackgroundTint(Theme.Colors.surfaceRaised)
            .activitySystemActionForegroundColor(Theme.Colors.textPrimary)
            .widgetURL(WorkoutActivity.url)
        } dynamicIsland: { context in
            DynamicIsland {
                // Beside the camera there's only room for numbers.
                DynamicIslandExpandedRegion(.leading) {
                    BigClock(context: context)
                        .padding(.leading, Theme.Spacing.xs)
                }
                DynamicIslandExpandedRegion(.trailing) {
                    LoggedCount(state: context.state)
                        // On one line with the time, which is taller.
                        .frame(maxHeight: .infinity)
                        .padding(.trailing, Theme.Spacing.xs)
                }
                DynamicIslandExpandedRegion(.bottom) {
                    ActivityFooter(context: context)
                        .padding(.horizontal, Theme.Spacing.xs)
                        .dynamicTypeSize(...DynamicTypeSize.xLarge)
                }
            } compactLeading: {
                ActivityRing(context: context)
            } compactTrailing: {
                ActivityClock(context: context)
                    .textStyle(.label)
                    .monospacedDigit()
                    .minimumScaleFactor(0.7)
                    .multilineTextAlignment(.trailing)
                    // A timer takes all the width it can get.
                    .frame(maxWidth: 44)
            } minimal: {
                ActivityRing(context: context)
            }
            .keylineTint(Theme.Colors.accent)
            .widgetURL(WorkoutActivity.url)
        }
    }
}

private typealias Context = ActivityViewContext<WorkoutActivity>

private extension Context {
    /// The app may be asleep when the rest ends. The activity goes stale at that moment,
    /// which makes iOS draw it again.
    var rest: WorkoutActivity.Rest? { isRestOver ? nil : state.rest }
    var isRestOver: Bool { state.rest != nil && (state.isRestOver || isStale) }
}

// MARK: - Parts

private struct BigClock: View {
    let context: Context

    var body: some View {
        ActivityClock(context: context)
            .textStyle(.displayL)
            .foregroundStyle(Theme.Colors.textPrimary)
            // Past an hour it needs more room than there is beside the camera.
            .lineLimit(1)
            .minimumScaleFactor(0.6)
    }
}

/// What the numbers above mean, and the progress.
private struct ActivityFooter: View {
    let context: Context

    var body: some View {
        VStack(spacing: Theme.Spacing.md) {
            HStack(spacing: Theme.Spacing.md) {
                // A long exercise name gets smaller text before it's cut off.
                ViewThatFits(in: .horizontal) {
                    status.textStyle(.body)
                    status.textStyle(.caption)
                }
                .foregroundStyle(Theme.Colors.textPrimary)
                .frame(maxWidth: .infinity, alignment: .leading)
                // Shorter during a rest, to leave room for the next exercise.
                Text(label)
                    .foregroundStyle(Theme.Colors.textTertiary)
                    .fixedSize()
                    .accessibilityHidden(true)
            }
            .textStyle(.body)
            .lineLimit(1)
            ActivityGauge(context: context)
                .progressViewStyle(.linear)
                .tint(Theme.Colors.accent)
                .accessibilityHidden(true)
        }
    }

    private var label: String {
        switch (context.state.open != nil, context.state.rest != nil) {
        case (true, false): "Logged sets"
        case (true, true): "Sets"
        case (false, false): "Logged exercises"
        case (false, true): "Exercises"
        }
    }

    private var status: Text {
        if context.isRestOver {
            return status("Rest is over", next: context.state.rest?.next)
        }
        guard let rest = context.rest else {
            let name = context.state.open?.name ?? context.attributes.title
            return Text("\(Text(name).fontWeight(.semibold)) · In progress")
        }
        return status(rest.isPaused ? "Paused" : "Rest", next: rest.next)
    }

    private func status(_ title: LocalizedStringKey, next: String?) -> Text {
        let title = Text(title).fontWeight(.semibold)
        return next.map { Text("\(title) · \($0)") } ?? title
    }
}

/// Counts by itself: iOS updates these texts without waking the app.
private struct ActivityClock: View {
    let context: Context

    var body: some View {
        if let rest = context.rest {
            Text(timerInterval: rest.start...rest.end, pauseTime: rest.pausedAt, countsDown: rest.countsDown)
                .accessibilityLabel("Rest time")
        } else {
            // Not `style: .timer`: that crashes the extension past an hour (iOS 27.2).
            let start = context.attributes.startedAt
            Text(timerInterval: start...start.addingTimeInterval(24 * 3_600), countsDown: false)
                .accessibilityLabel("Workout time")
        }
    }
}

/// "1/4": the sets of the open exercise, or the exercises.
private struct LoggedCount: View {
    let state: WorkoutActivity.ContentState

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.xxs) {
            Text(state.done, format: .number)
                .textStyle(.title1)
                .foregroundStyle(Theme.Colors.textPrimary)
                .contentTransition(.numericText())
            Text("/\(state.total)")
                .textStyle(.title3)
                .foregroundStyle(Theme.Colors.textTertiary)
        }
        .lineLimit(1)
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(state.done) of \(state.total) \(state.open == nil ? "exercises" : "sets") logged")
    }
}

private struct ActivityRing: View {
    let context: Context

    var body: some View {
        ActivityGauge(context: context)
            .progressViewStyle(.circular)
            .tint(Theme.Colors.accent)
            .frame(width: 22, height: 22)
            .accessibilityHidden(true)
    }
}

/// The rest filling up, or how far the workout is.
private struct ActivityGauge: View {
    let context: Context

    var body: some View {
        if let rest = context.rest, !rest.isPaused {
            ProgressView(timerInterval: rest.start...rest.end, countsDown: false) {
                EmptyView()
            } currentValueLabel: {
                EmptyView()
            }
        } else if let rest = context.rest {
            ProgressView(value: (rest.elapsed(at: .now) ?? 0) / rest.duration)
        } else {
            ProgressView(value: context.state.progress)
        }
    }
}

// MARK: - Previews

private extension WorkoutActivity.ContentState {
    static let onList = Self(doneExercises: 1, exercises: 4)
    static let working = Self(doneExercises: 1, exercises: 4, open: .init(name: "Bench press", doneSets: 1, sets: 4))
    static let resting = Self(
        doneExercises: 1, exercises: 4,
        rest: .init(start: .now, duration: 60, pausedAt: nil, next: "Incline dumbbell bench press")
    )
}

#Preview("Lock Screen", as: .content, using: WorkoutActivity(title: "Chest", startedAt: .now)) {
    WorkoutLiveActivity()
} contentStates: {
    WorkoutActivity.ContentState.onList
    WorkoutActivity.ContentState.working
    WorkoutActivity.ContentState.resting
}

#Preview("Island", as: .dynamicIsland(.expanded), using: WorkoutActivity(title: "Chest", startedAt: .now)) {
    WorkoutLiveActivity()
} contentStates: {
    WorkoutActivity.ContentState.onList
    WorkoutActivity.ContentState.working
    WorkoutActivity.ContentState.resting
}
