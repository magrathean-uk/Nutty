# Offline compiler checks

**23 December 2026.** All three CUDA programs compiled and linked on Linux for x86-64 and AArch64. The [Isambard-AI nodes](https://docs.isambard.ac.uk/specs/) pair Arm CPUs with Hopper GPUs. The checks cover compilation for the two architectures and CPU rendering of small woodland samples. GPU execution, the site driver and new 8K bakes remain untested on the cluster.

## What the job scripts built

The builds used the [CUDA 13.5.1 toolkit](https://developer.nvidia.com/cuda-toolkit-archive), [NVCC 13.5.79](https://docs.nvidia.com/cuda/cuda-toolkit-release-notes/index.html), GCC 16.2.0, C++23 and the `sm_90` target. The [NVIDIA compiler guide](https://docs.nvidia.com/cuda/cuda-compiler-driver-nvcc/index.html#cross-compilation) describes selecting a cross compiler with `-ccbin`. These builds used the Arm server libraries and a matching GNU cross compiler.

| Study | Job script | Kernels | Bytes of GPU instructions |
| --- | --- | ---: | ---: |
| Oak | [oak.sbatch](../../../Oak-8K/Study/oak.sbatch) | 3 | 34,432 |
| Climb | [run.sbatch](../../../Climb-8K/Study/run.sbatch) | 2 | 47,488 |
| Woodland | [run.sbatch](../../Kit/jobs/run.sbatch) | 1 | 56,192 |

The scripts ran in a disposable Linux directory. Each reached a substitute for `srun` that stopped before launch. The woodland build used the branch option to include the junction tool. The other studies needed only the expected scan directory layout for compilation. The test checked the host executable architecture and the dynamic libraries required by each build. No driver or Slurm installation was involved.

The [binary inventory](objects.csv) lists source hashes relative to the Materials directory and the SHA-256 digests of both CUDA objects extracted from each executable by `cuobjdump -xelf all`. The first objects differed between platforms. The second objects matched for each study. Each of the six [kernel instruction sections](kernels.csv) matched byte for byte, covering 138,112 bytes. These checks say nothing about frame rates on Apple hardware.

## Compare the CPU results

The woodland check used the [11 input maps and seven job files](../../Kit/SHA256SUMS). The Mac used Apple Clang. Linux used GCC 16.2.0 on x86-64 and the Arm build under QEMU user-mode emulation. Python 3.15.3 checked two examples per family, including branch geometry. The PNG comparisons cover 18 maps of 512 × 512 pixels per pair. They exclude the inspection thumbnails and geometry.

| Comparison | Differing pixels out of 4,718,592 | Largest channel difference |
| --- | ---: | ---: |
| [Linux x86-64 against emulated Arm](linux-arm.csv) | 0 | 0 |
| [Mac against either Linux build](mac-linux.csv) | 4 | 5 of 65,535 |

Only the 16-bit branch height maps changed. One pixel differed in branch 22 and three in branch 23. Every colour, opacity, trait and fur length sample matched. The two Mac comparison reports were identical. The [earlier full-size check](../README.md#compare-the-full-8k-maps) used the previous toolchain.

### Repeat the small comparison

Use the [kit instructions](../../Kit/README.md#inspect-one-set-without-a-gpu) on each host. Use fur variants 7 and 8, leaf variants 5 and 6 and branch variants 22 and 23. Place the six variant directories directly under each comparison root. Run these commands from the [Review directory](../) and supply two roots. The reader decodes each PNG before comparing its samples.

```sh
c++ -O3 -std=c++23 -I../Kit/jobs compare-masters.cc -lpng -lz -o compare-masters
./compare-masters /path/to/first /path/to/second --smoke > small-comparison.csv
```

Without `--smoke`, the reader expects all 396 full-size maps. It returns an error for missing inputs, incorrect image layouts or unknown options. Inspect the numbers in the output to judge any pixel differences.
