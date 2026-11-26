# 0001 — Design tokens: DTCG JSON + semantic-only Sketch variables

- **Status:** Accepted
- **Date:** 2026-11-26
- **Discipline:** 🎨 Design

## Context
The same design language has to drive three places: Sketch, the SwiftUI app and the landing page (CSS). If each keeps its own copy of the values, they will drift apart.

## Options
1. **Hand-copy values into each place.** Fastest to start, but they drift with no single source of truth.
2. **Sketch as the source, exported with a plugin.** This ties the pipeline to one tool and its plugin ecosystem.
3. **A JSON file in the repo as the source, in the W3C DTCG format.** The format is tool-neutral and versioned in git, and Style Dictionary can generate Swift and CSS from it later.

## Decision
Option 3. `design/tokens.json` is the source of truth. It has two layers: a **palette** (raw grays) and **semantic** tokens (roles that refer to the palette).
In Sketch, only the **semantic** tokens become Color Variables, because a Sketch Color Variable can't refer to another variable. Mirroring both layers would mean keeping every hex value in sync twice.

## Consequences
- ➕ Components only ever reference roles, so a re-theme (such as light mode or a brand accent) only changes the token file.
- ➕ It's easy to explain in a case study, and it's an industry-standard format.
- ➖ For now, changes are synced into Sketch and Swift by hand. **Revisit** once the token set settles: add a Style Dictionary build step.
