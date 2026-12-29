//
//  WorkoutSettingsView.swift
//  Superset
//
//  Changes a workout after it was made: its name, schedule, rest and targets, or deletes it.
//  Reuses the pages of the new-workout flow. Those save with their own button.
//

import SwiftData
import SwiftUI

/// Shared by the settings page and the top bar above it.
@Observable
final class WorkoutSettings {
    /// The part being changed, on a page of its own.
    var edit: WorkoutEdit?
    let editPosition = PagePosition()
    var isAskingToDelete = false
}

/// A sheet of its own, both from a card and from inside the workout.
struct WorkoutSettingsView: View {
    let workout: Workout
    let onDelete: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var settings = WorkoutSettings()
    /// Stays while that page slides out.
    @State private var showsUpdate = false

    var body: some View {
        NavigationStack { WorkoutSettingsPage(workout: workout, settings: settings, onDelete: onDelete) }
            .overlay(alignment: .top) { topBar }
            .stackedSheet()
            .onChange(of: settings.edit?.part) { _, part in if let part { showsUpdate = part == .targets } }
    }

    private func update() {
        settings.edit?.save(to: workout)
        settings.edit = nil
    }

    private var topBar: some View {
        let progress = settings.editPosition.value
        let isEditing = settings.edit != nil

        return HStack {
            CircleIconButton(
                icon: .close, label: isEditing ? "Back" : "Close", isFilled: false, rotation: .degrees(90 * progress)
            ) {
                if isEditing { settings.edit = nil } else { dismiss() }
            }
            Spacer()
            ZStack(alignment: .trailing) {
                DeleteWorkoutButton(settings: settings, visibility: 1 - progress)
                if showsUpdate {
                    Button("Update", action: update)
                        .buttonStyle(PillButtonStyle(prominence: .primary))
                        .comesInWithPage(progress, isOpen: isEditing)
                }
            }
        }
        .padding(.horizontal, Theme.Spacing.screenMargin)
        .padding(.top, Theme.Spacing.xl + Theme.Spacing.xxs)
    }
}

private struct DeleteWorkoutButton: View {
    let settings: WorkoutSettings
    /// Shrinks and fades while a page slides over, like the workout's own buttons.
    let visibility: CGFloat

    var body: some View {
        CircleIconButton(
            icon: .remove, label: "Delete workout", fill: Theme.Colors.destructive, iconFont: .title2
        ) {
            settings.isAskingToDelete = true
        }
        .scaleEffect(pow(visibility, 0.6))
        .opacity(pow(visibility, 0.5))
        .allowsHitTesting(visibility == 1)
        .accessibilityHidden(visibility < 1)
    }
}

/// The first page: the name, and a row for everything else.
private struct WorkoutSettingsPage: View {
    let workout: Workout
    @Bindable var settings: WorkoutSettings
    /// Deleting is the caller's job: the sheet shows the workout until it has closed.
    let onDelete: () -> Void

    @State private var name: String
    @FocusState private var isNaming: Bool
    @State private var isDeleteConfirmed = false

    init(workout: Workout, settings: WorkoutSettings, onDelete: @escaping () -> Void) {
        self.workout = workout
        self.settings = settings
        self.onDelete = onDelete
        _name = State(initialValue: workout.name)
    }

    var body: some View {
        content
            .bottomSheet(isPresented: $settings.isAskingToDelete, onDismiss: { if isDeleteConfirmed { onDelete() } }) {
                DeleteWorkoutSheet(name: workout.name, isInProgress: workout.isInProgress) { deletes in
                    isDeleteConfirmed = deletes
                    settings.isAskingToDelete = false
                }
            }
            .onChange(of: settings.isAskingToDelete) { if settings.isAskingToDelete { isNaming = false } }
            .onChange(of: isNaming) { if !isNaming { saveName() } }
            .onDisappear(perform: saveName)
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Theme.Spacing.xl) {
                PageTitle(title: "Settings", subtitle: "Schedule and tracking settings for \(workout.name.lowercased())")
                VStack(spacing: Theme.Spacing.xs) {
                    NameField(name: $name, isTyping: $isNaming, submitLabel: .done) { isNaming = false }
                    VStack(spacing: Theme.Spacing.md) {
                        row("Schedule", icon: .schedule, value: workout.schedule?.text() ?? "Not scheduled", part: .schedule)
                        row("Rest timer", icon: .restTimer, value: restSummary, part: .rest)
                        row("Targets", icon: .muscles, value: workout.targetKinds.summary, part: .targets)
                    }
                    CardSizeRow(workout: workout).padding(.top, Theme.Spacing.md)
                }
            }
            .padding(.horizontal, Theme.Spacing.screenMargin)
            .padding(.bottom, Theme.Spacing.xl)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        .leavesRoomForTopBar()
        .safeAreaInset(edge: .bottom, spacing: 0) { if isNaming { NameActions(canSave: !name.trimmed.isEmpty) { isNaming = false } } }
        .sheetPage()
        .allowsSwipeBack()
        .navigationDestination(item: $settings.edit) { edit in
            WorkoutEditPage(edit: edit, workout: workout, position: settings.editPosition, save: save)
        }
    }

    private var restSummary: String {
        workout.restSeconds.map(RestSetting.summary) ?? "Uses default rest timer setting"
    }

    private func row(_ title: String, icon: Icon, value: String, part: WorkoutEdit.Part) -> some View {
        Button { settings.edit = WorkoutEdit(part: part, draft: WorkoutDraft(editing: workout)) } label: {
            ListRow(title: title, subtitle: value) {
                RowBadge(icon: icon, style: .plain)
            } trailing: {
                RowArrow()
            }
        }
        .buttonStyle(RowButtonStyle())
    }

    /// However typing ends. An empty name brings the old one back.
    private func saveName() {
        // Already deleted: there's nothing left to save to.
        guard let context = workout.modelContext else { return }
        if !name.trimmed.isEmpty, name.trimmed != workout.name {
            workout.rename(to: name.trimmed)
            context.saveNow()
        }
        name = workout.name
    }

    private func save(_ edit: WorkoutEdit) {
        edit.save(to: workout)
        settings.edit = nil
    }
}

/// Above the keyboard while a name is being changed.
struct NameActions: View {
    let canSave: Bool
    let onDone: () -> Void

    var body: some View {
        HStack(spacing: Theme.Spacing.md) {
            HideKeyboardButton(action: onDone)
            StepButton(title: "Set name", action: onDone)
                .disabled(!canSave)
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.horizontal, Theme.Spacing.screenMargin)
        .padding(.vertical, Theme.Spacing.sm)
    }
}

/// One part of a workout being changed. The page and its draft travel together, so the
/// page never opens with an old draft.
struct WorkoutEdit: Hashable {
    enum Part { case schedule, rest, targets }
    let part: Part
    let draft: WorkoutDraft

    /// Only the part that was open.
    func save(to workout: Workout) {
        switch part {
        case .schedule: workout.schedule = draft.schedule
        case .targets: workout.targetKinds = draft.targetKinds
        // Saves by itself.
        case .rest: break
        }
        workout.modelContext?.saveNow()
    }

    static func == (a: Self, b: Self) -> Bool { a.part == b.part && a.draft === b.draft }
    func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(draft)) }
}

/// A view of its own that only holds stable things: see `AddExercisesPage`.
private struct WorkoutEditPage: View {
    let edit: WorkoutEdit
    let workout: Workout
    let position: PagePosition
    let save: (WorkoutEdit) -> Void

    var body: some View {
        Group {
            switch edit.part {
            case .schedule:
                ScheduleStep(draft: edit.draft) { StepButton(title: "Set schedule") { save(edit) } }
            case .targets: TargetsPage(draft: edit.draft)
            // Saves by itself.
            case .rest: WorkoutRestPage(workout: workout)
            }
        }
        .sheetPage()
        .reportsPosition(to: position)
    }
}

#Preview {
    let container = PreviewData.makeContainer()
    let workout = try! container.mainContext.fetch(FetchDescriptor<Workout>()).first!

    Color.clear
        .sheet(isPresented: .constant(true)) { WorkoutSettingsView(workout: workout) {} }
        .modelContainer(container)
        .preferredColorScheme(.dark)
}

/// The visible way to do what pulling a card's corner does.
private struct CardSizeRow: View {
    let workout: Workout

    var body: some View {
        VStack(alignment: .leading, spacing: Theme.Spacing.sm) {
            Text("Card on the home screen")
                .textStyle(.title3)
                .foregroundStyle(Theme.Colors.textPrimary)
                .accessibilityAddTraits(.isHeader)
            FlowLayout(spacing: Theme.Spacing.xs, lineSpacing: Theme.Spacing.xs) {
                ForEach(CardSize.allCases, id: \.self) { size in
                    let isSelected = workout.cardSize == size
                    Button(size.name) {
                        withAnimation(Theme.Motion.base) { workout.cardSize = size }
                        workout.modelContext?.saveNow()
                    }
                    .buttonStyle(ChipButtonStyle(isSelected: isSelected, isOnSurface: false))
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .sensoryFeedback(.selection, trigger: workout.cardSize)
    }
}
