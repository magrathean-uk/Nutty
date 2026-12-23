# Four sustained climbs before the input and pose changes

The [earlier Mac package](../Oak/README.md) at `7a703bc` ran for 20 measured minutes in each condition. Each run used its own visible window on a 120 Hz M3 Pro Mac with macOS 27.3. The screen stayed on. The regular SwiftUI counter and the full audio graph ran with output muted. A repeating sequence includes a clean ascent, a recoverable scrape, a direct hit and another clean ascent. The two tall tests used the planned phone pixel count on this Mac.

**All four fell outside the duration targets.** Both 60 Hz averages round to 60. Both contain visible gaps. Most long intervals at this rate came after regular draws and predicted targets with completed GPU work. A faster shader alone cannot guarantee delivery. At 120 Hz the 6 ms GPU budget was also exceeded. [Budgets and interpretation](../../../12-Development-plan.md).

## Time inside the 20-minute window

| Run | Drawable | Hz | Samples | Mean fps | Missed / due | Worst minute | Adjacent | Max gap ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| [oakMac60](oakMac60/summary.txt) | 960 × 1660 | 60 | 1× | 59.9976 | 1320 / 72000 | 175 | 1 | 41.67 |
| [oakTall60](oakTall60/summary.txt) | 1206 × 2622 | 60 | 1× | 59.9951 | 513 / 72000 | 103 | 1 | 41.67 |
| [oakTall120](oakTall120/summary.txt) | 1206 × 2622 | 120 | 1× | 117.9792 | 2426 / 144000 | 239 | 27 | 33.33 |
| [oakMac120](oakMac120/summary.txt) | 960 × 1660 | 120 | 1× | 117.7452 | 2707 / 144000 | 385 | 14 | 41.67 |

Mean fps counts distinct presented scenes over their actual time span. Each slot uses a single fixed schedule for the full run. An extra frame cannot fill an earlier gap. The worst minute rolls one slot at a time. An adjacent miss follows another miss.

## Work per draw

| Per-pass data | Draw CPU p95 ms | GPU p95 ms | Draw to display p95 ms | Passes over CPU | Over GPU / passes | Peak MiB | Clean + recoveries + hits |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| [oakMac60](oakMac60/passes.csv) | 0.76 | 4.81 | 33.24 | 0 | [0 / 385](oakMac60/targets.txt) | 398.8 | 59 + 30 + 30 |
| [oakTall60](oakTall60/passes.csv) | 0.75 | 6.52 | 33.23 | 0 | [3 / 386](oakTall60/targets.txt) | 424.1 | 59 + 30 + 30 |
| [oakTall120](oakTall120/passes.csv) | 0.73 | 10.02 | 33.22 | 0 | [384 / 386](oakTall120/targets.txt) | 458.0 | 59 + 30 + 30 |
| [oakMac120](oakMac120/passes.csv) | 0.73 | 9.64 | 33.22 | 0 | [346 / 386](oakMac120/targets.txt) | 438.9 | 59 + 30 + 30 |

Draw CPU excludes the wait for a drawable and work outside the draw callback. The draw-to-display clock starts when the draw begins. Touch, sensor and controller latency start earlier. Per-pass counts include partial approaches. Completions include warm-up and the tail of capture.

## Where long intervals came from

| Intervals | Long | Long then short | Skipped | Draw gaps | Target gaps | Late GPU | Regular and ready | Long retries / retries | Drift, slots |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| [oakMac60](oakMac60/pacing.csv) | 2284 | 1734 | 1 | 2 | 2 | 0 | 2281 | 3 / 119 | 0.57 |
| [oakTall60](oakTall60/pacing.csv) | 1249 | 693 | 1 | 5 | 5 | 0 | 1243 | 5 / 119 | 0.62 |
| [oakTall120](oakTall120/pacing.csv) | 2399 | 0 | 1995 | 52 | 52 | 0 | 348 | 36 / 119 | 1.01 |
| [oakMac120](oakMac120/pacing.csv) | 2693 | 0 | 2194 | 45 | 41 | 0 | 438 | 20 / 119 | 1.25 |

Long intervals exceed 120% of the nominal period. Short intervals fall below 80%. A skipped serial means the presentations used non-consecutive submissions. Draw gaps, predicted target gaps and a GPU finish after the target can overlap. The regular and ready column counts consecutive submissions where the draw and predicted intervals were each within 20% of the expected period and the GPU finished by the predicted presentation. This narrows the explanation without identifying which system component held a frame. Drift is the estimated difference in schedule slots over the run. No score is corrected for drift.

## Does the motion advance with the screen?

The app recorded the raw position. The aligned column replays a proposed adjustment of the fractional position offline. No measured frame was changed. This comparison separates small variations in pose timing from stalls at presentation.

| Clock check | All raw | All aligned | Regular raw | Regular aligned | Near raw | Near aligned |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [oakMac60](oakMac60/pose-time.txt) | 8.298 | 8.331 | 0.145 | 0.055 | 8.304 | 8.331 |
| [oakTall60](oakTall60/pose-time.txt) | 0.238 | 0.072 | 0.150 | 0.045 | 0.270 | 0.083 |
| [oakTall120](oakTall120/pose-time.txt) | 0.285 | 0.063 | 0.236 | 0.059 | 0.247 | 0.059 |
| [oakMac120](oakMac120/pose-time.txt) | 0.760 | 0.097 | 0.636 | 0.090 | 0.780 | 0.094 |

Each value is the 95th percentile, in milliseconds, of the absolute difference between motion elapsed and the time between successive presentations. Regular intervals lie within 5% of nominal. Near samples end within 60 cm of a gate height. Intervals touching a restart, first held pose or terminal pose are left out of this clock comparison. They remain in the frame audit.

## What happened to a turn on the way to the screen?

Each pair gives p95 and worst. The [route replay](../../../Game/Tests/DeliveryChecks.swift) reruns the 120 Hz inputs and checks the recorded height of every submitted pose within 0.01 mm. The near column gives the vertical distance the climb advanced between two presentations in the same run when the second was near a fork. It excludes eye recoil. A dropped frame can make the next jump larger.

| Route replay | Heights | Near branches, mm | Turn, ms | Release, ms | Grip, ms | Impact, ms | Unshown events |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| [oakMac60](oakMac60/delivery.txt) | 72044 | 25.161 / 50.725 | 58.176 / 66.489 | 49.890 / 58.162 | 58.149 / 74.716 | 49.876 / 58.143 | 0 |
| [oakTall60](oakTall60/delivery.txt) | 72041 | 25.169 / 50.179 | 58.170 / 58.227 | 49.864 / 58.156 | 58.139 / 66.487 | 49.859 / 49.869 | 0 |
| [oakTall120](oakTall120/delivery.txt) | 144015 | 12.705 / 29.248 | 49.818 / 58.056 | 49.844 / 56.989 | 49.826 / 58.172 | 41.501 / 41.533 | 1 |
| [oakMac120](oakMac120/delivery.txt) | 144046 | 12.768 / 39.161 | 49.831 / 58.170 | 49.835 / 58.131 | 49.822 / 74.668 | 41.486 / 41.498 | 3 |

For event times, start at the simulation deadline for an actual change of steering or contact. Stop at the first presentation reaching or passing that tick in the same climb. A pose can start blending before this point. The calculation checks elapsed time against the raw clock. It leaves out the partly recorded first climb and deadlines in the last 100 ms. An unshown event means the run ended without a later displayed pose at or beyond its tick. This can happen when a terminal frame is dropped before a retry. It does not imply that a sound, branch collision or steering event went missing in the simulation.

These intervals exclude hand movement, sampling, input delivery, the delay to the next simulation step, sound output and panel scan-out. They describe the scripted route in a window. A physical latency test is still needed.

## Reproduction

In [Game](../../../Game), run `Tools/check-mixed.sh ../Captures/Measurements/ClockBase/oak*`. The [frame audit](../../../Game/Tools/verify-audit.py) runs before the [Swift pose check](../../../Game/Tests/PoseTimingChecks.swift). Each subfolder includes the original measurements compressed losslessly, the per-pass and pacing tables and the numerical checks. Files were verified against the source captures after decompression. The runs used 1× colour sampling, three drawables, memoryless depth and CAMetalDisplayLink at one requested frame of latency. This describes one computer under observed conditions. A physical iPhone test remains open.
