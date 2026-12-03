#!/bin/bash
# Reproduce the patched native runtime. Requires Xcode tools and Homebrew build dependencies.
set -euo pipefail
project="$(cd "$(dirname "$0")/.." && pwd)"
checkout="${1:-$project/vendor/h3-ncnn-vulkan}"
git clone --recursive https://github.com/nihui/h3-ncnn-vulkan.git "$checkout"
git -C "$checkout" checkout 999ff0f103dcb24936e283babb376a697807be1f
git -C "$checkout" submodule update --init --recursive
git -C "$checkout" apply "$project/patches/h3-runtime.patch"
git -C "$checkout/src/ncnn" apply "$project/patches/ncnn-paging.patch"
cp "$project/patches/stage_probe.cpp" "$checkout/src/stage_probe.cpp"
brew install cmake ninja nasm molten-vk vulkan-headers libomp
cmake -S "$checkout/src" -B "$checkout/build" -G Ninja \
  -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_DEPLOYMENT_TARGET=26.0 \
  -DVulkan_LIBRARY="$(brew --prefix molten-vk)/lib/libMoltenVK.a" \
  -DOpenMP_C_FLAGS="-Xclang -fopenmp -I$(brew --prefix libomp)/include" \
  -DOpenMP_CXX_FLAGS="-Xclang -fopenmp -I$(brew --prefix libomp)/include" \
  -DOpenMP_C_LIB_NAMES=omp -DOpenMP_CXX_LIB_NAMES=omp \
  -DOpenMP_omp_LIBRARY="$(brew --prefix libomp)/lib/libomp.dylib"
cmake --build "$checkout/build" --target h3-ncnn-vulkan -j8
