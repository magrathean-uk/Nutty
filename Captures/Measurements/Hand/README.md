# The turn that arrived between frames

A 60 Hz draw usually covers two 120 Hz physics steps. Say the first step is due at 8.33 ms, the key arrives at 12 ms and the second step is due at 16.67 ms. Giving both steps the latest key changes history. A short press and release can also vanish if both happen before the draw.

The [input queue](../../../Game/Sources/HandSteering.swift) keeps each change until the first eligible step. This matches the rule already applied to [tilt](../Controls2/README.md). A controller value enters the queue when the game polls it. Two displays may poll at different times. The test holds app arrival times fixed to isolate what happens afterwards.

## Same arrivals, same climb

The [test](../../../Game/Tests/HandChecks.swift) feeds each script to a reference game that draws every tick. It repeats the same events at 60 and 30 Hz and with two uneven draw schedules. The last schedule includes a twelve-tick gap. The test compares **all** selected demands, control sources, contacts and the final simulation state. The original policy is reconstructed on the same streams by applying the value at draw time to every outstanding tick.

| Draw schedule | Replays | Earlier policy changed contact outcome | Earlier policy changed summit versus collision | Queued policy differed from reference |
| --- | ---: | ---: | ---: | ---: |
| 60 Hz | 1,980 | 69 | 16 | 0 |
| 30 Hz | 1,980 | 222 | 86 | 0 |
| Uneven, up to 50 ms | 1,980 | 236 | 89 | 0 |
| Uneven, up to 100 ms | 1,980 | 404 | 142 | 0 |
| Total | 7,920 | 931 | 333 | 0 |

The outcome distinguishes the fork hit, a recovered scrape and a clean finish. The 333 finish changes are included in the 931. The four schedules cover 8,295,560 checked steps. The scripts deliberately include marginal turns, so the results are a stress test. They cannot predict human win rates. The gamepad and drag paths share the same turn strengths. Physical controller latency and remote behaviour remain untested.

[Raw results](retiming.txt) · [All controls and schedules](counts.csv) · [Simulation](../../../Game/Sources/Climb.swift)

The suite also checks the exact tick boundary, opposing keys, overlapping A and arrow presses, stick priority, dragging across zero, a 260 ms TV pulse expiring between steps, resetting on pause and retrying with a key already held. Reproduce with `Tools/test.sh` in [Game](../../../Game).
