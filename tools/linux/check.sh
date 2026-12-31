#!/bin/sh
# check.sh <folder>: fails when a library needs something else than glibc, the C++ runtime and its own neighbours,
# a glibc newer than 2.28, or has another search path than $ORIGIN.
bad=0
for file in "$1"/*.so* "$1"/*.hdll; do
	head -c 4 "$file" 2>/dev/null | grep -q ELF || continue
	name=$(basename "$file")
	needed=$(readelf -d "$file" | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p')
	path=$(readelf -d "$file" | sed -n 's/.*(R\(UN\)*PATH).*\[\(.*\)\]/\2/p')
	glibc=$(readelf -V "$file" | grep -o 'GLIBC_[0-9.]*' | sort -Vu | tail -1)
	cxx=$(readelf -V "$file" | grep -o 'GLIBCXX_[0-9.]*' | sort -Vu | tail -1)
	echo "$name: $glibc $cxx [$path]" $needed
	for lib in $needed; do
		case $lib in
			libc.so.6|libm.so.6|libdl.so.2|libpthread.so.0|librt.so.1|libgcc_s.so.1|libstdc++.so.6|ld-linux-*) ;;
			*) [ -f "$1/$lib" ] || { echo "  unexpected dependency $lib"; bad=1; } ;;
		esac
	done
	[ "$(printf '%s\n' GLIBC_2.28 "$glibc" | sort -V | tail -1)" = GLIBC_2.28 ] || { echo "  needs $glibc"; bad=1; }
	[ "$(printf '%s\n' GLIBCXX_3.4.25 "$cxx" | sort -V | tail -1)" = GLIBCXX_3.4.25 ] || { echo "  needs $cxx"; bad=1; }
	[ "$path" = '$ORIGIN' ] || { echo "  search path is '$path'"; bad=1; }
done
exit $bad
