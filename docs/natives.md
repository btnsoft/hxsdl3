# Native libraries

The SDL libraries and the HashLink files (`.hdll`) live in `native/lib/<platform>/`. They are not in git.

```sh
haxelib run hxsdl3 install                      # for this computer
haxelib run hxsdl3 install windows-x64 macos    # for others
haxelib run hxsdl3 copy bin image mixer         # SDL3, SDL3_image and SDL3_mixer next to a program in bin/
```

`install` downloads a pack from the GitHub release and compares it with the SHA-256 in `native/packs.json`. Set
`HXSDL3_PACKS` to a folder or URL to take the packs from somewhere else; the hash still has to match. `copy` without
library names copies everything, and `--platform` selects another platform. SDL_shadercross is large because of
Microsoft's shader compiler, so leave it out when you compile your shaders beforehand.

## What there is

| Platform | SDL, image, ttf, mixer, net | SDL_shadercross | HashLink |
|---|---|---|---|
| `macos` (arm64 and x86_64) | official, macOS 11 (x86_64: 10.13) | built here, macOS 11 | yes |
| `windows-x64` | official | built here | yes |
| `windows-arm64`, `windows-x86` | official | built here | no |
| `linux-x64`, `linux-arm64` | built here, glibc 2.28 | built here | yes |
| `android-*` (4 ABIs) | official, with `SDL3.jar` | built here, no HLSL | no |
| `ios`, `tvos` (device and simulator) | official `.xcframework` | no | no |

"Official" files are the ones from the libsdl-org releases. On macOS their frameworks are turned into plain
`.dylib` files, which find each other next to a program, and are signed again (ad hoc, as the originals).

- The `.hdll` files are built with HashLink 1.16.
- On Linux SDL finds X11, Wayland, PipeWire, PulseAudio, ALSA and so on at run time and needs none of them.
- Optional formats are separate libraries, and SDL_image and SDL_mixer work without them: AVIF, WebP and TIFF for
  images, Opus, WavPack, tracker and game music for audio. The official SDL_mixer for macOS, iOS, tvOS and Android
  has none of its optional formats.
- On Linux and Android the `.so` files keep the names that SDL gives them. `libSDL3.so` next to `libSDL3.so.0` is a
  one-line script for the linker, not a library.
- The licenses are in `licenses/`, for the optional libraries as well. Ship them with your program.

## Making them

| | |
|---|---|
| `tools/natives.py` | official archives, pinned in `tools/natives.json`; macOS, iOS and tvOS need a Mac to read the `.dmg` |
| `tools/linux/run.sh` | Linux x64 and arm64 in Docker, on an x86_64 machine |
| `tools/shadercross.sh` | SDL_shadercross with SPIRV-Cross and DXC |
| `tools/build_hdll.py` | the `.hdll` files, for the system it runs on |
| `tools/pack.py` | the packs in `build/packs`, and `native/packs.json` |

`.github/workflows/packs.yml` does all of it and explains how to make a release.
