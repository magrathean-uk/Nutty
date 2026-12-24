# Woodland 04 · paws, branches and leaves

[Compare the 216 variations offline](Compare.html) · [Inspect the 8K inventory](../Inventory/README.md) · [Run the study](Kit/README.md) · [Inspect the measurements](Review/README.md)

Start with **branch 005**. Compare it with **014** in plain grey before switching the bark back on. Look at where the limb joins the trunk and how much room would remain for the paws. In the viewer, choose **Growth** to see where the added moss and lichen sit. For the wrist, compare fur 005 and 029 in the same flow slot. The HTML file contains all its previews. Open it locally from the checkout. The 8K labels identify folders in the working archive.

These are offline material and shape studies. The playable oak, game code, installed phone build and runtime assets have not changed.

![First 24 junctions under the same light](Previews/wood-1.jpg)

## What came back from AIRR

Each family ran on one NVIDIA GH200 120GB. The three jobs overlapped. Slurm reported completion and exit status zero for all three. The times include compilation and verification. All 132 sets contain three 8192 × 8192 maps, giving **396 full-resolution maps** in total. The companion 1024² colour previews are separate.

| Family | Job | Elapsed | Deliverables | Evidence |
| --- | ---: | ---: | --- | --- |
| Fur | 9893489 | 4 min 5 s | 48 wrist fields with five poses per guide set | [Tests](Verification/fur/tests.txt) · [432 files](Verification/fur/masters.sha256) |
| Branches | 9893491 | 8 min 24 s | 72 closed junctions with matching surfaces | [Tests](Verification/branch/tests.txt) · [720 files](Verification/branch/masters.sha256) |
| Leaves | 9893490 | 54 s | 12 sheets of eight blades, half green and half dry | [Tests](Verification/leaf/tests.txt) · [108 files](Verification/leaf/masters.sha256) |

The GPU kernels created the surface fields. CPU work on the same nodes decoded the inputs, wrote and re-read the PNGs, constructed guide curves and meshes, and checked them. These tools use deterministic procedural rules and measured inputs. No generative image model ran on the cluster. The Mac made independent host references, checked the returns and prepared the review material.

## Fur

[Compare all 48 colours](Previews/fur-colour.jpg) · [Review every guide set](Previews/poses.csv) · [Guide measurements](Verification/fur/tests.txt)

![The same guides at rest, in two gusts, pressed and released](Previews/poses.jpg)

The pale points mark fixed roots. Read left to right for rest, left gust, right gust, brush contact and partial release. The lower row shows radial height under the same patch, magnified 2.9× relative to the horizontal direction.

- Each of six colour palettes has eight length and flow variations. The colour map is a base for fibres. A flat application will still look painted. Start with 005 as the close comparison.
- Each `guides.obj` contains five groups with the same 1,024 six-point curves. Show one group at a time. `roots.csv` identifies the roots on a generic forearm in metres. Positive Y runs from wrist to elbow. The reference surface wraps around U. V runs towards the elbow.
- Across 49,152 roots, the recorded positions stayed fixed. Opposing gusts separated guide tips by **0.68–1.02 mm** on average per set. Strongly pressed guides lost **1.24–2.06 mm** of outward height. The five examples describe poses. An anatomical fit, collision with real bark and continuous spring response are future work.

## Branches

| Trunk group | Grey shape | Textured | Branch IDs |
| --- | --- | --- | --- |
| Upright | [View](Previews/shape-1.jpg) | [View](Previews/wood-1.jpg) | 000–023 |
| Leaning | [View](Previews/shape-2.jpg) | [View](Previews/wood-2.jpg) | 024–047 |
| Older | [View](Previews/shape-3.jpg) | [View](Previews/wood-3.jpg) | 048–071 |

[All bark maps](Previews/branch-colour.jpg) · [Growth masks](Previews/growth.jpg) · [Suggested comparison order](Previews/branch-order.csv) · [Geometry tests](Verification/branch/tests.txt)

Each sheet has six columns. They show a tight fork, open fork, sweeping limb, drooping limb, healed stub and torn stub. The rows change how each limb grows. All 72 pieces passed as one connected surface with no boundary edges. The 18 mm sampling grid gave 98,840–126,756 triangles per piece. These are high-detail reference meshes for judging shape. They need simpler runtime meshes and separate collision tests.

`junction.obj` and its material use two cylindrical UV regions. Wrap U, clamp V and inspect the collar and side twigs for projection stretch. The flat trunk ends are cuts through a short study section. `axis.csv` records segments, radii and proposed bend weights in metres and normalised units. The attachment should stay stable when the outer limb moves.

The [comparison order](Previews/branches.txt) cuts the worst overlap between neighbouring limb silhouettes from **80.7% to 18.3%**. This includes the last piece beside the first. The test uses the projecting half in one fixed view. A playable sequence still needs a steering and clearance check from below.

For a sparse patch and a heavy one, switch **Growth** between **010** and **062**. The [measured maps](Previews/growth.csv) average 1.93–12.53% added moss and 2.18–4.42% added lichen. Branches 050 and 053 had the most similar added moss, with 17.75% overlap at the same UV coordinates. Marks in the original scan can recur. Check 033 in particular under moving light. Its colour change across the wrap was 1.31 times the average step inside the preview.

## Leaves

[Green blades](Previews/green.jpg) · [Dry blades](Previews/dry.jpg) · [Green order](Previews/green-order.csv) · [Dry order](Previews/dry-order.csv)

The 96 variations come from fourteen source specimens. Each sheet is 8K with four columns and two rows. **Each slot is 2048 × 4096**, including transparent space. New proportions, lobes, twist and colour retain the same source coordinates across the material layers. Existing tears and holes in the source can still identify a repeated donor.

Use one named object from `blades.obj` at a time. The eight objects share an origin at the attachment point. The folded mesh has 11 × 18 vertices, including a margin around the scan. The OBJ uses bottom-left UVs. The CSV records anchors from top left. Bind `colour.png` as colour and straight alpha if the importer ignores the MTL opacity directive. Some specimens have a very short stalk. Check the actual anchor against its twig before use.

All 96 sampled outlines differed. Leaves 015 and 027 share **97.8%** of their normalised outline. Keep them apart. Seen from below, the [closest pair](../AIRR-05/CPU-2026-12-24/Tables/blades.csv) is 049 and 085 at 91.6%. Use that list for the climb. The [selection test](Previews/leaves.txt) reduced the worst neighbouring overlap from 75.6% to 71.9% for green and from 86.3% to 73.3% for dry leaves. It includes the wrap back to the first entry.

## Channel guide

| Map | Colour space or units | Contents |
| --- | --- | --- |
| `colour.png` | sRGB, 8 bits per channel | Unlit colour and straight opacity. Fur and bark are opaque. |
| `length-um.png` | Unsigned 16-bit, linear | Wrist guide length in micrometres. |
| `height.png` | Unsigned 16-bit, linear | Relative wood or leaf relief. Calibrate displacement separately. |
| Fur `traits.png` | Linear RGB8 | Red decodes as `R / 127.5 - 1` for signed lateral direction. Green is stiffness and blue is roughness. |
| Branch `traits.png` | Linear RGB8 | Roughness, added moss coverage and added lichen coverage. |
| Leaf `traits.png` | Linear RGB8 | Roughness, bend response and a transmission estimate. |

Each folder has a seed in `recipe.csv` and coverage statistics in `stats.csv`. The [source scans](Kit/README.md) are CC0. The displacement inputs remain 16-bit. Colour and roughness inputs use the high byte where the publisher supplied 16 bits. See [rights and research credits](../../CREDITS.md) before reuse.

## What to try on the phone

Use one planted paw, a single solid fork and a leaf that crosses a sunlit edge. Change one thing per pass. Inspect contact shadows, moving fibres, leaf shimmer and the opening through the wood. Keep the best source masters. Measure live texture memory, motion response, frame timing and heat at 60 fps before testing faster modes. The [phone plan](../../12-Development-plan.md) keeps visual quality and device performance separate from offline asset size.
