# Examples

```sh
python3 examples/run.py                          # list them
python3 examples/run.py renderer/geometry        # HashLink
python3 examples/run.py renderer/geometry cpp    # hxcpp
python3 examples/run.py demo/infinite-monkeys hl --monkeys 500
```

The setup is the one in the main [README](../README.md); for HashLink, run `tools/build_hdll.py` once. The programs are
built in `build/examples`. Each example is one `Main.hx` that depends on nothing but this library. Without the script it
is `haxe -cp examples/renderer/geometry -lib hxsdl3 -main Main -hl main.hl`, with the files it loads from
[`assets`](assets) next to the program.

Most of them are ports of [SDL's own examples](https://examples.libsdl.org/SDL3/), with a normal main loop instead of
the app callbacks. The ones marked with a star are ours.

| | |
|---|---|
| **basics** | |
| [create-window](basics/create-window/Main.hx) * | opens a window without a renderer and prints its events |
| [circular-color-fade](basics/circular-color-fade/Main.hx) * | fades through the color wheel, timed with the performance counter |
| [fps-counter](basics/fps-counter/Main.hx) * | counts frames per second, with and without vsync |
| **renderer** | |
| [clear](renderer/clear/Main.hx) | clears the window with a color that changes |
| [primitives](renderer/primitives/Main.hx) | lines, rectangles and points |
| [lines](renderer/lines/Main.hx) | single lines, connected lines, and a circle of them |
| [points](renderer/points/Main.hx) | many points that move at different speeds |
| [rectangles](renderer/rectangles/Main.hx) | outlined and filled rectangles, one by one and in batches |
| [textures](renderer/textures/Main.hx) | loads a picture and draws it three times |
| [streaming-textures](renderer/streaming-textures/Main.hx) | changes the pixels of a texture every frame |
| [rotating-textures](renderer/rotating-textures/Main.hx) | draws a rotated texture |
| [scaling-textures](renderer/scaling-textures/Main.hx) | draws a texture in changing sizes |
| [geometry](renderer/geometry/Main.hx) | triangles with colors and textures |
| [color-mods](renderer/color-mods/Main.hx) | tints textures |
| [viewport](renderer/viewport/Main.hx) | limits drawing to parts of the window |
| [cliprect](renderer/cliprect/Main.hx) | a clipping rectangle that moves over a picture |
| [read-pixels](renderer/read-pixels/Main.hx) | reads back what was drawn, changes it and draws it again |
| [debug-text](renderer/debug-text/Main.hx) | the built-in 8x8 font |
| [affine-textures](renderer/affine-textures/Main.hx) | a cube made of affine textures |
| [blending](renderer/blending/Main.hx) * | the blend modes, and a custom one |
| **gpu** | |
| [circular-color-fade](gpu/circular-color-fade/Main.hx) * | the smallest SDL_GPU program: a render pass that clears |
| [cube](cube/Cube.hx) * | a cube with shaders, buffers and depth, a gamepad and audio; built with its own [hl.hxml](cube/hl.hxml) or [cpp.hxml](cube/cpp.hxml) |
| **input** | |
| [joystick-polling](input/joystick-polling/Main.hx) | draws the state of a joystick |
| [joystick-events](input/joystick-events/Main.hx) | reports the events of all joysticks |
| [gamepad-polling](input/gamepad-polling/Main.hx) | draws the state of a gamepad on a picture of one |
| [gamepad-events](input/gamepad-events/Main.hx) | reports the events of all gamepads |
| [gamepad-rumble](input/gamepad-rumble/Main.hx) * | the triggers control the two motors |
| **pen** | |
| [drawing-lines](pen/drawing-lines/Main.hx) | draws with a pen, darker with more pressure |
| **audio** | |
| [simple-playback](audio/simple-playback/Main.hx) | generates a sine wave and queues it |
| [simple-playback-callback](audio/simple-playback-callback/Main.hx) | the same, generated in a callback |
| [load-wav](audio/load-wav/Main.hx) | plays a .wav file in a loop |
| [multiple-streams](audio/multiple-streams/Main.hx) | two sounds at once on one device |
| [planar-data](audio/planar-data/Main.hx) | a separate array for each channel |
| **mixer** | |
| [track-playback](mixer/track-playback/Main.hx) * | music and sounds with SDL_mixer |
| **image** | |
| [color-quantization](image/color-quantization/Main.hx) * | loads a .jpg with SDL_image and reduces it to a few colors |
| **ttf** | |
| [text](ttf/text/Main.hx) * | a title and editable text with SDL_ttf |
| **net** | |
| [echo](net/echo/Main.hx) * | a server and a client with SDL_net |
| **camera** | |
| [list](camera/list/Main.hx) * | prints the cameras and their formats |
| [read-and-draw](camera/read-and-draw/Main.hx) | shows a camera |
| [vhs-camera](camera/vhs-camera/Main.hx) * | shows a camera like an old video tape |
| **asyncio** | |
| [load-bitmaps](asyncio/load-bitmaps/Main.hx) | loads several pictures in the background |
| **dialogs** | |
| [message-box](dialogs/message-box/Main.hx) * | a simple message box, and one with its own buttons |
| [file-dialog](dialogs/file-dialog/Main.hx) * | the dialogs to open files, save a file and pick a folder |
| **misc** | |
| [power](misc/power/Main.hx) | the state of the battery |
| [clipboard](misc/clipboard/Main.hx) | copies and pastes text |
| [locale](misc/locale/Main.hx) * | the languages that the user prefers |
| **demo** | |
| [showcase](demo/showcase/Main.hx) * | everything at once: SDL_GPU with shaders made at the start, text, pictures, sound, network, and a list of what works on your computer |
| [snake](demo/snake/Main.hx) | the Snake game |
| [woodeneye-008](demo/woodeneye-008/Main.hx) | a split screen shooter for up to four mice and keyboards |
| [infinite-monkeys](demo/infinite-monkeys/Main.hx) | monkeys hit random keys until they have typed a poem |
| [bytepusher](demo/bytepusher/Main.hx) | a BytePusher virtual machine |

`tests/examples/check.py` compiles all of them except the cube for both targets, runs them without a visible window or
sound, and saves a picture of each to `build/shots`.

## Assets

- `sample.png`, `gamepad_front.png`, `speaker.png` and `icon2x.png` are from SDL's `test` folder, whose
  [license](https://github.com/libsdl-org/SDL/blob/main/test/LICENSE.txt) allows any use. `picture.jpg` is made from
  `sample.png`.
- `left.pcm` and `right.pcm` are the data of SDL's planar-data example, which is in the public domain.
- `music.wav` and `chime.wav` were made for these examples.
- The four pictures of the showcase were made for it with an image generator.
- `Roboto-Regular.ttf` is Copyright 2011 Google Inc., under the [Apache License 2.0](assets/Roboto-LICENSE.txt). It was
  reduced to Latin, Greek and Cyrillic letters.
