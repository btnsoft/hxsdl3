import haxe.io.Path;
import sdl3.*;

/**
	Draws a texture a few times every frame, adjusting the viewport.

	Port of SDL's examples/renderer/14-viewport (public domain).
**/
class Main {
	static inline final WINDOW_WIDTH = 640;
	static inline final WINDOW_HEIGHT = 480;

	static function main() {
		SDL.SetAppMetadata("Example Renderer Viewport", "1.0", "com.example.renderer-viewport");
		if (!SDL.Init(InitFlags.VIDEO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/renderer/viewport", WINDOW_WIDTH, WINDOW_HEIGHT, WindowFlags.RESIZABLE, windowRef, rendererRef))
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

		final target = new FRect();
		target.w = texture.w;
		target.h = texture.h;
		final viewport = new Rect();

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event))
				if (event.type == EventType.QUIT)
					running = false;

			// Setting a viewport has the effect of limiting the area that rendering can happen, and making coordinate (0, 0)
			// live somewhere else in the window. It does _not_ scale rendering to fit the viewport.

			// as you can see from this, rendering draws over whatever was drawn before it.
			SDL.SetRenderDrawColor(renderer, 0, 0, 0, SDL.ALPHA_OPAQUE); // black, full alpha
			SDL.RenderClear(renderer); // start with a blank canvas.

			// Draw once with the whole window as the viewport.
			SDL.SetRenderViewport(renderer, null); // null means "use the whole window"
			target.y = 0;
			SDL.RenderTexture(renderer, texture, null, target);

			// bottom right quarter of the window.
			viewport.x = Std.int(WINDOW_WIDTH / 2);
			viewport.y = Std.int(WINDOW_HEIGHT / 2);
			viewport.w = Std.int(WINDOW_WIDTH / 2);
			viewport.h = Std.int(WINDOW_HEIGHT / 2);
			SDL.SetRenderViewport(renderer, viewport);
			SDL.RenderTexture(renderer, texture, null, target);

			// bottom 20% of the window. Note it clips the width!
			viewport.x = 0;
			viewport.y = WINDOW_HEIGHT - Std.int(WINDOW_HEIGHT / 5);
			viewport.w = Std.int(WINDOW_WIDTH / 5);
			viewport.h = Std.int(WINDOW_HEIGHT / 5);
			SDL.SetRenderViewport(renderer, viewport);
			SDL.RenderTexture(renderer, texture, null, target);

			// what happens if you try to draw above the viewport? It should clip!
			viewport.x = 100;
			viewport.y = 200;
			viewport.w = WINDOW_WIDTH;
			viewport.h = WINDOW_HEIGHT;
			SDL.SetRenderViewport(renderer, viewport);
			target.y = -50;
			SDL.RenderTexture(renderer, texture, null, target);

			SDL.RenderPresent(renderer); // put it all on the screen!
		}

		SDL.DestroyTexture(texture);
		SDL.Quit(); // this cleans up the window and the renderer, too.
	}
}
