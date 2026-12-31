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
| SDL_shadercross 3.0.0 (a development tool for desktop) | `sdl3.shadercross.ShaderCross` |

There are 49 [examples](examples/README.md), most of them ports of SDL's own. `python3 examples/run.py renderer/geometry`
runs one.

## Status

Early. Everything is generated from the SDL headers: 1500 functions, 140 structs, and the callbacks.

| | HashLink | hxcpp |
|---|---|---|
| macOS (Apple silicon) | tested | tested |
| Windows, Linux | not tested yet | not tested yet |
| Android (arm64, armv7) | no | tested on one tablet with Android 16 |
| Android (x86, x86_64), iOS, tvOS | no | not tested |

[`docs/coverage.md`](docs/coverage.md) lists everything that is not bound, with the reason.

## Setup

Needs Haxe 4.3.

```sh
haxelib dev hxsdl3 path/to/hxsdl3
haxelib run hxsdl3 install         # downloads the SDL libraries for this computer
```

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

- **hxcpp on Android arm64** (`native/hxcpp_android_registers.h`). hxcpp 4.3.184 finds objects that are only in CPU
  registers with `setjmp`, but Android's `setjmp` scrambles the registers it saves. The garbage collector then frees
  objects that are in use, and programs with threads crash at random, also without SDL. When a program uses hxsdl3,
  its Android arm64 build compiles the hxcpp runtime with a replacement that saves the registers as they are. Your
  hxcpp installation is not modified. This can go once hxcpp is fixed.
- **HashLink on Windows** (`native/delayload.c`). `hl.exe` comes with an `SDL3.dll` of its own, often an older one, which
  Windows would load first. The `.hdll` files load the SDL libraries next to them instead.
- **SDL_ttf on 64-bit Android** (`tools/android_ttf.sh`). The official library is not aligned for devices with 16 KB
  memory pages, so it is built again from the same source with that alignment.
- **The SDL libraries for macOS** (`tools/natives.py`). The official frameworks become plain `.dylib` files: other install
  names and search path, and a new ad hoc signature.
- **The SDL libraries for iOS and tvOS** (`tools/natives.py`). The official `.xcframework` files without debug symbols and
  without the slices of the other systems.
- **The SDL libraries for Linux** (`tools/linux`). Built here, because there are no official ones: without sndio, and with
  `--undefined-version`, because libtiff's symbol list does not suit the linker lld.
- **SDL_shadercross** (`tools/shadercross.sh`). Built here, because it has no releases. On Windows it comes with Microsoft's
  own DXC.
- No source file of an SDL library is changed. [`docs/natives.md`](docs/natives.md#changes-to-the-libraries) has every build
  option that differs from the defaults.
- **Functions that differ from C** (`native/hxsdl3_shims.h`):
  - The functions with a format and `...` (`Log`, `SetError`, `IOprintf`, ...) take one finished string.
  - `SetLogOutputFunction(null)` brings back the default output. In C it turns logging off.
  - `SetTLS` has no destructor.
  - `wchar_t` strings of the `hid_` functions are normal strings.
  - `CallEnumerateDirectoryCallback` and `WideToUTF8` are extra.

## Android

`python3 tools/android.py examples/cube/cpp.hxml --id org.example.cube --name Cube --install` builds an .apk without
Gradle and starts it on the connected device. It needs `ANDROID_HOME`, `ANDROID_NDK_ROOT` and `JAVA_HOME`.

- `CreateGPUDevice` asks for features that many devices lack, clip distance for example, and then finds no driver. Use
  `CreateGPUDeviceWithProperties` and turn off what you do not need, and set `enable_depth_clip` in your pipelines.
- SDL 3.4.22 can crash in `WaitAndAcquireGPUSwapchainTexture` when the app was in the background
  ([SDL issue 16878](https://github.com/libsdl-org/SDL/issues/16878)). We do not patch SDL. Draw nothing while the
  window has no `SDL.PROP_WINDOW_ANDROID_WINDOW_POINTER`. The [cube](examples/cube/Cube.hx) shows both.

## Development

```sh
python3 tools/generate.py      # regenerate from native/include, needs clang
python3 tests/run.py           # both targets, needs HashLink
```

To move to a new SDL version, replace the headers in `native/include` and run the generator. The C compiler checks
every struct size and field offset, so a mismatch is a build error.

## License

MIT. The SDL headers in `native/include` are under the zlib license.
