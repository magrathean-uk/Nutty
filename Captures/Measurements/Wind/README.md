# The oak in a breeze

[Build for Mac](../../../Builds/README.md) · [Watch the start and ascent](../../Previews/Breeze-and-climb.mp4) · [Compare the four main branches](../../Four-branches.jpg) · [Inspect the first approach at 8K](../../../Materials/Inventory/README.md)

Leave the squirrel still for four seconds. Watch the high forks against the bright sky, then the broken patches of shade across the bark. Start and steer round the tree. A gap in the crown should move across the view as the squirrel turns and open or close as it climbs. The sun keeps its compass direction. Pause or enable Reduce Motion to hold the wind still.

![The four main boughs from 1.08 metres below their bases](../../Four-branches.jpg)

## What changed

The twelve solid boughs have different lengths, bends, forks and side shoots. Some sweep down before rising. Others carry broken stubs with exposed grain. The four positions above use the same distance and relative bearing so the shapes can be compared. The [original frames](Branches) also include each approach at 2.45 m. These are inspection poses. The films use the climbing simulation.

The [new leaf sheet](../../../Game/Tools/leaves.sh) combines six green and eight older leaves from the [two oak scans](../../../13-Asset-register.md). Leaves vary in size, age, colour, tilt and light transmission. The current tree has 23,907 nearby leaves. Each stem moves with its twig. The blade can move independently. The prior mesh had more leaves and obscured some of the forks.

The [breeze](../../../Game/Sources/Oak.swift) pushes the tips further than the heavier wood. It drives 16 phases of [moving shade](shade.txt) across bark and paws. The local speed of the bend changes the sound of the forest and passing air. Directional cues still come from the branch being passed. The visible breeze continues at Start, on the result screen and across retries. The [film](../../Previews/Breeze-and-climb.mp4) includes the forest bed over the four-second lead. In the app the audio starts with play.

The [sky shader](../../../Game/Sources/Forest.metal) uses the same view as the wood. The earlier panorama responded to the camera angle but had no depth. The new crown sits on a 36 m sphere with its centre five metres above the start. The cloud pattern drifts independently. This remains a distant photographic layer. The nearest branches are three-dimensional. The light is fixed at daytime. Wind bends the tree using repeating waves. It does not push the squirrel, alter traction or move the collision surfaces.

## Two ways round the oak

[Turn left](../../Previews/Turn-Left.mp4) · [Turn right](../../Previews/Turn-Right.mp4) · [Tilt inputs](../../../Game/Tests/OrbitChecks.swift) · [Test results](Turns/check.txt)

Both paths begin on the near face. The first goes around to the left by 360.54°, the second to the right by 360.41°. Each clears the four branch rows without scraping and reaches 18 m in 12.5 seconds. Follow the bright sky between the limbs as the far side comes into view.

The films use [synthetic left tilt](Turns/Left.csv) and [synthetic right tilt](Turns/Right.csv) sampled at 100 Hz. Neither path drives the camera directly. Gravity enters the normal calibration, filter, delivery queue and collision solver. All 1,500 ticks per run were checked again against the recorded contacts before export. Holding the input stream fixed gave identical results at four drawing schedules. Both routes also finished with simulated sensor rates of 30, 60 and 120 Hz. These are playback tests. A person has yet to try the turns with a phone.

The two films each decoded 792 frames at 1,080 × 1,920, 60 fps, with 48 kHz stereo. [Left media check](Media/Left-media.txt) · [Right media check](Media/Right-media.txt)

## Does the sky turn with the camera?

The [Metal check](../../../Game/Tests/ForestChecks.swift) reads the sky separately. For each point in the first view it predicts where the same part of the surrounding crown should land in the next. The smaller the error, the better the match. A layer stuck to the screen would score best at its original pixel.

| Camera change | Shared points in portrait | Mean RGB error at predicted point | Error at original pixel |
| --- | ---: | ---: | ---: |
| [Left 43°](Portrait/left.png) | 266,316 | 10.60 | 72.59 |
| [Right 43°](Portrait/right.png) | 266,349 | 10.38 | 68.17 |
| [Up 10 m](Portrait/rise.png) | 221,268 | 10.47 | 60.62 |

[Reference](Portrait/front.png) · [After 2.4 seconds with the camera still](Portrait/drift.png) · [Landscape reference](Landscape/front.png) · [Raw results in both orientations](sky.txt)

The units are brightness steps per channel on a scale of 0 to 255. A full turn at the same height and time returned within 0.004 steps on average in both views. No pixel changed by eight steps on average. Holding time still gave identical frames. Advancing only the breeze changed a channel by more than 12 steps on 27,391 of 290,612 foreground pixels in portrait. That count includes changing shade.

## Can the player still pass?

| Check | Observation |
| --- | --- |
| [Wind and contact](test.txt) | 10,140 vertices at branch bases stayed fixed. 61,512 wood vertices moved. Maximum sampled displacement was 127.1 mm on wood and 148.3 mm on leaves. The largest moving stem error was 0.0043 mm. |
| [Roots and paws](test.txt) | Worst root deviation was 0.35 mm at 138,240 samples. No folded joins. No planted tip slide or penetration of the root envelope in 103,323 sampled poses. |
| [Reading a gap](visibility.txt) | 68 entry lines included 48 direct-hit threats. All 3,216 paired frames in each orientation kept the threatening wood above the test threshold. Nine of the twelve boughs featured. [Portrait](Portrait/decisions.csv) · [Landscape](Landscape/decisions.csv) |
| [Culling](visibility.txt) | Drawing only visible geometry and drawing everything gave identical bytes for 1,113,235,560 paired pixels at three sizes, including a four-sample run. |
| [Controls](test.txt) | 972 synthetic phone streams matched across four draw schedules. Keys, drag, remote and controller agreed over 7,920 trials. The 1,039 course checks and 6,157 contact checks passed. |
| [Sound](test.txt) | 26,009 checks passed. All 398 expected sound windows in the paced recordings and fallback banks were present within 240 samples at 48 kHz. This measures the software graph. Physical speaker delay remains open. |

## What the Mac rendered

At 1,206 × 2,622 and one colour sample, the M3 Pro finished 70,945 of 72,000 scheduled draws on the GPU in time for a 60 Hz budget. In 20 minutes 1,046 ran late and 9 were skipped. That leaves **1,055 late or missing slots**. The busiest rolling minute had 209. The GPU took 12.86 ms at the 95th percentile against the project's proposed 11 ms. Even the last five minutes came to 11.54 ms. Keep 60 as the aim. Steady 60 fps on a phone remains unproved.

| Part of the route | Draws | GPU p95 in ms | GPU late | Skipped |
| --- | ---: | ---: | ---: | ---: |
| Whole 20 minutes | 71,991 | 12.86 | 1,046 | 9 |
| Within 60 cm of a branch row | 17,807 | 12.56 | 225 | 1 |
| Between rows | 54,184 | 12.94 | 821 | 8 |
| First fork | 4,992 | 12.98 | 81 | 0 |
| Second fork | 4,272 | 12.79 | 59 | 0 |
| Third fork | 4,272 | 12.36 | 38 | 0 |
| Fourth fork | 4,271 | 11.95 | 47 | 1 |
| Final five minutes | 18,000 | 11.54 | 178 | 0 |

A row can be part of several summaries. The four fork rows together make up the close passes. All 386 close approaches were matched to the replayed height. The cost extends across the climb. Comparing the shading cost of the trunk, canopy and shadow in the same poses would be more useful than simplifying a single branch.

[Raw compressed times](Pace60/pace.csv.gz) · [Render log](Pace60/render.txt) · [Independent check and minute totals](Pace60/verified.txt) · [Every close pass](Pace60/passes.csv)

The test draws a clean climb, a scrape with recovery, a direct hit and a clean climb in sequence. After 300 warm-up draws it uses an absolute clock, advances every simulation step at 120 Hz, commits one command buffer and waits for it to finish. If an entire slot has expired it advances play and counts that slot missing. The duration from the planned start to the end of GPU work includes wake-up, simulation, queueing and rendering. The CPU returned late 1,196 times. Those overlap the late GPU draws. Thermal samples stayed nominal.

This is a serial **offscreen** workload on a working Mac. Other light work continued on the machine. The run excludes sound, SwiftUI, drawable scheduling and display composition. The difference between GPU time and actual presentation matters. Use the [older live tests](../Live/README.md) to see that difference. The [physical iPhone test](../../../12-Development-plan.md) remains open.

### Short 120 Hz check

At the same 1,206 × 2,622 resolution, a three-minute run loaded the actual app's Metal library and textures. Of 21,600 scheduled slots, 2,136 finished late on the GPU and 24 expired before drawing. That is 10% late or skipped. GPU p95 was 8.09 ms against the 6 ms goal. The 58 close approaches had a combined GPU p95 of 7.59 ms. The worst rolling minute contained 1,126 late or skipped slots. Thermal samples stayed nominal.

The two rates have different deadlines, durations and submission patterns. GPU frequency was free to change and the tests used separately compiled libraries. The shorter per-draw times at 120 Hz do not mean that requesting twice the rate makes the game faster. This trial cannot establish sustained 120 fps.

[Compressed trace](Pace120/pace.csv.gz) · [Render log](Pace120/render.txt) · [Verified timings](Pace120/verified.txt) · [Per-pass data](Pace120/passes.csv)

### Does the package match the inspection renderer?

Xcode and the standalone Metal utility emitted [different binary files](libraries.txt). The 60 Hz test used the standalone library. Comparing it with the shaders and resources inside the delivered Mac app gave exactly the same bytes for **357,011,604 pixel pairs**. This checks visible output on this GPU. Equal pictures do not establish equal timing.

[Comparison](comparison.txt) · [97 full-size portrait pairs](Portrait/bundle.csv) · [97 landscape pairs](Landscape/bundle.csv) · [Test source](../../../Game/Tests/ForestChecks.swift)

Each orientation covers twelve sky headings, the same twelve poses with the tree visible, and 73 samples of climbing, scraping, stopping and reaching the crown.

### Clearance throughout the breeze

The [continuous check](clearance.txt) bounds every moving triangle up to 40 cm above the finish. It allows all waves to peak together. The nearest possible radius from the trunk axis was at least 0.6679 m for moving wood and 0.5175 m for leaves. At 103,323 [camera poses](full-suite.txt), the largest radius of the eye was 0.4861 m. That leaves more than 31 mm of radial separation for those poses. This test covers the moving canopy. Fixed branch bases have their own collision and paw checks.

## What shipped locally

[Build record](builds.txt) for `3b992c7` · [Asset hashes](resources.sha256) · [Mac archive](../../../Builds/README.md) · [Controls](../../../Game/Gameplay.md) · [Earlier interface checks](../Glide/README.md)

All 17 source assets matched in Release builds for Mac, iPhone, iOS Simulator and Apple TV. [Reading all twelve leaf levels](leaf.txt) on Mac found no differing pixels in any of the four packaged textures. A [deliberately repacked control](leaf-control.txt) failed both file and pixel comparisons. The Mac app is signed locally. A [hidden launch](launch.txt) completed without taking focus and the test process exited normally. The initial mobile comparison builds were unsigned. At 06:59 GMT a separately signed Release build was installed and verified on an iPhone 17 Pro Max. It matched all 17 resources. Physical play and timing remain untested.

The [initial films](movies.txt) decoded with 1,032 frames for the breeze study, 792 for the clean climb, 801 for the graze and 206 for the collision. The [six stills](stills.txt) use actual 4,608 × 8,192 Metal renders. All films are exported offline at 60 fps with 48 kHz stereo. [Media details](Media) · [Checksums](../../checksums.sha256)

The [final verification tools](verification-revision.txt) cover both full turns, the sound experiment, the command-buffer timings and the [complete suite](full-suite.txt). The [test revision](test-revision.txt) adds a sky-only draw behind a compile-time switch. The packaged app excludes it. The [earlier window data](../Live/README.md) belongs to revision `8624c0e`.
