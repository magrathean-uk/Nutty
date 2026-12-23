# Mac buttons, drag and simulated gravity

The [panel test](../../../Game/Tests/PanelChecks.swift) passed on the M3 Pro at revision `c285a69`. It posts events only to its own non-activating window. The view runs SwiftUI, Metal, the 120 Hz movement loop and the muted audio graph. These images redraw the current pose at 960 × 1,660 and place the same SwiftUI overlay on it. They do not capture the desktop. The counter in one frame is a one-second sample.

| Ready | Steering | Paused |
| --- | --- | --- |
| ![Ready](Ready.png) | ![Steering](Climbing.png) | ![Paused](Paused.png) |

| At the branch | At the top |
| --- | --- |
| ![Impact](Impact.png) | ![Crown](Crown.png) |

The test clicked the frame counter, changed the request to 120 Hz, started the climb and paused. It checked that height held still and the menu requested 30 Hz before resuming.

| Run | What the test did | Result |
| --- | --- | --- |
| [Impact](Impact.csv) | Resume with neutral input | First hit at 3.355287 m, tick 328. |
| [Drag](Drag.csv) | Click Climb again, move the mouse left, right and left, releasing between turns | 18 m in 1,500 ticks. Of those, 396 used the drag. The other 1,104 used the idle keyboard path. |
| [Synthetic tilt](Tilt.csv) | Reject a start without a neutral. Calibrate at 3°, ignore stray drag, cut the sample stream, check the automatic pause, then resume with a new neutral at −6.2°. | 18 m in 1,500 ticks with no scrape. Every consumed reading had arrived before its movement tick. |

The test delivered simulated gravity on a nominal 100 Hz timer on the main queue. It allowed 4 ms for sample delivery, a 145°/s turn limit and 0.2° of wobble. Sample age at consumption was 9.92 ms at the median and 13.62 ms at p95, reaching 89.93 ms during the forced interruption. These figures include the timing chosen by the test. They cannot estimate a real sensor's latency. The [log](checks.txt) includes the three successful replay checks.

Run `Tools/panel.sh /tmp/nutty-panel` from Game with a fresh absolute output path. The test uses a separate bundle ID and private best score. Physical Core Motion, arm comfort and screen response remain unmeasured.
