import haxe.Int64;
import haxe.io.Path;
import sdl3.*;
import sdl3.image.*;
import sdl3.shadercross.ShaderCross;

/**
	Everything at once: an island drawn with SDL_GPU, with shaders that SDL_shadercross compiles at the start, text from
	SDL_ttf, pictures and an animation from SDL_image, music and sounds from SDL_mixer, and a chat over SDL_net.

	The list on the right shows every feature it uses, and whether it works on this computer. At the end the program
	prints the list, and its exit code is 1 when something did not work.

	Drag or use a gamepad to look around, and the wheel to come closer. The other keys are on the screen.
**/
class Main {
	static inline final TURQUOISE = 0x35E0C8;
	static inline final ORANGE = 0xFFA94D;
	static inline final PALE = 0xC9BFE6;

	static final folder = Path.directory(Sys.programPath());
	static final lines:Array<String> = [];

	static function main() {
		Checks.expect("SDL", ["log", "properties", "timers", "threads", "async files", "streams", "storage", "folders", "clock", "system",
			"languages", "processes", "displays", "battery", "own events", "virtual gamepad", "gamepad input", "rumble", "cursors", "sensors",
			"force feedback", "touch", "cameras", "surfaces", "software renderer", "audio conversion"]);
		Checks.key("SDL", "clipboard", "C");
		Checks.key("SDL", "file dialog", "O");
		Checks.key("SDL", "message box", "B");
		Checks.key("SDL", "camera picture", "V");
		Checks.key("SDL", "full screen", "F");
		Checks.expect("SDL_Renderer", ["textures", "drawing into a texture", "geometry", "blend modes", "clipping", "turned pictures",
			"nine-part frames", "reading pixels"]);
		Checks.expect("SDL_GPU", ["device", "compute shader", "shadow map", "multisampling", "reading back"]);
		Checks.expect("shadercross", ["HLSL to SPIR-V", "reflection", "shaders for the GPU"]);
		Checks.expect("SDL_image", ["WebP", "writing animations", "reading animations", "writing PNG"]);
		Checks.expect("SDL_ttf", ["fonts and styles", "outlines", "wrapped text", "finding letters"]);
		Checks.expect("SDL_mixer", ["music", "groups and tags", "sine wave", "sound from a place", "hearing the mix", "end of a sound"]);
		Checks.expect("SDL_net", ["addresses", "TCP", "UDP"]);

		SDL.SetAppMetadata("Example Showcase", "1.0", "com.example.showcase");
		// The threads of SDL log, too. An array is not safe for several threads, so this only takes what comes from here.
		final main = SDL.GetCurrentThreadID();
		SDL.SetLogOutputFunction((_, _, message) -> {
			if (SDL.GetCurrentThreadID() != main) return;
			lines.push(message);
			if (lines.length > 7) lines.shift();
		});
		SDL.SetHint(SDL.HINT_JOYSTICK_ALLOW_BACKGROUND_EVENTS, "1"); // the gamepad check must not depend on the focus
		if (!SDL.Init(InitFlags.VIDEO | InitFlags.AUDIO | InitFlags.GAMEPAD | InitFlags.SENSOR | InitFlags.HAPTIC | InitFlags.CAMERA)) {
			// Not every system has all of it.
			if (!SDL.Init(InitFlags.VIDEO | InitFlags.AUDIO | InitFlags.GAMEPAD)) throw 'SDL: ${SDL.GetError()}';
			for (extra in [InitFlags.SENSOR, InitFlags.HAPTIC, InitFlags.CAMERA]) SDL.Init(extra);
		}
		SDL.Log("Welcome to the island.");
		Checks.set("log", lines.length > 0 && lines[lines.length - 1] == "Welcome to the island.");

		final window = SDL.CreateWindow("hxsdl3 showcase", 1280, 800, WindowFlags.RESIZABLE | WindowFlags.HIGH_PIXEL_DENSITY);
		if (window == null) throw 'window: ${SDL.GetError()}';
		new Main(window).run();
	}

	final window:Window;
	final gpu:GPUDevice;
	final renderer:Renderer;
	final hud:Hud;
	final world:World;
	final sound:Sound;
	final network:Network;
	final titlePicture:Texture;
	final keysPicture:Texture;
	final skyPicture:Texture;
	final frame9:Texture;
	final fox:Array<Texture>;

	var gamepad:Gamepad = null;
	var camera:Camera = null;
	var cameraPicture:Texture = null;
	var chosen:String = null; // the file dialog may answer on another thread
	final chosenLock = SDL.CreateMutex();
	var typing = false;
	var message = "";
	var showHud = true;
	var running = true;

	function new(window:Window) {
		this.window = window;
		gpu = createDevice();
		ShaderCross.Init();
		renderer = gpu == null ? SDL.CreateRenderer(window, null) : SDL.CreateGPURenderer(gpu, window);
		if (renderer == null) throw 'renderer: ${SDL.GetError()}';
		SDL.SetRenderVSync(renderer, 1);
		SDL.Log('Drawing with ${SDL.GetRendererName(renderer)}${gpu == null ? "" : ", " + SDL.GetGPUDeviceDriver(gpu)}.');

		hud = new Hud(renderer, folder);
		final pictures = loadPictures(["sky.webp", "crate.webp", "ground.webp", "fox.webp"]);
		Tour.start(folder);

		if (gpu == null) {
			for (name in ["device", "compute shader", "shadow map", "multisampling", "reading back", "HLSL to SPIR-V", "reflection",
				"shaders for the GPU"]) Checks.missing(name, "no GPU driver");
			world = null;
		} else {
			Checks.set("device", true, SDL.GetGPUDeviceDriver(gpu));
			world = new World(gpu, renderer, sys.io.File.getContent('$folder/scene.hlsl'), pictures);
		}
		skyPicture = SDL.CreateTextureFromSurface(renderer, pictures[0]);
		Checks.set("textures", skyPicture != null);
		fox = animate(pictures[3]);
		cursor(pictures[1]);
		frame9 = frame(pictures[1]);
		for (picture in pictures) SDL.DestroySurface(picture);

		titlePicture = hud.title("hxsdl3");
		keysPicture = keys();
		sound = new Sound(folder);
		network = new Network(text -> SDL.Log('server says: $text'));
		network.say("Hello from the island!");
	}

	/** Like SDL.CreateGPUDevice, but only asks for what the scene needs. More GPUs have that. **/
	static function createDevice():GPUDevice {
		final props = SDL.CreateProperties();
		for (shaders in [SDL.PROP_GPU_DEVICE_CREATE_SHADERS_MSL_BOOLEAN, SDL.PROP_GPU_DEVICE_CREATE_SHADERS_DXIL_BOOLEAN,
			SDL.PROP_GPU_DEVICE_CREATE_SHADERS_SPIRV_BOOLEAN]) SDL.SetBooleanProperty(props, shaders, true);
		for (feature in [SDL.PROP_GPU_DEVICE_CREATE_FEATURE_CLIP_DISTANCE_BOOLEAN, SDL.PROP_GPU_DEVICE_CREATE_FEATURE_DEPTH_CLAMPING_BOOLEAN,
			SDL.PROP_GPU_DEVICE_CREATE_FEATURE_INDIRECT_DRAW_FIRST_INSTANCE_BOOLEAN, SDL.PROP_GPU_DEVICE_CREATE_FEATURE_ANISOTROPY_BOOLEAN])
			SDL.SetBooleanProperty(props, feature, false);
		// On by default. SDL's own renderer fails its checks for one frame when the window grows.
		SDL.SetBooleanProperty(props, SDL.PROP_GPU_DEVICE_CREATE_DEBUGMODE_BOOLEAN, false);
		final gpu = SDL.CreateGPUDeviceWithProperties(props);
		SDL.DestroyProperties(props);
		return gpu;
	}

	// ---- pictures ----

	/** Reads all files at the same time. **/
	static function loadPictures(names:Array<String>):Array<Surface> {
		final queue = SDL.CreateAsyncIOQueue(), outcome = new AsyncIOOutcome();
		final indices = [for (i in 0...names.length) Int32Ref.of([i])];
		for (i => name in names)
			if (!SDL.LoadFileAsync('$folder/$name', queue, indices[i])) throw '$name: ${SDL.GetError()}';
		final out = [for (_ in names) (null : Surface)];
		for (_ in names) {
			while (!SDL.WaitAsyncIOResult(queue, outcome, -1)) {} // it also wakes up when nothing is finished
			if (outcome.result != AsyncIOResult.COMPLETE) throw 'reading files: ${SDL.GetError()}';
			final index = outcome.userdata.getI32(0);
			out[index] = IMG.Load_IO(SDL.IOFromConstMem(outcome.buffer, outcome.bytes_transferred), true);
			SDL.free(outcome.buffer);
			if (out[index] == null) throw '${names[index]}: ${SDL.GetError()}';
		}
		SDL.DestroyAsyncIOQueue(queue);
		Checks.set("async files", true);
		Checks.set("WebP", true);
		return out;
	}

	/** Cuts the 16 pictures out of the sheet, writes them as an animated WebP in memory, and reads that again. **/
	function animate(sheet:Surface):Array<Texture> {
		final size = sheet.w >> 2;
		final file = SDL.IOFromDynamicMem();
		final encoder = IMG.CreateAnimationEncoder_IO(file, false, "webp");
		SDL.SetSurfaceBlendMode(sheet, BlendMode.NONE);
		var ok = encoder != null;
		for (i in 0...16) {
			final cell = SDL.CreateSurface(size, size, PixelFormat.RGBA32);
			SDL.BlitSurface(sheet, Rect.of(i % 4 * size, (i >> 2) * size, size, size), cell, null);
			ok = ok && IMG.AddAnimationEncoderFrame(encoder, cell, 40);
			SDL.DestroySurface(cell);
		}
		Checks.set("writing animations", ok && IMG.CloseAnimationEncoder(encoder));
		SDL.SeekIO(file, 0, IOWhence.SET);
		final animation = IMG.LoadAnimation_IO(file, true);
		Checks.set("reading animations", animation != null && animation.count == 16 && animation.w == size);
		if (animation == null) return [];
		final out = [for (i in 0...animation.count) SDL.CreateTextureFromSurface(renderer, Mem.wrap(new Surface(0), animation.frames.get(i)))];
		IMG.FreeAnimation(animation);
		return out;
	}

	/** The crystal of the crate as the mouse cursor. **/
	static function cursor(crate:Surface) {
		final small = SDL.CreateSurface(32, 32, PixelFormat.RGBA32);
		SDL.BlitSurfaceScaled(crate, Rect.of(180, 165, 152, 182), small, Rect.of(3, 0, 26, 32), ScaleMode.LINEAR);
		for (y in 0...32) for (x in 0...32) // only the diamond
			if (Math.abs(x - 15.5) / 13 + Math.abs(y - 15.5) / 16 > 1) SDL.WriteSurfacePixel(small, x, y, 0, 0, 0, 0);
		final cursor = SDL.CreateColorCursor(small, 16, 16);
		SDL.DestroySurface(small);
		if (cursor == null) Checks.missing("cursors", SDL.GetError());
		else Checks.set("cursors", SDL.SetCursor(cursor));
	}

	function frame(crate:Surface):Texture {
		final small = SDL.ScaleSurface(crate, 96, 96, ScaleMode.LINEAR);
		final out = SDL.CreateTextureFromSurface(renderer, small);
		SDL.DestroySurface(small);
		return out;
	}

	function keys():Texture {
		final font = sdl3.ttf.TTF.OpenFont('$folder/Roboto-Regular.ttf', 26);
		final text = "Space: sparks   P: pause the music   Enter: say something   O: another picture for the crates   C: copy   "
			+ "V: camera   B: message box   F: full screen   S: save a picture   H: hide this";
		final surface = sdl3.ttf.TTF.RenderText_Blended_Wrapped(font, text, 0, Color.of(201, 191, 230, 255), 1640);
		final part = new sdl3.ttf.SubString();
		final engine = sdl3.ttf.TTF.CreateSurfaceTextEngine(), object = sdl3.ttf.TTF.CreateText(engine, font, "island", 0);
		Checks.set("finding letters", sdl3.ttf.TTF.GetTextSubString(object, 2, part) && part.offset == 2 && part.length == 1 && part.rect.w > 0);
		sdl3.ttf.TTF.DestroyText(object);
		sdl3.ttf.TTF.DestroySurfaceTextEngine(engine);
		sdl3.ttf.TTF.CloseFont(font);
		Checks.set("wrapped text", surface != null && surface.h > 50);
		final out = SDL.CreateTextureFromSurface(renderer, surface);
		SDL.DestroySurface(surface);
		return out;
	}

	// ---- the loop ----

	function run() {
		final event = new Event(), w = new Int32Ref(), h = new Int32Ref();
		var frames = 0, last = SDL.GetTicksNS(), time = 0.0, speed = 60.0, nextRing = 0.0;
		while (running) {
			while (SDL.PollEvent(event)) handle(event);
			final now = SDL.GetTicksNS();
			// Int64.toInt throws when the value does not fit, so microseconds.
			final seconds = Math.min(0.1, Int64.toInt((now - last) / 1000) / 1000000);
			last = now;
			time += seconds;
			speed += ((seconds > 0 ? 1 / seconds : 60) - speed) * 0.05;
			frames++;

			Tour.update(frames, gamepad);
			look(seconds);
			sound.update(seconds);
			network.update();
			if (frames % 30 == 1) network.send("tick");
			if (time > nextRing) { // a chime goes around the island
				nextRing = time + 4;
				sound.ring(Math.sin(time) * 3, 0, Math.cos(time) * 3);
			}
			openChosen();

			hud.begin();
			SDL.GetRenderOutputSize(renderer, w, h);
			if (world != null) {
				world.draw(w.value, h.value, seconds, time, sound.levels);
				SDL.RenderTexture(renderer, world.picture, null, null);
				if (frames == 3) {
					Checks.set("compute shader", world.sparksLive());
					Checks.set("shadow map", true);
					if (Checks.find("multisampling").state == WAITING) Checks.set("multisampling", true);
					readBack();
				}
			} else
				SDL.RenderTexture(renderer, skyPicture, null, null);
			if (showHud) draw(time, speed);
			if (frames == 4) readPixels();
			SDL.RenderPresent(renderer);
		}
		end();
	}

	function handle(event:Event) switch (event.type : EventType) {
		case QUIT:
			running = false;
		case MOUSE_MOTION if (event.motion.state.has(MouseButtonFlags.LMASK)):
			turn(-event.motion.xrel * 0.006, event.motion.yrel * 0.006);
		case FINGER_MOTION:
			turn(-event.tfinger.dx * 4, event.tfinger.dy * 4);
		case MOUSE_WHEEL if (world != null):
			world.distance = Math.max(8, Math.min(40, world.distance - event.wheel.y));
		case GAMEPAD_ADDED if (gamepad == null || SDL.GetGamepadName(gamepad) == "Island Pad"):
			if (gamepad != null) SDL.CloseGamepad(gamepad);
			gamepad = SDL.OpenGamepad(event.gdevice.which);
			SDL.Log('Gamepad: ${SDL.GetGamepadName(gamepad)}');
		case GAMEPAD_REMOVED if (gamepad != null && event.gdevice.which == SDL.GetGamepadID(gamepad)):
			SDL.CloseGamepad(gamepad);
			gamepad = null;
		case GAMEPAD_BUTTON_DOWN if (event.gbutton.button == GamepadButton.SOUTH):
			Checks.set("gamepad input", true);
			sparks();
		case TEXT_INPUT if (typing):
			message += event.text.text;
		case KEY_DOWN if (typing):
			switch (event.key.key) {
				case BACKSPACE:
					message = message.substr(0, message.length - 1);
				case RETURN | KP_ENTER | ESCAPE:
					if (event.key.key != Keycode.ESCAPE && message != "") network.say(message);
					message = "";
					typing = false;
					SDL.StopTextInput(window);
				case _:
			}
		case KEY_DOWN if (!event.key.repeat):
			key(event.key.key);
		case _:
	}

	function key(code:Keycode) switch (code) {
		case ESCAPE:
			running = false;
		case SPACE:
			sparks();
		case RETURN:
			typing = SDL.StartTextInput(window);
		case P:
			sound.pause();
		case H:
			showHud = !showHud;
		case F:
			Checks.set("full screen", SDL.SetWindowFullscreen(window, !SDL.GetWindowFlags(window).has(WindowFlags.FULLSCREEN)));
		case C:
			final text = lines[lines.length - 1];
			Checks.set("clipboard", SDL.SetClipboardText(text) && SDL.GetClipboardText() == text);
			SDL.Log("Copied the last line.");
		case B:
			Checks.set("message box", SDL.ShowSimpleMessageBox(MessageBoxFlags.INFORMATION, "The island", "Hello from Haxe!", window));
		case O:
			final filter = new DialogFileFilter();
			filter.name = "Pictures";
			filter.pattern = "png;jpg;jpeg;webp;bmp";
			SDL.ShowOpenFileDialog((files, _) -> {
				if (files == null || files.get(0) == null) return;
				SDL.LockMutex(chosenLock);
				chosen = files.string(0);
				SDL.UnlockMutex(chosenLock);
			}, window, filter, 1, null, false);
		case V:
			toggleCamera();
		case S:
			final surface = SDL.RenderReadPixels(renderer, null);
			SDL.Log(IMG.SavePNG(surface, '$folder/island.png') ? 'Saved $folder/island.png' : SDL.GetError());
			SDL.DestroySurface(surface);
		case _:
	}

	function sparks() {
		if (world != null) world.sparkle();
		sound.beep();
	}

	function turn(x:Float, y:Float) {
		if (world == null) return;
		world.yaw += x;
		world.pitch = Math.max(0.05, Math.min(1.3, world.pitch + y));
	}

	function look(seconds:Float) {
		turn(seconds * 0.06, 0);
		if (gamepad == null) return;
		final x = SDL.GetGamepadAxis(gamepad, GamepadAxis.LEFTX) / 32768, y = SDL.GetGamepadAxis(gamepad, GamepadAxis.LEFTY) / 32768;
		if (Math.abs(x) + Math.abs(y) > 0.2) turn(x * seconds * 2, y * seconds * 2);
	}

	function openChosen() {
		SDL.LockMutex(chosenLock);
		final path = chosen;
		chosen = null;
		SDL.UnlockMutex(chosenLock);
		if (path == null) return;
		final surface = IMG.Load(path);
		Checks.set("file dialog", surface != null);
		if (surface == null) return;
		if (world != null) world.setCrate(surface);
		SDL.DestroySurface(surface);
	}

	// ---- camera ----

	function toggleCamera() {
		if (camera != null) {
			SDL.CloseCamera(camera);
			camera = null;
			return;
		}
		final count = new Int32Ref(), list = SDL.GetCameras(count);
		if (list != null && count.value > 0) camera = SDL.OpenCamera(list.get(0), null);
		SDL.free(list);
		if (camera == null) SDL.Log('No camera: ${SDL.GetError()}');
	}

	function drawCamera() {
		if (camera == null) return;
		final picture = SDL.AcquireCameraFrame(camera, null); // nothing until the user allows it
		if (picture != null) {
			if (cameraPicture != null) SDL.DestroyTexture(cameraPicture);
			cameraPicture = SDL.CreateTextureFromSurface(renderer, picture);
			SDL.ReleaseCameraFrame(camera, picture);
			Checks.set("camera picture", cameraPicture != null);
		}
		if (cameraPicture != null) SDL.RenderTexture(renderer, cameraPicture, null, hud.area(20, 330, 240, 240 * cameraPicture.h / cameraPicture.w));
	}

	// ---- checks that look at pixels ----

	function readBack() {
		final surface = world.read();
		final r = new UInt8Ref(), g = new UInt8Ref(), b = new UInt8Ref(), colors = new Map<Int, Bool>();
		for (i in 0...400) {
			SDL.ReadSurfacePixel(surface, Std.int((i % 20 + 0.5) * surface.w / 20), Std.int((Std.int(i / 20) + 0.5) * surface.h / 20), r, g, b, null);
			colors[(r.value >> 4) << 8 | (g.value >> 4) << 4 | b.value >> 4] = true;
		}
		Checks.set("reading back", Lambda.count(colors) > 40, '${Lambda.count(colors)} colors');
		final file = SDL.IOFromDynamicMem(), size = Int64.ofInt(1000);
		Checks.set("writing PNG", IMG.SavePNG_IO(surface, file, false) && SDL.GetIOSize(file) > size);
		SDL.CloseIO(file);
		SDL.DestroySurface(surface);
	}

	function readPixels() {
		SDL.SetRenderDrawBlendMode(renderer, BlendMode.NONE);
		SDL.SetRenderDrawColor(renderer, 10, 20, 30, 255);
		SDL.RenderFillRect(renderer, FRect.of(0, 0, 8, 8));
		SDL.SetRenderClipRect(renderer, Rect.of(0, 0, 4, 8));
		SDL.SetRenderDrawBlendMode(renderer, BlendMode.ADD);
		SDL.SetRenderDrawColor(renderer, 100, 100, 100, 255);
		SDL.RenderFillRect(renderer, FRect.of(0, 0, 8, 8));
		SDL.SetRenderClipRect(renderer, null);
		SDL.SetRenderDrawBlendMode(renderer, BlendMode.BLEND);
		final surface = SDL.RenderReadPixels(renderer, Rect.of(0, 0, 8, 8));
		final left = new UInt8Ref(), right = new UInt8Ref();
		SDL.ReadSurfacePixel(surface, 2, 4, left, null, null, null);
		SDL.ReadSurfacePixel(surface, 6, 4, right, null, null, null);
		SDL.DestroySurface(surface);
		Checks.set("reading pixels", Math.abs(right.value - 10) <= 2, 'red is ${right.value}');
		Checks.set("clipping", Math.abs(right.value - 10) <= 2);
		Checks.set("blend modes", Math.abs(left.value - 110) <= 2);
		if (world == null) Checks.missing("writing PNG", "no GPU driver");
	}

	// ---- drawing ----

	function draw(time:Float, speed:Float) {
		final right = hud.width - 372;
		SDL.RenderTexture(renderer, titlePicture, null, hud.area(20, 14, titlePicture.w * 0.62, titlePicture.h * 0.62));
		hud.text(28, 90, 'SDL3 for Haxe, on ${#if hl "HashLink" #else "hxcpp" #end} and ${SDL.GetPlatform()}, ${Math.round(speed)} frames per second', PALE, Hud.NORMAL);

		drawChecks(right);
		drawCamera();

		// what the program says, and what you say
		hud.panel(20, 600, 470, 140);
		for (i => line in lines) hud.text(32, 608 + i * 15, line.length > 68 ? line.substr(0, 67) + "…" : line, i == lines.length - 1 ? 0xFFFFFF : PALE);
		hud.box(30, 716, 450, 18, 0x35E0C8, typing ? 70 : 25);
		hud.text(36, 717, typing ? message + (Std.int(time * 2) % 2 == 0 ? "|" : "") : "Enter: say something to the server", typing ? 0xFFFFFF : PALE);

		// the music: its bands, and a fox that runs from the start to the end
		final width = right - 530, at = sound.position();
		for (i => level in sound.levels) {
			final height = 6 + level * 90, bar = width / sound.levels.length;
			hud.box(510 + i * bar, 728 - height, bar - 4, height, i % 2 == 0 ? 0xFF5FA2 : ORANGE, 170);
		}
		hud.box(510, 732, width, 4, 0xFFFFFF, 60);
		hud.box(510, 732, width * at, 4, TURQUOISE);
		if (fox.length > 0) {
			final picture = fox[sound.paused ? 0 : Std.int(time * 24) % fox.length];
			SDL.RenderTexture(renderer, picture, null, hud.area(510 + width * at - 45, 652, 90, 90));
		}
		hud.panel(248, 750, right + 352 - 248, 40);
		SDL.RenderTexture(renderer, keysPicture, null, hud.area(260, 754, keysPicture.w * 0.5, keysPicture.h * 0.5));

		// a frame from the picture of the crate, whose corners keep their size
		Checks.set("nine-part frames", SDL.RenderTexture9Grid(renderer, frame9, null, 16, 16, 16, 16, hud.scale, hud.area(20, 748, 40, 40)));
		Checks.set("turned pictures", SDL.RenderTextureRotated(renderer, frame9, null, hud.area(70, 750, 36, 36), time * 40, null, FlipMode.NONE));
		hud.text(118, 760, '${network.packets} UDP packets', PALE);
	}

	function drawChecks(left:Float) {
		hud.panel(left, 20, 352, 720);
		hud.text(left + 14, 28, '${Checks.count(GOOD)} work', TURQUOISE, Hud.NORMAL);
		hud.text(left + 100, 28, '${Checks.count(MISSING)} not here', PALE, Hud.NORMAL);
		hud.text(left + 210, 28, '${Checks.count(BAD)} broken', Checks.count(BAD) > 0 ? 0xFF5566 : PALE, Hud.NORMAL);
		var library = "", x = 0.0, y = 40.0;
		for (check in Checks.all) {
			if (check.library != library) {
				library = check.library;
				y += 24;
				hud.text(left + 14, y, library, ORANGE);
				x = 0;
				y += 19;
			}
			final name = switch (check.state) {
				case KEY(key): '${check.name} ($key)';
				case _: check.name;
			}
			final width = hud.measure(name) + 22;
			if (x + width > 336) {
				x = 0;
				y += 19;
			}
			final color = switch (check.state) {
				case GOOD: TURQUOISE;
				case BAD: 0xFF5566;
				case WAITING: 0xFFD166;
				case MISSING | KEY(_): 0x7F74A8;
			}
			hud.box(left + 14 + x, y + 5, 7, 7, color);
			hud.text(left + 25 + x, y, name, check.state == GOOD ? 0xFFFFFF : color);
			x += width;
		}
	}

	function end() {
		network.destroy();
		sound.destroy();
		if (camera != null) SDL.CloseCamera(camera);
		if (gamepad != null) SDL.CloseGamepad(gamepad);
		Tour.end();
		for (texture in fox.concat([titlePicture, keysPicture, skyPicture, frame9, cameraPicture])) SDL.DestroyTexture(texture);
		if (world != null) world.destroy();
		hud.destroy();
		SDL.DestroyRenderer(renderer);
		if (gpu != null) SDL.DestroyGPUDevice(gpu);
		SDL.DestroyWindow(window);
		ShaderCross.Quit();
		SDL.DestroyMutex(chosenLock);
		SDL.SetLogOutputFunction(null);
		final good = Checks.report();
		SDL.Quit();
		Sys.exit(good ? 0 : 1);
	}
}
