# 0008 — Icons

- **Status:** Accepted
- **Date:** 2026-12-22
- **Discipline:** 🎨 Design

## Context
The app needs a consistent icon style, with some character of its own. The landing page will need icons too.

## Options
1. **SF Symbols only.** ➕ Built in, follow text size and weight, animate. ➖ Look like every other iOS app, and aren't licensed for the web.
2. **A free outline set** (Hugeicons, Tabler, Lucide, Phosphor). ➕ Usable on the web too. ➖ Every icon has to be imported and converted, and loses SF Symbols' extras unless it is.
3. **SF Symbols plus a few signature icons of our own.** ➕ Apple's coverage and behaviour, with our own look where it counts. ➖ Ours have to match Apple's line weight.

## Decision
Option 3. Signature icons so far: **check**, **arrow** (close, back, next, open), **sliders** (workout settings), **trash** (remove), **calendar** (schedule; Apple's is too busy at this size), **clock** (rest timer; Apple's shows nine o'clock), **swap arrows** (replace) and the **superset link** (off and on).

- They're drawn by `design/icons/generate.py` as custom symbols in three weights, so they scale and change weight like Apple's.
- The app icon is the superset link too, lying on its side, drawn by `design/icons/app_icon.py` as flat layers (`Superset/AppIcon.icon`). iOS adds the light on the edges and makes the dark, clear and tinted versions.
- Screens use the `Icon` enum (`DesignSystem/Icon.swift`), named by purpose. No symbol names in views.
- One drawing per meaning, everywhere. Every arrow that moves you through the app is ours, whatever its direction. The exceptions are on purpose: `›` and `⌄` (a row or button opens something) and the diagonal arrow (marks a drop set, goes nowhere).

## Consequences
- ➕ Swapping an icon is a one-line change, and our own icons can be reused on the landing page.
- ➖ The landing page can't use Apple's icons, so it needs ours or a free set.
- **Revisit** if more than about ten icons need replacing: at that point a full set is less work.
