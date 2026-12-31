import sdl3.*;

/**
	Shakes a gamepad: the triggers set how strong its two motors run, and the south button shakes the triggers
	themselves, if they have motors.
**/
class Main {
	static function main() {
		SDL.SetAppMetadata("Example Input Gamepad Rumble", "1.0", "com.example.input-gamepad-rumble");
		if (!SDL.Init(InitFlags.VIDEO | InitFlags.GAMEPAD))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/input/gamepad-rumble", 640, 480, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final renderer = new Renderer(rendererRef.value);
		SDL.SetRenderLogicalPresentation(renderer, 640, 480, RendererLogicalPresentation.LETTERBOX);

		var gamepad:Gamepad = null;
		final bar = new FRect();

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event)) switch (event.type : EventType) {
				case QUIT:
					running = false;
				case GAMEPAD_ADDED if (gamepad == null):
					gamepad = SDL.OpenGamepad(event.gdevice.which);
				case GAMEPAD_REMOVED if (gamepad != null && SDL.GetGamepadID(gamepad) == event.gdevice.which):
					SDL.CloseGamepad(gamepad);
					gamepad = null;
				case GAMEPAD_BUTTON_DOWN if (gamepad != null && event.gbutton.button == GamepadButton.SOUTH):
					SDL.RumbleGamepadTriggers(gamepad, 0xffff, 0xffff, 300);
				case _:
			}

			SDL.SetRenderDrawColor(renderer, 0, 0, 0, SDL.ALPHA_OPAQUE);
			SDL.RenderClear(renderer);
			SDL.SetRenderDrawColor(renderer, 255, 255, 255, SDL.ALPHA_OPAQUE);
			if (gamepad == null) {
				SDL.RenderDebugText(renderer, 40, 40, "Plug in a gamepad, please.");
			} else {
				// the axes go to 32767, the strength of a motor to 65535.
				final low = SDL.GetGamepadAxis(gamepad, GamepadAxis.LEFT_TRIGGER) * 2;
				final high = SDL.GetGamepadAxis(gamepad, GamepadAxis.RIGHT_TRIGGER) * 2;

				// A rumble ends by itself after the given time (here 100 milliseconds), so each frame asks for a bit more.
				final works = SDL.RumbleGamepad(gamepad, low, high, 100);

				SDL.RenderDebugText(renderer, 40, 40, SDL.GetGamepadName(gamepad));
				SDL.RenderDebugText(renderer, 40, 56, works ? "Pull the triggers, or press the south button." : "This gamepad can't rumble.");
				drawMotor(renderer, bar, 120, "low frequency (left trigger)", low);
				drawMotor(renderer, bar, 200, "high frequency (right trigger)", high);
			}
			SDL.RenderPresent(renderer);
		}

		if (gamepad != null)
			SDL.CloseGamepad(gamepad);
		SDL.Quit(); // this cleans up the window and the renderer, too.
	}

	static function drawMotor(renderer:Renderer, bar:FRect, y:Float, name:String, strength:Int) {
		SDL.SetRenderDrawColor(renderer, 255, 255, 255, SDL.ALPHA_OPAQUE);
		SDL.RenderDebugText(renderer, 40, y, name);
		bar.x = 40;
		bar.y = y + 16;
		bar.w = 560;
		bar.h = 30;
		SDL.RenderRect(renderer, bar);
		bar.w *= strength / 65535;
		SDL.SetRenderDrawColor(renderer, 255, 120, 40, SDL.ALPHA_OPAQUE);
		SDL.RenderFillRect(renderer, bar);
	}
}
