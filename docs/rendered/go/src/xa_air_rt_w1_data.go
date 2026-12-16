// [Alien pure view (go) | 87 fns, 0 structs | 0 effectful]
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
	case AlPair:
		y, ok := b.(AlPair)
		return ok && alEqual(x.Head, y.Head) && alEqual(x.Tail, y.Tail)
	default:
		return alEq(a, b)
	}
}
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alShl(a, b int64) int64 { return int64(uint64(a) << (uint(b) & 63)) }
func alShr(a, b int64) int64 { return a >> (uint(b) & 63) }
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
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }

// Look up `key` in parallel lists `keys`/`vals`, returning `(t . val)` or `nil`.
// local
func xaAirRtTmplLookup(key any, keys any, vals any) any {
	if ((keys == nil) || (vals == nil)) {
		return nil
	} else if alEq(alHead(keys), key) {
		return alCons(true, alHead(vals))
	} else {
		return xaAirRtTmplLookup(key, alTail(keys), alTail(vals))
	}
}

// Prepend reversed elements of `xs` onto `acc`.
// local
func xaAirRtTmplRevPush(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaAirRtTmplRevPush(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Explicit-stack tail-recursive walker for `xa-air-rt-tmpl-subst`.
// `mode == 0`: walk list spine `xs`, accumulating reversed results in `acc`.
// `mode == 1`: resume parent frame on `stk` with completed child value `xs`.
// local
func xaAirRtTmplSubstLoop(mode any, xs any, keys any, vals any, acc any, stk any) any {
	if alEq(mode, 1) {
		if (stk == nil) {
			return xs
		} else {
			fr := alHead(stk)
			return xaAirRtTmplSubstLoop(0, alHead(fr), keys, vals, alCons(xs, alTail(fr)), alTail(stk))
		}
	} else {
		if (xs == nil) {
			return xaAirRtTmplSubstLoop(1, reverse(acc), keys, vals, nil, stk)
		} else if (!pairp(xs)) {
			hit := func() any { if symbolp(xs) { return xaAirRtTmplLookup(xs, keys, vals) }; return nil }()
			tail := func() any { if (hit == nil) { return xs }; return alTail(hit) }()
			return xaAirRtTmplSubstLoop(1, xaAirRtTmplRevPush(acc, tail), keys, vals, nil, stk)
		} else {
			h := alHead(xs)
			tl := alTail(xs)
			if (pairp(h) && alEq(alHead(h), alSym("$@")) && pairp(alTail(h)) && (alTail(alTail(h)) == nil)) {
				hit := xaAirRtTmplLookup(alHead(alTail(h)), keys, vals)
				if (hit == nil) {
					return xaAirRtTmplSubstLoop(0, tl, keys, vals, alCons(h, acc), stk)
				} else {
					return xaAirRtTmplSubstLoop(0, tl, keys, vals, xaAirRtTmplRevPush(alTail(hit), acc), stk)
				}
			} else if pairp(h) {
				return xaAirRtTmplSubstLoop(0, h, keys, vals, nil, alCons(alCons(tl, acc), stk))
			} else if symbolp(h) {
				hit := xaAirRtTmplLookup(h, keys, vals)
				return xaAirRtTmplSubstLoop(
					0,
					tl,
					keys,
					vals,
					alCons(func() any { if (hit == nil) { return h }; return alTail(hit) }(), acc),
					stk,
				)
			} else {
				return xaAirRtTmplSubstLoop(0, tl, keys, vals, alCons(h, acc), stk)
			}
		}
	}
}

// Instantiate static quoted S-expression template `tmpl` by replacing symbols in `keys` with corresponding
// values in `vals` and splicing lists at `($@ key)` markers.
func xaAirRtTmplSubst(tmpl any, keys any, vals any) any {
	if pairp(tmpl) {
		return xaAirRtTmplSubstLoop(0, tmpl, keys, vals, nil, nil)
	} else if symbolp(tmpl) {
		hit := xaAirRtTmplLookup(tmpl, keys, vals)
		if (hit == nil) {
			return tmpl
		} else {
			return alTail(hit)
		}
	} else {
		return tmpl
	}
}

// Direct 1-hole template substitution avoiding `(list ...)` allocation at the call site.
func xaAirRtTmplS1(tmpl any, k0 any, v0 any) any {
	return xaAirRtTmplSubst(tmpl, alCons(k0, nil), alCons(v0, nil))
}

// Direct 2-hole template substitution avoiding `(list ...)` allocation at the call site.
func xaAirRtTmplS2(tmpl any, keys any, v0 any, v1 any) any {
	return xaAirRtTmplSubst(tmpl, keys, []any{v0, v1})
}

// Direct 3-hole template substitution avoiding `(list ...)` allocation at the call site.
func xaAirRtTmplS3(tmpl any, keys any, v0 any, v1 any, v2 any) any {
	return xaAirRtTmplSubst(tmpl, keys, []any{v0, v1, v2})
}

// Direct 4-hole template substitution avoiding `(list ...)` allocation at the call site.
func xaAirRtTmplS4(tmpl any, keys any, v0 any, v1 any, v2 any, v3 any) any {
	return xaAirRtTmplSubst(tmpl, keys, []any{v0, v1, v2, v3})
}

// Builds the raw byte table of 256 pre-allocated 1-byte Alien string heap objects (255..0)
// so rt_d_byte_strs serves zero-allocation single-byte strings for byte and slice indexing.
func xaAirRtW1dByteStrsRev(b any, acc any) any {
	if (b < 0) {
		return acc
	} else {
		return xaAirRtW1dByteStrsRev(
			(b - 1),
			alCons(16, alCons(24, xaAirRtW1dRepRev(
				0,
				6,
				alCons(1, xaAirRtW1dRepRev(0, 7, alCons(b, xaAirRtW1dRepRev(0, 7, acc)))),
			))),
		)
	}
}

// Tail-recursively encodes 32-bit unsigned integers into reversed little-endian bytes for static tables.
func xaAirRtW1dU32sToLeRev(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		w := alHead(xs)
		b0 := (w & 255)
		b1 := (alShr(w, 8) & 255)
		b2 := (alShr(w, 16) & 255)
		b3 := (alShr(w, 24) & 255)
		return xaAirRtW1dU32sToLeRev(alTail(xs), alCons(b3, alCons(b2, alCons(b1, alCons(b0, acc)))))
	}
}

// Serializes a list of 32-bit unsigned constants (SHA-256 H0 and K) to little-endian raw data bytes.
func xaAirRtW1dU32sToLe(xs any) any {
	return reverse(xaAirRtW1dU32sToLeRev(xs, nil))
}

// Single bit-loop computing one entry of the Castagnoli CRC32C (0x82F63B78) lookup table.
// local
func xaAirRtW1dCrc32cBits(c any, k any) any {
	if (k <= 0) {
		return c
	} else {
		return xaAirRtW1dCrc32cBits(
			func() any { if ((c & 1) == 1) { return (alShr(c, 1) ^ 2197175160) }; return alShr(c, 1) }(),
			alWrap((k - 1)),
		)
	}
}

// Builds the base 256-entry Castagnoli CRC32C table T0 in a fresh mutable i64-vec.
// local
func xaAirRtW1dCrc32cT0(i any, v any) any {
	if (i >= 256) {
		return v
	} else {
		return xaAirRtW1dCrc32cT0(alWrap((i + 1)), i64VecSet(v, i, xaAirRtW1dCrc32cBits(i, 8)))
	}
}

// Derives slicing-by-8 table T_k from T0 and T_{k-1}.
// local
func xaAirRtW1dCrc32cNext(t0 any, prev any, i any, out any) any {
	if (i >= 256) {
		return out
	} else {
		p := alVecRef(prev, i)
		nx := (alVecRef(t0, (p & 255)) ^ alShr(p, 8))
		return xaAirRtW1dCrc32cNext(t0, prev, alWrap((i + 1)), i64VecSet(out, i, nx))
	}
}

// Appends 256 u32 entries of one CRC32C table in little-endian order onto reversed byte list acc.
// local
func xaAirRtW1dCrc32cSer(tbl any, i any, acc any) any {
	if (i >= 256) {
		return acc
	} else {
		w := alVecRef(tbl, i)
		b0 := (w & 255)
		b1 := (alShr(w, 8) & 255)
		b2 := (alShr(w, 16) & 255)
		b3 := (alShr(w, 24) & 255)
		return xaAirRtW1dCrc32cSer(tbl, alWrap((i + 1)), alCons(b3, alCons(b2, alCons(b1, alCons(b0, acc)))))
	}
}

// Builds all 8 slicing-by-8 Castagnoli CRC32C tables (T0..T7, 8192 bytes) for static .rodata.
// local
func xaAirRtW1dCrc32cS8Loop(t0 any, cur any, k any, acc any) any {
	acc1 := xaAirRtW1dCrc32cSer(cur, 0, acc)
	if (k >= 7) {
		return reverse(acc1)
	} else {
		nxt := xaAirRtW1dCrc32cNext(t0, cur, 0, i64VecMake(256, 0))
		return xaAirRtW1dCrc32cS8Loop(t0, nxt, alWrap((k + 1)), acc1)
	}
}

// Returns the 8192-byte little-endian slicing-by-8 Castagnoli CRC32C table (T0..T7).
func xaAirRtW1dCrc32cS8Bytes() any {
	t0 := xaAirRtW1dCrc32cT0(0, i64VecMake(256, 0))
	return xaAirRtW1dCrc32cS8Loop(t0, t0, 0, nil)
}

// Builds one 8-byte row of rt_d_mask8_idx for 8-bit mask m: set bit positions 0..7 packed first, padded with 0.
// local
func xaAirRtW1dMask8Row(m any, bit any, cnt any, acc any) any {
	if (bit >= 8) {
		return xaAirRtW1dMask8Pad(cnt, acc)
	} else if (!((alShr(m, bit) & 1) == 0)) {
		return xaAirRtW1dMask8Row(m, alWrap((bit + 1)), alWrap((cnt + 1)), alCons(bit, acc))
	} else {
		return xaAirRtW1dMask8Row(m, alWrap((bit + 1)), cnt, acc)
	}
}

// Pads a reversed mask8 row to 8 bytes with trailing 0s.
// local
func xaAirRtW1dMask8Pad(cnt any, acc any) any {
	if (cnt >= 8) {
		return acc
	} else {
		return xaAirRtW1dMask8Pad(alWrap((cnt + 1)), alCons(0, acc))
	}
}

// Builds the 2048-byte static LUT rt_d_mask8_idx (256 x 8 bytes) for branchless AVX2 mask unpacking.
// local
func xaAirRtW1dMask8BytesLoop(m any, acc any) any {
	if (m >= 256) {
		return reverse(acc)
	} else {
		return xaAirRtW1dMask8BytesLoop(alWrap((m + 1)), xaAirRtW1dMask8Row(m, 0, 0, acc))
	}
}

// Returns the 2048-byte static LUT rt_d_mask8_idx mapping each 8-bit mask to 8 packed lane indices.
func xaAirRtW1dMask8Bytes() any {
	return xaAirRtW1dMask8BytesLoop(0, nil)
}

// Tail-recursively zero-extends 32-bit constants to 64-bit little-endian bytes in reverse order.
func xaAirRtW1dU32sToU64LeRev(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		w := alHead(xs)
		b0 := (w & 255)
		b1 := (alShr(w, 8) & 255)
		b2 := (alShr(w, 16) & 255)
		b3 := (alShr(w, 24) & 255)
		return xaAirRtW1dU32sToU64LeRev(
			alTail(xs),
			alCons(0, alCons(0, alCons(0, alCons(0, alCons(b3, alCons(b2, alCons(b1, alCons(b0, acc)))))))),
		)
	}
}

// Zero-extends SHA-256 round constants to 64-bit little-endian slots for unextended i64 loads.
func xaAirRtW1dU32sToU64Le(xs any) any {
	return reverse(xaAirRtW1dU32sToU64LeRev(xs, nil))
}

// Generates one unrolled Alien-S v2 SHA-256 compression round, reading bswapped input pairs
// for rounds 0..15 or expanding the message schedule W[t] on the fly for rounds 16..63.
func xaAirRtW1dShaRoundForm(idx any, isSched any, stvars any) any {
	va := nth(0, stvars)
	vb := nth(1, stvars)
	vc := nth(2, stvars)
	vd := nth(3, stvars)
	ve := nth(4, stvars)
	vf := nth(5, stvars)
	vg := nth(6, stvars)
	vh := nth(7, stvars)
	koff := (idx * 8)
	wbind := func() any {
		if alTruthy(isSched) {
			m15 := (-60 + (idx * 4))
			m2 := (-8 + (idx * 4))
			m16 := (-64 + (idx * 4))
			m7 := (-28 + (idx * 4))
			return xaAirRtTmplSubst(
				[]any{
					[]any{
						alSym("x15"),
						alSym("i64"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i32"), alSym("wp"), alSym("$x0")},
						},
					},
					[]any{
						alSym("x2"),
						alSym("i64"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i32"), alSym("wp"), alSym("$x1")},
						},
					},
					[]any{
						alSym("w0"),
						alSym("i64"),
						[]any{
							alSym("+"),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i32"), alSym("wp"), alSym("$x2")},
							},
							[]any{
								alSym("xor"),
								[]any{alSym("rotr32"), alSym("x15"), 7},
								[]any{alSym("rotr32"), alSym("x15"), 18},
								[]any{alSym("shr"), alSym("x15"), 3},
							},
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i32"), alSym("wp"), alSym("$x3")},
							},
							[]any{
								alSym("xor"),
								[]any{alSym("rotr32"), alSym("x2"), 17},
								[]any{alSym("rotr32"), alSym("x2"), 19},
								[]any{alSym("shr"), alSym("x2"), 10},
							},
						},
					},
					[]any{
						alSym("t1"),
						alSym("i64"),
						[]any{
							alSym("+"),
							alSym("$x4"),
							[]any{
								alSym("xor"),
								[]any{alSym("rotr32"), alSym("$x5"), 6},
								[]any{alSym("rotr32"), alSym("$x5"), 11},
								[]any{alSym("rotr32"), alSym("$x5"), 25},
							},
						},
					},
				},
				[]any{alSym("$x0"), alSym("$x1"), alSym("$x2"), alSym("$x3"), alSym("$x4"), alSym("$x5")},
				[]any{m15, m2, m16, m7, vh, ve},
			)
		} else {
			wexpr := func() any {
				if alEqual(idx, 0) {
					return []any{alSym("shr"), alSym("q01"), 32}
				} else if alEqual(idx, 1) {
					return alSym("q01")
				} else if alEqual(idx, 2) {
					return []any{alSym("shr"), alSym("q23"), 32}
				} else {
					return alSym("q23")
				}
			}()
			return xaAirRtTmplS3(
				[]any{
					[]any{alSym("w0"), alSym("i64"), alSym("$x0")},
					[]any{
						alSym("t1"),
						alSym("i64"),
						[]any{
							alSym("+"),
							alSym("$x1"),
							[]any{
								alSym("xor"),
								[]any{alSym("rotr32"), alSym("$x2"), 6},
								[]any{alSym("rotr32"), alSym("$x2"), 11},
								[]any{alSym("rotr32"), alSym("$x2"), 25},
							},
						},
					},
				},
				[]any{alSym("$x0"), alSym("$x1"), alSym("$x2")},
				wexpr,
				vh,
				ve,
			)
		}
	}()
	return xaAirRtTmplSubst(
		[]any{
			alSym("let*"),
			alSym("$x0"),
			[]any{
				alSym("store"),
				alSym("i32"),
				alSym("wp"),
				alSym("$x1"),
				[]any{alSym("trunc"), alSym("i32"), alSym("w0")},
			},
			[]any{
				alSym("set!"),
				alSym("t1"),
				[]any{
					alSym("+"),
					alSym("t1"),
					[]any{
						alSym("xor"),
						alSym("$x2"),
						[]any{alSym("and"), alSym("$x3"), []any{alSym("xor"), alSym("$x4"), alSym("$x2")}},
					},
				},
			},
			[]any{
				alSym("set!"),
				alSym("t1"),
				[]any{
					alSym("+"),
					alSym("t1"),
					[]any{alSym("load"), alSym("i64"), alSym("kptr"), alSym("$x5")},
					alSym("w0"),
				},
			},
			[]any{alSym("set!"), alSym("$x6"), []any{alSym("+"), alSym("$x6"), alSym("t1")}},
			[]any{
				alSym("set!"),
				alSym("t1"),
				[]any{
					alSym("+"),
					alSym("t1"),
					[]any{
						alSym("xor"),
						[]any{alSym("rotr32"), alSym("$x7"), 2},
						[]any{alSym("rotr32"), alSym("$x7"), 13},
						[]any{alSym("rotr32"), alSym("$x7"), 22},
					},
				},
			},
			[]any{
				alSym("set!"),
				alSym("$x8"),
				[]any{
					alSym("+"),
					alSym("t1"),
					[]any{
						alSym("or"),
						[]any{alSym("and"), alSym("$x7"), alSym("$x9")},
						[]any{alSym("and"), alSym("$x10"), []any{alSym("or"), alSym("$x7"), alSym("$x9")}},
					},
				},
			},
		},
		[]any{
			alSym("$x0"),
			alSym("$x1"),
			alSym("$x2"),
			alSym("$x3"),
			alSym("$x4"),
			alSym("$x5"),
			alSym("$x6"),
			alSym("$x7"),
			alSym("$x8"),
			alSym("$x9"),
			alSym("$x10"),
		},
		[]any{wbind, (idx * 4), vg, ve, vf, koff, vd, va, vh, vb, vc},
	)
}

// Emits consecutive unrolled SHA-256 round forms while rotating the 8 state variable names each step.
func xaAirRtW1dShaRoundsLoop(idx any, n any, isSched any, stvars any, acc any) any {
	if (idx >= n) {
		return reverse(acc)
	} else {
		frm := xaAirRtW1dShaRoundForm(idx, isSched, stvars)
		nst := []any{
			nth(7, stvars),
			nth(0, stvars),
			nth(1, stvars),
			nth(2, stvars),
			nth(3, stvars),
			nth(4, stvars),
			nth(5, stvars),
			nth(6, stvars),
		}
		return xaAirRtW1dShaRoundsLoop((idx + 1), n, isSched, nst, alCons(frm, acc))
	}
}

// Constructs the noguard multi-block rt_w1d_sha256_blocks_scalar(st, blk, nblks) routine with 8x-unrolled
// 64-round compression over a stack-allocated 264-byte message schedule scratch buffer wiped once on exit.
func xaAirRtW1dSha256BlockRoutine() any {
	stvars := []any{
		alSym("a"),
		alSym("b"),
		alSym("c"),
		alSym("d"),
		alSym("e"),
		alSym("f"),
		alSym("g"),
		alSym("h"),
	}
	stvars4 := []any{
		alSym("e"),
		alSym("f"),
		alSym("g"),
		alSym("h"),
		alSym("a"),
		alSym("b"),
		alSym("c"),
		alSym("d"),
	}
	r0_3 := xaAirRtW1dShaRoundsLoop(0, 4, nil, stvars, nil)
	r4_7 := xaAirRtW1dShaRoundsLoop(0, 4, nil, stvars4, nil)
	r_sched8 := xaAirRtW1dShaRoundsLoop(0, 8, true, stvars, nil)
	return xaAirRtTmplS3(
		[]any{
			alSym("routine"),
			"rt_w1d_sha256_blocks_scalar",
			[]any{
				[]any{alSym("st"), alSym("ptr")},
				[]any{alSym("blk"), alSym("i64")},
				[]any{alSym("nblks"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("no-tc")},
			[]any{alSym("if"), []any{alSym("<="), alSym("nblks"), 0}, []any{alSym("ret")}},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wbuf"), alSym("ptr"), []any{alSym("alloca"), 256}},
					[]any{alSym("stslot"), alSym("ptr"), []any{alSym("alloca"), 8}},
					[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("blk")}},
					[]any{alSym("nrem"), alSym("i64"), alSym("nblks")},
				},
				[]any{alSym("store"), alSym("i64"), alSym("stslot"), 0, []any{alSym("ptr->i64"), alSym("st")}},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("nrem"), 0},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("stp0"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("load"), alSym("i64"), alSym("stslot"), 0}},
							},
							[]any{
								alSym("kptr"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_sha_k64"}}},
							},
							[]any{alSym("wp"), alSym("ptr"), alSym("wbuf")},
							[]any{
								alSym("a"),
								alSym("i64"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("stp0"), 0}},
							},
							[]any{
								alSym("b"),
								alSym("i64"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("stp0"), 4}},
							},
							[]any{
								alSym("c"),
								alSym("i64"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("stp0"), 8}},
							},
							[]any{
								alSym("d"),
								alSym("i64"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("stp0"), 12}},
							},
							[]any{
								alSym("e"),
								alSym("i64"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("stp0"), 16}},
							},
							[]any{
								alSym("f"),
								alSym("i64"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("stp0"), 20}},
							},
							[]any{
								alSym("g"),
								alSym("i64"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("stp0"), 24}},
							},
							[]any{
								alSym("h"),
								alSym("i64"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("stp0"), 28}},
							},
							[]any{alSym("woff"), alSym("i64"), 0},
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("woff"), 64},
								[]any{
									alSym("progn"),
									[]any{alSym("set!"), alSym("wp"), []any{alSym("ptr+"), alSym("wbuf"), alSym("woff")}},
									alCons(alSym("let"), alSym("$x0")),
									[]any{
										alSym("set!"),
										alSym("wp"),
										[]any{alSym("ptr+"), alSym("wbuf"), []any{alSym("+"), alSym("woff"), 16}},
									},
									[]any{alSym("set!"), alSym("kptr"), []any{alSym("ptr+"), alSym("kptr"), 32}},
									alCons(alSym("let"), alSym("$x1")),
									[]any{alSym("set!"), alSym("bp"), []any{alSym("ptr+"), alSym("bp"), 32}},
									[]any{alSym("set!"), alSym("kptr"), []any{alSym("ptr+"), alSym("kptr"), 32}},
									[]any{alSym("set!"), alSym("woff"), []any{alSym("+"), alSym("woff"), 32}},
								},
							},
							[]any{alSym("set!"), alSym("woff"), 64},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("woff"), 256},
								[]any{
									alSym("progn"),
									[]any{alSym("set!"), alSym("wp"), []any{alSym("ptr+"), alSym("wbuf"), alSym("woff")}},
									[]any{alSym("$@"), alSym("$x2")},
									[]any{alSym("set!"), alSym("kptr"), []any{alSym("ptr+"), alSym("kptr"), 64}},
									[]any{alSym("set!"), alSym("woff"), []any{alSym("+"), alSym("woff"), 32}},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("stp"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("load"), alSym("i64"), alSym("stslot"), 0}},
									},
								},
								[]any{
									alSym("store"),
									alSym("i32"),
									alSym("stp"),
									0,
									[]any{
										alSym("trunc"),
										alSym("i32"),
										[]any{
											alSym("+"),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("stp"), 0}},
											alSym("a"),
										},
									},
								},
								[]any{
									alSym("store"),
									alSym("i32"),
									alSym("stp"),
									4,
									[]any{
										alSym("trunc"),
										alSym("i32"),
										[]any{
											alSym("+"),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("stp"), 4}},
											alSym("b"),
										},
									},
								},
								[]any{
									alSym("store"),
									alSym("i32"),
									alSym("stp"),
									8,
									[]any{
										alSym("trunc"),
										alSym("i32"),
										[]any{
											alSym("+"),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("stp"), 8}},
											alSym("c"),
										},
									},
								},
								[]any{
									alSym("store"),
									alSym("i32"),
									alSym("stp"),
									12,
									[]any{
										alSym("trunc"),
										alSym("i32"),
										[]any{
											alSym("+"),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("stp"), 12}},
											alSym("d"),
										},
									},
								},
								[]any{
									alSym("store"),
									alSym("i32"),
									alSym("stp"),
									16,
									[]any{
										alSym("trunc"),
										alSym("i32"),
										[]any{
											alSym("+"),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("stp"), 16}},
											alSym("e"),
										},
									},
								},
								[]any{
									alSym("store"),
									alSym("i32"),
									alSym("stp"),
									20,
									[]any{
										alSym("trunc"),
										alSym("i32"),
										[]any{
											alSym("+"),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("stp"), 20}},
											alSym("f"),
										},
									},
								},
								[]any{
									alSym("store"),
									alSym("i32"),
									alSym("stp"),
									24,
									[]any{
										alSym("trunc"),
										alSym("i32"),
										[]any{
											alSym("+"),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("stp"), 24}},
											alSym("g"),
										},
									},
								},
								[]any{
									alSym("store"),
									alSym("i32"),
									alSym("stp"),
									28,
									[]any{
										alSym("trunc"),
										alSym("i32"),
										[]any{
											alSym("+"),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("stp"), 28}},
											alSym("h"),
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("nrem"), []any{alSym("-"), alSym("nrem"), 1}},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("wbase"), alSym("i64"), []any{alSym("ptr->i64"), alSym("wbuf")}},
						[]any{alSym("wi"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("wi"), 256},
						[]any{
							alSym("store-rel"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wbase"), alSym("wi")}},
							0,
							0,
						},
						[]any{alSym("set!"), alSym("wi"), []any{alSym("+"), alSym("wi"), 8}},
					},
				},
				[]any{alSym("fence")},
			},
		},
		[]any{alSym("$x0"), alSym("$x1"), alSym("$x2")},
		alCons([]any{
			[]any{
				alSym("q01"),
				alSym("i64"),
				[]any{alSym("bswap64"), []any{alSym("load"), alSym("i64"), alSym("bp"), 0}},
			},
			[]any{
				alSym("q23"),
				alSym("i64"),
				[]any{alSym("bswap64"), []any{alSym("load"), alSym("i64"), alSym("bp"), 8}},
			},
		}, r0_3),
		alCons([]any{
			[]any{
				alSym("q01"),
				alSym("i64"),
				[]any{alSym("bswap64"), []any{alSym("load"), alSym("i64"), alSym("bp"), 16}},
			},
			[]any{
				alSym("q23"),
				alSym("i64"),
				[]any{alSym("bswap64"), []any{alSym("load"), alSym("i64"), alSym("bp"), 24}},
			},
		}, r4_7),
		r_sched8,
	)
}

// Builds a 256-byte 0/1 classification LUT (whitespace or S-exp delimiters) in reverse countdown order.
func xaAirRtW1dLut256Rev(i any, vals any, acc any) any {
	if (i < 0) {
		return acc
	} else {
		v := func() any { if alTruthy(xaAirDualStrMemP(i, vals)) { return 1 }; return 0 }()
		return xaAirRtW1dLut256Rev((i - 1), vals, alCons(v, acc))
	}
}

// Builds 32-byte splat rows (one per byte value, in the order of the reversed list `rvals`) for the AVX2 byte
// classifiers (rt_w1x_skip_ws_avx / rt_w1x_scan_atom_avx).
func xaAirRtW1dSplats32Rev(rvals any, acc any) any {
	if (rvals == nil) {
		return acc
	} else {
		return xaAirRtW1dSplats32Rev(alTail(rvals), xaAirRtW1dRepRev(alHead(rvals), 32, acc))
	}
}

// Builds the little-endian u64 table hmask[k] = 2^32 - 2^k (bits k..31), k = 0..32: ANDing a byte-match bitmask of
// an overlapping final block with hmask[k] drops its first k (already scanned) bytes with no variable shift.
func xaAirRtW1dHmaskRev(k any, acc any) any {
	if (k < 0) {
		return acc
	} else {
		w := (4294967296 - alWrap(alShl(1, k)))
		b0 := (w & 255)
		b1 := (alShr(w, 8) & 255)
		b2 := (alShr(w, 16) & 255)
		b3 := (alShr(w, 24) & 255)
		return xaAirRtW1dHmaskRev(
			(k - 1),
			alCons(b0, alCons(b1, alCons(b2, alCons(b3, alCons(0, alCons(0, alCons(0, alCons(0, acc)))))))),
		)
	}
}

// Prepends n copies of byte b onto acc.
func xaAirRtW1dRepRev(b any, n any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		return xaAirRtW1dRepRev(b, (n - 1), alCons(b, acc))
	}
}

// Concatenates a list of routine-form lists in order; every shard aggregator uses it to splice its
// per-part `def-` helpers back into one bundle `equal` to the original single quoted list.
func xaAirRtW1dConcat(parts any) any {
	return xaAirRtW1dConcatRev(reverse(parts), nil)
}

// Tail-recursive worker for xa-air-rt-w1d-concat: prepends each part, last to first, onto acc.
func xaAirRtW1dConcatRev(rparts any, acc any) any {
	if (rparts == nil) {
		return acc
	} else {
		return xaAirRtW1dConcatRev(alTail(rparts), xaAppendFast(alHead(rparts), acc))
	}
}

// Exports Wave 1 Data static (data ...) forms: canonical empty HAMT map, 256 single-byte strings,
// SHA-256 H0/K tables, scanner LUTs, and data-structure error/formatting strings.
func xaAirRtW1dData() any {
	shaKVals := []any{
		1116352408,
		1899447441,
		3049323471,
		3921009573,
		961987163,
		1508970993,
		2453635748,
		2870763221,
		3624381080,
		310598401,
		607225278,
		1426881987,
		1925078388,
		2162078206,
		2614888103,
		3248222580,
		3835390401,
		4022224774,
		264347078,
		604807628,
		770255983,
		1249150122,
		1555081692,
		1996064986,
		2554220882,
		2821834349,
		2952996808,
		3210313671,
		3336571891,
		3584528711,
		113926993,
		338241895,
		666307205,
		773529912,
		1294757372,
		1396182291,
		1695183700,
		1986661051,
		2177026350,
		2456956037,
		2730485921,
		2820302411,
		3259730800,
		3345764771,
		3516065817,
		3600352804,
		4094571909,
		275423344,
		430227734,
		506948616,
		659060556,
		883997877,
		958139571,
		1322822218,
		1537002063,
		1747873779,
		1955562222,
		2024104815,
		2227730452,
		2361852424,
		2428436474,
		2756734187,
		3204031479,
		3329325298,
	}
	rawTables := xaAirRtTmplSubst(
		[]any{
			[]any{
				alSym("data"),
				"rt_d_empty_map_raw",
				"raw",
				[]any{168, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 7, 0, 0, 0, 0, 0, 0, 0},
			},
			[]any{alSym("data"), "rt_d_byte_strs", "raw", alSym("$x0")},
			[]any{alSym("data"), "rt_d_sha_h0", "raw", alSym("$x1")},
			[]any{alSym("data"), "rt_d_sha_k", "raw", alSym("$x2")},
			[]any{alSym("data"), "rt_d_sha_k64", "raw", alSym("$x3")},
			[]any{alSym("data"), "rt_d_lut_ws", "raw", alSym("$x4")},
			[]any{alSym("data"), "rt_d_lut_delim", "raw", alSym("$x5")},
			[]any{alSym("data"), "rt_d_simd_ws", "raw", alSym("$x6")},
			[]any{alSym("data"), "rt_d_simd_hmask", "raw", alSym("$x7")},
			[]any{alSym("data"), "rt_d_simd_atom_k", "raw", alSym("$x8")},
			[]any{alSym("data"), "rt_d_bit32", "raw", alSym("$x9")},
			[]any{alSym("data"), "rt_d_hmac_consts", "raw", alSym("$x10")},
			[]any{alSym("data"), "rt_d_crc32c_s8", "raw", alSym("$x11")},
			[]any{alSym("data"), "rt_d_mask8_idx", "raw", alSym("$x12")},
		},
		[]any{
			alSym("$x0"),
			alSym("$x1"),
			alSym("$x2"),
			alSym("$x3"),
			alSym("$x4"),
			alSym("$x5"),
			alSym("$x6"),
			alSym("$x7"),
			alSym("$x8"),
			alSym("$x9"),
			alSym("$x10"),
			alSym("$x11"),
			alSym("$x12"),
		},
		[]any{
			xaAirRtW1dByteStrsRev(255, nil),
			xaAirRtW1dU32sToLe(
				[]any{
					1779033703,
					3144134277,
					1013904242,
					2773480762,
					1359893119,
					2600822924,
					528734635,
					1541459225,
				},
			),
			xaAirRtW1dU32sToLe(shaKVals),
			xaAirRtW1dU32sToU64Le(shaKVals),
			xaAirRtW1dLut256Rev(255, []any{9, 10, 13, 32}, nil),
			xaAirRtW1dLut256Rev(255, []any{9, 10, 13, 32, 34, 39, 40, 41, 44, 59, 96}, nil),
			xaAirRtW1dSplats32Rev(reverse([]any{9, 10, 13, 32}), nil),
			xaAirRtW1dHmaskRev(32, nil),
			xaAirRtW1dSplats32Rev(reverse([]any{211, 59, 96}), nil),
			xaAirRtW1dU32sToLe(
				[]any{
					1,
					2,
					4,
					8,
					16,
					32,
					64,
					128,
					256,
					512,
					1024,
					2048,
					4096,
					8192,
					16384,
					32768,
					65536,
					131072,
					262144,
					524288,
					1048576,
					2097152,
					4194304,
					8388608,
					16777216,
					33554432,
					67108864,
					134217728,
					268435456,
					536870912,
					1073741824,
					2147483648,
				},
			),
			xaAirRtW1dRepRev(
				54,
				16,
				xaAirRtW1dRepRev(92, 16, alCons(128, xaAirRtW1dRepRev(0, 29, []any{3, 0}))),
			),
			xaAirRtW1dCrc32cS8Bytes(),
			xaAirRtW1dMask8Bytes(),
		},
	)
	strs := []any{
		[]any{alSym("data"), "rt_d_msg_not_map", "string", "Expected map\n"},
		[]any{alSym("data"), "rt_d_msg_not_slice", "string", "Expected slice\n"},
		[]any{alSym("data"), "rt_d_msg_depth", "string", "Maximum recursion depth exceeded\n"},
		[]any{
			alSym("data"),
			"rt_d_msg_i32_rng",
			"string",
			"i32 element out of range (expected -2147483648..2147483647)\n",
		},
		[]any{alSym("data"), "rt_d_msg_u8_rng", "string", "u8 element out of range (expected 0..255)\n"},
		[]any{alSym("data"), "rt_d_msg_f32add_len", "string", "f32-vec-add length mismatch\n"},
		[]any{alSym("data"), "rt_d_msg_i32add_len", "string", "i32-vec-add length mismatch\n"},
		[]any{alSym("data"), "rt_d_msg_nul", "string", "Path contains interior NUL byte\n"},
		[]any{
			alSym("data"),
			"rt_d_msg_map_odd",
			"string",
			"map expects even number of key/value arguments\n",
		},
		[]any{alSym("data"), "rt_d_fmt_map_pfx", "string", "#<map:"},
		[]any{alSym("data"), "rt_d_fmt_pid_pfx", "string", "#<pid:"},
		[]any{alSym("data"), "rt_d_fmt_fut", "string", "#<future>"},
		[]any{alSym("data"), "rt_d_fmt_f64v_pfx", "string", "#<f64-vec:"},
		[]any{alSym("data"), "rt_d_fmt_i64v_pfx", "string", "#<i64-vec:"},
		[]any{alSym("data"), "rt_d_fmt_f32v_pfx", "string", "#<f32-vec:"},
		[]any{alSym("data"), "rt_d_fmt_i32v_pfx", "string", "#<i32-vec:"},
		[]any{alSym("data"), "rt_d_fmt_u8v_pfx", "string", "#<u8-vec:"},
		[]any{alSym("data"), "rt_d_fmt_eb_pfx", "string", "#<ext-bytes len="},
		[]any{alSym("data"), "rt_d_fmt_mb", "string", "#<mut-bytes>"},
		[]any{alSym("data"), "rt_d_msg_eb_nothash", "string", "ext-bytes: not-hashable\n"},
		[]any{alSym("data"), "rt_d_ef_strbuf", "string", "strbuf: expected builder, got "},
		[]any{alSym("data"), "rt_d_fmt_gt", "string", ">"},
		[]any{alSym("data"), "rt_d_fmt_squote", "string", "'"},
		[]any{alSym("data"), "rt_d_fmt_dotch", "string", "."},
		[]any{alSym("data"), "rt_d_fmt_bar", "string", "|"},
		[]any{alSym("data"), "rt_d_fmt_esc_nl", "string", "\\n"},
		[]any{alSym("data"), "rt_d_fmt_esc_tab", "string", "\\t"},
		[]any{alSym("data"), "rt_d_fmt_esc_cr", "string", "\\r"},
		[]any{alSym("data"), "rt_d_w1d_io", "string", "File I/O error\n"},
	}
	return xaAirRtW1dConcat(
		[]any{
			rawTables,
			strs,
			xaAirRtW1dHtmlData(),
			xaAirRtW1dAeadData(),
			xaAirRtW1dBlake2bData(),
			xaAirRtW1dSha1Data(),
			xaAirRtW1dHmacData(),
			xaAirRtW1dModexpData(),
			xaAirRtW1dSivData(),
		},
	)
}

// Table-driven builder for Group A error traps and val-returning noreturn error trampolines.
// local
func xaAirRtW1dErrBuildLoop(specs any, acc any) any {
	if (specs == nil) {
		return reverse(acc)
	} else {
		sp := alHead(specs)
		tag := nth(0, sp)
		form := func() any {
			if alEq(tag, alSym("fatal")) {
				return xaAirRtTmplS2(
					[]any{
						alSym("routine"),
						alSym("$x0"),
						nil,
						alSym("->"),
						nil,
						[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
						[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), alSym("$x1")}},
					},
					[]any{alSym("$x0"), alSym("$x1")},
					nth(1, sp),
					nth(2, sp),
				)
			} else if alEq(tag, alSym("expects")) {
				return xaAirRtTmplS2(
					[]any{
						alSym("routine"),
						alSym("$x0"),
						[]any{[]any{alSym("w"), alSym("i64")}},
						alSym("->"),
						nil,
						[]any{alSym("attrs"), alSym("noreturn")},
						[]any{alSym("tailcall"), "rt_err_expects", []any{alSym("data"), alSym("$x1")}, alSym("w")},
					},
					[]any{alSym("$x0"), alSym("$x1")},
					nth(1, sp),
					nth(2, sp),
				)
			} else if alEq(tag, alSym("val")) {
				return xaAirRtTmplS3(
					[]any{
						alSym("routine"),
						alSym("$x0"),
						alSym("$x1"),
						alSym("->"),
						[]any{alSym("val")},
						[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
						alCons(alSym("call-void"), alSym("$x2")),
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{alSym("$x0"), alSym("$x1"), alSym("$x2")},
					nth(1, sp),
					nth(2, sp),
					alCons(nth(3, sp), nth(4, sp)),
				)
			} else {
				return nth(1, sp)
			}
		}()
		return xaAirRtW1dErrBuildLoop(alTail(specs), alCons(form, acc))
	}
}

// Part 1 of the Group A helper routine bundle: error traps and val-returning noreturn error trampolines (30 routines).
// local
func xaAirRtW1dHelperPart01() any {
	return xaAirRtW1dErrBuildLoop(
		[]any{
			[]any{alSym("fatal"), "rt_err_not_map", "rt_d_msg_not_map"},
			[]any{alSym("fatal"), "rt_err_not_slice", "rt_d_msg_not_slice"},
			[]any{alSym("fatal"), "rt_err_depth", "rt_d_msg_depth"},
			[]any{alSym("fatal"), "rt_err_i32_rng", "rt_d_msg_i32_rng"},
			[]any{alSym("fatal"), "rt_err_u8_rng", "rt_d_msg_u8_rng"},
			[]any{
				alSym("raw"),
				[]any{
					alSym("routine"),
					"rt_err_vsz",
					[]any{[]any{alSym("mx"), alSym("i64")}},
					alSym("->"),
					nil,
					[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
					[]any{alSym("call-void"), "rt_restore_heap_regs"},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("mx"), 33554432},
						[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_ef_vsz_33m"}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("mx"), 134217724},
						[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_ef_vsz_134m"}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("mx"), 268435456},
						[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_ef_vsz_268m"}},
					},
					[]any{alSym("tailcall"), "rt_prim_oob"},
				},
			},
			[]any{alSym("expects"), "rt_err_not_f64", "rt_d_ef_f64"},
			[]any{alSym("expects"), "rt_err_not_i64v", "rt_d_ef_i64v"},
			[]any{alSym("expects"), "rt_err_not_f64v", "rt_d_ef_f64v"},
			[]any{alSym("expects"), "rt_err_not_f32v", "rt_d_ef_f32v"},
			[]any{alSym("expects"), "rt_err_not_i32v", "rt_d_ef_i32v"},
			[]any{alSym("expects"), "rt_err_not_u8v", "rt_d_ef_u8v"},
			[]any{alSym("fatal"), "rt_err_f32add_len", "rt_d_msg_f32add_len"},
			[]any{alSym("fatal"), "rt_err_i32add_len", "rt_d_msg_i32add_len"},
			[]any{alSym("fatal"), "rt_err_nul", "rt_d_msg_nul"},
			[]any{alSym("fatal"), "rt_err_io", "rt_d_w1d_io"},
			[]any{alSym("val"), "rt_w1d_err_not_map_val", nil, "rt_err_not_map", nil},
			[]any{alSym("val"), "rt_w1d_err_not_slice_val", nil, "rt_err_not_slice", nil},
			[]any{alSym("val"), "rt_w1d_err_not_str_val", nil, "rt_err_not_str", nil},
			[]any{alSym("val"), "rt_w1d_err_not_num_val", nil, "rt_err_not_num", nil},
			[]any{
				alSym("val"),
				"rt_w1d_err_not_i64v_val",
				[]any{[]any{alSym("w"), alSym("i64")}},
				"rt_err_not_i64v",
				[]any{alSym("w")},
			},
			[]any{
				alSym("val"),
				"rt_w1d_err_not_f64v_val",
				[]any{[]any{alSym("w"), alSym("i64")}},
				"rt_err_not_f64v",
				[]any{alSym("w")},
			},
			[]any{
				alSym("val"),
				"rt_w1d_err_not_f32v_val",
				[]any{[]any{alSym("w"), alSym("i64")}},
				"rt_err_not_f32v",
				[]any{alSym("w")},
			},
			[]any{
				alSym("val"),
				"rt_w1d_err_not_i32v_val",
				[]any{[]any{alSym("w"), alSym("i64")}},
				"rt_err_not_i32v",
				[]any{alSym("w")},
			},
			[]any{
				alSym("val"),
				"rt_w1d_err_not_u8v_val",
				[]any{[]any{alSym("w"), alSym("i64")}},
				"rt_err_not_u8v",
				[]any{alSym("w")},
			},
			[]any{alSym("val"), "rt_w1d_err_i32_rng_val", nil, "rt_err_i32_rng", nil},
			[]any{alSym("val"), "rt_w1d_err_u8_rng_val", nil, "rt_err_u8_rng", nil},
			[]any{
				alSym("val"),
				"rt_w1d_err_len_type_val",
				[]any{[]any{alSym("v"), alSym("val")}},
				"rt_err_len_type",
				[]any{alSym("v")},
			},
			[]any{
				alSym("val"),
				"rt_w1d_err_expects_val",
				[]any{[]any{alSym("pfx"), alSym("val")}, []any{alSym("w"), alSym("i64")}},
				"rt_err_expects",
				[]any{alSym("pfx"), alSym("w")},
			},
			[]any{
				alSym("val"),
				"rt_w1d_err_vsz_val",
				[]any{[]any{alSym("mx"), alSym("i64")}},
				"rt_err_vsz",
				[]any{alSym("mx")},
			},
		},
		nil,
	)
}

// Builds a range-checked integer lane unboxing routine (`rt_w1d_val_to_i32` / `rt_w1d_val_to_u8`).
// local
func xaAirRtW1dValToRngRoutine(rname any, err any, lo any, hi any) any {
	return xaAirRtTmplS4(
		[]any{
			alSym("routine"),
			alSym("$x0"),
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("w"), 7}, 6},
							[]any{alSym("call-void"), alSym("$x1")},
							[]any{alSym("call-void"), "rt_err_not_num"},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("v"), alSym("i64"), []any{alSym("sar"), alSym("w"), 3}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("v"), alSym("$x2")},
							[]any{alSym(">"), alSym("v"), alSym("$x3")},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), alSym("$x1")}, []any{alSym("ret"), 0}},
					},
					[]any{alSym("ret"), alSym("v")},
				},
			},
		},
		[]any{alSym("$x0"), alSym("$x1"), alSym("$x2"), alSym("$x3")},
		rname,
		err,
		lo,
		hi,
	)
}

// Builds the shared exact single-rounding RNE BigInt -> IEEE float bit extraction block for f64 and f32.
// local
func xaAirRtW1dBigNormRne(objExpr any, zret any, remSym any, msh any, rmask any, rsh any, smask any, csh any, bias any, emax any, infb any, esh any, mmask any, negForm any, retForm any) any {
	return xaAirRtTmplSubst(
		[]any{
			alSym("let*"),
			[]any{
				[]any{alSym("obj"), alSym("i64"), alSym("$x0")},
				[]any{
					alSym("sign"),
					alSym("i64"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 8},
				},
				[]any{
					alSym("nl"),
					alSym("i64"),
					[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 16},
				},
				[]any{alSym("lbase"), alSym("i64"), []any{alSym("+"), alSym("obj"), 24}},
			},
			[]any{
				alSym("while"),
				[]any{alSym(">"), alSym("nl"), 0},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("lbase")},
								[]any{alSym("*"), []any{alSym("-"), alSym("nl"), 1}, 4},
							},
						},
						0,
					},
					[]any{alSym("break")},
					[]any{alSym("set!"), alSym("nl"), []any{alSym("-"), alSym("nl"), 1}},
				},
			},
			[]any{alSym("if"), []any{alSym("<="), alSym("nl"), 0}, alSym("$x1")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("top_idx"), alSym("i64"), []any{alSym("-"), alSym("nl"), 1}},
					[]any{
						alSym("l0"),
						alSym("i64"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("lbase")},
								[]any{alSym("*"), alSym("top_idx"), 4},
							},
						},
					},
					[]any{alSym("hi64"), alSym("i64"), []any{alSym("shl"), alSym("l0"), 32}},
					[]any{alSym("lo32"), alSym("i64"), 0},
					[]any{alSym("sticky"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("top_idx"), 1},
					[]any{
						alSym("set!"),
						alSym("hi64"),
						[]any{
							alSym("or"),
							alSym("hi64"),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i32"),
									[]any{alSym("i64->ptr"), alSym("lbase")},
									[]any{alSym("*"), []any{alSym("-"), alSym("top_idx"), 1}, 4},
								},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("top_idx"), 2},
					[]any{
						alSym("set!"),
						alSym("lo32"),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("lbase")},
								[]any{alSym("*"), []any{alSym("-"), alSym("top_idx"), 2}, 4},
							},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("si"), alSym("i64"), []any{alSym("-"), alSym("top_idx"), 2}}},
					[]any{
						alSym("while"),
						[]any{alSym(">"), alSym("si"), 0},
						[]any{alSym("set!"), alSym("si"), []any{alSym("-"), alSym("si"), 1}},
						[]any{
							alSym("set!"),
							alSym("sticky"),
							[]any{
								alSym("or"),
								alSym("sticky"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i32"),
										[]any{alSym("i64->ptr"), alSym("lbase")},
										[]any{alSym("*"), alSym("si"), 4},
									},
								},
							},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("lz"), alSym("i64"), []any{alSym("clz"), alSym("hi64")}},
						[]any{
							alSym("norm64"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("lz"), 0},
								[]any{
									alSym("or"),
									[]any{alSym("shl"), alSym("hi64"), alSym("lz")},
									[]any{alSym("shr"), alSym("lo32"), []any{alSym("-"), 32, alSym("lz")}},
								},
								alSym("hi64"),
							},
						},
						[]any{
							alSym("rem_lo32"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("lz"), 0},
								[]any{alSym("and"), []any{alSym("shl"), alSym("lo32"), alSym("lz")}, 4294967295},
								alSym("lo32"),
							},
						},
						[]any{
							alSym("exp"),
							alSym("i64"),
							[]any{alSym("-"), []any{alSym("+"), []any{alSym("shl"), alSym("top_idx"), 5}, 31}, alSym("lz")},
						},
						[]any{alSym("mant"), alSym("i64"), []any{alSym("shr"), alSym("norm64"), alSym("$x2")}},
						[]any{alSym("$x3"), alSym("i64"), []any{alSym("and"), alSym("norm64"), alSym("$x4")}},
						[]any{alSym("rnd"), alSym("i64"), []any{alSym("shr"), alSym("$x3"), alSym("$x5")}},
						[]any{
							alSym("stk"),
							alSym("i64"),
							[]any{
								alSym("or"),
								[]any{alSym("and"), alSym("$x3"), alSym("$x6")},
								[]any{alSym("or"), alSym("rem_lo32"), alSym("sticky")},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("rnd"), 0},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("!="), alSym("stk"), 0},
								[]any{alSym("!="), []any{alSym("and"), alSym("mant"), 1}, 0},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("mant"), []any{alSym("+"), alSym("mant"), 1}},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("shr"), alSym("mant"), alSym("$x7")}, 0},
									[]any{
										alSym("progn"),
										[]any{alSym("set!"), alSym("mant"), []any{alSym("shr"), alSym("mant"), 1}},
										[]any{alSym("set!"), alSym("exp"), []any{alSym("+"), alSym("exp"), 1}},
									},
								},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("bexp"), alSym("i64"), []any{alSym("+"), alSym("exp"), alSym("$x8")}},
							[]any{
								alSym("fbits"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym(">="), alSym("bexp"), alSym("$x9")},
									alSym("$x10"),
									[]any{
										alSym("or"),
										[]any{alSym("shl"), alSym("bexp"), alSym("$x11")},
										[]any{alSym("and"), alSym("mant"), alSym("$x12")},
									},
								},
							},
						},
						[]any{alSym("if"), []any{alSym("<"), alSym("sign"), 0}, alSym("$x13")},
						alSym("$x14"),
					},
				},
			},
		},
		[]any{
			alSym("$x0"),
			alSym("$x1"),
			alSym("$x2"),
			alSym("$x3"),
			alSym("$x4"),
			alSym("$x5"),
			alSym("$x6"),
			alSym("$x7"),
			alSym("$x8"),
			alSym("$x9"),
			alSym("$x10"),
			alSym("$x11"),
			alSym("$x12"),
			alSym("$x13"),
			alSym("$x14"),
		},
		[]any{
			objExpr,
			zret,
			msh,
			remSym,
			rmask,
			rsh,
			smask,
			csh,
			bias,
			emax,
			infb,
			esh,
			mmask,
			negForm,
			retForm,
		},
	)
}

// Part 2 of the Group A helper routine bundle: sandbox charge, writability, BigInt/numeric conversions (10 routines).
// local
func xaAirRtW1dHelperPart02() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_sb_charge",
			[]any{[]any{alSym("cost"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 320}},
							0,
						},
						2,
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("cur"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 328}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("cur"), alSym("cost")},
							[]any{
								alSym("progn"),
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 328}},
									0,
									-1,
								},
								[]any{alSym("call-void"), "rt_sandbox_fuel_err"},
								[]any{alSym("ret")},
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 328}},
							0,
							[]any{alSym("-"), alSym("cur"), alSym("cost")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_in_nursery",
			[]any{[]any{alSym("obj"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
					[]any{alSym("ab"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-base")}},
					[]any{
						alSym("lo"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("u<"), alSym("ns"), alSym("ab")}, alSym("ab"), alSym("ns")},
					},
					[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("u>="), alSym("obj"), alSym("lo")},
							[]any{alSym("u<"), alSym("obj"), alSym("ne")},
						},
						1,
						0,
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_vec_writable",
			[]any{[]any{alSym("obj"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("ns"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
					[]any{alSym("ab"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-base")}},
					[]any{
						alSym("lo"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("u<"), alSym("ns"), alSym("ab")}, alSym("ab"), alSym("ns")},
					},
					[]any{alSym("ne"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("u>="), alSym("obj"), alSym("lo")},
						[]any{alSym("u<"), alSym("obj"), alSym("ne")},
					},
					[]any{alSym("ret"), 1},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), alSym("ab"), 0},
						[]any{alSym("!="), []any{alSym("tc-load"), alSym("arena-depth")}, 0},
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}}},
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym("!="), alSym("sb"), 0}, []any{alSym("!="), alSym("sb"), 3}},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("u>="), alSym("obj"), []any{alSym("tc-load"), alSym("old-start")}},
							[]any{alSym("u<"), alSym("obj"), []any{alSym("tc-load"), alSym("old-bump")}},
						},
						[]any{alSym("ret"), 1},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("obj"), 4095}, 16},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("hdr"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, 0},
							},
						},
						[]any{
							alSym("ret"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("!="), []any{alSym("and"), alSym("hdr"), 4}, 0},
									[]any{
										alSym("=="),
										[]any{alSym("load-acq"), alSym("i64"), []any{alSym("i64->ptr"), alSym("obj")}, -8},
										1,
									},
									[]any{
										alSym("=="),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("obj"), []any{alSym("shr"), alSym("hdr"), 8}}},
											0,
										},
										0,
									},
								},
								1,
								0,
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_alloc_big2",
			[]any{[]any{alSym("sign"), alSym("i64")}, []any{alSym("lo"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", 32}},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
				},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 0, 8240},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("sign")},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 16, 2},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("pp"),
					24,
					[]any{alSym("trunc"), alSym("i32"), alSym("lo")},
				},
				[]any{
					alSym("store"),
					alSym("i32"),
					alSym("pp"),
					28,
					[]any{alSym("trunc"), alSym("i32"), []any{alSym("shr"), alSym("lo"), 32}},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 6}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_u64_to_val",
			[]any{[]any{alSym("u"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("shr"), alSym("u"), 60}, 0},
				[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("u"), 3}}},
			},
			[]any{alSym("tailcall"), "rt_w1d_alloc_big2", 1, alSym("u")},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_i64_to_val",
			[]any{[]any{alSym("x"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("sx"), alSym("i64"), []any{alSym("shl"), alSym("x"), 3}}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("sar"), alSym("sx"), 3}, alSym("x")},
					[]any{alSym("ret"), []any{alSym("fix-word"), alSym("sx")}},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym(">"), alSym("x"), 0},
				[]any{alSym("tailcall"), "rt_w1d_alloc_big2", 1, alSym("x")},
				[]any{alSym("tailcall"), "rt_w1d_alloc_big2", -1, []any{alSym("-"), 0, alSym("x")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_i128_to_val",
			[]any{[]any{alSym("lo"), alSym("i64")}, []any{alSym("hi"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("hi"), []any{alSym("sar"), alSym("lo"), 63}},
				[]any{alSym("tailcall"), "rt_w1d_i64_to_val", alSym("lo")},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("sign"), alSym("i64"), 1},
					[]any{alSym("mlo"), alSym("i64"), alSym("lo")},
					[]any{alSym("mhi"), alSym("i64"), alSym("hi")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("hi"), 0},
					[]any{
						alSym("progn"),
						[]any{alSym("set!"), alSym("sign"), -1},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("nlo"), alSym("i64"), []any{alSym("xor"), alSym("lo"), -1}},
								[]any{alSym("nhi"), alSym("i64"), []any{alSym("xor"), alSym("hi"), -1}},
							},
							[]any{alSym("set!"), alSym("mlo"), []any{alSym("+"), alSym("nlo"), 1}},
							[]any{
								alSym("set!"),
								alSym("mhi"),
								[]any{
									alSym("+"),
									alSym("nhi"),
									[]any{alSym("if"), []any{alSym("u<"), alSym("mlo"), alSym("nlo")}, 1, 0},
								},
							},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("nl"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("mhi"), 0},
								2,
								[]any{alSym("if"), []any{alSym("=="), []any{alSym("shr"), alSym("mhi"), 32}, 0}, 3, 4},
							},
						},
						[]any{
							alSym("totb"),
							alSym("i64"),
							[]any{alSym("and"), []any{alSym("+"), 24, []any{alSym("*"), alSym("nl"), 4}, 7}, -8},
						},
						[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
						[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("pp"),
						0,
						[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 48},
					},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("sign")},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 16, alSym("nl")},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("pp"),
						24,
						[]any{alSym("trunc"), alSym("i32"), alSym("mlo")},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("pp"),
						28,
						[]any{alSym("trunc"), alSym("i32"), []any{alSym("shr"), alSym("mlo"), 32}},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("nl"), 2},
						[]any{
							alSym("store"),
							alSym("i32"),
							alSym("pp"),
							32,
							[]any{alSym("trunc"), alSym("i32"), alSym("mhi")},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("nl"), 3},
						[]any{
							alSym("store"),
							alSym("i32"),
							alSym("pp"),
							36,
							[]any{alSym("trunc"), alSym("i32"), []any{alSym("shr"), alSym("mhi"), 32}},
						},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 6}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_val_to_low_u64",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}},
					[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 0},
					[]any{alSym("ret"), []any{alSym("sar"), alSym("w"), 3}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("tg"), 6},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_not_num"}, []any{alSym("ret"), 0}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 6}}},
						[]any{alSym("sign"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 8}},
						[]any{alSym("nl"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 16}},
					},
					[]any{alSym("if"), []any{alSym("<="), alSym("nl"), 0}, []any{alSym("ret"), 0}},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("mag"),
								alSym("i64"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("op"), 24}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("nl"), 1},
							[]any{
								alSym("set!"),
								alSym("mag"),
								[]any{
									alSym("or"),
									alSym("mag"),
									[]any{
										alSym("shl"),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("op"), 28}},
										32,
									},
								},
							},
						},
						[]any{
							alSym("ret"),
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("sign"), 0},
								[]any{alSym("-"), 0, alSym("mag")},
								alSym("mag"),
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_val_to_i64_slow",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let-mv"),
				[]any{[]any{alSym("lane"), alSym("i64")}, []any{alSym("ok"), alSym("i64")}},
				[]any{alSym("call"), "rt_try_unbox_i64", alSym("x")},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("ok"), 0},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_not_num"}, []any{alSym("ret"), 0}},
				},
				[]any{alSym("ret"), alSym("lane")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_val_to_i64",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("and"), alSym("w"), 7}, 0},
					[]any{alSym("ret"), []any{alSym("sar"), alSym("w"), 3}},
				},
				[]any{alSym("tailcall"), "rt_w1d_val_to_i64_slow", []any{alSym("i64->val"), alSym("w")}},
			},
		},
	}
}

// Part 3 of the Group A helper routine bundle: range-checked i32/u8 unboxers, exact f64/f32 RNE converters,
// index bounds and u64 decimal formatter (8 routines).
// local
func xaAirRtW1dHelperPart03() any {
	return xaAirRtTmplS4([]any{
		alSym("$x0"),
		alSym("$x1"),
		[]any{
			alSym("routine"),
			"rt_w1d_big_to_f64",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("f64")},
			[]any{alSym("attrs"), alSym("noguard")},
			alSym("$x2"),
		},
		[]any{
			alSym("routine"),
			"rt_w1d_val_to_f64",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("f64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}},
					[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 0},
					[]any{alSym("ret"), []any{alSym("i64->f64"), []any{alSym("sar"), alSym("w"), 3}}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 5},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("hdr"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("hdr"), 248}, 216},
							[]any{
								alSym("ret"),
								[]any{
									alSym("load"),
									alSym("f64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
									8,
								},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 6},
					[]any{alSym("tailcall"), "rt_w1d_big_to_f64", alSym("x")},
				},
				[]any{alSym("call-void"), "rt_err_not_f64", alSym("w")},
				[]any{alSym("ret"), []any{alSym("f"), 0.0}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f64_box",
			[]any{[]any{alSym("x"), alSym("f64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("tailcall"), "rt_f64_box", alSym("x")},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_val_to_f32_bits",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("i32")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}},
					[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 0},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("v"), alSym("i64"), []any{alSym("sar"), alSym("w"), 3}}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("v"), 0},
							[]any{alSym("ret"), []any{alSym("trunc"), alSym("i32"), 0}},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("neg"), alSym("i64"), []any{alSym("if"), []any{alSym("<"), alSym("v"), 0}, 1, 0}},
								[]any{
									alSym("mag"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("neg"), 0},
										[]any{alSym("-"), 0, alSym("v")},
										alSym("v"),
									},
								},
								[]any{alSym("lz"), alSym("i64"), []any{alSym("clz"), alSym("mag")}},
								[]any{alSym("norm64"), alSym("i64"), []any{alSym("shl"), alSym("mag"), alSym("lz")}},
								[]any{alSym("exp"), alSym("i64"), []any{alSym("-"), 63, alSym("lz")}},
								[]any{alSym("mant"), alSym("i64"), []any{alSym("shr"), alSym("norm64"), 40}},
								[]any{alSym("rem40"), alSym("i64"), []any{alSym("and"), alSym("norm64"), 1099511627775}},
								[]any{alSym("rnd"), alSym("i64"), []any{alSym("shr"), alSym("rem40"), 39}},
								[]any{alSym("stk"), alSym("i64"), []any{alSym("and"), alSym("rem40"), 549755813887}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("rnd"), 0},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("!="), alSym("stk"), 0},
										[]any{alSym("!="), []any{alSym("and"), alSym("mant"), 1}, 0},
									},
									[]any{
										alSym("progn"),
										[]any{alSym("set!"), alSym("mant"), []any{alSym("+"), alSym("mant"), 1}},
										[]any{
											alSym("if"),
											[]any{alSym("!="), []any{alSym("shr"), alSym("mant"), 24}, 0},
											[]any{
												alSym("progn"),
												[]any{alSym("set!"), alSym("mant"), []any{alSym("shr"), alSym("mant"), 1}},
												[]any{alSym("set!"), alSym("exp"), []any{alSym("+"), alSym("exp"), 1}},
											},
										},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("fbits"),
										alSym("i64"),
										[]any{
											alSym("or"),
											[]any{alSym("shl"), []any{alSym("+"), alSym("exp"), 127}, 23},
											[]any{alSym("and"), alSym("mant"), 8388607},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("neg"), 0},
									[]any{alSym("set!"), alSym("fbits"), []any{alSym("or"), alSym("fbits"), 2147483648}},
								},
								[]any{alSym("ret"), []any{alSym("trunc"), alSym("i32"), alSym("fbits")}},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 5},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("hdr"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("hdr"), 248}, 216},
							[]any{
								alSym("ret"),
								[]any{
									alSym("f32->bits"),
									[]any{
										alSym("f64->f32"),
										[]any{
											alSym("load"),
											alSym("f64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
											8,
										},
									},
								},
							},
						},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("tg"), 6}, alSym("$x3")},
				[]any{alSym("call-void"), "rt_err_not_num"},
				[]any{alSym("ret"), []any{alSym("trunc"), alSym("i32"), 0}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_idx_bounds",
			[]any{[]any{alSym("idx"), alSym("val")}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), 0}},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("i"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}}},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("i"), 0},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), alSym("n")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<"), alSym("i"), 0}, []any{alSym(">="), alSym("i"), alSym("n")}},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), 0}},
					},
					[]any{alSym("ret"), alSym("i")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_u64_to_str",
			[]any{[]any{alSym("u"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tmp"), alSym("i64"), alSym("u")}, []any{alSym("nd"), alSym("i64"), 1}},
				[]any{
					alSym("while"),
					[]any{alSym("u>="), alSym("tmp"), 10},
					[]any{alSym("set!"), alSym("nd"), []any{alSym("+"), alSym("nd"), 1}},
					[]any{alSym("set!"), alSym("tmp"), []any{alSym("udiv"), alSym("tmp"), 10}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("nd")}},
						[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}},
						[]any{alSym("rem"), alSym("i64"), alSym("u")},
						[]any{alSym("idx"), alSym("i64"), []any{alSym("-"), alSym("nd"), 1}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("u>="), alSym("rem"), 10},
						[]any{
							alSym("store"),
							alSym("i8"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
							alSym("idx"),
							[]any{
								alSym("trunc"),
								alSym("i8"),
								[]any{alSym("+"), []any{alSym("urem"), alSym("rem"), 10}, 48},
							},
						},
						[]any{alSym("set!"), alSym("rem"), []any{alSym("udiv"), alSym("rem"), 10}},
						[]any{alSym("set!"), alSym("idx"), []any{alSym("-"), alSym("idx"), 1}},
					},
					[]any{
						alSym("store"),
						alSym("i8"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
						alSym("idx"),
						[]any{alSym("trunc"), alSym("i8"), []any{alSym("+"), alSym("rem"), 48}},
					},
					[]any{alSym("ret"), alSym("out")},
				},
			},
		},
	}, []any{alSym("$x0"), alSym("$x1"), alSym("$x2"), alSym("$x3")}, xaAirRtW1dValToRngRoutine("rt_w1d_val_to_i32", "rt_err_i32_rng", -2147483648, 2147483647), xaAirRtW1dValToRngRoutine("rt_w1d_val_to_u8", "rt_err_u8_rng", 0, 255), xaAirRtW1dBigNormRne(
		[]any{alSym("-"), []any{alSym("val->i64"), alSym("x")}, 6},
		[]any{
			alSym("let"),
			[]any{
				[]any{
					alSym("zbits"),
					alSym("i64"),
					[]any{alSym("if"), []any{alSym("<"), alSym("sign"), 0}, -9223372036854775808, 0},
				},
			},
			[]any{alSym("ret"), []any{alSym("bits->f64"), alSym("zbits")}},
		},
		alSym("rem11"),
		11,
		2047,
		10,
		1023,
		53,
		1023,
		2047,
		9218868437227405312,
		52,
		4503599627370495,
		[]any{alSym("set!"), alSym("fbits"), []any{alSym("xor"), alSym("fbits"), -9223372036854775808}},
		[]any{alSym("ret"), []any{alSym("bits->f64"), alSym("fbits")}},
	), xaAirRtW1dBigNormRne(
		[]any{alSym("-"), alSym("w"), 6},
		[]any{
			alSym("ret"),
			[]any{
				alSym("trunc"),
				alSym("i32"),
				[]any{alSym("if"), []any{alSym("<"), alSym("sign"), 0}, -2147483648, 0},
			},
		},
		alSym("rem40"),
		40,
		1099511627775,
		39,
		549755813887,
		24,
		127,
		255,
		2139095040,
		23,
		8388607,
		[]any{alSym("set!"), alSym("fbits"), []any{alSym("or"), alSym("fbits"), 2147483648}},
		[]any{alSym("ret"), []any{alSym("trunc"), alSym("i32"), alSym("fbits")}},
	))
}

// Table-driven builder for all 25 native wrapping 64-bit u64 ALU runtime fallback routines.
// local
func xaAirRtW1dU64BuildLoop(specs any, acc any) any {
	if (specs == nil) {
		return reverse(acc)
	} else {
		sp := alTail(alHead(specs))
		nm := nth(0, sp)
		kind := nth(1, sp)
		binBinds := []any{
			[]any{alSym("ua"), alSym("i64"), []any{alSym("call"), "rt_w1d_val_to_low_u64", alSym("a")}},
			[]any{alSym("ub"), alSym("i64"), []any{alSym("call"), "rt_w1d_val_to_low_u64", alSym("b")}},
		}
		form := func() any {
			if alEq(kind, alSym("un")) {
				return xaAirRtTmplS3(
					[]any{
						alSym("routine"),
						alSym("$x0"),
						[]any{[]any{alSym("x"), alSym("val")}},
						alSym("->"),
						[]any{alSym("val")},
						[]any{alSym("attrs"), alSym("noguard")},
						[]any{alSym("tailcall"), alSym("$x1"), alSym("$x2")},
					},
					[]any{alSym("$x0"), alSym("$x1"), alSym("$x2")},
					nm,
					nth(2, sp),
					nth(3, sp),
				)
			} else if alEq(kind, alSym("bin")) {
				return xaAirRtTmplS3(
					[]any{
						alSym("routine"),
						alSym("$x0"),
						[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
						alSym("->"),
						[]any{alSym("val")},
						[]any{alSym("attrs"), alSym("noguard")},
						[]any{
							alSym("let*"),
							alSym("$x1"),
							[]any{alSym("tailcall"), "rt_w1d_u64_to_val", []any{alSym("$x2"), alSym("ua"), alSym("ub")}},
						},
					},
					[]any{alSym("$x0"), alSym("$x1"), alSym("$x2")},
					nm,
					binBinds,
					nth(2, sp),
				)
			} else if alEq(kind, alSym("div")) {
				return xaAirRtTmplS3(
					[]any{
						alSym("routine"),
						alSym("$x0"),
						[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
						alSym("->"),
						[]any{alSym("val")},
						[]any{alSym("attrs"), alSym("noguard")},
						[]any{
							alSym("let*"),
							alSym("$x1"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("ub"), 0},
								[]any{alSym("progn"), []any{alSym("call-void"), "rt_div_zero"}, []any{alSym("ret"), []any{nil}}},
							},
							[]any{alSym("tailcall"), "rt_w1d_u64_to_val", []any{alSym("$x2"), alSym("ua"), alSym("ub")}},
						},
					},
					[]any{alSym("$x0"), alSym("$x1"), alSym("$x2")},
					nm,
					binBinds,
					nth(2, sp),
				)
			} else if alEq(kind, alSym("flag")) {
				return xaAirRtTmplS3(
					[]any{
						alSym("routine"),
						alSym("$x0"),
						[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
						alSym("->"),
						[]any{alSym("val")},
						[]any{alSym("attrs"), alSym("noguard")},
						[]any{
							alSym("let*"),
							alSym("$x1"),
							[]any{
								alSym("ret"),
								[]any{alSym("if"), alSym("$x2"), []any{alSym("fix-word"), 8}, []any{alSym("fix-word"), 0}},
							},
						},
					},
					[]any{alSym("$x0"), alSym("$x1"), alSym("$x2")},
					nm,
					binBinds,
					nth(2, sp),
				)
			} else if alEq(kind, alSym("rot")) {
				return xaAirRtTmplS3(
					[]any{
						alSym("routine"),
						alSym("$x0"),
						[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
						alSym("->"),
						[]any{alSym("val")},
						[]any{alSym("attrs"), alSym("noguard")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("ua"), alSym("i64"), []any{alSym("call"), "rt_w1d_val_to_low_u64", alSym("a")}},
								[]any{
									alSym("k"),
									alSym("i64"),
									[]any{alSym("and"), []any{alSym("call"), "rt_w1d_val_to_low_u64", alSym("b")}, 63},
								},
							},
							[]any{
								alSym("tailcall"),
								"rt_w1d_u64_to_val",
								[]any{
									alSym("or"),
									[]any{alSym("$x1"), alSym("ua"), alSym("k")},
									[]any{alSym("$x2"), alSym("ua"), []any{alSym("-"), 0, alSym("k")}},
								},
							},
						},
					},
					[]any{alSym("$x0"), alSym("$x1"), alSym("$x2")},
					nm,
					nth(2, sp),
					nth(3, sp),
				)
			} else {
				return xaAirRtTmplS3(
					[]any{
						alSym("routine"),
						alSym("$x0"),
						[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
						alSym("->"),
						[]any{alSym("val")},
						[]any{alSym("attrs"), alSym("noguard")},
						[]any{
							alSym("let*"),
							alSym("$x1"),
							[]any{
								alSym("ret"),
								[]any{
									alSym("if"),
									[]any{alSym("$x2"), alSym("ua"), alSym("ub")},
									[]any{alSym("true")},
									[]any{nil},
								},
							},
						},
					},
					[]any{alSym("$x0"), alSym("$x1"), alSym("$x2")},
					nm,
					binBinds,
					nth(2, sp),
				)
			}
		}()
		return xaAirRtW1dU64BuildLoop(alTail(specs), alCons(form, acc))
	}
}

// Part 4 of the Group A helper routine bundle: all 25 wrapping 64-bit u64 ALU/compare runtime fallbacks.
// local
func xaAirRtW1dHelperPart04() any {
	return xaAirRtW1dU64BuildLoop(
		[]any{
			[]any{
				alSym("routine"),
				"rt_b_u64",
				alSym("un"),
				"rt_w1d_u64_to_val",
				[]any{alSym("call"), "rt_w1d_val_to_low_u64", alSym("x")},
			},
			[]any{
				alSym("routine"),
				"rt_b_u64_to_i64",
				alSym("un"),
				"rt_w1d_i64_to_val",
				[]any{alSym("call"), "rt_w1d_val_to_low_u64", alSym("x")},
			},
			[]any{
				alSym("routine"),
				"rt_b_u64_not",
				alSym("un"),
				"rt_w1d_u64_to_val",
				[]any{alSym("xor"), []any{alSym("call"), "rt_w1d_val_to_low_u64", alSym("x")}, -1},
			},
			[]any{
				alSym("routine"),
				"rt_b_u64_bswap",
				alSym("un"),
				"rt_w1d_u64_to_val",
				[]any{alSym("bswap64"), []any{alSym("call"), "rt_w1d_val_to_low_u64", alSym("x")}},
			},
			[]any{alSym("routine"), "rt_b_u64_add", alSym("bin"), alSym("+")},
			[]any{alSym("routine"), "rt_b_u64_sub", alSym("bin"), alSym("-")},
			[]any{alSym("routine"), "rt_b_u64_mul", alSym("bin"), alSym("*")},
			[]any{alSym("routine"), "rt_b_u64_mulhi", alSym("bin"), alSym("umulh")},
			[]any{alSym("routine"), "rt_b_u64_div", alSym("div"), alSym("udiv")},
			[]any{alSym("routine"), "rt_b_u64_rem", alSym("div"), alSym("urem")},
			[]any{
				alSym("routine"),
				"rt_b_u64_add_carry",
				alSym("flag"),
				[]any{alSym("u<"), []any{alSym("+"), alSym("ua"), alSym("ub")}, alSym("ua")},
			},
			[]any{
				alSym("routine"),
				"rt_b_u64_sub_borrow",
				alSym("flag"),
				[]any{alSym("u<"), alSym("ua"), alSym("ub")},
			},
			[]any{alSym("routine"), "rt_b_u64_and", alSym("bin"), alSym("and")},
			[]any{alSym("routine"), "rt_b_u64_or", alSym("bin"), alSym("or")},
			[]any{alSym("routine"), "rt_b_u64_xor", alSym("bin"), alSym("xor")},
			[]any{alSym("routine"), "rt_b_u64_shl", alSym("bin"), alSym("shl")},
			[]any{alSym("routine"), "rt_b_u64_shr", alSym("bin"), alSym("shr")},
			[]any{alSym("routine"), "rt_b_u64_sar", alSym("bin"), alSym("sar")},
			[]any{alSym("routine"), "rt_b_u64_rotl", alSym("rot"), alSym("shl"), alSym("shr")},
			[]any{alSym("routine"), "rt_b_u64_rotr", alSym("rot"), alSym("shr"), alSym("shl")},
			[]any{alSym("routine"), "rt_b_u64_eq", alSym("cmp"), alSym("==")},
			[]any{alSym("routine"), "rt_b_u64_lt", alSym("cmp"), alSym("u<")},
			[]any{alSym("routine"), "rt_b_u64_le", alSym("cmp"), alSym("u<=")},
			[]any{alSym("routine"), "rt_b_u64_gt", alSym("cmp"), alSym("u>")},
			[]any{alSym("routine"), "rt_b_u64_ge", alSym("cmp"), alSym("u>=")},
		},
		nil,
	)
}

// Returns Wave 1 Data error traps, sandbox-tick/nursery checks, bounds validation,
// and numeric/BigInt/f64/f32 value conversion helper routines.
func xaAirRtW1dHelperRoutines() any {
	return xaAirRtW1dConcat(
		[]any{
			xaAirRtW1dHelperPart01(),
			xaAirRtW1dHelperPart02(),
			xaAirRtW1dHelperPart03(),
			xaAirRtW1dHelperPart04(),
		},
	)
}

// Builds an x86-64 elementwise kernel d[i] = x[i] OP y[i] (or x[i] OP s, s broadcast from the expression `bcast` over
// the f64 param sc) over n lanes: four W-byte vector steps per iteration, single vector steps, then scalar lanes via
// `tail`. W = 32 (AVX/AVX2, ending in vzeroupper) or 16 (SSE2); when `ret-res` is true, carries and returns `res` for
// frameless tail-call dispatch. The 16-byte body is also the AArch64 arm (NEON).
func xaAirRtW1dX64EwRoutine(rname any, vop any, vt any, w any, shGrp any, shVec any, msk any, esz any, bcast any, tail any, retRes any) any {
	step := func() any {
		if alTruthy(bcast) {
			return xaAirRtTmplS2(
				[]any{
					alSym("vstore"),
					alSym("$x0"),
					alSym("d"),
					alSym("off"),
					[]any{alSym("$x1"), []any{alSym("vload"), alSym("$x0"), alSym("x"), alSym("off")}, alSym("vs")},
				},
				[]any{alSym("$x0"), alSym("$x1")},
				vt,
				vop,
			)
		} else {
			return xaAirRtTmplS2(
				[]any{
					alSym("vstore"),
					alSym("$x0"),
					alSym("d"),
					alSym("off"),
					[]any{
						alSym("$x1"),
						[]any{alSym("vload"), alSym("$x0"), alSym("x"), alSym("off")},
						[]any{alSym("vload"), alSym("$x0"), alSym("y"), alSym("off")},
					},
				},
				[]any{alSym("$x0"), alSym("$x1")},
				vt,
				vop,
			)
		}
	}()
	s0 := xaAirRtW1dX64SubstOff(step, 0)
	s1 := xaAirRtW1dX64SubstOff(step, w)
	s2 := xaAirRtW1dX64SubstOff(step, (2 * w))
	s3 := xaAirRtW1dX64SubstOff(step, (3 * w))
	adv4 := func() any {
		if alTruthy(bcast) {
			return []any{
				[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), alSym("grp")}},
				[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), alSym("grp")}},
			}
		} else {
			return []any{
				[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), alSym("grp")}},
				[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), alSym("grp")}},
				[]any{alSym("set!"), alSym("y"), []any{alSym("ptr+"), alSym("y"), alSym("grp")}},
			}
		}
	}()
	adv1 := func() any {
		if alTruthy(bcast) {
			return []any{
				[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), alSym("vw")}},
				[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), alSym("vw")}},
			}
		} else {
			return []any{
				[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), alSym("vw")}},
				[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), alSym("vw")}},
				[]any{alSym("set!"), alSym("y"), []any{alSym("ptr+"), alSym("y"), alSym("vw")}},
			}
		}
	}()
	adve := func() any {
		if alTruthy(bcast) {
			return xaAirRtTmplS1(
				[]any{
					[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), alSym("$x0")}},
					[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), alSym("$x0")}},
				},
				alSym("$x0"),
				esz,
			)
		} else {
			return xaAirRtTmplS1(
				[]any{
					[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), alSym("$x0")}},
					[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), alSym("$x0")}},
					[]any{alSym("set!"), alSym("y"), []any{alSym("ptr+"), alSym("y"), alSym("$x0")}},
				},
				alSym("$x0"),
				esz,
			)
		}
	}()
	grpLoop := xaAirRtTmplSubst(
		[]any{
			alSym("while"),
			[]any{alSym(">"), alSym("k"), 0},
			alSym("$x0"),
			alSym("$x1"),
			alSym("$x2"),
			alSym("$x3"),
			[]any{alSym("$@"), alSym("$x4")},
			[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
		},
		[]any{alSym("$x0"), alSym("$x1"), alSym("$x2"), alSym("$x3"), alSym("$x4")},
		[]any{s0, s1, s2, s3, xaAirRtW1dX64SubstSymList(adv4, alSym("grp"), (4 * w))},
	)
	vecLoop := xaAirRtTmplS2(
		[]any{
			alSym("while"),
			[]any{alSym(">"), alSym("k"), 0},
			alSym("$x0"),
			[]any{alSym("$@"), alSym("$x1")},
			[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
		},
		[]any{alSym("$x0"), alSym("$x1")},
		s0,
		xaAirRtW1dX64SubstSymList(adv1, alSym("vw"), w),
	)
	tailLoop := xaAirRtTmplS2(
		[]any{
			alSym("while"),
			[]any{alSym(">"), alSym("k"), 0},
			alSym("$x0"),
			[]any{alSym("$@"), alSym("$x1")},
			[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
		},
		[]any{alSym("$x0"), alSym("$x1")},
		tail,
		adve,
	)
	vsBind := func() any {
		if alTruthy(bcast) {
			return xaAirRtTmplS2(
				[]any{[]any{alSym("vs"), alSym("$x0"), []any{alSym("vbcast"), alSym("$x0"), alSym("$x1")}}},
				[]any{alSym("$x0"), alSym("$x1")},
				vt,
				bcast,
			)
		} else {
			return nil
		}
	}()
	retForm := func() any { if alTruthy(retRes) { return []any{alSym("ret"), alSym("res")} }; return []any{alSym("ret")} }()
	rets := func() any { if alTruthy(retRes) { return []any{alSym("val")} }; return nil }()
	body := xaAirRtTmplSubst(
		[]any{
			[]any{alSym("set!"), alSym("k"), []any{alSym("shr"), alSym("n"), alSym("$x0")}},
			alSym("$x1"),
			[]any{
				alSym("set!"),
				alSym("k"),
				[]any{alSym("and"), []any{alSym("shr"), alSym("n"), alSym("$x2")}, 3},
			},
			alSym("$x3"),
			[]any{alSym("$@"), alSym("$x4")},
			[]any{alSym("set!"), alSym("k"), []any{alSym("and"), alSym("n"), alSym("$x5")}},
			alSym("$x6"),
			alSym("$x7"),
		},
		[]any{
			alSym("$x0"),
			alSym("$x1"),
			alSym("$x2"),
			alSym("$x3"),
			alSym("$x4"),
			alSym("$x5"),
			alSym("$x6"),
			alSym("$x7"),
		},
		[]any{
			shGrp,
			grpLoop,
			shVec,
			vecLoop,
			func() any { if (w == 32) { return []any{[]any{alSym("vzeroupper")}} }; return nil }(),
			msk,
			tailLoop,
			retForm,
		},
	)
	baseParams := func() any {
		if alTruthy(bcast) {
			return []any{
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("xp"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("sc"), alSym("f64")},
			}
		} else {
			return []any{
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("xp"), alSym("i64")},
				[]any{alSym("yp"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			}
		}
	}()
	params := func() any { if alTruthy(retRes) { return append(baseParams, []any{[]any{alSym("res"), alSym("val")}}) }; return baseParams }()
	binds := xaAirRtTmplS2(
		[]any{
			[]any{alSym("d"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dp")}},
			[]any{alSym("x"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("xp")}},
			[]any{alSym("$@"), alSym("$x0")},
			[]any{alSym("k"), alSym("i64"), 0},
			[]any{alSym("$@"), alSym("$x1")},
		},
		[]any{alSym("$x0"), alSym("$x1")},
		func() any { if alTruthy(bcast) { return nil }; return []any{[]any{alSym("y"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("yp")}}} }(),
		vsBind,
	)
	return xaAirRtTmplS4(
		[]any{
			alSym("routine"),
			alSym("$x0"),
			alSym("$x1"),
			alSym("->"),
			alSym("$x2"),
			[]any{alSym("attrs"), alSym("noguard")},
			alCons(alSym("impl"), alSym("$x3")),
		},
		[]any{alSym("$x0"), alSym("$x1"), alSym("$x2"), alSym("$x3")},
		rname,
		params,
		rets,
		xaAirRtTmplS2(
			alCons([]any{alSym("x86-64"), alCons(alSym("let"), alSym("$x0"))}, alSym("$x1")),
			[]any{alSym("$x0"), alSym("$x1")},
			alCons(binds, body),
			func() any {
				if (w == 16) {
					return xaAirRtTmplS2(
						[]any{
							[]any{alSym("aarch64"), alCons(alSym("let"), alSym("$x0"))},
							[]any{alSym("portable"), alSym("$x1")},
						},
						[]any{alSym("$x0"), alSym("$x1")},
						alCons(binds, body),
						retForm,
					)
				} else {
					return []any{[]any{alSym("portable"), retForm}}
				}
			}(),
		),
	)
}

// Replaces the OFF placeholder of a vector step template with a byte offset.
func xaAirRtW1dX64SubstOff(step any, off any) any {
	return xaAirRtW1dX64SubstSym(step, alSym("off"), off)
}

// Replaces symbol `from` with `to` throughout a nested statement template (explicit-stack tree walk).
func xaAirRtW1dX64SubstSym(form any, from any, to_2 any) any {
	return alHead(xaAirRtW1dX64SubstSymList([]any{form}, from, to_2))
}

// Replaces symbol `from` with `to` in every form of a list of templates, rebuilding nested lists iteratively.
func xaAirRtW1dX64SubstSymList(forms any, from any, to_2 any) any {
	return xaAirRtW1dX64SubstWalk([]any{alCons(forms, nil)}, from, to_2)
}

// Explicit-stack tree rebuild for `xa-air-rt-w1d-x64-subst-sym-list`: each frame is (pending . done-reversed).
func xaAirRtW1dX64SubstWalk(stk any, from any, to_2 any) any {
	fr := alHead(stk)
	pending := alHead(fr)
	done := alTail(fr)
	if (pending == nil) {
		built := reverse(done)
		if (alTail(stk) == nil) {
			return built
		} else {
			up := alHead(alTail(stk))
			return xaAirRtW1dX64SubstWalk(
				alCons(alCons(alHead(up), alCons(built, alTail(up))), alTail(alTail(stk))),
				from,
				to_2,
			)
		}
	} else if pairp(alHead(pending)) {
		return xaAirRtW1dX64SubstWalk(
			alCons(alCons(alHead(pending), nil), alCons(alCons(alTail(pending), done), alTail(stk))),
			from,
			to_2,
		)
	} else {
		x := alHead(pending)
		return xaAirRtW1dX64SubstWalk(
			alCons(alCons(alTail(pending), alCons(func() any { if alEq(x, from) { return to_2 }; return x }(), done)), alTail(stk)),
			from,
			to_2,
		)
	}
}

// Returns the generated x86-64 elementwise kernels (AVX2 and SSE2 variants) behind the f64/f32/i32 vector add/mul/
// scale lane routines.
func xaAirRtW1dX64EwRoutines() any {
	return []any{
		xaAirRtW1dX64EwRoutine(
			"rt_w1x_f64_add_avx",
			alSym("vadd"),
			[]any{alSym("vec"), alSym("f64"), 4},
			32,
			4,
			2,
			3,
			8,
			nil,
			[]any{
				alSym("store"),
				alSym("f64"),
				alSym("d"),
				0,
				[]any{
					alSym("fadd"),
					[]any{alSym("load"), alSym("f64"), alSym("x"), 0},
					[]any{alSym("load"), alSym("f64"), alSym("y"), 0},
				},
			},
			true,
		),
		xaAirRtW1dX64EwRoutine(
			"rt_w1x_f64_add_sse",
			alSym("vadd"),
			[]any{alSym("vec"), alSym("f64"), 2},
			16,
			3,
			1,
			1,
			8,
			nil,
			[]any{
				alSym("store"),
				alSym("f64"),
				alSym("d"),
				0,
				[]any{
					alSym("fadd"),
					[]any{alSym("load"), alSym("f64"), alSym("x"), 0},
					[]any{alSym("load"), alSym("f64"), alSym("y"), 0},
				},
			},
			true,
		),
		xaAirRtW1dX64EwRoutine(
			"rt_w1x_f64_mul_avx",
			alSym("vmul"),
			[]any{alSym("vec"), alSym("f64"), 4},
			32,
			4,
			2,
			3,
			8,
			nil,
			[]any{
				alSym("store"),
				alSym("f64"),
				alSym("d"),
				0,
				[]any{
					alSym("fmul"),
					[]any{alSym("load"), alSym("f64"), alSym("x"), 0},
					[]any{alSym("load"), alSym("f64"), alSym("y"), 0},
				},
			},
			true,
		),
		xaAirRtW1dX64EwRoutine(
			"rt_w1x_f64_mul_sse",
			alSym("vmul"),
			[]any{alSym("vec"), alSym("f64"), 2},
			16,
			3,
			1,
			1,
			8,
			nil,
			[]any{
				alSym("store"),
				alSym("f64"),
				alSym("d"),
				0,
				[]any{
					alSym("fmul"),
					[]any{alSym("load"), alSym("f64"), alSym("x"), 0},
					[]any{alSym("load"), alSym("f64"), alSym("y"), 0},
				},
			},
			true,
		),
		xaAirRtW1dX64EwRoutine(
			"rt_w1x_f64_scale_avx",
			alSym("vmul"),
			[]any{alSym("vec"), alSym("f64"), 4},
			32,
			4,
			2,
			3,
			8,
			alSym("sc"),
			[]any{
				alSym("store"),
				alSym("f64"),
				alSym("d"),
				0,
				[]any{alSym("fmul"), []any{alSym("load"), alSym("f64"), alSym("x"), 0}, alSym("sc")},
			},
			nil,
		),
		xaAirRtW1dX64EwRoutine(
			"rt_w1x_f64_scale_sse",
			alSym("vmul"),
			[]any{alSym("vec"), alSym("f64"), 2},
			16,
			3,
			1,
			1,
			8,
			alSym("sc"),
			[]any{
				alSym("store"),
				alSym("f64"),
				alSym("d"),
				0,
				[]any{alSym("fmul"), []any{alSym("load"), alSym("f64"), alSym("x"), 0}, alSym("sc")},
			},
			nil,
		),
		xaAirRtW1dX64EwRoutine(
			"rt_w1x_f32_add_avx",
			alSym("vadd"),
			[]any{alSym("vec"), alSym("f32"), 8},
			32,
			5,
			3,
			7,
			4,
			nil,
			[]any{
				alSym("store"),
				alSym("f32"),
				alSym("d"),
				0,
				[]any{
					alSym("f32-add"),
					[]any{alSym("load"), alSym("f32"), alSym("x"), 0},
					[]any{alSym("load"), alSym("f32"), alSym("y"), 0},
				},
			},
			true,
		),
		xaAirRtW1dX64EwRoutine(
			"rt_w1x_f32_add_sse",
			alSym("vadd"),
			[]any{alSym("vec"), alSym("f32"), 4},
			16,
			4,
			2,
			3,
			4,
			nil,
			[]any{
				alSym("store"),
				alSym("f32"),
				alSym("d"),
				0,
				[]any{
					alSym("f32-add"),
					[]any{alSym("load"), alSym("f32"), alSym("x"), 0},
					[]any{alSym("load"), alSym("f32"), alSym("y"), 0},
				},
			},
			true,
		),
		xaAirRtW1dX64EwRoutine(
			"rt_w1x_f32_scale_avx",
			alSym("vmul"),
			[]any{alSym("vec"), alSym("f32"), 8},
			32,
			5,
			3,
			7,
			4,
			[]any{alSym("f64->f32"), alSym("sc")},
			[]any{
				alSym("store"),
				alSym("f32"),
				alSym("d"),
				0,
				[]any{
					alSym("f32-mul"),
					[]any{alSym("load"), alSym("f32"), alSym("x"), 0},
					[]any{alSym("f64->f32"), alSym("sc")},
				},
			},
			true,
		),
		xaAirRtW1dX64EwRoutine(
			"rt_w1x_f32_scale_sse",
			alSym("vmul"),
			[]any{alSym("vec"), alSym("f32"), 4},
			16,
			4,
			2,
			3,
			4,
			[]any{alSym("f64->f32"), alSym("sc")},
			[]any{
				alSym("store"),
				alSym("f32"),
				alSym("d"),
				0,
				[]any{
					alSym("f32-mul"),
					[]any{alSym("load"), alSym("f32"), alSym("x"), 0},
					[]any{alSym("f64->f32"), alSym("sc")},
				},
			},
			true,
		),
		xaAirRtW1dX64EwRoutine(
			"rt_w1x_i32_add_avx",
			alSym("vadd"),
			[]any{alSym("vec"), alSym("i32"), 8},
			32,
			5,
			3,
			7,
			4,
			nil,
			[]any{
				alSym("store"),
				alSym("i32"),
				alSym("d"),
				0,
				[]any{
					alSym("trunc"),
					alSym("i32"),
					[]any{
						alSym("+"),
						[]any{alSym("sext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("x"), 0}},
						[]any{alSym("sext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("y"), 0}},
					},
				},
			},
			true,
		),
		xaAirRtW1dX64EwRoutine(
			"rt_w1x_i32_add_sse",
			alSym("vadd"),
			[]any{alSym("vec"), alSym("i32"), 4},
			16,
			4,
			2,
			3,
			4,
			nil,
			[]any{
				alSym("store"),
				alSym("i32"),
				alSym("d"),
				0,
				[]any{
					alSym("trunc"),
					alSym("i32"),
					[]any{
						alSym("+"),
						[]any{alSym("sext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("x"), 0}},
						[]any{alSym("sext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("y"), 0}},
					},
				},
			},
			true,
		),
	}
}

// Names of the 16-byte SSE2 kernels whose x86-64 body is also their AArch64 (NEON) arm, unchanged.
func xaAirRtW1dA64Shared() any {
	return []any{
		"rt_w1x_f64_sum_sse",
		"rt_w1x_f64_dot_sse",
		"rt_w1x_f64_axpy_sse",
		"rt_w1x_f64_mul_add1_sse",
	}
}

// Gives each routine form named in `names` an aarch64 `impl` arm equal to its x86-64 arm; others pass through. Raises
// unless every name matched exactly one routine, so a rename cannot leave a kernel on its portable stub.
func xaAirRtW1dShareX64Arms(names any, forms any, acc any) any {
	if (forms == nil) {
		if alTruthy(xaAirRtW1dAllOnceP(names, acc)) {
			return reverse(acc)
		} else {
			panic("xa-air-rt-w1d: a shared x86-64 kernel name matches no routine or several")
		}
	} else {
		f := alHead(forms)
		return xaAirRtW1dShareX64Arms(
			names,
			alTail(forms),
			alCons(func() any { if alTruthy(xaAirDualStrMemP(nth(1, f), names)) { return xaAirRtW1dAddA64Arm(f) }; return f }(), acc),
		)
	}
}

// Number of routine forms in `forms` named `name`.
func xaAirRtW1dNameCount(forms any, name any, n any) any {
	if (forms == nil) {
		return n
	} else {
		return xaAirRtW1dNameCount(
			alTail(forms),
			name,
			func() any { if alEqual(nth(1, alHead(forms)), name) { return alWrap((n + 1)) }; return n }(),
		)
	}
}

// Whether every name in `names` names exactly one routine form in `forms`.
func xaAirRtW1dAllOnceP(names any, forms any) any {
	if (names == nil) {
		return true
	} else if (!(xaAirRtW1dNameCount(forms, alHead(names), 0) == 1)) {
		return nil
	} else {
		return xaAirRtW1dAllOnceP(alTail(names), forms)
	}
}

// Whether an `impl` arm list already has an arm for target symbol `tgt`.
func xaAirRtW1dHasArmP(arms any, tgt any) any {
	if (arms == nil) {
		return nil
	} else if (pairp(alHead(arms)) && alEq(alHead(alHead(arms)), tgt)) {
		return true
	} else {
		return xaAirRtW1dHasArmP(alTail(arms), tgt)
	}
}

// Inserts `(aarch64 . S)` right after the `(x86-64 . S)` arm of a `(routine name params -> rets (attrs ...) (impl ...))`
// form, raising if the form does not have that shape or already has an aarch64 arm.
func xaAirRtW1dAddA64Arm(f any) any {
	impl := nth(6, f)
	x86 := func() any { if (pairp(impl) && alEq(alHead(impl), alSym("impl"))) { return nth(1, impl) }; return nil }()
	if (!(pairp(x86) &&
		alEq(alHead(x86), alSym("x86-64")) &&
		(xaListLen(f) == 7) &&
		(!(alTruthy(xaAirRtW1dHasArmP(alTail(impl), alSym("aarch64"))))))) {
		panic(alCat("xa-air-rt-w1d: cannot share the x86-64 arm of ", alStr(nth(1, f))))
	} else {
		return []any{
			nth(0, f),
			nth(1, f),
			nth(2, f),
			nth(3, f),
			nth(4, f),
			nth(5, f),
			alCons(alSym("impl"), alCons(x86, alCons(alCons(alSym("aarch64"), alTail(x86)), alTail(alTail(impl))))),
		}
	}
}

// Builds one loaded/widened f64 vector operand for AVX2 (w=4) or NEON (w=2) reduction kernels.
// local
func xaAirRtW1dSimdRedLoad(p any, off any, f32P any, w any) any {
	if alTruthy(f32P) {
		return xaAirRtTmplS3(
			[]any{
				alSym("vwiden"),
				[]any{alSym("vec"), alSym("f64"), alSym("$x0")},
				[]any{
					alSym("vload"),
					[]any{alSym("vec"), alSym("f32"), alSym("$x0")},
					alSym("$x1"),
					alSym("$x2"),
				},
			},
			[]any{alSym("$x0"), alSym("$x1"), alSym("$x2")},
			w,
			p,
			off,
		)
	} else {
		return xaAirRtTmplS3(
			[]any{
				alSym("vload"),
				[]any{alSym("vec"), alSym("f64"), alSym("$x0")},
				alSym("$x1"),
				alSym("$x2"),
			},
			[]any{alSym("$x0"), alSym("$x1"), alSym("$x2")},
			w,
			p,
			off,
		)
	}
}

// Emits one reduction step `(set! acc ...)` per accumulator in `accs`, advancing byte offset by `stride`.
// local
func xaAirRtW1dSimdRedSteps(accs any, off any, stride any, dotP any, f32P any, w any, r any) any {
	if (accs == nil) {
		return reverse(r)
	} else {
		a := alHead(accs)
		rhs := func() any {
			if alTruthy(dotP) {
				return []any{
					alSym("vfma"),
					xaAirRtW1dSimdRedLoad(alSym("ca"), off, f32P, w),
					xaAirRtW1dSimdRedLoad(alSym("cb"), off, f32P, w),
					a,
				}
			} else {
				return []any{alSym("vadd"), a, xaAirRtW1dSimdRedLoad(alSym("cur"), off, f32P, w)}
			}
		}()
		return xaAirRtW1dSimdRedSteps(
			alTail(accs),
			alWrap((off + stride)),
			stride,
			dotP,
			f32P,
			w,
			xaAirRtTmplS3(
				alCons([]any{alSym("set!"), alSym("$x0"), alSym("$x1")}, alSym("$x2")),
				[]any{alSym("$x0"), alSym("$x1"), alSym("$x2")},
				a,
				rhs,
				r,
			),
		)
	}
}

// Emits pointer-advance statement(s) for 1-pointer (sum) or 2-pointer (dot) reduction loops.
// local
func xaAirRtW1dSimdRedAdv(dotP any, delta any) any {
	if alTruthy(dotP) {
		return xaAirRtTmplS1(
			[]any{
				[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), alSym("$x0")}},
				[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), alSym("$x0")}},
			},
			alSym("$x0"),
			delta,
		)
	} else {
		return xaAirRtTmplS1(
			[]any{[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), alSym("$x0")}}},
			alSym("$x0"),
			delta,
		)
	}
}

// Emits `(acc (vec f64 w) (vzero (vec f64 w)))` bindings for every accumulator name in `names`.
// local
func xaAirRtW1dSimdVzeroBinds(names any, w any, r any) any {
	if (names == nil) {
		return reverse(r)
	} else {
		vt := []any{alSym("vec"), alSym("f64"), w}
		return xaAirRtW1dSimdVzeroBinds(
			alTail(names),
			w,
			xaAirRtTmplS3(
				alCons([]any{alSym("$x0"), alSym("$x1"), []any{alSym("vzero"), alSym("$x1")}}, alSym("$x2")),
				[]any{alSym("$x0"), alSym("$x1"), alSym("$x2")},
				alHead(names),
				vt,
				r,
			),
		)
	}
}

// Builds the horizontal-reduction and scalar tail for f64 (16B step + pair sum + 1 scalar) or f32 (hsum + scalar loop).
// local
func xaAirRtW1dSimdRedTail(dotP any, f32P any, x86P any) any {
	if alTruthy(f32P) {
		hsum := func() any {
			if alTruthy(x86P) {
				return []any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("hi"),
							[]any{alSym("vec"), alSym("f64"), 2},
							[]any{alSym("vget"), []any{alSym("vec"), alSym("f64"), 2}, alSym("y0"), 1},
						},
						[]any{
							alSym("lo"),
							[]any{alSym("vec"), alSym("f64"), 2},
							[]any{alSym("vget"), []any{alSym("vec"), alSym("f64"), 2}, alSym("y0"), 0},
						},
					},
					[]any{alSym("vzeroupper")},
					[]any{
						alSym("set!"),
						alSym("acc"),
						[]any{
							alSym("fadd"),
							[]any{
								alSym("fadd"),
								[]any{
									alSym("fadd"),
									[]any{alSym("fadd"), alSym("acc"), []any{alSym("vget"), alSym("f64"), alSym("lo"), 0}},
									[]any{alSym("vget"), alSym("f64"), alSym("lo"), 1},
								},
								[]any{alSym("vget"), alSym("f64"), alSym("hi"), 0},
							},
							[]any{alSym("vget"), alSym("f64"), alSym("hi"), 1},
						},
					},
				}
			} else {
				return []any{
					alSym("set!"),
					alSym("acc"),
					[]any{
						alSym("fadd"),
						[]any{
							alSym("fadd"),
							[]any{
								alSym("fadd"),
								[]any{alSym("fadd"), alSym("acc"), []any{alSym("vget"), alSym("f64"), alSym("a0"), 0}},
								[]any{alSym("vget"), alSym("f64"), alSym("a0"), 1},
							},
							[]any{alSym("vget"), alSym("f64"), alSym("b0"), 0},
						},
						[]any{alSym("vget"), alSym("f64"), alSym("b0"), 1},
					},
				}
			}
		}()
		scStep := func() any {
			if alTruthy(dotP) {
				return []any{
					alSym("set!"),
					alSym("acc"),
					[]any{
						alSym("fadd"),
						alSym("acc"),
						[]any{
							alSym("fmul"),
							[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("ca"), 0}},
							[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("cb"), 0}},
						},
					},
				}
			} else {
				return []any{
					alSym("set!"),
					alSym("acc"),
					[]any{
						alSym("fadd"),
						alSym("acc"),
						[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("cur"), 0}},
					},
				}
			}
		}()
		return xaAirRtTmplS3(
			[]any{
				alSym("$x0"),
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("k"), alSym("m")},
					alSym("$x1"),
					[]any{alSym("$@"), alSym("$x2")},
					[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
				},
				[]any{alSym("ret"), alSym("acc")},
			},
			[]any{alSym("$x0"), alSym("$x1"), alSym("$x2")},
			hsum,
			scStep,
			xaAirRtW1dSimdRedAdv(dotP, 4),
		)
	} else {
		v2Step := func() any {
			if alTruthy(dotP) {
				return []any{
					alSym("set!"),
					alSym("x"),
					[]any{
						alSym("vadd"),
						alSym("x"),
						[]any{
							alSym("vmul"),
							[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 0},
							[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 0},
						},
					},
				}
			} else {
				return []any{
					alSym("set!"),
					alSym("x"),
					[]any{
						alSym("vadd"),
						alSym("x"),
						[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cur"), 0},
					},
				}
			}
		}()
		scStep := func() any {
			if alTruthy(dotP) {
				return []any{
					alSym("if"),
					[]any{alSym("<"), alSym("k"), alSym("m")},
					[]any{
						alSym("set!"),
						alSym("res"),
						[]any{
							alSym("fadd"),
							alSym("res"),
							[]any{
								alSym("fmul"),
								[]any{alSym("load"), alSym("f64"), alSym("ca"), 0},
								[]any{alSym("load"), alSym("f64"), alSym("cb"), 0},
							},
						},
					},
				}
			} else {
				return []any{
					alSym("if"),
					[]any{alSym("<"), alSym("k"), alSym("m")},
					[]any{
						alSym("set!"),
						alSym("res"),
						[]any{alSym("fadd"), alSym("res"), []any{alSym("load"), alSym("f64"), alSym("cur"), 0}},
					},
				}
			}
		}()
		xLet := xaAirRtTmplS4(
			[]any{
				alSym("let"),
				[]any{[]any{alSym("x"), []any{alSym("vec"), alSym("f64"), 2}, alSym("$x0")}},
				[]any{
					alSym("if"),
					[]any{alSym("<="), []any{alSym("+"), alSym("k"), 2}, alSym("m")},
					[]any{
						alSym("progn"),
						alSym("$x1"),
						[]any{alSym("$@"), alSym("$x2")},
						[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 2}},
					},
				},
				[]any{
					alSym("set!"),
					alSym("res"),
					[]any{
						alSym("fadd"),
						[]any{alSym("vget"), alSym("f64"), alSym("x"), 0},
						[]any{alSym("vget"), alSym("f64"), alSym("x"), 1},
					},
				},
				alSym("$x3"),
			},
			[]any{alSym("$x0"), alSym("$x1"), alSym("$x2"), alSym("$x3")},
			func() any { if alTruthy(x86P) { return []any{alSym("vadd"), alSym("lo"), alSym("hi")} }; return []any{alSym("vadd"), alSym("a0"), alSym("b0")} }(),
			v2Step,
			xaAirRtW1dSimdRedAdv(dotP, 16),
			scStep,
		)
		return []any{
			func() any {
				if alTruthy(x86P) {
					return []any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("hi"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vget"), []any{alSym("vec"), alSym("f64"), 2}, alSym("y0"), 1},
							},
							[]any{
								alSym("lo"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vget"), []any{alSym("vec"), alSym("f64"), 2}, alSym("y0"), 0},
							},
						},
						[]any{alSym("vzeroupper")},
						xLet,
					}
				} else {
					return xLet
				}
			}(),
			[]any{alSym("ret"), alSym("res")},
		}
	}
}

// Parameterized builder for all four AVX2+FMA / NEON 4-accumulator reduction kernels
// (`rt_w1x_f64_sum_avx`, `rt_w1x_f64_dot_avx`, `rt_w1x_f32_sum_avx`, `rt_w1x_f32_dot_avx`).
// local
func xaAirRtW1dSimdRedAvx(rname any, dotP any, f32P any) any {
	pt := func() any { if alTruthy(f32P) { return alSym("i64") }; return alSym("ptr") }()
	params := func() any {
		if alTruthy(dotP) {
			return xaAirRtTmplS1(
				[]any{
					[]any{alSym("pa"), alSym("$x0")},
					[]any{alSym("pb"), alSym("$x0")},
					[]any{alSym("m"), alSym("i64")},
				},
				alSym("$x0"),
				pt,
			)
		} else {
			return xaAirRtTmplS1(
				[]any{[]any{alSym("p"), alSym("$x0")}, []any{alSym("m"), alSym("i64")}},
				alSym("$x0"),
				pt,
			)
		}
	}()
	pBinds := func() any {
		if alTruthy(dotP) {
			if alTruthy(f32P) {
				return []any{
					[]any{alSym("ca"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pa")}},
					[]any{alSym("cb"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pb")}},
				}
			} else {
				return []any{
					[]any{alSym("ca"), alSym("ptr"), alSym("pa")},
					[]any{alSym("cb"), alSym("ptr"), alSym("pb")},
				}
			}
		} else if alTruthy(f32P) {
			return []any{[]any{alSym("cur"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}}}
		} else {
			return []any{[]any{alSym("cur"), alSym("ptr"), alSym("p")}}
		}
	}()
	rBind := []any{func() any { if alTruthy(f32P) { return []any{alSym("acc"), alSym("f64"), []any{alSym("f"), 0.0}} }; return []any{alSym("res"), alSym("f64"), []any{alSym("f"), 0.0}} }()}
	st86 := func() any { if alTruthy(f32P) { return 16 }; return 32 }()
	sta64 := func() any { if alTruthy(f32P) { return 8 }; return 16 }()
	x86Binds := xaAirRtTmplS3(
		[]any{
			[]any{alSym("$@"), alSym("$x0")},
			[]any{alSym("$@"), alSym("$x1")},
			[]any{alSym("k"), alSym("i64"), 0},
			[]any{alSym("lim16"), alSym("i64"), []any{alSym("and"), alSym("m"), -16}},
			[]any{alSym("lim32"), alSym("i64"), []any{alSym("and"), alSym("m"), -32}},
			[]any{alSym("$@"), alSym("$x2")},
		},
		[]any{alSym("$x0"), alSym("$x1"), alSym("$x2")},
		xaAirRtW1dSimdVzeroBinds([]any{alSym("y0"), alSym("y1"), alSym("y2"), alSym("y3")}, 4, nil),
		pBinds,
		rBind,
	)
	x86Body := xaAirRtTmplSubst(
		[]any{
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("k"), alSym("lim32")},
				[]any{alSym("$@"), alSym("$x0")},
				[]any{alSym("$@"), alSym("$x1")},
				[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 32}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("<"), alSym("k"), alSym("lim16")},
				[]any{
					alSym("progn"),
					[]any{alSym("$@"), alSym("$x2")},
					[]any{alSym("$@"), alSym("$x3")},
					[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 16}},
				},
			},
			[]any{alSym("set!"), alSym("y0"), []any{alSym("vadd"), alSym("y0"), alSym("y1")}},
			[]any{alSym("set!"), alSym("y2"), []any{alSym("vadd"), alSym("y2"), alSym("y3")}},
			[]any{alSym("set!"), alSym("y0"), []any{alSym("vadd"), alSym("y0"), alSym("y2")}},
			[]any{
				alSym("while"),
				[]any{alSym("<="), []any{alSym("+"), alSym("k"), 4}, alSym("m")},
				[]any{alSym("$@"), alSym("$x4")},
				[]any{alSym("$@"), alSym("$x5")},
				[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 4}},
			},
			[]any{alSym("$@"), alSym("$x6")},
		},
		[]any{
			alSym("$x0"),
			alSym("$x1"),
			alSym("$x2"),
			alSym("$x3"),
			alSym("$x4"),
			alSym("$x5"),
			alSym("$x6"),
		},
		[]any{
			xaAirRtW1dSimdRedSteps(
				[]any{
					alSym("y0"),
					alSym("y1"),
					alSym("y2"),
					alSym("y3"),
					alSym("y0"),
					alSym("y1"),
					alSym("y2"),
					alSym("y3"),
				},
				0,
				st86,
				dotP,
				f32P,
				4,
				nil,
			),
			xaAirRtW1dSimdRedAdv(dotP, alWrap((8 * st86))),
			xaAirRtW1dSimdRedSteps(
				[]any{alSym("y0"), alSym("y1"), alSym("y2"), alSym("y3")},
				0,
				st86,
				dotP,
				f32P,
				4,
				nil,
			),
			xaAirRtW1dSimdRedAdv(dotP, alWrap((4 * st86))),
			xaAirRtW1dSimdRedSteps([]any{alSym("y0")}, 0, st86, dotP, f32P, 4, nil),
			xaAirRtW1dSimdRedAdv(dotP, st86),
			xaAirRtW1dSimdRedTail(dotP, f32P, true),
		},
	)
	a64Binds := xaAirRtTmplS3(
		[]any{
			[]any{alSym("$@"), alSym("$x0")},
			[]any{alSym("$@"), alSym("$x1")},
			[]any{alSym("k"), alSym("i64"), 0},
			[]any{alSym("lim16"), alSym("i64"), []any{alSym("and"), alSym("m"), -16}},
			[]any{alSym("$@"), alSym("$x2")},
		},
		[]any{alSym("$x0"), alSym("$x1"), alSym("$x2")},
		xaAirRtW1dSimdVzeroBinds(
			[]any{
				alSym("a0"),
				alSym("b0"),
				alSym("a1"),
				alSym("b1"),
				alSym("a2"),
				alSym("b2"),
				alSym("a3"),
				alSym("b3"),
			},
			2,
			nil,
		),
		pBinds,
		rBind,
	)
	a64Body := xaAirRtTmplSubst(
		[]any{
			[]any{
				alSym("while"),
				[]any{alSym("<"), alSym("k"), alSym("lim16")},
				[]any{alSym("$@"), alSym("$x0")},
				[]any{alSym("$@"), alSym("$x1")},
				[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 16}},
			},
			[]any{alSym("set!"), alSym("a0"), []any{alSym("vadd"), alSym("a0"), alSym("a1")}},
			[]any{alSym("set!"), alSym("b0"), []any{alSym("vadd"), alSym("b0"), alSym("b1")}},
			[]any{alSym("set!"), alSym("a2"), []any{alSym("vadd"), alSym("a2"), alSym("a3")}},
			[]any{alSym("set!"), alSym("b2"), []any{alSym("vadd"), alSym("b2"), alSym("b3")}},
			[]any{alSym("set!"), alSym("a0"), []any{alSym("vadd"), alSym("a0"), alSym("a2")}},
			[]any{alSym("set!"), alSym("b0"), []any{alSym("vadd"), alSym("b0"), alSym("b2")}},
			[]any{
				alSym("while"),
				[]any{alSym("<="), []any{alSym("+"), alSym("k"), 4}, alSym("m")},
				[]any{alSym("$@"), alSym("$x2")},
				[]any{alSym("$@"), alSym("$x3")},
				[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 4}},
			},
			[]any{alSym("$@"), alSym("$x4")},
		},
		[]any{alSym("$x0"), alSym("$x1"), alSym("$x2"), alSym("$x3"), alSym("$x4")},
		[]any{
			xaAirRtW1dSimdRedSteps(
				[]any{
					alSym("a0"),
					alSym("b0"),
					alSym("a1"),
					alSym("b1"),
					alSym("a2"),
					alSym("b2"),
					alSym("a3"),
					alSym("b3"),
				},
				0,
				sta64,
				dotP,
				f32P,
				2,
				nil,
			),
			xaAirRtW1dSimdRedAdv(dotP, alWrap((8 * sta64))),
			xaAirRtW1dSimdRedSteps([]any{alSym("a0"), alSym("b0")}, 0, sta64, dotP, f32P, 2, nil),
			xaAirRtW1dSimdRedAdv(dotP, alWrap((2 * sta64))),
			xaAirRtW1dSimdRedTail(dotP, f32P, nil),
		},
	)
	return xaAirRtTmplS4(
		[]any{
			alSym("routine"),
			alSym("$x0"),
			alSym("$x1"),
			alSym("->"),
			[]any{alSym("f64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{alSym("x86-64"), alCons(alSym("let"), alSym("$x2"))},
				[]any{alSym("aarch64"), alCons(alSym("let"), alSym("$x3"))},
				[]any{alSym("portable"), []any{alSym("ret"), []any{alSym("f"), 0.0}}},
			},
		},
		[]any{alSym("$x0"), alSym("$x1"), alSym("$x2"), alSym("$x3")},
		rname,
		params,
		alCons(x86Binds, x86Body),
		alCons(a64Binds, a64Body),
	)
}

// Emits SSE2 2-lane reduction step(s) for `rt_w1x_f64_sum_sse` and `rt_w1x_f64_dot_sse`.
// local
func xaAirRtW1dSimdSseSteps(accs any, off any, dotP any, r any) any {
	if (accs == nil) {
		return reverse(r)
	} else {
		a := alHead(accs)
		rhs := func() any {
			if alTruthy(dotP) {
				return xaAirRtTmplS2(
					[]any{
						alSym("vadd"),
						alSym("$x0"),
						[]any{
							alSym("vmul"),
							[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), alSym("$x1")},
							[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), alSym("$x1")},
						},
					},
					[]any{alSym("$x0"), alSym("$x1")},
					a,
					off,
				)
			} else {
				return xaAirRtTmplS2(
					[]any{
						alSym("vadd"),
						alSym("$x0"),
						[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cur"), alSym("$x1")},
					},
					[]any{alSym("$x0"), alSym("$x1")},
					a,
					off,
				)
			}
		}()
		return xaAirRtW1dSimdSseSteps(
			alTail(accs),
			alWrap((off + 16)),
			dotP,
			xaAirRtTmplS3(
				alCons([]any{alSym("set!"), alSym("$x0"), alSym("$x1")}, alSym("$x2")),
				[]any{alSym("$x0"), alSym("$x1"), alSym("$x2")},
				a,
				rhs,
				r,
			),
		)
	}
}

// Parameterized builder for SSE2 4-accumulator f64 reduction kernels (`rt_w1x_f64_sum_sse` / `rt_w1x_f64_dot_sse`).
// local
func xaAirRtW1dSimdRedSse(rname any, dotP any) any {
	params := func() any {
		if alTruthy(dotP) {
			return []any{
				[]any{alSym("pa"), alSym("ptr")},
				[]any{alSym("pb"), alSym("ptr")},
				[]any{alSym("m"), alSym("i64")},
			}
		} else {
			return []any{[]any{alSym("p"), alSym("ptr")}, []any{alSym("m"), alSym("i64")}}
		}
	}()
	pBinds := func() any {
		if alTruthy(dotP) {
			return []any{
				[]any{alSym("ca"), alSym("ptr"), alSym("pa")},
				[]any{alSym("cb"), alSym("ptr"), alSym("pb")},
			}
		} else {
			return []any{[]any{alSym("cur"), alSym("ptr"), alSym("p")}}
		}
	}()
	binds := xaAirRtTmplS2(
		[]any{
			[]any{alSym("$@"), alSym("$x0")},
			[]any{alSym("$@"), alSym("$x1")},
			[]any{alSym("k"), alSym("i64"), 0},
			[]any{alSym("lim8"), alSym("i64"), []any{alSym("and"), alSym("m"), -8}},
			[]any{alSym("res"), alSym("f64"), []any{alSym("f"), 0.0}},
		},
		[]any{alSym("$x0"), alSym("$x1")},
		xaAirRtW1dSimdVzeroBinds([]any{alSym("x0"), alSym("x1"), alSym("x2"), alSym("x3")}, 2, nil),
		pBinds,
	)
	scStep := func() any {
		if alTruthy(dotP) {
			return []any{
				alSym("if"),
				[]any{alSym("<"), alSym("k"), alSym("m")},
				[]any{
					alSym("set!"),
					alSym("res"),
					[]any{
						alSym("fadd"),
						alSym("res"),
						[]any{
							alSym("fmul"),
							[]any{alSym("load"), alSym("f64"), alSym("ca"), 0},
							[]any{alSym("load"), alSym("f64"), alSym("cb"), 0},
						},
					},
				},
			}
		} else {
			return []any{
				alSym("if"),
				[]any{alSym("<"), alSym("k"), alSym("m")},
				[]any{
					alSym("set!"),
					alSym("res"),
					[]any{alSym("fadd"), alSym("res"), []any{alSym("load"), alSym("f64"), alSym("cur"), 0}},
				},
			}
		}
	}()
	return xaAirRtTmplSubst(
		[]any{
			alSym("routine"),
			alSym("$x0"),
			alSym("$x1"),
			alSym("->"),
			[]any{alSym("f64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("let"),
						alSym("$x2"),
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("k"), alSym("lim8")},
							[]any{alSym("$@"), alSym("$x3")},
							[]any{alSym("$@"), alSym("$x4")},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
						},
						[]any{alSym("set!"), alSym("x0"), []any{alSym("vadd"), alSym("x0"), alSym("x1")}},
						[]any{alSym("set!"), alSym("x2"), []any{alSym("vadd"), alSym("x2"), alSym("x3")}},
						[]any{alSym("set!"), alSym("x0"), []any{alSym("vadd"), alSym("x0"), alSym("x2")}},
						[]any{
							alSym("while"),
							[]any{alSym("<="), []any{alSym("+"), alSym("k"), 2}, alSym("m")},
							[]any{alSym("$@"), alSym("$x5")},
							[]any{alSym("$@"), alSym("$x6")},
							[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 2}},
						},
						[]any{
							alSym("set!"),
							alSym("res"),
							[]any{
								alSym("fadd"),
								[]any{alSym("vget"), alSym("f64"), alSym("x0"), 0},
								[]any{alSym("vget"), alSym("f64"), alSym("x0"), 1},
							},
						},
						alSym("$x7"),
						[]any{alSym("ret"), alSym("res")},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret"), []any{alSym("f"), 0.0}}},
			},
		},
		[]any{
			alSym("$x0"),
			alSym("$x1"),
			alSym("$x2"),
			alSym("$x3"),
			alSym("$x4"),
			alSym("$x5"),
			alSym("$x6"),
			alSym("$x7"),
		},
		[]any{
			rname,
			params,
			binds,
			xaAirRtW1dSimdSseSteps([]any{alSym("x0"), alSym("x1"), alSym("x2"), alSym("x3")}, 0, dotP, nil),
			xaAirRtW1dSimdRedAdv(dotP, 64),
			xaAirRtW1dSimdSseSteps([]any{alSym("x0")}, 0, dotP, nil),
			xaAirRtW1dSimdRedAdv(dotP, 16),
			scStep,
		},
	)
}

// Parts 1-6 of the register-resident SIMD kernel bundle: f64/f32 sum/dot (AVX2+NEON and SSE2) and f64 axpy.
// local
func xaAirRtW1dSimdPart0106() any {
	return []any{
		xaAirRtW1dSimdRedAvx("rt_w1x_f64_sum_avx", nil, nil),
		xaAirRtW1dSimdRedSse("rt_w1x_f64_sum_sse", nil),
		xaAirRtW1dSimdRedAvx("rt_w1x_f64_dot_avx", true, nil),
		xaAirRtW1dSimdRedSse("rt_w1x_f64_dot_sse", true),
		[]any{
			alSym("routine"),
			"rt_w1x_f64_axpy_avx",
			[]any{
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("px"), alSym("i64")},
				[]any{alSym("py"), alSym("i64")},
				[]any{alSym("nf"), alSym("i64")},
				[]any{alSym("nu"), alSym("i64")},
				[]any{alSym("sc"), alSym("f64")},
				[]any{alSym("res"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("d"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dp")}},
							[]any{alSym("x"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("px")}},
							[]any{alSym("y"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("py")}},
							[]any{
								alSym("vs"),
								[]any{alSym("vec"), alSym("f64"), 4},
								[]any{alSym("vbcast"), []any{alSym("vec"), alSym("f64"), 4}, alSym("sc")},
							},
							[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), alSym("nf"), 2}},
						},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
							[]any{
								alSym("vstore"),
								[]any{alSym("vec"), alSym("f64"), 4},
								alSym("d"),
								0,
								[]any{
									alSym("vfma"),
									alSym("vs"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("x"), 0},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("y"), 0},
								},
							},
							[]any{
								alSym("vstore"),
								[]any{alSym("vec"), alSym("f64"), 4},
								alSym("d"),
								32,
								[]any{
									alSym("vfma"),
									alSym("vs"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("x"), 32},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("y"), 32},
								},
							},
							[]any{
								alSym("vstore"),
								[]any{alSym("vec"), alSym("f64"), 4},
								alSym("d"),
								64,
								[]any{
									alSym("vfma"),
									alSym("vs"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("x"), 64},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("y"), 64},
								},
							},
							[]any{
								alSym("vstore"),
								[]any{alSym("vec"), alSym("f64"), 4},
								alSym("d"),
								96,
								[]any{
									alSym("vfma"),
									alSym("vs"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("x"), 96},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("y"), 96},
								},
							},
							[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), 128}},
							[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), 128}},
							[]any{alSym("set!"), alSym("y"), []any{alSym("ptr+"), alSym("y"), 128}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("and"), alSym("nf"), 3}},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
							[]any{
								alSym("vstore"),
								[]any{alSym("vec"), alSym("f64"), 4},
								alSym("d"),
								0,
								[]any{
									alSym("vfma"),
									alSym("vs"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("x"), 0},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("y"), 0},
								},
							},
							[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), 32}},
							[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), 32}},
							[]any{alSym("set!"), alSym("y"), []any{alSym("ptr+"), alSym("y"), 32}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{alSym("vzeroupper")},
						[]any{alSym("set!"), alSym("k"), alSym("nu")},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								0,
								[]any{
									alSym("fadd"),
									[]any{alSym("fmul"), []any{alSym("load"), alSym("f64"), alSym("x"), 0}, alSym("sc")},
									[]any{alSym("load"), alSym("f64"), alSym("y"), 0},
								},
							},
							[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), 8}},
							[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), 8}},
							[]any{alSym("set!"), alSym("y"), []any{alSym("ptr+"), alSym("y"), 8}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{alSym("ret"), alSym("res")},
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("d"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dp")}},
							[]any{alSym("x"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("px")}},
							[]any{alSym("y"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("py")}},
							[]any{
								alSym("vs"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vbcast"), []any{alSym("vec"), alSym("f64"), 2}, alSym("sc")},
							},
							[]any{alSym("k"), alSym("i64"), alSym("nf")},
						},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("y0"),
										[]any{alSym("vec"), alSym("f64"), 2},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("y"), 0},
									},
									[]any{
										alSym("y1"),
										[]any{alSym("vec"), alSym("f64"), 2},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("y"), 16},
									},
									[]any{
										alSym("x0"),
										[]any{alSym("vec"), alSym("f64"), 2},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("x"), 0},
									},
									[]any{
										alSym("x1"),
										[]any{alSym("vec"), alSym("f64"), 2},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("x"), 16},
									},
									[]any{
										alSym("r0"),
										[]any{alSym("vec"), alSym("f64"), 2},
										[]any{alSym("vfma"), alSym("vs"), alSym("x0"), alSym("y0")},
									},
									[]any{
										alSym("r1"),
										[]any{alSym("vec"), alSym("f64"), 2},
										[]any{alSym("vfma"), alSym("vs"), alSym("x1"), alSym("y1")},
									},
								},
								[]any{alSym("vstore"), []any{alSym("vec"), alSym("f64"), 2}, alSym("d"), 0, alSym("r0")},
								[]any{alSym("vstore"), []any{alSym("vec"), alSym("f64"), 2}, alSym("d"), 16, alSym("r1")},
							},
							[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), 32}},
							[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), 32}},
							[]any{alSym("set!"), alSym("y"), []any{alSym("ptr+"), alSym("y"), 32}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{alSym("set!"), alSym("k"), alSym("nu")},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								0,
								[]any{
									alSym("fadd"),
									[]any{alSym("fmul"), []any{alSym("load"), alSym("f64"), alSym("x"), 0}, alSym("sc")},
									[]any{alSym("load"), alSym("f64"), alSym("y"), 0},
								},
							},
							[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), 8}},
							[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), 8}},
							[]any{alSym("set!"), alSym("y"), []any{alSym("ptr+"), alSym("y"), 8}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{alSym("ret"), alSym("res")},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret"), alSym("res")}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1x_f64_axpy_sse",
			[]any{
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("px"), alSym("i64")},
				[]any{alSym("py"), alSym("i64")},
				[]any{alSym("nu"), alSym("i64")},
				[]any{alSym("sc"), alSym("f64")},
				[]any{alSym("res"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("d"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dp")}},
							[]any{alSym("x"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("px")}},
							[]any{alSym("y"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("py")}},
							[]any{
								alSym("vs"),
								[]any{alSym("vec"), alSym("f64"), 2},
								[]any{alSym("vbcast"), []any{alSym("vec"), alSym("f64"), 2}, alSym("sc")},
							},
							[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), alSym("nu"), 1}},
						},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
							[]any{
								alSym("vstore"),
								[]any{alSym("vec"), alSym("f64"), 2},
								alSym("d"),
								0,
								[]any{
									alSym("vadd"),
									[]any{
										alSym("vmul"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("x"), 0},
										alSym("vs"),
									},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("y"), 0},
								},
							},
							[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), 16}},
							[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), 16}},
							[]any{alSym("set!"), alSym("y"), []any{alSym("ptr+"), alSym("y"), 16}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("nu"), 1}, 0},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								0,
								[]any{
									alSym("fadd"),
									[]any{alSym("fmul"), []any{alSym("load"), alSym("f64"), alSym("x"), 0}, alSym("sc")},
									[]any{alSym("load"), alSym("f64"), alSym("y"), 0},
								},
							},
						},
						[]any{alSym("ret"), alSym("res")},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret"), alSym("res")}},
			},
		},
		xaAirRtW1dSimdRedAvx("rt_w1x_f32_sum_avx", nil, true),
		xaAirRtW1dSimdRedAvx("rt_w1x_f32_dot_avx", true, true),
	}
}

// Part 7 of the register-resident SIMD kernel bundle assembled by xa-air-rt-w1d-x64-simd-routines:
// `rt_w1x_i32_sum_avx` .. `rt_w1x_find_byte_avx` (3 routines), verbatim in template order.
// local
func xaAirRtW1dSimdPart07() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1x_i32_sum_avx",
			[]any{[]any{alSym("p"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("s0"),
								[]any{alSym("vec"), alSym("i64"), 4},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("i64"), 4}},
							},
							[]any{
								alSym("s1"),
								[]any{alSym("vec"), alSym("i64"), 4},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("i64"), 4}},
							},
							[]any{
								alSym("s2"),
								[]any{alSym("vec"), alSym("i64"), 4},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("i64"), 4}},
							},
							[]any{
								alSym("s3"),
								[]any{alSym("vec"), alSym("i64"), 4},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("i64"), 4}},
							},
							[]any{alSym("c"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
							[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), alSym("n"), 4}},
							[]any{alSym("buf"), alSym("ptr"), []any{alSym("alloca"), 32}},
							[]any{alSym("s"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
							[]any{
								alSym("set!"),
								alSym("s0"),
								[]any{
									alSym("vadd"),
									alSym("s0"),
									[]any{
										alSym("vwiden"),
										[]any{alSym("vec"), alSym("i64"), 4},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 4}, alSym("c"), 0},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("s1"),
								[]any{
									alSym("vadd"),
									alSym("s1"),
									[]any{
										alSym("vwiden"),
										[]any{alSym("vec"), alSym("i64"), 4},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 4}, alSym("c"), 16},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("s2"),
								[]any{
									alSym("vadd"),
									alSym("s2"),
									[]any{
										alSym("vwiden"),
										[]any{alSym("vec"), alSym("i64"), 4},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 4}, alSym("c"), 32},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("s3"),
								[]any{
									alSym("vadd"),
									alSym("s3"),
									[]any{
										alSym("vwiden"),
										[]any{alSym("vec"), alSym("i64"), 4},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 4}, alSym("c"), 48},
									},
								},
							},
							[]any{alSym("set!"), alSym("c"), []any{alSym("ptr+"), alSym("c"), 64}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("and"), []any{alSym("shr"), alSym("n"), 2}, 3}},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
							[]any{
								alSym("set!"),
								alSym("s0"),
								[]any{
									alSym("vadd"),
									alSym("s0"),
									[]any{
										alSym("vwiden"),
										[]any{alSym("vec"), alSym("i64"), 4},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 4}, alSym("c"), 0},
									},
								},
							},
							[]any{alSym("set!"), alSym("c"), []any{alSym("ptr+"), alSym("c"), 16}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{
							alSym("vstore"),
							[]any{alSym("vec"), alSym("i64"), 4},
							alSym("buf"),
							0,
							[]any{
								alSym("vadd"),
								[]any{alSym("vadd"), alSym("s0"), alSym("s1")},
								[]any{alSym("vadd"), alSym("s2"), alSym("s3")},
							},
						},
						[]any{alSym("vzeroupper")},
						[]any{
							alSym("set!"),
							alSym("s"),
							[]any{
								alSym("+"),
								[]any{
									alSym("+"),
									[]any{alSym("load"), alSym("i64"), alSym("buf"), 0},
									[]any{alSym("load"), alSym("i64"), alSym("buf"), 8},
								},
								[]any{
									alSym("+"),
									[]any{alSym("load"), alSym("i64"), alSym("buf"), 16},
									[]any{alSym("load"), alSym("i64"), alSym("buf"), 24},
								},
							},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("and"), alSym("n"), 3}},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
							[]any{
								alSym("set!"),
								alSym("s"),
								[]any{
									alSym("+"),
									alSym("s"),
									[]any{alSym("sext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("c"), 0}},
								},
							},
							[]any{alSym("set!"), alSym("c"), []any{alSym("ptr+"), alSym("c"), 4}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{alSym("ret"), alSym("s")},
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("s0"),
								[]any{alSym("vec"), alSym("i64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("i64"), 2}},
							},
							[]any{
								alSym("s1"),
								[]any{alSym("vec"), alSym("i64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("i64"), 2}},
							},
							[]any{
								alSym("s2"),
								[]any{alSym("vec"), alSym("i64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("i64"), 2}},
							},
							[]any{
								alSym("s3"),
								[]any{alSym("vec"), alSym("i64"), 2},
								[]any{alSym("vzero"), []any{alSym("vec"), alSym("i64"), 2}},
							},
							[]any{alSym("c"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
							[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), alSym("n"), 3}},
							[]any{alSym("s"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
							[]any{
								alSym("set!"),
								alSym("s0"),
								[]any{
									alSym("vadd"),
									alSym("s0"),
									[]any{
										alSym("vwiden"),
										[]any{alSym("vec"), alSym("i64"), 2},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 2}, alSym("c"), 0},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("s1"),
								[]any{
									alSym("vadd"),
									alSym("s1"),
									[]any{
										alSym("vwiden"),
										[]any{alSym("vec"), alSym("i64"), 2},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 2}, alSym("c"), 8},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("s2"),
								[]any{
									alSym("vadd"),
									alSym("s2"),
									[]any{
										alSym("vwiden"),
										[]any{alSym("vec"), alSym("i64"), 2},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 2}, alSym("c"), 16},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("s3"),
								[]any{
									alSym("vadd"),
									alSym("s3"),
									[]any{
										alSym("vwiden"),
										[]any{alSym("vec"), alSym("i64"), 2},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 2}, alSym("c"), 24},
									},
								},
							},
							[]any{alSym("set!"), alSym("c"), []any{alSym("ptr+"), alSym("c"), 32}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{
							alSym("set!"),
							alSym("s"),
							[]any{
								alSym("vred"),
								alSym("add"),
								[]any{
									alSym("vadd"),
									[]any{alSym("vadd"), alSym("s0"), alSym("s1")},
									[]any{alSym("vadd"), alSym("s2"), alSym("s3")},
								},
							},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("and"), alSym("n"), 7}},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
							[]any{
								alSym("set!"),
								alSym("s"),
								[]any{
									alSym("+"),
									alSym("s"),
									[]any{alSym("sext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("c"), 0}},
								},
							},
							[]any{alSym("set!"), alSym("c"), []any{alSym("ptr+"), alSym("c"), 4}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{alSym("ret"), alSym("s")},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret"), 0}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1x_eq_bytes",
			[]any{
				[]any{alSym("pa"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("pb"), alSym("i64")},
				[]any{alSym("lb"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{alSym("if"), []any{alSym("!="), alSym("n"), alSym("lb")}, []any{alSym("ret"), 0}},
					[]any{alSym("if"), []any{alSym("=="), alSym("pa"), alSym("pb")}, []any{alSym("ret"), 1}},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("n"), 16},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("a"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pa")}},
								[]any{alSym("b"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pb")}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<="), alSym("n"), 32},
								[]any{
									alSym("ret"),
									[]any{
										alSym("select"),
										[]any{
											alSym("=="),
											[]any{
												alSym("and"),
												[]any{
													alSym("vmask"),
													[]any{
														alSym("veq"),
														[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("a"), 0},
														[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("b"), 0},
													},
												},
												[]any{
													alSym("vmask"),
													[]any{
														alSym("veq"),
														[]any{
															alSym("vload"),
															[]any{alSym("vec"), alSym("i8"), 16},
															alSym("a"),
															[]any{alSym("-"), alSym("n"), 16},
														},
														[]any{
															alSym("vload"),
															[]any{alSym("vec"), alSym("i8"), 16},
															alSym("b"),
															[]any{alSym("-"), alSym("n"), 16},
														},
													},
												},
											},
											65535,
										},
										1,
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym(">="), alSym("n"), 64},
									[]any{
										alSym("!="),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
											0,
										},
										0,
									},
								},
								[]any{alSym("tailcall"), "rt_w1x_eq_bytes_avx", alSym("pa"), alSym("pb"), alSym("n")},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("a0"), alSym("ptr"), alSym("a")},
									[]any{alSym("b0"), alSym("ptr"), alSym("b")},
									[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), []any{alSym("-"), alSym("n"), 1}, 5}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("!="),
										[]any{
											alSym("and"),
											[]any{
												alSym("vmask"),
												[]any{
													alSym("veq"),
													[]any{
														alSym("vload"),
														[]any{alSym("vec"), alSym("i8"), 16},
														alSym("a"),
														[]any{alSym("-"), alSym("n"), 32},
													},
													[]any{
														alSym("vload"),
														[]any{alSym("vec"), alSym("i8"), 16},
														alSym("b"),
														[]any{alSym("-"), alSym("n"), 32},
													},
												},
											},
											[]any{
												alSym("vmask"),
												[]any{
													alSym("veq"),
													[]any{
														alSym("vload"),
														[]any{alSym("vec"), alSym("i8"), 16},
														alSym("a"),
														[]any{alSym("-"), alSym("n"), 16},
													},
													[]any{
														alSym("vload"),
														[]any{alSym("vec"), alSym("i8"), 16},
														alSym("b"),
														[]any{alSym("-"), alSym("n"), 16},
													},
												},
											},
										},
										65535,
									},
									[]any{alSym("ret"), 0},
								},
								[]any{
									alSym("while"),
									[]any{alSym(">"), alSym("k"), 0},
									[]any{
										alSym("if"),
										[]any{
											alSym("!="),
											[]any{
												alSym("and"),
												[]any{
													alSym("vmask"),
													[]any{
														alSym("veq"),
														[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("a"), 0},
														[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("b"), 0},
													},
												},
												[]any{
													alSym("vmask"),
													[]any{
														alSym("veq"),
														[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("a"), 16},
														[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("b"), 16},
													},
												},
											},
											65535,
										},
										[]any{alSym("ret"), 0},
									},
									[]any{alSym("set!"), alSym("a"), []any{alSym("ptr+"), alSym("a"), 32}},
									[]any{alSym("set!"), alSym("b"), []any{alSym("ptr+"), alSym("b"), 32}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
								},
								[]any{alSym("ret"), 1},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("a"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pa")}},
							[]any{alSym("b"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pb")}},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("n"), 8},
							[]any{
								alSym("ret"),
								[]any{
									alSym("select"),
									[]any{
										alSym("=="),
										[]any{
											alSym("or"),
											[]any{
												alSym("xor"),
												[]any{alSym("load"), alSym("i64"), alSym("a"), 0},
												[]any{alSym("load"), alSym("i64"), alSym("b"), 0},
											},
											[]any{
												alSym("xor"),
												[]any{alSym("load"), alSym("i64"), alSym("a"), []any{alSym("-"), alSym("n"), 8}},
												[]any{alSym("load"), alSym("i64"), alSym("b"), []any{alSym("-"), alSym("n"), 8}},
											},
										},
										0,
									},
									1,
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("n"), 4},
							[]any{
								alSym("ret"),
								[]any{
									alSym("select"),
									[]any{
										alSym("=="),
										[]any{
											alSym("or"),
											[]any{
												alSym("xor"),
												[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("a"), 0}},
												[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("b"), 0}},
											},
											[]any{
												alSym("xor"),
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i32"), alSym("a"), []any{alSym("-"), alSym("n"), 4}},
												},
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i32"), alSym("b"), []any{alSym("-"), alSym("n"), 4}},
												},
											},
										},
										0,
									},
									1,
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("n"), 2},
							[]any{
								alSym("ret"),
								[]any{
									alSym("select"),
									[]any{
										alSym("=="),
										[]any{
											alSym("or"),
											[]any{
												alSym("xor"),
												[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i16"), alSym("a"), 0}},
												[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i16"), alSym("b"), 0}},
											},
											[]any{
												alSym("xor"),
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i16"), alSym("a"), []any{alSym("-"), alSym("n"), 2}},
												},
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i16"), alSym("b"), []any{alSym("-"), alSym("n"), 2}},
												},
											},
										},
										0,
									},
									1,
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("n"), 1},
							[]any{
								alSym("ret"),
								[]any{
									alSym("select"),
									[]any{
										alSym("=="),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("a"), 0}},
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("b"), 0}},
									},
									1,
									0,
								},
							},
						},
						[]any{alSym("ret"), 1},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret"), 0}},
			},
		},
	}
}

// Part 7b of the register-resident SIMD kernel bundle assembled by xa-air-rt-w1d-x64-simd-routines:
// `rt_w1x_find_byte_avx`, verbatim in template order.
// local
func xaAirRtW1dSimdPart07b() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1x_find_byte_avx",
			[]any{
				[]any{alSym("sp"), alSym("ptr")},
				[]any{alSym("start"), alSym("i64")},
				[]any{alSym("slen"), alSym("i64")},
				[]any{alSym("target"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("tv"),
								[]any{alSym("vec"), alSym("i8"), 32},
								[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i8"), 32}, alSym("target")},
							},
							[]any{alSym("cur"), alSym("ptr"), []any{alSym("ptr+"), alSym("sp"), alSym("start")}},
							[]any{
								alSym("m0"),
								alSym("i64"),
								[]any{
									alSym("vmask"),
									[]any{
										alSym("veq"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("cur"), 0},
										alSym("tv"),
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("m0"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("vzeroupper")},
								[]any{
									alSym("ret"),
									[]any{
										alSym("fix-word"),
										[]any{alSym("shl"), []any{alSym("+"), alSym("start"), []any{alSym("ctz"), alSym("m0")}}, 3},
									},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("m1"),
									alSym("i64"),
									[]any{
										alSym("vmask"),
										[]any{
											alSym("veq"),
											[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("cur"), 32},
											alSym("tv"),
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("m1"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("vzeroupper")},
									[]any{
										alSym("ret"),
										[]any{
											alSym("fix-word"),
											[]any{
												alSym("shl"),
												[]any{alSym("+"), []any{alSym("+"), alSym("start"), 32}, []any{alSym("ctz"), alSym("m1")}},
												3,
											},
										},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 64}},
						[]any{
							alSym("if"),
							[]any{alSym("<="), []any{alSym("+"), alSym("start"), 96}, alSym("slen")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("m2"),
										alSym("i64"),
										[]any{
											alSym("vmask"),
											[]any{
												alSym("veq"),
												[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("cur"), 0},
												alSym("tv"),
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("m2"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("vzeroupper")},
										[]any{
											alSym("ret"),
											[]any{
												alSym("fix-word"),
												[]any{
													alSym("shl"),
													[]any{alSym("+"), []any{alSym("+"), alSym("start"), 64}, []any{alSym("ctz"), alSym("m2")}},
													3,
												},
											},
										},
									},
								},
								[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 32}},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("k"),
									alSym("i64"),
									[]any{
										alSym("shr"),
										[]any{
											alSym("-"),
											alSym("slen"),
											[]any{alSym("-"), []any{alSym("ptr->i64"), alSym("cur")}, []any{alSym("ptr->i64"), alSym("sp")}},
										},
										7,
									},
								},
							},
							[]any{
								alSym("while"),
								[]any{alSym(">"), alSym("k"), 0},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("e01"),
											[]any{alSym("vec"), alSym("i8"), 32},
											[]any{
												alSym("vor"),
												[]any{
													alSym("veq"),
													[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("cur"), 0},
													alSym("tv"),
												},
												[]any{
													alSym("veq"),
													[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("cur"), 32},
													alSym("tv"),
												},
											},
										},
										[]any{
											alSym("e23"),
											[]any{alSym("vec"), alSym("i8"), 32},
											[]any{
												alSym("vor"),
												[]any{
													alSym("veq"),
													[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("cur"), 64},
													alSym("tv"),
												},
												[]any{
													alSym("veq"),
													[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("cur"), 96},
													alSym("tv"),
												},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("vmask"), []any{alSym("vor"), alSym("e01"), alSym("e23")}}, 0},
										[]any{
											alSym("progn"),
											[]any{
												alSym("if"),
												[]any{alSym("=="), []any{alSym("vmask"), alSym("e01")}, 0},
												[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 64}},
											},
											[]any{alSym("break")},
										},
									},
								},
								[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 128}},
								[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("pos"),
									alSym("i64"),
									[]any{alSym("-"), []any{alSym("ptr->i64"), alSym("cur")}, []any{alSym("ptr->i64"), alSym("sp")}},
								},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 32}, alSym("slen")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("m"),
											alSym("i64"),
											[]any{
												alSym("vmask"),
												[]any{
													alSym("veq"),
													[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("sp"), alSym("pos")},
													alSym("tv"),
												},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("m"), 0},
										[]any{
											alSym("progn"),
											[]any{alSym("vzeroupper")},
											[]any{
												alSym("ret"),
												[]any{
													alSym("fix-word"),
													[]any{alSym("shl"), []any{alSym("+"), alSym("pos"), []any{alSym("ctz"), alSym("m")}}, 3},
												},
											},
										},
									},
								},
								[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 32}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("pos"), alSym("slen")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("last"), alSym("i64"), []any{alSym("-"), alSym("slen"), 32}},
										[]any{
											alSym("hm"),
											alSym("ptr"),
											[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_simd_hmask"}}},
										},
										[]any{
											alSym("m"),
											alSym("i64"),
											[]any{
												alSym("and"),
												[]any{
													alSym("vmask"),
													[]any{
														alSym("veq"),
														[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("sp"), alSym("last")},
														alSym("tv"),
													},
												},
												[]any{
													alSym("load"),
													alSym("i64"),
													alSym("hm"),
													[]any{alSym("shl"), []any{alSym("-"), alSym("pos"), alSym("last")}, 3},
												},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("m"), 0},
										[]any{
											alSym("progn"),
											[]any{alSym("vzeroupper")},
											[]any{
												alSym("ret"),
												[]any{
													alSym("fix-word"),
													[]any{alSym("shl"), []any{alSym("+"), alSym("last"), []any{alSym("ctz"), alSym("m")}}, 3},
												},
											},
										},
									},
								},
							},
							[]any{alSym("vzeroupper")},
							[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
						},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret"), []any{alSym("i64->val"), -8}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1x_find_non_ascii_avx",
			[]any{
				[]any{alSym("sp"), alSym("ptr")},
				[]any{alSym("pos"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("while"),
						[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 128}, alSym("n")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("v01"),
									[]any{alSym("vec"), alSym("i8"), 32},
									[]any{
										alSym("vor"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("sp"), alSym("pos")},
										[]any{
											alSym("vload"),
											[]any{alSym("vec"), alSym("i8"), 32},
											alSym("sp"),
											[]any{alSym("+"), alSym("pos"), 32},
										},
									},
								},
								[]any{
									alSym("v23"),
									[]any{alSym("vec"), alSym("i8"), 32},
									[]any{
										alSym("vor"),
										[]any{
											alSym("vload"),
											[]any{alSym("vec"), alSym("i8"), 32},
											alSym("sp"),
											[]any{alSym("+"), alSym("pos"), 64},
										},
										[]any{
											alSym("vload"),
											[]any{alSym("vec"), alSym("i8"), 32},
											alSym("sp"),
											[]any{alSym("+"), alSym("pos"), 96},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("vmask"), []any{alSym("vor"), alSym("v01"), alSym("v23")}}, 0},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("vmask"), alSym("v01")}, 0},
										[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 64}},
									},
									[]any{alSym("break")},
								},
							},
						},
						[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 128}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 32}, alSym("n")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("m"),
									alSym("i64"),
									[]any{
										alSym("vmask"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("sp"), alSym("pos")},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("m"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("vzeroupper")},
									[]any{
										alSym("ret"),
										[]any{
											alSym("fix-word"),
											[]any{alSym("shl"), []any{alSym("+"), alSym("pos"), []any{alSym("ctz"), alSym("m")}}, 3},
										},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 32}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("pos"), alSym("n")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("last"), alSym("i64"), []any{alSym("-"), alSym("n"), 32}},
								[]any{
									alSym("m"),
									alSym("i64"),
									[]any{
										alSym("shr"),
										[]any{
											alSym("vmask"),
											[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("sp"), alSym("last")},
										},
										[]any{alSym("-"), alSym("pos"), alSym("last")},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("m"), 0},
								[]any{
									alSym("progn"),
									[]any{alSym("vzeroupper")},
									[]any{
										alSym("ret"),
										[]any{
											alSym("fix-word"),
											[]any{alSym("shl"), []any{alSym("+"), alSym("pos"), []any{alSym("ctz"), alSym("m")}}, 3},
										},
									},
								},
							},
						},
					},
					[]any{alSym("vzeroupper")},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("n"), 3}}},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("pos"), alSym("n")},
						[]any{
							alSym("if"),
							[]any{
								alSym("u>="),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
								128,
							},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
						},
						[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
					},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("n"), 3}}},
				},
			},
		},
	}
}

// Part 8 of the register-resident SIMD kernel bundle assembled by xa-air-rt-w1d-x64-simd-routines:
// `rt_w1x_find_byte_sse`, verbatim in template order.
// local
func xaAirRtW1dSimdPart08() any {
	return []any{[]any{alSym("routine"), "rt_w1x_find_byte_sse", []any{
		[]any{alSym("sp"), alSym("ptr")},
		[]any{alSym("start"), alSym("i64")},
		[]any{alSym("slen"), alSym("i64")},
		[]any{alSym("target"), alSym("i64")},
	}, alSym("->"), []any{alSym("val")}, []any{alSym("attrs"), alSym("noguard")}, []any{
		alSym("impl"),
		[]any{
			alSym("x86-64"),
			[]any{
				alSym("let"),
				[]any{[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("slen"), alSym("start")}}},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("rem"), 8},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("pos"), alSym("i64"), alSym("start")}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("pos"), alSym("slen")},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
									alSym("target"),
								},
								[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
							},
							[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("rem"), 16},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("ones"), alSym("i64"), 72340172838076673},
							[]any{alSym("highs"), alSym("i64"), -9187201950435737472},
							[]any{alSym("pat"), alSym("i64"), []any{alSym("*"), alSym("target"), alSym("ones")}},
							[]any{
								alSym("x0"),
								alSym("i64"),
								[]any{
									alSym("xor"),
									[]any{alSym("load"), alSym("i64"), alSym("sp"), alSym("start")},
									alSym("pat"),
								},
							},
							[]any{
								alSym("hz0"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{
										alSym("and"),
										[]any{alSym("-"), alSym("x0"), alSym("ones")},
										[]any{alSym("xor"), alSym("x0"), -1},
									},
									alSym("highs"),
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("hz0"), 0},
							[]any{
								alSym("ret"),
								[]any{
									alSym("fix-word"),
									[]any{
										alSym("shl"),
										[]any{alSym("+"), alSym("start"), []any{alSym("shr"), []any{alSym("ctz"), alSym("hz0")}, 3}},
										3,
									},
								},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("last8"), alSym("i64"), []any{alSym("-"), alSym("slen"), 8}},
								[]any{
									alSym("x1"),
									alSym("i64"),
									[]any{
										alSym("xor"),
										[]any{alSym("load"), alSym("i64"), alSym("sp"), alSym("last8")},
										alSym("pat"),
									},
								},
								[]any{
									alSym("hz1"),
									alSym("i64"),
									[]any{
										alSym("and"),
										[]any{
											alSym("and"),
											[]any{alSym("-"), alSym("x1"), alSym("ones")},
											[]any{alSym("xor"), alSym("x1"), -1},
										},
										alSym("highs"),
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("hz1"), 0},
								[]any{
									alSym("ret"),
									[]any{
										alSym("fix-word"),
										[]any{
											alSym("shl"),
											[]any{alSym("+"), alSym("last8"), []any{alSym("shr"), []any{alSym("ctz"), alSym("hz1")}, 3}},
											3,
										},
									},
								},
							},
							[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("tv"),
							[]any{alSym("vec"), alSym("i8"), 16},
							[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i8"), 16}, alSym("target")},
						},
						[]any{alSym("cur"), alSym("ptr"), []any{alSym("ptr+"), alSym("sp"), alSym("start")}},
						[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), alSym("rem"), 5}},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("k"), 0},
						[]any{
							alSym("while"),
							[]any{alSym("=="), 0, 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("m"),
										alSym("i64"),
										[]any{
											alSym("or"),
											[]any{
												alSym("vmask"),
												[]any{
													alSym("veq"),
													[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("cur"), 0},
													alSym("tv"),
												},
											},
											[]any{
												alSym("shl"),
												[]any{
													alSym("vmask"),
													[]any{
														alSym("veq"),
														[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("cur"), 16},
														alSym("tv"),
													},
												},
												16,
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("m"), 0},
									[]any{
										alSym("ret"),
										[]any{
											alSym("fix-word"),
											[]any{
												alSym("shl"),
												[]any{
													alSym("+"),
													[]any{alSym("-"), []any{alSym("ptr->i64"), alSym("cur")}, []any{alSym("ptr->i64"), alSym("sp")}},
													[]any{alSym("ctz"), alSym("m")},
												},
												3,
											},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 32}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
							[]any{alSym("if"), []any{alSym("=="), alSym("k"), 0}, []any{alSym("break")}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("pos"),
								alSym("i64"),
								[]any{alSym("-"), []any{alSym("ptr->i64"), alSym("cur")}, []any{alSym("ptr->i64"), alSym("sp")}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 16}, alSym("slen")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("m"),
										alSym("i64"),
										[]any{
											alSym("vmask"),
											[]any{
												alSym("veq"),
												[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("cur"), 0},
												alSym("tv"),
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("m"), 0},
									[]any{
										alSym("ret"),
										[]any{
											alSym("fix-word"),
											[]any{alSym("shl"), []any{alSym("+"), alSym("pos"), []any{alSym("ctz"), alSym("m")}}, 3},
										},
									},
								},
								[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 16}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("pos"), alSym("slen")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("last"), alSym("i64"), []any{alSym("-"), alSym("slen"), 16}},
									[]any{
										alSym("hm"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_simd_hmask"}}},
									},
									[]any{
										alSym("m"),
										alSym("i64"),
										[]any{
											alSym("and"),
											[]any{
												alSym("vmask"),
												[]any{
													alSym("veq"),
													[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("last")},
													alSym("tv"),
												},
											},
											[]any{
												alSym("load"),
												alSym("i64"),
												alSym("hm"),
												[]any{alSym("shl"), []any{alSym("-"), alSym("pos"), alSym("last")}, 3},
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("m"), 0},
									[]any{
										alSym("ret"),
										[]any{
											alSym("fix-word"),
											[]any{alSym("shl"), []any{alSym("+"), alSym("last"), []any{alSym("ctz"), alSym("m")}}, 3},
										},
									},
								},
							},
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
					},
				},
			},
		},
		[]any{
			alSym("aarch64"),
			[]any{
				alSym("if"),
				[]any{alSym(">"), []any{alSym("+"), alSym("start"), 16}, alSym("slen")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("pos"), alSym("i64"), alSym("start")}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("pos"), alSym("slen")},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
								alSym("target"),
							},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
						},
						[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("tv"),
						[]any{alSym("vec"), alSym("i8"), 16},
						[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i8"), 16}, alSym("target")},
					},
					[]any{alSym("cur"), alSym("ptr"), []any{alSym("ptr+"), alSym("sp"), alSym("start")}},
					[]any{
						alSym("k"),
						alSym("i64"),
						[]any{alSym("shr"), []any{alSym("-"), alSym("slen"), alSym("start")}, 5},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("k"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("e0"),
								[]any{alSym("vec"), alSym("i8"), 16},
								[]any{
									alSym("veq"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("cur"), 0},
									alSym("tv"),
								},
							},
							[]any{
								alSym("e1"),
								[]any{alSym("vec"), alSym("i8"), 16},
								[]any{
									alSym("veq"),
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("cur"), 16},
									alSym("tv"),
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{alSym("vred"), alSym("min"), []any{alSym("vor"), alSym("e0"), alSym("e1")}},
								0,
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("at"),
										alSym("i64"),
										[]any{alSym("-"), []any{alSym("ptr->i64"), alSym("cur")}, []any{alSym("ptr->i64"), alSym("sp")}},
									},
									[]any{alSym("m0"), alSym("i64"), []any{alSym("vmask"), alSym("e0")}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("m0"), 0},
									[]any{
										alSym("ret"),
										[]any{
											alSym("fix-word"),
											[]any{alSym("shl"), []any{alSym("+"), alSym("at"), []any{alSym("ctz"), alSym("m0")}}, 3},
										},
									},
								},
								[]any{
									alSym("ret"),
									[]any{
										alSym("fix-word"),
										[]any{
											alSym("shl"),
											[]any{
												alSym("+"),
												[]any{alSym("+"), alSym("at"), 16},
												[]any{alSym("ctz"), []any{alSym("vmask"), alSym("e1")}},
											},
											3,
										},
									},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 32}},
					[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("pos"),
							alSym("i64"),
							[]any{alSym("-"), []any{alSym("ptr->i64"), alSym("cur")}, []any{alSym("ptr->i64"), alSym("sp")}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 16}, alSym("slen")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("e"),
									[]any{alSym("vec"), alSym("i8"), 16},
									[]any{
										alSym("veq"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("cur"), 0},
										alSym("tv"),
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("vred"), alSym("min"), alSym("e")}, 0},
								[]any{
									alSym("ret"),
									[]any{
										alSym("fix-word"),
										[]any{
											alSym("shl"),
											[]any{alSym("+"), alSym("pos"), []any{alSym("ctz"), []any{alSym("vmask"), alSym("e")}}},
											3,
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 16}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("pos"), alSym("slen")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("last"), alSym("i64"), []any{alSym("-"), alSym("slen"), 16}},
								[]any{
									alSym("hm"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_simd_hmask"}}},
								},
								[]any{
									alSym("m"),
									alSym("i64"),
									[]any{
										alSym("and"),
										[]any{
											alSym("vmask"),
											[]any{
												alSym("veq"),
												[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("last")},
												alSym("tv"),
											},
										},
										[]any{
											alSym("load"),
											alSym("i64"),
											alSym("hm"),
											[]any{alSym("shl"), []any{alSym("-"), alSym("pos"), alSym("last")}, 3},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("m"), 0},
								[]any{
									alSym("ret"),
									[]any{
										alSym("fix-word"),
										[]any{alSym("shl"), []any{alSym("+"), alSym("last"), []any{alSym("ctz"), alSym("m")}}, 3},
									},
								},
							},
						},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
				},
			},
		},
		[]any{alSym("portable"), []any{alSym("ret"), []any{alSym("i64->val"), -8}}},
	}}}
}

// Builds the 4-splat whitespace classifier expression `(vor (vor (veq v k0) (veq v k1)) (vor (veq v k2) (veq v k3)))`.
// local
func xaAirRtW1dWsPred(v any) any {
	return xaAirRtTmplS1(
		[]any{
			alSym("vor"),
			[]any{
				alSym("vor"),
				[]any{alSym("veq"), alSym("$x0"), alSym("k0")},
				[]any{alSym("veq"), alSym("$x0"), alSym("k1")},
			},
			[]any{
				alSym("vor"),
				[]any{alSym("veq"), alSym("$x0"), alSym("k2")},
				[]any{alSym("veq"), alSym("$x0"), alSym("k3")},
			},
		},
		alSym("$x0"),
		v,
	)
}

// Builds the shared 16-byte loop + masked overlapping tail arm of `rt_w1x_skip_ws_avx` for Windows SSE2 and AArch64 NEON.
// local
func xaAirRtW1dSkipWs16bArm(loopCheck any) any {
	wp := xaAirRtW1dWsPred(alSym("v"))
	return xaAirRtTmplS2(
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("tb"),
					alSym("ptr"),
					[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_simd_ws"}}},
				},
				[]any{
					alSym("k0"),
					[]any{alSym("vec"), alSym("i8"), 16},
					[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("tb"), 0},
				},
				[]any{
					alSym("k1"),
					[]any{alSym("vec"), alSym("i8"), 16},
					[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("tb"), 32},
				},
				[]any{
					alSym("k2"),
					[]any{alSym("vec"), alSym("i8"), 16},
					[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("tb"), 64},
				},
				[]any{
					alSym("k3"),
					[]any{alSym("vec"), alSym("i8"), 16},
					[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("tb"), 96},
				},
				[]any{alSym("cur"), alSym("ptr"), []any{alSym("ptr+"), alSym("sp"), alSym("pos")}},
			},
			[]any{
				alSym("while"),
				[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 16}, alSym("slen")},
				alSym("$x0"),
				[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 16}},
				[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 16}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("<"), alSym("pos"), alSym("slen")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("last"), alSym("i64"), []any{alSym("-"), alSym("slen"), 16}},
						[]any{
							alSym("hm"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_simd_hmask"}}},
						},
						[]any{
							alSym("v"),
							[]any{alSym("vec"), alSym("i8"), 16},
							[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("last")},
						},
						[]any{
							alSym("m"),
							alSym("i64"),
							[]any{
								alSym("and"),
								[]any{alSym("xor"), []any{alSym("vmask"), alSym("$x1")}, 65535},
								[]any{
									alSym("load"),
									alSym("i64"),
									alSym("hm"),
									[]any{alSym("shl"), []any{alSym("-"), alSym("pos"), alSym("last")}, 3},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("m"), 0},
						[]any{
							alSym("ret"),
							[]any{
								alSym("fix-word"),
								[]any{alSym("shl"), []any{alSym("+"), alSym("last"), []any{alSym("ctz"), alSym("m")}}, 3},
							},
						},
					},
				},
			},
			[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
		},
		[]any{alSym("$x0"), alSym("$x1")},
		loopCheck,
		wp,
	)
}

// Part 8b of the register-resident SIMD kernel bundle: `rt_w1x_skip_ws_avx`.
// local
func xaAirRtW1dSimdPart08b() any {
	wp := xaAirRtW1dWsPred(alSym("v"))
	return xaAirRtTmplSubst(
		[]any{
			[]any{
				alSym("routine"),
				"rt_w1x_skip_ws_avx",
				[]any{
					[]any{alSym("sp"), alSym("ptr")},
					[]any{alSym("pos"), alSym("i64")},
					[]any{alSym("slen"), alSym("i64")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("impl"),
					[]any{
						alSym("x86-64"),
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("tb"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_simd_ws"}}},
								},
								[]any{
									alSym("k0"),
									[]any{alSym("vec"), alSym("i8"), 32},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("tb"), 0},
								},
								[]any{
									alSym("k1"),
									[]any{alSym("vec"), alSym("i8"), 32},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("tb"), 32},
								},
								[]any{
									alSym("k2"),
									[]any{alSym("vec"), alSym("i8"), 32},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("tb"), 64},
								},
								[]any{
									alSym("k3"),
									[]any{alSym("vec"), alSym("i8"), 32},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("tb"), 96},
								},
								[]any{alSym("all"), alSym("i64"), 4294967295},
								[]any{alSym("cur"), alSym("ptr"), []any{alSym("ptr+"), alSym("sp"), alSym("pos")}},
								[]any{
									alSym("k"),
									alSym("i64"),
									[]any{alSym("shr"), []any{alSym("-"), alSym("slen"), alSym("pos")}, 6},
								},
							},
							[]any{
								alSym("while"),
								[]any{alSym(">"), alSym("k"), 0},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("v0"),
											[]any{alSym("vec"), alSym("i8"), 32},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("cur"), 0},
										},
										[]any{
											alSym("v1"),
											[]any{alSym("vec"), alSym("i8"), 32},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("cur"), 32},
										},
										[]any{alSym("m0"), alSym("i64"), []any{alSym("vmask"), alSym("$x0")}},
										[]any{alSym("m1"), alSym("i64"), []any{alSym("vmask"), alSym("$x1")}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("and"), alSym("m0"), alSym("m1")}, alSym("all")},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("at"),
													alSym("i64"),
													[]any{alSym("-"), []any{alSym("ptr->i64"), alSym("cur")}, []any{alSym("ptr->i64"), alSym("sp")}},
												},
											},
											[]any{alSym("vzeroupper")},
											[]any{
												alSym("if"),
												[]any{alSym("!="), alSym("m0"), alSym("all")},
												[]any{
													alSym("ret"),
													[]any{
														alSym("fix-word"),
														[]any{
															alSym("shl"),
															[]any{
																alSym("+"),
																alSym("at"),
																[]any{alSym("ctz"), []any{alSym("xor"), alSym("m0"), alSym("all")}},
															},
															3,
														},
													},
												},
											},
											[]any{
												alSym("ret"),
												[]any{
													alSym("fix-word"),
													[]any{
														alSym("shl"),
														[]any{
															alSym("+"),
															[]any{alSym("+"), alSym("at"), 32},
															[]any{alSym("ctz"), []any{alSym("xor"), alSym("m1"), alSym("all")}},
														},
														3,
													},
												},
											},
										},
									},
								},
								[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 64}},
								[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
							},
							[]any{
								alSym("set!"),
								alSym("pos"),
								[]any{alSym("-"), []any{alSym("ptr->i64"), alSym("cur")}, []any{alSym("ptr->i64"), alSym("sp")}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 32}, alSym("slen")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("v"),
											[]any{alSym("vec"), alSym("i8"), 32},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("cur"), 0},
										},
										[]any{alSym("m"), alSym("i64"), []any{alSym("vmask"), alSym("$x2")}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("m"), alSym("all")},
										[]any{
											alSym("progn"),
											[]any{alSym("vzeroupper")},
											[]any{
												alSym("ret"),
												[]any{
													alSym("fix-word"),
													[]any{
														alSym("shl"),
														[]any{
															alSym("+"),
															alSym("pos"),
															[]any{alSym("ctz"), []any{alSym("xor"), alSym("m"), alSym("all")}},
														},
														3,
													},
												},
											},
										},
									},
									[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 32}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("pos"), alSym("slen")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("last"), alSym("i64"), []any{alSym("-"), alSym("slen"), 32}},
										[]any{
											alSym("hm"),
											alSym("ptr"),
											[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_simd_hmask"}}},
										},
										[]any{
											alSym("v"),
											[]any{alSym("vec"), alSym("i8"), 32},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("sp"), alSym("last")},
										},
										[]any{
											alSym("m"),
											alSym("i64"),
											[]any{
												alSym("and"),
												[]any{alSym("xor"), []any{alSym("vmask"), alSym("$x2")}, alSym("all")},
												[]any{
													alSym("load"),
													alSym("i64"),
													alSym("hm"),
													[]any{alSym("shl"), []any{alSym("-"), alSym("pos"), alSym("last")}, 3},
												},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("m"), 0},
										[]any{
											alSym("progn"),
											[]any{alSym("vzeroupper")},
											[]any{
												alSym("ret"),
												[]any{
													alSym("fix-word"),
													[]any{alSym("shl"), []any{alSym("+"), alSym("last"), []any{alSym("ctz"), alSym("m")}}, 3},
												},
											},
										},
									},
								},
							},
							[]any{alSym("vzeroupper")},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
						},
					},
					[]any{alSym("windows"), alSym("$x3")},
					[]any{alSym("aarch64"), alSym("$x4")},
					[]any{alSym("portable"), []any{alSym("ret"), []any{nil}}},
				},
			},
		},
		[]any{alSym("$x0"), alSym("$x1"), alSym("$x2"), alSym("$x3"), alSym("$x4")},
		[]any{
			xaAirRtW1dWsPred(alSym("v0")),
			xaAirRtW1dWsPred(alSym("v1")),
			wp,
			xaAirRtW1dSkipWs16bArm(
				xaAirRtTmplS1(
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("v"),
								[]any{alSym("vec"), alSym("i8"), 16},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("cur"), 0},
							},
							[]any{alSym("m"), alSym("i64"), []any{alSym("xor"), []any{alSym("vmask"), alSym("$x0")}, 65535}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("m"), 0},
							[]any{
								alSym("ret"),
								[]any{
									alSym("fix-word"),
									[]any{alSym("shl"), []any{alSym("+"), alSym("pos"), []any{alSym("ctz"), alSym("m")}}, 3},
								},
							},
						},
					},
					alSym("$x0"),
					wp,
				),
			),
			xaAirRtW1dSkipWs16bArm(
				xaAirRtTmplS1(
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("v"),
								[]any{alSym("vec"), alSym("i8"), 16},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("cur"), 0},
							},
							[]any{alSym("w"), []any{alSym("vec"), alSym("i8"), 16}, alSym("$x0")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("vred"), alSym("max"), alSym("w")}, 0},
							[]any{
								alSym("ret"),
								[]any{
									alSym("fix-word"),
									[]any{
										alSym("shl"),
										[]any{
											alSym("+"),
											alSym("pos"),
											[]any{alSym("ctz"), []any{alSym("xor"), []any{alSym("vmask"), alSym("w")}, 65535}},
										},
										3,
									},
								},
							},
						},
					},
					alSym("$x0"),
					wp,
				),
			),
		},
	)
}

// Builds the candidate bitmask LUT confirmation loop for `rt_w1x_scan_atom_avx`.
// local
func xaAirRtW1dAtomConfirm(mvar any, baseExpr any, vzP any) any {
	return xaAirRtTmplS3(
		[]any{
			alSym("while"),
			[]any{alSym("!="), alSym("$x0"), 0},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("idx"),
						alSym("i64"),
						[]any{alSym("+"), alSym("$x1"), []any{alSym("ctz"), alSym("$x0")}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("zext"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i8"),
								alSym("lut"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("idx")}},
							},
						},
						0,
					},
					alSym("$x2"),
				},
				[]any{
					alSym("set!"),
					alSym("$x0"),
					[]any{alSym("and"), alSym("$x0"), []any{alSym("-"), alSym("$x0"), 1}},
				},
			},
		},
		[]any{alSym("$x0"), alSym("$x1"), alSym("$x2")},
		mvar,
		baseExpr,
		func() any {
			if alTruthy(vzP) {
				return []any{
					alSym("progn"),
					[]any{alSym("vzeroupper")},
					[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("idx"), 3}}},
				}
			} else {
				return []any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("idx"), 3}}}
			}
		}(),
	)
}

// Builds the shared 16-byte Windows SSE2 / AArch64 NEON arm of `rt_w1x_scan_atom_avx`.
// local
func xaAirRtW1dScanAtom16bArm(loopBody any) any {
	cls := []any{
		alSym("vor"),
		[]any{alSym("vor"), []any{alSym("vadd"), alSym("v"), alSym("k211")}, alSym("v")},
		[]any{
			alSym("vor"),
			[]any{alSym("veq"), alSym("v"), alSym("k59")},
			[]any{alSym("veq"), alSym("v"), alSym("k96")},
		},
	}
	return xaAirRtTmplS3(
		[]any{
			alSym("let*"),
			[]any{
				[]any{
					alSym("ak"),
					alSym("ptr"),
					[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_simd_atom_k"}}},
				},
				[]any{
					alSym("k211"),
					[]any{alSym("vec"), alSym("i8"), 16},
					[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("ak"), 0},
				},
				[]any{
					alSym("k59"),
					[]any{alSym("vec"), alSym("i8"), 16},
					[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("ak"), 32},
				},
				[]any{
					alSym("k96"),
					[]any{alSym("vec"), alSym("i8"), 16},
					[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("ak"), 64},
				},
				[]any{
					alSym("lut"),
					alSym("ptr"),
					[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_lut_delim"}}},
				},
			},
			[]any{
				alSym("while"),
				[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 16}, alSym("slen")},
				alSym("$x0"),
				[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 16}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("<"), alSym("pos"), alSym("slen")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("last"), alSym("i64"), []any{alSym("-"), alSym("slen"), 16}},
						[]any{
							alSym("v"),
							[]any{alSym("vec"), alSym("i8"), 16},
							[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("last")},
						},
						[]any{
							alSym("hm"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_simd_hmask"}}},
						},
						[]any{
							alSym("m"),
							alSym("i64"),
							[]any{
								alSym("and"),
								[]any{alSym("vmask"), alSym("$x1")},
								[]any{
									alSym("load"),
									alSym("i64"),
									alSym("hm"),
									[]any{alSym("shl"), []any{alSym("-"), alSym("pos"), alSym("last")}, 3},
								},
							},
						},
					},
					alSym("$x2"),
				},
			},
			[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
		},
		[]any{alSym("$x0"), alSym("$x1"), alSym("$x2")},
		loopBody,
		cls,
		xaAirRtW1dAtomConfirm(alSym("m"), alSym("last"), nil),
	)
}

// Part 9 of the register-resident SIMD kernel bundle: `rt_w1x_scan_atom_avx`.
// local
func xaAirRtW1dSimdPart09() any {
	cls16 := []any{
		alSym("vor"),
		[]any{alSym("vor"), []any{alSym("vadd"), alSym("v"), alSym("k211")}, alSym("v")},
		[]any{
			alSym("vor"),
			[]any{alSym("veq"), alSym("v"), alSym("k59")},
			[]any{alSym("veq"), alSym("v"), alSym("k96")},
		},
	}
	return xaAirRtTmplSubst(
		[]any{
			[]any{
				alSym("routine"),
				"rt_w1x_scan_atom_avx",
				[]any{
					[]any{alSym("sp"), alSym("ptr")},
					[]any{alSym("pos"), alSym("i64")},
					[]any{alSym("slen"), alSym("i64")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("impl"),
					[]any{
						alSym("x86-64"),
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("ak"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_simd_atom_k"}}},
								},
								[]any{alSym("c45"), alSym("i64"), []any{alSym("or"), 45, []any{alSym("and"), alSym("pos"), 0}}},
								[]any{
									alSym("k45"),
									[]any{alSym("vec"), alSym("i8"), 32},
									[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i8"), 32}, alSym("c45")},
								},
								[]any{
									alSym("k59"),
									[]any{alSym("vec"), alSym("i8"), 32},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("ak"), 32},
								},
								[]any{
									alSym("k96"),
									[]any{alSym("vec"), alSym("i8"), 32},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("ak"), 64},
								},
								[]any{
									alSym("lut"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_lut_delim"}}},
								},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 64}, alSym("slen")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("v0"),
											[]any{alSym("vec"), alSym("i8"), 32},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("sp"), alSym("pos")},
										},
										[]any{
											alSym("v1"),
											[]any{alSym("vec"), alSym("i8"), 32},
											[]any{
												alSym("vload"),
												[]any{alSym("vec"), alSym("i8"), 32},
												alSym("sp"),
												[]any{alSym("+"), alSym("pos"), 32},
											},
										},
										[]any{
											alSym("a0"),
											[]any{alSym("vec"), alSym("i8"), 32},
											[]any{
												alSym("vor"),
												[]any{alSym("vgt"), alSym("k45"), alSym("v0")},
												[]any{
													alSym("vor"),
													[]any{alSym("veq"), alSym("v0"), alSym("k59")},
													[]any{alSym("veq"), alSym("v0"), alSym("k96")},
												},
											},
										},
										[]any{
											alSym("a1"),
											[]any{alSym("vec"), alSym("i8"), 32},
											[]any{
												alSym("vor"),
												[]any{alSym("vgt"), alSym("k45"), alSym("v1")},
												[]any{
													alSym("vor"),
													[]any{alSym("veq"), alSym("v1"), alSym("k59")},
													[]any{alSym("veq"), alSym("v1"), alSym("k96")},
												},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("vmask"), []any{alSym("vor"), alSym("a0"), alSym("a1")}}, 0},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("m0"), alSym("i64"), []any{alSym("vmask"), alSym("a0")}}},
											alSym("$x0"),
											[]any{
												alSym("let"),
												[]any{[]any{alSym("m1"), alSym("i64"), []any{alSym("vmask"), alSym("a1")}}},
												alSym("$x1"),
											},
										},
									},
								},
								[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 64}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 32}, alSym("slen")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("v"),
											[]any{alSym("vec"), alSym("i8"), 32},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("sp"), alSym("pos")},
										},
										[]any{
											alSym("m"),
											alSym("i64"),
											[]any{
												alSym("vmask"),
												[]any{
													alSym("vor"),
													[]any{alSym("vgt"), alSym("k45"), alSym("v")},
													[]any{
														alSym("vor"),
														[]any{alSym("veq"), alSym("v"), alSym("k59")},
														[]any{alSym("veq"), alSym("v"), alSym("k96")},
													},
												},
											},
										},
									},
									alSym("$x2"),
									[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 32}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("pos"), alSym("slen")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("last"), alSym("i64"), []any{alSym("-"), alSym("slen"), 32}},
										[]any{
											alSym("v"),
											[]any{alSym("vec"), alSym("i8"), 32},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("sp"), alSym("last")},
										},
										[]any{
											alSym("hm"),
											alSym("ptr"),
											[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_simd_hmask"}}},
										},
										[]any{
											alSym("m"),
											alSym("i64"),
											[]any{
												alSym("and"),
												[]any{
													alSym("vmask"),
													[]any{
														alSym("vor"),
														[]any{alSym("vgt"), alSym("k45"), alSym("v")},
														[]any{
															alSym("vor"),
															[]any{alSym("veq"), alSym("v"), alSym("k59")},
															[]any{alSym("veq"), alSym("v"), alSym("k96")},
														},
													},
												},
												[]any{
													alSym("load"),
													alSym("i64"),
													alSym("hm"),
													[]any{alSym("shl"), []any{alSym("-"), alSym("pos"), alSym("last")}, 3},
												},
											},
										},
									},
									alSym("$x3"),
								},
							},
							[]any{alSym("vzeroupper")},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
						},
					},
					[]any{alSym("windows"), alSym("$x4")},
					[]any{alSym("aarch64"), alSym("$x5")},
					[]any{alSym("portable"), []any{alSym("ret"), []any{nil}}},
				},
			},
		},
		[]any{alSym("$x0"), alSym("$x1"), alSym("$x2"), alSym("$x3"), alSym("$x4"), alSym("$x5")},
		[]any{
			xaAirRtW1dAtomConfirm(alSym("m0"), alSym("pos"), true),
			xaAirRtW1dAtomConfirm(alSym("m1"), []any{alSym("+"), alSym("pos"), 32}, true),
			xaAirRtW1dAtomConfirm(alSym("m"), alSym("pos"), true),
			xaAirRtW1dAtomConfirm(alSym("m"), alSym("last"), true),
			xaAirRtW1dScanAtom16bArm(
				xaAirRtTmplS2(
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("v"),
								[]any{alSym("vec"), alSym("i8"), 16},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("pos")},
							},
							[]any{alSym("m"), alSym("i64"), []any{alSym("vmask"), alSym("$x0")}},
						},
						alSym("$x1"),
					},
					[]any{alSym("$x0"), alSym("$x1")},
					cls16,
					xaAirRtW1dAtomConfirm(alSym("m"), alSym("pos"), nil),
				),
			),
			xaAirRtW1dScanAtom16bArm(
				xaAirRtTmplS2(
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("v"),
								[]any{alSym("vec"), alSym("i8"), 16},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("pos")},
							},
							[]any{alSym("acc"), []any{alSym("vec"), alSym("i8"), 16}, alSym("$x0")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), []any{alSym("vred"), alSym("min"), alSym("acc")}, 0},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("m"), alSym("i64"), []any{alSym("vmask"), alSym("acc")}}},
								alSym("$x1"),
							},
						},
					},
					[]any{alSym("$x0"), alSym("$x1")},
					cls16,
					xaAirRtW1dAtomConfirm(alSym("m"), alSym("pos"), nil),
				),
			),
		},
	)
}

// Returns the register-resident SIMD kernels behind the f64/f32/i32/u8 vector primitives and byte scans. Each keeps the
// exact lane grouping and reduction order of its portable caller, so results are
// bit-identical; 256-bit (AVX2) regions end in a single vzeroupper. AArch64 mirrors the AVX2+FMA order
// (rt_has_avx2_fma = 1): the `_avx` routines carry 128-bit NEON arms of the same order and the 16-byte SSE2 bodies
// double as NEON arms (xa-air-rt-w1d-a64-shared). Only the x86-64 and aarch64 arms of the callers' `impl` forms reach
// them, so their portable arms are unreachable stubs.
// AVX2 range-filter count & write kernels for i32-vec (8/16 lanes per iter via vpcmpgtd + vmovmskps).
// local
func xaAirRtW1dSimdFilterI32() any {
	return []any{[]any{
		alSym("routine"),
		"rt_w1x_i32_filter_count_avx",
		[]any{
			[]any{alSym("vp"), alSym("ptr")},
			[]any{alSym("lo"), alSym("i64")},
			[]any{alSym("hi"), alSym("i64")},
			[]any{alSym("mn"), alSym("i64")},
			[]any{alSym("mx"), alSym("i64")},
		},
		alSym("->"),
		[]any{alSym("i64")},
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("impl"),
			[]any{
				alSym("x86-64"),
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("vmn"),
							[]any{alSym("vec"), alSym("i32"), 8},
							[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i32"), 8}, alSym("mn")},
						},
						[]any{
							alSym("vmx"),
							[]any{alSym("vec"), alSym("i32"), 8},
							[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i32"), 8}, alSym("mx")},
						},
						[]any{
							alSym("cur"),
							alSym("ptr"),
							[]any{alSym("ptr+"), alSym("vp"), []any{alSym("shl"), alSym("lo"), 2}},
						},
						[]any{alSym("i"), alSym("i64"), alSym("lo")},
						[]any{alSym("lim16"), alSym("i64"), []any{alSym("-"), alSym("hi"), 15}},
						[]any{alSym("k"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("lim16")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("x0"),
									[]any{alSym("vec"), alSym("i32"), 8},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 8}, alSym("cur"), 0},
								},
								[]any{
									alSym("x1"),
									[]any{alSym("vec"), alSym("i32"), 8},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 8}, alSym("cur"), 32},
								},
								[]any{
									alSym("m0"),
									alSym("i64"),
									[]any{
										alSym("xor"),
										[]any{
											alSym("vmask"),
											[]any{
												alSym("vor"),
												[]any{alSym("vgt"), alSym("vmn"), alSym("x0")},
												[]any{alSym("vgt"), alSym("x0"), alSym("vmx")},
											},
										},
										255,
									},
								},
								[]any{
									alSym("m1"),
									alSym("i64"),
									[]any{
										alSym("xor"),
										[]any{
											alSym("vmask"),
											[]any{
												alSym("vor"),
												[]any{alSym("vgt"), alSym("vmn"), alSym("x1")},
												[]any{alSym("vgt"), alSym("x1"), alSym("vmx")},
											},
										},
										255,
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("k"),
								[]any{
									alSym("+"),
									alSym("k"),
									[]any{alSym("popcnt"), []any{alSym("or"), alSym("m0"), []any{alSym("shl"), alSym("m1"), 8}}},
								},
							},
							[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 64}},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 16}},
						},
					},
					[]any{alSym("vzeroupper")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("span"), alSym("i64"), []any{alSym("-"), alSym("mx"), alSym("mn")}}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("hi")},
							[]any{
								alSym("set!"),
								alSym("k"),
								[]any{
									alSym("+"),
									alSym("k"),
									[]any{
										alSym("select"),
										[]any{
											alSym("u<="),
											[]any{
												alSym("-"),
												[]any{
													alSym("sext"),
													alSym("i64"),
													[]any{alSym("loadx"), alSym("i32"), alSym("vp"), alSym("i"), 4, 0},
												},
												alSym("mn"),
											},
											alSym("span"),
										},
										1,
										0,
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{alSym("ret"), alSym("k")},
				},
			},
			[]any{
				alSym("aarch64"),
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("vmn"),
							[]any{alSym("vec"), alSym("i32"), 4},
							[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i32"), 4}, alSym("mn")},
						},
						[]any{
							alSym("vmx"),
							[]any{alSym("vec"), alSym("i32"), 4},
							[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i32"), 4}, alSym("mx")},
						},
						[]any{
							alSym("cur"),
							alSym("ptr"),
							[]any{alSym("ptr+"), alSym("vp"), []any{alSym("shl"), alSym("lo"), 2}},
						},
						[]any{alSym("i"), alSym("i64"), alSym("lo")},
						[]any{alSym("lim8"), alSym("i64"), []any{alSym("-"), alSym("hi"), 7}},
						[]any{alSym("k"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("lim8")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("x0"),
									[]any{alSym("vec"), alSym("i32"), 4},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 4}, alSym("cur"), 0},
								},
								[]any{
									alSym("x1"),
									[]any{alSym("vec"), alSym("i32"), 4},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 4}, alSym("cur"), 16},
								},
								[]any{
									alSym("m0"),
									alSym("i64"),
									[]any{
										alSym("xor"),
										[]any{
											alSym("vmask"),
											[]any{
												alSym("vor"),
												[]any{alSym("vgt"), alSym("vmn"), alSym("x0")},
												[]any{alSym("vgt"), alSym("x0"), alSym("vmx")},
											},
										},
										15,
									},
								},
								[]any{
									alSym("m1"),
									alSym("i64"),
									[]any{
										alSym("xor"),
										[]any{
											alSym("vmask"),
											[]any{
												alSym("vor"),
												[]any{alSym("vgt"), alSym("vmn"), alSym("x1")},
												[]any{alSym("vgt"), alSym("x1"), alSym("vmx")},
											},
										},
										15,
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("k"),
								[]any{
									alSym("+"),
									alSym("k"),
									[]any{alSym("popcnt"), []any{alSym("or"), alSym("m0"), []any{alSym("shl"), alSym("m1"), 4}}},
								},
							},
							[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 32}},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("span"), alSym("i64"), []any{alSym("-"), alSym("mx"), alSym("mn")}}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("hi")},
							[]any{
								alSym("set!"),
								alSym("k"),
								[]any{
									alSym("+"),
									alSym("k"),
									[]any{
										alSym("select"),
										[]any{
											alSym("u<="),
											[]any{
												alSym("-"),
												[]any{
													alSym("sext"),
													alSym("i64"),
													[]any{alSym("loadx"), alSym("i32"), alSym("vp"), alSym("i"), 4, 0},
												},
												alSym("mn"),
											},
											alSym("span"),
										},
										1,
										0,
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{alSym("ret"), alSym("k")},
				},
			},
			[]any{alSym("portable"), []any{alSym("ret"), 0}},
		},
	}, []any{alSym("routine"), "rt_w1x_i32_filter_write_avx", []any{
		[]any{alSym("vp"), alSym("ptr")},
		[]any{alSym("dst"), alSym("ptr")},
		[]any{alSym("lo"), alSym("i64")},
		[]any{alSym("hi"), alSym("i64")},
		[]any{alSym("mn"), alSym("i64")},
		[]any{alSym("mx"), alSym("i64")},
		[]any{alSym("k_lim"), alSym("i64")},
	}, alSym("->"), []any{alSym("i64")}, []any{alSym("attrs"), alSym("noguard")}, []any{
		alSym("impl"),
		[]any{
			alSym("x86-64"),
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("vmn"),
						[]any{alSym("vec"), alSym("i32"), 8},
						[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i32"), 8}, alSym("mn")},
					},
					[]any{
						alSym("vmx"),
						[]any{alSym("vec"), alSym("i32"), 8},
						[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i32"), 8}, alSym("mx")},
					},
					[]any{
						alSym("lut"),
						alSym("i64"),
						[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_mask8_idx"}},
					},
					[]any{
						alSym("cur"),
						alSym("ptr"),
						[]any{alSym("ptr+"), alSym("vp"), []any{alSym("shl"), alSym("lo"), 2}},
					},
					[]any{alSym("i"), alSym("i64"), alSym("lo")},
					[]any{alSym("lim8"), alSym("i64"), []any{alSym("-"), alSym("hi"), 7}},
					[]any{alSym("k"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("lim8")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("x0"),
								[]any{alSym("vec"), alSym("i32"), 8},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 8}, alSym("cur"), 0},
							},
							[]any{
								alSym("m"),
								alSym("i64"),
								[]any{
									alSym("xor"),
									[]any{
										alSym("vmask"),
										[]any{
											alSym("vor"),
											[]any{alSym("vgt"), alSym("vmn"), alSym("x0")},
											[]any{alSym("vgt"), alSym("x0"), alSym("vmx")},
										},
									},
									255,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("m"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("cnt"), alSym("i64"), []any{alSym("popcnt"), alSym("m")}},
									[]any{
										alSym("w"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("lut"), []any{alSym("shl"), alSym("m"), 3}}},
											0,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u<="), []any{alSym("+"), alSym("k"), 8}, alSym("k_lim")},
									[]any{
										alSym("progn"),
										[]any{
											alSym("storex"),
											alSym("i32"),
											alSym("dst"),
											alSym("k"),
											4,
											0,
											[]any{
												alSym("trunc"),
												alSym("i32"),
												[]any{alSym("+"), alSym("i"), []any{alSym("and"), alSym("w"), 7}},
											},
										},
										[]any{
											alSym("storex"),
											alSym("i32"),
											alSym("dst"),
											alSym("k"),
											4,
											4,
											[]any{
												alSym("trunc"),
												alSym("i32"),
												[]any{alSym("+"), alSym("i"), []any{alSym("and"), []any{alSym("shr"), alSym("w"), 8}, 7}},
											},
										},
										[]any{
											alSym("storex"),
											alSym("i32"),
											alSym("dst"),
											alSym("k"),
											4,
											8,
											[]any{
												alSym("trunc"),
												alSym("i32"),
												[]any{alSym("+"), alSym("i"), []any{alSym("and"), []any{alSym("shr"), alSym("w"), 16}, 7}},
											},
										},
										[]any{
											alSym("storex"),
											alSym("i32"),
											alSym("dst"),
											alSym("k"),
											4,
											12,
											[]any{
												alSym("trunc"),
												alSym("i32"),
												[]any{alSym("+"), alSym("i"), []any{alSym("and"), []any{alSym("shr"), alSym("w"), 24}, 7}},
											},
										},
										[]any{
											alSym("storex"),
											alSym("i32"),
											alSym("dst"),
											alSym("k"),
											4,
											16,
											[]any{
												alSym("trunc"),
												alSym("i32"),
												[]any{alSym("+"), alSym("i"), []any{alSym("and"), []any{alSym("shr"), alSym("w"), 32}, 7}},
											},
										},
										[]any{
											alSym("storex"),
											alSym("i32"),
											alSym("dst"),
											alSym("k"),
											4,
											20,
											[]any{
												alSym("trunc"),
												alSym("i32"),
												[]any{alSym("+"), alSym("i"), []any{alSym("and"), []any{alSym("shr"), alSym("w"), 40}, 7}},
											},
										},
										[]any{
											alSym("storex"),
											alSym("i32"),
											alSym("dst"),
											alSym("k"),
											4,
											24,
											[]any{
												alSym("trunc"),
												alSym("i32"),
												[]any{alSym("+"), alSym("i"), []any{alSym("and"), []any{alSym("shr"), alSym("w"), 48}, 7}},
											},
										},
										[]any{
											alSym("storex"),
											alSym("i32"),
											alSym("dst"),
											alSym("k"),
											4,
											28,
											[]any{
												alSym("trunc"),
												alSym("i32"),
												[]any{alSym("+"), alSym("i"), []any{alSym("and"), []any{alSym("shr"), alSym("w"), 56}, 7}},
											},
										},
										[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), alSym("cnt")}},
									},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("rem"), alSym("i64"), alSym("cnt")}},
										[]any{
											alSym("while"),
											[]any{alSym(">"), alSym("rem"), 0},
											[]any{
												alSym("storex"),
												alSym("i32"),
												alSym("dst"),
												alSym("k"),
												4,
												0,
												[]any{
													alSym("trunc"),
													alSym("i32"),
													[]any{alSym("+"), alSym("i"), []any{alSym("and"), alSym("w"), 7}},
												},
											},
											[]any{alSym("set!"), alSym("w"), []any{alSym("shr"), alSym("w"), 8}},
											[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
											[]any{alSym("set!"), alSym("rem"), []any{alSym("-"), alSym("rem"), 1}},
										},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 32}},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
					},
				},
				[]any{alSym("vzeroupper")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("span"), alSym("i64"), []any{alSym("-"), alSym("mx"), alSym("mn")}}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("hi")},
						[]any{
							alSym("if"),
							[]any{
								alSym("u<="),
								[]any{
									alSym("-"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("loadx"), alSym("i32"), alSym("vp"), alSym("i"), 4, 0},
									},
									alSym("mn"),
								},
								alSym("span"),
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("storex"),
									alSym("i32"),
									alSym("dst"),
									alSym("k"),
									4,
									0,
									[]any{alSym("trunc"), alSym("i32"), alSym("i")},
								},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{alSym("ret"), alSym("k")},
			},
		},
		[]any{
			alSym("aarch64"),
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("vmn"),
						[]any{alSym("vec"), alSym("i32"), 4},
						[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i32"), 4}, alSym("mn")},
					},
					[]any{
						alSym("vmx"),
						[]any{alSym("vec"), alSym("i32"), 4},
						[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i32"), 4}, alSym("mx")},
					},
					[]any{
						alSym("lut"),
						alSym("i64"),
						[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_mask8_idx"}},
					},
					[]any{
						alSym("cur"),
						alSym("ptr"),
						[]any{alSym("ptr+"), alSym("vp"), []any{alSym("shl"), alSym("lo"), 2}},
					},
					[]any{alSym("i"), alSym("i64"), alSym("lo")},
					[]any{alSym("lim8"), alSym("i64"), []any{alSym("-"), alSym("hi"), 7}},
					[]any{alSym("k"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("lim8")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("x0"),
								[]any{alSym("vec"), alSym("i32"), 4},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 4}, alSym("cur"), 0},
							},
							[]any{
								alSym("x1"),
								[]any{alSym("vec"), alSym("i32"), 4},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 4}, alSym("cur"), 16},
							},
							[]any{
								alSym("m0"),
								alSym("i64"),
								[]any{
									alSym("xor"),
									[]any{
										alSym("vmask"),
										[]any{
											alSym("vor"),
											[]any{alSym("vgt"), alSym("vmn"), alSym("x0")},
											[]any{alSym("vgt"), alSym("x0"), alSym("vmx")},
										},
									},
									15,
								},
							},
							[]any{
								alSym("m1"),
								alSym("i64"),
								[]any{
									alSym("xor"),
									[]any{
										alSym("vmask"),
										[]any{
											alSym("vor"),
											[]any{alSym("vgt"), alSym("vmn"), alSym("x1")},
											[]any{alSym("vgt"), alSym("x1"), alSym("vmx")},
										},
									},
									15,
								},
							},
							[]any{
								alSym("m"),
								alSym("i64"),
								[]any{alSym("or"), alSym("m0"), []any{alSym("shl"), alSym("m1"), 4}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("m"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("cnt"), alSym("i64"), []any{alSym("popcnt"), alSym("m")}},
									[]any{
										alSym("w"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("lut"), []any{alSym("shl"), alSym("m"), 3}}},
											0,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("u<="), []any{alSym("+"), alSym("k"), 8}, alSym("k_lim")},
									[]any{
										alSym("progn"),
										[]any{
											alSym("storex"),
											alSym("i32"),
											alSym("dst"),
											alSym("k"),
											4,
											0,
											[]any{
												alSym("trunc"),
												alSym("i32"),
												[]any{alSym("+"), alSym("i"), []any{alSym("and"), alSym("w"), 7}},
											},
										},
										[]any{
											alSym("storex"),
											alSym("i32"),
											alSym("dst"),
											alSym("k"),
											4,
											4,
											[]any{
												alSym("trunc"),
												alSym("i32"),
												[]any{alSym("+"), alSym("i"), []any{alSym("and"), []any{alSym("shr"), alSym("w"), 8}, 7}},
											},
										},
										[]any{
											alSym("storex"),
											alSym("i32"),
											alSym("dst"),
											alSym("k"),
											4,
											8,
											[]any{
												alSym("trunc"),
												alSym("i32"),
												[]any{alSym("+"), alSym("i"), []any{alSym("and"), []any{alSym("shr"), alSym("w"), 16}, 7}},
											},
										},
										[]any{
											alSym("storex"),
											alSym("i32"),
											alSym("dst"),
											alSym("k"),
											4,
											12,
											[]any{
												alSym("trunc"),
												alSym("i32"),
												[]any{alSym("+"), alSym("i"), []any{alSym("and"), []any{alSym("shr"), alSym("w"), 24}, 7}},
											},
										},
										[]any{
											alSym("storex"),
											alSym("i32"),
											alSym("dst"),
											alSym("k"),
											4,
											16,
											[]any{
												alSym("trunc"),
												alSym("i32"),
												[]any{alSym("+"), alSym("i"), []any{alSym("and"), []any{alSym("shr"), alSym("w"), 32}, 7}},
											},
										},
										[]any{
											alSym("storex"),
											alSym("i32"),
											alSym("dst"),
											alSym("k"),
											4,
											20,
											[]any{
												alSym("trunc"),
												alSym("i32"),
												[]any{alSym("+"), alSym("i"), []any{alSym("and"), []any{alSym("shr"), alSym("w"), 40}, 7}},
											},
										},
										[]any{
											alSym("storex"),
											alSym("i32"),
											alSym("dst"),
											alSym("k"),
											4,
											24,
											[]any{
												alSym("trunc"),
												alSym("i32"),
												[]any{alSym("+"), alSym("i"), []any{alSym("and"), []any{alSym("shr"), alSym("w"), 48}, 7}},
											},
										},
										[]any{
											alSym("storex"),
											alSym("i32"),
											alSym("dst"),
											alSym("k"),
											4,
											28,
											[]any{
												alSym("trunc"),
												alSym("i32"),
												[]any{alSym("+"), alSym("i"), []any{alSym("and"), []any{alSym("shr"), alSym("w"), 56}, 7}},
											},
										},
										[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), alSym("cnt")}},
									},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("rem"), alSym("i64"), alSym("cnt")}},
										[]any{
											alSym("while"),
											[]any{alSym(">"), alSym("rem"), 0},
											[]any{
												alSym("storex"),
												alSym("i32"),
												alSym("dst"),
												alSym("k"),
												4,
												0,
												[]any{
													alSym("trunc"),
													alSym("i32"),
													[]any{alSym("+"), alSym("i"), []any{alSym("and"), alSym("w"), 7}},
												},
											},
											[]any{alSym("set!"), alSym("w"), []any{alSym("shr"), alSym("w"), 8}},
											[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
											[]any{alSym("set!"), alSym("rem"), []any{alSym("-"), alSym("rem"), 1}},
										},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 32}},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("span"), alSym("i64"), []any{alSym("-"), alSym("mx"), alSym("mn")}}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("hi")},
						[]any{
							alSym("if"),
							[]any{
								alSym("u<="),
								[]any{
									alSym("-"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("loadx"), alSym("i32"), alSym("vp"), alSym("i"), 4, 0},
									},
									alSym("mn"),
								},
								alSym("span"),
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("storex"),
									alSym("i32"),
									alSym("dst"),
									alSym("k"),
									4,
									0,
									[]any{alSym("trunc"), alSym("i32"), alSym("i")},
								},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{alSym("ret"), alSym("k")},
			},
		},
		[]any{alSym("portable"), []any{alSym("ret"), 0}},
	}}}
}

// AVX2 32B/iter unsigned lexicographic byte comparator kernel for rt_w1d_cmp_bytes (returns -1/0/1).
// local
func xaAirRtW1dSimdCmpBytes() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1x_cmp_bytes_avx",
			[]any{
				[]any{alSym("pa"), alSym("ptr")},
				[]any{alSym("pb"), alSym("ptr")},
				[]any{alSym("lim"), alSym("i64")},
				[]any{alSym("tie"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("let"),
						[]any{[]any{alSym("i"), alSym("i64"), 0}},
						[]any{
							alSym("while"),
							[]any{alSym("<="), []any{alSym("+"), alSym("i"), 32}, alSym("lim")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("m"),
										alSym("i64"),
										[]any{
											alSym("vmask"),
											[]any{
												alSym("veq"),
												[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("pa"), alSym("i")},
												[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("pb"), alSym("i")},
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("m"), 4294967295},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("k"),
												alSym("i64"),
												[]any{alSym("+"), alSym("i"), []any{alSym("ctz"), []any{alSym("xor"), alSym("m"), 4294967295}}},
											},
										},
										[]any{alSym("vzeroupper")},
										[]any{
											alSym("ret"),
											[]any{
												alSym("select"),
												[]any{
													alSym("<"),
													[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("pa"), alSym("k")}},
													[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("pb"), alSym("k")}},
												},
												-1,
												1,
											},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 32}},
						},
						[]any{alSym("vzeroupper")},
						[]any{
							alSym("if"),
							[]any{alSym("<="), []any{alSym("+"), alSym("i"), 16}, alSym("lim")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("m"),
										alSym("i64"),
										[]any{
											alSym("vmask"),
											[]any{
												alSym("veq"),
												[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("pa"), alSym("i")},
												[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("pb"), alSym("i")},
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("m"), 65535},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("k"),
												alSym("i64"),
												[]any{alSym("+"), alSym("i"), []any{alSym("ctz"), []any{alSym("xor"), alSym("m"), 65535}}},
											},
										},
										[]any{
											alSym("ret"),
											[]any{
												alSym("select"),
												[]any{
													alSym("<"),
													[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("pa"), alSym("k")}},
													[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("pb"), alSym("k")}},
												},
												-1,
												1,
											},
										},
									},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 16}},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<="), []any{alSym("+"), alSym("i"), 8}, alSym("lim")},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("wa"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pa"), alSym("i")}},
									[]any{alSym("wb"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pb"), alSym("i")}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("wa"), alSym("wb")},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("k"),
												alSym("i64"),
												[]any{
													alSym("+"),
													alSym("i"),
													[]any{alSym("shr"), []any{alSym("ctz"), []any{alSym("xor"), alSym("wa"), alSym("wb")}}, 3},
												},
											},
										},
										[]any{
											alSym("ret"),
											[]any{
												alSym("select"),
												[]any{
													alSym("<"),
													[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("pa"), alSym("k")}},
													[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("pb"), alSym("k")}},
												},
												-1,
												1,
											},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("lim")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("ca"),
										alSym("i64"),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("pa"), alSym("i")}},
									},
									[]any{
										alSym("cb"),
										alSym("i64"),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("pb"), alSym("i")}},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("ca"), alSym("cb")},
									[]any{alSym("ret"), []any{alSym("select"), []any{alSym("<"), alSym("ca"), alSym("cb")}, -1, 1}},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{alSym("ret"), alSym("tie")},
					},
				},
				[]any{alSym("portable"), []any{alSym("ret"), 0}},
			},
		},
	}
}

// Packed i32 range bitmask & f64 mul-add1 SIMD kernels (AVX2 + AArch64 NEON + x86-64 SSE2).
// local
func xaAirRtW1dSimdFilterI32b() any {
	return []any{[]any{alSym("routine"), "rt_w1x_i32_mask_range_avx", []any{
		[]any{alSym("vp"), alSym("ptr")},
		[]any{alSym("dst"), alSym("ptr")},
		[]any{alSym("lo"), alSym("i64")},
		[]any{alSym("hi"), alSym("i64")},
		[]any{alSym("mn"), alSym("i64")},
		[]any{alSym("mx"), alSym("i64")},
	}, alSym("->"), nil, []any{alSym("attrs"), alSym("noguard")}, []any{
		alSym("impl"),
		[]any{
			alSym("x86-64"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("vmn"),
						[]any{alSym("vec"), alSym("i32"), 8},
						[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i32"), 8}, alSym("mn")},
					},
					[]any{
						alSym("vmx"),
						[]any{alSym("vec"), alSym("i32"), 8},
						[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i32"), 8}, alSym("mx")},
					},
					[]any{
						alSym("cur"),
						alSym("ptr"),
						[]any{alSym("ptr+"), alSym("vp"), []any{alSym("shl"), alSym("lo"), 2}},
					},
					[]any{alSym("dp"), alSym("ptr"), alSym("dst")},
					[]any{alSym("n"), alSym("i64"), []any{alSym("-"), alSym("hi"), alSym("lo")}},
					[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), alSym("n"), 4}},
				},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("k"), 0},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("x0"),
								[]any{alSym("vec"), alSym("i32"), 8},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 8}, alSym("cur"), 0},
							},
							[]any{
								alSym("x1"),
								[]any{alSym("vec"), alSym("i32"), 8},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 8}, alSym("cur"), 32},
							},
							[]any{
								alSym("m0"),
								alSym("i64"),
								[]any{
									alSym("xor"),
									[]any{
										alSym("vmask"),
										[]any{
											alSym("vor"),
											[]any{alSym("vgt"), alSym("vmn"), alSym("x0")},
											[]any{alSym("vgt"), alSym("x0"), alSym("vmx")},
										},
									},
									255,
								},
							},
							[]any{
								alSym("m1"),
								alSym("i64"),
								[]any{
									alSym("xor"),
									[]any{
										alSym("vmask"),
										[]any{
											alSym("vor"),
											[]any{alSym("vgt"), alSym("vmn"), alSym("x1")},
											[]any{alSym("vgt"), alSym("x1"), alSym("vmx")},
										},
									},
									255,
								},
							},
						},
						[]any{
							alSym("store"),
							alSym("i8"),
							alSym("dp"),
							0,
							[]any{alSym("trunc"), alSym("i8"), alSym("m0")},
						},
						[]any{
							alSym("store"),
							alSym("i8"),
							alSym("dp"),
							1,
							[]any{alSym("trunc"), alSym("i8"), alSym("m1")},
						},
						[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 2}},
						[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 64}},
						[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
					},
				},
				[]any{alSym("vzeroupper")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("rem_b"), alSym("i64"), []any{alSym("and"), alSym("n"), -16}},
						[]any{alSym("span"), alSym("i64"), []any{alSym("-"), alSym("mx"), alSym("mn")}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("rem_b"), alSym("n")},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("b"), alSym("i64"), 0},
								[]any{alSym("bit"), alSym("i64"), 0},
								[]any{
									alSym("lim"),
									alSym("i64"),
									[]any{
										alSym("select"),
										[]any{alSym("<"), []any{alSym("+"), alSym("rem_b"), 8}, alSym("n")},
										[]any{alSym("+"), alSym("rem_b"), 8},
										alSym("n"),
									},
								},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), []any{alSym("+"), alSym("rem_b"), alSym("bit")}, alSym("lim")},
								[]any{
									alSym("if"),
									[]any{
										alSym("u<="),
										[]any{
											alSym("-"),
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{
													alSym("loadx"),
													alSym("i32"),
													alSym("vp"),
													[]any{alSym("+"), alSym("lo"), []any{alSym("+"), alSym("rem_b"), alSym("bit")}},
													4,
													0,
												},
											},
											alSym("mn"),
										},
										alSym("span"),
									},
									[]any{
										alSym("set!"),
										alSym("b"),
										[]any{alSym("or"), alSym("b"), []any{alSym("shl"), 1, alSym("bit")}},
									},
								},
								[]any{alSym("set!"), alSym("bit"), []any{alSym("+"), alSym("bit"), 1}},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								alSym("dp"),
								0,
								[]any{alSym("trunc"), alSym("i8"), alSym("b")},
							},
							[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 1}},
							[]any{alSym("set!"), alSym("rem_b"), []any{alSym("+"), alSym("rem_b"), 8}},
						},
					},
				},
			},
		},
		[]any{
			alSym("aarch64"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("vmn"),
						[]any{alSym("vec"), alSym("i32"), 4},
						[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i32"), 4}, alSym("mn")},
					},
					[]any{
						alSym("vmx"),
						[]any{alSym("vec"), alSym("i32"), 4},
						[]any{alSym("vbcast"), []any{alSym("vec"), alSym("i32"), 4}, alSym("mx")},
					},
					[]any{
						alSym("cur"),
						alSym("ptr"),
						[]any{alSym("ptr+"), alSym("vp"), []any{alSym("shl"), alSym("lo"), 2}},
					},
					[]any{alSym("dp"), alSym("ptr"), alSym("dst")},
					[]any{alSym("n"), alSym("i64"), []any{alSym("-"), alSym("hi"), alSym("lo")}},
					[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), alSym("n"), 3}},
				},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("k"), 0},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("x0"),
								[]any{alSym("vec"), alSym("i32"), 4},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 4}, alSym("cur"), 0},
							},
							[]any{
								alSym("x1"),
								[]any{alSym("vec"), alSym("i32"), 4},
								[]any{alSym("vload"), []any{alSym("vec"), alSym("i32"), 4}, alSym("cur"), 16},
							},
							[]any{
								alSym("m0"),
								alSym("i64"),
								[]any{
									alSym("xor"),
									[]any{
										alSym("vmask"),
										[]any{
											alSym("vor"),
											[]any{alSym("vgt"), alSym("vmn"), alSym("x0")},
											[]any{alSym("vgt"), alSym("x0"), alSym("vmx")},
										},
									},
									15,
								},
							},
							[]any{
								alSym("m1"),
								alSym("i64"),
								[]any{
									alSym("xor"),
									[]any{
										alSym("vmask"),
										[]any{
											alSym("vor"),
											[]any{alSym("vgt"), alSym("vmn"), alSym("x1")},
											[]any{alSym("vgt"), alSym("x1"), alSym("vmx")},
										},
									},
									15,
								},
							},
						},
						[]any{
							alSym("store"),
							alSym("i8"),
							alSym("dp"),
							0,
							[]any{
								alSym("trunc"),
								alSym("i8"),
								[]any{alSym("or"), alSym("m0"), []any{alSym("shl"), alSym("m1"), 4}},
							},
						},
						[]any{alSym("set!"), alSym("dp"), []any{alSym("ptr+"), alSym("dp"), 1}},
						[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 32}},
						[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("rem"), alSym("i64"), []any{alSym("and"), alSym("n"), -8}},
						[]any{alSym("span"), alSym("i64"), []any{alSym("-"), alSym("mx"), alSym("mn")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("rem"), alSym("n")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("b"), alSym("i64"), 0}, []any{alSym("bit"), alSym("i64"), 0}},
							[]any{
								alSym("while"),
								[]any{alSym("<"), []any{alSym("+"), alSym("rem"), alSym("bit")}, alSym("n")},
								[]any{
									alSym("if"),
									[]any{
										alSym("u<="),
										[]any{
											alSym("-"),
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{
													alSym("loadx"),
													alSym("i32"),
													alSym("vp"),
													[]any{alSym("+"), alSym("lo"), []any{alSym("+"), alSym("rem"), alSym("bit")}},
													4,
													0,
												},
											},
											alSym("mn"),
										},
										alSym("span"),
									},
									[]any{
										alSym("set!"),
										alSym("b"),
										[]any{alSym("or"), alSym("b"), []any{alSym("shl"), 1, alSym("bit")}},
									},
								},
								[]any{alSym("set!"), alSym("bit"), []any{alSym("+"), alSym("bit"), 1}},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								alSym("dp"),
								0,
								[]any{alSym("trunc"), alSym("i8"), alSym("b")},
							},
						},
					},
				},
			},
		},
		[]any{alSym("portable"), []any{alSym("ret")}},
	}}, []any{
		alSym("routine"),
		"rt_w1x_f64_mul_add1_avx",
		[]any{
			[]any{alSym("pa"), alSym("ptr")},
			[]any{alSym("pb"), alSym("ptr")},
			[]any{alSym("pd"), alSym("ptr")},
			[]any{alSym("n"), alSym("i64")},
			[]any{alSym("alpha"), alSym("f64")},
			[]any{alSym("one"), alSym("f64")},
		},
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("impl"),
			[]any{
				alSym("x86-64"),
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("va"),
							[]any{alSym("vec"), alSym("f64"), 4},
							[]any{alSym("vbcast"), []any{alSym("vec"), alSym("f64"), 4}, alSym("alpha")},
						},
						[]any{
							alSym("v1"),
							[]any{alSym("vec"), alSym("f64"), 4},
							[]any{alSym("vbcast"), []any{alSym("vec"), alSym("f64"), 4}, alSym("one")},
						},
						[]any{alSym("ca"), alSym("ptr"), alSym("pa")},
						[]any{alSym("cb"), alSym("ptr"), alSym("pb")},
						[]any{alSym("cd"), alSym("ptr"), alSym("pd")},
						[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), alSym("n"), 3}},
					},
					[]any{
						alSym("while"),
						[]any{alSym(">"), alSym("k"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("a0"),
									[]any{alSym("vec"), alSym("f64"), 4},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("ca"), 0},
								},
								[]any{
									alSym("a1"),
									[]any{alSym("vec"), alSym("f64"), 4},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("ca"), 32},
								},
								[]any{
									alSym("b0"),
									[]any{alSym("vec"), alSym("f64"), 4},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cb"), 0},
								},
								[]any{
									alSym("b1"),
									[]any{alSym("vec"), alSym("f64"), 4},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cb"), 32},
								},
							},
							[]any{
								alSym("vstore"),
								[]any{alSym("vec"), alSym("f64"), 4},
								alSym("cd"),
								0,
								[]any{
									alSym("vmul"),
									alSym("a0"),
									[]any{alSym("vadd"), alSym("v1"), []any{alSym("vmul"), alSym("va"), alSym("b0")}},
								},
							},
							[]any{
								alSym("vstore"),
								[]any{alSym("vec"), alSym("f64"), 4},
								alSym("cd"),
								32,
								[]any{
									alSym("vmul"),
									alSym("a1"),
									[]any{alSym("vadd"), alSym("v1"), []any{alSym("vmul"), alSym("va"), alSym("b1")}},
								},
							},
							[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 64}},
							[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 64}},
							[]any{alSym("set!"), alSym("cd"), []any{alSym("ptr+"), alSym("cd"), 64}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
					},
					[]any{alSym("vzeroupper")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("i"), alSym("i64"), []any{alSym("and"), alSym("n"), -8}}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("n")},
							[]any{
								alSym("storex"),
								alSym("f64"),
								alSym("pd"),
								alSym("i"),
								8,
								0,
								[]any{
									alSym("fmul"),
									[]any{alSym("loadx"), alSym("f64"), alSym("pa"), alSym("i"), 8, 0},
									[]any{
										alSym("fadd"),
										1.0,
										[]any{
											alSym("fmul"),
											alSym("alpha"),
											[]any{alSym("loadx"), alSym("f64"), alSym("pb"), alSym("i"), 8, 0},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
				},
			},
			[]any{alSym("portable"), []any{alSym("ret")}},
		},
	}, []any{
		alSym("routine"),
		"rt_w1x_f64_mul_add1_sse",
		[]any{
			[]any{alSym("pa"), alSym("ptr")},
			[]any{alSym("pb"), alSym("ptr")},
			[]any{alSym("pd"), alSym("ptr")},
			[]any{alSym("n"), alSym("i64")},
			[]any{alSym("alpha"), alSym("f64")},
			[]any{alSym("one"), alSym("f64")},
		},
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("impl"),
			[]any{
				alSym("x86-64"),
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("va"),
							[]any{alSym("vec"), alSym("f64"), 2},
							[]any{alSym("vbcast"), []any{alSym("vec"), alSym("f64"), 2}, alSym("alpha")},
						},
						[]any{
							alSym("v1"),
							[]any{alSym("vec"), alSym("f64"), 2},
							[]any{alSym("vbcast"), []any{alSym("vec"), alSym("f64"), 2}, alSym("one")},
						},
						[]any{alSym("ca"), alSym("ptr"), alSym("pa")},
						[]any{alSym("cb"), alSym("ptr"), alSym("pb")},
						[]any{alSym("cd"), alSym("ptr"), alSym("pd")},
						[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), alSym("n"), 2}},
					},
					[]any{
						alSym("while"),
						[]any{alSym(">"), alSym("k"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("a0"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 0},
								},
								[]any{
									alSym("a1"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 16},
								},
								[]any{
									alSym("b0"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 0},
								},
								[]any{
									alSym("b1"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 16},
								},
							},
							[]any{
								alSym("vstore"),
								[]any{alSym("vec"), alSym("f64"), 2},
								alSym("cd"),
								0,
								[]any{
									alSym("vmul"),
									alSym("a0"),
									[]any{alSym("vadd"), alSym("v1"), []any{alSym("vmul"), alSym("va"), alSym("b0")}},
								},
							},
							[]any{
								alSym("vstore"),
								[]any{alSym("vec"), alSym("f64"), 2},
								alSym("cd"),
								16,
								[]any{
									alSym("vmul"),
									alSym("a1"),
									[]any{alSym("vadd"), alSym("v1"), []any{alSym("vmul"), alSym("va"), alSym("b1")}},
								},
							},
							[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 32}},
							[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 32}},
							[]any{alSym("set!"), alSym("cd"), []any{alSym("ptr+"), alSym("cd"), 32}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("i"), alSym("i64"), []any{alSym("and"), alSym("n"), -4}}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("n")},
							[]any{
								alSym("storex"),
								alSym("f64"),
								alSym("pd"),
								alSym("i"),
								8,
								0,
								[]any{
									alSym("fmul"),
									[]any{alSym("loadx"), alSym("f64"), alSym("pa"), alSym("i"), 8, 0},
									[]any{
										alSym("fadd"),
										1.0,
										[]any{
											alSym("fmul"),
											alSym("alpha"),
											[]any{alSym("loadx"), alSym("f64"), alSym("pb"), alSym("i"), 8, 0},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
				},
			},
			[]any{alSym("portable"), []any{alSym("ret")}},
		},
	}}
}

// Assembles all register-resident SIMD kernels behind the vector, equality, fill, and byte-scan primitives.
func xaAirRtW1dX64SimdRoutines() any {
	return xaAppendFast(
		xaAirRtW1dX64EwRoutines(),
		xaAirRtW1dShareX64Arms(
			xaAirRtW1dA64Shared(),
			xaAirRtW1dConcat(
				[]any{
					xaAirRtW1dSimdPart0106(),
					xaAirRtW1dSimdPart07(),
					xaAirRtW1dSimdPart07b(),
					xaAirRtW1dSimdPart08(),
					xaAirRtW1dSimdPart08b(),
					xaAirRtW1dSimdPart09(),
					xaAirRtW1dSimdFilterI32(),
					xaAirRtW1dSimdCmpBytes(),
					xaAirRtW1dSimdFilterI32b(),
					xaAirRtW1dSimdMaskF64(),
					xaAirRtW1dSimdExtraA(),
					xaAirRtW1dSimdExtraB(),
				},
			),
			nil,
		),
	)
}

// Maps f64 symbol `v` to its signed-orderable raw bit representation (NaN last).
// local
func xaAirRtW1dF64Ord(v any) any {
	return xaAirRtTmplS1(
		[]any{
			alSym("select"),
			[]any{alSym("f-ord"), alSym("$x0"), alSym("$x0")},
			[]any{alSym("f64->bits"), alSym("$x0")},
			9223372036854775807,
		},
		alSym("$x0"),
		v,
	)
}

// Builds the exact IEEE total-order tie-breaker on `(k1, p1)` vs `(k2, p2)` for `rt_w1d_heap_down_max`.
// local
func xaAirRtW1dF64PairTie(k1 any, p1 any, k2 any, p2 any, extraBinds any, tailForms any) any {
	cmp := []any{
		[]any{
			alSym("set!"),
			alSym("ta"),
			[]any{alSym("xor"), alSym("ta"), []any{alSym("shr"), []any{alSym("sar"), alSym("ta"), 63}, 1}},
		},
		[]any{
			alSym("set!"),
			alSym("tb"),
			[]any{alSym("xor"), alSym("tb"), []any{alSym("shr"), []any{alSym("sar"), alSym("tb"), 63}, 1}},
		},
		[]any{
			alSym("set!"),
			alSym("d"),
			[]any{alSym("select"), []any{alSym("=="), alSym("ta"), alSym("tb")}, 0, 1},
		},
		[]any{
			alSym("if"),
			[]any{alSym("<"), alSym("ta"), alSym("tb")},
			[]any{alSym("set!"), alSym("d"), -1},
		},
	}
	return xaAirRtTmplSubst(
		[]any{
			alSym("let"),
			[]any{
				[]any{alSym("ta"), alSym("i64"), alSym("$x0")},
				[]any{alSym("tb"), alSym("i64"), alSym("$x1")},
				[]any{alSym("$@"), alSym("$x2")},
			},
			[]any{alSym("$@"), alSym("$x3")},
			[]any{alSym("if"), []any{alSym("=="), alSym("d"), 0}, alCons(alSym("progn"), alSym("$x4"))},
			[]any{
				alSym("if"),
				[]any{alSym("=="), alSym("d"), 0},
				[]any{
					alSym("progn"),
					[]any{alSym("set!"), alSym("ta"), []any{alSym("f64->bits"), alSym("$x5")}},
					[]any{alSym("set!"), alSym("tb"), []any{alSym("f64->bits"), alSym("$x6")}},
					[]any{
						alSym("set!"),
						alSym("d"),
						[]any{alSym("select"), []any{alSym("=="), alSym("ta"), alSym("tb")}, 0, 1},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("ta"), alSym("tb")},
						[]any{alSym("set!"), alSym("d"), -1},
					},
				},
			},
			[]any{
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym("=="), alSym("d"), 0},
					[]any{
						alSym("<"),
						[]any{alSym("f64->bits"), alSym("$x7")},
						[]any{alSym("f64->bits"), alSym("$x8")},
					},
				},
				[]any{alSym("set!"), alSym("d"), -1},
			},
			[]any{alSym("$@"), alSym("$x9")},
		},
		[]any{
			alSym("$x0"),
			alSym("$x1"),
			alSym("$x2"),
			alSym("$x3"),
			alSym("$x4"),
			alSym("$x5"),
			alSym("$x6"),
			alSym("$x7"),
			alSym("$x8"),
			alSym("$x9"),
		},
		[]any{
			xaAirRtW1dF64Ord(k1),
			xaAirRtW1dF64Ord(k2),
			extraBinds,
			cmp,
			xaAirRtTmplS2(
				alCons([]any{alSym("set!"), alSym("ta"), alSym("$x0")}, alSym("$x1")),
				[]any{alSym("$x0"), alSym("$x1")},
				xaAirRtW1dF64Ord(p1),
				xaAirRtTmplS2(
					alCons([]any{alSym("set!"), alSym("tb"), alSym("$x0")}, alSym("$x1")),
					[]any{alSym("$x0"), alSym("$x1")},
					xaAirRtW1dF64Ord(p2),
					cmp,
				),
			),
			k1,
			k2,
			p1,
			p2,
			tailForms,
		},
	)
}

// Beam-block checks and the pair kernels (reversal and the result max-heap sift) shared by the beam builtins.
// local
func xaAirRtW1dBeamCore() any {
	return xaAirRtTmplS2([]any{
		[]any{
			alSym("routine"),
			"rt_w1d_beam_chk",
			[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("beam_v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("beam_v")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, -5},
								248,
							},
							56,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f64v", alSym("ws")},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 0},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_not_num"}, []any{alSym("ret"), 0}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 3},
						},
						[]any{alSym("b"), alSym("i64"), []any{alSym("sar"), alSym("wb"), 3}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("b"), 0},
							[]any{alSym(">"), alSym("b"), alSym("n")},
							[]any{alSym(">"), []any{alSym("+"), alSym("b"), 4}, alSym("n")},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), 0}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), 11}}},
							[]any{
								alSym("kf"),
								alSym("f64"),
								[]any{alSym("loadx"), alSym("f64"), alSym("sp"), alSym("b"), 8, 0},
							},
							[]any{
								alSym("cf"),
								alSym("f64"),
								[]any{alSym("loadx"), alSym("f64"), alSym("sp"), alSym("b"), 8, 8},
							},
							[]any{
								alSym("af"),
								alSym("f64"),
								[]any{alSym("loadx"), alSym("f64"), alSym("sp"), alSym("b"), 8, 16},
							},
							[]any{alSym("k"), alSym("i64"), []any{alSym("f64->i64"), alSym("kf")}},
							[]any{alSym("c"), alSym("i64"), []any{alSym("f64->i64"), alSym("cf")}},
							[]any{alSym("a"), alSym("i64"), []any{alSym("f64->i64"), alSym("af")}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{
									alSym("!="),
									[]any{alSym("f64->bits"), []any{alSym("i64->f64"), alSym("k")}},
									[]any{alSym("f64->bits"), alSym("kf")},
								},
								[]any{
									alSym("!="),
									[]any{alSym("f64->bits"), []any{alSym("i64->f64"), alSym("c")}},
									[]any{alSym("f64->bits"), alSym("cf")},
								},
								[]any{
									alSym("!="),
									[]any{alSym("f64->bits"), []any{alSym("i64->f64"), alSym("a")}},
									[]any{alSym("f64->bits"), alSym("af")},
								},
								[]any{alSym("<"), alSym("k"), 0},
								[]any{alSym("<"), alSym("c"), 0},
								[]any{alSym("<"), alSym("a"), 0},
								[]any{alSym(">"), alSym("c"), alSym("a")},
								[]any{alSym(">"), alSym("k"), alSym("n")},
								[]any{alSym(">"), alSym("a"), alSym("n")},
								[]any{
									alSym(">"),
									[]any{
										alSym("+"),
										[]any{alSym("+"), alSym("b"), 4},
										[]any{alSym("shl"), []any{alSym("+"), alSym("k"), alSym("a")}, 1},
									},
									alSym("n"),
								},
							},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), 0}},
						},
						[]any{alSym("ret"), 1},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_pairs_reverse",
			[]any{[]any{alSym("h"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("hp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("h")}},
					[]any{alSym("i"), alSym("i64"), 0},
					[]any{alSym("j"), alSym("i64"), []any{alSym("-"), alSym("n"), 1}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("j")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ka"),
								alSym("f64"),
								[]any{alSym("loadx"), alSym("f64"), alSym("hp"), alSym("i"), 16, 0},
							},
							[]any{
								alSym("pa"),
								alSym("f64"),
								[]any{alSym("loadx"), alSym("f64"), alSym("hp"), alSym("i"), 16, 8},
							},
						},
						[]any{
							alSym("storex"),
							alSym("f64"),
							alSym("hp"),
							alSym("i"),
							16,
							0,
							[]any{alSym("loadx"), alSym("f64"), alSym("hp"), alSym("j"), 16, 0},
						},
						[]any{
							alSym("storex"),
							alSym("f64"),
							alSym("hp"),
							alSym("i"),
							16,
							8,
							[]any{alSym("loadx"), alSym("f64"), alSym("hp"), alSym("j"), 16, 8},
						},
						[]any{alSym("storex"), alSym("f64"), alSym("hp"), alSym("j"), 16, 0, alSym("ka")},
						[]any{alSym("storex"), alSym("f64"), alSym("hp"), alSym("j"), 16, 8, alSym("pa")},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					[]any{alSym("set!"), alSym("j"), []any{alSym("-"), alSym("j"), 1}},
				},
				[]any{alSym("ret")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_heap_down_max",
			[]any{
				[]any{alSym("h"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("i"), alSym("i64")},
				[]any{alSym("key"), alSym("f64")},
				[]any{alSym("pay"), alSym("f64")},
				[]any{alSym("e"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("pe"),
						alSym("i64"),
						[]any{alSym("+"), alSym("h"), []any{alSym("shl"), alSym("n"), 4}},
					},
					[]any{alSym("dh"), alSym("i64"), []any{alSym("-"), 16, alSym("h")}},
					[]any{
						alSym("pj"),
						alSym("i64"),
						[]any{alSym("+"), alSym("h"), []any{alSym("shl"), alSym("i"), 4}},
					},
					[]any{
						alSym("pl"),
						alSym("i64"),
						[]any{alSym("+"), []any{alSym("+"), alSym("pj"), alSym("pj")}, alSym("dh")},
					},
					[]any{alSym("x"), alSym("f64"), alSym("key")},
					[]any{alSym("y"), alSym("f64"), alSym("pay")},
					[]any{alSym("left"), alSym("i64"), alSym("e")},
				},
				[]any{
					alSym("while"),
					[]any{alSym(">="), alSym("left"), 0},
					[]any{
						alSym("while"),
						[]any{alSym("u<"), alSym("pl"), alSym("pe")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("pc"), alSym("i64"), alSym("pl")}, []any{alSym("tie"), alSym("i64"), 0}},
							[]any{
								alSym("if"),
								[]any{alSym("<"), []any{alSym("+"), alSym("pl"), 16}, alSym("pe")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("ck"),
											alSym("f64"),
											[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pl")}, 0},
										},
										[]any{
											alSym("rk"),
											alSym("f64"),
											[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pl")}, 16},
										},
									},
									[]any{
										alSym("set!"),
										alSym("tie"),
										[]any{
											alSym("select"),
											[]any{alSym("f<"), alSym("ck"), alSym("rk")},
											0,
											[]any{alSym("select"), []any{alSym("f<"), alSym("rk"), alSym("ck")}, 0, 1},
										},
									},
									[]any{
										alSym("set!"),
										alSym("pc"),
										[]any{
											alSym("select"),
											[]any{alSym("f<"), alSym("ck"), alSym("rk")},
											[]any{alSym("+"), alSym("pl"), 16},
											alSym("pl"),
										},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("ck"),
										alSym("f64"),
										[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pc")}, 0},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("=="), alSym("tie"), 0},
										[]any{alSym("f<"), alSym("x"), alSym("ck")},
									},
									[]any{
										alSym("progn"),
										[]any{alSym("store"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pj")}, 0, alSym("ck")},
										[]any{
											alSym("store"),
											alSym("f64"),
											[]any{alSym("i64->ptr"), alSym("pj")},
											8,
											[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pc")}, 8},
										},
										[]any{alSym("set!"), alSym("pj"), alSym("pc")},
										[]any{
											alSym("set!"),
											alSym("pl"),
											[]any{alSym("+"), []any{alSym("+"), alSym("pc"), alSym("pc")}, alSym("dh")},
										},
									},
									[]any{
										alSym("set!"),
										alSym("pl"),
										[]any{
											alSym("select"),
											[]any{
												alSym("and"),
												[]any{alSym("=="), alSym("tie"), 0},
												[]any{alSym("f<"), alSym("ck"), alSym("x")},
											},
											alSym("pe"),
											[]any{alSym("-"), 0, alSym("pl")},
										},
									},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("pl"), 0},
						[]any{alSym("set!"), alSym("pl"), []any{alSym("-"), 0, alSym("pl")}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("pl"), alSym("pe")},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("pc"), alSym("i64"), alSym("pl")}, []any{alSym("d"), alSym("i64"), 1}},
							[]any{
								alSym("if"),
								[]any{alSym("<"), []any{alSym("+"), alSym("pl"), 16}, alSym("pe")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("ck"),
											alSym("f64"),
											[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pl")}, 0},
										},
										[]any{
											alSym("rk"),
											alSym("f64"),
											[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pl")}, 16},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("=="),
											[]any{
												alSym("or"),
												[]any{alSym("select"), []any{alSym("f<"), alSym("ck"), alSym("rk")}, 1, 0},
												[]any{alSym("select"), []any{alSym("f<"), alSym("rk"), alSym("ck")}, 1, 0},
											},
											0,
										},
										alSym("$x0"),
										[]any{
											alSym("set!"),
											alSym("pc"),
											[]any{
												alSym("select"),
												[]any{alSym("f<"), alSym("ck"), alSym("rk")},
												[]any{alSym("+"), alSym("pl"), 16},
												alSym("pl"),
											},
										},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("ck"),
										alSym("f64"),
										[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pc")}, 0},
									},
								},
								[]any{alSym("set!"), alSym("d"), 1},
								[]any{
									alSym("if"),
									[]any{alSym("f<"), alSym("x"), alSym("ck")},
									[]any{alSym("set!"), alSym("d"), -1},
									[]any{
										alSym("if"),
										[]any{alSym("not"), []any{alSym("f<"), alSym("ck"), alSym("x")}},
										alSym("$x1"),
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("d"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("store"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pj")}, 0, alSym("ck")},
										[]any{
											alSym("store"),
											alSym("f64"),
											[]any{alSym("i64->ptr"), alSym("pj")},
											8,
											[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pc")}, 8},
										},
										[]any{alSym("set!"), alSym("pj"), alSym("pc")},
										[]any{
											alSym("set!"),
											alSym("pl"),
											[]any{alSym("+"), []any{alSym("+"), alSym("pc"), alSym("pc")}, alSym("dh")},
										},
									},
									[]any{alSym("set!"), alSym("pl"), alSym("pe")},
								},
							},
						},
					},
					[]any{alSym("store"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pj")}, 0, alSym("x")},
					[]any{alSym("store"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pj")}, 8, alSym("y")},
					[]any{alSym("set!"), alSym("left"), []any{alSym("-"), alSym("left"), 1}},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("left"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("set!"), alSym("pe"), []any{alSym("-"), alSym("pe"), 16}},
							[]any{alSym("set!"), alSym("pj"), []any{alSym("-"), 16, alSym("dh")}},
							[]any{
								alSym("set!"),
								alSym("x"),
								[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pe")}, 0},
							},
							[]any{
								alSym("set!"),
								alSym("y"),
								[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pe")}, 8},
							},
							[]any{
								alSym("store"),
								alSym("f64"),
								[]any{alSym("i64->ptr"), alSym("pe")},
								0,
								[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pj")}, 0},
							},
							[]any{
								alSym("store"),
								alSym("f64"),
								[]any{alSym("i64->ptr"), alSym("pe")},
								8,
								[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pj")}, 8},
							},
							[]any{alSym("set!"), alSym("pl"), []any{alSym("+"), alSym("pj"), 16}},
						},
					},
				},
				[]any{alSym("ret")},
			},
		},
	}, []any{alSym("$x0"), alSym("$x1")}, xaAirRtW1dF64PairTie(
		alSym("ck"),
		alSym("cp"),
		alSym("rk"),
		alSym("rp"),
		[]any{
			[]any{
				alSym("cp"),
				alSym("f64"),
				[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pl")}, 8},
			},
			[]any{
				alSym("rp"),
				alSym("f64"),
				[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pl")}, 24},
			},
		},
		[]any{
			[]any{
				alSym("set!"),
				alSym("pc"),
				[]any{
					alSym("select"),
					[]any{alSym("<"), alSym("d"), 0},
					[]any{alSym("+"), alSym("pl"), 16},
					alSym("pl"),
				},
			},
		},
	), xaAirRtW1dF64PairTie(
		alSym("x"),
		alSym("y"),
		alSym("ck"),
		alSym("cp"),
		[]any{
			[]any{
				alSym("cp"),
				alSym("f64"),
				[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pc")}, 8},
			},
		},
		nil,
	))
}

// Builds a pair-heap sift-up insertion block for candidate min-heap (`cp`, `f>`, `cn`) or result max-heap (`rp`, `f<`, `rn`).
// local
func xaAirRtW1dHeapSiftUp(ptrSym any, cmpOp any, cntSym any) any {
	return xaAirRtTmplS3(
		[]any{
			alSym("let"),
			[]any{[]any{alSym("j"), alSym("i64"), alSym("$x0")}, []any{alSym("go"), alSym("i64"), 1}},
			[]any{
				alSym("while"),
				[]any{alSym("and"), []any{alSym("!="), alSym("go"), 0}, []any{alSym(">"), alSym("j"), 0}},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("pj"), alSym("i64"), []any{alSym("shr"), []any{alSym("-"), alSym("j"), 1}, 1}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("$x1"),
							[]any{alSym("loadx"), alSym("f64"), alSym("$x2"), alSym("pj"), 16, 0},
							alSym("key"),
						},
						[]any{
							alSym("progn"),
							[]any{
								alSym("storex"),
								alSym("f64"),
								alSym("$x2"),
								alSym("j"),
								16,
								0,
								[]any{alSym("loadx"), alSym("f64"), alSym("$x2"), alSym("pj"), 16, 0},
							},
							[]any{
								alSym("storex"),
								alSym("f64"),
								alSym("$x2"),
								alSym("j"),
								16,
								8,
								[]any{alSym("loadx"), alSym("f64"), alSym("$x2"), alSym("pj"), 16, 8},
							},
							[]any{alSym("set!"), alSym("j"), alSym("pj")},
						},
						[]any{alSym("set!"), alSym("go"), 0},
					},
				},
			},
			[]any{alSym("storex"), alSym("f64"), alSym("$x2"), alSym("j"), 16, 0, alSym("key")},
			[]any{alSym("storex"), alSym("f64"), alSym("$x2"), alSym("j"), 16, 8, alSym("pf")},
			[]any{alSym("set!"), alSym("$x0"), []any{alSym("+"), alSym("$x0"), 1}},
		},
		[]any{alSym("$x0"), alSym("$x1"), alSym("$x2")},
		cntSym,
		cmpOp,
		ptrSym,
	)
}

// Builds a pair-heap sift-down loop for result max-heap (`rp`, `f>`, `k`) or candidate min-heap (`hp`, `f<`, `n`).
// local
func xaAirRtW1dHeapSiftDownLoop(ptrSym any, cmpOp any, limSym any) any {
	return xaAirRtTmplS3(
		[]any{
			alSym("while"),
			[]any{alSym("!="), alSym("go"), 0},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("l"), alSym("i64"), []any{alSym("+"), []any{alSym("shl"), alSym("j"), 1}, 1}}},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("l"), alSym("$x0")},
					[]any{alSym("set!"), alSym("go"), 0},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("c"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("<"), []any{alSym("+"), alSym("l"), 1}, alSym("$x0")},
									[]any{
										alSym("select"),
										[]any{
											alSym("$x1"),
											[]any{alSym("loadx"), alSym("f64"), alSym("$x2"), []any{alSym("+"), alSym("l"), 1}, 16, 0},
											[]any{alSym("loadx"), alSym("f64"), alSym("$x2"), alSym("l"), 16, 0},
										},
										[]any{alSym("+"), alSym("l"), 1},
										alSym("l"),
									},
									alSym("l"),
								},
							},
							[]any{
								alSym("ck"),
								alSym("f64"),
								[]any{alSym("loadx"), alSym("f64"), alSym("$x2"), alSym("c"), 16, 0},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("$x1"), alSym("ck"), alSym("key")},
							[]any{
								alSym("progn"),
								[]any{alSym("storex"), alSym("f64"), alSym("$x2"), alSym("j"), 16, 0, alSym("ck")},
								[]any{
									alSym("storex"),
									alSym("f64"),
									alSym("$x2"),
									alSym("j"),
									16,
									8,
									[]any{alSym("loadx"), alSym("f64"), alSym("$x2"), alSym("c"), 16, 8},
								},
								[]any{alSym("set!"), alSym("j"), alSym("c")},
							},
							[]any{alSym("set!"), alSym("go"), 0},
						},
					},
				},
			},
		},
		[]any{alSym("$x0"), alSym("$x1"), alSym("$x2")},
		limSym,
		cmpOp,
		ptrSym,
	)
}

// Beam merge kernels: keys and payloads into a beam block's result heap and candidate heap (min-heap sift).
// local
func xaAirRtW1dBeamMerge() any {
	return xaAirRtTmplS4(
		[]any{
			[]any{
				alSym("routine"),
				"rt_w1d_beam_merge_run",
				[]any{
					[]any{alSym("ws"), alSym("i64")},
					[]any{alSym("ko"), alSym("i64")},
					[]any{alSym("wi"), alSym("i64")},
					[]any{alSym("io"), alSym("i64")},
					[]any{alSym("cnt"), alSym("i64")},
					[]any{alSym("b"), alSym("i64")},
					[]any{alSym("wk"), alSym("i64")},
				},
				alSym("->"),
				nil,
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("call-void"),
					"rt_w1d_beam_merge_core",
					alSym("ws"),
					[]any{alSym("+"), []any{alSym("+"), alSym("ws"), 11}, []any{alSym("shl"), alSym("ko"), 3}},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wi")}, 3},
							0,
						},
						0,
						[]any{alSym("+"), []any{alSym("+"), alSym("wi"), 11}, []any{alSym("shl"), alSym("io"), 2}},
					},
					alSym("io"),
					alSym("cnt"),
					alSym("b"),
					alSym("wk"),
				},
				[]any{alSym("ret")},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_beam_merge_core",
				[]any{
					[]any{alSym("ws"), alSym("i64")},
					[]any{alSym("kp"), alSym("i64")},
					[]any{alSym("ip"), alSym("i64")},
					[]any{alSym("io"), alSym("i64")},
					[]any{alSym("cnt"), alSym("i64")},
					[]any{alSym("b"), alSym("i64")},
					[]any{alSym("wk"), alSym("i64")},
				},
				alSym("->"),
				nil,
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), 11}}},
						[]any{
							alSym("k"),
							alSym("i64"),
							[]any{alSym("f64->i64"), []any{alSym("loadx"), alSym("f64"), alSym("sp"), alSym("b"), 8, 0}},
						},
						[]any{
							alSym("cn"),
							alSym("i64"),
							[]any{alSym("f64->i64"), []any{alSym("loadx"), alSym("f64"), alSym("sp"), alSym("b"), 8, 8}},
						},
						[]any{
							alSym("ccap"),
							alSym("i64"),
							[]any{alSym("f64->i64"), []any{alSym("loadx"), alSym("f64"), alSym("sp"), alSym("b"), 8, 16}},
						},
						[]any{
							alSym("rn"),
							alSym("i64"),
							[]any{alSym("f64->i64"), []any{alSym("loadx"), alSym("f64"), alSym("sp"), alSym("b"), 8, 24}},
						},
						[]any{
							alSym("rb"),
							alSym("i64"),
							[]any{
								alSym("+"),
								[]any{alSym("+"), alSym("ws"), 11},
								[]any{alSym("shl"), []any{alSym("+"), alSym("b"), 4}, 3},
							},
						},
						[]any{alSym("rp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("rb")}},
						[]any{
							alSym("cp"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("rb"), []any{alSym("shl"), alSym("k"), 4}}},
						},
						[]any{
							alSym("nk"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wk")}, 3},
						},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("rn"), 0},
							[]any{alSym(">"), alSym("rn"), alSym("k")},
						},
						[]any{alSym("set!"), alSym("rn"), alSym("k")},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<="), alSym("k"), 0},
						[]any{alSym("set!"), alSym("i"), alSym("cnt")},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("cnt")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("kr"),
									alSym("f64"),
									[]any{alSym("loadx"), alSym("f64"), []any{alSym("i64->ptr"), alSym("kp")}, alSym("i"), 8, 0},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("<"), alSym("rn"), alSym("k")},
									[]any{alSym("f<"), alSym("kr"), []any{alSym("load"), alSym("f64"), alSym("rp"), 0}},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("key"),
											alSym("f64"),
											[]any{
												alSym("if"),
												[]any{alSym("f=="), alSym("kr"), alSym("kr")},
												alSym("kr"),
												[]any{alSym("bits->f64"), 9218868437227405312},
											},
										},
										[]any{
											alSym("p"),
											alSym("i64"),
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("ip"), 0},
												[]any{alSym("+"), alSym("io"), alSym("i")},
												[]any{
													alSym("sext"),
													alSym("i64"),
													[]any{alSym("loadx"), alSym("i32"), []any{alSym("i64->ptr"), alSym("ip")}, alSym("i"), 4, 0},
												},
											},
										},
										[]any{alSym("pf"), alSym("f64"), []any{alSym("i64->f64"), alSym("p")}},
									},
									[]any{alSym("if"), []any{alSym("<"), alSym("cn"), alSym("ccap")}, alSym("$x0")},
									[]any{
										alSym("if"),
										[]any{
											alSym("or"),
											[]any{alSym("=="), alSym("nk"), 0},
											[]any{
												alSym("=="),
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{
														alSym("loadx"),
														alSym("i8"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wk"), 11}},
														alSym("p"),
														1,
														0,
													},
												},
												0,
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("<"), alSym("rn"), alSym("k")},
											alSym("$x1"),
											[]any{
												alSym("let"),
												[]any{[]any{alSym("j"), alSym("i64"), 0}, []any{alSym("go"), alSym("i64"), 1}},
												alSym("$x2"),
												[]any{alSym("storex"), alSym("f64"), alSym("rp"), alSym("j"), 16, 0, alSym("key")},
												[]any{alSym("storex"), alSym("f64"), alSym("rp"), alSym("j"), 16, 8, alSym("pf")},
											},
										},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{
						alSym("storex"),
						alSym("f64"),
						alSym("sp"),
						alSym("b"),
						8,
						8,
						[]any{alSym("i64->f64"), alSym("cn")},
					},
					[]any{
						alSym("storex"),
						alSym("f64"),
						alSym("sp"),
						alSym("b"),
						8,
						24,
						[]any{alSym("i64->f64"), alSym("rn")},
					},
					[]any{alSym("ret")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_heap_down_min",
				[]any{
					[]any{alSym("h"), alSym("i64")},
					[]any{alSym("n"), alSym("i64")},
					[]any{alSym("i"), alSym("i64")},
					[]any{alSym("key"), alSym("f64")},
					[]any{alSym("pay"), alSym("f64")},
				},
				alSym("->"),
				nil,
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("hp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("h")}},
						[]any{alSym("j"), alSym("i64"), alSym("i")},
						[]any{alSym("go"), alSym("i64"), 1},
					},
					alSym("$x3"),
					[]any{alSym("storex"), alSym("f64"), alSym("hp"), alSym("j"), 16, 0, alSym("key")},
					[]any{alSym("storex"), alSym("f64"), alSym("hp"), alSym("j"), 16, 8, alSym("pay")},
					[]any{alSym("ret")},
				},
			},
		},
		[]any{alSym("$x0"), alSym("$x1"), alSym("$x2"), alSym("$x3")},
		xaAirRtW1dHeapSiftUp(alSym("cp"), alSym("f>"), alSym("cn")),
		xaAirRtW1dHeapSiftUp(alSym("rp"), alSym("f<"), alSym("rn")),
		xaAirRtW1dHeapSiftDownLoop(alSym("rp"), alSym("f>"), alSym("k")),
		xaAirRtW1dHeapSiftDownLoop(alSym("hp"), alSym("f<"), alSym("n")),
	)
}

// Beam-block argument checks and in-place runners.
// local
func xaAirRtW1dBeamRun() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_f64v_copy",
			[]any{[]any{alSym("s"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("n"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("s")}},
							3,
						},
					},
					[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("n"), 3}}},
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
				},
				[]any{
					alSym("memcpy"),
					[]any{alSym("i64->ptr"), alSym("p")},
					[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 5}},
					alSym("totb"),
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					[]any{alSym("i64->ptr"), alSym("p")},
					0,
					[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 56},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f64v_inplace",
			[]any{[]any{alSym("s"), alSym("val")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, -5},
								248,
							},
							56,
						},
					},
					[]any{alSym("ret"), 0},
				},
				[]any{
					alSym("ret"),
					[]any{alSym("call"), "rt_w1d_vec_writable", []any{alSym("-"), alSym("ws"), 5}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_beam_reset_chk",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("beam_v"), alSym("val")},
				[]any{alSym("k_v"), alSym("val")},
				[]any{alSym("a_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("beam_v")}},
					[]any{alSym("wk"), alSym("i64"), []any{alSym("val->i64"), alSym("k_v")}},
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a_v")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, -5},
								248,
							},
							56,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f64v", alSym("ws")},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{alSym("or"), alSym("wb"), []any{alSym("or"), alSym("wk"), alSym("wa")}},
							7,
						},
						0,
					},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_not_num"}, []any{alSym("ret"), 0}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ws")}, 3},
						},
						[]any{alSym("b"), alSym("i64"), []any{alSym("sar"), alSym("wb"), 3}},
						[]any{alSym("k"), alSym("i64"), []any{alSym("sar"), alSym("wk"), 3}},
						[]any{alSym("a"), alSym("i64"), []any{alSym("sar"), alSym("wa"), 3}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("b"), 0},
							[]any{alSym("<"), alSym("k"), 0},
							[]any{alSym("<"), alSym("a"), 0},
							[]any{alSym(">"), alSym("b"), alSym("n")},
							[]any{alSym(">"), alSym("k"), alSym("n")},
							[]any{alSym(">"), alSym("a"), alSym("n")},
							[]any{
								alSym(">"),
								[]any{
									alSym("+"),
									[]any{alSym("+"), alSym("b"), 4},
									[]any{alSym("shl"), []any{alSym("+"), alSym("k"), alSym("a")}, 1},
								},
								alSym("n"),
							},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), 0}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("k"), 1}},
					},
					[]any{alSym("ret"), 1},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_beam_reset_run",
			[]any{
				[]any{alSym("ws"), alSym("i64")},
				[]any{alSym("b"), alSym("i64")},
				[]any{alSym("k"), alSym("i64")},
				[]any{alSym("a"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), 11}}},
					[]any{
						alSym("p"),
						alSym("ptr"),
						[]any{
							alSym("i64->ptr"),
							[]any{
								alSym("+"),
								[]any{alSym("+"), alSym("ws"), 11},
								[]any{alSym("shl"), []any{alSym("+"), alSym("b"), 4}, 3},
							},
						},
					},
					[]any{alSym("big"), alSym("f64"), []any{alSym("f"), 1.0e+300}},
					[]any{alSym("neg"), alSym("f64"), []any{alSym("f"), -1.0}},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("storex"),
					alSym("f64"),
					alSym("sp"),
					alSym("b"),
					8,
					0,
					[]any{alSym("i64->f64"), alSym("k")},
				},
				[]any{alSym("storex"), alSym("f64"), alSym("sp"), alSym("b"), 8, 8, []any{alSym("f"), 0.0}},
				[]any{
					alSym("storex"),
					alSym("f64"),
					alSym("sp"),
					alSym("b"),
					8,
					16,
					[]any{alSym("i64->f64"), alSym("a")},
				},
				[]any{alSym("storex"), alSym("f64"), alSym("sp"), alSym("b"), 8, 24, []any{alSym("f"), 0.0}},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("k")},
					[]any{alSym("store"), alSym("f64"), alSym("p"), 0, alSym("big")},
					[]any{alSym("store"), alSym("f64"), alSym("p"), 8, alSym("neg")},
					[]any{alSym("set!"), alSym("p"), []any{alSym("ptr+"), alSym("p"), 16}},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("ret")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_beam_merge_chk",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("ko_v"), alSym("val")},
				[]any{alSym("ids"), alSym("val")},
				[]any{alSym("io_v"), alSym("val")},
				[]any{alSym("cnt_v"), alSym("val")},
				[]any{alSym("beam_v"), alSym("val")},
				[]any{alSym("skip"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("call"), "rt_w1d_beam_chk", alSym("s"), alSym("beam_v")}, 0},
				[]any{alSym("ret"), 0},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("ids")}},
					[]any{alSym("wk"), alSym("i64"), []any{alSym("val->i64"), alSym("skip")}},
					[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("ko_v")}},
					[]any{alSym("wio"), alSym("i64"), []any{alSym("val->i64"), alSym("io_v")}},
					[]any{alSym("wc"), alSym("i64"), []any{alSym("val->i64"), alSym("cnt_v")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wi")}, -5},
								248,
							},
							184,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_i32v", alSym("wi")},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wk"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wk")}, -5},
								248,
							},
							248,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_u8v", alSym("wk")},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{alSym("or"), alSym("wo"), []any{alSym("or"), alSym("wio"), alSym("wc")}},
							7,
						},
						0,
					},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_not_num"}, []any{alSym("ret"), 0}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("val->i64"), alSym("s")}},
								3,
							},
						},
						[]any{
							alSym("ni"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wi")}, 3},
						},
						[]any{
							alSym("nk"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("wk")}, 3},
						},
						[]any{alSym("ko"), alSym("i64"), []any{alSym("sar"), alSym("wo"), 3}},
						[]any{alSym("io"), alSym("i64"), []any{alSym("sar"), alSym("wio"), 3}},
						[]any{alSym("cnt"), alSym("i64"), []any{alSym("sar"), alSym("wc"), 3}},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("ko"), 0},
							[]any{alSym("<"), alSym("io"), 0},
							[]any{alSym("<"), alSym("cnt"), 0},
							[]any{alSym(">"), alSym("ko"), alSym("n")},
							[]any{alSym(">"), alSym("cnt"), alSym("n")},
							[]any{alSym(">"), []any{alSym("+"), alSym("ko"), alSym("cnt")}, alSym("n")},
							[]any{
								alSym("and"),
								[]any{alSym(">"), alSym("ni"), 0},
								[]any{
									alSym("or"),
									[]any{alSym(">"), alSym("io"), alSym("ni")},
									[]any{alSym(">"), []any{alSym("+"), alSym("io"), alSym("cnt")}, alSym("ni")},
								},
							},
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("ni"), 0},
								[]any{
									alSym("or"),
									[]any{alSym(">"), alSym("io"), 4503599627370496},
									[]any{alSym(">"), []any{alSym("+"), alSym("io"), alSym("cnt")}, 4503599627370496},
								},
							},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), 0}},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("nk"), 0},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("cnt")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("p"),
										alSym("i64"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("ni"), 0},
											[]any{alSym("+"), alSym("io"), alSym("i")},
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{
													alSym("loadx"),
													alSym("i32"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("wi"), 11}},
													[]any{alSym("+"), alSym("io"), alSym("i")},
													4,
													0,
												},
											},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{alSym("<"), alSym("p"), 0},
										[]any{alSym(">="), alSym("p"), alSym("nk")},
									},
									[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), 0}},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("cnt"), 1}},
					},
					[]any{alSym("ret"), 1},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_beam_pop_run",
			[]any{[]any{alSym("ws"), alSym("i64")}, []any{alSym("b"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), 11}}},
					[]any{
						alSym("k"),
						alSym("i64"),
						[]any{alSym("f64->i64"), []any{alSym("loadx"), alSym("f64"), alSym("sp"), alSym("b"), 8, 0}},
					},
					[]any{
						alSym("cn"),
						alSym("i64"),
						[]any{alSym("f64->i64"), []any{alSym("loadx"), alSym("f64"), alSym("sp"), alSym("b"), 8, 8}},
					},
					[]any{
						alSym("cb"),
						alSym("i64"),
						[]any{
							alSym("+"),
							[]any{alSym("+"), alSym("ws"), 11},
							[]any{
								alSym("shl"),
								[]any{alSym("+"), []any{alSym("+"), alSym("b"), 4}, []any{alSym("shl"), alSym("k"), 1}},
								3,
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("cn"), 0},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("m"), alSym("i64"), []any{alSym("-"), alSym("cn"), 1}}},
						[]any{
							alSym("storex"),
							alSym("f64"),
							alSym("sp"),
							alSym("b"),
							8,
							8,
							[]any{alSym("i64->f64"), alSym("m")},
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_heap_down_min",
							alSym("cb"),
							alSym("m"),
							0,
							[]any{alSym("loadx"), alSym("f64"), []any{alSym("i64->ptr"), alSym("cb")}, alSym("m"), 16, 0},
							[]any{alSym("loadx"), alSym("f64"), []any{alSym("i64->ptr"), alSym("cb")}, alSym("m"), 16, 8},
						},
					},
				},
				[]any{alSym("ret")},
			},
		},
	}
}

// The f64 beam-block routine bundle with caller-supplied beam-search and code-scan groups (eager or lazy).
// local
func xaAirRtW1dBeamWith(bsRs any, csRs any) any {
	return xaAirRtW1dConcat(
		[]any{
			xaAirRtW1dBeamCore(),
			xaAirRtW1dBeamMerge(),
			xaAirRtW1dBeamRun(),
			xaAirRtW1dBeamSort(),
			xaAirRtW1dBeamPub(),
			xaAirRtW1dBeamStep(),
			bsRs,
			csRs,
		},
	)
}

// Internal helper assembling Wave 1 Data routines with caller-supplied eager or lazy groups.
// local
func xaAirRtW1dRoutinesWith(mapRs any, sliceRs any, vecRs any, u82dRs any, bytesRs any, beamRs any, cryptoRs any, aeadRs any) any {
	__th_1 := xaAirRtW1dHelperRoutines()
	__th_2 := xaAppendFast(mapRs, __th_1)
	__th_3 := xaAppendFast(sliceRs, __th_2)
	__th_4 := xaAppendFast(vecRs, __th_3)
	__th_5 := xaAppendFast(xaAirRtW1dStrbufFreezeRoutines(), __th_4)
	__th_6 := xaAppendFast(xaAirRtW1dPvecRoutines(), __th_5)
	__th_7 := xaAppendFast(u82dRs, __th_6)
	__th_8 := xaAppendFast(xaAirRtW1dX64SimdRoutines(), __th_7)
	__th_9 := xaAppendFast(bytesRs, __th_8)
	__th_10 := xaAppendFast(xaAirRtW1dHtmlScanRoutines(), __th_9)
	__th_11 := xaAppendFast(beamRs, __th_10)
	__th_12 := xaAppendFast(xaAirRtW1dRng(), __th_11)
	__th_13 := xaAppendFast(cryptoRs, __th_12)
	__th_14 := xaAppendFast(xaAirRtW1dPolyRoutines(), __th_13)
	__th_15 := xaAppendFast(aeadRs, __th_14)
	return xaAppendFast(
		xaAppendFast(
			xaAirRtW1dBlake2bRoutines(),
			xaAppendFast(
				xaAirRtTmplS4(
					[]any{
						[]any{alSym("$@"), alSym("$x0")},
						[]any{alSym("$@"), alSym("$x1")},
						[]any{alSym("$@"), alSym("$x2")},
						[]any{alSym("$@"), alSym("$x3")},
					},
					[]any{alSym("$x0"), alSym("$x1"), alSym("$x2"), alSym("$x3")},
					xaAirRtW1dHmacRoutines(),
					xaAirRtW1dSha1Routines(),
					xaAirRtW1dModexpRoutines(),
					xaAirRtW1dSivRoutines(),
				),
				xaAirRtW1dZcCryptoRoutines(),
			),
		),
		__th_15,
	)
}

// Public export assembling all Wave 1 Data Alien-S v2 routine groups for AIR runtime lowering.
func xaAirRtW1dRoutines() any {
	return xaAirRtW1dRoutinesWith(
		xaAirRtW1dMapRoutines(),
		xaAirRtW1dSliceRoutines(),
		xaAirRtW1dVecMakeRoutines(),
		xaAirRtW1dU82dRoutines(),
		xaAirRtW1dBytesRoutines(),
		xaAirRtW1dBeamWith(xaAirRtW1dBeamSearchRoutines(), xaAirRtW1dCodeScanRoutines()),
		xaAirRtW1dCryptoRoutines(),
		xaAirRtW1dAeadRoutines(),
	)
}

// Lazy Wave 1 Data routines keeping compacted routine bodies unexpanded until actually reachable.
func xaAirRtW1dRoutinesLazy() any {
	return xaAirRtW1dRoutinesWith(
		xaAirRtW1dMapRoutinesLazy(),
		xaAirRtW1dSliceRoutinesLazy(),
		xaAirRtW1dVecMakeRoutinesLazy(),
		xaAirRtW1dU82dRoutinesLazy(),
		xaAirRtW1dBytesRoutinesLazy(),
		xaAirRtW1dBeamWith(xaAirRtW1dBeamSearchRoutinesLazy(), xaAirRtW1dCodeScanRoutinesLazy()),
		xaAirRtW1dCryptoRoutinesLazy(),
		xaAirRtW1dAeadRoutinesLazy(),
	)
}

