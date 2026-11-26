//
//  SupersetApp.swift
//  Superset
//
//  Created by Ayman Ait Laaguid on 26/11/2026.
//

import SwiftUI

@main
struct SupersetApp: App {
    var body: some Scene {
        WindowGroup {
            ContentView()
                // v1 is dark-only (docs/design-system.md). Applied at the root so
                // system UI (status bar, sheets, keyboards) matches the canvas.
                .preferredColorScheme(.dark)
        }
    }
}
