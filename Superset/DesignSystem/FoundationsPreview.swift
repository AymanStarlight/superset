//
//  FoundationsPreview.swift
//  Superset
//
//  Mirrors the "Foundations" page in Superset.sketch so the two can be compared side by side.
//

import SwiftUI

#if DEBUG
private struct FoundationsView: View {
    private let colors: [(name: String, color: Color)] = [
        ("Canvas", Theme.Colors.canvas),
        ("Inset", Theme.Colors.inset),
        ("Surface", Theme.Colors.surface),
        ("Surface Raised", Theme.Colors.surfaceRaised),
        ("Text Primary", Theme.Colors.textPrimary),
        ("Text Secondary", Theme.Colors.textSecondary),
        ("Text Tertiary", Theme.Colors.textTertiary),
        ("Border Strong", Theme.Colors.borderStrong),
        ("Separator", Theme.Colors.separator),
        ("Inverse Surface", Theme.Colors.Inverse.surfaceRaised),
    ]

    private let samples: [(style: Theme.TextStyle, text: String)] = [
        (.displayXL, "0:16"),
        (.displayL, "75.0"),
        (.metric, "190"),
        (.headline, "What days of the week?"),
        (.title1, "Bench press"),
        (.option, "Full body"),
        (.title3, "Tailored routine"),
        (.bodyStrong, "12 kg · 10 reps"),
        (.callout, "Weekdays"),
        (.body, "Add or remove sets as you need. When you're ready, tick the checkbox to log it."),
        (.caption, "Fridays · 31 min ago"),
    ]

    private let columns = [GridItem(.adaptive(minimum: 96), spacing: Theme.Spacing.sm)]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxl) {
                Text("Typography")
                    .textStyle(.caption)
                    .foregroundStyle(Theme.Colors.textTertiary)

                VStack(alignment: .leading, spacing: Theme.Spacing.md) {
                    ForEach(samples, id: \.text) { sample in
                        Text(sample.text)
                            .textStyle(sample.style)
                            .foregroundStyle([.body, .caption].contains(sample.style) ? Theme.Colors.textSecondary : Theme.Colors.textPrimary)
                    }
                }

                Text("Colors")
                    .textStyle(.caption)
                    .foregroundStyle(Theme.Colors.textTertiary)

                LazyVGrid(columns: columns, alignment: .leading, spacing: Theme.Spacing.md) {
                    ForEach(colors, id: \.name) { item in
                        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                            RoundedRectangle(cornerRadius: Theme.Radius.control, style: .continuous)
                                .fill(item.color)
                                .strokeBorder(Theme.Colors.separator, lineWidth: Theme.Size.border)
                                .frame(height: 56)
                            Text(item.name)
                                .textStyle(.caption)
                                .foregroundStyle(Theme.Colors.textSecondary)
                        }
                    }
                }
            }
            .padding(Theme.Spacing.screenMargin)
        }
        .background(Theme.Colors.canvas)
    }
}

#Preview("Foundations") {
    FoundationsView()
}

#Preview("Foundations · AX3") {
    FoundationsView()
        .dynamicTypeSize(.accessibility3)
}
#endif
