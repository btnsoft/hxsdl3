#if macro
import haxe.macro.Compiler;
import haxe.macro.Context;
import haxe.macro.Expr;
#else
import haxe.Int64;
import sdl3.*;
#end

/**
	Runs an example without showing or playing anything, and saves a picture of its window.

	Compiled into an example with `--macro Shot.install()`, see check.py. Functions of the SDL class that have a
	version here are replaced by it; the original is still there with `_` in front of its name.

	HXSDL3_SHOT is the .bmp file to write, HXSDL3_SHOT_MS when to take it, and HXSDL3_SHOT_INPUT names the input
	that is faked meanwhile.
**/
class Shot {
	#if macro
	static function install()
		Compiler.addGlobalMetadata("sdl3.SDL", "@:build(Shot.build())", false);

	static function build():Array<Field> {
		final source = sys.io.File.getContent(Context.resolvePath("Shot.hx"));
		final fields = Context.getBuildFields();
		for (field in fields.copy()) switch (field.kind) {
			case FFun(fn) if (source.indexOf('static function ${field.name}(') != -1):
				final name = field.name;
				final args = [for (arg in fn.args) macro $i{arg.name}];
				field.name = "_" + name;
				fields.push({
					name: name,
					access: field.access,
					pos: field.pos,
					kind: FFun({args: fn.args, ret: fn.ret, expr: macro return @:privateAccess Shot.$name($a{args})})
				});
			case _:
		}
		return fields;
	}
	#else
	static final path = Sys.getEnv("HXSDL3_SHOT");
	static final time = Std.parseInt(Sys.getEnv("HXSDL3_SHOT_MS") ?? "700");
	static final input = Sys.getEnv("HXSDL3_SHOT_INPUT");
	static var frame = 0;
	static var done = false;

	// ---- window and picture ----

	static function Init(flags:InitFlags):Bool {
		SDL.SetHint(SDL.HINT_JOYSTICK_ALLOW_BACKGROUND_EVENTS, "1");
		SDL.SetHint(SDL.HINT_MAC_BACKGROUND_APP, "1");
		final ok = SDL._Init(flags);
		if (ok && input == "pad")
			attachPad();
		return ok;
	}

	static function CreateWindow(title:String, w:Int, h:Int, flags:WindowFlags):Window
		return SDL._CreateWindow(title, w, h, flags | WindowFlags.HIDDEN);

	static function CreateWindowAndRenderer(title:String, w:Int, h:Int, flags:WindowFlags, window:PtrRef, renderer:PtrRef):Bool
		return SDL._CreateWindowAndRenderer(title, w, h, flags | WindowFlags.HIDDEN, window, renderer);

	static function SetWindowRelativeMouseMode(window:Window, enabled:Bool):Bool
		return true;

	static function RenderPresent(renderer:Renderer):Bool {
		frame++;
		if (due()) {
			SDL.SetRenderViewport(renderer, null); // reading pixels only covers the viewport
			save(SDL.RenderReadPixels(renderer, null));
		}
		final ok = SDL._RenderPresent(renderer);
		fakeInput(); // after the picture, because that is when a real window changes its size
		return ok;
	}

	static function UpdateWindowSurface(window:Window):Bool {
		if (!done)
			save(SDL.DuplicateSurface(SDL.GetWindowSurface(window)));
		return SDL._UpdateWindowSurface(window);
	}

	/** Slow computers draw few frames, so the picture of the showcase waits until its window had both sizes. **/
	static function due():Bool
		return !done && SDL.GetTicks() >= time && (input != "island" || frame > 60);

	static function save(surface:Surface) {
		if (surface == null || !SDL.SaveBMP(surface, path))
			throw 'shot: ${SDL.GetError()}';
		SDL.DestroySurface(surface);
		Sys.println('shot: $path after $frame frames');
		done = true;
		// The example ends by itself, so its cleanup code runs too.
		final quit = new Event();
		quit.type = EventType.QUIT;
		SDL.PushEvent(quit);
	}

	// ---- SDL_GPU: draw into a texture instead of the window ----

	static var target:GPUTexture = null;
	static var gpu:GPUDevice = null;
	static var format:GPUTextureFormat = GPUTextureFormat.INVALID;
	static inline final WIDTH = 640;
	static inline final HEIGHT = 480;

	static function ClaimWindowForGPUDevice(device:GPUDevice, window:Window):Bool {
		gpu = device;
		final ok = SDL._ClaimWindowForGPUDevice(device, window);
		final info = new GPUTextureCreateInfo();
		info.type = GPUTextureType._2D;
		info.format = format = SDL.GetGPUSwapchainTextureFormat(device, window);
		info.usage = GPUTextureUsageFlags.COLOR_TARGET;
		info.width = WIDTH;
		info.height = HEIGHT;
		info.layer_count_or_depth = 1;
		info.num_levels = 1;
		target = SDL.CreateGPUTexture(device, info);
		return ok;
	}

	static function ReleaseWindowFromGPUDevice(device:GPUDevice, window:Window):Void {
		SDL.ReleaseGPUTexture(device, target);
		SDL._ReleaseWindowFromGPUDevice(device, window);
	}

	static function WaitAndAcquireGPUSwapchainTexture(commands:GPUCommandBuffer, window:Window, texture:PtrRef, w:Int32Ref, h:Int32Ref):Bool {
		SDL.Delay(16);
		texture.value = target.ptr;
		if (w != null) w.value = WIDTH;
		if (h != null) h.value = HEIGHT;
		return true;
	}

	static function SubmitGPUCommandBuffer(commands:GPUCommandBuffer):Bool {
		if (target == null) // then a renderer shows the window
			return SDL._SubmitGPUCommandBuffer(commands);
		frame++;
		if (!due())
			return SDL._SubmitGPUCommandBuffer(commands);
		final info = new GPUTransferBufferCreateInfo();
		info.usage = GPUTransferBufferUsage.DOWNLOAD;
		info.size = WIDTH * HEIGHT * 4;
		final transfer = SDL.CreateGPUTransferBuffer(gpu, info);
		final from = new GPUTextureRegion();
		from.texture = target;
		from.w = WIDTH;
		from.h = HEIGHT;
		from.d = 1;
		final to = new GPUTextureTransferInfo();
		to.transfer_buffer = transfer;
		final pass = SDL.BeginGPUCopyPass(commands);
		SDL.DownloadFromGPUTexture(pass, from, to);
		SDL.EndGPUCopyPass(pass);
		final ok = SDL._SubmitGPUCommandBuffer(commands);
		SDL.WaitForGPUIdle(gpu);
		final pixels = SDL.MapGPUTransferBuffer(gpu, transfer, false);
		final view = SDL.CreateSurfaceFrom(WIDTH, HEIGHT, SDL.GetPixelFormatFromGPUTextureFormat(format), pixels, WIDTH * 4);
		save(view);
		SDL.UnmapGPUTransferBuffer(gpu, transfer);
		SDL.ReleaseGPUTransferBuffer(gpu, transfer);
		return ok;
	}

	// ---- input, through SDL's own queue; the real mouse, keyboard and clipboard are not touched ----

	static final steps:Map<String, Array<Event->Void>> = [
		// one step per frame
		"click-left" => [e -> mouse(e, EventType.MOUSE_BUTTON_DOWN, 150, 220)],
		"copy-paste" => [
			e -> mouse(e, EventType.MOUSE_BUTTON_DOWN, 500, 18),
			e -> mouse(e, EventType.MOUSE_BUTTON_UP, 500, 18),
			e -> mouse(e, EventType.MOUSE_BUTTON_DOWN, 320, 460),
			e -> mouse(e, EventType.MOUSE_BUTTON_UP, 320, 460)
		],
		"pen" => [
			for (i in 0...80) i % 2 == 0 ? e -> {
				e.type = EventType.PEN_AXIS;
				e.paxis.axis = PenAxis.PRESSURE;
				e.paxis.value = i / 80;
			} : e -> {
				e.type = EventType.PEN_MOTION;
				e.pmotion.x = 40 + i * 7;
				e.pmotion.y = 240 + Math.sin(i / 8) * 150;
			}
		],
		"players" => [
			e -> key(e, EventType.KEY_DOWN, Keycode.W, 1),
			e -> key(e, EventType.KEY_DOWN, Keycode.W, 2),
			e -> key(e, EventType.KEY_DOWN, Keycode.D, 2)
		],
		"open" => [e -> key(e, EventType.KEY_DOWN, Keycode.O, 0)],
		"type" => [e -> {
			e.type = EventType.TEXT_INPUT;
			e.text.text = "Merhaba dünya, Γειά σου, Привет";
		}],
		"down" => [e -> key(e, EventType.KEY_DOWN, Keycode.DOWN, 0)],
		// every key of the scene but the ones for the clipboard, the full screen and the end
		"island" => [for (_ in 0...30) nothing].concat([for (code in [Keycode.P, Keycode.P, Keycode.H, Keycode.H, Keycode.S, Keycode.B, Keycode.O,
			Keycode.V, Keycode.RETURN]) e -> key(e, EventType.KEY_DOWN, code, 0)]).concat([
			e -> {
				e.type = EventType.TEXT_INPUT;
				e.text.text = "Merhaba ada";
			},
			e -> key(e, EventType.KEY_DOWN, Keycode.RETURN, 0),
			e -> {
				e.type = EventType.MOUSE_WHEEL;
				e.wheel.y = 3;
			},
			e -> {
				e.type = EventType.MOUSE_MOTION;
				e.motion.state = MouseButtonFlags.LMASK;
				e.motion.xrel = 60;
				e.motion.yrel = 25;
			},
			e -> resize(e, 1400, 860), // a window that grows, as when it goes full screen
			nothing,
			nothing,
			nothing,
			e -> resize(e, 1280, 800)
		]).concat([for (_ in 0...200) nothing]).concat([for (i in 0...800) i % 40 > 0 ? nothing : e -> key(e, EventType.KEY_DOWN, Keycode.SPACE, 0)]),
	];

	static function nothing(event:Event)
		event.type = EventType.USER;

	static function resize(event:Event, w:Int, h:Int) {
		nothing(event);
		final list = SDL.GetWindows(null);
		SDL.SetWindowSize(new Window(list.get(0)), w, h);
		SDL.free(list);
	}

	static function mouse(event:Event, type:EventType, x:Float, y:Float) {
		event.type = type;
		event.button.button = 1;
		event.button.x = x;
		event.button.y = y;
	}

	static function key(event:Event, type:EventType, key:Keycode, keyboard:Int) {
		event.type = type;
		event.key.key = key;
		event.key.scancode = SDL.GetScancodeFromKey(key, null);
		event.key.which = keyboard;
	}

	static function fakeInput() {
		final list = steps[input];
		if (list != null && frame <= list.length) {
			final event = new Event();
			list[frame - 1](event);
			SDL.PushEvent(event);
		}
		if (pad != null)
			movePad();
	}

	static var pad:Joystick = null;

	static function attachPad() {
		final desc = new VirtualJoystickDesc();
		desc.version = VirtualJoystickDesc.SIZE;
		desc.type = JoystickType.GAMEPAD;
		desc.naxes = GamepadAxis.COUNT;
		desc.nbuttons = 15;
		desc.nhats = 1;
		desc.name = "Virtual Pad";
		pad = SDL.OpenJoystick(SDL.AttachVirtualJoystick(desc));
		if (pad == null)
			throw 'virtual gamepad: ${SDL.GetError()}';
	}

	static function movePad() {
		SDL.SetJoystickVirtualAxis(pad, GamepadAxis.LEFTX, Std.int(Math.sin(frame / 10) * 30000));
		SDL.SetJoystickVirtualAxis(pad, GamepadAxis.RIGHTY, 20000);
		SDL.SetJoystickVirtualAxis(pad, GamepadAxis.LEFT_TRIGGER, 25000);
		SDL.SetJoystickVirtualButton(pad, GamepadButton.SOUTH, frame % 20 > 5);
		SDL.SetJoystickVirtualButton(pad, GamepadButton.LEFT_SHOULDER, true);
		SDL.SetJoystickVirtualHat(pad, 0, SDL.HAT_RIGHTUP);
	}

	// ---- a camera that only shows a test picture; the real one is never opened ----

	static var picture:Surface = null;

	static function GetCameras(count:Int32Ref):Int32Ref
		return input == "camera" || input == "island" ? SDL.GetDisplays(count) /* any list with an id */ : SDL._GetCameras(count);

	static function OpenCamera(id:CameraID, spec:CameraSpec):Camera {
		final loaded = SDL.ConvertSurface(SDL.LoadPNG(Sys.getEnv("HXSDL3_SHOT_CAMERA")), PixelFormat.RGBA32);
		final scaled = SDL.ScaleSurface(loaded, 640, 480, ScaleMode.LINEAR);
		picture = SDL.ConvertSurface(scaled, PixelFormat.NV12); // what a Mac camera gives
		if (picture == null)
			throw 'camera picture: ${SDL.GetError()}';
		return new Camera(picture.ptr);
	}

	static function AcquireCameraFrame(camera:Camera, timestamp:Int64Ref):Surface
		return frame < 2 ? null : picture;

	static function ReleaseCameraFrame(camera:Camera, frame:Surface):Void {}

	static function CloseCamera(camera:Camera):Void
		SDL.DestroySurface(picture);

	// ---- dialogs: print what they would show ----

	static function ShowOpenFileDialog(callback:Null<(filelist:Null<PtrRef>, filter:Int) -> Void>, window:Window, filters:Null<DialogFileFilter>, nfilters:Int, default_location:Null<String>, allow_many:Bool):Void {
		final names = [for (i in 0...nfilters) '${filters.at(i).name} (${filters.at(i).pattern})'];
		callback(PtrRef.ofStrings((input == "island" ? [Sys.getEnv("HXSDL3_SHOT_CAMERA")] : ["/one.png", "/two.txt"]).concat(names)), 0);
	}

	static function ShowSimpleMessageBox(flags:MessageBoxFlags, title:String, message:String, window:Window):Bool {
		Sys.println('message box: $title / $message');
		return true;
	}

	static function ShowMessageBox(data:MessageBoxData, button:Int32Ref):Bool {
		final buttons = [for (i in 0...data.numbuttons) '${data.buttons.at(i).buttonID}=${data.buttons.at(i).text}'];
		Sys.println('message box: ${data.title} / ${data.message} / ${buttons.join(", ")}');
		button.value = data.buttons.at(data.numbuttons - 1).buttonID;
		return true;
	}
	#end
}
