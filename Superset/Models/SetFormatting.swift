//
//  SetFormatting.swift
//  Superset
//
//  Turns stored set values into display text. Weights are stored in kg
//  (ADR 0006); a kg/lb setting will plug in here later. Always with a decimal
//  point, whatever the phone's region uses.
//

import Foundation

enum SetFormatting {
    /// "60 kg", "102.5 kg". Rounded to 0.25 kg so stored floating-point noise never shows.
    static func weight(_ kg: Double?) -> String? {
        guard let kg else { return nil }
        return "\(number(kg)) kg"
    }

    /// "10 reps", "1 rep".
    static func reps(_ reps: Int?) -> String? {
        guard let reps else { return nil }
        return reps == 1 ? "1 rep" : "\(reps) reps"
    }

    /// Compact previous value for the Set Row: "60 × 8".
    static func previous(_ set: SetEntry?) -> String? {
        guard let set, let kg = set.weightKg, let reps = set.reps else { return nil }
        return "\(number(kg)) × \(reps)"
    }

    /// Parses user input like "62.5" or "62,5" (comma decimal locales).
    static func parseWeight(_ text: String) -> Double? {
        Double(text.replacingOccurrences(of: ",", with: ".").trimmingCharacters(in: .whitespaces))
    }

    static func parseReps(_ text: String) -> Int? {
        Int(text.trimmingCharacters(in: .whitespaces))
    }

    private static func number(_ kg: Double) -> String {
        let rounded = (kg * 4).rounded() / 4
        return rounded.formatted(.number.precision(.fractionLength(0...2)).locale(Locale(identifier: "en_US_POSIX")))
    }
}
