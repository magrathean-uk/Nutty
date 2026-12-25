#!/bin/bash
# Makes the clips of the robin, the bee, the pine, the snow and the dawn from the recordings of
# Joseph Sardin (bigsoundbank.com, CC0). Give the folder with the masters if it is elsewhere.
#   Tools/animals.sh [folder] [output folder]
set -euo pipefail
cd "$(dirname "$0")/.."
src=${1:-/Users/bolyki/dev/source/Nutty/Assets/Sound}
o=${2:-Assets}
p=$(mktemp -d "${TMPDIR:-/tmp}/nutty.XXXXXXXX")
trap 'rm -rf "$p"' EXIT
ff() { ffmpeg -nostdin -y -loglevel error "$@"; }
raw=(-ar 48000 -c:a pcm_s16le)
xcrun swiftc -O -swift-version 6 -parse-as-library Tools/Animals.swift -o "$p/cut"

# The robin sings above 1.6 kHz. What lies under it is the place of the recording, not the bird.
songs=()
for n in 1667 1668 1669 1670 1671 1672 1673; do
  ff -i "$src/Animals/$n.wav" -af 'highpass=f=1500,highpass=f=1500,agate=threshold=0.004:ratio=2:range=0.1:attack=5:release=180,volume=-1dB' -ac 1 -ar 48000 -c:a pcm_f32le "$p/$n.wav"
  songs+=("$p/$n.wav")
done
"$p/cut" songs "$o/robin.wav" "${songs[@]}"

# Two bees at the flowers, one after the other, from the stretches without another bird. The low
# rumble of the wind goes, and so does the hiss above the wings. Both joins are folded over.
bee='highpass=f=130,highpass=f=130,lowpass=f=4200,lowpass=f=6000,acompressor=threshold=-34dB:ratio=3:attack=30:release=300'
ff -ss 1.9 -t 5.5 -i "$src/Animals/1000.wav" -ss 2.4 -t 6 -i "$src/Animals/1001.wav" -filter_complex \
  "[0:a]$bee,loudnorm=I=-20:LRA=5:TP=-3,aresample=48000,asplit=2[h][m];[1:a]$bee,loudnorm=I=-20:LRA=5:TP=-3,aresample=48000[b];
   [h]atrim=duration=1,asetpts=PTS-STARTPTS[head];[m]atrim=start=1,asetpts=PTS-STARTPTS[body];
   [body][b]acrossfade=d=1:c1=qsin:c2=qsin[j];[j][head]acrossfade=d=1:c1=qsin:c2=qsin" -ac 1 "${raw[@]}" "$o/bee.wav"

# Wind in a pine: two stretches of one storm, one for each ear, held level so that the mix alone
# makes the gusts. Its roar belongs to the trunk and the microphone. The hiss is the needles.
pine='highpass=f=700,highpass=f=500,equalizer=f=3200:t=o:w=2:g=5,lowpass=f=9000,acompressor=threshold=-50dB:ratio=12:attack=120:release=900:knee=6,volume=16dB'
ff -ss 37 -t 18 -i "$src/Animals/0146.wav" -ss 57.5 -t 18 -i "$src/Animals/0146.wav" -filter_complex \
  "[0:a]$pine,aresample=48000[l];[1:a]$pine,aresample=48000[r];[l][r]join=inputs=2:channel_layout=stereo,asplit=2[h][m];
   [h]atrim=duration=2,asetpts=PTS-STARTPTS[head];[m]atrim=start=2,asetpts=PTS-STARTPTS[body];
   [body][head]acrossfade=d=2:c1=qsin:c2=qsin,volume=6dB,alimiter=limit=0.8:level=0" "${raw[@]}" "$o/needles.wav"

# The chorus at its fullest, a minute of it. Only the birds: the wood under them is the forest bed's own.
ff -ss 38 -t 64.4 -i "$src/2749.wav" -filter_complex \
  "[0:a]highpass=f=1500,highpass=f=1500,highpass=f=1500,lowpass=f=8000,acompressor=threshold=-46dB:ratio=5:attack=4:release=220:knee=6,volume=14dB,asplit=2[h][m];
   [h]atrim=duration=2,asetpts=PTS-STARTPTS[head];[m]atrim=start=2,asetpts=PTS-STARTPTS[body];
   [body][head]acrossfade=d=2:c1=qsin:c2=qsin,alimiter=limit=0.8:level=0" "${raw[@]}" "$p/dawn.wav"
# Two thirds of all the sound on disk otherwise. It is unpacked once while loading, and its ends still meet.
afconvert -f m4af -d aac -b 256000 -q 127 -s 0 "$p/dawn.wav" "$o/dawn.m4a"

# Steps in snow, higher than a boot's, since a paw breaks smaller pieces.
small='highpass=f=260,highpass=f=260,asetrate=48000*1.25,aresample=48000'
for n in 2890 0208 3363; do ff -i "$src/Animals/$n.wav" -af "aresample=48000,$small" -ac 1 -ar 48000 -c:a pcm_f32le "$p/$n.wav"; done
"$p/cut" snow "$p/2890.wav" "$p/0208.wav" "$p/3363.wav" "$o/snow.wav"
ls -l "$o"/{robin,bee,needles,snow}.wav "$o/dawn.m4a"
