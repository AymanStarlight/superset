//
//  RestTimer.swift
//  Superset
//
//  The rest between two sets. Stored on the session as dates instead of a running
//  count, so it carries on while the sheet, or the whole app, is closed. How long it
//  takes can be set for the app, a workout and an exercise (ADR 0013).
//

import Foundation

/// The rest timer in the app's settings.
nonisolated struct RestSetting: Equatable {
    var isOn = true
    var seconds = 60
    var countsDown = true

    /// The lengths to choose from: 0:15 to 10:00.
    static let lengths = Array(stride(from: 15, through: 600, by: 15))

    /// "1:30"
    static func text(_ seconds: Int) -> String {
        Duration.seconds(seconds).formatted(.time(pattern: .minuteSecond))
    }

    var summary: String { isOn ? Self.summary(seconds) : "Off" }

    static func summary(_ seconds: Int) -> String { "Rest \(text(seconds)) min between sets" }

    /// What the timer says, in whole seconds. Counting down it starts at the full length.
    static func shownSeconds(elapsed: TimeInterval, of length: TimeInterval, countsDown: Bool) -> TimeInterval {
        // The clock ticks once a second, and may be a hair early.
        let passed = (elapsed + 0.01).rounded(.down)
        return countsDown ? max(0, length - passed) : passed
    }
}

extension Session {
    /// The rest after a set of this exercise. Its own length goes first, then the workout's,
    /// then the app's. nil when the timer is off; a length of its own still counts then.
    func restSeconds(after entry: SessionExercise?, setting: RestSetting) -> Int? {
        entry?.restSeconds ?? workout?.restSeconds ?? (setting.isOn ? setting.seconds : nil)
    }

    /// Answers whether an exercise gets a rest of its own. nil means it goes along with the
    /// workout or the app. Also kept in the plan, so it's only asked once, and used for
    /// the rest going on right now.
    func chooseRest(_ seconds: Int?, for entry: SessionExercise) {
        entry.restSeconds = seconds
        entry.isRestChosen = true
        if let workout, let planned = pairs(with: workout).first(where: { $0.entry === entry })?.planned {
            planned.restSeconds = seconds
            planned.isRestChosen = true
        }
        if let seconds, restStartedAt != nil, lastWorkedOn === entry { restLength = TimeInterval(seconds) }
    }

    var isRestPaused: Bool { restPausedAt != nil }

    /// Seconds since the rest began, without the pauses. nil when you're not resting.
    func restElapsed(at date: Date = .now) -> TimeInterval? {
        guard let restStartedAt else { return nil }
        let elapsed = max(0, (restPausedAt ?? date).timeIntervalSince(restStartedAt))
        return elapsed < restLength ? elapsed : nil
    }

    /// When the rest will be over. nil when you're not resting, or while it's paused.
    var restEnd: Date? {
        isRestPaused ? nil : restStartedAt?.addingTimeInterval(restLength)
    }

    func startRest(at date: Date = .now, seconds: Int = RestSetting().seconds) {
        restLength = TimeInterval(seconds)
        restStartedAt = date
        restPausedAt = nil
    }

    func stopRest() {
        restStartedAt = nil
        restPausedAt = nil
    }

    /// Continuing moves the start forward by the length of the pause.
    func toggleRestPause(at date: Date = .now) {
        guard let restStartedAt else { return }
        if let restPausedAt {
            self.restStartedAt = restStartedAt.addingTimeInterval(date.timeIntervalSince(restPausedAt))
            self.restPausedAt = nil
        } else {
            restPausedAt = date
        }
    }

    /// Checking off a set starts the rest, unless it was the very last one. In a
    /// superset the rest comes once per round, when it goes back to the start.
    /// Unchecking the set you just did takes its rest back.
    func updateRest(after completed: Bool, _ set: SetEntry, wasLatest: Bool, at date: Date = .now, setting: RestSetting) {
        let isMidRound = linkedExercise(after: set).map { $0.order > set.sessionExercise?.order ?? 0 } ?? false
        if completed, !isMidRound, upNext() != nil,
           let seconds = restSeconds(after: set.sessionExercise, setting: setting) {
            startRest(at: date, seconds: seconds)
        } else if completed || wasLatest {
            stopRest()
        }
    }
}
