import haxe.Int64;
import haxe.io.Path;
import sdl3.*;

/**
	Draws two clickable buttons. Each causes a sound to play, fed to either the left or right audio channel through
	separate ("planar") arrays.

	Port of SDL's examples/audio/05-planar-data (public domain).
**/
class Main {
	static function main() {
		SDL.SetAppMetadata("Example Audio Planar Data", "1.0", "com.example.audio-planar-data");
		if (!SDL.Init(InitFlags.VIDEO | InitFlags.AUDIO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/audio/planar-data", 640, 480, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final renderer = new Renderer(rendererRef.value);
		SDL.SetRenderLogicalPresentation(renderer, 640, 480, RendererLogicalPresentation.LETTERBOX);

		final spec = new AudioSpec(); // Uint8 data, stereo, 4000Hz.
		spec.format = AudioFormat.U8;
		spec.channels = 2;
		spec.freq = 4000;
		final stream = SDL.OpenAudioDeviceStream(SDL.AUDIO_DEVICE_DEFAULT_PLAYBACK, spec);
		if (stream == null)
			throw 'Couldn\'t create audio stream: ${SDL.GetError()}';
		SDL.ResumeAudioStreamDevice(stream); // SDL.OpenAudioDeviceStream starts the device paused. Resume it!

		// The audio data: raw PCM samples (Uint8, 1 channel, 4000Hz), in files next to the program.
		final folder = Path.directory(Sys.programPath());
		final leftLength = new Int64Ref(), rightLength = new Int64Ref();
		final left = SDL.LoadFile(Path.join([folder, "left.pcm"]), leftLength);
		final right = SDL.LoadFile(Path.join([folder, "right.pcm"]), rightLength);
		if (left == null || right == null)
			throw 'Couldn\'t load the audio data: ${SDL.GetError()}';

		// location of buttons on the screen.
		final leftButton = new FRect(), rightButton = new FRect();
		leftButton.x = 100;
		rightButton.x = 440;
		leftButton.y = rightButton.y = 170;
		leftButton.w = leftButton.h = rightButton.w = rightButton.h = 100;

		// -1 if we're currently playing left, 1 if playing right, 0 if not playing.
		var playing = 0;
		final point = new FPoint();

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event)) {
				SDL.ConvertEventToRenderCoordinates(renderer, event);
				switch (event.type : EventType) {
					case QUIT:
						running = false;
					case MOUSE_BUTTON_DOWN if (playing == 0): // nothing currently playing?
						point.x = event.button.x;
						point.y = event.button.y;
						if (SDL.PointInRectFloat(point, leftButton)) { // clicked left button?
							final planes = PtrRef.of([left.ptr, null]); // specify null to say "this specific channel is silent"
							SDL.PutAudioStreamPlanarData(stream, planes, -1, Int64.toInt(leftLength.value));
							SDL.FlushAudioStream(stream); // that's all we're playing until it completes.
							playing = -1; // left is playing
						} else if (SDL.PointInRectFloat(point, rightButton)) { // clicked right button?
							final planes = PtrRef.of([null, right.ptr]); // specify null to say "this specific channel is silent"
							SDL.PutAudioStreamPlanarData(stream, planes, -1, Int64.toInt(rightLength.value));
							SDL.FlushAudioStream(stream); // that's all we're playing until it completes.
							playing = 1; // right is playing
						}
					case _:
				}
			}

			if (playing != 0 && SDL.GetAudioStreamQueued(stream) == 0)
				playing = 0; // sound is done? We can play a new sound now.

			SDL.SetRenderDrawColor(renderer, 0, 0, 0, 255);
			SDL.RenderClear(renderer);
			renderButton(renderer, leftButton, "LEFT", playing == -1);
			renderButton(renderer, rightButton, "RIGHT", playing == 1);
			SDL.RenderPresent(renderer);
		}

		SDL.DestroyAudioStream(stream);
		SDL.free(left);
		SDL.free(right);
		SDL.Quit(); // this cleans up the window and the renderer, too.
	}

	static function renderButton(renderer:Renderer, rect:FRect, text:String, playing:Bool) {
		if (playing)
			SDL.SetRenderDrawColor(renderer, 0, 255, 0, 255); // green while playing
		else
			SDL.SetRenderDrawColor(renderer, 0, 0, 255, 255); // blue while not playing
		SDL.RenderFillRect(renderer, rect);

		SDL.SetRenderDrawColor(renderer, 255, 255, 255, 255);
		final x = rect.x + (rect.w - SDL.DEBUG_TEXT_FONT_CHARACTER_SIZE * text.length) / 2;
		final y = rect.y + (rect.h - SDL.DEBUG_TEXT_FONT_CHARACTER_SIZE) / 2;
		SDL.RenderDebugText(renderer, x, y, text);
	}
}
