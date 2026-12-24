//
//  ScheduleStep.swift
//  Superset
//
//  How often: the last step, and a page in settings. On fixed weekdays, or a number of days after the last time.
//

import SwiftUI

struct ScheduleStep<Action: View>: View {
    @Bindable var draft: WorkoutDraft
    /// The button at the bottom.
    @ViewBuilder let action: Action
    @State private var height: CGFloat = 0

    private var name: String { draft.name.trimmed }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxl) {
                tabs.padding(.horizontal, Theme.Spacing.xl)
                // Both stay on the page, so the number wheel keeps its place and the
                // height doesn't change.
                ZStack(alignment: .topLeading) {
                    page(.weekdays) {
                        question(.weekdays)
                        weekdays.padding(.top, Theme.Spacing.sm)
                        result(draft.weekdays.isEmpty ? nil : .weekdays(draft.weekdays))
                    }
                    page(.interval) {
                        question(.interval)
                        interval.padding(.top, Theme.Spacing.lg)
                        result(.every(days: draft.interval))
                    }
                }
            }
            .padding(.top, Theme.Spacing.xl)
            .padding(.bottom, Theme.Spacing.xxxl)
            // Near the thumb while there's room, scrolling when there isn't.
            .frame(minHeight: height, alignment: .bottom)
        }
        .scrollBounceBehavior(.basedOnSize)
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        .leavesRoomForTopBar()
        .stepActions(alignment: .leading, margin: Theme.Spacing.xl) { action }
        .sensoryFeedback(.impact(weight: .medium), trigger: draft.weekdays)
        .sensoryFeedback(.impact(weight: .medium), trigger: draft.scheduleKind)
    }

    private func strong(_ text: String) -> Text {
        Text(text).fontWeight(.semibold).foregroundStyle(Theme.Colors.textPrimary)
    }

    private var tabs: some View {
        HStack(spacing: Theme.Spacing.md) {
            ForEach(WorkoutDraft.ScheduleKind.allCases, id: \.self) { kind in
                let isSelected = draft.scheduleKind == kind
                Button { withAnimation(Theme.Motion.page) { draft.scheduleKind = kind } } label: {
                    Text(kind == .weekdays ? "Weekdays" : "Frequency")
                        .textStyle(.callout)
                        .foregroundStyle(isSelected ? Theme.Colors.textPrimary : Theme.Colors.textSecondary)
                        .padding(.vertical, Theme.Spacing.xxs)
                        .overlay(alignment: .bottom) {
                            (isSelected ? Theme.Colors.accent : Theme.Colors.separator)
                                .frame(height: Theme.Size.border)
                        }
                        // Easier to hit than it looks.
                        .contentShape(.rect.inset(by: -Theme.Spacing.xs))
                }
                .buttonStyle(InstantButtonStyle())
                .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }

    /// One tab's content, as wide as the screen. The other one waits beside it, on the side
    /// its tab is on.
    private func page(
        _ kind: WorkoutDraft.ScheduleKind, @ViewBuilder content: () -> some View
    ) -> some View {
        let isShown = draft.scheduleKind == kind
        let side: CGFloat = isShown ? 0 : (kind == .weekdays ? -1 : 1)
        return VStack(alignment: .leading, spacing: 0, content: content)
            .padding(.horizontal, Theme.Spacing.xl)
            .frame(maxWidth: .infinity, alignment: .leading)
            // Moves as one piece. The chips refuse animations of their own and would jump ahead.
            .geometryGroup()
            .visualEffect { page, space in page.offset(x: side * space.size.width) }
            .allowsHitTesting(isShown)
            .accessibilityHidden(!isShown)
    }

    /// Both take the room of the longest one, so what's below is at the same height on both tabs.
    private func question(_ kind: WorkoutDraft.ScheduleKind) -> some View {
        ZStack(alignment: .topLeading) {
            questionText(kind == .weekdays ? .interval : .weekdays).hidden()
            questionText(kind)
        }
        .textStyle(.callout)
        .fontWeight(.regular)
        .foregroundStyle(Theme.Colors.textSecondary)
        .lineLimit(3)
    }

    private func questionText(_ kind: WorkoutDraft.ScheduleKind) -> Text {
        switch kind {
        case .weekdays: Text("Which \(strong("days of the week")) do you want to keep for \(name) workouts?")
        case .interval: Text("How many \(strong("days")) do you want from one \(name) workout to the next?")
        }
    }

    private var weekdays: some View {
        FlowLayout(spacing: Theme.Spacing.sm, lineSpacing: Theme.Spacing.md) {
            ForEach(Schedule.week(), id: \.self) { day in
                let isSelected = draft.weekdays.contains(day)
                Button(Calendar.current.weekdaySymbols[day - 1]) { draft.weekdays.formSymmetricDifference([day]) }
                    .buttonStyle(ChipButtonStyle(isSelected: isSelected, isOnSurface: false))
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
            }
        }
    }

    private var interval: some View {
        let rowHeight = Theme.Size.wheelNumber
        // Together with the space above it as tall as three rows of weekdays.
        let height = 3 * Theme.Size.pillHeight + 2 * Theme.Spacing.md - (Theme.Spacing.lg - Theme.Spacing.sm)

        return SnapWheel(
            items: Array(Schedule.intervals), selection: $draft.interval, rowHeight: rowHeight,
            height: height, slotTop: (height - rowHeight) / 2, dimmed: 0.15,
            speedsUp: true
        ) { days in
            Text(days, format: .number)
                .textStyle(.displayXL)
                .centersCapitals(of: .displayXL)
                .foregroundStyle(Theme.Colors.textPrimary)
        }
        .overlay {
            VStack {
                Theme.Colors.borderSubtle.frame(height: Theme.Size.border)
                Spacer()
                Theme.Colors.borderSubtle.frame(height: Theme.Size.border)
            }
            // Nearly to the edges of the screen, wider than the text.
            .padding(.horizontal, Theme.Spacing.xs - Theme.Spacing.xl)
            .allowsHitTesting(false)
        }
        // VoiceOver gets one plain element to swipe up and down on instead.
        .accessibilityRepresentation {
            Text("Days")
                .accessibilityValue("\(draft.interval)")
                .accessibilityAdjustableAction { direction in
                    let days = draft.interval + (direction == .increment ? 1 : -1)
                    if Schedule.intervals.contains(days) { draft.interval = days }
                }
        }
    }

    private func result(_ schedule: Schedule?) -> some View {
        let text = schedule.map {
            Text("Repeats \(Text($0.phrase()).foregroundStyle(Theme.Colors.textPrimary))")
        } ?? Text("Pick the days it repeats on, or none")
        return text
            .textStyle(.caption)
            .foregroundStyle(Theme.Colors.textSecondary)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, Theme.Spacing.xxxl)
    }
}
