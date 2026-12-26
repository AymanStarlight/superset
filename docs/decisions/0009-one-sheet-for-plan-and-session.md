# 0009 — One sheet for the plan and the workout in progress

- **Status:** Accepted
- **Date:** 2026-12-24
- **Discipline:** 📱 UI · 🗄️ Data

## Context
[ADR 0007](0007-active-session-presentation.md) showed a running workout full-screen from the app root. Starting meant the plan's sheet slid down and another screen covered it, although both show the same exercises. Ayman's call: starting should happen *in* the sheet. Nothing leaves; the UI changes.

## Options
1. **Keep the cover and hide the switch** with a matched animation. ➖ Two screens to keep identical, and SwiftUI can't present the cover while a sheet is up.
2. **One sheet that shows either a plan or a session.** ➕ Nothing is dismissed, and position and scroll survive. ➖ The Workouts and Session features have to become one.

## Decision
**Option 2.** `WorkoutDetailView` shows the plan until it has a session. `Features/Session` moved into `Features/Workouts`, because features may not import each other (ADR 0005) and these are now one screen.

Checking off a set in the plan also starts the workout, without asking: the tap already says what you're doing.

What stays from 0007: **the database is the source of truth.** On launch, an unfinished session opens its sheet, on the exercise you were doing.

## Consequences
- ➕ Adding, replacing, removing and reordering exercises work during a workout. Plans and sessions share the rules through `ExerciseContainer`. Changes during a session don't touch the plan (ADR 0002).
- ➕ Pulling the sheet down no longer means leaving the workout: it keeps running, its card says "In progress" and tapping it goes back. A bar at the bottom of the home screen brings the sheet back on the page where it was closed.
- ➖ Another plan can now be opened during a workout, so its Start button is disabled until the running one is finished.
- ➖ Finishing and discarding wait until the sheet has closed. Otherwise it would flash back to the plan, or show a deleted session, on its way down.
- The rest timer is stored on the session as two dates (start, pause), so it survives closing the sheet or the app. How long is in [ADR 0013](0013-settings-and-rest-length.md). It comes after every set or once per round in a superset. At the end the Live Activity says so, unless Superset is on screen (ADR 0011); permission is asked at the first rest, when the reason is clear.
- Replacing an exercise mid-workout unticks its sets: they were done with the other exercise.
- *Added 2026-12-25.* Workout settings are a sheet of their own, also on top of this one. The sheet underneath loses its handle and becomes a card, like the home page does. (For a day they were a page in this sheet, because of a gray strip above the new one. That was iOS's own sheet background, which we already knew how to clear.)
- *Added 2026-12-26.* It's no longer iOS's sheet but our own panel, which folds into the bar ([ADR 0015](0015-panel-that-folds-into-a-bar.md)). Still one screen for the plan and the session.
