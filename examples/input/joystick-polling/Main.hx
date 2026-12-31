import sdl3.*;

/**
	Looks for the current joystick state once per frame, and draws a visual representation of it.

	Joysticks are low-level interfaces: there's something with a bunch of buttons, axes and hats, in no understood
	order or position. This is a flexible interface, but you'll need to build some sort of configuration UI to let
	people tell you what button, etc, does what. On top of this interface, SDL offers the "gamepad" API, which works
	with lots of devices, and knows how to map arbitrary buttons and such to look like an Xbox/PlayStation/etc gamepad.
	This is easier, and better, for many games, but isn't necessarily a good fit for complex apps and hardware. A flight
	simulator, a realistic racing game, etc, might want the joystick interface instead of gamepads.

	SDL can handle multiple joysticks, but for simplicity, this program only deals with the first stick it sees.

	Port of SDL's examples/input/01-joystick-polling (public domain).
**/
class Main {
	static inline final COLOR_COUNT = 64;

	static function main() {
		SDL.SetAppMetadata("Example Input Joystick Polling", "1.0", "com.example.input-joystick-polling");
		if (!SDL.Init(InitFlags.VIDEO | InitFlags.JOYSTICK))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/input/joystick-polling", 640, 480, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final window = new Window(windowRef.value);
		final renderer = new Renderer(rendererRef.value);

		final colors = new Color(COLOR_COUNT);
		for (i in 0...COLOR_COUNT) {
			final color = colors.at(i);
			color.r = Std.random(255);
			color.g = Std.random(255);
			color.b = Std.random(255);
			color.a = 255;
		}

		var joystick:Joystick = null;
		final winw = new Int32Ref(), winh = new Int32Ref();

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event)) switch (event.type : EventType) {
				case QUIT:
					running = false;
				case JOYSTICK_ADDED if (joystick == null): // we don't have a stick yet and one was added, open it!
					// this event is sent for each hotplugged stick, but also each already-connected joystick during SDL.Init().
					joystick = SDL.OpenJoystick(event.jdevice.which);
					if (joystick == null)
						Sys.println('Failed to open joystick ID ${event.jdevice.which}: ${SDL.GetError()}');
				case JOYSTICK_REMOVED if (joystick != null && SDL.GetJoystickID(joystick) == event.jdevice.which):
					SDL.CloseJoystick(joystick); // our joystick was unplugged.
					joystick = null;
				case _:
			}

			SDL.SetRenderDrawColor(renderer, 0, 0, 0, 255);
			SDL.RenderClear(renderer);
			SDL.GetWindowSize(window, winw, winh);
			final width = winw.value, height = winh.value;

			// note that you can get input as events, instead of polling, which is better since it won't miss button presses if
			// the system is lagging, but often times checking the current state per-frame is good enough, and maybe better if
			// you'd rather _drop_ inputs due to lag.

			var text = "Plug in a joystick, please.";
			if (joystick != null) { // we have a stick opened?
				text = SDL.GetJoystickName(joystick);
				final size = 30;

				// draw axes as bars going across middle of screen. We don't know if it's an X or Y or whatever axis, so we can't do
				// more than this.
				final axes = SDL.GetNumJoystickAxes(joystick);
				final middle = width / 2;
				for (i in 0...axes) {
					final value = SDL.GetJoystickAxis(joystick, i) / 32767; // make it -1 to 1
					final x = middle + value * middle;
					setColor(renderer, colors.at(i % COLOR_COUNT));
					fill(renderer, x, (height - axes * size) / 2 + i * size, middle - Math.abs(x), size);
				}

				// draw buttons as blocks across top of window. We only know the button numbers, but not where they are on the device.
				final buttons = SDL.GetNumJoystickButtons(joystick);
				for (i in 0...buttons) {
					if (SDL.GetJoystickButton(joystick, i))
						setColor(renderer, colors.at(i % COLOR_COUNT));
					else
						SDL.SetRenderDrawColor(renderer, 0, 0, 0, 255);
					final rect = fill(renderer, (width - buttons * size) / 2 + i * size, 0, size, size);
					SDL.SetRenderDrawColor(renderer, 255, 255, 255, 255);
					SDL.RenderRect(renderer, rect); // outline it
				}

				// draw hats across the bottom of the screen.
				final hats = SDL.GetNumJoystickHats(joystick);
				final third = size / 3;
				for (i in 0...hats) {
					final x = (width - hats * size * 2) / 2 + size / 2 + i * size * 2;
					final y = height - size;
					SDL.SetRenderDrawColor(renderer, 90, 90, 90, 255);
					fill(renderer, x, y + third, size, third);
					fill(renderer, x + third, y, third, size);

					setColor(renderer, colors.at(i % COLOR_COUNT));
					final hat = SDL.GetJoystickHat(joystick, i);
					if (hat & SDL.HAT_UP != 0)
						fill(renderer, x + third, y, third, third);
					if (hat & SDL.HAT_RIGHT != 0)
						fill(renderer, x + third * 2, y + third, third, third);
					if (hat & SDL.HAT_DOWN != 0)
						fill(renderer, x + third, y + third * 2, third, third);
					if (hat & SDL.HAT_LEFT != 0)
						fill(renderer, x, y + third, third, third);
				}
			}

			SDL.SetRenderDrawColor(renderer, 255, 255, 255, 255);
			SDL.RenderDebugText(renderer, (width - text.length * SDL.DEBUG_TEXT_FONT_CHARACTER_SIZE) / 2, (height - SDL.DEBUG_TEXT_FONT_CHARACTER_SIZE) / 2, text);
			SDL.RenderPresent(renderer);
		}

		if (joystick != null)
			SDL.CloseJoystick(joystick);
		SDL.Quit(); // this cleans up the window and the renderer, too.
	}

	static function setColor(renderer:Renderer, color:Color)
		SDL.SetRenderDrawColor(renderer, color.r, color.g, color.b, color.a);

	static function fill(renderer:Renderer, x:Float, y:Float, w:Float, h:Float):FRect {
		final rect = new FRect();
		rect.x = x;
		rect.y = y;
		rect.w = w;
		rect.h = h;
		SDL.RenderFillRect(renderer, rect);
		return rect;
	}
}
