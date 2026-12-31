import haxe.Int64;
import sdl3.*;

/**
	Changes the pixels of a streaming texture every frame and draws it.

	Port of SDL's examples/renderer/07-streaming-textures (public domain).
**/
class Main {
	static inline final WINDOW_WIDTH = 640;
	static inline final WINDOW_HEIGHT = 480;

	static inline final TEXTURE_SIZE = 150;

	static function main() {
		SDL.SetAppMetadata("Example Renderer Streaming Textures", "1.0", "com.example.renderer-streaming-textures");
		if (!SDL.Init(InitFlags.VIDEO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/renderer/streaming-textures", WINDOW_WIDTH, WINDOW_HEIGHT, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final renderer = new Renderer(rendererRef.value);
		SDL.SetRenderLogicalPresentation(renderer, WINDOW_WIDTH, WINDOW_HEIGHT, RendererLogicalPresentation.LETTERBOX);

		final texture = SDL.CreateTexture(renderer, PixelFormat.RGBA8888, TextureAccess.STREAMING, TEXTURE_SIZE, TEXTURE_SIZE);
		if (texture == null)
			throw 'Couldn\'t create streaming texture: ${SDL.GetError()}';

		final surfaceRef = new PtrRef();
		final strip = new Rect();
		final target = new FRect();

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event))
				if (event.type == EventType.QUIT)
					running = false;

			final now = Int64.toInt(SDL.GetTicks());

			// we'll have some color move around over a few seconds.
			final direction = (now % 2000) >= 1000 ? 1 : -1;
			final scale = ((now % 1000) - 500) / 500 * direction;

			// To update a streaming texture, you need to lock it first. This gets you access to the pixels. Note that this
			// is considered a _write-only_ operation: the buffer you get from locking might not actually have the existing
			// contents of the texture, and you have to write to every locked pixel!

			// You can use SDL.LockTexture() to get an array of raw pixels, but we're going to use SDL.LockTextureToSurface()
			// here, because it wraps that array in a temporary Surface, letting us use the surface drawing functions
			// instead of lighting up individual pixels.
			if (SDL.LockTextureToSurface(texture, null, surfaceRef)) {
				final surface = Mem.wrap(new Surface(0), surfaceRef.value);
				SDL.FillSurfaceRect(surface, null, SDL.MapSurfaceRGB(surface, 0, 0, 0)); // make the whole surface black
				strip.w = TEXTURE_SIZE;
				strip.h = Std.int(TEXTURE_SIZE / 10);
				strip.x = 0;
				strip.y = Std.int((TEXTURE_SIZE - strip.h) * ((scale + 1) / 2));
				SDL.FillSurfaceRect(surface, strip, SDL.MapSurfaceRGB(surface, 0, 255, 0)); // make a strip of the surface green
				SDL.UnlockTexture(texture); // upload the changes (and frees the temporary surface)!
			}

			// as you can see from this, rendering draws over whatever was drawn before it.
			SDL.SetRenderDrawColor(renderer, 66, 66, 66, SDL.ALPHA_OPAQUE); // grey, full alpha
			SDL.RenderClear(renderer); // start with a blank canvas.

			// Center this one. It'll draw the latest version of the texture we drew while it was locked.
			target.x = (WINDOW_WIDTH - TEXTURE_SIZE) / 2;
			target.y = (WINDOW_HEIGHT - TEXTURE_SIZE) / 2;
			target.w = target.h = TEXTURE_SIZE;
			SDL.RenderTexture(renderer, texture, null, target);

			SDL.RenderPresent(renderer); // put it all on the screen!
		}

		SDL.DestroyTexture(texture);
		SDL.Quit(); // this cleans up the window and the renderer, too.
	}
}
