//
//  Notes.swift
//  Superset
//
//  Notes belong to a plan and to an exercise, not to one session, so they're there again
//  next time. An exercise has the same note in every plan.
//

import Foundation
import SwiftData

extension Exercise {
    /// Notes used to be saved with a session. Moves them to their exercise, newest first.
    /// Runs at every launch, but only does something the first time after the update.
    static func upgradeOldNotes(in context: ModelContext) throws {
        for exercise in try context.fetch(FetchDescriptor<Exercise>()) {
            let entries = exercise.sessionEntries
                .filter { !$0.oldNotes.isEmpty }
                .sorted { ($0.session?.startedAt ?? .distantPast) > ($1.session?.startedAt ?? .distantPast) }
            guard !entries.isEmpty else { continue }

            var notes = exercise.notes.isEmpty ? [] : [exercise.notes]
            for note in entries.map(\.oldNotes.trimmed) where !note.isEmpty && !notes.contains(note) { notes.append(note) }
            exercise.notes = notes.joined(separator: "\n")
            for entry in entries { entry.oldNotes = "" }
        }
        try context.save()
    }
}

extension String {
    nonisolated var trimmed: String { trimmingCharacters(in: .whitespacesAndNewlines) }
}
