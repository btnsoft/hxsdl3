#!/bin/sh
# Runs the tests on HashLink and hxcpp at the same time. Needs HASHLINK, like tools/build_hdll.sh.
cd "$(dirname "$0")/.."
mkdir -p build/hl
for dir in "$HASHLINK/build/bin" "$HASHLINK/bin" "$HASHLINK"; do [ -x "$dir/hl" ] && bin=$dir && break; done
[ "$(uname -m)" = arm64 ] && arch="-D HXCPP_ARM64"
(tools/build_hdll.sh && haxe tests/hl.hxml "$@" && cp native/lib/* build/hl/ && cd build/hl &&
	DYLD_LIBRARY_PATH="$bin" LD_LIBRARY_PATH="$bin" "$bin/hl" test.hl) > build/hl.log 2>&1 &
hl=$!
(haxe tests/cpp.hxml $arch "$@" && ./build/cpp/Test) > build/cpp.log 2>&1 &
cpp=$!
wait $hl; a=$?
wait $cpp; b=$?
[ $a = 0 ] && tail -1 build/hl.log || { echo "HashLink failed ($a), see build/hl.log"; tail -15 build/hl.log; }
[ $b = 0 ] && tail -1 build/cpp.log || { echo "hxcpp failed ($b), see build/cpp.log"; grep -E 'error|FAIL|passed|:[0-9]+: ' build/cpp.log | head -15; }
[ $a = 0 ] && [ $b = 0 ]
