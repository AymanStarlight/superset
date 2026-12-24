# 0011 — A Health workout keeps Superset awake

- **Status:** Accepted
- **Date:** 2026-12-24
- **Discipline:** 📱 UI · 🚀 Shipping

## Context
The end of a rest should show in the Live Activity, not as a separate notification. Only a running app can make its Live Activity alert, and iOS puts an app to sleep seconds after the phone is locked.

## Options
1. **Keep the notification.** ➕ Always on time, no work. ➖ A second thing on the Lock Screen next to the Live Activity.
2. **No alert.** ➖ You have to watch the clock, which is what the timer is for.
3. **A Health workout** (`HKWorkoutSession`, on iPhone since iOS 26), like Apple's Fitness app. ➕ Made for this: iOS keeps the app running. ➖ A Health permission, some battery, and stricter App Store rules for health data.

## Decision
**Option 3**, with option 1 as a safety net: a notification waits 2 seconds after the rest's end, and is taken back once the Live Activity or the app has said it.

## Consequences
- ➕ On time, with sound, and the Lock Screen no longer lags behind.
- Without the Health permission, or with Live Activities off, you get the notification.
- Nothing is saved in Health yet. Doing so is a small step now, but a product decision.
- After a restart we end the old Health workout and start a new one. Continuing it is what Apple suggests, but on iOS 27.2 the app then isn't kept awake.
- ➖ Shipping: the App Store wants a privacy policy for apps that use HealthKit.
- Tested in the simulator. Still to check on a real phone: a whole session, and the battery.
