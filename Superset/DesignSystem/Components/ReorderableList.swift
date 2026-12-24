//
//  ReorderableList.swift
//  Superset
//
//  A list whose rows can be held and dragged to a new place. The math is in
//  ReorderDrag, the gestures are in PressAndLift; this puts them together.
//

import SwiftUI

/// What a row needs to know about the drag going on around it.
struct ReorderContext<Item: Identifiable> {
    /// The order on screen: during a drag, what a drop would give.
    let shown: [Item]
    /// The row that looks picked up, if any.
    let lifted: Item.ID?
    let isDragging: Bool
    /// Height of the rows traveling along under a picked-up one.
    let extraHeight: CGFloat
    /// Give this to `pressAndLift`.
    let onLift: (LiftPhase) -> Void
}

struct ReorderableList<Item: Identifiable, Row: View>: View where Item.ID: Sendable {
    let items: [Item]
    /// Whether an item belongs to the one above it and travels with it.
    var followsAbove: (Item) -> Bool = { _ in false }
    /// Whether the items may be in this order. A row can't be dropped where they may not.
    var isAllowed: ([Item.ID]) -> Bool = { _ in true }
    var onPickUp: () -> Void = {}
    /// The moved item, and every item in its new order.
    let onMove: (Item.ID, [Item.ID]) -> Void
    @ViewBuilder let row: (Item, ReorderContext<Item>) -> Row

    @State private var heights: [Item.ID: CGFloat] = [:]
    /// Rows that move as one, each named after its first row.
    @State private var groups: [[Item.ID]] = []
    /// Where everything is during a drag, until the row has settled in its slot.
    @State private var drag: ReorderDrag<Item.ID>?
    /// The row that looks picked up. Fades a moment longer than `drag`.
    @State private var lifted: Item.ID?
    /// The row whose card is on screen. Stays until the card has faded, so it keeps
    /// its size and stays behind the rows that traveled along.
    @State private var carded: Item.ID?

    var body: some View {
        let shown = inDropOrder

        VStack(alignment: .leading, spacing: 0) {
            ForEach(items) { item in
                row(item, context(for: item, shown: shown))
                    .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { heights[item.id] = $0 }
                    .modifier(RowPlacement(drag: drag, id: leader(of: item.id)))
                    .zIndex(layer(of: item))
                    .transition(SlideUpTransition())
            }
        }
        .background(alignment: .top) { slot }
        // A tap for every place it passes. Lighter than picking it up.
        .sensoryFeedback(.impact(weight: .medium), trigger: drag?.destination) { old, new in old != nil && new != nil }
    }

    private func context(for item: Item, shown: [Item]) -> ReorderContext<Item> {
        ReorderContext(
            shown: shown,
            lifted: lifted,
            isDragging: drag != nil,
            extraHeight: carded == item.id ? group(of: item.id).dropFirst().reduce(0) { $0 + (heights[$1] ?? 0) } : 0,
            onLift: { follow($0, of: item) }
        )
    }

    private var inDropOrder: [Item] {
        guard let drag else { return items }
        return order(after: drag).compactMap { id in items.first { $0.id == id } }
    }

    /// Above the next one, so a button that sticks out below a row wins over that row.
    private func layer(of item: Item) -> Double {
        let index = items.firstIndex { $0.id == item.id } ?? 0
        guard let carded, group(of: carded).contains(item.id) else { return Double(items.count - index) }
        // The picked-up row draws the card, so the ones traveling with it go on top.
        return Double(items.count + (item.id == carded ? 1 : 2))
    }

    /// Where the row will land.
    @ViewBuilder private var slot: some View {
        if let drag {
            LandingSlot(startHeight: heights[drag.id] ?? drag.height, height: drag.height)
                .offset(y: drag.slotTop + Theme.Spacing.xxs)
                .animation(Theme.Motion.base, value: drag.slotTop)
                .transition(.identity)
        }
    }

    // MARK: - Groups

    private func group(of id: Item.ID) -> [Item.ID] { groups.first { $0.contains(id) } ?? [id] }
    private func leader(of id: Item.ID) -> Item.ID { group(of: id).first ?? id }

    /// Followers travel with the row above. Picking up a follower moves only that one.
    private func makeGroups(lifting item: Item) -> [[Item.ID]] {
        if followsAbove(item) { return items.map { [$0.id] } }
        return items.reduce(into: []) { groups, item in
            if followsAbove(item), !groups.isEmpty {
                groups[groups.count - 1].append(item.id)
            } else {
                groups.append([item.id])
            }
        }
    }

    private func order(after drag: ReorderDrag<Item.ID>) -> [Item.ID] { drag.order.flatMap(group) }

    // MARK: - Dragging

    private func follow(_ phase: LiftPhase, of item: Item) {
        switch phase {
        case .lifted:
            // The previous row may still be settling.
            guard drag == nil else { return }
            groups = makeGroups(lifting: item)
            drag = ReorderDrag(
                id: item.id,
                ids: groups.map { $0[0] },
                heights: groups.map { $0.reduce(0) { $0 + (heights[$1] ?? 0) } },
                isAllowed: { isAllowed($0.flatMap(group)) }
            )
            lifted = drag?.id
            carded = lifted
            guard lifted != nil else { return }
            TapHaptic.lift.play()
            onPickUp()
        case .moved(let distance, _):
            if drag?.id == item.id { drag?.translation = distance.height }
        case .dropped:
            if drag?.id == item.id { settle() }
        }
    }

    private func settle() {
        withAnimation(Theme.Motion.base) {
            drag?.translation = drag?.settledTranslation ?? 0
        } completion: {
            guard let drag else { return }
            // Everything already looks right. Swap the shifts for the real order
            // in one go, without animating.
            var instantly = Transaction()
            instantly.disablesAnimations = true
            withTransaction(instantly) {
                onMove(drag.id, order(after: drag))
                self.drag = nil
            }
            withAnimation(Theme.Motion.fast) { lifted = nil } completion: {
                // Unless the next one was already picked up.
                if lifted == nil { carded = nil }
            }
        }
    }
}

/// The open place in the list. It has the card's color and starts out right behind
/// it, so it grows along with the card: at full size from the start, it would look
/// like the card's background had jumped ahead of its border.
private struct LandingSlot: View {
    /// Of the held row alone.
    let startHeight: CGFloat
    /// With the rows that travel along.
    let height: CGFloat

    @State private var isGrown = false

    var body: some View {
        RoundedRectangle(cornerRadius: Theme.Radius.control)
            .fill(Theme.Colors.inset)
            .frame(height: (isGrown ? height : startHeight) - 2 * Theme.Spacing.xxs)
            .padding(.horizontal, Theme.Spacing.xs - Theme.Spacing.screenMargin)
            .onAppear { withAnimation(Theme.Motion.slow) { isGrown = true } }
            .accessibilityHidden(true)
    }
}

/// The dragged row follows the finger; the others slide out of its way.
private struct RowPlacement<ID: Hashable>: ViewModifier {
    let drag: ReorderDrag<ID>?
    let id: ID

    func body(content: Content) -> some View {
        let shift = drag?.shift(of: id) ?? 0
        let translation = drag?.id == id ? drag?.translation ?? 0 : 0
        content
            .offset(y: shift)
            .animation(Theme.Motion.base, value: shift)
            .offset(y: translation)
    }
}
