//
//  ExerciseLibrary.swift
//  Superset
//
//  What we wrote about the exercises that come with the app: a description, steps, a
//  picture. It stays in the app instead of being copied into the database, so an
//  update can correct a text for everyone (ADR 0016).
//

import Foundation
import SwiftData

nonisolated struct ExerciseInfo: Decodable, Sendable {
    let name: String
    /// Its picture in the asset catalog.
    let picture: String?
    let about: String
    let steps: [String]
    /// Shown after the muscles.
    let tags: [String]
    /// Names of related exercises.
    let variations: [String]
}

nonisolated enum ExerciseLibrary {
    static let all: [ExerciseInfo] = {
        guard let url = Bundle.main.url(forResource: "ExerciseLibrary", withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return [] }
        do {
            return try JSONDecoder().decode([ExerciseInfo].self, from: data)
        } catch {
            // A typo in our own file. The pages still work, without texts.
            assertionFailure("ExerciseLibrary.json: \(error)")
            return []
        }
    }()

    private static let byName = Dictionary(all.map { ($0.name.lowercased(), $0) }) { first, _ in first }

    static func info(named name: String) -> ExerciseInfo? { byName[name.lowercased()] }
}

extension Exercise {
    /// nil for exercises we have no texts for, such as someone's own.
    var info: ExerciseInfo? { isCustom ? nil : ExerciseLibrary.info(named: name) }

    /// "Shoulders", "Push", "Compound".
    var tags: [String] {
        let muscles = muscleGroups.map(\.name)
        return muscles + (info?.tags ?? []).filter { !muscles.contains($0) }
    }

    /// The related exercises that are in the list, in our order.
    var variations: [Exercise] {
        guard let names = info?.variations, !names.isEmpty, let modelContext else { return [] }
        let found = (try? modelContext.fetch(FetchDescriptor<Exercise>(predicate: #Predicate { names.contains($0.name) && !$0.isArchived }))) ?? []
        return names.compactMap { name in found.first { $0.name == name } }
    }
}
