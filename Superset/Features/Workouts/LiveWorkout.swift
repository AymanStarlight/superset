//
//  LiveWorkout.swift
//  Superset
//
//  A running workout as the home screen and the Lock Screen show it, and the Live
//  Activity that follows it.
//

import ActivityKit
import SwiftData
import SwiftUI

/// A copy of the session's values, not the session: whoever shows it may still be on
/// screen for a moment after the session was discarded.
struct LiveWorkout: Equatable {
    let activity: WorkoutActivity
    let state: WorkoutActivity.ContentState

    /// `page` is the exercise that's open in the workout's sheet, if any.
    init(_ session: Session, page: PersistentIdentifier? = nil, countsDown: Bool = true, at date: Date = .now) {
        activity = WorkoutActivity(title: session.title, startedAt: session.startedAt)
        var state = WorkoutActivity.ContentState(
            doneExercises: session.exercises.count(where: \.isDone), exercises: session.exercises.count
        )
        if let page, let open = session.exercises.first(where: { $0.persistentModelID == page }) {
            state.open = .init(
                name: open.exercise?.name ?? "Exercise", doneSets: open.completedCount, sets: open.sets.count
            )
        }
        if let start = session.restStartedAt, session.restElapsed(at: date) != nil {
            state.rest = .init(
                start: start, duration: session.restLength, pausedAt: session.restPausedAt,
                next: session.goingOnWith?.exercise?.name, countsDown: countsDown
            )
        }
        self.state = state
    }
}

extension View {
    /// Starts, updates and ends the Live Activity along with the workout.
    func liveActivity(for workout: LiveWorkout?) -> some View { modifier(LiveActivityModifier(workout: workout)) }
}

private struct LiveActivityModifier: ViewModifier {
    let workout: LiveWorkout?
    @Environment(\.scenePhase) private var scenePhase

    private struct Trigger: Equatable {
        let workout: LiveWorkout?
        let isInFront: Bool
    }

    func body(content: Content) -> some View {
        // An activity can only start while the app is in front. Coming back to the front
        // is a second chance, for when the user left at that very moment.
        content.task(id: Trigger(workout: workout, isInFront: scenePhase == .active)) {
            // In the background only the end of a rest is news, and that announces itself.
            guard scenePhase != .background else { return }
            await LiveActivity.show(workout)
        }
    }
}

enum LiveActivity {
    /// The workout that got its activity. If it's gone after that, the user swiped it
    /// away, and it should stay away.
    private static var started: WorkoutActivity?

    /// Lights up the screen, or opens the Dynamic Island, with a sound or only a buzz. Returns whether
    /// there was an activity to do it.
    static func announceRestEnd(of workout: LiveWorkout, isSilent: Bool) async -> Bool {
        var state = workout.state
        state.isRestOver = true
        // These words only show on an Apple Watch.
        let body: LocalizedStringResource = state.rest?.next.map { "Next: \($0)" } ?? "Time for your next set"
        let alert = AlertConfiguration(
            title: "Rest is over", body: body,
            sound: .named(isSilent ? RestSound.silentFile : RestSound.overFile)
        )
        return await update(workout.activity, to: ActivityContent(state: state, staleDate: nil), alert: alert)
    }

    fileprivate static func show(_ workout: LiveWorkout?) async {
        // Also cleans up after a workout that ended while the app was being closed.
        await endAll(except: workout?.activity)
        guard let workout else { return started = nil }

        let rest = workout.state.rest
        // If the app is asleep when the rest is over, going stale makes iOS draw the
        // activity again, and then it leaves the rest out.
        let content = ActivityContent(state: workout.state, staleDate: rest?.isPaused == false ? rest?.end : nil)
        if await update(workout.activity, to: content) {
            started = workout.activity
        } else if started != workout.activity, !Task.isCancelled, ActivityAuthorizationInfo().areActivitiesEnabled {
            // The workout goes on without it, so a failure isn't worth interrupting for.
            if (try? Activity.request(attributes: workout.activity, content: content)) != nil {
                started = workout.activity
            }
        }
    }

    // An `Activity` can't be handed from the main actor to iOS's background work, so
    // these two look it up on the side where they use it.

    nonisolated private static var running: [Activity<WorkoutActivity>] {
        Activity<WorkoutActivity>.activities.filter { $0.activityState == .active || $0.activityState == .stale }
    }

    @concurrent private static func endAll(except kept: WorkoutActivity?) async {
        for activity in running where activity.attributes != kept {
            await activity.end(nil, dismissalPolicy: .immediate)
        }
    }

    /// Returns whether there was one to update.
    @concurrent private static func update(
        _ workout: WorkoutActivity, to content: ActivityContent<WorkoutActivity.ContentState>,
        alert: AlertConfiguration? = nil
    ) async -> Bool {
        guard let activity = running.first(where: { $0.attributes == workout }) else { return false }
        await activity.update(content, alertConfiguration: alert)
        return true
    }
}
