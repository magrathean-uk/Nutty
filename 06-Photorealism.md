# 06 · Making the woodland look real

**The first art test is a near miss seen through the squirrel’s eyes.** Run up the sunlit side of the oak. Show a thick branch collar looming ahead, the last front paw taking hold beside it and a strip of clear bark beyond. The claw catches a ridge, the wrist folds, moss parts and the shadow stays attached. Inspect from the side in authoring. A playable chase camera comes later.

[Compare the four main forks at the same distance](Captures/Four-branches.jpg) and [watch the wind before moving](https://github.com/magrathean-uk/Nutty/releases/download/woodland-04/Breeze-and-climb.mp4). The current geometry has twelve different branch profiles, green and dry oak leaves, live stem attachment and exposed grain on the stubs. The [sky and wind tests](Captures/Measurements/Wind/README.md) check motion. The far trees still share one projected photograph. Judge the joins, the paws, the close bark and repeated leaf outlines at normal play speed.

The target is photographic detail at normal speed, in a paused frame and through a slow camera orbit. It must survive a change of direction. Use the supplied film as a reference for scale, material response and light. Real squirrel movement and original woodland reference photography must also inform the work. A dramatic lens cannot rescue a synthetic-looking animal.

**Next close-up.** [Compare the first wrist in opposing gusts](16-Fur-and-forest.md). Keep the claws anchored while a patch of longer hair parts to show the undercoat. Move round the trunk into shelter. Check the same gust on a curled leaf and in the sound. Give the first six sections of the branch as much shape variation as its tip.

## Why the phone view can still look flat

The first phone playtest flagged flat wood and leaves that seem to move together. The [four approach views](Captures/Four-branches.jpg) show strong bark colour and different limbs, but the long sides of the trunk follow much the same curve. These are likely causes to isolate.

| What the renderer does today | What to change first | What would prove it helps |
| --- | --- | --- |
| [The course](Game/Sources/World.swift) uses a 0.30 m nominal radius. [The mesh](Game/Sources/Oak.swift) adds ribs, height relief and collars, but starts the overall taper beyond 18 m. | Shape a single three-metre section around a fork. Let the centreline lean slightly, one side swell under load and the opposite side flatten. Carry a tapered, oval cross-section and irregular growth ridges into the next section. | In plain grey under side light, see where the wood splits. In a sideways lean, one ridge should hide and reveal the next. Compare against the same view of the current oak. |
| The base grid has 144 divisions around and 1,152 over 25 m. At the nominal radius that is about 13 mm across and 22 mm vertically. Much finer structure currently comes from shading. | Reconstruct a few raised lips, fractured plates, recessed seams and knot edges in actual geometry within paw reach. Use the same source heights for the claw, visible surface and shadow. Reserve fine normals for pores and fibres. | Near a planted claw, a broken plate cuts the skyline and casts a small shadow that moves with the light. It holds still relative to the claw in a turn. Check against a real oak at matching distance. |
| A large amount of detail competes on the same face. | Let grain wrap the knot. Group moss into sheltered folds. Thin it over worn high points and darken only contact crevices. Test a low side sun with soft sky fill, then shade. | Rotate the light with the camera fixed. The lit edges swap sides, moss stays rooted and the gap remains legible in shadow. |
| Much of the distant canopy in [the current sky](Game/Sources/Forest.metal) shares one projected image. | Put a few real near twigs and separate middle-distance crowns against it. Add the receiving tree at its true distance before take-off. Leave the sun at infinity. | A side lean reveals foreground occlusion, slower middle-distance drift and the far sky. The destination cannot swim or jump as it becomes playable. |

**First comparison.** Use a locked tilt trace, sun, lens, exposure and output. Capture the current fork, then change shape alone, then add bark relief, then lighting. Repeat in grey, with the existing maps and in motion. Keep 8K source masters. A larger colour map cannot change the outline. Keep only steps that improve the view at phone size and recheck [frame timing](05-iOS-Metal.md).

## Make one gust visible

[Current leaves](Game/Sources/Oak.swift) have separate offsets and 14 scanned appearances, but each is a four-corner plane. The [shader](Game/Sources/Forest.metal) drives the tips from the same 1.13 radians per second and its harmonics. The base pattern repeats in roughly **5.56 seconds**. The surrounding photograph cannot animate its individual leaves. Increasing the swing of the whole canopy would accentuate that rhythm.

1. Let a gust cross the crown in world space. Heavy limbs yield slowly and the exposed ends move further. A twig follows its parent with some delay. Sheltered clumps can stay nearly still.
2. Pin each near leaf stalk to its exact moving twig. Give each blade stable differences in size, stiffness, mass, curl, twist axis, damping and response speed. Bend the midrib, twist the tip and let the underside catch light. Vary the gust over time without fresh random jumps each frame.
3. Use a few folded sections on the nearest blades, simpler silhouettes further back and group motion at distance. Carry phase across changes of detail. Use the same motion for near shadows and highlights. Keep the broad shade maps for the distant canopy. Group [rustle by twig](08-Woodland-sound.md).
4. Let a dry tip rattle after its neighbours settle. A wet leaf hangs heavier and returns slowly. In autumn a loose leaf can detach, tumble and tick against wood. Keep weather effects on grip for [phase 4](09-Weather-and-seasons.md).

**Reject synchronised motion.** Hold the camera for 20 seconds on three adjacent leaves and a sheltered cluster. Inspect the moving tips relative to their own stalks at normal speed and slowed down. Repeat at the old 5.56-second interval and during a turn. The gust should be recognisable across the branch, while the three leaves peak and settle differently. Reject detached stems, identical cycles, shimmering silhouettes, shadows that freeze under a moving leaf or a rustle during a lull. Repeat with Reduce Motion and pause. Keep obstacle roots and safe gaps stable in this dry test.

## First establish a reference for the game itself

1. **Lock physical scale.** Put a metric ruler in the future authoring scene. Check one paw, one claw, a 26 mm acorn, a bark plate and an oak leaf together. Keep all meshes, collision, camera movement and lighting distances in metres.
2. **Finish one branch collar first.** Author the trunk and wood ridge as a continuous surface. Start with the [collected scans and lighting](13-Asset-register.md). Check scale, grain direction and the fork against real oak. Show the front limbs and the whole animal’s correct shadow in first person. Extend the result to four dodges. Save chase grooming, transfers and the hollow for later.
3. **Produce paired views later.** Use the same original geometry, camera transform, pose, exposure and sun in a high-sample offline render and the iPhone renderer. Keep one neutral material view, one backlit view and one moving sequence. The offline image tells us what lighting and detail the phone loses. A separate comparison with real photos tests the art itself.
4. **Inspect at phone size and at full resolution.** View sunny and shaded sides, a stationary frame, a slow orbit and full-speed play. Compare a silhouette mask, diffuse light, glossy light, shadows and final colour separately when the cause of a difference is unclear. Review without version labels.

The comparison render is a future art tool. Every frame of the playable course must respond to live input, including the crossing and the close-up.

## Prepare materials with a known scale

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

### First bark references

Use the [portrait detail](Materials/Oak-8K/Oak-contact-8K.jpg) to judge how fine fissures, lichen and moss should react to light. The [join study](Materials/Oak-8K/Oak-join-8K.jpg) puts both the A-to-B change and the wrap in the middle. Inspect the light lichen and moss patches that recur away from the join. These flat studies cannot establish how a ridge looks from the side. Check the real fork against measured photographs before fitting a claw.

## What deserves real geometry

The [film’s bark generator](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/tex_bark.py#L7-L74) describes a 0.8 × 1.6 m tile at 2048 × 4096 and a 0.1 m tile at 1024 × 1024. Their nominal sampling pitches are 0.39 mm and 0.098 mm before UV remapping. The mesh uses different mappings on different limbs. Retain the hierarchy and measure the finished asset in world space.

At a proposed 76° vertical perspective field and 2,088 internal pixels of height, a 1 mm feature facing the camera spans about **6.7 pixels at 20 cm, 1.34 pixels at 1 m and 0.33 pixels at 4 m**. This pinhole estimate is for the centre of the image. Recompute from the actual projection and closest visible depth. It explains why a claw needs real curvature while its finest scratches can live in a roughness map.

| Projected feature at the internal rendering size | First representation to test |
| --- | --- |
| Wider than 3 px, cuts the outline or supports a foot | A shaped mesh or displaced strip. Geometry that determines contact stays consistent through quality changes. |
| About 1–3 px on a surface | Normal, height and roughness detail. Retain a thin strip of true relief on profile edges. |
| Under 1 px | Prefilter into colour, roughness, directional sheen and coverage. Remove subpixel geometry that glitters. |
| Distant wood against the sky | Group several branches into stable crown shapes with open gaps. Use depth-separated trees that retain parallax. Reserve view-dependent impostors for far silhouettes only. |

Begin with 20% hysteresis around transitions. Change between adjacent representations by blending shape or matching coverage. Never swap a whole tree on a camera cut that may not happen. Test with the camera moving back and forth. Collision and contact do not change when internal resolution drops.

### Three details to measure in the first close-up

- **Moss height.** [geo_floor.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/geo_floor.py#L75-L87) starts each tuft on a disc about 27 mm across. Shoot lengths start at 6.5–12.5 mm and taper towards the edge. [stage.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/stage.py#L96-L101) scales instances on the running limb to 34–78%. That gives an approximate central shoot range of 2.2–9.8 mm. At 20 cm, even a 3 mm tip seen side-on can span 20 internal pixels. Preserve clumps, parallax and the depression under a paw there. At 4 m the same tip covers about one pixel.
- **Ageing leaf.** [mats.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/mats.py#L21-L31) shifts roughness from 0.40 to 0.66, reduces the specular level and changes the default translucent mix from 0.50 to 0.27 as the leaf dies. These are shader controls. In Metal, light the same leaf front and back, split the available light between reflection, transmission and absorption, then check the vein shadows. A dead leaf should look duller and pass less light.
- **Shadow softness.** [stage.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/stage.py#L9-L15) gives the sun an angular diameter of 0.0093 radians. For a flat receiver perpendicular to the light, a leaf 10 cm above it makes a penumbra about 0.93 mm wide. A canopy gap 3 m away spreads that edge to about 28 mm. Test a crisp, attached paw shadow and a softer canopy pattern in the same frame. A single blur radius will miss one of them.

### The coat is the hardest material

The film’s [rig.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/rig.py#L5-L14) shades hairs with darker roots, a warm band, variable tips and a lighter underside. Preserve the colour ordering across four scales.

- **Undercoat.** The animal must look solid and anatomically correct with all strands disabled. Groom direction follows the ribs and limb rotation. Occlusion is strongest at the roots and where the body folds.
- **Clumps.** Lock small tapered meshes to a stable skin triangle or bone-weighted root. Vary length and breakup with a persistent seed. Keep the centre dense. Use sparse, tightly cut ribbons only where a silhouette needs them.
- **Light.** A flow-aligned reflection moves along a clump as the animal turns. Backlight comes from the sun and is shadowed by the same leaves as the ground. Keep darker fur at the fingers so claws stay distinct.
- **Motion.** Simulate a small number of guides on the tail and longer tufts. Let nearby fibres follow. The tail base leads, the outer guard hairs lag and settle. Evaluate the previous pose too when temporal reconstruction is active.

Review the animal under front light, backlight and full shade with the environment turned down. A uniform rim light, alpha shells through the body and individual sparkling pixels all fail.

## Light the actual space

The key settings are spread over several files. The call in [scene.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/scene.py#L65-L78) overrides the defaults in [stage.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/stage.py#L9-L15). The film uses a 27° sun elevation, 35° azimuth, warm colour weights of 1.00 / 0.83 / 0.62, sun energy 9.5 and sky strength 0.21. Those last two numbers belong to Blender’s setup. Calibrate the Metal scene using a grey diffuse sphere, a glossy sphere and white bark in both sun and shade.

1. **Direct sun.** Use one fixed world-space direction. A narrow near shadow covers the animal, paws, bark, landing and nearest moving leaves. Snap its light-space centre to texels. Test a 1,536-square map covering 3 m, about 1.95 mm per texel. It cannot resolve every claw. Use small analytical contact shadows anchored to the receiving surface. Tighten the shadow bounds for the hollow.
2. **Dapple.** Prepare a light-space transmission map of the canopy outside the dynamic shadow set. Store broad holes and soft partial cover. Let wind distort it gently in world coordinates. Exclude the leaves already casting live shadows. Compare the same patch on bark and fur when a leaf passes.
3. **Indirect light.** Bake low-frequency directional irradiance at intervals along and around each route, above and below the crossing and inside the hollow. Interpolate nearby probes with visibility checks. Use a room boundary at the lip to stop bright outside light bleeding through the wall. Sample the bent branch in its current world position.
4. **Gloss.** Use a prefiltered environment and a compact reflectance lookup with energy-conserving diffuse and specular shading. Broaden distant highlights as normal detail shrinks. The film gives the shell roughness around 0.20–0.34 and the cup 0.85 in [mats.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/mats.py#L75-L87). Use those as starting references and check the reflected shape.
5. **Small reflected light.** [extras.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/extras.py#L56-L60) deliberately fills the hollow opening. [extras.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/extras.py#L160-L166) adds warm light below the eye during the acorn inspection. Model a soft contribution from the bright entrance and sunlit cream chest. Fade the latter with orientation, occlusion and distance. Check that it disappears in shade.
6. **Air.** [air.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/air.py#L5-L17) combines distance extinction after the first metre with a cool sky and broad and narrow warm lobes towards the sun. Its coefficient of 0.005 per metre gives roughly 91% transmission at 20 m and 61% at 100 m. Evaluate a cheap distance term inside the material pass. Keep atmospheric haze clear of branch silhouettes. Reserve the rising mist boundary for the optional challenge.

### Spend the extra work at the hollow

The film prepares a 1,500-square sun depth map over just 24 cm, then integrates lit dust at half dimensions with up to 36 steps and three shutter positions. It limits that work to the vicinity of the hollow. See [sunmap.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/sunmap.py#L7-L11) and [post.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/post.py#L67-L90).

For the game, precompute a small light-visibility volume for the opening. Start with a shaped beam inside the cavity and a few world-space specks that brighten only in the light. If the beam breaks under an orbit, compare a local low-resolution integration clipped to the visible hollow. Charge any depth resolve and extra render pass to that comparison. Trade distant tree detail for the close view while preserving 60 fps.

## Show what the paw will meet

The [weather simulation](09-Weather-and-seasons.md) owns surface condition. Keep the material maps anchored in the same local coordinates as the moving wood. View the approach, contact and aftermath from both sides. Compare against photographs of the same bark dry, freshly wetted and partly dried under matching light.

| Change | What the camera should show | Failure |
| --- | --- | --- |
| Rain and wet bark | Broken highlights follow exposed ridges. Darker damp pores and moss can stay wet after the surface film drains. Drops collect under edges and run along grooves. Keep the hollow roof effective even in angled rain. | One gloss setting covers the whole oak, rain falls through solid wood or water slides when the branch bends. |
| Wet animal | Group damp guard hairs into narrow clumps. Let the exposed side of the tail catch the rain first. Flatten the coat under contact and let droplets leave on a shake. | Uniform varnish, indoor rain or a dry silhouette the instant the shower stops. |
| Snow and ice | Build depth and overhangs along the upper contour. Preserve a compressed print in the visible surface. As the tip unloads, show the missing patch and the departing clump. Use a thin highlight over ice with a clear edge to exposed wood. | White paint on a vertical trunk, floating toes, footprints healing between frames or a whiteout that masks the landing. |
| Leaf fall and wind | Retain identifiable leaves near the route. Match their cast shadows, rotation, impact and resting side. Let a claw reveal the bare patch underneath. Remove the old shadow when the leaf moves. | A leaf appears under the foot from nowhere, returns to its twig on a camera turn or drifts through a solid limb. |

Prepare reference views of the same oak opening in spring, dense in summer, thinning through autumn and bare in winter. Match shadow coverage and indirect light to the crown. Overcast rain softens the direct light. Avoid a summer canopy shadow over bare branches or a shaft of hard sunlight during thick cloud. Preserve usable contrast between snow, pale sky, claws and dark fur.

## The same route by moonlight

The film gives us a daylight reference. For night, use separate woodland photographs with known exposure and a matching [night recording](08-Woodland-sound.md). Use one time of day and one wind field. If a gust is heard crossing the next crown, the leaves there must move and change the pattern of light. Check the timing from both sides of the branch.

- **Dusk.** Let direct sun leave the route. Blend between prepared sky, canopy and hollow lighting for adjacent times of day. Keep a recognisable warm horizon for as long as the reference supports it. Fade the direct shadow before switching direction. Keep at most one live directional shadow map.
- **Night.** Use cool skylight between dark trunks, sparse moonlit edges and soft reflected light on the underside of the muzzle. Remove the daylight beam and warm chest bounce when there is no source. Keep black bark and fur distinct by shape, reflection and texture. Avoid a uniform blue wash.
- **Reading the fork.** Frame the flexing branch against open sky. Preserve the pale underside of a turning leaf where the light reaches it. In a bare crown show the moving twig silhouette and the opening beyond it. The safe route and the landing must remain readable without an owl, a crack or a glowing marker. If they disappear on a dim phone, change the view or silhouette first.

Replay the same six views in moonlight with matched poses. Inspect the twig before and after separation, its shadow, its attached leaves and the sound position. Include a continuous dusk transition. Reject light popping at the switch, a daylight glow inside the hollow or exposure that turns night into day.

## Keep the climb legible

A branch grows out of the trunk. Show the collar widening into the path early enough for the player to act. Give its lower edge relief against the sky or bark. Preserve the opening beside it even when the sun moves behind a cloud. A leaf brushing past and the tip of a nearby wing should read as lighter, yielding shapes.

Compare the [three trees](04-Nutty.md) at running speed, in both views and in winter. Keep pine needles distinct from bare deciduous twigs. Check that birch bark still separates from fresh snow. A [visitor](10-Wildlife.md) gets the same light, wind, occlusion and contact shadows as the tree it stands on. Never refocus on it during a dodge.

## Camera, colour and focus

- Use the [current camera](Game/Sources/Renderer.swift) for comparisons. It starts at 76° vertically and widens on narrow screens, to about [84.8° at the 17 Pro Max aspect](15-Effects-and-immersion.md). In first person keep the forepaws low and the opening ahead sharp. In chase keep both the tail and head below it. Let nearby surfaces sweep by and the distant forest hold still enough to show height. During a decision, keep the closest paw and intended landing sharp. At rest, allow a short focus change to the acorn, with the paw outline protected against background blur.
- Keep lighting scene-linear. Begin with an SDR display target for comparisons with the supplied film. The film’s [lut.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/lut.py#L7-L20) prepares two 65³ tables spanning about −14 to +8 stops. [post.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/post.py#L171-L207) selects the higher-contrast AgX look, applies exposure compensation and adds subtle warmth to highlights. Start with an original 33³ transform. Compare a larger one only if smooth gradients break or reds clip. Preserve a single display transfer at the end.
- Set a slow exposure curve for open wood, canopy and nest. Let the eye adapt without cancelling the contrast between them. A leaf crossing the lens must not pump the entire exposure. Preserve detail in sunlit fur and the dark underside of the tail.
- Leave strong motion blur, grain, eyelid cuts and chromatic fringe off during the first comparison. A still frame should already look convincing. Test a restrained glow around real highlights. If blur is later useful, limit it to fast peripheral motion and exclude the route, silhouette and interface.

## Six references for the art review

Start with the vertical scramble at 25.33 s. Borrow the relief and backlight tests at 5.00 and 10.50 s for the [single oak](12-Development-plan.md). Evaluate the actual first-person near miss. The landing belongs to the transfer phase. The acorn and hollow remain optional close-up studies.

| Film reference | Future test on the phone | Failure to look for |
| --- | --- | --- |
| 5.00 s | Run up a ridged, mossy branch. Stop and reverse the camera. | Flat relief, texture sliding or glitter in the distance. |
| 10.50 s | Stretch against a bright opening with trees at several depths. | An opaque wall of leaves, a glowing fur edge in shadow or a target hidden by the hands. |
| 12.16–12.50 s | Watch the landing at full speed and one quarter speed from the side. | Foot drift, a delayed shadow, floating moss or a bounce before contact. |
| 17.50–20.00 s | Turn an acorn under a low sun. Put it down and pick it up. | Identical gloss on nut and cup, a detached grip or a permanent screen-space highlight. |
| 25.33 s | Climb through sky gaps with the camera passing the seam. | Broken scale, foliage shimmer, exposure pumping or a branch appearing late. |
| 28.00 s | Enter the hollow, deposit the acorn and look back out. | Crushed bedding, light through a solid wall, clipped fur or a visible change of model. |

**Acceptance needs motion and stills.** Review on the phone with the HUD hidden for image quality, then with the actual interface for play. Repeat with bloom, depth blur and any temporal reconstruction disabled to expose defects. Re-enable each effect separately. Keep the most convincing stable version that passes the timing and physics checks.
