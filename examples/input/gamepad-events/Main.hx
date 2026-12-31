import haxe.Int64;
import sdl3.*;

/**
	Looks for gamepad input in the event handler, and reports any changes as a flood of info. See input/joystick-events
	for the lower-level joystick API.

	Port of SDL's examples/input/04-gamepad-events (public domain).
**/
class Main {
	static inline final COLOR_COUNT = 64;
	static inline final MOTION_EVENT_COOLDOWN = 40; // milliseconds
	static inline final MESSAGE_LIFETIME = 3500; // milliseconds a message lives for.

	static final messages:Array<{text:String, color:Color, start:Int}> = [];
	static final colors = new Color(COLOR_COUNT);

	static function main() {
		SDL.SetAppMetadata("Example Input Gamepad Events", "1.0", "com.example.input-gamepad-events");
		if (!SDL.Init(InitFlags.VIDEO | InitFlags.GAMEPAD))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/input/gamepad-events", 640, 480, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final window = new Window(windowRef.value);
		final renderer = new Renderer(rendererRef.value);

		colors.r = colors.g = colors.b = colors.a = 255; // the first one is white
		for (i in 1...COLOR_COUNT) {
			final color = colors.at(i);
			color.r = Std.random(255);
			color.g = Std.random(255);
			color.b = Std.random(255);
			color.a = 255;
		}

		addMessage(0, "Please plug in a gamepad.");

		var nextAxisMessage = 0; // these are spammy, only show every X milliseconds.
		final winw = new Int32Ref(), winh = new Int32Ref();

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event)) switch (event.type : EventType) {
				case QUIT:
					running = false;
				case GAMEPAD_ADDED:
					// this event is sent for each hotplugged gamepad, but also each already-connected gamepad during SDL.Init().
					final id = event.gdevice.which;
					final gamepad = SDL.OpenGamepad(id);
					if (gamepad == null)
						addMessage(id, 'Gamepad #$id add, but not opened: ${SDL.GetError()}');
					else {
						addMessage(id, 'Gamepad #$id (\'${SDL.GetGamepadName(gamepad)}\') added');
						final mapping = SDL.GetGamepadMapping(gamepad);
						if (mapping != null)
							addMessage(id, 'Gamepad #$id mapping: $mapping');
					}
				case GAMEPAD_REMOVED:
					final id = event.gdevice.which;
					final gamepad = SDL.GetGamepadFromID(id);
					if (gamepad != null)
						SDL.CloseGamepad(gamepad); // the gamepad was unplugged.
					addMessage(id, 'Gamepad #$id removed');
				case GAMEPAD_AXIS_MOTION:
					final now = Int64.toInt(SDL.GetTicks());
					if (now >= nextAxisMessage) {
						nextAxisMessage = now + MOTION_EVENT_COOLDOWN;
						final e = event.gaxis;
						addMessage(e.which, 'Gamepad #${e.which} axis ${SDL.GetGamepadStringForAxis(e.axis)} -> ${e.value}');
					}
				case GAMEPAD_BUTTON_UP | GAMEPAD_BUTTON_DOWN:
					final e = event.gbutton;
					addMessage(e.which, 'Gamepad #${e.which} button ${SDL.GetGamepadStringForButton(e.button)} -> ${e.down ? "PRESSED" : "RELEASED"}');
				case JOYSTICK_BATTERY_UPDATED if (SDL.IsGamepad(event.jbattery.which)): // this is only reported for joysticks.
					final e = event.jbattery;
					addMessage(e.which, 'Gamepad #${e.which} battery -> ${batteryState(e.state)} - ${e.percent}%');
				case _:
			}

			final now = Int64.toInt(SDL.GetTicks());
			SDL.SetRenderDrawColor(renderer, 0, 0, 0, 255);
			SDL.RenderClear(renderer);
			SDL.GetWindowSize(window, winw, winh);

			while (messages.length > 0 && now - messages[0].start >= MESSAGE_LIFETIME)
				messages.shift(); // this one is done.

			// the messages move down and fade out while they get older. The first one is the oldest.
			var previousY = 0.0;
			for (message in messages) {
				final life = (now - message.start) / MESSAGE_LIFETIME;
				final x = (winw.value - message.text.length * SDL.DEBUG_TEXT_FONT_CHARACTER_SIZE) / 2;
				final y = winh.value * life;
				if (previousY != 0 && previousY - y < SDL.DEBUG_TEXT_FONT_CHARACTER_SIZE) {
					message.start = now;
					break; // wait for the previous message to tick up a little.
				}
				final color = message.color;
				SDL.SetRenderDrawColor(renderer, color.r, color.g, color.b, Std.int(color.a * (1 - life)));
				SDL.RenderDebugText(renderer, x, y, message.text);
				previousY = y;
			}

			SDL.RenderPresent(renderer);
		}

		SDL.Quit(); // this cleans up the window and the renderer, too.
	}

	static function addMessage(id:JoystickID, text:String)
		messages.push({text: text, color: colors.at(id % COLOR_COUNT), start: Int64.toInt(SDL.GetTicks())});

	static function batteryState(state:PowerState):String
		return switch (state) {
			case ERROR: "ERROR";
			case ON_BATTERY: "ON BATTERY";
			case NO_BATTERY: "NO BATTERY";
			case CHARGING: "CHARGING";
			case CHARGED: "CHARGED";
			case _: "UNKNOWN";
		}
}
