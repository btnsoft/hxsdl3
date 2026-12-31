package sdl3;

/** C `Uint16 *`: an out parameter, or an array when `count` is more than one. **/
class UInt16Ref extends Mem {
	public var value(get, set):Int;

	inline function get_value():Int return getU16(0);
	inline function set_value(v:Int):Int { setU16(0, v); return v; }

	public function new(count = 1) super(count * 2);

	public inline function get(index:Int):Int return getU16(index * 2);
	public inline function set(index:Int, v:Int):Void setU16(index * 2, v);
	/** A new array holding a copy of `values`. **/
	public static function of(values:Array<Int>):UInt16Ref {
		final out = new UInt16Ref(values.length);
		for (i in 0...values.length) out.set(i, values[i]);
		return out;
	}
}
