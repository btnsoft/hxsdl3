import haxe.Int64;
import haxe.io.Path;
import sdl3.*;

/**
	Looks for the current gamepad state once per frame, and draws a visual representation of it. See
	input/joystick-polling for the equivalent example code for the lower-level joystick API.

	SDL can handle multiple gamepads, but for simplicity, this program only deals with the first gamepad it sees.

	Port of SDL's examples/input/03-gamepad-polling (public domain).
**/
class Main {
	static inline final WINDOW_WIDTH = 640;
	static inline final WINDOW_HEIGHT = 480;

	/** Where to draw the buttons: x, y, width, height. **/
	static final BUTTONS = [
		GamepadButton.SOUTH => [497, 266, 38, 38],
		GamepadButton.EAST => [550, 217, 38, 38],
		GamepadButton.WEST => [445, 221, 38, 38],
		GamepadButton.NORTH => [499, 173, 38, 38],
		GamepadButton.BACK => [235, 228, 32, 29],
		GamepadButton.GUIDE => [287, 195, 69, 69],
		GamepadButton.START => [377, 228, 32, 29],
		GamepadButton.LEFT_STICK => [91, 234, 63, 63],
		GamepadButton.RIGHT_STICK => [381, 354, 63, 63],
		GamepadButton.LEFT_SHOULDER => [74, 73, 102, 29],
		GamepadButton.RIGHT_SHOULDER => [468, 73, 102, 29],
		GamepadButton.DPAD_UP => [207, 316, 32, 32],
		GamepadButton.DPAD_DOWN => [207, 384, 32, 32],
		GamepadButton.DPAD_LEFT => [173, 351, 32, 32],
		GamepadButton.DPAD_RIGHT => [242, 351, 32, 32],
		GamepadButton.MISC1 => [310, 286, 23, 27],
		// there are other buttons: paddles on the back of the gamepad, touchpads, etc, but this is good enough for now.
	];

	static function main() {
		SDL.SetAppMetadata("Example Input Gamepad Polling", "1.0", "com.example.input-gamepad-polling");
		if (!SDL.Init(InitFlags.VIDEO | InitFlags.GAMEPAD))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/input/gamepad-polling", WINDOW_WIDTH, WINDOW_HEIGHT, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final renderer = new Renderer(rendererRef.value);

		SDL.SetRenderLogicalPresentation(renderer, WINDOW_WIDTH, WINDOW_HEIGHT, RendererLogicalPresentation.STRETCH);

		// Textures are pixel data that we upload to the video hardware for fast drawing. Lots of 2D engines refer to
		// these as "sprites." We'll do a static texture (upload once, draw many times) with data from a .png file.

		// Surface is pixel data the CPU can access. Texture is pixel data the GPU can access. Load a .png into a
		// surface, move it to a texture from there. The file is next to the program. (SDL.GetBasePath() is the
		// folder of the executable, and on HashLink that is the `hl` program.)
		final surface = SDL.LoadPNG(Path.join([Path.directory(Sys.programPath()), "gamepad_front.png"]));
		if (surface == null)
			throw 'Couldn\'t load png: ${SDL.GetError()}';
		final texture = SDL.CreateTextureFromSurface(renderer, surface);
		if (texture == null)
			throw 'Couldn\'t create static texture: ${SDL.GetError()}';
		SDL.DestroySurface(surface); // done with this, the texture has a copy of the pixels now.

		var gamepad:Gamepad = null;
		var leftThumbLast = -1000, rightThumbLast = -1000; // when the thumb sticks moved

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event)) switch (event.type : EventType) {
				case QUIT:
					running = false;
				case GAMEPAD_ADDED if (gamepad == null): // we don't have a stick yet and one was added, open it!
					// this event is sent for each hotplugged gamepad, but also each already-connected gamepad during SDL.Init().
					gamepad = SDL.OpenGamepad(event.gdevice.which);
					if (gamepad == null)
						Sys.println('Failed to open gamepad ID ${event.gdevice.which}: ${SDL.GetError()}');
				case GAMEPAD_REMOVED if (gamepad != null && SDL.GetGamepadID(gamepad) == event.gdevice.which):
					SDL.CloseGamepad(gamepad); // our controller was unplugged.
					gamepad = null;
				case _:
			}

			final now = Int64.toInt(SDL.GetTicks());
			SDL.SetRenderDrawColor(renderer, 0xFF, 0xFF, 0xFF, 0xFF); // white
			SDL.RenderClear(renderer);

			// note that you can get input as events, instead of polling, which is better since it won't miss button presses if
			// the system is lagging, but often times checking the current state per-frame is good enough, and maybe better if
			// you'd rather _drop_ inputs due to lag.

			var text = "Plug in a gamepad, please.";
			var textY = (WINDOW_HEIGHT - SDL.DEBUG_TEXT_FONT_CHARACTER_SIZE) / 2;
			if (gamepad != null) { // we have a stick opened?
				text = SDL.GetGamepadName(gamepad);
				textY = WINDOW_HEIGHT - (SDL.DEBUG_TEXT_FONT_CHARACTER_SIZE + 2);
				SDL.RenderTexture(renderer, texture, null, null); // draw the gamepad picture to the whole window.

				// draw green boxes over buttons that are currently pressed.
				SDL.SetRenderDrawColor(renderer, 0x00, 0xFF, 0x00, 0xFF); // green
				for (button => box in BUTTONS)
					if (SDL.GetGamepadButton(gamepad, button))
						fill(renderer, box[0], box[1], box[2], box[3]);

				// draw axes in blue.
				SDL.SetRenderDrawColor(renderer, 0x00, 0x00, 0xFF, 0xFF); // blue

				// left thumb axis.
				var x = SDL.GetGamepadAxis(gamepad, GamepadAxis.LEFTX) / 32767;
				var y = SDL.GetGamepadAxis(gamepad, GamepadAxis.LEFTY) / 32767;
				if (Math.abs(x) > 0.03 || Math.abs(y) > 0.03) // zero means centered, but it might be a little off zero...
					leftThumbLast = now; // keep drawing, we're still moving.
				if (now - leftThumbLast < 500) // draw if there was movement in the last half-second.
					fill(renderer, 107 + x * 30, 252 + y * 30, 30, 30);

				// right thumb axis.
				x = SDL.GetGamepadAxis(gamepad, GamepadAxis.RIGHTX) / 32767;
				y = SDL.GetGamepadAxis(gamepad, GamepadAxis.RIGHTY) / 32767;
				if (Math.abs(x) > 0.03 || Math.abs(y) > 0.03)
					rightThumbLast = now;
				if (now - rightThumbLast < 500)
					fill(renderer, 397 + x * 30, 370 + y * 30, 30, 30);

				// the triggers.
				final left = SDL.GetGamepadAxis(gamepad, GamepadAxis.LEFT_TRIGGER) / 32767;
				if (left > 0.03) // zero means unpressed, but it might be a little off zero...
					fill(renderer, 127, 1 + 65 * (1 - left), 37, 65 * left);
				final right = SDL.GetGamepadAxis(gamepad, GamepadAxis.RIGHT_TRIGGER) / 32767;
				if (right > 0.03)
					fill(renderer, 481, 1 + 65 * (1 - right), 37, 65 * right);
			}

			SDL.SetRenderDrawColor(renderer, 0x00, 0x00, 0xFF, 0xFF); // blue
			SDL.RenderDebugText(renderer, (WINDOW_WIDTH - text.length * SDL.DEBUG_TEXT_FONT_CHARACTER_SIZE) / 2, textY, text);
			SDL.RenderPresent(renderer);
		}

		SDL.DestroyTexture(texture);
		if (gamepad != null)
			SDL.CloseGamepad(gamepad);
		SDL.Quit(); // this cleans up the window and the renderer, too.
	}

	static function fill(renderer:Renderer, x:Float, y:Float, w:Float, h:Float) {
		final rect = new FRect();
		rect.x = x;
		rect.y = y;
		rect.w = w;
		rect.h = h;
		SDL.RenderFillRect(renderer, rect);
	}
}
