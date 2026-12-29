# Superset — Feature Inventory (clone phase)

Taken from the ~43 reference screens in `Superset.sketch` → **Dropset**.
Priorities: **P0** = needed to log a workout end-to-end · **P1** = makes it a real app · **P2** = polish / later.

## 1. Workout logging — P0 (the core loop)

| Screen | Notes |
|---|---|
| Workout detail | Ordered exercise list. Each exercise shows a completion check, "sets × reps", and a "more" menu. Ends with "Add exercises". |
| Active session | Session clock (32:08), current exercise highlighted, "Next" button. |
| Exercise logging | Set Rows (checkbox · weight chip · reps chip · more), "Add set", free-text notes. |
| Number keypad | Custom keypad over a wheel for entering weight or reps. **Built** (`NumberPicker`). |
| Rest timer bar | Bottom bar that fills as time passes, with Pause and Stop. |
| Interval timer | Inverted (white) screen: phase ("Work"), exercise, huge countdown, "Round 2 of 4". |

## 2. Exercise library — P0

| Screen | Notes |
|---|---|
| Library | A–Z list with index scrubber, muscle-group filter chip ("Active filter: Chest"). |
| Exercise detail | Illustration, description, "How to perform" numbered steps, Notes, Variations, Tags, Trends. **Built** (`ExerciseInfoPage`), from the chooser and from an exercise in a workout ([ADR 0016](decisions/0016-exercise-library.md)). Its Progress page charts the best set of every day (`ExerciseProgressPage`): heaviest weight or 1 rep max, or most reps for an exercise logged without weight, over 1 month, 3 months, 1 year or all time, both remembered. **Not yet:** pictures for 17 of the 251 exercises. |
| Notes | Per-exercise notes, shown while logging. **Built** (`NotesField`), for workouts too. |

## 3. Workouts & dashboard — P1

| Screen | Notes |
|---|---|
| Dashboard ("Workouts") | Grid of widgets: workout (ring + times done + schedule), body weight, calendar heatmap, volume lifted (7 days), add placeholder. |
| Widget layout picker | Carousel: Slim / Square / Large layout, "Add to Workouts". |
| Create workout | Name step, then type picker (Custom · Push · Pull · Full body · Upper · Legs · Glutes…). |
| Folders | Group widgets/workouts ("Routine · 3 items"). |
| Add sheet | Create workout · Tailored routine · Body metrics · Folder. |

## 4. Progress — P1

| Screen | Notes |
|---|---|
| Progress (empty) | "Nothing to show yet", "Preview demo data". |
| Exercise chart | Metric dropdown (1 Rep Max…) × range dropdown (1 month…), line chart. **Built** inside an exercise (see §2). **Not yet:** the separate page with all charts. |

## 5. Body metrics — P1

Weight, body-fat tiles; history over time. → Optional **HealthKit** read/write.

## 6. Onboarding + tailored routine — P2

Welcome / paywall → routine offer → goal → motivation → fitness level → age → weight → height → training location → extra focus → training days → generated routine (per-day exercise list).
This is a rules engine that generates a routine. It's interesting but not needed for the core loop, so it comes last.

## 7. Settings — P1/P2

Preferred unit (kg/lbs), rest timer default, sound volume, reminders, Apple Health, AirPods controls, notes, export/import, guide, subscription.

**Built:** unit, rest timer (length, count down or up, on or off) and sound volume ([ADR 0014](decisions/0014-rest-sound.md)), from the gear on the home screen. A workout can have its own rest length, and an exercise too ([ADR 0013](decisions/0013-settings-and-rest-length.md)). **Not yet:** choosing the unit from the phone's region on a first launch, and everything else in the list.

---

## Draft data model (SwiftData)

```
Exercise          name, muscleGroups[], equipment, instructions[], isCustom, isArchived, notes
Workout           name, notes, targets (muscles), schedule (weekdays | everyNDays), order      ← structure only, no weights/reps
  └ WorkoutExercise   order, exercise → Exercise, supersetGroup?, plannedSets [kind]
Session           title (snapshot), startedAt, endedAt, workout → Workout? (nullify)
  └ SessionExercise   order, exercise → Exercise, supersetGroup?        (cascade)
       └ SetEntry       order, weightKg, reps, isCompleted, completedAt, kind (normal/warmup/drop)   (cascade)
BodyMetric        kind (weight/bodyFat/…), value, unit, date
Folder            name, items (workouts / widgets)
```

**Screens built:** Workouts grid (the last five weeks as towers, with what to beat this week (`WeeklyEffort`), and what's up today; slim, square and large cards, by pulling a card's bottom corner or from its settings; only the large one shows the streak; folders ([ADR 0017](decisions/0017-workout-folders.md)): drop a workout onto another one to make one, tap to zoom in, swipe right to leave, drop on the arrow to take a workout out; no widgets yet), new workout (type, muscles for a custom one, name, schedule; **not yet:** choosing the layout), hold a workout to move it or drop it on the trash, workout settings (name, schedule, targets, rest length, delete; from the card or from inside the workout; card size; **not yet:** sharing, calendar pattern), plan detail with Start and "Add exercises" (hold a row to reorder; A–Z chooser where a tick adds at once, without a Done button; muscle filter; search by pulling the list down or from the top bar, with the last four searches; **not yet:** equipment filter, creating an exercise), workout in progress in the same sheet (clock, progress rings, superset links that take turns set by set, Up next bar with a rest timer (pause, stop, alert in the Live Activity at the end), editing the exercises, Finish sheet with log or discard, which asks to update the plan when the workout differed from it; a bar on the home screen that the workout folds into, and a Live Activity while it runs, both switching to the rest between sets, and the Live Activity to the open exercise's sets; the first rest of an exercise asks whether it wants its own length; an own length can be changed on the page about the exercise; **not yet:** giving one to an exercise that said no, or taking it away), notes per workout and per exercise that are there again next time, exercise logging (pull past the end or the top of an exercise to go to the next or previous one; the name moves into the top bar once half of the big title has scrolled away).

**Implemented** (`Superset/Models/`): `Exercise`, `Workout`, `WorkoutFolder`, `WorkoutExercise`, `Session`, `SessionExercise`, `SetEntry`, with tests in `SupersetTests/WorkoutSessionTests.swift`. A workout has `targets` (muscles), the types they came from (`targetKinds`) and a `schedule` ([ADR 0012](decisions/0012-schedule-streak-and-cooldown.md)). **Not yet:** `BodyMetric`. It gets added with the screen that needs it.

**Before shipping:** write our own copy. While cloning, texts follow the reference screenshots word for word: the workout types (`WorkoutKind.summary`), all settings pages (`Features/Settings/`, `WorkoutSettings/`) and the hint on the exercise page (`SetsPage`).

Key distinction: **Workout = plan (structure)** and **Session = one performance (numbers)**. "Previous" values, progress charts and PRs are all queries over `SetEntry` per `Exercise`. See [ADR 0002](decisions/0002-workout-vs-session-model.md) (accepted) and [ADR 0004](decisions/0004-supersets-and-drop-sets.md) (accepted).

## Where Superset can diverge (ideas for your own take)

- True **supersets / drop sets** as first-class grouping (ironic gap given both names).
- PR detection + celebration moment (the one place a signature accent color appears).
- Plate calculator on the weight keypad.
- Pause and Stop buttons in the Live Activity, and a Watch companion app.
