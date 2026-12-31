import haxe.Int64;
import sdl3.*;

/** What a cell of the board holds: nothing, a piece of the snake (and where the next piece is), or food. **/
enum abstract Cell(Int) {
	var NOTHING;
	var RIGHT;
	var UP;
	var LEFT;
	var DOWN;
	var FOOD;
}

/**
	The Snake game. Use the arrow keys or the hat of a joystick to play, R to start again and Q or escape to quit.

	Port of SDL's examples/demo/01-snake (public domain). The C version packs the board into three bits per cell;
	here it is a plain array.
**/
class Main {
	static inline final STEP_RATE = 125; // milliseconds
	static inline final BLOCK_SIZE = 24; // pixels
	static inline final WIDTH = 24;
	static inline final HEIGHT = 18;

	static function main() {
		SDL.SetAppMetadata("Example Snake game", "1.0", "com.example.Snake");
		SDL.SetAppMetadataProperty(SDL.PROP_APP_METADATA_URL_STRING, "https://examples.libsdl.org/SDL3/demo/01-snake/");
		SDL.SetAppMetadataProperty(SDL.PROP_APP_METADATA_CREATOR_STRING, "SDL team");
		SDL.SetAppMetadataProperty(SDL.PROP_APP_METADATA_COPYRIGHT_STRING, "Placed in the public domain");
		SDL.SetAppMetadataProperty(SDL.PROP_APP_METADATA_TYPE_STRING, "game");

		if (!SDL.Init(InitFlags.VIDEO | InitFlags.JOYSTICK))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/demo/snake", WIDTH * BLOCK_SIZE, HEIGHT * BLOCK_SIZE, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final renderer = new Renderer(rendererRef.value);
		SDL.SetRenderLogicalPresentation(renderer, WIDTH * BLOCK_SIZE, HEIGHT * BLOCK_SIZE, RendererLogicalPresentation.LETTERBOX);

		final snake = new Snake(WIDTH, HEIGHT);
		final block = new FRect();
		block.w = block.h = BLOCK_SIZE;
		var joystick:Joystick = null;
		var lastStep = Int64.toInt(SDL.GetTicks());

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event)) switch (event.type : EventType) {
				case QUIT:
					running = false;
				case JOYSTICK_ADDED if (joystick == null):
					joystick = SDL.OpenJoystick(event.jdevice.which);
					if (joystick == null)
						Sys.println('Failed to open joystick ID ${event.jdevice.which}: ${SDL.GetError()}');
				case JOYSTICK_REMOVED if (joystick != null && SDL.GetJoystickID(joystick) == event.jdevice.which):
					SDL.CloseJoystick(joystick);
					joystick = null;
				case JOYSTICK_HAT_MOTION: switch (event.jhat.value) {
					case SDL.HAT_RIGHT: snake.turn(RIGHT);
					case SDL.HAT_UP: snake.turn(UP);
					case SDL.HAT_LEFT: snake.turn(LEFT);
					case SDL.HAT_DOWN: snake.turn(DOWN);
					case _:
				}
				case KEY_DOWN: switch (event.key.scancode) {
					case ESCAPE | Q: running = false; // Quit.
					case R: snake.restart(); // Restart the game as if the program was launched.
					case RIGHT: snake.turn(RIGHT); // Decide new direction of the snake.
					case UP: snake.turn(UP);
					case LEFT: snake.turn(LEFT);
					case DOWN: snake.turn(DOWN);
					case _:
				}
				case _:
			}

			// run game logic if we're at or past the time to run it.
			// if we're _really_ behind the time to run it, run it several times.
			final now = Int64.toInt(SDL.GetTicks());
			while (now - lastStep >= STEP_RATE) {
				snake.step();
				lastStep += STEP_RATE;
			}

			SDL.SetRenderDrawColor(renderer, 0, 0, 0, SDL.ALPHA_OPAQUE);
			SDL.RenderClear(renderer);
			for (y in 0...HEIGHT) for (x in 0...WIDTH) {
				final cell = snake.at(x, y);
				if (cell == NOTHING)
					continue;
				if (cell == FOOD)
					SDL.SetRenderDrawColor(renderer, 80, 80, 255, SDL.ALPHA_OPAQUE);
				else // body
					SDL.SetRenderDrawColor(renderer, 0, 128, 0, SDL.ALPHA_OPAQUE);
				block.x = x * BLOCK_SIZE;
				block.y = y * BLOCK_SIZE;
				SDL.RenderFillRect(renderer, block);
			}
			SDL.SetRenderDrawColor(renderer, 255, 255, 0, SDL.ALPHA_OPAQUE); // head
			block.x = snake.headX * BLOCK_SIZE;
			block.y = snake.headY * BLOCK_SIZE;
			SDL.RenderFillRect(renderer, block);
			SDL.RenderPresent(renderer);
		}

		if (joystick != null)
			SDL.CloseJoystick(joystick);
		SDL.Quit(); // this cleans up the window and the renderer, too.
	}
}

/** The rules of the game. **/
private class Snake {
	public var headX(default, null):Int;
	public var headY(default, null):Int;

	final width:Int;
	final height:Int;
	var cells:Array<Cell>;
	var tailX:Int;
	var tailY:Int;
	var direction:Cell;
	var growing:Int; // steps in which the tail stays where it is
	var occupied:Int;

	public function new(width:Int, height:Int) {
		this.width = width;
		this.height = height;
		restart();
	}

	public function restart() {
		cells = [for (_ in 0...width * height) NOTHING];
		headX = tailX = width >> 1;
		headY = tailY = height >> 1;
		direction = RIGHT;
		growing = 3;
		occupied = 3;
		put(tailX, tailY, RIGHT);
		for (_ in 0...4) {
			placeFood();
			occupied++;
		}
	}

	public function at(x:Int, y:Int):Cell
		return cells[y * width + x];

	/** Changes the direction, unless the snake would turn back into itself. **/
	public function turn(to:Cell) {
		final from = at(headX, headY);
		final back = switch (to) {
			case RIGHT: LEFT;
			case UP: DOWN;
			case LEFT: RIGHT;
			case _: UP;
		}
		if (from != back)
			direction = to;
	}

	public function step() {
		// Move tail forward
		if (growing > 0)
			growing--;
		else {
			final to = at(tailX, tailY);
			put(tailX, tailY, NOTHING);
			tailX = moveX(tailX, to);
			tailY = moveY(tailY, to);
		}

		// Move head forward
		final previousX = headX, previousY = headY;
		headX = moveX(headX, direction);
		headY = moveY(headY, direction);

		// Collisions
		final hit = at(headX, headY);
		if (hit != NOTHING && hit != FOOD) {
			restart();
			return;
		}
		put(previousX, previousY, direction);
		put(headX, headY, direction);
		if (hit == FOOD) {
			if (occupied == width * height) {
				restart();
				return;
			}
			placeFood();
			growing++;
			occupied++;
		}
	}

	function put(x:Int, y:Int, cell:Cell)
		cells[y * width + x] = cell;

	function placeFood() {
		while (true) {
			final x = Std.random(width), y = Std.random(height);
			if (at(x, y) == NOTHING) {
				put(x, y, FOOD);
				return;
			}
		}
	}

	// The board has no walls: what leaves on one side comes back on the other.

	function moveX(x:Int, to:Cell):Int
		return (x + (to == RIGHT ? 1 : to == LEFT ? width - 1 : 0)) % width;

	function moveY(y:Int, to:Cell):Int
		return (y + (to == DOWN ? 1 : to == UP ? height - 1 : 0)) % height;
}
