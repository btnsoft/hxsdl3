import haxe.Int64;
import sdl3.*;

/**
	Clears the window to a different color every frame, so you get a window that smoothly fades between colors.

	Port of SDL's examples/renderer/01-clear (public domain).
**/
class Main {
	static function main() {
		SDL.SetAppMetadata("Example Renderer Clear", "1.0", "com.example.renderer-clear");
		if (!SDL.Init(InitFlags.VIDEO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/renderer/clear", 640, 480, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final renderer = new Renderer(rendererRef.value);
		SDL.SetRenderLogicalPresentation(renderer, 640, 480, RendererLogicalPresentation.LETTERBOX);

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event))
				if (event.type == EventType.QUIT)
					running = false;

			final now = Int64.toInt(SDL.GetTicks()) / 1000; // convert from milliseconds to seconds.
			// Choose the color for the frame we will draw. The sine wave trick makes it fade between colors smoothly.
			final red = 0.5 + 0.5 * Math.sin(now);
			final green = 0.5 + 0.5 * Math.sin(now + Math.PI * 2 / 3);
			final blue = 0.5 + 0.5 * Math.sin(now + Math.PI * 4 / 3);
			SDL.SetRenderDrawColorFloat(renderer, red, green, blue, SDL.ALPHA_OPAQUE_FLOAT); // new color, full alpha.

			SDL.RenderClear(renderer); // clear the window to the draw color.
			SDL.RenderPresent(renderer); // put the newly-cleared rendering on the screen.
		}

		SDL.Quit(); // this cleans up the window and the renderer, too.
	}
}
