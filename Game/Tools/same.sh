#!/bin/bash
# same.sh BEFORE AFTER [OUT] : are the pictures of two folders the same to the eye? For each pair the largest difference
# of the mean of a patch of 32 x 32 pixels, of 255, how many of the patches differ by more than 2, and how much fine
# detail is left, 1 for all of it. With OUT the difference is written there, stretched ten times. Four pairs go at once.
set -euo pipefail
export was=$1 now=$2 out=${3:-}
[[ -z $out ]] || mkdir -p "$out"
one() {
  local n=$1
  # -scale takes the plain mean over each patch. What a small blur takes away is the fine detail.
  magick "$was/$n" -alpha off -write mpr:a +delete "$now/$n" -alpha off -write mpr:b +delete \
    \( \( mpr:a -scale 3.125% \) \( mpr:b -scale 3.125% \) -compose difference -composite -separate -evaluate-sequence max \
       -format '%[fx:255*maxima] ' -write info: -threshold 0.7843% -format '%[fx:mean*w*h] ' -write info: +delete \) \
    \( mpr:a -colorspace Gray \( +clone -blur 0x1 \) -compose difference -composite -format '%[fx:1e4*mean] ' -write info: +delete \) \
    \( mpr:b -colorspace Gray \( +clone -blur 0x1 \) -compose difference -composite -format '%[fx:1e4*mean]' -write info: +delete \) null: |
    awk -v n="$n" '{f=$4/$3; printf "%-14s patch %.2f  patches over 2: %d  detail %.3f%s\n",n,$1,$2,f,($1>2||f<.97)?"  <-- not the same":""}'
  [[ -z $out ]] || magick "$was/$n" "$now/$n" -alpha off -compose difference -composite -evaluate multiply 10 "$out/$n"
}
export -f one
ls "$was" | grep '\.png$' | while read -r n; do [[ -f $now/$n ]] && echo "$n"; done | xargs -P 4 -I{} bash -c 'one {}' | sort -V
