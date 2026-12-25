//
//  SwitchRow.swift
//  Superset
//
//  A row that switches something on or off. The whole row can be tapped.
//

import SwiftUI

struct SwitchRow: View {
    let title: String
    var subtitle: String?
    let icon: Icon
    @Binding var isOn: Bool

    var body: some View {
        Button { isOn.toggle() } label: {
            ListRow(title: title, subtitle: subtitle) {
                RowBadge(icon: icon, style: .plain)
            } trailing: {
                SwitchMark(isOn: isOn)
            }
        }
        // The switch itself is the feedback.
        .buttonStyle(InstantButtonStyle())
        .sensoryFeedback(.impact(weight: .medium), trigger: isOn)
        .accessibilityRepresentation {
            Toggle(isOn: $isOn) {
                Text(title)
                if let subtitle { Text(subtitle) }
            }
        }
    }
}

/// iOS's own switch can't have an outline, or a gray that is still clearly on.
private struct SwitchMark: View {
    let isOn: Bool

    var body: some View {
        Capsule()
            .fill(isOn ? Theme.Colors.borderStrong : .clear)
            .strokeBorder(isOn ? .clear : Theme.Colors.separator, lineWidth: Theme.Size.border)
            .overlay(alignment: isOn ? .trailing : .leading) {
                Circle()
                    .fill(Theme.Colors.accent)
                    .padding(Theme.Spacing.xxs - Theme.Size.border)
            }
            .frame(width: Theme.Size.switchWidth, height: Theme.Size.switchHeight)
            // Nearer than the row's button style, which switches animations off.
            .animation(Theme.Motion.base, value: isOn)
    }
}

#Preview {
    @Previewable @State var isOn = true
    VStack {
        SwitchRow(title: "Reversed count", subtitle: "Count down, rather than up", icon: .replace, isOn: $isOn)
        SwitchRow(title: "On", icon: .power, isOn: .constant(false))
    }
    .padding(Theme.Spacing.screenMargin)
    .frame(maxHeight: .infinity)
    .background(Theme.Colors.canvas)
}
