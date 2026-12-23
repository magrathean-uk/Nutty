# What happens to edges in motion?

At 1,206 × 2,622 on the M3 Pro, four colour samples reduced the whole-frame error in moving edges and textures by **16.3%** relative to one. The largest change was in the canopy. A real-time decision also needs [display measurements](../Sampling/README.md).

| Samples | Picture RMS | Change RMS | Canopy change | Middle change | Foreground change |
| ---: | ---: | ---: | ---: | ---: | ---: |
| 1 | 7.55 | 9.82 | 9.14 | 12.02 | 7.62 |
| 2 | 6.86 | 8.83 | 7.39 | 11.29 | 6.83 |
| 4 | 6.42 | 8.21 | 6.34 | 10.89 | 6.13 |

Five sequences of 64 consecutive frames at 60 fps cover the first branch, a reversal, the last turn, a brush and an impact. Each pose has a matching 4,824 × 10,488 reference rendered on the same geometry. Averaging in linear RGB reduces each 4 × 4 block to one reference pixel. The renderer then compares the candidate and reference in sRGB code values out of 255.

**Picture RMS** measures the root mean square of the signed RGB error. **Change RMS** measures the error in each frame-to-frame change at the same screen position. It excludes the first frame of every sequence. There are 320 pictures and 315 transitions per sampling mode. All five sequences improved with four samples. Rows 0–735, 736–1,679 and 1,680–2,621 divide the image into three bands. The labels describe their typical content. They are not masks of individual objects.

This is an offscreen sampling test. It does not measure human perception, literal flicker, how closely the oak resembles nature or live frame rate. The denser render shares the game's shading assumptions. Timings in the raw file include an artificial workload. [Summary](summary.txt) · [Each frame and band](motion.csv) · [Pooled errors](comparison.csv) · [Smaller portrait check](portrait-small.csv)

Run `MOTION_FRAMES=64 Tools/inspect.sh /tmp/oak-motion --motion` from Game with revision `0cee6ea`. For the [identity check](identical.csv), use `CHECK_STILL=1 REFERENCE_FACTOR=1 FRAME_WIDTH=357 FRAME_HEIGHT=639 MOTION_FRAMES=4`. In that check one sample matched itself exactly, and all repeated stills had zero change error.
