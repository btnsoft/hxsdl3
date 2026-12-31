import Test.check;
import sdl3.*;
import sdl3._native.Memory;
import sdl3.mixer.MIX;
import haxe.Int64;

/** How long callbacks live when SDL ends something by itself. Runs last, because it quits and starts SDL again.
	Many cases are from a review by Codex. **/
class Lifetimes {
	static var before = 0;

	/** Closures that SDL holds now and did not hold when the case started. **/
	static function held():Int
		return Memory.slotsAlive() - before;

	public static function run() {
		before = Memory.slotsAlive();
		hints();
		interfaces();
		views();
		joystick();
		streams();
		mixer();
		tray();
		restart();
		subsystems();
	}

	static function hints() {
		final name = "HXSDL3_LIFE";
		var calls = 0;
		function once(_:String, _:String, _:String) {
			if (++calls == 1) SDL.RemoveHintCallback(name, once);
		}
		SDL.AddHintCallback(name, once);
		SDL.SetHint(name, "1");
		check("hint callback that removes itself", calls == 1 && held() == 0);

		var twice = 0;
		final same = (_, _, _) -> { twice++; };
		SDL.AddHintCallback(name, same);
		SDL.AddHintCallback(name, same);
		twice = 0;
		SDL.SetHint(name, "2");
		check("hint callback added twice", twice == 1 && held() == 1);
		SDL.RemoveHintCallback(name, same);
		SDL.SetHint(name, "3");
		check("and removed once", twice == 1 && held() == 0);
		check("refused hint callback", !SDL.AddHintCallback("", (_, _, _) -> {}) && held() == 0);
		check("no hint callback", !SDL.AddHintCallback(name, null) && held() == 0);
	}

	static function interfaces() {
		for (mode in ["nothing", "null", "true", "false"]) {
			final io = new IOStreamInterface(), storage = new StorageInterface();
			io.size = () -> 123;
			storage.ready = () -> true;
			switch mode {
				case "null": io.close = null; storage.close = null;
				case "true": io.close = () -> true; storage.close = () -> true;
				case "false": io.close = () -> false; storage.close = () -> false;
				case _:
			}
			final stream = SDL.OpenIO(io), opened = SDL.OpenStorage(storage);
			check('interfaces, close is $mode', SDL.GetIOSize(stream) == 123 && SDL.StorageReady(opened) && held() == 2);
			check('closing them', SDL.CloseIO(stream) == (mode != "false") && SDL.CloseStorage(opened) == (mode != "false") && held() == 0);
		}
		check("interface without callbacks", SDL.CloseIO(SDL.OpenIO(new IOStreamInterface())) && held() == 0);
		final wrong = new IOStreamInterface();
		wrong.version = 1;
		check("refused interface", SDL.OpenIO(wrong).ptr == null && held() == 0);
	}

	/** Every view of an interface has the same callbacks. **/
	static function views() {
		final two = new IOStreamInterface(2);
		two.at(0).size = () -> 1;
		two.at(1).size = () -> 2;
		final sizes = [for (io in [two, two.at(0), two.at(1), two.at(1).as(new IOStreamInterface())]) {
			final stream = SDL.OpenIO(io);
			final size = Int64.toInt(SDL.GetIOSize(stream));
			SDL.CloseIO(stream) ? size : -1;
		}];
		check("interfaces in an array", sizes.join(" ") == "1 1 2 2" && held() == 0);
	}

	static function joystick() {
		for (cleanup in [false, true]) {
			var cleaned = 0;
			final desc = new VirtualJoystickDesc();
			desc.type = JoystickType.GAMEPAD;
			desc.nbuttons = 4;
			desc.Rumble = (_, _) -> true;
			if (cleanup) desc.Cleanup = () -> { cleaned++; };
			final id = SDL.AttachVirtualJoystick(desc);
			check("virtual joystick", id != 0 && held() == 1);
			check("detached", SDL.DetachVirtualJoystick(id) && held() == 0 && cleaned == (cleanup ? 1 : 0));
		}
		final wrong = new VirtualJoystickDesc();
		wrong.version = 1;
		check("refused joystick", SDL.AttachVirtualJoystick(wrong) == 0 && held() == 0);
	}

	static function spec()
		return AudioSpec.of(AudioFormat.F32LE, 2, 48000);

	static function streams() {
		for (device in [SDL.AUDIO_DEVICE_DEFAULT_PLAYBACK, SDL.AUDIO_DEVICE_DEFAULT_RECORDING]) {
			final playback = device == SDL.AUDIO_DEVICE_DEFAULT_PLAYBACK, name = playback ? "playback" : "recording";
			final stream = SDL.OpenAudioDeviceStream(device, spec(), (_, _, _) -> {});
			if (stream.ptr == null) {
				check('$name stream', false);
				continue;
			}
			final set = playback ? SDL.SetAudioStreamGetCallback : SDL.SetAudioStreamPutCallback;
			final other = playback ? SDL.SetAudioStreamPutCallback : SDL.SetAudioStreamGetCallback;
			check('$name stream', held() == 1);
			check("its other callback", other(stream, (_, _, _) -> {}) && held() == 2);
			check("its callback replaced", set(stream, (_, _, _) -> {}) && held() == 2);
			check("and removed", set(stream, null) && held() == 1);
			SDL.DestroyAudioStream(stream);
			check('$name stream destroyed', held() == 0);
		}
	}

	static function mixer() {
		MIX.Init();
		for (how in ["children first", "the mixer", "Quit"]) {
			final mixer = MIX.CreateMixer(spec()), other = MIX.CreateMixer(spec());
			final track = MIX.CreateTrack(mixer), group = MIX.CreateGroup(mixer), stays = MIX.CreateTrack(other);
			MIX.SetTrackStoppedCallback(track, _ -> {});
			MIX.SetTrackRawCallback(track, (_, _, _, _) -> {});
			MIX.SetTrackCookedCallback(track, (_, _, _, _) -> {});
			MIX.SetGroupPostMixCallback(group, (_, _, _, _) -> {});
			MIX.SetPostMixCallback(mixer, (_, _, _, _) -> {});
			MIX.SetTrackStoppedCallback(stays, _ -> {});
			check("mixer callbacks", held() == 6);
			if (how == "Quit") {
				MIX.Init();
				MIX.Quit();
				check("one of two MIX.Quit", held() == 6);
				MIX.Quit();
			} else {
				if (how == "children first") {
					MIX.DestroyTrack(track);
					MIX.DestroyGroup(group);
				}
				MIX.DestroyMixer(mixer);
				check("the other mixer keeps its callback", held() == 1);
				MIX.DestroyMixer(other);
			}
			check('mixer destroyed: $how', held() == 0);
		}
	}

	/** On macOS a tray takes the focus from the program you use, but not without a real screen. **/
	static function tray() {
		if (SDL.GetPlatform() == "macOS" && SDL.GetCurrentVideoDriver() != "dummy") return;
		final tray = SDL.CreateTray(null, "hxsdl3");
		if (tray.ptr == null) return; // Linux needs GTK for it
		final other = SDL.CreateTray(null, "hxsdl3");
		final menu = SDL.CreateTrayMenu(tray);
		final entry = SDL.InsertTrayEntryAt(menu, -1, "entry", TrayEntryFlags.BUTTON);
		final more = SDL.InsertTrayEntryAt(menu, -1, "more", TrayEntryFlags.SUBMENU);
		final inside = SDL.InsertTrayEntryAt(SDL.CreateTraySubmenu(more), -1, "inside", TrayEntryFlags.BUTTON);
		final stays = SDL.InsertTrayEntryAt(SDL.CreateTrayMenu(other), -1, "entry", TrayEntryFlags.BUTTON);
		var clicks = 0;
		for (e in [entry, inside, stays]) SDL.SetTrayEntryCallback(e, _ -> { clicks++; });
		SDL.ClickTrayEntry(entry);
		SDL.ClickTrayEntry(inside);
		check("tray callbacks", clicks == 2 && held() == 3);
		SDL.DestroyTray(tray);
		check("tray destroyed", held() == 1);
		SDL.DestroyTray(other);
		check("the other tray destroyed", held() == 0);
	}

	/** SDL.Quit makes SDL forget all of these, and the same functions work again after it. **/
	static function restart() {
		final name = "HXSDL3_RESTART", event = new Event();
		event.type = EventType.USER;
		var events = 0, hints = 0;
		final watch = (e:Event) -> { if (e.type == EventType.USER) events++; true; };
		final hint = (_, _, _) -> { hints++; };
		for (_ in 0...2) {
			SDL.Init(InitFlags.VIDEO | InitFlags.AUDIO);
			SDL.AddEventWatch(watch);
			SDL.AddHintCallback(name, hint);
			SDL.SetEventFilter(_ -> true);
			SDL.AddTimer(100000, (_, _) -> 0);
			SDL.CreateAudioStream(spec(), spec());
			SDL.SetAudioStreamGetCallback(SDL.CreateAudioStream(spec(), spec()), (_, _, _) -> {});
			SDL.SetWindowHitTest(SDL.CreateWindow("hidden", 64, 64, WindowFlags.HIDDEN), (_, _) -> HitTestResult.NORMAL);
			SDL.Quit();
		}
		// The TextEngine of the Libraries tests stays forever, see Mem.open.
		check("nothing else left after SDL.Quit", Memory.slotsAlive() == 1);

		SDL.Init(InitFlags.VIDEO | InitFlags.AUDIO);
		before = Memory.slotsAlive();
		events = hints = 0;
		SDL.PushEvent(event);
		SDL.SetHint(name, "1");
		check("old callbacks are gone", events == 0 && hints == 0);
		SDL.AddEventWatch(watch);
		SDL.AddHintCallback(name, hint);
		SDL.PushEvent(event);
		check("the same ones again", events == 1 && hints == 1 && held() == 2);
		SDL.RemoveEventWatch(watch);
		SDL.RemoveHintCallback(name, hint);
		SDL.PushEvent(event);
		SDL.SetHint(name, "2");
		check("and removed again", events == 1 && hints == 1 && held() == 0);
	}

	/** Only what belongs to the subsystem that ended is forgotten. **/
	static function subsystems() {
		final name = "HXSDL3_SUBSYSTEM", event = new Event();
		event.type = EventType.USER;
		var events = 0;
		final watch = (_:Event) -> { events++; true; };
		final hint = (_, _, _) -> {};
		SDL.AddEventWatch(watch);
		SDL.AddHintCallback(name, hint);
		SDL.SetAudioStreamGetCallback(SDL.CreateAudioStream(spec(), spec()), (_, _, _) -> {});
		final own = SDL.CreateAudioStream(spec(), spec());
		SDL.SetBooleanProperty(SDL.GetAudioStreamProperties(own), SDL.PROP_AUDIOSTREAM_AUTO_CLEANUP_BOOLEAN, false);
		SDL.SetAudioStreamGetCallback(own, (_, _, _) -> {});
		SDL.InitSubSystem(InitFlags.AUDIO);
		SDL.QuitSubSystem(InitFlags.AUDIO);
		check("one of two quits", held() == 4);
		SDL.QuitSubSystem(InitFlags.AUDIO);
		events = 0;
		SDL.PushEvent(event);
		check("audio quit", held() == 3 && events == 1);
		SDL.DestroyAudioStream(own);
		check("a stream that outlives it", held() == 2);
		SDL.QuitSubSystem(InitFlags.VIDEO);
		check("events quit with the last that needs them", held() == 1);
		SDL.RemoveHintCallback(name, hint);
		check("hints do not", held() == 0);
	}
}
