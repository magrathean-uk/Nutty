# 05 · Native iPhone and Metal plan

**Can the player see the gap and tilt through it at speed?** Prioritise a steady response and detailed bark at native resolution. Try MetalFX Temporal only if the phone cannot hold that. Aim near 90 fps where the screen allows it. Compare 60 and 80 fps on the same dry oak on iPhone ProMotion. Keep 120 optional. The [development plan](12-Development-plan.md) sets the exact route and pass criteria. Camera changes, landings and the full forest below describe later work.

Budgets and trial sizes below are proposals. The [prototype log](Game/CHECKPOINT.md) records measured Mac results separately. Physical iPhone timing remains open. An earlier Opus 5.6 review of the initial plan identified visibility, taper, hand position, landing and frame pacing as risks. The source study adds two more. The [film](02-Squirrel-View.md) hides much of the animal and has access to future frames. Neither assumption works during play.

The [wind build](Captures/Measurements/Wind/README.md) uses MetalKit on mobile. Camera rays intersect the surrounding crown 36 m from its centre. The sun stays at infinity and clouds drift overhead. The shader bends the outer wood and leaves. Close shadows follow the near wood and 16 light maps supply moving leaf shade. On Mac, CAMetalDisplayLink supplies the drawable and an estimated presentation time. The view can change the interpolation time by at most 1.875 ms while keeping both endpoints fixed. The input queue uses 120 Hz deadlines independently. [Compare presentation methods](Captures/Measurements/ViewPulse/README.md) and [trace how a turn reaches the screen](Captures/Measurements/ClockBase/README.md).

The [wind build](Captures/Measurements/Wind/README.md) took 12.86 ms of GPU work at p95 over 20 minutes at a 60 Hz request and 8.09 ms in a shorter three-minute 120 Hz check. Both exceed the proposed GPU budgets. The tests were offscreen on an M3 Pro. The [installed build](Game/Sources/Session.swift) starts at 60 Hz with a manual 120 Hz choice on fast displays. These offscreen timings cannot establish a sustainable rate on the phone.

## Choose a narrow target

- **[Native Swift and Metal](11-Engine-and-tools.md).** The [current source](Captures/Measurements/Metal4/README.md) uses Metal 4 on supported devices and retains the original queue for comparison. Test the two paths on the same phone with MetalFX off first. Portrait iPhone, [MetalKit’s MTKView](https://developer.apple.com/documentation/metalkit/mtkview/) for the drawing surface, native settings and accessibility. Give input, simulation, sound and presentation a shared clock.
- **Adaptive by default during play.** Prefer a rate near 90 fps if it holds at the chosen visual quality. Test 80 first on ProMotion iPhones. Keep 60 as the baseline on ordinary screens and the fallback under pressure. Only test 120 with spare capacity. Use one rendering clock. Keep Apple TV at its supported output. Slow the idle menu.
- **First physical test.** Start with the [iPhone 17 Pro Max](https://support.apple.com/en-gb/125091) used for installation. The [16 Pro](https://support.apple.com/en-gb/121031) remains a size comparison. Try a standard [iPhone 13](https://support.apple.com/en-gb/111872) as a lower-end comparison if available. The build targets iOS 17 or later. The oldest supported phone remains open.
- **One reproducible course.** Freeze the 18 m oak, initial pose, lighting, surface and inputs. Add a full turn for the seam test. Keep transfers, weather and the separate hollow study out of the initial run.
- **Offline first.** Store the best result, preferences and versioned replay locally. A fresh install should reach the first climb in aeroplane mode.

## Adaptive play on the phone

1. The game reads the rate of the active screen at start, on resume and when the window or the open side of the phone changes. The [iPhone Info.plist](Game/Nutty-Info.plist) opts in with `CADisableMinimumFrameDurationOnPhone`. The [bundle check](Game/Tools/check-bundle.sh) reads the key back from the built app. Keep [MetalKit’s existing preference](https://developer.apple.com/documentation/metalkit/mtkview/preferredframespersecond) for the 60 control. MetalKit can round to a divisor of the maximum rate. For 80, pause automatic view drawing and test one [display link with a preferred range](https://developer.apple.com/documentation/quartzcore/cadisplaylink/preferredframeraterange) of 60–80, preferring 80. Never run both drawing clocks. [Apple’s ProMotion guidance](https://developer.apple.com/documentation/quartzcore/optimizing-iphone-and-ipad-apps-to-support-promotion-displays) explains why iOS may lower the rate for power, heat or other system demands.
2. Apple lists 60, 80 and 120 Hz for iPhone ProMotion. A request for 90 cannot guarantee that cadence. Use 90 only on a display that actually presents it. Avoid simulating 90 by skipping every fourth refresh at 120. The unequal gaps would make a fast turn uneven. Track actual distinct presentations, drawable wait, GPU and CPU time, consecutive misses and thermal state. If the rate cannot hold, first reduce distant transparent overlap and distant shadow cost. Keep the close bark, leaves near the face, paws, gap and sound. Fall back to a stable 60 if needed. Respect tighter system limits.
3. Avoid rapid switching. As a trial, step down after two poor one-second windows, immediately for serious heat or a power restriction. Wait for at least ten seconds of comfortable headroom and an open stretch before a single upward probe. Back off after a failed probe. Never defer a protective reduction for a jump. Tune from physical traces. Do not tie image quality directly to each callback.
4. Keep fixed 120 Hz simulation, recorded tilt deadlines and elapsed-time wind. Compare identical inputs at 60, 80, 90, 120 and changing schedules through a pickup, branch break and landing. Require matching events, score and health at the same ticks. Check visible tilt delay at each switch.
5. Run [fixed-rate controls](12-Development-plan.md) and adaptive mode separately. For adaptive play report time per requested rate, distribution of actual presentation intervals, missed slots against each declared target, transition gaps and why each change occurred. Keep the switch frames. Label a mixed run adaptive. A sustained claim needs a full run at that rate. Keep 120 outside the release criteria.

## Make the game independent of the picture

| System | Responsibility | Failure to prevent |
| --- | --- | --- |
| Input | Timestamp processed [Core Motion](https://developer.apple.com/documentation/coremotion/getting-processed-device-motion-data) samples and arrivals. Turn from calibrated [gravity](https://developer.apple.com/documentation/coremotion/cmdevicemotion/gravity) in portrait. Later map drag to that same signed demand. | Tilt noise, excess smoothing, a stale sample or an input sign reversal. |
| Simulation | Start with fixed 1/120 s steps. Two per normal 60 Hz frame. Resolve steering, branch strikes, grip, transfers and supported height in simulation time. Record input by step. | Different outcomes when rendering slows. If too far behind, pause and resynchronise without skipping hazards or charging lost time. |
| World | Keep solid paths, boughs, knots, take-off windows and landing surfaces in a small authored route graph. Decorative leaves and grit never decide a hit. | A graphics setting changing difficulty or a particle cloud deciding the jump. |
| Animation | Use the [physical contact solution](07-Physics.md) to pose all four feet, shoulders, spine, hips and tail. Interpolate local anchors on the same moving surface as the body. | Skating paws, a paw planted in empty air and the squirrel sliding through its own tail. |
| Camera | Default to first person. Switch to chase in clear space. Both sample the same interpolated pose, route and steering frame. | Blind turns, roll, a mirrored input or a camera crossing the head or wood. |
| Weather | Own the [local surface state](09-Weather-and-seasons.md), wind, deposition, damage and consequential leaves in the fixed simulation. Preserve their history across camera turns. A fresh retry restores the recorded starting state. | A lower particle count improving traction or changing which twig breaks. |
| Wildlife | Use one nearby [animal](10-Wildlife.md) at most. Let physical stimuli drive it. Keep its random choices separate from the course and weather. | A bird affecting a landing, reacting to a camera change or stealing the player’s warning. |
| Sound and haptics | Send contact, strain and fracture events to the [audio engine](08-Woodland-sound.md) with their exact simulation times. Share the lighting clock with wildlife. Use one optional pulse on landing. | Footsteps in the air, duplicated impacts after a stall, or cues available only through audio. |
| App lifecycle | Pause movement, weather, wildlife, sound and sensors on interruption. Rebase the clock and neutral input on return. Resume on deliberate input. | A lost run after a call, backgrounding, audio route change or phone lock. |

## Two cameras on one steering frame

1. Carry a local frame along the tree. Use the climb direction and outward bark normal to define screen right, including where the camera looks almost vertically up. Avoid reconstructing the frame from world up alone. Test the angular seam and a leaning trunk at a constant phone angle.
2. Place the eye near the head. Let the paws, shoulders and their shadows use the real contact poses. Limit head travel while keeping the eye outside the wood. Use a separate visibility mask for the inside of the head. Keep the animal’s full shadow. In chase view test the path of the camera against the trunk and approaching boughs.
3. Switch only when the path between views is clear and the next warning remains intact. Pull back around the shoulder, restore the head as the camera clears it and keep the same opening in view. Use a short cut in clear space for Reduce Motion. Start with a 0.25 s blend elsewhere. If blocked, hold the request for the next clear stretch. Reset incompatible temporal history and preserve exposure, listener and held input.
4. At a tree change, load the receiving tree and contact surfaces ahead of time. Use the outgoing limb, line of travel and destination tangent to carry the frame across the gap. Rebase onto the receiving trunk without changing the world pose or flipping the steering sign. Apply any pending view change after the landing settles. Start the next full warning only after the view is stable.

## Keep a long run bounded

The [current renderer](Game/Sources/Renderer.swift) uses the length of a single course to bound the camera and visible wood. The [sky projection](Game/Sources/Forest.metal) assumes a camera inside a sphere of radius 36 m. Extending the current height counter indefinitely would move the eye outside that sphere.

Keep a local frame for each tree, a separate running total for metres and a small set of visible neighbours. Prepare a low-detail receiving tree, its safe crossing and contact data before promising the route. Add detail asynchronously. Keep the departing tree until the last possible catch and until its shadow, audio and visible branches have cleared. Rebase all current and previous transforms together. Preserve sun direction, wind time and texture coordinates. Test a forced rebase mid-turn for a sky jump, paw slip, score change or duplicate sound.

## The hidden side of the tree

A straight trunk is a useful first approximation. With trunk radius *r* and camera distance *D* from its axis, the visible half-angle in a cross-section is arccos(*r* / *D*). At four radii that is about 75.5°. The usable region is smaller because the bark compresses towards the edge and the screen can crop it further.

At a proposed 6 cm eye clearance on a 30 cm radius trunk the ideal half-angle falls to **33.6°**. The game now uses 11.6 cm, which gives 43.9°. The conclusion is the same. At 90° per second the player covers that angle in just **0.37 s**. Even a chase view with 55° of useful visibility gives only 0.61 s. Place the branch collar well ahead along the climb. A reaction that depends on seeing round the side at the last instant will be unfair.

**Test the last safe input.** For each approach, find the final simulation step on which steering can still achieve the intended outcome. Count backwards to the first continuously readable cue. The cue must be inside the usable screen, clear of the animal and thumb, unoccluded and large enough to recognise. Start with 24 pt for the cue’s telling feature. Before the last avoidance input require **1.3 s on Easy, 1.1 s on Standard and 0.9 s on Hard**. Require at least **1.5 s before the last choice of route** on all three. Check with people as well as projection tests.

Remedies in order are an earlier visible sign on the near face, earlier camera lead, a wider gap or slower travel. If either choice remains hidden, change the fork. Keep a safe line visible for someone who declines the leap.

## Movement and contact

1. Store distance along the trunk’s centreline and a continuous angle around it. Use arc length along the curve. Transport a stable local frame through bends so an inflection cannot flip the controls.
2. Convert sideways speed into angular motion using the local radius. Limit maximum angular rate on thin sections. Taper changes the surface normal and bends change the distance along the inner and outer sides. Measure the actual surface path for foot placement and warning time.
3. Sweep the animal’s contact area across each step. Compare angles across the 0°/360° join. An obstacle straddling that join must hit once. A near miss on either side should look like one.
4. At an optional leap, let the approach gust join the recorded weather once. Forecast launch range from grip, reach, branch velocity, leg effort and wind. On a broad connector keep feet in contact as the support changes. Test the limits of both paths.
5. Carry the solved world position and velocity into flight. Sweep the feet against the receiving limb. Contact transfers momentum to the wood. Re-enter surface coordinates only through real support. If a gap needs a hidden correction, reshape the route.
6. Join only compatible sections with matching height, speed, facing and visibility. Keep the broad connection attainable. Sample the supported height from the same reference on the animal in the resting tree frame, so swapping feet or switching views cannot earn extra metres. Test that both approaches leave enough room for the next turn and have a known clear continuation when a candidate fails.

## How to get close to the film in 16.67 ms

The [production scripts](02-Squirrel-View.md) run a path tracer on Metal. Switching APIs alone buys us very little. The main gain comes from knowing the route, baking the stable light and surface detail, then solving the part that changes under the player. Keep **one dominant light, one nearby moving shadow region, one forward scene pass and a short finish** as the first comparison. Test the same budget under the daytime sun and on a moonlit return. Reserve the most expensive materials for the player and nearby surfaces.

### What crosses from authoring to the phone

| Asset | Prepare ahead of play | Retain in the moving scene |
| --- | --- | --- |
| Wood and moss | One height field feeds close geometry, the contact surface and residual normal detail. Bake colour, roughness, cavity and growth masks. | A ridge the claw can catch, a compressible patch under each loaded foot, tufts along the edge. The rest becomes stable filtered texture detail. |
| Full animal | Joint limits, skin weights, solid undercoat, direction field, root and tip colours, shaped clumps, claw and pad shapes. | Actual shoulders, hips and hind feet. A lit, opaque core, sparse guard hairs, moving tail guides, different responses on eye, fur, claw, shell and cup. |
| Forest | Separate near silhouettes, clusters and far crowns. Prepare leaf thickness and veins, probe lighting, a distant canopy transmission map and a light volume inside the hollow. | Move the important leaves and shadows with the same wind. Preserve parallax between trunks and open sky where the player needs it. |
| Set dressing | Settle bedding and the back of the acorn pile offline. Keep contact shapes for the visible layer. | In the separate hollow test, simulate the acorn, nearby bedding and air moving in the shaft of light. |

Create original material and mesh sources. Verify scale, pivots, joint orientation, export bounds and texture bindings on a single oak and squirrel. The [visual study](06-Photorealism.md) sets the cut-offs in projected pixels and defines six comparisons. Build the high-resolution reference and the mobile version from the same source.

### Keep the 8K master and budget the visible surface

For an important still, aim for roughly 8,192 pixels on the long edge. For a square material, aim for 8,192 × 8,192 per channel at a recorded physical scale. Preserve larger originals. Record the true native dimensions if a generator or camera supplies less. Use another overlapping capture or a consistent tiled synthesis for more coverage. Enlarging a small picture adds pixels without measuring new surface detail.

Use the [oak masters](Materials/Oak-8K/README.md) to prepare smaller versions offline. Derive each directly from the master. Average colour in linear light, restore unit normals and keep the scalar fields linear. Preserve alpha coverage on foliage. Compare the effects of lost normal variance on roughness. Check the borders again at each size.

Start with the 2K and 4K sets in the same turn. For one square material, an ASTC 4 × 4 normal and two ASTC 6 × 6 textures for colour and packed properties, with [mipmaps](https://developer.apple.com/documentation/metal/improving-texture-sampling-quality-and-performance-with-mipmaps), cost about **10.10 MiB at 2K, 40.33 MiB at 4K and 161.28 MiB at 8K**. Double those figures if A and B are both fully resident. These figures count 16 bytes per rounded-up block at every level, before allocation padding and temporary resources. Spend additional detail first on a small patch beside the paw.

Keep the texture test separate from frame reconstruction. [MetalFX](https://developer.apple.com/documentation/metalfx) can upscale a lower-resolution rendered frame on Apple hardware. [DLSS Super Resolution](https://www.nvidia.com/en-gb/geforce/technologies/dlss/) serves a similar purpose on supported NVIDIA devices. Generate the smaller texture levels offline and use the same levels for every scaler comparison. The 8K art target sets no requirement to draw 8K frames.

### A frame in Metal

1. **Gather the pose.** Advance the fixed simulation. Publish the current and last displayed pose, branch modes, wind phase and loaded patches. Use one interpolated pose for colour, shadow and contact. Group draws by material, cull whole crowns, then visible clusters. Include off-camera objects that cast shadows into view. Compare vertex skinning with one shared deformed buffer reused for shadow and colour.
2. **Draw the local sun shadow.** Start with 1,536 × 1,536 32-bit depth, about 9 MiB. Fit 3 m around the animal and contact, stabilise it in light space and filter the comparison. Cover the receiving branch before take-off. Blend to the prepared canopy shadow outside the region. Prevent a leaf from darkening the same point twice. Attach fine contact shadows to local bark coordinates.
3. **Draw opaque surfaces together.** Use the same depth attachment for trunks, solid coat, close moss mounds and other opaque geometry. Evaluate the sun, local shadow, indirect probes, a filtered environment reflection and distance haze in the forward material. Keep world transforms, depth and contact calculations precise. Test half precision on colour, masks and bounded lighting terms against the reference.
4. **Fill silhouettes and air.** Keep shaped leaves opaque where possible. Limit expensive [alpha-tested foliage](https://developer.apple.com/videos/play/wwdc2020/10632/?time=676) and fine fur to tight outlines. Test alpha-to-coverage where multisampling is active. Add leaf transmission, a few specks and restrained weather haze. At the hollow, spend the far-forest allowance on the opening, moving paws and bedding.
5. **Resolve, reconstruct and present.** Follow one path below. Keep live text and controls at output resolution and outside scene exposure or temporal feedback. Record both submission and actual display times.

Use mipmaps with coverage checks for leaves and filtered normal variance for highlights. Trial [ASTC compression](https://developer.apple.com/documentation/metal/optimizing-texture-data) at 4 × 4 on the closest normals and 6 × 6 for broader colour, then inspect the actual result. Decode base colour from sRGB. Read masks, normals and roughness as linear data. Precompile required pipeline variants, reuse buffers in flight and prefetch the next section before it comes into view. Avoid allocations, file reads or waiting for a GPU result in the input loop.

### Keep precipitation inside the frame budget

- **On the CPU.** Advance support, wind forces and significant contacts with the 120 Hz solver. Start with slower accumulation and drying updates every twelve ticks, a 10 Hz trial. Integrate elapsed input once. Apply a plant, displaced leaf, fracture or clump release on its actual contact tick. Store patch changes by branch identity even when the camera looks away.
- **On the GPU.** Pass the previous and current branch poses, patch changes and wind to Metal. Shade dampness on the existing materials. Use bounded geometry for the snow edge, prints and large moving clumps. Render a limited field of rain and flakes around the camera. Cull sheltered volumes and clip streaks against solid geometry. Avoid a full-screen transparent sheet.
- **On a slower phone.** Reduce distant particles, stacked transparent layers and tiny splash effects first. Keep the wet edge, readable landing, contact-height snow, moving leaves that change grip and visible gust cue. Check streaks and bright flakes for temporal trails. Charge any extra readable depth, velocity or history textures to the measured path.

Use independent random sequences for simulation, decorative effects and sound variation. Save the version, weather seed and timeline, initial surface state, approach trigger tick and input. Replay with visual particles disabled, full and reduced, at 30, 60, 80, 90 and 120 Hz display rates. Compare the simulation tick by tick on the same device and build, including patch water and snow, contact identities, branch load, slip, launch, landing and physical sound events. A mismatch fails even if the end score agrees.

### Which anti-aliasing method earns its cost?

Use [the phone comparison](15-Effects-and-immersion.md). Measure native 1× first and keep it if it holds the target rate. If it does not, try MetalFX Temporal with a single-sample scene. Avoid additional temporal AA and MSAA on that path. Reserve up to 2× MSAA for the native or spatial fallback if it improves leaf edges. Retain the earlier 4× Mac measurements as history.

Compare the following at matched total GPU time on the same turn. Check scaler availability, supported formats, content dimensions and ratios on each OS and GPU before selecting a path. Keep an ordinary resolved Metal output available if a scaler is unsupported.

| Path | Inputs and order | Deciding test |
| --- | --- | --- |
| MetalFX Temporal, if native is too slow | Start at one sample per pixel. Jitter the projection. Provide linear HDR colour, depth, controlled exposure, jitter offsets and motion to [MetalFX temporal](https://developer.apple.com/documentation/metalfx/mtlfxtemporalscalerdescriptor). Reconstruct first, then grade and tone-map. Composite the interface last. | Reject a second tail, doubled claws, light trails on bark uncovered by a paw, or a flash after retry. Keep it only if it improves motion at the same cost. |
| Spatial fallback | Test up to 2× [MSAA](https://developer.apple.com/documentation/metal/improving-edge-rendering-quality-with-multisample-antialiasing-msaa). Resolve scene-linear RGBA16Float to a backed texture. Tone-map and grade to clean, anti-aliased sRGB for [MetalFX spatial](https://developer.apple.com/documentation/metalfx/mtlfxspatialscalerdescriptor) in perceptual mode. Composite the interface with the correct transfer function. | No trailing image on fast turns. Reject crawling highlights, jagged claws, lost leaf tips or a soft, unreadable destination. Compare against directing the same time to higher input resolution. |

Use the [MetalFX conventions](https://developer.apple.com/videos/play/wwdc2022/10103/) for the chosen API. Begin with unjittered motion from current to previous position, in input pixels, with matching scale, axis and depth convention. Supply the previous **rendered** skin, wind and branch deformation, including leaf tips. At steady 60 fps two physics steps normally separate views. At 80 fps the mean is 1½ and at 90 it is 1⅓. Interpolate poses at the presentation time using the actual elapsed interval. Reuse that pose for both current shading and the next motion calculation. Check slow turns for a repeating judder as the number of steps per frame changes. Reprojecting against the previous simulation tick would underestimate movement. Freeze the scene to check jitter, then move one leaf against a still camera to check vector sign. Reset history on restart, camera cuts, discontinuous repositioning or incompatible size changes. Apply the display transfer exactly once.

**Keep data on the tile when possible.** For the spatial path, make the multisample colour and depth memoryless where supported, resolve colour into a stored single-sample target and discard unused depth. When temporal reconstruction or a depth-dependent hollow effect reads depth later, provide a stored readable depth texture and account for any required resolve. Shadow depth must also survive the pass. Verify each attachment against Apple’s [load and store guidance](https://developer.apple.com/documentation/metal/setting-load-and-store-actions).

### Pixel and memory arithmetic

These are trial sizes. Match the actual drawable’s aspect ratio and align dimensions as required by the selected path. Test native first to see what is being lost. The phone may need more pixels to pass the visual checks.

| Proposed trial | Portrait output | Internal scene | Pixels relative to output | Spatial surfaces | Temporal surfaces |
| --- | --- | --- | --- | --- | --- |
| iPhone 17 Pro Max | 1,320 × 2,868 | 1,100 × 2,390 | 2,629,000 · 69.4% | 59.0 MiB | 83.4 MiB |
| iPhone 16 Pro | 1,206 × 2,622 | 960 × 2,088 | 2,004,480 · 63.4% | 47.1 MiB | 66.8 MiB |
| iPhone 13 | 1,170 × 2,532 | 720 × 1,558 | 1,121,760 · 37.9% | 35.4 MiB | 51.0 MiB |

For one set of surfaces, let *I* be internal pixels and *O* be output pixels. Spatial counts **12I + 8O bytes** for resolved HDR, graded input, scaled colour and drawable. Temporal counts **16I + 12O bytes** for HDR input, 32-bit depth, two 16-bit motion channels, HDR output and drawable. These examples assume 4-byte SDR and 8-byte HDR colour. Add shadow storage, alignment, any separate exposure or mask textures, scaler history, buffers in flight, meshes, textures and scratch space when measuring actual memory. Reuse and compression may change the physical cost.

The 17 Pro Max panel has about 19.7% more pixels than the 1,206 × 2,622 Mac test. Check the app’s actual drawable before comparing results. At the proposed 1,100 × 2,390 internal size, an extra HDR read and write costs about 2.52 GB/s at 60 fps, 3.37 GB/s at 80 fps or 3.79 GB/s at 90 fps in logical traffic.

On the 16 Pro trial, one extra full internal HDR write and read costs about **1.92 GB/s** in logical bytes at 60 fps. The iPhone 13 trial is about **1.08 GB/s**. Hardware bandwidth depends on tiling, cache and compression. Confirm with [Apple GPU counters](https://developer.apple.com/documentation/xcode/analyzing-apple-gpu-performance-using-counter-statistics) before adding a full-screen effect.

Keep a visible visitor within the existing frame and voice budgets. Use one modest rig at the actual viewing distance, with foot or wing contact detail where visible. Choose an empty perch before a busy section if needed. Never remove an animal mid-leap or lower the quality of the player’s feet to make room.

## Performance budget at 60 fps

Allocate **11 ms of GPU time** and **5 ms of CPU work** at the 95th percentile to leave room inside the 16.67 ms presentation interval. The CPU and GPU can overlap. Measure each complete frame and presentation separately. Adding percentiles from independent passes does not give the frame percentile.

| GPU work | Starting allocation | What to inspect first |
| --- | --- | --- |
| Visibility and shared deformation | 0.55 ms | Invisible clusters, redundant skinning and guide updates |
| Moving sun shadow | 1.10 ms | Excess casters, texel coverage and edge flicker |
| Opaque wood, ground and forest | 2.15 ms | Material samples, screen coverage, tiny distant triangles |
| Squirrel, coat, claws and nearby animal | 1.75 ms | Overlapping fur, root motion and moving highlights |
| Close foliage, moss tips and silhouette edges | 1.45 ms | Alpha coverage and repeated shading of the same pixel |
| Air, mist, precipitation and local dust | 0.60 ms | Transparent overlap, rain streaks, snow and unnecessary depth reads |
| Anti-aliasing, scaling, finish and interface | 2.10 ms | Stored attachments, motion data and extra full-screen passes |
| Unassigned margin | 1.30 ms | The launch view, opening into sky and entrance to the hollow |
| **Total** | **11.00 ms** | **Profile the complete scene. Individual rows are estimates.** |

Start the CPU allocation with 1.50 ms for both physics steps together, including weather, 0.75 ms for input, gait and camera, 1.75 ms for visibility and submission, 0.50 ms for audio events, asset hand-off and interface, and 0.50 ms spare. Record GPU waits and delayed drawable acquisition separately. If simulation is slow, inspect active contact counts, broad-phase bounds and solver convergence before changing any behaviour.

The main-thread allowance above covers queuing events. The audio engine must also deliver each buffer on time. Keep ambient decoding, file access and resource creation away from physics and real-time mixing. Compare the same run with the full mix and with the engine disabled to measure its cost. Use the full mix for acceptance.

### Full woodland regression once steps A4 to E exist

For the initial oak use only the four passes and misses in the [development plan](12-Development-plan.md). Use its frame, latency and visual requirements again when accepting each expansion. The following checks add coverage as features arrive.

1. Record build, asset revision, device, OS, refresh mode, brightness, battery level, power mode, charging state, room temperature and initial thermal state. Start runs under comparable conditions. Use the release configuration and the same step-indexed replay. Run a separate cold launch and immediate-retry test.
2. Loop close branch pairs, camera switches, a quiet wildlife pass, tree transfers, a miss, a clean landing and retry for **20 minutes** per candidate. Keep the first and last five minutes and the worst continuous minute. Record quality level, internal dimensions, memory and thermal changes alongside each interval. Include asset transitions, exposure changes and retries. Repeat in daytime and at night. Add a dusk overlap with both sets of ambient recordings, a loud gust, landing and twig snap.
3. Log frame identifiers and presentation timestamps. Count missed targets, long intervals and consecutive misses. Capture median, p95, p99 and maximum CPU and GPU times by scene. Report input-to-display lag separately. A good average can hide a hitch at every jump.
4. Run [Instruments](https://developer.apple.com/documentation/xcode/analyzing-the-performance-of-your-metal-app), the [Metal HUD](https://developer.apple.com/documentation/xcode/understanding-metal-performance-hud-metrics) and a targeted GPU capture to diagnose the slow view. Use [game memory profiling](https://developer.apple.com/videos/play/wwdc2022/10106/) to check repeated retries. Repeat the timed run without capture overhead. Follow Apple’s [sustained power and performance guidance](https://developer.apple.com/videos/play/meet-with-apple/242/).

| Proposed acceptance condition | Evidence to keep |
| --- | --- |
| Sustained 60 fps | Apply the [slot and hitch rules](12-Development-plan.md#checks-behind-each-step) throughout. Keep the worst five gaps and their causes. Qualify every faster mode independently. |
| Warm headroom | CPU p95 ≤ 5 ms and GPU p95 ≤ 11 ms over the final five minutes and separately in the dense fork. Show full-run and end-of-run results. Flag sustained thermal loss, an accumulating queue or continuing memory growth. |
| Response | Tilt to visible steering p95 ≤ 100 ms. For touch require the same bound and film the finger and display at high speed. Test fast direction changes with both hands. |
| Fidelity | Pass the [six visual comparisons](06-Photorealism.md) at the lowest resolution actually used, including backlight, contact and the nest. No shimmering coat, sliding bark or false shadow. |
| Sound | Pass the [woodland listening and timing tests](08-Woodland-sound.md). Log audio overloads, late events, output route and interruptions beside the presentation timestamps. Require clear impacts and no dropouts during the warm run. |
| Seasons | Run the [six conditions](09-Weather-and-seasons.md) by day and night. Include the busiest wet-canopy gust at dusk and a winter landing with a shedding clump in the warm run. Log worst frames, audio overruns and changes of quality for each. |
| Physical consistency | Pass the [load, grip, launch, flight and replay tests](07-Physics.md) on the same build and settings. Verify the same input produces the same strikes and releases after quality changes. |

**When a run misses.** Determine whether it is limited by CPU work, geometry, fragment shading or memory traffic. For overdraw, cut overlapping distant leaves and decorative transparency. For geometry, group distant branches. For bandwidth, remove avoidable stores and passes. For CPU stalls, inspect streaming, allocation and synchronisation. Repeat the same route with one change at a time.

Test fixed resolutions first. If resolution helps, try 5% steps in linear size with slow recovery. For example, step down only after sustained GPU pressure across 30 frames, step up after 180 comfortable frames, and log every transition. Preallocate compatible sizes and avoid a visible switch at impact. Never go below the lowest visually accepted setting. Preserve physics, contact geometry, near fur, cue contrast and steering rate. If a device cannot sustain the combination, narrow the scene or raise the proposed device floor. Record the failed configuration.

## How much time is left above 60 fps

At **80 fps** the whole frame has **12.50 ms**. Try GPU p95 ≤ 8.5 ms and CPU p95 ≤ 4 ms. At **90 fps** the interval is **11.11 ms**. Try 7.5 ms and 3.5 ms respectively where supported. Both allow more room for accurate motion, claw contact and lighting than the optional 8.33 ms test at 120. Physics stays at 120 Hz whichever rate is chosen. These are targets awaiting device measurements.

Use the [fixed and adaptive comparisons](12-Development-plan.md). Measure first at identical quality. If fill is the limit, compare distant leaf coverage, unnecessary attachment stores and the cost of reconstructing the final picture. If the CPU is late, inspect submission, allocations and waits. Protect the branch silhouette, near bark, forepaws, contact shadow, steering and sound. Use the fastest validated mode near the preferred rate that keeps the same close detail. Fall back to 60 when necessary.
