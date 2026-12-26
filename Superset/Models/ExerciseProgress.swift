//
//  ExerciseProgress.swift
//  Superset
//
//  The best of every day an exercise was done, for its chart. Only ticked sets of finished
//  workouts count, and warm-ups don't.
//

import Foundation

nonisolated enum ProgressMetric: String, CaseIterable {
    case heaviest, oneRepMax
    /// For exercises without weight, where the other two say nothing.
    case mostReps

    /// The ones to choose from. Most reps isn't: it takes over by itself.
    static let choices: [ProgressMetric] = [.heaviest, .oneRepMax]

    var name: String {
        switch self {
        case .heaviest: "Heaviest weight"
        case .oneRepMax: "1 Rep Max"
        case .mostReps: "Most reps"
        }
    }

    /// nil when the set can't say anything about it.
    func value(weightKg: Double?, reps: Int?) -> Double? {
        let weight = weightKg ?? 0
        return switch self {
        case .heaviest: weight > 0 && reps != 0 ? weight : nil
        case .oneRepMax:
            if let reps, reps > 0, weight > 0 { Self.oneRepMax(weight, reps: reps) } else { nil }
        case .mostReps: reps.flatMap { $0 > 0 ? Double($0) : nil }
        }
    }

    /// Epley's formula, the usual estimate. One rep needs no estimating.
    static func oneRepMax(_ weightKg: Double, reps: Int) -> Double {
        reps == 1 ? weightKg : weightKg * (1 + Double(reps) / 30)
    }
}

/// The best set of one day.
nonisolated struct ProgressPoint: Identifiable, Equatable {
    /// Midnight, so there's one a day.
    let day: Date
    let date: Date
    /// Kilograms, or a number of reps.
    let value: Double
    let reps: Int?

    var id: Date { day }
}

extension Exercise {
    private var countedSets: [(set: SetEntry, start: Date)] {
        sessionEntries.flatMap { entry -> [(set: SetEntry, start: Date)] in
            guard let session = entry.session, session.endedAt != nil else { return [] }
            return entry.sets.filter { $0.isCompleted && $0.kind != .warmup }.map { ($0, session.startedAt) }
        }
    }

    /// Also when nothing was logged yet: most exercises have weight.
    var isLoggedWithWeight: Bool {
        let sets = countedSets
        return sets.isEmpty || sets.contains { ($0.set.weightKg ?? 0) > 0 }
    }

    /// Oldest first. A workout past midnight belongs to the day it started on.
    func progress(_ metric: ProgressMetric, calendar: Calendar = .current) -> [ProgressPoint] {
        let points = countedSets.compactMap { set, start -> ProgressPoint? in
            guard let value = metric.value(weightKg: set.weightKg, reps: set.reps) else { return nil }
            return ProgressPoint(
                day: calendar.startOfDay(for: start), date: set.completedAt ?? start, value: value, reps: set.reps
            )
        }
        return Dictionary(grouping: points, by: \.day).values
            // The same weight for more reps is better. After that, the first one that day.
            .compactMap { day in day.max { ($0.value, $0.reps ?? 0, $1.date) < ($1.value, $1.reps ?? 0, $0.date) } }
            .sorted { $0.day < $1.day }
    }
}

nonisolated enum ProgressRange: String, CaseIterable {
    case month, threeMonths, year, all

    var name: String {
        switch self {
        case .month: "1 month"
        case .threeMonths: "3 months"
        case .year: "1 year"
        case .all: "All time"
        }
    }

    /// The first moment on the chart; the last is now. Everything goes back at least a week,
    /// so a first log from today still has a line to be on.
    func start(first: Date?, now: Date, calendar: Calendar = .current) -> Date {
        let start = switch self {
        case .month: calendar.date(byAdding: .month, value: -1, to: now)
        case .threeMonths: calendar.date(byAdding: .month, value: -3, to: now)
        case .year: calendar.date(byAdding: .year, value: -1, to: now)
        case .all: first
        }
        let weekAgo = now.addingTimeInterval(-7 * 86_400)
        return min(start ?? weekAgo, weekAgo)
    }
}

/// The five lines behind a chart: round numbers, with everything between them.
nonisolated enum ProgressScale {
    static func lines(for values: [Double], smallestStep: Double) -> [Double] {
        // Only one line, in the middle, while there's nothing to show.
        guard let low = values.min(), let high = values.max() else { return [5] }
        var size = 1.0
        while true {
            for step in [size, size * 2, size * 5] where step >= smallestStep {
                // Around the middle, but never below zero.
                let first = max(0, ((low + high) / 2 / step).rounded() - 2) * step
                if first <= low, first + 4 * step >= high { return (0...4).map { first + Double($0) * step } }
            }
            size *= 10
        }
    }
}
