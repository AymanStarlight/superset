//
//  NumberInputTests.swift
//  SupersetTests
//

import Testing
@testable import Superset

@MainActor
struct NumberInputTests {
    private func typing(_ keys: String, kind: NumberInput.Kind = .weight, from value: Double? = nil) -> NumberInput {
        var input = NumberInput(kind: kind, value: value)
        for key in keys {
            switch key {
            case ".": input.press(.decimal)
            case "-": input.press(.minus)
            case "<": input.press(.delete)
            default: input.press(.digit(key.wholeNumberValue!))
            }
        }
        return input
    }

    @Test(arguments: [
        ("62.5", "62.5"), ("007", "7"), (".5", "0.5"), ("1.2.5", "1.25"), ("1.255", "1.25"), ("1234", "123"),
        ("-20", "-20"), ("20-", "-20"), ("20--", "20"), ("5<", ""), ("-5<", ""), ("0.5", "0.5"),
    ])
    func keysBuildANumber(keys: String, expected: String) {
        #expect(typing(keys).text == expected)
    }

    @Test func theFirstDigitReplacesTheNumber() {
        #expect(typing("6", from: 80).text == "6")
        #expect(typing("<", from: 82.5).text == "82.")
        #expect(typing("-", from: 80).text == "-80")
        #expect(typing(".5", from: 80).text == "0.5")
    }

    @Test func aHalfTypedNumberStillCounts() {
        #expect(typing("62.").value == 62)
        #expect(typing("5<").value == nil)
    }

    @Test func repsAreWholeAndPositive() {
        #expect(typing("-1.2", kind: .reps).text == "12")
    }

    @Test func theWheelStopsOnRoundNumbers() {
        let input = NumberInput(kind: .weight, value: 61.25)
        #expect([-2, -1, 0, 1, 2].map { input.value($0, stopsFrom: 61.25) } == [60.5, 61, 61.25, 61.5, 62])
    }

    @Test func theWheelHasEnds() {
        let input = NumberInput(kind: .reps, value: 2)
        #expect(input.stops(from: 2) == -2...997)
        #expect(input.value(-3, stopsFrom: 2) == nil)
    }

    @Test func weightsGoBelowZero() {
        let input = NumberInput(kind: .weight, value: 0.5)
        #expect([-3, -2, -1].map { input.value($0, stopsFrom: 0.5) } == [-1, -0.5, 0])
        #expect([-1, 1, 2].map { input.value($0, stopsFrom: -0.5) } == [-1, 0, 0.5])
        #expect(input.stops(from: 0) == -1998...1998)
    }
}
