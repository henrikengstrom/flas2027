# PRD 004: Workout cards

## Why

The start screen is the Zone 2 screen. The ramp test and the five VO2 max
workouts sit in rows below the Start button, out of sight, so VO2 max feels
like an add-on. A rider who comes for intervals can't find them. The rider
picks what to ride: Flås doesn't suggest a workout.

## What

One home screen, laid out like Apple's Workout app: a scrolling list of cards,
one per workout. Every workout is a peer.

```
┌───────────────────────┐
│ ◷     Flås        ⚙   │  history, settings
│ ● KICKR connected     │
│┌─────────────────────┐│
││ Zone 2          ⋯   ││
││ 80 MIN              ││  tap = start with the usual settings
││ Heart rate · 138    ││
│└─────────────────────┘│
│┌─────────────────────┐│
││ 4×4             ⋯   ││  ⋯ = that workout's options
││ 4 × 4 min · 250 W   ││
││ 3 days ago          ││
│└─────────────────────┘│
│  4×8 · 30/15 · 5×5 · Sprints
│  TEST                 │
│┌─────────────────────┐│
││ Ramp test           ││  tap = the test's page
││ VO2 max 44.2        ││
│└─────────────────────┘│
└───────────────────────┘
```

- **Order:** Zone 2, then 4×4, 4×8, 30/15, 5×5 with surges, Sprints (REHIT),
  then the ramp test under a small TEST label. The order is fixed.
- **Tap a workout card** to start it straight away, the way it ran last time:
  - **Zone 2:** the saved duration, hold mode and Zone 2 position.
  - **Intervals:** the level from progress, not easy. The safety check sheet
    comes first when the gate isn't `go`, as on the workout page today.
  - **Sprints**, when the trainer can't sprint: the tap opens the workout page,
    which explains why instead of starting.
- **The ⋯ button** opens that workout's options:
  - **Zone 2:** a new options page with duration, hold mode and Zone 2
    position, using the editors the start screen has today.
  - **Intervals:** the existing workout page (`WorkoutDetailView`), with
    level, easy run-through, who it's for, and Start.
- **The ramp test card** has no ⋯. Tapping it opens the existing ramp test
  page, because a test to exhaustion shouldn't start on one tap.
- **Card text:**
  - **Line 1:** the main number: Zone 2 minutes, or the main set with watts
    from `mainSet`. For the ramp test, the last VO2 max, or "Not done yet".
  - **Line 2:** for Zone 2, the hold mode and target heart rate; for the
    others, when you last did it ("3 days ago"), or nothing if never.
- **Toolbar:** History at top left (clock icon), Settings at top right (gear,
  as today). The RIDES row goes away.
- **Trainer line:** at the top of the list, so connection is visible before
  any tap.

## Non-goals

- No suggestions, plans or "today" card.
- No reordering or hiding cards.
- No change to the rides themselves, their screens, or progress.

## The builder's calls

- The card look within the theme (panel fill, ice for the main number, Exo 2).
  The ⋯ button is a round panel-coloured button, as in Apple's app.
- Accessibility labels: "Start Zone 2, 80 minutes" and "Zone 2 options".
- Demo screens: `start` shows the new home. Add `zone2options`. Retake the
  README's start screenshot.
