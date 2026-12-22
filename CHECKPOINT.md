# First climb checkpoint

**22 December 2026, 22:24 GMT.** The first oak is playable on Mac. [Controls, build, media and source details](Gameplay.md) · [App](../Builds/Nutty.app) · [First approach at 8K](../Captures/First-branch-8K.png) · [Full climb](../Captures/Full-climb.mp4) · [Hit](../Captures/First-impact.mp4).

## Current build

- The game source is in the local Game repository. Revision `09c0b61` produced the packaged arm64 Mac app and generic tvOS Release build. `dc54100` added a simulator-only presentation fallback. The generic iOS build and simulator UI test passed again. Device builds are unsigned. The signed local Mac test bundle passed strict signature and resource checks, opened its own window and closed normally. The ZIP passed integrity and SHA-256 checks. No distribution signing or publication.
- The tree uses nine different 8K section sets generated with AIRR, reconstructed from compact fields and verified against raw pixel hashes. See the [material report](../Materials/Climb-8K/README.md). All 33 publisher originals matched the register's sizes and SHA-256 hashes. Confirm production rights for the compute outputs before commercial use.
- A 120 Hz simulation drives forward acceleration, angular steering with braking, contact, scrape, fail and finish. Two forepaws plant at interpolated contact points. Their loaded centres stay still in bark coordinates. A small shader movement flexes the digits in flight. There is no full animal skeleton or four-foot force solver.
- The 18 m run has four main obstacles and eight other solid branches around the back. The first two openings lead left then right. Hold the right side past the third, then turn back. A valid back route remains. Live adjustments include touch-only mode and an automatic pause when motion data is stale by more than 100 ms.

## Evidence

| Check | Observed |
| --- | --- |
| Simulation | 1,039/1,039 checks. The clean trace reached 18 m in 12.5 s. All 81 tested timing and strength variations passed. Neutral ended at 3.36 m. |
| Bypass search | None of 4,001 constant inputs won. Thirteen tightly timed single turns out of 105,000 won. These are samples, not a proof of fairness for new players. |
| Branch roots | 72 edge passes. Maximum sampled ellipse deviation bound 0.83 mm at 6,144 intersections of root triangles with the displaced bark function. This does not measure perceived clearance on screen. |
| Paws | 293/293 checks. Loaded centres were fixed. The sampled central toe point stayed in frame on 100% of loaded samples on the winning path and at least 97% on the tested hard turns, rounded to whole percentages. Individual toes can still crop or clip. |
| Tilt | Synthetic gravity, calibration, wrap, noise, flat-screen handling and response at 30, 60, 100 and 120 Hz. Physical hand feel is untested. |
| Mac keys | A separate live window completed the full 18 m through the regular local event monitor. Space started, left and right arrows steered, Escape paused at 2.12 m, Return resumed and A cleared the last turn. The test sent no events to other apps. |
| Simulator | iPhone 17 Pro, iOS 27.2. Release UI test passed in 15.16 s. It launched, started, paused, resumed, hit a branch and retried. [Start](../Captures/Simulator-Ready.png) · [Climbing](../Captures/Simulator-Climbing.png) · [Impact](../Captures/Simulator-Branch-impact.png). |
| Exports | Three 4,608 × 8,192 game renders. H.264 videos at 1,080 × 1,920 with 48 kHz stereo AAC. Successful and impact replays decoded through all 792 and 206 frames. Integrated loudness was −20.0 and −20.9 LUFS respectively. [Capture hashes](../Captures/checksums.sha256). |

## Live Mac presentation

Apple M3 Pro, macOS 27.3. Each row is a separate 12.5 s climb in a visible MetalKit test window using the game's session and a fixed 120 Hz input trace. The live audio graph ran with its final output muted. The test omitted the SwiftUI overlay. The window server composited the drawable into a smaller window. These measurements are specific to that Mac. The larger drawable matches the simulator's pixel dimensions. The physical iPhone and Apple TV were unavailable.

| Drawable and requested rate | Submissions | Distinct timestamps | Mean fps | p95 gap | Max gap | Long gaps | GPU p95 |
| --- | ---: | ---: | ---: | ---: | ---: | ---: | ---: |
| [900 × 1,600 · 60, before pacing change](../Captures/Measurements/900-60-before.csv) | 751 | 750 | 60.04 | 25.00 ms | 25.00 ms | 132 | 5.94 ms |
| [900 × 1,600 · 60, A](../Captures/Measurements/900-60-a.csv) | 750 | 749 | 59.88 | 16.67 ms | 25.00 ms | 8 | 9.70 ms |
| [900 × 1,600 · 60, B](../Captures/Measurements/900-60-b.csv) | 751 | 750 | 60.00 | 16.67 ms | 25.00 ms | 12 | 11.82 ms |
| [900 × 1,600 · 120](../Captures/Measurements/900-120.csv) | 1,498 | 1,496 | 119.84 | 8.33 ms | 16.67 ms | 2 | 9.56 ms |
| [1,206 × 2,622 · 60](../Captures/Measurements/1206-60.csv) | 751 | 750 | 59.92 | 16.67 ms | 25.00 ms | 4 | 14.46 ms |
| [1,206 × 2,622 · 120](../Captures/Measurements/1206-120.csv) | 1,494 | 1,493 | 119.52 | 8.33 ms | 16.67 ms | 6 | 11.00 ms |

Long gaps exceed 1.2 times the requested interval. Mean fps uses the elapsed time between first and last valid presentation timestamps. A blank timestamp is unconfirmed. The timestamps are relative to the first valid one. GPU times span command buffer start to end, including any overlap with other work. GPU times alone do not establish display cadence. A separate 720-sample offscreen Mac sweep at 900 × 1,600 had GPU median 0.84 ms, p95 1.90 ms and max 10.67 ms.

The important change at 60 Hz on fast displays was a minimum 16 ms presentation duration. The first test had many alternating 8.33 and 25 ms gaps despite averaging 60.04 fps. The two repeats improved spacing, with occasional misses still present. Leave 60 as the default. The 120 Hz path is unchanged. No 20-minute thermal pass or physical phone performance claim.

## Repeated climbs

A two-climb retry check passed. A separate 96-climb Mac measurement at 1,206 × 2,622 and 60 Hz began at 22:26 GMT. Allow it to finish before running other graphics jobs. Treat it as pending until the log, CSV count and process exit agree.

## Next evidence needed

1. Improve the hard lip where a branch grows out of the trunk, depth and sharpness under the paws, fur colour, and visible grip at speed. Compare the same poses with the [concept](../Concepts/First-grip.png). Preserve the measured collision envelope. Keep the real 3D trunk and both camera paths in sync.
2. Exercise steering through actual controls, including a physical iPhone. Test stale samples, pause, resume, flat holds, controller connection and a deliberate recovery from a scrape. Verify TV focus and buttons on hardware. Make the first move easier to read if players hesitate.
3. Add sustained measurement and repeatable timing capture on device. Keep the fixed run and per-frame timestamps. Check the HUD, sound, thermal state, dropped frames and memory over 20 minutes. Keep the Mac results distinct from the phone results.
4. Hold story, extra modes, changing trees, seasons and wildlife until the one-oak proof is convincing. Work locally and keep the player archive independent of the research library. Preserve a tested package while iterating.
