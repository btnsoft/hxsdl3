package sdl3;

/** C `Sint16 *`: an out parameter, or an array when `count` is more than one. **/
class Int16Ref extends Mem {
	public var value(get, set):Int;

	inline function get_value():Int return getS16(0);
	inline function set_value(v:Int):Int { setS16(0, v); return v; }

	public function new(count = 1) super(count * 2);

	public inline function get(index:Int):Int return getS16(index * 2);
	public inline function set(index:Int, v:Int):Void setS16(index * 2, v);
	/** A new array holding a copy of `values`. **/
	public static function of(values:Array<Int>):Int16Ref {
		final out = new Int16Ref(values.length);
		for (i in 0...values.length) out.set(i, values[i]);
		return out;
	}
}
