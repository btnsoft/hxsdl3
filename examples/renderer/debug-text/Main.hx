import haxe.Int64;
import sdl3.*;

/**
	Draws some text using SDL.RenderDebugText() every frame.

	Port of SDL's examples/renderer/18-debug-text (public domain).
**/
class Main {
	static inline final WINDOW_WIDTH = 640;
	static inline final WINDOW_HEIGHT = 480;

	static function main() {
		SDL.SetAppMetadata("Example Renderer Debug Texture", "1.0", "com.example.renderer-debug-text");
		if (!SDL.Init(InitFlags.VIDEO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/renderer/debug-text", WINDOW_WIDTH, WINDOW_HEIGHT, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final renderer = new Renderer(rendererRef.value);
		SDL.SetRenderLogicalPresentation(renderer, WINDOW_WIDTH, WINDOW_HEIGHT, RendererLogicalPresentation.LETTERBOX);

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event))
				if (event.type == EventType.QUIT)
					running = false;

			// as you can see from this, rendering draws over whatever was drawn before it.
			SDL.SetRenderDrawColor(renderer, 0, 0, 0, SDL.ALPHA_OPAQUE); // black, full alpha
			SDL.RenderClear(renderer); // start with a blank canvas.

			SDL.SetRenderDrawColor(renderer, 255, 255, 255, SDL.ALPHA_OPAQUE); // white, full alpha
			SDL.RenderDebugText(renderer, 272, 100, "Hello world!");
			SDL.RenderDebugText(renderer, 224, 150, "This is some debug text.");

			SDL.SetRenderDrawColor(renderer, 51, 102, 255, SDL.ALPHA_OPAQUE); // light blue, full alpha
			SDL.RenderDebugText(renderer, 184, 200, "You can do it in different colors.");
			SDL.SetRenderDrawColor(renderer, 255, 255, 255, SDL.ALPHA_OPAQUE); // white, full alpha

			SDL.SetRenderScale(renderer, 4, 4);
			SDL.RenderDebugText(renderer, 14, 65, "It can be scaled.");
			SDL.SetRenderScale(renderer, 1, 1);
			SDL.RenderDebugText(renderer, 64, 350, "This only does ASCII chars. So this laughing emoji won't draw: 🤣");

			final seconds = Int64.toInt(SDL.GetTicks() / 1000);
			final text = '(This program has been running for $seconds seconds.)';
			SDL.RenderDebugText(renderer, (WINDOW_WIDTH - SDL.DEBUG_TEXT_FONT_CHARACTER_SIZE * text.length) / 2, 400, text);

			SDL.RenderPresent(renderer); // put it all on the screen!
		}

		SDL.Quit(); // this cleans up the window and the renderer, too.
	}
}
