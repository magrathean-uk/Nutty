# Run the woodland material study

Start with the [standalone packet](https://github.com/magrathean-uk/Nutty/releases/download/woodland-04/nutty-woodland-04.tar). Compare its [SHA-256](https://github.com/magrathean-uk/Nutty/blob/main/Materials/Woodland-04/nutty-woodland-04.tar.sha256), extract it into an empty research scratch directory, then enter `nutty-woodland-04`. The tar includes all eleven source maps. The version in Git holds the same seven tools and checksum file. Neither version depends on Xcode.

## On Isambard-AI

Use a project authorised for this research. Work from a directory on scratch. The [Slurm script](jobs/run.sbatch) requests one GH200 and eight CPU cores for each family. Staging needs about 1.3 GB. Leave room for roughly 35 GB of new data for a complete set. Additional runs retain separate outputs.

```sh
sha256sum --check SHA256SUMS
sbatch jobs/run.sbatch fur --full
sbatch jobs/run.sbatch leaf --full
sbatch jobs/run.sbatch branch --full
```

Run just the line for a desired family. Omitting `--full` runs two 512² cases only. A full pass also runs those checks first. They cross the fur palette boundary, include a torn stub and cross from green leaves to dry leaves. Each successful job must finish with Slurm state `COMPLETED`, exit code `0:0` and a final log line beginning `Finished and verified`. A scheduler ID alone only confirms submission.

Each `results-<job number>` has an independent `review.tar.gz` and checksum. Verify this archive, extract to an empty directory and run `sha256sum --check review.sha256` there. Compare `input.sha256` with the original `SHA256SUMS`. For the full return, restore all files under `full/` from that job and run `sha256sum --check masters.sha256`. Smoke-only runs have no master file list.

## Inspect one set without a GPU

A C++17 compiler, libpng, zlib and OpenMP suffice. From the extracted directory on a Linux machine with GCC, choose a new output path. A pre-existing variant directory causes an error. Use fresh directories for each run.

```sh
g++ -std=c++17 -x c++ -O3 -ffp-contract=off -fopenmp jobs/bake.cu -o bake -lpng -lz
g++ -std=c++17 -O3 -ffp-contract=off -fopenmp jobs/junction.cc -o junction -lpng -lz
mkdir demo
./bake branch 22 2 512 inputs demo
./junction 22 2 18 demo
python3 -IB jobs/verify.py demo branch --smoke
```

The baker arguments are family, first variant, count, square edge in pixels, input directory and output directory. The accepted edges are 512, 1024, 2048 and 8192. Geometry uses first variant, count, grid pitch in millimetres and output directory. The reference mesh pitch is 18 mm. Use the 12 mm option for new comparisons with separate checks. A CPU run can differ slightly in rounding, mesh vertex order, floating point text and PNG compression. Compare decoded values and the geometry checks before judging a change.

## Inputs

- [Jolcham Oak Bark 01](https://polyhaven.com/a/jolcham_oak_bark_01) by Charlotte Baglioni supplies colour, displacement and roughness from the 8192 × 16384 edition. Rename the three original `jolcham_oak_bark_01_*_8k.png` maps to `inputs/oak-diff.png`, `oak-disp.png` and `oak-rough.png`.
- [LeafSet012](https://ambientcg.com/view?id=LeafSet012) and [LeafSet016](https://ambientcg.com/view?id=LeafSet016) by ambientCG supply colour, displacement, opacity and roughness from their 8K PNG archives. For each selected member replace the prefix `LeafSet012_8K-PNG_` or `LeafSet016_8K-PNG_` with `leaf-012-` or `leaf-016-`. Put the resulting PNG files in `inputs/`.
- The fur field is procedural and has no photographic input. See [Poly Haven](https://polyhaven.com/license) and [ambientCG](https://docs.ambientcg.com/license/) for the scan licences. Compute access terms apply separately.

The scripts read local maps, write only the requested output and never require network access on a compute node. The job validates GPU samples against host samples, checks all three 8K map formats plus the preview, decodes every written PNG against its source buffer and checks the family’s geometry. A plausible wrist silhouette, leaf response to wind and branch readability still need visual review in motion.
