# 0004 — Modeling supersets and drop sets

- **Status:** Proposed — needs Ayman's decision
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
_(Pending — Ayman)_
