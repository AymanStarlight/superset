//
//  ReorderableGrid.swift
//  Superset
//
//  Cards of one size that can be held and dragged to a new place, or onto something
//  outside the grid. The math is in GridDrag, the gestures are in PressAndLift.
//

import SwiftUI

struct ReorderableGrid<Item: Identifiable, Card: View>: View where Item.ID: Sendable {
    let items: [Item]
    let columns: Int
    /// A card's width divided by its height.
    let aspect: CGFloat
    var onPickUp: () -> Void = {}
    /// Gets the finger's place on the screen, and says whether it's on something outside the grid.
    var isOutside: (CGPoint) -> Bool = { _ in false }
    /// Every item in its new order.
    let onMove: ([Item.ID]) -> Void
    /// Let go. The item is set when that was outside the grid.
    var onDrop: (_ outside: Item?) -> Void = { _ in }
    /// Give the closure to `pressAndLift`.
    @ViewBuilder let card: (Item, _ isLifted: Bool, _ onLift: @escaping (LiftPhase) -> Void) -> Card

    @State private var width: CGFloat = 0
    /// Where everything is during a drag, until the card has settled.
    @State private var drag: GridDrag<Item.ID>?
    /// The card that looks picked up.
    @State private var lifted: Item.ID?

    private var cells: GridCells {
        GridCells(columns: columns, gap: Theme.Spacing.gridGap, aspect: aspect, width: width)
    }

    var body: some View {
        CardLayout(columns: columns, gap: Theme.Spacing.gridGap, aspect: aspect) {
            ForEach(items) { item in
                card(item, lifted == item.id) { follow($0, of: item) }
                    // On the trash, the others step back: this is about one card.
                    .opacity(drag?.isOutside == true && drag?.id != item.id ? 0.3 : 1)
                    .animation(Theme.Motion.base, value: drag?.isOutside)
                    .modifier(CardPlacement(drag: drag, id: item.id))
                    .zIndex(drag?.id == item.id || lifted == item.id ? 1 : 0)
                    .transition(.scale(scale: 0.8).combined(with: .opacity))
            }
        }
        // Cards that come or go. Not `withAnimation` where that happens: a query reports the
        // change later, and without the animation.
        .animation(Theme.Motion.slow, value: items.count)
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        // A tap for every place it passes. The trash has a haptic of its own.
        .sensoryFeedback(.impact(weight: .medium), trigger: drag.flatMap { $0.isOutside ? nil : $0.destination }) { old, new in
            old != nil && new != nil
        }
    }

    private func follow(_ phase: LiftPhase, of item: Item) {
        switch phase {
        case .lifted:
            // The previous card may still be settling.
            guard drag == nil else { return }
            drag = GridDrag(id: item.id, ids: items.map(\.id), cells: cells)
            withAnimation(Theme.Motion.base) { lifted = item.id }
            TapHaptic.lift.play()
            onPickUp()
        case .moved(let distance, let finger):
            guard drag?.id == item.id else { return }
            drag?.translation = distance
            drag?.isOutside = isOutside(finger)
        case .dropped:
            guard let drag, drag.id == item.id else { return }
            onDrop(drag.isOutside ? item : nil)
            settle()
        }
    }

    private func settle() {
        withAnimation(Theme.Motion.base) {
            drag?.translation = drag?.settledTranslation ?? .zero
            lifted = nil
        } completion: {
            guard let drag else { return }
            // Everything already looks right: swap the shifts for the real order at once.
            var instantly = Transaction()
            instantly.disablesAnimations = true
            withTransaction(instantly) {
                if drag.order != items.map(\.id) { onMove(drag.order) }
                self.drag = nil
            }
        }
    }
}

/// The dragged card follows the finger; the others slide out of its way.
private struct CardPlacement<ID: Hashable>: ViewModifier {
    let drag: GridDrag<ID>?
    let id: ID

    func body(content: Content) -> some View {
        let shift = drag?.shift(of: id) ?? .zero
        content
            .offset(shift)
            .animation(Theme.Motion.base, value: shift)
            .offset(drag?.id == id ? drag?.translation ?? .zero : .zero)
    }
}

/// Not `LazyVGrid`: that removes a card whose place scrolls off screen, even while it's
/// being dragged, and the drag would end with it.
private struct CardLayout: Layout {
    let columns: Int
    let gap: CGFloat
    let aspect: CGFloat

    private func cells(in width: CGFloat) -> GridCells {
        GridCells(columns: columns, gap: gap, aspect: aspect, width: width)
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions().width
        return CGSize(width: width, height: cells(in: width).height(for: subviews.count))
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let cells = cells(in: bounds.width)
        for (index, card) in subviews.enumerated() {
            let origin = cells.origin(of: index)
            card.place(at: CGPoint(x: bounds.minX + origin.x, y: bounds.minY + origin.y), proposal: ProposedViewSize(cells.size))
        }
    }
}
