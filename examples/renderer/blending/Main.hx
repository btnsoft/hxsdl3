import haxe.Int64;
import sdl3.*;

/**
	Shows what the blend modes do: in each box, a half transparent orange square is drawn over a blue one with a
	different mode. The last mode is made with SDL.ComposeCustomBlendMode.
**/
class Main {
	static function main() {
		SDL.SetAppMetadata("Example Renderer Blending", "1.0", "com.example.renderer-blending");
		if (!SDL.Init(InitFlags.VIDEO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/renderer/blending", 640, 480, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final renderer = new Renderer(rendererRef.value);
		SDL.SetRenderLogicalPresentation(renderer, 640, 480, RendererLogicalPresentation.LETTERBOX);

		// This one takes the new color away from what is already there.
		final subtract = SDL.ComposeCustomBlendMode(BlendFactor.SRC_ALPHA, BlendFactor.ONE, BlendOperation.REV_SUBTRACT, BlendFactor.ZERO, BlendFactor.ONE, BlendOperation.ADD);

		final modes:Array<{name:String, mode:BlendMode}> = [
			{name: "NONE", mode: BlendMode.NONE},
			{name: "BLEND", mode: BlendMode.BLEND},
			{name: "ADD", mode: BlendMode.ADD},
			{name: "MOD", mode: BlendMode.MOD},
			{name: "MUL", mode: BlendMode.MUL},
			{name: "custom: subtract", mode: subtract},
		];
		final rect = new FRect();

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event))
				if (event.type == EventType.QUIT)
					running = false;

			final pulse = 0.5 + 0.5 * Math.sin(Int64.toInt(SDL.GetTicks()) / 1000);

			SDL.SetRenderDrawBlendMode(renderer, BlendMode.NONE);
			SDL.SetRenderDrawColor(renderer, 0, 0, 0, SDL.ALPHA_OPAQUE);
			SDL.RenderClear(renderer);

			for (i => entry in modes) {
				final x = 20 + i % 3 * 205, y = 20 + Std.int(i / 3) * 230;

				// the background: grey stripes, so that it is easy to see what is transparent.
				SDL.SetRenderDrawBlendMode(renderer, BlendMode.NONE);
				for (stripe in 0...10) {
					final grey = stripe % 2 == 0 ? 90 : 130;
					SDL.SetRenderDrawColor(renderer, grey, grey, grey, SDL.ALPHA_OPAQUE);
					fill(renderer, rect, x + stripe * 19, y, 19, 190);
				}
				SDL.SetRenderDrawColor(renderer, 40, 90, 255, SDL.ALPHA_OPAQUE);
				fill(renderer, rect, x + 20, y + 20, 100, 100);

				// Primitives use the blend mode of the renderer. Textures have their own, see SDL.SetTextureBlendMode.
				if (!SDL.SetRenderDrawBlendMode(renderer, entry.mode))
					SDL.RenderDebugText(renderer, x, y + 100, "not supported here");
				SDL.SetRenderDrawColor(renderer, 255, 140, 0, 128);
				fill(renderer, rect, x + 50 + pulse * 20, y + 50 + pulse * 20, 100, 100);

				SDL.SetRenderDrawColor(renderer, 255, 255, 255, SDL.ALPHA_OPAQUE);
				SDL.RenderDebugText(renderer, x, y + 198, entry.name);
			}
			SDL.RenderPresent(renderer);
		}

		SDL.Quit(); // this cleans up the window and the renderer, too.
	}

	static function fill(renderer:Renderer, rect:FRect, x:Float, y:Float, w:Float, h:Float) {
		rect.x = x;
		rect.y = y;
		rect.w = w;
		rect.h = h;
		SDL.RenderFillRect(renderer, rect);
	}
}
