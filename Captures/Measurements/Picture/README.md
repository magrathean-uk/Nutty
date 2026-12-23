# What the player can see

## Bark under the paws

At local revision `17ec6cf` the same six poses were rendered at 1,152 × 2,048 and 4,608 × 8,192. Each native pixel was compared with its 4 × 4 block in the larger image, averaged in linear light and converted to sRGB. The 2K comparison dropped only the highest mip of the 4,096-square detail map. The mapped growth, displacement, scene, camera and lights stayed the same. The reference is a higher-resolution render of the same scene. It measures sampling error and cannot establish resemblance to a real photograph.

| Native output | Whole-frame mean absolute error | Whole-frame RMS | Canopy RMS | Lower left RMS | Lower right RMS |
| --- | ---: | ---: | ---: | ---: | ---: |
| 2K, one sample | 4.83 | 9.17 | 9.62 | 7.67 | 8.03 |
| 4K, one sample | 4.37 | 8.80 | 9.62 | 6.64 | 7.12 |
| 4K, two samples | 4.15 | 7.92 | 7.89 | 5.94 | 6.50 |
| 4K, four samples | 3.98 | 7.36 | 6.81 | 5.48 | 5.80 |

Units are channel values out of 255. RMS pools the squared errors across six equal-sized frames. The canopy region is the upper 28%. Each lower region covers the outer 36% of width and the bottom 36% of height. These contain paws and bark. The extra texture detail helps most where the paws land. Edge sampling helps the fine branches and leaves. [Individual results](material-errors.csv) · [Comparison program](../../../Game/Tests/ImageChecks.cpp) · [Study script](../../../Game/Tools/study.sh)

## Does a branch disappear behind something?

Four collision lines start from the actual run. After each previous branch clears, the player keeps a steady neutral grip until impact. The third line uses the left opening after the second turn so that leaving the controls alone will hit a side bough. The other three lines use the normal front approach. The camera stays at squirrel height. The test uses the same depth buffer and leaf cutouts, marks only the first part of each solid limb and excludes the top 14% for the interface.

A sample clears the geometric threshold if one four-connected patch spans at least one twenty-second of the shorter dimension in both directions and covers at least 0.1% of the whole frame. Count every other physics tick, ending at the last tested hand movement that still escapes. The final time is based on the [bounded steering model](../Steering/README.md). A patch can remain visible yet be hard to interpret. People still need to judge contrast and direction in motion.

| Line | Continuous time over threshold before the last tested turn | Smallest connected patch during the final 1.1 seconds, 390 × 850 |
| --- | ---: | ---: |
| Base to first bough | 2.12 s | 5,522 pixels |
| Left to second bough | 1.63 s | 6,165 pixels |
| Left to third side bough | 2.06 s | 6,762 pixels |
| Right to final bough | 1.63 s | 6,439 pixels |

The small-frame counts use the higher sun and foreground moss in revision `37dcb8a`. [Per-sample coverage](visB.csv) · [Summary](visB.txt) · [Test](../../../Game/Tests/VisibilityChecks.swift)

## Culling control

At revision `2af312a` complete and culled scene draws produced identical colour bytes in 120 pairs at 390 × 850, 180 at 960 × 540 and 144 at 1,206 × 2,622. That is 588,439,008 compared pixels across four turns around the trunk. The two approaches alternate order. The test waits for each command buffer, so its timing does not represent live display cadence.

[Portrait](visA.txt) · [Portrait masks](visA.csv) · [Landscape](visWide.txt) · [Landscape masks](visWide.csv) · [Phone-sized offscreen control](visNative.txt)
