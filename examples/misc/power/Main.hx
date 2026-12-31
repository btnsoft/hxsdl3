import sdl3.*;

/**
	Reports power status (plugged in, battery level, etc).

	Port of SDL's examples/misc/01-power (public domain).
**/
class Main {
	static function main() {
		SDL.SetAppMetadata("Example Misc Power", "1.0", "com.example.misc-power");
		if (!SDL.Init(InitFlags.VIDEO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/misc/power", 640, 480, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final renderer = new Renderer(rendererRef.value);
		SDL.SetRenderLogicalPresentation(renderer, 640, 480, RendererLogicalPresentation.LETTERBOX);

		// the percentage bar dimensions.
		final frame = new FRect(), bar = new FRect();
		frame.x = bar.x = 100;
		frame.y = bar.y = 200;
		frame.w = 440;
		frame.h = bar.h = 80;
		final secondsRef = new Int32Ref(), percentRef = new Int32Ref();

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event))
				if (event.type == EventType.QUIT)
					running = false;

			// Query for battery info
			final state = SDL.GetPowerInfo(secondsRef, percentRef);
			final seconds = secondsRef.value, percent = percentRef.value;

			// We set up different drawing details for each power state, then run it all through the same drawing code.
			var background = [0, 0, 0]; // clear window to this color.
			var barColor = [0, 0, 0]; // draw the percentage bar in this color.
			var error = null;
			final message = switch (state) {
				case ERROR:
					error = "ERROR GETTING POWER STATE";
					background = [255, 0, 0]; // red background
					SDL.GetError();
				case ON_BATTERY:
					barColor = [255, 0, 0]; // draw in red
					"Running on battery.";
				case NO_BATTERY:
					background = [0, 50, 0]; // green background
					"Plugged in, no battery available.";
				case CHARGING:
					barColor = [0, 255, 255]; // draw in cyan
					"Charging.";
				case CHARGED:
					barColor = [0, 255, 0]; // draw in green
					"Charged.";
				case _: // in case this does something unexpected later, treat it as unknown.
					background = [50, 50, 50]; // grey background
					"Power state is unknown.";
			}

			SDL.SetRenderDrawColor(renderer, background[0], background[1], background[2], 255);
			SDL.RenderClear(renderer);

			if (percent >= 0) {
				final remaining = seconds < 0 ? "unknown time" : [Std.int(seconds / 3600), Std.int(seconds / 60) % 60, seconds % 60].map(twoDigits).join(":");
				bar.w = frame.w * percent / 100;
				SDL.SetRenderDrawColor(renderer, barColor[0], barColor[1], barColor[2], 255); // draw percent bar.
				SDL.RenderFillRect(renderer, bar);
				SDL.SetRenderDrawColor(renderer, 255, 255, 255, 255); // draw frame on top of bar.
				SDL.RenderRect(renderer, frame);
				// draw text about battery level
				drawCentered(renderer, frame, frame.y + frame.h + SDL.DEBUG_TEXT_FONT_CHARACTER_SIZE, 'Battery: $percent percent, $remaining remaining');
			}

			SDL.SetRenderDrawColor(renderer, 255, 255, 255, 255);
			drawCentered(renderer, frame, frame.y - SDL.DEBUG_TEXT_FONT_CHARACTER_SIZE * 2, message);
			if (error != null)
				drawCentered(renderer, frame, frame.y - SDL.DEBUG_TEXT_FONT_CHARACTER_SIZE * 4, error);

			// put the new rendering on the screen.
			SDL.RenderPresent(renderer);
		}

		SDL.Quit(); // this cleans up the window and the renderer, too.
	}

	static function twoDigits(value:Int):String
		return StringTools.lpad(Std.string(value), "0", 2);

	static function drawCentered(renderer:Renderer, frame:FRect, y:Float, text:String)
		SDL.RenderDebugText(renderer, frame.x + (frame.w - SDL.DEBUG_TEXT_FONT_CHARACTER_SIZE * text.length) / 2, y, text);
}
