# Superset

iOS gym tracker. My first iOS app and a portfolio piece. The global `~/.claude/CLAUDE.md` **Learning mode** applies: Claude writes the code and explains what's worth knowing; Ayman reviews and makes the decisions.

Use Xcode 27 and iOS 27 simulators only.

## Stack
- Xcode 27, **iOS 27.0+**, iPhone only, **Swift 6 language mode**
- SwiftUI, SwiftData, Swift Charts, Swift Testing
- Default actor isolation: `MainActor`; Approachable Concurrency on
- Verify newer APIs against the installed SDK before recommending them; don't rely on memory

## Source of truth (update these instead of re-deriving)
- `design/tokens.json`: design tokens (DTCG), the only source of truth. Sketch mirrors it and is re-synced for the redesign.
- `docs/design-system.md`, `docs/feature-inventory.md`
- `docs/decisions/`: ADRs. Check before making a structural choice; write one for any decision that would be expensive to reverse.
- `docs/learning-log.md`: add an entry per session. Ayman writes "In my own words".
- `docs/swift-concepts.md`: Swift/SwiftUI field guide with TS/Angular comparisons. Extend it whenever a new core concept appears.

## Structure (ADR 0005)
```
Superset/App/  DesignSystem/  Models/  Features/<Feature>/
SupersetWidgets/   the Live Activity: its own target, shares only Theme.swift and WorkoutActivity.swift (ADR 0010)
```
Features never import from other features; shared code goes in `DesignSystem/` or `Models/`.

## Conventions
- UI uses semantic tokens only (`Theme`). No hardcoded colors, font sizes or spacing in views.
- Fonts scale with Dynamic Type; numbers that change (timers, weights) use monospaced digits.
- Every screen has a `#Preview` with sample data.
- Accessibility labels on icon-only buttons; minimum touch target is 44pt.
- Layouts must look good on every iPhone size iOS 27 supports, 375pt to 440pt wide, including short screens (iPhone SE, 667pt tall). No widths tied to one device; allow for the longest realistic text.
- Commit straight to `main`, using conventional commits with one concern each.

## Design source
Code-first during the clone phase (see `docs/design-system.md` → Workflow): build screens in SwiftUI from reference screenshots. Ask Ayman for the screenshots a task needs instead of searching Sketch; saved ones live in `design/reference/` (git-ignored). Sketch (`Superset.sketch`) returns for the redesign and marketing.

The Dropset screenshots are reference material only. The shipped app must not use Dropset's name, icon, art or copy.
