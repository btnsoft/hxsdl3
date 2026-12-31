import haxe.io.Path;
import sdl3.*;

/**
	Loads two .wav files, puts them in audio streams and binds them for playback, repeating both sounds on loop.
	This shows several streams mixing into a single playback device.

	Port of SDL's examples/audio/04-multiple-streams (public domain).
**/
class Main {
	static function main() {
		SDL.SetAppMetadata("Example Audio Multiple Streams", "1.0", "com.example.audio-multiple-streams");
		if (!SDL.Init(InitFlags.VIDEO | InitFlags.AUDIO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/audio/multiple-streams", 640, 480, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final renderer = new Renderer(rendererRef.value);
		SDL.SetRenderLogicalPresentation(renderer, 640, 480, RendererLogicalPresentation.LETTERBOX);

		// open the default audio device in whatever format it prefers; our audio streams will adjust to it.
		final device = SDL.OpenAudioDevice(SDL.AUDIO_DEVICE_DEFAULT_PLAYBACK, null);
		if (device == 0)
			throw 'Couldn\'t open audio device: ${SDL.GetError()}';

		final sounds = [new Sound("music.wav", device), new Sound("chime.wav", device)];

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event))
				if (event.type == EventType.QUIT)
					running = false;

			for (sound in sounds) {
				// If less than a full copy of the audio is queued for playback, put another copy in there. This is overkill,
				// but easy when lots of RAM is cheap. One could be more careful and queue less at a time, as long as the
				// stream doesn't run dry.
				if (SDL.GetAudioStreamQueued(sound.stream) < sound.length)
					SDL.PutAudioStreamData(sound.stream, sound.wav, sound.length);
			}

			// just blank the screen.
			SDL.SetRenderDrawColor(renderer, 0, 0, 0, 255);
			SDL.RenderClear(renderer);
			SDL.RenderPresent(renderer);
		}

		SDL.CloseAudioDevice(device);
		for (sound in sounds) {
			SDL.DestroyAudioStream(sound.stream);
			SDL.free(sound.wav);
		}
		SDL.Quit(); // this cleans up the window and the renderer, too.
	}
}

/** Something that is playing sound: the audio stream itself, plus the original data, so we can refill to loop. **/
private class Sound {
	public final wav:Mem;
	public final length:Int;
	public final stream:AudioStream;

	public function new(name:String, device:AudioDeviceID) {
		// The files are next to the program. (SDL.GetBasePath() is the folder of the executable, and on HashLink that
		// is the `hl` program.)
		final spec = new AudioSpec();
		final wavRef = new PtrRef(), lengthRef = new Int32Ref();
		if (!SDL.LoadWAV(Path.join([Path.directory(Sys.programPath()), name]), spec, wavRef, lengthRef))
			throw 'Couldn\'t load .wav file: ${SDL.GetError()}';
		wav = Mem.wrap(new Mem(0), wavRef.value);
		length = lengthRef.value;

		// Create an audio stream. Set the source format to the wav's format (what we'll input), leave the dest format
		// null here (it'll change to what the device wants once we bind it).
		stream = SDL.CreateAudioStream(spec, null);
		if (stream == null)
			throw 'Couldn\'t create audio stream: ${SDL.GetError()}';
		if (!SDL.BindAudioStream(device, stream)) // once bound, it'll start playing when there is data available!
			throw 'Failed to bind \'$name\' stream to device: ${SDL.GetError()}';
	}
}
