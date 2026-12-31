package sdl3;

/** C `bool *`: an out parameter, or an array when `count` is more than one. **/
class BoolRef extends Mem {
	public var value(get, set):Bool;

	inline function get_value():Bool return getBool(0);
	inline function set_value(v:Bool):Bool { setBool(0, v); return v; }

	public function new(count = 1) super(count * 1);

	public inline function get(index:Int):Bool return getBool(index * 1);
	public inline function set(index:Int, v:Bool):Void setBool(index * 1, v);
	/** A new array holding a copy of `values`. **/
	public static function of(values:Array<Bool>):BoolRef {
		final out = new BoolRef(values.length);
		for (i in 0...values.length) out.set(i, values[i]);
		return out;
	}
}
