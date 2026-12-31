package sdl3._native;

import haxe.Int64;
import sdl3.Ptr;
import sys.thread.Mutex;

/** Keeps the closures that SDL may still call, see native/hxsdl3_slot.h. **/
class Callbacks {
	static final mutex = new Mutex();

	/** Registrations that a later call replaces, by function and object. **/
	static final keyed = new Map<String, Ptr>();

	static final watches:Array<Watch> = [];

	/** `null` when there is no closure at all. `final_` has a bit for each closure that ends the slot. **/
	public static function slot(closures:Array<Dynamic>, final_:Int, untilZero = false):Ptr {
		var any = false;
		for (c in closures) if (c != null) any = true;
		if (!any) return null;
		final slot = Memory.slotCreate(closures.length, final_, untilZero);
		for (i in 0...closures.length) Memory.slotSet(slot, i, closures[i]);
		return slot;
	}

	public static function release(slot:Ptr):Void
		if (slot != null) Memory.slotRelease(slot);

	public static function replace(key:String, slot:Ptr):Void {
		mutex.acquire();
		final old = keyed.get(key);
		if (slot == null) keyed.remove(key) else keyed.set(key, slot);
		mutex.release();
		release(old);
	}

	public static function watch(key:String, closure:Dynamic, slot:Ptr):Void {
		mutex.acquire();
		watches.push({key: key, closure: closure, slot: slot});
		mutex.release();
	}

	/** Finds the slot of an earlier `watch` and forgets it. **/
	public static function unwatch(key:String, closure:Dynamic):Ptr {
		mutex.acquire();
		var slot:Ptr = null;
		for (w in watches)
			if (w.key == key && Reflect.compareMethods(w.closure, closure)) {
				slot = w.slot;
				watches.remove(w);
				break;
			}
		mutex.release();
		return slot;
	}

	public static function id(object:Ptr):String
		return object == null ? "" : hex(Memory.address(object));

	/** An id that is a number and not a pointer, such as an AudioDeviceID, in the form `id` takes. **/
	public static inline function number(id:Int):Ptr
		return Memory.add(null, id);

	static function hex(v:Int64):String
		return StringTools.hex(v.high) + "." + StringTools.hex(v.low);
}

private typedef Watch = {key:String, closure:Dynamic, slot:Ptr};

/** One SDL timer. The closure may already have ended when AddTimer returns. **/
class Timer {
	static final mutex = new Mutex();
	static final running = new Map<Int, Timer>();

	var id = 0;
	var ended = false;
	var slot:Ptr;

	public function new() {}

	public function start(closure:Dynamic):Ptr
		return slot = Callbacks.slot([closure], 0, true);

	/** Passes on what the closure returned: the next interval, or 0 to end the timer. **/
	public overload extern inline function next(interval:Int):Int {
		if (interval == 0) end();
		return interval;
	}

	public overload extern inline function next(interval:I64):I64 {
		if (Convert.fromNative64(interval) == 0) end();
		return interval;
	}

	function end():Void {
		mutex.acquire();
		ended = true;
		if (id != 0) running.remove(id);
		mutex.release();
	}

	public function started(id:Int):Void {
		mutex.acquire();
		this.id = id;
		if (id != 0 && !ended) running.set(id, this);
		mutex.release();
		if (id == 0) Callbacks.release(slot);
	}

	public static function removed(id:Int):Void {
		mutex.acquire();
		final timer = running.get(id);
		running.remove(id);
		mutex.release();
		if (timer != null) Callbacks.release(timer.slot);
	}
}
