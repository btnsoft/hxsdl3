#!/bin/sh
# Runs in the container of the Dockerfile: build.sh <x64|arm64> [step...], steps: sdl shadercross hdll.
# Fills native/lib/linux-<arch>/. Start it with tools/linux/run.sh.
set -e
cd "$(dirname "$0")/../.."
root=$(pwd)
arch=${1:?x64 or arm64}; shift
platform=linux-$arch
out=$root/native/lib/$platform
export BUILD=${BUILD:-$root/build/linux}
export CMAKE_BUILD_PARALLEL_LEVEL=${JOBS:-$(nproc)}
. tools/sources.sh
mkdir -p "$out/licenses"

cmake_library() { # <library> <options...>
	name=$1; shift
	fetch "$name" "$BUILD/$name"
	cmake -S "$BUILD/$name" -B "$BUILD/$platform/$name" -G Ninja -DCMAKE_BUILD_TYPE=Release \
		-DCMAKE_TOOLCHAIN_FILE="$root/tools/linux/$arch.cmake" -DSDL3_DIR="$root/tools/cmake" -DHXSDL3_PLATFORM="$platform" "$@"
	cmake --build "$BUILD/$platform/$name"
	cp "$BUILD/$name/LICENSE.txt" "$out/licenses/$name.txt"
}
install() { # <library> <file...>
	name=$1; shift
	for file in "lib$name.so" "$@"; do sh tools/linux/install.sh "$BUILD/$platform/$name" "$out" "$file"; done
}
license() { cp "$BUILD/$1/external/$3" "$out/licenses/$1.$2.txt"; }

step_sdl() {
	# Every backend is on and loaded at runtime. A missing header would silently drop one, so they are checked.
	cmake_library SDL3 -DSDL_SHARED=ON -DSDL_STATIC=OFF -DSDL_TEST_LIBRARY=OFF -DSDL_TESTS=OFF -DSDL_EXAMPLES=OFF \
		-DSDL_INSTALL=OFF -DSDL_DEPS_SHARED=ON -DSDL_SNDIO=OFF -DSDL_RPATH=OFF
	config=$(find "$BUILD/$platform/SDL3" -name SDL_build_config.h | head -1)
	for have in VIDEO_DRIVER_X11_DYNAMIC VIDEO_DRIVER_WAYLAND_DYNAMIC VIDEO_DRIVER_WAYLAND_DYNAMIC_LIBDECOR \
		VIDEO_DRIVER_KMSDRM_DYNAMIC AUDIO_DRIVER_PULSEAUDIO_DYNAMIC AUDIO_DRIVER_PIPEWIRE_DYNAMIC AUDIO_DRIVER_ALSA_DYNAMIC \
		AUDIO_DRIVER_JACK_DYNAMIC UDEV_DYNAMIC LIBUSB_DYNAMIC VIDEO_VULKAN VIDEO_OPENGL_EGL VIDEO_OPENGL_ES2 GPU_VULKAN; do
		grep -q "^#define SDL_$have " "$config" || { echo "SDL was built without $have" >&2; exit 1; }
	done
	for have in HAVE_DBUS_DBUS_H HAVE_IBUS_IBUS_H HAVE_LIBUDEV_H HAVE_LIBURING_H; do
		grep -Eq "^#define (SDL_)?$have" "$config" || { echo "SDL was built without $have" >&2; exit 1; }
	done
	install SDL3

	# the codecs are separate libraries, loaded when a file needs them, as in the official Windows archives
	cmake_library SDL3_image -DSDLIMAGE_VENDORED=ON -DSDLIMAGE_DEPS_SHARED=ON -DSDLIMAGE_SAMPLES=OFF -DSDLIMAGE_TESTS=OFF \
		-DSDLIMAGE_INSTALL=OFF -DSDLIMAGE_STRICT=ON -DSDLIMAGE_JXL=OFF
	install SDL3_image libavif.so libaom.so libdav1d.so libpng16.so libtiff.so libwebp.so libwebpdemux.so libwebpmux.so
	license SDL3_image avif libavif/LICENSE
	license SDL3_image aom aom/LICENSE
	license SDL3_image dav1d dav1d/COPYING
	license SDL3_image libpng libpng/LICENSE
	license SDL3_image tiff libtiff/LICENSE.md
	license SDL3_image webp libwebp/COPYING
	license SDL3_image zlib zlib/LICENSE

	cmake_library SDL3_ttf -DSDLTTF_VENDORED=ON -DSDLTTF_SAMPLES=OFF -DSDLTTF_INSTALL=OFF -DSDLTTF_STRICT=ON
	install SDL3_ttf
	cp tools/licenses/* "$out/licenses/"

	cmake_library SDL3_mixer -DSDLMIXER_VENDORED=ON -DSDLMIXER_DEPS_SHARED=ON -DSDLMIXER_TESTS=OFF -DSDLMIXER_EXAMPLES=OFF \
		-DSDLMIXER_INSTALL=OFF -DSDLMIXER_STRICT=ON -DSDLMIXER_FLAC_LIBFLAC=OFF -DSDLMIXER_MP3_MPG123=OFF -DSDLMIXER_VORBIS_VORBISFILE=OFF
	install SDL3_mixer libgme.so libogg.so libopus.so libopusfile.so libwavpack.so libxmp.so
	license SDL3_mixer gme libgme/license.txt
	license SDL3_mixer ogg ogg/COPYING
	license SDL3_mixer opus opus/COPYING
	license SDL3_mixer opusfile opusfile/COPYING
	license SDL3_mixer wavpack wavpack/COPYING
	license SDL3_mixer xmp libxmp/docs/COPYING

	cmake_library SDL3_net -DSDLNET_SAMPLES=OFF -DSDLNET_INSTALL=OFF
	install SDL3_net
}

step_shadercross() { BUILD=$BUILD/shadercross tools/shadercross.sh "$platform"; }

step_hdll() {
	fetch hashlink "$BUILD/hashlink"
	target=$([ "$arch" = arm64 ] && echo aarch64 || echo x86_64)
	for source in native/*_hl.c; do
		name=$(basename "$source" _hl.c)
		library=$(echo "$name" | sed 's/^hxsdl3/SDL3/')
		clang --target="$target-redhat-linux" --sysroot="/sysroot/$arch" --gcc-toolchain="/sysroot/$arch/opt/rh/gcc-toolset-14/root/usr" \
			-fuse-ld=lld -O2 -fPIC -shared -s -o "$out/$name.hdll" "$source" -Inative -Inative/include -I"$BUILD/hashlink/src" \
			-L"$out" "-l$library" -lSDL3 '-Wl,-rpath,$ORIGIN'
	done
}

for step in ${*:-sdl shadercross hdll}; do "step_$step"; done
sh tools/linux/check.sh "$out"
