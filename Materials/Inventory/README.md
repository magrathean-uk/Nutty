# Working files

[Open the project](../../Game/Nutty.xcodeproj) · [Watch the prototype](../../Captures/Previews/README.md) · [Compare the 216 variants](../Woodland-04/Compare.html) · [Inspect the 8K results](../Woodland-04/Review/README.md)

The public repository contains the game, its 17 runtime resources, recordings for review, self-contained viewers, study tools, checks and plans. Clone it and open the Xcode project to play. No external archive or Git LFS setup is needed.

The complete working archive adds **1,432 local files totalling 57,072,786,112 bytes** before compression. It is kept on offline storage. The [file list](sizes.tsv) gives the group, size in bytes and path of each file. [SHA-256 checksums](SHA256SUMS) identify the exact contents. Paths are relative to the project root. The [source register](../../13-Asset-register.md) identifies original providers and their terms.

| Collection | Files | Size | Contents |
| --- | ---: | ---: | --- |
| Branch junctions (`branch`) | 720 | 21.66 GB | Closed meshes, axes, surface maps and growth masks for 72 studies. |
| Wrist and fur (`fur`) | 432 | 8.92 GB | 48 fields, roots and guide curves at rest, in wind, in contact and on release. |
| Leaf atlases (`leaf`) | 108 | 1.08 GB | 12 sets of maps, meshes and blade coordinates. |
| Climbing oak (`climb`) | 54 | 9.60 GB | Nine 2 m sections with six 8K textures each. |
| Early bark trials (`oak`) | 30 | 2.82 GB | Corrected A and B panels plus smaller comparison maps. |
| Placement studies (`research`) | 24 | 2.44 GB | The earlier panels, the original layout and control fields for all nine sections. |
| First fork lighting (`relief`) | 11 | 3.85 GB | The transfer and review files, three horizon fields and six diagnostic views. |
| Woodland inputs (`kit`) | 1 | 1.27 GB | Standalone packet with the eleven input maps and batch tools. |
| Small returns (`reviews`) | 3 | 309.9 MB | Three archives with checks, metadata and colour previews. |
| Original sources (`originals`) | 33 | 3.08 GB | Wood, foliage, sky, structure and sound sources from the asset register. |
| Extra scans (`scans`) | 2 | 634.0 MB | The two additional 8K ambientCG leaf sets. |
| Recordings (`video`) | 7 | 906.1 MB | Original 1080 × 1920 clips and the alternate audio mix. |
| Still frames (`stills`) | 6 | 414.0 MB | Six 8K frames from the game renderer. |
| Local build (`mac`) | 1 | 66.6 MB | Local Apple silicon test ZIP. Use Xcode to build the game from source. |

## Inspect one local study

The public [contact sheets](../Woodland-04/README.md) and [interactive viewer](../Woodland-04/Compare.html) work without the large files. Save the viewer and open it in a local browser. Its labels correspond to folder names under `Materials/Woodland-04/Masters`. Each branch or fur folder is a single variant. A leaf folder holds eight blades.

For a contributor with the separate working archive, extract only the material needed. Run this from the project root, substituting the path to the local bare Git repository. Extraction uses a new temporary directory and leaves the checkout untouched.

```sh
archive=/path/to/Nutty-WIP.git
sample=Materials/Woodland-04/Masters/branch-005
dest=$(mktemp -d)
git --git-dir="$archive" archive --format=tar workbench "$sample" | tar -xf - -C "$dest"
grep -F "  $sample/" Materials/Inventory/SHA256SUMS > "$dest/checksums"
(cd "$dest" && shasum -a 256 -c checksums)
```

For all files, a local clone of the working archive checked out at `workbench` contains the public source plus the paths listed here. Run `shasum -a 256 -c Materials/Inventory/SHA256SUMS` in that clone. Older build and measurement notes use paths from the original workstation. Their large media files are in this archive. The public [preview clips](../../Captures/Previews/README.md) have their own checksums.
