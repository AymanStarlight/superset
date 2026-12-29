//
//  Theme.swift
//  Superset
//
//  Design tokens for SwiftUI. Mirrors design/tokens.json (ADR 0001).
//  Views use the semantic names here, never raw values.
//

import SwiftUI

enum Theme {

    // MARK: - Palette (private: views must use semantic colors)

    fileprivate enum Palette {
        static let black = Color(hex: 0x000000)
        static let gray950 = Color(hex: 0x0A0A0D)
        static let gray900 = Color(hex: 0x18181A)
        static let gray850 = Color(hex: 0x222226)
        static let gray800 = Color(hex: 0x2E2E33)
        static let gray700 = Color(hex: 0x46474C)
        static let gray600 = Color(hex: 0x55555A)
        static let gray500 = Color(hex: 0x8A8A90)
        static let gray300 = Color(hex: 0xB7B7B8)
        static let gray200 = Color(hex: 0xE4E4E7)
        static let gray100 = Color(hex: 0xE9E9EB)
        static let white = Color(hex: 0xFFFFFF)
        static let slate950 = Color(hex: 0x151718)
        static let slate500 = Color(hex: 0x71717E)
        static let mauve200 = Color(hex: 0xD6CEE6)
        static let red500 = Color(hex: 0xDD2330)
    }

    // MARK: - Colors

    enum Colors {
        // Background
        static let canvas = Palette.gray950
        static let inset = Palette.gray900
        /// The number being edited, set into its sheet.
        static let well = Palette.slate950
        static let surface = Palette.gray850
        static let surfaceRaised = Palette.gray800
        /// Buttons and chips that sit on a surface: bottom bars and sheets.
        static let surfaceTop = Palette.gray700
        /// Laid at 50% over the page behind a full-height sheet.
        static let recedingPage = Palette.mauve200
        /// Dims everything behind an open menu or bottom sheet.
        static let scrim = Palette.black.opacity(0.3)

        // Text
        static let textPrimary = Palette.white
        static let textSecondary = Palette.gray300
        static let textTertiary = Palette.gray500
        static let textOnAccent = Palette.gray950
        /// Icons on a well.
        static let iconOnWell = Palette.slate500

        // Border
        static let borderSubtle = Palette.gray800
        static let borderStrong = Palette.gray600
        static let separator = Palette.gray700
        /// The body in a picture of an exercise, behind its lines.
        static let figure = Palette.gray700

        // Accent
        static let accent = Palette.white
        static let accentTrack = Palette.gray800
        /// Light behind a page (`DotGlow`).
        static let glow = Palette.mauve200

        /// Behind a white icon, for actions that take something away.
        static let destructive = Palette.red500

        // Inverse (rest timer fill, interval timer "work" phase, active filter bar)
        enum Inverse {
            static let canvas = Palette.white
            static let surfaceRaised = Palette.gray100
            static let text = Palette.gray950
            static let textSecondary = Palette.gray600
        }
    }

    // MARK: - Typography

    enum TextStyle: CaseIterable {
        case displayXL, input, displayL, metric, headline, title1, option, title2, key, panelTitle, title3, bodyStrong, callout, label, body, caption, index

        /// Base size in points at the default Dynamic Type setting.
        var size: CGFloat {
            switch self {
            case .displayXL: 90
            case .input: 56
            case .displayL: 48
            case .metric: 36
            case .headline: 34
            case .title1: 32
            case .option: 30
            case .title2: 26
            case .key: 23
            case .panelTitle: 22
            case .title3: 18
            case .bodyStrong: 17
            case .callout: 16
            case .label: 15
            case .body: 15
            case .caption: 13
            case .index: 11
            }
        }

        var weight: Font.Weight {
            switch self {
            case .headline, .title1, .option, .title2: .bold
            case .key, .body, .caption: .regular
            default: .semibold
            }
        }

        /// Letter spacing in points (tokens.json `letterSpacing`).
        var tracking: CGFloat {
            switch self {
            case .displayXL: -2
            case .input, .displayL: -1
            case .metric, .headline: -0.5
            case .title1, .option: -0.4
            default: 0
            }
        }

        /// Line height as a multiple of the font size (tokens.json `lineHeight`).
        var lineHeight: CGFloat {
            switch self {
            case .displayL: 1.0
            // Roomier, so the digits sit in the middle of their line.
            case .displayXL, .input, .metric: 1.2
            case .headline: 1.1
            case .title1, .option, .title2: 1.15
            case .key, .panelTitle, .title3: 1.25
            case .bodyStrong, .label, .caption, .index: 1.3
            case .callout: 1.4
            case .body: 1.45
            }
        }

        /// The system text style this one scales alongside under Dynamic Type.
        var relativeTo: Font.TextStyle {
            switch self {
            case .displayXL, .input, .displayL, .metric, .headline: .largeTitle
            case .title1, .option: .title
            case .title2, .key, .panelTitle: .title2
            case .title3: .title3
            case .bodyStrong: .body
            case .callout: .callout
            case .label, .body: .subheadline
            case .caption: .footnote
            case .index: .caption2
            }
        }

        /// Numbers that change in place (timers, weights) use fixed-width digits
        /// so the text doesn't jitter as values update.
        var usesMonospacedDigits: Bool {
            switch self {
            case .displayXL, .input, .displayL, .metric: true
            default: false
            }
        }

        /// Upper bound on Dynamic Type growth. Huge display numbers would break
        /// layouts at accessibility sizes, so they stop growing earlier.
        var maxScale: CGFloat {
            switch self {
            case .displayXL, .input, .displayL: 1.2
            case .metric, .headline, .title1, .option, .title2, .key, .panelTitle: 1.5
            default: .infinity
            }
        }
    }

    /// Outfit (ADR 0003). One file holds every weight. Setting it with `weight` keeps parts of
    /// a text free to be bolder.
    static func font(size: CGFloat, weight: Font.Weight, evenDigits: Bool = false) -> Font {
        // Fixed, because `textStyle` already scales the size.
        let font = Font.custom("Outfit", fixedSize: size).weight(weight)
        return evenDigits ? font.monospacedDigit() : font
    }

    // MARK: - Spacing (4pt grid)

    enum Spacing {
        static let xxs: CGFloat = 4
        static let xs: CGFloat = 8
        static let sm: CGFloat = 12
        static let md: CGFloat = 16
        static let lg: CGFloat = 20
        static let xl: CGFloat = 24
        static let xxl: CGFloat = 32
        static let xxxl: CGFloat = 40

        static let screenMargin = md
        static let cardPadding = md
        static let gridGap = sm
        /// How far a drop set is indented under its working set (ADR 0004).
        static let dropIndent = xl
    }

    // MARK: - Radius

    enum Radius {
        static let control: CGFloat = 12
        /// A row picked up to be moved.
        static let row: CGFloat = 16
        static let card: CGFloat = 20
        static let menu: CGFloat = 24
        static let chart: CGFloat = 28
        /// Full-height and bottom sheets. The page card behind uses it too, scaled to 90%.
        static let sheetFull: CGFloat = 32
        // Pills: use `Capsule()` rather than a large radius.
    }

    // MARK: - Size

    enum Size {
        static let iconButton: CGFloat = 46
        static let pillHeight: CGFloat = 46
        static let chipHeight: CGFloat = 48
        static let searchField: CGFloat = 50
        static let dropdown: CGFloat = 40
        static let chart: CGFloat = 405
        static let menuWidth: CGFloat = 240
        static let menuRow: CGFloat = 53
        /// The number picker: the window onto its wheel, one number on it, and a key.
        static let wheel: CGFloat = 152
        static let wheelRow: CGFloat = 72
        static let key: CGFloat = 80
        /// The new-workout wheels: a type, and a big number of days. Also for rest lengths.
        static let wheelLine: CGFloat = 56
        static let wheelNumber: CGFloat = 90
        static let switchWidth: CGFloat = 57
        static let switchHeight: CGFloat = 32
        static let stepNumber: CGFloat = 34
        static let border: CGFloat = 1
    }

    // MARK: - Motion

    enum Motion {
        static let fast: Animation = .snappy(duration: 0.15)
        static let base: Animation = .smooth(duration: 0.25)
        static let slow: Animation = .smooth(duration: 0.4)
        /// Light that dies down.
        static let afterglow: Animation = .smooth(duration: 1.1)
        /// A whole page sliding to the next exercise. Shaped like a finger swipe: it picks up
        /// speed for about 0.06 s, then glides to rest.
        static let page: Animation = .smooth(duration: 0.38)
        /// Something small clicking into place.
        static let snap: Animation = .bouncy(duration: 0.25, extraBounce: 0.1)
        /// Bottom sheets. iOS uses 0.344 for its own (read from a running one on 27.2),
        /// but ours travel a much shorter way, so that felt slow.
        static let sheet = Spring(duration: 0.2, bounce: 0)
        /// The workout panel. It travels the whole screen, so it takes its time and arrives
        /// softly. Into the bar it's a bit bouncier: something small clicks into place.
        static let panelOpen = Spring(duration: 0.45, bounce: 0.08)
        static let panelDock = Spring(duration: 0.42, bounce: 0.14)
        static let panelAway = Spring(duration: 0.4, bounce: 0)
        /// One sheet making way for the next. Quicker, because there are two slides in a row.
        static let sheetSwap = Spring(duration: 0.15, bounce: 0)
        /// How long the number wheel runs on after a flick, in seconds: every time this
        /// passes, about a third of its speed is left.
        static let glide = 0.35
    }
}

// MARK: - Text style modifier

private struct ThemeTextStyleModifier: ViewModifier {
    let style: Theme.TextStyle
    @ScaledMetric private var scaledSize: CGFloat

    init(style: Theme.TextStyle) {
        self.style = style
        _scaledSize = ScaledMetric(wrappedValue: style.size, relativeTo: style.relativeTo)
    }

    func body(content: Content) -> some View {
        let size = min(scaledSize, style.size * style.maxScale)
        return content
            .font(Theme.font(size: size, weight: style.weight, evenDigits: style.usesMonospacedDigits))
            // Not `tracking`: that takes joined letters like the "tt" in "Settings" apart.
            .kerning(style.tracking)
            .lineHeight(.multiple(factor: style.lineHeight))
    }
}

extension View {
    /// Applies a Superset text style: size, weight, tracking, line height and Dynamic Type scaling.
    func textStyle(_ style: Theme.TextStyle) -> some View {
        modifier(ThemeTextStyleModifier(style: style))
    }

    /// Centers one line by its digits or capitals. A font leaves more room above them than
    /// below, so centering the whole line leaves big text visibly too low. Same style as the text.
    func centersCapitals(of style: Theme.TextStyle) -> some View {
        // Outfit's capitals are 0.7 of the font size.
        let capitals = 0.7 / style.lineHeight
        return alignmentGuide(VerticalAlignment.center) { line in
            line[.firstTextBaseline] - line.height * capitals / 2
        }
    }
}

// MARK: - Hex helper

fileprivate extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xFF) / 255,
            green: Double((hex >> 8) & 0xFF) / 255,
            blue: Double(hex & 0xFF) / 255
        )
    }
}
