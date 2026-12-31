import haxe.Int64;
import sdl3.*;

private typedef Point3 = {x:Float, y:Float, z:Float};

/**
	A split screen shooter for up to four players on one computer, each with a keyboard and a mouse of their own.
	A player joins by using a mouse or keyboard that nobody has yet.

	W, A, S and D to move, space to jump, the mouse to look and shoot, escape to quit.

	Port of SDL's examples/demo/02-woodeneye-008 (public domain).
**/
class Main {
	static inline final MAP_BOX_SCALE = 16;
	static inline final MAX_PLAYER_COUNT = 4;
	static inline final CIRCLE_DRAW_SIDES = 32;

	static final players = [for (i in 0...MAX_PLAYER_COUNT) new Player(i)];
	static final edges = createEdges(MAP_BOX_SCALE);
	static var playerCount = 1;
	static var debugText = "";

	static function main() {
		SDL.SetAppMetadata("Example splitscreen shooter game", "1.0", "com.example.woodeneye-008");
		SDL.SetAppMetadataProperty(SDL.PROP_APP_METADATA_URL_STRING, "https://examples.libsdl.org/SDL3/demo/02-woodeneye-008/");
		SDL.SetAppMetadataProperty(SDL.PROP_APP_METADATA_CREATOR_STRING, "SDL team");
		SDL.SetAppMetadataProperty(SDL.PROP_APP_METADATA_COPYRIGHT_STRING, "Placed in the public domain");
		SDL.SetAppMetadataProperty(SDL.PROP_APP_METADATA_TYPE_STRING, "game");

		if (!SDL.Init(InitFlags.VIDEO))
			throw 'Couldn\'t initialize SDL: ${SDL.GetError()}';

		final windowRef = new PtrRef(), rendererRef = new PtrRef();
		if (!SDL.CreateWindowAndRenderer("examples/demo/woodeneye-008", 640, 480, WindowFlags.RESIZABLE, windowRef, rendererRef))
			throw 'Couldn\'t create window/renderer: ${SDL.GetError()}';
		final window = new Window(windowRef.value);
		final renderer = new Renderer(rendererRef.value);

		SDL.SetRenderVSync(renderer, 0);
		SDL.SetWindowRelativeMouseMode(window, true);
		SDL.SetHintWithPriority(SDL.HINT_WINDOWS_RAW_KEYBOARD, "1", HintPriority.OVERRIDE);

		final millisecond = Int64.ofInt(1000000), second = Int64.ofInt(SDL.NS_PER_SECOND);
		var past = SDL.GetTicksNS(), lastCount = past;
		var frames = 0;

		final event = new Event();
		var running = true;
		while (running) {
			while (SDL.PollEvent(event)) switch (event.type : EventType) {
				case QUIT:
					running = false;
				case MOUSE_REMOVED:
					for (player in players)
						if (player.mouse == event.mdevice.which)
							player.mouse = 0;
				case KEYBOARD_REMOVED:
					for (player in players)
						if (player.keyboard == event.kdevice.which)
							player.keyboard = 0;
				case MOUSE_MOTION:
					final id = event.motion.which;
					final player = whoseMouse(id);
					if (player != null)
						player.look(event.motion.xrel, event.motion.yrel);
					else if (id != 0)
						for (i => other in players)
							if (other.mouse == 0) {
								other.mouse = id;
								playerCount = Std.int(Math.max(playerCount, i + 1));
								break;
							}
				case MOUSE_BUTTON_DOWN:
					final player = whoseMouse(event.button.which);
					if (player != null)
						shoot(player);
				case KEY_DOWN:
					final id = event.key.which;
					final player = whoseKeyboard(id);
					if (player != null)
						player.press(event.key.key, true);
					else if (id != 0)
						for (i => other in players)
							if (other.keyboard == 0) {
								other.keyboard = id;
								playerCount = Std.int(Math.max(playerCount, i + 1));
								break;
							}
				case KEY_UP:
					if (event.key.key == Keycode.ESCAPE)
						running = false;
					final player = whoseKeyboard(event.key.which);
					if (player != null)
						player.press(event.key.key, false);
				case _:
			}

			final now = SDL.GetTicksNS();
			for (i in 0...playerCount)
				players[i].update(Int64.toInt((now - past) / 1000) / 1000000, MAP_BOX_SCALE);
			draw(renderer);
			if (now - lastCount >= second) {
				lastCount = now;
				debugText = '$frames fps';
				frames = 0;
			}
			past = now;
			frames++;
			final elapsed = SDL.GetTicksNS() - now;
			if (elapsed < millisecond)
				SDL.DelayNS(millisecond - elapsed);
		}

		SDL.Quit(); // this cleans up the window and the renderer, too.
	}

	static function whoseMouse(mouse:MouseID):Null<Player> {
		for (i in 0...playerCount)
			if (players[i].mouse == mouse)
				return players[i];
		return null;
	}

	static function whoseKeyboard(keyboard:KeyboardID):Null<Player> {
		for (i in 0...playerCount)
			if (players[i].keyboard == keyboard)
				return players[i];
		return null;
	}

	/** Whoever is in the line of fire starts again somewhere else. **/
	static function shoot(shooter:Player) {
		final vx = -Math.sin(shooter.yaw) * Math.cos(shooter.pitch);
		final vy = Math.sin(shooter.pitch);
		final vz = -Math.cos(shooter.yaw) * Math.cos(shooter.pitch);
		for (i in 0...playerCount) {
			final target = players[i];
			if (target == shooter)
				continue;
			var hit = false;
			for (sphere in 0...2) { // the head and the feet
				final dx = target.x - shooter.x;
				final dy = target.y - shooter.y + (sphere == 0 ? 0 : Player.RADIUS - Player.HEIGHT);
				final dz = target.z - shooter.z;
				final vd = vx * dx + vy * dy + vz * dz;
				final dd = dx * dx + dy * dy + dz * dz;
				final vv = vx * vx + vy * vy + vz * vz;
				if (vd >= 0 && vd * vd >= vv * (dd - Player.RADIUS * Player.RADIUS))
					hit = true;
			}
			if (hit) {
				target.x = MAP_BOX_SCALE * (Std.random(256) - 128) / 256;
				target.y = MAP_BOX_SCALE * (Std.random(256) - 128) / 256;
				target.z = MAP_BOX_SCALE * (Std.random(256) - 128) / 256;
			}
		}
	}

	static function draw(renderer:Renderer) {
		final w = new Int32Ref(), h = new Int32Ref();
		if (!SDL.GetRenderOutputSize(renderer, w, h))
			return;
		SDL.SetRenderDrawColor(renderer, 0, 0, 0, SDL.ALPHA_OPAQUE);
		SDL.RenderClear(renderer);

		final columns = playerCount > 2 ? 2 : 1, rows = playerCount > 1 ? 2 : 1;
		final width = w.value / columns, height = h.value / rows;
		final scale = 0.5 * Math.sqrt(width * width + height * height);
		final part = new Rect();
		for (i in 0...playerCount) {
			final player = players[i];
			part.x = Std.int(i % columns * width);
			part.y = Std.int(Std.int(i / columns) * height);
			part.w = Std.int(width);
			part.h = Std.int(height);
			SDL.SetRenderClipRect(renderer, part);
			final centerX = part.x + width / 2, centerY = part.y + height / 2;

			SDL.SetRenderDrawColor(renderer, 64, 64, 64, 255);
			for (edge in edges)
				drawClippedSegment(renderer, player.see(edge.from), player.see(edge.to), centerX, centerY, scale);

			for (j in 0...playerCount) {
				final target = players[j];
				if (target == player)
					continue;
				SDL.SetRenderDrawColor(renderer, target.color[0], target.color[1], target.color[2], 255);
				for (sphere in 0...2) {
					final at = player.see({x: target.x, y: target.y + (Player.RADIUS - Player.HEIGHT) * sphere, z: target.z});
					if (at.z < 0)
						drawCircle(renderer, Player.RADIUS * scale / at.z, centerX - scale * at.x / at.z, centerY + scale * at.y / at.z);
				}
			}

			SDL.SetRenderDrawColor(renderer, 255, 255, 255, 255);
			SDL.RenderLine(renderer, centerX, centerY - 10, centerX, centerY + 10);
			SDL.RenderLine(renderer, centerX - 10, centerY, centerX + 10, centerY);
		}

		SDL.SetRenderClipRect(renderer, null);
		SDL.SetRenderDrawColor(renderer, 255, 255, 255, 255);
		SDL.RenderDebugText(renderer, 0, 0, debugText);
		SDL.RenderPresent(renderer);
	}

	static function drawCircle(renderer:Renderer, r:Float, x:Float, y:Float) {
		final points = new FPoint(CIRCLE_DRAW_SIDES + 1);
		for (i in 0...CIRCLE_DRAW_SIDES + 1) {
			final angle = 2 * Math.PI * i / CIRCLE_DRAW_SIDES;
			points.at(i).x = x + r * Math.cos(angle);
			points.at(i).y = y + r * Math.sin(angle);
		}
		SDL.RenderLines(renderer, points, CIRCLE_DRAW_SIDES + 1);
	}

	/** Draws a line in front of the camera, without the part that is nearer than 1. **/
	static function drawClippedSegment(renderer:Renderer, a:Point3, b:Point3, x:Float, y:Float, scale:Float) {
		if (a.z >= -1 && b.z >= -1)
			return;
		if (a.z > -1)
			a = clip(a, b);
		else if (b.z > -1)
			b = clip(b, a);
		SDL.RenderLine(renderer, x - scale * a.x / a.z, y + scale * a.y / a.z, x - scale * b.x / b.z, y + scale * b.y / b.z);
	}

	static function clip(near:Point3, far:Point3):Point3 {
		final t = (-1 - far.z) / (near.z - far.z);
		return {x: far.x + (near.x - far.x) * t, y: far.y + (near.y - far.y) * t, z: -1};
	}

	/** The room: the twelve edges of a cube, and a grid on its floor. **/
	static function createEdges(r:Int):Array<{from:Point3, to:Point3}> {
		function corner(bits:Int):Point3
			return {x: bits & 1 != 0 ? r : -r, y: bits & 2 != 0 ? r : -r, z: bits & 4 != 0 ? r : -r};
		final corners = [[0, 1], [1, 3], [3, 2], [2, 0], [7, 6], [6, 4], [4, 5], [5, 7], [6, 2], [3, 7], [0, 4], [5, 1]];
		final edges = [for (pair in corners) {from: corner(pair[0]), to: corner(pair[1])}];
		for (i in 0...r) {
			final d = i * 2 - r;
			edges.push({from: {x: -r, y: -r, z: d}, to: {x: r, y: -r, z: d}});
			edges.push({from: {x: d, y: -r, z: -r}, to: {x: d, y: -r, z: r}});
		}
		return edges;
	}
}

private class Player {
	public static inline final RADIUS = 0.5;
	public static inline final HEIGHT = 1.5;
	static final RADIANS_PER_PIXEL = Math.PI / 4096;

	public var mouse:MouseID = 0;
	public var keyboard:KeyboardID = 0;
	public var x:Float;
	public var y:Float = 0;
	public var z:Float;
	public var yaw(default, null):Float; // radians
	public var pitch(default, null) = -Math.PI / 16;
	public final color:Array<Int>;

	var speedX = 0.0;
	var speedY = 0.0;
	var speedZ = 0.0;
	var forward = false;
	var back = false;
	var left = false;
	var right = false;
	var jump = false;

	public function new(index:Int) {
		final odd = index & 1 != 0, second = index & 2 != 0;
		x = odd ? -8 : 8;
		z = odd != second ? -8 : 8;
		yaw = Math.PI / 4 + (odd ? Math.PI : 0) + (second ? Math.PI / 2 : 0);
		color = [[0, 255, 0], [255, 0, 255], [255, 0, 0], [0, 255, 255]][index];
	}

	public function look(dx:Float, dy:Float) {
		yaw -= dx * RADIANS_PER_PIXEL;
		pitch = Math.max(-Math.PI / 2, Math.min(Math.PI / 2, pitch - dy * RADIANS_PER_PIXEL));
	}

	public function press(key:Keycode, down:Bool)
		switch (key) {
			case W: forward = down;
			case A: left = down;
			case S: back = down;
			case D: right = down;
			case SPACE: jump = down;
			case _:
		}

	public function update(time:Float, scale:Float) {
		final rate = 6.0, power = 60.0, gravity = 25.0;
		final diff = 1 - Math.exp(-time * rate);

		// where the keys push
		final dirX = (right ? 1 : 0) - (left ? 1 : 0), dirZ = (back ? 1 : 0) - (forward ? 1 : 0);
		final norm = Math.sqrt(dirX * dirX + dirZ * dirZ);
		final cos = Math.cos(yaw), sin = Math.sin(yaw);
		final accX = norm == 0 ? 0 : power * (cos * dirX + sin * dirZ) / norm;
		final accZ = norm == 0 ? 0 : power * (-sin * dirX + cos * dirZ) / norm;

		x += (time - diff / rate) * accX / rate + diff * speedX / rate;
		y += -0.5 * gravity * time * time + speedY * time;
		z += (time - diff / rate) * accZ / rate + diff * speedZ / rate;
		speedX += diff * (accX / rate - speedX);
		speedY -= gravity * time;
		speedZ += diff * (accZ / rate - speedZ);

		// stay in the room
		final bound = scale - RADIUS;
		final insideX = Math.max(-bound, Math.min(bound, x));
		final insideY = Math.max(HEIGHT - scale, Math.min(bound, y));
		final insideZ = Math.max(-bound, Math.min(bound, z));
		if (x != insideX) speedX = 0;
		if (y != insideY) speedY = jump ? 8.4375 : 0;
		if (z != insideZ) speedZ = 0;
		x = insideX;
		y = insideY;
		z = insideZ;
	}

	/** Where a point of the room is from the eyes of this player. **/
	public function see(point:Point3):Point3 {
		final dx = point.x - x, dy = point.y - y, dz = point.z - z;
		final cosYaw = Math.cos(yaw), sinYaw = Math.sin(yaw);
		final cosPitch = Math.cos(pitch), sinPitch = Math.sin(pitch);
		return {
			x: cosYaw * dx - sinYaw * dz,
			y: sinYaw * sinPitch * dx + cosPitch * dy + cosYaw * sinPitch * dz,
			z: sinYaw * cosPitch * dx - sinPitch * dy + cosYaw * cosPitch * dz
		};
	}
}
