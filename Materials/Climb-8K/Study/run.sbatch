#!/bin/bash
#SBATCH --job-name=oak-variation
#SBATCH --nodes=1
#SBATCH --ntasks=1
#SBATCH --gpus=1
#SBATCH --cpus-per-task=8
#SBATCH --time=00:12:00
#SBATCH --partition=workq
#SBATCH --output=oak-%j.log
set -eo pipefail
umask 077
cd "${SCRATCH:?SCRATCH is unset}/nutty-oak-02"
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
for file in field.cu material.hpp pbr.hpp; do
    [[ -f $file ]] || fail "Missing $file in $PWD."
done
[[ -d ../nutty-oak-01/source ]] || fail "Missing the source scan folder ../nutty-oak-01/source relative to $PWD."
[[ ! -e fields ]] || fail "fields already exists in $PWD. Use a clean workspace."
set -u
export OMP_NUM_THREADS=5
mkdir fields
{
    printf 'nvcc %s\nhost %s\nlanguage C++23\n' "${nvcc##*/}" "${cxx##*/}"
    "$nvcc" --version
    "$cxx" --version
    printf 'NUTTY_MODULES=%s\n' "${NUTTY_MODULES:-}"
    (set +u; module list) 2>&1 || echo 'Module list unavailable'
    nvidia-smi --query-gpu=name,driver_version --format=csv,noheader || echo 'GPU driver unavailable'
    sha256sum field.cu material.hpp pbr.hpp
} > fields/provenance.txt
"$nvcc" -arch=sm_90 -std=c++23 -O3 -Xcompiler=-fopenmp -ccbin "$cxx" field.cu -o material -lpng -lz
srun --ntasks=1 --gpus=1 --cpus-per-task=8 ./material
cd fields
sha256sum *.png sites.bin bakes.sha256 > fields.sha256
wc -l bakes.sha256 fields.sha256
du -sh .

