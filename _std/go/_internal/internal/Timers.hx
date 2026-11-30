package go._internal.internal;

private class TimerState {
	public var timer:Null<haxe.Timer> = null;
	public var period:Float = 0;
	public var fire:Void->Void;

	public function new(fire) {
		this.fire = fire;
	}
}

// Go's runtime owns the timer heap; here every Go timer maps to a haxe.Timer
// keyed by the Go Timer object, since its struct has no room for that state.
class Timers {
	static final states = new haxe.ds.ObjectMap<{}, TimerState>();

	public static function start(key:{}, delay:Float, period:Float, fire:Void->Void) {
		final state = new TimerState(fire);
		states.set(key, state);
		schedule(state, delay, period);
	}

	public static function stop(key:{}):Bool {
		final state = states.get(key);
		if (state == null || state.timer == null)
			return false;
		state.timer.stop();
		state.timer = null;
		return true;
	}

	public static function reset(key:{}, delay:Float, period:Float):Bool {
		final state = states.get(key);
		if (state == null)
			return false;
		final active = stop(key);
		schedule(state, delay, period);
		return active;
	}

	static function schedule(state:TimerState, delay:Float, period:Float) {
		state.period = period;
		final ms = Std.int(Math.max(0, Math.min(delay, 2147483647))) + 1;
		final timer = new haxe.Timer(ms);
		state.timer = timer;
		timer.run = () -> {
			timer.stop();
			if (state.timer != timer)
				return;
			state.timer = null;
			if (state.period > 0)
				schedule(state, state.period, state.period);
			go.Go.routine(state.fire);
		};
	}
}
