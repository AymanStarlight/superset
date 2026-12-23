//
//  SectionIndex.swift
//  Superset
//
//  The letter strip beside a long A–Z list. Tap a letter or slide along the
//  strip to jump. A circle follows the finger and shows the current letter.
//  Letters without a section are dimmed and skipped.
//
//  iOS has one for `List`, but it only shows letters that have a section and
//  its look can't be changed.
//

import SwiftUI

struct SectionIndex: View {
    static let allLetters = ["#"] + "ABCDEFGHIJKLMNOPQRSTUVWXYZ".map(String.init)

    /// The letter a name is filed under: "É" counts as E, digits go under "#".
    static func letter(for name: String) -> String {
        let first = name.folding(options: .diacriticInsensitive, locale: nil).prefix(1).uppercased()
        return allLetters.contains(first) ? first : "#"
    }

    /// The letters that have a section, in order.
    let available: [String]
    let onSelect: (String) -> Void

    @State private var current: String?
    @State private var fingerY: CGFloat = 0
    /// Counts jumps, so going back to the same letter still gives a haptic.
    @State private var jumps = 0
    /// Resets itself when the touch ends, even if the system cancels it.
    @GestureState private var isSliding = false

    private let letterHeight: CGFloat = 18
    private var stripHeight: CGFloat { letterHeight * CGFloat(Self.allLetters.count) }

    var body: some View {
        VStack(spacing: 0) {
            ForEach(Self.allLetters, id: \.self) { letter in
                Text(letter)
                    .textStyle(.index)
                    .foregroundStyle(available.contains(letter) ? Theme.Colors.textPrimary : Theme.Colors.borderStrong)
                    .frame(width: letterHeight, height: letterHeight)
            }
        }
        .overlay(alignment: .topTrailing) { indicator }
        // The strip has to fit the screen, so its letters don't grow.
        .dynamicTypeSize(.large)
        // Wider than it looks: 18pt is too narrow to hit reliably.
        .padding(.leading, Theme.Spacing.sm)
        .contentShape(.rect)
        .gesture(
            DragGesture(minimumDistance: 0)
                .updating($isSliding) { _, isSliding, _ in isSliding = true }
                .onChanged { touch in
                    fingerY = min(max(touch.location.y, 0), stripHeight - 1)
                    // A new touch always jumps, even to the letter from last time.
                    if touch.translation == .zero { current = nil }
                    select(Self.allLetters[Int(fingerY / letterHeight)])
                }
        )
        .sensoryFeedback(.impact(weight: .medium), trigger: jumps)
        .accessibilityElement()
        .accessibilityLabel("Section index")
        .accessibilityValue(current ?? "")
        .accessibilityAdjustableAction { direction in
            step(by: direction == .increment ? 1 : -1)
        }
    }

    /// The circle and the dot. Always there and only faded in and out, so while
    /// sliding it's one circle that moves and its letter is all that changes.
    private var indicator: some View {
        ZStack(alignment: .topTrailing) {
            Circle()
                .fill(Theme.Colors.surface)
                .strokeBorder(Theme.Colors.borderSubtle, lineWidth: Theme.Size.border)
                .overlay {
                    Text(current ?? "")
                        .textStyle(.title2)
                        .foregroundStyle(Theme.Colors.textPrimary)
                }
                .frame(width: bubbleSize, height: bubbleSize)
                // Left of the strip and a little above the finger, clear of the thumb.
                .offset(x: -56, y: fingerY - bubbleSize / 2 - Theme.Spacing.xl)
            Circle()
                .fill(Theme.Colors.accent)
                .frame(width: 4, height: 4)
                .offset(x: -22, y: (CGFloat(currentIndex) + 0.5) * letterHeight - 2)
        }
        // Only the fade is animated. The position has to stick to the finger.
        .animation(Theme.Motion.fast) { $0.opacity(isSliding && current != nil ? 1 : 0) }
        .allowsHitTesting(false)
    }

    private let bubbleSize: CGFloat = 64

    private var currentIndex: Int {
        current.flatMap(Self.allLetters.firstIndex) ?? 0
    }

    private func select(_ letter: String) {
        guard letter != current, available.contains(letter) else { return }
        current = letter
        jumps += 1
        onSelect(letter)
    }

    /// VoiceOver: swiping up or down moves one section.
    private func step(by offset: Int) {
        let index = current.flatMap(available.firstIndex) ?? -1
        let next = index + offset
        guard available.indices.contains(next) else { return }
        select(available[next])
    }
}

#Preview {
    SectionIndex(available: ["A", "B", "C", "S"]) { _ in }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Theme.Colors.canvas)
}
