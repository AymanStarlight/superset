//
//  WorkoutExerciseRow.swift
//  Superset
//
//  One exercise in a plan: the row, its half of the superset links above and
//  below, and the buttons a swipe to the left uncovers.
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
    /// nil for the first row.
    let linkAbove: NeighborLink?
    /// nil for the last row.
    let linkBelow: NeighborLink?
    @Binding var isOpen: Bool
    /// Called when a swipe starts, so the other rows can close.
    let onSwipe: () -> Void
    let onMore: (CGRect) -> Void
    let onReplace: () -> Void
    let onRemove: () -> Void

    @State private var offset: CGFloat = 0
    @State private var isLeaving = false

    private let buttonGap = Theme.Spacing.md
    private var buttonsWidth: CGFloat { 2 * Theme.Size.iconButton + buttonGap }
    /// Between the row's right side and the buttons: just enough to start off screen.
    private var buttonsInset: CGFloat { Theme.Spacing.screenMargin * 2 }
    private var distance: CGFloat { buttonsWidth + buttonsInset }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if let linkAbove {
                SupersetLink(isLinked: linkAbove.isLinked, names: linkAbove.names, half: .bottom, action: linkAbove.toggle)
            }
            row
            if let linkBelow {
                SupersetLink(isLinked: linkBelow.isLinked, names: linkBelow.names, half: .top, action: linkBelow.toggle)
            }
        }
        // Any tap closes an open row, the one on Remove too. A row on its way out
        // stays as it is, so it only moves up.
        .swipeOpen(isOpen: isLeaving ? .constant(true) : $isOpen, offset: $offset, distance: distance, onStart: onSwipe)
    }

    private var row: some View {
        ListRow(title: title, subtitle: subtitle) {
            RowBadge(icon: .check, style: .muted)
        } trailing: {
            MoreButton(label: "More options", action: onMore)
                // Gone by halfway: next to the buttons it would look like a third one.
                .opacity(1 - min(-offset / (distance / 2), 1))
        }
        .accessibilityAction(named: "Replace", onReplace)
        .accessibilityAction(named: "Remove", onRemove)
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
        isOpen: $isOpen, onSwipe: {}, onMore: { _ in }, onReplace: {}, onRemove: {}
    )
    .padding(Theme.Spacing.screenMargin)
    .frame(maxHeight: .infinity)
    .background(Theme.Colors.canvas)
}
