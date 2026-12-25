# 12 · Development plan

**25 December 2026.** This is the one place that says what comes next. The other chapters hold the detail. If they disagree with this page, this page wins.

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
| Bark and branches | Blurred near the paws, branches like hoses. | Five kinds of tree with nine sorts of bark. Plates and furrows with depth that also shape the outline, moss that grows from the furrows, torn wood that splinters. No trunk is straight. | Limbs enter the trunk like pipes. New joints are in hand. |
| Leaves | Flat cards in one green. | 48 scanned leaves with fold and veins, lit from behind, that turn one by one in autumn. | |
| Life | None. | Ivy on one oak in three, bracket fungi, old holes, ferns. A robin, a bumblebee, a second squirrel, a pine marten at dusk. | |
| What is slippery | Two flat sheets. | Hanging moss, cushions and stars with drops on their tips. Clear ice with cracks and bubbles that shows the bark below. Single wet leaves over a film of water. | Ice costs more than it should. |
| Light | A different haze and exposure in every part. | One light, one shade, one air. Warm dusk, readable night. The camera behind the squirrel no longer slides about beside limbs. | |
| Finds | A glossy red heart. | A wild strawberry, a ripe acorn in moss, maple keys on a thread, drops of amber resin. | |

On an M3 Pro at 1.55 million points, about what a phone draws, a frame with four samples takes 4.7 ms through its eyes, 5.4 ms from behind and 4.2 to 4.5 ms in a leap, at the median. Burning takes 6.5 ms from behind. The phone takes 2.5 to 3 times as long. When it gets hot or late it gives up rays, fine relief, sun rays in the air and at last two of the four samples.

**What comes next.** The dearest places of the whole climb are being found and made cheaper, moss and ice first. New joints of limb and trunk. Then the owner plays the build with all of it and its recorder: the pace of hard, the fire, the sound by ear, and Options.

## What you can play today

**The endless climb.** Tree after tree, each about 185 metres tall at full pace and grown from a seed, a leap every 38 s, with a short leap by itself from one to the next. Three hearts, a slide and recovery after a hit, acorn trails, a heart now and then, a boost and a charge that breaks one branch. The day moves on as you climb, a shower passes over now and then, and some oaks are in autumn leaf. Only the last lost heart ends the run. You can watch through the squirrel's eyes or from behind. [How it works](Game/Gameplay.md).

**The practice oak.** The same dry oak in daylight as before, 18 m high, with four forks on the front route. A clean run takes 12.5 s and stops at the crown. Only tests and measurements open it.

The player steers round the full trunk by tilt, drag, keys, controller or Apple TV remote. A brush costs speed. Wind moves the outer wood, the leaves, the hair, the shade and the sound, and never the collision.

It runs on iPhone, Mac and Apple TV. An early build was on the owner's iPhone 17 Pro Max on 23 December. That build could not draw faster than 60 Hz, because [the setting for ProMotion never reached the app](https://github.com/magrathean-uk/Nutty/issues/1).

**What the owner said on 24 December.** The endless build has been on his phone since then. The trees were too short, so there were too many leaps, and in a leap the trees around had no ground. A tree is now sixty metres tall instead of seventeen, and every trunk stands on a real forest floor. He also chose the squirrel for the app icon and asked for it on the start screen. The first one looked like a toy to him, so it is now a real red squirrel with every hair of its own.

**What the owner said after the first try on 23 December.** The run ends too soon. The wood looks flat. The leaves seem to move together. The endless climb, the shaped trunks and the leaves on their own stalks are the answer to those three. Whether they are a good one is for the owner to say.

## What the evidence says

The [CPU study](Materials/AIRR-05/CPU-2026-12-24/README.md) finished on 24 December. Its tables were recomputed for this plan and agree with its page.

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

## The order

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

### What was tested

| Question | Answer on this Mac, 24 December |
| --- | --- |
| Can every tree be climbed? | Yes. A tree is four stretches of four rows. 10,000 grown stretches were each finished by a simple driver from the angle at which it left the one before, and so were the 2,500 whole trees they make. Neutral steering or a full turn held all the way never got to the top of any stretch. |
| Is there time to react? | From the moment a row comes into view until the last useful turn there are at least 1.108 s, and 1.375 s in the middle of the range. A boost only starts well below a row and ends before the row after next comes into view. |
| Does a long run drift? | 250 leaps in one run, 15 km of climbing, no error in the metres. Height is counted within each tree, so it never loses precision. |
| Does the same seed give the same run? | Yes, tick for tick, and a recording of an endless run can be replayed and is checked against the rules. |
| Does the leap stay out of the wood? | 120 leaps between grown trees. The eye never comes nearer than 7.7 cm to wood, and passes 40 cm over the broken top. |
| Does a new tree cost a frame? | A tree is grown and built in the background in about 0.2 s, long before it is needed, and takes 95 MB. In a live run over two trees none of 6,365 frames took longer than 25 ms. |

What the code took for granted before is settled too: a limb has a number, the bark map turns with each tree, two trees can stand in one scene, and the sky glides on during a leap. These came from the [review of what the endless climb needs](https://github.com/magrathean-uk/Nutty/issues/11).

## What only a phone can show

The code is in place for all of these. Each needs a minute with the real thing.

- The endless climb: is it fun for five minutes, is the first heart lost for a fair reason, and does the leap feel good or make you queasy?
- Frame rate and heat over ten minutes of the endless climb. At 1,206 × 2,622 a frame of the climb takes the Mac's GPU 1.94 ms at p95 and one from behind 2.24 ms. On 23 December it was 1.40 ms.
- Tilt: does the first turn go the way the hand means, and does a quick retry start by itself once the phone is steady? ([10](https://github.com/magrathean-uk/Nutty/issues/10))
- The 120 Hz button: does the frame counter show about 120? ([1](https://github.com/magrathean-uk/Nutty/issues/1))
- Auto-Lock at 30 seconds: does the phone stay awake through a few controller runs? ([4](https://github.com/magrathean-uk/Nutty/issues/4))
- iPhone Duo, if one is at hand: lean left and right with it folded and open. ([23](https://github.com/magrathean-uk/Nutty/issues/23))
- Apple TV with a controller: does a light push turn slowly, and does holding the stick keep turning? If not, host the game in a `GCEventViewController` and read the buttons from the controller while climbing. Reading the remote's own direction pad for gentler turns belongs to the same piece. ([3](https://github.com/magrathean-uk/Nutty/issues/3))
- The sound of the wood on the phone's speaker, next to the [alternative mix](Captures/Previews/Breeze-mix.mp4).

## Every other idea on record

Nothing here is lost. **Built** means it is in the game. **Keep** means it has a step above. **Later** means it waits for the step named. **Drop** means it should not come back without a new reason.

| Idea | Verdict | Why |
| --- | --- | --- |
| [Three hearts, recovery, acorn trails, best mark](04-Nutty.md) | Built · A2 | They make a longer climb worth it. |
| [Speed and Fireball](04-Nutty.md) | Built · A4 | Winged seeds give two seconds of speed. A burning clot of resin, very rare, burns through every branch for a few seconds. |
| [Shield](04-Nutty.md) | Drop | Hearts and Fireball already do this. |
| [Three paces](04-Nutty.md) | Built · D | Easy, Standard and Hard, each with a wood laid out and proved for it. |
| [Practise the fork you missed](04-Nutty.md#practise-the-fork-you-missed) | Built · D | One button on the result, only when a branch ended the run. |
| System buttons on the start, pause and result screens | Built | The owner wants native controls. |
| The squirrel on the start screen | Built | The owner asked for it. A lifelike red squirrel waits beside the trunk in the pose of the app icon, and the camera moves into its head on Start. |
| [Count-in after a pause](04-Nutty.md) | Built · A2 | Only in the endless climb. |
| [Challenges, lifetime figures, coats, friends' marks](04-Nutty.md) | Partly built · D | 32 goals one after another, records, and eight coats that acorns earn. Friends' marks would need a service, and wait. |
| [Story, shop, paid retries, boosts](04-Nutty.md) | Drop | No use for them in this game. |
| [Result screen with trees and acorns](04-Nutty.md) | Built · A3 | Since 25 December it names the cause and shows the side of the branch that was caught. |
| [A mirrored route](04-Nutty.md) | Drop | Every grown tree is a new route to both sides. |
| [Tilt by position instead of by rate](14-Research-notes.md) | Later · C | Only if players overshoot on the phone. |
| [View from behind, full animal and tail](05-iOS-Metal.md) | Built · D | The same lifelike squirrel. Through its eyes stays the default. |
| [Changing trunk shape, flexible limbs, physical leap](07-Physics.md) | Partly built · D | Trunks bend, and one chooses between two trees in the leap. For the rules the trunk stays a straight cylinder of 30 cm. |
| [Four-foot contact solver, grip and slip](07-Physics.md) | Grip built · E | Wet, frozen, mossy and snowed bark let the claws slide. A solver for four feet is not needed. |
| [Branch breaks](07-Physics.md) | Built · A4 | The limb goes and ten pieces fly. |
| [Wind that pushes the squirrel](09-Weather-and-seasons.md) | Built · E | Gusts push, and are heard before they come. |
| [Seasons, rain, snow, night](09-Weather-and-seasons.md) | Built · E | A year of 450 m to a season, with day and night. Options can take the effect on the grip away. |
| [Robin, bee, second squirrel, marten](10-Wildlife.md) | Built · E | Away from the line, never in the way, heard before they are seen. |
| Hawk as a threat | Drop | It belongs to [the film](02-Squirrel-View.md). |
| [Shaped fork, relief, contact shadows](06-Photorealism.md) | Built · B1 | The owner found the wood flat. |
| [Leaves that move apart, one gust](06-Photorealism.md) | Built · B2 | The owner saw the leaves move together. |
| [Hair that parts in the wind](16-Fur-and-forest.md) | Built · B2 | By bending the hairs already drawn. |
| Simulated hair, 24 or 48 groups | Drop | Failed its own checks. |
| [Near twigs, separate crowns and haze behind them](06-Photorealism.md) | Built · D | The next tree stands there from the start, see C0. The crowns round about are grown with a twig for every leaf. |
| [The sky opening at a crossing](15-Effects-and-immersion.md) | Built · D | The crown ends below the leap, and the sky stands open over it. |
| [Close-up of the hollow with an acorn](06-Photorealism.md) | Drop | It is off the climb. |
| [Wet fur](16-Fur-and-forest.md) | Built · E | Darker streaks and beads of water in the coat. |
| [Bark shadow table](14-Research-notes.md) | Later · after B1 | 16 directions, one patch, on the phone. |
| [Woodland library: 72 branches, 96 leaves, 48 coats](Materials/Woodland-04/README.md) | Keep · D | Shapes to model from. None is ready to drop in. |
| [Own scans of a real fork and own recordings](13-Asset-register.md) | Later · after B1 | Only if the modelled fork falls short. |
| [Alternative wood and claw mix](Materials/Wind-Foley/README.md) | Keep · C | Ready. Needs one listen on the phone. |
| [Sounds for catch, pickup, break and flight](08-Woodland-sound.md) | Built · A2 to A4 | Each arrived with its feature. |
| [Night and dawn sound, sound placed in space](08-Woodland-sound.md) | Partly built · E | The birds stop at night and rain is heard. Stereo from the side of the branch stays as it is. |
| [Taps for a hit, a landing and a break](15-Effects-and-immersion.md) | Built · A3 | Never for a graze, where they could disturb the tilt. |
| Music | Later · after D | Nobody has asked for it, and it would cover the wood. |
| [Steady 60, then 80, 120 optional](05-iOS-Metal.md) | Keep · C | 80 comes before 120 because it costs less heat. |
| [MetalFX Temporal](15-Effects-and-immersion.md) | Drop for now · C | It needs the movement of every hair and leaf. The lens enlarges the picture itself, after AMD's FSR 1. |
| [Spatial scaling, light MSAA](15-Effects-and-immersion.md) | Built · C | Four samples, and 1.9 million points on an iPhone. |
| [Ray tracing](15-Effects-and-immersion.md) | Built · C0 | Where it pays: the light of a whole tree is traced once while it is made, and the shade under the animal live, for 0.1 to 0.3 ms on an M3 Pro. Generated frames wait: they need the movement of every hair and leaf and answer the tilt one picture later. |
| [Body shadow, a fleck in the fur, bright glints](15-Effects-and-immersion.md) | Built | With the sun rays, soft glow and wide range of light of 25 December. |
| [Unreal, Unity, Godot, RealityKit](11-Engine-and-tools.md) | Drop | The Metal game works on three platforms. |
| [A C++ core for other platforms](11-Engine-and-tools.md) | Drop | No other platform is planned. |
| [Web version with OpenGame](03-OpenGame.md) | Drop | It would test nothing this game needs. |
| [What *Nuts!* did in 2011](01-Nuts-history.md) | Keep | Trails, hearts, powers and rival marks came from there. The art and code are our own. |
| [One day on AIRR](Materials/AIRR-05/Day-plan.md) | Drop as written | The CPU study did nearly all of it. Only GPU speed, a fitted wrist and the loading test are left, and nothing playable waits for them. |
| [Six larger research studies](Materials/AIRR-05/Programme.md) | Later | Take one only when a step above gets stuck. |

## Decisions for the owner

| Question | Recommendation |
| --- | --- |
| Through its eyes or from behind, which should be the first thing a new player sees? | Its eyes, until you have tried both on the phone. |
| Is the endless climb fun? | Play it for five minutes on the phone. Say what annoys you first. That decides what comes next. |
| Which comes after the phone test, new kinds of trees or weather that changes the grip? | New trees. They change the line you take. |
| Test with ten strangers, as this chapter used to ask? | No. The owner plays each step, and a few friends try the first fork without help. |
| Close the AIRR day? | Yes. Keep the inputs, drop the job. |
| Swap in the alternative wood and claw sounds? | Decide by ear on the phone. |

## The hard lip is not in the game

The same three moments, drawn by the game above and by the CPU renderer below. Samples 297, 1872 and 3443 of the [replay packet](Materials/AIRR-05/Format.md).

![Above: the game. The branch grows out of the trunk without a ledge. Below: the offline renderer. A pale ledge runs along the foot of the branch.](Captures/Same-poses.jpg)

The shapes agree. The ledge at the foot of the branch exists only below, because the CPU renderer leaves out the blend between the two pieces of bark. The blocky bark in its large still has a similar cause. So the offline pictures are good for checking positions, and wrong as a target for the look.

The game has its own weak spot there. On the underside of the branch the moss and bark are smeared where the two surfaces meet. That goes into B1.

## How to reject a bad endless run

| Trial | Required result |
| --- | --- |
| A minute without pickups | Pass 18 m, cross at least twice, keep the same tilt calibration and still have a valid next route at 60 s. Repeat following the acorns. Watch for unexplained deaths and choices hidden by a bend. |
| Hearts and Fireball | Compare a graze, a direct hit, a heart at full health, a recovery and final loss. Hit the same branch with a charge. Exactly one break, no lost heart, no ghost obstacle. Keep the charge through a clean dodge and transfer. |
| Speed and warning | At 1.25× Standard, 1.5 × 1.25 × (1.1 + 0.10 + 0.35) = **2.90625 m** of initial warning distance under the example assumptions below. Start near 2.91 m. Validate the real last safe input, including speed changes. Place the pickup elsewhere if either taking or skipping it traps the player. |
| Landing | From each allowed entry test both edges, slow and boosted approaches, power expiry in flight and a lower catch. Expose the destination for at least 1.5 s before the final decision. Leave at least 1 s of clear climbing after contact before a fresh warning. Give each dodge its full warning too. |
| Generation | Trial 10,000 seeded joins. Check reachable paths across neighbouring pairs with and without rewards and reject dead ends. Try neutral and held turns with pickups active. Neither should survive indefinitely. Record counterexamples. Inject a late tree load and verify a prepared crossing is already available. |
| Memory and time | Maintain a bounded set of live trees, discard unreachable sections and keep lifetime totals separately. Test 1,000 consecutive transfers in simulation for drift, repeated pickups or score errors. Run 20 minutes on the phone including gusts, recovery, a break, a jump and retry. Reject rising memory, repeated stalls or identical trees back to back. |
| Replay | Repeat the same input, layout and conditions at fixed and changing presentation rates. Require identical pickup, damage, release, landing and score events. Pause during a boost and on a jump. Verify resume without consuming play time. |

These are proposed tests. A seeded sample cannot prove every layout fair. Use the [shape and motion comparisons](06-Photorealism.md) on the same linked route. Reuse the short course to distinguish a rendering regression from a transfer or streaming cost.

## How the tilt must feel

- Use processed [Core Motion](https://developer.apple.com/documentation/coremotion/getting-processed-device-motion-data) in portrait. Neutral is the usual hold over the last second, found without asking anybody to hold still. On the way into a climb and during a count-in it goes on looking. Use signed lean in the screen plane relative to the calibrated gravity direction. The top of the phone moving right must steer right. Keep steering independent of camera roll. If the screen is nearly horizontal, the angle in its plane becomes unreliable. Steer by the sideways part of gravity there. Never pause and never ask for another hold: on 24 December the owner met pauses in the middle of a climb and rejected them.
- Try **2° of dead zone**, a gentle increase to full demand at **15°**, and a starting cap of **90°/s** round the trunk. At 30 cm radius that is 0.47 m/s sideways. Holding a lean requests speed. Straightening the phone stops further turning as grip permits. Preserve the new line. No magnetic heading, automatic recentring during a turn or forced return to the starting side.
- Request 100 samples/s as a trial. Check [actual delivery times](https://developer.apple.com/documentation/coremotion/cmmotionmanager/devicemotionupdateinterval). Record timestamps and arrival delay separately. Use the newest sample available by each 120 Hz physics tick’s deadline, with time-based smoothing. Compare no filtering against a short 20 ms time constant. Store the consumed demand per tick for replay. Avoid hiding a second lag in the camera.
- When readings stop, hold the last lean for 250 ms, let it fade over the next 250 ms, and go on. Ask the sensor again after a second and let a finger steer meanwhile. Show no text about tilt anywhere. Drag takes over by itself on a device without motion hardware. It cannot stand in for the tilt test.

**Visibility check.** Start with 1.1 s from the first continuously legible cue to the last physical tilt that can save the run. For example, allow 100 ms of measured-system lag as a design ceiling and trial a further 350 ms for the body to clear. That implies a first cue at least **2.325 m** before contact at 1.5 m/s. The final pair now spans 4 m. That leaves 1.675 m between the previous branch centre and the example cue. Measure real clearance and acceleration. If replay already includes sensor latency, count it once. Move the cue earlier or widen the spacing if the first limb hides it.

The [first sweep](Captures/Measurements/Steering/README.md) changed that last turn. The old 15 m fork left 43 of 100 sampled clean releases with less than 1.1 seconds to choose an exit. The new 16 m fork and two small side shifts let the solver reach all three openings at each of 323 sampled entries. The shortest latest start for **any** available exit was 1.48 seconds across the four approaches. This assumes a 150°/s hand limit, the current motion filter and an extra 100 ms delay. It still needs real input measurements.

## Checks behind each step

These are engineering checks. Run the ones a step touches. The owner judges the feel and the look by playing.

**Can people steer it?** Sweep all four approaches and adjacent pairs, sampling reachable clean entry positions every 5° and incoming turn rates of −90, −45, 0, 45 and 90°/s where reachable. Include boundary contacts, neutral starts and both seam directions. For every intended safe exit, search backwards for the last feasible tilt with measured input delay, bounded hand reversal and actual grip. Report tested cases and failures, including any dead end after a clean first dodge. Refine around boundaries. A sampled grid cannot prove every possible path.

Then let a few people who have never seen it try the first fork without help. Count who turns the right way, who gets past the first two forks by the fifth go and who starts again unasked. If several turn the wrong way, change the view or the fork before any more art. For the delay between hand and picture, film the phone's edge and its screen together at high speed, 30 turns each way. Aim for 100 ms or less at p95 from leaving the dead zone to the first visible turn.

**Which bark size survives the turn?** In B1, lock the light, view, tilt replay and native frame resolution. Swap only the 2K and 4K materials. Compare the nearest grip with the 8K reference and test a local higher-density patch if it visibly helps. Inspect the crossing between A and B, the angular wrap and the same moss passing twice. Record resident bytes, GPU time, shimmer and missed frames. Select the lightest version that survives those checks. Hold those materials fixed while comparing single-sample MetalFX Temporal with native 1×. Reserve 2× MSAA for a native or spatial fallback.

**Does it look real in motion?** Choose the sunny collar, a shaded paw plant, the backlit pair and a scrape before timing. For each take a still and a short full-speed sequence, next to real oak and animal references. Any floating paw, flat branch join, ghosted edge, popping leaf, strobing bark or hidden safe path fails, whoever likes the picture. Real photographs test appearance. An [offline render of these scenes](#the-hard-lip-is-not-in-the-game) tests positions only, because its materials differ from the game's.

**Does that picture hold up?** Begin on the iPhone 17 Pro Max used for the install, then test a standard iPhone 13 at 60 as a lower-end comparison if available. Use a release build and lock scene quality and internal resolution per trial. Compare a native-resolution control against any reconstructed candidate at the actual phone output. Record internal and output sizes explicitly. Use a repeatable sequence of clean passes, scrapes, hits and instant retries. Include live tilt, power and thermal observations. Use the [Metal profiling procedure](05-iOS-Metal.md) for each trial.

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
