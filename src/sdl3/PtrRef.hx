package sdl3;

/** C `T **`: an out parameter, or an array when `count` is more than one. **/
class PtrRef extends Mem {
	public var value(get, set):Ptr;

	inline function get_value():Ptr return getPtr(0);
	inline function set_value(v:Ptr):Ptr { setPtr(0, v); return v; }

	public function new(count = 1) super(count * 8);

	public inline function get(index:Int):Ptr return getPtr(index * 8);
	public inline function set(index:Int, v:Ptr):Void setPtr(index * 8, v);
	/** A new array holding a copy of `values`. **/
	public static function of(values:Array<Ptr>):PtrRef {
		final out = new PtrRef(values.length);
		for (i in 0...values.length) out.set(i, values[i]);
		return out;
	}
}
