# Nutty · how to play, build and check it

The squirrel runs up the trunk for you. Turn towards clear bark and release to stay on that side. A graze slows you down. The start screen has two buttons, Start climb and Options. Your best is kept on the device.

**The climb.** Tree after tree until the hearts are gone. You start with three, at Hard with two. A square hit costs one: the squirrel slides back below the branch on the open side and climbs on. On top of each tree it leaps to the next by itself, in 1.4 seconds, and lands facing the way it was going.

**The bolder leap.** From the third leap on, more than one in four offers a choice. A string of acorns bends round the last two metres of bark to one side, hangs in the air on threads of gossamer and goes on up the next trunk. Hold the turn to that side for the last metre and a third of a second in the air, and the squirrel lands up to a metre and a half higher and further round, at three times the usual speed. The metres saved count, there are eleven acorns on the way, the first two in the air only for who leaps off close to the string, a whole string earns three more, and now and then a strawberry lies at its end. Let go too soon, or do nothing, and it lands where it always lands, with no heart lost. No choice is offered where a gust would push. Both landings are proved for every tree when it is grown.
The old 18 m practice oak is no longer offered to players. It stays in the app for the tests and measurements, which open it with `NUTTY_KIND=practice` in the launch environment.

| On the bark in the endless climb | What it does |
| --- | --- |
| Acorn | Counts one. The last acorn of a full trail counts two. A trail runs along the bark beside the easy line. |
| Wild strawberry | Gives back one lost heart. With every heart it counts as an acorn. At Hard they are half as frequent. |
| Maple keys | A quarter faster for two seconds: 6.25 m/s at full speed. From the second Standard tree on it lasts 1.7 seconds. A third faster for a second and a half at Hard. A hit in that time ends it and costs no heart. |
| Fireball | The squirrel burns for six seconds, runs an eighth faster and goes straight through every branch that it or its flames touch. The first branch gives one acorn, the second two, the third three. No heart is lost, and bark, ice and wind do not matter. It burns on through a leap. A second one meanwhile starts the six seconds again, and a boost waits until the fire is out. What stands within 0.8 seconds after the last flame burns too, one second at Easy. Rare: the first lies on the third or fourth tree, at Hard on the second, and then one on every sixth to eighth, right before a branch. |

**The pace.** The squirrel starts at 2.75 m/s and reaches 5 m/s after 56 metres, about 15 seconds into a clean run. There it stays. A square hit takes 20 metres off that ramp, which are made good in about four seconds. After a leap the pace is back in about a second and a half, after a graze sooner. Turning is half as strong again as on the practice oak. Rows stand further apart the faster they are met, about 10.5 m at full speed, and come into view 8 m ahead. The last turn that still works is never less than 1.1 seconds after that. That is the first oak at Standard. From there on every tree asks a little more, see Pace. The practice oak keeps its even 1.5 m/s.

**The gait.** Above about 2 m/s the squirrel bounds. Both hands land almost together, one a tenth of a stride ahead, then both hind feet, then it is in the air for a moment. The leading hand changes now and then. A stride is 0.42 m at a walk and 0.90 m at 5 m/s, so there are never more than six bounds a second. The head sinks a few millimetres as the hands take the weight. Reduce Motion takes that away, and the opening of the view and the dust in the air with it.

Every tree is 175 to 195 metres tall, so a leap comes every 38 seconds or so. The first tree is always the same oak. From the second on, every run grows new ones. The openings get narrower and the rows a little closer over the first three trees. The day moves on with the metres you climb: morning at the start, noon at 120 m, evening at 300 m, dusk at 420 m, night from 480 m and dawn at 690 m, then the next day. After 120 m a shower can pass over, and about one tree in three is in autumn leaf. Wet bark looks and sounds wet. It never grips any less.

**The start screen.** A red squirrel waits beside the trunk, in the pose of the app icon, and looks at you. Press Start and the camera swings in behind it and into its head, or stays behind it if you chose that view. The climb begins when the camera is there, a second later. A retry starts at once. With Reduce Motion the picture fades instead.

**The year and the weather.** A run begins in one of the four seasons and climbs on through the year, 450 metres to a season. The very first run begins in late summer. Weather belongs to the season: showers, gusts, wet leaves, snow, frost and thaw.

- **Dry bark holds as ever.** On wet bark a turn runs on a little after you let go. On wet moss, wet leaves, snow and most of all ice it runs on further. Let go earlier. A turn starts as fast as always.
- **Look for the patch.** It shines, or it is icy, white or covered in leaves, long before you reach it. Go round it, or cross it gently: a hard turn on it tears the claws loose for a moment. That costs speed and never a heart.
- **The side away from the weather is drier**, so there is always a better line.
- **A gust comes through the crowns first.** Then it pushes the squirrel a little round the trunk, away from where it blows. Steer against it, or go behind the trunk. It lets go before the next branches.
- **Weather changes grip** in Options turns the effect off. The weather can still be seen and heard. The practice oak is always dry.

**Two views.** You look through the squirrel's eyes or from behind it. Switch at any time with the button under Pause, in Options or with V on a Mac. In a climb the camera waits for open bark before it moves, and the button pulses until then. Steering and rules are the same in both.

[Mac build notes](../Builds/README.md) · [Open the Xcode project](Nutty.xcodeproj) · [Test results](CHECKPOINT.md)

[Watch the endless climb](../Captures/Previews/Endless.mp4) · [Watch the breeze and climb](../Captures/Previews/Breeze-and-climb.mp4) · [Compare all four main forks](../Captures/Four-branches.jpg) · [Circle left](../Captures/Previews/Turn-Left.mp4) · [Circle right](../Captures/Previews/Turn-Right.mp4)

Leave the squirrel still at Start to see the wood and foliage move. Pause holds the wind. Reduce Motion stops the wind and collision impulse. Steering still turns the view and changes which parts of the crown are visible.

## Controls

| Platform | Start, pause and retry | Steer |
| --- | --- | --- |
| iPhone | Tap Start climb, however you hold the phone, flat on the table included. Pause and resume to set a fresh neutral. | Tilt towards the gap. Choose Drag in Options for touch only. Drag is automatic without motion hardware. |
| Mac | Space or Return to start, pause, resume or retry. Escape pauses. The up and down arrows move a ring from button to button, left and right change a setting, Return presses it and Escape goes back. With Keyboard navigation on, Tab moves to Options and Space opens it. Closing the window quits. | Left and right arrows, A and D, or drag across the bark. |
| Apple TV | Select the action on screen. Play/Pause toggles play. Menu pauses and resumes a run. On the start and result screens it leaves the app. | Short remote moves or the controller's left stick or D-pad. Hardware testing is pending. |

After a pause the endless climb counts 3, 2, 1 before it goes on. With a game controller the cross or the left stick moves the same ring as the arrows of a Mac, A presses and B goes back. Until something has been pointed at, A starts the climb.

**Pace.** Easy, Standard or Hard in Options, before a climb. Each has woods of its own, grown and proved at the speed at which they are climbed, and a best of its own.

| Pace | Speed | From one row to the next, at full speed | Least time to begin a dodge | Hearts | An acorn counts |
| --- | --- | --- | --- | --- | --- |
| Easy | 0.8 × | 2.4 s | 1.3 s | 3 | 1 |
| Standard, first tree | 1 × | 2.2 s | 1.1 s | 3 | 1 |
| Standard, second to sixth tree | 1.06 to 1.2 × | 1.3 to 1.1 s | 0.73 to 0.53 s | 3 | 1 |
| Hard, first to third tree | 1.25 to 1.7 × | 1.1 to 1 s | 0.55 to 0.42 s | 2 | 2 |

Easy is the same all the way. The other two grow quickly over the first trees and slowly after that, up to 1.35 and 1.85 times the usual speed. The pace changes only in a leap. The harder a tree, the more of its rows force a turn, the narrower the gaps, and the more rows have their way through on the far side of a wall of two branches. The leap is the breath between two hard stretches. At Hard a hit takes 34 metres off the ramp and wind and ice are 1.4 times as strong. `Tests/PlayerChecks.swift` measures with models of three players how long people last.

**After a run.** The result screen says which side of a branch was caught and where the gap began. A strip of unrolled bark shows the way up to it. Practise that branch puts the squirrel back on the last clear bark below it, at the speed it had there, and counts 3, 2, 1. Passing the branch, hitting it or one press leads back to the result. Nothing in practice counts. Below that stands one goal at a time. After six runs without it another one is offered, and the first comes back later.

**Records and coats.** Options keeps the best climb at each pace, the most trees and acorns in a run, the longest stretch without a hit, and the metres, acorns, goals and days in all. They are kept twice, in the settings of the app and in a file, each with a checksum, so that one broken copy loses nothing. Apple TV has only the settings. Reset asks first. Acorns earn natural coats of the red squirrel and are not spent. A reset leaves the coats.

**First route on the practice oak.** Go left of the 3.6 m bough. Move right before 7.6 m and keep that line past 12 m. Swing left for the 16 m branch. The trunk is open all the way round. A clean run takes 12.5 s.

**Tilt.** Keep the phone in portrait. There is nothing to hold still for. Straight ahead is the way you held the phone for most of the last second, so the jolt of your thumb does not count. While the camera moves in from the start screen, and during the 3, 2, 1 after a pause, the game goes on looking and takes the hold it finds at the end. A quick retry keeps the last one, because your hands are often still in a lean. Return to that hold after a turn to brake. The dead zone is 2° and full steering is 15°. Each 120 Hz simulation tick takes the last gravity sample actually available by that tick. Nothing about the sensor pauses play. When readings come late, the last lean holds for a quarter of a second and then fades to straight on until the next one comes. Near flat, the sideways part of gravity steers in place of the angle. After a second without any reading, a finger may steer as well. Only leaving the app, a controller that comes or goes, and the pause button pause a climb. Otherwise touch cannot take over a tilt run when a thumb brushes the screen, and swipes from the edge belong to the game first. The [steering sweep](../Captures/Measurements/Steering/README.md) explains the extra metre at the last turn.

**Control timing.** Each turn, release or remote pulse first applies at a physics step that can see it. If two steps are due in one draw, a late key press only affects the second. An analogue stick enters the queue at the time it is read. A held stick overrides a remote pulse on Apple TV. [Compare the same turns across draw rates](../Captures/Measurements/Hand/README.md).

**How the view moves.** On Mac, the [pose clock](Sources/PoseTiming.swift) uses the display link’s predicted presentation time to reduce changes in apparent speed when a draw starts early or late. It can move the picture by at most 1.875 ms. It stays between the two most recent physics states and leaves steering, contacts and sounds on the same ticks. It cannot fill a missed display slot. The iPhone and Apple TV use the unadjusted fraction.

**Frame counter.** Switch it on in Options to see the recent presentation rate on hardware. The distance counter updates when a new tenth of a metre is visible. The 120 Hz switch appears there on supported displays. The default request is 60 Hz. A 120 Hz request needs a fast display and enough rendering time.

## Build and runtime

The Xcode project includes the resources. There is no asset download, service login or remote rendering during play. Choose the Nutty scheme for portrait iPhone, NuttyMac for Mac or NuttyTV for Apple TV. Device installation needs a local development team and provisioning. The archived Mac build has an ad hoc signature for local testing. Build the current source for the renderer comparison.

This checkout has been built with Xcode 27.3 (27C47), Swift 6.4.4 in Swift 6 language mode with complete concurrency checking, SwiftUI, MetalKit, Metal Shading Language, Core Motion, Game Controller and AVAudioEngine. The minimum targets are iOS 17, macOS 14 and tvOS 17. XcodeGen 2.49.1 regenerates the project from `project.yml` when the file list changes.

Metal 4 runs at native resolution on supported single-sample devices from iOS 26, macOS 26 or tvOS 27.2. The project builds a second shader library for MSL 4.1 on OS 27 or later. Simulators, older devices and MSAA tests use the original Metal queue.

For the [graphics comparison](../Captures/Measurements/Metal4/README.md), set `NUTTY_METAL=legacy` for the original queue and shader library or `NUTTY_METAL=4` to require the new queue. MetalFX Spatial is off by default. Set `NUTTY_METALFX=1` to request it at 85% width and height, or `NUTTY_METALFX=adaptive` to test automatic switching under GPU pressure. Check the recorded scaled frame count. Both options can stay native if the scaler is unavailable.

Mac uses a [Metal display link](https://developer.apple.com/documentation/quartzcore/cametaldisplaylinkdelegate/metaldisplaylink%28_%3Aneedsupdate%3A%29) and presents the supplied drawable after commit with Metal 4. The original queue asks the command buffer to present it once the frame is scheduled. The game [requests a one-frame latency](https://developer.apple.com/documentation/quartzcore/cametaldisplaylink/preferredframelatency). Window composition can add time. Mobile platforms retain MetalKit scheduling pending device evidence. The simulator uses a fallback without presentation callbacks.

## Reproduce the checks

Run `Tools/check-bundle.sh /path/to/current/Nutty.app` with one or more freshly built apps to check both shader libraries and compare the final files with [the source assets](../Captures/Measurements/Wind/resources.sha256). The [cross-platform readback](../Captures/Measurements/Wind/README.md) also checks every mip level of the translucent leaves.

Run from this directory. The render tools need Apple silicon with Metal, the Xcode toolchain and a writable output folder. The full checks use Python 3.15.3. The offline C++ tools now use C++23. Use a fresh folder for each comparison.

| Command | Result |
| --- | --- |
| `GRAPHICS_FRAMES=300 Tools/graphics-check.sh /tmp/nutty-graphics` | Compare GPU and CPU times for identical poses, check concurrent draws and resizing, and save three PNGs. Requires macOS 27, Metal 4 and MetalFX Spatial support. |
| `Tools/test.sh` | Rules of the endless climb, model players at full speed, the strides of the bound, 10,000 grown trees, the path of the leap, motion delivery, control replays, recovery windows, audit logic, contact math, paw placement on Metal, material agreement, moss root placement, sound and bypass searches. |
| `PART=growth Tools/test.sh` | One part of it by itself: `motion`, `growth` (how the wood grows and whether it is fair), `trees` or `sound`. [Pull requests](../.github/workflows/checks.yml) run the four side by side. |
| `Tools/jump.sh [ascent\|forest\|flight\|bend]` | A small size of the checks that the two landings and the camera behind the squirrel need, each about a minute. `JUMP_WOODS` and `JUMP_TREES` ask for more. |
| `Tools/inspect.sh /tmp/nutty-sky --forest` | Test the world-space sky in both turn directions, after a full turn, 10 m higher and with the camera still. For landscape set `FRAME_WIDTH=1024 FRAME_HEIGHT=576`. |
| `FOREST_SECONDS=1200 FOREST_RATE=60 Tools/inspect.sh /tmp/nutty-breeze --forest` | Measure serial offscreen rendering at 1,206 × 2,622. Set `NUTTY_METAL=4` or `NUTTY_METAL=legacy` to compare queues. Keep MetalFX off. The log names the actual renderer and shader library. Check the 120 Hz route and every draw with `python3 -B Tools/verify-forest.py /tmp/nutty-breeze/pace.csv --hz 60 --seconds 1200`. Use a new folder for a different rate. |
| `FOREST_PACKAGE="/path/to/current/Nutty.app" FRAME_WIDTH=1206 FRAME_HEIGHT=2622 Tools/inspect.sh /tmp/nutty-pair --forest` | Compare 97 sky and full-scene draws against the actual Mac package. With a positive `FOREST_SECONDS` this loads its resources for timing instead. |
| `LEADER_VIEWS=1 SAMPLE_COUNT=8 Tools/inspect.sh /tmp/nutty-forks` | Compare all four front limbs from 2.45 m and 1.08 m below their bases, at the same relative angle. |
| `OFFLINE_VIEWS=1 FRAME_WIDTH=1206 FRAME_HEIGHT=2622 Tools/inspect.sh /tmp/nutty-offline` | The game at the three poses of the [offline stills](../Materials/AIRR-05/CPU-2026-12-24/README.md) where a hard lip shows at the branch. The game has none. |
| `Tools/inspect.sh /tmp/nutty-poses` | Six poses from the actual simulation. Set `SAMPLE_COUNT=726` to add 720 offscreen GPU timings. |
| `FRAME_WIDTH=4608 FRAME_HEIGHT=8192 SAMPLE_COUNT=6 Tools/inspect.sh /tmp/nutty-8k` | Six 8K portrait stills from the start to the crown. |
| `CONTACT_VIEWS=1 SAMPLE_COUNT=11 Tools/inspect.sh /tmp/nutty-brace` | The final frames of an impact, recoil and a close graze. |
| `CHECK_ARMS=1 ARM_BATCHES=8 Tools/inspect.sh /tmp/nutty-arms --grips` | Extend the [whole-arm clearance checks](../Captures/Measurements/Grips/README.md) over 76,800 additional inputs. Set `ARM_STREAM` to 8, 16 or 24 for another batch. |
| `MOTION_FRAMES=64 MOTION_HZ=120 Tools/inspect.sh /tmp/nutty-motion --motion` | Compare changes at consecutive 120 Hz ticks against a 16-sample reference. Use 60 to inspect every other tick. [Results of the earlier bark study](../Captures/Measurements/Relief/README.md). |
| `AUDIO_PROOF_PACED=0 Tools/test.sh` | Stress the [AVAudioEngine check](../Captures/Measurements/Audio/README.md) in accelerated offline time. The default suite paces the graph against the wall clock. In accelerated runs the offline renderer can outrun the asynchronous sound queue. |
| `AUDIO_PROOF_PACED=skip Tools/test.sh` | The suite without that engine check. [Pull requests](../.github/workflows/checks.yml) run it this way on a hosted Mac, build the three apps and check their bundles. |
| `Tools/inspect.sh /tmp/nutty-coverage --visibility` | Compare culled and complete draws pixel by pixel. Measure how much connected branch geometry survives depth testing and the HUD exclusion. |
| `CHECK_ROUTES=1 CHECK_PAIRS=0 Tools/inspect.sh /tmp/nutty-lines --visibility` | Replay 68 reachable entries. Compare real colour and depth-tested shape during the last 1.1 s of each threatening approach. |
| `LOOPS=5 STEP=3 Tools/inspect.sh /tmp/nutty-cost --cost` | Offscreen timing for the shadow and colour stages on GPUs with Metal timestamp counters. Stages can overlap. |
| `Tools/inspect.sh /tmp/nutty-materials --study` | Keep camera and output fixed while comparing 2K and 4K detail, then edge sampling. The reference is rendered at four times each output dimension. Requires Homebrew libpng and about 650 MB of scratch space. |
| `Tools/film.sh /tmp/nutty-run` | Successful run with stereo, via FFmpeg with libx264. Choose `REPLAY_IMPACT=1` for an impact, `REPLAY_GRAZE=1` for a scrape or `REPLAY_BREEZE=1` to start with four seconds of wind. |
| `Tools/turns.sh /tmp/nutty-turns` | Record synthetic phone tilt through a complete left turn and a complete right turn, verify the 1,500 steps of each route and export both films. |
| `Tools/panel.sh /tmp/nutty-panel` | Exercise the [Mac interface](../Captures/Measurements/Controls2/README.md), change rate, pause, hit, retry and reach the crown by drag. Inject synthetic gravity into the callback path, break the stream and change the neutral. Replay all three recordings. |
| `TREES=1 Tools/panel.sh /tmp/nutty-endless --endless` | Play the endless climb by script in the Mac interface, from the start screen over a leap and to the last heart, then retry. Fails if a frame waits for a tree. `SHOTS=1` saves a picture every 0.35 s. |
| `REPLAY_ENDLESS=7 REPLAY_TREES=3 Tools/film.sh /tmp/nutty-endless-film` | An endless run with this seed over three trees, with sound. Add `REPLAY_START=1` to begin on the start screen and `REPLAY_BOTH=1` to see every second tree from behind. |
| `LEAP_VIEWS=1 Tools/inspect.sh /tmp/nutty-leap` | Stills through one leap. `FIND_VIEWS=1` shows the finds, a breaking branch and the pieces, and `WOOD_VIEWS=1` twelve stills from four trees, from morning through a night to dawn. `MENU_VIEWS=1` shows the start screen and the way into the climb. `GAIT_VIEWS=1` shows one bound in twelve steps at 2, 3 and 5 m/s, through its eyes and from behind. Add `VIEW_BEHIND=1` to any of them for the view from behind. |
| `Tools/squirrel-bake.sh` | Sculpt the squirrel and grow its hair into `Assets/Squirrel.bin`. |
| `SQUIRREL_VIEWS=idle Tools/inspect.sh OUT` | Close-ups of the waiting squirrel. `turn` goes round it, `play` shows it from behind. |
| `Tools/icons.sh --icons` | Resize the [owner's picture](../Concepts/Squirrel.png) into the icons of all three apps. Without the option it also renders the top shelf of the Apple TV. |
| `Tools/tour.sh /tmp/nutty-tour` | Pictures of every screen from a temporary iPhone simulator, which is deleted afterwards. `DEVICE`, `TEXT` and `FRESH` choose the phone, the text size and a first day. |
| `Tools/panel.sh /tmp/nutty-keys --keys` | Tab to a button and press it with Space, then check that Space still starts and pauses a climb. Needs Keyboard navigation switched on in System Settings. The hosted checks do that on their own Mac. |
| `KEYBOARD_TEST=1 Tools/window.sh` | Exercise Space, arrows, Escape, Return and A in the test window. Input events stay in that process. |
| `FRAME_CSV=/tmp/nutty-60.csv Tools/window.sh` | A separate Metal window with scripted steering. It omits the SwiftUI overlay. `Tools/timing.py` reads the per-climb files for comparison with earlier tests. |

The Nutty scheme has an iOS simulator test for start, pause, resume, impact and retry. It attaches screenshots to the result. The NuttyTV scheme checks that Menu pauses, resumes and leaves the app at the right times. Exclude simulator timings. For a physical test follow the [development plan](../12-Development-plan.md).

The [offscreen timing study](../Captures/Measurements/Wind/README.md) includes independent route verification. For per-pass distributions run the following on a validated trace.

```sh
out=$(mktemp -d)
xcrun swiftc -O -swift-version 6 -parse-as-library -j 1 Sources/{World,Climb,SampleRun}.swift Tools/ForestPasses.swift -o "$out/passes"
gzip -cd ../Captures/Measurements/Wind/Pace60/pace.csv.gz | "$out/passes" > "$out/passes.csv"
```

## Record a steering attempt

Recording is off by default. To collect one play session locally, set `NUTTY_RECORD=1` in the launch environment. Each finished or failed run writes a separate CSV in `Nutty-Steering` under the app's Documents folder on iOS or its Caches folder on Mac and tvOS. On Mac, `NUTTY_RECORD_DIR` selects a different absolute output folder. Remove the launch setting to end collection.

Rows contain relative times, the selected input, sample and delivery times when using tilt, the demand consumed at each tick, the resulting path and contact events. Pauses separate segments. Raw sensor axes and device identifiers stay out of the file. The exporter validates every tick against the current simulation before making a film. It omits pauses. Recordings from an older layout can fail validation. A recording of the endless climb begins with its seed. The seed and the demands are enough to repeat the whole run, and the exporter checks every tick of it in the same way.

```sh
out=$(mktemp -d)
NUTTY_RECORD=1 NUTTY_RECORD_DIR="$out/inputs" KEYBOARD_TEST=1 Tools/window.sh
REPLAY_CSV="$(find "$out/inputs" -type f -name '*.csv' -print -quit)" Tools/film.sh "$out/movie"
```

## Measure the whole app

```sh
out=$(mktemp -d)
xcrun swift -swift-version 6 Tools/MeasureMac.swift /path/to/current/Nutty.app "$out/run" 1200 60
python3 -B Tools/verify-audit.py "$out"/run/Nutty-audit-* --csv "$out/passes.csv" \
  --pacing "$out/pacing.csv" --targets "$out/targets.txt"
```

Pass the path to a build made with `CODE_SIGNING_ALLOWED=NO`. A signed one runs in the App Sandbox and cannot write to your folder. `NUTTY_RECORD_DIR` has the same limit. The Mac tool opens one visible copy on the Mac's own display without taking keyboard focus, mutes the output mixer, runs scripted climbs and closes that copy. It preserves best height. Use a new folder and 120 for the second rate. Keep the window visible. If the view goes away while the process is alive, the recorder saves a partial trace and marks the result invalid. If the entire process closes abruptly, discard any incomplete run. The file records each submission, the scene being drawn, actual presentation times, GPU durations and the sampled memory footprint. The summary uses a single fixed schedule after warm-up. The Python check independently bins the frames and exports percentiles by close pass. The pacing file separates transitions, close passes and consecutive minutes. The targets file tests the rolling worst minute, total slots, adjacent misses and p95 limits including each observed pass. Only a full mixed run qualifies for comparison. The draw CPU clock excludes SwiftUI, sensor callbacks and other work outside the draw function. A complete log can still miss the performance targets.

Set `AUDIT_SCENARIO=endless` to measure the endless climb. A driver steers from the state of the run, so each seed gives the same run again. It leaves about one branch in nine to a hit, so that slips and lost hearts are measured too. The report lists when each new tree was built and ready.

Set `AUDIT_SCENARIO=mixed` for a cycle of clean climb, glancing contact and recovery, direct impact, then clean climb. The default repeats only the clean route. Both rerun on the draw after a terminal pose. Check the completion counts and each retry against the 120 Hz physics clock. Every full mixed cycle contains two 1,500-tick finishes, one 1,518-tick recovery and a 328-tick hit. The measurement includes retries, the overhead of the recording itself and all three sounds.

On Mac only, `AUDIT_PIXELS=1206x2622` fits a phone-shaped view in the window and fixes the Metal colour and depth targets at that many pixels. It exercises that rendering workload on the Mac GPU. The window server still scales it. This switch supplies no phone timing, touch or heat data.

```sh
out=$(mktemp -d)
AUDIT_SCENARIO=mixed AUDIT_PIXELS=1206x2622 xcrun swift -swift-version 6 Tools/MeasureMac.swift /path/to/current/Nutty.app "$out/run" 1200 60
python3 -B Tools/verify-audit.py "$out"/run/Nutty-audit-* --csv "$out/passes.csv" \
  --pacing "$out/pacing.csv" --targets "$out/targets.txt"
```

Use `Tools/check-mixed.sh "$out"/run/Nutty-audit-*` on the mixed run. The tool checks presentation times and the view clock. It replays all three routes, checks the height for each submitted frame and measures when a displayed pose first reaches each scripted turn, grip and impact. The clock starts at the simulated step deadline. It accepts raw CSV or compressed data in a [saved run](../Captures/Measurements/ClockBase/README.md). It compares the regenerated reports with any preserved copies. Its exit status checks whether the evidence is consistent. Read `targets.txt` or its printed first line for the timing verdict. Earlier logs with only one clock can only model what a correction would have done.

For a device audit use the equivalent Xcode launch settings `AUDIT_SECONDS=1200` and `AUDIT_HZ=60`. Results go into a dated subfolder of Documents, or Caches on tvOS. Keep unmuted physical play and external latency measurements separate from the repeatable scripted workload. A frame audit disables input recording.

## Where the picture and sound come from

The [nine 8K panel sets](../Materials/Climb-8K/README.md) supply colour, relief and growth. The game packs colour, occlusion and roughness into Bark and tangent normals with height and growth into Grain. Each whole-trunk atlas is 2,048 × 8,192. A separate 4,096-square scan supplies nearby fissures. [Only visible strips of the oak](../Captures/Measurements/Strips/README.md) need colour draws. The renderer displaces the trunk and seats the claw tips against the actual triangular surface. The 2,048-square moss atlas uses nine cutouts with fixed roots. Fronds bend at paw contact. Green Sanctuary supplies the distant canopy. Projecting it onto a 36 m sphere gives the player a changing view on the way up. Clouds drift separately. The sun keeps a fixed world direction. Twelve branch profiles support 23,907 leaves drawn from 14 scans. A travelling bend moves twigs together and each blade flutters on its own stem. Sixteen phases of shade follow the geometry across the trunk and paws. The close shadow projection follows the climb in whole pixels. [See the light and grip checks](../Captures/Measurements/Grips/README.md). Nearby wood, leaves, fur and claws are separate geometry. The concept image stays outside the game.

In the endless climb both air layers grow with the pace, the forest bed gives way a little, and in a bound the hind feet are heard softly after the hands. The mixer adds the finds, the slip, the breaking branch and the rush of the leap, all made from the same recordings. Rain is built from single drops, so that a heavier shower has more of them before it gets louder. Towards night the birds are filtered out of the forest and a quiet bed of wind, far twigs and crickets takes their place. These come from [WoodlandAudio.swift](Sources/WoodlandAudio.swift) and nobody has listened to them on a phone.

The live mixer uses four recorded wood hits, a crack, brush-on-wood friction and a stereo forest bed. It adds air rush and short claw sounds. Each side cycles through different grips, with the growth at the actual landing changing their tone. A glancing contact scrapes on the struck side. A square collision triggers a directional crack and a lower thump. Air rises on the side that passes closest to a branch. The same breeze driving the branch tips varies the forest bed and the two air layers. Each contact gets its own playback level from its first sample. [Mixer results](../Captures/Measurements/Audio/README.md). The forest and both air loops restart at sample offsets based on elapsed time. The source recordings stand in for squirrel contacts. The [asset register](../13-Asset-register.md) records original files and credits.

The [full run](../Captures/Previews/Full-climb.mp4), [graze and recovery](../Captures/Previews/Close-pass.mp4) and [impact](../Captures/Previews/First-impact.mp4) use the 3D renderer and the same contact logic. Offline export uses repeatable sound choices, leaves out the interface and holds the final pose for the sound tail. Its frame rate is set during export. The [8K approach](../Materials/Inventory/README.md) uses a smaller first turn to keep the bough above the paws.

For a Mac sampling comparison set `NUTTY_SAMPLES=2` or `NUTTY_SAMPLES=4` in the launch environment. The usual build uses a single sample. Sample count changes coverage along silhouettes. It does not change the number of simulation steps.

To rebake from the full source library use `Tools/prepare-assets.sh` with Xcode's Metal tools, Homebrew libpng, Clang, ImageMagick and FFmpeg. This replaces derived resources. The app opens without the library.
