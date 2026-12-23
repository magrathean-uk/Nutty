# What reaches the screen on the Mac

**Keep 60 Hz as the default.** The [earlier Mac build](../Glide/README.md) averaged 59.998 fps over 20 minutes with a 1,206 × 2,622 drawable. 354 scheduled frames were missing and the longest gap reached 50.0 ms. Every run exceeded at least one frame-spacing limit. The [targets](../../../12-Development-plan.md) allow 72 misses at 60 Hz or 144 at 120 Hz. At most three or seven respectively may fall in a rolling minute. Two adjacent misses already put a run outside.

Revision `8624c0e`, macOS 27.3, M3 Pro and a 120 Hz display. The Mac window with its normal SwiftUI interface ran the clean ascent, recovery, direct hit and clean ascent in a loop. The full sound graph was active with its final mixer muted. The terminal screen advanced to a new run on the next draw. In normal play the result waits for a button press. The 1,206 × 2,622 tests model the phone’s pixel workload in a Mac window. All results in this report belong to this Mac. They predate the [new canopy, moving wood and cloud layer](../Wind/README.md).

Runs marked 1× use the normal single colour sample. A 4× run adds coverage samples for smoother edges. The [image comparison](../Oak/README.md) found about 20% less error in the changing picture with four samples at 60 Hz. Keep this setting for comparison until a device can sustain it. An [interrupted trial](../Interrupted/README.md) is excluded.

## Time inside the 20-minute window

| Run | Drawable | Hz | Samples | Mean fps | Missed / due | Worst minute | Adjacent | Max gap ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| [glideTall60](glideTall60/summary.txt) | 1206 × 2622 | 60 | 1× | 59.9985 | 354 / 72000 | 93 | 1 | 50.00 |
| [glideTall120](glideTall120/summary.txt) | 1206 × 2622 | 120 | 1× | 118.1885 | 2175 / 144000 | 405 | 169 | 66.67 |
| [glideMac60](glideMac60/summary.txt) | 960 × 1660 | 60 | 1× | 59.9943 | 462 / 72000 | 112 | 0 | 41.67 |

Mean fps counts distinct presented scenes over their actual time span. Each slot uses a single fixed schedule for the full run. An extra frame cannot fill an earlier gap. The worst minute rolls one slot at a time. An adjacent miss follows another miss.

## Work per draw

| Per-pass data | Draw CPU p95 ms | GPU p95 ms | Draw to display p95 ms | Passes over CPU | Over GPU / passes | Peak MiB | Clean + recoveries + hits |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| [glideTall60](glideTall60/passes.csv) | 0.73 | 6.40 | 33.23 | 0 | [6 / 386](glideTall60/targets.txt) | 423.7 | 59 + 30 + 30 |
| [glideTall120](glideTall120/passes.csv) | 0.71 | 10.30 | 33.23 | 0 | [367 / 386](glideTall120/targets.txt) | 467.9 | 59 + 30 + 30 |
| [glideMac60](glideMac60/passes.csv) | 0.73 | 5.01 | 33.24 | 0 | [3 / 386](glideMac60/targets.txt) | 411.1 | 59 + 30 + 30 |

Draw CPU excludes the wait for a drawable and work outside the draw callback. The draw-to-display clock starts when the draw begins. Touch, sensor and controller latency start earlier. Per-pass counts include partial approaches. Completions include warm-up and the tail of capture.

## Where long intervals came from

| Intervals | Long | Long then short | Skipped | Draw gaps | Target gaps | Late GPU | Regular and ready | Long retries / retries | Drift, slots |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| [glideTall60](glideTall60/pacing.csv) | 784 | 396 | 1 | 3 | 1 | 0 | 780 | 4 / 119 | 0.65 |
| [glideTall120](glideTall120/pacing.csv) | 2006 | 0 | 1435 | 151 | 149 | 50 | 368 | 34 / 119 | 1.23 |
| [glideMac60](glideMac60/pacing.csv) | 828 | 468 | 2 | 4 | 4 | 0 | 822 | 0 / 119 | 0.63 |

Long intervals exceed 120% of the nominal period. Short intervals fall below 80%. A skipped serial means the presentations used non-consecutive submissions. Draw gaps, predicted target gaps and a GPU finish after the target can overlap. The regular and ready column counts consecutive submissions where the draw and predicted intervals were each within 20% of the expected period and the GPU finished by the predicted presentation. This narrows the explanation without identifying which system component held a frame. Drift is the estimated difference in schedule slots over the run. No score is corrected for drift.

## Does the motion advance with the screen?

The Mac view can vary the fractional position between the last two simulated states by up to 1.875 ms. The aligned values below are the actual recorded poses. Raw timing uses the position before that adjustment in the same draw, with exactly the same presentation timestamps. The [earlier study](../ClockBase/README.md) reconstructed the idea from an older build. On regular presentations at 1,206 × 2,622 and 60 Hz, p95 timing error fell from 0.144 to 0.043 ms. A missed display interval still counts in the tables above.

| Clock check | All raw | All aligned | Regular raw | Regular aligned | Near raw | Near aligned |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [glideTall60](glideTall60/pose-time.txt) | 0.179 | 0.057 | 0.144 | 0.043 | 0.191 | 0.062 |
| [glideTall120](glideTall120/pose-time.txt) | 0.313 | 0.060 | 0.229 | 0.055 | 0.276 | 0.054 |
| [glideMac60](glideMac60/pose-time.txt) | 0.179 | 0.063 | 0.139 | 0.049 | 0.180 | 0.065 |

Each value is the 95th percentile, in milliseconds, of the absolute difference between motion elapsed and the time between successive presentations. Regular intervals lie within 5% of nominal. Near samples end within 60 cm of a gate height. Intervals touching a restart, first held pose or terminal pose are left out of this clock comparison. They remain in the frame audit.

## What happened to a turn on the way to the screen?

Each pair gives p95 and worst. The [route replay](../../../Game/Tests/DeliveryChecks.swift) reruns the 120 Hz inputs and checks the recorded height of every submitted pose within 0.01 mm. The near column gives the vertical distance the climb advanced between two presentations in the same run when the second was near a fork. It excludes eye recoil. A dropped frame can make the next jump larger.

| Route replay | Heights | Near branches, mm | Turn, ms | Release, ms | Grip, ms | Impact, ms | Unshown events |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| [glideTall60](glideTall60/delivery.txt) | 72045 | 25.034 / 36.619 | 58.172 / 66.477 | 49.856 / 53.491 | 58.129 / 66.464 | 49.874 / 49.877 | 0 |
| [glideTall120](glideTall120/delivery.txt) | 143800 | 12.550 / 137.605 | 49.859 / 61.017 | 49.833 / 108.143 | 49.842 / 119.354 | 41.524 / 41.551 | 0 |
| [glideMac60](glideMac60/delivery.txt) | 72041 | 25.046 / 50.537 | 58.192 / 58.234 | 49.878 / 58.154 | 58.163 / 74.808 | 49.839 / 49.868 | 0 |

For event times, start at the simulation deadline for an actual change of steering or contact. Stop at the first presentation reaching or passing that tick in the same climb. A pose can start blending before this point. The calculation checks elapsed time against the raw clock. It leaves out the partly recorded first climb and deadlines in the last 100 ms. An unshown event means the run ended without a later displayed pose at or beyond its tick. This can happen when a terminal frame is dropped before a retry. It does not imply that a sound, branch collision or steering event went missing in the simulation.

These intervals exclude hand movement, sampling, input delivery, the delay to the next simulation step, sound output and panel scan-out. They describe the scripted route in a window. A physical latency test is still needed.

## Reproduction

From [Game](../../../Game) run `Tools/check-mixed.sh ../Captures/Measurements/Live/glide*`. Each folder contains a losslessly compressed trace, the original summary, a per-pass table, pacing by minute, numerical targets, a clock comparison and a replay of the recorded heights. The [instructions](../../../Game/Gameplay.md) show how to capture another run. Set `NUTTY_SAMPLES=4` on the launcher for four samples. Each run requested one frame of latency from CAMetalDisplayLink. The layer allowed three drawables. Depth storage was memoryless.

## How much did the two halves differ?

| Trace | Missed, first 10 min | Missed, last 10 min | Long, first 10 min | Long, last 10 min | Dropped | Repeated pose | Peak thermal state |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | --- |
| [glideTall60](glideTall60/pacing.csv) | 11 | 343 | 123 | 661 | 2 | 0 | Nominal |
| [glideTall120](glideTall120/pacing.csv) | 1336 | 839 | 1318 | 688 | 1847 | 36 | Nominal |
| [glideMac60](glideMac60/pacing.csv) | 233 | 229 | 473 | 355 | 3 | 0 | Fair |

At the tall 60 Hz setting, the second half accounted for 343 of 354 missed slots. Of 784 long intervals, 780 followed regular draws and predictions with GPU work complete. 396 were followed immediately by short intervals. In the 120 Hz test at that size, the last full minute had a GPU p95 of 22.02 ms and the longest interval anywhere in that run was 66.67 ms. The thermal sample alone cannot explain it. Timing varies between launches. This series does not isolate the cost of anti-aliasing.

The 120 Hz run was usually faster to reflect a change in direction. For the tall runs, p95 from a scripted turn deadline to a pose at or beyond that tick was 49.86 ms at 120 Hz and 58.17 ms at 60. The worst release took 108.14 ms at 120 Hz. The largest jump between presentations near a fork was 137.6 mm at 120 Hz and 36.6 mm at 60. These distances describe the change in the displayed climb. The solver kept every 120 Hz physics step.

Dropped and repeated counts are the app’s classifications in the fixed window. They can overlap with the interval evidence and must not be added to the slot totals. The reports retain the uncorrected schedule even when the measured display frequency differs slightly from the request. All 287,886 submitted heights in the archived traces, including the lead-in and tail, were compared with the simulated route.
