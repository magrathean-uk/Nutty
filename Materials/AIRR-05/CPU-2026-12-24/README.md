# One oak from the squirrel’s viewpoint

**24 December 2026.** The Linux CPU worker finished two 4,020 × 8,740 stills using the [seven recorded paths](../Format.md). Open either preview to inspect the bark and paws. Look at the lower edge of the branch on the right in the second view. A hard lip is still visible where it meets the trunk.

| Clear approach · sample 297 | Near a scrape · sample 1872 |
| --- | --- |
| [![The climbing line between two branches, with one paw on moss.](Oak-297.jpg)](Oak-297.jpg) | [![The approaching right branch casts a narrow shadow across the bark.](Oak-1872.jpg)](Oak-1872.jpg) |

Each image combines [40 verified bands](Tables/Still-bands.csv) at 64 samples per pixel. Sample 297 retains the seven bands from the earlier run. The assembled lossless images match the original RGB bytes. The previews above are 1,206 × 2,622. The [source register](../../../13-Asset-register.md) covers the visual assets.

These are offline renders from the [recorded game geometry](https://github.com/magrathean-uk/Nutty/tree/37ef23dfce46edda3aff32fcdd135b4f1eaab5f8/Game). They establish no iPhone frame rate. The app and controls remain unchanged.

## Compare the same fork across seven paths

These [twelve views](Tables/Still-views.csv) were rendered separately at 1,206 × 2,622 with 32 samples per pixel. The links open half-size previews. Numbers refer to samples in the shared input packet.

| Path | Views in time order |
| --- | --- |
| Clear | [244](Views/native-244.jpg) · [297](Views/native-297.jpg) · [318](Views/native-318.jpg) · [330](Views/native-330.jpg) |
| Scrape | [1844](Views/native-1844.jpg) · [1872](Views/native-1872.jpg) |
| Impact | [3408](Views/native-3408.jpg) · [3443](Views/native-3443.jpg) |
| Turn 215 | [Original 4744](Views/native-4744.jpg) · [50 ms earlier 6119](Views/native-6119.jpg) |
| Turn 4383 | [Original 7689](Views/native-7689.jpg) · [100 ms earlier 9251](Views/native-9251.jpg) |

**Wrist detail at sample 297.** Compare [the original geometry](Views/base-297.jpg), [74,769 added hairs](Views/native-297.jpg), [a lighter coat](Views/pale-297.jpg) and [a different texture mapping](Views/chart-297.jpg). Across 104 neighbouring pairs at the wrist seam, remapping reduced the [mean absolute red reflectance change](Tables/Wrist.csv) from 0.0942 to 0.0322. The depth, normals, motion and material buffers stayed byte-identical. The rendered hairs are separate from the [dynamics experiment](Tables/dense.csv). All [six refinement comparisons](Tables/refinement.csv) failed, so the run gives no reliable guide count for moving fur.

## What the tests found

**Steering still needs player control.** The second [steering test](Tables/Steering.csv) paired 512 policies on each of 4,096 new layouts. The same 899,979 baseline finishes recur across the five comparisons. Shifting the final release 75 mm later gained 3,130 finishes overall but turned 2,724 previous finishes into impacts. These shifts measure climb distance. The [40 Swift replays](Tables/Swift-control.csv) cover the earlier group of layouts only.

| Release on the final approach | Rescued runs | New losses | Net finishes gained |
| --- | ---: | ---: | ---: |
| 75 mm earlier | 2,847 | 8,209 | −5,362 |
| 37.5 mm earlier | 1,392 | 3,784 | −2,392 |
| Unchanged | 0 | 0 | 0 |
| 37.5 mm later | 3,159 | 1,370 | +1,789 |
| 75 mm later | 5,854 | 2,724 | +3,130 |

| Check | Evidence and limits |
| --- | --- |
| Camera | [Projection](Tables/geometry.csv) covered 9,372 poses. The [original geometry](Tables/grid.csv) matched all 243,252 eligible Metal samples within tolerance. [Added hairs](Tables/Native-views.csv) changed 2,271 material IDs and brought 24 existing hair hits closer. |
| Visibility | Of [2,121,728 probes](Tables/sight.csv), [71 missed the target](Tables/misses.csv). The follow-up found no nearer surface for those rays. |
| Bark shadows | The [nine sections](Tables/Light-checks.csv) use a 32 mm search. Section zero overlaps sections two and three. The [320 mm comparison](Tables/Light-errors.csv) covers four patches per section. It changed the horizon on 125,457 of 2,359,296 patch rays. A [separate check](Tables/light-independent.csv) matched 1,600 packed bytes. |
| Branches and leaves | [Finer branch meshes](Tables/Branch-meshes.csv) increased the branch triangle count from 8,159,248 to 18,295,300. All 72 tips stayed fixed. The six-view comparisons identify similar [branches](Tables/branches.csv) and [leaves](Tables/blades.csv). |
| Woodland library | The [file comparison](Tables/Woodland-files.csv) covers 396 maps at 8,192 × 8,192 and 864 supporting files. Of all 1,260 files, 541 matched the previous Mac bytes and 529 matched the GH200 bytes. The optional decoded pixel comparison did not run because the fur reference transfer was incomplete. File differences alone cannot establish visual differences. |
| Weather and sound | The worker measured [canopy exposure](Tables/exposure.csv), simulated [8,760 hours at 12 sites](Tables/season.csv) and checked [541 events across four sound presets](Tables/audio.csv). These synthetic tests establish timing and water balance. Listening and device tests remain open. |

The [checksums](SHA256SUMS) cover the public media and tables. The full buffers, source-resolution maps and audio stay in the private working archive. The [proposed AIRR study](../Day-plan.md) remains separate.
