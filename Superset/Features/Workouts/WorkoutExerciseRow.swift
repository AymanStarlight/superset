//
//  WorkoutExerciseRow.swift
//  Superset
//
//  One exercise in a plan: the row, its half of the superset links above and
//  below, the background while it's pressed or picked up, and the buttons a
//  swipe to the left uncovers.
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
    let onMore: (CGRect) -> Void
    let onReplace: () -> Void
    let onRemove: () -> Void

    @State private var offset: CGFloat = 0
    @State private var isLeaving = false
    @State private var isPressed = false

    private let buttonGap = Theme.Spacing.md
    private var buttonsWidth: CGFloat { 2 * Theme.Size.iconButton + buttonGap }
    /// Between the row's right side and the buttons: just enough to start off screen.
    private var buttonsInset: CGFloat { Theme.Spacing.screenMargin * 2 }
    private var distance: CGFloat { buttonsWidth + buttonsInset }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            halfLink(linkAbove, .bottom)
            row
            halfLink(linkBelow, .top)
        }
        .background { highlight }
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

    /// Fills the row's band edge to edge while pressed. Picking the row up turns
    /// that same background into a card.
    private var highlight: some View {
        RoundedRectangle(cornerRadius: isLifted ? Theme.Radius.row : 0)
            .fill(Theme.Colors.inset)
            .strokeBorder(Theme.Colors.borderSubtle.opacity(isLifted ? 1 : 0), lineWidth: Theme.Size.border)
            // Slow enough to see the press become a card.
            .animation(isLifted ? Theme.Motion.slow : Theme.Motion.fast, value: isLifted)
            .opacity(isPressed || isLifted ? 1 : 0)
            .padding(.horizontal, -Theme.Spacing.screenMargin)
            .accessibilityHidden(true)
    }

    private var row: some View {
        ListRow(title: title, subtitle: subtitle) {
            RowBadge(icon: .check, style: .muted)
        } trailing: {
            MoreButton(label: "More options", action: onMore)
                // Gone by halfway: next to the buttons it would look like a third one.
                .opacity(1 - min(-offset / (distance / 2), 1))
        }
        .pressAndLift(
            isEnabled: !isOpen, trailingInset: Theme.Size.iconButton, isPressed: $isPressed, onLift: onLift
        )
        .accessibilityAction(named: "Replace", onReplace)
        .accessibilityAction(named: "Remove", onRemove)
        .accessibilityActions {
            if let onMoveUp { Button("Move up", action: onMoveUp) }
            if let onMoveDown { Button("Move down", action: onMoveDown) }
        }
        // While open, a tap anywhere on the row closes it.
        .overlay {
            if isOpen {
                Color.clear
                    .contentShape(.rect)
                    .onTapGesture { isOpen = false }
                    .accessibilityHidden(true)
            }
        }
        .overlay(alignment: .trailing) {
            HStack(spacing: buttonGap) {
                CircleIconButton(icon: .replace, label: "Replace", iconFont: .title2, action: onReplace)
                CircleIconButton(
                    icon: .remove, label: "Remove", fill: Theme.Colors.destructive, iconFont: .title2
                ) {
                    isLeaving = true
                    onRemove()
                }
            }
            .fixedSize()
            .offset(x: distance)
            .accessibilityHidden(!isOpen)
        }
    }
}

#Preview {
    @Previewable @State var isOpen = false
    WorkoutExerciseRow(
        title: "Bench press", subtitle: "3 sets",
        linkAbove: nil, linkBelow: NeighborLink(isLinked: true, names: ("Bench press", "Dips")) {},
        isLifted: false, isOpen: $isOpen, onSwipe: {}, onLift: { _ in }, onMoveUp: nil, onMoveDown: nil,
        onMore: { _ in }, onReplace: {}, onRemove: {}
    )
    .padding(Theme.Spacing.screenMargin)
    .frame(maxHeight: .infinity)
    .background(Theme.Colors.canvas)
}
