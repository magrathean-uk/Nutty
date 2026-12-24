# Nutty · work in progress

**Run straight up a tree. Dodge the branches. See how high you get.**

First person by default. The squirrel sprints up a sunlit oak. Tilt the iPhone left and right to steer. The paws grip real ridges, a solid limb fills the view, then it slips past close enough to hear.

![Four forks on the practice oak](Captures/Four-branches.jpg)

**Playable prototype.** Open [Nutty.xcodeproj](Game/Nutty.xcodeproj) in Xcode. The project includes the Swift and Metal sources and all 17 game resources. Choose your own signing team for a physical iPhone or Apple TV. [Build notes](Builds/README.md).

**To play**, use the `NuttyMac` scheme for Mac, `Nutty` for iPhone or `NuttyTV` for Apple TV. The game resources come with the clone. Press Space to start, pause and retry. Steer with ← and → or A and D. Release to hold the new line. On iPhone, hold still to calibrate, tap Start climb and tilt towards open bark. [Controls and checks](Game/Gameplay.md) · [Development status](Game/CHECKPOINT.md) · [Full plan](12-Development-plan.md).

**Working materials.** The public checkout includes the study tools, results and previews. Large scans, full-resolution maps and original recordings stay in the [offline working archive](Materials/Inventory/README.md). See [rights and credits](CREDITS.md).

**See the climb.** [Watch the breeze and the first run](Captures/Previews/Breeze-and-climb.mp4) · [Hear a full climb](Captures/Previews/Full-climb.mp4) · [Compare a brush and an impact](Captures/Previews/README.md) · [First fork](Captures/First-branch.jpg) · [Compare the wrist](Captures/Measurements/Grips/README.md) · [Inspect the approach](Captures/Measurements/Approaches/README.md). These are recordings of the prototype with fixed inputs and offline encoding. [Concept art](Concepts/README.md) shows a separate visual target.

**8K source library.** The [second AIRR study](Materials/Climb-8K/README.md) supplies nine different 2 m sections with varying patches of moss and lichen. The app bundles smaller maps for the 18 m trunk. Keep the [first A/B test](Materials/Oak-8K/README.md) and the [publisher originals](13-Asset-register.md) as references.

**Look at the first fork under a moving sun.** The [third AIRR study](Materials/AIRR-03/Results-9892536/README.md) returned three full 8K fields. Download the [interactive comparison](Materials/AIRR-03/Results-9892536/Review.html) and open it locally to change the light on the same ridges.

**[Compare the woodland studies](Materials/Woodland-04/Compare.html).** Open the HTML locally after cloning. The [woodland library](Materials/Woodland-04/README.md) includes 48 fur sets with five guide poses, 72 closed branch meshes with separate bark and growth maps, and 96 leaf variants in 12 atlases. [See how the Mac and AIRR results compare](Materials/Woodland-04/Review/README.md). The playable prototype still uses its original resources.

**[Watch the clear climb, scrape and impact](Materials/AIRR-05/CPU-2026-12-24/README.md#watch-the-approach).** The [24 December CPU study](Materials/AIRR-05/CPU-2026-12-24/README.md) also includes two views rendered at 4,020 × 8,740, wrist comparisons and steering results for a second set of 4,096 layouts. These offline studies leave the playable build unchanged.

**What comes next.** The [development plan](12-Development-plan.md) has the order, the first piece of work, a verdict on every idea and the open decisions. The [master prompt](MASTER-PROMPT.md) picks up the work in a new session. The [proposed AIRR day](Materials/AIRR-05/Day-plan.md) is not going ahead, because the CPU study answered most of it.

## What works today

The project uses Swift 6 with strict concurrency checks. The renderer selects Metal 4 on supported hardware and keeps the original Metal path available. Native resolution is the default. [Compare frames, memory and timings on the M3 Pro](Captures/Measurements/Metal4/README.md).

One dry oak in daylight. Four forks, twelve solid branches and a 12.5-second clean climb. Wind bends the outer branches and leaves, moving their shadows and changing the rustle. The solid roots stay put. The surrounding canopy shifts as you climb and turn. [See the new tree and sky checks](Captures/Measurements/Wind/README.md) · [Earlier interface tests](Captures/Measurements/Glide/README.md) · [When a turn takes effect](Captures/Measurements/Hand/README.md) · [How the tilt check works](Captures/Measurements/Controls2/README.md) · [How bark holds up in motion](Captures/Measurements/Relief/README.md) · [What the sound engine plays](Captures/Measurements/Audio/README.md). Physical iPhone and Apple TV performance still need measuring. The features below remain in the plan.

## After the first phone playtest

**Plan only.** The phone still has the first 18 m trial. Keep that course for practice and repeatable tests. In [the proposed endless run](04-Nutty.md), the first crown becomes a crossing. Follow a broad bough or launch automatically to the next tree. Keep climbing until the last heart goes.

- **Give the player a choice.** Follow acorns round the harder side of a branch or take the clear opening. Collect a heart, a burst of Speed or a Fireball that breaks one blocking limb. Pass your previous best on the way up. [What else the old game had](01-Nuts-history.md).
- **See the wind in the fur.** Let loose hairs part, flatten against bark and spring back. Try [three very different oaks with no fixed size target](16-Fur-and-forest.md) before expanding the forest.
- **Give the oak depth.** Shape the trunk and forks, raise broken bark edges and let each nearby leaf bend and twist on its own stalk. [Compare the changes in motion](06-Photorealism.md).
- **Match the screen.** Draw at native resolution first. Try [MetalFX Temporal](15-Effects-and-immersion.md) if the phone cannot hold it. The spatial scaler is available as a developer option. Keep MSAA light. Aim for about 90 fps where supported, with [80 fps as the first faster iPhone trial](05-iOS-Metal.md) and a steady 60 fallback. 120 is optional. Check heat, response and image quality on the phone.
- **Expand once it plays well.** Add different trees, difficulty and the chase view. Later let rain, wind, frost and falling leaves change grip and sound. Keep wildlife off the racing line. [Development order and tests](12-Development-plan.md).

## Read in any order

[Read all 16 chapters together](Docs/Nutty.md) on one page, or open an individual note below. `python3 Docs/combine.py` rebuilds that page after a change.

| Note | What it covers |
| --- | --- |
| [12 · Development plan](12-Development-plan.md) | Start here. What works today, what the studies show, the order of work and a verdict on every idea. |
| [16 · Fur, wind and woodland variety](16-Fur-and-forest.md) | The wrist in a gust, six branch junctions, leaf variety, three oaks and how to choose runtime detail. |
| [15 · Effects and immersion](15-Effects-and-immersion.md) | What the player should feel. Anti-aliasing comparisons, MetalFX, close shadows, bright highlights, spatial sound and haptics. |
| [11 · Engine and tools](11-Engine-and-tools.md) | Current versions, Unreal versus native Metal, input and frame targets across Apple hardware. |
| [13 · Asset register](13-Asset-register.md) | Local sources, licences, direct links, checksums and what still needs making. |
| [14 · Research notes](14-Research-notes.md) | The 16-direction bark shadow comparison, AIRR, Low Sun, Vitrine, steering and sustained performance. |
| [01 · The original game](01-Nuts-history.md) | Which *Nuts!* it was, when it shipped, what changed in the iOS 5–6 years, how it played and what Limbic learned. |
| [02 · The supplied film](02-Squirrel-View.md) | The clip, all 28 production scripts, measured colour and brightness, camera, geometry and film shortcuts. |
| [03 · OpenGame](03-OpenGame.md) | What the guide and Astra example demonstrate, how to review a future native build and what remains unproved. |
| [04 · Game design](04-Nutty.md) | Endless climbing, pickups, tree changes, camera views and a way to practise a missed fork. |
| [05 · iOS and Metal](05-iOS-Metal.md) | Rendering order, pixel and memory calculations, frame budgets, phone tests and implementation order. |
| [06 · Photorealism](06-Photorealism.md) | Full animal, fur, measured surface scale, changing light, shadow, air, exposure and six visual comparisons. |
| [07 · Physics](07-Physics.md) | Four-foot support, grip, flexible branches, launch energy, moving landings, tail, cargo and numerical checks. |
| [08 · Woodland sound](08-Woodland-sound.md) | Branch creaks and cracks, recorded materials, dawn through night, spatial audio, timing and listening tests. |
| [09 · Weather and seasons](09-Weather-and-seasons.md) | Four seasons on the same route, rain and drying, grip, wind, leaf fall, snow loads, thaw and six paired day and night tests. |
| [10 · Wildlife](10-Wildlife.md) | Four quiet encounters, their movement and calls, and when they should leave the player alone. |
