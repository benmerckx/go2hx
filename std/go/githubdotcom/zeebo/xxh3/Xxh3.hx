package go.githubdotcom.zeebo.xxh3;

// github.com/zeebo/xxh3 reads its input through unsafe pointer arithmetic,
// which has no equivalent here. Its 128-bit hash with the default secret is
// ported over byte offsets instead (hash128.go, accumScalar in
// accum_generic.go, utils.go), so the values match the Go package's: tsc
// writes them to .tsbuildinfo files.
function hash128(_b) {
	final b:haxe.io.Bytes = _b == null ? haxe.io.Bytes.alloc(0) : _b.toBytes();
	final l = b.length;
	final key = haxe.io.Bytes.ofHex("b8fe6c3923a44bbe7c01812cf721ad1cded46de9839097db7240a4a4b7b3671fcb79e64eccc0e578825ad07dccff7221b8084674f743248ee03590e6813a264c3c2852bb91c300cb88d0658b1b532ea371644897a20df94e3819ef46a9deacd8a8fa763fe39c343ff9dcbbc7c70b4f1d8a51e04bcdb45931c89f7ec9d9787364eac5ac8334d3ebc3c581a0fffa1363eb170ddd51b7f0da49d316552629d4689e2b16be587d47a1fc8ff8b8d17ad031ce45cb3a8f95160428afd7fbcabb4b407e");
	final mask32 = haxe.Int64.make(0, 0xffffffff);
	final prime32_1 = haxe.Int64.make(0, 0x9E3779B1);
	final prime32_2 = haxe.Int64.make(0, 0x85EBCA77);
	final prime32_3 = haxe.Int64.make(0, 0xC2B2AE3D);
	final prime64_1 = haxe.Int64.make(0x9E3779B1, 0x85EBCA87);
	final prime64_2 = haxe.Int64.make(0xC2B2AE3D, 0x27D4EB4F);
	final prime64_3 = haxe.Int64.make(0x165667B1, 0x9E3779F9);
	final prime64_4 = haxe.Int64.make(0x85EBCA77, 0xC2B2AE63);
	final prime64_5 = haxe.Int64.make(0x27D4EB2F, 0x165667C5);
	function u64(v:Int)
		return haxe.Int64.make(0, v);
	function readU64(p:Int)
		return b.getInt64(p);
	function readU32(p:Int)
		return u64(b.getInt32(p)) & mask32;
	function key64(o:Int)
		return key.getInt64(o);
	function key32(o:Int)
		return u64(key.getInt32(o)) & mask32;
	// bits.Mul64: the 128-bit product's high and low halves
	function mul64(x:haxe.Int64, y:haxe.Int64):{hi:haxe.Int64, lo:haxe.Int64} {
		final x0 = x & mask32, x1 = x >>> 32;
		final y0 = y & mask32, y1 = y >>> 32;
		final w0 = x0 * y0;
		final t = x1 * y0 + (w0 >>> 32);
		var w1 = t & mask32;
		final w2 = t >>> 32;
		w1 += x0 * y1;
		return {hi: x1 * y1 + w2 + (w1 >>> 32), lo: x * y};
	}
	function mulFold64(x:haxe.Int64, y:haxe.Int64) {
		final m = mul64(x, y);
		return m.hi ^ m.lo;
	}
	function xxh3Avalanche(x:haxe.Int64) {
		x ^= x >>> 37;
		x *= haxe.Int64.make(0x16566791, 0x9e3779f9);
		x ^= x >>> 32;
		return x;
	}
	function xxh64AvalancheSmall(x:haxe.Int64) {
		x *= prime64_2;
		x ^= x >>> 29;
		x *= prime64_3;
		x ^= x >>> 32;
		return x;
	}
	function reverseBytes64(x:haxe.Int64) {
		final r = haxe.io.Bytes.alloc(8);
		r.setInt64(0, x);
		final s = haxe.io.Bytes.alloc(8);
		for (i in 0...8)
			s.set(i, r.get(7 - i));
		return s.getInt64(0);
	}
	function reverseBytes32(x:Int):Int
		return (x >>> 24) | ((x >>> 8) & 0xff00) | ((x << 8) & 0xff0000) | (x << 24);
	function rotateLeft32(x:Int, k:Int):Int
		return (x << k) | (x >>> (32 - k));
	function result(hi:haxe.Int64, lo:haxe.Int64)
		return new _internal.githubdotcom.zeebo.xxh3.Xxh3_uint128.Uint128(hi, lo);
	var hi = haxe.Int64.make(0, 0), lo = haxe.Int64.make(0, 0);
	if (l <= 16) {
		if (l > 8) {
			final bitflipl = key64(32) ^ key64(40);
			final bitfliph = key64(48) ^ key64(56);
			final inputLo = readU64(0);
			var inputHi = readU64(l - 8);
			final m = mul64(inputLo ^ inputHi ^ bitflipl, prime64_1);
			var mh = m.hi, ml = m.lo;
			ml += u64(l - 1) << 54;
			inputHi ^= bitfliph;
			mh += inputHi + (inputHi & mask32) * (prime32_2 - 1);
			ml ^= reverseBytes64(mh);
			final r = mul64(ml, prime64_2);
			hi = r.hi + mh * prime64_2;
			lo = r.lo;
			return result(xxh3Avalanche(hi), xxh3Avalanche(lo));
		}
		if (l > 3) {
			final bitflip = key64(16) ^ key64(24);
			final input64 = readU32(0) + (readU32(l - 4) << 32);
			final r = mul64(input64 ^ bitflip, prime64_1 + (u64(l) << 2));
			hi = r.hi;
			lo = r.lo;
			hi += lo << 1;
			lo ^= hi >>> 3;
			lo ^= lo >>> 35;
			lo *= haxe.Int64.make(0x9fb21c65, 0x1e98df25);
			lo ^= lo >>> 28;
			return result(xxh3Avalanche(hi), lo);
		}
		if (l == 3) {
			lo = (u64(b.getUInt16(0)) << 16) + u64(b.get(2)) + u64(3 << 8);
		} else if (l == 2) {
			lo = ((u64(b.getUInt16(0)) * u64((1 << 24) + 1)) >>> 8) + u64(2 << 8);
		} else if (l == 1) {
			lo = u64(b.get(0)) * u64((1 << 24) + (1 << 16) + 1) + u64(1 << 8);
		} else {
			return result(haxe.Int64.make(0x99aa06d3, 0x014798d8), haxe.Int64.make(0x6001c324, 0x468d497f));
		}
		hi = u64(rotateLeft32(reverseBytes32(lo.low), 13));
		lo ^= key32(0) ^ key32(4);
		hi ^= key32(8) ^ key32(12);
		return result(xxh64AvalancheSmall(hi), xxh64AvalancheSmall(lo));
	}
	if (l <= 128) {
		lo = u64(l) * prime64_1;
		// (the pairs from both ends, innermost last: 96, 64, 32 and 0)
		var n = l > 96 ? 4 : l > 64 ? 3 : l > 32 ? 2 : 1;
		while (n > 0) {
			n--;
			final inA = readU64(l - (2 * n + 2) * 8), inB = readU64(l - (2 * n + 1) * 8);
			final iA = readU64(2 * n * 8), iB = readU64((2 * n + 1) * 8);
			hi += mulFold64(inA ^ key64(32 * n + 16), inB ^ key64(32 * n + 24));
			hi ^= iA + iB;
			lo += mulFold64(iA ^ key64(32 * n), iB ^ key64(32 * n + 8));
			lo ^= inA + inB;
		}
		final h = (lo * prime64_1) + (hi * prime64_4) + (u64(l) * prime64_2);
		lo = hi + lo;
		return result(haxe.Int64.neg(xxh3Avalanche(h)), xxh3Avalanche(lo));
	}
	if (l <= 240) {
		lo = u64(l) * prime64_1;
		for (g in 0...4) {
			final i0 = readU64(32 * g), i1 = readU64(32 * g + 8), i2 = readU64(32 * g + 16), i3 = readU64(32 * g + 24);
			hi += mulFold64(i2 ^ key64(32 * g + 16), i3 ^ key64(32 * g + 24));
			hi ^= i0 + i1;
			lo += mulFold64(i0 ^ key64(32 * g), i1 ^ key64(32 * g + 8));
			lo ^= i2 + i3;
		}
		hi = xxh3Avalanche(hi);
		lo = xxh3Avalanche(lo);
		final top = l & ~31;
		var i = 4 * 32;
		while (i < top) {
			final i0 = readU64(i), i1 = readU64(i + 8), i2 = readU64(i + 16), i3 = readU64(i + 24);
			final k0 = key64(i - 125), k1 = key64(i - 117), k2 = key64(i - 109), k3 = key64(i - 101);
			hi += mulFold64(i2 ^ k2, i3 ^ k3);
			hi ^= i0 + i1;
			lo += mulFold64(i0 ^ k0, i1 ^ k1);
			lo ^= i2 + i3;
			i += 32;
		}
		{
			final i0 = readU64(l - 32), i1 = readU64(l - 24), i2 = readU64(l - 16), i3 = readU64(l - 8);
			hi += mulFold64(i0 ^ key64(119), i1 ^ key64(127));
			hi ^= i2 + i3;
			lo += mulFold64(i2 ^ key64(103), i3 ^ key64(111));
			lo ^= i0 + i1;
		}
		final h = (lo * prime64_1) + (hi * prime64_4) + (u64(l) * prime64_2);
		lo = hi + lo;
		return result(haxe.Int64.neg(xxh3Avalanche(h)), xxh3Avalanche(lo));
	}
	// longer: accumScalar with the default secret
	lo = u64(l) * prime64_1;
	hi = ~(u64(l) * prime64_2);
	final accs = [prime32_3, prime64_1, prime64_2, prime64_3, prime64_4, prime32_2, prime64_5, prime32_1];
	function stripe(p:Int, k:Int) {
		for (off in [0, 2, 4, 6]) {
			final dv0 = readU64(p + 8 * off);
			final dk0 = dv0 ^ key64(k + 8 * off);
			var ac1 = dv0;
			var ac0 = (dk0 & mask32) * (dk0 >>> 32);
			final dv1 = readU64(p + 8 * off + 8);
			final dk1 = dv1 ^ key64(k + 8 * off + 8);
			ac0 += dv1;
			ac1 += (dk1 & mask32) * (dk1 >>> 32);
			accs[off] += ac0;
			accs[off + 1] += ac1;
		}
	}
	var p = 0, rest = l;
	while (rest > 1024) {
		var k = 0;
		for (_ in 0...16) {
			stripe(p, k);
			rest -= 64;
			if (rest > 0) {
				p += 64;
				k += 8;
			}
		}
		for (j in 0...8) {
			accs[j] ^= accs[j] >>> 47;
			accs[j] ^= key64(128 + 8 * j);
			accs[j] *= prime32_1;
		}
	}
	if (rest > 0) {
		final t = Std.int((rest - 1) / 64);
		var k = 0;
		for (_ in 0...t) {
			stripe(p, k);
			rest -= 64;
			if (rest > 0) {
				p += 64;
				k += 8;
			}
		}
		if (rest > 0) {
			p -= 64 - rest;
			for (j in 0...8) {
				final dv = readU64(p + 8 * j);
				final dk = dv ^ key64(121 + 8 * j);
				final even = j & ~1;
				accs[even + 1 - (j & 1)] += dv;
				accs[j] += (dk & mask32) * (dk >>> 32);
			}
		}
	}
	lo += mulFold64(accs[0] ^ key64(11), accs[1] ^ key64(19));
	hi += mulFold64(accs[0] ^ key64(117), accs[1] ^ key64(125));
	lo += mulFold64(accs[2] ^ key64(27), accs[3] ^ key64(35));
	hi += mulFold64(accs[2] ^ key64(133), accs[3] ^ key64(141));
	lo += mulFold64(accs[4] ^ key64(43), accs[5] ^ key64(51));
	hi += mulFold64(accs[4] ^ key64(149), accs[5] ^ key64(157));
	lo += mulFold64(accs[6] ^ key64(59), accs[7] ^ key64(67));
	hi += mulFold64(accs[6] ^ key64(165), accs[7] ^ key64(173));
	return result(xxh3Avalanche(hi), xxh3Avalanche(lo));
}

function hashString128(_s) {
	return _internal.githubdotcom.zeebo.xxh3.Xxh3_hash128.hash128((_s : go.Slice<go.GoUInt8>));
}
