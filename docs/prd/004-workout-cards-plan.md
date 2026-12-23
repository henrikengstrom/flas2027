# Workout cards Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task-by-task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Replace the Zone 2 start screen with a list of workout cards where Zone 2, the five interval workouts and the ramp test are peers.

**Architecture:** SwiftUI only, in the watch app. A new `HomeView` takes `StartView`'s place in `RootView`, with the same closures. Card text comes from existing helpers (`mainSet`, `lastInterval`, `rampResults`). No FlasCore change.

**Tech Stack:** SwiftUI on watchOS 27, XcodeGen.

**Spec:** `docs/prd/004-workout-cards.md`

## Global Constraints

- Theme: `FlasColor`, `FlasFont`, `Label2`, `Number`, `.flasRow()`. Nothing green; End stays red.
- Run `xcodegen generate` after adding files. `FlasWatch.xcodeproj` is gitignored.
- Build: `xcodebuild -project FlasWatch.xcodeproj -scheme FlasWatch -destination 'generic/platform=watchOS Simulator' -derivedDataPath <scratch>/dd-main build CODE_SIGN_IDENTITY=-`
- Terminate the app in the simulator after screenshots or runs.
- Testing: the app target has no unit tests and this change has no logic beyond formatting from tested helpers. Each task is verified by a build, demo-screen screenshots, and the simulator auto-runs (`-FlasAutoStart`, `-FlasAutoWorkout`), which use the engines, not the home screen.

## Review Focus

1. Tapping an interval card before the safety questions have been answered shows the safety sheet and starts only after it.
2. Tapping Sprints with a trainer that can't sprint, or isn't connected, opens the workout page instead of starting.
3. The ⋯ button and the card are separate tap targets: ⋯ never starts a ride.
4. Changing the duration, hold mode or position on the Zone 2 options page shows on the Zone 2 card when you go back.
5. With no profile anchor (no ramp test, no FTP), the interval cards still show watts from the estimate, as the workout page does.

---

### Task 1: Home screen with cards

**Files:**
- Create: `FlasWatch/Screens/HomeView.swift`
- Modify: `FlasWatch/App/RootView.swift` (the `StartView(...)` call and the `start` demo case)
- Modify: `FlasWatch/Screens/StartView.swift`: keep `OptionRow`, `TrainerLine` and the other shared views. Remove `StartView` itself once `HomeView` replaces it.

**Interfaces:**
- Produces: `HomeView(profiles: ProfileStore, trainer: any TrainerLink, startZone2: (SessionPlan) -> Void, startRamp: () -> Void, startWorkout: (IntervalWorkout, Int, Bool) -> Void)`. Same closures as `StartView`.
- Produces: `WorkoutCard(title:, main:, detail:, accessibility:, action:, options:)`, a card `Button` with an optional ⋯ `NavigationLink` overlaid at its top-right corner.
- Produces: `Zone2OptionsView(profiles:)`: duration (`NumberEditor`, 30…180, step 5), HOLD and ZONE 2 option rows, moved from `StartView`.
- Consumes: `WorkoutDetailView`, `RampIntroView`, `SafetyFlow`, `SafetyGate`, `IntervalWorkout.mainSet/shortName/name`, `ProfileStore.progress(for:)`, `intervalAnchor`, `lastInterval(_:)`, `rampResults`, `HistoryView`, `SettingsView`.

- [ ] **Step 1:** Write `HomeView`: a `ScrollView` holding `TrainerLine` and then the cards in spec order. Put a `TEST` `Label2` before the ramp card. Toolbar: `topBarLeading` History (`clock.arrow.circlepath`), `topBarTrailing` Settings (gear, as today). Call `.onAppear { trainer.start() }`.
- [ ] **Step 2:** Interval card tap:
  - REHIT when `!trainer.sprintSupport.canSprint`: push `WorkoutDetailView`, using `@State var pushed: IntervalWorkout?` and `.navigationDestination(item:)`.
  - Otherwise, when `SafetyGate(profiles.settings.safety) == .go`: `startWorkout(w, level, false)`.
  - Otherwise: present the `SafetyFlow` sheet, which starts the workout when done, as `WorkoutDetailView` does.
- [ ] **Step 3:** Write `Zone2OptionsView`, and wire the Zone 2 card's ⋯ to it. The card's tap calls `startZone2(profiles.plan)`.
- [ ] **Step 4:** Switch `RootView` to `HomeView` and remove `StartView`. Add the `zone2options` demo, and point the `start` demo at `HomeView`.
- [ ] **Step 5:** Verify. Run `xcodegen generate` and build: BUILD SUCCEEDED. Screenshot the demos `start` (top, and scrolled with `pushed-`), `zone2options`, and `pushed-workout`; check the card text and the ⋯ placement. Run `-FlasAutoStart 30 -FlasSpeed 30` and `-FlasAutoWorkout rehit -FlasSpeed 60`: both still run and save. Terminate the app.
- [ ] **Step 6: Commit** `feat(watch): workout cards on the home screen`

### Task 2: Docs

**Files:**
- Modify: `README.md`: demo names (`zone2options`), and a sentence in "Zone 2 rides" saying the home screen lists every workout.
- Modify: `docs/images/start.png`: retake from the `start` demo, with rounded corners as the others.

- [ ] **Step 1:** Retake `start.png` (16% corner radius, as the others) and update the README.
- [ ] **Step 2: Commit** `docs: README for workout cards`
