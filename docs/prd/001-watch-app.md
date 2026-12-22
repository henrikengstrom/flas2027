# PRD 001: Flås watch app

Date: 2026-12-21
Status: draft, awaiting approval

PRDs are numbered in `docs/prd/`. This is the first: the app itself. Later
features get their own PRD (002, 003 …) that builds on this one.

## Intent

Flås is a standalone Apple Watch app for indoor Zone 2 rides on a Wahoo smart
trainer. The rider picks a duration and presses start. From then on the watch
reads heart rate from its own sensor and steers the trainer's ERG target so
heart rate stays in Zone 2, which replaces stepping the target up by hand
through the ride. Calories come from measured power first, with heart rate as
the correction, so the number is credible (about ±7% instead of the 20% or
worse of heart-rate-only models). Nothing else is needed: no phone, no network.

The product analysis, `analysis/index.html`, is the source of truth for the
formulas, zone methods, controller behaviour, guards, first-run fields, screen
contents and projection maths. This document does not restate them. It records
the decisions that turn that analysis into a build, and what is in and out.

Other inputs in this folder:

- `design/project/Watch.dc.html`: five watch screens drawn at real size in the
  theme (Launch, Zone, Zone drifting, Burn, Summary). The other screens exist
  only as rough mockups in the analysis, in an older palette (see Screens).
- `theme/tokens.json` and `theme/FlasTheme.swift`: the "Night ride" theme. The
  Swift file was written without Xcode and has never compiled.
- `icon/`: app icon master and layers, wordmark.

## Goals

Build steps 0 to 4 of the analysis's build order:

| Step | Delivers |
|---|---|
| 0 · Spike | Watch connects to the trainer over FTMS, shows live power and cadence, sets ERG watts with the Digital Crown. |
| 1 · Core | `FlasCore` package: energy model, zones, controller, guards, forecast, FTMS byte encoding, a heart/trainer simulator, all with tests and a replay. |
| 2 · Workout | Real `HKWorkoutSession`, live heart rate, Flås calories in shadow mode, Overview and Burn screens. |
| 3 · Program | First run, zones, warm-up measurement, hold-HR controller, guards, haptics, Zone and Control screens. |
| 4 · Insight | Calorie projection, drift, Engine screen, summary, local history, Zone 2 power trend. |

## Non-goals

- Step 5: iPhone companion or workout mirroring, guided ramp test, chest strap
  and beat-to-beat (DFA α1) threshold.
- The analysis's "insights worth building next" beyond step 4: readiness
  signal from drift, durability, fuel prompts, ride-until-N-kcal, Smart Stack
  widget.
- Strava, FIT export, a workout library, multiple user profiles.
- Wahoo's vendor ERG characteristic on the Cycling Power Service (the
  analysis's fallback). Only if the step-0 test shows this bike needs it.
- App Store submission work (screenshots, review notes, privacy labels).

## Anti-goals

- **No code from `~/code/h/flas` or `~/code/h/flas2`.** The user asked for a
  fresh start. Do not copy, port or consult their source. The FTMS layer is
  written from the Bluetooth SIG specification as summarised in the analysis.
- A controller that jolts: more than 3 W per step or 12 W a minute in the hold,
  or any change inside ±1 bpm of target.
- Flås calories silently replacing Apple's in the rings before the rider has
  seen them side by side (see shadow mode).
- More than one glow per screen, solid bars instead of segments, or ice used for
  measured values (the theme's three rules).
- Anything touching the trainer that has not first run against the simulator in
  `FlasCore` tests.

## Constraints

- **Hardware:** Wahoo KICKR BIKE SHIFT (Oct 2024 model), controlled over the
  standard Fitness Machine Service. Watch on watchOS 27.
- **Toolchain:** Xcode 27.3, watchOS 27.3 SDK, Swift 6 language mode with
  strict concurrency. Deployment target watchOS 27.0.
- **Standalone watch app.** A watch-only app target, with no iOS app.
- **Project generation:** XcodeGen (`project.yml` at the repo root, installed at
  `/opt/homebrew/bin/xcodegen`). The generated `.xcodeproj` is not committed.
- **Core:** `FlasCore` is a local Swift package that depends only on
  Foundation. No CoreBluetooth, HealthKit, SwiftUI or WatchKit. `swift test`
  runs it on the Mac.
- **Bluetooth:** the watch simulator has no Bluetooth. Real trainer behaviour
  can only be checked on the user's watch and bike.
- **One controller at a time.** The Wahoo app must not hold control while Flås
  does.
- **Fonts:** Exo 2 static files (SIL OFL 1.1) are downloaded from the Google
  Fonts repository and bundled in the watch target: Medium, SemiBold, Bold,
  ExtraBold Italic. The licence file ships with them.

## Approaches considered

1. **XcodeGen project plus a separate `FlasCore` package (chosen).** A short,
   reviewable `project.yml` generates the watch app's project. All maths lives in
   a pure Swift package whose tests and replays run on the Mac in seconds. Cost:
   one `xcodegen generate` after layout changes.
2. Standard Xcode-managed project plus the same package. Same split, but the
   project file is a large generated blob that is hard to review or change from
   the command line.
3. One watch app target, no package. Simplest, but the calorie model and
   controller could only be tested in the watch simulator, against the
   analysis's plan to prove the numbers first.

The user chose approach 1, and a fresh start with no reuse of earlier projects.

## Architecture

```
flas2027/
  project.yml                 XcodeGen spec: watch app target + test target
  Packages/FlasCore/          Swift package, Foundation only
    Sources/FlasCore/
      Energy/                 work, ACSM VO2, Weir, Katch–McArdle, RER by zone
      Zones/                  methods 0–3, zone table, method label
      Control/                incremental PI, warm-up slope, guards, hold-power
      Forecast/               Theil–Sen sag, damped projection, band
      Session/                session state machine, phases, per-second trace
      FTMS/                   Indoor Bike Data parser, control point encoder,
                              supported power range parser
      Simulation/             first-order heart model + simulated trainer
    Tests/FlasCoreTests/
  FlasWatch/                  the watch app
    App/                      entry point, dependency wiring
    Trainer/                  TrainerLink protocol; BluetoothTrainer
                              (CoreBluetooth); SimulatedTrainer (wraps
                              FlasCore's simulator, for the watch simulator)
    Workout/                  SessionEngine: HKWorkoutSession,
                              HKLiveWorkoutBuilder, energy samples
    Health/                   profile reads from HealthKit
    Store/                    local history
    Screens/                  SwiftUI, one file per screen
    Theme/                    FlasTheme.swift (moved from theme/, fixed to compile)
    Resources/                fonts, asset catalogue with the icon
```

`theme/FlasTheme.swift` stays where it is as the design reference. The compiled
copy lives in `FlasWatch/Theme/`.

### Data flow during a session

Once a second the `SessionEngine` (an actor, or `@MainActor` class, builder's
call) collects the latest power and cadence from `TrainerLink` and the latest
heart rate from `HKLiveWorkoutBuilder`. It feeds them to the `FlasCore`
session, which returns the new state: energy totals, zone state, the controller
decision (new ERG target or none), guard events and projections. The engine
writes the target to the trainer, plays the haptic for any event, appends the
second to the trace, and publishes the state to the screens.

`FlasCore` is driven by explicit timestamps passed in, never the wall clock, so
that tests and replays are deterministic and can run faster than real time.

### Trainer link (FTMS)

As specified in the analysis: Fitness Machine Service 0x1826; subscribe to
Indoor Bike Data 0x2AD2; read Supported Power Range 0x2AD8; write to the Control
Point 0x2AD9 with indications enabled, sending Request Control (0x00) and then
Set Target Power (0x05, signed 16-bit watts, little-endian). Check every
control-point response (0x80 response code) and surface failures.

- Byte encoding and parsing live in `FlasCore/FTMS` and are unit-tested with
  hand-built byte arrays from the spec. Indoor Bike Data has a flags field that
  decides which fields are present; parse it fully.
- The trainer is remembered by peripheral identifier after the first scan.
- If the trainer resets control or disconnects, reconnect, request control
  again, and re-send the current target.
- On session end, or when the app loses the workout, send Reset (0x01) or a
  low target so the trainer does not stay locked at the last watts. The builder
  picks which after checking the trainer's behaviour in the spike.

### Workout session and Health

- `HKWorkoutSession` with activity type cycling, location indoor. This keeps
  the app running wrist-down and the Bluetooth link alive.
- `HKLiveWorkoutBuilder` with `HKLiveWorkoutDataSource` supplies live heart
  rate.
- **Shadow mode is the default** (builder's call from the analysis's
  recommendation). Apple's own active-energy collection stays on, so the rings
  and Fitness keep Apple's number. Flås's total, active and the Wahoo rule
  (1 kJ = 1 kcal) are stored in local history and shown on the summary next to
  Apple's figure. Flås's figures are also written as workout metadata.
- **Takeover mode** is a setting the user turns on when satisfied. The
  data source's active-energy collection is switched off, and Flås adds its own
  active and basal energy samples to the builder. Fitness and the Move ring then
  carry Flås's number.
- Both modes write cycling power and cadence samples.
- HealthKit read access: date of birth, biological sex, height, body mass, body
  fat percentage, resting heart rate, heart rate, workouts. Write access:
  workouts, active energy, basal energy, cycling power, cycling cadence, heart
  rate.

### Controller

As in the analysis. Defaults the builder must hold to:

- Loop every 15 s on a 30 s heart-rate average; ±1 bpm dead band; at most 3 W
  per step; gain set from the warm-up slope (bpm per watt).
- Default target is two thirds of the way up Zone 2. The session-defaults
  setting moves it to low, middle or high.
- Warm-up: three 3-minute steps at rising power. Starting power comes from the
  "hours of riding a week" answer, then from the last session. Builder picks the
  step size (around 20–30 W) and tunes it in the simulator.
- Guards exactly as listed in the analysis (cadence collapse, lost heart rate,
  runaway heart rate, lost trainer, hard power limits). Guards override the loop.
- **Session duration is the whole ride**, warm-up and cool-down included (design
  call). It matches the analysis's simulation and the summary's "Zone 2 ·
  60:00". The hold is what is left: a 60-minute session has a 9-minute warm-up,
  a 46-minute hold and a 5-minute cool-down. "38:12 OF 60:00" counts total
  elapsed time, and the Finish projection is at the session end. The duration
  picker starts at 30 minutes. The drift check (zone method 3) needs a hold of
  45 minutes or more.
- Hold-power mode as described, and the default if the user answers yes to
  heart-rate-altering medication. Its watts (design call) are prefilled from the
  last session's average hold power, else from the warm-up step where the talk
  test last passed, else from the final warm-up step. The rider adjusts them with
  the crown. In this mode heart rate and the zone arc are still shown. The
  runaway guard and the ceiling trim stay on, and the drift check is off. When
  the medication answer is yes, the Zones screen marks heart-rate zones as
  indicative. Power or talk-test zones for that rider are out of scope for now.
- Cool-down: five minutes easing off, record the 60 s heart-rate drop.
- The Digital Crown nudges the target by 1 bpm (hold HR) or 5 W (hold watts).

### Energy model

As in the analysis: power integration, ACSM leg-cycling VO2, Weir with RER
from zone position, Katch–McArdle resting burn, heart-rate model for seconds
without power. Every total is shown with its band. Seconds estimated from heart
rate are marked in the summary.

The analysis does not give a heart-rate-to-kcal formula. The builder picks a
published one (for example Keytel et al. 2005, which uses age, sex, mass and
heart rate) and documents it in code.

Decisions where the analysis is loose (design calls, not the user's):

- **No cadence term in v1.** The analysis calls the model "cadence aware" but
  prints the ACSM equation, which has none, and says version one uses ACSM. Use
  it as printed. Cadence is recorded so that a term can be added later.
- **RER from zone position:** 0.85 at the Zone 2 floor rising linearly to 0.90 at
  the Zone 2 ceiling; 0.82 below Zone 2; rising linearly to 0.95 at the Zone 3
  ceiling and held there above it. Fat and carbohydrate grams are labelled
  estimates.
- **Band:** model part fixed at ±7% of the total (the analysis's headline
  claim), combined with the forecast part as the analysis describes. Screens
  round the band to the nearest 5 kcal; the summary shows it as a percentage.
- **Typed lab efficiency**, when present, replaces the ACSM step: total kcal =
  work kJ / 4.184 / efficiency. It narrows the model band to ±3%.

### Zones

Methods 0 to 3 from the analysis are in scope: age formula, heart rate
reserve, typed LTHR, and the drift check that nudges the Zone 2 ceiling by
±2 bpm after a steady ride of 45 minutes or more. The talk-test prompt at the end
of each warm-up step is in scope (one tap, stored with the session). The zones
screen always names the method in use.

### Screens

The nine screens from the analysis: Zone, Zone drifting (a state of Zone, not
a separate screen), Burn, Overview with rotating slot, Engine, Control (swipe
right), First run, Zones, Summary. Plus Launch from the design canvas. During a
ride they form a vertical stack turned with the crown, as in the Workout app.

**Drawn versus designed during the build (decided by the user).** Launch, Zone,
Zone drifting, Burn and Summary are drawn in `Watch.dc.html`: match them in
layout, type roles and colours. The builder designs the rest while building,
following the analysis's mockups for content and layout but obeying the theme:

- Overview, Engine, Control, First run, Zones (mockups in the analysis).
- Start: pick duration, hold mode (heart rate or watts) and where in Zone 2 to
  sit, then start. The default values come from settings.
- Settings: session defaults, shadow or takeover calories, auto-cycle of full
  screens, trainer (forget and rescan), profile fields.
- History: list of past sessions opening their Summary, and the Zone 2 power
  trend (step 4).

Theme rules for the designed screens: segments, never solid bars; one glow per
screen, only on the live in-zone value; white is measured, ice is projected;
colours from `tokens.json` only. Zones outside Zone 2 have no colour of their
own: Z1 is steel (below), Z2 ice, Z3 to Z5 amber (above). Red stays reserved
for guards and the End button. The Control screen's End button is red as the tokens say; nothing is
green. The user reviews each designed screen in the watch simulator at the end
of its step. Also from the
analysis: always-on view (heart rate, zone arc, elapsed, dimmed, updated once a
second); three distinct haptics (one tap for a power change, two for leaving
zone, long for a guard).

Steps place screens in this order: Start, Overview, Burn and Settings in step
2; First run, Zones, Zone and Control in step 3; Engine, Summary and History in
step 4. The step-0
spike has its own throwaway debug screen.

The drawn screens are the visual reference. Match layout, type roles and
colours. Pixel-exact match is not required.

### Local store

SwiftData on the watch (builder's call): one `Session` record per ride with
the summary figures, the zone method and the three calorie estimates, plus the
one-second trace stored as a compact file per session (power, cadence, heart
rate, target, state). The trace is what replays and the Zone 2 power trend read
from.

## Testing and verification

- **`FlasCore` unit tests:** each formula against hand-worked values; FTMS
  encode and parse from spec byte arrays. Regression check with explicit
  inputs: 627 kJ over 60:08 (173.8 W average), 85 kg, 20% body fat, RER fixed
  at 0.88 gives 730.5 kcal total and 653.7 active, within 0.5 kcal. (The
  analysis's "≈ 715" corresponds to about 77.5 kg. Do not tune inputs to hit
  it.)
- **Controller in simulation:** run the analysis's first-order heart model
  (35 s time constant, 0.33 bpm/W, 0.13 bpm per minute of drift) through full
  60-minute sessions. Assertions: heart rate within ±3 bpm of target for at
  least 90% of the hold, the step and per-minute limits never exceeded, every
  guard firing in its scripted scenario.
- **Replay of "today's ride":** no per-second trace exists, only the summary
  (169 W average over 3,885 s; manual targets stepping 170 → 175 → 180 → 190 →
  200 W). Build a synthetic trace from those figures and check the energy model
  against the analysis's numbers. Real traces replace it once Flås has recorded
  rides.
- **Watch app:** builds for the watch simulator from the command line
  (`xcodebuild`) at the end of every step. Screens are exercised in the simulator
  with `SimulatedTrainer`.
- **Hardware checks by the user**, which only they can run:
  - After step 0: the watch takes FTMS control of the KICKR BIKE SHIFT, power
    and cadence stream, the crown changes the target. How many Bluetooth
    connections the bike accepts.
  - After step 2: how often live heart rate arrives; that energy samples land in
    Health as expected in both modes; the link holds for 90 minutes wrist-down;
    battery use for an hour.
  - After step 3: a full hands-off Zone 2 session.

Each step ends with the build and tests passing and, where listed, a pause for
the user's hardware check before the next step starts.

## Left to the builder

- Bundle identifier and signing team (the user sets the team in Xcode for
  device builds).
- Concurrency shape of `SessionEngine` and `TrainerLink`.
- Warm-up step size and the exact simulator scenarios.
- Heart-rate-to-kcal formula for gaps, with the source cited in code.
- Trace file format.
- Reset versus low target at session end, after the spike.
- How the first-run pickers and the tape-method body-fat estimate look, within
  the theme.
