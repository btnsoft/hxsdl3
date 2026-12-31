package sdl3._native;

import haxe.Int64;
import sdl3.Ptr;

/** Strings and 64-bit integers, between Haxe and the C glue. **/
class Convert {
	#if hl
	public static function toUtf8(s:Null<String>):Ptr
		return s == null ? null : @:privateAccess s.toUtf8();

	public static function fromUtf8(p:Ptr):Null<String>
		return p == null ? null : @:privateAccess String.fromUTF8(p);

	public static inline function toNative64(v:Int64):hl.I64
		return ((v.high : hl.I64) << 32) | (((v.low : hl.I64) << 32) >>> 32);

	public static inline function fromNative64(v:hl.I64):Int64
		return Int64.make((v >> 32).toInt(), v.toInt());
	#else
	public static inline function toUtf8(s:Null<String>):Ptr
		return Memory.toUtf8(s);

	public static inline function fromUtf8(p:Ptr):Null<String>
		return Memory.fromUtf8(p);

	public static inline function toNative64(v:Int64):cpp.Int64
		return cast v;

	public static inline function fromNative64(v:cpp.Int64):Int64
		return cast v;
	#end

	/** For strings that SDL allocated for the caller. **/
	public static function takeUtf8(p:Ptr):Null<String> {
		final s = fromUtf8(p);
		Native.free(p);
		return s;
	}
}
