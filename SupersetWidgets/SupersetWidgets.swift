//
//  SupersetWidgets.swift
//  SupersetWidgets
//
//  Everything Superset draws outside the app. iOS runs it as a separate program.
//

import SwiftUI
import WidgetKit

@main
struct SupersetWidgets: WidgetBundle {
    var body: some Widget {
        WorkoutLiveActivity()
    }
}
