//
//  WorkoutExerciseRow.swift
//  Superset
//
//  One exercise in a plan or a session: the row, its half of the superset links above and
//  below, and the buttons a swipe to the left uncovers. Tap it to open it, hold
//  it to move it.
//

import SwiftUI

/// A superset link as one of its two rows sees it.
struct NeighborLink {
    let isLinked: Bool
    let names: (String, String)
    let toggle: () -> Void
}

struct WorkoutExerciseRow: View {
    let title: String
    let subtitle: String
    /// How much of it is done, from 0 to 1.
    var progress: Double = 0
    /// nil hides it, but keeps its space.
    let linkAbove: NeighborLink?
    let linkBelow: NeighborLink?
    let isLifted: Bool
    @Binding var isOpen: Bool
    /// Called when a swipe starts, so the other rows can close.
    let onSwipe: () -> Void
    let onLift: (LiftPhase) -> Void
    /// For VoiceOver, which can't drag. nil when it's already at that end.
    let onMoveUp: (() -> Void)?
    let onMoveDown: (() -> Void)?
    let onOpen: () -> Void
    let onMore: (CGRect) -> Void
    let onReplace: () -> Void
    let onRemove: () -> Void

    @State private var offset: CGFloat = 0
    @State private var isLeaving = false
    @State private var isPressed = false

    private let arrowWidth = Theme.Spacing.xl
    private let distance = SwipeButtons.distance(for: 2)

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            halfLink(linkAbove, .bottom)
            row
            halfLink(linkBelow, .top)
        }
        .rowHighlight(isPressed: isPressed, isLifted: isLifted)
        // Any tap closes an open row, the one on Remove too. A row on its way out
        // stays as it is, so it only moves up.
        .swipeOpen(isOpen: isLeaving ? .constant(true) : $isOpen, offset: $offset, distance: distance, onStart: onSwipe)
    }

    private func halfLink(_ link: NeighborLink?, _ half: VerticalEdge) -> some View {
        ZStack {
            if let link {
                SupersetLink(isLinked: link.isLinked, names: link.names, half: half, action: link.toggle)
                    .transition(.opacity)
            }
        }
        .frame(height: Theme.Spacing.lg / 2)
        // Leaves at the pace a picked-up row becomes a card.
        .animation(link == nil ? Theme.Motion.slow : Theme.Motion.fast, value: link == nil)
        // Above the row, so the larger target wins.
        .zIndex(1)
    }

    private var row: some View {
        ListRow(title: title, subtitle: subtitle) {
            RowBadge(icon: .check, style: progress < 1 ? .muted : .filled, progress: progress)
        } trailing: {
            HStack(spacing: 0) {
                MoreButton(label: "More options", action: onMore)
                    .opacity(SwipeButtons.moreOpacity(at: offset, distance: distance))
                RowArrow()
                    .frame(width: arrowWidth, height: Theme.Size.iconButton, alignment: .trailing)
                    // Its own target: buttons also take touches just beside them, so
                    // ••• would win here.
                    .contentShape(.rect)
                    .onTapGesture(perform: onOpen)
            }
        }
        .onTapGesture(perform: onOpen)
        .pressAndLift(
            isEnabled: !isOpen, buttonWidth: Theme.Size.iconButton, buttonInset: arrowWidth,
            isPressed: $isPressed, onLift: onLift
        )
        .accessibilityAddTraits(.isButton)
        .accessibilityAction(.default, onOpen)
        .accessibilityAction(named: "Replace", onReplace)
        .accessibilityAction(named: "Remove", onRemove)
        .accessibilityActions {
            if let onMoveUp { Button("Move up", action: onMoveUp) }
            if let onMoveDown { Button("Move down", action: onMoveDown) }
        }
        .swipeButtons(isOpen: $isOpen, count: 2) {
            CircleIconButton(icon: .replace, label: "Replace", iconFont: .title2, action: onReplace)
            CircleIconButton(icon: .remove, label: "Remove", fill: Theme.Colors.destructive, iconFont: .title2) {
                isLeaving = true
                onRemove()
            }
        }
    }
}

#Preview {
    @Previewable @State var isOpen = false
    WorkoutExerciseRow(
        title: "Bench press", subtitle: "3 sets",
        linkAbove: nil, linkBelow: NeighborLink(isLinked: true, names: ("Bench press", "Dips")) {},
        isLifted: false, isOpen: $isOpen, onSwipe: {}, onLift: { _ in }, onMoveUp: nil, onMoveDown: nil,
        onOpen: {}, onMore: { _ in }, onReplace: {}, onRemove: {}
    )
    .padding(Theme.Spacing.screenMargin)
    .frame(maxHeight: .infinity)
    .background(Theme.Colors.canvas)
}
