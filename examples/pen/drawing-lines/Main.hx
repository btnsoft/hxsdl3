import sdl3.*;

/**
	Reads pen/stylus input and draws lines. Darker lines for harder pressure.

	SDL can track multiple pens, but for simplicity here, this assumes any pen input we see was from one device.

	Port of SDL's examples/pen/01-drawing-lines (public domain).
**/
class Main {
	static function main() {
		SDL.SetAppMetadata("Example Pen Drawing Lines", "1.0", "com.example.pen-drawing-lines");
		if (!SDL.Init(InitFlags.VIDEO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/pen/drawing-lines", 640, 480, 0, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final renderer = new Renderer(rendererRef.value);

		// we make a render target so we can draw lines to it and not have to record and redraw every pen stroke each frame.
		// Instead rendering a frame for us is a single texture draw.

		// make sure the render target matches output size (for hidpi displays, etc) so drawing matches the pen's position
		// on a tablet display.
		final w = new Int32Ref(), h = new Int32Ref();
		SDL.GetRenderOutputSize(renderer, w, h);
		final target = SDL.CreateTexture(renderer, PixelFormat.RGBA8888, TextureAccess.TARGET, w.value, h.value);
		if (target == null)
			throw 'Couldn\'t create render target: ${SDL.GetError()}';

		// just blank the render target to gray to start.
		SDL.SetRenderTarget(renderer, target);
		SDL.SetRenderDrawColor(renderer, 100, 100, 100, SDL.ALPHA_OPAQUE);
		SDL.RenderClear(renderer);
		SDL.SetRenderTarget(renderer, null);
		SDL.SetRenderDrawBlendMode(renderer, BlendMode.BLEND);

		var pressure = 0.0;
		var previousX = -1.0, previousY = -1.0;
		var tiltX = 0.0, tiltY = 0.0;

		final event = new Event();
		var running = true;
		while (running) {
			// There are several events that track the specific stages of pen activity, but we're only going to look for motion
			// and pressure, for simplicity.
			while (SDL.PollEvent(event)) switch (event.type : EventType) {
				case QUIT:
					running = false;
				case PEN_MOTION if (pressure > 0): // you can check for when the pen is touching, but this means it definitely is!
					if (previousX >= 0) { // only draw if we're moving while touching
						// draw with the alpha set to the pressure, so you effectively get a fainter line for lighter presses.
						SDL.SetRenderTarget(renderer, target);
						SDL.SetRenderDrawColorFloat(renderer, 0, 0, 0, pressure);
						SDL.RenderLine(renderer, previousX, previousY, event.pmotion.x, event.pmotion.y);
					}
					previousX = event.pmotion.x;
					previousY = event.pmotion.y;
				case PEN_MOTION:
					previousX = previousY = -1;
				case PEN_AXIS: switch (event.paxis.axis) {
					case PRESSURE: pressure = event.paxis.value; // remember new pressure for later draws.
					case XTILT: tiltX = event.paxis.value;
					case YTILT: tiltY = event.paxis.value;
					case _:
				}
				case _:
			}

			// make sure we're drawing to the window and not the render target
			SDL.SetRenderTarget(renderer, null);
			SDL.SetRenderDrawColor(renderer, 0, 0, 0, SDL.ALPHA_OPAQUE);
			SDL.RenderClear(renderer); // just in case.
			SDL.RenderTexture(renderer, target, null, null);
			SDL.RenderDebugText(renderer, 0, 8, 'Tilt: $tiltX $tiltY');
			SDL.RenderPresent(renderer);
		}

		SDL.DestroyTexture(target);
		SDL.Quit(); // this cleans up the window and the renderer, too.
	}
}
