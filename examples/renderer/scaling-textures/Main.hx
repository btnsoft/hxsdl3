import haxe.Int64;
import haxe.io.Path;
import sdl3.*;

/**
	Draws a texture that grows and shrinks.

	Port of SDL's examples/renderer/09-scaling-textures (public domain).
**/
class Main {
	static inline final WINDOW_WIDTH = 640;
	static inline final WINDOW_HEIGHT = 480;

	static function main() {
		SDL.SetAppMetadata("Example Renderer Scaling Textures", "1.0", "com.example.renderer-scaling-textures");
		if (!SDL.Init(InitFlags.VIDEO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/renderer/scaling-textures", WINDOW_WIDTH, WINDOW_HEIGHT, WindowFlags.RESIZABLE, windowRef, rendererRef))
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

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event))
				if (event.type == EventType.QUIT)
					running = false;

			final now = Int64.toInt(SDL.GetTicks());

			// we'll have the texture grow and shrink over a few seconds.
			final direction = (now % 2000) >= 1000 ? 1 : -1;
			final scale = ((now % 1000) - 500) / 500 * direction;

			// as you can see from this, rendering draws over whatever was drawn before it.
			SDL.SetRenderDrawColor(renderer, 0, 0, 0, SDL.ALPHA_OPAQUE); // black, full alpha
			SDL.RenderClear(renderer); // start with a blank canvas.

			// center this one and make it grow and shrink.
			target.w = texture.w + texture.w * scale;
			target.h = texture.h + texture.h * scale;
			target.x = (WINDOW_WIDTH - target.w) / 2;
			target.y = (WINDOW_HEIGHT - target.h) / 2;
			SDL.RenderTexture(renderer, texture, null, target);

			SDL.RenderPresent(renderer); // put it all on the screen!
		}

		SDL.DestroyTexture(texture);
		SDL.Quit(); // this cleans up the window and the renderer, too.
	}
}
