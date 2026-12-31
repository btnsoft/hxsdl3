import haxe.Int64;
import haxe.io.Bytes;
import haxe.io.Path;
import sdl3.*;

/**
	An implementation of the BytePusher VM. Start it with the name of a BytePusher file, or drop one on the window.

	For example programs and more information about BytePusher, see https://esolangs.org/wiki/BytePusher

	Port of SDL's examples/demo/04-bytepusher (public domain).
**/
class Main {
	static inline final SCREEN_W = 256;
	static inline final SCREEN_H = 256;
	static inline final RAM_SIZE = 0x1000000;
	static inline final FRAMES_PER_SECOND = 60;
	static inline final SAMPLES_PER_FRAME = 256;
	static inline final MAX_AUDIO_LATENCY_FRAMES = 5;

	// The first bytes of the memory are the devices of the machine.
	static inline final IO_KEYBOARD = 0;
	static inline final IO_PC = 2;
	static inline final IO_SCREEN_PAGE = 5;
	static inline final IO_AUDIO_BANK = 6;

	static final ram = Bytes.alloc(RAM_SIZE + 8);
	static var renderer:Renderer;
	static var audio:AudioStream;
	static var status = "";
	static var statusTicks = 0;
	static var displayHelp = true;

	static function main() {
		SDL.SetAppMetadata("SDL 3 BytePusher", "1.0", "com.example.SDL3BytePusher");
		SDL.SetAppMetadataProperty(SDL.PROP_APP_METADATA_URL_STRING, "https://examples.libsdl.org/SDL3/demo/04-bytepusher/");
		SDL.SetAppMetadataProperty(SDL.PROP_APP_METADATA_CREATOR_STRING, "SDL team");
		SDL.SetAppMetadataProperty(SDL.PROP_APP_METADATA_COPYRIGHT_STRING, "Placed in the public domain");
		SDL.SetAppMetadataProperty(SDL.PROP_APP_METADATA_TYPE_STRING, "game");

		if (!SDL.Init(InitFlags.AUDIO | InitFlags.VIDEO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		var zoom = 2;
		final bounds = new Rect();
		if (SDL.GetDisplayUsableBounds(SDL.GetPrimaryDisplay(), bounds)) {
			final zoomW = Std.int((bounds.w - bounds.x) * 2 / 3 / SCREEN_W);
			final zoomH = Std.int((bounds.h - bounds.y) * 2 / 3 / SCREEN_H);
			zoom = Std.int(Math.max(1, Math.min(zoomW, zoomH)));
		}

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("SDL 3 BytePusher", SCREEN_W * zoom, SCREEN_H * zoom, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		renderer = new Renderer(rendererRef.value);
		SDL.SetRenderLogicalPresentation(renderer, SCREEN_W, SCREEN_H, RendererLogicalPresentation.INTEGER_SCALE);

		// The colors are a 6x6x6 cube, and black for the rest.
		final palette = SDL.CreatePalette(256);
		for (i in 0...256) {
			final color = palette.colors.at(i);
			final inCube = i < 6 * 6 * 6;
			color.r = inCube ? Std.int(i / 36) * 0x33 : 0;
			color.g = inCube ? Std.int(i / 6) % 6 * 0x33 : 0;
			color.b = inCube ? i % 6 * 0x33 : 0;
			color.a = SDL.ALPHA_OPAQUE;
		}

		final texture = SDL.CreateTexture(renderer, PixelFormat.INDEX8, TextureAccess.STREAMING, SCREEN_W, SCREEN_H);
		if (texture == null)
			throw 'Couldn\'t create texture: ${SDL.GetError()}';
		SDL.SetTexturePalette(texture, palette);
		SDL.SetTextureScaleMode(texture, ScaleMode.NEAREST);

		final spec = new AudioSpec();
		spec.format = AudioFormat.S8;
		spec.channels = 1;
		spec.freq = SAMPLES_PER_FRAME * FRAMES_PER_SECOND;
		audio = SDL.OpenAudioDeviceStream(SDL.AUDIO_DEVICE_DEFAULT_PLAYBACK, spec);
		if (audio == null)
			throw 'Couldn\'t create audio stream: ${SDL.GetError()}';
		SDL.SetAudioStreamGain(audio, 0.1); // examples are loud!
		SDL.ResumeAudioStreamDevice(audio);

		setStatus('renderer: ${SDL.GetRendererName(renderer)}');
		if (Sys.args().length > 0)
			load(Sys.args()[0]);

		final second = Int64.ofInt(SDL.NS_PER_SECOND);
		var lastTick = SDL.GetTicksNS();
		var accumulated = second;
		var keys = 0;
		var positionalInput = false;

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event)) switch (event.type : EventType) {
				case QUIT:
					running = false;
				case DROP_FILE:
					load(event.drop.data);
				case KEY_DOWN:
					if (event.key.key == Keycode.ESCAPE)
						running = false;
					if (event.key.key == Keycode.RETURN) {
						positionalInput = !positionalInput;
						keys = 0;
						setStatus('switched to ${positionalInput ? "positional" : "symbolic"} input');
					}
					keys |= positionalInput ? scancodeMask(event.key.scancode) : keycodeMask(event.key.key);
				case KEY_UP:
					keys &= ~(positionalInput ? scancodeMask(event.key.scancode) : keycodeMask(event.key.key));
				case _:
			}

			final tick = SDL.GetTicksNS();
			accumulated += (tick - lastTick) * FRAMES_PER_SECOND;
			lastTick = tick;
			final updated = accumulated >= second;
			final skipAudio = accumulated >= second * MAX_AUDIO_LATENCY_FRAMES;
			if (skipAudio)
				SDL.ClearAudioStream(audio); // don't let audio fall too far behind

			while (accumulated >= second) {
				accumulated -= second;

				ram.set(IO_KEYBOARD, keys >> 8);
				ram.set(IO_KEYBOARD + 1, keys);

				// This is the whole processor: copy a byte and jump, 65536 times per frame.
				var pc = address(IO_PC);
				for (_ in 0...SCREEN_W * SCREEN_H) {
					ram.set(address(pc + 3), ram.get(address(pc)));
					pc = address(pc + 6);
				}

				if (!skipAudio || accumulated < second) {
					final bank = ram.get(IO_AUDIO_BANK) << 16 | ram.get(IO_AUDIO_BANK + 1) << 8;
					SDL.PutAudioStreamData(audio, ram.sub(bank, SAMPLES_PER_FRAME), SAMPLES_PER_FRAME);
				}
			}

			if (updated)
				SDL.UpdateTexture(texture, null, ram.sub(ram.get(IO_SCREEN_PAGE) << 16, SCREEN_W * SCREEN_H), SCREEN_W);

			SDL.RenderClear(renderer);

			if (displayHelp) {
				print(4, 4, "Drop a BytePusher file in this");
				print(8, 12, "window to load and run it!");
				print(4, 28, "Press ENTER to switch between");
				print(8, 36, "positional and symbolic input.");
			} else {
				SDL.RenderTexture(renderer, texture, null, null);
			}

			if (statusTicks > 0) {
				if (updated)
					statusTicks--;
				print(4, SCREEN_H - 12, status);
			}

			SDL.RenderPresent(renderer);
		}

		SDL.DestroyAudioStream(audio);
		SDL.DestroyTexture(texture);
		SDL.DestroyPalette(palette);
		SDL.Quit(); // this cleans up the window and the renderer, too.
	}

	/** Reads a 24 bit number. **/
	static inline function address(at:Int):Int
		return ram.get(at) << 16 | ram.get(at + 1) << 8 | ram.get(at + 2);

	static function setStatus(text:String) {
		status = text.substr(0, Std.int(SCREEN_W / 8) - 1);
		statusTicks = FRAMES_PER_SECOND * 3;
	}

	static function load(path:String) {
		final name = Path.withoutDirectory(path);
		ram.fill(0, RAM_SIZE, 0);
		SDL.ClearAudioStream(audio);
		try {
			final program = sys.io.File.getBytes(path);
			ram.blit(0, program, 0, Std.int(Math.min(program.length, RAM_SIZE)));
			displayHelp = false;
			setStatus('loaded $name');
		} catch (_) {
			displayHelp = true;
			setStatus('load failed: $name');
		}
	}

	static function print(x:Int, y:Int, text:String) {
		SDL.SetRenderDrawColor(renderer, 0, 0, 0, SDL.ALPHA_OPAQUE);
		SDL.RenderDebugText(renderer, x + 1, y + 1, text);
		SDL.SetRenderDrawColor(renderer, 0xff, 0xff, 0xff, SDL.ALPHA_OPAQUE);
		SDL.RenderDebugText(renderer, x, y, text);
		SDL.SetRenderDrawColor(renderer, 0, 0, 0, SDL.ALPHA_OPAQUE);
	}

	// The keyboard of the machine has 16 keys, 0 to F.

	static function keycodeMask(key:Keycode):Int {
		final index = "0123456789abcdef".indexOf(String.fromCharCode(key));
		return index == -1 ? 0 : 1 << index;
	}

	static function scancodeMask(scancode:Scancode):Int
		return switch (scancode) {
			case _1: 1 << 0x1;
			case _2: 1 << 0x2;
			case _3: 1 << 0x3;
			case _4: 1 << 0xc;
			case Q: 1 << 0x4;
			case W: 1 << 0x5;
			case E: 1 << 0x6;
			case R: 1 << 0xd;
			case A: 1 << 0x7;
			case S: 1 << 0x8;
			case D: 1 << 0x9;
			case F: 1 << 0xe;
			case Z: 1 << 0xa;
			case X: 1 << 0x0;
			case C: 1 << 0xb;
			case V: 1 << 0xf;
			case _: 0;
		}
}
