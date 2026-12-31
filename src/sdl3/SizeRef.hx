package sdl3;

/** C `size_t *`: an out parameter, or an array when `count` is more than one. **/
class SizeRef extends Mem {
	static var STRIDE(get, never):Int;
	static inline function get_STRIDE():Int return sdl3._native.Memory.pick(8, 4, 4);

	public var value(get, set):haxe.Int64;

	inline function get_value():haxe.Int64 return getSize(0);
	inline function set_value(v:haxe.Int64):haxe.Int64 { setSize(0, v); return v; }

	public function new(count = 1) super(count * STRIDE);

	public inline function get(index:Int):haxe.Int64 return getSize(index * STRIDE);
	public inline function set(index:Int, v:haxe.Int64):Void setSize(index * STRIDE, v);
	/** A new array holding a copy of `values`. **/
	public static function of(values:Array<haxe.Int64>):SizeRef {
		final out = new SizeRef(values.length);
		for (i in 0...values.length) out.set(i, values[i]);
		return out;
	}
}
