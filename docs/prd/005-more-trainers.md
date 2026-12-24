# PRD 005: More trainers

## Why

Flås was written for one bike, the KICKR BIKE SHIFT, but steers it over the standard Fitness Machine Service (FTMS). Most smart trainers speak it too. This adds the five most common families, picked from buyer's guides: no reliable sales or usage figures were found.

| Trainer | Control | Tested on hardware |
|---|---|---|
| Wahoo KICKR CORE / CORE 2 | FTMS | no |
| Wahoo KICKR V5 / V6 | FTMS (not confirmed per model) | no |
| Elite Avanti / Direto XR / Suito | FTMS | no |
| JetBlack Victory | FTMS | no |
| Tacx NEO 3M | FTMS | no |
| Tacx NEO 2T and older, Flow, Vortex | FE-C over Bluetooth | no |

The Tacx rows follow [Garmin's compatibility table](https://developer.garmin.com/tacx-trainer/overview). The FLUX S and FLUX 2 have FTMS as well.

## Design

- **Choosing a trainer.** Flås used to connect to the first FTMS machine it heard, which could be a neighbour's trainer or a treadmill. Now the rider picks once and Flås remembers it. Starting a ride with no trainer opens the picker first.
- **Finding trainers.** The scan takes every advertisement and `SensorKind` sorts them, because some Tacx trainers may not announce their control service. Treadmills and rowers are left out by their machine type.
- **Protocol.** FTMS where the trainer has it, else FE-C. FE-C has no handshake and no answers: a load is written, repeated every 10 s, and released with zero resistance.
- **Sprints.** Every trainer but the KICKR BIKE sprints on a simulated 8 % hill when it can. A grade is a physical load; "50 % resistance" differs per trainer. A sprint command that gets no answer is sent again before Flås gives up on resistance.
- **Cadence.** From a paired sensor, else the trainer, else the crank data some trainers send beside it. A trainer whose cadence has never been above 0 counts as having none. After 15 s of power without cadence, Flås tells the rider what they lose. A crank sensor that goes quiet reads 0 while it's connected, since many stop sending when the crank stops.
- **Ramp test without cadence.** A target counts toward the peak while the measured power is at least 90 % of it, but the peak is never more than the watts measured. The ramp ends when the rider taps Stop, or after 15 s under 75 % of the target.

## Non-goals

- Virtual shifting, Zwift Cog and Click, road feel.
- ANT+ (the watch has no open ANT+ radio), wheel-on calibration, Wahoo's pre-FTMS protocol.

## Hardware checks, per trainer

- [ ] It shows up in the picker, and Trainer test shows power and cadence.
- [ ] The Crown changes the ERG target; a Zone 2 ride and a 4×4 hold their watts.
- [ ] Sprints: the hill comes on, the Crown changes it, and ERG returns afterwards.
- [ ] Ending a ride lets go of the flywheel.
- [ ] Switching the trainer off and on mid-ride brings the load back.
