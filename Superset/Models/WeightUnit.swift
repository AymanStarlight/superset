//
//  WeightUnit.swift
//  Superset
//
//  Weights are always saved in kilograms (ADR 0006). This converts them for people who
//  think in pounds, on the way to the screen and back.
//

import Foundation

nonisolated enum WeightUnit: String, CaseIterable {
    case kg, lb

    private static let kgPerPound = 0.45359237

    /// Between two stops of the number wheel. About as large in both units.
    var step: Double { self == .kg ? 0.5 : 1 }

    /// The number to show. Rounded, so 135 lb doesn't come back as 134.99999.
    func value(fromKg kg: Double) -> Double {
        let exact = exactValue(fromKg: kg)
        return switch self {
        case .kg: (exact * 4).rounded() / 4
        case .lb: (exact * 2).rounded() / 2
        }
    }

    /// For sums, which get their own rounding.
    func exactValue(fromKg kg: Double) -> Double { self == .kg ? kg : kg / Self.kgPerPound }

    /// What to save for a number the user picked.
    func kg(from value: Double) -> Double { self == .kg ? value : value * Self.kgPerPound }
}
