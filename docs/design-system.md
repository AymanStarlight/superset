# Superset — Design System (v0, extracted)

Extracted from the reference screenshots in `Superset.sketch` → section **Dropset**.
Token values live in [`design/tokens.json`](../design/tokens.json). This doc explains them.

## How values were measured

- **Colors** were read as raw pixels from the unframed screenshots (the 562×1218 ones in "Stack 2"). The device-mockup strip at the top has a lighting gradient baked in, so it wasn't used for color.
- **Sizes** were converted from screenshot pixels using a scale of 562 / 402 ≈ 1.4. They're accurate to about ±2pt and snapped to a 4pt grid.
- **Confidence:** high for the color ramp, medium for type sizes and radii, low for motion (it can't be seen in stills).

## Principles

1. **Monochrome, with white as the only accent.** Hierarchy comes from luminance steps, not hue. This makes the one inverted screen (the interval timer) feel dramatic.
2. **Numbers are the hero.** Weights, timers and reps use the largest type on screen.
3. **Soft surfaces.** Cards are slightly lighter than the canvas and have a 1pt stroke in the next gray step. There are no shadows.
4. **Everything tappable is a pill or a circle.** Chips, buttons, dropdowns and icon buttons all use fully rounded shapes.
5. **Sheets everywhere.** Most flows are modal sheets with a top handle, a back or close arrow, and an optional inline progress bar.

## Color

Gray ramp, darkest to lightest:

| Token | Hex | Used for |
|---|---|---|
| `background.canvas` | `#0A0A0D` | Screen and sheet background |
| `background.inset` | `#18181A` | Pressed rows, the slot a dragged row lands in |
| `background.well` | `#151718` | The number being edited in the number picker |
| `background.surface` | `#222226` | Cards, widgets, chart container |
| `background.surface-raised` | `#2E2E33` | Pills, icon circles, secondary buttons, progress track |
| `border.separator` | `#46474C` | Dividers, chart grid |
| `border.strong` | `#55555A` | Chip outlines |
| `text.tertiary` | `#8A8A90` | Placeholders (always in the regular weight), inactive tabs, axis labels |
| `text.secondary` | `#B7B7B8` | Descriptions, subtitles |
| `text.primary` / `accent.default` | `#FFFFFF` | Text, primary CTA, checked state, chart line |

The **inverse** set (white canvas, `#E9E9EB` raised surface, near-black text) is used only during the active "work" phase of the interval timer.

> **No semantic colors yet** (success, warning, destructive). The reference app avoids them. We'll need at least a destructive red for deleting things, and probably a "PR / personal best" highlight. That's a good first place for Superset to have its own identity.

## Typography

The app uses **Outfit** ([ADR 0003](decisions/0003-typeface.md)), the closest free match to the reference's geometric grotesk. One variable font file in `Superset/DesignSystem/Fonts/` holds every weight, for the app and the Live Activity.

| Token | Size / weight | Example |
|---|---|---|
| `display-xl` | 90 / semibold, mono digits | `0:16` interval timer |
| `display-l` | 48 / semibold | Wheel pickers (`75 .0`) |
| `metric` | 36 / semibold | `190 lbs`, `3.200 lbs`, rest timer |
| `headline` | 34 / bold | Onboarding questions |
| `title-1` | 32 / bold | Screen titles ("Bench press", "Add") |
| `option` | 30 / bold | Choices in a full-page wheel ("Full body") |
| `title-2` | 26 / bold | Letters in A–Z lists |
| `panel-title` | 22 / semibold | Sheet titles, the bar under a running workout |
| `title-3` | 18 / semibold | List row titles |
| `body-strong` | 17 / semibold | Card titles, chips, buttons |
| `callout` | 16 / semibold | Tabs, questions in a flow |
| `body` | 15 / regular | Descriptions |
| `caption` | 13 / regular | Subtitles ("Fridays", "31 min ago") |
| `index` | 11 / semibold | Letter strip beside A–Z lists |

**Unit suffixes** ("lbs", "kg") are set smaller and in secondary color, next to the big number. Use this as a reusable pattern (`MetricValue`).

In SwiftUI these map to custom `Font` styles that scale with Dynamic Type through `relativeTo:`. Don't use fixed sizes.

## Spacing, radius, size

- 4pt grid. Screen margin is 16, card padding is 16, widget grid gap is 12.
- Radii: checkbox 12, picked-up row 16 (its drop slot 12), cards 20, sheets 32, pills fully rounded. Sheets touch the screen edges and keep square bottom corners; the screen rounds them.
- Icon buttons and row badges are 46pt circles, above the 44pt minimum touch target. Pills are 46 tall; onboarding chips are 48.
- Icons are outline style with roughly a 2pt stroke and round ends: SF Symbols, plus our own drawn by `design/icons/generate.py` ([ADR 0008](decisions/0008-icons.md)). In code, always use `Icon`, never a symbol name. One drawing per meaning, everywhere: every arrow that moves you through the app is our own.

## Components found

| Component | Variants / states | Where |
|---|---|---|
| **Set Row** ✅ exists in Sketch | default · completed · (editing) | Exercise logging |
| Value Chip (outlined) | weight · reps · empty | Inside Set Row |
| Checkbox | unchecked · checked | Set Row |
| Icon Button (circle) | sizes S/M · filled/raised | Headers, Add sheet |
| Pill Button | primary (white) · secondary (raised) · with icon | CTAs, "Create/Get/Add" |
| Dropdown Pill | default · open | Chart filters |
| Choice Chip | default · selected | Onboarding answers |
| Widget Card | workout (ring + count) · metric · calendar heatmap · volume (slim) · empty/add | Dashboard |
| Skyline | 5 weeks (slim, square) · 13 weeks (large) · filling · in progress | Workout card |
| PocketGlow | at rest · a workout held over it | Folder |
| Sheet Header | back · close (↓) · with progress bar | All sheets |
| List Row | icon + title + subtitle + trailing (button / chevron) | Add, Settings |
| Timer Bar | dark · inverse, progress fill | Bottom of active workout |
| Tab Bar | 4 tabs: dashboard · calendar · progress · chat | Root |
| Wheel Picker | integer · decimal | Onboarding, keypad (built: `NumberPicker`) |
| Snap Wheel | text · number | New workout: type and number of days (built: `SnapWheel`) |
| Line Chart | with grid + right-side axis labels | Progress |

## Open decisions (for you)

1. **Typeface.** Outfit, see [ADR 0003](decisions/0003-typeface.md).
2. ~~**Light mode.**~~ **Decided (2026-11-26): dark-only for v1.** The app is locked with `.preferredColorScheme(.dark)` at the root, so system UI (status bar, sheets, keyboard) matches the canvas. Every color stays semantic, so light mode later is just a new set of values.
3. **Accent color.** Keeping it pure white is very "Dropset". Your own take could add one signature color, used sparingly (for PRs, the active set, streaks).

## Workflow: code-first during the clone phase

**Decided 2026-12-08.** During the clone phase, screens are built straight in SwiftUI from the Dropset references and `design/tokens.json`. SwiftUI previews are the design canvas. Sketch comes back for the **redesign** (exploration, before/after for the case study) and for **marketing** (landing page, App Store art built from real app screenshots).

- `design/tokens.json` is the only source of truth. Sketch's Color Variables and Text Styles may drift and get re-synced when the redesign starts.
- Reference screenshots for the screen being built go in `design/reference/` (git-ignored), and Ayman supplies them per task.
- Sketch components that already exist (Set Row) stay as they are.

## Redesign: what stays

**From Ayman, 2026-12-27.** The strong points of the reference app are good ideas for a gym app, so Superset keeps them. Every new design has to pass these:

1. **Big targets.** Checkboxes, buttons and rows are easy to hit with a tired or sweaty hand. The 44pt minimum is the floor, not the goal, for anything used during a set.
2. **Fast and smooth.** An action counts at once. Animation never makes you wait, and can be interrupted.
3. **Never in the way.** As few questions, confirmations and steps as possible while working out.
4. **Readable from a distance.** With the phone on the floor, or while jumping, you can still read what matters now.
5. **Swipes to get around.** Moving between pages and exercises works without aiming at a button. A visible button does the same.

**The design system stays too (Ayman, 2026-12-27).** A first try with a giant current set and colored blocks was rejected: too far from what he likes. So no new look, but the same system made better: details, motion, and things the reference doesn't do. The reference's name, icon, drawings and texts still have to be replaced before shipping, and no screen should be a one-to-one copy.

**What could get better, one change at a time:**

- **The home screen**, with a fresh design of our own: folders, grouping workouts and different ways to show them. The idea stays, the reference's look doesn't. A folder is a **pocket with light coming out of it** (`PocketGlow.swift`, picked by Ayman on 2026-12-29 from nine sketches), and opening one zooms into it. It's for grouping, not for an overview, so the light means nothing and there are no towers on it. The one thing it tells is which workouts are inside, by name. The ring on a card is replaced by the **Skyline** (`Skyline.swift`, picked by Ayman on 2026-12-28 over a ruler of days and a chain of weeks): the last five weeks as towers of small squares. A card has three sizes (slim, square, large with 13 weeks). Pull its bottom corner to change it (sideways for the width, up or down for the height), or use its settings; there's no layout page like in the reference.
- A new best you can feel.
- What to beat, next to each set.
- A better ending to a workout.
- The next set during a rest, readable from the floor. **Parked** on the branch `feat/rest-next-set`: it works, but isn't the focus now (Ayman, 2026-12-28).

Our own texts and icons come along with each screen.

