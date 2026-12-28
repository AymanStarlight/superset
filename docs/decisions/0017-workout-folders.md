# 0017 — Folders on the home screen

- **Status:** Accepted
- **Date:** 2026-12-28
- **Discipline:** 🗄️ Data · 🎨 Design

## Context
With more than a handful of workouts the home screen gets long. People follow a routine: a few workouts that belong together.

## Options
How to store it:
1. **A list of any kind of item, folders inside folders included.** ➕ Ready for widgets. ➖ Every screen has to deal with depth, and nobody has asked for it.
2. **A workout points at one folder, or at none.** ➕ One optional field, so existing data needs no conversion. ➖ No folders in folders.

How to make one:
1. **A button in the + menu.** ➕ Easy to find. ➖ Starts with an empty folder you then have to fill.
2. **Dropping one workout onto another,** like apps on an iPhone. ➕ Everyone knows it. ➖ Dragging already means changing the order.

## Decision
**Option 2** for both. Resting on a card for a moment shows a ring, and letting go then makes a folder. Moving past it, or letting go quickly, only changes the order.

## Consequences
- `order` counts within one place: the home screen, or one folder. On the home screen workouts and folders share the count (`HomeItem`).
- Deleting a folder never deletes a workout. They take its place on the home screen.
- A folder that has become empty stays, so a routine can be rebuilt without naming it again.
- VoiceOver can't drag, so everything is also an action on the card, including "Put in a new folder".
- ➖ Nothing on the screen says that you can make a folder. If people don't find it, add it to the + button.
- Revisit when widgets come to the home screen: `HomeItem` gets another case, and a folder may have to hold them too.
