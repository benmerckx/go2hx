package go._internal.internal;

// unique.Make's canonical values: Go keys a map per type through the
// runtime's type descriptors; here a struct compares through its typed
// interface value (__underlying__), anything else directly. A linear list:
// programs make few handles (net/netip's zones).
class Unique {
	static final entries:Array<{key:Dynamic, pointer:Dynamic}> = [];
	#if target.threaded
	static final mutex = new sys.thread.Mutex();
	#end

	public static function canonical<T>(value:T):go.Pointer<T> {
		final key = keyOf(value);
		#if target.threaded
		mutex.acquire();
		#end
		try {
			final pointer = find(key) ?? {
				final pointer = go.Go.pointer(value);
				entries.push({key: key, pointer: pointer});
				pointer;
			};
			#if target.threaded
			mutex.release();
			#end
			return pointer;
		} catch (e:haxe.Exception) {
			#if target.threaded
			mutex.release();
			#end
			throw e;
		}
	}

	static function find(key:Dynamic):Null<Dynamic> {
		for (entry in entries)
			if (same(entry.key, key))
				return entry.pointer;
		return null;
	}

	static function keyOf(value:Dynamic):Dynamic {
		return try (value : Dynamic).__underlying__() catch (_) value;
	}

	static function same(a:Dynamic, b:Dynamic):Bool {
		if (Std.isOfType(a, go.AnyInterface.AnyInterfaceData) && Std.isOfType(b, go.AnyInterface.AnyInterfaceData))
			return (a : go.AnyInterface) == (b : go.AnyInterface);
		// (basic values: a string is not compared by reference)
		return a == b || a != null && b != null && std.Type.typeof(a).equals(std.Type.typeof(b)) && Std.string(a) == Std.string(b);
	}
}
