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
module load gcc-native/12.3 cuda/12.6
set -u
root=$PWD
run="$root/results-$SLURM_JOB_ID"
mkdir -m 700 "$run"
cd "$run"
export OMP_NUM_THREADS=8
export LC_ALL=C
nvcc -std=c++17 -O3 -arch=sm_90 --fmad=false -ccbin "$(command -v g++)" \
    -Xcompiler=-fopenmp,-ffp-contract=off "$root/jobs/bake.cu" -o bake -lpng -lz
if [[ $family == branch ]]; then
    g++ -std=c++17 -ffp-contract=off -O3 -fopenmp "$root/jobs/junction.cc" -o junction -lpng -lz
fi
{
    printf '%s\n' 'Nutty woodland study 04' "$family" "$mode"
    sha256sum < "$root/SHA256SUMS"
    nvcc --version
    g++ -dumpfullversion
    python3 --version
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
    python3 -IB "$root/jobs/verify.py" "$dst" "$family" "--$label"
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
xargs -d '\n' sha256sum < return.list > review.sha256
tar -czf review.tar.gz review.sha256 -T return.list
tar -tzf review.tar.gz >/dev/null
sha256sum review.tar.gz > review.tar.gz.sha256
sha256sum --check review.tar.gz.sha256
printf 'Finished and verified %s %s\n' "$family" "$mode"
