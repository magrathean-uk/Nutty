#!/bin/bash
#SBATCH --job-name=nutty-woodland
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --gpus=1
#SBATCH --cpus-per-task=8
#SBATCH --time=00:55:00
#SBATCH --partition=workq
#SBATCH --output=woodland-%j.log
set -eo pipefail
umask 077
family=${1:-}
mode=${2:---smoke}
case "$family" in
    fur) first=7; count=48 ;;
    branch) first=22; count=72 ;;
    leaf) first=5; count=12 ;;
    *) echo 'Specify fur, branch or leaf.' >&2; exit 2 ;;
esac
if [[ $# -gt 2 || ( $mode != --smoke && $mode != --full ) ]]; then
    echo 'Choose --smoke or --full.' >&2; exit 2
fi
cd "${SLURM_SUBMIT_DIR:?Submit with sbatch from the bundle directory}"
: "${SLURM_JOB_ID:?Missing job number}"
[[ $SLURM_JOB_ID =~ ^[0-9]+$ ]]
sha256sum --check SHA256SUMS
fail() { printf '%s\n' "$*" >&2; exit 2; }
at_least() { printf '%s\n' "$1" "$2" | sort -C -V; }
cuda_min=${NUTTY_CUDA_MIN:-13.5.79}
gcc_min=${NUTTY_GCC_MIN:-16.2}
[[ $cuda_min =~ ^[0-9]+(\.[0-9]+)*$ && $gcc_min =~ ^[0-9]+(\.[0-9]+)*$ ]] \
    || fail 'NUTTY_CUDA_MIN and NUTTY_GCC_MIN must be version numbers, such as 13.5.79 or 16.2.'
# Resolve every tool after the site modules have modified PATH.
if [[ -n ${NUTTY_MODULES:-} ]]; then
    read -r -a modules <<< "$NUTTY_MODULES"
    module load "${modules[@]}" \
        || fail "Cannot load NUTTY_MODULES='$NUTTY_MODULES'. Check the names with 'module avail'."
fi
nvcc=$(command -v "${NUTTY_NVCC:-nvcc}") \
    || fail 'Cannot find nvcc. Set NUTTY_MODULES or NUTTY_NVCC, or prepare PATH before sbatch.'
cxx=$(command -v "${NUTTY_CXX:-g++}") \
    || fail 'Cannot find the host compiler. Set NUTTY_MODULES or NUTTY_CXX, or prepare PATH before sbatch.'
cuda_version=$("$nvcc" --version | sed -n 's/.* V\([0-9][0-9.]*\).*/\1/p') \
    || fail "Cannot run $nvcc --version."
[[ $cuda_version =~ ^[0-9]+(\.[0-9]+)+$ ]] || fail "Cannot read the NVCC version from $nvcc --version."
at_least "$cuda_min" "$cuda_version" \
    || fail "NVCC $cuda_version at $nvcc is older than $cuda_min. Load a newer module, or set NUTTY_CUDA_MIN to a release that supports C++23 here."
gcc_version=$("$cxx" -dumpfullversion) || fail "$cxx is not a GCC C++ compiler. Set NUTTY_CXX."
[[ $gcc_version =~ ^[0-9]+(\.[0-9]+)+$ ]] || fail "Cannot read the GCC version from $cxx."
at_least "$gcc_min" "$gcc_version" \
    || fail "GCC $gcc_version at $cxx is older than $gcc_min. Load a newer module, or set NUTTY_GCC_MIN to a supported release."
py=$(command -v "${NUTTY_PYTHON:-python3}") \
    || fail 'Cannot find Python. Set NUTTY_PYTHON to an interpreter, or load one with NUTTY_MODULES.'
py_min=${NUTTY_PYTHON_MIN:-3.15.3}
[[ $py_min =~ ^[0-9]+(\.[0-9]+)*$ ]] && at_least 3.11 "$py_min" \
    || fail 'NUTTY_PYTHON_MIN must be a version number no lower than 3.11.'
py_version=$("$py" -I -c 'import sys; print("%d.%d.%d" % sys.version_info[:3])') \
    || fail "Cannot run Python at $py."
at_least "$py_min" "$py_version" \
    || fail "Python $py_version at $py is older than $py_min. Set NUTTY_PYTHON to a 3.15.3 environment, or set NUTTY_PYTHON_MIN to a supported release."
set -u
root=$PWD
run="$root/results-$SLURM_JOB_ID"
mkdir -m 700 "$run"
cd "$run"
export OMP_NUM_THREADS=8
export LC_ALL=C
"$nvcc" -std=c++23 -O3 -arch=sm_90 --fmad=false -ccbin "$cxx" \
    -Xcompiler=-fopenmp,-ffp-contract=off "$root/jobs/bake.cu" -o bake -lpng -lz
if [[ $family == branch ]]; then
    "$cxx" -std=c++23 -ffp-contract=off -O3 -fopenmp "$root/jobs/junction.cc" -o junction -lpng -lz
fi
{
    printf '%s\n' 'Nutty woodland study 04' "$family" "$mode"
    sha256sum < "$root/SHA256SUMS"
    printf 'nvcc %s\nhost %s\nlanguage C++23\n' "${nvcc##*/}" "${cxx##*/}"
    "$nvcc" --version
    "$cxx" --version
    printf 'NUTTY_MODULES=%s\n' "${NUTTY_MODULES:-}"
    (set +u; module list) 2>&1 || echo 'Module list unavailable'
    nvidia-smi --query-gpu=name,driver_version --format=csv,noheader || echo 'GPU driver unavailable'
    printf 'python %s %s\n' "${py##*/}" "$py_version"
} > provenance.txt
test_set() {
    local label=$1 start=$2 items=$3 edge=$4
    local dst="$run/$label"
    mkdir "$dst"
    srun --nodes=1 --ntasks=1 --gpus=1 --cpus-per-task=8 \
        "$run/bake" "$family" "$start" "$items" "$edge" "$root/inputs" "$dst"
    if [[ $family == branch ]]; then
        srun --nodes=1 --ntasks=1 --gpus=1 --cpus-per-task=8 \
            "$run/junction" "$start" "$items" 18 "$dst"
    fi
    "$py" -IB "$root/jobs/verify.py" "$dst" "$family" "--$label"
}
test_set smoke "$first" 2 512 | tee tests.txt
if [[ $mode == --full ]]; then
    test_set full 0 "$count" 8192 | tee -a tests.txt
    find full -type f -print0 | sort -z | xargs -0 sha256sum > masters.sha256
    sha256sum --quiet --check masters.sha256
fi
cp "$root/SHA256SUMS" input.sha256
{
    find smoke -type f
    printf '%s\n' tests.txt provenance.txt input.sha256
    if [[ $mode == --full ]]; then
        echo masters.sha256
        find full -type f \( -name inspect.png -o -name '*.csv' \)
    fi
} | sort > return.list
while IFS= read -r file; do sha256sum "$file"; done < return.list > review.sha256
tar -czf review.tar.gz review.sha256 -T return.list
tar -tzf review.tar.gz >/dev/null
sha256sum review.tar.gz > review.tar.gz.sha256
sha256sum --check review.tar.gz.sha256
printf 'Finished and verified %s %s\n' "$family" "$mode"
