//
//  RestTimer.swift
//  Superset
//
//  The rest between two sets. Stored on the session as dates instead of a running
//  count, so it carries on while the sheet, or the whole app, is closed.
//

import Foundation

extension Session {
    /// One minute for now; a setting comes later.
    nonisolated static let restDuration: TimeInterval = 60

    var isRestPaused: Bool { restPausedAt != nil }

    /// Seconds since the rest began, without the pauses. nil when you're not resting.
    func restElapsed(at date: Date = .now) -> TimeInterval? {
        guard let restStartedAt else { return nil }
        let elapsed = max(0, (restPausedAt ?? date).timeIntervalSince(restStartedAt))
        return elapsed < Self.restDuration ? elapsed : nil
    }

    /// When the rest will be over. nil when you're not resting, or while it's paused.
    var restEnd: Date? {
        isRestPaused ? nil : restStartedAt?.addingTimeInterval(Self.restDuration)
    }

    func startRest(at date: Date = .now) {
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
    func updateRest(after completed: Bool, _ set: SetEntry, wasLatest: Bool, at date: Date = .now) {
        let isMidRound = linkedExercise(after: set).map { $0.order > set.sessionExercise?.order ?? 0 } ?? false
        if completed, !isMidRound, upNext() != nil {
            startRest(at: date)
        } else if completed || wasLatest {
            stopRest()
        }
    }
}
