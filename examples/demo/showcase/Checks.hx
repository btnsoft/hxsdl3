import sdl3.SDL;

enum State {
	WAITING;

	/** Works. **/
	GOOD;

	/** This computer does not have it, which is fine. **/
	MISSING;

	/** Starts with a key. **/
	KEY(name:String);

	/** Does not work. **/
	BAD;
}

typedef Check = {library:String, name:String, state:State, detail:String};

/** The features that the scene uses, and whether they work here. **/
class Checks {
	public static final all:Array<Check> = [];

	public static function find(name:String):Check {
		for (check in all)
			if (check.name == name) return check;
		throw 'no check $name';
	}

	public static function expect(library:String, names:Array<String>)
		for (name in names) all.push({library: library, name: name, state: WAITING, detail: ""});

	public static function key(library:String, name:String, key:String)
		all.push({library: library, name: name, state: KEY(key), detail: ""});

	/** Remembers a result. What was bad once stays bad. **/
	public static function set(name:String, ok:Bool, detail = "") {
		final check = find(name);
		if (check.state == BAD) return;
		check.state = ok ? GOOD : BAD;
		check.detail = ok || detail != "" ? detail : SDL.GetError();
		if (!ok) SDL.Log('$name does not work: ${check.detail}');
	}

	public static function missing(name:String, why:String) {
		final check = find(name);
		if (check.state != WAITING) return;
		check.state = MISSING;
		check.detail = why;
	}

	public static function count(state:State):Int
		return Lambda.count(all, check -> check.state.equals(state));

	/** Prints the list. Returns false when something does not work or was never reached. **/
	public static function report():Bool {
		for (check in all) {
			final state = switch (check.state) {
				case WAITING: "NOT REACHED";
				case GOOD: "ok";
				case MISSING: "not here";
				case KEY(name): 'press $name';
				case BAD: "DOES NOT WORK";
			}
			Sys.println(StringTools.rpad(check.library, " ", 14) + StringTools.rpad(check.name, " ", 24) + state
				+ (check.detail == "" ? "" : ' (${check.detail})'));
		}
		return count(BAD) == 0 && count(WAITING) == 0;
	}
}
