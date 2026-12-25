# 0013 — App settings, and whose rest length counts

- **Status:** Accepted
- **Date:** 2026-12-25
- **Discipline:** 🗄️ Data · 📱 UI

## Context
The app gets its first settings: the weight unit and the rest timer. A rest can be set for the app, for one workout and for one exercise, so there has to be one clear answer to "how long now?".

## Options for storing settings
1. **SwiftData**, as a model with one row. ➕ One place for all data. ➖ Something must guarantee there's exactly one row, and every screen needs the database to know the unit.
2. **UserDefaults**, iOS's own store for preferences. ➕ Made for a handful of simple values, there at launch. ➖ Not part of a later export or sync unless we add it.

## Decision
**Option 2**, behind one object (`AppSettings`). Screens get the values from the environment; the models get them passed in, so tests never depend on what's set on the phone.

**The most specific rest length wins:** exercise, then workout, then app.

- An exercise's length belongs to that exercise *in that workout*. Replacing the exercise forgets it.
- Switching the timer off only switches off the app's default. A length that was set on purpose still counts.
- A length is fixed when the rest starts. Changing a setting doesn't disturb a rest that's running; answering the question does.
- **The question:** the first time an exercise gets a rest, a sheet asks whether it wants its own. Closing it means no. The answer is saved in the plan, so it's asked once. No rest, no question: not halfway a superset round, and not after the last set.
- The timer counts down unless you turn that off. The bar fills either way.

## Consequences
- ➕ `restSeconds(after:setting:)` is the only place that knows the order.
- ➕ Settings are a feature of their own. The app's root opens them, because features don't use each other (ADR 0005).
- ➖ Every exercise in an existing plan is asked about once.
- ➖ Until exercises have a page of their own, an answer can't be changed afterwards.
