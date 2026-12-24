# 0002 — Separate `Workout` (plan) from `Session` (performance), with per-exercise history

- **Status:** Accepted
- **Date:** 2026-11-26
- **Discipline:** 🗄️ Data

## Context
Users plan workouts ("Push day: bench, OHP, dips") and then perform them many times, with different weights and reps each time. Progress charts, history and personal records all depend on how these two things relate.

As a user, what matters most to me is **the history of each exercise**, not of the whole workout. When I start bench press, I want to see the weights, reps and supersets/drop sets I did last time.

## Options
1. **One model.** A `Workout` holds sets, and each time you perform it you edit those sets in place or copy the whole workout.
   - ➖ Editing the plan rewrites or forks history. "Every bench set I've ever done" means searching through copies.
2. **Plan + performance.** `Workout` → `WorkoutExercise` is the plan. `Session` → `SessionExercise` → `SetEntry` is what actually happened. Both point at a shared `Exercise`.
   - ➕ History can't be changed by editing the plan. Per-exercise history is one query. Ad-hoc sessions work naturally.
   - ➖ More types. Starting a session has to copy the plan into it.

## Decision
**Option 2**, with these rules:

1. **The plan stores structure only.** Which exercises, in what order, how many sets of which type, and superset groups. **No weights or reps.** Numbers live only in history, so they're never stored twice and can't drift apart (same principle as ADR 0001).
   - *Amended 2026-12-23 (Ayman).* A planned set may carry a **target** for weight or reps, set on the exercise page before starting. Without one, the plan shows last time's numbers. The next session starts with the target, and logging that session clears it, so a target can't go stale. An exercise that wasn't done keeps its targets; replacing the exercise drops them. Moving, retyping or deleting sets never changes the numbers on screen: any that would change are kept as targets. (`Models/PlannedSet.swift`)
2. **History is per exercise.** "Previous" = the most recent completed `SessionExercise` for that `Exercise`, **from any session or plan**. Strength on bench press doesn't depend on which day it's programmed. Previous sets are matched to today's sets **by kind, then occurrence**: today's 2nd drop set compares with last time's 2nd drop set, wherever each sits in the list. The match also pre-fills today's values.
   - *Amended 2026-12-07.* The first version matched by position. Testing on the simulator showed it breaks as soon as a set is added or deleted: after deleting a working set, the drop set moved up and showed last session's working-set numbers. Matching by kind holds up when sets are added, deleted or reordered (`Models/SetMatching.swift`).
3. **Starting a session copies the plan's structure** into `SessionExercise` and `SetEntry` rows. Improvising during a session never touches the plan.
4. **Finishing a session with structural changes** (exercises or sets added, removed or reordered, supersets changed) asks:
   - **Update plan:** write the session's structure back to the `Workout`.
   - **Keep plan:** leave the structure alone. The new numbers still become "previous" next time, because they're in history.
   - *Defined 2026-12-24.* A change is an exercise added or removed, another order, other supersets, or an exercise with another number or types of sets. Numbers and skipped sets or exercises aren't changes. It compares the end result, so something undone during the workout doesn't count. Updating keeps the plan's own rows, and with them the targets of exercises that were skipped. (`Models/PlanChanges.swift`)
5. **A session keeps the name it had when performed.** `Session.title` is copied from the plan at start, so renaming a plan doesn't rewrite past sessions.
   - *Added 2026-12-24 (Ayman).* **Notes aren't history.** They belong to the `Workout` and to the `Exercise`, so they're there again next time, and an exercise has the same note in every plan. Past sessions don't keep what a note said back then. (`Models/Notes.swift`)
6. **Exercises with history are archived, not deleted.** An `isArchived` flag hides them from the library while past sessions stay intact.

### Delete rules (SwiftData)
| Deleting… | Effect on related data | Rule |
|---|---|---|
| `Session` | its `SessionExercise`s and `SetEntry`s are deleted | `.cascade` |
| `Workout` (plan) | its sessions **survive** and lose their link to the plan | `.nullify` |
| `Exercise` | blocked if it has history; archive instead | app logic |

## Consequences
- ➕ The "previous" column, progress charts and PR detection are all queries over `SetEntry`, so no extra bookkeeping is needed.
- ➕ Deleting or editing plans is always safe for history.
- ➖ The "previous" query runs once per exercise when a session starts. **Watch:** if it gets slow with years of data, cache the latest session per exercise.
- ➖ "Did the structure change?" needs a clear definition: see rule 4.
- Supersets and drop sets: see [ADR 0004](0004-supersets-and-drop-sets.md).
