# 0004 — Modeling supersets and drop sets

- **Status:** Accepted
- **Date:** 2026-11-26
- **Discipline:** 🗄️ Data

## Context
- A **drop set** is one working set followed immediately by one or more lighter sets with no rest (60 kg × 8 → 45 kg × 6 → 30 kg × 6).
- A **superset** is two or more exercises done alternately (bench set 1 → row set 1 → bench set 2 …).

Both are structural, so they belong in the plan as well as in history (ADR 0002). The app is called Superset, so these need to be first-class features, not workarounds.

## Options — drop sets
1. **Flat rows with a kind.** Each drop is its own `SetEntry` with `kind = .drop`, and belongs to the nearest working set before it.
   - ➕ Every row is a simple "weight × reps", so volume, PRs and "previous" are uniform queries. Easy to show as indented rows.
   - ➖ Ordering matters: dragging a set must carry its drops with it.
2. **Nested.** A `SetEntry` owns a list of drops.
   - ➕ The parent/child relationship is explicit.
   - ➖ Two shapes of "set" means every query and chart has to handle both.

## Options — supersets
1. **Group number on the exercise row.** `supersetGroup: Int?` on `WorkoutExercise` and `SessionExercise`. Rows that share a number are alternated.
   - ➕ Tiny change; ungrouping means setting the number to `nil`.
   - ➖ The number isn't an "object" you can name or give its own rest time.
2. **A `SupersetGroup` model** that owns its exercises.
   - ➕ Can have its own rest timer, name, and round count.
   - ➖ One more model, and a nested level between session and exercise.

## Recommendation
**Drop sets: Option 1 (flat rows).** **Supersets: Option 1 (group number) for v1.** Move to a `SupersetGroup` model only if per-superset settings (such as their own rest time) become a real feature. That would be an easy migration, because the group number already identifies the members.

`SetEntry.kind` becomes `normal | warmup | drop`. Warm-up sets are excluded from PRs and volume by default.

## Decision
Accepted as recommended:
- **Drop sets** are flat `SetEntry` rows with `kind = .drop`, belonging to the nearest working set before them.
- **Supersets** use `supersetGroup: Int?` on `WorkoutExercise` and `SessionExercise`.
- `SetEntry.kind` = `normal | warmup | drop`. Warm-ups are excluded from PRs and volume by default.

**Clarified 2026-12-22 (Ayman):** any two neighbouring exercises can become a superset. The chain between them is always shown as a button: gray and open when off, white and joined when on. Each link switches independently, so linking next to a superset extends it and unlinking splits it. Group numbers are recalculated on every change (`Models/SupersetLinking.swift`). Changing a link during a session changes the session only, not the plan.

**Reordering, 2026-12-23 (Ayman):** a moved exercise stays in its superset if it lands next to one of its members, joins another superset when dropped between two of its members, and is otherwise on its own (`Workout.move`).

**Order of sets, 2026-12-24 (Ayman):** only the first set can be a warm-up, and after it any set with nothing but warm-ups above it. The first set can't be a drop set. Where a type isn't possible its button is disabled, and a set can't be dragged to a place that would break these rules. If a change breaks them anyway (switching off the first of two warm-ups), the sets that no longer fit become working sets and keep their numbers. (`Models/SetOrder.swift`)

**Checking off, 2026-12-24 (Ayman):** checking off a set also checks off its drop sets, because they're done without a break. Unchecking it unchecks them too. A drop set on its own can still be checked or unchecked by itself. (`SessionExercise.setCompleted`)

**Taking turns, 2026-12-24 (Ayman):** checking off a set in a superset goes to the next linked exercise by itself, and after the last one back to the first. The rest comes once per round, on the way back. Warm-ups don't take turns: they stay on the exercise and rest as usual. Exercises with no sets left are skipped, so the longer one finishes on its own. The pages slide in list order: down to the next exercise, up when going back. (`Models/SupersetTurns.swift`)

**Skipped warm-ups, 2026-12-24 (Ayman):** once the working sets are done, a warm-up that was skipped doesn't keep an exercise open. "Up next", the rest and the end-of-rest notification all ignore it. (`SessionExercise.isDone`)

## Consequences
- ➕ All history queries ("previous", volume, PRs, charts) work on one uniform row shape.
- ➖ Reordering a working set must move its drop rows with it. That rule lives in one place in the logging logic.
- **Revisit** if supersets need their own settings (rest time, round count). Then promote the group number to a `SupersetGroup` model; the existing numbers map directly onto it.
