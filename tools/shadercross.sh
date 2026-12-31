#!/bin/sh
# Builds SDL_shadercross, which has no releases, with SPIRV-Cross and DXC as shared libraries.
#   tools/shadercross.sh <platform>
# macos: on a Mac. windows-x64, windows-arm64, windows-x86: in Git Bash with the Visual C++ environment of that
# target. linux-*: inside the container, see tools/linux. android-*: anywhere with ANDROID_NDK set, without DXC,
# so there is no HLSL input. Not for ios and tvos.
# SDL3 has to be in native/lib/<platform> already. Needs CMake, Ninja, Python 3 and git.
set -e
cd "$(dirname "$0")/.."
root=$(pwd)
platform=${1:?platform}
out=$root/native/lib/$platform
work=${BUILD:-$root/build/shadercross}
src=$work/SDL3_shadercross
build=$work/$platform
. tools/sources.sh
fetch SDL3_shadercross "$src"
mkdir -p "$out/licenses"

configure() { # <source> <build> <options...>
	from=$1; to=$2; shift 2
	cmake -S "$from" -B "$to" -G Ninja -DCMAKE_BUILD_TYPE=Release "$@"
}
shadercross() {
	configure "$src" "$build" -DSDL3_DIR="$root/tools/cmake" -DHXSDL3_PLATFORM="$platform" \
		-DSDLSHADERCROSS_SHARED=ON -DSDLSHADERCROSS_STATIC=OFF -DSDLSHADERCROSS_CLI=OFF -DSDLSHADERCROSS_INSTALL=OFF "$@"
}
license() { cp "$src/$2" "$out/licenses/$1.txt"; }
find1() { find "$build" "$work" -name "$1" -type f | head -1; }

case $platform in
macos)
	shadercross -DSDLSHADERCROSS_VENDORED=ON "-DCMAKE_OSX_ARCHITECTURES=arm64;x86_64" -DCMAKE_OSX_DEPLOYMENT_TARGET=11.0
	cmake --build "$build" --target SDL3_shadercross-shared
	for name in SDL3_shadercross spirv-cross-c-shared dxcompiler dxil; do
		file=$out/lib$name.dylib
		cp "$(find "$build" -name "lib$name*.dylib" -type f | head -1)" "$file"
		strip -x "$file"
		change=
		for old in $(otool -L "$file" | sed -n 's/^	\(@rpath[^ ]*\).*/\1/p' | sort -u); do
			case $old in *SDL3_shadercross*) ;; *) change="$change -change $old $(echo "$old" | sed 's/\.[0-9.]*dylib$/.dylib/')" ;; esac
		done
		for old in $(otool -l "$file" | awk '/LC_RPATH/ { r = 1 } r && $1 == "path" { print $2; r = 0 }' | sort -u); do
			change="$change -delete_rpath $old"
		done
		install_name_tool -id "@rpath/lib$name.dylib" $change -add_rpath @loader_path "$file"
		codesign --force --sign - "$file"
	done
	;;
linux-*)
	# tablegen runs on the build machine, so a cross build needs one for it
	if [ "$platform" = linux-arm64 ]; then
		configure "$src/external/DirectXShaderCompiler" "$work/tablegen" -C "$src/external/DirectXShaderCompiler/cmake/caches/PredefinedParams.cmake" \
			-DHLSL_INCLUDE_TESTS=OFF -DLLVM_INCLUDE_TESTS=OFF -DSPIRV_BUILD_TESTS=OFF -DHLSL_DISABLE_SOURCE_GENERATION=ON \
			-DCMAKE_TOOLCHAIN_FILE="$root/tools/linux/x64.cmake" \
			-DSPIRV-Headers_SOURCE_DIR="$src/external/SPIRV-Headers"
		cmake --build "$work/tablegen" --target llvm-tblgen clang-tblgen
		tablegen="-DLLVM_TABLEGEN=$work/tablegen/bin/llvm-tblgen -DCLANG_TABLEGEN=$work/tablegen/bin/clang-tblgen"
	fi
	shadercross -DSDLSHADERCROSS_VENDORED=ON -DCMAKE_TOOLCHAIN_FILE="$root/tools/linux/${platform#linux-}.cmake" $tablegen
	cmake --build "$build" --target SDL3_shadercross-shared
	for name in SDL3_shadercross spirv-cross-c-shared dxcompiler dxil; do
		sh tools/linux/install.sh "$build" "$out" "lib$name.so"
	done
	;;
windows-*)
	arch=${platform#windows-}
	dxc=$work/dxc
	if [ ! -f "$dxc/LICENSE-MS.txt" ]; then
		zip=$work/dxc_2026_02_20.zip
		curl -sfL -o "$zip" https://github.com/microsoft/DirectXShaderCompiler/releases/download/v1.9.2602/dxc_2026_02_20.zip
		echo "a1e89031421cf3c1fca6627766ab3020ca4f962ac7e2caa7fab2b33a8436151e  $zip" | sha256sum -c -
		unzip -qo "$zip" -d "$dxc"
	fi
	# the C++ runtime is linked in, so the DLLs do not need the Visual C++ redistributable
	runtime="-DCMAKE_POLICY_DEFAULT_CMP0091=NEW -DCMAKE_MSVC_RUNTIME_LIBRARY=MultiThreaded"
	[ "$arch" = arm64 ] && runtime="$runtime -DCMAKE_SYSTEM_NAME=Windows -DCMAKE_SYSTEM_PROCESSOR=ARM64"
	configure "$src/external/SPIRV-Cross" "$build/spirv-cross" $runtime -DSPIRV_CROSS_SHARED=ON -DSPIRV_CROSS_STATIC=OFF \
		-DSPIRV_CROSS_CLI=OFF -DSPIRV_CROSS_ENABLE_TESTS=OFF -DCMAKE_INSTALL_PREFIX="$build/prefix"
	cmake --build "$build/spirv-cross" --target install
	rm -rf "$src/external/DirectXShaderCompiler-binaries"
	cp -r "$dxc" "$src/external/DirectXShaderCompiler-binaries"
	shadercross $runtime -DSDLSHADERCROSS_VENDORED=OFF -Dspirv_cross_c_shared_DIR="$build/prefix/share/spirv_cross_c_shared/cmake"
	cmake --build "$build"
	cp "$build/SDL3_shadercross.dll" "$build/SDL3_shadercross.lib" "$build/prefix/bin/spirv-cross-c-shared.dll" \
		"$dxc/bin/$arch/dxcompiler.dll" "$dxc/bin/$arch/dxil.dll" "$out/"
	cp "$dxc/LICENSE-MS.txt" "$out/licenses/SDL3_shadercross.dxil.txt"
	;;
android-*)
	shadercross -DSDLSHADERCROSS_VENDORED=ON -DSDLSHADERCROSS_DXC=OFF -DANDROID_ABI="${platform#android-}" \
		-DCMAKE_TOOLCHAIN_FILE="${ANDROID_NDK:?}/build/cmake/android.toolchain.cmake" -DANDROID_PLATFORM=android-21 \
		-DANDROID_STL=c++_static "-DCMAKE_SHARED_LINKER_FLAGS=-Wl,-z,max-page-size=16384 -s"
	cmake --build "$build" --target SDL3_shadercross-shared
	for name in SDL3_shadercross spirv-cross-c-shared; do
		cp "$(find "$build" -name "lib$name.so" | head -1)" "$out/"
	done
	;;
*) echo "SDL_shadercross is not built for $platform" >&2; exit 1 ;;
esac

license SDL3_shadercross LICENSE.txt
license SDL3_shadercross.spirv-cross external/SPIRV-Cross/LICENSE
case $platform in android-*) ;; *)
	license SDL3_shadercross.dxc external/DirectXShaderCompiler/LICENSE.TXT
	license SDL3_shadercross.dxc-third-party external/DirectXShaderCompiler/ThirdPartyNotices.txt ;;
esac
