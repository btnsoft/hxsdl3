import sdl3.*;

/**
	Draws some lines every frame.

	Port of SDL's examples/renderer/03-lines (public domain).
**/
class Main {
	static function main() {
		SDL.SetAppMetadata("Example Renderer Lines", "1.0", "com.example.renderer-lines");
		if (!SDL.Init(InitFlags.VIDEO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/renderer/lines", 640, 480, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final renderer = new Renderer(rendererRef.value);
		SDL.SetRenderLogicalPresentation(renderer, 640, 480, RendererLogicalPresentation.LETTERBOX);

		// Lines (line segments, really) are drawn in terms of points: a set of X and Y coordinates, one set for each
		// end of the line. (0, 0) is the top left of the window, and larger numbers go down and to the right. This
		// isn't how geometry works, but this is pretty standard in 2D graphics.
		final coordinates = [[100, 354], [220, 230], [140, 230], [320, 100], [500, 230], [420, 230], [540, 354], [400, 354], [100, 354]];
		final linePoints = new FPoint(coordinates.length);
		for (i => xy in coordinates) {
			linePoints.at(i).x = xy[0];
			linePoints.at(i).y = xy[1];
		}

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event))
				if (event.type == EventType.QUIT)
					running = false;

			// as you can see from this, rendering draws over whatever was drawn before it.
			SDL.SetRenderDrawColor(renderer, 100, 100, 100, SDL.ALPHA_OPAQUE); // grey, full alpha
			SDL.RenderClear(renderer); // start with a blank canvas.

			// You can draw lines, one at a time, like these brown ones...
			SDL.SetRenderDrawColor(renderer, 127, 49, 32, SDL.ALPHA_OPAQUE);
			SDL.RenderLine(renderer, 240, 450, 400, 450);
			SDL.RenderLine(renderer, 240, 356, 400, 356);
			SDL.RenderLine(renderer, 240, 356, 240, 450);
			SDL.RenderLine(renderer, 400, 356, 400, 450);

			// You can also draw a series of connected lines in a single batch...
			SDL.SetRenderDrawColor(renderer, 0, 255, 0, SDL.ALPHA_OPAQUE);
			SDL.RenderLines(renderer, linePoints, coordinates.length);

			// here's a bunch of lines drawn out from a center point in a circle.
			// we randomize the color of each line, so it functions as animation.
			for (i in 0...360) {
				final size = 30;
				final x = 320;
				final y = 95 - size / 2;
				final r = i * Math.PI / 180;
				SDL.SetRenderDrawColor(renderer, Std.random(256), Std.random(256), Std.random(256), SDL.ALPHA_OPAQUE);
				SDL.RenderLine(renderer, x, y, x + Math.cos(r) * size, y + Math.sin(r) * size);
			}

			SDL.RenderPresent(renderer); // put it all on the screen!
		}

		SDL.Quit(); // this cleans up the window and the renderer, too.
	}
}
