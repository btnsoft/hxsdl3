package sdl3._native;

import sdl3.InitFlags;
import sdl3.SDL;

/** A subsystem of SDL that ends takes its callbacks with it, without a word to us. This is made before a call that may end
	some, and lets go of their closures after it. **/
class Ending {
	static final STREAM = ["SDL_SetAudioStreamGetCallback", "SDL_SetAudioStreamPutCallback"];

	final before:Int;

	/** Streams that outlive the audio subsystem because the program asked for it. **/
	final spared:Array<String> = [];

	public function new() {
		before = SDL.WasInit(0);
		for (stream in Callbacks.objects(STREAM))
			if (!SDL.GetBooleanProperty(SDL.GetAudioStreamProperties(new sdl3.AudioStream(stream)), SDL.PROP_AUDIOSTREAM_AUTO_CLEANUP_BOOLEAN, true))
				spared.push(Callbacks.id(stream));
	}

	/** `all` is for SDL_Quit, which also ends what belongs to no subsystem. **/
	public function done(all = false):Void {
		final gone = all ? -1 : before & ~(SDL.WasInit(0) : Int);
		if (gone == 0) return;
		final events = gone & (InitFlags.EVENTS : Int) != 0;
		final audio = gone & (InitFlags.AUDIO : Int) != 0;
		final video = gone & (InitFlags.VIDEO : Int) != 0;
		@:privateAccess Callbacks.drop(k -> switch k.name {
			case "SDL_SetAudioStreamGetCallback" | "SDL_SetAudioStreamPutCallback": audio && !spared.contains(Callbacks.id(k.object));
			case "SDL_SetAudioPostmixCallback": audio;
			case "SDL_SetEventFilter": events;
			case "SDL_SetWindowHitTest" | "SDL_EGL_SetAttributeCallbacks": video;
			case "SDL_SetTrayEntryCallback": all;
			case _: false;
		}, w -> w.key == "SDL_AddEventWatch" ? events : all);
		if (all) Callbacks.Timer.quit();
	}
}
