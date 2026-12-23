# Nine sections of a climbing oak

**The full 18 m can now use a different 8K square for every 2 m of height.** Start at the lower edge of Oak-01. Each image faces up the tree, so its top meets the bottom of the next image. For a flat sheet put Oak-09 at the top and Oak-01 at the bottom. Wrap horizontally. Do not shuffle the panels.

[Check the four-metre join at 4,608 × 8,192](Four-metres-8K.jpg) or [open a small preview](Four-metres-preview.jpg). The centre of the image crosses Oak-02 to Oak-03. This is a flat material study under raking light. The [game](../../Game/Gameplay.md) uses the same variant family on moving geometry.

## Files per section

Six 8,192-square, 16-bit PNGs per folder. One letter and size no longer suffice to identify a panel. Keep the numbered folder with its six maps.

| Suffix | Read as | Meaning |
| --- | --- | --- |
| diff | sRGB | Colour without directional lighting |
| nor_gl | Linear RGB | Positive Y tangent normal |
| disp | Linear | Relative height including tuft thickness |
| ao | Linear | Occlusion within the scan |
| rough | Linear | Surface roughness |
| growth | Linear | Divide the stored integer by 257 and subtract 128. Positive values denote moss and negative values denote lichen. Divide the magnitude by 127 for coverage. |

[SHA-256 checksums](checksums.sha256) cover the 54 maps and both light studies. The growth map describes the added growth. Small pre-existing marks remain in the underlying scan. The game now uses all six channels. The [importer](../../Game/Tools/Bake.cpp) downsamples colour with occlusion in linear light and stores roughness in its own channel. Normals, height and growth share the second atlas. Separate height and growth grids let the claws and sound system look up the same patch underfoot.

The compressed whole-trunk atlases are 2,048 × 8,192, with a separate 4,096-square local detail scan and two 256 × 2,304 CPU fields. At 589,824 checked positions, the mean absolute errors in 8-bit values after GPU decoding were 1.92 for height, 3.34 for growth and 0.49 for roughness. The 564,354 samples outside the ambiguous moss transition zone gave the same dense or sparse classification on the CPU and GPU. [Metal check](../../Game/Tests/SurfaceChecks.swift) · [Material comparison](../../Captures/Measurements/Picture/README.md)

## What changed

A second Isambard-AI run on 22 December 2026 used one GH200 for 43 seconds of job time, including 38 seconds for the compute step. A single field spans the tree from bottom to crown. The search picked comparatively dry, moss-rich and lichen-rich donor regions from the original five 4,096 × 8,192 [Jolcham Oak Bark 01](https://polyhaven.com/a/jolcham_oak_bark_01) maps by Charlotte Baglioni. The publisher lists the scan as [CC0](https://polyhaven.com/license). This remains a research prototype. [Compute terms](https://docs.isambard.ac.uk/policies/access_terms/) and source rights have different scopes.

The placement seed was 39261222. Distorted cell edges, varying exposure along the trunk and local hollow depth change the growth pattern. Colour, height, occlusion, normal and roughness use the same footprint. Donor orientation stays upright. The remote job generated the full five-channel sets and saved their raw pixel hashes, the placement table and compact control fields. Local reconstruction avoided a second transfer of roughly 10 GiB. Decoded PNG pixel hashes match the five-channel GPU hashes in all nine cases. All eight section boundaries agreed through two overlapping rows of control data. The largest normal length error was 0.00014.

| Section | Height | Moss | Lichen |
| --- | --- | ---: | ---: |
| 01 | 0–2 m | 21.95% | 3.33% |
| 02 | 2–4 m | 19.91% | 3.17% |
| 03 | 4–6 m | 12.06% | 4.83% |
| 04 | 6–8 m | 4.88% | 4.05% |
| 05 | 8–10 m | 11.87% | 3.48% |
| 06 | 10–12 m | 13.01% | 4.36% |
| 07 | 12–14 m | 2.22% | 5.15% |
| 08 | 14–16 m | 4.85% | 3.91% |
| 09 | 16–18 m | 3.39% | 5.79% |

The table counts pixels with more than half coverage. These values describe the generated pattern, not a botanical survey.

## Repeat and seam tests

- Downsampled each full panel to 128 × 128 averages. Compared every panel pair at 128 angular shifts. Maximum Pearson correlations were 0.286 for moss, 0.083 for lichen, 0.124 for brightness and 0.074 for height.
- The old A/B brightness signal repeated at a four-metre offset with a correlation of 1.000. The new value was 0.00034. The new moss correlation at the same offset was −0.00318.
- Compared nominal 25 × 25 cm windows on a 6.25 cm grid at 32 coverage levels. Skipped windows with fewer than 13 or more than 243 of the 256 cells over half covered. No exact duplicate emerged in 3,096 moss and 1,154 lichen windows. This does not exclude similar motifs, repeats at other scales or recognisable fragments of the original photo.
- Mean adjacent colour differences at vertical joins were 0.90–1.04 times the sampled interior difference. Horizontal wraps were 0.88–0.99 times the interior difference. The more sparse growth control varied more, at 0.14–1.84 times the interior difference at vertical joins. Recheck the final packaged textures in motion and under different lighting.

[Inspect the offline tools and original GPU inputs](Study/README.md) · [Check the local file inventory](../Inventory/README.md)
