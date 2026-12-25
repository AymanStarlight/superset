//
//  UnitPage.swift
//  Superset
//
//  Kilograms or pounds. Only changes what's shown, never what was saved (ADR 0006).
//

import SwiftUI

struct UnitPage: View {
    let settings: AppSettings

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                PageTitle(title: "Preferred unit", subtitle: "Preferred unit to track exercises and metrics")
                VStack(spacing: Theme.Spacing.md) {
                    row(.lb)
                    row(.kg)
                }
                Text("Existing logs won’t be affected by changing this value.")
                    .textStyle(.caption)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
            }
            .padding(.horizontal, Theme.Spacing.screenMargin)
            .padding(.bottom, Theme.Spacing.xl)
        }
        .scrollBounceBehavior(.basedOnSize)
        .leavesRoomForTopBar()
        .sensoryFeedback(.impact(weight: .medium), trigger: settings.unit)
    }

    private func row(_ unit: WeightUnit) -> some View {
        let isSelected = settings.unit == unit
        return Button { settings.unit = unit } label: {
            ListRow(title: unit.name, subtitle: unit.summary) { RowRadio(isOn: isSelected) }
        }
        .buttonStyle(InstantButtonStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

#Preview {
    UnitPage(settings: AppSettings(store: UserDefaults(suiteName: "preview")!))
        .background(Theme.Colors.canvas)
        .preferredColorScheme(.dark)
}
