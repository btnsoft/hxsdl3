import haxe.Int64;
import sdl3.*;

/**
	Fades the window through the colors of the color wheel with the GPU API. Each frame is one render pass that only
	clears the window, so this is also the smallest program that uses the API: no shaders and no buffers.
**/
class Main {
	static inline final SECONDS_PER_ROUND = 6;

	static function main() {
		SDL.SetAppMetadata("Example GPU Circular Color Fade", "1.0", "com.example.gpu-circular-color-fade");
		if (!SDL.Init(InitFlags.VIDEO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final window = SDL.CreateWindow("examples/gpu/circular-color-fade", 640, 480, WindowFlags.RESIZABLE);
		if (window == null)
			throw 'Couldn\'t create window: ${SDL.GetError()}';

		// We have no shaders, so any driver will do: say yes to all formats.
		final gpu = SDL.CreateGPUDevice(GPUShaderFormat.SPIRV | GPUShaderFormat.DXIL | GPUShaderFormat.MSL, false, null);
		if (gpu == null)
			throw 'Couldn\'t create GPU device: ${SDL.GetError()}';
		if (!SDL.ClaimWindowForGPUDevice(gpu, window))
			throw 'Couldn\'t claim the window: ${SDL.GetError()}';
		Sys.println('GPU driver: ${SDL.GetGPUDeviceDriver(gpu)}');

		final swapchain = new PtrRef();
		final target = new GPUColorTargetInfo();
		target.load_op = GPULoadOp.CLEAR;
		target.store_op = GPUStoreOp.STORE;
		target.clear_color.a = 1;

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event))
				if (event.type == EventType.QUIT)
					running = false;

			final commands = SDL.AcquireGPUCommandBuffer(gpu);
			if (commands == null)
				throw 'Couldn\'t acquire a command buffer: ${SDL.GetError()}';
			if (!SDL.WaitAndAcquireGPUSwapchainTexture(commands, window, swapchain, null, null))
				throw 'Couldn\'t acquire the swapchain texture: ${SDL.GetError()}';

			if (swapchain.value != null) { // there is no texture while the window is minimized.
				final hue = Int64.toInt(SDL.GetTicks()) / 1000 / SECONDS_PER_ROUND;
				target.texture = new GPUTexture(swapchain.value);
				target.clear_color.r = wheel(hue, 0);
				target.clear_color.g = wheel(hue, 1 / 3);
				target.clear_color.b = wheel(hue, 2 / 3);
				final pass = SDL.BeginGPURenderPass(commands, target, 1, null);
				SDL.EndGPURenderPass(pass);
			}
			SDL.SubmitGPUCommandBuffer(commands);
		}

		SDL.ReleaseWindowFromGPUDevice(gpu, window);
		SDL.DestroyGPUDevice(gpu);
		SDL.DestroyWindow(window);
		SDL.Quit();
	}

	/** One channel of a color of the color wheel. `hue` goes from 0 to 1 and around again. **/
	static function wheel(hue:Float, offset:Float):Float
		return 0.5 + 0.5 * Math.cos((hue - offset) * 2 * Math.PI);
}
