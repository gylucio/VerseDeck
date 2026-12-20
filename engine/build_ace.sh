#!/bin/bash
set -eu
export PATH="$PWD/.venv/bin:$PATH"
cmake -S .ace -B .ace/build -G Ninja -DGGML_BLAS=ON -DGGML_METAL=ON -DGGML_METAL_EMBED_LIBRARY=ON -DCMAKE_BUILD_TYPE=Release
cmake --build .ace/build --target ace-synth ace-lm -j 6
