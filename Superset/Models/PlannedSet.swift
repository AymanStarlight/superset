//
//  PlannedSet.swift
//  Superset
//
//  One set in a plan. Its numbers are only a target for the next session; what
//  was really lifted lives in history (ADR 0002).
//

import Foundation

/// A value, not a model: it belongs to one exercise in one plan and is saved inside it.
nonisolated struct PlannedSet: Codable, Hashable, Identifiable {
    var id = UUID()
    var kind: SetKind = .normal
    /// nil means "whatever I did last time".
    var weightKg: Double?
    var reps: Int?
}

extension WorkoutExercise {
    var setKinds: [SetKind] { sets.map(\.kind) }

    /// What each set starts with: its target, or else what was done last time.
    func startingSets(excluding session: Session? = nil) -> [PlannedSet] {
        let previous = exercise?.previousEntry(excluding: session)?.orderedSets ?? []
        return zip(sets, previous.matched(to: setKinds)).map { set, previous in
            var set = set
            set.weightKg = set.weightKg ?? previous?.weightKg
            set.reps = set.reps ?? previous?.reps
            return set
        }
    }

    /// Adds a working set. Without history to go by, it copies the last working set.
    func addSet() {
        let current = startingSets()
        let template = current.last { $0.kind == .normal } ?? current.last
        sets.append(PlannedSet())
        guard let new = startingSets().last else { return }
        if new.weightKg == nil { sets[sets.count - 1].weightKg = template?.weightKg }
        if new.reps == nil { sets[sets.count - 1].reps = template?.reps }
    }

    func updateSet(_ id: PlannedSet.ID, _ change: (inout PlannedSet) -> Void) {
        guard let index = sets.firstIndex(where: { $0.id == id }) else { return }
        change(&sets[index])
    }

    func setKind(_ kind: SetKind, of id: PlannedSet.ID) {
        rearrange { updateSet(id) { $0.kind = kind } }
    }

    func removeSet(_ id: PlannedSet.ID) {
        rearrange { sets.removeAll { $0.id == id } }
    }

    func reorderSets(_ ids: [PlannedSet.ID]) {
        rearrange { sets = ids.compactMap { id in sets.first { $0.id == id } } }
    }

    /// Last time's numbers are matched by type and position, so rearranging sets would
    /// give them different ones. The numbers on screen should only change when the user
    /// changes them, so any that would are kept as targets.
    private func rearrange(_ change: () -> Void) {
        let before = Dictionary(uniqueKeysWithValues: startingSets().map { ($0.id, $0) })
        change()
        for (index, kind) in setKinds.corrected.enumerated() { sets[index].kind = kind }

        for (index, after) in startingSets().enumerated() {
            guard let shown = before[after.id] else { continue }
            if after.weightKg != shown.weightKg { sets[index].weightKg = shown.weightKg }
            if after.reps != shown.reps { sets[index].reps = shown.reps }
        }
    }

    /// Back to last time's numbers.
    func clearTargets() {
        for index in sets.indices {
            sets[index].weightKg = nil
            sets[index].reps = nil
        }
    }
}
