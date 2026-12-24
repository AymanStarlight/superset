//
//  WorkoutSettingsView.swift
//  Superset
//
//  Changes a workout after it was made: its name, schedule and muscles, or deletes it.
//  Reuses the pages of the new-workout flow. Every change is saved by its own button.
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

/// Settings as a sheet of its own, opened from a card.
struct WorkoutSettingsView: View {
    let workout: Workout
    let onDelete: () -> Void

    @Environment(\.dismiss) private var dismiss
    @State private var settings = WorkoutSettings()

    var body: some View {
        NavigationStack { WorkoutSettingsPage(workout: workout, settings: settings, onDelete: onDelete) }
            .overlay(alignment: .top) { topBar }
            .stackedSheet()
            // Pulling down there would lose what was changed.
            .interactiveDismissDisabled(settings.edit != nil)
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
            DeleteWorkoutButton(settings: settings, visibility: 1 - progress)
        }
        .padding(.horizontal, Theme.Spacing.screenMargin)
        .padding(.top, Theme.Spacing.xl + Theme.Spacing.xxs)
    }
}

struct DeleteWorkoutButton: View {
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

/// The settings themselves. In the workout's sheet they're a page, so there's never a
/// sheet on top of a sheet (ADR 0009).
struct WorkoutSettingsPage: View {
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
            VStack(alignment: .leading, spacing: Theme.Spacing.xxl) {
                StepTitle(title: "Settings", subtitle: "Name, schedule and muscles")
                NameField(name: $name, isTyping: $isNaming, submitLabel: .done) { isNaming = false }
                VStack(spacing: Theme.Spacing.lg) {
                    row("Schedule", icon: .schedule, value: workout.schedule?.text() ?? "Not scheduled", step: .schedule)
                    row("Muscles", icon: .muscles, value: workout.targets.summary, step: .muscles)
                }
            }
            .padding(.horizontal, Theme.Spacing.screenMargin)
            .padding(.bottom, Theme.Spacing.xl)
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
        .leavesRoomForTopBar()
        .safeAreaInset(edge: .bottom, spacing: 0) { if isNaming { nameActions } }
        .settingsPage()
        .allowsSwipeBack()
        .navigationDestination(item: $settings.edit) { edit in
            WorkoutEditPage(edit: edit, position: settings.editPosition, save: save)
        }
    }

    private func row(_ title: String, icon: Icon, value: String, step: WorkoutDraft.Step) -> some View {
        Button { settings.edit = WorkoutEdit(step: step, draft: WorkoutDraft(editing: workout)) } label: {
            ListRow(title: title, subtitle: value) {
                RowBadge(icon: icon, style: .plain)
            } trailing: {
                RowArrow()
            }
        }
        .buttonStyle(RowButtonStyle())
    }

    private var nameActions: some View {
        HStack(spacing: Theme.Spacing.md) {
            HideKeyboardButton { isNaming = false }
            StepButton(title: "Set name") { isNaming = false }
                .disabled(name.trimmed.isEmpty)
        }
        .frame(maxWidth: .infinity, alignment: .trailing)
        .padding(.horizontal, Theme.Spacing.screenMargin)
        .padding(.vertical, Theme.Spacing.sm)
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

    private func save(_ draft: WorkoutDraft) {
        draft.update(workout)
        workout.modelContext?.saveNow()
        settings.edit = nil
    }
}

/// One part of a workout being changed. The page and its draft travel together, so the
/// page never opens with an old draft.
struct WorkoutEdit: Hashable {
    let step: WorkoutDraft.Step
    let draft: WorkoutDraft

    static func == (a: Self, b: Self) -> Bool { a.step == b.step && a.draft === b.draft }
    func hash(into hasher: inout Hasher) { hasher.combine(ObjectIdentifier(draft)) }
}

/// A view of its own that only holds stable things: see `AddExercisesPage`.
private struct WorkoutEditPage: View {
    let edit: WorkoutEdit
    let position: PagePosition
    let save: (WorkoutDraft) -> Void

    var body: some View {
        Group {
            switch edit.step {
            case .schedule:
                ScheduleStep(draft: edit.draft) { StepButton(title: "Set schedule") { save(edit.draft) } }
            case .muscles:
                MusclesStep(draft: edit.draft) { StepButton(title: "Set muscles") { save(edit.draft) } }
            // The name is on the settings page itself.
            case .name: EmptyView()
            }
        }
        .settingsPage()
        .reportsPosition(to: position)
    }
}

extension View {
    fileprivate func settingsPage() -> some View {
        containerBackground(Theme.Colors.canvas, for: .navigation)
            .toolbarVisibility(.hidden, for: .navigationBar)
    }
}

extension [MuscleGroup] {
    /// "Chest, Shoulders, Triceps", or "Chest, Back and 3 more". One line on every phone.
    var summary: String {
        if isEmpty { return "All muscles" }
        guard count > 3 else { return map(\.name).joined(separator: ", ") }
        return "\(self[0].name), \(self[1].name) and \(count - 2) more"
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
