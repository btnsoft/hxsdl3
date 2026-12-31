#!/bin/sh
# GLSL -> SPIR-V (Vulkan) -> MSL (Metal) and DXIL (Direct3D 12). Needs glslangValidator, spirv-cross and dxc.
# dxc is in the Windows SDK; it signs the DXIL, which Windows needs.
set -e
cd "$(dirname "$0")"
for stage in vert frag; do
	glslangValidator -V "cube.$stage" -o "cube.$stage.spv" > /dev/null
	spirv-cross "cube.$stage.spv" --msl --output "cube.$stage.msl"
	spirv-cross "cube.$stage.spv" --hlsl --shader-model 60 --output "cube.$stage.hlsl"
	case $stage in vert) profile=vs_6_0 ;; frag) profile=ps_6_0 ;; esac
	"${DXC:-dxc}" -nologo -T $profile -E main -Fo "cube.$stage.dxil" "cube.$stage.hlsl"
	rm "cube.$stage.hlsl"
done
