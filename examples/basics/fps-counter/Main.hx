import haxe.Int64;
import sdl3.*;

/**
	Counts frames per second and shows the number in the window. Press V to switch vsync: with it, the number is the
	refresh rate of the display, and without it, what the computer can do.
**/
class Main {
	static function main() {
		SDL.SetAppMetadata("Example FPS Counter", "1.0", "com.example.basics-fps-counter");
		if (!SDL.Init(InitFlags.VIDEO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/basics/fps-counter", 640, 480, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final renderer = new Renderer(rendererRef.value);
		SDL.SetRenderLogicalPresentation(renderer, 640, 480, RendererLogicalPresentation.LETTERBOX);

		var vsync = true;
		SDL.SetRenderVSync(renderer, 1);

		var frames = 0;
		var fps = 0.0;
		var lastCount = Int64.toInt(SDL.GetTicks());
		final box = new FRect();
		box.w = box.h = 60;

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event)) switch (event.type : EventType) {
				case QUIT:
					running = false;
				case KEY_DOWN if (event.key.key == Keycode.V):
					vsync = !vsync;
					SDL.SetRenderVSync(renderer, vsync ? 1 : 0);
				case _:
			}

			// a new number twice per second is easier to read than one per frame.
			final now = Int64.toInt(SDL.GetTicks());
			frames++;
			if (now - lastCount >= 500) {
				fps = frames * 1000 / (now - lastCount);
				frames = 0;
				lastCount = now;
			}

			SDL.SetRenderDrawColor(renderer, 20, 24, 40, SDL.ALPHA_OPAQUE);
			SDL.RenderClear(renderer);

			// something that moves, to see how smooth it is.
			SDL.SetRenderDrawColor(renderer, 255, 160, 40, SDL.ALPHA_OPAQUE);
			box.x = 290 + 250 * Math.sin(now / 1000 * Math.PI);
			box.y = 300;
			SDL.RenderFillRect(renderer, box);

			SDL.SetRenderDrawColor(renderer, 255, 255, 255, SDL.ALPHA_OPAQUE);
			SDL.SetRenderScale(renderer, 3, 3);
			SDL.RenderDebugText(renderer, 10, 10, '${Math.round(fps)} FPS');
			SDL.SetRenderScale(renderer, 1, 1);
			SDL.RenderDebugText(renderer, 30, 70, 'vsync is ${vsync ? "on" : "off"}, press V to switch');
			SDL.RenderPresent(renderer);
		}

		SDL.Quit(); // this cleans up the window and the renderer, too.
	}
}
