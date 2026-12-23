# Nutty · the old oak

Climb 18 metres. The squirrel runs for you. Turn towards clear bark and release to stay on that side. A graze slows you down. A square hit ends the attempt. Best height stays on the device.

[Play on an Apple silicon Mac](../Builds/Nutty.app) · [Local ZIP](../Builds/Nutty-Mac.zip) · [Open the Xcode project](Nutty.xcodeproj) · [Test results](CHECKPOINT.md)

## Controls

| Platform | Start, pause and retry | Steer |
| --- | --- | --- |
| iPhone | Hold portrait and steady for half a second. Tap Start climb. Pause and resume to set a fresh neutral. | Tilt towards the gap. Switch Tilt to Drag on the start or pause screen for touch only. Drag is automatic without motion hardware. |
| Mac | Space or Return to start, pause, resume or retry. Escape pauses. | Left and right arrows, A and D, or drag across the bark. |
| Apple TV | Select the action on screen. Play/Pause toggles play. Menu pauses during a run. | Short remote moves or the controller's left stick or D-pad. Hardware testing is pending. |

**First route.** Go left of the 3.6 m bough. Move right before 7.6 m and keep that line past 12 m. Swing left for the 16 m branch. The trunk is open all the way round. A clean run takes 12.5 s.

**Tilt.** Neutral follows the angle held before the start. The dead zone is 2° and full steering is 15°. Each 120 Hz simulation tick takes the last gravity sample actually available by that tick. A detected motion interruption, a flat phone or a controller change pauses play. Touch cannot take over a calibrated tilt run when a thumb brushes the screen. The [steering sweep](../Captures/Measurements/Steering/README.md) explains the extra metre at the last turn.

**Frame counter.** The gauge reports recent presentation rate on hardware. The rate button appears on supported displays. The default request is 60 Hz. A 120 Hz request needs a fast display and enough rendering time.

## Build and runtime

The Xcode project includes the resources. There is no asset download, service login or remote rendering during play. Choose the Nutty scheme for portrait iPhone, NuttyMac for Mac or NuttyTV for Apple TV. Device installation needs a local development team and provisioning. The arm64 Mac build has an ad hoc signature for local testing.

This checkout has been built with Xcode 27.3 (27C47), Swift 6.4.4 in Swift 5 language mode, SwiftUI, MetalKit, Metal Shading Language, Core Motion, Game Controller and AVAudioEngine. The minimum targets are iOS 17, macOS 14 and tvOS 17. XcodeGen 2.49.1 regenerates the project from `project.yml` when the file list changes.

The renderer uses a conventional Metal command queue. Mac uses a [Metal display link](https://developer.apple.com/documentation/quartzcore/cametaldisplaylinkdelegate/metaldisplaylink%28_%3Aneedsupdate%3A%29) and presents the supplied drawable after commit. The game [requests a one-frame latency](https://developer.apple.com/documentation/quartzcore/cametaldisplaylink/preferredframelatency). Window composition can add time. Mobile platforms retain MetalKit scheduling pending device evidence. The simulator uses a fallback without presentation callbacks.

## Reproduce the checks

Run from this directory. The render tools need Apple silicon with Metal, the Xcode toolchain and a writable output folder. The full checks also use Python 3. Use a fresh folder for each comparison.

| Command | Result |
| --- | --- |
| `Tools/test.sh` | Motion delivery, control replays, recovery windows, audit logic, contact math, paw placement on Metal, material agreement, moss root placement, sound and bypass searches. |
| `Tools/inspect.sh /tmp/nutty-poses` | Six poses from the actual simulation. Set `SAMPLE_COUNT=726` to add 720 offscreen GPU timings. |
| `FRAME_WIDTH=4608 FRAME_HEIGHT=8192 SAMPLE_COUNT=3 Tools/inspect.sh /tmp/nutty-8k` | Start, first approach and clear bark at 8K. |
| `Tools/inspect.sh /tmp/nutty-coverage --visibility` | Compare culled and complete draws pixel by pixel. Measure how much connected branch geometry survives depth testing and the HUD exclusion. |
| `CHECK_ROUTES=1 CHECK_PAIRS=0 Tools/inspect.sh /tmp/nutty-lines --visibility` | Replay 68 reachable entries. Compare real colour and depth-tested shape during the last 1.1 s of each threatening approach. |
| `LOOPS=5 STEP=3 Tools/inspect.sh /tmp/nutty-cost --cost` | Offscreen timing for the shadow and colour stages on GPUs with Metal timestamp counters. Stages can overlap. |
| `Tools/inspect.sh /tmp/nutty-materials --study` | Keep camera and output fixed while comparing 2K and 4K detail, then edge sampling. The reference is rendered at four times each output dimension. Requires Homebrew libpng and about 650 MB of scratch space. |
| `Tools/film.sh /tmp/nutty-run` | Successful run with stereo, via FFmpeg with libx264. Choose `REPLAY_IMPACT=1` for an impact or `REPLAY_GRAZE=1` for a scrape and recovery. |
| `Tools/panel.sh /tmp/nutty-panel` | Exercise the [Mac interface](../Captures/Measurements/Controls/README.md), change rate, pause, hit, retry and reach the crown by drag. Inject synthetic gravity into the callback path, break the stream and change the neutral. Replay all three recordings. |
| `KEYBOARD_TEST=1 Tools/window.sh` | Exercise Space, arrows, Escape, Return and A in the test window. Input events stay in that process. |
| `FRAME_CSV=/tmp/nutty-60.csv Tools/window.sh` | A separate Metal window with scripted steering. It omits the SwiftUI overlay. `Tools/timing.py` reads the per-climb files for comparison with earlier tests. |

The Nutty scheme has an iOS simulator test for start, pause, resume, impact and retry. It attaches screenshots to the result. Exclude simulator timings. For a physical test follow the [development plan](../12-Development-plan.md).

## Record a steering attempt

Recording is off by default. To collect one play session locally, set `NUTTY_RECORD=1` in the launch environment. Each finished or failed run writes a separate CSV in `Nutty-Steering` under the app's Documents folder on iOS or its Caches folder on Mac and tvOS. On Mac, `NUTTY_RECORD_DIR` selects a different absolute output folder. Remove the launch setting to end collection.

Rows contain relative times, the selected input, sample and delivery times when using tilt, the demand consumed at each tick, the resulting path and contact events. Pauses separate segments. Raw sensor axes and device identifiers stay out of the file. The exporter validates every tick against the current simulation before making a film. It omits pauses. Recordings from an older layout can fail validation.

```sh
out=$(mktemp -d)
NUTTY_RECORD=1 NUTTY_RECORD_DIR="$out/inputs" KEYBOARD_TEST=1 Tools/window.sh
REPLAY_CSV="$(find "$out/inputs" -type f -name '*.csv' -print -quit)" Tools/film.sh "$out/movie"
```

## Measure the whole app

```sh
out=$(mktemp -d)
xcrun swift Tools/MeasureMac.swift ../Builds/Nutty.app "$out/run" 1200 60
python3 -B Tools/verify-audit.py "$out"/run/Nutty-audit-* --csv "$out/passes.csv" \
  --pacing "$out/pacing.csv" --targets "$out/targets.txt"
```

The Mac tool opens one visible copy without taking keyboard focus, mutes the output mixer, runs scripted climbs and closes that copy. It preserves best height. Use a new folder and 120 for the second rate. Keep the window visible. The file records each submission, the scene being drawn, actual presentation times, GPU durations and the sampled memory footprint. The summary uses a single fixed schedule after warm-up. The Python check independently bins the frames and exports percentiles by close pass. The pacing file separates transitions, close passes and consecutive minutes. The targets file tests the rolling worst minute, total slots, adjacent misses and p95 limits including each observed pass. Only a full mixed run qualifies for comparison. The draw CPU clock excludes SwiftUI, sensor callbacks and other work outside the draw function. A complete log can still miss the performance targets.

Set `AUDIT_SCENARIO=mixed` for a cycle of clean climb, glancing contact and recovery, direct impact, then clean climb. The default repeats only the clean route. Both rerun on the draw after a terminal pose. Check the completion counts and each retry against the 120 Hz physics clock. Every full mixed cycle contains two 1,500-tick finishes, one 1,518-tick recovery and a 328-tick hit. The measurement includes retries, the overhead of the recording itself and all three sounds.

On Mac only, `AUDIT_PIXELS=1206x2622` fits a phone-shaped view in the window and fixes the Metal colour and depth targets at that many pixels. It exercises that rendering workload on the Mac GPU. The window server still scales it. This switch supplies no phone timing, touch or heat data.

```sh
out=$(mktemp -d)
AUDIT_SCENARIO=mixed AUDIT_PIXELS=1206x2622 xcrun swift Tools/MeasureMac.swift ../Builds/Nutty.app "$out/run" 1200 60
python3 -B Tools/verify-audit.py "$out"/run/Nutty-audit-* --csv "$out/passes.csv" \
  --pacing "$out/pacing.csv" --targets "$out/targets.txt"
```

For a device audit use the equivalent Xcode launch settings `AUDIT_SECONDS=1200` and `AUDIT_HZ=60`. Results go into a dated subfolder of Documents, or Caches on tvOS. Keep unmuted physical play and external latency measurements separate from the repeatable scripted workload. A frame audit disables input recording.

## Where the picture and sound come from

The [nine 8K panel sets](../Materials/Climb-8K/README.md) supply colour, relief and growth. The game packs colour, occlusion and roughness into Bark and tangent normals with height and growth into Grain. Each whole-trunk atlas is 2,048 × 8,192. A separate 4,096-square scan supplies nearby fissures. The renderer displaces the trunk and seats the claw tips against the actual triangular surface. The 2,048-square moss atlas uses nine cutouts with fixed roots. Fronds bend at paw contact. Green Sanctuary supplies distant light and canopy. Nearby wood, leaves, fur and claws are separate geometry. The concept image stays outside the game.

The live mixer uses four recorded wood hits, a crack, brush-on-wood friction and a stereo forest bed. It adds air rush and short claw sounds. Each side cycles through different grips, with the growth at the actual landing changing their tone. A glancing contact scrapes on the struck side. A square collision triggers the crack. The source recordings stand in for squirrel contacts. The [asset register](../13-Asset-register.md) records original files and credits.

The [full run](../Captures/Full-climb.mp4), [graze and recovery](../Captures/Close-pass.mp4) and [impact](../Captures/First-impact.mp4) use the 3D renderer and the same contact logic. Offline export uses repeatable sound choices, leaves out the interface and holds the final pose for the sound tail. Its frame rate is set during export. The [8K approach](../Captures/First-branch-8K.png) uses a smaller first turn to keep the bough above the paws.

To rebake from the full source library use `Tools/prepare-assets.sh` with Xcode's Metal tools, Homebrew libpng, Clang, ImageMagick and FFmpeg. This replaces derived resources. The app opens without the library.
