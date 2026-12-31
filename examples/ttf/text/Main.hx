import haxe.io.Path;
import sdl3.*;
import sdl3.ttf.FontStyleFlags;
import sdl3.ttf.TTF;

/**
	Draws text with SDL_ttf in both ways: as a picture that is made once, and with a text object, which is better for
	text that changes. Type something to change it.
**/
class Main {
	static function main() {
		SDL.SetAppMetadata("Example TTF Text", "1.0", "com.example.ttf-text");
		if (!SDL.Init(InitFlags.VIDEO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';
		if (!TTF.Init())
			throw 'Couldn\'t initialize SDL_ttf: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/ttf/text", 640, 480, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final window = new Window(windowRef.value);
		final renderer = new Renderer(rendererRef.value);
		SDL.SetRenderLogicalPresentation(renderer, 640, 480, RendererLogicalPresentation.LETTERBOX);

		// The file is next to the program. (SDL.GetBasePath() is the folder of the executable, and on HashLink that is the
		// `hl` program.)
		final path = Path.join([Path.directory(Sys.programPath()), "Roboto-Regular.ttf"]);
		final titleFont = TTF.OpenFont(path, 64);
		final font = TTF.OpenFont(path, 24);
		if (titleFont == null || font == null)
			throw 'Couldn\'t open the font: ${SDL.GetError()}';
		TTF.SetFontStyle(titleFont, FontStyleFlags.BOLD | FontStyleFlags.ITALIC);

		// First way: the text becomes a surface, and that a texture.
		final color = new Color();
		color.r = 255;
		color.g = 170;
		color.b = 60;
		color.a = SDL.ALPHA_OPAQUE;
		final surface = TTF.RenderText_Blended(titleFont, "Hello, SDL_ttf!", 0, color);
		if (surface == null)
			throw 'Couldn\'t render the text: ${SDL.GetError()}';
		final title = SDL.CreateTextureFromSurface(renderer, surface);
		SDL.DestroySurface(surface);
		final titleRect = new FRect();
		titleRect.x = (640 - title.w) / 2;
		titleRect.y = 40;
		titleRect.w = title.w;
		titleRect.h = title.h;

		// Second way: a text engine draws text objects, and keeps the letters it has already seen in a texture.
		final engine = TTF.CreateRendererTextEngine(renderer);
		var content = "Type something. ";
		final text = TTF.CreateText(engine, font, content, 0);
		TTF.SetTextWrapWidth(text, 560);

		final w = new Int32Ref(), h = new Int32Ref();
		final frame = new FRect();
		SDL.StartTextInput(window);

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event)) switch (event.type : EventType) {
				case QUIT:
					running = false;
				case TEXT_INPUT:
					content += event.text.text;
					TTF.SetTextString(text, content, 0);
				case KEY_DOWN if (event.key.key == Keycode.BACKSPACE):
					content = content.substr(0, content.length - 1);
					TTF.SetTextString(text, content, 0);
				case _:
			}

			SDL.SetRenderDrawColor(renderer, 24, 26, 40, SDL.ALPHA_OPAQUE);
			SDL.RenderClear(renderer);
			SDL.RenderTexture(renderer, title, null, titleRect);

			TTF.GetTextSize(text, w, h);
			frame.x = 30;
			frame.y = 170;
			frame.w = 580;
			frame.h = h.value + 20;
			SDL.SetRenderDrawColor(renderer, 90, 100, 150, SDL.ALPHA_OPAQUE);
			SDL.RenderRect(renderer, frame);
			TTF.DrawRendererText(text, 40, 180);
			SDL.RenderPresent(renderer);
		}

		TTF.DestroyText(text);
		TTF.DestroyRendererTextEngine(engine);
		TTF.CloseFont(titleFont);
		TTF.CloseFont(font);
		TTF.Quit();
		SDL.Quit(); // this cleans up the window, the renderer and its texture, too.
	}
}
