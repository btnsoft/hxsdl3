import sdl3.*;
import sdl3.shadercross.*;

/** The island: SDL_GPU draws it into a texture, which the renderer then puts under the text. **/
class World {
	static inline final FORMAT = GPUTextureFormat.R8G8B8A8_UNORM;
	static inline final DEPTH = GPUTextureFormat.D16_UNORM;
	static inline final SHADOW_SIZE = 2048;
	static inline final SPARKS = 4096;
	static inline final BOX_SIZE = 48; // struct Box in scene.hlsl
	static inline final RINGS = 3;

	static final SUN = normalize([-0.55, 0.62, 0.45]);

	/** Where the crystal crate is. **/
	public static final CENTER = [0.0, 3.4, 0.0];

	public var picture(default, null):Texture;
	public var yaw = 0.6;
	public var pitch = 0.32;
	public var distance = 21.0;

	final gpu:GPUDevice;
	final renderer:Renderer;
	final hlsl:String;
	final sampler:GPUSampler;
	final shadowSampler:GPUSampler;
	final samples:GPUSampleCount;

	final skyPipeline:GPUGraphicsPipeline;
	final boxPipeline:GPUGraphicsPipeline;
	final shadowPipeline:GPUGraphicsPipeline;
	final sparkPipeline:GPUGraphicsPipeline;
	final sparkStep:GPUComputePipeline;

	final cube:GPUBuffer;
	final boxes:GPUBuffer;
	final boxUpload:GPUTransferBuffer;
	final sparks:GPUBuffer;
	final shadow:GPUTexture;
	final sky:GPUTexture;
	final ground:GPUTexture;
	var crate:GPUTexture;
	var color:GPUTexture = null; // with several samples per pixel
	var depth:GPUTexture = null;
	var target:GPUTexture = null;
	var width = 0;
	var height = 0;

	final crates:Array<{ring:Int, angle:Float, radius:Float, size:Float, spin:Float}> = [];
	var burst = 0.0;

	public function new(gpu:GPUDevice, renderer:Renderer, hlsl:String, pictures:Array<Surface>) {
		this.gpu = gpu;
		this.renderer = renderer;
		this.hlsl = hlsl;

		samples = SDL.GPUTextureSupportsSampleCount(gpu, FORMAT, GPUSampleCount._4)
			&& SDL.GPUTextureSupportsSampleCount(gpu, DEPTH, GPUSampleCount._4) ? GPUSampleCount._4 : GPUSampleCount._1;
		if (samples == GPUSampleCount._1) Checks.missing("multisampling", "not with this GPU");

		final wrap = new GPUSamplerCreateInfo();
		wrap.min_filter = wrap.mag_filter = GPUFilter.LINEAR;
		wrap.mipmap_mode = GPUSamplerMipmapMode.LINEAR;
		wrap.max_lod = 1000;
		sampler = SDL.CreateGPUSampler(gpu, wrap);
		final edge = new GPUSamplerCreateInfo();
		edge.address_mode_u = edge.address_mode_v = edge.address_mode_w = GPUSamplerAddressMode.CLAMP_TO_EDGE;
		shadowSampler = SDL.CreateGPUSampler(gpu, edge);

		Checks.set("HLSL to SPIR-V", spirv("boxVertex", ShaderStage.VERTEX) != null);
		skyPipeline = pipeline("skyVertex", "skyFragment", {});
		boxPipeline = pipeline("boxVertex", "boxFragment", {mesh: true, depth: true});
		shadowPipeline = pipeline("shadowVertex", "shadowFragment", {mesh: true, depth: true, onlyDepth: true});
		sparkPipeline = pipeline("sparkVertex", "sparkFragment", {glow: true});
		sparkStep = computePipeline("sparkStep");
		Checks.set("shaders for the GPU", true, SDL.GetGPUDeviceDriver(gpu));

		final vertices = cubeVertices();
		cube = buffer(GPUBufferUsageFlags.VERTEX, vertices.length * 4);
		upload(cube, FloatRef.of(vertices), vertices.length * 4);
		sparks = buffer(GPUBufferUsageFlags.COMPUTE_STORAGE_WRITE | GPUBufferUsageFlags.GRAPHICS_STORAGE_READ, SPARKS * 32);
		upload(sparks, new Mem(SPARKS * 32), SPARKS * 32); // no seconds left: the first step places them

		placeCrates();
		boxes = buffer(GPUBufferUsageFlags.GRAPHICS_STORAGE_READ, (crates.length + 2) * BOX_SIZE);
		boxUpload = transfer(GPUTransferBufferUsage.UPLOAD, (crates.length + 2) * BOX_SIZE);

		shadow = texture(DEPTH, GPUTextureUsageFlags.DEPTH_STENCIL_TARGET | GPUTextureUsageFlags.SAMPLER, SHADOW_SIZE, SHADOW_SIZE);
		sky = load(pictures[0]);
		crate = load(pictures[1]);
		ground = load(pictures[2]);
	}

	/** Puts another picture on the crates. **/
	public function setCrate(surface:Surface) {
		SDL.ReleaseGPUTexture(gpu, crate); // SDL waits until the GPU is done with it.
		crate = load(surface);
	}

	/** Sparks fly from the crystal. **/
	public function sparkle()
		burst = 0.5;

	// ---- one frame ----

	public function draw(w:Int, h:Int, seconds:Float, time:Float, levels:Array<Float>) {
		if (w != width || h != height) resize(w, h);

		final commands = SDL.AcquireGPUCommandBuffer(gpu);
		final count = placeBoxes(commands, time, levels);
		moveSparks(commands, seconds, time);

		final aspect = w / h;
		final eye = [
			CENTER[0] + Math.sin(yaw) * Math.cos(pitch) * distance,
			1.5 + Math.sin(pitch) * distance,
			CENTER[2] + Math.cos(yaw) * Math.cos(pitch) * distance
		];
		final camera = multiply(perspective(0.9, aspect, 0.5, 200), lookAt(eye, [0, 1.8, 0]));
		final light = multiply(orthographic(19, 1, 80), lookAt([for (v in SUN) v * 40], [0, 0, 0]));
		final view = FloatRef.of(camera.concat(light).concat([0, 1, aspect, 0]));
		final ground_ = FloatRef.of(camera.concat(light).concat([count, 1, aspect, 0]));

		// How the light falls: the distance of everything from the sun.
		final depthInfo = new GPUDepthStencilTargetInfo();
		depthInfo.texture = shadow;
		depthInfo.clear_depth = 1;
		depthInfo.load_op = GPULoadOp.CLEAR;
		depthInfo.store_op = GPUStoreOp.STORE;
		depthInfo.stencil_load_op = GPULoadOp.DONT_CARE;
		depthInfo.stencil_store_op = GPUStoreOp.DONT_CARE;
		depthInfo.cycle = true;
		var pass = SDL.BeginGPURenderPass(commands, null, 0, depthInfo);
		SDL.BindGPUGraphicsPipeline(pass, shadowPipeline);
		drawBoxes(commands, pass, view, 0, count);
		SDL.EndGPURenderPass(pass);

		final colorInfo = new GPUColorTargetInfo();
		colorInfo.load_op = GPULoadOp.DONT_CARE; // the sky covers everything
		colorInfo.cycle = true;
		if (samples == GPUSampleCount._1) {
			colorInfo.texture = target;
			colorInfo.store_op = GPUStoreOp.STORE;
		} else {
			colorInfo.texture = color;
			colorInfo.resolve_texture = target;
			colorInfo.store_op = GPUStoreOp.RESOLVE;
			colorInfo.cycle_resolve_texture = false; // the renderer knows this very texture
		}
		depthInfo.texture = depth;
		depthInfo.store_op = GPUStoreOp.DONT_CARE;
		pass = SDL.BeginGPURenderPass(commands, colorInfo, 1, depthInfo);

		SDL.BindGPUGraphicsPipeline(pass, skyPipeline);
		SDL.PushGPUVertexUniformData(commands, 0, FloatRef.of([-yaw / Math.PI, pitch * 0.35 - 0.1, aspect, 0]), 16);
		bindPicture(pass, sky);
		SDL.DrawGPUPrimitives(pass, 3, 1, 0, 0);

		final glow = 1.5 + levels[1] * 5;
		SDL.BindGPUGraphicsPipeline(pass, boxPipeline);
		SDL.PushGPUFragmentUniformData(commands, 0, FloatRef.of(eye.concat([1]).concat(SUN).concat([0]).concat(CENTER).concat([glow])), 48);
		bindPicture(pass, crate, shadow);
		drawBoxes(commands, pass, view, 0, count);
		bindPicture(pass, ground, shadow);
		drawBoxes(commands, pass, ground_, count, 1);

		SDL.BindGPUGraphicsPipeline(pass, sparkPipeline);
		SDL.PushGPUVertexUniformData(commands, 0, view, 144);
		SDL.BindGPUVertexStorageBuffers(pass, 0, PtrRef.of([sparks.ptr]), 1);
		SDL.DrawGPUPrimitives(pass, 6, SPARKS, 0, 0);
		SDL.EndGPURenderPass(pass);

		if (!SDL.SubmitGPUCommandBuffer(commands)) throw 'frame: ${SDL.GetError()}';
	}

	/** Draws nothing new, but reads the last picture back from the GPU. The surface is yours. **/
	public function read():Surface {
		final buffer = transfer(GPUTransferBufferUsage.DOWNLOAD, width * height * 4);
		final commands = SDL.AcquireGPUCommandBuffer(gpu);
		final pass = SDL.BeginGPUCopyPass(commands);
		final to = new GPUTextureTransferInfo();
		to.transfer_buffer = buffer;
		SDL.DownloadFromGPUTexture(pass, region(target, width, height), to);
		SDL.EndGPUCopyPass(pass);
		final fence = SDL.SubmitGPUCommandBufferAndAcquireFence(commands);
		SDL.WaitForGPUFences(gpu, true, PtrRef.of([fence.ptr]), 1);
		SDL.ReleaseGPUFence(gpu, fence);
		final pixels = SDL.MapGPUTransferBuffer(gpu, buffer, false);
		final shared = SDL.CreateSurfaceFrom(width, height, PixelFormat.RGBA32, pixels, width * 4);
		final copy = SDL.DuplicateSurface(shared);
		SDL.DestroySurface(shared);
		SDL.UnmapGPUTransferBuffer(gpu, buffer);
		SDL.ReleaseGPUTransferBuffer(gpu, buffer);
		return copy;
	}

	/** Reads some sparks back: the compute shader must have given them time to live, and places. **/
	public function sparksLive():Bool {
		final size = 64 * 32, buffer = transfer(GPUTransferBufferUsage.DOWNLOAD, size);
		final from = new GPUBufferRegion(), to = new GPUTransferBufferLocation();
		from.buffer = sparks;
		from.size = size;
		to.transfer_buffer = buffer;
		final commands = SDL.AcquireGPUCommandBuffer(gpu);
		final pass = SDL.BeginGPUCopyPass(commands);
		SDL.DownloadFromGPUBuffer(pass, from, to);
		SDL.EndGPUCopyPass(pass);
		final fence = SDL.SubmitGPUCommandBufferAndAcquireFence(commands);
		SDL.WaitForGPUFences(gpu, true, PtrRef.of([fence.ptr]), 1);
		SDL.ReleaseGPUFence(gpu, fence);
		final data = SDL.MapGPUTransferBuffer(gpu, buffer, false), places = new Map<Int, Bool>();
		var live = 0;
		for (i in 0...64) {
			if (data.getF32(i * 32 + 12) > 0) live++;
			places[Std.int(data.getF32(i * 32) * 100)] = true;
		}
		SDL.UnmapGPUTransferBuffer(gpu, buffer);
		SDL.ReleaseGPUTransferBuffer(gpu, buffer);
		return live > 50 && Lambda.count(places) > 30;
	}

	public function destroy() {
		SDL.WaitForGPUIdle(gpu);
		SDL.DestroyTexture(picture);
		for (texture in [sky, ground, crate, shadow, color, depth, target])
			if (texture != null) SDL.ReleaseGPUTexture(gpu, texture);
		for (buffer in [cube, boxes, sparks]) SDL.ReleaseGPUBuffer(gpu, buffer);
		SDL.ReleaseGPUTransferBuffer(gpu, boxUpload);
		for (pipeline in [skyPipeline, boxPipeline, shadowPipeline, sparkPipeline]) SDL.ReleaseGPUGraphicsPipeline(gpu, pipeline);
		SDL.ReleaseGPUComputePipeline(gpu, sparkStep);
		SDL.ReleaseGPUSampler(gpu, sampler);
		SDL.ReleaseGPUSampler(gpu, shadowSampler);
	}

	function resize(w:Int, h:Int) {
		if (target != null) {
			SDL.DestroyTexture(picture);
			for (texture in [color, depth, target])
				if (texture != null) SDL.ReleaseGPUTexture(gpu, texture);
		}
		width = w;
		height = h;
		if (samples != GPUSampleCount._1) color = texture(FORMAT, GPUTextureUsageFlags.COLOR_TARGET, w, h, samples);
		depth = texture(DEPTH, GPUTextureUsageFlags.DEPTH_STENCIL_TARGET, w, h, samples);
		target = texture(FORMAT, GPUTextureUsageFlags.COLOR_TARGET | GPUTextureUsageFlags.SAMPLER, w, h);

		// The renderer uses the same GPU, so it can show this texture without copying it.
		final props = SDL.CreateProperties();
		SDL.SetPointerProperty(props, SDL.PROP_TEXTURE_CREATE_GPU_TEXTURE_POINTER, target.ptr);
		SDL.SetNumberProperty(props, SDL.PROP_TEXTURE_CREATE_FORMAT_NUMBER, PixelFormat.RGBA32);
		SDL.SetNumberProperty(props, SDL.PROP_TEXTURE_CREATE_WIDTH_NUMBER, w);
		SDL.SetNumberProperty(props, SDL.PROP_TEXTURE_CREATE_HEIGHT_NUMBER, h);
		picture = SDL.CreateTextureWithProperties(renderer, props);
		SDL.DestroyProperties(props);
		if (picture == null) throw 'texture for the renderer: ${SDL.GetError()}';
		SDL.SetTextureBlendMode(picture, BlendMode.NONE);
	}

	// ---- boxes ----

	function placeCrates() {
		for (ring in 0...RINGS) {
			final count = 18 + ring * 10;
			for (i in 0...count)
				crates.push({ring: ring, angle: i / count * Math.PI * 2, radius: 5.2 + ring * 2.3, size: 0.42 - ring * 0.04, spin: 0.4 + (i * 7 % 5) * 0.2});
		}
		// Stacks on the ground, with a ring of -1: they stay where they are.
		for (stack in 0...7) {
			final angle = stack / 7 * Math.PI * 2 + 0.3, radius = 12.2 + stack % 3 * 0.7;
			for (level in 0...1 + stack % 3)
				crates.push({ring: -1 - level, angle: angle, radius: radius, size: 0.8, spin: stack * 0.7 + level * 0.35});
		}
	}

	/** Returns the number of crates. The ground is the box after them. **/
	function placeBoxes(commands:GPUCommandBuffer, time:Float, levels:Array<Float>):Int {
		final map = SDL.MapGPUTransferBuffer(gpu, boxUpload, true);
		var at = 0;
		function put(x:Float, y:Float, z:Float, turn:Float, w:Float, h:Float, d:Float, repeat:Float, r:Float, g:Float, b:Float, extra:Float) {
			for (value in [x, y, z, turn, w, h, d, repeat, r, g, b, extra]) {
				map.setF32(at, value);
				at += 4;
			}
		}
		final beat = levels[1];
		put(CENTER[0], CENTER[1] + Math.sin(time) * 0.3, CENTER[2], time * 0.6, 1.3 + beat * 0.3, 1.3 + beat * 0.3, 1.3 + beat * 0.3, 1, 0.1, 0.5 + beat, 0.45 + beat, 0.05);
		for (i => crate in crates) {
			if (crate.ring < 0) {
				put(Math.sin(crate.angle) * crate.radius, 0.8 + (-crate.ring - 1) * 1.6, Math.cos(crate.angle) * crate.radius, crate.spin,
					0.8, 0.8, 0.8, 1, 0, 0, 0, 0);
				continue;
			}
			final level = levels[(i * 5 + crate.ring * 3) % levels.length];
			final angle = crate.angle + time * (0.22 - crate.ring * 0.06) * (crate.ring % 2 == 0 ? 1 : -1);
			final size = crate.size * (1 + level * 0.5);
			put(Math.sin(angle) * crate.radius, 1.3 + crate.ring * 0.9 + level * 2.6 + Math.sin(time * 1.3 + i) * 0.12, Math.cos(angle) * crate.radius,
				time * crate.spin + i, size, size, size, 1, level * 0.8, level * 0.35, level * 0.9, 0.12);
		}
		final count = crates.length + 1;
		put(0, -1, 0, 0, 15, 1, 15, 3, 0, 0, 0, 0);
		SDL.UnmapGPUTransferBuffer(gpu, boxUpload);

		final pass = SDL.BeginGPUCopyPass(commands);
		final from = new GPUTransferBufferLocation();
		from.transfer_buffer = boxUpload;
		final to = new GPUBufferRegion();
		to.buffer = boxes;
		to.size = at;
		SDL.UploadToGPUBuffer(pass, from, to, true);
		SDL.EndGPUCopyPass(pass);
		return count;
	}

	function drawBoxes(commands:GPUCommandBuffer, pass:GPURenderPass, view:FloatRef, first:Int, count:Int) {
		SDL.PushGPUVertexUniformData(commands, 0, view, 144);
		final binding = new GPUBufferBinding();
		binding.buffer = cube;
		SDL.BindGPUVertexBuffers(pass, 0, binding, 1);
		SDL.BindGPUVertexStorageBuffers(pass, 0, PtrRef.of([boxes.ptr]), 1);
		SDL.DrawGPUPrimitives(pass, 36, count, 0, 0);
	}

	function moveSparks(commands:GPUCommandBuffer, seconds:Float, time:Float) {
		final binding = new GPUStorageBufferReadWriteBinding();
		binding.buffer = sparks;
		final pass = SDL.BeginGPUComputePass(commands, null, 0, binding, 1);
		SDL.BindGPUComputePipeline(pass, sparkStep);
		SDL.PushGPUComputeUniformData(commands, 0, FloatRef.of([Math.min(seconds, 0.05), time, burst, 0].concat(CENTER).concat([0])), 32);
		SDL.DispatchGPUCompute(pass, SPARKS >> 6, 1, 1);
		SDL.EndGPUComputePass(pass);
		burst = 0;
	}

	function bindPicture(pass:GPURenderPass, picture:GPUTexture, ?second:GPUTexture) {
		final bindings = new GPUTextureSamplerBinding(2);
		bindings.at(0).texture = picture;
		bindings.at(0).sampler = sampler;
		if (second != null) {
			bindings.at(1).texture = second;
			bindings.at(1).sampler = shadowSampler;
		}
		SDL.BindGPUFragmentSamplers(pass, 0, bindings, second == null ? 1 : 2);
	}

	// ---- shaders ----

	/** HLSL to SPIR-V, which SDL_shadercross then turns into what this GPU driver takes. **/
	function spirv(entry:String, stage:ShaderStage):SPIRV_Info {
		final source = new HLSL_Info();
		source.source = hlsl;
		source.entrypoint = entry;
		source.shader_stage = stage;
		final size = new SizeRef();
		final code = ShaderCross.CompileSPIRVFromHLSL(source, size);
		if (code == null) throw '$entry: ${SDL.GetError()}';
		final info = new SPIRV_Info();
		info.bytecode = code.as(new UInt8Ref(0));
		info.bytecode_size = size.value;
		info.entrypoint = entry;
		info.shader_stage = stage;
		return info;
	}

	function shader(entry:String, stage:ShaderStage):GPUShader {
		final info = spirv(entry, stage);
		// It also finds out how many textures, buffers and so on the shader uses.
		final found = ShaderCross.ReflectGraphicsSPIRV(info.bytecode, info.bytecode_size, 0);
		if (found == null) throw '$entry: ${SDL.GetError()}';
		if (entry == "boxFragment")
			Checks.set("reflection", found.resource_info.num_samplers == 2 && found.resource_info.num_uniform_buffers == 1);
		final shader = ShaderCross.CompileGraphicsShaderFromSPIRV(gpu, info, found.resource_info, 0);
		if (shader == null) throw '$entry: ${SDL.GetError()}';
		SDL.free(found);
		SDL.free(info.bytecode);
		return shader;
	}

	function computePipeline(entry:String):GPUComputePipeline {
		final info = spirv(entry, ShaderStage.COMPUTE);
		final found = ShaderCross.ReflectComputeSPIRV(info.bytecode, info.bytecode_size, 0);
		if (found == null) throw '$entry: ${SDL.GetError()}';
		final pipeline = ShaderCross.CompileComputePipelineFromSPIRV(gpu, info, found, 0);
		if (pipeline == null) throw '$entry: ${SDL.GetError()}';
		SDL.free(found);
		SDL.free(info.bytecode);
		return pipeline;
	}

	function pipeline(vertex:String, fragment:String, options:{?mesh:Bool, ?depth:Bool, ?onlyDepth:Bool, ?glow:Bool}):GPUGraphicsPipeline {
		final info = new GPUGraphicsPipelineCreateInfo();
		info.vertex_shader = shader(vertex, ShaderStage.VERTEX);
		info.fragment_shader = shader(fragment, ShaderStage.FRAGMENT);
		info.primitive_type = GPUPrimitiveType.TRIANGLELIST;
		if (options.mesh) {
			// Otherwise the far sides shine through at the edges, where they are as deep as the near ones.
			info.rasterizer_state.cull_mode = GPUCullMode.BACK;
			info.rasterizer_state.front_face = GPUFrontFace.COUNTER_CLOCKWISE;
			final attributes = new GPUVertexAttribute(3);
			for (i => format in [GPUVertexElementFormat.FLOAT3, GPUVertexElementFormat.FLOAT3, GPUVertexElementFormat.FLOAT2]) {
				attributes.at(i).location = i;
				attributes.at(i).format = format;
				attributes.at(i).offset = i * 12;
			}
			info.vertex_input_state.vertex_buffer_descriptions = GPUVertexBufferDescription.of(0, 32, GPUVertexInputRate.VERTEX, 0);
			info.vertex_input_state.num_vertex_buffers = 1;
			info.vertex_input_state.vertex_attributes = attributes;
			info.vertex_input_state.num_vertex_attributes = 3;
		}
		info.rasterizer_state.enable_depth_clip = true;
		info.depth_stencil_state.enable_depth_test = options.depth || options.glow;
		info.depth_stencil_state.enable_depth_write = options.depth == true;
		info.depth_stencil_state.compare_op = GPUCompareOp.LESS;
		info.target_info.depth_stencil_format = DEPTH;
		info.target_info.has_depth_stencil_target = true;
		if (options.onlyDepth) {
			info.rasterizer_state.enable_depth_bias = true; // against stripes on surfaces that face the light
			info.rasterizer_state.depth_bias_slope_factor = 2;
		} else {
			info.multisample_state.sample_count = samples;
			final color = new GPUColorTargetDescription();
			color.format = FORMAT;
			if (options.glow) { // adds to what is there
				color.blend_state.enable_blend = true;
				color.blend_state.src_color_blendfactor = color.blend_state.dst_color_blendfactor = GPUBlendFactor.ONE;
				color.blend_state.src_alpha_blendfactor = GPUBlendFactor.ZERO;
				color.blend_state.dst_alpha_blendfactor = GPUBlendFactor.ONE;
				color.blend_state.color_blend_op = color.blend_state.alpha_blend_op = GPUBlendOp.ADD;
			}
			info.target_info.color_target_descriptions = color;
			info.target_info.num_color_targets = 1;
		}
		final pipeline = SDL.CreateGPUGraphicsPipeline(gpu, info);
		if (pipeline == null) throw 'pipeline $vertex: ${SDL.GetError()}';
		SDL.ReleaseGPUShader(gpu, info.vertex_shader);
		SDL.ReleaseGPUShader(gpu, info.fragment_shader);
		return pipeline;
	}

	// ---- buffers and textures ----

	function buffer(usage:GPUBufferUsageFlags, size:Int):GPUBuffer {
		final buffer = SDL.CreateGPUBuffer(gpu, GPUBufferCreateInfo.of(usage, size, 0));
		if (buffer == null) throw 'buffer: ${SDL.GetError()}';
		return buffer;
	}

	function transfer(usage:GPUTransferBufferUsage, size:Int):GPUTransferBuffer {
		final buffer = SDL.CreateGPUTransferBuffer(gpu, GPUTransferBufferCreateInfo.of(usage, size, 0));
		if (buffer == null) throw 'transfer buffer: ${SDL.GetError()}';
		return buffer;
	}

	function upload(buffer:GPUBuffer, data:Mem, size:Int) {
		final from = new GPUTransferBufferLocation();
		from.transfer_buffer = transfer(GPUTransferBufferUsage.UPLOAD, size);
		SDL.MapGPUTransferBuffer(gpu, from.transfer_buffer, false).copyFrom(data, size);
		SDL.UnmapGPUTransferBuffer(gpu, from.transfer_buffer);
		final to = new GPUBufferRegion();
		to.buffer = buffer;
		to.size = size;
		final commands = SDL.AcquireGPUCommandBuffer(gpu);
		final pass = SDL.BeginGPUCopyPass(commands);
		SDL.UploadToGPUBuffer(pass, from, to, false);
		SDL.EndGPUCopyPass(pass);
		SDL.SubmitGPUCommandBuffer(commands);
		SDL.ReleaseGPUTransferBuffer(gpu, from.transfer_buffer);
	}

	function texture(format:GPUTextureFormat, usage:GPUTextureUsageFlags, w:Int, h:Int, samples = GPUSampleCount._1, levels = 1):GPUTexture {
		final info = new GPUTextureCreateInfo();
		info.type = GPUTextureType._2D;
		info.format = format;
		info.usage = usage;
		info.width = w;
		info.height = h;
		info.layer_count_or_depth = 1;
		info.num_levels = levels;
		info.sample_count = samples;
		final texture = SDL.CreateGPUTexture(gpu, info);
		if (texture == null) throw 'texture: ${SDL.GetError()}';
		return texture;
	}

	static function region(texture:GPUTexture, w:Int, h:Int):GPUTextureRegion {
		final region = new GPUTextureRegion();
		region.texture = texture;
		region.w = w;
		region.h = h;
		region.d = 1;
		return region;
	}

	function load(picture:Surface):GPUTexture {
		final surface = SDL.ConvertSurface(picture, PixelFormat.RGBA32);
		final levels = Std.int(Math.log(Math.max(surface.w, surface.h)) / Math.log(2)) + 1;
		final out = texture(FORMAT, GPUTextureUsageFlags.SAMPLER | GPUTextureUsageFlags.COLOR_TARGET, surface.w, surface.h, GPUSampleCount._1, levels);
		final from = new GPUTextureTransferInfo();
		from.transfer_buffer = transfer(GPUTransferBufferUsage.UPLOAD, surface.pitch * surface.h);
		from.pixels_per_row = surface.pitch >> 2;
		SDL.MapGPUTransferBuffer(gpu, from.transfer_buffer, false).copyFrom(surface.pixels, surface.pitch * surface.h);
		SDL.UnmapGPUTransferBuffer(gpu, from.transfer_buffer);
		final commands = SDL.AcquireGPUCommandBuffer(gpu);
		final pass = SDL.BeginGPUCopyPass(commands);
		SDL.UploadToGPUTexture(pass, from, region(out, surface.w, surface.h), false);
		SDL.EndGPUCopyPass(pass);
		SDL.GenerateMipmapsForGPUTexture(commands, out); // smaller versions, for what is far away
		SDL.SubmitGPUCommandBuffer(commands);
		SDL.ReleaseGPUTransferBuffer(gpu, from.transfer_buffer);
		SDL.DestroySurface(surface);
		return out;
	}

	// ---- geometry and matrices, column after column ----

	/** 36 corners: position, normal, place in the picture. **/
	static function cubeVertices():Array<Float> {
		final out:Array<Float> = [];
		for (axis in 0...3)
			for (side in [-1.0, 1.0])
				for (corner in [[-1, -1], [1, -1], [1, 1], [-1, -1], [1, 1], [-1, 1]]) {
					final position = [0.0, 0.0, 0.0], normal = [0.0, 0.0, 0.0];
					position[axis] = normal[axis] = side;
					position[(axis + 1) % 3] = corner[0] * side; // counterclockwise from outside
					position[(axis + 2) % 3] = corner[1];
					for (v in position.concat(normal)) out.push(v);
					// the picture stands upright on the sides, and is not mirrored
					out.push(((axis == 0 ? -side * position[2] : axis == 2 ? side * position[0] : position[0]) + 1) / 2);
					out.push((1 - (axis == 1 ? -position[2] : position[1])) / 2);
				}
		return out;
	}

	static function multiply(a:Array<Float>, b:Array<Float>):Array<Float>
		return [for (column in 0...4) for (row in 0...4) {
			var sum = 0.0;
			for (i in 0...4) sum += a[i * 4 + row] * b[column * 4 + i];
			sum;
		}];

	static function perspective(angle:Float, aspect:Float, near:Float, far:Float):Array<Float> {
		final scale = 1 / Math.tan(angle / 2);
		return [scale / aspect, 0, 0, 0, 0, scale, 0, 0, 0, 0, far / (near - far), -1, 0, 0, near * far / (near - far), 0];
	}

	static function orthographic(half:Float, near:Float, far:Float):Array<Float>
		return [1 / half, 0, 0, 0, 0, 1 / half, 0, 0, 0, 0, 1 / (near - far), 0, 0, 0, near / (near - far), 1];

	static function lookAt(eye:Array<Float>, target:Array<Float>):Array<Float> {
		final back = normalize([for (i in 0...3) eye[i] - target[i]]);
		final right = normalize(cross([0, 1, 0], back)), up = cross(back, right);
		return [
			right[0], up[0], back[0], 0,
			right[1], up[1], back[1], 0,
			right[2], up[2], back[2], 0,
			-dot(right, eye), -dot(up, eye), -dot(back, eye), 1
		];
	}

	static function dot(a:Array<Float>, b:Array<Float>):Float
		return a[0] * b[0] + a[1] * b[1] + a[2] * b[2];

	static function cross(a:Array<Float>, b:Array<Float>):Array<Float>
		return [a[1] * b[2] - a[2] * b[1], a[2] * b[0] - a[0] * b[2], a[0] * b[1] - a[1] * b[0]];

	static function normalize(v:Array<Float>):Array<Float> {
		final length = Math.sqrt(dot(v, v));
		return [for (x in v) x / length];
	}
}
