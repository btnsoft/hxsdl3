package sdl3;

import haxe.Int64;
import sdl3._native.Convert;
import sdl3._native.Memory;

/**
	A block of native memory, and the base class of every SDL struct.

	Memory allocated here is zeroed and is freed by the garbage collector. Memory that came
	from SDL (see `wrap`) still belongs to SDL. Offsets are in bytes and are not checked.
**/
class Mem {
	public var ptr(default, null):Ptr;

	/** The allocation this is a part of. Holding it keeps the memory alive. **/
	var _root:Mem;

	/** Byte offset from the start of `_root`. **/
	var _offset:Int = 0;

	/** The memory this object allocated itself. `ptr` may be changed to show other memory later, but parts of this one
		may still be in use, so it lives as long as the object. **/
	var _owned:Ptr;

	/** Objects whose memory is pointed to from this allocation, by offset. **/
	var _kept:Map<Int, Mem>;

	public function new(size:Int) {
		_root = this;
		if (size > 0) {
			ptr = _owned = Memory.alloc(size);
			#if cpp
			cpp.vm.Gc.setFinalizer(this, cpp.Function.fromStaticFunction(release));
			#end
		}
	}

	#if cpp
	static function release(mem:Mem):Void
		Memory.free(mem._owned);
	#end

	/** Points `target` at memory owned by someone else. `null` stays `null`. **/
	public static function wrap<M:Mem>(target:M, address:Ptr):Null<M> {
		if (address == null) return null;
		target.ptr = address;
		target._root = target;
		target._offset = 0;
		return target;
	}

	/** Shares the memory of `bytes`; nothing is copied. **/
	public static function ofBytes(bytes:haxe.io.Bytes):Mem {
		if (bytes.length == 0) return new Mem(0);
		#if hl
		return wrap(new Mem(0), bytes.getData().bytes);
		#else
		return wrap(new BytesMem(bytes), Memory.ofArray(bytes.getData()));
		#end
	}

	public static inline function address(mem:Null<Mem>):Ptr
		return mem == null ? null : mem.ptr;

	/** The memory from byte `at` on, without copying: C `memory + at`. Keeps the whole alive. **/
	public function slice(at:Int):Mem
		return view(new Mem(0), at);

	function view<M:Mem>(target:M, at:Int):M {
		target.ptr = Memory.add(ptr, at);
		target._root = _root;
		target._offset = _offset + at;
		return target;
	}

	/** The same memory seen as another type: `mem.as(new FloatRef(0))`. **/
	public function as<M:Mem>(target:M):M
		return view(target, 0);

	/** Copies `length` bytes from `source` to the start of this memory. **/
	public function copyFrom(source:Data, length:Int):Void
		Memory.copy(ptr, (source : Mem).ptr, length);

	/** Copies `length` bytes out of native memory. **/
	public function toBytes(length:Int, from = 0):haxe.io.Bytes {
		final out = haxe.io.Bytes.alloc(length);
		if (length > 0) {
			Memory.copy(ofBytes(out).ptr, Memory.add(ptr, from), length);
			Memory.keep(this);
		}
		return out;
	}

	public inline function getU8(at:Int):Int return Memory.getU8(ptr, at);
	public inline function setU8(at:Int, v:Int):Void Memory.setU8(ptr, at, v);
	public inline function getS8(at:Int):Int return (Memory.getU8(ptr, at) << 24) >> 24;
	public inline function setS8(at:Int, v:Int):Void Memory.setU8(ptr, at, v);
	public inline function getU16(at:Int):Int return Memory.getU16(ptr, at);
	public inline function setU16(at:Int, v:Int):Void Memory.setU16(ptr, at, v);
	public inline function getS16(at:Int):Int return (Memory.getU16(ptr, at) << 16) >> 16;
	public inline function setS16(at:Int, v:Int):Void Memory.setU16(ptr, at, v);
	public inline function getI32(at:Int):Int return Memory.getI32(ptr, at);
	public inline function setI32(at:Int, v:Int):Void Memory.setI32(ptr, at, v);
	public inline function getF32(at:Int):Float return Memory.getF32(ptr, at);
	public inline function setF32(at:Int, v:Float):Void Memory.setF32(ptr, at, v);
	public inline function getF64(at:Int):Float return Memory.getF64(ptr, at);
	public inline function setF64(at:Int, v:Float):Void Memory.setF64(ptr, at, v);
	public inline function getBool(at:Int):Bool return Memory.getU8(ptr, at) != 0;
	public inline function setBool(at:Int, v:Bool):Void Memory.setU8(ptr, at, v ? 1 : 0);
	public inline function getI64(at:Int):Int64 return Int64.make(getI32(at + 4), getI32(at));
	public inline function setI64(at:Int, v:Int64):Void { setI32(at, v.low); setI32(at + 4, v.high); }
	public inline function getSize(at:Int):Int64 return Memory.getSize(ptr, at);
	public inline function setSize(at:Int, v:Int64):Void Memory.setSize(ptr, at, v);
	public inline function getPtr(at:Int):Ptr return Memory.getPtr(ptr, at);
	public inline function setPtr(at:Int, v:Ptr):Void Memory.setPtr(ptr, at, v);

	/** Stores a pointer to `v` and keeps `v` alive as long as this memory. **/
	public function setMem(at:Int, v:Null<Mem>):Void {
		setPtr(at, address(v));
		if (v != null) {
			if (_root._kept == null)
				_root._kept = [];
			_root._kept.set(_offset + at, v._root);
		} else if (_root._kept != null)
			_root._kept.remove(_offset + at);
	}

	/** Points `target` at the memory that a pointer stored at `at` points to, or returns `null`.
		What `setMem` stored there stays alive with `target`, also without this struct. **/
	public function getMem<M:Mem>(at:Int, target:M):Null<M> {
		final kept = _root._kept == null ? null : _root._kept.get(_offset + at);
		final address = getPtr(at);
		final result = wrap(target, address);
		if (kept != null && result != null) {
			target._root = kept;
			// The pointer may be to the middle, such as an element of an array.
			target._offset = Int64.sub(Memory.address(address), Memory.address(kept.ptr)).low;
		}
		return result;
	}

	/** Reads this memory itself as C text up to its `NUL`, for functions that return text as `void *`. **/
	public function asString():Null<String> {
		final text = Convert.fromUtf8(ptr);
		Memory.keep(this);
		return text;
	}

	/** Reads the C string that a `char *` stored at `at` points to. **/
	public function getString(at:Int):Null<String> {
		final text = Convert.fromUtf8(getPtr(at));
		Memory.keep(this);
		return text;
	}

	// ---- structs of callbacks that SDL calls, such as IOStreamInterface ----

	/** The closures of the interfaces in this allocation, by offset, so that every view of one has the same. **/
	var _interfaces:Map<Int, Interface>;

	function closures(count:Int):Interface {
		if (_root._interfaces == null) _root._interfaces = [];
		var all = _root._interfaces.get(_offset);
		if (all == null) _root._interfaces.set(_offset, all = {closures: [for (_ in 0...count) null], slot: null});
		return all;
	}

	function closure(count:Int, index:Int, f:Dynamic):Void {
		final all = closures(count);
		all.closures[index] = f;
		if (all.slot != null) Memory.slotSet(all.slot, index, f);
	}

	/** Gives SDL its own hold on the closures, for as long as it uses them. `final_` has a bit for the closure that SDL
		calls last, `userdata` is that field's offset, or -1. Without a closure that SDL calls last, nobody can tell when
		that ends (a TextEngine is used by all its texts), so the struct then stays forever. **/
	@:allow(sdl3) function open(count:Int, final_:Int, userdata:Int):Ptr {
		if (_root._owned == null && _root._interfaces == null) return null; // SDL's own struct
		final all = closures(count);
		if (all.slot != null) return all.slot;
		final slot = Memory.slotCreate(count + 1, final_, false);
		for (i in 0...count) Memory.slotSet(slot, i, all.closures[i]);
		if (final_ == 0) {
			Memory.slotSet(slot, count, this);
			all.slot = slot;
		}
		if (userdata >= 0) setPtr(userdata, slot);
		return slot;
	}

	/** Stores a pointer to a UTF-8 copy of `v`. **/
	public function setString(at:Int, v:Null<String>):Void
		setMem(at, v == null ? null : ofBytes(haxe.io.Bytes.ofString(v + "\x00")));
}

/** `slot` is only kept here when it stays forever. **/
private typedef Interface = {closures:Array<Dynamic>, slot:Ptr};

#if cpp
private class BytesMem extends Mem {
	final bytes:haxe.io.Bytes;

	public function new(bytes:haxe.io.Bytes) {
		super(0);
		this.bytes = bytes;
	}
}
#end
