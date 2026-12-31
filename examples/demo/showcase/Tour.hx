import haxe.Int64;
import sdl3.*;

/** The parts of SDL that have nothing to look at. Each is used once and checked. **/
class Tour {
	public static var watched = 0;
	static final ticks = new AtomicInt();
	static var pad:Joystick = null;
	static var rumbled = false;

	static function attempt(name:String, test:() -> Bool)
		try {
			Checks.set(name, test());
		} catch (e:haxe.Exception) {
			Checks.set(name, false, e.message);
		}

	static function devices(name:String, list:Mem, count:Int32Ref, noun:String) {
		if (list == null) Checks.missing(name, SDL.GetError());
		else if (count.value == 0) Checks.missing(name, 'no $noun');
		else Checks.set(name, true, '${count.value}');
		SDL.free(list);
	}

	public static function start(folder:String) {
		final count = new Int32Ref(), size = new SizeRef();

		attempt("properties", () -> {
			final props = SDL.CreateProperties();
			SDL.SetStringProperty(props, "name", "ada");
			SDL.SetFloatProperty(props, "height", 1.5);
			final names = [];
			SDL.EnumerateProperties(props, (_, name) -> names.push(name));
			final ok = SDL.GetStringProperty(props, "name", "") == "ada" && SDL.GetFloatProperty(props, "height", 0) == 1.5 && names.length == 2;
			SDL.DestroyProperties(props);
			ok;
		});
		attempt("threads", () -> {
			final lock = SDL.CreateMutex(), changed = SDL.CreateCondition(), total = new Int32Ref();
			var ready = 0;
			final threads = [for (i in 0...4) SDL.CreateThread(() -> {
				for (_ in 0...1000) {
					SDL.LockMutex(lock);
					total.value++;
					SDL.UnlockMutex(lock);
				}
				SDL.LockMutex(lock);
				ready++;
				SDL.SignalCondition(changed);
				SDL.UnlockMutex(lock);
				return i;
			}, 'worker $i')];
			SDL.LockMutex(lock);
			while (ready < 4) SDL.WaitCondition(changed, lock);
			SDL.UnlockMutex(lock);
			var sum = 0;
			for (thread in threads) {
				SDL.WaitThread(thread, count);
				sum += count.value;
			}
			SDL.DestroyCondition(changed);
			SDL.DestroyMutex(lock);
			total.value == 4000 && sum == 6;
		});
		SDL.AddTimer(20, (_, interval) -> SDL.AddAtomicInt(ticks, 1) < 9 ? interval : 0);
		attempt("streams", () -> {
			final io = SDL.IOFromDynamicMem();
			SDL.WriteU32LE(io, 0x12345678);
			SDL.IOprintf(io, "merhaba");
			SDL.SeekIO(io, 0, IOWhence.SET);
			final number = new Int32Ref();
			SDL.ReadU32LE(io, number);
			final ok = number.value == 0x12345678 && SDL.GetIOSize(io) == Int64.ofInt(11);
			SDL.CloseIO(io);
			ok;
		});
		attempt("storage", () -> {
			final storage = SDL.OpenFileStorage(folder + "/");
			while (!SDL.StorageReady(storage)) SDL.Delay(1);
			final runs = new Int32Ref();
			SDL.ReadStorageFile(storage, "runs.bin", runs, 4); // not there the first time
			runs.value++;
			final ok = SDL.WriteStorageFile(storage, "runs.bin", runs, 4);
			SDL.CloseStorage(storage);
			if (ok) SDL.Log('This is run number ${runs.value}.');
			ok;
		});
		attempt("folders", () -> {
			var files = 0;
			SDL.EnumerateDirectory(folder, (_, _) -> {
				files++;
				return EnumerationResult.CONTINUE;
			});
			final found = SDL.GlobDirectory(folder, "*.webp", 0, count);
			SDL.free(found);
			files >= 4 && count.value >= 4;
		});
		attempt("clock", () -> {
			final now = new Int64Ref(), date = new DateTime();
			SDL.GetCurrentTime(now) && SDL.TimeToDateTime(now.value, date, true) && date.year > 2025;
		});
		attempt("system", () -> SDL.GetNumLogicalCPUCores() > 0 && SDL.GetSystemRAM() > 0);
		SDL.Log('${SDL.GetPlatform()}, ${SDL.GetNumLogicalCPUCores()} cores, ${SDL.GetSystemRAM()} MB, SDL ${SDL.GetRevision()}');
		attempt("languages", () -> {
			final list = SDL.GetPreferredLocales(count);
			final ok = list != null || count.value == 0;
			SDL.free(list);
			ok;
		});
		attempt("processes", () -> {
			final windows = SDL.GetPlatform() == "Windows";
			final process = SDL.CreateProcess(PtrRef.ofStrings(windows ? ["cmd", "/c", "echo island"] : ["echo", "island"]), true);
			final output = SDL.ReadProcess(process, size, count);
			final ok = output != null && StringTools.trim(output.asString()) == "island" && count.value == 0;
			SDL.free(output);
			SDL.DestroyProcess(process);
			ok;
		});
		attempt("displays", () -> {
			final list = SDL.GetDisplays(count);
			final ok = list != null && count.value > 0 && SDL.GetCurrentDisplayMode(list.get(0)) != null;
			if (ok) SDL.Log('Display: ${SDL.GetDisplayName(list.get(0))}');
			SDL.free(list);
			ok;
		});
		final percent = new Int32Ref();
		final power = SDL.GetPowerInfo(count, percent);
		if (power == PowerState.NO_BATTERY || power == PowerState.UNKNOWN || power == PowerState.ERROR) Checks.missing("battery", "no battery");
		else Checks.set("battery", true, '${percent.value}%');

		final sensors = SDL.GetSensors(count);
		devices("sensors", sensors, count, "sensor");
		final haptics = SDL.GetHaptics(count);
		devices("force feedback", haptics, count, "device");
		final touch = SDL.GetTouchDevices(count);
		devices("touch", touch, count, "touch screen");
		final cameras = SDL.GetCameras(count);
		devices("cameras", cameras, count, "camera");

		attempt("surfaces", () -> {
			final small = SDL.CreateSurface(2, 2, PixelFormat.RGBA32), big = SDL.CreateSurface(64, 64, PixelFormat.XRGB8888);
			SDL.ClearSurface(small, 1, 0.5, 0, 1);
			SDL.WriteSurfacePixel(small, 0, 0, 0, 0, 255, 255);
			final ok = SDL.BlitSurfaceScaled(small, null, big, null, ScaleMode.NEAREST);
			final r = new UInt8Ref(), g = new UInt8Ref(), b = new UInt8Ref();
			SDL.ReadSurfacePixel(big, 10, 10, r, g, b, null);
			final corner = b.value == 255 && r.value == 0;
			SDL.ReadSurfacePixel(big, 50, 50, r, g, b, null);
			SDL.DestroySurface(small);
			SDL.DestroySurface(big);
			ok && corner && r.value == 255 && b.value == 0;
		});
		attempt("software renderer", () -> {
			final surface = SDL.CreateSurface(32, 32, PixelFormat.RGBA32), software = SDL.CreateSoftwareRenderer(surface);
			SDL.SetRenderDrawColor(software, 255, 0, 0, 255);
			SDL.RenderFillRect(software, FRect.of(8, 8, 16, 16));
			SDL.RenderPresent(software);
			final r = new UInt8Ref();
			SDL.ReadSurfacePixel(surface, 16, 16, r, null, null, null);
			SDL.DestroyRenderer(software);
			SDL.DestroySurface(surface);
			r.value == 255;
		});
		attempt("audio conversion", () -> {
			final from = AudioSpec.of(AudioFormat.F32, 1, 48000), to = AudioSpec.of(AudioFormat.S16, 2, 24000);
			final stream = SDL.CreateAudioStream(from, to);
			SDL.PutAudioStreamData(stream, new FloatRef(4800), 4800 * 4);
			SDL.FlushAudioStream(stream);
			final bytes = SDL.GetAudioStreamAvailable(stream);
			SDL.DestroyAudioStream(stream);
			bytes == 2400 * 4;
		});

		// Events that a program sends to itself.
		final own = SDL.RegisterEvents(1);
		SDL.AddEventWatch(event -> {
			if (event.type == own) watched = event.user.code;
			return true;
		});
		final event = new Event();
		event.type = own;
		event.user.code = 42;
		SDL.PushEvent(event);
		Checks.set("own events", watched == 42);

		// A gamepad made of code. A real one works as well.
		attempt("virtual gamepad", () -> {
			final desc = new VirtualJoystickDesc();
			desc.version = VirtualJoystickDesc.SIZE;
			desc.type = JoystickType.GAMEPAD;
			desc.naxes = GamepadAxis.COUNT;
			desc.nbuttons = 15;
			desc.name = "Island Pad";
			desc.Rumble = (_, _) -> rumbled = true;
			final id = SDL.AttachVirtualJoystick(desc);
			pad = SDL.OpenJoystick(id);
			pad != null && SDL.IsGamepad(id);
		});
	}

	/** What needs a few frames. **/
	public static function update(frame:Int, gamepad:Gamepad) {
		if (SDL.GetAtomicInt(ticks) >= 3) Checks.set("timers", true);
		if (pad == null || gamepad == null) return;
		if (frame == 5) SDL.SetJoystickVirtualButton(pad, GamepadButton.SOUTH, true);
		if (frame == 10) SDL.SetJoystickVirtualButton(pad, GamepadButton.SOUTH, false);
		if (frame == 12 && SDL.GetGamepadName(gamepad) == "Island Pad")
			Checks.set("rumble", SDL.RumbleGamepad(gamepad, 0x4000, 0x4000, 100) && rumbled);
	}

	public static function end()
		if (pad != null) SDL.CloseJoystick(pad);
}
