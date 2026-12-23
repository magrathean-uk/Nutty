# Read and reproduce the comparisons

[Open the viewer](../Compare.html) by saving the HTML and opening it in a browser. The page is self-contained. All previews are embedded. The diagrams use the returned data. The shaded branches are offline projections with one camera and light, separate from the Metal renderer.

The [C++23 checks](Toolchain/README.md) cover the current scripts. They include all three Linux CUDA builds and the six small CPU examples. The larger comparison below uses the original archived runs.

## Run evidence

The [submission manifest](../Verification/fur/input.sha256) ties all three runs to the same eleven maps and seven tools. Each family keeps an identical copy. The [current kit manifest](../Kit/SHA256SUMS) describes newer job tools. The compiler records below are historical. Every GPU job tested two small cases, sampled its strips against host code, decoded its PNGs against the original buffers and checked the saved files. The three review archives passed 716 internal file checks in total. Each review tar in the local working archive retains the original member content, with account and group information removed from the archive headers.

| Family | Compiler record | Small return | Local tar SHA-256 | Internal member checks |
| --- | --- | --- | --- | --- |
| Fur | [Provenance](../Verification/fur/provenance.txt) | `woodland-fur-review.tar.gz` | [SHA-256](../Verification/fur/woodland-fur-review.tar.gz.sha256) | [262 files](../Verification/fur/review.sha256) |
| Leaf | [Provenance](../Verification/leaf/provenance.txt) | `woodland-leaf-review.tar.gz` | [SHA-256](../Verification/leaf/woodland-leaf-review.tar.gz.sha256) | [70 files](../Verification/leaf/review.sha256) |
| Branch | [Provenance](../Verification/branch/provenance.txt) | `woodland-branch-review.tar.gz` | [SHA-256](../Verification/branch/woodland-branch-review.tar.gz.sha256) | [384 files](../Verification/branch/review.sha256) |

The [CPU and GPU comparison](../Verification/preview-comparison.csv) covers all 132 independently encoded 1024² RGBA previews. Of 138,412,032 pixels, 3,151 changed in just one channel by one integer step. This check uses colour and opacity previews. Full-resolution integrity uses a separate SHA-256 list for every file, including geometry and metadata.

- [Fur guides](../Previews/poses.csv) compare all five OBJ curve groups. The upper diagram plots actual front-facing guides. The lower view shows an exposed patch in axial and radial coordinates. Colour helps separate roots from tips. A single guide stands for many future hairs.
- [Branch comparisons](../Previews/branch-outlines.csv) measure the projecting half of a fixed orthographic image. [Leaf comparisons](../Previews/leaf-outlines.csv) use the original 8K opacity channel at a threshold of 96, centre on the occupied bounding box and fit the longest dimension into a 96 × 96 square. No mirror or rotation search is applied.
- [Suggested orders](order.py) keep one of each donor or branch form in every full group. The program minimises the worst adjacent overlap, including the wrap, using a deterministic search. It offers a review order. A safe route still depends on approach speed, steering time and clearances.
- [Growth](../Previews/growth.csv) averages every added moss and lichen value in the returned branch trait maps. For the similarity check, average 32 × 32 texels into each 256² mask cell, sum the smaller coverages for two masks and divide by the sum of their larger coverages. Compare at fixed UV alignment. Scan marks in the source colour can recur independently. The seam columns record mean absolute RGB jumps across the wrap and between neighbouring columns in the 1024² preview.

## Compare the full 8K maps

[Measurements for all 396 maps](../Verification/master-comparison.csv) · [C++ comparison tool](compare-masters.cc)

The Mac baked the same recipes on its CPU. We compared all 26,575,110,144 decoded pixels with the GH200 results. Each map has its own grid. A pixel counts as changed if any channel differs. Across those grids, **99.9955% of pixels were identical**.

| Family | Layer | Maps | Changed pixels | Largest channel difference |
| --- | --- | ---: | ---: | ---: |
| Branch | Colour and opacity | 72 | 128,102 | 1 |
| Branch | Material traits | 72 | 11,479 | 1 |
| Branch | Relative height | 72 | 936,700 | 28 |
| Leaf | Colour and opacity | 12 | 1,227 | 1 |
| Leaf | Material traits | 12 | 671 | 1 |
| Leaf | Relative height | 12 | 15,523 | 12 |
| Fur | Colour and opacity | 48 | 64,863 | 1 |
| Fur | Material traits | 48 | 8,994 | 1 |
| Fur | Length (µm) | 48 | 35,731 | 1 |

Colour, opacity and material channels use 0–255. Length is in micrometres. The 16-bit branch and leaf height fields use 0–65,535 with no physical scale assigned. The largest bark change is 0.043% of that full range. Of the 53 changed leaf opacity values, none changed the outline decision at the review threshold of 96. Coordinates in the CSV count from zero at the upper left. A peak location of −1 means every sample matched.

The host and GPU share material rules and input scans. This comparison can detect disagreement between the two calculations. It cannot establish physical accuracy, visual realism, the cost of rendering in Metal or a sustained phone frame rate.

### Repeat the comparison

Build the [CPU baker](../Kit/README.md) in the extracted packet and give it a fresh output folder. A build from the current checkout uses C++23 and has not been compared with these results. The following calls generate the required PNGs. The separate junction mesh step is unnecessary for this comparison.

```sh
mkdir host
./bake fur 0 48 8192 inputs host
./bake leaf 0 12 8192 inputs host
./bake branch 0 72 8192 inputs host
```

From this review directory, with the returned [masters available locally](../../Inventory/README.md), substitute your own host path below. The comparison reads matching files in pairs. Allow roughly 512 MiB for the two largest decoded plates per worker. The default build reads one pair at a time. OpenMP support is optional.

```sh
c++ -O3 -std=c++23 -I../Kit/jobs compare-masters.cc -lpng -lz -o compare-masters
./compare-masters /path/to/host ../Masters > check.csv
```

Check the command finished successfully before reading the CSV. Compiler settings can affect the last digits. The SHA-256 lists identify the returned masters independently of the CPU comparison.

## Rebuild the sheets

Use the [local master sets](../../Inventory/README.md) for `fur`, `branch` and `leaf`. Start in this directory with libpng, libjpeg and zlib on the C++23 compiler paths. Use Python 3.15.3, and set `NUTTY_PYTHON` if it is not `python3` on your path. Choose an empty output directory.

```sh
mkdir review-output
c++ -O2 -std=c++23 -I../Kit/jobs proof.cc -lpng -ljpeg -lz -o proof
./proof ../Masters review-output colour
./proof ../Masters review-output fur
./proof ../Masters review-output leaf
./proof ../Masters review-output branch
./proof ../Masters review-output growth
"${NUTTY_PYTHON:-python3}" order.py ../Masters review-output leaf > review-output/leaves.txt
"${NUTTY_PYTHON:-python3}" order.py ../Masters review-output branch > review-output/branches.txt
"${NUTTY_PYTHON:-python3}" report.py ../Masters review-output review-output/Compare.html
```

For a separate CPU reference, the [baker](../Kit/README.md) can produce the matching host sets. Compile `compare.cc` with the same include path and libpng, then pass it the host and GPU directories as the first and second arguments. Review the resulting CSV. Compression and compiler rounding can change the encoded files on another system.
