# Ramp test and safety check: implementation plan

> For agentic workers: use superpowers:executing-plans. Steps use checkboxes.

**Goal:** a 15 W/min ramp test on the KICKR that gives peak watts, max HR and a Storer VO2 max with a FRIEND cross-check, behind a safety check that advises and never locks.

**Architecture:** the pure logic lives in FlasCore and is unit-tested: the equations, the ramp state machine and the safety gate. The app gets a `WorkoutRecorder` (HealthKit workout lifecycle) extracted from `SessionEngine`, a `RampEngine` that drives the trainer from `RampTest`, and SwiftUI screens.

**Tech:** Swift 6, SwiftUI watchOS 27, HealthKit, FlasCore SPM package. Tests: `swift test` in `Packages/FlasCore`. App build: `xcodebuild -scheme FlasWatch`.

**Spec:** `docs/prd/002-vo2max.md`

## Global constraints
- Storer coefficients exactly as in the spec. Output is ml/min; divide by kg.
- The ramp slope is 15 W/min and the protocol version is 1. Neither can be changed by the rider.
- Safety check: advise, never lock.
- New stored fields are Optionals, so old saved data still decodes.
- No VO2 max is written to Health unless the setting is on.

## Review focus
1. Cadence missing (nil) during the ramp must not end the test, and must not count as low.
2. Stop tapped during the warm-up gives no result, not a VO2 max from 50 W.
3. A trainer disconnect mid-ramp: the target keeps rising, but peak is taken from the last second with good cadence.
4. A profile with age outside 20–70 still gets a result, labelled as outside the formula's ages.
5. A rider on medication never gets a max HR offer.

---

### Task 1: VO2 max equations (FlasCore `Fitness/VO2Max.swift`)
- Produces:
  - `enum VO2MaxFormula { static func storer(peakWatts:massKg:age:sex:) -> Double /* ml/min */; static func friend(peakWatts:massKg:sex:) -> Double /* ml/kg/min */ }`
  - `struct VO2MaxEstimate: Codable, Equatable, Sendable { mlPerKgMin, litresPerMin, rangeMlPerKgMin, friendMlPerKgMin, crossCheckAgrees, outsideFormulaAges, formula: String }`
  - `static func estimate(peakWatts:massKg:age:sex:) -> VO2MaxEstimate`
- Tests (`VO2MaxTests`):
  - Storer man, 300 W, 75 kg, 45 y: 10.51·300 + 6.35·75 − 10.49·45 + 519.3 = 3676.5 ml/min, which is 49.02 ml/kg/min.
  - Storer woman, 200 W, 60 kg, 40 y: 9.39·200 + 7.7·60 − 5.88·40 + 136.7 = 2241.5 ml/min.
  - FRIEND man, 300 W, 75 kg: 1.76·(300·6.12/75) + 3.5 = 46.584.
  - Range for a man at 75 kg = 2·212/75 = 5.65; for a woman at 60 kg = 2·147/60 = 4.9.
  - The cross-check agrees within 10% and disagrees beyond it.
  - Ages 19 and 71 are flagged as outside the formula's ages; ages 20 and 70 are not.

### Task 2: Ramp test state machine (FlasCore `Fitness/RampTest.swift`)
- Produces:
  - `struct RampProtocol` (version 1, warm-up 300 s, cool-down 300 s, 15 W/min, low cadence below 60 rpm for 5 s, HR window ends 120 s into the cool-down), and `static func startWatts(lastPeak:ftp:massKg:sex:) -> Int`.
  - `struct RampTest` with `init(startWatts:profile:)`, `mutating func tick(_ input: SecondInput) -> RampSnapshot`, `mutating func stop(at t:)`, and `func result(date:) -> RampResult?`.
  - `RampPhase { warmUp, ramp, coolDown, finished }`.
  - `RampSnapshot`: phase, elapsed, targetWatts, power, cadence, heartRate, maxHR, peakWatts, phaseSecondsLeft, events.
  - `RampResult: Codable` (date, protocolVersion, startWatts, peakWatts, wattsPerKg, maxHR, massKg, age, sex, rampSeconds, estimate).
- Tests (`RampTestTests`):
  - Start watts: last peak 320 → 170. FTP 225 → 300 − 150 = 150. Man 80 kg with no data → 200 − 150 = 50. A tiny expected peak is held at the minimum of 50. Values round down to 10.
  - Target is the start load through the warm-up, start + 15 at 60 s into the ramp, and it rises in whole watts every 4 s.
  - Five seconds below 60 rpm during the ramp → cool-down. Peak is the target at the last second with cadence ≥ 60.
  - Nil cadence neither counts as low nor resets the count.
  - Low cadence during the warm-up doesn't end anything.
  - `stop` during the ramp → cool-down with peak at stop. `stop` during the warm-up → finished, and the result is nil.
  - `stop` during the cool-down → finished.
  - Phase becomes `.finished` after 300 s of cool-down.
  - Max HR counts only from the ramp start to 120 s into the cool-down.
  - The result carries the estimate from Task 1 for the profile.
  - A ramp shorter than 60 s gives no result.

### Task 3: Safety gate (FlasCore `Fitness/SafetyCheck.swift`)
- Produces: `struct SafetyAnswers: Codable, Equatable, Sendable { heartCondition, symptoms, medication, cleared, answeredAt }` and `enum SafetyGate { case ask, advise, go }`, via `static func gate(_ answers: SafetyAnswers?) -> SafetyGate`.
- Tests: nil gives ask. All no gives go. Heart condition or symptoms without cleared gives advise; with cleared gives go. Medication alone gives go.

### Task 4: `WorkoutRecorder` (app, `Workout/WorkoutRecorder.swift`)
- Moves HealthKit session, builder and delegate code out of `SessionEngine` without changing behaviour.
- API: `start(at:configuration:disableEnergyCollection:) async`, `pause()`, `resume()`, `add(_ samples:)`, `finish(metadata:) async -> HKLiveWorkoutBuilder stats closure`, plus callbacks `onHeartRate`, `onFailure` and `onSystemEnd`.
- Check: the app builds, and a simulated 30-minute Zone 2 ride at 60× still logs "ride saved".

### Task 5: `RampEngine` and storage (app)
- Ticks `RampTest` at 1 Hz and sends the trainer target every second.
- Uses `WorkoutRecorder` for a cycling workout with metadata.
- On finish, stores the `RampResult` in `ProfileStore.rampResults`.
- If `settings.saveVO2MaxToHealth`, writes an `HKQuantitySample(.vo2Max)` with `HKMetadataKeyVO2MaxTestType = .maxExercise`. vo2Max is added to the share and read types.
- Settings fields are Optionals: `saveVO2MaxChoice`, `safety`.
- Simulator: `SimulatedTrainer` gets a capacity (`-FlasSimCapacity`, default 320 W) above which cadence falls to 50, and `-FlasAutoRamp` runs a test unattended.

### Task 6: Screens
- Start screen: a `TEST` row → `RampIntroView`, which shows what the test is, the last result, and a Start button that goes through the safety gate.
- `SafetyCheckView` (three yes/no questions) and `SafetyAdviceView` (advice, "I've been cleared", "Not now").
- `RampView`: the phase, big target watts, cadence, HR, time left in the phase, and a Stop / "End test" button.
- `RampResultView`: VO2 max ± range, L/min, peak W, W/kg, max HR, cross-check and age notes, the max HR offer, and Done.
- Settings: "Save VO2 max to Health" toggle and a "Health check" link.
- Root routing for the ramp engine's stage and result.
- Demo screens: `ramp`, `rampresult`, `rampintro`, `safety`, `advice`.
- Check: build, simulator screenshots of each, and one unattended `-FlasAutoRamp` run at 60× that logs a result.
