# 0006 — Store weights in kilograms, convert for display

- **Status:** Accepted
- **Date:** 2026-11-26
- **Discipline:** 🗄️ Data

## Context
Users log in kg or lb, and some switch units over time. History, "previous" values, PRs and charts all compare weights across sessions.

## Options
1. **Store what the user typed, plus a unit per set.** Every comparison has to convert, and mixed units creep into queries.
2. **Store one canonical unit and convert at the edges.** All stored data is comparable directly.

## Decision
Option 2. `SetEntry.weightKg: Double` is always kilograms. The user's unit preference only affects input and display.

## Consequences
- ➕ Charts, PRs and "previous" compare raw numbers with no conversion logic.
- ➖ Converting round-trips lb → kg → lb can show values like 135.00000001. **Rule:** round on display, to 0.5 lb or 0.25 kg, depending on the plates available. Everything goes through `WeightUnit`; a test saves every half pound from -999 to 999 and reads it back. The number wheel moves in steps of 0.5 kg or 1 lb.
- ➖ Plate math (a future plate calculator) works in the display unit, so it converts once at that edge.
