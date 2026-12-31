import haxe.macro.Context;
import haxe.macro.Expr;

class Compiles {
	/** Whether the compiler takes this code. It does not run. **/
	public static macro function that(code:Expr):Expr {
		final fine = try {
			Context.typeof(code);
			true;
		} catch (_) false;
		return macro $v{fine};
	}
}
