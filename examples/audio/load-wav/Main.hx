import haxe.io.Path;
import sdl3.*;

/**
	Creates a simple audio stream for playing sound, and loads a .wav file that is pushed through the stream in a loop.

	Port of SDL's examples/audio/03-load-wav (public domain).
**/
class Main {
	static function main() {
		SDL.SetAppMetadata("Example Audio Load Wave", "1.0", "com.example.audio-load-wav");
		if (!SDL.Init(InitFlags.VIDEO | InitFlags.AUDIO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/audio/load-wav", 640, 480, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final renderer = new Renderer(rendererRef.value);
		SDL.SetRenderLogicalPresentation(renderer, 640, 480, RendererLogicalPresentation.LETTERBOX);

		// Load the .wav file. The file is next to the program. (SDL.GetBasePath() is the folder of the executable, and on HashLink that is
		// the `hl` program.)
		final spec = new AudioSpec();
		final wavRef = new PtrRef(), lengthRef = new Int32Ref();
		if (!SDL.LoadWAV(Path.join([Path.directory(Sys.programPath()), "music.wav"]), spec, wavRef, lengthRef))
			throw 'Couldn\'t load .wav file: ${SDL.GetError()}';
		final wav = Mem.wrap(new Mem(0), wavRef.value);
		final length = lengthRef.value; // in bytes

		// Create our audio stream in the same format as the .wav file. It'll convert to what the audio hardware wants.
		final stream = SDL.OpenAudioDeviceStream(SDL.AUDIO_DEVICE_DEFAULT_PLAYBACK, spec);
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

			// see if we need to feed the audio stream more data yet. We're being lazy here, but if there's less than the
			// entire wav file left to play, just shove a whole copy of it into the queue, so we always have _tons_ of data
			// queued for playback.
			if (SDL.GetAudioStreamQueued(stream) < length) {
				// feed more data to the stream. It will queue at the end, and trickle out as the hardware needs more data.
				SDL.PutAudioStreamData(stream, wav, length);
			}

			// we're not doing anything with the renderer, so just blank it out.
			SDL.RenderClear(renderer);
			SDL.RenderPresent(renderer);
		}

		SDL.DestroyAudioStream(stream);
		SDL.free(wav); // SDL allocated this, so the garbage collector doesn't know about it.
		SDL.Quit(); // this cleans up the window and the renderer, too.
	}
}
