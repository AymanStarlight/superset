//
//  SetMatching.swift
//  Superset
//
//  Pairs today's sets with last session's sets (ADR 0002, rule 2).
//  Matching is by kind, then occurrence: today's 2nd drop set compares with
//  last time's 2nd drop set, wherever either sits in the list. Adding,
//  deleting or reordering sets doesn't shift the comparison.
//

extension Array where Element == SetEntry {
    /// For each kind in `kinds`, the set in `self` with the same kind and
    /// occurrence, or `nil` if last session had fewer sets of that kind.
    /// `self` must be in order (e.g. `orderedSets`). The result has one
    /// element per kind, so it lines up index-for-index with `kinds`.
    ///
    /// `nonisolated` because `@Model` code (like `Session.start`) isn't on the
    /// main actor, and this is a pure function that's safe from anywhere.
    nonisolated func matched(to kinds: [SetKind]) -> [SetEntry?] {
        let byKind = Dictionary(grouping: self, by: \.kind)
        var seen: [SetKind: Int] = [:]

        return kinds.map { kind in
            let occurrence = seen[kind, default: 0]
            seen[kind] = occurrence + 1
            let candidates = byKind[kind] ?? []
            return occurrence < candidates.count ? candidates[occurrence] : nil
        }
    }
}
