import haxe.Int64;
import haxe.io.Bytes;
import sdl3.*;
import Test.check;

/** What other SDL3 bindings test and we did not: sdl3-rs (events, audio, video, render; MIT), ppy/SDL3-CS (clipboard,
	strings, bool; MIT) and more of SDL's own suite (iostream, guid, hints, joystick, video; zlib). Written anew for Haxe. **/
class Bindings {
	public static function run() {
		readOnly();
		userEvents();
		bools();
		strings();
		wav();
		audioDevice();
		numbers();
		dynamicMemory();
		guid();
		mapping();
		hints();
		logPriorities();
		clock();
		window();
		target();
		clipboard();
	}

	// sdl3-rs, tests/events.rs
	static function userEvents() {
		final first = SDL.RegisterEvents(1), second = SDL.RegisterEvents(2);
		check("registered events", first >= (EventType.USER : Int) && second == first + 1);
		final event = new Event();
		SDL.FlushEvents(EventType.FIRST, EventType.LAST);
		(function() {
			final text = Bytes.ofString("hello"), sent = new Event();
			sent.type = second + 1;
			sent.user.code = -456;
			sent.user.data1 = text;
			sent.user.data2 = Int32Ref.of([7, 8]);
			check("push user event", SDL.PushEvent(sent));
			check("user event", SDL.PollEvent(event) && event.type == second + 1 && event.user.code == -456);
			check("user event data", event.user.data1.toBytes(5).toString() == "hello" && event.user.data2.getI32(4) == 8);
			check("event data is the same memory", Mem.address(event.user.data2) == Mem.address(sent.user.data2));
		})();
		SDL.SetEventEnabled(first, false);
		check("disabled event", !SDL.EventEnabled(first) && SDL.EventEnabled(second));
	}

	// ppy, TestSDLBool.cs: a C bool is one byte
	static function bools() {
		final event = new Event();
		event.key.raw = 0xffff;
		event.key.down = true;
		check("bool field", event.key.down && !event.key.repeat && event.key.raw == 0xffff);
		event.key.repeat = true;
		event.key.down = false;
		check("bool fields next to each other", !event.key.down && event.key.repeat && event.key.raw == 0xffff);
		final refs = new BoolRef(3);
		refs.setBool(1, true);
		check("bool array", !refs.getBool(0) && refs.getBool(1) && !refs.getBool(2));
		final props = SDL.CreateProperties();
		SDL.SetBooleanProperty(props, "yes", true);
		SDL.SetBooleanProperty(props, "no", false);
		check("bool results", SDL.GetBooleanProperty(props, "yes", false) && !SDL.GetBooleanProperty(props, "no", true) && SDL.GetBooleanProperty(props, "?", true));
		SDL.DestroyProperties(props);
	}

	// ppy, TestUtf8String.cs
	static function strings() {
		final props = SDL.CreateProperties();
		inline function back(value:Null<String>):Null<String> {
			SDL.SetStringProperty(props, "s", value);
			return SDL.GetStringProperty(props, "s", null);
		}
		check("empty string", back("") == "");
		check("null string property", back(null) == null);
		check("string ends at its NUL", back("test\x00test") == "test");
		check("letters of 1 to 4 bytes", back("aİ€🎮") == "aİ€🎮");
		final long = StringTools.lpad("", "ğ", 5000);
		check("long string", back(long) == long);
		SDL.DestroyProperties(props);
	}

	// sdl3-rs, tests/audio.rs; the file is made here
	static function wav() {
		final samples = 441, file = Bytes.alloc(44 + samples * 2);
		inline function tag(at:Int, s:String) file.blit(at, Bytes.ofString(s), 0, 4);
		tag(0, "RIFF"); file.setInt32(4, file.length - 8); tag(8, "WAVE");
		tag(12, "fmt "); file.setInt32(16, 16); file.setUInt16(20, 1); file.setUInt16(22, 1);
		file.setInt32(24, 22050); file.setInt32(28, 44100); file.setUInt16(32, 2); file.setUInt16(34, 16);
		tag(36, "data"); file.setInt32(40, samples * 2);
		for (i in 0...samples) file.setUInt16(44 + i * 2, i);
		final spec = new AudioSpec(), data = new PtrRef(), length = new Int32Ref();
		check("load wav", SDL.LoadWAV_IO(SDL.IOFromConstMem(file, file.length), true, spec, data, length));
		check("wav format", spec.freq == 22050 && spec.format == AudioFormat.S16LE && spec.channels == 1 && length.value == samples * 2);
		final sound = Mem.wrap(new Mem(0), data.value);
		check("wav samples", sound.getU16(2 * 440) == 440);
		SDL.free(sound);
		check("damaged wav", !SDL.LoadWAV_IO(SDL.IOFromConstMem(Bytes.alloc(64), 64), true, spec, data, length) && data.value == null && SDL.GetError() != "");
	}

	// sdl3-rs, tests/audio.rs
	static function audioDevice() {
		final spec = new AudioSpec(), from = new AudioSpec(), to = new AudioSpec();
		spec.format = AudioFormat.F32LE; spec.channels = 1; spec.freq = 48000;
		final stream = SDL.OpenAudioDeviceStream(SDL.AUDIO_DEVICE_DEFAULT_PLAYBACK, spec);
		check("starts paused", SDL.AudioStreamDevicePaused(stream));
		check("resume", SDL.ResumeAudioStreamDevice(stream) && !SDL.AudioStreamDevicePaused(stream));
		check("pause", SDL.PauseAudioStreamDevice(stream) && SDL.AudioStreamDevicePaused(stream));
		check("stream format", SDL.GetAudioStreamFormat(stream, from, to) && from.freq == 48000 && from.channels == 1 && to.freq > 0);
		SDL.DestroyAudioStream(stream);
		final free = SDL.CreateAudioStream(spec, spec);
		SDL.PutAudioStreamData(free, new FloatRef(128), 512);
		check("available bytes", SDL.GetAudioStreamAvailable(free) == 512);
		check("clear", SDL.ClearAudioStream(free) && SDL.GetAudioStreamAvailable(free) == 0 && SDL.FlushAudioStream(free));
		SDL.DestroyAudioStream(free);
	}

	// SDL, iostrm_testFileWriteReadEndian
	static function numbers() {
		final memory = Bytes.alloc(64), io = SDL.IOFromMem(memory, 64);
		final big = Int64.make(0x81234567, 0x89abcdef);
		check("write numbers", SDL.WriteU8(io, 0xfe) && SDL.WriteU16BE(io, 0xfedc) && SDL.WriteU32LE(io, 0x81234567) && SDL.WriteS64BE(io, big) && SDL.WriteU64LE(io, big));
		check("byte order", memory.get(1) == 0xfe && memory.get(2) == 0xdc && memory.get(3) == 0x67 && memory.get(7) == 0x81 && memory.get(15) == 0xef && memory.get(22) == 0x81);
		check("seek", SDL.SeekIO(io, 0, IOWhence.SET) == 0);
		final u8 = new UInt8Ref(), u16 = new UInt16Ref(), i32 = new Int32Ref(), a = new Int64Ref(), b = new Int64Ref();
		check("read numbers", SDL.ReadU8(io, u8) && SDL.ReadU16BE(io, u16) && SDL.ReadU32LE(io, i32) && SDL.ReadS64BE(io, a) && SDL.ReadU64LE(io, b));
		check("small numbers", u8.value == 0xfe && u16.value == 0xfedc && i32.value == 0x81234567);
		check("64-bit numbers", a.value == big && b.value == big);
		SDL.SeekIO(io, 0, IOWhence.END);
		check("read past the end", !SDL.ReadU8(io, u8) && SDL.GetIOStatus(io) == IOStatus.EOF);
		SDL.CloseIO(io);
	}

	// SDL, iostrm_testDynamicMem
	static function dynamicMemory() {
		final io = SDL.IOFromDynamicMem();
		for (i in 0...2000) SDL.WriteU16LE(io, i);
		check("dynamic memory", SDL.GetIOSize(io) == 4000);
		final memory = SDL.GetPointerProperty(SDL.GetIOProperties(io), SDL.PROP_IOSTREAM_DYNAMIC_MEMORY_POINTER, null);
		check("pointer property", memory != null && memory.getU16(2 * 1999) == 1999);
		SDL.CloseIO(io);
	}

	// SDL, testautomation_guid.c: a struct that goes in and comes out by value
	static function guid() {
		final text = "030000005e0400008e02000014010000", out = Bytes.alloc(33);
		final id = SDL.StringToGUID(text);
		check("guid from text", id.data.getU8(0) == 3 && id.data.getU8(4) == 0x5e && id.data.getU8(12) == 0x14);
		SDL.GUIDToString(id, out, 33);
		check("guid to text", out.getString(0, 32) == text && out.get(32) == 0);
	}

	// SDL, joystick_testMappings
	static function mapping() {
		final desc = new VirtualJoystickDesc();
		desc.version = VirtualJoystickDesc.SIZE;
		desc.type = JoystickType.GAMEPAD;
		desc.naxes = 6; desc.nbuttons = 15;
		desc.name = "Mapped Pad";
		final id = SDL.AttachVirtualJoystick(desc), name = Bytes.alloc(33);
		SDL.GUIDToString(SDL.GetJoystickGUIDForID(id), name, 33);
		// A and B change places
		check("set mapping", SDL.SetGamepadMapping(id, '${name.getString(0, 32)},Mapped Pad,a:b1,b:b0,leftx:a0,'));
		final pad = SDL.OpenGamepad(id);
		check("get mapping", SDL.GetGamepadMapping(pad).indexOf("a:b1") > 0);
		SDL.SetJoystickVirtualButton(SDL.GetGamepadJoystick(pad), 0, true);
		SDL.UpdateGamepads();
		check("mapped button", SDL.GetGamepadButton(pad, GamepadButton.EAST) && !SDL.GetGamepadButton(pad, GamepadButton.SOUTH));
		check("no mapping", SDL.GetGamepadMappingForGUID(new GUID()) == null || SDL.GetGamepadMappingForGUID(new GUID()) != "");
		SDL.CloseGamepad(pad);
		SDL.DetachVirtualJoystick(id);
	}

	// SDL, testautomation_hints.c
	static function hints() {
		check("unknown hint", SDL.GetHint("HXSDL3_OTHER") == null && SDL.GetHintBoolean("HXSDL3_OTHER", true));
		check("hint", SDL.SetHint("HXSDL3_OTHER", "0") && SDL.GetHint("HXSDL3_OTHER") == "0" && !SDL.GetHintBoolean("HXSDL3_OTHER", true));
		SDL.SetHintWithPriority("HXSDL3_OTHER", "strong", HintPriority.OVERRIDE);
		check("hint priority", !SDL.SetHintWithPriority("HXSDL3_OTHER", "weak", HintPriority.DEFAULT) && SDL.GetHint("HXSDL3_OTHER") == "strong");
		check("reset hint", SDL.ResetHint("HXSDL3_OTHER") && SDL.GetHint("HXSDL3_OTHER") == null);
	}

	// SDL, testautomation_log.c
	static function logPriorities() {
		SDL.SetLogPriority(LogCategory.CUSTOM, LogPriority.CRITICAL);
		check("log priority", SDL.GetLogPriority(LogCategory.CUSTOM) == LogPriority.CRITICAL);
		var lines = 0;
		SDL.SetLogOutputFunction((_, _, _) -> lines++);
		SDL.LogWarn(LogCategory.CUSTOM, "quiet");
		SDL.LogCritical(LogCategory.CUSTOM, "loud");
		SDL.SetLogOutputFunction(null);
		check("quiet category", lines == 1);
		SDL.ResetLogPriorities();
	}

	// SDL, testautomation_timer.c
	static function clock() {
		final counter = SDL.GetPerformanceCounter(), ns = SDL.GetTicksNS();
		SDL.DelayNS(2000000);
		check("clock", SDL.GetPerformanceCounter() > counter && SDL.GetPerformanceFrequency() > 0 && SDL.GetTicksNS() - ns >= 2000000);
	}

	// SDL, testautomation_video.c
	static function window() {
		final w = SDL.CreateWindow("limits", 200, 100, WindowFlags.HIDDEN | WindowFlags.RESIZABLE);
		final x = new Int32Ref(), y = new Int32Ref();
		check("smallest size", SDL.SetWindowMinimumSize(w, 50, 40) && SDL.GetWindowMinimumSize(w, x, y) && x.value == 50 && y.value == 40);
		check("largest size", SDL.SetWindowMaximumSize(w, 500, 400) && SDL.GetWindowMaximumSize(w, x, y) && x.value == 500 && y.value == 400);
		final surface = SDL.GetWindowSurface(w);
		check("window surface", surface != null && surface.w >= 200 && SDL.WindowHasSurface(w) && SDL.FillSurfaceRect(surface, null, 0) && SDL.UpdateWindowSurface(w));
		SDL.DestroyWindow(w);
		check("window by a wrong id", SDL.GetWindowFromID(0) == null && SDL.GetError() != "");
	}

	// sdl3-rs, tests/render.rs
	static function target() {
		check("render drivers", SDL.GetNumRenderDrivers() > 0 && SDL.GetRenderDriver(0) != null && SDL.GetRenderDriver(-1) == null);
		final surface = SDL.CreateSurface(8, 8, PixelFormat.RGBA32), r = SDL.CreateSoftwareRenderer(surface);
		check("renderer name", SDL.GetRendererName(r) == SDL.SOFTWARE_RENDERER);
		final texture = SDL.CreateTexture(r, PixelFormat.RGBA32, TextureAccess.TARGET, 4, 4);
		check("no target", SDL.GetRenderTarget(r) == null);
		check("target", SDL.SetRenderTarget(r, texture) && Mem.address(SDL.GetRenderTarget(r)) == Mem.address(texture));
		check("target is back", SDL.SetRenderTarget(r, null) && SDL.GetRenderTarget(r) == null);
		final clip = new Rect();
		check("clip", SDL.SetRenderClipRect(r, Rect.of(1, 2, 3, 4)) && SDL.GetRenderClipRect(r, clip) && clip.y == 2 && clip.h == 4 && SDL.RenderClipEnabled(r));
		check("no clip", SDL.SetRenderClipRect(r, null) && !SDL.RenderClipEnabled(r));
		SDL.DestroyRenderer(r);
		SDL.DestroySurface(surface);
	}

	// ppy, TestClipboard.cs, and SDL, testautomation_clipboard.c
	static function clipboard() {
		if (SDL.GetCurrentVideoDriver() != "dummy") return; // a real clipboard belongs to the user
		final asked = [];
		var cleaned = 0;
		SDL.SetClipboardData((mime, size) -> { asked.push(mime); size.value = 17; return null; }, () -> cleaned++, PtrRef.ofStrings(["test/one", "test/two"]), 2);
		check("clipboard types", SDL.HasClipboardData("test/one") && SDL.HasClipboardData("test/two") && !SDL.HasClipboardData("test/three"));
		final count = new SizeRef(), types = SDL.GetClipboardMimeTypes(count);
		check("clipboard type names", count.value == 2 && types.strings().join(",") == "test/one,test/two");
		SDL.free(types);
		final size = new SizeRef();
		check("clipboard without data", SDL.GetClipboardData("test/one", size) == null && asked.join(",") == "test/one");
		check("clipboard is cleared once", SDL.ClearClipboardData() && cleaned == 1 && !SDL.HasClipboardData("test/one"));
		check("clipboard text", SDL.SetClipboardText("kopya ğ") && SDL.HasClipboardText() && SDL.GetClipboardText() == "kopya ğ");
		check("empty clipboard", SDL.SetClipboardText("") && !SDL.HasClipboardText() && SDL.GetClipboardText() == "");
		check("primary selection", SDL.SetPrimarySelectionText("seçim") && SDL.GetPrimarySelectionText() == "seçim");
	}

	/** Fields that the headers call read-only cannot be set: SDL needs them as it made them. **/
	static function readOnly() {
		final text = new sdl3.ttf.TextData(), surface = new Surface(), texture = new Texture();
		check("read-only fields can be read", text.w + text.num_ops + surface.pitch + texture.h == 0 && text.font.ptr == null && text.engine == null);
		check("read-only numbers of a text", !Compiles.that(text.x = 1) && !Compiles.that(text.y = 1) && !Compiles.that(text.w = 1)
			&& !Compiles.that(text.h = 1) && !Compiles.that(text.num_ops = 1) && !Compiles.that(text.num_clusters = 1));
		check("read-only pointers of a text", !Compiles.that(text.font = text.font) && !Compiles.that(text.layout = text.layout)
			&& !Compiles.that(text.ops = null) && !Compiles.that(text.clusters = null) && !Compiles.that(text.engine = null)
			&& !Compiles.that(text.props = text.props));
		check("read-only fields of a surface", !Compiles.that(surface.flags = surface.flags) && !Compiles.that(surface.format = surface.format)
			&& !Compiles.that(surface.w = 1) && !Compiles.that(surface.h = 1) && !Compiles.that(surface.pitch = 1));
		check("read-only fields of a texture", !Compiles.that(texture.format = texture.format) && !Compiles.that(texture.w = 1) && !Compiles.that(texture.h = 1));
		check("the other fields can be set", Compiles.that(text.needs_layout_update = true) && Compiles.that(text.needs_engine_update = true)
			&& Compiles.that(text.engine_text = null) && Compiles.that(surface.refcount = 2) && Compiles.that(surface.pixels = null));
	}
}
