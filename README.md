# hxsdl3

SDL3 for Haxe, on HashLink and C++. The same Haxe code runs on both.

![The showcase](docs/showcase.webp)

- **The SDL3 API**, with the GPU part, plus SDL_image, SDL_ttf, SDL_mixer, SDL_net and SDL_shadercross.
- **Direct3D 12, Vulkan and Metal** from the same code. Shaders can be written once in HLSL.
- **No C to write and no SDL to build.** The libraries come ready made for Windows, macOS and Linux.
- **Made for Haxe:** closures as callbacks, structs that the garbage collector frees, typed enums and flags.
- **Generated from the SDL headers:** 1500 functions and 140 structs, whose layout the C compiler checks.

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

## Libraries

A program only needs the ones it uses:

| | |
|---|---|
| SDL 3.4.22 | `sdl3.SDL` |
| SDL_image 3.4.10 | `sdl3.image.IMG` |
| SDL_ttf 3.2.2 | `sdl3.ttf.TTF` |
| SDL_mixer 3.2.6 | `sdl3.mixer.MIX` |
| SDL_net 3.2.0 | `sdl3.net.NET` |
| SDL_shadercross 3.0.0 | `sdl3.shadercross.ShaderCross` |

## Examples

There are 50 [examples](examples/README.md), most of them ports of SDL's own. The one in the picture uses all the
libraries at once and lists what works on your computer:

```sh
python3 examples/run.py demo/showcase
```

## Platforms

| | HashLink | C++ |
|---|---|---|
| Windows x64 | yes | yes |
| macOS, Apple silicon | yes | yes |
| Linux x64 | yes | yes |
| Linux arm64 | | yes |
| Windows arm64 | | built, not run yet |

HashLink 1.12 or newer, Haxe 4.3. [`docs/testing.md`](docs/testing.md) tells what was tested where.

**HashLink on Apple silicon:** it needs a development build of HashLink 2.0, and those can damage memory when a second
thread allocates. If you use timers, audio callbacks or threads there, build for C++, or run the x64 version of
HashLink 1.16 with Rosetta. The details are in [`docs/testing.md`](docs/testing.md#hashlink-20).

## Setup

```sh
haxelib dev hxsdl3 path/to/hxsdl3
haxelib run hxsdl3 install         # downloads the SDL libraries for this computer
```

- **C++:** we use and recommend [libhxcpp](https://github.com/openfl/libhxcpp), which continues hxcpp:
  `haxelib install libhxcpp`, then `haxelib run libhxcpp setup`. The glue is compiled with your program and the SDL
  libraries are copied next to it. hxcpp works too, on Apple silicon from 4.3.184 on.
- **HashLink:** `haxelib run hxsdl3 copy <folder>` puts the `.hdll` files and the SDL libraries next to your `.hl` file.

`install` needs the first release, which is not out yet. Until then, [`docs/natives.md`](docs/natives.md) tells how to
build the libraries.

## Documentation

- [SDL wiki](https://wiki.libsdl.org/SDL3/FrontPage): every function, under its C name
- [`docs/guide.md`](docs/guide.md): how structs, pointers, callbacks and strings look in Haxe
- [`docs/coverage.md`](docs/coverage.md): the few functions that only make sense in C and are left out
- [`docs/natives.md`](docs/natives.md): the native libraries and how they are made
- [`docs/testing.md`](docs/testing.md): what was tested, and bugs we found in the libraries

## Patches

No source file of SDL, its libraries, HashLink, libhxcpp or hxcpp is changed. What differs from the originals:

- **macOS:** the official frameworks are turned into plain `.dylib` files and signed again.
- **Linux:** the SDL libraries are built here, because there are no official ones. The name inside `libdxil.so` is corrected.
- **SDL_shadercross:** built here, because it has no releases.
- **HashLink on Windows:** the `.hdll` files load the SDL next to them, not the older one that comes with `hl.exe`.
- **HashLink 1.12 to 1.15:** callbacks use a copy of a HashLink function that these versions do not export.
- **A few functions differ from C**, for example those with `...` take one finished string.

The details are in [`docs/natives.md`](docs/natives.md#changes-to-the-libraries) and
[`docs/guide.md`](docs/guide.md#functions-that-differ-from-c).

## Development

```sh
python3 tools/generate.py      # regenerate from native/include, needs clang
python3 tests/run.py           # both targets, needs HashLink; --cube also draws a picture with the GPU
python3 tests/examples/check.py   # builds and runs every example
```

To move to a new SDL version, replace the headers in `native/include` and run the generator. The C compiler checks
every struct size and field offset, so a mismatch is a build error.

## License

MIT. The SDL headers in `native/include` are under the zlib license.
