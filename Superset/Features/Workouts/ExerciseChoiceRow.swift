//
//  ExerciseChoiceRow.swift
//  Superset
//
//  An exercise to choose: the box in front ticks it, the rest of the row opens its page.
//

import SwiftUI

struct ExerciseChoiceRow: View {
    let exercise: Exercise
    /// Only the words that make it different from this one stand back: "Seated **arnold press**".
    var relatedTo: Exercise?
    /// While searching: only the words that were found stand out, "Front **squat**".
    var query: SearchQuery?
    /// nil when there's nothing to choose: then it only opens.
    let selection: ExerciseSelection?
    /// The space to the next row. Half of it is part of this one, so there's more to tap and
    /// to light up.
    let gap: CGFloat
    /// Room inside the row for something at the edge of the screen.
    var trailingRoom: CGFloat = 0
    let onOpen: () -> Void

    @State private var isPressed = false

    private var isSelected: Bool { selection?.exercises.contains(exercise) == true }

    /// While adding, the tick already says so.
    private var isElsewhereInWorkout: Bool {
        guard let selection, let replacing = selection.replacing else { return false }
        return exercise != replacing && selection.current.contains(exercise)
    }

    var body: some View {
        HStack(spacing: 0) {
            if let selection {
                Button { selection.pick(exercise) } label: { box(in: selection) }
                    .buttonStyle(InstantButtonStyle())
            }
            Button(action: onOpen) {
                name.pressFeedback(isPressed: $isPressed)
            }
            .buttonStyle(.plain)
        }
        .padding(.trailing, trailingRoom)
        .rowHighlight(isPressed: isPressed, isLifted: false)
        // One stop for VoiceOver. Ticking is what you're here for; the page is an extra action.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isElsewhereInWorkout ? "\(exercise.name), in this workout" : exercise.name)
        .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
        .accessibilityAction { if let selection { selection.pick(exercise) } else { onOpen() } }
        .accessibilityAction(named: "About this exercise") { onOpen() }
    }

    @ViewBuilder private func box(in selection: ExerciseSelection) -> some View {
        Group {
            if selection.replacing == nil { RowCheckbox(isOn: isSelected) } else { RowRadio(isOn: isSelected) }
        }
        .frame(width: Theme.Size.iconButton, height: Theme.Size.iconButton)
        // The gap to the name and the screen's margin tick too: easier to hit.
        .padding(.trailing, Theme.Spacing.sm)
        .padding(.vertical, Theme.Spacing.xs + gap / 2)
        .padding(.leading, Theme.Spacing.screenMargin)
        .contentShape(.rect)
        .padding(.leading, -Theme.Spacing.screenMargin)
    }

    private var name: some View {
        HStack(spacing: 0) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                title
                    .textStyle(.title3)
                    .foregroundStyle(Theme.Colors.textPrimary)
                if isElsewhereInWorkout {
                    Text("In this workout")
                        .textStyle(.caption)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: Theme.Spacing.xs)
            RowArrow()
        }
        .padding(.leading, selection == nil ? 0 : Theme.Spacing.xxs)
        .frame(minHeight: Theme.Size.iconButton)
        .padding(.vertical, Theme.Spacing.xs + gap / 2)
        .contentShape(.rect)
    }

    private var title: Text {
        if let query {
            let words = query.marked(exercise.name).map { Text($0.word).fontWeight($0.isMatch ? nil : .regular) }
            return words.dropFirst().reduce(words.first ?? Text(exercise.name)) { Text("\($0) \($1)") }
        }
        guard let relatedTo else { return Text(exercise.name) }
        let (own, shared) = Self.split(exercise.name, sharedWith: relatedTo.name)
        guard !own.isEmpty, !shared.isEmpty else { return Text(exercise.name) }
        return Text("\(Text(own).fontWeight(.regular)) \(shared)")
    }

    /// Splits off the last words two names have in common.
    static func split(_ name: String, sharedWith other: String) -> (own: String, shared: String) {
        let words = name.split(separator: " ")
        let shared = zip(words.reversed(), other.split(separator: " ").reversed())
            .prefix { $0.lowercased() == $1.lowercased() }.count
        return (words.dropLast(shared).joined(separator: " "), words.suffix(shared).joined(separator: " "))
    }
}
