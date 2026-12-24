# 09 · Weather and seasons

**The shower has stopped. The oak is still wet.** The squirrel crosses the sheltered underside on dry ridges. At the exposed fork a paw presses a wet leaf sideways. A short scrape ends as a claw finds the groove beneath it. The leaf peels off, taps a lower bough and disappears. The next foot meets bare bark in the very same spot. Water continues to drip from the crown.

**[Step E](12-Development-plan.md) of the plan.** The first oak stays dry and sunlit. Its [light breeze](Captures/Measurements/Wind/README.md) moves the outer wood, leaves and shade and changes the sound. The grip and obstacle locations stay constant. Keep that baseline for comparing changes in the weather. The opening sequence is the first weather test. Watch it from behind, listen with the screen covered, then inspect each contact from the side. The weather must change what the animal can do and what the player hears. A convincing rain effect alone cannot pass.

## Four seasons at the same fork

Use the same oak approach so the player can learn it. The table describes the deciduous side. Across the join, a Scots pine keeps its needles and shelter in winter. Give the two trees separate wind area, drip points and snow retention. Test the early-autumn version first. Choose the season and recent weather history at the start of a run. Let weather evolve during the climb. Let seasons change between outings. This is a proposed approach for the British mixed wood, independent of the phone’s calendar.

| Season and first scene | What changes underfoot and in the air | What the player hears |
| --- | --- | --- |
| Spring shower | Buds and opening leaves leave gaps. Water reaches some bark directly and runs down into grooves. Moss yields under a plant. Choose the drier ridge under a branch collar. | Direct taps on wood, lighter patter on new leaves, a damp pad press and the hollow’s last few drips after the rain. Try a fuller dawn chorus on a calm morning. |
| Summer gust | A full crown shelters the inner route. Exposed leaf clusters catch wind and turn, changing drag and the motion of the take-off support. Bright openings dry sooner than shaded pockets. | The gust moves through successive crowns. Broad rustle above, a twig rubbing close by and relative quiet behind the trunk. The tap under a dry foot returns before the shaded moss dries. |
| Autumn leaf fall | A gust releases weakened leaves. Dry litter crumples and shifts. A soaked leaf can adhere, then slide as one sheet. A cleared claw track stays visible. | A leaf brushes another on the way down. Dry litter crackles under pressure. A wet blade sticks, peels and lands softly. A real split in a dead twig sounds sharper and stays distinct. |
| Winter snow, then thaw | Bare twigs expose more of the fork. Snow sits on ledges, adds weight and compresses under paws. A released clump unloads the limb. A thaw creates wet tracks. Local refreezing can cover a groove. | Sparse twig noise, soft compression, a sharper crust giving way, a clump brushing lower branches and later meltwater dripping into the hollow mouth. An icy scrape ends when a hook takes hold. |

Use [Woodland Trust’s English oak account](https://www.woodlandtrust.org.uk/trees-woods-and-wildlife/british-trees/a-z-of-british-trees/english-oak) for leaf, flower and acorn reference and its [red squirrel account](https://www.woodlandtrust.org.uk/trees-woods-and-wildlife/animals/mammals/red-squirrel) for seasonal caching. Keep fresh acorns tied to the appropriate season. A carried nut can come from an existing cache on a winter run. Test both daylight and moonlight. Winter can be dry, an autumn night can be warm and a summer storm can leave a soaked branch.

Use these same conditions for [wildlife](10-Wildlife.md). A sheltered perch can be dry in a shower. A quiet pass behind the trunk is different from a fast approach along a shaking side bough. Keep animals away from the player’s next gap.

## What changes the next step

**Season sets the starting conditions.** Record leaf cover, how firmly leaves are attached, exposed branch area, litter depth and the state left by earlier weather. A snowy opening needs a plausible existing load. Do not grow a deep snow cover in the few seconds before a jump.

**Weather has a direction and a history.** Drive the route from a reproducible timeline of wind vectors, gust fronts, rain or snowfall rate, temperature and light exposure. Derive local shelter from the actual tree and crown. The weather can differ across two faces of a trunk. Time of day changes illumination and drying conditions. It cannot directly switch a surface from dry to soaked or frozen.

**Track individual footholds.** Keep small patches attached to the bark and branch coordinates used by the [contact solver](07-Physics.md). Start with separate patches for the exposed face, lee side, collar, take-off, receiving limb, lower catch and hollow lip. Refine near feet and around abrupt changes such as a leaf edge. A patch stores the following.

| Persistent state | Physical use | Sound and picture from that state |
| --- | --- | --- |
| Grain, relief, slope, shelter and reachable grooves | Establish support, drainage and which claw hooks are available. | Place ripples, drips, impacts and scrapes on the same surface. |
| Water on top and water retained by moss or litter | Work out the exposed film, compression, local grip and retained mass. | Break a reflection under a pad. A small squeeze can push out a drop. |
| Snow mass, depth, compaction, crust and ice coverage | Determine contact height, collapse, the load on the limb and whether a claw reaches wood. | A fresh print, a crust fracture, a second step into the print and a later drip all sound different. |
| Attached leaves, loose leaves and settled litter | Change wind area, move a leaf between the foot and the wood, retain or shed water. | Change the density of rustle. A displaced leaf exposes the matching bark and stops sounding under later steps. |

The same patch supplies [visible detail](06-Photorealism.md) and [sound](08-Woodland-sound.md). Give any leaf, drop or clump that affects contact or causes a distinct impact a persistent identity. Extra particles may illustrate the conditions. Turning those particles off must preserve deposition, branch loads, support, breakage and sound events.

## From a shower to a drying branch

1. **Intercept.** Divide incoming rain between water held above, water falling through gaps and water channelled down the wood. A full crown intercepts some rain, then concentrates drips at specific tips. Oblique rain can wet the windward trunk while the lee face stays sheltered.
2. **Move and store.** Let shallow pockets fill, moss retain water and overflow follow connected downslope grooves. A drip leaving one patch either reaches another or leaves the simulated area. Debit it once. The hollow roof shields the bedding unless there is a real path through the opening.
3. **Load the foot.** Test the pad against the top layer. A slick surface can reduce shear resistance, while an exposed fissure still takes a hook. If wet litter moves, the slip may be between the leaf and the wood. Let the foot follow the moving leaf until it replants or a claw reaches through. Use that relative motion for the scrape and peel.
4. **Dry gradually.** Stop direct rain at the end of the shower. Let retained water drain, drip and evaporate according to exposure. Keep the last wet mark until its water is gone. Leave a distinct sound for the final irregular drips.

[Measurements in two deciduous forests](https://www.jstage.jst.go.jp/article/jjshwr1988/13/1/13_1_17/_article) distinguish canopy interception, water reaching the ground through the crown and water passing down stems. This plan uses those paths. The exact shares, drying times and contact properties need calibration for the chosen oak.

**Water check.** In a controlled example, expose a horizontal 0.025 m² collector to 12 mm of rain per hour for 60 seconds. Before any losses that gives 0.2 mm of water, about **5 g**. The increase in storage plus evaporation, transfer to other patches and runoff leaving the scene must account for that input. Count transfers between patches only once across the whole tree. A spray particle is never a second source of water.

## A gust travels through the crown

Sample one wind field at each branch, the animal, the falling objects and the listener. The near crown can move first, the heavier branch can lag and the squirrel can push off as the wood rises. At the fork, layer the readable approach gust onto the existing weather once. Preserve the sign and timing of the combined wind in the leaves, coat, shadow and sound.

- **Wood.** Use air velocity relative to the moving branch. Apply force at the exposed area, with a lever arm back to its attachment. Let leaves fold and turn. When the leaves come off, the remaining wind area, retained water and rustling surface decrease together.
- **Animal.** A modest crosswind can deflect the body in flight. Include it when assessing the gap. Use the same relative air for fur motion and the rush around the head. Keep the mass trajectory continuous through release. No extra sideways shove at a trigger.
- **Leaves.** A vulnerable leaf releases once its attachment gives way. Carry the twig’s velocity into the fall. Let the blade turn, flutter, catch, collide, slide or settle. Transfer its water and mass with it. A dry leaf can lift again. A wet one may stay until peeled. Keep a nearby leaf in the simulation when the camera turns away.

**Wind check.** For a fixed test plate with unchanged drag coefficient and area, doubling relative wind speed should quadruple drag. Reversing the wind reverses the force. Air moving with the plate gives zero relative drag. Use [NASA’s drag equation](https://www1.grc.nasa.gov/beginners-guide-to-aeronautics/drag-equation/) for this control. [Seasonal measurements of wind force on a tree](https://www.sciencedirect.com/science/article/pii/S0167610524003295) show why a flexible leafy crown needs a changing effective area. Never prescribe the same sway again in the renderer.

## A snowy branch has two heights

The foot first meets snow. The hard wood lies underneath. Compress the snow according to load and contact area. A crust may hold briefly before it breaks. A claw can only catch the bark if the tip reaches an accessible groove. On the next step a compressed print has less loose material to displace. A compacted patch can remain heavy even when it looks much thinner.

Track the water content independently of visible depth. Deposit snow on exposed upper surfaces, in catches and against obstructions. Allow slope, shelter, adhesion, accumulated load and motion to influence shedding. A falling clump removes its weight at release, inherits the local motion and produces a second event only if it hits something. Melt transfers mass to liquid storage. Refreezing transfers it to ice. The retained total drops only as water or material leaves the patch through drainage, shedding, evaporation or sublimation.

**Branch check.** Use the example limb from the [physics plan](07-Physics.md). Hold stiffness at 137.3 N/m and damping at 2.52 N·s/m. Use the same reference point as the tip test and add a compact load there. Ignore the animal and wind.

| Controlled comparison | Expected result |
| --- | --- |
| Dry effective mass of 0.35 kg | Damped oscillation near 3.10 Hz. Set the unloaded resting position as zero. |
| Add 2 mm of retained water equivalent over 0.025 m² at the tip | Add 50 g, about 0.49 N. Expect about **3.57 mm** extra static sag and **2.91 Hz** oscillation about the new resting position. |
| Compress that snow, then melt it in place without runoff | The visible contact height changes. The same 50 g remains on the limb. With stiffness and damping held fixed, equilibrium sag stays the same. |
| Shed the full load without a kick | The equilibrium returns to the dry value. The branch starts from its current bent pose and rebounds. It cannot jump straight to rest or play a second release. |

These are calculated test values. A distributed load needs weighting by position. [Snow water equivalent](https://www.drought.gov/what-is-drought/snow-drought/glossary) describes the water held in snow. [Research on snow and tree sway](https://agupubs.onlinelibrary.wiley.com/doi/10.1029/2021WR030972) also identifies thermal effects. That study concerns conifers. Calibrate the oak separately and keep the first test at constant wood properties.

## Keep weather fair and repeatable

For the first route, prepare the six conditions below. Run each in sunlight or under an overcast daytime sky as appropriate, then at night. Use matching initial speeds, steering tests and cameras. A change in the weather may change the result. A change in render resolution, audio output or camera must preserve the result for the same inputs and weather.

| Test | Physical result to check | Listening test |
| --- | --- | --- |
| Spring rain begins, then clears | Exposed bark wets first. A sheltered hold stays available. Wetness persists after the shower. | Rain reaches leaves and bare wood differently. Scattered drips outlast the steady rainfall. |
| Summer gust, full canopy | Compare a still run, wind from either side and the same gust with a bare crown. Measure tip movement and flight endpoints. | Rustle follows the gust across space. The bare version loses the leafy rush while the loaded wood can still creak. |
| Autumn, dry leaf then wet leaf | Track one blade from stem to catch to paw. Repeat with the same approach after it has moved. | Dry crackle, wet peel, then an exposed bark contact. No sound from an absent leaf. |
| Winter, powder then packed track | Compare the first paw with the next paw in the same print. Check loaded sag before and after shedding. | The second plant moves less powder. A released clump has one departure and a separate lower impact if it lands. |
| Thaw, drainage and local refreeze | Follow the water into a groove and check it blocks a hook only where ice actually forms. | Crunch gives way to dripping, then a short hard scrape on ice. No continuous drip from a frozen outlet. |
| Cold, bare, dry winter wind | Keep the fork legible with no leaves, rain or snow. Confirm the sheltered path, leap and lower recovery. | Hear air and twig movement without a summer canopy or a snow crunch. |

**Acceptance.** Check the [difficulty-specific warning windows](04-Nutty.md) in first person and chase. Every case needs a readable branch dodge, a broad connection and room to settle on the new trunk. Where a leap is offered, show a clean landing, a lower catch and a real miss. Repeat muted and with Reduce Motion. If weather hides a gap, change the approach or shelter before offering that condition.

Once the two-tree route is established, repeat on a wet collar, a displaced leaf and a snow-loaded limb. Then run the full matrix and the [warm-phone checks](05-iOS-Metal.md). The examples in this plan have yet to be tested.
