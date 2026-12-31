import haxe.Int64;
import haxe.io.Bytes;
import sdl3.*;
import sdl3.image.IMG;
import sdl3.mixer.MIX;
import sdl3.net.*;
import sdl3.shadercross.*;
import sdl3.ttf.*;
import Test.check;

/** SDL_image, SDL_ttf, SDL_mixer, SDL_net and SDL_shadercross. **/
class Libraries {
	public static function run() {
		image();
		ttf();
		mixer();
		net();
		#if !no_shadercross shadercross(); #end
	}

	static function image() {
		final s = SDL.CreateSurface(8, 4, PixelFormat.RGBA32);
		SDL.FillSurfaceRect(s, null, SDL.MapSurfaceRGBA(s, 200, 100, 50, 255));
		final io = SDL.IOFromDynamicMem();
		check("save png", IMG.SavePNG_IO(s, io, false));
		SDL.SeekIO(io, 0, IOWhence.SET);
		check("is png", IMG.isPNG(io));
		final loaded = IMG.Load_IO(io, true);
		check("load png", loaded != null && loaded.w == 8 && loaded.h == 4);
		final r = new UInt8Ref(), g = new UInt8Ref(), b = new UInt8Ref(), a = new UInt8Ref();
		check("png pixels", SDL.ReadSurfacePixel(loaded, 7, 3, r, g, b, a) && r.value == 200 && g.value == 100 && b.value == 50);
		SDL.DestroySurface(loaded);
		SDL.DestroySurface(s);
		check("image version", IMG.Version() > 0);
	}

	static function ttf() {
		check("ttf init", TTF.Init());
		final data = haxe.Resource.getBytes("font");
		final memory = new Mem(data.length);
		memory.copyFrom(data, data.length);
		final font = TTF.OpenFontIO(SDL.IOFromConstMem(memory, data.length), true, 20);
		check("open font", font != null && TTF.GetFontFamilyName(font) == "Hxsdl Boxes");
		final w = new Int32Ref(), h = new Int32Ref();
		check("text size", TTF.GetStringSize(font, "ABığ", 0, w, h) && w.value >= 35 && h.value == 20);
		final white = new Color();
		white.r = white.g = white.b = white.a = 255;
		final s = TTF.RenderText_Blended(font, "AB", 0, white);
		check("render text", s != null && s.w >= 20);
		SDL.DestroySurface(s);
		final engine = TTF.CreateSurfaceTextEngine();
		final text = TTF.CreateText(engine, font, "AB", 0);
		check("text object", text != null && TTF.SetTextString(text, "A", 0) && text.text == "A");
		TTF.DestroyText(text);
		TTF.DestroySurfaceTextEngine(engine);

		// A text engine written in Haxe.
		final own = new TextEngine();
		var created = 0, destroyed = 0;
		own.CreateText = t -> { created++; t.internal.engine_text = SDL.malloc(8); return true; };
		own.DestroyText = t -> { destroyed++; SDL.free(t.internal.engine_text); };
		final mine = TTF.CreateText(own, font, "BA", 0);
		Test.collect();
		check("own text engine", mine != null && TTF.UpdateText(mine) && created == 1);
		TTF.DestroyText(mine);
		check("own text engine destroys", destroyed == 1);
		TTF.CloseFont(font);
		TTF.Quit();
	}

	static function mixer() {
		check("mixer init", MIX.Init());
		final spec = new AudioSpec();
		spec.format = AudioFormat.F32LE; spec.channels = 2; spec.freq = 48000;
		final mixer = MIX.CreateMixer(spec);
		final audio = MIX.CreateSineWaveAudio(mixer, 440, 0.5, 20);
		final track = MIX.CreateTrack(mixer);
		var stopped = 0, mixed = 0;
		MIX.SetTrackStoppedCallback(track, t -> { if (t == track) stopped++; });
		MIX.SetPostMixCallback(mixer, (_, spec, pcm, samples) -> { mixed += samples; for (i in 0...samples) pcm.set(i, pcm.get(i) * 0.5); });
		check("play track", MIX.SetTrackAudio(track, audio) && MIX.PlayTrack(track, 0));
		final out = new FloatRef(4800);
		check("generate", MIX.Generate(mixer, out, 4800 * 4) > 0);
		var top = 0.0;
		// 20 ms are 960 frames. SDL_mixer 3.2.6 always writes 256 at once and leaves the rest of the last ones uninitialized.
		for (i in 0...960 * 2) if (out.get(i) > top) top = out.get(i);
		check("mixed sound", top > 0.2 && top <= 0.2501);
		check("mixer callbacks", stopped == 1 && mixed == 4800);
		MIX.DestroyMixer(mixer);

		final device = MIX.CreateMixerDevice(SDL.AUDIO_DEVICE_DEFAULT_PLAYBACK, null);
		final calls = new AtomicInt();
		MIX.SetPostMixCallback(device, (_, _, _, _) -> SDL.AddAtomicInt(calls, 1));
		final end = SDL.GetTicks() + 3000;
		while (SDL.GetAtomicInt(calls) < 3 && SDL.GetTicks() < end) { Test.collect(); SDL.Delay(1); }
		check("mixer on the audio thread", SDL.GetAtomicInt(calls) >= 3);
		MIX.DestroyMixer(device);
		MIX.Quit();
	}

	static function net() {
		check("net init", NET.Init());
		final address = NET.ResolveHostname("127.0.0.1");
		check("resolve", NET.WaitUntilResolved(address, 3000) == Status.SUCCESS && NET.GetAddressString(address) == "127.0.0.1");
		var port = 20000 + Std.random(20000), server:Server = null;
		for (_ in 0...20) {
			server = NET.CreateServer(address, port, 0);
			if (server != null) break;
			port++;
		}
		check("server", server != null);
		final client = NET.CreateClient(address, port, 0);
		check("connect", NET.WaitUntilConnected(client, 3000) == Status.SUCCESS);
		final slot = new PtrRef();
		final waiting = new PtrRef();
		waiting.value = server.ptr;
		NET.WaitUntilInputAvailable(waiting, 1, 3000);
		check("accept", NET.AcceptClient(server, slot) && slot.value != null);
		final accepted = new StreamSocket(slot.value);
		final message = Bytes.ofString("merhaba");
		check("write", NET.WriteToStreamSocket(client, message, message.length) && NET.WaitUntilStreamSocketDrained(client, 3000) == 0);
		waiting.value = accepted.ptr;
		NET.WaitUntilInputAvailable(waiting, 1, 3000);
		final got = Bytes.alloc(32);
		final n = NET.ReadFromStreamSocket(accepted, got, 32);
		check("read", n == 7 && got.getString(0, 7) == "merhaba");
		NET.DestroyStreamSocket(client);
		NET.DestroyStreamSocket(accepted);
		NET.DestroyServer(server);
		NET.UnrefAddress(address);
		NET.Quit();
	}

	#if !no_shadercross
	static function shadercross() {
		check("shadercross init", ShaderCross.Init());
		final hlsl = new HLSL_Info();
		hlsl.source = "cbuffer U : register(b0, space3) { float4 tint; }; float4 main(float2 uv : TEXCOORD0) : SV_Target0 { return tint * uv.x; }";
		hlsl.entrypoint = "main";
		hlsl.shader_stage = ShaderStage.FRAGMENT;
		final size = new SizeRef();
		final spirv = ShaderCross.CompileSPIRVFromHLSL(hlsl, size);
		check("hlsl to spir-v", spirv != null && spirv.getI32(0) == 0x07230203);
		if (spirv == null) return;
		final info = new SPIRV_Info();
		info.bytecode = spirv.as(new UInt8Ref(0));
		info.bytecode_size = size.value;
		info.entrypoint = "main";
		info.shader_stage = ShaderStage.FRAGMENT;
		final msl = ShaderCross.TranspileMSLFromSPIRV(info);
		check("spir-v to msl", msl != null && msl.asString().indexOf("fragment ") >= 0);
		SDL.free(msl);
		final meta = ShaderCross.ReflectGraphicsSPIRV(info.bytecode, size.value, 0);
		check("reflect", meta != null && meta.resource_info.num_uniform_buffers == 1 && meta.num_inputs == 1);
		SDL.free(meta);
		SDL.free(spirv);
		ShaderCross.Quit();
	}
	#end
}
