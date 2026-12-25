# 13 · Source assets for the one-tree proof

**The first oak uses Green Sanctuary and two oak leaf scans.** The branch bases meet the collision surfaces. Older brown leaves appear among the green ones. A full autumn canopy and animal ambience are later work.

Collected on 22 December 2026. The working archive’s `Assets/` directory contains 33 original files totalling **2,940.6 MiB**. This is source storage. The game’s eventual memory and installation budgets must be measured separately. The [game](Game/Gameplay.md) contains the derived textures, geometry code and cut audio separately.

**Storage decision · 23 December 2026.** [No fixed installed size target](16-Fur-and-forest.md). Keep the best available master, then compare lighter runtime formats at climbing speed. The current 17 game resources total 78.35 MB. Track download size, installed size, resident memory and frame time independently.

## What the playable build uses

The [asset preparation steps](Game/Tools/prepare-assets.sh) take four wood hits (`wood_hit_01` to `04`) and `wood_cracking_03` from the sound archive. The brush comes from 1.5 seconds into `1106.wav`. A 44-second excerpt of `2749.wav`, starting 178 seconds in, gives a 42-second stereo loop. Its birds are held level, so that no single call stands out. `birds.wav` holds five short calls from the same recording. `claws.wav`, `leaves.wav` and `creak.wav` are pieces of the generated studies in [Wind-Foley](Materials/Wind-Foley/README.md). The [mixer check](Captures/Measurements/Audio/README.md) covers the bundle and its synthesised fallbacks.

The [nine AIRR sections](Materials/Climb-8K/README.md) supply the trunk. The [renderer](Game/Sources/Renderer.swift) uses compressed atlases, local relief, a moving panoramic canopy on a 36 m sphere and 16 phases of shade [baked from this oak](Game/Tools/Dapple.swift). The [moving bark comparison](Captures/Measurements/Relief/README.md) includes the 13 tested shader changes. The Metal test [measures every modelled forearm vertex](Captures/Measurements/Grips/README.md). The arm geometry is original. There is no animated full-body rig yet.

The [third AIRR study](Materials/AIRR-03/Results-9892536/README.md) returned three 8K directional fields. Its [transfer archive](Materials/Inventory/README.md) contains a height band across Oak-03 and Oak-02. [Compare the returned samples](Materials/AIRR-03/Results-9892536/Review.html) against the [CPU witness](Materials/AIRR-03/Relief-preview.html).

[Woodland 04](Materials/Woodland-04/README.md) adds 48 procedural fur studies, 72 branch junctions and 96 leaf variants. It reuses the 8K Jolcham colour, displacement and roughness maps. The new 8K editions of [LeafSet012](https://ambientcg.com/view?id=LeafSet012) and [LeafSet016](https://ambientcg.com/view?id=LeafSet016) are additional CC0 sources, separate from the 2K archives in the original collection. See their [archive digests](Materials/Woodland-04/Verification/leaf-sources.sha256) and [exact input map digests](Materials/Woodland-04/Verification/inputs.sha256). Keep the new studies offline pending an art review and a timed test.

The 33 originals below, the generated 8K panels and the [game resources](Game/Assets) are separate inventories. The source licences and the conditions of using the research compute resource need separate review before commercial release.

The separate [wind and contact listening test](Materials/Wind-Foley/README.md) includes three generated effects and their signed source data. These files are outside the 33 collected originals and the app bundle.

## Where the files came from

The selected publishers mark these assets [CC0 1.0](https://creativecommons.org/publicdomain/zero/1.0/). Keep authors and links with the files. See [Poly Haven’s asset licence](https://polyhaven.com/license), [ambientCG’s licence](https://docs.ambientcg.com/license/), the [LSU Cloud Forest Library](https://xyz.cct.lsu.edu/) and the individual OpenGameArt and BigSoundBank listings below. Asset discovery powered by [Poly Haven](https://polyhaven.com/) using its [public catalogue](https://github.com/Poly-Haven/Public-API). Descriptions here are our own. The [research links](14-Research-notes.md), game history and film are separate references with their own rights.

| Local group | Source and creator | What is useful | Limit |
| --- | --- | --- | --- |
| Structure | [White oak, Hilltop Arboretum](https://xyz.cct.lsu.edu/quercus-alba-01/) by Brendan Harmon, LSU, 27 August 2022 | Terrestrial laser scan. The LAZ header reports 943,101 points and a vertical extent of 6.746 coordinate units. Study taper, fork shape and the spacing of major limbs. | This is American white oak. Verify units and coverage in a point viewer before taking dimensions. Build a separate 18 m English oak and continuous collision surface. |
| Oak · Jolcham | [Jolcham Oak Bark 01](https://polyhaven.com/a/jolcham_oak_bark_01) by Charlotte Baglioni | Two 16-bit PNG sets at 4,096 × 8,192 and 8,192 × 16,384. Each includes colour, OpenGL normal, height, roughness and ambient occlusion. Trial a 1 × 2 m patch. | Species and site can change the pattern. Use the ridges for relief scale studies. Check against English oak before committing. |
| Oak · Bark012 | [Bark 012](https://ambientcg.com/view?id=Bark012) by ambientCG | Independent oak photogrammetry, 2K PNG archive with both normal conventions. Compare how long it stays readable in shade. | Match physical scale and light before blending. Retain only one normal convention during conversion. |
| Leaves | [Leaf Set 016](https://ambientcg.com/view?id=LeafSet016) and [Leaf Set 012](https://ambientcg.com/view?id=LeafSet012) by ambientCG | Green and brown oak leaves, respectively. Each 2K PNG archive includes opacity. Use a few backlit outlines against the sky. | The [leaf tool](Game/Tools/leaves.sh) packs six green leaves above eight brown ones. [All fourteen](Captures/Measurements/Wind/test.txt) grow on this oak. |
| Branches | [Dry Branches Medium 01](https://polyhaven.com/a/dry_branches_medium_01) by Rico Cilliers | glTF 2.0, binary buffer and three 2K texture maps. Three meshes, 16,803 triangles across their indexed primitives. Study taper, knots and scars. | Fallen wood has no rooted collar. Never bolt the dry mesh onto a cylinder and use its bounding box as the hit shape. |
| Moss | [Moss 01](https://polyhaven.com/a/moss_01) by Rob Tuytel | The selected glTF contains 12 meshes and 204 indexed triangles. Three texture maps and the separate 2K alpha mask accompany it. | The downloaded glTF uses blend mode with an RGB JPEG. Its alpha mask is a separate file. Check coverage explicitly during authoring. Make the loaded cushion solid wherever a paw compresses it. |
| Light | [Green Sanctuary](https://polyhaven.com/a/green_sanctuary) by Andreas Mischok and [Mossy Forest](https://polyhaven.com/a/mossy_forest) by Greg Zaal | Two 2,048 × 1,024 Radiance HDR panoramas and one 8,192 × 4,096 Green Sanctuary master. Compare dappled light against softer forest shade without changing the wood. | Use one at a time for indirect illumination. Account for any sun already in the map. Keep nearby canopy and occluders in 3D. |
| Sound · impacts | [100 CC0 Metal and Wood SFX](https://opengameart.org/content/100-cc0-metal-and-wood-sfx) by rubberduck | Original archive includes 40 wood files. Shortlist the nine wood hits, four cracks, two breaks and two squeaks. These 17 files decoded at 48 kHz. | A studio wood hit can establish a timing cue. Record real bark, claw, fur and branch strain for final use. Keep cracks out of ordinary near misses. |
| Sound · ambience | [Park ambiences](https://opengameart.org/content/park-ambiences) by Thimras | Wind at 256.8 s and birds at 448.9 s. Both are stereo 48 kHz PCM WAV files. | Park recordings for reference. Audition wind for background noise before considering it for the dry run. Keep the bird recording for phase 4 and check species and location. |
| Sound · friction | [Brush on wood](https://bigsoundbank.com/brush-on-wood-s1106.html) by Joseph Sardin | `1106.wav`, mono 16-bit 48 kHz, 12.69 s. Compare brief friction with the impact shortlist. | Indoor brush recording. Replace with real close bark before the final listening test. |
| Sound · forest | [Forest #4](https://bigsoundbank.com/forest-4-s2749.html) by Joseph Sardin | `2749.wav`, stereo 24-bit 48 kHz, 225.87 s. Use as a distance and air reference. | Birds and wind are mixed together. The game uses it as the forest bed. The [alternative mix](Materials/Wind-Foley/README.md) turns it down. |

## Additional references

[Low Sun, Vitrine and the AIRR experiment](14-Research-notes.md) are research notes. The ZIP and repository remain separate from the 33 local sources. The [oak material folder](Materials/Oak-8K/README.md) holds 10 derived 8K maps, 20 smaller controls and two offline light studies with previews. Keep these separate from the publisher originals. The [second AIRR study](Materials/Climb-8K/README.md) adds 54 derived 8K maps. See the [concept and icon](Concepts/README.md) for their prompts.

## Checks and gaps

- Compared downloaded Poly Haven files with publisher sizes and content digests. Rechecked SHA-256 on disk. Verified PNG and JPEG structure, HDR dimensions, glTF buffer lengths, buffer-view limits, relative mesh dependencies and ZIP integrity. Left vendor archives intact. Use the source maps inside them. No bundled scene was opened or executed.
- The wood archive contains 100 Ogg files. For a first audition compare `wood_hit_01.ogg` at about 338 ms, `wood_cracking_01.ogg` at about 185 ms and `wood_breaking_01.ogg` at about 565 ms. These are file lengths, independent of the actual impact onset. Align the first transient to contact before any timing test. All four WAVs decoded in full. Park wind is 24-bit and park birds 16-bit.
- Checked the point file’s LAS 1.2 signature, compression flag, LASzip record, point count and bounds. The point payload has yet to be decompressed or visually inspected. Preserve the original for later work.
- **Still needed for the picture.** Original living oak with a measured fork and fine bark patch, a forelimb rig with fixed bone lengths, claw and pad materials, a fitted shadow body and original close woodland photography. A dry branch mesh or generic fur pack cannot establish those contacts.
- **Still needed for movement and sound.** Matched vertical climbing observations, real paw-scale contact recordings on a measured oak sample and a clean quiet woodland bed. File integrity is checked. Art direction, listening quality and iPhone suitability remain untested.

## Exact file register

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
| [`Sound/park_ambience_birds.wav`](https://opengameart.org/sites/default/files/park_ambience_birds.wav) | 86,190,432 | `dc1a5ac34b89cab7f8f261b53a23da7c1c5e3cc895aae4cb6fb4a1a04001b2af` |
| [`Sound/park_ambience_wind.wav`](https://opengameart.org/sites/default/files/park_ambience_wind.wav) | 73,960,096 | `5c381856745b4706e7eba55eb9271a61a530e90c05df8126adb2db89ecfa6c5a` |
| [`Structure/quercus-alba-01.laz`](https://xyz.cct.lsu.edu/data/cloud-forest/quercus-alba-01/quercus-alba-01.laz) | 4,207,453 | `d82fb9c5088bf52a5303667707cac68fcaeebd43ecb5cc1ffbdc64b7efb6d85d` |
