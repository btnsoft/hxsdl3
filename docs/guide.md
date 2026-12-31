# SDL in Haxe

- **Structs** are classes: `new Rect()`. `new Rect(8)` is an array of eight; `rects.at(3)` is one of them.
  Small ones can be made with their values: `FRect.of(10, 10, 64, 64)`. Their memory is native, zeroed, and freed by
  the garbage collector. Whatever you assign to a pointer field stays alive with the struct, if the struct is yours.
  SDL's own structs cannot keep Haxe memory alive.
- **Out parameters** use `Int32Ref`, `FloatRef`, `PtrRef` and so on: `SDL.GetWindowSize(window, w, h); w.value`.
  Handles come back as pointers: `new Window(ref.value)`.
- **Callbacks** are closures: `SDL.AddTimer(100, (id, interval) -> interval)`. There is no `userdata`, a closure has
  its own. They stay alive as long as SDL may call them, and `SDL.Quit` ends them. Audio, timer and thread callbacks run on other threads, so
  what they share with the main thread needs a mutex or an `AtomicInt`.
- **Fields** that the SDL headers call read-only, such as `surface.w`, have no setter.
- **`void *`** accepts structs, refs, `Mem` and `haxe.io.Bytes`.
- **Handles** (`Window`, `GPUDevice`, ...) are plain pointers. You destroy them, as in C.
  `Texture`, `Surface` and `Palette` have fields, so they are structs: `==` compares the Haxe objects. To ask whether SDL
  returned the same one, compare `Mem.address(a) == Mem.address(b)`.
- **Strings** are converted for you, and strings SDL allocates for the caller are freed for you. Arrays it
  allocates are not: call `SDL.free`.
- `Uint32` is `Int`, so values above 2^31 look negative. 64-bit integers are `haxe.Int64`.
  `Int64.toInt` throws when the value does not fit: subtract or divide first, for example with `GetTicksNS`.
- `SDL.GetBasePath()` is the folder of the running program, which is that of `hl` on HashLink.
- Use after destroy and wrong array sizes crash, as they do in C.

## Functions that differ from C

They are in `native/hxsdl3_shims.h`.

- The functions with a format and `...` (`Log`, `SetError`, `IOprintf`, ...) take one finished string.
- `SetLogOutputFunction(null)` brings back the default output. In C it turns logging off.
- `SetTLS` has no destructor.
- `wchar_t` strings of the `hid_` functions are normal strings.
- `CallEnumerateDirectoryCallback` and `WideToUTF8` are extra.

## Workarounds for HashLink

- **HashLink on Windows** (`native/delayload.c`). `hl.exe` comes with an `SDL3.dll` of its own, often an older one, which
  Windows would load first. The `.hdll` files load the SDL libraries next to them instead.
- **HashLink 1.12 to 1.15** (`native/hxsdl3_runtime_hl.h`). They do not export the function that prints an uncaught
  exception, so callbacks use a copy of it. On Windows, `hl.h` also turns names like `CreateWindow` into macros, so there
  the glue defines its functions without them.
