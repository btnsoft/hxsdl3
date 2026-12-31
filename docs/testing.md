# Testing

`tests/run.py` makes 301 checks on each target, and `tests/examples/check.py` builds and runs all 50 examples. They use a
hidden window, a silent sound device and faked input. With `--packed` the tests use the zip that users download.

Many of them follow the tests of others: SDL's own suite, [sdl3-rs](https://github.com/vhspace/sdl3-rs) and
[ppy/SDL3-CS](https://github.com/ppy/SDL3-CS). With `SDL_VIDEO_DRIVER=dummy` a few more try the clipboard and the
tray, which otherwise belong to you. `tests/packs.py` tries `install` and `copy` with small made-up packs.

| | HashLink | C++ | Drawing to a window |
|---|---|---|---|
| macOS, Apple silicon | nightly, also with `.hdll` files built for 1.16 | yes | Metal |
| macOS, Intel | not run | not run | not tested |
| Windows x64 | 1.12 to 1.16 and nightly | yes | Direct3D 12 and Vulkan, on an Intel GPU |
| Linux x64 | 1.16 | yes | Vulkan in software, in a container with Xvfb |
| Linux arm64 | not tested | yes | not tested, only to a texture with Vulkan in software |
| Windows arm64 | no `.hdll` files | not run | not tested |

The showcase was also used by hand on macOS (both targets) and Windows (HashLink), on Windows with sound, camera, dialogs
and full screen.

The C++ column was tested with hxcpp 4.3.184. On macOS it was tested with
[libhxcpp](https://github.com/openfl/libhxcpp) 6.2.2 too, which the tests use from now on.

Without a desktop, in an SSH session for example, set `SDL_GPU_DRIVER=vulkan` on Windows, because Direct3D 12 cannot draw to
a window there. On Linux use `xvfb-run -a`.

## An hour of everything

Calls, structs, strings, events, GPU copies, drawing, threads, timers and audio callbacks, again and again, with every
result checked. On an M4, stopped after 54 minutes:

| | Wrong results | Speed | Memory |
|---|---|---|---|
| C++ | none in 704,000 rounds | the same at the end | 142 to 144 MB |
| HashLink 1.16, x64 with Rosetta | none in 215,000 rounds | the same at the end | 121 to 142 MB |

HashLink keeps at least 16 bytes each time a thread is registered, which happens for every callback on another thread.
It does so without hxsdl3 too.

## HashLink 2.0

Development builds of HashLink 2.0 (458d8cc, e24dc8f and cfe0800) damage memory or crash when a second thread allocates
while the main thread works. We saw it on Apple silicon within seconds, also when the thread was HashLink's own and not
one of SDL's. The reason is not known. `HL_GC_CONCURRENT=0` and `HL_GC_THREADS=1` do not help. 458d8cc also crashed
at random in our garbage collector test on Linux.

HashLink 1.16 and C++ did not show it. Without callbacks from other threads, HashLink 2.0 ran for 20 minutes without
a wrong result.

## Bugs in the libraries

We found these while testing and do not patch them:

- **SDL_mixer 3.2.6:** `MIX.CreateSineWaveAudio` with a length plays garbage at its end. Make it endless (`-1`) and set
  `MIX.PROP_PLAY_MAX_MILLISECONDS_NUMBER` when you play it.
- **SDL 3.4.22:** a renderer from `CreateGPURenderer` stops with the assertion "Viewport size exceeds current render target
  dimensions" when its window grows, if the `GPUDevice` is in debug mode. Turn debug mode off for such a device.
  `CreateGPUDeviceWithProperties` has it on by default.
- **SDL 3.4.22:** `GlobDirectory` with `CASEINSENSITIVE` finds nothing when the path has a letter that gets longer or
  shorter in lower case, such as `İ`.
