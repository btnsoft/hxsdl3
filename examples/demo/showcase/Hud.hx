import sdl3.*;
import sdl3.ttf.*;

/** Text and panels over the scene. Positions are for a window that is 800 high, whatever its real size is. **/
class Hud {
	public final renderer:Renderer;
	public var width(default, null) = 1280.0;
	public var scale(default, null) = 1.0;

	final engine:TextEngine;
	final fonts:Array<Font>;
	static final SIZES = [13.0, 16.0, 46.0];
	public static inline final SMALL = 0;
	public static inline final NORMAL = 1;
	public static inline final TITLE = 2;

	final texts = new Map<String, {text:Text, frame:Int}>();
	final rect = new FRect();
	final w = new Int32Ref();
	final h = new Int32Ref();
	var frame = 0;

	public function new(renderer:Renderer, folder:String) {
		this.renderer = renderer;
		if (!TTF.Init()) throw 'SDL_ttf: ${SDL.GetError()}';
		final first = TTF.OpenFont('$folder/Roboto-Regular.ttf', SIZES[0]);
		if (first == null) throw 'font: ${SDL.GetError()}';
		fonts = [first, TTF.CopyFont(first), TTF.CopyFont(first)];
		TTF.SetFontStyle(fonts[TITLE], FontStyleFlags.BOLD);
		engine = TTF.CreateRendererTextEngine(renderer);
		Checks.set("fonts and styles", engine != null && TTF.GetFontStyle(fonts[TITLE]) == FontStyleFlags.BOLD);
		SDL.SetRenderDrawBlendMode(renderer, BlendMode.BLEND);
	}

	public function begin() {
		SDL.GetRenderOutputSize(renderer, w, h);
		width = w.value / h.value * 800;
		if (scale != h.value / 800) {
			scale = h.value / 800;
			for (i => font in fonts) TTF.SetFontSize(font, SIZES[i] * scale); // the texts follow by themselves
		}
		frame++;
		for (key => entry in texts) if (entry.frame < frame - 120) {
			TTF.DestroyText(entry.text);
			texts.remove(key);
		}
	}

	function entry(font:Int, content:String):Text {
		final key = font + content;
		var entry = texts[key];
		if (entry == null) texts[key] = entry = {text: TTF.CreateText(engine, fonts[font], content, 0), frame: 0};
		entry.frame = frame;
		return entry.text;
	}

	public function text(x:Float, y:Float, content:String, color = 0xFFFFFF, font = SMALL, alpha = 255) {
		if (content == "") return;
		final text = entry(font, content);
		TTF.SetTextColor(text, color >> 16, (color >> 8) & 255, color & 255, alpha);
		TTF.DrawRendererText(text, Math.round(x * scale), Math.round(y * scale));
	}

	public function measure(content:String, font = SMALL):Float {
		TTF.GetTextSize(entry(font, content), w, h);
		return w.value / scale;
	}

	public function area(x:Float, y:Float, width:Float, height:Float):FRect {
		rect.x = x * scale;
		rect.y = y * scale;
		rect.w = width * scale;
		rect.h = height * scale;
		return rect;
	}

	public function box(x:Float, y:Float, width:Float, height:Float, color:Int, alpha = 255) {
		SDL.SetRenderDrawColor(renderer, color >> 16, (color >> 8) & 255, color & 255, alpha);
		SDL.RenderFillRect(renderer, area(x, y, width, height));
	}

	public function panel(x:Float, y:Float, width:Float, height:Float) {
		box(x, y, width, height, 0x140C2C, 190);
		box(x, y, width, 2, 0x35E0C8, 200);
	}

	/** A title whose letters fade from one color to the other, with an outline: SDL_ttf makes the shape, geometry colors it. **/
	public function title(content:String):Texture {
		final font = TTF.CopyFont(fonts[TITLE]), white = Color.of(255, 255, 255, 255);
		TTF.SetFontSize(font, 92);
		TTF.SetFontOutline(font, 5);
		final outline = TTF.RenderText_Blended(font, content, 0, Color.of(20, 8, 44, 255));
		TTF.SetFontOutline(font, 0);
		final letters = TTF.RenderText_Blended(font, content, 0, white);
		TTF.CloseFont(font);
		if (outline == null || letters == null) throw 'title: ${SDL.GetError()}';

		final target = SDL.CreateTexture(renderer, PixelFormat.RGBA32, TextureAccess.TARGET, outline.w, outline.h);
		SDL.SetTextureBlendMode(target, BlendMode.BLEND);
		Checks.set("drawing into a texture", SDL.SetRenderTarget(renderer, target));
		SDL.SetRenderDrawColor(renderer, 0, 0, 0, 0);
		SDL.RenderClear(renderer);
		final back = SDL.CreateTextureFromSurface(renderer, outline), front = SDL.CreateTextureFromSurface(renderer, letters);
		SDL.RenderTexture(renderer, back, null, null);

		final corners = new Vertex(4);
		for (i in 0...4) {
			final corner = corners.at(i), right = i % 2, down = i >> 1;
			corner.position.x = 5 + right * letters.w;
			corner.position.y = 5 + down * letters.h;
			corner.tex_coord.x = right;
			corner.tex_coord.y = down;
			corner.color.r = 1;
			corner.color.g = down == 0 ? 0.86 : 0.36;
			corner.color.b = down == 0 ? 0.42 : 0.5;
			corner.color.a = 1;
		}
		Checks.set("geometry", SDL.RenderGeometry(renderer, front, corners, 4, Int32Ref.of([0, 1, 2, 2, 1, 3]), 6));
		SDL.SetRenderTarget(renderer, null);
		SDL.DestroyTexture(back);
		SDL.DestroyTexture(front);
		SDL.DestroySurface(outline);
		SDL.DestroySurface(letters);
		Checks.set("outlines", true);
		return target;
	}

	public function destroy() {
		for (entry in texts) TTF.DestroyText(entry.text);
		TTF.DestroyRendererTextEngine(engine);
		for (font in fonts) TTF.CloseFont(font);
		TTF.Quit();
	}
}
