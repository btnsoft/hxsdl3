import haxe.Int64;
import haxe.iterators.StringIteratorUnicode;
import sdl3.*;

/**
	Monkeys hit random keys until they have typed a whole text.

	`--monkeys N` changes how many monkeys there are, and the name of a text file gives them something else to type.

	Port of SDL's examples/demo/03-infinite-monkeys (public domain).
**/
class Main {
	// The highest and lowest scancodes a monkey can hit
	static inline final MIN_MONKEY_SCANCODE:Int = Scancode.A;
	static inline final MAX_MONKEY_SCANCODE:Int = Scancode.SLASH;
	static inline final CHARACTER = SDL.DEBUG_TEXT_FONT_CHARACTER_SIZE;
	static inline final NEW_LINE = 10;

	static final JABBERWOCKY = "Jabberwocky, by Lewis Carroll

'Twas brillig, and the slithy toves
      Did gyre and gimble in the wabe:
All mimsy were the borogoves,
      And the mome raths outgrabe.

\"Beware the Jabberwock, my son!
      The jaws that bite, the claws that catch!
Beware the Jubjub bird, and shun
      The frumious Bandersnatch!\"

He took his vorpal sword in hand;
      Long time the manxome foe he sought-
So rested he by the Tumtum tree
      And stood awhile in thought.

And, as in uffish thought he stood,
      The Jabberwock, with eyes of flame,
Came whiffling through the tulgey wood,
      And burbled as it came!

One, two! One, two! And through and through
      The vorpal blade went snicker-snack!
He left it dead, and with its head
      He went galumphing back.

\"And hast thou slain the Jabberwock?
      Come to my arms, my beamish boy!
O frabjous day! Callooh! Callay!\"
      He chortled in his joy.

'Twas brillig, and the slithy toves
      Did gyre and gimble in the wabe:
All mimsy were the borogoves,
      And the mome raths outgrabe.
";

	static var text:Array<Int>; // Unicode characters
	static var progress = 0; // how many of them are typed

	// What is on the screen: the typed lines, and the last character that each monkey got right.
	static var rows = 0;
	static var columns = 0;
	static var lines = [""];
	static var monkeyCharacters:Array<String> = [];

	static function main() {
		final args = Sys.args();
		var monkeys = 100;
		if (args[0] == "--monkeys") {
			monkeys = Std.parseInt(args[1] ?? "") ?? {
				Sys.println("Usage: infinite-monkeys [--monkeys N] [file.txt]");
				Sys.exit(1);
				0;
			};
			args.splice(0, 2);
		}
		final content = args.length > 0 ? sys.io.File.getContent(args[0]) : JABBERWOCKY;
		text = [for (character in new StringIteratorUnicode(content)) character];

		SDL.SetAppMetadata("Infinite Monkeys", "1.0", "com.example.infinite-monkeys");

		if (!SDL.Init(InitFlags.VIDEO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/demo/infinite-monkeys", 640, 480, 0, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final renderer = new Renderer(rendererRef.value);
		SDL.SetRenderVSync(renderer, 1);

		final startTime = SDL.GetTicks();
		var endTime:Null<Int64> = null;
		final bar = new FRect();
		resize(renderer);

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event)) switch (event.type : EventType) {
				case QUIT: running = false;
				case WINDOW_PIXEL_SIZE_CHANGED: resize(renderer);
				case _:
			}

			for (monkey in 0...monkeys) {
				skipUntypable();
				if (progress == text.length)
					break; // All done!
				if (hitRandomKey() == text[progress])
					type(monkey);
			}

			// Clear the screen
			SDL.SetRenderDrawColor(renderer, 0, 0, 0, SDL.ALPHA_OPAQUE);
			SDL.RenderClear(renderer);

			// Show the text already decoded
			SDL.SetRenderDrawColor(renderer, 255, 255, 255, SDL.ALPHA_OPAQUE);
			for (i => line in lines)
				SDL.RenderDebugText(renderer, 0, i * CHARACTER, line);

			// Show the caption
			var y = (rows + 1) * CHARACTER;
			if (progress == text.length && endTime == null)
				endTime = SDL.GetTicks();
			final seconds = Int64.toInt(((endTime ?? SDL.GetTicks()) - startTime) / 1000);
			SDL.RenderDebugText(renderer, 0, y, 'Monkeys: $monkeys - ${Std.int(seconds / 3600)}H:${Std.int(seconds / 60) % 60}M:${seconds % 60}S');
			y += CHARACTER;

			// Show the characters currently typed
			SDL.RenderDebugText(renderer, 0, y, monkeyCharacters.join(""));
			y += CHARACTER;

			// Show the current progress
			SDL.SetRenderDrawColor(renderer, 0, 255, 0, SDL.ALPHA_OPAQUE);
			bar.x = 0;
			bar.y = y;
			bar.w = progress / text.length * columns * CHARACTER;
			bar.h = CHARACTER;
			SDL.RenderFillRect(renderer, bar);

			SDL.RenderPresent(renderer);
		}

		SDL.Quit(); // this cleans up the window and the renderer, too.
	}

	static function resize(renderer:Renderer) {
		final w = new Int32Ref(), h = new Int32Ref();
		if (!SDL.GetCurrentRenderOutputSize(renderer, w, h))
			return;
		rows = Std.int(Math.max(1, Std.int(h.value / CHARACTER) - 4));
		columns = Std.int(Math.max(1, Std.int(w.value / CHARACTER)));
		lines = [""];
		monkeyCharacters = [for (_ in 0...columns) " "];
	}

	/** The next character of the text was typed, by this monkey or (-1) for free. **/
	static function type(monkey:Int) {
		final character = text[progress++];
		final string = String.fromCharCode(character);
		if (monkey >= 0)
			monkeyCharacters[monkey % columns] = string;

		if (character != NEW_LINE)
			lines[lines.length - 1] += string;
		if (character == NEW_LINE || lines[lines.length - 1].length >= columns) {
			lines.push("");
			if (lines.length > rows)
				lines.shift();
		}
	}

	/** What monkeys can't type is a freebie. **/
	static function skipUntypable() {
		while (progress < text.length && !canMonkeyType(text[progress]))
			type(-1);
	}

	static function canMonkeyType(character:Int):Bool {
		final modifiers = new UInt16Ref();
		final scancode:Int = SDL.GetScancodeFromKey(character, modifiers);
		if (scancode < MIN_MONKEY_SCANCODE || scancode > MAX_MONKEY_SCANCODE)
			return false;
		// Monkeys can hit the shift key, but nothing else
		return modifiers.value & ~Keymod.SHIFT == 0;
	}

	static function hitRandomKey():Keycode {
		final scancode = MIN_MONKEY_SCANCODE + Std.random(MAX_MONKEY_SCANCODE - MIN_MONKEY_SCANCODE + 1);
		return SDL.GetKeyFromScancode(scancode, Std.random(2) == 1 ? Keymod.SHIFT : Keymod.NONE, false);
	}
}
