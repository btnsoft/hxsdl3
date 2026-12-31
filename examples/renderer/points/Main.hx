import haxe.Int64;
import sdl3.*;

/**
	Draws some moving points every frame.

	Port of SDL's examples/renderer/04-points (public domain).
**/
class Main {
	static inline final WINDOW_WIDTH = 640;
	static inline final WINDOW_HEIGHT = 480;

	static inline final POINT_COUNT = 500;
	static inline final MIN_PIXELS_PER_SECOND = 30; // move at least this many pixels per second.
	static inline final MAX_PIXELS_PER_SECOND = 60; // move this many pixels per second at most.

	static function main() {
		SDL.SetAppMetadata("Example Renderer Points", "1.0", "com.example.renderer-points");
		if (!SDL.Init(InitFlags.VIDEO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/renderer/points", WINDOW_WIDTH, WINDOW_HEIGHT, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final renderer = new Renderer(rendererRef.value);
		SDL.SetRenderLogicalPresentation(renderer, WINDOW_WIDTH, WINDOW_HEIGHT, RendererLogicalPresentation.LETTERBOX);

		// (track everything as parallel arrays instead of an array of objects, so we can pass the coordinates to the
		// renderer in a single function call.)

		// Points are plotted as a set of X and Y coordinates. (0, 0) is the top left of the window, and larger numbers
		// go down and to the right. This isn't how geometry works, but this is pretty standard in 2D graphics.
		final points = new FPoint(POINT_COUNT);
		final speeds = [for (_ in 0...POINT_COUNT) randomSpeed()];
		for (i in 0...POINT_COUNT) {
			points.at(i).x = Math.random() * WINDOW_WIDTH;
			points.at(i).y = Math.random() * WINDOW_HEIGHT;
		}

		var lastTime = SDL.GetTicks();

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event))
				if (event.type == EventType.QUIT)
					running = false;

			final now = SDL.GetTicks();
			final elapsed = Int64.toInt(now - lastTime) / 1000; // seconds since last iteration
			lastTime = now;

			// let's move all our points a little for a new frame.
			for (i in 0...POINT_COUNT) {
				final point = points.at(i);
				final distance = elapsed * speeds[i];
				point.x += distance;
				point.y += distance;
				if (point.x >= WINDOW_WIDTH || point.y >= WINDOW_HEIGHT) {
					// off the screen; restart it elsewhere!
					if (Std.random(2) == 0) {
						point.x = Math.random() * WINDOW_WIDTH;
						point.y = 0;
					} else {
						point.x = 0;
						point.y = Math.random() * WINDOW_HEIGHT;
					}
					speeds[i] = randomSpeed();
				}
			}

			// as you can see from this, rendering draws over whatever was drawn before it.
			SDL.SetRenderDrawColor(renderer, 0, 0, 0, SDL.ALPHA_OPAQUE); // black, full alpha
			SDL.RenderClear(renderer); // start with a blank canvas.
			SDL.SetRenderDrawColor(renderer, 255, 255, 255, SDL.ALPHA_OPAQUE); // white, full alpha
			SDL.RenderPoints(renderer, points, POINT_COUNT); // draw all the points!

			// You can also draw single points with SDL.RenderPoint(), but it's cheaper (sometimes significantly so) to do
			// them all at once.

			SDL.RenderPresent(renderer); // put it all on the screen!
		}

		SDL.Quit(); // this cleans up the window and the renderer, too.
	}

	static function randomSpeed():Float
		return MIN_PIXELS_PER_SECOND + Math.random() * (MAX_PIXELS_PER_SECOND - MIN_PIXELS_PER_SECOND);
}
