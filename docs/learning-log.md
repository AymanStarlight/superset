# Learning Log

Short notes on what each session taught me. These are raw material for blog posts, case studies and interview stories.

**How to use it:** Claude drafts the facts (what we did, which concepts came up). **I write the "In my own words" line**, because if I can't explain it there, I haven't learned it yet.

Disciplines: 🎨 Design · 📱 UI/Frontend · 🗄️ Data/Backend · ⚙️ Infra/Shipping · 📣 Marketing

---

## 2026-11-26 — Extracting a design system from screenshots

**Disciplines:** 🎨 Design · 🗄️ Data (modeling)

**What we did**
- Connected Claude to Sketch through the Sketch MCP server and audited about 43 reference screenshots.
- Measured colors from raw pixels and estimated type sizes from the screenshot scale (562 px ÷ 402 pt ≈ 1.4).
- Wrote `design/tokens.json`, `docs/design-system.md` and `docs/feature-inventory.md`.
- Built Color Variables, Text Styles and a Foundations page in Sketch.

**Concepts**
- **Semantic vs. palette tokens.** `Background/Surface` describes a *role*; `gray-850` describes a *value*. Components should only use roles, so the theme can change without touching them.
- **The W3C design tokens format (DTCG).** A standard JSON shape (`$value`, `$type`, `{alias}` references) that tools like Style Dictionary can turn into Swift and CSS.
- **Color-space gotcha.** Converting pixels to sRGB made the grays about 15 points too light. Read raw values when the file is already sRGB.
- **Template vs. instance in data modeling.** A `Workout` is the plan; a `Session` is one time you actually did it. Progress charts are queries over the logged sets.
- **Derive, don't duplicate.** The plan stores structure only; weights and reps live only in history. The "previous" column is a query, not stored data, so there are never two copies to keep in sync.
- **Delete rules are product decisions.** Deleting a session cascades to its sets, but deleting a plan *nullifies* the link, so history survives.
- **Snapshot vs. reference.** A session copies the plan's name when it starts (snapshot) but points to `Exercise` (reference), because exercise history should follow the exercise.

**Decisions made:** [ADR 0002](decisions/0002-workout-vs-session-model.md) accepted, designed from my own use case: per-exercise history, and "update plan or keep it" when a session ends.

**Portfolio angle:** "Reverse-engineering a design system from screenshots" works as a case study on its own: method, measurements, then the redesign.

**In my own words:**
> _(Ayman writes this)_
