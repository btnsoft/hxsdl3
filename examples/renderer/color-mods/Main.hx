import haxe.Int64;
import haxe.io.Path;
import sdl3.*;

/**
	Draws a texture a few times every frame, adjusting its color.

	Port of SDL's examples/renderer/11-color-mods (public domain).
**/
class Main {
	static inline final WINDOW_WIDTH = 640;
	static inline final WINDOW_HEIGHT = 480;

	static function main() {
		SDL.SetAppMetadata("Example Renderer Color Mods", "1.0", "com.example.renderer-color-mods");
		if (!SDL.Init(InitFlags.VIDEO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/renderer/color-mods", WINDOW_WIDTH, WINDOW_HEIGHT, WindowFlags.RESIZABLE, windowRef, rendererRef))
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

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event))
				if (event.type == EventType.QUIT)
					running = false;

			final now = Int64.toInt(SDL.GetTicks()) / 1000; // convert from milliseconds to seconds.
			// choose the modulation values for the center texture. The sine wave trick makes it fade between colors smoothly.
			final red = 0.5 + 0.5 * Math.sin(now);
			final green = 0.5 + 0.5 * Math.sin(now + Math.PI * 2 / 3);
			final blue = 0.5 + 0.5 * Math.sin(now + Math.PI * 4 / 3);

			// as you can see from this, rendering draws over whatever was drawn before it.
			SDL.SetRenderDrawColor(renderer, 0, 0, 0, SDL.ALPHA_OPAQUE); // black, full alpha
			SDL.RenderClear(renderer); // start with a blank canvas.

			// Just draw the static texture a few times. You can think of it like a stamp, there isn't a limit to the
			// number of times you can draw with it.

			// Color modulation multiplies each pixel's red, green, and blue intensities by the mod values, so multiplying
			// by 1 will leave a color intensity alone, 0 will shut off that color completely, etc.

			// top left; let's make this one blue!
			target.x = 0;
			target.y = 0;
			SDL.SetTextureColorModFloat(texture, 0, 0, 1); // kill all red and green.
			SDL.RenderTexture(renderer, texture, null, target);

			// center this one, and have it cycle through red/green/blue modulations.
			target.x = (WINDOW_WIDTH - target.w) / 2;
			target.y = (WINDOW_HEIGHT - target.h) / 2;
			SDL.SetTextureColorModFloat(texture, red, green, blue);
			SDL.RenderTexture(renderer, texture, null, target);

			// bottom right; let's make this one red!
			target.x = WINDOW_WIDTH - target.w;
			target.y = WINDOW_HEIGHT - target.h;
			SDL.SetTextureColorModFloat(texture, 1, 0, 0); // kill all green and blue.
			SDL.RenderTexture(renderer, texture, null, target);

			SDL.RenderPresent(renderer); // put it all on the screen!
		}

		SDL.DestroyTexture(texture);
		SDL.Quit(); // this cleans up the window and the renderer, too.
	}
}
