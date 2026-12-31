import sdl3.*;

/**
	Creates a simple audio stream for playing sound, and generates a sine wave sound effect for it to play as time
	goes on. Unlike the previous example, this uses a callback to generate sound.

	This might be the path of least resistance if you're moving an SDL2 program's audio code to SDL3.

	Port of SDL's examples/audio/02-simple-playback-callback (public domain).
**/
class Main {
	static var currentSample = 0;

	static function main() {
		SDL.SetAppMetadata("Example Simple Audio Playback Callback", "1.0", "com.example.audio-simple-playback-callback");
		if (!SDL.Init(InitFlags.VIDEO | InitFlags.AUDIO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/audio/simple-playback-callback", 640, 480, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final renderer = new Renderer(rendererRef.value);
		SDL.SetRenderLogicalPresentation(renderer, 640, 480, RendererLogicalPresentation.LETTERBOX);

		// We're just playing a single thing here, so we'll use the simplified option. We are always going to feed audio
		// in as mono, float32 data at 8000Hz. The stream will convert it to whatever the hardware wants on the other side.
		final spec = new AudioSpec();
		spec.channels = 1;
		spec.format = AudioFormat.F32;
		spec.freq = 8000;
		final stream = SDL.OpenAudioDeviceStream(SDL.AUDIO_DEVICE_DEFAULT_PLAYBACK, spec, feedTheAudioStreamMore);
		if (stream == null)
			throw 'Couldn\'t create audio stream: ${SDL.GetError()}';

		// SDL.OpenAudioDeviceStream starts the device paused. You have to tell it to start!
		SDL.ResumeAudioStreamDevice(stream);

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event))
				if (event.type == EventType.QUIT)
					running = false;

			// we're not doing anything with the renderer, so just blank it out.
			SDL.RenderClear(renderer);
			SDL.RenderPresent(renderer);

			// all the work of feeding the audio stream is happening in a callback in a background thread.
		}

		SDL.DestroyAudioStream(stream);
		SDL.Quit(); // this cleans up the window and the renderer, too.
	}

	/**
		This function will be called (usually in a background thread) when the audio stream is consuming data.

		`total` is how much data the audio stream is eating right now, `additional` is how much more it needs than what
		it currently has queued (which might be zero!). You can supply any amount of data here; it will take what it
		needs and use the extra later. If you don't give it enough, it will take everything and then feed silence to the
		hardware for the rest. Ideally, though, we always give it what it needs and no extra, so we aren't buffering
		more than necessary.
	**/
	static function feedTheAudioStreamMore(stream:AudioStream, additional:Int, total:Int) {
		final count = Std.int(additional / 4); // convert from bytes to samples
		if (count == 0)
			return;

		// generate a 440Hz pure tone
		final samples = new FloatRef(count);
		for (i in 0...count) {
			samples.set(i, Math.sin(currentSample * 440 / 8000 * 2 * Math.PI));
			currentSample++;
		}
		currentSample %= 8000; // wrapping around to avoid floating-point errors

		// feed the new data to the stream. It will queue at the end, and trickle out as the hardware needs more data.
		SDL.PutAudioStreamData(stream, samples, count * 4);
	}
}
