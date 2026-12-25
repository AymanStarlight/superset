//
//  WorkoutActivity.swift
//  Superset
//
//  What the outside of the app shows of a running workout: the bar on the home screen
//  and the Live Activity. The Live Activity is drawn by the widget extension, a program
//  of its own that can't read our database, so this file is in both targets and holds
//  plain copies instead of the models.
//

import ActivityKit
import Foundation

nonisolated struct WorkoutActivity: ActivityAttributes, Hashable {
    // Fixed for as long as the workout runs.
    let title: String
    let startedAt: Date

    /// What changes along the way.
    struct ContentState: Codable, Hashable {
        var doneExercises: Int
        var exercises: Int
        /// The exercise that's open. nil on the list.
        var open: OpenExercise?
        /// nil when there's no rest going on.
        var rest: Rest?
        /// The rest above has just ended, and nobody has been in the app since.
        var isRestOver = false

        /// What's counted: the sets of the open exercise, or else the exercises.
        var done: Int { open?.doneSets ?? doneExercises }
        var total: Int { open?.sets ?? exercises }
        /// From 0 to 1.
        var progress: Double { total == 0 ? 0 : Double(done) / Double(total) }
    }

    struct OpenExercise: Codable, Hashable {
        let name: String
        let doneSets: Int
        let sets: Int
    }

    /// Dates instead of a running count: iOS moves the timer itself while the app sleeps.
    struct Rest: Codable, Hashable {
        let start: Date
        let duration: TimeInterval
        let pausedAt: Date?
        /// The exercise to go on with.
        let next: String?
        var countsDown = true

        var end: Date { start.addingTimeInterval(duration) }
        var isPaused: Bool { pausedAt != nil }

        /// Seconds since it began, without the pauses. nil once it's over.
        func elapsed(at date: Date) -> TimeInterval? {
            let elapsed = max(0, (pausedAt ?? date).timeIntervalSince(start))
            return elapsed < duration ? elapsed : nil
        }
    }

    /// Opens the workout when the Live Activity is tapped. Only our own widgets use it,
    /// so it doesn't have to be registered with iOS.
    static let url = URL(string: "superset://workout")!
}
