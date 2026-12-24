# 16 · Fur, wind and woodland variety

**23 December 2026 · Proposed additions.** Spend the first art pass on the backs of the paws and the wood between them. The player sees both on every stride. **No fixed size target.** Keep the fullest source data available. Let the view and the device tests decide what to ship. Keep the [18 m practice oak](12-Development-plan.md) as the repeatable test.

**The hair groups are dropped.** If a simulation ever comes back, first repeat the [moving wrist comparison](Materials/AIRR-05/Readiness.md#what-changed-the-plan) with roots fitted to the skin. In the first CPU trials, changing the solver changed the error by more than adding groups saved. Keep both counts as controls. Reject a fix that lifts hairs out of the tree by pushing them through the arm.

## The first shot to prove

At the 3.6 m fork the right paw lands beside a curl of bark. A crosswind parts the longer chestnut hairs and shows darker fur beneath. One tuft catches the sun, lies flat against the wood and springs back when the paw lifts. Tilt left around the trunk. The exposed leaves are still moving, but the wrist in the lee of the trunk settles. The branch passes close enough to brush the outer hairs. The claws stay put.

[Inspect the existing wrist](Captures/Measurements/Grips/wrist-after.png) · [Compare the four approaches](Captures/Four-branches.jpg) · [Watch the current breeze](Captures/Previews/Breeze-and-climb.mp4)

## Make fur move independently of the arm

The [paw mesh](Game/Sources/Paws.swift) already has individual guard hairs, longer strands and wrist whiskers. The [shader](Game/Sources/Forest.metal) moves the paws and compresses the wrist over a ridge. The missing cue is the coat changing shape in response to local air and contact.

| Detail | First experiment | Reject if |
| --- | --- | --- |
| Different lengths | Keep a dense, opaque undercoat. Comb short hairs around the toe joints, longer overlapping tufts up the wrist and a few loose tips across the outline. Give the two paws different partings. | Fingers look like fur tubes, roots slide or tips form a regular fringe. |
| Wind through the coat | Bend the hairs the game already draws, in the shader. The [simulation with 24 and 48 groups](Materials/AIRR-05/CPU-2026-12-24/README.md) failed its own checks and is dropped. Anchor each hair to the skin and bend its middle and tip. Let nearby hairs follow with slightly different stiffness. Use air velocity relative to that part of the arm, including the forward reach. | The whole coat rocks as one piece, the wind moves the claws or a stationary paw and a fast reach look identical. |
| Branch contact | Sweep a patch against the collar. Flatten only the touched hairs, comb them along the brush direction, then let them recover. Trigger one soft brush from contact. | Hairs poke through wood, a clean pass makes a scrape or visible fluff changes the hit box. |
| Fine light and shadow | Let a narrow highlight move along the hairs over a softer warm glow. Darken where tufts overlap. Carry the bending shape into its shadow and the previous rendered pose into MetalFX. | A permanent bright outline appears in shade, moving tips sparkle or a second paw lingers after a reversal. |
| Wet fur, later | Gather damp tips into darker irregular locks. A drop hangs from the low edge and leaves on a flick. Let dry inner fur stay fuller. Tie wetness to the [surface and sound model](09-Weather-and-seasons.md). | Rain gives the whole paw a glossy plastic coating, or wet and dry tufts recover in lockstep. |

Use [guide hairs](https://gpuopen.com/download/TressFX5.0_DeveloperGuide.pdf#page=38) as an authoring reference and [fur light scattering research](https://lingqiyan.github.io/ucsb-assets/project_page/fur2/index.html) to judge an offline close-up. Keep the first Metal trial on the existing forepaws. Save the full tail and body coat for chase view.

**Where to spend the triangles.** In the [1,100 × 2,390 trial](05-iOS-Metal.md) with an 84.8° vertical view, a 0.1 mm feature facing the camera at 20 cm covers about 0.65 internal pixels. A 0.3 mm feature covers about 1.96. Use real tapered strands along the moving outline, between fingers and where tufts part. Let the finer fibres inside the coat contribute to a stable sheen. Check both silhouettes against bright sky and dark wood.

**Wind test.** Film the same grip in still air, left and right gusts, then behind the trunk. Hold the camera still before moving. The exposed tips should reveal wind direction even muted. On the sheltered side the paw still stirs its own fur when it reaches. Repeat with the same tilt trace. Grip points, hit times and score must match. The [later physical wind test](07-Physics.md) can apply forces separately.

## Give every tree a history

The [current oak](Game/Sources/Oak.swift) has twelve different main limbs. The distinctive bends only begin after the first six segments, which preserve the solid base. This is the wood the player passes closest to. Change that junction first, and build collision, claw support and the shadow from its new shape together.

| Tree to try | What changes in the climb | Signature detail |
| --- | --- | --- |
| Old spreading oak | A broad swelling below a low fork makes the player start a long turn early. | Grain divides around the fork. A lost limb has left a rounded lip growing over the scar. |
| Oak at a woodland edge | A leaning trunk carries most of its crown on one side. One route runs in shelter and the other opens into wind. | The same gust first turns the exposed leaves, then lifts the outer wrist hairs as the player rounds the trunk. |
| Storm-damaged oak | A broken leader and an upright replacement shoot produce a different skyline. | Dark weathered fibres on the old break contrast with pale wood from a fresh Fireball hit. |
| Scots pine, later | Staggered tiers leave a winding gap between stubs. | Needle bundles flex from the shoot, with orange plates higher up and occasional resin catches in side light. |
| Silver birch, later | Smaller offset forks reward short corrections. | Thin curls of pale bark cast little hooked shadows. Keep loose strips clear of solid obstacles. |

**First variety targets.** Sculpt six distinct oak junctions, including a narrow V, open Y, sweeping elbow, low hanging limb, healed stub and torn stub. Try four outer growth patterns where the wood allows it. A branch could sweep upwards, droop then recover, fork again early or carry a fan of small twigs on one side. For stubs, vary the old break and surviving side shoots. Review the combinations in plain grey. The [comparison of 72 modelled branches](Materials/AIRR-05/CPU-2026-12-24/Tables/branches.csv) found that healed stubs look alike whatever grows from them, so count those as one shape. Discard implausible joins even if that leaves fewer choices. Vary taper, lean, twist and where the grain splits. Rotating the same branch or changing its moss still counts as the same shape.

**Leaves at paw distance.** The [present tree](Captures/Measurements/Wind/clearance.txt) has 23,907 leaves using 14 shapes. Start with 48 distinct oak outlines distributed across young, mature, worn and drying leaves. Give the nearest leaves a folded midrib, different upper and lower faces, vein thickness and occasional bite marks. Keep age and wear clustered by twig and season. Let a gust travel across the crown, rattle a dry tip, lift the wrist fur and pass. Preserve pauses between gusts. Check again at the [old 5.56-second repeat](06-Photorealism.md).

**Catch repeats.** Start with 50 reproducible route seeds. Compare the next six forks from the approach, near the claw and from the side. Use silhouette-only views first. Keep the same distinctive broken stub out of consecutive trees and avoid repeating a junction and outer branch combination within six encounters. Revisit a tree and its scars must stay put. If variety runs short, keep the tested safe passage. Run the [warning and reach checks](12-Development-plan.md) on each route.

## How to decide what ships

[The 17 game resources](Captures/Measurements/Wind/resources.sha256) total **78,345,369 bytes**. All 17 checksums matched on 23 December. The [release check](Captures/Measurements/Wind/builds.txt) also records the same resources on iOS. This count excludes the executable and the rest of the installed app. Of the 78.35 MB, the current coat texture uses 2.10 MB. Individual hairs are generated by the game. Their movement needs rendering time more than storage.

Archive the source measurements, uncompressed guide data, seeds and 8K variants together. The [woodland study](Materials/Woodland-04/README.md) includes an offline selection of wrist, branch and foliage assets. Import only a small comparison set into a future build. Use the same plant, turn and gust to see what disappears at 4K or 2K. Preserve fine hairs, changing leaf edges and near contact where a difference survives motion.

**Why keep 8K masters outside the app?** With the [proposed compressed texture formats](05-iOS-Metal.md), six square 4K material sets including all smaller levels use about **253.76 MB**. The same six sets at 8K use **1,014.67 MB**. This example counts a normal texture plus two colour or material textures per set. Compare two sets per species, then keep only detail visible at climbing speed. Reuse material across different shapes without repeating recognisable scars.

**Share distant shade carefully.** The [existing oak](Game/Sources/Oak.swift) uses 10.49 MB for one 16-phase leaf shadow sequence. Twelve separate sequences of that size would take 125.83 MB before considering how many have to be resident at once. Try a shared layer for the distant canopy and keep the shadows from nearby leaves attached to the actual tree. Check joins as the crown opens.

**Keep the next landing ready.** Hold the paws and near trunk at full chosen quality, prepare the next landing before the player sees it and retire wood once it cannot be reached or seen. Keep a usable lower-resolution version during loading. [Apple’s Metal guidance](https://developer.apple.com/documentation/metal/dynamically-adjusting-texture-level-of-detail) explains why delaying texture uploads alone can still reserve the full allocation. Measure peak memory during a crossing. Track [installed and download sizes](https://developer.apple.com/documentation/xcode/reducing-your-app-s-size) separately for each release variant.

## What to try first

1. **One dry wrist and one fork.** Run the opposite-gust test at the same angle and exposure. Compare the bending hairs with the current wrist. Judge at phone size, then inspect slow motion for clipping.
2. **One moving shadow.** The [current bake](Captures/Measurements/Wind/shade.txt) has 16 wind phases. At 12–14 m none of the 12,000 [sampled bark points](Game/Tools/Dapple.swift) reached 10% leaf shade in any phase. Use that open stretch beside a shaded fork to check the contrast. When the wind changes, drive near shadows from the actual moving leaves. Remove their contribution from the broader bake so they cannot double the shade.
3. **Three distinct oaks before a larger forest.** Compare a spreading, leaning and storm-damaged oak. Keep the first crossing easy. Expand the library only after the shape, landing and size checks pass.
4. **Use the [offline pose sets](Materials/Woodland-04/README.md).** Pick one wrist. The same roots are available at rest, in opposing gusts, during a brush and shortly after release. Compare the shape under a fixed light before trying it on the moving paw. These poses still need an anatomical fit and a continuous response to wind.

Keep [MetalFX Temporal and the phone timing trials](15-Effects-and-immersion.md) separate from the asset-size decision. Protect fur near the claws, branch outlines and clear steering. If the frame runs late, reduce distant leaves and shadow work first.
