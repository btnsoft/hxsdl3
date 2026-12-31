import haxe.Int64;
import sdl3.*;

/**
	Looks for joystick input in the event handler, and reports any changes as a flood of info.

	Joysticks are low-level interfaces: there's something with a bunch of buttons, axes and hats, in no understood
	order or position. This is a flexible interface, but you'll need to build some sort of configuration UI to let
	people tell you what button, etc, does what. On top of this interface, SDL offers the "gamepad" API, which works
	with lots of devices, and knows how to map arbitrary buttons and such to look like an Xbox/PlayStation/etc gamepad.
	This is easier, and better, for many games, but isn't necessarily a good fit for complex apps and hardware. A flight
	simulator, a realistic racing game, etc, might want the joystick interface instead of gamepads.

	Port of SDL's examples/input/02-joystick-events (public domain).
**/
class Main {
	static inline final COLOR_COUNT = 64;
	static inline final MOTION_EVENT_COOLDOWN = 40; // milliseconds
	static inline final MESSAGE_LIFETIME = 3500; // milliseconds a message lives for.

	static final messages:Array<{text:String, color:Color, start:Int}> = [];
	static final colors = new Color(COLOR_COUNT);

	static function main() {
		SDL.SetAppMetadata("Example Input Joystick Events", "1.0", "com.example.input-joystick-events");
		if (!SDL.Init(InitFlags.VIDEO | InitFlags.JOYSTICK))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/input/joystick-events", 640, 480, WindowFlags.RESIZABLE, windowRef, rendererRef))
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

		addMessage(0, "Please plug in a joystick.");

		var nextAxisMessage = 0, nextBallMessage = 0; // these are spammy, only show every X milliseconds.
		final winw = new Int32Ref(), winh = new Int32Ref();

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event)) switch (event.type : EventType) {
				case QUIT:
					running = false;
				case JOYSTICK_ADDED:
					// this event is sent for each hotplugged stick, but also each already-connected joystick during SDL.Init().
					final id = event.jdevice.which;
					final joystick = SDL.OpenJoystick(id);
					if (joystick == null)
						addMessage(id, 'Joystick #$id add, but not opened: ${SDL.GetError()}');
					else
						addMessage(id, 'Joystick #$id (\'${SDL.GetJoystickName(joystick)}\') added');
				case JOYSTICK_REMOVED:
					final id = event.jdevice.which;
					final joystick = SDL.GetJoystickFromID(id);
					if (joystick != null)
						SDL.CloseJoystick(joystick); // the joystick was unplugged.
					addMessage(id, 'Joystick #$id removed');
				case JOYSTICK_AXIS_MOTION:
					final now = Int64.toInt(SDL.GetTicks());
					if (now >= nextAxisMessage) {
						nextAxisMessage = now + MOTION_EVENT_COOLDOWN;
						final e = event.jaxis;
						addMessage(e.which, 'Joystick #${e.which} axis ${e.axis} -> ${e.value}');
					}
				case JOYSTICK_BALL_MOTION:
					final now = Int64.toInt(SDL.GetTicks());
					if (now >= nextBallMessage) {
						nextBallMessage = now + MOTION_EVENT_COOLDOWN;
						final e = event.jball;
						addMessage(e.which, 'Joystick #${e.which} ball ${e.ball} -> ${e.xrel}, ${e.yrel}');
					}
				case JOYSTICK_HAT_MOTION:
					final e = event.jhat;
					addMessage(e.which, 'Joystick #${e.which} hat ${e.hat} -> ${hatState(e.value)}');
				case JOYSTICK_BUTTON_UP | JOYSTICK_BUTTON_DOWN:
					final e = event.jbutton;
					addMessage(e.which, 'Joystick #${e.which} button ${e.button} -> ${e.down ? "PRESSED" : "RELEASED"}');
				case JOYSTICK_BATTERY_UPDATED:
					final e = event.jbattery;
					addMessage(e.which, 'Joystick #${e.which} battery -> ${batteryState(e.state)} - ${e.percent}%');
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

	static function hatState(state:Int):String
		return switch (state) {
			case SDL.HAT_CENTERED: "CENTERED";
			case SDL.HAT_UP: "UP";
			case SDL.HAT_RIGHT: "RIGHT";
			case SDL.HAT_DOWN: "DOWN";
			case SDL.HAT_LEFT: "LEFT";
			case SDL.HAT_RIGHTUP: "RIGHT+UP";
			case SDL.HAT_RIGHTDOWN: "RIGHT+DOWN";
			case SDL.HAT_LEFTUP: "LEFT+UP";
			case SDL.HAT_LEFTDOWN: "LEFT+DOWN";
			case _: "UNKNOWN";
		}
}
