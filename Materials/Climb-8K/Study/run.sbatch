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
cd "$SCRATCH/nutty-oak-02"
module load gcc-native/12.3 cuda/12.6
export OMP_NUM_THREADS=5
mkdir fields
nvcc -arch=sm_90 -std=c++17 -O3 -Xcompiler=-fopenmp -ccbin "$(command -v g++)" field.cu -o material -lpng -lz
srun --ntasks=1 --gpus=1 --cpus-per-task=8 ./material
cd fields
sha256sum *.png sites.bin bakes.sha256 > fields.sha256
wc -l bakes.sha256 fields.sha256
du -sh .

