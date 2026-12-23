# Steering the oak after a pause

The [SwiftUI control test](../../../Game/Tests/PanelChecks.swift) passed at `473f2b8`. It drives buttons and drags in a private Mac test window. A timer provides synthetic gravity to the same session code used by iPhone. All steering traces replayed to the same events, positions and end states.

| Start | Steady after interruption | Live counter |
| --- | --- | --- |
| ![Start](Ready.png) | ![Steady check](Steady.png) | ![Live counter](Climbing.png) |

| Trial | Result |
| --- | --- |
| [No steering](Impact.csv) | Pause and resume preserved height. The first bough ended the attempt at 3.355 m on tick 328. |
| [Drag](Drag.csv) | Six changes of direction or release reached the crown on tick 1,500. Neutral ticks outside the drag gesture use the Mac key path. |
| [Simulated tilt](Tilt.csv) | Start without a neutral was rejected. An accidental drag was ignored. A stopped sensor paused the run at 0.128 m. Recalibrating from +3° to −6.2° let the same climb finish on tick 1,500 without scraping. |

All 1,500 tilt readings were measured and delivered before the tick consuming them. The age at that tick was 10.49 ms at the median and 14.44 ms at p95. The largest was 91.92 ms just before the interruption. The synthetic sample clock includes a deliberate 4 ms offset. This check says nothing about physical motion-to-screen latency.

The [log](checks.txt) covers 2,715 readout checks. Each was within 0.05 m of the current height. The decimal display changed 395 times and the parent session published 64 changes. The gauge, pause and retry all remained operable. [First pause](Paused.png) · [First impact](Impact.png) · [Crown](Crown.png). The stills redraw the current pose with the same control overlay. A visible fps value is a recent sample. Use a full frame audit for performance.

macOS emitted a sandbox extension warning for the temporary panel bundle. All six images and three recordings were readable and independently checked. The test uses its own preference domain. The path and random recording names have been replaced in the log.

## Why the tilt checkmark matters

A 4.9° change in the last calibration reading was enough to steer 242 mm sideways by 3 m at 100 Hz in the [earlier implementation](driftBefore.txt), even with the hand held still afterwards. The [retest](driftAfter.txt) now waits until the whole window lies within 1.5° of the time-weighted neutral. This leaves room inside the 2° dead zone. The four sensor rates also passed with a still hand and a 0.92° sinusoidal tremor.

The [calibration sweep](stillStart.txt) tried 240 starts. It accepted 120, deferred 120 and produced zero unintended steering from accepted steady holds. The [test source](../../../Game/Tests/TiltChecks.swift) covers timestamp order, gaps, flat posture and draw rates from 30 to 120 Hz. A real iPhone is still needed to measure sensor delay, thumb reach and comfort.

Repeat from [Game](../../../Game) with `Tools/panel.sh "$(mktemp -d)/controls"` on a Mac with a visible display. The panel runs its own input queue and mutes the final mixer.

## Can the same turn survive changing draw rates?

The [recorded synthetic trials](routes.txt) fed the [full steering and physics path](../../../Game/Tests/TiltRouteChecks.swift) with 972 phone motions. The three turns use finite hand speeds. Each stream ran against 120, 60 and 30 Hz drawing and a fourth uneven schedule, including five-tick gaps. All 5,782,864 simulation ticks agreed on steering, contacts and final state across schedules.

| Test | Clean finish | Recovered scrape | Collision |
| --- | ---: | ---: | ---: |
| Vary hold angle, tilt speed, sensor cadence and delivery delay | 324 | 0 | 0 |
| Release each turn up to 60 ms early or late and change lean by up to 0.7° | 324 | 0 | 0 |
| Widen to 130 ms and 1.5° | 233 | 59 | 32 |

In the widest range, the second fork caught 12 runs and the fourth caught 20. The simulated player made no corrections. First human tests should check these two turns for late release. The counts describe the fixed test grid only. They give no human failure probabilities.
