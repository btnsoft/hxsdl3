package sdl3;

/** C `int *` and `Uint32 *`: an out parameter, or an array when `count` is more than one. **/
class Int32Ref extends Mem {
	public var value(get, set):Int;

	inline function get_value():Int return getI32(0);
	inline function set_value(v:Int):Int { setI32(0, v); return v; }

	public function new(count = 1) super(count * 4);

	public inline function get(index:Int):Int return getI32(index * 4);
	public inline function set(index:Int, v:Int):Void setI32(index * 4, v);
	/** A new array holding a copy of `values`. **/
	public static function of(values:Array<Int>):Int32Ref {
		final out = new Int32Ref(values.length);
		for (i in 0...values.length) out.set(i, values[i]);
		return out;
	}
}
