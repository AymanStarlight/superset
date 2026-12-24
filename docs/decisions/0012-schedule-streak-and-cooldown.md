# 0012 — Schedule, streak and cooldown

- **Status:** Accepted
- **Date:** 2026-12-24
- **Discipline:** 📱 UI · 🗄️ Data

## Context
A new workout asks how often you want to do it. Its card shows a streak and a cooldown ring. Both need exact rules, because people feel cheated by a streak that breaks for no clear reason.

## Options for the streak
1. **Strict:** one day late breaks it. ➖ Punishes a rest day the body asked for.
2. **Late is fine, skipping isn't:** it breaks when the *following* turn has come and you still haven't done it. ➕ Forgiving, still means something, and fits in one sentence.
3. **Just count.** ➖ That's not a streak, and gives no reason to come back.

## Decision
**Option 2.** Everything is worked out from finished sessions, never stored.

- **Schedule:** fixed weekdays, or every 1 to 90 days counted from the last time. Optional.
- **Turn:** the first planned day after a workout. Doing it twice in one day counts once. Doing it early counts too.
- **Streak:** turns in a row. Every 3 days, done on Monday: up on Thursday, broken on Sunday.
- **Cooldown ring:** full right after the workout, empty at the start of the day it's up again.
- **Up today:** the line at the bottom of the home screen. A new workout is up on the first day that fits, which can be today.
- **Without a schedule:** the card keeps the number of times done and when that was.

## Consequences
- ➕ Deleting or changing sessions corrects the streak by itself.
- ➖ Changing the schedule later recounts the past with the new rule. Once a schedule can be edited, decide whether the old streak should be kept.
- A workout keeps its muscles (`targets`), not its type: "Push" only suggests a name and which exercises to show first.
