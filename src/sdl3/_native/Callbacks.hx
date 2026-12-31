package sdl3._native;

import haxe.Int64;
import sdl3.Ptr;
import sys.thread.Mutex;

/** Keeps the closures that SDL may still call, see native/hxsdl3_slot.h. **/
class Callbacks {
	static final mutex = new Mutex();

	/** Registrations that a later call replaces, by function and object. **/
	static final keyed = new Map<String, Keyed>();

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

	/** `slot` becomes what SDL calls for `object`. When `owner` is destroyed, SDL destroys the object with it. **/
	public static function replace(name:String, object:Ptr, slot:Ptr, owner:Ptr = null):Void {
		final key = '$name:${id(object)}';
		mutex.acquire();
		final old = keyed.get(key);
		if (slot == null) keyed.remove(key) else keyed.set(key, {name: name, object: object, slot: slot, owner: id(owner)});
		mutex.release();
		if (old != null) release(old.slot);
	}

	/** SDL destroyed this object, and everything that belonged to it. **/
	public static function destroyed(owner:Ptr):Void
		if (owner != null) {
			final wanted = id(owner);
			drop(k -> k.owner == wanted, _ -> false);
		}

	/** Ends the closures of a whole library that was shut down. **/
	public static function dropAll(prefix:String):Void
		drop(k -> StringTools.startsWith(k.name, prefix), _ -> false);

	@:allow(sdl3._native.Ending) static function drop(isKeyedGone:Keyed -> Bool, isWatchGone:Watch -> Bool):Void {
		final slots = [];
		mutex.acquire();
		for (key in [for (key => k in keyed) if (isKeyedGone(k)) key]) {
			slots.push(keyed.get(key).slot);
			keyed.remove(key);
		}
		for (w in watches.filter(isWatchGone)) {
			slots.push(w.slot);
			watches.remove(w);
		}
		mutex.release();
		for (slot in slots) release(slot);
	}

	@:allow(sdl3._native.Ending) static function objects(names:Array<String>):Array<Ptr> {
		mutex.acquire();
		final out = [for (k in keyed) if (names.contains(k.name)) k.object];
		mutex.release();
		return out;
	}

	/** The tray that an entry is in, also when it is in a menu inside a menu. **/
	public static function tray(entry:sdl3.TrayEntry):Ptr {
		while (entry.ptr != null) {
			final menu = sdl3.SDL.GetTrayEntryParent(entry);
			final tray = sdl3.SDL.GetTrayMenuParentTray(menu);
			if (tray.ptr != null) return tray.ptr;
			entry = sdl3.SDL.GetTrayMenuParentEntry(menu);
		}
		return null;
	}

	/** Comes before the call to SDL, which may already call the closure, and that may remove itself. **/
	public static function watch(key:String, closure:Dynamic, slot:Ptr):Void {
		if (slot == null) return;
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

	/** SDL did not take this one. **/
	public static function forget(slot:Ptr):Void
		if (slot != null) {
			final wanted = id(slot);
			drop(_ -> false, w -> id(w.slot) == wanted);
		}

	public static function id(object:Ptr):String
		return object == null ? "" : hex(Memory.address(object));

	/** An id that is a number and not a pointer, such as an AudioDeviceID, in the form `id` takes. **/
	public static inline function number(id:Int):Ptr
		return Memory.add(null, id);

	static function hex(v:Int64):String
		return StringTools.hex(v.high) + "." + StringTools.hex(v.low);
}

private typedef Keyed = {name:String, object:Ptr, slot:Ptr, owner:String};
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

	/** SDL stopped all timers. **/
	public static function quit():Void {
		mutex.acquire();
		final all = [for (timer in running) timer];
		running.clear();
		mutex.release();
		for (timer in all) Callbacks.release(timer.slot);
	}

	public static function removed(id:Int):Void {
		mutex.acquire();
		final timer = running.get(id);
		running.remove(id);
		mutex.release();
		if (timer != null) Callbacks.release(timer.slot);
	}
}
