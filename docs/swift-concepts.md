# Swift & SwiftUI Concepts — field guide

The core concepts used in Superset so far, explained through **our own code** and compared with TypeScript/Angular where that helps. This is a living doc: new concepts get added as they show up.

---

## 1. Value types vs reference types: `struct` vs `class`

The most important idea in Swift, and the biggest difference from TypeScript.

```swift
struct Point { var x: Int }      // value type
final class Box { var x: Int }   // reference type
```

- **`struct`: assigning it makes a copy.** `var b = a; b.x = 5` leaves `a` unchanged. (Like a TS object you always spread: `{...a}`.)
- **`class`: assigning it shares the same object.** `let b = a; b.x = 5` changes `a` too. (Like a normal TS object.)

**Where we use each, and why:**
- **SwiftUI views are structs** (`struct ContentView: View`). A view is a *cheap, throwaway description* of the UI. SwiftUI creates thousands of them and compares them; copying small structs is nearly free.
- **SwiftData models are classes** (`final class Session`). A database record has an **identity**: "this session" must be the same object everywhere, so an edit on one screen shows up on another. That requires a reference type.
- `final` means "can't be subclassed". It makes the intent clear and lets the compiler optimize.

**`===` vs `==`:** `===` asks "are these the *same object*?" (class references only). `==` asks "are these *equal*?" `Exercise.previousEntry(excluding:)` uses `entrySession !== session` to skip *this exact* session.

---

## 2. Optionals: `T?`

Swift has no `null` that can sneak in. If a value may be missing, its type says so: `Date?`, `Workout?`. The compiler won't let you use it until you handle the missing case.

| Swift | TypeScript equivalent |
|---|---|
| `var endedAt: Date?` | `endedAt?: Date` / `Date \| undefined` |
| `session?.startedAt` | `session?.startedAt` (same) |
| `value ?? .distantPast` | `value ?? fallback` (same) |
| `if let x = optional { … }` | `if (x !== undefined) { … }` with narrowing |
| `guard let x = optional else { return }` | early return, after which `x` is non-optional |
| `optional!` (force unwrap) | `x!`: crashes if nil. **Avoid.** |

From `Session.start`:
```swift
guard let exercise = planned.exercise else { continue }
// from here on, `exercise` is a non-optional Exercise
```
`guard` is Swift's "early exit" pattern: deal with the bad case first, so the main logic isn't nested.

**Why are relationships optional?** `WorkoutExercise.exercise` is `Exercise?` because SwiftData sets up relationships *after* creating objects, and a link can be cleared (`.nullify`). Optional is the honest type.

---

## 3. Enums: much more powerful than in TS

```swift
enum SetKind: String, Codable, CaseIterable {
    case normal, warmup, drop
}
```
- `: String` gives each case a **raw value** ("normal"…), which is how it gets saved.
- `Codable` lets it be stored and decoded. `CaseIterable` gives you `SetKind.allCases`.
- `switch` over an enum must be **exhaustive**. Add a case and the compiler points at every switch you forgot to update. (TS only gets this with `never` tricks.)

**Enums can have computed properties.** `Theme.TextStyle` holds all of a style's data in one place:
```swift
var size: CGFloat {
    switch self {
    case .displayXL: 96
    case .title1: 32
    …
    }
}
```
Note the `switch` *returns a value* directly. This is a "switch expression" (Swift 5.9+), with no `return` needed.

**An enum with no cases is a namespace.** `enum Theme { enum Colors { static let surface = … } }` can't be created (there's nothing to create), so it's purely a container for constants. It's the Swift version of a TS `namespace` or a frozen `const Theme = { … } as const`.

**In our code:** `PlanChange` (`Models/PlanChanges.swift`) has cases like `.added("Dips")` and `.setCount(1, of: "Bench press")`. The sheet's step carries them along: `.updatePlan([PlanChange])`. So the update sheet can't be open without its changes, where in TS you'd need a discriminated union to say that. Marking an enum `Hashable` gives you `==` for free, which makes tests short: `#expect(session.planChanges == [.order])`.

---

## 4. Properties: `let`, `var`, `static`, computed

```swift
let a = 1                       // constant (TS: const)
var b = 2                       // variable (TS: let)
static let gridGap: CGFloat = 12  // belongs to the type, not an instance
var hasHistory: Bool { !sessionEntries.isEmpty }   // computed (TS: get hasHistory())
```
- Prefer `let`. The compiler warns when a `var` is never changed.
- **Computed properties** run every time they're read, like TS getters. `orderedSets` sorts on every read, which is fine for a handful of sets.
- **Initialization is enforced.** Every stored property must have a value by the end of `init`, or it won't compile. This is TS `strictPropertyInitialization`, but always on.

---

## 5. Closures and key paths

A closure is an inline function, like a TS arrow function.

```swift
exercises.sorted { $0.order < $1.order }
// TS: exercises.sort((a, b) => a.order - b.order)   (but Swift returns a new array)
```
- **Trailing closure syntax:** when the last argument is a closure, it goes outside the parentheses: `sorted { … }`.
- **`$0`, `$1`** are shorthand names for the arguments. Name them when it helps clarity: `.filter { entry in … }`.

**Key paths** (`\.name`) are typed references to a property. They can stand in for a closure:
```swift
fetch(...).map(\.name)        // TS: .map(x => x.name)
```
They also show up in SwiftData's `inverse: \SetEntry.sessionExercise`, where they tell SwiftData *which property* is the other end of a relationship, with compile-time checking.

---

## 6. Protocols and extensions

A **protocol** is like a TS `interface`: a contract that types conform to. We've used `View`, `App`, `ViewModifier` and `Codable`.

What TS can't do: **extensions add methods to existing types, including protocols.**
```swift
extension View {
    func textStyle(_ style: Theme.TextStyle) -> some View { … }
}
```
Now *every* SwiftUI view has `.textStyle(...)`, as if Apple had shipped it. It's like adding to a prototype in JS, but type-safe and scoped to our module. This is how SwiftUI's own modifiers (`.padding()`, `.font()`) are built.

---

## 7. Access control

| Keyword | Visible to… |
|---|---|
| `private` | the enclosing declaration (and its extensions in the same file) |
| `fileprivate` | the whole file |
| *(none)* `internal` | the whole app module (default) |
| `public` | other modules (for libraries; we don't need it) |

We used it as a **design-system guardrail**: `Theme.Palette` is `fileprivate`, so views *can't* use raw grays. They have to use semantic colors. `@testable import Superset` in the tests gives them access to `internal` code.

---

## 8. Property wrappers: `@Something var x`

A property wrapper adds behavior to storing and reading a property. Angular decorators are a rough analogy.

```swift
@ScaledMetric private var scaledSize: CGFloat
```
`@ScaledMetric` stores a base number and, when read, returns it **scaled for the user's text size**. When the setting changes, the view refreshes.

The underscore in `ThemeTextStyleModifier.init`:
```swift
_scaledSize = ScaledMetric(wrappedValue: style.size, relativeTo: style.relativeTo)
```
`scaledSize` is the *value*; `_scaledSize` is the *wrapper itself*. Because the base size depends on an init parameter, we have to build the wrapper by hand. You'll see this pattern again with `@State`.

**Coming soon:** `@State` (local view state), `@Binding` (a two-way reference to someone else's state), `@Environment` (values passed down the view tree), `@Query` (live SwiftData fetches in a view).

---

## 9. Macros: `@Model`, `#Preview`, `#expect`

Macros **generate code at compile time**.
- `@Model` writes the persistence and change-tracking code for a class. It's why `Session` looks like a plain class but is saved to disk and observable.
- `#Preview { … }` registers a live preview in Xcode's canvas.
- `#expect(a == b)` records a test failure that shows *both values* when it fails.

To see what a macro generates, right-click it in Xcode and choose **Expand Macro**. Try it on `@Model`.

---

## 10. SwiftUI's mental model

1. **A view is a description, not an object on screen.** `body` says "given the current data, the UI looks like this". SwiftUI calls `body` again whenever the data it read changes, and updates only what's different. This is closer to React than to Angular templates.
2. **`some View`** is an *opaque type*: "this returns one specific view type; you don't need to know which". The compiler knows the exact type, which makes diffing fast.
3. **Modifiers wrap views; order matters.**
   ```swift
   Text("Hi").padding().background(.red)   // red includes the padding
   Text("Hi").background(.red).padding()   // red hugs the text, padding outside
   ```
   Each modifier returns a *new* view wrapping the previous one.
4. **`ViewModifier`** packages a group of modifiers so you can reuse them. `ThemeTextStyleModifier` bundles font, tracking and line height into one `.textStyle()`.
5. **Environment flows down.** `.preferredColorScheme(.dark)` and `.modelContainer(...)` on the root apply to everything below it. That's why they live in `SupersetApp`.

---

## 11. SwiftData in one page

- **`@Model` class** = a table. Each instance is a row; stored properties are columns.
- **`ModelContainer`** = the database. **`ModelContext`** = a scratchpad of changes (insert, delete, edit) that gets saved to the database.
- **Relationships** connect models. Declare the `inverse:` on one side and SwiftData keeps both sides in sync.
- **Delete rules:** `.cascade` deletes the children, `.nullify` just clears the link.
- **To-many relationships are unordered**, so we store `order` and sort when reading.
- **In-memory containers** (`isStoredInMemoryOnly: true`) give tests a fresh, throwaway database.

---

## 12. State and data flow: `@State`, `@Binding`, closures

SwiftUI's rule: **every piece of data has exactly one owner.** Everyone else either reads it or gets a *binding* to it.

```swift
// The owner (a screen) holds the truth:
@State private var isOpen = false

// The child (SetRow) gets a two-way connection to it:
SetRow(..., isOpen: $isOpen, ...)

struct SetRow: View {
    @Binding var isOpen: Bool   // not a copy: a reference to the owner's value
    …
    isOpen.toggle()             // changes the owner's @State, so both re-render
}
```
- **`@State`** = "this view owns this value, and changing it re-renders the view". Angular analogy: a component field that triggers change detection.
- **`@Binding`** = "someone else owns this; I can read *and write* it". `$isOpen` (the dollar sign) produces the binding. Angular analogy: two-way `[(ngModel)]`, or an `@Input()` and `@Output()` pair in one.
- **Closures for events.** `onWeightTap: () -> Void` is how a child reports "something happened" without knowing what the parent will do. It's the Angular `@Output() EventEmitter` pattern, but just a function.
- **`.constant(false)`** is a fake binding for previews, when nothing needs to change.
- **`@Previewable @State`** lets a `#Preview` hold real state, so you can tap checkboxes in Xcode's canvas.

**Why SetRow takes plain values and a binding, not a `SetEntry` model:** it keeps the component *presentational*. It doesn't know about SwiftData, so it works in previews, in Sketch-matching galleries and in any future screen. The screen that owns the data does the saving. This is the same split as Angular's "presentational vs container components".

## 13. Layout negotiation: who shrinks?

An `HStack` offers space to its children, and each child decides how much it wants. When there isn't enough space, SwiftUI shrinks the *most flexible* children first and truncates their text.

What the SetRow simulator check caught: "102.5 kg" was truncated, because the chips were flexible while the "previous" label had `.fixedSize()`. The fix:
- **`.fixedSize()`** on the chip text: "never compress me".
- **`.layoutPriority(-1)`** on the previous label: "give up space before my siblings".
- **`.minimumScaleFactor(0.8)`**: shrink the text up to 20% before truncating.

The lesson: **test components with realistic data** (big numbers, long names). Pretty placeholder values hide layout bugs.

## 14. Accessibility modifiers

- **`.accessibilityLabel("Set 2")`** is what VoiceOver says for an element. Every icon-only button needs one.
- **`.accessibilityValue("Completed")`** is the element's current state, read after the label.
- **`.accessibilityHint("Double tap to toggle")`** describes what an action does, when that isn't obvious.
- **`.contentShape(.rect)`** makes the whole frame tappable, not just the drawn pixels. That's how the "•••" icon gets a full 44pt tap target.

## 15. Screens with real data: `@Bindable`, `@Environment`, sheets

From the first version of the logging screen (now `ExercisePage`):

```swift
@Bindable var entry: SessionExercise                 // a SwiftData model passed in
@Environment(\.modelContext) private var context     // the database "scratchpad"
@State private var editing: SetValueEditor.Target?   // which sheet is open (nil = none)
```
- **`@Bindable`** turns an observable model (any `@Model`) into something you can make bindings from: `$exercise.notes` gives the notes field read/write access. Unlike `@State`, the view **doesn't own** the model; it was handed in.
- **`@Environment(\.modelContext)`** reads a value that an ancestor provided. `.modelContainer(...)` on the app root puts the context there. It's dependency injection, like Angular's `inject()`.
- **Sheets driven by optional state.** `.sheet(item: $editing)` shows a sheet whenever `editing` isn't `nil`, and sets it back to `nil` on dismiss. The *data* decides what's on screen; there's no imperative "open/close" call. The item must be `Identifiable`.
- **`.confirmationDialog(..., presenting:)`** works the same way for an action menu.
- **Custom `Binding(get:set:)`.** When a plain binding isn't enough (ticking a set must also record *when*), you write the getter and setter yourself:
  ```swift
  Binding(get: { set.isCompleted }, set: { set.setCompleted($0) })
  ```
- **`@FocusState`** controls which field has the keyboard. Setting `isFocused = true` in `.onAppear` opens the number pad right away.

## 16. Testing lessons from this screen

- **Parameterized tests.** `@Test(arguments: [("62.5", 62.5), ("62,5", 62.5)])` runs the same test once per input: one function, many cases.
- **Locale-dependent output.** `62.5.formatted()` prints "62,5" in French. Code shows the user's format (correct!), but tests must pin a locale (`Locale(identifier: "en_US")`) or they pass on one machine and fail on another.
- **Swift 6 caught a concurrency mistake.** The test struct called main-actor code from a non-isolated context, and the compiler refused to build it. Fix: `@MainActor` on the test struct. In Swift 5 this would have compiled and maybe failed randomly at runtime.
- **The simulator's typing follows the Mac's keyboard layout.** Injected "5" arrived as "(" on an AZERTY layout. If simulated input looks like garbage, suspect the test setup before the app.

## 17. Concurrency (Swift 6)

- **The main actor** is the main thread, where UI work must happen. Our project defaults **everything to `@MainActor`** (`SWIFT_DEFAULT_ACTOR_ISOLATION = MainActor`), so code is single-threaded unless we deliberately opt out. That's the right default for an app like this.
- **Swift 6 mode** checks *at compile time* that no data is shared unsafely between threads. Data races, the worst kind of bug, become compile errors.
- The tests are marked `@MainActor` because our models and `container.mainContext` live on the main actor.
- `async`/`await` work like in TS. We'll use them for HealthKit, networking and other slow work.

## 18. Constrained extensions and double optionals

From `Models/SetMatching.swift`, which pairs today's sets with last time's.

- **Constrained extension.** `extension Array where Element == SetEntry { func matched(to:) }` adds a method only to arrays of `SetEntry`. `[Int]` doesn't get it. TS has no direct equivalent: the closest is a standalone function `matched(sets: SetEntry[], kinds: SetKind[])`. Swift lets it read as `previousSets.matched(to: kinds)`.
- **`Dictionary(grouping:by:)`** is lodash's `groupBy`: `Dictionary(grouping: sets, by: \.kind)` gives `[SetKind: [SetEntry]]`, keeping the original order inside each group.
- **`seen[kind, default: 0]`** reads a dictionary with a fallback, so there's no optional to unwrap. Like `map.get(k) ?? 0` in TS.
- **Double optionals.** `matched(to:)` returns `[SetEntry?]`. Its `.last` is `SetEntry??`: the outer optional says "the array might be empty", the inner one says "this slot had no match". `?? nil` collapses both into a single `SetEntry?`. TS flattens `undefined | undefined` silently; Swift keeps the two meanings apart until you choose to merge them.
- **`nonisolated` on a pure helper.** The project defaults all code to `@MainActor`, but `@Model` classes are *not* main-actor isolated (SwiftData models can be used from background contexts). So `Session.start` couldn't call the new extension until it was marked `nonisolated`. Rule of thumb: a pure function that touches no shared state can be `nonisolated`; Swift 6 told us at compile time instead of letting it slide.

## 19. App structure: live queries, data-driven covers, saving

From the first session flow. The session has since moved into the workout's sheet (ADR 0009, §27); the ideas still hold.

- **`@Query`** is a database query that lives inside a view and re-runs whenever the data changes: `@Query(filter: #Predicate<Session> { $0.endedAt == nil })`. Think of an RxJS observable of a SQL query, already subscribed and bound to the template. `#Predicate` is a macro that turns a Swift closure into a database query, so it's type-checked instead of being a string.
- **Navigation from data, not commands.** `.fullScreenCover(item:)` shows the session whenever the query finds an unfinished one. Nothing calls "open session" or "close session": `Session.start` inserts a row and the cover appears; `finish()` sets `endedAt` and it disappears. Same idea as Angular rendering `@if (activeSession)`, except it survives an app relaunch for free, because the state is in the database.
- **Presentation conflicts.** Only one sheet or cover can be presented from the same place at a time. So the plan sheet closes first and the session starts in `.sheet(onDismiss:)`.
- **Autosave isn't instant.** SwiftData saves on its own schedule and when the app goes to the background. Testing caught a real bug: killing the app right after Start lost the session. Important moments (start, finish) call `try context.save()` explicitly.
- **`#if DEBUG`** removes code from Release builds entirely, like a build-time feature flag. The sample plan can never reach the App Store.
- **`TimelineView(.periodic(from:by:))`** redraws its content on a schedule. The clock shows `now − startedAt`, so no timer state has to be stored or kept running.
- **Generic views with `@ViewBuilder`.** `ListRow<Leading: View, Trailing: View>` takes views as parameters, like Angular content projection (`<ng-content select="[leading]">`). The `where Trailing == EmptyView` extension adds a shorter initializer when there's no trailing view.
- **`ButtonStyle` + `@Environment(\.isEnabled)`.** One style handles pressed and disabled states for every pill button, so `.disabled(true)` restyles it automatically.
- **`NavigationStack(path:)`** makes the navigation stack a plain array you own: `[]` is the list, `[bench]` is bench press's screen. "Next" just assigns `path = [next]`, which swaps screens without stacking them. It's like driving Angular's router from a signal instead of calling `router.navigate`.
- **`.safeAreaInset(edge: .bottom)`** pins a bar to the bottom and pushes scrollable content up so nothing hides behind it. Put on the *outside* of the `NavigationStack`, it stays visible on every screen pushed inside.
- **Text interpolation of `Text`.** `Text("\(Text(title).fontWeight(.semibold)) · In progress")` mixes styles in one line, and VoiceOver reads it as one sentence.

## 20. Dropping down to UIKit (`SheetChrome.swift`)

- **`UIViewRepresentable`** wraps a UIKit view so SwiftUI can use it. SwiftUI only knows where a sheet ends up; an invisible UIKit view inside it can read where it is mid-animation.
- **Presentation layer.** `layer` holds an animation's end value; `layer.presentation()` holds what's on screen right now. Similar to `getBoundingClientRect()` during a CSS transition.
- **`CADisplayLink`** calls a method on every screen refresh, like `requestAnimationFrame`. It keeps its target alive, so it must be invalidated when the view goes away.
- **`@Observable`** makes a class SwiftUI can watch property by property. Only the view that reads `openness.value` redraws each frame, not the whole Workouts screen. Close to an Angular signal.
- **Order matters around `offset` and `scaleEffect`.** A moved view no longer touches the safe area, so `ignoresSafeArea` stops extending it. Measure outside those modifiers.
- **`layer.speed`** is the clock of a layer and everything in it, like `playbackRate` on a web animation. Rebase `beginTime` and `timeOffset` when changing it, or a running animation jumps.

## 21. Icons and shared behaviour

- **Custom symbols** are SVGs in Apple's template, drawn thin, regular and heavy. iOS blends between them, so our icons follow `.font(.title3.weight(.semibold))` like text. Like a variable font for icons.
- **Generated asset names.** Adding `icon.close` to the asset catalog gives us `Image(.iconClose)`. A typo is a compile error, not a missing image.
- **Protocol + constrained extension.** `SupersetMember` says "has a `supersetGroup`"; the extension on `Array where Element: SupersetMember` gives plans and sessions the same linking logic. Like a TypeScript generic `function toggleLink<T extends SupersetMember>(items: T[])`.
- **Parameterized tests.** `@Test(arguments:)` runs one test per row of a table, like `it.each`.

## 22. Pushing pages, and a redraw loop worth remembering

- **`NavigationStack` + `navigationDestination(isPresented:)`**: a boolean decides whether a page is pushed, like a router outlet driven by state. Ours sits inside the sheet, so pages slide in under the same grabber.
- **SwiftUI compares views by their values.** `ExerciseChooser(alreadyAdded: array, onDone: { … })` built directly in a destination gets a new array and closure on every update, so it always looks changed. The page and its navigation kept updating each other and the app froze. The fix is a small view holding only the `workout`. Same trap as passing `[]` or `() => {}` inline to a `React.memo` component.
- **`Self._printChanges()`** at the top of `body` prints what caused each redraw. `@self changed` means the parent passed in something new. Debugging only.
- **Hiding the navigation bar also turns off swiping back.** `SwipeBack.swift` turns it on again.
- **`ScrollViewReader`** gives you `scrollTo(id)`, like `element.scrollIntoView()`. The letter strip uses it.

## 23. Removing things, and custom transitions

- **A `Transition`** describes how a view looks before it arrives, in place (`phase.isIdentity`), and after it leaves. SwiftUI keeps the removed view on screen until it's done. Like Angular's `:enter` / `:leave`, but written as a view (`SlideUpTransition.swift`).
- **`withAnimation { workout.remove(row) }`** animates the *data change*. The row leaving, the rest moving up and the count updating all follow from it, in sync.
- **Identity matters:** rows are matched by `id`. With the index as the id, the *last* row would animate out, whichever one you removed (`trackBy` in Angular).
- **SwiftData:** `context.delete(row)` alone can leave the row in `workout.exercises` until the next save, so take it out of the array too.
- **`.accessibilityHidden(false)` isn't neutral:** it un-hides things inside that were hidden on purpose. For a menu, mark the panel `.isModal` instead.
- **Try the system version first.** Since iOS 27, `.swipeActionsContainer()` allows `.swipeActions` in any scroll view. It took five minutes to try and showed exactly what we couldn't change: the buttons always grow in. That's a good reason to write your own; "I didn't know it existed" isn't.
- **`UIGestureRecognizerRepresentable`** brings a UIKit gesture into SwiftUI. We need it because a UIKit gesture can refuse to start (`gestureRecognizerShouldBegin`): only sideways drags count, so scrolling and pulling the sheet down keep working (`SwipeOpen.swift`).
- **Hand the finger's speed to the spring** (`initialVelocity`), or the row visibly changes pace when you let go.
- **`.geometryGroup()`** makes a view move as one piece. Normally each child animates its own position, so a child with animations turned off jumps to the end while the rest slides.

## 24. Writing your own layout, and sheets on sheets

- **The `Layout` protocol** is how you build something like `flex-wrap`, which SwiftUI doesn't have. It asks two questions: how big are you in this much space (`sizeThatFits`), and where does each child go (`placeSubviews`). Used by `FlowLayout.swift` for the muscle chips.
- **Layouts can run off the main thread**, so they can't read main-actor values like `Theme` as defaults. Pass the numbers in; Swift 6 refuses to compile it otherwise.
- **iOS floats its own short sheets** with gaps around them, and there's no setting to turn that off. `BottomSheet.swift` is ours: a see-through `fullScreenCover` with a scrim and a panel we slide with `offset`.
- **Keep the safe area out of anything that moves.** A panel that reads the safe area itself gets a new layout while it slides off screen (ours jumped 34pt). Measure it once in a `GeometryReader` outside and pass the number in.
- **`.geometryGroup()`** makes a view move as one piece. Normally each child animates to its final place on its own, so a child with animations off (our instant chips) jumps there while its parent is still sliding.
- **Matching a system animation:** print the running `CASpringAnimation` from the view's layer instead of guessing. iOS sheets use mass 3, stiffness 1000, and no bounce, which is `Spring(duration: 0.344, bounce: 0)` in SwiftUI. Our bottom sheet uses 0.2: it travels a third of the way, so the same time looked slow. `interpolatingSpring(_:initialVelocity:)` continues at the finger's speed after a flick.
- **A view only updates for state its `body` reads.** State read only inside a sheet's closure doesn't count: our number editor opened empty until `body` read the value and passed it in.
- **The keyboard is part of the bottom safe area,** so a sheet that pads by it rises with the keyboard. `.ignoresSafeArea(.keyboard)` keeps a bar behind it from riding along.
- **`highPriorityGesture`** lets a drag that starts on a button win over the button, so dragging the sheet never presses a chip.
- **Corners at the screen's edge:** a panel that touches the edges keeps square bottom corners, and the screen's own rounding cuts them, so it fits every iPhone. Only something floating near a corner has to follow the phone's radius (`ConcentricRectangle` does that).
- **`safeAreaInset(edge: .bottom)`** adds a bar the list scrolls behind and still leaves room for. Its background runs on under the home indicator while its buttons stay above it, like `padding-bottom: env(safe-area-inset-bottom)`.

## 25. Dragging to reorder

- **Don't reorder the data while the finger is down.** Rows keep their real order and only get an `offset`; `ReorderDrag.swift` works out who moves where. On drop, the real order replaces the offsets in one update with animations off, so nothing visibly changes. It's plain math in a struct, so it's tested without any UI.
- **`Transaction`** carries "how to animate" along with a state change. `disablesAnimations = true` also silences `.animation(_:value:)` further down, which `withAnimation(nil)` doesn't.
- **When a UIKit long press succeeds, it blocks the other gestures** (scrolling, pulling the sheet down). When a gesture should only watch, its delegate allows it to run alongside the rest (`PressAndLift.swift`).
- **Measure a drag inside the scrolled page,** not on the screen. Then scrolling at the edge counts as movement and the row stays under the finger.
- **"Unable to type-check this expression in reasonable time"** means Swift is trying too many combinations. Ours was `new == nil ? nil : .impact(…)` inside a long chain of modifiers. Move pieces into functions with a written return type.
- **iOS 27 has `reorderable()`** for this. We didn't use it, because it goes through the system's drag and drop, and we wanted our own card and slot.
- **Haptics come in two levels.** `sensoryFeedback` plays iOS's standard ones, and a heavy impact is the strongest. For anything else, Core Haptics lets you build your own from taps and rumbles, each with an intensity and a sharpness (`TapHaptic.swift`). Its engine needs a moment to start, so we wake it when the press begins.

## 26. One page for two data sources, and a custom number picker
- **Sharing a screen without sharing its data (`SetsPage.swift`).** The plan stores `PlannedSet` structs, a session stores `SetEntry` models. The page knows neither: it takes plain `SetItem` values in and sends one `SetAction` out (`.setWeight(id, 60)`). That's a presentational component plus a discriminated union, like `{ type: 'setWeight', id, value }` in a reducer. `switch` won't compile until every case is handled.
- **Generics.** `SetsPage<ID, Footer>` works with any kind of id: `UUID` for the plan, SwiftData's id for a session. Same idea as `SetsPage<ID>` in TypeScript.
- **`Codable` structs inside a model.** `PlannedSet` is saved inside its `WorkoutExercise`, not as its own model. Good for small values nothing else points to.
- **`Animatable` (`NumberWheel`).** Normally SwiftUI runs `body` once and animates between the two results, so numbers in between would be skipped. An `Animatable` view gets its `body` run for every frame with the in-between `position`, so they scroll by.
- **Rules without UI.** `NumberInput` decides what each key does and where the wheel stops. It has no SwiftUI in it, so tests can type "1.2.5" and check the result.
- **Who gets the touch?** A button inside a row beats a gesture on the row. UIKit's delegate can reverse that: `shouldBeRequiredToFailBy` makes buttons wait until a hold is ruled out. Buttons also catch touches just outside their edges, so a small target next to one needs its own gesture.

## 27. One view for two models: associated types and changing a page in place

From `Models/ExerciseContainer.swift` and `Features/Workouts/WorkoutDetailView.swift`.

- **A protocol with an associated type.** `ExerciseContainer` says "I hold rows", and each conformer names its own: `Workout.Row` is `WorkoutExercise`, `Session.Row` is `SessionExercise`. In TS that's `interface ExerciseContainer<Row extends ExerciseRow>`, except the conforming type picks `Row`, not the caller.
- **Protocol extensions carry the behaviour.** `move`, `remove` and `setExercises` are written once in `extension ExerciseContainer`, and both models get them. TS interfaces can't hold code; you'd use a mixin or free functions.
- **Generic views.** `WorkoutExerciseList<Container: ExerciseContainer>` works with either, fully typed.
- **Identity decides what animates.** SwiftUI keeps a view's state while its identity stays the same. `ExercisePage` keeps its scroll position when a workout starts because it's still the same page; "Next" changes `.id(open.step)`, so SwiftUI treats it as a new page and slides it in. Like `track` in Angular's `@for`, or `key` in React.
- **State a sheet reads belongs in its item.** A flag in a separate `@State`, set together with `.sheet(item:)`, was still the old value when the sheet was built. Putting both in one `OpenWorkout` value fixed it.

## 28. A timer that isn't running, and a bar in two colors
Used by the rest timer (`RestTimer.swift`, `SessionBar.swift`).

- **Store when it started, not how long it's been.** `restElapsed(at:)` is just "now minus start". Nothing counts in the background, so closing the app can't break it. A pause stores a second date; continuing moves the start forward by the length of the pause. In TS you'd do the same with `Date.now() - startedAt` instead of adding 1 in a `setInterval`.
- **`TimelineView` asks for the time; you draw it.** The fill uses `.animation` (up to 30 times a second), the clock `.periodic` (once a second). Only the views inside it redraw, not the whole bar.
- **`.mask`** shows a view only where another one is drawn, like CSS `clip-path`. The bar is drawn twice, light on dark and dark on light, and the second is masked by the fill. That's why a letter can be half and half. The copy ignores taps (`allowsHitTesting(false)`) and is hidden from VoiceOver.
- **`.task(id:)`** starts async work with a view, and cancels and restarts it when the id changes. Here it sleeps until the rest is over. Pausing changes the id, so the old wait is cancelled for you, like RxJS `switchMap`.
- **A local notification is a request you hand to iOS**, with a time on it (`RestAlert.swift`). iOS delivers it, so the app may be closed. There's no "update": you remove the old request by its id and add a new one.
- **Derive it, don't remember to call it.** One `RestAlert?` value describes the alert the session needs now, and `.task(id: alert)` reschedules when that changes. Pause, Stop, Finish and Discard don't know notifications exist. Same idea as an Angular `effect()` on a `computed()`.

## 29. Whose turn is it? Derive it, and safe areas inside a navigation stack
Used by supersets (`SupersetTurns.swift`) and the workout bar (`SessionBar.swift`).

- **Nothing stores whose turn it is.** `supersetTurn` is worked out from the set that was checked last. So unchecking, relaunching and the notification text are right without extra code: there's no second copy that could disagree.
- **`+` on two slices rotates a list.** `members[(i + 1)...] + members[..<i]` is everyone after me, then everyone before me. `first(where:)` then finds the next one with sets left. In TS: `[...m.slice(i + 1), ...m.slice(0, i)].find(…)`.
- **Safe areas stop at a `NavigationStack`.** A bar added around it isn't known to the pages inside. The bar's height is measured, passed down as an environment value (like a provider at a parent in Angular's DI), and each page adds the room itself.
- **A transition is frozen when its view was last drawn.** With `.push(from: direction)`, the page that leaves keeps its old direction. A custom `Transition` that reads an object asks for the direction at the moment it moves (`ListOrderSlide`).
- **A spring's `duration` sets its character, not only its length.** Without bounce, top speed comes at about a sixth of it (0.38 s → 0.06 s) and the rest is glide. The further something travels, the longer it needs: 0.25 s suits a button, but a whole page looks thrown (`Theme.Motion.page`).

## 30. Reaching the scroll view underneath SwiftUI
Used by the pull between exercises (`PullToSwitch.swift`).

- **`onScrollGeometryChange` tells you where a scroll view is.** The first closure turns the geometry into one value, the second runs only when that value changes. Like a `scroll` listener with `distinctUntilChanged()`. Use `containerSize` for the visible part: with bars on screen, `bounds` gave us the wrong end of the page.
- **`UIViewRepresentable` puts a UIKit view inside SwiftUI.** Ours draws nothing. It sits behind the content, walks up its `superview`s to the `UIScrollView` and listens to its drag. We need that because SwiftUI says the finger lifted a frame late, when the page is already springing back.
- **Gesture recognizers compete.** `require(toFail:)` makes one wait until another has given up. Our drag at the top goes first; if it doesn't want the touch, the page scrolls as usual.
- **An invisible view can still catch touches.** UIKit also asks the touched view whether a gesture may begin, even one that belongs to a parent. Ours said no to everything but its own, so drags on blank spots did nothing. `isUserInteractionEnabled = false` fixes it, like `pointer-events: none` in CSS.
- **Don't move what measures the finger.** A scroll view measures a drag against itself. While a new page slid up under the finger, that movement cancelled out most of a second swipe. Now the scroll view is in place from the start and only its content slides (`pageSlide`, passed down through the environment).
- **`.geometryGroup()`** lets a parent settle its position before its children animate. Without it, the circle's snap animation also caught its position, and it drifted away from its name.
- **Intensity and sharpness are separate.** Both snaps are at full intensity; 0.7 sharpness clicks, 0.1 thuds. Same strength, but you can tell them apart.
- **Two thresholds instead of one.** Ready at 100 pt, cancelled at 88. With a single number, a finger resting right on it would flicker and buzz. It's called hysteresis, and thermostats do it too.
- **Rubber band.** Past its end a page moves less and less: `(1 - 1 / (finger * 0.55 / height + 1)) * height`. We use the same formula, so our pull feels like iOS's.
- **Small objects for values that change every frame.** The distance lives in an `@Observable` class, so only the views that read it redraw. Like reading a signal in one small component instead of the whole page.
- **Turn scrolling into a yes or no early.** The small title in the top bar only needs to know if the big one is half gone. `onScrollGeometryChange(for: Bool.self)` compares on every frame but only calls back when the answer flips, so nothing redraws in between. Like `computed(() => scrollY() > height() / 2)` in Angular.
- **When a gesture gets ignored, find out who won.** Swiping back only worked when it was perfectly straight. Logging the state of every recognizer under the finger showed the sheet's closing drag had claimed it. The back gesture now decides first, and scrolling and the sheet wait for its answer (`shouldBeRequiredToFailBy` in `SwipeBack.swift`).
- **`viewDidAppear` only runs for a page that's really shown.** A running workout reopens straight on its exercise, so the page below never appeared and never turned swiping back on. Test a screen from every way in, not only from the previous one.
- **A gesture's own numbers can lag.** When iOS asks `gestureRecognizerShouldBegin`, a quick swipe can still report zero speed and its starting position. The `UITouch` has the live position, so `SwipeBack.swift` asks that.

## 31. A second program: the Live Activity (`SupersetWidgets/`)

- **An extension is its own program**, packed inside the app. It shares no memory, no `@State` and no database with it. Think of a web worker: you don't share objects, you send a message that can be turned into JSON. That's why `WorkoutActivity` is `Codable`.
- **Attributes and content state.** What never changes (title, start) goes into `ActivityAttributes`; what does (exercises done, the rest) into its `ContentState`. An update only sends the second.
- **You describe the clock, iOS runs it.** The extension draws once and is then frozen. `Text(timerInterval:)` and `ProgressView(timerInterval:)` get dates and keep moving without any of our code running. The bar glides, except on the dimmed always-on screen: iOS draws that once a second. A `TimelineView` like in the app's own bars wouldn't.
- **`staleDate`** is the one moment you can plan ahead: iOS draws the activity again with `context.isStale` set. We use it for the end of a rest, and it can come up to a minute late.
- **One file, two targets.** A file normally belongs to one target. `Theme.swift` is compiled into both, so the colors can't drift apart.
- **`nonisolated`** on `WorkoutActivity`: our code runs on the main actor by default, but iOS encodes this in the background, so it must not belong to any actor.
- **`Sendable` caught a real problem.** Handing an `Activity` object from the main actor to a background call didn't compile, because two threads could use it at once. `LiveActivity` looks it up on the side where it's used instead of passing it along.
- **Derive an animation from the time.** The ring on the card (`WorkingRing.swift`) stores nothing: the head goes round in the first half of every round, the tail in the second half, both eased. At any moment the drawing is a pure function of the time.
- **Test a timer at the times it will really show.** `Text(date, style: .timer)` crashed the extension once the workout was over an hour old (iOS 27.2), and the activity just disappeared. Setting the start back 65 minutes in the simulator's database found it; `Text(timerInterval:)` doesn't have the problem. An extension that crashes says nothing in the app: look for its crash report.
- **An app in the background is frozen, not running.** Seconds after you leave, iOS stops all its code: a `Task.sleep` simply doesn't wake up. Imagine a browser tab whose timers stop completely. Only a few reasons keep an app going, such as music, navigation and a workout (`HealthWorkout.swift`).
- **Plan for the case where it fails.** The rest's end has a second way out: a notification 2 seconds later that is cancelled when the first way worked. Whatever iOS decides, the user hears something.

## 32. Typing on a page (`NotesField.swift`, `SessionBar.swift`)

- **`TextField(axis: .vertical)` isn't a `<textarea>`.** It grows with its text, but Return means "done" and closes the keyboard. `TextEditor` is the real one. It has no placeholder, so we draw that behind it.
- **`@FocusedValue` sends focus upward.** The notes field publishes its focus (`.focusedValue`), and the page around it reads it to show the button. Environment values only go down. It's nil when nobody is typing, so it doubles as "is the keyboard ours?".
- **The keyboard is a safe area.** iOS adds it at the bottom, like the home indicator, and anything placed with `safeAreaInset` rides on top of it. Our page also left room for the session bar, which the keyboard already covered: a blank band until we subtracted one from the other.
- **Renaming a stored property needs `@Attribute(originalName:)`.** Without it, SwiftData sees one column gone and a new empty one. We use it to read old session notes once and move them to their exercise (`Models/Notes.swift`). A new property needs a default value, for the rows that already exist.
- **Don't animate while the layout is still changing.** Our page scrolled in the same pass in which it made room for the keyboard. That cut the animation short and the page jumped to its end position. Starting it in a `Task` runs it right after, like `requestAnimationFrame` or `afterNextRender` in Angular.

## 33. A flow in steps (`Features/Workouts/NewWorkout/`)

- **The path is state.** `NavigationStack(path:)` shows one page per item in an array. `append` goes forward, `removeLast` goes back, and a swipe back changes the array for you. Like a router whose URL is a plain array, so the progress bar is just `path.count`.
- **A draft outside the database.** All steps edit one `@Observable` `WorkoutDraft`, like a service provided on the parent route. Only the last button makes a `Workout`, so closing halfway leaves nothing to clean up.
- **A default that lets go.** The name is `ownName ?? suggestedName`. As long as you haven't typed, it follows the type; after that it's yours. No "was it edited?" flag to keep in sync.
- **Enums with values, stored as simple columns.** `Schedule` is `.weekdays(Set<Int>)` or `.every(days:)`, a discriminated union in TypeScript. The database keeps two plain fields and a computed property translates, which keeps later migrations easy.
- **Pass in `now` and the calendar.** `Rhythm` never asks what time it is, so a test can say "it's the 13th, in Paris". Counting days with `Calendar` instead of 86,400 seconds also survives the clock changes.
- **Decide where scrolling stops.** `ScrollTargetBehavior` gets the spot where a flick would end and may move it. `SnapWheel` rounds it to a whole row, like CSS `scroll-snap`, and the scrolling itself stays Apple's. For the 90 days it also stretches a fast flick, up to twelve rows, while a slow one still moves a single row. `LazyVStack` builds only the rows on screen, like virtual scrolling in Angular's CDK.
- **`geometryGroup()` makes children travel together.** The tabs' pages slide with one animated offset, but the chips on them switch their own animations off, and could jump ahead to the end position. The group resolves the movement once, for the page as a whole.
- **Centered isn't always centered.** SwiftUI centers a text's line box, and a font leaves more room above its digits than below. Small text hides that, a 90 pt number doesn't. `alignmentGuide` lets a view say where its own middle is, so ours answers "halfway up the digits" (`centersCapitals` in `Theme.swift`). Web browsers now have `text-box-trim` for the same problem.
- **Do heavy work when nothing moves.** Opening the keyboard blocks the main thread for a moment. We wait until the page stands still, so the arrow and progress bar don't hang.

## 34. A grid you can rearrange (`ReorderableGrid.swift`, `GridDrag.swift`)

- **`Layout`** is a protocol for your own containers: say how big you are, then place each child. Ours is about 20 lines. Like CSS grid with equal columns, but you write the placement yourself. `LazyVGrid` was no option: it removes cards that scroll away, and a dragged card's place can do that while your finger still holds it.
- **`nonisolated`** on `GridCells`: SwiftUI may run layouts off the main actor, and our types are on it by default. Plain math has no reason to be tied to it.
- **State belongs to a place, not to your data.** SwiftUI keeps `@State` as long as a view stays in the same spot. Give that spot another workout and the old state is still there. `.id(workout.id)` says "this is a different one": like `track` in Angular's `@for`, or `key` in React.
- **The same place, opened twice.** A sheet reopened while it slides away also keeps its state, so settings came back on the last page. `freshSheet` counts the openings and uses that number as the `.id`: a new number, a fresh start.
- **Copy what you show if it can be deleted.** A card fades out after its workout is gone, and reading a deleted SwiftData object crashes. So the card gets a small struct with the texts and numbers, not the workout.
- **Animate the change, not the action.** `withAnimation { delete }` did nothing: `@Query` reports the change a moment later, outside of it. `.animation(_, value: items.count)` waits for the change itself.

## 35. Settings (`AppSettings.swift`, `Features/Settings/`)

- **`UserDefaults` is iOS's `localStorage`:** simple values by key, there at launch. `AppSettings` wraps it like an Angular service wraps `localStorage`, and saves in `didSet`, which runs after every change to a property.
- **The environment is dependency injection by position.** `RootView` puts the unit in, and any view below reads `@Environment(\.weightUnit)`, like a provider on a parent component. Views that don't read it aren't redrawn when it changes.
- **Pass settings into the model, don't let it look them up.** `setCompleted(…, rest:)` gets the setting as an argument. Otherwise a test would give another result on a phone with other settings.
- **`Int?` as "goes along with the rest".** An own length is a number, no own length is nil, and `a ?? b ?? c` reads as the rule itself: exercise, workout, app. Same as in TypeScript.
- **A measured size in `@State` can loop.** Measure, store, redraw, measure again: normally the second measurement is equal and it stops. If it isn't, the app hangs, like a `ResizeObserver` that changes what it observes. `visualEffect` hands you the size while drawing, with nothing stored, so there's nothing to loop.

## 36. A custom font (`Theme.swift`)

- **Three steps:** put the file in the target, list it under `UIAppFonts` in `Info.plist` (like `@font-face`), and ask for it by its family name: `Font.custom("Outfit", fixedSize:)`. A widget is a separate program and needs all three again. A mistake gives no error, just another font.
- **A variable font** has every weight in one file. `.weight(.semibold)` picks one, as `font-weight` does in CSS.
- **`fixedSize` or `relativeTo`:** a custom font only follows the text size setting if you ask for it. We use `fixedSize`, because `textStyle` already scales the number with `@ScaledMetric`. Using both would scale twice.
- **`kerning` or `tracking`:** both change the space between letters. `tracking` also takes joined letters apart, which left a hairline in the "tt" of "Settings". `kerning` keeps them joined.

## 37. Sound and haptics (`RestSound.swift`, `RestRumble.swift`)

- **`AVAudioSession` says how your sound gets along with the rest of the phone.** `.playback` ignores the ring switch, `.mixWithOthers` lets music play on, `.duckOthers` turns it down meanwhile. It's switched off again afterwards, or the music would stay quiet. The web has nothing like it: a browser tab doesn't get a say.
- **Schedule sound, don't trigger it.** `play(atTime:)` hands the start to the audio hardware's own clock, like `source.start(when)` in the Web Audio API. A `Task.sleep` may wake up late: ours cut off the first tick, until we got everything ready a second early.
- **`tolerance: .zero`** on a sleep asks for the exact moment. By default iOS may wake you a bit later, together with other work, to save power.
- **Volume isn't loudness.** Ears hear in ratios, so a straight line from 0 to 1 does almost nothing at the top. A curve (`level^1.5`) makes the steps feel more even.
- **Cancelling a task is a request.** The code itself has to look (`Task.isCancelled`) or be in a sleep, which throws. Like an `AbortSignal` you have to check.
- **Two kinds of haptics.** `UIImpactFeedbackGenerator` and `.sensoryFeedback` play ready-made taps, right now. Core Haptics plays your own score: hits (`hapticTransient`) and hums (`hapticContinuous`), each with a time, a strength and a sharpness. Sharp feels like a click, dull like a rumble. The web only has `navigator.vibrate`, and Safari on iPhone doesn't support it.
- **`async let` runs two things side by side.** `await` on both afterwards is `Promise.all`. If the surrounding task is cancelled, so are they.
- **What runs may go on, what doesn't may not start.** In the background iOS lets an app continue audio, but not begin it on a locked phone. So we open it while the app is in front and play silence until it's needed.
- **An old C function can do what the new API can't.** `AudioServicesPlaySystemSound` vibrates in the background, Core Haptics doesn't. Its completion handler runs on another thread, so in our MainActor-by-default project the closure is marked `@Sendable`; otherwise Swift assumes the main thread and the app crashes.

## 38. Springs and one number (`DockPanelMotion.swift`, `DockPanel.swift`)

- **A spring isn't a duration.** A curve plays from A to B in a fixed time. A spring only knows where it is, how fast it's going and where it should be. So it can start at the finger's speed, and change its goal halfway without a jump. CSS `transition` is the first kind; Framer Motion's `spring` is the second.
- **`Spring(duration:bounce:)`** says it the way designers do: how quick it feels, and how far it goes past the end. `0` stops exactly, `0.14` is a small settle. More soon looks like a toy.
- **`withAnimation` or your own frames?** Normally `withAnimation`. But then SwiftUI knows the position in between and you don't, so you can't catch it. Here a `CADisplayLink` (`requestAnimationFrame` in the browser) asks `Spring.update` for the next position before every frame.
- **Derive, don't synchronize.** The width, corners, fades and the page behind all follow from one number. Separate animations for each would drift apart as soon as you grab one.
- **Move, don't lay out.** The page keeps its size; it's only shifted, faded and cut by a mask. The same as using `transform` and `opacity` in CSS instead of `top` and `height`.
- **`updateProperties()`** in UIKit reruns when an `@Observable` value it read changes, much like an Angular `effect`.

---

## 39. Pages that open more of themselves (`InfoPages.swift`)

- **`navigationDestination(item:)`** shows a page while a value isn't `nil`, like a modal with `*ngIf="selected"`. iOS sets it back to `nil` after a swipe back, so the state is always true to what's on screen.
- **A page can declare itself as its next page.** Every info page has the same destination, one level deeper. They all read from one array: level 0 shows the first, level 1 the second. In Angular terms it's a recursive component with a shared store.
- **A custom `Binding { … } set: { … }`** turns "the item at level 2" into something SwiftUI can read and clear, without storing it twice. Like a `computed` signal you can also write to.
- **Things outside the page need to know it's still leaving.** When you go back, the page is closed at once in the data but takes a third of a second to slide out. The array keeps that one page, so the button in the top bar can leave together with it.
- **Template images:** a picture without colors of its own, which takes the color of `foregroundStyle`. Like an SVG with `fill="currentColor"`.

---

## 40. Searching (`ExerciseSearch.swift`, `PullToReveal.swift`)

- **A failable initializer:** `SearchQuery("  ")` gives `nil`, so "is there a search?" and "what is it?" are one value. Like a TypeScript factory that returns `Query | null`, but built into `init?`.
- **`folding(options:)`** strips accents and capitals before comparing. In JavaScript that's `normalize("NFD")` plus a regex plus `toLowerCase()`.
- **`@FocusState`** is a two-way signal: set it to `true` and the keyboard comes, and it turns `false` when the keyboard leaves by itself. That's how the field knows to go back up. iOS can restore focus after a page closes without telling it, so clear it before opening one.
- **Move the content, not the scroll view.** A scroll view cuts off what's outside its own box, like `overflow: hidden`. Moving the box hid the search field above it; moving what's inside shows it.
- **Base class or protocol?** The drag at the top is a UIKit class that two gestures subclass. UIKit is built on overriding, so that fits there. In SwiftUI we'd compose modifiers instead.

---

## 41. A chart you can touch (`LineChart.swift`, `TouchSurface.swift`)

- **Swift Charts is declarative.** You list marks (`LineMark`, `PointMark`, `RuleMark`) with data values, and the scales turn them into places on screen. Like Recharts or Vega-Lite, not like drawing with D3.
- **`chartXScale(domain:)`** is what the axis runs from and to. Points outside it are still drawn, so one point from before the start lets the line come in from the side.
- **A generic view with a slot:** `LineChart<Card: View>` doesn't know what's on the card; the page passes it in. Angular's `ng-content`, or a render prop in React. A type nested inside it would belong to one specific `LineChart<…>`, so `ChartPoint` stands on its own.
- **`transaction { $0.animation = nil }`** switches animation off for one part, while everything around it still animates. Like `transition: none` on one child.
- **Who gets the finger?** SwiftUI's drag gesture would fight with scrolling and closing the sheet. A plain UIKit view just reports touches, and is told `touchesCancelled` when a scroll takes over (`pointercancel` in the browser). That alone wasn't enough: a small move up or down lost the finger. A gesture recognizer of our own (`KeepFinger`) now claims it after a short hold or a move sideways, and scrolling waits for that answer. It's `setPointerCapture`, with a decision first.
- **`AnyLayout`** switches between a row and a column without making new views, so nothing loses its state. Like changing `flex-direction`.
- **`@ScaledMetric`** reads the text size of the view it's declared in. A limit set inside `body` comes too late for it, so the limit goes on from outside.

---

## 42. Shaders (`DotGlow.metal`, `DotGlow.swift`)

- **A function per pixel.** The graphics chip runs it for all pixels at once. Nothing says "draw a ring": every pixel works out its distance from the source and asks whether the ring is there now. The same idea as a WebGL fragment shader, written in Metal instead of GLSL.
- **No memory.** It gets its position and the time, and works everything out again for each frame. So "random" has to be a formula that always gives the same answer for the same square, or the picture would be noise.
- **`[[stitchable]]`** lets SwiftUI use the function: `.colorEffect(ShaderLibrary.dotGlow(…))`. The arguments go in by order, not by name, so both files have to change together.
- **`TimelineView(.animation)`** hands it the time, like `requestAnimationFrame`. It's limited to 30 frames a second, and paused while a workout covers it.
- **Reduce Motion** stops the time, so the glow stays but the pulse doesn't.

---

## 43. One number for a whole transition (`FolderZoom.swift`)

- **State as a position, not as a switch.** `openness` runs from 0 (home) to 1 (in the folder). Every size, place and opacity is worked out from it. A tap animates the number, a finger sets it directly, and both can take over from each other halfway. With a boolean `isOpen` you can only play the animation from start to end. Like driving a GSAP timeline with `progress()` instead of `play()`.
- **Two pages, one camera.** The folder's page starts at the size and place of its card, and the home screen grows by the same amount around that same card. Because both use the same math, the card and the page always lie exactly on top of each other.
- **Why not `matchedGeometryEffect`?** It connects two views and animates between them, but a finger can't hold it halfway.
- **`Animatable` on a modifier** gives it every value in between. Without it SwiftUI only knows the opacity at the start and at the end, and "fade between 15% and 60%" would become a plain fade.
- **A view can't animate from a place it never had.** The page was added and animated in the same moment, so it appeared at its full size. Now it's added first, and the animation starts right after. In the browser it's the same trap: add an element and change its class in one go, and the CSS transition doesn't run.
- **An enum with values** (`HomeItem`) puts workouts and folders in one list. It's a discriminated union from TypeScript: `{ kind: "workout", workout } | { kind: "folder", folder }`, and `switch` has to handle every case.

---

## 44. Animating a list of numbers (`Skyline.swift`)

- **A drawing doesn't animate by itself.** `Canvas` is like `<canvas>`: SwiftUI sees one picture and knows nothing about the towers in it. `Animatable` hands the view every value in between, and it draws again for each.
- **`VectorArithmetic`** is what SwiftUI needs to work out those values: how to add, subtract and scale. A `Double` can do that, a `[Double]` can't, so `Heights` wraps one and does it for each number. Like giving GSAP a custom interpolator.
- **Operators are functions.** `static func + (left:right:)` defines what `+` means for a type of your own. TypeScript has nothing like it.
- **`TimelineView`** gives the light that runs up the tower its clock, and stops when no workout is going on.
- **A cache that isn't observed:** adding up the sets is only done again when a session was added. During a drag the cards are redrawn for every frame, so it's `useMemo` with the sessions as its dependency.

---

## 45. Cards that change size (`CornerPull.swift`, `GridDrag.swift`, `WorkoutCard.swift`)

- **`Group` isn't a `<div>`.** It's more like a fragment: a modifier on it goes to each child. With `.background` on a `Group`, every size had a card of its own, and changing size faded one into the other. A `ZStack` is a real container, so there's one card that grows.
- **Telling a layout about its children:** a `LayoutValueKey` attaches a value to a view that only the layout around it reads. Like setting `grid-column: span 2` on an item.
- **Who gets the finger?** `shouldBeRequiredToFailBy` makes scrolling wait until the corner says "not mine", and `shouldReceive` limits a gesture to one part of a view. In the browser that's `touch-action: none` on a drag handle.
- **Hysteresis:** after a step, going back takes a whole step again. With one fixed border between two sizes, a finger resting on it would flicker between them. The thermostat in your home does the same.
- **An optional for old data:** `savedCardSize` is `String?`, and `cardSize` turns `nil` into "square". Workouts from before this have nothing saved, and the database can open without a migration.

---

## 46. Telling a child something without passing it on (`PocketGlow.swift`, `ReorderableGrid.swift`)

- **The environment** carries a value down to every view below, like an Angular service provided on a component, or React context. The grid sets `isDropTarget` on each card. A folder reads it; a workout card doesn't have to know it exists.
- **`@Entry`** makes a new environment value in one line: a name and what it is when nobody sets it.
- **`Animatable`** on a view: SwiftUI calls `body` with every value of `strength` in between. A shader only takes numbers, so without this the light would jump.
- **A transaction** travels with every change and says how to animate it. The grid sends one with `disablesAnimations` when a drag ends, so cards don't jump, and everything that changes with it stands still too. Changing the light in a `Task` puts it in a transaction of its own.
