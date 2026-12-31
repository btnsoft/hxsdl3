#version 450
layout(location = 0) in vec3 position;
layout(location = 1) in vec3 color;
layout(location = 0) out vec3 out_color;
// SDL_GPU: vertex uniforms live in set 1.
layout(set = 1, binding = 0) uniform Uniforms { mat4 mvp; };
void main() {
	out_color = color;
	gl_Position = mvp * vec4(position, 1.0);
}
