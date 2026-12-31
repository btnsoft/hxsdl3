import haxe.io.Path;
import sdl3.*;

/**
	Loads some pictures with asynchronous i/o and renders them.

	Port of SDL's examples/asyncio/01-load-bitmaps (public domain).
**/
class Main {
	static function main() {
		SDL.SetAppMetadata("Example Async IO Load Bitmaps", "1.0", "com.example.asyncio-load-bitmaps");
		if (!SDL.Init(InitFlags.VIDEO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/asyncio/load-bitmaps", 640, 480, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final renderer = new Renderer(rendererRef.value);
		SDL.SetRenderLogicalPresentation(renderer, 640, 480, RendererLogicalPresentation.LETTERBOX);

		final queue = SDL.CreateAsyncIOQueue();
		if (queue == null)
			throw 'Couldn\'t create async i/o queue: ${SDL.GetError()}';

		final files = ["sample.png", "gamepad_front.png", "speaker.png", "icon2x.png"];
		final places = [[116, 156, 408, 167], [20, 200, 96, 60], [525, 180, 96, 96], [288, 375, 64, 64]];
		final rects = new FRect(files.length);
		for (i => place in places) {
			final rect = rects.at(i);
			rect.x = place[0];
			rect.y = place[1];
			rect.w = place[2];
			rect.h = place[3];
		}
		final textures = [for (_ in files) (null : Texture)];

		// Load the .png files asynchronously, put them in the same queue. They are next to the program.
		// (SDL.GetBasePath() is the folder of the executable, and on HashLink that is the `hl` program.)
		// Each request has app-specific data attached: the index of the file, so we know later which one it was. SDL only
		// gets a pointer to it, so `indices` has to stay around until the end.
		final folder = Path.directory(Sys.programPath());
		final indices = [for (i in 0...files.length) Int32Ref.of([i])];
		for (i => file in files) {
			// you _should_ check for failure, but we'll just go on without files here.
			SDL.LoadFileAsync(Path.join([folder, file]), queue, indices[i]);
		}
		final outcome = new AsyncIOOutcome();

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event))
				if (event.type == EventType.QUIT)
					running = false;

			if (SDL.GetAsyncIOResult(queue, outcome)) { // a .png file load has finished?
				if (outcome.result == AsyncIOResult.COMPLETE) {
					// this might be _any_ of the pngs; they might finish loading in any order.
					final index = outcome.userdata.getI32(0);
					final surface = SDL.LoadPNG_IO(SDL.IOFromConstMem(outcome.buffer, outcome.bytes_transferred), true);
					if (surface != null) { // the renderer is not multithreaded, so create the texture here once the data loads.
						textures[index] = SDL.CreateTextureFromSurface(renderer, surface);
						if (textures[index] == null)
							throw 'Couldn\'t create texture: ${SDL.GetError()}';
						SDL.DestroySurface(surface);
					}
				}
				SDL.free(outcome.buffer);
			}

			SDL.SetRenderDrawColor(renderer, 0, 0, 0, 255);
			SDL.RenderClear(renderer);
			for (i => texture in textures)
				if (texture != null)
					SDL.RenderTexture(renderer, texture, null, rects.at(i));
			SDL.RenderPresent(renderer);
		}

		SDL.DestroyAsyncIOQueue(queue);
		for (texture in textures)
			SDL.DestroyTexture(texture);
		SDL.Quit(); // this cleans up the window and the renderer, too.
	}
}
