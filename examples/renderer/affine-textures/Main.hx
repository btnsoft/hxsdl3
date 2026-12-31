import haxe.Int64;
import haxe.io.Path;
import sdl3.*;

/**
	Draws a cube using affine-transformed textures every frame.

	Port of SDL's examples/renderer/19-affine-textures (public domain).
**/
class Main {
	static inline final WINDOW_WIDTH = 640;
	static inline final WINDOW_HEIGHT = 480;

	static function main() {
		SDL.SetAppMetadata("Example Renderer Affine Textures", "1.0", "com.example.renderer-affine-textures");
		if (!SDL.Init(InitFlags.VIDEO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/renderer/affine-textures", WINDOW_WIDTH, WINDOW_HEIGHT, WindowFlags.RESIZABLE, windowRef, rendererRef))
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

		final origin = new FPoint(), right = new FPoint(), down = new FPoint();

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event))
				if (event.type == EventType.QUIT)
					running = false;

			final x0 = 0.5 * WINDOW_WIDTH;
			final y0 = 0.5 * WINDOW_HEIGHT;
			final px = Math.min(WINDOW_WIDTH, WINDOW_HEIGHT) / Math.sqrt(3);

			// a rotation matrix: turn around the axis k once in 2 seconds.
			final now = Int64.toInt(SDL.GetTicks());
			final rad = (now % 2000) / 2000 * Math.PI * 2;
			final cos = Math.cos(rad), sin = Math.sin(rad);
			final k = [3 / Math.sqrt(50), 4 / Math.sqrt(50), 5 / Math.sqrt(50)];
			final mat = [
				cos + (1 - cos) * k[0] * k[0],
				-sin * k[2] + (1 - cos) * k[0] * k[1],
				sin * k[1] + (1 - cos) * k[0] * k[2],
				sin * k[2] + (1 - cos) * k[0] * k[1],
				cos + (1 - cos) * k[1] * k[1],
				-sin * k[0] + (1 - cos) * k[1] * k[2],
				-sin * k[1] + (1 - cos) * k[0] * k[2],
				sin * k[0] + (1 - cos) * k[1] * k[2],
				cos + (1 - cos) * k[2] * k[2]
			];

			// where the 8 corners of the cube are on the screen.
			final corners = [for (i in 0...8) {
				final x = i & 1 != 0 ? -0.5 : 0.5;
				final y = i & 2 != 0 ? -0.5 : 0.5;
				final z = i & 4 != 0 ? -0.5 : 0.5;
				{x: x0 + px * (mat[0] * x + mat[1] * y + mat[2] * z), y: y0 + px * (mat[3] * x + mat[4] * y + mat[5] * z)};
			}];

			SDL.SetRenderDrawColor(renderer, 0x42, 0x87, 0xf5, SDL.ALPHA_OPAQUE); // light blue background.
			SDL.RenderClear(renderer);

			for (i in 1...7) {
				final dir = 3 & (i & 4 != 0 ? ~i : i);
				final odd = (i & 1) ^ ((i & 2) >> 1) ^ ((i & 4) >> 2);
				if ((odd != 0 ? 1 : -1) * mat[5 + dir] > 0)
					continue; // this side of the cube faces away from us.
				var originIndex = 1 << ((dir - 1) % 3);
				var rightIndex = (1 << ((dir + odd) % 3)) | originIndex;
				var downIndex = (1 << ((dir + (odd ^ 1)) % 3)) | originIndex;
				if (odd == 0) {
					originIndex ^= 7;
					rightIndex ^= 7;
					downIndex ^= 7;
				}
				origin.x = corners[originIndex].x;
				origin.y = corners[originIndex].y;
				right.x = corners[rightIndex].x;
				right.y = corners[rightIndex].y;
				down.x = corners[downIndex].x;
				down.y = corners[downIndex].y;
				SDL.RenderTextureAffine(renderer, texture, null, origin, right, down);
			}

			SDL.RenderPresent(renderer);
		}

		SDL.DestroyTexture(texture);
		SDL.Quit(); // this cleans up the window and the renderer, too.
	}
}
