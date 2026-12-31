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
| `android-*` (4 ABIs) | official, with `SDL3.jar` | no | no |
| `ios`, `tvos` (device and simulator) | official `.xcframework` | no | no |

SDL_shadercross is a development tool for desktop systems: compile your shaders there, and ship the result with the
mobile app.

"Official" files are the ones from the libsdl-org releases. On macOS their frameworks are turned into plain
`.dylib` files, which find each other next to a program, and are signed again (ad hoc, as the originals).

- The `.hdll` files are built with HashLink 1.16.
- On Linux SDL finds X11, Wayland, PipeWire, PulseAudio, ALSA and so on at run time and needs none of them.
- Optional formats are separate libraries, and SDL_image and SDL_mixer work without them: AVIF, WebP and TIFF for
  images, Opus, WavPack, tracker and game music for audio. The official files for macOS, iOS and tvOS
  have none of the audio ones, and those for Android have no optional format at all.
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

## Changes to the libraries

No source file of SDL, SDL_image, SDL_ttf, SDL_mixer, SDL_net, SDL_shadercross, SPIRV-Cross, DXC or the codec
libraries is changed. All are built from the commits in `tools/sources.sh`, and that commit's submodules.

**Official files that are changed after the download**

| What | Why | Until |
|---|---|---|
| macOS: `X.framework/.../X` becomes `libX.dylib`: install name, names of its dependencies, search path `@loader_path`, new ad hoc signature | hxcpp and HashLink load plain files next to the program | it stays |
| iOS, tvOS: each `.xcframework` keeps the slices of one system, without debug symbols | size | it stays |
| `libSDL3_ttf.so` for `android-arm64-v8a` and `android-x86_64` is built again (`tools/android_ttf.sh`) | the one in SDL_ttf 3.2.2 is linked for 4 KB pages and does not load on devices with 16 KB pages; the other libraries are fine | an SDL_ttf release with 16 KB pages |

The Windows files and the other Android files are the original ones.

**Libraries built here: options that differ from the defaults**

| Library | Options | Why |
|---|---|---|
| All | Release, no tests, samples or install step; stripped | |
| All on Linux | clang with lld, `-Wl,--undefined-version`; search path `$ORIGIN` only | lld, unlike GNU ld, rejects libtiff's symbol list, which also names Windows functions |
| SDL on Linux | `SDL_SNDIO=OFF`, `SDL_RPATH=OFF`; headers of PipeWire, libdecor, liburing and the kernel from AlmaLinux 9 | sndio is not in AlmaLinux; the versions in AlmaLinux 8 are too old for SDL |
| SDL_image on Linux | `SDLIMAGE_VENDORED=ON`, `SDLIMAGE_STRICT=ON` | its own copies of the codecs; stop when one is missing. JPEG XL stays off, as by default |
| SDL_ttf on Linux, Android 64-bit | `SDLTTF_VENDORED=ON`, `SDLTTF_STRICT=ON`; Android: `-z max-page-size=16384`, C++ runtime linked in | as above |
| SDL_mixer on Linux | `SDLMIXER_VENDORED=ON`, `SDLMIXER_STRICT=ON`, `SDLMIXER_FLAC_LIBFLAC=OFF`, `SDLMIXER_MP3_MPG123=OFF`, `SDLMIXER_VORBIS_VORBISFILE=OFF` | the decoders inside SDL_mixer read these formats, as in the official Windows files |
| SDL_net on Linux | none | |
| SDL_shadercross | `SDLSHADERCROSS_STATIC=OFF`, `SDLSHADERCROSS_CLI=OFF`; `SDLSHADERCROSS_VENDORED=ON` except on Windows; macOS: arm64 and x86_64 for macOS 11; Windows: C++ runtime linked in | only the shared library is used |
| SPIRV-Cross | shared; Windows: C++ runtime linked in | no Visual C++ redistributable needed |
| DXC on macOS and Linux | the options that SDL_shadercross sets; linux-arm64 takes the code generator (tablegen) from a separate x64 build | it is a cross build |
| DXC on Windows | not built: Microsoft's release 1.9.2602, the one that SDL_shadercross pins | |
