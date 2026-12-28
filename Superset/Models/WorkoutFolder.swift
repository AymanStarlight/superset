//
//  WorkoutFolder.swift
//  Superset
//
//  Keeps workouts that belong together in one card on the home screen. A workout is in one
//  folder or in none, and a folder never holds another one (ADR 0017).
//

import Foundation
import SwiftData

@Model
final class WorkoutFolder {
    var name: String
    var createdAt: Date
    /// Its place on the home screen, counted together with the workouts there.
    var order: Int = 0

    /// Use `orderedWorkouts`. Deleting a folder never deletes a workout.
    @Relationship(deleteRule: .nullify, inverse: \Workout.folder)
    var workouts: [Workout] = []

    init(name: String, createdAt: Date = .now) {
        self.name = name
        self.createdAt = createdAt
    }

    /// Their `order` counts within the folder.
    var orderedWorkouts: [Workout] { workouts.sorted(using: Workout.homeOrder) }

    /// Puts workouts from the home screen together. The folder comes in the place of the first.
    @discardableResult
    static func make(named name: String, with workouts: [Workout], in context: ModelContext) -> WorkoutFolder {
        let folder = WorkoutFolder(name: name)
        var home = HomeItem.all(in: context)
        let place = home.firstIndex { $0.workout != nil && $0.workout === workouts.first } ?? 0
        home.insert(.folder(folder), at: place)
        context.insert(folder)
        for (index, workout) in workouts.enumerated() {
            workout.folder = folder
            workout.order = index
        }
        HomeItem.setOrder(home.filter { $0.workout?.folder == nil })
        return folder
    }

    /// At the end.
    func add(_ workout: Workout) {
        workout.order = (workouts.map(\.order).max() ?? -1) + 1
        workout.folder = self
    }

    /// Back to the home screen, right after the folder.
    func takeOut(_ workout: Workout, in context: ModelContext) {
        guard workout.folder === self else { return }
        var home = HomeItem.all(in: context)
        let place = home.firstIndex { $0.folder === self }.map { $0 + 1 } ?? 0
        home.insert(.workout(workout), at: place)
        workout.folder = nil
        HomeItem.setOrder(home)
    }

    /// Only the folder goes. Its workouts take its place on the home screen.
    func delete(from context: ModelContext) {
        let home = HomeItem.all(in: context).flatMap { item in
            item.folder === self ? orderedWorkouts.map(HomeItem.workout) : [item]
        }
        for workout in workouts { workout.folder = nil }
        HomeItem.setOrder(home)
        context.delete(self)
    }
}

/// One card on the home screen.
nonisolated enum HomeItem: Identifiable {
    case workout(Workout)
    case folder(WorkoutFolder)

    var id: PersistentIdentifier {
        switch self {
        case .workout(let workout): workout.id
        case .folder(let folder): folder.id
        }
    }

    var workout: Workout? { if case .workout(let workout) = self { workout } else { nil } }
    var folder: WorkoutFolder? { if case .folder(let folder) = self { folder } else { nil } }

    fileprivate var order: Int {
        switch self {
        case .workout(let workout): workout.order
        case .folder(let folder): folder.order
        }
    }

    private var createdAt: Date {
        switch self {
        case .workout(let workout): workout.createdAt
        case .folder(let folder): folder.createdAt
        }
    }

    /// The home screen: folders, and the workouts that aren't in one.
    static func sorted(_ workouts: [Workout], _ folders: [WorkoutFolder]) -> [HomeItem] {
        (workouts.filter { $0.folder == nil }.map(HomeItem.workout) + folders.map(HomeItem.folder))
            // The same as `Workout.homeOrder`.
            .sorted { $0.order == $1.order ? $0.createdAt > $1.createdAt : $0.order < $1.order }
    }

    static func all(in context: ModelContext) -> [HomeItem] {
        let workouts = (try? context.fetch(FetchDescriptor<Workout>())) ?? []
        let folders = (try? context.fetch(FetchDescriptor<WorkoutFolder>())) ?? []
        return sorted(workouts, folders)
    }

    static func setOrder(_ items: [HomeItem]) {
        for (index, item) in items.enumerated() {
            switch item {
            case .workout(let workout): workout.order = index
            case .folder(let folder): folder.order = index
            }
        }
    }
}

extension Workout {
    /// Puts a new workout before all others, on the home screen or in a folder.
    func moveToFront(of folder: WorkoutFolder? = nil, in context: ModelContext) {
        self.folder = folder
        let others = folder.map { $0.workouts.map(HomeItem.workout) } ?? HomeItem.all(in: context)
        guard let first = others.filter({ $0.workout !== self }).map(\.order).min() else { return }
        order = first - 1
    }
}
