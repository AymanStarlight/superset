//
//  SetValueEditor.swift
//  Superset
//
//  Minimal sheet for editing a set's weight or reps with the system number
//  pad. Placeholder until the custom keypad from the reference is designed.
//

import SwiftUI

struct SetValueEditor: View {
    struct Target: Identifiable {
        enum Field { case weight, reps }

        let set: SetEntry
        let field: Field

        var id: String { "\(set.id.hashValue)-\(field)" }
    }

    let target: Target
    @Environment(\.dismiss) private var dismiss
    @State private var text = ""
    @FocusState private var isFocused: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
            HStack {
                Text(target.field == .weight ? "Weight" : "Reps")
                    .textStyle(.title3)
                    .foregroundStyle(Theme.Colors.textPrimary)
                Spacer()
                Button("Done", action: save)
                    .textStyle(.bodyStrong)
                    .foregroundStyle(Theme.Colors.textOnAccent)
                    .padding(.horizontal, Theme.Spacing.md)
                    .frame(minHeight: Theme.Size.pillHeight)
                    .background(Theme.Colors.accent, in: .capsule)
            }

            HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.xs) {
                TextField("0", text: $text)
                    .keyboardType(target.field == .weight ? .decimalPad : .numberPad)
                    .focused($isFocused)
                    .textStyle(.displayL)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .fixedSize()
                Text(target.field == .weight ? "kg" : "reps")
                    .textStyle(.title3)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }
        }
        .padding(Theme.Spacing.screenMargin)
        .frame(maxHeight: .infinity, alignment: .top)
        .background(Theme.Colors.surface)
        .onAppear {
            text = initialText
            isFocused = true
        }
    }

    private var initialText: String {
        switch target.field {
        case .weight:
            target.set.weightKg.map { $0.formatted(.number.precision(.fractionLength(0...2))) } ?? ""
        case .reps:
            target.set.reps.map(String.init) ?? ""
        }
    }

    /// Empty input clears the value; input that can't be parsed keeps the old
    /// value rather than silently erasing it.
    private func save() {
        let isEmpty = text.trimmingCharacters(in: .whitespaces).isEmpty
        switch target.field {
        case .weight:
            if isEmpty {
                target.set.weightKg = nil
            } else if let value = SetFormatting.parseWeight(text) {
                target.set.weightKg = value
            }
        case .reps:
            if isEmpty {
                target.set.reps = nil
            } else if let value = SetFormatting.parseReps(text) {
                target.set.reps = value
            }
        }
        dismiss()
    }
}
