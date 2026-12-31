package sdl3;

/** C `Uint8 *`: an out parameter, or an array when `count` is more than one. **/
class UInt8Ref extends Mem {
	public var value(get, set):Int;

	inline function get_value():Int return getU8(0);
	inline function set_value(v:Int):Int { setU8(0, v); return v; }

	public function new(count = 1) super(count * 1);

	public inline function get(index:Int):Int return getU8(index * 1);
	public inline function set(index:Int, v:Int):Void setU8(index * 1, v);
	/** A new array holding a copy of `values`. **/
	public static function of(values:Array<Int>):UInt8Ref {
		final out = new UInt8Ref(values.length);
		for (i in 0...values.length) out.set(i, values[i]);
		return out;
	}
}
