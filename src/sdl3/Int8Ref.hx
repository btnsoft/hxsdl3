package sdl3;

/** C `Sint8 *`: an out parameter, or an array when `count` is more than one. **/
class Int8Ref extends Mem {
	public var value(get, set):Int;

	inline function get_value():Int return getS8(0);
	inline function set_value(v:Int):Int { setS8(0, v); return v; }

	public function new(count = 1) super(count * 1);

	public inline function get(index:Int):Int return getS8(index * 1);
	public inline function set(index:Int, v:Int):Void setS8(index * 1, v);
	/** A new array holding a copy of `values`. **/
	public static function of(values:Array<Int>):Int8Ref {
		final out = new Int8Ref(values.length);
		for (i in 0...values.length) out.set(i, values[i]);
		return out;
	}
}
