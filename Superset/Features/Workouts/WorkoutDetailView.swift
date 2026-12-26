//
//  WorkoutDetailView.swift
//  Superset
//
//  A workout, on a panel: first its plan, with a Start button, then the session
//  in progress. Starting changes what the panel shows; the panel itself stays
//  (ADR 0009), and from then on it folds into a bar (ADR 0015). Tapping an exercise pushes a page with its sets.
//

import SwiftData
import SwiftUI

struct WorkoutDetailView: View {
    let workout: Workout
    /// False while another workout is in progress.
    let canStart: Bool
    /// What this is on.
    let panel: DockPanelMotion
    /// Called when the page changes: the exercise that's open, or nil for the list.
    let onPageChange: (SessionExercise?) -> Void
    /// Ending is the caller's job: the panel shows the session until it has closed.
    let onEnd: (Session, FinishChoice) -> Void
    /// So is deleting the workout, for the same reason.
    let onDelete: () -> Void
    /// Shared with the page behind this panel.
    let settingsOpenness: SheetOpenness

    /// The workout in progress. nil shows the plan.
    @State private var session: Session?
    @Environment(\.restSetting) private var rest
    @State private var isInSettings = false
    /// Confirmed in the settings; passed on once those have closed.
    @State private var isDeleting = false
    @State private var isChoosingExercises = false
    @State private var selection = ExerciseSelection()
    @State private var search = ExerciseSearch()
    /// Gives the workout the chosen exercises: at every tick, or on Done for a replacement.
    @State private var useChosen: ([Exercise]) -> Void = { _ in }
    @State private var openExercise: OpenExercise?
    /// Shared by the pushed pages: only one is ever open.
    @State private var pagePosition = PagePosition()
    @State private var pageAction = WorkoutTopBar.PageAction.none
    /// The pages about an exercise, on top of either.
    @State private var infos = InfoPages()
    @State private var menus = PopupMenuState()
    @State private var start = StartRequest()
    /// The row showing its swipe buttons.
    @State private var swipedRow: PersistentIdentifier?
    @State private var finishStep: FinishStep?
    /// Chosen in the finish sheets; carried out once that has closed.
    @State private var pendingEnd: FinishChoice?
    @State private var screenBottomInset: CGFloat = 0
    @State private var sessionBarHeight: CGFloat = 0

    /// `page` opens a running workout on one of its exercises.
    init(
        workout: Workout, canStart: Bool = true, page: SessionExercise? = nil, panel: DockPanelMotion,
        settingsOpenness: SheetOpenness = SheetOpenness(),
        onPageChange: @escaping (SessionExercise?) -> Void = { _ in },
        onEnd: @escaping (Session, FinishChoice) -> Void,
        onDelete: @escaping () -> Void
    ) {
        self.workout = workout
        self.canStart = canStart
        self.panel = panel
        self.settingsOpenness = settingsOpenness
        self.onPageChange = onPageChange
        self.onEnd = onEnd
        self.onDelete = onDelete
        _session = State(initialValue: workout.sessions.first(where: \.isActive))
        _openExercise = State(initialValue: page.map(OpenExercise.init(logged:)))
        _pageAction = State(initialValue: page == nil ? .none : .info)
    }

    var body: some View {
        // The stack is inside the panel's chrome, so the top bar stays put while
        // the chooser slides in.
        NavigationStack { content }
            // Outside the stack, so the bar stays put while pages slide.
            .overlay(alignment: .bottom) { sessionBar }
            // For the pages inside that open a menu.
            .environment(menus)
            .environment(\.sessionBarHeight, showsSessionBar ? sessionBarHeight : 0)
            // The bar stays at the bottom instead of riding up on the keyboard.
            .ignoresSafeArea(.keyboard, edges: .bottom)
            .environment(\.screenBottomInset, screenBottomInset)
            .background {
                Color.clear
                    .onGeometryChange(for: CGFloat.self) { $0.safeAreaInsets.bottom } action: { screenBottomInset = $0 }
                    // The home indicator only.
                    .ignoresSafeArea(.keyboard)
            }
            .overlay(alignment: .top) {
                WorkoutTopBar(
                    page: pagePosition,
                    isPagePushed: isChoosingExercises || openExercise != nil,
                    pageAction: pageAction,
                    infos: infos,
                    selection: selection,
                    isInProgress: session != nil,
                    canStart: canStart && !workout.exercises.isEmpty,
                    onArrow: goBack,
                    onSettings: openSettings,
                    onStart: { begin() },
                    onFinish: { finishStep = .choose },
                    onDone: useSelection,
                    onSearch: { withAnimation(Theme.Motion.slow) { search.isOpen ? search.close() : search.open() } },
                    onInfo: openInfo
                )
            }
            .popupMenu($menus.menu)
            // Above an open menu, which belongs to one of its buttons.
            .overlay { searchBar }
            .freshSheet(isPresented: $isInSettings, onDismiss: { if isDeleting { onDelete() } }) {
                WorkoutSettingsView(workout: workout) {
                    isDeleting = true
                    isInSettings = false
                }
                // Also gives it the clear strip on top and closing speed of the others.
                .reportsOpenness(to: settingsOpenness)
            }
            .onChange(of: start.set) {
                guard let set = start.set else { return }
                start.set = nil
                begin(done: set)
            }
            .bottomSheet(item: $finishStep, onDismiss: endIfChosen) { step in
                switch step {
                case .choose:
                    let hasLoggedSets = session?.hasCompletedSets == true
                    FinishSessionSheet(hasLoggedSets: hasLoggedSets) { choice in
                        if choice == .discard, hasLoggedSets {
                            finishStep = .confirmDiscard
                        } else if choice == .log, let changes = session?.planChanges, !changes.isEmpty {
                            finishStep = .updatePlan(changes)
                        } else {
                            pendingEnd = choice
                            finishStep = nil
                        }
                    }
                case .confirmDiscard:
                    DiscardSessionSheet { discards in
                        pendingEnd = discards ? .discard : nil
                        finishStep = nil
                    }
                case .updatePlan(let changes):
                    UpdatePlanSheet(changes: changes) { updates in
                        pendingEnd = updates ? .logAndUpdatePlan : .log
                        finishStep = nil
                    }
                }
            }
            .asksAboutRest(in: session)
            .sensoryFeedback(trigger: session?.exercises.count ?? workout.exercises.count) { old, new in
                // The chooser gives its own at every tick.
                new < old && !isChoosingExercises ? .impact(weight: .medium) : nil
            }
            .onChange(of: openExercise?.logged?.persistentModelID, initial: true) { onPageChange(openExercise?.logged) }
            .onChange(of: selection.exercises) {
                if isChoosingExercises, isAdding { useChosen(selection.beforeLeaving) }
            }
            .onChange(of: isChoosingExercises) {
                // After a swipe back.
                if !isChoosingExercises {
                    withAnimation(Theme.Motion.slow) { finishAdding() }
                    search.close()
                }
                // Pulling down would close the workout and lose the replacement that was picked.
                panel.isLocked = isChoosingExercises && !isAdding
            }
            .onChange(of: panel.place) { if panel.place != .open { finishAdding() } }
    }

    private func goBack() {
        if infos.top != nil {
            infos.goBack()
        } else if isChoosingExercises {
            // Before the page moves, so nothing changes while it slides out.
            finishAdding()
            isChoosingExercises = false
        } else if openExercise != nil {
            openExercise = nil
        } else {
            panel.close()
        }
    }

    private func open(_ exercise: OpenExercise) {
        pageAction = .info
        openExercise = exercise
    }

    private func openInfo() {
        guard let openExercise, let exercise = openExercise.exercise else { return }
        infos.open(InfoPage(.info, exercise, place: openExercise))
    }

    private func openSettings() {
        swipedRow = nil
        isInSettings = true
    }

    // MARK: - Session

    /// Turns the plan on screen into a session. `done` is the set that was checked off.
    private func begin(done: Session.SetPlace? = nil) {
        guard canStart, session == nil, let context = workout.modelContext else { return }
        let started = Session.start(from: workout, in: context, done: done, rest: rest)
        context.saveNow()
        swipedRow = nil
        openExercise?.startLogging(started.orderedExercises.first { $0.order == done?.exercise })
        withAnimation(Theme.Motion.base) { session = started }
        openExercise?.followSuperset()
    }

    private func goToNext() {
        guard let next = session?.upNext(besides: openExercise?.logged) else { return }
        if let openExercise {
            if infos.top != nil {
                // Already the next one when the page about this one has slid away.
                openExercise.show(next)
                infos.close(downTo: 0)
            } else {
                withAnimation(Theme.Motion.page) { openExercise.show(next) }
            }
        } else {
            open(OpenExercise(logged: next))
        }
    }

    private func endIfChosen() {
        guard let pendingEnd, let session else { return }
        self.pendingEnd = nil
        onEnd(session, pendingEnd)
    }

    /// Choosing exercises gets the whole page.
    private var showsSessionBar: Bool { session != nil && !isChoosingExercises }

    private var sessionBar: some View {
        ZStack {
            if let session, showsSessionBar {
                SessionBar(
                    session: session,
                    openEntry: openExercise?.logged,
                    isOnList: openExercise == nil,
                    onNext: goToNext,
                    onFinish: { finishStep = .choose }
                )
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { sessionBarHeight = $0 }
                // One piece while it slides in, so nothing inside animates on its own.
                .geometryGroup()
                .transition(.move(edge: .bottom))
            }
        }
        .animation(Theme.Motion.slow, value: isChoosingExercises)
    }

    // MARK: - Exercises

    /// Opens the chooser: to add and remove exercises, or to replace the one in `row`.
    private func choose<C: ExerciseContainer>(for container: C, replacing row: C.Row? = nil) {
        selection.start(
            with: container.orderedExercises.compactMap(\.exercise), replacing: row?.exercise,
            // Not when replacing: that list opens at the current exercise, which may train something else.
            targets: row == nil ? workout.targets : []
        )
        useChosen = { chosen in
            if let row {
                if let exercise = chosen.first { container.replace(row, with: exercise) }
            } else {
                container.setExercises(chosen)
            }
            container.modelContext?.saveNow()
        }
        search.clear()
        swipedRow = nil
        pageAction = row == nil ? .adding : .done
        isChoosingExercises = true
    }

    private var searchBar: some View {
        GeometryReader { space in
            // With a real keyboard connected, there's none on screen to cover the filter.
            let isKeyboardUp = space.safeAreaInsets.bottom > screenBottomInset + 1

            if search.isOpen {
                SearchKeyboardBar(search: search, menus: menus) { text in
                    withAnimation(Theme.Motion.slow) { search.use(text) }
                } onHide: {
                    withAnimation(Theme.Motion.slow) { search.close() }
                }
                .padding(.bottom, isKeyboardUp ? 0 : MuscleFilterBar.height)
                .frame(maxHeight: .infinity, alignment: .bottom)
                // Gone quickly: until then it catches taps meant for the row behind it.
                .transition(.asymmetric(insertion: .opacity, removal: .opacity.animation(Theme.Motion.fast)))
            }
        }
    }

    /// Whether the chooser adds and removes, instead of finding a replacement.
    private var isAdding: Bool { selection.replacing == nil }

    /// Takes out what was unticked. New exercises are in the workout already.
    private func finishAdding() {
        guard isAdding, selection.exercises != selection.current else { return }
        useChosen(selection.exercises)
        selection.settle()
    }

    private func useSelection() {
        useChosen(selection.exercises)
        isChoosingExercises = false
    }

    private func openMenu<C: ExerciseContainer>(for row: C.Row, in container: C, from source: CGRect) {
        withAnimation(Theme.Motion.base) {
            menus.menu = PopupMenu(source: source, actions: [
                MenuAction(icon: .replace, title: "Replace") { choose(for: container, replacing: row) },
                MenuAction(icon: .remove, title: "Remove") { remove(row, from: container) },
            ])
        }
    }

    private func remove<C: ExerciseContainer>(_ row: C.Row, from container: C) {
        withAnimation(Theme.Motion.slow) { container.remove(row) }
        container.modelContext?.saveNow()
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xxl) {
                header
                exerciseList
                NotesField(label: "Workout notes", text: Bindable(workout).notes) {
                    workout.modelContext?.saveNow()
                }
            }
            .padding(.horizontal, Theme.Spacing.screenMargin)
            .padding(.bottom, Theme.Spacing.xxl)
        }
        .scrollDismissesKeyboard(.interactively)
        // Touching anything else closes an open row.
        .onScrollPhaseChange { _, phase in if phase == .interacting { swipedRow = nil } }
        .simultaneousGesture(TapGesture().onEnded { swipedRow = nil })
        .leavesRoomForTopBar()
        .leavesRoomForSessionBar()
        .containerBackground(Theme.Colors.canvas, for: .navigation)
        .toolbarVisibility(.hidden, for: .navigationBar)
        .allowsSwipeBack()
        .navigationDestination(isPresented: $isChoosingExercises) {
            AddExercisesPage(selection: selection, search: search, position: pagePosition, infos: infos)
        }
        .navigationDestination(item: $openExercise) { exercise in
            ExercisePage(open: exercise, position: pagePosition, menus: menus, start: start, infos: infos)
        }
    }

    private var exerciseList: some View {
        // Every row includes the half links around it, "Add exercises" too, so
        // its background is the same height everywhere. Here we take back the extra.
        let halfLink = Theme.Spacing.lg / 2

        return VStack(alignment: .leading, spacing: 0) {
            VStack(spacing: 0) {
                if let session {
                    rows(
                        of: session,
                        subtitle: { $0.progressText ?? Self.summary(of: $0.orderedSets.map(\.kind)) },
                        progress: { $0.progress },
                        onOpen: { open(OpenExercise(logged: $0)) }
                    )
                    .transition(.identity)
                } else {
                    rows(
                        of: workout,
                        subtitle: { Self.summary(of: $0.setKinds) },
                        progress: { _ in 0 },
                        onOpen: { open(OpenExercise(planned: $0)) }
                    )
                    .transition(.identity)
                }
            }
            // The session's rows take the plan's place at once, and move along with it.
            .geometryGroup()
            // A picked-up row passes over "Add exercises".
            .zIndex(1)
            addExercisesRow(halfLink: halfLink)
        }
        .padding(.vertical, -halfLink)
    }

    private func rows<C: ExerciseContainer>(
        of container: C, subtitle: @escaping (C.Row) -> String, progress: @escaping (C.Row) -> Double,
        onOpen: @escaping (C.Row) -> Void
    ) -> some View {
        WorkoutExerciseList(
            container: container,
            subtitle: subtitle,
            progress: progress,
            swipedRow: $swipedRow,
            onOpen: onOpen,
            onMore: { openMenu(for: $0, in: container, from: $1) },
            onReplace: { choose(for: container, replacing: $0) },
            onRemove: { remove($0, from: container) }
        )
    }

    private func addExercisesRow(halfLink: CGFloat) -> some View {
        Button {
            if let session { choose(for: session) } else { choose(for: workout) }
        } label: {
            ListRow(title: "Add exercises") {
                RowBadge(icon: .add)
            } trailing: {
                RowArrow()
            }
            .padding(.vertical, halfLink)
            .contentShape(.rect)
        }
        .buttonStyle(RowButtonStyle())
    }

    @ViewBuilder private var header: some View {
        if let session {
            VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
                SessionClock(start: session.startedAt)
                Text("\(Text(session.title).fontWeight(.semibold)) · In progress")
                    .textStyle(.caption)
                    .foregroundStyle(Theme.Colors.textPrimary)
                    .accessibilityAddTraits(.isHeader)
            }
            .transition(.blurReplace)
        } else {
            planHeader
                .transition(.blurReplace)
        }
    }

    private var planHeader: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text(workout.name)
                .textStyle(.headline)
                .foregroundStyle(Theme.Colors.textPrimary)
                .accessibilityAddTraits(.isHeader)
            Text(workout.exercises.isEmpty
                 ? "Set up this workout by adding some exercises to it"
                 : exerciseCount)
                .textStyle(.caption)
                .foregroundStyle(Theme.Colors.textPrimary)
        }
    }

    private var exerciseCount: String {
        workout.exercises.count == 1 ? "1 exercise" : "\(workout.exercises.count) exercises"
    }

    /// "1 warm-up · 2 sets · 1 drop"
    static func summary(of kinds: [SetKind]) -> String {
        let parts: [(SetKind, String, String)] = [
            (.warmup, "warm-up", "warm-ups"),
            (.normal, "set", "sets"),
            (.drop, "drop", "drops"),
        ]
        return parts.compactMap { kind, one, many in
            let count = kinds.count { $0 == kind }
            guard count > 0 else { return nil }
            return "\(count) \(count == 1 ? one : many)"
        }
        .joined(separator: " · ")
    }
}

/// The chooser, wired to a workout. A view of its own on purpose: SwiftUI rebuilds
/// a navigation destination on every update, and a chooser made right there gets a
/// new array and closure each time. That counts as a change and triggers the next
/// update, which froze the app. This only holds the same objects, so it stays equal.
private struct AddExercisesPage: View {
    let selection: ExerciseSelection
    let search: ExerciseSearch
    let position: PagePosition
    let infos: InfoPages

    var body: some View {
        ExerciseChooser(selection: selection, search: search) { infos.open(InfoPage(.info, $0)) }
            .reportsPosition(to: position)
            .opensInfoPages(infos, selection: selection)
    }
}

#Preview {
    let container = PreviewData.makeContainer()
    let workout = try! container.mainContext.fetch(FetchDescriptor<Workout>()).first!

    WorkoutDetailView(
        workout: workout, panel: DockPanelMotion(openness: SheetOpenness()), onEnd: { _, _ in }, onDelete: {}
    )
        .background(Theme.Colors.canvas)
        .modelContainer(container)
        .preferredColorScheme(.dark)
}
