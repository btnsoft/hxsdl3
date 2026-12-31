import haxe.Int64;
import sdl3.*;

/** Runs without a visible window, sound device or real gamepad. **/
class Test {
	static var failed = 0;
	static var passed = 0;

	public static function check(what:String, ok:Bool) {
		if (ok) passed++ else { failed++; Sys.println('FAIL $what   SDL: ${SDL.GetError()}'); }
	}

	static function main() {
		structs();
		views();
		strings();
		SDL.SetHint(SDL.HINT_AUDIO_DRIVER, "dummy");
		SDL.SetHint(SDL.HINT_JOYSTICK_ALLOW_BACKGROUND_EVENTS, "1");
		SDL.SetMainReady();
		check("init", SDL.Init(InitFlags.VIDEO | InitFlags.AUDIO | InitFlags.GAMEPAD));
		check("version", SDL.GetVersion() == SDL.MAJOR_VERSION * 1000000 + SDL.MINOR_VERSION * 1000 + SDL.MICRO_VERSION);
		window();
		events();
		gamepad();
		audio();
		surface();
		Behaviour.run();
		Bindings.run();
		Callbacks.run();
		Libraries.run();
		Stress.run();
		Lifetimes.run();
		SDL.Quit();
		Sys.println('$passed passed, $failed failed (${#if hl "HashLink" #else "C++" #end}, ${SDL.GetPlatform()}, SDL ${SDL.GetRevision()})');
		Sys.exit(failed == 0 ? 0 : 1);
	}

	public static function collect() {
		for (_ in 0...3) {
			#if hl hl.Gc.major(); #else cpp.vm.Gc.run(true); #end
			for (_ in 0...2000) new Rect(4);
		}
	}

	/** Memory that is seen as another type belongs to its first owner, and is freed once. **/
	static function views() {
		final owners = [for (i in 0...500) { final r = new Rect(); r.x = i; r; }];
		for (owner in owners) {
			owner.as(new Rect());
			Mem.wrap(new Rect(), owner.ptr);
		}
		collect();
		final others = [for (_ in 0...2000) new Rect()];
		var kept = 0;
		for (i in 0...owners.length) if (owners[i].x == i) kept++;
		check("memory seen as another type", kept == owners.length && others.length == 2000);

		final all = new Rect(2), last = all.at(1);
		last.x = 7;
		owners[3].as(all);
		collect();
		check("parts of a reused struct", last.x == 7 && all.x == 3);

		final nothing:Data = haxe.io.Bytes.alloc(0);
		check("empty bytes", Mem.ofBytes(haxe.io.Bytes.alloc(0)) != null && (nothing : Mem) != null);
	}

	static function structs() {
		final r = new Rect();
		check("zeroed", r.x == 0 && r.h == 0);
		r.x = -5; r.w = 10; r.h = 20;
		check("fields", r.x == -5 && r.w == 10);
		final many = new FRect(3);
		many.at(2).y = 1.5;
		check("array element", many.at(2).y == 1.5 && many.at(1).y == 0 && many.getF32(2 * FRect.SIZE + 4) == 1.5);

		final a = new Rect(), b = new Rect(), out = new Rect();
		a.w = a.h = 10; b.x = b.y = 5; b.w = b.h = 10;
		check("struct arguments", SDL.GetRectIntersection(a, b, out) && out.x == 5 && out.w == 5);
		final p = new Point(); p.x = 3; p.y = 4;
		check("inline function", SDL.PointInRect(p, a));

		final made = FRect.of(1, 2, 3.5, 4);
		check("struct with values", made.y == 2 && made.w == 3.5);
		final middle = Int32Ref.of([1, 2, 3]).slice(8);
		collect();
		check("slice", middle.getI32(0) == 3);
		check("mouse buttons", SDL.BUTTON_RIGHT == 3 && MouseButtonFlags.RMASK.has(MouseButtonFlags.RMASK) && !(MouseButtonFlags.LMASK | MouseButtonFlags.MMASK).has(MouseButtonFlags.RMASK));

		// A pointer stored in a struct must keep its target alive, also through an array element.
		final info = new GPUGraphicsPipelineCreateInfo();
		(function() {
			final attributes = new GPUVertexAttribute(2);
			attributes.at(1).offset = 1234;
			info.vertex_input_state.vertex_attributes = attributes;
		})();
		collect();
		check("kept alive", info.vertex_input_state.vertex_attributes.at(1).offset == 1234);

		// The same through a pointer to an array element, which must not mix up the fields of that array.
		final outer = new GPUGraphicsPipelineCreateInfo();
		(function() {
			final buffers = new GPUVertexInputState(2);
			buffers.at(0).vertex_attributes = new GPUVertexAttribute(1);
			buffers.at(0).vertex_attributes.offset = 11;
			final holder = new PtrRef();
			holder.setMem(0, buffers.at(1));
			final second = holder.getMem(0, new GPUVertexInputState(0));
			second.vertex_attributes = new GPUVertexAttribute(1);
			second.vertex_attributes.offset = 22;
			outer.vertex_input_state.vertex_attributes = buffers.at(0).vertex_attributes;
			info.vertex_input_state.vertex_attributes = second.vertex_attributes;
		})();
		collect();
		check("kept through elements", outer.vertex_input_state.vertex_attributes.offset == 11 && info.vertex_input_state.vertex_attributes.offset == 22);

		final wide = new Int64Ref();
		wide.value = Int64.make(0x12345678, 0x9ABCDEF0);
		check("int64", wide.value == Int64.make(0x12345678, 0x9ABCDEF0));
		check("refs", Int32Ref.of([1, -2, 3]).get(1) == -2 && FloatRef.of([0.5]).value == 0.5);
		final u8 = new UInt8Ref(); u8.value = 200;
		final s8 = new Int8Ref(); s8.value = -3;
		check("small ints", u8.value == 200 && s8.value == -3);
	}

	static function strings() {
		final text = "Merhaba dünya ğüşıöç 日本 🎮";
		check("utf-8", SDL.SetHint("HXSDL3_TEST", text) && SDL.GetHint("HXSDL3_TEST") == text);
		check("null string", SDL.GetHint("HXSDL3_MISSING") == null);
		final desc = new GPUShaderCreateInfo();
		desc.entrypoint = text;
		collect();
		check("string field", desc.entrypoint == text);
		final guid = SDL.StringToGUID("030000005e0400008e02000014010000");
		final buffer = haxe.io.Bytes.alloc(33);
		SDL.GUIDToString(guid, buffer, 33);
		check("struct by value", buffer.getString(0, 32) == "030000005e0400008e02000014010000");
		final before = SDL.GetPerformanceCounter();
		SDL.Delay(5);
		check("64-bit result", SDL.GetPerformanceCounter() > before && SDL.GetPerformanceFrequency() > 0);
	}

	static function window() {
		final w = SDL.CreateWindow("test", 320, 200, WindowFlags.HIDDEN | WindowFlags.RESIZABLE);
		check("window", w != null);
		check("window flags", SDL.GetWindowFlags(w).has(WindowFlags.HIDDEN) && !SDL.GetWindowFlags(w).has(WindowFlags.FULLSCREEN));
		check("title", SDL.SetWindowTitle(w, "oyun") && SDL.GetWindowTitle(w) == "oyun");
		final x = new Int32Ref(), y = new Int32Ref();
		check("out parameters", SDL.GetWindowSize(w, x, y) && x.value == 320 && y.value == 200);
		check("same handle", SDL.GetWindowFromID(SDL.GetWindowID(w)) == w);
		final list = [w, null];
		check("handle in array", list[0] == w);
		check("null handle in array", list[1] == null);
		check("handle indexOf", list.indexOf(w) == 0 && list.contains(w));
		final byName:Map<String, Window> = ["main" => w];
		check("handles in maps", byName["main"] == w && byName["other"] == null);
		check("missing handle", SDL.GetWindowFromID(999999) == null);
		SDL.DestroyWindow(w);
	}

	static function events() {
		final event = new Event();
		while (SDL.PollEvent(event)) {}
		final sent = new Event();
		sent.type = EventType.KEY_DOWN;
		sent.key.scancode = Scancode.SPACE;
		sent.key.key = Keycode.SPACE;
		sent.key.down = true;
		check("push event", SDL.PushEvent(sent));
		var seen = false;
		while (SDL.PollEvent(event))
			if (event.type == EventType.KEY_DOWN)
				seen = event.key.scancode == Scancode.SPACE && event.key.key == Keycode.SPACE && event.key.down;
		check("poll event", seen);
		check("wait timeout", !SDL.WaitEventTimeout(event, 5) || event.type != 0);
	}

	static function gamepad() {
		final desc = new VirtualJoystickDesc();
		desc.version = VirtualJoystickDesc.SIZE;
		desc.type = JoystickType.GAMEPAD;
		desc.naxes = GamepadAxis.COUNT;
		desc.nbuttons = GamepadButton.COUNT;
		desc.name = "Virtual Pad";
		final id = SDL.AttachVirtualJoystick(desc);
		check("virtual gamepad", id != 0 && SDL.IsGamepad(id));
		final pad = SDL.OpenGamepad(id);
		check("gamepad name", SDL.GetGamepadName(pad) != null);
		final stick = SDL.GetGamepadJoystick(pad);
		SDL.SetJoystickVirtualButton(stick, GamepadButton.SOUTH, true);
		SDL.SetJoystickVirtualAxis(stick, GamepadAxis.LEFTX, -20000);
		SDL.UpdateJoysticks();
		check("button", SDL.GetGamepadButton(pad, GamepadButton.SOUTH) && !SDL.GetGamepadButton(pad, GamepadButton.EAST));
		check("axis", SDL.GetGamepadAxis(pad, GamepadAxis.LEFTX) == -20000);
		final count = new Int32Ref();
		final ids = SDL.GetGamepads(count);
		var listed = false;
		for (i in 0...count.value) if (ids.get(i) == id) listed = true;
		SDL.free(ids);
		check("returned array", listed);
		SDL.CloseGamepad(pad);
		SDL.DetachVirtualJoystick(id);
	}

	static function audio() {
		final spec = new AudioSpec();
		spec.format = AudioFormat.F32LE; spec.channels = 1; spec.freq = 48000;
		final stream = SDL.OpenAudioDeviceStream(SDL.AUDIO_DEVICE_DEFAULT_PLAYBACK, spec);
		check("audio stream", stream != null);
		final samples = new FloatRef(4800);
		check("queue audio", SDL.PutAudioStreamData(stream, samples, 4800 * 4) && SDL.GetAudioStreamQueued(stream) == 19200);
		SDL.ResumeAudioStreamDevice(stream);
		check("audio plays", Callbacks.wait(() -> SDL.GetAudioStreamQueued(stream) < 19200));
		SDL.DestroyAudioStream(stream);
	}

	static function surface() {
		final s = SDL.CreateSurface(4, 4, PixelFormat.RGBA32);
		check("surface", s != null && s.w == 4 && s.format == PixelFormat.RGBA32);
		SDL.FillSurfaceRect(s, null, SDL.MapSurfaceRGBA(s, 10, 20, 30, 255));
		check("pixels", s.pixels.getU8(0) == 10 && s.pixels.toBytes(4).get(2) == 30);
		SDL.DestroySurface(s);
	}
}
