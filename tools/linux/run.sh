#!/bin/sh
# Builds native/lib/linux-x64 and linux-arm64 with Docker, on an x86_64 machine.
#   tools/linux/run.sh [x64|arm64] [step...]      CPUS=2 limits the processors it uses
set -e
cd "$(dirname "$0")/../.."
cpus=${CPUS:-$(nproc)}
docker build -t hxsdl3-linux tools/linux
case $1 in x64|arm64) archs=$1; shift ;; *) archs="x64 arm64" ;; esac
for arch in $archs; do
	docker run --rm --name "hxsdl3-linux-$arch" --cpus="$cpus" -e JOBS="$cpus" -e BUILD=/work/build/linux \
		-v "$(pwd):/work" -w /work hxsdl3-linux tools/linux/build.sh "$arch" "$@"
done
