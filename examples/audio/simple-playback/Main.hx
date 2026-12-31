import sdl3.*;

/**
	Creates a simple audio stream for playing sound, and generates a sine wave sound effect for it to play as time
	goes on. This is the simplest way to get up and running with procedural sound.

	Port of SDL's examples/audio/01-simple-playback (public domain).
**/
class Main {
	static function main() {
		SDL.SetAppMetadata("Example Audio Simple Playback", "1.0", "com.example.audio-simple-playback");
		if (!SDL.Init(InitFlags.VIDEO | InitFlags.AUDIO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/audio/simple-playback", 640, 480, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final renderer = new Renderer(rendererRef.value);
		SDL.SetRenderLogicalPresentation(renderer, 640, 480, RendererLogicalPresentation.LETTERBOX);

		// We're just playing a single thing here, so we'll use the simplified option. We are always going to feed audio
		// in as mono, float32 data at 8000Hz. The stream will convert it to whatever the hardware wants on the other side.
		final spec = new AudioSpec();
		spec.channels = 1;
		spec.format = AudioFormat.F32;
		spec.freq = 8000;
		final stream = SDL.OpenAudioDeviceStream(SDL.AUDIO_DEVICE_DEFAULT_PLAYBACK, spec);
		if (stream == null)
			throw 'Couldn\'t create audio stream: ${SDL.GetError()}';

		// SDL.OpenAudioDeviceStream starts the device paused. You have to tell it to start!
		SDL.ResumeAudioStreamDevice(stream);

		final samples = new FloatRef(512); // this will feed 512 samples each frame until we get to our maximum.
		var currentSample = 0;

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event))
				if (event.type == EventType.QUIT)
					running = false;

			// see if we need to feed the audio stream more data yet. We're being lazy here, but if there's less than half a
			// second queued, generate more. A sine wave is unchanging audio--easy to stream--but for video games, you'll
			// want to generate significantly _less_ audio ahead of time!
			final minimumAudio = Std.int(8000 * 4 / 2); // 8000 float samples per second. Half of that.
			if (SDL.GetAudioStreamQueued(stream) < minimumAudio) {
				// generate a 440Hz pure tone
				for (i in 0...512) {
					samples.set(i, Math.sin(currentSample * 440 / 8000 * 2 * Math.PI));
					currentSample++;
				}
				currentSample %= 8000; // wrapping around to avoid floating-point errors

				// feed the new data to the stream. It will queue at the end, and trickle out as the hardware needs more data.
				SDL.PutAudioStreamData(stream, samples, 512 * 4);
			}

			// we're not doing anything with the renderer, so just blank it out.
			SDL.RenderClear(renderer);
			SDL.RenderPresent(renderer);
		}

		SDL.DestroyAudioStream(stream);
		SDL.Quit(); // this cleans up the window and the renderer, too.
	}
}
