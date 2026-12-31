import sdl3.*;

/**
	Opens the file dialogs of the system. O asks for files to open, S for a file to save to and F for a folder.

	The functions return at once. The answer comes later, in a function of ours, while the main loop goes on.
**/
class Main {
	static var result = [];

	static function main() {
		SDL.SetAppMetadata("Example File Dialog", "1.0", "com.example.dialogs-file-dialog");
		if (!SDL.Init(InitFlags.VIDEO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/dialogs/file-dialog", 640, 480, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final window = new Window(windowRef.value);
		final renderer = new Renderer(rendererRef.value);

		final filters = new DialogFileFilter(3);
		filters.at(0).name = "Pictures";
		filters.at(0).pattern = "png;jpg;jpeg;gif";
		filters.at(1).name = "Text files";
		filters.at(1).pattern = "txt;md";
		filters.at(2).name = "All files";
		filters.at(2).pattern = "*";

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event)) switch (event.type : EventType) {
				case QUIT:
					running = false;
				case KEY_DOWN: switch (event.key.key) {
					case O: SDL.ShowOpenFileDialog(answered, window, filters, 3, null, true);
					case S: SDL.ShowSaveFileDialog(answered, window, filters, 3, "untitled.txt");
					case F: SDL.ShowOpenFolderDialog(answered, window, null, false);
					case _:
				}
				case _:
			}

			SDL.SetRenderDrawColor(renderer, 0, 0, 0, SDL.ALPHA_OPAQUE);
			SDL.RenderClear(renderer);
			SDL.SetRenderDrawColor(renderer, 255, 255, 255, SDL.ALPHA_OPAQUE);
			SDL.RenderDebugText(renderer, 20, 20, "O: open files   S: save a file   F: open a folder");
			SDL.SetRenderDrawColor(renderer, 120, 220, 120, SDL.ALPHA_OPAQUE);
			for (i => line in result)
				SDL.RenderDebugText(renderer, 20, 50 + i * 12, line);
			SDL.RenderPresent(renderer);
		}

		SDL.Quit(); // this cleans up the window and the renderer, too.
	}

	/** Called when a dialog is closed, on some systems in another thread. `filter` is the filter that was chosen, or -1. **/
	static function answered(files:Null<PtrRef>, filter:Int) {
		if (files == null) {
			result = ['Error: ${SDL.GetError()}'];
			return;
		}
		result = files.strings();
		if (result.length == 0)
			result = ["Canceled."];
	}
}
