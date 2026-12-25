# Nutty · work in progress

**Run straight up a tree. Dodge the branches. See how high you get.**

First person, or from behind. The squirrel sprints up one oak after another. Tilt the iPhone left and right to steer. The paws grip real ridges, a solid limb fills the view, then it slips past close enough to hear.

![The start screen: a red squirrel clings to the side of a mossy oak, one hand high, and looks at the player.](https://raw.githubusercontent.com/magrathean-uk/Nutty/main/Captures/Start-screen.jpg)

![Six moments of one endless climb: morning, noon, an autumn oak in a shower, evening, dusk and night. Three are seen through the squirrel's eyes and three from behind it.](https://raw.githubusercontent.com/magrathean-uk/Nutty/main/Captures/Endless-day.jpg)

**Playable prototype.** Open [Nutty.xcodeproj](https://github.com/magrathean-uk/Nutty/tree/main/Game/Nutty.xcodeproj) in Xcode. The project includes the Swift and Metal sources and all 18 game resources. Choose your own signing team for a physical iPhone or Apple TV. [Build notes](https://github.com/magrathean-uk/Nutty/blob/main/Builds/README.md).

**To play**, use the `NuttyMac` scheme for Mac, `Nutty` for iPhone or `NuttyTV` for Apple TV. The game resources come with the clone. Press Space to start, pause and retry. Steer with ← and → or A and D. Release to hold the new line. On iPhone, tap Start climb and tilt towards open bark. [Controls and checks](#nutty--how-to-play-build-and-check-it) · [Development status](#development-checkpoint) · [Full plan](#12-development-plan).

**Working materials.** The public checkout includes the study tools, results and previews. Large scans, full-resolution maps and original recordings stay in the [offline working archive](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Inventory/README.md). See [rights and credits](#rights-and-acknowledgements).

**See the climb.** [Watch the endless climb](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Previews/Endless.mp4) · [Watch the breeze and the first run](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Previews/Breeze-and-climb.mp4) · [Hear a full climb](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Previews/Full-climb.mp4) · [Compare a brush and an impact](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Previews/README.md) · [First fork](https://github.com/magrathean-uk/Nutty/blob/main/Captures/First-branch.jpg) · [Compare the wrist](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Grips/README.md) · [Inspect the approach](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Approaches/README.md). These are recordings of the prototype with fixed inputs and offline encoding. [Concept art](https://github.com/magrathean-uk/Nutty/blob/main/Concepts/README.md) shows a separate visual target.

**8K source library.** The [second AIRR study](#nine-sections-of-a-climbing-oak) supplies nine different 2 m sections with varying patches of moss and lichen. The app bundles smaller maps for the 18 m trunk. Keep the [first A/B test](#oak-at-8k) and the [publisher originals](#13-source-assets-for-the-one-tree-proof) as references.

**Look at the first fork under a moving sun.** The [third AIRR study](#first-fork-under-a-moving-sun) returned three full 8K fields. Download the [interactive comparison](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-03/Results-9892536/Review.html) and open it locally to change the light on the same ridges.

**[Compare the woodland studies](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Compare.html).** Open the HTML locally after cloning. The [woodland library](#woodland-04--paws-branches-and-leaves) includes 48 fur sets with five guide poses, 72 closed branch meshes with separate bark and growth maps, and 96 leaf variants in 12 atlases. [See how the Mac and AIRR results compare](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Review/README.md). The playable prototype still uses its original resources.

**[Watch the clear climb, scrape and impact](#watch-the-approach).** The [24 December CPU study](#one-oak-from-the-squirrels-viewpoint) also includes two views rendered at 4,020 × 8,740, wrist comparisons and steering results for a second set of 4,096 layouts. These offline studies leave the playable build unchanged.

**What comes next.** The [development plan](#12-development-plan) has the order, what was tested, a verdict on every idea and the open decisions. The [master prompt](https://github.com/magrathean-uk/Nutty/blob/main/MASTER-PROMPT.md) picks up the work in a new session. The [proposed AIRR day](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/Day-plan.md) is not going ahead, because the CPU study answered most of it.

## What works today

The project uses Swift 6 with strict concurrency checks. The renderer selects Metal 4 on supported hardware and keeps the original Metal path available. Native resolution is the default. [Compare frames, memory and timings on the M3 Pro](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Metal4/README.md).

**The climb.** It goes from tree to tree until three hearts are gone. Every tree after the first is grown from a seed and tested before you meet it. Acorn trails, hearts, a short boost and a charge that breaks one branch lie on the bark. At each top the squirrel leaps to the next tree by itself. The old practice oak keeps the same 18 metres, four forks and 12.5-second clean climb for repeatable tests. The start screen no longer offers it. [Rules and controls](#nutty--how-to-play-build-and-check-it).

**The hour, the weather and the view.** The endless climb starts in the morning, goes through a night and comes out at dawn. Showers pass over, and some oaks are in autumn leaf. Look through the squirrel's eyes, or watch it from behind.

**The wood.** Wind bends the outer branches, the leaves swing on their own stalks and the fur moves with them. The shadows and the rustle follow. The solid roots stay put. The surrounding canopy shifts as you climb and turn. [See the tree and sky checks](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Wind/README.md) · [Earlier interface tests](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Glide/README.md) · [When a turn takes effect](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Hand/README.md) · [How the tilt check works](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Controls2/README.md) · [How bark holds up in motion](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Relief/README.md) · [What the sound engine plays](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Audio/README.md).

**What nobody knows yet.** How long it stays fun, and how fast and how warm it runs. Physical iPhone and Apple TV performance still need measuring.

## What comes after the phone test

- **Different trees.** [Three very different oaks](#16-fur-wind-and-woodland-variety), then pine and birch, each asking for another line.
- **Weather and wildlife.** [Rain that changes the grip, frost and snow](#09-weather-and-seasons). [Quiet encounters](#10-wildlife-at-the-edge-of-the-climb) off the racing line.
- **Match the screen.** Native resolution first, a steady 60, then [80 as the first faster iPhone trial](#05-native-iphone-and-metal-plan). [MetalFX Temporal](#15-effects-and-immersion) only if the phone cannot hold it.

## Read in any order

[Read all 16 chapters together](https://github.com/magrathean-uk/Nutty/blob/main/Docs/Nutty.md) on one page, or open an individual note below. `python3 Docs/combine.py` rebuilds that page after a change.

| Note | What it covers |
| --- | --- |
| [12 · Development plan](#12-development-plan) | Start here. What works today, what the studies show, the order of work and a verdict on every idea. |
| [16 · Fur, wind and woodland variety](#16-fur-wind-and-woodland-variety) | The wrist in a gust, six branch junctions, leaf variety, three oaks and how to choose runtime detail. |
| [15 · Effects and immersion](#15-effects-and-immersion) | What the player should feel. Anti-aliasing comparisons, MetalFX, close shadows, bright highlights, spatial sound and haptics. |
| [11 · Engine and tools](#11-engine-languages-and-tools) | Current versions, Unreal versus native Metal, input and frame targets across Apple hardware. |
| [13 · Asset register](#13-source-assets-for-the-one-tree-proof) | Local sources, licences, direct links, checksums and what still needs making. |
| [14 · Research notes](#14-research-notes-for-the-oak) | The 16-direction bark shadow comparison, AIRR, Low Sun, Vitrine, steering and sustained performance. |
| [01 · The original game](#01-the-squirrel-game-from-early-ios) | Which *Nuts!* it was, when it shipped, what changed in the iOS 5–6 years, how it played and what Limbic learned. |
| [02 · The supplied film](#02-why-the-forest-in-the-film-feels-real) | The clip, all 28 production scripts, measured colour and brightness, camera, geometry and film shortcuts. |
| [03 · OpenGame](#03-what-opengame-adds) | What the guide and Astra example demonstrate, how to review a future native build and what remains unproved. |
| [04 · Game design](#04-nutty) | Endless climbing, pickups, tree changes, camera views and a way to practise a missed fork. |
| [05 · iOS and Metal](#05-native-iphone-and-metal-plan) | Rendering order, pixel and memory calculations, frame budgets, phone tests and implementation order. |
| [06 · Photorealism](#06-making-the-woodland-look-real) | Full animal, fur, measured surface scale, changing light, shadow, air, exposure and six visual comparisons. |
| [07 · Physics](#07-weight-grip-and-flight) | Four-foot support, grip, flexible branches, launch energy, moving landings, tail, cargo and numerical checks. |
| [08 · Woodland sound](#08-woodland-sound-day-and-night) | Branch creaks and cracks, recorded materials, dawn through night, spatial audio, timing and listening tests. |
| [09 · Weather and seasons](#09-weather-and-seasons) | Four seasons on the same route, rain and drying, grip, wind, leaf fall, snow loads, thaw and six paired day and night tests. |
| [10 · Wildlife](#10-wildlife-at-the-edge-of-the-climb) | Four quiet encounters, their movement and calls, and when they should leave the player alone. |

---

## 01 The squirrel game from early iOS

**The match is Limbic Software’s *Nuts!* (2011).** Apple now lists it as [*Nuts!: Infinite Forest Run*](https://apps.apple.com/gb/app/nuts-infinite-forest-run/id430404688). The squirrel, continuous ascent, tilt steering and revolving view all match. The five iPhone screenshot links in Apple’s catalogue have portrait dimensions of 640 × 1136. Someone playing in 2012 would remember more of a story than someone who tried it at launch.

Checked with Exa, Apple’s catalogue, the developers’ conference material, contemporary coverage and later reviews on 22 December 2026. Key features rechecked on 23 December 2026. This is a historical account. No old executable was installed or played.

### Identification and dates

| Question | Evidence |
| --- | --- |
| Which app? | Apple ID `430404688`, bundle `com.limbic.nuts`. The [UK catalogue record](https://itunes.apple.com/lookup?id=430404688&country=gb) identifies both. |
| Who made it? | Contemporary press and [Limbic’s GDC session](https://gdcvault.com/play/1015124/Squirrels-and-Gunships-Climbing-the) identify Limbic Software. The [UK store](https://apps.apple.com/gb/app/nuts-infinite-forest-run/id430404688) now names ZSpectre, Inc. as provider and carries a 2014 Limbic copyright credit. Those fields alone do not establish a rights transfer. |
| When? | Apple’s `releaseDate` gives **24 May 2011** UTC. The [US catalogue](https://itunes.apple.com/lookup?id=430404688&country=us) gives the same date as the UK. The store’s version history separately dates 1.0 to **2 May**. These are different fields. The [20 May announcement](https://www.pocketgamer.com/nuts-iphone/towermadness-developer-limbic-announces-casual-climber-nuts-for-iphone/) and [23 May trailer listing](https://www.youtube.com/watch?v=E-vmpAlzF2U) place the public rollout late in May. |
| Which hardware? | [Launch material](https://www.youtube.com/watch?v=E-vmpAlzF2U) lists iOS 4+, iPhone 3GS/4, selected iPod touch models and iPads. Native Universal support arrived with 1.3. The final listing gives iOS 6 as its minimum. The iOS 5–6 recollection fits its period of major updates. |
| What survives? | Apple still returns version 1.8, dated 25 August 2014. UK listing at review time showed 33.8 MB, English, 4+, Casual, free with purchases. [UK](https://apps.apple.com/gb/app/nuts-infinite-forest-run/id430404688) and [US reviews](https://apps.apple.com/us/app/nuts-infinite-forest-run/id430404688) report launch failures on later systems. Actual compatibility and the cause remain unverified. |

### What it felt like

The squirrel ran by itself. Tilting steered around the bark. The animal stayed in view while the forest turned around it. That made a sideways correction feel like a much bigger move than its distance across the glass. An approaching branch could also hide behind the curve. A player had to decide whether to follow a tempting line of coins into ground they could barely see.

| Part of play | Contemporary evidence |
| --- | --- |
| Objective | Jake climbed the Infinitree for altitude. The continuous pace left little time to plan. The early [Pocket Gamer review](https://www.pocketgamer.com/nuts-iphone/review/) describes the perspective problem particularly well. |
| Steering | [Kotaku](https://kotaku.com/climbing-a-neverending-tree-is-as-tough-as-a-kick-in-th-5826850) describes responsive left and right tilt. [148Apps](https://www.148apps.com/nuts/nuts-review/) also mentions speed control. The precise tilt mapping, sensitivity and speed curve are unverified. |
| Danger and recovery | Branch hits spent health. 148Apps describes three ordinary hits in the early game. Later evidence includes heart pickups and upgrades, so a universal fixed hit count would be misleading. |
| Changing conditions | Green woodland gave way to ice and burnt sections. [Launch material](https://www.youtube.com/watch?v=E-vmpAlzF2U) advertises slippery ice and coins in burnt areas. Reviewers still found the challenge repetitive. |
| Power and spending | Coins fed a shop. Fiery acorns briefly sped up travel and broke through obstacles. Shields absorbed danger. The 2012 [iPad review](https://galaxyofgeek.com/2012/07/23/review-nuts-squirrels-gone-wild/) describes three colours, improved pickups and coin value. Coin bundles were sold for money. |
| Longer goals | A picnic interrupted by a bird gave the ascent a purpose. Recovering ten objects unlocked Miranda. A later challenges screen tracked goals and statistics. That layer arrived in stages. |
| Social play | High scores used Game Center. Contemporary coverage mentions email and Facebook sharing. The iPad reviewer recalls passing markers bearing friends’ best heights on the trunk. The competition lived in the climb itself. |
| Sound and image | The launch pitch stressed 3D, Retina graphics and motion blur. 148Apps singled out woodland and bird ambience. The visual joke was speed and the tiny animal’s vulnerability against an enormous tree. |

### What the phone trial leaves out

**23 December 2026.** The [installed Nutty trial](#nutty--how-to-play-build-and-check-it) already has automatic climbing, all-round tilt, working pause and retry, sound, a local best and a touch alternative. It ends on its first oak. Here is what a returning player may be remembering. The last column gives design suggestions for [Nutty](#04-nutty).

| What players had in *Nuts!* | Evidence and limits | What would help Nutty |
| --- | --- | --- |
| A continuous attempt for height with the squirrel visible | [Pocket Gamer, 2011](https://www.pocketgamer.com/nuts-iphone/review/) and [the iPad review, 2012](https://galaxyofgeek.com/2012/07/23/review-nuts-squirrels-gone-wild/). They describe one continuing tree. | Keep our first-person view. Connect finite trees with a visible landing. Chase can come later. |
| Trails worth turning for, extra hits and repairs | [148Apps](https://www.148apps.com/nuts/nuts-review/) describes coins and multiple hits. [The iPad reviewer](https://galaxyofgeek.com/2012/07/23/review-nuts-squirrels-gone-wild/) found hearts on the way up. | Put a short acorn trail around the outside of a bend. Make a miss recoverable and the next gap legible. |
| Different kinds of protection | [Pocket Gamer](https://www.pocketgamer.com/nuts-iphone/review/) links speed and branch protection to fireballs. [Apple’s 1.2 notes](https://apps.apple.com/gb/app/nuts-infinite-forest-run/id430404688) give shielded hits a slowdown. | Try separate Speed and Fireball as requested. A shield overlaps both hearts and Fireball, so hold it back. A standalone speed pickup in the original remains unconfirmed. |
| Different stretches of terrain | The [2011 trailer description](https://www.youtube.com/watch?v=E-vmpAlzF2U) singles out slippery ice and a burnt stretch with coins. | Start with different trunk shapes. Later let wet bark, frost and shelter change real grip and sound. |
| A rival to pass mid-run | [One 2012 player](https://galaxyofgeek.com/2012/07/23/review-nuts-squirrels-gone-wild/) describes friends’ flags at their high scores. Apple confirms Game Center support. | Show the player's own previous best as a discreet passing mark before considering online rivals. |
| Reasons to return | [Apple’s version history](https://apps.apple.com/gb/app/nuts-infinite-forest-run/id430404688) dates achievements, cumulative rankings, an optional collection quest, another playable squirrel, backup, challenges and lifetime stats. Reviews also describe shop upgrades. | One optional skill goal and a local record first. Consider cosmetics and friends later. Defer story, a shop and permanent advantages. |
| Small conveniences | [Versions 1.1 and 1.2](https://apps.apple.com/gb/app/nuts-infinite-forest-run/id430404688) added a tutorial and a count-in after pausing. | Let the first trail teach steering. Resume with a brief count-in once neutral is stable. |

**Easy to misremember.** The ten-item collection unlocked a character. Completing it left the high-score climb available. The advertised video rewards and rescue after failure came in 2014. Neither explains the feel of a 2012 run. I found no evidence in these sources that jumping between separate trees was part of that earlier route.

### How the game changed

The dates below follow the [UK version history](https://apps.apple.com/gb/app/nuts-infinite-forest-run/id430404688). Repeated release notes for maintenance updates are grouped.

| Version | Date | Change |
| --- | --- | --- |
| 1.0 | May 2011 | Paid launch. Advertised at 59p in Britain, €0.79 and US$0.99. |
| 1.1 | 2 Jun 2011 | Tutorial and fixes. |
| 1.2 | 20 Jul 2011 | Seventeen achievements, cumulative height ranking, resume countdown, slowdown on shielded impacts. |
| 1.3 | 23 Aug 2011 | Universal iPad presentation. |
| 1.4 | 11 Jan 2012 | Picnic quest and second playable squirrel. |
| 1.5 | 1 Mar 2012 | Backup, restore, reset, more coin patterns and variation in the first unlocked boost. [Contemporary coverage](https://www.ispazio.net/307975/nuts-si-aggiorna-alla-versione-1-5-con-alcune-novita) also records this update. |
| 1.6 | 13 Apr 2012 | Over 40 challenges, expanded statistics and revised end-of-run menus. |
| 1.6.1–1.6.3 | 15 May, 3 Jul, 14 Sep 2012 | Stability, loading and bug fixes. |
| 1.7 | 4 May 2014 | iPhone 5 layout, iOS 7 work and optional videos for coins. |
| 1.8 | 25 Aug 2014 | Added a second chance after failure. |

### What the developers found

At [GDC Online 2011](https://media.gdcvault.com/gdconline11/Keshmirian_Arash_Smartphone_NutsAndZombieGunship.pdf#page=1), Arash Keshmirian and Serban Porumbescu documented the work behind the game. The slides include early experiments, art studies, camera comparisons, environment parts, menus and release results. Their initial sketches mention enemies and rockets. Those sketches alone are insufficient evidence of shipped features.

- **Prototype early.** They had rough experiments within a day, then spent months tuning. The team describes eventually moving towards analysis. A playable experiment and a good game were far apart.
- **The camera affected the art budget.** They compared a racing view with a more direct view, struggled with field of view and built reusable pieces for generated scenery. Leaf rendering and background cost forced late changes.
- **Performance affected comfort.** Their [retrospective](https://media.gdcvault.com/gdconline11/Keshmirian_Arash_Smartphone_NutsAndZombieGunship.pdf#page=37) reports motion sickness below 60 Hz and substantial work on random generation. That is their observation about this game. It gives no universal threshold for comfort.
- **Distribution mattered.** An instantly understandable idea, character, icon, strong screenshots and promotion through other games helped. Fans arriving from a strategy game did not always want a casual runner. A planned promotional revenue channel also fell through.

### Reach and reception

| When | Reported evidence | How to interpret it |
| --- | --- | --- |
| Summer to October 2011 | The [launch retrospective](https://media.gdcvault.com/gdconline11/Keshmirian_Arash_Smartphone_NutsAndZombieGunship.pdf#page=35) reports a rise to No. 42 paid and No. 2 free after roughly two months, with 3.5 million downloads by the talk. [Kotaku](https://kotaku.com/climbing-a-neverending-tree-is-as-tough-as-a-kick-in-th-5826850) saw the free promotion by 2 August. | Developer figures. A promotion date does not establish when free pricing became permanent. |
| March 2012 | [Iman Mostafavi’s GDC slides, p. 29](https://media.gdcvault.com/gdc2012/slides/Summit_Smartphone%20%26%20Tablet/Mostafavi_Iman_GettingOutOf.pdf#page=29) put App Store downloads at about five million. | A later cumulative number. Do not add it to 2011. |
| July 2014 | [Android Police](https://www.androidpolice.com/2014/07/15/new-game-ios-users-love-nuts-now-android-users-can/) reported over ten million iOS downloads at the Android arrival. [Frandroid](https://www.frandroid.com/android/applications/jeux-android-applications/229693_nuts-aidez-petit-ecureuil-attraper-noisettes) describes Google Play Games support. | Secondary reporting. Limbic’s [30 million portfolio figure](https://www.prnewswire.com/news-releases/limbic-collaborates-with-google-on-zombie-gunship-reality-game-using-new-3d-motion-tracking-technology-264647321.html) covered several games. Revenue, retention and lifetime installs remain unknown. |

The strongest agreement across the early reviews was that the controls felt good almost immediately. Reviewers differed on how long that lasted. Pocket Gamer emphasised the constant pressure, 148Apps wanted more variety, and Kotaku felt upgrades mattered too much late on. The iPad reviewer valued direct comparison with friends.

**The useful constraint for a new game** is that a player should know why a turn failed even when the tree is hiding half the world. The old game’s appeal and its main frustration came from the same camera.

For period footage, see [TouchGameplay’s launch trailer](https://www.youtube.com/watch?v=E-vmpAlzF2U) and [a period iPhone and iPad review](https://www.youtube.com/watch?v=uA_o7Nb7KQg). These links were identified from their listings. The film analysed separately is the supplied squirrel MP4.

---

## 02 Why the forest in the film feels real

**The illusion starts with scale.** A patch of moss is a hill. The claws reach the bark before the camera settles. A landing bends the branch. When the animal stops, the forest keeps moving. Those relationships are worth more to Nutty than a full screen of blur.

The supplied `Opus 5.6 can make all of this from a simple single.mp4` is a 30.000 s H.264 film, 1920 × 1080, 30 fps, 900 frames, with 48 kHz stereo AAC. I inspected frames across the whole clip, listened to the full soundtrack, checked timing against the local file and read the published production scripts. No frames, sounds or scripts were added to the project.

### Provenance

Exa surfaced the text of [Daniel Zambrini’s post](https://x.com/DanielZambrini/status/2135352552531108343) through indexed reposts and led to [the Squirrel View repository](https://github.com/Zambrini/squirrel-view-opus-5-6). The actual sequence, length, resolution, slow leap and two blink cuts match the [published production notes](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/README.md). That is strong identification. The repository contains source without a reference MP4 to compare byte for byte.

Zambrini credits Opus 5.6 and reports a single prompt, 10 h 40 min at maximum effort and 28 Python scripts. The [inspected revision](https://github.com/Zambrini/squirrel-view-opus-5-6/commit/fa49103ac98f76af4641946278794ffd9e3a49cf) contains 28 Python files totalling 2,479 lines, counting comments and blank lines. The prompt history, elapsed agent time and degree of human intervention cannot be established from the film. The author separately reports about four hours of picture rendering. The overlap between those two timings is unknown.

### Watch and listen

Times describe the supplied film. The precise leap and edit boundaries come from [the animation track](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/film.py#L72-L87).

| Time | What the film does | What Nutty can use |
| --- | --- | --- |
| 0.00–3.60 | Eyelids part inside a dark hollow. A shaft catches airborne dust. The view sniffs around, refocuses on the bright opening and leans out. Birds and small scratches establish scale. | Frame the destination in light. Let one paw crossing from shade into sun establish how small the player is. Skip the introduction on retry. |
| 3.60–8.00 | A mossy limb narrows into the distance. Near leaves sweep past faster than the trunks beyond. A fast, uneven patter locks the paws to the ground. | Use the difference in apparent speed between near bark and far trees. A steady camera can still feel fast. |
| 8.00–9.56 | A glance down exposes the drop. The view gathers itself before take-off. | Reveal the landing and show the branch loading under the squirrel before commitment. Keep steering visible. |
| 9.56–12.16 | Both forelegs stretch into empty space. The tapping drops away into a low rush. The receiving branch grows between the paws. | Let the sudden absence of footfalls sell flight. Keep the landing visible between the forelegs in the default first-person view. |
| 12.16–14.30 | The limb yields, the eyelids close, then the view opens onto a descent. In the supplied file, the limb is still visible at 12.76 and the new trunk at 12.86. | Keep the small settling motion. During play the camera must travel continuously and show the real destination. |
| 14.30–17.30 | A low burst through orange leaf litter passes a log and ferns. Sharp crunches replace padded contacts. The acorn is already visible by about 16.5. | Each surface needs its own contact sound. Wind can move debris away from the line of travel. |
| 17.30–21.30 | A long, quiet inspection. The paws reach, turn the acorn and briefly eclipse it. Light rolls over the shell while the scales on its cup remain rough. | Study the moving highlight and grip in a separate close-up. Keep the normal run moving. |
| 21.30–23.65 | The woodland bed recedes. A sharp call and an upward glance reveal a dark hawk against bright sky. | Silence can announce a change. Use shape and motion as redundant cues if the phone is muted. No forced head turn. |
| 23.65–27.25 | A whip down, sprint and rapid vertical scramble. Around 25.3 the trunk tapers towards the sky. A blink at 26.0 skips part of the ascent. | The **25.33 s** view is the best climbing reference. Let the outer trunks frame open sky. Keep the central bark sharp enough to steer. |
| 27.25–30.00 | The acorn joins the cache, the hollow glows, the view returns to the same opening and the eyelids close. Close breathing replaces the frantic impacts. | Give the player a visible consequence for a successful trip. End with the next route already in sight. |

### How it was built

| Evidence in the source | Why it matters in real time |
| --- | --- |
| [Bark](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/tex_bark.py#L1-L10) separates large ridges from close grain. [Branches](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/geo_trees.py) grow recursively. [Leaves](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/tex_leaf.py#L1-L12) have different ages and a vein mask. | Build an original tree kit offline. Let geometry carry silhouettes, painted or generated normals carry grain, and a shared material vary the age of leaf clusters. Keep physical scale consistent. |
| [Paw geometry](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/geo_paw.py) includes a shaped forelimb, joint weights and grouped fur. [The scene](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/scene.py#L75-L95) moves the landing limb and its moss together. | A convincing paw needs a wrist, spreading digits, planted claws, shoulder compression and release. Move attached moss with the wood. A close chase view also requires a detailed back, hips, hind feet and the entire moving tail. |
| [The leap](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/film.py#L83-L87) stretches **0.655 s** of ballistic travel over **2.60 s** of screen time. Two cuts at 12.80 and 26.00 hide under blinks. | The film gets nearly four times as long to show a leap. Start with a short real-time crossing. Give the player time to choose **before** launch. |
| [Camera and render setup](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/README.md) uses Blender Cycles, a wide fisheye view, focus changes, motion blur and linear imagery. [Sampling](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/render.py#L10-L17) varies from 26 to 56 samples per pixel. | Spend quality where the player looks. Prepare indirect light and textures in advance. Retain changing sunlight, paw shadow and wind response in Metal. |
| [Finishing](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/post.py#L30-L44) can consult neighbouring images on both sides of a frame because the eye path is known. Dust, glare, eyelids, tone mapping and grain follow. | A live camera cannot see future player inputs. Use current depth and stable mipmaps first. Test any history-based filter against thin branches and fur in motion. |
| [Sound](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/audio.py#L92-L119) uses the timed contacts, material and spatial position. [A change in the mix](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/audio.py#L26) precedes the threat. | Trigger original sound variations from actual contacts. Mix wind, feet, canopy and warning separately. Reserve quiet for anticipation. |

At the author’s **16 s per frame** on an M3 Pro, 900 frames take about four hours. A live 60 fps frame gets **16.67 ms**. The ratio is about **960 to 1 in time available**, across different machines and workloads. It is neither a chip benchmark nor an estimate of how long a port would take. At 120 fps the interval falls to **8.33 ms**. That doubles the ratio to roughly 1,920 to 1. Use the 25.33 s scramble as the [first motion reference](#12-development-plan).

### What the source actually computes

I checked the current public commit against the film study and read the source without running the renderer. The links below pin that revision. The important distinction is **where detail is needed, how it moves and what the camera can hide**.

| Production step | Evidence | What changes for a player |
| --- | --- | --- |
| Build and render | [make.sh](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/make.sh#L9-L38) orders the generators, then the performance, light tables, rendering, finishing and encoding. [bl.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/bl.py#L101-L107) selects GPU Cycles via Metal, up to seven bounces and guided Open Image Denoise. [render.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/render.py#L10-L26) writes half-float colour and a distance pass. | The source already uses Metal as a compute backend. The native game needs a different rendering algorithm. Reuse the distinction between expensive preparation and cheap playback. |
| Space and scale | [world.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/world.py#L1-L11) and [geo_consts.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/geo_consts.py#L4-L16) share positions and curved branch axes in metres. [meshlib.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/meshlib.py#L13-L30) transports local frames along wood. | Use a single physical description for the mesh, branch solver, planted paws and camera. A one-centimetre mismatch is visible at this scale. |
| Relief | [noise.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/noise.py#L6-L48) provides tileable frequency bands. [tex_bark.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/tex_bark.py#L7-L74) links plate cracks, fibres, worn crests and colour. [geo_hero.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/geo_hero.py#L17-L57) displaces actual wood. [mats.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/mats.py#L4-L31) adds finer relief and a moss mask. | Split one measured surface across silhouette, contact shape and fine shading. Avoid counting the same ridge twice in the mesh and the normal map. |
| Leaves and woodland | [leafshape.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/leafshape.py#L9-L28) drives both outlines and atlas coordinates. [tex_leaf.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/tex_leaf.py#L43-L92) varies condition and veins. [geo_trees.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/geo_trees.py#L79-L86) uses a simpler blade for distant oaks. [stage.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/stage.py#L44-L69) deliberately keeps sightlines and sunlight clear. | The clear gaps are designed. Preserve those openings through every level of detail and from both sides of the fork. |
| Close ground | [geo_floor.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/geo_floor.py#L75-L87) builds moss shoots. [floor.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/floor.py#L27-L34) places litter and moss selectively. [soil.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/soil.py#L31-L52) shapes a 0.72 m patch at 1.25 mm spacing around known paw and nut positions. | The film can dent the ground before the paw arrives. The game needs a local compressible layer that responds to the actual landing. |
| Animal | [geo_paw.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/geo_paw.py#L43-L69) places rooted, clumped fur. [pawpose.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/pawpose.py#L14-L49) solves shoulder, elbow and toes. [rig.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/rig.py#L37-L59) splits fur into three moving groups for blur. [extras.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/extras.py#L68-L98) supplies a curled tail and a separate shadow body. | The coarse body is hidden from the camera. A chase view exposes everything it omits. Budget the whole animal, especially the rear feet, hips and tail root. |
| Movement and timing | [film.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/film.py#L57-L86) constructs strides, a leap and a decaying bounce. [scene.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/scene.py#L32-L95) animates plants, changes detail at known frames and temporarily moves the acorn 30 m out of sight. [audio.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/audio.py#L107-L145) uses the same contact schedule. | Calculate actual contacts, possession and bending. Let those events drive shading, sound and animation. Test the same moment from the side. |
| The cache | [geo_pile.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/geo_pile.py#L26-L52) settles a pile using rigid bodies at enlarged scale. The build asks for 11 acorns. | A prepared pile is sufficient for the background. In the optional delivery study, the nut needs a continuous hand-off and a real collision with its resting place. |
| Light and finishing | [air.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/air.py#L5-L21) handles aerial perspective. [sunmap.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/sunmap.py#L7-L11) prepares a light-space view of the hole. [lut.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/lut.py#L7-L20) exports two colour transforms. [post.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/post.py#L194-L207) orders the final operations. | Reserve scattering and focus effects for the small spaces where they matter. Colour and contrast have to hold from the dark nest to open sky. |

#### What the counts mean

I calculated these figures from the generator parameters. They describe the detail available across the set before visibility and shading are considered. Measuring the actual workload requires a running renderer.

| Film detail | Source scale | Practical inference |
| --- | --- | --- |
| Running limb | [geo_hero.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/geo_hero.py#L47-L55) uses about 2,700 axial rows, 330 points around each. Approximately 891,000 vertices and 1.78 million triangles if triangulated. | Keep a dense strip near a planted paw. A distant taper needs few vertices. |
| Moss on wood | [5,200 + 1,500 + 5,200 placements](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/stage.py#L96-L101), each with 95 shoots of 20 quads. That represents **22.61 million quads** before culling, excluding the ground. | Instancing saves duplicate data. It does not remove the cost of shading, small triangles and overdraw. |
| Forelimbs | [geo_paw.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/geo_paw.py#L62-L69) generates 98,000 four-point hairs per side. Each side samples 3,600 clump centres and gives roughly 7% of roots guard-hair treatment. | Preserve direction, clumping, guard hairs and light at the contour. Match the projected appearance as the camera moves. |
| Leaf blade | A near template uses 24 × 4 quads before the stalk. A far one uses 4 × 2. The eight atlas cells encode ageing, with a separate vein map. | Larger leaves need curved edges and different front and back responses. Small leaves need stable coverage. |
| Acorn | [Shell and cup](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/geo_floor.py#L157-L168) use a nominal 26.2 mm nut length and 210 scale centres across the cup. | Fine relief belongs in a bake except where it cuts the outline in the close-up. |

#### Useful optical clues

- The [equisolid camera](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/stage.py#L82-L84) uses 21 mm with a 36 × 20.25 mm sensor. Its projection gives roughly **101.5° horizontally and 55.8° vertically**. The 180° fisheye setting limits the light cone. The sensor crops the usable view. A normal 101° perspective projection will distort the edges differently.
- The motion track is prepared at 480 Hz, then sampled at three instants per 30 fps frame. The shutter fraction of 0.42 in [scene.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/scene.py#L69-L78) means about **14 ms** exposure. Using 14 ms in live 60 fps gameplay would smear almost a whole frame.
- The [temporal clean-up](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/post.py#L40-L50) can consult up to three earlier and three later frames. It rejects large viewpoint changes and downweights inconsistent depth and colour. It is allowed to use no neighbours at all.
- The [final branch switch](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/scene.py#L87-L95) follows frame numbers. The game needs continuous transitions under arbitrary reversal. Freeze a camera directly at a detail boundary and orbit in both directions.

### What we hear when the branch gives

The film’s [audio generator](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/audio.py#L1-L7) synthesises a 30-second stereo mix at 48 kHz. The same motion track drives the camera and soundtrack. Its [final mix](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/audio.py#L190-L197) groups five layers of ambience, birds, the hawk, close sounds and rushing air. The supplied MP4 contains the finished stereo track. Individual layers can be traced in the source, but cannot be measured separately in this file.

| Trick in the film | What to keep for Nutty |
| --- | --- |
| [Claws, moss and litter](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/audio.py#L34-L44) use short, unevenly spaced ticks, a softer pad impact and a different texture for each surface. [Footfall timing](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/audio.py#L108-L117) can invent hind feet in a gap and suppress ordinary steps at the known landing. | Use events from all four actual feet. One paw strike can contain several tiny claw contacts. Avoid a second generic landing sample on top. |
| [Take-off and impact](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/audio.py#L125-L132) put the first creak at 9.62 s. A separate landing starts at 12.155 s. Five claw clusters arrive 0, 12, 31, 52 and 85 ms later. The leaf envelope follows the 3.1 Hz bend. A creak sounds at +50 ms, then plays backwards at +300 ms. | Separate impact, grip, flex and leaf shake. Record the wood loading and unloading independently. The film layers a creak over a bend. The wood stays intact. A crack in the game needs a physical cause. |
| [Forest sources](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/audio.py#L65-L88) have positions, a moving listener, propagation delay and different reflections for the wood and the hollow. [The exterior mix](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/audio.py#L92-L105) filters the forest as the head moves inside. | Keep the robin in its tree as the player circles. Keep its phrase going behind the lip while the acorn strikes the floor nearby. |
| [Breath, heart and rush](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/audio.py#L146-L175) change with the scene. [Bird suppression](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/audio.py#L21-L27) follows a known threat. | Let effort and relative air speed drive breathing and rush. Night needs its own recorded woodland, with long quiet intervals. The film supplies no night reference. |

#### Measured landing in the supplied MP4

I decoded the AAC stream directly to 48 kHz stereo floating-point samples in memory. Each row covers 150 ms. RMS is the square root of mean sample power across both channels, expressed in dB relative to full scale. The last column shows the level change after averaging left and right to mono.

| Time in seconds | Moment | Stereo RMS | Change in mono |
| --- | --- | --- | --- |
| 12.000–12.150 | Final approach | −15.58 dBFS | −3.16 dB |
| 12.155–12.305 | Impact and grip | −12.74 dBFS | −0.22 dB |
| 12.305–12.455 | First rebound | −18.66 dBFS | −1.04 dB |
| 12.455–12.605 | Settling | −19.26 dBFS | −0.92 dB |
| 12.605–12.755 | Tail of the sound | −21.91 dBFS | −1.71 dB |

On a 10 ms grid from 12.00 to 12.60 s the strongest window begins at **12.16 s**. The first 150 ms of impact lose only 0.22 dB in mono. The approach loses 3.16 dB. The initial impact also measures **5.92 dB higher in RMS** than the following interval. Keep the first contact audible on a single speaker and let the sound fall away quickly enough to hear the wood answer. These values describe this particular mix. They set no loudness target for headphones or the phone.

The [woodland sound plan](#08-woodland-sound-day-and-night) translates that timing into an interactive landing and defines a separate night reference.

### Brightness measured in the supplied MP4

The values below are the 5th, 50th and 95th percentiles of the original 8-bit luma plane, decoded at full size without resizing. The file is tagged limited-range BT.709. Nominal black is 16 and white is 235. These display code values include the video transfer curve. They cannot be used directly as lighting intensities.

| Seconds | Frame, zero based | Moment | P05 | Median | P95 |
| --- | --- | --- | --- | --- | --- |
| 2.50 | 75 | Looking out | 19 | 65 | 203 |
| 5.00 | 150 | Moss run | 35 | 81 | 167 |
| 10.50 | 315 | Reaching across open air | 43 | 82 | 148 |
| 12.17 | 365 | First contact | 51 | 85 | 144 |
| 12.50 | 375 | Settling on the limb | 40 | 84 | 147 |
| 17.50 | 525 | Acorn on the floor | 21 | 59 | 137 |
| 20.00 | 600 | Shell in the paws | 33 | 77 | 147 |
| 22.50 | 675 | Sky | 56 | 153 | 217 |
| 25.33 | 760 | Vertical scramble | 64 | 136 | 182 |
| 28.00 | 840 | Cache | 19 | 55 | 184 |

The nest and sky should feel like different light environments. A metering system that always drives the median towards the same grey will flatten them. Compare similarly framed crops in a matching output encoding. Portrait compositions carry different amounts of sky, so a whole-frame histogram alone cannot pass or fail a scene.

### Measured colour references

These are medians of each decoded RGB channel in a 25 × 25 pixel square. Coordinates start at the top left of the 1920 × 1080 frame. They describe the finished, lit image. Painting these values straight onto a mesh would bake the lighting in twice.

| Time | Pixel centre | Patch | RGB hex |
| --- | --- | --- | --- |
| 2.50 | 1257, 393 | Lit lip of the hollow | `#DCD4C4` |
| 5.00 | 1035, 519 | Moss on the run | `#6B710F` |
| 5.00 | 753, 897 | Pale passing bark | `#989282` |
| 17.50 | 636, 480 | Moss in sun | `#7F850E` |
| 20.00 | 987, 564 | Warm acorn shell | `#764B29` |
| 22.50 | 993, 621 | Open sky | `#CDD3DB` |
| 22.50 | 1005, 420 | Bird silhouette | `#2B2C2D` |
| 28.00 | 696, 597 | Straw in direct light | `#D6A77F` |
| 28.00 | 1416, 252 | Deep hollow wall | `#150B07` |

The strongest separation is the bird against the sky. The shell is close in value to the surrounding fur. The film rescues it with a moving highlight, focus and stillness. At climbing speed, give an important object a clear outline and a quiet background first.

### The portrait problem

A centre crop from 16:9 to 9:19.5 at equal height retains only **26% of the width**, about 498 of the original 1920 pixels. At 10.5 s that would lose much of the outstretched forearms. Compose in portrait from the start. Hold the next fork above centre, keep the tail clear of it and let the sky occupy the top of the frame. Check a short, wide phone as well.

Use **5.00**, **10.50**, **17.50**, **20.00**, **22.50** and **25.33 s** to review surface speed, depth, scale, handling, silhouette and ascent respectively. Review each in motion as well as paused. A convincing still can conceal sliding paws, flickering leaves or an unreadable turn.

The public revision examined had no top-level licence file or explicit reuse grant in its README. Keep its scripts as research references. Create original game materials, models, sound and motion.

---

## 03 What OpenGame adds

**Borrow the production method. Keep the game native.** [OpenGame Create](https://opengame.io/create) is a guide for people building and publishing browser games with coding agents. For Nutty, the valuable parts are how to specify a small playable scene, compare it against a visual reference and improve it through repeated play.

Public pages checked 22 December 2026. The guide’s sample prompts ask an agent to install tools, set up an account workflow and deploy. Those are examples on the site. No setup, installation, sign-in, asset order, hosting or publication was performed.

### What the page offers

| Area | What is on the site | Decision for Nutty |
| --- | --- | --- |
| Start | Different prompts for a new browser game and an existing project. A coding agent does the work locally. | Start from a written description of a single ascent. The project already has its platform and art direction. |
| Models | The team favours Claude for games and recommends Astra or Sol among OpenAI models. It offers informal guidance about effort settings. | Treat this as editorial judgement. Neither the site nor this film is a controlled comparison of native iOS games. Judge a candidate by the same playable route on the same phones. |
| Engines | Three.js is its suggested entry point. Other examples include editor-based engines and Kaigen. The [engine documentation](https://docs.opengame.io/engines/overview) explains the supported web exports. | Swift, MetalKit and Metal are the shortest path to evidence about touch, tilt, GPU cost and sustained speed on an iPhone. A web prototype would leave those questions open. |
| Visual production | Examples start from a video or coherent concept art, then create assets and clean up pivots, size, topology and animation in Blender. | The film already supplies a visual target. Build a small set of original assets with measured scale. Compare them from the actual player camera. |
| Sound | The guide stresses sound early. Some sample projects use an external service for finished effects. | Compare a clean pass, a scrape and a blocked turn on phone speakers. Repeat in daylight and at night. Keep the original or cleared recordings local. |
| Iteration | The examples include a short game brief, one job at a time, camera-matched comparisons and play after each change. | Keep the world seed, camera, input recording and device constant. Change a single variable. Test the result from a fresh start and a retry. |

### What deployment actually means

[OpenGame’s overview](https://docs.opengame.io/overview) describes a private preview for each uploaded release, a game page, discovery and an SDK for player identity, events, achievements and scoring. Private preview still means uploading the build. The native plan requires none of these services.

- The [packaging guide](https://docs.opengame.io/guides/packaging) covers static browser exports. The [limits page](https://docs.opengame.io/reference/limits) requires a root `index.html` and lists `.ipa` among rejected file types. A native iPhone archive cannot be submitted through that route.
- Mobile support there means browser controls and layout. Desktop play is also part of the documented workflow. It would need a distinct renderer, input design and performance checks.
- Its standard bundle limits include 4 GiB zipped and 5 GiB unpacked. These are upload limits. They say nothing about working memory or frame time on an iPhone.
- OpenGame’s restrictions on ads, payments and account prompts belong to that platform. No business model is assumed for Nutty.

A playable web teaser could be a separate project later. It would share a brief and original source art where suitable. It would not validate Metal performance. There is no reason to maintain two games during the first experiment.

### What the Astra example proves

OpenGame links to [fal’s Astra walkthrough](https://fal.ai/learn/tools/how-to-build-a-game-with-gpt-6-astra). Its author describes an indoor browser stealth game with rules, sight checks and a camera written by the agent. Other models supplied art and objects. The author reports an offline HTML checkpoint with some assets complete. The article is from an asset provider and illustrates its own workflow.

That example gives a useful division of work. A coding agent can be asked to own simulation, asset checks, replay and rendering changes. The quality evidence is the build, the recording and the measurements. Nothing in the article demonstrates the supplied forest, native Metal performance or a particular budget for Nutty.

### A workable review cycle for this project

| Future pass | Question | Evidence to keep |
| --- | --- | --- |
| Play | Can someone read a solid branch, tilt round it and reverse for the next one? | First-person attempts, last safe lean and the player’s explanation of a miss. Compare chase later. |
| Look | Could the coat, light and bark pass for a photograph at phone size and in motion? | Identical camera positions in both variants. Compare the moss run, silhouette against sky and acorn handling. Hide which version is newer. |
| Motion | Do the animal, tree and sound agree? | Side and rear playback of take-off, measured grip drift, impulse, branch flex and the next planted paw. Repeat at full speed with sound off. |
| Listen | Can someone hear a twig split and tell night from day? | Match the route and playback level. Hide the picture, test on the phone speaker and headphones, then check the precise sound against the visible impact. |
| Weather | Does the same patch behave, look and sound different after a shower, leaf fall or thaw? | Replay the same approach. Compare a wet paw, displaced leaf and loaded branch at different graphics settings. Record what changed the result. |
| Cost | What did the change cost under the thickest leaves? | Same device and route, frame-time distribution, thermal state and a GPU capture. Change back if clarity or responsiveness got worse. |
| Repeat | Does it still work after the first run? | Cold launch, immediate retry, interruption, fresh neutral on resume, both hands, motion unavailable, Reduce Motion and muted audio. |

### Brief for a future Astra session

Use only after a separate decision to start implementation.

> Work on the authorised phase of the single-oak trial only. A squirrel climbs automatically in portrait first person. Tilt steers around four solid branch collars. Use the native Swift and Metal plan, with a fixed course, supported height and instant retry. Prove the feel first. Show the forepaws holding photographic bark in sunlight, the weight of a scrape and a clean dodge. Measure sustained 60 on the same physical phone and build. Then try 80, and assess 120 separately if supported. Report what failed. Keep it offline.

Follow the [development plan](#12-development-plan). Consult the [Metal tests](#05-native-iphone-and-metal-plan), [visual references](#06-making-the-woodland-look-real), [physics](#07-weight-grip-and-flight) and [woodland sound](#08-woodland-sound-day-and-night) for the current phase. Defer the [seasonal checks](#09-weather-and-seasons) and [wildlife checks](#10-wildlife-at-the-edge-of-the-climb) to step E.

**Scope stays small.** No second engine, external asset service, launcher, account system, social platform, trailer pipeline or publishing work is needed to answer the first question.

---

## 04 Nutty

**Look up. Run. Dodge the next branch.** You are a red squirrel sprinting up a trunk. The bark races down past your forepaws. A thick limb juts out on the left. Steer right, skim its edge, then cut back through the next opening. Most of the run should feel exactly this simple.

**Phone feedback · 23 December 2026 · plan only.** Make the main climb endless. Keep the [18 m oak](#nutty--how-to-play-build-and-check-it) as a repeatable practice course and performance test. The current app stops there. All changes below are proposals. The [historical comparison](#01-the-squirrel-game-from-early-ios) separates the early iOS game from the ideas here.

### The run

- **Stay on the tree.** Automatic climb, first person, portrait. Tilt around the full trunk. Return to neutral to hold your new line. Show the solid collar at a branch base and the open bark beside it. Leaves can brush past without costing a hit.
- **Choose a line.** A short trail of acorns bends around the outside of a fork. The inside gap is easier. From both lines the next choice is visible in time. Sometimes the best move is to leave the last acorn behind.
- **Keep climbing at the crown.** Follow a rising bough to a short automatic leap or run across touching limbs. See the landing before committing. Carry the score, hearts, unspent Fireball, pace and tilt calibration across. No results screen, loading break or jump button.
- **Beat your previous run.** Keep one main number, metres climbed. Give the previous best a small tick beside the height readout as it approaches. Let it slip below as you pass. Keep the view of the bark open. On the final loss show cause, metres, prior best, trees reached, acorns and one-tap retry.
- **Keep it smooth.** [Aim near 90 fps](#05-native-iphone-and-metal-plan) where supported. Try 80 on iPhone ProMotion and keep 60 as the fallback. Keep physics at 120 Hz. [Test the tree in motion](#06-making-the-woodland-look-real), especially where a moving paw crosses a deep furrow and leaves cast broken light.

### What to collect

These numbers are starting points for a playtest. Everything activates by contact. Keep tilt as the only action during the climb.

| Find | Proposed effect | What the player sees or hears |
| --- | --- | --- |
| Acorns | Three to five in a short curve. Each counts once. A complete group earns one extra acorn. Save a separate acorn best so a short, skilful run can still set a record. | Real cups, polished shells and a contact shadow. A light shell tap rises through the group. Leave the safe way visible without a trail. |
| Heart | Restore one of three hearts. At full health it counts as one acorn. | A heart-shaped red seed pair and a soft double beat. Show the filled heart at the screen edge. |
| Speed | Build towards 1.25× for up to three seconds including the ease in and out. Another pickup refreshes the time, with no multiplication. Keep steering responsive and collisions live. | A swept pair of winged seeds. Faster footfalls and air, a short shrinking mark at the edge. Keep the lens stable. |
| Fireball | Carry one charge until the next square hit on a blocking branch. Punch through once with no heart loss and keep the line. A graze leaves the charge intact. A spare converts to one acorn. | A glowing ember in a split husk. At impact, expose pale torn fibres, send a few chips outwards and play one sharp crack. Keep the gap visible. |

Fireball is a deliberate moment of fantasy. The woodland still responds physically. It clears the obstruction in the running line. The trunk, supporting limb and landing stay intact. No spreading fire, firing button or combat. Make each pickup recognisable by shape when muted or viewed in greyscale.

**Three hearts to start.** A scrape costs speed. An unprotected direct hit takes one heart and cancels Speed. If a heart remains, catch a real hold below the branch, show the open side, then climb again. Give the player a clear steering interval. Charge the same blow once. A Fireball resolves before heart loss. Reaching zero hearts ends the run. On the first route every transfer has reliable support, so missing an optional reward never causes an instant fall. Test gaps with a lower catch before adding harder transfers.

**Keep the screen quiet.** Show metres and a compact row of hearts. Speed and a held Fireball each get a small mark while active. Show the acorn tally briefly on collection. On pause freeze pickups, wind and clocks. On resume settle tilt, count in and restore the same view. Keep the current quick retry. Store the existing oak best separately from endless records by difficulty.

### One hand

| Candidate | Behaviour | Watch for |
| --- | --- | --- |
| **Tilt, default** | Tap Start climb. The usual hold of the last second is neutral, with no holding still. Use a 2° dead zone and full turn near 15°. Steer by rate. Offer recentering while paused. | Check drift, direction reversal, reclined play and both hands. Pause on motion loss. |
| Thumb drag, available now | Drag left or right across the bark. Release to brake. Test small thumb movements near the edge. | Keep system gestures clear. Check that a player can complete every crossing without motion sensors. |

Both feed the same turn demand. Holding right always moves towards screen right while attached. Do not reverse the input when the camera crosses a seam. During a committed jump keep the receiving limb in view. Preserve the steering sign and tilt calibration on landing. Let the feet take the load before steering builds back up on clear bark.

### Two views after the endless climb works

| View | What the player sees |
| --- | --- |
| **Eyes · default** | Look up along the trunk, pitched just enough towards the bark to judge the line. Front claws enter the bottom corners on contact. The next solid branch and its open side dominate the view. Let bark motion convey speed. Keep head bob slight and avoid rolling the screen. |
| **Chase** | Pull behind and slightly above the shoulders. Keep the chest near 65% of screen height. Show the whole animal and the upcoming turn. Frame the tail clear of the gap. |

Tap the camera icon to switch during a run. At a branch, in flight or on a difficult landing, keep the request pending until both views have clear space. Show the pending state on the icon. Another tap cancels it. Leave a clear stretch between branch groups for the switch. The pause menu offers the same choice. Remember the last applied view. No camera change should release a held turn, move a paw, replay an impact or reset the score.

Keep the selected view through a tree crossing. No forced cuts, wildlife close-ups or sudden turns to look at a bird. With Reduce Motion keep the perspective steady, remove bob, avoid speed zoom and switch views on clear wood without a sweeping camera move.

### Different trees change the line

Prove the transfer between two differently shaped oaks first. Then compare [an old spreading oak, a leaning oak at the edge of the wood and a storm-damaged tree](#16-fur-wind-and-woodland-variety). Follow with a pine and then birch. Keep a natural chestnut coat, cream chin and dark feet against all three kinds of bark.

| Tree | How it plays | What gives it away |
| --- | --- | --- |
| [English oak](https://www.woodlandtrust.org.uk/trees-woods-and-wildlife/british-trees/a-z-of-british-trees/english-oak) | A broad, uneven trunk and heavy side limbs. Early gaps are wide. Later collars invite a long sweeping turn. | Deep furrows, lobed leaves, a dark branch base and a short woody claw bite. |
| [Scots pine](https://www.woodlandtrust.org.uk/trees-woods-and-wildlife/british-trees/a-z-of-british-trees/scots-pine) | A straighter stretch for short changes of direction between staggered tiers of branches. Leave a clear passage in every tier. | Orange-brown plates higher up, needles in the wind and persistent winter cover. |
| [Silver birch](https://www.woodlandtrust.org.uk/trees-woods-and-wildlife/british-trees/a-z-of-british-trees/silver-birch) | A narrower trunk with offset forks. Limit the turn rate so the reduced radius cannot spin the view. | Pale peeling bark, dark markings and finer twigs. Check dark branch edges against snow. |

Use actual local bark and [weather](#09-weather-and-seasons) for grip. A rough crack may hold when a wet leaf slides away. One tree species can appear at any difficulty.

### Crossing to the next tree

Show the destination trunk above and to one side for at least **1.5 seconds before the last safe choice**. Steer onto a rising limb. A broad, overlapping bough provides the easy route. Show its unbroken surface and the bark of the next trunk together. On selected forks a short gap offers a faster line. Leave the easier connection visible. Both lead back to upward running.

On a continuous connection, run paw by paw from one support to the next. For a gap, the hind feet push, the supporting limb unloads and the receiving branch bends on contact. A short jump can become a pull-up or a lower catch. The [physical flight](#07-weight-grip-and-flight) decides the outcome. Wind can affect it. No extra timing gesture.

Keep the destination in frame. Carry direction and speed across the join, then leave at least one second of clear climbing before the next warning starts. Every legal approach has a way across. At the first crossing make the leap automatic from a wide take-off, with a lower overlapping bough in reach. A cautious player can stay on connected wood throughout.

**Make the forest last.** Prepare the next landing and a spare connection before the choice appears. Use a tested overlapping bough if a generated leap fails its reach or visibility checks. Vary time on the tree, slope, species, direction of transfer and branch clusters. Let the woodland rise, dip and turn along a hillside. Each tree has its own believable height. Never end the run because a generator ran out of wood.

**Score fresh metres climbed.** On each new trunk start at the first secure landing. Add only the highest supported vertical gain above that entry on resting wood. Keep the sum from finished trunks. Horizontal travel, falling, free flight and wind earn zero. A lower catch on the current tree leaves its previous high point in place. A return to an earlier section cannot claim it again. For example, climb 24 m, land 2 m lower on another oak and climb 6 m. The display reads 30 m. Slip 1 m and regain it. It still reads 30 m.

### Easier or harder

Choose before starting. These are first tuning values, relative to a comfortable Standard run. Measure warning time from a continuously visible cue to the **last input that still works**, including the animal’s turn and grip limits.

| Setting | Climb pace | Branch pattern | Minimum dodge warning |
| --- | --- | --- | --- |
| Easy | 0.8 × | Wide gaps, single branches and long recovery stretches. Broad tree connections. | 1.3 s |
| Standard | 1.0 × | Staggered branches, occasional reversals and an optional short leap. | 1.1 s |
| Hard | 1.15 × | Closer pairs and tighter lines. More frequent changes of direction. | 0.9 s |

Keep the same gravity, claw reach, steering direction, contact shapes and wildlife behaviour. Reject a pattern if the second branch cannot be avoided from a valid first dodge. On wet bark, in deep snow or when the crown is bare, preserve an attainable line in both views. Test muted.

### How a long run gets harder

Keep the first two dodges familiar. Vary the next groups and the approach to the crown. Start with single turns, then a return turn, a pair that rewards holding the line and a choice between a wide gap and an acorn detour. Follow a tight group with a clear stretch. Once the minimum warning is reached, change the pattern and tree shape. Keep the time to react.

Avoid offering a heart after every mistake. Test one on the second tree, then space later chances so a player who ignores the branches eventually runs out. Keep hearts off blind corners and leave room to dodge after collecting. A new run gets a fresh sequence. Retain the same opening for teaching and a fixed seed for verification.

### First minute to try

A sample route for tuning at Standard pace. The timestamps describe a clean run. Trigger cues from position and remaining decision time.

| Time | What happens |
| --- | --- |
| 0–8 s | Read a broad opening and follow the first acorns. Turn back for the next fork. No tutorial panel. |
| 8–13 s | Choose the easy gap or a curved trail around a cracked stub. A player who took a hit can recover. Pass 18 m and keep going. |
| 13–20 s | Spot the next trunk. Take an easy crossing near 24 m. Feel the launch, the quiet in the air and the first weight on new bark. |
| 20–32 s | Pick up a heart on clear wood. Try Speed on an open run with a broad bend. A second crossing can be a short run along touching branches. |
| 32–45 s | Find Fireball before a split limb. Stay straight to break through or dodge and save it. Both exits lead to open bark. |
| 45–60 s | Read a new combination, with a trail tempting a longer turn, another crown and a chance to pass a previous best. Keep going after the minute. |

Later, try one optional goal between runs, such as reaching three trees without losing a heart. Test whether players willingly restart before adding longer progression. Keep story, delivery, a mist race, shops, online competition and paid retries outside the first [development phases](#12-development-plan).

### Practise the fork you missed

**Optional experiment.** Keep **Retry** as the main action. After a run ends on a branch, offer **Practise this fork** beneath it. Start on the last clear stretch before the turn. Restore the approach speed, heading, wind and branch positions, settle tilt and hand control back early enough for the full warning. If the lead-in is too short, start one fork earlier. Keep practice separate from records, hearts and earned acorns. A fresh attempt always starts at the base.

Try this first on the 7.6 m reversal. After a miss, let the player see a small strip of unwrapped bark showing their path and the side of the limb they clipped. Centre the strip on the impact so a turn through the wrap stays continuous. Keep this off the live view. Test the practice button on its own before adding the strip.

The useful result is a player correcting the turn on their next full climb. Compare that with a normal restart. Drop the extra screen if it slows down retries or if people only learn to pass from the practice start.

### Ideas to keep after the first phone trial

**23 December 2026.** First try two or three trees in a minute, an inviting detour, a clean jump and a branch bursting into splinters. Keeping the player looking up takes priority. Save the following for separate trials once that minute earns a retry.

| Later idea | What to try |
| --- | --- |
| Personal records and friends | Keep local lifetime metres, trees crossed, acorns, clean dodges, hits and longest clean stretch. Try optional Game Center friends’ marks next to the height readout. Keep offline runs available. |
| Challenges | Offer one at a time, such as completing two trails on different trees in one run. Put progress between runs so the bark stays clear. |
| Earned rewards | Let acorns unlock natural coat variations first. Consider another squirrel species after its movement and scale have references. Keep ranked runs comparable. Leave a shop for a separate decision. |
| Shield | Try a single protected hit with a slowdown only if testers need another recovery option. Distinguish it from a heart refill and a Fireball that breaks the branch. |
| New stretches | Try wet oak in shadow, frost on a high exposed limb and a quiet patch of old fire-scarred wood. Give each a distinct grip, sound and warning before the footing changes. |

---

## 05 Native iPhone and Metal plan

**Can the player see the gap and tilt through it at speed?** Prioritise a steady response and detailed bark at native resolution. Try MetalFX Temporal only if the phone cannot hold that. Aim near 90 fps where the screen allows it. Compare 60 and 80 fps on the same dry oak on iPhone ProMotion. Keep 120 optional. The [development plan](#12-development-plan) sets the exact route and pass criteria. Camera changes, landings and the full forest below describe later work.

Budgets and trial sizes below are proposals. The [prototype log](#development-checkpoint) records measured Mac results separately. Physical iPhone timing remains open. An earlier Opus 5.6 review of the initial plan identified visibility, taper, hand position, landing and frame pacing as risks. The source study adds two more. The [film](#02-why-the-forest-in-the-film-feels-real) hides much of the animal and has access to future frames. Neither assumption works during play.

The [wind build](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Wind/README.md) uses MetalKit on mobile. Camera rays intersect the surrounding crown 36 m from its centre. The sun stays at infinity and clouds drift overhead. The shader bends the outer wood and leaves. Close shadows follow the near wood and 16 light maps supply moving leaf shade. On Mac, CAMetalDisplayLink supplies the drawable and an estimated presentation time. The view can change the interpolation time by at most 1.875 ms while keeping both endpoints fixed. The input queue uses 120 Hz deadlines independently. [Compare presentation methods](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/ViewPulse/README.md) and [trace how a turn reaches the screen](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/ClockBase/README.md).

The [wind build](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Wind/README.md) took 12.86 ms of GPU work at p95 over 20 minutes at a 60 Hz request and 8.09 ms in a shorter three-minute 120 Hz check. Both exceed the proposed GPU budgets. The tests were offscreen on an M3 Pro. The [installed build](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Session.swift) starts at 60 Hz with a manual 120 Hz choice on fast displays. These offscreen timings cannot establish a sustainable rate on the phone.

### Choose a narrow target

- **[Native Swift and Metal](#11-engine-languages-and-tools).** The [current source](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Metal4/README.md) uses Metal 4 on supported devices and retains the original queue for comparison. Test the two paths on the same phone with MetalFX off first. Portrait iPhone, [MetalKit’s MTKView](https://developer.apple.com/documentation/metalkit/mtkview/) for the drawing surface, native settings and accessibility. Give input, simulation, sound and presentation a shared clock.
- **Adaptive by default during play.** Prefer a rate near 90 fps if it holds at the chosen visual quality. Test 80 first on ProMotion iPhones. Keep 60 as the baseline on ordinary screens and the fallback under pressure. Only test 120 with spare capacity. Use one rendering clock. Keep Apple TV at its supported output. Slow the idle menu.
- **First physical test.** Start with the [iPhone 17 Pro Max](https://support.apple.com/en-gb/125091) used for installation. The [16 Pro](https://support.apple.com/en-gb/121031) remains a size comparison. Try a standard [iPhone 13](https://support.apple.com/en-gb/111872) as a lower-end comparison if available. The build targets iOS 17 or later. The oldest supported phone remains open.
- **One reproducible course.** Freeze the 18 m oak, initial pose, lighting, surface and inputs. Add a full turn for the seam test. Keep transfers, weather and the separate hollow study out of the initial run.
- **Offline first.** Store the best result, preferences and versioned replay locally. A fresh install should reach the first climb in aeroplane mode.

### Adaptive play on the phone

1. The game reads the rate of the active screen at start, on resume and when the window or the open side of the phone changes. The [iPhone Info.plist](https://github.com/magrathean-uk/Nutty/blob/main/Game/Nutty-Info.plist) opts in with `CADisableMinimumFrameDurationOnPhone`. The [bundle check](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/check-bundle.sh) reads the key back from the built app. Keep [MetalKit’s existing preference](https://developer.apple.com/documentation/metalkit/mtkview/preferredframespersecond) for the 60 control. MetalKit can round to a divisor of the maximum rate. For 80, pause automatic view drawing and test one [display link with a preferred range](https://developer.apple.com/documentation/quartzcore/cadisplaylink/preferredframeraterange) of 60–80, preferring 80. Never run both drawing clocks. [Apple’s ProMotion guidance](https://developer.apple.com/documentation/quartzcore/optimizing-iphone-and-ipad-apps-to-support-promotion-displays) explains why iOS may lower the rate for power, heat or other system demands.
2. Apple lists 60, 80 and 120 Hz for iPhone ProMotion. A request for 90 cannot guarantee that cadence. Use 90 only on a display that actually presents it. Avoid simulating 90 by skipping every fourth refresh at 120. The unequal gaps would make a fast turn uneven. Track actual distinct presentations, drawable wait, GPU and CPU time, consecutive misses and thermal state. If the rate cannot hold, first reduce distant transparent overlap and distant shadow cost. Keep the close bark, leaves near the face, paws, gap and sound. Fall back to a stable 60 if needed. Respect tighter system limits.
3. Avoid rapid switching. As a trial, step down after two poor one-second windows, immediately for serious heat or a power restriction. Wait for at least ten seconds of comfortable headroom and an open stretch before a single upward probe. Back off after a failed probe. Never defer a protective reduction for a jump. Tune from physical traces. Do not tie image quality directly to each callback.
4. Keep fixed 120 Hz simulation, recorded tilt deadlines and elapsed-time wind. Compare identical inputs at 60, 80, 90, 120 and changing schedules through a pickup, branch break and landing. Require matching events, score and health at the same ticks. Check visible tilt delay at each switch.
5. Run [fixed-rate controls](#12-development-plan) and adaptive mode separately. For adaptive play report time per requested rate, distribution of actual presentation intervals, missed slots against each declared target, transition gaps and why each change occurred. Keep the switch frames. Label a mixed run adaptive. A sustained claim needs a full run at that rate. Keep 120 outside the release criteria.

### Make the game independent of the picture

| System | Responsibility | Failure to prevent |
| --- | --- | --- |
| Input | Timestamp processed [Core Motion](https://developer.apple.com/documentation/coremotion/getting-processed-device-motion-data) samples and arrivals. Turn from calibrated [gravity](https://developer.apple.com/documentation/coremotion/cmdevicemotion/gravity) in portrait. Later map drag to that same signed demand. | Tilt noise, excess smoothing, a stale sample or an input sign reversal. |
| Simulation | Start with fixed 1/120 s steps. Two per normal 60 Hz frame. Resolve steering, branch strikes, grip, transfers and supported height in simulation time. Record input by step. | Different outcomes when rendering slows. If too far behind, pause and resynchronise without skipping hazards or charging lost time. |
| World | Keep solid paths, boughs, knots, take-off windows and landing surfaces in a small authored route graph. Decorative leaves and grit never decide a hit. | A graphics setting changing difficulty or a particle cloud deciding the jump. |
| Animation | Use the [physical contact solution](#07-weight-grip-and-flight) to pose all four feet, shoulders, spine, hips and tail. Interpolate local anchors on the same moving surface as the body. | Skating paws, a paw planted in empty air and the squirrel sliding through its own tail. |
| Camera | Default to first person. Switch to chase in clear space. Both sample the same interpolated pose, route and steering frame. | Blind turns, roll, a mirrored input or a camera crossing the head or wood. |
| Weather | Own the [local surface state](#09-weather-and-seasons), wind, deposition, damage and consequential leaves in the fixed simulation. Preserve their history across camera turns. A fresh retry restores the recorded starting state. | A lower particle count improving traction or changing which twig breaks. |
| Wildlife | Use one nearby [animal](#10-wildlife-at-the-edge-of-the-climb) at most. Let physical stimuli drive it. Keep its random choices separate from the course and weather. | A bird affecting a landing, reacting to a camera change or stealing the player’s warning. |
| Sound and haptics | Send contact, strain and fracture events to the [audio engine](#08-woodland-sound-day-and-night) with their exact simulation times. Share the lighting clock with wildlife. Use one optional pulse on landing. | Footsteps in the air, duplicated impacts after a stall, or cues available only through audio. |
| App lifecycle | Pause movement, weather, wildlife, sound and sensors on interruption. Rebase the clock and neutral input on return. Resume on deliberate input. | A lost run after a call, backgrounding, audio route change or phone lock. |

### Two cameras on one steering frame

1. Carry a local frame along the tree. Use the climb direction and outward bark normal to define screen right, including where the camera looks almost vertically up. Avoid reconstructing the frame from world up alone. Test the angular seam and a leaning trunk at a constant phone angle.
2. Place the eye near the head. Let the paws, shoulders and their shadows use the real contact poses. Limit head travel while keeping the eye outside the wood. Use a separate visibility mask for the inside of the head. Keep the animal’s full shadow. In chase view test the path of the camera against the trunk and approaching boughs.
3. Switch only when the path between views is clear and the next warning remains intact. Pull back around the shoulder, restore the head as the camera clears it and keep the same opening in view. Use a short cut in clear space for Reduce Motion. Start with a 0.25 s blend elsewhere. If blocked, hold the request for the next clear stretch. Reset incompatible temporal history and preserve exposure, listener and held input.
4. At a tree change, load the receiving tree and contact surfaces ahead of time. Use the outgoing limb, line of travel and destination tangent to carry the frame across the gap. Rebase onto the receiving trunk without changing the world pose or flipping the steering sign. Apply any pending view change after the landing settles. Start the next full warning only after the view is stable.

### Keep a long run bounded

The [current renderer](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Renderer.swift) uses the length of a single course to bound the camera and visible wood. The [sky projection](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Forest.metal) assumes a camera inside a sphere of radius 36 m. Extending the current height counter indefinitely would move the eye outside that sphere.

Keep a local frame for each tree, a separate running total for metres and a small set of visible neighbours. Prepare a low-detail receiving tree, its safe crossing and contact data before promising the route. Add detail asynchronously. Keep the departing tree until the last possible catch and until its shadow, audio and visible branches have cleared. Rebase all current and previous transforms together. Preserve sun direction, wind time and texture coordinates. Test a forced rebase mid-turn for a sky jump, paw slip, score change or duplicate sound.

### The hidden side of the tree

A straight trunk is a useful first approximation. With trunk radius *r* and camera distance *D* from its axis, the visible half-angle in a cross-section is arccos(*r* / *D*). At four radii that is about 75.5°. The usable region is smaller because the bark compresses towards the edge and the screen can crop it further.

At a proposed 6 cm eye clearance on a 30 cm radius trunk the ideal half-angle falls to **33.6°**. The game now uses 11.6 cm, which gives 43.9°. The conclusion is the same. At 90° per second the player covers that angle in just **0.37 s**. Even a chase view with 55° of useful visibility gives only 0.61 s. Place the branch collar well ahead along the climb. A reaction that depends on seeing round the side at the last instant will be unfair.

**Test the last safe input.** For each approach, find the final simulation step on which steering can still achieve the intended outcome. Count backwards to the first continuously readable cue. The cue must be inside the usable screen, clear of the animal and thumb, unoccluded and large enough to recognise. Start with 24 pt for the cue’s telling feature. Before the last avoidance input require **1.3 s on Easy, 1.1 s on Standard and 0.9 s on Hard**. Require at least **1.5 s before the last choice of route** on all three. Check with people as well as projection tests.

Remedies in order are an earlier visible sign on the near face, earlier camera lead, a wider gap or slower travel. If either choice remains hidden, change the fork. Keep a safe line visible for someone who declines the leap.

### Movement and contact

1. Store distance along the trunk’s centreline and a continuous angle around it. Use arc length along the curve. Transport a stable local frame through bends so an inflection cannot flip the controls.
2. Convert sideways speed into angular motion using the local radius. Limit maximum angular rate on thin sections. Taper changes the surface normal and bends change the distance along the inner and outer sides. Measure the actual surface path for foot placement and warning time.
3. Sweep the animal’s contact area across each step. Compare angles across the 0°/360° join. An obstacle straddling that join must hit once. A near miss on either side should look like one.
4. At an optional leap, let the approach gust join the recorded weather once. Forecast launch range from grip, reach, branch velocity, leg effort and wind. On a broad connector keep feet in contact as the support changes. Test the limits of both paths.
5. Carry the solved world position and velocity into flight. Sweep the feet against the receiving limb. Contact transfers momentum to the wood. Re-enter surface coordinates only through real support. If a gap needs a hidden correction, reshape the route.
6. Join only compatible sections with matching height, speed, facing and visibility. Keep the broad connection attainable. Sample the supported height from the same reference on the animal in the resting tree frame, so swapping feet or switching views cannot earn extra metres. Test that both approaches leave enough room for the next turn and have a known clear continuation when a candidate fails.

### How to get close to the film in 16.67 ms

The [production scripts](#02-why-the-forest-in-the-film-feels-real) run a path tracer on Metal. Switching APIs alone buys us very little. The main gain comes from knowing the route, baking the stable light and surface detail, then solving the part that changes under the player. Keep **one dominant light, one nearby moving shadow region, one forward scene pass and a short finish** as the first comparison. Test the same budget under the daytime sun and on a moonlit return. Reserve the most expensive materials for the player and nearby surfaces.

#### What crosses from authoring to the phone

| Asset | Prepare ahead of play | Retain in the moving scene |
| --- | --- | --- |
| Wood and moss | One height field feeds close geometry, the contact surface and residual normal detail. Bake colour, roughness, cavity and growth masks. | A ridge the claw can catch, a compressible patch under each loaded foot, tufts along the edge. The rest becomes stable filtered texture detail. |
| Full animal | Joint limits, skin weights, solid undercoat, direction field, root and tip colours, shaped clumps, claw and pad shapes. | Actual shoulders, hips and hind feet. A lit, opaque core, sparse guard hairs, moving tail guides, different responses on eye, fur, claw, shell and cup. |
| Forest | Separate near silhouettes, clusters and far crowns. Prepare leaf thickness and veins, probe lighting, a distant canopy transmission map and a light volume inside the hollow. | Move the important leaves and shadows with the same wind. Preserve parallax between trunks and open sky where the player needs it. |
| Set dressing | Settle bedding and the back of the acorn pile offline. Keep contact shapes for the visible layer. | In the separate hollow test, simulate the acorn, nearby bedding and air moving in the shaft of light. |

Create original material and mesh sources. Verify scale, pivots, joint orientation, export bounds and texture bindings on a single oak and squirrel. The [visual study](#06-making-the-woodland-look-real) sets the cut-offs in projected pixels and defines six comparisons. Build the high-resolution reference and the mobile version from the same source.

#### Keep the 8K master and budget the visible surface

For an important still, aim for roughly 8,192 pixels on the long edge. For a square material, aim for 8,192 × 8,192 per channel at a recorded physical scale. Preserve larger originals. Record the true native dimensions if a generator or camera supplies less. Use another overlapping capture or a consistent tiled synthesis for more coverage. Enlarging a small picture adds pixels without measuring new surface detail.

Use the [oak masters](#oak-at-8k) to prepare smaller versions offline. Derive each directly from the master. Average colour in linear light, restore unit normals and keep the scalar fields linear. Preserve alpha coverage on foliage. Compare the effects of lost normal variance on roughness. Check the borders again at each size.

Start with the 2K and 4K sets in the same turn. For one square material, an ASTC 4 × 4 normal and two ASTC 6 × 6 textures for colour and packed properties, with [mipmaps](https://developer.apple.com/documentation/metal/improving-texture-sampling-quality-and-performance-with-mipmaps), cost about **10.10 MiB at 2K, 40.33 MiB at 4K and 161.28 MiB at 8K**. Double those figures if A and B are both fully resident. These figures count 16 bytes per rounded-up block at every level, before allocation padding and temporary resources. Spend additional detail first on a small patch beside the paw.

Keep the texture test separate from frame reconstruction. [MetalFX](https://developer.apple.com/documentation/metalfx) can upscale a lower-resolution rendered frame on Apple hardware. [DLSS Super Resolution](https://www.nvidia.com/en-gb/geforce/technologies/dlss/) serves a similar purpose on supported NVIDIA devices. Generate the smaller texture levels offline and use the same levels for every scaler comparison. The 8K art target sets no requirement to draw 8K frames.

#### A frame in Metal

1. **Gather the pose.** Advance the fixed simulation. Publish the current and last displayed pose, branch modes, wind phase and loaded patches. Use one interpolated pose for colour, shadow and contact. Group draws by material, cull whole crowns, then visible clusters. Include off-camera objects that cast shadows into view. Compare vertex skinning with one shared deformed buffer reused for shadow and colour.
2. **Draw the local sun shadow.** Start with 1,536 × 1,536 32-bit depth, about 9 MiB. Fit 3 m around the animal and contact, stabilise it in light space and filter the comparison. Cover the receiving branch before take-off. Blend to the prepared canopy shadow outside the region. Prevent a leaf from darkening the same point twice. Attach fine contact shadows to local bark coordinates.
3. **Draw opaque surfaces together.** Use the same depth attachment for trunks, solid coat, close moss mounds and other opaque geometry. Evaluate the sun, local shadow, indirect probes, a filtered environment reflection and distance haze in the forward material. Keep world transforms, depth and contact calculations precise. Test half precision on colour, masks and bounded lighting terms against the reference.
4. **Fill silhouettes and air.** Keep shaped leaves opaque where possible. Limit expensive [alpha-tested foliage](https://developer.apple.com/videos/play/wwdc2020/10632/?time=676) and fine fur to tight outlines. Test alpha-to-coverage where multisampling is active. Add leaf transmission, a few specks and restrained weather haze. At the hollow, spend the far-forest allowance on the opening, moving paws and bedding.
5. **Resolve, reconstruct and present.** Follow one path below. Keep live text and controls at output resolution and outside scene exposure or temporal feedback. Record both submission and actual display times.

Use mipmaps with coverage checks for leaves and filtered normal variance for highlights. Trial [ASTC compression](https://developer.apple.com/documentation/metal/optimizing-texture-data) at 4 × 4 on the closest normals and 6 × 6 for broader colour, then inspect the actual result. Decode base colour from sRGB. Read masks, normals and roughness as linear data. Precompile required pipeline variants, reuse buffers in flight and prefetch the next section before it comes into view. Avoid allocations, file reads or waiting for a GPU result in the input loop.

#### Keep precipitation inside the frame budget

- **On the CPU.** Advance support, wind forces and significant contacts with the 120 Hz solver. Start with slower accumulation and drying updates every twelve ticks, a 10 Hz trial. Integrate elapsed input once. Apply a plant, displaced leaf, fracture or clump release on its actual contact tick. Store patch changes by branch identity even when the camera looks away.
- **On the GPU.** Pass the previous and current branch poses, patch changes and wind to Metal. Shade dampness on the existing materials. Use bounded geometry for the snow edge, prints and large moving clumps. Render a limited field of rain and flakes around the camera. Cull sheltered volumes and clip streaks against solid geometry. Avoid a full-screen transparent sheet.
- **On a slower phone.** Reduce distant particles, stacked transparent layers and tiny splash effects first. Keep the wet edge, readable landing, contact-height snow, moving leaves that change grip and visible gust cue. Check streaks and bright flakes for temporal trails. Charge any extra readable depth, velocity or history textures to the measured path.

Use independent random sequences for simulation, decorative effects and sound variation. Save the version, weather seed and timeline, initial surface state, approach trigger tick and input. Replay with visual particles disabled, full and reduced, at 30, 60, 80, 90 and 120 Hz display rates. Compare the simulation tick by tick on the same device and build, including patch water and snow, contact identities, branch load, slip, launch, landing and physical sound events. A mismatch fails even if the end score agrees.

#### Which anti-aliasing method earns its cost?

Use [the phone comparison](#15-effects-and-immersion). Native 1× with four samples is the default since 24 December 2026. Measure it first and keep it if it holds the target rate. If it does not, go down to two samples or one, then try MetalFX Temporal with a single-sample scene. Avoid additional temporal AA and MSAA on that path.

Compare the following at matched total GPU time on the same turn. Check scaler availability, supported formats, content dimensions and ratios on each OS and GPU before selecting a path. Keep an ordinary resolved Metal output available if a scaler is unsupported.

| Path | Inputs and order | Deciding test |
| --- | --- | --- |
| MetalFX Temporal, if native is too slow | Start at one sample per pixel. Jitter the projection. Provide linear HDR colour, depth, controlled exposure, jitter offsets and motion to [MetalFX temporal](https://developer.apple.com/documentation/metalfx/mtlfxtemporalscalerdescriptor). Reconstruct first, then grade and tone-map. Composite the interface last. | Reject a second tail, doubled claws, light trails on bark uncovered by a paw, or a flash after retry. Keep it only if it improves motion at the same cost. |
| Spatial fallback | Test up to 2× [MSAA](https://developer.apple.com/documentation/metal/improving-edge-rendering-quality-with-multisample-antialiasing-msaa). Resolve scene-linear RGBA16Float to a backed texture. Tone-map and grade to clean, anti-aliased sRGB for [MetalFX spatial](https://developer.apple.com/documentation/metalfx/mtlfxspatialscalerdescriptor) in perceptual mode. Composite the interface with the correct transfer function. | No trailing image on fast turns. Reject crawling highlights, jagged claws, lost leaf tips or a soft, unreadable destination. Compare against directing the same time to higher input resolution. |

Use the [MetalFX conventions](https://developer.apple.com/videos/play/wwdc2022/10103/) for the chosen API. Begin with unjittered motion from current to previous position, in input pixels, with matching scale, axis and depth convention. Supply the previous **rendered** skin, wind and branch deformation, including leaf tips. At steady 60 fps two physics steps normally separate views. At 80 fps the mean is 1½ and at 90 it is 1⅓. Interpolate poses at the presentation time using the actual elapsed interval. Reuse that pose for both current shading and the next motion calculation. Check slow turns for a repeating judder as the number of steps per frame changes. Reprojecting against the previous simulation tick would underestimate movement. Freeze the scene to check jitter, then move one leaf against a still camera to check vector sign. Reset history on restart, camera cuts, discontinuous repositioning or incompatible size changes. Apply the display transfer exactly once.

**Keep data on the tile when possible.** For the spatial path, make the multisample colour and depth memoryless where supported, resolve colour into a stored single-sample target and discard unused depth. When temporal reconstruction or a depth-dependent hollow effect reads depth later, provide a stored readable depth texture and account for any required resolve. Shadow depth must also survive the pass. Verify each attachment against Apple’s [load and store guidance](https://developer.apple.com/documentation/metal/setting-load-and-store-actions).

#### Pixel and memory arithmetic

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

### Performance budget at 60 fps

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

#### Full woodland regression once steps A4 to E exist

For the initial oak use only the four passes and misses in the [development plan](#12-development-plan). Use its frame, latency and visual requirements again when accepting each expansion. The following checks add coverage as features arrive.

1. Record build, asset revision, device, OS, refresh mode, brightness, battery level, power mode, charging state, room temperature and initial thermal state. Start runs under comparable conditions. Use the release configuration and the same step-indexed replay. Run a separate cold launch and immediate-retry test.
2. Loop close branch pairs, camera switches, a quiet wildlife pass, tree transfers, a miss, a clean landing and retry for **20 minutes** per candidate. Keep the first and last five minutes and the worst continuous minute. Record quality level, internal dimensions, memory and thermal changes alongside each interval. Include asset transitions, exposure changes and retries. Repeat in daytime and at night. Add a dusk overlap with both sets of ambient recordings, a loud gust, landing and twig snap.
3. Log frame identifiers and presentation timestamps. Count missed targets, long intervals and consecutive misses. Capture median, p95, p99 and maximum CPU and GPU times by scene. Report input-to-display lag separately. A good average can hide a hitch at every jump.
4. Run [Instruments](https://developer.apple.com/documentation/xcode/analyzing-the-performance-of-your-metal-app), the [Metal HUD](https://developer.apple.com/documentation/xcode/understanding-metal-performance-hud-metrics) and a targeted GPU capture to diagnose the slow view. Use [game memory profiling](https://developer.apple.com/videos/play/wwdc2022/10106/) to check repeated retries. Repeat the timed run without capture overhead. Follow Apple’s [sustained power and performance guidance](https://developer.apple.com/videos/play/meet-with-apple/242/).

| Proposed acceptance condition | Evidence to keep |
| --- | --- |
| Sustained 60 fps | Apply the [slot and hitch rules](#checks-behind-each-step) throughout. Keep the worst five gaps and their causes. Qualify every faster mode independently. |
| Warm headroom | CPU p95 ≤ 5 ms and GPU p95 ≤ 11 ms over the final five minutes and separately in the dense fork. Show full-run and end-of-run results. Flag sustained thermal loss, an accumulating queue or continuing memory growth. |
| Response | Tilt to visible steering p95 ≤ 100 ms. For touch require the same bound and film the finger and display at high speed. Test fast direction changes with both hands. |
| Fidelity | Pass the [six visual comparisons](#06-making-the-woodland-look-real) at the lowest resolution actually used, including backlight, contact and the nest. No shimmering coat, sliding bark or false shadow. |
| Sound | Pass the [woodland listening and timing tests](#08-woodland-sound-day-and-night). Log audio overloads, late events, output route and interruptions beside the presentation timestamps. Require clear impacts and no dropouts during the warm run. |
| Seasons | Run the [six conditions](#09-weather-and-seasons) by day and night. Include the busiest wet-canopy gust at dusk and a winter landing with a shedding clump in the warm run. Log worst frames, audio overruns and changes of quality for each. |
| Physical consistency | Pass the [load, grip, launch, flight and replay tests](#07-weight-grip-and-flight) on the same build and settings. Verify the same input produces the same strikes and releases after quality changes. |

**When a run misses.** Determine whether it is limited by CPU work, geometry, fragment shading or memory traffic. For overdraw, cut overlapping distant leaves and decorative transparency. For geometry, group distant branches. For bandwidth, remove avoidable stores and passes. For CPU stalls, inspect streaming, allocation and synchronisation. Repeat the same route with one change at a time.

Test fixed resolutions first. If resolution helps, try 5% steps in linear size with slow recovery. For example, step down only after sustained GPU pressure across 30 frames, step up after 180 comfortable frames, and log every transition. Preallocate compatible sizes and avoid a visible switch at impact. Never go below the lowest visually accepted setting. Preserve physics, contact geometry, near fur, cue contrast and steering rate. If a device cannot sustain the combination, narrow the scene or raise the proposed device floor. Record the failed configuration.

### How much time is left above 60 fps

At **80 fps** the whole frame has **12.50 ms**. Try GPU p95 ≤ 8.5 ms and CPU p95 ≤ 4 ms. At **90 fps** the interval is **11.11 ms**. Try 7.5 ms and 3.5 ms respectively where supported. Both allow more room for accurate motion, claw contact and lighting than the optional 8.33 ms test at 120. Physics stays at 120 Hz whichever rate is chosen. These are targets awaiting device measurements.

Use the [fixed and adaptive comparisons](#12-development-plan). Measure first at identical quality. If fill is the limit, compare distant leaf coverage, unnecessary attachment stores and the cost of reconstructing the final picture. If the CPU is late, inspect submission, allocations and waits. Protect the branch silhouette, near bark, forepaws, contact shadow, steering and sound. Use the fastest validated mode near the preferred rate that keeps the same close detail. Fall back to 60 when necessary.

---

## 06 Making the woodland look real

**The first art test is a near miss seen through the squirrel’s eyes.** Run up the sunlit side of the oak. Show a thick branch collar looming ahead, the last front paw taking hold beside it and a strip of clear bark beyond. The claw catches a ridge, the wrist folds, moss parts and the shadow stays attached. Inspect from the side in authoring. A playable chase camera comes later.

[Compare the four main forks at the same distance](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Four-branches.jpg) and [watch the wind before moving](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Previews/Breeze-and-climb.mp4). The current geometry has twelve different branch profiles, green and dry oak leaves, live stem attachment and exposed grain on the stubs. The [sky and wind tests](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Wind/README.md) check motion. The far trees still share one projected photograph. Judge the joins, the paws, the close bark and repeated leaf outlines at normal play speed.

The target is photographic detail at normal speed, in a paused frame and through a slow camera orbit. It must survive a change of direction. Use the supplied film as a reference for scale, material response and light. Real squirrel movement and original woodland reference photography must also inform the work. A dramatic lens cannot rescue a synthetic-looking animal.

**Next close-up.** [Compare the first wrist in opposing gusts](#16-fur-wind-and-woodland-variety). Keep the claws anchored while a patch of longer hair parts to show the undercoat. Move round the trunk into shelter. Check the same gust on a curled leaf and in the sound. Give the first six sections of the branch as much shape variation as its tip.

### Why the phone view can still look flat

The first phone playtest flagged flat wood and leaves that seem to move together. The [four approach views](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Four-branches.jpg) show strong bark colour and different limbs, but the long sides of the trunk follow much the same curve. These are likely causes to isolate.

| What the renderer does today | What to change first | What would prove it helps |
| --- | --- | --- |
| [The course](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/World.swift) uses a 0.30 m nominal radius. [The mesh](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Oak.swift) adds ribs, height relief and collars, but starts the overall taper beyond 18 m. | Shape a single three-metre section around a fork. Let the centreline lean slightly, one side swell under load and the opposite side flatten. Carry a tapered, oval cross-section and irregular growth ridges into the next section. | In plain grey under side light, see where the wood splits. In a sideways lean, one ridge should hide and reveal the next. Compare against the same view of the current oak. |
| The base grid has 144 divisions around and 1,152 over 25 m. At the nominal radius that is about 13 mm across and 22 mm vertically. Much finer structure currently comes from shading. | Reconstruct a few raised lips, fractured plates, recessed seams and knot edges in actual geometry within paw reach. Use the same source heights for the claw, visible surface and shadow. Reserve fine normals for pores and fibres. | Near a planted claw, a broken plate cuts the skyline and casts a small shadow that moves with the light. It holds still relative to the claw in a turn. Check against a real oak at matching distance. |
| A large amount of detail competes on the same face. | Let grain wrap the knot. Group moss into sheltered folds. Thin it over worn high points and darken only contact crevices. Test a low side sun with soft sky fill, then shade. | Rotate the light with the camera fixed. The lit edges swap sides, moss stays rooted and the gap remains legible in shadow. |
| Much of the distant canopy in [the current sky](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Forest.metal) shares one projected image. | Put a few real near twigs and separate middle-distance crowns against it. Add the receiving tree at its true distance before take-off. Leave the sun at infinity. | A side lean reveals foreground occlusion, slower middle-distance drift and the far sky. The destination cannot swim or jump as it becomes playable. |

**First comparison.** Use a locked tilt trace, sun, lens, exposure and output. Capture the current fork, then change shape alone, then add bark relief, then lighting. Repeat in grey, with the existing maps and in motion. Keep 8K source masters. A larger colour map cannot change the outline. Keep only steps that improve the view at phone size and recheck [frame timing](#05-native-iphone-and-metal-plan).

### Make one gust visible

[Current leaves](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Oak.swift) have separate offsets and 14 scanned appearances, but each is a four-corner plane. The [shader](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Forest.metal) drives the tips from the same 1.13 radians per second and its harmonics. The base pattern repeats in roughly **5.56 seconds**. The surrounding photograph cannot animate its individual leaves. Increasing the swing of the whole canopy would accentuate that rhythm.

1. Let a gust cross the crown in world space. Heavy limbs yield slowly and the exposed ends move further. A twig follows its parent with some delay. Sheltered clumps can stay nearly still.
2. Pin each near leaf stalk to its exact moving twig. Give each blade stable differences in size, stiffness, mass, curl, twist axis, damping and response speed. Bend the midrib, twist the tip and let the underside catch light. Vary the gust over time without fresh random jumps each frame.
3. Use a few folded sections on the nearest blades, simpler silhouettes further back and group motion at distance. Carry phase across changes of detail. Use the same motion for near shadows and highlights. Keep the broad shade maps for the distant canopy. Group [rustle by twig](#08-woodland-sound-day-and-night).
4. Let a dry tip rattle after its neighbours settle. A wet leaf hangs heavier and returns slowly. In autumn a loose leaf can detach, tumble and tick against wood. Keep weather effects on grip for [step E](#09-weather-and-seasons).

**Reject synchronised motion.** Hold the camera for 20 seconds on three adjacent leaves and a sheltered cluster. Inspect the moving tips relative to their own stalks at normal speed and slowed down. Repeat at the old 5.56-second interval and during a turn. The gust should be recognisable across the branch, while the three leaves peak and settle differently. Reject detached stems, identical cycles, shimmering silhouettes, shadows that freeze under a moving leaf or a rustle during a lull. Repeat with Reduce Motion and pause. Keep obstacle roots and safe gaps stable in this dry test.

### First establish a reference for the game itself

1. **Lock physical scale.** Put a metric ruler in the future authoring scene. Check one paw, one claw, a 26 mm acorn, a bark plate and an oak leaf together. Keep all meshes, collision, camera movement and lighting distances in metres.
2. **Finish one branch collar first.** Author the trunk and wood ridge as a continuous surface. Start with the [collected scans and lighting](#13-source-assets-for-the-one-tree-proof). Check scale, grain direction and the fork against real oak. Show the front limbs and the whole animal’s correct shadow in first person. Extend the result to four dodges. Save chase grooming, transfers and the hollow for later.
3. **Produce paired views later.** Use the same original geometry, camera transform, pose, exposure and sun in a high-sample offline render and the iPhone renderer. Keep one neutral material view, one backlit view and one moving sequence. The offline image tells us what lighting and detail the phone loses. A separate comparison with real photos tests the art itself.
4. **Inspect at phone size and at full resolution.** View sunny and shaded sides, a stationary frame, a slow orbit and full-speed play. Compare a silhouette mask, diffuse light, glossy light, shadows and final colour separately when the cause of a difference is unclear. Review without version labels.

The comparison render is a future art tool. Every frame of the playable course must respond to live input, including the crossing and the close-up.

### Prepare materials with a known scale

| Surface | Prepare offline | Keep live | Reject if |
| --- | --- | --- | --- |
| Oak | Capture or sculpt one mature oak family. Remove baked directional light. Derive broad furrows, worn crests, broken plates, cuts and smaller grain from a common height field. Bake cavity, tangent normals, roughness and colour. | Keep ridge relief at grazing angles, the groove used by a claw and the torn silhouette of the fork. Blend the fine normal by pixel footprint. | Cracks are painted black in every light, the bark slides while the tree bends, or ridges repeat at a fixed interval. |
| Moss | Use a soft mound, a layer of grouped shoots and a sparse finest layer. Derive colour, density and height from one growth mask that accounts for upward faces, water traps and exposed ridges. | Compress tips under occupied patches. Part a few shoots at the paw edge. Return slowly after release. Light the fine tips from behind. | It resembles green fur on every surface, clips through the digits or changes coverage as the camera advances. |
| Leaves | Build lobed, folded blades with a midrib, petiole, curl, small dents and occasional tears. Vary ageing and chlorophyll near veins. Bake thickness and roughness separately from colour. | Shade both faces and transmit sunlight according to thickness. Veins interrupt transmitted sunlight. Let the exposed underside brighten only when the blade really turns. | All leaves face the camera, turn the same gold, glow in shade or sparkle against the sky. |
| Squirrel | Author a full skeleton and sculpt the masses underneath the coat. Groom the fur in patches around joints, cheek, belly, fingers and tail. Bake flow direction, density, root colour and roughness. | Skin the solid coat. Add combed clumps, sparse guard hairs, a broad directional highlight and backlit edges. Use the same root deformation for skin and tufts. | It looks like varnished plastic, the tail is transparent through the middle, or a bright outline follows the camera in shadow. |
| Face and feet | Model eyelid thickness, dark wet eye, fine muzzle hairs, claw curvature and pad relief. Prepare folded, splayed and compressed digit shapes. | Keep the eye reflection anchored to the bright sky. Preserve each claw near contact. Compress soft tissue against wood and release the grip in sequence. | Rigid mitts, floating catchlights, stretching toes or a hard eye painted on a sphere. |
| Acorn | Keep a distinct smooth nut, rough overlapping cup and fibrous stalk. Bake small scales from relief, retaining actual geometry on the rim. | A narrow highlight moves across the shell. A broader, duller response stays on the cup. Add tiny shadows where claws touch. | The entire object shares a material or spins inside closed paws. |
| Hollow | Bake the interior bounce, lip fibre, occlusion, bedding and resting pile. Leave space for the paws and new nut from multiple angles. | Light the inside of the entrance, the current nut and a few moving fibres. Keep the opening bright without losing the lip. | The scene darkens with a screen fade, the acorn floats, or a cast shadow disagrees with the opening. |

For bark, acorns and static props, use original, measured photographs or scans if available. [Apple’s capture guidance](https://developer.apple.com/documentation/realitykit/capturing-photographs-for-realitykit-object-capture) is useful for coverage and even light. A procedural alternative is to sculpt the broad forms and generate original height and colour variations in layers. Check both under a moving light. Keep source, scale, permission and processing notes for every eventual asset. No asset service is required by this plan.

#### First bark references

Use the [portrait detail](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Oak-8K/Oak-contact-8K.jpg) to judge how fine fissures, lichen and moss should react to light. The [join study](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Oak-8K/Oak-join-8K.jpg) puts both the A-to-B change and the wrap in the middle. Inspect the light lichen and moss patches that recur away from the join. These flat studies cannot establish how a ridge looks from the side. Check the real fork against measured photographs before fitting a claw.

### What deserves real geometry

The [film’s bark generator](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/tex_bark.py#L7-L74) describes a 0.8 × 1.6 m tile at 2048 × 4096 and a 0.1 m tile at 1024 × 1024. Their nominal sampling pitches are 0.39 mm and 0.098 mm before UV remapping. The mesh uses different mappings on different limbs. Retain the hierarchy and measure the finished asset in world space.

At a proposed 76° vertical perspective field and 2,088 internal pixels of height, a 1 mm feature facing the camera spans about **6.7 pixels at 20 cm, 1.34 pixels at 1 m and 0.33 pixels at 4 m**. This pinhole estimate is for the centre of the image. Recompute from the actual projection and closest visible depth. It explains why a claw needs real curvature while its finest scratches can live in a roughness map.

| Projected feature at the internal rendering size | First representation to test |
| --- | --- |
| Wider than 3 px, cuts the outline or supports a foot | A shaped mesh or displaced strip. Geometry that determines contact stays consistent through quality changes. |
| About 1–3 px on a surface | Normal, height and roughness detail. Retain a thin strip of true relief on profile edges. |
| Under 1 px | Prefilter into colour, roughness, directional sheen and coverage. Remove subpixel geometry that glitters. |
| Distant wood against the sky | Group several branches into stable crown shapes with open gaps. Use depth-separated trees that retain parallax. Reserve view-dependent impostors for far silhouettes only. |

Begin with 20% hysteresis around transitions. Change between adjacent representations by blending shape or matching coverage. Never swap a whole tree on a camera cut that may not happen. Test with the camera moving back and forth. Collision and contact do not change when internal resolution drops.

#### Three details to measure in the first close-up

- **Moss height.** [geo_floor.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/geo_floor.py#L75-L87) starts each tuft on a disc about 27 mm across. Shoot lengths start at 6.5–12.5 mm and taper towards the edge. [stage.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/stage.py#L96-L101) scales instances on the running limb to 34–78%. That gives an approximate central shoot range of 2.2–9.8 mm. At 20 cm, even a 3 mm tip seen side-on can span 20 internal pixels. Preserve clumps, parallax and the depression under a paw there. At 4 m the same tip covers about one pixel.
- **Ageing leaf.** [mats.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/mats.py#L21-L31) shifts roughness from 0.40 to 0.66, reduces the specular level and changes the default translucent mix from 0.50 to 0.27 as the leaf dies. These are shader controls. In Metal, light the same leaf front and back, split the available light between reflection, transmission and absorption, then check the vein shadows. A dead leaf should look duller and pass less light.
- **Shadow softness.** [stage.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/stage.py#L9-L15) gives the sun an angular diameter of 0.0093 radians. For a flat receiver perpendicular to the light, a leaf 10 cm above it makes a penumbra about 0.93 mm wide. A canopy gap 3 m away spreads that edge to about 28 mm. Test a crisp, attached paw shadow and a softer canopy pattern in the same frame. A single blur radius will miss one of them.

#### The coat is the hardest material

The film’s [rig.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/rig.py#L5-L14) shades hairs with darker roots, a warm band, variable tips and a lighter underside. Preserve the colour ordering across four scales.

- **Undercoat.** The animal must look solid and anatomically correct with all strands disabled. Groom direction follows the ribs and limb rotation. Occlusion is strongest at the roots and where the body folds.
- **Clumps.** Lock small tapered meshes to a stable skin triangle or bone-weighted root. Vary length and breakup with a persistent seed. Keep the centre dense. Use sparse, tightly cut ribbons only where a silhouette needs them.
- **Light.** A flow-aligned reflection moves along a clump as the animal turns. Backlight comes from the sun and is shadowed by the same leaves as the ground. Keep darker fur at the fingers so claws stay distinct.
- **Motion.** Simulate a small number of guides on the tail and longer tufts. Let nearby fibres follow. The tail base leads, the outer guard hairs lag and settle. Evaluate the previous pose too when temporal reconstruction is active.

Review the animal under front light, backlight and full shade with the environment turned down. A uniform rim light, alpha shells through the body and individual sparkling pixels all fail.

### Light the actual space

The key settings are spread over several files. The call in [scene.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/scene.py#L65-L78) overrides the defaults in [stage.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/stage.py#L9-L15). The film uses a 27° sun elevation, 35° azimuth, warm colour weights of 1.00 / 0.83 / 0.62, sun energy 9.5 and sky strength 0.21. Those last two numbers belong to Blender’s setup. Calibrate the Metal scene using a grey diffuse sphere, a glossy sphere and white bark in both sun and shade.

1. **Direct sun.** Use one fixed world-space direction. A narrow near shadow covers the animal, paws, bark, landing and nearest moving leaves. Snap its light-space centre to texels. Test a 1,536-square map covering 3 m, about 1.95 mm per texel. It cannot resolve every claw. Use small analytical contact shadows anchored to the receiving surface. Tighten the shadow bounds for the hollow.
2. **Dapple.** Prepare a light-space transmission map of the canopy outside the dynamic shadow set. Store broad holes and soft partial cover. Let wind distort it gently in world coordinates. Exclude the leaves already casting live shadows. Compare the same patch on bark and fur when a leaf passes.
3. **Indirect light.** Bake low-frequency directional irradiance at intervals along and around each route, above and below the crossing and inside the hollow. Interpolate nearby probes with visibility checks. Use a room boundary at the lip to stop bright outside light bleeding through the wall. Sample the bent branch in its current world position.
4. **Gloss.** Use a prefiltered environment and a compact reflectance lookup with energy-conserving diffuse and specular shading. Broaden distant highlights as normal detail shrinks. The film gives the shell roughness around 0.20–0.34 and the cup 0.85 in [mats.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/mats.py#L75-L87). Use those as starting references and check the reflected shape.
5. **Small reflected light.** [extras.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/extras.py#L56-L60) deliberately fills the hollow opening. [extras.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/extras.py#L160-L166) adds warm light below the eye during the acorn inspection. Model a soft contribution from the bright entrance and sunlit cream chest. Fade the latter with orientation, occlusion and distance. Check that it disappears in shade.
6. **Air.** [air.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/air.py#L5-L17) combines distance extinction after the first metre with a cool sky and broad and narrow warm lobes towards the sun. Its coefficient of 0.005 per metre gives roughly 91% transmission at 20 m and 61% at 100 m. Evaluate a cheap distance term inside the material pass. Keep atmospheric haze clear of branch silhouettes. Reserve the rising mist boundary for the optional challenge.

#### Spend the extra work at the hollow

The film prepares a 1,500-square sun depth map over just 24 cm, then integrates lit dust at half dimensions with up to 36 steps and three shutter positions. It limits that work to the vicinity of the hollow. See [sunmap.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/sunmap.py#L7-L11) and [post.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/post.py#L67-L90).

For the game, precompute a small light-visibility volume for the opening. Start with a shaped beam inside the cavity and a few world-space specks that brighten only in the light. If the beam breaks under an orbit, compare a local low-resolution integration clipped to the visible hollow. Charge any depth resolve and extra render pass to that comparison. Trade distant tree detail for the close view while preserving 60 fps.

### Show what the paw will meet

The [weather simulation](#09-weather-and-seasons) owns surface condition. Keep the material maps anchored in the same local coordinates as the moving wood. View the approach, contact and aftermath from both sides. Compare against photographs of the same bark dry, freshly wetted and partly dried under matching light.

| Change | What the camera should show | Failure |
| --- | --- | --- |
| Rain and wet bark | Broken highlights follow exposed ridges. Darker damp pores and moss can stay wet after the surface film drains. Drops collect under edges and run along grooves. Keep the hollow roof effective even in angled rain. | One gloss setting covers the whole oak, rain falls through solid wood or water slides when the branch bends. |
| Wet animal | Group damp guard hairs into narrow clumps. Let the exposed side of the tail catch the rain first. Flatten the coat under contact and let droplets leave on a shake. | Uniform varnish, indoor rain or a dry silhouette the instant the shower stops. |
| Snow and ice | Build depth and overhangs along the upper contour. Preserve a compressed print in the visible surface. As the tip unloads, show the missing patch and the departing clump. Use a thin highlight over ice with a clear edge to exposed wood. | White paint on a vertical trunk, floating toes, footprints healing between frames or a whiteout that masks the landing. |
| Leaf fall and wind | Retain identifiable leaves near the route. Match their cast shadows, rotation, impact and resting side. Let a claw reveal the bare patch underneath. Remove the old shadow when the leaf moves. | A leaf appears under the foot from nowhere, returns to its twig on a camera turn or drifts through a solid limb. |

Prepare reference views of the same oak opening in spring, dense in summer, thinning through autumn and bare in winter. Match shadow coverage and indirect light to the crown. Overcast rain softens the direct light. Avoid a summer canopy shadow over bare branches or a shaft of hard sunlight during thick cloud. Preserve usable contrast between snow, pale sky, claws and dark fur.

### The same route by moonlight

The film gives us a daylight reference. For night, use separate woodland photographs with known exposure and a matching [night recording](#08-woodland-sound-day-and-night). Use one time of day and one wind field. If a gust is heard crossing the next crown, the leaves there must move and change the pattern of light. Check the timing from both sides of the branch.

- **Dusk.** Let direct sun leave the route. Blend between prepared sky, canopy and hollow lighting for adjacent times of day. Keep a recognisable warm horizon for as long as the reference supports it. Fade the direct shadow before switching direction. Keep at most one live directional shadow map.
- **Night.** Use cool skylight between dark trunks, sparse moonlit edges and soft reflected light on the underside of the muzzle. Remove the daylight beam and warm chest bounce when there is no source. Keep black bark and fur distinct by shape, reflection and texture. Avoid a uniform blue wash.
- **Reading the fork.** Frame the flexing branch against open sky. Preserve the pale underside of a turning leaf where the light reaches it. In a bare crown show the moving twig silhouette and the opening beyond it. The safe route and the landing must remain readable without an owl, a crack or a glowing marker. If they disappear on a dim phone, change the view or silhouette first.

Replay the same six views in moonlight with matched poses. Inspect the twig before and after separation, its shadow, its attached leaves and the sound position. Include a continuous dusk transition. Reject light popping at the switch, a daylight glow inside the hollow or exposure that turns night into day.

### Keep the climb legible

A branch grows out of the trunk. Show the collar widening into the path early enough for the player to act. Give its lower edge relief against the sky or bark. Preserve the opening beside it even when the sun moves behind a cloud. A leaf brushing past and the tip of a nearby wing should read as lighter, yielding shapes.

Compare the [three trees](#04-nutty) at running speed, in both views and in winter. Keep pine needles distinct from bare deciduous twigs. Check that birch bark still separates from fresh snow. A [visitor](#10-wildlife-at-the-edge-of-the-climb) gets the same light, wind, occlusion and contact shadows as the tree it stands on. Never refocus on it during a dodge.

### Camera, colour and focus

- Use the [current camera](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Renderer.swift) for comparisons. It starts at 76° vertically and widens on narrow screens, to about [84.8° at the 17 Pro Max aspect](#15-effects-and-immersion). In first person keep the forepaws low and the opening ahead sharp. In chase keep both the tail and head below it. Let nearby surfaces sweep by and the distant forest hold still enough to show height. During a decision, keep the closest paw and intended landing sharp. At rest, allow a short focus change to the acorn, with the paw outline protected against background blur.
- Keep lighting scene-linear. Begin with an SDR display target for comparisons with the supplied film. The film’s [lut.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/lut.py#L7-L20) prepares two 65³ tables spanning about −14 to +8 stops. [post.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/post.py#L171-L207) selects the higher-contrast AgX look, applies exposure compensation and adds subtle warmth to highlights. Start with an original 33³ transform. Compare a larger one only if smooth gradients break or reds clip. Preserve a single display transfer at the end.
- Set a slow exposure curve for open wood, canopy and nest. Let the eye adapt without cancelling the contrast between them. A leaf crossing the lens must not pump the entire exposure. Preserve detail in sunlit fur and the dark underside of the tail.
- Leave strong motion blur, grain, eyelid cuts and chromatic fringe off during the first comparison. A still frame should already look convincing. Test a restrained glow around real highlights. If blur is later useful, limit it to fast peripheral motion and exclude the route, silhouette and interface.

### Six references for the art review

Start with the vertical scramble at 25.33 s. Borrow the relief and backlight tests at 5.00 and 10.50 s for the [single oak](#12-development-plan). Evaluate the actual first-person near miss. The landing belongs to the transfer phase. The acorn and hollow remain optional close-up studies.

| Film reference | Future test on the phone | Failure to look for |
| --- | --- | --- |
| 5.00 s | Run up a ridged, mossy branch. Stop and reverse the camera. | Flat relief, texture sliding or glitter in the distance. |
| 10.50 s | Stretch against a bright opening with trees at several depths. | An opaque wall of leaves, a glowing fur edge in shadow or a target hidden by the hands. |
| 12.16–12.50 s | Watch the landing at full speed and one quarter speed from the side. | Foot drift, a delayed shadow, floating moss or a bounce before contact. |
| 17.50–20.00 s | Turn an acorn under a low sun. Put it down and pick it up. | Identical gloss on nut and cup, a detached grip or a permanent screen-space highlight. |
| 25.33 s | Climb through sky gaps with the camera passing the seam. | Broken scale, foliage shimmer, exposure pumping or a branch appearing late. |
| 28.00 s | Enter the hollow, deposit the acorn and look back out. | Crushed bedding, light through a solid wall, clipped fur or a visible change of model. |

**Acceptance needs motion and stills.** Review on the phone with the HUD hidden for image quality, then with the actual interface for play. Repeat with bloom, depth blur and any temporal reconstruction disabled to expose defects. Re-enable each effect separately. Keep the most convincing stable version that passes the timing and physics checks.

---

## 07 Weight, grip and flight

**A turn begins with the next foothold.** The front paws change line, the shoulders follow and the hind feet push round the trunk. On a near miss the body clears the branch even if the outer fur brushes it. Watch the same turn from the side to check that the paws carry the weight.

The [first oak](#nutty--how-to-play-build-and-check-it) already has fixed steps, swept hits and planted forepaws. The full body, flight and weather model below remains a proposal. The numbers are calibration examples and test tolerances.

**[First playable](#12-development-plan).** Begin with a swept body on one dry, rooted oak. Establish the tilt response and last safe turn before adding four physical supports, loaded forepaws, fixed bone lengths and replanting for the picture test. The solid collar stays attached. A scrape has a physical cause. Run the same tick inputs at 60 and 120 fps and compare strike ticks, grip anchors and height. Keep that course unchanged as the control for the [endless game](#04-nutty).

### From the trial to endless play

- **New trunk shapes.** [Current steering and reach](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Climb.swift) convert metres to angles using a fixed radius. Define contact positions and body width in metres on the changing cross-section. Recompute local arc length, normal, eye clearance and safe opening from the same shape. Recheck paws, camera, shadow, sweep and hidden-surface tests at the seam, thinnest section and widest swelling. Keep the upper turn rate comfortable.
- **Pickups.** Sweep the chest and reachable paw corridor against a pickup fixed to local wood. Occlusion and distance along the surface rule out collecting through the trunk. Resolve events by crossing time. For an exact tie process the obstacle first. Keep placed pickups away from that ambiguity. Consume each tree and item identifier once, including after a slip or a pause. Collected acorns are a tally. The later carried-acorn study is separate.
- **Recovery.** A solid hit with hearts left must catch on real bark. Lose speed, brace, give the player time to move sideways below the same branch and resume when clear. If no tilt follows, use a tested slow scramble around the nearer edge, allowing the player to take over. Re-arm damage only beyond that branch. Require space for the catch before accepting the layout. Avoid pushing an unprotected body through solid wood.
- **Speed.** Change the target pace with a bounded ramp. Use actual travel for gait, input warnings and swept hits. At expiry in flight preserve launch momentum. Reapply the normal pace under support. Test the fastest allowed take-off and also the slowest post-hit recovery. Both need a route.
- **Fireball.** Mark the blocking piece separately from permanent supports. Use a prepared split and clear its blocking volume at the contact tick. Spend one charge, emit one crack, leave a visible stump outside the body sweep and move splinters away from the opening. Carry the changed geometry into shadows and later views. Avoid a repeated strike or an invisible collider. Never require a charge to complete a crossing.
- **Tree changes.** Keep the two wood surfaces in a common physical frame through take-off and landing. Transfer the local frame once support is secure. Preserve world velocity, steering sign, remaining charge, health and the accumulated climb. Freeze score during flight. Verify the [24 m example](#04-nutty) with a lower catch and repeated visits to the same ridge.

### Where the movie takes shortcuts

| Source observation | Requirement for live play |
| --- | --- |
| [film.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/film.py#L31-L66) queries local bark heights, smooths a second surface and schedules forepaw contact by distance. | Keep the split between a stable body path and local contact relief. Solve actual support for four feet through turns, taper and contact changes. |
| [film.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/film.py#L77-L86) gives the eye a prescribed path and time-stretches a ballistic leap. The landing bounce is a timed function. | Simulate the centre of mass and branch response. Let the head and camera follow with limits. A different impact must produce a different deflection. |
| [pawpose.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/pawpose.py#L14-L37) moves the shoulder and can lengthen the arm to reach a target. | Move the shoulder, shift weight, release a grip or replant. Keep the lengths of the visible bones fixed. |
| [extras.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/extras.py#L79-L98) makes a body that casts shadows in selected shots. [scene.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/scene.py#L32-L40) moves the carried acorn out of view for part of the trip. | Keep the whole animal coherent in both views. In the optional acorn test keep possession continuous. Its mesh, shadow, reflection, mouth and grips must agree from any permitted camera angle. |
| [scene.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/scene.py#L42-L63) schedules wind and foreground leaves around a known eye path. | Use one world-space gust for all views. Let leaves move before the branch reaches maximum bend. The player should be able to read the load with sound off. |

### Set a physical scale

Use a working body mass of **0.28 kg**, a 21 cm head-to-body length and an 18 cm tail. These sit within the [People’s Trust for Endangered Species red squirrel ranges](https://ptes.org/get-informed/facts-figures/red-squirrel/). Treat mass as including the tail. Record the acorn separately and include it once in the combined mass when carried. Use metres, seconds and kilograms throughout.

A [study of European red squirrels on inclined branches](https://doi.org/10.1242/jeb.051086) found a more tucked posture with the forelimbs reaching around the sides and the hindlimbs more on top. It examined 30° and 60° inclines. Obtain separate side and rear reference for a near-vertical trunk before accepting that gait.

[Launch research](https://pubmed.ncbi.nlm.nih.gov/34353955/) and [landing research](https://pmc.ncbi.nlm.nih.gov/articles/PMC11993264/) on fox squirrels suggest two useful behaviours. On more flexible branches they can launch earlier, and the forelimbs manage much of the landing while braking or pulling up. Use those observations as direction for the movement. Species, branch geometry and approach speed differ. Do not transfer measured forces wholesale.

### A physical controller that still feels immediate

Use an active body with position, velocity, orientation and angular momentum. Represent chest and pelvis separately, with bounded spine flexion. Drive the limbs towards a desired gait and solve their actual contacts. The player chooses the intended direction and take-off line. Muscles supply a limited push and the contact surface determines what can be achieved.

#### Each 1/120 second

1. Read the recorded steering demand. Convert it into a target surface velocity. Limit the turn by available grip and reach. Face and shoulder anticipation can start immediately while the weight transfer takes time.
2. Read the [local weather and surface state](#09-weather-and-seasons). Predict wind and the position and velocity of each supporting branch. Find possible footholds on the moving, tapered surface. Save each loaded contact in local surface coordinates with its normal, material and grip type.
3. Advance the stride by actual distance travelled. Use separate timing for the leading and trailing paws. Blend from a close trunk scramble into a longer bound on a broad limb. Hold or replant when speed falls. Freezing a running clip at zero speed leaves the weight unsupported.
4. Solve the body, limbs and loaded branches together. Apply gravity, active leg effort, contact and grip limits. Give the branch the opposite impulse at the same point. Transfer loads between paws as the chest passes over them. Keep the body clear of the bark, including during sudden turns.
5. Sweep newly moving feet and the body through the step. Resolve contact at the crossing time. When a grip fails, release it and enter a recovery with a reachable hold. A hit cannot silently move the body to an arbitrary safe point.
6. Update the tail and soft secondary motion. Emit one event for each real strike, scrape, toe release and load transfer. Send a previous and current pose to rendering. Interpolate the branch and the local contact together so a locked paw stays on the wood.

Use a fixed, bounded solver iteration count. Compare against double the iterations and a 240 Hz reference step in the future tests. If stiff contacts drift, use smaller local substeps. Never change gravity, grip strength or jump reach with graphics settings.

#### How to solve a contact

Start with a small coupled impulse solver on the CPU. Keep the chest, pelvis, limb joints, support constraints and two closest flexible branches in stable order. Use simple body shapes for broad collision, then query the actual local bark relief at the pads and claw tips. A full-resolution render mesh would make contact depend on the current detail level.

For each contact, calculate the velocity of the foot relative to the moving patch, including rotation and bending. Solve normal support, tangential friction and any engaged hook. Limit muscle effort and joint travel. A foot can stick, slip, release or seek another hold. Carry the last solution forward only while the same feature stays engaged. Clear it on release, restart or a change of support. Let inverse kinematics fit the final joints to that solution without stretching the animal.

Record the paw, surface point, force direction, impulse, movement of the branch, remaining slip and body velocity before and after impact. A large change in kinetic energy needs a source such as leg work or stored branch energy. In a passive release with wind and muscles disabled, combined kinetic, gravitational and elastic energy may decay through damping. Persistent energy gain fails the test.

#### Grip on a vertical trunk

Ordinary friction alone is insufficient unless the paws have a normal force to work against. Mark firm bark, fissures, smooth exposed wood, compressible moss and unsuitable broken edges on the same physical surface that generated the mesh.

- **Pads** can push against the wood. Bound friction by normal load and material. A pad in open air contributes no support.
- **Claws** may hook a reachable groove. Give each engaged group a bounded pulling force, a directional resistance to sliding and a release angle. Require a visible hook or an opposing grip before permitting a tensile load.
- **Hind feet** push the pelvis up and into the next support. Front feet spread, catch and pull. On a broad vertical trunk, do not assume the animal can squeeze opposite sides of the tree.
- **Moss** compresses down to firm bark. It cannot hold the animal by itself. Arm and ankle poses must account for that depression. Keep a small history of physical contact patches in branch coordinates, shared with the visual moss and foot shadows.

On a stationary vertical test, a 0.28 kg animal needs about **2.75 N** of total upward support before adding cargo. Check net torque too. Remove all grip on a smooth vertical patch with no opposing contact. The body must slip. This paired test catches the common illusion of an animal glued to the trunk.

#### The paw can meet several surfaces at once

For each loaded pad, identify the top layer, its motion and the reachable wood beneath. Use measured or tuned friction for the material pair under load. A wet pad on a smooth surface may skid while a hooked claw on the neighbouring ridge holds. Change the pad’s shear limit separately from the hook’s strength. A film of water cannot erase an open groove.

| Contact | Response to test | Sound event to send |
| --- | --- | --- |
| Wet bark and moss | Try the same paw on exposed grain, smooth wood and absorbent moss. Let a pad squeeze water away. Keep the support point consistent with the actual compressed height. | Pad press, displaced water, a slip only while sliding and a bite only when the claw hooks. |
| Loose or wet leaf | Compare shear at the pad against the leaf with shear at the leaf against the wood. The weaker interface can move first. Track the moving surface until it slips away or the claw pierces through. | Crumple, sliding contact, peel, then distinct wood contact if the paw reaches it. |
| Snow and crust | Press a footprint to the supported depth. Conserve the mass left in the patch and move any ejected amount to the departing clump. Break a crust once. | Granular compression, one short crust fracture and a later fall if any material is shed. |
| Ice and exposed ridges | Test where a thin glaze leaves hooks exposed and where ice fills a groove. Allow a controlled slip and replant. A claw passing through solid ice fails. | Hard scrape from relative sliding. Keep ice fracture distinct from bark or twig failure. |

Record the loaded surface identity as well as its velocity. A paw stuck to a sliding leaf can move relative to the tree without sliding relative to the leaf. Apply the 2 mm grip limit in the correct moving frame. A leaf that has lost contact with the tree can no longer support the animal against it. Clear obsolete grips when the supporting layer changes.

**Calibrate before assigning grip values.** Compare a small weighted pad and a separate curved probe on matched rough and smooth oak samples. Repeat dry, misted, saturated and with loose litter. Record the force at first slip, the steady sliding force, the release of a hooked tip and the sound of each pass. Use the differences to guide the materials. These probes cannot establish a live squirrel’s maximum grip.

### Why the branch should bend

The film’s [landing waveform](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/film.py#L83-L86) uses a 3.1 Hz oscillation, an exponential decay of 3.6 per second and a 55 mm amplitude coefficient. The first peak of that prescribed sag signal is about **41.8 mm after 71 ms**. Its envelope falls to one quarter after **385 ms**. The decay has already reduced the amplitude by the time the limb reaches its first low point. The mesh rotates about a root, so motion also varies along the branch.

Use this to tune one representative flexible landing limb. Keep the result driven by the force and point of contact.

| Test parameter | Starting value and derivation |
| --- | --- |
| Simplest model | One vertical bending mode and a softer or stiffer lateral mode fitted to the actual shape. Keep the root fixed. Sample a smooth bend profile along the limb, with little motion near the root. |
| Free response | For a damped oscillator, the source timing implies stiffness divided by effective mass of about 392.35 s⁻² and damping divided by effective mass of 7.2 s⁻¹. |
| Example calibration | For an assumed effective mass of 0.35 kg, start near 137.3 N/m and 2.52 N·s/m in the vertical mode. The effective mass is a modelling choice for this branch. |
| Bench check | A sustained 2.75 N load at the reference tip should settle near 20 mm. A separate unloaded impulse test of 0.375 N·s should give roughly the film’s first peak. Do not apply both tests as an extra scripted bounce on landing. |
| Other limbs | Fit stiffness to length, thickness and taper. For the same material and a nearly cylindrical cantilever, bending stiffness at the tip scales approximately with radius to the fourth power and inversely with length cubed. Measure the flex of crooked forks separately. |

Apply forces at their real attachment points using the local mode weight. The same load close to the trunk produces less travel than at the tip. A loaded twig may bend too far to push off efficiently. The animal should shorten its last step and launch from firmer wood where possible.

At a 20 mm bend, the example spring stores only **0.027 J**. Even a lossless return would provide about 1.4% of the 1.945 J launch energy in the test below. The approach and leg push must supply most of the motion. Time the cue to the support movement and check the energy budget for the actual release.

Run the player’s branch and receiving limb at full simulation rate. Background trees can use a simpler wind response. Their visual state cannot determine the launch. The support mesh, collision surface, leaves, moss, shadows, previous-frame motion and planted feet all sample the same bending state.

#### Wind, snow and water on the same limb

Count attached leaves and retained water, ice and snow once. Define the dry reference clearly before adding seasonal mass. For a bending mode with unit motion at the test tip and local displacement fraction *p*, a small attached mass *m* contributes *m × p²* to that mode’s effective mass. Its vertical weight contributes *m × g × p* in the downward mode for a horizontal limb. Use the appropriate projection on a sloped branch. Preserve the branch pose and account for momentum carried away on detachment.

Forces follow the local wind relative to the moving surface. Apply the wind load to the wood once, including the attached foliage. A detached leaf carries its own load from then on. Include the resulting bend in joint damage and landing predictions. A returning bough can release stored energy. Reapplying the same sway to the visible mesh would separate the foot, shadow and sound from the wood.

The [snow and wind checks](#09-weather-and-seasons) isolate these effects. First hold the material stiffness constant, then assess how moisture or temperature should affect it using appropriate observations. No universal wetness multiplier is assumed for friction or wood strength.

### When wood can crack

Begin with one short, dry offshoot on the landing limb. It is visible, can shed bark and can break. The main crossing and recovery supports must hold up to every intended load. Keep the demonstration of fracture separate from any later design for a collapsing route.

1. **Measure the load at the joint.** Use the force from contact, wind and the moving twig, with the perpendicular distance to its attachment. A 1 N force acting perpendicular to the wood at 10 cm gives 0.10 N·m. At 2 cm it gives 0.02 N·m. Test both. A motionless tip is still capable of carrying load.
2. **Separate flex from damage.** Give the offshoot a recoverable bending range and a higher threshold for permanent damage. Calibrate both against examples of similar material, grain and diameter. Use the resulting bending moment and deformation, including how quickly they change. A lightly loaded healthy joint returns quietly. A loose bark plate can release locally while the joint stays sound.
3. **Keep a damage history.** In the first simplified model, advance damage only when a new peak above the elastic range is reached. Emit a short fibre event at each newly crossed damage band and soften the joint. A full fracture takes priority over lesser events on the same tick. Holding or unloading cannot play the same crack again. The model omits long-term fatigue.
4. **Break once.** On separation remove the constraint, release the load on the supporting branch, and carry the detached piece’s current position, velocity, spin and leaves into flight. Use one event identifier for the visual split and [audible snap](#08-woodland-sound-day-and-night). Later impacts can knock or rustle. Keep the break in the run state even when the camera looks away. Reset it on a fresh run.

### Dodge a branch and change trees

Sweep the chest, head and pelvis against the woody collar and limb. Allow soft fur and tail tips to brush past. A visible scrape uses the actual contact and relative velocity. A separate hard hit can dislodge the grip. A switch between eyes and chase never changes the body shapes or collision time.

Where two limbs meet, place the leading feet on the new wood while the trailing feet still push on the old one. Track the two moving supports independently. Transfer load through the shoulders, then the hips. Check reach under opposing sway. Keep velocity continuous, let the final planted foot release and preserve the steering sign. Reject a connector that requires stretching or a hidden jump.

### Crossing a gap by choice

**Wind is information and a small mechanical influence.** It bends the supports and changes the launch opportunity. The squirrel supplies the main effort. A descending branch can absorb work from the animal. A rising one can return some stored energy. Never add a separate speed bonus after accounting for the support velocity.

1. Before the fork, show the receiving patch and the motion of the take-off limb. Predict the range of landing positions from the measured branch state, approach velocity, available grip, bounded push and air motion along the crossing.
2. For a chosen crossing, aim the last two steps to enter that range. Both legitimate choices must remain achievable after the warning window. On a late approach, use a visible lower route or a real short catch. No invisible launch trigger.
3. At release, record the body’s **world** velocity once. If launch speed is specified relative to the branch, add that contact point’s motion once. If the contact solver has already integrated it, use the resulting world velocity directly.
4. During flight the limbs can reach and the body can rotate. The centre of mass follows external forces. Steering cannot invent sideways momentum. Sweep the forepaws against the moving target including its velocity.
5. The leading paws catch, the elbows yield, the shoulders move and the hindquarters follow. An undershoot may turn into a pull-up. An overshoot may need braking. A landing outside physical reach becomes a genuine miss. Keep a lower catch within the range of the intended recovery cases.

#### A numerical test for flight

Disable drag and wind. Use stationary supports and a target **1.20 m across and 0.10 m higher**, measured between the centre-of-mass positions at release and at the intended contact pose. The paws can be ahead of that point. The test duration is 0.40 s, 48 simulation steps or 24 intervals at 60 fps.

| Quantity | Expected value under 9.81 m/s² gravity |
| --- | --- |
| Release velocity | 3.000 m/s across and 2.212 m/s up |
| Apex | 0.249 m above release after 0.225 s |
| Arrival velocity | 3.000 m/s across and 1.712 m/s down |
| Energy check, 0.28 kg without cargo | Kinetic energy falls from 1.945 J to 1.670 J. The 0.275 J difference becomes gravitational potential energy. |

Use an exact constant-acceleration flight update or an equivalently accurate integrator for this case. Require the intended centre-of-mass endpoint within 2 mm before enabling contact. Then reintroduce the moving branch and test earlier and later release. A different branch velocity should change the result. For an isolated test, keep the same relative push and give the take-off point 0.25 m/s upward velocity. At the same 0.40 s the centre of mass should be 0.10 m higher than the stationary case. A 0.20 m difference indicates the branch speed was added twice.

### Motion that sells the close-up

- **Tail.** Root it at the pelvis. Start with 8–12 tapered segments and a small number of bend and length constraints. Give the base active steering and the tip inertia. Limit curl against the body and bark. Couple active aerial tail motion to an opposing body rotation. [The righting study](https://doi.org/10.1093/icb/icab023) concerns unexpected falls, so use it to inform recovery after a slip.
- **Coat and ears.** Drive sparse guides from the same acceleration, gravity and wind as the body. Generating each fibre independently will produce visible noise. Allow the ear tips and tail fringe to continue briefly after the body stops. A compliant solver such as [XPBD](https://mmacklin.com/xpbd.pdf#page=1) is a candidate for these secondary constraints.
- **Wind and falling leaves.** Use a coherent gust that travels across the fork. Larger branches lag, petioles twist, nearby loose leaves tumble with drag, settle on real surfaces or leave the visible area. Keep the dramatic motion out of the player’s sightline. Use one seeded input for all quality levels.
- **Acorn study.** Attach to the jaw with clearance around the muzzle. Bring both paws to the shell, transfer support when the grip closes and release from the actual pose with inherited velocity. Let one small rigid body settle against the bedding and neighbouring nuts. Wake nearby nuts only on contact. The pile can rest once velocities are negligible.
- **Sound.** Combine material, normal impulse and slip speed to choose bite, scrape, thud or rustle. Send the original contact time and position. Drive creak from changing strain and reserve the fracture sound for a real break. Cut footfalls in the air. Time a single landing haptic to the strongest new support event. Resuming or replaying a pose must not fire it twice.

### Acceptance tests before adding more woodland

| Test | Proposed pass condition |
| --- | --- |
| Plant and release | During a loaded, non-slipping grip, drift relative to the actual moving surface stays below 2 mm. Review toe roll separately. No visible daylight at a load-bearing claw. Projected sliding in the close shot also fails even below 2 mm. |
| Turn, taper and seam | Same contact order on repeated runs. No mirrored elbows, knee flips, detached tail base or bone length change over 1%. Unreachable targets cause a step or release. |
| Vertical support | The animal holds a valid stationary pose for two seconds with balanced support. It slips when purchase is removed. A deliberate stumble cannot result in a second hit on the same step. |
| Bend | Static and isolated impulse tests above within 10% of the displacement target. First peak within one simulation step. Double a small test impulse and the response should approximately double while it remains in the linear regime. |
| Weather | Sweep dry, damp, soaked and icy surfaces on rough and smooth patches under the same paw load. Record slip onset, hook availability, travel and replant. Check the snow load and release with a 240 Hz comparison. Start with a 5% tolerance on peak bend in the controlled test. |
| Cracking | Repeat a gentle load 20 times, then exceed the test twig’s limit once. No false break, exactly one separation and one snap. The detached piece never reappears during that run. With identical weather and initial surface state, changing only light or muting sound gives the same break tick. |
| Branch and transfer | Repeat a clean pass, a graze and a blocked line in both views. Keep the same contact tick, outcome and score. On a walkable join check that support passes from one tree to the other without a floating step. |
| Jump and recovery | Pass the unloaded flight example. Record the first and last valid release, one step outside each, a low catch, overshoot, pull-up and complete miss. No mid-air correction of the mass path or cut hiding the impact. |
| Coupling | Launch and landing impulses match the reactions recorded on the supporting branch. In free flight with external torque disabled, active tail motion changes orientation while total angular momentum stays within 1% of the non-zero initial test value. |
| Time and heat | Replay step-indexed inputs with display rates of 30, 60, 80, 90 and 120 Hz and injected stalls. Same build and device must give the same gameplay events on the same simulation steps. The 30 Hz case tests independence only. Check the 60 fps baseline, 120 fps target and adaptive transitions separately. |
| Perception | Review a side view, rear view and the actual phone view at normal speed and slowed down. Fail a run if weight appears to arrive before the paws, motion repeats mechanically, the animal floats, or a pose works only from one angle. |

If a route is impossible, adjust the approach or branch spacing. Keep gravity, reach and contact rules consistent across trees, cameras and difficulty settings.

---

## 08 Woodland sound, day and night

**In the current build.** Each landing reads the moss under the planted grip. The high air sound moves towards a close branch, the scrape follows the struck side and the impact responds to lost speed. The stereo forest recording stays centred. [Listen to a clean climb](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Previews/Full-climb.mp4), [a glancing pass](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Previews/Close-pass.mp4) and [a hit](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Previews/First-impact.mp4). The wood sounds are proxies. Wind bends the outer wood. Its local speed changes the forest bed and both air sounds. The [breeze study](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Previews/Breeze-and-climb.mp4) includes four seconds of the forest before the run. The solid branches stay attached and their bases stay still. The crack marks lost grip.

The [engine comparison](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Audio/README.md) caught a loud first attack on reused players. Scaling the contact before scheduling fixed it. The [paced graph test](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Wind/test.txt) matched all 398 expected attack windows in software. An [earlier accelerated render](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Glide/accelerated.txt) could not match one fallback grip. Night recordings, weather changes, anatomical hind paw contact, creaks from individual bending limbs and real speaker latency remain open.

[Compare the original and closer sound mix](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Wind-Foley/README.md). The listening test reuses the identical footage, lowers the birds and air, and adds soft scratches at actual paw contacts. The extra sources are synthetic candidates kept outside the game bundle.

### What plays now

- **Each step is made afresh.** 12 gestures for each hand and 8 for the pair of hind feet, at three depths of moss, are rendered at the start from the recorded wood hits and from single claws in [the listening study](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Wind-Foley/README.md). Every landing then gets its own pitch, tone, level and place. The bark decides the rest: moss swallows the claws, and a paw on the raised edge of a plate can make it rattle or send a crumb down. The edge is read from the drawn relief.
- **Spacing.** Contacts carry the tick of the run, so two hands reported by one frame keep their distance.
- **Air.** It grows with the pace up to 5 m/s, leans to the ear that a turn puts into the wind, thickens under a limb and opens near a broken top.
- **Wind.** The far crowns follow the gust about two seconds ahead. The leaves near by follow the gust that is here.
- **Rain** is on the crown first. Drops come through a moment later, and drips stay after it.
- **Birds.** The forest bed is 42 seconds of the same recording. Its birds are held level, so that no single call stands out and gives the loop away. A pigeon or dove and two phrases of song, cut from that recording, call far away every 14 to 38 seconds by day. Those species are read from spectrograms and nobody has confirmed them. A jay, a woodpecker's drum and an owl still have to be recorded or licensed.
- **A robin** sings from a perch. Seven recorded phrases are cut where the bird draws breath, and halves are joined anew, a little higher or lower, with pauses of 1.6 to 6.2 seconds. It breaks off within 60 ms when the squirrel comes near. Where the game shows no robin, one sings far off, also in autumn and alone in winter.
- **Sound that has a place.** The robin, a bumblebee, a limb that strains, a gust on its way, single drops and falling snow sound from where they are: distance, side, 3 ms for each metre, and less of them behind the trunk. Headphones get height and depth as well, from `AVAudioEnvironmentNode`. The listening point is the squirrel's head in both views. The bed of the wood stays wide and does not move.
- **Other trees.** A pine hisses, long and high. A birch patters. Claws lift scales off a pine and are lighter and brighter on a birch. The game gives the kind of tree as an amount from 0 to 1, so it can glide over a leap.
- **Snow and ice.** A paw presses powder, breaks a crust, creaks on packed snow or ticks on ice. Snow swallows the claws and the far wood. A thaw drips and brings snow down from other limbs.
- **Seasons and hours.** A full chorus on a spring morning, dead leaves that crackle in autumn unless they are wet, and in winter wind, a robin and little else.
- **Touch.** The phone feels a blow, a break, a landing, a slip and the catch after it. Each pattern is read from the sound that plays, so both have one shape. Single paws are felt only when the phone is not steered by tilt.
- **Start screen.** The wood is heard there too, with the wind and the leaves in front of the birds.
- **Loudness.** The whole aims at −18 LUFS at full speed, for a phone in a room or a train. Steps, scrapes and blows are rounded off at their peaks and not limited together, so nothing pumps. After a graze, a hit or a break the steps give way for a quarter of a second, so that they cannot cover it.

`Game/Tools/sound-film.sh <folder>` renders ten situations with their spectrograms and loudness. `Game/Tools/listening-film.sh <folder>` renders three minutes through the seasons with the game's own graph. Nobody has yet listened to this version on a phone.

### How the endless climb should sound

- Let a short group of acorns make distinct, quiet shell taps. Give a heart two soft beats. Keep them audible over foliage on the phone speaker. A long series must leave space to hear the next limb.
- Speed changes footfall spacing with actual travel and increases passing air. A scrape interrupts that rhythm. A hard catch has a blunt knock, claws sliding down and a fresh bite. Reserve a sharp splitting sound for wood that breaks.
- The Fireball charge gets one short ember sound. Use the break event for the crack, followed by chips hitting lower wood and leaves. No looping roar. A spent charge cannot trigger a second hit sound.
- Follow a gust across a few twig groups. Use their motion and leaf condition to shape rustle and direction. Keep the bed quiet enough to hear a sheltered lull. Preserve wind and distant birds through a tree change. Stop footfalls in flight, then let the new wood announce the landing.
- Test a pickup, break, heavy gust and landing close together. Preserve the event order through a refresh change, pause and resume. Repeat muted to confirm the next safe line remains obvious.

### Listening target

**Close your eyes at the fork.** A breeze reaches the far crown, then rattles the leaves overhead. Four feet patter over moss. A claw catches bare oak. The branch gives a low, dry creak under the hind feet. The patter stops. On the other tree the first claws bite, the wood takes the weight and a dead side twig snaps. A few fragments tick through lower leaves. The animal is already climbing again.

That is one possible landing. A lighter step, an intact branch or a missed grip must produce a different sequence. Ordinary climbs should have plenty of quiet wood.

**Requirement.** The world must sound as convincing as it looks, in daylight and at night, on the phone itself. Use real woodland recordings and recorded materials for the fine detail. Let the [physics](#07-weight-grip-and-flight) decide which sounds happen, where they come from and how they change. The [film study](#02-why-the-forest-in-the-film-feels-real) explains the reference mix. Everything below is a proposal. The game already uses [published recordings](#13-source-assets-for-the-one-tree-proof) of wood, a brush and a forest. Nothing has been recorded for it at the scale of a squirrel yet.

### Give the oak a voice

Each nearby branch has a persistent identity, attachment point, size, condition and set of recordings. A dry, dead offshoot and the live bough holding it need different voices. Drive flex from the bend and change in load at the branch joint. A tip travelling a long way in the wind does not, by itself, imply damage.

| Physical event | What to hear | What must stay silent |
| --- | --- | --- |
| Light plant | A short pad contact, then the tiny uneven clicks of the digits that find purchase. Moss softens the attack. A slipping claw scrapes along the grain. | No heavy limb groan from a light step. No extra footsteps between actual contacts. |
| Elastic bend | A brief grainy creak near the loaded fork, responsive to bend rate, direction and load. A slow squeeze can make several small sounds. | A held load should settle. No continuous motor hum. No split on an intact support. |
| Surface gives | A brittle tick under a claw as a loose bark plate gives way. A little grit strikes the next surface down. | The main branch stays structurally intact. No deep break sound or change in route. |
| Fibres begin to fail | A short, uneven run of strained fibres from a weakened section. Space the ticks with actual increases in damage. Let the bend change visibly. | Resting at the same load, hovering around a threshold or turning the camera cannot replay the damage. |
| Twig or limb separates | One distinct snap at the fracture point, a short resonance in the attached wood, then a separate leaf shake and any real collisions of the falling piece. A thicker split can tear for longer. | No second snap when the piece lands. A collision with another twig needs its own contact. |
| Unload and rebound | A separate release creak, leaves brushing, then decay. Let a stiff branch finish cleanly. | Avoid reversing the loading recording or repeating an identical ring on every bounce. |

The branch’s **3.1 Hz** example in the physics plan describes visible motion. Use it to modulate rustle and strain. The frequencies we hear come from the material recordings and short resonances. [Zheng and James’s contact sound research](https://www.cs.cornell.edu/projects/Sound/mc/) is useful for the distinction between a collision exciting a body and continued friction. Start with recorded responses triggered by those forces. Reserve extra synthesis for cases where the recordings fail to follow the movement.

**One cause for each sound.** Select the contact family from the surface. Use normal impulse to choose the recorded weight of the attack. Drive the scrape from loaded sliding speed and end it when the paw sticks. Use a small dead zone and different start and stop thresholds on continuous creaks so tiny solver movements stay quiet. If a single recorded strike already includes the pad and claws, omit the extra layers. A distant break should be quieter and less bright than the same event overhead.

**Branch sound test.** Load the same fork slowly, then quickly, then hold it still. Jump from the firm part and from farther out. Repeat with a pre-weakened dead twig at the edge. Only the last variant is set up to break. The playable support remains safe. Record which fibre event caused each audible crack. A miss should leave the receiving branch quiet apart from wind.

### The same wood after dark

Use **a British mixed wood in early autumn** as the first listening reference. Return to the same positions at different hours in spring, summer and winter. Keep the tree line and distant geography recognisable. Treat this location as an art choice.

| Light | What changes in the distance | What remains close |
| --- | --- | --- |
| Before sunrise into dawn | Begin with air and occasional movement, then a single robin at a fixed perch. Let other calls arrive from different depths with gaps between phrases. Keep the full spring chorus for a spring setting. | A claw finding a ridge, the first brush of fur through the hollow and the soft compression of damp litter if the wood is wet. |
| Daytime | Broken phrases from the canopy, leaf movement at different heights, a distant wingbeat and long stretches with no bird nearby. A sheltered side sounds different to the windward crown. | Paw rhythm, claw slip, the changing support, breathing after effort and the brush of fur on a near miss. |
| Dusk | Let the last day calls finish. Thin them gradually. Move attention towards the crown moving in gusts and occasional falling litter. Allow a distant owl only where the recording and season fit. | Keep the same grip and landing level. A quieter background exposes the finer scrapes without boosting them. |
| Night | A distinct field recording with sparse canopy motion, a leaf catching lower down, a distant nocturnal call with a plausible reply, then space. Some minutes should have no call at all. | Fine breath, coat against bark, stem flex and a very clear local snap. Entering the hollow draws the exterior towards its opening. |

The [RSPB’s robin account](https://www.rspb.org.uk/birds-and-wildlife/robin) and [Woodland Trust’s guide to owl calls](https://www.woodlandtrust.org.uk/blog/owl-call-identification) support the seasonal choices. The [Natural History Museum](https://www.nhm.ac.uk/discover/uk-squirrel-behaviour-what-when-and-why.html) describes red squirrels as active by day. Use daylight for the first climb. A moonlit ascent is a deliberate variation with the same branch-dodging rules.

Use one simulated time of day for the [light](#06-making-the-woodland-look-real), wildlife activity and background sound. Test the same route at each setting, plus a continuous dusk transition. Keep each minute believable. Avoid racing through a whole day on a single ascent. A player can experience either setting regardless of device time.

- **Continuity.** Fade the shared air and foliage gradually. Let an individual bird finish a phrase before it leaves. Keep perches in world space across turns. Keep distant ambience continuous across camera boundaries and ordinary retries. In a repeatable listening test, reset its phase with the replay.
- **Weather.** A single travelling gust drives leaves, bend, tail and sound. Account for shelter, leaf density and relative air speed. Choose damp recordings from actual surface wetness. Night alone cannot make dry bark wet.
- **Restraint.** Keep music off for listening tests. Avoid a permanent cricket track, a loud owl on every jump or a bass hit on every landing. If a recognisable call is already in the ambient recording, keep it out of the separate wildlife layer.

### Hear the branch you just missed

Use the wood and foot recordings once captured to separate a clean pass, a fur brush and a hard collision. A clean pass needs no artificial whoosh. Moving from oak to pine, let each paw switch material on its own contact. Keep the last sound on the old tree in place as the new tree comes underfoot.

A [nearby animal](#10-wildlife-at-the-edge-of-the-climb) owns its call, movement and landing sounds. Finish or interrupt the call as the animal reacts. Leave the twig release at the perch and move the wingbeats with the bird. A bee only buzzes nearby when active. A silent predator is plausible. Keep these sounds within the four wildlife voices. Treat four as a ceiling for the combined bird, insect and animal layers. Never use a warning sting or a second copy of the same recognisable call in the background.

### Hear the weather change

The [weather and seasons plan](#09-weather-and-seasons) supplies the wind, shelter, wetness, retained snow and moving leaves. Treat distant weather as a continuous recording, nearby material changes as local layers and single contacts as events. A listener should be able to follow a shower from open crown to sheltered collar to hollow without hearing the recording restart.

| Source | Continuous sound | Local events |
| --- | --- | --- |
| Rain | Mix broad rainfall with distinct recordings of drops on a full crown, bare wood and litter. Use the rate actually reaching each surface. In the hollow soften distant rain and keep the entrance directional. | A large drop on the lip, a trickle over rough grain and the intermittent fall from a saturated leaf. Direct impacts end first. Stored drips can last longer. |
| Wet bark, moss and fur | Let movement against damp fibres soften the brush. Use the pad’s actual sliding speed for the wet scrape. | A short squeeze under load, a wet leaf peeling, fresh contact with exposed bark and droplets shaken from the coat. No splash where there is no standing water. |
| Wind | Blend exposed air, sheltered air, leaf rustle and bare twig movement by position, relative air speed and remaining leaf cover. Let the gust move past the listener. | A twig rubs at a real contact. The joint creaks with changing load. The squirrel hears a rush only with relative air movement. |
| Falling leaves | A gust through a full crown has a broad rustle. Let it thin out as the crown empties. | Give only nearby audible blade contacts separate events. A flutter can brush a twig, hit litter, become pinned, then peel away. A silent fall through open air is valid. |
| Snow, ice and thaw | Let light snowfall be nearly silent. Where the ground and nearby surfaces have substantial soft cover, test less reflected sound. Restore harder reflections on a refrozen surface. | Powder presses, a crust gives once, claws scrape exposed ice, a clump brushes a lower branch and meltwater taps the lip. Repeated steps use the compressed track. |

[NSIDC’s snow acoustics overview](https://nsidc.org/learn/parts-cryosphere/snow/science-snow) distinguishes substantial fresh cover from hard surfaces after refreezing. Keep this local to the reflecting surfaces. A dusting on one bough cannot muffle the entire woodland. Keep direct claw and fracture sounds intelligible.

**Listen through the year.** Record spring calls between showers, a full summer canopy in gusts, autumn leaf fall over dry and soaked ground, and a bare winter crown both with and without snow. Match wildlife to the season, hour and site. Reduce competing background detail if it masks a slide. Keep the quiet intervals that reveal individual contacts.

### Record the sounds at squirrel scale

| Future recording session | Material to keep |
| --- | --- |
| Woodland | Several uninterrupted minutes per light condition, in matching shelter and exposure. Use a stable stereo pair, wind protection and quiet handles at both ends. Capture the hollow mouth and open crown perspective separately where feasible. Log time, season, wind, species and distant human noise. |
| Weather | Record rain at the crown, under shelter, in the hollow and after it clears. Capture matched dry and wet scrapes, leaf peel, soft snow, compacted prints, breaking crust, clump impacts and drips. Keep wind on foliage separate from microphone buffeting. |
| Wood | Use permitted fallen material and a small controlled rig. Record green and dry specimens of several diameters, slow and abrupt loading, held tension, unloading, fibres tearing, clean snaps and falling debris. Record a close air microphone and a more distant one together. A contact microphone can isolate vibration for a quiet supporting layer. Check alignment and polarity before combining them. |
| Paws and body | Small weighted pads and fine hard tips on the same bark, moss, loose plates, dry litter and damp litter. Capture a catch, a slide and a release separately. Check scale against genuine squirrel reference. Reject heavy human steps, oversized animal panting and fingernail taps that sound like typing. |
| Cargo and shelter | A real acorn rolled, caught, rubbed against fur, tapped on bark and dropped onto bedding or other nuts. Record the hollow response with a short known sound inside, at the lip and outside. Keep the first contact separate from the roll. |

Preserve unprocessed 24-bit, 48 kHz WAV masters as a starting choice, consistent with the [Macaulay Library’s recording guidance](https://www.macaulaylibrary.org/qualifying-recordings-for-macaulay-library-contests/). Keep source permission, location category, distance, material, intensity and gain with every take. Use original or cleared material. The linked examples are listening and research references.

Start with at least six genuinely different takes for frequent contacts at each useful force level. Avoid the most recent two on that surface. Keep the same wood tone on each branch across strikes. Seed variation from the run and source identity so the same recorded inputs can reproduce an exact listening test. Keep audio randomness independent of gameplay. Choose by material and impulse before adding slight variation. Compare quiet, normal and hard strikes at matched listening volume. If a tiny twig resembles a rifle shot, change the source recording.

### Make it sound close on an iPhone

**Perspective.** Place the listening point near the squirrel’s head. Use a stabilised heading in both views. Blend orientation through turns. Pulling the camera behind the squirrel must not shift the listening point through the tree or restart a sound. Keep small paw offsets near the centre and the initial impact strong in mono. Put a breaking twig at its joint. Move the detached piece with its trajectory. Let a bird remain audible behind a trunk with reduced upper detail. Keep the stereo background broad and free of obvious moving sources.

**Distance and shelter.** Use the film’s approximate 343 m/s for a first comparison. A visible break 17 m away reaches the listener roughly 50 ms later. A branch 30 cm away adds under 1 ms. Apply this delay once to distant transients. As the animal enters the hollow, narrow the exterior towards the entrance and soften the high frequencies. Blend to short wooden reflections for the nearby paws and acorn. Leave their direct attacks clear. Check a slow move in and out for sudden changes in tone.

**Mix.** Give separate controls to close effects and woodland ambience, plus a reduced dynamic range option. Preserve the gritty middle of a crack on a phone speaker. Audition the low thump and upper splinters independently. Keep headroom for a hard impact over a gust. Briefly ease competing leaves only when necessary. Avoid pumping the whole wood with every stride. Give steering, the gust and a failing twig visible cues with sound and haptics disabled.

#### Keep sound independent of frame rate

1. **Event time.** Every strike or split carries a run identifier, simulation tick, fraction of the tick, source and contact identity, surface, position, impulse or slip speed and a sequence number. Process the event once. Continuous bend and wind use smoothly changing values. A held contact produces no new impact.
2. **Audio clock.** At exactly 48 kHz, 120 physics ticks per second give 400 audio sample frames per tick. An 80 Hz picture spans 600 sample frames and a 60 Hz picture spans 800. At 90 Hz the nominal interval is 533⅓ sample frames. Use event timestamps to avoid cumulative rounding error. Two contacts 5 ms apart are 240 sample frames apart. Preserve that gap even when both reach audio in one graphics update. Convert from event time using the actual output rate and a common host-time origin. Map the event to the expected presentation of the contact, including the measured route delay. If the target has already passed, play a fresh impact at the earliest writable point and count it as late. For a batch of recent contacts preserve the relative spacing within the batch. Schedule using [AVAudioPlayerNode](https://developer.apple.com/documentation/avfaudio/avaudioplayernode) or an equivalent mixer. Never delay input or predict a crack before it happens.
3. **Playback.** Start with [AVAudioEngine](https://developer.apple.com/documentation/avfaudio/avaudioengine), pooled players, mono sources into [AVAudioEnvironmentNode](https://developer.apple.com/documentation/avfaudio/avaudioenvironmentnode) for positioned events, and a separate stereo ambience path. Check [source modes](https://developer.apple.com/documentation/avfaudio/avaudio3dmixingsourcemode) on speakers and headphones. Predecode frequent short contacts. Stream long recordings ahead of use. Keep allocation, locks, logging and file access off the real-time render thread.
4. **Route changes.** Start with the [ambient audio category](https://developer.apple.com/documentation/avfaudio/avaudiosession/category-swift.struct/ambient) to respect Silent mode and allow other audio. Request a preferred format, then [check the active settings](https://developer.apple.com/library/archive/qa/qa1631/_index.html). Log sample rate, [buffer duration](https://developer.apple.com/documentation/avfaudio/avaudiosession/iobufferduration) and [output latency](https://developer.apple.com/documentation/avfaudio/avaudiosession/outputlatency). On [route changes](https://developer.apple.com/documentation/avfaudio/responding-to-audio-route-changes) or [interruptions](https://developer.apple.com/documentation/avfaudio/handling-audio-interruptions), recheck them, refresh the clock mapping and discard stale events. Pause on device removal or interrupted play. Rebuild only the continuing wind, strain and ambient state at the resumed pose. Resume deliberately. Do not replay a queued snap through the speaker after headphones disconnect.

#### Bound the cost

Start with **24 simultaneous playback voices**, counting each active layer. Reserve eight for contact and breakage, four for the animal and cargo, four shared by nearby foliage and weather, four for wildlife and four for ambience including transitions. Trial at most eight fully spatialised sources at once. Prioritise the active support, the break and nearby movement. Fade a distant call or combine a patch of rustle first. Vary the cap only after profiling.

A gust in heavy rain must fit the same allowance. Reserve a contact voice for the active paw slip and another for fracture within the eight contact voices. During a dusk shower try two ambient voices for the time-of-day blend and two for open and sheltered rain. Use grouped rustling and patter for the rest. Group distant drops, flakes and leaves by material and area. If overloaded, fade a distant call or decorative rustle before losing the sound of the grip.

For scale, 100 mono clips averaging 0.35 s each at 48 kHz in 32-bit float occupy about **6.4 MiB** decoded. Four minutes of stereo at that format would take about **87.9 MiB**. Stream the long beds. Measure decoder, buffer, reverb and engine overhead separately.

The [Metal budget](#05-native-iphone-and-metal-plan) covers sending events from the game. Audio rendering has its own recurring deadline. At 48 kHz a 256-frame buffer lasts **5.33 ms**. Use the device’s actual buffer size for the test. Measure the busiest mix with [Audio System Trace](https://developer.apple.com/documentation/audiotoolbox/analyzing-audio-performance-with-instruments) while the forest runs. Require zero audible glitches, zero render overloads and sustained 60 fps together.

### What earns approval

| Test on the proposed phones | Pass condition |
| --- | --- |
| Blind wood test | Hide the picture. Compare a light grip, loaded healthy branch and twig separation, using previously unheard takes. In ten randomised trials per listener, aim for eight correct. Record which pair is confused. Repeat on the speaker and headphones. |
| A single crack | Load, hold, unload and cross the same damage threshold repeatedly. An intact hold stays quiet after settling. One severed twig gives exactly one snap. Impact, leaves and settling remain separately traceable. |
| Day and night | Compare matched 20-second excerpts with the same input, wind and output level. Remove the most obvious owl or bird call. Listeners should still distinguish day and night and recognise the same place. Run a slow dusk transition and a ten-minute repeat check. Reject an audible loop seam or conspicuously identical call sequence. |
| Timing | Compare logged events to isolated mixer output. The 5 ms test pair retains its spacing within one sample frame offline. For the phone speaker, record the display and sound on a common clock with a synchronised test marker. Aim for p95 absolute mismatch within 33 ms over 30 nearby strikes. Account for recorder delay. Report Bluetooth results separately. |
| Speaker, mono and mute | Compare phone speaker at low and ordinary volume, mono fold-down, wired or USB audio and Bluetooth. The bite of a crack, the release and the following paw must remain distinguishable. With sound and haptics off, both routes still meet their warning windows. |
| Weather | With the picture hidden, compare rain in the open, under the collar and in the hollow. Compare dry leaf, wet peel and uncovered bark, then fresh snow, a reused print and hard crust. Verify the slip and fracture remain clear on the phone during the loudest gust. |
| Stress and recovery | Run the 20-minute warm test with a gust, foliage, landing and twilight overlap. Include interference from other audio, a call, unplugging during impact, a retry and injected render stalls. No clicks, duplicate events or stale sounds. Record actual latency, lost voices, overruns and frame times by route. |

**First listening session on the phone.** Compare a near miss, a scrape and a solid hit on the [single oak](#12-development-plan). Use dry claw taps, a short drag, a dull impact and quiet air. A fixed limb should never snap merely because the player passed it. The [source recordings](#13-source-assets-for-the-one-tree-proof) give audition material. Record close claw and live bark contacts separately. Listen with the screen covered, watch muted, then combine picture and sound. Repeat in chase, on pine and with wildlife only as those phases arrive.

---

## 09 Weather and seasons

**The shower has stopped. The oak is still wet.** The squirrel crosses the sheltered underside on dry ridges. At the exposed fork a paw presses a wet leaf sideways. A short scrape ends as a claw finds the groove beneath it. The leaf peels off, taps a lower bough and disappears. The next foot meets bare bark in the very same spot. Water continues to drip from the crown.

**[Step E](#12-development-plan) of the plan.** The first oak stays dry and sunlit. Its [light breeze](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Wind/README.md) moves the outer wood, leaves and shade and changes the sound. The grip and obstacle locations stay constant. Keep that baseline for comparing changes in the weather. The opening sequence is the first weather test. Watch it from behind, listen with the screen covered, then inspect each contact from the side. The weather must change what the animal can do and what the player hears. A convincing rain effect alone cannot pass.

### Four seasons at the same fork

Use the same oak approach so the player can learn it. The table describes the deciduous side. Across the join, a Scots pine keeps its needles and shelter in winter. Give the two trees separate wind area, drip points and snow retention. Test the early-autumn version first. Choose the season and recent weather history at the start of a run. Let weather evolve during the climb. Let seasons change between outings. This is a proposed approach for the British mixed wood, independent of the phone’s calendar.

| Season and first scene | What changes underfoot and in the air | What the player hears |
| --- | --- | --- |
| Spring shower | Buds and opening leaves leave gaps. Water reaches some bark directly and runs down into grooves. Moss yields under a plant. Choose the drier ridge under a branch collar. | Direct taps on wood, lighter patter on new leaves, a damp pad press and the hollow’s last few drips after the rain. Try a fuller dawn chorus on a calm morning. |
| Summer gust | A full crown shelters the inner route. Exposed leaf clusters catch wind and turn, changing drag and the motion of the take-off support. Bright openings dry sooner than shaded pockets. | The gust moves through successive crowns. Broad rustle above, a twig rubbing close by and relative quiet behind the trunk. The tap under a dry foot returns before the shaded moss dries. |
| Autumn leaf fall | A gust releases weakened leaves. Dry litter crumples and shifts. A soaked leaf can adhere, then slide as one sheet. A cleared claw track stays visible. | A leaf brushes another on the way down. Dry litter crackles under pressure. A wet blade sticks, peels and lands softly. A real split in a dead twig sounds sharper and stays distinct. |
| Winter snow, then thaw | Bare twigs expose more of the fork. Snow sits on ledges, adds weight and compresses under paws. A released clump unloads the limb. A thaw creates wet tracks. Local refreezing can cover a groove. | Sparse twig noise, soft compression, a sharper crust giving way, a clump brushing lower branches and later meltwater dripping into the hollow mouth. An icy scrape ends when a hook takes hold. |

Use [Woodland Trust’s English oak account](https://www.woodlandtrust.org.uk/trees-woods-and-wildlife/british-trees/a-z-of-british-trees/english-oak) for leaf, flower and acorn reference and its [red squirrel account](https://www.woodlandtrust.org.uk/trees-woods-and-wildlife/animals/mammals/red-squirrel) for seasonal caching. Keep fresh acorns tied to the appropriate season. A carried nut can come from an existing cache on a winter run. Test both daylight and moonlight. Winter can be dry, an autumn night can be warm and a summer storm can leave a soaked branch.

Use these same conditions for [wildlife](#10-wildlife-at-the-edge-of-the-climb). A sheltered perch can be dry in a shower. A quiet pass behind the trunk is different from a fast approach along a shaking side bough. Keep animals away from the player’s next gap.

### What changes the next step

**Season sets the starting conditions.** Record leaf cover, how firmly leaves are attached, exposed branch area, litter depth and the state left by earlier weather. A snowy opening needs a plausible existing load. Do not grow a deep snow cover in the few seconds before a jump.

**Weather has a direction and a history.** Drive the route from a reproducible timeline of wind vectors, gust fronts, rain or snowfall rate, temperature and light exposure. Derive local shelter from the actual tree and crown. The weather can differ across two faces of a trunk. Time of day changes illumination and drying conditions. It cannot directly switch a surface from dry to soaked or frozen.

**Track individual footholds.** Keep small patches attached to the bark and branch coordinates used by the [contact solver](#07-weight-grip-and-flight). Start with separate patches for the exposed face, lee side, collar, take-off, receiving limb, lower catch and hollow lip. Refine near feet and around abrupt changes such as a leaf edge. A patch stores the following.

| Persistent state | Physical use | Sound and picture from that state |
| --- | --- | --- |
| Grain, relief, slope, shelter and reachable grooves | Establish support, drainage and which claw hooks are available. | Place ripples, drips, impacts and scrapes on the same surface. |
| Water on top and water retained by moss or litter | Work out the exposed film, compression, local grip and retained mass. | Break a reflection under a pad. A small squeeze can push out a drop. |
| Snow mass, depth, compaction, crust and ice coverage | Determine contact height, collapse, the load on the limb and whether a claw reaches wood. | A fresh print, a crust fracture, a second step into the print and a later drip all sound different. |
| Attached leaves, loose leaves and settled litter | Change wind area, move a leaf between the foot and the wood, retain or shed water. | Change the density of rustle. A displaced leaf exposes the matching bark and stops sounding under later steps. |

The same patch supplies [visible detail](#06-making-the-woodland-look-real) and [sound](#08-woodland-sound-day-and-night). Give any leaf, drop or clump that affects contact or causes a distinct impact a persistent identity. Extra particles may illustrate the conditions. Turning those particles off must preserve deposition, branch loads, support, breakage and sound events.

### From a shower to a drying branch

1. **Intercept.** Divide incoming rain between water held above, water falling through gaps and water channelled down the wood. A full crown intercepts some rain, then concentrates drips at specific tips. Oblique rain can wet the windward trunk while the lee face stays sheltered.
2. **Move and store.** Let shallow pockets fill, moss retain water and overflow follow connected downslope grooves. A drip leaving one patch either reaches another or leaves the simulated area. Debit it once. The hollow roof shields the bedding unless there is a real path through the opening.
3. **Load the foot.** Test the pad against the top layer. A slick surface can reduce shear resistance, while an exposed fissure still takes a hook. If wet litter moves, the slip may be between the leaf and the wood. Let the foot follow the moving leaf until it replants or a claw reaches through. Use that relative motion for the scrape and peel.
4. **Dry gradually.** Stop direct rain at the end of the shower. Let retained water drain, drip and evaporate according to exposure. Keep the last wet mark until its water is gone. Leave a distinct sound for the final irregular drips.

[Measurements in two deciduous forests](https://www.jstage.jst.go.jp/article/jjshwr1988/13/1/13_1_17/_article) distinguish canopy interception, water reaching the ground through the crown and water passing down stems. This plan uses those paths. The exact shares, drying times and contact properties need calibration for the chosen oak.

**Water check.** In a controlled example, expose a horizontal 0.025 m² collector to 12 mm of rain per hour for 60 seconds. Before any losses that gives 0.2 mm of water, about **5 g**. The increase in storage plus evaporation, transfer to other patches and runoff leaving the scene must account for that input. Count transfers between patches only once across the whole tree. A spray particle is never a second source of water.

### A gust travels through the crown

Sample one wind field at each branch, the animal, the falling objects and the listener. The near crown can move first, the heavier branch can lag and the squirrel can push off as the wood rises. At the fork, layer the readable approach gust onto the existing weather once. Preserve the sign and timing of the combined wind in the leaves, coat, shadow and sound.

- **Wood.** Use air velocity relative to the moving branch. Apply force at the exposed area, with a lever arm back to its attachment. Let leaves fold and turn. When the leaves come off, the remaining wind area, retained water and rustling surface decrease together.
- **Animal.** A modest crosswind can deflect the body in flight. Include it when assessing the gap. Use the same relative air for fur motion and the rush around the head. Keep the mass trajectory continuous through release. No extra sideways shove at a trigger.
- **Leaves.** A vulnerable leaf releases once its attachment gives way. Carry the twig’s velocity into the fall. Let the blade turn, flutter, catch, collide, slide or settle. Transfer its water and mass with it. A dry leaf can lift again. A wet one may stay until peeled. Keep a nearby leaf in the simulation when the camera turns away.

**Wind check.** For a fixed test plate with unchanged drag coefficient and area, doubling relative wind speed should quadruple drag. Reversing the wind reverses the force. Air moving with the plate gives zero relative drag. Use [NASA’s drag equation](https://www1.grc.nasa.gov/beginners-guide-to-aeronautics/drag-equation/) for this control. [Seasonal measurements of wind force on a tree](https://www.sciencedirect.com/science/article/pii/S0167610524003295) show why a flexible leafy crown needs a changing effective area. Never prescribe the same sway again in the renderer.

### A snowy branch has two heights

The foot first meets snow. The hard wood lies underneath. Compress the snow according to load and contact area. A crust may hold briefly before it breaks. A claw can only catch the bark if the tip reaches an accessible groove. On the next step a compressed print has less loose material to displace. A compacted patch can remain heavy even when it looks much thinner.

Track the water content independently of visible depth. Deposit snow on exposed upper surfaces, in catches and against obstructions. Allow slope, shelter, adhesion, accumulated load and motion to influence shedding. A falling clump removes its weight at release, inherits the local motion and produces a second event only if it hits something. Melt transfers mass to liquid storage. Refreezing transfers it to ice. The retained total drops only as water or material leaves the patch through drainage, shedding, evaporation or sublimation.

**Branch check.** Use the example limb from the [physics plan](#07-weight-grip-and-flight). Hold stiffness at 137.3 N/m and damping at 2.52 N·s/m. Use the same reference point as the tip test and add a compact load there. Ignore the animal and wind.

| Controlled comparison | Expected result |
| --- | --- |
| Dry effective mass of 0.35 kg | Damped oscillation near 3.10 Hz. Set the unloaded resting position as zero. |
| Add 2 mm of retained water equivalent over 0.025 m² at the tip | Add 50 g, about 0.49 N. Expect about **3.57 mm** extra static sag and **2.91 Hz** oscillation about the new resting position. |
| Compress that snow, then melt it in place without runoff | The visible contact height changes. The same 50 g remains on the limb. With stiffness and damping held fixed, equilibrium sag stays the same. |
| Shed the full load without a kick | The equilibrium returns to the dry value. The branch starts from its current bent pose and rebounds. It cannot jump straight to rest or play a second release. |

These are calculated test values. A distributed load needs weighting by position. [Snow water equivalent](https://www.drought.gov/what-is-drought/snow-drought/glossary) describes the water held in snow. [Research on snow and tree sway](https://agupubs.onlinelibrary.wiley.com/doi/10.1029/2021WR030972) also identifies thermal effects. That study concerns conifers. Calibrate the oak separately and keep the first test at constant wood properties.

### Keep weather fair and repeatable

For the first route, prepare the six conditions below. Run each in sunlight or under an overcast daytime sky as appropriate, then at night. Use matching initial speeds, steering tests and cameras. A change in the weather may change the result. A change in render resolution, audio output or camera must preserve the result for the same inputs and weather.

| Test | Physical result to check | Listening test |
| --- | --- | --- |
| Spring rain begins, then clears | Exposed bark wets first. A sheltered hold stays available. Wetness persists after the shower. | Rain reaches leaves and bare wood differently. Scattered drips outlast the steady rainfall. |
| Summer gust, full canopy | Compare a still run, wind from either side and the same gust with a bare crown. Measure tip movement and flight endpoints. | Rustle follows the gust across space. The bare version loses the leafy rush while the loaded wood can still creak. |
| Autumn, dry leaf then wet leaf | Track one blade from stem to catch to paw. Repeat with the same approach after it has moved. | Dry crackle, wet peel, then an exposed bark contact. No sound from an absent leaf. |
| Winter, powder then packed track | Compare the first paw with the next paw in the same print. Check loaded sag before and after shedding. | The second plant moves less powder. A released clump has one departure and a separate lower impact if it lands. |
| Thaw, drainage and local refreeze | Follow the water into a groove and check it blocks a hook only where ice actually forms. | Crunch gives way to dripping, then a short hard scrape on ice. No continuous drip from a frozen outlet. |
| Cold, bare, dry winter wind | Keep the fork legible with no leaves, rain or snow. Confirm the sheltered path, leap and lower recovery. | Hear air and twig movement without a summer canopy or a snow crunch. |

**Acceptance.** Check the [difficulty-specific warning windows](#04-nutty) in first person and chase. Every case needs a readable branch dodge, a broad connection and room to settle on the new trunk. Where a leap is offered, show a clean landing, a lower catch and a real miss. Repeat muted and with Reduce Motion. If weather hides a gap, change the approach or shelter before offering that condition.

Once the two-tree route is established, repeat on a wet collar, a displaced leaf and a snow-loaded limb. Then run the full matrix and the [warm-phone checks](#05-native-iphone-and-metal-plan). The examples in this plan have yet to be tested.

---

## 10 Wildlife at the edge of the climb

**A robin stops singing as you pass.** Its claws release the twig, the twig lifts, two quick wingbeats carry it into cover. Keep climbing. The camera stays on the next branch.

**[Step E](#12-development-plan) of the plan.** Keep the initial tilt test free of wildlife, including scripted calls. The forest recording in the game has distant birds in it. They are part of the bed and react to nothing. Allow **one noticeable reaction at a time**, with quiet stretches between. Start with at most one in the first minute, sometimes none. The following four animals are enough. A predator can notice the player without turning the run into a chase.

| Animal | When it belongs here | Response to the squirrel and what to hear |
| --- | --- | --- |
| [Robin](https://www.rspb.org.uk/birds-and-wildlife/robin) | Daylight and twilight through the year. More song on a spring morning, less during the late-summer moult. In wind or rain choose a sheltered twig. | A distant approach earns a head turn. A fast approach or shaking perch interrupts the phrase. Crouch, push off and flap towards nearby cover. Move the sound with the bird. A take-off needs no obligatory call. |
| [Common carder bumblebee](https://www.bumblebeeconservation.org/learn-about-bumblebees/species-guide/common-carder-bee/) | A flowering patch low on the route in daylight, spring to autumn. In [poor flying weather](https://www.bumblebeeconservation.org/learn-about-bumblebees/faqs/bad-weather/) stay sheltered or absent. No winter swarm or night buzz. | Ignore distant steps. When the nearby stem shakes, lift clear, drift with the gust and correct towards another flower. The buzz travels a short distance with the flight and stops at rest. |
| [Another red squirrel](https://www.woodlandtrust.org.uk/trees-woods-and-wildlife/animals/mammals/red-squirrel) | Mostly [by day](https://www.nhm.ac.uk/discover/uk-squirrel-behaviour-what-when-and-why.html). An autumn visitor can be carrying food. Use shorter winter outings and a protected line during showers. | Pause at the sound of claws, turn towards the approach, then bound round the far side of its own trunk. Hind legs drive, front feet catch, tail follows. Give it softer, more distant footfalls tied to its own wood, wetness or snow. |
| [Pine marten](https://www.woodlandtrust.org.uk/trees-woods-and-wildlife/animals/mammals/pine-marten) | Rare. Favour dusk or night on a neighbouring limb. A summer daylight sighting is possible. Reduce winter appearances. Use cover in strong wind or rain. | A nearby scrape can make it stop, turn its ears and follow the squirrel with its head. It may move along its own branch or vanish behind the trunk. Use restrained pad contacts and a rustle. Silence often works best. |

These are proposed behaviours for the British woodland. Check real footage and field recordings before accepting the gait, calls or reaction distances.

### What triggers a reaction

- Use the animal’s position, view past the trunk, the squirrel’s closing speed, audible footfalls and vibration transmitted through a shared twig or limb. Wind and rain can mask sound. A solid trunk can hide the runner. Ignoring the player is a valid response.
- Choose a plausible perch, escape path and shelter using the [season and local weather](#09-weather-and-seasons). Let feet plant and release on the actual moving support. Keep sounds at the source through the [camera switch](#04-nutty). Give each animal time to settle before it can react again.
- Leave the next opening, branch warning, camera change and tree crossing clear. Let the visitor load its own side twig or branch. Keep its weight off the playable landing. If a flight path would cross the player’s line, leave the animal in cover. Never pull the camera towards it or make it a collision target.

### Small proof

Start with one robin on one twig. Compare a quiet pass behind the trunk with a fast, exposed approach. Repeat in rain, at night and with the sound muted. Muting the phone changes what the player hears. The robin can still hear the squirrel. The visible response follows what the bird could sense. Turning the game camera alone must never startle it.

Run the same test for each animal in a suitable season and in a condition where it should be absent or sheltered. Check feet, wings, fur, cast shadows and sound against the animal’s actual movement. Replay the climb with wildlife disabled. Collision times, height, weather and route choices must match. If players steer away from the animal, miss the branch or lose 60 fps, reduce the encounter.

---

## 11 Engine, languages and tools

**Use Swift and a small custom Metal renderer for iPhone, Apple silicon Mac and Apple TV.** Start on iPhone. The aim is the most convincing moving picture the hardware can sustain. Unreal Engine 5.9 is the strongest alternative for building and lighting scenes quickly. Unity remains an option if editing lots of routes becomes the main cost. Android is outside scope.

The [playable build](#nutty--how-to-play-build-and-check-it) uses Swift 6, SwiftUI, MetalKit and Metal Shading Language. Its [renderer comparison](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Metal4/README.md) covers the original Metal queue, native Metal 4 and Metal 4 with spatial scaling. Earlier measurements in this guide refer to the corresponding archived builds.

### Versions checked on 22–23 December 2026

Nutty builds with Xcode 27.3 and the bundled 27.3 SDKs. XcodeGen 2.49.1 regenerates the checked-in project. The app has no third-party package dependencies. The alternative engine and art tool versions below are research notes from 22 December. The [first build](#nutty--how-to-play-build-and-check-it) uses Swift, MetalKit, Metal shaders and SwiftUI. Record exact versions for each comparison. Check the linked channels again before upgrades. Keep the app’s deployment target separate from the SDK used to build it.

| Component | Verified version or channel | Decision |
| --- | --- | --- |
| Developer tools | [Xcode 27.3, 27C47](https://developer.apple.com/news/releases/release-20261214h/) with the [iOS 27.3 SDK](https://developer.apple.com/xcode/system-requirements/) | Matches the selected tools on this Mac, which reports macOS 27.3. Use Xcode Instruments, GPU capture and Metal HUD. No installation needed for this plan. |
| CPU language | [Apple Swift 6.4.4](https://forums.swift.org/t/announcing-swift-6-4-4/91745), Swift 6 language mode | Local compiler also reports 6.4.4. One language for the app, input, course, fixed-step physics, sound events and render orchestration. |
| GPU | [Metal 4](https://developer.apple.com/videos/play/wwdc2025/205/) and [Metal Shading Language 4.1](https://developer.apple.com/documentation/metal/mtllanguageversion/version4_1) | The local Metal compiler reports 32023.928. That is a tool build number. The shader language revision is 4.1. Test the [specific GPU features](https://developer.apple.com/metal/Metal-Feature-Set-Tables.pdf) before relying on them. |
| Test OS | [iOS 27.3.1, 24C101](https://developer.apple.com/news/releases/release-20261221k/) | Dated release reference. The [23 December installation](#development-checkpoint) is separate. Record the actual OS with each timed phone trial. Keep the shipping minimum open. |
| Apple frameworks | MetalKit, QuartzCore, Core Motion, AVFAudio, UIKit and SwiftUI from iOS SDK 27.3 | Use their SDK versions. No separate engine, input or sound package to pin. |
| Offline art | [Blender 5.3.1 stable and 5.2.6 LTS](https://builder.blender.org/download/daily/) | Use the current stable 5.3.1 for the original model, UV work, rig and Cycles comparisons. 5.2.6 is the alternative for a longer support window. Freeze one before authoring. Blender is a proposed tool. |

**Compatibility.** Metal 4 begins on A14-class iPhones with a suitable OS. MSL 4.1 targets iOS 27 onwards. A Metal-capable phone does not automatically support every feature or a 120 Hz display. Check [device families](https://developer.apple.com/documentation/metal/detecting-gpu-features-and-metal-software-versions), drawable formats, scaler capabilities and actual screen cadence independently. Use the [iPhone 17 Pro Max](https://support.apple.com/en-gb/125091) first for adaptive refresh. The 16 Pro and standard 13 remain comparison devices. The app still targets iOS 17, macOS 14 and tvOS 17. The default shader library is compiled for those minimums. The renderer loads a separate MSL 4.1 library on capable hardware running OS 27 or later.

### Engine choices for this particular game

| Route and primary language | Why choose it | What it costs here |
| --- | --- | --- |
| **Native Swift 6.4.4 + Metal 4 + MSL 4.1** | Direct access to sensor timestamps, fixed-step replay, per-pass timing, shadows, material filtering and the actual drawable. No third-party engine royalty. | We own the renderer, import validation, rig evaluation, contact debugging and frame pacing. Apple-specific. No ready-made level editor. |
| **Unity 6.7 LTS** [6000.7.1f1](https://unity.com/releases/editor/whats-new/6000.7.1f1), C#, [URP 17.7.0](https://github.com/Unity-Technologies/Graphics/blob/6000.7/staging/Packages/com.unity.render-pipelines.universal/package.json), Shader Graph or HLSL | Fastest route for frequent visual edits, animation tools, prefabbed branch sets and later ports. [URP](https://docs.unity.com/en-us/engine/6000.7/manual/render-pipelines/universal-render-pipeline/urp-introduction) is the pipeline to evaluate on phone. | Extra engine work per frame, package and build management, custom rendering for close bark and fur. Native timing may need a bridge. Check [Personal eligibility and subscriptions](https://unity.com/products/unity-personal). The URP version is from the matching branch manifest. Confirm the resolved package when creating a project. |
| **[Unreal Engine 5.9](https://www.unrealengine.com/news/unreal-engine-5-9-is-now-available?lang=en)**, 5.9.0 release, C++ and Blueprints | Excellent material, animation, scene and capture tools. Attractive for an existing Unreal art team. Test [Mobile Forward](https://dev.epicgames.com/documentation/en-us/unreal-engine/mobile-rendering-and-shading-modes-for-unreal-engine) with prepared lighting. | Desktop showcase lighting cannot establish iPhone quality. Larger content and build workflow for one trunk. Verify [Apple toolchain compatibility](https://dev.epicgames.com/documentation/en-us/unreal-engine/ios-ipados-and-tvos-development-requirements-for-unreal-engine) and [royalties](https://www.unrealengine.com/en-US/license) before adopting it. |
| **[Godot 4.8 stable](https://godotengine.org/download/archive/4.8-stable/)**, GDScript with optional native C++ | [MIT licence](https://godotengine.org/license/), open editor and source, fast scene iteration. [Mobile renderer](https://docs.godotengine.org/en/stable/tutorials/rendering/renderers.html) offers a Metal driver. | Need to check the selected backend, specialised shaders, motion timing and iOS export on device. [C# export to iOS](https://docs.godotengine.org/en/stable/tutorials/export/exporting_for_ios.html) is described as experimental. Prefer GDScript for this comparison. |
| **RealityKit in iOS SDK 27.3**, Swift and optional MSL | Apple scene management, physically based materials, animation and [custom materials](https://developer.apple.com/documentation/realitykit/custommaterial) make a quick asset viewer practical. | Less direct control over render order, transient targets and reconstruction history. A convincing model viewer still leaves the motion and performance questions. |

### Unreal or native Metal for the best picture?

Unreal is an engine. Metal is Apple’s graphics API. Unreal itself renders through Metal on Apple platforms. The choice is between using Epic’s renderer and tools, or owning the rendering path. Neither has a measured advantage in Nutty yet.

**Why native leads here.** A player stays centimetres from one known trunk. Prepare indirect light around it, keep a small detailed area for claws and moving shadows, and simplify what lies beyond the next fork. This concentrates the frame budget on the parts that convince at speed. One Apple codebase can share physics, source assets and shaders. We still have to build the import, animation, material, shadow, debugging and performance tools. Metal 4 does not create photorealism by itself.

**When Unreal would win.** An artist can iterate on materials, lights, skinning and animation together in the editor. If that gets us a visibly better moving paw and collar at a sustained 60, or equal results with substantially less engineering, use Unreal. For the phone comparison use the shipping mobile renderer with baked lighting, starting with Mobile Forward. Epic calls the [iOS desktop renderer](https://dev.epicgames.com/documentation/en-us/unreal-engine/using-the-desktop-renderer-on-mobile-in-unreal-engine) beta. Its [5.9 platform notes](https://dev.epicgames.com/documentation/unreal-engine/unreal-engine-5-9-release-notes?application_version=5.9) list the iOS SM6 path as beta on iOS 26+ and A17 Pro or better. Do not depend on desktop showcase features across these targets. On [macOS](https://dev.epicgames.com/documentation/en-us/unreal-engine/macos-development-requirements-for-unreal-engine), Epic lists software Lumen on M1+, with Nanite and virtual shadow maps in beta on M2+. Mac results only establish Mac quality.

**The deciding shot.** The plan drops this comparison. If the engine is ever in question again, take one 3 m section around the tightest dodge, two loaded paw plants, a grazing turn and the crown against the sky. Use a longer approach so the warning starts outside the crop if necessary. If deciding whether to change engines, compare that section before extending the whole forest. Give both paths the same original geometry, surface maps, lighting reference, contact poses, camera samples, drawable size and a comparable tuning allowance. Judge blind clips on the same phone. Record actual internal resolution, missed presents, thermal trend, memory, latency and authoring time. Then run the full 18 m test on the preferred path. A short comparison cannot qualify the game.

### One simulation, three presentations

| Target | First control and framing | Proposed picture and timing |
| --- | --- | --- |
| iPhone | Portrait, calibrated tilt, stable local upright. | Full close bark, true contact shadows and a clear exit. [Test 80 fps on ProMotion](#05-native-iphone-and-metal-plan) and keep 60 as the baseline. Accept 90 where supported. 120 is optional. |
| Apple silicon Mac | Landscape, analogue stick or keyboard. Frame the same vertical decision area and reveal more forest at the sides. | Match the active display. Prefer a sustainable 80–90 fps when available. Treat 120 as optional. Spend spare time on denser silhouettes, longer shadow reach and higher texture resolution. Check frame times at the actual window size. |
| Apple TV 4K | Landscape from sofa distance. Try analogue stick plus directional remote input, with a visible pause and restart. | Target 60. Begin with a 1,920 × 1,080 internal trial, compare with higher resolutions and report final output separately. [Apple’s fourth-generation specs](https://support.apple.com/en-gb/149359) list up to 2160p60 output. A 4K output signal says nothing about internal render cost. |

Use one signed turn request. Match the time to full steer and reversal to the feasible course. Rate-limit digital input, test rapid left/right taps, and check [directional remote behaviour](https://developer.apple.com/news/?id=33cpm46r) on hardware. Maintain one course clock, hit shape, grip solver and height rule. Preserve the first visible warning in each aspect ratio. Measure TV input-to-screen delay including the television. A wider field of view must not expose a later branch earlier in a competitive comparison.

All three local SDKs report 27.3. [Metal 4 command queues](https://developer.apple.com/documentation/metal/mtl4commandqueue) have an OS 26 availability floor across iOS, macOS and tvOS. MSL 4.1 needs OS 27. Query [the actual GPU family](https://developer.apple.com/documentation/metal/mtlgpufamily/metal4) and individual feature support. A valid SDK alone does not confirm a device. Start with these current SDKs. Nutty uses the new queue on supported single-sample hardware from iOS 26, macOS 26 and tvOS 27.2. The TV path currently shares the availability check for the MetalFX implementation. Simulators and multisample studies use the original queue.

### Optional offline compute

The [current asset jobs](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Kit/README.md) use C++23. Their cluster targets are [CUDA 13.5.1](https://developer.nvidia.com/cuda-toolkit-archive), [NVCC 13.5.79](https://docs.nvidia.com/cuda/cuda-toolkit-release-notes/index.html), [GCC 16.2](https://gcc.gnu.org/releases.html) and Python 3.15.3. The [Linux tests](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Review/Toolchain/README.md) compiled the six GPU kernels for x86-64 and Arm hosts. The older CUDA 12.7 version of these jobs [ran on the cluster](#woodland-04--paws-branches-and-leaves) on 23 December. The 13.5.1 version has never run on a GPU, and nothing in the [plan](#12-development-plan) needs it to. Mac CPU tools use Apple Clang. These tools run offline and add no dependencies to the app.

The [AIRR asset experiment](#14-research-notes-for-the-oak) produced two test layouts from a single oak scan. The [offline studies](#oak-at-8k) use estimated lighting. A measured comparison is still due. Either engine can use cleared, baked results. Keep remote compute off the critical path.

### What each part owns

| Part | Choice | Boundary |
| --- | --- | --- |
| App and input | Swift, UIKit-hosted MetalKit view, SwiftUI for pause and settings, [Core Motion](https://developer.apple.com/documentation/coremotion/getting-processed-device-motion-data) | One drawing clock. Motion produces timestamped demand. The interface never drives the solver. Include a clear [motion usage description](https://developer.apple.com/documentation/bundleresources/information-property-list/nsmotionusagedescription). |
| Physics | Swift value types, vectors and a bounded contact solver at 120 Hz | Radial steering, swept body, planted supports and recovery. A large rigid-body engine would still need custom claw and bark constraints. Profile before considering a C++ kernel. |
| Graphics | Swift issuing [Metal 4 commands](https://developer.apple.com/documentation/metal/mtl4commandqueue), MSL shaders and optional MetalFX Spatial. MetalFX Temporal remains a phone experiment | Prepare the opaque and shadow passes first. Track memory lifetime, residency and barriers explicitly. Reuse command storage after GPU completion. Compare single-sample MetalFX with a native reference. Keep at most 2× MSAA as a fallback on the spatial or native path. Leave generated frames off during play. |
| Sound | Swift events into [AVAudioEngine](https://developer.apple.com/documentation/avfaudio/avaudioengine) | Preload short clips. A grip has one timestamp shared by paw, shadow and sound. Keep loading and object churn away from the audio callback. |
| Content | Blender masters, [glTF 2.0](https://www.khronos.org/gltf/) interchange for mesh, skin and clips, separate source maps, later ASTC textures and prepared audio | Test metre scale, handedness, tangents, material channels, alpha, skin weights and a single planted toe before wider conversion. Export route and contact data explicitly. No general importer needed in the frame loop. |

**Language alternatives.** A C++ core with Objective-C++ or Swift bridging is sensible if a non-Apple port or an existing native solver becomes a requirement. It adds interoperability and lifetime work immediately. Swift already calls Apple frameworks directly. C# fits the Unity option. For the selected route, use MSL for GPU work and keep all gameplay in Swift. No extra runtime or scripting layer in the [first climb](#12-development-plan).

---

## 12 Development plan

**25 December 2026.** This is the one place that says what comes next. The other chapters hold the detail. If they disagree with this page, this page wins. [progress.md](https://github.com/magrathean-uk/Nutty/blob/main/progress.md) ticks off every plan of every chapter.

**Next.** The owner played the build of 25 December, 14:20, on hard and from behind. What was wrong with it sets the order now, ahead of the steps further down.

| Asked for on 25 December, afternoon | State |
| --- | --- |
| "We drop to 25 FPS now on this pro phone, which is very bad" | Much better, not finished. The scene is drawn at 1.9 million points and brought to the size of the screen by the lens, bark, leaves and the ring have quicker pixels and meshes, and a late phone gives up one thing after another. The next build on the phone took 14.0 ms on the GPU at the median, where the one before took 22.5, and showed 58.6 pictures a second, where the one before showed 44.6. 3 pictures in 100 still came late. |
| A debugger that collects everything | Built. The recorder keeps each picture's times, each second, each event, films of what went wrong, and the log. `Tools/phone-read.sh` fetches it and writes a page. |
| "I played it on hard, but it was piss easy" | Built. Hard has rows closer together, less warning, stronger weather and fewer hearts. A model player with the owner's reactions lasts 87 s on hard at the median, 230 s on standard. The proof that every tree can be climbed holds for each pace. |
| Things to collect larger, easier to see, with light | Built. They are larger, glow, and light the bark round them. |
| Very few fireballs that burn through every branch, a burning squirrel, singed fur that grows back | Built. The squirrel burns for a few seconds, limbs burst and leave a mark on the trunk, the coat is ash and stubble afterwards and grows back in steps. Fire lights the wood, and one hears it. |
| Trees "cut with a fine knife", also at the start screen | Built. The outline of trunk and limbs has the shape of its bark. |
| Glitches when something is changed in Options | Cause found and mended: the oak on the start screen was swapped for another. Options no longer hold up the picture either. |
| Footmarks in snow | Built, for each paw, with snow that is pushed aside. |

| Asked for on 24 December, evening | State |
| --- | --- |
| No holding the phone still before a start | Built. A tap starts at once, and neutral is the usual hold of the last second. |
| Only Start and Options on the start screen | Built. The practice oak is left to the tests. |
| No pauses out of nowhere | Built. Late readings or a phone held nearly flat paused the climb. Neither can now. |
| No texts about tilt | Built. They are gone from the start and pause screens. |
| A run that speeds up fast | Built. From 2.75 to 5 m/s in 15 s, with rows, trails and trees spaced for the pace. Above 2 m/s the squirrel bounds, both hands and then both hind feet. Steering is one and a half times as strong as before; whether that feels right is for the owner to say. |
| The best picture we can make, like real life | Built, and still the first aim. See the table below. |
| Apple TV | Waits, on the owner's word. |

**The picture.** Each part has shader and Swift files of its own, so that several people can work on it side by side.

| Part | What it was | What it is now | Still weak |
| --- | --- | --- | --- |
| The squirrel | Smooth orange tubes for arms, bald places, no light in the coat. | Arms with elbow, wrist, jointed fingers and hooked claws. Single hairs on the start screen, fine tufts in play. A tail that hangs like a spring. A leap in one long line. | A smooth band under the jaw close up. |
| Other trees and sky | One soft photograph and 14 grey poles. | A ring of trees grown from trunk to twig, paler with distance, over a floor with ferns and fallen wood. A sky worked out from the air, with clouds that drift. The crown opens to the sky at a leap. | |
| Bark and branches | Blurred near the paws, branches like hoses. | Five kinds of tree with nine sorts of bark. Plates and furrows with depth that also shape the outline, moss that grows from the furrows, torn wood that splinters. No trunk is straight. | Smooth between the furrows, like clay, from an arm's length on. |
| Leaves | Flat cards in one green. | 48 scanned leaves with fold and veins, lit from behind, that turn one by one in autumn. | |
| Life | None. | Ivy on one oak in three, bracket fungi, old holes, ferns. A robin, a bumblebee, a second squirrel, a pine marten at dusk. | |
| What is slippery | Two flat sheets. | Hanging moss, cushions and stars with drops on their tips. Clear ice with cracks and bubbles that shows the bark below. Single wet leaves over a film of water. | Ice costs more than it should. |
| Light | A different haze and exposure in every part. | One light, one shade, one air. Warm dusk, readable night. The camera behind the squirrel no longer slides about beside limbs. | |
| Finds | A glossy red heart. | A wild strawberry, a ripe acorn in moss, maple keys on a thread, drops of amber resin. | |

On an M3 Pro at 1.55 million points, about what a phone draws, a frame with four samples takes 4.7 ms through its eyes, 5.4 ms from behind and 4.2 to 4.5 ms in a leap, at the median. Burning takes 6.5 ms from behind. The phone takes 2.5 to 3 times as long. When it gets hot or late it gives up rays, fine relief, sun rays in the air and at last two of the four samples.

**What comes next.** The work stopped on the evening of 25 December on the owner's word. [progress.md](https://github.com/magrathean-uk/Nutty/blob/main/progress.md) lists what was begun and put aside, and what is worth doing next.

### What you can play today

**The endless climb.** Tree after tree, each about 185 metres tall at full pace and grown from a seed, a leap every 38 s, with a short leap by itself from one to the next. Three hearts, a slide and recovery after a hit, acorn trails, a heart now and then, a boost and a charge that breaks one branch. The day moves on as you climb, a shower passes over now and then, and some oaks are in autumn leaf. Only the last lost heart ends the run. You can watch through the squirrel's eyes or from behind. [How it works](#nutty--how-to-play-build-and-check-it).

**The practice oak.** The same dry oak in daylight as before, 18 m high, with four forks on the front route. A clean run takes 12.5 s and stops at the crown. Only tests and measurements open it.

The player steers round the full trunk by tilt, drag, keys, controller or Apple TV remote. A brush costs speed. Wind moves the outer wood, the leaves, the hair, the shade and the sound, and never the collision.

It runs on iPhone, Mac and Apple TV. An early build was on the owner's iPhone 17 Pro Max on 23 December. That build could not draw faster than 60 Hz, because [the setting for ProMotion never reached the app](https://github.com/magrathean-uk/Nutty/issues/1).

**What the owner said on 24 December.** The endless build has been on his phone since then. The trees were too short, so there were too many leaps, and in a leap the trees around had no ground. A tree is now sixty metres tall instead of seventeen, and every trunk stands on a real forest floor. He also chose the squirrel for the app icon and asked for it on the start screen. The first one looked like a toy to him, so it is now a real red squirrel with every hair of its own.

**What the owner said after the first try on 23 December.** The run ends too soon. The wood looks flat. The leaves seem to move together. The endless climb, the shaped trunks and the leaves on their own stalks are the answer to those three. Whether they are a good one is for the owner to say.

### What the evidence says

The [CPU study](#one-oak-from-the-squirrels-viewpoint) finished on 24 December. Its tables were recomputed for this plan and agree with its page.

| Result | What it changes |
| --- | --- |
| The offline tools put the camera, claws and wood where the game puts them. 9,372 poses and all 243,252 comparable Metal samples matched. | Keep them as the check for any change to the camera, paws or course. |
| All 8,192 random layouts of the 18 m course could be finished, each by at least 73 of 512 scripted drivers. Holding neutral finished about 8% of them. | The layout rule is good enough for the endless climb. Throw away any layout that neutral can finish. |
| Letting go of the last turn earlier or later changed the finish rate by at most 0.26 points, and every shift caused new losses. | Leave steering to the player. No release help. This line of research is closed. |
| Approaching the first fork without steering, 10.8% of the wood in the nearer opening was visible 1.2 s before the hit, and never more than 43.7%. The other opening stayed out of sight. The round trunk hides them. Leaves and paws do not. | The first fork is the weakest view and the first thing a new player meets. Fix its shape and approach before adding decoration. |
| All six refinement checks of the hair simulation failed. Changing the solver moved the tips further than adding groups of hairs did. | Drop the simulation, and the choice between 24 and 48 groups. Bend the hairs the game already draws and judge that by eye. |
| By calculation, the full 8K trunk map gives only 0.24 to 0.30 texels per pixel under the paws. Shipping a larger trunk map is therefore not enough. | Make the close-up bark the game already has denser near the paws. |
| At best, a shadow table with 16 directions had about half the error of one with 8, on blocks of 8 pixels. Storing the numbers more precisely gained almost nothing. | When bark shadows are tried, start with 16 directions on one patch. It is polish, after shape. |
| 13 of the 72 modelled branches have a near twin, and all 13 are stubs. A mesh with 2.2 times the triangles left the outlines as they were. | Start from the 18 mm forks, sweeping and drooping limbs. Count the healed stubs as one shape. |
| The CPU rebuilt all 396 woodland maps. 99.9955% of pixels match the GPU set exactly. | Map baking never needs a cluster again. |

**What it does not show.** Nothing about a phone, a frame rate, a human player or how anything sounds. The pictures are not a target for the game either. The offline renderer skips the texture filtering, the moss and the blend where a branch joins the trunk. The hard lip in its stills is [not in the game](#the-hard-lip-is-not-in-the-game).

### The order

Two tracks run side by side. **A** makes the game longer. **B** makes the wood look real. Each step ends with a build the owner can play.

| Step | What the player gets | State |
| --- | --- | --- |
| **A1 · Past the finish** | A second climb beside the practice oak that does not stop at 18 m. | Built. The practice oak still gives the same 6,157 contact and 1,039 course results. |
| **A2 · Hearts and acorns** | Three hearts, recovery after a hit, curved acorn trails, the best mark beside the height, a count-in after a pause. | Built. A hit costs exactly one heart. |
| **A3 · The next tree** | One short automatic leap to another oak. | Built, straight off the broken top instead of along a bough. There is no cut, but on 25 December the owner saw the next tree come in as if it loaded. That is put right in C0. |
| **A4 · No end** | Linked trees made from tested layouts, with a boost and a charge. | Built. [What was tested](#what-was-tested). |
| **B1 · One real fork** | Trunks with a body of their own, deeper furrows, a cleaner underside, a shadow under each paw. | Built, and the fork still pinches where the limb meets the trunk. |
| **B2 · Leaves and hair** | Near leaves swing on their own stalks. One gust crosses the crown. Hairs bend and spring back. | Built. |
| **B3 · All forks** | The better wood on every tree in the run. | Built with B1. Twelve growth patterns in changing order, and since 25 December seven characters of oak that can be told apart at a glance. |
| **C0 · Nothing appears in sight** | Whatever is there was there before one could see it. The next tree stands beside the one being climbed all the way up. The wood round about does not change its tops or its colour in a leap. Leaves and ivy are full before one can tell them apart. Trees are grown two ahead. No frame comes late. | Built on 25 December. `Tools/pops.sh` looks for anything that appears, and `Tools/hitch.sh` for late frames. The light of the next tree is traced in small bites, because on the phone one picture took 75 ms right after a landing. |
| **C · On the phone** | After every step above: a build on the owner's iPhone. First a steady 60, then 80, with 120 optional. | **Next.** [The phone list](#what-only-a-phone-can-show). |
| **D · Variety** | A leaning oak and a storm-damaged oak, then pine and birch. Three paces. The view from behind with the full animal. | Built. Scots pine, silver birch, cherry and beech stand beside the oaks, each with bark, limbs and leaves of its own. Trunks lean and bend. A leap offers two trees to land on. |
| **E · Living wood** | Day to night, rain and drying, wind that is heard first, autumn, snow. One robin. | Built: day and night under a sky worked out from the air, a whole year with spring, summer, autumn, snow, ice, fog and thaw, showers and wet bark, a robin, a bumblebee, a second squirrel and, at dusk, a pine marten. Bark that is wet, frozen, mossy or snowed on lets the claws slide a little. |
| **F · Apple TV and store** | Apple TV with a real controller and remote, more iPhones, then store material. | Open. Nothing goes to Apple without the owner's word. |

**Order.** C first. What the owner finds on the phone comes before D, E and F.

#### What was tested

| Question | Answer on this Mac, 24 December |
| --- | --- |
| Can every tree be climbed? | Yes. A tree is four stretches of four rows. 10,000 grown stretches were each finished by a simple driver from the angle at which it left the one before, and so were the 2,500 whole trees they make. Neutral steering or a full turn held all the way never got to the top of any stretch. |
| Is there time to react? | From the moment a row comes into view until the last useful turn there are at least 1.108 s, and 1.375 s in the middle of the range. A boost only starts well below a row and ends before the row after next comes into view. |
| Does a long run drift? | 250 leaps in one run, 15 km of climbing, no error in the metres. Height is counted within each tree, so it never loses precision. |
| Does the same seed give the same run? | Yes, tick for tick, and a recording of an endless run can be replayed and is checked against the rules. |
| Does the leap stay out of the wood? | 120 leaps between grown trees. The eye never comes nearer than 7.7 cm to wood, and passes 40 cm over the broken top. |
| Does a new tree cost a frame? | A tree is grown and built in the background in about 0.2 s, long before it is needed, and takes 95 MB. In a live run over two trees none of 6,365 frames took longer than 25 ms. |

What the code took for granted before is settled too: a limb has a number, the bark map turns with each tree, two trees can stand in one scene, and the sky glides on during a leap. These came from the [review of what the endless climb needs](https://github.com/magrathean-uk/Nutty/issues/11).

### What only a phone can show

The code is in place for all of these. Each needs a minute with the real thing.

- The endless climb: is it fun for five minutes, is the first heart lost for a fair reason, and does the leap feel good or make you queasy?
- Frame rate and heat over ten minutes of the endless climb. At 1,206 × 2,622 a frame of the climb takes the Mac's GPU 1.94 ms at p95 and one from behind 2.24 ms. On 23 December it was 1.40 ms.
- Tilt: does the first turn go the way the hand means, and does a quick retry start by itself once the phone is steady? ([10](https://github.com/magrathean-uk/Nutty/issues/10))
- The 120 Hz button: does the frame counter show about 120? ([1](https://github.com/magrathean-uk/Nutty/issues/1))
- Auto-Lock at 30 seconds: does the phone stay awake through a few controller runs? ([4](https://github.com/magrathean-uk/Nutty/issues/4))
- iPhone Duo, if one is at hand: lean left and right with it folded and open. ([23](https://github.com/magrathean-uk/Nutty/issues/23))
- Apple TV with a controller: does a light push turn slowly, and does holding the stick keep turning? If not, host the game in a `GCEventViewController` and read the buttons from the controller while climbing. Reading the remote's own direction pad for gentler turns belongs to the same piece. ([3](https://github.com/magrathean-uk/Nutty/issues/3))
- The sound of the wood on the phone's speaker, next to the [alternative mix](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Previews/Breeze-mix.mp4).

### Every other idea on record

Nothing here is lost. **Built** means it is in the game. **Keep** means it has a step above. **Later** means it waits for the step named. **Drop** means it should not come back without a new reason.

| Idea | Verdict | Why |
| --- | --- | --- |
| [Three hearts, recovery, acorn trails, best mark](#04-nutty) | Built · A2 | They make a longer climb worth it. |
| [Speed and Fireball](#04-nutty) | Built · A4 | Winged seeds give two seconds of speed. A burning clot of resin, very rare, burns through every branch for a few seconds. |
| [Shield](#04-nutty) | Drop | Hearts and Fireball already do this. |
| [Three paces](#04-nutty) | Built · D | Easy, Standard and Hard, each with a wood laid out and proved for it. |
| [Practise the fork you missed](#practise-the-fork-you-missed) | Built · D | One button on the result, only when a branch ended the run. |
| System buttons on the start, pause and result screens | Built | The owner wants native controls. |
| The squirrel on the start screen | Built | The owner asked for it. A lifelike red squirrel waits beside the trunk in the pose of the app icon, and the camera moves into its head on Start. |
| [Count-in after a pause](#04-nutty) | Built · A2 | Only in the endless climb. |
| [Challenges, lifetime figures, coats, friends' marks](#04-nutty) | Partly built · D | 32 goals one after another, records, and eight coats that acorns earn. Friends' marks would need a service, and wait. |
| [Story, shop, paid retries, boosts](#04-nutty) | Drop | No use for them in this game. |
| [Result screen with trees and acorns](#04-nutty) | Built · A3 | Since 25 December it names the cause and shows the side of the branch that was caught. |
| [A mirrored route](#04-nutty) | Drop | Every grown tree is a new route to both sides. |
| [Tilt by position instead of by rate](#14-research-notes-for-the-oak) | Later · C | Only if players overshoot on the phone. |
| [View from behind, full animal and tail](#05-native-iphone-and-metal-plan) | Built · D | The same lifelike squirrel. Through its eyes stays the default. |
| [Changing trunk shape, flexible limbs, physical leap](#07-weight-grip-and-flight) | Partly built · D | Trunks bend, and one chooses between two trees in the leap. For the rules the trunk stays a straight cylinder of 30 cm. |
| [Four-foot contact solver, grip and slip](#07-weight-grip-and-flight) | Grip built · E | Wet, frozen, mossy and snowed bark let the claws slide. A solver for four feet is not needed. |
| [Branch breaks](#07-weight-grip-and-flight) | Built · A4 | The limb goes and ten pieces fly. |
| [Wind that pushes the squirrel](#09-weather-and-seasons) | Built · E | Gusts push, and are heard before they come. |
| [Seasons, rain, snow, night](#09-weather-and-seasons) | Built · E | A year of 450 m to a season, with day and night. Options can take the effect on the grip away. |
| [Robin, bee, second squirrel, marten](#10-wildlife-at-the-edge-of-the-climb) | Built · E | Away from the line, never in the way, heard before they are seen. |
| Hawk as a threat | Drop | It belongs to [the film](#02-why-the-forest-in-the-film-feels-real). |
| [Shaped fork, relief, contact shadows](#06-making-the-woodland-look-real) | Built · B1 | The owner found the wood flat. |
| [Leaves that move apart, one gust](#06-making-the-woodland-look-real) | Built · B2 | The owner saw the leaves move together. |
| [Hair that parts in the wind](#16-fur-wind-and-woodland-variety) | Built · B2 | By bending the hairs already drawn. |
| Simulated hair, 24 or 48 groups | Drop | Failed its own checks. |
| [Near twigs, separate crowns and haze behind them](#06-making-the-woodland-look-real) | Built · D | The next tree stands there from the start, see C0. The crowns round about are grown with a twig for every leaf. |
| [The sky opening at a crossing](#15-effects-and-immersion) | Built · D | The crown ends below the leap, and the sky stands open over it. |
| [Close-up of the hollow with an acorn](#06-making-the-woodland-look-real) | Drop | It is off the climb. |
| [Wet fur](#16-fur-wind-and-woodland-variety) | Built · E | Darker streaks and beads of water in the coat. |
| [Bark shadow table](#14-research-notes-for-the-oak) | Later · after B1 | 16 directions, one patch, on the phone. |
| [Woodland library: 72 branches, 96 leaves, 48 coats](#woodland-04--paws-branches-and-leaves) | Keep · D | Shapes to model from. None is ready to drop in. |
| [Own scans of a real fork and own recordings](#13-source-assets-for-the-one-tree-proof) | Later · after B1 | Only if the modelled fork falls short. |
| [Alternative wood and claw mix](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Wind-Foley/README.md) | Keep · C | Ready. Needs one listen on the phone. |
| [Sounds for catch, pickup, break and flight](#08-woodland-sound-day-and-night) | Built · A2 to A4 | Each arrived with its feature. |
| [Night and dawn sound, sound placed in space](#08-woodland-sound-day-and-night) | Partly built · E | The birds stop at night and rain is heard. Stereo from the side of the branch stays as it is. |
| [Taps for a hit, a landing and a break](#15-effects-and-immersion) | Built · A3 | Never for a graze, where they could disturb the tilt. |
| Music | Later · after D | Nobody has asked for it, and it would cover the wood. |
| [Steady 60, then 80, 120 optional](#05-native-iphone-and-metal-plan) | Keep · C | 80 comes before 120 because it costs less heat. |
| [MetalFX Temporal](#15-effects-and-immersion) | Drop for now · C | It needs the movement of every hair and leaf. The lens enlarges the picture itself, after AMD's FSR 1. |
| [Spatial scaling, light MSAA](#15-effects-and-immersion) | Built · C | Four samples, and 1.9 million points on an iPhone. |
| [Ray tracing](#15-effects-and-immersion) | Built · C0 | Where it pays: the light of a whole tree is traced once while it is made, and the shade under the animal live, for 0.1 to 0.3 ms on an M3 Pro. Generated frames wait: they need the movement of every hair and leaf and answer the tilt one picture later. |
| [Body shadow, a fleck in the fur, bright glints](#15-effects-and-immersion) | Built | With the sun rays, soft glow and wide range of light of 25 December. |
| [Unreal, Unity, Godot, RealityKit](#11-engine-languages-and-tools) | Drop | The Metal game works on three platforms. |
| [A C++ core for other platforms](#11-engine-languages-and-tools) | Drop | No other platform is planned. |
| [Web version with OpenGame](#03-what-opengame-adds) | Drop | It would test nothing this game needs. |
| [What *Nuts!* did in 2011](#01-the-squirrel-game-from-early-ios) | Keep | Trails, hearts, powers and rival marks came from there. The art and code are our own. |
| [One day on AIRR](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/Day-plan.md) | Drop as written | The CPU study did nearly all of it. Only GPU speed, a fitted wrist and the loading test are left, and nothing playable waits for them. |
| [Six larger research studies](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/Programme.md) | Later | Take one only when a step above gets stuck. |

### Decisions for the owner

| Question | Recommendation |
| --- | --- |
| Through its eyes or from behind, which should be the first thing a new player sees? | Its eyes, until you have tried both on the phone. |
| Is the endless climb fun? | Play it for five minutes on the phone. Say what annoys you first. That decides what comes next. |
| Which comes after the phone test, new kinds of trees or weather that changes the grip? | New trees. They change the line you take. |
| Test with ten strangers, as this chapter used to ask? | No. The owner plays each step, and a few friends try the first fork without help. |
| Close the AIRR day? | Yes. Keep the inputs, drop the job. |
| Swap in the alternative wood and claw sounds? | Decide by ear on the phone. |

### The hard lip is not in the game

The same three moments, drawn by the game above and by the CPU renderer below. Samples 297, 1872 and 3443 of the [replay packet](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/Format.md).

![Above: the game. The branch grows out of the trunk without a ledge. Below: the offline renderer. A pale ledge runs along the foot of the branch.](https://raw.githubusercontent.com/magrathean-uk/Nutty/main/Captures/Same-poses.jpg)

The shapes agree. The ledge at the foot of the branch exists only below, because the CPU renderer leaves out the blend between the two pieces of bark. The blocky bark in its large still has a similar cause. So the offline pictures are good for checking positions, and wrong as a target for the look.

The game has its own weak spot there. On the underside of the branch the moss and bark are smeared where the two surfaces meet. That goes into B1.

### How to reject a bad endless run

| Trial | Required result |
| --- | --- |
| A minute without pickups | Pass 18 m, cross at least twice, keep the same tilt calibration and still have a valid next route at 60 s. Repeat following the acorns. Watch for unexplained deaths and choices hidden by a bend. |
| Hearts and Fireball | Compare a graze, a direct hit, a heart at full health, a recovery and final loss. Hit the same branch with a charge. Exactly one break, no lost heart, no ghost obstacle. Keep the charge through a clean dodge and transfer. |
| Speed and warning | At 1.25× Standard, 1.5 × 1.25 × (1.1 + 0.10 + 0.35) = **2.90625 m** of initial warning distance under the example assumptions below. Start near 2.91 m. Validate the real last safe input, including speed changes. Place the pickup elsewhere if either taking or skipping it traps the player. |
| Landing | From each allowed entry test both edges, slow and boosted approaches, power expiry in flight and a lower catch. Expose the destination for at least 1.5 s before the final decision. Leave at least 1 s of clear climbing after contact before a fresh warning. Give each dodge its full warning too. |
| Generation | Trial 10,000 seeded joins. Check reachable paths across neighbouring pairs with and without rewards and reject dead ends. Try neutral and held turns with pickups active. Neither should survive indefinitely. Record counterexamples. Inject a late tree load and verify a prepared crossing is already available. |
| Memory and time | Maintain a bounded set of live trees, discard unreachable sections and keep lifetime totals separately. Test 1,000 consecutive transfers in simulation for drift, repeated pickups or score errors. Run 20 minutes on the phone including gusts, recovery, a break, a jump and retry. Reject rising memory, repeated stalls or identical trees back to back. |
| Replay | Repeat the same input, layout and conditions at fixed and changing presentation rates. Require identical pickup, damage, release, landing and score events. Pause during a boost and on a jump. Verify resume without consuming play time. |

These are proposed tests. A seeded sample cannot prove every layout fair. Use the [shape and motion comparisons](#06-making-the-woodland-look-real) on the same linked route. Reuse the short course to distinguish a rendering regression from a transfer or streaming cost.

### How the tilt must feel

- Use processed [Core Motion](https://developer.apple.com/documentation/coremotion/getting-processed-device-motion-data) in portrait. Neutral is the usual hold over the last second, found without asking anybody to hold still. On the way into a climb and during a count-in it goes on looking. Use signed lean in the screen plane relative to the calibrated gravity direction. The top of the phone moving right must steer right. Keep steering independent of camera roll. If the screen is nearly horizontal, the angle in its plane becomes unreliable. Steer by the sideways part of gravity there. Never pause and never ask for another hold: on 24 December the owner met pauses in the middle of a climb and rejected them.
- Try **2° of dead zone**, a gentle increase to full demand at **15°**, and a starting cap of **90°/s** round the trunk. At 30 cm radius that is 0.47 m/s sideways. Holding a lean requests speed. Straightening the phone stops further turning as grip permits. Preserve the new line. No magnetic heading, automatic recentring during a turn or forced return to the starting side.
- Request 100 samples/s as a trial. Check [actual delivery times](https://developer.apple.com/documentation/coremotion/cmmotionmanager/devicemotionupdateinterval). Record timestamps and arrival delay separately. Use the newest sample available by each 120 Hz physics tick’s deadline, with time-based smoothing. Compare no filtering against a short 20 ms time constant. Store the consumed demand per tick for replay. Avoid hiding a second lag in the camera.
- When readings stop, hold the last lean for 250 ms, let it fade over the next 250 ms, and go on. Ask the sensor again after a second and let a finger steer meanwhile. Show no text about tilt anywhere. Drag takes over by itself on a device without motion hardware. It cannot stand in for the tilt test.

**Visibility check.** Start with 1.1 s from the first continuously legible cue to the last physical tilt that can save the run. For example, allow 100 ms of measured-system lag as a design ceiling and trial a further 350 ms for the body to clear. That implies a first cue at least **2.325 m** before contact at 1.5 m/s. The final pair now spans 4 m. That leaves 1.675 m between the previous branch centre and the example cue. Measure real clearance and acceleration. If replay already includes sensor latency, count it once. Move the cue earlier or widen the spacing if the first limb hides it.

The [first sweep](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Steering/README.md) changed that last turn. The old 15 m fork left 43 of 100 sampled clean releases with less than 1.1 seconds to choose an exit. The new 16 m fork and two small side shifts let the solver reach all three openings at each of 323 sampled entries. The shortest latest start for **any** available exit was 1.48 seconds across the four approaches. This assumes a 150°/s hand limit, the current motion filter and an extra 100 ms delay. It still needs real input measurements.

### Checks behind each step

These are engineering checks. Run the ones a step touches. The owner judges the feel and the look by playing.

**Can people steer it?** Sweep all four approaches and adjacent pairs, sampling reachable clean entry positions every 5° and incoming turn rates of −90, −45, 0, 45 and 90°/s where reachable. Include boundary contacts, neutral starts and both seam directions. For every intended safe exit, search backwards for the last feasible tilt with measured input delay, bounded hand reversal and actual grip. Report tested cases and failures, including any dead end after a clean first dodge. Refine around boundaries. A sampled grid cannot prove every possible path.

Then let a few people who have never seen it try the first fork without help. Count who turns the right way, who gets past the first two forks by the fifth go and who starts again unasked. If several turn the wrong way, change the view or the fork before any more art. For the delay between hand and picture, film the phone's edge and its screen together at high speed, 30 turns each way. Aim for 100 ms or less at p95 from leaving the dead zone to the first visible turn.

**Which bark size survives the turn?** In B1, lock the light, view, tilt replay and native frame resolution. Swap only the 2K and 4K materials. Compare the nearest grip with the 8K reference and test a local higher-density patch if it visibly helps. Inspect the crossing between A and B, the angular wrap and the same moss passing twice. Record resident bytes, GPU time, shimmer and missed frames. Select the lightest version that survives those checks. Hold those materials fixed while comparing single-sample MetalFX Temporal with native 1×. Reserve 2× MSAA for a native or spatial fallback.

**Does it look real in motion?** Choose the sunny collar, a shaded paw plant, the backlit pair and a scrape before timing. For each take a still and a short full-speed sequence, next to real oak and animal references. Any floating paw, flat branch join, ghosted edge, popping leaf, strobing bark or hidden safe path fails, whoever likes the picture. Real photographs test appearance. An [offline render of these scenes](#the-hard-lip-is-not-in-the-game) tests positions only, because its materials differ from the game's.

**Does that picture hold up?** Begin on the iPhone 17 Pro Max used for the install, then test a standard iPhone 13 at 60 as a lower-end comparison if available. Use a release build and lock scene quality and internal resolution per trial. Compare a native-resolution control against any reconstructed candidate at the actual phone output. Record internal and output sizes explicitly. Use a repeatable sequence of clean passes, scrapes, hits and instant retries. Include live tilt, power and thermal observations. Use the [Metal profiling procedure](#05-native-iphone-and-metal-plan) for each trial.

| Proposed limit | 60 baseline | 80 iPhone trial | 90 if supported | 120 optional |
| --- | --- | --- | --- | --- |
| New scene interval | 16.67 ms | 12.50 ms | 11.11 ms | 8.33 ms |
| CPU and GPU p95 in ms, measured separately | ≤ 5 and ≤ 11 | ≤ 4 and ≤ 8.5 | ≤ 3.5 and ≤ 7.5 | ≤ 3 and ≤ 6 |
| Expected slots over 20 minutes after warm-up | 72,000 | 96,000 | 108,000 | 144,000 |
| Missed slots overall at ≤ 0.1% | ≤ 72 | ≤ 96 | ≤ 108 | ≤ 144 |
| Missed slots in the worst full minute | ≤ 3 | ≤ 4 | ≤ 5 | ≤ 7 |

Apply the same contact and retry rules to every rate. No consecutive misses or repeatable hitch. Each column uses a separate fixed target. The 90 column only applies when the hardware can deliver that cadence. The 120 result is optional.

Set a fixed target clock and one phase for the run. Use consecutive half-open slots centred on each due time. Match at most one distinct presented scene per slot. Do not double-count shared boundaries. Record duplicates, missing presentations and rate changes. A callback, repeated pose from a repeated drawable, generated intermediate or average FPS counter cannot fill a slot. Keep retries in the test. Exclude only deliberate pauses and record their duration. If iOS lowers cadence, report when and why if known. The original target remains unproved for that run.

Keep p50, p95, p99, maxima and sample counts overall, for each close pass and for the last five minutes. Apply p95 limits separately to the full run, close passes and final five minutes. Log the worst minute, thermal state and memory trend. Use the same release revision, camera, assets, replay, quality and audio for the pictures and timings. Associate external footage with the timed run. Obtain clean pixel captures by repeating the same ticks separately if capture overhead changes performance. Label that repeat. Run twice from comparable starting conditions. If temperatures or timings are still changing at 20 minutes, extend to at least 30 and withhold a sustained verdict until stable. Check hand comfort during real play. A single cold burst or an easier scene cannot pass.

Record **phone, OS, build, asset digest, mode, dimensions, evidence clips, slot misses, worst gap, latency, heat, picture verdict and gameplay verdict** together. Leave each result untested until measured. If 60 fails, fix the largest measured cost in the same scene, then rerun. If 80 or 90 fails, use the highest tested rate at or below the preferred cadence that keeps the validated picture and response. A failed 120 test does not block release. Validate adaptive mode separately, including power limits, cooldown and recovery. Report adaptive behaviour separately from each sustained rate.

---

## 13 Source assets for the one-tree proof

**The first oak uses Green Sanctuary and two oak leaf scans.** The branch bases meet the collision surfaces. Older brown leaves appear among the green ones. A full autumn canopy and animal ambience are later work.

Collected on 22 December 2026. The working archive’s `Assets/` directory contains 33 original files totalling **2,940.6 MiB**. This is source storage. The game’s eventual memory and installation budgets must be measured separately. The [game](#nutty--how-to-play-build-and-check-it) contains the derived textures, geometry code and cut audio separately.

**Storage decision · 23 December 2026.** [No fixed installed size target](#16-fur-wind-and-woodland-variety). Keep the best available master, then compare lighter runtime formats at climbing speed. The current 17 game resources total 78.35 MB. Track download size, installed size, resident memory and frame time independently.

### What the playable build uses

The [asset preparation steps](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/prepare-assets.sh) take four wood hits (`wood_hit_01` to `04`) and `wood_cracking_03` from the sound archive. The brush comes from 1.5 seconds into `1106.wav`. A 63-second excerpt of `2749.wav`, starting 162 seconds in, gives a 61-second stereo loop. Its birds are held level, so that no single call stands out. `birds.wav` holds five short calls from the same recording. `claws.wav`, `leaves.wav` and `creak.wav` are pieces of the generated studies in [Wind-Foley](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Wind-Foley/README.md). The [mixer check](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Audio/README.md) covers the bundle and its synthesised fallbacks.

The [nine AIRR sections](#nine-sections-of-a-climbing-oak) supply the trunk. The [renderer](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Renderer.swift) uses compressed atlases, local relief, a moving panoramic canopy on a 36 m sphere and shade [drawn from the leaves of the tree itself](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Dapple.swift) as the sun sees them. The [moving bark comparison](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Relief/README.md) includes the 13 tested shader changes. The Metal test [measures every modelled forearm vertex](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Grips/README.md). The arm geometry is original. There is no animated full-body rig yet.

The [third AIRR study](#first-fork-under-a-moving-sun) returned three 8K directional fields. Its [transfer archive](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Inventory/README.md) contains a height band across Oak-03 and Oak-02. [Compare the returned samples](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-03/Results-9892536/Review.html) against the [CPU witness](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-03/Relief-preview.html).

[Woodland 04](#woodland-04--paws-branches-and-leaves) adds 48 procedural fur studies, 72 branch junctions and 96 leaf variants. It reuses the 8K Jolcham colour, displacement and roughness maps. The new 8K editions of [LeafSet012](https://ambientcg.com/view?id=LeafSet012) and [LeafSet016](https://ambientcg.com/view?id=LeafSet016) are additional CC0 sources, separate from the 2K archives in the original collection. See their [archive digests](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Verification/leaf-sources.sha256) and [exact input map digests](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Verification/inputs.sha256). Keep the new studies offline pending an art review and a timed test.

The 33 originals below, the generated 8K panels and the [game resources](https://github.com/magrathean-uk/Nutty/tree/main/Game/Assets) are separate inventories. The source licences and the conditions of using the research compute resource need separate review before commercial release.

The separate [wind and contact listening test](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Wind-Foley/README.md) includes three generated effects and their signed source data. These files are outside the 33 collected originals and the app bundle.

### Where the files came from

The selected publishers mark these assets [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). Keep authors and links with the files. See [Poly Haven’s asset licence](https://polyhaven.com/license), [ambientCG’s licence](https://docs.ambientcg.com/license/), the [LSU Cloud Forest Library](https://xyz.cct.lsu.edu/) and the individual OpenGameArt and BigSoundBank listings below. Asset discovery powered by [Poly Haven](https://polyhaven.com/) using its [public catalogue](https://github.com/Poly-Haven/Public-API). Descriptions here are our own. The [research links](#14-research-notes-for-the-oak), game history and film are separate references with their own rights.

| Local group | Source and creator | What is useful | Limit |
| --- | --- | --- | --- |
| Structure | [White oak, Hilltop Arboretum](https://xyz.cct.lsu.edu/quercus-alba-01/) by Brendan Harmon, LSU, 27 August 2022 | Terrestrial laser scan. The LAZ header reports 943,101 points and a vertical extent of 6.746 coordinate units. Study taper, fork shape and the spacing of major limbs. | This is American white oak. Verify units and coverage in a point viewer before taking dimensions. Build a separate 18 m English oak and continuous collision surface. |
| Oak · Jolcham | [Jolcham Oak Bark 01](https://polyhaven.com/a/jolcham_oak_bark_01) by Charlotte Baglioni | Two 16-bit PNG sets at 4,096 × 8,192 and 8,192 × 16,384. Each includes colour, OpenGL normal, height, roughness and ambient occlusion. Trial a 1 × 2 m patch. | Species and site can change the pattern. Use the ridges for relief scale studies. Check against English oak before committing. |
| Oak · Bark012 | [Bark 012](https://ambientcg.com/view?id=Bark012) by ambientCG | Independent oak photogrammetry, 2K PNG archive with both normal conventions. Compare how long it stays readable in shade. | Match physical scale and light before blending. Retain only one normal convention during conversion. |
| Leaves | [Leaf Set 016](https://ambientcg.com/view?id=LeafSet016) and [Leaf Set 012](https://ambientcg.com/view?id=LeafSet012) by ambientCG | Green and brown oak leaves, respectively. Each 2K PNG archive includes opacity. Use a few backlit outlines against the sky. | The [leaf tool](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/leaves.sh) packs six green leaves above eight brown ones. [All fourteen](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Wind/test.txt) grow on this oak. |
| Branches | [Dry Branches Medium 01](https://polyhaven.com/a/dry_branches_medium_01) by Rico Cilliers | glTF 2.0, binary buffer and three 2K texture maps. Three meshes, 16,803 triangles across their indexed primitives. Study taper, knots and scars. | Fallen wood has no rooted collar. Never bolt the dry mesh onto a cylinder and use its bounding box as the hit shape. |
| Moss | [Moss 01](https://polyhaven.com/a/moss_01) by Rob Tuytel | The selected glTF contains 12 meshes and 204 indexed triangles. Three texture maps and the separate 2K alpha mask accompany it. | The downloaded glTF uses blend mode with an RGB JPEG. Its alpha mask is a separate file. Check coverage explicitly during authoring. Make the loaded cushion solid wherever a paw compresses it. |
| Light | [Green Sanctuary](https://polyhaven.com/a/green_sanctuary) by Andreas Mischok and [Mossy Forest](https://polyhaven.com/a/mossy_forest) by Greg Zaal | Two 2,048 × 1,024 Radiance HDR panoramas and one 8,192 × 4,096 Green Sanctuary master. Compare dappled light against softer forest shade without changing the wood. | Use one at a time for indirect illumination. Account for any sun already in the map. Keep nearby canopy and occluders in 3D. |
| Sound · impacts | [100 CC0 Metal and Wood SFX](https://opengameart.org/content/100-cc0-metal-and-wood-sfx) by rubberduck | Original archive includes 40 wood files. Shortlist the nine wood hits, four cracks, two breaks and two squeaks. These 17 files decoded at 48 kHz. | A studio wood hit can establish a timing cue. Record real bark, claw, fur and branch strain for final use. Keep cracks out of ordinary near misses. |
| Sound · ambience | [Park ambiences](https://opengameart.org/content/park-ambiences) by Thimras | Wind at 256.8 s and birds at 448.9 s. Both are stereo 48 kHz PCM WAV files. | Park recordings for reference. Audition wind for background noise before considering it for the dry run. Keep the bird recording for phase 4 and check species and location. |
| Sound · friction | [Brush on wood](https://bigsoundbank.com/brush-on-wood-s1106.html) by Joseph Sardin | `1106.wav`, mono 16-bit 48 kHz, 12.69 s. Compare brief friction with the impact shortlist. | Indoor brush recording. Replace with real close bark before the final listening test. |
| Sound · forest | [Forest #4](https://bigsoundbank.com/forest-4-s2749.html) by Joseph Sardin | `2749.wav`, stereo 24-bit 48 kHz, 225.87 s. Use as a distance and air reference. | Birds and wind are mixed together. The game uses it as the forest bed. The [alternative mix](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Wind-Foley/README.md) turns it down. |
| Sound · animals, pine and snow | BigSoundBank by Joseph Sardin, CC0: robin `1667` to `1673`, bumblebee `1000` and `1001`, strong wind in a pine `0146`, steps in snow `0208`, `2890` and `3363` | Mono WAV, 44.1 or 48 kHz. `Game/Tools/animals.sh` makes `robin`, `bee`, `needles` and `snow.wav` from them, and `dawn.m4a` from `2749` (64 seconds from 38 on, a loop of 62). No recording here holds a tawny owl, a great spotted woodpecker, a tit or a blackbird that stands alone. Those four, the squirrel's barks and breath, twigs, drops, litter, and claws on ice and moss are made by `Game/Sources/YearSounds.swift` and use nothing but the wood hits and claws listed here. A recording of each bird under CC0 would be better. The fire (flames, pops, hiss, a limb that bursts, the shake and the sneeze) is made by `Game/Sources/Embers.swift` from noise, resonators and the first moments of the same wood hits. | The snow is under boots. The game uses only the first moments of each step, a quarter higher. |

### Additional references

[Low Sun, Vitrine and the AIRR experiment](#14-research-notes-for-the-oak) are research notes. The ZIP and repository remain separate from the 33 local sources. The [oak material folder](#oak-at-8k) holds 10 derived 8K maps, 20 smaller controls and two offline light studies with previews. Keep these separate from the publisher originals. The [second AIRR study](#nine-sections-of-a-climbing-oak) adds 54 derived 8K maps. See the [concept and icon](https://github.com/magrathean-uk/Nutty/blob/main/Concepts/README.md) for their prompts.

### Checks and gaps

- Compared downloaded Poly Haven files with publisher sizes and content digests. Rechecked SHA-256 on disk. Verified PNG and JPEG structure, HDR dimensions, glTF buffer lengths, buffer-view limits, relative mesh dependencies and ZIP integrity. Left vendor archives intact. Use the source maps inside them. No bundled scene was opened or executed.
- The wood archive contains 100 Ogg files. For a first audition compare `wood_hit_01.ogg` at about 338 ms, `wood_cracking_01.ogg` at about 185 ms and `wood_breaking_01.ogg` at about 565 ms. These are file lengths, independent of the actual impact onset. Align the first transient to contact before any timing test. All four WAVs decoded in full. Park wind is 24-bit and park birds 16-bit.
- Checked the point file’s LAS 1.2 signature, compression flag, LASzip record, point count and bounds. The point payload has yet to be decompressed or visually inspected. Preserve the original for later work.
- **Still needed for the picture.** Original living oak with a measured fork and fine bark patch, a forelimb rig with fixed bone lengths, claw and pad materials, a fitted shadow body and original close woodland photography. A dry branch mesh or generic fur pack cannot establish those contacts.
- **Still needed for movement and sound.** Matched vertical climbing observations, real paw-scale contact recordings on a measured oak sample and a clean quiet woodland bed. File integrity is checked. Art direction, listening quality and iPhone suitability remain untested.

### Added on 25 December 2026

Collected for other kinds of tree, snow and animals. All are marked CC0 by their publishers. The Poly Haven files were compared with the publisher's MD5 sums on arrival, the archives were tested in full, and the sounds open and report their lengths. A folder has one checksum, made from the sorted list of its files and their SHA-256 values.

| Under `Assets/` | Source | What it is for | Bytes | SHA-256 |
| --- | --- | --- | ---: | --- |
| `Pine/pine_bark/`, 5 files | [Pine Bark](https://polyhaven.com/a/pine_bark) by Dimitrios Savva, CC0 | Scots pine, lower trunk | 155,446,593 | `2a48bcef2dfaed5cd86957155eb43c8e08f00eb081a5f9d1997e7bb7ca777691` |
| `Pine/knotted_pine_bark/`, 5 files | [Knotted Pine Bark](https://polyhaven.com/a/knotted_pine_bark) by Dimitrios Savva, CC0 | Pine with knots and flakes | 154,138,382 | `91a50fb7a36adb7ffb968ac8d54156ab09f7f1336226b25e4b3267b73989b214` |
| `Pine/pine_tree_01/`, 14 files | [Pine Tree 01](https://polyhaven.com/a/pine_tree_01) by Rob Tuytel, Rico Cilliers, CC0 | Whole pine: limbs and needle twigs | 1,060,324,682 | `b4248c847997037a0df49c162941d0aec104e9c49d7fb9acd8b9383c1ed9cbbc` |
| `Pine/pine_sapling_medium/`, 8 files | [Pine Sapling Medium](https://polyhaven.com/a/pine_sapling_medium) by Rob Tuytel, Rico Cilliers, CC0 | Younger pine: tufts and shoots | 311,532,717 | `b9fcaf1aba3ed302537605e2e18aada2c2fcc7c9f09d813868739b1e430fb855` |
| `Birch/sakura_bark/`, 5 files | [Sakura Bark](https://polyhaven.com/a/sakura_bark) by Charlotte Baglioni, CC0 | Cross lines and relief for the birch. No free scan of birch bark was found | 170,879,948 | `5c167c5f9a50641d2a4625c0553faea9f2fb6a39770aef2dccb4a86d69f5e510` |
| `Snow/snow_02/`, 5 files | [Snow 02](https://polyhaven.com/a/snow_02) by Rob Tuytel, CC0 | Snow on limbs and floor | 26,876,262 | `709c627dd8ef0ce9403f8aeb4fa2d58923bc7d1353f34dd456bb15f4cb3fd0a3` |
| `Plants/fern_02/`, 5 files | [Fern 02](https://polyhaven.com/a/fern_02) by Rob Tuytel, Rico Cilliers, CC0 | Ferns on the floor | 10,836,560 | `0bf480fe31472e6490087ea016b49f896ef269a20bd46ab1877fb4651facd648` |
| `Storm/tree_stump_01/`, 5 files | [Tree Stump 01](https://polyhaven.com/a/tree_stump_01) by Rob Tuytel, CC0 | Broken, weathered wood | 34,820,798 | `7b1b408027f1501df48aaf6493652b99e75abf268e0eac3d7ca5fd022120783a` |
| `Storm/dead_tree_trunk_02/`, 5 files | [Dead Tree Trunk 02](https://polyhaven.com/a/dead_tree_trunk_02) by Jenelle van Heerden, Rico Cilliers, CC0 | Broken, weathered wood | 46,183,643 | `b870a95f42ad834dc0f959b1e9fae9dc6f2661ae0db16e4858c0d8fbd3fa6659` |
| `Pine/PineNeedles001_8K-PNG.zip` | [PineNeedles001](https://ambientcg.com/view?id=PineNeedles001) by ambientCG, CC0 | Needle pairs and tufts | 257,663,708 | `a589925e0ece063580fe560fb27d7972622dfdc4896d4135a5756aabc8c5bf68` |
| `Snow/Snow014_4K-PNG.zip` | [Snow014](https://ambientcg.com/view?id=Snow014) by ambientCG, CC0 | Soft, fresh snow | 258,141,612 | `6076f303a2736dddc5b0685b8d1c433ad0af0bfe9ab0e66943222e5e2d009396` |
| `Leaves/LeafSet004_2K-PNG.zip` | [LeafSet004](https://ambientcg.com/view?id=LeafSet004) by ambientCG, CC0 | Leaves for birch and other trees | 47,110,472 | `5d4a18c6b9247a62d7c94438b21b50e62f763c7f7d92e4dad392473b1834883d` |
| `Leaves/LeafSet009_2K-PNG.zip` | [LeafSet009](https://ambientcg.com/view?id=LeafSet009) by ambientCG, CC0 | Leaves for birch and other trees | 50,944,073 | `01f47a858d0ab5ae471d4f189161619ddf684cc8a6dfca1dfc447dec407a4f0f` |
| `Leaves/LeafSet010_2K-PNG.zip` | [LeafSet010](https://ambientcg.com/view?id=LeafSet010) by ambientCG, CC0 | Leaves for birch and other trees | 46,032,444 | `b6cdc55cbd71e0620fac637affa014dc22c079c4a7affc61fafa81d29d077c64` |
| `Leaves/LeafSet014_2K-PNG.zip` | [LeafSet014](https://ambientcg.com/view?id=LeafSet014) by ambientCG, CC0 | Leaves for birch and other trees | 28,883,328 | `4f0cfaa6d47cbea0d34d4f47b163e9e1f303b893a9f1632caf08bac8e50b27d6` |
| `Leaves/LeafSet021_2K-PNG.zip` | [LeafSet021](https://ambientcg.com/view?id=LeafSet021) by ambientCG, CC0 | Leaves for birch and other trees | 24,812,196 | `4901bf6b9fb8f999ad7387135beafa06409fd34ce97dc524fd968258d07f2f32` |
| `Leaves/LeafSet023_2K-PNG.zip` | [LeafSet023](https://ambientcg.com/view?id=LeafSet023) by ambientCG, CC0 | Leaves for birch and other trees | 49,531,350 | `1de84f71c53220ea5e009dfb9636347f87cc100c11d06d552e5f16ce458a73d0` |
| `Leaves/LeafSet024_2K-PNG.zip` | [LeafSet024](https://ambientcg.com/view?id=LeafSet024) by ambientCG, CC0 | Leaves for birch and other trees | 48,645,223 | `afc5e98c728d8550bc609218eb7b92c3e5aa47c4d449337efc479d1b95f55f06` |
| `Sound/Animals/1667.wav` | [Sound 1667](https://bigsoundbank.com/UPLOAD/bwf-en/1667.wav) by Joseph Sardin, CC0 | Robin | 328,880 | `527d4cd5b3bff4334a976d19273866313b253960488613dc9edc6b43791d4b6b` |
| `Sound/Animals/1668.wav` | [Sound 1668](https://bigsoundbank.com/UPLOAD/bwf-en/1668.wav) by Joseph Sardin, CC0 | Robin | 383,570 | `e794474aff5bc004cd5e9a8297cec5dc6fed20c50293b4c094de0fb381c252e4` |
| `Sound/Animals/1669.wav` | [Sound 1669](https://bigsoundbank.com/UPLOAD/bwf-en/1669.wav) by Joseph Sardin, CC0 | Robin | 461,602 | `d3efbf28cbc64fe499e4b684fb7fb231393ee19b82e5bf2f305b300ccffca58d` |
| `Sound/Animals/1670.wav` | [Sound 1670](https://bigsoundbank.com/UPLOAD/bwf-en/1670.wav) by Joseph Sardin, CC0 | Robin | 449,752 | `02276115894a2ecda9e771b98f4b24be6d0946982d51425a37d41797d0cb46b4` |
| `Sound/Animals/1671.wav` | [Sound 1671](https://bigsoundbank.com/UPLOAD/bwf-en/1671.wav) by Joseph Sardin, CC0 | Robin | 321,142 | `fb22789bb3fc598125c167897156e803eb384d016176c1f00fdf064fd833ee32` |
| `Sound/Animals/1672.wav` | [Sound 1672](https://bigsoundbank.com/UPLOAD/bwf-en/1672.wav) by Joseph Sardin, CC0 | Robin | 306,626 | `8056c665c12fdf821d97088a4e2c2d38199f9ccdf39e524f5e9ca1b79dc698dd` |
| `Sound/Animals/1673.wav` | [Sound 1673](https://bigsoundbank.com/UPLOAD/bwf-en/1673.wav) by Joseph Sardin, CC0 | Robin | 380,818 | `45c442986022985bbf0fa8743a8d2eb6a340b9547e3207703962817156822239` |
| `Sound/Animals/1000.wav` | [Sound 1000](https://bigsoundbank.com/UPLOAD/bwf-en/1000.wav) by Joseph Sardin, CC0 | Bumblebee | 1,054,098 | `628ab088119aa87b5778b1938f287be3c32b79b5e78975b23c9c806e5caf8baa` |
| `Sound/Animals/1001.wav` | [Sound 1001](https://bigsoundbank.com/UPLOAD/bwf-en/1001.wav) by Joseph Sardin, CC0 | Bumblebee | 1,953,082 | `d84ea393afacbdbff1fdbb17d587a75c83e65da08101ec9b2473a004a2dd6265` |
| `Sound/Animals/0146.wav` | [Sound 0146](https://bigsoundbank.com/UPLOAD/bwf-en/0146.wav) by Joseph Sardin, CC0 | Strong wind in a pine | 6,929,366 | `9b62b250ca33821b2f26b1f16f48cef813a9646f476f2c4854766fa25928b808` |
| `Sound/Animals/2890.wav` | [Sound 2890](https://bigsoundbank.com/UPLOAD/bwf-en/2890.wav) by Joseph Sardin, CC0 | Steps in snow | 8,024,716 | `f15f009448bcc79f0a72a080e5cd1a6dd791004bb81fd4ced34a1a562d7f02dd` |
| `Sound/Animals/0208.wav` | [Sound 0208](https://bigsoundbank.com/UPLOAD/bwf-en/0208.wav) by Joseph Sardin, CC0 | Steps in snow | 3,381,270 | `2930dfe1989b89ecca6df926c5c52c923590b9b16c7e3b4ab8918a3dbd1537f4` |
| `Sound/Animals/3363.wav` | [Sound 3363](https://bigsoundbank.com/UPLOAD/bwf-en/3363.wav) by Joseph Sardin, CC0 | Steps in snow | 4,380,074 | `4e1ac25a697a1ea7ef913ab21fba280683ca36a82156c62576551819b7896275` |

### What was made on 25 December 2026

Everything here is made by a tool in the repository from the CC0 scans of this register or from numbers alone. No photograph and no picture of somebody else is in the game.

| In `Game/Assets` | Made from | By |
| --- | --- | --- |
| `Clouds.ktx` | Numbers. Two skies of cumulus with high ice clouds above, path traced once for six heights of the sun | [clouds/README.md](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/clouds/README.md), [clouds.sh](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/clouds.sh) |
| `Air.bin` | Numbers, after Hillaire 2020: what the air scatters at every height of the sun | [air.py](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/air.py) |
| `Moon.bin` | Numbers: the places of its seas and craters | [moon.py](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/moon.py) |
| `PinePlates`, `PineForm`, `PinePaper`, `PinePaperForm` | `Pine/pine_bark` | [pine-bark.sh](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/pine-bark.sh) |
| `BirchPaper`, `BirchForm`, `BirchMarks`, `CherrySkin` | `Birch/sakura_bark`, the oak's own scans for the black foot | [birch-bark.sh](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/birch-bark.sh) |
| `Ropes`, `Flakes`, `Blocks`, `Net`, `Young`, each with its form, and `Growths` | The oak and pine scans of this register, quilted anew. The lichens are numbers | [rinds.sh](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/rinds.sh) |
| `SnowForm` | `Snow/Snow014` | [snowform.sh](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/snowform.sh) |
| `MossMat.ktx` | Numbers: shoots of three mosses laid one over the other | [moss-mat.py](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/moss-mat.py), [moss-mat.sh](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/moss-mat.sh) |
| `RingWood.bin` | Numbers: nineteen trees grown towards the light where they stand | [ringwood.sh](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/ringwood.sh) |
| `FarStrip`, `FarSprays`, `FarOaks.bin` | `RingWood.bin`, the oak's scans | [farwood.py](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/farwood.py) |
| `Squirrel.bin`, `Marten.bin` | Numbers: skin and every hair | [SquirrelBake.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/SquirrelBake.swift), [MartenBake.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/MartenBake.swift) |
| `dawn.m4a` | `Sound/Animals/2749.wav` by Joseph Sardin, CC0: 64 seconds of birds, made into a loop | [animals.sh](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/animals.sh) |
| `robin.wav`, `bee.wav`, `needles.wav`, `snow.wav` | `Sound/Animals`, by Joseph Sardin, CC0 | [animals.sh](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/animals.sh) |

### Exact file register

All paths are relative to `Assets/`. The file links return to the publisher. Keep each glTF beside its buffer and textures. The hashes describe the local originals, so a future publisher revision can be identified.

| File | Bytes | SHA-256 |
| --- | --- | --- |
| [`Branches/dry_branches_medium_01.bin`](https://dl.polyhaven.org/file/ph-assets/Models/gltf/8k/dry_branches_medium_01/dry_branches_medium_01.bin) | 465,172 | `969da1e8cbb2d8201e7fa0fc0dac5b19ef354b32c3d8c62dd9faa7cb3833d8ca` |
| [`Branches/dry_branches_medium_01_2k.gltf`](https://dl.polyhaven.org/file/ph-assets/Models/gltf/2k/dry_branches_medium_01/dry_branches_medium_01_2k.gltf) | 5,844 | `95d29c7dc5cf55b6b06ac0999ffc6773d4929ac3a77d0e9c8e2e2dcfa68894df` |
| [`Branches/textures/dry_branches_medium_01_arm_2k.jpg`](https://dl.polyhaven.org/file/ph-assets/Models/jpg/2k/dry_branches_medium_01/dry_branches_medium_01_arm_2k.jpg) | 2,959,483 | `53cf4afec248f49ccea0a49975ec9ba0a91bae2124adc802fd80568e17019751` |
| [`Branches/textures/dry_branches_medium_01_diff_2k.jpg`](https://dl.polyhaven.org/file/ph-assets/Models/jpg/2k/dry_branches_medium_01/dry_branches_medium_01_diff_2k.jpg) | 2,815,859 | `dcabdd1c0c4d801f5c0ce6376f42daba2a632a5433ea679d38bf4e44e5b4ead2` |
| [`Branches/textures/dry_branches_medium_01_nor_gl_2k.jpg`](https://dl.polyhaven.org/file/ph-assets/Models/jpg/2k/dry_branches_medium_01/dry_branches_medium_01_nor_gl_2k.jpg) | 4,559,165 | `62c2352a8b194889cb6a9430e74fff044a6fa0b34c579d8d5be1b3fd539b7f14` |
| [`Leaves/LeafSet012_2K-PNG.zip`](https://ambientcg.com/get?file=LeafSet012_2K-PNG.zip) | 21,106,410 | `6d8b6c7ac03a1a3541f4b38b53064ff29b045522ca7727e14424988bf1ee78d7` |
| [`Leaves/LeafSet016_2K-PNG.zip`](https://ambientcg.com/get?file=LeafSet016_2K-PNG.zip) | 44,299,963 | `40da514bd1984c1ef9987e31aa3d07e014e8230ec97819ef5e99aacb54fce70f` |
| [`Light/green_sanctuary_8k.hdr`](https://dl.polyhaven.org/file/ph-assets/HDRIs/hdr/8k/green_sanctuary_8k.hdr) | 116,213,551 | `4940a8a9f86d053d77f7dbb15b54e017178eac5e70e7c7be97d5c5134f47a9e5` |
| [`Light/green_sanctuary_2k.hdr`](https://dl.polyhaven.org/file/ph-assets/HDRIs/hdr/2k/green_sanctuary_2k.hdr) | 7,677,355 | `393891fa09f7aef1db49cb7c21887f95fc1c995a7afff0154b5949284766e50f` |
| [`Light/mossy_forest_2k.hdr`](https://dl.polyhaven.org/file/ph-assets/HDRIs/hdr/2k/mossy_forest_2k.hdr) | 7,599,867 | `eac287225a8d012f9dabf706aa4dd411340f681122c66ae88cf3484fbc716080` |
| [`Moss/moss_01.bin`](https://dl.polyhaven.org/file/ph-assets/Models/gltf/4k/moss_01/moss_01.bin) | 7,260 | `440e3cadbd93ad383cdbb9b4c17c3236774924c33ff62ac409ab00b8ed622861` |
| [`Moss/moss_01_2k.gltf`](https://dl.polyhaven.org/file/ph-assets/Models/gltf/2k/moss_01/moss_01_2k.gltf) | 18,481 | `16c490f2d8c932d85455a6943b0a45283fb867669d6139054b2b7951d66fe13a` |
| [`Moss/textures/moss_01_alpha_2k.png`](https://dl.polyhaven.org/file/ph-assets/Models/png/2k/moss_01/moss_01_alpha_2k.png) | 167,941 | `43b8d86ec306f39bc9c896906d16aadfb20d00c1c773c9bcdc3122b6eff8a6d0` |
| [`Moss/textures/moss_01_arm_2k.jpg`](https://dl.polyhaven.org/file/ph-assets/Models/jpg/2k/moss_01/moss_01_arm_2k.jpg) | 1,095,803 | `91d01f1f37d3bc1ce9b699878dc42bd5ca7cf5508b8513607f900e643237b561` |
| [`Moss/textures/moss_01_diff_2k.jpg`](https://dl.polyhaven.org/file/ph-assets/Models/jpg/2k/moss_01/moss_01_diff_2k.jpg) | 511,727 | `75acf965b37418e1f35401a307d759bb2f7171f231e88e0c327f94d142d2499a` |
| [`Moss/textures/moss_01_nor_gl_2k.jpg`](https://dl.polyhaven.org/file/ph-assets/Models/jpg/2k/moss_01/moss_01_nor_gl_2k.jpg) | 1,632,699 | `1d8489019937af3dd4c72b6a187c84baa166d18b6712fcbb037034e04c6182e7` |
| [`Oak/Bark012_2K-PNG.zip`](https://ambientcg.com/get?file=Bark012_2K-PNG.zip) | 69,768,713 | `587aef800b21458409e29b1791022e6508b4fde04c23793dd38dda0855a81189` |
| [`Oak/jolcham_oak_bark_01_ao_4k.png`](https://dl.polyhaven.org/file/ph-assets/Textures/png/4k/jolcham_oak_bark_01/jolcham_oak_bark_01_ao_4k.png) | 59,857,803 | `3e3a61b14a0236f881747dbf63ea427204e041bbd90d7433c410eda6e76e049b` |
| [`Oak/jolcham_oak_bark_01_diff_4k.png`](https://dl.polyhaven.org/file/ph-assets/Textures/png/4k/jolcham_oak_bark_01/jolcham_oak_bark_01_diff_4k.png) | 181,079,883 | `dd989514d8ede7665d97255c51a566a5cfa2b2e8e5b9cd8c47b77df46499b681` |
| [`Oak/jolcham_oak_bark_01_disp_4k.png`](https://dl.polyhaven.org/file/ph-assets/Textures/png/4k/jolcham_oak_bark_01/jolcham_oak_bark_01_disp_4k.png) | 49,557,936 | `9d1ad1af9eb2693a80228c0ce6223f8f1aa580657ebcb466b278903a8cdbb498` |
| [`Oak/jolcham_oak_bark_01_nor_gl_4k.png`](https://dl.polyhaven.org/file/ph-assets/Textures/png/4k/jolcham_oak_bark_01/jolcham_oak_bark_01_nor_gl_4k.png) | 186,151,551 | `b70993a35a5615292cbf194b11aa7cd58ebb382dee965e541fe8f18c32d074b7` |
| [`Oak/jolcham_oak_bark_01_rough_4k.png`](https://dl.polyhaven.org/file/ph-assets/Textures/png/4k/jolcham_oak_bark_01/jolcham_oak_bark_01_rough_4k.png) | 54,701,471 | `c6578f3f249997b55c87b401c56342066c7df6a8ded98e64f11c4785ff67926d` |
| [`Oak/jolcham_oak_bark_01_ao_8k.png`](https://dl.polyhaven.org/file/ph-assets/Textures/png/8k/jolcham_oak_bark_01/jolcham_oak_bark_01_ao_8k.png) | 227,212,149 | `5b5a6f6f012a2cea41a2d0485eae91e306d3dc2ad9eae319a97c3a774a0c0a50` |
| [`Oak/jolcham_oak_bark_01_diff_8k.png`](https://dl.polyhaven.org/file/ph-assets/Textures/png/8k/jolcham_oak_bark_01/jolcham_oak_bark_01_diff_8k.png) | 706,707,247 | `1739565266a9c85ca499a9ece9c9aac897cc508c040f92132c0a7f21e96f9666` |
| [`Oak/jolcham_oak_bark_01_disp_8k.png`](https://dl.polyhaven.org/file/ph-assets/Textures/png/8k/jolcham_oak_bark_01/jolcham_oak_bark_01_disp_8k.png) | 177,871,370 | `ac4588cb56cb52bd280b27c108d0f43ecd243664cfe85034218cc593e3cb799f` |
| [`Oak/jolcham_oak_bark_01_nor_gl_8k.png`](https://dl.polyhaven.org/file/ph-assets/Textures/png/8k/jolcham_oak_bark_01/jolcham_oak_bark_01_nor_gl_8k.png) | 715,634,185 | `3e7f60a9baff74e7bb59c23b266485da5d71e6310eac9bd252e578a4ff56e9ac` |
| [`Oak/jolcham_oak_bark_01_rough_8k.png`](https://dl.polyhaven.org/file/ph-assets/Textures/png/8k/jolcham_oak_bark_01/jolcham_oak_bark_01_rough_8k.png) | 211,136,818 | `8cba21a207d26bf859dc9075fb2bc57e41e09119dccd56b8d3e539a4d2311424` |
| [`Sound/100-CC0-wood-metal-SFX.zip`](https://opengameart.org/sites/default/files/100-CC0-wood-metal-SFX.zip) | 1,990,361 | `be6eba63b03409ac0c77787a956b1503a7c186403d04aef9725c52644a4b7878` |
| [`Sound/1106.wav`](https://bigsoundbank.com/UPLOAD/bwf-en/1106.wav) | 1,219,010 | `2734224aa715336fabacd0e803feb4f79d7907ea2eef30088c7c5d24343826c0` |
| [`Sound/2749.wav`](https://bigsoundbank.com/UPLOAD/bwf-en/2749.wav) | 65,054,320 | `bd9b507bdc08ab2abbed65eec3efc596f104ce6bae7575ba6e42bcd21a48e721` |
| `Sound/Animals/0146.wav` | 6,929,366 | `9b62b250ca33821b2f26b1f16f48cef813a9646f476f2c4854766fa25928b808` |
| `Sound/Animals/0208.wav` | 3,381,270 | `2930dfe1989b89ecca6df926c5c52c923590b9b16c7e3b4ab8918a3dbd1537f4` |
| `Sound/Animals/1000.wav` | 1,054,098 | `628ab088119aa87b5778b1938f287be3c32b79b5e78975b23c9c806e5caf8baa` |
| `Sound/Animals/1001.wav` | 1,953,082 | `d84ea393afacbdbff1fdbb17d587a75c83e65da08101ec9b2473a004a2dd6265` |
| `Sound/Animals/1667.wav` | 328,880 | `527d4cd5b3bff4334a976d19273866313b253960488613dc9edc6b43791d4b6b` |
| `Sound/Animals/1668.wav` | 383,570 | `e794474aff5bc004cd5e9a8297cec5dc6fed20c50293b4c094de0fb381c252e4` |
| `Sound/Animals/1669.wav` | 461,602 | `d3efbf28cbc64fe499e4b684fb7fb231393ee19b82e5bf2f305b300ccffca58d` |
| `Sound/Animals/1670.wav` | 449,752 | `02276115894a2ecda9e771b98f4b24be6d0946982d51425a37d41797d0cb46b4` |
| `Sound/Animals/1671.wav` | 321,142 | `fb22789bb3fc598125c167897156e803eb384d016176c1f00fdf064fd833ee32` |
| `Sound/Animals/1672.wav` | 306,626 | `8056c665c12fdf821d97088a4e2c2d38199f9ccdf39e524f5e9ca1b79dc698dd` |
| `Sound/Animals/1673.wav` | 380,818 | `45c442986022985bbf0fa8743a8d2eb6a340b9547e3207703962817156822239` |
| `Sound/Animals/2890.wav` | 8,024,716 | `f15f009448bcc79f0a72a080e5cd1a6dd791004bb81fd4ced34a1a562d7f02dd` |
| `Sound/Animals/3363.wav` | 4,380,074 | `4e1ac25a697a1ea7ef913ab21fba280683ca36a82156c62576551819b7896275` |
| [`Sound/park_ambience_birds.wav`](https://opengameart.org/sites/default/files/park_ambience_birds.wav) | 86,190,432 | `dc1a5ac34b89cab7f8f261b53a23da7c1c5e3cc895aae4cb6fb4a1a04001b2af` |
| [`Sound/park_ambience_wind.wav`](https://opengameart.org/sites/default/files/park_ambience_wind.wav) | 73,960,096 | `5c381856745b4706e7eba55eb9271a61a530e90c05df8126adb2db89ecfa6c5a` |
| [`Structure/quercus-alba-01.laz`](https://xyz.cct.lsu.edu/data/cloud-forest/quercus-alba-01/quercus-alba-01.laz) | 4,207,453 | `d82fb9c5088bf52a5303667707cac68fcaeebd43ecb5cc1ffbdc64b7efb6d85d` |

---

## 14 Research notes for the oak

**The expensive picture is directly under the nose.** The hardest material is where a paw grabs a ridge while the player reverses direction. Spend detail and review time there before filling the background.

**The CPU study has answered most of AIRR 05.** [Its results](#one-oak-from-the-squirrels-viewpoint) came back on 24 December, and the [development plan](#12-development-plan) says what they change. The [public packet](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/README.md) freezes seven paths. The [private trial summary](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/Readiness.md) records camera alignment, new steering failures, uncertain hair response, shape repetition and coupled weather checks. The [revised plan](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/Day-plan.md) reserves time for a verified return. Keep the [larger programme](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/Programme.md) separate from the first allocation.

### AIRR for generating original assets

**Light over the first fork.** [AIRR 03](#first-fork-under-a-moving-sun) held the layout fixed and varied the full encoded height span across 27, 36 and 45 mm. With a 16° light from the right, the shaded fractions across the entire 8K band were 37.20%, 47.34% and 54.90%. The [returned viewer](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-03/Results-9892536/Review.html) shows two local windows. Their values agree with the CPU calculation within one quantisation step. Test the 36 mm version in motion first. Preserve the safe gap and the contact under the paw.

**Wind and variety.** The next [woodland library](#woodland-04--paws-branches-and-leaves) pairs colour with geometry, directional or mechanical attributes and reproducible seeds. Judge new fork shapes in plain grey, then repeat with bark. Judge the groom at rest, in opposite gusts and after a brush. Compare dry and green leaf clusters under the same backlight. Keep changing motion and local lighting out of the base colour.

**The second run now covers the course.** Nine independently varied sections share their boundary data. The old four-metre brightness repeat fell from 1.000 to 0.00034 in the downsampled comparison. The [second study](#nine-sections-of-a-climbing-oak) explains the sampling limits and transfer checks. The [runtime bake](#nutty--how-to-play-build-and-check-it) retains the overall pattern. Check for recognisable small marks in the moving game as well.

**The first AIRR run produced two test layouts.** The [8K oak study](#oak-at-8k) records the input resolution, local join repair, comparison sizes and remaining repeats. A two-metre scan repeated over 18 m gives nine chances to recognise the same scar. The player can circle the trunk, so every angle and every change of light matters. Use the compute for generating and comparing material variants offline. The phone, Mac and Apple TV should run independently of it.

#### How much shadow detail fits on the phone?

**Local comparison · 23 December 2026.** The [viewer](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-03/Relief-preview.html) contains two 256 × 256 crops from the CPU calculation. The question was whether to keep more directions or more precision per direction for the same storage. We tested whether a ridge blocks the light. The table reports the fraction of lit or shaded decisions that differed from the reference. Lower is better.

| Stored angles per point | Bytes including one sky value | At the stored reference directions | Halfway between reference directions |
| --- | ---: | ---: | ---: |
| 16 at 8 bits each | 17 | Reference | 3.91% |
| 16 at 4 bits each | 9 | 2.60% | 4.48% |
| 8 at 8 bits each | 9 | 3.92% | 6.02% |

**First candidate.** Keep 16 directions and try four bits for each angle. The CPU study measured both choices over all nine sections. Leaving out every second direction cost 1.6 to 6 points of shade. Rounding the angles cost less than half a point. A 512 × 512 patch would use 2.25 MiB of raw data, down from 4.25 MiB. This excludes smaller texture levels, alignment and working memory. Test two neighbouring directions under a slowly moving light, then run past the fork at speed. Reject visible bands, sudden shadow jumps, shimmer or extra decoding cost that outweighs the saving. Keep the full masters offline.

**How to repeat it.** Use the 36 mm scale for both the fork and the wrap. Test elevations from 1° to 45° in whole degrees, counting a point as shaded only when its horizon is higher than the light. Keep the sky byte unchanged. Quantise the 16 angles to the nearest multiple of 6° or keep the eight even directions at their original precision. Interpolate the horizon angle linearly around the circle before testing visibility.

- At the original 16 directions, compare against the full bytes at every pixel in both crops. The four-bit version disagreed 2,450,059 times in 94,371,840 tests. The eight-direction version disagreed 3,698,385 times.
- For a fresh check, start at pixel (4, 4) in each crop and sample every eighth pixel along both axes. Trace 16 new directions per point, starting at 11.25° and stepping by 22.5°. Use the same [height field, curvature and 32 mm reach](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-03/JOB.json) in double precision. With 32,768 new horizon estimates and 45 elevations, the three rows above gave 57,647, 66,048 and 88,704 disagreements out of 1,474,560. Keeping the odd directions instead gave 89,538.
- The reference is a local height model. The crops span about six centimetres each. They establish neither whole-tree image quality nor iPhone speed. The job’s existing eight-direction review files average 8 × 8 pixels. This comparison holds spatial resolution fixed and uses the original crop records.

#### What to generate first

| Priority | Inputs and candidate process | Useful output and rejection test |
| --- | --- | --- |
| 1 · Continuous bark · done, see above | Start with the existing Jolcham maps. Identify ridges, cracks and lichen. Generate several arrangements of these patches and several moss distribution masks. Use one placement field for colour, height, roughness and occlusion. Rotate tangent-space normals correctly or regenerate from the consistent height field. | A small reusable texture set and placement masks. Reject mirrored scars, seams at 360°, repeated knots, flat highlights or a ridge visible under the paw but absent from the contact surface. |
| 2 · Living branch collar | For the actual target species, capture overlapping photographs of one fork with a scale reference, including under the limb. Use [multi-view reconstruction](https://colmap.github.io/tutorial.html) to recover structure. If the allocation covers research into reconstruction, compare candidate detail recovery against withheld angles. | A measured high-detail reference for artist cleanup. Rebuild missing surfaces and make the collision proxy separately. The current American white oak point cloud can guide proportions. It cannot supply missing views of an English oak fork. |
| 3 · Materials in changing light | Photograph a fixed bark patch dry and damp with the same angle, several known light directions and a colour reference. Compare predicted base colour, normals, height and roughness against unseen lighting. [Material capture research](https://opensvbrdf.github.io/) illustrates the distinction between surface response and a photograph. | Retain a neutral material and a measured change in highlights. Reject painted sun or shadows travelling with the wood. Leave rain, grip changes and snow out of the first run. |
| 4 · Leaf and fur variation | Use the oak leaf opacity maps and original coat reference. Generate masks for speckles, edge damage, clump colour and growth direction. Check the result on fitted geometry. | A few distinct leaf clusters and coat variations. Reuse the same paw rig. No generated image should determine claw reach, collision or footfall. |

#### First run and next comparison

1. **Completed on AIRR.** A single GH200 ran a joint patch search for the two arrangements of bark. The job took 43 seconds including build and checksums. It used the five 4,096 × 8,192 Jolcham maps. All ten returned files matched their checksums. No image model ran.
2. **Repaired locally.** Straight lines across the first colour map made the raw output unsuitable. The saved cut paths allowed a fresh composite using the same placements and original pixels. The worst row jump fell from 5.30 to 1.16 times the median on A. The [join study](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Oak-8K/Oak-join-8K.jpg) shows both boundaries. Repeated patches of moss remain.
3. **Test against the source.** The [portrait study](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Oak-8K/Oak-contact-8K.jpg) uses a separately collected 8,192 × 16,384 edition. Compare the original and the variants on the same 3 m bend, holding size, camera and lighting fixed. Then watch the 18 m route under grazing sun, diffuse sky and backlight. Mark repeated landmarks, flat ridges, contact shifts and highlight crawl through both turns. Compare the same climb at 60 fps on hardware.
4. **Let the result choose the next input.** If the problem is recurring lichen, collect a second measured surface before increasing the pixel count again. If the variation masks are the limiting factor, [FLUX.2 klein 4B](https://huggingface.co/black-forest-labs/FLUX.2-klein-4B) remains a research option. Check rights before use. A suggested mask cannot establish the height of a ridge. Generate all channels from a shared surface. Use [local baking](https://docs.blender.org/manual/en/5.3/render/cycles/baking.html) for comparison maps.

#### Where it fits and where it stops

- **Keep the trial as R&D.** [Isambard-AI access terms](https://docs.isambard.ac.uk/policies/access_terms/) restrict use to the approved project. Commercial conditions depend on the grant or allocation. Bristol-allocated commercial use is limited to research and development, with production use excluded. Check whether Nutty research, the proposed inputs and reuse of results in the game are within scope. Keep production work local or on separately authorised compute if needed.
- **Tested hardware.** The [Isambard-AI](https://docs.isambard.ac.uk/specs/) job reported an NVIDIA GH200 120GB GPU. The job used the CUDA 12.6 toolchain. [PyTorch support](https://docs.isambard.ac.uk/user-documentation/applications/ML-packages/) makes GPU image experiments plausible. Check Arm-compatible builds, memory and dependencies before budgeting COLMAP, Blender or model runtimes. [Dawn’s Intel GPU nodes](https://docs.hpc.cam.ac.uk/hpc/user-guide/pvc.html) need a different software path. One successful job establishes neither an unlimited quota nor a production licence.
- **Keep rights traceable.** The [Ubisoft CHORD model card](https://huggingface.co/Ubisoft/ubisoft-laforge-chord) lists a research-only copyleft licence. Leave it outside the proposed shipping workflow. Model licences, rights in inputs, and compute award terms are distinct. Use only cleared inputs. Keep the game ZIP, film and gallery files out of training or generation.
- **Keep these local.** Sculpt the critical fork, author skinning and paw contacts, record claws on real bark, bake and inspect the first reference images, and profile the game on actual devices. Avoid a large model training run while one oak remains the target.

### What Low Sun and Vitrine can contribute

**Low Sun gives us the better lighting reference. Vitrine gives us the more useful tree authoring reference.** Neither contains a ready-made close-up English oak and climbing squirrel. Keep the [original scans and recordings](#13-source-assets-for-the-one-tree-proof) as the working library.

#### Low Sun

The supplied `Low Sun (Copy).zip` is the WebGPU downhill longboarding version with Nico. Inspected the archive in place, including the forest title image, manifests and source. All 219 entries passed ZIP integrity checks. The 31 files under `assets-forest/` include six named fir variants, distant tree groups, ferns, fallen logs, stumps and a 2,048-square colour and normal pair. The start image shows a warm rim on the dark trunks, long strips of shade across the route and distinct foreground and far silhouettes. It is a still. No frame timing was measured.

| Local evidence in the supplied archive | Take into the oak trial |
| --- | --- |
| `light.js` lines 1–3 and 13–21, `assets-forest/probes.json` | The road stores six directional colours per sample at 601 stations, four sideways positions and two heights. Bring the principle to the cylinder. Bake indirect light around the trunk, interpolate through the angle seam and keep the moving paw shadow live. |
| `shaders.js` lines 50–68 | Contact shadows start sharp and soften with separation. Try one detailed moving shadow region plus a baked canopy outside it. Look for the last toe shadow staying attached in a turn. |
| `assets-forest/world.json` and `packed.json`, `unpack.js` | `firA` has index counts corresponding to 1,752, 348 and 48 triangles at three levels. The two `world_*.png` files carry packed scene data. Treat them as binary containers. Keep detail on the next collar and simplify distant trees. |
| `sound.js` lines 8, 15–20, 81 and 133–144 | Blend air with speed and let material and contact intensity trigger impacts. A longboard on wood is a poor match for a claw. Use the existing contact shortlist to test timing. |

**Small lighting experiment.** Test 19 rings at metre intervals along 18 m. Give each ring 16 angular samples and two offsets from the bark. Six RGB directions per sample stored as 16-bit values would take **21,888 bytes** before padding. Compare with ordinary ambient light in the same shaded claw plant. Check light leaks under the fork and colour continuity through 360°. Increase density locally only if it improves the moving image.

No explicit reuse licence or asset credits surfaced in the archive. Keep it as an inspection reference. No ZIP code, textures or recordings entered Nutty. The forest is designed to pass several metres away. The player’s tree needs real relief right beside the camera.

#### Vitrine

Reviewed [Vitrine](https://github.com/felixpy/vitrine) at `049dbba75ded3fb8f28403529e5237b0f683a340`. Its public asset tree has 96 files including 11 GLBs. There is a bespoke Jade Capital pine and foliage for other scenes. No oak-labelled model surfaced.

- **Carry the grain round a bend.** [The Blender source](https://github.com/felixpy/vitrine/blob/049dbba75ded3fb8f28403529e5237b0f683a340/studio/three-jade-capital/pine.py#L124-L175) carries a local direction along the branch and wraps its bark with it. Try this on an original fork. Inspect the underside and sculpt the actual junction. A winding texture alone will not join two cylinders.
- **Spend detail by limb.** [The runtime pine](https://github.com/felixpy/vitrine/blob/049dbba75ded3fb8f28403529e5237b0f683a340/src/scenes/three-jade-capital/pines.ts#L29-L91) varies nearby needles in the wind and switches to simpler distant geometry. Select one silhouette for both the camera and shadow. On a climbing tree, choose detail by visible bough or leaf cluster. A whole-tree distance test would always put the entire tree close to the player.
- **Keep the useful source links.** [Procedural fern authoring](https://github.com/felixpy/vitrine/blob/049dbba75ded3fb8f28403529e5237b0f683a340/studio/_shared/botanicals.py#L98-L185) could help the background later. [Poly Haven Pine Bark](https://polyhaven.com/a/pine_bark) is a CC0 lead for a later pine. Check against Scots pine before using it. No extra pack is needed for the first oak.
- **Keep credits separate.** The [MIT notice](https://github.com/felixpy/vitrine/blob/049dbba75ded3fb8f28403529e5237b0f683a340/LICENSE) applies to the repository’s own licensed material. [Scene credits](https://github.com/felixpy/vitrine/blob/049dbba75ded3fb8f28403529e5237b0f683a340/studio/three-jade-capital/README.md#L37-L56) also list third-party terms. Check each proposed file at its origin. Nothing from Vitrine was copied into the asset folder or executed.

### What the evidence changes

| Question | Evidence | Consequence for the trial |
| --- | --- | --- |
| Should tilt set position or turning speed? | [Constantin and MacKenzie](https://doi.org/10.1109/gem.2014.7048091) found faster position control in a small maze study, while 10 of 12 preferred velocity. [Teather and MacKenzie](https://www.yorku.ca/mack/gi2014.pdf) found a strong advantage for position in a tablet pointing task. | Neither used a wraparound trunk. Start with turning speed so a slight steady lean can complete a circuit. If players repeatedly overshoot, compare a bounded position mapping over the same short bend. Compare miss rate, correction count and discomfort. |
| How much camera motion helps? | [Xbox motion guidance](https://learn.microsoft.com/en-us/xbox/accessibility/xbox-accessibility-guidelines/117) flags involuntary camera movement as an accessibility issue. The [film](#02-why-the-forest-in-the-film-feels-real) is a fixed ride. | Let the phone move in the hand while the image keeps a local upright frame. Start with no added roll or bob. Convey force through paws, contact shadow, passing bark and audio. |
| What makes a branch join look grown? | [Galbraith, MacMurchy and Wyvill](https://webhome.cs.uvic.ca/~blob/pdf/2004_cgi_tree_modeling.pdf#page=1) describe different treatments for smooth unions, collars and bark ridges. [Synthesizing Bark](https://evasion.inrialpes.fr/Publications/2002/LN02/bark.pdf) considers bark structure across scales. | Sculpt the lip above the branch and the swelling below it. Carry furrows around the joint, vary their width and bend the grain into the limb. Inspect the silhouette in neutral light before using the textures. Use that same mass for collision. |
| Which parts of a red squirrel actually contact the trunk? | [hedera.baltica’s climbing photograph](https://commons.wikimedia.org/wiki/File%3ASquirrel_climbing_a_tree_%2817087101358%29.jpg) and [inclined-branch kinematics](https://doi.org/10.1242/jeb.051086) give a pose and partial movement evidence. | Link-only reference. A still cannot establish footfall timing. Obtain side and rear motion reference of vertical climbing before locking the gait. Show digits engaging, load, then release, even in a glancing dodge. |
| Why does detailed bark sparkle? | [Toksvig](https://doi.org/10.1080/2151237x.2005.10129203) relates variation inside a filtered normal footprint to unstable highlights. | Compare ordinary mips against roughness adjusted for lost normal variance. Turn towards a bright gap and reverse. Reject brightness flicker or the loss of rough versus polished ridges. |
| How much fur belongs beside a claw? | [Lengyel and colleagues](https://hhoppe.com/fur.pdf) cover shells and silhouette fins. A later [mobile fur study](https://zhuoyang-pan.github.io/mobilefur/) shows a lighter layered approach on iPhone. | Compare a solid coat with sparse hairs against a few short shells on the back of the paw. Keep pads and claws bare. Record overdraw in the two nearest corners. |
| Why do distant leaves thin out? | [Castaño](https://www.ludicon.com/castano/blog/articles/computing-alpha-mipmaps/) demonstrates preserving coverage across mip levels. [Wyman and McGuire](https://cwyman.org/papers/i3d17_hashedAlpha.pdf) explore stochastic cut-outs. | Compare shaped geometry and coverage-preserving mips first. Count covered pixels on one crown as distance changes. A stochastic method needs to earn its noise and history cost on the moving phone. |
| Where can the renderer save power? | Apple explains [tile-based rendering](https://developer.apple.com/documentation/metal/tailor-your-apps-for-apple-gpus-and-tile-based-deferred-rendering) and [visibility on Apple GPUs](https://developer.apple.com/videos/play/wwdc2020/10602/). | Compare opaque leaf outlines with stacked cards. Avoid unnecessary attachment stores. Record GPU time, tile traffic and alpha coverage in the actual shaded reversal. |
| Can a 120 setting stand in for a result? | [Notebookcheck’s iPhone 16 Pro measurements](https://www.notebookcheck.net/Apple-iPhone-16-Pro-smartphone-review-The-small-Pro-phone-with-the-big-display.899301.0.html) report Genshin Impact 5.0.0 averaging 109.3 fps at low detail and 65.2 at high detail with 120 selected. | Different workload and release. This shows the importance of reporting quality alongside FPS. It cannot predict Nutty’s rate. |
| Is holding the rate enough? | [Playdead’s iOS presentation](https://loopit.dk/inside_shipping_on_ios.pdf) reports a 60 fps result on iPhone X that still became uncomfortable to hold. | Keep a real hand-held session beside instrumented replays. If heat or performance is still changing after 20 minutes, extend to at least 30 minutes and confirm stability. |
| How do we catch a bad frame in a good average? | Apple documents [presentedTime](https://developer.apple.com/documentation/metal/mtldrawable/presentedtime), [long game traces](https://developer.apple.com/videos/play/wwdc2026/388/) and [sustained power](https://developer.apple.com/videos/play/meet-with-apple/242/). | Correlate actual presentation, simulation tick, branch ID and thermal state. A zero presentation timestamp is unconfirmed or dropped. Check final status and count missing targets even when no callback arrives. Compare the slowest branch with the whole run. |

### How much oak detail reaches the eye?

The smaller [oak source](#13-source-assets-for-the-one-tree-proof) spans approximately 1 × 2 m with 4,096 × 8,192 samples. That gives **0.244 mm per texel**. At 2,088 internal pixels vertically and a 76° vertical field of view, focal length is approximately 1,336 pixels. A front-facing surface at 20 cm spans about 0.150 mm per pixel, or **0.61 source texels per pixel**. At 6 cm it falls to **0.18**. Real bark is oblique and curved. Use the local projected footprint for final sizing. Eye clearance is independent of the distance along a particular viewing ray.

The larger 8,192 × 16,384 original over the same patch gives about **0.122 mm per texel**. At the same projection that is roughly **1.23 texels per pixel at 20 cm** and **0.37 at 6 cm**. The square 8K variants cover twice the original width, so their density matches the smaller input. Even the largest source can soften beside the nearest claw. Keep real relief for the ridges that cast shadows. Add a separate, measured patch of fine grain where focus and exposure reveal it. Try a 2,048-wide capture over 20 cm, roughly 0.098 mm per texel. Taper its influence with distance. Check that the added detail stays attached to the wood and does not repeat down the entire climb. A straight 18 m run would otherwise see a two-metre pattern nine times.

**Memory check.** A full mip chain at 4,096 × 8,192 would occupy about 42.67 MiB for one ASTC 4 × 4 normal, plus about 18.99 MiB each for 6 × 6 colour and packed surface properties. Approximately **80.65 MiB** for that set and **322.50 MiB** at 8,192 × 16,384 before geometry and other surfaces. The [square size comparison](#05-native-iphone-and-metal-plan) uses the same packing. This is block arithmetic using 16 bytes per block, rounding up each mip separately. Compare a smaller resident base and a reusable patch around the claw. See [Apple’s texture guidance](https://developer.apple.com/documentation/metal/optimizing-texture-data). Test detail at speed before selecting dimensions.

### Spend the next millisecond where it shows

| Symptom in the first-person pass | Isolate | Keep only if |
| --- | --- | --- |
| The wood resembles a pipe | Render the joint with plain diffuse colour. Inspect moving shadow and silhouette. | The branch still reads as a solid obstacle without painted shadows. |
| The sunlit paw floats | Freeze the contact tick, then step the same turn one tick at a time. Compare the grip anchor, toe, ridge and shadow. | Loaded toes and shadows stay on the same relief. No view-dependent slide. |
| Leaves sparkle during the reversal | Repeat with sky, canopy and close leaves enabled separately. Compare pixel coverage with identical exposure. | The route remains visible and highlights remain stable at the lowest accepted size. |
| The canopy resembles wallpaper | Compare one distant panorama with two or three layers of actual silhouettes at different depths. | Near branches show parallax while distant light remains stable. Keep the HDR panorama for illumination. |
| 120 loses detail | At equal output compare the 60 image, the identical-quality 120 trial and one explicitly lighter 120 trial. | The higher cadence passes the same [visual and response checks](#12-development-plan). Otherwise keep 60. |

### Research coverage

On 22 December 2026, 20 targeted Exa searches returned 133 result links, 128 distinct URL strings before removing mirrors, language variants and irrelevant matches. Topics included engine releases, materials, branch geometry, red squirrel posture, tilt, camera comfort, field audio, mobile GPU cost and display timing. Those are discovery counts. Only selected results informed the plan. Use [engine sources](#11-engine-languages-and-tools) for release decisions and the [asset register](#13-source-assets-for-the-one-tree-proof) for local files. The supplied video and its published production scripts remain separate evidence.

The separate **Exa Ultra** investigation reported 145 searches and returned 55 distinct source URLs. Its four groups contained 16 toolchain sources, 14 on input and performance, 12 on rendering and 13 asset leads. There is overlap with the targeted searches. The index below preserves those leads by decision, with the authors’ paper linked directly for the branch study. A link records a research lead. Only items in the asset register are local downloads.

| Decision | Sources and alternatives | Use |
| --- | --- | --- |
| Toolchain | [Xcode](https://developer.apple.com/xcode/system-requirements/) · [Swift](https://forums.swift.org/t/announcing-swift-6-4-4/91745) · [MSL](https://developer.apple.com/metal/Metal-Shading-Language-Specification.pdf) · [GPU families](https://developer.apple.com/metal/Metal-Feature-Set-Tables.pdf) · [Apple agreements](https://developer.apple.com/support/terms/) · [RealityKit camera](https://developer.apple.com/documentation/realitykit/arview/cameramode-swift.enum/nonar) | Keep SDK, OS, feature set and language revision separate. |
| Unity | [Unity LTS](https://unity.com/releases/editor/whats-new/6000.7.1f1) · [Previous Unity Update](https://unity.com/releases/editor/whats-new/6000.6.12f1) · [URP](https://docs.unity.com/en-us/engine/6000.7/manual/render-pipelines/universal-render-pipeline/urp-reference/urp-universal-renderer) · [Unity terms](https://unity.com/legal/editor-terms-of-service/software) | Compare the LTS renderer only if authoring becomes the constraint. |
| Unreal and Godot | [Unreal 5.9](https://forums.unrealengine.com/t/unreal-engine-5-9-released/2880274) · [Mobile shading](https://dev.epicgames.com/documentation/unreal-engine/mobile-rendering-and-shading-modes-for-unreal-engine) · [Epic terms](https://www.unrealengine.com/en-US/license) · [Godot release](https://godotengine.org/download/archive/4.8-stable/) · [Driver settings](https://docs.godotengine.org/en/4.8/classes/class_projectsettings.html) · [Godot terms](https://godotengine.org/license/) | Check export and phone rendering before relying on editor features. |
| Response | [ProMotion](https://developer.apple.com/documentation/quartzcore/optimizing-iphone-and-ipad-apps-to-support-promotion-displays) · [Metal display link](https://developer.apple.com/documentation/quartzcore/cametaldisplaylink) · [Processed motion](https://developer.apple.com/documentation/coremotion/getting-processed-device-motion-data) · [Sensor rate](https://developer.apple.com/documentation/coremotion/cmmotionmanager/devicemotionupdateinterval) · [Optical latency measurement](https://liagm.github.io/pdf/affordable.pdf) · [Continuous collision](https://docs.unity3d.com/Manual/class-Rigidbody.html) | Keep sensor, simulation, presentation and camera clocks distinct. Run swept contacts at the highest diagonal speed. |
| Timing | [Metal HUD](https://developer.apple.com/videos/play/tech-talks/110339/) · [Instruments](https://developer.apple.com/documentation/xcode/analyzing-the-performance-of-your-metal-app) · [Power](https://developer.apple.com/videos/play/meet-with-apple/242/) · [Playdead](https://loopit.dk/inside_shipping_on_ios.pdf) | Use a recording to reproduce the same turn and confirm with a player holding the phone. |
| Device comparisons | [iPhone 17 Pro](https://www.notebookcheck.net/Apple-iPhone-17-Pro-review-Faster-longer-further-Is-that-enough.1140998.0.html) · [iPhone 18 Pro Max](https://www.gadgetbytenepal.com/iphone-18-pro-max-review/) · [iPhone 15 Pro](https://www.digitalfoundry.net/articles/digitalfoundry-2023-full-fat-resident-evil-village-on-iphone-is-a-captivating-tech-demo-but-hard-to-recommend-playing) · [Display timestamps](https://developer.apple.com/documentation/metal/mtldrawable/presentedtime) | Keep third-party workloads as context. Measure actual Nutty presentations directly. |
| Wood and leaves | [Branch collars](https://webhome.cs.uvic.ca/~blob/pdf/2004_cgi_tree_modeling.pdf#page=1) · [Bark](https://diglib.eg.org/items/5a93b66f-cd1b-4b36-af79-414174e04bf0) · [Cut-outs](https://research.nvidia.com/sites/default/files/pubs/2017-02_Hashed-Alpha-Testing/Wyman2017Hashed.pdf) · [Leaf transmission](https://diglib.eg.org/items/e7e2b825-64f0-4059-adf9-1ad4a2f089aa) · [Forest light](https://doi.org/10.1111/j.1467-8659.2012.03016.x) | Prioritise silhouette, contact and transmission. Use a prepared far canopy. |
| Light and fur | [Materials](https://google.github.io/filament/main/materials.html) · [Contact shadows](https://www.bendstudio.com/blog/inside-bend-screen-space-shadows/) · [Shafts](https://doi.org/10.2312/egs.20091048) · [Mobile fur](https://doi.org/10.1145/2787626.2787649) · [Shells and fins](https://hhoppe.com/fur.pdf) | Keep costly shafts and extra fur layers as comparisons if the first image lacks depth. |
| Resource use | [Memory](https://developer.apple.com/videos/play/wwdc2022/10106/) · [Apple GPU](https://developer.apple.com/videos/play/wwdc2020/10602/) | Check attachment storage and repeated retries before reducing near detail. |
| Oak and foliage | [Jolcham bark](https://polyhaven.com/a/jolcham_oak_bark_01) · [English oak mesh](https://www.blendkit.com/asset-gallery-detail/b95b990a-c96b-4260-a1a8-0b7318f10ded/) · [Two-sided leaf](https://www.cgbookcase.com/textures/oak-leaf-01) · [Twig atlas](https://3dtexel.com/product/oak-leaf/) | Jolcham downloaded. Other three are optional leads, including a species-specific mesh and a front/back leaf. |
| Tree structure and light | [LSU oak](https://xyz.cct.lsu.edu/quercus-alba-01/) · [Göttingen scans](https://data.goettingen-research-online.de/dataset.xhtml?persistentId=doi%3A10.25625%2FFOHUJM) · [Dry branches](https://polyhaven.com/a/dry_branches_medium_01) · [Autumn light](https://polyhaven.com/a/autumn_forest_02) | LSU and dry branches collected. Keep Göttingen and autumn light as alternatives. |
| Audio | [Forest](https://bigsoundbank.com/forest-4-s2749.html) · [Park](https://opengameart.org/content/park-ambiences) · [Gavel](https://bigsoundbank.com/gavel-1-blow-s1588.html) · [Brush](https://bigsoundbank.com/brush-on-wood-s1106.html) · [Wood impact](https://opengameart.org/content/saw-or-wood-impact) | Forest, park and brush collected. Skip gavel and saw effects for the climb. |

**Decision after review.** The research suggested parallel Unity and native trials. With one authored route, use one renderer initially. Keep the same asset and replay specification for a later comparison if the need arises. A second implementation now would delay the tilt and picture test. The project keeps the existing 20-minute minimum and extends the test if the phone is still warming.

---

## 15 Effects and immersion

**Discussion notes · 23 December 2026.** The goal is one convincing near miss and one landing on the [endless route](#04-nutty). Keep the gap unmistakable at speed. These are experiments for the next build. The phone still has the [first oak](#nutty--how-to-play-build-and-check-it).

### The moment to aim for

A gust turns a few leaves pale side up. A gap of sunlight travels down the branch, across the bark and over the left paw. You lean away. The claw catches a lip, the moss folds and a shred of bark spins off. You hear a low creak on the side you just passed. On take-off the footfalls stop. For an instant you hear only air and the crown above you. The receiving limb dips, the claws bite, the phone gives one short knock and you are already looking for the next opening.

Three things have to agree for that to work. The light must touch the same wood as the paw. The sound must come from the contact you saw. The next lean must take effect when you expect.

### Where the present picture loses depth

[Look at the four approaches](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Four-branches.jpg) and [watch a full turn](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Previews/Turn-Right.mp4). The branches have distinct outlines. The long section of bark under the paws needs stronger depth cues. Start with [the shaped fork and independent leaves](#06-making-the-woodland-look-real).

- **The gap under a claw.** The [camera](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Renderer.swift) sits a nominal 11.6 cm out from the trunk. At a 1,320 × 2,868 full-screen aspect its projection gives about 84.8° vertically. At 20 cm camera depth a 1 mm face-on detail spans roughly 7.9 output pixels. The [sun shadow](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Forest.metal) covers 4.10 m in 1,536 samples, about 2.67 mm per texel in the light plane. The two projections differ, but the scale warrants a close-up test.
- **First experiment.** Keep the large moving shadow and compare a small, tightly framed shadow over the grips against cheap local darkening where each pad almost touches the bark. Let the gap open as the toe lifts. Keep contact shadow separate from the darker crevices baked into the oak. Reject a black halo, a shadow that sticks to a raised paw or doubled darkness.
- **The underside of a fork.** The current ambient colour largely follows the surface normal's upward component. Try [precomputed directional light](#14-research-notes-for-the-oak) around each trunk. Let a sheltered groove take warm reflected wood light, a sky-facing edge take cooler fill and a lit leaf transmit a trace of green. Move the sun and the gust independently. Use offline path tracing as the lighting reference.

### Which anti-aliasing would help

Three defects have different fixes. Jagged silhouettes need better edge coverage. Bark that sparkles on the move needs filtered colour, normals and roughness at the correct scale. A smooth-looking cylinder needs shape and light.

[The renderer](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Renderer.swift) draws with four samples per pixel and sRGB output, on both the Metal and the Metal 4 path. `NUTTY_SAMPLES=1` or `2` asks for fewer, and the simulator uses one. The samples use temporary tile storage and [alpha-to-coverage](https://developer.apple.com/documentation/metal/mtlrenderpipelinedescriptor/isalphatocoverageenabled) for cutout edges, including leaves and moss. [Apple’s tile architecture](https://developer.apple.com/documentation/metal/tailor-your-apps-for-apple-gpus-and-tile-based-deferred-rendering) can keep the individual samples on chip and [resolve the finished colour](https://developer.apple.com/documentation/metal/improving-edge-rendering-quality-with-multisample-antialiasing-msaa) once. Extra samples still cost time.

| Earlier Mac comparison | 1× | 2× MSAA | 4× MSAA |
| --- | ---: | ---: | ---: |
| Whole image, 60 steps/s | 8.934 | 7.853 | 7.171 |
| Upper 28% of the view, 60 steps/s | 9.040 | 7.261 | 6.191 |
| Whole image, 120 steps/s | 9.161 | 8.073 | 7.394 |

Lower is better. These values measure error in the change between adjacent frames against a high-resolution reference. Rechecked [60](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Oak/Motion60/comparison.csv) and [120](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Oak/Motion120/comparison.csv) from their raw records. Each uses five clips and 315 frame pairs per setting. The upper region includes sky and wood as well as leaves. At 60 steps/s, 4× cut whole-picture error by 19.7% and upper-region error by 31.5% relative to 1×. This [earlier oak](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Oak/README.md) predates the moving canopy. The numbers measure neither frame rate nor perceived realism.

**Four samples, since 24 December 2026.** On the M3 Pro at 1,206 × 2,622 the whole frame took 1.68 ms with one sample, 1.83 ms with two and 1.90 ms with four, at the median. Leaves, twigs, claws and single hairs gain clearly. The owner wants the best picture, so four is the default. The phone has not measured it yet.

**First phone choice to test.** Draw at native 1× with four samples per pixel. If the phone cannot hold the target rate, go to two samples, then to one, and only then compare MetalFX Temporal with it during the same turn. Preserve leaf coverage in smaller texture levels. Compare the shader’s current 4× anisotropic filter with a higher setting on oblique bark. Soften tiny specular highlights as the surface recedes. Review the result during a fast reversal.

**What about FXAA and TAA?** FXAA smooths high-contrast edges in the finished image. It can soften claw tips and cannot see what flickered a frame ago. Temporal AA (TAA) combines samples from successive frames. It can steady finer detail, but the history needs to follow each moving surface. Test the temporal scaler below as its own path, starting with one geometry sample, without stacking a second temporal filter.

**Fix the bark at the source.** [Move the light over a few centimetres of bark](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-03/Results-9892536/Review.html). The returned GPU samples compare three height scales under the same light. Look for a shadow that switches sides around a ridge and stays attached during the turn. The [full 8K comparison](#first-fork-under-a-moving-sun) shows how much direct light each scale blocks. A rounded fork still needs a shaped mesh and a real contact shadow.

### DLSS, MetalFX and the 8K masters

**Implementation on 23 December.** The [Mac comparison](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Metal4/README.md) uses MetalFX Spatial at 85% of each output dimension. Native rendering remains the default. The temporal scaler, its motion vectors and the phone resolutions below are future tests.

[NVIDIA DLSS](https://www.nvidia.com/en-us/geforce/technologies/dlss/) targets GeForce RTX hardware. [MetalFX](https://developer.apple.com/documentation/metalfx) is the native Apple family to evaluate. Neither creates missing 3D structure in the oak. Keep the [8K material sources](#nine-sections-of-a-climbing-oak), prepare filtered, compressed levels for the phone and bring the next trunk into memory before its landing is visible. The runtime scaler works on the camera image.

| Candidate | Test for Nutty | What rules it out |
| --- | --- | --- |
| [MetalFX Temporal](https://developer.apple.com/videos/play/wwdc2025/211/) | A trial for the 17 Pro Max if it cannot hold native resolution. Reconstruct 1,100 × 2,390 to 1,320 × 2,868. This shades 30.6% fewer scene pixels. Include the motion and scaler passes when timing. Reuse history across frames with subpixel camera jitter, linear colour, readable depth, exposure and accurate motion for the camera, paws, flexing limbs and individual leaves. Keep controls at display resolution. | A ghost paw after a turn, old wood visible after Fireball, leaf trails against sky or exposure flicker. Inspect motion first. Try a [reactive mask](https://developer.apple.com/documentation/metalfx/mtlfxtemporalscalerbase/reactivemasktexture) only for persistent particle trails. |
| [MetalFX Spatial](https://developer.apple.com/documentation/metalfx/mtlfxspatialscalerdescriptor) | Fallback for persistent trails or unavailable temporal support. Use the same internal and output sizes. Try 2× MSAA only when cutout edges need it. Include the resolve and scaler when timing. | Soft claws, thin twigs disappearing, shimmering wet bark or too little time saved after the resolve and upscale. |
| [MetalFX frame interpolation](https://developer.apple.com/documentation/metalfx/mtlfxframeinterpolatordescriptor) | Leave off for live steering. Consider for a saved replay. An intermediate image adds no new tilt sample or physics decision. | Any extra delay in dodging, a false branch edge or a doubled pickup. Track generated frames separately. |
| [Ray tracing and denoising](https://developer.apple.com/documentation/metalfx/mtlfxtemporaldenoisedscalerdescriptor) | The [A19 Pro](https://support.apple.com/en-gb/125091) has hardware ray tracing. Compare a limited near-field ray test with the grip shadow only if the cheaper option misses visible detail. | Wind-driven geometry updates, noise, extra buffers or heat take time away from the turn. Keep full path tracing offline. |

Check [scaler support and permitted ratios](https://developer.apple.com/documentation/metalfx/mtlfxtemporalscalerdescriptor) on each target. The [2026 Metal guide](https://developer.apple.com/wwdc26/guides/metal/) describes a redesigned neural upscaler specifically for M5 Pro and M5 Max. Do not assume the same performance on iPhone. The [regular Metal command path](https://developer.apple.com/documentation/metalfx/mtlfxtemporalscalerdescriptor) can test basic MetalFX before any decision on a Metal 4 migration.

### What the player should notice

- **Sun through a leaf.** Preserve bright light in a linear scene buffer before the final display conversion. The current shaders compress highlights into standard range before writing the image. Move that step to the end for this trial. Test [extended dynamic range](https://developer.apple.com/videos/play/wwdc2022/10113/) for a few sky gaps, wet glints and the Fireball ember. Keep bark midtones readable when brightness falls and extra display range disappears. Allow a faint glow around the hottest points.
- **Depth in the air.** Put real twigs close, the next tree at its physical distance and pale haze further back. In damp air let one narrow shaft of light reveal a few drifting particles. Keep the central dodge clear. Avoid heavy depth blur, camera shake, speed zoom and full-screen motion blur.
- **Sound and touch.** The [current mix](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/WoodlandAudio.swift) pans sounds and the [phone](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Session.swift) gives a pulse on a stopping hit. Try [positional audio](https://developer.apple.com/documentation/avfaudio/avaudioenvironmentnode) for one flexing limb and a passing gust. Use [Core Haptics](https://developer.apple.com/documentation/corehaptics) sparingly for a catch, landing or fracture. Compare identical tilt holds with vibration on and off. Drop any cue that causes unintended steering. Keep muted play and Reduce Motion usable.

### Three details to try one at a time

**Let the player see their ears.** Start with the [first right-hand fork](#12-development-plan) in low side light. Find a sun angle where the head casts a shadow onto the bark ahead. As you lean left, the tips of two ears pass over a raised knot. The shape breaks across the ridges, then vanishes in the branch’s shade. Use the posed body and the actual sun. Turn the sun round in the same replay. Drop the effect if the outline follows the camera, reads as a second squirrel or obscures the gap. Keep steering responsive throughout the stride.

**Carry a trace of the tree.** When the outside wrist brushes dry moss, let one loose strand snag in the guard hairs. It rides the next grip, then shakes free as the wrist flicks away. Attach it at the real contact and give it the wrist’s velocity on release. Reuse the brush sound once. Leave the paw clean on a clear pass. Keep this rare and away from the centre. Reject it if it looks like a pickup or sticks to the screen.

**Let the crown open.** On the first safe crossing, run out of deep canopy into a patch of sky. Nearby leaves fall out of view, the next oak separates from the far hillside and the air grows clearer between the last footfall and the landing. Keep the receiving bark exposed correctly throughout. The player should feel the height without looking down. Test muted and with Reduce Motion. Keep the full warning time and a steady camera. Reject the shot if anyone loses the landing to glare.

Use the same input twice, once with each proposed detail enabled and once without it. Ask which clip feels more like being the animal, then ask where the next safe gap was. Keep an effect only if the first answer improves and the second stays clear.

### The first comparison on the phone

Use the same input, art and exposure for each candidate. Hold still for a gust, lean past a backlit branch, reverse, break a branch and land on another tree. Until those last two events exist, use the impact and retry as a partial test. Confirm [Game Mode](https://developer.apple.com/documentation/bundleresources/information-property-list/lssupportsgamemode) in the built app. The project has no explicit iPhone opt-in today.

Follow the [20-minute test](#12-development-plan). Keep 120 Hz simulation. Test 60 and 80 fps separately on iPhone, then adaptive refresh. Try 90 where supported. That leaves 12.50 ms at 80 or 11.11 ms at 90. A 120 fps mode is optional. Preserve the grip, gap and contact sound first. Reduce distant overdraw, particles and broad haze before touching nearby detail. Keep a steady 60 fallback. A mode earns its place when the climb reads clearly on a warm phone and the player wants another go.

---

## 16 Fur, wind and woodland variety

**23 December 2026 · Proposed additions.** Spend the first art pass on the backs of the paws and the wood between them. The player sees both on every stride. **No fixed size target.** Keep the fullest source data available. Let the view and the device tests decide what to ship. Keep the [18 m practice oak](#12-development-plan) as the repeatable test.

**The hair groups are dropped.** If a simulation ever comes back, first repeat the [moving wrist comparison](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/Readiness.md#what-changed-the-plan) with roots fitted to the skin. In the first CPU trials, changing the solver changed the error by more than adding groups saved. Keep both counts as controls. Reject a fix that lifts hairs out of the tree by pushing them through the arm.

### The first shot to prove

At the 3.6 m fork the right paw lands beside a curl of bark. A crosswind parts the longer chestnut hairs and shows darker fur beneath. One tuft catches the sun, lies flat against the wood and springs back when the paw lifts. Tilt left around the trunk. The exposed leaves are still moving, but the wrist in the lee of the trunk settles. The branch passes close enough to brush the outer hairs. The claws stay put.

[Inspect the existing wrist](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Grips/wrist-after.png) · [Compare the four approaches](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Four-branches.jpg) · [Watch the current breeze](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Previews/Breeze-and-climb.mp4)

### Make fur move independently of the arm

The [paw mesh](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Paws.swift) already has individual guard hairs, longer strands and wrist whiskers. The [shader](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Forest.metal) moves the paws and compresses the wrist over a ridge. The missing cue is the coat changing shape in response to local air and contact.

| Detail | First experiment | Reject if |
| --- | --- | --- |
| Different lengths | Keep a dense, opaque undercoat. Comb short hairs around the toe joints, longer overlapping tufts up the wrist and a few loose tips across the outline. Give the two paws different partings. | Fingers look like fur tubes, roots slide or tips form a regular fringe. |
| Wind through the coat | Bend the hairs the game already draws, in the shader. The [simulation with 24 and 48 groups](#one-oak-from-the-squirrels-viewpoint) failed its own checks and is dropped. Anchor each hair to the skin and bend its middle and tip. Let nearby hairs follow with slightly different stiffness. Use air velocity relative to that part of the arm, including the forward reach. | The whole coat rocks as one piece, the wind moves the claws or a stationary paw and a fast reach look identical. |
| Branch contact | Sweep a patch against the collar. Flatten only the touched hairs, comb them along the brush direction, then let them recover. Trigger one soft brush from contact. | Hairs poke through wood, a clean pass makes a scrape or visible fluff changes the hit box. |
| Fine light and shadow | Let a narrow highlight move along the hairs over a softer warm glow. Darken where tufts overlap. Carry the bending shape into its shadow and the previous rendered pose into MetalFX. | A permanent bright outline appears in shade, moving tips sparkle or a second paw lingers after a reversal. |
| Wet fur, later | Gather damp tips into darker irregular locks. A drop hangs from the low edge and leaves on a flick. Let dry inner fur stay fuller. Tie wetness to the [surface and sound model](#09-weather-and-seasons). | Rain gives the whole paw a glossy plastic coating, or wet and dry tufts recover in lockstep. |

Use [guide hairs](https://gpuopen.com/download/TressFX5.0_DeveloperGuide.pdf#page=38) as an authoring reference and [fur light scattering research](https://lingqiyan.github.io/ucsb-assets/project_page/fur2/index.html) to judge an offline close-up. Keep the first Metal trial on the existing forepaws. Save the full tail and body coat for chase view.

**Where to spend the triangles.** In the [1,100 × 2,390 trial](#05-native-iphone-and-metal-plan) with an 84.8° vertical view, a 0.1 mm feature facing the camera at 20 cm covers about 0.65 internal pixels. A 0.3 mm feature covers about 1.96. Use real tapered strands along the moving outline, between fingers and where tufts part. Let the finer fibres inside the coat contribute to a stable sheen. Check both silhouettes against bright sky and dark wood.

**Wind test.** Film the same grip in still air, left and right gusts, then behind the trunk. Hold the camera still before moving. The exposed tips should reveal wind direction even muted. On the sheltered side the paw still stirs its own fur when it reaches. Repeat with the same tilt trace. Grip points, hit times and score must match. The [later physical wind test](#07-weight-grip-and-flight) can apply forces separately.

### Give every tree a history

The [current oak](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Oak.swift) has twelve different main limbs. The distinctive bends only begin after the first six segments, which preserve the solid base. This is the wood the player passes closest to. Change that junction first, and build collision, claw support and the shadow from its new shape together.

| Tree to try | What changes in the climb | Signature detail |
| --- | --- | --- |
| Old spreading oak | A broad swelling below a low fork makes the player start a long turn early. | Grain divides around the fork. A lost limb has left a rounded lip growing over the scar. |
| Oak at a woodland edge | A leaning trunk carries most of its crown on one side. One route runs in shelter and the other opens into wind. | The same gust first turns the exposed leaves, then lifts the outer wrist hairs as the player rounds the trunk. |
| Storm-damaged oak | A broken leader and an upright replacement shoot produce a different skyline. | Dark weathered fibres on the old break contrast with pale wood from a fresh Fireball hit. |
| Scots pine, later | Staggered tiers leave a winding gap between stubs. | Needle bundles flex from the shoot, with orange plates higher up and occasional resin catches in side light. |
| Silver birch, later | Smaller offset forks reward short corrections. | Thin curls of pale bark cast little hooked shadows. Keep loose strips clear of solid obstacles. |

**First variety targets.** Sculpt six distinct oak junctions, including a narrow V, open Y, sweeping elbow, low hanging limb, healed stub and torn stub. Try four outer growth patterns where the wood allows it. A branch could sweep upwards, droop then recover, fork again early or carry a fan of small twigs on one side. For stubs, vary the old break and surviving side shoots. Review the combinations in plain grey. The [comparison of 72 modelled branches](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Tables/branches.csv) found that healed stubs look alike whatever grows from them, so count those as one shape. Discard implausible joins even if that leaves fewer choices. Vary taper, lean, twist and where the grain splits. Rotating the same branch or changing its moss still counts as the same shape.

**Leaves at paw distance.** The [present tree](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Wind/clearance.txt) has 23,907 leaves using 14 shapes. Start with 48 distinct oak outlines distributed across young, mature, worn and drying leaves. Give the nearest leaves a folded midrib, different upper and lower faces, vein thickness and occasional bite marks. Keep age and wear clustered by twig and season. Let a gust travel across the crown, rattle a dry tip, lift the wrist fur and pass. Preserve pauses between gusts. Check again at the [old 5.56-second repeat](#06-making-the-woodland-look-real).

**Catch repeats.** Start with 50 reproducible route seeds. Compare the next six forks from the approach, near the claw and from the side. Use silhouette-only views first. Keep the same distinctive broken stub out of consecutive trees and avoid repeating a junction and outer branch combination within six encounters. Revisit a tree and its scars must stay put. If variety runs short, keep the tested safe passage. Run the [warning and reach checks](#12-development-plan) on each route.

### How to decide what ships

[The 17 game resources](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Wind/resources.sha256) total **78,345,369 bytes**. All 17 checksums matched on 23 December. The [release check](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Wind/builds.txt) also records the same resources on iOS. This count excludes the executable and the rest of the installed app. Of the 78.35 MB, the current coat texture uses 2.10 MB. Individual hairs are generated by the game. Their movement needs rendering time more than storage.

Archive the source measurements, uncompressed guide data, seeds and 8K variants together. The [woodland study](#woodland-04--paws-branches-and-leaves) includes an offline selection of wrist, branch and foliage assets. Import only a small comparison set into a future build. Use the same plant, turn and gust to see what disappears at 4K or 2K. Preserve fine hairs, changing leaf edges and near contact where a difference survives motion.

**Why keep 8K masters outside the app?** With the [proposed compressed texture formats](#05-native-iphone-and-metal-plan), six square 4K material sets including all smaller levels use about **253.76 MB**. The same six sets at 8K use **1,014.67 MB**. This example counts a normal texture plus two colour or material textures per set. Compare two sets per species, then keep only detail visible at climbing speed. Reuse material across different shapes without repeating recognisable scars.

**Share distant shade carefully.** The [existing oak](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Oak.swift) uses 10.49 MB for one 16-phase leaf shadow sequence. Twelve separate sequences of that size would take 125.83 MB before considering how many have to be resident at once. Try a shared layer for the distant canopy and keep the shadows from nearby leaves attached to the actual tree. Check joins as the crown opens.

**Keep the next landing ready.** Hold the paws and near trunk at full chosen quality, prepare the next landing before the player sees it and retire wood once it cannot be reached or seen. Keep a usable lower-resolution version during loading. [Apple’s Metal guidance](https://developer.apple.com/documentation/metal/dynamically-adjusting-texture-level-of-detail) explains why delaying texture uploads alone can still reserve the full allocation. Measure peak memory during a crossing. Track [installed and download sizes](https://developer.apple.com/documentation/xcode/reducing-your-app-s-size) separately for each release variant.

### What to try first

1. **One dry wrist and one fork.** Run the opposite-gust test at the same angle and exposure. Compare the bending hairs with the current wrist. Judge at phone size, then inspect slow motion for clipping.
2. **One moving shadow.** Built on 25 December 2026. The [bake with 16 phases of wind](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Wind/shade.txt) is gone. The crown is drawn as the sun sees it, in [four layers by their distance](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Dapple.swift) up the light, each blurred by the disc of the sun, and the layers sway with their twigs. What the near shadow map holds is left out of them, so nothing is shaded twice.
3. **Three distinct oaks before a larger forest.** Compare a spreading, leaning and storm-damaged oak. Keep the first crossing easy. Expand the library only after the shape, landing and size checks pass.
4. **Use the [offline pose sets](#woodland-04--paws-branches-and-leaves).** Pick one wrist. The same roots are available at rest, in opposing gusts, during a brush and shortly after release. Compare the shape under a fixed light before trying it on the moving paw. These poses still need an anatomical fit and a continuous response to wind.

Keep [MetalFX Temporal and the phone timing trials](#15-effects-and-immersion) separate from the asset-size decision. Protect fur near the claws, branch outlines and clear steering. If the frame runs late, reduce distant leaves and shadow work first.

---

## Oak at 8K

**Use the original scan for the nearest grip. Try A and B on the approach.** The first batch removed the obvious straight bands after a local repair. Moss and light lichen still recur. Both layouts need a moving test before covering an 18 m trunk.

### Look at the wood

- [Portrait detail, 4,608 × 8,192](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Oak-8K/Oak-contact-8K.jpg) uses the higher-resolution original. This is the reference for a small patch near a claw.
- [Join study, 8,192 × 4,608](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Oak-8K/Oak-join-8K.jpg) uses the final A and B maps. The top half ends with A and the bottom half starts with B. The left and right edges of the texture meet down the centre of the picture. Check the cross in the middle at 100%.
- [Small portrait](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Oak-8K/Contact-preview.jpg) and [small join study](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Oak-8K/Preview.jpg) are for quick inspection.

Both are offline material studies. A warm light from the upper left and cooler sky light reveal the relief. The normal map steers light, the height map casts short shadows and roughness controls the highlights. Height scale comes from comparing slopes to the normals. It remains an estimate. Neither image includes a trunk mesh, a measured paw contact or a phone render. Keep the light out of the base colour.

### What to open

| Files | What they contain |
| --- | --- |
| `../../Assets/Oak/jolcham_oak_bark_01_*_8k.png` | Five untouched 8,192 × 16,384 maps. The publisher’s largest listed PNG set. This edition arrived after the AIRR trial. |
| `../../Assets/Oak/jolcham_oak_bark_01_*_4k.png` | Five untouched 4,096 × 8,192 inputs to the trial. |
| `Oak-A-*-8K.png`, `Oak-B-*-8K.png` | Ten 8,192 × 8,192 lossless 16-bit maps. Two new layouts sourced from the smaller scan. No AI enlargement or additional captured area. |
| `4K/`, `2K/` | Ten 4,096-square and ten 2,048-square comparison maps. Each comes directly from its 8K master. All remain 16-bit. |
| [Masters](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Oak-8K/masters.sha256), [reductions](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Oak-8K/derivatives.sha256), [stills](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Oak-8K/stills.sha256) | SHA-256 checksums relative to this folder. Original checksums and download links are in the [asset register](#13-source-assets-for-the-one-tree-proof). |

Choose one letter and size for all five channels. `diff` carries sRGB colour. Decode `nor_gl` as a tangent-space normal with positive Y up, then verify the tangent basis on the trunk. `disp` is relative height, `ao` ambient occlusion and `rough` roughness. Read those four maps as linear data. Never use the lit JPEGs for shading.

At the proposed scale, the source covers 1 × 2 m and each square covers 2 × 2 m. A square wraps once round a cylinder of radius 31.8 cm. At the proposed 30 cm radius one wrap compresses the horizontal scale by 5.8%. Measure the real fork and account for taper. The native scan samples approximately 0.122 mm per texel. The square masters sample 0.244 mm. More area and more detail are separate gains.

### What ran on 22 December 2026

One Isambard-AI job completed on a single NVIDIA GH200. The job took 43 seconds including build and checksums. The compute step took 34 seconds. That is about 0.012 allocated GPU-hours by wall clock. Transfer and local finishing are separate. No estimate of price, quota or runtime frame rate follows from this.

The inputs were the five smaller [Jolcham Oak Bark 01](https://polyhaven.com/a/jolcham_oak_bark_01) files by Charlotte Baglioni, published under [Poly Haven’s CC0 licence](https://polyhaven.com/license). Only those maps and the offline processing files went to the cluster. No game sources, film, ZIP, models or training data from the references went into this run. Keep this batch as research. Commercial production clearance under the [compute award](https://docs.isambard.ac.uk/policies/access_terms/) has not been established.

- **Layout.** With seed 17291222, the search compared 16 joint arrangements of A and B. Each had 54 placements, four passes and 384 candidates at each placement per pass. It tested overlap in all five maps and discouraged repeated origins. Trial 07 had the lowest mean cost, 1.2207123. Cost ranks the search candidates. It says nothing about how convincing they look.
- **Joins.** Six columns, four interior rows per arrangement and a common band at the top and bottom. No flips, rotations or enlargement. A path through each overlap minimised mismatch. The saved placement and cut data have SHA-256 `c98f0b2aaa55a4e55087c50944c14e8dec738fb58a6b5b2bc3c9c0150d45ed96`.
- **Repair.** All ten downloads matched the remote hashes. The initial A colour image nevertheless had hard cuts at rows 604, 2460, 4316 and 6172. Rebuilt both arrangements locally from the saved AIRR paths and original pixels. Every channel uses the same 16-texel transition. Normal vectors were normalised again. Only the rebuilt maps are here.
- **Reductions.** Average 2 × 2 and 4 × 4 footprints directly from the master. Decode colour to linear light and encode back to sRGB. Average normal vectors and restore unit length. Average the three scalar fields individually. Keep these as controls when testing roughness adjusted for lost normal variance.

### What passed

| Test | A | B |
| --- | ---: | ---: |
| Strongest row change divided by the median row change in colour | 1.16× | 1.12× |
| 95th percentile colour difference around the trunk, edge / interior | 0.0874 / 0.0891 | 0.0801 / 0.0911 |
| 95th percentile colour difference along the trunk, edge / interior | 0.0886 / 0.0886 | 0.0886 / 0.0925 |
| Half-turn correlation of encoded brightness | −0.064 | −0.053 |
| Largest absolute normal length error | 0.000026 | 0.000026 |

The initial A row ratio was 5.30×. These differences use absolute adjacent code values averaged across RGB on a 0–1 scale. The wrap test uses every edge pixel against sampled interior neighbours along the same axis. The two layouts have matching first rows and matching last rows in all five maps, with 348 identical full rows in total per channel. Their last and first rows are neighbours, so the edge test still matters. A low half-turn correlation rules out a simple duplicated half. Other repeated patches remain visible.

All 30 PNGs were decoded at their expected dimensions and bit depth. Reduced pixels matched the filter outputs on readback. All normal lengths were checked. The next test is the same 3 m turn in both directions, with the original and the variants viewed under identical sun and sky. Mark recurring moss, light patches, any changes in apparent ridge height and any highlight shimmer. Keep one distinct measured fork for the close pass. Review the full 18 m route before expanding the library.

[Inspect the offline tools and original GPU inputs](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Oak-8K/Study/README.md) · [Check the local file inventory](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Inventory/README.md)

---

## Nine sections of a climbing oak

**The full 18 m can now use a different 8K square for every 2 m of height.** Start at the lower edge of Oak-01. Each image faces up the tree, so its top meets the bottom of the next image. For a flat sheet put Oak-09 at the top and Oak-01 at the bottom. Wrap horizontally. Do not shuffle the panels.

[Check the four-metre join at 4,608 × 8,192](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Climb-8K/Four-metres-8K.jpg) or [open a small preview](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Climb-8K/Four-metres-preview.jpg). The centre of the image crosses Oak-02 to Oak-03. This is a flat material study under raking light. The [game](#nutty--how-to-play-build-and-check-it) uses the same variant family on moving geometry.

### Files per section

Six 8,192-square, 16-bit PNGs per folder. One letter and size no longer suffice to identify a panel. Keep the numbered folder with its six maps.

| Suffix | Read as | Meaning |
| --- | --- | --- |
| diff | sRGB | Colour without directional lighting |
| nor_gl | Linear RGB | Positive Y tangent normal |
| disp | Linear | Relative height including tuft thickness |
| ao | Linear | Occlusion within the scan |
| rough | Linear | Surface roughness |
| growth | Linear | Divide the stored integer by 257 and subtract 128. Positive values denote moss and negative values denote lichen. Divide the magnitude by 127 for coverage. |

[SHA-256 checksums](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Climb-8K/checksums.sha256) cover the 54 maps and both light studies. The growth map describes the added growth. Small pre-existing marks remain in the underlying scan. The game now uses all six channels. The [importer](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/Bake.cpp) downsamples colour with occlusion in linear light and stores roughness in its own channel. Normals, height and growth share the second atlas. Separate height and growth grids let the claws and sound system look up the same patch underfoot.

The compressed whole-trunk atlases are 2,048 × 8,192, with a separate 4,096-square local detail scan and two 256 × 2,304 CPU fields. At 589,824 checked positions, the mean absolute errors in 8-bit values after GPU decoding were 1.92 for height, 3.34 for growth and 0.49 for roughness. The 564,354 samples outside the ambiguous moss transition zone gave the same dense or sparse classification on the CPU and GPU. [Metal check](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tests/SurfaceChecks.swift) · [Material comparison](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Picture/README.md)

### What changed

A second Isambard-AI run on 22 December 2026 used one GH200 for 43 seconds of job time, including 38 seconds for the compute step. A single field spans the tree from bottom to crown. The search picked comparatively dry, moss-rich and lichen-rich donor regions from the original five 4,096 × 8,192 [Jolcham Oak Bark 01](https://polyhaven.com/a/jolcham_oak_bark_01) maps by Charlotte Baglioni. The publisher lists the scan as [CC0](https://polyhaven.com/license). This remains a research prototype. [Compute terms](https://docs.isambard.ac.uk/policies/access_terms/) and source rights have different scopes.

The placement seed was 39261222. Distorted cell edges, varying exposure along the trunk and local hollow depth change the growth pattern. Colour, height, occlusion, normal and roughness use the same footprint. Donor orientation stays upright. The remote job generated the full five-channel sets and saved their raw pixel hashes, the placement table and compact control fields. Local reconstruction avoided a second transfer of roughly 10 GiB. Decoded PNG pixel hashes match the five-channel GPU hashes in all nine cases. All eight section boundaries agreed through two overlapping rows of control data. The largest normal length error was 0.00014.

| Section | Height | Moss | Lichen |
| --- | --- | ---: | ---: |
| 01 | 0–2 m | 21.95% | 3.33% |
| 02 | 2–4 m | 19.91% | 3.17% |
| 03 | 4–6 m | 12.06% | 4.83% |
| 04 | 6–8 m | 4.88% | 4.05% |
| 05 | 8–10 m | 11.87% | 3.48% |
| 06 | 10–12 m | 13.01% | 4.36% |
| 07 | 12–14 m | 2.22% | 5.15% |
| 08 | 14–16 m | 4.85% | 3.91% |
| 09 | 16–18 m | 3.39% | 5.79% |

The table counts pixels with more than half coverage. These values describe the generated pattern, not a botanical survey.

### Repeat and seam tests

- Downsampled each full panel to 128 × 128 averages. Compared every panel pair at 128 angular shifts. Maximum Pearson correlations were 0.286 for moss, 0.083 for lichen, 0.124 for brightness and 0.074 for height.
- The old A/B brightness signal repeated at a four-metre offset with a correlation of 1.000. The new value was 0.00034. The new moss correlation at the same offset was −0.00318.
- Compared nominal 25 × 25 cm windows on a 6.25 cm grid at 32 coverage levels. Skipped windows with fewer than 13 or more than 243 of the 256 cells over half covered. No exact duplicate emerged in 3,096 moss and 1,154 lichen windows. This does not exclude similar motifs, repeats at other scales or recognisable fragments of the original photo.
- Mean adjacent colour differences at vertical joins were 0.90–1.04 times the sampled interior difference. Horizontal wraps were 0.88–0.99 times the interior difference. The more sparse growth control varied more, at 0.14–1.84 times the interior difference at vertical joins. Recheck the final packaged textures in motion and under different lighting.

[Inspect the offline tools and original GPU inputs](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Climb-8K/Study/README.md) · [Check the local file inventory](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Inventory/README.md)

---

## AIRR 03 · Light on the first fork

**Completed on 23 December 2026.** Job 9892536 ran to completion on one NVIDIA GH200 in 27 seconds. All three 8192 × 8192 masters returned and passed verification. [Read the results](#first-fork-under-a-moving-sun) or download the [returned viewer](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-03/Results-9892536/Review.html) and open it locally. The app and the installed phone build are unchanged.

[Try the local shadow viewer](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-03/Relief-preview.html) · [Local working files](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Inventory/README.md) · [Archive checksum](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-03/nutty-relief-03.tar.gz.sha256) · [Runbook](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-03/Runbook.md) · [Data specification](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-03/JOB.json)

### Reproduce the study

To repeat the run, use `nutty-relief-03.tar.gz` from the local working archive and the adjacent checksum. The 122.58 MiB archive contains a single lossless height field, the GPU study, a verifier, a viewer template, the job description, instructions and an internal manifest. No game source, app bundle, photos, account details or signing files travel with it. The viewer here uses two local CPU crops. The GPU job returns its own viewer alongside the numerical results.

| Check | Value |
| --- | --- |
| Compressed bytes | 128,532,729 |
| Archive SHA-256 | `69e4794ad381339193fc6bc198b9b7a757c7955c5bde78feb44cd053a6d11331` |
| Input SHA-256 | `34ddab8a324fcca8ee69892ac9313ab4a5d8640af9db61647860d63a2232de3d` |
| Job shape | One GH200, 12 minutes maximum. The full job checks four small regions before starting the 8K calculation. |
| Return | Review archive, six 8K channel views and 3.1875 GiB of directional masters. [Download by scale](#first-fork-under-a-moving-sun). |

### Why this batch goes first

The bark looks flat during the turn. A change of light should move shadow from one side of a ridge to the other. Test this on the same patch the claws already follow. The [second study](#nine-sections-of-a-climbing-oak) supplied the 18 m layout and its moss variation. This one isolates a 2 m band containing the first fork and a join. It cannot change the silhouette of a smooth branch collar. That still needs shaped wood and a matching contact surface.

Open the viewer in a browser. Choose the first fork, set the light to **Right** at **16°**, then turn it towards the crown. Repeat on the join and check for a straight line through either axis. These are native 256 × 256 samples, about 59 × 63 mm per patch. Each percentage below counts pixels in local shadow with the light from the right. It measures a threshold on this surface only.

| Local CPU crop | 27 mm | 36 mm | 45 mm |
| --- | ---: | ---: | ---: |
| Bark beneath the first fork | 40.0% | 49.7% | 56.5% |
| Panel join at the wrap | 53.8% | 64.2% | 71.3% |

Start with **36 mm**, the prototype’s encoded depth scale. More shadow can obscure the gap between claw and bark. Use 27 and 45 to judge how much the shadows change. These three settings scale the same relative height field. A real ridge will occupy only part of the range.

### What passed here

- Both displacement PNGs matched the [panel checksums](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Climb-8K/checksums.sha256). The 8,192 × 8,512 input includes genuine margins above and below the 8K square. All 68,096 blocks of 32 × 32 samples reduced to the same bytes as the corresponding [contact grid](https://github.com/magrathean-uk/Nutty/blob/main/Game/Assets/Height.bin).
- The host evaluator passed a flat plane, a known slope and step, a wrapping ridge and gain order checks. Address and undefined behaviour sanitisers found no faults in the tested path. All 49,152 smoke records passed. The independent double-precision comparison checked 7,344 values with a maximum error of one quantisation step.
- A fresh extraction matched the archive and member checksums. The host results reproduced byte for byte. Corrupt input and damaged output were rejected. A sparse layout fixture exercised full-width seeking, all four witness windows, 126 reduced blocks and a deliberately damaged wrap. The fixture only supplies test data at known positions.
- The viewer matched the centre of each witness window. A local browser exercised two crops, 16 directions and five elevations, including a fully open overhead light. The percentage in shadow decreased or stayed level as the light rose.
- The shell passed syntax and ShellCheck. Apple Clang parsed both CUDA host and device paths against NVIDIA 12.6 headers, with a partial support warning. The full run used CUDA 12.6.77 on a GH200. Its [returned checks](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-03/Results-9892536/tests.txt) include the four regional comparisons and all 126 sampled proxy blocks.

### How this feeds the phone test

Compare the returned masks to the **same** camera turn and light. Reject seams, false shadow bands and edges that slide away from the contact. Sample the sun direction in each point’s tangent frame. Account for the existing ambient occlusion and relief before adding any new darkening. Never multiply the same occlusion twice. Keep the large masters offline. Try a compact filtered representation on one fork only if it earns the memory and shading time.

The [MetalFX and pacing plan](#05-native-iphone-and-metal-plan) keeps reconstruction separate from material detail. Use identical bark, light and inputs for native and reconstructed frames. [Phone acceptance](#12-development-plan) still needs a timed run on the physical device.

---

## First fork under a moving sun

**Start with the 36 mm field.** At a 16° light elevation from the right, the middle setting puts 47.34% of this whole band in shadow. Moving to 45 mm takes another 7.56 percentage points of direct light away. That can hide the separation between a claw and the wood. First compare the three settings during a turn with the same camera, surface and sun.

[Interactive comparison](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-03/Results-9892536/Review.html) · [Numerical results](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-03/Results-9892536/summary.csv) · [Returned checks](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-03/Results-9892536/tests.txt) · [Local files](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Inventory/README.md) · [Review checksum](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-03/Results-9892536/review.tar.gz.sha256)

The local review tar preserves every file byte for byte and removes the original account and group from its container metadata. Its checksum is for that local copy. Download the HTML and open it locally. The two 256² patches use native samples from the full fields. Pick a light direction and elevation. The image above the fork and the one crossing the wrap answer different questions. The first shows whether the detail reads, the second exposes seams. The 16° figures below include all 67,108,864 pixels per scale.

| Depth span | Mean sky openness | In shadow from right | 8K sky | 8K right horizon | All 16 directions and sky |
| --- | ---: | ---: | --- | --- | --- |
| 27 mm | 90.57% | 37.20% | `first-fork-27-sky-8K.png` | `first-fork-27-right-horizon-8K.png` | `first-fork-27.h16s` |
| 36 mm | 86.57% | 47.34% | `first-fork-36-sky-8K.png` | `first-fork-36-right-horizon-8K.png` | `first-fork-36.h16s` |
| 45 mm | 82.75% | 54.90% | `first-fork-45-sky-8K.png` | `first-fork-45-right-horizon-8K.png` | `first-fork-45.h16s` |

Sky pixels encode the local opening from black to white. Brighter horizon values mean the light must come from higher up to clear the ridge. Read both as linear data. Use the full byte layout and direction conventions in the [specification](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-03/JOB.json). These are relative depth settings on one measured source pattern. They do not establish a physical depth for any actual ridge.

### What passed

- Slurm job 9892536 ran on one NVIDIA GH200 120GB for 27 seconds with exit status zero. The job compared 49,152 small-region records with the full output. Its separate double-precision check covered 7,344 channel values within one quantisation step.
- The [master checksums](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-03/Results-9892536/masters.sha256) and all 34 review checks matched after transfer. Rebuilding the viewer from the three returned fields gave a byte-identical file. Against the [local CPU viewer](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-03/Relief-preview.html), only four of 6,684,672 channel values differed, all by one step. One difference was at 27 mm and three at 36 mm. The wrap crops matched exactly.
- The [offline reader](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-03/Results-9892536/bark-report.cc) processed all 201,326,592 records and matched all 51 channel totals in the [GPU log](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-03/Results-9892536/full/return/checks.txt). Increasing depth never lowered a directional horizon or increased sky openness. Each exported PNG decoded to the same source channel. [Checksums for the views](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-03/Results-9892536/views.sha256) also cover the comparison and summary.

To repeat the full-field check, use the [local relief files](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Inventory/README.md). Compile the reader as C++23 with libpng and zlib, adding `../../Woodland-04/Kit/jobs` to the include path for `plates.hpp`. Run in a disposable copy of this folder. It writes the six PNGs and prints the CSV.

These fields cover local occlusion only. A real branch still needs its own shape, a grounded shadow and a visible way round it. Compare with the [branch study](#woodland-04--paws-branches-and-leaves). Phone performance remains unmeasured.

---

## Woodland 04 · paws, branches and leaves

[Compare the 216 variations offline](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Compare.html) · [Inspect the 8K inventory](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Inventory/README.md) · [Run the study](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Kit/README.md) · [Inspect the measurements](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Review/README.md)

Start with **branch 005**. Compare it with **014** in plain grey before switching the bark back on. Look at where the limb joins the trunk and how much room would remain for the paws. In the viewer, choose **Growth** to see where the added moss and lichen sit. For the wrist, compare fur 005 and 029 in the same flow slot. The HTML file contains all its previews. Open it locally from the checkout. The 8K labels identify folders in the working archive.

These are offline material and shape studies. The playable oak, game code, installed phone build and runtime assets have not changed.

![First 24 junctions under the same light](https://raw.githubusercontent.com/magrathean-uk/Nutty/main/Materials/Woodland-04/Previews/wood-1.jpg)

### What came back from AIRR

Each family ran on one NVIDIA GH200 120GB. The three jobs overlapped. Slurm reported completion and exit status zero for all three. The times include compilation and verification. All 132 sets contain three 8192 × 8192 maps, giving **396 full-resolution maps** in total. The companion 1024² colour previews are separate.

| Family | Job | Elapsed | Deliverables | Evidence |
| --- | ---: | ---: | --- | --- |
| Fur | 9893489 | 4 min 5 s | 48 wrist fields with five poses per guide set | [Tests](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Verification/fur/tests.txt) · [432 files](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Verification/fur/masters.sha256) |
| Branches | 9893491 | 8 min 24 s | 72 closed junctions with matching surfaces | [Tests](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Verification/branch/tests.txt) · [720 files](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Verification/branch/masters.sha256) |
| Leaves | 9893490 | 54 s | 12 sheets of eight blades, half green and half dry | [Tests](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Verification/leaf/tests.txt) · [108 files](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Verification/leaf/masters.sha256) |

The GPU kernels created the surface fields. CPU work on the same nodes decoded the inputs, wrote and re-read the PNGs, constructed guide curves and meshes, and checked them. These tools use deterministic procedural rules and measured inputs. No generative image model ran on the cluster. The Mac made independent host references, checked the returns and prepared the review material.

### Fur

[Compare all 48 colours](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Previews/fur-colour.jpg) · [Review every guide set](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Previews/poses.csv) · [Guide measurements](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Verification/fur/tests.txt)

![The same guides at rest, in two gusts, pressed and released](https://raw.githubusercontent.com/magrathean-uk/Nutty/main/Materials/Woodland-04/Previews/poses.jpg)

The pale points mark fixed roots. Read left to right for rest, left gust, right gust, brush contact and partial release. The lower row shows radial height under the same patch, magnified 2.9× relative to the horizontal direction.

- Each of six colour palettes has eight length and flow variations. The colour map is a base for fibres. A flat application will still look painted. Start with 005 as the close comparison.
- Each `guides.obj` contains five groups with the same 1,024 six-point curves. Show one group at a time. `roots.csv` identifies the roots on a generic forearm in metres. Positive Y runs from wrist to elbow. The reference surface wraps around U. V runs towards the elbow.
- Across 49,152 roots, the recorded positions stayed fixed. Opposing gusts separated guide tips by **0.68–1.02 mm** on average per set. Strongly pressed guides lost **1.24–2.06 mm** of outward height. The five examples describe poses. An anatomical fit, collision with real bark and continuous spring response are future work.

### Branches

| Trunk group | Grey shape | Textured | Branch IDs |
| --- | --- | --- | --- |
| Upright | [View](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Previews/shape-1.jpg) | [View](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Previews/wood-1.jpg) | 000–023 |
| Leaning | [View](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Previews/shape-2.jpg) | [View](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Previews/wood-2.jpg) | 024–047 |
| Older | [View](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Previews/shape-3.jpg) | [View](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Previews/wood-3.jpg) | 048–071 |

[All bark maps](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Previews/branch-colour.jpg) · [Growth masks](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Previews/growth.jpg) · [Suggested comparison order](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Previews/branch-order.csv) · [Geometry tests](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Verification/branch/tests.txt)

Each sheet has six columns. They show a tight fork, open fork, sweeping limb, drooping limb, healed stub and torn stub. The rows change how each limb grows. All 72 pieces passed as one connected surface with no boundary edges. The 18 mm sampling grid gave 98,840–126,756 triangles per piece. These are high-detail reference meshes for judging shape. They need simpler runtime meshes and separate collision tests.

`junction.obj` and its material use two cylindrical UV regions. Wrap U, clamp V and inspect the collar and side twigs for projection stretch. The flat trunk ends are cuts through a short study section. `axis.csv` records segments, radii and proposed bend weights in metres and normalised units. The attachment should stay stable when the outer limb moves.

The [comparison order](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Previews/branches.txt) cuts the worst overlap between neighbouring limb silhouettes from **80.7% to 18.3%**. This includes the last piece beside the first. The test uses the projecting half in one fixed view. A playable sequence still needs a steering and clearance check from below.

For a sparse patch and a heavy one, switch **Growth** between **010** and **062**. The [measured maps](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Previews/growth.csv) average 1.93–12.53% added moss and 2.18–4.42% added lichen. Branches 050 and 053 had the most similar added moss, with 17.75% overlap at the same UV coordinates. Marks in the original scan can recur. Check 033 in particular under moving light. Its colour change across the wrap was 1.31 times the average step inside the preview.

### Leaves

[Green blades](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Previews/green.jpg) · [Dry blades](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Previews/dry.jpg) · [Green order](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Previews/green-order.csv) · [Dry order](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Previews/dry-order.csv)

The 96 variations come from fourteen source specimens. Each sheet is 8K with four columns and two rows. **Each slot is 2048 × 4096**, including transparent space. New proportions, lobes, twist and colour retain the same source coordinates across the material layers. Existing tears and holes in the source can still identify a repeated donor.

Use one named object from `blades.obj` at a time. The eight objects share an origin at the attachment point. The folded mesh has 11 × 18 vertices, including a margin around the scan. The OBJ uses bottom-left UVs. The CSV records anchors from top left. Bind `colour.png` as colour and straight alpha if the importer ignores the MTL opacity directive. Some specimens have a very short stalk. Check the actual anchor against its twig before use.

All 96 sampled outlines differed. Leaves 015 and 027 share **97.8%** of their normalised outline. Keep them apart. Seen from below, the [closest pair](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Tables/blades.csv) is 049 and 085 at 91.6%. Use that list for the climb. The [selection test](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Previews/leaves.txt) reduced the worst neighbouring overlap from 75.6% to 71.9% for green and from 86.3% to 73.3% for dry leaves. It includes the wrap back to the first entry.

### Channel guide

| Map | Colour space or units | Contents |
| --- | --- | --- |
| `colour.png` | sRGB, 8 bits per channel | Unlit colour and straight opacity. Fur and bark are opaque. |
| `length-um.png` | Unsigned 16-bit, linear | Wrist guide length in micrometres. |
| `height.png` | Unsigned 16-bit, linear | Relative wood or leaf relief. Calibrate displacement separately. |
| Fur `traits.png` | Linear RGB8 | Red decodes as `R / 127.5 - 1` for signed lateral direction. Green is stiffness and blue is roughness. |
| Branch `traits.png` | Linear RGB8 | Roughness, added moss coverage and added lichen coverage. |
| Leaf `traits.png` | Linear RGB8 | Roughness, bend response and a transmission estimate. |

Each folder has a seed in `recipe.csv` and coverage statistics in `stats.csv`. The [source scans](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Kit/README.md) are CC0. The displacement inputs remain 16-bit. Colour and roughness inputs use the high byte where the publisher supplied 16 bits. See [rights and research credits](#rights-and-acknowledgements) before reuse.

### What to try on the phone

Use one planted paw, a single solid fork and a leaf that crosses a sunlit edge. Change one thing per pass. Inspect contact shadows, moving fibres, leaf shimmer and the opening through the wood. Keep the best source masters. Measure live texture memory, motion response, frame timing and heat at 60 fps before testing faster modes. The [phone plan](#12-development-plan) keeps visual quality and device performance separate from offline asset size.

---

## One oak from the squirrel’s viewpoint

**24 December 2026.** The Linux CPU worker finished two 4,020 × 8,740 stills using the [seven recorded paths](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/Format.md). Open either preview to inspect the bark and paws. Look at the lower edge of the branch on the right in the second view. A hard lip is visible where it meets the trunk. It comes from this renderer, which leaves out the blend at the join. [The game does not show it](#the-hard-lip-is-not-in-the-game).

| Clear approach · sample 297 | Near a scrape · sample 1872 |
| --- | --- |
| [![The climbing line between two branches, with one paw on moss.](https://raw.githubusercontent.com/magrathean-uk/Nutty/main/Materials/AIRR-05/CPU-2026-12-24/Oak-297.jpg)](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Oak-297.jpg) | [![The approaching right branch casts a narrow shadow across the bark.](https://raw.githubusercontent.com/magrathean-uk/Nutty/main/Materials/AIRR-05/CPU-2026-12-24/Oak-1872.jpg)](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Oak-1872.jpg) |

Each image combines [40 verified bands](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Tables/Still-bands.csv) at 64 samples per pixel. Sample 297 retains the seven bands from the earlier run. The assembled lossless images match the original RGB bytes. The previews above are 1,206 × 2,622. The [source register](#13-source-assets-for-the-one-tree-proof) covers the visual assets.

These are offline renders from the [recorded game geometry](https://github.com/magrathean-uk/Nutty/tree/37ef23dfce46edda3aff32fcdd135b4f1eaab5f8/Game). They establish no iPhone frame rate. The renderer reads the nearest texture pixel without filtering and has no moss plants, so the bark near the paws looks blockier than it does in the game. Do not use these pictures as a target for its look. The app and controls remain unchanged.

### Watch the approach

Both speeds show all 96 samples in each run. The first version plays 0.8 seconds at 120 frames per second. The second plays the same sequence over 3.2 seconds at 30 frames per second. Each silent preview uses the [original frame order](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Tables/Motion.csv) without interpolation.

| Path | Real time | Quarter speed | What to watch |
| --- | --- | --- | --- |
| Clear | [Play](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Motion/clean-120.mp4) | [Inspect](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Motion/clean-30.mp4) | The paws pass through the opening between the branches. |
| Scrape | [Play](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Motion/graze-120.mp4) | [Inspect](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Motion/graze-30.mp4) | The right branch catches the runner before the climb continues. |
| Impact | [Play](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Motion/impact-120.mp4) | [Inspect](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Motion/impact-30.mp4) | The branch fills the view. The final 48 samples hold simulation tick 328. |

Each source frame measures 1,206 × 2,622 at 24 samples per pixel. The MP4s measure 804 × 1,748. Playback speed describes the files. The game has no new performance measurement from this run.

### Compare the same fork across seven paths

These [twelve views](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Tables/Still-views.csv) were rendered separately at 1,206 × 2,622 with 32 samples per pixel. The links open half-size previews. Numbers refer to samples in the shared input packet.

| Path | Views in time order |
| --- | --- |
| Clear | [244](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Views/native-244.jpg) · [297](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Views/native-297.jpg) · [318](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Views/native-318.jpg) · [330](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Views/native-330.jpg) |
| Scrape | [1844](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Views/native-1844.jpg) · [1872](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Views/native-1872.jpg) |
| Impact | [3408](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Views/native-3408.jpg) · [3443](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Views/native-3443.jpg) |
| Turn 215 | [Original 4744](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Views/native-4744.jpg) · [50 ms earlier 6119](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Views/native-6119.jpg) |
| Turn 4383 | [Original 7689](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Views/native-7689.jpg) · [100 ms earlier 9251](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Views/native-9251.jpg) |

**Wrist detail at sample 297.** Compare [the original geometry](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Views/base-297.jpg), [74,769 added hairs](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Views/native-297.jpg), [a lighter coat](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Views/pale-297.jpg) and [a different texture mapping](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Views/chart-297.jpg). Across 104 neighbouring pairs at the wrist seam, remapping reduced the [mean absolute red reflectance change](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Tables/Wrist.csv) from 0.0942 to 0.0322. The depth, normals, motion and material buffers stayed byte-identical. The rendered hairs are separate from the [dynamics experiment](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Tables/dense.csv). All [six refinement comparisons](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Tables/refinement.csv) failed, so the run gives no reliable guide count for moving fur.

### What the tests found

**Steering still needs player control.** The second [steering test](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Tables/Steering.csv) paired 512 policies on each of 4,096 new layouts. The same 899,979 baseline finishes recur across the five comparisons. Shifting the final release 75 mm later gained 3,130 finishes overall but turned 2,724 previous finishes into impacts. These shifts measure climb distance. The [40 Swift replays](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Tables/Swift-control.csv) cover the earlier group of layouts only.

| Release on the final approach | Rescued runs | New losses | Net finishes gained |
| --- | ---: | ---: | ---: |
| 75 mm earlier | 2,847 | 8,209 | −5,362 |
| 37.5 mm earlier | 1,392 | 3,784 | −2,392 |
| Unchanged | 0 | 0 | 0 |
| 37.5 mm later | 3,159 | 1,370 | +1,789 |
| 75 mm later | 5,854 | 2,724 | +3,130 |

| Check | Evidence and limits |
| --- | --- |
| Camera | [Projection](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Tables/geometry.csv) covered 9,372 poses. The [original geometry](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Tables/grid.csv) matched all 243,252 eligible Metal samples within tolerance. [Added hairs](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Tables/Native-views.csv) changed 2,271 material IDs and brought 24 existing hair hits closer. |
| Visibility | Of [2,121,728 probes](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Tables/sight.csv), [71 missed the target](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Tables/misses.csv). The follow-up found no nearer surface for those rays. |
| Bark shadows | The [nine sections](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Tables/Light-checks.csv) use a 32 mm search. Section zero overlaps sections two and three. The [320 mm comparison](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Tables/Light-errors.csv) covers four patches per section. It changed the horizon on 125,457 of 2,359,296 patch rays. A [separate check](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Tables/light-independent.csv) matched 1,600 packed bytes. |
| Branches and leaves | [Finer branch meshes](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Tables/Branch-meshes.csv) increased the branch triangle count from 8,159,248 to 18,295,300. All 72 tips stayed fixed. The six-view comparisons identify similar [branches](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Tables/branches.csv) and [leaves](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Tables/blades.csv). |
| Woodland library | The [file comparison](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Tables/Woodland-files.csv) covers 396 maps at 8,192 × 8,192 and 864 supporting files. Of all 1,260 files, 541 matched the previous Mac bytes and 529 matched the GH200 bytes. See the decoded pixel comparison below. |
| Weather and sound | The worker measured [canopy exposure](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Tables/exposure.csv), simulated [8,760 hours at 12 sites](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Tables/season.csv) and checked [541 events across four sound presets](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Tables/audio.csv). These synthetic tests establish timing and water balance. Listening and device tests remain open. |

### How closely the 8K maps match

The worker compared [all 396 maps](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Tables/master-comparison.csv) with the original [Woodland 04](#woodland-04--paws-branches-and-leaves) GPU outputs after decoding both sets. Every pair had at least one pixel difference. Across the full set, **99.9955% of pixels matched exactly**. The [totals](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Tables/Map-totals.csv) show 1,202,225 differences in 26,575,110,144 pixels.

The [breakdown by layer](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/Tables/by-layer.csv) shows that no 8-bit channel changed by more than one level. The largest difference was 28 levels in the 16-bit height map for branch 006. No pixel crossed the leaf outline threshold of 96. These checks measure agreement between two runs. They do not establish visual quality on a phone.

The [checksums](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/CPU-2026-12-24/SHA256SUMS) cover the public media and tables. The full buffers, source-resolution maps and audio stay in the private working archive. The [proposed AIRR study](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-05/Day-plan.md) remains separate.

---

## Nutty · how to play, build and check it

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

[Mac build notes](https://github.com/magrathean-uk/Nutty/blob/main/Builds/README.md) · [Open the Xcode project](https://github.com/magrathean-uk/Nutty/tree/main/Game/Nutty.xcodeproj) · [Test results](#development-checkpoint)

[Watch the endless climb](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Previews/Endless.mp4) · [Watch the breeze and climb](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Previews/Breeze-and-climb.mp4) · [Compare all four main forks](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Four-branches.jpg) · [Circle left](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Previews/Turn-Left.mp4) · [Circle right](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Previews/Turn-Right.mp4)

Leave the squirrel still at Start to see the wood and foliage move. Pause holds the wind. Reduce Motion stops the wind and collision impulse. Steering still turns the view and changes which parts of the crown are visible.

### Controls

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

**Tilt.** Keep the phone in portrait. There is nothing to hold still for. Straight ahead is the way you held the phone for most of the last second, so the jolt of your thumb does not count. While the camera moves in from the start screen, and during the 3, 2, 1 after a pause, the game goes on looking and takes the hold it finds at the end. A quick retry keeps the last one, because your hands are often still in a lean. Return to that hold after a turn to brake. The dead zone is 2° and full steering is 15°. Each 120 Hz simulation tick takes the last gravity sample actually available by that tick. Nothing about the sensor pauses play. When readings come late, the last lean holds for a quarter of a second and then fades to straight on until the next one comes. Near flat, the sideways part of gravity steers in place of the angle. After a second without any reading, a finger may steer as well. Only leaving the app, a controller that comes or goes, and the pause button pause a climb. Otherwise touch cannot take over a tilt run when a thumb brushes the screen, and swipes from the edge belong to the game first. The [steering sweep](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Steering/README.md) explains the extra metre at the last turn.

**Control timing.** Each turn, release or remote pulse first applies at a physics step that can see it. If two steps are due in one draw, a late key press only affects the second. An analogue stick enters the queue at the time it is read. A held stick overrides a remote pulse on Apple TV. [Compare the same turns across draw rates](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Hand/README.md).

**How the view moves.** On Mac, the [pose clock](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/PoseTiming.swift) uses the display link’s predicted presentation time to reduce changes in apparent speed when a draw starts early or late. It can move the picture by at most 1.875 ms. It stays between the two most recent physics states and leaves steering, contacts and sounds on the same ticks. It cannot fill a missed display slot. The iPhone and Apple TV use the unadjusted fraction.

**Frame counter.** Switch it on in Options to see the recent presentation rate on hardware. The distance counter updates when a new tenth of a metre is visible. The 120 Hz switch appears there on supported displays. The default request is 60 Hz. A 120 Hz request needs a fast display and enough rendering time.

### Build and runtime

The Xcode project includes the resources. There is no asset download, service login or remote rendering during play. Choose the Nutty scheme for portrait iPhone, NuttyMac for Mac or NuttyTV for Apple TV. Device installation needs a local development team and provisioning. The archived Mac build has an ad hoc signature for local testing. Build the current source for the renderer comparison.

This checkout has been built with Xcode 27.3 (27C47), Swift 6.4.4 in Swift 6 language mode with complete concurrency checking, SwiftUI, MetalKit, Metal Shading Language, Core Motion, Game Controller and AVAudioEngine. The minimum targets are iOS 17, macOS 14 and tvOS 17. XcodeGen 2.49.1 regenerates the project from `project.yml` when the file list changes.

Metal 4 runs at native resolution on supported single-sample devices from iOS 26, macOS 26 or tvOS 27.2. The project builds a second shader library for MSL 4.1 on OS 27 or later. Simulators, older devices and MSAA tests use the original Metal queue.

For the [graphics comparison](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Metal4/README.md), set `NUTTY_METAL=legacy` for the original queue and shader library or `NUTTY_METAL=4` to require the new queue. MetalFX Spatial is off by default. Set `NUTTY_METALFX=1` to request it at 85% width and height, or `NUTTY_METALFX=adaptive` to test automatic switching under GPU pressure. Check the recorded scaled frame count. Both options can stay native if the scaler is unavailable.

Mac uses a [Metal display link](https://developer.apple.com/documentation/quartzcore/cametaldisplaylinkdelegate/metaldisplaylink%28_%3Aneedsupdate%3A%29) and presents the supplied drawable after commit with Metal 4. The original queue asks the command buffer to present it once the frame is scheduled. The game [requests a one-frame latency](https://developer.apple.com/documentation/quartzcore/cametaldisplaylink/preferredframelatency). Window composition can add time. Mobile platforms retain MetalKit scheduling pending device evidence. The simulator uses a fallback without presentation callbacks.

### Reproduce the checks

Run `Tools/check-bundle.sh /path/to/current/Nutty.app` with one or more freshly built apps to check both shader libraries and compare the final files with [the source assets](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Wind/resources.sha256). The [cross-platform readback](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Wind/README.md) also checks every mip level of the translucent leaves.

Run from this directory. The render tools need Apple silicon with Metal, the Xcode toolchain and a writable output folder. The full checks use Python 3.15.3. The offline C++ tools now use C++23. Use a fresh folder for each comparison.

| Command | Result |
| --- | --- |
| `GRAPHICS_FRAMES=300 Tools/graphics-check.sh /tmp/nutty-graphics` | Compare GPU and CPU times for identical poses, check concurrent draws and resizing, and save three PNGs. Requires macOS 27, Metal 4 and MetalFX Spatial support. |
| `Tools/test.sh` | Rules of the endless climb, model players at full speed, the strides of the bound, 10,000 grown trees, the path of the leap, motion delivery, control replays, recovery windows, audit logic, contact math, paw placement on Metal, material agreement, moss root placement, sound and bypass searches. |
| `PART=growth Tools/test.sh` | One part of it by itself: `motion`, `growth` (how the wood grows and whether it is fair), `trees` or `sound`. [Pull requests](https://github.com/magrathean-uk/Nutty/blob/main/.github/workflows/checks.yml) run the four side by side. |
| `Tools/jump.sh [ascent\|forest\|flight\|bend]` | A small size of the checks that the two landings and the camera behind the squirrel need, each about a minute. `JUMP_WOODS` and `JUMP_TREES` ask for more. |
| `Tools/inspect.sh /tmp/nutty-sky --forest` | Test the world-space sky in both turn directions, after a full turn, 10 m higher and with the camera still. For landscape set `FRAME_WIDTH=1024 FRAME_HEIGHT=576`. |
| `FOREST_SECONDS=1200 FOREST_RATE=60 Tools/inspect.sh /tmp/nutty-breeze --forest` | Measure serial offscreen rendering at 1,206 × 2,622. Set `NUTTY_METAL=4` or `NUTTY_METAL=legacy` to compare queues. Keep MetalFX off. The log names the actual renderer and shader library. Check the 120 Hz route and every draw with `python3 -B Tools/verify-forest.py /tmp/nutty-breeze/pace.csv --hz 60 --seconds 1200`. Use a new folder for a different rate. |
| `FOREST_PACKAGE="/path/to/current/Nutty.app" FRAME_WIDTH=1206 FRAME_HEIGHT=2622 Tools/inspect.sh /tmp/nutty-pair --forest` | Compare 97 sky and full-scene draws against the actual Mac package. With a positive `FOREST_SECONDS` this loads its resources for timing instead. |
| `LEADER_VIEWS=1 SAMPLE_COUNT=8 Tools/inspect.sh /tmp/nutty-forks` | Compare all four front limbs from 2.45 m and 1.08 m below their bases, at the same relative angle. |
| `OFFLINE_VIEWS=1 FRAME_WIDTH=1206 FRAME_HEIGHT=2622 Tools/inspect.sh /tmp/nutty-offline` | The game at the three poses of the [offline stills](#one-oak-from-the-squirrels-viewpoint) where a hard lip shows at the branch. The game has none. |
| `Tools/inspect.sh /tmp/nutty-poses` | Six poses from the actual simulation. Set `SAMPLE_COUNT=726` to add 720 offscreen GPU timings. |
| `FRAME_WIDTH=4608 FRAME_HEIGHT=8192 SAMPLE_COUNT=6 Tools/inspect.sh /tmp/nutty-8k` | Six 8K portrait stills from the start to the crown. |
| `CONTACT_VIEWS=1 SAMPLE_COUNT=11 Tools/inspect.sh /tmp/nutty-brace` | The final frames of an impact, recoil and a close graze. |
| `CHECK_ARMS=1 ARM_BATCHES=8 Tools/inspect.sh /tmp/nutty-arms --grips` | Extend the [whole-arm clearance checks](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Grips/README.md) over 76,800 additional inputs. Set `ARM_STREAM` to 8, 16 or 24 for another batch. |
| `MOTION_FRAMES=64 MOTION_HZ=120 Tools/inspect.sh /tmp/nutty-motion --motion` | Compare changes at consecutive 120 Hz ticks against a 16-sample reference. Use 60 to inspect every other tick. [Results of the earlier bark study](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Relief/README.md). |
| `AUDIO_PROOF_PACED=0 Tools/test.sh` | Stress the [AVAudioEngine check](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Audio/README.md) in accelerated offline time. The default suite paces the graph against the wall clock. In accelerated runs the offline renderer can outrun the asynchronous sound queue. |
| `AUDIO_PROOF_PACED=skip Tools/test.sh` | The suite without that engine check. [Pull requests](https://github.com/magrathean-uk/Nutty/blob/main/.github/workflows/checks.yml) run it this way on a hosted Mac, build the three apps and check their bundles. |
| `Tools/inspect.sh /tmp/nutty-coverage --visibility` | Compare culled and complete draws pixel by pixel. Measure how much connected branch geometry survives depth testing and the HUD exclusion. |
| `CHECK_ROUTES=1 CHECK_PAIRS=0 Tools/inspect.sh /tmp/nutty-lines --visibility` | Replay 68 reachable entries. Compare real colour and depth-tested shape during the last 1.1 s of each threatening approach. |
| `LOOPS=5 STEP=3 Tools/inspect.sh /tmp/nutty-cost --cost` | Offscreen timing for the shadow and colour stages on GPUs with Metal timestamp counters. Stages can overlap. |
| `Tools/inspect.sh /tmp/nutty-materials --study` | Keep camera and output fixed while comparing 2K and 4K detail, then edge sampling. The reference is rendered at four times each output dimension. Requires Homebrew libpng and about 650 MB of scratch space. |
| `Tools/film.sh /tmp/nutty-run` | Successful run with stereo, via FFmpeg with libx264. Choose `REPLAY_IMPACT=1` for an impact, `REPLAY_GRAZE=1` for a scrape or `REPLAY_BREEZE=1` to start with four seconds of wind. |
| `Tools/turns.sh /tmp/nutty-turns` | Record synthetic phone tilt through a complete left turn and a complete right turn, verify the 1,500 steps of each route and export both films. |
| `Tools/panel.sh /tmp/nutty-panel` | Exercise the [Mac interface](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Controls2/README.md), change rate, pause, hit, retry and reach the crown by drag. Inject synthetic gravity into the callback path, break the stream and change the neutral. Replay all three recordings. |
| `TREES=1 Tools/panel.sh /tmp/nutty-endless --endless` | Play the endless climb by script in the Mac interface, from the start screen over a leap and to the last heart, then retry. Fails if a frame waits for a tree. `SHOTS=1` saves a picture every 0.35 s. |
| `REPLAY_ENDLESS=7 REPLAY_TREES=3 Tools/film.sh /tmp/nutty-endless-film` | An endless run with this seed over three trees, with sound. Add `REPLAY_START=1` to begin on the start screen and `REPLAY_BOTH=1` to see every second tree from behind. |
| `LEAP_VIEWS=1 Tools/inspect.sh /tmp/nutty-leap` | Stills through one leap. `FIND_VIEWS=1` shows the finds, a breaking branch and the pieces, and `WOOD_VIEWS=1` twelve stills from four trees, from morning through a night to dawn. `MENU_VIEWS=1` shows the start screen and the way into the climb. `GAIT_VIEWS=1` shows one bound in twelve steps at 2, 3 and 5 m/s, through its eyes and from behind. Add `VIEW_BEHIND=1` to any of them for the view from behind. |
| `Tools/squirrel-bake.sh` | Sculpt the squirrel and grow its hair into `Assets/Squirrel.bin`. |
| `SQUIRREL_VIEWS=idle Tools/inspect.sh OUT` | Close-ups of the waiting squirrel. `turn` goes round it, `play` shows it from behind. |
| `Tools/icons.sh --icons` | Resize the [owner's picture](https://github.com/magrathean-uk/Nutty/blob/main/Concepts/Squirrel.png) into the icons of all three apps. Without the option it also renders the top shelf of the Apple TV. |
| `Tools/tour.sh /tmp/nutty-tour` | Pictures of every screen from a temporary iPhone simulator, which is deleted afterwards. `DEVICE`, `TEXT` and `FRESH` choose the phone, the text size and a first day. |
| `Tools/panel.sh /tmp/nutty-keys --keys` | Tab to a button and press it with Space, then check that Space still starts and pauses a climb. Needs Keyboard navigation switched on in System Settings. The hosted checks do that on their own Mac. |
| `KEYBOARD_TEST=1 Tools/window.sh` | Exercise Space, arrows, Escape, Return and A in the test window. Input events stay in that process. |
| `FRAME_CSV=/tmp/nutty-60.csv Tools/window.sh` | A separate Metal window with scripted steering. It omits the SwiftUI overlay. `Tools/timing.py` reads the per-climb files for comparison with earlier tests. |

The Nutty scheme has an iOS simulator test for start, pause, resume, impact and retry. It attaches screenshots to the result. The NuttyTV scheme checks that Menu pauses, resumes and leaves the app at the right times. Exclude simulator timings. For a physical test follow the [development plan](#12-development-plan).

The [offscreen timing study](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Wind/README.md) includes independent route verification. For per-pass distributions run the following on a validated trace.

```sh
out=$(mktemp -d)
xcrun swiftc -O -swift-version 6 -parse-as-library -j 1 Sources/{World,Climb,SampleRun}.swift Tools/ForestPasses.swift -o "$out/passes"
gzip -cd ../Captures/Measurements/Wind/Pace60/pace.csv.gz | "$out/passes" > "$out/passes.csv"
```

### Record a steering attempt

Recording is off by default. To collect one play session locally, set `NUTTY_RECORD=1` in the launch environment. Each finished or failed run writes a separate CSV in `Nutty-Steering` under the app's Documents folder on iOS or its Caches folder on Mac and tvOS. On Mac, `NUTTY_RECORD_DIR` selects a different absolute output folder. Remove the launch setting to end collection.

Rows contain relative times, the selected input, sample and delivery times when using tilt, the demand consumed at each tick, the resulting path and contact events. Pauses separate segments. Raw sensor axes and device identifiers stay out of the file. The exporter validates every tick against the current simulation before making a film. It omits pauses. Recordings from an older layout can fail validation. A recording of the endless climb begins with its seed. The seed and the demands are enough to repeat the whole run, and the exporter checks every tick of it in the same way.

```sh
out=$(mktemp -d)
NUTTY_RECORD=1 NUTTY_RECORD_DIR="$out/inputs" KEYBOARD_TEST=1 Tools/window.sh
REPLAY_CSV="$(find "$out/inputs" -type f -name '*.csv' -print -quit)" Tools/film.sh "$out/movie"
```

### Measure the whole app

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

Use `Tools/check-mixed.sh "$out"/run/Nutty-audit-*` on the mixed run. The tool checks presentation times and the view clock. It replays all three routes, checks the height for each submitted frame and measures when a displayed pose first reaches each scripted turn, grip and impact. The clock starts at the simulated step deadline. It accepts raw CSV or compressed data in a [saved run](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/ClockBase/README.md). It compares the regenerated reports with any preserved copies. Its exit status checks whether the evidence is consistent. Read `targets.txt` or its printed first line for the timing verdict. Earlier logs with only one clock can only model what a correction would have done.

For a device audit use the equivalent Xcode launch settings `AUDIT_SECONDS=1200` and `AUDIT_HZ=60`. Results go into a dated subfolder of Documents, or Caches on tvOS. Keep unmuted physical play and external latency measurements separate from the repeatable scripted workload. A frame audit disables input recording.

### Where the picture and sound come from

The [nine 8K panel sets](#nine-sections-of-a-climbing-oak) supply colour, relief and growth. The game packs colour, occlusion and roughness into Bark and tangent normals with height and growth into Grain. Each whole-trunk atlas is 2,048 × 8,192. A separate 4,096-square scan supplies nearby fissures. [Only visible strips of the oak](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Strips/README.md) need colour draws. The renderer displaces the trunk and seats the claw tips against the actual triangular surface. The 2,048-square moss atlas uses nine cutouts with fixed roots. Fronds bend at paw contact. Green Sanctuary supplies the distant canopy. Projecting it onto a 36 m sphere gives the player a changing view on the way up. Clouds drift separately. The sun keeps a fixed world direction. Twelve branch profiles support 23,907 leaves drawn from 14 scans. A travelling bend moves twigs together and each blade flutters on its own stem. Sixteen phases of shade follow the geometry across the trunk and paws. The close shadow projection follows the climb in whole pixels. [See the light and grip checks](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Grips/README.md). Nearby wood, leaves, fur and claws are separate geometry. The concept image stays outside the game.

In the endless climb both air layers grow with the pace, the forest bed gives way a little, and in a bound the hind feet are heard softly after the hands. The mixer adds the finds, the slip, the breaking branch and the rush of the leap, all made from the same recordings. Rain is built from single drops, so that a heavier shower has more of them before it gets louder. Towards night the birds are filtered out of the forest and a quiet bed of wind, far twigs and crickets takes their place. These come from [WoodlandAudio.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/WoodlandAudio.swift) and nobody has listened to them on a phone.

The live mixer uses four recorded wood hits, a crack, brush-on-wood friction and a stereo forest bed. It adds air rush and short claw sounds. Each side cycles through different grips, with the growth at the actual landing changing their tone. A glancing contact scrapes on the struck side. A square collision triggers a directional crack and a lower thump. Air rises on the side that passes closest to a branch. The same breeze driving the branch tips varies the forest bed and the two air layers. Each contact gets its own playback level from its first sample. [Mixer results](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Audio/README.md). The forest and both air loops restart at sample offsets based on elapsed time. The source recordings stand in for squirrel contacts. The [asset register](#13-source-assets-for-the-one-tree-proof) records original files and credits.

The [full run](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Previews/Full-climb.mp4), [graze and recovery](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Previews/Close-pass.mp4) and [impact](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Previews/First-impact.mp4) use the 3D renderer and the same contact logic. Offline export uses repeatable sound choices, leaves out the interface and holds the final pose for the sound tail. Its frame rate is set during export. The [8K approach](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Inventory/README.md) uses a smaller first turn to keep the bough above the paws.

For a Mac sampling comparison set `NUTTY_SAMPLES=2` or `NUTTY_SAMPLES=4` in the launch environment. The usual build uses a single sample. Sample count changes coverage along silhouettes. It does not change the number of simulation steps.

To rebake from the full source library use `Tools/prepare-assets.sh` with Xcode's Metal tools, Homebrew libpng, Clang, ImageMagick and FFmpeg. This replaces derived resources. The app opens without the library.

---

## Development checkpoint

### 25 December 2026, evening · what the owner found on the phone

The owner played the build of 14:20 on hard and from behind, on an iPhone 17 Pro Max, and gave a list. Everything on it is built.

| What was wrong or asked for | What there is now | Where |
| --- | --- | --- |
| 25 to 45 pictures a second | The wood is drawn at 1.9 million points and brought to the size of the screen by the lens. A dry day has pixels of its own. Leaves, needles and the ring are chosen in clusters by the graphics chip. A phone that is late gives up one thing after another, from what the eye misses least. | [Lens.h](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Lens.h), [Kinds.h](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Kinds.h), [Clusters.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Clusters.swift), [Thrift.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Thrift.swift) |
| No numbers from the phone | A recorder in builds made with `NUTTY_DIAGNOSTICS=YES`: every picture's times by stage, every second's state, all events, films of what looked wrong. | [Recorder.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Recorder.swift), [phone-read.sh](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/phone-read.sh), [phone-draw.sh](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/phone-draw.sh) |
| Hard was easy | Rows closer together, walls of two limbs, less warning, two hearts, more slip and stronger gusts. | `Tempo` and `Drive` in [World.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/World.swift), [Forest.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Forest.swift) |
| Finds hard to see | Larger, with a glow of their own that falls on the bark. | [FindModels.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/FindModels.swift), [Finds.h](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Finds.h) |
| A fireball | A burning clot of resin, very rare. The squirrel burns, limbs burst, fire lights the wood, the coat is singed and grows back. Sound for each part of it. | [Fire.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Fire.swift), [Fire.h](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Fire.h), [Singe.h](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Singe.h), [Embers.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Embers.swift) |
| Trees cut with a knife | Rims: the outline of trunk and limbs has the relief of its bark, on the start screen too. | [Rim.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Rim.swift), [Rim.h](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Rim.h) |
| Glitches in Options | One oak for the start screen at every pace. | [Session.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Session.swift) |
| Footmarks in snow | Each paw presses its own, with snow pushed to the side. | [Snow.h](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Snow.h) |

Also new: two trees to choose from in a leap, wet moss with three sorts of shoots, clear ice with cracks, single wet leaves, the sounds of the whole year.

| Measured on the phone | GPU, median | 95% | shown |
| --- | --- | --- | --- |
| Build of 14:20, two samples | 22.5 ms | | 44.6 pictures a second |
| Build of 15:30, four samples | 14.0 ms | 18.5 ms | 58.6 pictures a second, 102 of 3,342 late |

| Measured on an M3 Pro at 1.55 million points, four samples | median | 95% |
| --- | --- | --- |
| Through its eyes | 4.73 ms | 5.13 ms |
| From behind, and while it burns | 5.36 and 6.46 ms | 5.72 and 7.19 ms |
| Leap, through its eyes and from behind | 4.50 and 4.15 ms | 5.12 and 5.53 ms |
| Start screen | 4.32 ms | 4.36 ms |

The rules were proved again for all three paces on a machine with 32 cores: 284,112 checks of the climb, every forest, and 75 million of the weather. On hard a model of the owner lasts 87 s at the median.

**Not known.** How the newest build runs on the phone, and how the fire sounds to somebody who listens.

### 25 December 2026, day · a whole year in one wood

The owner set the goal: build everything in the plans, real life first. Some thirty parts were made side by side, each in files of its own, and joined one after another.

| What a player meets now | Where |
| --- | --- |
| Nothing appears in sight. The next tree stands there from the start, the wood round about does not change in a leap, trees are grown two ahead. | [RunLog.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/RunLog.swift), [pops.sh](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/pops.sh), [hitch.sh](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/hitch.sh) |
| Five kinds of tree: oak, Scots pine, silver birch, cherry, beech. Nine sorts of bark, lichens, hollows, rain tracks. Trees of a kind stand together. | `TreeKind` in [World.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/World.swift), [Pine.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Pine.swift), [Birch.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Birch.swift), [Cherry.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Cherry.swift), [RindModel.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/RindModel.swift) |
| No trunk is straight. The wood bends in the shaders. The rules, the hands and the shade of the crown live on a straight trunk. | [TrunkLine.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/TrunkLine.swift), [TrunkFrame.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/TrunkFrame.swift) |
| The trees round about are grown from trunk to twig, with every leaf on its stalk and a gap of sky between crowns. | [RingWood.cpp](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/RingWood.cpp), [FarWoodModel.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/FarWoodModel.swift) |
| A sky worked out from the air, path-traced clouds that drift and glow at dusk, a moon with its face. | [Sky.h](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Sky.h), [SkyModel.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/SkyModel.swift) |
| A sun that moves. Light under the crown is drawn as the sun sees it, in layers that sway. Rays trace the light of a tree while it is made, and the shade under the animal live. | [Dapple.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Dapple.swift), [Daylight.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Daylight.swift), [Tracing.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Tracing.swift) |
| A camera behind the scene: sun rays, soft glow, slow exposure, bright and dark held in one picture, HDR on a screen that has it. | [Lens.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Lens.swift), [Lens.h](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Lens.h) |
| A year: spring buds, summer, autumn, snow, ice, fog and thaw, 450 m to a season. Wet bark, ice, moss, wet leaves and drifts let claws slide a little, gusts push. No heart is ever lost to them, and Options turns it off. | [Season.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Season.swift), [Winter.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Winter.swift), [Ascent.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Ascent.swift) |
| A robin, a bumblebee, a second squirrel, a pine marten at dusk, each with its sound. | [Visitor.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Visitor.swift), [Robin.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Robin.swift), [Bee.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Bee.swift), [Voices.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Voices.swift) |
| A leaner squirrel with a back of one piece, a bound that gathers and stretches, a leap in one long line. | [Squirrel.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Squirrel.swift), [Flight.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Flight.swift) |
| Three paces, practice of a missed branch, what ended the run, 32 goals, records, eight coats. | [Options.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Options.swift), [Goals.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Goals.swift), [Records.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Records.swift), [Coats.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Coats.swift) |

| Measured on an M3 Pro at 1,206 × 2,622, four samples | median | 95% | that morning, median |
| --- | --- | --- | --- |
| Through its eyes | 6.91 ms | 7.33 ms | 3.35 ms |
| From behind | 7.60 ms | 8.00 ms | 3.91 ms |
| Leap, through its eyes and from behind | 5.27 and 5.51 ms | 7.10 and 7.46 ms | 2.33 and 2.63 ms |
| Start screen | 5.22 ms | 5.25 ms | 3.13 ms |

The proof of the weather ran at all three paces on a machine with 32 cores: 960,000 climbs of the latest player that the rules allow, in the worst weather, without a heart lost.

**Not known.** Heat, frame rate and battery on a phone. The picture costs about twice what it did in the morning, and bringing that down is in hand.

### 25 December 2026, night · the wood and the squirrel made anew

Several people worked on the picture and the sound at once, each on files of their own, in up to four rounds, and the parts were joined after every round.

| Part | Where |
| --- | --- |
| Arms solved anew for every frame, hair and light in it, tail, leap | [ArmsModel.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/ArmsModel.swift), [Paws.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Paws.swift), [Squirrel.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Squirrel.swift), [Arms.h](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Arms.h), [Squirrel.h](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Squirrel.h), [Fur.h](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Fur.h), baked by [SquirrelBake.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/SquirrelBake.swift) |
| The trees round about, the floor, the sky | [FarWood.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/FarWood.swift), [FarWoodModel.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/FarWoodModel.swift), [FarWood.h](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/FarWood.h), [Sky.h](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Sky.h), baked by [farwood.py](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/farwood.py) in Blender |
| Bark, moss, limbs, characters of oak | [Bark.h](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Bark.h), [Moss.h](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Moss.h), [Oak.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Oak.swift), textures from [plates.sh](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/plates.sh), [cushion.sh](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/cushion.sh) and [detail.sh](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/detail.sh) |
| Leaves, and the light that falls through them | [Leaves.h](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Leaves.h), [Foliage.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Foliage.swift), [FoliageModel.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/FoliageModel.swift), [Dapple.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Dapple.swift) |
| Ivy, fungi, holes, ferns | [Life.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Life.swift), [LifeModel.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/LifeModel.swift), [Life.h](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Life.h) |
| Light, shade, air, exposure, finds, the camera behind | [Common.h](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Common.h), [Forest.metal](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Forest.metal), [Shade.h](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Shade.h), [BodyShade.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/BodyShade.swift), [ChaseView.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/ChaseView.swift), [Flight.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Flight.swift), [Finds.h](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Finds.h) |
| Four samples per pixel, two when the phone is hot or late | [Presentation.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Presentation.swift), [Metal4Drawing.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Metal4Drawing.swift) |
| The bound, wind, rain and the leap for the ear | [WoodlandAudio.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/WoodlandAudio.swift) |

| Measured on an M3 Pro at 1,206 × 2,622, four samples | median | 95% |
| --- | --- | --- |
| Through its eyes | 2.90 ms | 3.24 ms |
| From behind | 3.19 ms | 3.70 ms |
| Leap, through its eyes and from behind | 2.10 and 2.27 ms | 3.06 and 3.08 ms |
| Start screen | 2.79 ms | 2.83 ms |

`Tools/inspect.sh OUT --cost` gives these numbers, `COST_PARTS=1` with each part left out in turn. Textures take 127 MB and a tree about 110 MB.

**Not known.** Heat, frame rate and battery on a phone. Nobody has listened to the new sound. The camera and the leap were judged from stills and checks, not by playing.

### 25 December 2026, night · a fast run

| What changed | Where |
| --- | --- |
| The climb starts at 2.75 m/s and reaches 5 m/s after 56 m of fresh bark, 15 s into a clean run. A square hit costs 20 m of that ramp, made good in under five seconds. A boost reaches 6.25 m/s. The practice oak keeps its old pace and its exact results. | `Climb.Legs` in [Climb.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Climb.swift) |
| Rows, sight, trails, boosts and hearts are spaced for the pace at which they are met, and every stretch is proved for it, also against a player who holds a full turn and grazes his way through. | [Forest.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Forest.swift) |
| A tree is 175 to 195 m tall, so that a leap comes every 38 s as before. The tallest takes 156 MB on the GPU and 0.8 s to grow on an M3 Pro. | Forest.swift, `MossBeds` in [Oak.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Oak.swift) |
| Above 2 m/s the squirrel bounds: both hands, both hind feet, a short flight. The stride grows to 0.90 m, with 5.6 bounds a second at most. | `Climb.Steps`, `ViewPose` in [Renderer.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Renderer.swift), [Squirrel.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Squirrel.swift) |

| Check | Result |
| --- | --- |
| Model players, 200 woods each, alive after three minutes | weak 69% (49.5% before), middling 99% (99.5%), good 100% (100%) |
| Last useful turn after a row comes into view | never less than 1.15 s |
| Gait over 15 minutes of climbing | 3.16 million checks: a planted hand never slides, no hand enters wood |

Recordings of endless runs made before this no longer replay, and best heights from before are not comparable. Heat, frame rate and the feel of the steering are for the phone.

### 24 December 2026, late · nothing pauses a climb by itself

The owner met pauses in the middle of a climb, and asked for every text about tilt to go.

**Cause.** The rules allowed two. A gap of more than 0.1 s between two readings, or a reading that arrived more than 0.1 s late, counted as a lost sensor. Any hitch of the phone does that, and taking up a new tree is one. And a phone held within about 16° of flat counted as lying down. Which of them the owner met is not known, because nothing was recorded.

| What changed | Where |
| --- | --- |
| Late, missing or broken readings never stop a climb. The last lean holds for 0.25 s, fades over the next 0.25 s, and the next reading steers from the same neutral. | `MotionSteering` in [Tilt.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Tilt.swift) |
| Nearly flat, the sideways part of gravity steers. It meets the usual angle without a jump. A start works in any position, also before the sensor has said a word. | `lean` and `calibrate` in Tilt.swift |
| After a second of silence the sensor is asked again, and a finger may steer meanwhile. | `listen` and `acceptsDrag` in [Session.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Session.swift) |
| Swipes from the edge of the screen belong to the game first, so that a thumb does not pull down a panel, which pauses it. | [Nutty.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Nutty.swift) |
| No text about tilt on any screen. | Nutty.swift |

### 24 December 2026, night · start at once, and two buttons

The owner played the build on the phone. Everything worked. Two of the points raised are settled here: nobody should have to hold the phone still before a start, and the start screen should have nothing but Start and Options.

| What changed | Where |
| --- | --- |
| A tap on Start always starts. Neutral is the usual hold of the last second, so a jolt of the thumb or a lean that has just begun does not move it. | `usual` in [Tilt.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Tilt.swift) |
| On the way into the climb and during the count-in it goes on looking for the usual hold and steers nothing. | `settling` in Tilt.swift, `pauseBeforeClimb` in [Session.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Session.swift) |
| A quick retry keeps the last neutral. A phone that has rested in another position for most of a second gets a new one. | `calibrate` in Tilt.swift |
| Start climb and Options are the only buttons before a climb. The view, tilt or drag, 120 Hz and the frame counter are in Options. The practice oak is left to tests. | [Nutty.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Nutty.swift) |

| Check | Result |
| --- | --- |
| Starts by tilt with a restless hand | 480 made-up starts at 30, 60, 100 and 120 readings a second: a jolt, a tremor, a hand that swings to and fro, a short lean and back, a lean begun just before the tap, a phone still being raised. None had to wait. None steered once the phone was back in its usual hold. 20,000 random sets of readings, down to a single one, always gave a neutral among them. |
| Project suite on an M3 Pro | Passed. Three sound checks that run against the wall clock were late while other work held the Mac at a load above 100, and all 31,230 passed by themselves afterwards. |
| Mac interface by script | Start, pause, retry and drag, a tap before the sensor had woken, whose first word was an error, a broken motion stream, a new grip after a pause and three exact replays. |
| iPhone 17e simulator, iOS 27.2 | Start with two buttons, pause, resume, both views, impact and retry. The start button fits at the largest text size. |
| Release builds | iPhone, Mac and Apple TV, each with all 18 matching resources. |

**Not known yet.** How it feels in a hand. The checks use made-up movements of a phone.

### 24 December 2026, evening · a real squirrel

"This squirrels doesn't look like proper onez the game is so much more realistic. It must look proper real." The owner said so of the squirrel that was modelled after the icon. It is replaced on the start screen, in the view from behind and in the colours of the forepaws. The icon stays as it is.

| What changed | Where |
| --- | --- |
| Proportions of a grown red squirrel from [measurements and photographs](https://github.com/magrathean-uk/Nutty/blob/main/Concepts/README.md#the-living-squirrel). Trunk, arms and legs are one skin. | [SquirrelBake.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/SquirrelBake.swift), [SquirrelRig.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/SquirrelRig.swift) |
| 455,000 hairs, each with its own place, length, direction, width and two colours. They take the place of the fur in layers. | `Strand` in SquirrelRig.swift, `strandVertex` in [Forest.metal](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Forest.metal) |
| It stands in the light of the wood: sun through the leaves, soft light from above, shade against the trunk. The lamps of the first one are gone. | `squirrelLamps` in Forest.metal |
| Hairs stay about a pixel wide. In play and in small windows fewer and wider ones cover the same. | `draw` in [Squirrel.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Squirrel.swift) |
| A dark eye that mirrors sky and trees, a leather nose, whiskers, ear tufts and hooked claws. | `squirrelSkin` in Forest.metal |
| It clings as the photographs show: one hand high, haunch folded, tail hanging. In a climb the hind feet stay under the body. | [SquirrelWaiting.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/SquirrelWaiting.swift), `climbing` in Squirrel.swift |
| The trees behind it on the start screen are lost in the blur of the lens. | `scenePixel` in Forest.metal |

| Check | Result |
| --- | --- |
| Project suite on an M3 Pro | Passed. The sound engine's check against the wall clock was left to the hosted Mac. |
| Picture on the Mac's GPU, 1,206 × 2,622 | At p95 the start screen takes 5.69 ms, the climb 2.79 ms and the view from behind 3.67 ms. The start screen runs at 30 Hz. |
| Compared with photographs | Two critics found the first version of the new squirrel still a toy, mainly for its legs, its straw-like coat and its large eyes. All of that was redone, and compared again by the lead alone. |
| On the owner's iPhone | Not seen yet. |

**Known weak spots.** The skin stretches in long strides, and a dark fold can show for a moment at the hip from behind. The hair does not lie down where a branch or the bark presses on it. Chips before the A17 Pro and M3 draw every second hair or fewer.

### 24 December 2026, afternoon · tall trees, a floor and the squirrel

The owner played the endless climb on his iPhone. He found the trees too short and the leaps too many, and saw that the trees around had no ground in a leap. He also gave the app its icon and asked for that squirrel on the start screen.

| What changed | Where |
| --- | --- |
| A tree is sixty metres instead of seventeen: four proved stretches on top of each other. A leap comes every forty seconds. (Since 25 December a tree is 175 to 195 m, for the faster run.) | [Forest.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Forest.swift), `TrunkGrid` in [Oak.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Oak.swift) |
| A real forest floor. Every trunk stands on it, with roots at the first tree. In a leap the floor of the next tree takes over. | `crownRay` in [Forest.metal](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Forest.metal), `ForestFrame.floor` in [Renderer.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Renderer.swift) |
| The arm that lost its paw in the middle of a leap is whole. | `grid` in [Renderer.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Renderer.swift) |
| Hour and weather follow the metres climbed, one day in 240 m. | [Daylight.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Daylight.swift), [Weather.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Weather.swift) |
| The squirrel of the icon as a real-time character. It waits on the start screen, blinks, looks about, and climbs in the view from behind. | [Squirrel.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Squirrel.swift), [SquirrelRig.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/SquirrelRig.swift), [SquirrelWaiting.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/SquirrelWaiting.swift), baked by [SquirrelBake.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/SquirrelBake.swift) |
| Start swings the camera in behind it and into its head. A change of view waits for open bark. | [MenuView.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/MenuView.swift), `look` in [Session.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Session.swift) |
| The owner's picture as the icon of all three apps, and the start screen on the top shelf of the Apple TV. | [icons.sh](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/icons.sh) |

| Check | Result |
| --- | --- |
| Project suite on an M3 Pro | Passed. One check of the sound engine against the wall clock came late while other work loaded the Mac, and passed when it was run again. |
| Release builds | iPhone, Mac and Apple TV, each with all 18 matching resources. |
| Mac interface by script | Start screen, way into the climb, one leap, last heart and retry: 6,365 frames, none above 25 ms. The practice oak with three replays. |
| iPhone 17e simulator, iOS 27.2 | Start, pause, resume, both views, impact and retry. |
| Picture on the Mac's GPU, 1,206 × 2,622 | At p95 the start screen takes 3.27 ms, the climb 1.94 ms and the view from behind 2.24 ms. |
| Independent review | Five findings, all fixed. The worst one would have paused most climbs started by tilt from the new start screen. |

**Known weak spots.** A tree takes 95 MB, and three are in memory at a time. At the largest text size the words cover its face. Night and rain were only looked at from behind.

### 24 December 2026 · the endless climb

Everything in the [development plan](#the-order) from A1 to B3 is built. It was made in one day by several Claude sessions, played by scripts on a Mac and in the iPhone simulator, and installed on the owner's iPhone. [Rules and controls](#nutty--how-to-play-build-and-check-it).

| Part | Where it lives |
| --- | --- |
| Rules of the endless climb: hearts, finds, slip, leap | [Ascent.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Ascent.swift), on top of [Climb.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Climb.swift), which now takes its course as a value |
| Trees from a seed | [Forest.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Forest.swift). Each tree is drawn row by row and tried with the real climb before it is used. |
| Picture of the leap | [Flight.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Flight.swift) |
| Things on the bark, and the pieces of a broken branch | [FindModels.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/FindModels.swift) |
| Light through the day | [Daylight.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Daylight.swift) |
| Showers, wet bark, autumn trees, falling leaves | [Weather.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Weather.swift) |
| The whole squirrel and the camera behind it | [Squirrel.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Squirrel.swift), [ChaseView.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/ChaseView.swift) |
| Sounds of finds, slip, break, leap, rain and night | [WoodlandAudio.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/WoodlandAudio.swift) |
| Several trees in one scene | `OakModel` and `Placement` in [Renderer.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Renderer.swift). A tree takes about 50 ms and 25 MB to build, in the background. |
| Endless recordings and frame audits | [RunRecord.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/RunRecord.swift), [AuditDriver.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/AuditDriver.swift), [FrameCapture.swift](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/FrameCapture.swift) |

| Check | Result |
| --- | --- |
| Project suite on an M3 Pro, sound against the wall clock included | All passed. 1,039 course, 6,157 contact and 332 paw checks and 7,920 control replays as before. New: 246,065 rule checks with 1,000 leaps in one run, 10,000 grown trees, 363 checks of the leap and 31,230 sound checks. |
| Release builds | iPhone, Mac and Apple TV, each with all 17 matching resources. |
| Mac interface by script | Both climbs, pause, retry, drag, tilt and three replays. An endless run over four trees had one frame above 25 ms in 5,448, with other work on the Mac. |
| iPhone 17e simulator, iOS 27.2 | Start, pause, resume, both views, impact and retry. The start button fits at the largest text size. |
| Hosted Mac | The suite without its wall-clock check, the three builds, the Apple TV remote, the Mac keys and an endless run. |
| Picture on the Mac's GPU, 1,206 × 2,622 | 1.86 ms at p95 against 1.40 ms before, and 2.11 ms from behind. |
| Independent review | Eight findings, all fixed. |

**Known weak spots.** From behind, the squirrel moves well but its legs are plain and its coat is flat, so its eyes stay the default view. The fork still pinches where a limb leaves the trunk. Rain is easier to see on the bark than in the air. The glowing ember does not light the bark around it. The dappled shade on the bark still sways in the old rhythm, a little out of step with the new leaves. Nobody has listened to the new sounds, which were judged from levels and spectra.

### 24 December 2026 · the review is settled

The [code review of 23 December](https://github.com/magrathean-uk/Nutty/issues?q=is%3Aissue) found fourteen things. Each is fixed or has a place in the [development plan](#12-development-plan). The course, the picture and the physics are unchanged.

| Platform | What is different when you play |
| --- | --- |
| iPhone | 120 Hz is possible at last. The screen stays awake during a climb. A tilt retry tapped too early starts by itself once the phone is steady. A touch the system takes away no longer leaves the squirrel turning. Text follows the phone's text size. Opening or closing an iPhone Duo pauses the climb. |
| Mac | Space presses a button reached with Tab. The refresh rate follows the window to another display. Closing the window quits. The app needs Apple silicon and runs in the App Sandbox. |
| Apple TV | Back pauses, resumes and leaves as on other games. The text can be read from a sofa. A held stick beats a move command. The app has an icon. |
| All | The summit sound plays to its end. The choices on the start screen and a height reached before a pause are kept. |

| Check | Result |
| --- | --- |
| Project suite on an M3 Pro | All passed: 1,039 course, 6,157 contact, 26,009 sound and 332 paw checks, and 7,920 control replays with the same figures as before. |
| Release builds | iPhone, Mac and Apple TV, each with all 17 matching resources, the privacy manifest and the hand-written Info.plist keys. |
| Mac panel test | Buttons, drag, a tilt start tapped before the phone was steady, a broken motion stream and three exact replays. |
| iPhone simulator, iOS 27.2 | Start, pause, resume, impact and retry on the iPhone 17e. The start button fits at the largest text size. The iPhone Duo passed the same run on its outer display, before the last two small changes. Opening it during a climb was not tried. |
| Hosted Mac | The suite without its wall-clock check, the three builds, the Apple TV remote and the Mac buttons from the keyboard. |
| Older Metal queue | Three 50 s runs each way at 120 Hz on the built-in display, 18,000 slots per version. The old way of presenting missed 93, the new one 78. The runs varied from 12 to 53, so this shows no harm and no proven gain. |

[What only a phone or an Apple TV can show](#what-only-a-phone-can-show) is still open.

### 23 December 2026 · Swift 6 and Metal 4

The updated project builds in Swift 6 language mode with complete concurrency checks. The [Metal 4 comparison](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Metal4/README.md) covers native rendering and optional spatial upscaling. The minimum operating system versions and the 18 m course stay the same.

The iPhone 17 Pro simulator on iOS 27.2 passed cold start, a tap near the corner of the 44-point Pause control, a held pause, resume, a first-branch impact and retry. The inactive controls leave the iOS view hierarchy. The automated test checks that the hidden buttons disappear. The simulator showed the controller steering prompt.

The project checks passed again, including 1,039 simulation cases, 6,157 contact checks, 26,009 sound checks and 332 paw placement checks. The phone installation and the archived Mac app below still use the earlier build.

### Earlier wind build and phone installation

**23 December 2026, 06:59 GMT.** [Mac build notes](https://github.com/magrathean-uk/Nutty/blob/main/Builds/README.md) · [Controls and build instructions](#nutty--how-to-play-build-and-check-it) · [One-oak plan](#12-development-plan)

Press Space. Go left of the first fork, turn right, hold that line past the third and go left again for the fourth. Release the key to brake. Neutral steering ends at 3.36 m. The fixed finish is 18 m.

### What the archived build contains

- The [archived app](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Wind/README.md) uses `3b992c7`. Release builds for macOS, iOS, the iOS Simulator and tvOS matched all 17 input assets. All twelve levels of the leaf textures in each package matched in Mac readback. The local Mac signature, [ZIP checksum](https://github.com/magrathean-uk/Nutty/blob/main/Builds/checksums.sha256) and [hidden launch and exit](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Wind/launch.txt) passed. The comparison builds were unsigned. At 06:59 GMT a separately signed Release build with all 17 matching resources installed on the paired iPhone 17 Pro Max. The device confirmed Nutty 0.1 build 1. Later that day the owner tried it and found that [the run ends too soon, the wood looks flat and the leaves move together](#12-development-plan). Tilt latency and sustained performance on that phone remain unmeasured. Nothing was published.
- All 54 [AIRR maps](#nine-sections-of-a-climbing-oak) contribute to the nine two-metre sections. A separate 4K scan supplies close fissures. Six compressed textures allocated 64,651,264 bytes on Metal. The surface test sampled 589,824 cells. The sound and shader moss classifications agreed on all 564,354 cells outside the threshold margin. Final commercial clearance for the compute outputs remains open.
- The [visible oak](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Strips/README.md) uses shared strips of triangles and a closed UV join. Switching from full to reduced geometry retained all 1,113,235,560 pixels in the test sweep. [Fine cracks](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Relief/README.md) use the same level of detail for depth and colour. The [twelve boughs](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Four-branches.jpg) vary in reach, forks, sag and broken wood. The outer tips bend with 23,907 attached leaves from fourteen scans. Sixteen phases cast moving shade. The collision surfaces stay fixed. The [wind bounds](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Wind/clearance.txt) put the nearest moving leaf at least 31 mm outside the largest camera radius in the [full test](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Wind/full-suite.txt). A [projected crown](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Wind/sky.txt) responds to height and steering, with clouds moving above it. The daylight and dry grip remain fixed. Pause or Reduce Motion holds the wind still.
- The [sound graph](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Audio/README.md) varies the four claw contacts and the release with each landing. Moss damps the sound. Passing wood shifts the air to that side. The breeze shapes the forest and air levels. A graze scrapes, a collision cracks and thumps. The bed carries on at the elapsed sample after a restart. An [accelerated offline check](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Glide/accelerated.txt) could not match one fallback grip. The [current paced suite](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Wind/test.txt) passed 26,009 checks including all 398 event windows on recorded and fallback banks. The largest matched offset was 5 ms in software. These are wood and brush proxies. Small speakers and realism to a listener remain open.

### Control and contact evidence

| Check | Result |
| --- | --- |
| Steps and bypasses | 1,039 checks passed. The 12.5 s route and all 81 perturbations finished. No win in 4,001 constant controls. Five of 105,000 timed single turns won. These samples cannot rule out shortcuts. |
| [Steering sweep](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Steering/README.md) | Moving the last fork to 16 m and shifting two side branches left a choice of three tested exits in all 323 eligible steady entries. The shortest time to choose the best available path was 1.48 s. The model includes 100 ms of delay. Human reaction and comfort remain open. |
| [Earlier keys and replay](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Glide/Panel/keyboard.csv) | A test window received its own keyboard events, paused, resumed and reached 18 m. [Four recordings](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Glide/Panel/replay.txt) reproduced 4,828 steps and their contacts using keys, drag and synthetic tilt. |
| [Late turns](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Hand/README.md) | A turn arriving between two physics deadlines can no longer change the earlier step. Holding the arrivals fixed across draw schedules produced identical play over 7,920 trials and 8,295,560 steps. The model of the former input code changed 333 results between a finish and a hit. |
| [Tilt](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Controls2/README.md) | The 972 synthetic motion traces produced the same states and contacts across four draw schedules. With up to 60 ms release error and 0.7° lean error, all 324 were clean. At 130 ms and 1.5°, 32 hit the second or fourth fork. Motion interruption paused the [test panel](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Glide/Panel/Steady.png) for recalibration. |
| Collision | 6,157 checks passed. The continuous contact solver caught late and false contacts on the older time steps. At 138,240 samples the root mesh showed no buried or folded joins and a worst measured deviation of 0.35 mm. |
| [Reading the branches](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Wind/visibility.txt) | In 68 reachable approaches there were 48 paths where letting go would cause a hit. During the last 1.1 s to decide, all 3,216 frame pairs in each of portrait and landscape kept the dangerous branch above the minimum screen size. Nine of twelve branches were represented. This needs playtesting. |
| [Bracing the paws](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Grips/README.md) | The [current sweep](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Wind/full-suite.txt) found no penetration of the root envelope in 103,323 poses. Planted tips showed zero slide. Adjusting the elbow against both roots cut the worst jump across a gap centre to 0.452 mm. The tests sample actual vertices and a conservative envelope. They cannot exclude every possible overlap. |
| Impact | Scrapes and hits move the camera once, based on the velocity lost at contact. Reduce Motion disables the impulse. A square hit can trigger iPhone haptics, untested on hardware. |

### Evidence to watch

[Wind before the climb](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Previews/Breeze-and-climb.mp4) · [Climb](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Previews/Full-climb.mp4) · [Glancing hit and recovery](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Previews/Close-pass.mp4) · [Straight into the fork](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Previews/First-impact.mp4) · [8K first branch](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Inventory/README.md) · [8K crown](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Inventory/README.md) · [Clip hashes](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Previews/checksums.sha256) · [Hashes of the full-size files](https://github.com/magrathean-uk/Nutty/blob/main/Captures/checksums.sha256)

The links open 540 × 960 copies of four 1,080 × 1,920 movies. The movies use the real rendering and contact code. Offline encoding fixes the output at 60 frames per second. All 1,032, 792, 801 and 206 frames respectively decoded. Each has stereo 48 kHz audio. All six stills were rendered at 4,608 × 8,192. [Watch the earlier interface progression](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Glide/README.md) and compare the [8K approach with a smaller first turn](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Inventory/README.md). Earlier simulator pictures predate these materials and paws.

Two synthetic tilt routes turn a full circle [left](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Previews/Turn-Left.mp4) or [right](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Previews/Turn-Right.mp4) and pass all four gaps. They use the normal camera and steering. Both films decoded all 792 frames. [Timing and headings](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Wind/Turns/check.txt).

[Listen to an alternative mix](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Previews/Breeze-mix.mp4) against the same climb. The [listening notes](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Wind-Foley/README.md) identify three generated sound sources. They are separate from the app.

### Timing reference and open work

**Wind build.** In a [20-minute Mac offscreen run](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Wind/Pace60/verified.txt) at 1,206 × 2,622 and 60 Hz, 1,046 GPU completions ran late and nine slots were skipped. GPU p95 reached 12.86 ms. The [386 close approaches](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Wind/Pace60/passes.csv) had a combined GPU p95 of 12.56 ms. The [release and inspection pictures](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Wind/comparison.txt) matched every pixel across 194 pairs. A [three-minute 120 Hz check](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Wind/Pace120/verified.txt) loaded the packaged Mac shaders. Of 21,600 slots, 2,160 were late or skipped. GPU p95 was 8.09 ms. A serial offscreen test cannot measure display cadence.

[Four 20-minute runs](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/ClockBase/README.md) of the earlier `7a703bc` package on the M3 Pro Mac all fell outside the frame budgets. The two 60 Hz runs averaged 59.995 and 59.998 fps but missed 513 and 1,320 display slots. The two 120 Hz runs exceeded the GPU budget. In [six shorter experiments](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/ViewPulse/README.md) a timed presentation cut about 1.6 ms off the p95 from draw to display but delivered frames less consistently.

The current Mac build smooths only the pose between physics steps. Its maximum correction is 1.875 ms. That leaves contact, sound and steering deadlines untouched. The [replay tool](https://github.com/magrathean-uk/Nutty/blob/main/Game/Tools/check-mixed.sh) checks the camera height of each submitted frame and compares the simulated clock with the display. [Three completed 20-minute runs](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Live/README.md) at `8624c0e` averaged 59.9985 and 118.1885 fps at 1,206 × 2,622 and 59.9943 fps at 960 × 1,660. All three were outside the timing limits. Two [interrupted 120 Hz captures](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Interrupted/README.md) at the smaller size were excluded.

The [first 20-minute mixed run](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Reference/README.md) at `d71ffbd` averaged 59.96 fps on an M3 Pro at 1,206 × 2,622. Averages hid 172 missed slots, worst minute 21 and 49 long transitions in 119 retries. The target is 72 or fewer missed slots with at most three in any full minute. [Display scheduling](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Display/README.md) · [Sampling](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Sampling/README.md)

Neither 60 nor 120 has been demonstrated on an iPhone. The Swift 6 simulator test completes the interface sequence. Only a device can provide the required timing evidence. Tilt in a person's hands, small speakers, device heat, genuine input latency and the look in motion still need checking. Keep the practice oak unchanged for those checks while the [longer climb](#12-development-plan) grows beside it.

### Early measurement history, 22 December

The following results belong to the original trial before the fourth fork moved and the renderer changed. These gave us the reference for the next test.

#### Live Mac window

Apple M3 Pro, macOS 27.3. Each row is a separate 12.5 s climb in a visible MetalKit test window using the game's session and a fixed 120 Hz input trace. The live audio graph ran with its final output muted. The test omitted the SwiftUI overlay. The window server composited the drawable into a smaller window. These measurements are specific to that Mac. The larger drawable matches the simulator's pixel dimensions. The physical iPhone and Apple TV were unavailable.

| Drawable and requested rate | Submissions | Distinct timestamps | Mean fps | p95 gap | Max gap | Long gaps | GPU p95 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| [900 × 1,600 · 60, before pacing change](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/900-60-before.csv) | 751 | 750 | 60.04 | 25.00 ms | 25.00 ms | 132 | 5.94 ms |
| [900 × 1,600 · 60, A](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/900-60-a.csv) | 750 | 749 | 59.88 | 16.67 ms | 25.00 ms | 8 | 9.70 ms |
| [900 × 1,600 · 60, B](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/900-60-b.csv) | 751 | 750 | 60.00 | 16.67 ms | 25.00 ms | 12 | 11.82 ms |
| [900 × 1,600 · 120](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/900-120.csv) | 1,498 | 1,496 | 119.84 | 8.33 ms | 16.67 ms | 2 | 9.56 ms |
| [1,206 × 2,622 · 60](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/1206-60.csv) | 751 | 750 | 59.92 | 16.67 ms | 25.00 ms | 4 | 14.46 ms |
| [1,206 × 2,622 · 120](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/1206-120.csv) | 1,494 | 1,493 | 119.52 | 8.33 ms | 16.67 ms | 6 | 11.00 ms |

Long gaps exceed 1.2 times the requested interval. Mean fps uses the elapsed time between first and last valid presentation timestamps. A blank timestamp is unconfirmed. The timestamps are relative to the first valid one. GPU times span command buffer start to end, including any overlap with other work. GPU times alone do not establish display cadence. A separate 720-sample offscreen Mac sweep at 900 × 1,600 had GPU median 0.84 ms, p95 1.90 ms and max 10.67 ms.

The important change at 60 Hz on fast displays was a minimum 16 ms presentation duration. The first test had many alternating 8.33 and 25 ms gaps despite averaging 60.04 fps. The two repeats improved spacing, with occasional misses still present. Leave 60 as the default. The 120 Hz path is unchanged. The longer Mac result is below. Phone performance remains open.

#### Repeated climbs

**The M3 Pro averaged 59.81 fps over 96 successful climbs. Frame spacing still needs work.** The 60 Hz run at 1,206 × 2,622 completed between 22:26 and 22:47 GMT. Its 96 × 12.5 s of simulated climbing gave 20 minutes of active play. The test waited 0.4 s at each finish. The report excludes intervals between climbs. [Per-climb data](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Endurance-60/climbs.csv) · [Per-frame records](https://github.com/magrathean-uk/Nutty/blob/main/Captures/Measurements/Endurance-60/frames.csv).

| M3 Pro measure | Whole run | Last five minutes of climbing |
| --- | ---: | ---: |
| Mean rate | 59.811 fps | 59.821 fps |
| Presentation gap p50 / p95 / p99 / max | 16.67 / 16.67 / 25.00 / 33.33 ms | 16.67 / 16.67 / 25.00 / 33.33 ms |
| Gaps over 20 ms | 1,125 of 71,853 | 288 of 17,967 |
| GPU p50 / p95 / p99 / max | 6.99 / 13.32 / 15.02 / 38.49 ms | 6.86 / 13.57 / 14.92 / 33.64 ms |

The log contains 71,950 submissions, 71,949 presentation timestamps and 71,950 GPU times. No reversed timestamps. Thermal state stayed nominal in all sampled climbs. End-of-climb resident memory ranged from 239.14 to 273.59 MiB, ending at 239.19 MiB. Metal allocated size stayed at 263.14 MiB. Those counters overlap. Do not add them together.

This is a stability measurement. The observed GPU p95 exceeds the proposed 11 ms budget. The 1.57% long-gap share is a useful warning. It cannot be used as a fixed-slot miss rate. The test does not identify repeated poses or include the retry screen in the intervals. The [phone acceptance test](#12-development-plan) remains outstanding.

#### Leaf shader comparison

**Keep the single colour pipeline.** Test B used a function constant to separate opaque wood and paws from leaves that discard transparent pixels. Six identical camera poses at 1,206 × 2,622 showed small but nonzero changes. Between 4,127 and 8,879 pixels per pose differed by more than 4 of 255 in at least one channel. Much of the change lay in the middle third of the image.

Each timed block covered two climbs. Order was A, B, B, A at 60 Hz and B, A, A, B at 120 Hz. The original A and the experimental B both had 11 long gaps in four climbs at 60 Hz. At 120 Hz A had 30 and B had 54. All runs reported nominal thermal state. No consistent GPU improvement justified the extra pipeline. The experiment is outside the playable build. [Per-block results](https://github.com/magrathean-uk/Nutty/tree/main/Captures/Measurements/Leaf-comparison) · [Measurement hashes](https://github.com/magrathean-uk/Nutty/blob/main/Captures/measurement-hashes.sha256).

---

## Rights and acknowledgements

Nutty is an independent first-person climbing prototype. Public access lets readers inspect this project and its development evidence. No general open-source or commercial licence has been granted for the original code, artwork or derived study material. The original third-party assets retain their own terms.

### Source assets

- The [asset register](#13-source-assets-for-the-one-tree-proof) identifies the original 33 source files, publishers, licences and checksums. It includes the wood and moss scans, branch model, lighting, captured tree structure and audio. Keep the source records with any copies. Asset discovery used [Poly Haven](https://polyhaven.com/).
- The wood studies use [Jolcham Oak Bark 01](https://polyhaven.com/a/jolcham_oak_bark_01) by Charlotte Baglioni under [CC0](https://polyhaven.com/license). Woodland 04 uses the largest listed PNG edition for the new branch textures.
- [LeafSet012](https://ambientcg.com/view?id=LeafSet012) and [LeafSet016](https://ambientcg.com/view?id=LeafSet016) by ambientCG are [CC0](https://docs.ambientcg.com/license/). The [archive hashes](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/Verification/leaf-sources.sha256) identify the additional 8K editions. The new layouts reuse fourteen different specimens.
- Pine, cherry bark, snow, fern and broken wood by the authors named in the [asset register](#added-on-25-december-2026) at Poly Haven, needles, leaves and snow by ambientCG, and robin, bumblebee, pine wind and steps in snow by Joseph Sardin at BigSoundBank. All CC0.
- The [concept still and icon](https://github.com/magrathean-uk/Nutty/blob/main/Concepts/README.md) and [extra listening studies](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Wind-Foley/README.md) include generated work. The sound study keeps its signed generation data for editing. The game uses short pieces of it for claws, leaves and a straining bough. The playable build has its own [audio sources](#13-source-assets-for-the-one-tree-proof).
- Historical games, screenshots on external sites, supplied films and other works cited for research remain the property of their respective rights holders. This project contains independent design notes and original captures. The supplied reference film and project archive are excluded.

### Code after others

The filter that brings the smaller picture of a phone to the size of its screen, `lensGrown` in [Lens.h](https://github.com/magrathean-uk/Nutty/blob/main/Game/Sources/Lens.h), follows EASU of [FidelityFX Super Resolution 1](https://github.com/GPUOpen-Effects/FidelityFX-FSR), Copyright (c) 2021 Advanced Micro Devices, Inc., under the MIT licence.

### Research computing

We acknowledge the University of Bristol for operating Isambard-AI, the UK National AI Research Resource (AIRR) used for these material studies. UK Government funding came through UK Research and Innovation and the Science and Technology Facilities Council under award ST/AIRR/I-A-I/1023. See the [facility paper](https://doi.org/10.48550/arXiv.2410.11199) and [BriCS acknowledgements](https://docs.isambard.ac.uk/acknowledge/).

The computing resource is used for offline research. No connection to it is needed to play. Review the applicable allocation and [access terms](https://docs.isambard.ac.uk/policies/access_terms/) independently before commercial production.
