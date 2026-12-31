import sdl3.*;

/**
	Lets the user copy and paste with the system clipboard.

	This only handles text, but SDL supports other data types, too.

	Port of SDL's examples/misc/02-clipboard (public domain).
**/
class Main {
	static inline final CHARACTER = SDL.DEBUG_TEXT_FONT_CHARACTER_SIZE;
	static final MONTHS = ["January", "February", "March", "April", "May", "June", "July", "August", "September", "October", "November", "December"];
	static final DAYS = ["Sunday", "Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday"];

	static function main() {
		SDL.SetAppMetadata("Example Misc Clipboard", "1.0", "com.example.misc-clipboard");
		if (!SDL.Init(InitFlags.VIDEO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/misc/clipboard", 640, 480, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final renderer = new Renderer(rendererRef.value);
		SDL.SetRenderLogicalPresentation(renderer, 640, 480, RendererLogicalPresentation.LETTERBOX);

		final copyText = "Click here to copy!";
		final pasteText = "Click here to paste!";

		// set up the locations where we'll draw stuff.
		final timeRect = new FRect();
		timeRect.x = 30;
		timeRect.y = 10;
		timeRect.w = 390;
		timeRect.h = CHARACTER + 10;

		final copyRect = new FRect();
		copyRect.x = timeRect.x + timeRect.w + 30;
		copyRect.y = timeRect.y;
		copyRect.w = CHARACTER * copyText.length + 10;
		copyRect.h = timeRect.h;

		final pastedRect = new FRect();
		pastedRect.x = 10;
		pastedRect.y = timeRect.y + timeRect.h + 10;
		pastedRect.w = 620;
		pastedRect.h = 480 - pastedRect.y - copyRect.h - 20;

		final pasteRect = new FRect();
		pasteRect.w = CHARACTER * pasteText.length + 10;
		pasteRect.x = (640 - pasteRect.w) / 2;
		pasteRect.y = pastedRect.y + pastedRect.h + 10;
		pasteRect.h = copyRect.h;

		var copyPressed = false, pastePressed = false;
		var time = currentTime();
		var pasted = "";
		final point = new FPoint();

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event)) {
				SDL.ConvertEventToRenderCoordinates(renderer, event);
				switch (event.type : EventType) {
					case QUIT:
						running = false;
					case MOUSE_BUTTON_DOWN if (event.button.button == MouseButtonFlags.LEFT):
						point.x = event.button.x;
						point.y = event.button.y;
						copyPressed = SDL.PointInRectFloat(point, copyRect);
						pastePressed = SDL.PointInRectFloat(point, pasteRect);
					case MOUSE_BUTTON_UP if (event.button.button == MouseButtonFlags.LEFT):
						point.x = event.button.x;
						point.y = event.button.y;
						if (copyPressed && SDL.PointInRectFloat(point, copyRect))
							SDL.SetClipboardText(time);
						else if (pastePressed && SDL.PointInRectFloat(point, pasteRect))
							pasted = SDL.GetClipboardText();
						copyPressed = pastePressed = false;
					case _:
				}
			}

			time = currentTime();

			SDL.SetRenderDrawColor(renderer, 0, 0, 0, 255); // black
			SDL.RenderClear(renderer);

			// draw a frame around the current time, and the time inside of it.
			SDL.SetRenderDrawColor(renderer, 0, 0, 255, 255);
			drawFrame(renderer, timeRect);
			SDL.SetRenderDrawColor(renderer, 255, 255, 0, 255);
			SDL.RenderDebugText(renderer, timeRect.x + (timeRect.w - CHARACTER * time.length) / 2, timeRect.y + 5, time);

			// draw the "copy the current time to the clipboard" button.
			drawButton(renderer, copyRect, copyText, copyPressed);

			// draw a frame for the pasted text area, and the pasted text.
			SDL.SetRenderDrawColor(renderer, 0, 53, 25, 255);
			drawFrame(renderer, pastedRect);
			SDL.SetRenderDrawColor(renderer, 0, 219, 107, 255);
			drawPastedText(renderer, pastedRect, pasted);

			// draw the "paste from the clipboard" button.
			drawButton(renderer, pasteRect, pasteText, pastePressed);

			// put the new rendering on the screen.
			SDL.RenderPresent(renderer);
		}

		SDL.Quit(); // this cleans up the window and the renderer, too.
	}

	static function currentTime():String {
		final ticks = new Int64Ref();
		final date = new DateTime();
		if (!SDL.GetCurrentTime(ticks) || !SDL.TimeToDateTime(ticks.value, date, true))
			return "(Don't know the current time, sorry.)";
		final clock = [date.hour, date.minute, date.second].map(value -> StringTools.lpad(Std.string(value), "0", 2)).join(":");
		return '${DAYS[date.day_of_week]}, ${MONTHS[date.month - 1]} ${date.day}, ${date.year}   $clock';
	}

	static function drawFrame(renderer:Renderer, rect:FRect) {
		SDL.RenderFillRect(renderer, rect);
		SDL.SetRenderDrawColor(renderer, 255, 255, 255, 255);
		SDL.RenderRect(renderer, rect);
	}

	static function drawButton(renderer:Renderer, rect:FRect, text:String, pressed:Bool) {
		if (pressed)
			SDL.SetRenderDrawColor(renderer, 0, 255, 0, 255);
		else
			SDL.SetRenderDrawColor(renderer, 255, 0, 0, 255);
		drawFrame(renderer, rect);
		SDL.RenderDebugText(renderer, rect.x + 5, rect.y + 5, text);
	}

	/** This doesn't wordwrap, or deal with Unicode... this is just a simple example app! **/
	static function drawPastedText(renderer:Renderer, rect:FRect, text:String) {
		final charactersPerLine = Std.int((rect.w - 10) / CHARACTER);
		var y = rect.y + 5;
		for (line in StringTools.replace(text, "\r\n", "\n").split("\n")) {
			if (rect.h - y < CHARACTER)
				break; // no space for another line, stop here.
			SDL.RenderDebugText(renderer, rect.x + 5, y, line.substr(0, charactersPerLine));
			y += CHARACTER + 2;
		}
	}
}
