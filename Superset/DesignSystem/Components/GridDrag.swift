//
//  GridDrag.swift
//  Superset
//
//  The math of dragging a card to a new place in a grid. As in `ReorderDrag`, cards keep
//  their real order while the finger is down and only get shifted.
//

import CoreGraphics

/// How much room a card takes.
nonisolated enum GridSpan: Equatable {
    /// One cell.
    case cell
    /// A row of its own.
    case row(height: CGFloat)
}

/// Where the cards of a grid are.
nonisolated struct GridCells: Equatable {
    let columns: Int
    let gap: CGFloat
    /// Of one cell.
    let size: CGSize

    /// `aspect` is a cell's width divided by its height.
    init(columns: Int, gap: CGFloat, aspect: CGFloat, width: CGFloat) {
        self.columns = columns
        self.gap = gap
        let cellWidth = max((width - gap * CGFloat(columns - 1)) / CGFloat(columns), 0)
        size = CGSize(width: cellWidth, height: cellWidth / aspect)
    }

    private var width: CGFloat { size.width * CGFloat(columns) + gap * CGFloat(columns - 1) }

    /// In reading order. A card that needs a whole row starts a new one, and may leave a spot
    /// empty before it: filling that with a later card would mix up the order.
    func frames(for spans: [GridSpan]) -> [CGRect] {
        var frames: [CGRect] = []
        var column = 0
        var y: CGFloat = 0
        for span in spans {
            switch span {
            case .cell:
                frames.append(CGRect(origin: CGPoint(x: CGFloat(column) * (size.width + gap), y: y), size: size))
                column += 1
                if column == columns { (column, y) = (0, y + size.height + gap) }
            case .row(let height):
                if column > 0 { (column, y) = (0, y + size.height + gap) }
                frames.append(CGRect(x: 0, y: y, width: width, height: height))
                y += height + gap
            }
        }
        return frames
    }

    /// The empty spots, each with the index of the card that comes after it.
    func emptySpots(in spans: [GridSpan], frames: [CGRect]) -> [(frame: CGRect, next: Int)] {
        spans.indices.compactMap { index in
            guard spans[index] == .cell, frames[index].maxX < width - 1 else { return nil }
            let next = index + 1
            guard next == spans.count || spans[next] != .cell else { return nil }
            return (frames[index].offsetBy(dx: size.width + gap, dy: 0), next)
        }
    }
}

struct GridDrag<ID: Hashable> {
    /// What the card is held over.
    enum Hover: Equatable {
        /// A place of its own.
        case place(Int)
        /// Lying on another card, which has this place now.
        case onto(ID, place: Int)
    }

    let id: ID
    /// How far the finger has moved the card.
    var translation: CGSize = .zero
    /// The finger is on something outside the grid, like the trash. Then nothing moves aside.
    var isOutside = false

    /// Where the card would land now. The others have made room for it.
    private var place: Int
    /// The card it would be combined with.
    private(set) var target: ID?

    private let ids: [ID]
    private let from: Int
    private let cells: GridCells
    private let spans: [ID: GridSpan]
    /// Where every card really is.
    private let frames: [CGRect]

    /// A card without a span takes one cell.
    init?(id: ID, ids: [ID], spans: [ID: GridSpan] = [:], cells: GridCells) {
        guard let from = ids.firstIndex(of: id) else { return nil }
        self.spans = spans
        frames = cells.frames(for: ids.map { spans[$0] ?? .cell })
        self.id = id
        self.ids = ids
        self.from = from
        self.cells = cells
        place = from
    }

    var destination: Int { isOutside ? from : place }

    /// What's under the card right now. `follow` acts on it.
    ///
    /// A card can go onto another one or push it aside, so where it lies has to say which.
    /// From the moment it's halfway, it's on it; a bit past the middle, it pushes.
    func hover(canCombine: (ID) -> Bool) -> Hover {
        let card = frames[from].offsetBy(dx: translation.width, dy: translation.height).center
        let order = order
        let orderSpans = order.map(span)
        let places = cells.frames(for: orderSpans)
        // Cards of different sizes shift each other's middle when they trade places. Leaving
        // takes a bit more then, or they'd go back and forth under a finger that holds still.
        let isMixed = Set(orderSpans.map { $0 == .cell }).count > 1
        func distance(to place: Int) -> CGFloat {
            hypot(places[place].midX - card.x, places[place].midY - card.y) - (place == self.place && isMixed ? 16 : 0)
        }
        let nearest = places.indices.min { distance(to: $0) < distance(to: $1) } ?? from

        if span(of: id) == .cell,
           let spot = cells.emptySpots(in: orderSpans, frames: places)
            .min(by: { $0.frame.center.distance(to: card) < $1.frame.center.distance(to: card) }),
           spot.frame.center.distance(to: card) < distance(to: nearest) {
            // Taking the card out moves the ones behind it up by one.
            return .place(place < spot.next ? spot.next - 1 : spot.next)
        }

        let other = order[nearest]
        guard other != id, canCombine(other) else { return .place(nearest) }
        let (old, new) = (places[place].center, places[nearest].center)
        let step = CGSize(width: new.x - old.x, height: new.y - old.y)
        let length = max(hypot(step.width, step.height), 1)
        let past = ((card.x - new.x) * step.width + (card.y - new.y) * step.height) / length
        let aside = abs((card.x - new.x) * step.height - (card.y - new.y) * step.width) / length
        let isOn = past < cells.size.width * 0.15 && aside < cells.size.width * 0.4
        return isOn ? .onto(other, place: nearest) : .place(nearest)
    }

    private func span(of id: ID) -> GridSpan { spans[id] ?? .cell }

    mutating func follow(_ hover: Hover) {
        switch hover {
        case .place(let place):
            self.place = place
            target = nil
        case .onto(let other, _):
            target = other
        }
    }

    mutating func leaveTarget() { target = nil }

    /// What it was last told to follow.
    var current: Hover {
        guard let target, let place = order.firstIndex(of: target) else { return .place(place) }
        return .onto(target, place: place)
    }

    /// The translation that puts the card right on top of its target.
    var targetTranslation: CGSize {
        guard let target, let frame = frame(of: target) else { return translation }
        let (start, end) = (frames[from].center, frame.center)
        return CGSize(width: end.x - start.x, height: end.y - start.y)
    }

    /// The order if the card were dropped now.
    var order: [ID] {
        var order = ids
        order.remove(at: from)
        order.insert(id, at: destination)
        return order
    }

    /// How far another card moves aside.
    func shift(of other: ID) -> CGSize { other == id ? .zero : distanceToNewPlace(of: other) }

    /// The translation that puts the card exactly in its new place.
    var settledTranslation: CGSize { distanceToNewPlace(of: id) }

    private func distanceToNewPlace(of id: ID) -> CGSize {
        guard let old = ids.firstIndex(of: id).map({ frames[$0] }), let new = frame(of: id) else { return .zero }
        return CGSize(width: new.minX - old.minX, height: new.minY - old.minY)
    }

    /// Where a card is once the others have made room.
    private func frame(of id: ID) -> CGRect? {
        let order = order
        return order.firstIndex(of: id).map { cells.frames(for: order.map(span))[$0] }
    }
}

private nonisolated extension CGRect {
    var center: CGPoint { CGPoint(x: midX, y: midY) }
}

private nonisolated extension CGPoint {
    func distance(to other: CGPoint) -> CGFloat { hypot(x - other.x, y - other.y) }
}
