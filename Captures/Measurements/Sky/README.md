# Should the sky draw last?

Keep the sky first. Filling only pixels left at the clear depth produced the same 474,319,800 pixels across 150 pairs at 1,206 × 2,622. It gave no consistent speed gain.

Both cost tests rendered four repeats of the successful path at every third simulation tick. Each of the 2,004 poses in a sampling mode used both draw orders, alternating which went first. Durations come from offline Metal command buffers on the M3 Pro. The GPU clock was free to vary.

| Samples | First median ms | Last median ms | First p95 ms | Last p95 ms | Median ratio of last to first within each pair |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 1.1570 | 1.1603 | 2.3511 | 2.4266 | 1.0080 |
| 4 | 1.3614 | 1.3754 | 2.5898 | 2.4350 | 1.0093 |

Four samples gave a lower p95 and total time with the sky last, while the typical pair still took slightly longer. The one-sample test did not repeat the p95 gain. The experimental depth state is outside the game. [Image check](images.txt) · [One sample](skyPair.csv) · [Four samples](skyPair4.csv) · [Experiment against fe0887b](sky-order.patch)

In a disposable checkout at that revision with the experiment applied, run `COMPARE_SKY=1 LOOPS=4 STEP=3 Tools/inspect.sh /tmp/sky-pairs --cost`. Repeat with `NUTTY_SAMPLES=4` in a different folder. For the paired pictures use `COMPARE_SKY=1 FRAME_WIDTH=1206 FRAME_HEIGHT=2622 CHECK_PAIRS=150 SKIP_CUES=1 Tools/inspect.sh /tmp/sky-vis --visibility`.
