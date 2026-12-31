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

The other SDL libraries are separate classes, and a program only needs the ones it uses:

| | |
|---|---|
| SDL 3.4.22 | `sdl3.SDL` |
| SDL_image 3.4.10 | `sdl3.image.IMG` |
| SDL_ttf 3.2.2 | `sdl3.ttf.TTF` |
| SDL_mixer 3.2.6 | `sdl3.mixer.MIX` |
| SDL_net 3.2.0 | `sdl3.net.NET` |
| SDL_shadercross 3.0.0 | `sdl3.shadercross.ShaderCross` |

![The showcase](docs/showcase.webp)

There are 50 [examples](examples/README.md), most of them ports of SDL's own. `python3 examples/run.py demo/showcase` runs
the one in the picture. It uses all the libraries at once and lists what works on your computer.

## Status

Early. Everything is generated from the SDL headers: 1500 functions, 140 structs, and the callbacks.

| | HashLink | hxcpp |
|---|---|---|
| macOS (Apple silicon) | tested | tested |
| Windows x64 | tested | tested |
| Linux x64 | tested without a real GPU or desktop | tested without a real GPU or desktop |
| Linux arm64 | not tested | tested in an emulator only |

The tests use a hidden window, a silent sound device and faked input. The oldest HashLink that works is 1.12.
On Windows, drawing to a window was tested with Direct3D 12 and Vulkan, on an Intel GPU.
On Linux, HashLink 1.16 passes, but a nightly build of the coming 2.0 (458d8cc) crashed at random in the garbage
collector test. The reason is not known yet.

[`docs/coverage.md`](docs/coverage.md) lists everything that is not bound, with the reason.

## Setup

Needs Haxe 4.3 and a 64-bit system.

```sh
haxelib dev hxsdl3 path/to/hxsdl3
haxelib run hxsdl3 install         # downloads the SDL libraries for this computer
```

There is no release yet, so `install` has nothing to download today. Until then `docs/natives.md` tells how to build the
libraries, and the "Packs" workflow keeps them as artifacts.

- **hxcpp:** nothing else. The glue is compiled with your program and the libraries are copied next to it. Use
  hxcpp 4.3.184 or newer on Apple silicon.
- **HashLink:** `haxelib run hxsdl3 copy <folder>` puts the `.hdll` files and the SDL libraries next to your `.hl` file.

[`docs/natives.md`](docs/natives.md) has the list of platforms and tells how the libraries are made.

## Things to know

- **Structs** are classes: `new Rect()`. `new Rect(8)` is an array of eight; `rects.at(3)` is one of them.
  Small ones can be made with their values: `FRect.of(10, 10, 64, 64)`. Their memory is native, zeroed, and freed by
  the garbage collector. Whatever you assign to a pointer field stays alive with the struct, if the struct is yours.
  SDL's own structs cannot keep Haxe memory alive.
- **Out parameters** use `Int32Ref`, `FloatRef`, `PtrRef` and so on: `SDL.GetWindowSize(window, w, h); w.value`.
  Handles come back as pointers: `new Window(ref.value)`.
- **Callbacks** are closures: `SDL.AddTimer(100, (id, interval) -> interval)`. There is no `userdata`, a closure has
  its own. They stay alive as long as SDL may call them. Audio, timer and thread callbacks run on other threads, so
  what they share with the main thread needs a mutex or an `AtomicInt`.
- **`void *`** accepts structs, refs, `Mem` and `haxe.io.Bytes`.
- **Handles** (`Window`, `GPUDevice`, ...) are plain pointers. You destroy them, as in C.
- **Strings** are converted for you, and strings SDL allocates for the caller are freed for you. Arrays it
  allocates are not: call `SDL.free`.
- `Uint32` is `Int`, so values above 2^31 look negative. 64-bit integers are `haxe.Int64`.
  `Int64.toInt` throws when the value does not fit: subtract or divide first, for example with `GetTicksNS`.
- `SDL.GetBasePath()` is the folder of the running program, which is that of `hl` on HashLink.
- Use after destroy and wrong array sizes crash, as they do in C.

## Patches and differences

SDL, HashLink and hxcpp are used as they are published. This is everything that hxsdl3 changes or works around:

- **HashLink on Windows** (`native/delayload.c`). `hl.exe` comes with an `SDL3.dll` of its own, often an older one, which
  Windows would load first. The `.hdll` files load the SDL libraries next to them instead.
- **HashLink 1.12 to 1.15** (`native/hxsdl3_runtime_hl.h`). They do not export the function that prints an uncaught
  exception, so callbacks use a copy of it. On Windows, `hl.h` also turns names like `CreateWindow` into macros, so there
  the glue defines its functions without them.
- **The SDL libraries for macOS** (`tools/natives.py`). The official frameworks become plain `.dylib` files: other install
  names and search path, and a new ad hoc signature.
- **The SDL libraries for Linux** (`tools/linux`). Built here, because there are no official ones: without sndio, and with
  `--undefined-version`, because libtiff's symbol list does not suit the linker lld.
- **SDL_shadercross** (`tools/shadercross.sh`). Built here, because it has no releases. On Windows it comes with Microsoft's
  own DXC. On Linux DXC is built without zlib, and the name inside `libdxil.so` is corrected so that DXC finds it.
- No source file of an SDL library is changed. [`docs/natives.md`](docs/natives.md#changes-to-the-libraries) has every build
  option that differs from the defaults.
- **Functions that differ from C** (`native/hxsdl3_shims.h`):
  - The functions with a format and `...` (`Log`, `SetError`, `IOprintf`, ...) take one finished string.
  - `SetLogOutputFunction(null)` brings back the default output. In C it turns logging off.
  - `SetTLS` has no destructor.
  - `wchar_t` strings of the `hid_` functions are normal strings.
  - `CallEnumerateDirectoryCallback` and `WideToUTF8` are extra.

## Bugs in the libraries

We found these while testing and do not patch them:

- **SDL_mixer 3.2.6:** `MIX.CreateSineWaveAudio` with a length plays garbage at its end. Make it endless (`-1`) and set
  `MIX.PROP_PLAY_MAX_MILLISECONDS_NUMBER` when you play it.
- **SDL 3.4.22:** a renderer from `CreateGPURenderer` stops with the assertion "Viewport size exceeds current render target
  dimensions" when its window grows, if the `GPUDevice` is in debug mode. Turn debug mode off for such a device.
  `CreateGPUDeviceWithProperties` has it on by default.
- **SDL 3.4.22:** `GlobDirectory` with `CASEINSENSITIVE` finds nothing when the path has a letter that gets longer or
  shorter in lower case, such as `İ`.

## Development

```sh
python3 tools/generate.py      # regenerate from native/include, needs clang
python3 tests/run.py           # both targets, needs HashLink; --cube also draws a picture with the GPU
python3 tests/examples/check.py   # builds and runs every example
```

Without a desktop, in an SSH session for example, set `SDL_GPU_DRIVER=vulkan` on Windows, because Direct3D 12 cannot draw to
a window there. On Linux use `xvfb-run -a`.

To move to a new SDL version, replace the headers in `native/include` and run the generator. The C compiler checks
every struct size and field offset, so a mismatch is a build error.

## License

MIT. The SDL headers in `native/include` are under the zlib license.
