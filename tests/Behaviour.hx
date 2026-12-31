import haxe.Int64;
import haxe.io.Bytes;
import sdl3.*;
import Test.check;

/** The situations of SDL's own test suite (test/testautomation_*.c) in which a binding can go wrong: returned arrays,
	structs from SDL, out parameters, drawn pixels, missing values and errors. **/
class Behaviour {
	public static function run() {
		rects();
		pixels();
		renderer();
		properties();
		streams();
		time();
		keyboard();
		video();
		sound();
		files();
		system();
		nothing();
	}

	static function rect(x, y, w, h) {
		final r = new FRect();
		r.x = x; r.y = y; r.w = w; r.h = h;
		return r;
	}

	static function rects() {
		final out = new FRect();
		check("float union", SDL.GetRectUnionFloat(rect(0, 0, 1.5, 1), rect(-2, 0.5, 1, 1), out) && out.x == -2 && out.w == 3.5 && out.h == 1.5);
		final points = new FPoint(3);
		points.at(1).x = 4; points.at(2).y = -2.5;
		check("enclosing points", SDL.GetRectEnclosingPointsFloat(points, 3, null, out) && out.y == -2.5 && out.w >= 4);
		check("no points", !SDL.GetRectEnclosingPointsFloat(points, 0, null, out));
		final area = new Rect();
		area.w = area.h = 32;
		final x1 = Int32Ref.of([-5]), y1 = Int32Ref.of([10]), x2 = Int32Ref.of([50]), y2 = Int32Ref.of([10]);
		check("clipped line", SDL.GetRectAndLineIntersection(area, x1, y1, x2, y2) && x1.value == 0 && x2.value == 31 && y2.value == 10);
	}

	static function pixel(s:Surface, x:Int, y:Int):Int {
		final r = new UInt8Ref(), g = new UInt8Ref(), b = new UInt8Ref(), a = new UInt8Ref();
		return SDL.ReadSurfacePixel(s, x, y, r, g, b, a) ? r.value << 16 | g.value << 8 | b.value : -1;
	}

	static function pixels() {
		final details = SDL.GetPixelFormatDetails(PixelFormat.RGB565);
		check("format details", details.bits_per_pixel == 16 && details.Rmask == 0xF800 && details.Gbits == 6);
		check("bad format", SDL.GetPixelFormatDetails(cast 0x16792004) == null && SDL.GetError() != "");
		final palette = SDL.CreatePalette(4), colors = new Color(2);
		colors.at(1).g = 200;
		check("palette", SDL.SetPaletteColors(palette, colors, 2, 2) && palette.ncolors == 4 && palette.colors.at(3).g == 200 && palette.colors.at(0).g == 255);
		SDL.DestroyPalette(palette);

		final s = SDL.CreateSurface(4, 4, PixelFormat.XRGB8888), d = SDL.CreateSurface(8, 8, PixelFormat.XRGB8888);
		SDL.FillSurfaceRect(s, null, 0x112233);
		final spot = new Rect(), to = new Rect();
		spot.w = spot.h = 1;
		SDL.FillSurfaceRect(s, spot, 0xFF00FF);
		SDL.SetSurfaceColorKey(s, true, 0xFF00FF);
		to.x = to.y = 2;
		check("blit with color key", SDL.BlitSurface(s, null, d, to) && pixel(d, 2, 2) == 0 && pixel(d, 3, 2) == 0x112233 && pixel(d, 6, 6) == 0);
		final io = SDL.IOFromDynamicMem();
		SDL.SaveBMP_IO(d, io, false);
		SDL.SeekIO(io, 0, IOWhence.SET);
		final again = SDL.LoadBMP_IO(io, true);
		check("bmp", again != null && again.w == 8 && pixel(again, 5, 5) == 0x112233);
		for (x in [s, d, again]) SDL.DestroySurface(x);
	}

	static function renderer() {
		final target = SDL.CreateSurface(16, 16, PixelFormat.RGBA32);
		final r = SDL.CreateSoftwareRenderer(target);
		check("software renderer", r != null && SDL.GetRendererName(r) == "software");
		SDL.SetRenderDrawColor(r, 0, 0, 255, 255);
		SDL.RenderClear(r);
		SDL.SetRenderDrawColor(r, 255, 0, 0, 255);
		SDL.RenderFillRect(r, rect(2, 2, 4, 4));
		final line = new FPoint(2);
		line.at(0).y = line.at(1).y = 15; line.at(1).x = 15;
		SDL.RenderLines(r, line, 2);
		final triangle = new Vertex(3);
		for (i in 0...3) { triangle.at(i).color.g = 1; triangle.at(i).color.a = 1; }
		triangle.at(0).position.x = 8;
		triangle.at(1).position.x = 16;
		triangle.at(2).position.x = 16; triangle.at(2).position.y = 8;
		check("geometry", SDL.RenderGeometry(r, null, triangle, 3, Int32Ref.of([0, 1, 2]), 3));
		SDL.RenderPresent(r);
		final shot = SDL.RenderReadPixels(r, null);
		check("drawn pixels", pixel(shot, 3, 3) == 0xFF0000 && pixel(shot, 7, 7) == 0x0000FF && pixel(shot, 8, 15) == 0xFF0000 && pixel(shot, 14, 2) == 0x00FF00);
		SDL.DestroySurface(shot);
		final image = SDL.CreateSurface(2, 2, PixelFormat.RGBA32);
		SDL.FillSurfaceRect(image, null, SDL.MapSurfaceRGBA(image, 9, 8, 7, 255));
		final texture = SDL.CreateTextureFromSurface(r, image);
		check("texture", texture.w == 2 && SDL.RenderTexture(r, texture, null, rect(10, 10, 2, 2)));
		SDL.RenderPresent(r);
		check("drawn texture", pixel(target, 11, 11) == 0x090807);
		SDL.DestroyTexture(texture);
		SDL.DestroySurface(image);
		SDL.DestroyRenderer(r);
		SDL.DestroySurface(target);
	}

	static function properties() {
		final a = SDL.CreateProperties(), b = SDL.CreateProperties();
		final big = Int64.make(0x7FFFFFFF, 0xFFFFFFFF);
		SDL.SetNumberProperty(a, "n", big);
		SDL.SetFloatProperty(a, "f", 1.25);
		SDL.SetBooleanProperty(a, "b", true);
		SDL.SetStringProperty(a, "ş", "ğ");
		check("copied properties", SDL.CopyProperties(a, b) && SDL.GetNumberProperty(b, "n", 0) == big && SDL.GetFloatProperty(b, "f", 0) == 1.25
			&& SDL.GetBooleanProperty(b, "b", false) && SDL.GetStringProperty(b, "ş", null) == "ğ");
		check("property types", SDL.GetPropertyType(b, "n") == PropertyType.NUMBER && SDL.GetPropertyType(b, "none") == PropertyType.INVALID);
		check("property defaults", SDL.GetNumberProperty(b, "none", -3) == -3 && SDL.GetStringProperty(b, "none", null) == null);
		SDL.DestroyProperties(a);
		SDL.DestroyProperties(b);
	}

	static function streams() {
		final memory = Bytes.alloc(32), io = SDL.IOFromMem(memory, 32);
		SDL.WriteU16LE(io, 0xABCD);
		SDL.WriteS64BE(io, Int64.make(-2, 5));
		SDL.WriteS8(io, -7);
		check("written bytes", memory.get(0) == 0xCD && memory.get(9) == 5 && memory.get(2) == 0xFF);
		SDL.SeekIO(io, 0, IOWhence.SET);
		final u16 = new UInt16Ref(), s64 = new Int64Ref(), s8 = new Int8Ref();
		check("read back", SDL.ReadU16LE(io, u16) && u16.value == 0xABCD && SDL.ReadS64BE(io, s64) && s64.value == Int64.make(-2, 5) && SDL.ReadS8(io, s8) && s8.value == -7);
		SDL.SeekIO(io, 0, IOWhence.END);
		check("end of stream", SDL.ReadIO(io, new Mem(4), 4) == 0 && SDL.GetIOStatus(io) == IOStatus.EOF && !SDL.ReadS8(io, s8));
		SDL.CloseIO(io);
	}

	static function time() {
		final date = new DateTime(), ticks = new Int64Ref();
		check("epoch", SDL.TimeToDateTime(0, date, false) && date.year == 1970 && date.month == 1 && date.hour == 0);
		date.year = 2024; date.month = 2; date.day = 29;
		check("date to time", SDL.DateTimeToTime(date, ticks) && ticks.value / Int64.ofInt(1000000000) == Int64.ofInt(1709164800));
		check("weekday", SDL.GetDayOfWeek(2024, 2, 29) == 4 && SDL.GetDayOfWeek(2024, 13, 1) == -1);
	}

	static function keyboard() {
		check("key names", SDL.GetKeyName(Keycode.SPACE) == "Space" && SDL.GetKeyFromName("a") == Keycode.A && SDL.GetScancodeFromName("Escape") == Scancode.ESCAPE);
		check("unknown key", SDL.GetScancodeFromName("no such key") == Scancode.UNKNOWN && SDL.GetError() != "");
		final count = new Int32Ref(), keys = SDL.GetKeyboardState(count);
		check("keyboard state", count.value == Scancode.COUNT && !keys.get(Scancode.F12));
		check("mod state", { SDL.SetModState(Keymod.LSHIFT | Keymod.CAPS); final m = SDL.GetModState(); SDL.SetModState(Keymod.NONE); m.has(Keymod.LSHIFT) && !m.has(Keymod.LCTRL); });
	}

	static function video() {
		final count = new Int32Ref();
		final displays = SDL.GetDisplays(count);
		check("displays", count.value > 0 && displays.get(count.value) == 0);
		final id = displays.get(0);
		SDL.free(displays);
		final mode = SDL.GetCurrentDisplayMode(id);
		check("display mode", mode != null && mode.w > 0 && mode.displayID == id);
		final modes = SDL.GetFullscreenDisplayModes(id, count);
		var ok = modes != null;
		for (i in 0...count.value) ok = ok && Mem.wrap(new DisplayMode(0), modes.get(i)).w > 0;
		check("array of structs", ok);
		SDL.free(modes);
		#if !android
		final a = SDL.CreateWindow("a", 100, 100, WindowFlags.HIDDEN), b = SDL.CreateWindow("b", 100, 100, WindowFlags.HIDDEN);
		final windows = SDL.GetWindows(count);
		check("array of handles", count.value == 2 && [windows.get(0), windows.get(1)].contains(a.ptr));
		SDL.free(windows);
		final props = SDL.GetWindowProperties(a);
		SDL.SetPointerProperty(props, "other", b.ptr);
		check("handle in a property", new Window(SDL.GetPointerProperty(props, "other", null).ptr) == b);
		SDL.DestroyWindow(b);
		SDL.DestroyWindow(a);
		#end
		check("destroyed display", SDL.GetDisplayName(9999) == null && SDL.GetError() != "");
	}

	static function sound() {
		final from = new AudioSpec(), to = new AudioSpec();
		from.format = AudioFormat.S16LE; from.channels = 1; from.freq = 8000;
		to.format = AudioFormat.F32LE; to.channels = 2; to.freq = 8000;
		final data = Int16Ref.of([16384, -32768]), out = new PtrRef(), size = new Int32Ref();
		check("convert samples", SDL.ConvertAudioSamples(from, data.as(new UInt8Ref(0)), 4, to, out, size) && size.value == 16);
		final floats = Mem.wrap(new FloatRef(0), out.value);
		check("converted samples", floats.get(0) == 0.5 && floats.get(1) == 0.5 && floats.get(3) == -1);
		SDL.free(floats);
	}

	static function files() {
		final folder = SDL.GetPrefPath("hxsdl3", "tests");
		check("pref path", folder != null && folder.length > 0);
		final path = folder + "ğ dosya.txt", text = Bytes.ofString("içerik");
		check("save file", SDL.SaveFile(path, text, text.length));
		final info = new PathInfo(), size = new SizeRef();
		check("path info", SDL.GetPathInfo(path, info) && info.type == PathType.FILE && info.size == text.length);
		final loaded = SDL.LoadFile(path, size);
		check("load file", loaded.asString() == "içerik" && size.value == text.length);
		SDL.free(loaded);
		// Without CASEINSENSITIVE: SDL 3.4.22 then finds nothing in a folder whose name gets longer in lower case, such as "İ".
		final count = new Int32Ref(), found = SDL.GlobDirectory(folder, "*.txt", 0, count);
		check("glob", count.value == 1 && found.strings()[0] == "ğ dosya.txt");
		SDL.free(found);
		check("remove", SDL.RemovePath(path) && !SDL.GetPathInfo(path, null));
		check("missing file", SDL.LoadFile(path, size) == null && SDL.GetError() != "");
	}

	static function system() {
		check("metadata", SDL.SetAppMetadata("oyun", "1.0", "org.example") && SDL.GetAppMetadataProperty(SDL.PROP_APP_METADATA_NAME_STRING) == "oyun");
		check("memory", SDL.GetSystemRAM() > 100 && SDL.GetNumLogicalCPUCores() > 0);
		final count = new Int32Ref(), locales = SDL.GetPreferredLocales(count);
		check("locales", count.value == 0 || Mem.wrap(new Locale(0), locales.get(0)).language.length >= 2);
		SDL.free(locales);
		#if !android
		final windows = SDL.GetPlatform() == "Windows";
		final process = SDL.CreateProcess(PtrRef.ofStrings(windows ? ["cmd", "/c", "echo merhaba"] : ["echo", "merhaba"]), true);
		final size = new SizeRef(), code = Int32Ref.of([-1]);
		final output = SDL.ReadProcess(process, size, code);
		check("process output", output != null && StringTools.trim(output.asString()) == "merhaba" && code.value == 0);
		SDL.free(output);
		SDL.DestroyProcess(process);
		#end
	}

	/** `null` for everything: an error or nothing, never a crash. **/
	static function nothing() {
		final none:Window = null, gpu:GPUDevice = null;
		check("null window", !SDL.SetWindowTitle(none, "x") && SDL.GetWindowTitle(none) == "" && SDL.GetWindowSurface(none) == null);
		check("null struct", SDL.DuplicateSurface(null) == null && !SDL.LockSurface(null) && !SDL.GetRectUnionFloat(null, null, null));
		check("null handle results", SDL.OpenGamepad(0) == null && SDL.OpenJoystick(0) == null && SDL.CreateRenderer(none, null) == null);
		check("null closures", SDL.AddTimer(1, null) == 0 && !SDL.EnumerateProperties(0, null));
		SDL.DestroyWindow(none);
		SDL.DestroySurface(null);
		SDL.free(null);
		SDL.DestroyGPUDevice(gpu);
		SDL.CloseIO(null);
	}
}
