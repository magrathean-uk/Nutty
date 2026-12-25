# 13 · Source assets for the one-tree proof

**The first oak uses Green Sanctuary and two oak leaf scans.** The branch bases meet the collision surfaces. Older brown leaves appear among the green ones. A full autumn canopy and animal ambience are later work.

Collected on 22 December 2026. The working archive’s `Assets/` directory contains 33 original files totalling **2,940.6 MiB**. This is source storage. The game’s eventual memory and installation budgets must be measured separately. The [game](Game/Gameplay.md) contains the derived textures, geometry code and cut audio separately.

**Storage decision · 23 December 2026.** [No fixed installed size target](16-Fur-and-forest.md). Keep the best available master, then compare lighter runtime formats at climbing speed. The current 17 game resources total 78.35 MB. Track download size, installed size, resident memory and frame time independently.

## What the playable build uses

The [asset preparation steps](Game/Tools/prepare-assets.sh) take four wood hits (`wood_hit_01` to `04`) and `wood_cracking_03` from the sound archive. The brush comes from 1.5 seconds into `1106.wav`. A 63-second excerpt of `2749.wav`, starting 162 seconds in, gives a 61-second stereo loop. Its birds are held level, so that no single call stands out. `birds.wav` holds five short calls from the same recording. `claws.wav`, `leaves.wav` and `creak.wav` are pieces of the generated studies in [Wind-Foley](Materials/Wind-Foley/README.md). The [mixer check](Captures/Measurements/Audio/README.md) covers the bundle and its synthesised fallbacks.

The [nine AIRR sections](Materials/Climb-8K/README.md) supply the trunk. The [renderer](Game/Sources/Renderer.swift) uses compressed atlases, local relief, a moving panoramic canopy on a 36 m sphere and shade [drawn from the leaves of the tree itself](Game/Sources/Dapple.swift) as the sun sees them. The [moving bark comparison](Captures/Measurements/Relief/README.md) includes the 13 tested shader changes. The Metal test [measures every modelled forearm vertex](Captures/Measurements/Grips/README.md). The arm geometry is original. There is no animated full-body rig yet.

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
| Sound · animals, pine and snow | BigSoundBank by Joseph Sardin, CC0: robin `1667` to `1673`, bumblebee `1000` and `1001`, strong wind in a pine `0146`, steps in snow `0208`, `2890` and `3363` | Mono WAV, 44.1 or 48 kHz. `Game/Tools/animals.sh` makes `robin`, `bee`, `needles` and `snow.wav` from them, and `dawn.m4a` from `2749` (64 seconds from 38 on, a loop of 62). No recording here holds a tawny owl, a great spotted woodpecker, a tit or a blackbird that stands alone. Those four, the squirrel's barks and breath, twigs, drops, litter, and claws on ice and moss are made by `Game/Sources/YearSounds.swift` and use nothing but the wood hits and claws listed here. A recording of each bird under CC0 would be better. The fire (flames, pops, hiss, a limb that bursts, the shake and the sneeze) is made by `Game/Sources/Embers.swift` from noise, resonators and the first moments of the same wood hits. | The snow is under boots. The game uses only the first moments of each step, a quarter higher. |

## Additional references

[Low Sun, Vitrine and the AIRR experiment](14-Research-notes.md) are research notes. The ZIP and repository remain separate from the 33 local sources. The [oak material folder](Materials/Oak-8K/README.md) holds 10 derived 8K maps, 20 smaller controls and two offline light studies with previews. Keep these separate from the publisher originals. The [second AIRR study](Materials/Climb-8K/README.md) adds 54 derived 8K maps. See the [concept and icon](Concepts/README.md) for their prompts.

## Checks and gaps

- Compared downloaded Poly Haven files with publisher sizes and content digests. Rechecked SHA-256 on disk. Verified PNG and JPEG structure, HDR dimensions, glTF buffer lengths, buffer-view limits, relative mesh dependencies and ZIP integrity. Left vendor archives intact. Use the source maps inside them. No bundled scene was opened or executed.
- The wood archive contains 100 Ogg files. For a first audition compare `wood_hit_01.ogg` at about 338 ms, `wood_cracking_01.ogg` at about 185 ms and `wood_breaking_01.ogg` at about 565 ms. These are file lengths, independent of the actual impact onset. Align the first transient to contact before any timing test. All four WAVs decoded in full. Park wind is 24-bit and park birds 16-bit.
- Checked the point file’s LAS 1.2 signature, compression flag, LASzip record, point count and bounds. The point payload has yet to be decompressed or visually inspected. Preserve the original for later work.
- **Still needed for the picture.** Original living oak with a measured fork and fine bark patch, a forelimb rig with fixed bone lengths, claw and pad materials, a fitted shadow body and original close woodland photography. A dry branch mesh or generic fur pack cannot establish those contacts.
- **Still needed for movement and sound.** Matched vertical climbing observations, real paw-scale contact recordings on a measured oak sample and a clean quiet woodland bed. File integrity is checked. Art direction, listening quality and iPhone suitability remain untested.

## Added on 25 December 2026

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

## What was made on 25 December 2026

Everything here is made by a tool in the repository from the CC0 scans of this register or from numbers alone. No photograph and no picture of somebody else is in the game.

| In `Game/Assets` | Made from | By |
| --- | --- | --- |
| `Clouds.ktx` | Numbers. Two skies of cumulus with high ice clouds above, path traced once for six heights of the sun | [clouds/README.md](Game/Tools/clouds/README.md), [clouds.sh](Game/Tools/clouds.sh) |
| `Air.bin` | Numbers, after Hillaire 2020: what the air scatters at every height of the sun | [air.py](Game/Tools/air.py) |
| `Moon.bin` | Numbers: the places of its seas and craters | [moon.py](Game/Tools/moon.py) |
| `PinePlates`, `PineForm`, `PinePaper`, `PinePaperForm` | `Pine/pine_bark` | [pine-bark.sh](Game/Tools/pine-bark.sh) |
| `BirchPaper`, `BirchForm`, `BirchMarks`, `CherrySkin` | `Birch/sakura_bark`, the oak's own scans for the black foot | [birch-bark.sh](Game/Tools/birch-bark.sh) |
| `Ropes`, `Flakes`, `Blocks`, `Net`, `Young`, each with its form, and `Growths` | The oak and pine scans of this register, quilted anew. The lichens are numbers | [rinds.sh](Game/Tools/rinds.sh) |
| `SnowForm` | `Snow/Snow014` | [snowform.sh](Game/Tools/snowform.sh) |
| `MossMat.ktx` | Numbers: shoots of three mosses laid one over the other | [moss-mat.py](Game/Tools/moss-mat.py), [moss-mat.sh](Game/Tools/moss-mat.sh) |
| `RingWood.bin` | Numbers: nineteen trees grown towards the light where they stand | [ringwood.sh](Game/Tools/ringwood.sh) |
| `FarStrip`, `FarSprays`, `FarOaks.bin` | `RingWood.bin`, the oak's scans | [farwood.py](Game/Tools/farwood.py) |
| `Squirrel.bin`, `Marten.bin` | Numbers: skin and every hair | [SquirrelBake.swift](Game/Tools/SquirrelBake.swift), [MartenBake.swift](Game/Tools/MartenBake.swift) |
| `dawn.m4a` | `Sound/Animals/2749.wav` by Joseph Sardin, CC0: 64 seconds of birds, made into a loop | [animals.sh](Game/Tools/animals.sh) |
| `robin.wav`, `bee.wav`, `needles.wav`, `snow.wav` | `Sound/Animals`, by Joseph Sardin, CC0 | [animals.sh](Game/Tools/animals.sh) |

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
