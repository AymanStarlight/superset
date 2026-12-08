//
//  Buttons.swift
//  Superset
//
//  Shared button styles: pills ("Start", "Done") and round icon buttons.
//

import SwiftUI

/// A capsule button. `.primary` is the one main action on a screen.
struct PillButtonStyle: ButtonStyle {
    enum Prominence { case primary, secondary }

    var prominence: Prominence = .secondary
    @Environment(\.isEnabled) private var isEnabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .textStyle(.bodyStrong)
            .foregroundStyle(foreground)
            .padding(.horizontal, Theme.Spacing.lg)
            .frame(minHeight: Theme.Size.pillHeight)
            .background(background, in: .capsule)
            .opacity(configuration.isPressed ? 0.7 : 1)
            .animation(Theme.Motion.fast, value: configuration.isPressed)
    }

    private var foreground: Color {
        guard isEnabled else { return Theme.Colors.textTertiary }
        return prominence == .primary ? Theme.Colors.textOnAccent : Theme.Colors.textPrimary
    }

    private var background: Color {
        isEnabled && prominence == .primary ? Theme.Colors.accent : Theme.Colors.surfaceRaised
    }
}

/// A 44pt round icon button. Icon-only, so it requires an accessibility label.
struct CircleIconButton: View {
    let systemImage: String
    let label: String
    var isFilled = true
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.title3.weight(.semibold))
                .foregroundStyle(Theme.Colors.textPrimary)
                .frame(width: Theme.Size.iconButton, height: Theme.Size.iconButton)
                .background(isFilled ? Theme.Colors.surfaceRaised : .clear, in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

#Preview {
    VStack(spacing: Theme.Spacing.md) {
        Button("Start") {}.buttonStyle(PillButtonStyle(prominence: .primary))
        Button("Start") {}.buttonStyle(PillButtonStyle(prominence: .primary)).disabled(true)
        Button("Done") {}.buttonStyle(PillButtonStyle())
        CircleIconButton(systemImage: "plus", label: "Add") {}
        CircleIconButton(systemImage: "arrow.down", label: "Close", isFilled: false) {}
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .background(Theme.Colors.canvas)
}
