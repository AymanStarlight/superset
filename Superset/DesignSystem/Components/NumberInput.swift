//
//  NumberInput.swift
//  Superset
//
//  The rules behind the number picker: what each key does to the text, and
//  which values the wheel stops at. No UI, so it's easy to test.
//

import Foundation

struct NumberInput {
    enum Kind { case weight, reps }
    enum Key: Hashable { case digit(Int), decimal, minus, delete }

    let kind: Kind
    /// Only matters for weights. All values here are in this unit.
    let unit: WeightUnit
    /// Empty when everything was erased.
    private(set) var text: String
    /// False until the first key. That key replaces the number instead of adding to it.
    private(set) var isTyping = false

    init(kind: Kind, value: Double?, unit: WeightUnit = .kg) {
        self.kind = kind
        self.unit = unit
        text = value.map(Self.text) ?? ""
    }

    var value: Double? { Double(text) }

    /// Machines that help you lift count as negative weight.
    var allowsMinus: Bool { kind == .weight }
    var allowsDecimals: Bool { kind == .weight }
    /// Between two stops of the wheel.
    var step: Double { kind == .weight ? unit.step : 1 }

    // MARK: - Keys

    mutating func press(_ key: Key) {
        switch key {
        case .digit(let digit):
            type(String(digit))
        case .decimal:
            guard allowsDecimals, !(isTyping && text.contains(".")) else { return }
            type(isTyping && !["", "-"].contains(text) ? "." : "0.")
        case .minus:
            guard allowsMinus else { return }
            text = text.hasPrefix("-") ? String(text.dropFirst()) : "-" + text
        case .delete:
            text.removeLast(min(1, text.count))
            if text == "-" { text = "" }
        }
        isTyping = true
    }

    private mutating func type(_ new: String) {
        var result = isTyping ? text : ""
        // No leading zeros.
        if new != ".", result == "0" || result == "-0" { result.removeLast() }
        result += new
        let parts = result.drop { $0 == "-" }.split(separator: ".", omittingEmptySubsequences: false)
        guard parts[0].count <= 3, parts.count < 2 || parts[1].count <= 2 else { return }
        text = result
    }

    // MARK: - Wheel

    mutating func set(_ value: Double) {
        text = Self.text(value)
        isTyping = false
    }

    /// The value `count` stops away from `base`. Stops are on round numbers, so from
    /// 61.25 the next one is 61.5. nil past either end.
    func value(_ count: Int, stopsFrom base: Double) -> Double? {
        guard stops(from: base).contains(count) else { return nil }
        guard count != 0 else { return base }
        let start = count > 0 ? (base / step).rounded(.down) : (base / step).rounded(.up)
        return (start + Double(count)) * step
    }

    /// How many stops there are below and above `base`. Weights go below zero, reps don't.
    func stops(from base: Double) -> ClosedRange<Int> {
        let lowest: Double = allowsMinus ? -999 : 0
        let down = Int((base / step).rounded(.up) - lowest / step)
        let up = Int(999 / step - (base / step).rounded(.down))
        return -max(down, 0)...max(up, 0)
    }

    static func text(_ value: Double) -> String {
        value.formatted(.number.precision(.fractionLength(0...2)).grouping(.never).locale(Locale(identifier: "en_US_POSIX")))
    }
}
