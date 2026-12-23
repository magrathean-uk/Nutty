# How much oak needs drawing?

The visible arc changes with the tree's outline and the eye. The [renderer](../../../Game/Sources/Renderer.swift) now reuses an index strip 16 cells wide and up to 432 rows tall. A lower bound on trunk radius includes the chord under the flattest triangle and a further millimetre of clearance. The two tangents from the eye and each strip's outer radius give a conservative angle for visibility. The sun pass keeps every direction. The small index buffer holds 82,944 bytes. The original full grid used 3,981,312. Those are raw index data lengths before Metal allocation rounding. The bark and paws use exactly the same surface grid.

## The one pixel that caught a crack

In [one trial](trunkStripC/test.txt) the two submissions disagreed at pixel (112, 2246) in pose 43. That pixel was on the join at the back of the oak. Using opposite floating point values for π at the two ends of the UV range left tiny differences in their geometry. Both ends now evaluate the same angle and retain distinct texture coordinates. [The geometry test](../../../Game/Tests/CollarChecks.swift) checks each of the 1,153 joins for identical positions and normals. [Repeating those 110 poses](trunkSeam/test.txt) changed zero pixels.

## Measured on an M3 Pro

Both paths in each trial render the same pose, switching which runs first. Times use isolated Metal command buffers and the GPU timestamp counter. Each ratio divides the proposed command time by the corresponding original time before taking the median. Conditions changed between trials. Compare each against its own control.

| Colour samples | Matched commands | Faster pairs | Median ratio | Whole command p50 ms, original → strips | Colour vertex stage p50 ms |
| --- | ---: | ---: | ---: | ---: | ---: |
| [1×](trunkFull/stages.csv.gz) | 3,755 | 2,334 | 0.9452 | 2.082 → 1.955 | 0.355 → 0.284 |
| [4×](trunkPress/stages.csv.gz) | 2,004 | 1,291 | 0.9427 | 1.972 → 1.752 | 0.358 → 0.274 |

Each trial folder has the patch against private Game commit `4a2f056` and its console results. The [1× comparison](trunkFull/test.txt) ran five rounds stepping by two simulation ticks. The [4× comparison](trunkPress/test.txt) ran four rounds stepping by three. The temporary diagnostic for these trials used the original leaf threshold in its visibility pass. The completed renderer includes coverage in the 4× visibility check below. [Simple back-face rejection](trunkWind1/test.txt) lost three pixels in a smaller trial and was dropped.

## Integrated rendering and obstacle checks

The [release source comparison](visibility.txt) separately compared the complete reference geometry with **all** normal geometry rejection enabled, including leaves and branches. Among 580 paired images, 1,113,235,560 pixels matched byte for byte. The camera sweeps round the trunk four times from 0 to 18 m with lateral turns. The test uses [the two reference paths](../../../Game/Tests/VisibilityChecks.swift).

| Size | Samples | Poses | Decision evidence |
| --- | ---: | ---: | --- |
| 390 × 850 | 1 | 120 | [Routes](routes-p.csv) · [3,216 frame pairs](decisions-p.csv) |
| 640 × 360 | 1 | 130 | [Routes](routes-h.csv) · [3,216 frame pairs](decisions-h.csv) |
| 1,206 × 2,622 | 1 | 220 | Pixel comparison only |
| 1,206 × 2,622 | 4 | 110 | Pixel comparison only |

The route check repeats 68 different entries in each orientation. Going straight led to 48 collisions, four grazes and 16 clean passages. Only the 48 collisions receive the 67-frame mask check. All remained above the geometric size threshold. The smallest connected area was 5,326 pixels in portrait and 1,293 in landscape. A visible silhouette alone cannot prove players recognise the branch early enough. See the [original approach method](../Approaches/README.md).

For a repeat, run `Tools/inspect.sh "$out" --visibility` from [Game](../../../Game) with `FRAME_WIDTH`, `FRAME_HEIGHT`, `NUTTY_SAMPLES` and `CHECK_PAIRS` set as in the table. Add `CHECK_ROUTES=1` for the first two rows and `SKIP_CUES=1` for the other two. Use separate output folders. The GPU times during the integrated tests overlap other checks and are unsuitable for a frame-rate claim.
