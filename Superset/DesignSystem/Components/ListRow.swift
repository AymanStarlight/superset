//
//  ListRow.swift
//  Superset
//
//  The app's standard row: a round leading badge, a title with an optional
//  subtitle, and an optional trailing view. Used for exercises in a plan and
//  in a session.
//

import SwiftUI

struct ListRow<Leading: View, Trailing: View>: View {
    let title: String
    var subtitle: String?
    @ViewBuilder var leading: Leading
    @ViewBuilder var trailing: Trailing

    var body: some View {
        HStack(spacing: Theme.Spacing.md) {
            leading
                .frame(width: Theme.Size.chipHeight, height: Theme.Size.chipHeight)
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(title)
                    .textStyle(.title3)
                    .foregroundStyle(Theme.Colors.textPrimary)
                if let subtitle {
                    Text(subtitle)
                        .textStyle(.body)
                        .foregroundStyle(Theme.Colors.textSecondary)
                }
            }
            Spacer(minLength: Theme.Spacing.xs)
            trailing
        }
        .padding(.vertical, Theme.Spacing.xs)
        .contentShape(.rect)
        // Read as one element: "Bench press, 4 sets" rather than separate pieces.
        .accessibilityElement(children: .combine)
    }
}

extension ListRow where Trailing == EmptyView {
    init(title: String, subtitle: String? = nil, @ViewBuilder leading: () -> Leading) {
        self.init(title: title, subtitle: subtitle, leading: leading, trailing: { EmptyView() })
    }
}

/// The round badge used as a row's leading view: a number or an icon.
struct RowBadge: View {
    enum Style {
        /// Thin ring on the canvas: plan rows, "Add" rows.
        case outline
        /// Dark disc: something still to do.
        case muted
        /// White disc: done.
        case filled
    }

    var text: String?
    var systemImage: String?
    var style: Style = .outline

    var body: some View {
        ZStack {
            Circle().fill(fill)
            Circle().strokeBorder(stroke, lineWidth: Theme.Size.border)
            Group {
                if let systemImage {
                    Image(systemName: systemImage).font(.title3.weight(.semibold))
                } else if let text {
                    Text(text).textStyle(.bodyStrong).monospacedDigit()
                }
            }
            .foregroundStyle(style == .filled ? Theme.Colors.textOnAccent : Theme.Colors.textPrimary)
        }
        .accessibilityHidden(true)
    }

    private var fill: Color {
        switch style {
        case .outline: .clear
        case .muted: Theme.Colors.surface
        case .filled: Theme.Colors.accent
        }
    }

    private var stroke: Color {
        switch style {
        case .outline: Theme.Colors.borderStrong
        case .muted: Theme.Colors.borderSubtle
        case .filled: .clear
        }
    }
}

#Preview {
    VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
        ListRow(title: "Bench press", subtitle: "1 warm-up · 2 sets · 1 drop") { RowBadge(text: "1") }
        ListRow(title: "Overhead press", subtitle: "3 of 3 sets done") {
            RowBadge(systemImage: "checkmark", style: .filled)
        } trailing: {
            Image(systemName: "chevron.right").foregroundStyle(Theme.Colors.textTertiary)
        }
    }
    .padding(Theme.Spacing.screenMargin)
    .frame(maxHeight: .infinity, alignment: .top)
    .background(Theme.Colors.canvas)
}
