//
//  CardSize.swift
//  Superset
//
//  How much room a workout takes on the home screen.
//

import Foundation

nonisolated enum CardSize: String, CaseIterable {
    /// `slim` is wide and flat, `large` is wide and tall.
    case slim, square, large

    var name: String { rawValue.capitalized }

    /// How many weeks a card has room for.
    var weeks: Int { self == .large ? 13 : 5 }

    /// The size you get by pulling the card's bottom corner. It goes where the finger goes.
    func pulled(_ direction: PullDirection) -> CardSize? {
        switch (self, direction) {
        case (.square, .right), (.large, .up): .slim
        case (.slim, .left), (.large, .left): .square
        case (.square, .down), (.slim, .down): .large
        default: nil
        }
    }
}

extension Workout {
    var cardSize: CardSize {
        get { savedCardSize.flatMap(CardSize.init) ?? .square }
        set { savedCardSize = newValue.rawValue }
    }
}
