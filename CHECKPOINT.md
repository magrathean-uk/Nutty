# First climb checkpoint

**22 December 2026, 22:02 GMT.** Work is active. The lead is integrating the build and local Mac package. Read this before further changes. One writer at a time. The local Git root is `Game/`. Design chapters in its parent describe the full vision.

## Verified so far

- An original one-oak sprint, MetalKit on iOS, macOS and tvOS. Four primary obstacles and eight visible alternatives around the back, with free wrapping and no idle drift. Paws use real triangle geometry and guard hairs. Crown, shadows and leaf motion are dynamic. The scan-based surface covers the whole course.
- Nine 8K section sets from the second AIRR experiment were reassembled and checked against the remote pixel hashes. See the [material study](../Materials/Climb-8K/README.md). Keep production rights separate from permission to prototype.
- In the final course snapshot, `Tests/RunChecks.swift` passed 1,039 checks. The clean trace completed 18 m in 12.5 seconds, including all 81 tested variations in timing and strength. Neutral hit at 3.36 m. No constant input out of 4,001 succeeded. Thirteen tightly timed single turns out of 105,000 did. These are sampled results. The course permits a skilled back route.
- `Tests/TiltChecks.swift` passed synthetic readings at 30, 60, 100 and 120 Hz. The Release simulator UI test actually launched, started, paused, resumed, hit the first branch and retried. After moving audio session work to a separate queue, the two main-thread activation warnings were absent on rerun.
- Release builds succeeded for Apple silicon Mac, generic iPhone and Apple TV devices. The device builds were unsigned. The iPhone 17 Pro simulator ran iOS 27.2. No physical device gameplay, thermal test or human tilt evaluation yet. The 8K stills in [Captures](../Captures) came directly from the offscreen Metal passes without HUD. They say nothing about 60 or 120 fps on a phone.

## Recheck after changes

Use `Tools/test.sh` for simulation and sensor checks. Run `Tools/inspect.sh <folder>` from Game on a Mac with Metal for six angles. Inspect the pose fixed at 3.02 m, four contact heights, both sides and the seam. Run the Nutty scheme UI tests on a dedicated simulator. Refresh the local Mac package after a verified change. Keep the app independent of the source archive and remote compute.

## Remaining priorities

1. Test movement in action. Record a short real Metal replay through the four openings. The current forelegs are rigid, and their contacts can slide. Anchor each stance to the actual bark, keep the turn readable, remove shimmer at normal speed and test the reverse side. Do not use a pre-rendered background to fake a live oak.
2. Check the collision proxy against the visible collar on grazing entries. Evaluate the centre opening and the route around the back. Tune the branch and its contact volume together. Preserve free steering and fixed simulation.
3. Log presentation intervals and GPU times separately. Check Mac frame pacing in a running window and benchmark repeatable climbs. Keep evidence labelled by device. Defer phone claims until measured on a physical iPhone. Qualify a physical Apple TV separately.
4. Prioritise play, real-time visual quality and contact audio. Hold story, extra gameplay modes, seasons and wildlife until the single-oak proof is convincing. Keep changes local. No publication or signing-account changes.
