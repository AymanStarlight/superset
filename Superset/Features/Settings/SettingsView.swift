//
//  SettingsView.swift
//  Superset
//
//  The settings for the whole app: a list, with a page for each. Changes count right away,
//  so there's nothing to save.
//

import SwiftUI

struct SettingsView: View {
    let settings: AppSettings

    @Environment(\.dismiss) private var dismiss
    @State private var part: SettingsPart?
    @State private var position = PagePosition()

    var body: some View {
        NavigationStack {
            list
                .navigationDestination(item: $part) { part in
                    SettingsPartPage(part: part, settings: settings, position: position) { self.part = nil }
                }
        }
        .overlay(alignment: .top) { topBar }
        .stackedSheet()
        // Turning the wheel down would pull the sheet along.
        .interactiveDismissDisabled(part != nil)
    }

    private var topBar: some View {
        CircleIconButton(
            icon: .close, label: part == nil ? "Close" : "Back", isFilled: false,
            rotation: .degrees(90 * position.value)
        ) {
            if part == nil { dismiss() } else { part = nil }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Theme.Spacing.screenMargin)
        .padding(.top, Theme.Spacing.xl + Theme.Spacing.xxs)
    }

    private var list: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                PageTitle(title: "Settings", subtitle: "How to track workouts and metrics")
                VStack(spacing: Theme.Spacing.md) {
                    row(.unit, title: "Preferred unit", value: settings.unit.summary) {
                        RowTextBadge(text: settings.unit.rawValue)
                    }
                    row(.rest, title: "Rest timer", value: settings.rest.summary) {
                        RowBadge(icon: .restTimer, style: .plain)
                    }
                }
            }
            .padding(.horizontal, Theme.Spacing.screenMargin)
            .padding(.bottom, Theme.Spacing.xl)
        }
        .scrollBounceBehavior(.basedOnSize)
        .leavesRoomForTopBar()
        .sheetPage()
        .allowsSwipeBack()
    }

    private func row(
        _ part: SettingsPart, title: String, value: String, @ViewBuilder badge: () -> some View
    ) -> some View {
        Button { self.part = part } label: {
            ListRow(title: title, subtitle: value, leading: badge) { RowArrow() }
        }
        .buttonStyle(RowButtonStyle())
    }
}

enum SettingsPart: Hashable { case unit, rest }

/// A view of its own that only holds stable things: a page made right in the
/// `navigationDestination` can make SwiftUI update in circles.
private struct SettingsPartPage: View {
    let part: SettingsPart
    let settings: AppSettings
    let position: PagePosition
    let onPick: () -> Void

    var body: some View {
        Group {
            switch part {
            case .unit: UnitPage(settings: settings, onPick: onPick)
            case .rest: RestTimerPage(settings: settings)
            }
        }
        .sheetPage()
        .reportsPosition(to: position)
    }
}

extension WeightUnit {
    var name: String { self == .kg ? "Metric" : "Imperial" }
    var summary: String { self == .kg ? "Kilos and meters" : "Lbs and inches" }
}

#Preview {
    Color.clear
        .sheet(isPresented: .constant(true)) { SettingsView(settings: AppSettings(store: UserDefaults(suiteName: "preview")!)) }
        .preferredColorScheme(.dark)
}
