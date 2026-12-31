package sdl3;

/** Argument type for C `void *`: accepts `Mem`, any SDL struct and `haxe.io.Bytes`. **/
@:forward
abstract Data(Mem) from Mem to Mem {
	@:from static inline function fromBytes(bytes:haxe.io.Bytes):Data
		return Mem.ofBytes(bytes);

	/** The pointer of a handle: `window.ptr`. **/
	@:from static inline function fromPtr(ptr:Ptr):Data
		return cast Mem.wrap(new Mem(0), ptr);
}
