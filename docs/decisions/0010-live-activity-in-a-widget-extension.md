# 0010 — The Live Activity gets copies, not the database

- **Status:** Accepted
- **Date:** 2026-12-24
- **Discipline:** 📱 UI · 🚀 Shipping

## Context
A running workout should show on the Lock Screen and in the Dynamic Island. iOS draws those from a widget extension: a second program inside the app, with its own target, bundle id and signing. It can't open the app's database, and the app is usually asleep while the phone is locked.

## Options
1. **Share the database** through an App Group.
   - ➕ The extension could show anything, and Home Screen widgets will need this one day.
   - ➖ The database has to move, two programs use it at once, and the Live Activity gets its data handed over anyway.
2. **Hand over a small copy** (`WorkoutActivity`): title, start, exercises done, the open exercise's sets, and the rest.
   - ➕ Nothing moves. The same copy also feeds the bar on the home screen, so the two can't disagree.
   - ➖ Every new thing it shows has to be added to the copy.

## Decision
**Option 2.** `Theme.swift` and `WorkoutActivity.swift` belong to both targets; everything else in `SupersetWidgets/` is only for the extension. The copy holds dates, not running counts, so iOS can move the timers while the app sleeps.

## Consequences
- ➕ The database stays the only truth: `LiveWorkout` is derived from the session, and the activity follows it (`liveActivity(for:)`).
- When a rest ends, the app has to be awake to say so on time (ADR 0011). If it's asleep, the content goes stale at that moment and the Lock Screen follows up to a minute late.
- ➖ On the dimmed always-on screen the rest's progress moves once a second instead of gliding. iOS doesn't draw more often there.
- ➖ iOS ends a Live Activity after 8 hours.
- If the user swipes it away, it stays away until the app is started again.
- Revisit with Home Screen widgets: those need the database, so option 1.
