# Steering on the first oak

The previous 3 m gap between the third and fourth forks made the last turn unforgiving. Of 100 clean states leaving the third fork in that sample, 43 had under 1.1 s before the last tested way out. The shortest was 98 ticks, or 0.82 s.

The fourth fork now sits at 16 m. Two side boughs also shifted slightly, from 3.00 to 2.92 radians at 3.6 m and from −1.93 to −2.00 at 12 m. This leaves better clearance through the two narrowest gaps. The front slalom and 18 m finish stay the same. The route tests use the layout in local revision `51a6c2b`.

| Approach | Eligible starts | Exits verified | Shortest time to choose any successful route |
| --- | ---: | ---: | ---: |
| 3.6 m | 1 | 3/3 | 254 ticks, 2.12 s |
| 7.6 m | 123 | 369/369 | 178 ticks, 1.48 s |
| 12 m | 102 | 306/306 | 205 ticks, 1.71 s |
| 16 m | 97 | 291/291 | 179 ticks, 1.49 s |

Times start when the preceding branch has cleared the full body, or at the base for the first fork. Each row uses the best available opening for each start and takes the minimum across those starts. Some specific openings require a much earlier turn. The changes to the side boughs change which starts are possible, so the two samples differ. The tables record each layout separately.

## Reproduce the sweep

[Search](../../../Game/Tests/LineChecks.swift) · [Previous layout](previous.csv) · [Current layout](chosen.csv) · [Totals in order](summary.txt)

Use 120 ticks per second. The initial approach starts at rest. For each later fork, place the preceding one at 5° steps around the body, with extra samples inside each clearance limit and at the centre of each gap. Enter at zero turn rate, half speed either way or full speed either way. Keep only cases that clear the entire preceding branch without scraping at that speed. A local two-fork test can include states unreachable from the foot of the tree. It also excludes clean approaches that require changing speed through that first branch.

Try both directions and each whole-tick pulse duration, then release. Allow 12 extra ticks of delay, limit hand rotation to 150°/s, and use the game's actual filtering, braking and contact. Seek the latest start for each opening. Require at least 10.5 mm of lateral clearance across the entire box around each branch, and stop turning by its far side. Replay each candidate through the collision solver. In the CSV a blank result means that search found no such pulse. Exit numbers follow increasing branch angle, with the final gap crossing the angle boundary.

These are conservative, discrete movement tests. They measure opportunities after a clean release. Player recognition, comfort and physical sensor-to-screen latency still need observation.
