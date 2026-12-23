# AIRR 03 · Light on the first fork

**Completed on 23 December 2026.** Job 9892536 ran to completion on one NVIDIA GH200 in 27 seconds. All three 8192 × 8192 masters returned and passed verification. [Read the results](Results-9892536/README.md) or download the [returned viewer](Results-9892536/Review.html) and open it locally. The app and the installed phone build are unchanged.

[Try the local shadow viewer](Relief-preview.html) · [Transfer archive](https://github.com/magrathean-uk/Nutty/releases/download/woodland-04/nutty-relief-03.tar.gz) · [Archive checksum](nutty-relief-03.tar.gz.sha256) · [Runbook](Runbook.md) · [Data specification](JOB.json)

## Reproduce the study

For a repeat run, send the archive and the adjacent checksum. The 122.58 MiB archive contains a single lossless height field, the GPU study, a verifier, a viewer template, the job description, instructions and an internal manifest. No game source, app bundle, photos, account details or signing files travel with it. The viewer here uses two local CPU crops. The GPU job returns its own viewer alongside the numerical results.

| Check | Value |
| --- | --- |
| Compressed bytes | 128,532,729 |
| Archive SHA-256 | `69e4794ad381339193fc6bc198b9b7a757c7955c5bde78feb44cd053a6d11331` |
| Input SHA-256 | `34ddab8a324fcca8ee69892ac9313ab4a5d8640af9db61647860d63a2232de3d` |
| Job shape | One GH200, 12 minutes maximum. The full job checks four small regions before starting the 8K calculation. |
| Return | Review archive, six 8K channel views and 3.1875 GiB of directional masters. [Download by scale](Results-9892536/README.md). |

## Why this batch goes first

The bark looks flat during the turn. A change of light should move shadow from one side of a ridge to the other. Test this on the same patch the claws already follow. The [second study](../Climb-8K/README.md) supplied the 18 m layout and its moss variation. This one isolates a 2 m band containing the first fork and a join. It cannot change the silhouette of a smooth branch collar. That still needs shaped wood and a matching contact surface.

Open the viewer in a browser. Choose the first fork, set the light to **Right** at **16°**, then turn it towards the crown. Repeat on the join and check for a straight line through either axis. These are native 256 × 256 samples, about 59 × 63 mm per patch. Each percentage below counts pixels in local shadow with the light from the right. It measures a threshold on this surface only.

| Local CPU crop | 27 mm | 36 mm | 45 mm |
| --- | ---: | ---: | ---: |
| Bark beneath the first fork | 40.0% | 49.7% | 56.5% |
| Panel join at the wrap | 53.8% | 64.2% | 71.3% |

Start with **36 mm**, the prototype’s encoded depth scale. More shadow can obscure the gap between claw and bark. Use 27 and 45 to judge how much the shadows change. These three settings scale the same relative height field. A real ridge will occupy only part of the range.

## What passed here

- Both displacement PNGs matched the [panel checksums](../Climb-8K/checksums.sha256). The 8,192 × 8,512 input includes genuine margins above and below the 8K square. All 68,096 blocks of 32 × 32 samples reduced to the same bytes as the corresponding [contact grid](../../Game/Assets/Height.bin).
- The host evaluator passed a flat plane, a known slope and step, a wrapping ridge and gain order checks. Address and undefined behaviour sanitisers found no faults in the tested path. All 49,152 smoke records passed. The independent double-precision comparison checked 7,344 values with a maximum error of one quantisation step.
- A fresh extraction matched the archive and member checksums. The host results reproduced byte for byte. Corrupt input and damaged output were rejected. A sparse layout fixture exercised full-width seeking, all four witness windows, 126 reduced blocks and a deliberately damaged wrap. The fixture only supplies test data at known positions.
- The viewer matched the centre of each witness window. A local browser exercised two crops, 16 directions and five elevations, including a fully open overhead light. The percentage in shadow decreased or stayed level as the light rose.
- The shell passed syntax and ShellCheck. Apple Clang parsed both CUDA host and device paths against NVIDIA 12.6 headers, with a partial support warning. The full run used CUDA 12.6.77 on a GH200. Its [returned checks](Results-9892536/tests.txt) include the four regional comparisons and all 126 sampled proxy blocks.

## How this feeds the phone test

Compare the returned masks to the **same** camera turn and light. Reject seams, false shadow bands and edges that slide away from the contact. Sample the sun direction in each point’s tangent frame. Account for the existing ambient occlusion and relief before adding any new darkening. Never multiply the same occlusion twice. Keep the large masters offline. Try a compact filtered representation on one fork only if it earns the memory and shading time.

The [MetalFX and pacing plan](../../05-iOS-Metal.md) keeps reconstruction separate from material detail. Use identical bark, light and inputs for native and reconstructed frames. [Phone acceptance](../../12-Development-plan.md) still needs a timed run on the physical device.
