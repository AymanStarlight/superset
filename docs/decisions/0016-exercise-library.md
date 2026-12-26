# 0016 — Exercise texts and pictures stay in the app, not in the database

- **Status:** Accepted
- **Date:** 2026-12-26
- **Discipline:** 🗄️ Data · 🎨 Design

## Context
Every exercise gets a page with a description, steps, tags, variations and a picture. The list has to grow from 43 to a few hundred. An exercise is also a row in the user's database, with their notes and history.

## Options
1. **Copy the texts into the database on first launch.** ➖ Correcting a sentence later means changing every user's database.
2. **Keep them in a file in the app (`ExerciseLibrary.json`), found by the exercise's name.** ➕ An update corrects them for everyone. ➖ Our own exercises can't be renamed without a plan for it.

For the pictures:
1. **Our own moving figure, drawn in code.** ➕ Unique. ➖ A pose per exercise; too much work for something people glance at.
2. **Buying a set.** ➕ Complete. ➖ Costs money, and other apps can have the same look.
3. **The line drawings from [Workout Guide](https://github.com/bryllim/workout-guide), with a body we add.** ➕ Hundreds of exercises, and they become ours in style.

## Decision
**Option 2** for the texts and **option 3** for the pictures. `design/exercises/generate.py` puts two poses side by side and works out the body from the lines. A picture is two layers without color, so the theme decides how it looks and something can go behind it later.

The same file is the list of exercises itself: name, muscles and texts in one place. Names and muscles are copied into the database, because workouts and history point at those rows. An entry added later says in which version of the list (`"since": 2`), and an update only adds entries newer than what the install has. So an exercise someone deleted doesn't come back. An update also corrects the muscles of the exercises that are already there.

The original drawings aren't in the repo. The script fetches one fixed version of them when it needs one.

## Consequences
- To add exercises: put them in the file with the next `since` number, run the script for the picture, and look at it.
- ➕ The page works without a text or picture; those parts are left out.
- ➖ The name is the link. Before exercises can be renamed, or translated, they need an ID of their own.
- ➖ A new picture has to be looked at once: air between arms and a bar can count as body (`AIR` in the script), and some drawings don't match their name. The exercises without a picture are the ones where no drawing was close enough. Bench press, Dumbbell bench press and Chest fly use drawings with an incline bench: better than none.
- The texts are written by us. The free databases don't know where theirs come from.
- ➖ The pictures add about 20 MB to the app.
- Check the licence of the drawings before the app goes into the App Store.
