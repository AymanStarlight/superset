//
//  ExerciseInfoPage.swift
//  Superset
//
//  Everything about one exercise: what it is, how it's done, what you did so far and what
//  resembles it. Sections without anything to say are left out.
//

import SwiftData
import SwiftUI

struct ExerciseInfoPage: View {
    let page: InfoPage
    /// From the chooser: variations can be ticked here too.
    let selection: ExerciseSelection?
    let onOpen: (InfoPage) -> Void

    @Environment(\.weightUnit) private var unit
    @State private var isPickingRest = false

    private var exercise: Exercise { page.exercise }
    private static let rowGap = Theme.Spacing.md

    var body: some View {
        let info = exercise.info

        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                PageTitle(title: exercise.name, subtitle: "A Superset library exercise")
                if let info {
                    paragraph(info.about)
                        .padding(.bottom, Theme.Spacing.xs)
                }
                PageDivider()
                VStack(spacing: 0) {
                    row("Notes", "Your thoughts about this exercise", icon: .notes) {
                        onOpen(InfoPage(.notes, exercise))
                    }
                    if let rest = page.place?.restSeconds {
                        row("Rest timer", RestSetting.summary(rest), icon: .restTimer) { isPickingRest = true }
                    }
                }
                .padding(.vertical, -Self.rowGap / 2)
                PageDivider()
                if let info {
                    howToPerform(info)
                    PageDivider()
                }
                trends
                PageDivider()
                variations
                tags
            }
            .padding(.horizontal, Theme.Spacing.screenMargin)
            .padding(.bottom, Theme.Spacing.xxxl)
        }
        // Edge to edge, because the wheel needs its own drags.
        .bottomSheet(isPresented: $isPickingRest, isEdgeToEdge: true) {
            RestPicker(name: exercise.name, seconds: page.place?.restSeconds ?? RestSetting().seconds) { seconds in
                page.place?.setRest(seconds)
                isPickingRest = false
            }
            .padding(.top, Theme.Spacing.xxxl)
            .padding(.bottom, Theme.Spacing.lg)
        }
    }

    private func section(_ title: String, @ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
            Text(title)
                .textStyle(.title3)
                .foregroundStyle(Theme.Colors.textPrimary)
                .accessibilityAddTraits(.isHeader)
            content()
        }
        .padding(.vertical, Theme.Spacing.md)
    }

    private func paragraph(_ text: String) -> some View {
        Text(text)
            .lineHeight(.multiple(factor: 1.45))
            .textStyle(.caption)
            .foregroundStyle(Theme.Colors.textPrimary)
    }

    private func row(_ title: String, _ subtitle: String, icon: Icon, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            ListRow(title: title, subtitle: subtitle) { RowBadge(icon: icon, style: .plain) } trailing: { RowArrow() }
                // Rows share the gap between them, so all of it can be tapped.
                .padding(.vertical, Self.rowGap / 2)
                .contentShape(.rect)
        }
        .buttonStyle(RowButtonStyle())
    }

    // MARK: - How to perform

    private func howToPerform(_ info: ExerciseInfo) -> some View {
        section("How to perform") {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                ForEach(Array(info.steps.enumerated()), id: \.offset) { index, step in
                    HStack(spacing: Theme.Spacing.md) {
                        StepNumber(number: index + 1)
                        paragraph(step)
                    }
                    .accessibilityElement(children: .combine)
                }
            }
            if let picture = info.picture {
                ExercisePicture(name: picture)
                    .padding(.top, Theme.Spacing.md)
            }
        }
    }

    // MARK: - Trends

    private var trends: some View {
        let totals = exercise.totals
        return section("Trends") {
            row("Progress", "View back your logs so far", icon: .progress) {
                onOpen(InfoPage(.progress, exercise))
            }
            .padding(.vertical, -Self.rowGap / 2)
            VStack(spacing: Theme.Spacing.sm) {
                total("Times logged", totals.timesLogged.formatted())
                total("Weight lifted", SetFormatting.totalWeight(totals.weightKg, in: unit))
                total("Number of sets", totals.sets.formatted())
                total("Number of reps", totals.reps.formatted())
            }
        }
    }

    private func total(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: Theme.Spacing.md) {
            Text(label)
                .foregroundStyle(Theme.Colors.textSecondary)
            Spacer(minLength: 0)
            Text(value)
                .fontWeight(.semibold)
                .foregroundStyle(Theme.Colors.textPrimary)
        }
        .textStyle(.caption)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Variations and tags

    @ViewBuilder private var variations: some View {
        let variations = exercise.variations
        if !variations.isEmpty {
            section("Variations") {
                VStack(spacing: 0) {
                    ForEach(variations) { variation in
                        ExerciseChoiceRow(exercise: variation, relatedTo: exercise, selection: selection, gap: Self.rowGap) {
                            onOpen(InfoPage(.info, variation))
                        }
                    }
                }
                .padding(.vertical, -Self.rowGap / 2)
            }
        }
    }

    @ViewBuilder private var tags: some View {
        let tags = exercise.tags
        if !tags.isEmpty {
            section("Tags") {
                FlowLayout(spacing: Theme.Spacing.sm, lineSpacing: Theme.Spacing.md) {
                    ForEach(tags, id: \.self) { tag in
                        Text(tag)
                            .textStyle(.label)
                            .foregroundStyle(Theme.Colors.textPrimary)
                            .padding(.horizontal, Theme.Spacing.lg)
                            .frame(minHeight: Theme.Size.pillHeight)
                            .background(Theme.Colors.surfaceRaised, in: .capsule)
                    }
                }
            }
        }
    }
}

private struct StepNumber: View {
    let number: Int

    var body: some View {
        Text("\(number)")
            .textStyle(.label)
            .foregroundStyle(Theme.Colors.textPrimary)
            .fitsFixedBox()
            .frame(width: Theme.Size.stepNumber, height: Theme.Size.stepNumber)
            .overlay { Circle().strokeBorder(Theme.Colors.borderStrong, lineWidth: Theme.Size.border) }
    }
}

/// The start and end pose. Two layers, drawn by design/exercises/generate.py, so the colors
/// come from the theme and anything can go behind them.
private struct ExercisePicture: View {
    let name: String

    var body: some View {
        ZStack {
            Image("\(name).body").foregroundStyle(Theme.Colors.figure)
            Image("\(name).lines").foregroundStyle(Theme.Colors.textPrimary)
        }
        .frame(maxWidth: .infinity)
        // The steps say the same in words.
        .accessibilityHidden(true)
    }
}

extension OpenExercise {
    var exercise: Exercise? { logged?.exercise ?? planned?.exercise }

    /// A length of its own, not the workout's or the app's.
    var restSeconds: Int? {
        if let logged { logged.restSeconds } else { planned?.restSeconds }
    }

    func setRest(_ seconds: Int) {
        if let logged {
            logged.session?.chooseRest(seconds, for: logged)
            logged.modelContext?.saveNow()
        } else if let planned {
            planned.restSeconds = seconds
            planned.isRestChosen = true
            planned.modelContext?.saveNow()
        }
    }
}

private struct InfoPreview: View {
    let name: String
    var isInWorkout = false
    @Query private var exercises: [Exercise]
    @Query private var plans: [WorkoutExercise]

    var body: some View {
        if let exercise = exercises.first(where: { $0.name == name }) {
            ExerciseInfoPage(page: InfoPage(.info, exercise, place: place(of: exercise)), selection: isInWorkout ? nil : ExerciseSelection()) { _ in }
                .background(Theme.Colors.canvas)
        }
    }

    private func place(of exercise: Exercise) -> OpenExercise? {
        guard isInWorkout, let planned = plans.first(where: { $0.exercise == exercise }) else { return nil }
        planned.restSeconds = 90
        return OpenExercise(planned: planned)
    }
}

#Preview("From the list") {
    InfoPreview(name: "Arnold press")
        .modelContainer(PreviewData.makeContainer())
        .preferredColorScheme(.dark)
}

#Preview("In a workout") {
    InfoPreview(name: "Bench press", isInWorkout: true)
        .modelContainer(PreviewData.makeContainer())
        .preferredColorScheme(.dark)
}

#Preview("End of the page") {
    InfoPreview(name: "Incline bench press")
        .defaultScrollAnchor(.bottom)
        .modelContainer(PreviewData.makeContainer())
        .preferredColorScheme(.dark)
}
