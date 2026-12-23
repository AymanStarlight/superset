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
    case remove
    case replace
    case settings
    /// Between two exercises that can become a superset.
    case supersetOff
    case supersetOn

    // Apple's SF Symbols
    case add
    case clear
    case disclosure
    /// On a button that opens choices.
    case expand
    case more
    case nextBelow
    case nextForward
    case notes

    var image: Image {
        switch self {
        case .check: Image(.iconCheck)
        case .close: Image(.iconClose)
        case .remove: Image(.iconTrash)
        case .replace: Image(.iconReplace)
        case .settings: Image(.iconSliders)
        case .supersetOff: Image(.iconSupersetOff)
        case .supersetOn: Image(.iconSupersetOn)
        case .add: Image(systemName: "plus")
        case .clear: Image(systemName: "xmark")
        case .disclosure: Image(systemName: "chevron.right")
        case .expand: Image(systemName: "chevron.down")
        case .more: Image(systemName: "ellipsis")
        case .nextBelow: Image(systemName: "arrow.down")
        case .nextForward: Image(systemName: "arrow.right")
        case .notes: Image(systemName: "clipboard")
        }
    }
}
