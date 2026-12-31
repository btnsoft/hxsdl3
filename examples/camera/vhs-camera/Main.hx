import haxe.Int64;
import sdl3.*;

/**
	Shows the camera like a worn video tape: few pixels, colors that run apart, noise, and a band of bad tracking.
**/
class Main {
	// The picture on the tape is small, and scaled up to the window.
	static inline final TAPE_WIDTH = 320;
	static inline final TAPE_HEIGHT = 240;
	static inline final STRIP = 2; // lines that move together

	static function main() {
		SDL.SetAppMetadata("Example VHS Camera", "1.0", "com.example.camera-vhs-camera");
		if (!SDL.Init(InitFlags.VIDEO | InitFlags.CAMERA))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/camera/vhs-camera", 640, 480, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final renderer = new Renderer(rendererRef.value);
		SDL.SetRenderLogicalPresentation(renderer, 640, 480, RendererLogicalPresentation.LETTERBOX);

		final countRef = new Int32Ref();
		final devices = SDL.GetCameras(countRef);
		if (devices == null)
			throw 'Couldn\'t enumerate camera devices: ${SDL.GetError()}';
		if (countRef.value == 0)
			throw "Couldn't find any camera devices! Please connect a camera and try again.";

		final camera = SDL.OpenCamera(devices.get(0), null); // just take the first thing we see in any format it wants.
		SDL.free(devices);
		if (camera == null)
			throw 'Couldn\'t open camera: ${SDL.GetError()}';

		final tape = SDL.CreateTexture(renderer, PixelFormat.RGBA8888, TextureAccess.TARGET, TAPE_WIDTH, TAPE_HEIGHT);
		if (tape == null)
			throw 'Couldn\'t create texture: ${SDL.GetError()}';
		SDL.SetTextureScaleMode(tape, ScaleMode.LINEAR);

		var picture:Texture = null;
		var frames = 0, fps = 0, lastCount = 0;
		final from = new FRect(), to = new FRect();

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event)) switch (event.type : EventType) {
				case QUIT:
					running = false;
				case CAMERA_DEVICE_DENIED:
					Sys.println("Camera use denied by user!");
					running = false;
				case _:
			}

			final now = Int64.toInt(SDL.GetTicks());

			final frame = SDL.AcquireCameraFrame(camera, null);
			if (frame != null) {
				if (picture == null) { // the size is known with the first frame.
					picture = SDL.CreateTexture(renderer, frame.format, TextureAccess.STREAMING, frame.w, frame.h);
					SDL.SetTextureBlendMode(picture, BlendMode.ADD);
				}
				SDL.UpdateTexture(picture, null, frame.pixels, frame.pitch);
				SDL.ReleaseCameraFrame(camera, frame);
				frames++; // of the camera, not of the window
			}
			if (now - lastCount >= 1000) {
				fps = frames;
				frames = 0;
				lastCount = now;
			}

			// Record: red, green and blue are drawn one by one, a little apart from each other.
			SDL.SetRenderTarget(renderer, tape);
			SDL.SetRenderDrawColor(renderer, 14, 10, 24, SDL.ALPHA_OPAQUE);
			SDL.RenderClear(renderer);
			if (picture != null) {
				final drift = 2 + Math.sin(now / 700);
				for (channel in 0...3) {
					SDL.SetTextureColorMod(picture, channel == 0 ? 255 : 0, channel == 1 ? 230 : 0, channel == 2 ? 235 : 0);
					place(to, (1 - channel) * drift, 0, TAPE_WIDTH, TAPE_HEIGHT);
					SDL.RenderTexture(renderer, picture, null, to);
				}
			}

			// Noise: short white scratches.
			SDL.SetRenderDrawBlendMode(renderer, BlendMode.BLEND);
			for (_ in 0...60) {
				final x = Std.random(TAPE_WIDTH), y = Std.random(TAPE_HEIGHT);
				SDL.SetRenderDrawColor(renderer, 255, 255, 255, 20 + Std.random(70));
				SDL.RenderLine(renderer, x, y, x + Std.random(6), y);
			}
			SDL.SetRenderTarget(renderer, null);

			// Play: each strip of lines is a bit off to the side, and much more in the band that moves up the screen.
			SDL.SetRenderDrawColor(renderer, 0, 0, 0, SDL.ALPHA_OPAQUE);
			SDL.RenderClear(renderer);
			final band = TAPE_HEIGHT - (now / 25) % (TAPE_HEIGHT + 60);
			var y = 0;
			while (y < TAPE_HEIGHT) {
				var shift = Math.sin(now / 90 + y / 9) * 0.6;
				final inBand = y >= band && y < band + 14;
				if (inBand)
					shift += 6 + Math.random() * 10;
				place(from, 0, y, TAPE_WIDTH, STRIP);
				place(to, shift * 2, y * 2, TAPE_WIDTH * 2, STRIP * 2);
				SDL.RenderTexture(renderer, tape, from, to);
				if (inBand) {
					SDL.SetRenderDrawColor(renderer, 255, 255, 255, Std.random(110));
					SDL.RenderFillRect(renderer, to);
				}
				y += STRIP;
			}

			// Scanlines: every other line of the window is darker.
			SDL.SetRenderDrawColor(renderer, 0, 0, 0, 70);
			for (line in 0...TAPE_HEIGHT)
				SDL.RenderLine(renderer, 0, line * 2, TAPE_WIDTH * 2, line * 2);

			// What the recorder writes over it.
			SDL.SetRenderDrawColor(renderer, 255, 255, 255, SDL.ALPHA_OPAQUE);
			SDL.SetRenderScale(renderer, 2, 2);
			final seconds = Std.int(now / 1000);
			SDL.RenderDebugText(renderer, 16, 16, 'SP ${twoDigits(Std.int(seconds / 60))}:${twoDigits(seconds % 60)}');
			SDL.RenderDebugText(renderer, 16, TAPE_HEIGHT - 24, '$fps FPS');
			if (now % 1000 < 600) {
				SDL.SetRenderDrawColor(renderer, 255, 40, 40, SDL.ALPHA_OPAQUE);
				SDL.RenderDebugText(renderer, TAPE_WIDTH - 40, 16, "REC");
			}
			SDL.SetRenderScale(renderer, 1, 1);
			SDL.RenderPresent(renderer);
		}

		SDL.CloseCamera(camera);
		SDL.Quit(); // this cleans up the window and the renderer, too.
	}

	static function place(rect:FRect, x:Float, y:Float, w:Float, h:Float) {
		rect.x = x;
		rect.y = y;
		rect.w = w;
		rect.h = h;
	}

	static function twoDigits(value:Int):String
		return StringTools.lpad(Std.string(value), "0", 2);
}
