# First full-game timing with mixed climbs

Release revision `d71ffbd` on an Apple M3 Pro with a 120 Hz panel. The game and its HUD ran in a visible Mac window. A clean climb, one scrape and recovery, a direct hit and another clean climb repeat with an immediate retry on the following draw. The sound graph runs with the output mixer silent. `proofMixed` and `proofFast` are 43-second checks at 1,206 × 2,622 and 960 × 1,660 respectively. `mixedNative60` is the 20-minute Mac test using a 1,206 × 2,622 drawable. That describes the pixel count. All three used a Mac GPU.

| Run | Missed / due | Worst minute | Adjacent misses | CPU p95 ms | GPU p95 ms | Draw to screen p95 ms |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| proofMixed | 10 / 2580 | – | 0 | 0.82 | 6.04 | 33.23 |
| proofFast | 91 / 5160 | – | 4 | 0.75 | 9.88 | 33.19 |
| mixedNative60 | 172 / 72000 | 21 | 0 | 0.83 | 6.01 | 33.21 |

**The 20-minute reference missed the timing goal.** 59 clean climbs, 30 recoveries and 30 direct impacts finished. Average 59.957 fps concealed 2,851 intervals longer than 20 ms. Of those, 2,378 were followed by a short interval below 13.33 ms. The mean masks a particular hitch when retrying. Of 119 transitions, 49 exceeded 20 ms. Compare the first 100 ms after a clean finish, a recovered finish and an impact in [the interval breakdown](mixedNative60/pacing.csv).

The strict fixed schedule counted 172 missing slots, worst minute 21. Targets were 72 and 3. The final five minutes missed 46 of 18,000. Near the branches the GPU p95 was 5.79 ms. Final five minutes GPU p95 was 6.02 ms. Thermal state stayed nominal and peak footprint was 446.2 MiB including the log. The panel measured 120.00079 Hz, equivalent to 0.47 slots of drift over the test. The schedule did not move to compensate.

Each run folder contains its summary, compressed per-frame log and a separate CSV of distributions by pass. Run the [independent checker](../../../Game/Tools/verify-audit.py) directly on a run folder. The draw-to-screen clock starts in the renderer. A physical input-to-screen test starts earlier.
