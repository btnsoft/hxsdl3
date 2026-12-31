import sdl3.*;

/**
	Reads frames from a camera and draws them to the screen.

	This is a very simple approach that is often Good Enough. You can get fancier with this: multiple cameras,
	front/back facing cameras on phones, color spaces, choosing formats and framerates... this just requests
	_anything_ and goes with what it is handed.

	Port of SDL's examples/camera/01-read-and-draw (public domain).
**/
class Main {
	static function main() {
		SDL.SetAppMetadata("Example Camera Read and Draw", "1.0", "com.example.camera-read-and-draw");
		if (!SDL.Init(InitFlags.VIDEO | InitFlags.CAMERA))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/camera/read-and-draw", 640, 480, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final window = new Window(windowRef.value);
		final renderer = new Renderer(rendererRef.value);

		final countRef = new Int32Ref();
		final devices = SDL.GetCameras(countRef);
		if (devices == null)
			throw 'Couldn\'t enumerate camera devices: ${SDL.GetError()}';
		if (countRef.value == 0)
			throw "Couldn't find any camera devices! Please connect a camera and try again.";

		final camera = SDL.OpenCamera(devices.get(0), null); // just take the first thing we see in any format it wants.
		SDL.free(devices);
		if (camera == null)
			throw 'Couldn\'t open camera: ${SDL.GetError()}';

		var texture:Texture = null;

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event)) switch (event.type : EventType) {
				case QUIT:
					running = false;
				case CAMERA_DEVICE_APPROVED:
					Sys.println("Camera use approved by user!");
				case CAMERA_DEVICE_DENIED:
					Sys.println("Camera use denied by user!");
					running = false;
				case _:
			}

			final frame = SDL.AcquireCameraFrame(camera, null);
			if (frame != null) {
				// Some platforms (like Emscripten) don't know _what_ the camera offers until the user gives permission, so we
				// build the texture and resize the window when we get a first frame from the camera.
				if (texture == null) {
					SDL.SetWindowSize(window, frame.w, frame.h); // Resize the window to match
					SDL.SetRenderLogicalPresentation(renderer, frame.w, frame.h, RendererLogicalPresentation.LETTERBOX);
					texture = SDL.CreateTexture(renderer, frame.format, TextureAccess.STREAMING, frame.w, frame.h);
				}
				if (texture != null)
					SDL.UpdateTexture(texture, null, frame.pixels, frame.pitch);
				SDL.ReleaseCameraFrame(camera, frame);
			}

			SDL.SetRenderDrawColor(renderer, 0x99, 0x99, 0x99, SDL.ALPHA_OPAQUE);
			SDL.RenderClear(renderer);
			if (texture != null) // draw the latest camera frame, if available.
				SDL.RenderTexture(renderer, texture, null, null);
			SDL.RenderPresent(renderer);
		}

		SDL.CloseCamera(camera);
		if (texture != null)
			SDL.DestroyTexture(texture);
		SDL.Quit(); // this cleans up the window and the renderer, too.
	}
}
