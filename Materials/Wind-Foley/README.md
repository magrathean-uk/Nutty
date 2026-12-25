# Can you hear what touched the tree?

[Original film](../../Captures/Previews/Full-climb.mp4) · [Same picture with closer wood and claws](../../Captures/Previews/Breeze-mix.mp4) · [Just the extra sounds](Layers.wav)

This is a listening test. The Mac app keeps its tested mix. The two review clips share a video stream. The full-size originals in the working archive also share a video stream. [The stream hashes match](video-stream.txt). The audio differs. Use the same listening volume for both and listen at the four forks, around 2.9, 5.6, 8.5 and 11.2 seconds.

The [new mix](Breeze-mix.wav) brings the foreground closer. It turns down the recorded woodland bed to 38% and the low and high air tracks to 66% and 58% before matching the overall level. Each approach adds a short wood creak on the side of the passing limb. Only 19 of the 86 paw placements get an extra light scratch. The harsher clicks were left out. Three groups of leaf rustles rise and fall with the wind sampled along the ascent.

The [mixing tool](../../Game/Tools/ForestFoley.swift) regenerated the [original audio](Original.wav) from the same 1,500 simulation steps. Its largest sample difference was zero. Both files contain 633,600 stereo frames at 48 kHz. Matching their mean square levels left the original at −20.0 LUFS and the new one at −20.3 LUFS. The [peak and level checks](levels.txt) cover the uncompressed files. The [cue sheet](cues.csv) names every additional source and placement. The isolated layer file precedes the final level match.

## Source takes

Sound generated these three synthetic effects on 23 December 2026. They began as listening candidates. [The asset script](../../Game/Tools/prepare-assets.sh) now cuts `claws.wav`, `leaves.wav` and `creak.wav` for the game from them. They have no field-recording provenance. Keep the matching signed data with each original for future sound edits. [Prompts](prompts.json) · [Source checksums](sources.sha256) · [Audition checksums](audition.sha256)

| Original | Seconds | What to listen for | Companion |
| --- | ---: | --- | --- |
| [Bough](Bough.wav) | 10.8 | Fibre ticks and several lengths of woody flex. Reserve the sharpest crack for real contact. | [Data](Bough.dat) |
| [Crown](Crown.wav) | 16.8 | Isolated leaf flutter and two broader swells. The edited mix uses individual portions of this take. | [Data](Crown.dat) |
| [Claws](Claws.wav) | 10.2 | The softer scuffs near 0.95, 3.71 and 6.97 seconds work better than the hard taps. | [Data](Claws.dat) |

## Rebuild the listening test

Run from the Game directory on the build Mac. The script uses a temporary local sound bank and writes the audition to a fresh folder. It leaves the app and the source takes unchanged.

```sh
work=$(mktemp -d)
mkdir "$work/out"
cp Assets/{Height,Growth}.bin Assets/*.wav "$work"
xcrun swiftc -O -swift-version 6 -j 1 -parse-as-library \
    Sources/{World,Climb,Oak,SampleRun,WoodlandAudio,RunRecord,Paws,Renderer}.swift \
    Tests/Replay.swift Tools/ForestFoley.swift -o "$work/audition"
"$work/audition" ../Materials/Wind-Foley/Original.wav ../Materials/Wind-Foley "$work/out"
```

Before choosing the mix for play, check it on an iPhone speaker. A paw placement should sound lighter than a scrape, and a creaking bough should never suggest that the player hit it.
