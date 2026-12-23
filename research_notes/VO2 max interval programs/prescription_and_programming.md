# VO2 max interval programs for an ERG smart-trainer app: converting test results to watts, prescription method, programming, populations and safety, return after illness, and what existing products do

Scope: this file goes deeper than `../VO2 max improvement for Flås/` (hiit_protocols.md, intensity_distribution.md, prior_art_technical.md, trainability_individual.md, measurement_estimation.md), so it does not repeat their protocol summaries. It also fills several gaps those notes listed:
- Rønnestad 2015 VO2max figures
- Rognmo 2012 primary numbers
- ramp-rate effects on peak power
- products whose features were not documented earlier

Research date: 2026-12-23. Tags used throughout:
- [research]: peer-reviewed
- [consensus]: consensus statement or guideline
- [vendor]: official product documentation
- [coaching/forum]: not peer-reviewed

The app's own test is: 5 min warm-up, then +1 W every 4 s (= 15 W/min) until cadence fails, storing peak power. In this file, "P15" means that peak power.

---

## 1. Converting ramp-test peak power to MAP, FTP and interval watts

### Takeaway
Ramp peak power depends on the protocol: the steeper the ramp, the higher the peak. In the one study that compared 15 and 25 W/min ramps directly, a 15 W/min ramp gave about 9% less peak power than 25 W/min (310 vs 340 W, Iannetta 2020). The gap fits the critical-power model of ramp exercise: peak ≈ CP + √(2·W′·slope).

The steady power used in VO2 max sessions is a fairly stable fraction of a 40-min or FTP-type anchor:
- 4×4: about 117% of 40-min power
- 4×8: about 106%
- 4×16: about 95%

Combined with published PO40/Wmax ratios, this puts the app's targets at roughly:
- 4×4 min: about 78–85% of P15
- 4×8 min: about 70–77% of P15
- 30/15 "on": about 80–90% of P15 (self-paced riders often go higher)

A fixed %-of-ramp-peak rule is physiologically imprecise. The additive W′ term means FTP/P15 varies widely between people (about 0.6–0.78). The app therefore needs a calibration and adjustment loop (Sections 2 and 3).

### Cited Findings
**Ramp slope changes peak power; VO2max does not change**
- **Iannetta et al. 2020.** 11 recreationally trained people did ramps at 5, 10, 15, 25 and 30 W/min. Peak power was 262 ± 55, 291 ± 59, **310 ± 63 (15 W/min)**, **340 ± 66 (25 W/min)** and 353 ± 69 W, all different from each other (P < 0.05). Peak VO2 did not differ across ramps. Time to exhaustion at 15 W/min was 1,046 ± 264 s (about 17 min), vs 697 ± 166 s at 25 W/min. CP and W′ from the ramp model were 201 ± 46 W and 20.7 ± 1.9 kJ. Peak power was the power at the moment of exhaustion. [research] — [PMC7509256](https://pmc.ncbi.nlm.nih.gov/articles/PMC7509256/)
- **Iannetta 2020, verification bouts.** At 110% of the 25 W/min peak, riders lasted only 81 ± 15 s, too short to confirm VO2max. Bouts at 110% of the 15 W/min peak lasted 103 ± 15 s, and 110% of the 10 W/min peak (about 94% of the 25 W/min peak) lasted >2 min. The authors suggest that, after fast ramps, intensities up to about 100% of the 25 W/min peak can be held long enough to reach VO2max. [research] — [PMC7509256](https://pmc.ncbi.nlm.nih.gov/articles/PMC7509256/)
- **Adami et al. 2013.** 16 men did ramps with 25 W steps lasting 15, 30, 60, 90, 120 or 180 s. Peak power was "significantly lower the longer the step duration", while VO2max was the same in all tests. Morton's CP-based model fitted well (CP 198 ± 37 W, anaerobic capacity 16.8 ± 5.7 kJ). The authors conclude that peak power is protocol-dependent, but "the difference between [peak power] and CP is a constant". [research] — [PubMed 23949790](https://pubmed.ncbi.nlm.nih.gov/23949790/)
- **Morton 2011.** Explains why steeper ramps give higher peak power using the critical power concept. [research] — [PubMed 21170793](https://pubmed.ncbi.nlm.nih.gov/21170793/). The formula Ppeak = CP + √(2·W′·S), with S in W/s, is from my recall of that paper; the abstract does not state it. It reproduces Iannetta's means closely (see Inferences).
- **Bentley, Newell & Bishop 2007 (review).** "Peak power output is reduced in incremental exercise tests that have stages of longer duration". Thresholds can also shift with protocol. This "may change the validity of using these results for predicting performance, and prescribing or monitoring training". [research] — [PubMed 17595153](https://pubmed.ncbi.nlm.nih.gov/17595153/)
- **Jamnick et al. 2020 (review).** Prescribing intensity as a fixed percentage of maximal anchors (VO2max, HRmax, Wmax/MAP from a graded exercise test) "has little merit for eliciting distinct or domain-specific homeostatic perturbations". The authors favour submaximal anchors (CP, MLSS, VT2/RCP, LT2). [research] — [PubMed 32729096](https://pubmed.ncbi.nlm.nih.gov/32729096/)

**How study "MAP/Wmax" is defined**
- **Odden et al. 2024 (Rønnestad group).** The incremental test added 25 W each minute to exhaustion (cadence <60 rpm). Wmax was the mean power over the last minute. Well-trained cyclists:
  - Wmax 5.8 W/kg
  - PO15min 4.2 W/kg, which is about 72% of Wmax
  - PO40min 3.8 W/kg, which is about 65.5% of Wmax
  [research] — [PMC11534653](https://pmc.ncbi.nlm.nih.gov/articles/PMC11534653)
- **Karsten et al. 2020.** 17 trained cyclists. The ramp test was a 20 W/min step test from 100 W; MAP was 350 ± 56 W. FTP (95% of 20-min power) was 249 ± 44 W, about **71% of MAP**, and CP was 256 ± 50 W, about 73%. CP and FTP were strongly correlated (r = 0.97), but the limits of agreement were −19 to +33 W. [research] — [PMC7862708](https://pmc.ncbi.nlm.nih.gov/articles/PMC7862708/)
- **Gough et al. 2025 (preprint).** FTP20 was reliable (r = 0.94). But time to exhaustion at 95% of FTP20 was 42 ± 17 min, not 60 min. The FTP construct overestimates 1-hour power in many riders. [research, preprint] — [Europe PMC record](https://europepmc.org/search?query=%22Reliability%20and%20Construct%20Validity%20of%20the%20Functional%20Threshold%20Power%20Test%20in%20Recreational%20Cyclists%22)
- **Commercial conversions.** TrainerRoad sets FTP = 75% of best 1-min power in its ramp. Zwift's ramp (100 W, +20 W/min) is widely reported to use the same 75%, but this is not on an official Zwift page. SYSTM says MAP (5-min power) "can't be lower than 115% of your FTP" when fresh. [vendor; Zwift factor coaching/forum] — [TrainerRoad blog](https://www.trainerroad.com/blog/new-ramp-test-makes-ftp-testing-more-efficient-and-less-stressful); [Zwift Insider](https://zwiftinsider.com/?p=43816); [Wahoo 4DP blog](https://en-jp.wahoofitness.com/blog/going-beyond-threshold-power-the-SYSTM-4dp-profile/)

**Interval power as a fraction of anchors**
- **Seiler & Sylta 2017.** 63 well-trained male cyclists did more than 1,400 sessions, all "maximal session effort", with 2-min recoveries. Mean power as a share of 40-min time-trial power:
  - 4×16: 95 ± 5%
  - 4×8: 106 ± 5%
  - 4×4: 117 ± 6%

  Peak HR per bout averaged 89%, 91% and 94% of HRpeak. Lactate was 4.7, 9.2 and 12.7 mmol/L. 61% of 4×4 sessions reached RPE 19–20, vs 8% of 4×16 sessions. [research] — [PubMed 28051345](https://pubmed.ncbi.nlm.nih.gov/28051345/)
- **Odden 2024, prescribed (not self-paced) 5×8 min.**
  - 30 s at 118% / 15 s at 60% of PO40min, or 60 s at 110% / 90%, or constant 100%
  - Recovery 3 min at 35% PO40min

  Converted with the same paper's PO40/Wmax (0.655): 30/15 "on" ≈ 77% Wmax, constant ≈ 66% Wmax. Even so, mean %VO2max in the bouts ranged from about 74% to 91%. [research] — [PMC11534653](https://pmc.ncbi.nlm.nih.gov/articles/PMC11534653)
- **Almquist et al. 2020.** Elite cyclists, effort-matched sessions with a 2:1 work:recovery ratio. 30-s short intervals were ridden at 14 ± 3% higher mean power than 5-min long intervals (421 ± 27 vs 371 ± 22 W). Short intervals also gave more time above 90% VO2max and above 90% HRpeak, at similar RPE. [research] — [PubMed 32267032](https://pubmed.ncbi.nlm.nih.gov/32267032/)
- **Astorino et al. 2025 (pooled from 7 studies, N = 104 active adults).** Cycling HIIT with 30–60 s bouts at **70–85% Wmax** and 10–75 s recoveries. Peak HR reached 90.7 ± 6.2% HRmax. Mean HR and VO2 were the same in work and recovery phases. [research] — [PMC12294763](https://pmc.ncbi.nlm.nih.gov/articles/PMC12294763/)
- **Commercial and coaching ranges.**
  - TrainerRoad VO2 max zone: 106–120% FTP, 3–5 min efforts. [vendor] — [TrainerRoad VO2 max page](https://www.trainerroad.com/vo2-max)
  - Garmin Z5 "VO2 Max": 106–120% of threshold power. [vendor] — [Garmin zones blog](https://www.garmin.com/en-GB/blog/cycling-training-zones-guide/)
  - SYSTM example: "90% of MAP (105–130% of FTP)". [vendor] — [Wahoo support](https://support.wahoofitness.com/hc/en-us/articles/7671514838674)

### Inferences
**1. Morton model check (my calculation).** With Iannetta's CP 201 W and W′ 20.7 kJ, the model predicts:
- 15 W/min (0.25 W/s): 201 + √(2·20,700·0.25) ≈ 303 W (observed 310)
- 25 W/min: ≈ 332 W (observed 340)
- 5 W/min: ≈ 260 W (observed 262)

So the model is usable to convert between ramp rates.

**2. Converting P15 to a 25 W/min "study Wmax".**
- Empirically, P25 ≈ 1.10 × P15 (340/310).
- The model gives P25 − P15 ≈ 0.146·√(2W′), about +20 to +36 W for W′ of 10–30 kJ.
- Studies such as Odden define Wmax as the last-minute mean, which is about 12 W below the instantaneous peak at 25 W/min.

So: **study-style Wmax (25 W/min, 1-min mean) ≈ P15 + 10–25 W ≈ 1.03–1.08 × P15**. Before applying this, the app should check whether its "peak power" is the instantaneous target at failure or a best-60-s average. At 15 W/min, the 60-s mean is about 7.5 W below the final target.

**3. Converting P15 to FTP or CP.** CP ≈ P15 − √(W′/2), which is P15 minus about 70–110 W for W′ of 10–25 kJ.
- That gives FTP/P15 of about 0.63–0.72 for a 300 W rider and 0.72–0.78 for a 400 W rider.
- Because the W′ term is additive, a single ratio flatters weaker riders. Zwift and TrainerRoad's 75% (of 1-min power on a 20 W/min ramp) is at the high end for a typical recreational rider.
- A defensible default is **FTP_est ≈ 0.70 × P15**. Treat it as uncertain by ±5–8 percentage points (W′ varies; Karsten's FTP–CP limits of agreement were about ±25 W).

**4. Suggested starting ERG targets as % of P15.** Derived by combining Seiler & Sylta's %PO40, Odden's PO40/Wmax = 0.655, Wmax ≈ 1.05 × P15, and FTP ≈ 0.70 × P15. These are design heuristics, not trial-validated:

| Session | Work target | Recovery |
|---|---|---|
| 4×4 min | ≈ 80% P15 (range 76–86%; ≈ 115% FTP_est) | 3 min at ≈ 35–45% P15 |
| 4×8 min | ≈ 73% P15 (range 70–77%; ≈ 105% FTP_est) | 2 min |
| 5–6×5 min | ≈ 77% P15 | 2.5 min |
| 30/15 (3 × 13 reps) | on ≈ 82–88% P15 (≈ 118–125% FTP_est); off ≈ 40–45% P15 | 3 min between sets |
| 30/30 | on ≈ 85–90% P15; off ≈ 40–50% P15 | — |

- The 30/30 targets follow Astorino's 70–85% Wmax range and the convention of about 100% vVO2max for 30/30. The latter is coaching literature.
- Sprint intervals (all-out 20–30 s) should not be done in ERG. Use resistance or level mode.

**5. Why calibration is needed.** Per Jamnick, the same %P15 will put some users in the heavy domain and others in the severe domain. The first session of each program should therefore be a calibration session (Section 2), and targets should be re-anchored after each ramp re-test.

### Gaps
- I did not retrieve Adami 2013's per-protocol peak power numbers (paywalled). Iannetta 2020 supplies the 15 vs 25 W/min comparison.
- Morton's formula is quoted from memory. It is consistent with Iannetta's data and with Adami's statement that peak power minus CP is constant, but I did not read it in the primary text.
- I found no study that directly measured FTP/CP as a fraction of a **15 W/min ramp** peak. The 0.63–0.78 range is model-derived.
- I found no RCT that prescribed 4×4 or 4×8 as a fixed %Wmax and reported both achieved %HRmax and %VO2max in recreational (non-athlete) adults.
- Sylta 2016 / Seiler & Sylta 2017 Wmax values were not retrievable (paywalled), so %PO40 → %Wmax relies on Odden's ratio from a different, fitter cohort.

---

## 2. Fixed power vs heart rate vs RPE / self-paced; HR lag; how to adjust within a program

### Takeaway
The strongest cycling RCTs used **"maximal session effort" (isoeffort, self-paced)** prescriptions (Seiler 2013, Sylta 2016, Rønnestad 2015) or **%HRmax** (Helgerud 2007, Generation 100). Fixed-%power prescriptions produce very different internal loads between individuals (Odden 2024: about 74–91% VO2max on the same %PO40).

HR lags in each bout and stays high in recoveries. In 30-s formats, HR overstates the time near VO2max (Fleckenstein 2024), so HR cannot be the controller for short intervals. HR is also a weaker, less repeatable predictor of adaptation than %VO2max.

For ERG, the evidence supports this hybrid:
- set power from the ramp
- check HR and RPE at the end of bouts
- adjust **the next bout or next session**, never within a bout

Odden 2024 gives an explicit, trial-tested adjustment rule: lower power if a bout can't be held; +2 percentage points next session if RPE ≤15 after the final bout.

### Cited Findings
- **Odden 2024 progression and regression rule (prescribed-power trial).**
  - If a participant could not sustain the target, power "was lowered to the highest achievable % of PO40min during the given work interval, as well as during the following work intervals if necessary".
  - If RPE (Borg 6–20) was ≤15 after the fifth work interval, the next session's %PO40min was raised by 2 percentage points.

  [research] — [PMC11534653](https://pmc.ncbi.nlm.nih.gov/articles/PMC11534653)
- **Odden 2024, HR vs VO2.** %HRmax repeatability was ICC 0.31, vs 0.61 for %VO2max, and %HRmax was a weaker predictor of VO2max gains. Each +1 percentage point of mean %VO2max in bouts was associated with +0.25 ml/kg/min of VO2max gain. [research] — [PMC11534653](https://pmc.ncbi.nlm.nih.gov/articles/PMC11534653)
- **Seiler & Sylta 2017 (isoeffort).** All three formats were prescribed as "maximal session effort", but RPE and session RPE rose as accumulated work fell. Only 8% of 4×16 sessions reached RPE 19–20, vs 61% of 4×4. So "maximal effort" is not perceptually equal across formats. [research] — [PubMed 28051345](https://pubmed.ncbi.nlm.nih.gov/28051345/)
- **Sylta et al. 2016 (MSSE).** 63 cyclists (VO2peak 61 ml/kg/min), 24 interval sessions over 12 weeks (2/week) on a high volume of low-intensity training. Three groups: 4×16 → 4×8 → 4×4 ("increasing"), the reverse order, or mixed.
  - All interval sessions were prescribed as maximal session efforts.
  - All groups improved 40-min power, peak power and VO2peak by **5–10%**, with **no difference between groups** and similar rates of non-response.

  So with isoeffort, the order of formats within a block did not matter. [research] — [PubMed 27300278](https://pubmed.ncbi.nlm.nih.gov/27300278/)
- **Seiler & Hetlelid 2005.** Well-trained runners did 6×4 min self-paced. Speed rose slightly from 1- to 2-min rest but not further with 4-min rest. When riders chose their own rest, it averaged 118 ± 23 s. This supports roughly 2-min recoveries for 4-min bouts. [research] — [PubMed 16177614](https://pubmed.ncbi.nlm.nih.gov/16177614/)
- **Fleckenstein et al. 2024.** Highly trained runners, 24×30 s at 100% vVO2max vs 4×3 min at 95% vVO2max.
  - Time >90% VO2max was **lower** in the 30-s session (201 ± 268 vs 328 ± 147 s).
  - Time >90% HRmax was **higher** in the 30-s session (820 ± 249 vs 545 ± 131 s).

  HR overstates the VO2 stimulus of short intervals. [research] — [PMC11743937](https://pmc.ncbi.nlm.nih.gov/articles/PMC11743937/)
- **Astorino et al. 2025.** In 30–60 s cycling HIIT, HR and VO2 lag at bout onset and stay elevated through recovery: mean HR 159 in work vs 160 b/min in recovery. HR therefore cannot distinguish work from rest in short formats. [research] — [PMC12294763](https://pmc.ncbi.nlm.nih.gov/articles/PMC12294763/)
- **Taylor et al. 2019 (clinical HIIT guidelines).** Proposes a framework that combines objective and subjective measures, with a step-by-step process to "calculate, validate, and calibrate HR target zones" and workloads. It notes the limits of HR-only prescription from predicted HRmax. [consensus-style guideline] — [PubMed 30685470](https://pubmed.ncbi.nlm.nih.gov/30685470/). The full-text specifics (exact HR and RPE bands) were not retrieved.
- **Products.**
  - No product I checked officially documents automatically changing the next interval's ERG watts from HR or cadence.
  - TrainerRoad, Zwift and SYSTM offer a manual % intensity control: TrainerRoad's "100%" control, Zwift's ±25% "FTP bias", and SYSTM's +/− per metric.
  - TrainerRoad Adaptive Training changes **which** workout is recommended (Progression Levels 1–10 per zone, post-ride survey), not the workout itself. It treats paused or failed intervals as a signal.
  - Xert's SMART workouts compute targets second by second from a modelled fatigue state (MPA), not from HR.

  [vendor] — [TrainerRoad Adaptive Training](https://www.trainerroad.com/blog/how-to-use-adaptive-training/); [TrainerRoad intensity](https://support.trainerroad.com/hc/trainerroad-support/articles/202026740-how-to-change-workout-intensity); [Zwift workout mode](https://support.zwift.com/en_us/workout-mode-for-cycling-HkhS0S0F.md); [Xert help](https://baronbiosys.zendesk.com/hc/en-us/articles/43764329141133)
- **Zwift's own event copy (coaching).** "once you get over threshold, using a %FTP for workout prescription can get murky, so always adjust as needed." [vendor/coaching] — [Zwift event page](https://www.zwift.com/events/view/4462665)

### Inferences
**Prescription model for the app**
- Power is the actuator, set from P15.
- HR (Apple Watch) and post-bout RPE are the sensors.
- Cadence collapse in ERG is the failure detector.

**Calibration session.** Run the first 4×4 or 4×8 at the default %P15. Then:
- If HR in the last minute of bouts 2–4 stays below about 88% HRmax **and** RPE is ≤15, raise the next session by 2–3 percentage points (Odden-style).
- If cadence collapses or the user stops, drop the **current and remaining bouts** to the highest sustainable level, using steps of about 3–5%.
- If RPE is 19–20 before the last bout, keep or lower the target next time.

**Never adjust watts from HR within a ≤60-s bout.** For long bouts, ignore HR for the first 90–120 s, then use it only as a ceiling guardrail. An example ceiling is a sustained 98–100% HRmax, or HR above the user's ramp-test peak; both are app design choices, not evidence-based thresholds.

**Short formats (30/15, 30/30).** Judge them by RPE and completion, not HR.

**Show a "time ≥90% HRmax" metric as motivation only.** It overstates the VO2 stimulus for short intervals.

**Offer a user-facing % slider**, as TrainerRoad, Zwift and SYSTM do, and log its use to drive the next session's target.

### Gaps
- I found no RCT comparing HR-clamped vs power-clamped vs RPE-clamped interval training on VO2max outcomes in the same population.
- I found no peer-reviewed data on Apple Watch optical HR lag specifically during cycling intervals. The earlier notes have only press reports.
- Taylor 2019's exact HR/RPE calibration steps were not retrieved (paywall).

---

## 3. Programming: frequency, block length, block periodization, combining with Zone 2, progression, deload, time course, detraining

### Takeaway
- **Default block:** 2 interval sessions per week on a low-intensity base, for 8–12 weeks. Sylta 2016 used 24 sessions in 12 weeks with 5–10% gains; Seiler 2013 used 2/week for 7 weeks; Rønnestad 2015 used 2/week for 10 weeks.
- **Format order** within a block appears not to matter when sessions are isoeffort (Sylta 2016).
- **30/15 short intervals** outperformed 4×5 long intervals for VO2max over 10 weeks in trained cyclists: +8.7% vs +2.6% (Rønnestad 2015).
- **"Shock" weeks:** front-loading 5 HIT sessions in one week, then 1/week, beat 2/week in a 4-week study of trained cyclists. One-week SI microcycles also work. These are for trained users and the evidence base is small.
- **Gains:** they appear within 2 weeks and keep rising for about 6–10 weeks for long-interval HIT (earlier notes). Detraining starts within 2–4 weeks.

### Cited Findings
- **Rønnestad, Hansen, Vegge et al. 2015 (SJMSS).** 10 weeks, 2 HIT sessions per week plus low-intensity training, effort-matched. Short intervals (3 × 13 × 30 s / 15 s) vs long intervals (4 × 5 min). VO2max rose **8.7 ± 5.0% vs 2.6 ± 5.2%** (P ≤ 0.05). There were moderate-to-large effects on 30-s, 5-min and 40-min power. *This resolves the conflict flagged in hiit_protocols.md: the primary abstract shows that SI improved VO2max.* [research] — [PubMed 24382021](https://pubmed.ncbi.nlm.nih.gov/24382021/)
- **Rønnestad, Hansen & Ellefsen 2014 (block periodization).** Trained cyclists (VO2max about 62 ml/kg/min).
  - Block group: week 1 had 5 HIT sessions, then 3 weeks of 1 HIT session per week with a focus on low-intensity training. VO2max rose **+4.6 ± 3.7%** and Wmax +2.1 ± 2.8%.
  - Traditional group: 2 HIT sessions per week for 4 weeks. No change.
  - HIT and LIT volumes were similar in both groups.
  [research] — [PubMed 22646668](https://pubmed.ncbi.nlm.nih.gov/22646668/)
- **Rønnestad et al. 2021.** Well-trained cyclists did a 1-week microcycle of 5 SI sessions (5 × 12 × 30/15) vs 5 LI sessions (6 × 5 min). SI gave a larger VO2max gain (difference 5.7%, 95% CI 1.3–10.3). [research] — [PubMed 33735833](https://pubmed.ncbi.nlm.nih.gov/33735833/)
- **Sørensen et al. 2026.** Well-trained female skiers and biathletes did 5 HIT sessions in 6 days (6 × 5 min at RPE 17–18), then 5 days of active recovery. Velocity at VO2max improved 3.6% vs 1.2% with regular training. This shows the shock-block concept in women, with RPE-prescribed intensity. [research] — [PMC13720754](https://pmc.ncbi.nlm.nih.gov/articles/PMC13720754/)
- **Sylta 2016.** 2 HIT per week for 12 weeks gave 5–10% gains in VO2peak, peak power and 40-min power regardless of the order of 4×16, 4×8 and 4×4 formats. [research] — [PubMed 27300278](https://pubmed.ncbi.nlm.nih.gov/27300278/)
- **Hanstock et al. 2020 (same 12-session/4-week HIT cohort).** 14 of 25 cyclists reported upper-respiratory illness during 4 weeks of 3 HIT per week (12 sessions), with no difference between HIT formats. A useful real-world signal that illness interruptions are common during intensive blocks. [research] — [PubMed 31034260](https://pubmed.ncbi.nlm.nih.gov/31034260/)
- Earlier notes cover frequency dose–response (Mølmen 2024: more sessions per week, larger gains), the time course (about +7% at 2 weeks for HIT, continuing through 6–10 weeks; SIT plateaus) and detraining (Coyle 1984: −7% at 12 days; gains in recently trained people lost after >4 weeks). [research] — see `../VO2 max improvement for Flås/hiit_protocols.md` §4 and `trainability_individual.md` §6
- **Odden 2024.** Rotating 3-week blocks with different 8-min bout structures (30/15 → 60/60 → steady) is a trial-tested way to add variety within a 9-week block of about 2.3 sessions per week. [research] — [PMC11534653](https://pmc.ncbi.nlm.nih.gov/articles/PMC11534653)
- **JOIN.** A user recalls JOIN scheduling about one VO2 session every 7–10 days within its adaptive plans. [coaching/forum] — [TrainerRoad forum](https://www.trainerroad.com/forum/t/join-cycling-app/62908?page=77)

### Inferences
**Program library and default progression.** "1/week" is a maintenance or minimum dose; "2/week" is the default; "3/week" only for experienced users and for short blocks.

| Program | Evidence anchor | Suggested block |
|---|---|---|
| A. 4×4 min (3 min recovery) | Helgerud 2007; Gen100 | 2/week × 8 weeks. Progress 4×4 → 5×4 → 4×5 → 5×5, then raise power +2–3%. |
| B. 4×8 min (2 min recovery) | Seiler 2013; Sylta 2016 | 2/week × 7–10 weeks. Progress by adding a 5th bout, then +2% power. |
| C. 30/15 × 13 × 3 (3 min between sets) | Rønnestad 2015, 2020, 2021 | 2/week × 6–10 weeks for regular riders. Progress by sets (2 → 3 → 4) or reps (10 → 13), then power. |
| D. 30/30 or 40/20 | Astorino pooled; coaching | An introductory format for less-fit users. HR guardrail only. |
| E. Sprint intervals (4–6 × 30 s all-out, or REHIIT 2 × 20 s) | Gist / Weston / Metcalfe (earlier notes) | 3/week × 2–6 weeks. Time-limited block, not ERG, not for flagged or at-risk users. |

**Optional shock block** (trained users only): 1 week of 4–5 HIT sessions, then 3 weeks of 1 HIT per week, after a deload. Small trials in trained athletes only.

**Combining with Zone 2.** Keep the other rides easy and count hard sessions over time. Detailed in `intensity_distribution.md` §4.

**Deload, re-test and maintenance.**
- After 3 loading weeks (or after a shock week), schedule a lighter week: 1 short interval session plus easy rides. The 3:1 pattern is coaching convention, not RCT-tested.
- Re-run the ramp at the end of each 6–10-week block to re-anchor watts.
- Maintenance: at least 1 VO2 session per week (Spiering 2021 and Hickson 1985, in the earlier notes).

**Illness disrupts blocks often** (Hanstock: more than half of cyclists in a 4-week block). The app should make "pause and resume" a first-class flow; see Section 5.

### Gaps
- I found no RCT on the optimal number of weeks before switching formats in recreational adults, or on the effect of deload weeks on VO2max.
- Block-periodization evidence is limited to small samples of trained athletes. A systematic review (Mølmen, Øfsteng & Rønnestad) rated study quality as generally low (cited in `intensity_distribution.md`).
- I found no direct trials of 30/15 in untrained or older adults.

---

## 4. Populations (untrained, older, women, clinical) and safety screening / adverse events

### Takeaway
**Event rates.** In supervised cardiac rehabilitation (Rognmo 2012: 4,846 CHD patients, 175,820 hours):
- moderate-intensity exercise: 1 fatal cardiac arrest in 129,456 h
- high-intensity intervals: 2 non-fatal arrests in 46,364 h (1 per 23,182 h)
- no myocardial infarctions

**Clinical reviews.** Quindry et al. 2019 (Am J Cardiol) advise introducing HIIT in coronary patients only after stable, asymptomatic responses to vigorous exercise. They note that adherence "drops dramatically for unsupervised exercise".

**Pre-participation screening.** ACSM 2015 bases screening on three factors: current activity level, known cardiovascular, metabolic or renal disease or its signs and symptoms, and desired intensity. An inactive or symptomatic user who wants vigorous HIIT should be referred for medical clearance.

**Older adults and women.** Both benefit. In Generation 100, women who reported HIT kept their VO2peak over 5 years while those reporting MIT declined.

### Cited Findings
- **Rognmo et al. 2012 (Circulation; primary abstract).** 4,846 coronary heart disease patients in 3 Norwegian cardiac-rehab centres, 175,820 training hours in total; all patients did both types of training.
  - Moderate intensity (129,456 h): 1 fatal cardiac arrest.
  - HIIT (46,364 h): 2 non-fatal cardiac arrests.
  - No myocardial infarctions.
  - Rates: 1/129,456 h vs 1/23,182 h.
  - Conclusion: risk is low after both types in a cardiac-rehab setting.

  *This verifies the figures flagged as secondary in hiit_protocols.md.* [research] — [PubMed 22879367](https://pubmed.ncbi.nlm.nih.gov/22879367/)
- **Quindry, Franklin et al. 2019 (Am J Cardiol, CAD patients).** "Established guidelines for exercise testing and training, when carefully adhered to, reduce the likelihood of triggering a cardiac event." Clinicians should "introduce HIIT as an alternative to MICT only after patients exhibit stable and asymptomatic responses to vigorous exercise training". HIIT adherence "drops dramatically for unsupervised exercise". HIIT's main advantage is short-term performance and vascular function, and "the routine adoption of HIIT should be viewed cautiously". [research/review] — [PubMed 30732854](https://pubmed.ncbi.nlm.nih.gov/30732854/)
- **FITR Heart RCT (Taylor et al. 2020, JAMA Cardiology).** 93 CAD patients, mean age 65.
  - Design: 4×4 HIIT vs MICT, 4 weeks mostly supervised, then 48 weeks home-based.
  - VO2peak: +10% vs +4% at 4 weeks; +10% vs +7% (not significant) at 12 months.
  - Withdrawals for serious adverse events: 3 HIIT vs 1 MICT. One HIIT event was post-exercise hypotension.
  - Adherence in the home phase: 53% vs 41%, down from 91% when supervised.

  [research] — [PMC7489382](https://pmc.ncbi.nlm.nih.gov/articles/PMC7489382/)
- **ACSM pre-participation screening (Riebe et al. 2015, MSSE).** The new model rests on "1) the individual's current level of physical activity, 2) presence of signs or symptoms and/or known cardiovascular, metabolic, or renal disease, and 3) desired exercise intensity". The rationale: exercise is safe for most people, events are often preceded by warning signs or symptoms, and risk falls as people become more active and fit. [consensus] — [PubMed 26473759](https://pubmed.ncbi.nlm.nih.gov/26473759/)
- **Generation 100, sex-specific 5-year trajectories (Midttun et al. 2026).** 500 adults aged 70–77 who consistently reported HIT or MIT.
  - Men: VO2peak −3.1% with HIT vs −7.7% with MIT.
  - Women: no change with HIT vs −4.6% with MIT.
  - At 5 years the HIT advantage was about 1.3 ml/kg/min in both sexes.
  - Higher self-reported intensity was associated with a smaller decline.

  This is a post hoc observational analysis. [research] — [PMC13446909](https://pmc.ncbi.nlm.nih.gov/articles/PMC13446909/)
- **Generation 100 exercise logs (Reitlo 2018).** Both groups averaged 2.2 ± 1.3 sessions per week over a year. The HIIT group cycled more often (14.2% vs 9.8% of sessions). [research] — [PMC6131829](https://pmc.ncbi.nlm.nih.gov/articles/PMC6131829/)
- **Women in shock-block HIT.** Sørensen 2026 used RPE-prescribed 6×5 min blocks in well-trained women and found improvements (see Section 3). [research] — [PMC13720754](https://pmc.ncbi.nlm.nih.gov/articles/PMC13720754/). The sex-difference meta-analyses (Diaz-Canestro 2019 vs Lock 2023) are in `trainability_individual.md` §4.
- **Hanstock 2020.** Higher VO2peak predicted more upper-respiratory symptom reports during the HIT block. [research] — [PubMed 31034260](https://pubmed.ncbi.nlm.nih.gov/31034260/)

### Inferences
**Screening flow, modelled on ACSM 2015.** Ask about current activity, known CVD, metabolic or renal disease, and symptoms: chest pain or pressure on exertion, unexplained breathlessness, syncope or dizziness, palpitations, ankle oedema, claudication, known heart murmur.
- Any "yes" on disease or symptoms → advise medical clearance before VO2 max programs, and offer Zone 2 only until confirmed.
- Inactive and asymptomatic → start with the lighter formats (D or A at reduced volume) for 2–4 weeks before full 4×4 or 30/15. No SIT.

**Clinical users.** Rognmo, FITR Heart and Quindry all describe **supervised** settings. The app should not present itself as suitable for unsupervised HIIT for people with known CAD or heart failure without clinician input.

**Generic safety features:**
- 10-min warm-up and active cool-down (no abrupt stop)
- stop prompts for chest symptoms or dizziness
- HR-ceiling alert
- at least 48 h between hard sessions
- caution prompts for users on beta-blockers, for whom HR targets are invalid (see `trainability_individual.md` §7)

**Older adults.** Use the same programs with conservative starting %P15 and RPE-led progression. Generation 100 supports long-term 2/week HIIT; its 4×4 at about 90% HRpeak was mostly walking and jogging, not ERG.

### Gaps
- I found no data on adverse-event rates for **unsupervised consumer** HIIT on smart trainers.
- Absolute contraindications (unstable angina, uncontrolled arrhythmia, severe aortic stenosis, acute myocarditis, etc.) are listed in ACSM's Guidelines for Exercise Testing and Prescription and the AHA exercise-testing statements. I did not retrieve them from the primary text in this session.
- The Taylor 2019 clinical HIIT safety checklist details were not retrieved.

---

## 5. Return to intense training after a viral respiratory illness

### Takeaway
Current consensus is the **IOC 2022 consensus on acute respiratory infection in athletes** (Schwellnus et al., BJSM). It replaces the historical "neck check" with:
1. a severity classification (asymptomatic / mild / moderate / severe)
2. a daily self-administered symptom checklist
3. a self-administered **exercise challenge test at 60–70% of normal intensity for 10–20 min**
4. a post-session checklist, repeated after every session (and 24 h later), before load can increase

**COVID-specific guidance:**
- Elliott 2020 / Wilson 2020 (BJSM): at least 10 days from symptom onset and 7 days symptom-free, then a staged return over at least about 7 days, starting below 70% HRmax.
- 2022 ACC pathway: graded return for everyone; cardiac testing ("triad") only if there are cardiopulmonary symptoms; 3–6 months off exercise if myocarditis is diagnosed.

Chest pain or pressure, palpitations, dizziness, unusual breathlessness or fever are the red flags that should stop the app's return flow and point to medical review.

### Cited Findings
**IOC consensus statement Part 1 (Schwellnus et al. 2022, BJSM 56:1066–1088)** [consensus] — [CASEM-hosted PDF](https://www.casem-acmse.org/wp-content/uploads/2024/11/1066.full_.pdf); [PubMed 35863871](https://pubmed.ncbi.nlm.nih.gov/35863871/)
- **Neck check.** "Historically, RTS decisions following an ARinf were guided by expert opinion to follow the 'neck check' rule." The consensus instead proposes a stepwise process based on the StARRT framework: (1) severity based on symptoms, (2) health risk, (3) activity risk, (4) risk tolerance.
- **Severity (Table 4).**
  - Mild: predominantly upper respiratory symptoms (blocked or runny nose, sneezing, sore throat), no regional or systemic symptoms, resolving in <3 days.
  - Moderate: lower-respiratory or regional symptoms, or both, lasting 3–7 days.
  - Severe: systemic symptoms (fever >38 °C, chills, excessive fatigue, myalgia), symptoms of cardiac involvement (chest pain, pressure or tightness, dizziness, palpitations, shortness of breath), or symptoms >7 days.
- **Mild or moderate ARinf.** "Normal daily activity is generally allowed", with a daily checklist before starting or resuming training. Once local symptoms have resolved or are very mild and nothing on the checklist is flagged, the athlete can do an exercise challenge test. In severe ARinf, bed rest with daily mobilisation is recommended until regional and systemic symptoms have resolved. A sports medicine clinician then runs the checklist before training resumes.
- **Checklist 1 (self-administered), symptoms at rest.** Fever, chills, excessive fatigue, general muscle aches, breathing difficulty, chest pain, pressure or tightness, dizziness, palpitations or racing heart at rest, moderate–severe cough, severe headache, persistent nose or throat symptoms, persistent abdominal symptoms, or "just 'not feeling well enough' to exercise".
  - Risk factors: heart, vascular or lung disease including asthma, cancer, diabetes, immune disease, BMI >30.
  - If the athlete has no symptoms and no risk factors, they may continue to the self-administered challenge test.
  - If the athlete has risk factors, they may continue cautiously, provided the conditions are well controlled.
- **Box 1, self-administered challenge test.**
  - "Choose a moderate exercise intensity (60%–70% of normal exercise intensity)."
  - "Assess your response (how you feel) after 10–20 min."
  - Discontinue for excessive fatigue, breathlessness, chest pain or discomfort, dizziness, palpitations or racing heart ("faster than normal, eg, on heart rate monitor"), muscle or joint pain, or "higher level of effort for the same past exercise load".
  - Monitor for 24 h, including dark urine.
- **Checklist 3, after each session until back to pre-illness level.**
  - Questions cover symptoms during and immediately after the session and at 24 h: chest pain, excessive breathlessness, palpitations or irregular heartbeat, dizziness, excessive fatigue, higher effort for the same load, muscle or joint pain, very dark urine.
  - Load (intensity, duration, frequency) may increase at the next session only if every answer is "No". Otherwise, consult a healthcare professional.
- **Context.**
  - Most (>80%) acute respiratory infections are mild, self-limiting and short.
  - In the commissioned meta-analysis (54 studies, 31,065 athletes), days to return ranged from 0 to about 8, mean symptom duration was 7 days, and about 20% of illnesses caused >1 day of lost training.
  - Viral transmission is most likely in the first 3–4 days.

**Elliott et al. 2020 (BJSM infographic, COVID-19 graduated return to play)** [consensus/expert] — [PMC7371566](https://pmc.ncbi.nlm.nih.gov/articles/PMC7371566/)
- Before starting, the athlete must manage daily activities and walk 500 m on the flat without excessive fatigue or breathlessness. They need **at least 10 days' rest and 7 days symptom-free**.
- If any symptoms (including excessive fatigue) occur during the return, go back to the previous stage after at least 24 h symptom-free.
- Suggested monitoring: resting HR, RPE, sleep, stress, fatigue, soreness.
- Athletes with diabetes, cardiovascular or renal disease need medical assessment first. Complicated or prolonged illness may need troponin, BNP, CRP, ECG, echo, exercise test and cardiac MRI.
- Stage table, as adapted in a 2021 paediatric review. The progressions are "suggested minimums" and "stages may and likely should be extended":

  | Stage | Days | Max duration | Activity |
  |---|---|---|---|
  | 1 | 1–2 | 15 min | Light activity, e.g. easy exercise bike, <70% HRmax |
  | 2 | 3 | 30 min | <80% HRmax |
  | 3 | 4 | 45 min | <80% HRmax |
  | 4 | 5–6 | 60 min | Normal training, <80% HRmax |
  | 5 | 7 | — | Full participation |

  [research/secondary adaptation] — [PMC9214892](https://pmc.ncbi.nlm.nih.gov/articles/PMC9214892/)

**Wilson et al. 2020 (BJSM, cardiorespiratory return to play after COVID-19)** [consensus/expert] — [PMC7513247](https://pmc.ncbi.nlm.nih.gov/articles/PMC7513247/)
- A graded return should start only when the athlete is "symptom free at rest for 7 days and no sooner than 10 days from the onset of symptoms".
- No extra cardiac tests are needed for athletes who never had symptoms. Hospitalised athletes need a full cardiac and respiratory workup.
- "myocarditis has always been a potential complication of viral syndromes". Key symptoms are chest pain (possibly worse on deep inspiration), increasing breathlessness and palpitations. Prevalence after mild illness is "unknown but likely to be low".

**2022 ACC Expert Consensus Decision Pathway (cardiovascular sequelae of COVID-19 / return to play)** [consensus; via ACC summary pages] — [ACC RTP take-home points](https://www.acc.org/latest-in-cardiology/articles/2022/04/13/13/49/2022-acc-expert-consensus-decision-pathway-on-covid-19-return-to-play); [ACC key points](https://acc.org/Latest-in-Cardiology/ten-points-to-remember/2022/03/15/21/55/2022-ACC-Expert-Consensus-on-CV-Sequelae-of-COVID)
- Whether to test is driven by cardiopulmonary symptoms. The triad is ECG, high-sensitivity troponin and echocardiogram. Routine cardiac MRI screening is not recommended.
- All athletes with prior COVID-19 should follow a graded return.
- Asymptomatic athletes may resume after 3 days without exercise. Those with mild–moderate non-cardiopulmonary symptoms may resume once symptoms resolve.
- With myocarditis, the long-standing advice is to avoid training for 3–6 months, with individualized re-assessment no sooner than about 1 month.

These points come from ACC summary pages; I did not read the primary JACC text (doi 10.1016/j.jacc.2022.02.003).

**Neck check in popular and clinical secondary sources.** Above-the-neck symptoms (runny nose, congestion, sore throat) → exercise is probably OK at reduced intensity, about 50% of normal, per one conference report. Below-the-neck symptoms or fever → rest. [secondary] — [Cleveland Clinic](https://health.clevelandclinic.org/getting-many-colds-try-20-minute-workouts-heres); [MDedge](https://mdedge.com/content/tachycardia-athlete-cold-may-portend-myocarditis)

### Inferences
**A "returning after illness" mode for the app**, mapped to IOC 2022 and Elliott 2020. This mode is for healthy users without cardiac symptoms. It is not medical clearance.
1. **Gate (daily, before any session).** Use IOC Checklist 1 questions. Any fever, chest pain or pressure, palpitations or racing heart at rest, breathlessness or dizziness → no training, and a "seek medical review" message if it persists or occurs with exertion.
2. **When intervals are allowed:**
   - Mild cold resolved in <3 days with no systemic symptoms: one easy Zone 2 ride as a challenge test, then resume intervals at reduced volume.
   - Systemic illness (fever, aches, fatigue) or COVID/flu: wait until symptom-free for 7 days and at least 10 days from onset, then the staged return below.
3. **Challenge session.** 10–20 min at 60–70% of the user's usual Zone 2 or endurance watts (IOC). Stop on red-flag symptoms or HR clearly "faster than normal" for that wattage. Watch HR plus watts is a natural comparison here.
4. **Staged return, about 1 week minimum, longer if needed.**
   - 15 min easy (<70% HRmax)
   - 30 min (<80%)
   - 45 min (<80%)
   - 60 min (<80%)
   - then the first interval session at reduced volume, e.g. 3×4 at −5% watts

   After each step, run an IOC Checklist 3-style post-session and 24-h check. Any symptom → go back one stage after 24 h symptom-free.
5. **Fitness reset.** After about 2+ weeks off, expect a lower re-test (detraining, earlier notes). Re-run the ramp or scale targets down (about 5%) instead of using the pre-illness P15.
6. **Myocarditis wording.** If a user reports a diagnosed myocarditis or pericarditis, block VO2 max programs and tell them return requires their physician's clearance, typically after 3–6 months.

### Gaps
- I could not read the original Elliott 2020 infographic image. The stage table comes from a paediatric paper's adaptation, which lists stages 2–4 at <80% HRmax; some summaries of the original give different HR caps for stages 3–4.
- I did not read the 2022 ACC primary document, only the ACC's own summaries.
- I found no peer-reviewed primary source establishing the "neck check" thresholds. IOC 2022 calls it historical expert opinion; it is commonly attributed to Eichner and Primos in the 1990s, unverified here.
- There are no trial data on the safety of HIIT within days of a mild viral infection. The IOC says the effect of continuing moderate-to-high-intensity exercise in mild ARinf "is not known".

---

## 6. What existing products do (factual)

### Takeaway
Most platforms anchor VO2 max work to **% FTP**, typically 106–120% FTP with 3–5 min efforts. The exceptions:
- **SYSTM** uses % MAP (5-min power).
- **Intervals.icu** lets users target **% of best power for a duration** (e.g. % MMP 5m).
- **Xert** sets targets in real time from a modelled fatigue state (MPA).

Adaptation is mostly between sessions, by choosing different workouts: TrainerRoad's Progression Levels, JOIN's RPE and readiness, Garmin's daily suggestions. Within a session, users get a **manual % intensity control** (TrainerRoad, Zwift, SYSTM). I found no product that officially documents automatically changing the next interval's ERG watts from HR or cadence.

Apple provides the plumbing (WorkoutKit interval blocks with power or HR targets) but no VO2 max programs.

### Cited Findings
- **TrainerRoad.**
  - Ramp Test: FTP = 75% of best 1-min power. Step size is commonly reported as about 6% of FTP per minute, but only forums say so.
  - VO2 max zone 106–120% FTP; named formats 5×3 min, 4×4 min and "microbursts".
  - Adaptive Training: Progression Levels 1–10 per zone, Workout Levels 1–10 (Achievable / Productive / Stretch / Breakthrough), post-ride survey, Workout Alternates. Adaptive Training "does not modify workouts themselves".
  - Manual % intensity control; AI FTP Detection.

  [vendor] — [Ramp test blog](https://www.trainerroad.com/blog/new-ramp-test-makes-ftp-testing-more-efficient-and-less-stressful); [How to test](https://support.trainerroad.com/hc/en-us/articles/360003910912-How-to-Test-With-the-Ramp-Test); [VO2 max page](https://www.trainerroad.com/vo2-max); [Adaptive Training](https://www.trainerroad.com/blog/how-to-use-adaptive-training/); [step size, forum](https://www.trainerroad.com/forum/t/ramp-test-calculating-the-size-of-step-increases-and-portrait-for-the-tr-team/19124)
- **Zwift.**
  - Two ramp tests: standard (riders ≥60 kg) and Lite (under 60 kg or newer riders). Zwift's support page does not give step sizes or the formula. Third parties report a 100 W start, +20 W/min (+10 W/min for Lite) and 75% of best 1-min power.
  - Workouts are in % FTP. ERG difficulty can be adjusted ±25% via "FTP bias".
  - Group-workout VO2 example: 40/20s.

  [vendor; third-party for protocol numbers] — [Zwift FTP test support](https://support.zwift.com/es/ftp-test-HypJnI_NH.md); [Workout mode](https://support.zwift.com/en_us/workout-mode-for-cycling-HkhS0S0F.md); [Workouts & FTP FAQ](https://support.zwift.com/en_us/workouts-and-ftp-faq-HyJXHL_v1x.md); [Zwift Insider](https://zwiftinsider.com/?p=43816)
- **Wahoo SYSTM / Wahoo X.**
  - 4DP profile: NM (5 s), AC (1 min), MAP (5 min, "roughly equivalent to your power at VO2 max") and FTP.
  - Full Frontal (about 1 h: 2 × 5 s, 5 min, 20 min, 1 min) and Half Monty (ramp + 20-min HR-capped effort; "an alternative, but not a replacement", every 6–8 weeks).
  - MAP efforts are written as % MAP, e.g. "90% of MAP (105–130% of FTP)".
  - Intensity +/− per metric or for the whole workout (per forum).

  [vendor; adjustment details from forum] — [4DP blog](https://en-jp.wahoofitness.com/blog/going-beyond-threshold-power-the-SYSTM-4dp-profile/); [Half Monty](https://support.wahoofitness.com/hc/en-us/articles/4404067414418); [targets](https://support.wahoofitness.com/hc/en-us/articles/7671514838674); [Full Frontal](https://blog.wahoofitness.com/power-testing-what-when-and-why-do-them/)
- **Garmin.**
  - Daily Suggested Workouts (including "VO2 Max" type) use training status and load, VO2 max, recovery, sleep, recent workouts, and auto-detected LT/FTP (manually set LT/FTP does not affect them).
  - Cycling suggestions need a cycling VO2 max estimate and about a week of rides with HR and power.
  - How the power targets for "VO2 Max" workouts are derived is not officially documented.
  - Training Load Focus: Low Aerobic / High Aerobic / Anaerobic (EPOC-based, 4-week window). Z5 "VO2 Max" = 106–120% threshold power.

  [vendor] — [DSW FAQ](https://support.garmin.com/en-US/?faq=oYknGZ910l1pfBNzkDHX6A); [Load focus](https://www.garmin.com/en-US/garmin-technology/cycling-science/physiological-measurements/training-load-focus/)
- **Intervals.icu.**
  - Workout targets in watts, % FTP, zones, **% MMP for a duration** (e.g. `60% MMP 5m`), % HRmax, % LTHR, cadence and ramps; `freeride` turns ERG off.
  - eFTP comes from fitting maximal efforts of 3–30 min to power-curve models.
  - No Intervals.icu-authored VO2 plan found.

  [community guide / developer forum] — [syntax guide](https://forum.intervals.icu/t/workout-builder-syntax-quick-guide/123701); [eFTP](https://forum.intervals.icu/t/how-does-intervals-icu-calculate-eftp/81001)
- **Xert.**
  - MPA (Maximal Power Available) is a second-by-second estimate. SMART interval targets are computed from the Fitness Signature and real-time MPA, including "% Reserve MPA", and are not exportable.
  - Athlete-type focus durations, e.g. Pursuiter 3 min, Puncheur 4 min, Breakaway Specialist 5 min.

  [vendor] — [Xert help: SMART](https://baronbiosys.zendesk.com/hc/en-us/articles/43764329141133); [MPA](https://baronbiosys.zendesk.com/hc/en-us/articles/43633317528845); [focus](https://baronbiosys.zendesk.com/hc/en-us/articles/43758876695565)
- **JOIN.**
  - Plans adapt to "workout data, your RPE and your daily readiness score and your availability".
  - VO2 library includes 5×5 min ("go all out, but try to perform evenly across all intervals"), 5×3, 2 × (3×4), 10×1/1, VO2 + tempo, and sprint–VO2–sprint.

  [vendor] — [Why JOIN](https://join.cc/why-join); [5×5 VO2max](https://join.cc/workouts/cycling-workouts/5x-5-min-vo2max-1hours-00minutes)
- **Apple.**
  - Workout app Custom Workouts: warm-up, repeated work and recovery intervals, cool-down; ended by time, distance or open.
  - WorkoutKit `IntervalBlock` supports power-range, HR-zone, cadence and pace alerts.
  - Cycling power zones are based on an estimated or custom FTP.
  - Cardio Fitness (VO2 max) comes only from outdoor walk, run or hike. No Apple VO2 max programs were found.

  [vendor] — [Custom workout](https://support.apple.com/guide/watch/create-a-custom-workout-apd66fcd5c5c/watchos); [WWDC23 WorkoutKit](https://developer.apple.com/videos/play/wwdc2023/10016/); [WWDC24](https://developer.apple.com/videos/play/wwdc2024/10084/); [Cycling power](https://support.apple.com/guide/watch/go-cycling-apd4cbc876c7/watchos); [Cardio Fitness](https://support.apple.com/en-au/108790)

### Inferences
**Possible differentiation.** An app that combines these would be unusual among the products checked:
- a ramp-derived anchor converted with an explicit ramp-rate correction (Section 1)
- an Odden-style ±2% rule from end-of-bout RPE and HR (Section 2)
- an explicit "returning after illness" flow (Section 5)

**Anchor choice.** Intervals.icu's `% MMP 5m` and SYSTM's % MAP show the industry also anchors VO2 work to ~5-min ability rather than FTP. This is consistent with Jamnick's critique, since an anchor closer to the target duration has less between-person spread. It is worth considering once the app has a user's best 3–5-min power from completed sessions.

**% intensity slider.** This is a standard pattern users will expect.

### Gaps
- Several official pages (Wahoo, Garmin, Xert) blocked direct fetching, so some vendor facts come from official pages as they appeared in search results.
- Zwift's 75% factor and step sizes, TrainerRoad's step size, and SYSTM's per-metric adjustment are not confirmed on official pages.
- Garmin's derivation of "VO2 Max" workout power targets is undocumented.
- Apple Fitness+ cycling class content was not verified.
