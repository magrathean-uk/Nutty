# First fork under a moving sun

**Start with the 36 mm field.** At a 16° light elevation from the right, the middle setting puts 47.34% of this whole band in shadow. Moving to 45 mm takes another 7.56 percentage points of direct light away. That can hide the separation between a claw and the wood. First compare the three settings during a turn with the same camera, surface and sun.

[Interactive comparison](Review.html) · [Numerical results](summary.csv) · [Returned checks](tests.txt) · [Review archive](https://github.com/magrathean-uk/Nutty/releases/download/woodland-04/review.tar.gz) · [Review checksum](review.tar.gz.sha256)

The public review tar preserves every file byte for byte and removes the original account and group from its container metadata. Its checksum is for the published archive. Download the HTML and open it locally. The two 256² patches use native samples from the full fields. Pick a light direction and elevation. The image above the fork and the one crossing the wrap answer different questions. The first shows whether the detail reads, the second exposes seams. The 16° figures below include all 67,108,864 pixels per scale.

| Depth span | Mean sky openness | In shadow from right | 8K sky | 8K right horizon | All 16 directions and sky |
| --- | ---: | ---: | --- | --- | --- |
| 27 mm | 90.57% | 37.20% | [PNG](https://github.com/magrathean-uk/Nutty/releases/download/woodland-04/first-fork-27-sky-8K.png) | [PNG](https://github.com/magrathean-uk/Nutty/releases/download/woodland-04/first-fork-27-right-horizon-8K.png) | [ZIP](https://github.com/magrathean-uk/Nutty/releases/download/woodland-04/first-fork-27.zip) |
| 36 mm | 86.57% | 47.34% | [PNG](https://github.com/magrathean-uk/Nutty/releases/download/woodland-04/first-fork-36-sky-8K.png) | [PNG](https://github.com/magrathean-uk/Nutty/releases/download/woodland-04/first-fork-36-right-horizon-8K.png) | [ZIP](https://github.com/magrathean-uk/Nutty/releases/download/woodland-04/first-fork-36.zip) |
| 45 mm | 82.75% | 54.90% | [PNG](https://github.com/magrathean-uk/Nutty/releases/download/woodland-04/first-fork-45-sky-8K.png) | [PNG](https://github.com/magrathean-uk/Nutty/releases/download/woodland-04/first-fork-45-right-horizon-8K.png) | [ZIP](https://github.com/magrathean-uk/Nutty/releases/download/woodland-04/first-fork-45.zip) |

Sky pixels encode the local opening from black to white. Brighter horizon values mean the light must come from higher up to clear the ridge. Read both as linear data. Use the full byte layout and direction conventions in the [specification](../JOB.json). These are relative depth settings on one measured source pattern. They do not establish a physical depth for any actual ridge.

## What passed

- Slurm job 9892536 ran on one NVIDIA GH200 120GB for 27 seconds with exit status zero. The job compared 49,152 small-region records with the full output. Its separate double-precision check covered 7,344 channel values within one quantisation step.
- The [master checksums](masters.sha256) and all 34 review checks matched after transfer. Rebuilding the viewer from the three returned fields gave a byte-identical file. Against the [local CPU viewer](../Relief-preview.html), only four of 6,684,672 channel values differed, all by one step. One difference was at 27 mm and three at 36 mm. The wrap crops matched exactly.
- The [offline reader](bark-report.cc) processed all 201,326,592 records and matched all 51 channel totals in the [GPU log](full/return/checks.txt). Increasing depth never lowered a directional horizon or increased sky openness. Each exported PNG decoded to the same source channel. [Checksums for the views](views.sha256) also cover the comparison and summary.

To repeat the full-field check, restore the [relief group](../../../Distribution/README.md). Compile the reader as C++17 with libpng and zlib, adding `../../Woodland-04/Kit/jobs` to the include path for `plates.hpp`. Run in a disposable copy of this folder. It writes the six PNGs and prints the CSV.

These fields cover local occlusion only. A real branch still needs its own shape, a grounded shadow and a visible way round it. Compare with the [branch study](../../Woodland-04/README.md). Phone performance remains unmeasured.
