//
//  ExerciseChooser.swift
//  Superset
//
//  The A–Z list of exercises: tick the ones a workout should have, which counts at
//  once, or pick one replacement. Doesn't know about workouts: whoever shows it owns the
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
    /// What the workout had when the chooser opened. A copy, because the workout changes
    /// while the page is still there.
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

    /// What the workout has while choosing. Something that was already in it stays until you
    /// leave, so ticking it again brings back its sets instead of three empty ones.
    var beforeLeaving: [Exercise] { current + exercises.filter { !current.contains($0) } }

    /// The workout now has exactly these.
    func settle() { current = exercises }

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
    let search: ExerciseSearch
    let onOpen: (Exercise) -> Void

    /// Shows only exercises for these. Ticks on hidden exercises stay.
    @State private var muscles: Set<MuscleGroup>
    @State private var isChoosingMuscle = false
    /// A search looks through everything. The filter it took away comes back after it.
    @State private var musclesBeforeSearch: Set<MuscleGroup> = []
    @State private var pull = RevealPull()
    @State private var searchFieldHeight = Theme.Size.searchField
    @FocusState private var isTyping: Bool
    @Query(filter: #Predicate<Exercise> { !$0.isArchived }) private var exercises: [Exercise]

    init(selection: ExerciseSelection, search: ExerciseSearch, onOpen: @escaping (Exercise) -> Void) {
        self.selection = selection
        self.search = search
        self.onOpen = onOpen
        _muscles = State(initialValue: selection.targets)
    }

    var body: some View {
        let query = search.query
        let shown = Self.exercises(exercises, for: muscles, matching: query)
        let sections = Self.sections(of: shown)

        ScrollViewReader { scroll in
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // Outside the lazy stack, so the search field is always there to type in.
                    top(count: shown.count)
                        .id(Self.top)
                    list(sections, query: query)
                }
                .padding(.horizontal, Theme.Spacing.screenMargin)
                .pullsToReveal(pull)
            }
            // Not `scrollDismissesKeyboard`: that does nothing with a real keyboard connected.
            .onScrollPhaseChange { _, phase in
                if phase == .interacting { isTyping = false }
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
                MuscleFilterBar(muscles: $muscles, count: shown.count, isSearching: query != nil) { isChoosingMuscle = true }
            }
            .onChange(of: muscles) { scroll.scrollTo(Self.top, anchor: .top) }
            .onChange(of: search.isOpen) {
                pull.isOpen = search.isOpen
                // From the button, somewhere down the list.
                if search.isOpen { scroll.scrollTo(Self.top, anchor: .top) }
                isTyping = search.isOpen
            }
        }
        // The keyboard covers the filter bar, instead of pushing it up into the letters.
        .ignoresSafeArea(.keyboard, edges: .bottom)
        // The keyboard went away by itself: a scroll, a page on top, the sheet being pulled.
        .onChange(of: isTyping) {
            if !isTyping { withAnimation(Theme.Motion.slow) { search.close() } }
        }
        .onChange(of: search.query == nil) { _, isOver in
            if isOver {
                if muscles.isEmpty { muscles = musclesBeforeSearch }
            } else {
                musclesBeforeSearch = muscles
                muscles = []
            }
        }
        .onAppear { pull.onReveal = search.open }
        .bottomSheet(isPresented: $isChoosingMuscle) {
            MuscleFilterSheet(muscles: Self.muscles(in: exercises), selected: muscles) { choice in
                muscles = choice
                isChoosingMuscle = false
            }
        }
        // Not when typing takes the filter away.
        .sensoryFeedback(trigger: muscles) { _, _ in search.isOpen ? nil : .impact(weight: .medium) }
        .containerBackground(Theme.Colors.canvas, for: .navigation)
        .toolbarVisibility(.hidden, for: .navigationBar)
        .sensoryFeedback(.impact(weight: .medium), trigger: selection.exercises)
    }

    /// The title, with the search field hanging above it, behind the top bar.
    private func top(count: Int) -> some View {
        let room = Theme.Spacing.md + searchFieldHeight + Theme.Spacing.xl

        return header(count: count)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.trailing, Self.stripRoom)
            .padding(.bottom, Theme.Spacing.xxxl)
            .padding(.top, search.isOpen ? room : 0)
            .overlay(alignment: .top) {
                SearchField(
                    text: Bindable(search).text, label: "Search exercises", pull: pull, isOpen: search.isOpen,
                    isFocused: $isTyping,
                    onSubmit: { withAnimation(Theme.Motion.slow) { search.close() } },
                    onClear: { withAnimation(Theme.Motion.slow) { search.clear() } }
                )
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { searchFieldHeight = $0 }
                .offset(y: Theme.Spacing.md - (search.isOpen ? 0 : room))
                .allowsHitTesting(search.isOpen)
                .accessibilityHidden(!search.isOpen)
            }
            .onChange(of: room, initial: true) { pull.threshold = room }
    }

    /// Letters and rows sit directly in the lazy stack, not in a stack per letter: `scrollTo`
    /// can't find a row inside a group that isn't built yet. That's why the gaps are padding
    /// below each item.
    private func list(_ sections: [LetterSection], query: SearchQuery?) -> some View {
        LazyVStack(alignment: .leading, spacing: 0) {
            ForEach(sections, id: \.letter) { section in
                letterTitle(section.letter)
                    .padding(.trailing, Self.stripRoom)
                    .padding(.bottom, Theme.Spacing.xl + Theme.Spacing.xxs - Self.rowGap / 2)
                    .id(section.letter)
                ForEach(section.exercises) { exercise in
                    ExerciseChoiceRow(
                        exercise: exercise, query: query, selection: selection, gap: Self.rowGap, trailingRoom: Self.stripRoom
                    ) {
                        // Otherwise iOS brings the keyboard back by itself on the way back.
                        isTyping = false
                        onOpen(exercise)
                    }
                    // Its checkbox never animates, so it would jump ahead of the row.
                    .geometryGroup()
                    .padding(.bottom, exercise == section.exercises.last ? Theme.Spacing.xxxl - Self.rowGap / 2 : 0)
                    .id(exercise.id)
                }
            }
        }
    }

    private func header(count: Int) -> some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text(selection.replacing == nil ? "Add exercises" : "Replace exercise")
                .textStyle(.headline)
                .accessibilityAddTraits(.isHeader)
            Text(search.query.map { Self.summary(of: $0, count: count) } ?? hint)
                .textStyle(.caption)
        }
        .foregroundStyle(Theme.Colors.textPrimary)
        .padding(.bottom, Theme.Spacing.xxs)
    }

    static func summary(of query: SearchQuery, count: Int) -> String {
        let exercises = count == 0 ? "No exercises" : count == 1 ? "1 exercise" : "\(count) exercises"
        return "\(exercises) matching on \"\(query.text.lowercased())\""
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

    /// All of them, or the ones that train any of `muscles` and match the search.
    static func exercises(
        _ exercises: [Exercise], for muscles: Set<MuscleGroup>, matching query: SearchQuery? = nil
    ) -> [Exercise] {
        exercises.filter { exercise in
            (muscles.isEmpty || !muscles.isDisjoint(with: exercise.muscleGroups)) && query?.matches(exercise.name) != false
        }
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
        ExerciseChooser(selection: ExerciseSelection(), search: ExerciseSearch()) { _ in }
    }
    .modelContainer(PreviewData.makeContainer())
    .preferredColorScheme(.dark)
}

#Preview("Searching") {
    @Previewable @State var search = ExerciseSearch()
    NavigationStack {
        ExerciseChooser(selection: ExerciseSelection(), search: search) { _ in }
    }
    .modelContainer(PreviewData.makeContainer())
    .preferredColorScheme(.dark)
    .onAppear {
        search.text = "Single leg press"
        search.open()
    }
}
