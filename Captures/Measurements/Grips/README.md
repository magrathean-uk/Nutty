# Room for the paws

## Moving between two branches

In a test across the centres of all twelve gaps, a 0.30 mm sideways shift could move the elbow by 13.01 mm. The renderer used to pick a single nearest root for both paws. Crossing the middle of the gap changed that choice instantly. In `ac0bfdf` each side contributes its own clearance, the shoulder moves before the wrist reaches the wood and the claws keep their hold.

[Earlier right wrist](wrist-before.png) · [Current right wrist](wrist-after.png) · [Live vertex shader](../../../Game/Sources/Forest.metal)

These are direct crops of pose 8 in the glancing run at 1,206 × 2,622 with four colour samples. The diagnostic is the largest change in direction between adjacent 8 mm sections along a model arm. The [original test](forearmA.txt) found 1,474 angles over 30° in 196,566 arm poses, reaching 46.97°. Applying the [smoother bend alone](forearmK.txt) removed the most visible kink. A [broader sweep](armProbe.txt) still found 45 lateral crossings and one return at 3.71 m/s. The completed change includes earlier hand placement and space for both elbows.

| Regression check | Earlier experiment | Current |
| --- | --- | --- |
| 2,520 pairs across the 12 gap centres, standing and turning both ways | [184 jumps over 1 mm, maximum 13.01 mm](middleBefore.txt) | [Zero over 1 mm, maximum 0.452 mm](middleAfter.txt) |
| 5,760 one-millimetre advances towards the outside edge of a root | [2.41 mm maximum lateral jump](entranceOld.txt) | [0.221 mm maximum](entranceFixed.txt) |

The gap test samples 70 heights with three turn rates in every opening. The approach test moves a nominal grip past the cutoff for calculating its outward swing. The two earlier failures were caught while developing the new wrist movement.

### Extended check on the M3 Pro

The [sweep](../../../Game/Tests/ArmSweep.swift) kept each row of three branches, rotated the start and tried the inside and outside of every opening. Across 5,712 fixed and 307,200 seeded steering patterns it examined 42,828,320 interpolated poses at four samples per physics tick. It selected the fastest, lowest, narrowest and closest poses on each path, plus settled impacts, for [Metal verification](../../../Game/Tests/GripChecks.swift).

| Seed streams | Poses on GPU | Smallest gap between arms | Maximum bend per 8 mm | Fastest return |
| --- | ---: | ---: | ---: | ---: |
| [0–7](armFinal0.txt) | 418,835 | 1.16 mm | 28.14° | 3.48 m/s |
| [8–15](armFinal8.txt) | 417,981 | 1.38 mm | 26.76° | 3.53 m/s |
| [16–23](armFinal16.txt) | 418,751 | 1.30 mm | 26.98° | 3.58 m/s |
| [24–31](armFinal24.txt) | 418,906 | 0.93 mm | 26.73° | 3.53 m/s |

Each row repeats the fixed paths, normal climbs and gap checks. Counts include these repeats. Each GPU pose tested 46,258 vertices. No planted tip slid. All four runs saw at least 0.745 mm between sampled arm vertices and the projected branch envelope. No pair of arm outlines crossed within an 8 mm height slice. The nearest hair or skin sample stayed over 34 mm from the eye. No coat or skin vertex penetrated the bark by more than 0.01 mm. Loaded claw tips enter it by 0.25 mm on purpose.

These tests sample the geometry against the collision ellipse and trunk triangles. A piece of mesh between vertices can still clip a curved limb. The arm measurement catches a kink in the model. It cannot establish the range of a living squirrel's joints.

Run the four batches from [Game](../../../Game) with a fresh output directory.

```sh
out=$(mktemp -d)
for stream in 0 8 16 24
do
    CHECK_ARMS=1 ARM_BATCHES=8 ARM_STREAM=$stream Tools/inspect.sh "$out/$stream" --grips
done
```

## Earlier single-root checks

A clean claw tip can hide an elbow passing through a root. The test now runs every vertex of both forearms through the same Metal deformation as the colour and shadow passes. Open the outer wrist before the fork. Tuck the other one towards the body. A loaded claw keeps its exact grip while a returning paw bends around it.

| Local M3 Pro check | [Before](beforeHands.txt) | [After](volumeLast.txt) |
| --- | ---: | ---: |
| Forearm samples over 0.5 mm inside the bark | 66,391 | 0 |
| Vertex samples inside the projected root envelope | 66,629,399 | 0 |
| 8 mm height slices with the left and right outlines crossing | 39,907 | 0 |
| Smallest lateral gap by slice | −61.37 mm | 3.10 mm |
| Smallest distance to eye | 53.17 mm | 34.84 mm |
| Fastest return in the fixed sweep | 5.62 m/s | 3.43 m/s |
| Fastest return in the second sweep | 5.36 m/s | 3.24 m/s |

The two checks used the same steering inputs and the same selection rule. They can select different instants in a stride. Each evaluated 46,258 vertices per pose in 98,283 poses, giving 4,546,375,014 vertex samples. The camera comes closer to the fur in the new pose and stays clear of the 8 mm near plane in these samples. The check uses projected root ellipses and lateral separation within height slices. It does not certify triangle intersections along a complete curved branch.

## Coverage

- Four complete trajectories include unrestricted turns across the bark seam. The test then covers 135 starts from ground level and 216 isolated passes at both sides of every branch.
- The [two extra sweeps](../../../Game/Tests/ArmSweep.swift) retained each row of three branches, rotated the start and omitted earlier rows. The first used 5,712 steering lines. The second used 9,600 with a fixed random seed. These include cases that might be unreachable through the earlier forks.
- The solver checked 2,155,616 poses at four samples per 120 Hz tick. Metal then checked the lowest, fastest, narrowest and closest-to-root poses on each of those lines, plus settled impacts. No non-claw vertex in the selected samples sank more than 10 micrometres into the bark. The deepest claw penetration was the intended 0.25 mm. There were 163,384 seated tips. The largest error was 0.00095 mm and the measured slide was zero on consecutive loaded poses. The shortest clearance among lifted tips over 3 mm was 3.76 mm.
- [Continuous motion tests](plantLast.txt) also checked 331 conditions with interpolation, hand visibility, reach, pauses and grip sounds. Tests with actual hands and a physical phone remain open.

Use `CHECK_ARMS=1 Tools/inspect.sh /tmp/nutty-grips --grips` in [Game](../../../Game) for both sweeps. The first is included in the usual test suite. The earlier measurement used `fe0887b` with the reporting kernel, sweeps and a two-paw accessor from `c9c084b`. New acceptance checks were disabled only for the earlier comparison. Both [the integrated version](volumeLast.txt) and [the new lighting run](sunVolume.txt) passed with them enabled.

## Moving shade

[The bake](sunEvidence.txt) projects leaf opacity from the actual grove into eight phases. It filters nine distance ranges separately, combining them into a 320 × 2,048 × 8 single-channel texture, 5 MiB before allocation overhead. The shader uses the primary leaf sway. Small secondary flutter is omitted from the shadow. Nearby wood and the animal still cast live shadows.

On the trunk, 24,968 of 108,000 test positions changed by more than three levels out of 255 through the cycle. Mean interception was 12.18% across 864,000 samples. Three of the nine height bands had no sample above 10% interception by this layer. Broad woodland shade and live branch shadows also affect the final light.

Rebuild with `Tools/dapple.sh Assets /tmp/new-dapple.bin` in Game. Two independent bakes and a third with coverage checks matched the checked-in bytes. The live shadow projection moved in whole pixel steps to within 0.00025 pixel in the frame sample. Sun-ray drift in the volume coordinates stayed below 0.000001.
