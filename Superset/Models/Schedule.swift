//
//  Schedule.swift
//  Superset
//
//  How often a workout comes back, and what follows from that: when it's up next, how
//  much of the cooldown is left, and the streak. All worked out from history, never
//  stored, so it can't drift apart from what was really done (ADR 0012).
//

import Foundation

nonisolated enum Schedule: Equatable {
    /// `Calendar`'s numbers: 1 is Sunday, 7 is Saturday. Never empty.
    case weekdays(Set<Int>)
    /// From one workout to the next. 1 is every day.
    case every(days: Int)

    /// What can be picked for `every`: up to three months.
    static let intervals = 1...90

    /// The first turn after `date`, as the start of that day.
    func turn(after date: Date, in calendar: Calendar = .current) -> Date {
        let day = calendar.startOfDay(for: date)
        func later(_ days: Int) -> Date { calendar.date(byAdding: .day, value: days, to: day) ?? day }

        switch self {
        case .every(let days): return later(max(1, days))
        case .weekdays(let weekdays):
            return (1...7).map(later).first { weekdays.contains(calendar.component(.weekday, from: $0)) } ?? later(7)
        }
    }

    /// Short enough for a workout's card.
    func text(in calendar: Calendar = .current) -> String {
        switch self {
        case .every(1): "Every day"
        case .every(7): "Once a week"
        case .every(let days): days.isMultiple(of: 7) ? "Every \(days / 7) weeks" : "Every \(days) days"
        case .weekdays(let days) where days.count == 7: "Every day"
        case .weekdays([2, 3, 4, 5, 6]): "Weekdays"
        case .weekdays([1, 7]): "Weekends"
        case .weekdays(let days) where days.count > 3: "\(days.count) days a week"
        case .weekdays(let days) where days.count == 1: calendar.weekdaySymbols[days.first! - 1] + "s"
        case .weekdays(let days):
            Self.week(in: calendar).filter(days.contains).map { calendar.shortWeekdaySymbols[$0 - 1] }
                .joined(separator: ", ")
        }
    }

    /// Follows "Repeats ": the same as on the card, but as part of a sentence.
    func phrase(in calendar: Calendar = .current) -> String {
        let text = text(in: calendar)
        return switch self {
        // Names of days keep their capital.
        case .weekdays(let days) where days.count <= 3 && days != [1, 7]: "on \(text)"
        case .weekdays([2, 3, 4, 5, 6]), .weekdays([1, 7]): "on \(text.lowercased())"
        default: text.lowercased()
        }
    }

    /// The seven days in the order this calendar shows them: some weeks start on Sunday.
    static func week(in calendar: Calendar = .current) -> [Int] {
        (0..<7).map { (calendar.firstWeekday - 1 + $0) % 7 + 1 }
    }
}

/// How a workout with a schedule is going.
nonisolated struct Rhythm: Equatable {
    /// How many turns in a row were done.
    let streak: Int
    /// 1 right after the workout, 0 once it's time again.
    let cooldown: Double
    /// The day it's up next. In the past when it's late.
    let nextTurn: Date
    let isUp: Bool

    /// `done` is when it was done, in any order. `created` only matters before the first time.
    init(_ schedule: Schedule, done: [Date], created: Date, now: Date = .now, calendar: Calendar = .current) {
        let today = calendar.startOfDay(for: now)
        // Twice on one day is still one turn.
        let days = Set(done.map(calendar.startOfDay)).sorted(by: >)

        guard let last = days.first, let lastTime = done.max() else {
            streak = 0
            cooldown = 0
            // The day it was made can already be its first turn.
            let dayBefore = calendar.date(byAdding: .day, value: -1, to: calendar.startOfDay(for: created)) ?? created
            nextTurn = switch schedule {
            case .every: calendar.startOfDay(for: created)
            case .weekdays: schedule.turn(after: dayBefore, in: calendar)
            }
            isUp = nextTurn <= today
            return
        }

        // Late is fine. It counts as skipped once the turn after that has come.
        func isInTime(_ day: Date, after previous: Date) -> Bool {
            day < schedule.turn(after: schedule.turn(after: previous, in: calendar), in: calendar)
        }
        if isInTime(today, after: last) {
            streak = 1 + zip(days, days.dropFirst()).prefix { isInTime($0, after: $1) }.count
        } else {
            streak = 0
        }

        nextTurn = schedule.turn(after: last, in: calendar)
        isUp = nextTurn <= today
        let left = nextTurn.timeIntervalSince(now) / nextTurn.timeIntervalSince(lastTime)
        cooldown = min(max(left, 0), 1)
    }
}

extension Workout {
    var schedule: Schedule? {
        get {
            if !scheduledWeekdays.isEmpty { return .weekdays(Set(scheduledWeekdays)) }
            return scheduledInterval.map { .every(days: $0) }
        }
        set {
            scheduledWeekdays = []
            scheduledInterval = nil
            switch newValue {
            case .weekdays(let days): scheduledWeekdays = days.sorted()
            case .every(let days): scheduledInterval = days
            case nil: break
            }
        }
    }

    /// nil without a schedule: then there's nothing to be on time for.
    func rhythm(now: Date = .now) -> Rhythm? {
        schedule.map {
            Rhythm($0, done: sessions.filter { !$0.isActive }.map(\.startedAt), created: createdAt, now: now)
        }
    }
}
