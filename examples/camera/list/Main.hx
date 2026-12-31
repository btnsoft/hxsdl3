import sdl3.*;

/** Prints the cameras of this computer, and the formats they offer. No camera is opened. **/
class Main {
	static function main() {
		SDL.SetAppMetadata("Example Camera List", "1.0", "com.example.camera-list");
		if (!SDL.Init(InitFlags.CAMERA))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';
		Sys.println('camera driver: ${SDL.GetCurrentCameraDriver()}');

		final count = new Int32Ref();
		final devices = SDL.GetCameras(count);
		if (devices == null)
			throw 'Couldn\'t enumerate camera devices: ${SDL.GetError()}';
		Sys.println('${count.value} camera(s)');

		for (i in 0...count.value) {
			final id = devices.get(i);
			final position = switch (SDL.GetCameraPosition(id)) {
				case FRONT_FACING: "front";
				case BACK_FACING: "back";
				case _: "unknown";
			}
			Sys.println('${SDL.GetCameraName(id)} (position: $position)');

			final formatCount = new Int32Ref();
			final formats = SDL.GetCameraSupportedFormats(id, formatCount);
			if (formats == null)
				continue;
			for (j in 0...formatCount.value) {
				final spec = Mem.wrap(new CameraSpec(0), formats.get(j));
				final fps = Math.round(spec.framerate_numerator / spec.framerate_denominator * 100) / 100;
				Sys.println('  ${spec.width}x${spec.height} $fps fps ${SDL.GetPixelFormatName(spec.format)}');
			}
			SDL.free(formats);
		}

		SDL.free(devices);
		SDL.Quit();
	}
}
