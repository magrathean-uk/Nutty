# Updating the height without rebuilding the controls

A uses `ac0bfdf`. B uses `473f2b8`. On a Mac with an M3 Pro, eight 98-second mixed trials use a 1,206 × 2,622 drawable. These are local signed Release apps with the full interface and a muted final mixer. Each trial warmed up first. A publishes height through the whole session every 45 mm or so. B gives the label its own counter and publishes only the tenths it shows. Steering still reads the full value.

| Run | Missed / due | Worst minute | Adjacent misses | CPU p95 ms | GPU p95 ms | Draw to screen p95 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| hud60A1 | 19 / 5880 | 13 | 0 | 0.84 | 6.22 | 33.21 |
| hud60B1 | 78 / 5880 | 48 | 0 | 0.73 | 12.43 | 33.22 |
| hud60B2 | 3 / 5880 | 3 | 0 | 0.73 | 6.29 | 33.24 |
| hud60A2 | 18 / 5880 | 16 | 0 | 0.80 | 6.17 | 33.23 |
| hud120B1 | 205 / 11760 | 156 | 4 | 0.72 | 9.92 | 33.22 |
| hud120A1 | 425 / 11760 | 348 | 4 | 0.74 | 10.02 | 33.22 |
| hud120A2 | 680 / 11760 | 449 | 4 | 0.68 | 10.10 | 33.23 |
| hud120B2 | 212 / 11760 | 141 | 2 | 0.67 | 9.97 | 33.21 |


Keep B. [The control trial](../Controls2/README.md) saw 395 changes at the height label and only 64 updates to the parent session, including results, state changes and the live frame counter. In 2,715 checks the readout stayed within half a tenth of the real height.

At 60 Hz B had 179 intervals over 20 ms against 377 for A. It missed more fixed slots, 81 against 37 out of 11,760. The individual B runs differed sharply. Their GPU p95 values were 12.43 and 6.29 ms. A long interval and a missed slot measure different things. A pair of early and late presentations can occupy consecutive slots yet exceed the interval limit.

At 120 Hz the two B runs missed 417 of 23,520 slots against 1,105 for A. The mean of the two run rates rose from 114.36 to 117.87 fps. Every trial at 120 Hz missed adjacent slots. This short comparison cannot establish a sustained rate. A callback records when the drawable appeared. It cannot attribute every delay to a particular SwiftUI change.


Each run folder contains its summary, compressed per-frame log and a separate CSV of distributions by pass. Run the [independent checker](../../../Game/Tools/verify-audit.py) directly on a run folder. The draw-to-screen clock starts in the renderer. A physical input-to-screen test starts earlier.
