# 0005 — Folder structure by feature

- **Status:** Accepted
- **Date:** 2026-11-26
- **Discipline:** 📱 UI/Frontend

## Context
The app will have about 40 screens across 7 feature areas (see `feature-inventory.md`). The folder structure decides how easy it is to find, change or remove a feature.

## Options
1. **By type.** `Models/`, `Views/`, `ViewModels/`, `Components/`.
   - ➕ Familiar from tutorials.
   - ➖ One feature is spread over 3–4 folders, and `Views/` grows to 40+ files.
2. **By feature**, with shared layers at the top level.
   - ➕ Everything for a screen sits together and maps one-to-one onto the feature inventory. Same idea as Angular feature folders.
   - ➖ You have to decide where shared code goes.

## Decision
Option 2:

```
Superset/
  App/            entry point, root/tab navigation
  DesignSystem/   Theme (tokens → SwiftUI), reusable components
  Models/         SwiftData models — shared by every feature (ADR 0002)
  Features/
    Workouts/  Session/  Library/  Progress/  BodyMetrics/  Onboarding/  Settings/
```

Added 2026-12-24: `SupersetWidgets/`, next to `Superset/`, holds the widget extension (ADR 0010).

Rules:
- A feature may use `DesignSystem/` and `Models/`, but **never another feature's files**. If two features need the same thing, move it to a shared folder.
- Folders are created when their first file arrives. No empty placeholder folders.
- The Xcode project uses synchronized folders, so new files and folders on disk appear in Xcode automatically.

## Consequences
- ➕ Deleting or reworking a feature is local to one folder.
- ➖ "Is this shared?" judgment calls. The rule: only move something to a shared folder once a second feature actually needs it.
