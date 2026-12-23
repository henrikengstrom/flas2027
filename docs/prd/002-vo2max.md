# PRD 002: VO2 max

## Why

The rider wants to raise their VO2 max over time with methods that hold up scientifically, not with a flattering number. The research behind this PRD is in `reports/VO2 max improvement for Flås.md`, with the formula check in `research_notes/VO2 max formula verification/equations.md`. Its main points:

- Long intervals near VO2 max raise it. Zone 2 is the base, not the main stimulus.
- A realistic gain over 35 is about 2–3 ml/kg/min over 8–12 weeks. That is about the size of the error in heart-rate-based estimates.
- Peak power from a ramp to exhaustion repeats within about 1%. That makes it the most precise way Flås can measure change.

## The seven features, in build order

1. **Ramp test:** peak watts, max HR and estimated VO2 max. *(This PRD, phase 1.)*
2. **Safety check** before anything maximal. *(This PRD, phase 1.)*
3. **Interval workouts** (4×4, 4×8, 5×5, 30/15). They are driven by watts; heart rate is recorded as the outcome.
4. **VO2 max card:** change from fitness kept apart from change from weight, plus a noise floor.
5. **Weekly plan:** Zone 2 base plus one or two interval days, in 8–12 week blocks.
6. **Passive trend:** watts at Zone 2 heart rate across rides.
7. **Zone 2 recalibration** from the ramp's measured max HR, plus a chest strap option.

Features 3–7 get their own design pass once phase 1 runs on the watch.

## Approaches considered for phase 1

- **A. A power-program engine beside the Zone 2 engine, sharing one Health workout recorder** *(chosen).* The HealthKit workout plumbing moves out of `SessionEngine` into `WorkoutRecorder`. A new `RampEngine` uses it. Intervals (feature 3) are also a schedule of target watts, so they reuse the ramp's engine.
- **B. Build the ramp into `ZoneSession` as a mode.** `ZoneSession` is a heart-rate controller with energy accounting; a ramp shares neither. Rejected.
- **C. A separate ramp engine with its own copy of the HealthKit code.** Intervals would need a third copy. Rejected.

## Phase 1 design

### Formula (verified against the original paper)

Storer, Davis & Caiozzo 1990, *Med Sci Sports Exerc* 22:704–712 (PMID 2233211). The coefficients are confirmed in the paper's abstract.

- Men: VO2 max (ml/min) = 10.51·W + 6.35·kg − 10.49·age + 519.3 (R 0.939, SEE 212 ml/min)
- Women: VO2 max (ml/min) = 9.39·W + 7.7·kg − 5.88·age + 136.7 (R 0.932, SEE 147 ml/min)
- It was built from 231 healthy adults aged 20–70.
- It is only valid on its own protocol, a ramp of **15 W per minute**, so Flås uses exactly that. A faster ramp raises peak watts and inflates the estimate.
- **Cross-check:** FRIEND (Kokkinos et al. 2018, *Eur J Prev Cardiol*), in ml/kg/min.
  - Men: 1.76·(W·6.12/kg) + 3.5
  - Women: 1.65·(W·6.12/kg) + 3.5
  - If the two estimates differ by more than 10%, the result is marked uncertain.
- **Shown range:** ±2 SEE, divided by body mass.
- **Outside 20–70 years:** the result is labelled as outside the ages the formula was built on.
- **Not used:** ACSM's equation. It over-estimates by 15–24% at peak power.

### Ramp protocol, version 1 (never changed silently)

- **Warm-up:** 5 minutes at the start load.
- **Ramp:** +15 W per minute from the start load. The target rises 1 W every 4 seconds, so the load is smooth.
- **End:** the rider taps Stop, or cadence stays under 60 rpm for 5 seconds.
- **Peak watts:** the ramp target at the last second the rider still held 60 rpm or more, or at the moment they tapped Stop.
- **Cool-down:** 5 minutes at the start load, then the test ends.
- **Start load:** expected peak − 150 W, so the ramp itself lasts about 10 minutes, rounded down to 10 W, with a minimum of 50 W.
  - Expected peak is the last test's peak.
  - If there was no earlier test: FTP / 0.75 if FTP is known, otherwise 2.5 W/kg (men) or 2.0 W/kg (women).
- **Max HR:** the highest heart rate from the ramp start to 2 minutes into the cool-down.

### Safety check (rider chose: advise, never lock)

- **When:** asked before the first ramp test, and editable under Settings → Health check.
- **Questions:**
  1. Heart, metabolic or kidney disease.
  2. Chest pain, fainting or unusual breathlessness on exertion.
  3. Heart-rate medication. This writes the profile's `onHRMedication`.
- **A yes to 1 or 2:** an advice page explains why to see a doctor first. The rider can continue only after confirming "I've been cleared". "Not now" goes back.
- **Medication:** the ramp still gives peak watts and VO2 max, because power-based estimates are barely affected. Its max HR is not offered as the rider's max, and the result says why.

### Results

- **Shown:** VO2 max ± range (ml/kg/min), absolute VO2 max (L/min), peak watts, W/kg and max HR. It is labelled "Cycling VO2 max (estimate)" to keep it apart from Apple's Cardio Fitness.
- **Stored on the watch:** with the formula and protocol version.
- **Health workout:** saved as a cycling workout, as for every ride.
- **VO2 max in Health:** written only if "Save VO2 max to Health" is on (off by default). The sample is tagged `HKVO2MaxTestType.maxExercise`, with Flås metadata for the formula, protocol and peak watts.
- **Max HR offer:** if the ramp's max HR is above the profile's max HR and the rider isn't on medication, the result offers "Use as your max HR".

## Rulings made for the builder

- Peak watts is the ramp target at exhaustion, not the best 60-second average. A 60-second average sits about 7 W lower on a 15 W/min ramp. Storer's exact definition could not be read (the paper is paywalled), and "power attained at the end of a ramp" is the usual meaning. If this is wrong, estimates read about 1 ml/kg/min high, the same on every test, so trends are unaffected.
- No FTP is derived from the ramp. The common 75% rule comes from 20 W/min ramps. Intervals (feature 3) will use a percentage of peak watts instead.
- FRIEND percentiles are left out until the table is checked against the paper.

## Not in phase 1

Interval workouts, the VO2 max card and trend, the weekly plan, the passive trend, chest straps.
