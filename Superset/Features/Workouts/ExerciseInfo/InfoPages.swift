//
//  InfoPages.swift
//  Superset
//
//  The pages about an exercise, on top of the chooser or of an exercise in a workout.
//  A variation opens a page of its own, so there can be any number of them.
//

import SwiftUI

/// One page about an exercise.
@Observable
final class InfoPage {
    enum Content { case info, notes, progress }

    let content: Content
    let exercise: Exercise
    /// The exercise in the workout it was opened from. nil when it comes from the chooser.
    let place: OpenExercise?
    let position = PagePosition()
    /// What its button said when it was tapped, so that doesn't change while the page slides out.
    var tappedTitle: String?

    init(_ content: Content, _ exercise: Exercise, place: OpenExercise? = nil) {
        self.content = content
        self.exercise = exercise
        self.place = place
    }
}

nonisolated extension InfoPage: Hashable {
    static func == (a: InfoPage, b: InfoPage) -> Bool { a === b }
    func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(self)) }
}

@Observable
final class InfoPages {
    /// From the bottom up. Can have one more than are open: the one sliding out, which the
    /// top bar still has to follow.
    private(set) var pages: [InfoPage] = []
    private(set) var openCount = 0

    var top: InfoPage? { openCount > 0 ? pages[openCount - 1] : nil }

    /// The open page at this level, if there is one.
    func page(at level: Int) -> InfoPage? { level < openCount ? pages[level] : nil }

    /// How far the page at `level` is covered by the next one, from 0 to 1.
    func covered(at level: Int) -> CGFloat { level < pages.count ? pages[level].position.value : 0 }

    func open(_ page: InfoPage) {
        pages = pages.prefix(openCount) + [page]
        openCount += 1
    }

    func goBack() { close(downTo: openCount - 1) }

    /// Several at once look like one: only the top page is seen sliding out.
    func close(downTo level: Int) {
        guard level >= 0, let top, level < openCount else { return }
        pages = pages.prefix(level) + [top]
        openCount = level
    }
}

extension View {
    /// Goes on every page that can open one of these. `level` is how many are below it.
    func opensInfoPages(_ pages: InfoPages, level: Int = 0, selection: ExerciseSelection? = nil) -> some View {
        navigationDestination(item: Binding { pages.page(at: level) } set: { page in
            // iOS did it: a swipe back.
            if page == nil { pages.close(downTo: level) }
        }) { page in
            InfoPageView(page: page, pages: pages, level: level + 1, selection: selection)
        }
    }
}

/// Only holds objects, on purpose: see `AddExercisesPage`.
private struct InfoPageView: View {
    let page: InfoPage
    let pages: InfoPages
    let level: Int
    let selection: ExerciseSelection?

    var body: some View {
        Group {
            switch page.content {
            case .info: ExerciseInfoPage(page: page, selection: selection) { pages.open($0) }
            case .notes: ExerciseNotesPage(exercise: page.exercise)
            case .progress: ExerciseProgressPage(exercise: page.exercise)
            }
        }
        .leavesRoomForTopBar()
        .leavesRoomForSessionBar()
        .sheetPage()
        .reportsPosition(to: page.position)
        .opensInfoPages(pages, level: level, selection: selection)
    }
}

/// The button of one of these pages in the top bar.
struct InfoPageButton: View {
    let page: InfoPage
    let selection: ExerciseSelection
    let onDone: () -> Void

    var body: some View {
        let title = page.tappedTitle ?? selection.actionTitle(for: page.exercise)
        Button(title) {
            page.tappedTitle = title
            selection.pick(page.exercise)
            onDone()
        }
        .buttonStyle(PillButtonStyle(prominence: title == "Remove" ? .secondary : .primary))
        .disabled(page.tappedTitle == nil && !selection.canPick(page.exercise))
    }
}

private extension ExerciseSelection {
    func actionTitle(for exercise: Exercise) -> String {
        if replacing != nil { return "Select" }
        return exercises.contains(exercise) ? "Remove" : "Add"
    }

    /// Of radio buttons, the one that's on can't be tapped off.
    func canPick(_ exercise: Exercise) -> Bool { replacing == nil || !exercises.contains(exercise) }
}
