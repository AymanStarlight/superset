//
//  KindStep.swift
//  Superset
//
//  First step: what the workout is for. Scroll a type into the slot, or tap it.
//

import SwiftUI

struct KindStep: View {
    @Bindable var draft: WorkoutDraft
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        VStack(spacing: 0) {
            // Not an inset: the wheel does its own math from its very top.
            Color.clear.frame(height: PageTopBar.height)
            GeometryReader { space in wheel(height: space.size.height) }
            Theme.Colors.borderSubtle.frame(height: Theme.Size.border)
            summary
        }
    }

    private func wheel(height: CGFloat) -> some View {
        let rowHeight = Theme.Size.wheelLine
        // A third of the way down, with only whole rows above it.
        let slotTop = max(1, (height * 0.32 / rowHeight).rounded()) * rowHeight

        return SnapWheel(
            items: WorkoutKind.allCases, selection: $draft.kind, rowHeight: rowHeight,
            height: height, slotTop: slotTop, closesSheet: true, onConfirm: draft.goOn
        ) { kind in
            Text(kind.name)
                .textStyle(.option)
                .foregroundStyle(Theme.Colors.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .centersCapitals(of: .option)
                // Clear of the button.
                .padding(.trailing, Theme.Size.iconButton + Theme.Spacing.md)
        }
        .overlay(alignment: .top) {
            slot
                .frame(height: rowHeight)
                .offset(y: slotTop)
        }
        .padding(.horizontal, Theme.Spacing.xl)
        .clipped()
    }

    private var slot: some View {
        ZStack {
            VStack {
                Theme.Colors.borderSubtle.frame(height: Theme.Size.border)
                Spacer()
                Theme.Colors.borderSubtle.frame(height: Theme.Size.border)
            }
            .allowsHitTesting(false)
            CircleIconButton(icon: .close, label: "Continue with \(draft.kind.name)", isOn: true, rotation: .degrees(-90), action: draft.goOn)
                .frame(maxWidth: .infinity, alignment: .trailing)
        }
    }

    private var summary: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xxs) {
            title
                .textStyle(.callout)
                .foregroundStyle(Theme.Colors.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
            Text(draft.kind.summary)
                .textStyle(.caption)
                .foregroundStyle(Theme.Colors.textSecondary)
                // Always the same height, so the wheel above never moves.
                .lineLimit(typeSize > .large ? 2 : 1, reservesSpace: true)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, Theme.Spacing.xl)
        .padding(.top, Theme.Spacing.lg)
        .padding(.bottom, Theme.Spacing.xxl)
        .accessibilityElement(children: .combine)
    }

    private var title: Text {
        let name = Text(draft.kind.name).foregroundStyle(Theme.Colors.textPrimary)
        return switch draft.kind {
        case .custom: Text("Create from scratch").foregroundStyle(Theme.Colors.textPrimary)
        case .upperBody: Text("Create an \(name) workout")
        default: Text("Create a \(name) workout")
        }
    }
}
