# Keeping the bark steady in motion

The selected shader at `e2758c0` reduced full-frame error in the change between successive images by **8.6% at one sample** and **12.5% at four** on the main 1,206 × 2,622 sequence. The improvement held at all five sizes and rates tested. The largest change was on the moving bark in the middle of the picture.

**What changed.** Height determines how far to look across a bark ridge. Taking it through the same filter as the final colour hid the relief too soon on an oblique view. The [selected change](grain04/change.patch) samples height with 0.40 times the texture footprint, fades that offset over 0.004 to 0.016 of the detail texture per pixel and resolves colour and normals at 0.79 times the footprint. It uses the same textures.

| Offscreen buffer and sequence | Original 1× | Current 1× | Original 4× | Current 4× |
| --- | ---: | ---: | ---: | ---: |
| 1,206 × 2,622 at 60 steps/s | [9.762](sunMotion/comparison.csv) | [8.923](grain04/comparison.csv) | 8.156 | 7.137 |
| 1,206 × 2,622 at 120 steps/s | [10.009](halfHzsunReference/comparison.csv) | [9.151](halfHzgrain04/comparison.csv) | 8.395 | 7.357 |
| 750 × 1,334 at 60 steps/s | [11.769](phonesunReference/comparison.csv) | [10.945](phonegrain04/comparison.csv) | 9.844 | 8.847 |
| 960 × 1,660 at 60 steps/s | [11.111](macsunReference/comparison.csv) | [10.228](macgrain04/comparison.csv) | 9.305 | 8.237 |
| 1,660 × 960 at 60 steps/s | [11.071](widesunReference/comparison.csv) | [10.344](widegrain04/comparison.csv) | 9.278 | 8.403 |

**Reading the table.** Lower is closer. For each pixel, compare its change from one frame to the next against the same change in a higher-resolution reference. Values are root mean square error in sRGB codes from 0 to 255. There are 64 frames in each of five scenes, giving 320 pictures and 315 transitions for each entry. The sequences cover the first fork, a crossing, the last fork, a graze and an impact. Each of the five improved at the main resolution. The 120-step test uses consecutive physics ticks and therefore covers a shorter time.

**Choice among 13 changes.** The [full results](results.csv) include 2× samples and per-frame p95. The two lowest one-sample errors were [8.891](tapsMixed/comparison.csv) and [8.916](grain8x/comparison.csv). Both raised median offscreen GPU duration from 1.33 to about 1.51 ms for less than half a per cent extra reduction in error. The selected filter also kept the lower foreground error of 7.38 against 7.42 and 7.39. Timing here is a guide for choosing a candidate. It excludes controls, display and audio.

## Reproducibility

The reference shader was `7faeccb:Sources/Forest.metal`, SHA-256 `5cee7b0621459093ffe31b2b39e430d9102dad9549c3584dcf680825ebc86bba`. It rendered at four times the width and height, then averaged sixteen samples in linear light. All candidates used that same reference. The original baseline used its own unchanged shader for both passes. The [identity check](goldControl/comparison.csv) at 357 × 639 gave zero difference at 1×, and zero motion error in all three modes with a fixed pose.

All 13 patches applied cleanly to that source in a disposable folder. Applying `grain04` reproduced the selected file byte for byte. Each trial includes its log, compressed frame rows and [report](../../../Game/Tools/motion-report.py) output. Positions and simulation ticks matched between candidates at each rate. The study used the earlier forearm placement. After `ac0bfdf` the frame structure changed to carry two roots. Keep each reference shader paired with a renderer of the same layout.

Run from [Game](../../../Game) in a disposable checkout of `e2758c0` with the historical sources available. The reference path option compiles a separate Metal library.

```sh
out=$(mktemp -d)
git show 7faeccb:Sources/Forest.metal > "$out/reference.metal"
REFERENCE_FOREST="$out/reference.metal" MOTION_FRAMES=64 MOTION_HZ=60 \
    Tools/inspect.sh "$out/comparison" --motion
```

The reference is a more finely sampled picture of the same scene. It tests sampling artefacts. It cannot establish photorealism, device speed or visual comfort.
