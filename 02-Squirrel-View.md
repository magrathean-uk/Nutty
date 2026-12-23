# 02 · Why the forest in the film feels real

**The illusion starts with scale.** A patch of moss is a hill. The claws reach the bark before the camera settles. A landing bends the branch. When the animal stops, the forest keeps moving. Those relationships are worth more to Nutty than a full screen of blur.

The supplied `Opus 5.6 can make all of this from a simple single.mp4` is a 30.000 s H.264 film, 1920 × 1080, 30 fps, 900 frames, with 48 kHz stereo AAC. I inspected frames across the whole clip, listened to the full soundtrack, checked timing against the local file and read the published production scripts. No frames, sounds or scripts were added to the project.

## Provenance

Exa surfaced the text of [Daniel Zambrini’s post](https://x.com/DanielZambrini/status/2135352552531108343) through indexed reposts and led to [the Squirrel View repository](https://github.com/Zambrini/squirrel-view-opus-5-6). The actual sequence, length, resolution, slow leap and two blink cuts match the [published production notes](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/README.md). That is strong identification. The repository contains source without a reference MP4 to compare byte for byte.

Zambrini credits Opus 5.6 and reports a single prompt, 10 h 40 min at maximum effort and 28 Python scripts. The [inspected revision](https://github.com/Zambrini/squirrel-view-opus-5-6/commit/fa49103ac98f76af4641946278794ffd9e3a49cf) contains 28 Python files totalling 2,479 lines, counting comments and blank lines. The prompt history, elapsed agent time and degree of human intervention cannot be established from the film. The author separately reports about four hours of picture rendering. The overlap between those two timings is unknown.

## Watch and listen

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

## How it was built

| Evidence in the source | Why it matters in real time |
| --- | --- |
| [Bark](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/tex_bark.py#L1-L10) separates large ridges from close grain. [Branches](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/geo_trees.py) grow recursively. [Leaves](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/tex_leaf.py#L1-L12) have different ages and a vein mask. | Build an original tree kit offline. Let geometry carry silhouettes, painted or generated normals carry grain, and a shared material vary the age of leaf clusters. Keep physical scale consistent. |
| [Paw geometry](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/geo_paw.py) includes a shaped forelimb, joint weights and grouped fur. [The scene](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/scene.py#L75-L95) moves the landing limb and its moss together. | A convincing paw needs a wrist, spreading digits, planted claws, shoulder compression and release. Move attached moss with the wood. A close chase view also requires a detailed back, hips, hind feet and the entire moving tail. |
| [The leap](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/film.py#L83-L87) stretches **0.655 s** of ballistic travel over **2.60 s** of screen time. Two cuts at 12.80 and 26.00 hide under blinks. | The film gets nearly four times as long to show a leap. Start with a short real-time crossing. Give the player time to choose **before** launch. |
| [Camera and render setup](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/README.md) uses Blender Cycles, a wide fisheye view, focus changes, motion blur and linear imagery. [Sampling](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/render.py#L10-L17) varies from 26 to 56 samples per pixel. | Spend quality where the player looks. Prepare indirect light and textures in advance. Retain changing sunlight, paw shadow and wind response in Metal. |
| [Finishing](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/post.py#L30-L44) can consult neighbouring images on both sides of a frame because the eye path is known. Dust, glare, eyelids, tone mapping and grain follow. | A live camera cannot see future player inputs. Use current depth and stable mipmaps first. Test any history-based filter against thin branches and fur in motion. |
| [Sound](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/audio.py#L92-L119) uses the timed contacts, material and spatial position. [A change in the mix](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/audio.py#L26) precedes the threat. | Trigger original sound variations from actual contacts. Mix wind, feet, canopy and warning separately. Reserve quiet for anticipation. |

At the author’s **16 s per frame** on an M3 Pro, 900 frames take about four hours. A live 60 fps frame gets **16.67 ms**. The ratio is about **960 to 1 in time available**, across different machines and workloads. It is neither a chip benchmark nor an estimate of how long a port would take. At 120 fps the interval falls to **8.33 ms**. That doubles the ratio to roughly 1,920 to 1. Use the 25.33 s scramble as the [first motion reference](12-Development-plan.md).

## What the source actually computes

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

### What the counts mean

I calculated these figures from the generator parameters. They describe the detail available across the set before visibility and shading are considered. Measuring the actual workload requires a running renderer.

| Film detail | Source scale | Practical inference |
| --- | --- | --- |
| Running limb | [geo_hero.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/geo_hero.py#L47-L55) uses about 2,700 axial rows, 330 points around each. Approximately 891,000 vertices and 1.78 million triangles if triangulated. | Keep a dense strip near a planted paw. A distant taper needs few vertices. |
| Moss on wood | [5,200 + 1,500 + 5,200 placements](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/stage.py#L96-L101), each with 95 shoots of 20 quads. That represents **22.61 million quads** before culling, excluding the ground. | Instancing saves duplicate data. It does not remove the cost of shading, small triangles and overdraw. |
| Forelimbs | [geo_paw.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/geo_paw.py#L62-L69) generates 98,000 four-point hairs per side. Each side samples 3,600 clump centres and gives roughly 7% of roots guard-hair treatment. | Preserve direction, clumping, guard hairs and light at the contour. Match the projected appearance as the camera moves. |
| Leaf blade | A near template uses 24 × 4 quads before the stalk. A far one uses 4 × 2. The eight atlas cells encode ageing, with a separate vein map. | Larger leaves need curved edges and different front and back responses. Small leaves need stable coverage. |
| Acorn | [Shell and cup](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/geo_floor.py#L157-L168) use a nominal 26.2 mm nut length and 210 scale centres across the cup. | Fine relief belongs in a bake except where it cuts the outline in the close-up. |

### Useful optical clues

- The [equisolid camera](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/stage.py#L82-L84) uses 21 mm with a 36 × 20.25 mm sensor. Its projection gives roughly **101.5° horizontally and 55.8° vertically**. The 180° fisheye setting limits the light cone. The sensor crops the usable view. A normal 101° perspective projection will distort the edges differently.
- The motion track is prepared at 480 Hz, then sampled at three instants per 30 fps frame. The shutter fraction of 0.42 in [scene.py](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/scene.py#L69-L78) means about **14 ms** exposure. Using 14 ms in live 60 fps gameplay would smear almost a whole frame.
- The [temporal clean-up](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/post.py#L40-L50) can consult up to three earlier and three later frames. It rejects large viewpoint changes and downweights inconsistent depth and colour. It is allowed to use no neighbours at all.
- The [final branch switch](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/scene.py#L87-L95) follows frame numbers. The game needs continuous transitions under arbitrary reversal. Freeze a camera directly at a detail boundary and orbit in both directions.

## What we hear when the branch gives

The film’s [audio generator](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/audio.py#L1-L7) synthesises a 30-second stereo mix at 48 kHz. The same motion track drives the camera and soundtrack. Its [final mix](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/audio.py#L190-L197) groups five layers of ambience, birds, the hawk, close sounds and rushing air. The supplied MP4 contains the finished stereo track. Individual layers can be traced in the source, but cannot be measured separately in this file.

| Trick in the film | What to keep for Nutty |
| --- | --- |
| [Claws, moss and litter](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/audio.py#L34-L44) use short, unevenly spaced ticks, a softer pad impact and a different texture for each surface. [Footfall timing](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/audio.py#L108-L117) can invent hind feet in a gap and suppress ordinary steps at the known landing. | Use events from all four actual feet. One paw strike can contain several tiny claw contacts. Avoid a second generic landing sample on top. |
| [Take-off and impact](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/audio.py#L125-L132) put the first creak at 9.62 s. A separate landing starts at 12.155 s. Five claw clusters arrive 0, 12, 31, 52 and 85 ms later. The leaf envelope follows the 3.1 Hz bend. A creak sounds at +50 ms, then plays backwards at +300 ms. | Separate impact, grip, flex and leaf shake. Record the wood loading and unloading independently. The film layers a creak over a bend. The wood stays intact. A crack in the game needs a physical cause. |
| [Forest sources](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/audio.py#L65-L88) have positions, a moving listener, propagation delay and different reflections for the wood and the hollow. [The exterior mix](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/audio.py#L92-L105) filters the forest as the head moves inside. | Keep the robin in its tree as the player circles. Keep its phrase going behind the lip while the acorn strikes the floor nearby. |
| [Breath, heart and rush](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/audio.py#L146-L175) change with the scene. [Bird suppression](https://github.com/Zambrini/squirrel-view-opus-5-6/blob/fa49103ac98f76af4641946278794ffd9e3a49cf/src/audio.py#L21-L27) follows a known threat. | Let effort and relative air speed drive breathing and rush. Night needs its own recorded woodland, with long quiet intervals. The film supplies no night reference. |

### Measured landing in the supplied MP4

I decoded the AAC stream directly to 48 kHz stereo floating-point samples in memory. Each row covers 150 ms. RMS is the square root of mean sample power across both channels, expressed in dB relative to full scale. The last column shows the level change after averaging left and right to mono.

| Time in seconds | Moment | Stereo RMS | Change in mono |
| --- | --- | --- | --- |
| 12.000–12.150 | Final approach | −15.58 dBFS | −3.16 dB |
| 12.155–12.305 | Impact and grip | −12.74 dBFS | −0.22 dB |
| 12.305–12.455 | First rebound | −18.66 dBFS | −1.04 dB |
| 12.455–12.605 | Settling | −19.26 dBFS | −0.92 dB |
| 12.605–12.755 | Tail of the sound | −21.91 dBFS | −1.71 dB |

On a 10 ms grid from 12.00 to 12.60 s the strongest window begins at **12.16 s**. The first 150 ms of impact lose only 0.22 dB in mono. The approach loses 3.16 dB. The initial impact also measures **5.92 dB higher in RMS** than the following interval. Keep the first contact audible on a single speaker and let the sound fall away quickly enough to hear the wood answer. These values describe this particular mix. They set no loudness target for headphones or the phone.

The [woodland sound plan](08-Woodland-sound.md) translates that timing into an interactive landing and defines a separate night reference.

## Brightness measured in the supplied MP4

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

## Measured colour references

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

## The portrait problem

A centre crop from 16:9 to 9:19.5 at equal height retains only **26% of the width**, about 498 of the original 1920 pixels. At 10.5 s that would lose much of the outstretched forearms. Compose in portrait from the start. Hold the next fork above centre, keep the tail clear of it and let the sky occupy the top of the frame. Check a short, wide phone as well.

Use **5.00**, **10.50**, **17.50**, **20.00**, **22.50** and **25.33 s** to review surface speed, depth, scale, handling, silhouette and ascent respectively. Review each in motion as well as paused. A convincing still can conceal sliding paws, flickering leaves or an unreadable turn.

The public revision examined had no top-level licence file or explicit reuse grant in its README. Keep its scripts as research references. Create original game materials, models, sound and motion.
