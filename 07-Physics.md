# 07 · Weight, grip and flight

**A turn begins with the next foothold.** The front paws change line, the shoulders follow and the hind feet push round the trunk. On a near miss the body clears the branch even if the outer fur brushes it. Watch the same turn from the side to check that the paws carry the weight.

The [first oak](Game/Gameplay.md) already has fixed steps, swept hits and planted forepaws. The full body, flight and weather model below remains a proposal. The numbers are calibration examples and test tolerances.

**[First playable](12-Development-plan.md).** Begin with a swept body on one dry, rooted oak. Establish the tilt response and last safe turn before adding four physical supports, loaded forepaws, fixed bone lengths and replanting for the picture test. The solid collar stays attached. A scrape has a physical cause. Run the same tick inputs at 60 and 120 fps and compare strike ticks, grip anchors and height. Keep that course unchanged as the control for the [endless game](04-Nutty.md).

## From the trial to endless play

- **New trunk shapes.** [Current steering and reach](Game/Sources/Climb.swift) convert metres to angles using a fixed radius. Define contact positions and body width in metres on the changing cross-section. Recompute local arc length, normal, eye clearance and safe opening from the same shape. Recheck paws, camera, shadow, sweep and hidden-surface tests at the seam, thinnest section and widest swelling. Keep the upper turn rate comfortable.
- **Pickups.** Sweep the chest and reachable paw corridor against a pickup fixed to local wood. Occlusion and distance along the surface rule out collecting through the trunk. Resolve events by crossing time. For an exact tie process the obstacle first. Keep placed pickups away from that ambiguity. Consume each tree and item identifier once, including after a slip or a pause. Collected acorns are a tally. The later carried-acorn study is separate.
- **Recovery.** A solid hit with hearts left must catch on real bark. Lose speed, brace, give the player time to move sideways below the same branch and resume when clear. If no tilt follows, use a tested slow scramble around the nearer edge, allowing the player to take over. Re-arm damage only beyond that branch. Require space for the catch before accepting the layout. Avoid pushing an unprotected body through solid wood.
- **Speed.** Change the target pace with a bounded ramp. Use actual travel for gait, input warnings and swept hits. At expiry in flight preserve launch momentum. Reapply the normal pace under support. Test the fastest allowed take-off and also the slowest post-hit recovery. Both need a route.
- **Fireball.** Mark the blocking piece separately from permanent supports. Use a prepared split and clear its blocking volume at the contact tick. Spend one charge, emit one crack, leave a visible stump outside the body sweep and move splinters away from the opening. Carry the changed geometry into shadows and later views. Avoid a repeated strike or an invisible collider. Never require a charge to complete a crossing.
- **Tree changes.** Keep the two wood surfaces in a common physical frame through take-off and landing. Transfer the local frame once support is secure. Preserve world velocity, steering sign, remaining charge, health and the accumulated climb. Freeze score during flight. Verify the [24 m example](04-Nutty.md) with a lower catch and repeated visits to the same ridge.

## Where the movie takes shortcuts

| Source observation | Requirement for live play |
| --- | --- |
| [film.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/film.py#L31-L66) queries local bark heights, smooths a second surface and schedules forepaw contact by distance. | Keep the split between a stable body path and local contact relief. Solve actual support for four feet through turns, taper and contact changes. |
| [film.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/film.py#L77-L86) gives the eye a prescribed path and time-stretches a ballistic leap. The landing bounce is a timed function. | Simulate the centre of mass and branch response. Let the head and camera follow with limits. A different impact must produce a different deflection. |
| [pawpose.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/pawpose.py#L14-L37) moves the shoulder and can lengthen the arm to reach a target. | Move the shoulder, shift weight, release a grip or replant. Keep the lengths of the visible bones fixed. |
| [extras.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/extras.py#L79-L98) makes a body that casts shadows in selected shots. [scene.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/scene.py#L32-L40) moves the carried acorn out of view for part of the trip. | Keep the whole animal coherent in both views. In the optional acorn test keep possession continuous. Its mesh, shadow, reflection, mouth and grips must agree from any permitted camera angle. |
| [scene.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/scene.py#L42-L63) schedules wind and foreground leaves around a known eye path. | Use one world-space gust for all views. Let leaves move before the branch reaches maximum bend. The player should be able to read the load with sound off. |

## Set a physical scale

Use a working body mass of **0.28 kg**, a 21 cm head-to-body length and an 18 cm tail. These sit within the [People’s Trust for Endangered Species red squirrel ranges](https://ptes.org/get-informed/facts-figures/red-squirrel/). Treat mass as including the tail. Record the acorn separately and include it once in the combined mass when carried. Use metres, seconds and kilograms throughout.

A [study of European red squirrels on inclined branches](https://doi.org/10.1242/jeb.051086) found a more tucked posture with the forelimbs reaching around the sides and the hindlimbs more on top. It examined 30° and 60° inclines. Obtain separate side and rear reference for a near-vertical trunk before accepting that gait.

[Launch research](https://pubmed.ncbi.nlm.nih.gov/34353955/) and [landing research](https://pmc.ncbi.nlm.nih.gov/articles/PMC11993264/) on fox squirrels suggest two useful behaviours. On more flexible branches they can launch earlier, and the forelimbs manage much of the landing while braking or pulling up. Use those observations as direction for the movement. Species, branch geometry and approach speed differ. Do not transfer measured forces wholesale.

## A physical controller that still feels immediate

Use an active body with position, velocity, orientation and angular momentum. Represent chest and pelvis separately, with bounded spine flexion. Drive the limbs towards a desired gait and solve their actual contacts. The player chooses the intended direction and take-off line. Muscles supply a limited push and the contact surface determines what can be achieved.

### Each 1/120 second

1. Read the recorded steering demand. Convert it into a target surface velocity. Limit the turn by available grip and reach. Face and shoulder anticipation can start immediately while the weight transfer takes time.
2. Read the [local weather and surface state](09-Weather-and-seasons.md). Predict wind and the position and velocity of each supporting branch. Find possible footholds on the moving, tapered surface. Save each loaded contact in local surface coordinates with its normal, material and grip type.
3. Advance the stride by actual distance travelled. Use separate timing for the leading and trailing paws. Blend from a close trunk scramble into a longer bound on a broad limb. Hold or replant when speed falls. Freezing a running clip at zero speed leaves the weight unsupported.
4. Solve the body, limbs and loaded branches together. Apply gravity, active leg effort, contact and grip limits. Give the branch the opposite impulse at the same point. Transfer loads between paws as the chest passes over them. Keep the body clear of the bark, including during sudden turns.
5. Sweep newly moving feet and the body through the step. Resolve contact at the crossing time. When a grip fails, release it and enter a recovery with a reachable hold. A hit cannot silently move the body to an arbitrary safe point.
6. Update the tail and soft secondary motion. Emit one event for each real strike, scrape, toe release and load transfer. Send a previous and current pose to rendering. Interpolate the branch and the local contact together so a locked paw stays on the wood.

Use a fixed, bounded solver iteration count. Compare against double the iterations and a 240 Hz reference step in the future tests. If stiff contacts drift, use smaller local substeps. Never change gravity, grip strength or jump reach with graphics settings.

### How to solve a contact

Start with a small coupled impulse solver on the CPU. Keep the chest, pelvis, limb joints, support constraints and two closest flexible branches in stable order. Use simple body shapes for broad collision, then query the actual local bark relief at the pads and claw tips. A full-resolution render mesh would make contact depend on the current detail level.

For each contact, calculate the velocity of the foot relative to the moving patch, including rotation and bending. Solve normal support, tangential friction and any engaged hook. Limit muscle effort and joint travel. A foot can stick, slip, release or seek another hold. Carry the last solution forward only while the same feature stays engaged. Clear it on release, restart or a change of support. Let inverse kinematics fit the final joints to that solution without stretching the animal.

Record the paw, surface point, force direction, impulse, movement of the branch, remaining slip and body velocity before and after impact. A large change in kinetic energy needs a source such as leg work or stored branch energy. In a passive release with wind and muscles disabled, combined kinetic, gravitational and elastic energy may decay through damping. Persistent energy gain fails the test.

### Grip on a vertical trunk

Ordinary friction alone is insufficient unless the paws have a normal force to work against. Mark firm bark, fissures, smooth exposed wood, compressible moss and unsuitable broken edges on the same physical surface that generated the mesh.

- **Pads** can push against the wood. Bound friction by normal load and material. A pad in open air contributes no support.
- **Claws** may hook a reachable groove. Give each engaged group a bounded pulling force, a directional resistance to sliding and a release angle. Require a visible hook or an opposing grip before permitting a tensile load.
- **Hind feet** push the pelvis up and into the next support. Front feet spread, catch and pull. On a broad vertical trunk, do not assume the animal can squeeze opposite sides of the tree.
- **Moss** compresses down to firm bark. It cannot hold the animal by itself. Arm and ankle poses must account for that depression. Keep a small history of physical contact patches in branch coordinates, shared with the visual moss and foot shadows.

On a stationary vertical test, a 0.28 kg animal needs about **2.75 N** of total upward support before adding cargo. Check net torque too. Remove all grip on a smooth vertical patch with no opposing contact. The body must slip. This paired test catches the common illusion of an animal glued to the trunk.

### The paw can meet several surfaces at once

For each loaded pad, identify the top layer, its motion and the reachable wood beneath. Use measured or tuned friction for the material pair under load. A wet pad on a smooth surface may skid while a hooked claw on the neighbouring ridge holds. Change the pad’s shear limit separately from the hook’s strength. A film of water cannot erase an open groove.

| Contact | Response to test | Sound event to send |
| --- | --- | --- |
| Wet bark and moss | Try the same paw on exposed grain, smooth wood and absorbent moss. Let a pad squeeze water away. Keep the support point consistent with the actual compressed height. | Pad press, displaced water, a slip only while sliding and a bite only when the claw hooks. |
| Loose or wet leaf | Compare shear at the pad against the leaf with shear at the leaf against the wood. The weaker interface can move first. Track the moving surface until it slips away or the claw pierces through. | Crumple, sliding contact, peel, then distinct wood contact if the paw reaches it. |
| Snow and crust | Press a footprint to the supported depth. Conserve the mass left in the patch and move any ejected amount to the departing clump. Break a crust once. | Granular compression, one short crust fracture and a later fall if any material is shed. |
| Ice and exposed ridges | Test where a thin glaze leaves hooks exposed and where ice fills a groove. Allow a controlled slip and replant. A claw passing through solid ice fails. | Hard scrape from relative sliding. Keep ice fracture distinct from bark or twig failure. |

Record the loaded surface identity as well as its velocity. A paw stuck to a sliding leaf can move relative to the tree without sliding relative to the leaf. Apply the 2 mm grip limit in the correct moving frame. A leaf that has lost contact with the tree can no longer support the animal against it. Clear obsolete grips when the supporting layer changes.

**Calibrate before assigning grip values.** Compare a small weighted pad and a separate curved probe on matched rough and smooth oak samples. Repeat dry, misted, saturated and with loose litter. Record the force at first slip, the steady sliding force, the release of a hooked tip and the sound of each pass. Use the differences to guide the materials. These probes cannot establish a live squirrel’s maximum grip.

## Why the branch should bend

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

### Wind, snow and water on the same limb

Count attached leaves and retained water, ice and snow once. Define the dry reference clearly before adding seasonal mass. For a bending mode with unit motion at the test tip and local displacement fraction *p*, a small attached mass *m* contributes *m × p²* to that mode’s effective mass. Its vertical weight contributes *m × g × p* in the downward mode for a horizontal limb. Use the appropriate projection on a sloped branch. Preserve the branch pose and account for momentum carried away on detachment.

Forces follow the local wind relative to the moving surface. Apply the wind load to the wood once, including the attached foliage. A detached leaf carries its own load from then on. Include the resulting bend in joint damage and landing predictions. A returning bough can release stored energy. Reapplying the same sway to the visible mesh would separate the foot, shadow and sound from the wood.

The [snow and wind checks](09-Weather-and-seasons.md) isolate these effects. First hold the material stiffness constant, then assess how moisture or temperature should affect it using appropriate observations. No universal wetness multiplier is assumed for friction or wood strength.

## When wood can crack

Begin with one short, dry offshoot on the landing limb. It is visible, can shed bark and can break. The main crossing and recovery supports must hold up to every intended load. Keep the demonstration of fracture separate from any later design for a collapsing route.

1. **Measure the load at the joint.** Use the force from contact, wind and the moving twig, with the perpendicular distance to its attachment. A 1 N force acting perpendicular to the wood at 10 cm gives 0.10 N·m. At 2 cm it gives 0.02 N·m. Test both. A motionless tip is still capable of carrying load.
2. **Separate flex from damage.** Give the offshoot a recoverable bending range and a higher threshold for permanent damage. Calibrate both against examples of similar material, grain and diameter. Use the resulting bending moment and deformation, including how quickly they change. A lightly loaded healthy joint returns quietly. A loose bark plate can release locally while the joint stays sound.
3. **Keep a damage history.** In the first simplified model, advance damage only when a new peak above the elastic range is reached. Emit a short fibre event at each newly crossed damage band and soften the joint. A full fracture takes priority over lesser events on the same tick. Holding or unloading cannot play the same crack again. The model omits long-term fatigue.
4. **Break once.** On separation remove the constraint, release the load on the supporting branch, and carry the detached piece’s current position, velocity, spin and leaves into flight. Use one event identifier for the visual split and [audible snap](08-Woodland-sound.md). Later impacts can knock or rustle. Keep the break in the run state even when the camera looks away. Reset it on a fresh run.

## Dodge a branch and change trees

Sweep the chest, head and pelvis against the woody collar and limb. Allow soft fur and tail tips to brush past. A visible scrape uses the actual contact and relative velocity. A separate hard hit can dislodge the grip. A switch between eyes and chase never changes the body shapes or collision time.

Where two limbs meet, place the leading feet on the new wood while the trailing feet still push on the old one. Track the two moving supports independently. Transfer load through the shoulders, then the hips. Check reach under opposing sway. Keep velocity continuous, let the final planted foot release and preserve the steering sign. Reject a connector that requires stretching or a hidden jump.

## Crossing a gap by choice

**Wind is information and a small mechanical influence.** It bends the supports and changes the launch opportunity. The squirrel supplies the main effort. A descending branch can absorb work from the animal. A rising one can return some stored energy. Never add a separate speed bonus after accounting for the support velocity.

1. Before the fork, show the receiving patch and the motion of the take-off limb. Predict the range of landing positions from the measured branch state, approach velocity, available grip, bounded push and air motion along the crossing.
2. For a chosen crossing, aim the last two steps to enter that range. Both legitimate choices must remain achievable after the warning window. On a late approach, use a visible lower route or a real short catch. No invisible launch trigger.
3. At release, record the body’s **world** velocity once. If launch speed is specified relative to the branch, add that contact point’s motion once. If the contact solver has already integrated it, use the resulting world velocity directly.
4. During flight the limbs can reach and the body can rotate. The centre of mass follows external forces. Steering cannot invent sideways momentum. Sweep the forepaws against the moving target including its velocity.
5. The leading paws catch, the elbows yield, the shoulders move and the hindquarters follow. An undershoot may turn into a pull-up. An overshoot may need braking. A landing outside physical reach becomes a genuine miss. Keep a lower catch within the range of the intended recovery cases.

### A numerical test for flight

Disable drag and wind. Use stationary supports and a target **1.20 m across and 0.10 m higher**, measured between the centre-of-mass positions at release and at the intended contact pose. The paws can be ahead of that point. The test duration is 0.40 s, 48 simulation steps or 24 intervals at 60 fps.

| Quantity | Expected value under 9.81 m/s² gravity |
| --- | --- |
| Release velocity | 3.000 m/s across and 2.212 m/s up |
| Apex | 0.249 m above release after 0.225 s |
| Arrival velocity | 3.000 m/s across and 1.712 m/s down |
| Energy check, 0.28 kg without cargo | Kinetic energy falls from 1.945 J to 1.670 J. The 0.275 J difference becomes gravitational potential energy. |

Use an exact constant-acceleration flight update or an equivalently accurate integrator for this case. Require the intended centre-of-mass endpoint within 2 mm before enabling contact. Then reintroduce the moving branch and test earlier and later release. A different branch velocity should change the result. For an isolated test, keep the same relative push and give the take-off point 0.25 m/s upward velocity. At the same 0.40 s the centre of mass should be 0.10 m higher than the stationary case. A 0.20 m difference indicates the branch speed was added twice.

## Motion that sells the close-up

- **Tail.** Root it at the pelvis. Start with 8–12 tapered segments and a small number of bend and length constraints. Give the base active steering and the tip inertia. Limit curl against the body and bark. Couple active aerial tail motion to an opposing body rotation. [The righting study](https://doi.org/10.1093/icb/icab023) concerns unexpected falls, so use it to inform recovery after a slip.
- **Coat and ears.** Drive sparse guides from the same acceleration, gravity and wind as the body. Generating each fibre independently will produce visible noise. Allow the ear tips and tail fringe to continue briefly after the body stops. A compliant solver such as [XPBD](https://mmacklin.com/xpbd.pdf#page=1) is a candidate for these secondary constraints.
- **Wind and falling leaves.** Use a coherent gust that travels across the fork. Larger branches lag, petioles twist, nearby loose leaves tumble with drag, settle on real surfaces or leave the visible area. Keep the dramatic motion out of the player’s sightline. Use one seeded input for all quality levels.
- **Acorn study.** Attach to the jaw with clearance around the muzzle. Bring both paws to the shell, transfer support when the grip closes and release from the actual pose with inherited velocity. Let one small rigid body settle against the bedding and neighbouring nuts. Wake nearby nuts only on contact. The pile can rest once velocities are negligible.
- **Sound.** Combine material, normal impulse and slip speed to choose bite, scrape, thud or rustle. Send the original contact time and position. Drive creak from changing strain and reserve the fracture sound for a real break. Cut footfalls in the air. Time a single landing haptic to the strongest new support event. Resuming or replaying a pose must not fire it twice.

## Acceptance tests before adding more woodland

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
