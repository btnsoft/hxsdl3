#!/bin/sh
# GLSL -> SPIR-V (Vulkan) -> MSL (Metal). Needs glslangValidator and spirv-cross.
set -e
cd "$(dirname "$0")"
for stage in vert frag; do
	glslangValidator -V "cube.$stage" -o "cube.$stage.spv" > /dev/null
	spirv-cross "cube.$stage.spv" --msl --output "cube.$stage.msl"
done
