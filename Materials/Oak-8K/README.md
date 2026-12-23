# Oak at 8K

**Use the original scan for the nearest grip. Try A and B on the approach.** The first batch removed the obvious straight bands after a local repair. Moss and light lichen still recur. Both layouts need a moving test before covering an 18 m trunk.

## Look at the wood

- [Portrait detail, 4,608 × 8,192](Oak-contact-8K.jpg) uses the higher-resolution original. This is the reference for a small patch near a claw.
- [Join study, 8,192 × 4,608](Oak-join-8K.jpg) uses the final A and B maps. The top half ends with A and the bottom half starts with B. The left and right edges of the texture meet down the centre of the picture. Check the cross in the middle at 100%.
- [Small portrait](Contact-preview.jpg) and [small join study](Preview.jpg) are for quick inspection.

Both are offline material studies. A warm light from the upper left and cooler sky light reveal the relief. The normal map steers light, the height map casts short shadows and roughness controls the highlights. Height scale comes from comparing slopes to the normals. It remains an estimate. Neither image includes a trunk mesh, a measured paw contact or a phone render. Keep the light out of the base colour.

## What to open

| Files | What they contain |
| --- | --- |
| `../../Assets/Oak/jolcham_oak_bark_01_*_8k.png` | Five untouched 8,192 × 16,384 maps. The publisher’s largest listed PNG set. This edition arrived after the AIRR trial. |
| `../../Assets/Oak/jolcham_oak_bark_01_*_4k.png` | Five untouched 4,096 × 8,192 inputs to the trial. |
| `Oak-A-*-8K.png`, `Oak-B-*-8K.png` | Ten 8,192 × 8,192 lossless 16-bit maps. Two new layouts sourced from the smaller scan. No AI enlargement or additional captured area. |
| `4K/`, `2K/` | Ten 4,096-square and ten 2,048-square comparison maps. Each comes directly from its 8K master. All remain 16-bit. |
| [Masters](masters.sha256), [reductions](derivatives.sha256), [stills](stills.sha256) | SHA-256 checksums relative to this folder. Original checksums and download links are in the [asset register](../../13-Asset-register.md). |

Choose one letter and size for all five channels. `diff` carries sRGB colour. Decode `nor_gl` as a tangent-space normal with positive Y up, then verify the tangent basis on the trunk. `disp` is relative height, `ao` ambient occlusion and `rough` roughness. Read those four maps as linear data. Never use the lit JPEGs for shading.

At the proposed scale, the source covers 1 × 2 m and each square covers 2 × 2 m. A square wraps once round a cylinder of radius 31.8 cm. At the proposed 30 cm radius one wrap compresses the horizontal scale by 5.8%. Measure the real fork and account for taper. The native scan samples approximately 0.122 mm per texel. The square masters sample 0.244 mm. More area and more detail are separate gains.

## What ran on 22 December 2026

One Isambard-AI job completed on a single NVIDIA GH200. The job took 43 seconds including build and checksums. The compute step took 34 seconds. That is about 0.012 allocated GPU-hours by wall clock. Transfer and local finishing are separate. No estimate of price, quota or runtime frame rate follows from this.

The inputs were the five smaller [Jolcham Oak Bark 01](https://polyhaven.com/a/jolcham_oak_bark_01) files by Charlotte Baglioni, published under [Poly Haven’s CC0 licence](https://polyhaven.com/license). Only those maps and the offline processing files went to the cluster. No game sources, film, ZIP, models or training data from the references went into this run. Keep this batch as research. Commercial production clearance under the [compute award](https://docs.isambard.ac.uk/policies/access_terms/) has not been established.

- **Layout.** With seed 17291222, the search compared 16 joint arrangements of A and B. Each had 54 placements, four passes and 384 candidates at each placement per pass. It tested overlap in all five maps and discouraged repeated origins. Trial 07 had the lowest mean cost, 1.2207123. Cost ranks the search candidates. It says nothing about how convincing they look.
- **Joins.** Six columns, four interior rows per arrangement and a common band at the top and bottom. No flips, rotations or enlargement. A path through each overlap minimised mismatch. The saved placement and cut data have SHA-256 `c98f0b2aaa55a4e55087c50944c14e8dec738fb58a6b5b2bc3c9c0150d45ed96`.
- **Repair.** All ten downloads matched the remote hashes. The initial A colour image nevertheless had hard cuts at rows 604, 2460, 4316 and 6172. Rebuilt both arrangements locally from the saved AIRR paths and original pixels. Every channel uses the same 16-texel transition. Normal vectors were normalised again. Only the rebuilt maps are here.
- **Reductions.** Average 2 × 2 and 4 × 4 footprints directly from the master. Decode colour to linear light and encode back to sRGB. Average normal vectors and restore unit length. Average the three scalar fields individually. Keep these as controls when testing roughness adjusted for lost normal variance.

## What passed

| Test | A | B |
| --- | ---: | ---: |
| Strongest row change divided by the median row change in colour | 1.16× | 1.12× |
| 95th percentile colour difference around the trunk, edge / interior | 0.0874 / 0.0891 | 0.0801 / 0.0911 |
| 95th percentile colour difference along the trunk, edge / interior | 0.0886 / 0.0886 | 0.0886 / 0.0925 |
| Half-turn correlation of encoded brightness | −0.064 | −0.053 |
| Largest absolute normal length error | 0.000026 | 0.000026 |

The initial A row ratio was 5.30×. These differences use absolute adjacent code values averaged across RGB on a 0–1 scale. The wrap test uses every edge pixel against sampled interior neighbours along the same axis. The two layouts have matching first rows and matching last rows in all five maps, with 348 identical full rows in total per channel. Their last and first rows are neighbours, so the edge test still matters. A low half-turn correlation rules out a simple duplicated half. Other repeated patches remain visible.

All 30 PNGs were decoded at their expected dimensions and bit depth. Reduced pixels matched the filter outputs on readback. All normal lengths were checked. The next test is the same 3 m turn in both directions, with the original and the variants viewed under identical sun and sky. Mark recurring moss, light patches, any changes in apparent ridge height and any highlight shimmer. Keep one distinct measured fork for the close pass. Review the full 18 m route before expanding the library.

[Inspect the offline tools and original GPU inputs](Study/README.md) · [Check the local file inventory](../Inventory/README.md)
