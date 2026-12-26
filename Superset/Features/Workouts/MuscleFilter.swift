//
//  MuscleFilter.swift
//  Superset
//
//  Narrows the exercise list to some muscles: a bar at the bottom that shows the
//  current filter, and the sheet it opens.
//

import SwiftUI

struct MuscleFilterBar: View {
    static let height = Theme.Size.pillHeight + Theme.Spacing.md * 2

    /// One picked here, or the few a workout is for. Empty shows everything.
    @Binding var muscles: Set<MuscleGroup>
    /// How many exercises the list shows now. The page's own title scrolls away.
    let count: Int
    var isSearching = false
    let onChoose: () -> Void

    // White while filtering: with half the list missing, it shouldn't be easy to overlook.
    private var isActive: Bool { !muscles.isEmpty }
    private var buttonFill: Color { isActive ? Theme.Colors.Inverse.surfaceRaised : Theme.Colors.surfaceTop }

    var body: some View {
        // The buttons matter most. When text is so large that the row doesn't fit,
        // the count goes first.
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Theme.Spacing.sm) {
                title
                Spacer(minLength: 0)
                buttons
            }
            buttons.frame(maxWidth: .infinity, alignment: .trailing)
        }
        // Past this size the longest name no longer fits beside the ✕.
        .dynamicTypeSize(...DynamicTypeSize.accessibility2)
        .buttonStyle(.plain)
        .foregroundStyle(isActive ? Theme.Colors.Inverse.text : Theme.Colors.textPrimary)
        .padding(.horizontal, Theme.Spacing.screenMargin)
        .padding(.vertical, Theme.Spacing.md)
        // The background runs on under the home indicator; the buttons stay above it.
        .background(isActive ? Theme.Colors.Inverse.canvas : Theme.Colors.surface)
        .overlay(alignment: .top) {
            Rectangle()
                .fill(isActive ? .clear : Theme.Colors.borderSubtle)
                .frame(height: Theme.Size.border)
        }
    }

    private var names: [String] { MuscleGroup.allCases.filter(muscles.contains).map(\.name) }

    /// "Chest", or "Chest +2".
    private var label: String? {
        names.first.map { names.count == 1 ? $0 : "\($0) +\(names.count - 1)" }
    }

    private var title: some View {
        Text(isActive || isSearching ? (count == 1 ? "1 exercise" : "\(count) exercises") : "All exercises")
            .textStyle(.title3)
            .lineLimit(1)
    }

    private var buttons: some View {
        HStack(spacing: Theme.Spacing.sm) {
            Button(action: onChoose) {
                HStack(spacing: Theme.Spacing.md) {
                    Text(label ?? "Filter")
                        .textStyle(.label)
                        .lineLimit(1)
                    Icon.expand.image.font(.footnote.weight(.bold))
                }
                .padding(.horizontal, Theme.Spacing.lg)
                .frame(minHeight: Theme.Size.pillHeight)
                .background(buttonFill, in: .capsule)
                .contentShape(.capsule)
            }
            // First pick of the space, so its text is never squeezed.
            .layoutPriority(1)
            .accessibilityLabel("Filter by muscle")
            .accessibilityValue(isActive ? names.joined(separator: ", ") : "Off")

            if isActive {
                Button { muscles = [] } label: {
                    Icon.clear.image
                        .font(.body.weight(.semibold))
                        .frame(width: Theme.Size.iconButton, height: Theme.Size.iconButton)
                        .background(buttonFill, in: .circle)
                        .contentShape(.circle)
                }
                .accessibilityLabel("Remove filter")
            }
        }
        .layoutPriority(1)
    }
}

struct MuscleFilterSheet: View {
    let muscles: [MuscleGroup]
    let selected: Set<MuscleGroup>
    /// Shows only the picked muscle. Picking it again removes the filter.
    let onChoose: (Set<MuscleGroup>) -> Void

    var body: some View {
        FlowLayout(spacing: Theme.Spacing.sm, lineSpacing: Theme.Spacing.md) {
            ForEach(muscles, id: \.self) { muscle in
                Button(muscle.name) { onChoose(selected == [muscle] ? [] : [muscle]) }
                    .buttonStyle(ChipButtonStyle(isSelected: selected.contains(muscle)))
                    .accessibilityAddTraits(selected.contains(muscle) ? .isSelected : [])
            }
        }
        .padding(.horizontal, Theme.Spacing.lg)
    }
}

#Preview("Bars") {
    @Previewable @State var muscles: Set<MuscleGroup> = [.back]
    VStack(spacing: Theme.Spacing.xl) {
        MuscleFilterBar(muscles: .constant([]), count: 43) {}
        MuscleFilterBar(muscles: $muscles, count: 9) {}
        // The longest one: a push workout's muscles without chest exercises.
        MuscleFilterBar(muscles: .constant([.shoulders, .triceps]), count: 12) {}
    }
    .frame(maxHeight: .infinity)
    .background(Theme.Colors.canvas)
    .preferredColorScheme(.dark)
}

#Preview("Sheet") {
    @Previewable @State var isPresented = false
    Color.clear.onAppear { isPresented = true }.bottomSheet(isPresented: $isPresented) {
        MuscleFilterSheet(muscles: MuscleGroup.allCases, selected: [.back]) { _ in }
    }
    .preferredColorScheme(.dark)
}
