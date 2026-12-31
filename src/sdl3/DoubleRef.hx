package sdl3;

/** C `double *`: an out parameter, or an array when `count` is more than one. **/
class DoubleRef extends Mem {
	public var value(get, set):Float;

	inline function get_value():Float return getF64(0);
	inline function set_value(v:Float):Float { setF64(0, v); return v; }

	public function new(count = 1) super(count * 8);

	public inline function get(index:Int):Float return getF64(index * 8);
	public inline function set(index:Int, v:Float):Void setF64(index * 8, v);
	/** A new array holding a copy of `values`. **/
	public static function of(values:Array<Float>):DoubleRef {
		final out = new DoubleRef(values.length);
		for (i in 0...values.length) out.set(i, values[i]);
		return out;
	}
}
