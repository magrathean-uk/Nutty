# Run the woodland material study

For the original run, use `nutty-woodland-04.tar` from the [working archive](../../Inventory/README.md). Check its [SHA-256](../nutty-woodland-04.tar.sha256), extract it into an empty scratch directory, then enter `nutty-woodland-04`. The tar includes all eleven source maps. It is the historical record of the original run, with its CUDA 12.6, GCC 12.3, C++17 and Python 3.6 tools. Leave the tar unchanged. The public checkout includes the current seven tools, checksums and source references below. Neither version depends on Xcode.

## Prepare a new run

Keep the extracted tar as it is. Make a new directory on scratch, copy `inputs/` from the extracted tar into it, then copy `jobs/` and `SHA256SUMS` from this checkout directory. `sha256sum --check SHA256SUMS` must pass there before you submit.

The current [SHA256SUMS](SHA256SUMS) lists the same eleven input hashes and the current seven tools. Only the `jobs/run.sbatch` entry differs from the manifest of the original run. That manifest has SHA-256 `b81c2d3a92a2523bda91a9e0fd58899cc30460515be3f69d0084af8fe06a6fed`, with `050a77d0694cb1dc993950447761369681b9d6e6b4d8b98eacd8b958f73c2911` for its `run.sbatch`. A copy is kept with each [returned run](../Verification/fur/input.sha256). Do not check the old tar against the current manifest, or the new directory against the old one.

## Toolchain

The new tools target [CUDA 13.5.1](https://developer.nvidia.com/cuda-toolkit-archive), [NVCC 13.5.79](https://docs.nvidia.com/cuda/cuda-toolkit-release-notes/index.html), GCC 16.2, Python 3.15.3 and [C++23](https://docs.nvidia.com/cuda/cuda-compiler-driver-nvcc/index.html). This combination has not yet been run on the cluster. Use only modules or environments that your site and project support. Check what exists with `module avail`. The job loads no module unless you name it.

On 23 December 2026, the 11 input maps and seven job files passed their checksums on Mac and Linux. A Mac rehearsal verified the contents of all three review archives after extraction. [The Linux builds](../Review/Toolchain/README.md) compiled all six GPU kernels for x86-64 and Arm hosts. The CPU checks covered two 512 × 512 cases per family, including the branch junctions. Driver compatibility, GPU execution and full-size production remain untested for these new tools.

| Variable | Default | Purpose |
| --- | --- | --- |
| `NUTTY_MODULES` | empty | Space-separated modules for the job to load. Empty keeps the submitting environment. |
| `NUTTY_NVCC` | `nvcc` | CUDA compiler name or path. |
| `NUTTY_CXX` | `g++` | GCC C++ compiler name or path, also passed to `nvcc -ccbin`. |
| `NUTTY_PYTHON` | `python3` | Interpreter name or path, such as one in an existing environment. |
| `NUTTY_CUDA_MIN` | `13.5.79` | Minimum version of the NVCC compiler reported by `nvcc --version`. |
| `NUTTY_GCC_MIN` | `16.2` | Minimum GCC version. |
| `NUTTY_PYTHON_MIN` | `3.15.3` | Oldest accepted Python. Values below 3.11 are refused. |

Lower a minimum only for a combination that your site supports and that NVIDIA lists as compatible. C++23 is always requested, so an older compiler may stop the build. `nvcc` does not report the toolkit update number, so confirm 13.5.1 from the module or installation. Each run writes the compiler names and versions actually used to `provenance.txt`.

## On Isambard-AI

Use a project authorised for this research. Work from a directory on scratch. The [Slurm script](jobs/run.sbatch) requests one GH200 and eight CPU cores for each family. Staging needs about 1.3 GB. Leave room for roughly 35 GB of new data for a complete set. Additional runs retain separate outputs.

```sh
sha256sum --check SHA256SUMS
export NUTTY_MODULES='GCC_MODULE CUDA_MODULE'  # replace with real names, or leave unset
export NUTTY_PYTHON=/path/to/python3           # or leave unset to use python3 on PATH
sbatch jobs/run.sbatch fur --full
sbatch jobs/run.sbatch leaf --full
sbatch jobs/run.sbatch branch --full
```

Run just the line for a desired family. Omitting `--full` runs two 512² cases only. A full pass also runs those checks first. They cross the fur palette boundary, include a torn stub and cross from green leaves to dry leaves. Each successful job must finish with Slurm state `COMPLETED`, exit code `0:0` and a final log line beginning `Finished and verified`. A scheduler ID alone only confirms submission.

Each `results-<job number>` has an independent `review.tar.gz` and checksum. Verify this archive, extract to an empty directory and run `sha256sum --check review.sha256` there. Compare `input.sha256` with the `SHA256SUMS` you submitted. For the full return, restore all files under `full/` from that job and run `sha256sum --check masters.sha256`. Smoke-only runs have no master file list.

## Inspect one set without a GPU

A C++23 compiler, libpng, zlib, OpenMP and Python 3.15.3 suffice. From the prepared directory on a Linux machine with GCC, choose a new output path. A pre-existing variant directory causes an error. Use fresh directories for each run.

```sh
g++ -std=c++23 -x c++ -O3 -ffp-contract=off -fopenmp jobs/bake.cu -o bake -lpng -lz
g++ -std=c++23 -O3 -ffp-contract=off -fopenmp jobs/junction.cc -o junction -lpng -lz
mkdir demo
./bake branch 22 2 512 inputs demo
./junction 22 2 18 demo
"${NUTTY_PYTHON:-python3}" -IB jobs/verify.py demo branch --smoke
```

The baker arguments are family, first variant, count, square edge in pixels, input directory and output directory. The accepted edges are 512, 1024, 2048 and 8192. Geometry uses first variant, count, grid pitch in millimetres and output directory. The reference mesh pitch is 18 mm. Use the 12 mm option for new comparisons with separate checks. A CPU run can differ slightly in rounding, mesh vertex order, floating point text and PNG compression. Compare decoded values and the geometry checks before judging a change.

## Inputs

- [Jolcham Oak Bark 01](https://polyhaven.com/a/jolcham_oak_bark_01) by Charlotte Baglioni supplies colour, displacement and roughness from the 8192 × 16384 edition. Rename the three original `jolcham_oak_bark_01_*_8k.png` maps to `inputs/oak-diff.png`, `oak-disp.png` and `oak-rough.png`.
- [LeafSet012](https://ambientcg.com/view?id=LeafSet012) and [LeafSet016](https://ambientcg.com/view?id=LeafSet016) by ambientCG supply colour, displacement, opacity and roughness from their 8K PNG archives. For each selected member replace the prefix `LeafSet012_8K-PNG_` or `LeafSet016_8K-PNG_` with `leaf-012-` or `leaf-016-`. Put the resulting PNG files in `inputs/`.
- The fur field is procedural and has no photographic input. See [Poly Haven](https://polyhaven.com/license) and [ambientCG](https://docs.ambientcg.com/license/) for the scan licences. Compute access terms apply separately.

The scripts read local maps, write only the requested output and never require network access on a compute node. The job validates GPU samples against host samples, checks all three 8K map formats plus the preview, decodes every written PNG against its source buffer and checks the family’s geometry. A plausible wrist silhouette, leaf response to wind and branch readability still need visual review in motion.
