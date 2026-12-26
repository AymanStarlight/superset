//
//  SetFormatting.swift
//  Superset
//
//  Turns stored set values into display text. Weights are stored in kg
//  and shown in the unit from the settings (ADR 0006). Always with a decimal point,
//  whatever the phone's region uses.
//

import Foundation

enum SetFormatting {
    /// "60 kg", "132.5 lb".
    static func weight(_ kg: Double?, in unit: WeightUnit) -> String? {
        guard let kg else { return nil }
        return "\(number(kg, in: unit)) \(unit.rawValue)"
    }

    /// "12,450 kg": many sets together, so without decimals.
    static func totalWeight(_ kg: Double, in unit: WeightUnit) -> String {
        let value = unit.exactValue(fromKg: kg)
        return "\(value.formatted(.number.precision(.fractionLength(0)).locale(Locale(identifier: "en_US")))) \(unit.rawValue)"
    }

    /// "10 reps", "1 rep".
    static func reps(_ reps: Int?) -> String? {
        guard let reps else { return nil }
        return reps == 1 ? "1 rep" : "\(reps) reps"
    }

    /// Compact previous value for the Set Row: "60 × 8".
    static func previous(_ set: SetEntry?, in unit: WeightUnit) -> String? {
        guard let set, let kg = set.weightKg, let reps = set.reps else { return nil }
        return "\(number(kg, in: unit)) × \(reps)"
    }

    /// Parses user input like "62.5" or "62,5" (comma decimal locales).
    static func parseWeight(_ text: String) -> Double? {
        Double(text.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces))
    }

    static func parseReps(_ text: String) -> Int? {
        Int(text.trimmingCharacters(in: .whitespaces))
    }

    private static func number(_ kg: Double, in unit: WeightUnit) -> String {
        unit.value(fromKg: kg).formatted(.number.precision(.fractionLength(0...2)).locale(Locale(identifier: "en_US_POSIX")))
    }
}
