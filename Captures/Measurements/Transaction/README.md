# Mac display synchronisation

The same M3 Pro ran six mixed 102-second trials, each at 60 Hz and 1,206 × 2,622. Order was 2, 1, 0 then 0, 1, 2. The [experiment](link-sync.patch) applies to `fe0887b`. 0 is the default display link. 1 waits for the submitted command buffer to be scheduled. 2 also uses the layer’s [transaction option](https://developer.apple.com/documentation/quartzcore/cametallayer/presentswithtransaction).

| Run | Missed / due | Worst minute | Adjacent misses | CPU p95 ms | GPU p95 ms | Draw to screen p95 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| phase2a | 59 / 6120 | 42 | 1 | 1.29 | 12.03 | 33.19 |
| phase1a | 7 / 6120 | 5 | 0 | 1.38 | 6.08 | 33.20 |
| phase0a | 9 / 6120 | 6 | 0 | 0.78 | 6.22 | 33.22 |
| phase0b | 11 / 6120 | 8 | 0 | 0.82 | 6.19 | 33.21 |
| phase1b | 6 / 6120 | 4 | 0 | 1.34 | 6.11 | 33.19 |
| phase2b | 10 / 6120 | 6 | 0 | 1.33 | 6.08 | 33.19 |

The two waits in mode 1 gave 13 misses over 12,240 slots against 20 in mode 0. Draw CPU p95 rose by roughly half a millisecond. The two transaction trials differed markedly in GPU time. No mode met the worst-minute target in either repeat. Draw-to-screen p95 stayed close to 33.2 ms. Keep the default until a longer comparison shows a reliable improvement.

Each run folder contains its summary, compressed per-frame log and a separate CSV of distributions by pass. Run the [independent checker](../../../Game/Tools/verify-audit.py) directly on a run folder. The draw-to-screen clock starts in the renderer. A physical input-to-screen test starts earlier.
