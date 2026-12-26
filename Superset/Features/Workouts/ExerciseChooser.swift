//
//  ExerciseChooser.swift
//  Superset
//
//  The A–Z list of exercises: tick the ones a workout should have, or pick one
//  replacement. Doesn't know about workouts: whoever shows it owns the
//  selection, so a session can use it later too.
//

import SwiftData
import SwiftUI

/// The ticked exercises. New ones follow in the order they were tapped.
@Observable
final class ExerciseSelection {
    private(set) var exercises: [Exercise] = []
    /// The exercise to find a replacement for. When set, only one can be picked.
    private(set) var replacing: Exercise?
    /// What the workout had when the chooser opened. A copy, because Done changes
    /// the workout while the page is still sliding out.
    private(set) var current: [Exercise] = []
    /// The muscles to show first. Empty shows everything.
    private(set) var targets: Set<MuscleGroup> = []

    /// Call before showing the chooser. It opens on how things are now: the
    /// workout's exercises ticked, or the one being replaced selected.
    func start(with current: [Exercise], replacing exercise: Exercise? = nil, targets: [MuscleGroup] = []) {
        self.current = current
        self.targets = Set(targets)
        replacing = exercise
        exercises = exercise.map { [$0] } ?? current
    }

    /// Only an empty workout with nothing ticked has nothing to finish.
    var canFinish: Bool { !exercises.isEmpty || !current.isEmpty }

    func pick(_ exercise: Exercise) {
        if replacing != nil {
            // Like any radio button: tapping it again doesn't switch it off.
            exercises = [exercise]
        } else if exercises.contains(exercise) {
            exercises.removeAll { $0 == exercise }
        } else {
            exercises.append(exercise)
        }
    }
}

struct ExerciseChooser: View {
    let selection: ExerciseSelection
    let onOpen: (Exercise) -> Void

    /// Shows only exercises for these. Ticks on hidden exercises stay.
    @State private var muscles: Set<MuscleGroup>
    @State private var isChoosingMuscle = false
    @Query(filter: #Predicate<Exercise> { !$0.isArchived }) private var exercises: [Exercise]

    init(selection: ExerciseSelection, onOpen: @escaping (Exercise) -> Void) {
        self.selection = selection
        self.onOpen = onOpen
        _muscles = State(initialValue: selection.targets)
    }

    var body: some View {
        let shown = Self.exercises(exercises, for: muscles)
        let sections = Self.sections(of: shown)

        ScrollViewReader { scroll in
            ScrollView {
                // Letters and rows sit directly in the lazy stack, not in a stack per
                // letter: `scrollTo` can't find a row inside a group that isn't built yet.
                // That's why the gaps are padding below each item.
                LazyVStack(alignment: .leading, spacing: 0) {
                    header
                        .padding(.trailing, Self.stripRoom)
                        .padding(.bottom, Theme.Spacing.xxxl)
                        .id(Self.top)
                    ForEach(sections, id: \.letter) { section in
                        letterTitle(section.letter)
                            .padding(.trailing, Self.stripRoom)
                            .padding(.bottom, Theme.Spacing.xl + Theme.Spacing.xxs - Self.rowGap / 2)
                            .id(section.letter)
                        ForEach(section.exercises) { exercise in
                            ExerciseChoiceRow(exercise: exercise, selection: selection, gap: Self.rowGap, trailingRoom: Self.stripRoom) { onOpen(exercise) }
                                .padding(.bottom, exercise == section.exercises.last ? Theme.Spacing.xxxl - Self.rowGap / 2 : 0)
                                .id(exercise.id)
                        }
                    }
                }
                .padding(.horizontal, Theme.Spacing.screenMargin)
            }
            .scrollIndicators(.hidden)
            // Opens at the exercise being replaced. Making room for the top bar puts the
            // list back at the top, so anything earlier (`onAppear`, `task`) is undone.
            .onScrollGeometryChange(for: CGFloat.self) { $0.contentInsets.top } action: { _, _ in
                if let exercise = selection.replacing { scroll.scrollTo(exercise.id, anchor: .center) }
            }
            // Before the bars, so the strip is centered in the space between them.
            .overlay(alignment: .trailing) {
                SectionIndex(available: sections.map(\.letter)) { scroll.scrollTo($0, anchor: .top) }
            }
            .leavesRoomForTopBar()
            .safeAreaInset(edge: .bottom, spacing: 0) {
                MuscleFilterBar(muscles: $muscles, count: shown.count) { isChoosingMuscle = true }
            }
            .onChange(of: muscles) { scroll.scrollTo(Self.top, anchor: .top) }
        }
        .bottomSheet(isPresented: $isChoosingMuscle) {
            MuscleFilterSheet(muscles: Self.muscles(in: exercises), selected: muscles) { choice in
                muscles = choice
                isChoosingMuscle = false
            }
        }
        .sensoryFeedback(.impact(weight: .medium), trigger: muscles)
        .containerBackground(Theme.Colors.canvas, for: .navigation)
        .toolbarVisibility(.hidden, for: .navigationBar)
        .sensoryFeedback(.impact(weight: .medium), trigger: selection.exercises)
    }

    private var header: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text(selection.replacing == nil ? "Add exercises" : "Replace exercise")
                .textStyle(.headline)
                .accessibilityAddTraits(.isHeader)
            Text(hint)
                .textStyle(.caption)
        }
        .foregroundStyle(Theme.Colors.textPrimary)
        .padding(.bottom, Theme.Spacing.xxs)
    }

    private var hint: String {
        if let replacing = selection.replacing {
            selection.exercises.first.flatMap { $0 == replacing ? nil : "\($0.name) selected" } ?? "Pick one to replace \(replacing.name)"
        } else {
            selection.exercises.isEmpty ? "Pick the ones you want to add" : "\(selection.exercises.count) selected"
        }
    }

    private func letterTitle(_ letter: String) -> some View {
        Text(letter)
            .textStyle(.title2)
            .foregroundStyle(Theme.Colors.textPrimary)
            .frame(maxWidth: .infinity, alignment: .trailing)
            .accessibilityAddTraits(.isHeader)
    }

    private static let top = "top"
    /// For the letter strip. Inside the rows, so they light up from edge to edge.
    private static let stripRoom = Theme.Spacing.lg
    private static let rowGap = Theme.Spacing.lg

    /// All of them, or the ones that train any of `muscles`.
    static func exercises(_ exercises: [Exercise], for muscles: Set<MuscleGroup>) -> [Exercise] {
        guard !muscles.isEmpty else { return exercises }
        return exercises.filter { !muscles.isDisjoint(with: $0.muscleGroups) }
    }

    /// The muscles worth offering as a filter, A–Z. Ones without exercises are left
    /// out, so a filter never leads to an empty list.
    static func muscles(in exercises: [Exercise]) -> [MuscleGroup] {
        Set(exercises.flatMap(\.muscleGroups)).sorted { $0.name < $1.name }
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
        ExerciseChooser(selection: ExerciseSelection()) { _ in }
    }
    .modelContainer(PreviewData.makeContainer())
    .preferredColorScheme(.dark)
}
