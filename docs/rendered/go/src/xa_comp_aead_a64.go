// [Alien pure view (go) | 57 fns, 0 structs | 0 effectful]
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
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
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

// Emit `dst = SubWord(src)` for a 32-bit word: broadcast it to all four columns so ShiftRows is the identity, then
// AESE against the zero key in v6 (clobbers v7).
// local
func xaA64aeSubword(acc any, dst any, src any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("v-dup-gpr"), alSym("s4"), 7, src}, __th_1)
	__th_3 := alCons([]any{alSym("v-aese"), 7, 6}, __th_2)
	return alCons([]any{alSym("v-umov-s"), dst, 7, 0}, __th_3)
}

// Store 32-bit words from registers `regs` to consecutive `[sp + off]` slots.
// local
func xaA64aeStoreWords(acc any, regs any, off any) any {
	if (regs == nil) {
		return acc
	} else {
		return xaA64aeStoreWords(
			alCons([]any{alSym("str-w"), alHead(regs), 31, off}, acc),
			alTail(regs),
			(off + 4),
		)
	}
}

// Load 32-bit words from `[base + off]` into registers `regs`.
// local
func xaA64aeLoadWords(acc any, regs any, base any, off any) any {
	if (regs == nil) {
		return acc
	} else {
		return xaA64aeLoadWords(
			alCons([]any{alSym("ldr-w"), alHead(regs), base, off}, acc),
			alTail(regs),
			base,
			(off + 4),
		)
	}
}

// Apply the FIPS 197 prefix chain `w[0] ^= t; w[i] ^= w[i-1]` over registers `regs`.
// local
func xaA64aeChain(acc any, prev any, regs any) any {
	if (regs == nil) {
		return acc
	} else {
		return xaA64aeChain(
			alCons([]any{alSym("eor-r"), alHead(regs), alHead(regs), prev}, acc),
			alHead(regs),
			alTail(regs),
		)
	}
}

// Emit one expansion step: `t` = SubWord(`src`) (rotated with rcon when `rcon` > 0), chain over `regs`, store at
// `[sp + off]` (uses x9, x10).
// local
func xaA64aeExpStep(acc any, src any, rcon any, regs any, off any) any {
	a0 := xaA64aeSubword(acc, 9, src)
	a1 := func() any {
		if (rcon > 0) {
			__th_1 := a0
			__th_2 := alCons([]any{alSym("ror-i32"), 9, 9, 8}, __th_1)
			__th_3 := alCons([]any{alSym("movz"), 10, rcon, 0}, __th_2)
			return alCons([]any{alSym("eor-r"), 9, 9, 10}, __th_3)
		} else {
			return a0
		}
	}()
	return xaA64aeStoreWords(xaA64aeChain(a1, 9, regs), regs, off)
}

// AES-128 schedule rounds from words x1..x4 into `[sp + off]`.
// local
func xaA64aeExp128Loop(acc any, rcons any, off any) any {
	if (rcons == nil) {
		return acc
	} else {
		return xaA64aeExp128Loop(
			xaA64aeExpStep(acc, 4, alHead(rcons), []any{1, 2, 3, 4}, off),
			alTail(rcons),
			(off + 16),
		)
	}
}

// AES-256 schedule rounds from words x1..x8: even keys from SubWord(RotWord(w7)) + rcon, odd keys from SubWord(w3).
// local
func xaA64aeExp256Loop(acc any, rcons any, off any) any {
	a1 := xaA64aeExpStep(acc, 8, alHead(rcons), []any{1, 2, 3, 4}, off)
	if (alTail(rcons) == nil) {
		return a1
	} else {
		return xaA64aeExp256Loop(
			xaA64aeExpStep(a1, 4, 0, []any{5, 6, 7, 8}, (off + 16)),
			alTail(rcons),
			(off + 32),
		)
	}
}

// Load round keys rk[i..nr] from `[sp + 16 * i]` into v(16 + i).
// local
func xaA64aeLoadKeys(acc any, i any, nr any) any {
	if (i > nr) {
		return acc
	} else {
		return xaA64aeLoadKeys(alCons([]any{alSym("ldr-q"), (16 + i), 31, (16 * i)}, acc), (i + 1), nr)
	}
}

// Expand the AES key at `[x11]` (`nr` = 10: 16 bytes, 14: 32 bytes) into `[sp + 0..]` and v16..v(16 + nr).
// Clobbers x1..x10, v6 and v7.
// local
func xaA64aeExpand(acc any, nr any) any {
	a0 := alCons([]any{alSym("v-movi0"), 6}, acc)
	return xaA64aeLoadKeys(
		func() any {
			if (nr == 14) {
				return xaA64aeExp256Loop(
					xaA64aeStoreWords(
						xaA64aeLoadWords(a0, []any{1, 2, 3, 4, 5, 6, 7, 8}, 11, 0),
						[]any{1, 2, 3, 4, 5, 6, 7, 8},
						0,
					),
					[]any{1, 2, 4, 8, 16, 32, 64},
					32,
				)
			} else {
				return xaA64aeExp128Loop(
					xaA64aeStoreWords(xaA64aeLoadWords(a0, []any{1, 2, 3, 4}, 11, 0), []any{1, 2, 3, 4}, 0),
					[]any{1, 2, 4, 8, 16, 32, 64, 128, 27, 54},
					16,
				)
			}
		}(),
		0,
		nr,
	)
}

// Apply AES rounds r..nr to block register `b` (AESE + AESMC pairs, final AESE + EOR with rk[nr]).
// local
func xaA64aeEnc1Loop(acc any, b any, r any, nr any) any {
	if (r == (nr - 1)) {
		return alCons([]any{alSym("v-eor"), b, b, (16 + nr)}, alCons([]any{alSym("v-aese"), b, (16 + r)}, acc))
	} else {
		return xaA64aeEnc1Loop(
			alCons([]any{alSym("v-aesmc"), b, b}, alCons([]any{alSym("v-aese"), b, (16 + r)}, acc)),
			b,
			(r + 1),
			nr,
		)
	}
}

// Encrypt block register `b` in place with `nr` rounds.
// local
func xaA64aeEnc1(acc any, b any, nr any) any {
	return xaA64aeEnc1Loop(acc, b, 0, nr)
}

// Apply AES rounds r..nr to the 4 independent blocks v0..v3, keeping fusible AESE/AESMC pairs adjacent.
// local
func xaA64aeEnc4Loop(acc any, r any, nr any) any {
	if (r == (nr - 1)) {
		__th_1 := acc
		__th_2 := alCons([]any{alSym("v-aese"), 0, (16 + r)}, __th_1)
		__th_3 := alCons([]any{alSym("v-aese"), 1, (16 + r)}, __th_2)
		__th_4 := alCons([]any{alSym("v-aese"), 2, (16 + r)}, __th_3)
		__th_5 := alCons([]any{alSym("v-aese"), 3, (16 + r)}, __th_4)
		__th_6 := alCons([]any{alSym("v-eor"), 0, 0, (16 + nr)}, __th_5)
		__th_7 := alCons([]any{alSym("v-eor"), 1, 1, (16 + nr)}, __th_6)
		__th_8 := alCons([]any{alSym("v-eor"), 2, 2, (16 + nr)}, __th_7)
		return alCons([]any{alSym("v-eor"), 3, 3, (16 + nr)}, __th_8)
	} else {
		return xaA64aeEnc4Loop(
			func() any {
				__th_1 := acc
				__th_2 := alCons([]any{alSym("v-aese"), 0, (16 + r)}, __th_1)
				__th_3 := alCons([]any{alSym("v-aesmc"), 0, 0}, __th_2)
				__th_4 := alCons([]any{alSym("v-aese"), 1, (16 + r)}, __th_3)
				__th_5 := alCons([]any{alSym("v-aesmc"), 1, 1}, __th_4)
				__th_6 := alCons([]any{alSym("v-aese"), 2, (16 + r)}, __th_5)
				__th_7 := alCons([]any{alSym("v-aesmc"), 2, 2}, __th_6)
				__th_8 := alCons([]any{alSym("v-aese"), 3, (16 + r)}, __th_7)
				return alCons([]any{alSym("v-aesmc"), 3, 3}, __th_8)
			}(),
			(r + 1),
			nr,
		)
	}
}

// Start a 128x128 product of block register `a` by H power `h`: v4 = a.lo*h.lo, v5 = a.hi*h.hi,
// v6 = a.hi*h.lo ^ a.lo*h.hi (clobbers `a` and v7).
// local
func xaA64aeMulFirst(acc any, a any, h any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("v-pmull"), 4, a, h}, __th_1)
	__th_3 := alCons([]any{alSym("v-pmull2"), 5, a, h}, __th_2)
	__th_4 := alCons([]any{alSym("v-ext"), a, a, a, 8}, __th_3)
	__th_5 := alCons([]any{alSym("v-pmull"), 6, a, h}, __th_4)
	__th_6 := alCons([]any{alSym("v-pmull2"), 7, a, h}, __th_5)
	return alCons([]any{alSym("v-eor"), 6, 6, 7}, __th_6)
}

// Accumulate a further product `a * h` into v4/v5/v6 (clobbers `a` and v7).
// local
func xaA64aeMulAcc(acc any, a any, h any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("v-pmull"), 7, a, h}, __th_1)
	__th_3 := alCons([]any{alSym("v-eor"), 4, 4, 7}, __th_2)
	__th_4 := alCons([]any{alSym("v-pmull2"), 7, a, h}, __th_3)
	__th_5 := alCons([]any{alSym("v-eor"), 5, 5, 7}, __th_4)
	__th_6 := alCons([]any{alSym("v-ext"), a, a, a, 8}, __th_5)
	__th_7 := alCons([]any{alSym("v-pmull"), 7, a, h}, __th_6)
	__th_8 := alCons([]any{alSym("v-eor"), 6, 6, 7}, __th_7)
	__th_9 := alCons([]any{alSym("v-pmull2"), 7, a, h}, __th_8)
	return alCons([]any{alSym("v-eor"), 6, 6, 7}, __th_9)
}

// Reduce the 256-bit product (lo v4, hi v5, middle v6) into `out`: fold word 3 then word 2 by 0x87 (v15).
// local
func xaA64aeReduce(acc any, out any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("v-ext"), 7, 4, 5, 8}, __th_1)
	__th_3 := alCons([]any{alSym("v-eor"), 6, 6, 7}, __th_2)
	__th_4 := alCons([]any{alSym("v-pmull2"), 7, 5, 15}, __th_3)
	__th_5 := alCons([]any{alSym("v-eor"), 6, 6, 7}, __th_4)
	__th_6 := alCons([]any{alSym("v-pmull2"), 7, 6, 15}, __th_5)
	__th_7 := alCons([]any{alSym("v-zip1-d"), out, 4, 6}, __th_6)
	return alCons([]any{alSym("v-eor"), out, out, 7}, __th_7)
}

// GHASH one raw block in v0 into X (v8): X = (X ^ rbit(v0)) * H.
// local
func xaA64aeHash1(acc any) any {
	return xaA64aeReduce(
		xaA64aeMulFirst(
			func() any {
				__th_1 := acc
				__th_2 := alCons([]any{alSym("v-rbit"), 0, 0}, __th_1)
				return alCons([]any{alSym("v-eor"), 0, 0, 8}, __th_2)
			}(),
			0,
			11,
		),
		8,
	)
}

// GHASH 4 raw blocks v0..v3 with one reduction: X = (X ^ C0) * H^4 ^ C1 * H^3 ^ C2 * H^2 ^ C3 * H.
// local
func xaA64aeHash4(acc any) any {
	a0 := func() any {
		__th_1 := acc
		__th_2 := alCons([]any{alSym("v-rbit"), 0, 0}, __th_1)
		__th_3 := alCons([]any{alSym("v-rbit"), 1, 1}, __th_2)
		__th_4 := alCons([]any{alSym("v-rbit"), 2, 2}, __th_3)
		__th_5 := alCons([]any{alSym("v-rbit"), 3, 3}, __th_4)
		return alCons([]any{alSym("v-eor"), 0, 0, 8}, __th_5)
	}()
	a1 := xaA64aeMulAcc(xaA64aeMulFirst(a0, 0, 14), 1, 13)
	return xaA64aeReduce(xaA64aeMulAcc(xaA64aeMulAcc(a1, 2, 12), 3, 11), 8)
}

// Copy `cnt` (1..15) bytes from `[src]` into the zeroed `[sp + 240]` block and load it into v0. The up-counting
// frame index x16 = 240 + i < 240 + cnt bounds every stack store to the block (clobbers `src`, `cnt`, x16, x17).
// local
func xaA64aePartial(acc any, lbl any, src any, cnt any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("str-x"), 31, 31, 240}, __th_1)
	__th_3 := alCons([]any{alSym("str-x"), 31, 31, 248}, __th_2)
	__th_4 := alCons([]any{alSym("movz"), 16, 240, 0}, __th_3)
	__th_5 := alCons([]any{alSym("sub-i"), src, src, 240}, __th_4)
	__th_6 := alCons([]any{alSym("add-i"), cnt, cnt, 240}, __th_5)
	__th_7 := alCons([]any{alSym("lbl"), lbl}, __th_6)
	__th_8 := alCons([]any{alSym("ldr-rb"), 17, src, 16, 0}, __th_7)
	__th_9 := alCons([]any{alSym("str-rb"), 17, 31, 16, 0}, __th_8)
	__th_10 := alCons([]any{alSym("add-i"), 16, 16, 1}, __th_9)
	__th_11 := alCons([]any{alSym("cmp-r"), 16, cnt}, __th_10)
	__th_12 := alCons([]any{alSym("bcond"), "lo", lbl}, __th_11)
	return alCons([]any{alSym("ldr-q"), 0, 31, 240}, __th_12)
}

// GHASH `len` bytes at `[ptr]` (4-block aggregated, then 1-block, then zero-padded partial) into X; label prefix
// `p` must be unique per call site. Clobbers `ptr` and `len` (the partial-block copy leaves them biased, not at
// the buffer end), so callers reload them before reuse.
// local
func xaA64aeHashBuf(acc any, p any, ptr any, len_2 any) any {
	a0 := func() any {
		__th_1 := acc
		__th_2 := alCons([]any{alSym("lbl"), alCat(p, "4")}, __th_1)
		__th_3 := alCons([]any{alSym("cmp-i"), len_2, 64}, __th_2)
		__th_4 := alCons([]any{alSym("bcond"), "lo", alCat(p, "1")}, __th_3)
		__th_5 := alCons([]any{alSym("ldr-q"), 0, ptr, 0}, __th_4)
		__th_6 := alCons([]any{alSym("ldr-q"), 1, ptr, 16}, __th_5)
		__th_7 := alCons([]any{alSym("ldr-q"), 2, ptr, 32}, __th_6)
		__th_8 := alCons([]any{alSym("ldr-q"), 3, ptr, 48}, __th_7)
		__th_9 := alCons([]any{alSym("add-i"), ptr, ptr, 64}, __th_8)
		return alCons([]any{alSym("sub-i"), len_2, len_2, 64}, __th_9)
	}()
	a1 := func() any {
		__th_1 := xaA64aeHash4(a0)
		__th_2 := alCons([]any{alSym("b"), alCat(p, "4")}, __th_1)
		__th_3 := alCons([]any{alSym("lbl"), alCat(p, "1")}, __th_2)
		__th_4 := alCons([]any{alSym("cmp-i"), len_2, 16}, __th_3)
		__th_5 := alCons([]any{alSym("bcond"), "lo", alCat(p, "r")}, __th_4)
		__th_6 := alCons([]any{alSym("ldr-q"), 0, ptr, 0}, __th_5)
		__th_7 := alCons([]any{alSym("add-i"), ptr, ptr, 16}, __th_6)
		return alCons([]any{alSym("sub-i"), len_2, len_2, 16}, __th_7)
	}()
	a2 := func() any {
		__th_1 := xaA64aeHash1(a1)
		__th_2 := alCons([]any{alSym("b"), alCat(p, "1")}, __th_1)
		__th_3 := alCons([]any{alSym("lbl"), alCat(p, "r")}, __th_2)
		return alCons([]any{alSym("cbz"), len_2, alCat(p, "d")}, __th_3)
	}()
	return alCons([]any{alSym("lbl"), alCat(p, "d")}, xaA64aeHash1(xaA64aePartial(a2, alCat(p, "c"), ptr, len_2)))
}

// Advance the CTR state and write the next big-endian counter block into `b`.
// local
func xaA64aeCtrNext(acc any, b any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("v-add"), alSym("s4"), 9, 9, 10}, __th_1)
	return alCons([]any{alSym("v-rev32"), b, 9}, __th_2)
}

// Emit the leaf prologue: frame, d8..d15 saves, ctx in x15, key schedule for `nr` rounds.
// local
func xaA64aeGcmPrologue(acc any, nr any) any {
	return xaA64aeExpand(
		func() any {
			__th_1 := acc
			__th_2 := alCons([]any{alSym("sub-i"), 31, 31, 352}, __th_1)
			__th_3 := alCons([]any{alSym("stp-d-off"), 8, 9, 31, 36}, __th_2)
			__th_4 := alCons([]any{alSym("stp-d-off"), 10, 11, 31, 38}, __th_3)
			__th_5 := alCons([]any{alSym("stp-d-off"), 12, 13, 31, 40}, __th_4)
			__th_6 := alCons([]any{alSym("stp-d-off"), 14, 15, 31, 42}, __th_5)
			__th_7 := alCons([]any{alSym("mov-rr"), 15, 0}, __th_6)
			return alCons([]any{alSym("ldr-x"), 11, 15, 0}, __th_7)
		}(),
		nr,
	)
}

// Emit GCM setup: G, H^1..H^4, J0, E(K, J0) at `[sp + 256]`, CTR state, increment, zero X, ctx fields in x2..x9.
// local
func xaA64aeGcmSetup(acc any, nr any) any {
	a0 := func() any {
		__th_1 := xaA64aeEnc1(
			func() any {
				__th_1 := acc
				__th_2 := alCons([]any{alSym("movz"), 9, 135, 0}, __th_1)
				__th_3 := alCons([]any{alSym("v-dup-gpr"), alSym("d2"), 15, 9}, __th_2)
				return alCons([]any{alSym("v-movi0"), 0}, __th_3)
			}(),
			0,
			nr,
		)
		__th_2 := alCons([]any{alSym("v-rbit"), 11, 0}, __th_1)
		return alCons([]any{alSym("v-mov"), 0, 11}, __th_2)
	}()
	a1 := xaA64aeReduce(xaA64aeMulFirst(a0, 0, 11), 12)
	a2 := xaA64aeReduce(xaA64aeMulFirst(alCons([]any{alSym("v-mov"), 0, 12}, a1), 0, 11), 13)
	a3 := xaA64aeReduce(xaA64aeMulFirst(alCons([]any{alSym("v-mov"), 0, 13}, a2), 0, 11), 14)
	a4 := func() any {
		__th_1 := a3
		__th_2 := alCons([]any{alSym("ldr-x"), 2, 15, 8}, __th_1)
		__th_3 := alCons([]any{alSym("ldr-x"), 10, 2, 0}, __th_2)
		__th_4 := alCons([]any{alSym("ldr-w"), 11, 2, 8}, __th_3)
		__th_5 := alCons([]any{alSym("str-x"), 10, 31, 240}, __th_4)
		__th_6 := alCons([]any{alSym("str-w"), 11, 31, 248}, __th_5)
		__th_7 := alCons([]any{alSym("movz"), 12, 256, 1}, __th_6)
		__th_8 := alCons([]any{alSym("str-w"), 12, 31, 252}, __th_7)
		__th_9 := alCons([]any{alSym("ldr-q"), 9, 31, 240}, __th_8)
		return alCons([]any{alSym("v-mov"), 0, 9}, __th_9)
	}()
	__th_1 := xaA64aeEnc1(a4, 0, nr)
	__th_2 := alCons([]any{alSym("str-q"), 0, 31, 256}, __th_1)
	__th_3 := alCons([]any{alSym("v-rev32"), 9, 9}, __th_2)
	__th_4 := alCons([]any{alSym("v-movi0"), 10}, __th_3)
	__th_5 := alCons([]any{alSym("movz"), 12, 1, 0}, __th_4)
	__th_6 := alCons([]any{alSym("v-ins-s"), 10, 12, 3}, __th_5)
	__th_7 := alCons([]any{alSym("v-movi0"), 8}, __th_6)
	__th_8 := alCons([]any{alSym("ldr-x"), 3, 15, 16}, __th_7)
	__th_9 := alCons([]any{alSym("ldr-x"), 4, 15, 24}, __th_8)
	__th_10 := alCons([]any{alSym("ldr-x"), 5, 15, 32}, __th_9)
	__th_11 := alCons([]any{alSym("ldr-x"), 6, 15, 40}, __th_10)
	__th_12 := alCons([]any{alSym("ldr-x"), 7, 15, 48}, __th_11)
	__th_13 := alCons([]any{alSym("ldr-x"), 8, 15, 56}, __th_12)
	return alCons([]any{alSym("ldr-x"), 9, 15, 64}, __th_13)
}

// Emit the 4-block and 1-block CTR loops (x10 = in, x11 = remaining, x12 = out); seal hashes each ciphertext group.
// local
func xaA64aeGcmCtrBulk(acc any, nr any, p any) any {
	a0 := func() any {
		__th_1 := acc
		__th_2 := alCons([]any{alSym("lbl"), alCat(p, "_ctr")}, __th_1)
		__th_3 := alCons([]any{alSym("mov-rr"), 10, 5}, __th_2)
		__th_4 := alCons([]any{alSym("mov-rr"), 11, 6}, __th_3)
		__th_5 := alCons([]any{alSym("mov-rr"), 12, 7}, __th_4)
		__th_6 := alCons([]any{alSym("lbl"), alCat(p, "_b4")}, __th_5)
		__th_7 := alCons([]any{alSym("cmp-i"), 11, 64}, __th_6)
		return alCons([]any{alSym("bcond"), "lo", alCat(p, "_b1")}, __th_7)
	}()
	a1 := xaA64aeCtrNext(xaA64aeCtrNext(xaA64aeCtrNext(xaA64aeCtrNext(a0, 0), 1), 2), 3)
	a2 := func() any {
		__th_1 := xaA64aeEnc4Loop(a1, 0, nr)
		__th_2 := alCons([]any{alSym("ldr-q"), 4, 10, 0}, __th_1)
		__th_3 := alCons([]any{alSym("ldr-q"), 5, 10, 16}, __th_2)
		__th_4 := alCons([]any{alSym("ldr-q"), 6, 10, 32}, __th_3)
		__th_5 := alCons([]any{alSym("ldr-q"), 7, 10, 48}, __th_4)
		__th_6 := alCons([]any{alSym("v-eor"), 0, 0, 4}, __th_5)
		__th_7 := alCons([]any{alSym("v-eor"), 1, 1, 5}, __th_6)
		__th_8 := alCons([]any{alSym("v-eor"), 2, 2, 6}, __th_7)
		__th_9 := alCons([]any{alSym("v-eor"), 3, 3, 7}, __th_8)
		__th_10 := alCons([]any{alSym("str-q"), 0, 12, 0}, __th_9)
		__th_11 := alCons([]any{alSym("str-q"), 1, 12, 16}, __th_10)
		__th_12 := alCons([]any{alSym("str-q"), 2, 12, 32}, __th_11)
		__th_13 := alCons([]any{alSym("str-q"), 3, 12, 48}, __th_12)
		__th_14 := alCons([]any{alSym("add-i"), 10, 10, 64}, __th_13)
		__th_15 := alCons([]any{alSym("add-i"), 12, 12, 64}, __th_14)
		__th_16 := alCons([]any{alSym("sub-i"), 11, 11, 64}, __th_15)
		return alCons([]any{alSym("cbnz"), 9, alCat(p, "_b4")}, __th_16)
	}()
	a3 := func() any {
		__th_1 := xaA64aeHash4(a2)
		__th_2 := alCons([]any{alSym("b"), alCat(p, "_b4")}, __th_1)
		__th_3 := alCons([]any{alSym("lbl"), alCat(p, "_b1")}, __th_2)
		__th_4 := alCons([]any{alSym("cmp-i"), 11, 16}, __th_3)
		return alCons([]any{alSym("bcond"), "lo", alCat(p, "_rem")}, __th_4)
	}()
	a4 := func() any {
		__th_1 := xaA64aeEnc1(xaA64aeCtrNext(a3, 0), 0, nr)
		__th_2 := alCons([]any{alSym("ldr-q"), 4, 10, 0}, __th_1)
		__th_3 := alCons([]any{alSym("v-eor"), 0, 0, 4}, __th_2)
		__th_4 := alCons([]any{alSym("str-q"), 0, 12, 0}, __th_3)
		__th_5 := alCons([]any{alSym("add-i"), 10, 10, 16}, __th_4)
		__th_6 := alCons([]any{alSym("add-i"), 12, 12, 16}, __th_5)
		__th_7 := alCons([]any{alSym("sub-i"), 11, 11, 16}, __th_6)
		return alCons([]any{alSym("cbnz"), 9, alCat(p, "_b1")}, __th_7)
	}()
	return alCons([]any{alSym("b"), alCat(p, "_b1")}, xaA64aeHash1(a4))
}

// Emit the 1..15 byte CTR tail: keystream at `[sp + 240]`, ciphertext copy zero-padded at `[sp + 272]` for seal. The
// up-counting frame index x16 = 240 + i < 240 + x11 (x17 = x16 + 32) bounds every stack access to those blocks.
// local
func xaA64aeGcmCtrTail(acc any, nr any, p any) any {
	a0 := func() any {
		__th_1 := xaA64aeEnc1(
			xaA64aeCtrNext(
				func() any {
					__th_1 := acc
					__th_2 := alCons([]any{alSym("lbl"), alCat(p, "_rem")}, __th_1)
					return alCons([]any{alSym("cbz"), 11, alCat(p, "_pdone")}, __th_2)
				}(),
				0,
			),
			0,
			nr,
		)
		__th_2 := alCons([]any{alSym("str-q"), 0, 31, 240}, __th_1)
		__th_3 := alCons([]any{alSym("str-x"), 31, 31, 272}, __th_2)
		__th_4 := alCons([]any{alSym("str-x"), 31, 31, 280}, __th_3)
		__th_5 := alCons([]any{alSym("movz"), 16, 240, 0}, __th_4)
		__th_6 := alCons([]any{alSym("sub-i"), 10, 10, 240}, __th_5)
		__th_7 := alCons([]any{alSym("sub-i"), 12, 12, 240}, __th_6)
		__th_8 := alCons([]any{alSym("add-i"), 11, 11, 240}, __th_7)
		__th_9 := alCons([]any{alSym("lbl"), alCat(p, "_rlp")}, __th_8)
		__th_10 := alCons([]any{alSym("ldr-rb"), 13, 10, 16, 0}, __th_9)
		__th_11 := alCons([]any{alSym("ldr-rb"), 14, 31, 16, 0}, __th_10)
		__th_12 := alCons([]any{alSym("eor-r"), 13, 13, 14}, __th_11)
		__th_13 := alCons([]any{alSym("str-rb"), 13, 12, 16, 0}, __th_12)
		__th_14 := alCons([]any{alSym("add-i"), 17, 16, 32}, __th_13)
		__th_15 := alCons([]any{alSym("str-rb"), 13, 31, 17, 0}, __th_14)
		__th_16 := alCons([]any{alSym("add-i"), 16, 16, 1}, __th_15)
		__th_17 := alCons([]any{alSym("cmp-r"), 16, 11}, __th_16)
		__th_18 := alCons([]any{alSym("bcond"), "lo", alCat(p, "_rlp")}, __th_17)
		__th_19 := alCons([]any{alSym("cbnz"), 9, alCat(p, "_ok")}, __th_18)
		return alCons([]any{alSym("ldr-q"), 0, 31, 272}, __th_19)
	}()
	__th_1 := xaA64aeHash1(a0)
	__th_2 := alCons([]any{alSym("lbl"), alCat(p, "_pdone")}, __th_1)
	return alCons([]any{alSym("cbnz"), 9, alCat(p, "_ok")}, __th_2)
}

// Emit the length block, tag computation, seal store / open constant-time compare, and the common epilogue, which
// restores d8..d15 and then zeroes v0..v7, v16..v31 and the key schedule / scratch frame [sp + 0, 288).
// local
func xaA64aeGcmFinal(acc any, p any) any {
	a0 := func() any {
		__th_1 := acc
		__th_2 := alCons([]any{alSym("lbl"), alCat(p, "_len")}, __th_1)
		__th_3 := alCons([]any{alSym("ldr-x"), 13, 15, 24}, __th_2)
		__th_4 := alCons([]any{alSym("ldr-x"), 14, 15, 40}, __th_3)
		__th_5 := alCons([]any{alSym("ubfm"), 13, 13, 61, 60}, __th_4)
		__th_6 := alCons([]any{alSym("ubfm"), 14, 14, 61, 60}, __th_5)
		__th_7 := alCons([]any{alSym("rev"), 13, 13}, __th_6)
		__th_8 := alCons([]any{alSym("rev"), 14, 14}, __th_7)
		__th_9 := alCons([]any{alSym("str-x"), 13, 31, 240}, __th_8)
		__th_10 := alCons([]any{alSym("str-x"), 14, 31, 248}, __th_9)
		return alCons([]any{alSym("ldr-q"), 0, 31, 240}, __th_10)
	}()
	__th_1 := xaA64aeHash1(a0)
	__th_2 := alCons([]any{alSym("v-rbit"), 0, 8}, __th_1)
	__th_3 := alCons([]any{alSym("ldr-q"), 1, 31, 256}, __th_2)
	__th_4 := alCons([]any{alSym("v-eor"), 0, 0, 1}, __th_3)
	__th_5 := alCons([]any{alSym("cbz"), 9, alCat(p, "_st")}, __th_4)
	__th_6 := alCons([]any{alSym("ldr-q"), 1, 8, 0}, __th_5)
	__th_7 := alCons([]any{alSym("v-eor"), 0, 0, 1}, __th_6)
	__th_8 := alCons([]any{alSym("v-umov-d"), 13, 0, 0}, __th_7)
	__th_9 := alCons([]any{alSym("v-umov-d"), 14, 0, 1}, __th_8)
	__th_10 := alCons([]any{alSym("orr-r"), 13, 13, 14}, __th_9)
	__th_11 := alCons([]any{alSym("cbz"), 13, alCat(p, "_ctr")}, __th_10)
	__th_12 := alCons([]any{alSym("movz"), 0, 0, 0}, __th_11)
	__th_13 := alCons([]any{alSym("b"), alCat(p, "_ret")}, __th_12)
	__th_14 := alCons([]any{alSym("lbl"), alCat(p, "_st")}, __th_13)
	__th_15 := alCons([]any{alSym("str-q"), 0, 8, 0}, __th_14)
	__th_16 := alCons([]any{alSym("lbl"), alCat(p, "_ok")}, __th_15)
	__th_17 := alCons([]any{alSym("movz"), 0, 1, 0}, __th_16)
	__th_18 := alCons([]any{alSym("lbl"), alCat(p, "_ret")}, __th_17)
	__th_19 := alCons([]any{alSym("ldp-d-off"), 8, 9, 31, 36}, __th_18)
	__th_20 := alCons([]any{alSym("ldp-d-off"), 10, 11, 31, 38}, __th_19)
	__th_21 := alCons([]any{alSym("ldp-d-off"), 12, 13, 31, 40}, __th_20)
	__th_22 := alCons([]any{alSym("ldp-d-off"), 14, 15, 31, 42}, __th_21)
	__th_23 := xaA64aeWipeTail(288, __th_22)
	__th_24 := alCons([]any{alSym("add-i"), 31, 31, 352}, __th_23)
	__th_25 := alCons([]any{alSym("str-x"), 31, 28, 224}, __th_24)
	return alCons([]any{alSym("ret")}, __th_25)
}

// Emit a complete AES-GCM leaf at label `lbl` for `nr` rounds with local label prefix `p`.
// Flow: AAD hash; open hashes the ciphertext, verifies, then runs CTR; seal runs CTR + hash, then the tag.
// local
func xaA64aeGcmIr(lbl any, nr any, p any) any {
	a0 := xaA64aeGcmSetup(xaA64aeGcmPrologue([]any{[]any{alSym("lbl"), lbl}}, nr), nr)
	a1 := alCons([]any{alSym("cbz"), 9, alCat(p, "_ctr")}, xaA64aeHashBuf(a0, alCat(p, "_aad"), 3, 4))
	a2 := func() any {
		__th_1 := a1
		__th_2 := alCons([]any{alSym("mov-rr"), 10, 5}, __th_1)
		return alCons([]any{alSym("mov-rr"), 11, 6}, __th_2)
	}()
	a3 := alCons([]any{alSym("b"), alCat(p, "_len")}, xaA64aeHashBuf(a2, alCat(p, "_auth"), 10, 11))
	a4 := xaA64aeGcmCtrTail(xaA64aeGcmCtrBulk(a3, nr, p), nr, p)
	return reverse(xaA64aeGcmFinal(a4, p))
}

// Zero v0..v7 and v16..v31, then store v0 over the frame `[sp + 0, n)` (round keys and scratch blocks), so no key
// schedule, keystream or GHASH state survives a leaf's return.
// local
func xaA64aeWipeTail(n any, acc any) any {
	return xaA64aeWipeFrame(
		xaA64aeZeroVregs(
			acc,
			[]any{0, 1, 2, 3, 4, 5, 6, 7, 16, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31},
		),
		0,
		n,
	)
}

// Emit zero stores of v0 over `[sp + off, n)` in 16-byte steps.
// local
func xaA64aeWipeFrame(acc any, off any, n any) any {
	if (off >= n) {
		return acc
	} else {
		return xaA64aeWipeFrame(alCons([]any{alSym("str-q"), 0, 31, off}, acc), (off + 16), n)
	}
}

// Emit `rt_aead_aes128_ecb_hw(x0 = ctx {key, in, out}) -> 0` at label `lbl` (uses v0, v6, v7, v16..v26 only; the
// registers and the 176-byte key schedule frame are zeroed before return).
// local
func xaA64aeEcbIr(lbl any) any {
	a0 := xaA64aeExpand(
		func() any {
			__th_1 := []any{[]any{alSym("lbl"), lbl}}
			__th_2 := alCons([]any{alSym("sub-i"), 31, 31, 176}, __th_1)
			return alCons([]any{alSym("ldr-x"), 11, 0, 0}, __th_2)
		}(),
		10,
	)
	return reverse(
		func() any {
			__th_1 := xaA64aeEnc1(
				func() any {
					__th_1 := a0
					__th_2 := alCons([]any{alSym("ldr-x"), 12, 0, 8}, __th_1)
					return alCons([]any{alSym("ldr-q"), 0, 12, 0}, __th_2)
				}(),
				0,
				10,
			)
			__th_2 := alCons([]any{alSym("ldr-x"), 13, 0, 16}, __th_1)
			__th_3 := alCons([]any{alSym("str-q"), 0, 13, 0}, __th_2)
			__th_4 := xaA64aeWipeTail(176, __th_3)
			__th_5 := alCons([]any{alSym("add-i"), 31, 31, 176}, __th_4)
			__th_6 := alCons([]any{alSym("movz"), 0, 0, 0}, __th_5)
			__th_7 := alCons([]any{alSym("str-x"), 31, 28, 224}, __th_6)
			return alCons([]any{alSym("ret")}, __th_7)
		}(),
	)
}

// Little-endian 32-bit word of the bytes of `s` at `off..off+3`, zero past the end.
// local
func xaA64aeStrU32(s any, off any) any {
	b0 := func() any { if (off < alLen(s)) { return alAt(s, off) }; return 0 }()
	b1 := func() any { if ((off + 1) < alLen(s)) { return alAt(s, (off + 1)) }; return 0 }()
	b2 := func() any { if ((off + 2) < alLen(s)) { return alAt(s, (off + 2)) }; return 0 }()
	b3 := func() any { if ((off + 3) < alLen(s)) { return alAt(s, (off + 3)) }; return 0 }()
	return (b0 + (256 * (b1 + (256 * (b2 + (256 * b3))))))
}

// Materialize the NUL-terminated string `s` at `[sp + off..]` with movz/movk + str-w (uses x12).
// local
func xaA64aeStackStr(acc any, s any, off any) any {
	if (off > alLen(s)) {
		return acc
	} else {
		return xaA64aeStackStr(
			alCons([]any{alSym("str-w"), 12, 31, off}, xaBeA64EmitImm64Onto(12, xaA64aeStrU32(s, off), acc)),
			s,
			(off + 4),
		)
	}
}

// Emit `rt_aead_hw_probe(x0) -> flags` at label `lbl`: 1 = portable, bit 5 (32) = NEON ChaCha20 keystream leaf
// (baseline Advanced SIMD), bit 1 (2) = AESE + PMULL usable. Walks the saved envp (an exact `ALIEN_NO_HW_AEAD=1`
// forces 1) and then the auxv after it for AT_HWCAP (16) bits 3 (AES) and 4 (PMULL). A zero `rt_cli_envp` (C-main
// embeddings) reports the portable path.
// local
func xaA64aeProbeIr(lbl any) any {
	a0 := xaA64aeStackStr(
		alCons([]any{alSym("sub-i"), 31, 31, 32}, []any{[]any{alSym("lbl"), lbl}}),
		"ALIEN_NO_HW_AEAD=1",
		0,
	)
	return reverse(
		func() any {
			__th_1 := a0
			__th_2 := alCons([]any{alSym("adr-lbl"), 9, "rt_cli_envp"}, __th_1)
			__th_3 := alCons([]any{alSym("ldr-x"), 9, 9, 0}, __th_2)
			__th_4 := alCons([]any{alSym("movz"), 0, 1, 0}, __th_3)
			__th_5 := alCons([]any{alSym("cbz"), 9, ".La_aeadp_ret"}, __th_4)
			__th_6 := alCons([]any{alSym("lbl"), ".La_aeadp_env"}, __th_5)
			__th_7 := alCons([]any{alSym("ldr-x"), 10, 9, 0}, __th_6)
			__th_8 := alCons([]any{alSym("add-i"), 9, 9, 8}, __th_7)
			__th_9 := alCons([]any{alSym("cbz"), 10, ".La_aeadp_aux0"}, __th_8)
			__th_10 := alCons([]any{alSym("add-i"), 11, 31, 0}, __th_9)
			__th_11 := alCons([]any{alSym("lbl"), ".La_aeadp_cmp"}, __th_10)
			__th_12 := alCons([]any{alSym("ldr-b"), 12, 10, 0}, __th_11)
			__th_13 := alCons([]any{alSym("ldr-b"), 13, 11, 0}, __th_12)
			__th_14 := alCons([]any{alSym("cmp-r"), 12, 13}, __th_13)
			__th_15 := alCons([]any{alSym("bcond"), "ne", ".La_aeadp_env"}, __th_14)
			__th_16 := alCons([]any{alSym("cbz"), 13, ".La_aeadp_ret"}, __th_15)
			__th_17 := alCons([]any{alSym("add-i"), 10, 10, 1}, __th_16)
			__th_18 := alCons([]any{alSym("add-i"), 11, 11, 1}, __th_17)
			__th_19 := alCons([]any{alSym("b"), ".La_aeadp_cmp"}, __th_18)
			__th_20 := alCons([]any{alSym("lbl"), ".La_aeadp_aux0"}, __th_19)
			__th_21 := alCons([]any{alSym("movz"), 0, 33, 0}, __th_20)
			__th_22 := alCons([]any{alSym("lbl"), ".La_aeadp_aux"}, __th_21)
			__th_23 := alCons([]any{alSym("ldr-x"), 10, 9, 0}, __th_22)
			__th_24 := alCons([]any{alSym("ldr-x"), 11, 9, 8}, __th_23)
			__th_25 := alCons([]any{alSym("add-i"), 9, 9, 16}, __th_24)
			__th_26 := alCons([]any{alSym("cbz"), 10, ".La_aeadp_ret"}, __th_25)
			__th_27 := alCons([]any{alSym("cmp-i"), 10, 16}, __th_26)
			__th_28 := alCons([]any{alSym("bcond"), "ne", ".La_aeadp_aux"}, __th_27)
			__th_29 := alCons([]any{alSym("tbz"), 11, 3, ".La_aeadp_ret"}, __th_28)
			__th_30 := alCons([]any{alSym("tbz"), 11, 4, ".La_aeadp_ret"}, __th_29)
			__th_31 := alCons([]any{alSym("movz"), 0, 35, 0}, __th_30)
			__th_32 := alCons([]any{alSym("lbl"), ".La_aeadp_ret"}, __th_31)
			__th_33 := alCons([]any{alSym("add-i"), 31, 31, 32}, __th_32)
			__th_34 := alCons([]any{alSym("str-x"), 31, 28, 224}, __th_33)
			return alCons([]any{alSym("ret")}, __th_34)
		}(),
	)
}

// Emit `x = rotl(x, n)` on 4 lanes through the temporary `t` (rotate by 16 is one REV32 on halfwords).
// local
func xaA64ccRot(acc any, x any, t any, n any) any {
	if (n == 16) {
		return alCons([]any{alSym("v-rev32-h"), x, x}, acc)
	} else {
		__th_1 := acc
		__th_2 := alCons([]any{alSym("v-shl-s4"), t, x, n}, __th_1)
		__th_3 := alCons([]any{alSym("v-sri-s4"), t, x, (32 - n)}, __th_2)
		return alCons([]any{alSym("v-mov"), x, t}, __th_3)
	}
}

// Emit `w[x] += w[y]` (4 lanes) for every quarter round in `qs`.
// local
func xaA64ccAdds(acc any, qs any, x any, y any) any {
	if (qs == nil) {
		return acc
	} else {
		return xaA64ccAdds(
			alCons([]any{alSym("v-add"), alSym("s4"), nth(x, alHead(qs)), nth(x, alHead(qs)), nth(y, alHead(qs))}, acc),
			alTail(qs),
			x,
			y,
		)
	}
}

// Emit `w[z] ^= w[x]` for every quarter round in `qs`.
// local
func xaA64ccEors(acc any, qs any, z any, x any) any {
	if (qs == nil) {
		return acc
	} else {
		return xaA64ccEors(
			alCons([]any{alSym("v-eor"), nth(z, alHead(qs)), nth(z, alHead(qs)), nth(x, alHead(qs))}, acc),
			alTail(qs),
			z,
			x,
		)
	}
}

// Rotate word `z` of every quarter round in `qs` by `n`, each through its own temporary from v`t`.
// local
func xaA64ccRots(acc any, qs any, z any, n any, t any) any {
	if (qs == nil) {
		return acc
	} else {
		return xaA64ccRots(xaA64ccRot(acc, nth(z, alHead(qs)), t, n), alTail(qs), z, n, (t + 1))
	}
}

// Emit one ChaCha20 step `w[x] += w[y]; w[z] ^= w[x]; w[z] <<<= n` for every quarter round in `qs` (temporaries
// v16..v19).
// local
func xaA64ccStep(acc any, qs any, x any, y any, z any, n any) any {
	return xaA64ccRots(xaA64ccEors(xaA64ccAdds(acc, qs, x, y), qs, z, x), qs, z, n, 16)
}

// Emit the 4 quarter rounds `qs` (each (a b c d) word registers) interleaved step by step.
// local
func xaA64ccQr4(acc any, qs any) any {
	a0 := xaA64ccStep(acc, qs, 0, 1, 3, 16)
	a1 := xaA64ccStep(a0, qs, 2, 3, 1, 12)
	a2 := xaA64ccStep(a1, qs, 0, 1, 3, 8)
	return xaA64ccStep(a2, qs, 2, 3, 1, 7)
}

// Emit one double round: 4 column quarter rounds, then 4 diagonal ones.
// local
func xaA64ccDround(acc any) any {
	return xaA64ccQr4(
		xaA64ccQr4(
			acc,
			[]any{[]any{0, 4, 8, 12}, []any{1, 5, 9, 13}, []any{2, 6, 10, 14}, []any{3, 7, 11, 15}},
		),
		[]any{[]any{0, 5, 10, 15}, []any{1, 6, 11, 12}, []any{2, 7, 8, 13}, []any{3, 4, 9, 14}},
	)
}

// Emit `[sp + off] = splat(w9)` through v16.
// local
func xaA64ccSplat(acc any, off any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("v-dup-gpr"), alSym("s4"), 16, 9}, __th_1)
	return alCons([]any{alSym("str-q"), 16, 31, off}, __th_2)
}

// Emit the splats of the 32-bit words at `[base + 4 i]`, i = 0.., into frame slots from `off`.
// local
func xaA64ccSplatWords(acc any, base any, i any, n any, off any) any {
	if (i >= n) {
		return acc
	} else {
		return xaA64ccSplatWords(
			xaA64ccSplat(alCons([]any{alSym("ldr-w"), 9, base, (4 * i)}, acc), (off + (16 * i))),
			base,
			(i + 1),
			n,
			off,
		)
	}
}

// Emit the sigma constant splats into frame slots 0..3.
// local
func xaA64ccSigma(acc any, ws any, i any) any {
	if (ws == nil) {
		return acc
	} else {
		return xaA64ccSigma(
			xaA64ccSplat(xaBeA64EmitImm64Onto(9, alHead(ws), acc), (16 * i)),
			alTail(ws),
			(i + 1),
		)
	}
}

// Emit the frame setup: sigma, key, counter lanes (c, c + 1, c + 2, c + 3), nonce and the counter step (x15 = ctx).
// local
func xaA64ccSetup(acc any) any {
	a0 := xaA64ccSigma(acc, []any{1634760805, 857760878, 2036477234, 1797285236}, 0)
	a1 := xaA64ccSplatWords(alCons([]any{alSym("ldr-x"), 10, 15, 0}, a0), 10, 0, 8, 64)
	a2 := func() any {
		__th_1 := a1
		__th_2 := alCons([]any{alSym("ldr-w"), 9, 15, 16}, __th_1)
		__th_3 := alCons([]any{alSym("v-dup-gpr"), alSym("s4"), 16, 9}, __th_2)
		__th_4 := alCons([]any{alSym("v-movi0"), 17}, __th_3)
		__th_5 := alCons([]any{alSym("movz"), 10, 1, 0}, __th_4)
		__th_6 := alCons([]any{alSym("v-ins-s"), 17, 10, 1}, __th_5)
		__th_7 := alCons([]any{alSym("movz"), 10, 2, 0}, __th_6)
		__th_8 := alCons([]any{alSym("v-ins-s"), 17, 10, 2}, __th_7)
		__th_9 := alCons([]any{alSym("movz"), 10, 3, 0}, __th_8)
		__th_10 := alCons([]any{alSym("v-ins-s"), 17, 10, 3}, __th_9)
		__th_11 := alCons([]any{alSym("v-add"), alSym("s4"), 16, 16, 17}, __th_10)
		return alCons([]any{alSym("str-q"), 16, 31, 192}, __th_11)
	}()
	a3 := xaA64ccSplatWords(alCons([]any{alSym("ldr-x"), 10, 15, 8}, a2), 10, 0, 3, 208)
	return xaA64ccSplat(alCons([]any{alSym("movz"), 9, 4, 0}, a3), 256)
}

// Emit `v_i (+)= [sp + 16 i]` for words i..15: a load when `add` is nil, else a feed-forward add through v16.
// local
func xaA64ccWords(acc any, i any, add any) any {
	if (i > 15) {
		return acc
	} else {
		return xaA64ccWords(
			func() any {
				if alTruthy(add) {
					__th_1 := acc
					__th_2 := alCons([]any{alSym("ldr-q"), 16, 31, (16 * i)}, __th_1)
					return alCons([]any{alSym("v-add"), alSym("s4"), i, i, 16}, __th_2)
				} else {
					return alCons([]any{alSym("ldr-q"), i, 31, (16 * i)}, acc)
				}
			}(),
			(i + 1),
			add,
		)
	}
}

// Emit the XOR + store of block rows v(20 + b), b = 0..3, at byte offset `64 b + off`.
// local
func xaA64ccOutRows(acc any, off any, b any) any {
	if (b > 3) {
		return acc
	} else {
		return xaA64ccOutRows(
			func() any {
				__th_1 := acc
				__th_2 := alCons([]any{alSym("ldr-q"), 24, 10, (off + (64 * b))}, __th_1)
				__th_3 := alCons([]any{alSym("v-eor"), 24, 24, (20 + b)}, __th_2)
				return alCons([]any{alSym("str-q"), 24, 11, (off + (64 * b))}, __th_3)
			}(),
			off,
			(b + 1),
		)
	}
}

// Emit the transpose of words 4g..4g+3 into 4 block rows and their XOR into `[x11 + 64 b + 16 g]` from `[x10 ..]`.
// local
func xaA64ccOutGroup(acc any, g any) any {
	w := (4 * g)
	off := (16 * g)
	a0 := func() any {
		__th_1 := acc
		__th_2 := alCons([]any{alSym("v-zip1-s4"), 16, w, (w + 1)}, __th_1)
		__th_3 := alCons([]any{alSym("v-zip2-s4"), 17, w, (w + 1)}, __th_2)
		__th_4 := alCons([]any{alSym("v-zip1-s4"), 18, (w + 2), (w + 3)}, __th_3)
		__th_5 := alCons([]any{alSym("v-zip2-s4"), 19, (w + 2), (w + 3)}, __th_4)
		__th_6 := alCons([]any{alSym("v-zip1-d"), 20, 16, 18}, __th_5)
		__th_7 := alCons([]any{alSym("v-zip2-d"), 21, 16, 18}, __th_6)
		__th_8 := alCons([]any{alSym("v-zip1-d"), 22, 17, 19}, __th_7)
		return alCons([]any{alSym("v-zip2-d"), 23, 17, 19}, __th_8)
	}()
	return xaA64ccOutRows(a0, off, 0)
}

// Emit zero stores of v16 over the 288-byte frame from `[sp + off]`.
// local
func xaA64ccWipe(acc any, off any) any {
	if (off >= 288) {
		return acc
	} else {
		return xaA64ccWipe(alCons([]any{alSym("str-q"), 16, 31, off}, acc), (off + 16))
	}
}

// Emit `rt_aead_chacha20_avx2` (AArch64 NEON keystream contract) at label `lbl`.
// local
func xaA64ccIr(lbl any) any {
	a0 := func() any {
		__th_1 := []any{[]any{alSym("lbl"), lbl}}
		__th_2 := alCons([]any{alSym("ldr-x"), 12, 0, 32}, __th_1)
		__th_3 := alCons([]any{alSym("cmp-i"), 12, 256}, __th_2)
		__th_4 := alCons([]any{alSym("bcond"), "lo", ".La_cc_zero"}, __th_3)
		__th_5 := alCons([]any{alSym("ldr-x"), 9, 0, 16}, __th_4)
		__th_6 := alCons([]any{alSym("movz"), 10, 1, 2}, __th_5)
		__th_7 := alCons([]any{alSym("cmp-r"), 9, 10}, __th_6)
		__th_8 := alCons([]any{alSym("bcond"), "hs", ".La_cc_zero"}, __th_7)
		__th_9 := alCons([]any{alSym("sub-r"), 10, 10, 9}, __th_8)
		__th_10 := alCons([]any{alSym("ubfm"), 10, 10, 58, 57}, __th_9)
		__th_11 := alCons([]any{alSym("cmp-r"), 12, 10}, __th_10)
		__th_12 := alCons([]any{alSym("bcond"), "hi", ".La_cc_zero"}, __th_11)
		__th_13 := alCons([]any{alSym("sub-i"), 31, 31, 352}, __th_12)
		__th_14 := alCons([]any{alSym("stp-d-off"), 8, 9, 31, 36}, __th_13)
		__th_15 := alCons([]any{alSym("stp-d-off"), 10, 11, 31, 38}, __th_14)
		__th_16 := alCons([]any{alSym("stp-d-off"), 12, 13, 31, 40}, __th_15)
		__th_17 := alCons([]any{alSym("stp-d-off"), 14, 15, 31, 42}, __th_16)
		return alCons([]any{alSym("mov-rr"), 15, 0}, __th_17)
	}()
	a1 := func() any {
		__th_1 := xaA64ccSetup(a0)
		__th_2 := alCons([]any{alSym("ldr-x"), 10, 15, 24}, __th_1)
		__th_3 := alCons([]any{alSym("ldr-x"), 11, 15, 40}, __th_2)
		__th_4 := alCons([]any{alSym("movz"), 13, 0, 0}, __th_3)
		__th_5 := alCons([]any{alSym("lbl"), ".La_cc_lp"}, __th_4)
		__th_6 := alCons([]any{alSym("cmp-i"), 12, 256}, __th_5)
		return alCons([]any{alSym("bcond"), "lo", ".La_cc_done"}, __th_6)
	}()
	a2 := func() any {
		__th_1 := xaA64ccDround(
			func() any {
				__th_1 := xaA64ccWords(a1, 0, nil)
				__th_2 := alCons([]any{alSym("movz"), 14, 10, 0}, __th_1)
				return alCons([]any{alSym("lbl"), ".La_cc_rnd"}, __th_2)
			}(),
		)
		__th_2 := alCons([]any{alSym("sub-i"), 14, 14, 1}, __th_1)
		return alCons([]any{alSym("cbnz"), 14, ".La_cc_rnd"}, __th_2)
	}()
	a3 := xaA64ccOutGroup(
		xaA64ccOutGroup(xaA64ccOutGroup(xaA64ccOutGroup(xaA64ccWords(a2, 0, true), 0), 1), 2),
		3,
	)
	a4 := func() any {
		__th_1 := a3
		__th_2 := alCons([]any{alSym("ldr-q"), 16, 31, 192}, __th_1)
		__th_3 := alCons([]any{alSym("ldr-q"), 17, 31, 256}, __th_2)
		__th_4 := alCons([]any{alSym("v-add"), alSym("s4"), 16, 16, 17}, __th_3)
		__th_5 := alCons([]any{alSym("str-q"), 16, 31, 192}, __th_4)
		__th_6 := alCons([]any{alSym("add-i"), 10, 10, 256}, __th_5)
		__th_7 := alCons([]any{alSym("add-i"), 11, 11, 256}, __th_6)
		__th_8 := alCons([]any{alSym("sub-i"), 12, 12, 256}, __th_7)
		__th_9 := alCons([]any{alSym("add-i"), 13, 13, 256}, __th_8)
		__th_10 := alCons([]any{alSym("b"), ".La_cc_lp"}, __th_9)
		__th_11 := alCons([]any{alSym("lbl"), ".La_cc_done"}, __th_10)
		return alCons([]any{alSym("v-movi0"), 16}, __th_11)
	}()
	return reverse(
		func() any {
			__th_1 := xaA64aeZeroVregs(
				xaA64ccWipe(a4, 0),
				[]any{0, 1, 2, 3, 4, 5, 6, 7, 17, 18, 19, 20, 21, 22, 23, 24},
			)
			__th_2 := alCons([]any{alSym("ldp-d-off"), 8, 9, 31, 36}, __th_1)
			__th_3 := alCons([]any{alSym("ldp-d-off"), 10, 11, 31, 38}, __th_2)
			__th_4 := alCons([]any{alSym("ldp-d-off"), 12, 13, 31, 40}, __th_3)
			__th_5 := alCons([]any{alSym("ldp-d-off"), 14, 15, 31, 42}, __th_4)
			__th_6 := alCons([]any{alSym("add-i"), 31, 31, 352}, __th_5)
			__th_7 := alCons([]any{alSym("mov-rr"), 0, 13}, __th_6)
			__th_8 := alCons([]any{alSym("str-x"), 31, 28, 224}, __th_7)
			__th_9 := alCons([]any{alSym("ret")}, __th_8)
			__th_10 := alCons([]any{alSym("lbl"), ".La_cc_zero"}, __th_9)
			__th_11 := alCons([]any{alSym("movz"), 0, 0, 0}, __th_10)
			__th_12 := alCons([]any{alSym("str-x"), 31, 28, 224}, __th_11)
			return alCons([]any{alSym("ret")}, __th_12)
		}(),
	)
}

// Rotating working-state register roles (i0 i1 i2 i3 i4) of double round `d` (period 5).
// local
func xaA64aeSha512Roles(d any) any {
	return nth(
		alMod(d, 5),
		[]any{
			[]any{0, 1, 2, 3, 4},
			[]any{3, 0, 4, 2, 1},
			[]any{2, 3, 1, 4, 0},
			[]any{4, 2, 0, 1, 3},
			[]any{1, 4, 3, 0, 2},
		},
	)
}

// Message register holding words 2(d + k) and 2(d + k) + 1.
// local
func xaA64aeSha512Wreg(d any, k any) any {
	return (24 + alMod((d + k), 8))
}

// Emit double round `d` (rounds 2d, 2d + 1): add K + W, SHA512H / SHA512H2, and for d < 32 the SHA512SU0 / SHA512SU1
// expansion of the message pair used 8 double rounds later (K table base in x4).
// local
func xaA64aeSha512Dround(acc any, d any) any {
	r := xaA64aeSha512Roles(d)
	i0 := nth(0, r)
	i1 := nth(1, r)
	i2 := nth(2, r)
	i3 := nth(3, r)
	i4 := nth(4, r)
	w0 := xaA64aeSha512Wreg(d, 0)
	w1 := xaA64aeSha512Wreg(d, 1)
	w2 := xaA64aeSha512Wreg(d, 7)
	w3 := xaA64aeSha512Wreg(d, 4)
	w4 := xaA64aeSha512Wreg(d, 5)
	su := (d < 32)
	a0 := func() any {
		__th_1 := acc
		__th_2 := alCons([]any{alSym("ldr-q"), 16, 4, (16 * d)}, __th_1)
		__th_3 := alCons([]any{alSym("v-add"), alSym("d2"), 5, 16, w0}, __th_2)
		__th_4 := alCons([]any{alSym("v-ext"), 6, i2, i3, 8}, __th_3)
		__th_5 := alCons([]any{alSym("v-ext"), 5, 5, 5, 8}, __th_4)
		__th_6 := alCons([]any{alSym("v-ext"), 7, i1, i2, 8}, __th_5)
		return alCons([]any{alSym("v-add"), alSym("d2"), i3, i3, 5}, __th_6)
	}()
	a1 := func() any {
		if alTruthy(su) {
			__th_1 := a0
			__th_2 := alCons([]any{alSym("v-ext"), 5, w3, w4, 8}, __th_1)
			return alCons([]any{alSym("v-sha512su0"), w0, w1}, __th_2)
		} else {
			return a0
		}
	}()
	a2 := alCons([]any{alSym("v-sha512h"), i3, 6, 7}, a1)
	a3 := func() any { if alTruthy(su) { return alCons([]any{alSym("v-sha512su1"), w0, w2, 5}, a2) }; return a2 }()
	__th_1 := a3
	__th_2 := alCons([]any{alSym("v-add"), alSym("d2"), i4, i1, i3}, __th_1)
	return alCons([]any{alSym("v-sha512h2"), i3, i1, i0}, __th_2)
}

// Emit double rounds d..39.
// local
func xaA64aeSha512Drounds(acc any, d any) any {
	if (d > 39) {
		return acc
	} else {
		return xaA64aeSha512Drounds(xaA64aeSha512Dround(acc, d), (d + 1))
	}
}

// Load message pair i..7 from `[x1 + 16 i]` into v(24 + i) and byte-reverse each 64-bit word.
// local
func xaA64aeLoadWq(acc any, i any) any {
	if (i > 7) {
		return acc
	} else {
		return xaA64aeLoadWq(
			func() any {
				__th_1 := acc
				__th_2 := alCons([]any{alSym("ldr-q"), (24 + i), 1, (16 * i)}, __th_1)
				return alCons([]any{alSym("v-rev64"), (24 + i), (24 + i)}, __th_2)
			}(),
			(i + 1),
		)
	}
}

// Emit `movi vN.2d, #0` for each register in `regs`.
// local
func xaA64aeZeroVregs(acc any, regs any) any {
	if (regs == nil) {
		return acc
	} else {
		return xaA64aeZeroVregs(alCons([]any{alSym("v-movi0"), alHead(regs)}, acc), alTail(regs))
	}
}

// Emit `rt_sha512_blocks_hw` at label `lbl`; the scratch vector registers are zeroed before return.
// local
func xaA64aeSha512Ir(lbl any) any {
	a0 := func() any {
		__th_1 := []any{[]any{alSym("lbl"), lbl}}
		__th_2 := alCons([]any{alSym("ldr-q"), 20, 0, 0}, __th_1)
		__th_3 := alCons([]any{alSym("ldr-q"), 21, 0, 16}, __th_2)
		__th_4 := alCons([]any{alSym("ldr-q"), 22, 0, 32}, __th_3)
		__th_5 := alCons([]any{alSym("ldr-q"), 23, 0, 48}, __th_4)
		__th_6 := alCons([]any{alSym("mov-rr"), 4, 3}, __th_5)
		return alCons([]any{alSym("lbl"), ".La_sha512_blk"}, __th_6)
	}()
	a1 := xaA64aeLoadWq(a0, 0)
	a2 := func() any {
		__th_1 := a1
		__th_2 := alCons([]any{alSym("add-i"), 1, 1, 128}, __th_1)
		__th_3 := alCons([]any{alSym("v-mov"), 0, 20}, __th_2)
		__th_4 := alCons([]any{alSym("v-mov"), 1, 21}, __th_3)
		__th_5 := alCons([]any{alSym("v-mov"), 2, 22}, __th_4)
		return alCons([]any{alSym("v-mov"), 3, 23}, __th_5)
	}()
	a3 := func() any {
		__th_1 := xaA64aeSha512Drounds(a2, 0)
		__th_2 := alCons([]any{alSym("v-add"), alSym("d2"), 20, 20, 0}, __th_1)
		__th_3 := alCons([]any{alSym("v-add"), alSym("d2"), 21, 21, 1}, __th_2)
		__th_4 := alCons([]any{alSym("v-add"), alSym("d2"), 22, 22, 2}, __th_3)
		__th_5 := alCons([]any{alSym("v-add"), alSym("d2"), 23, 23, 3}, __th_4)
		__th_6 := alCons([]any{alSym("sub-i"), 2, 2, 1}, __th_5)
		__th_7 := alCons([]any{alSym("cbnz"), 2, ".La_sha512_blk"}, __th_6)
		__th_8 := alCons([]any{alSym("str-q"), 20, 0, 0}, __th_7)
		__th_9 := alCons([]any{alSym("str-q"), 21, 0, 16}, __th_8)
		__th_10 := alCons([]any{alSym("str-q"), 22, 0, 32}, __th_9)
		return alCons([]any{alSym("str-q"), 23, 0, 48}, __th_10)
	}()
	return reverse(
		func() any {
			__th_1 := xaA64aeZeroVregs(
				a3,
				[]any{0, 1, 2, 3, 4, 5, 6, 7, 16, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31},
			)
			__th_2 := alCons([]any{alSym("movz"), 0, 1, 0}, __th_1)
			__th_3 := alCons([]any{alSym("str-x"), 31, 28, 224}, __th_2)
			return alCons([]any{alSym("ret")}, __th_3)
		}(),
	)
}

// Emit `rt_sha512_hw_probe(x0) -> flags` at label `lbl`: 1 = portable, 3 = SHA512H usable. Walks the saved envp (an
// exact `ALIEN_NO_HW_SHA=1` forces 1) and then the auxv after it for AT_HWCAP (16) bit 21 (SHA512).
// local
func xaA64aeShaProbeIr(lbl any) any {
	a0 := xaA64aeStackStr(
		alCons([]any{alSym("sub-i"), 31, 31, 32}, []any{[]any{alSym("lbl"), lbl}}),
		"ALIEN_NO_HW_SHA=1",
		0,
	)
	return reverse(
		func() any {
			__th_1 := a0
			__th_2 := alCons([]any{alSym("adr-lbl"), 9, "rt_cli_envp"}, __th_1)
			__th_3 := alCons([]any{alSym("ldr-x"), 9, 9, 0}, __th_2)
			__th_4 := alCons([]any{alSym("movz"), 0, 1, 0}, __th_3)
			__th_5 := alCons([]any{alSym("cbz"), 9, ".La_shap_ret"}, __th_4)
			__th_6 := alCons([]any{alSym("lbl"), ".La_shap_env"}, __th_5)
			__th_7 := alCons([]any{alSym("ldr-x"), 10, 9, 0}, __th_6)
			__th_8 := alCons([]any{alSym("add-i"), 9, 9, 8}, __th_7)
			__th_9 := alCons([]any{alSym("cbz"), 10, ".La_shap_aux"}, __th_8)
			__th_10 := alCons([]any{alSym("add-i"), 11, 31, 0}, __th_9)
			__th_11 := alCons([]any{alSym("lbl"), ".La_shap_cmp"}, __th_10)
			__th_12 := alCons([]any{alSym("ldr-b"), 12, 10, 0}, __th_11)
			__th_13 := alCons([]any{alSym("ldr-b"), 13, 11, 0}, __th_12)
			__th_14 := alCons([]any{alSym("cmp-r"), 12, 13}, __th_13)
			__th_15 := alCons([]any{alSym("bcond"), "ne", ".La_shap_env"}, __th_14)
			__th_16 := alCons([]any{alSym("cbz"), 13, ".La_shap_ret"}, __th_15)
			__th_17 := alCons([]any{alSym("add-i"), 10, 10, 1}, __th_16)
			__th_18 := alCons([]any{alSym("add-i"), 11, 11, 1}, __th_17)
			__th_19 := alCons([]any{alSym("b"), ".La_shap_cmp"}, __th_18)
			__th_20 := alCons([]any{alSym("lbl"), ".La_shap_aux"}, __th_19)
			__th_21 := alCons([]any{alSym("ldr-x"), 10, 9, 0}, __th_20)
			__th_22 := alCons([]any{alSym("ldr-x"), 11, 9, 8}, __th_21)
			__th_23 := alCons([]any{alSym("add-i"), 9, 9, 16}, __th_22)
			__th_24 := alCons([]any{alSym("cbz"), 10, ".La_shap_ret"}, __th_23)
			__th_25 := alCons([]any{alSym("cmp-i"), 10, 16}, __th_24)
			__th_26 := alCons([]any{alSym("bcond"), "ne", ".La_shap_aux"}, __th_25)
			__th_27 := alCons([]any{alSym("tbz"), 11, 21, ".La_shap_ret"}, __th_26)
			__th_28 := alCons([]any{alSym("movz"), 0, 3, 0}, __th_27)
			__th_29 := alCons([]any{alSym("lbl"), ".La_shap_ret"}, __th_28)
			__th_30 := alCons([]any{alSym("add-i"), 31, 31, 32}, __th_29)
			__th_31 := alCons([]any{alSym("str-x"), 31, 28, 224}, __th_30)
			return alCons([]any{alSym("ret")}, __th_31)
		}(),
	)
}

// Hand-written AArch64 IR for the `a64-aead-hw` runtime stub `fname`, labelled `lbl`; raises for unknown names.
func xaA64AeadLeafIr(fname any, lbl any) any {
	if alEqual(fname, "rt_aead_hw_probe") {
		return xaA64aeProbeIr(lbl)
	} else if alEqual(fname, "rt_aead_aes128_ecb_hw") {
		return xaA64aeEcbIr(lbl)
	} else if alEqual(fname, "rt_aead_aes128_gcm_hw") {
		return xaA64aeGcmIr(lbl, 10, ".La_g128")
	} else if alEqual(fname, "rt_aead_aes256_gcm_hw") {
		return xaA64aeGcmIr(lbl, 14, ".La_g256")
	} else if alEqual(fname, "rt_aead_chacha20_avx2") {
		return xaA64ccIr(lbl)
	} else if alEqual(fname, "rt_sha512_hw_probe") {
		return xaA64aeShaProbeIr(lbl)
	} else if alEqual(fname, "rt_sha512_blocks_hw") {
		return xaA64aeSha512Ir(lbl)
	} else {
		panic(alCat("xa-a64-aead-leaf-ir: unknown AEAD leaf ", fname))
	}
}

