//
//  MusclesStep.swift
//  Superset
//
//  Only for a custom workout: which muscles it trains. None is fine too.
//

import SwiftUI

struct MusclesStep: View {
    let draft: WorkoutDraft

    /// "Full body" is a type of its own.
    private let muscles = MuscleGroup.allCases.filter { $0 != .fullBody }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxxl) {
                StepTitle(title: "Muscles", subtitle: "Pick as many as you like, or none")
                FlowLayout(spacing: Theme.Spacing.sm, lineSpacing: Theme.Spacing.md) {
                    ForEach(muscles, id: \.self) { muscle in
                        let isSelected = draft.muscles.contains(muscle)
                        Button(muscle.name) { draft.muscles.formSymmetricDifference([muscle]) }
                            .buttonStyle(ChipButtonStyle(isSelected: isSelected, isOnSurface: false))
                            .accessibilityAddTraits(isSelected ? .isSelected : [])
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Theme.Spacing.screenMargin)
            .padding(.bottom, Theme.Spacing.xl)
        }
        .scrollBounceBehavior(.basedOnSize)
        .leavesRoomForTopBar()
        .stepActions(alignment: .leading) { StepButton(title: "Continue", action: draft.goOn) }
        .sensoryFeedback(.impact(weight: .medium), trigger: draft.muscles)
    }
}

extension View {
    /// The buttons at the bottom of a step. They ride up with the keyboard.
    func stepActions(
        alignment: Alignment, margin: CGFloat = Theme.Spacing.screenMargin,
        bottom: CGFloat = Theme.Spacing.xxxl, @ViewBuilder _ buttons: () -> some View
    ) -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            buttons()
                .frame(maxWidth: .infinity, alignment: alignment)
                .padding(.horizontal, margin)
                .padding(.top, Theme.Spacing.sm)
                .padding(.bottom, bottom)
                .background(Theme.Colors.canvas)
        }
    }
}
