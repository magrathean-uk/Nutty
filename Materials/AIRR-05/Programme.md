# Nutty research programme

**24 December 2026 · On the shelf.** Each study below is worth doing only when a step in the [development plan](../../12-Development-plan.md) gets stuck without it. The first day it builds on [has been answered on a CPU](CPU-2026-12-24/README.md), except for GPU speed, a fitted wrist and texture loading.

**First prove one fork at running speed.** Use AIRR to answer expensive questions about the moving scene. Bring back small things the game can use, such as a fitted bend response, a better material, a known failure or a cheaper lighting table. Decide which ones deserve a frame on the phone.

[Master prompt](../../MASTER-PROMPT.md) · [Readiness](Readiness.md) · [First allocation](Day-plan.md) · [Playable milestones](../../12-Development-plan.md) · [Source rights](../../CREDITS.md)

## The first comparison

At the first 3.6 m collar, play a clean turn, a shoulder brush and a direct hit. Hold the approach, camera and exposure constant when comparing effects. Leave the opening visible in every treatment. Revisit the 16 m fork to check that a solution survives a different angle. At each comparison ask someone to point to the open side before showing the result.

| Moment | Work to compare | What would change the game |
| --- | --- | --- |
| A second before the decision | Plain grey geometry, current Metal, then light and foliage. Compare normal and mirrored starts. | If the exit reads in grey alone, change the light or foliage. If it fails in grey, change the approach, camera or junction first. |
| A paw takes weight | Check the same loaded claw, ridge and shadow in a side view and from the eyes. | Fix support geometry before adding finer fibres. Reject visible sliding or a loaded claw drifting 2 mm or more. |
| The shoulder passes | Compare air alone, a light brush and a full collision, once muted and once without the picture. | A brush bends hairs and sounds local. A harmless pass never breaks wood. The losing run must show and sound different. |
| The line reverses | Keep the original impulse and remove one effect at a time. Inspect the newly uncovered bark, hairs, thin twigs and leaf gaps. | Fix ghost images and unstable detail before increasing resolution. Retain the same hit and score. |
| The player retries | Inspect the first frame, tilt state, sound, lighting history and pending asset reads. | The next run starts cleanly. The previous run cannot contribute a sound, pickup, texture completion or motion vector. |

## Work that belongs on the first day

The letters identify dependencies. The [allocation table](Day-plan.md#what-should-be-waiting-when-we-return) owns timing and cutoffs. A row below is an experiment inside the one allocation. It does not authorise a separate submission.

| Study | Required input | Deliverable and decision |
| --- | --- | --- |
| A · Simulation agreement | Seven recorded Swift paths, original controls, 120 Hz clock, event stream and twelve collision shapes. | Keep tick, phase, steering, passage, brush, impact, score and event order. Return the first divergence with its preceding state. Block derived route claims on any event mismatch. |
| B · Camera and contacts | A, meshes, recorded frames, per-paw probes and independent native Metal samples. | Compare 52 probes at each pose. Check both sides of the angular wrap, depth range, pixel centres, near plane, signed clearance and material masks. Report edge exclusions and worst error by class. Stop pose-dependent fitting on disagreement. |
| C · Light and bark | The matched nine sections, neighbours and the previous [first-fork field](../AIRR-03/Results-9892536/README.md). | Start with the 36 mm span. Compare against 27 and 45 mm. Separate horizontal reach, direction count, angular precision and spatial footprint. Check low sun, seams and shadow crawl against new double-precision rays. Save a full master, a compact candidate, error maps and the worst patch. |
| D · Moving surfaces | B, dense guide roots, calibrated scale, the [woodland library](../Woodland-04/README.md) and shared wind histories. | Compare still, left, right, shelter, press, slide and release. Separate contact failures from grouping errors. Save proposed group weights only after convergence. Rank branch and leaf silhouettes from six views and return exclusion lists. Resolve collisions separately. |
| E · Reference images | B, actual posed meshes, materials, location of the sun and a fixed world sky. | Produce a raw linear reference, depth, normal, ID, motion, noise statistics and matched display preview. Add short moving comparisons before spending time on large stills. Keep the camera path identical when extra geometric hair is enabled. |
| F · Weather and sound | A, shelter rays, local wind, radii, blade properties, a shared surface clock and cleared sound sources. | Check drainage and energy decay, one onset per real event and silence elsewhere. Save matched dry, rain, snow and thaw examples. Label unmeasured material and animal rules as hypotheses. |
| G · Route and loading stress | A for route trials, B for visibility, an actual reader before testing loading. | Search viable lines, keep first hits and paired reversals, classify by layout and minimise failures. Keep virtual page requests separate from measured device reads. Delay physical join claims until there is a real crossing. |
| H · Recovery and return | Every stage, beginning with the smallest offline test. | Seal inputs, checkpoint work and verify the small return independently. Keep machine completion and scientific rejection separate. Preserve negative results. |

The first native frame set uses record numbers **244, 297, 318, 330, 1844, 1872, 3408, 3443, 4744, 6119, 7689 and 9251** in the [frozen packet](Format.md). Record numbers cross multiple paths. Use the path and local simulation tick for audio. Never interpolate into the next run.

## What extra compute would buy

These follow-on studies have no scheduled allocation. Run a small comparison first. Scale only if it changes a design choice, with a new cap and authorisation for the actual work. Start with the earliest row whose inputs and acceptance test exist. Useful CPU work can stay off the GPU queue.

### 1 · A true three-dimensional oak

| Work | Inputs and search | What to keep |
| --- | --- | --- |
| Reconstruct the collar | Capture an original fork with a scale bar, overlapping views and an underside pass. Recover the surface and test unseen angles. Compare a sculpted junction where data is missing. | A cleaned high-detail mesh, bounded collision proxy, contact distances and silhouette errors for each level of detail. Reject holes, implausible grain or disagreement where claws land. |
| Recover material response | Use aligned dry and damp samples under known light. Estimate colour, relief, roughness, fibre direction and moss coverage. Hold out a light angle and a different piece of wood. | Full-resolution neutral maps, material scale, provenance and wet response curves. Keep 8K where source detail warrants it. Reject painted light and invented geometry. |
| Build variety from structure | Start with a narrow V, open Y, elbow, hanging limb, healed stub and torn stub. Try four growth patterns where plausible. Vary bark age and break history on each. | Keep credible joins after a grey comparison. Review the next six encounters on 50 fixed routes, including reversed turns. Suppress repeated scars and similar silhouettes. Preserve all nine matched panel boundaries. |
| Relight the wood | Bake visibility over solar angle, soft sky, canopy state and local shelter. Compare bent normals and compact diffuse transfer against a multi-bounce reference. | A compact static response with a measured error bound. Keep moving sun, wet highlights, paw shadows and leaf shadows responsive. Reject double-darkened cavities. |

### 2 · A squirrel carrying its own weight

Fit a real wrist surface before fitting a dense groom. Collect original or cleared close views of loaded claws, coat, slips and recoveries. Include a side view, a rear view and recorded scale. Preserve the recorded hold and body motion across comparisons. Check joint limits and a two-second stationary hold. Remove purchase and expect a slip or a new support.

- **Fur.** Test stiff guard hairs over soft undercoat. Track root, bend, tip, contact and self-shadow. Use air velocity relative to the moving arm. Compare 4 and 8 steps per physics tick at 6 points, then 12 and 24 points with the same rest curve and timebase. Compare the same individual followers in two unseen winds. If refinement changes the tips more than the gain from extra groups, revise the solver. Never select the version merely because it agrees with a wetness assumption.
- **Branches.** Apply measured loads to tapered wood. Compare bend, torsion, phase and damping under a moving paw, snow, a gust and release. Fit a small set of responses for the phone. Check the [physical tolerances](../../07-Physics.md#acceptance-tests-before-adding-more-woodland). Keep the solid collar stable while outer limbs flex.
- **Fracture.** Start with a test twig. Load and unload it gently twenty times. Then exceed the measured limit once. Return the break position, split direction, energy, fragments and response layers. One event changes visible wood, collision, sound and haptic together. For a Fireball preserve the supporting wood and landing.
- **Whole animal.** After the first-person grip, check all four supports, hind-leg launch, shoulder compression, recovery and tail inertia in the optional chase camera. Use motion clips and side views to reject floating, impossible reaches and hidden cuts. Keep the camera independent of joint jitter.

### 3 · Forest, light and atmosphere

Start with an old spreading oak, a leaning edge oak and a storm-damaged oak. Only then introduce pine and birch. Build different approaches, shelter, seasonal foliage and silhouettes. Compare true geometry for close branches against depth-bearing distant crowns from many heights and headings. Keep the sun fixed in world coordinates as the player circles, and vary parallax with distance. A destination must acquire real geometry before it becomes a landing.

Precompute directional wind shelter, delays between branches, local response modes and leaf attachment. Drive each twig, leaf, plume of loose pollen, guard hair and rustle from the same passing gust. Preserve independent phases and moments of stillness. Compare the canopy full, sparse and bare. Test backlit transmission from both sides, check coverage at each mip level and inspect repeated motion at the old 5.56-second interval.

Sample sun elevation, cloud cover, haze, sky colour and exposure from day through twilight to night. Keep an ungraded linear reference. Test seeing the next collar under a bright opening and coming back into shade. Reject a static sky, a whole-scene colour wash or exposure pumping that conceals the next choice. The [film analysis](../../02-Squirrel-View.md) informs the look. [Low Sun and Vitrine](../../14-Research-notes.md#what-low-sun-and-vitrine-can-contribute) remain references for technique.

### 4 · Weather, sound and rare encounters

Keep one surface history per patch. Advance precipitation, shelter, liquid water, drainage, absorbed moisture, ice, snow load, footprints, shedding and drying in a reproducible order. Derive colour, reflection, available claw hooks, experimental slip, hair clumps, impact energy and sound from that state. A sunny frame cannot dry the wood instantly. Keep any change to steering or grip behind a separate reachability and comfort test.

Run [six weather sequences](../../09-Weather-and-seasons.md#keep-weather-fair-and-repeatable) in day and night. First use the same approach and the same wind trace. Then reverse the wind and try a different season. Preserve mass balance through the upper and lower patches. Check loaded and unloaded forms separately. Test the last safe input, the easy connection and lower catch in each condition.

| Condition | Matched action and audible consequence |
| --- | --- |
| Spring shower | Compare bare wood and a sheltered collar. Look for delayed runoff. Drips outlast the shower. |
| Summer gust | Compare leafy and bare crowns. Leaves rustle in sequence and loaded wood creaks without a snap. |
| Autumn leaf | Let a blade fall, stick, lift and expose the bark. Change crackle to wet peel and stop it once clear. |
| Powder and packed snow | Repeat a plant in the same print. Check settling, sag and the separate sound when a shed clump lands below. |
| Thaw and refreeze | Follow a groove from dripping to blocked. Let the local sound and hook change together. |
| Bare winter wind | Expose air and moving twigs. A cold dry tree should carry neither rain nor snow sound. |

Record close bark contacts, leaves, wood flex, fibre separation, splinters and decay in open air, under a fork and at a hollow. Build separate layers per material and force. Fit branch resonances and short spatial responses. Use onset, energy and position from the actual physics event. At 48 kHz one 120 Hz step spans 400 samples. Keep the faster substep timing when available. Return the stems, isolated markers, level-matched listening pairs and the loudest overlap. Check mono, speaker, headphones, Bluetooth, muting and audio interruptions. Apply [the listening tests](../../08-Woodland-sound.md#what-earns-approval), including a dusk sequence with the obvious animal calls removed.

Run at most one conspicuous wildlife response in the first minute, sometimes none. Start with a robin stopping its call and unloading a twig. Compare a screened approach, a fast visible pass and a camera-only turn. Add a bee near flowers, a second squirrel on adjacent wood and a rare pine marten in cover. Use light, rain, wind, season, perch vibration and approach speed. A generic activity curve cannot validate a species. Compare real gait and audio, silence departing sources and keep the path clear. [Wildlife tests](../../10-Wildlife.md) must leave playable outcomes unchanged.

### 5 · Endless play and the virtual forest

Build a real set of two connected oaks before generating thousands of logical layouts. Keep the broad connection, a short automatic leap and a reachable lower catch. Never let a new tree force a camera cut or a restart. Show the destination at least 1.5 seconds before the last choice and give at least a second of clear climbing after landing. Keep tilt sign through seams, camera changes and loading. Queue a chase-view switch until the tree is clear and allow cancellation.

| Scale | Trial | Reject or retain |
| --- | --- | --- |
| One minute | Cross twice with no pickups, then follow acorns. Try full and low hearts, graze, direct hit, recovery, last heart, Speed refresh and a charged Fireball. | Reject double damage, free metres, lost charge on a graze, a second snap, a remaining solid obstruction or a mandatory pickup. Pause and retry on the event tick. |
| 10,000 linked pairs | Sweep headings, arrival speeds, mirrored starts, poor grip, a boost ending in flight, a late load and both camera views. | Check the branch after the landing as well as the jump. A route must survive without rewards. Replace a failed join with a tested broad connection. |
| 1,000 continuous transfers | Keep one run alive. Vary heights, catches and detours. Compare input and score against a simple accounting record. | Count only new supported vertical gain. Detect rounding drift, repeated pickups, rising memory and stale data. Keep a previous-best marker and a short retry. |
| Thousands of trees and millions of attempts | Freeze rules and generator revision. Sample easy, standard and hard layouts. Compare constant turns, delayed human-like inputs, systematic search and a trained fault-finding policy if useful. | Keep seed-level counts and paired changes. Distinguish a proven blocked control from a path a particular search did not find. Replay minimal failures in Swift before changing the rules. |

Measure time from the first continuously readable cue to the last effective physical input. Start trials at 1.3 seconds on Easy, 1.1 on Standard and 0.9 on Hard. Count measured input delay once. Test 1.25× Speed on the same line with and without the pickup. Include stale, duplicate and delayed tilt, sensor loss, recalibration, reversal and recovery. Preserve a playable line even with sound off and Reduce Motion enabled.

### 6 · Spend the phone’s frame budget

Use a measured quality ladder. Keep the 8K or larger original, prepare 4K and 2K alternatives, then test a local high-resolution patch. Filter colour in linear light, preserve cutout coverage and transfer small-scale normal variation to roughness. Compare ASTC block sizes, texture levels and anisotropy at the passing claw. Report source, installed, resident and peak bytes separately. There is no fixed one-gigabyte limit.

Trace texture pages and visible geometry during clean, fast and reversed turns. Test cold storage, cancellation, low memory, a missing mip, wrong dimensions and two rapid retries. Predict the next visible face from legitimate past inputs. Compare with a perfect-future upper bound that is confined to the lab. Keep coarse bark, collision and a safe landing available. Never use a desktop trace as a phone bandwidth measurement.

For each promising visual change, record the following on the actual device.

1. Compare native original Metal and native Metal 4 on the same release build and scene. Reverse the order and repeat. The [M3 Pro test](../../Captures/Measurements/Metal4/README.md#sustained-offscreen-rendering) lost 90 of 72,000 scheduled slots on the Metal 4 run and two on the original queue. Investigate the cluster of 74 in minute 12 with timestamps for CPU scheduling, GPU completion, feedback and presentation. The lost window invalidated the longer full-app attempt.
2. Hold art constant. Compare native 1× against MetalFX Temporal with real motion for paws, branches, leaves, weather and camera. Check fresh surfaces, reversals, a camera change, breaking wood and immediate retry for history errors. Test spatial scaling and 2× MSAA separately if useful. MetalFX Spatial cost 41% more median GPU time on the recorded Mac scene. It needs its own phone evidence.
3. Prove 60 genuine presentations per second with live sound and tilt before raising the target. Use 20 minutes after warm-up, repeat twice and extend to 30 minutes if the device has not settled. Under the [proposed 60 fps criteria](../../12-Development-plan.md#checks-behind-each-step), CPU and GPU p95 must stay within 5 and 11 ms separately. Allow at most 72 missed slots overall and three in the worst full minute. Reject consecutive misses and repeatable stalls. Log tilt-to-display p95, thermal state, memory and actual presented frames.
4. Compare 80 on ProMotion, 90 where available and optionally 120. Test adaptive transitions separately. Protect the nearby grip and steering cue before distant detail. Repeat on Mac and Apple TV with landscape framing, keyboard, controller, remote and the actual display and sound route. Leave unsupported results blank.
5. Review clean, shaded, backlit and scrape clips at phone size. Use the [picture and steering checks](../../12-Development-plan.md#checks-behind-each-step). Keep directional errors, discomfort and voluntary retries. Stop on a hidden gap even if the averages look good.

## What comes back

**Small first download.** Return the run identity, scheduler record, time and cost, a file manifest, an outcome table, one matched image pair, a short clip or frame sequence if rendered, a dry and wet listening pair, a minimal replay for each new failure and a recommendation. List absent outputs explicitly. Keep source and licence records beside any material accepted for further testing.

**Large return.** Keep the checked raw bands, high-resolution fields, full motion and guide samples, detailed traces and uncompressed audio in the working archive. Preserve the uncropped linear result and label every filtered preview. A raw 4,020 × 8,740 frame with 16 bytes of linear colour and variance, 16 of normal and depth, eight of motion and one of material per pixel occupies 1,440,526,800 bytes before its display preview. Reserve temporary assembly and verification space as well.

| Record | Minimum information |
| --- | --- |
| Run | Record the source revision, game tree, input and toolchain digests, command, hardware, allocation start, deadline, exit and actual charge. Keep project identifiers private. |
| Chunk | Record the experiment, mode, seed, path, frame range or band, dependencies, dimensions, units, elapsed time, counts and hashes. |
| Outcome | Mark execution complete, incomplete, failed or skipped, with a reason. Separately mark the candidate accepted for device comparison, rejected or unresolved. A completed experiment can reject every candidate. |
| Failure | Preserve the smallest repeatable input, expected and observed event, first differing tick or pixel and a view of the failure. Pair rescues with new failures. |
| Handover | Identify what is available locally, what remains remote, what was verified after transfer, which changes are proposed for the phone and the next unanswered question. |

Before any real submission, interrupt a dry run mid-write, change a payload byte, swap the mode, alter the toolchain identity and simulate a lost submission response. A valid previous result must survive. Incomplete chunks must stay incomplete. Duplicate submissions and incompatible checkpoint reuse must be prevented. Verify the archive from a second clean directory against a separately recorded digest. Restore a small example before deleting scratch.

## What waits

Higher-budget reconstruction, synthetic training pairs, optional offline denoiser fitting, more species, wildlife motion and learned route search deserve time only after they beat simpler controls on unseen cases. Keep material licences, model licences and allocation terms distinct. Production work stays on resources cleared for it. A paid product, store, narrative and online progression are outside this research programme.
