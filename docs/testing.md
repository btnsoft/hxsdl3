# Testing

`tests/run.py` makes 295 checks on each target, and `tests/examples/check.py` builds and runs all 50 examples. They use a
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

A nightly build of HashLink 2.0 (458d8cc) crashed at random in the garbage collector test on Linux. The reason is not
known yet.

Without a desktop, in an SSH session for example, set `SDL_GPU_DRIVER=vulkan` on Windows, because Direct3D 12 cannot draw to
a window there. On Linux use `xvfb-run -a`.

## Bugs in the libraries

We found these while testing and do not patch them:

- **SDL_mixer 3.2.6:** `MIX.CreateSineWaveAudio` with a length plays garbage at its end. Make it endless (`-1`) and set
  `MIX.PROP_PLAY_MAX_MILLISECONDS_NUMBER` when you play it.
- **SDL 3.4.22:** a renderer from `CreateGPURenderer` stops with the assertion "Viewport size exceeds current render target
  dimensions" when its window grows, if the `GPUDevice` is in debug mode. Turn debug mode off for such a device.
  `CreateGPUDeviceWithProperties` has it on by default.
- **SDL 3.4.22:** `GlobDirectory` with `CASEINSENSITIVE` finds nothing when the path has a letter that gets longer or
  shorter in lower case, such as `İ`.
