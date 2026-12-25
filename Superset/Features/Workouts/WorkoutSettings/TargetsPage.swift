//
//  TargetsPage.swift
//  Superset
//
//  What an existing workout is for: any combination of types. The Update button is in the
//  sheet's top bar.
//

import SwiftUI

struct TargetsPage: View {
    let draft: WorkoutDraft

    var body: some View {
        ScrollView {
            VStack(spacing: Theme.Spacing.md) {
                ForEach(WorkoutKind.selectable, id: \.self, content: row)
            }
            .padding(.horizontal, Theme.Spacing.screenMargin)
            .padding(.top, Theme.Spacing.xxl)
            .padding(.bottom, Theme.Spacing.md)
        }
        .leavesRoomForTopBar()
        .safeAreaInset(edge: .bottom, spacing: 0) { explanation }
        .sensoryFeedback(.impact(weight: .medium), trigger: draft.targetKinds)
    }

    private func row(_ kind: WorkoutKind) -> some View {
        let isOn = draft.targetKinds.contains(kind)
        return Button {
            let ticked = Set(draft.targetKinds).symmetricDifference([kind])
            draft.targetKinds = WorkoutKind.selectable.filter(ticked.contains)
        } label: {
            ListRow(title: kind.name, subtitle: kind.summary) { RowCheckbox(isOn: isOn) }
        }
        .buttonStyle(InstantButtonStyle())
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private var explanation: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xs) {
            Text("We’ll suggest exercises for \(draft.targetKinds.phrase)")
                .textStyle(.label)
                .foregroundStyle(Theme.Colors.textPrimary)
            Text("Targets helps us streamline things for you when picking exercises from our library.")
                .lineHeight(.multiple(factor: 1.45))
                .textStyle(.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Theme.Spacing.xl)
        .padding(.top, Theme.Spacing.xl)
        .padding(.bottom, Theme.Spacing.xxl)
        .background(Theme.Colors.canvas)
        .overlay(alignment: .top) { Theme.Colors.borderSubtle.frame(height: Theme.Size.border) }
    }
}

#Preview {
    TargetsPage(draft: WorkoutDraft())
        .background(Theme.Colors.canvas)
        .preferredColorScheme(.dark)
}
