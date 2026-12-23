# Nutty downloads

**To play, start with [the Xcode project](../Game/Nutty.xcodeproj) or the [Apple silicon ZIP](https://github.com/magrathean-uk/Nutty/releases/download/woodland-04/Nutty-Mac.zip).** No graphics packs are needed. The Mac development app has an ad hoc signature and is not notarised. [Mac build details](../Builds/README.md).

For a quick look, [download the offline viewer](https://github.com/magrathean-uk/Nutty/releases/download/woodland-04/Compare.html) and open it in a browser. To work with textures and meshes, choose a group below or [pick an individual pack](Packs.md). See the [channel guide](../Materials/Woodland-04/README.md) before importing anything.

| Selection | Packs | Download | What you get |
| --- | ---: | ---: | --- |
| [`viewer`](Packs.md#viewer) | 1 | 24.5 MB | Self-contained material comparison with all 216 entries. |
| [`mac`](Packs.md#mac) | 1 | 66.6 MB | Apple silicon development ZIP. Ad hoc signature, no notarisation. |
| [`video`](Packs.md#video) | 7 | 906.1 MB | Playable prototype recordings and a separate wind and contact listening test. |
| [`stills`](Packs.md#stills) | 6 | 414.0 MB | Six captured 8K frames from the Metal renderer. |
| [`fur`](Packs.md#fur) | 8 | 8.88 GB | 48 full 8K sets and their guide poses. Six sets per ZIP. |
| [`leaf`](Packs.md#leaf) | 2 | 1.08 GB | 96 blades on twelve 8K sheets. Six sheets per ZIP. |
| [`branch`](Packs.md#branch) | 18 | 20.77 GB | 72 closed junction meshes and their 8K maps. Four variants per ZIP. |
| [`reviews`](Packs.md#reviews) | 3 | 309.9 MB | Three smaller returns with SHA-256 lists, smoke tests and colour previews. |
| [`kit`](Packs.md#kit) | 1 | 1.27 GB | Woodland job sources, required maps and checksums in a standalone tar. |
| [`relief`](Packs.md#relief) | 11 | 3.45 GB | First-fork light study. Three directional fields, six views, input packet and review. |
| [`climb`](Packs.md#climb) | 9 | 9.60 GB | Nine different two-metre sections. Each ZIP holds six 16-bit 8K textures. |
| [`oak`](Packs.md#oak) | 3 | 2.82 GB | Corrected test surfaces A and B with lower-resolution comparisons. |
| [`originals`](Packs.md#originals) | 3 | 3.03 GB | 33 original source files. Includes the original 2K leaf sets. |
| [`scans`](Packs.md#scans) | 2 | 634.0 MB | The two additional 8K leaf archives from ambientCG. |
| [`research`](Packs.md#research) | 4 | 2.44 GB | Uncorrected first composites, placement data and nine control fields for reproduction. |

The full [release](https://github.com/magrathean-uk/Nutty/releases/tag/woodland-04) has **79 downloads totalling 55.71 GB**. Restoring them all places 1,433 files totalling 57.10 GB, excluding the Git checkout and temporary workspace. This includes source material, tests and repeated inputs for reproduction. The final app has no fixed size target. Record resident memory and frame time separately.

## Restore files into a clone

Use Python 3.9 or later from the repository root. The script uses only the standard library. It lists packs by default. A file name selects just that download. Multiple names and groups can be combined.

```sh
python3 Distribution/assets.py list
python3 Distribution/assets.py fetch branch-004-007.zip
python3 Distribution/assets.py verify branch-004-007.zip
```

For the two first-person examples and six fur variations, use `python3 Distribution/assets.py fetch branch-004-007.zip branch-012-015.zip fur-000-005.zip`. For every master, use `python3 Distribution/assets.py fetch fur leaf branch`. The full collection, including earlier research, is available through `python3 Distribution/assets.py fetch all`.

- `fetch` checks each downloaded SHA-256 before reading the archive. It validates names, lengths, checksums and member types. Existing matching files are kept. A local edit or a symlink stops the restore. After interruption, run the same command again. The tool skips verified files.
- `verify` reads existing files without downloading. `--to PATH` selects another destination with the same directory structure. Choose a filesystem that supports hard links for the final move into place.
- `--from-dir PATH` uses the exact release files saved locally. To validate a set without installing it, use `python3 Distribution/assets.py audit fur --from-dir PATH` with the eight fur packs in that directory.
- For a manual check use [SHA256SUMS](SHA256SUMS) and [index.json](index.json). Material ZIPs contain project-relative paths. The Mac app, original scan archives, job tar files, film clips, HTML and individual stills are standalone downloads. The restore tool leaves those containers intact. The Mac app can then be extracted into `Builds/`.

## What stays in Git

The full game source and runtime resources, artwork, planning notes, test records, static contact sheets and portable study tools are in the repository. Large binary sources and recordings are separate so each checkout can build without downloading tens of gigabytes. Older notes refer to local file paths after restoration. Everything needed for the offline transfer is in the [study kit](../Materials/Woodland-04/Kit/README.md). See [rights and credits](../CREDITS.md) for source terms.
