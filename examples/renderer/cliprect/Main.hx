import haxe.Int64;
import haxe.io.Path;
import sdl3.*;

/**
	Draws a scene every frame, while sliding around a clipping rectangle.
	The actual new magic in here is SDL.SetRenderClipRect().

	Port of SDL's examples/renderer/15-cliprect (public domain).
**/
class Main {
	static inline final WINDOW_WIDTH = 640;
	static inline final WINDOW_HEIGHT = 480;

	static inline final CLIPRECT_SIZE = 250;
	static inline final CLIPRECT_SPEED = 200; // pixels per second

	static function main() {
		SDL.SetAppMetadata("Example Renderer Clipping Rectangle", "1.0", "com.example.renderer-cliprect");
		if (!SDL.Init(InitFlags.VIDEO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/renderer/cliprect", WINDOW_WIDTH, WINDOW_HEIGHT, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final renderer = new Renderer(rendererRef.value);
		SDL.SetRenderLogicalPresentation(renderer, WINDOW_WIDTH, WINDOW_HEIGHT, RendererLogicalPresentation.LETTERBOX);

		// Textures are pixel data that we upload to the video hardware for fast drawing. Lots of 2D engines refer to
		// these as "sprites." We'll do a static texture (upload once, draw many times) with data from a .png file.

		// Surface is pixel data the CPU can access. Texture is pixel data the GPU can access. Load a .png into a
		// surface, move it to a texture from there. The file is next to the program. (SDL.GetBasePath() is the
		// folder of the executable, and on HashLink that is the `hl` program.)
		final surface = SDL.LoadPNG(Path.join([Path.directory(Sys.programPath()), "sample.png"]));
		if (surface == null)
			throw 'Couldn\'t load png: ${SDL.GetError()}';
		final texture = SDL.CreateTextureFromSurface(renderer, surface);
		if (texture == null)
			throw 'Couldn\'t create static texture: ${SDL.GetError()}';
		SDL.DestroySurface(surface); // done with this, the texture has a copy of the pixels now.

		final cliprect = new Rect();
		cliprect.w = cliprect.h = CLIPRECT_SIZE;
		var x = 0.0, y = 0.0; // the position of the clipping rectangle
		var directionX = 1, directionY = 1;
		var lastTime = SDL.GetTicks();

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event))
				if (event.type == EventType.QUIT)
					running = false;

			final now = SDL.GetTicks();
			final elapsed = Int64.toInt(now - lastTime) / 1000; // seconds since last iteration
			final distance = elapsed * CLIPRECT_SPEED;
			lastTime = now;

			// Set a new clipping rectangle position
			x += distance * directionX;
			if (x < -CLIPRECT_SIZE) {
				x = -CLIPRECT_SIZE;
				directionX = 1;
			} else if (x >= WINDOW_WIDTH) {
				x = WINDOW_WIDTH - 1;
				directionX = -1;
			}
			y += distance * directionY;
			if (y < -CLIPRECT_SIZE) {
				y = -CLIPRECT_SIZE;
				directionY = 1;
			} else if (y >= WINDOW_HEIGHT) {
				y = WINDOW_HEIGHT - 1;
				directionY = -1;
			}
			cliprect.x = Math.round(x);
			cliprect.y = Math.round(y);
			SDL.SetRenderClipRect(renderer, cliprect);

			// okay, now draw!

			// Note that SDL.RenderClear is _not_ affected by the clipping rectangle!
			SDL.SetRenderDrawColor(renderer, 33, 33, 33, SDL.ALPHA_OPAQUE); // grey, full alpha
			SDL.RenderClear(renderer); // start with a blank canvas.

			// stretch the texture across the entire window. Only the piece in the clipping rectangle will actually render,
			// though!
			SDL.RenderTexture(renderer, texture, null, null);

			SDL.RenderPresent(renderer); // put it all on the screen!
		}

		SDL.DestroyTexture(texture);
		SDL.Quit(); // this cleans up the window and the renderer, too.
	}
}
