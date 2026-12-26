# Superset

iOS gym tracker. My first iOS app and a portfolio piece. This file is for every AI agent; `CLAUDE.md` only points here.

## Working together
- **Learning by building.** The agent writes the code and explains what's worth knowing: new concepts and non-obvious choices. Ayman reviews and makes the decisions; show trade-offs instead of solving them silently.
- Before a chunk of work: a few lines on what and why. After it: a short recap of what there was to learn.
- Ayman dictates messages. Say how you read an odd phrase instead of building it literally.
- Not sure something is possible? Do a quick web search before saying it isn't.
- Commit only after Ayman tried the change and said it's right. The tests must pass before a push.

## Checking your work
Scripts in `scripts/`; what they make goes in `build/` (git-ignored). Each explains itself at the top.

| To | Run |
|---|---|
| See one screen or component, in seconds | `scripts/preview.py FILE` (`--device "iPhone 11 Pro"`, `--text "AX 1"`) |
| Build and open the app in the simulator | `scripts/run.sh` |
| Run all unit tests | `scripts/test.sh` |
| Look at an animation frame by frame | `scripts/record.sh start`, then `stop` |
| Keep Ayman's simulator workouts safe | `scripts/data.sh save` before trying things, `restore` after |
| Install on the connected iPhone | `scripts/phone.sh` |

- While designing, check with previews; use the running app for gestures, animations and flows. Don't run these at the same time as each other, except previews.
- Tapping and swiping needs a simulator tool. If yours has none: `xcrun mcpbridge`, the MCP server that comes with Xcode, can do it.
- Use only the **iPhone 18 Pro** simulator. Other sizes: previews.
- Look at every UI change yourself before handing it over: the narrow 375pt screen, the longest realistic text and a larger text size too.
- Try gestures the way people make them: fast, short, twice in a row, and right after closing something.
- After a finished change, leave the new build open in the simulator and install it on the connected iPhone.

## Stack
- Xcode 27 and iOS 27 simulators only; **iOS 27.0+**, iPhone only, **Swift 6 language mode**
- SwiftUI, SwiftData, Swift Charts, Swift Testing
- Default actor isolation: `MainActor`; Approachable Concurrency on
- Verify newer APIs against the installed SDK before recommending them; don't rely on memory

## Source of truth (update these instead of re-deriving)
- `design/tokens.json`: design tokens (DTCG), the only source of truth. Sketch mirrors it and is re-synced for the redesign.
- `docs/design-system.md`, `docs/feature-inventory.md` (what's built and what isn't yet)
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
- One icon per meaning, everywhere. Ask before using a different one.
- Sheets can be closed by pulling down anywhere, except in a process where something would get lost.
- Commit straight to `main`, using conventional commits with one concern each.

## Design source
Code-first during the clone phase (see `docs/design-system.md` → Workflow): build screens in SwiftUI from reference screenshots. Ask Ayman for the screenshots a task needs instead of searching Sketch; saved ones live in `design/reference/` (git-ignored). Sketch (`Superset.sketch`) returns for the redesign and marketing.

While cloning, copy the screenshots exactly: texts, icons, weights and spacing. No wording or design of your own until Ayman asks for it.

The Dropset screenshots are reference material only. The shipped app must not use Dropset's name, icon, art or copy.
