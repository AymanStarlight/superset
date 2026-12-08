//
//  FinishSessionSheet.swift
//  Superset
//
//  Log or discard the session. When nothing was ticked, discarding becomes
//  the suggested choice, so empty sessions don't pollute history.
//

import SwiftUI

struct FinishSessionSheet: View {
    enum Choice { case log, discard }

    let hasLoggedSets: Bool
    let onChoose: (Choice) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
            VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
                Text("Finish session")
                    .textStyle(.title1)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text(hasLoggedSets ? "Log or discard this session" : "You haven't logged any sets yet")
                    .textStyle(.body)
                    .foregroundStyle(Theme.Colors.textSecondary)
            }

            VStack(spacing: Theme.Spacing.sm) {
                // The suggested choice is primary (white): Log normally, Discard when empty.
                Button("Discard session", role: .destructive) { onChoose(.discard) }
                    .buttonStyle(ActionButtonStyle(prominence: hasLoggedSets ? .secondary : .primary))
                Button("Log session") { onChoose(.log) }
                    .buttonStyle(ActionButtonStyle(prominence: hasLoggedSets ? .primary : .secondary))
            }
        }
        .padding(.horizontal, Theme.Spacing.screenMargin)
        .padding(.top, Theme.Spacing.xxl)
        .frame(maxHeight: .infinity, alignment: .top)
        .presentationDetents([.height(300)])
        .presentationCornerRadius(Theme.Radius.sheet)
        .presentationBackground(Theme.Colors.surface)
        .presentationDragIndicator(.visible)
    }
}

#Preview("Sets logged") {
    Color.clear.sheet(isPresented: .constant(true)) {
        FinishSessionSheet(hasLoggedSets: true) { _ in }
    }
    .preferredColorScheme(.dark)
}

#Preview("Nothing logged") {
    Color.clear.sheet(isPresented: .constant(true)) {
        FinishSessionSheet(hasLoggedSets: false) { _ in }
    }
    .preferredColorScheme(.dark)
}
