//
//  SetFormattingTests.swift
//  SupersetTests
//

import Foundation
import Testing
@testable import Superset

/// App code is main-actor isolated by default (project setting), so tests calling it are too.
@MainActor
struct SetFormattingTests {
    @Test(arguments: [
        ("62.5", 62.5),
        ("62,5", 62.5),
        (" 100 ", 100.0),
    ])
    func parsesWeight(input: String, expected: Double) {
        #expect(SetFormatting.parseWeight(input) == expected)
    }

    @Test(arguments: ["", "abc", "6(", "1.2.3"])
    func rejectsInvalidWeight(input: String) {
        #expect(SetFormatting.parseWeight(input) == nil)
    }

    @Test func repsUseSingularForOne() {
        #expect(SetFormatting.reps(1) == "1 rep")
        #expect(SetFormatting.reps(8) == "8 reps")
        #expect(SetFormatting.reps(nil) == nil)
    }

    @Test func weightHidesFloatingPointNoise() {
        // 135 lb converted to kg and back can leave tiny errors (ADR 0006).
        let en = Locale(identifier: "en_US")
        #expect(SetFormatting.weight(61.234999999, locale: en) == "61.25 kg")
        #expect(SetFormatting.weight(60, locale: en) == "60 kg")
    }

    @Test func previousNeedsBothValues() {
        let complete = SetEntry(order: 0, weightKg: 60, reps: 8)
        let partial = SetEntry(order: 0, weightKg: 60, reps: nil)
        #expect(SetFormatting.previous(complete) == "60 × 8")
        #expect(SetFormatting.previous(partial) == nil)
        #expect(SetFormatting.previous(nil) == nil)
    }
}
