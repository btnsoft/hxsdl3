import haxe.Int64;
import sdl3.*;

/**
	Fades the window through the colors of the color wheel, once every six seconds. The time comes from the performance
	counter, so the speed doesn't depend on the frame rate.
**/
class Main {
	static inline final SECONDS_PER_ROUND = 6;

	static function main() {
		SDL.SetAppMetadata("Example Circular Color Fade", "1.0", "com.example.basics-circular-color-fade");
		if (!SDL.Init(InitFlags.VIDEO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/basics/circular-color-fade", 640, 480, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final renderer = new Renderer(rendererRef.value);

		final frequency = SDL.GetPerformanceFrequency(); // counts per second
		var last = SDL.GetPerformanceCounter();
		var hue = 0.0;

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event))
				if (event.type == EventType.QUIT)
					running = false;

			final now = SDL.GetPerformanceCounter();
			final seconds = Int64.toInt((now - last) * 1000000 / frequency) / 1000000;
			last = now;
			hue = (hue + seconds / SECONDS_PER_ROUND) % 1;

			// red, green and blue are a third of the wheel apart.
			SDL.SetRenderDrawColorFloat(renderer, wheel(hue, 0), wheel(hue, 1 / 3), wheel(hue, 2 / 3), SDL.ALPHA_OPAQUE_FLOAT);
			SDL.RenderClear(renderer);
			SDL.RenderPresent(renderer);
		}

		SDL.Quit(); // this cleans up the window and the renderer, too.
	}

	/** One channel of a color of the color wheel. `hue` goes from 0 to 1 and around again. **/
	static function wheel(hue:Float, offset:Float):Float
		return 0.5 + 0.5 * Math.cos((hue - offset) * 2 * Math.PI);
}
