import haxe.Int64;
import haxe.io.Path;
import sdl3.*;

/**
	Draws a rotating texture, reads back the rendered pixels, converts them to black and white, and then draws the
	converted image to a corner of the screen.

	This isn't necessarily an efficient thing to do (in real life one might want to do this sort of thing with a
	render target), but it's a visual example of how to use SDL.RenderReadPixels().

	Port of SDL's examples/renderer/17-read-pixels (public domain).
**/
class Main {
	static inline final WINDOW_WIDTH = 640;
	static inline final WINDOW_HEIGHT = 480;

	static function main() {
		SDL.SetAppMetadata("Example Renderer Read Pixels", "1.0", "com.example.renderer-read-pixels");
		if (!SDL.Init(InitFlags.VIDEO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/renderer/read-pixels", WINDOW_WIDTH, WINDOW_HEIGHT, WindowFlags.RESIZABLE, windowRef, rendererRef))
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

		var converted:Texture = null;
		final target = new FRect();
		final center = new FPoint();

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event))
				if (event.type == EventType.QUIT)
					running = false;

			final now = Int64.toInt(SDL.GetTicks());

			// we'll have a texture rotate around over 2 seconds (2000 milliseconds). 360 degrees in a circle!
			final rotation = (now % 2000) / 2000 * 360;

			// as you can see from this, rendering draws over whatever was drawn before it.
			SDL.SetRenderDrawColor(renderer, 0, 0, 0, SDL.ALPHA_OPAQUE); // black, full alpha
			SDL.RenderClear(renderer); // start with a blank canvas.

			// Center this one, and draw it with some rotation so it spins!
			target.x = (WINDOW_WIDTH - texture.w) / 2;
			target.y = (WINDOW_HEIGHT - texture.h) / 2;
			target.w = texture.w;
			target.h = texture.h;
			// rotate it around the center of the texture; you can rotate it from a different point, too!
			center.x = texture.w / 2;
			center.y = texture.h / 2;
			SDL.RenderTextureRotated(renderer, texture, null, target, rotation, center, FlipMode.NONE);

			// this next whole thing is _super_ expensive. Seriously, don't do this in real life.

			// Download the pixels of what has just been rendered. This has to wait for the GPU to finish rendering it and
			// everything before it, and then make an expensive copy from the GPU to system RAM!
			var surface = SDL.RenderReadPixels(renderer, null);

			// This is also expensive, but easier: convert the pixels to a format we want.
			if (surface != null && surface.format != PixelFormat.RGBA8888 && surface.format != PixelFormat.BGRA8888) {
				final copy = SDL.ConvertSurface(surface, PixelFormat.RGBA8888);
				SDL.DestroySurface(surface);
				surface = copy;
			}

			if (surface != null) {
				// Rebuild the converted texture if the dimensions have changed (window resized, etc).
				if (converted == null || surface.w != converted.w || surface.h != converted.h) {
					if (converted != null)
						SDL.DestroyTexture(converted);
					converted = SDL.CreateTexture(renderer, PixelFormat.RGBA8888, TextureAccess.STREAMING, surface.w, surface.h);
					if (converted == null)
						throw 'Couldn\'t (re)create conversion texture: ${SDL.GetError()}';
				}

				// Turn each pixel into either black or white. This is a lousy technique but it works here. In real life,
				// something like Floyd-Steinberg dithering might work better:
				// https://en.wikipedia.org/wiki/Floyd%E2%80%93Steinberg_dithering
				final pixels = surface.pixels;
				for (y in 0...surface.h) {
					for (x in 0...surface.w) {
						final p = y * surface.pitch + x * 4;
						final average = (pixels.getU8(p + 1) + pixels.getU8(p + 2) + pixels.getU8(p + 3)) / 3;
						if (average == 0)
							pixels.setI32(p, 0xFF0000FF); // make pure black pixels red.
						else
							pixels.setI32(p, average > 50 ? 0xFFFFFFFF : 0x000000FF); // make everything else either black or white.
					}
				}

				// upload the processed pixels back into a texture.
				SDL.UpdateTexture(converted, null, pixels, surface.pitch);
				SDL.DestroySurface(surface);

				// draw the texture to the top-left of the screen.
				target.x = target.y = 0;
				target.w = WINDOW_WIDTH / 4;
				target.h = WINDOW_HEIGHT / 4;
				SDL.RenderTexture(renderer, converted, null, target);
			}

			SDL.RenderPresent(renderer); // put it all on the screen!
		}

		if (converted != null)
			SDL.DestroyTexture(converted);
		SDL.DestroyTexture(texture);
		SDL.Quit(); // this cleans up the window and the renderer, too.
	}
}
