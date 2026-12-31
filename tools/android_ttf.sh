#!/bin/sh
# Builds libSDL3_ttf.so for the 64-bit Android ABIs from the same source as the official one, which is linked for
# 4 KB pages (SDL_ttf 3.2.2) and does not load on devices with 16 KB pages. Run it after tools/natives.py.
#   ANDROID_NDK_ROOT=... tools/android_ttf.sh [android-arm64-v8a] [android-x86_64]
set -e
cd "$(dirname "$0")/.."
root=$(pwd)
work=$root/build/android_ttf
. tools/sources.sh
fetch SDL3_ttf "$work/SDL3_ttf"
for platform in ${*:-android-arm64-v8a android-x86_64}; do
	cmake -S "$work/SDL3_ttf" -B "$work/$platform" -G Ninja -DCMAKE_BUILD_TYPE=Release \
		-DCMAKE_TOOLCHAIN_FILE="${ANDROID_NDK_ROOT:?}/build/cmake/android.toolchain.cmake" \
		-DANDROID_ABI="${platform#android-}" -DANDROID_PLATFORM=android-21 -DANDROID_STL=c++_static \
		"-DCMAKE_SHARED_LINKER_FLAGS=-Wl,-z,max-page-size=16384 -s" \
		-DSDL3_DIR="$root/tools/cmake" -DHXSDL3_PLATFORM="$platform" \
		-DSDLTTF_VENDORED=ON -DSDLTTF_STRICT=ON -DSDLTTF_SAMPLES=OFF -DSDLTTF_INSTALL=OFF
	cmake --build "$work/$platform"
	cp "$work/$platform/libSDL3_ttf.so" "native/lib/$platform/"
done
