# Keeping the controls ready between climbs

M3 Pro, 1,206 × 2,622, 60 Hz request. These four 144-second mixed runs differ only in how SwiftUI switches between the distance and action controls. A at `c285a69` recreates the menu. B at `1096175` keeps it mounted, freezes the hidden result and excludes the hidden controls from touch and accessibility. The actual menu, distances, controller response, immediate retry and the 3D scene remain in the test.

| Run | Missed / due | Worst minute | Adjacent misses | CPU p95 ms | GPU p95 ms | Draw to screen p95 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| cardA1 | 21 / 8640 | 10 | 0 | 0.84 | 6.07 | 33.21 |
| cardB1 | 13 / 8640 | 8 | 0 | 0.86 | 6.06 | 33.21 |
| cardB2 | 13 / 8640 | 8 | 0 | 0.84 | 6.03 | 33.19 |
| cardA2 | 17 / 8640 | 9 | 0 | 0.84 | 6.06 | 33.19 |

A missed 38 of 17,280 fixed slots. B missed 26. At retry, 14 of 29 measured intervals exceeded 20 ms in A and 5 of 30 in B. One transition sits across the boundary of the second A capture. Both B repeats had a smaller worst minute. Keep B for the longer trials. A useful reduction in this short comparison still leaves hitches. Both exceed the proposed limit of three misses in the worst full minute.

The same [button and steering test](../Controls/README.md) ran on both versions, replayed the neutral collision and reached 18 m via drag and interrupted synthetic tilt. The whole run timings include the final sound mixer muted. See each run's pacing.csv for the complete interval counts.

Each run folder contains its summary, compressed per-frame log and a separate CSV of distributions by pass. Run the [independent checker](../../../Game/Tools/verify-audit.py) directly on a run folder. The draw-to-screen clock starts in the renderer. A physical input-to-screen test starts earlier.
