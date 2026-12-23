# Do repeated refresh requests cause the retry hitch?

Apple M3 Pro. Four 180-second runs used the same 1,206 × 2,622 drawable, 60 Hz request, clean, recovery, impact and immediate restart sequence. A used `59b8d57`. B skipped redundant rate writes and left the paused MetalKit view alone while the Metal display link owned the drawable. The branches, simulation and audio were the same.

| Run | Missed / due | Worst minute | Adjacent misses | CPU p95 ms | GPU p95 ms | Draw to screen p95 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| clockA1 | 41 / 10800 | 35 | 0 | 0.88 | 12.07 | 33.19 |
| clockB1 | 16 / 10800 | 10 | 0 | 0.86 | 6.08 | 33.20 |
| clockB2 | 25 / 10800 | 12 | 0 | 0.85 | 6.14 | 33.23 |
| clockA2 | 17 / 10800 | 14 | 0 | 0.89 | 12.11 | 33.17 |

Each block contained 17 measured transitions between runs. A had 14 intervals above 20 ms across both repeats. B had 15. Avoiding redundant requests did **not** cure the hitch. B's lower GPU times also came with more 25 ms and 8.33 ms pairs. The GPU clock was unconstrained, so the table cannot attribute that difference to a change in the cost of the scene.

The [reference run](../Reference/README.md) already showed intermittent long and short frames with the old clock settings. Keep the code that avoids redundant rate changes and test the cost of switching the visible interface next.

Each run folder contains its summary, compressed per-frame log and a separate CSV of distributions by pass. Run the [independent checker](../../../Game/Tools/verify-audit.py) directly on a run folder. The draw-to-screen clock starts in the renderer. A physical input-to-screen test starts earlier.
