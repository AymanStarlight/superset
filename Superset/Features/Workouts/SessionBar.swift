//
//  SessionBar.swift
//  Superset
//
//  The bar under a running workout: the next unfinished exercise and a button
//  that goes there. Finish takes its place once everything is done.
//

import SwiftUI

struct SessionBar: View {
    /// nil when every exercise is done.
    let next: String?
    let isOnList: Bool
    let onNext: () -> Void
    let onFinish: () -> Void

    var body: some View {
        HStack(spacing: Theme.Spacing.md) {
            VStack(alignment: .leading, spacing: 0) {
                Text(next ?? "All exercises done")
                    .textStyle(.panelTitle)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .id(next)
                    .transition(.blurReplace)
                if next != nil {
                    Text("Up next")
                        .textStyle(.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
            }
            .accessibilityElement(children: .combine)
            Spacer(minLength: Theme.Spacing.xs)

            if next != nil {
                // → opens it from the list; ↓ swaps the exercise you're on.
                Button(action: onNext) {
                    Label { Text("Next") } icon: { (isOnList ? Icon.nextForward : .nextBelow).image }
                }
                .buttonStyle(PillButtonStyle(isOnSurface: true))
            } else {
                Button("Finish", action: onFinish)
                    .buttonStyle(PillButtonStyle(prominence: .primary))
            }
        }
        .padding(.horizontal, Theme.Spacing.screenMargin)
        .padding(.vertical, Theme.Spacing.md)
        .background(Theme.Colors.surface)
        .overlay(alignment: .top) {
            Theme.Colors.borderSubtle.frame(height: Theme.Size.border)
        }
    }
}

#Preview {
    VStack {
        SessionBar(next: "Bench press", isOnList: true, onNext: {}, onFinish: {})
        SessionBar(next: "Single-arm dumbbell overhead press", isOnList: false, onNext: {}, onFinish: {})
        SessionBar(next: nil, isOnList: true, onNext: {}, onFinish: {})
    }
    .frame(maxHeight: .infinity)
    .background(Theme.Colors.canvas)
}
