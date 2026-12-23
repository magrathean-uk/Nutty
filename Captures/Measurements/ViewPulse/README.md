# Can a timed presentation improve spacing?

**Keep the Metal display link.** The alternative clocks both reduced the p95 time from starting a draw to seeing it by about 1.6 ms. Neither delivered evenly spaced frames in both trials.

The 120 Hz M3 Pro Mac showed a 1,206 × 2,622 drawable in a window with the normal SwiftUI interface and the final mixer muted. The game requested 60 Hz in six separate 94-second mixed measurements in the order below. These short experiments use the same build and one colour sample. The first and last runs are controls. A developer-only [patch](experiment.patch) contains the comparisons. It is outside the playable build.

| Run | Missed / due | Worst minute | Adjacent misses | CPU p95 ms | GPU p95 ms | Draw to screen p95 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| pulse1a | 79 / 5640 | 72 | 0 | 0.81 | 12.20 | 33.22 |
| pulse3a | 629 / 5640 | 425 | 1 | 0.56 | 6.52 | 31.56 |
| pulse4a | 193 / 5640 | 142 | 0 | 0.61 | 9.45 | 31.58 |
| pulse4b | 36 / 5640 | 26 | 0 | 0.58 | 8.66 | 31.58 |
| pulse3b | 581 / 5640 | 369 | 1 | 0.59 | 8.65 | 31.56 |
| pulse1b | 40 / 5640 | 31 | 0 | 0.77 | 10.00 | 33.21 |

## What changed

- **1** used CAMetalDisplayLink with one frame of requested latency. The app used the drawable provided by the link. There were 119 missed slots in 11,280.
- **3** drove a paused MetalKit view from CADisplayLink, with a timed presentation one millisecond before its predicted target. It missed 1,210 slots in 11,280.
- **4** added one 120 Hz period to the requested presentation time in 3. It missed 229 slots in 11,280. The second run improved on its neighbouring control by four slots. The first missed 114 more slots than the first control.

The timed modes logged the original display prediction in both link columns. Their GPU-ready counts are relative to that prediction, including in 4. They do not show when the adjusted request was due. Compare actual presentation timestamps across modes. All six runs missed the short cadence needed for the sustained target. None qualifies as a 20-minute run.

The [two](pulse1a/delivery.txt) [controls](pulse1b/delivery.txt) also check the time to see a pose at or beyond a steering tick. To repeat all the checks run `Tools/check-mixed.sh ../Captures/Measurements/ViewPulse/pulse*` in [Game](../../../Game).

Each run folder contains its summary, compressed per-frame log and a separate CSV of distributions by pass. Run the [independent checker](../../../Game/Tools/verify-audit.py) directly on a run folder. The draw-to-screen clock starts in the renderer. A physical input-to-screen test starts earlier.
