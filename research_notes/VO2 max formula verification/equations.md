# VO2max from cycle-ergometer peak power: equation verification

Compiled 2026-12-22. Every coefficient below is labelled with where it was seen:
- **PRIMARY**: seen in the original paper (abstract or full text / accepted manuscript).
- **SECONDARY**: seen only in a later peer-reviewed paper that cites it.
- **UNVERIFIED**: could not be confirmed in any peer-reviewed text.

Notation: W = peak power in watts, kg = body mass, age in years. "ml/kg/min" = ml O2·kg⁻¹·min⁻¹.

---

## 1. Storer, Davis & Caiozzo 1990

**Citation:** Storer TW, Davis JA, Caiozzo VJ. Accurate prediction of VO2max in cycle ergometry. *Med Sci Sports Exerc* 1990;22(5):704–712. PMID 2233211.
**Source read:** the full abstract, via the Europe PMC REST API (https://www.ebi.ac.uk/europepmc/webservices/rest/search?query=EXT_ID:2233211&resultType=core). PubMed's own page sat behind a cookie wall. The full text is paywalled and was not read.
**Coefficient status:** PRIMARY (in the abstract).

Quoted verbatim from the abstract:
> "healthy, sedentary males (N = 115) and females (N = 116), aged 20-70 yr, were given a 15 W.min-1 CE GXT. The following multiple linear regression equations which predict VO2max (ml.min-1) from the independent variables of Wmax (W), body weight (kg), and age (yr) were derived from our subjects:
> Males: Y = 10.51 (W) + 6.35 (kg) - 10.49 (yr) + 519.3 ml.min-1; R = 0.939, SEE = 212 ml.min-1.
> Females: Y = 9.39 (W) + 7.7 (kg) - 5.88 (yr) + 136.7 ml.min-1; R = 0.932, SEE = 147 ml.min-1
> Using the 95% confidence limits as examples of worst case errors, our equations predict VO2max to within 10% of its true value. Internal (double cross-validation) and external cross-validation analyses yielded r values ranging between 0.920 and 0.950"

- **Units:** the output is ABSOLUTE VO2max in ml/min. Divide by body mass to get ml/kg/min.
- **SEE:** 212 ml/min for men and 147 ml/min for women. For a 75 kg man that is about 2.8 ml/kg/min; for a 65 kg woman about 2.3 ml/kg/min. Jurov 2023 (Frontiers, Table 2, SECONDARY) gives the sample means as 2773.5 ± 603.3 ml/min for men and 1612.1 ± 393.8 ml/min for women, which makes the SEE about 7.6% (men) and 9.1% (women) of the mean.
- **Sample:** healthy, sedentary, non-smoking adults aged 20–70. Jurov's Table 2 says ages were "evenly distributed" and gives n = 115 men and 114 women; the abstract says 116 women.
- **Protocol:** a cycle-ergometer graded exercise test ramping at 15 W/min. Jurov's Table 2 says it started at 0 W (SECONDARY). **Not verified:** the cadence, how Wmax was defined (power at exhaustion or last completed minute), and the ergometer type. These are in the paywalled full text.
- **Typo warning:** Jurov 2023 (Frontiers, Table 1) misprints the Storer equations: the age term has a "+" sign and the units are labelled ml/kg/min. The abstract has −10.49 and −5.88, and the output is ml/min. Do not copy the equations from Jurov.

**Later cross-validations:**
- Malek MH et al. *Med Sci Sports Exerc* 2004;36:1427–1432 (abstract read via Europe PMC, PMID 15292753). The sample was 142 aerobically trained adults (93 men aged 39.0 ± 11.1; 49 women aged 39.7 ± 10.1) doing a maximal cycle test, and 18 equations were compared. "the two equations using age, body weight, and the power output achieved at VO2max as predictor variables had the lowest SEE (7.7-9.8% of actual VO2max) and TE (10-12% of actual VO2max) values and are recommended". Every equation had a significant constant error. The abstract does not name the two equations, but Jurov 2023 (Frontiers) states that Storer was the most accurate equation in Malek 2004.
- Jurov I, Cvijić M, Toplišek J. *Front Physiol* 2023;14:987006, PMC9939680 (full text read). The sample was 580 competitive cyclists (496 men, mean age 17.1; 84 women, mean age 20.2) on ramps of 15 or 20 W/min. In men, Storer **overpredicted** by 10.1 ml/kg/min (predicted 73.6 vs measured 63.4), with SEE 4.0 ml/kg/min, r = 0.68 and ICC 0.26. In women, it overpredicted by 2.1, with SEE 3.2, r = 0.89 and ICC 0.86. A likely contributor in the men is that most were tested at 20 W/min, which is faster than Storer's 15 W/min and inflates Wpeak (see section 6).

**Limitations:** the derivation sample was sedentary, so the equation is extrapolated for very fit users. The ramp is fixed at 15 W/min. The cadence and Wmax definition were not verified.

---

## 2. FRIEND cycle-ergometry equation (Kokkinos et al. 2018, not 2017)

**Citation:** Kokkinos P, Kaminsky LA, Arena R, Zhang J, Myers J. A new generalized cycle ergometry equation for predicting maximal oxygen uptake: FRIEND. *Eur J Prev Cardiol* 2018;25(10):1077–1082. doi:10.1177/2047487318772667. PMID 29692203. The task brief says 2017; the paper is 2018. The 2017 FRIEND equation in *Am J Cardiol* is for the treadmill.
**Sources read:** the abstract (Europe PMC), and the full **accepted manuscript** ("VO2_Predicted-FRIEND-BIKE-EJPC-3-29-2018-REVISED.docx") from the University of Illinois Chicago institutional repository (https://indigo.uic.edu/articles/journal_contribution/…/10755203; file https://ndownloader.figshare.com/files/19266638).
**Coefficient status:** PRIMARY (abstract and accepted manuscript).

Quoted from the manuscript:
> "Male: 1.76 * [Watts*6.12/body weight (kg)] +3.5
> Female: 1.65 * [Watts*6.12/body weight (kg)] +3.5
> The non-gender-specific equation: VO2 max in ml O2●kg-1●min-1= 1.74* [Watts*6.12/body weight (kg)] +3.5"

- **Units:** the output is ml/kg/min. "Watts × 6.12 / kg" is work rate in kg·m/min per kg of body mass. In simpler terms, the general equation is about 10.65 × (W/kg) + 3.5. The sex-specific versions are 10.77 × (W/kg) + 3.5 for men and 10.10 × (W/kg) + 3.5 for women.
- **Sample:** 5,100 people (3,378 men, mean age 35.9 ± 12.1; 1,722 women, mean age 47.5 ± 14.0), aged 18–87. Overall mean weight was 81.5 kg and BMI 26.6; 40.2% were overweight and 17.2% obese. The tests came from eight CPX labs in the US, the Netherlands and Spain. Excluded: cancer, CVD, COPD, CKD, PAD, age under 18, or peak RER below 1.0. Measured mean VO2max was 42.43 ± 9.57 in men and 23.25 ± 10.01 in women. The women's value is low and reflects an older group.
- **Model building:** the equation was fit on a 70% random sample within age strata and validated on the other 30%. Age was dropped because its contribution was small (coefficient 0.010).
- **Accuracy:** **No SEE or r is reported.** Only the mean relative bias is given:
  - General equation: +0.51% overall, −0.78% in men, +3.04% in women.
  - Sex-specific equations: +0.26% in men, −1.37% in women.
  - ACSM equation on the same data: +15.46% overall, +11.23% in men, +23.77% in women.
  - The bias "SD" values (e.g. 0.11%) look like standard errors, not individual-level spread. The SD of predicted values (about 9–13 ml/kg/min) tracks the SD of measured values. Individual-level error is therefore **not quantified** in this paper.
- **Protocol:** **not specified.** "Although some variations in laboratory equipment, protocols, and procedures existed…" and "the choice of … protocols … were specific to each laboratory." The ramp or step rate is unknown and mixed.
- **Validations:**
  - Jurov 2023 (Frontiers, competitive cyclists): FRIEND overpredicted by 3.6 ml/kg/min in men (SEE 4.0, r = 0.68, 95% limits of agreement −15.5 to +8.3) and by 1.1 in women (SEE 3.1, r = 0.90, limits of agreement −16.8 to +14.6). It had the smallest constant error of the four equations tested.
  - Kokkinos 2020, *Am J Cardiol* 128:7–11 (abstract only): FRIEND was better than ACSM in heart-failure cohorts.
- **Limitations:** the protocol is undefined; there is no age term; individual-level SEE is not published; the data are clinical and lab-referred; the population is mostly white (4,617 of 5,100).

---

## 3. ACSM leg-cycle metabolic equation

**Current form:** VO2 (ml/kg/min) = 1.8 × WR / BM + 3.5 + 3.5, which is the same as 1.8 × WR / BM + 7. WR is work rate in kg·m/min (1 W ≈ 6.12 kg·m/min) and BM is body mass in kg.
- **Origin:** the peer-reviewed source is Swain DP. *Sports Med* 2000;30(1):17–22 (PMID 10907754). Its abstract (read) says "a new standardised equation has been developed and adopted by the ACSM … especially useful for improving the accuracy of VO2 estimates during low intensity leg cycle ergometry." The coefficients are not in the abstract.
- **Status of the coefficients:** SECONDARY. They were seen in the `whippr` R package documentation (https://rdrr.io/cran/whippr/man/acsm_vo2.html), which cites Swain 2000 Eq. 2 as "7 + 1.8 * work rate / body mass", most accurate at 50–60 rpm. They are also implied by Kokkinos 2018's ACSM correction formula. ACSM's *Guidelines* (a book) were not read.
- **Stated valid range of 50–200 W (300–1,200 kg·m/min):** SECONDARY only. It appears in ACSM teaching material and search snippets, not in a primary text I could open. Treat it as conventional ACSM guidance.
- **What it was built for:** steady-state, **submaximal** exercise in young adults. Lang 1992, *MSSE* 24:272–276, tested 60 men aged 19–39 at 30–150 W. Latin & Berg 1994, *MSSE* 26:642–646, tested young women.
- **Documented bias when applied to peak power:** in FRIEND (Kokkinos 2018, primary) ACSM **overestimated** VO2max by 15.46% overall, 11.23% in men and 23.77% in women. Jurov 2023 (Life, primary) found the opposite in competitive cyclists: ACSM **underestimated** by 11.5% in men, 15.0% in women and 12.0% overall. The direction of the bias depends on the population and the protocol.
- **Verdict:** do not use ACSM to estimate VO2max from peak power.

---

## 4. Hawley & Noakes 1992

**Citation:** Hawley JA, Noakes TD. Peak power output predicts maximal oxygen uptake and performance time in trained cyclists. *Eur J Appl Physiol Occup Physiol* 1992;65:79–83. doi:10.1007/BF01466278. PMID 1505544.
**Source read:** the abstract only (Europe PMC). Springer is paywalled, Semantic Scholar lists it as "CLOSED", and Unpaywall found no open-access copy.
- **From the abstract (PRIMARY):** 100 trained cyclists (54 men, 46 women). The Wpeak–VO2max correlation was r = 0.97 (Wpeak "explained 94% of the variance"). The abstract gives **no equation**.
- **Equation:** VO2max = 0.01141 × Wmax + 0.435. This is SECONDARY, seen in Faria EW, Parker DL, Faria IE. The science of cycling, part 1. *Sports Med* 2005;35(4):285–312 (read via a copy at physiovelo.com/wp-content/uploads/2016/11/The-Science-of-Cycling-Part-1.pdf). Faria quotes it without units. The output is L/min by implication (a 300 W rider gives 3.86 L/min). In Faria's text, Wmax is defined by the protocol of the Padilla study they were describing ("highest work-load maintained for a complete 4-minute period"), **not** Hawley's own protocol.
- **SEE:** about 6%, SECONDARY, as stated by Lamberts et al. 2012 (below).
- **Protocol:** Lamberts 2012 calls Hawley's protocol a "stepwise" one (SECONDARY). The commonly cited version is: start at 3.33 W/kg for 150 s, increase by 50 W, then 25 W every 150 s. That works out to about 10 W/min. This is **UNVERIFIED** and was found only in non-peer-reviewed web pages.
- **Limitations:** trained cyclists only; the protocol is a stepwise test that is hard to reproduce exactly; the coefficients were not seen in the primary paper.

### Related, verified in full text: Lamberts, Lambert, Swart & Noakes 2012
**Citation:** Allometric scaling of peak power output accurately predicts time trial performance and maximal oxygen consumption in trained cyclists. *Br J Sports Med* 2012;46:36–41. doi:10.1136/bjsm.2010.083071. Read as the publisher PDF ("Downloaded from bjsm.bmj.com") posted at forum.trainerroad.com/forum/uploads/short-url/uYwv489owvRXeTseOQFR258PXpg.pdf. **PRIMARY.**
- **Sample:** 45 trained men aged 32 ± 6 (range 20–45), 76.8 ± 7.5 kg, PPO 381 ± 42 W, VO2max 57.3 ± 6.2 ml/kg/min.
- **Protocol:** on a **Computrainer smart trainer**. Start at 2.50 W/kg, then a continuous ramp of **20 W/min**. The test ended when the rider could not hold more than 70 rpm. PPO = mean power over the final minute. VO2max = highest 30-s value.
- **Equations:**
  - "VO2max (l/min) = [0.01251 × PPO (W)] – 0.3680", SEE 0.15 l/min, r = 0.96
  - "VO2max (ml/min/kg) = [10.97 × PPO (W/kg)] + 2.598", SEE 2.16 ml/min/kg, r = 0.94
- **Relevance:** this is the closest published match to a consumer smart-trainer ramp test, but only for trained men.

---

## 5. Jurov, Toplišek & Cvijić 2023 (cyclist-specific equations)

**Citation:** Prediction of maximal oxygen consumption in cycle ergometry in competitive cyclists. *Life (Basel)* 2023;13(1):160. doi:10.3390/life13010160. PMC9866134. Full text read via the Europe PMC full-text XML. **PRIMARY.**

From Table 1 (ml/kg/min; PO = maximal power output in W, BW = body weight in kg):
> male cyclists: 0.10 × PO − 0.60 × BW + 64.21
> female cyclists: 0.13 × PO − 0.83 × BW + 64.02
> gender non-specific: 0.12 × PO − 0.65 × BW + 59.78

- **Fit:** R² = 0.456 (men), 0.671 (women), 0.589 (combined). The paper says SEE was calculated, but **no SEE value is reported** in the text or tables I read; Figure 2 shows it only graphically.
- **Bias:** the new equation's bias was −0.19% (men), 0.00% (women) and −1.04% (all). ACSM's was −11.5%, −15.0% and −12.0%.
- **Sample:** 496 male and 84 female competitive road cyclists, all white, from Slovenian teams.
  - Men: mean age **17.1 ± 2.7**, 66.7 kg, PPO 394 W (5.90 W/kg), VO2max 63.4.
  - Women: age 20.2 ± 5.6, PPO 296 W (5.19 W/kg), VO2max 54.8.
- **Protocol:** a modified Conconi test on a Cyclus 2 ergometer. Riders under 17 or under 50 kg started at 60 W and added 15 W/min. Everyone else started at 100 W and added 20 W/min. The test stopped at exhaustion or when cadence fell below 60 rpm. VO2max = highest 5 s in the last 30 s. A plateau and RER ≥ 1.0 were required.
- **Limitations:** mostly juniors and elite riders, with a narrow fitness range. The equation is linear in absolute W with a negative mass term, so it should not be extrapolated to recreational adults. It mixes two ramp rates, has no age term, and includes only white riders. **Not suitable for the target app population.**

---

## 6. Ramp rate, peak power, and reference values

### Ramp rate changes Wpeak but not VO2max
- **Buchfuhrer et al. 1983**, *J Appl Physiol* 55:1558–1564 (abstract, PRIMARY). Cycle increments of 15, 30 and 60 W/min were tested. "VO2 max was significantly higher on tests where the increment magnitude was large enough to induce test durations of 8-17 min"; the authors recommend about 10 minutes to exhaustion.
- **Zhang et al. 1991**, *MSSE* 23:625–630 (abstract, PRIMARY). A ramp and 1-, 2- and 3-minute steps with the **same overall rate** gave the same VO2max and the same "maximal work rate". The **mean W/min** is what matters, not whether the test is a smooth ramp or steps.
- **Adami et al. 2013**, *Eur J Appl Physiol* 113:2647–2653 (abstract, PRIMARY). Six tests with 25 W steps lasting 15–180 s: "VO2max was the same in all tests; Wpeak was significantly lower the longer the step duration". This fits Morton's model, in which Wpeak depends on mean ramp slope, critical power and W′. The starting load mainly changes test duration.
- **Michalik et al. 2019**, *IJERPH* 16:3934 (abstract, PRIMARY). In 20 active men, a ramp of 0.556 W/s (33.3 W/min) gave a Wpeak **51.7 W higher** than 0.278 W/s (16.7 W/min).
  - Fed into Storer's male equation, that is about +540 ml/min, or about +7 ml/kg/min at 75 kg.
  - This is the core reason **an equation is only valid at its derivation ramp rate**.
- **Luttikholt & Jones 2022**, *Eur J Appl Physiol* 122:757–768 (abstract, PRIMARY). In a model of 36 test designs, a difference of 5 W in increment or 1 minute in stage length already gives a significantly different Wpeak. At the same increment-to-duration ratio, shorter stages give a higher Wpeak.

### FRIEND cycle reference values (for showing users a percentile)
- **Kaminsky, Imboden, Arena & Myers 2017**, *Mayo Clin Proc* 92(2):228–233, PMID 27938891. Abstract only (PRIMARY); the full text is paywalled behind a 403 and a captcha.
  - 4,494 maximal cycle tests (RER ≥ 1.1) from 10 US labs, ages 20–79.
  - **50th percentile:** men 41.9 and women 31.0 ml/kg/min at ages 20–29, falling to 19.5 and 14.8 at ages 70–79. The decline is about 10% per decade.
  - The full percentile table could not be accessed.
- **Kaminsky et al. 2022 update**, *Mayo Clin Proc* 97(2):285–293, PMID 34809986.
  - Abstract (PRIMARY): 6,101 cycle tests from 34 labs, ages 20–89. The "updated cycling standards were generally comparable to the original 2017 standards". Cycle values decline about 16.4% (4.3 ml/kg/min) per decade.
  - The publisher PDF is open access according to Unpaywall, but it returned 403 to automated fetches. The table below was taken from the Wikipedia reproduction ("VO2 max" article, citing Kaminsky 2022), so it is **SECONDARY: check it against the paper's table before shipping.**

Cycle ergometer VO2max percentiles, ml/kg/min (Kaminsky 2022 via Wikipedia):

| %ile | M 20–29 | M 30–39 | M 40–49 | M 50–59 | M 60–69 | M 70–79 | M 80–89 | F 20–29 | F 30–39 | F 40–49 | F 50–59 | F 60–69 | F 70–79 | F 80–89 |
|---|---|---|---|---|---|---|---|---|---|---|---|---|---|---|
| 90 | 62.2 | 50.5 | 41.9 | 37.1 | 31.4 | 26.2 | 18.7 | 46.0 | 32.0 | 27.3 | 22.4 | 20.3 | 18.0 | 18.1 |
| 80 | 57.0 | 39.0 | 35.1 | 31.6 | 27.0 | 22.6 | 17.3 | 40.9 | 27.0 | 23.5 | 20.4 | 18.5 | 16.8 | 14.3 |
| 70 | 52.8 | 35.5 | 31.4 | 28.4 | 24.5 | 20.6 | 16.2 | 37.5 | 24.5 | 21.8 | 18.9 | 17.4 | 15.9 | 12.9 |
| 60 | 48.3 | 31.6 | 29.0 | 26.3 | 23.3 | 19.4 | 14.6 | 34.3 | 22.9 | 20.3 | 17.8 | 16.4 | 15.0 | 11.3 |
| 50 | 44.0 | 30.2 | 27.4 | 24.5 | 21.7 | 18.3 | 13.2 | 31.6 | 21.6 | 18.8 | 16.9 | 15.7 | 14.5 | 10.9 |
| 40 | 40.8 | 27.9 | 25.4 | 23.1 | 20.7 | 17.1 | 12.2 | 28.9 | 19.9 | 17.9 | 16.1 | 15.0 | 13.6 | 10.1 |
| 30 | 37.4 | 25.7 | 23.8 | 22.0 | 19.1 | 16.0 | 11.1 | 25.6 | 18.6 | 16.6 | 15.2 | 14.2 | 12.9 | 9.4 |
| 20 | 34.5 | 22.6 | 21.9 | 20.2 | 17.5 | 14.7 | 9.7 | 21.9 | 17.0 | 15.4 | 14.3 | 13.4 | 12.0 | 8.7 |
| 10 | 28.8 | 19.1 | 19.8 | 17.2 | 14.7 | 11.0 | 8.4 | 18.8 | 15.0 | 13.7 | 13.0 | 12.2 | 10.7 | 7.8 |

**Caution:** the 20–29 values for both sexes are well above the 30–39 values (men 44.0 vs 30.2 at the median). This looks like a sampling artefact, likely a young cohort from university labs. US clinical-lab cycle norms also sit well below what fit recreational cyclists reach on a bike they are used to.

---

## Worked comparison (my own arithmetic, for sanity checks)

| Case | Storer | FRIEND general / sex-specific | ACSM | Hawley* | Lamberts | Jurov |
|---|---|---|---|---|---|---|
| Man, 40 y, 75 kg, Wpeak 250 W | 3203 ml/min = **42.7** | 39.0 / 39.4 | 43.7 | 43.8 | 36.8 | 44.2 |
| Woman, 50 y, 65 kg, Wpeak 160 W | 1846 ml/min = **28.4** | 29.7 / 28.4 | 34.1 | 34.8 | 25.1 | 30.9 |
| Man, 30 y, 70 kg, Wpeak 350 W | 4328 ml/min = **61.8** | 56.7 / 57.4 | 62.1 | 63.3 | 57.3 | 57.2 |

Values are ml/kg/min unless stated. *Hawley coefficients are SECONDARY only.

---

## Recommendation for an Apple Watch + smart trainer app (recreational adults, all ages, both sexes)

1. **Primary equation: Storer 1990, sex-specific, with the app running a 15 W/min ramp.**
   - Men: VO2max (ml/min) = 10.51·W + 6.35·kg − 10.49·age + 519.3
   - Women: VO2max (ml/min) = 9.39·W + 7.7·kg − 5.88·age + 136.7
   - Divide by kg to get ml/kg/min.
   - **Why this one:** it is the only general-population equation with a **published, reproducible protocol** (15 W/min) and a published individual-level SEE. It was derived on both sexes across ages 20–70 and includes age. It was externally cross-validated (Malek 2004: lowest SEE, 7.7–9.8%, among 18 equations in trained adults).
   - **Why not FRIEND as primary:** FRIEND has more data, but the ramp rates behind it are unknown and mixed, and no individual-level SEE is published. The app therefore cannot match its protocol or state its error honestly.
2. **Secondary check: the FRIEND sex-specific equation**, 1.76 (men) or 1.65 (women) × (W·6.12/kg) + 3.5.
   - Compute it in the background. If it disagrees with Storer by more than about 10%, flag the result as low-confidence. Typically that means a very fit user, an extreme body mass, or a test that ended early.
   - Do not show users two numbers.
3. **Do not use:**
   - ACSM: it is submaximal and steady-state, with ±12–24% bias at peak.
   - Jurov: built on junior and elite cyclists.
   - Hawley: trained cyclists only, a stepwise protocol, and coefficients not verified.
   - Lamberts: trained men only, 20 W/min. It is worth noting only as a possible "trained cyclist mode" that would need the 20 W/min protocol.
4. **Protocol to match Storer:**
   - ERG mode with a linear ramp that adds 15 W every minute. Smooth increments, e.g. +1 W every 4 s or +0.25 W/s, are equivalent to 1-minute steps at the same mean rate (Zhang 1991).
   - Storer reportedly started at 0 W (SECONDARY). For fit users the starting load can be raised so the ramp lasts about 8–12 minutes (Buchfuhrer 1983). Adami 2013 indicates Wpeak depends mainly on ramp slope, so a higher start should change Wpeak little. That is a reasoned inference, not validated for the Storer equation.
   - Do **not** change the slope.
   - Ask for a steady cadence, e.g. 70–90 rpm (Storer's cadence is unverified). End the test when cadence stays below 60 rpm (the Jurov criterion) or the user stops.
   - Wpeak = mean power of the final 60 s or the power at termination, applied consistently. Storer's exact definition is unverified, and on a 15 W/min ramp the two differ by about 7.5 W, or about 1 ml/kg/min.
   - Use the Watch only for HR and effort checks: peak HR versus age-predicted maximum as a soft check of maximal effort. Without gas analysis, RER cannot be confirmed.
5. **Presenting uncertainty:**
   - Show the estimate rounded to whole ml/kg/min with a band of about ±2 SEE, i.e. ±424 ml/min (men) or ±294 ml/min (women), divided by body mass. That is roughly ±5–6 ml/kg/min. Storer itself states "within 10%" at its 95% limits.
   - Label it "estimated VO2max (cycling)". Say that cycle VO2max typically runs lower than treadmill VO2max in non-cyclists (about 22% on average per Kaminsky 2022, via Wikipedia), so it is not directly comparable with the Apple Watch "Cardio Fitness" number.
   - Widen the band or show a caveat when the test lasted under 8 or over 15 minutes, when age is outside 20–70, or when Storer and FRIEND disagree by more than 10%.
   - Show the FRIEND cycle percentile band (e.g. "around the 60th–70th percentile for men 40–49") rather than a precise rank, and verify that table against the primary paper first.
   - Track trends from repeated tests on the same protocol and trainer. Within-person change is more trustworthy than the absolute value.

## Not verified
- Storer: cadence, starting load (0 W is secondary), Wmax definition, and ergometer type. The full text is paywalled.
- Hawley & Noakes: the equation (0.01141·W + 0.435, L/min) and the protocol. The paper is closed access; the equation was seen only in Faria 2005, the SEE of about 6% only in Lamberts 2012.
- ACSM: the 1.8 coefficient and the 50–200 W range. Seen only in secondary or teaching sources; Swain 2000 and ACSM's *Guidelines* were not read.
- FRIEND 2018: there is no individual SEE in the paper, and the protocols are unspecified.
- Jurov Life 2023: the numeric SEE is not reported.
- Kaminsky 2017 cycle percentile table: not accessible; only the medians for ages 20–29 and 70–79 come from the abstract. The 2022 table is secondary (Wikipedia).
