package sdl3;

/** C `T **`: an out parameter, or an array when `count` is more than one. **/
class PtrRef extends Mem {
	static var STRIDE(get, never):Int;
	static inline function get_STRIDE():Int return sdl3._native.Memory.pick(8, 4, 4);

	public var value(get, set):Ptr;

	inline function get_value():Ptr return getPtr(0);
	inline function set_value(v:Ptr):Ptr { setPtr(0, v); return v; }

	public function new(count = 1) super(count * STRIDE);

	public inline function get(index:Int):Ptr return getPtr(index * STRIDE);
	public inline function set(index:Int, v:Ptr):Void setPtr(index * STRIDE, v);
	/** The element at `index`, read as a C string. **/
	public function string(index:Int):Null<String> return getString(index * STRIDE);
	/** The strings of an array that ends with `NULL`, such as the files of a dialog. **/
	public function strings():Array<String> {
		final out = [];
		var i = 0;
		while (get(i) != null) out.push(string(i++));
		return out;
	}
	/** A new array of C strings, ending with `NULL`. **/
	public static function ofStrings(values:Array<String>):PtrRef {
		final out = new PtrRef(values.length + 1);
		for (i in 0...values.length) out.setString(i * STRIDE, values[i]);
		return out;
	}
	/** A new array holding a copy of `values`. **/
	public static function of(values:Array<Ptr>):PtrRef {
		final out = new PtrRef(values.length);
		for (i in 0...values.length) out.set(i, values[i]);
		return out;
	}
}
