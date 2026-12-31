import sdl3.*;
import sdl3.mixer.*;

/** Music, sounds that come from a place in the scene, and what the crates dance to. **/
class Sound {
	public static inline final BANDS = 16;
	static inline final WINDOW = 1024;

	/** How strong each band of the music is, 0 to 1. **/
	public final levels = [for (_ in 0...BANDS) 0.0];

	public var paused(get, never):Bool;

	final mixer:Mixer;
	final music:Audio;
	final chime:Audio;
	final tone:Audio;
	final track:Track;
	final chimes:Track;
	final tones:Track;
	final group:Group;

	// The mixer fills this on its own thread, so the lock guards it.
	final lock = SDL.CreateMutex();
	final heard = new FloatRef(WINDOW);
	var at = 0;
	var mixed = 0;
	final stopped = new AtomicInt();

	public function new(folder:String) {
		if (!MIX.Init()) throw 'SDL_mixer: ${SDL.GetError()}';
		mixer = MIX.CreateMixerDevice(SDL.AUDIO_DEVICE_DEFAULT_PLAYBACK, null);
		if (mixer == null) throw 'mixer: ${SDL.GetError()}';
		music = MIX.LoadAudio(mixer, '$folder/music.wav', false);
		chime = MIX.LoadAudio(mixer, '$folder/chime.wav', true);
		tone = MIX.CreateSineWaveAudio(mixer, 660, 0.15, -1); // without an end, see beep()
		if (music == null || chime == null) throw 'sounds: ${SDL.GetError()}';

		MIX.SetPostMixCallback(mixer, (_, spec, pcm, samples) -> {
			SDL.LockMutex(lock);
			var i = 0;
			while (i < samples) {
				heard.set(at, pcm.get(i)); // the first channel is enough
				at = (at + 1) % WINDOW;
				i += spec.channels;
			}
			mixed += samples;
			SDL.UnlockMutex(lock);
		});

		track = MIX.CreateTrack(mixer);
		MIX.SetTrackAudio(track, music);
		MIX.TagTrack(track, "music");
		final options = SDL.CreateProperties();
		SDL.SetNumberProperty(options, MIX.PROP_PLAY_LOOPS_NUMBER, -1);
		SDL.SetNumberProperty(options, MIX.PROP_PLAY_FADE_IN_MILLISECONDS_NUMBER, 1500);
		Checks.set("music", MIX.PlayTrack(track, options));
		SDL.DestroyProperties(options);

		group = MIX.CreateGroup(mixer);
		chimes = MIX.CreateTrack(mixer);
		MIX.SetTrackAudio(chimes, chime);
		tones = MIX.CreateTrack(mixer);
		MIX.SetTrackAudio(tones, tone);
		MIX.SetTrackStoppedCallback(tones, _ -> SDL.AddAtomicInt(stopped, 1));
		Checks.set("groups and tags", MIX.SetTrackGroup(chimes, group) && MIX.SetTrackGroup(tones, group) && MIX.TagTrack(tones, "effects")
			&& MIX.SetTagGain(mixer, "effects", 0.6));
		beep();
	}

	public function beep() {
		// The track ends the tone, because SDL_mixer 3.2.6 plays garbage at the end of a sine wave that has a length.
		final options = SDL.CreateProperties();
		SDL.SetNumberProperty(options, MIX.PROP_PLAY_MAX_MILLISECONDS_NUMBER, 120);
		Checks.set("sine wave", MIX.PlayTrack(tones, options));
		SDL.DestroyProperties(options);
	}

	/** Rings somewhere around the listener. **/
	public function ring(x:Float, y:Float, z:Float)
		Checks.set("sound from a place", MIX.SetTrack3DPosition(chimes, Point3D.of(x, y, z)) && MIX.PlayTrack(chimes, 0));

	function get_paused():Bool
		return MIX.TrackPaused(track);

	public function pause()
		if (paused) MIX.ResumeTrack(track) else MIX.PauseTrack(track);

	/** 0 at the start of the music and 1 at its end. **/
	public function position():Float {
		final length = haxe.Int64.toInt(MIX.GetAudioDuration(music));
		return length <= 0 ? 0 : haxe.Int64.toInt(MIX.GetTrackPlaybackPosition(track)) % length / length;
	}

	/** Splits what was heard last into bands, with Goertzel's method. **/
	public function update(seconds:Float) {
		SDL.LockMutex(lock);
		final samples = [for (i in 0...WINDOW) heard.get((at + i) % WINDOW)];
		if (mixed > 0) Checks.set("hearing the mix", Lambda.foreach(samples, sample -> Math.abs(sample) < 100));
		SDL.UnlockMutex(lock);
		if (SDL.GetAtomicInt(stopped) > 0) Checks.set("end of a sound", true);
		for (band in 0...BANDS) {
			final frequency = 60 * Math.pow(1.42, band);
			final factor = 2 * Math.cos(2 * Math.PI * frequency / 48000);
			var a = 0.0, b = 0.0;
			for (i => sample in samples) {
				final next = sample * (0.5 - 0.5 * Math.cos(2 * Math.PI * i / WINDOW)) + factor * a - b;
				b = a;
				a = next;
			}
			final power = Math.sqrt(Math.max(0, a * a + b * b - factor * a * b)) / WINDOW * 4;
			final level = Math.min(1, Math.pow(power, 0.6) * 1.6);
			levels[band] = level > levels[band] ? level : Math.max(level, levels[band] - seconds * 1.6);
		}
	}

	public function destroy() {
		MIX.DestroyMixer(mixer); // with its tracks and its callback
		for (audio in [music, chime, tone]) MIX.DestroyAudio(audio);
		MIX.Quit();
		SDL.DestroyMutex(lock);
	}
}
