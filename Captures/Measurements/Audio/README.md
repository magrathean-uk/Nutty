# What the sound engine actually played

**A reused player made the first claw strikes too loud.** Changing an AVAudioPlayerNode volume and immediately scheduling a new contact let the old level affect the attack. At `b305653` the mixer scales each strike on its private queue before scheduling. It leaves the source recordings alone. No game code runs on the audio render thread.

[Sound engine](../../../Game/Sources/WoodlandAudio.swift) · [Recording and fallback checks](../../../Game/Tests/SoundChecks.swift) · [AVAudioEngine test](../../../Game/Tests/GraphChecks.swift)

## A controlled comparison

Both versions used the same 48 kHz stereo engine, cues and steering. The comparison switched only the per-player gain code. Each repeat tested a successful climb, a scrape and recovery, and a direct hit. Each route ran once with the bundled assets and once with synthesised substitutes. That gives 398 attacks per repeat. Independent phase-aligned PCM reconstruction checks the level of each sound after allowing for player scheduling.

| Engine path | Cue windows with signal | Attack estimates outside 0.66–1.34 of requested level | Largest estimate | Worst aligned residual |
| --- | ---: | ---: | ---: | ---: |
| Volume changed on the player | 1,592 of 1,592 | 120 | 4.12× | −1.86 dB |
| Per-contact gain before scheduling | 1,592 of 1,592 | 0 | 1.11× | −144.5 dB |
| New gain, [paced trial](paced.txt) | 398 of 398 | 0 | 1.13× | −144.6 dB |

Earlier gain trials [1](stock-1.txt), [2](stock-2.txt), [3](stock-3.txt), [4](stock-4.txt). Corrected gain trials [1](gain-1.txt), [2](gain-2.txt), [3](gain-3.txt), [4](gain-4.txt). All four earlier runs failed twelve assertions. Each corrected run and the paced trial passed 25,461 checks. Other attacks can overlap the correlation window, so the attack estimate alone is imprecise. The residual compares reconstructed contacts plus an independently rendered bed against the two-channel engine output.

**Timing limits.** These are manual offline renders. In the paced trial the driver advanced in chunks of up to 240 samples and aligned the largest measured attack offset to 240 samples, or 5 ms. The driver itself woke up to 6.27 ms late. The accelerated trials let the offline engine run ahead of its asynchronous queues and reached 640 samples with the corrected gain. The allowed offset is 480 samples paced or 960 accelerated. None of this measures a phone speaker, Bluetooth, haptic sync or the full delay from a real movement to sound.

## What changes on a pass

The position and speed of the squirrel control the high-frequency part of the air sound. At 1.5 m/s the test passed a bough centred at 6 m. The difference between ears peaked at 3.52 dB just 3 cm above the branch and faded back to centre. Reversing the path reversed the pan. Two equally close boughs balanced. The underlying woodland and low air stayed in place.

The normal bank includes ten takes per paw in three degrees of moss cover. It avoids the last five takes per paw. The scripted clean line in this run landed on strong moss twice in 86 contacts. An impact uses the actual side of the bough and the amount of velocity lost. The impact sound is a proxy. The tree stays intact. Daylight, weather and season are fixed for this build. [Source inventory](../../../13-Asset-register.md) · [Further recording plan](../../../08-Woodland-sound.md).

The paced graph is now the default in [Game](../../../Game). Run `Tools/test.sh` on a Mac. The [current checks](../Glide/README.md) also document a failed accelerated fallback grip and the repeat at wall-clock speed. Use `AUDIO_PROOF_PACED=0 Tools/test.sh` to exercise that stress case. The full suite also exercises the Metal renderer and steering.

## Restart continuity

The woodland bed and both air loops restart at a sample offset derived from system uptime, so another attempt no longer repeats the same opening. The engine queues the remainder of the current loop from the existing buffer, then the complete loop. The data stays alive until playback releases the last slice.

Three starting offsets crossed the wrap points of the stereo loops in the [graph test](../../../Game/Tests/GraphChecks.swift). Across 10,950,144 channel values the maximum absolute difference from direct indexing was 0.0000000596. Both the [optimised run](loops.txt) and the [Address Sanitizer run](loops-sanitised.txt) passed 25,508 checks. This tests buffer ownership, offsets and digital continuity. It cannot measure the acoustics of a phone or Bluetooth delay.
