#!/bin/sh
# Builds native/lib/hxsdl3.hdll for HashLink on macOS and Linux.
# HASHLINK: a HashLink source tree or install prefix.  SDL3 is taken from native/lib.
set -e
cd "$(dirname "$0")/.."
: "${HASHLINK:?set HASHLINK to a HashLink source tree or install prefix}"
for dir in "$HASHLINK/src" "$HASHLINK/include"; do [ -f "$dir/hl.h" ] && include=$dir; done
for dir in "$HASHLINK/build/bin" "$HASHLINK/lib" "$HASHLINK"; do ls "$dir"/libhl.* >/dev/null 2>&1 && lib=$dir && break; done
case "$(uname)" in
	Darwin) rpath=@loader_path ;;
	*) rpath='$ORIGIN' ;;
esac
cc -O2 -fPIC -shared -o native/lib/hxsdl3.hdll native/hxsdl3_hl.c -Inative -Inative/include -I"$include" \
	-L"$lib" -lhl -Lnative/lib -lSDL3 "-Wl,-rpath,$rpath"
