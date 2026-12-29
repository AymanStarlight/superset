//
//  WorkoutsView.swift
//  Superset
//
//  Home screen: a grid of workout plans, and folders to keep them in. Tapping one opens it on a panel, holding
//  one lets you drag it to another place onto another one or onto the trash. A workout in progress opens by
//  itself when the app starts (ADR 0009). Closed, its panel is a bar at the bottom (ADR 0015).
//

import SwiftData
import SwiftUI

struct WorkoutsView: View {
    /// Shared with whoever else opens a sheet over this page.
    let sheetOpenness: SheetOpenness
    /// Of a sheet on top of a workout.
    @State private var coverOpenness = SheetOpenness()
    /// The settings are another feature, so the app's root opens them (ADR 0005).
    let onSettings: () -> Void

    @Environment(\.modelContext) private var context
    @Query private var allWorkouts: [Workout]
    @Query private var folders: [WorkoutFolder]
    /// Sorted here, not by the query: that one updates a moment later, and a card that was
    /// just dropped would jump back for a frame.
    private var homeItems: [HomeItem] { HomeItem.sorted(allWorkouts, folders) }

    /// The database knows whether a workout is in progress, so it survives the app
    /// being closed.
    @Query(filter: #Predicate<Session> { $0.endedAt == nil }, sort: \Session.startedAt)
    private var activeSessions: [Session]

    /// What's on the panel: the workout in progress, also while it's folded into the bar, or
    /// else the plan that's open.
    @State private var main: OpenWorkout?
    @State private var panel: DockPanelMotion
    /// Another plan, looked at during a workout. It goes over the bar.
    @State private var other: OpenWorkout?
    @State private var otherPanel: DockPanelMotion
    @State private var isMakingWorkout = false
    /// Its settings are open.
    @State private var configured: Workout?
    /// The folder that's open.
    @State private var zoom = FolderZoom()
    @State private var newFolder: FolderRequest?
    @State private var configuredFolder: WorkoutFolder?
    @State private var folderToDelete: WorkoutFolder?
    @State private var gridWidth: CGFloat = 0
    @State private var scroll = ScrollPosition(edge: .top)
    /// Where the home screen was scrolled to when a folder opened.
    @State private var homeOffset: CGFloat = 0
    @State private var offset = ScrollOffset()
    @State private var efforts = EffortCache()
    @State private var targets = DropTargets()
    /// Dropped on the trash; asks before anything happens.
    @State private var discarded: HomeItem?
    /// Confirmed. Carried out once every sheet that shows it is gone.
    @State private var workoutToDelete: Workout?
    /// Streaks and cooldowns count from here. Moves on when the app comes back or the day changes.
    @State private var now = Date.now
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.dynamicTypeSize) private var typeSize
    /// How much larger the names on the cards are than normal.
    @ScaledMetric(relativeTo: .body) private var textScale: CGFloat = 1
    /// Set by the Finish button; acted on once the panel is gone.
    @State private var sessionToEnd: (session: Session, choice: FinishChoice)?
    @Environment(\.restSetting) private var rest
    /// The page the running workout is on. An id, because the exercise may be removed.
    @State private var lastPage: PersistentIdentifier?

    init(sheetOpenness: SheetOpenness, onSettings: @escaping () -> Void) {
        self.sheetOpenness = sheetOpenness
        self.onSettings = onSettings
        _panel = State(initialValue: DockPanelMotion(openness: sheetOpenness))
        _otherPanel = State(initialValue: DockPanelMotion(openness: sheetOpenness))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                HStack(spacing: Theme.Spacing.md) {
                    ZStack(alignment: .leading) {
                        title("Workouts").fades(with: zoom, isFolder: false)
                        if let folder = zoom.folder { title(folder.name).fades(with: zoom, isFolder: true) }
                    }
                    Spacer(minLength: 0)
                    CircleIconButton(icon: .settings, label: "Settings", action: onSettings)
                    CircleIconButton(icon: .add, label: "New workout") { isMakingWorkout = true }
                }

                FolderPages(zoom: zoom) {
                    home.zooms(with: zoom, isFolder: false)
                    if let folder = zoom.folder {
                        inside(folder).zooms(with: zoom, isFolder: true)
                    }
                }
                .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { gridWidth = $0 }
            }
            .padding(.horizontal, Theme.Spacing.screenMargin)
            .padding(.vertical, Theme.Spacing.xl)
        }
        .scrollPosition($scroll)
        .onScrollGeometryChange(for: CGFloat.self) { $0.contentOffset.y + $0.contentInsets.top } action: { offset.value = $1 }
        .closesFolder(zoom, onClose: closeFolder)
        .accessibilityAction(.escape) { if zoom.isOpen { closeFolder() } }
        // VoiceOver shouldn't read what's behind an open workout.
        .accessibilityHidden(panel.place == .open || otherPanel.place == .open)
        .background {
            DotGlow(source: .top, reach: 320, isPaused: isCovered)
                .background(Theme.Colors.canvas)
                .ignoresSafeArea()
        }
        // Before the inset, so it's always above the bar.
        .overlay(alignment: .bottom) {
            DropTargetBar(targets: targets)
                .padding(.bottom, Theme.Spacing.md)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if hasBar {
                Color.clear.frame(height: panel.barHeight + 2 * Theme.Spacing.xs)
            } else {
                UpToday(workouts: allWorkouts.sorted(using: Workout.homeOrder), now: now)
            }
        }
        .recedes(behind: sheetOpenness, cover: coverOpenness)
        .endsRest(of: activeSessions.first, page: lastPage)
        .liveActivity(for: activeSessions.first.map { LiveWorkout($0, page: lastPage, countsDown: rest.countsDown) })
        .healthWorkout(since: activeSessions.first?.startedAt)
        // A tap on the Live Activity.
        .onOpenURL { if $0 == WorkoutActivity.url { reopen() } }
        .ignoresSafeArea(.keyboard)
        .overlay { workoutPanel(main, on: panel, onGone: { main = nil }).ignoresSafeArea() }
        .overlay { workoutPanel(other, on: otherPanel, onGone: { other = nil }).ignoresSafeArea() }
        .onChange(of: hasBar) { panel.setDocks(hasBar) }
        .freshSheet(isPresented: $isMakingWorkout) {
            NewWorkoutView(folder: zoom.isOpen ? zoom.folder : nil).reportsOpenness(to: sheetOpenness)
        }
        .freshSheet(item: $newFolder) { request in
            NewFolderView(request: request, openness: sheetOpenness).reportsOpenness(to: sheetOpenness)
        }
        .freshSheet(item: $configuredFolder, onDismiss: deleteIfConfirmed) { folder in
            FolderSettingsView(folder: folder) {
                folderToDelete = folder
                configuredFolder = nil
            }
            .reportsOpenness(to: sheetOpenness)
        }
        .freshSheet(item: $configured, onDismiss: deleteIfConfirmed) { workout in
            WorkoutSettingsView(workout: workout) {
                workoutToDelete = workout
                configured = nil
            }
            .reportsOpenness(to: sheetOpenness)
        }
        .bottomSheet(item: $discarded, onDismiss: deleteIfConfirmed) { item in
            switch item {
            case .workout(let workout):
                DeleteWorkoutSheet(name: workout.name, isInProgress: workout.isInProgress) { deletes in
                    workoutToDelete = deletes ? workout : nil
                    discarded = nil
                }
            case .folder(let folder):
                DeleteFolderSheet(name: folder.name) {
                    folderToDelete = folder
                    discarded = nil
                }
            }
        }
        .onChange(of: scenePhase) { if scenePhase == .active { now = .now } }
        .task {
            let newDays = NotificationCenter.default.notifications(named: .NSCalendarDayChanged).map { _ in () }
            for await _ in newDays { now = .now }
        }
        .task {
            guard main == nil, let session = activeSessions.first, let workout = session.workout else { return }
            main = OpenWorkout(workout: workout, page: session.current)
            panel.setDocks(true)
            panel.open()
        }
    }

    /// By a workout that's all the way open.
    private var isCovered: Bool {
        [panel, otherPanel].contains { $0.place == .open && $0.isAtRest }
    }

    private func title(_ text: String) -> some View {
        Text(text)
            .textStyle(.headline)
            .foregroundStyle(Theme.Colors.textPrimary)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .accessibilityAddTraits(.isHeader)
    }

    // MARK: - Cards

    // Side by side, unless the text is so large that a name wouldn't fit.
    private var columns: Int { typeSize.isAccessibilitySize ? 1 : 2 }
    private var aspect: CGFloat { typeSize.isAccessibilitySize ? 1.8 : 1 }

    private func span(of item: HomeItem) -> GridSpan {
        guard let size = item.workout?.cardSize, size != .square else { return .cell }
        return .row(height: WorkoutCard.height(of: size, text: textScale))
    }

    private func resize(_ workout: Workout, _ size: CardSize) {
        withAnimation(Theme.Motion.base) { workout.cardSize = size }
        context.saveNow()
    }

    @ViewBuilder private var home: some View {
        let items = homeItems
        if items.isEmpty {
            hint("No workouts yet. Tap + to make one.")
        } else {
            cards(items, in: nil)
        }
    }

    private func inside(_ folder: WorkoutFolder) -> some View {
        let items = folder.orderedWorkouts.map(HomeItem.workout)

        return VStack(alignment: .leading, spacing: Theme.Spacing.md) {
            Button(action: closeFolder) {
                HStack(spacing: Theme.Spacing.md) {
                    Icon.close.image
                        .font(.title3.weight(.semibold))
                        .rotationEffect(.degrees(90))
                        .fitsFixedBox()
                    Text("Workouts").textStyle(.title3)
                }
                .foregroundStyle(Theme.Colors.textPrimary)
                .frame(maxWidth: .infinity, minHeight: Theme.Size.iconButton, alignment: .leading)
                .contentShape(.rect)
            }
            .buttonStyle(RowButtonStyle())
            .accessibilityLabel("Back to workouts")

            if items.isEmpty {
                hint("Nothing in here yet. Tap + to make a workout.")
            } else {
                cards(items, in: folder)
            }
        }
    }

    private func hint(_ text: String) -> some View {
        Text(text)
            .textStyle(.body)
            .foregroundStyle(Theme.Colors.textSecondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    /// The home screen's, or those in a folder.
    private func cards(_ items: [HomeItem], in folder: WorkoutFolder?) -> some View {
        ReorderableGrid(
            items: items, columns: columns, aspect: aspect, span: span,
            onPickUp: { targets.show(folder == nil ? [.delete] : [.takeOut, .delete]) },
            isOutside: targets.follow,
            merge: { dragged, other in
                // Workouts go into a folder. A folder doesn't go into anything.
                guard folder == nil, dragged.workout != nil else { return .never }
                return other.folder == nil ? .asks : .absorbs
            },
            onMerge: { dragged, other in
                guard let workout = dragged.workout else { return }
                switch other {
                case .workout(let first): newFolder = FolderRequest(workouts: [first, workout])
                case .folder(let folder): put(workout, in: folder)
                }
            },
            onMove: { ids in
                HomeItem.setOrder(ids.compactMap { id in items.first { $0.id == id } })
                context.saveNow()
            },
            onDrop: { item in
                let target = targets.over
                targets.hide()
                guard let item else { return }
                if target == .takeOut, let folder, let workout = item.workout {
                    takeOut(workout, of: folder)
                } else {
                    discarded = item
                }
            }
        ) { item, isLifted, onLift in
            card(item, isLifted: isLifted, onLift: onLift)
                // VoiceOver can't drag.
                .accessibilityActions { actions(for: item, among: items, in: folder) }
        }
    }

    @ViewBuilder private func card(
        _ item: HomeItem, isLifted: Bool, onLift: @escaping (LiftPhase) -> Void
    ) -> some View {
        switch item {
        case .workout(let workout):
            WorkoutCard(
                content: WorkoutCardContent(
                    workout, effort: efforts.effort(of: workout, weeks: workout.cardSize.weeks, now: now), now: now
                ),
                openness: sheetOpenness,
                isLifted: isLifted, scrollsNearEdge: { targets.over == nil }, onLift: onLift,
                onOpen: { open(workout) }, onSettings: { configured = workout },
                onResize: { resize(workout, $0) }
            )
        case .folder(let folder):
            FolderCard(
                content: FolderCardContent(folder) { efforts.effort(of: $0, weeks: FolderCardContent.weeks, now: now) },
                isLifted: isLifted, scrollsNearEdge: { targets.over == nil }, onLift: onLift,
                onOpen: { open(folder) }, onSettings: { configuredFolder = folder }
            )
        }
    }

    @ViewBuilder private func actions(for item: HomeItem, among items: [HomeItem], in folder: WorkoutFolder?) -> some View {
        if let index = items.firstIndex(where: { $0.id == item.id }) {
            if index > 0 { Button("Move earlier") { swap(index, index - 1, of: items) } }
            if index < items.count - 1 { Button("Move later") { swap(index, index + 1, of: items) } }
        }
        if let workout = item.workout {
            ForEach(CardSize.allCases.filter { $0 != workout.cardSize }, id: \.self) { size in
                Button("Make the card \(size.rawValue)") { resize(workout, size) }
            }
            if let folder {
                Button("Take out of \(folder.name)") { takeOut(workout, of: folder) }
            } else {
                ForEach(items.compactMap(\.folder)) { folder in
                    Button("Put in \(folder.name)") { put(workout, in: folder) }
                }
                Button("Put in a new folder") { newFolder = FolderRequest(workouts: [workout]) }
            }
        }
        Button("Delete") { discarded = item }
    }

    private func swap(_ index: Int, _ other: Int, of items: [HomeItem]) {
        var items = items
        items.swapAt(index, other)
        withAnimation(Theme.Motion.base) { HomeItem.setOrder(items) }
        context.saveNow()
    }

    // MARK: - Folders

    private func open(_ folder: WorkoutFolder) {
        guard !zoom.isOpen, let index = homeItems.firstIndex(where: { $0.folder === folder }) else { return }
        let cells = GridCells(columns: columns, gap: Theme.Spacing.gridGap, aspect: aspect, width: gridWidth)
        homeOffset = offset.value
        zoom.open(folder, from: cells.frames(for: homeItems.map(span))[index], width: gridWidth)
        if homeOffset > 0 { withAnimation(FolderZoom.spring) { scroll.scrollTo(edge: .top) } }
    }

    private func closeFolder() {
        zoom.close()
        guard homeOffset > 0 else { return }
        // Once the page is tall enough again.
        Task { withAnimation(FolderZoom.spring) { scroll.scrollTo(y: homeOffset) } }
    }

    private func put(_ workout: Workout, in folder: WorkoutFolder) {
        folder.add(workout)
        context.saveNow()
    }

    private func takeOut(_ workout: Workout, of folder: WorkoutFolder) {
        folder.takeOut(workout, in: context)
        context.saveNow()
    }

    /// Its sessions stay (ADR 0002).
    private func deleteIfConfirmed() {
        if let folder = folderToDelete {
            folderToDelete = nil
            folder.delete(from: context)
            context.saveNow()
        }
        guard let workout = workoutToDelete else { return }
        // First off the panel or the bar: showing a deleted workout crashes.
        if main?.workout === workout {
            panel.leave {
                main = nil
                delete(workout)
            }
        } else if other?.workout === workout {
            otherPanel.leave {
                other = nil
                delete(workout)
            }
        } else {
            delete(workout)
        }
    }

    private func delete(_ workout: Workout) {
        workoutToDelete = nil
        context.delete(workout)
        context.saveNow()
    }

    // MARK: - The panel

    /// The running workout has a bar to fold into. Not once it's ending: then it leaves.
    private var hasBar: Bool {
        guard sessionToEnd == nil, let running = activeSessions.first?.workout else { return false }
        return main?.workout === running
    }

    private func workoutPanel(
        _ open: OpenWorkout?, on panel: DockPanelMotion, onGone: @escaping () -> Void
    ) -> some View {
        let isMain = panel === self.panel
        return DockPanel(motion: panel, cover: coverOpenness, barLabel: "\(open?.workout.name ?? ""), in progress") {
            if let open {
                WorkoutDetailView(
                    workout: open.workout,
                    canStart: activeSessions.allSatisfy { $0.workout === open.workout },
                    page: open.page,
                    panel: panel,
                    settingsOpenness: coverOpenness,
                    onPageChange: { if isMain { lastPage = $0?.persistentModelID } },
                    onEnd: end,
                    onDelete: {
                        workoutToDelete = open.workout
                        deleteIfConfirmed()
                    }
                )
                // Another card tapped while the panel is closing. Without this it would keep
                // the state of the first workout, down to its name.
                .id(open.id)
            }
        } bar: {
            if isMain, let session = activeSessions.first {
                InProgressBar(workout: LiveWorkout(session, countsDown: rest.countsDown))
            }
        }
        .onChange(of: panel.isGone) { if panel.isGone { onGone() } }
    }

    /// Back to the running workout, from its Live Activity.
    private func reopen() {
        guard main != nil, sessionToEnd == nil else { return }
        if other != nil { otherPanel.close() }
        panel.open()
    }

    /// Not while the last session is still ending: it's about to be deleted.
    private func open(_ workout: Workout) {
        guard sessionToEnd == nil, workoutToDelete == nil else { return }
        if main?.workout === workout {
            panel.open()
        } else if hasBar {
            other = OpenWorkout(workout: workout)
            otherPanel.open()
        } else {
            main = OpenWorkout(workout: workout)
            panel.open()
        }
    }

    /// Ends the session only once it's out of sight, so the page doesn't change back to the
    /// plan, or show a deleted session, while it slides away.
    private func end(_ session: Session, _ choice: FinishChoice) {
        sessionToEnd = (session, choice)
        panel.leave {
            main = nil
            switch choice {
            case .log: session.finish()
            case .logAndUpdatePlan:
                session.updatePlan()
                session.finish()
            // Takes its exercises and sets along (ADR 0002).
            case .discard: context.delete(session)
            }
            context.saveNow()
            now = .now
            // Last, so the bar doesn't come back for a session that's about to end.
            sessionToEnd = nil
        }
    }
}

/// Not observed: it changes while scrolling, and nothing has to be drawn for it.
private final class ScrollOffset {
    var value: CGFloat = 0
}

/// Adding up every set of the last weeks is too much to do again for each frame of a drag.
private final class EffortCache {
    private struct Key: Hashable {
        let workout: PersistentIdentifier
        let weeks: Int
    }

    private struct Entry {
        /// Finished sessions can't change, so there's only something new with another set of them.
        let sessions: Set<PersistentIdentifier>
        let now: Date
        let effort: WeeklyEffort
    }

    private var entries: [Key: Entry] = [:]

    func effort(of workout: Workout, weeks: Int, now: Date) -> WeeklyEffort {
        let key = Key(workout: workout.id, weeks: weeks)
        let sessions = Set(workout.sessions.filter { !$0.isActive }.map(\.id))
        if let entry = entries[key], entry.sessions == sessions, entry.now == now { return entry.effort }
        let effort = workout.effort(weeks: weeks, now: now)
        entries[key] = Entry(sessions: sessions, now: now, effort: effort)
        return effort
    }
}

/// Which workouts it's time for. Nothing when there are none, so it's never a nag.
private struct UpToday: View {
    let workouts: [Workout]
    let now: Date

    var body: some View {
        let names = workouts.filter { $0.rhythm(now: now)?.isUp == true }.map { Text($0.name).fontWeight(.semibold) }
        Group {
            switch names.count {
            case 0: EmptyView()
            case 1: Text("\(names[0]) is up today")
            case 2: Text("\(names[0]) and \(names[1]) are up today")
            default: Text("\(names.count) workouts are up today")
            }
        }
        .textStyle(.caption)
        .foregroundStyle(Theme.Colors.textPrimary)
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.horizontal, Theme.Spacing.screenMargin)
        .padding(.vertical, Theme.Spacing.md)
        .background(Theme.Colors.canvas)
    }
}

/// What a panel shows, and the page it starts on.
private struct OpenWorkout: Identifiable {
    let workout: Workout
    var page: SessionExercise?
    var id: Workout.ID { workout.id }
}

#Preview {
    WorkoutsView(sheetOpenness: SheetOpenness()) {}
        .modelContainer(PreviewData.makeContainer())
        .preferredColorScheme(.dark)
}
