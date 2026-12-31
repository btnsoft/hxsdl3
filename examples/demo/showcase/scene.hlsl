// All shaders of the scene. SDL_shadercross compiles them when the program starts.
// The register spaces are the ones that SDL_GPU wants, see SDL_CreateGPUShader and SDL_CreateGPUComputePipeline.

struct Box {
	float4 place; // position, turn around the y axis
	float4 size;  // half of the size, how often the picture repeats
	float4 glow;
};
struct Spark {
	float4 place;    // position, seconds left
	float4 movement; // speed, color
};

// ---- boxes ----

StructuredBuffer<Box> boxes : register(t0, space0);
cbuffer View : register(b0, space1) {
	float4x4 camera;
	float4x4 light;
	float4 options; // first box
};
struct Vertex {
	float3 position : TEXCOORD0;
	float3 normal : TEXCOORD1;
	float2 uv : TEXCOORD2;
};
struct Surface {
	float4 clip : SV_Position;
	float3 position : TEXCOORD0;
	float3 normal : TEXCOORD1;
	float2 uv : TEXCOORD2;
	float4 lit : TEXCOORD3;
	float4 glow : TEXCOORD4;
};

float3 turn(float3 v, float angle) {
	float s = sin(angle), c = cos(angle);
	return float3(v.x * c + v.z * s, v.y, v.z * c - v.x * s);
}

Surface boxVertex(Vertex input, uint id : SV_InstanceID) {
	Box box = boxes[id + (uint)options.x];
	Surface output;
	output.position = turn(input.position * box.size.xyz, box.place.w) + box.place.xyz;
	output.normal = turn(input.normal, box.place.w);
	output.uv = input.uv * box.size.w;
	output.glow = box.glow;
	output.clip = mul(camera, float4(output.position, 1));
	output.lit = mul(light, float4(output.position, 1));
	return output;
}

float4 shadowVertex(Vertex input, uint id : SV_InstanceID) : SV_Position {
	Box box = boxes[id + (uint)options.x];
	return mul(light, float4(turn(input.position * box.size.xyz, box.place.w) + box.place.xyz, 1));
}
void shadowFragment() {}

Texture2D picture : register(t0, space2);
Texture2D<float> shadow : register(t1, space2);
SamplerState pictureSampler : register(s0, space2);
SamplerState shadowSampler : register(s1, space2);
cbuffer Light : register(b0, space3) {
	float4 eye;
	float4 sun;  // direction to the light
	float4 lamp; // position and strength of the crystal in the middle
};

float4 boxFragment(Surface input) : SV_Target0 {
	float4 color = picture.Sample(pictureSampler, input.uv);
	float3 normal = normalize(input.normal);
	float3 place = input.lit.xyz / input.lit.w;
	float2 at = place.xy * float2(0.5, -0.5) + 0.5;
	float visible = 0;
	for (int x = -1; x <= 1; x++)
		for (int y = -1; y <= 1; y++)
			visible += shadow.SampleLevel(shadowSampler, at + float2(x, y) / 2048, 0) > place.z - 0.003 ? 1.0 / 9 : 0;
	float3 toLamp = lamp.xyz - input.position;
	float near = 1 / (1 + dot(toLamp, toLamp) * 0.06);
	float3 shine = float3(0.30, 0.26, 0.52)
		+ float3(1.75, 1.05, 0.72) * saturate(dot(normal, sun.xyz)) * visible
		+ float3(0.25, 1.3, 1.15) * saturate(dot(normal, normalize(toLamp)) * 0.7 + 0.3) * near * lamp.w;
	float3 result = color.rgb * shine + color.rgb * input.glow.rgb + input.glow.rgb * input.glow.a;
	float haze = 1 - exp(-max(0, length(eye.xyz - input.position) - 26) * 0.02);
	return float4(lerp(result, float3(0.45, 0.2, 0.55), haze), 1);
}

// ---- sky ----

cbuffer Look : register(b0, space1) { float4 look; }; // yaw, pitch, width / height
struct Sky {
	float4 clip : SV_Position;
	float2 uv : TEXCOORD0;
};
Sky skyVertex(uint id : SV_VertexID) {
	float2 corner = float2((id << 1) & 2, id & 2);
	Sky output;
	output.clip = float4(corner * 2 - 1, 1, 1);
	output.uv = float2(look.x + (corner.x - 0.5) * 0.53 * look.z, 0.5 + look.y - (corner.y - 0.5) * 0.8);
	return output;
}
float4 skyFragment(Sky input) : SV_Target0 {
	float across = lerp(0.004, 0.996, abs(frac(input.uv.x / 2) * 2 - 1)); // there and back again, so there is no seam
	return float4(picture.SampleLevel(pictureSampler, float2(across, clamp(input.uv.y, 0.002, 0.998)), 0).rgb, 1);
}

// ---- sparks ----

RWStructuredBuffer<Spark> moving : register(u0, space1);
cbuffer Step : register(b0, space2) {
	float4 time;  // seconds since the last step, seconds since the start, part of the sparks that burst
	float4 burst; // where
};

float random(float seed) { return frac(sin(seed * 12.9898) * 43758.5453); }

[numthreads(64, 1, 1)]
void sparkStep(uint3 id : SV_DispatchThreadID) {
	Spark spark = moving[id.x];
	float seed = id.x * 0.137 + frac(time.y * 0.61) * 31;
	float3 any = float3(random(seed), random(seed + 1.7), random(seed + 4.1));
	if (time.z > 0 && any.x < time.z) {
		float angle = any.y * 6.2832, up = any.z * 2 - 0.6;
		spark.place = float4(burst.xyz, 1.2 + any.z);
		spark.movement = float4(normalize(float3(cos(angle), up, sin(angle))) * (4 + 7 * random(seed + 9)), 1);
	} else if (spark.place.w <= 0) {
		spark.place = float4((any.x - 0.5) * 30, any.y * 5 - 2, (any.z - 0.5) * 30, 2 + 5 * random(seed + 7));
		spark.movement = float4(any.z - 0.5, 0.4 + any.x * 0.6, any.y - 0.5, 0);
	}
	if (spark.movement.w > 0.5)
		spark.movement.y -= 6 * time.x;
	spark.place.xyz += spark.movement.xyz * time.x;
	spark.place.w -= time.x;
	moving[id.x] = spark;
}

StructuredBuffer<Spark> sparks : register(t0, space0);
struct Glow {
	float4 clip : SV_Position;
	float2 corner : TEXCOORD0;
	float4 color : TEXCOORD1;
};
Glow sparkVertex(uint vertex : SV_VertexID, uint id : SV_InstanceID) {
	Spark spark = sparks[id];
	float2 corner = float2(vertex == 1 || vertex == 2 || vertex == 4 ? 1 : -1, vertex == 2 || vertex == 4 || vertex == 5 ? 1 : -1);
	Glow output;
	output.clip = mul(camera, float4(spark.place.xyz, 1));
	output.clip.xy += corner * (spark.movement.w > 0.5 ? 0.13 : 0.08) * float2(options.y, options.z);
	output.corner = corner;
	output.color = (spark.movement.w > 0.5 ? float4(1, 0.55, 0.2, 1) : float4(0.3, 1, 0.9, 1)) * saturate(spark.place.w);
	return output;
}
float4 sparkFragment(Glow input) : SV_Target0 {
	float strength = saturate(1 - length(input.corner));
	return input.color * strength * strength;
}
