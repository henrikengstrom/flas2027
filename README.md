<p align="center">
  <img src="docs/images/icon.png" width="128" alt="Flås icon">
</p>

<h1 align="center">Flås 2027</h1>

<p align="center">
  Zone 2, a ramp test and VO2 max intervals on a smart trainer, all from the Apple Watch.
</p>

<p align="center">
  <img src="https://img.shields.io/badge/watchOS-27-000000?logo=apple&logoColor=white" alt="watchOS 27">
  <img src="https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white" alt="Swift 6">
  <img src="https://img.shields.io/badge/Bluetooth-FTMS-0082FC?logo=bluetooth&logoColor=white" alt="Bluetooth FTMS">
  <img src="https://img.shields.io/badge/HealthKit-workouts-FF2D55?logo=apple&logoColor=white" alt="HealthKit">
</p>

An Apple Watch app for smart trainers, built around the Wahoo KICKR BIKE SHIFT.
It reads heart rate on the watch and steers the trainer's ERG target over
Bluetooth (FTMS, or FE-C on older Tacx trainers). Calories come
from measured power first, with heart rate as the correcting signal. No iPhone
app needed.

## Home

Every workout is a card, as in Apple's Workout app. Tap a card to start it as
you rode it last time; ⋯ opens its options. The ramp test opens its page first.
History and Settings are at the top. Design: `docs/prd/004-workout-cards.md`.

<table>
  <tr>
    <td><img src="docs/images/start.png" width="170" alt="Home: workout cards"></td>
    <td><img src="docs/images/startend.png" width="170" alt="Home: the ramp test at the bottom"></td>
    <td><img src="docs/images/zone2options.png" width="170" alt="Zone 2 options"></td>
  </tr>
</table>

## Zone 2 rides

Pick the minutes and ride. Flås holds your heart rate in Zone 2 by moving the
watts, eases off when you drift over, and shows the burn as you go. Why and how:
`docs/prd/001-watch-app.md`.

<table>
  <tr>
    <td><img src="docs/images/zone.png" width="170" alt="Holding Zone 2"></td>
    <td><img src="docs/images/drifting.png" width="170" alt="Easing off after drifting over"></td>
    <td><img src="docs/images/burn.png" width="170" alt="Burn and finish forecast"></td>
    <td><img src="docs/images/summary.png" width="170" alt="Ride summary"></td>
    <td><img src="docs/images/history.png" width="170" alt="History"></td>
  </tr>
</table>

## Ramp test

Five easy minutes, then 15 W more every minute until you can't hold 60 rpm.
The peak gives an estimate of cycling VO2 max and anchors every interval
target. A safety check runs first. Research: `reports/`, design:
`docs/prd/002-vo2max.md`.

<table>
  <tr>
    <td><img src="docs/images/rampintro.png" width="170" alt="Ramp test intro"></td>
    <td><img src="docs/images/ramp.png" width="170" alt="Ramp in progress"></td>
    <td><img src="docs/images/rampresult.png" width="170" alt="Ramp result"></td>
  </tr>
</table>

## Interval workouts

Five VO2 max workouts with the strongest evidence: 4×4, 4×8, 30/15, 5×5 with
surges, and REHIT sprints. Each keeps its own progress. During the ride the
Crown nudges the watts, and Flås lowers them if your cadence collapses. A
warm-up heart-rate check asks if today is a day to ride lower. Design:
`docs/prd/003-interval-workouts.md`.

<table>
  <tr>
    <td><img src="docs/images/workout.png" width="170" alt="4×4 workout"></td>
    <td><img src="docs/images/interval.png" width="170" alt="Riding a bout"></td>
    <td><img src="docs/images/sprint.png" width="170" alt="All-out sprint"></td>
  </tr>
</table>
<table>
  <tr>
    <td><img src="docs/images/readiness.png" width="170" alt="Heart rate high today"></td>
    <td><img src="docs/images/intervalsummary.png" width="170" alt="Workout summary"></td>
  </tr>
</table>

## Trainers

Written for the KICKR BIKE SHIFT. Support for these is **experimental**: built
from the protocols, not yet ridden.

| Trainer | Control |
|---|---|
| Wahoo KICKR CORE / CORE 2, KICKR V5 / V6 | FTMS |
| Elite Avanti, Direto XR, Suito | FTMS |
| JetBlack Victory | FTMS |
| Tacx NEO 3M, FLUX S, FLUX 2 | FTMS |
| Tacx NEO 2T and older | FE-C over Bluetooth |

Choose the trainer the first time; Flås remembers it. To change, use Settings →
Forget trainer. If the trainer sends no cadence, add a sensor under Settings →
Cadence sensor. Design: `docs/prd/005-more-trainers.md`.

## Layout

| Path | What it is |
|---|---|
| `Packages/FlasCore/` | Swift package, Foundation only: FTMS and FE-C codecs, zones, energy model, controller, guards, forecast, session, simulations. All the logic, all the tests. |
| `FlasWatch/` | The watchOS app: Bluetooth trainer, HealthKit workout, storage, screens. |
| `project.yml` | XcodeGen spec. The `.xcodeproj` is generated and git-ignored. |
| `docs/prd/` | PRDs 001–005 with their implementation plans, and early simulator screenshots (`001-screens/`). |
| `docs/images/` | The icon and screenshots in this README, taken from the simulator's demo screens. |
| `reports/`, `research_notes/` | Research behind the ramp test and the interval workouts. |
| `analysis/index.html` | Product analysis: calorie model, zones, control loop, screens. Open in a browser. |
| `design/project/` | Source of the design canvas (icon, theme, watch screens). |
| `icon/`, `theme/` | Icon masters, wordmark, theme tokens. `theme/FlasTheme.swift` is the original; the app's copy is `FlasWatch/Theme/FlasTheme.swift`. |

Online copies: analysis https://claude.ai/artifact/NXbx9kX3KPVSQNTiwUc1K7 · design canvas https://claude.ai/artifact/DrfagZPYcDDEnTpFm13P71

Font: Exo 2 (SIL Open Font License), bundled in `FlasWatch/Resources/Fonts/` with its licence.

## Build and test

Needs Xcode 27 with the watchOS 27 SDK, and XcodeGen (`brew install xcodegen`).

```sh
# Logic tests (macOS, no simulator needed)
cd Packages/FlasCore && swift test

# Generate the project and build for the watch simulator
xcodegen generate
xcodebuild -project FlasWatch.xcodeproj -scheme FlasWatch \
  -destination 'generic/platform=watchOS Simulator' build CODE_SIGNING_ALLOWED=NO
```

Or open `FlasWatch.xcodeproj` after `xcodegen generate` and run the FlasWatch
scheme. Run `xcodegen generate` again whenever files are added or removed.

## Run in the simulator

The watch simulator has no Bluetooth, so the app always uses a simulated
trainer and a simulated heart there (`SimulatedTrainer`, `HeartModel`).

Launch arguments (edit the scheme, or pass them to `xcrun simctl launch`):

| Argument | Effect |
|---|---|
| `-FlasDemoScreen <name>` | Opens one screen with the drawings' sample values: `launch`, `firstrun`, `zones`, `start`, `zone`, `drifting`, `overview`, `burn`, `engine`, `control`, `aod`, `talk`, `summary`, `history`, `weight`, `height`, `ftp`, `zone2`, `position`, `rampintro`, `safety`, `advice`, `rampwarmup`, `ramp`, `rampresult`, `workout`, `interval`, `interval3015`, `sprint`, `readiness`, `effort`, `intervalsummary`, `zone2options`, `trainers`, `startend` (the home screen scrolled to the bottom). A demo screen opens as the first page, with no back button; prefix the name with `pushed-` (e.g. `pushed-position`) to open it as if navigated to. Add `-AppleLocale en_US` to see imperial units. |
| `-FlasAutoStart <minutes>` | Seeds an example rider if there is none and starts a ride without touching the screen. Simulator only. |
| `-FlasAutoRamp` | Seeds an example rider if there is none and runs a ramp test without touching the screen. Simulator only. |
| `-FlasAutoWorkout <id>` | Runs an interval workout unattended (`fourByFour`, `fourByEight`, `thirtyFifteen`, `fiveByFiveSurge`, `rehit`), answering the readiness question "as planned" and rating the effort 15. Simulator only. |
| `-FlasSimCapacity <watts>` | The simulated rider's limit in a ramp test or a workout: above it their cadence falls to 50 rpm. Default 320. |
| `-FlasSimNoCadence` | The simulated trainer sends power but no cadence. Simulator only. |
| `-FlasSpeed <n>` | Runs session time n× faster (1–60). Simulator only. |
| `-FlasSimulatedTrainer` | Uses the simulated trainer on a real watch too. |

A whole 30-minute ride in a minute:

```sh
xcrun simctl launch <device-id> app.flas.watch -FlasAutoStart 30 -FlasSpeed 30
```

Session logs: subsystem `app.flas.watch`, categories `session` and `trainer`.

The command-line build above is unsigned, so it carries no HealthKit
entitlement: rides run, but the Health workout fails with a red banner. Build
from Xcode (or add `CODE_SIGN_IDENTITY=-` instead of `CODE_SIGNING_ALLOWED=NO`)
to exercise HealthKit in the simulator.

## Run on the watch

1. In Xcode, select the FlasWatch target → Signing & Capabilities, and set your
   team. The bundle id is `app.flas.watch`; change it if Xcode says it is taken.
   To keep it across regenerations, add `DEVELOPMENT_TEAM: <team id>` to the
   target's `settings` in `project.yml`.
2. Pair the watch with the Mac (Window → Devices and Simulators). Turn on
   Developer Mode on the watch: Settings → Privacy & Security → Developer Mode.
3. Run the FlasWatch scheme with the watch selected. The first install asks you
   to trust the developer on the watch: Settings → General → VPN & Device
   Management.
4. Close the Wahoo app (or any other trainer app) on the phone before riding so Flås can take control of
   the trainer.

The app is watch-only; no iPhone app is needed.

## Hardware checks

The simulator covers the logic and the screens. These checks need the bike and
the watch:

- [ ] **Trainer control (step 0).** Settings → Trainer test. The watch finds the
  KICKR BIKE SHIFT, takes FTMS control, power and cadence stream, and the crown
  changes the ERG target. Note how many Bluetooth connections the bike accepts
  at once.
- [ ] **Heart rate.** How often live heart rate arrives during a ride, and how
  far behind it runs.
- [ ] **Health samples.** In Shadow mode, Apple's calories stay in the rings
  and Flås's total is in the workout's metadata. In Takeover mode, Flås's
  energy lands in Health instead. Check both after a short ride.
- [ ] **Wrist-down link.** The Bluetooth link holds for 90 minutes with the
  wrist down.
- [ ] **Battery.** Battery used over one hour of riding.
- [ ] **Hands-off session.** A full Zone 2 session without touching the watch:
  warm-up, talk tests, hold, cool-down, summary.
