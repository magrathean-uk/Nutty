# Nutty · work in progress

**Run straight up a tree. Dodge the branches. See how high you get.**

First person, or from behind. The squirrel sprints up one oak after another. Tilt the iPhone left and right to steer. The paws grip real ridges, a solid limb fills the view, then it slips past close enough to hear.

![The start screen: a red squirrel clings to the side of a mossy oak, one hand high, and looks at the player.](Captures/Start-screen.jpg)

![Six moments of one endless climb: morning, noon, an autumn oak in a shower, evening, dusk and night. Three are seen through the squirrel's eyes and three from behind it.](Captures/Endless-day.jpg)

**Playable prototype.** Open [Nutty.xcodeproj](Game/Nutty.xcodeproj) in Xcode. The project includes the Swift and Metal sources and all 18 game resources. Choose your own signing team for a physical iPhone or Apple TV. [Build notes](Builds/README.md).

**To play**, use the `NuttyMac` scheme for Mac, `Nutty` for iPhone or `NuttyTV` for Apple TV. The game resources come with the clone. Press Space to start, pause and retry. Steer with ← and → or A and D. Release to hold the new line. On iPhone, hold still to calibrate, tap Start climb and tilt towards open bark. [Controls and checks](Game/Gameplay.md) · [Development status](Game/CHECKPOINT.md) · [Full plan](12-Development-plan.md).

**Working materials.** The public checkout includes the study tools, results and previews. Large scans, full-resolution maps and original recordings stay in the [offline working archive](Materials/Inventory/README.md). See [rights and credits](CREDITS.md).

**See the climb.** [Watch the endless climb](Captures/Previews/Endless.mp4) · [Watch the breeze and the first run](Captures/Previews/Breeze-and-climb.mp4) · [Hear a full climb](Captures/Previews/Full-climb.mp4) · [Compare a brush and an impact](Captures/Previews/README.md) · [First fork](Captures/First-branch.jpg) · [Compare the wrist](Captures/Measurements/Grips/README.md) · [Inspect the approach](Captures/Measurements/Approaches/README.md). These are recordings of the prototype with fixed inputs and offline encoding. [Concept art](Concepts/README.md) shows a separate visual target.

**8K source library.** The [second AIRR study](Materials/Climb-8K/README.md) supplies nine different 2 m sections with varying patches of moss and lichen. The app bundles smaller maps for the 18 m trunk. Keep the [first A/B test](Materials/Oak-8K/README.md) and the [publisher originals](13-Asset-register.md) as references.

**Look at the first fork under a moving sun.** The [third AIRR study](Materials/AIRR-03/Results-9892536/README.md) returned three full 8K fields. Download the [interactive comparison](Materials/AIRR-03/Results-9892536/Review.html) and open it locally to change the light on the same ridges.

**[Compare the woodland studies](Materials/Woodland-04/Compare.html).** Open the HTML locally after cloning. The [woodland library](Materials/Woodland-04/README.md) includes 48 fur sets with five guide poses, 72 closed branch meshes with separate bark and growth maps, and 96 leaf variants in 12 atlases. [See how the Mac and AIRR results compare](Materials/Woodland-04/Review/README.md). The playable prototype still uses its original resources.

**[Watch the clear climb, scrape and impact](Materials/AIRR-05/CPU-2026-12-24/README.md#watch-the-approach).** The [24 December CPU study](Materials/AIRR-05/CPU-2026-12-24/README.md) also includes two views rendered at 4,020 × 8,740, wrist comparisons and steering results for a second set of 4,096 layouts. These offline studies leave the playable build unchanged.

**What comes next.** The [development plan](12-Development-plan.md) has the order, what was tested, a verdict on every idea and the open decisions. The [master prompt](MASTER-PROMPT.md) picks up the work in a new session. The [proposed AIRR day](Materials/AIRR-05/Day-plan.md) is not going ahead, because the CPU study answered most of it.

## What works today

The project uses Swift 6 with strict concurrency checks. The renderer selects Metal 4 on supported hardware and keeps the original Metal path available. Native resolution is the default. [Compare frames, memory and timings on the M3 Pro](Captures/Measurements/Metal4/README.md).

**Two climbs.** The endless climb goes from tree to tree until three hearts are gone. Every tree after the first is grown from a seed and tested before you meet it. Acorn trails, hearts, a short boost and a charge that breaks one branch lie on the bark. At each top the squirrel leaps to the next tree by itself. The practice oak keeps the same 18 metres, four forks and 12.5-second clean climb for learning and for repeatable tests. [Rules and controls](Game/Gameplay.md).

**The hour, the weather and the view.** The endless climb starts in the morning, goes through a night and comes out at dawn. Showers pass over, and some oaks are in autumn leaf. Look through the squirrel's eyes, or watch it from behind.

**The wood.** Wind bends the outer branches, the leaves swing on their own stalks and the fur moves with them. The shadows and the rustle follow. The solid roots stay put. The surrounding canopy shifts as you climb and turn. [See the tree and sky checks](Captures/Measurements/Wind/README.md) · [Earlier interface tests](Captures/Measurements/Glide/README.md) · [When a turn takes effect](Captures/Measurements/Hand/README.md) · [How the tilt check works](Captures/Measurements/Controls2/README.md) · [How bark holds up in motion](Captures/Measurements/Relief/README.md) · [What the sound engine plays](Captures/Measurements/Audio/README.md).

**What nobody knows yet.** How long it stays fun, and how fast and how warm it runs. Physical iPhone and Apple TV performance still need measuring.

## What comes after the phone test

- **Different trees.** [Three very different oaks](16-Fur-and-forest.md), then pine and birch, each asking for another line.
- **Weather and wildlife.** [Rain that changes the grip, frost and snow](09-Weather-and-seasons.md). [Quiet encounters](10-Wildlife.md) off the racing line.
- **Match the screen.** Native resolution first, a steady 60, then [80 as the first faster iPhone trial](05-iOS-Metal.md). [MetalFX Temporal](15-Effects-and-immersion.md) only if the phone cannot hold it.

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
