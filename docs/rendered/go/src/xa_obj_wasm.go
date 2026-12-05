// [Alien pure view (go) | 84 fns, 0 structs | 1 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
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
func alEqual(a, b any) bool { // structural equality
	switch x := a.(type) {
	case []any:
		y, ok := b.([]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for i := range x {
			if !alEqual(x[i], y[i]) {
				return false
			}
		}
		return true
	case map[any]any:
		y, ok := b.(map[any]any)
		if !ok || len(x) != len(y) {
			return false
		}
		for k, v := range x {
			yv, exists := y[k]
			if !exists || !alEqual(v, yv) {
				return false
			}
		}
		return true
	default:
		return alEq(a, b)
	}
}
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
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
	default:
		return 0
	}
}
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alGet(m map[any]any, k any) any { return m[k] }
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}
func alHas(m map[any]any, k any) bool { _, ok := m[k]; return ok }
func alBigInt(s string) any { panic("Alien integer literal " + s + " exceeds the Go view's 64-bit range") }

// Valtype byte for i32 values.
func xaObjWasmI32() any {
	return 127
}

// Valtype byte for i64 values.
func xaObjWasmI64() any {
	return 126
}

// Valtype byte for f32 values.
func xaObjWasmF32() any {
	return 125
}

// Valtype byte for f64 values.
func xaObjWasmF64() any {
	return 124
}

// Block type byte for an empty (void) structured block.
func xaObjWasmBtVoid() any {
	return 64
}

// Prepend one byte (masked to 0..255) onto a reversed accumulator.
func xaObjWasmB(x any, acc any) any {
	return alCons((x & 255), acc)
}

// Prepend a list of literal bytes (in forward order) onto a reversed accumulator.
func xaObjWasmBs(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaObjWasmBs(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Prepend an unsigned LEB128 integer (any non-negative magnitude, BigInt-safe) onto a reversed accumulator.
func xaObjWasmUleb(v any, acc any) any {
	if (v < 0) {
		panic("xa-obj-wasm: negative unsigned LEB128 immediate")
	} else {
		return xaObjWasmUlebLoop(v, acc)
	}
}

// Emit the remaining groups after checking the unsigned LEB128 input.
func xaObjWasmUlebLoop(v any, acc any) any {
	byte_2 := alMod(v, 128)
	rest := alDiv((v - byte_2), 128)
	if (rest == 0) {
		return alCons(byte_2, acc)
	} else {
		return xaObjWasmUlebLoop(rest, alCons((byte_2 + 128), acc))
	}
}

// Prepend a signed LEB128 integer (BigInt-safe, floored arithmetic) onto a reversed accumulator.
func xaObjWasmSleb(v any, acc any) any {
	byte_2 := alMod(v, 128)
	rest := alDiv((v - byte_2), 128)
	sign := (byte_2 & 64)
	if (((rest == 0) && (sign == 0)) || ((rest == -1) && (sign == 64))) {
		return alCons(byte_2, acc)
	} else {
		return xaObjWasmSleb(rest, alCons((byte_2 + 128), acc))
	}
}

// Normalize a raw 64-bit bit pattern for the signed LEB128 representation.
func xaObjWasmNormI64(v any) any {
	if ((v >= -9223372036854775808) && (v < alBigInt("9223372036854775808"))) {
		return v
	} else {
		m := alMod(v, alBigInt("18446744073709551616"))
		if (m >= alBigInt("9223372036854775808")) {
			return (m - alBigInt("18446744073709551616"))
		} else {
			return m
		}
	}
}

// Normalize an integer into the signed 32-bit range.
func xaObjWasmNormI32(v any) any {
	m := alMod(v, 4294967296)
	if (m >= 2147483648) {
		return (m - 4294967296)
	} else {
		return m
	}
}

// Prepend a little-endian fixed-width unsigned integer of `n` bytes onto a reversed accumulator.
func xaObjWasmLe(v any, n any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		byte_2 := alMod(v, 256)
		return xaObjWasmLe(alDiv((v - byte_2), 256), alWrap((n - 1)), alCons(byte_2, acc))
	}
}

// Prepend the raw bytes of a string (length-prefixed as a wasm `name`) onto a reversed accumulator.
func xaObjWasmName(s any, acc any) any {
	return xaObjWasmStrBytes(s, 0, alLen(s), xaObjWasmUleb(alLen(s), acc))
}

// Prepend the bytes of `s[i..n)` onto a reversed accumulator.
func xaObjWasmStrBytes(s any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaObjWasmStrBytes(s, alWrap((i + 1)), n, alCons(alAt(s, i), acc))
	}
}

// Prepend a forward byte list onto a reversed accumulator (alias of xa-obj-wasm-bs for clarity at call sites).
func xaObjWasmFwd(xs any, acc any) any {
	return xaObjWasmBs(xs, acc)
}

// Return the length of a list without Stage-0 recursion.
func xaObjWasmLen(xs any) any {
	return xaObjWasmLenLoop(xs, 0)
}

// Tail-recursive list length counter.
func xaObjWasmLenLoop(xs any, n any) any {
	if (xs == nil) {
		return n
	} else {
		return xaObjWasmLenLoop(alTail(xs), alWrap((n + 1)))
	}
}

// Reverse a list (forward bytes from a reversed accumulator).
func xaObjWasmRev(xs any) any {
	return reverse(xs)
}

// Emit a one-byte opcode.
func xaObjWasmOp(code any, acc any) any {
	return alCons(code, acc)
}

// Emit an opcode followed by one unsigned LEB immediate (local/global/func/label indices).
func xaObjWasmOpU(code any, x any, acc any) any {
	return xaObjWasmUleb(x, alCons(code, acc))
}

// Emit an opcode followed by two unsigned LEB immediates (call_indirect, memarg).
func xaObjWasmOpUu(code any, x any, y any, acc any) any {
	return xaObjWasmUleb(y, xaObjWasmUleb(x, alCons(code, acc)))
}

// Emit `i32.const v`.
func xaObjWasmI32Const(v any, acc any) any {
	return xaObjWasmSleb(xaObjWasmNormI32(v), alCons(65, acc))
}

// Emit `i64.const v`.
func xaObjWasmI64Const(v any, acc any) any {
	return xaObjWasmSleb(xaObjWasmNormI64(v), alCons(66, acc))
}

// Emit `f64.const` from a raw 64-bit IEEE bit pattern (any integer; normalized to u64 little-endian).
func xaObjWasmF64ConstBits(bits any, acc any) any {
	return xaObjWasmLe(alMod(bits, alBigInt("18446744073709551616")), 8, alCons(68, acc))
}

// Emit `f32.const` from a raw 32-bit IEEE bit pattern.
func xaObjWasmF32ConstBits(bits any, acc any) any {
	return xaObjWasmLe(alMod(bits, 4294967296), 4, alCons(67, acc))
}

// Emit `local.get i`.
func xaObjWasmLocalGet(i any, acc any) any {
	return xaObjWasmUleb(i, alCons(32, acc))
}

// Emit `local.set i`.
func xaObjWasmLocalSet(i any, acc any) any {
	return xaObjWasmUleb(i, alCons(33, acc))
}

// Emit `local.tee i`.
func xaObjWasmLocalTee(i any, acc any) any {
	return xaObjWasmUleb(i, alCons(34, acc))
}

// Emit `global.get i`.
func xaObjWasmGlobalGet(i any, acc any) any {
	return xaObjWasmUleb(i, alCons(35, acc))
}

// Emit `global.set i`.
func xaObjWasmGlobalSet(i any, acc any) any {
	return xaObjWasmUleb(i, alCons(36, acc))
}

// Emit `call f`.
func xaObjWasmCall(f any, acc any) any {
	return xaObjWasmUleb(f, alCons(16, acc))
}

// Emit `return_call f` (tail-call proposal).
func xaObjWasmReturnCall(f any, acc any) any {
	return xaObjWasmUleb(f, alCons(18, acc))
}

// Emit `call_indirect type table0`.
func xaObjWasmCallIndirect(ty any, acc any) any {
	return alCons(0, xaObjWasmUleb(ty, alCons(17, acc)))
}

// Emit `return_call_indirect type table0` (tail-call proposal).
func xaObjWasmReturnCallIndirect(ty any, acc any) any {
	return alCons(0, xaObjWasmUleb(ty, alCons(19, acc)))
}

// Emit `br depth`.
func xaObjWasmBr(d any, acc any) any {
	return xaObjWasmUleb(d, alCons(12, acc))
}

// Emit `br_if depth`.
func xaObjWasmBrIf(d any, acc any) any {
	return xaObjWasmUleb(d, alCons(13, acc))
}

// Emit `br_table` with a forward list of label depths and a default depth.
func xaObjWasmBrTable(depths any, dflt any, acc any) any {
	return xaObjWasmUleb(
		dflt,
		xaObjWasmBrTableLoop(depths, xaObjWasmUleb(xaObjWasmLen(depths), alCons(14, acc))),
	)
}

// Emit each br_table target depth.
func xaObjWasmBrTableLoop(ds any, acc any) any {
	if (ds == nil) {
		return acc
	} else {
		return xaObjWasmBrTableLoop(alTail(ds), xaObjWasmUleb(alHead(ds), acc))
	}
}

// Emit `block` with a block type byte (64 = void, or a valtype byte).
func xaObjWasmBlock(bt any, acc any) any {
	return alCons(bt, alCons(2, acc))
}

// Emit `loop` with a block type byte.
func xaObjWasmLoop(bt any, acc any) any {
	return alCons(bt, alCons(3, acc))
}

// Emit `if` with a block type byte.
func xaObjWasmIf(bt any, acc any) any {
	return alCons(bt, alCons(4, acc))
}

// Emit `else`.
func xaObjWasmElse(acc any) any {
	return alCons(5, acc)
}

// Emit `end`.
func xaObjWasmEnd(acc any) any {
	return alCons(11, acc)
}

// Emit `return`.
func xaObjWasmReturn(acc any) any {
	return alCons(15, acc)
}

// Emit `unreachable`.
func xaObjWasmUnreachable(acc any) any {
	return alCons(0, acc)
}

// Emit `drop`.
func xaObjWasmDrop(acc any) any {
	return alCons(26, acc)
}

// Emit `select` (numeric operands).
func xaObjWasmSelect(acc any) any {
	return alCons(27, acc)
}

// Emit a load/store opcode with memarg (align log2, offset).
func xaObjWasmMem(code any, align any, off any, acc any) any {
	return xaObjWasmUleb(off, xaObjWasmUleb(align, alCons(code, acc)))
}

// Emit `memory.size 0`.
func xaObjWasmMemorySize(acc any) any {
	return alCons(0, alCons(63, acc))
}

// Emit `memory.grow 0`.
func xaObjWasmMemoryGrow(acc any) any {
	return alCons(0, alCons(64, acc))
}

// Emit a 0xFC-prefixed opcode (saturating truncation and bulk memory) with sub-opcode `sub`.
func xaObjWasmFc(sub any, acc any) any {
	return xaObjWasmUleb(sub, alCons(252, acc))
}

// Emit `memory.copy 0 0`.
func xaObjWasmMemoryCopy(acc any) any {
	return alCons(0, alCons(0, xaObjWasmFc(10, acc)))
}

// Emit `memory.fill 0`.
func xaObjWasmMemoryFill(acc any) any {
	return alCons(0, xaObjWasmFc(11, acc))
}

// Emit legacy-EH `try` with a block type.
func xaObjWasmTry(bt any, acc any) any {
	return alCons(bt, alCons(6, acc))
}

// Emit legacy-EH `catch tag`.
func xaObjWasmCatch(tag any, acc any) any {
	return xaObjWasmUleb(tag, alCons(7, acc))
}

// Emit legacy-EH `catch_all`.
func xaObjWasmCatchAll(acc any) any {
	return alCons(25, acc)
}

// Emit legacy-EH `throw tag`.
func xaObjWasmThrow(tag any, acc any) any {
	return xaObjWasmUleb(tag, alCons(8, acc))
}

// Emit legacy-EH `rethrow depth`.
func xaObjWasmRethrow(d any, acc any) any {
	return xaObjWasmUleb(d, alCons(9, acc))
}

// Fetch an alist entry value from a module spec, or nil.
func xaObjWasmSpecGet(spec any, k any) any {
	if (spec == nil) {
		return nil
	} else if alEq(alHead(alHead(spec)), k) {
		return alTail(alHead(spec))
	} else {
		return xaObjWasmSpecGet(alTail(spec), k)
	}
}

// Prepend a vector of valtypes (length-prefixed) onto a reversed accumulator.
func xaObjWasmValtypes(vs any, acc any) any {
	return xaObjWasmBs(vs, xaObjWasmUleb(xaObjWasmLen(vs), acc))
}

// Encode the type section entries.
func xaObjWasmEncTypes(ts any, acc any) any {
	if (ts == nil) {
		return acc
	} else {
		t0 := alHead(ts)
		return xaObjWasmEncTypes(
			alTail(ts),
			xaObjWasmValtypes(nth(1, t0), xaObjWasmValtypes(nth(0, t0), alCons(96, acc))),
		)
	}
}

// Encode function import entries.
func xaObjWasmEncImports(is any, acc any) any {
	if (is == nil) {
		return acc
	} else {
		i0 := alHead(is)
		return xaObjWasmEncImports(
			alTail(is),
			xaObjWasmUleb(nth(2, i0), alCons(0, xaObjWasmName(nth(1, i0), xaObjWasmName(nth(0, i0), acc)))),
		)
	}
}

// Encode the function section (type index per defined function).
func xaObjWasmEncFuncsec(fs any, acc any) any {
	if (fs == nil) {
		return acc
	} else {
		return xaObjWasmEncFuncsec(alTail(fs), xaObjWasmUleb(nth(0, alHead(fs)), acc))
	}
}

// Encode resizable limits (min, optional max).
func xaObjWasmLimits(mn any, mx any, acc any) any {
	if (mx == nil) {
		return xaObjWasmUleb(mn, alCons(0, acc))
	} else {
		return xaObjWasmUleb(mx, xaObjWasmUleb(mn, alCons(1, acc)))
	}
}

// Encode global entries.
func xaObjWasmEncGlobals(gs any, acc any) any {
	if (gs == nil) {
		return acc
	} else {
		g := alHead(gs)
		return xaObjWasmEncGlobals(
			alTail(gs),
			alCons(11, xaObjWasmBs(
				nth(2, g),
				alCons(func() any { if alTruthy(nth(1, g)) { return 1 }; return 0 }(), alCons(nth(0, g), acc)),
			)),
		)
	}
}

// Reject duplicate names across all export kinds before producing an invalid module.
func xaObjWasmCheckExports(es any, seen any) any {
	if (es == nil) {
		return true
	} else {
		name := nth(0, alHead(es))
		if alHas(seen, name) {
			panic(alCat("unsupported on wasm32: duplicate export name ", name))
		} else {
			return xaObjWasmCheckExports(alTail(es), alPut(seen, name, true))
		}
	}
}

// Encode export entries.
func xaObjWasmEncExports(es any, acc any) any {
	if (es == nil) {
		return acc
	} else {
		e := alHead(es)
		return xaObjWasmEncExports(
			alTail(es),
			xaObjWasmUleb(nth(2, e), alCons(nth(1, e), xaObjWasmName(nth(0, e), acc))),
		)
	}
}

// Encode a list of unsigned indices (length-prefixed).
func xaObjWasmIdxVec(xs any, acc any) any {
	return xaObjWasmIdxLoop(xs, xaObjWasmUleb(xaObjWasmLen(xs), acc))
}

// Encode each index of an index vector.
func xaObjWasmIdxLoop(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaObjWasmIdxLoop(alTail(xs), xaObjWasmUleb(alHead(xs), acc))
	}
}

// Encode active element segments for table 0 (flags 0, i32.const offset).
func xaObjWasmEncElems(es any, acc any) any {
	if (es == nil) {
		return acc
	} else {
		e := alHead(es)
		return xaObjWasmEncElems(
			alTail(es),
			xaObjWasmIdxVec(nth(1, e), alCons(11, xaObjWasmI32Const(nth(0, e), alCons(0, acc)))),
		)
	}
}

// Encode active data segments for memory 0 (flags 0, i32.const offset).
func xaObjWasmEncDatas(ds any, acc any) any {
	if (ds == nil) {
		return acc
	} else {
		d := alHead(ds)
		bs := nth(1, d)
		return xaObjWasmEncDatas(
			alTail(ds),
			xaObjWasmBs(
				bs,
				xaObjWasmUleb(xaObjWasmLen(bs), alCons(11, xaObjWasmI32Const(nth(0, d), alCons(0, acc)))),
			),
		)
	}
}

// Compress a list of local valtypes into (count type) runs (reversed run list).
func xaObjWasmLocalRuns(ls any, cur any, cnt any, acc any) any {
	if (ls == nil) {
		if (cnt > 0) {
			return alCons([]any{cnt, cur}, acc)
		} else {
			return acc
		}
	} else if ((cnt > 0) && alEqual(alHead(ls), cur)) {
		return xaObjWasmLocalRuns(alTail(ls), cur, alWrap((cnt + 1)), acc)
	} else {
		return xaObjWasmLocalRuns(
			alTail(ls),
			alHead(ls),
			1,
			func() any { if (cnt > 0) { return alCons([]any{cnt, cur}, acc) }; return acc }(),
		)
	}
}

// Encode local declaration runs (already in forward order).
func xaObjWasmEncLocalRuns(rs any, acc any) any {
	if (rs == nil) {
		return acc
	} else {
		return xaObjWasmEncLocalRuns(
			alTail(rs),
			alCons(nth(1, alHead(rs)), xaObjWasmUleb(nth(0, alHead(rs)), acc)),
		)
	}
}

// Encode one function body (locals + instructions + end) as a size-prefixed entry.
func xaObjWasmEncBody(f any, acc any) any {
	runs := reverse(xaObjWasmLocalRuns(nth(1, f), 0, 0, nil))
	hdr := xaObjWasmEncLocalRuns(runs, xaObjWasmUleb(xaObjWasmLen(runs), nil))
	body := nth(2, f)
	sz := alWrap((alWrap((xaObjWasmLen(hdr) + xaObjWasmLen(body))) + 1))
	return alCons(11, xaObjWasmBs(body, xaObjWasmBs(reverse(hdr), xaObjWasmUleb(sz, acc))))
}

// Encode all function bodies of the code section.
func xaObjWasmEncCode(fs any, acc any) any {
	if (fs == nil) {
		return acc
	} else {
		return xaObjWasmEncCode(alTail(fs), xaObjWasmEncBody(alHead(fs), acc))
	}
}

// Encode the function-name subsection entries (index, name).
func xaObjWasmEncFnames(ns any, i any, acc any) any {
	if (ns == nil) {
		return acc
	} else {
		return xaObjWasmEncFnames(
			alTail(ns),
			alWrap((i + 1)),
			xaObjWasmName(alHead(ns), xaObjWasmUleb(i, acc)),
		)
	}
}

// Append a section `(id size content)` given its REVERSED content accumulator; skipped when `emit-p` is nil.
func xaObjWasmSection(id any, contentRev any, emitP any, acc any) any {
	if (!alTruthy(emitP)) {
		return acc
	} else {
		return xaObjWasmBs(reverse(contentRev), xaObjWasmUleb(xaObjWasmLen(contentRev), alCons(id, acc)))
	}
}

// Encode a module spec alist into the forward byte list of a binary .wasm module.
func xaObjWasmEmit(spec any) any {
	types := xaObjWasmSpecGet(spec, alSym("types"))
	imports := xaObjWasmSpecGet(spec, alSym("imports"))
	funcs := xaObjWasmSpecGet(spec, alSym("funcs"))
	table := xaObjWasmSpecGet(spec, alSym("table"))
	memory := xaObjWasmSpecGet(spec, alSym("memory"))
	tags := xaObjWasmSpecGet(spec, alSym("tags"))
	globals := xaObjWasmSpecGet(spec, alSym("globals"))
	exports := xaObjWasmSpecGet(spec, alSym("exports"))
	_ = xaObjWasmCheckExports(exports, map[any]any{})
	start := xaObjWasmSpecGet(spec, alSym("start"))
	elems := xaObjWasmSpecGet(spec, alSym("elems"))
	datas := xaObjWasmSpecGet(spec, alSym("datas"))
	names := xaObjWasmSpecGet(spec, alSym("names"))
	customs := xaObjWasmSpecGet(spec, alSym("customs"))
	a0 := xaObjWasmBs([]any{0, 97, 115, 109, 1, 0, 0, 0}, nil)
	a1 := xaObjWasmSection(
		1,
		xaObjWasmEncTypes(types, xaObjWasmUleb(xaObjWasmLen(types), nil)),
		(!(types == nil)),
		a0,
	)
	a2 := xaObjWasmSection(
		2,
		xaObjWasmEncImports(imports, xaObjWasmUleb(xaObjWasmLen(imports), nil)),
		(!(imports == nil)),
		a1,
	)
	a3 := xaObjWasmSection(
		3,
		xaObjWasmEncFuncsec(funcs, xaObjWasmUleb(xaObjWasmLen(funcs), nil)),
		(!(funcs == nil)),
		a2,
	)
	a4 := xaObjWasmSection(
		4,
		func() any { if (table == nil) { return nil }; return xaObjWasmLimits(nth(0, table), nth(1, table), []any{112, 1}) }(),
		(!(table == nil)),
		a3,
	)
	a5 := xaObjWasmSection(
		5,
		func() any { if (memory == nil) { return nil }; return xaObjWasmLimits(nth(0, memory), nth(1, memory), []any{1}) }(),
		(!(memory == nil)),
		a4,
	)
	a5t := xaObjWasmSection(
		13,
		xaObjWasmEncTags(tags, xaObjWasmUleb(xaObjWasmLen(tags), nil)),
		(!(tags == nil)),
		a5,
	)
	a6 := xaObjWasmSection(
		6,
		xaObjWasmEncGlobals(globals, xaObjWasmUleb(xaObjWasmLen(globals), nil)),
		(!(globals == nil)),
		a5t,
	)
	a7 := xaObjWasmSection(
		7,
		xaObjWasmEncExports(exports, xaObjWasmUleb(xaObjWasmLen(exports), nil)),
		(!(exports == nil)),
		a6,
	)
	a8 := xaObjWasmSection(
		8,
		func() any { if (start == nil) { return nil }; return xaObjWasmUleb(start, nil) }(),
		(!(start == nil)),
		a7,
	)
	a9 := xaObjWasmSection(
		9,
		xaObjWasmEncElems(elems, xaObjWasmUleb(xaObjWasmLen(elems), nil)),
		(!(elems == nil)),
		a8,
	)
	a10 := xaObjWasmSection(
		10,
		xaObjWasmEncCode(funcs, xaObjWasmUleb(xaObjWasmLen(funcs), nil)),
		(!(funcs == nil)),
		a9,
	)
	a11 := xaObjWasmSection(
		11,
		xaObjWasmEncDatas(datas, xaObjWasmUleb(xaObjWasmLen(datas), nil)),
		(!(datas == nil)),
		a10,
	)
	__th_1 := func() any {
		if (names == nil) {
			return a11
		} else {
			sub := xaObjWasmEncFnames(names, 0, xaObjWasmUleb(xaObjWasmLen(names), nil))
			sub1 := xaObjWasmBs(reverse(sub), xaObjWasmUleb(xaObjWasmLen(sub), []any{1}))
			content := xaObjWasmName("name", nil)
			return xaObjWasmSection(0, xaObjWasmBs(reverse(sub1), content), true, a11)
		}
	}()
	__th_2 := xaObjWasmEncCustoms(customs, __th_1)
	return reverse(__th_2)
}

// Append custom sections (name, raw string payload).
func xaObjWasmEncCustoms(cs any, acc any) any {
	if (cs == nil) {
		return acc
	} else {
		c := alHead(cs)
		return xaObjWasmEncCustoms(
			alTail(cs),
			xaObjWasmSection(
				0,
				xaObjWasmStrBytes(nth(1, c), 0, alLen(nth(1, c)), xaObjWasmName(nth(0, c), nil)),
				true,
				acc,
			),
		)
	}
}

// Encode exception tag entries (attribute 0 = exception, function type index).
func xaObjWasmEncTags(ts any, acc any) any {
	if (ts == nil) {
		return acc
	} else {
		return xaObjWasmEncTags(alTail(ts), xaObjWasmUleb(alHead(ts), alCons(0, acc)))
	}
}

// Build a small module exercising every section and the tail-call, br_table, memory and EH encoders.
func xaObjWasmSelftestSpec() any {
	i64 := xaObjWasmI64()
	i32 := xaObjWasmI32()
	b0 := func() any {
		__th_1 := nil
		__th_2 := xaObjWasmI64Const(0, __th_1)
		__th_3 := xaObjWasmLocalSet(1, __th_2)
		__th_4 := xaObjWasmBlock(64, __th_3)
		__th_5 := xaObjWasmLoop(64, __th_4)
		__th_6 := xaObjWasmLocalGet(0, __th_5)
		__th_7 := xaObjWasmOp(80, __th_6)
		__th_8 := xaObjWasmBrIf(1, __th_7)
		__th_9 := xaObjWasmBlock(64, __th_8)
		__th_10 := xaObjWasmI32Const(0, __th_9)
		__th_11 := xaObjWasmBrTable([]any{0, 0}, 0, __th_10)
		__th_12 := xaObjWasmEnd(__th_11)
		__th_13 := xaObjWasmLocalGet(1, __th_12)
		__th_14 := xaObjWasmLocalGet(0, __th_13)
		__th_15 := xaObjWasmOp(124, __th_14)
		__th_16 := xaObjWasmLocalSet(1, __th_15)
		__th_17 := xaObjWasmLocalGet(0, __th_16)
		__th_18 := xaObjWasmI64Const(1, __th_17)
		__th_19 := xaObjWasmOp(125, __th_18)
		__th_20 := xaObjWasmLocalSet(0, __th_19)
		__th_21 := xaObjWasmBr(0, __th_20)
		__th_22 := xaObjWasmEnd(__th_21)
		__th_23 := xaObjWasmEnd(__th_22)
		__th_24 := xaObjWasmLocalGet(1, __th_23)
		return xaObjWasmReturnCall(2, __th_24)
	}()
	b1 := func() any {
		__th_1 := nil
		__th_2 := xaObjWasmI32Const(4096, __th_1)
		__th_3 := xaObjWasmLocalGet(0, __th_2)
		__th_4 := xaObjWasmMem(55, 3, 0, __th_3)
		__th_5 := xaObjWasmI32Const(4096, __th_4)
		__th_6 := xaObjWasmMem(41, 3, 0, __th_5)
		__th_7 := xaObjWasmMemorySize(__th_6)
		return xaObjWasmDrop(__th_7)
	}()
	b2 := func() any {
		__th_1 := nil
		__th_2 := xaObjWasmTry(64, __th_1)
		__th_3 := xaObjWasmThrow(0, __th_2)
		__th_4 := xaObjWasmCatch(0, __th_3)
		__th_5 := xaObjWasmEnd(__th_4)
		__th_6 := xaObjWasmI64Const(-7046029254386353131, __th_5)
		__th_7 := xaObjWasmDrop(__th_6)
		__th_8 := xaObjWasmI64Const(5, __th_7)
		__th_9 := xaObjWasmI32Const(0, __th_8)
		return xaObjWasmReturnCallIndirect(0, __th_9)
	}()
	b3 := func() any {
		__th_1 := nil
		__th_2 := xaObjWasmCall(0, __th_1)
		__th_3 := xaObjWasmI64Const(alBigInt("9223372036854775808"), __th_2)
		__th_4 := xaObjWasmOp(133, __th_3)
		__th_5 := xaObjWasmGlobalSet(0, __th_4)
		__th_6 := xaObjWasmI32Const(1, __th_5)
		__th_7 := xaObjWasmMemoryGrow(__th_6)
		return xaObjWasmDrop(__th_7)
	}()
	return []any{
		alCons(alSym("types"), []any{[]any{[]any{i64}, []any{i64}}, []any{nil, []any{i64}}, []any{nil, nil}}),
		alCons(alSym("imports"), []any{[]any{"fixture", "init", 1}}),
		alCons(alSym("funcs"), []any{
			[]any{0, []any{i64}, reverse(b0)},
			[]any{0, nil, reverse(b1)},
			[]any{1, nil, reverse(b2)},
			[]any{2, nil, reverse(b3)},
		}),
		alCons(alSym("table"), []any{1, 1}),
		alCons(alSym("memory"), []any{1, 16}),
		alCons(alSym("tags"), []any{2}),
		alCons(alSym("globals"), []any{[]any{i64, true, reverse(xaObjWasmI64Const(0, nil))}}),
		alCons(alSym("exports"), []any{[]any{"sum", 0, 1}, []any{"eh", 0, 3}, []any{"memory", 2, 0}, []any{"g0", 3, 0}}),
		alCons(alSym("start"), 4),
		alCons(alSym("elems"), []any{[]any{0, []any{2}}}),
		alCons(alSym("datas"), []any{[]any{8192, []any{104, 105}}}),
		alCons(alSym("names"), []any{"fixture_init", "sum", "mem_rt", "eh", "fixture_start"}),
		alCons(alSym("customs"), []any{[]any{"alien.fixture", "encoder"}}),
	}
}

// Encode the self-test module (validated live by tests/multi_target/wasm32_e2e_test.aln under node/bun).
func xaObjWasmSelftestBytes() any {
	return xaObjWasmEmit(xaObjWasmSelftestSpec())
}

// CLI entry (`alien-compiler --call xa-obj-wasm-selftest-cli -- <out.wasm>`) writing the encoder self-test module.
// !caps: (!io !fs)
func xaObjWasmSelftestCli() any {
	av := xaObjCliAfterDd(sysArgv())
	out := func() any { if pairp(av) { return alHead(av) }; return "selftest.wasm" }()
	xaObjWriteFile(out, xaObjWasmSelftestBytes())
	return 0
}

