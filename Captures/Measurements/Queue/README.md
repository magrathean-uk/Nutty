# Where did the missing time go?

Release `e1a503a` on an Apple M3 Pro. Each 114-second mixed trial requested 60 Hz at 1,206 × 2,622. All used temporary depth for the 3D pass. The separate shadow map retains its storage. The link trial allocated 154,337,280 Metal bytes at the end, down by 13,025,280 from the previous backed depth target at the same size.

| Run | Missed / due | Worst minute | Adjacent misses | CPU p95 ms | GPU p95 ms | Draw to screen p95 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| depthLink | 26 / 6840 | 17 | 0 | 0.89 | 12.02 | 33.21 |
| depthShort | 34 / 6840 | 21 | 0 | 0.76 | 11.47 | 37.37 |
| depthStock | 33 / 6840 | 21 | 0 | 0.75 | 11.54 | 54.04 |

**The 3D draw is only part of the problem.** In the [one-frame display link trial](depthLink/pacing.csv), 74 of the 75 intervals over 20 ms came with normal gaps between draw starts and between planned display times. In all 74 the GPU had finished by the predicted display time. One long interval coincided with a late draw and a late target on retry. A planned time is an estimate. The timing cannot assign fault to a compositor, driver or wider system load.

`depthShort` and `depthStock` both use MetalKit with a minimum display duration of 16 ms. Two drawables reduced draw-to-screen p95 by 16.67 ms relative to three. Both missed more fixed slots than the display link in this short comparison. Treat these as separate diagnostics. They do not change the phone defaults.

The raw frame log adds the link's update and presentation estimates, plus GPU start and end. The link fields stay empty on MetalKit. The extra summary columns count overlapping conditions. The regular window spans 80–120% of one frame period. A dropped submission is kept in the evidence and the long interval spanning it is counted separately. Only an actual presentation can satisfy the slot checker.

Each run folder contains its summary, compressed per-frame log and a separate CSV of distributions by pass. Run the [independent checker](../../../Game/Tools/verify-audit.py) directly on a run folder. The draw-to-screen clock starts in the renderer. A physical input-to-screen test starts earlier.
