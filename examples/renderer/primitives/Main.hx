import sdl3.*;

/**
	Draws some lines, rectangles and points every frame.

	Port of SDL's examples/renderer/02-primitives (public domain).
**/
class Main {
	static inline final POINT_COUNT = 500;

	static function main() {
		SDL.SetAppMetadata("Example Renderer Primitives", "1.0", "com.example.renderer-primitives");
		if (!SDL.Init(InitFlags.VIDEO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/renderer/primitives", 640, 480, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final renderer = new Renderer(rendererRef.value);
		SDL.SetRenderLogicalPresentation(renderer, 640, 480, RendererLogicalPresentation.LETTERBOX);

		// set up some random points
		final points = new FPoint(POINT_COUNT);
		for (i in 0...POINT_COUNT) {
			points.at(i).x = Math.random() * 440 + 100;
			points.at(i).y = Math.random() * 280 + 100;
		}
		final rect = new FRect();

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event))
				if (event.type == EventType.QUIT)
					running = false;

			// as you can see from this, rendering draws over whatever was drawn before it.
			SDL.SetRenderDrawColor(renderer, 33, 33, 33, SDL.ALPHA_OPAQUE); // dark gray, full alpha
			SDL.RenderClear(renderer); // start with a blank canvas.

			// draw a filled rectangle in the middle of the canvas.
			SDL.SetRenderDrawColor(renderer, 0, 0, 255, SDL.ALPHA_OPAQUE); // blue, full alpha
			rect.x = rect.y = 100;
			rect.w = 440;
			rect.h = 280;
			SDL.RenderFillRect(renderer, rect);

			// draw some points across the canvas.
			SDL.SetRenderDrawColor(renderer, 255, 0, 0, SDL.ALPHA_OPAQUE); // red, full alpha
			SDL.RenderPoints(renderer, points, POINT_COUNT);

			// draw an unfilled rectangle in-set a little bit.
			SDL.SetRenderDrawColor(renderer, 0, 255, 0, SDL.ALPHA_OPAQUE); // green, full alpha
			rect.x += 30;
			rect.y += 30;
			rect.w -= 60;
			rect.h -= 60;
			SDL.RenderRect(renderer, rect);

			// draw two lines in an X across the whole canvas.
			SDL.SetRenderDrawColor(renderer, 255, 255, 0, SDL.ALPHA_OPAQUE); // yellow, full alpha
			SDL.RenderLine(renderer, 0, 0, 640, 480);
			SDL.RenderLine(renderer, 0, 480, 640, 0);

			SDL.RenderPresent(renderer); // put it all on the screen!
		}

		SDL.Quit(); // this cleans up the window and the renderer, too.
	}
}
