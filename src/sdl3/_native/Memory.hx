package sdl3._native;

import sdl3.Ptr;

#if hl
class Memory {
	public static inline function alloc(size:Int):Ptr {
		final b = new hl.Bytes(size);
		b.fill(0, size, 0);
		return b;
	}

	public static inline function add(p:Ptr, at:Int):Ptr return at == 0 ? p : p.offset(at);
	public static inline function copy(to:Ptr, from:Ptr, size:Int):Void to.blit(0, from, 0, size);
	public static inline function getU8(p:Ptr, at:Int):Int return p.getUI8(at);
	public static inline function setU8(p:Ptr, at:Int, v:Int):Void p.setUI8(at, v);
	public static inline function getU16(p:Ptr, at:Int):Int return p.getUI16(at);
	public static inline function setU16(p:Ptr, at:Int, v:Int):Void p.setUI16(at, v);
	public static inline function getI32(p:Ptr, at:Int):Int return p.getI32(at);
	public static inline function setI32(p:Ptr, at:Int, v:Int):Void p.setI32(at, v);
	public static inline function getF32(p:Ptr, at:Int):Float return p.getF32(at);
	public static inline function setF32(p:Ptr, at:Int, v:Float):Void p.setF32(at, v);
	public static inline function getF64(p:Ptr, at:Int):Float return p.getF64(at);
	public static inline function setF64(p:Ptr, at:Int, v:Float):Void p.setF64(at, v);
	public static inline function getSize(p:Ptr, at:Int):haxe.Int64 return haxe.Int64.make(p.getI32(at + 4), p.getI32(at));
	public static inline function setSize(p:Ptr, at:Int, v:haxe.Int64):Void { p.setI32(at, v.low); p.setI32(at + 4, v.high); }
	public static inline function address(p:Ptr):haxe.Int64 return p.address();
	/** Holds `v` until here. HashLink finds the memory that a C function got on its stack, but only the object
		knows what else that memory points to. **/
	public static overload extern inline function keep(v:Mem):Void keepObject(v);
	public static overload extern inline function keep(v:Ptr):Void {}
	@:hlNative("hxsdl3", "keep") static function keepObject(v:Dynamic):Void {}
	/** HashLink programs are 64-bit. **/
	public static inline function pick(wide:Int, narrow:Int, x86:Int):Int return wide;
	@:hlNative("hxsdl3", "slot_create") public static function slotCreate(count:Int, final_:Int, untilZero:Bool):Ptr return null;
	@:hlNative("hxsdl3", "slot_set") public static function slotSet(slot:Ptr, index:Int, closure:Dynamic):Void {}
	@:hlNative("hxsdl3", "slot_release") public static function slotRelease(slot:Ptr):Void {}
	@:hlNative("hxsdl3", "mem_get_ptr") public static function getPtr(p:Ptr, at:Int):Ptr return null;
	@:hlNative("hxsdl3", "mem_set_ptr") public static function setPtr(p:Ptr, at:Int, v:Ptr):Void {}
}
#else
@:include("hxsdl3.h")
extern class Memory {
	@:native("hxsdl_mem_alloc") static function alloc(size:Int):Ptr;
	@:native("hxsdl_mem_free") static function free(p:Ptr):Void;
	@:native("hxsdl_mem_add") static function add(p:Ptr, at:Int):Ptr;
	@:native("hxsdl_mem_copy") static function copy(to:Ptr, from:Ptr, size:Int):Void;
	@:native("hxsdl_mem_get_u8") static function getU8(p:Ptr, at:Int):Int;
	@:native("hxsdl_mem_set_u8") static function setU8(p:Ptr, at:Int, v:Int):Void;
	@:native("hxsdl_mem_get_u16") static function getU16(p:Ptr, at:Int):Int;
	@:native("hxsdl_mem_set_u16") static function setU16(p:Ptr, at:Int, v:Int):Void;
	@:native("hxsdl_mem_get_i32") static function getI32(p:Ptr, at:Int):Int;
	@:native("hxsdl_mem_set_i32") static function setI32(p:Ptr, at:Int, v:Int):Void;
	@:native("hxsdl_mem_get_f32") static function getF32(p:Ptr, at:Int):Float;
	@:native("hxsdl_mem_set_f32") static function setF32(p:Ptr, at:Int, v:Float):Void;
	@:native("hxsdl_mem_get_f64") static function getF64(p:Ptr, at:Int):Float;
	@:native("hxsdl_mem_set_f64") static function setF64(p:Ptr, at:Int, v:Float):Void;
	@:native("hxsdl_mem_get_ptr") static function getPtr(p:Ptr, at:Int):Ptr;
	@:native("hxsdl_mem_set_ptr") static function setPtr(p:Ptr, at:Int, v:Ptr):Void;
	@:native("hxsdl_mem_get_size") static function getSize(p:Ptr, at:Int):cpp.Int64;
	@:native("hxsdl_mem_set_size") static function setSize(p:Ptr, at:Int, v:cpp.Int64):Void;
	@:native("hxsdl_mem_address") static function address(p:Ptr):cpp.Int64;
	@:native("hxsdl_keep") overload static function keep(v:Dynamic):Void;
	@:native("hxsdl_keep_pointer") overload static function keep(v:Ptr):Void;
	@:native("HXSDL_PICK") static function pick(wide:Int, narrow:Int, x86:Int):Int;
	@:native("hxsdl3_slot_create") static function slotCreate(count:Int, final_:Int, untilZero:Bool):Ptr;
	@:native("hxsdl3_slot_set") static function slotSet(slot:Ptr, index:Int, closure:Dynamic):Void;
	@:native("hxsdl3_slot_release") static function slotRelease(slot:Ptr):Void;
	@:native("hxsdl_mem_of_array") static function ofArray(a:haxe.io.BytesData):Ptr;
	@:native("hxsdl_to_utf8") static function toUtf8(s:String):Ptr;
	@:native("hxsdl_from_utf8") static function fromUtf8(p:Ptr):String;
}
#end
