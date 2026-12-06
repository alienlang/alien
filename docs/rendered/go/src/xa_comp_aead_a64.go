// [Alien pure view (go) | 31 fns, 0 structs | 0 effectful]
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

// Copy `cnt` (1..15) bytes from `[src]` into the zeroed `[sp + 240]` block and load it into v0 (advances `src`,
// consumes `cnt`, uses x16 and x17).
// local
func xaA64aePartial(acc any, lbl any, src any, cnt any) any {
	__th_1 := acc
	__th_2 := alCons([]any{alSym("str-x"), 31, 31, 240}, __th_1)
	__th_3 := alCons([]any{alSym("str-x"), 31, 31, 248}, __th_2)
	__th_4 := alCons([]any{alSym("add-i"), 16, 31, 240}, __th_3)
	__th_5 := alCons([]any{alSym("lbl"), lbl}, __th_4)
	__th_6 := alCons([]any{alSym("ldr-b"), 17, src, 0}, __th_5)
	__th_7 := alCons([]any{alSym("str-b"), 17, 16, 0}, __th_6)
	__th_8 := alCons([]any{alSym("add-i"), src, src, 1}, __th_7)
	__th_9 := alCons([]any{alSym("add-i"), 16, 16, 1}, __th_8)
	__th_10 := alCons([]any{alSym("sub-i"), cnt, cnt, 1}, __th_9)
	__th_11 := alCons([]any{alSym("cbnz"), cnt, lbl}, __th_10)
	return alCons([]any{alSym("ldr-q"), 0, 31, 240}, __th_11)
}

// GHASH `len` bytes at `[ptr]` (4-block aggregated, then 1-block, then zero-padded partial) into X; label prefix
// `p` must be unique per call site (advances `ptr`, consumes `len`).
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

// Emit the 1..15 byte CTR tail: keystream at `[sp + 240]`, ciphertext copy zero-padded at `[sp + 272]` for seal.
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
		__th_5 := alCons([]any{alSym("add-i"), 16, 31, 240}, __th_4)
		__th_6 := alCons([]any{alSym("add-i"), 17, 31, 272}, __th_5)
		__th_7 := alCons([]any{alSym("lbl"), alCat(p, "_rlp")}, __th_6)
		__th_8 := alCons([]any{alSym("ldr-b"), 13, 10, 0}, __th_7)
		__th_9 := alCons([]any{alSym("ldr-b"), 14, 16, 0}, __th_8)
		__th_10 := alCons([]any{alSym("eor-r"), 13, 13, 14}, __th_9)
		__th_11 := alCons([]any{alSym("str-b"), 13, 12, 0}, __th_10)
		__th_12 := alCons([]any{alSym("str-b"), 13, 17, 0}, __th_11)
		__th_13 := alCons([]any{alSym("add-i"), 10, 10, 1}, __th_12)
		__th_14 := alCons([]any{alSym("add-i"), 12, 12, 1}, __th_13)
		__th_15 := alCons([]any{alSym("add-i"), 16, 16, 1}, __th_14)
		__th_16 := alCons([]any{alSym("add-i"), 17, 17, 1}, __th_15)
		__th_17 := alCons([]any{alSym("sub-i"), 11, 11, 1}, __th_16)
		__th_18 := alCons([]any{alSym("cbnz"), 11, alCat(p, "_rlp")}, __th_17)
		__th_19 := alCons([]any{alSym("cbnz"), 9, alCat(p, "_ok")}, __th_18)
		return alCons([]any{alSym("ldr-q"), 0, 31, 272}, __th_19)
	}()
	__th_1 := xaA64aeHash1(a0)
	__th_2 := alCons([]any{alSym("lbl"), alCat(p, "_pdone")}, __th_1)
	return alCons([]any{alSym("cbnz"), 9, alCat(p, "_ok")}, __th_2)
}

// Emit the length block, tag computation, seal store / open constant-time compare, and the common epilogue.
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
	__th_23 := alCons([]any{alSym("add-i"), 31, 31, 352}, __th_22)
	__th_24 := alCons([]any{alSym("str-x"), 31, 28, 224}, __th_23)
	return alCons([]any{alSym("ret")}, __th_24)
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

// Emit `rt_aead_aes128_ecb_hw(x0 = ctx {key, in, out}) -> 0` at label `lbl` (uses v0, v6, v7, v16..v26 only).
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
			__th_4 := alCons([]any{alSym("add-i"), 31, 31, 176}, __th_3)
			__th_5 := alCons([]any{alSym("movz"), 0, 0, 0}, __th_4)
			__th_6 := alCons([]any{alSym("str-x"), 31, 28, 224}, __th_5)
			return alCons([]any{alSym("ret")}, __th_6)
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

// Emit `rt_aead_hw_probe(x0) -> flags` at label `lbl`: 1 = portable, 3 = AESE + PMULL usable. Walks the saved
// envp (an exact `ALIEN_NO_HW_AEAD=1` forces 1) and then the auxv after it for AT_HWCAP (16) bits 3 (AES) and
// 4 (PMULL). A zero `rt_cli_envp` (C-main embeddings) reports the portable path.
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
			__th_9 := alCons([]any{alSym("cbz"), 10, ".La_aeadp_aux"}, __th_8)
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
			__th_20 := alCons([]any{alSym("lbl"), ".La_aeadp_aux"}, __th_19)
			__th_21 := alCons([]any{alSym("ldr-x"), 10, 9, 0}, __th_20)
			__th_22 := alCons([]any{alSym("ldr-x"), 11, 9, 8}, __th_21)
			__th_23 := alCons([]any{alSym("add-i"), 9, 9, 16}, __th_22)
			__th_24 := alCons([]any{alSym("cbz"), 10, ".La_aeadp_ret"}, __th_23)
			__th_25 := alCons([]any{alSym("cmp-i"), 10, 16}, __th_24)
			__th_26 := alCons([]any{alSym("bcond"), "ne", ".La_aeadp_aux"}, __th_25)
			__th_27 := alCons([]any{alSym("tbz"), 11, 3, ".La_aeadp_ret"}, __th_26)
			__th_28 := alCons([]any{alSym("tbz"), 11, 4, ".La_aeadp_ret"}, __th_27)
			__th_29 := alCons([]any{alSym("movz"), 0, 3, 0}, __th_28)
			__th_30 := alCons([]any{alSym("lbl"), ".La_aeadp_ret"}, __th_29)
			__th_31 := alCons([]any{alSym("add-i"), 31, 31, 32}, __th_30)
			__th_32 := alCons([]any{alSym("str-x"), 31, 28, 224}, __th_31)
			return alCons([]any{alSym("ret")}, __th_32)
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
	} else {
		panic(alCat("xa-a64-aead-leaf-ir: unknown AEAD leaf ", fname))
	}
}

