package sdl3;

/** Argument type for C `void *`: accepts `Mem`, any SDL struct and `haxe.io.Bytes`. **/
@:forward
abstract Data(Mem) from Mem to Mem {
	@:from static inline function fromBytes(bytes:haxe.io.Bytes):Data
		return Mem.ofBytes(bytes);
}
