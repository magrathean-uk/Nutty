# First climb checkpoint

**23 December 2026, 01:11 GMT.** [Play on Mac](../Builds/Nutty.app) · [Local ZIP](../Builds/Nutty-Mac.zip) · [Controls and build instructions](Gameplay.md) · [One-oak plan](../12-Development-plan.md)

Press Space. Go left of the first fork, turn right, hold that line past the third and go left again for the fourth. Release the key to brake. Neutral steering ends at 3.36 m. The fixed finish is 18 m.

## What is in the local build

- The packaged Apple silicon Mac build comes from `59b8d57`. The ad hoc signature passed strict verification, the copied resources matched, the ZIP passed its integrity and [checksum](../Builds/checksums.sha256) checks and a separate launch opened a window and quit normally. Generic iOS and tvOS Release builds succeeded unsigned. No publication or device installation.
- All 54 [AIRR maps](../Materials/Climb-8K/README.md) contribute to the nine two-metre sections. A separate 4K scan supplies close fissures. Six compressed textures allocated 64,651,264 bytes on Metal. The surface test sampled 589,824 cells. The sound and shader moss classifications agreed on all 564,354 cells outside the threshold margin. Final commercial clearance for the compute outputs remains open.
- Bright and shaded bark, collars, fronds, claws and leaves are 3D geometry. The sun shadow follows the camera, the distant canopy uses a panorama and the smaller leaf clusters sway. The day and weather are fixed. [Picture comparisons](../Captures/Measurements/Picture/README.md) cover detail size, silhouette coverage and the effect of geometry culling.
- Four staggered claw contacts, moss damping, release sounds, a directional scrape, a separate branch crack, stereo woods and speed-dependent air share the same trigger logic with the replay. The sound tests passed 24,303 checks including missing and damaged recordings. The wood and brush recordings are proxies. No listening panel or hardware speaker test has been done.

## Control and contact evidence

| Check | Result |
| --- | --- |
| Steps and bypasses | 1,039 checks passed. The 12.5 s route and all 81 perturbations finished. No win in 4,001 constant controls. Five of 105,000 timed single turns won. These samples cannot rule out shortcuts. |
| [Steering sweep](../Captures/Measurements/Steering/README.md) | Moving the last fork to 16 m and shifting two side branches left a choice of three tested exits in all 323 eligible steady entries. The shortest time to choose the best available path was 1.48 s. The model includes 100 ms of delay. Human reaction and comfort remain open. |
| [Keys and replay](../Captures/Measurements/Steering/keyboard.csv) | A test window received its own keyboard events, paused, resumed and reached 18 m. Replaying the recording matched the state and contacts. Separate 120 Hz traces reproduced a clean run, an impact, one scrape with recovery and synthetic tilt. |
| Tilt | Synthetic calibration and response passed at 30, 60, 100 and 120 Hz. Sensor readings cannot affect an earlier physics tick. Interruptions, flat holds and switching controllers pause the climb. Physical hand feel is untested. |
| Collision | 6,157 checks passed. The continuous contact solver caught late and false contacts on the older time steps. At 138,240 samples the root mesh showed no buried or folded joins and a worst measured deviation of 0.35 mm. |
| [Reading the branches](../Captures/Measurements/Approaches/README.md) | In 68 reachable approaches there were 48 paths where letting go would cause a hit. During the last 1.1 s to decide, all 3,216 frame pairs in each of portrait and landscape kept the dangerous branch above the minimum screen size. Nine of twelve branches were represented. This needs playtesting. |
| [Bracing the paws](../Captures/Measurements/Approaches/contact.txt) | 331 checks passed. In 7,551 near-branch poses, 3,881 tips used to enter the root. Now zero did. The GPU test found zero slip for 17,936 planted tip samples. It also checked 75,992 lifted tips. The test covers the tips. A whole finger can still overlap the wood. |
| Impact | Scrapes and hits move the camera once, based on the velocity lost at contact. Reduce Motion disables the impulse. A square hit can trigger iPhone haptics, untested on hardware. |

## Evidence to watch

[Climb](../Captures/Full-climb.mp4) · [Glancing hit and recovery](../Captures/Close-pass.mp4) · [Straight into the fork](../Captures/First-impact.mp4) · [8K first branch](../Captures/First-branch-8K.png) · [8K crown](../Captures/Crown-8K.png) · [File hashes](../Captures/checksums.sha256)

The three 1,080 × 1,920 movies use the real rendering and contact code. Offline encoding fixes the output at 60 frames per second. All 792, 801 and 206 frames respectively decoded. Each has stereo 48 kHz audio. All six stills were rendered at 4,608 × 8,192. Earlier simulator pictures predate these materials and paws.

## Timing reference and open work

The [first 20-minute mixed run](../Captures/Measurements/Reference/README.md) at `d71ffbd` averaged 59.96 fps on an M3 Pro at 1,206 × 2,622. Averages hid 172 missed slots, worst minute 21 and 49 long transitions in 119 retries. The target is 72 or fewer missed slots with at most three in any full minute. [Display scheduling](../Captures/Measurements/Display/README.md) · [Sampling](../Captures/Measurements/Sampling/README.md)

Neither 60 nor 120 has been demonstrated on an iPhone. A simulated iPhone passed the initial interface sequence before the latest changes. The repeat stopped at the simulator operating system logo before the test app launched. Tilt in a person's hands, small speakers, device heat, genuine input latency and the look in motion still need checking. Keep this a single oak until those pass.

## Early measurement history, 22 December

The following results belong to the original trial before the fourth fork moved and the renderer changed. These gave us the reference for the next test.

### Live Mac window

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

### Repeated climbs

**The M3 Pro averaged 59.81 fps over 96 successful climbs. Frame spacing still needs work.** The 60 Hz run at 1,206 × 2,622 completed between 22:26 and 22:47 GMT. Its 96 × 12.5 s of simulated climbing gave 20 minutes of active play. The test waited 0.4 s at each finish. The report excludes intervals between climbs. [Per-climb data](../Captures/Measurements/Endurance-60/climbs.csv) · [Per-frame records](../Captures/Measurements/Endurance-60/frames.csv).

| M3 Pro measure | Whole run | Last five minutes of climbing |
| --- | ---: | ---: |
| Mean rate | 59.811 fps | 59.821 fps |
| Presentation gap p50 / p95 / p99 / max | 16.67 / 16.67 / 25.00 / 33.33 ms | 16.67 / 16.67 / 25.00 / 33.33 ms |
| Gaps over 20 ms | 1,125 of 71,853 | 288 of 17,967 |
| GPU p50 / p95 / p99 / max | 6.99 / 13.32 / 15.02 / 38.49 ms | 6.86 / 13.57 / 14.92 / 33.64 ms |

The log contains 71,950 submissions, 71,949 presentation timestamps and 71,950 GPU times. No reversed timestamps. Thermal state stayed nominal in all sampled climbs. End-of-climb resident memory ranged from 239.14 to 273.59 MiB, ending at 239.19 MiB. Metal allocated size stayed at 263.14 MiB. Those counters overlap. Do not add them together.

This is a stability measurement. The observed GPU p95 exceeds the proposed 11 ms budget. The 1.57% long-gap share is a useful warning. It cannot be used as a fixed-slot miss rate. The test does not identify repeated poses or include the retry screen in the intervals. The [phone acceptance test](../12-Development-plan.md) remains outstanding.

### Leaf shader comparison

**Keep the single colour pipeline.** Test B used a function constant to separate opaque wood and paws from leaves that discard transparent pixels. Six identical camera poses at 1,206 × 2,622 showed small but nonzero changes. Between 4,127 and 8,879 pixels per pose differed by more than 4 of 255 in at least one channel. Much of the change lay in the middle third of the image.

Each timed block covered two climbs. Order was A, B, B, A at 60 Hz and B, A, A, B at 120 Hz. The original A and the experimental B both had 11 long gaps in four climbs at 60 Hz. At 120 Hz A had 30 and B had 54. All runs reported nominal thermal state. No consistent GPU improvement justified the extra pipeline. The experiment is outside the playable build. [Per-block results](../Captures/Measurements/Leaf-comparison) · [Measurement hashes](../Captures/measurement-hashes.sha256).
