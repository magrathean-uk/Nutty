# Reading a branch and bracing against it

The first collision at 3.355287 m used to swallow the right paw. Both hands now shorten their reach against the same root oval used for collision. The squirrel's body and the timing of the hit are unchanged. The sound uses the adjusted hold.

| Before | With the brace |
| --- | --- |
| ![Hand inside the branch](Before.png) | ![Claws on the bark below the branch](Braced.png) |

## Can the paws land there?

The [Metal test](../../../Game/Tests/GripChecks.swift) reads back the eight tip positions. It sampled 7,551 near-branch poses from 135 steering patterns, including 133 impacts. Before the fix 3,881 tips entered the root in 1,070 poses, including 696 tips at final impact. After the fix there were zero. Across the full set, 17,936 planted samples showed zero measured slip and a maximum seating error of 0.00056 mm relative to the intended 0.25 mm penetration. The 75,992 samples with more than 3 mm of lift cleared the trunk by at least 3.76 mm. [Test output](contact.txt)

This checks points against the collision ellipses and the trunk triangles. It leaves a separate question of whether a knuckle, wrist or hair can pass into a protruding piece of bark or the curved limb.

## When can you see trouble?

The [route test](../../../Game/Tests/RouteChecks.swift) starts at ground level and retains clean approaches in 5° heading bins. Each full turn starts after 100 ms. It tests the result of releasing steering at each fork. Of 68 reachable entries, 16 went straight through, four scraped and 48 collided. For each of those 48, a separate turn search located the last moment a tested escape could start.

The renderer drew a depth-tested branch ID and a matching colour frame every two simulation ticks for the final 1.1 s before that last choice, including both endpoints. Each screen shape has 3,216 pairs across nine of twelve branches. The top 14% stays out of the calculation for the overlay.

| Mac Metal render size | Smallest connected patch | Shortest side of its bounds | Lowest mean edge difference | Data |
| --- | ---: | ---: | ---: | --- |
| 390 × 850 | 5,326 px | 54 px | 24.92 | [Routes](Portrait/routes.csv) · [Frames](Portrait/decisions.csv) · [Check](Portrait/checks.txt) |
| 640 × 360 | 1,293 px | 27 px | 26.98 | [Routes](Landscape/routes.csv) · [Frames](Landscape/decisions.csv) · [Check](Landscape/checks.txt) |

Every measured frame kept a connected patch covering at least 0.1% of the screen, with both spans above the short screen dimension divided by 22, rounded down. Edge difference uses 8-bit luma a few pixels apart on opposite sides of an exposed border. The minima are independent. A large dark patch can still be confusing. This test cannot establish recognition, steering comfort, accessibility or reaction time in someone's hands.

Run `CHECK_ROUTES=1 CHECK_PAIRS=0 FRAME_WIDTH=390 FRAME_HEIGHT=850 Tools/inspect.sh /tmp/oak-portrait --visibility` from Game. Repeat at 640 × 360 in a fresh folder. The route and brace checks used the geometry in `59b8d57` on 23 December 2026.
