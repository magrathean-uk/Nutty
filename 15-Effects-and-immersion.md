# 15 · Effects and immersion

**Discussion notes · 23 December 2026.** The goal is one convincing near miss and one landing on the [endless route](04-Nutty.md). Keep the gap unmistakable at speed. These are experiments for the next build. The phone still has the [first oak](Game/Gameplay.md).

## The moment to aim for

A gust turns a few leaves pale side up. A gap of sunlight travels down the branch, across the bark and over the left paw. You lean away. The claw catches a lip, the moss folds and a shred of bark spins off. You hear a low creak on the side you just passed. On take-off the footfalls stop. For an instant you hear only air and the crown above you. The receiving limb dips, the claws bite, the phone gives one short knock and you are already looking for the next opening.

Three things have to agree for that to work. The light must touch the same wood as the paw. The sound must come from the contact you saw. The next lean must take effect when you expect.

## Where the present picture loses depth

[Look at the four approaches](Captures/Four-branches.jpg) and [watch a full turn](Captures/Previews/Turn-Right.mp4). The branches have distinct outlines. The long section of bark under the paws needs stronger depth cues. Start with [the shaped fork and independent leaves](06-Photorealism.md).

- **The gap under a claw.** The [camera](Game/Sources/Renderer.swift) sits a nominal 11.6 cm out from the trunk. At a 1,320 × 2,868 full-screen aspect its projection gives about 84.8° vertically. At 20 cm camera depth a 1 mm face-on detail spans roughly 7.9 output pixels. The [sun shadow](Game/Sources/Forest.metal) covers 4.10 m in 1,536 samples, about 2.67 mm per texel in the light plane. The two projections differ, but the scale warrants a close-up test.
- **First experiment.** Keep the large moving shadow and compare a small, tightly framed shadow over the grips against cheap local darkening where each pad almost touches the bark. Let the gap open as the toe lifts. Keep contact shadow separate from the darker crevices baked into the oak. Reject a black halo, a shadow that sticks to a raised paw or doubled darkness.
- **The underside of a fork.** The current ambient colour largely follows the surface normal's upward component. Try [precomputed directional light](14-Research-notes.md) around each trunk. Let a sheltered groove take warm reflected wood light, a sky-facing edge take cooler fill and a lit leaf transmit a trace of green. Move the sun and the gust independently. Use offline path tracing as the lighting reference.

## Which anti-aliasing would help

Three defects have different fixes. Jagged silhouettes need better edge coverage. Bark that sparkles on the move needs filtered colour, normals and roughness at the correct scale. A smooth-looking cylinder needs shape and light.

[The renderer](Game/Sources/Renderer.swift) draws with four samples per pixel and sRGB output, on both the Metal and the Metal 4 path. `NUTTY_SAMPLES=1` or `2` asks for fewer, and the simulator uses one. The samples use temporary tile storage and [alpha-to-coverage](https://developer.apple.com/documentation/metal/mtlrenderpipelinedescriptor/isalphatocoverageenabled) for cutout edges, including leaves and moss. [Apple’s tile architecture](https://developer.apple.com/documentation/metal/tailor-your-apps-for-apple-gpus-and-tile-based-deferred-rendering) can keep the individual samples on chip and [resolve the finished colour](https://developer.apple.com/documentation/metal/improving-edge-rendering-quality-with-multisample-antialiasing-msaa) once. Extra samples still cost time.

| Earlier Mac comparison | 1× | 2× MSAA | 4× MSAA |
| --- | ---: | ---: | ---: |
| Whole image, 60 steps/s | 8.934 | 7.853 | 7.171 |
| Upper 28% of the view, 60 steps/s | 9.040 | 7.261 | 6.191 |
| Whole image, 120 steps/s | 9.161 | 8.073 | 7.394 |

Lower is better. These values measure error in the change between adjacent frames against a high-resolution reference. Rechecked [60](Captures/Measurements/Oak/Motion60/comparison.csv) and [120](Captures/Measurements/Oak/Motion120/comparison.csv) from their raw records. Each uses five clips and 315 frame pairs per setting. The upper region includes sky and wood as well as leaves. At 60 steps/s, 4× cut whole-picture error by 19.7% and upper-region error by 31.5% relative to 1×. This [earlier oak](Captures/Measurements/Oak/README.md) predates the moving canopy. The numbers measure neither frame rate nor perceived realism.

**Four samples, since 24 December 2026.** On the M3 Pro at 1,206 × 2,622 the whole frame took 1.68 ms with one sample, 1.83 ms with two and 1.90 ms with four, at the median. Leaves, twigs, claws and single hairs gain clearly. The owner wants the best picture, so four is the default. The phone has not measured it yet.

**First phone choice to test.** Draw at native 1× with four samples per pixel. If the phone cannot hold the target rate, go to two samples, then to one, and only then compare MetalFX Temporal with it during the same turn. Preserve leaf coverage in smaller texture levels. Compare the shader’s current 4× anisotropic filter with a higher setting on oblique bark. Soften tiny specular highlights as the surface recedes. Review the result during a fast reversal.

**What about FXAA and TAA?** FXAA smooths high-contrast edges in the finished image. It can soften claw tips and cannot see what flickered a frame ago. Temporal AA (TAA) combines samples from successive frames. It can steady finer detail, but the history needs to follow each moving surface. Test the temporal scaler below as its own path, starting with one geometry sample, without stacking a second temporal filter.

**Fix the bark at the source.** [Move the light over a few centimetres of bark](Materials/AIRR-03/Results-9892536/Review.html). The returned GPU samples compare three height scales under the same light. Look for a shadow that switches sides around a ridge and stays attached during the turn. The [full 8K comparison](Materials/AIRR-03/Results-9892536/README.md) shows how much direct light each scale blocks. A rounded fork still needs a shaped mesh and a real contact shadow.

## DLSS, MetalFX and the 8K masters

**Implementation on 23 December.** The [Mac comparison](Captures/Measurements/Metal4/README.md) uses MetalFX Spatial at 85% of each output dimension. Native rendering remains the default. The temporal scaler, its motion vectors and the phone resolutions below are future tests.

[NVIDIA DLSS](https://www.nvidia.com/en-us/geforce/technologies/dlss/) targets GeForce RTX hardware. [MetalFX](https://developer.apple.com/documentation/metalfx) is the native Apple family to evaluate. Neither creates missing 3D structure in the oak. Keep the [8K material sources](Materials/Climb-8K/README.md), prepare filtered, compressed levels for the phone and bring the next trunk into memory before its landing is visible. The runtime scaler works on the camera image.

| Candidate | Test for Nutty | What rules it out |
| --- | --- | --- |
| [MetalFX Temporal](https://developer.apple.com/videos/play/wwdc2025/211/) | A trial for the 17 Pro Max if it cannot hold native resolution. Reconstruct 1,100 × 2,390 to 1,320 × 2,868. This shades 30.6% fewer scene pixels. Include the motion and scaler passes when timing. Reuse history across frames with subpixel camera jitter, linear colour, readable depth, exposure and accurate motion for the camera, paws, flexing limbs and individual leaves. Keep controls at display resolution. | A ghost paw after a turn, old wood visible after Fireball, leaf trails against sky or exposure flicker. Inspect motion first. Try a [reactive mask](https://developer.apple.com/documentation/metalfx/mtlfxtemporalscalerbase/reactivemasktexture) only for persistent particle trails. |
| [MetalFX Spatial](https://developer.apple.com/documentation/metalfx/mtlfxspatialscalerdescriptor) | Fallback for persistent trails or unavailable temporal support. Use the same internal and output sizes. Try 2× MSAA only when cutout edges need it. Include the resolve and scaler when timing. | Soft claws, thin twigs disappearing, shimmering wet bark or too little time saved after the resolve and upscale. |
| [MetalFX frame interpolation](https://developer.apple.com/documentation/metalfx/mtlfxframeinterpolatordescriptor) | Leave off for live steering. Consider for a saved replay. An intermediate image adds no new tilt sample or physics decision. | Any extra delay in dodging, a false branch edge or a doubled pickup. Track generated frames separately. |
| [Ray tracing and denoising](https://developer.apple.com/documentation/metalfx/mtlfxtemporaldenoisedscalerdescriptor) | The [A19 Pro](https://support.apple.com/en-gb/125091) has hardware ray tracing. Compare a limited near-field ray test with the grip shadow only if the cheaper option misses visible detail. | Wind-driven geometry updates, noise, extra buffers or heat take time away from the turn. Keep full path tracing offline. |

Check [scaler support and permitted ratios](https://developer.apple.com/documentation/metalfx/mtlfxtemporalscalerdescriptor) on each target. The [2026 Metal guide](https://developer.apple.com/wwdc26/guides/metal/) describes a redesigned neural upscaler specifically for M5 Pro and M5 Max. Do not assume the same performance on iPhone. The [regular Metal command path](https://developer.apple.com/documentation/metalfx/mtlfxtemporalscalerdescriptor) can test basic MetalFX before any decision on a Metal 4 migration.

## What the player should notice

- **Sun through a leaf.** Preserve bright light in a linear scene buffer before the final display conversion. The current shaders compress highlights into standard range before writing the image. Move that step to the end for this trial. Test [extended dynamic range](https://developer.apple.com/videos/play/wwdc2022/10113/) for a few sky gaps, wet glints and the Fireball ember. Keep bark midtones readable when brightness falls and extra display range disappears. Allow a faint glow around the hottest points.
- **Depth in the air.** Put real twigs close, the next tree at its physical distance and pale haze further back. In damp air let one narrow shaft of light reveal a few drifting particles. Keep the central dodge clear. Avoid heavy depth blur, camera shake, speed zoom and full-screen motion blur.
- **Sound and touch.** The [current mix](Game/Sources/WoodlandAudio.swift) pans sounds and the [phone](Game/Sources/Session.swift) gives a pulse on a stopping hit. Try [positional audio](https://developer.apple.com/documentation/avfaudio/avaudioenvironmentnode) for one flexing limb and a passing gust. Use [Core Haptics](https://developer.apple.com/documentation/corehaptics) sparingly for a catch, landing or fracture. Compare identical tilt holds with vibration on and off. Drop any cue that causes unintended steering. Keep muted play and Reduce Motion usable.

## Three details to try one at a time

**Let the player see their ears.** Start with the [first right-hand fork](12-Development-plan.md) in low side light. Find a sun angle where the head casts a shadow onto the bark ahead. As you lean left, the tips of two ears pass over a raised knot. The shape breaks across the ridges, then vanishes in the branch’s shade. Use the posed body and the actual sun. Turn the sun round in the same replay. Drop the effect if the outline follows the camera, reads as a second squirrel or obscures the gap. Keep steering responsive throughout the stride.

**Carry a trace of the tree.** When the outside wrist brushes dry moss, let one loose strand snag in the guard hairs. It rides the next grip, then shakes free as the wrist flicks away. Attach it at the real contact and give it the wrist’s velocity on release. Reuse the brush sound once. Leave the paw clean on a clear pass. Keep this rare and away from the centre. Reject it if it looks like a pickup or sticks to the screen.

**Let the crown open.** On the first safe crossing, run out of deep canopy into a patch of sky. Nearby leaves fall out of view, the next oak separates from the far hillside and the air grows clearer between the last footfall and the landing. Keep the receiving bark exposed correctly throughout. The player should feel the height without looking down. Test muted and with Reduce Motion. Keep the full warning time and a steady camera. Reject the shot if anyone loses the landing to glare.

Use the same input twice, once with each proposed detail enabled and once without it. Ask which clip feels more like being the animal, then ask where the next safe gap was. Keep an effect only if the first answer improves and the second stays clear.

## The first comparison on the phone

Use the same input, art and exposure for each candidate. Hold still for a gust, lean past a backlit branch, reverse, break a branch and land on another tree. Until those last two events exist, use the impact and retry as a partial test. Confirm [Game Mode](https://developer.apple.com/documentation/bundleresources/information-property-list/lssupportsgamemode) in the built app. The project has no explicit iPhone opt-in today.

Follow the [20-minute test](12-Development-plan.md). Keep 120 Hz simulation. Test 60 and 80 fps separately on iPhone, then adaptive refresh. Try 90 where supported. That leaves 12.50 ms at 80 or 11.11 ms at 90. A 120 fps mode is optional. Preserve the grip, gap and contact sound first. Reduce distant overdraw, particles and broad haze before touching nearby detail. Keep a steady 60 fallback. A mode earns its place when the climb reads clearly on a warm phone and the player wants another go.
