//
//  WorkoutOrder.swift
//  Superset
//
//  The order of the workouts on the home screen.
//

import Foundation
import SwiftData

extension Workout {
    /// Workouts from before they could be moved all have the same place: newest first.
    static var homeOrder: [SortDescriptor<Workout>] {
        [SortDescriptor(\.order), SortDescriptor(\.createdAt, order: .reverse)]
    }

    /// Puts a new workout before all others, without having to renumber them.
    func moveToFront(in context: ModelContext) {
        var first = FetchDescriptor<Workout>(sortBy: Self.homeOrder)
        first.fetchLimit = 1
        guard let first = try? context.fetch(first).first, first !== self else { return }
        order = first.order - 1
    }

    static func setOrder(_ workouts: [Workout]) {
        for (index, workout) in workouts.enumerated() { workout.order = index }
    }
}
