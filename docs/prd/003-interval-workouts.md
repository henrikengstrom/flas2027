# PRD 003: Interval workouts

## Why

The rider wants to raise VO2 max, and research shows there isn't one best interval format. Riders differ in fitness, in time and in what they will keep doing. So Flås offers the five formats with the best evidence and lets the rider choose. This is feature 3 of PRD 002 (`docs/prd/002-vo2max.md`).

The evidence is in `reports/VO2 max interval programs.md`, with notes in `research_notes/VO2 max interval programs/`. The points that shape this design:

- Every format raises VO2 max. Head to head, the margins are small and come from small trials.
- Holding a fixed power under-doses the workout. When riders set their own pace, they spent 2.7–5.7× more time near VO2 max (Appelhans 2025). So the target watts are only a starting point, and the rider's effort steers them: a nudge on the Crown, and an adjustment after each session.
- Heart rate lags too much to control watts within a bout. In 30-second formats it stays high through the recoveries too.
- All-out sprints cannot run in ERG mode. They need a fixed resistance.

## What the rider chose

- **All five programs:** Norwegian 4×4, Seiler 4×8, Rønnestad 30/15, 5×5 with surges, and REHIT sprints.
- **Option A, single workouts:** the rider picks a workout on any day they like. Flås remembers each workout's level and intensity, and adjusts them after every session. There's no schedule and no multi-week block; the weekly plan is feature 5, later.
- **The design and the ±5% nudge on the Digital Crown,** as summarised before this doc.

## Goals

- Five workouts, started from the Start screen. Each one's watts are set from the rider's numbers.
- Watts follow the rider's effort, not the other way round. The Crown nudges during the ride, and the next session moves up or down after a single how-hard-was-it answer.
- One workout engine in FlasCore that runs any workout written as steps, so a sixth workout is data, not code.
- Sprints in resistance mode over FTMS.
- Each session is saved as a Health cycling workout, and kept on the watch.
- The same health check before hard sessions as the ramp test.

## Non-goals

- A weekly plan or multi-week programs (feature 5).
- A workout editor or custom workouts.
- Heart-rate control of watts during a bout. Heart rate only advises: the readiness check and the "too easy" prompt below. The rider makes the change.
- Predicting VO2 max gains for the rider.
- A return-after-illness check. The research describes one (IOC 2022). The easy run-through (below) is the first step towards it, but the full flow is a later feature.

## Anti-goals (failure even if it works)

- Locking the rider out. As with the ramp test, Flås advises and never blocks.
- A workout the rider can't finish because the trainer holds watts they can no longer turn. When cadence collapses, Flås must back off, not spiral.
- Hiding where the watts came from. The rider always sees what their targets are based on: ramp test, FTP or an estimate.

## Approaches considered

- **A. Workouts as data, plus one engine** *(chosen).* A workout is a list of steps, each with a duration, a kind (warm-up, work, recovery, sprint, cool-down) and a target (a share of the anchor watts, or a resistance). One tested `IntervalSession` in FlasCore runs any list. The watch gets one `IntervalEngine`, shaped like `RampEngine` and sharing `WorkoutRecorder`.
- **B. One state machine per workout.** That means five copies of the timing, nudge and failure logic. Rejected.
- **C. A general workout editor.** Not asked for, and much larger. Rejected.

## Design

### Anchor watts (P15)

Every target is a share of **P15**, the peak watts of a 15 W/min ramp. The anchor comes from, in order:

1. The last ramp test's peak watts. This is the target at exhaustion; see PRD 002's ruling.
2. Otherwise **FTP / 0.70**. The research puts FTP at about 0.70 × P15 (spread about 0.63–0.78).
3. Otherwise the ramp's expected peak from body mass: 2.5 W/kg for men, 2.0 W/kg for women.

The workout screen names the source, for example "From your ramp test, 14 Dec", "From your FTP" or "Estimated: do a ramp test for better targets".

**When the anchor changes** (a new ramp test, an FTP edit, or a first measured number replacing the estimate), every workout's offset resets to 0. *(My call.)* The new anchor already measures the rider's current fitness, so carrying the old offset would count progress twice or keep correcting an estimate that's gone. `IntervalProgress` stores the anchor watts it was tuned against so the engine can tell. Levels are kept: they track how much volume the rider tolerates, not watts.

The ramp test's own start load stays on FTP / 0.75. Ramp protocol v1 is never changed silently, and that figure only places the start of the ramp.

### The five workouts (version 1)

Percentages are of P15, and watts are rounded to the nearest 5 W. "Easy" means 40% of P15 unless stated.

| # | Workout | Warm-up | Main set | Cool-down | Time |
|---|---|---|---|---|---|
| 1 | **4×4 Norwegian** | 10 min: 5 min at 45%, 5 min at 60% | 4 × 4 min at **80%**, 3 min easy between | 5 min at 35% | ~40 min |
| 2 | **4×8 Seiler** | 15 min: 10 min at 45%, 5 min at 60% | 4 × 8 min at **73%**, 2 min easy between | 5 min at 35% | ~55 min |
| 3 | **30/15 Rønnestad** | 15 min: 10 min at 45%, 5 min at 60% | 3 sets of 13 × (30 s at **85%**, 15 s at **42%**), 3 min easy between sets | 5 min at 35% | ~50 min |
| 4 | **5×5 with surges** | 15 min: 10 min at 45%, 5 min at 60% | 5 × 5 min at **71%**, with 30 s surges at **92%** starting at 0:00, 1:30 and 3:00 of each bout; 2.5 min at 35% between | 5 min at 35% | ~55 min |
| 5 | **REHIT sprints** | 3 min at 30% | 2 sprints, all-out in resistance mode, with 3 min at 30% between | 3 min at 30% | ~10 min |

**Levels:**

- **4×4** has three levels: 1 = 3 × 3 min, 2 = 4 × 3 min, 3 = 4 × 4 min.
  - A rider with no ramp test and no FTP starts at level 1. Everyone else starts at level 3.
  - The rider can change level on the workout's screen.
  - A completed session with effort 17 or lower moves the rider up a level.
- **REHIT** has three levels: sprints of 10 s, 15 s and 20 s. This follows the build-up over weeks 1–3 of the studies. Two completed sessions at a level move the rider up one.
- **The other three** have a single level.

The workouts are versioned (`IntervalCatalog.version = 1`), like the ramp protocol. Changing a number means a new version, recorded with every session.

### Steering the watts

**Intensity offset.** Each workout has its own offset in percentage points of P15. It starts at 0 and stays within −20 to +20. The offset applies to work and surge steps only. Warm-up, recovery and cool-down targets are left alone.

**During a ride:**

- **The Crown** moves the offset in 1-point steps, up to ±5 points. *(My call.)* The nudge is its own counter, added on top of the session's starting offset and any drops. It can't undo a drop entirely. That's about ±5% of the work target for a typical rider. The change applies from the current second to every remaining work step.
- **When the rider fails to hold a bout,** the trainer backs off. Failing means cadence under 60 rpm for 5 seconds during a work or surge step. Flås then:
  - lowers the offset by 5 points, for the rest of this bout and the bouts after it;
  - gives a haptic warning;
  - carries on.

  After 3 drops in one session, the drops stop. The rider can still end the session.
- **No failure check during sprints or in recoveries.**
- **Targets are sent 2 seconds early,** at each change from one ERG step to another. *(My call.)* The lead doesn't apply when a sprint ends, because that would cut the sprint short. This covers ERG lag, which Wahoo puts at 3–5 s on high-end trainers.

**After the ride**, one question: "How hard was it?" The rider picks 6–20 on the Borg scale with the Crown. Each number shows its word label ("hard" is 15, "very hard" is 17). The rider can skip the question.

**Next session** (Odden 2024's rule, from a trial). *(My calls on how the rules combine.)*

- **Completed** means every work step was ridden to the end.
- **The carried offset:** the next session starts at the offset in effect when this one ended, including Crown nudges and drops. This applies to completed sessions and to sessions ended early after at least half the work time.
- **Ended early before half the work time:** the offset and level don't change.
- **The +2 rule:** if a completed session had no drops and effort was rated 15 or lower, the next session adds **+2 points**.
- **Levels:** a completed session with no drops counts toward a level-up (4×4: effort 17 or lower; REHIT: any rating, or none).
- **One step up at a time:** when a session earns a level-up, it doesn't also earn the +2. The rider gets more volume or more watts, never both at once.
- **No answer to the effort question:** only the carried offset applies, and the session doesn't count toward a 4×4 level-up. It still counts for REHIT.

**Easy run-through.** A switch on each workout's screen runs every target at 65% of normal. This fits the IOC 2022 "challenge session" at 60–70%, and it's how the rider can try a workout while coming back from illness. An easy session never changes the offset or the level. Its Health workout and stored record are marked "easy".

On REHIT, the easy run-through replaces each sprint with ERG at 65% of P15 for the sprint's length, so no maximal effort happens without the health check. *(My call.)*

### Today's form (rider asked for both)

Both features advise; neither changes watts on its own. Both are off when the profile says the rider is on heart-rate medication, because heart rate then doesn't track effort.

**1. Readiness check in the warm-up.** At a fixed workload, heart rate is a fair day-to-day signal. Buchheit 2014 (*Front Physiol* 5:73, PMC3936188) gives the basis:
- Its day-to-day noise is about 3% (Table 1).
- A rise of more than 4% preceded sickness the next day in athletes at altitude, though the paper says this needs confirming.
- A higher heart rate "doesn't necessarily indicate decreased performance capacity". So Flås asks; it doesn't decide.

The rules:
- **Measurement:** the average heart rate over the 60 seconds that end 30 seconds before the warm-up's 60% step ends. That step lasts 5 minutes, so the window runs from 3:30 to 4:30, after the 3–4 minutes Buchheit says heart rate needs to settle. Ending 30 seconds early leaves time to ask before the first bout.
  - The reading counts only if heart rate was present for at least 45 of those 60 seconds and cadence stayed at 60 rpm or more.
- **Which workouts:** 4×4, 4×8, 30/15 and 5×5. REHIT's warm-up is too short and too easy.
- **Baseline:** the median of the last 5 readings for the same workout, taken at the same warm-up watts (within 5 W). Easy run-throughs don't count. The check stays silent until there are 3 readings.
  - When the anchor changes, the warm-up watts change, so the baseline starts again.
- **Flag:** today's reading is at least **5% above baseline**. That's above Buchheit's 4% sickness signal and about 1.5× the noise of comparing one reading with a 3–5-reading median. *(My call on the exact number.)*
- **What the rider sees:** a haptic, then "Heart rate is high today: 152 vs your usual 143", with three choices:
  - **Ride 5 lower:** the offset drops 5 points for this session only, so it isn't carried into the next session either. The drop doesn't count as a failed bout.
  - **Switch to easy:** the rest of the session runs as an easy run-through.
  - **Ride as planned.**

  The question stays on screen until the rider answers or the first bout ends. A choice applies from the moment it's made. With no answer, the workout carries on as planned. The answer is stored with the session.
- **Lower than usual is not flagged.** Buchheit reads it as fitness improving.

**2. "Too easy" prompt.** For 4×4 and 4×8 only, where a bout is long enough for heart rate to mean something:
- **When it fires,** at the end of a work bout that isn't the last:
  - the average heart rate over the bout's last 60 seconds was **under 88% of max HR** (from the report: 4×4 aims for 90–95% by minute 3);
  - there were no low-cadence seconds in the bout;
  - the Crown nudge isn't already at +5.
- **What happens:** a light haptic, and during the recovery the screen shows "Felt easy? Turn the Crown up."
  - At most twice per session.
  - Nothing changes unless the rider turns the Crown.
- **Max HR:** the profile's max HR. Without one there's no prompt.

### Sprints in resistance mode

ERG can't do an all-out sprint, so a sprint step tells the trainer to hold a resistance instead:

- **At connect,** Flås reads the Fitness Machine Feature characteristic (0x2ACC).
  - If it reports resistance target setting, Flås reads Supported Resistance Level Range (0x2AD6) and uses **Set Target Resistance Level (0x04)**.
  - If it doesn't, Flås falls back to **Set Indoor Bike Simulation Parameters (0x11)** with a steep grade.
  - If neither works, REHIT is shown but can't be started, with a line saying the trainer doesn't support it.
- **The default sprint resistance is 50% of the supported range,** or an 8% grade in simulation. The KICKR BIKE SHIFT's virtual gears also change how heavy that feels, so the number is a starting point.
- **During a sprint, the Crown changes the resistance** in 5% steps of the range, or 1% grade steps. The setting is remembered for the next REHIT session.
- **Calibration on the real bike is expected.** The lab protocols used 5% of body mass on a friction bike; matching that on the KICKR is unknown until tried.
- **When the sprint ends,** Flås sends ERG targets again for the 30% easy riding.
- **Recorded per sprint:** peak and mean power.

### Before a workout

- **Health check:** workouts 1–5 go through the same `SafetyGate` as the ramp test (ask, advise, go), and share its stored answers.
- **Easy run-throughs skip the gate.**
- **The trainer must be connected** before Start can be tapped, as for the ramp test.

### Screens

1. **Start screen:** a new "WORKOUT" row under "TEST". It shows the last workout done, for example "4×4 · 3 days ago", or "Intervals" if there is none.
2. **Workout list:** the five workouts, each with its name, a one-line description ("4 hard 4-minute efforts"), its length and when it was last done.
3. **Workout screen:**
   - the steps in short ("4 × 4 min at 245 W, 3 min easy");
   - the anchor source line;
   - the level (4×4 and REHIT only);
   - the easy run-through switch;
   - the trainer line, as on the ramp intro;
   - Start;
   - a short "who it's for" line from the report.
4. **Riding:**
   - **The step line:** "Bout 2 of 4 · work", "Set 2 · 7 of 13", "Sprint 1 of 2" or "Recover".
   - **Main number:** the target watts. During a sprint it shows "ALL OUT" and the resistance level instead.
   - **Time left in the step.**
   - **Live readings:** power, rpm and heart rate.
   - **What's next,** for example "Next: 3 min easy".
   - **The Crown** nudges the target. The offset shows briefly as "+2".
   - **A haptic** at every step change, and a different one at a drop.
   - **End**, with a confirmation.
5. **After:**
   - **First, the effort question.**
   - **Then a summary:**
     - each bout's target and actual average power, and whether it was held;
     - time and max heart rate;
     - minutes at or above 90% of max HR, for the long formats only, labelled as a rough guide;
     - next session's work target, for example "Next time: 250 W".

### Data

- **`IntervalRecord` (Codable), one per session:**
  - workout id, catalog version, level and date;
  - easy flag, and anchor watts with their source;
  - starting and ending offset, and the number of drops;
  - per-bout target average, actual average and held flag;
  - per-sprint peak and mean watts, and the sprint resistance;
  - the warm-up readiness reading (bpm), its baseline, and the rider's answer if the check fired;
  - how many "too easy" prompts were shown;
  - effort answer (optional), max HR, and seconds at or above 90% of max HR;
  - whether it ended early.

  Stored in `ProfileStore` under "intervalRecords".
- **`IntervalProgress` (Codable), per workout:** offset, level, completed count at this level, and sprint resistance. Stored under "intervalProgress".
- **Health:** an indoor cycling workout, collected the way the ramp test collects it. Metadata: `FlasWorkout` (the workout id), `FlasWorkoutVersion`, `FlasWorkoutLevel`, and `FlasEasy` when set.
- **New stored fields are Optionals,** so older data still decodes.

### Simulator support

- **`SimulatedTrainer`** gets resistance mode: power = resistance fraction × capacity × (cadence / 90). Cadence in a sprint follows a simple fade.
- **Launch arguments:**
  - `-FlasAutoWorkout <id>` runs a workout unattended, like `-FlasAutoRamp`;
  - `-FlasSpeed` still speeds up the clock.
- **Demo screens:** workoutlist, workout, interval, sprint, effort and intervalsummary.

## Left to the builder

- The exact Swift names and file layout, within the shape above.
- The wording of the workout descriptions and "who it's for" lines. Draw them from the report's top-5 table.
- Haptic types.
- How the effort picker looks, as long as it is a Crown-driven 6–20 with word labels.

## Open until tried on the real bike

- The sprint resistance default, and whether the KICKR BIKE SHIFT reports resistance target support.
- Whether 2 seconds of lead is right for the KICKR's ERG response.
