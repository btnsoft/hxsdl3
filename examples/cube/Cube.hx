import sdl3.*;

/**
	A spinning cube drawn with SDL_GPU, straight on the SDL API.

	Left stick or arrow keys turn it, South or Space plays a tone, Escape quits. On a touch screen, drag and tap.
	With CUBE_SHOT=file.bmp it draws one frame without a window, saves it and quits.
**/
class Cube {
	static inline final WIDTH = 960;
	static inline final HEIGHT = 600;

	static function ok(result:Bool, what:String)
		if (!result) throw '$what: ${SDL.GetError()}';

	static function main() {
		final shot = Sys.getEnv("CUBE_SHOT");
		if (shot != null) SDL.SetHint(SDL.HINT_AUDIO_DRIVER, "dummy");
		ok(SDL.Init(InitFlags.VIDEO | InitFlags.AUDIO | InitFlags.GAMEPAD), "SDL_Init");
		final gpu = createDevice();
		ok(gpu != null, "SDL_CreateGPUDevice");
		Sys.println('GPU driver: ${SDL.GetGPUDeviceDriver(gpu)}');

		var window:Window = null, format = GPUTextureFormat.R8G8B8A8_UNORM;
		if (shot == null) {
			window = SDL.CreateWindow("hxsdl3 cube", WIDTH, HEIGHT, WindowFlags.RESIZABLE);
			ok(window != null, "SDL_CreateWindow");
			ok(SDL.ClaimWindowForGPUDevice(gpu, window), "SDL_ClaimWindowForGPUDevice");
			format = SDL.GetGPUSwapchainTextureFormat(gpu, window);
		}
		final pipeline = createPipeline(gpu, format);
		final vertices = createVertexBuffer(gpu);
		final tone = createTone();

		if (shot != null) {
			final target = createTexture(gpu, format, GPUTextureUsageFlags.COLOR_TARGET, WIDTH, HEIGHT);
			final depth = createTexture(gpu, DEPTH, GPUTextureUsageFlags.DEPTH_STENCIL_TARGET, WIDTH, HEIGHT);
			final commands = SDL.AcquireGPUCommandBuffer(gpu);
			draw(commands, target, depth, pipeline, vertices, transform(WIDTH / HEIGHT, 0.8, 0.6));
			save(gpu, commands, target, format, shot);
			for (texture in [target, depth]) SDL.ReleaseGPUTexture(gpu, texture);
		} else
			run(window, gpu, pipeline, vertices, tone);

		SDL.WaitForGPUIdle(gpu);
		SDL.DestroyAudioStream(tone.stream);
		SDL.ReleaseGPUBuffer(gpu, vertices);
		SDL.ReleaseGPUGraphicsPipeline(gpu, pipeline);
		if (window != null) SDL.ReleaseWindowFromGPUDevice(gpu, window);
		SDL.DestroyGPUDevice(gpu);
		if (window != null) SDL.DestroyWindow(window);
		SDL.Quit();
	}

	/** Like SDL.CreateGPUDevice, but without the features that many phones and tablets do not have. **/
	static function createDevice():GPUDevice {
		final props = SDL.CreateProperties();
		for (shaders in [SDL.PROP_GPU_DEVICE_CREATE_SHADERS_MSL_BOOLEAN, SDL.PROP_GPU_DEVICE_CREATE_SHADERS_DXIL_BOOLEAN,
			SDL.PROP_GPU_DEVICE_CREATE_SHADERS_SPIRV_BOOLEAN]) SDL.SetBooleanProperty(props, shaders, true);
		for (feature in [SDL.PROP_GPU_DEVICE_CREATE_FEATURE_CLIP_DISTANCE_BOOLEAN, SDL.PROP_GPU_DEVICE_CREATE_FEATURE_DEPTH_CLAMPING_BOOLEAN,
			SDL.PROP_GPU_DEVICE_CREATE_FEATURE_INDIRECT_DRAW_FIRST_INSTANCE_BOOLEAN, SDL.PROP_GPU_DEVICE_CREATE_FEATURE_ANISOTROPY_BOOLEAN])
			SDL.SetBooleanProperty(props, feature, false);
		final gpu = SDL.CreateGPUDeviceWithProperties(props);
		SDL.DestroyProperties(props);
		return gpu;
	}

	static function run(window:Window, gpu:GPUDevice, pipeline:GPUGraphicsPipeline, vertices:GPUBuffer, tone:Tone) {
		final event = new Event();
		final swapchain = new PtrRef(), width = new Int32Ref(), height = new Int32Ref();
		var depth:GPUTexture = null, depthWidth = 0, depthHeight = 0;
		var pad:Gamepad = null;
		var yaw = 0.8, pitch = 0.6;
		var last = SDL.GetTicks();

		while (true) {
			while (SDL.PollEvent(event)) switch (event.type : EventType) {
				case QUIT:
					return;
				case KEY_DOWN if (event.key.key == Keycode.ESCAPE):
					return;
				case KEY_DOWN if (event.key.key == Keycode.SPACE && !event.key.repeat):
					tone.play();
				case FINGER_DOWN:
					tone.play();
				case FINGER_MOTION:
					yaw += event.tfinger.dx * 4;
					pitch += event.tfinger.dy * 4;
				case GAMEPAD_BUTTON_DOWN if (event.gbutton.button == GamepadButton.SOUTH):
					tone.play();
				case GAMEPAD_ADDED if (pad == null):
					pad = SDL.OpenGamepad(event.gdevice.which);
				case GAMEPAD_REMOVED if (pad != null && event.gdevice.which == SDL.GetGamepadID(pad)):
					SDL.CloseGamepad(pad);
					pad = null;
				case _:
			}

			final now = SDL.GetTicks();
			final seconds = haxe.Int64.toInt(now - last) / 1000;
			last = now;
			final keys = SDL.GetKeyboardState(null);
			var x = axis(keys, Scancode.LEFT, Scancode.RIGHT);
			var y = axis(keys, Scancode.UP, Scancode.DOWN);
			if (pad != null) {
				x += SDL.GetGamepadAxis(pad, GamepadAxis.LEFTX) / 32768;
				y += SDL.GetGamepadAxis(pad, GamepadAxis.LEFTY) / 32768;
			}
			yaw += (0.6 + x * 3) * seconds;
			pitch += y * 3 * seconds;

			#if android
			// In the background there is no surface. SDL 3.4 crashes when it is asked for one twice (SDL issue 16878).
			if (SDL.GetPointerProperty(SDL.GetWindowProperties(window), SDL.PROP_WINDOW_ANDROID_WINDOW_POINTER, null) == null) {
				SDL.Delay(10);
				continue;
			}
			#end
			final commands = SDL.AcquireGPUCommandBuffer(gpu);
			ok(SDL.WaitAndAcquireGPUSwapchainTexture(commands, window, swapchain, width, height), "swapchain");
			final target = new GPUTexture(swapchain.value);
			if (target != null) {
				if (width.value != depthWidth || height.value != depthHeight) {
					if (depth != null) SDL.ReleaseGPUTexture(gpu, depth);
					depthWidth = width.value;
					depthHeight = height.value;
					depth = createTexture(gpu, DEPTH, GPUTextureUsageFlags.DEPTH_STENCIL_TARGET, depthWidth, depthHeight);
				}
				draw(commands, target, depth, pipeline, vertices, transform(depthWidth / depthHeight, yaw, pitch));
			}
			SDL.SubmitGPUCommandBuffer(commands);
		}
	}

	static function axis(keys:BoolRef, negative:Scancode, positive:Scancode):Float
		return (keys.get(positive) ? 1.0 : 0.0) - (keys.get(negative) ? 1.0 : 0.0);

	static function draw(commands:GPUCommandBuffer, target:GPUTexture, depth:GPUTexture, pipeline:GPUGraphicsPipeline, vertices:GPUBuffer,
			mvp:FloatRef) {
		final color = new GPUColorTargetInfo();
		color.texture = target;
		color.clear_color.r = 0.07;
		color.clear_color.g = 0.08;
		color.clear_color.b = 0.14;
		color.clear_color.a = 1;
		color.load_op = GPULoadOp.CLEAR;
		color.store_op = GPUStoreOp.STORE;
		final depthInfo = new GPUDepthStencilTargetInfo();
		depthInfo.texture = depth;
		depthInfo.clear_depth = 1;
		depthInfo.load_op = GPULoadOp.CLEAR;
		depthInfo.store_op = GPUStoreOp.DONT_CARE;
		final binding = new GPUBufferBinding();
		binding.buffer = vertices;

		final pass = SDL.BeginGPURenderPass(commands, color, 1, depthInfo);
		SDL.BindGPUGraphicsPipeline(pass, pipeline);
		SDL.BindGPUVertexBuffers(pass, 0, binding, 1);
		SDL.PushGPUVertexUniformData(commands, 0, mvp, 64);
		SDL.DrawGPUPrimitives(pass, 36, 1, 0, 0);
		SDL.EndGPURenderPass(pass);
	}

	// ---- resources ----

	static inline final DEPTH = GPUTextureFormat.D16_UNORM;

	static function loadShader(gpu:GPUDevice, name:String, stage:GPUShaderStage, uniforms:Int):GPUShader {
		// The formats that this GPU driver takes: MSL with Metal, DXIL with Direct3D 12, SPIR-V with Vulkan.
		final formats = SDL.GetGPUShaderFormats(gpu);
		final metal = formats.has(GPUShaderFormat.MSL), direct3d = formats.has(GPUShaderFormat.DXIL);
		final code = haxe.Resource.getBytes(name + (metal ? ".msl" : direct3d ? ".dxil" : ".spv"));
		final info = new GPUShaderCreateInfo();
		info.code = Mem.ofBytes(code).as(new UInt8Ref(0));
		info.code_size = code.length;
		info.entrypoint = metal ? "main0" : "main";
		info.format = metal ? GPUShaderFormat.MSL : direct3d ? GPUShaderFormat.DXIL : GPUShaderFormat.SPIRV;
		info.stage = stage;
		info.num_uniform_buffers = uniforms;
		final shader = SDL.CreateGPUShader(gpu, info);
		ok(shader != null, 'shader $name');
		return shader;
	}

	static function createPipeline(gpu:GPUDevice, format:GPUTextureFormat):GPUGraphicsPipeline {
		final vertex = loadShader(gpu, "cube.vert", GPUShaderStage.VERTEX, 1);
		final fragment = loadShader(gpu, "cube.frag", GPUShaderStage.FRAGMENT, 0);

		final buffer = new GPUVertexBufferDescription();
		buffer.pitch = 6 * 4;
		buffer.input_rate = GPUVertexInputRate.VERTEX;
		final attributes = new GPUVertexAttribute(2);
		for (i in 0...2) {
			final attribute = attributes.at(i);
			attribute.location = i;
			attribute.format = GPUVertexElementFormat.FLOAT3;
			attribute.offset = i * 3 * 4;
		}
		final color = new GPUColorTargetDescription();
		color.format = format;

		final info = new GPUGraphicsPipelineCreateInfo();
		info.vertex_shader = vertex;
		info.fragment_shader = fragment;
		info.primitive_type = GPUPrimitiveType.TRIANGLELIST;
		info.vertex_input_state.vertex_buffer_descriptions = buffer;
		info.vertex_input_state.num_vertex_buffers = 1;
		info.vertex_input_state.vertex_attributes = attributes;
		info.vertex_input_state.num_vertex_attributes = 2;
		info.depth_stencil_state.enable_depth_test = true;
		info.rasterizer_state.enable_depth_clip = true; // needed because the device has no depth clamping
		info.depth_stencil_state.enable_depth_write = true;
		info.depth_stencil_state.compare_op = GPUCompareOp.LESS;
		info.target_info.color_target_descriptions = color;
		info.target_info.num_color_targets = 1;
		info.target_info.depth_stencil_format = DEPTH;
		info.target_info.has_depth_stencil_target = true;
		final pipeline = SDL.CreateGPUGraphicsPipeline(gpu, info);
		ok(pipeline != null, "pipeline");
		SDL.ReleaseGPUShader(gpu, vertex);
		SDL.ReleaseGPUShader(gpu, fragment);
		return pipeline;
	}

	static function createTexture(gpu:GPUDevice, format:GPUTextureFormat, usage:GPUTextureUsageFlags, width:Int, height:Int):GPUTexture {
		final info = new GPUTextureCreateInfo();
		info.type = GPUTextureType._2D;
		info.format = format;
		info.usage = usage;
		info.width = width;
		info.height = height;
		info.layer_count_or_depth = 1;
		info.num_levels = 1;
		final texture = SDL.CreateGPUTexture(gpu, info);
		ok(texture != null, "texture");
		return texture;
	}

	static function createVertexBuffer(gpu:GPUDevice):GPUBuffer {
		final data = FloatRef.of(cube());
		final info = new GPUBufferCreateInfo();
		info.usage = GPUBufferUsageFlags.VERTEX;
		info.size = 36 * 6 * 4;
		final buffer = SDL.CreateGPUBuffer(gpu, info);
		final transferInfo = new GPUTransferBufferCreateInfo();
		transferInfo.usage = GPUTransferBufferUsage.UPLOAD;
		transferInfo.size = info.size;
		final transfer = SDL.CreateGPUTransferBuffer(gpu, transferInfo);
		SDL.MapGPUTransferBuffer(gpu, transfer, false).copyFrom(data, info.size);
		SDL.UnmapGPUTransferBuffer(gpu, transfer);

		final from = new GPUTransferBufferLocation();
		from.transfer_buffer = transfer;
		final to = new GPUBufferRegion();
		to.buffer = buffer;
		to.size = info.size;
		final commands = SDL.AcquireGPUCommandBuffer(gpu);
		final pass = SDL.BeginGPUCopyPass(commands);
		SDL.UploadToGPUBuffer(pass, from, to, false);
		SDL.EndGPUCopyPass(pass);
		ok(SDL.SubmitGPUCommandBuffer(commands), "upload");
		SDL.ReleaseGPUTransferBuffer(gpu, transfer);
		return buffer;
	}

	static function save(gpu:GPUDevice, commands:GPUCommandBuffer, texture:GPUTexture, format:GPUTextureFormat, path:String) {
		final info = new GPUTransferBufferCreateInfo();
		info.usage = GPUTransferBufferUsage.DOWNLOAD;
		info.size = WIDTH * HEIGHT * 4;
		final transfer = SDL.CreateGPUTransferBuffer(gpu, info);
		final from = new GPUTextureRegion();
		from.texture = texture;
		from.w = WIDTH;
		from.h = HEIGHT;
		from.d = 1;
		final to = new GPUTextureTransferInfo();
		to.transfer_buffer = transfer;
		final pass = SDL.BeginGPUCopyPass(commands);
		SDL.DownloadFromGPUTexture(pass, from, to);
		SDL.EndGPUCopyPass(pass);
		final fence = SDL.SubmitGPUCommandBufferAndAcquireFence(commands);
		ok(SDL.WaitForGPUFences(gpu, true, PtrRef.of([fence.ptr]), 1), "fence");
		SDL.ReleaseGPUFence(gpu, fence);
		final pixels = SDL.MapGPUTransferBuffer(gpu, transfer, false);
		final surface = SDL.CreateSurfaceFrom(WIDTH, HEIGHT, SDL.GetPixelFormatFromGPUTextureFormat(format), pixels, WIDTH * 4);
		ok(SDL.SaveBMP(surface, path), "SDL_SaveBMP");
		SDL.DestroySurface(surface);
		SDL.UnmapGPUTransferBuffer(gpu, transfer);
		SDL.ReleaseGPUTransferBuffer(gpu, transfer);
	}

	static function createTone():Tone {
		final spec = new AudioSpec();
		spec.format = AudioFormat.F32LE;
		spec.channels = 1;
		spec.freq = 48000;
		final stream = SDL.OpenAudioDeviceStream(SDL.AUDIO_DEVICE_DEFAULT_PLAYBACK, spec);
		ok(stream != null, "audio");
		ok(SDL.ResumeAudioStreamDevice(stream), "audio");
		return new Tone(stream);
	}

	// ---- math ----

	/** 36 vertices: position, color. **/
	static function cube():Array<Float> {
		final colors = [[0.95, 0.35, 0.25], [0.2, 0.7, 0.95], [0.98, 0.78, 0.2], [0.35, 0.85, 0.45], [0.7, 0.4, 0.95], [0.98, 0.55, 0.75]];
		final out = [];
		for (face in 0...6) {
			final axis = face >> 1, side = face & 1 == 0 ? 1.0 : -1.0;
			for (corner in [[-1, -1], [1, -1], [1, 1], [-1, -1], [1, 1], [-1, 1]]) {
				final p = [0.0, 0.0, 0.0];
				p[axis] = side;
				p[(axis + 1) % 3] = corner[0];
				p[(axis + 2) % 3] = corner[1];
				for (v in p.concat(colors[face])) out.push(v);
			}
		}
		return out;
	}

	/** Column-major projection * translation * rotation. **/
	static function transform(aspect:Float, yaw:Float, pitch:Float):FloatRef {
		final cy = Math.cos(yaw), sy = Math.sin(yaw), cp = Math.cos(pitch), sp = Math.sin(pitch);
		final f = 1 / Math.tan(0.45), near = 0.1, far = 100.0, distance = 6.0;
		final rows = [[cy, 0, sy], [sp * sy, cp, -sp * cy], [-cp * sy, sp, cp * cy]];
		final a = far / (near - far), b = near * far / (near - far);
		final out = new FloatRef(16);
		for (column in 0...3) {
			out.set(column * 4, rows[0][column] * f / aspect);
			out.set(column * 4 + 1, rows[1][column] * f);
			out.set(column * 4 + 2, rows[2][column] * a);
			out.set(column * 4 + 3, -rows[2][column]);
		}
		out.set(14, -distance * a + b);
		out.set(15, distance);
		return out;
	}
}

private class Tone {
	public final stream:AudioStream;

	final samples = new FloatRef(LENGTH);

	static inline final LENGTH = 12000;

	public function new(stream:AudioStream) {
		this.stream = stream;
		for (i in 0...LENGTH)
			samples.set(i, Math.sin(i * 2 * Math.PI * 440 / 48000) * 0.15 * (1 - i / LENGTH));
	}

	public function play() {
		SDL.ClearAudioStream(stream);
		SDL.PutAudioStreamData(stream, samples, LENGTH * 4);
	}
}
