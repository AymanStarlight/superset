# Decision Records

Lightweight ADRs (Architecture Decision Records). Each one is a short file explaining **why** something is the way it is, so future me (or a hiring manager) can follow the reasoning.

**When to write one:** for a choice that would be expensive to reverse, had a real alternative, or that I'd want to explain in an interview. Not for every small thing.

**Statuses:** `Proposed` (open, waiting on me) · `Accepted` · `Superseded by NNNN`

| # | Decision | Discipline | Status |
|---|---|---|---|
| [0001](0001-design-tokens-format.md) | Design tokens: DTCG JSON + semantic-only Sketch variables | 🎨 Design | Accepted |
| [0002](0002-workout-vs-session-model.md) | Separate `Workout` (plan) from `Session` (performance), per-exercise history | 🗄️ Data | Accepted |
| [0003](0003-typeface.md) | Typeface for app and landing page | 🎨 Design | Accepted |
| [0004](0004-supersets-and-drop-sets.md) | Modeling supersets and drop sets | 🗄️ Data | Accepted |
| [0005](0005-folder-structure.md) | Folder structure by feature | 📱 UI | Accepted |
| [0006](0006-weight-units.md) | Store weights in kg, convert for display | 🗄️ Data | Accepted |
| [0007](0007-active-session-presentation.md) | The active session is shown full-screen from the app root | 📱 UI | Superseded by 0009 |
| [0008](0008-icons.md) | Icons: SF Symbols, plus a few signature icons of our own | 🎨 Design | Accepted |
| [0009](0009-one-sheet-for-plan-and-session.md) | One sheet for the plan and the workout in progress | 📱 UI | Accepted |
| [0010](0010-live-activity-in-a-widget-extension.md) | The Live Activity gets copies, not the database | 📱 UI | Accepted |
| [0011](0011-health-workout-keeps-the-app-awake.md) | A Health workout keeps Superset awake | 📱 UI | Accepted |
| [0012](0012-schedule-streak-and-cooldown.md) | Schedule, streak and cooldown | 📱 UI | Accepted |
| [0013](0013-settings-and-rest-length.md) | App settings, and whose rest length counts | 🗄️ Data | Accepted |
| [0014](0014-rest-sound.md) | The sound at the end of a rest | 🎨 Design | Accepted |
| [0015](0015-panel-that-folds-into-a-bar.md) | Our own panel for the workout, which folds into a bar | 🎨 Design · 📱 UI | Accepted |
| [0016](0016-exercise-library.md) | Exercise texts and pictures stay in the app, not in the database | 🗄️ Data · 🎨 Design | Accepted |
| [0017](0017-workout-folders.md) | Folders on the home screen | 🗄️ Data · 🎨 Design | Accepted |

## Template

```markdown
# NNNN — Title

- **Status:** Proposed | Accepted | Superseded by NNNN
- **Date:** YYYY-MM-DD
- **Discipline:** 🎨 Design · 📱 UI · 🗄️ Data · ⚙️ Infra · 📣 Marketing

## Context
What problem or force makes this decision necessary?

## Options
1. **Option A** — pros / cons
2. **Option B** — pros / cons

## Decision
What we chose, in one or two sentences.

## Consequences
What this makes easier, what it makes harder, and what would make us revisit it.
```
