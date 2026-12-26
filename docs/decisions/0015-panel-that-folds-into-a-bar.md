# 0015 — Our own panel for the workout, which folds into a bar

- **Status:** Accepted
- **Date:** 2026-12-26
- **Discipline:** 🎨 Design · 📱 UI

## Context
A running workout was in iOS's sheet, and closing it left a separate bar at the bottom. Swiping up on that bar should bring the workout up under your finger. A sheet can't do that: it only opens with an animation of its own, and one that's still closing can't be caught.

## Options
1. **Move iOS's sheet ourselves.** Tried. ➖ Two owners of one view: it flashed and missed quick swipes.
2. **A swipe opens the sheet, like a tap.** Tried. ➖ Reliable, but nothing moves until the sheet starts, which feels like a bug.
3. **A sheet that never closes, with a small detent.** ➖ It would cover the home page all the time, no other sheet could open next to it, and its look between the two sizes isn't ours to shape.
4. **Our own panel that's either the page or the bar.** ➕ Follows the finger, can be caught at any moment, and turns into the bar. ➖ Everything a sheet does for free is ours: pulling versus scrolling, darkening, VoiceOver, the keyboard.

## Decision
**Option 4**, for workouts only (`DockPanel`, `DockPanelMotion`). Settings, new workout and the small questions stay iOS sheets.

One number, the panel's top edge, decides everything: size, corners, what's faded and how far the home page steps back. The finger sets that number, and when you let go a spring takes over at the finger's speed.

## Consequences
- ➕ There's no "opening" or "closing" state to get stuck in, only a number moving somewhere.
- ➕ The page stays alive behind the bar, so you come back to the same exercise and scroll position.
- ➖ iOS improvements to sheets don't reach this panel by themselves. Check it with every new iOS version.
- ➖ The page is in its own SwiftUI world. A new environment value has to be passed on in `passingOn`, or the page sees its default.
- A second panel shows another plan during a workout, over the bar.
- A session is ended, or a workout deleted, only once its panel is out of sight.
