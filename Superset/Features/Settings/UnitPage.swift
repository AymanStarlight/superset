//
//  UnitPage.swift
//  Superset
//
//  Kilograms or pounds. Only changes what's shown, never what was saved (ADR 0006).
//

import SwiftUI

struct UnitPage: View {
    let settings: AppSettings
    /// Goes back to the list.
    let onPick: () -> Void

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
        return Button { pick(unit) } label: {
            ListRow(title: unit.name, subtitle: unit.summary) { RowCheckbox(isOn: isSelected) }
        }
        .buttonStyle(InstantButtonStyle())
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func pick(_ unit: WeightUnit) {
        settings.unit = unit
        Task {
            // Long enough to see the check mark move.
            try? await Task.sleep(for: .milliseconds(200))
            onPick()
        }
    }
}

#Preview {
    UnitPage(settings: AppSettings(store: UserDefaults(suiteName: "preview")!)) {}
        .background(Theme.Colors.canvas)
        .preferredColorScheme(.dark)
}
