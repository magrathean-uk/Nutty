# AIRR 05 · One oak, seven replays

**No compute day is needed for now.** The [CPU study](CPU-2026-12-24/README.md) of 24 December answered most of the questions below, and the [development plan](../../12-Development-plan.md) says what changed. The text below is the proposal as it stood on 23 December. First make sure the opening stays visible on a fast turn. Then compare the cost and quality of lighting, moving fur and the canopy against that same view. The candidate jobs and how to stop them are in the [one-day plan](Day-plan.md).

**[See the 24 December CPU results](CPU-2026-12-24/README.md).** A separate Linux worker completed three motion sequences and both high-resolution stills, compared 396 maps with the original GPU results and tested release distances on a second set of layouts. No new AIRR job was submitted.

**Prepared locally on 23 December 2026.** The Mac ran the tests below. The source fields and curves came from [AIRR 03](../AIRR-03/Results-9892536/README.md) and [Woodland 04](../Woodland-04/README.md). The game, controls and phone installation are unchanged.

[Open the local replay viewer](Review.html) · [Get the 19.1 MB input packet](Oak-Inputs.tar.gz) · [Check its digest](Oak-Inputs.tar.gz.sha256) · [Read the format](Format.md) · [Inspect the optional sources](sources.csv)

**Next steps.** The [readiness record](Readiness.md) covers the independent plan review and the separate Linux and Mac experiments. The [programme](Programme.md) explains what to test after the first day. Use the [master prompt](../../MASTER-PROMPT.md) to continue from a fresh session. No new AIRR job has been submitted.

## Watch a decision change

Open `Review.html` locally with the adjacent `Clips` folder. Use the event buttons, step through contact or play at quarter speed. The original input is on the left in the two fourth-fork comparisons.

| Film | What to look for |
| --- | --- |
| [Release 50 ms earlier](Clips/215-base.mp4) | In case 215 the left run stops on the fourth fork. The right run scrapes and recovers. |
| [Release 100 ms earlier](Clips/4383-base.mp4) | In case 4383 the left run survives a scrape. On the right the player releases too soon. |
| [Brush and direct hit](Clips/graze.mp4) | The first fork is a control. Compare the shallow turn on the left with neutral steering on the right. |

The [offline renderer](Tools/Compare.swift) checks all 60 frame parameters against the packet on every step up to the last recorded frame. Each encoded video frame contains two 804 × 1,748 views captured at the same instant. The checkout previews reduce that pair to 804 × 874. The 613 combined frames are silent and have no interface. The films are encoded at 60 fps. They establish neither sustained device performance nor the quality of future art.

## What the tests changed

### 1. Give the fourth fork a closer look

The [motion sweep](Tools/TiltSweep.swift) generated 32,768 seeded cases. Each case ran with zero added movement error, a shared angle error, independent release errors on the three turns, and both types of error. That gives **131,072 motion streams**. Running each through eight draw patterns produced **1,048,576 simulated climbs** and 1,572,684,952 physics steps. All schedules matched on the consumed inputs, contact ticks and order, oldest reading and final state. These are scripted traces on one dry oak. The completion rates describe those traces only.

The [generator](Tools/MotionCase.swift) varies sensor rate, initial roll, gravity projection, slew, delay and phase. It reuses [the game’s synthetic phone test](../../Game/Tests/TiltRouteChecks.swift) for noisy gravity, timestamp jitter and delayed delivery. The game consumes it at 120 Hz. Six regular patterns group the ticks for nominal 120, 90, 80, 60, 40 and 30 Hz draws. Two more mix the sizes. These are changes in grouping, without a display or a physical handset.

All 65,536 streams in the smaller band finished cleanly with up to 0.7° and 60 ms of variation. The table shows the wider band, up to 1.5° and 130 ms. Each row contains 16,384 streams.

| Input variation | Clean finish | Recovered finish | Hit at fork 2 | Hit at fork 4 |
| --- | ---: | ---: | ---: | ---: |
| Control | 16,384 | 0 | 0 | 0 |
| Angle only | 16,384 | 0 | 0 | 0 |
| Release only | 15,910 | 438 | 0 | 36 |
| Both | 15,454 | 714 | 1 | 215 |

[Summary](Results/tilt-summary.csv) · [Case IDs and results](Results/tilt.csv.gz) · [Failed cases at 5 ms intervals](Results/retime.csv.gz) · [Final release changes across the whole wide combined group](Results/release-grid.csv.gz)

For all 252 failed streams, an earlier release in a ±200 ms search led to a finish. A later release alone never did. Among the 215 combined failures on the fourth fork the median smallest successful change was 30 ms earlier on this grid. Searching only failures can hide new losses. The second experiment changed the third release across the entire wide combined group.

| Third release relative to the original | Finished | Previous losses rescued | New losses | Total losses |
| --- | ---: | ---: | ---: | ---: |
| 100 ms earlier | 16,367 | 202 | 3 | 17 |
| 50 ms earlier | 16,323 | 155 | 0 | 61 |
| Original | 16,168 | 0 | 0 | 216 |
| 50 ms later | 15,881 | 0 | 287 | 503 |
| 100 ms later | 15,310 | 0 | 858 | 1,074 |

Keep the steering unchanged. Inspect which side of the opening the player can see while releasing. Compare the two opposite failures, mirrored routes, fast corrections, pauses and real players before deciding whether any cue or control should change. The stress test never corrected a move in response to the picture.

### 2. Compare compact shadows while moving

The [visibility test](Tools/Visibility.cpp) reduced all 67,108,864 pixels per depth into 1,024² blocks. For each 8 × 8 block, the reference counts how many of the 64 samples block direct light at the test elevation. Candidates only see even azimuth bins or a subset of them. The validation set uses the eight intervening directions. Each entry below averages 8,388,608 absolute errors in the blocked fraction at a 16° elevation. Errors are in percentage points. Lower is better.

| Method | Raw memory per 2 m at 1,024² | [27 mm](Results/shadow-27.csv) | [36 mm](Results/shadow-36.csv) | [45 mm](Results/shadow-45.csv) |
| --- | ---: | ---: | ---: | ---: |
| Threshold the average angle | 8 MiB | 14.30 | 16.26 | 17.20 |
| Soften the average over ±8° | 8 MiB | 9.04 | 11.00 | 12.18 |
| Pack the average in five bits and spread in three | 8 MiB | 6.52 | 8.04 | 9.00 |
| Give the average and spread eight bits each | 16 MiB | 6.24 | 7.75 | 8.73 |

The twelve candidates include four or eight directions of precomputed shadow coverage at four other elevations. The packed result uses the standard deviation of the local horizon angles as an angular spread. It encodes its square root to give finer steps near zero. Interpolate adjacent directions, then use a smooth transition with half-width twice the spread, floored at 0.35°. Memory excludes the sky channel, alignment, smaller texture levels and temporary storage.

**This still needs a visual trial.** At 36 mm the packed method had a 31.0-point p95 error on the held-out angles and 40.4 at the fork crop. Its mean error there was 10.58 points. The three depths share one underlying pattern. Test another section, the actual camera and a changing sun before scaling to all nine sections.

The [motion test](Tools/Motion.cpp) moved an 8 × 8 source footprint along 1,024 paths in each of eight held-out directions at 16°. It measures the absolute error in the change in shadow fraction between two samples. The reference counts the 64 source pixels again at each position.

| Treatment of packed data | One source pixel sideways | Climb at 1.5 m/s, 60 samples/s | Climb with a 1.57 rad/s turn, 60 samples/s |
| --- | ---: | ---: | ---: |
| Blend the packed bytes, then decode | 13.30 | 25.28 | 25.84 |
| Use the nearest texel | 5.29 | 19.00 | 19.26 |
| Decode and shade four neighbours, then blend visibility | 2.77 | 15.50 | 15.69 |
| Use separate bytes per statistic and shade four neighbours | 2.75 | 15.30 | 15.48 |

[All moving footprint results](Results/motion.csv) include upward motion and 120 samples per second. This isolates a filtering error in texture space. It does not cover projection, mip transitions, on-screen shimmer or Metal sampling cost. Use separately filterable channels as the control. Compare the four-tap option only after profiling. Keep ambient occlusion separate from direct sunlight.

### 3. Spend the fur budget on contact accuracy first

The [fur test](Tools/fur.py) verified the original 144 files for 48 sets. It inspected 49,152 fixed roots, then measured 8,390 guides where procedural pressure exceeded 0.001. For each group on the generic arm, fit a tip displacement vector in local coordinates per unit length, excluding the predicted hair. Compare the change from rest to brush. The shifted input rotates the known pressure patch by 1/64 of a turn.

| Groups around × along | Equal pressure | Known local pressure | Shifted pressure |
| --- | ---: | ---: | ---: |
| 6 × 4 | 1.790 mm | 0.431 mm | 0.894 mm |
| 8 × 3 | 1.590 mm | 0.434 mm | 0.773 mm |
| 8 × 6 | 1.322 mm | 0.428 mm | 0.772 mm |
| 12 × 4 | 1.482 mm | 0.426 mm | 0.838 mm |

These are pooled 95th percentile tip errors. [Per-set and pooled results](Results/fur-pilot.csv) include the median, p99 and worst case. The pressure comes from the same rule that created the poses. That makes the local estimate optimistic. This study does not test continuous dynamics, motion between contacts or the fitted wrist. The CPU study found no reliable group count, so neither is in use. The proposal was: start with 24 groups. Retain 48 as a control during real slides and reversals.

## Verify or repeat

From this directory, use a new destination for the packet. It contains the scene and replay inputs, an independent Python checker and a file catalogue. No credentials, signing data, player recordings or submission scripts are required.

```sh
shasum -a 256 -c Oak-Inputs.tar.gz.sha256
trial=$(mktemp -d)
tar -xzf Oak-Inputs.tar.gz -C "$trial"
python3 -IB verify.py "$trial/Oak-Inputs"
```

The checker validates the triangle grid, wrap, event markers, time order, camera axes, guide roots and planted claws. It checks 542,310 triangles and 9,372 poses including settling. Across 15,032 loaded tip samples, the largest difference from the designed 0.25 mm embed was below 0.001 mm on this export. This checks the exported trunk surface. Arm centrelines cannot prove that every hair avoids every limb.

The following Mac commands require Xcode with the Metal compiler. The films also need FFmpeg with libx264. The captures use the current dry oak. Replaying the full sweep compares the three decompressed CSVs byte for byte. Toolchain, device or source changes may alter the last digits. Investigate differences before replacing the reference.

```sh
bash Tools/replay.sh
bash Tools/export.sh "$trial/Oak-Inputs"
mkdir "$trial/films"
bash Tools/film.sh "$trial/Oak-Inputs" "$trial/films"
```

For the following comparisons use the [offline archive](../Inventory/README.md), C++23 and Python 3.11 or later. The shadow script needs both `masters` and `return` in the full results directory. The fur script needs the original root, curve and guide-check files from every wrist study.

```sh
bash Tools/shadows.sh "$archive/Materials/AIRR-03/Results-9892536/full"
python3 -IB Tools/fur.py "$archive/Materials/Woodland-04/Masters" > "$trial/fur.csv"
cmp "$trial/fur.csv" Results/fur-pilot.csv
```

The replay packet references the existing [source rights and research acknowledgements](../../CREDITS.md). All new computations reported here ran locally.
