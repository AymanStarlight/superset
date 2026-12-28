//
//  WeeklyEffort.swift
//  Superset
//
//  How much was done of a workout in each of the last weeks, as heights from 0 to 1. It
//  only compares a workout with itself.
//

import Foundation

nonisolated struct WeeklyEffort: Equatable {
    /// What one finished session adds up to, without its warm-ups.
    struct Amount: Equatable {
        var weightKg = 0.0
        var reps = 0
        var sets = 0
        /// Sets with a weight on them.
        var weighted = 0
    }

    /// Oldest first, the last one is this week. 0 is a week without this workout.
    let weeks: [Double]
    /// How high the last week with this workout got: what to beat this week. 0 when there's none.
    let goal: Double

    var thisWeek: Double { weeks.last ?? 0 }

    init(_ sessions: [(date: Date, amount: Amount)], weeks count: Int, now: Date = .now, calendar: Calendar = .current) {
        let start = calendar.dateInterval(of: .weekOfYear, for: now)?.start ?? now
        // Not by counting days: a week with a clock change isn't 7 × 24 hours.
        let starts = (0..<count).map { calendar.date(byAdding: .weekOfYear, value: $0 - count + 1, to: start) ?? start }
        var amounts = [Amount?](repeating: nil, count: count)
        for (date, amount) in sessions {
            guard let week = starts.lastIndex(where: { $0 <= date }) else { continue }
            var sum = amounts[week] ?? Amount()
            sum.weightKg += amount.weightKg
            sum.reps += amount.reps
            sum.sets += amount.sets
            sum.weighted += amount.weighted
            amounts[week] = sum
        }

        // Pull-ups don't weigh anything, so a workout with mostly those counts reps.
        let done = amounts.compactMap(\.self)
        let countsWeight = done.map(\.weighted).reduce(0, +) * 2 >= done.map(\.sets).reduce(0, +)
        let values = amounts.map { $0.map { countsWeight ? $0.weightKg : Double($0.reps) } }

        // Weeks differ by a few percent, which nobody would see in towers that start at zero.
        // So the lowest third is for everything far below the best week.
        let best = values.compactMap(\.self).max() ?? 0
        let base = min(values.dropLast().compactMap(\.self).min() ?? best, best * 0.7)
        weeks = values.map { value in
            guard let value else { return 0 }
            guard best > 0 else { return Self.low }
            guard value > base else { return max(Self.low * value / base, 0.05) }
            return Self.low + (1 - Self.low) * (value - base) / (best - base)
        }
        goal = weeks.dropLast().last { $0 > 0 } ?? 0
    }

    private static let low = 0.3

    /// Heights as they are, for previews.
    init(preview weeks: [Double]) {
        self.weeks = weeks
        goal = weeks.dropLast().last { $0 > 0 } ?? 0
    }
}

extension Session {
    var amount: WeeklyEffort.Amount {
        var amount = WeeklyEffort.Amount()
        for set in exercises.flatMap(\.sets) where set.isCompleted && set.kind != .warmup {
            let weight = set.weightKg ?? 0
            amount.sets += 1
            amount.reps += set.reps ?? 1
            amount.weightKg += weight * Double(set.reps ?? 1)
            if weight > 0 { amount.weighted += 1 }
        }
        return amount
    }
}

extension Workout {
    /// The session in progress doesn't count yet.
    func effort(weeks: Int, now: Date = .now, calendar: Calendar = .current) -> WeeklyEffort {
        // A week more than needed. Adding up older sessions would be work for nothing.
        let oldest = calendar.date(byAdding: .weekOfYear, value: -weeks, to: now) ?? now
        let recent = sessions.filter { !$0.isActive && $0.startedAt >= oldest }
        return WeeklyEffort(recent.map { ($0.startedAt, $0.amount) }, weeks: weeks, now: now, calendar: calendar)
    }
}
