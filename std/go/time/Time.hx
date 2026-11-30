package go.time;

function _parseRFC3339() {
	return {_0: go._internal.time.Time_now.now(), _1: true};
}

function sleep(_d) {
	final seconds = _d.toFloat() / 1000000000;
	@:define("(sys || hxnodejs)") {
		var ticks = std.Math.floor(seconds * 100);
		while (--ticks > 0) {
			go._internal.internal.Async.tick();
			std.Sys.sleep(0.01);
		}
	}
}

function forceUSPacificForTesting() {}

// Only the Go runtime reads this channel pointer; Timers doesn't need it.
function _syncTimer(_c) {
	return null;
}

function _newTimer(_when, _period, _f, _arg, _cp) {
	final t = new go._internal.time.Time_timer.Timer(null, true);
	final delay = (_when - go._internal.time.Time__runtimenano._runtimeNano()).toFloat() / 1000000;
	go._internal.internal.Timers.start(t, delay, _period.toFloat() / 1000000, () -> _f(_arg, new go.GoUIntptr(0), (0 : go.GoInt64)));
	return t;
}

function _stopTimer(_0) {
	return go._internal.internal.Timers.stop(_0);
}

function _resetTimer(_t, _when, _period) {
	final delay = (_when - go._internal.time.Time__runtimenano._runtimeNano()).toFloat() / 1000000;
	return go._internal.internal.Timers.reset(_t, delay, _period.toFloat() / 1000000);
}

function _runtimeNano() {
	return (((@:define("(sys || hxnodejs)", haxe.Timer.stamp()) std.Sys.time()) * 1000000 * 1000)
		- std.Date.now().getTimezoneOffset() * 60000000000 : go.GoInt64);
}

function _now() {
	final n = go._internal.time.Time__runtimenano._runtimeNano();
	return {_0: n / 1000000000, _1: n % 1000000000, _2: n};
}

function _runtimeNow() {
	return go._internal.time.Time__now._now();
}

function _initLocal() {
	go._internal.time.Time__localloc._localLoc._name = ("Local" : go.GoString);
	final d = new std.Date(0, 0, 0, 0, 0, 0);
	var offset = d.getTimezoneOffset() * -1;
	offset *= 60;
	var name = "UTC";
	if (offset < 0) {
		name += "-";
		offset *= -1;
	} else {
		name += "+";
	}
	name += std.Std.string(offset / 60);
	final min = offset % 60;
	if (min != 0) {
		name += ":" + std.Std.string(min);
	}
	go._internal.time.Time__localloc._localLoc._zone = new go.Slice<go._internal.time.Time_t_zone.T_zone>(1, 1,
		...[{_name: (name : go.GoString), _offset: offset, _isDST: false}]);
}

@:recv(Location)
function _firstZoneUsed()
	return false;