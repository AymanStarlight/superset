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
                .frame(width: Theme.Size.iconButton, height: Theme.Size.iconButton)
            VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
                Text(title)
                    .textStyle(.title3)
                    .foregroundStyle(Theme.Colors.textPrimary)
                if let subtitle {
                    Text(subtitle)
                        .textStyle(.caption)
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

/// The arrow at the end of a row that opens something.
struct RowArrow: View {
    var body: some View {
        Icon.disclosure.image
            .font(.body.weight(.medium))
            .foregroundStyle(Theme.Colors.borderStrong)
            .padding(.trailing, Theme.Spacing.xs)
            .accessibilityHidden(true)
    }
}

/// The round icon badge used as a row's leading view.
struct RowBadge: View {
    enum Style {
        /// Thin ring on the canvas: "Add" rows.
        case outline
        /// Dark disc with a ring around it: an exercise.
        case muted
        /// White disc: done.
        case filled
        /// Dark disc: something to open.
        case plain
    }

    let icon: Icon
    var style: Style = .outline
    /// Fills the ring of a muted badge, from 0 to 1.
    var progress: Double = 0

    var body: some View {
        ZStack {
            Circle().fill(fill)
            if style == .outline {
                Circle().strokeBorder(Theme.Colors.borderStrong, lineWidth: 1.5)
            } else if style != .plain {
                // Sits outside the disc without taking up space in the row.
                Circle()
                    .strokeBorder(Theme.Colors.borderSubtle, lineWidth: 2)
                    .overlay {
                        Circle()
                            .inset(by: 1)
                            .trim(to: style == .muted ? progress : 0)
                            .stroke(Theme.Colors.accent, lineWidth: 2)
                            // From the top instead of the right.
                            .rotationEffect(.degrees(-90))
                    }
                    .padding(-Theme.Spacing.xxs)
            }
            icon.image
                .font(.title3.weight(.medium))
                .foregroundStyle(style == .filled ? Theme.Colors.textOnAccent : Theme.Colors.textPrimary)
                .fitsFixedBox()
        }
        .accessibilityHidden(true)
    }

    private var fill: Color {
        switch style {
        case .outline: .clear
        case .muted: Theme.Colors.surfaceRaised
        case .plain: Theme.Colors.surfaceRaised
        case .filled: Theme.Colors.accent
        }
    }
}

/// Like a plain badge, with a short text such as "kg".
struct RowTextBadge: View {
    let text: String

    var body: some View {
        Text(text)
            // Stands in for an icon, so it's as large as one.
            .textStyle(.panelTitle)
            .foregroundStyle(Theme.Colors.textPrimary)
            .fitsFixedBox()
            // Centered as it looks: a tail, like the g's in "kg", pulls the eye down.
            .padding(.bottom, text.contains("g") ? Theme.Spacing.xxs : 0)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(Theme.Colors.surfaceRaised, in: .circle)
            .accessibilityHidden(true)
    }
}

/// The square at the start of a row, when you can pick several.
struct RowCheckbox: View {
    let isOn: Bool
    /// Always shown, inverted while it's on. Without one, it shows a check while it's on.
    var icon: Icon?

    var body: some View {
        RoundedRectangle(cornerRadius: Theme.Radius.control)
            .fill(isOn ? Theme.Colors.accent : Theme.Colors.surfaceRaised)
            .strokeBorder(isOn ? .clear : Theme.Colors.separator, lineWidth: 1.5)
            .overlay {
                if let icon {
                    icon.image
                        .font(.title2.weight(.medium))
                        .foregroundStyle(isOn ? Theme.Colors.textOnAccent : Theme.Colors.textTertiary)
                        .fitsFixedBox()
                } else if isOn {
                    Icon.check.image
                        .font(.title3.weight(.medium))
                        .foregroundStyle(Theme.Colors.textOnAccent)
                        .fitsFixedBox()
                }
            }
            .accessibilityHidden(true)
    }
}

/// The circle at the start of a row, when you can pick only one.
struct RowRadio: View {
    let isOn: Bool

    var body: some View {
        Circle()
            .fill(isOn ? Theme.Colors.accent : Theme.Colors.surfaceRaised)
            .strokeBorder(isOn ? .clear : Theme.Colors.separator, lineWidth: 1.5)
            .overlay {
                if isOn {
                    Circle().fill(Theme.Colors.textOnAccent).padding(Theme.Spacing.md)
                }
            }
            .accessibilityHidden(true)
    }
}

#Preview {
    VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
        ListRow(title: "Bench press", subtitle: "1 warm-up · 2 sets · 1 drop") { RowBadge(icon: .check, style: .muted) }
        ListRow(title: "Incline press", subtitle: "3 of 4 sets done") { RowBadge(icon: .check, style: .muted, progress: 0.75) }
        ListRow(title: "Overhead press", subtitle: "All sets done") {
            RowBadge(icon: .check, style: .filled)
        } trailing: {
            RowArrow()
        }
        ListRow(title: "Squat") { RowCheckbox(isOn: false) }
        ListRow(title: "Dips") { RowCheckbox(isOn: true) }
        ListRow(title: "Plank") { RowRadio(isOn: false) }
        ListRow(title: "Pull up") { RowRadio(isOn: true) }
    }
    .padding(Theme.Spacing.screenMargin)
    .frame(maxHeight: .infinity, alignment: .top)
    .background(Theme.Colors.canvas)
}
