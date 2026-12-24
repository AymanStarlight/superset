//
//  SetOrder.swift
//  Superset
//
//  Which type a set can have depends on where it is (ADR 0004): warm-ups come
//  first, and a drop set needs a set above it.
//

extension Array where Element == SetKind {
    /// The first set can be a warm-up, and so can the one right after a run of warm-ups.
    nonisolated func canBeWarmup(at index: Int) -> Bool { prefix(index).allSatisfy { $0 == .warmup } }

    nonisolated func canBeDropSet(at index: Int) -> Bool { index > 0 }

    /// The same sets, with any type that isn't possible in its place back to normal.
    nonisolated var corrected: [SetKind] {
        reduce(into: []) { kinds, kind in
            let isPossible = switch kind {
            case .normal: true
            case .warmup: kinds.canBeWarmup(at: kinds.count)
            case .drop: kinds.canBeDropSet(at: kinds.count)
            }
            kinds.append(isPossible ? kind : .normal)
        }
    }
}
