//
//  SetRow.swift
//  Superset
//
//  One set in the logging screen. Mirrors the "Set Row" component in
//  Superset.sketch (State: Default/Completed × Kind: Normal/Warmup/Drop).
//
//  Presentational only: it shows values and reports taps. Editing values
//  and saving to SwiftData happen in the screen that owns it.
//

import SwiftUI

struct SetRow: View {
    /// 1-based position, used for VoiceOver ("Set 2").
    let number: Int
    let kind: SetKind
    @Binding var isCompleted: Bool
    /// Formatted values, e.g. "12 kg" / "10 reps". `nil` shows a placeholder chip.
    let weight: String?
    let reps: String?
    /// What was done last time, e.g. "60 × 8". `nil` hides it.
    let previous: String?

    var onWeightTap: () -> Void = {}
    var onRepsTap: () -> Void = {}
    var onMoreTap: () -> Void = {}

    var body: some View {
        HStack(spacing: Theme.Spacing.xs) {
            checkbox

            HStack(spacing: Theme.Spacing.xs) {
                ValueChip(text: weight, placeholder: "kg", accessibilityName: "Weight", action: onWeightTap)
                ValueChip(text: reps, placeholder: "reps", accessibilityName: "Reps", action: onRepsTap)
            }

            Spacer(minLength: 0)

            if let previous {
                Text(previous)
                    .textStyle(.caption)
                    .foregroundStyle(Theme.Colors.textTertiary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .layoutPriority(-1)
                    .accessibilityLabel("Previous: \(previous)")
            }

            Button(action: onMoreTap) {
                Icon.more.image
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(Theme.Colors.textSecondary)
                    .frame(width: Theme.Size.iconButton, height: Theme.Size.iconButton)
                    .contentShape(.rect)
            }
            .buttonStyle(.plain)
            .accessibilityLabel("More options for set \(number)")
        }
        .padding(.leading, kind == .drop ? Theme.Spacing.dropIndent : 0)
    }

    private var checkbox: some View {
        Button {
            isCompleted.toggle()
        } label: {
            RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous)
                .fill(isCompleted ? Theme.Colors.accent : Theme.Colors.surfaceRaised)
                .frame(width: Theme.Size.iconButton, height: Theme.Size.iconButton)
                .overlay { checkboxContent }
        }
        .buttonStyle(InstantButtonStyle())
        .sensoryFeedback(.impact(weight: .medium), trigger: isCompleted)
        .accessibilityLabel(accessibilityTitle)
        .accessibilityValue(isCompleted ? "Completed" : "Not completed")
        .accessibilityHint("Double tap to toggle")
    }

    @ViewBuilder
    private var checkboxContent: some View {
        if isCompleted {
            Icon.check.image
                .font(.system(size: 17, weight: .bold))
                .foregroundStyle(Theme.Colors.textOnAccent)
        } else if kind == .warmup {
            Text("W")
                .textStyle(.bodyStrong)
                .foregroundStyle(Theme.Colors.textSecondary)
        }
    }

    private var accessibilityTitle: String {
        switch kind {
        case .normal: "Set \(number)"
        case .warmup: "Warm-up set \(number)"
        case .drop: "Drop set \(number)"
        }
    }
}

/// The outlined pill holding a weight or reps value.
private struct ValueChip: View {
    let text: String?
    let placeholder: String
    let accessibilityName: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(text ?? placeholder)
                .textStyle(.bodyStrong)
                .foregroundStyle(text == nil ? Theme.Colors.textTertiary : Theme.Colors.textPrimary)
                .lineLimit(1)
                .fixedSize()
                .padding(.horizontal, Theme.Spacing.md)
                .frame(minHeight: Theme.Size.pillHeight)
                .background(Theme.Colors.inset, in: .capsule)
                .overlay {
                    Capsule().strokeBorder(Theme.Colors.borderStrong, lineWidth: Theme.Size.border)
                }
                .contentShape(.capsule)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityName)
        .accessibilityValue(text ?? "Empty")
    }
}

#Preview("All variants") {
    @Previewable @State var sets: [(kind: SetKind, done: Bool)] = [
        (.warmup, true), (.normal, true), (.normal, false), (.drop, false),
    ]

    VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
        ForEach(sets.indices, id: \.self) { index in
            SetRow(
                number: index + 1,
                kind: sets[index].kind,
                isCompleted: $sets[index].done,
                weight: "12 kg",
                reps: "10 reps",
                previous: "60 × 8"
            )
        }
        SetRow(number: 5, kind: .normal, isCompleted: .constant(false), weight: nil, reps: nil, previous: nil)
    }
    .padding(Theme.Spacing.screenMargin)
    .frame(maxHeight: .infinity, alignment: .top)
    .background(Theme.Colors.canvas)
}
