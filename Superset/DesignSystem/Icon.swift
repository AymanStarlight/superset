//
//  Icon.swift
//  Superset
//
//  Every icon in the app, named by what it's for. Screens never name a symbol
//  directly, so changing an icon means changing one line here (ADR 0008).
//

import SwiftUI

enum Icon {
    // Ours, drawn by design/icons/generate.py
    case check
    case close
    /// What was done or searched before. The same clock as `restTimer`.
    case history
    case info
    /// `close` is the same arrow, pointing down.
    case nextAbove
    case nextBelow
    case nextForward
    case notes
    case progress
    case remove
    case replace
    case restTimer
    case schedule
    case search
    case settings
    /// Between two exercises that can become a superset.
    case supersetOff
    case supersetOn

    // Apple's SF Symbols
    case add
    case clear
    case deleteKey
    case disclosure
    case dropSet
    /// On a button that opens choices.
    case expand
    case minus
    case more
    case muscles
    case pause
    case play
    case power
    case sound
    case warmup

    var image: Image {
        switch self {
        case .check: Image(.iconCheck)
        case .close: Image(.iconClose)
        case .history: Image(.iconClock)
        case .info: Image(.iconInfo)
        case .nextAbove: Image(.iconArrowUp)
        case .nextBelow: Image(.iconClose)
        case .nextForward: Image(.iconArrowRight)
        case .notes: Image(.iconPencil)
        case .progress: Image(.iconBars)
        case .remove: Image(.iconTrash)
        case .replace: Image(.iconReplace)
        case .restTimer: Image(.iconClock)
        case .schedule: Image(.iconCalendar)
        case .search: Image(.iconSearch)
        case .settings: Image(.iconSliders)
        case .supersetOff: Image(.iconSupersetOff)
        case .supersetOn: Image(.iconSupersetOn)
        case .add: Image(systemName: "plus")
        case .clear: Image(systemName: "xmark")
        case .deleteKey: Image(systemName: "delete.left")
        case .disclosure: Image(systemName: "chevron.right")
        case .dropSet: Image(systemName: "arrow.down.right")
        case .expand: Image(systemName: "chevron.down")
        case .minus: Image(systemName: "minus")
        case .more: Image(systemName: "ellipsis")
        case .muscles: Image(systemName: "scope")
        case .pause: Image(systemName: "pause")
        case .play: Image(systemName: "play")
        case .power: Image(systemName: "power")
        case .sound: Image(systemName: "speaker.wave.2")
        case .warmup: Image(systemName: "bolt")
        }
    }
}
