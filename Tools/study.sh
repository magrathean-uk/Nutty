#!/bin/bash
# Called only inside Tools/inspect.sh with its temporary compiled app.
set -euo pipefail
root="$1"
out="$2"
[[ "$root" == "$TMPDIR"*"/Inspect.app/Contents" ]]
w=${FRAME_WIDTH:-1152}
h=${FRAME_HEIGHT:-2048}
k=${REFERENCE_FACTOR:-4}
export SAMPLE_COUNT=${SAMPLE_COUNT:-6}
lib=$(brew --prefix libpng)
clang++ -O3 -std=c++17 -I"$lib/include" -L"$lib/lib" Tests/ImageChecks.cpp -lpng -o "$root/check"
clang++ -O2 -std=c++17 Tools/first-mip.cpp -o "$root/strip"
function sample_variant {
  mkdir "$out/$1"
  FRAME_WIDTH=$2 FRAME_HEIGHT=$3 NUTTY_SAMPLES=$4 "$root/MacOS/Inspect" "$out/$1" > "$out/$1/samples.txt"
  grep -q "^Colour samples $4$" "$out/$1/samples.txt"
  echo "$1 complete"
}
sample_variant ref $((w*k)) $((h*k)) 1
sample_variant bark4k "$w" "$h" 1
sample_variant aa2 "$w" "$h" 2
sample_variant aa4 "$w" "$h" 4
"$root/strip" "$root/Resources/Detail.ktx" "$root/smaller.ktx"
mv "$root/smaller.ktx" "$root/Resources/Detail.ktx"
sample_variant bark2k "$w" "$h" 1
echo pose,variant,area,channels,mae,rms,p95,p99 > "$out/errors.csv"
for ((i=0;i<SAMPLE_COUNT;++i));do
  "$root/check" "$out/ref/pose-$i.png" "$i" "$out"/{bark4k,bark2k,aa2,aa4}/pose-"$i".png >> "$out/errors.csv"
done
echo "Tested $SAMPLE_COUNT poses at $w by $h against a ${k}x reference"
