package go.hash.maphash;

// The runtime's random source and memory hash, which maphash reaches through
// linknames. The hash is FNV-1a over two 32-bit lanes seeded from the two
// halves of the seed, like the runtime's split on 32-bit platforms.
function _runtime_rand() {
	final hi = Std.random(0x10000) << 16 | Std.random(0x10000);
	final lo = Std.random(0x10000) << 16 | Std.random(0x10000);
	return haxe.Int64.make(hi, lo);
}

function _rthash(_buf, _seed) {
	final len = _buf.length.toBasic();
	if (len == 0)
		return _seed;
	final seed:haxe.Int64 = _seed.toBasic();
	var lo = seed.low ^ 0x811c9dc5;
	var hi = seed.high ^ 0x050c5d1f;
	for (i in 0...len) {
		final b = _buf[(i : go.GoInt)].toBasic();
		lo = (lo ^ b) * 0x01000193;
		hi = (hi ^ b) * 0x01000193;
	}
	return haxe.Int64.make(hi, lo);
}

// (unsafe.StringData has no equivalent here: the string's bytes)
function _rthashString(_s, _state) {
	return go._internal.hash.maphash.Maphash__rthash._rthash((_s : go.Slice<go.GoUInt8>), _state);
}
