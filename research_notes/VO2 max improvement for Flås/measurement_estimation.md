# VO2 max: Physiology, Health Relevance, and Measurement/Estimation Methods for a Watch + Smart Trainer App

Research date: 2026-12-22. Around 20 tool calls. Primary sources fetched in full: Apple white paper (Dec 2026 edition), Apple HealthKit developer JSON docs, Lambe 2025 (PMC), Caserman 2024 (PMC), Jurov 2023 (PMC). Other figures come from abstracts or search snippets and are marked as such.

## 1. Definition, determinants, VO2max vs VO2peak, units, and norms

### Takeaway
VO2 max is the highest rate at which a person can take up and use oxygen. It is normally reported relative to body mass (ml/kg/min), and 1 MET is about 3.5 ml/kg/min. Genetics explain roughly 50–70% of the differences between people. Cycle-specific norms come from the FRIEND registry: median for ages 20–29 is about 41.9 (men) and 31.0 (women) ml/kg/min, falling to 19.5 and 14.8 at ages 70–79.

### Cited Findings
- Definition: VO2 max is "the maximum volume of oxygen an individual can extract from inhaled air and consume through cellular metabolism." It reflects multiple organ systems along the path from respiration to end-organ O2 use. It is usually normalised to body mass (ml/kg/min), declines with age, and differs by sex at population level. — [Apple, Using Apple Watch and iPhone to estimate Cardio Fitness with VO2 max, Dec 2026](https://www.apple.com/health/pdf/Using_Apple_Watch_and_iPhone_to_estimate_Cardio_Fitness_with_VO2_max.pdf)
- VO2max vs VO2peak: in CPET, the plateau or peak in VO2 "is assumed to be and referred to as the VO2 max, despite a lack of certainty that a true maximum has been achieved." — [Apple white paper 2026](https://www.apple.com/health/pdf/Using_Apple_Watch_and_iPhone_to_estimate_Cardio_Fitness_with_VO2_max.pdf), citing Balady et al., AHA Clinician's Guide to CPET, Circulation 2010
- 1 MET ≈ 3.5 ml/kg/min. — [Apple white paper 2026](https://www.apple.com/health/pdf/Using_Apple_Watch_and_iPhone_to_estimate_Cardio_Fitness_with_VO2_max.pdf)
- Genetics are thought to explain about 50–70% of between-person differences in baseline VO2 max, and about 20–60% of the variation in training response. Sources are the HERITAGE Family Study (Bouchard 1999), Schutte 2016 twin meta-analysis, and Zadro 2017. — [Apple white paper 2026](https://www.apple.com/health/pdf/Using_Apple_Watch_and_iPhone_to_estimate_Cardio_Fitness_with_VO2_max.pdf)
- Trainability: 6–12-week programmes (HIIT gives the largest gains at study level) typically raise VO2 max by about 5–10%. Inactivity can lower it by up to 27% within 2–3 weeks. — [Apple white paper 2026](https://www.apple.com/health/pdf/Using_Apple_Watch_and_iPhone_to_estimate_Cardio_Fitness_with_VO2_max.pdf), citing Helgerud 2007, Gist 2014, Sultana 2019
- FRIEND cycle reference standards (Kaminsky, Imboden, Arena, Myers, Mayo Clin Proc 2017;92(2):228–233): 4,494 maximal cycle ergometer tests (RER ≥1.1) in adults aged 20–79 without CVD, from 27 US states. 50th-percentile VO2max: 41.9 (men) / 31.0 (women) ml/kg/min at 20–29 y; 19.5 / 14.8 at 70–79 y. — [search snippet via digitalcommons.georgefox.edu](https://digitalcommons.georgefox.edu/hhp_fac/9) (abstract-level; full percentile tables not retrieved)
- The 2022 FRIEND update (Kaminsky et al., Mayo Clin Proc 2022;97(2):285–293; 34 labs, tests 1968–2021) found cycling standards "generally comparable" to 2017, while treadmill standards came out lower. — [search snippet, PMC8751972](https://pmc.ncbi.nlm.nih.gov/articles/PMC8751972)
- FRIEND treadmill standards (Kaminsky 2015, Mayo Clin Proc 90(11):1515–1523) are the basis Apple cites for age/sex norms. — [Apple white paper 2026](https://www.apple.com/health/pdf/Using_Apple_Watch_and_iPhone_to_estimate_Cardio_Fitness_with_VO2_max.pdf)

### Inferences
- Because the app measures fitness on a bike, it should benchmark users against FRIEND cycle norms (Kaminsky 2017/2022), not treadmill norms. Otherwise cyclists will look systematically less fit.
- Relative VO2 (ml/kg/min) changes with body weight even when absolute VO2 (L/min) does not. The app should store and show both, or at least keep body mass with each estimate.

### Gaps
- Central vs peripheral determinants: the classic model is that maximal cardiac output (stroke volume × HRmax) is the main limit in healthy people, with peripheral factors (capillary density, mitochondrial volume, a-vO2 difference) also contributing. I did not fetch a primary review this session, so cite e.g. Bassett & Howley 2000 (Med Sci Sports Exerc) or Lundby et al. 2017 after checking them.
- The full FRIEND cycle percentile tables (every decile by age band) were not retrieved.
- ACSM Guidelines (11th/12th ed.) norm tables were not accessed.

## 2. Health relevance: CRF and mortality

### Takeaway
Cardiorespiratory fitness (CRF) is a strong, graded, independent predictor of all-cause mortality, with no observed upper limit. In large cohorts each additional 1 MET lowers adjusted mortality risk by about 12–16%. In both Mandsager and Kokkinos, the least-fit group has about 4–5× the risk of the elite or extremely fit group. The AHA (2016) argues CRF should be treated as a clinical vital sign.

### Cited Findings
- Kokkinos et al., JACC 2022 (US Veterans, about 750k, ages 30–95): the CRF–mortality association was inverse, independent and graded across age (including people in their 70s and 80s), sex and race. Each additional 1 MET gave an adjusted HR of 0.86 (95% CI 0.85–0.87). Least fit (20th percentile) vs extremely fit (98th percentile): HR 4.09 (3.9–4.2). Extreme fitness carried no extra risk. There were 174,807 deaths, at 22.4 per 1,000 person-years. — [Healio summary of Kokkinos 2022](https://cm.healio.com/news/cardiology/20220801/high-cardiorespiratory-fitness-reduces-veterans-death-risk-regardless-of-age-sex-race); [GWU repository record](https://hsrc.himmelfarb.gwu.edu/gwhpubs/1500) (secondary sources; the 750,302 cohort size was not seen directly)
- Mandsager et al., JAMA Netw Open 2018 (n = 122,007 treadmill-tested patients, Cleveland Clinic): mortality fell with higher fitness with no upper limit. Adjusted HR for elite vs low fitness was 0.20 (0.16–0.24), and for elite vs high fitness 0.77 (0.63–0.95). Fitness was measured as estimated peak METs. — [PMC6324439](https://pmc.ncbi.nlm.nih.gov/articles/PMC6324439); [JAMA Netw Open](https://jamanetwork.com/journals/jamanetworkopen/fullarticle/2707428)
- Laukkanen et al., Mayo Clin Proc 2016 (more than 500 men, 11-y follow-up): each 1 ml/kg/min rise in VO2 max over time was linked to about 9% lower risk of death. — [Apple white paper 2026](https://www.apple.com/health/pdf/Using_Apple_Watch_and_iPhone_to_estimate_Cardio_Fitness_with_VO2_max.pdf) (secondary citation)
- AHA Scientific Statement (Ross et al., Circulation 2016;134:e653–e699), "Importance of Assessing Cardiorespiratory Fitness in Clinical Practice: A Case for Fitness as a Clinical Vital Sign": argues for routine CRF assessment. — cited in [Apple white paper 2026](https://www.apple.com/health/pdf/Using_Apple_Watch_and_iPhone_to_estimate_Cardio_Fitness_with_VO2_max.pdf)
- In some studies CRF predicted mortality better than hypertension, obesity or hypercholesterolaemia (Mora 2003, Laukkanen 2004, Myers 2015). — [Apple white paper 2026](https://www.apple.com/health/pdf/Using_Apple_Watch_and_iPhone_to_estimate_Cardio_Fitness_with_VO2_max.pdf)
- A non-exercise estimate of CRF (HUNT model) also predicted CVD mortality independently of traditional risk factors (Nauman/Nes, Mayo Clin Proc 2017), and predicted all-cause mortality in HUNT1: men n = 18,348, women n = 18,764 (Nes 2014). — [Apple white paper 2026](https://www.apple.com/health/pdf/Using_Apple_Watch_and_iPhone_to_estimate_Cardio_Fitness_with_VO2_max.pdf); [PubMed 24576863](https://pubmed.ncbi.nlm.nih.gov/24576863/)

### Inferences
- With an HR of about 0.86 per MET, a 1-MET gain (3.5 ml/kg/min) is a reasonable health-framed target for users. That gain is about 7–10% for a typical 35–50 ml/kg/min adult, which matches what 6–12 weeks of training delivers. It is still only about 1.5–2× the typical error of the estimation methods (sections 4–5), so detecting it reliably needs averaging over several measurements (section 7).
- These mortality data are observational and use exercise-test METs, mostly from treadmills. They show association, not proof that raising VO2 max causes lower mortality. Laukkanen 2016 and Kokkinos 2023 on changes in fitness support the direction of the effect but are still observational.

### Gaps
- Kodama et al., JAMA 2009 meta-analysis: I could not fetch the abstract (PubMed needed cookies). The commonly cited figures (33 studies, about 103k participants, pooled RR about 0.87 per 1-MET for all-cause and about 0.85 for CHD/CVD, and minimum CRF thresholds by age and sex) were NOT verified this session. Check them before quoting.
- The 2022 Kokkinos per-MET HR and quintile HRs were seen only in secondary news summaries.

## 3. Lab gold standard: graded/ramp cycle CPET, verification criteria, cycle vs treadmill

### Takeaway
Directly measured VO2 by breath-by-breath gas analysis during an incremental test to exhaustion is the reference standard. Lab tests themselves carry error: one meta-analysis puts metabolic-cart error at about 2.6 ml/kg/min, and day-to-day CV in trained men is about 1–3%. Upright cycle tests usually give slightly lower peak VO2 than treadmill tests (often around 5–13% in mixed samples), but the gap is inconsistent and small in non-runners.

### Cited Findings
- CPET method: the subject rides a stationary bike or walks/runs on a treadmill at rising intensity, wearing a mask that measures inhaled and exhaled O2. In practice VO2 max is more often estimated from submaximal tests, which are cheaper and less demanding. — [Apple white paper 2026](https://www.apple.com/health/pdf/Using_Apple_Watch_and_iPhone_to_estimate_Cardio_Fitness_with_VO2_max.pdf)
- FRIEND counted a cycle test as maximal at RER ≥1.1. — [Kaminsky 2017 via search snippet](https://digitalcommons.georgefox.edu/hhp_fac/9)
- Lambe 2025 required each participant to meet at least two VO2max criteria. 2 of 30 participants were excluded for failing them. — [Lambe et al., PLoS One 2025, PMC12080799](https://pmc.ncbi.nlm.nih.gov/articles/PMC12080799/)
- Metabolic-cart error: a meta-analysis of 39 studies (Vickers) gives a mean standard error of 2.58 ml/kg/min for indirect calorimetry. — cited in [Lambe 2025](https://pmc.ncbi.nlm.nih.gov/articles/PMC12080799/)
- Test–retest: in 27 trained men (VO2max 49–79 ml/kg/min) doing two maximal cycle CPETs 7 ± 2 days apart, the mean within-subject CV was 1.2 ± 0.9% (range 0–4.4%). — [PMC7888616 (search snippet)](https://pmc.ncbi.nlm.nih.gov/articles/PMC7888616)
- Verification-phase reviews use a 2–3% band as consistent with VO2max test–retest reliability. — [search snippet, PMC review on verification phase](https://pmc.ncbi.nlm.nih.gov/articles/PMC10532016)
- Peak power from an incremental test is very reproducible: CV about 0.9% (meta-analysis of 101 studies, Hopkins et al., Sports Med 2001). — [Sports Med 2001;31(3)](https://link.springer.com/article/10.2165/00007256-200131030-00005) (search snippet)
- Cycle vs treadmill:
  - In untrained controls the difference was 4.4% and not significant; in runners it was 12.8% (p<0.01). — [Springer, BF00421838](https://link.springer.com/article/10.1007/BF00421838) (search snippet)
  - In obese adolescents, absolute VO2peak was 9.7% higher on the treadmill and relative VO2peak 12.9% higher. — [PMC8955092](https://pmc.ncbi.nlm.nih.gov/articles/PMC8955092)
  - Some non-athlete samples showed nearly equal values (men 33.35 TM vs 34.17 cycle ml/kg/min). — search snippets
  - Triathletes and trained cyclists may show smaller gaps. — [PubMed 2355824](https://pubmed.ncbi.nlm.nih.gov/2355824/)
- FRIEND 2022 found cycle norms were stable while treadmill norms shifted, so the norms really are modality-specific. — [PMC8751972](https://pmc.ncbi.nlm.nih.gov/articles/PMC8751972)

### Inferences
- For a trainer app, a self-paced maximal ramp test on the smart trainer (ERG mode, steady watts/min ramp) gives a highly reproducible peak power (CV about 1%). That peak power is a better anchor for VO2max estimation than any HR-only method, provided the user is willing to go to exhaustion.
- Lab VO2max has about 2–3% test–retest noise plus about 2.6 ml/kg/min device error. No consumer estimate can beat this floor, and validation studies against a single CPET include this noise in their reported error.

### Gaps
- Exact ACSM/ATS verification criteria (VO2 plateau <150 ml/min or <2.1 ml/kg/min despite rising workload; RER ≥1.10–1.15; HR within 10–15 bpm of age-predicted max; RPE ≥17–19; blood lactate ≥8 mmol/L) were not checked against a primary source this session. These are standard textbook values; quote them from ACSM GETP or ATS/ACCP 2003.
- No meta-analysis pooling the cycle–treadmill difference was found, and the often-quoted "5–10%" figure could not be pinned to one authoritative source.

## 4. Apple Watch VO2 max ("Cardio Fitness") and HealthKit

### Takeaway
Apple Watch estimates VO2max only from outdoor walks, runs and hikes. It does not use cycling or indoor workouts. The estimate is submaximal: it uses the HR response plus GPS pace/grade and extrapolates to an estimated HRmax. Apple reports near-zero bias with SD about 5 ml/kg/min, but its reference is a submaximal projection, not a measured maximal VO2. Independent studies against true maximal CPET in fit adults find the watch underestimates by about 4.5–6 ml/kg/min (MAPE 13–16%), with proportional bias: it underestimates fit users and overestimates unfit ones. Third-party apps can read VO2max and write their own samples to HealthKit, tagged with a test type (maxExercise, predictionSubMaxExercise, predictionNonExercise, and the newer predictionStepTest).

### Cited Findings

**How it works (Apple)**
- Inputs: the HR response to outdoor walking, running or hiking on relatively flat ground (grade under 5%). It needs good GPS, good HR signal and enough exertion: HR ≥ about 130% of resting HR (HealthKit doc), or an increase of about 30% of the resting-to-max HR range (white paper). It is not generated on the first workout or before one day of wear. — [Apple HealthKit docs, vo2Max](https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/vo2max); [Apple white paper 2026](https://www.apple.com/health/pdf/Using_Apple_Watch_and_iPhone_to_estimate_Cardio_Fitness_with_VO2_max.pdf)
- Range: the watchOS 7 algorithm (Series 3+) covers 14–60 ml/kg/min, later extended to 14–65. watchOS 26 (Series 6+) added a new algorithm with higher availability, better sensitivity and about 1 ml/kg/min less bias. — [Apple white paper 2026](https://www.apple.com/health/pdf/Using_Apple_Watch_and_iPhone_to_estimate_Cardio_Fitness_with_VO2_max.pdf)
- "Based on sub-maximal predictions … rather than peak VO2 … a notion of peak heart rate is needed." Users on HR-limiting drugs can say so in Health Details. — [Apple white paper 2026](https://www.apple.com/health/pdf/Using_Apple_Watch_and_iPhone_to_estimate_Cardio_Fitness_with_VO2_max.pdf)
- VO2max can also be estimated during outdoor walking outside a logged workout. In the design group (n = 132), non-workout estimates were 0.32 ml/kg/min higher than workout estimates. — [Apple white paper 2026](https://www.apple.com/health/pdf/Using_Apple_Watch_and_iPhone_to_estimate_Cardio_Fitness_with_VO2_max.pdf)
- New in the Dec 2026 white paper: an iPhone Step Test (iOS 27.3; iPhone 15 Pro and all iPhone 16+). It is a 6-minute guided step-in-place test at rising cadence, with camera pose tracking plus HR from Apple Watch, AirPods Pro 3 or a third-party chest strap. — [Apple white paper 2026](https://www.apple.com/health/pdf/Using_Apple_Watch_and_iPhone_to_estimate_Cardio_Fitness_with_VO2_max.pdf)
- Low Cardio Fitness notifications: opt-in, introduced in iOS 14.3. Since iOS 26.2 the threshold is the lowest quintile by age and sex (age ≥18), based on Apple Heart and Movement Study data. — [Apple white paper 2026](https://www.apple.com/health/pdf/Using_Apple_Watch_and_iPhone_to_estimate_Cardio_Fitness_with_VO2_max.pdf)

**Apple's own validation (Dec 2026 white paper)**
- Reference method: CPETs on treadmill or cycle (Series 4+ watches). The reference VO2max was a **linear projection of submaximal HR–VO2 data to age-predicted HRmax**, lowered for beta-blocker users. Up to six CPETs per participant, at least 10 days apart. Tests reaching under 60% of predicted HRmax were excluded. — [Apple white paper 2026](https://www.apple.com/health/pdf/Using_Apple_Watch_and_iPhone_to_estimate_Cardio_Fitness_with_VO2_max.pdf)
- Watch validation cohort: n = 221 (43% female, age 55 ± 17, 38% over 65, reference VO2max 29.7 ± 10.5, about 11% with CAD, mean observation 390 days). Design cohort n = 534. — same source
- Watch performance, validation set:

| Metric | watchOS 11 | watchOS 26 |
|---|---|---|
| Error (mean ± SD, ml/kg/min) | 1.4 ± 4.7 | 0.4 ± 5.6 |
| Reliability, ICC(A,1) vs an estimate ≥28 days earlier | 0.86 [0.80–0.90] | 0.93 [0.91–0.95] |
| Within-user SD, median | 1.2 ml/kg/min (3.4%) | 1.3 (3.9%) |
| Within-user SD, 90th percentile | 2.6 (7.2%) | 2.9 (7.8%) |
| Outdoor pedestrian workouts over 5.75 min that yield an estimate | 78% | 90% |

  — [Apple white paper 2026, Table 3](https://www.apple.com/health/pdf/Using_Apple_Watch_and_iPhone_to_estimate_Cardio_Fitness_with_VO2_max.pdf)
- Step Test, validation set: n = 136, error 1.5 ± 5.8 ml/kg/min, ICC 0.90 [0.84–0.94] (n = 54). Mean absolute difference from the watch estimate was 2.5 ± 2.0 ml/kg/min. 98% of tests yielded an estimate. — [Apple white paper 2026, Table 4](https://www.apple.com/health/pdf/Using_Apple_Watch_and_iPhone_to_estimate_Cardio_Fitness_with_VO2_max.pdf)
- Beta and calcium-channel blockers: error in medicated users fell from 11.8 ± 4.0 to 1.6 ± 3.1 ml/kg/min when the medication was entered. Users who don't enter it get over-estimates. — same source
- Apple's listed error sources: wrong age, sex or weight; pregnancy; carrying loads; sand; strollers; dehydration, caffeine, heat or altitude (which raise HR and cause under-estimates); chronotropic incompetence (over-estimates); arrhythmia; pacemakers; gait disorders. — same source
- Apple frames accuracy against the claim that submaximal protocols have "approximately zero mean error and a standard error of 1 MET." — same source

**Independent validations (maximal CPET reference)**
- **Lambe et al., PLoS One 2025** (doi 10.1371/journal.pone.0323741): n = 28 analysed (30 recruited; 50% female; age 31.9 ± 14.0; mostly FRIEND "Excellent"). Watches were Series 5–9, SE 2 and Ultra 2 on watchOS ≥10, worn 5–10 days. Reference was a modified Åstrand treadmill test with a COSMED Quark. Measured 49.35 ± 7.79 vs watch 43.27 ± 6.34 ml/kg/min.
  - Bias: −6.07 ml/kg/min (95% CI 3.77–8.38), i.e. underestimation
  - Limits of agreement: −6.11 to +18.26
  - MAPE: 13.31% (95% CI 10.01–16.61); MAE: 6.92 ml/kg/min; Cohen's d −0.96
  - No trend by watch model
  - Limitations: high-fitness sample, a single estimate per person, uncontrolled self-directed estimate collection
  — [PMC12080799](https://pmc.ncbi.nlm.nih.gov/articles/PMC12080799/); [PubMed 40373042](https://pubmed.ncbi.nlm.nih.gov/40373042/)
- **Caserman et al., JMIR Biomed Eng 2024;9:e59459**: n = 19 (7 F; age 28.4 ± 11.4), Series 7, 1–2 days of wear. Reference was a graded **cycle ergometer** test to subjective exhaustion with a portable VO2 Master analyser. Measured 45.88 ± 9.42 vs watch 41.37 ± 6.50 ml/kg/min.
  - Overall: bias −4.51 ± 7.82; MAPE 15.79%; RMSE 8.85; ICC(2,1) 0.47 (0.06–0.75)
  - By fitness group:
    - Poor (n = 3): +3.80 bias (overestimate), MAPE 10.7%
    - Good (n = 11): −3.37, MAPE 14.6%
    - Excellent (n = 5): −12.00, MAPE 21.5%, RMSE 12.8
  - Authors conclude the watch overestimates low-fitness users and underestimates high-fitness users.
  — [PMC11325102](https://pmc.ncbi.nlm.nih.gov/articles/PMC11325102)
- Molina-Garcia et al., 2022 meta-analysis of 14 studies across wearable brands: pooled bias −0.09 ml/kg/min with wide limits of agreement (−9.92 to 9.74). — cited in [Lambe 2025](https://pmc.ncbi.nlm.nih.gov/articles/PMC12080799/)
- Lambe states theirs was only the second published Apple Watch VO2max validation at the time (2025). — [Lambe 2025 search summary](https://pubmed.ncbi.nlm.nih.gov/40373042/)

**HealthKit API facts**
- `HKQuantityTypeIdentifier.vo2Max` (`HKQuantityTypeIdentifierVO2Max`): "A quantity sample that measures the maximal oxygen consumption during exercise."
  - Discrete values, in ml/kg/min (unit string `ml/kg*min`).
  - Available since iOS 11 and watchOS 4 (also iPadOS 11, macOS 13, visionOS 1).
  - Apple Watch Series 3+ saves samples automatically.
  - Apple's docs explicitly say: "You can also create and save your own vo2Max samples—for example, when creating an app that records the results of tests performed in a clinic. When creating vo2Max samples, use the HKMetadataKeyVO2MaxTestType metadata key to specify the type of test used to generate the sample."
  — [Apple developer docs (JSON)](https://developer.apple.com/documentation/healthkit/hkquantitytypeidentifier/vo2max)
- `HKMetadataKeyVO2MaxTestType`: "The method used to calculate the user's VO2 max rate." Takes an NSNumber holding an `HKVO2MaxTestType` value. — [Apple docs](https://developer.apple.com/documentation/healthkit/hkmetadatakeyvo2maxtesttype)
- `HKVO2MaxTestType` cases:
  - `.maxExercise`: "measures VO2 max rate by monitoring exercise to the user's physical limit"
  - `.predictionSubMaxExercise`: "estimates VO2 max rate based on low-intensity exercise"
  - `.predictionNonExercise`: "estimates VO2 max rate without any exercise"
  - `.predictionStepTest`: newer case, no abstract text yet
  — [Apple docs, HKVO2MaxTestType](https://developer.apple.com/documentation/healthkit/hkvo2maxtesttype)

### Inferences
- **A cycling app cannot get Apple's estimate from trainer sessions.** The Apple algorithm ignores cycling and indoor workouts. A trainer app that wants a cycling-based VO2max must compute its own and can write it to HealthKit as `predictionSubMaxExercise` (HR–power extrapolation) or `maxExercise` (maximal ramp/peak-power test). Reading the user's Apple Watch VO2max (when they also walk or run outdoors) is useful as a prior or cross-check.
- Apple's ±5 ml/kg/min SD is measured against a *submaximal-projection* reference, which shares the same HRmax-prediction assumptions. True accuracy against a measured maximum is likely worse, as the independent studies show (MAE about 7 ml/kg/min, MAPE 13–16%).
- Apple's reliability (ICC 0.93, within-person SD about 1.3 ml/kg/min) suggests it is better at **tracking trends** than giving an absolute value. The same will probably hold for a trainer-based method.
- An app that writes its own VO2max into HealthKit alongside Apple's will create two series with different biases. Showing them separately, labelled by source and test type, avoids confusing users.

### Gaps
- "Caserman" was confirmed as the first author of the JMIR Biomed Eng 2024 Series 7 study.
- Whether watchOS 26/27 sends trainer-app VO2max samples into the Health app's Cardio Fitness chart and Low Cardio Fitness notifications, or whether those use Apple-sourced data only, was not documented in what I read.
- No independent validation of the watchOS 26 algorithm or the iPhone Step Test was found. Both appear only in Apple's own white paper.
- I could not confirm from the docs whether HealthKit puts any restriction or review rule on third-party writes of the `maxExercise` type. None is mentioned.

## 5. Submaximal and maximal cycling estimates using power + HR

### Takeaway
Classic single-stage submaximal cycle tests (Åstrand–Rhyming, YMCA, and HR–power regression extrapolated to age-predicted HRmax) usually carry about 10–20% individual error. The largest source is the about ±10–12 bpm SD of age-predicted HRmax. Maximal-effort cycle equations based on peak power are much tighter: Hawley & Noakes found r = 0.97 between peak power and VO2max in trained cyclists, and the Storer equation has an SEE of about 212 ml/min (unverified). A smart trainer measures power precisely, so a peak-power-based method is the most accurate trainer-native option.

### Cited Findings
- **Åstrand(-Rhyming) test**:
  - Method: a 6-min single submaximal workload; VO2max is estimated from steady-state HR.
  - Precision: the Ekblom-Bak authors report the Åstrand test's CV at about 15%. Their newer two-stage Ekblom-Bak test improved on this: CV 9.2% (women) and 8.4% (men), SEE 0.24 and 0.31 L/min.
  - Validated only up to age 65.
  - It is "largely unknown" whether submaximal cycle tests can detect change over time. In children, the Åstrand test showed a VO2max rise after training that measured VO2max did not.
  — [PMC8670613](https://pmc.ncbi.nlm.nih.gov/articles/PMC8670613/); [Björkman/Ekblom-Bak, Eur J Appl Physiol 2016](https://link.springer.com/article/10.1007/s00421-016-3412-0) (search snippets)
- Submaximal cycle test in older adults: SEM% of 13.0–20.2% (absolute VO2) and 13.8–26.3% (relative VO2). — search snippet referencing [PMC10977812](https://pmc.ncbi.nlm.nih.gov/articles/PMC10977812)
- Submaximal prediction methods in general: errors about 1.6–4.1 ml/kg/min; Chung & Lee (n = 541) SEE 3.7–4.5; Chester step test SEE 3.9. — cited in [Lambe 2025](https://pmc.ncbi.nlm.nih.gov/articles/PMC12080799/)
- Apple uses the same principle as its reference: HR vs VO2 over a fractional HR range of about 0.40–0.85, linearly extrapolated to age-predicted HRmax, with HRmax lowered for HR-limiting drugs. — [Apple white paper 2026](https://www.apple.com/health/pdf/Using_Apple_Watch_and_iPhone_to_estimate_Cardio_Fitness_with_VO2_max.pdf)
- **Hawley & Noakes 1992** (Eur J Appl Physiol 65:79–83; n = 100 trained cyclists, 54 M / 46 F): peak power output vs VO2max r = 0.97 (94% of variance explained). PPO vs 20-km TT time r = −0.91. — [Springer BF01466278](https://link.springer.com/article/10.1007/bf01466278) (abstract via search)
- A later BJSM study found a continuous ramp protocol gave a similar PPO–VO2max relationship (r = 0.96) to a stepwise protocol, with lower SEE. — [BJSM 46(1):36](https://bjsm.bmj.com/content/46/1/36.abstract) (search snippet)
- **Storer, Davis & Caiozzo 1990** (Med Sci Sports Exerc 22(5):704–712), maximal cycle-ergometer equation:
  - Male form reported by a secondary site: VO2 (ml/min) = 10.51·W + 6.35·kg − 10.49·age + 519.3
  - SEE about 212 ml/min (about 2.8 ml/kg/min). Female coefficients not retrieved. **Not verified against the original.**
  — [topendsports (secondary)](https://www.topendsports.com/testing/tests/VO2max-cyling.htm); original record [bisp-surf](https://www.bisp-surf.de/Record/PU199302047043)
- Malek et al. found Storer the most accurate of several cross-validated equations in aerobically trained adults. Validation in college-age women gave r = 0.88–0.92. — via [Jurov 2023](https://pmc.ncbi.nlm.nih.gov/articles/PMC9866134/); [UW thesis](https://minds.wisc.edu/items/f082e1dd-086e-4a42-8ab0-cef1a291f642)
- **ACSM leg-cycling equation in cyclists** (Jurov, Toplišek, Cvijić, Life 2023;13:160; n = 580 competitive road cyclists, 496 M / 84 F): applied to max power, it underestimated VO2max by −7.45 ml/kg/min overall (−12.0%), −7.32 (11.5%) in men and −8.24 (15.0%) in women.
  - The authors' new equations (VO2max ml/kg/min; PO = max power in W; BW in kg):
    - Male: 0.10·PO − 0.60·BW + 64.21 (R² 0.456)
    - Female: 0.13·PO − 0.83·BW + 64.02 (R² 0.671)
    - Combined: 0.12·PO − 0.65·BW + 59.78 (R² 0.589)
  - Bias of the new equations: about −0.1 to −0.65 ml/kg/min (development sample; no external validation; SEE not reported numerically).
  - The authors say ACSM is "not suitable for competitive cyclists" but "useful in adult persons that are normally active."
  — [PMC9866134](https://pmc.ncbi.nlm.nih.gov/articles/PMC9866134/)

### Inferences
- **Recommended trainer-native approach:** an occasional maximal ramp test (for example 20–25 W/min in ERG mode until failure) gives peak power, which is about 1% reproducible. Convert it to VO2max with a Storer-type equation (power, body mass, age, sex), or with a population-appropriate regression for trained cyclists. Tag the result `maxExercise` only if you are comfortable with the semantics, since VO2 wasn't measured. Otherwise `predictionSubMaxExercise` is the conservative choice, though no HealthKit case fits "maximal test, predicted VO2" exactly.
- **Passive approach:** HR–power regression from steady-state submaximal segments of ordinary rides, extrapolated to HRmax. Convert power to VO2 with a metabolic equation, which depends on gross efficiency (about 18–25%). Errors will be about 10–20% in absolute terms, mainly from HRmax prediction. If the app can observe or measure the user's actual HRmax (for example the highest HR in hard efforts), the error shrinks substantially.
- Population matters: generic ACSM-type equations under-predict in trained cyclists by about 12%. Cyclist-derived equations may over-predict in untrained users. Consider choosing the equation by self-reported training status.

### Gaps
- **ACSM leg-cycling equation**: the formula (VO2 = 1.8·W·6.12/BM [kg·m/min] + 3.5 + 3.5, i.e. about 10.8·W/kg + 7 ml/kg/min) was **not verified** against ACSM GETP this session. Jurov 2023 uses it but does not print it.
- YMCA cycle test (Golding) and Fox 1973 single-stage equation: no error figures retrieved this session.
- No primary source retrieved for the HRmax prediction error. The commonly cited figures (220-age SD about 10–12 bpm; Tanaka 2001: 208 − 0.7·age; Gellish 2007; Nes 2013 HUNT: 211 − 0.64·age) are unverified here.
- Cardiac drift: the rise in HR of about 10–15 bpm during prolonged constant-power exercise in heat or dehydration was not sourced this session. Apple does confirm heat, dehydration and caffeine bias HR-based estimates downward.
- No published validation was found of an HR–power method built from *free-living* smart-trainer rides, as opposed to protocolised tests.

## 6. Non-exercise estimates (HUNT/Nes, Jurca)

### Takeaway
Non-exercise models (age, sex, BMI or waist, resting HR, self-reported activity) give an SEE of about 5–6 ml/kg/min. That is not far from Apple Watch's real-world error. They are useful as a cold-start prior and predict mortality, but they cannot track training-induced change.

### Cited Findings
- Nes et al., Med Sci Sports Exerc 2011;43(11):2024–2030 (HUNT Fitness Study; n = 4,637 healthy adults with directly measured VO2peak): the non-exercise model (age, BMI or waist, resting HR, physical activity index) had SEE 5.70 (men) and 5.14 (women) ml/kg/min. The authors call it "fairly accurate." — [search abstract](https://searchworks.jioinstitute.edu.in/articles/cmedm__21502897); [NTNU CERG fitness calculator](https://ntnu.edu/cerg/vo2max)
- One secondary teaching source quotes the male SEE as ±5.8, which conflicts slightly with 5.70. — [chrisputa course notes](https://chrisputa.github.io/basics_exercise_physiology/lectures/lecture-5/)
- The HUNT non-exercise model predicts long-term mortality (Nes 2014; HUNT1 men n = 18,348, women n = 18,764) and CVD mortality independent of traditional risk factors (Nauman 2017). — [PubMed 24576863](https://pubmed.ncbi.nlm.nih.gov/24576863/); [Apple white paper 2026](https://www.apple.com/health/pdf/Using_Apple_Watch_and_iPhone_to_estimate_Cardio_Fitness_with_VO2_max.pdf)
- HealthKit has a dedicated `predictionNonExercise` test type for such values. — [Apple docs](https://developer.apple.com/documentation/healthkit/hkvo2maxtesttype)

### Inferences
- An app can show a HUNT-style estimate at onboarding, using resting HR from HealthKit plus age, sex, waist or BMI and activity. Clearly label it as non-exercise and replace it once trainer data exists.

### Gaps
- Jurca et al. (2005) non-exercise model: no error figures retrieved this session.
- The exact HUNT regression coefficients were not retrieved. They are available through the NTNU calculator page and the 2011 paper.

## 7. Tracking change reliably

### Takeaway
Real training-induced change is about 5–10% over 6–12 weeks. Single-measurement error is about 2–3% for lab CPET, about 4–8% within-person SD for Apple Watch (median to 90th percentile), and roughly 10–20% for submaximal cycle tests. So trends over several estimates, or a precise trainer-native marker (peak power, or HR at a fixed submaximal power), are needed to detect change. HR at a fixed wattage is a sensitive day-to-day fitness marker on a smart trainer, but confounders (heat, hydration, caffeine, fatigue, drift) must be controlled.

### Cited Findings
- Lab VO2max test–retest CV is about 1.2% in trained men (range 0–4.4%), and the 2–3% band is used as the expected range. — [PMC7888616](https://pmc.ncbi.nlm.nih.gov/articles/PMC7888616); [PMC10532016](https://pmc.ncbi.nlm.nih.gov/articles/PMC10532016)
- Peak power from an incremental test has CV about 0.9% (Hopkins 2001 meta-analysis). — [Sports Med 2001](https://link.springer.com/article/10.2165/00007256-200131030-00005)
- Apple Watch within-user SD of estimates: median 1.3 ml/kg/min (3.9%), 90th percentile 2.9 (7.8%); ICC 0.93 across estimates at least 28 days apart. Accuracy improves with more frequent outdoor workouts, higher exertion and wearing the watch all day. — [Apple white paper 2026](https://www.apple.com/health/pdf/Using_Apple_Watch_and_iPhone_to_estimate_Cardio_Fitness_with_VO2_max.pdf)
- Caserman ICC(2,1) vs lab was only 0.47, and Lambe could not assess within-person reliability (single estimate). — [PMC11325102](https://pmc.ncbi.nlm.nih.gov/articles/PMC11325102); [PMC12080799](https://pmc.ncbi.nlm.nih.gov/articles/PMC12080799/)
- Submaximal cycle tests may show false change: the Åstrand test showed improvement in children with no measured change. It is "largely unknown" whether such tests track longitudinal change accurately. — [PMC8670613](https://pmc.ncbi.nlm.nih.gov/articles/PMC8670613/)
- Expected effect sizes: training gives about +5–10% in 6–12 weeks, and detraining can cause losses of up to 27% within 2–3 weeks. — [Apple white paper 2026](https://www.apple.com/health/pdf/Using_Apple_Watch_and_iPhone_to_estimate_Cardio_Fitness_with_VO2_max.pdf)
- HR-raising factors bias HR-based estimates (dehydration, caffeine, heat, altitude), and so does HR-limiting medication. — same source

### Inferences
- **Smallest worthwhile change.** Using Hopkins' convention of 0.2 × between-subject SD (about 8–10 ml/kg/min in Apple's cohorts), the SWC is about 2 ml/kg/min, or about 4–5%. This calculation is mine, not from a source.
- **Detection threshold.** Only CPET and peak-power ramp tests have noise below that SWC. A single passive HR-based estimate does not. Use rolling averages (for example over 4–6 qualifying sessions) or a regression slope over weeks, and show confidence bands.
- **Trainer-native marker.** HR at a standard power, such as a fixed 10-minute steady segment at a set wattage (or fixed % of FTP) done regularly in ERG mode, is cheap and precise. Fitness gains show as lower HR at the same watts.
- **Confounders.** Standardise room temperature and fan, time of day, caffeine, prior-day load, and use the same segment position in the ride, to limit drift. Use aerobic decoupling (HR:power drift over the second half vs the first) as a quality flag, not as fitness itself.
- **Recalibration.** Pair the passive marker with an occasional maximal ramp test (every 6–8 weeks) to recalibrate the absolute VO2max scale.

### Gaps
- No primary source was found that quantifies the test–retest reliability of "HR at fixed submaximal power" on smart trainers, or how its change maps onto VO2max change. Lamberts' LSCT (Lamberts Submaximal Cycle Test) literature would be the place to look; not retrieved.
- Day-to-day HR variability at fixed power (typically cited as about 2–4 bpm) is unverified here.
- No 2026 meta-analysis of wearable VO2max accuracy newer than Molina-Garcia 2022 was found.
