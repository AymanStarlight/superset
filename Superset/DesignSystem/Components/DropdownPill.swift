//
//  DropdownPill.swift
//  Superset
//
//  Shows the current choice and opens a popup menu with the others.
//

import SwiftUI

struct DropdownPill: View {
    /// For VoiceOver: what's being chosen.
    let label: String
    let title: String
    let actions: [MenuAction]
    let menus: PopupMenuState

    @State private var frame = CGRect.zero
    @State private var taps = 0
    @Environment(\.dynamicTypeSize) private var textSize

    var body: some View {
        Button {
            taps += 1
            withAnimation(Theme.Motion.base) {
                menus.menu = PopupMenu(source: frame, opensUp: false, actions: actions)
            }
        } label: {
            HStack(spacing: Theme.Spacing.xs) {
                Text(title)
                    .textStyle(.label)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    // A long choice takes room from the pill beside it. Only very large text shrinks.
                    .fixedSize(horizontal: textSize <= .xLarge, vertical: false)
                Spacer(minLength: 0)
                Icon.expand.image
                    .font(.footnote.weight(.bold))
                    .fitsFixedBox()
            }
            .foregroundStyle(Theme.Colors.textPrimary)
            .padding(.horizontal, Theme.Spacing.lg)
            .frame(minHeight: Theme.Size.dropdown)
            .background(Theme.Colors.surfaceRaised, in: .capsule)
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { frame = $0 }
            // Lower than a finger needs, so a bit around it counts too.
            .padding(.vertical, Theme.Spacing.xxs)
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .padding(.vertical, -Theme.Spacing.xxs)
        .sensoryFeedback(.impact(weight: .medium), trigger: taps)
        .accessibilityLabel(label)
        .accessibilityValue(title)
    }
}
