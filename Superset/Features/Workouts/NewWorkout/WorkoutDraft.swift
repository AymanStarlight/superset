//
//  WorkoutDraft.swift
//  Superset
//
//  The workout being made, shared by all steps. Nothing reaches the database until the
//  last one, so closing the sheet halfway leaves nothing behind.
//

import Foundation
import SwiftData

@Observable
final class WorkoutDraft {
    /// The steps after the first one, choosing what it's for.
    enum Step: Hashable { case muscles, name, schedule }
    enum ScheduleKind: CaseIterable { case weekdays, interval }

    /// The pages on top of the first.
    var path: [Step] = []

    var kind = WorkoutKind.custom
    /// Ticked in the settings of an existing workout, in the order of the list.
    var targetKinds: [WorkoutKind] = []
    /// Only for a custom workout.
    var muscles: Set<MuscleGroup> = []
    /// nil until the name is changed by hand. That one then stays, whatever else changes.
    private var ownName: String?

    var scheduleKind = ScheduleKind.weekdays
    var weekdays: Set<Int> = []
    var interval = 3

    init() {}

    /// Starts with what the workout has now, to change it.
    init(editing workout: Workout) {
        targetKinds = workout.targetKinds
        name = workout.name
        switch workout.schedule {
        case .weekdays(let days): weekdays = days
        case .every(let days):
            scheduleKind = .interval
            interval = days
        case nil: break
        }
    }

    var name: String {
        get { ownName ?? suggestedName }
        set { ownName = newValue == suggestedName ? nil : newValue }
    }

    var targets: [MuscleGroup] { kind == .custom ? orderedMuscles : kind.targets }

    /// nil when no weekday was picked: a schedule isn't required.
    var schedule: Schedule? {
        switch scheduleKind {
        case .weekdays: weekdays.isEmpty ? nil : .weekdays(weekdays)
        case .interval: .every(days: interval)
        }
    }

    private var orderedMuscles: [MuscleGroup] { MuscleGroup.allCases.filter(muscles.contains) }

    /// Empty when there's nothing sensible to suggest.
    var suggestedName: String {
        guard kind == .custom else { return kind.name }
        let names = orderedMuscles.map(\.name)
        // More than that isn't a name any more.
        guard let last = names.last, names.count <= 3 else { return "" }
        return names.count == 1 ? last : "\(names.dropLast().joined(separator: ", ")) & \(last)"
    }

    // MARK: - Steps

    private var steps: [Step] { kind == .custom ? [.muscles, .name, .schedule] : [.name, .schedule] }

    /// How far along, for the bar at the top. The first page counts too.
    var progress: Double { Double(path.count + 1) / Double(steps.count + 1) }

    func goOn() {
        guard path.count < steps.count else { return }
        path.append(steps[path.count])
    }

    /// `folder` is where it goes; nil for the home screen.
    @discardableResult
    func save(to folder: WorkoutFolder? = nil, in context: ModelContext, at date: Date = .now) -> Workout {
        let workout = Workout(name: name.trimmed, createdAt: date)
        if kind == .custom { workout.targets = targets } else { workout.targetKinds = [kind] }
        workout.schedule = schedule
        context.insert(workout)
        workout.moveToFront(of: folder, in: context)
        return workout
    }
}
