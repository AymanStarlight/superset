//
//  ReorderableGrid.swift
//  Superset
//
//  Cards that can be held and dragged to a new place, onto another card, or
//  onto something outside the grid. The math is in GridDrag, the gestures are in PressAndLift.
//

import SwiftUI

/// What happens when one card is dropped onto another.
enum CardMerge {
    /// Nothing: it only changes the order.
    case never
    /// The card goes back to its place, and the caller asks something first.
    case asks
    /// The other card swallows it.
    case absorbs
}

extension EnvironmentValues {
    /// Whether another card is held over this one and would go into it. For cards that want to
    /// react to that themselves.
    @Entry var isDropTarget = false
}

struct ReorderableGrid<Item: Identifiable, Card: View>: View where Item.ID: Sendable {
    let items: [Item]
    let columns: Int
    /// A card's width divided by its height.
    let aspect: CGFloat
    var span: (Item) -> GridSpan = { _ in .cell }
    var onPickUp: () -> Void = {}
    /// Gets the finger's place on the screen, and says whether it's on something outside the grid.
    var isOutside: (CGPoint) -> Bool = { _ in false }
    var merge: (_ dragged: Item, _ other: Item) -> CardMerge = { _, _ in .never }
    var onMerge: (_ dragged: Item, _ other: Item) -> Void = { _, _ in }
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
    /// Where the card is now, but not long enough to act on it.
    @State private var hover: GridDrag<Item.ID>.Hover?
    @State private var waiting: Task<Void, Never>?
    /// Disappeared into another card.
    @State private var absorbed: Item.ID?

    /// So that passing over a card doesn't do anything yet.
    private let hoverTime = Duration.milliseconds(150)

    private var cells: GridCells {
        GridCells(columns: columns, gap: Theme.Spacing.gridGap, aspect: aspect, width: width)
    }

    var body: some View {
        CardLayout(columns: columns, gap: Theme.Spacing.gridGap, aspect: aspect) {
            ForEach(items) { item in
                card(item, lifted == item.id) { follow($0, of: item) }
                    .environment(\.isDropTarget, drag?.target == item.id)
                    .overlay { if drag?.target == item.id { TargetRing() } }
                    .animation(Theme.Motion.fast, value: drag?.target)
                    // On the trash, the others step back: this is about one card.
                    .opacity(drag?.isOutside == true && drag?.id != item.id ? 0.3 : 1)
                    .animation(Theme.Motion.base, value: drag?.isOutside)
                    .scaleEffect(absorbed == item.id ? 0.3 : 1)
                    .opacity(absorbed == item.id ? 0 : 1)
                    .modifier(CardPlacement(drag: drag, id: item.id))
                    .layoutValue(key: SpanKey.self, value: span(item))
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
            let spans = Dictionary(uniqueKeysWithValues: items.map { ($0.id, span($0)) })
            drag = GridDrag(id: item.id, ids: items.map(\.id), spans: spans, cells: cells)
            absorbed = nil
            withAnimation(Theme.Motion.base) { lifted = item.id }
            TapHaptic.lift.play()
            onPickUp()
        case .moved(let distance, let finger):
            guard drag?.id == item.id else { return }
            drag?.translation = distance
            drag?.isOutside = isOutside(finger)
            lookUnder(item)
        case .dropped:
            guard drag?.id == item.id else { return }
            waiting?.cancel()
            // Dropped before it was over that card for long: then it's about the order.
            switch hover {
            case .place(let place), .onto(_, let place): drag?.follow(.place(place))
            case nil: break
            }
            hover = nil
            guard let drag else { return }
            onDrop(drag.isOutside ? item : nil)
            if let target = drag.target, let other = items.first(where: { $0.id == target }) {
                drop(item, onto: other)
            } else {
                settle()
            }
        }
    }

    private func lookUnder(_ item: Item) {
        guard let drag else { return }
        guard !drag.isOutside else {
            waiting?.cancel()
            hover = nil
            self.drag?.leaveTarget()
            return
        }
        func canCombine(_ id: Item.ID) -> Bool { items.first { $0.id == id }.map { merge(item, $0) != .never } ?? false }
        let new = drag.hover(canCombine: canCombine)
        guard new != drag.current else {
            waiting?.cancel()
            hover = nil
            return
        }
        guard new != hover else { return }
        waiting?.cancel()
        self.drag?.leaveTarget()
        // Nothing to confuse it with: make room right away.
        guard items.contains(where: { $0.id != item.id && canCombine($0.id) }) else {
            self.drag?.follow(new)
            return
        }
        hover = new
        waiting = Task {
            try? await Task.sleep(for: hoverTime)
            guard !Task.isCancelled, self.drag?.id == item.id else { return }
            self.drag?.follow(new)
            hover = nil
            if case .onto = new { TapHaptic.snapIn.play(strength: 0.75) }
        }
    }

    private func drop(_ item: Item, onto other: Item) {
        guard merge(item, other) == .absorbs else {
            drag?.leaveTarget()
            settle()
            onMerge(item, other)
            return
        }
        withAnimation(Theme.Motion.base) {
            drag?.translation = drag?.targetTranslation ?? .zero
            lifted = nil
            absorbed = item.id
        } completion: {
            saveOrder()
            onMerge(item, other)
            // It may come back to this grid later.
            Task {
                try? await Task.sleep(for: .milliseconds(600))
                if absorbed == item.id { absorbed = nil }
            }
        }
    }

    private func settle() {
        withAnimation(Theme.Motion.base) {
            drag?.translation = drag?.settledTranslation ?? .zero
            lifted = nil
        } completion: {
            saveOrder()
        }
    }

    /// Everything already looks right: swap the shifts for the real order at once.
    private func saveOrder() {
        guard let drag else { return }
        var instantly = Transaction()
        instantly.disablesAnimations = true
        withTransaction(instantly) {
            if drag.order != items.map(\.id) { onMove(drag.order) }
            self.drag = nil
        }
    }
}

/// Around the card that the dragged one would go into.
private struct TargetRing: View {
    var body: some View {
        RoundedRectangle(cornerRadius: Theme.Radius.card + Theme.Spacing.xxs)
            .strokeBorder(Theme.Colors.accent, lineWidth: 2)
            .padding(-Theme.Spacing.xxs)
            .transition(.scale(scale: 0.94).combined(with: .opacity))
            .allowsHitTesting(false)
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

/// How the layout gets to know a card's size.
private nonisolated struct SpanKey: LayoutValueKey {
    static let defaultValue = GridSpan.cell
}

/// Not `LazyVGrid`: that removes a card whose place scrolls off screen, even while it's
/// being dragged, and the drag would end with it.
private struct CardLayout: Layout {
    let columns: Int
    let gap: CGFloat
    let aspect: CGFloat

    private func frames(of cards: Subviews, in width: CGFloat) -> [CGRect] {
        GridCells(columns: columns, gap: gap, aspect: aspect, width: width).frames(for: cards.map { $0[SpanKey.self] })
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let width = proposal.replacingUnspecifiedDimensions().width
        return CGSize(width: width, height: frames(of: subviews, in: width).last?.maxY ?? 0)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (card, frame) in zip(subviews, frames(of: subviews, in: bounds.width)) {
            card.place(at: CGPoint(x: bounds.minX + frame.minX, y: bounds.minY + frame.minY), proposal: ProposedViewSize(frame.size))
        }
    }
}
