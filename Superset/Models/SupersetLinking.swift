//
//  SupersetLinking.swift
//  Superset
//
//  Turns "are these two neighbours linked?" into the group numbers we store
//  (ADR 0004). Shared by plans and sessions.
//

import Foundation

nonisolated protocol SupersetMember: AnyObject {
    var supersetGroup: Int? { get set }
}

extension WorkoutExercise: SupersetMember {}
extension SessionExercise: SupersetMember {}

/// Call these on exercises in display order.
extension Array where Element: SupersetMember {
    /// Whether the exercise at `index` is a superset with the one after it.
    nonisolated func isLinked(after index: Int) -> Bool {
        guard index >= 0, index + 1 < count, let group = self[index].supersetGroup else { return false }
        return group == self[index + 1].supersetGroup
    }

    /// Links or unlinks two neighbours. The other links stay as they are, so
    /// linking next to a superset extends it, and unlinking splits it.
    nonisolated func toggleLink(after index: Int) {
        guard index >= 0, index + 1 < count else { return }
        var links = indices.map { isLinked(after: $0) }
        links[index].toggle()
        number(links)
    }

    /// Call after removing an exercise: one left alone is no longer in a superset.
    nonisolated func tidyGroups() {
        number(indices.map { isLinked(after: $0) })
    }

    /// Numbers every run of linked exercises again: 1, 2, 3…
    private nonisolated func number(_ links: [Bool]) {
        var group = 0
        for i in indices {
            let joinsPrevious = i > 0 && links[i - 1]
            if !joinsPrevious, links[i] { group += 1 }
            self[i].supersetGroup = joinsPrevious || links[i] ? group : nil
        }
    }
}
