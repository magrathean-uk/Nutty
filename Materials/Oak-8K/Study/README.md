# First oak study files

Use the [working inventory](../../Inventory/README.md) for the original trial under `research`, corrected surfaces under `oak` and source scans under `originals`. Keep the two generations apart during comparison.

The first GPU computation selected cut paths and placements. Its direct composites in `incoming/out` retain conspicuous horizontal joins. For a new project, start with the [corrected masters](../README.md). The uncorrected trial is published to make the repair inspectable. Its separate SHA-256 file sits alongside those ten direct composites.

## Replay the join on a Mac

Start in a disposable directory containing `Assets/Oak` from the repository root and `incoming` from this study. Place the tools and headers together in that same working directory. The original absolute machine paths have been made relative. The C++ code uses Apple Dispatch blocks and libpng. With the libpng headers and libraries on your compiler paths, run the following.

```sh
mkdir -p joined/2K joined/4K
clang++ -O3 -std=c++17 -fblocks join8.cc -lpng -lz -o join8
clang++ -O3 -std=c++17 -fblocks small.cc -lpng -lz -o small
./join8
./small
```

`join8.cc` reads the layout and the five 4096 × 8192 input maps. `small.cc` makes two sets of comparison sizes from the corrected 8192² fields. The original CUDA study used `source` for those five inputs. The [batch script](oak.sbatch) shows the original site layout. A fresh compute job would need a new clean workspace, the right project and compatible compiler modules.

The comparison readers were compiled for this publication. Original renders, corrected maps and checksums are included for inspection. These notes describe the historical process and do not claim a fresh full-resolution rerun of study 01.
