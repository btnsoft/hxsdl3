import haxe.Int64;
import haxe.io.Path;
import sdl3.*;

/**
	Draws some geometry (arbitrary polygons) every frame.

	Port of SDL's examples/renderer/10-geometry (public domain).
**/
class Main {
	static inline final WINDOW_WIDTH = 640;
	static inline final WINDOW_HEIGHT = 480;

	static function main() {
		SDL.SetAppMetadata("Example Renderer Geometry", "1.0", "com.example.renderer-geometry");
		if (!SDL.Init(InitFlags.VIDEO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/renderer/geometry", WINDOW_WIDTH, WINDOW_HEIGHT, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final renderer = new Renderer(rendererRef.value);
		SDL.SetRenderLogicalPresentation(renderer, WINDOW_WIDTH, WINDOW_HEIGHT, RendererLogicalPresentation.LETTERBOX);

		// Textures are pixel data that we upload to the video hardware for fast drawing. Lots of 2D engines refer to
		// these as "sprites." We'll do a static texture (upload once, draw many times) with data from a .png file.

		// Surface is pixel data the CPU can access. Texture is pixel data the GPU can access. Load a .png into a
		// surface, move it to a texture from there. The file is next to the program. (SDL.GetBasePath() is the
		// folder of the executable, and on HashLink that is the `hl` program.)
		final surface = SDL.LoadPNG(Path.join([Path.directory(Sys.programPath()), "sample.png"]));
		if (surface == null)
			throw 'Couldn\'t load png: ${SDL.GetError()}';
		final texture = SDL.CreateTextureFromSurface(renderer, surface);
		if (texture == null)
			throw 'Couldn\'t create static texture: ${SDL.GetError()}';
		SDL.DestroySurface(surface); // done with this, the texture has a copy of the pixels now.

		// a triangle with a different color at each vertex.
		final triangle = new Vertex(3);
		triangle.at(0).color.r = triangle.at(1).color.g = triangle.at(2).color.b = 1;
		for (i in 0...3)
			triangle.at(i).color.a = 1;

		// You can also map a texture to the geometry! Texture coordinates go from 0 to 1. That will be the location in
		// the texture bound to this vertex.
		final textured = new Vertex(3);
		setVertex(textured.at(0), 10, 10, 0, 0);
		setVertex(textured.at(1), 150, 10, 1, 0);
		setVertex(textured.at(2), 10, 150, 0, 1);

		// Does that only draw half of the texture? You can do multiple triangles sharing some vertices, using indices,
		// to get the whole thing on the screen. 4 vertices, but 6 actual places they are used. Indices need less
		// bandwidth to transfer and can reorder vertices easily!
		final quad = new Vertex(4);
		setVertex(quad.at(0), 460, 10, 0, 0);
		setVertex(quad.at(1), 600, 10, 1, 0);
		setVertex(quad.at(2), 460, 150, 0, 1);
		setVertex(quad.at(3), 600, 150, 1, 1);
		final indices = Int32Ref.of([0, 1, 2, 1, 2, 3]);

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event))
				if (event.type == EventType.QUIT)
					running = false;

			final now = Int64.toInt(SDL.GetTicks());

			// we'll have the triangle grow and shrink over a few seconds.
			final direction = (now % 2000) >= 1000 ? 1 : -1;
			final scale = ((now % 1000) - 500) / 500 * direction;
			final size = 200 + 200 * scale;

			// as you can see from this, rendering draws over whatever was drawn before it.
			SDL.SetRenderDrawColor(renderer, 0, 0, 0, SDL.ALPHA_OPAQUE); // black, full alpha
			SDL.RenderClear(renderer); // start with a blank canvas.

			// Draw a single triangle with a different color at each vertex. Center this one and make it grow and shrink.
			// You always draw triangles with this, but you can string triangles together to form polygons.
			triangle.at(0).position.x = WINDOW_WIDTH / 2;
			triangle.at(0).position.y = (WINDOW_HEIGHT - size) / 2;
			triangle.at(1).position.x = (WINDOW_WIDTH + size) / 2;
			triangle.at(1).position.y = (WINDOW_HEIGHT + size) / 2;
			triangle.at(2).position.x = (WINDOW_WIDTH - size) / 2;
			triangle.at(2).position.y = (WINDOW_HEIGHT + size) / 2;
			SDL.RenderGeometry(renderer, null, triangle, 3, null, 0);

			SDL.RenderGeometry(renderer, texture, textured, 3, null, 0);
			SDL.RenderGeometry(renderer, texture, quad, 4, indices, 6);

			SDL.RenderPresent(renderer); // put it all on the screen!
		}

		SDL.DestroyTexture(texture);
		SDL.Quit(); // this cleans up the window and the renderer, too.
	}

	/** A white vertex, so the texture keeps its own colors. **/
	static function setVertex(vertex:Vertex, x:Float, y:Float, u:Float, v:Float) {
		vertex.position.x = x;
		vertex.position.y = y;
		vertex.color.r = vertex.color.g = vertex.color.b = vertex.color.a = 1;
		vertex.tex_coord.x = u;
		vertex.tex_coord.y = v;
	}
}
