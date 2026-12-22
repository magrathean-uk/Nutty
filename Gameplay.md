# Nutty · the old oak

Climb 18 metres. The squirrel runs for you. Aim for the clear side of each branch. Release the turn to stay on that side. A graze slows the climb. A hard hit ends it. The best height stays on the device.

[Play on an Apple silicon Mac](../Builds/Nutty.app) · [Local ZIP](../Builds/Nutty-Mac.zip) · [Open the Xcode project](Nutty.xcodeproj) · [Test results](CHECKPOINT.md)

## Controls

| Platform | Start, pause and retry | Steer |
| --- | --- | --- |
| iPhone | Hold portrait and steady for half a second. Tap Start climb. Pause and resume to reset neutral. | Tilt towards the gap. Switch Tilt to Drag on the start or pause screen for touch only. Drag is automatic without motion hardware. |
| Mac | Space or Return to start, pause, resume or retry. Escape pauses. | Left and right arrows, A and D, or drag across the bark. |
| Apple TV | Select the action on screen. Play/Pause toggles the climb. Menu pauses during play. | Short remote moves or a controller's left stick or D-pad. Hardware testing is pending. |

The first opening is on the **left**. Move right before the next branch and keep that line past the third. Swing left for the last one. You can turn all the way round. A clean front route takes 12.5 seconds.

The gauge on hardware shows recent presentation rate. The 60 or 120 Hz control appears on supported displays. It requests a cadence. The default is 60. Neither setting promises that rate.

## Build

The checked-in project includes the resources. There is no asset download, service login or remote rendering during play. Use Xcode with the corresponding platform installed. Choose the Nutty scheme for portrait iPhone, NuttyMac for Mac or NuttyTV for Apple TV. Device installation requires an appropriate local development team and provisioning. No key or account is included. The local arm64 Mac build has an ad hoc signature for testing.

This snapshot used Xcode 27.3 (27C47), Swift 6.4.4 in Swift 5 language mode, SwiftUI, MetalKit, Metal Shading Language, Core Motion, Game Controller and AVAudioEngine. It uses the conventional Metal command queue. The project minimums are iOS 17, macOS 14 and tvOS 17. Those are deployment targets. Device qualification remains separate. XcodeGen 2.49.1 can regenerate the project from `project.yml` if its structure changes.

## Reproduce the checks

Run from this directory. The render tools need Apple silicon with Metal, the Xcode toolchain and a writable output directory. Use a fresh folder for each comparison.

| Command | Result |
| --- | --- |
| `Tools/test.sh` | Synthetic tilt, paw anchors and reach, branch geometry, repeatability, edge and steering checks. |
| `SAMPLE_COUNT=726 Tools/inspect.sh /tmp/nutty-poses` | Six poses then 720 offscreen command timings. |
| `FRAME_WIDTH=4608 FRAME_HEIGHT=8192 SAMPLE_COUNT=3 Tools/inspect.sh /tmp/nutty-8k` | Start, first approach, then clear bark. |
| `Tools/film.sh /tmp/nutty-run` | A successful run with sound, via FFmpeg with libx264. Set `REPLAY_IMPACT=1` for a neutral impact. |
| `KEYBOARD_TEST=1 Tools/window.sh` | Exercise Space, arrows, Escape, Return and A via the test process's local key monitor. No events are posted to the rest of macOS. |
| `FRAME_CSV=/tmp/nutty-60.csv Tools/window.sh` | One test window, fixed steering, live Metal presentation. Set `REQUEST_HZ=120` on a fast panel and use another CSV path for the faster comparison. |

For a series of repeated Mac runs, set `CLIMBS` and save the log alongside the per-run files. The report requires Python 3. It checks the sequence of submissions, records missing timestamps and separates the wait after each finish from active play. The test aborts on serious or critical thermal state.

```sh
out=$(mktemp -d)
FRAME_WIDTH=1206 FRAME_HEIGHT=2622 REQUEST_HZ=60 CLIMBS=96 FRAME_CSV="$out/frame" Tools/window.sh > "$out/run.log"
python3 -B Tools/timing.py "$out/run.log" "$out/frame" 96 "$out/measurements"
```

Use the Nutty scheme's UI test on an iPhone simulator for start, pause, resume, neutral collision and retry. Screenshots are attached to the result. Simulator timing is excluded. For a physical test follow the [development plan](../12-Development-plan.md).

## Where the picture and sound come from

The [8K masters](../Materials/Climb-8K/README.md) supply the trunk. The game packs colour and occlusion into Bark, tangent normals and height into Grain, and a smaller local scan into Detail. The whole-trunk atlases are 1,024 × 8,192. A low-frequency height field displaces the surface and positions the paws. Green Sanctuary forms the distant canopy. Nearby wood, leaves, paws, claws and fur are separate meshes. The reference image is outside the runtime bundle.

The sound bank combines four wood contacts, a crack, brush-on-wood friction and a stereo forest bed with synthetic air and small transients. The source recordings are proxies for a squirrel's contacts. The [asset register](../13-Asset-register.md) records the original files and credits. To rebake only when the source library is present, use `Tools/prepare-assets.sh` with Homebrew libpng, Clang, ImageMagick and FFmpeg. It replaces the derived resources in Assets.

[Full climb](../Captures/Full-climb.mp4) and [impact](../Captures/First-impact.mp4) run the actual simulation and 3D renderer with fixed steering. The exporter reconstructs stereo from the decoded game buffers at the simulation's contact times. It uses repeatable sample choices, omits the HUD and holds the last frame for the sound tail. Video cadence is set during export. The [8K shot](../Captures/First-branch-8K.png) samples a smaller first turn at 2.94 m. The [simulator shot](../Captures/Simulator-Climbing.png) includes the live interface. The [concept and icon prompts](../Concepts/README.md) are kept separately.
