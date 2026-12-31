import haxe.io.Bytes;
import sdl3.*;
import Test.check;

/** Structs, pointers and strings have to survive collections, also ones that other threads start.
	HXSDL3_STRESS sets the number of rounds. **/
class Stress {
	static final rounds = Sys.getEnv("HXSDL3_STRESS") == null ? 40 : Std.parseInt(Sys.getEnv("HXSDL3_STRESS"));

	public static function run() {
		check("stress", work(1, rounds) == 0);

		// The same on SDL's threads, with timers and audio callbacks that allocate meanwhile.
		final ticks = new AtomicInt(), sounds = new AtomicInt(), wrong = new AtomicInt();
		final timers = [for (i in 1...4) SDL.AddTimer(i, (id, interval) -> {
			if (!valid(make(i * 1000), i * 1000)) SDL.AddAtomicInt(wrong, 1);
			SDL.AddAtomicInt(ticks, 1);
			return interval;
		})];
		final spec = new AudioSpec();
		spec.format = AudioFormat.F32LE; spec.channels = 2; spec.freq = 48000;
		final stream = SDL.OpenAudioDeviceStream(SDL.AUDIO_DEVICE_DEFAULT_PLAYBACK, spec, (stream, additional, total) -> {
			if (!valid(make(additional), additional)) SDL.AddAtomicInt(wrong, 1);
			SDL.PutAudioStreamData(stream, new FloatRef(additional >> 2), additional);
			SDL.AddAtomicInt(sounds, 1);
		});
		SDL.ResumeAudioStreamDevice(stream);
		final threads = [for (i in 0...3) SDL.CreateThread(() -> work(i * 100000, rounds >> 1), 'stress $i')];
		// These take the locks that the callbacks run under.
		final end = SDL.GetTicks() + 300;
		while (SDL.GetTicks() < end) {
			SDL.GetAudioStreamQueued(stream);
			SDL.LockAudioStream(stream);
			SDL.UnlockAudioStream(stream);
			new Rect(100);
		}
		final status = new Int32Ref();
		var bad = 0;
		for (t in threads) { SDL.WaitThread(t, status); bad += status.value; }
		for (id in timers) SDL.RemoveTimer(id);
		SDL.DestroyAudioStream(stream);
		check("stress on threads", bad == 0);
		check("stress in timers", SDL.GetAtomicInt(ticks) > 0);
		check("stress in audio callbacks", SDL.GetAtomicInt(sounds) > 0);
		check("damaged structs in callbacks", SDL.GetAtomicInt(wrong) == 0);
	}

	/** The number of damaged structs. **/
	static function work(seed:Int, rounds:Int):Int {
		final live = [];
		var bad = 0, n = seed;
		for (round in 0...rounds) {
			for (_ in 0...50) {
				final info = make(n);
				if (live.length < 200) live.push({info: info, n: n}) else {
					final at = n % 200;
					if (!valid(live[at].info, live[at].n)) bad++;
					live[at] = {info: info, n: n};
				}
				n++;
			}
			if (!SDL.SetHint('HXSDL3_STRESS_$seed', 'ğ$n') || SDL.GetHint('HXSDL3_STRESS_$seed') != 'ğ$n') bad++;
			#if hl hl.Gc.major(); #else cpp.vm.Gc.run(round % 2 == 0); #end
			for (_ in 0...200) { new Rect(16); Bytes.alloc(100).fill(0, 100, 0xEE); }
		}
		for (l in live) if (!valid(l.info, l.n)) bad++;
		return bad;
	}

	/** Everything below the returned struct is only reachable through its native pointers. **/
	static function make(n:Int):GPUGraphicsPipelineCreateInfo {
		final info = new GPUGraphicsPipelineCreateInfo(2);
		final input = info.at(1).vertex_input_state;
		final attributes = new GPUVertexAttribute(4);
		for (i in 0...4) attributes.at(i).offset = n + i;
		input.vertex_attributes = attributes.at(2);
		final shader = new GPUShaderCreateInfo();
		shader.entrypoint = 'main ğ $n';
		final code = Bytes.alloc(64);
		code.fill(0, 64, n & 0xFF);
		shader.code = Mem.ofBytes(code).as(new UInt8Ref(0));
		input.vertex_buffer_descriptions = shader.as(new GPUVertexBufferDescription(0));
		return info;
	}

	static function valid(info:GPUGraphicsPipelineCreateInfo, n:Int):Bool {
		final input = info.at(1).vertex_input_state;
		final shader = input.vertex_buffer_descriptions.as(new GPUShaderCreateInfo(0));
		final attributes = input.vertex_attributes;
		return attributes.offset == n + 2 && attributes.at(1).offset == n + 3 && attributes.at(-2).offset == n
			&& shader.entrypoint == 'main ğ $n' && shader.code.get(0) == n & 0xFF && shader.code.get(63) == n & 0xFF;
	}
}
