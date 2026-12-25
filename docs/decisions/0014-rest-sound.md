# 0014 — The sound at the end of a rest

- **Status:** Accepted
- **Date:** 2026-12-25
- **Discipline:** 🎨 Design · 📱 UI

## Context
Between sets the phone lies on a bench or sits in a pocket. The end of a rest should be heard coming: a tick at 3, 2 and 1 seconds, then a different sound at 0. Its volume is a setting from 0 (off) to 10, with an entry of its own because later timers will use it too.

## Options
1. **A notification sound.** ➕ Always plays, even with the app asleep. ➖ No volume of its own, silent when the ring switch is, and the alert would have to show 3 seconds early.
2. **Playing it ourselves.** ➕ Own volume, exact timing, can turn music down. ➖ The app has to be awake, and needs iOS's permission to play in the background.

## Decision
**Option 2.** The app is awake anyway during a workout (ADR 0011). The notification stays the safety net, with only the last sound.

- The countdown is **one sound file**, started so that its last note lands on the end of the rest. The seconds between the ticks can't drift.
- **The audio opens when the rest begins** and loops silence until the countdown. A locked iPhone refuses to start audio (`cannotStartPlaying`), but lets what already plays go on. The simulator doesn't enforce this; the first version was silent on a real locked phone.
- It plays **with the ring switch on silent**, because that's how phones are in a gym, and the app has its own off switch. Other music gets quieter meanwhile and comes back after.
- The Live Activity's own alert only buzzes, so there are never two sounds.
- **Haptics follow the sound,** also with the volume at 0. In front: a tap with every beep and a rumble at the end (Core Haptics). iOS refuses Core Haptics in the background, so there the phone's plain vibration takes over (`kSystemSoundID_Vibrate`): one buzz with every beep, two at the end. Its strength and length are fixed. For a phone in a pocket this is the part that matters most.
- 0 silences all of it, but you still feel it.
- **Short, pure beeps** (0.11 s, one tone, no fade), and the last one an octave higher. Two earlier versions failed on Ayman's ears: a marimba was too gentle, and a long, layered note was harsh. A recording of a sound he liked showed why: it had no overtones at all.
- The sounds are ours, made by `design/sounds/generate.py`: no licence needed.

## Consequences
- ➕ Another sound is another recipe in one script.
- ➖ If iOS put the app to sleep, or without the Health permission, a locked phone only plays the last sound, at the phone's own volume.
- ➖ Audio stays open during a rest, which costs a little battery. A phone call in the middle closes it; then the alert's own sound stands in.
- ➖ Apple doesn't document that vibration in the background works; it did on an iPhone 15 with iOS 27. Check it again with every new iOS. If it stops, the Live Activity's own buzz is left.
- ➖ Shipping: the app now declares background audio. App Review wants to hear it, so mention it in the review notes.
