# First oak · control and clock baseline

[Current tree and package checks](../Wind/README.md) · [Current Mac app](../../../Builds/Nutty.app) · [Controls](../../../Game/Gameplay.md) · [Handover](../../../Game/CHECKPOINT.md)

**Local revision `8624c0e`.** The input queue now respects which keys, stick samples, drag changes and remote moves had arrived at each physics step. The Mac view uses the display link’s prediction to smooth small variations between callbacks. Each draw records the original and displayed simulation positions during an audit. The tree, paws, contact solver, sound mix and route match the [earlier art checks](../Oak/README.md).

## Try the course

| [Start](Panel/Ready.png) | [Approach](Panel/Climbing.png) | [Impact](Panel/Impact.png) | [Finish](Panel/Crown.png) |
| --- | --- | --- | --- |
| ![Start](Panel/Ready.png) | ![On the trunk](Panel/Climbing.png) | ![Lost grip](Panel/Impact.png) | ![Reached the crown](Panel/Crown.png) |

The Mac panel test composited the live SwiftUI controls over the game’s Metal view for the screenshots. [Pause](Panel/Paused.png) and [ready after recalibration](Panel/Steady.png) complete the sequence. The counter is a short sample. Use sustained measurements to judge frame pacing.

| Input in the test window | Result | Reproducible record |
| --- | --- | --- |
| Leave steering neutral through a pause and resume | Hit the first branch at 3.355287 m after 328 steps | [Impact](Panel/impact.csv) |
| Drag after retry | Steered on 400 of 1,500 steps and reached 18 m | [Drag](Panel/drag.csv) |
| Synthetic gravity through the motion path | Paused after 48 steps when the feed stopped. Recalibrated, resumed and finished at step 1,500 | [Tilt](Panel/tilt.csv) |
| Local key events inside a separate window | Turned, paused after step 229, resumed and reached 18 m in 1,500 steps | [Keys](Panel/keyboard.csv) |

All 4,828 physics ticks and their contacts matched on [independent replay](Panel/replay.txt). The oldest gravity sample used during the interruption was 84.2 ms old. Every sample was available before its tick. The [interface](Panel/test.txt) and [keyboard](Panel/keys.txt) logs include a sandbox extension diagnostic from the harness. All test inputs stayed in the app. These checks do not cover a physical sensor, a remote or human reaction time.

## What passed

- [Release build evidence](builds.txt) covers Xcode 27.3, Swift 6.4.4 and the 27.3 SDKs for macOS, iOS, iOS Simulator and tvOS. The four builds reported a skipped App Intents metadata step. They have no App Intents. The mobile builds are unsigned. The arm64 Mac app passed strict ad hoc signature verification and a [new launch and exit](launch.txt). The archived ZIP passed its checksum and integrity checks.
- [Seventeen resource files](resources.sha256) matched the source bytes in every build. All 44 leaf texture levels across those packages matched in [Mac Metal readback](leaf-packages.txt). Both resource and image checks rejected a [deliberately reprocessed test leaf](leaf-control.txt). This checks the data going into a phone package. It cannot verify how a phone displays it.
- The [full suite](test.txt) passed 1,039 course checks, 6,157 contact checks, 332 paw checks and 25,508 sound checks. The extended paw sweep sampled 103,323 poses. The [control timing sweep](../Hand/README.md) covered 7,920 trials and 8,295,560 simulation steps. The [tilt sweep](../Controls2/README.md) covered 972 streams on four draw schedules.
- [Pose interpolation](../../../Game/Sources/PoseTiming.swift) passed 48,000 synthetic checks. Each correction stays within the simulated step and at most 1.875 ms from the raw position. [Four earlier runs](../ClockBase/README.md) show the effect calculated from old timing data. [Six shorter comparisons](../ViewPulse/README.md) support keeping the Metal display link on Mac.

## One accelerated audio failure

An [accelerated offline test](accelerated.txt) could not match one fallback grip at sample 117,200. Energy was present in all 91 windows of that run. The test still failed its attack timing or level check. An offline render can outrun the asynchronous player queue. This trace alone cannot identify the cause.

The suite now advances the contact graph at wall-clock speed by default. All 398 expected windows across the recorded and fallback sound banks passed. The largest measured attack offset was 240 samples at 48 kHz, or 5 ms. The wall-clock driver itself woke up to 7.55 ms late. Neither number measures output latency at a speaker. The accelerated stress check remains available with the original limits. No game sound was changed to obtain this pass.

## Repeat

From [Game](../../../Game) run `CHECK_ARMS=1 Tools/test.sh` for the full checks or `AUDIO_PROOF_PACED=0 Tools/test.sh` for the accelerated stress mode. [Controls and build instructions](../../../Game/Gameplay.md) cover the local panel tests, recording and the replay of a compressed audit. The [live timing handover](../../../Game/CHECKPOINT.md) covers the interactive Mac window. The fixed-rate movies are offline exports.
