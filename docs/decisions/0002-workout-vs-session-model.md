# 0002 — Separate `Workout` (template) from `Session` (performance)

- **Status:** Proposed — needs Ayman's decision before the data layer is built
- **Date:** 2026-11-26
- **Discipline:** 🗄️ Data

## Context
Users plan workouts ("Push day: bench, OHP, dips") and then perform them many times, with different weights and reps each time. Progress charts, history and personal records all depend on how these two things relate.

## Options
1. **One model.** A `Workout` holds sets, and each time you perform it you edit those sets in place or copy the whole workout.
   - ➕ Fewer types; simple at first.
   - ➖ History becomes copies of templates. Editing the plan rewrites past history or forks it. Querying "every bench press set I've ever done" means searching through copies.
2. **Template + instance.** `Workout` → `WorkoutExercise` is the plan. `Session` → `SessionExercise` → `SetEntry` is what actually happened, and it points back to the `Workout` it came from.
   - ➕ History can't be changed by editing the plan. Progress is a clean query over `SetEntry`. Ad-hoc sessions (no plan) work naturally.
   - ➖ More types. Starting a session has to copy the planned exercises into it.

## Recommendation
Option 2. This is the same pattern as *class vs. object*, or *recipe vs. meal you cooked*. Almost every serious fitness tracker ends up here, and moving to it later means a painful data migration.

## Decision
_(Pending — Ayman)_

## Consequences
To be written once decided. Draft model: `docs/feature-inventory.md` → "Draft data model".
