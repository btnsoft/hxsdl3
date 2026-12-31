package sdl3;

/** C `float *`: an out parameter, or an array when `count` is more than one. **/
class FloatRef extends Mem {
	public var value(get, set):Float;

	inline function get_value():Float return getF32(0);
	inline function set_value(v:Float):Float { setF32(0, v); return v; }

	public function new(count = 1) super(count * 4);

	public inline function get(index:Int):Float return getF32(index * 4);
	public inline function set(index:Int, v:Float):Void setF32(index * 4, v);
	/** A new array holding a copy of `values`. **/
	public static function of(values:Array<Float>):FloatRef {
		final out = new FloatRef(values.length);
		for (i in 0...values.length) out.set(i, values[i]);
		return out;
	}
}
