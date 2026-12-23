# Nine-section study files

The [working archive](../../Inventory/README.md) contains the nine finished sections in `climb`, the placement data in `Study/incoming/fields` and the source scans in `originals`. Use the recorded hashes to check a local copy.

The GPU chooses donors, computes continuous control fields with an extra row at each end and hashes the uncompressed target channels. The local baker reconstructs the material using these controls and checks its output before saving. The fields are production inputs for an offline experiment. The [playable oak](../../../Game/Gameplay.md) uses smaller packed textures.

## Replay a local bake

Use an empty working directory with copies of this study’s tools and its restored `incoming/fields` folder. Provide `Assets/Oak` and `Materials/Oak-8K` under that directory with the original 4K inputs and the corrected A and B colour images. Install libpng, make its headers and libraries available to Clang and check that `/sbin/sha256sum` is available. The original Mac programs use Dispatch blocks.

```sh
mkdir panels raw
clang++ -std=c++23 -O3 -fblocks bake.cc -lpng -lz -o bake
clang++ -std=c++23 -O3 -fblocks verify.cc -lpng -lz -o verify
./bake
./verify
```

The delivered `fields.sha256` covers the nine control images, donor table and `bakes.sha256`. The entries ending in `.raw` in the latter describe transient pixel streams. The archives need no retained raw dumps. The [CUDA submission](run.sbatch) reads the smaller source scans from a neighbouring study folder. The archived results came from its earlier CUDA 12.6, GCC 12.3 and C++17 form. The publication uses relative paths in the Mac tools. They compiled locally. The verification of the archived files used their original digests.

## New compute runs

The script now builds new runs with C++23 and targets CUDA 13.5.1 with GCC 16.2. The [Linux checks](../../Woodland-04/Review/Toolchain/README.md) compiled it for x86-64 and Arm. A live cluster run is still pending. It loads only the modules named in `NUTTY_MODULES` and otherwise uses the submitting environment. `NUTTY_NVCC` and `NUTTY_CXX` select compilers. For another supported combination, `NUTTY_CUDA_MIN` (default 13.5.79) and `NUTTY_GCC_MIN` (default 16.2) set the minimum NVCC and GCC compiler versions. Confirm module names with `module avail` and the toolkit version from the site installation. The versions used are written to `fields/provenance.txt`.
