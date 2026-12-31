package sdl3;

/** C `Sint64 *`, `Uint64 *` and `size_t *`: an out parameter, or an array when `count` is more than one. **/
class Int64Ref extends Mem {
	public var value(get, set):haxe.Int64;

	inline function get_value():haxe.Int64 return getI64(0);
	inline function set_value(v:haxe.Int64):haxe.Int64 { setI64(0, v); return v; }

	public function new(count = 1) super(count * 8);

	public inline function get(index:Int):haxe.Int64 return getI64(index * 8);
	public inline function set(index:Int, v:haxe.Int64):Void setI64(index * 8, v);
	/** A new array holding a copy of `values`. **/
	public static function of(values:Array<haxe.Int64>):Int64Ref {
		final out = new Int64Ref(values.length);
		for (i in 0...values.length) out.set(i, values[i]);
		return out;
	}
}
