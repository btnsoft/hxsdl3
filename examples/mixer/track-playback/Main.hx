import haxe.Int64;
import haxe.io.Path;
import sdl3.*;
import sdl3.mixer.MIX;

/**
	Plays music in a loop and sounds over it with SDL_mixer.

	Space pauses and continues the music, up and down change its volume, and enter plays a chime.
**/
class Main {
	static function main() {
		SDL.SetAppMetadata("Example Mixer Track Playback", "1.0", "com.example.mixer-track-playback");
		if (!SDL.Init(InitFlags.VIDEO | InitFlags.AUDIO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';
		if (!MIX.Init())
			throw 'Couldn\'t initialize SDL_mixer: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/mixer/track-playback", 640, 480, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final renderer = new Renderer(rendererRef.value);
		SDL.SetRenderLogicalPresentation(renderer, 640, 480, RendererLogicalPresentation.LETTERBOX);

		// A mixer plays on a device. `null` lets it choose the format.
		final mixer = MIX.CreateMixerDevice(SDL.AUDIO_DEVICE_DEFAULT_PLAYBACK, null);
		if (mixer == null)
			throw 'Couldn\'t create mixer: ${SDL.GetError()}';

		// The files are next to the program. (SDL.GetBasePath() is the folder of the executable, and on HashLink that is
		// the `hl` program.) The last argument decodes the whole file now, which is good for short sounds.
		final folder = Path.directory(Sys.programPath());
		final music = MIX.LoadAudio(mixer, Path.join([folder, "music.wav"]), false);
		final chime = MIX.LoadAudio(mixer, Path.join([folder, "chime.wav"]), true);
		if (music == null || chime == null)
			throw 'Couldn\'t load audio: ${SDL.GetError()}';

		// A track plays one audio at a time, and can be paused, stopped, faded and so on.
		final track = MIX.CreateTrack(mixer);
		MIX.SetTrackAudio(track, music);
		final options = SDL.CreateProperties();
		SDL.SetNumberProperty(options, MIX.PROP_PLAY_LOOPS_NUMBER, -1); // again and again
		if (!MIX.PlayTrack(track, options))
			throw 'Couldn\'t play the track: ${SDL.GetError()}';
		SDL.DestroyProperties(options);

		final duration = Int64.toInt(MIX.AudioFramesToMS(music, MIX.GetAudioDuration(music)));
		var gain = 0.5;
		MIX.SetTrackGain(track, gain);

		final bar = new FRect();
		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event)) switch (event.type : EventType) {
				case QUIT:
					running = false;
				case KEY_DOWN: switch (event.key.key) {
					case SPACE:
						if (MIX.TrackPaused(track))
							MIX.ResumeTrack(track);
						else
							MIX.PauseTrack(track);
					case RETURN:
						MIX.PlayAudio(mixer, chime); // plays once, on a track that the mixer picks.
					case UP | DOWN:
						gain = Math.max(0, Math.min(1, gain + (event.key.key == Keycode.UP ? 0.1 : -0.1)));
						MIX.SetTrackGain(track, gain);
					case _:
				}
				case _:
			}

			final position = Int64.toInt(MIX.TrackFramesToMS(track, MIX.GetTrackPlaybackPosition(track)));

			SDL.SetRenderDrawColor(renderer, 16, 18, 30, SDL.ALPHA_OPAQUE);
			SDL.RenderClear(renderer);
			SDL.SetRenderDrawColor(renderer, 255, 255, 255, SDL.ALPHA_OPAQUE);
			SDL.RenderDebugText(renderer, 40, 40, "space: pause   up/down: volume   enter: chime");
			drawBar(renderer, bar, 120, '${MIX.TrackPaused(track) ? "paused" : "playing"}: $position / $duration ms', position / duration);
			drawBar(renderer, bar, 200, 'volume: ${Math.round(gain * 100)}%', gain);
			SDL.RenderPresent(renderer);
		}

		MIX.DestroyTrack(track);
		MIX.DestroyAudio(music);
		MIX.DestroyAudio(chime);
		MIX.DestroyMixer(mixer);
		MIX.Quit();
		SDL.Quit(); // this cleans up the window and the renderer, too.
	}

	static function drawBar(renderer:Renderer, bar:FRect, y:Float, text:String, part:Float) {
		SDL.SetRenderDrawColor(renderer, 255, 255, 255, SDL.ALPHA_OPAQUE);
		SDL.RenderDebugText(renderer, 40, y, text);
		bar.x = 40;
		bar.y = y + 16;
		bar.w = 560;
		bar.h = 24;
		SDL.RenderRect(renderer, bar);
		bar.w *= part;
		SDL.SetRenderDrawColor(renderer, 90, 200, 160, SDL.ALPHA_OPAQUE);
		SDL.RenderFillRect(renderer, bar);
	}
}
