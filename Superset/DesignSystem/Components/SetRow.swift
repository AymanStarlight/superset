//
//  SetRow.swift
//  Superset
//
//  One set: a checkbox that also shows its type, weight, reps and a ••• button.
//  Hold it to move it; swipe it left for warm-up, drop set and delete.
//
//  Presentational only: it shows values and reports what the user did. Saving
//  happens in the page that owns the data.
//

import SwiftUI

struct SetRow: View {
    /// 1-based position, used for VoiceOver ("Set 2").
    let number: Int
    let kind: SetKind
    let isCompleted: Bool
    /// nil shows as zero.
    let weightKg: Double?
    let reps: Int?
    /// What was done last time, e.g. "60 × 8". nil hides it.
    let previous: String?
    /// Depends on the sets above it (`SetOrder`).
    let canBeWarmup: Bool
    let canBeDropSet: Bool

    let isLifted: Bool
    /// Height of the drop sets traveling along while it's picked up.
    let extraHeight: CGFloat
    @Binding var isOpen: Bool
    let onSwipe: () -> Void
    let onLift: (LiftPhase) -> Void
    /// For VoiceOver, which can't drag. nil when it's already at that end.
    let onMoveUp: (() -> Void)?
    let onMoveDown: (() -> Void)?

    let onCheck: () -> Void
    let onWeight: () -> Void
    let onReps: () -> Void
    let onMore: (CGRect) -> Void
    /// Switches this type on, or back to a normal set.
    let onToggle: (SetKind) -> Void
    let onDelete: () -> Void

    @State private var offset: CGFloat = 0
    @State private var isPressed = false
    @State private var isLeaving = false

    private let distance = SwipeButtons.distance(for: 3)

    var body: some View {
        values
            .padding(.vertical, Theme.Spacing.md)
            .contentShape(.rect)
            .pressAndLift(
                isEnabled: !isOpen, buttonWidth: Theme.Size.iconButton, flashesOnTap: false,
                isPressed: $isPressed, onLift: onLift
            )
            .swipeButtons(isOpen: $isOpen, count: 3) {
                kindButton(.warmup, label: "Warm-up")
                    .disabled(!canBeWarmup)
                kindButton(.drop, label: "Drop set")
                    .disabled(!canBeDropSet)
                CircleIconButton(
                    icon: .remove, label: "Delete", fill: Theme.Colors.destructive, iconFont: .title2
                ) {
                    isLeaving = true
                    onDelete()
                }
            }
            .rowHighlight(isPressed: isPressed, isLifted: isLifted, extraHeight: extraHeight)
            // A row on its way out stays as it is, so it only moves up.
            .swipeOpen(
                isOpen: isLeaving ? .constant(true) : $isOpen, offset: $offset, distance: distance, onStart: onSwipe
            )
            .accessibilityElement(children: .contain)
            .accessibilityActions {
                if let onMoveUp { Button("Move up", action: onMoveUp) }
                if let onMoveDown { Button("Move down", action: onMoveDown) }
            }
    }

    private var values: some View {
        HStack(spacing: Theme.Spacing.sm) {
            checkbox
            HStack(spacing: Theme.Spacing.xs) {
                ValueChip(
                    text: SetFormatting.weight(weightKg ?? 0) ?? "", value: weightKg ?? 0,
                    accessibilityName: "Weight", action: onWeight
                )
                ValueChip(
                    text: SetFormatting.reps(reps ?? 0) ?? "", value: Double(reps ?? 0),
                    accessibilityName: "Reps", action: onReps
                )
            }
            // Out here, so a chip that gets wider moves its neighbor smoothly.
            .animation(Theme.Motion.base, value: weightKg)
            .animation(Theme.Motion.base, value: reps)
            Group {
                lastTime
                MoreButton(label: "More options for set \(number)", action: onMore)
            }
            .opacity(SwipeButtons.moreOpacity(at: offset, distance: distance))
        }
        .padding(.leading, kind == .drop ? Theme.Spacing.dropIndent : 0)
    }

    /// Takes what's left of the row. Gives way first: only shown where it fits.
    private var lastTime: some View {
        ViewThatFits(in: .horizontal) {
            if let previous {
                Text(previous)
                    .textStyle(.caption)
                    .foregroundStyle(Theme.Colors.textTertiary)
                    .fixedSize()
                    .accessibilityLabel("Previous: \(previous)")
            }
            Color.clear.frame(width: 0, height: 0)
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        // The ••• button has empty space around its dots.
        .padding(.trailing, -Theme.Spacing.xs)
        .layoutPriority(-1)
    }

    private func kindButton(_ kind: SetKind, label: String) -> some View {
        CircleIconButton(icon: kind.icon, label: label, isOn: self.kind == kind, iconFont: .title2) {
            isOpen = false
            onToggle(kind)
        }
        .accessibilityAddTraits(self.kind == kind ? .isSelected : [])
    }

    private var checkbox: some View {
        Button(action: onCheck) {
            RowCheckbox(isOn: isCompleted, icon: kind == .normal ? nil : kind.icon)
                .frame(width: Theme.Size.iconButton, height: Theme.Size.iconButton)
        }
        .buttonStyle(InstantButtonStyle())
        .sensoryFeedback(.impact(weight: .medium), trigger: isCompleted)
        .accessibilityLabel("\(kind.name) \(number)")
        .accessibilityValue(isCompleted ? "Completed" : "Not completed")
    }
}

extension SetKind {
    var name: String {
        switch self {
        case .normal: "Set"
        case .warmup: "Warm-up set"
        case .drop: "Drop set"
        }
    }

    var icon: Icon {
        switch self {
        case .normal: .check
        case .warmup: .warmup
        case .drop: .dropSet
        }
    }
}

/// The outlined pill holding a weight or reps value.
private struct ValueChip: View {
    let text: String
    /// Digits roll up when it grows and down when it shrinks.
    let value: Double
    let accessibilityName: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(text)
                .textStyle(.bodyStrong)
                .monospacedDigit()
                .contentTransition(.numericText(value: value))
                .foregroundStyle(Theme.Colors.textPrimary)
                .lineLimit(1)
                // Very large text shrinks to fit rather than pushing the row off screen.
                .minimumScaleFactor(0.4)
                .dynamicTypeSize(...DynamicTypeSize.accessibility2)
                .padding(.horizontal, Theme.Spacing.md)
                .frame(minHeight: Theme.Size.pillHeight)
                .overlay {
                    Capsule().strokeBorder(Theme.Colors.separator, lineWidth: Theme.Size.border)
                }
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityName)
        .accessibilityValue(text)
    }
}

#Preview("All variants") {
    VStack(alignment: .leading, spacing: 0) {
        ForEach(Array([SetKind.warmup, .normal, .drop, .normal].enumerated()), id: \.offset) { index, kind in
            SetRow(
                number: index + 1, kind: kind, isCompleted: index == 1, weightKg: 102.5, reps: 10,
                previous: "60 × 8", canBeWarmup: index == 0, canBeDropSet: index > 0, isLifted: false, extraHeight: 0,
                isOpen: .constant(false), onSwipe: {}, onLift: { _ in }, onMoveUp: nil, onMoveDown: nil,
                onCheck: {}, onWeight: {}, onReps: {}, onMore: { _ in }, onToggle: { _ in }, onDelete: {}
            )
        }
    }
    .padding(Theme.Spacing.screenMargin)
    .frame(maxHeight: .infinity, alignment: .top)
    .background(Theme.Colors.canvas)
}
