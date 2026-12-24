//
//  ReorderDrag.swift
//  Superset
//
//  The math of dragging a row to a new place. Rows keep their real order while
//  the finger is down and only get shifted, so the gesture is never interrupted.
//

import Foundation

struct ReorderDrag<ID: Hashable> {
    let id: ID
    /// How far the finger has moved the row.
    var translation: CGFloat = 0

    private let ids: [ID]
    private let heights: [CGFloat]
    private let from: Int
    /// The places it may land in.
    private var places: [Int] = []

    /// `isAllowed` gets the order a drop would give. Where it says no, the row can't land.
    init?(id: ID, ids: [ID], heights: [CGFloat], isAllowed: ([ID]) -> Bool = { _ in true }) {
        guard ids.count == heights.count, let from = ids.firstIndex(of: id) else { return nil }
        self.id = id
        self.ids = ids
        self.heights = heights
        self.from = from
        places = ids.indices.filter { $0 == from || isAllowed(order(at: $0)) }
    }

    var height: CGFloat { heights[from] }

    /// Where the row would land now: the place whose top is nearest to its own.
    var destination: Int {
        let top = startTop + translation
        return places.min { abs(self.top(at: $0) - top) < abs(self.top(at: $1) - top) } ?? from
    }

    /// Top of the open slot, measured from the top of the list.
    var slotTop: CGFloat { top(at: destination) }

    /// The translation that puts the row exactly in the slot.
    var settledTranslation: CGFloat { slotTop - startTop }

    /// The order if the row were dropped now.
    var order: [ID] { order(at: destination) }

    private func order(at place: Int) -> [ID] {
        var order = ids
        order.remove(at: from)
        order.insert(id, at: place)
        return order
    }

    /// How far another row moves aside.
    func shift(of other: ID) -> CGFloat {
        guard let index = ids.firstIndex(of: other), index != from else { return 0 }
        if index < from, index >= destination { return height }
        if index > from, index <= destination { return -height }
        return 0
    }

    private var startTop: CGFloat { heights[..<from].reduce(0, +) }

    private func top(at place: Int) -> CGFloat {
        var others = heights
        others.remove(at: from)
        return others[..<place].reduce(0, +)
    }
}
