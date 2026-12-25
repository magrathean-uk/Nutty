#!/bin/bash
# Grows the trees of the ring into Assets/RingWood.bin. A few seconds, on any machine with a C++ compiler.
set -euo pipefail
cd "$(dirname "$0")/.."
mkdir -p .build-cache/ringwood
${CXX:-clang++} -O2 -std=c++20 -Wall Tools/RingWood.cpp -o .build-cache/ringwood/grow
.build-cache/ringwood/grow "${1:-Assets/RingWood.bin}" "${@:2}"
