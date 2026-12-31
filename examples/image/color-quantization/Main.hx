import haxe.ds.Vector;
import haxe.io.Path;
import sdl3.*;
import sdl3.image.IMG;

/** A color of the picture, and how many pixels have it. **/
private typedef Bin = {channels:Array<Int>, count:Int, index:Int};

/**
	Loads a JPEG file with SDL_image and draws it again with only a few colors: the original on the left, the picture
	with a palette on the right, and the palette below. Up and down double or halve the number of colors.

	The colors are chosen with the median cut algorithm: put all colors into a box, and keep cutting the box with the
	widest range of colors into two halves with equally many pixels, until there are enough boxes.
**/
class Main {
	static function main() {
		SDL.SetAppMetadata("Example Color Quantization", "1.0", "com.example.image-color-quantization");
		if (!SDL.Init(InitFlags.VIDEO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/image/color-quantization", 800, 440, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final renderer = new Renderer(rendererRef.value);
		SDL.SetRenderLogicalPresentation(renderer, 800, 440, RendererLogicalPresentation.LETTERBOX);

		// The file is next to the program. (SDL.GetBasePath() is the folder of the executable, and on HashLink that is the
		// `hl` program.)
		final loaded = IMG.Load(Path.join([Path.directory(Sys.programPath()), "picture.jpg"]));
		if (loaded == null)
			throw 'Couldn\'t load the picture: ${SDL.GetError()}';
		final picture = SDL.ConvertSurface(loaded, PixelFormat.RGBA32); // bytes in the order red, green, blue, alpha
		SDL.DestroySurface(loaded);

		final original = SDL.CreateTextureFromSurface(renderer, picture);
		var colors = 16;
		var quantized = quantize(picture, colors);
		var texture = SDL.CreateTextureFromSurface(renderer, quantized);

		final rect = new FRect();
		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event)) switch (event.type : EventType) {
				case QUIT:
					running = false;
				case KEY_DOWN if (event.key.key == Keycode.UP || event.key.key == Keycode.DOWN):
					colors = event.key.key == Keycode.UP ? colors * 2 : colors >> 1;
					colors = colors < 2 ? 2 : colors > 256 ? 256 : colors;
					SDL.DestroySurface(quantized);
					SDL.DestroyTexture(texture);
					quantized = quantize(picture, colors);
					texture = SDL.CreateTextureFromSurface(renderer, quantized);
				case _:
			}

			SDL.SetRenderDrawColor(renderer, 24, 24, 28, SDL.ALPHA_OPAQUE);
			SDL.RenderClear(renderer);

			place(rect, 10, 30, 385, 385 * picture.h / picture.w);
			SDL.RenderTexture(renderer, original, null, rect);
			rect.x = 405;
			SDL.RenderTexture(renderer, texture, null, rect);

			final palette = SDL.GetSurfacePalette(quantized);
			for (i in 0...colors) {
				final color = palette.colors.at(i);
				SDL.SetRenderDrawColor(renderer, color.r, color.g, color.b, SDL.ALPHA_OPAQUE);
				place(rect, 10 + i * 780 / colors, 360, 780 / colors, 60);
				SDL.RenderFillRect(renderer, rect);
			}

			SDL.SetRenderDrawColor(renderer, 255, 255, 255, SDL.ALPHA_OPAQUE);
			SDL.RenderDebugText(renderer, 10, 12, "original");
			SDL.RenderDebugText(renderer, 405, 12, '$colors colors (up/down to change)');
			SDL.RenderPresent(renderer);
		}

		SDL.DestroySurface(quantized);
		SDL.DestroySurface(picture);
		SDL.Quit(); // this cleans up the window, the renderer and its textures, too.
	}

	static function place(rect:FRect, x:Float, y:Float, w:Float, h:Float) {
		rect.x = x;
		rect.y = y;
		rect.w = w;
		rect.h = h;
	}

	/** A copy of an RGBA32 surface with one byte per pixel and a palette of at most `count` colors. **/
	static function quantize(source:Surface, count:Int):Surface {
		// Count the colors. Five bits per channel are enough to tell them apart.
		final bins = new Vector<Bin>(1 << 15);
		final pixels = source.pixels.toBytes(source.pitch * source.h);
		inline function key(at:Int):Int
			return pixels.get(at) >> 3 << 10 | pixels.get(at + 1) >> 3 << 5 | pixels.get(at + 2) >> 3;
		for (y in 0...source.h) for (x in 0...source.w) {
			final at = y * source.pitch + x * 4;
			final bin = bins[key(at)];
			if (bin == null)
				bins[key(at)] = {channels: [pixels.get(at), pixels.get(at + 1), pixels.get(at + 2)], count: 1, index: 0};
			else
				bin.count++;
		}

		// Cut.
		final boxes = [[for (bin in bins) if (bin != null) bin]];
		while (boxes.length < count) {
			var widest = -1, channel = 0, width = 0;
			for (i => box in boxes) for (c in 0...3) {
				final range = rangeOf(box, c);
				if (range > width) {
					widest = i;
					channel = c;
					width = range;
				}
			}
			if (widest == -1)
				break; // every box is a single color.
			final box = boxes[widest];
			box.sort((a, b) -> a.channels[channel] - b.channels[channel]);
			var half = pixelsIn(box) / 2, middle = 0;
			while (middle < box.length - 1 && (half > 0 || middle == 0))
				half -= box[middle++].count;
			boxes.push(box.splice(middle, box.length - middle));
		}

		// The average of each box is a color of the palette.
		final result = SDL.CreateSurface(source.w, source.h, PixelFormat.INDEX8);
		final palette = SDL.CreateSurfacePalette(result);
		for (i => box in boxes) {
			final total = pixelsIn(box);
			function average(channel:Int):Int {
				var sum = 0.0;
				for (bin in box)
					sum += bin.channels[channel] * bin.count;
				return Math.round(sum / total);
			}
			final color = palette.colors.at(i);
			color.r = average(0);
			color.g = average(1);
			color.b = average(2);
			color.a = SDL.ALPHA_OPAQUE;
			for (bin in box)
				bin.index = i;
		}

		for (y in 0...source.h) for (x in 0...source.w)
			result.pixels.setU8(y * result.pitch + x, bins[key(y * source.pitch + x * 4)].index);
		return result;
	}

	static function rangeOf(box:Array<Bin>, channel:Int):Int {
		var low = 255, high = 0;
		for (bin in box) {
			final value = bin.channels[channel];
			if (value < low) low = value;
			if (value > high) high = value;
		}
		return high - low;
	}

	static function pixelsIn(box:Array<Bin>):Int {
		var sum = 0;
		for (bin in box)
			sum += bin.count;
		return sum;
	}
}
