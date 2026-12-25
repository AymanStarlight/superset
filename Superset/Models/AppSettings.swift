//
//  AppSettings.swift
//  Superset
//
//  The preferences for the whole app. Kept in UserDefaults, iOS's place for a handful of
//  simple values, and not in the database with the workouts.
//

import SwiftUI

@Observable
final class AppSettings {
    var unit: WeightUnit { didSet { store.set(unit.rawValue, forKey: Key.unit) } }
    var rest: RestSetting {
        didSet {
            store.set(rest.isOn, forKey: Key.restIsOn)
            store.set(rest.seconds, forKey: Key.restSeconds)
            store.set(rest.countsDown, forKey: Key.restCountsDown)
        }
    }

    /// How loud the timers are. 0 is off.
    var soundLevel: Int { didSet { store.set(soundLevel, forKey: Key.soundLevel) } }
    static let soundLevels = 0...10

    @ObservationIgnored private let store: UserDefaults

    private enum Key {
        static let unit = "unit"
        static let restIsOn = "rest.isOn"
        static let restSeconds = "rest.seconds"
        static let restCountsDown = "rest.countsDown"
        static let soundLevel = "sound.level"
    }

    /// Tests bring their own store, so they don't touch the real settings.
    init(store: UserDefaults = .standard) {
        self.store = store
        let standard = RestSetting()
        unit = store.string(forKey: Key.unit).flatMap(WeightUnit.init) ?? .kg
        rest = RestSetting(
            isOn: store.object(forKey: Key.restIsOn) as? Bool ?? standard.isOn,
            seconds: store.object(forKey: Key.restSeconds) as? Int ?? standard.seconds,
            countsDown: store.object(forKey: Key.restCountsDown) as? Bool ?? standard.countsDown
        )
        soundLevel = store.object(forKey: Key.soundLevel) as? Int ?? Self.soundLevels.upperBound
    }
}

/// Screens read the values from here, so only the settings themselves need the object.
extension EnvironmentValues {
    @Entry var weightUnit = WeightUnit.kg
    @Entry var restSetting = RestSetting()
    @Entry var soundLevel = 0
}

extension View {
    func appSettings(_ settings: AppSettings) -> some View {
        environment(\.weightUnit, settings.unit)
            .environment(\.restSetting, settings.rest)
            .environment(\.soundLevel, settings.soundLevel)
    }
}
