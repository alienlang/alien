// [Alien pure view (go) | 13 fns, 0 structs | 0 effectful]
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
func alAt(v any, i int64) any {
	switch x := v.(type) {
	case string:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []any:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []float64:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []int64:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	case []float32:
		if i < 0 { i += int64(len(x)) }
		return float64(x[i])
	case []int32:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []uint8:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	default:
		return nil
	}
}
func alVecRef(v any, i int64) any { return alAt(v, i) }
func alLen(v any) int64 {
	switch x := v.(type) {
	case string:
		return int64(len(x))
	case []any:
		return int64(len(x))
	case []float64:
		return int64(len(x))
	case []int64:
		return int64(len(x))
	case []float32:
		return int64(len(x))
	case []int32:
		return int64(len(x))
	case []uint8:
		return int64(len(x))
	case map[any]any:
		return int64(len(x))
	case AlPair:
		var n int64
		cur := v
		for p, ok := cur.(AlPair); ok; p, ok = cur.(AlPair) {
			n++
			cur = p.Tail
		}
		if s, ok := cur.([]any); ok {
			n += int64(len(s))
		}
		return n
	default:
		return 0
	}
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

// Little-endian unsigned word read on a u8-vec (width 2, 4, or 7) with compiled check order.
// local
func xaeU8WordAt(args any, name any, width int64, op any) any {
	xaeArity2(args, name)
	v := xaeExpectU8vec(alHead(args), name)
	off := xaeExpectCidx(alHead(alTail(args)), name)
	n := alLen(v)
	if ((off < 0) || (off > n) || (width > (n - off))) {
		return xaeRaise("Index out of bounds")
	} else {
		return op(v, off)
	}
}

// Little-endian word write on a u8-vec (width 2, 4, or 7), validating bounds and fixnum val before calling native.
// local
func xaeU8SetWord(args any, name any, width int64, op any) any {
	xaeArity3(args, name)
	v := xaeExpectU8vec(alHead(args), name)
	off := xaeExpectCidx(alHead(alTail(args)), name)
	n := alLen(v)
	if ((off < 0) || (off > n) || (width > (n - off))) {
		return xaeRaise("Index out of bounds")
	} else {
		val := xaeExpectIdx(nth(2, args), name)
		return op(v, off, val)
	}
}

// Overlap-safe memmove copy between u8-vecs with compiled check order and persistent evaluator semantics.
func xaeBU8VecCopy(args any, genv any) any {
	xaeArityExact(args, 5, "u8-vec-copy")
	d := xaeExpectU8vec(alHead(args), "u8-vec-copy")
	s := xaeExpectU8vec(nth(2, args), "u8-vec-copy")
	doff := xaeExpectCidx(nth(1, args), "u8-vec-copy")
	soff := xaeExpectCidx(nth(3, args), "u8-vec-copy")
	cnt := xaeExpectCidx(nth(4, args), "u8-vec-copy")
	dl := alLen(d)
	sl := alLen(s)
	if ((doff < 0) ||
		(soff < 0) ||
		(cnt < 0) ||
		(doff > dl) ||
		(soff > sl) ||
		(cnt > (dl - doff)) ||
		(cnt > (sl - soff))) {
		return xaeRaise("Index out of bounds")
	} else {
		return u8VecCopy(d, doff, s, soff, cnt)
	}
}

// Bulk byte fill on a u8-vec validating receiver, bounds, and fixnum byte before calling native.
func xaeBU8VecFill(args any, genv any) any {
	xaeArity4(args, "u8-vec-fill")
	d := xaeExpectU8vec(alHead(args), "u8-vec-fill")
	off := xaeExpectCidx(nth(1, args), "u8-vec-fill")
	cnt := xaeExpectCidx(nth(2, args), "u8-vec-fill")
	dl := alLen(d)
	if ((off < 0) || (cnt < 0) || (off > dl) || (cnt > (dl - off))) {
		return xaeRaise("Index out of bounds")
	} else {
		b := xaeExpectIdx(nth(3, args), "u8-vec-fill")
		return u8VecFill(d, off, cnt, b)
	}
}

// Recursive byte-range comparison helper for xae-b-u8-vec-eq-range.
func xaeU8EqRangeLoop(a any, aoff any, b any, boff any, i any, cnt any) any {
	if (i >= cnt) {
		return true
	} else if (!(alVecRef(a, (aoff + i)) == alVecRef(b, (boff + i)))) {
		return nil
	} else {
		return xaeU8EqRangeLoop(a, aoff, b, boff, (i + 1), cnt)
	}
}

// Checked byte-range equality between two u8-vecs validating receivers and bounds.
func xaeBU8VecEqRange(args any, genv any) any {
	xaeArityExact(args, 5, "u8-vec-eq-range")
	a := xaeExpectU8vec(alHead(args), "u8-vec-eq-range")
	b := xaeExpectU8vec(nth(2, args), "u8-vec-eq-range")
	aoff := xaeExpectCidx(nth(1, args), "u8-vec-eq-range")
	boff := xaeExpectCidx(nth(3, args), "u8-vec-eq-range")
	cnt := xaeExpectCidx(nth(4, args), "u8-vec-eq-range")
	al := alLen(a)
	bl := alLen(b)
	if ((aoff < 0) ||
		(boff < 0) ||
		(cnt < 0) ||
		(aoff > al) ||
		(boff > bl) ||
		(cnt > (al - aoff)) ||
		(cnt > (bl - boff))) {
		return xaeRaise("Index out of bounds")
	} else {
		return xaeU8EqRangeLoop(a, aoff, b, boff, 0, cnt)
	}
}

func init() {
	xaeDefB(xaeBU64, "u64", u64, any)
}

func init() {
	xaeDefB(xaeBU64ToI64, "u64->i64", u64ToI64, any)
}

func init() {
	xaeDefB(xaeBU64Not, "u64-not", u64Not, any)
}

func init() {
	xaeDefB(xaeBU64Bswap, "u64-bswap", u64Bswap, any)
}

func init() {
	xaeDefB(xaeBU64Add, "u64+", u64Plus, any, any)
}

func init() {
	xaeDefB(xaeBU64Sub, "u64-", u64_2, any, any)
}

func init() {
	xaeDefB(xaeBU64Mul, "u64*", u64Star, any, any)
}

func init() {
	xaeDefB(xaeBU64Mulhi, "u64-mulhi", u64Mulhi, any, any)
}

func init() {
	xaeDefB(xaeBU64Div, "u64-div", u64Div, any, any)
}

func init() {
	xaeDefB(xaeBU64Rem, "u64-rem", u64Rem, any, any)
}

func init() {
	xaeDefB(xaeBU64AddCarry, "u64-add-carry", u64AddCarry, any, any)
}

func init() {
	xaeDefB(xaeBU64SubBorrow, "u64-sub-borrow", u64SubBorrow, any, any)
}

func init() {
	xaeDefB(xaeBU64And, "u64-and", u64And, any, any)
}

func init() {
	xaeDefB(xaeBU64Or, "u64-or", u64Or, any, any)
}

func init() {
	xaeDefB(xaeBU64Xor, "u64-xor", u64Xor, any, any)
}

func init() {
	xaeDefB(xaeBU64Shl, "u64-shl", u64Shl, any, any)
}

func init() {
	xaeDefB(xaeBU64Shr, "u64-shr", u64Shr, any, any)
}

func init() {
	xaeDefB(xaeBU64Sar, "u64-sar", u64Sar, any, any)
}

func init() {
	xaeDefB(xaeBU64Rotl, "u64-rotl", u64Rotl, any, any)
}

func init() {
	xaeDefB(xaeBU64Rotr, "u64-rotr", u64Rotr, any, any)
}

func init() {
	xaeDefB(xaeBU64Eq, "u64=", u64Eq, any, any)
}

func init() {
	xaeDefB(xaeBU64Lt, "u64<", u64Lt, any, any)
}

func init() {
	xaeDefB(xaeBU64Le, "u64<=", u64LtEq, any, any)
}

func init() {
	xaeDefB(xaeBU64Gt, "u64>", u64Gt, any, any)
}

func init() {
	xaeDefB(xaeBU64Ge, "u64>=", u64GtEq, any, any)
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
			alSym("u8-vec-u16-at"),
			alSym("u8-vec-u32-at"),
			alSym("u8-vec-u56-at"),
			alSym("u8-vec-set-u16"),
			alSym("u8-vec-set-u32"),
			alSym("u8-vec-set-u56"),
			alSym("u8-vec-copy"),
			alSym("u8-vec-fill"),
			alSym("u8-vec-eq-range"),
			alSym("u64"),
			alSym("u64->i64"),
			alSym("u64-not"),
			alSym("u64-bswap"),
			alSym("u64+"),
			alSym("u64-"),
			alSym("u64*"),
			alSym("u64-mulhi"),
			alSym("u64-div"),
			alSym("u64-rem"),
			alSym("u64-add-carry"),
			alSym("u64-sub-borrow"),
			alSym("u64-and"),
			alSym("u64-or"),
			alSym("u64-xor"),
			alSym("u64-shl"),
			alSym("u64-shr"),
			alSym("u64-sar"),
			alSym("u64-rotl"),
			alSym("u64-rotr"),
			alSym("u64="),
			alSym("u64<"),
			alSym("u64<="),
			alSym("u64>"),
			alSym("u64>="),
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
	case alSym("u8-vec-u16-at"):
		return xaeU8WordAt(argVals, "u8-vec-u16-at", 2, u8VecU16At)
	case alSym("u8-vec-u32-at"):
		return xaeU8WordAt(argVals, "u8-vec-u32-at", 4, u8VecU32At)
	case alSym("u8-vec-u56-at"):
		return xaeU8WordAt(argVals, "u8-vec-u56-at", 7, u8VecU56At)
	case alSym("u8-vec-set-u16"):
		return xaeU8SetWord(argVals, "u8-vec-set-u16", 2, u8VecSetU16)
	case alSym("u8-vec-set-u32"):
		return xaeU8SetWord(argVals, "u8-vec-set-u32", 4, u8VecSetU32)
	case alSym("u8-vec-set-u56"):
		return xaeU8SetWord(argVals, "u8-vec-set-u56", 7, u8VecSetU56)
	case alSym("u8-vec-copy"):
		return xaeBU8VecCopy(argVals, genv)
	case alSym("u8-vec-fill"):
		return xaeBU8VecFill(argVals, genv)
	case alSym("u8-vec-eq-range"):
		return xaeBU8VecEqRange(argVals, genv)
	case alSym("u64"):
		return xaeBU64(argVals, genv)
	case alSym("u64->i64"):
		return xaeBU64ToI64(argVals, genv)
	case alSym("u64-not"):
		return xaeBU64Not(argVals, genv)
	case alSym("u64-bswap"):
		return xaeBU64Bswap(argVals, genv)
	case alSym("u64+"):
		return xaeBU64Add(argVals, genv)
	case alSym("u64-"):
		return xaeBU64Sub(argVals, genv)
	case alSym("u64*"):
		return xaeBU64Mul(argVals, genv)
	case alSym("u64-mulhi"):
		return xaeBU64Mulhi(argVals, genv)
	case alSym("u64-div"):
		return xaeBU64Div(argVals, genv)
	case alSym("u64-rem"):
		return xaeBU64Rem(argVals, genv)
	case alSym("u64-add-carry"):
		return xaeBU64AddCarry(argVals, genv)
	case alSym("u64-sub-borrow"):
		return xaeBU64SubBorrow(argVals, genv)
	case alSym("u64-and"):
		return xaeBU64And(argVals, genv)
	case alSym("u64-or"):
		return xaeBU64Or(argVals, genv)
	case alSym("u64-xor"):
		return xaeBU64Xor(argVals, genv)
	case alSym("u64-shl"):
		return xaeBU64Shl(argVals, genv)
	case alSym("u64-shr"):
		return xaeBU64Shr(argVals, genv)
	case alSym("u64-sar"):
		return xaeBU64Sar(argVals, genv)
	case alSym("u64-rotl"):
		return xaeBU64Rotl(argVals, genv)
	case alSym("u64-rotr"):
		return xaeBU64Rotr(argVals, genv)
	case alSym("u64="):
		return xaeBU64Eq(argVals, genv)
	case alSym("u64<"):
		return xaeBU64Lt(argVals, genv)
	case alSym("u64<="):
		return xaeBU64Le(argVals, genv)
	case alSym("u64>"):
		return xaeBU64Gt(argVals, genv)
	case alSym("u64>="):
		return xaeBU64Ge(argVals, genv)
	default:
		return xaeRaise(alCat("Unknown builtin: ", alStr(bname)))
	}
}

