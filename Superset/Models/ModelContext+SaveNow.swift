//
//  ModelContext+SaveNow.swift
//  Superset
//

import SwiftData

extension ModelContext {
    /// Writes changes straight away. Autosave runs on its own schedule, so a
    /// change made just before the app is killed would otherwise be lost.
    func saveNow() {
        do {
            try save()
        } catch {
            assertionFailure("Saving failed: \(error)")
        }
    }
}
