# First oak · local build checks

[Build for Mac](../../../Builds/README.md) · [Gameplay and controls](../../../Game/Gameplay.md) · [Current checkpoint](../../../Game/CHECKPOINT.md)

This report covers the earlier package at `7a703bc`. The [newer Mac build](../Glide/README.md) uses the same art and shaders with revised input and view timing. The last change after the `bc1c185` gameplay checks preserved the colour of partially transparent leaves in the iOS and tvOS packages. The simulation, shaders, mesh, Mac resources and sound stayed the same. The [fresh builds](builds.txt) used Xcode 27.3 and Swift 6.4.4 in Swift 5 mode. The arm64 Mac app passed strict ad hoc signature verification, launched a window and [closed cleanly](launch.txt). The ZIP passed its integrity and checksum tests. The iOS, iOS Simulator and tvOS builds are unsigned. The only build warning on each target was the metadata tool skipping App Intents. This game has no App Intents.

## What a player sees

| [Start](Panel/Ready.png) | [On the trunk](Panel/Climbing.png) | [Try again](Panel/Impact.png) | [Finish](Panel/Crown.png) |
| --- | --- | --- | --- |
| ![Start screen](Panel/Ready.png) | ![Climb](Panel/Climbing.png) | ![Lost grip](Panel/Impact.png) | ![Crown reached](Panel/Crown.png) |

These are the SwiftUI controls in a local Mac test panel. The test composites a Metal frame with the interface for export. [Pause](Panel/Paused.png) and [tilt ready](Panel/Steady.png) complete the sequence. The [panel log](Panel/test.txt) includes a sandbox extension diagnostic in the test harness. All six image exports and three recordings succeeded. A single frame-counter reading in a screenshot has no value as an endurance test.

| Recorded test | Outcome | Evidence |
| --- | --- | --- |
| Start, pause, resume, leave the turn neutral | Hit at 3.355287 m after 328 steps | [Inputs and contacts](Panel/impact.csv) |
| Retry by dragging | 18 m in 1,500 steps | [Inputs and contacts](Panel/drag.csv) |
| Synthetic tilt, interrupt delivery and calibrate again | Auto-pause after step 50, then summit at step 1,500 | [Timed readings](Panel/tilt.csv) |

All three traces replayed exactly. For tilt, the harness supplied the measurement and delivery times. Every sample was available at or before the tick that used it. The oldest sample was 96.96 ms old during the deliberate interruption. The test is about the 100 ms cut-off and safe recovery. It does not establish a real accelerometer's latency.

## The close-up

[Six stills](stills.txt) use a 4,608 × 8,192 Metal colour target. The three [movie inspections](replays.txt) cover 1,799 decoded video frames and stereo sound. The films use 60 Hz offline sampling and 0.7 s of tail. Each image comes from the live renderer. Timing during these exports is unrelated to the interactive frame rate.

The next figures measure sampling error against the same view rendered at 4,824 × 10,488 and averaged down to 1,206 × 2,622. Each rate uses five sequences of 64 frames and 315 adjacent changes. The reference samples more positions per pixel. It cannot assess whether the colours or animal are convincing. Lower is better.

| Spacing | 1× change error RMS | 2× | 4× | Source |
| --- | ---: | ---: | ---: | --- |
| 1/60 s | 8.934 | 7.853 | 7.171 | [Breakdown](Motion60/comparison.csv) · [Frame data](Motion60/motion.csv) |
| 1/120 s | 9.161 | 8.073 | 7.394 | [Breakdown](Motion120/comparison.csv) · [Frame data](Motion120/motion.csv) |

At 60 steps per second, four coverage samples cut the error for changing canopy pixels from 9.04 to 6.19, and the whole image by about 20%. The [shader study](../Relief/README.md) and [geometry study](../Strips/README.md) isolate the material and visibility changes. Match performance against the whole app before changing sample count. The two rates cover different lengths of each approach.

## The packaged leaf

Apple's original mobile resource conversion preserved alpha. It also changed 36,192 of 1,045,746 colour channels above the cut-off in the first mip level, by up to 118 byte values. This affects colour filtering round fine leaf edges. The [initial readback](leaf-before.txt) exposed a difference that checking file dimensions would miss. Turning off PNG compression alone left the conversion through text stripping. Both options are now off for the iOS and tvOS targets in [project.yml](../../../Game/project.yml).

All four Release bundles matched all 17 [input files](resources.sha256). The [Metal readback](leaf-packages.txt) matched the source byte for byte at every level of the eleven-level leaf pyramid. The test then deliberately converted a leaf in a disposable copy. Both checks rejected it, as shown in the [control readback](leaf-control.txt). All texture reads used the M3 Pro, including the files copied from the mobile builds.

## Repeat on Mac

From the [game folder](../../../Game), run `CHECK_ARMS=1 AUDIO_PROOF_PACED=1 Tools/test.sh` for the [extended suite](test.txt). The [bundle checker](../../../Game/Tools/check-bundle.sh) takes built app paths as arguments. The separate [leaf test](../../../Game/Tests/LeafReadback.swift) takes the original and one or more packaged files. Supply a new empty output folder for each renderer run.

```sh
Tools/check-bundle.sh ../Builds/Nutty.app
xcrun swiftc -O Tests/LeafReadback.swift -o "$TMPDIR/NuttyLeaf"
"$TMPDIR/NuttyLeaf" Assets/Leaf.png ../Builds/Nutty.app/Contents/Resources/Leaf.png
MOTION_HZ=60 MOTION_FRAMES=64 Tools/inspect.sh "$(mktemp -d)" --motion
MOTION_HZ=120 MOTION_FRAMES=64 Tools/inspect.sh "$(mktemp -d)" --motion
```

The suite checked 25,508 sound conditions and found all 398 contact windows within 5 ms in the software graph. It also checked 6,157 continuous-contact cases and 1,039 run conditions, 332 paw checks and 4,779,515,334 vertex samples in 103,323 poses. See [the wider grip sweep](../Grips/README.md), [sound evidence](../Audio/README.md) and [tilt stress tests](../Controls2/README.md). No test here supplies device heat, human reaction time or loudspeaker judgements.
