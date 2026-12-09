// [Alien pure view (go) | 7 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alEq(a, b any) (eq bool) {
	switch a.(type) {
	case []any, map[any]any:
		return false
	}
	defer func() {
		if recover() != nil {
			eq = false
		}
	}()
	return a == b
}
func alStr(x any) string {
	switch v := x.(type) {
	case string:
		return v
	case int64:
		if v == 0 { return "0" }
		neg := v < 0
		var u uint64
		if neg { u = uint64(-v) } else { u = uint64(v) }
		var buf [20]byte
		i := len(buf)
		for u > 0 { i--; buf[i] = byte('0' + u%10); u /= 10 }
		if neg { i--; buf[i] = '-' }
		return string(buf[i:])
	case int:
		return alStr(int64(v))
	case bool:
		if v { return "t" }
		return "nil"
	case nil:
		return "nil"
	default:
		return ""
	}
}
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }

func init() {
	xaeDefBBytesAt(xaeBBytesU16At, "bytes-u16-at", 2, bytesU16At)
}

func init() {
	xaeDefBBytesAt(xaeBBytesU56At, "bytes-u56-at", 7, bytesU56At)
}

func init() {
	xaeDefBBytesAt(xaeBBytesU16beAt, "bytes-u16be-at", 2, bytesU16beAt)
}

func init() {
	xaeDefBBytesAt(xaeBBytesU32beAt, "bytes-u32be-at", 4, bytesU32beAt)
}

func init() {
	xaeDefB(xaeBFxmulhi, "fxmulhi", fxmulhi, idx, idx)
}

func init() {
	xaeDefB(xaeBStrbufPushU16, "strbuf-push-u16!", strbufPushU16Bang, any, any)
}

func init() {
	xaeDefB(xaeBStrbufPushU32, "strbuf-push-u32!", strbufPushU32Bang, any, any)
}

func init() {
	xaeDefB(xaeBStrbufPushU56, "strbuf-push-u56!", strbufPushU56Bang, any, any)
}

func init() {
	xaeDefB(xaeBStrbufPushU64, "strbuf-push-u64!", strbufPushU64Bang, any, any)
}

func init() {
	xaeDefB(xaeBStrbufPushF64, "strbuf-push-f64!", strbufPushF64Bang, any, any)
}

func init() {
	xaeDefB(xaeBStrbufPushF32, "strbuf-push-f32!", strbufPushF32Bang, any, any)
}

func init() {
	xaeDefBBytesAt(xaeBBytesF64At, "bytes-f64-at", 8, bytesF64At)
}

func init() {
	xaeDefBBytesAt(xaeBBytesF32At, "bytes-f32-at", 4, bytesF32At)
}

func init() {
	xaeDefBBytesAt(xaeBBytesF64beAt, "bytes-f64be-at", 8, bytesF64beAt)
}

func init() {
	xaeDefB(xaeBF64VecMake, "f64-vec-make", f64VecMake, any, any)
}

func init() {
	xaeDefB(xaeBVecMake, "vec-make", vecMake, any, any)
}

func init() {
	xaeDefB(xaeBBytesAsciiUpcase, "bytes-ascii-upcase", bytesAsciiUpcase, str)
}

func init() {
	xaeDefB(xaeBBytesAsciiDowncase, "bytes-ascii-downcase", bytesAsciiDowncase, str)
}

func init() {
	xaeDefB(xaeBF64ToBits, "f64->bits", f64ToBits, f64)
}

func init() {
	xaeDefB(xaeBBitsToF64, "bits->f64", bitsToF64, any)
}

func init() {
	xaeDefB(xaeBI64Popcnt, "i64-popcnt", i64Popcnt, any)
}

func init() {
	xaeDefB(xaeBI64Ctz, "i64-ctz", i64Ctz, any)
}

func init() {
	xaeDefB(xaeBI64Clz, "i64-clz", i64Clz, any)
}

// XXH32, exact XXH64 or XXH64 low word (`mode` h32, h64 or low) of bytes start..end-1 of a string. The native
// builtin checks the string, then the three exact integers, then 0 <= start <= end <= (len s), so it raises the
// compiled-code errors ("Expected string", "Expected integer", "Index out of bounds") in the compiled order.
func xaeBBytesXxh(args any, name any, mode any) any {
	xaeArity4(args, name)
	s := alHead(args)
	a := alHead(alTail(args))
	b := nth(2, args)
	k := nth(3, args)
	if alEq(mode, alSym("h32")) {
		return bytesXxh32(s, a, b, k)
	} else if alEq(mode, alSym("h64")) {
		return bytesXxh64(s, a, b, k)
	} else {
		return bytesXxh64Low(s, a, b, k)
	}
}

// Seeded IEEE 802.3 CRC-32 over a string slice, delegating all checks to the native builtin.
func xaeBCrc32IeeeStr(args any, genv any) any {
	xaeArity4(args, "crc32-ieee-str")
	return crc32IeeeStr(alHead(args), alHead(alTail(args)), nth(2, args), nth(3, args))
}

// Seeded IEEE 802.3 CRC-32 over a u8-vec slice, delegating all checks to the native builtin.
func xaeBCrc32IeeeU8Vec(args any, genv any) any {
	xaeArity4(args, "crc32-ieee-u8-vec")
	return crc32IeeeU8Vec(alHead(args), alHead(alTail(args)), nth(2, args), nth(3, args))
}

// RFC 1950 Adler-32 update over a string or u8-vec slice, delegating all checks to the native builtin.
func xaeBAdler32Update(args any, genv any) any {
	xaeArity4(args, "adler32-update")
	return adler32Update(alHead(args), alHead(alTail(args)), nth(2, args), nth(3, args))
}

// RFC 1950 Adler-32 combine over two canonical checksums and non-negative suffix length.
func xaeBAdler32Combine(args any, genv any) any {
	xaeArity3(args, "adler32-combine")
	return adler32Combine(alHead(args), alHead(alTail(args)), nth(2, args))
}

// Registers the word builtins in the global binding map built by xae-make-env-ex.
func xaeWordRegBuiltins(m XaeSymMap) XaeSymMap {
	return xaeRegBuiltins(
		m,
		[]any{
			alSym("bytes-u16-at"),
			alSym("bytes-u56-at"),
			alSym("bytes-u16be-at"),
			alSym("bytes-u32be-at"),
			alSym("fxmulhi"),
			alSym("strbuf-push-u16!"),
			alSym("strbuf-push-u32!"),
			alSym("strbuf-push-u56!"),
			alSym("strbuf-push-u64!"),
			alSym("bytes-f64-at"),
			alSym("bytes-f32-at"),
			alSym("bytes-f64be-at"),
			alSym("f64-vec-make"),
			alSym("vec-make"),
			alSym("bytes-ascii-upcase"),
			alSym("bytes-ascii-downcase"),
			alSym("bytes-xxh32"),
			alSym("bytes-xxh64"),
			alSym("bytes-xxh64-low"),
			alSym("strbuf-push-f64!"),
			alSym("strbuf-push-f32!"),
			alSym("f64->bits"),
			alSym("bits->f64"),
			alSym("i64-popcnt"),
			alSym("i64-ctz"),
			alSym("i64-clz"),
			alSym("crc32-ieee-str"),
			alSym("crc32-ieee-u8-vec"),
			alSym("adler32-update"),
			alSym("adler32-combine"),
		},
	)
}

// Last pure dispatch stage: the word builtins, else the unknown-builtin error.
func xaeDispatchWord(bname any, argVals any, genv any) any {
	__xar_case_k := bname
	switch __xar_case_k {
	case alSym("bytes-u16-at"):
		return xaeBBytesU16At(argVals, genv)
	case alSym("bytes-u56-at"):
		return xaeBBytesU56At(argVals, genv)
	case alSym("bytes-u16be-at"):
		return xaeBBytesU16beAt(argVals, genv)
	case alSym("bytes-u32be-at"):
		return xaeBBytesU32beAt(argVals, genv)
	case alSym("fxmulhi"):
		return xaeBFxmulhi(argVals, genv)
	case alSym("strbuf-push-u16!"):
		return xaeBStrbufPushU16(argVals, genv)
	case alSym("strbuf-push-u32!"):
		return xaeBStrbufPushU32(argVals, genv)
	case alSym("strbuf-push-u56!"):
		return xaeBStrbufPushU56(argVals, genv)
	case alSym("strbuf-push-u64!"):
		return xaeBStrbufPushU64(argVals, genv)
	case alSym("bytes-f64-at"):
		return xaeBBytesF64At(argVals, genv)
	case alSym("bytes-f32-at"):
		return xaeBBytesF32At(argVals, genv)
	case alSym("bytes-f64be-at"):
		return xaeBBytesF64beAt(argVals, genv)
	case alSym("f64-vec-make"):
		return xaeBF64VecMake(argVals, genv)
	case alSym("vec-make"):
		return xaeBVecMake(argVals, genv)
	case alSym("bytes-ascii-upcase"):
		return xaeBBytesAsciiUpcase(argVals, genv)
	case alSym("bytes-ascii-downcase"):
		return xaeBBytesAsciiDowncase(argVals, genv)
	case alSym("bytes-xxh32"):
		return xaeBBytesXxh(argVals, "bytes-xxh32", alSym("h32"))
	case alSym("bytes-xxh64"):
		return xaeBBytesXxh(argVals, "bytes-xxh64", alSym("h64"))
	case alSym("bytes-xxh64-low"):
		return xaeBBytesXxh(argVals, "bytes-xxh64-low", alSym("low"))
	case alSym("strbuf-push-f64!"):
		return xaeBStrbufPushF64(argVals, genv)
	case alSym("strbuf-push-f32!"):
		return xaeBStrbufPushF32(argVals, genv)
	case alSym("f64->bits"):
		return xaeBF64ToBits(argVals, genv)
	case alSym("bits->f64"):
		return xaeBBitsToF64(argVals, genv)
	case alSym("i64-popcnt"):
		return xaeBI64Popcnt(argVals, genv)
	case alSym("i64-ctz"):
		return xaeBI64Ctz(argVals, genv)
	case alSym("i64-clz"):
		return xaeBI64Clz(argVals, genv)
	case alSym("crc32-ieee-str"):
		return xaeBCrc32IeeeStr(argVals, genv)
	case alSym("crc32-ieee-u8-vec"):
		return xaeBCrc32IeeeU8Vec(argVals, genv)
	case alSym("adler32-update"):
		return xaeBAdler32Update(argVals, genv)
	case alSym("adler32-combine"):
		return xaeBAdler32Combine(argVals, genv)
	default:
		return xaeRaise(alCat("Unknown builtin: ", alStr(bname)))
	}
}

