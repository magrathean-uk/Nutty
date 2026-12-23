# Mac presentation experiments

Apple M3 Pro, 120 Hz panel, 960 × 1,660 game window. The whole interface ran, output was muted at the mixer, and retries were included. Each clock is fixed at the named rate. These short experiments tested separate decisions.

| Run | Missed / due | Worst minute | Adjacent misses | CPU p95 ms | GPU p95 ms | Draw to screen p95 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| p60one | 14 / 4500 | 9 | 1 | 0.82 | 9.54 | 33.21 |
| p60two | 27 / 4500 | 25 | 0 | 0.79 | 9.72 | 49.88 |
| p60mtk | 11 / 4500 | 10 | 0 | 0.69 | 9.08 | 54.05 |
| p120two | 250 / 9000 | 221 | 4 | 0.70 | 9.73 | 33.18 |
| oldCourse60 | 37 / 6720 | 23 | 0 | 0.75 | 4.69 | 41.42 |
| oldCourse120 | 348 / 13440 | 213 | 7 | 0.70 | 9.61 | 33.20 |
| culled120 | 283 / 13440 | 146 | 4 | 0.74 | 9.48 | 33.21 |
| culled60 | 7 / 6720 | 5 | 0 | 0.85 | 9.71 | 33.18 |
| firstLight | 66 / 9360 | 53 | 0 | 0.85 | 9.62 | 33.22 |

The first four trials cover 75 seconds each at revision `047a889`. `one` and `two` request one and two frames of display-link latency. `mtk` uses MetalKit. The one-frame link reduced draw-to-screen p95 by about 21 ms at 60 Hz. MetalKit recorded three fewer misses in this short comparison. The Mac build favours the lower latency.

`oldCourse` is the **unculled renderer on the revised 16 m layout** at `51a6c2b`. `culled` uses the same course with conservative geometry rejection from `2af312a`. Each ran for 112 seconds. Culling retained every pixel in the [offscreen comparison](../Picture/README.md). The timing differences also include background load and changes in GPU clocks.

`firstLight` measures the subsequent sunlight, fronds and coat at `d2a9eb4` for 156 seconds at 60 Hz. The larger number of missed slots illustrates why a 20-minute run is needed.

Each run folder contains its summary, compressed per-frame log and a separate CSV of distributions by pass. Run the [independent checker](../../../Game/Tools/verify-audit.py) directly on a run folder. The draw-to-screen clock starts in the renderer. A physical input-to-screen test starts earlier.
