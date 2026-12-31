import haxe.Int64;
import haxe.io.Bytes;
import sdl3.*;
import Test.check;

/** Closures that SDL calls: during a call, later, and on its own threads. **/
class Callbacks {
	public static function run() {
		sync();
		watches();
		timers();
		threads();
		sound();
		dataNoCopy();
		stream();
		storage();
		joystick();
		clipboard();
		log();
		mainThread();
		app();
		// in this order: each would hide the slowness that the ones before look for
		manyInARow();
		removed();
		released();
		text();
		platform();
	}

	/** Other threads count here. **/
	static function counter() {
		final value = new AtomicInt();
		return {add: () -> { SDL.AddAtomicInt(value, 1); }, get: () -> SDL.GetAtomicInt(value)};
	}

	public static function wait(done:() -> Bool, ms = 3000):Bool {
		final end = SDL.GetTicks() + ms;
		while (!done()) {
			if (SDL.GetTicks() > end) return false;
			SDL.Delay(1);
		}
		return true;
	}

	static function sync() {
		final props = SDL.CreateProperties();
		SDL.SetStringProperty(props, "a", "1");
		SDL.SetNumberProperty(props, "b", 2);
		final names = [];
		check("enumerate properties", SDL.EnumerateProperties(props, (p, name) -> { Test.collect(); names.push(name); }));
		names.sort(Reflect.compare);
		check("enumerated names", names.join(",") == "a,b");
		var cleaned = null;
		SDL.SetPointerPropertyWithCleanup(props, "p", Bytes.alloc(4), value -> cleaned = value);
		SDL.ClearProperty(props, "p");
		check("property cleanup", cleaned != null);
		var threw = false;
		SDL.EnumerateProperties(props, (_, _) -> { try throw "inside" catch (e:String) threw = true; });
		check("exception inside a callback", threw);
		SDL.DestroyProperties(props);

		var found = false;
		check("enumerate directory", SDL.EnumerateDirectory("tests", (dir, name) -> {
			if (name == "Test.hx") found = true;
			return found ? EnumerationResult.SUCCESS : EnumerationResult.CONTINUE;
		}) && found);
	}

	static function watches() {
		var seen = 0;
		final watch = (event:Event) -> { if (event.type == EventType.USER) seen++; return true; };
		final event = new Event();
		event.type = EventType.USER;
		check("add event watch", SDL.AddEventWatch(watch));
		SDL.PushEvent(event);
		SDL.RemoveEventWatch(watch);
		SDL.PushEvent(event);
		check("event watch", seen == 1);
		SDL.FilterEvents(e -> e.type != EventType.USER);
		check("filter events", !SDL.HasEvent(EventType.USER));
		SDL.SetEventFilter(e -> e.type != EventType.USER);
		SDL.PushEvent(event);
		check("event filter", !SDL.HasEvent(EventType.USER));
		SDL.SetEventFilter(null);
		check("failed registration", !SDL.SetWindowHitTest(null, (_, _) -> HitTestResult.NORMAL));
		@:privateAccess check("failed registration is dropped", !sdl3._native.Callbacks.keyed.exists("SDL_SetWindowHitTest:"));

		final values = [];
		final hint = (name, old, value) -> { values.push(value); };
		SDL.AddHintCallback("HXSDL3_WATCHED", hint);
		SDL.SetHint("HXSDL3_WATCHED", "x");
		SDL.RemoveHintCallback("HXSDL3_WATCHED", hint);
		SDL.SetHint("HXSDL3_WATCHED", "y");
		check("hint callback", values.length == 2 && values[1] == "x");
	}

	static function timers() {
		final calls = counter();
		final short = SDL.AddTimer(1, (id, interval) -> { calls.add(); return calls.get() < 5 ? interval : 0; });
		check("timer", short != 0);
		check("timer repeats", wait(() -> calls.get() >= 5));
		SDL.Delay(10);
		check("timer ends", calls.get() == 5 && !SDL.RemoveTimer(short));
		@:privateAccess check("ended timer is forgotten", !sdl3._native.Callbacks.Timer.running.exists(short));
		final more = counter();
		final id = SDL.AddTimerNS(500000, (id, interval) -> { more.add(); return interval; });
		check("timer in ns", wait(() -> more.get() >= 3));
		check("remove timer", SDL.RemoveTimer(id));
		SDL.Delay(5);
		final last = more.get();
		SDL.Delay(10);
		check("removed timer is silent", more.get() == last);
	}

	static function threads() {
		final total = new Int32Ref(), mutex = SDL.CreateMutex(), lock = new Int32Ref();
		final threads = [for (i in 0...4) SDL.CreateThread(() -> {
			// Allocates a lot, so that collections run while SDL's threads are in Haxe code.
			var keep = [];
			for (n in 0...3000) {
				final r = new Rect();
				r.x = n;
				keep.push(r);
				if (keep.length > 50) keep = [];
				SDL.LockMutex(mutex);
				total.value++;
				SDL.UnlockMutex(mutex);
				if (n % 1000 == 0) Test.collect();
			}
			return 40 + i;
		}, 'worker $i')];
		final status = new Int32Ref();
		var sum = 0;
		for (t in threads) { SDL.WaitThread(t, status); sum += status.value; }
		check("threads", sum == 40 * 4 + 6 && total.value == 12000);
		SDL.DestroyMutex(mutex);
		check("spinlock", SDL.TryLockSpinlock(lock) && !SDL.TryLockSpinlock(lock));
		SDL.UnlockSpinlock(lock);
		final atomic = new AtomicInt();
		check("atomic", SDL.AddAtomicInt(atomic, 5) == 0 && SDL.CompareAndSwapAtomicInt(atomic, 5, 9) && SDL.GetAtomicInt(atomic) == 9);
		final rw = SDL.CreateRWLock(), sem = SDL.CreateSemaphore(1);
		SDL.LockRWLockForReading(rw);
		SDL.UnlockRWLock(rw);
		check("semaphore", SDL.TryWaitSemaphore(sem) && !SDL.WaitSemaphoreTimeout(sem, 1));
		SDL.DestroyRWLock(rw);
		SDL.DestroySemaphore(sem);
	}

	static function sound() {
		final spec = new AudioSpec();
		spec.format = AudioFormat.F32LE; spec.channels = 1; spec.freq = 48000;
		final calls = counter();
		final stream = SDL.OpenAudioDeviceStream(SDL.AUDIO_DEVICE_DEFAULT_PLAYBACK, spec, (stream, additional, total) -> {
			calls.add();
			final samples = new FloatRef(additional >> 2);
			for (i in 0...additional >> 2) samples.set(i, Math.sin(i));
			SDL.PutAudioStreamData(stream, samples, additional);
		});
		check("audio callback stream", stream != null && SDL.ResumeAudioStreamDevice(stream));
		for (_ in 0...10) Test.collect();
		check("audio callback", wait(() -> calls.get() > 5));
		final other = counter();
		SDL.SetAudioStreamGetCallback(stream, (_, _, _) -> other.add());
		check("replaced audio callback", wait(() -> other.get() > 1));
		SDL.DestroyAudioStream(stream);
		final last = other.get();
		SDL.Delay(20);
		check("destroyed stream is silent", other.get() == last);
	}

	static function dataNoCopy() {
		final spec = new AudioSpec();
		spec.format = AudioFormat.S16LE; spec.channels = 1; spec.freq = 8000;
		final stream = SDL.CreateAudioStream(spec, spec);
		var done = 0;
		(function() {
			final data = new Int16Ref(100);
			for (i in 0...100) data.set(i, i);
			check("put without copy", SDL.PutAudioStreamDataNoCopy(stream, data, 200, (_, size) -> done = size));
		})();
		Test.collect();
		final out = new Int16Ref(100);
		SDL.FlushAudioStream(stream);
		check("data kept alive", SDL.GetAudioStreamData(stream, out, 200) == 200 && out.get(99) == 99 && out.get(1) == 1);
		SDL.DestroyAudioStream(stream);
		check("put without copy done", done == 200);
	}

	/** An IOStream written in Haxe. **/
	static function stream() {
		final file = Bytes.alloc(64);
		var at = 0, closed = 0;
		function make() {
			final iface = new IOStreamInterface();
			iface.size = () -> 64;
			iface.seek = (offset, whence) -> {
				at = Int64.toInt(offset) + (whence == IOWhence.CUR ? at : whence == IOWhence.END ? 64 : 0);
				return at;
			};
			iface.write = (data, size, status) -> {
				final n = Int64.toInt(size);
				file.blit(at, data.toBytes(n), 0, n);
				at += n;
				return n;
			};
			iface.read = (data, size, status) -> {
				var n = Int64.toInt(size);
				if (n > 64 - at) { n = 64 - at; status.value = IOStatus.EOF; }
				data.copyFrom(file.sub(at, n), n);
				at += n;
				return n;
			};
			iface.close = () -> { closed++; return true; };
			return SDL.OpenIO(iface);
		}
		final io = make();
		Test.collect();
		check("open custom stream", io != null && SDL.GetIOSize(io) == 64);
		check("custom write", SDL.WriteU32BE(io, 0x01020304) && file.get(0) == 1 && file.get(3) == 4);
		check("text to a stream", SDL.IOprintf(io, "100%s") == 5 && file.getString(4, 5) == "100%s");
		SDL.SeekIO(io, 0, IOWhence.SET);
		final value = new Int32Ref();
		check("custom read", SDL.ReadU32BE(io, value) && value.value == 0x01020304);
		check("custom close", SDL.CloseIO(io) && closed == 1);
	}

	static function storage() {
		final files = ["one.txt" => "1", "two.txt" => "22"];
		var closed = false;
		final iface = new StorageInterface();
		iface.ready = () -> true;
		iface.close = () -> closed = true;
		iface.enumerate = (path, callback, context) -> {
			for (name in files.keys())
				if (SDL.CallEnumerateDirectoryCallback(callback, context, path, name) != EnumerationResult.CONTINUE) break;
			return true;
		};
		iface.info = (path, info) -> {
			if (!files.exists(path)) return SDL.SetError("no such file");
			info.type = PathType.FILE;
			info.size = files[path].length;
			return true;
		};
		iface.read_file = (path, destination, length) -> {
			destination.copyFrom(Bytes.ofString(files[path]), Int64.toInt(length));
			return true;
		};
		final storage = SDL.OpenStorage(iface);
		final size = new Int64Ref();
		check("custom storage", storage != null && SDL.StorageReady(storage) && SDL.GetStorageFileSize(storage, "two.txt", size) && size.value == 2);
		final data = Bytes.alloc(2);
		check("storage read", SDL.ReadStorageFile(storage, "two.txt", data, 2) && data.toString() == "22");
		final names = [];
		SDL.EnumerateStorageDirectory(storage, "", (_, name) -> { names.push(name); return EnumerationResult.CONTINUE; });
		check("storage enumerate", names.length == 2 && names.contains("one.txt"));
		check("storage error", SDL.GetStorageFileSize(storage, "three.txt", size) == false && SDL.GetError() == "no such file");
		check("storage close", SDL.CloseStorage(storage) && closed);
	}

	static function joystick() {
		final desc = new VirtualJoystickDesc();
		var rumbled = 0, cleaned = false;
		desc.type = JoystickType.GAMEPAD;
		desc.naxes = GamepadAxis.COUNT;
		desc.nbuttons = GamepadButton.COUNT;
		desc.Rumble = (low, high) -> { rumbled = low + high; return true; };
		var effect = "";
		desc.SendEffect = (data, size) -> { effect = data.toBytes(size).toString(); return true; };
		desc.Cleanup = () -> cleaned = true;
		final id = SDL.AttachVirtualJoystick(desc);
		Test.collect();
		final pad = SDL.OpenJoystick(id);
		check("rumble callback", id != 0 && SDL.RumbleJoystick(pad, 1000, 200, 10) && rumbled == 1200);
		check("effect callback", SDL.SendJoystickEffect(pad, Bytes.ofString("abc"), 3) && effect == "abc");
		SDL.CloseJoystick(pad);
		SDL.DetachVirtualJoystick(id);
		check("joystick cleanup", cleaned);
	}

	static function clipboard() {
		// The dummy video driver has a clipboard of its own; a real one belongs to the user.
		if (SDL.GetCurrentVideoDriver() != "dummy") return;
		var cleaned = 0;
		check("clipboard data", SDL.SetClipboardData((mime, size) -> {
			final text = 'as $mime';
			size.value = text.length;
			return Bytes.ofString(text);
		}, () -> cleaned++, PtrRef.ofStrings(["text/a", "text/b"]), 2));
		Test.collect();
		final size = new SizeRef();
		final data = SDL.GetClipboardData("text/b", size);
		check("clipboard callback", data != null && data.toBytes(Int64.toInt(size.value)).toString() == "as text/b");
		SDL.free(data);
		SDL.ClearClipboardData();
		check("clipboard cleanup", cleaned == 1);
	}

	static function log() {
		final lines = [];
		SDL.SetLogOutputFunction((category, priority, message) -> lines.push('$category $priority $message'));
		SDL.Log("50% %s");
		SDL.LogError(LogCategory.AUDIO, "no");
		SDL.SetLogOutputFunction((_, _, message) -> lines.push("again"));
		SDL.Log("x");
		check("log callback", lines.join("|") == '0 ${LogPriority.INFO} 50% %s|${LogCategory.AUDIO} ${LogPriority.ERROR} no|again');
		SDL.SetLogOutputFunction(null);
		SDL.LogMessage(LogCategory.APPLICATION, LogPriority.INFO, "back to the default log");
		check("default log", lines.length == 3);
	}

	static function mainThread() {
		final calls = counter();
		var other = false;
		final thread = SDL.CreateThread(() -> {
			SDL.RunOnMainThread(() -> { other = SDL.IsMainThread(); calls.add(); }, true);
			return calls.get();
		}, "asks");
		check("run on main thread", wait(() -> { SDL.PumpEvents(); return calls.get() == 1; }) && other);
		SDL.WaitThread(thread, null);
	}

	static function app() {
		check("run app", SDL.RunApp(0, null, (argc, argv) -> 7, null) == 7);
	}

	/** A callback costs the same after many others. **/
	static function manyInARow() {
		final props = SDL.CreateProperties();
		SDL.SetNumberProperty(props, "n", 1);
		var calls = 0;
		final each = (_, _) -> { calls++; };
		function best():Float {
			var least = 1e9;
			for (_ in 0...3) {
				final start = haxe.Timer.stamp();
				for (_ in 0...2000) SDL.EnumerateProperties(props, each);
				least = Math.min(least, haxe.Timer.stamp() - start);
			}
			return least;
		}
		final first = best();
		for (_ in 0...60000) SDL.EnumerateProperties(props, each);
		final last = best();
		check("callbacks stay fast", calls == 72000 && last < first * 8 + 0.02);
		if (last >= first * 8 + 0.02) Sys.println('  2000 callbacks took ${Math.round(first * 1e6)} us, later ${Math.round(last * 1e6)} us');
		SDL.DestroyProperties(props);
	}

	/** SDL itself must forget a removed callback: with each one that it still calls, a call takes longer. **/
	static function removed() {
		final event = new Event();
		event.type = EventType.USER;
		function best(call:() -> Void):Float {
			var least = 1e9;
			for (_ in 0...20) {
				final start = haxe.Timer.stamp();
				call();
				least = Math.min(least, haxe.Timer.stamp() - start);
			}
			return least;
		}
		final push = () -> { SDL.PushEvent(event); SDL.FlushEvent(EventType.USER); };
		var value = 0;
		final change = () -> { SDL.SetHint("HXSDL3_REMOVED", '${value++}'); };
		final before = best(push), beforeHint = best(change);
		for (_ in 0...5000) {
			final watch = e -> true, changed = (_, _, _) -> {};
			SDL.AddEventWatch(watch);
			SDL.RemoveEventWatch(watch);
			SDL.AddHintCallback("HXSDL3_REMOVED", changed);
			SDL.RemoveHintCallback("HXSDL3_REMOVED", changed);
		}
		check("removed event watches", best(push) < before * 8 + 0.00002);
		check("removed hint callbacks", best(change) < beforeHint * 8 + 0.00002);
	}

	/** Slots must not keep closures alive after their last use. **/
	static function released() {
		final event = new Event();
		event.type = EventType.USER;
		for (_ in 0...2000) {
			final watch = e -> true;
			SDL.AddEventWatch(watch);
			SDL.RemoveEventWatch(watch);
			SDL.SetEventFilter(e -> true);
		}
		SDL.SetEventFilter(null);
		check("many closures", SDL.PushEvent(event));
		SDL.FlushEvent(EventType.USER);
	}

	static function text() {
		check("set error", !SDL.SetError("bad %d") && SDL.GetError() == "bad %d");
		final env = SDL.GetEnvironment();
		check("environment", SDL.SetEnvironmentVariable(env, "HXSDL3_ENV", "ğ", true) && SDL.GetEnvironmentVariable(env, "HXSDL3_ENV") == "ğ");
		final list = SDL.GetEnvironmentVariables(env);
		check("string array", list.strings().contains("HXSDL3_ENV=ğ"));
		SDL.free(list);
		final block = SDL.malloc(16);
		SDL.memset(block, 7, 16);
		check("malloc", block.getU8(15) == 7);
		SDL.free(block);
		SDL.srand(1);
		final n = SDL.rand(10);
		check("random", n >= 0 && n < 10 && SDL.randf() < 1);
	}

	/** Functions of other platforms exist everywhere and fail with an error. **/
	static function platform() {
		check("foreign platform", SDL.GetAndroidSDKVersion() == 0 && SDL.GetError() != "");
		final thread = SDL.GetCurrentThreadID();
		check("thread id", Int64.compare(thread, 0) != 0);
	}
}
