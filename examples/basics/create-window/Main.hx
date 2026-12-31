import sdl3.*;

/**
	Opens a window, fills it with a color, and prints what happens to it. There is no renderer here: a window also has
	a surface, whose pixels can be set directly.
**/
class Main {
	static function main() {
		SDL.SetAppMetadata("Example Create Window", "1.0", "com.example.basics-create-window");
		if (!SDL.Init(InitFlags.VIDEO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final window = SDL.CreateWindow("examples/basics/create-window", 640, 480, WindowFlags.RESIZABLE);
		if (window == null)
			throw 'Couldn\'t create window: ${SDL.GetError()}';
		draw(window);

		// Nothing moves in this window, so the program can sleep until the next event.
		final event = new Event();
		var running = true;
		while (running && SDL.WaitEvent(event)) switch (event.type : EventType) {
			case QUIT:
				running = false;
			case WINDOW_EXPOSED:
				draw(window);
			case WINDOW_RESIZED:
				Sys.println('resized to ${event.window.data1}x${event.window.data2}');
				draw(window);
			case WINDOW_MOVED:
				Sys.println('moved to ${event.window.data1}, ${event.window.data2}');
			case WINDOW_FOCUS_GAINED:
				Sys.println("got the keyboard focus");
			case WINDOW_FOCUS_LOST:
				Sys.println("lost the keyboard focus");
			case KEY_DOWN if (event.key.key == Keycode.ESCAPE):
				running = false;
			case _:
		}

		SDL.DestroyWindow(window);
		SDL.Quit();
	}

	static function draw(window:Window) {
		// The surface is a new one after each resize, so don't keep it.
		final surface = SDL.GetWindowSurface(window);
		if (surface == null)
			throw 'Couldn\'t get the window surface: ${SDL.GetError()}';
		SDL.FillSurfaceRect(surface, null, SDL.MapSurfaceRGB(surface, 0x4a, 0x90, 0xd9));
		SDL.UpdateWindowSurface(window);
	}
}
