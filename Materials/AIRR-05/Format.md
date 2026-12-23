# First oak replay data

This packet is an input for offline rendering and simulation. It contains no scheduler command. It was extracted on an M3 Pro from Nutty’s [Swift and Metal sources](https://github.com/magrathean-uk/Nutty/tree/fffb6ddd724cc13a6347f52ae2d5d053a411d3e7/Game). The Game tree is `841cc16602a4341109f77703b933b58496f0f29b`. Run `python3 -IB verify.py` in the extracted directory. The verifier uses only the Python standard library.

## Seven paths

The simulation advances 120 times per second. Each sequence contains its starting pose, the steps below, then 48 extra samples for settling. During settling, the physics tick stays at its terminal value. Use `tick + settle_ticks` for the local picture clock. The `sample` column gives the zero-based record number in the binary arrays. Never interpolate across a path boundary.

| Path | Steps | What happened |
| --- | ---: | --- |
| clean | 1,500 | The squirrel reached 18 m cleanly. |
| graze | 1,518 | The shoulder brushed the first fork at tick 335. |
| impact | 328 | The first fork stopped the run. |
| 215-base | 1,323 | The last turn ended with an impact. |
| 215-early50 | 1,518 | Releasing 50 ms earlier allowed a scrape at tick 1,326 and recovery. |
| 4383-base | 1,518 | The last fork caused a scrape at tick 1,329 and the run continued. |
| 4383-early100 | 1,324 | Releasing 100 ms earlier caused an impact. |

The first three use fixed steering. The two pairs use synthetic gravity passed through the game’s calibration, filter and input queue. The change in each pair is the onset of release on the third turn. A delivery time can fall between two physics ticks. These samples contain no personal motion data.

## Read the files

Values use metres, radians and seconds. Y points up the tree. The front of the trunk is at positive Z. Increasing angle moves towards positive X there. Data is little-endian. Every float is IEEE 754 binary32 and every index is an unsigned 32-bit integer. Binary files have no header. For every mesh, read `.v12f` in 48-byte records and `.tri` in 12-byte records. Each triangle indexes its own vertex file starting at zero.

| File | Interpretation |
| --- | --- |
| samples.csv | The commanded steer belongs to the step ending at this row. The phase, height, unwrapped angle, stride and turn speed describe the result. Rustle is the local breeze response used for the sound study. |
| events.csv | A contact, clear or finish occurred during the named step. The audio anchor is the step boundary at 48 kHz, measured from this path’s start. A tick spans 400 samples. These are event markers. Substep excitation, mixing, device delay and audio files are separate. |
| collisions.csv | The twelve solid ovals are defined in angle and height. Their radii and angular half-widths belong to the simulation. Keep them fixed when testing decorative changes. |
| uniforms.f32 | Each sample has the fifteen float4 values described below, occupying 240 bytes. |
| claws.f32 | Each sample contains four left and four right claw tips. XYZ is the Metal vertex position in world space. W is paw lift. At zero lift, the claw is deliberately 0.25 mm inside the drawn trunk. |
| arms.f32 | Each sample has 22 left and 22 right float4 points on the arm centrelines. Probes start at the palm, 8 mm apart in the rest mesh. XYZ is the GPU result in world space. W is one. These probes do not give the orientation or full deformed skin. |
| trunk, boughs, leaves | The three meshes are in world space before wind. The trunk has 144 columns and 1,152 rows of cells, with a duplicated UV edge. The extra trunk above and below the climb is intentional. |
| left, right | The forepaws are local rest meshes, with +Y pointing towards the claws and +Z leaving the bark. Use the wrist, paw and surface equations in the [placement shader](https://github.com/magrathean-uk/Nutty/blob/fffb6ddd724cc13a6347f52ae2d5d053a411d3e7/Game/Sources/Forest.metal). Check reconstructed motion against the world-space probes. |
| boughs.wind4f, leaves.wind4f | Each rest vertex has four weights in the same order. The two pairs dot with the corresponding wind clock pairs to give two bending amplitudes. Leaf tips have a further local motion. |
| fur-005 and fur-029 | Each study supplies a root table, five groups of 1,024 six-point guide curves, a recipe and its checks. These use a generic arm with +Y towards the elbow. Fit and orient the roots on the actual arm before simulating. Their seeds differ. Hold the guides fixed for a colour-only comparison. |
| sources.csv | Each of the 63 rows gives a byte count, SHA-256 and key in the offline inventory. Eight guide files are included under their flat names. The other 55 files are optional and stay in the working archive. |

Each vertex has three float4 fields. Position W contains the material and a fractional blend or phase. Normal W is occlusion. The last four floats store UV and two auxiliary values. Forepaw material numbers 2, 3, 4 and 5 identify coat, claw, skin and guard hair. See the [mesh definition](https://github.com/magrathean-uk/Nutty/blob/fffb6ddd724cc13a6347f52ae2d5d053a411d3e7/Game/Sources/World.swift) for the other attributes.

The frame order is `eyeTime, rightX, upY, look, light, left, right, focus, feedback, grid, rootLeft, rootRight, sunX, sunY, breeze`. Eye XYZ and time W come first. For screen coordinates in [−1, 1] with Y upwards, normalise `look.xyz + x * rightX.xyz * rightX.w + y * upY.xyz * upY.w`. The projection uses 1,206 × 2,622. Each paw record has angle, height, radius and lift. The final record is the four-component breeze clock. The complete frame definition and calculation are in the [renderer](https://github.com/magrathean-uk/Nutty/blob/fffb6ddd724cc13a6347f52ae2d5d053a411d3e7/Game/Sources/Renderer.swift).

## Limits and credits

Use the data to fit a reference scene and check drift. The package omits the runtime textures, moss instances, sky, audio waveform, full deformed fur, interface and any path tracer. The first-fork relief field is a separate measured input. Its UV mapping and depth assumptions are in the [relief specification](https://github.com/magrathean-uk/Nutty/blob/main/Materials/AIRR-03/JOB.json).

Nutty made the procedural mesh and synthetic replays. The two guide sets come from the Woodland 04 research run on the University of Bristol’s Isambard-AI. The optional images use the Jolcham Oak Bark 01 scan by Charlotte Baglioni and LeafSet012 and LeafSet016 by ambientCG. See the [credits and use terms](https://github.com/magrathean-uk/Nutty/blob/main/CREDITS.md) before any reuse.
