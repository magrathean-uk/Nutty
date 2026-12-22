# First climb checkpoint

**22 December 2026, 22:54 GMT.** The first oak is playable on Mac. [Controls, build, media and source details](Gameplay.md) · [App](../Builds/Nutty.app) · [First approach at 8K](../Captures/First-branch-8K.png) · [Full climb](../Captures/Full-climb.mp4) · [Hit](../Captures/First-impact.mp4).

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

The important change at 60 Hz on fast displays was a minimum 16 ms presentation duration. The first test had many alternating 8.33 and 25 ms gaps despite averaging 60.04 fps. The two repeats improved spacing, with occasional misses still present. Leave 60 as the default. The 120 Hz path is unchanged. The longer Mac result is below. Phone performance remains open.

## Repeated climbs

**The M3 Pro averaged 59.81 fps over 96 successful climbs. Frame spacing still needs work.** The 60 Hz run at 1,206 × 2,622 completed between 22:26 and 22:47 GMT. Its 96 × 12.5 s of simulated climbing gave 20 minutes of active play. The test waited 0.4 s at each finish. The report excludes intervals between climbs. [Per-climb data](../Captures/Measurements/Endurance-60/climbs.csv) · [Per-frame records](../Captures/Measurements/Endurance-60/frames.csv).

| M3 Pro measure | Whole run | Last five minutes of climbing |
| --- | ---: | ---: |
| Mean rate | 59.811 fps | 59.821 fps |
| Presentation gap p50 / p95 / p99 / max | 16.67 / 16.67 / 25.00 / 33.33 ms | 16.67 / 16.67 / 25.00 / 33.33 ms |
| Gaps over 20 ms | 1,125 of 71,853 | 288 of 17,967 |
| GPU p50 / p95 / p99 / max | 6.99 / 13.32 / 15.02 / 38.49 ms | 6.86 / 13.57 / 14.92 / 33.64 ms |

The log contains 71,950 submissions, 71,949 presentation timestamps and 71,950 GPU times. No reversed timestamps. Thermal state stayed nominal in all sampled climbs. End-of-climb resident memory ranged from 239.14 to 273.59 MiB, ending at 239.19 MiB. Metal allocated size stayed at 263.14 MiB. Those counters overlap. Do not add them together.

This is a stability measurement. The observed GPU p95 exceeds the proposed 11 ms budget. The 1.57% long-gap share is a useful warning. It cannot be used as a fixed-slot miss rate. The test does not identify repeated poses or include the retry screen in the intervals. The [phone acceptance test](../12-Development-plan.md) remains outstanding.

## Leaf shader comparison

**Keep the single colour pipeline.** Test B used a function constant to separate opaque wood and paws from leaves that discard transparent pixels. Six identical camera poses at 1,206 × 2,622 showed small but nonzero changes. Between 4,127 and 8,879 pixels per pose differed by more than 4 of 255 in at least one channel. Much of the change lay in the middle third of the image.

Each timed block covered two climbs. Order was A, B, B, A at 60 Hz and B, A, A, B at 120 Hz. The original A and the experimental B both had 11 long gaps in four climbs at 60 Hz. At 120 Hz A had 30 and B had 54. All runs reported nominal thermal state. No consistent GPU improvement justified the extra pipeline. The experiment is outside the playable build. [Per-block results](../Captures/Measurements/Leaf-comparison) · [Measurement hashes](../Captures/measurement-hashes.sha256).

## Next evidence needed

1. Improve the hard lip where a branch grows out of the trunk, depth and sharpness under the paws, fur colour, and visible grip at speed. Compare the same poses with the [concept](../Concepts/First-grip.png). Preserve the measured collision envelope. Keep the real 3D trunk and both camera paths in sync.
2. Exercise steering through actual controls, including a physical iPhone. Test stale samples, pause, resume, flat holds, controller connection and a deliberate recovery from a scrape. Verify TV focus and buttons on hardware. Make the first move easier to read if players hesitate.
3. Add sustained measurement and repeatable timing capture on device. Keep the fixed run and per-frame timestamps. Check the HUD, sound, thermal state, dropped frames and memory over 20 minutes. Keep the Mac results distinct from the phone results.
4. Hold story, extra modes, changing trees, seasons and wildlife until the one-oak proof is convincing. Work locally and keep the player archive independent of the research library. Preserve a tested package while iterating.
