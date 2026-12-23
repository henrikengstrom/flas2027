# Flås 2027

An Apple Watch app that holds you in Zone 2 on a Wahoo KICKR BIKE SHIFT. It
reads heart rate on the watch and steers the trainer's ERG target over
Bluetooth (FTMS). Calories come from measured power first, with heart rate as
the correcting signal. What it does and why: `docs/prd/001-watch-app.md`.

## Layout

| Path | What it is |
|---|---|
| `Packages/FlasCore/` | Swift package, Foundation only: FTMS codec, zones, energy model, controller, guards, forecast, session, simulations. All the logic, all the tests. |
| `FlasWatch/` | The watchOS app: Bluetooth trainer, HealthKit workout, storage, screens. |
| `project.yml` | XcodeGen spec. The `.xcodeproj` is generated and git-ignored. |
| `docs/prd/` | PRD 001, its implementation plan, and screenshots from the simulator (`001-screens/`). |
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
| `-FlasDemoScreen <name>` | Opens one screen with the drawings' sample values: `launch`, `firstrun`, `zones`, `start`, `zone`, `drifting`, `overview`, `burn`, `engine`, `control`, `aod`, `talk`, `summary`, `history`, `weight`, `height`, `ftp`, `zone2`, `position`, `rampintro`, `safety`, `advice`, `rampwarmup`, `ramp`, `rampresult`, `workoutlist`, `workout`, `interval`, `interval3015`, `sprint`, `readiness`, `effort`, `intervalsummary`. A demo screen opens as the first page, with no back button; prefix the name with `pushed-` (e.g. `pushed-position`) to open it as if navigated to. Add `-AppleLocale en_US` to see imperial units. |
| `-FlasAutoStart <minutes>` | Seeds an example rider if there is none and starts a ride without touching the screen. Simulator only. |
| `-FlasAutoRamp` | Seeds an example rider if there is none and runs a ramp test without touching the screen. Simulator only. |
| `-FlasAutoWorkout <id>` | Runs an interval workout unattended (`fourByFour`, `fourByEight`, `thirtyFifteen`, `fiveByFiveSurge`, `rehit`), answering the readiness question "as planned" and rating the effort 15. Simulator only. |
| `-FlasSimCapacity <watts>` | The simulated rider's limit in a ramp test or a workout: above it their cadence falls to 50 rpm. Default 320. |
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
4. Close the Wahoo app on the phone before riding so Flås can take control of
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
