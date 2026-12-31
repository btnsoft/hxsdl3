#!/bin/sh
# install.sh <build folder> <output folder> <libname.so>
# Copies a built library under its SONAME, stripped and with $ORIGIN as its only search path. The plain .so name that
# -l needs becomes a linker script instead of a link, so everything survives zip files.
set -e
file=$(find "$1" -name "$3*" -type f ! -name '*.py' ! -name '*.symbols' | head -1)
[ -n "$file" ] || { echo "no $3 in $1" >&2; exit 1; }
soname=$(readelf -d "$file" | sed -n 's/.*(SONAME).*\[\(.*\)\]/\1/p')
# DXC loads its validator as libdxil.so, but the SONAME of that file is libdxildll.so
case $soname in "$3"*) ;; *) soname=$3 ;; esac
llvm-strip --strip-unneeded -o "$2/$soname" "$file"
patchelf --remove-rpath "$2/$soname"
patchelf --set-soname "$soname" "$2/$soname"
patchelf --set-rpath '$ORIGIN' "$2/$soname"
chmod 755 "$2/$soname"
[ "$soname" = "$3" ] || echo "INPUT($soname)" > "$2/$3"
