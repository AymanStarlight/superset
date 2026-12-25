//
//  WorkingRing.swift
//  Superset
//
//  Around the number on a workout's card while it's in progress: the same disc and thin
//  ring an exercise has, with a spinner on the ring.
//

import SwiftUI

struct WorkingRing: View {
    /// While nobody can see it, it shouldn't cost any battery.
    let isPaused: Bool

    private let lineWidth: CGFloat = 2

    var body: some View {
        ZStack {
            Circle().fill(Theme.Colors.surfaceRaised).padding(Theme.Spacing.xxs)
            Circle().strokeBorder(Theme.Colors.borderSubtle, lineWidth: lineWidth)
            Spinner(lineWidth: lineWidth, isPaused: isPaused)
        }
        .accessibilityHidden(true)
    }
}

#Preview {
    WorkingRing(isPaused: false)
        .frame(width: 64, height: 64)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.Colors.surface)
}
