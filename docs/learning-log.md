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

---

## 2026-11-26 — Project setup and `Theme.swift`

**Disciplines:** ⚙️ Infra · 📱 UI/Frontend

**What we did**
- Project setup: `.gitignore`, Swift 6 language mode, iOS 27.0 minimum, iPhone only, folders by feature (ADR 0005).
- `DesignSystem/Theme.swift` maps `tokens.json` to SwiftUI. `FoundationsPreview.swift` mirrors the Sketch Foundations page.

**Concepts**
- **Swift 6 language mode** turns data-race checks into compile errors: Swift's version of TypeScript `strict`.
- **`enum` as a namespace.** An enum with no cases can't be created, so `Theme.Colors.surface` is purely a named constant.
- **Access control as a design rule.** The raw `Palette` is `fileprivate`, so the compiler makes sure views only use role-based colors.
- **`@ScaledMetric`** scales a number with the user's Dynamic Type setting. Wrapped in a `ViewModifier`, it gives custom sizes the same accessibility behavior as Apple's built-in text styles.
- **`ViewModifier` + `View` extension** is how SwiftUI makes reusable styling read like a native API: `.textStyle(.title1)`.
- **Springs over durations.** `.snappy` and `.smooth` are spring animations tuned by duration, which feel more native than ease curves.
- **Check the SDK, not memory.** The `.lineHeight(.multiple(factor:))` API was confirmed by searching the iOS 27.2 SDK's `.swiftinterface` file.

## 2026-11-26 — SwiftData models and tests

**Disciplines:** 🗄️ Data

**What we did:** implemented ADR 0002 and 0004 as SwiftData models (`Superset/Models/`), with 9 Swift Testing tests covering every rule in those ADRs.

**Concepts**
- **`@Model`** turns a plain Swift class into a persisted, observable database entity. The SwiftUI view updates when its properties change.
- **Relationships and `inverse:`.** You declare a relationship on one side only, with its inverse; SwiftData keeps both sides in sync.
- **To-many relationships are unordered.** Order is stored explicitly (`order: Int`) and sorted when read (`orderedSets`).
- **Delete rules live in code.** `.cascade` (session → sets) and `.nullify` (plan → sessions) mirror the product rules. "Archive, don't delete" is app logic (`Exercise.remove(from:)`), because it depends on whether history exists.
- **Store a canonical unit.** `weightKg` is always in kilograms; the kg/lb setting only affects display. This avoids mixed-unit history.
- **Testing with an in-memory store.** Each test builds a fresh `ModelContainer(isStoredInMemoryOnly: true)`, so tests are fast and independent.
- **`===` vs `==`.** `===` asks "is this the same object?", which is how a session excludes itself from "previous".

**In my own words:**
> _(Ayman writes this)_

## 2026-11-26 — Set Row: from Sketch to SwiftUI

**Disciplines:** 🎨 Design · 📱 UI/Frontend

**What we did**
- In Sketch: rebuilt `Set Row` on the Color Variables and Text Styles, added a "previous" value, and turned it into a component with variants (State: Default/Completed × Kind: Normal/Warmup/Drop).
- In SwiftUI: `DesignSystem/Components/SetRow.swift`, matched against Sketch on the simulator.

**Concepts** (details in `docs/swift-concepts.md` §12–14)
- `@State` owns data; `@Binding` gives a child two-way access; closures report events.
- Presentational components take plain values, not database models.
- Layout negotiation: `.fixedSize()` and `.layoutPriority()` decide who shrinks.
- Accessibility: label, value and hint, and `.contentShape` for full-size tap targets.

**Design-to-code loop caught a real bug:** realistic values ("102.5 kg") truncated in the chips. The fix (padding 20 → 16, plus the shrink rules above) went into **both** Sketch and code, so they stay in sync. Good case-study material.

**In my own words:**
> _(Ayman writes this)_

## 2026-11-26 — Exercise logging screen

**Disciplines:** 📱 UI/Frontend · 🗄️ Data

**What we did:** `Features/Session/ExerciseLogView.swift`, the first real screen, on live SwiftData. You can tick sets, edit weight and reps, add sets (pre-filled), change a set's kind or delete it, and write notes. Plus `PreviewData` (realistic sample database) and formatting/parsing with tests (14 tests total).

**Concepts** (`docs/swift-concepts.md` §15–16): `@Bindable`, `@Environment`, sheets driven by optional state, custom `Binding`, `@FocusState`, parameterized tests, locale-safe tests.

**Bugs found by testing on the simulator**
- Invalid input silently erased a value. Fixed: unreadable input keeps the old value.
- Matching "previous" by position breaks once sets are added or deleted: a drop set showed the old working set's numbers. Fixed in the next entry.

**In my own words:**
> _(Ayman writes this)_

## 2026-12-07 — Matching "previous" by kind

**Disciplines:** 🗄️ Data · 📱 UI/Frontend

**What we did:** amended ADR 0002 rule 2. Today's sets now pair with last time's by **kind, then occurrence** (1st drop ↔ 1st drop) instead of by position. One helper, `Models/SetMatching.swift`, feeds the session prefill, the "previous" column and the "Add set" template, with a test that reproduces the simulator bug.

**Concepts** (`docs/swift-concepts.md` §18): constrained extensions, `Dictionary(grouping:by:)`, dictionary defaults, double optionals.

**Lesson:** an accepted decision can still be wrong. Amending the ADR with *why* it changed (and what caught it) is worth more than quietly editing the code.

**In my own words:**
> _(Ayman writes this)_

## 2026-12-08 — Session flow: Workouts → plan → session → finish

**Disciplines:** 📱 UI/Frontend · 🗄️ Data · 🎨 Design (process)

**What we did**
- Switched to **code-first** for the clone phase: screens go straight to SwiftUI from reference screenshots. Sketch returns for the redesign and marketing (`docs/design-system.md` → Workflow).
- [ADR 0007](decisions/0007-active-session-presentation.md): the active session is shown full-screen from the app root, driven by a database query.
- Built the Workouts grid, the plan detail sheet with Start, a stand-in session screen (clock, exercises, Finish), and shared `ListRow`, `RowBadge`, pill and icon buttons. Debug builds seed a sample plan.

**Concepts** (`docs/swift-concepts.md` §19): `@Query`, navigation driven by data, presentation conflicts, autosave vs explicit save, `#if DEBUG`, `TimelineView`, generic views with `@ViewBuilder`, `ButtonStyle`.

**Bug found on the simulator:** killing the app right after Start lost the session, because SwiftData hadn't autosaved yet. Fixed with explicit saves at start and finish.

**Session screen from references:** the big clock, ✓ badges, superset links, an "Up next" bar with Next (`NavigationStack(path:)` + `.safeAreaInset`), and a **Finish session** sheet. Finishing with nothing ticked suggests *Discard* (my call), so empty sessions don't pollute history.

**Process lesson:** designing every clone screen in Sketch first meant designing everything twice. Designing in Sketch pays off where exploration happens (the redesign), not while copying.

**In my own words:**
> _(Ayman writes this)_

## 2026-12-22 — The sheet and the page behind it

**Disciplines:** 📱 UI/Frontend · 🎨 Design (motion)

**What we did:** gave the workout sheet a white grabber, and made the Workouts page shrink into a card behind it that follows the sheet's real position, including under the finger. Corners, margins and color are matched to the reference by measurement, and closing runs at 70% of the system speed (Ayman's call).

**Concepts** (`docs/swift-concepts.md` §20): `UIViewRepresentable`, presentation layers, `CADisplayLink`, `@Observable`, `layer.speed`.

**Icons and supersets:** chose SF Symbols plus our own signature icons ([ADR 0008](decisions/0008-icons.md)) and drew the first ones as custom symbols. The superset link is now a button between every pair of exercises (ADR 0004, clarified).

**Lessons**
- iOS 27 only shrinks the page behind when a sheet opens over another *sheet*. A throwaway app settled that in a minute, after two wrong guesses.
- Measure a reference at the size of the device it came from (iPhone 11 Pro, 375 pt), not the simulator that happens to be open.

**In my own words:**
> _(Ayman writes this)_

## 2026-12-23 — Adding exercises to a workout

**Built:** the "Add exercises" row, an A–Z chooser with multi-select and a letter strip, and 43 starter exercises added on first launch.

**Lessons**
- A pushed page that gets a fresh array or closure on every update can freeze the app. Found with a sample of the running app, then `_printChanges()` (swift-concepts §22).
- Custom navigation bars cost you iOS behaviour: swiping back had to be turned on again.
- One top bar is shared by both pages and follows the page's live position, so the arrow turns and the buttons swap in step with a push, a pop or a swipe back.
- Release builds still compile every `#Preview`, so sample data can't be Debug-only. Build Release now and then: ours had stopped compiling without anyone noticing.

**Removing one:** a "•••" menu on each row, in our own style, with Remove. The row slides up behind its own top edge while the rest close the gap (swift-concepts §23). Swiping a row left uncovers Replace and Remove. Replace reuses the exercise list with radio buttons and keeps the planned sets (Ayman's call). Apple's new `swipeActionsContainer()` worked at once, but always grows its buttons in, so we built our own.

**Editing the whole list:** "Add exercises" opens with the workout's exercises ticked, and unticking one removes it on Done. The page edits a copy, so going back changes nothing. Kept exercises keep their sets and supersets.

**Opening at a row:** two things stopped Replace from opening at the current exercise. `scrollTo` can't find a row nested in a group a lazy stack hasn't built, and adding the top bar's space resets the scroll position. Logging the scroll geometry showed both; guessing at timing didn't.

**Muscle filter:** a bar under the list and a sheet of muscles. Ticks on hidden exercises stay, and only muscles that have exercises are offered, so there's no empty state (swift-concepts §24).

**Our own bottom sheet:** iOS floats short sheets and dims unevenly over another sheet, so we built one. Matching iOS's spring exactly still felt slow, because this sheet travels a third of the way; 0.2s felt right. Good case-study material: measure first, then tune by feel.

**Reordering:** press a row and its background lights up; hold it and that background becomes a card you can drag, with a slot where it will land. All sizes were measured from the reference (swift-concepts §25).

**The exercise page:** tap an exercise to see its sets. Warm-ups and drop sets, a ••• menu, swiping, reordering (a working set takes its drop sets along) and a custom number picker with a wheel and keypad. The plan and a running workout share the page (swift-concepts §26).

**Decision:** a plan can hold a target for next time (ADR 0002, amended). Found while testing: moving a set changed its reps, because last time's numbers are matched by position. The rule that came out of it: numbers only change when you change them.

**In my own words:** _(Ayman)_

## 2026-12-24 — Starting a workout without leaving the sheet

**Disciplines:** 📱 UI/Frontend · 🗄️ Data

**Built:** Start turns the plan's own sheet into the workout in progress: the title becomes the clock, Start becomes Finish, and a bar with the next exercise slides up. Exercises can be added, replaced, removed and reordered mid-workout. Discarding logged sets asks twice. Checking off a set starts the workout if needed, and a one-minute rest that fills the bar, with a notification at the end when the phone is locked.

**Also:** supersets take turns. Checking off a set slides to the linked exercise, with one rest per round.

**Pull between exercises:** pull past the end or the top of an exercise, the circle snaps to full with a sharp tap, let go to switch. Pulling back snaps it small again with a dull one. SwiftUI reports letting go a frame late, and a sheet follows its page's scrolling at the top, so both needed UIKit (swift-concepts §30).

**Title in the top bar:** the exercise's name appears there once half of the big title has scrolled away. It belongs to the page, not to the bar, so it slides along when you go back and the bar knows nothing about scrolling.

**Update the plan or keep it:** logging a workout that differs from its plan says what changed and offers to save it to the plan. It compares the end result with the plan instead of recording every edit, so undoing a change makes the question go away by itself (ADR 0002, rule 4).

**A workout you can put away:** closing the sheet leaves a bar at the bottom of the home screen, and a Live Activity on the Lock Screen and in the Dynamic Island. Between sets both show the rest. First code outside the app itself: a widget extension is a second program, so it gets a small copy of the workout instead of the database ([ADR 0010](decisions/0010-live-activity-in-a-widget-extension.md), swift-concepts §31).

**The rest's end in the Live Activity:** no separate notification any more. That needs an app that's awake while the phone is locked, so Superset now runs a Health workout ([ADR 0011](decisions/0011-health-workout-keeps-the-app-awake.md)). The first versions looked right and still fell asleep; the system's own log showed that iOS dropped the permission to run after a restart.

**Notes:** one per workout and one per exercise, there again next time (ADR 0002, rule 5). Notes from old sessions move to their exercise at the first launch. Typing several lines showed that Return closed the field instead of starting a new line, and a recording showed the keyboard arriving before the page moved. Neither shows in a screenshot of the finished screen (swift-concepts §32).

**New workout:** a few short steps on one sheet: type, muscles (custom only), name, schedule. The card then shows a streak and a ring that runs out until the next turn ([ADR 0012](decisions/0012-schedule-streak-and-cooldown.md)). Recordings of the slides showed what screenshots hid: the keyboard blocked the arrow's turn, and came in over the buttons on the way back (swift-concepts §33). The first version looked a bit too big everywhere: I had read screenshots from a 375 pt phone as if they were 402 pt wide. Measuring the height of capital letters in both showed the same 7% on every line.

**Editing, moving and deleting workouts:** hold a card to drag it to another place or onto the trash. Settings reuse the pages of the new-workout flow: those take their button from outside, so one page can say "Continue" and "Set muscles". Deleting only takes the plan; the history was designed to survive that from the start (ADR 0002), and now a test proves it.

**Settings, unit and rest length:** the most specific rest wins: exercise, workout, app ([ADR 0013](decisions/0013-settings-and-rest-length.md)). Weights stay in kilograms and are only converted on screen, which was decided before the first screen existed (ADR 0006). Adding pounds touched no saved data at all.

**Measure the reference, don't remember it:** the first settings pages had my texts, another icon and heavier subtitles. Putting both screens next to each other at the same scale showed each difference in one look: subtitles are 12.5 pt light, not 13 regular. SF Pro runs wider than the reference's typeface, so the same size looks bigger.

**The sound of a rest ending:** three ticks and a last note, made by a script and played by the app itself, also with the phone locked ([ADR 0014](decisions/0014-rest-sound.md), swift-concepts §37). The timestamps in a log showed what I couldn't hear: getting the audio ready took half a second, which cut off the first tick. The sound itself took three tries, until Ayman recorded one he liked and I could measure it. "It should feel like this" beats any description.

**The simulator said yes, the phone said no:** the countdown was silent on a locked iPhone, although it had passed on a locked simulator. A test build that wrote every step to a file named the reason in one run: iOS refuses to *start* audio while locked. Background, sound and haptics only count as checked on a real, locked phone. And a measurement can be wrong too: the motion sensor told me nothing vibrated while locked, but Ayman had felt it. The better proof was how long each vibration took to finish.

**The typeface:** Outfit, picked by testing 24 free fonts on our own screens instead of on a font website ([ADR 0003](decisions/0003-typeface.md), swift-concepts §36). My first digit test called every font uneven, all with exactly the same width: it had measured before the fonts were loaded. Results that are too equal deserve a second look.

**Freeze fixed:** changing the text size while a page was open in a workout hung the app. The top bar stored a measured width, redrew because of it, and measured again, forever. Sampling the running app (`sample <pid>`) named the view in seconds. It now reads the size while drawing (swift-concepts §35).

**Bug worth remembering:** tapping a second card while the first sheet was still closing made iOS reuse that sheet, with the first workout's name still in it. Closing it then renamed the wrong workout. An `.id` per workout fixed it (swift-concepts §34). Found by tapping faster than a person normally would.

**A wrong guess, corrected:** drags were sometimes ignored, and I first blamed the page change. It was an invisible view behind the content that refused any drag starting on a blank spot. Comparing where the working and failing drags *started* found it.

**Bug worth remembering:** the end of long pages was hidden under the workout bar. A `safeAreaInset` around a `NavigationStack` doesn't reach the pages inside it. Printing the scroll view's own insets found it in one try, after two guesses about timing had failed.

**Crash fixed:** tapping a workout while its discarded session's sheet was still closing opened a new sheet on a session that was then deleted. Reading a deleted SwiftData object crashes. The card now waits until the session has ended.

**Decision:** one sheet for plan and session ([ADR 0009](decisions/0009-one-sheet-for-plan-and-session.md)), replacing ADR 0007. Good case-study material: why the first design was right for the code but wrong for the person using it.

**Third time right:** the workout now folds into its bar and follows the finger, like the player in Apple Music ([ADR 0015](decisions/0015-panel-that-folds-into-a-bar.md)). Two attempts with iOS's own sheet went in the bin: moving it ourselves flashed, and letting a swipe act as a tap felt late. The first looked fine in slow test drags, so test gestures the way people make them: fast, short, and twice in a row. Good case-study material: the same gesture in three versions.

**The feedback loop lives in the repo:** build, test, preview, record and install are scripts in `scripts/`, and the rules for working here are in `AGENTS.md`. Before, they sat in one AI session and were gone with it. A plain script beats a plugin here: every agent can run a command, and Xcode's 54 tools don't have to be explained to each one.

**Pages about an exercise:** opened from the list or from a workout, and a variation opens another one ([ADR 0016](decisions/0016-exercise-library.md)). The drawings are outlines only, so a script fills in the body: thicken the lines until the gaps close, pour paint in from the corner, and what stays dry is the body. Good case-study material: the same drawing before and after.

**Look at the picture, not at its name:** the drawing called "bench press" shows an incline bench. Checking every file by eye on one overview sheet took a minute.

**From 43 to 251 exercises:** the list, the muscles and the texts now come from one file. Existing installs get only what's new, because every later entry carries the version it arrived in. It's the same idea as a database migration: ask "what has this install already had?", not "what is missing?", or deleted exercises come back.

**A check in the tool beats a careful eye:** a marker for "this is air" that landed on a line by accident emptied a whole body. The script now stops and names the marker.

**No Done button when adding exercises:** Ayman ticked a whole list, went back, and nothing was added. A checkbox that waits for a button far away from it is a promise the screen doesn't keep. A tick now counts at once. Unticking something that was already in the workout is only carried out on leaving, so a slip can be undone without losing its sets. Good case-study material: friction found by using the app, not by looking at it.

**Search that hangs above the list:** pull down to bring it out, with resistance and a click, or tap the magnifier. A gesture alone is easy to miss, so it's the shortcut and the button is the way in. It uses the same drag as the pull between exercises, now shared (`TopPull.swift`). Good case-study material: a hidden gesture with a visible twin.

**An invisible button still catches taps:** a tick right after closing the search did nothing. The History button was fading out on top of that checkbox. Things on their way out should leave quickly.

**Rounding twice is a bug:** 12,450.4 kg was first rounded to a quarter (12,450.5) and then to a whole number: 12,451. A test with an odd number found it; one with a neat number wouldn't have.

**A chart for one exercise:** the best set of every day. Ayman cut the reference app's four metrics down to two: heaviest weight (what I lifted) and 1 rep max (what those reps suggest I could lift once, by the Epley formula). The second shows progress when the reps go up but the weight doesn't. Good case-study material: leaving out what doesn't help, with a reason.

**A finger isn't an animation:** the first version animated the dot from one day to the next. In the recording it floated beside the line and the line flashed. Under a finger, things should just be where they belong; only the card's coming and going is animated.

**Perfect test drags hide problems, again:** sliding over the chart worked in my straight test lines, but Ayman's thumb drifted a little up or down and scrolling took the finger away. The chart now holds on to it once you've clearly started. Test drags should wobble.

**Concepts** (`docs/swift-concepts.md` §27–41): associated types, protocol extensions, view identity, timers stored as dates, masks, local notifications, widget extensions, background time, focused values, navigation paths, scroll snapping, custom layouts, view identity in sheets, preferences, layout loops, pages that open themselves, charts.

**In my own words:** _(Ayman)_

---

## 2026-12-28 — First shader

**Disciplines:** 🎨 Design · 📱 UI

**What we did**
- Wrote down what the redesign has to keep, and that the design system stays (`docs/design-system.md`). Two bold mockups of the set screen came first; Ayman liked neither.
- Studied a pulse of tiny squares in a screen recording of another app: the size of the grid, the speed of the ring and the time between two pulses, all measured from the frames.
- Built our own as a shader, in our colors, behind the top of the homepage. A version with folds like northern lights didn't convince and went out again.

**Concepts:** shaders, time as an input (`docs/swift-concepts.md` §42).

**Portfolio angle:** from "I like that effect" to a list of numbers, to a component that can go anywhere.

**Folders on the home screen** ([ADR 0017](decisions/0017-workout-folders.md))
- Drop a workout onto another one to put them in a folder. The hard part was that dragging already meant reordering. Time decides: resting on a card is "put it in here", passing over it is "make room".
- Opening a folder zooms into its card, and a swipe to the right zooms back out under your finger. One number, from 0 to 1, drives all of it (`docs/swift-concepts.md` §43).

**Portfolio angle:** one gesture with two meanings, and how a ring and a short wait keep them apart.

**The Skyline: a card of our own**
- The reference app shows three months of dots: trained or not. Ours shows how much, in towers made of the same squares as the glow behind the page.
- **Picking what to measure is design too.** Weight times reps is unfair to pull-ups, so a workout with mostly bodyweight sets counts reps. And weeks differ by a few percent, which nobody sees in towers that start at zero, so the scale is stretched. That's fine for a picture without numbers; a chart with an axis shouldn't do it.
- **Concepts:** animating a whole list of numbers at once (`docs/swift-concepts.md` §44).

**Portfolio angle:** three sketches of one card, and why this one won.

**Cards in three sizes**
- Pull a card's corner and it goes where your finger goes: sideways for the width, up or down for the height, with a click at each size. My first version only knew "more" and "less"; Ayman's change made every pull predictable. The reference app has a page with a carousel for this. The same choice is in the card's settings, because a pull is easy to miss.
- **Two fingers' worth of meaning in one spot:** the corner can be tapped, held, pulled and scrolled from. Each needed a rule for who goes first (`docs/swift-concepts.md` §45).
- **Too many clicks meant too many steps:** a long pull down drifts sideways, and the drift added up to steps of its own. Now only the main direction counts, once, until the finger turns back. The rule is a plain struct (`PullSteps`), so tests can pull as messily as a thumb does.
- **Fading two cards isn't the same as one card growing.** Same code, one container different; only the frame-by-frame recording showed it.

**Portfolio angle:** a settings page replaced by a gesture, with a visible twin.

**A folder of our own**
- **Not everything has to inform.** My first sketches showed the towers of every workout on the folder. Ayman's point: a folder is there to group things, so it should be calm and nice to look at. Six quieter pockets followed, and the one with light in it won.
- **One fact, not five.** A count ("3 workouts") helps nobody find anything, so the names of the workouts took its place. The folder says more, with nothing added to it.
- The squares of the pulse and the towers now also come out of the pocket. One small shape used in three places is what makes the app look like itself.
- **The best moment was hidden.** The light gets brighter under a held workout, but the workout covers it. So the slow fade after the drop is the part you see, and a recording showed it was missing at first.
- **Concepts:** the environment, animations that get switched off (`docs/swift-concepts.md` §46).

**Portfolio angle:** nine sketches from "useful" to "beautiful", and why the useful ones lost.

**In my own words:**
> _(Ayman writes this)_
