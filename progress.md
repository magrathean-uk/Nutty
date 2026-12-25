# Progress

**25 December 2026, night.** Every plan for Nutty in one list, with what is done ticked. The plans themselves are the numbered chapters beside this file. [Chapter 12](12-Development-plan.md) says what comes next and wins where they disagree.

| | |
| --- | --- |
| In the game | 297 |
| In the game, but only your eyes, ears or hands can settle it | 67 |
| Tests that need a phone or somebody who plays | 29 |
| Partly there | 90 |
| Not there yet | 90 |
| Dropped, or replaced by something else | 40 |
| All that was ever planned | 613 |

How it was made: every chapter was read from beginning to end, each thing it asks for was written down, and each was looked up in the source of the game. A second reader then tried to prove the first one wrong.

- [x] means that it is in the game. **Try it** behind a tick means that it is built and tested here, and that nobody has judged it on a phone yet.
- [ ] means that it is missing, only partly there, or a test that nobody has run. The note says which.
- ~~Struck out~~ means that it was dropped on purpose.

## What you asked for on 24 and 25 December

- [x] No holding the phone still before a start
- [x] Only Start and Options on the start screen
- [x] No pauses out of nowhere, no texts about tilt
- [x] A run that speeds up fast, 2.75 to 5 m/s in 15 seconds
- [x] Nothing loads, appears or fades in while you look. The next tree stands there from the beginning
- [x] Trees that are never straight, five kinds of tree, bark that varies
- [x] Shadows that move with the wind
- [x] Sun rays, soft glow, a wide range of light
- [x] Ray tracing and mesh shaders where the hardware makes them cheap
- [x] A whole year with rain, fog, ice and snow, and footmarks in the snow
- [x] A recorder in the phone build that keeps every picture's times, every event and short films of what goes wrong
- [x] Hard that is hard · **try it**. *A model player with your reactions lasts about a minute and a half.*
- [x] Larger finds that glow · **try it**
- [x] A rare fireball that burns through every branch, a squirrel on fire, singed fur that grows back · **try it**
- [x] Trees with a rugged outline, on the start screen too · **try it**
- [x] Options without glitches, and without holding the picture up · **try it**
- [x] A squirrel like a real one: slim body, deep red coat, white belly, light through the hair · **try it**
- [x] A start screen like a photograph, in every season · **try it**
- [ ] A steady 60 pictures a second on the phone · **partly**. *Up from 44.6 to 58.6, measured at 18:00 on 25 December. On the Mac the places that were dearest since then cost 8 to 11 % less, and the phone has not been measured again.*
- [ ] Apple TV. *Waits until you say so. It still compiles and passes its tests.*

## The order of the plan

- [x] **A1** Past the finish
- [x] **A2** Hearts and acorns
- [x] **A3** The next tree
- [x] **A4** No end
- [x] **B1** One real fork. *Limb and trunk share one skin at the joint since tonight.*
- [x] **B2** Leaves and hair that move on their own
- [x] **B3** All forks, all trees
- [x] **C0** Nothing appears in sight
- [ ] **C** On the phone: a steady 60, then 80, with 120 optional · **partly**
- [x] **D** Variety: leaning and storm-damaged oaks, pine, birch, cherry, beech, three paces, the view from behind
- [x] **E** Living wood: day and night, a year of weather, a robin, a bumblebee, a second squirrel, a pine marten
- [ ] **F** Apple TV with real hardware, more iPhones, store material. *Not without your word.*

## What only you can do

- [ ] Have the newest state put on the phone. *The phone has the build of 19:56. The new coat, body, start screen, limb joints and cheaper weather came after it.*
- [ ] Play it for ten minutes on hard, from behind. The recorder keeps the frame rate, the heat and every hitch
- [ ] Say whether hard is hard, whether the fire is worth waiting for, and whether steering feels right at full speed
- [ ] Listen: steps, wind, fire, owl and dawn, on the speaker and on headphones
- [ ] Say when Apple TV may begin

## Started and put aside on 25 December

- [ ] Leaves at their true size, on twigs, instead of large ones in clumps. *Begun, not joined. Kept in the local ref `refs/snap/L-spray`.*
- [ ] Bark with grain and fine cracks between the furrows. *Begun, not joined. Kept in the local ref `refs/snap/P3-grit`.*
- [ ] The last run of the weather proof over 160 woods. *Before it, 3 of 26.8 million checks at the standard pace failed, all from a boost that ran out just before a row. The test now tells those apart; the hard pace was not proved to the end.*

## What is worth doing next, best first

- [ ] Read the recorder after that run, and make the places dear on the phone cheaper until fewer than one picture in a hundred comes late
- [ ] Life in the animal: breath, blink, ears that turn, whiskers, a tail that follows. *A brief for it is written.*
- [ ] Limbs that bend under the squirrel's weight and creak because of it. *Chapters 7 and 8 ask for it in a dozen places, and it is the largest thing still missing.*
- [ ] Rain drops that gather, hang and fly off a shaken coat; leaves that settle; snow that leaves a patch where it slid off
- [ ] Trees that also climb differently: tiers of a pine, narrow forks of a birch
- [ ] Animals that care more about season and weather, and are heard where they are
- [ ] A smaller app. *The pictures and sounds take about 270 MB.*

## Every plan, chapter by chapter

### [12 · The development plan](12-Development-plan.md)

53 of 76 are in the game.

**In the game**

- [x] Draw smaller, upscale, and drop detail step by step when late
- [x] Recorder that collects times, events, films and log
- [x] Footmarks in snow for each paw
- [x] Start at once, no holding the phone still
- [x] Only Start and Options on the start screen
- [x] Grown surrounding trees, forest floor and computed sky with clouds
- [x] Scanned leaves, lit from behind, moving one by one
- [x] Ivy, fungi, holes and ferns on and around the trees
- [x] Finds as strawberry, acorn, maple keys and amber resin
- [x] Endless climb with leaps, hearts, acorn trails, boost and charge
- [x] Practice oak kept unchanged for tests
- [x] Two trees to choose from in a leap
- [x] Year of seasons, day and night, rain, gusts, grip changes
- [x] Robin, bumblebee, second squirrel and marten, heard before seen
- [x] Every grown tree climbable; neutral or held turn never finishes
- [x] At least 1.1 s warning, also at speed and with boosts. *Hard and later trees deliberately give less, per Gameplay.md.*
- [x] Long runs: no drift, seeded replay identical at any frame rate
- [x] Leap stays out of the wood and lands fairly
- [x] Practise the branch you missed from the result screen
- [x] Result screen names the cause, side of branch, trees and acorns
- [x] Goals, records and coats earned with acorns
- [x] Count-in after a pause
- [x] Native system buttons on start, pause and result screens
- [x] View from behind with full animal, eyes view default
- [x] Body shadow, fur fleck, glints, sun rays and soft glow
- [x] Ray-traced tree light and live shade under the animal
- [x] Stereo and placed sound, birds quiet at night, rain heard
- [x] Tilt: 2° dead zone, full at 15°, hold then fade lost readings. *Turn cap later raised by half from 90°/s.*
- [x] 100 motion samples a second, drag without motion hardware
- [x] Steering sweep of approaches with delay and hand limits
- [x] Compare 2K and 4K bark against an 8K reference
- [x] Lifelike squirrel on the start screen and as the app icon. *Its shape and coat were redone after the plan was written.*
- [x] Three paces (Easy, Standard, Hard), each with woods laid out and proved
- [x] Wet fur: darker streaks and beads of water
- [x] Hair that parts and bends in the wind
- [x] Wind that is heard before it arrives and pushes the squirrel

**In the game, and waiting for your eyes, ears or hands**

- [x] Make Hard much harder, proved climbable at every pace · **try it**. *Owner judges the pace.*
- [x] Larger, glowing things to collect that light the bark · **try it**
- [x] Rare fireball: burning squirrel, breaking limbs, singed fur regrowing · **try it**. *Fire sound not yet listened to.*
- [x] Crisp bark outlines on trunk and limbs, start screen too · **try it**
- [x] No glitches or held picture when changing Options · **try it**
- [x] No unprompted pauses and no texts about tilt · **try it**
- [x] Run speeds up fast to 5 m/s, bounding gait, stronger steering · **try it**. *Steering strength is for the owner.*
- [x] Real-life red squirrel with jointed arms, claws, fur and spring tail · **try it**. *Shape, pose and coat were made anew on the evening of 25 December.*
- [x] Five kinds of tree, deep bark, bent trunks, natural limb joints · **try it**
- [x] Slippery moss, clear ice and wet leaves that look real · **try it**
- [x] One consistent light, shade and air; warm dusk, readable night · **try it**
- [x] Nothing appears in sight and no late frames · **try it**
- [x] Tilt turns the way the hand means; quick retry works · **try it**
- [x] 120 Hz option really shows about 120 pictures · **try it**
- [x] Phone stays awake during controller runs · **try it**
- [x] Haptic taps for hit, landing and break, never for grazes · **try it**
- [x] Remove bark and moss smear under the branch · **try it**. *The joint work is finished and joined. Whether the smear has gone needs a look.*

**Tests that only a phone, or somebody who plays, can run**

- [ ] Is the endless climb fun for five minutes and fair? · **a test for the phone**
- [ ] Judge wood sound on the phone beside the alternative mix · **a test for the phone**. *Swap decision is the owner's.*
- [ ] Moving paws, joins, leaves and bark look real beside references · **a test for the phone**
- [ ] Owner decides which view a new player sees first: through its eyes or from behind · **a test for the phone**. *Eyes is the default until the owner has tried both.*

**Partly there**

- [ ] Hold a steady frame rate on the iPhone, no 25 FPS drops · **partly**. *Much better; about 3% of pictures still late.*
- [ ] 60 baseline: CPU 5 ms, GPU 11 ms, at most 0.1% missed · **partly**. *Limits not yet met.*
- [ ] 80 Hz on iPhone, then 90 and optional 120 · **partly**. *80 and 120 built, unproven; no 90.*
- [ ] Simulate 1,000 consecutive leaps for drift, repeated pickups and score errors · **partly**. *250 of the 1,000 that the rejection table asks for.*

**Not there yet**

- [ ] Play the newest build on the phone and act on findings. *The recorder keeps the numbers. Needs you.*
- [ ] Apple TV with real controller and remote, checked on hardware. *Waits; owner wants no TV work yet.*
- [ ] More iPhones checked, including a standard iPhone 13
- [ ] Ten minutes of heat and frame rate on the phone. *Recorder is ready to capture it.*
- [ ] Try leaning on a folded and open iPhone Duo. *Only if a device is at hand.*
- [ ] Friends' marks. *Would need a service and the owner.*
- [ ] Tilt by position instead of rate, only if players overshoot. *Conditional on phone play.*
- [ ] Music. *Marked later; nobody has asked.*
- [ ] Bark shadow table, 16 directions on one patch, on phone. *Polish, marked later.*
- [ ] Own scans of a fork and own recordings, if models fall short. *Recordings need the owner.*
- [ ] Model shapes from the woodland library's branches, leaves and coats. *Trees are grown procedurally instead; may be unneeded.*
- [ ] Friends try the first fork without help. *Needs the owner.*
- [ ] Film hand-to-picture delay, 100 ms or less at p95. *Needs a high-speed camera.*
- [ ] Twenty-minute phone run logging percentiles, heat, memory; run twice. *Tools exist, run not done.*
- [ ] Put the latest joined work (limb joints, new body shape, cheaper ice) on the owner's iPhone. *The phone has the build of 19:56 on 25 December.*

**Dropped, or replaced by something else**

- ~~Store material~~. *Nothing goes to the App Store.*
- ~~MetalFX Temporal trial~~
- ~~Fix the hidden first fork's shape and approach~~. *Endless trees replaced the practice oak for players.*
- ~~The remaining AIRR research: GPU speed, fitted wrist, loading test and six larger studies~~. *The six larger studies are parked rather than refused.*

### [4 · The game](04-Nutty.md)

47 of 64 are in the game.

**In the game**

- [x] Endless main climb, tree after tree until hearts run out
- [x] Keep the 18 m oak for practice and performance testing. *Taken off the start screen on the owner's word; tests only.*
- [x] Automatic first-person portrait climb; tilt round trunk; neutral holds the line
- [x] Acorn trails of three to five, whole trail earns one extra
- [x] Separate acorn best
- [x] Acorns with real cups, shells, contact shadow and rising shell tap
- [x] Heart restores one; counts as acorn at full health; soft double beat. *A wild strawberry replaced the red seed pair.*
- [x] Speed pickup: 1.25x, eased, refreshes without stacking, live steering. *Lasts about two seconds, per chapter 12; Hard uses 1.32x.*
- [x] Branch breaks with torn wood, chips and crack; trunk intact, no combat. *How it sounds is still unheard by the owner.*
- [x] Three hearts; scrape slows; direct hit costs one; zero ends run. *Hard has two hearts.*
- [x] After a hit, slip below the branch, show open side, leave steering time
- [x] Quiet screen: metres, hearts, small Speed mark, brief acorn tally. *No Fireball mark; the burning squirrel shows it.*
- [x] Pause freezes all; resume settles tilt, counts in; quick retry
- [x] Old oak best stored apart from endless records per difficulty
- [x] Previous best tick beside height readout as it approaches
- [x] Final result: cause, metres, prior best, trees, acorns, one-tap retry. *On a new record it says New best, not the prior figure.*
- [x] Tilt default: Start tap, usual hold, 2 degree dead zone, full at 15. *Steering is now 1.5 times stronger.*
- [x] Thumb drag option, release brakes, playable without motion sensors
- [x] Steering sign kept through seam, jump and landing; calibration preserved
- [x] Chase view: chest near 65 percent height, whole animal, tail clear
- [x] Camera icon switches views, waits for clear bark, cancellable, remembered
- [x] No forced cuts; Reduce Motion steadies camera, bob and switching
- [x] Old spreading, leaning and storm-damaged oaks
- [x] Pine and birch after oak, each with own bark and look. *Cherry and beech added too.*
- [x] Chestnut coat, cream chin and dark feet
- [x] Grip follows local bark and weather
- [x] Destination trunk seen at least 1.5 s before the last choice. *Next tree stands there all the way up.*
- [x] A faster optional gap line, easier way always available. *Built as the bolder leap.*
- [x] Hind feet push and the receiving tree bends on contact
- [x] Prepare next landing ahead; never run out of wood. *Two trees grown ahead; no separate spare connection needed.*
- [x] Vary time on tree, lean, species, direction and branch clusters
- [x] Score only fresh supported metres, kept across trees
- [x] Easy, Standard, Hard chosen before starting, same physics, proved fair
- [x] Familiar opening, then harder patterns; fresh seed per run, fixed for tests
- [x] Ration hearts so ignoring branches eventually ends the run
- [x] Practise that branch, with path strip; nothing counts
- [x] Challenges offered one at a time between runs
- [x] Acorns unlock natural coat variations
- [x] New stretches: wet oak in shadow and frost on high limbs
- [x] Choose a line: acorn trail bends away from the easier gap, and the safe way stays open without it. *How readable the choice is needs a player.*
- [x] Crossing carries score, hearts, fire, pace and tilt neutral, with no results screen, loading break or jump button
- [x] Every transfer has reliable support; missing an optional reward never causes a fall
- [x] Long run gets harder: teach a turn and a return, then tighter and more varied rows while keeping time to react. *Whether the curve feels right is for the owner.*

**In the game, and waiting for your eyes, ears or hands**

- [x] Solid branch collars and open bark readable; leaves never cost a hit · **try it**. *Leaves have no collision; readability needs the owner's eyes.*
- [x] Pickups recognisable by shape when muted or in greyscale · **try it**
- [x] Eyes view: claws at corners, branch dominates, slight bob, no roll · **try it**. *Built; the look needs the owner's eyes.*
- [x] Thumb drag: keep system gestures clear and test small movements near the screen edge · **try it**

**Tests that only a phone, or somebody who plays, can run**

- [ ] Test the tree in motion for paw, furrow and broken-light faults · **a test for the phone**
- [ ] Check drift, reversal, reclined play and both hands · **a test for the phone**
- [ ] Test fairness muted, on wet bark, snow and bare crowns · **a test for the phone**. *Rules proved; muted and visual judgement need a player.*
- [ ] Check practice helps players, else drop the screen · **a test for the phone**

**Partly there**

- [ ] Speed shown by winged seeds, faster footfalls, air and a shrinking mark · **partly**. *Mark is a static wind icon; it does not shrink.*
- [ ] Keep the lens stable during speed · **partly**. *The view widens a little with speed. With Reduce Motion it does not.*
- [ ] Aim near 90 fps, try 80 on ProMotion, keep 60, physics 120 Hz · **partly**. *Steps are 60, 80, 120; phone measured 58.6.*
- [ ] After landing, at least one second of clear climbing · **partly**. *Every row has its full warning, but nothing guarantees a second of clear climbing first. By calculation (not measured), on later standard and hard trees the first row comes into view about 0.6 to 0.8 s after landing.*
- [ ] Lifetime records: metres, trees crossed, acorns, clean dodges, hits, clean stretch · **partly**. *No clean-dodge, hit or lifetime tree counts shown.*
- [ ] Carry direction and speed across the join · **partly**. *Side and warmth carry over. Running speed restarts at 0.6 m/s (1.8 after the bolder leap) and recovers in about a second.*

**Not there yet**

- [ ] Each species changes the line: pine tiers, birch narrow forks and turn limit. *Kinds differ in picture only; layout and radius are shared.*
- [ ] Cross by rising limb or broad overlapping bough, running paw by paw. *Every crossing is a scripted leap off the broken top.*
- [ ] Physical flight: wind acts, pull-ups or lower catch decide the outcome. *Flight is scripted and always lands.*
- [ ] Woodland rising and dipping along a hillside
- [ ] Optional Game Center friends' marks by the height readout. *Needs the owner.*
- [ ] Another squirrel species after its movement has references. *Marked as a later idea.*
- [ ] New stretch of old fire-scarred wood with its own grip and sound

**Dropped, or replaced by something else**

- ~~Fireball held as one charge for next hit; spare becomes an acorn~~. *Replaced by a rare burning spell that goes through every branch.*
- ~~A direct hit cancels Speed and takes a heart~~. *A hit during boost now costs only the boost.*
- ~~Offer recentering while paused; pause on motion loss~~. *Resume finds neutral itself; lost readings never pause.*
- ~~Warning minimums 1.3, 1.1, 0.9 s and paces 0.8, 1.0, 1.15~~. *Owner found it too easy; Standard and Hard are now tighter.*
- ~~Shield for a single protected hit~~
- ~~No story, shop, paid retries or online competition early~~. *A limit, kept: none is in the game.*
- ~~First minute: a transfer near 24 m and two or three trees within a minute~~. *The owner found the trees too short and the leaps too many. A tree is now about 175 to 195 m.*

### [5 · iPhone and Metal](05-iOS-Metal.md)

38 of 64 are in the game.

**In the game**

- [x] Native Swift and Metal app for portrait iPhone, iOS 17 or later
- [x] Metal 4 where supported, original Metal path kept for comparison
- [x] Read screen's rate at start, resume and screen changes; ProMotion opt-in
- [x] One display clock with preferred frame range, never two
- [x] Adaptive 60, 80, 120 rate, stepping down on trouble or heat. *Behind the 120 Hz option.*
- [x] Never fake 90 fps by skipping refreshes
- [x] On late or hot phone give up distant detail first, keeping bark, paws, gap. *Gives up rays, relief, finery, then samples.*
- [x] Fixed 120 Hz simulation, events identical at every display rate
- [x] Timestamped Core Motion gravity tilt, lightly smoothed, correct sign
- [x] Drag steering mapped to the same signed demand
- [x] Pause on interruption, rebase clock and neutral, resume deliberately
- [x] First-person default with chase view, one shared steering frame
- [x] View switch waits for clear path, blends, cuts with Reduce Motion. *0.6 s blend instead of 0.25 s.*
- [x] Keep squirrel's full shadow and contact shade in both views
- [x] Receiving tree loaded ahead, frame carried across gap without flipping steering
- [x] Long run bounded: per-tree local frame, running metres, rebase
- [x] Swept collision that handles the angle seam once
- [x] One height field for geometry, contact and normals; baked bark and moss
- [x] Layered forest with near, far silhouettes, leaf light and shared wind
- [x] 8K material masters, smaller sizes derived in linear light
- [x] ASTC compressed textures with mipmaps, linear data maps
- [x] Local moving sun shadow, 1536 square, stable, blended into crown shade. *16-bit depth, wider reach than 3 m.*
- [x] Cull crowns and clusters, keep off-screen shadow casters
- [x] Opaque pass, limited alpha foliage, alpha-to-coverage with multisampling
- [x] Precompiled pipelines, reused buffers, sections prefetched, no hitches. *3 in 100 phone pictures still late.*
- [x] Interface drawn at output resolution, outside scene exposure
- [x] Half precision for colour and lighting, precise transforms and contact
- [x] Bounded GPU precipitation, wet shading, snow edge and footprints
- [x] Separate random sequences for simulation, effects and sound
- [x] Four samples by default, two when late or hot, tile memory only
- [x] Spatial upscaling fallback from a smaller internal picture. *Own lens enlarger; MetalFX spatial is opt-in.*
- [x] Wildlife: one nearby animal, never affecting landings or course
- [x] Log presentation times, missed slots, percentiles, heat and memory
- [x] One frozen, reproducible course (18 m practice oak), with a full turn to test the seam
- [x] Native settings and accessibility. *VoiceOver on the phone was not seen recorded.*

**In the game, and waiting for your eyes, ears or hands**

- [x] Feet, spine and tail posed by contact on the moving surface · **try it**. *Owner's eyes decide whether paws skate.*
- [x] Full animal with skinned joints, claws, fur and moving tail · **try it**
- [x] Contact sounds at simulation times, haptic on landing, none only audible · **try it**. *Needs ears and hands.*

**Tests that only a phone, or somebody who plays, can run**

- [ ] CPU p95 within 5 ms, per-system CPU and GPU budgets · **a test for the phone**. *Recorder collects times; no CPU verdict recorded.*
- [ ] Twenty-minute warm acceptance run on the phone, day and night · **a test for the phone**. *AUDIT_SECONDS harness exists.*
- [ ] Tilt and touch to visible steering within 100 ms p95 · **a test for the phone**. *Needs high-speed filming; not measured.*
- [ ] Visual comparisons: no shimmer, sliding bark or false shadow · **a test for the phone**

**Partly there**

- [ ] Offline first: best result, settings and versioned replay stored locally · **partly**. *Best results and settings are stored. A replay is not stored in normal play, and its header carries no build version. A first launch in aeroplane mode is not recorded.*
- [ ] Aim near 80 to 90 fps on the iPhone, visually identical · **partly**. *Phone shows 58.6 at 60; 80 not demonstrated.*
- [ ] Slow the idle menu · **partly**. *Pause, result and Reduce Motion screens run at 30. The start screen, which is the idle menu, is not slowed.*
- [ ] Replay across 30 to 120 Hz, with particle levels, comparing water, snow and sounds · **partly**. *Tick replay exists; no particle-level or rate-schedule comparison found.*
- [ ] Warning of 1.3, 1.1 and 0.9 s before last avoidance input · **partly**. *Easy and usual woods match; owner asked harder, shorter warnings later.*
- [ ] Cue at least 24 pt, unoccluded, readable 1.5 s before route choice · **partly**. *Screen-size check on practice oak only; endless woods and people untested.*
- [ ] Surface coordinates on bent, tapered trunk with arc length and transported frame · **partly**. *Bends are drawn; rules keep a straight 30 cm cylinder.*
- [ ] Optional leap with gust, forecast range and contact momentum into wood · **partly**. *Bolder leap exists; no grip or branch-velocity forecast or wood momentum found.*
- [ ] Compare 2K and 4K bark, plus a denser patch by the paw · **partly**. *The denser grain near the paws is built. The 2K against 4K bark comparison in the same turn is not recorded.*
- [ ] Weather simulated on CPU, patch changes stored by branch identity · **partly**. *Weather follows metres and seed; no accumulating per-branch patch state seen.*
- [ ] GPU p95 within 11 ms at 60 fps on the phone · **partly**. *Measured p95 18.5 ms, median 14.0.*
- [ ] Optional dynamic resolution steps with slow recovery · **partly**. *Phone uses fixed 1.9 million points; adaptive scaling opt-in.*
- [ ] Compare anti-aliasing and scaling paths at matched GPU time on the phone · **partly**. *Four samples and the lens enlarger were chosen; no matched comparison on the phone.*
- [ ] Measure the cost of sound by running with the full mix and with the engine off · **partly**. *No run of the game with the audio engine disabled was seen.*
- [ ] Diagnose with Instruments, Metal HUD and GPU capture; check memory over repeated retries · **partly**. *The game's own recorder is built. No Instruments or GPU capture record was seen.*

**Not there yet**

- [ ] Compare Metal 4 and original paths on the same phone. *NUTTY_METAL=legacy switch exists.*
- [ ] Visible tilt delay checked at every rate switch
- [ ] Tighter budgets for 80 and 90 fps
- [ ] Lower-end comparison on iPhone 13 or 16 Pro. *Only iPhone 17 Pro Max used.*
- [ ] Compare fixed 60 and 80 fps on the same dry oak on a ProMotion iPhone. *Chapter 12 keeps 80 after a steady 60.*
- [ ] Compare vertex skinning with one shared deformed buffer for shadow and colour
- [ ] Mip maps with leaf coverage checks and filtered normal variance for highlights. *Mip maps themselves are built.*

**Dropped, or replaced by something else**

- ~~Hollow study with simulated acorn, bedding and shaft of light~~
- ~~MetalFX Temporal with motion vectors if native too slow~~
- ~~Keep Apple TV at its supported output~~. *Apple TV waits on the owner.*

### [6 · Making the woodland look real](06-Photorealism.md)

43 of 63 are in the game.

**In the game**

- [x] Trunk shaped with lean, oval section, taper and irregular growth ridges. *Rules still use a straight 30 cm cylinder.*
- [x] Real raised plates, seams and knot edges within reach, cutting the outline. *Whether it reads as real is for the owner's eyes.*
- [x] Claws, visible bark and shadow use the same source heights
- [x] Grain wraps knots, moss gathers in sheltered folds and thins on high points
- [x] Twigs and separate crowns at true depths, parallax, receiving tree before take-off
- [x] One gust crosses the crown; limbs yield slowly and twigs follow
- [x] Folded near blades, simpler far leaves, group motion at distance, shadows moving alike
- [x] Leaves behave under Reduce Motion and pause, with obstacle gaps unchanged
- [x] Physical scale in metres for meshes, collision, camera and light. *Finds were enlarged on the owner's request.*
- [x] Inspect at phone size and full resolution, with effects switched off separately. *The reviewing itself happens on the phone.*
- [x] Oak material from common height field with cavity, normals, roughness, filtered by distance
- [x] Layered moss with tufts and fine backlit tips, never green fur
- [x] Leaf blades with midrib, curl, tears, ageing, vein-shaded two-sided transmission
- [x] Coat solid beneath, fur tufts rooted to skin, darker roots and pale underside. *A smooth band under the jaw remains, per chapter 12.*
- [x] Tail and long hairs lag and settle, led by the tail base. *Simulated hair guides were dropped in chapter 12.*
- [x] Eyelids, wet eye with sky reflection, muzzle hairs, curved claws and pads
- [x] Acorn with glossier nut, rough scaled cup and stalk
- [x] Own or properly licensed scans, with source and processing notes kept. *Own scans of a real fork wait.*
- [x] Representation by projected size: mesh, then maps, then filtering; stable crown groups
- [x] Collision and contact unchanged when render resolution drops
- [x] One world-space sun with a 1,536 texel-snapped near shadow map. *The sun now moves through the day.*
- [x] Small contact shadows under paws and animal
- [x] Canopy dapple that moves with wind; crisp paw shadow beside soft crown patches
- [x] Baked indirect light round routes and crossing, sampled where branches are. *Rays per tree replace the planned probes.*
- [x] Cheap distance haze with sun lobes, keeping near silhouettes clear. *Rising mist challenge boundary is not part of the game.*
- [x] Wet coat in narrow clumps, beaded and flattened
- [x] Snow depth, lasting paw prints and ice highlights with clear edges. *Look to be judged on the phone.*
- [x] Spring, summer, autumn and winter crowns with matching shade; overcast softens sun
- [x] Dusk blends smoothly, sun fades before moonlight, one shadow map
- [x] Heard gust reaches the next crown as its leaves move. *Timing by ear still to check.*
- [x] Wide view with forepaws low, opening sharp; chase keeps tail and head
- [x] Linear light, film colour transform and one display transfer. *Analytic film curve instead of a 33-cube table; HDR added.*
- [x] Slow exposure that a passing leaf cannot pump
- [x] Restrained glow, rim-only motion blur, faint grain, no chromatic fringe

**In the game, and waiting for your eyes, ears or hands**

- [x] Photographic look at normal speed, paused and orbiting, keeping a squirrel's scale · **try it**. *Newest build's look is the owner's to judge.*
- [x] Branch collar as one continuous surface, readable early, with no pinch or pipe join · **try it**
- [x] Leaves pinned to stalks, each with own stiffness, delay and twist; no synchrony · **try it**. *Built; the 20-second three-leaf rejection test needs eyes.*
- [x] Bark never slides when bending, repeats visibly or has painted-black cracks · **try it**
- [x] Flowing highlight and shadowed backlight on fur, without rim glow or sparkle · **try it**
- [x] Night: cool skylight, moonlit edges, dark bark and fur still distinct · **try it**
- [x] Fork, route and landing readable in moonlight on a dim phone · **try it**
- [x] Pine, birch against snow, bare twigs and visitors stay distinct and consistently lit · **try it**
- [x] A gust stirs and parts the longer hair at the wrist while the claws stay anchored · **try it**. *Whether the undercoat visibly shows needs a look on the phone.*

**Tests that only a phone, or somebody who plays, can run**

- [ ] Film-reference tests: climbing, stretching, landing and sky gaps at speed · **a test for the phone**. *Acorn and hollow references are dropped.*
- [ ] Accept by stills and motion on the phone, preserving 60 frames per second · **a test for the phone**. *Newest build not yet measured.*

**Partly there**

- [ ] Dry tip rattles late, wet leaf hangs heavier and returns slowly · **partly**. *Late rattle built; wetness changes shading only, not leaf motion.*
- [ ] Autumn leaves detach, tumble and tick against wood · **partly**. *Falling leaves drift outside the trunk; no detaching from twigs or tick.*
- [ ] Leaf rustle grouped by twig · **partly**. *Rustle follows the gust at the player's place, not single twigs.*
- [ ] Moss compresses under paws, parts at the edge and recovers slowly · **partly**. *Press follows paw lift; no timed slow recovery seen.*
- [ ] Toes fold and splay, soft pads compress and grip releases in sequence · **partly**. *Finger poses built; no soft-tissue compression seen.*
- [ ] Detail transitions with 20% hysteresis and blending, no visible pops · **partly**. *Distance fades and pop checks; no 20% hysteresis found.*
- [ ] Prefiltered environment and energy-conserving gloss lookup, broader far highlights · **partly**. *Analytic gloss and sky reflection; no prefiltered environment or lookup.*
- [ ] Warm bounce from sunlit chest under muzzle, gone in shade · **partly**. *General ground light only; no chest bounce found.*
- [ ] Rain wets bark: ridge highlights, damp pores linger, drops and running water · **partly**. *Wet bark, shine and a running film are built. Missing: rain drops gathering under edges and falling, and pores that stay damp after the film has drained (dim and shine both follow one wetness value).*
- [ ] Snow patch and clump visibly leaving a limb · **partly**. *Falling clumps and their sound are built. Missing: a patch that appears on the limb as its load leaves.*
- [ ] Near leaves keep identity: matching shadows, resting side, claw reveals bare patch · **partly**. *Wet leaves lie on bark; claws do not move them.*

**Not there yet**

- [ ] Locked staged comparison: shape, then relief, then light, also in grey. *A one-off art method; later work has overtaken it.*
- [ ] Metric ruler authoring scene checking paw, claw, acorn, plate and leaf
- [ ] Calibrate light using grey sphere, glossy sphere and white bark
- [ ] Tail wets first on exposed side; droplets fly off on a shake
- [ ] Compare with photographs of real oak dry, wet and drying
- [ ] Six matched moonlight views, with twig, shadow, leaves and sound checked
- [ ] Night reference photographs and a matching night recording. *Own recordings would need the owner.*

**Dropped, or replaced by something else**

- ~~Paired high-sample offline and iPhone renders of the same views~~. *Chapter 12: offline pictures check positions, not the look.*
- ~~Hollow close-up: lit interior, bedding, acorn inspection, dust beam and specks~~. *Covers hollow materials, fill light and focus change too.*

### [7 · Weight, grip and flight](07-Physics.md)

29 of 45 are in the game.

**In the game**

- [x] Near miss clears the branch even if outer fur brushes it
- [x] Swept body and hits on a fixed 120 Hz step
- [x] Practice oak kept unchanged as the control course
- [x] Pickups swept in surface space, taken once each. *Finds are counted before a hit, not obstacle first.*
- [x] Recovery: catch on bark, slide clear below the branch, then resume
- [x] Bounded speed ramp; gait, warnings and hits use actual travel
- [x] Fire breaks the blocking limb at contact, leaving stump and flying pieces
- [x] Tree change keeps steering sign, health, fire and height; score frozen
- [x] Stable body path with separate local contact relief for four paws
- [x] Whole animal stays coherent and casts shadow in both views
- [x] Squirrel to real scale: 21 cm body, 18 cm tail. *The 0.28 kg mass is used nowhere; there is no dynamics.*
- [x] Grip differs on wet, frozen, mossy and snowed bark
- [x] Snow takes paw prints and crust breaks audibly. *Shed clumps and conserved snow mass not checked.*
- [x] Soft tail tips brush past; only a solid hit dislodges grip
- [x] Tail of 8 to 12 segments with weight, kept out of bark
- [x] Loaded paw drifts under 2 mm on the bark
- [x] Same tick, outcome and score in both views
- [x] Impossible routes fixed by spacing, never by changing gravity or reach
- [x] Wind pushes the squirrel as a small mechanical influence. *Only in the endless run, and it fades as the player steers.*
- [x] Stride advances by distance travelled, a scramble turning into a longer bound. *The bound follows speed, not limb width, since there is no walking on limbs.*
- [x] Previous and current pose interpolated so a planted paw stays on the wood

**In the game, and waiting for your eyes, ears or hands**

- [x] A turn starts at the front paws, then shoulders and hind feet push round · **try it**. *Built in pose; side-view weight needs eyes.*
- [x] Moss compresses under the paws, with matching contact shadows · **try it**. *No history of patches kept; look needs eyes.*
- [x] Ice gives slips, claw scratch and its own hard sound · **try it**. *Judge by ear.*
- [x] Wind heard first, one gust moves leaves, hair and sound · **try it**
- [x] Paws catch first, elbows yield, shoulders then hindquarters follow · **try it**
- [x] Contact sounds follow material, force and slip; footfalls stop in air · **try it**
- [x] One haptic for the landing or hit, never repeated on resume · **try it**
- [x] No visible daylight under a load-bearing claw · **try it**

**Tests that only a phone, or somebody who plays, can run**

- [ ] Review side, rear and phone views for weight, repetition and floating · **a test for the phone**
- [ ] 60 pictures a second baseline and 120 target · **a test for the phone**

**Partly there**

- [ ] Same strikes and height at any display rate, with injected stalls · **partly**. *The fixed step makes outcomes independent of display rate by construction. I found no test that compares strike ticks or height across display rates with injected stalls, and 90 Hz is not tried.*
- [ ] Limbs bend under load, travel growing towards the tip · **partly**. *A timed landing shake and wind sway exist, and chapter 12 calls flexible limbs partly built. No limb bends from the animal's load or contact force.*
- [ ] See the receiving place and choose the crossing before the edge · **partly**. *Acorn string offers a bolder landing; no predicted landing range.*
- [ ] Real flight under gravity, no mid-air steering of the mass path · **partly**. *Eased and scripted; letting go of bolder leap changes path mid-air.*
- [ ] Coat and ear tips follow through after the body stops · **partly**. *Hair bends in wind; ears flick, no spring lag.*
- [ ] Falling leaves drift and settle on real surfaces, clear of sightline · **partly**. *They fall and wrap round; no settling.*
- [ ] No bone length change over 1 per cent, no knee or elbow flips · **partly**. *First-person arms hold 1%; full animal stretches limbs.*
- [ ] Weather sweep tests of slip onset and snow load · **partly**. *Slips tested; no snow load or bend.*
- [ ] Bough creak driven by changing strain · **partly**. *Triggered by gust rustle on a timer of 9 to 24 s, not by strain from load or landing.*

**Not there yet**

- [ ] Obtain side and rear motion reference for near-vertical climbing gait. *No such reference found in the repository.*
- [ ] Loose wet leaf can shear and move under the paw. *Wet leaves only make a slick patch with sound.*
- [ ] Branch spring calibration and static and impulse bend tests
- [ ] Snow, water and leaf mass change how a limb bends
- [ ] Acorn carried in the jaw and set down among nuts. *Chapter calls it a later study.*

**Dropped, or replaced by something else**

- ~~Contacts and reach follow the changing trunk cross-section~~. *Only the picture follows bark relief and bends.*
- ~~24 m example with a lower catch and repeat ridge visits~~
- ~~Active body with momentum, separate chest and pelvis, muscle limits~~. *Poses are computed, not simulated.*
- ~~Coupled contact solver with impulses, energy checks and 240 Hz reference~~
- ~~Separate pad, claw and hind-push forces; slips when purchase is removed~~
- ~~Bench-test pads and claws on real oak samples to set grip~~
- ~~Dry offshoot damaged by joint load, cracking and breaking once~~. *No load-driven damage history.*
- ~~Leading paws take new wood while trailing paws push off old~~
- ~~Undershoot pull-up, overshoot braking, low catch and genuine miss~~
- ~~Numerical flight test within 2 mm, branch speed added once~~. *The 2 mm ballistic test and the branch-speed check apply to a simulated leap that was not built, matching the dropped state of index 35.*
- ~~Tail motion turns the body by conserved angular momentum~~

### [8 · Woodland sound](08-Woodland-sound.md)

28 of 67 are in the game.

**In the game**

- [x] Fresh step sounds with many takes, no recent repeats, varied by moss depth. *12 hand and 8 foot gestures; synthetic from four recorded wood hits.*
- [x] Light plant sounds: soft pad, claw clicks, moss softens, plate rattles, crumbs
- [x] Impact weight follows lost speed; blunt catch, claw slide, fresh bite, no split
- [x] One snap per break, then chips and falling debris, no second snap
- [x] Acorns tap like shells and a heart gives two soft beats
- [x] Footfall spacing follows travel and passing air grows with speed
- [x] Gust heard coming, moving across the crown, before nearby leaves stir
- [x] Footfalls stop in flight, wind carries on, landing announces new wood
- [x] Fur brush on a near miss, side chosen, no artificial whoosh
- [x] Pine and birch sound different, switching material across the leap
- [x] Dawn, day, dusk and night soundscapes with sparse calls and owl reply. *Owl and several birds are synthesised.*
- [x] One clock drives light, wildlife and sound; ambience continuous across retries
- [x] Squirrel's breathing after effort is heard
- [x] No music, no constant cricket, no repeated loud calls or landing thumps
- [x] Rain layers: crown, near drops, downpour, lingering drips, at surface rate
- [x] Wet bark, moss and fur soften scrapes and squelch under load
- [x] Wind blends exposed and sheltered air, leaves and twigs by position
- [x] Listening point at squirrel's head in both views, turning smoothly
- [x] Sound delayed by distance at 343 m/s, applied once
- [x] Mix keeps headroom, eases leaves gently, no pumping; aims -18 LUFS. *Loudness on the phone not yet heard.*
- [x] Ambient audio category respects Silent and allows other audio
- [x] At most four wildlife voices, no duplicate call or warning sting. *Robin, bee and visitor have their own players.*
- [x] Robin sings varied phrases from a perch and breaks off when approached
- [x] Fire sounds: catching light, crackle and pops, roar, bursting limbs

**In the game, and waiting for your eyes, ears or hands**

- [x] Pickups stay audible on the phone speaker and leave room for limbs · **try it**
- [x] Visible cues for steering, gust and failing wood with sound off · **try it**. *Muted play needs the owner's eyes.*
- [x] Day and night distinguishable, same place, no audible loop seam · **try it**. *Seams checked in software; ears still needed.*
- [x] Touch feedback follows the shape of each sound · **try it**

**Tests that only a phone, or somebody who plays, can run**

- [ ] Listen through the year on the phone, contacts clear, quiet intervals kept · **a test for the phone**
- [ ] Compare speaker, mono, wired and Bluetooth for crack and paw clarity · **a test for the phone**
- [ ] Compare open, sheltered, wet and snow sounds blind on the phone · **a test for the phone**. *Hollow part of this test is dropped.*
- [ ] First listening session: near miss, scrape, hit, also muted and chase · **a test for the phone**
- [ ] Decide on the alternative wood and claw mix by ear · **a test for the phone**

**Partly there**

- [ ] Scrape follows loaded sliding speed and struck side, ending when paw sticks · **partly**. *One-shot buffer by side and strength; not driven by live sliding speed.*
- [ ] Creak driven by bend and load at the joint, settling when held · **partly**. *Nearby limb creaks in gusts on a timer; no load-driven creak.*
- [ ] Leaf fall thins with the crown; nearby blades flutter and settle audibly · **partly**. *Rustle thins; no separate falling-blade events.*
- [ ] Snow, crust, ice and thaw sounds, with packed repeat steps · **partly**. *Powder, crust, ice, slush and a packed take all play. The packed step is a random share set by the season, though. A reused print or repeated track does not change the sound, which the chapter asks for.*
- [ ] Snow muffles only nearby reflecting surfaces, never the whole wood · **partly**. *Muffling is global by snow amount, not local.*
- [ ] Seeded, repeatable audio variation from run and source, apart from gameplay · **partly**. *Offline replay repeats; live game seeds randomly.*
- [ ] Placed sounds in space, headphones spatialised, duller behind trunk · **partly**. *Speaker only turns volume down behind trunk, no dulling.*
- [ ] Events carry run, tick, source and position; each processed once · **partly**. *Only tick and time; no run or sequence identifier.*
- [ ] Contacts keep sample-exact spacing, mapped to presentation and route delay · **partly**. *Tick spacing kept; no latency mapping or late count.*
- [ ] Short sounds predecoded, long recordings streamed, nothing heavy on render thread · **partly**. *Player nodes used; long beds held in memory, not streamed.*
- [ ] Survive interruptions and route changes, dropping stale sounds · **partly**. *Rebuilds and drops late events; no pause on headphone removal.*
- [ ] Animals own their call, movement and landing sounds · **partly**. *Song, wings, bee, barks; no marten or squirrel movement sounds.*
- [ ] Measure decoded audio, decoder and engine memory · **partly**. *Decoded sample memory of the beds and contacts is measured and the contacts are bounded. Decoder, buffer and engine overhead are not measured.*
- [ ] Robin's wingbeats move with it, and twig release stays at the perch · **partly**. *The wings move away with the bird and the song stops. There is no separate twig release sound at the perch.*
- [ ] Water trickle over rough grain and drips from a saturated leaf · **partly**. *Single drops and lingering drips are built. No water trickle over bark was found.*
- [ ] Offline timing check: 5 ms contact pair keeps spacing within one sample · **partly**. *Tick spacing and attack windows are checked in software. No 5 ms pair at one-sample tolerance was found.*

**Not there yet**

- [ ] Each branch has its own identity, condition and set of recordings. *Creaks are picked from one shared pool.*
- [ ] Weakened wood ticks and cracks as damage actually grows. *Limbs break only in fire.*
- [ ] Unload and rebound has its own release creak and leaf brushing
- [ ] Branch sound test: load a fork slowly, quickly, held, with weakened twig. *No weakened twig or load sound exists.*
- [ ] Real night, owl, woodpecker and jay recordings, recorded or licensed. *Owl and drum are synthesised; no jay.*
- [ ] Droplets shaken from the coat are heard
- [ ] Record own woodland and weather sound across light and shelter. *Needs the owner.*
- [ ] Record own wood, paws and acorns at squirrel scale. *Needs the owner.*
- [ ] Keep 24-bit 48 kHz masters with permission, distance and gain logged
- [ ] Separate effects and ambience controls plus reduced dynamic range option
- [ ] Request preferred format and log sample rate, buffer and output latency
- [ ] 24-voice budget, eight spatialised, with priorities under overload. *Fixed pools far exceed 24; no priority system.*
- [ ] Audio System Trace: no glitches or overloads while holding 60 fps
- [ ] Blind wood test: eight of ten correct on speaker and headphones. *The blind test compares a loaded healthy branch and a twig separation, which are not built, so it cannot yet be run.*
- [ ] Single-crack test: hold stays quiet, one severed twig, one snap. *No damage sound exists to test.*
- [ ] Measure sight-to-sound mismatch on the phone within 33 ms p95
- [ ] Twenty-minute warm stress run with calls, unplugging, retries and stalls
- [ ] Check sound order with pickup, break, gust and landing through pause and refresh change. *ContactClock spacing is checked (SoundChecks.swift:703-716), but not this combined sequence.*

**Dropped, or replaced by something else**

- ~~Fireball: one short ember sound, no looping roar, no second hit sound~~. *Owner's burning squirrel replaced it; fire now has looping roar.*
- ~~Entering the hollow narrows outside sound and adds short wooden reflections~~

### [9 · Weather and seasons](09-Weather-and-seasons.md)

20 of 37 are in the game.

**In the game**

- [x] A dry, sunlit practice oak with a light breeze stays as the baseline. *Practice oak is test-only now.*
- [x] Four seasons on the same wood, each with its own look. *A year of 450 m to a season.*
- [x] Season and weather history set at the start, evolving during the climb. *From seed and metres, independent of the calendar.*
- [x] Scots pine keeps needles and shelter in winter beside deciduous trees
- [x] Spring shower: opening leaves, wet grooves, soft moss, drier ridges
- [x] Autumn leaf fall: loosened leaves drift down with gusts
- [x] Winter snow on ledges compresses under paws and keeps prints
- [x] Thaw drips, slush and local refreezing to ice
- [x] Test weather in daylight and by moonlight. *Day and night run through every season.*
- [x] Weather has wind direction and reproducible timeline; lee side stays drier
- [x] Slippery places are visible and audible where they are
- [x] Wet, icy or snowy bark changes grip; fissures still hold. *Options can switch the effect off.*
- [x] Bark dries gradually after a shower, ending in irregular drips
- [x] Gust is heard coming through successive crowns before it arrives
- [x] Extra weather particles never change grip, loads or results
- [x] Same inputs and weather give the same result, whatever camera or resolution
- [x] Warning, fair route and leap hold in every weather. *Proved by model players.*
- [x] Snow settles on exposed upper surfaces and clings to the weather side of the wood

**In the game, and waiting for your eyes, ears or hands**

- [x] Fuller dawn chorus on a calm spring morning · **try it**. *Built; needs listening.*
- [x] Rain sounds different on leaves and wood; rustle follows the season · **try it**. *Built; needs listening.*

**Tests that only a phone, or somebody who plays, can run**

- [ ] Warm-phone check of the full weather matrix · **a test for the phone**

**Partly there**

- [ ] A wet leaf sticks, peels under the paw, slides and falls · **partly**. *Stuck leaves slip and sound; none is peeled off or moves with the foot.*
- [ ] A cleared claw track stays visible · **partly**. *Tracks in snow only, not in autumn litter.*
- [ ] A second step in a print moves less powder and sounds packed · **partly**. *Packed sound follows the season, not the individual print.*
- [ ] Snow clumps drop, brushing lower branches with a second impact · **partly**. *Falling clumps and slide sound, unconnected; no lower impact.*
- [ ] Persistent footholds storing water, snow mass, compaction, ice and litter · **partly**. *Patches are keyed to bark height and angle and drive grip, sound and picture, and paw prints persist in snow. Missing: stored water, snow mass, ice and litter that change with what happens. Patches are fixed and scaled by the season.*
- [ ] The same gust visibly moves wood, leaves, coat and shadow · **partly**. *Ambient breeze moves them; the pushing season gust barely shows.*
- [ ] A crosswind deflects the squirrel, with no sudden shove · **partly**. *Pushes on the bark between rows, not in flight.*
- [ ] Snow and water weigh the limb down; branch sag check · **partly**. *Snow bends the fine twigs of the bare crown down in the shader (p.y -= sway*0.13*snow). Missing: any water or snow load on limbs, sag and frequency change, release rebound, and the branch check.*
- [ ] Six-case weather test matrix with matching runs, muted and Reduce Motion · **partly**. *Year and fairness checked; the six-case comparison is not.*

**Not there yet**

- [ ] Separate wind area, drip points and snow retention for each tree species. *Species differ in looks and sound only.*
- [ ] Fresh acorns only in season; winter nuts come from caches. *The same ripe acorn all year.*
- [ ] Water budget: intercepted, stored, moved between patches and conserved. *Includes the 5 g collector check.*
- [ ] Drag from relative air on leaves and branches; wind check
- [ ] Local shelter from the actual tree and crown: dry ridges under a branch collar, bright openings drying sooner than shaded pockets. *Only the lee side of the trunk is drier.*
- [ ] Loose leaves flutter, catch, collide, slide, settle and can lift again, carrying their water. *Falling leaves flutter and drift with gusts, but never hit or settle on anything.*
- [ ] Dry autumn litter crackles and shifts under a paw; a split dead twig underfoot sounds sharp and distinct. *Ambient litter and twig sounds exist, but none answers a footfall.*

### [10 · Wildlife](10-Wildlife.md)

12 of 29 are in the game.

**In the game**

- [x] Four animals: robin, carder bee, red squirrel and pine marten
- [x] The practice oak and tilt test are free of wildlife
- [x] Robin turns its head, breaks off, crouches and flaps to cover
- [x] Bee buzz travels with its flight and stops at rest
- [x] Second squirrel pauses, looks, then bounds round its far side
- [x] Squirrel mostly by day; autumn visitor carries food
- [x] Pine marten rare, mostly dusk or night, follows with its head
- [x] Feet plant and release on the actual moving support
- [x] Animal sounds stay at their source through a camera switch
- [x] Animals settle before they can react again. *Each leaves once and does not come back.*
- [x] Animals never block the line, pull the camera or collide
- [x] Climb is identical with wildlife disabled; camera turns never startle

**Tests that only a phone, or somebody who plays, can run**

- [ ] Check gaits, calls and distances against real footage and recordings · **a test for the phone**. *Robin and bee use recordings; gait needs the owner's eye.*
- [ ] Reduce encounters if they distract, mislead or cost 60 fps · **a test for the phone**. *Only play on the phone can show it.*

**Partly there**

- [ ] One noticeable reaction at a time, with quiet stretches between · **partly**. *Visitors keep apart; the bee is not coordinated.*
- [ ] At most one encounter in the first minute, sometimes none · **partly**. *The first tree always has the bramble, so robin and bee can both react.*
- [ ] Robin by day and twilight, sheltered in rain or wind · **partly**. *Night and rain handled; wind does not change its twig.*
- [ ] Robin's sound moves with the bird as it flies · **partly**. *The wing sound stays at the perch.*
- [ ] Bee at a low flowering patch, absent at night, rain and winter · **partly**. *Night, rain and winter absence work. The bee also vanishes as soon as the tree's leaves start to turn, so it is gone for most of autumn, although the plan says spring to autumn.*
- [ ] Bee lifts clear when its stem shakes, drifts with gusts, returns · **partly**. *Reacts to nearness; no drift with the gust.*
- [ ] Reactions use sight past the trunk, footfalls, vibration and weather masking · **partly**. *Distance and speed; only the robin allows for the far side.*
- [ ] Season and weather decide perch, escape path and shelter · **partly**. *Only the robin's rain shelter.*
- [ ] Robin proof: quiet versus fast pass, rain, night and muted · **partly**. *Places, residents and flight checked; no muted or comparison run.*
- [ ] Run the small proof for the bee, second squirrel and marten too, in a season where each is present and a condition where it is absent, checking feet, wings, shadows and sound · **partly**. *Squirrel and marten residency by light is checked. No presence or absence check for the bee (Bee.flies is not called by any test), and no comparison of sound against movement.*

**Not there yet**

- [ ] Robin sings more on spring mornings, less in late-summer moult
- [ ] Shorter winter outings and a protected line in showers
- [ ] Visitor squirrel's soft footfalls tied to its wood and weather
- [ ] Occasional summer daylight marten; fewer in winter; cover in wind
- [ ] Marten's restrained pad contacts and rustle. *Only the player's squirrel scolding is heard.*

### [15 · Effects and immersion](15-Effects-and-immersion.md)

22 of 34 are in the game.

**In the game**

- [x] Sunlight gaps travel across branch, bark and paw together
- [x] A claw catch folds moss and flicks off a shred of bark. *Crumbs fly only now and then.*
- [x] Contact shadow under each pad that opens as the toe lifts. *Whether it looks right is judged by eye.*
- [x] Directional light under forks: warm in grooves, cool sky, green through leaves. *Traced per tree; the 16-direction shadow table stays for later.*
- [x] Sun and gust move independently
- [x] Four samples a pixel with alpha-to-coverage, falling back to two
- [x] Keep leaf coverage in smaller texture levels. *Seen as tools only; not measured here.*
- [x] Higher anisotropic filtering on oblique bark
- [x] Bark relief whose shadows stay attached as light and view turn
- [x] Spatial upscaling to hold the frame rate. *Own FSR 1-style lens, not MetalFX.*
- [x] Ray tracing near the grips where it pays
- [x] Depth in the air: near twigs, next tree, pale haze, light shafts with dust
- [x] Muted play and Reduce Motion stay usable
- [x] The crown opens to sky on the first crossing, without glare. *Readability of landing is for the owner.*
- [x] Game Mode switched on for iPhone
- [x] 120 Hz simulation

**In the game, and waiting for your eyes, ears or hands**

- [x] Footfalls stop in a leap, leaving only air and crown · **try it**. *Needs a listen.*
- [x] Landing shakes the tree, claws bite, phone gives one knock · **try it**
- [x] Soften tiny highlights as surfaces recede; no sparkle in fast reversal · **try it**. *No explicit distance-based highlight filter confirmed.*
- [x] Linear scene with HDR highlights, faint glow and readable bark · **try it**
- [x] No heavy depth blur, camera shake, speed zoom or full-screen motion blur · **try it**
- [x] Sparing Core Haptics for catch, landing and fracture · **try it**. *Comparison with vibration off not done; no switch for it in Options.*

**Tests that only a phone, or somebody who plays, can run**

- [ ] Steady 60, adaptive 80 and optional 120 on the phone · **a test for the phone**. *Last measured 58.6 pictures a second.*
- [ ] 20-minute warm-phone test where the player wants another go · **a test for the phone**
- [ ] Compare four, two and one samples a pixel on the phone before settling the choice · **a test for the phone**. *Four is the default; no side-by-side phone comparison is recorded.*

**Partly there**

- [ ] A gust turns leaves to show their paler undersides · **partly**. *Pale underside and gust motion exist; no distinct flip that a gust drives was found.*
- [ ] Low creak from the limb just passed, placed where it is · **partly**. *A creak placed at a nearby limb exists, but nothing fires it for the limb just passed. It follows gusts, and it is positional only with headphones. It needs a listen.*
- [ ] Sound placed in space for a flexing limb and passing gust · **partly**. *Positional with headphones only; speaker stays stereo.*
- [ ] Late frames cut distant overdraw, particles and haze before nearby detail · **partly**. *Rays under animal and near relief go first; distant detail has no step.*

**Not there yet**

- [ ] The squirrel's ear shadow crosses bark ahead as you lean. *Only arms cast into the sun map through its eyes.*
- [ ] A loose moss strand snags on the wrist fur, then shakes free
- [ ] Compare clips with and without each detail for animal feel and readability. *Needs viewers.*
- [ ] Try 90 pictures a second where supported
- [ ] Use offline path tracing as the lighting reference. *The traced light in Sources/Tracing.h is what the game draws, not an offline reference.*

**Dropped, or replaced by something else**

- ~~FXAA or temporal anti-aliasing of the finished picture~~
- ~~MetalFX Temporal upscaling with motion vectors and reactive mask~~
- ~~Frame interpolation for saved replays~~

### [16 · Fur, wind and variety](16-Fur-and-forest.md)

23 of 35 are in the game.

**In the game**

- [x] Dense undercoat, varied tufts and loose tips, partings differing between paws. *Look is judged by eye.*
- [x] Hairs bend with air relative to the arm, stiffness varying per hair
- [x] Fur in the trunk's lee settles while exposed leaves move
- [x] Narrow moving highlight, warm glow and darker overlapping tufts
- [x] Full tail and body coat in the view from behind
- [x] Real tapered strands on outlines and between fingers
- [x] Junction near the player reshaped, with claw support and shadow to match
- [x] Four outer growth patterns varying sweep, droop, forks and twig fans
- [x] Spreading oak with swelling below forks and a healed lip
- [x] Woodland-edge oak leaning its crown, one side sheltered, one windy
- [x] Scots pine with tiers, flexing needles, orange upper bark and resin
- [x] Silver birch with offset forks and curls of pale bark
- [x] 48 leaf outlines across young, mature, worn and drying leaves
- [x] Near leaves with midrib fold, two faces, veins and bite marks
- [x] A revisited tree keeps its scars
- [x] Next landing prepared before sight; unreachable wood retired
- [x] Shared distant shade, with near leaf shadows attached to the tree
- [x] Keep source data and 8K masters archived outside the app
- [x] Leaf age and wear clustered by twig and season
- [x] Run the warning and reach checks on each route, keeping the safe passage

**In the game, and waiting for your eyes, ears or hands**

- [x] One soft brush sound from real contact · **try it**
- [x] Gusts cross the crown with pauses; no visible 5.56 s repeat · **try it**. *No recorded re-check of the old repeat.*
- [x] A gust rattles a dry tip as it crosses the crown · **try it**. *Built as sound; no visible dry-tip rattle was looked for separately.*

**Tests that only a phone, or somebody who plays, can run**

- [ ] Wind test films; wind direction readable when muted · **a test for the phone**

**Partly there**

- [ ] Touched hairs flatten, comb along the brush and then recover · **partly**. *Hairs keep out of wood; no combing or delayed recovery.*
- [ ] Wet fur clumps darker, a drop hangs and flicks off · **partly**. *Darker flattened coat and cold glints; no hanging or flying drop found.*
- [ ] Six distinct oak junctions, including narrow V, open Y and healed stub · **partly**. *Varied limbs and torn stubs; the six named shapes and healed stub not identifiable.*
- [ ] Storm oak with broken leader, replacement shoot and dark-against-pale wood · **partly**. *Limbs break with upright shoots; no broken main leader.*
- [ ] Measure peak memory during a crossing on the phone · **partly**. *The diagnostics recorder measures memory on the phone, but no peak figure for a crossing is written down in CHECKPOINT.md or the plan.*

**Not there yet**

- [ ] Bent hair shape carried into its shadow. *MetalFX motion part is dropped.*
- [ ] No repeated broken stub or junction within six trees. *Nothing prevents repeats between neighbouring trees.*
- [ ] Review 50 route seeds in silhouette for repeats
- [ ] Track installed and download size for each release variant. *Game/Assets is about 262 MB.*
- [ ] Compare the offline wrist pose sets with the moving paw under a fixed light. *Item 4 of 'What to try first'.*
- [ ] Import a small woodland-study comparison set and see what is lost at 4K or 2K. *Chapter 12 keeps the library as shapes to model from.*

**Dropped, or replaced by something else**

- ~~Grouped-hair simulation~~
- ~~Wind never changes grip, hit times or score~~. *Replaced by gusts that push.*

### [14 · Research notes](14-Research-notes.md)

12 of 17 are in the game.

**In the game**

- [x] Varied leaf clusters and coats
- [x] Baked indirect light round the trunk, live moving paw shadow
- [x] Contact shadows sharp at touch, softening with distance
- [x] Detail chosen per bough or leaf cluster, not whole tree
- [x] Camera keeps local upright, no added roll or bob. *Small head sink and view widening added.*
- [x] Fur beside claws with bare pads and claws
- [x] Layered real silhouettes for parallax, not a canopy wallpaper
- [x] Count missed display slots and correlate presentations with heat

**In the game, and waiting for your eyes, ears or hands**

- [x] Fine bark detail and real relief right under the paws · **try it**
- [x] Seamless bark without recognisable repeats up the climb · **try it**
- [x] Grain and furrows follow bends and branch joints · **try it**. *'Joints still weak' predates this work.*
- [x] Distant leaves keep coverage without thinning or shimmer · **try it**

**Not there yet**

- [ ] Photograph a real English oak fork for the branch collar. *Needs a person with a camera.*
- [ ] Measure bark dry and damp under known lights
- [ ] Compare roughness-adjusted mips to stop bark sparkle. *Search only; may be handled otherwise.*
- [ ] Hand-held session over 20 minutes for heat and comfort
- [ ] Record swinging side and rear squirrel motion reference for gait. *The gait was built without a recorded reference. GaitChecks test sliding and reach, not realism.*

**Dropped, or replaced by something else**

- ~~Raking-light relief at 36 mm over the first fork~~. *Newer bark plates replaced the scanned trial.*

### [11 · Engine and tools](11-Engine-and-tools.md)

9 of 11 are in the game.

**In the game**

- [x] Swift and own Metal renderer, no third-party packages
- [x] Metal 4 with MSL 4.1 library, older queue as fallback
- [x] IPhone portrait with full close bark and contact shadows
- [x] Mac landscape with keyboard or stick, wider forest at sides
- [x] One signed turn, rate-limited digital input, one solver everywhere
- [x] Fixed 120 Hz physics with swept body and recovery
- [x] Grip shares one timestamp across paw, shadow and sound
- [x] Optional MetalFX Spatial, no generated frames. *Off by default.*
- [x] ASTC textures and prepared audio, no importer in frame loop

**Not there yet**

- [ ] Apple TV at 60 with measured input delay including television. *Waits on the owner.*
- [ ] Mac uses spare time for denser silhouettes, longer shadows and sharper textures. *Based on a search. The Mac does draw at the window's size.*

**Dropped, or replaced by something else**

- ~~Blender masters with glTF interchange~~. *Replaced by own baking tools.*
- ~~Blind Unreal versus native comparison shot~~

### [2 · The film, as far as it plans the game](02-Squirrel-View.md)

19 of 19 are in the game.

**In the game**

- [x] Short real-time leap with visible landing, choice before launch
- [x] Footfalls stop in flight and a rush takes over
- [x] Landing loads and settles the wood with layered creak
- [x] Its own contact sound for every surface
- [x] Sounds from all four feet, several claw ticks each
- [x] Effort and air speed drive breathing and rush. *Breathing sound is built.*
- [x] Birds keep their place in space as the player circles. *Full spatial only on headphones.*
- [x] Camera travels continuously with no hidden cuts
- [x] Paw shadow, sunlight and wind response stay live
- [x] Focus and movement blur kept short and subtle
- [x] Dust in sunbeams and bark crumbs in the air
- [x] Ground or surface that dents under the actual paws. *Snow only.*
- [x] A retry skips the introduction

**In the game, and waiting for your eyes, ears or hands**

- [x] Tiny-animal scale: moss hills, claws gripping, forest moving on · **try it**
- [x] Night woodland of its own with long quiet spells · **try it**. *Synthesised, not recorded.*
- [x] First impact audible on one speaker, then dies quickly · **try it**
- [x] Metering keeps dark and bright places feeling different · **try it**
- [x] Important objects clear against quiet background at speed · **try it**
- [x] Portrait framing: next branch above centre, tail clear, sky above · **try it**

**Dropped, or replaced by something else**

- ~~Dark hawk threat announced by silence~~
- ~~Hollow opening, acorn handling close-up and cache ending~~. *Off the climb.*

### [1 · What came from the game of 2011](01-Nuts-history.md)

7 of 7 are in the game.

**In the game**

- [x] Continuous climb with visible squirrel, tilt steering round the trunk
- [x] Acorn trails round bends, hearts found on the way
- [x] Separate speed boost and fireball, no shield
- [x] Trunk shapes, ice and burnt stretches that change grip
- [x] Own previous best as a passing mark on the trunk. *The mark is beside the height figure, not drawn on the trunk.*
- [x] First trail teaches steering. *Teaching is by the trail and the layout, with no text, as chapter 01 asked.*

**In the game, and waiting for your eyes, ears or hands**

- [x] Player always knows why a turn failed · **try it**

### [3 · The web version](03-OpenGame.md)

2 of 5 are in the game.

**In the game**

- [x] Side and rear playback of gait, leap and planted paws
- [x] Replay the same approach after shower, leaf fall or thaw

**Tests that only a phone, or somebody who plays, can run**

- [ ] Listen blind on speaker and headphones, day versus night · **a test for the phone**. *Nobody has listened yet.*

**Partly there**

- [ ] Cold launch, retry, interruption, Reduce Motion, muted, no motion · **partly**. *No record of muted or both-hands trials on phone.*

**Not there yet**

- [ ] Blind comparison of old and new looks, identical camera

**Dropped, or replaced by something else**

- ~~Web version built with OpenGame~~
