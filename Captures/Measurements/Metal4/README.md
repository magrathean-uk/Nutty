# Metal 4 and spatial scaling on the practice oak

**Keep the native image.** On 23 December 2026 the two native renderers produced identical RGB at all six comparison points on an M3 Pro. Their median GPU times differed by 0.012 ms. MetalFX Spatial took 41% more GPU time than native Metal 4 at the median in the matched comparison. There is no clear speed or detail gain from scaling this scene on this Mac.

The test used macOS 27.3, Xcode 27.3 (27C47), Swift 6.4.4, a 1,206 × 2,622 output, single-sample colour and a 1,536² shadow map. The current app uses the same course, meshes and 17 game resources as the earlier wind build. The simulator checks the interface. These measurements do not establish iPhone or Apple TV performance.

## Compare the same instant

Open either image at full size to inspect the bark edges, fur and leaves at simulation tick 268. Both are original sRGB readbacks from the game renderer. The original Metal queue produced the same PNG bytes as native Metal 4.

| [Native Metal 4](metal4.png) | [MetalFX Spatial](metalfx.png) |
| --- | --- |
| ![The native view of the first branch](metal4.png) | ![The same pose reconstructed from a smaller colour image](metalfx.png) |

The [six readbacks](differences.csv) cover ticks 0, 268, 510, 880, 1160 and 1420. The native comparison found zero changed pixels across 18,972,792 pixel pairs. Spatial scaling changed 18,532,251 pixels. Its mean absolute RGB difference was 6.49 on a 0–255 scale. The absolute average signed shift stayed below 0.24 per view. These numbers measure difference. They cannot judge preference or motion stability.

## Matched rendering cost

The [graphics check](../../../Game/Tests/GraphicsChecks.swift) samples every fifth tick of the same 1,500-step climb. It rotates through all six submission orders, with one command in flight during the timed section. CPU submit time ends before the wait for GPU feedback. The [900 raw timings](timings.csv) exclude warm-up, texture readback and PNG encoding. The median uses the two centre samples and p95 uses the nearest rank.

| Path | Scene size | CPU median / p95 in ms | GPU median / p95 in ms |
| --- | --- | --- | --- |
| Original Metal and deployment library | 1,206 × 2,622 | 0.0468 / 0.0784 | 1.2724 / 2.2814 |
| Metal 4 and MSL 4.1 | 1,206 × 2,622 | 0.0433 / 0.0860 | 1.2600 / 2.3969 |
| Metal 4 with MetalFX Spatial | 1,025 × 2,229 | 0.0629 / 0.1120 | 1.7777 / 2.9796 |

Spatial scaling draws at 85% of each output dimension before rounding. It saves about 28% of scene pixels. The shadow pass stays full size. The scaler and final display pass add work. A single-command benchmark excludes the display, interface, live audio and simultaneous draws. Its reciprocal is not a playable frame rate.

The separate overlap test queues eight poses per path through a size change and back. It checks all results against serial references, including backed and memoryless depth. A tiny surface also exercises a native fallback before scaling resumes. The timing policy rejects late feedback from another rate and invalid GPU timestamps. Metal API Validation was enabled in a separate untimed check.

## Check the packaged graphics

An export of the staged Game directory regenerated the Xcode project without a difference. The unsigned arm64 Release builds for macOS, iOS, tvOS and both mobile platform simulators included both shader libraries. All 17 game resources in each build matched their inputs byte for byte.

The [97-pose check](package.csv) compared the Mac Release bundle against the standalone renderer using each shader library separately. It covered the sky, complete scenes, clean passes, scrapes and impacts. Both reports were identical. Each comparison found zero changed pixels across 306,726,804 pairs. This check uses the original command queue for both shader libraries. The six readbacks above compare the command queues themselves.

## Visible test window

Each pair of climbs used a fresh process with the real simulation, scripted steering, muted mixer and no SwiftUI overlay. The window server scaled the drawable into a smaller non-activating window. The first six climbs ran in spatial, native Metal 4 and original Metal order. The next six reversed that order. All reached 18 m. The [climb table](climbs.csv) gives the order, thermal state, memory and missing counts. The [frame table](live-frames.csv.gz) stores presentation seconds relative to the first confirmed stamp of each climb.

| Path | Mean fps | GPU median / p95 in ms | Gaps over 20 ms | Unconfirmed presentations | End-of-climb Metal allocation in MiB |
| --- | ---: | --- | --- | ---: | --- |
| Original Metal | 59.94 | 1.93 / 4.22 | 103 of 2,995 | 5 | 162.41 |
| Metal 4 | 58.85 | 1.51 / 4.32 | 12 of 2,973 | 17 | 126.41–162.41 |
| MetalFX Spatial | 59.98 | 1.74 / 2.68 | 59 of 2,996 | 4 | 127.75–196.30 |

All 9,002 submissions had GPU timings. Each rate divides the total number of consecutive confirmed intervals by their total duration within climbs. The first Metal 4 climb measured 56.01 fps, including gaps of 750 and 150 ms. Five timestamps were missing inside the first gap. The longest recorded GPU duration in that interval was 2.13 ms. This trace cannot separate app scheduling, window composition and other display delays. The run remains in the table. Test order and GPU clock variation are reasons to prefer the interleaved comparison for rendering cost.

The renderer shares one shadow map per queue. It keeps three independently reusable sets of CPU-written data until the GPU acknowledges each submission. Metal 4 uses explicit [device memory visibility](https://developer.apple.com/documentation/metal/mtl4visibilityoptions/device) between shadow writes and samples. The scaled path keeps old surfaces alive during a resize. Memory figures above are snapshots from the Metal device. They exclude some process memory and cannot establish a peak.

## Sustained offscreen rendering

The [pacing test](../../../Game/Tests/ForestChecks.swift) loaded the Mac Release assets and shaders from [this build](https://github.com/magrathean-uk/Nutty/commit/fffb6ddd724cc13a6347f52ae2d5d053a411d3e7). It ran Metal 4 first and original Metal second. Each process warmed up for 300 draws. It then scheduled one native draw every 16.67 ms for 20 minutes. Each draw waited for GPU feedback before the next could start. The simulation advanced at 120 Hz through clean climbs, scrapes, impacts and retries. The [independent verifier](../../../Game/Tools/verify-forest.py) recomputes the route, physics tick, clock order and deadlines from the saved timestamps.

An expired slot was skipped. A submitted frame counted as late if the GPU finished after the next deadline. These counts measure the rendering workload. A display link, the compositor, SwiftUI, input and audio are absent. The live renderer can also have multiple submissions in flight. This test cannot establish sustained on-screen fps.

| Path and raw trace | GPU median / p95 in ms | Scheduled start to GPU end p95 in ms | Skipped | Finished late | Late or skipped out of 72,000 | Worst rolling minute |
| --- | ---: | ---: | ---: | ---: | ---: | ---: |
| [Metal 4](offscreen/metal4.txt) · [CSV](offscreen/metal4.csv.gz) | 2.3983 / 5.1524 | 9.8032 | 66 | 24 | 90 | 74 |
| [Original Metal](offscreen/classic.txt) · [CSV](offscreen/classic.csv.gz) | 2.6704 / 5.6335 | 9.8408 | 0 | 2 | 2 | 1 |

Original Metal delivered more consistently in this pair of runs. Metal 4 met 99.875% of deadlines and original Metal met 99.997%. Both recorded nominal thermal state throughout. GPU p95 in the first and last five minutes was 5.24 and 5.07 ms for Metal 4, then 4.92 and 6.47 ms for original Metal.

Metal 4 lost 74 slots in minute 12, including ten consecutive slots. Only two GPU durations in the entire run exceeded 16.67 ms. At slot 40,023 the GPU ran for 2.08 ms, then another 117.54 ms elapsed before the CPU recorded completion. Six slots expired in that gap. This trace includes scheduling and the wait for feedback. One run per path in a fixed order cannot identify the cause of the interruption or establish which queue performs better on a phone.

## Full app

The Release app ran in a non-activating Mac window on a 120 Hz display. The full scene, SwiftUI overlay, physics, contacts, retries and sound engine ran together with the output mixer muted. Each sequence alternates a clean climb, a scrape and recovery, a direct impact and another clean climb. Each audit requests 60 Hz with a 1,206 × 2,622 drawable.

The separate [52-second MetalFX check](spatial-smoke/summary.txt) used MTKView instead of the Mac display link. All 3,161 submissions used spatial scaling. Every height matched [the independent replay](spatial-smoke/delivery.txt). Nine of 3,120 scheduled slots were missed, including one adjacent pair. GPU p95 reached 13.36 ms. Its short duration and different scheduling prevent a direct comparison with the sustained trials.

The 20-minute full app attempt with native Metal 4 lost its window partway through. The launcher timed out with an incomplete marker and no frame file. It supplies no timing result. The recorder now stays alive until it can save an interruption report while the process is still running. The [regression check](../../../Game/Tests/CaptureChecks.swift) releases the owner before startup, advances the watchdog and checks both the invalid report and the saved trace. A complete 20-minute display test is still needed.

## Interface and controls

![The iPhone simulator at the start, during a retry and after hitting a branch](simulator.png)

The [UI test](../../../Game/UITests/ClimbUI.swift) ran on an iPhone 17 Pro simulator with iOS 27.2. It tapped near the top left of the Pause button, inside the 44-point target and outside the painted circle. It held the pause, resumed, hit the first branch, retried and checked that inactive buttons disappeared. The three screenshots show the start, the new attempt and the impact. The simulator displayed controller instructions. A physical tilt test remains open.

The Mac panel test replayed the 328-step collision and both 1,500-step wins using drag and simulated tilt. A separate 715 × 1,081 window used two colour samples and the original Metal queue. The keyboard test paused, resumed and reached 18 m.

## Reproduce

Run the following from the [Game directory](../../../Game) on a supported Apple silicon Mac with macOS 27 and Xcode 27.3. Use a fresh output folder. Keep the display visible during the window tests and avoid competing GPU workloads.

```sh
out=$(mktemp -d)
export FRAME_WIDTH=1206 FRAME_HEIGHT=2622
GRAPHICS_FRAMES=300 Tools/graphics-check.sh "$out/poses"
cmp "$out/poses/classic.png" "$out/poses/metal4.png"
export CLIMBS=2 NUTTY_AUDIT_MUTE=1
for run in 1-metalfx 1-metal4 1-classic 2-classic 2-metal4 2-metalfx
do
    export NUTTY_METAL=4 NUTTY_METALFX=0
    case "$run" in
        *-classic) export NUTTY_METAL=legacy ;;
        *-metalfx) export NUTTY_METALFX=1 ;;
    esac
    FRAME_CSV="$out/$run" Tools/window.sh >"$out/$run.log" 2>&1 || exit 1
    python3 -B Tools/timing.py "$out/$run.log" "$out/$run" 2 "$out/$run-report" || exit 1
done
```

For the offscreen comparison, supply a freshly built Mac app. Use separate folders for the two paths. The verifier accepts the original CSV or a gzip copy.

```sh
out=$(mktemp -d)
export FOREST_PACKAGE=/path/to/current/Nutty.app
export FOREST_SECONDS=1200 FOREST_RATE=60 FRAME_WIDTH=1206 FRAME_HEIGHT=2622
export NUTTY_METALFX=0
for renderer in 4 legacy
do
    NUTTY_METAL="$renderer" Tools/inspect.sh "$out/$renderer" --forest || exit 1
    python3 -B Tools/verify-forest.py "$out/$renderer/pace.csv" --hz 60 --seconds 1200 || exit 1
done
```

Run `Tools/check-mixed.sh ../Captures/Measurements/Metal4/spatial-smoke` to replay the short app check. To reproduce the workload, set `NUTTY_LINK_TRIAL=0`, `NUTTY_METAL=4`, `NUTTY_METALFX=1`, `AUDIT_SCENARIO=mixed` and `AUDIT_PIXELS=1206x2622`. Pass 52 seconds and 60 Hz to the Mac launcher in the [build guide](../../../Game/Gameplay.md#measure-the-whole-app).

Test native and spatial rendering separately on a phone before enabling adaptive scaling. MetalFX Temporal, frame generation and a 90 Hz mode remain outside this comparison.
