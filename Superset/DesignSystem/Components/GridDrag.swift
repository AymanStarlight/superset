//
//  GridDrag.swift
//  Superset
//
//  The math of dragging a card to a new place in a grid. As in `ReorderDrag`, cards keep
//  their real order while the finger is down and only get shifted.
//

import CoreGraphics

/// Where the cells of a grid are. They're all the same size.
nonisolated struct GridCells: Equatable {
    let columns: Int
    let gap: CGFloat
    let size: CGSize

    /// `aspect` is a cell's width divided by its height.
    init(columns: Int, gap: CGFloat, aspect: CGFloat, width: CGFloat) {
        self.columns = columns
        self.gap = gap
        let cellWidth = max((width - gap * CGFloat(columns - 1)) / CGFloat(columns), 0)
        size = CGSize(width: cellWidth, height: cellWidth / aspect)
    }

    func origin(of place: Int) -> CGPoint {
        CGPoint(
            x: CGFloat(place % columns) * (size.width + gap),
            y: CGFloat(place / columns) * (size.height + gap)
        )
    }

    func height(for count: Int) -> CGFloat {
        count == 0 ? 0 : origin(of: count - 1).y + size.height
    }
}

struct GridDrag<ID: Hashable> {
    let id: ID
    /// How far the finger has moved the card.
    var translation: CGSize = .zero
    /// The finger is on something outside the grid, like the trash. Then nothing moves aside.
    var isOutside = false

    private let ids: [ID]
    private let from: Int
    private let cells: GridCells

    init?(id: ID, ids: [ID], cells: GridCells) {
        guard let from = ids.firstIndex(of: id) else { return nil }
        self.id = id
        self.ids = ids
        self.from = from
        self.cells = cells
    }

    /// Where the card would land now: the place nearest to its own.
    var destination: Int {
        if isOutside { return from }
        let start = cells.origin(of: from)
        let card = CGPoint(x: start.x + translation.width, y: start.y + translation.height)
        func distance(to place: Int) -> CGFloat {
            let origin = cells.origin(of: place)
            return hypot(origin.x - card.x, origin.y - card.y)
        }
        // The last row may have an empty spot at the end. There, it's the last card.
        let spots = (ids.count + cells.columns - 1) / cells.columns * cells.columns
        let nearest = (0..<spots).min { distance(to: $0) < distance(to: $1) } ?? from
        return min(nearest, ids.count - 1)
    }

    /// The order if the card were dropped now.
    var order: [ID] {
        var order = ids
        order.remove(at: from)
        order.insert(id, at: destination)
        return order
    }

    /// How far another card moves aside.
    func shift(of other: ID) -> CGSize {
        guard other != id, let old = ids.firstIndex(of: other), let new = order.firstIndex(of: other) else { return .zero }
        return distance(from: old, to: new)
    }

    /// The translation that puts the card exactly in its new place.
    var settledTranslation: CGSize { distance(from: from, to: destination) }

    private func distance(from old: Int, to new: Int) -> CGSize {
        let (old, new) = (cells.origin(of: old), cells.origin(of: new))
        return CGSize(width: new.x - old.x, height: new.y - old.y)
    }
}
