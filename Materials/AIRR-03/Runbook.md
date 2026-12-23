# Nutty · Bark relief study 03

Compare how much light the ridges block where the first fork starts. This offline experiment keeps the surface layout fixed while varying one depth scale. It produces directional data that can respond to a moving sun. Keep the diffuse map free of shadows.

## Run on the allocated research system

Use [Isambard-AI scratch](https://docs.isambard.ac.uk/user-documentation/guides/slurm/) under the project that covers this research. Reserve 5 GiB free for one full job plus the transfer files. No model, external service, personal path or game checkout is needed. The batch file asks for one GH200 for up to 12 minutes. It uses the [CUDA toolchain](https://docs.isambard.ac.uk/user-documentation/guides/gpus_and_cuda/) from the earlier oak study. Confirm the modules and project scope at submission.

1. Place `nutty-relief-03.tar.gz` and `nutty-relief-03.tar.gz.sha256` together in an empty scratch directory. Check with `sha256sum -c nutty-relief-03.tar.gz.sha256` before extraction.
2. Extract with `tar -xzf nutty-relief-03.tar.gz`. Enter `nutty-relief-03` and run `sha256sum -c SHA256SUMS`. [JOB.json](JOB.json) defines the coordinate system, source hashes and byte layouts.
3. Choose one submission from this directory. `sbatch job/run.sbatch --smoke` checks four patches only. `sbatch job/run.sbatch --full` runs the same test first and proceeds to 8K only if it passes. Omitting the flag selects the small test. Each run creates a fresh `results-<job ID>` directory.
4. Check that Slurm reports completion with exit code zero and the log ends with `Finished and verified review.tar.gz`. Copy back only `review.tar.gz` and `review.tar.gz.sha256` first. Verify the archive, extract to a fresh directory and check `review.sha256` there. On macOS use `shasum -a 256 -c` with the appropriate file.
5. Open `Review.html` offline. Sweep across the ridges at 16° above the local tangent and turn towards the crown. Switch to the join. Compare the shape of the shadows and how the remaining safe line would read under a paw. Review the full masters in scratch only if the small study warrants it. Check `masters.sha256` there before reuse or after transfer with the same paths.

If a check fails, keep the log, stop and investigate. Partial results do not qualify for review. The script never submits a second job or transfers files.

## What the numbers mean

One 2 m band wraps a reference cylinder of radius 300 mm. The native 16-bit field includes 160 rows of real neighbouring material above and below. The core covers 2.6015625–4.6015625 m above the root. Its 4 m panel boundary crosses the left and right wrap at core row 2,464. The model excludes the collar, large ribs, paws and live shadow maps. It isolates relief including the growth already in the height field.

The 27, 36 and 45 mm settings specify the full encoded span. The actual field covers only part of that range. The middle setting follows the prototype scale. None is a measured bark depth. For each point, sample a 32 mm path in 0.25 mm steps along 16 directions with bilinear filtering. Correct for the curvature of the reference cylinder. Record the highest blocker above the tangent. This is a sampled local horizon. Thin ridges between samples and blockers more than 32 mm away can be missed.

- Three 8,192² masters end in `.h16s`. Each pixel has 16 unsigned horizon bytes from 0° to 90° followed by a sky openness estimate. Bin 0 points right, 4 towards the crown, 8 left and 12 towards the roots. Sky uses the mean squared cosine of the horizon angles, scaled to 0–255. Higher means more open.
- Three 1,024² comparisons end in `.h8s`. Each stores the eight even bins and sky, averaged over 8 × 8 source pixels. Use the full-resolution crops in the viewer for threshold tests. Averaging angles can erase narrow blockers.
- Full masters total 3.1875 GiB. The three smaller maps total 27 MiB before compression. The returned viewer contains only two matched crops at all three scales, each 64² for smoke or 256² for full. It visualises a binary visibility test in local coordinates. All outputs are analysis data.

## Evidence and provenance

The smoke check covers 49,152 records including the upper and lower borders. It compares 7,344 values with independent double-precision rays at a tolerance of one byte value, checks sky and gain order and validates each reduced block. The full check verifies output sizes, exact agreement with the four GPU test regions and 126 sampled proxy blocks. The viewer checks registration against the same samples.

Derived from the nine-section oak study, seed 39261222. Its original input was the 4,096 × 8,192 [Jolcham Oak Bark 01](https://polyhaven.com/a/jolcham_oak_bark_01) scan by Charlotte Baglioni under [CC0](https://polyhaven.com/license). The 8K grid describes the derived layout. The [compute access terms](https://docs.isambard.ac.uk/policies/access_terms/) apply separately.
