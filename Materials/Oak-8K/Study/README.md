# First oak study files

Use the [working inventory](../../Inventory/README.md) for the original trial under `research`, corrected surfaces under `oak` and source scans under `originals`. Keep the two generations apart during comparison.

The first GPU computation selected cut paths and placements. Its direct composites in `incoming/out` retain conspicuous horizontal joins. For a new project, start with the [corrected masters](../README.md). The uncorrected trial is published to make the repair inspectable. Its separate SHA-256 file sits alongside those ten direct composites.

## Replay the join on a Mac

Start in a disposable directory containing `Assets/Oak` from the repository root and `incoming` from this study. Place the tools and headers together in that same working directory. The original absolute machine paths have been made relative. The C++ code uses Apple Dispatch blocks and libpng. With the libpng headers and libraries on your compiler paths, run the following.

```sh
mkdir -p joined/2K joined/4K
clang++ -O3 -std=c++23 -fblocks join8.cc -lpng -lz -o join8
clang++ -O3 -std=c++23 -fblocks small.cc -lpng -lz -o small
./join8
./small
```

`join8.cc` reads the layout and the five 4096 × 8192 input maps. `small.cc` makes two sets of comparison sizes from the corrected 8192² fields. The original CUDA study used `source` for those five inputs. The [batch script](oak.sbatch) keeps the original site layout. The archived results came from its earlier CUDA 12.6, GCC 12.3 and C++17 form. A fresh compute job needs a new clean workspace and the right project.

The script now builds new runs with C++23 and targets CUDA 13.5.1 with GCC 16.2. The [Linux checks](../../Woodland-04/Review/Toolchain/README.md) compiled it for x86-64 and Arm. A live cluster run is still pending. It loads only the modules named in `NUTTY_MODULES` and otherwise uses the submitting environment. `NUTTY_NVCC` and `NUTTY_CXX` select compilers. For another supported combination, `NUTTY_CUDA_MIN` (default 13.5.79) and `NUTTY_GCC_MIN` (default 16.2) set the minimum NVCC and GCC compiler versions. Confirm module names with `module avail` and the toolkit version from the site installation. The versions used are written to `out/provenance.txt`.

The comparison readers were compiled for this publication. Original renders, corrected maps and checksums are included for inspection. These notes describe the historical process and do not claim a fresh full-resolution rerun of study 01.
