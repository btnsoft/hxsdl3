import sdl3.*;

/**
	Lists the languages that the user prefers, best first. A program with translations would take the first one that it has.
**/
class Main {
	static function main() {
		SDL.SetAppMetadata("Example Misc Locale", "1.0", "com.example.misc-locale");
		if (!SDL.Init(InitFlags.VIDEO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/misc/locale", 640, 480, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final renderer = new Renderer(rendererRef.value);
		SDL.SetRenderLogicalPresentation(renderer, 640, 480, RendererLogicalPresentation.LETTERBOX);

		var locales = preferredLocales();

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event)) switch (event.type : EventType) {
				case QUIT: running = false;
				case LOCALE_CHANGED: locales = preferredLocales(); // the user changed the settings of the system.
				case _:
			}

			SDL.SetRenderDrawColor(renderer, 0, 0, 0, SDL.ALPHA_OPAQUE);
			SDL.RenderClear(renderer);
			SDL.SetRenderDrawColor(renderer, 255, 255, 255, SDL.ALPHA_OPAQUE);
			SDL.RenderDebugText(renderer, 40, 40, "Preferred locales:");
			for (i => locale in locales)
				SDL.RenderDebugText(renderer, 40, 64 + i * 16, '${i + 1}. $locale');
			SDL.RenderPresent(renderer);
		}

		SDL.Quit(); // this cleans up the window and the renderer, too.
	}

	static function preferredLocales():Array<String> {
		final count = new Int32Ref();
		final list = SDL.GetPreferredLocales(count);
		if (list == null)
			return ['unknown: ${SDL.GetError()}'];
		final names = [];
		for (i in 0...count.value) {
			// each entry points to an SDL_Locale: two strings, language and country. The country can be missing.
			final locale = Mem.wrap(new Mem(0), list.get(i));
			final language = locale.getString(0), country = locale.getString(8);
			names.push(country == null ? language : '${language}_$country');
		}
		SDL.free(list);
		return names;
	}
}
