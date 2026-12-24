# 0007 — The active session is shown full-screen from the app root

- **Status:** Accepted
- **Date:** 2026-12-08
- **Discipline:** 📱 UI · 🗄️ Data

## Context
Starting a plan opens the session flow (session screen → exercise logging → finish). ADR 0005 says a feature never uses another feature's files, so the Workouts feature can't show the Session feature's screens itself. A workout also lasts an hour or more: the app will be backgrounded, killed and relaunched in the middle of one.

## Options
1. **Pushed from plan detail.** Start pushes the session screen onto the plan's navigation stack.
   - ➖ A back swipe can leave the session by accident. An unfinished session has to be found again by hand after a relaunch.
   - ➖ The App layer would have to inject the session screen into the Workouts feature.
2. **Full-screen at the app root.** Start only creates a `Session` in SwiftData (`Session.start`, a model function). The app root queries for an unfinished session (`endedAt == nil`) and presents it with `.fullScreenCover`.
   - ➕ Features stay independent: Workouts writes data, the App layer decides what to show.
   - ➕ Resuming is free: after a relaunch the query finds the unfinished session and shows it again.
   - ➖ Only one active session at a time (which matches real use).

## Decision
**Option 2.** The **database is the source of truth for "is a workout in progress?"**, not navigation state. Finishing sets `endedAt`, and the cover closes because the query no longer matches.

## Consequences
- ➕ No navigation bookkeeping between features, and crash/relaunch recovery needs no extra code.
- ➕ "Start" can never be tapped during a session, because the cover hides every other screen. No "Resume" state is needed.
- ➖ SwiftUI can't present the cover while a sheet is up, so the plan sheet closes first and the session starts in its `onDismiss`.
- Revisit if we ever want to minimise a session into a mini-player (like Music), for example to browse the library mid-workout. That would replace the cover with an overlay, still driven by the same query.
- **2026-12-23:** a session can also start by checking off a set in the plan (after a confirmation). It then opens on that exercise, and so does a relaunch: `Session.lastWorkedOn` finds the set ticked last.
- **Under review (Ayman, 2026-12-23):** starting should keep the workout sheet in place and change its look, instead of covering it. The plan and the session already share one page (`SetsPage`) to prepare for that. Waiting for the reference of the started state.
