# Nine-section study files

[Download the material packs](../../../Distribution/README.md). The group `climb` supplies the finished nine sections. The separate file `climb-fields.zip` in `research` supplies the selection data and GPU reference hashes. The `originals` group provides the source scans.

The GPU chooses donors, computes continuous control fields with an extra row at each end and hashes the uncompressed target channels. The local baker reconstructs the material using these controls and checks its output before saving. The fields are production inputs for an offline experiment. The [playable oak](../../../Game/Gameplay.md) uses smaller packed textures.

## Replay a local bake

Use an empty working directory with copies of this study’s tools and its restored `incoming/fields` folder. Provide `Assets/Oak` and `Materials/Oak-8K` under that directory with the original 4K inputs and the corrected A and B colour images. Install libpng, make its headers and libraries available to Clang and check that `/sbin/sha256sum` is available. The original Mac programs use Dispatch blocks.

```sh
mkdir panels raw
clang++ -std=c++17 -O3 -fblocks bake.cc -lpng -lz -o bake
clang++ -std=c++17 -O3 -fblocks verify.cc -lpng -lz -o verify
./bake
./verify
```

The delivered `fields.sha256` covers the nine control images, donor table and `bakes.sha256`. The entries ending in `.raw` in the latter describe transient pixel streams. The archives need no retained raw dumps. The historical [CUDA submission](run.sbatch) reads the smaller source scans from a neighbouring study folder. The publication uses relative paths in the Mac tools. They compiled locally. The verification of the archived files used their original digests.
