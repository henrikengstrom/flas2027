# Interval workouts: implementation plan

> **For agentic workers:** REQUIRED SUB-SKILL: use superpowers:subagent-driven-development (recommended) or superpowers:executing-plans to implement this plan task by task. Steps use checkbox (`- [ ]`) syntax for tracking.

**Goal:** Build five interval workouts on the KICKR (4×4, 4×8, 30/15, 5×5 with surges, REHIT sprints).
- Watts come from P15, the ramp test's peak.
- The rider steers them with a Crown nudge.
- The trainer drops the watts when the rider can no longer hold the cadence.
- A how-hard-was-it answer after each session adjusts the next one.
- A heart-rate readiness check runs in the warm-up, and a "too easy" prompt in the long workouts.
- The sprints run in resistance mode.

**Architecture:** A workout is data: a list of steps. FlasCore gets four tested pieces:
- the catalog;
- one `IntervalSession` state machine that runs any step list;
- the progression rules;
- the FTMS resistance and simulation codec.

The app gets an `IntervalEngine`, built like `RampEngine` and sharing `WorkoutRecorder`. It also gets a trainer-link extension for sprint load, a store for records and progress, and SwiftUI screens.

**Tech stack:** Swift 6 strict concurrency, SwiftUI watchOS 27, HealthKit, CoreBluetooth, and the FlasCore SPM package.
- Tests: `cd Packages/FlasCore && swift test`.
- App build: `xcodebuild -project FlasWatch.xcodeproj -scheme FlasWatch -destination 'generic/platform=watchOS Simulator' -derivedDataPath /private/tmp/claude-501/s/505153204141/scratchpad/dd-main build CODE_SIGN_IDENTITY=-`.
- After adding files, run `xcodegen generate` first.

**Spec:** `docs/prd/003-interval-workouts.md`. Evidence: `reports/VO2 max interval programs.md`.

## Global constraints

- **Percentages are of P15.** Every ERG target is rounded to the nearest 5 W, half up, after applying offset and easy scaling.
- **Easy means 40% of P15** unless a step says otherwise. Cool-downs are 35%; REHIT's easy riding is 30%.
- **Easy run-through** scales every ERG target to 65%. REHIT sprints become ERG at 65% of P15 for the sprint's length. Easy sessions never change progress.
- **Offset** is in percentage points of P15 and applies to work and surge steps only.
  - The total offset is clamped to −20…+20.
  - The Crown nudge is its own counter, from −5 to +5, in 1-point steps.
  - Each drop is −5 points, at most 3 per session.
  - A readiness "Ride 5 lower" is −5 points for this session only, and is never carried to the next.
- **Failure** is cadence under 60 rpm for 5 seconds in a row during a work or surge step.
  - Nil cadence neither counts as low nor resets the count.
  - After a drop, the count resets and the check pauses for 10 seconds.
  - There's no check in warm-up, recovery, cool-down or sprint steps.
- **Lead:** ERG targets go out 2 seconds early, but only when one ERG step follows another. There's no lead into or out of a sprint.
- **Today's form** (the readiness check and the too-easy prompt) is off when `profile.onHRMedication` is true.
- **Codable compatibility:** new stored fields are Optionals, and old data still decodes.
- **Versioning:** the catalog is versioned (`IntervalCatalog.version = 1`), and the version is recorded with every session.
- **The safety check** advises and never locks. Easy run-throughs skip it.

## Review focus

1. **Trainer dropout mid-bout.** Nil cadence for 10 or more seconds must not cause a drop, and when the reconnected trainer reapplies load, any low-cadence spike must not cause one either. Pinned by the `IntervalSession` tests "nil cadence" and "pause after drop".
2. **Watch suspension.** Seconds replayed after a suspension must not trigger drops or skew bout averages. The engine skips the gap, as `RampEngine` does. Pinned in Task 5 by rule (code reading), since this lives in the app.
3. **Anchor change between sessions** (a new ramp test). The offset resets to 0 and the readiness baseline starts again, because warm-up watts differ. Pinned by the `IntervalProgress` and `Readiness` tests.
4. **Crown turned during a recovery.** It changes the remaining work targets, never the recovery target being ridden. Pinned by an `IntervalSession` test.
5. **Readiness with missing heart rate.** Under 45 heart-rate seconds in the window means no reading and no prompt, not a false flag. Pinned by a `Readiness` test.

---

### Task 1: Workout catalog and anchor (FlasCore `Workouts/IntervalCatalog.swift`)

**Files:**
- Create: `Packages/FlasCore/Sources/FlasCore/Workouts/IntervalCatalog.swift`
- Test: `Packages/FlasCore/Tests/FlasCoreTests/IntervalCatalogTests.swift`

**Interfaces (produces):**
```swift
public enum IntervalWorkout: String, Codable, CaseIterable, Sendable { case fourByFour, fourByEight, thirtyFifteen, fiveByFiveSurge, rehit }
public enum StepKind: String, Codable, Sendable { case warmUp, work, surge, recovery, sprint, coolDown }
public struct WorkoutStep: Equatable, Sendable {
    public var kind: StepKind
    public var seconds: Double
    public var percent: Double?     // of P15; nil for sprint
    public var bout: Int?           // 1-based work-bout number for work/surge/sprint, shared by a bout's surges
    public var set: Int?            // 30/15 only: 1...3
}
public enum IntervalCatalog {
    public static let version = 1
    public static func levels(_ w: IntervalWorkout) -> ClosedRange<Int>   // 4×4: 1...3, REHIT: 1...3, others 1...1
    public static func steps(_ w: IntervalWorkout, level: Int) -> [WorkoutStep]
    public static func workSeconds(_ steps: [WorkoutStep]) -> Double     // sum of work+surge+sprint
}
public enum AnchorSource: String, Codable, Sendable { case ramp, ftp, estimate }
public struct Anchor: Codable, Equatable, Sendable { public var watts: Int; public var source: AnchorSource }
public enum IntervalAnchor {
    public static func resolve(lastPeak: Int?, ftp: Int?, massKg: Double, sex: Sex) -> Anchor
}
public func ergWatts(percent: Double, anchor: Int, offset: Int, easy: Bool) -> Int  // offset applied by caller only for work/surge
```

- [ ] **Step 1: Write the failing tests** (`IntervalCatalogTests`)
  - **Anchor:**
    - `resolve(lastPeak: 321, ftp: 220, …)` → 321, `.ramp`.
    - `resolve(nil, 220, …)` → 314, `.ftp` (220 / 0.70 = 314.29, rounded).
    - `resolve(nil, nil, 80 kg, male)` → 200, `.estimate`.
    - `resolve(nil, nil, 60 kg, female)` → 120, `.estimate`.
  - **Rounding:**
    - `ergWatts(percent: 80, anchor: 300, offset: 0, easy: false)` → 240.
    - 73% → 220 (219 rounds up).
    - 42% → 125 (126).
    - 71% → 215 (213).
    - 92% → 275 (276).
    - 80% with offset +2 → 245 (246).
    - 80% easy → 155 (156).
    - Half up: 82.5% of 300 = 247.5 → 250.
  - **4×4 level 3:**
    - Total duration 40 min (2400 s).
    - Steps: warm-up 300 s at 45%, then 300 s at 60%; 4 work steps of 240 s at 80%, bouts 1…4; 3 recoveries of 180 s at 40% between them; cool-down 300 s at 35%.
    - `workSeconds` = 960.
  - **4×4 levels 1 and 2:**
    - Level 1 is 3 × 180 s work, 2 recoveries: 1800 s total.
    - Level 2 is 4 × 180 s: 2160 s.
  - **4×8:**
    - Warm-up 600 s at 45% + 300 s at 60%.
    - 4 × 480 s at 73%, 3 × 120 s recoveries, cool-down 300 s.
    - Total 3480 s.
  - **30/15:**
    - Each set is 13 × (30 s work at 85% + 15 s recovery at 42%): 585 s.
    - Sets are tagged `set` 1…3. Bouts are numbered 1…39 across sets.
    - Sets are separated by 180 s at 40%.
    - Total = 900 + 3·585 + 2·180 + 300 = 3315 s.
  - **5×5 surge:**
    - Each bout is 300 s, split as [surge 30 s at 92%, work 60 s at 71%, surge 30, work 60, surge 30, work 90]. All parts share one `bout` number.
    - 4 recoveries of 150 s at 35%.
    - Total = 900 + 1500 + 600 + 300 = 3300 s.
  - **REHIT:**
    - Levels 1/2/3 have sprints of 10/15/20 s.
    - Steps: warm-up 180 s at 30%; sprint (bout 1, percent nil); recovery 180 s at 30%; sprint (bout 2); cool-down 180 s at 30%.
    - Level 3 total = 580 s.
  - **Levels:** `levels(.fourByEight)` == 1...1.

- [ ] **Step 2: Run the tests and verify they fail**
  - Run: `cd Packages/FlasCore && swift test --filter IntervalCatalogTests`
  - Expected: compile failure, because `IntervalWorkout` doesn't exist yet.

- [ ] **Step 3: Implement `IntervalCatalog.swift`**
  - `ergWatts` = `Int((Double(anchor) * (percent + Double(offset)) / 100 * (easy ? 0.65 : 1) / 5).rounded(.toNearestOrAwayFromZero)) * 5`.
  - Clamping the offset is the session's job, not this function's.

- [ ] **Step 4: Run the tests and verify they pass**
  - Run: `swift test --filter IntervalCatalogTests`
  - Expected: all pass.

- [ ] **Step 5: Commit**
  - Message: `feat(core): interval workout catalog and anchor watts`

### Task 2: Interval session state machine (FlasCore `Workouts/IntervalSession.swift`)

**Files:**
- Create: `Packages/FlasCore/Sources/FlasCore/Workouts/IntervalSession.swift`
- Test: `Packages/FlasCore/Tests/FlasCoreTests/IntervalSessionTests.swift`

**Interfaces:**
- **Consumes:** Task 1 types, and `SecondInput` (`Session/SessionPlan.swift`).
- **Produces:**
```swift
public enum IntervalTarget: Equatable, Sendable { case watts(Int), sprint }
public enum IntervalEvent: Equatable, Sendable {
    case stepChanged, dropped(newOffset: Int), readinessReading(bpm: Double), tooEasy, finished
}
public struct IntervalSnapshot: Equatable, Sendable {
    public var elapsed: Double; public var stepIndex: Int; public var step: WorkoutStep
    public var stepSecondsLeft: Double; public var target: IntervalTarget   // already includes the 2 s lead
    public var next: WorkoutStep?; public var power: Int?; public var cadence: Double?; public var heartRate: Double?
    public var nudge: Int; public var offset: Int; public var events: [IntervalEvent]
}
public struct BoutResult: Codable, Equatable, Sendable { public var bout: Int; public var targetAverage: Double; public var actualAverage: Double?; public var held: Bool; public var peak: Int? }
public struct IntervalSession: Sendable {
    public init(workout: IntervalWorkout, level: Int, anchor: Anchor, startOffset: Int, easy: Bool, maxHR: Double?, todaysFormEnabled: Bool)
    public private(set) var finished: Bool
    public mutating func tick(_ input: SecondInput) -> IntervalSnapshot
    public mutating func nudge(_ delta: Int)                  // clamps nudge to −5…+5
    public mutating func rideLowerToday()                     // readiness: −5 this session
    public mutating func switchToEasy()                       // readiness: easy from now on
    public mutating func stop(at t: Double)                   // ends now; finished = true
    public func record(date: Date, effort: Int?) -> IntervalRecord
}
public struct IntervalRecord: Codable, Equatable, Sendable {
    public var date: Date; public var workout: IntervalWorkout; public var catalogVersion: Int; public var level: Int
    public var easy: Bool; public var anchor: Anchor; public var startOffset: Int; public var endOffset: Int  // end excludes readiness −5
    public var drops: Int; public var bouts: [BoutResult]; public var effort: Int?
    public var maxHR: Double?; public var secondsAbove90: Double?   // only for 4×4/4×8/5×5
    public var workSecondsDone: Double; public var workSecondsPlanned: Double; public var completed: Bool
    public var warmUpWatts: Int?; public var readinessBPM: Double?; public var readinessBaseline: Double?
    public var readinessAnswer: String?; public var tooEasyPrompts: Int; public var sprintLoad: Double?
}
```
- **Who fills which record fields:**
  - The engine fills `readinessBaseline`, `readinessAnswer` and `sprintLoad`, because they need history or trainer state.
  - The session fills the rest.
  - `warmUpWatts` is the 60% warm-up step's watts.

- [ ] **Step 1: Write the failing tests** (`IntervalSessionTests`)
  - Use a helper that ticks the session at 1-second steps from t = 0 with given cadence, power and heart rate. Unless a test says otherwise: anchor 300 W (`.ramp`), 4×4 level 3, offset 0, not easy, max HR 190, today's form enabled.
  - **Targets:**
    - At t = 0 the target is `.watts(135)`.
    - At t = 298 (2 s before the 60% step) it's `.watts(180)`, because of the lead.
    - At t = 598 it's 240.
    - At t = 838 (2 s before recovery) it's 120.
  - **Step events:** `stepChanged` fires on the first tick of each step.
  - **Finishing:** the session is finished after 2400 s and emits `.finished` once.
  - **Crown:**
    - `nudge(+3)` during bout 1 makes that bout's target 250 (83% → 249 → 250), and bout 2 also 250.
    - `nudge(+9)` is clamped to +5.
    - **Turned during recovery:** `nudge(+2)` at t = 900 (a recovery) leaves the recovery target at 120 but makes bout 2's target 245.
  - **Drops:**
    - Cadence 55 for 5 s in bout 1 emits `.dropped(newOffset: -5)`, and the target becomes 225 (75%).
    - **Pause after a drop:** another 9 s at cadence 55 doesn't drop again. Low cadence starting 10 s after the drop drops again once 5 s are counted.
    - At most 3 drops.
    - Low cadence in a recovery or the warm-up never drops.
  - **Nil cadence:** 20 s of nil cadence in a bout doesn't drop. 4 low + 1 nil + 1 low drops (the nil doesn't reset the count).
  - **Offset clamp:** `startOffset: -18` followed by one drop gives a total offset of −20, never −23.
  - **Readiness reading:**
    - The reading window is t = 510…569 (the 60% step runs 300–600; the window ends 30 s before it).
    - With heart rate 140 and cadence 85, `.readinessReading(bpm: 140)` is emitted once, at t = 570.
    - **Too little heart rate:** only 44 heart-rate seconds in the window gives no reading.
    - **Low cadence in the window:** any non-nil cadence under 60 gives no reading.
    - No reading when today's form is disabled, when the session is easy, or for REHIT.
  - **Ride lower today:** `rideLowerToday()` lowers the work target by 5 points this session. `record().endOffset` excludes it: with no nudge and no drops, `endOffset` == `startOffset`.
  - **Switch to easy:** `switchToEasy()` sets the record's `easy` to true and scales the remaining targets.
  - **Too easy:**
    - 4×4, heart rate 160 (< 0.88·190 = 167.2) over bout 1's last 60 s, cadence 85 → `.tooEasy` at the bout's end.
    - Not after the last bout.
    - Not if the bout had a low-cadence second.
    - Not if the nudge is +5.
    - Not on 30/15.
    - At most 2 per session.
    - None without a max HR.
  - **REHIT:**
    - Sprint steps give `.sprint`.
    - No lead going into or out of a sprint: at t = 178 the target is still 90, and at the sprint's last second it's `.sprint`.
    - **Easy REHIT:** each sprint becomes `.watts(195)`, which is ERG at 65% of P15 (`ergWatts(percent: 65, anchor: 300, offset: 0, easy: false)`). It's not scaled a second time.
    - Each bout's `peak` is the highest power in its sprint.
  - **Record:**
    - Bouts carry the target average, the actual average of non-nil power, and `held` = no drop during that bout.
    - `secondsAbove90` counts seconds with heart rate ≥ 0.9 × maxHR (4×4, 4×8 and 5×5 only; nil for 30/15 and REHIT).
    - **Completion:** `completed` means every work-step second was ticked. `stop` at half the work time gives `workSecondsDone` == 480 and `completed` false.

- [ ] **Step 2: Run the tests and verify they fail**
  - Run: `swift test --filter IntervalSessionTests`
  - Expected: compile failure.

- [ ] **Step 3: Implement `IntervalSession.swift`**
  - Precompute each step's start time from the catalog.
  - On each tick:
    1. Find the current step from `t`.
    2. Compute the target. Take the step at `t + 2`; if both it and the current step are ERG steps, use its target, otherwise use the current step's.
    3. Run the failure counter.
    4. Accumulate the bout and readiness sums.
  - Total offset = clamp(startOffset + nudge + dropPoints + readinessPoints, −20, 20). The offset applies only to work and surge percentages.

- [ ] **Step 4: Run the tests and verify they pass**
  - Run: `swift test --filter IntervalSessionTests`, then `swift test`.
  - Expected: all pass.

- [ ] **Step 5: Commit**
  - Message: `feat(core): interval session state machine`

### Task 3: Progression and readiness rules (FlasCore `Workouts/IntervalProgress.swift`)

**Files:**
- Create: `Packages/FlasCore/Sources/FlasCore/Workouts/IntervalProgress.swift`
- Test: `Packages/FlasCore/Tests/FlasCoreTests/IntervalProgressTests.swift`

**Interfaces:**
- **Consumes:** `IntervalRecord` and `Anchor` (Tasks 1 and 2).
- **Produces:**
```swift
public struct IntervalProgress: Codable, Equatable, Sendable {
    public var anchorWatts: Int?; public var offset: Int; public var level: Int; public var completedAtLevel: Int
    public var sprintFraction: Double?; public var sprintGrade: Double?
    public static func initial(_ w: IntervalWorkout, anchorSource: AnchorSource) -> IntervalProgress
    public func rebased(to anchor: Anchor) -> IntervalProgress      // offset → 0 when anchor.watts != anchorWatts
    public func after(_ record: IntervalRecord) -> IntervalProgress
}
public enum Readiness {
    public static let flagRatio = 1.05
    public static func baseline(_ records: [IntervalRecord], workout: IntervalWorkout, warmUpWatts: Int) -> Double?
    public static func isHigh(_ bpm: Double, baseline: Double) -> Bool
}
```

- [ ] **Step 1: Write the failing tests** (`IntervalProgressTests`)
  - **Initial level:**
    - `initial(.fourByFour, anchorSource: .estimate)` → level 1.
    - `.ramp` → level 3.
    - REHIT → level 1.
    - 4×8 → level 1.
  - **Rebasing:** `rebased` to a new anchor watts resets the offset from 6 to 0 and keeps the level. The same anchor keeps the offset.
  - **4×4 level 3:**
    - Completed, no drops, effort 15, `endOffset` 0 → offset +2.
    - Effort 16 → 0.
    - No effort → 0.
  - **Drops:** completed with a drop and `endOffset` −5 → −5, with no +2.
  - **Ended early:**
    - `workSecondsDone` 40% of planned → progress unchanged.
    - 60% → offset = `endOffset`, with no +2 and no level credit.
  - **4×4 level-ups:**
    - Level 1, completed, no drops, effort 15 → level 2, `completedAtLevel` 0, offset = `endOffset` (no +2).
    - Level 2, effort 18 → stays at level 2, offset carried.
    - Level 2 with no effort → no level-up.
  - **REHIT level-ups:**
    - Level 1, first completed session (effort nil) → `completedAtLevel` 1.
    - Second → level 2, count 0.
    - A session with `completed` false doesn't count.
  - **Easy session:** progress unchanged.
  - **Clamp:** offset +19 plus 2 → +20.
  - **Readiness:**
    - Baseline with 2 matching records → nil.
    - Records with `readinessBPM` [140, 143, 145, 150, 141] → median 143.
    - The 6th-newest record is ignored.
    - Records with other `warmUpWatts` (outside ±5 W), easy records and other workouts are excluded.
    - `isHigh(151, baseline: 143)` → true (≥ 150.15); `isHigh(150, 143)` → false.

- [ ] **Step 2: Run the tests and verify they fail**
  - Expected: compile failure.

- [ ] **Step 3: Implement the rules exactly as listed**
  - "Qualifies" = `completed` && `drops == 0` && !`easy`.
  - The level-up check comes before +2. When a level-up happens, skip +2.

- [ ] **Step 4: Run all FlasCore tests**
  - Run: `swift test`
  - Expected: all pass, 131 existing plus the new tests.

- [ ] **Step 5: Commit**
  - Message: `feat(core): interval progression and warm-up readiness rules`

### Task 4: FTMS sprint load and the trainer link

**Files:**
- Modify: `Packages/FlasCore/Sources/FlasCore/FTMS/FTMSCodec.swift`, adding the commands and the parsing of feature and resistance range.
- Modify: `Packages/FlasCore/Sources/FlasCore/FTMS/ControlPointQueue.swift`. Queued sprint-load commands collapse to the latest, as target power does.
- Modify: `FlasWatch/Trainer/TrainerLink.swift`, `FlasWatch/Trainer/BluetoothTrainer.swift` and `FlasWatch/Trainer/SimulatedTrainer.swift`.
- Test: `Packages/FlasCore/Tests/FlasCoreTests/FTMSCodecTests.swift`, adding to the existing file.

**Interfaces (produces):**
```swift
// FlasCore
extension ControlPointCommand { case setTargetResistance(Double) /* 0x04 */; case setSimulation(gradePercent: Double) /* 0x11 */ }
public struct MachineFeatures: Equatable, Sendable { public var resistanceTarget: Bool; public var powerTarget: Bool; public var simulation: Bool; public static func parse(_ bytes: [UInt8]) -> MachineFeatures? }
public struct ResistanceRange: Equatable, Sendable { public var minimum: Double; public var maximum: Double; public var increment: Double; public static func parse(_ bytes: [UInt8]) -> ResistanceRange? }
public enum FTMSUUID { …; static let features = "2ACC"; static let resistanceRange = "2AD6" }
// App
enum SprintSupport: Equatable { case unknown, resistance(ResistanceRange), simulation, unsupported }
enum SprintLoad: Equatable { case fraction(Double), grade(Double) }   // fraction of the resistance range, or % grade
protocol TrainerLink { …; var sprintSupport: SprintSupport { get }; func setSprintLoad(_ load: SprintLoad) }
```

- [ ] **Step 0: Confirm the 0x04 parameter encoding**
  - Check the Bluetooth SIG FTMS 1.0 specification (table for op code 0x04, "Target Resistance Level"): UINT8 at 0.1 resolution, or SINT16.
  - Record a `Ruling:` line in the ledger.
  - If it can't be confirmed, use UINT8 at 0.1 resolution (FTMS 1.0) clamped to 0…25.5. If the trainer answers 0x03 "invalid parameter", the app switches to simulation for that session.

- [ ] **Step 1: Write the failing tests** (`FTMSCodecTests`)
  - **Feature parsing:** `MachineFeatures.parse([0,0,0,0, 0x0C,0x20,0,0])` → resistance true (target bit 2), power true (bit 3), simulation true (bit 13). Fewer than 8 bytes → nil.
  - **Range parsing:** `ResistanceRange.parse([0,0, 0xE8,0x03, 0x0A,0x00])` → 0.0, 100.0, 1.0.
  - **Simulation command:** `.setSimulation(gradePercent: 8).bytes` == `[0x11, 0x00,0x00, 0x20,0x03, 0x28, 0x33]`. That's wind 0, grade 800 (0.01 %), Crr 0.004 → 40, Cw 0.51 → 51.
  - **Negative grade:** `.setSimulation(gradePercent: -1)` encodes the grade as `0x9C,0xFF`.
  - **Resistance command:** `.setTargetResistance(12.5).bytes` follows the Step 0 ruling (UINT8: `[0x04, 125]`).
  - **Queue:** two queued `.setSimulation` commands collapse to the last.

- [ ] **Step 2: Run the tests and verify they fail**
  - Run: `swift test --filter FTMSCodecTests`

- [ ] **Step 3: Implement the codec, then the app side**
  - **`BluetoothTrainer`:**
    - Also discover 0x2ACC and 0x2AD6, read both, and derive `sprintSupport`: resistance if `resistanceTarget` and a range was read, else simulation if `simulation`, else unsupported.
    - Generalise the remembered target to `enum Remembered { case power(Int), sprint(SprintLoad) }` so a reconnect re-sends the right one.
    - `setSprintLoad(.fraction(f))` sends `.setTargetResistance(min + f·(max − min))`, snapped to the increment.
    - `.grade(g)` sends `.setSimulation(gradePercent: g)`.
    - A failed 0x04 response sets `sprintSupport = .simulation` when `simulation` is true.
  - **`SimulatedTrainer`:**
    - `sprintSupport = .resistance(0…100, 1)`.
    - In sprint mode, power = fraction × capacity × (cadence / 90).
    - Cadence fades from 115 toward 70 over 20 s.

- [ ] **Step 4: Run the tests and verify they pass, then build**
  - Run: `swift test`, then `xcodegen generate` and the app build.
  - Expected: all tests pass, `BUILD SUCCEEDED`.

- [ ] **Step 5: Commit**
  - Message: `feat(trainer): FTMS resistance and simulation for sprints`

### Task 5: Storage and the interval engine (app)

**Files:**
- Modify: `FlasWatch/Store/ProfileStore.swift`, adding:
  - `intervalRecords: [IntervalRecord]` under the key "intervalRecords";
  - `intervalProgress: [String: IntervalProgress]` under "intervalProgress", keyed by `IntervalWorkout.rawValue`;
  - `var intervalAnchor: Anchor?`;
  - `func progress(for:) -> IntervalProgress`, which returns `initial`, then `rebased(to: intervalAnchor)`.
- Create: `FlasWatch/Workout/IntervalEngine.swift`
- Modify: `FlasWatch/App/AppModel.swift`, adding:
  - `let intervals: IntervalEngine`;
  - `isBusy` now includes it;
  - `-FlasAutoWorkout <id>` runs the workout unattended in the simulator, with today's-form prompts auto-answered "as planned" and effort auto-answered 15.

**Interfaces:**
- **Consumes:** Tasks 1–4, `WorkoutRecorder`, `SafetyGate`, and `HealthProfileReader`. Read `RampEngine.swift` and copy its structure: the tick loop, gap skip, recorder start in a Task, `flushSamples` and `finish`.
- **Produces:**
```swift
@MainActor @Observable final class IntervalEngine {
    enum Stage { case idle, running, rating, ending }
    private(set) var stage: Stage; private(set) var snapshot: IntervalSnapshot?
    private(set) var readinessPrompt: (bpm: Double, baseline: Double)?   // non-nil while unanswered
    private(set) var tooEasyVisible: Bool; private(set) var summary: IntervalRecord?
    private(set) var nextTargetWatts: Int?; var errorMessage: String?; private(set) var sprintLoad: SprintLoad?
    func start(_ w: IntervalWorkout, level: Int, easy: Bool)
    func nudge(_ delta: Int)            // in a sprint: changes sprint load (±0.05 fraction or ±1 % grade) and remembers it
    func answerReadiness(_ a: ReadinessAnswer)   // .lower, .easy, .asPlanned
    func end()                          // confirmed End → stop, then .rating
    func rate(_ effort: Int?)           // saves record + progress, finishes Health workout, shows summary
    func closeSummary()
}
```

- [ ] **Step 1: Implement the engine**
  - **Start:**
    1. Resolve the anchor and progress.
    2. Store the level the rider chose.
    3. Build an `IntervalSession` with `todaysFormEnabled = !(profile.onHRMedication ?? false)`.
    4. Start the recorder in a Task.
  - **Sending targets:**
    - `.watts(w)` → `trainer.setTargetPower(w)` when it changes.
    - `.sprint` → `trainer.setSprintLoad(saved ?? default)`. The default is `.fraction(0.5)` for resistance and `.grade(8)` for simulation.
  - **Events:**
    - `dropped` → a failure haptic.
    - `stepChanged` → a step haptic.
    - `readinessReading(bpm)` → compute the baseline from `profiles.intervalRecords` at the session's warm-up watts. If `isHigh`, set `readinessPrompt` and play a haptic.
    - Clear the prompt when it's answered, or when bout 1 ends (stored as `readinessAnswer = "none"`).
    - `tooEasy` → `tooEasyVisible` until the next work step starts.
  - **Rating:** saves the record, then sets `intervalProgress[w] = progress.after(record)` with the anchor watts stored. Store `sprintFraction`/`sprintGrade` from the last sprint load.
  - **Health metadata:**
    - `FlasWorkout`, `FlasWorkoutVersion` and `FlasWorkoutLevel` always.
    - `FlasEasy` = 1 when the session was easy.
  - **Ending:**
    - Ended before the first work step → no record or progress change. The Health workout is still saved, as `RampEngine` does on a warm-up stop.
    - The trainer is released at the end, as in the ramp.

- [ ] **Step 2: Build and run an unattended simulator ride**
  - Run: `xcodegen generate`, then the app build.
  - Then launch on simulator 643BCE5A-BE67-480C-9A98-A100F35BAE93 with `-FlasAutoWorkout fourByFour -FlasSpeed 60 -FlasSimCapacity 280`.
  - Terminate the app afterwards.
  - Expected:
    - The log shows step changes.
    - It shows drops if the 80% target (with a ramp anchor of 281 from the earlier simulator test: 225 W) exceeds what the simulated rider can hold. Otherwise it shows none.
    - The ride finishes and a record is saved.

- [ ] **Step 3: Commit**
  - Message: `feat(watch): interval engine with readiness and progression`

### Task 6: Screens

**Files:**
- Create: `FlasWatch/Screens/IntervalViews.swift`, containing:
  - `WorkoutListView`
  - `WorkoutDetailView` (steps in short, anchor line, level picker for 4×4 and REHIT, easy switch, `TrainerLine`, Start through `SafetyGate` unless easy, "who it's for")
  - `IntervalView` (routes between screens)
  - `IntervalScreen`
  - `SprintScreen`
  - `ReadinessPromptView`
  - `EffortPickerView` (Crown 6–20 with Borg labels, plus Skip)
  - `IntervalSummaryView`
- Modify:
  - `FlasWatch/Screens/StartView.swift`: a "WORKOUT" `OptionRow` under "TEST", showing "4×4 · 3 days ago" or "Intervals".
  - `FlasWatch/App/RootView.swift`: route `intervals.summary` → summary, then `stage == .rating` → the effort picker, then `stage != .idle` → `IntervalView`. All of this comes before the ramp routes. Add the demo screens.
  - `FlasWatch/Screens/DemoData.swift`: add demo data.
  - `README.md`: add the demo names and `-FlasAutoWorkout`.

**Interfaces:** consumes the `IntervalEngine` API from Task 5.

- [ ] **Step 1: Build the views**
  - **Crown:** the Crown drives `engine.nudge` with `.digitalCrownRotation`, accumulating detents to ±1. A "+2" overlay fades after 1.5 s.
  - **Wording:** descriptions and "who it's for" lines come from the report's top-5 table.
  - **Demo screens:** workoutlist, workout, interval, sprint, readiness, effort and intervalsummary.

- [ ] **Step 2: Build, then screenshot each demo screen**
  - Combine the shots into rows, as before.
  - Terminate the app after the screenshots.

- [ ] **Step 3: Run an unattended ride of each workout in the simulator**
  - Run `-FlasAutoWorkout` for each of the 5 workouts at `-FlasSpeed 60`.
  - Expected: each finishes and saves a record. REHIT logs two sprint loads.

- [ ] **Step 4: Commit**
  - Message: `feat(watch): interval workout screens`
