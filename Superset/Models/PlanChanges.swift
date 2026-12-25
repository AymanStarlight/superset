//
//  PlanChanges.swift
//  Superset
//
//  What changed between the plan and the workout you did, and how to write that back
//  (ADR 0002, rule 4). Only structure counts: numbers live in history, and a set or
//  exercise you skipped is still part of the workout.
//

import Foundation
import SwiftData

enum PlanChange: Hashable {
    case added(String)
    case removed(String)
    /// More sets than planned, or fewer when negative.
    case setCount(Int, of: String)
    /// As many sets, but other types or in another order.
    case setTypes(of: String)
    case order
    case supersets

    var text: String {
        switch self {
        case .added(let name): "Added \(name)"
        case .removed(let name): "Removed \(name)"
        case .setCount(let count, let name):
            "\(abs(count)) \(count > 0 ? "more" : "fewer") \(abs(count) == 1 ? "set" : "sets") of \(name)"
        case .setTypes(let name): "Other set types in \(name)"
        case .order: "New exercise order"
        case .supersets: "Changed supersets"
        }
    }
}

extension Array where Element == PlanChange {
    /// "Added Dips · New exercise order · 2 more changes"
    var summary: String {
        // "1 more change" would take the room of the change itself.
        let shown = count > 4 ? 3 : count
        var parts = prefix(shown).map(\.text)
        if count > shown { parts.append("\(count - shown) more changes") }
        return parts.joined(separator: " · ")
    }
}

extension Session {
    /// Empty when the plan already looks like this session, or there is no plan.
    var planChanges: [PlanChange] {
        // A plan without exercises is no use, so emptying a session isn't offered.
        guard let workout, !exercises.isEmpty else { return [] }
        let pairs = pairs(with: workout)
        let kept = pairs.compactMap { pair in pair.planned.map { (entry: pair.entry, planned: $0) } }
        var changes: [PlanChange] = []

        for pair in pairs where pair.planned == nil { changes.append(.added(pair.entry.exercise?.name ?? "")) }
        for row in workout.orderedExercises where !kept.contains(where: { $0.planned === row }) {
            changes.append(.removed(row.exercise?.name ?? ""))
        }
        for (entry, planned) in kept {
            let name = entry.exercise?.name ?? ""
            let kinds = entry.orderedSets.map(\.kind)
            if kinds.count != planned.sets.count {
                changes.append(.setCount(kinds.count - planned.sets.count, of: name))
            } else if kinds != planned.setKinds {
                changes.append(.setTypes(of: name))
            }
        }
        let places = kept.map(\.planned.order)
        if places != places.sorted() { changes.append(.order) }
        if Self.partners(kept.map(\.entry.supersetGroup)) != Self.partners(kept.map(\.planned.supersetGroup)) {
            changes.append(.supersets)
        }
        return changes
    }

    /// Makes the plan look like this session. Exercises it already had keep their row,
    /// and with it the targets of sets that are still there.
    func updatePlan() {
        guard let workout, !exercises.isEmpty else { return }
        let pairs = pairs(with: workout)

        for row in workout.orderedExercises where !pairs.contains(where: { $0.planned === row }) { workout.remove(row) }
        for (index, pair) in pairs.enumerated() {
            guard let exercise = pair.entry.exercise else { continue }
            let kinds = pair.entry.orderedSets.map(\.kind)
            let row: WorkoutExercise
            if let planned = pair.planned {
                row = planned
                row.setKinds(kinds)
            } else {
                row = WorkoutExercise(order: index, exercise: exercise, plannedSets: kinds)
                modelContext?.insert(row)
                row.workout = workout
                row.restSeconds = pair.entry.restSeconds
                row.isRestChosen = pair.entry.isRestChosen
            }
            row.order = index
            row.supersetGroup = pair.entry.supersetGroup
        }
    }

    /// Each exercise of the session with its row in the plan. An exercise that's in
    /// there twice is paired one by one.
    func pairs(with workout: Workout) -> [(entry: SessionExercise, planned: WorkoutExercise?)] {
        var left = workout.orderedExercises
        return orderedExercises.filter { $0.exercise != nil }.map { entry in
            let match = left.firstIndex { $0.exercise === entry.exercise }
            return (entry, match.map { left.remove(at: $0) })
        }
    }

    /// For each exercise, the first one it shares a superset with. Group numbers can't be
    /// compared directly: adding a superset above renumbers the ones below.
    private static func partners(_ groups: [Int?]) -> [Int?] {
        groups.map { group in
            guard let group, groups.count(where: { $0 == group }) > 1 else { return nil }
            return groups.firstIndex(of: group)
        }
    }
}

private extension WorkoutExercise {
    /// Sets are matched by type, like last time's numbers (`SetMatching`).
    func setKinds(_ kinds: [SetKind]) {
        guard kinds != setKinds else { return }
        var left = sets
        sets = kinds.map { kind in
            guard let match = left.firstIndex(where: { $0.kind == kind }) else { return PlannedSet(kind: kind) }
            return left.remove(at: match)
        }
    }
}
