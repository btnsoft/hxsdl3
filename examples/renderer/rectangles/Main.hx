import haxe.Int64;
import sdl3.*;

/**
	Draws some rectangles every frame.

	Port of SDL's examples/renderer/05-rectangles (public domain).
**/
class Main {
	static inline final WINDOW_WIDTH = 640;
	static inline final WINDOW_HEIGHT = 480;

	static inline final RECT_COUNT = 16;

	static function main() {
		SDL.SetAppMetadata("Example Renderer Rectangles", "1.0", "com.example.renderer-rectangles");
		if (!SDL.Init(InitFlags.VIDEO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/renderer/rectangles", WINDOW_WIDTH, WINDOW_HEIGHT, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final renderer = new Renderer(rendererRef.value);
		SDL.SetRenderLogicalPresentation(renderer, WINDOW_WIDTH, WINDOW_HEIGHT, RendererLogicalPresentation.LETTERBOX);

		final rects = new FRect(RECT_COUNT);

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event))
				if (event.type == EventType.QUIT)
					running = false;

			final now = Int64.toInt(SDL.GetTicks());

			// we'll have the rectangles grow and shrink over a few seconds.
			final direction = (now % 2000) >= 1000 ? 1 : -1;
			final scale = ((now % 1000) - 500) / 500 * direction;

			// as you can see from this, rendering draws over whatever was drawn before it.
			SDL.SetRenderDrawColor(renderer, 0, 0, 0, SDL.ALPHA_OPAQUE); // black, full alpha
			SDL.RenderClear(renderer); // start with a blank canvas.

			// Rectangles are comprised of a set of X and Y coordinates, plus width and height. (0, 0) is the top left of
			// the window, and larger numbers go down and to the right. This isn't how geometry works, but this is pretty
			// standard in 2D graphics.

			// Let's draw a single rectangle (square, really). An array of structs can be used as its first element.
			rects.x = rects.y = 100;
			rects.w = rects.h = 100 + 100 * scale;
			SDL.SetRenderDrawColor(renderer, 255, 0, 0, SDL.ALPHA_OPAQUE); // red, full alpha
			SDL.RenderRect(renderer, rects);

			// Now let's draw several rectangles with one function call.
			for (i in 0...3) {
				final rect = rects.at(i);
				final size = (i + 1) * 50;
				rect.w = rect.h = size + size * scale;
				rect.x = (WINDOW_WIDTH - rect.w) / 2; // center it.
				rect.y = (WINDOW_HEIGHT - rect.h) / 2; // center it.
			}
			SDL.SetRenderDrawColor(renderer, 0, 255, 0, SDL.ALPHA_OPAQUE); // green, full alpha
			SDL.RenderRects(renderer, rects, 3); // draw three rectangles at once

			// those were rectangle _outlines_, really. You can also draw _filled_ rectangles!
			rects.x = 400;
			rects.y = 50;
			rects.w = 100 + 100 * scale;
			rects.h = 50 + 50 * scale;
			SDL.SetRenderDrawColor(renderer, 0, 0, 255, SDL.ALPHA_OPAQUE); // blue, full alpha
			SDL.RenderFillRect(renderer, rects);

			// ...and also fill a bunch of rectangles at once...
			for (i in 0...RECT_COUNT) {
				final rect = rects.at(i);
				rect.w = WINDOW_WIDTH / RECT_COUNT;
				rect.h = i * 8;
				rect.x = i * rect.w;
				rect.y = WINDOW_HEIGHT - rect.h;
			}
			SDL.SetRenderDrawColor(renderer, 255, 255, 255, SDL.ALPHA_OPAQUE); // white, full alpha
			SDL.RenderFillRects(renderer, rects, RECT_COUNT);

			SDL.RenderPresent(renderer); // put it all on the screen!
		}

		SDL.Quit(); // this cleans up the window and the renderer, too.
	}
}
