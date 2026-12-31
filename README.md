# hxsdl3

SDL3 for Haxe, on HashLink and hxcpp. The same Haxe code runs on both.

You write only Haxe. The binding is the plain SDL API: a function, struct or value has its C name
without the `SDL_` prefix, so the [SDL wiki](https://wiki.libsdl.org/SDL3/FrontPage) is the documentation.

```haxe
import sdl3.*;

class Main {
	static function main() {
		SDL.Init(InitFlags.VIDEO | InitFlags.GAMEPAD);
		final window = SDL.CreateWindow("Hello", 960, 600, WindowFlags.RESIZABLE);
		final event = new Event();
		while (true) {
			while (SDL.WaitEvent(event)) switch (event.type : EventType) {
				case QUIT: return SDL.Quit();
				case KEY_DOWN: trace(SDL.GetKeyName(event.key.key));
				case _:
			}
		}
	}
}
```

[`examples/cube`](examples/cube/Cube.hx) draws a cube with SDL_GPU and uses a gamepad and audio.

## Status

Early. SDL 3.4.22: 966 functions, 109 structs and 91 enums, generated from the SDL headers.

| | HashLink | hxcpp |
|---|---|---|
| macOS (Apple silicon) | tested | tested |
| Windows, Linux | not tested yet | not tested yet |

Not there yet:

- **Callbacks.** Functions that take one (audio callbacks, event filters, file dialogs, timers) are not
  bound. Audio works by queueing data with `SDL.PutAudioStreamData`.
- **Prebuilt SDL libraries.** For now you provide SDL3 yourself, see below.
- SDL_image, SDL_ttf, SDL_mixer, SDL_net and SDL_shadercross.

[`docs/coverage.md`](docs/coverage.md) lists everything that is not bound, with the reason. Only 64-bit
platforms are supported.

## Setup

Needs Haxe 4.3. Put the SDL 3.4 library (`libSDL3.dylib`, `libSDL3.so` or `SDL3.dll` with `SDL3.lib`)
in `native/lib`, then:

```sh
haxelib dev hxsdl3 path/to/hxsdl3
```

- **hxcpp:** nothing else. The glue is compiled with your program. Use hxcpp 4.3.184 or newer on Apple silicon.
- **HashLink:** run `HASHLINK=path/to/hashlink tools/build_hdll.sh` once and put `hxsdl3.hdll` and the SDL
  library next to your `.hl` file.

## Things to know

- **Structs** are classes: `new Rect()`. `new Rect(8)` is an array of eight; `rects.at(3)` is one of them.
  Their memory is native, zeroed, and freed by the garbage collector. Whatever you assign to a pointer
  field stays alive with the struct.
- **Out parameters** use `Int32Ref`, `FloatRef`, `PtrRef` and so on: `SDL.GetWindowSize(window, w, h); w.value`.
- **`void *`** accepts structs, refs, `Mem` and `haxe.io.Bytes`.
- **Handles** (`Window`, `GPUDevice`, ...) are plain pointers. You destroy them, as in C.
- **Strings** are converted for you, and strings SDL allocates for the caller are freed for you. Arrays it
  allocates are not: call `SDL.free`.
- `Uint32` is `Int`, so values above 2^31 look negative. 64-bit integers are `haxe.Int64`.
- Use after destroy and wrong array sizes crash, as they do in C.

## Development

```sh
python3 tools/generate.py      # regenerate from native/include, needs clang
HASHLINK=... tests/run.sh      # both targets
```

To move to a new SDL version, replace `native/include/SDL3` and run the generator. The C compiler checks
every struct size and field offset, so a mismatch is a build error.

## License

MIT. The SDL headers in `native/include/SDL3` are under the zlib license.
