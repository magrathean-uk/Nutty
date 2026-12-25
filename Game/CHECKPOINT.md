# Development checkpoint

## 25 December 2026, evening · what the owner found on the phone

The owner played the build of 14:20 on hard and from behind, on an iPhone 17 Pro Max, and gave a list. Everything on it is built.

| What was wrong or asked for | What there is now | Where |
| --- | --- | --- |
| 25 to 45 pictures a second | The wood is drawn at 1.9 million points and brought to the size of the screen by the lens. A dry day has pixels of its own. Leaves, needles and the ring are chosen in clusters by the graphics chip. A phone that is late gives up one thing after another, from what the eye misses least. | [Lens.h](Sources/Lens.h), [Kinds.h](Sources/Kinds.h), [Clusters.swift](Sources/Clusters.swift), [Thrift.swift](Sources/Thrift.swift) |
| No numbers from the phone | A recorder in builds made with `NUTTY_DIAGNOSTICS=YES`: every picture's times by stage, every second's state, all events, films of what looked wrong. | [Recorder.swift](Sources/Recorder.swift), [phone-read.sh](Tools/phone-read.sh), [phone-draw.sh](Tools/phone-draw.sh) |
| Hard was easy | Rows closer together, walls of two limbs, less warning, two hearts, more slip and stronger gusts. | `Tempo` and `Drive` in [World.swift](Sources/World.swift), [Forest.swift](Sources/Forest.swift) |
| Finds hard to see | Larger, with a glow of their own that falls on the bark. | [FindModels.swift](Sources/FindModels.swift), [Finds.h](Sources/Finds.h) |
| A fireball | A burning clot of resin, very rare. The squirrel burns, limbs burst, fire lights the wood, the coat is singed and grows back. Sound for each part of it. | [Fire.swift](Sources/Fire.swift), [Fire.h](Sources/Fire.h), [Singe.h](Sources/Singe.h), [Embers.swift](Sources/Embers.swift) |
| Trees cut with a knife | Rims: the outline of trunk and limbs has the relief of its bark, on the start screen too. | [Rim.swift](Sources/Rim.swift), [Rim.h](Sources/Rim.h) |
| Glitches in Options | One oak for the start screen at every pace. | [Session.swift](Sources/Session.swift) |
| Footmarks in snow | Each paw presses its own, with snow pushed to the side. | [Snow.h](Sources/Snow.h) |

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

## 25 December 2026, day · a whole year in one wood

The owner set the goal: build everything in the plans, real life first. Some thirty parts were made side by side, each in files of its own, and joined one after another.

| What a player meets now | Where |
| --- | --- |
| Nothing appears in sight. The next tree stands there from the start, the wood round about does not change in a leap, trees are grown two ahead. | [RunLog.swift](Sources/RunLog.swift), [pops.sh](Tools/pops.sh), [hitch.sh](Tools/hitch.sh) |
| Five kinds of tree: oak, Scots pine, silver birch, cherry, beech. Nine sorts of bark, lichens, hollows, rain tracks. Trees of a kind stand together. | `TreeKind` in [World.swift](Sources/World.swift), [Pine.swift](Sources/Pine.swift), [Birch.swift](Sources/Birch.swift), [Cherry.swift](Sources/Cherry.swift), [RindModel.swift](Sources/RindModel.swift) |
| No trunk is straight. The wood bends in the shaders. The rules, the hands and the shade of the crown live on a straight trunk. | [TrunkLine.swift](Sources/TrunkLine.swift), [TrunkFrame.swift](Sources/TrunkFrame.swift) |
| The trees round about are grown from trunk to twig, with every leaf on its stalk and a gap of sky between crowns. | [RingWood.cpp](Tools/RingWood.cpp), [FarWoodModel.swift](Sources/FarWoodModel.swift) |
| A sky worked out from the air, path-traced clouds that drift and glow at dusk, a moon with its face. | [Sky.h](Sources/Sky.h), [SkyModel.swift](Sources/SkyModel.swift) |
| A sun that moves. Light under the crown is drawn as the sun sees it, in layers that sway. Rays trace the light of a tree while it is made, and the shade under the animal live. | [Dapple.swift](Sources/Dapple.swift), [Daylight.swift](Sources/Daylight.swift), [Tracing.swift](Sources/Tracing.swift) |
| A camera behind the scene: sun rays, soft glow, slow exposure, bright and dark held in one picture, HDR on a screen that has it. | [Lens.swift](Sources/Lens.swift), [Lens.h](Sources/Lens.h) |
| A year: spring buds, summer, autumn, snow, ice, fog and thaw, 450 m to a season. Wet bark, ice, moss, wet leaves and drifts let claws slide a little, gusts push. No heart is ever lost to them, and Options turns it off. | [Season.swift](Sources/Season.swift), [Winter.swift](Sources/Winter.swift), [Ascent.swift](Sources/Ascent.swift) |
| A robin, a bumblebee, a second squirrel, a pine marten at dusk, each with its sound. | [Visitor.swift](Sources/Visitor.swift), [Robin.swift](Sources/Robin.swift), [Bee.swift](Sources/Bee.swift), [Voices.swift](Sources/Voices.swift) |
| A leaner squirrel with a back of one piece, a bound that gathers and stretches, a leap in one long line. | [Squirrel.swift](Sources/Squirrel.swift), [Flight.swift](Sources/Flight.swift) |
| Three paces, practice of a missed branch, what ended the run, 32 goals, records, eight coats. | [Options.swift](Sources/Options.swift), [Goals.swift](Sources/Goals.swift), [Records.swift](Sources/Records.swift), [Coats.swift](Sources/Coats.swift) |

| Measured on an M3 Pro at 1,206 × 2,622, four samples | median | 95% | that morning, median |
| --- | --- | --- | --- |
| Through its eyes | 6.91 ms | 7.33 ms | 3.35 ms |
| From behind | 7.60 ms | 8.00 ms | 3.91 ms |
| Leap, through its eyes and from behind | 5.27 and 5.51 ms | 7.10 and 7.46 ms | 2.33 and 2.63 ms |
| Start screen | 5.22 ms | 5.25 ms | 3.13 ms |

The proof of the weather ran at all three paces on a machine with 32 cores: 960,000 climbs of the latest player that the rules allow, in the worst weather, without a heart lost.

**Not known.** Heat, frame rate and battery on a phone. The picture costs about twice what it did in the morning, and bringing that down is in hand.

## 25 December 2026, night · the wood and the squirrel made anew

Several people worked on the picture and the sound at once, each on files of their own, in up to four rounds, and the parts were joined after every round.

| Part | Where |
| --- | --- |
| Arms solved anew for every frame, hair and light in it, tail, leap | [ArmsModel.swift](Sources/ArmsModel.swift), [Paws.swift](Sources/Paws.swift), [Squirrel.swift](Sources/Squirrel.swift), [Arms.h](Sources/Arms.h), [Squirrel.h](Sources/Squirrel.h), [Fur.h](Sources/Fur.h), baked by [SquirrelBake.swift](Tools/SquirrelBake.swift) |
| The trees round about, the floor, the sky | [FarWood.swift](Sources/FarWood.swift), [FarWoodModel.swift](Sources/FarWoodModel.swift), [FarWood.h](Sources/FarWood.h), [Sky.h](Sources/Sky.h), baked by [farwood.py](Tools/farwood.py) in Blender |
| Bark, moss, limbs, characters of oak | [Bark.h](Sources/Bark.h), [Moss.h](Sources/Moss.h), [Oak.swift](Sources/Oak.swift), textures from [plates.sh](Tools/plates.sh), [cushion.sh](Tools/cushion.sh) and [detail.sh](Tools/detail.sh) |
| Leaves, and the light that falls through them | [Leaves.h](Sources/Leaves.h), [Foliage.swift](Sources/Foliage.swift), [FoliageModel.swift](Sources/FoliageModel.swift), [Dapple.swift](Sources/Dapple.swift) |
| Ivy, fungi, holes, ferns | [Life.swift](Sources/Life.swift), [LifeModel.swift](Sources/LifeModel.swift), [Life.h](Sources/Life.h) |
| Light, shade, air, exposure, finds, the camera behind | [Common.h](Sources/Common.h), [Forest.metal](Sources/Forest.metal), [Shade.h](Sources/Shade.h), [BodyShade.swift](Sources/BodyShade.swift), [ChaseView.swift](Sources/ChaseView.swift), [Flight.swift](Sources/Flight.swift), [Finds.h](Sources/Finds.h) |
| Four samples per pixel, two when the phone is hot or late | [Presentation.swift](Sources/Presentation.swift), [Metal4Drawing.swift](Sources/Metal4Drawing.swift) |
| The bound, wind, rain and the leap for the ear | [WoodlandAudio.swift](Sources/WoodlandAudio.swift) |

| Measured on an M3 Pro at 1,206 × 2,622, four samples | median | 95% |
| --- | --- | --- |
| Through its eyes | 2.90 ms | 3.24 ms |
| From behind | 3.19 ms | 3.70 ms |
| Leap, through its eyes and from behind | 2.10 and 2.27 ms | 3.06 and 3.08 ms |
| Start screen | 2.79 ms | 2.83 ms |

`Tools/inspect.sh OUT --cost` gives these numbers, `COST_PARTS=1` with each part left out in turn. Textures take 127 MB and a tree about 110 MB.

**Not known.** Heat, frame rate and battery on a phone. Nobody has listened to the new sound. The camera and the leap were judged from stills and checks, not by playing.

## 25 December 2026, night · a fast run

| What changed | Where |
| --- | --- |
| The climb starts at 2.75 m/s and reaches 5 m/s after 56 m of fresh bark, 15 s into a clean run. A square hit costs 20 m of that ramp, made good in under five seconds. A boost reaches 6.25 m/s. The practice oak keeps its old pace and its exact results. | `Climb.Legs` in [Climb.swift](Sources/Climb.swift) |
| Rows, sight, trails, boosts and hearts are spaced for the pace at which they are met, and every stretch is proved for it, also against a player who holds a full turn and grazes his way through. | [Forest.swift](Sources/Forest.swift) |
| A tree is 175 to 195 m tall, so that a leap comes every 38 s as before. The tallest takes 156 MB on the GPU and 0.8 s to grow on an M3 Pro. | Forest.swift, `MossBeds` in [Oak.swift](Sources/Oak.swift) |
| Above 2 m/s the squirrel bounds: both hands, both hind feet, a short flight. The stride grows to 0.90 m, with 5.6 bounds a second at most. | `Climb.Steps`, `ViewPose` in [Renderer.swift](Sources/Renderer.swift), [Squirrel.swift](Sources/Squirrel.swift) |

| Check | Result |
| --- | --- |
| Model players, 200 woods each, alive after three minutes | weak 69% (49.5% before), middling 99% (99.5%), good 100% (100%) |
| Last useful turn after a row comes into view | never less than 1.15 s |
| Gait over 15 minutes of climbing | 3.16 million checks: a planted hand never slides, no hand enters wood |

Recordings of endless runs made before this no longer replay, and best heights from before are not comparable. Heat, frame rate and the feel of the steering are for the phone.

## 24 December 2026, late · nothing pauses a climb by itself

The owner met pauses in the middle of a climb, and asked for every text about tilt to go.

**Cause.** The rules allowed two. A gap of more than 0.1 s between two readings, or a reading that arrived more than 0.1 s late, counted as a lost sensor. Any hitch of the phone does that, and taking up a new tree is one. And a phone held within about 16° of flat counted as lying down. Which of them the owner met is not known, because nothing was recorded.

| What changed | Where |
| --- | --- |
| Late, missing or broken readings never stop a climb. The last lean holds for 0.25 s, fades over the next 0.25 s, and the next reading steers from the same neutral. | `MotionSteering` in [Tilt.swift](Sources/Tilt.swift) |
| Nearly flat, the sideways part of gravity steers. It meets the usual angle without a jump. A start works in any position, also before the sensor has said a word. | `lean` and `calibrate` in Tilt.swift |
| After a second of silence the sensor is asked again, and a finger may steer meanwhile. | `listen` and `acceptsDrag` in [Session.swift](Sources/Session.swift) |
| Swipes from the edge of the screen belong to the game first, so that a thumb does not pull down a panel, which pauses it. | [Nutty.swift](Sources/Nutty.swift) |
| No text about tilt on any screen. | Nutty.swift |

## 24 December 2026, night · start at once, and two buttons

The owner played the build on the phone. Everything worked. Two of the points raised are settled here: nobody should have to hold the phone still before a start, and the start screen should have nothing but Start and Options.

| What changed | Where |
| --- | --- |
| A tap on Start always starts. Neutral is the usual hold of the last second, so a jolt of the thumb or a lean that has just begun does not move it. | `usual` in [Tilt.swift](Sources/Tilt.swift) |
| On the way into the climb and during the count-in it goes on looking for the usual hold and steers nothing. | `settling` in Tilt.swift, `pauseBeforeClimb` in [Session.swift](Sources/Session.swift) |
| A quick retry keeps the last neutral. A phone that has rested in another position for most of a second gets a new one. | `calibrate` in Tilt.swift |
| Start climb and Options are the only buttons before a climb. The view, tilt or drag, 120 Hz and the frame counter are in Options. The practice oak is left to tests. | [Nutty.swift](Sources/Nutty.swift) |

| Check | Result |
| --- | --- |
| Starts by tilt with a restless hand | 480 made-up starts at 30, 60, 100 and 120 readings a second: a jolt, a tremor, a hand that swings to and fro, a short lean and back, a lean begun just before the tap, a phone still being raised. None had to wait. None steered once the phone was back in its usual hold. 20,000 random sets of readings, down to a single one, always gave a neutral among them. |
| Project suite on an M3 Pro | Passed. Three sound checks that run against the wall clock were late while other work held the Mac at a load above 100, and all 31,230 passed by themselves afterwards. |
| Mac interface by script | Start, pause, retry and drag, a tap before the sensor had woken, whose first word was an error, a broken motion stream, a new grip after a pause and three exact replays. |
| iPhone 17e simulator, iOS 27.2 | Start with two buttons, pause, resume, both views, impact and retry. The start button fits at the largest text size. |
| Release builds | iPhone, Mac and Apple TV, each with all 18 matching resources. |

**Not known yet.** How it feels in a hand. The checks use made-up movements of a phone.

## 24 December 2026, evening · a real squirrel

"This squirrels doesn't look like proper onez the game is so much more realistic. It must look proper real." The owner said so of the squirrel that was modelled after the icon. It is replaced on the start screen, in the view from behind and in the colours of the forepaws. The icon stays as it is.

| What changed | Where |
| --- | --- |
| Proportions of a grown red squirrel from [measurements and photographs](../Concepts/README.md#the-living-squirrel). Trunk, arms and legs are one skin. | [SquirrelBake.swift](Tools/SquirrelBake.swift), [SquirrelRig.swift](Sources/SquirrelRig.swift) |
| 455,000 hairs, each with its own place, length, direction, width and two colours. They take the place of the fur in layers. | `Strand` in SquirrelRig.swift, `strandVertex` in [Forest.metal](Sources/Forest.metal) |
| It stands in the light of the wood: sun through the leaves, soft light from above, shade against the trunk. The lamps of the first one are gone. | `squirrelLamps` in Forest.metal |
| Hairs stay about a pixel wide. In play and in small windows fewer and wider ones cover the same. | `draw` in [Squirrel.swift](Sources/Squirrel.swift) |
| A dark eye that mirrors sky and trees, a leather nose, whiskers, ear tufts and hooked claws. | `squirrelSkin` in Forest.metal |
| It clings as the photographs show: one hand high, haunch folded, tail hanging. In a climb the hind feet stay under the body. | [SquirrelWaiting.swift](Sources/SquirrelWaiting.swift), `climbing` in Squirrel.swift |
| The trees behind it on the start screen are lost in the blur of the lens. | `scenePixel` in Forest.metal |

| Check | Result |
| --- | --- |
| Project suite on an M3 Pro | Passed. The sound engine's check against the wall clock was left to the hosted Mac. |
| Picture on the Mac's GPU, 1,206 × 2,622 | At p95 the start screen takes 5.69 ms, the climb 2.79 ms and the view from behind 3.67 ms. The start screen runs at 30 Hz. |
| Compared with photographs | Two critics found the first version of the new squirrel still a toy, mainly for its legs, its straw-like coat and its large eyes. All of that was redone, and compared again by the lead alone. |
| On the owner's iPhone | Not seen yet. |

**Known weak spots.** The skin stretches in long strides, and a dark fold can show for a moment at the hip from behind. The hair does not lie down where a branch or the bark presses on it. Chips before the A17 Pro and M3 draw every second hair or fewer.

## 24 December 2026, afternoon · tall trees, a floor and the squirrel

The owner played the endless climb on his iPhone. He found the trees too short and the leaps too many, and saw that the trees around had no ground in a leap. He also gave the app its icon and asked for that squirrel on the start screen.

| What changed | Where |
| --- | --- |
| A tree is sixty metres instead of seventeen: four proved stretches on top of each other. A leap comes every forty seconds. (Since 25 December a tree is 175 to 195 m, for the faster run.) | [Forest.swift](Sources/Forest.swift), `TrunkGrid` in [Oak.swift](Sources/Oak.swift) |
| A real forest floor. Every trunk stands on it, with roots at the first tree. In a leap the floor of the next tree takes over. | `crownRay` in [Forest.metal](Sources/Forest.metal), `ForestFrame.floor` in [Renderer.swift](Sources/Renderer.swift) |
| The arm that lost its paw in the middle of a leap is whole. | `grid` in [Renderer.swift](Sources/Renderer.swift) |
| Hour and weather follow the metres climbed, one day in 240 m. | [Daylight.swift](Sources/Daylight.swift), [Weather.swift](Sources/Weather.swift) |
| The squirrel of the icon as a real-time character. It waits on the start screen, blinks, looks about, and climbs in the view from behind. | [Squirrel.swift](Sources/Squirrel.swift), [SquirrelRig.swift](Sources/SquirrelRig.swift), [SquirrelWaiting.swift](Sources/SquirrelWaiting.swift), baked by [SquirrelBake.swift](Tools/SquirrelBake.swift) |
| Start swings the camera in behind it and into its head. A change of view waits for open bark. | [MenuView.swift](Sources/MenuView.swift), `look` in [Session.swift](Sources/Session.swift) |
| The owner's picture as the icon of all three apps, and the start screen on the top shelf of the Apple TV. | [icons.sh](Tools/icons.sh) |

| Check | Result |
| --- | --- |
| Project suite on an M3 Pro | Passed. One check of the sound engine against the wall clock came late while other work loaded the Mac, and passed when it was run again. |
| Release builds | iPhone, Mac and Apple TV, each with all 18 matching resources. |
| Mac interface by script | Start screen, way into the climb, one leap, last heart and retry: 6,365 frames, none above 25 ms. The practice oak with three replays. |
| iPhone 17e simulator, iOS 27.2 | Start, pause, resume, both views, impact and retry. |
| Picture on the Mac's GPU, 1,206 × 2,622 | At p95 the start screen takes 3.27 ms, the climb 1.94 ms and the view from behind 2.24 ms. |
| Independent review | Five findings, all fixed. The worst one would have paused most climbs started by tilt from the new start screen. |

**Known weak spots.** A tree takes 95 MB, and three are in memory at a time. At the largest text size the words cover its face. Night and rain were only looked at from behind.

## 24 December 2026 · the endless climb

Everything in the [development plan](../12-Development-plan.md#the-order) from A1 to B3 is built. It was made in one day by several Claude sessions, played by scripts on a Mac and in the iPhone simulator, and installed on the owner's iPhone. [Rules and controls](Gameplay.md).

| Part | Where it lives |
| --- | --- |
| Rules of the endless climb: hearts, finds, slip, leap | [Ascent.swift](Sources/Ascent.swift), on top of [Climb.swift](Sources/Climb.swift), which now takes its course as a value |
| Trees from a seed | [Forest.swift](Sources/Forest.swift). Each tree is drawn row by row and tried with the real climb before it is used. |
| Picture of the leap | [Flight.swift](Sources/Flight.swift) |
| Things on the bark, and the pieces of a broken branch | [FindModels.swift](Sources/FindModels.swift) |
| Light through the day | [Daylight.swift](Sources/Daylight.swift) |
| Showers, wet bark, autumn trees, falling leaves | [Weather.swift](Sources/Weather.swift) |
| The whole squirrel and the camera behind it | [Squirrel.swift](Sources/Squirrel.swift), [ChaseView.swift](Sources/ChaseView.swift) |
| Sounds of finds, slip, break, leap, rain and night | [WoodlandAudio.swift](Sources/WoodlandAudio.swift) |
| Several trees in one scene | `OakModel` and `Placement` in [Renderer.swift](Sources/Renderer.swift). A tree takes about 50 ms and 25 MB to build, in the background. |
| Endless recordings and frame audits | [RunRecord.swift](Sources/RunRecord.swift), [AuditDriver.swift](Sources/AuditDriver.swift), [FrameCapture.swift](Sources/FrameCapture.swift) |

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

## 24 December 2026 · the review is settled

The [code review of 23 December](https://github.com/magrathean-uk/Nutty/issues?q=is%3Aissue) found fourteen things. Each is fixed or has a place in the [development plan](../12-Development-plan.md). The course, the picture and the physics are unchanged.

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

[What only a phone or an Apple TV can show](../12-Development-plan.md#what-only-a-phone-can-show) is still open.

## 23 December 2026 · Swift 6 and Metal 4

The updated project builds in Swift 6 language mode with complete concurrency checks. The [Metal 4 comparison](../Captures/Measurements/Metal4/README.md) covers native rendering and optional spatial upscaling. The minimum operating system versions and the 18 m course stay the same.

The iPhone 17 Pro simulator on iOS 27.2 passed cold start, a tap near the corner of the 44-point Pause control, a held pause, resume, a first-branch impact and retry. The inactive controls leave the iOS view hierarchy. The automated test checks that the hidden buttons disappear. The simulator showed the controller steering prompt.

The project checks passed again, including 1,039 simulation cases, 6,157 contact checks, 26,009 sound checks and 332 paw placement checks. The phone installation and the archived Mac app below still use the earlier build.

## Earlier wind build and phone installation

**23 December 2026, 06:59 GMT.** [Mac build notes](../Builds/README.md) · [Controls and build instructions](Gameplay.md) · [One-oak plan](../12-Development-plan.md)

Press Space. Go left of the first fork, turn right, hold that line past the third and go left again for the fourth. Release the key to brake. Neutral steering ends at 3.36 m. The fixed finish is 18 m.

## What the archived build contains

- The [archived app](../Captures/Measurements/Wind/README.md) uses `3b992c7`. Release builds for macOS, iOS, the iOS Simulator and tvOS matched all 17 input assets. All twelve levels of the leaf textures in each package matched in Mac readback. The local Mac signature, [ZIP checksum](../Builds/checksums.sha256) and [hidden launch and exit](../Captures/Measurements/Wind/launch.txt) passed. The comparison builds were unsigned. At 06:59 GMT a separately signed Release build with all 17 matching resources installed on the paired iPhone 17 Pro Max. The device confirmed Nutty 0.1 build 1. Later that day the owner tried it and found that [the run ends too soon, the wood looks flat and the leaves move together](../12-Development-plan.md). Tilt latency and sustained performance on that phone remain unmeasured. Nothing was published.
- All 54 [AIRR maps](../Materials/Climb-8K/README.md) contribute to the nine two-metre sections. A separate 4K scan supplies close fissures. Six compressed textures allocated 64,651,264 bytes on Metal. The surface test sampled 589,824 cells. The sound and shader moss classifications agreed on all 564,354 cells outside the threshold margin. Final commercial clearance for the compute outputs remains open.
- The [visible oak](../Captures/Measurements/Strips/README.md) uses shared strips of triangles and a closed UV join. Switching from full to reduced geometry retained all 1,113,235,560 pixels in the test sweep. [Fine cracks](../Captures/Measurements/Relief/README.md) use the same level of detail for depth and colour. The [twelve boughs](../Captures/Four-branches.jpg) vary in reach, forks, sag and broken wood. The outer tips bend with 23,907 attached leaves from fourteen scans. Sixteen phases cast moving shade. The collision surfaces stay fixed. The [wind bounds](../Captures/Measurements/Wind/clearance.txt) put the nearest moving leaf at least 31 mm outside the largest camera radius in the [full test](../Captures/Measurements/Wind/full-suite.txt). A [projected crown](../Captures/Measurements/Wind/sky.txt) responds to height and steering, with clouds moving above it. The daylight and dry grip remain fixed. Pause or Reduce Motion holds the wind still.
- The [sound graph](../Captures/Measurements/Audio/README.md) varies the four claw contacts and the release with each landing. Moss damps the sound. Passing wood shifts the air to that side. The breeze shapes the forest and air levels. A graze scrapes, a collision cracks and thumps. The bed carries on at the elapsed sample after a restart. An [accelerated offline check](../Captures/Measurements/Glide/accelerated.txt) could not match one fallback grip. The [current paced suite](../Captures/Measurements/Wind/test.txt) passed 26,009 checks including all 398 event windows on recorded and fallback banks. The largest matched offset was 5 ms in software. These are wood and brush proxies. Small speakers and realism to a listener remain open.

## Control and contact evidence

| Check | Result |
| --- | --- |
| Steps and bypasses | 1,039 checks passed. The 12.5 s route and all 81 perturbations finished. No win in 4,001 constant controls. Five of 105,000 timed single turns won. These samples cannot rule out shortcuts. |
| [Steering sweep](../Captures/Measurements/Steering/README.md) | Moving the last fork to 16 m and shifting two side branches left a choice of three tested exits in all 323 eligible steady entries. The shortest time to choose the best available path was 1.48 s. The model includes 100 ms of delay. Human reaction and comfort remain open. |
| [Earlier keys and replay](../Captures/Measurements/Glide/Panel/keyboard.csv) | A test window received its own keyboard events, paused, resumed and reached 18 m. [Four recordings](../Captures/Measurements/Glide/Panel/replay.txt) reproduced 4,828 steps and their contacts using keys, drag and synthetic tilt. |
| [Late turns](../Captures/Measurements/Hand/README.md) | A turn arriving between two physics deadlines can no longer change the earlier step. Holding the arrivals fixed across draw schedules produced identical play over 7,920 trials and 8,295,560 steps. The model of the former input code changed 333 results between a finish and a hit. |
| [Tilt](../Captures/Measurements/Controls2/README.md) | The 972 synthetic motion traces produced the same states and contacts across four draw schedules. With up to 60 ms release error and 0.7° lean error, all 324 were clean. At 130 ms and 1.5°, 32 hit the second or fourth fork. Motion interruption paused the [test panel](../Captures/Measurements/Glide/Panel/Steady.png) for recalibration. |
| Collision | 6,157 checks passed. The continuous contact solver caught late and false contacts on the older time steps. At 138,240 samples the root mesh showed no buried or folded joins and a worst measured deviation of 0.35 mm. |
| [Reading the branches](../Captures/Measurements/Wind/visibility.txt) | In 68 reachable approaches there were 48 paths where letting go would cause a hit. During the last 1.1 s to decide, all 3,216 frame pairs in each of portrait and landscape kept the dangerous branch above the minimum screen size. Nine of twelve branches were represented. This needs playtesting. |
| [Bracing the paws](../Captures/Measurements/Grips/README.md) | The [current sweep](../Captures/Measurements/Wind/full-suite.txt) found no penetration of the root envelope in 103,323 poses. Planted tips showed zero slide. Adjusting the elbow against both roots cut the worst jump across a gap centre to 0.452 mm. The tests sample actual vertices and a conservative envelope. They cannot exclude every possible overlap. |
| Impact | Scrapes and hits move the camera once, based on the velocity lost at contact. Reduce Motion disables the impulse. A square hit can trigger iPhone haptics, untested on hardware. |

## Evidence to watch

[Wind before the climb](../Captures/Previews/Breeze-and-climb.mp4) · [Climb](../Captures/Previews/Full-climb.mp4) · [Glancing hit and recovery](../Captures/Previews/Close-pass.mp4) · [Straight into the fork](../Captures/Previews/First-impact.mp4) · [8K first branch](../Materials/Inventory/README.md) · [8K crown](../Materials/Inventory/README.md) · [Clip hashes](../Captures/Previews/checksums.sha256) · [Hashes of the full-size files](../Captures/checksums.sha256)

The links open 540 × 960 copies of four 1,080 × 1,920 movies. The movies use the real rendering and contact code. Offline encoding fixes the output at 60 frames per second. All 1,032, 792, 801 and 206 frames respectively decoded. Each has stereo 48 kHz audio. All six stills were rendered at 4,608 × 8,192. [Watch the earlier interface progression](../Captures/Measurements/Glide/README.md) and compare the [8K approach with a smaller first turn](../Materials/Inventory/README.md). Earlier simulator pictures predate these materials and paws.

Two synthetic tilt routes turn a full circle [left](../Captures/Previews/Turn-Left.mp4) or [right](../Captures/Previews/Turn-Right.mp4) and pass all four gaps. They use the normal camera and steering. Both films decoded all 792 frames. [Timing and headings](../Captures/Measurements/Wind/Turns/check.txt).

[Listen to an alternative mix](../Captures/Previews/Breeze-mix.mp4) against the same climb. The [listening notes](../Materials/Wind-Foley/README.md) identify three generated sound sources. They are separate from the app.

## Timing reference and open work

**Wind build.** In a [20-minute Mac offscreen run](../Captures/Measurements/Wind/Pace60/verified.txt) at 1,206 × 2,622 and 60 Hz, 1,046 GPU completions ran late and nine slots were skipped. GPU p95 reached 12.86 ms. The [386 close approaches](../Captures/Measurements/Wind/Pace60/passes.csv) had a combined GPU p95 of 12.56 ms. The [release and inspection pictures](../Captures/Measurements/Wind/comparison.txt) matched every pixel across 194 pairs. A [three-minute 120 Hz check](../Captures/Measurements/Wind/Pace120/verified.txt) loaded the packaged Mac shaders. Of 21,600 slots, 2,160 were late or skipped. GPU p95 was 8.09 ms. A serial offscreen test cannot measure display cadence.

[Four 20-minute runs](../Captures/Measurements/ClockBase/README.md) of the earlier `7a703bc` package on the M3 Pro Mac all fell outside the frame budgets. The two 60 Hz runs averaged 59.995 and 59.998 fps but missed 513 and 1,320 display slots. The two 120 Hz runs exceeded the GPU budget. In [six shorter experiments](../Captures/Measurements/ViewPulse/README.md) a timed presentation cut about 1.6 ms off the p95 from draw to display but delivered frames less consistently.

The current Mac build smooths only the pose between physics steps. Its maximum correction is 1.875 ms. That leaves contact, sound and steering deadlines untouched. The [replay tool](Tools/check-mixed.sh) checks the camera height of each submitted frame and compares the simulated clock with the display. [Three completed 20-minute runs](../Captures/Measurements/Live/README.md) at `8624c0e` averaged 59.9985 and 118.1885 fps at 1,206 × 2,622 and 59.9943 fps at 960 × 1,660. All three were outside the timing limits. Two [interrupted 120 Hz captures](../Captures/Measurements/Interrupted/README.md) at the smaller size were excluded.

The [first 20-minute mixed run](../Captures/Measurements/Reference/README.md) at `d71ffbd` averaged 59.96 fps on an M3 Pro at 1,206 × 2,622. Averages hid 172 missed slots, worst minute 21 and 49 long transitions in 119 retries. The target is 72 or fewer missed slots with at most three in any full minute. [Display scheduling](../Captures/Measurements/Display/README.md) · [Sampling](../Captures/Measurements/Sampling/README.md)

Neither 60 nor 120 has been demonstrated on an iPhone. The Swift 6 simulator test completes the interface sequence. Only a device can provide the required timing evidence. Tilt in a person's hands, small speakers, device heat, genuine input latency and the look in motion still need checking. Keep the practice oak unchanged for those checks while the [longer climb](../12-Development-plan.md) grows beside it.

## Early measurement history, 22 December

The following results belong to the original trial before the fourth fork moved and the renderer changed. These gave us the reference for the next test.

### Live Mac window

Apple M3 Pro, macOS 27.3. Each row is a separate 12.5 s climb in a visible MetalKit test window using the game's session and a fixed 120 Hz input trace. The live audio graph ran with its final output muted. The test omitted the SwiftUI overlay. The window server composited the drawable into a smaller window. These measurements are specific to that Mac. The larger drawable matches the simulator's pixel dimensions. The physical iPhone and Apple TV were unavailable.

| Drawable and requested rate | Submissions | Distinct timestamps | Mean fps | p95 gap | Max gap | Long gaps | GPU p95 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| [900 × 1,600 · 60, before pacing change](../Captures/Measurements/900-60-before.csv) | 751 | 750 | 60.04 | 25.00 ms | 25.00 ms | 132 | 5.94 ms |
| [900 × 1,600 · 60, A](../Captures/Measurements/900-60-a.csv) | 750 | 749 | 59.88 | 16.67 ms | 25.00 ms | 8 | 9.70 ms |
| [900 × 1,600 · 60, B](../Captures/Measurements/900-60-b.csv) | 751 | 750 | 60.00 | 16.67 ms | 25.00 ms | 12 | 11.82 ms |
| [900 × 1,600 · 120](../Captures/Measurements/900-120.csv) | 1,498 | 1,496 | 119.84 | 8.33 ms | 16.67 ms | 2 | 9.56 ms |
| [1,206 × 2,622 · 60](../Captures/Measurements/1206-60.csv) | 751 | 750 | 59.92 | 16.67 ms | 25.00 ms | 4 | 14.46 ms |
| [1,206 × 2,622 · 120](../Captures/Measurements/1206-120.csv) | 1,494 | 1,493 | 119.52 | 8.33 ms | 16.67 ms | 6 | 11.00 ms |

Long gaps exceed 1.2 times the requested interval. Mean fps uses the elapsed time between first and last valid presentation timestamps. A blank timestamp is unconfirmed. The timestamps are relative to the first valid one. GPU times span command buffer start to end, including any overlap with other work. GPU times alone do not establish display cadence. A separate 720-sample offscreen Mac sweep at 900 × 1,600 had GPU median 0.84 ms, p95 1.90 ms and max 10.67 ms.

The important change at 60 Hz on fast displays was a minimum 16 ms presentation duration. The first test had many alternating 8.33 and 25 ms gaps despite averaging 60.04 fps. The two repeats improved spacing, with occasional misses still present. Leave 60 as the default. The 120 Hz path is unchanged. The longer Mac result is below. Phone performance remains open.

### Repeated climbs

**The M3 Pro averaged 59.81 fps over 96 successful climbs. Frame spacing still needs work.** The 60 Hz run at 1,206 × 2,622 completed between 22:26 and 22:47 GMT. Its 96 × 12.5 s of simulated climbing gave 20 minutes of active play. The test waited 0.4 s at each finish. The report excludes intervals between climbs. [Per-climb data](../Captures/Measurements/Endurance-60/climbs.csv) · [Per-frame records](../Captures/Measurements/Endurance-60/frames.csv).

| M3 Pro measure | Whole run | Last five minutes of climbing |
| --- | ---: | ---: |
| Mean rate | 59.811 fps | 59.821 fps |
| Presentation gap p50 / p95 / p99 / max | 16.67 / 16.67 / 25.00 / 33.33 ms | 16.67 / 16.67 / 25.00 / 33.33 ms |
| Gaps over 20 ms | 1,125 of 71,853 | 288 of 17,967 |
| GPU p50 / p95 / p99 / max | 6.99 / 13.32 / 15.02 / 38.49 ms | 6.86 / 13.57 / 14.92 / 33.64 ms |

The log contains 71,950 submissions, 71,949 presentation timestamps and 71,950 GPU times. No reversed timestamps. Thermal state stayed nominal in all sampled climbs. End-of-climb resident memory ranged from 239.14 to 273.59 MiB, ending at 239.19 MiB. Metal allocated size stayed at 263.14 MiB. Those counters overlap. Do not add them together.

This is a stability measurement. The observed GPU p95 exceeds the proposed 11 ms budget. The 1.57% long-gap share is a useful warning. It cannot be used as a fixed-slot miss rate. The test does not identify repeated poses or include the retry screen in the intervals. The [phone acceptance test](../12-Development-plan.md) remains outstanding.

### Leaf shader comparison

**Keep the single colour pipeline.** Test B used a function constant to separate opaque wood and paws from leaves that discard transparent pixels. Six identical camera poses at 1,206 × 2,622 showed small but nonzero changes. Between 4,127 and 8,879 pixels per pose differed by more than 4 of 255 in at least one channel. Much of the change lay in the middle third of the image.

Each timed block covered two climbs. Order was A, B, B, A at 60 Hz and B, A, A, B at 120 Hz. The original A and the experimental B both had 11 long gaps in four climbs at 60 Hz. At 120 Hz A had 30 and B had 54. All runs reported nominal thermal state. No consistent GPU improvement justified the extra pipeline. The experiment is outside the playable build. [Per-block results](../Captures/Measurements/Leaf-comparison) · [Measurement hashes](../Captures/measurement-hashes.sha256).
