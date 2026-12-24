//
//  ExercisePage.swift
//  Superset
//
//  The sets of one exercise. It opens on the plan's sets and, once the workout
//  starts, carries on with the session's: same page, same scroll position.
//  Checking a set off in the plan starts the workout.
//

import SwiftData
import SwiftUI

/// The exercise that's open. An object, so the page can switch to the session's copy
/// of it, or to the next exercise, without being pushed again.
@Observable
final class OpenExercise {
    private(set) var planned: WorkoutExercise?
    private(set) var logged: SessionExercise?
    /// Changes with every exercise, so the next one slides in as a new page.
    private(set) var step = 0
    /// Whether the last change went back up the list.
    private(set) var movesUp = false

    init(planned: WorkoutExercise) { self.planned = planned }
    init(logged: SessionExercise) { self.logged = logged }

    /// The workout started: the same exercise, now with results.
    func startLogging(_ entry: SessionExercise?) {
        guard let entry else { return }
        logged = entry
        planned = nil
    }

    func show(_ entry: SessionExercise) {
        movesUp = entry.isAbove(logged)
        startLogging(entry)
        step += 1
    }

    /// Another exercise of a plan that hasn't started.
    func show(_ row: WorkoutExercise) {
        movesUp = row.isAbove(planned)
        planned = row
        step += 1
    }

    /// After checking off a set: goes to the linked exercise whose turn it is. Returns
    /// whether it did.
    @discardableResult
    func followSuperset() -> Bool {
        guard let logged, let next = logged.session?.supersetTurn, next !== logged else { return false }
        withAnimation(Theme.Motion.page) { show(next) }
        AccessibilityNotification.ScreenChanged().post()
        return true
    }
}

nonisolated extension OpenExercise: Hashable {
    static func == (a: OpenExercise, b: OpenExercise) -> Bool { a === b }
    func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
}

/// Slides as if the exercises were stacked in list order: the next one comes from below,
/// an earlier one from above. `.push(from:)` can't do this: the page that leaves would
/// still use the direction from when it arrived. This one asks when it moves. The page does
/// the moving itself, see `pageSlide`.
private struct ListOrderSlide: Transition {
    let open: OpenExercise
    let height: CGFloat
    /// Only fades, for people who get dizzy from large movements.
    let reduceMotion: Bool

    func body(content: Content, phase: TransitionPhase) -> some View {
        // -1 before it arrives, 0 in place, 1 once it's gone.
        let pages = reduceMotion ? 0 : open.movesUp ? phase.value : -phase.value
        content
            .environment(\.pageSlide, pages * height)
            .opacity(phase.isIdentity ? 1 : 0)
    }
}

/// How a pushed page starts the workout. The sheet around it does the starting.
@Observable
final class StartRequest {
    /// The set that was checked off in the plan.
    var set: Session.SetPlace?
}

/// Only holds objects, on purpose: see `AddExercisesPage`.
struct ExercisePage: View {
    let open: OpenExercise
    let position: PagePosition
    let menus: PopupMenuState
    let start: StartRequest
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var height: CGFloat = 0
    /// The exercise whose title has scrolled away. Its step, so that the next exercise
    /// starts without one, and a page that's leaving can't bring its own back.
    @State private var stepWithoutTitle: Int?

    private var smallTitle: String? {
        guard stepWithoutTitle == open.step else { return nil }
        return (open.logged?.exercise ?? open.planned?.exercise)?.name
    }

    var body: some View {
        ZStack {
            ExerciseSets(planned: open.planned, logged: open.logged, open: open, menus: menus, start: start) { [step = open.step] isHidden in
                if isHidden {
                    stepWithoutTitle = step
                } else if stepWithoutTitle == step {
                    stepWithoutTitle = nil
                }
            }
                .id(open.step)
                .transition(ListOrderSlide(open: open, height: height, reduceMotion: reduceMotion))
        }
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height = $0 }
        .clipped()
        .leavesRoomForTopBar(title: smallTitle)
        .leavesRoomForSessionBar()
        .containerBackground(Theme.Colors.canvas, for: .navigation)
        .toolbarVisibility(.hidden, for: .navigationBar)
        .reportsPosition(to: position)
        // A running workout reopens right here.
        .allowsSwipeBack()
    }
}

/// One exercise. It has its own copy of what it shows instead of asking `open`, so while
/// it slides away it's still the old exercise, and still shows the set that was just checked.
private struct ExerciseSets: View {
    let planned: WorkoutExercise?
    let logged: SessionExercise?
    let open: OpenExercise
    let menus: PopupMenuState
    let start: StartRequest
    let onTitleHidden: (Bool) -> Void

    var body: some View {
        if let entry = logged {
            page(entry.exercise, subtitle: entry.progressText, isSuperset: entry.supersetGroup != nil, items: items(of: entry), neighbours: neighbours(of: entry, in: entry.session) { open.show($0) }) { perform($0, on: entry) }
        } else if let row = planned {
            page(row.exercise, subtitle: nil, isSuperset: row.supersetGroup != nil, items: items(of: row), neighbours: neighbours(of: row, in: row.workout) { open.show($0) }) { perform($0, on: row) }
        }
    }

    private func page(
        _ exercise: Exercise?, subtitle: String?, isSuperset: Bool, items: [SetItem<SetID>],
        neighbours: PullTargets, perform: @escaping (SetAction<SetID>) -> Void
    ) -> some View {
        // Shorter in a superset, to leave room for the pill.
        let hint = isSuperset ? "\(items.count) \(items.count == 1 ? "set" : "sets")" : "Check off each set once it's done"
        return SetsPage(
            title: exercise?.name ?? "Exercise", subtitle: subtitle ?? hint, tag: isSuperset ? "Superset" : nil,
            sets: items, menus: menus, neighbours: neighbours, onTitleHidden: onTitleHidden, perform: perform
        ) {
            if let logged { ExerciseNotes(entry: logged) }
        }
    }

    private func neighbours<C: ExerciseContainer>(
        of row: C.Row, in container: C?, show: @escaping (C.Row) -> Void
    ) -> PullTargets {
        guard let (above, below) = container?.neighbours(of: row) else { return PullTargets() }
        return PullTargets(above: above?.exercise?.name, below: below?.exercise?.name) { edge in
            guard let next = edge == .top ? above : below else { return }
            withAnimation(Theme.Motion.page) { show(next) }
            AccessibilityNotification.ScreenChanged().post()
        }
    }

    // MARK: - Plan

    private func items(of row: WorkoutExercise) -> [SetItem<SetID>] {
        row.startingSets().map { SetItem(id: .planned($0.id), kind: $0.kind, weightKg: $0.weightKg, reps: $0.reps) }
    }

    private func perform(_ action: SetAction<SetID>, on row: WorkoutExercise) {
        switch action {
        case .check(let id):
            guard let index = row.sets.firstIndex(where: { $0.id == id.planned }) else { return }
            start.set = Session.SetPlace(exercise: row.order, set: index)
        case .setKind(let id, let kind): if let id = id.planned { row.setKind(kind, of: id) }
        case .setWeight(let id, let weight): if let id = id.planned { row.updateSet(id) { $0.weightKg = weight } }
        case .setReps(let id, let reps): if let id = id.planned { row.updateSet(id) { $0.reps = reps } }
        case .delete(let id): if let id = id.planned { row.removeSet(id) }
        case .reorder(let ids): row.reorderSets(ids.compactMap(\.planned))
        case .add: row.addSet()
        case .finishEditing: break
        }
        save(row.modelContext, after: action)
    }

    // MARK: - Session

    /// Each set next to the matching one from last time (ADR 0002).
    private func items(of entry: SessionExercise) -> [SetItem<SetID>] {
        let sets = entry.orderedSets
        return zip(sets, entry.previousSets.matched(to: sets.map(\.kind))).map { set, previous in
            SetItem(
                id: .logged(set.id), kind: set.kind, isCompleted: set.isCompleted,
                weightKg: set.weightKg, reps: set.reps, previous: SetFormatting.previous(previous)
            )
        }
    }

    private func perform(_ action: SetAction<SetID>, on entry: SessionExercise) {
        func set(_ id: SetID) -> SetEntry? { entry.sets.first { .logged($0.id) == id } }

        switch action {
        case .check(let id):
            guard let set = set(id) else { return }
            entry.setCompleted(!set.isCompleted, set)
            if set.isCompleted, open.followSuperset() {
                // Writing to disk takes a few frames, which would show as a stutter in the
                // slide, so it waits until that has come to rest. (An animation's own
                // completion comes seconds later.)
                Task {
                    try? await Task.sleep(for: .milliseconds(800))
                    entry.modelContext?.saveNow()
                }
                return
            }
        case .setKind(let id, let kind):
            set(id)?.kind = kind
            entry.reorderSets(entry.orderedSets)
        case .setWeight(let id, let weight): set(id)?.weightKg = weight
        case .setReps(let id, let reps): set(id)?.reps = reps
        case .delete(let id): if let set = set(id) { entry.removeSet(set) }
        case .reorder(let ids): entry.reorderSets(ids.compactMap(set))
        case .add: entry.addSet()
        case .finishEditing: break
        }
        save(entry.modelContext, after: action)
    }

    private func save(_ context: ModelContext?, after action: SetAction<SetID>) {
        switch action {
        // While the picker is open the numbers change many times a second.
        case .setWeight, .setReps: break
        default: context?.saveNow()
        }
    }
}

/// One type for both, so starting the workout doesn't replace the page.
private nonisolated enum SetID: Hashable, Sendable {
    case planned(PlannedSet.ID)
    case logged(PersistentIdentifier)

    var planned: PlannedSet.ID? {
        if case .planned(let id) = self { id } else { nil }
    }
}

extension SessionExercise {
    /// nil until a set is checked off.
    var progressText: String? {
        guard completedCount > 0 else { return nil }
        return isComplete ? "All sets done" : "\(completedCount) of \(sets.count) sets done"
    }
}

private struct ExerciseNotes: View {
    @Bindable var entry: SessionExercise

    var body: some View {
        Theme.Colors.borderSubtle
            .frame(height: Theme.Size.border)
            .padding(.horizontal, -Theme.Spacing.screenMargin)
        TextField(
            "Notes",
            text: $entry.notes,
            prompt: Text("Add a note…").foregroundStyle(Theme.Colors.textTertiary),
            axis: .vertical
        )
        .textStyle(.body)
        .foregroundStyle(Theme.Colors.textPrimary)
        .lineLimit(3...)
    }
}

#Preview("In progress") {
    let container = PreviewData.makeContainer()
    let session = PreviewData.activeSession(in: container.mainContext)
    ExercisePage(
        open: OpenExercise(logged: session.orderedExercises[0]),
        position: PagePosition(), menus: PopupMenuState(), start: StartRequest()
    )
    .modelContainer(container)
    .preferredColorScheme(.dark)
}
