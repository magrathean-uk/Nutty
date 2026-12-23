#!/bin/bash
# Compare against all three archived eight-kilopixel fields, one strip at a time.
set -euo pipefail
here=$(cd "$(dirname "$0")" && pwd)
fields=$(cd "${1:?Supply the full directory from AIRR 03, containing masters and return}" && pwd)
work=$(mktemp -d "${TMPDIR:-/tmp}/nutty-visibility.XXXXXXXX")
trap 'rm -rf "$work"' EXIT
compiler=${CXX:-c++}
for program in Visibility Motion; do
    "$compiler" -std=c++23 -Wall -Wextra -O3 "$here/$program.cpp" -o "$work/$program"
done
cd "$fields"
for dep in 27 36 45; do
    stem="first-fork-$dep"
    master="masters/$stem.h16s"
    python3 -IB - "$master" "$here/../../AIRR-03/Results-9892536/masters.sha256" <<'PY'
from pathlib import Path
import hashlib
import sys
sums = dict(reversed(line.split('  ',1)) for line in Path(sys.argv[2]).read_text().splitlines())
with open(sys.argv[1],'rb') as f:
    if hashlib.file_digest(f,'sha256').hexdigest() != sums['full/'+sys.argv[1]]:
        raise SystemExit('The full horizon field has changed.')
PY
    "$work/Visibility" "$master" "return/$stem.h8s" > "$work/test.csv" 2> "$work/totals"
    head -1 "$work/totals" | sed 's/ *$//' | cmp - <(grep "^$stem " return/checks.txt | cut -d' ' -f2-)
    cmp "$work/test.csv" "$here/../Results/shadow-$dep.csv"
    printf 'Matched %s.\n' "$stem"
done
"$work/Motion" masters/first-fork-36.h16s > "$work/motion.csv"
cmp "$work/motion.csv" "$here/../Results/motion.csv"
echo 'All moving footprint trials matched.'
