# Edge sampling trials

Local revision `17ec6cf`. Same 960 × 1,660 Mac game window, 60 Hz, warm-up then 78 seconds per run. Each row uses the full interface, automatic attempts and an active audio graph with the final mixer muted. The digit gives the number of colour samples. Both blocks used the same order in reverse.

| Run | Missed / due | Worst minute | Adjacent misses | CPU p95 ms | GPU p95 ms | Draw to screen p95 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| AA1a | 3 / 4680 | 3 | 0 | 0.94 | 9.84 | 33.17 |
| AA4a | 6 / 4680 | 5 | 0 | 0.92 | 10.95 | 33.19 |
| AA2a | 5 / 4680 | 5 | 0 | 0.88 | 10.18 | 33.19 |
| AA2b | 19 / 4680 | 17 | 0 | 0.90 | 5.24 | 33.20 |
| AA4b | 20 / 4680 | 18 | 0 | 0.89 | 5.64 | 33.20 |
| AA1b | 5 / 4680 | 5 | 0 | 0.87 | 9.59 | 33.18 |

[Four samples gave the smallest image error](../Picture/README.md). Single sampling missed 8 of 9,360 slots across the two runs, two samples missed 24 and four samples missed 26. The runs are short. GPU times changed substantially between repetitions. Keep a single sample for the first endurance trial. Test `NUTTY_SAMPLES=2` or `4` to compare on a specific device. The log records how many samples the hardware actually used.

Each run folder contains its summary, compressed per-frame log and a separate CSV of distributions by pass. Run the [independent checker](../../../Game/Tools/verify-audit.py) directly on a run folder. The draw-to-screen clock starts in the renderer. A physical input-to-screen test starts earlier.
