//
//  ExerciseChooser.swift
//  Superset
//
//  Pick one or more exercises from the A–Z list. Doesn't know about workouts:
//  whoever shows it owns the selection, so a session can use it later too.
//

import SwiftData
import SwiftUI

/// The picked exercises, in the order they were tapped.
@Observable
final class ExerciseSelection {
    var exercises: [Exercise] = []

    func toggle(_ exercise: Exercise) {
        if let index = exercises.firstIndex(of: exercise) {
            exercises.remove(at: index)
        } else {
            exercises.append(exercise)
        }
    }
}

struct ExerciseChooser: View {
    /// Already in the workout. They're labelled, but can be picked again.
    var alreadyAdded: [Exercise] = []
    let selection: ExerciseSelection

    @Query(filter: #Predicate<Exercise> { !$0.isArchived }) private var exercises: [Exercise]

    var body: some View {
        let sections = Self.sections(of: exercises)

        ScrollViewReader { scroll in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: Theme.Spacing.xxxl) {
                    header
                    ForEach(sections, id: \.letter) { section in
                        sectionView(section).id(section.letter)
                    }
                }
                .padding(.bottom, Theme.Spacing.xxxl)
                .padding(.leading, Theme.Spacing.screenMargin)
                // Room for the letter strip.
                .padding(.trailing, Theme.Spacing.screenMargin + Theme.Spacing.lg)
            }
            .scrollIndicators(.hidden)
            .leavesRoomForTopBar()
            .overlay(alignment: .trailing) {
                SectionIndex(available: sections.map(\.letter)) { scroll.scrollTo($0, anchor: .top) }
            }
        }
        .containerBackground(Theme.Colors.canvas, for: .navigation)
        .toolbarVisibility(.hidden, for: .navigationBar)
        .sensoryFeedback(.impact(weight: .medium), trigger: selection.exercises)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text("Add exercises")
                .textStyle(.headline)
                .accessibilityAddTraits(.isHeader)
            Text(selection.exercises.isEmpty ? "Pick the ones you want to add" : "\(selection.exercises.count) selected")
                .textStyle(.caption)
        }
        .foregroundStyle(Theme.Colors.textPrimary)
        .padding(.bottom, Theme.Spacing.xxs)
    }

    private func sectionView(_ section: LetterSection) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.xl + Theme.Spacing.xxs) {
            Text(section.letter)
                .textStyle(.title2)
                .foregroundStyle(Theme.Colors.textPrimary)
                .frame(maxWidth: .infinity, alignment: .trailing)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: Theme.Spacing.lg) {
                ForEach(section.exercises) { row($0) }
            }
        }
    }

    private func row(_ exercise: Exercise) -> some View {
        let isSelected = selection.exercises.contains(exercise)

        return Button { selection.toggle(exercise) } label: {
            ListRow(title: exercise.name, subtitle: alreadyAdded.contains(exercise) ? "In this workout" : nil) {
                RowCheckbox(isOn: isSelected)
            }
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    struct LetterSection {
        let letter: String
        let exercises: [Exercise]
    }

    /// Groups exercises under their first letter, both sorted A–Z.
    static func sections(of exercises: [Exercise]) -> [LetterSection] {
        Dictionary(grouping: exercises) { SectionIndex.letter(for: $0.name) }
            .map { letter, group in
                LetterSection(
                    letter: letter,
                    exercises: group.sorted { $0.name.localizedStandardCompare($1.name) == .orderedAscending }
                )
            }
            .sorted { $0.letter < $1.letter }
    }
}

#Preview {
    NavigationStack {
        ExerciseChooser(selection: ExerciseSelection())
    }
    .modelContainer(PreviewData.makeContainer())
    .preferredColorScheme(.dark)
}
