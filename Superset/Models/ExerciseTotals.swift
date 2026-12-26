//
//  ExerciseTotals.swift
//  Superset
//
//  Everything ever done of one exercise, added up.
//

import Foundation

struct ExerciseTotals: Equatable {
    var timesLogged = 0
    var weightKg = 0.0
    var sets = 0
    var reps = 0
}

extension Exercise {
    /// Checked sets from finished workouts. The one in progress can still change.
    var totals: ExerciseTotals {
        var totals = ExerciseTotals()
        for entry in sessionEntries where entry.session?.endedAt != nil {
            let done = entry.sets.filter(\.isCompleted)
            guard !done.isEmpty else { continue }
            totals.timesLogged += 1
            totals.sets += done.count
            for set in done {
                totals.reps += set.reps ?? 0
                totals.weightKg += (set.weightKg ?? 0) * Double(set.reps ?? 0)
            }
        }
        return totals
    }
}
