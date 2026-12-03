// [Alien pure view (go) | 40 fns, 0 structs | 0 effectful]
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
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alStr(x any) string { if s, ok := x.(string); ok { return s }; return "" }
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }

// Builds the raw byte table of 256 pre-allocated 1-byte Alien string heap objects (255..0)
// so rt_d_byte_strs serves zero-allocation single-byte strings for byte and slice indexing.
func xaAirRtW1dByteStrsRev(b any, acc any) any {
	if (b < 0) {
		return acc
	} else {
		__th_1 := acc
		__th_2 := alCons(0, __th_1)
		__th_3 := alCons(0, __th_2)
		__th_4 := alCons(0, __th_3)
		__th_5 := alCons(0, __th_4)
		__th_6 := alCons(0, __th_5)
		__th_7 := alCons(0, __th_6)
		__th_8 := alCons(0, __th_7)
		__th_9 := alCons(b, __th_8)
		__th_10 := alCons(0, __th_9)
		__th_11 := alCons(0, __th_10)
		__th_12 := alCons(0, __th_11)
		__th_13 := alCons(0, __th_12)
		__th_14 := alCons(0, __th_13)
		__th_15 := alCons(0, __th_14)
		__th_16 := alCons(0, __th_15)
		__th_17 := alCons(1, __th_16)
		__th_18 := alCons(0, __th_17)
		__th_19 := alCons(0, __th_18)
		__th_20 := alCons(0, __th_19)
		__th_21 := alCons(0, __th_20)
		__th_22 := alCons(0, __th_21)
		__th_23 := alCons(0, __th_22)
		__th_24 := alCons(24, __th_23)
		__th_25 := alCons(16, __th_24)
		return xaAirRtW1dByteStrsRev((b - 1), __th_25)
	}
}

// Tail-recursively encodes 32-bit unsigned integers into reversed little-endian bytes for static tables.
func xaAirRtW1dU32sToLeRev(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		w := alHead(xs)
		b0 := (w & 255)
		b1 := ((w >> 8) & 255)
		b2 := ((w >> 16) & 255)
		b3 := ((w >> 24) & 255)
		return xaAirRtW1dU32sToLeRev(alTail(xs), alCons(b3, alCons(b2, alCons(b1, alCons(b0, acc)))))
	}
}

// Serializes a list of 32-bit unsigned constants (SHA-256 H0 and K) to little-endian raw data bytes.
func xaAirRtW1dU32sToLe(xs any) any {
	return reverse(xaAirRtW1dU32sToLeRev(xs, nil))
}

// Tail-recursively zero-extends 32-bit constants to 64-bit little-endian bytes in reverse order.
func xaAirRtW1dU32sToU64LeRev(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		w := alHead(xs)
		b0 := (w & 255)
		b1 := ((w >> 8) & 255)
		b2 := ((w >> 16) & 255)
		b3 := ((w >> 24) & 255)
		return xaAirRtW1dU32sToU64LeRev(alTail(xs), alCons(0, alCons(0, alCons(0, alCons(0, alCons(b3, alCons(b2, alCons(b1, alCons(b0, acc)))))))))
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
			return []any{
				[]any{
					alSym("x15"),
					alSym("i64"),
					[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("wp"), m15}},
				},
				[]any{
					alSym("x2"),
					alSym("i64"),
					[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("wp"), m2}},
				},
				[]any{
					alSym("w0"),
					alSym("i64"),
					[]any{
						alSym("+"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("wp"), m16}},
						[]any{
							alSym("xor"),
							[]any{alSym("rotr32"), alSym("x15"), 7},
							[]any{alSym("rotr32"), alSym("x15"), 18},
							[]any{alSym("shr"), alSym("x15"), 3},
						},
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("wp"), m7}},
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
						vh,
						[]any{
							alSym("xor"),
							[]any{alSym("rotr32"), ve, 6},
							[]any{alSym("rotr32"), ve, 11},
							[]any{alSym("rotr32"), ve, 25},
						},
					},
				},
			}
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
			return []any{
				[]any{alSym("w0"), alSym("i64"), wexpr},
				[]any{
					alSym("t1"),
					alSym("i64"),
					[]any{
						alSym("+"),
						vh,
						[]any{
							alSym("xor"),
							[]any{alSym("rotr32"), ve, 6},
							[]any{alSym("rotr32"), ve, 11},
							[]any{alSym("rotr32"), ve, 25},
						},
					},
				},
			}
		}
	}()
	return []any{
		alSym("let*"),
		wbind,
		[]any{
			alSym("store"),
			alSym("i32"),
			alSym("wp"),
			(idx * 4),
			[]any{alSym("trunc"), alSym("i32"), alSym("w0")},
		},
		[]any{
			alSym("set!"),
			alSym("t1"),
			[]any{
				alSym("+"),
				alSym("t1"),
				[]any{alSym("xor"), vg, []any{alSym("and"), ve, []any{alSym("xor"), vf, vg}}},
			},
		},
		[]any{
			alSym("set!"),
			alSym("t1"),
			[]any{
				alSym("+"),
				alSym("t1"),
				[]any{alSym("load"), alSym("i64"), alSym("kptr"), koff},
				alSym("w0"),
			},
		},
		[]any{alSym("set!"), vd, []any{alSym("+"), vd, alSym("t1")}},
		[]any{
			alSym("set!"),
			alSym("t1"),
			[]any{
				alSym("+"),
				alSym("t1"),
				[]any{
					alSym("xor"),
					[]any{alSym("rotr32"), va, 2},
					[]any{alSym("rotr32"), va, 13},
					[]any{alSym("rotr32"), va, 22},
				},
			},
		},
		[]any{
			alSym("set!"),
			vh,
			[]any{
				alSym("+"),
				alSym("t1"),
				[]any{
					alSym("or"),
					[]any{alSym("and"), va, vb},
					[]any{alSym("and"), vc, []any{alSym("or"), va, vb}},
				},
			},
		},
	}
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

// Constructs the noguard rt_w1d_sha256_block_scalar routine with 8x-unrolled 64-round compression
// (eliminating state-rotation swaps) over a stack-allocated 264-byte message schedule scratch buffer.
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
	return []any{
		alSym("routine"),
		"rt_w1d_sha256_block_scalar",
		[]any{[]any{alSym("st"), alSym("ptr")}, []any{alSym("blk"), alSym("i64")}},
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard")},
		[]any{
			alSym("let"),
			[]any{[]any{alSym("wbuf"), alSym("ptr"), []any{alSym("alloca"), 264}}},
			[]any{alSym("store"), alSym("i64"), alSym("wbuf"), 256, []any{alSym("ptr->i64"), alSym("st")}},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("kptr"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_sha_k64"}}},
					},
					[]any{alSym("wp"), alSym("ptr"), alSym("wbuf")},
					[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("blk")}},
					[]any{
						alSym("a"),
						alSym("i64"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 0}},
					},
					[]any{
						alSym("b"),
						alSym("i64"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 4}},
					},
					[]any{
						alSym("c"),
						alSym("i64"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 8}},
					},
					[]any{
						alSym("d"),
						alSym("i64"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 12}},
					},
					[]any{
						alSym("e"),
						alSym("i64"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 16}},
					},
					[]any{
						alSym("f"),
						alSym("i64"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 20}},
					},
					[]any{
						alSym("g"),
						alSym("i64"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 24}},
					},
					[]any{
						alSym("h"),
						alSym("i64"),
						[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("st"), 28}},
					},
					[]any{alSym("rem"), alSym("i64"), 2},
				},
				[]any{
					alSym("progn"),
					[]any{
						alSym("while"),
						[]any{alSym(">"), alSym("rem"), 0},
						[]any{
							alSym("progn"),
							alCons(alSym("let"), alCons([]any{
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
							}, r0_3)),
							[]any{alSym("set!"), alSym("wp"), []any{alSym("ptr+"), alSym("wp"), 16}},
							[]any{alSym("set!"), alSym("kptr"), []any{alSym("ptr+"), alSym("kptr"), 32}},
							alCons(alSym("let"), alCons([]any{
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
							}, r4_7)),
							[]any{alSym("set!"), alSym("bp"), []any{alSym("ptr+"), alSym("bp"), 32}},
							[]any{alSym("set!"), alSym("wp"), []any{alSym("ptr+"), alSym("wp"), 16}},
							[]any{alSym("set!"), alSym("kptr"), []any{alSym("ptr+"), alSym("kptr"), 32}},
							[]any{alSym("set!"), alSym("rem"), []any{alSym("-"), alSym("rem"), 1}},
						},
					},
					[]any{alSym("set!"), alSym("rem"), 6},
					[]any{
						alSym("while"),
						[]any{alSym(">"), alSym("rem"), 0},
						alCons(alSym("progn"), append(
							r_sched8,
							[]any{
								[]any{alSym("set!"), alSym("wp"), []any{alSym("ptr+"), alSym("wp"), 32}},
								[]any{alSym("set!"), alSym("kptr"), []any{alSym("ptr+"), alSym("kptr"), 64}},
								[]any{alSym("set!"), alSym("rem"), []any{alSym("-"), alSym("rem"), 1}},
							},
						)),
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("stp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("load"), alSym("i64"), alSym("wbuf"), 256}},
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
				},
			},
		},
	}
}

// Stage-0 tail-recursive membership test used when constructing static 256-byte lookup tables.
func xaAirRtW1dInListP(x any, xs any) any {
	if (xs == nil) {
		return nil
	} else if alEqual(x, alHead(xs)) {
		return true
	} else {
		return xaAirRtW1dInListP(x, alTail(xs))
	}
}

// Builds a 256-byte 0/1 classification LUT (whitespace or S-exp delimiters) in reverse countdown order.
func xaAirRtW1dLut256Rev(i any, vals any, acc any) any {
	if (i < 0) {
		return acc
	} else {
		v := func() any { if alTruthy(xaAirRtW1dInListP(i, vals)) { return 1 }; return 0 }()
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
		w := (4294967296 - alWrap((1 << k)))
		b0 := (w & 255)
		b1 := ((w >> 8) & 255)
		b2 := ((w >> 16) & 255)
		b3 := ((w >> 24) & 255)
		return xaAirRtW1dHmaskRev((k - 1), alCons(b0, alCons(b1, alCons(b2, alCons(b3, alCons(0, alCons(0, alCons(0, alCons(0, acc)))))))))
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

// Exports Wave 1 Data static (data ...) forms: canonical empty HAMT map, 256 single-byte strings,
// SHA-256 H0/K tables, scanner LUTs, and data-structure error/formatting strings.
func xaAirRtW1dData() any {
	emptyMapRaw := []any{
		alSym("data"),
		"rt_d_empty_map_raw",
		"raw",
		[]any{168, 24, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 7, 0, 0, 0, 0, 0, 0, 0},
	}
	byteStrs := []any{alSym("data"), "rt_d_byte_strs", "raw", xaAirRtW1dByteStrsRev(255, nil)}
	shaH0 := []any{
		alSym("data"),
		"rt_d_sha_h0",
		"raw",
		xaAirRtW1dU32sToLe([]any{
			1779033703,
			3144134277,
			1013904242,
			2773480762,
			1359893119,
			2600822924,
			528734635,
			1541459225,
		}),
	}
	shaK := []any{
		alSym("data"),
		"rt_d_sha_k",
		"raw",
		xaAirRtW1dU32sToLe([]any{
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
		}),
	}
	shaK64 := []any{
		alSym("data"),
		"rt_d_sha_k64",
		"raw",
		xaAirRtW1dU32sToU64Le([]any{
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
		}),
	}
	lutWs := []any{alSym("data"), "rt_d_lut_ws", "raw", xaAirRtW1dLut256Rev(255, []any{9, 10, 13, 32}, nil)}
	lutDelim := []any{
		alSym("data"),
		"rt_d_lut_delim",
		"raw",
		xaAirRtW1dLut256Rev(255, []any{9, 10, 13, 32, 34, 39, 40, 41, 44, 59, 96}, nil),
	}
	simdWs := []any{
		alSym("data"),
		"rt_d_simd_ws",
		"raw",
		xaAirRtW1dSplats32Rev(reverse([]any{9, 10, 13, 32}), nil),
	}
	simdHmask := []any{alSym("data"), "rt_d_simd_hmask", "raw", xaAirRtW1dHmaskRev(32, nil)}
	simdDelim := []any{
		alSym("data"),
		"rt_d_simd_delim",
		"raw",
		xaAirRtW1dSplats32Rev(reverse([]any{9, 10, 13, 32, 34, 39, 40, 41, 44, 59, 96}), nil),
	}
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
		[]any{alSym("data"), "rt_d_fmt_map_pfx", "string", "#<map:"},
		[]any{alSym("data"), "rt_d_fmt_pid_pfx", "string", "#<pid:"},
		[]any{alSym("data"), "rt_d_fmt_fut", "string", "#<future>"},
		[]any{alSym("data"), "rt_d_fmt_f64v_pfx", "string", "#<f64-vec:"},
		[]any{alSym("data"), "rt_d_fmt_i64v_pfx", "string", "#<i64-vec:"},
		[]any{alSym("data"), "rt_d_fmt_f32v_pfx", "string", "#<f32-vec:"},
		[]any{alSym("data"), "rt_d_fmt_i32v_pfx", "string", "#<i32-vec:"},
		[]any{alSym("data"), "rt_d_fmt_u8v_pfx", "string", "#<u8-vec:"},
		[]any{alSym("data"), "rt_d_fmt_gt", "string", ">"},
		[]any{alSym("data"), "rt_d_fmt_squote", "string", "'"},
		[]any{alSym("data"), "rt_d_fmt_dotch", "string", "."},
		[]any{alSym("data"), "rt_d_fmt_bar", "string", "|"},
		[]any{alSym("data"), "rt_d_fmt_esc_nl", "string", "\\n"},
		[]any{alSym("data"), "rt_d_fmt_esc_tab", "string", "\\t"},
		[]any{alSym("data"), "rt_d_fmt_esc_cr", "string", "\\r"},
		[]any{alSym("data"), "rt_d_w1d_io", "string", "File I/O error\n"},
	}
	return alCons(emptyMapRaw, alCons(byteStrs, alCons(shaH0, alCons(shaK, alCons(shaK64, alCons(lutWs, alCons(lutDelim, alCons(simdWs, alCons(simdHmask, alCons(simdDelim, strs))))))))))
}

// Returns Wave 1 Data error traps, sandbox-tick/nursery checks, bounds validation,
// and numeric/BigInt/f64/f32 value conversion helper routines.
func xaAirRtW1dHelperRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_err_not_map",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_msg_not_map"}},
		},
		[]any{
			alSym("routine"),
			"rt_err_not_slice",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_msg_not_slice"}},
		},
		[]any{
			alSym("routine"),
			"rt_err_depth",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_msg_depth"}},
		},
		[]any{
			alSym("routine"),
			"rt_err_i32_rng",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_msg_i32_rng"}},
		},
		[]any{
			alSym("routine"),
			"rt_err_u8_rng",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_msg_u8_rng"}},
		},
		[]any{
			alSym("routine"),
			"rt_err_vsz",
			[]any{[]any{alSym("mx"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noreturn")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("m1"),
						alSym("val"),
						[]any{
							alSym("call"),
							"rt_str_append2",
							[]any{alSym("data"), "rt_d_ef_vsz1"},
							[]any{
								alSym("call"),
								"rt_b_number_to_string",
								[]any{alSym("fix-word"), []any{alSym("shl"), alSym("mx"), 3}},
							},
						},
					},
					[]any{
						alSym("m2"),
						alSym("val"),
						[]any{alSym("call"), "rt_str_append2", alSym("m1"), []any{alSym("data"), "rt_d_ef_vsz2"}},
					},
				},
				[]any{alSym("tailcall"), "rt_fatal_str", alSym("m2")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_err_not_f64",
			[]any{[]any{alSym("w"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_err_expects", []any{alSym("data"), "rt_d_ef_f64"}, alSym("w")},
		},
		[]any{
			alSym("routine"),
			"rt_err_not_i64v",
			[]any{[]any{alSym("w"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_err_expects", []any{alSym("data"), "rt_d_ef_i64v"}, alSym("w")},
		},
		[]any{
			alSym("routine"),
			"rt_err_not_f64v",
			[]any{[]any{alSym("w"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_err_expects", []any{alSym("data"), "rt_d_ef_f64v"}, alSym("w")},
		},
		[]any{
			alSym("routine"),
			"rt_err_not_f32v",
			[]any{[]any{alSym("w"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_err_expects", []any{alSym("data"), "rt_d_ef_f32v"}, alSym("w")},
		},
		[]any{
			alSym("routine"),
			"rt_err_not_i32v",
			[]any{[]any{alSym("w"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_err_expects", []any{alSym("data"), "rt_d_ef_i32v"}, alSym("w")},
		},
		[]any{
			alSym("routine"),
			"rt_err_not_u8v",
			[]any{[]any{alSym("w"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_err_expects", []any{alSym("data"), "rt_d_ef_u8v"}, alSym("w")},
		},
		[]any{
			alSym("routine"),
			"rt_err_f32add_len",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_msg_f32add_len"}},
		},
		[]any{
			alSym("routine"),
			"rt_err_i32add_len",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_msg_i32add_len"}},
		},
		[]any{
			alSym("routine"),
			"rt_err_nul",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_msg_nul"}},
		},
		[]any{
			alSym("routine"),
			"rt_err_io",
			nil,
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard"), alSym("noreturn")},
			[]any{alSym("tailcall"), "rt_fatal_str", []any{alSym("data"), "rt_d_w1d_io"}},
		},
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
				[]any{alSym("u<="), alSym("u"), 1152921504606846975},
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
				alSym("if"),
				[]any{
					alSym("and"),
					[]any{alSym(">="), alSym("x"), -1152921504606846976},
					[]any{alSym("<="), alSym("x"), 1152921504606846975},
				},
				[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("x"), 3}}},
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
			"rt_w1d_val_to_u64",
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
					[]any{
						alSym("let"),
						[]any{[]any{alSym("v"), alSym("i64"), []any{alSym("sar"), alSym("w"), 3}}},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("v"), 0},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), 0}},
						},
						[]any{alSym("ret"), alSym("v")},
					},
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
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<"), alSym("sign"), 0}, []any{alSym("u>"), alSym("nl"), 2}},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), 0}},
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
						[]any{alSym("ret"), alSym("mag")},
					},
				},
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
			"rt_w1d_val_to_i32",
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
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_i32_rng"}, []any{alSym("ret"), 0}},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("v"), alSym("i64"), []any{alSym("sar"), alSym("w"), 3}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("v"), -2147483648},
							[]any{alSym(">"), alSym("v"), 2147483647},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_i32_rng"}, []any{alSym("ret"), 0}},
					},
					[]any{alSym("ret"), alSym("v")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_val_to_u8",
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
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_u8_rng"}, []any{alSym("ret"), 0}},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("v"), alSym("i64"), []any{alSym("sar"), alSym("w"), 3}}},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<"), alSym("v"), 0}, []any{alSym(">"), alSym("v"), 255}},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_u8_rng"}, []any{alSym("ret"), 0}},
					},
					[]any{alSym("ret"), alSym("v")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_big_to_f64",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("f64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("x")}, 6}},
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
				[]any{
					alSym("if"),
					[]any{alSym("<="), alSym("nl"), 0},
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
				},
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
							[]any{alSym("mant"), alSym("i64"), []any{alSym("shr"), alSym("norm64"), 11}},
							[]any{alSym("rem11"), alSym("i64"), []any{alSym("and"), alSym("norm64"), 2047}},
							[]any{alSym("rnd"), alSym("i64"), []any{alSym("shr"), alSym("rem11"), 10}},
							[]any{
								alSym("stk"),
								alSym("i64"),
								[]any{
									alSym("or"),
									[]any{alSym("and"), alSym("rem11"), 1023},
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
										[]any{alSym("!="), []any{alSym("shr"), alSym("mant"), 53}, 0},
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
								[]any{alSym("bexp"), alSym("i64"), []any{alSym("+"), alSym("exp"), 1023}},
								[]any{
									alSym("fbits"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym(">="), alSym("bexp"), 2047},
										9218868437227405312,
										[]any{
											alSym("or"),
											[]any{alSym("shl"), alSym("bexp"), 52},
											[]any{alSym("and"), alSym("mant"), 4503599627370495},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("sign"), 0},
								[]any{alSym("set!"), alSym("fbits"), []any{alSym("xor"), alSym("fbits"), -9223372036854775808}},
							},
							[]any{alSym("ret"), []any{alSym("bits->f64"), alSym("fbits")}},
						},
					},
				},
			},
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
			"rt_w1d_scalar_f64",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("f64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
									0,
								},
								248,
							},
							216,
						},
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
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 6},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("obj"), alSym("i64"), []any{alSym("-"), alSym("w"), 6}},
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
						[]any{
							alSym("if"),
							[]any{alSym("<="), alSym("nl"), 0},
							[]any{
								alSym("ret"),
								[]any{
									alSym("trunc"),
									alSym("i32"),
									[]any{alSym("if"), []any{alSym("<"), alSym("sign"), 0}, -2147483648, 0},
								},
							},
						},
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
									[]any{alSym("mant"), alSym("i64"), []any{alSym("shr"), alSym("norm64"), 40}},
									[]any{alSym("rem40"), alSym("i64"), []any{alSym("and"), alSym("norm64"), 1099511627775}},
									[]any{alSym("rnd"), alSym("i64"), []any{alSym("shr"), alSym("rem40"), 39}},
									[]any{
										alSym("stk"),
										alSym("i64"),
										[]any{
											alSym("or"),
											[]any{alSym("and"), alSym("rem40"), 549755813887},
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
									alSym("let*"),
									[]any{
										[]any{alSym("bexp"), alSym("i64"), []any{alSym("+"), alSym("exp"), 127}},
										[]any{
											alSym("fbits"),
											alSym("i64"),
											[]any{
												alSym("if"),
												[]any{alSym(">="), alSym("bexp"), 255},
												2139095040,
												[]any{
													alSym("or"),
													[]any{alSym("shl"), alSym("bexp"), 23},
													[]any{alSym("and"), alSym("mant"), 8388607},
												},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("<"), alSym("sign"), 0},
										[]any{alSym("set!"), alSym("fbits"), []any{alSym("or"), alSym("fbits"), 2147483648}},
									},
									[]any{alSym("ret"), []any{alSym("trunc"), alSym("i32"), alSym("fbits")}},
								},
							},
						},
					},
				},
				[]any{alSym("call-void"), "rt_err_not_f64", alSym("w")},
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
	}
}

// Typed Alien-S unsigned lexicographic byte comparator (`rt_w1d_cmp_bytes`, 4-i64 flattened slice ABI, noguard).
// Compares 8 bytes per step (little-endian words: the lowest differing byte is the first difference), then
// one overlapping word ending at `lim` (ranked by its first differing byte); shorter slices use the byte loop; `tie`
// (the length order) is computed first so the lengths are dead in the loops. Every `at`/`load-u64`
// is checked, and the bounds facts (`lim <= len`, loop conditions, `i >= 0`) let the expander drop all checks.
func xaAirRtW1dCmpBytesRoutine() any {
	return xaAirRtSExpand(
		[]any{
			alSym("def"),
			alSym("rt_w1d_cmp_bytes"),
			[]any{
				[]any{alSym("a"), []any{alSym("slice"), alSym("u8")}},
				[]any{alSym("b"), []any{alSym("slice"), alSym("u8")}},
			},
			alSym("->"),
			alSym("i64"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("la"), alSym("i64"), []any{alSym("len"), alSym("a")}},
					[]any{alSym("lb"), alSym("i64"), []any{alSym("len"), alSym("b")}},
					[]any{
						alSym("lim"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("<"), alSym("la"), alSym("lb")}, alSym("la"), alSym("lb")},
					},
					[]any{
						alSym("tie"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("la"), alSym("lb")},
							-1,
							[]any{alSym("if"), []any{alSym(">"), alSym("la"), alSym("lb")}, 1, 0},
						},
					},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("lim"), 8},
					[]any{
						alSym("let*"),
						[]any{[]any{alSym("last"), alSym("i64"), []any{alSym("-"), alSym("lim"), 8}}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("last")},
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{alSym("load-u64"), alSym("a"), alSym("i")},
									[]any{alSym("load-u64"), alSym("b"), alSym("i")},
								},
								[]any{alSym("break")},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("i"), alSym("last")},
							[]any{alSym("set!"), alSym("i"), alSym("last")},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("wa"), alSym("i64"), []any{alSym("load-u64"), alSym("a"), alSym("i")}},
								[]any{alSym("wb"), alSym("i64"), []any{alSym("load-u64"), alSym("b"), alSym("i")}},
								[]any{alSym("x"), alSym("i64"), []any{alSym("bit-xor"), alSym("wa"), alSym("wb")}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("x"), 0},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("low7"), alSym("i64"), 9187201950435737471},
										[]any{
											alSym("y"),
											alSym("i64"),
											[]any{
												alSym("bit-and"),
												[]any{
													alSym("bit-or"),
													[]any{alSym("+"), []any{alSym("bit-and"), alSym("x"), alSym("low7")}, alSym("low7")},
													alSym("x"),
												},
												[]any{alSym("bit-xor"), alSym("low7"), -1},
											},
										},
										[]any{
											alSym("f"),
											alSym("i64"),
											[]any{alSym("bit-and"), alSym("y"), []any{alSym("-"), 0, alSym("y")}},
										},
										[]any{alSym("m"), alSym("i64"), []any{alSym("-"), []any{alSym("shl"), alSym("f"), 1}, 1}},
									},
									[]any{
										alSym("return"),
										[]any{
											alSym("if"),
											[]any{
												alSym("u<"),
												[]any{alSym("bit-and"), alSym("wa"), alSym("m")},
												[]any{alSym("bit-and"), alSym("wb"), alSym("m")},
											},
											-1,
											1,
										},
									},
								},
							},
						},
						[]any{alSym("return"), alSym("tie")},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("lim")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("ca"), alSym("i64"), []any{alSym("at"), alSym("a"), alSym("i")}},
							[]any{alSym("cb"), alSym("i64"), []any{alSym("at"), alSym("b"), alSym("i")}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("ca"), alSym("cb")},
							[]any{alSym("return"), []any{alSym("if"), []any{alSym("<"), alSym("ca"), alSym("cb")}, -1, 1}},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("return"), alSym("tie")},
			},
		},
	)
}

// Typed Alien-S raw byte-slice equality leaf (`rt_w1d_eq_bytes_raw`, 4-i64 flattened slice ABI, noguard).
// Equal lengths of 8+ bytes compare 8-byte words, finishing with one overlapping word ending at `n`;
// shorter slices use the checked byte loop. `n = (len a) = (len b)` and the loop conditions prove every access.
// On x86-64 it tail-calls the 16-byte SSE2 compare rt_w1x_eq_bytes (same result, same read range).
func xaAirRtW1dEqBytesRawRoutine() any {
	return xaAirRtW1dWithX64Arm(xaAirRtW1dEqBytesRawPortable(), []any{
		[]any{
			alSym("tailcall"),
			"rt_w1x_eq_bytes",
			alSym("xa-s-base-a"),
			alSym("xa-s-len-a"),
			alSym("xa-s-base-b"),
			alSym("xa-s-len-b"),
		},
	})
}

// Wraps a `(routine name params -> rets (attrs ...) stmts...)` form's statements as the portable arm of an
// `(impl ...)` whose x86-64 arm is `x86-stmts`.
func xaAirRtW1dWithX64Arm(rform any, x86Stmts any) any {
	return append(
		[]any{nth(0, rform), nth(1, rform), nth(2, rform), nth(3, rform), nth(4, rform), nth(5, rform)},
		[]any{
			[]any{
				alSym("impl"),
				alCons(alSym("x86-64"), x86Stmts),
				alCons(alSym("portable"), alTail(alTail(alTail(alTail(alTail(alTail(rform))))))),
			},
		},
	)
}

// The typed Alien-S portable body of `rt_w1d_eq_bytes_raw` (see xa-air-rt-w1d-eq-bytes-raw-routine).
func xaAirRtW1dEqBytesRawPortable() any {
	return xaAirRtSExpand(
		[]any{
			alSym("def"),
			alSym("rt_w1d_eq_bytes_raw"),
			[]any{
				[]any{alSym("a"), []any{alSym("slice"), alSym("u8")}},
				[]any{alSym("b"), []any{alSym("slice"), alSym("u8")}},
			},
			alSym("->"),
			alSym("i64"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("n"), alSym("i64"), []any{alSym("len"), alSym("a")}},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("n"), []any{alSym("len"), alSym("b")}},
					[]any{alSym("return"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("n"), 8},
					[]any{
						alSym("let*"),
						[]any{[]any{alSym("last"), alSym("i64"), []any{alSym("-"), alSym("n"), 8}}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("last")},
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{alSym("load-u64"), alSym("a"), alSym("i")},
									[]any{alSym("load-u64"), alSym("b"), alSym("i")},
								},
								[]any{alSym("return"), 0},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
						},
						[]any{
							alSym("return"),
							[]any{
								alSym("if"),
								[]any{
									alSym("="),
									[]any{alSym("load-u64"), alSym("a"), alSym("last")},
									[]any{alSym("load-u64"), alSym("b"), alSym("last")},
								},
								1,
								0,
							},
						},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n")},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("at"), alSym("a"), alSym("i")},
							[]any{alSym("at"), alSym("b"), alSym("i")},
						},
						[]any{alSym("return"), 0},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("return"), 1},
			},
		},
	)
}

// Returns Wave 1 Data persistent 32-way HAMT map routines, structural hashing,
// FBIP in-place map updates, and total-order key sorting/range-lookup primitives.
func xaAirRtW1dMapRoutines() any {
	return xaAppendFast(
		[]any{
			[]any{
				alSym("routine"),
				"rt_w1d_hash_hnode",
				[]any{[]any{alSym("hn"), alSym("val")}, []any{alSym("d"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("op"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
						},
						[]any{alSym("hdr"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 0}},
						[]any{
							alSym("nslots"),
							alSym("i64"),
							[]any{alSym("shr"), []any{alSym("-"), []any{alSym("shr"), alSym("hdr"), 8}, 16}, 3},
						},
						[]any{alSym("acc"), alSym("i64"), 0},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("nslots")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("el"),
									alSym("val"),
									[]any{alSym("loadx"), alSym("val"), alSym("op"), alSym("i"), 8, 16},
								},
								[]any{alSym("ew"), alSym("i64"), []any{alSym("val->i64"), alSym("el")}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("ew"), 7}, 1},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("ep"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("ew"), 1}}},
										[]any{
											alSym("hk"),
											alSym("i64"),
											[]any{
												alSym("call"),
												"rt_w1d_hash_d",
												[]any{alSym("load"), alSym("val"), alSym("ep"), 8},
												alSym("d"),
											},
										},
										[]any{
											alSym("hv"),
											alSym("i64"),
											[]any{
												alSym("call"),
												"rt_w1d_hash_d",
												[]any{alSym("load"), alSym("val"), alSym("ep"), 16},
												alSym("d"),
											},
										},
										[]any{
											alSym("p"),
											alSym("i64"),
											[]any{
												alSym("*"),
												[]any{alSym("xor"), []any{alSym("*"), alSym("hk"), 1099511628211}, alSym("hv")},
												1099511628211,
											},
										},
									},
									[]any{alSym("set!"), alSym("acc"), []any{alSym("+"), alSym("acc"), alSym("p")}},
								},
								[]any{
									alSym("set!"),
									alSym("acc"),
									[]any{
										alSym("+"),
										alSym("acc"),
										[]any{alSym("call"), "rt_w1d_hash_hnode", alSym("el"), alSym("d")},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{alSym("ret"), alSym("acc")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_hash_bytes",
				[]any{[]any{alSym("base"), alSym("i64")}, []any{alSym("slen"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("seed"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_hash_seed"}},
								0,
							},
						},
						[]any{alSym("k1"), alSym("i64"), -1800455987208640293},
						[]any{
							alSym("a0"),
							alSym("i64"),
							[]any{alSym("xor"), []any{alSym("xor"), -3750763034362895579, alSym("seed")}, alSym("slen")},
						},
						[]any{
							alSym("h"),
							alSym("i64"),
							[]any{
								alSym("xor"),
								[]any{alSym("*"), alSym("a0"), alSym("k1")},
								[]any{alSym("umulh"), alSym("a0"), alSym("k1")},
							},
						},
						[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("base")}},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<="), []any{alSym("+"), alSym("i"), 8}, alSym("slen")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("w"),
									alSym("i64"),
									[]any{alSym("xor"), []any{alSym("load"), alSym("i64"), alSym("bp"), alSym("i")}, alSym("seed")},
								},
								[]any{alSym("x"), alSym("i64"), []any{alSym("xor"), alSym("h"), alSym("k1")}},
							},
							[]any{
								alSym("set!"),
								alSym("h"),
								[]any{
									alSym("xor"),
									[]any{alSym("*"), alSym("x"), alSym("w")},
									[]any{alSym("umulh"), alSym("x"), alSym("w")},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<="), []any{alSym("+"), alSym("i"), 4}, alSym("slen")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("w"),
									alSym("i64"),
									[]any{
										alSym("xor"),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("bp"), alSym("i")}},
										alSym("seed"),
									},
								},
								[]any{alSym("x"), alSym("i64"), []any{alSym("xor"), alSym("h"), alSym("k1")}},
							},
							[]any{
								alSym("set!"),
								alSym("h"),
								[]any{
									alSym("xor"),
									[]any{alSym("*"), alSym("x"), alSym("w")},
									[]any{alSym("umulh"), alSym("x"), alSym("w")},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 4}},
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("slen")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("b"),
									alSym("i64"),
									[]any{
										alSym("xor"),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("bp"), alSym("i")}},
										alSym("seed"),
									},
								},
								[]any{alSym("x"), alSym("i64"), []any{alSym("xor"), alSym("h"), alSym("k1")}},
							},
							[]any{
								alSym("set!"),
								alSym("h"),
								[]any{
									alSym("xor"),
									[]any{alSym("*"), alSym("x"), alSym("b")},
									[]any{alSym("umulh"), alSym("x"), alSym("b")},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("xf"), alSym("i64"), []any{alSym("xor"), alSym("h"), alSym("seed")}}},
						[]any{
							alSym("ret"),
							[]any{
								alSym("xor"),
								[]any{alSym("*"), alSym("xf"), alSym("k1")},
								[]any{alSym("umulh"), alSym("xf"), alSym("k1")},
							},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_mix_i64",
				[]any{[]any{alSym("v"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("seed"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_hash_seed"}},
								0,
							},
						},
						[]any{
							alSym("h0"),
							alSym("i64"),
							[]any{alSym("xor"), []any{alSym("xor"), alSym("v"), alSym("seed")}, 5871781006564002453},
						},
						[]any{
							alSym("h1"),
							alSym("i64"),
							[]any{
								alSym("*"),
								[]any{alSym("xor"), alSym("h0"), []any{alSym("shr"), alSym("h0"), 3}},
								1099511628211,
							},
						},
						[]any{
							alSym("h2"),
							alSym("i64"),
							[]any{
								alSym("*"),
								[]any{alSym("xor"), alSym("h1"), []any{alSym("shr"), alSym("h1"), 33}},
								1099511628211,
							},
						},
						[]any{
							alSym("h3"),
							alSym("i64"),
							[]any{alSym("xor"), alSym("h2"), []any{alSym("shr"), alSym("h2"), 29}},
						},
					},
					[]any{alSym("ret"), alSym("h3")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_hash_d",
				[]any{[]any{alSym("x"), alSym("val")}, []any{alSym("d"), alSym("i64")}},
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
						[]any{alSym("=="), alSym("tg"), 3},
						[]any{
							alSym("ret"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 3}},
								16,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("tg"), 2},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("os"), alSym("i64"), []any{alSym("-"), alSym("w"), 2}},
								[]any{
									alSym("slen"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("os")}, 8},
								},
							},
							[]any{alSym("tailcall"), "rt_w1d_hash_bytes", []any{alSym("+"), alSym("os"), 16}, alSym("slen")},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("tg"), 4},
						[]any{
							alSym("tailcall"),
							"rt_w1d_mix_i64",
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 4}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("=="), alSym("tg"), 0}, []any{alSym("=="), alSym("tg"), 7}},
						[]any{alSym("tailcall"), "rt_w1d_mix_i64", alSym("w")},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("tg"), 6},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("bp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 6}}},
								[]any{alSym("sign"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("bp"), 8}},
								[]any{alSym("nl"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("bp"), 16}},
								[]any{
									alSym("h"),
									alSym("i64"),
									[]any{alSym("*"), []any{alSym("xor"), -3750763034362895579, alSym("sign")}, 1099511628211},
								},
								[]any{alSym("i"), alSym("i64"), 0},
							},
							[]any{
								alSym("set!"),
								alSym("h"),
								[]any{alSym("*"), []any{alSym("xor"), alSym("h"), alSym("nl")}, 1099511628211},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("nl")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("limb"),
											alSym("i64"),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i32"), alSym("bp"), alSym("i"), 4, 24},
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("h"),
										[]any{alSym("*"), []any{alSym("xor"), alSym("h"), alSym("limb")}, 1099511628211},
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
							},
							[]any{alSym("ret"), alSym("h")},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("tg"), 1},
						[]any{
							alSym("progn"),
							[]any{alSym("if"), []any{alSym("<="), alSym("d"), 0}, []any{alSym("ret"), -3750763034362895579}},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 1}}},
									[]any{
										alSym("h1"),
										alSym("i64"),
										[]any{
											alSym("call"),
											"rt_w1d_hash_d",
											[]any{alSym("load"), alSym("val"), alSym("pp"), 8},
											[]any{alSym("-"), alSym("d"), 1},
										},
									},
									[]any{
										alSym("h2"),
										alSym("i64"),
										[]any{
											alSym("call"),
											"rt_w1d_hash_d",
											[]any{alSym("load"), alSym("val"), alSym("pp"), 16},
											[]any{alSym("-"), alSym("d"), 1},
										},
									},
									[]any{
										alSym("m"),
										alSym("i64"),
										[]any{alSym("*"), []any{alSym("xor"), alSym("h1"), -7046029254386353131}, 1099511628211},
									},
								},
								[]any{
									alSym("ret"),
									[]any{alSym("*"), []any{alSym("xor"), alSym("h2"), alSym("m")}, 1099511628211},
								},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("tg"), 5},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}}},
								[]any{alSym("hdr"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 0}},
								[]any{alSym("sub"), alSym("i64"), []any{alSym("and"), alSym("hdr"), 248}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("sub"), 216},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("bits"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 8}}},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("shl"), alSym("bits"), 1}, 0},
										[]any{alSym("set!"), alSym("bits"), 0},
									},
									[]any{alSym("tailcall"), "rt_w1d_mix_i64", alSym("bits")},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("sub"), 72},
								[]any{alSym("tailcall"), "rt_w1d_mix_i64", []any{alSym("load"), alSym("i64"), alSym("op"), 8}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("sub"), 176},
								[]any{alSym("tailcall"), "rt_w1d_mix_i64", 45061},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("sub"), 200},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("bstr"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("op"), 8}},
										[]any{alSym("off"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 16}},
										[]any{alSym("slen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 24}},
										[]any{alSym("bos"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bstr")}, 2}},
									},
									[]any{
										alSym("tailcall"),
										"rt_w1d_hash_bytes",
										[]any{alSym("+"), []any{alSym("+"), alSym("bos"), 16}, alSym("off")},
										alSym("slen"),
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("sub"), 168},
								[]any{
									alSym("progn"),
									[]any{alSym("if"), []any{alSym("<="), alSym("d"), 0}, []any{alSym("ret"), -3750763034362895579}},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("cnt"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 8}},
											[]any{alSym("root"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("op"), 16}},
											[]any{
												alSym("base_h"),
												alSym("i64"),
												[]any{alSym("xor"), []any{alSym("*"), alSym("cnt"), 1099511628211}, -7046029254386353131},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("val->i64"), alSym("root")}, 7},
											[]any{alSym("ret"), alSym("base_h")},
											[]any{
												alSym("ret"),
												[]any{
													alSym("+"),
													alSym("base_h"),
													[]any{alSym("call"), "rt_w1d_hash_hnode", alSym("root"), []any{alSym("-"), alSym("d"), 1}},
												},
											},
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("sub"), 104},
								[]any{
									alSym("progn"),
									[]any{alSym("if"), []any{alSym("<="), alSym("d"), 0}, []any{alSym("ret"), -3750763034362895579}},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 8}},
											[]any{
												alSym("lim"),
												alSym("i64"),
												[]any{alSym("if"), []any{alSym("<"), alSym("n"), 32}, alSym("n"), 32},
											},
											[]any{
												alSym("h"),
												alSym("i64"),
												[]any{alSym("*"), []any{alSym("xor"), -3750763034362895579, alSym("n")}, 1099511628211},
											},
											[]any{alSym("i"), alSym("i64"), 0},
										},
										[]any{
											alSym("while"),
											[]any{alSym("<"), alSym("i"), alSym("lim")},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("eh"),
														alSym("i64"),
														[]any{
															alSym("call"),
															"rt_w1d_hash_d",
															[]any{alSym("loadx"), alSym("val"), alSym("op"), alSym("i"), 8, 16},
															[]any{alSym("-"), alSym("d"), 1},
														},
													},
												},
												[]any{
													alSym("set!"),
													alSym("h"),
													[]any{alSym("*"), []any{alSym("xor"), alSym("h"), alSym("eh")}, 1099511628211},
												},
												[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
											},
										},
										[]any{alSym("ret"), alSym("h")},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("=="), alSym("sub"), 136}, []any{alSym("=="), alSym("sub"), 56}},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 8}},
										[]any{
											alSym("lim"),
											alSym("i64"),
											[]any{alSym("if"), []any{alSym("<"), alSym("n"), 32}, alSym("n"), 32},
										},
										[]any{
											alSym("h"),
											alSym("i64"),
											[]any{alSym("*"), []any{alSym("xor"), -3750763034362895579, alSym("sub")}, 1099511628211},
										},
										[]any{alSym("i"), alSym("i64"), 0},
									},
									[]any{
										alSym("set!"),
										alSym("h"),
										[]any{alSym("*"), []any{alSym("xor"), alSym("h"), alSym("n")}, 1099511628211},
									},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("i"), alSym("lim")},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("v"),
													alSym("i64"),
													[]any{alSym("loadx"), alSym("i64"), alSym("op"), alSym("i"), 8, 16},
												},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym("=="), alSym("sub"), 56},
													[]any{alSym("=="), []any{alSym("shl"), alSym("v"), 1}, 0},
												},
												[]any{alSym("set!"), alSym("v"), 0},
											},
											[]any{
												alSym("set!"),
												alSym("h"),
												[]any{alSym("*"), []any{alSym("xor"), alSym("h"), alSym("v")}, 1099511628211},
											},
											[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
										},
									},
									[]any{alSym("ret"), alSym("h")},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("=="), alSym("sub"), 88},
									[]any{alSym("=="), alSym("sub"), 184},
									[]any{alSym("=="), alSym("sub"), 248},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 8}},
										[]any{
											alSym("lim"),
											alSym("i64"),
											[]any{alSym("if"), []any{alSym("<"), alSym("n"), 32}, alSym("n"), 32},
										},
										[]any{
											alSym("h"),
											alSym("i64"),
											[]any{alSym("*"), []any{alSym("xor"), -3750763034362895579, alSym("sub")}, 1099511628211},
										},
										[]any{alSym("i"), alSym("i64"), 0},
									},
									[]any{
										alSym("set!"),
										alSym("h"),
										[]any{alSym("*"), []any{alSym("xor"), alSym("h"), alSym("n")}, 1099511628211},
									},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("i"), alSym("lim")},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("ev"), alSym("i64"), 0}},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("sub"), 248},
												[]any{
													alSym("set!"),
													alSym("ev"),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("loadx"), alSym("i8"), alSym("op"), alSym("i"), 1, 16},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("sub"), 184},
													[]any{
														alSym("set!"),
														alSym("ev"),
														[]any{
															alSym("sext"),
															alSym("i64"),
															[]any{alSym("loadx"), alSym("i32"), alSym("op"), alSym("i"), 4, 16},
														},
													},
													[]any{
														alSym("progn"),
														[]any{
															alSym("set!"),
															alSym("ev"),
															[]any{
																alSym("zext"),
																alSym("i64"),
																[]any{alSym("loadx"), alSym("i32"), alSym("op"), alSym("i"), 4, 16},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("=="), []any{alSym("shl"), alSym("ev"), 33}, 0},
															[]any{alSym("set!"), alSym("ev"), 0},
														},
													},
												},
											},
											[]any{
												alSym("set!"),
												alSym("h"),
												[]any{alSym("*"), []any{alSym("xor"), alSym("h"), alSym("ev")}, 1099511628211},
											},
											[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
										},
									},
									[]any{alSym("ret"), alSym("h")},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("=="), alSym("sub"), 120}, []any{alSym("=="), alSym("sub"), 152}},
								[]any{
									alSym("progn"),
									[]any{alSym("if"), []any{alSym("<="), alSym("d"), 0}, []any{alSym("ret"), -3750763034362895579}},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("op_i"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}},
											[]any{
												alSym("n"),
												alSym("i64"),
												[]any{alSym("shr"), []any{alSym("-"), []any{alSym("shr"), alSym("hdr"), 8}, 8}, 3},
											},
											[]any{
												alSym("lim"),
												alSym("i64"),
												[]any{alSym("if"), []any{alSym("<"), alSym("n"), 32}, alSym("n"), 32},
											},
											[]any{
												alSym("h"),
												alSym("i64"),
												[]any{alSym("*"), []any{alSym("xor"), -3750763034362895579, alSym("n")}, 1099511628211},
											},
											[]any{alSym("i"), alSym("i64"), 1},
										},
										[]any{
											alSym("if"),
											[]any{alSym(">"), alSym("lim"), 0},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("s0h"),
														alSym("i64"),
														[]any{
															alSym("call"),
															"rt_w1d_hash_d",
															[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("op_i")}, 8},
															[]any{alSym("-"), alSym("d"), 1},
														},
													},
												},
												[]any{
													alSym("set!"),
													alSym("h"),
													[]any{alSym("*"), []any{alSym("xor"), alSym("h"), alSym("s0h")}, 1099511628211},
												},
											},
										},
										[]any{
											alSym("while"),
											[]any{alSym("<"), alSym("i"), alSym("lim")},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("rv"),
														alSym("i64"),
														[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("op_i")}, alSym("i"), 8, 8},
													},
													[]any{alSym("eh"), alSym("i64"), 0},
												},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("sub"), 120},
													[]any{
														alSym("let"),
														[]any{[]any{alSym("bits"), alSym("i64"), alSym("rv")}},
														[]any{
															alSym("if"),
															[]any{alSym("=="), []any{alSym("shl"), alSym("bits"), 1}, 0},
															[]any{alSym("set!"), alSym("bits"), 0},
														},
														[]any{alSym("set!"), alSym("eh"), []any{alSym("call"), "rt_w1d_mix_i64", alSym("bits")}},
													},
													[]any{
														alSym("if"),
														[]any{alSym("=="), []any{alSym("sar"), []any{alSym("shl"), alSym("rv"), 3}, 3}, alSym("rv")},
														[]any{
															alSym("set!"),
															alSym("eh"),
															[]any{alSym("call"), "rt_w1d_mix_i64", []any{alSym("shl"), alSym("rv"), 3}},
														},
														[]any{
															alSym("let*"),
															[]any{
																[]any{alSym("sign"), alSym("i64"), []any{alSym("if"), []any{alSym(">"), alSym("rv"), 0}, 1, -1}},
																[]any{
																	alSym("mag"),
																	alSym("i64"),
																	[]any{
																		alSym("if"),
																		[]any{alSym(">"), alSym("rv"), 0},
																		alSym("rv"),
																		[]any{alSym("-"), 0, alSym("rv")},
																	},
																},
																[]any{alSym("l0"), alSym("i64"), []any{alSym("and"), alSym("mag"), 4294967295}},
																[]any{alSym("l1"), alSym("i64"), []any{alSym("shr"), alSym("mag"), 32}},
																[]any{
																	alSym("bh0"),
																	alSym("i64"),
																	[]any{alSym("*"), []any{alSym("xor"), -3750763034362895579, alSym("sign")}, 1099511628211},
																},
																[]any{
																	alSym("bh1"),
																	alSym("i64"),
																	[]any{alSym("*"), []any{alSym("xor"), alSym("bh0"), 2}, 1099511628211},
																},
																[]any{
																	alSym("bh2"),
																	alSym("i64"),
																	[]any{alSym("*"), []any{alSym("xor"), alSym("bh1"), alSym("l0")}, 1099511628211},
																},
															},
															[]any{
																alSym("set!"),
																alSym("eh"),
																[]any{alSym("*"), []any{alSym("xor"), alSym("bh2"), alSym("l1")}, 1099511628211},
															},
														},
													},
												},
												[]any{
													alSym("set!"),
													alSym("h"),
													[]any{alSym("*"), []any{alSym("xor"), alSym("h"), alSym("eh")}, 1099511628211},
												},
												[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
											},
										},
										[]any{alSym("ret"), alSym("h")},
									},
								},
							},
							[]any{alSym("tailcall"), "rt_w1d_mix_i64", alSym("sub")},
						},
					},
					[]any{alSym("tailcall"), "rt_w1d_mix_i64", alSym("w")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_val_hash",
				[]any{[]any{alSym("x"), alSym("val")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{alSym("tailcall"), "rt_w1d_hash_d", alSym("x"), 16},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_map_alloc",
				[]any{[]any{alSym("cnt"), alSym("i64")}, []any{alSym("root"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", 24}},
						[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
					},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 0, 6312},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("cnt")},
					[]any{alSym("store"), alSym("val"), alSym("pp"), 16, alSym("root")},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_hnode_mk1",
				[]any{[]any{alSym("bmap"), alSym("i64")}, []any{alSym("s0"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", 24}},
						[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
					},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 0, 6376},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("bmap")},
					[]any{alSym("store"), alSym("val"), alSym("pp"), 16, alSym("s0")},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_hnode_mk2",
				[]any{
					[]any{alSym("bmap"), alSym("i64")},
					[]any{alSym("s0"), alSym("val")},
					[]any{alSym("s1"), alSym("val")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", 32}},
						[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
					},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 0, 8424},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("bmap")},
					[]any{alSym("store"), alSym("val"), alSym("pp"), 16, alSym("s0")},
					[]any{alSym("store"), alSym("val"), alSym("pp"), 24, alSym("s1")},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_hnode_replace",
				[]any{
					[]any{alSym("hn"), alSym("val")},
					[]any{alSym("idx"), alSym("i64")},
					[]any{alSym("newel"), alSym("val")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("totb"),
							alSym("i64"),
							[]any{
								alSym("shr"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
									0,
								},
								8,
							},
						},
						[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
						[]any{alSym("src"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("totb"), 64},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
								[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("src")}},
								[]any{alSym("k"), alSym("i64"), 0},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<="), []any{alSym("+"), alSym("k"), 8}, alSym("totb")},
								[]any{
									alSym("store"),
									alSym("i64"),
									alSym("dp"),
									alSym("k"),
									[]any{alSym("load"), alSym("i64"), alSym("sp"), alSym("k")},
								},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("k"), alSym("totb")},
								[]any{
									alSym("store"),
									alSym("i8"),
									alSym("dp"),
									alSym("k"),
									[]any{alSym("load"), alSym("i8"), alSym("sp"), alSym("k")},
								},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
							},
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), alSym("p")},
							[]any{alSym("i64->ptr"), alSym("src")},
							alSym("totb"),
						},
					},
					[]any{
						alSym("storex"),
						alSym("val"),
						[]any{alSym("i64->ptr"), alSym("p")},
						alSym("idx"),
						8,
						16,
						alSym("newel"),
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_hnode_insert",
				[]any{
					[]any{alSym("hn"), alSym("val")},
					[]any{alSym("idx"), alSym("i64")},
					[]any{alSym("newel"), alSym("val")},
					[]any{alSym("nbmap"), alSym("i64")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("old_totb"),
							alSym("i64"),
							[]any{
								alSym("shr"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
									0,
								},
								8,
							},
						},
						[]any{
							alSym("nslots"),
							alSym("i64"),
							[]any{alSym("shr"), []any{alSym("-"), alSym("old_totb"), 16}, 3},
						},
						[]any{alSym("new_totb"), alSym("i64"), []any{alSym("+"), alSym("old_totb"), 8}},
						[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("new_totb")}},
						[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
						[]any{alSym("src"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("pp"),
						0,
						[]any{alSym("or"), []any{alSym("shl"), alSym("new_totb"), 8}, 232},
					},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("nbmap")},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("idx"), 0},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("nb"), alSym("i64"), []any{alSym("*"), alSym("idx"), 8}}},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("nb"), 64},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("dp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), 16}}},
										[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("src"), 16}}},
										[]any{alSym("k"), alSym("i64"), 0},
									},
									[]any{
										alSym("while"),
										[]any{alSym("<="), []any{alSym("+"), alSym("k"), 8}, alSym("nb")},
										[]any{
											alSym("store"),
											alSym("i64"),
											alSym("dp"),
											alSym("k"),
											[]any{alSym("load"), alSym("i64"), alSym("sp"), alSym("k")},
										},
										[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
									},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("k"), alSym("nb")},
										[]any{
											alSym("store"),
											alSym("i8"),
											alSym("dp"),
											alSym("k"),
											[]any{alSym("load"), alSym("i8"), alSym("sp"), alSym("k")},
										},
										[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
									},
								},
								[]any{
									alSym("memcpy"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), 16}},
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("src"), 16}},
									alSym("nb"),
								},
							},
						},
					},
					[]any{alSym("storex"), alSym("val"), alSym("pp"), alSym("idx"), 8, 16, alSym("newel")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("tail"), alSym("i64"), []any{alSym("-"), alSym("nslots"), alSym("idx")}}},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("tail"), 0},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("nb"), alSym("i64"), []any{alSym("*"), alSym("tail"), 8}}},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("nb"), 64},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("dp"),
												alSym("ptr"),
												[]any{
													alSym("i64->ptr"),
													[]any{alSym("+"), alSym("p"), []any{alSym("+"), 24, []any{alSym("*"), alSym("idx"), 8}}},
												},
											},
											[]any{
												alSym("sp"),
												alSym("ptr"),
												[]any{
													alSym("i64->ptr"),
													[]any{alSym("+"), alSym("src"), []any{alSym("+"), 16, []any{alSym("*"), alSym("idx"), 8}}},
												},
											},
											[]any{alSym("k"), alSym("i64"), 0},
										},
										[]any{
											alSym("while"),
											[]any{alSym("<="), []any{alSym("+"), alSym("k"), 8}, alSym("nb")},
											[]any{
												alSym("store"),
												alSym("i64"),
												alSym("dp"),
												alSym("k"),
												[]any{alSym("load"), alSym("i64"), alSym("sp"), alSym("k")},
											},
											[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
										},
										[]any{
											alSym("while"),
											[]any{alSym("<"), alSym("k"), alSym("nb")},
											[]any{
												alSym("store"),
												alSym("i8"),
												alSym("dp"),
												alSym("k"),
												[]any{alSym("load"), alSym("i8"), alSym("sp"), alSym("k")},
											},
											[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
										},
									},
									[]any{
										alSym("memcpy"),
										[]any{
											alSym("i64->ptr"),
											[]any{alSym("+"), alSym("p"), []any{alSym("+"), 24, []any{alSym("*"), alSym("idx"), 8}}},
										},
										[]any{
											alSym("i64->ptr"),
											[]any{alSym("+"), alSym("src"), []any{alSym("+"), 16, []any{alSym("*"), alSym("idx"), 8}}},
										},
										alSym("nb"),
									},
								},
							},
						},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_hnode_remove",
				[]any{
					[]any{alSym("hn"), alSym("val")},
					[]any{alSym("idx"), alSym("i64")},
					[]any{alSym("nbmap"), alSym("i64")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("old_totb"),
							alSym("i64"),
							[]any{
								alSym("shr"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
									0,
								},
								8,
							},
						},
						[]any{
							alSym("nslots"),
							alSym("i64"),
							[]any{alSym("shr"), []any{alSym("-"), alSym("old_totb"), 16}, 3},
						},
						[]any{alSym("new_totb"), alSym("i64"), []any{alSym("-"), alSym("old_totb"), 8}},
						[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("new_totb")}},
						[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
						[]any{alSym("src"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("pp"),
						0,
						[]any{alSym("or"), []any{alSym("shl"), alSym("new_totb"), 8}, 232},
					},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("nbmap")},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("idx"), 0},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), 16}},
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("src"), 16}},
							[]any{alSym("*"), alSym("idx"), 8},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("tail"),
								alSym("i64"),
								[]any{alSym("-"), []any{alSym("-"), alSym("nslots"), alSym("idx")}, 1},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("tail"), 0},
							[]any{
								alSym("memcpy"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("+"), alSym("p"), []any{alSym("+"), 16, []any{alSym("*"), alSym("idx"), 8}}},
								},
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("+"), alSym("src"), []any{alSym("+"), 24, []any{alSym("*"), alSym("idx"), 8}}},
								},
								[]any{alSym("*"), alSym("tail"), 8},
							},
						},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_hnode_merge2",
				[]any{
					[]any{alSym("p0"), alSym("val")},
					[]any{alSym("p1"), alSym("val")},
					[]any{alSym("h0"), alSym("i64")},
					[]any{alSym("h1"), alSym("i64")},
					[]any{alSym("sh"), alSym("i64")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("sh"), 65},
					[]any{alSym("tailcall"), "rt_w1d_hnode_mk2", 4294967296, alSym("p0"), alSym("p1")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("i0"),
							alSym("i64"),
							[]any{alSym("and"), []any{alSym("shr"), alSym("h0"), alSym("sh")}, 31},
						},
						[]any{
							alSym("i1"),
							alSym("i64"),
							[]any{alSym("and"), []any{alSym("shr"), alSym("h1"), alSym("sh")}, 31},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("i0"), alSym("i1")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("sub"),
									alSym("val"),
									[]any{
										alSym("call"),
										"rt_w1d_hnode_merge2",
										alSym("p0"),
										alSym("p1"),
										alSym("h0"),
										alSym("h1"),
										[]any{alSym("+"), alSym("sh"), 5},
									},
								},
							},
							[]any{alSym("tailcall"), "rt_w1d_hnode_mk1", []any{alSym("shl"), 1, alSym("i0")}, alSym("sub")},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("bm"),
								alSym("i64"),
								[]any{alSym("or"), []any{alSym("shl"), 1, alSym("i0")}, []any{alSym("shl"), 1, alSym("i1")}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("i0"), alSym("i1")},
							[]any{alSym("tailcall"), "rt_w1d_hnode_mk2", alSym("bm"), alSym("p0"), alSym("p1")},
							[]any{alSym("tailcall"), "rt_w1d_hnode_mk2", alSym("bm"), alSym("p1"), alSym("p0")},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_map_find_pair",
				[]any{[]any{alSym("m"), alSym("val")}, []any{alSym("k"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("cur"),
							alSym("val"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("m")}, 5}},
								16,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("val->i64"), alSym("cur")}, 7},
						[]any{alSym("ret"), []any{alSym("i64->val"), 0}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("h"), alSym("i64"), []any{alSym("call"), "rt_val_hash", alSym("k")}},
							[]any{alSym("sh"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("=="), 1, 1},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("cp_i"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 5}},
									[]any{
										alSym("bm"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cp_i")}, 8},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("and"), alSym("bm"), 4294967296}, 0},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("hdr"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("cp_i")}, 0},
											},
											[]any{
												alSym("ns"),
												alSym("i64"),
												[]any{alSym("shr"), []any{alSym("-"), []any{alSym("shr"), alSym("hdr"), 8}, 16}, 3},
											},
											[]any{alSym("i"), alSym("i64"), 0},
										},
										[]any{
											alSym("while"),
											[]any{alSym("<"), alSym("i"), alSym("ns")},
											[]any{
												alSym("let*"),
												[]any{
													[]any{
														alSym("pr"),
														alSym("val"),
														[]any{
															alSym("loadx"),
															alSym("val"),
															[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 5}},
															alSym("i"),
															8,
															16,
														},
													},
													[]any{
														alSym("pk"),
														alSym("val"),
														[]any{
															alSym("load"),
															alSym("val"),
															[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("pr")}, 1}},
															8,
														},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), []any{alSym("call"), "rt_w1d_key_eq", alSym("pk"), alSym("k")}, 0},
													[]any{alSym("ret"), alSym("pr")},
												},
											},
											[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
										},
										[]any{alSym("ret"), []any{alSym("i64->val"), 0}},
									},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("bit_idx"),
											alSym("i64"),
											[]any{alSym("and"), []any{alSym("shr"), alSym("h"), alSym("sh")}, 31},
										},
										[]any{alSym("bit"), alSym("i64"), []any{alSym("shl"), 1, alSym("bit_idx")}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("and"), alSym("bm"), alSym("bit")}, 0},
										[]any{alSym("ret"), []any{alSym("i64->val"), 0}},
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("slot_idx"),
												alSym("i64"),
												[]any{alSym("popcnt"), []any{alSym("and"), alSym("bm"), []any{alSym("-"), alSym("bit"), 1}}},
											},
											[]any{
												alSym("el"),
												alSym("val"),
												[]any{
													alSym("loadx"),
													alSym("val"),
													[]any{alSym("i64->ptr"), alSym("cp_i")},
													alSym("slot_idx"),
													8,
													16,
												},
											},
											[]any{alSym("ew"), alSym("i64"), []any{alSym("val->i64"), alSym("el")}},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("and"), alSym("ew"), 7}, 1},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("pk"),
														alSym("val"),
														[]any{
															alSym("load"),
															alSym("val"),
															[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ew"), 1}},
															8,
														},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), []any{alSym("call"), "rt_w1d_key_eq", alSym("pk"), alSym("k")}, 0},
													[]any{alSym("ret"), alSym("el")},
													[]any{alSym("ret"), []any{alSym("i64->val"), 0}},
												},
											},
										},
										[]any{alSym("set!"), alSym("cur"), alSym("el")},
										[]any{alSym("set!"), alSym("sh"), []any{alSym("+"), alSym("sh"), 5}},
									},
								},
							},
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), 0}},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_hnode_subset",
				[]any{[]any{alSym("hn"), alSym("val")}, []any{alSym("m2"), alSym("val")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("hdr"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
								0,
							},
						},
						[]any{
							alSym("ns"),
							alSym("i64"),
							[]any{alSym("shr"), []any{alSym("-"), []any{alSym("shr"), alSym("hdr"), 8}, 16}, 3},
						},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("ns")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("el"),
									alSym("val"),
									[]any{
										alSym("loadx"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
										alSym("i"),
										8,
										16,
									},
								},
								[]any{alSym("ew"), alSym("i64"), []any{alSym("val->i64"), alSym("el")}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("ew"), 7}, 1},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("pr_i"), alSym("i64"), []any{alSym("-"), alSym("ew"), 1}},
										[]any{
											alSym("k"),
											alSym("val"),
											[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("pr_i")}, 8},
										},
										[]any{
											alSym("v1"),
											alSym("val"),
											[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("pr_i")}, 16},
										},
										[]any{
											alSym("f"),
											alSym("val"),
											[]any{alSym("call"), "rt_w1d_map_find_pair", alSym("m2"), alSym("k")},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("val->i64"), alSym("f")}, 0},
										[]any{alSym("ret"), 0},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("v2"),
												alSym("val"),
												[]any{
													alSym("load"),
													alSym("val"),
													[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("f")}, 1}},
													16,
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("call"), "rt_equal_bool", alSym("v1"), alSym("v2")}, 0},
											[]any{alSym("ret"), 0},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("call"), "rt_w1d_hnode_subset", alSym("el"), alSym("m2")}, 0},
									[]any{alSym("ret"), 0},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{alSym("ret"), 1},
				},
			},
			[]any{
				alSym("routine"),
				"rt_b_make_map",
				nil,
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("ret"),
					[]any{
						alSym("i64->val"),
						[]any{alSym("or"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_empty_map_raw"}}, 5},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_b_mapp",
				[]any{[]any{alSym("x"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
						[]any{alSym("ret"), []any{nil}},
					},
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
							alSym("ret"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("hdr"), 248}, 168},
								[]any{alSym("true")},
								[]any{nil},
							},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_b_map_len",
				[]any{[]any{alSym("m"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("m")}}},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_map"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("op"), 0}, 248},
								168,
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_err_not_map"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
						[]any{
							alSym("ret"),
							[]any{
								alSym("fix-word"),
								[]any{alSym("shl"), []any{alSym("load"), alSym("i64"), alSym("op"), 8}, 3},
							},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_b_map_get_raw",
				[]any{[]any{alSym("m"), alSym("val")}, []any{alSym("k"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("f"),
							alSym("val"),
							[]any{alSym("call"), "rt_w1d_map_find_pair", alSym("m"), alSym("k")},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("val->i64"), alSym("f")}, 0},
						[]any{alSym("ret"), []any{nil}},
						[]any{
							alSym("ret"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("f")}, 1}},
								16,
							},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_b_map_has_raw",
				[]any{[]any{alSym("m"), alSym("val")}, []any{alSym("k"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("f"),
							alSym("val"),
							[]any{alSym("call"), "rt_w1d_map_find_pair", alSym("m"), alSym("k")},
						},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("val->i64"), alSym("f")}, 0},
							[]any{nil},
							[]any{alSym("true")},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_b_map_get",
				[]any{[]any{alSym("m"), alSym("val")}, []any{alSym("k"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("m")}}},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_map"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
									0,
								},
								248,
							},
							168,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_map"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{alSym("tailcall"), "rt_b_map_get_raw", alSym("m"), alSym("k")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_b_map_has",
				[]any{[]any{alSym("m"), alSym("val")}, []any{alSym("k"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("m")}}},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_map"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
									0,
								},
								248,
							},
							168,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_map"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{alSym("tailcall"), "rt_b_map_has_raw", alSym("m"), alSym("k")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_map_sym_find",
				[]any{[]any{alSym("m"), alSym("val")}, []any{alSym("symk"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("mp"),
							alSym("ptr"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("m")}, 5}},
						},
						[]any{alSym("cur"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("mp"), 16}},
						[]any{alSym("kw"), alSym("i64"), []any{alSym("val->i64"), alSym("symk")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("val->i64"), alSym("cur")}, 7},
						[]any{alSym("ret"), []any{alSym("i64->val"), 0}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("kw"), 7}, 3},
						[]any{alSym("tailcall"), "rt_w1d_map_find_pair", alSym("m"), alSym("symk")},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("h"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("kw"), 3}},
									16,
								},
							},
							[]any{alSym("sh"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("=="), 1, 1},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("cp"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 5}},
									},
									[]any{alSym("bm"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("cp"), 8}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("and"), alSym("bm"), 4294967296}, 0},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("hdr"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("cp"), 0}},
											[]any{
												alSym("ns"),
												alSym("i64"),
												[]any{alSym("shr"), []any{alSym("-"), []any{alSym("shr"), alSym("hdr"), 8}, 16}, 3},
											},
											[]any{alSym("i"), alSym("i64"), 0},
										},
										[]any{
											alSym("while"),
											[]any{alSym("<"), alSym("i"), alSym("ns")},
											[]any{
												alSym("let*"),
												[]any{
													[]any{
														alSym("pr"),
														alSym("val"),
														[]any{alSym("loadx"), alSym("val"), alSym("cp"), alSym("i"), 8, 16},
													},
													[]any{
														alSym("pk"),
														alSym("val"),
														[]any{
															alSym("load"),
															alSym("val"),
															[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("pr")}, 1}},
															8,
														},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("=="), []any{alSym("val->i64"), alSym("pk")}, alSym("kw")},
													[]any{alSym("ret"), alSym("pr")},
												},
											},
											[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
										},
										[]any{alSym("ret"), []any{alSym("i64->val"), 0}},
									},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("bit_idx"),
											alSym("i64"),
											[]any{alSym("and"), []any{alSym("shr"), alSym("h"), alSym("sh")}, 31},
										},
										[]any{alSym("bit"), alSym("i64"), []any{alSym("shl"), 1, alSym("bit_idx")}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("and"), alSym("bm"), alSym("bit")}, 0},
										[]any{alSym("ret"), []any{alSym("i64->val"), 0}},
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("slot_idx"),
												alSym("i64"),
												[]any{alSym("popcnt"), []any{alSym("and"), alSym("bm"), []any{alSym("-"), alSym("bit"), 1}}},
											},
											[]any{
												alSym("el"),
												alSym("val"),
												[]any{alSym("loadx"), alSym("val"), alSym("cp"), alSym("slot_idx"), 8, 16},
											},
											[]any{alSym("ew"), alSym("i64"), []any{alSym("val->i64"), alSym("el")}},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("and"), alSym("ew"), 7}, 1},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("pk"),
														alSym("val"),
														[]any{
															alSym("load"),
															alSym("val"),
															[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ew"), 1}},
															8,
														},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("=="), []any{alSym("val->i64"), alSym("pk")}, alSym("kw")},
													[]any{alSym("ret"), alSym("el")},
													[]any{alSym("ret"), []any{alSym("i64->val"), 0}},
												},
											},
										},
										[]any{alSym("set!"), alSym("cur"), alSym("el")},
										[]any{alSym("set!"), alSym("sh"), []any{alSym("+"), alSym("sh"), 5}},
									},
								},
							},
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), 0}},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_b_map_get_sym_raw",
				[]any{[]any{alSym("m"), alSym("val")}, []any{alSym("k"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("f"),
							alSym("val"),
							[]any{alSym("call"), "rt_w1d_map_sym_find", alSym("m"), alSym("k")},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("val->i64"), alSym("f")}, 0},
						[]any{alSym("ret"), []any{nil}},
						[]any{
							alSym("ret"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("f")}, 1}},
								16,
							},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_b_map_has_sym_raw",
				[]any{[]any{alSym("m"), alSym("val")}, []any{alSym("k"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("f"),
							alSym("val"),
							[]any{alSym("call"), "rt_w1d_map_sym_find", alSym("m"), alSym("k")},
						},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("val->i64"), alSym("f")}, 0},
							[]any{nil},
							[]any{alSym("true")},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_hnode_put",
				[]any{
					[]any{alSym("hn"), alSym("val")},
					[]any{alSym("h"), alSym("i64")},
					[]any{alSym("sh"), alSym("i64")},
					[]any{alSym("k"), alSym("val")},
					[]any{alSym("v"), alSym("val")},
				},
				alSym("->"),
				[]any{alSym("val"), alSym("i64")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("bm"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("bm"), 4294967296}, 0},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("hdr"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
										0,
									},
								},
								[]any{
									alSym("ns"),
									alSym("i64"),
									[]any{alSym("shr"), []any{alSym("-"), []any{alSym("shr"), alSym("hdr"), 8}, 16}, 3},
								},
								[]any{alSym("i"), alSym("i64"), 0},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("ns")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("pr"),
											alSym("val"),
											[]any{
												alSym("loadx"),
												alSym("val"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
												alSym("i"),
												8,
												16,
											},
										},
										[]any{
											alSym("pk"),
											alSym("val"),
											[]any{
												alSym("load"),
												alSym("val"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("pr")}, 1}},
												8,
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("call"), "rt_w1d_key_eq", alSym("pk"), alSym("k")}, 0},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("pv"),
													alSym("val"),
													[]any{
														alSym("load"),
														alSym("val"),
														[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("pr")}, 1}},
														16,
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), []any{alSym("val->i64"), alSym("pv")}, []any{alSym("val->i64"), alSym("v")}},
												[]any{alSym("ret"), alSym("hn"), 0},
											},
											[]any{
												alSym("let*"),
												[]any{
													[]any{alSym("npr"), alSym("val"), []any{alSym("call"), "rt_b_cons", alSym("k"), alSym("v")}},
													[]any{
														alSym("nhn"),
														alSym("val"),
														[]any{alSym("call"), "rt_w1d_hnode_replace", alSym("hn"), alSym("i"), alSym("npr")},
													},
												},
												[]any{alSym("ret"), alSym("nhn"), 0},
											},
										},
									},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("npr"), alSym("val"), []any{alSym("call"), "rt_b_cons", alSym("k"), alSym("v")}},
									[]any{
										alSym("nhn"),
										alSym("val"),
										[]any{alSym("call"), "rt_w1d_hnode_insert", alSym("hn"), alSym("ns"), alSym("npr"), 4294967296},
									},
								},
								[]any{alSym("ret"), alSym("nhn"), 1},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("bit_idx"),
								alSym("i64"),
								[]any{alSym("and"), []any{alSym("shr"), alSym("h"), alSym("sh")}, 31},
							},
							[]any{alSym("bit"), alSym("i64"), []any{alSym("shl"), 1, alSym("bit_idx")}},
							[]any{
								alSym("slot_idx"),
								alSym("i64"),
								[]any{alSym("popcnt"), []any{alSym("and"), alSym("bm"), []any{alSym("-"), alSym("bit"), 1}}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("bm"), alSym("bit")}, 0},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("npr"), alSym("val"), []any{alSym("call"), "rt_b_cons", alSym("k"), alSym("v")}},
									[]any{
										alSym("nhn"),
										alSym("val"),
										[]any{
											alSym("call"),
											"rt_w1d_hnode_insert",
											alSym("hn"),
											alSym("slot_idx"),
											alSym("npr"),
											[]any{alSym("or"), alSym("bm"), alSym("bit")},
										},
									},
								},
								[]any{alSym("ret"), alSym("nhn"), 1},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("el"),
									alSym("val"),
									[]any{
										alSym("loadx"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
										alSym("slot_idx"),
										8,
										16,
									},
								},
								[]any{alSym("ew"), alSym("i64"), []any{alSym("val->i64"), alSym("el")}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("and"), alSym("ew"), 7}, 1},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("nc"), alSym("val")}, []any{alSym("added"), alSym("i64")}},
									[]any{
										alSym("call"),
										"rt_w1d_hnode_put",
										alSym("el"),
										alSym("h"),
										[]any{alSym("+"), alSym("sh"), 5},
										alSym("k"),
										alSym("v"),
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("val->i64"), alSym("nc")}, []any{alSym("val->i64"), alSym("el")}},
										[]any{alSym("ret"), alSym("hn"), 0},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("nhn"),
												alSym("val"),
												[]any{alSym("call"), "rt_w1d_hnode_replace", alSym("hn"), alSym("slot_idx"), alSym("nc")},
											},
										},
										[]any{alSym("ret"), alSym("nhn"), alSym("added")},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("pk"),
										alSym("val"),
										[]any{
											alSym("load"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ew"), 1}},
											8,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("call"), "rt_w1d_key_eq", alSym("pk"), alSym("k")}, 0},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("pv"),
												alSym("val"),
												[]any{
													alSym("load"),
													alSym("val"),
													[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("el")}, 1}},
													16,
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("val->i64"), alSym("pv")}, []any{alSym("val->i64"), alSym("v")}},
											[]any{alSym("ret"), alSym("hn"), 0},
										},
										[]any{
											alSym("let*"),
											[]any{
												[]any{alSym("npr"), alSym("val"), []any{alSym("call"), "rt_b_cons", alSym("k"), alSym("v")}},
												[]any{
													alSym("nhn"),
													alSym("val"),
													[]any{alSym("call"), "rt_w1d_hnode_replace", alSym("hn"), alSym("slot_idx"), alSym("npr")},
												},
											},
											[]any{alSym("ret"), alSym("nhn"), 0},
										},
									},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("npr"), alSym("val"), []any{alSym("call"), "rt_b_cons", alSym("k"), alSym("v")}},
										[]any{
											alSym("h_old"),
											alSym("i64"),
											[]any{
												alSym("call"),
												"rt_val_hash",
												[]any{
													alSym("load"),
													alSym("val"),
													[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("el")}, 1}},
													8,
												},
											},
										},
										[]any{
											alSym("sub"),
											alSym("val"),
											[]any{
												alSym("call"),
												"rt_w1d_hnode_merge2",
												alSym("el"),
												alSym("npr"),
												alSym("h_old"),
												alSym("h"),
												[]any{alSym("+"), alSym("sh"), 5},
											},
										},
										[]any{
											alSym("nhn"),
											alSym("val"),
											[]any{alSym("call"), "rt_w1d_hnode_replace", alSym("hn"), alSym("slot_idx"), alSym("sub")},
										},
									},
									[]any{alSym("ret"), alSym("nhn"), 1},
								},
							},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_b_map_put",
				[]any{
					[]any{alSym("m"), alSym("val")},
					[]any{alSym("k"), alSym("val")},
					[]any{alSym("v"), alSym("val")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("m")}}},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_map"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
									0,
								},
								248,
							},
							168,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_map"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("h"), alSym("i64"), []any{alSym("call"), "rt_val_hash", alSym("k")}},
							[]any{
								alSym("root"),
								alSym("val"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("m")}, 5}},
									16,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("val->i64"), alSym("root")}, 7},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("pr"), alSym("val"), []any{alSym("call"), "rt_b_cons", alSym("k"), alSym("v")}},
									[]any{
										alSym("hn"),
										alSym("val"),
										[]any{
											alSym("call"),
											"rt_w1d_hnode_mk1",
											[]any{alSym("shl"), 1, []any{alSym("and"), alSym("h"), 31}},
											alSym("pr"),
										},
									},
								},
								[]any{alSym("tailcall"), "rt_w1d_map_alloc", 1, alSym("hn")},
							},
						},
						[]any{
							alSym("let-mv"),
							[]any{[]any{alSym("nroot"), alSym("val")}, []any{alSym("added"), alSym("i64")}},
							[]any{alSym("call"), "rt_w1d_hnode_put", alSym("root"), alSym("h"), 0, alSym("k"), alSym("v")},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{alSym("val->i64"), alSym("nroot")},
									[]any{alSym("val->i64"), alSym("root")},
								},
								[]any{alSym("ret"), alSym("m")},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("cnt"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("m")}, 5}},
											8,
										},
									},
								},
								[]any{
									alSym("tailcall"),
									"rt_w1d_map_alloc",
									[]any{alSym("+"), alSym("cnt"), alSym("added")},
									alSym("nroot"),
								},
							},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_fbip_hnode_put",
				[]any{
					[]any{alSym("hn"), alSym("val")},
					[]any{alSym("h"), alSym("i64")},
					[]any{alSym("sh"), alSym("i64")},
					[]any{alSym("k"), alSym("val")},
					[]any{alSym("v"), alSym("val")},
					[]any{alSym("own_lo"), alSym("i64")},
				},
				alSym("->"),
				[]any{alSym("val"), alSym("i64")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("bm"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("bm"), 4294967296}, 0},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("hdr"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
										0,
									},
								},
								[]any{
									alSym("ns"),
									alSym("i64"),
									[]any{alSym("shr"), []any{alSym("-"), []any{alSym("shr"), alSym("hdr"), 8}, 16}, 3},
								},
								[]any{alSym("i"), alSym("i64"), 0},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("ns")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("pr"),
											alSym("val"),
											[]any{
												alSym("loadx"),
												alSym("val"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
												alSym("i"),
												8,
												16,
											},
										},
										[]any{
											alSym("pk"),
											alSym("val"),
											[]any{
												alSym("load"),
												alSym("val"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("pr")}, 1}},
												8,
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("call"), "rt_w1d_key_eq", alSym("pk"), alSym("k")}, 0},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("pv"),
													alSym("val"),
													[]any{
														alSym("load"),
														alSym("val"),
														[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("pr")}, 1}},
														16,
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), []any{alSym("val->i64"), alSym("pv")}, []any{alSym("val->i64"), alSym("v")}},
												[]any{alSym("ret"), alSym("hn"), 0},
											},
											[]any{
												alSym("let*"),
												[]any{
													[]any{alSym("ns0"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
													[]any{alSym("ab0"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-base")}},
													[]any{alSym("ne0"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
													[]any{
														alSym("lo0a"),
														alSym("i64"),
														[]any{
															alSym("select"),
															[]any{alSym("u<"), alSym("ns0"), alSym("ab0")},
															alSym("ab0"),
															alSym("ns0"),
														},
													},
													[]any{
														alSym("lo0"),
														alSym("i64"),
														[]any{
															alSym("select"),
															[]any{alSym("u<"), alSym("lo0a"), alSym("own_lo")},
															alSym("own_lo"),
															alSym("lo0a"),
														},
													},
													[]any{
														alSym("nsz0"),
														alSym("i64"),
														[]any{
															alSym("select"),
															[]any{alSym("u>"), alSym("ne0"), alSym("lo0")},
															[]any{alSym("-"), alSym("ne0"), alSym("lo0")},
															0,
														},
													},
													[]any{alSym("pr_i"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("pr")}, 1}},
												},
												[]any{
													alSym("if"),
													[]any{alSym("u<"), []any{alSym("-"), alSym("pr_i"), alSym("lo0")}, alSym("nsz0")},
													[]any{
														alSym("progn"),
														[]any{
															alSym("if"),
															[]any{alSym("!="), []any{alSym("val->i64"), alSym("pk")}, []any{alSym("val->i64"), alSym("k")}},
															[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("pr_i")}, 8, alSym("k")},
														},
														[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("pr_i")}, 16, alSym("v")},
														[]any{alSym("ret"), alSym("hn"), 0},
													},
												},
											},
											[]any{
												alSym("let*"),
												[]any{
													[]any{alSym("npr"), alSym("val"), []any{alSym("call"), "rt_b_cons", alSym("k"), alSym("v")}},
													[]any{alSym("ns1"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
													[]any{alSym("ab1"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-base")}},
													[]any{alSym("ne1"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
													[]any{
														alSym("lo1a"),
														alSym("i64"),
														[]any{
															alSym("select"),
															[]any{alSym("u<"), alSym("ns1"), alSym("ab1")},
															alSym("ab1"),
															alSym("ns1"),
														},
													},
													[]any{
														alSym("lo1"),
														alSym("i64"),
														[]any{
															alSym("select"),
															[]any{alSym("u<"), alSym("lo1a"), alSym("own_lo")},
															alSym("own_lo"),
															alSym("lo1a"),
														},
													},
													[]any{
														alSym("nsz1"),
														alSym("i64"),
														[]any{
															alSym("select"),
															[]any{alSym("u>"), alSym("ne1"), alSym("lo1")},
															[]any{alSym("-"), alSym("ne1"), alSym("lo1")},
															0,
														},
													},
													[]any{alSym("hn_i"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
												},
												[]any{
													alSym("if"),
													[]any{alSym("u<"), []any{alSym("-"), alSym("hn_i"), alSym("lo1")}, alSym("nsz1")},
													[]any{
														alSym("progn"),
														[]any{
															alSym("storex"),
															alSym("val"),
															[]any{alSym("i64->ptr"), alSym("hn_i")},
															alSym("i"),
															8,
															16,
															alSym("npr"),
														},
														[]any{alSym("ret"), alSym("hn"), 0},
													},
												},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("nhn"),
															alSym("val"),
															[]any{alSym("call"), "rt_w1d_hnode_replace", alSym("hn"), alSym("i"), alSym("npr")},
														},
													},
													[]any{alSym("ret"), alSym("nhn"), 0},
												},
											},
										},
									},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("npr"), alSym("val"), []any{alSym("call"), "rt_b_cons", alSym("k"), alSym("v")}},
									[]any{
										alSym("nhn"),
										alSym("val"),
										[]any{alSym("call"), "rt_w1d_hnode_insert", alSym("hn"), alSym("ns"), alSym("npr"), 4294967296},
									},
								},
								[]any{alSym("ret"), alSym("nhn"), 1},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("bit_idx"),
								alSym("i64"),
								[]any{alSym("and"), []any{alSym("shr"), alSym("h"), alSym("sh")}, 31},
							},
							[]any{alSym("bit"), alSym("i64"), []any{alSym("shl"), 1, alSym("bit_idx")}},
							[]any{
								alSym("slot_idx"),
								alSym("i64"),
								[]any{alSym("popcnt"), []any{alSym("and"), alSym("bm"), []any{alSym("-"), alSym("bit"), 1}}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("bm"), alSym("bit")}, 0},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("npr"), alSym("val"), []any{alSym("call"), "rt_b_cons", alSym("k"), alSym("v")}},
									[]any{
										alSym("nhn"),
										alSym("val"),
										[]any{
											alSym("call"),
											"rt_w1d_hnode_insert",
											alSym("hn"),
											alSym("slot_idx"),
											alSym("npr"),
											[]any{alSym("or"), alSym("bm"), alSym("bit")},
										},
									},
								},
								[]any{alSym("ret"), alSym("nhn"), 1},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("el"),
									alSym("val"),
									[]any{
										alSym("loadx"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
										alSym("slot_idx"),
										8,
										16,
									},
								},
								[]any{alSym("ew"), alSym("i64"), []any{alSym("val->i64"), alSym("el")}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("and"), alSym("ew"), 7}, 1},
								[]any{
									alSym("let-mv"),
									[]any{[]any{alSym("nc"), alSym("val")}, []any{alSym("added"), alSym("i64")}},
									[]any{
										alSym("call"),
										"rt_w1d_fbip_hnode_put",
										alSym("el"),
										alSym("h"),
										[]any{alSym("+"), alSym("sh"), 5},
										alSym("k"),
										alSym("v"),
										alSym("own_lo"),
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("val->i64"), alSym("nc")}, []any{alSym("val->i64"), alSym("el")}},
										[]any{alSym("ret"), alSym("hn"), alSym("added")},
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("ns1"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
											[]any{alSym("ab1"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-base")}},
											[]any{alSym("ne1"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
											[]any{
												alSym("lo1a"),
												alSym("i64"),
												[]any{
													alSym("select"),
													[]any{alSym("u<"), alSym("ns1"), alSym("ab1")},
													alSym("ab1"),
													alSym("ns1"),
												},
											},
											[]any{
												alSym("lo1"),
												alSym("i64"),
												[]any{
													alSym("select"),
													[]any{alSym("u<"), alSym("lo1a"), alSym("own_lo")},
													alSym("own_lo"),
													alSym("lo1a"),
												},
											},
											[]any{
												alSym("nsz1"),
												alSym("i64"),
												[]any{
													alSym("select"),
													[]any{alSym("u>"), alSym("ne1"), alSym("lo1")},
													[]any{alSym("-"), alSym("ne1"), alSym("lo1")},
													0,
												},
											},
											[]any{alSym("hn_i"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
										},
										[]any{
											alSym("if"),
											[]any{alSym("u<"), []any{alSym("-"), alSym("hn_i"), alSym("lo1")}, alSym("nsz1")},
											[]any{
												alSym("progn"),
												[]any{
													alSym("storex"),
													alSym("val"),
													[]any{alSym("i64->ptr"), alSym("hn_i")},
													alSym("slot_idx"),
													8,
													16,
													alSym("nc"),
												},
												[]any{alSym("ret"), alSym("hn"), alSym("added")},
											},
										},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("nhn"),
												alSym("val"),
												[]any{alSym("call"), "rt_w1d_hnode_replace", alSym("hn"), alSym("slot_idx"), alSym("nc")},
											},
										},
										[]any{alSym("ret"), alSym("nhn"), alSym("added")},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("pk"),
										alSym("val"),
										[]any{
											alSym("load"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ew"), 1}},
											8,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), []any{alSym("call"), "rt_w1d_key_eq", alSym("pk"), alSym("k")}, 0},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("pv"),
												alSym("val"),
												[]any{
													alSym("load"),
													alSym("val"),
													[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("el")}, 1}},
													16,
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("val->i64"), alSym("pv")}, []any{alSym("val->i64"), alSym("v")}},
											[]any{alSym("ret"), alSym("hn"), 0},
										},
										[]any{
											alSym("let*"),
											[]any{
												[]any{alSym("ns0"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
												[]any{alSym("ab0"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-base")}},
												[]any{alSym("ne0"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
												[]any{
													alSym("lo0a"),
													alSym("i64"),
													[]any{
														alSym("select"),
														[]any{alSym("u<"), alSym("ns0"), alSym("ab0")},
														alSym("ab0"),
														alSym("ns0"),
													},
												},
												[]any{
													alSym("lo0"),
													alSym("i64"),
													[]any{
														alSym("select"),
														[]any{alSym("u<"), alSym("lo0a"), alSym("own_lo")},
														alSym("own_lo"),
														alSym("lo0a"),
													},
												},
												[]any{
													alSym("nsz0"),
													alSym("i64"),
													[]any{
														alSym("select"),
														[]any{alSym("u>"), alSym("ne0"), alSym("lo0")},
														[]any{alSym("-"), alSym("ne0"), alSym("lo0")},
														0,
													},
												},
												[]any{alSym("el_i"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("el")}, 1}},
											},
											[]any{
												alSym("if"),
												[]any{alSym("u<"), []any{alSym("-"), alSym("el_i"), alSym("lo0")}, alSym("nsz0")},
												[]any{
													alSym("progn"),
													[]any{
														alSym("if"),
														[]any{alSym("!="), []any{alSym("val->i64"), alSym("pk")}, []any{alSym("val->i64"), alSym("k")}},
														[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("el_i")}, 8, alSym("k")},
													},
													[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("el_i")}, 16, alSym("v")},
													[]any{alSym("ret"), alSym("hn"), 0},
												},
											},
										},
										[]any{
											alSym("let*"),
											[]any{
												[]any{alSym("npr"), alSym("val"), []any{alSym("call"), "rt_b_cons", alSym("k"), alSym("v")}},
												[]any{alSym("ns1"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
												[]any{alSym("ab1"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-base")}},
												[]any{alSym("ne1"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
												[]any{
													alSym("lo1a"),
													alSym("i64"),
													[]any{
														alSym("select"),
														[]any{alSym("u<"), alSym("ns1"), alSym("ab1")},
														alSym("ab1"),
														alSym("ns1"),
													},
												},
												[]any{
													alSym("lo1"),
													alSym("i64"),
													[]any{
														alSym("select"),
														[]any{alSym("u<"), alSym("lo1a"), alSym("own_lo")},
														alSym("own_lo"),
														alSym("lo1a"),
													},
												},
												[]any{
													alSym("nsz1"),
													alSym("i64"),
													[]any{
														alSym("select"),
														[]any{alSym("u>"), alSym("ne1"), alSym("lo1")},
														[]any{alSym("-"), alSym("ne1"), alSym("lo1")},
														0,
													},
												},
												[]any{alSym("hn_i"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
											},
											[]any{
												alSym("if"),
												[]any{alSym("u<"), []any{alSym("-"), alSym("hn_i"), alSym("lo1")}, alSym("nsz1")},
												[]any{
													alSym("progn"),
													[]any{
														alSym("storex"),
														alSym("val"),
														[]any{alSym("i64->ptr"), alSym("hn_i")},
														alSym("slot_idx"),
														8,
														16,
														alSym("npr"),
													},
													[]any{alSym("ret"), alSym("hn"), 0},
												},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("nhn"),
														alSym("val"),
														[]any{alSym("call"), "rt_w1d_hnode_replace", alSym("hn"), alSym("slot_idx"), alSym("npr")},
													},
												},
												[]any{alSym("ret"), alSym("nhn"), 0},
											},
										},
									},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("npr"), alSym("val"), []any{alSym("call"), "rt_b_cons", alSym("k"), alSym("v")}},
										[]any{
											alSym("h_old"),
											alSym("i64"),
											[]any{
												alSym("call"),
												"rt_val_hash",
												[]any{
													alSym("load"),
													alSym("val"),
													[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("el")}, 1}},
													8,
												},
											},
										},
										[]any{
											alSym("sub"),
											alSym("val"),
											[]any{
												alSym("call"),
												"rt_w1d_hnode_merge2",
												alSym("el"),
												alSym("npr"),
												alSym("h_old"),
												alSym("h"),
												[]any{alSym("+"), alSym("sh"), 5},
											},
										},
										[]any{alSym("ns1"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
										[]any{alSym("ab1"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-base")}},
										[]any{alSym("ne1"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
										[]any{
											alSym("lo1a"),
											alSym("i64"),
											[]any{
												alSym("select"),
												[]any{alSym("u<"), alSym("ns1"), alSym("ab1")},
												alSym("ab1"),
												alSym("ns1"),
											},
										},
										[]any{
											alSym("lo1"),
											alSym("i64"),
											[]any{
												alSym("select"),
												[]any{alSym("u<"), alSym("lo1a"), alSym("own_lo")},
												alSym("own_lo"),
												alSym("lo1a"),
											},
										},
										[]any{
											alSym("nsz1"),
											alSym("i64"),
											[]any{
												alSym("select"),
												[]any{alSym("u>"), alSym("ne1"), alSym("lo1")},
												[]any{alSym("-"), alSym("ne1"), alSym("lo1")},
												0,
											},
										},
										[]any{alSym("hn_i"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("u<"), []any{alSym("-"), alSym("hn_i"), alSym("lo1")}, alSym("nsz1")},
										[]any{
											alSym("progn"),
											[]any{
												alSym("storex"),
												alSym("val"),
												[]any{alSym("i64->ptr"), alSym("hn_i")},
												alSym("slot_idx"),
												8,
												16,
												alSym("sub"),
											},
											[]any{alSym("ret"), alSym("hn"), 1},
										},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("nhn"),
												alSym("val"),
												[]any{alSym("call"), "rt_w1d_hnode_replace", alSym("hn"), alSym("slot_idx"), alSym("sub")},
											},
										},
										[]any{alSym("ret"), alSym("nhn"), 1},
									},
								},
							},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_fbip_map_put",
				[]any{
					[]any{alSym("m"), alSym("val")},
					[]any{alSym("k"), alSym("val")},
					[]any{alSym("v"), alSym("val")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{alSym("tailcall"), "rt_b_map_put", alSym("m"), alSym("k"), alSym("v")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("m")}}},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_map"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
									0,
								},
								248,
							},
							168,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_map"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{alSym("call"), "rt_w1d_in_nursery", []any{alSym("-"), alSym("w"), 5}},
							0,
						},
						[]any{alSym("tailcall"), "rt_b_map_put", alSym("m"), alSym("k"), alSym("v")},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("h"), alSym("i64"), []any{alSym("call"), "rt_val_hash", alSym("k")}},
							[]any{
								alSym("root"),
								alSym("val"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("m")}, 5}},
									16,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("val->i64"), alSym("root")}, 7},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("pr"), alSym("val"), []any{alSym("call"), "rt_b_cons", alSym("k"), alSym("v")}},
									[]any{
										alSym("hn"),
										alSym("val"),
										[]any{
											alSym("call"),
											"rt_w1d_hnode_mk1",
											[]any{alSym("shl"), 1, []any{alSym("and"), alSym("h"), 31}},
											alSym("pr"),
										},
									},
								},
								[]any{alSym("tailcall"), "rt_w1d_map_alloc", 1, alSym("hn")},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("own_lo"),
									alSym("i64"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("m")}, 5}, 1},
								},
							},
							[]any{
								alSym("let-mv"),
								[]any{[]any{alSym("nroot"), alSym("val")}, []any{alSym("added"), alSym("i64")}},
								[]any{
									alSym("call"),
									"rt_w1d_fbip_hnode_put",
									alSym("root"),
									alSym("h"),
									0,
									alSym("k"),
									alSym("v"),
									alSym("own_lo"),
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{
											alSym("=="),
											[]any{alSym("val->i64"), alSym("nroot")},
											[]any{alSym("val->i64"), alSym("root")},
										},
										[]any{alSym("=="), alSym("added"), 0},
									},
									[]any{alSym("ret"), alSym("m")},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("cnt"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("m")}, 5}},
												8,
											},
										},
										[]any{alSym("ns1"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-start")}},
										[]any{alSym("ab1"), alSym("i64"), []any{alSym("tc-load"), alSym("arena-base")}},
										[]any{alSym("ne1"), alSym("i64"), []any{alSym("tc-load"), alSym("nursery-end")}},
										[]any{
											alSym("lo1"),
											alSym("i64"),
											[]any{
												alSym("select"),
												[]any{alSym("u<"), alSym("ns1"), alSym("ab1")},
												alSym("ab1"),
												alSym("ns1"),
											},
										},
										[]any{
											alSym("nsz1"),
											alSym("i64"),
											[]any{
												alSym("select"),
												[]any{alSym("u>"), alSym("ne1"), alSym("lo1")},
												[]any{alSym("-"), alSym("ne1"), alSym("lo1")},
												0,
											},
										},
										[]any{alSym("m_i"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("m")}, 5}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("u<"), []any{alSym("-"), alSym("m_i"), alSym("lo1")}, alSym("nsz1")},
										[]any{
											alSym("progn"),
											[]any{
												alSym("store"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("m_i")},
												8,
												[]any{alSym("+"), alSym("cnt"), alSym("added")},
											},
											[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("m_i")}, 16, alSym("nroot")},
											[]any{alSym("ret"), alSym("m")},
										},
									},
									[]any{
										alSym("tailcall"),
										"rt_w1d_map_alloc",
										[]any{alSym("+"), alSym("cnt"), alSym("added")},
										alSym("nroot"),
									},
								},
							},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_hnode_del",
				[]any{
					[]any{alSym("hn"), alSym("val")},
					[]any{alSym("h"), alSym("i64")},
					[]any{alSym("sh"), alSym("i64")},
					[]any{alSym("k"), alSym("val")},
				},
				alSym("->"),
				[]any{alSym("val"), alSym("i64")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("bm"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("bm"), 4294967296}, 0},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("hdr"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
										0,
									},
								},
								[]any{
									alSym("ns"),
									alSym("i64"),
									[]any{alSym("shr"), []any{alSym("-"), []any{alSym("shr"), alSym("hdr"), 8}, 16}, 3},
								},
								[]any{alSym("i"), alSym("i64"), 0},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("ns")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("pr"),
											alSym("val"),
											[]any{
												alSym("loadx"),
												alSym("val"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
												alSym("i"),
												8,
												16,
											},
										},
										[]any{
											alSym("pk"),
											alSym("val"),
											[]any{
												alSym("load"),
												alSym("val"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("pr")}, 1}},
												8,
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("call"), "rt_w1d_key_eq", alSym("pk"), alSym("k")}, 0},
										[]any{
											alSym("progn"),
											[]any{alSym("if"), []any{alSym("<="), alSym("ns"), 1}, []any{alSym("ret"), []any{nil}, 1}},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("ns"), 2},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("other_idx"),
															alSym("i64"),
															[]any{alSym("if"), []any{alSym("=="), alSym("i"), 0}, 1, 0},
														},
													},
													[]any{
														alSym("ret"),
														[]any{
															alSym("loadx"),
															alSym("val"),
															[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
															alSym("other_idx"),
															8,
															16,
														},
														1,
													},
												},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("nhn"),
														alSym("val"),
														[]any{alSym("call"), "rt_w1d_hnode_remove", alSym("hn"), alSym("i"), 4294967296},
													},
												},
												[]any{alSym("ret"), alSym("nhn"), 1},
											},
										},
									},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
							[]any{alSym("ret"), alSym("hn"), 0},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("bit_idx"),
								alSym("i64"),
								[]any{alSym("and"), []any{alSym("shr"), alSym("h"), alSym("sh")}, 31},
							},
							[]any{alSym("bit"), alSym("i64"), []any{alSym("shl"), 1, alSym("bit_idx")}},
							[]any{
								alSym("slot_idx"),
								alSym("i64"),
								[]any{alSym("popcnt"), []any{alSym("and"), alSym("bm"), []any{alSym("-"), alSym("bit"), 1}}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("bm"), alSym("bit")}, 0},
							[]any{alSym("ret"), alSym("hn"), 0},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("hdr"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
										0,
									},
								},
								[]any{
									alSym("ns"),
									alSym("i64"),
									[]any{alSym("shr"), []any{alSym("-"), []any{alSym("shr"), alSym("hdr"), 8}, 16}, 3},
								},
								[]any{
									alSym("el"),
									alSym("val"),
									[]any{
										alSym("loadx"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
										alSym("slot_idx"),
										8,
										16,
									},
								},
								[]any{alSym("ew"), alSym("i64"), []any{alSym("val->i64"), alSym("el")}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("ew"), 7}, 1},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("pk"),
											alSym("val"),
											[]any{
												alSym("load"),
												alSym("val"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ew"), 1}},
												8,
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("call"), "rt_w1d_key_eq", alSym("pk"), alSym("k")}, 0},
										[]any{
											alSym("progn"),
											[]any{alSym("if"), []any{alSym("<="), alSym("ns"), 1}, []any{alSym("ret"), []any{nil}, 1}},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("ns"), 2},
												[]any{
													alSym("let*"),
													[]any{
														[]any{
															alSym("other_idx"),
															alSym("i64"),
															[]any{alSym("if"), []any{alSym("=="), alSym("slot_idx"), 0}, 1, 0},
														},
														[]any{
															alSym("rem"),
															alSym("val"),
															[]any{
																alSym("loadx"),
																alSym("val"),
																[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
																alSym("other_idx"),
																8,
																16,
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("rem")}, 7}, 1},
														[]any{alSym("ret"), alSym("rem"), 1},
													},
												},
											},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("nhn"),
														alSym("val"),
														[]any{
															alSym("call"),
															"rt_w1d_hnode_remove",
															alSym("hn"),
															alSym("slot_idx"),
															[]any{alSym("xor"), alSym("bm"), alSym("bit")},
														},
													},
												},
												[]any{alSym("ret"), alSym("nhn"), 1},
											},
										},
										[]any{alSym("ret"), alSym("hn"), 0},
									},
								},
							},
							[]any{
								alSym("let-mv"),
								[]any{[]any{alSym("nc"), alSym("val")}, []any{alSym("deld"), alSym("i64")}},
								[]any{
									alSym("call"),
									"rt_w1d_hnode_del",
									alSym("el"),
									alSym("h"),
									[]any{alSym("+"), alSym("sh"), 5},
									alSym("k"),
								},
								[]any{alSym("if"), []any{alSym("=="), alSym("deld"), 0}, []any{alSym("ret"), alSym("hn"), 0}},
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("val->i64"), alSym("nc")}, 7},
									[]any{
										alSym("progn"),
										[]any{alSym("if"), []any{alSym("<="), alSym("ns"), 1}, []any{alSym("ret"), []any{nil}, 1}},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("ns"), 2},
											[]any{
												alSym("let*"),
												[]any{
													[]any{
														alSym("other_idx"),
														alSym("i64"),
														[]any{alSym("if"), []any{alSym("=="), alSym("slot_idx"), 0}, 1, 0},
													},
													[]any{
														alSym("rem"),
														alSym("val"),
														[]any{
															alSym("loadx"),
															alSym("val"),
															[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
															alSym("other_idx"),
															8,
															16,
														},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("rem")}, 7}, 1},
													[]any{alSym("ret"), alSym("rem"), 1},
												},
											},
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("nhn"),
													alSym("val"),
													[]any{
														alSym("call"),
														"rt_w1d_hnode_remove",
														alSym("hn"),
														alSym("slot_idx"),
														[]any{alSym("xor"), alSym("bm"), alSym("bit")},
													},
												},
											},
											[]any{alSym("ret"), alSym("nhn"), 1},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("=="), alSym("ns"), 1},
										[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("nc")}, 7}, 1},
									},
									[]any{alSym("ret"), alSym("nc"), 1},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("nhn"),
											alSym("val"),
											[]any{alSym("call"), "rt_w1d_hnode_replace", alSym("hn"), alSym("slot_idx"), alSym("nc")},
										},
									},
									[]any{alSym("ret"), alSym("nhn"), 1},
								},
							},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_b_map_del",
				[]any{[]any{alSym("m"), alSym("val")}, []any{alSym("k"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("m")}}},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_map"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
									0,
								},
								248,
							},
							168,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_map"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("root"),
								alSym("val"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("m")}, 5}},
									16,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("val->i64"), alSym("root")}, 7},
							[]any{alSym("ret"), alSym("m")},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("h"), alSym("i64"), []any{alSym("call"), "rt_val_hash", alSym("k")}}},
							[]any{
								alSym("let-mv"),
								[]any{[]any{alSym("nroot"), alSym("val")}, []any{alSym("deld"), alSym("i64")}},
								[]any{alSym("call"), "rt_w1d_hnode_del", alSym("root"), alSym("h"), 0, alSym("k")},
								[]any{alSym("if"), []any{alSym("=="), alSym("deld"), 0}, []any{alSym("ret"), alSym("m")}},
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("val->i64"), alSym("nroot")}, 7},
									[]any{alSym("tailcall"), "rt_b_make_map"},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("nroot")}, 7}, 1},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("hk"),
												alSym("i64"),
												[]any{
													alSym("call"),
													"rt_val_hash",
													[]any{
														alSym("load"),
														alSym("val"),
														[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("nroot")}, 1}},
														8,
													},
												},
											},
											[]any{
												alSym("wrapped"),
												alSym("val"),
												[]any{
													alSym("call"),
													"rt_w1d_hnode_mk1",
													[]any{alSym("shl"), 1, []any{alSym("and"), alSym("hk"), 31}},
													alSym("nroot"),
												},
											},
											[]any{
												alSym("cnt"),
												alSym("i64"),
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("m")}, 5}},
													8,
												},
											},
										},
										[]any{
											alSym("tailcall"),
											"rt_w1d_map_alloc",
											[]any{alSym("-"), alSym("cnt"), 1},
											alSym("wrapped"),
										},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("cnt"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("m")}, 5}},
												8,
											},
										},
									},
									[]any{alSym("tailcall"), "rt_w1d_map_alloc", []any{alSym("-"), alSym("cnt"), 1}, alSym("nroot")},
								},
							},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_key_rank",
				[]any{[]any{alSym("v"), alSym("val")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}},
						[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("=="), alSym("tg"), 0}, []any{alSym("=="), alSym("tg"), 6}},
						[]any{alSym("ret"), 0},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("tg"), 2}, []any{alSym("ret"), 2}},
					[]any{alSym("if"), []any{alSym("=="), alSym("tg"), 3}, []any{alSym("ret"), 3}},
					[]any{alSym("if"), []any{alSym("=="), alSym("w"), 7}, []any{alSym("ret"), 4}},
					[]any{alSym("if"), []any{alSym("=="), alSym("tg"), 1}, []any{alSym("ret"), 5}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("tg"), 5},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("sub"),
									alSym("i64"),
									[]any{
										alSym("and"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
											0,
										},
										248,
									},
								},
							},
							[]any{alSym("if"), []any{alSym("=="), alSym("sub"), 216}, []any{alSym("ret"), 1}},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("=="), alSym("sub"), 104},
									[]any{alSym("=="), alSym("sub"), 120},
									[]any{alSym("=="), alSym("sub"), 152},
								},
								[]any{alSym("ret"), 6},
							},
							[]any{alSym("if"), []any{alSym("=="), alSym("sub"), 168}, []any{alSym("ret"), 7}},
							[]any{alSym("if"), []any{alSym("=="), alSym("sub"), 200}, []any{alSym("ret"), 8}},
							[]any{alSym("if"), []any{alSym("=="), alSym("sub"), 136}, []any{alSym("ret"), 9}},
							[]any{alSym("if"), []any{alSym("=="), alSym("sub"), 56}, []any{alSym("ret"), 11}},
							[]any{alSym("if"), []any{alSym("=="), alSym("sub"), 88}, []any{alSym("ret"), 12}},
							[]any{alSym("if"), []any{alSym("=="), alSym("sub"), 184}, []any{alSym("ret"), 13}},
							[]any{alSym("if"), []any{alSym("=="), alSym("sub"), 248}, []any{alSym("ret"), 14}},
						},
					},
					[]any{alSym("ret"), 10},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_cmp_i64",
				[]any{[]any{alSym("a"), alSym("i64")}, []any{alSym("b"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("a"), alSym("b")},
						-1,
						[]any{alSym("if"), []any{alSym(">"), alSym("a"), alSym("b")}, 1, 0},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_cmp_num",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
						[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
						[]any{alSym("ta"), alSym("i64"), []any{alSym("and"), alSym("wa"), 7}},
						[]any{alSym("tb"), alSym("i64"), []any{alSym("and"), alSym("wb"), 7}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym("=="), alSym("ta"), 0}, []any{alSym("=="), alSym("tb"), 0}},
						[]any{
							alSym("tailcall"),
							"rt_w1d_cmp_i64",
							[]any{alSym("sar"), alSym("wa"), 3},
							[]any{alSym("sar"), alSym("wb"), 3},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("sa"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("ta"), 0},
									[]any{alSym("if"), []any{alSym("<"), alSym("wa"), 0}, -1, 1},
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 6}},
										8,
									},
								},
							},
							[]any{
								alSym("sb"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("tb"), 0},
									[]any{alSym("if"), []any{alSym("<"), alSym("wb"), 0}, -1, 1},
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 6}},
										8,
									},
								},
							},
						},
						[]any{alSym("if"), []any{alSym("<"), alSym("sa"), alSym("sb")}, []any{alSym("ret"), -1}},
						[]any{alSym("if"), []any{alSym(">"), alSym("sa"), alSym("sb")}, []any{alSym("ret"), 1}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("ta"), 0},
							[]any{alSym("ret"), []any{alSym("if"), []any{alSym(">"), alSym("sa"), 0}, -1, 1}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("tb"), 0},
							[]any{alSym("ret"), []any{alSym("if"), []any{alSym(">"), alSym("sa"), 0}, 1, -1}},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("pa"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 6}}},
								[]any{alSym("pb"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 6}}},
								[]any{alSym("la"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pa"), 16}},
								[]any{alSym("lb"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("pb"), 16}},
								[]any{alSym("mag_cmp"), alSym("i64"), 0},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("la"), alSym("lb")},
								[]any{alSym("set!"), alSym("mag_cmp"), -1},
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("la"), alSym("lb")},
									[]any{alSym("set!"), alSym("mag_cmp"), 1},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("i"), alSym("i64"), []any{alSym("-"), alSym("la"), 1}}},
										[]any{
											alSym("while"),
											[]any{alSym(">="), alSym("i"), 0},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("da"),
														alSym("i64"),
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{alSym("loadx"), alSym("i32"), alSym("pa"), alSym("i"), 4, 24},
														},
													},
													[]any{
														alSym("db"),
														alSym("i64"),
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{alSym("loadx"), alSym("i32"), alSym("pb"), alSym("i"), 4, 24},
														},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("u<"), alSym("da"), alSym("db")},
													[]any{alSym("progn"), []any{alSym("set!"), alSym("mag_cmp"), -1}, []any{alSym("break")}},
												},
												[]any{
													alSym("if"),
													[]any{alSym("u>"), alSym("da"), alSym("db")},
													[]any{alSym("progn"), []any{alSym("set!"), alSym("mag_cmp"), 1}, []any{alSym("break")}},
												},
											},
											[]any{alSym("set!"), alSym("i"), []any{alSym("-"), alSym("i"), 1}},
										},
									},
								},
							},
							[]any{
								alSym("ret"),
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("sa"), 0},
									[]any{alSym("-"), 0, alSym("mag_cmp")},
									alSym("mag_cmp"),
								},
							},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_cmp_f64",
				[]any{[]any{alSym("a"), alSym("f64")}, []any{alSym("b"), alSym("f64")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{alSym("if"), []any{alSym("f<"), alSym("a"), alSym("b")}, []any{alSym("ret"), -1}},
				[]any{alSym("if"), []any{alSym("f>"), alSym("a"), alSym("b")}, []any{alSym("ret"), 1}},
				[]any{
					alSym("if"),
					[]any{alSym("f=="), alSym("a"), alSym("b")},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("ba"), alSym("i64"), []any{alSym("f64->bits"), alSym("a")}},
							[]any{alSym("bb"), alSym("i64"), []any{alSym("f64->bits"), alSym("b")}},
						},
						[]any{alSym("if"), []any{alSym("<"), alSym("ba"), alSym("bb")}, []any{alSym("ret"), -1}},
						[]any{alSym("if"), []any{alSym(">"), alSym("ba"), alSym("bb")}, []any{alSym("ret"), 1}},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{alSym("if"), []any{alSym("f-ord"), alSym("a"), alSym("a")}, []any{alSym("ret"), -1}},
				[]any{alSym("if"), []any{alSym("f-ord"), alSym("b"), alSym("b")}, []any{alSym("ret"), 1}},
				[]any{alSym("ret"), 0},
			},
		},
		alCons(xaAirRtW1dCmpBytesRoutine(), alCons(xaAirRtW1dEqBytesRawRoutine(), []any{
			[]any{
				alSym("routine"),
				"rt_w1d_cmp_str",
				[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("oa"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 2}},
						[]any{alSym("ob"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 2}},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1d_cmp_bytes",
						[]any{alSym("+"), alSym("oa"), 16},
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oa")}, 8},
						[]any{alSym("+"), alSym("ob"), 16},
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ob")}, 8},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_key_cmp_push",
				[]any{
					[]any{alSym("a"), alSym("val")},
					[]any{alSym("b"), alSym("val")},
					[]any{alSym("index"), alSym("i64")},
					[]any{alSym("pending"), alSym("val")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("val->i64"), alSym("a")}, []any{alSym("val->i64"), alSym("b")}},
					[]any{alSym("ret"), alSym("pending")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("pair"), alSym("val"), []any{alSym("call"), "rt_b_cons", alSym("a"), alSym("b")}},
						[]any{
							alSym("entry"),
							alSym("val"),
							[]any{
								alSym("call"),
								"rt_b_cons",
								alSym("pair"),
								[]any{alSym("fix-word"), []any{alSym("shl"), alSym("index"), 3}},
							},
						},
					},
					[]any{alSym("tailcall"), "rt_b_cons", alSym("entry"), alSym("pending")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_key_cmp_map_push",
				[]any{
					[]any{alSym("maps"), alSym("val")},
					[]any{alSym("ka"), alSym("val")},
					[]any{alSym("kb"), alSym("val")},
					[]any{alSym("pending"), alSym("val")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("val->i64"), alSym("ka")}, 7},
					[]any{alSym("ret"), alSym("pending")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("keys"), alSym("val"), []any{alSym("call"), "rt_b_cons", alSym("ka"), alSym("kb")}},
						[]any{
							alSym("payload"),
							alSym("val"),
							[]any{alSym("call"), "rt_b_cons", alSym("maps"), alSym("keys")},
						},
						[]any{
							alSym("entry"),
							alSym("val"),
							[]any{alSym("call"), "rt_b_cons", alSym("payload"), []any{alSym("fix-word"), -8}},
						},
					},
					[]any{alSym("tailcall"), "rt_b_cons", alSym("entry"), alSym("pending")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_key_cache_new",
				nil,
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("cache"), alSym("val"), []any{alSym("call"), "rt_w1d_alloc_nil_vec", 4}},
						[]any{alSym("table"), alSym("val"), []any{alSym("call"), "rt_w1d_alloc_nil_vec", 8}},
						[]any{
							alSym("meta"),
							alSym("i64"),
							[]any{alSym("-"), []any{alSym("val->i64"), alSym("cache")}, 5},
						},
					},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("meta")}, 24, 0},
					[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("meta")}, 40, 0},
					[]any{
						alSym("call-void"),
						"rt_w1d_key_store",
						[]any{alSym("+"), alSym("meta"), 16},
						alSym("table"),
					},
					[]any{alSym("call-void"), "rt_w1d_key_cache_reindex", alSym("cache"), alSym("table")},
					[]any{alSym("ret"), alSym("cache")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_key_store",
				[]any{[]any{alSym("addr"), alSym("i64")}, []any{alSym("v"), alSym("val")}},
				alSym("->"),
				nil,
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{alSym("store"), alSym("val"), []any{alSym("i64->ptr"), alSym("addr")}, 0, alSym("v")},
				[]any{alSym("call-void"), "rt_rem_slot", alSym("addr"), []any{alSym("val->i64"), alSym("v")}},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_key_bucket",
				[]any{[]any{alSym("table"), alSym("val")}, []any{alSym("v"), alSym("val")}},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("word"), alSym("i64"), []any{alSym("shr"), []any{alSym("val->i64"), alSym("v")}, 3}},
						[]any{alSym("p"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("table")}, 5}},
						[]any{
							alSym("mask"),
							alSym("i64"),
							[]any{
								alSym("-"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 8},
								1,
							},
						},
						[]any{
							alSym("slot"),
							alSym("i64"),
							[]any{
								alSym("and"),
								[]any{
									alSym("*"),
									[]any{alSym("xor"), alSym("word"), []any{alSym("shr"), alSym("word"), 17}},
									-7046029254386353131,
								},
								alSym("mask"),
							},
						},
					},
					[]any{
						alSym("ret"),
						[]any{alSym("+"), alSym("p"), []any{alSym("+"), 16, []any{alSym("shl"), alSym("slot"), 3}}},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_key_bucket_insert",
				[]any{[]any{alSym("table"), alSym("val")}, []any{alSym("record"), alSym("val")}},
				alSym("->"),
				nil,
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("p"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("record")}, 5}},
						[]any{
							alSym("v"),
							alSym("val"),
							[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("p")}, 16},
						},
						[]any{
							alSym("bucket"),
							alSym("i64"),
							[]any{alSym("call"), "rt_w1d_key_bucket", alSym("table"), alSym("v")},
						},
						[]any{
							alSym("next"),
							alSym("val"),
							[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("bucket")}, 0},
						},
					},
					[]any{alSym("call-void"), "rt_w1d_key_store", []any{alSym("+"), alSym("p"), 32}, alSym("next")},
					[]any{alSym("call-void"), "rt_w1d_key_store", alSym("bucket"), alSym("record")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_key_cache_reindex",
				[]any{[]any{alSym("cache"), alSym("val")}, []any{alSym("table"), alSym("val")}},
				alSym("->"),
				nil,
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("cap"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("table")}, 5}},
								8,
							},
						},
						[]any{alSym("p"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cache")}, 5}},
						[]any{
							alSym("count"),
							alSym("i64"),
							[]any{
								alSym("shr"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("p")}, 24},
								3,
							},
						},
						[]any{
							alSym("cur"),
							alSym("val"),
							[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("p")}, 40},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{alSym("+"), 1, []any{alSym("shr"), []any{alSym("+"), alSym("cap"), alSym("count")}, 6}},
						},
					},
					[]any{
						alSym("memset"),
						[]any{
							alSym("i64->ptr"),
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("table")}, 5}, 16},
						},
						[]any{alSym("trunc"), alSym("i8"), 0},
						[]any{alSym("shl"), alSym("cap"), 3},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), alSym("p")},
						32,
						[]any{
							alSym("shl"),
							[]any{
								alSym("+"),
								[]any{alSym("tc-load"), alSym("gc-major-cnt")},
								[]any{alSym("tc-load"), alSym("gc-minor-cnt")},
							},
							3,
						},
					},
					[]any{
						alSym("while"),
						[]any{alSym("!="), []any{alSym("val->i64"), alSym("cur")}, 0},
						[]any{alSym("call-void"), "rt_w1d_key_bucket_insert", alSym("table"), alSym("cur")},
						[]any{
							alSym("set!"),
							alSym("cur"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 5}},
								40,
							},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_key_cache_sync",
				[]any{[]any{alSym("cache"), alSym("val")}, []any{alSym("table"), alSym("val")}},
				alSym("->"),
				nil,
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cache")}, 5}},
							32,
						},
						[]any{
							alSym("shl"),
							[]any{
								alSym("+"),
								[]any{alSym("tc-load"), alSym("gc-major-cnt")},
								[]any{alSym("tc-load"), alSym("gc-minor-cnt")},
							},
							3,
						},
					},
					[]any{alSym("call-void"), "rt_w1d_key_cache_reindex", alSym("cache"), alSym("table")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_key_cache_visit",
				[]any{[]any{alSym("cache"), alSym("val")}, []any{alSym("v"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val"), alSym("i64")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("table"),
							alSym("val"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cache")}, 5}},
								16,
							},
						},
					},
					[]any{alSym("call-void"), "rt_w1d_key_cache_sync", alSym("cache"), alSym("table")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("bucket"),
								alSym("i64"),
								[]any{alSym("call"), "rt_w1d_key_bucket", alSym("table"), alSym("v")},
							},
							[]any{
								alSym("cur"),
								alSym("val"),
								[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("bucket")}, 0},
							},
							[]any{alSym("steps"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("!="), []any{alSym("val->i64"), alSym("cur")}, 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("p"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 5}},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("load"), alSym("i64"), alSym("p"), 16},
										[]any{alSym("val->i64"), alSym("v")},
									},
									[]any{alSym("ret"), alSym("cur"), 0},
								},
								[]any{alSym("set!"), alSym("cur"), []any{alSym("load"), alSym("val"), alSym("p"), 32}},
							},
							[]any{alSym("set!"), alSym("steps"), []any{alSym("+"), alSym("steps"), 1}},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("steps"), 64},
								[]any{
									alSym("progn"),
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
										[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
									},
									[]any{alSym("set!"), alSym("steps"), 0},
								},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("record"), alSym("val"), []any{alSym("call"), "rt_w1d_alloc_nil_vec", 4}},
							[]any{
								alSym("count"),
								alSym("i64"),
								[]any{
									alSym("shr"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cache")}, 5}},
										24,
									},
									3,
								},
							},
							[]any{
								alSym("cap"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("table")}, 5}},
									8,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("count"), alSym("cap")},
								[]any{alSym("<"), alSym("cap"), 16777216},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
									[]any{
										alSym("call-void"),
										"rt_w1d_sb_charge",
										[]any{alSym("+"), 1, []any{alSym("shr"), []any{alSym("shl"), alSym("cap"), 1}, 6}},
									},
								},
								[]any{
									alSym("set!"),
									alSym("table"),
									[]any{alSym("call"), "rt_w1d_alloc_nil_vec", []any{alSym("shl"), alSym("cap"), 1}},
								},
								[]any{
									alSym("call-void"),
									"rt_w1d_key_store",
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cache")}, 5}, 16},
									alSym("table"),
								},
								[]any{alSym("call-void"), "rt_w1d_key_cache_reindex", alSym("cache"), alSym("table")},
							},
							[]any{alSym("call-void"), "rt_w1d_key_cache_sync", alSym("cache"), alSym("table")},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("mp"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cache")}, 5}},
								[]any{alSym("p"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("record")}, 5}},
								[]any{
									alSym("head"),
									alSym("val"),
									[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("mp")}, 40},
								},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("mp")},
								24,
								[]any{alSym("shl"), []any{alSym("+"), alSym("count"), 1}, 3},
							},
							[]any{alSym("call-void"), "rt_w1d_key_store", []any{alSym("+"), alSym("p"), 16}, alSym("v")},
							[]any{alSym("call-void"), "rt_w1d_key_store", []any{alSym("+"), alSym("p"), 40}, alSym("head")},
							[]any{
								alSym("call-void"),
								"rt_w1d_key_store",
								[]any{alSym("+"), alSym("mp"), 40},
								alSym("record"),
							},
							[]any{alSym("call-void"), "rt_w1d_key_bucket_insert", alSym("table"), alSym("record")},
						},
						[]any{alSym("ret"), alSym("record"), 1},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_key_prepare_push",
				[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("pending"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("rank"), alSym("i64"), []any{alSym("call"), "rt_w1d_key_rank", alSym("v")}}},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<"), alSym("rank"), 5}, []any{alSym(">"), alSym("rank"), 7}},
						[]any{alSym("ret"), alSym("pending")},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("entry"),
								alSym("val"),
								[]any{alSym("call"), "rt_b_cons", []any{alSym("fix-word"), 0}, alSym("v")},
							},
						},
						[]any{alSym("tailcall"), "rt_b_cons", alSym("entry"), alSym("pending")},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_key_prepare",
				[]any{[]any{alSym("m"), alSym("val")}, []any{alSym("cache"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("root"), alSym("val")}, []any{alSym("fresh"), alSym("i64")}},
					[]any{alSym("call"), "rt_w1d_key_cache_visit", alSym("cache"), alSym("m")},
					[]any{alSym("if"), []any{alSym("=="), alSym("fresh"), 0}, []any{alSym("ret"), alSym("root")}},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("first"),
								alSym("val"),
								[]any{alSym("call"), "rt_b_cons", []any{alSym("fix-word"), -8}, alSym("m")},
							},
							[]any{
								alSym("pending"),
								alSym("val"),
								[]any{alSym("call"), "rt_b_cons", alSym("first"), []any{nil}},
							},
						},
						[]any{
							alSym("while"),
							[]any{alSym("!="), []any{alSym("val->i64"), alSym("pending")}, 7},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("entry"),
										alSym("val"),
										[]any{
											alSym("load"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("pending")}, 1}},
											8,
										},
									},
									[]any{
										alSym("mode"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("entry")}, 1}},
											8,
										},
									},
									[]any{
										alSym("v"),
										alSym("val"),
										[]any{
											alSym("load"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("entry")}, 1}},
											16,
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("pending"),
									[]any{
										alSym("load"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("pending")}, 1}},
										16,
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<="), alSym("mode"), 0},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("memo"), alSym("val"), alSym("root")}},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("mode"), 0},
											[]any{
												alSym("let-mv"),
												[]any{[]any{alSym("record"), alSym("val")}, []any{alSym("added"), alSym("i64")}},
												[]any{alSym("call"), "rt_w1d_key_cache_visit", alSym("cache"), alSym("v")},
												[]any{alSym("if"), []any{alSym("=="), alSym("added"), 0}, []any{alSym("continue")}},
												[]any{alSym("set!"), alSym("memo"), alSym("record")},
											},
										},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("rank"), alSym("i64"), []any{alSym("call"), "rt_w1d_key_rank", alSym("v")}}},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("rank"), 5},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("a"),
															alSym("val"),
															[]any{
																alSym("load"),
																alSym("val"),
																[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 1}},
																8,
															},
														},
														[]any{
															alSym("b"),
															alSym("val"),
															[]any{
																alSym("load"),
																alSym("val"),
																[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 1}},
																16,
															},
														},
													},
													[]any{
														alSym("set!"),
														alSym("pending"),
														[]any{alSym("call"), "rt_w1d_key_prepare_push", alSym("b"), alSym("pending")},
													},
													[]any{
														alSym("set!"),
														alSym("pending"),
														[]any{alSym("call"), "rt_w1d_key_prepare_push", alSym("a"), alSym("pending")},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("rank"), 6},
													[]any{
														alSym("if"),
														[]any{
															alSym("=="),
															[]any{
																alSym("and"),
																[]any{
																	alSym("load"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
																	0,
																},
																248,
															},
															104,
														},
														[]any{
															alSym("let"),
															[]any{
																[]any{
																	alSym("i"),
																	alSym("i64"),
																	[]any{
																		alSym("load"),
																		alSym("i64"),
																		[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
																		8,
																	},
																},
															},
															[]any{
																alSym("while"),
																[]any{alSym(">"), alSym("i"), 0},
																[]any{alSym("set!"), alSym("i"), []any{alSym("-"), alSym("i"), 1}},
																[]any{
																	alSym("let"),
																	[]any{
																		[]any{
																			alSym("item"),
																			alSym("val"),
																			[]any{
																				alSym("loadx"),
																				alSym("val"),
																				[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
																				alSym("i"),
																				8,
																				16,
																			},
																		},
																	},
																	[]any{
																		alSym("set!"),
																		alSym("pending"),
																		[]any{alSym("call"), "rt_w1d_key_prepare_push", alSym("item"), alSym("pending")},
																	},
																},
															},
														},
													},
													[]any{
														alSym("let*"),
														[]any{
															[]any{alSym("raw"), alSym("val"), []any{alSym("call"), "rt_w1d_map_keys_raw", alSym("v")}},
															[]any{
																alSym("record"),
																alSym("val"),
																[]any{alSym("call"), "rt_b_cons", alSym("memo"), alSym("raw")},
															},
															[]any{
																alSym("after"),
																alSym("val"),
																[]any{alSym("call"), "rt_b_cons", []any{alSym("fix-word"), 8}, alSym("record")},
															},
															[]any{alSym("cur"), alSym("val"), alSym("raw")},
														},
														[]any{
															alSym("set!"),
															alSym("pending"),
															[]any{alSym("call"), "rt_b_cons", alSym("after"), alSym("pending")},
														},
														[]any{
															alSym("while"),
															[]any{alSym("!="), []any{alSym("val->i64"), alSym("cur")}, 7},
															[]any{
																alSym("let*"),
																[]any{
																	[]any{
																		alSym("k"),
																		alSym("val"),
																		[]any{
																			alSym("load"),
																			alSym("val"),
																			[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
																			8,
																		},
																	},
																	[]any{
																		alSym("value"),
																		alSym("val"),
																		[]any{alSym("call"), "rt_b_map_get_raw", alSym("v"), alSym("k")},
																	},
																},
																[]any{
																	alSym("set!"),
																	alSym("pending"),
																	[]any{alSym("call"), "rt_w1d_key_prepare_push", alSym("value"), alSym("pending")},
																},
																[]any{
																	alSym("set!"),
																	alSym("pending"),
																	[]any{alSym("call"), "rt_w1d_key_prepare_push", alSym("k"), alSym("pending")},
																},
																[]any{
																	alSym("set!"),
																	alSym("cur"),
																	[]any{
																		alSym("load"),
																		alSym("val"),
																		[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
																		16,
																	},
																},
															},
														},
													},
												},
											},
										},
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("record"),
												alSym("val"),
												[]any{
													alSym("load"),
													alSym("val"),
													[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 1}},
													8,
												},
											},
											[]any{
												alSym("map_val"),
												alSym("val"),
												[]any{
													alSym("load"),
													alSym("val"),
													[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("record")}, 5}},
													16,
												},
											},
											[]any{
												alSym("raw"),
												alSym("val"),
												[]any{
													alSym("load"),
													alSym("val"),
													[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 1}},
													16,
												},
											},
											[]any{
												alSym("n"),
												alSym("i64"),
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("map_val")}, 5}},
													8,
												},
											},
											[]any{
												alSym("sorted"),
												alSym("val"),
												[]any{alSym("call"), "rt_w1d_sort_keys", alSym("raw"), alSym("n"), alSym("cache")},
											},
										},
										[]any{
											alSym("call-void"),
											"rt_w1d_key_store",
											[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("record")}, 5}, 24},
											alSym("sorted"),
										},
									},
								},
							},
						},
						[]any{alSym("ret"), alSym("root")},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_key_cmp",
				[]any{
					[]any{alSym("a"), alSym("val")},
					[]any{alSym("b"), alSym("val")},
					[]any{alSym("initial"), alSym("val")},
				},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("left"), alSym("val"), alSym("a")},
						[]any{alSym("right"), alSym("val"), alSym("b")},
						[]any{alSym("pending"), alSym("val"), []any{nil}},
						[]any{alSym("cache"), alSym("val"), alSym("initial")},
					},
					[]any{
						alSym("while"),
						[]any{alSym("=="), 1, 1},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{alSym("val->i64"), alSym("left")},
								[]any{alSym("val->i64"), alSym("right")},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("ra"), alSym("i64"), []any{alSym("call"), "rt_w1d_key_rank", alSym("left")}},
									[]any{alSym("rb"), alSym("i64"), []any{alSym("call"), "rt_w1d_key_rank", alSym("right")}},
								},
								[]any{alSym("if"), []any{alSym("<"), alSym("ra"), alSym("rb")}, []any{alSym("ret"), -1}},
								[]any{alSym("if"), []any{alSym(">"), alSym("ra"), alSym("rb")}, []any{alSym("ret"), 1}},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("ra"), 5},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("lt"),
												alSym("val"),
												[]any{
													alSym("load"),
													alSym("val"),
													[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("left")}, 1}},
													16,
												},
											},
											[]any{
												alSym("rt"),
												alSym("val"),
												[]any{
													alSym("load"),
													alSym("val"),
													[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("right")}, 1}},
													16,
												},
											},
											[]any{
												alSym("lh"),
												alSym("val"),
												[]any{
													alSym("load"),
													alSym("val"),
													[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("left")}, 1}},
													8,
												},
											},
											[]any{
												alSym("rh"),
												alSym("val"),
												[]any{
													alSym("load"),
													alSym("val"),
													[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("right")}, 1}},
													8,
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("val->i64"), alSym("lh")}, []any{alSym("val->i64"), alSym("rh")}},
											[]any{
												alSym("progn"),
												[]any{alSym("set!"), alSym("left"), alSym("lt")},
												[]any{alSym("set!"), alSym("right"), alSym("rt")},
											},
											[]any{
												alSym("progn"),
												[]any{
													alSym("set!"),
													alSym("pending"),
													[]any{alSym("call"), "rt_w1d_key_cmp_push", alSym("lt"), alSym("rt"), 0, alSym("pending")},
												},
												[]any{alSym("set!"), alSym("left"), alSym("lh")},
												[]any{alSym("set!"), alSym("right"), alSym("rh")},
											},
										},
										[]any{alSym("continue")},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("or"), []any{alSym("=="), alSym("ra"), 6}, []any{alSym("=="), alSym("ra"), 7}},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("la"),
												alSym("i64"),
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("ra"), 6},
													[]any{
														alSym("sar"),
														[]any{alSym("val->i64"), []any{alSym("call"), "rt_b_vec_len", alSym("left")}},
														3,
													},
													[]any{
														alSym("load"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("left")}, 5}},
														8,
													},
												},
											},
											[]any{
												alSym("lb"),
												alSym("i64"),
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("ra"), 6},
													[]any{
														alSym("sar"),
														[]any{alSym("val->i64"), []any{alSym("call"), "rt_b_vec_len", alSym("right")}},
														3,
													},
													[]any{
														alSym("load"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("right")}, 5}},
														8,
													},
												},
											},
										},
										[]any{alSym("if"), []any{alSym("<"), alSym("la"), alSym("lb")}, []any{alSym("ret"), -1}},
										[]any{alSym("if"), []any{alSym(">"), alSym("la"), alSym("lb")}, []any{alSym("ret"), 1}},
										[]any{
											alSym("if"),
											[]any{alSym(">"), alSym("la"), 0},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("ra"), 6},
												[]any{
													alSym("progn"),
													[]any{
														alSym("if"),
														[]any{alSym(">"), alSym("la"), 1},
														[]any{
															alSym("set!"),
															alSym("pending"),
															[]any{alSym("call"), "rt_w1d_key_cmp_push", alSym("left"), alSym("right"), 1, alSym("pending")},
														},
													},
													[]any{
														alSym("set!"),
														alSym("left"),
														[]any{alSym("call"), "rt_b_vec_ref", alSym("left"), []any{alSym("fix-word"), 0}},
													},
													[]any{
														alSym("set!"),
														alSym("right"),
														[]any{alSym("call"), "rt_b_vec_ref", alSym("right"), []any{alSym("fix-word"), 0}},
													},
													[]any{alSym("continue")},
												},
												[]any{
													alSym("let"),
													[]any{
														[]any{alSym("ka"), alSym("val"), []any{nil}},
														[]any{alSym("kb"), alSym("val"), []any{nil}},
													},
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("la"), 1},
														[]any{
															alSym("progn"),
															[]any{alSym("set!"), alSym("ka"), []any{alSym("call"), "rt_w1d_map_keys_raw", alSym("left")}},
															[]any{alSym("set!"), alSym("kb"), []any{alSym("call"), "rt_w1d_map_keys_raw", alSym("right")}},
														},
														[]any{
															alSym("progn"),
															[]any{
																alSym("if"),
																[]any{alSym("=="), []any{alSym("val->i64"), alSym("cache")}, 7},
																[]any{alSym("set!"), alSym("cache"), []any{alSym("call"), "rt_w1d_key_cache_new"}},
															},
															[]any{
																alSym("let"),
																[]any{
																	[]any{
																		alSym("a_record"),
																		alSym("val"),
																		[]any{alSym("call"), "rt_w1d_key_prepare", alSym("left"), alSym("cache")},
																	},
																	[]any{
																		alSym("b_record"),
																		alSym("val"),
																		[]any{alSym("call"), "rt_w1d_key_prepare", alSym("right"), alSym("cache")},
																	},
																},
																[]any{
																	alSym("set!"),
																	alSym("ka"),
																	[]any{
																		alSym("load"),
																		alSym("val"),
																		[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a_record")}, 5}},
																		24,
																	},
																},
																[]any{
																	alSym("set!"),
																	alSym("kb"),
																	[]any{
																		alSym("load"),
																		alSym("val"),
																		[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b_record")}, 5}},
																		24,
																	},
																},
															},
														},
													},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("maps"),
																alSym("val"),
																[]any{alSym("call"), "rt_b_cons", alSym("left"), alSym("right")},
															},
														},
														[]any{
															alSym("set!"),
															alSym("pending"),
															[]any{
																alSym("call"),
																"rt_w1d_key_cmp_map_push",
																alSym("maps"),
																alSym("ka"),
																alSym("kb"),
																alSym("pending"),
															},
														},
													},
													[]any{alSym("set!"), alSym("left"), alSym("ka")},
													[]any{alSym("set!"), alSym("right"), alSym("kb")},
													[]any{alSym("continue")},
												},
											},
										},
									},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("c"),
												alSym("i64"),
												[]any{alSym("call"), "rt_w1d_key_cmp_atom", alSym("left"), alSym("right"), alSym("ra")},
											},
										},
										[]any{alSym("if"), []any{alSym("!="), alSym("c"), 0}, []any{alSym("ret"), alSym("c")}},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("val->i64"), alSym("pending")}, 7},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("p"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("pending")}, 1}},
								},
								[]any{alSym("item"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("p"), 8}},
								[]any{
									alSym("ip"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("item")}, 1}},
								},
								[]any{alSym("pair"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("ip"), 8}},
								[]any{
									alSym("index"),
									alSym("i64"),
									[]any{alSym("sar"), []any{alSym("load"), alSym("i64"), alSym("ip"), 16}, 3},
								},
								[]any{
									alSym("values_ptr"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("pair")}, 1}},
								},
							},
							[]any{alSym("set!"), alSym("pending"), []any{alSym("load"), alSym("val"), alSym("p"), 16}},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("index"), 0},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("maps"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("values_ptr"), 8}},
										[]any{alSym("keys"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("values_ptr"), 16}},
										[]any{
											alSym("kp"),
											alSym("ptr"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("keys")}, 1}},
										},
										[]any{alSym("ka"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("kp"), 8}},
										[]any{alSym("kb"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("kp"), 16}},
										[]any{
											alSym("ap"),
											alSym("ptr"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("ka")}, 1}},
										},
										[]any{
											alSym("bp"),
											alSym("ptr"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("kb")}, 1}},
										},
										[]any{alSym("k_a"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("ap"), 8}},
										[]any{alSym("k_b"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("bp"), 8}},
										[]any{alSym("next_a"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("ap"), 16}},
										[]any{alSym("next_b"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("bp"), 16}},
									},
									[]any{
										alSym("set!"),
										alSym("left"),
										[]any{
											alSym("call"),
											"rt_b_map_get_raw",
											[]any{
												alSym("load"),
												alSym("val"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("maps")}, 1}},
												8,
											},
											alSym("k_a"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("right"),
										[]any{
											alSym("call"),
											"rt_b_map_get_raw",
											[]any{
												alSym("load"),
												alSym("val"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("maps")}, 1}},
												16,
											},
											alSym("k_b"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("pending"),
										[]any{
											alSym("call"),
											"rt_w1d_key_cmp_map_push",
											alSym("maps"),
											alSym("next_a"),
											alSym("next_b"),
											alSym("pending"),
										},
									},
								},
								[]any{
									alSym("progn"),
									[]any{alSym("set!"), alSym("left"), []any{alSym("load"), alSym("val"), alSym("values_ptr"), 8}},
									[]any{
										alSym("set!"),
										alSym("right"),
										[]any{alSym("load"), alSym("val"), alSym("values_ptr"), 16},
									},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("index"), 0},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("n"),
													alSym("i64"),
													[]any{
														alSym("sar"),
														[]any{alSym("val->i64"), []any{alSym("call"), "rt_b_vec_len", alSym("left")}},
														3,
													},
												},
												[]any{
													alSym("idx"),
													alSym("val"),
													[]any{alSym("fix-word"), []any{alSym("shl"), alSym("index"), 3}},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("<"), []any{alSym("+"), alSym("index"), 1}, alSym("n")},
												[]any{
													alSym("set!"),
													alSym("pending"),
													[]any{
														alSym("call"),
														"rt_w1d_key_cmp_push",
														alSym("left"),
														alSym("right"),
														[]any{alSym("+"), alSym("index"), 1},
														alSym("pending"),
													},
												},
											},
											[]any{
												alSym("set!"),
												alSym("left"),
												[]any{alSym("call"), "rt_b_vec_ref", alSym("left"), alSym("idx")},
											},
											[]any{
												alSym("set!"),
												alSym("right"),
												[]any{alSym("call"), "rt_b_vec_ref", alSym("right"), alSym("idx")},
											},
										},
									},
								},
							},
						},
					},
					[]any{alSym("ret"), 0},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_key_cmp_atom",
				[]any{
					[]any{alSym("a"), alSym("val")},
					[]any{alSym("b"), alSym("val")},
					[]any{alSym("ra"), alSym("i64")},
				},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("ra"), 0},
					[]any{alSym("tailcall"), "rt_w1d_cmp_num", alSym("a"), alSym("b")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("ra"), 1},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("fa"),
								alSym("f64"),
								[]any{
									alSym("load"),
									alSym("f64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 5}},
									8,
								},
							},
							[]any{
								alSym("fb"),
								alSym("f64"),
								[]any{
									alSym("load"),
									alSym("f64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 5}},
									8,
								},
							},
						},
						[]any{alSym("tailcall"), "rt_w1d_cmp_f64", alSym("fa"), alSym("fb")},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("ra"), 2},
					[]any{alSym("tailcall"), "rt_w1d_cmp_str", alSym("a"), alSym("b")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("ra"), 3},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("sa"), alSym("val"), []any{alSym("call"), "rt_b_symbol_to_string", alSym("a")}},
							[]any{alSym("sb"), alSym("val"), []any{alSym("call"), "rt_b_symbol_to_string", alSym("b")}},
						},
						[]any{alSym("tailcall"), "rt_w1d_cmp_str", alSym("sa"), alSym("sb")},
					},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("ra"), 4}, []any{alSym("ret"), 0}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("ra"), 8},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("oa"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 5}},
							},
							[]any{
								alSym("ob"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 5}},
							},
							[]any{alSym("sa"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("oa"), 8}},
							[]any{alSym("sb"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("ob"), 8}},
						},
						[]any{
							alSym("tailcall"),
							"rt_w1d_cmp_bytes",
							[]any{
								alSym("+"),
								[]any{alSym("-"), []any{alSym("val->i64"), alSym("sa")}, 2},
								[]any{alSym("+"), 16, []any{alSym("load"), alSym("i64"), alSym("oa"), 16}},
							},
							[]any{alSym("load"), alSym("i64"), alSym("oa"), 24},
							[]any{
								alSym("+"),
								[]any{alSym("-"), []any{alSym("val->i64"), alSym("sb")}, 2},
								[]any{alSym("+"), 16, []any{alSym("load"), alSym("i64"), alSym("ob"), 16}},
							},
							[]any{alSym("load"), alSym("i64"), alSym("ob"), 24},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("ra"), 9},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("oa"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 5}},
							},
							[]any{
								alSym("ob"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 5}},
							},
							[]any{alSym("la"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("oa"), 8}},
							[]any{alSym("lb"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ob"), 8}},
						},
						[]any{alSym("if"), []any{alSym("<"), alSym("la"), alSym("lb")}, []any{alSym("ret"), -1}},
						[]any{alSym("if"), []any{alSym(">"), alSym("la"), alSym("lb")}, []any{alSym("ret"), 1}},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("i"), alSym("i64"), 0}},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("la")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("va"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i64"), alSym("oa"), alSym("i"), 8, 16},
										},
										[]any{
											alSym("vb"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i64"), alSym("ob"), alSym("i"), 8, 16},
										},
									},
									[]any{alSym("if"), []any{alSym("<"), alSym("va"), alSym("vb")}, []any{alSym("ret"), -1}},
									[]any{alSym("if"), []any{alSym(">"), alSym("va"), alSym("vb")}, []any{alSym("ret"), 1}},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("ra"), 11},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("oa"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 5}},
							},
							[]any{
								alSym("ob"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 5}},
							},
							[]any{alSym("la"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("oa"), 8}},
							[]any{alSym("lb"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ob"), 8}},
						},
						[]any{alSym("if"), []any{alSym("<"), alSym("la"), alSym("lb")}, []any{alSym("ret"), -1}},
						[]any{alSym("if"), []any{alSym(">"), alSym("la"), alSym("lb")}, []any{alSym("ret"), 1}},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("i"), alSym("i64"), 0}},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("la")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("fa"),
											alSym("f64"),
											[]any{alSym("loadx"), alSym("f64"), alSym("oa"), alSym("i"), 8, 16},
										},
										[]any{
											alSym("fb"),
											alSym("f64"),
											[]any{alSym("loadx"), alSym("f64"), alSym("ob"), alSym("i"), 8, 16},
										},
										[]any{
											alSym("cf"),
											alSym("i64"),
											[]any{alSym("call"), "rt_w1d_cmp_f64", alSym("fa"), alSym("fb")},
										},
									},
									[]any{alSym("if"), []any{alSym("!="), alSym("cf"), 0}, []any{alSym("ret"), alSym("cf")}},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("ra"), 12},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("oa"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 5}},
							},
							[]any{
								alSym("ob"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 5}},
							},
							[]any{alSym("la"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("oa"), 8}},
							[]any{alSym("lb"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ob"), 8}},
						},
						[]any{alSym("if"), []any{alSym("<"), alSym("la"), alSym("lb")}, []any{alSym("ret"), -1}},
						[]any{alSym("if"), []any{alSym(">"), alSym("la"), alSym("lb")}, []any{alSym("ret"), 1}},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("i"), alSym("i64"), 0}},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("la")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("fa"),
											alSym("f64"),
											[]any{alSym("f32->f64"), []any{alSym("loadx"), alSym("f32"), alSym("oa"), alSym("i"), 4, 16}},
										},
										[]any{
											alSym("fb"),
											alSym("f64"),
											[]any{alSym("f32->f64"), []any{alSym("loadx"), alSym("f32"), alSym("ob"), alSym("i"), 4, 16}},
										},
										[]any{
											alSym("cf"),
											alSym("i64"),
											[]any{alSym("call"), "rt_w1d_cmp_f64", alSym("fa"), alSym("fb")},
										},
									},
									[]any{alSym("if"), []any{alSym("!="), alSym("cf"), 0}, []any{alSym("ret"), alSym("cf")}},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("ra"), 13},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("oa"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 5}},
							},
							[]any{
								alSym("ob"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 5}},
							},
							[]any{alSym("la"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("oa"), 8}},
							[]any{alSym("lb"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ob"), 8}},
						},
						[]any{alSym("if"), []any{alSym("<"), alSym("la"), alSym("lb")}, []any{alSym("ret"), -1}},
						[]any{alSym("if"), []any{alSym(">"), alSym("la"), alSym("lb")}, []any{alSym("ret"), 1}},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("i"), alSym("i64"), 0}},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("la")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("va"),
											alSym("i64"),
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i32"), alSym("oa"), alSym("i"), 4, 16},
											},
										},
										[]any{
											alSym("vb"),
											alSym("i64"),
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i32"), alSym("ob"), alSym("i"), 4, 16},
											},
										},
									},
									[]any{alSym("if"), []any{alSym("<"), alSym("va"), alSym("vb")}, []any{alSym("ret"), -1}},
									[]any{alSym("if"), []any{alSym(">"), alSym("va"), alSym("vb")}, []any{alSym("ret"), 1}},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("ra"), 14},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("oa"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 5}},
							},
							[]any{
								alSym("ob"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 5}},
							},
							[]any{alSym("la"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("oa"), 8}},
							[]any{alSym("lb"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("ob"), 8}},
						},
						[]any{alSym("if"), []any{alSym("<"), alSym("la"), alSym("lb")}, []any{alSym("ret"), -1}},
						[]any{alSym("if"), []any{alSym(">"), alSym("la"), alSym("lb")}, []any{alSym("ret"), 1}},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("i"), alSym("i64"), 0}},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("la")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("va"),
											alSym("i64"),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i8"), alSym("oa"), alSym("i"), 1, 16},
											},
										},
										[]any{
											alSym("vb"),
											alSym("i64"),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i8"), alSym("ob"), alSym("i"), 1, 16},
											},
										},
									},
									[]any{alSym("if"), []any{alSym("<"), alSym("va"), alSym("vb")}, []any{alSym("ret"), -1}},
									[]any{alSym("if"), []any{alSym(">"), alSym("va"), alSym("vb")}, []any{alSym("ret"), 1}},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
						},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("sa"), alSym("val"), []any{alSym("call"), "rt_b_str", alSym("a")}},
						[]any{alSym("sb"), alSym("val"), []any{alSym("call"), "rt_b_str", alSym("b")}},
					},
					[]any{alSym("tailcall"), "rt_w1d_cmp_str", alSym("sa"), alSym("sb")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_alloc_nil_vec",
				[]any{[]any{alSym("n"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 8}}},
						[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
						[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("pp"),
						0,
						[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 104},
					},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("n")},
						[]any{alSym("storex"), alSym("val"), alSym("pp"), alSym("i"), 8, 16, []any{nil}},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_sort_keys",
				[]any{
					[]any{alSym("ks"), alSym("val")},
					[]any{alSym("n"), alSym("i64")},
					[]any{alSym("cache"), alSym("val")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("if"), []any{alSym("<="), alSym("n"), 1}, []any{alSym("ret"), alSym("ks")}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("v0"), alSym("val"), []any{alSym("call"), "rt_w1d_alloc_nil_vec", alSym("n")}},
						[]any{alSym("v1"), alSym("val"), []any{alSym("call"), "rt_w1d_alloc_nil_vec", alSym("n")}},
						[]any{alSym("cur"), alSym("val"), alSym("ks")},
						[]any{alSym("idx"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("idx"), alSym("n")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("k"),
									alSym("val"),
									[]any{
										alSym("load"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
										8,
									},
								},
							},
							[]any{
								alSym("storex"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v0")}, 5}},
								alSym("idx"),
								8,
								16,
								alSym("k"),
							},
							[]any{
								alSym("set!"),
								alSym("cur"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
									16,
								},
							},
							[]any{alSym("set!"), alSym("idx"), []any{alSym("+"), alSym("idx"), 1}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("src"), alSym("val"), alSym("v0")},
							[]any{alSym("dst"), alSym("val"), alSym("v1")},
							[]any{alSym("width"), alSym("i64"), 1},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("width"), alSym("n")},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("lo"), alSym("i64"), 0}},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("lo"), alSym("n")},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("mid"), alSym("i64"), []any{alSym("+"), alSym("lo"), alSym("width")}},
											[]any{alSym("hi"), alSym("i64"), []any{alSym("+"), alSym("mid"), alSym("width")}},
										},
										[]any{
											alSym("if"),
											[]any{alSym(">"), alSym("mid"), alSym("n")},
											[]any{alSym("set!"), alSym("mid"), alSym("n")},
										},
										[]any{
											alSym("if"),
											[]any{alSym(">"), alSym("hi"), alSym("n")},
											[]any{alSym("set!"), alSym("hi"), alSym("n")},
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{alSym("il"), alSym("i64"), alSym("lo")},
												[]any{alSym("ir"), alSym("i64"), alSym("mid")},
												[]any{alSym("ok"), alSym("i64"), alSym("lo")},
											},
											[]any{
												alSym("while"),
												[]any{alSym("<"), alSym("ok"), alSym("hi")},
												[]any{
													alSym("if"),
													[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
													[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
												},
												[]any{
													alSym("let"),
													[]any{[]any{alSym("take_left"), alSym("b1"), []any{alSym("=="), 0, 1}}},
													[]any{
														alSym("if"),
														[]any{alSym(">="), alSym("ir"), alSym("hi")},
														[]any{alSym("set!"), alSym("take_left"), []any{alSym("=="), 0, 0}},
														[]any{
															alSym("if"),
															[]any{alSym("<"), alSym("il"), alSym("mid")},
															[]any{
																alSym("let*"),
																[]any{
																	[]any{
																		alSym("el"),
																		alSym("val"),
																		[]any{
																			alSym("loadx"),
																			alSym("val"),
																			[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("src")}, 5}},
																			alSym("il"),
																			8,
																			16,
																		},
																	},
																	[]any{
																		alSym("er"),
																		alSym("val"),
																		[]any{
																			alSym("loadx"),
																			alSym("val"),
																			[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("src")}, 5}},
																			alSym("ir"),
																			8,
																			16,
																		},
																	},
																	[]any{
																		alSym("c"),
																		alSym("i64"),
																		[]any{alSym("call"), "rt_w1d_key_cmp", alSym("el"), alSym("er"), alSym("cache")},
																	},
																},
																[]any{
																	alSym("if"),
																	[]any{alSym("<="), alSym("c"), 0},
																	[]any{alSym("set!"), alSym("take_left"), []any{alSym("=="), 0, 0}},
																},
															},
														},
													},
													[]any{
														alSym("if"),
														alSym("take_left"),
														[]any{
															alSym("let"),
															[]any{
																[]any{
																	alSym("el"),
																	alSym("val"),
																	[]any{
																		alSym("loadx"),
																		alSym("val"),
																		[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("src")}, 5}},
																		alSym("il"),
																		8,
																		16,
																	},
																},
															},
															[]any{
																alSym("storex"),
																alSym("val"),
																[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("dst")}, 5}},
																alSym("ok"),
																8,
																16,
																alSym("el"),
															},
															[]any{alSym("set!"), alSym("il"), []any{alSym("+"), alSym("il"), 1}},
														},
														[]any{
															alSym("let"),
															[]any{
																[]any{
																	alSym("er"),
																	alSym("val"),
																	[]any{
																		alSym("loadx"),
																		alSym("val"),
																		[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("src")}, 5}},
																		alSym("ir"),
																		8,
																		16,
																	},
																},
															},
															[]any{
																alSym("storex"),
																alSym("val"),
																[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("dst")}, 5}},
																alSym("ok"),
																8,
																16,
																alSym("er"),
															},
															[]any{alSym("set!"), alSym("ir"), []any{alSym("+"), alSym("ir"), 1}},
														},
													},
													[]any{alSym("set!"), alSym("ok"), []any{alSym("+"), alSym("ok"), 1}},
												},
											},
										},
										[]any{
											alSym("set!"),
											alSym("lo"),
											[]any{alSym("+"), alSym("lo"), []any{alSym("*"), alSym("width"), 2}},
										},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("tmp"), alSym("val"), alSym("src")}},
								[]any{alSym("set!"), alSym("src"), alSym("dst")},
								[]any{alSym("set!"), alSym("dst"), alSym("tmp")},
							},
							[]any{alSym("set!"), alSym("width"), []any{alSym("*"), alSym("width"), 2}},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("out"), alSym("val"), []any{nil}},
								[]any{alSym("j"), alSym("i64"), []any{alSym("-"), alSym("n"), 1}},
							},
							[]any{
								alSym("while"),
								[]any{alSym(">="), alSym("j"), 0},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("ek"),
											alSym("val"),
											[]any{
												alSym("loadx"),
												alSym("val"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("src")}, 5}},
												alSym("j"),
												8,
												16,
											},
										},
									},
									[]any{alSym("set!"), alSym("out"), []any{alSym("call"), "rt_b_cons", alSym("ek"), alSym("out")}},
									[]any{alSym("set!"), alSym("j"), []any{alSym("-"), alSym("j"), 1}},
								},
							},
							[]any{alSym("ret"), alSym("out")},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_hnode_keys",
				[]any{[]any{alSym("hn"), alSym("val")}, []any{alSym("acc"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("ns"),
							alSym("i64"),
							[]any{
								alSym("shr"),
								[]any{
									alSym("-"),
									[]any{
										alSym("shr"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
											0,
										},
										8,
									},
									16,
								},
								3,
							},
						},
						[]any{alSym("cur"), alSym("val"), alSym("acc")},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("ns")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("el"),
									alSym("val"),
									[]any{
										alSym("loadx"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
										alSym("i"),
										8,
										16,
									},
								},
								[]any{alSym("ew"), alSym("i64"), []any{alSym("val->i64"), alSym("el")}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("ew"), 7}, 1},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("k"),
											alSym("val"),
											[]any{
												alSym("load"),
												alSym("val"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ew"), 1}},
												8,
											},
										},
									},
									[]any{alSym("set!"), alSym("cur"), []any{alSym("call"), "rt_b_cons", alSym("k"), alSym("cur")}},
								},
								[]any{
									alSym("set!"),
									alSym("cur"),
									[]any{alSym("call"), "rt_w1d_hnode_keys", alSym("el"), alSym("cur")},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{alSym("ret"), alSym("cur")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_map_keys_raw",
				[]any{[]any{alSym("m"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("root"),
							alSym("val"),
							[]any{
								alSym("load"),
								alSym("val"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("m")}, 5}},
								16,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("val->i64"), alSym("root")}, 7},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{alSym("tailcall"), "rt_w1d_hnode_keys", alSym("root"), []any{nil}},
				},
			},
			[]any{
				alSym("routine"),
				"rt_b_map_keys",
				[]any{[]any{alSym("m"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("m")}}},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_map"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
									0,
								},
								248,
							},
							168,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_map"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("cnt"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
									8,
								},
							},
							[]any{alSym("raw_keys"), alSym("val"), []any{alSym("call"), "rt_w1d_map_keys_raw", alSym("m")}},
						},
						[]any{alSym("tailcall"), "rt_w1d_sort_keys", alSym("raw_keys"), alSym("cnt"), []any{nil}},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_b_map_from_pairs",
				[]any{[]any{alSym("pairs"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("cur"), alSym("val"), alSym("pairs")},
						[]any{alSym("acc"), alSym("val"), []any{alSym("call"), "rt_b_make_map"}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("cp"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
								},
								[]any{alSym("pr"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 8}},
								[]any{alSym("tl"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 16}},
								[]any{alSym("pw"), alSym("i64"), []any{alSym("val->i64"), alSym("pr")}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("and"), alSym("pw"), 7}, 1},
								[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_pair"}, []any{alSym("ret"), []any{nil}}},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("pk"),
										alSym("val"),
										[]any{
											alSym("load"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("pw"), 1}},
											8,
										},
									},
									[]any{
										alSym("pv"),
										alSym("val"),
										[]any{
											alSym("load"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("pw"), 1}},
											16,
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("acc"),
									[]any{alSym("call"), "rt_b_map_put", alSym("acc"), alSym("pk"), alSym("pv")},
								},
								[]any{alSym("set!"), alSym("cur"), alSym("tl")},
							},
						},
					},
					[]any{alSym("ret"), alSym("acc")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_hnode_merge_into",
				[]any{[]any{alSym("hn"), alSym("val")}, []any{alSym("m"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("ns"),
							alSym("i64"),
							[]any{
								alSym("shr"),
								[]any{
									alSym("-"),
									[]any{
										alSym("shr"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
											0,
										},
										8,
									},
									16,
								},
								3,
							},
						},
						[]any{alSym("acc"), alSym("val"), alSym("m")},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("ns")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("el"),
									alSym("val"),
									[]any{
										alSym("loadx"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hn")}, 5}},
										alSym("i"),
										8,
										16,
									},
								},
								[]any{alSym("ew"), alSym("i64"), []any{alSym("val->i64"), alSym("el")}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("and"), alSym("ew"), 7}, 1},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("pk"),
											alSym("val"),
											[]any{
												alSym("load"),
												alSym("val"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ew"), 1}},
												8,
											},
										},
										[]any{
											alSym("pv"),
											alSym("val"),
											[]any{
												alSym("load"),
												alSym("val"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ew"), 1}},
												16,
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("call"), "rt_b_map_put", alSym("acc"), alSym("pk"), alSym("pv")},
									},
								},
								[]any{
									alSym("set!"),
									alSym("acc"),
									[]any{alSym("call"), "rt_w1d_hnode_merge_into", alSym("el"), alSym("acc")},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{alSym("ret"), alSym("acc")},
				},
			},
			[]any{
				alSym("routine"),
				"rt_b_map_merge",
				[]any{[]any{alSym("m1"), alSym("val")}, []any{alSym("m2"), alSym("val")}},
				alSym("->"),
				[]any{alSym("val")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("w1"), alSym("i64"), []any{alSym("val->i64"), alSym("m1")}},
						[]any{alSym("w2"), alSym("i64"), []any{alSym("val->i64"), alSym("m2")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("w1"), 7}, 5},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_map"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w1"), 5}},
									0,
								},
								248,
							},
							168,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_map"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("w2"), 7}, 5},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_map"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w2"), 5}},
									0,
								},
								248,
							},
							168,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_map"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("r1"),
								alSym("val"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w1"), 5}},
									16,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("val->i64"), alSym("r1")}, 7},
							[]any{alSym("ret"), alSym("m2")},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("r2"),
									alSym("val"),
									[]any{
										alSym("load"),
										alSym("val"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("m2")}, 5}},
										16,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("val->i64"), alSym("r2")}, 7},
								[]any{alSym("ret"), alSym("m1")},
							},
							[]any{alSym("tailcall"), "rt_w1d_hnode_merge_into", alSym("r2"), alSym("m1")},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1d_slice_eq_range",
				[]any{
					[]any{alSym("sl"), alSym("val")},
					[]any{alSym("b2"), alSym("i64")},
					[]any{alSym("len2"), alSym("i64")},
				},
				alSym("->"),
				[]any{alSym("i64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("sw"), alSym("i64"), []any{alSym("val->i64"), alSym("sl")}}},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("sw"), 7}, 5},
						[]any{alSym("ret"), 0},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("sw"), 5}}}},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("sp"), 0}, 248},
								200,
							},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("load"), alSym("i64"), alSym("sp"), 24}, alSym("len2")},
							[]any{alSym("ret"), 0},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("bstr"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 8}},
								[]any{alSym("off"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 16}},
								[]any{
									alSym("b1"),
									alSym("i64"),
									[]any{
										alSym("+"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bstr")}, 2}, 16},
										alSym("off"),
									},
								},
							},
							[]any{alSym("if"), []any{alSym("=="), alSym("b1"), alSym("b2")}, []any{alSym("ret"), 1}},
							[]any{
								alSym("tailcall"),
								"rt_w1d_eq_bytes_raw",
								alSym("b1"),
								alSym("len2"),
								alSym("b2"),
								alSym("len2"),
							},
						},
					},
				},
			},
			[]any{
				alSym("routine"),
				"rt_map_get_str_range",
				[]any{
					[]any{alSym("m"), alSym("val")},
					[]any{alSym("s"), alSym("val")},
					[]any{alSym("i"), alSym("val")},
					[]any{alSym("j"), alSym("val")},
				},
				alSym("->"),
				[]any{alSym("val")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("i")}},
						[]any{alSym("wj"), alSym("i64"), []any{alSym("val->i64"), alSym("j")}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
							[]any{alSym("!="), []any{alSym("and"), alSym("wj"), 7}, 0},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("si"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
							[]any{alSym("sj"), alSym("i64"), []any{alSym("sar"), alSym("wj"), 3}},
							[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
							[]any{alSym("ts"), alSym("i64"), []any{alSym("and"), alSym("ws"), 7}},
							[]any{alSym("base"), alSym("i64"), 0},
							[]any{alSym("slen"), alSym("i64"), 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("ts"), 2},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("os"), alSym("i64"), []any{alSym("-"), alSym("ws"), 2}}},
								[]any{
									alSym("set!"),
									alSym("slen"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("os")}, 8},
								},
								[]any{alSym("set!"), alSym("base"), []any{alSym("+"), alSym("os"), 16}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("ts"), 5},
									[]any{
										alSym("=="),
										[]any{
											alSym("and"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 5}},
												0,
											},
											248,
										},
										200,
									},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 5}}},
										[]any{alSym("bstr"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 8}},
										[]any{alSym("off"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 16}},
									},
									[]any{alSym("set!"), alSym("slen"), []any{alSym("load"), alSym("i64"), alSym("sp"), 24}},
									[]any{
										alSym("set!"),
										alSym("base"),
										[]any{
											alSym("+"),
											[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bstr")}, 2}, 16},
											alSym("off"),
										},
									},
								},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_err_not_str"},
									[]any{alSym("ret"), []any{nil}},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), alSym("si"), 0},
								[]any{alSym(">"), alSym("si"), alSym("sj")},
								[]any{alSym(">"), alSym("sj"), alSym("slen")},
							},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("wm"), alSym("i64"), []any{alSym("val->i64"), alSym("m")}}},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("and"), alSym("wm"), 7}, 5},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_err_not_map"},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{
										alSym("and"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wm"), 5}},
											0,
										},
										248,
									},
									168,
								},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_err_not_map"},
									[]any{alSym("ret"), []any{nil}},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("cur"),
										alSym("val"),
										[]any{
											alSym("load"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wm"), 5}},
											16,
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("val->i64"), alSym("cur")}, 7},
									[]any{alSym("ret"), []any{nil}},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("rptr"), alSym("i64"), []any{alSym("+"), alSym("base"), alSym("si")}},
										[]any{alSym("rlen"), alSym("i64"), []any{alSym("-"), alSym("sj"), alSym("si")}},
										[]any{
											alSym("h"),
											alSym("i64"),
											[]any{alSym("call"), "rt_w1d_hash_bytes", alSym("rptr"), alSym("rlen")},
										},
										[]any{alSym("sh"), alSym("i64"), 0},
									},
									[]any{
										alSym("while"),
										[]any{alSym("=="), 1, 1},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("cp"),
													alSym("ptr"),
													[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 5}},
												},
												[]any{alSym("bm"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("cp"), 8}},
											},
											[]any{
												alSym("if"),
												[]any{alSym("!="), []any{alSym("and"), alSym("bm"), 4294967296}, 0},
												[]any{
													alSym("let*"),
													[]any{
														[]any{alSym("hdr"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("cp"), 0}},
														[]any{
															alSym("ns"),
															alSym("i64"),
															[]any{alSym("shr"), []any{alSym("-"), []any{alSym("shr"), alSym("hdr"), 8}, 16}, 3},
														},
														[]any{alSym("idx"), alSym("i64"), 0},
													},
													[]any{
														alSym("while"),
														[]any{alSym("<"), alSym("idx"), alSym("ns")},
														[]any{
															alSym("let*"),
															[]any{
																[]any{
																	alSym("pr"),
																	alSym("val"),
																	[]any{alSym("loadx"), alSym("val"), alSym("cp"), alSym("idx"), 8, 16},
																},
																[]any{
																	alSym("pk"),
																	alSym("val"),
																	[]any{
																		alSym("load"),
																		alSym("val"),
																		[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("pr")}, 1}},
																		8,
																	},
																},
															},
															[]any{
																alSym("if"),
																[]any{
																	alSym("!="),
																	[]any{alSym("call"), "rt_w1d_slice_eq_range", alSym("pk"), alSym("rptr"), alSym("rlen")},
																	0,
																},
																[]any{
																	alSym("ret"),
																	[]any{
																		alSym("load"),
																		alSym("val"),
																		[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("pr")}, 1}},
																		16,
																	},
																},
															},
														},
														[]any{alSym("set!"), alSym("idx"), []any{alSym("+"), alSym("idx"), 1}},
													},
													[]any{alSym("ret"), []any{nil}},
												},
											},
											[]any{
												alSym("let*"),
												[]any{
													[]any{
														alSym("bit_idx"),
														alSym("i64"),
														[]any{alSym("and"), []any{alSym("shr"), alSym("h"), alSym("sh")}, 31},
													},
													[]any{alSym("bit"), alSym("i64"), []any{alSym("shl"), 1, alSym("bit_idx")}},
												},
												[]any{
													alSym("if"),
													[]any{alSym("=="), []any{alSym("and"), alSym("bm"), alSym("bit")}, 0},
													[]any{alSym("ret"), []any{nil}},
												},
												[]any{
													alSym("let*"),
													[]any{
														[]any{
															alSym("slot_idx"),
															alSym("i64"),
															[]any{alSym("popcnt"), []any{alSym("and"), alSym("bm"), []any{alSym("-"), alSym("bit"), 1}}},
														},
														[]any{
															alSym("el"),
															alSym("val"),
															[]any{alSym("loadx"), alSym("val"), alSym("cp"), alSym("slot_idx"), 8, 16},
														},
														[]any{alSym("ew"), alSym("i64"), []any{alSym("val->i64"), alSym("el")}},
													},
													[]any{
														alSym("if"),
														[]any{alSym("=="), []any{alSym("and"), alSym("ew"), 7}, 1},
														[]any{
															alSym("let"),
															[]any{
																[]any{
																	alSym("pk"),
																	alSym("val"),
																	[]any{
																		alSym("load"),
																		alSym("val"),
																		[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ew"), 1}},
																		8,
																	},
																},
															},
															[]any{
																alSym("if"),
																[]any{
																	alSym("!="),
																	[]any{alSym("call"), "rt_w1d_slice_eq_range", alSym("pk"), alSym("rptr"), alSym("rlen")},
																	0,
																},
																[]any{
																	alSym("ret"),
																	[]any{
																		alSym("load"),
																		alSym("val"),
																		[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ew"), 1}},
																		16,
																	},
																},
																[]any{alSym("ret"), []any{nil}},
															},
														},
													},
													[]any{alSym("set!"), alSym("cur"), alSym("el")},
													[]any{alSym("set!"), alSym("sh"), []any{alSym("+"), alSym("sh"), 5}},
												},
											},
										},
									},
									[]any{alSym("ret"), []any{nil}},
								},
							},
						},
					},
				},
			},
		})),
	)
}

// Returns Wave 1 Data zero-copy string slice routines (slice, ref, eq, conversions)
// along with range-based string equality, search, and join utilities.
func xaAirRtW1dSliceRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_slice_chk",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("i"), alSym("val")},
				[]any{alSym("j"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("i")}},
					[]any{alSym("wj"), alSym("i64"), []any{alSym("val->i64"), alSym("j")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("wj"), 7}, 0},
					},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("si"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
						[]any{alSym("sj"), alSym("i64"), []any{alSym("sar"), alSym("wj"), 3}},
						[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
						[]any{alSym("ts"), alSym("i64"), []any{alSym("and"), alSym("ws"), 7}},
						[]any{alSym("slen"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("ts"), 2},
						[]any{
							alSym("set!"),
							alSym("slen"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
								8,
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("ts"), 5},
								[]any{
									alSym("=="),
									[]any{
										alSym("and"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 5}},
											0,
										},
										248,
									},
									200,
								},
							},
							[]any{
								alSym("set!"),
								alSym("slen"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 5}},
									24,
								},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_err_not_str"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("si"), 0},
							[]any{alSym(">"), alSym("si"), alSym("sj")},
							[]any{alSym(">"), alSym("sj"), alSym("slen")},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{alSym("ret"), []any{nil}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_slice",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("start"), alSym("val")},
				[]any{alSym("end"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("w1"), alSym("i64"), []any{alSym("val->i64"), alSym("start")}},
					[]any{alSym("w2"), alSym("i64"), []any{alSym("val->i64"), alSym("end")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("w1"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("w2"), 7}, 0},
					},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
						[]any{alSym("ts"), alSym("i64"), []any{alSym("and"), alSym("ws"), 7}},
						[]any{alSym("bstr"), alSym("val"), alSym("s")},
						[]any{alSym("off0"), alSym("i64"), 0},
						[]any{alSym("len0"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("ts"), 2},
						[]any{
							alSym("set!"),
							alSym("len0"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
								8,
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("ts"), 5},
								[]any{
									alSym("=="),
									[]any{
										alSym("and"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 5}},
											0,
										},
										248,
									},
									200,
								},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 5}}}},
								[]any{alSym("set!"), alSym("bstr"), []any{alSym("load"), alSym("val"), alSym("sp"), 8}},
								[]any{alSym("set!"), alSym("off0"), []any{alSym("load"), alSym("i64"), alSym("sp"), 16}},
								[]any{alSym("set!"), alSym("len0"), []any{alSym("load"), alSym("i64"), alSym("sp"), 24}},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_err_not_str"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("si"), alSym("i64"), []any{alSym("sar"), alSym("w1"), 3}},
							[]any{alSym("ei"), alSym("i64"), []any{alSym("sar"), alSym("w2"), 3}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), alSym("si"), 0},
								[]any{alSym(">"), alSym("si"), alSym("ei")},
								[]any{alSym(">"), alSym("ei"), alSym("len0")},
							},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", 32}},
								[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
							},
							[]any{alSym("store"), alSym("i64"), alSym("pp"), 0, 8392},
							[]any{alSym("store"), alSym("val"), alSym("pp"), 8, alSym("bstr")},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("pp"),
								16,
								[]any{alSym("+"), alSym("off0"), alSym("si")},
							},
							[]any{
								alSym("store"),
								alSym("i64"),
								alSym("pp"),
								24,
								[]any{alSym("-"), alSym("ei"), alSym("si")},
							},
							[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_slicep",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("ret"), []any{nil}},
				},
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
						alSym("ret"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("hdr"), 248}, 200},
							[]any{alSym("true")},
							[]any{nil},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_slice_len",
			[]any{[]any{alSym("sl"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("sl")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_slice"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("sp"), 0}, 248},
							200,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_slice"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("fix-word"),
							[]any{alSym("shl"), []any{alSym("load"), alSym("i64"), alSym("sp"), 24}, 3},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_slice_ref",
			[]any{[]any{alSym("sl"), alSym("val")}, []any{alSym("idx"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("sl")}},
					[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_slice"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("sp"), 0}, 248},
							200,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_slice"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("slen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 24}},
							[]any{alSym("i"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("i"), 0},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), alSym("slen")}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), alSym("i"), 0},
								[]any{alSym(">="), alSym("i"), alSym("slen")},
							},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("bstr"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 8}},
								[]any{alSym("off"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 16}},
								[]any{
									alSym("bp"),
									alSym("ptr"),
									[]any{
										alSym("i64->ptr"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bstr")}, 2}, 16},
									},
								},
								[]any{
									alSym("b"),
									alSym("i8"),
									[]any{alSym("load"), alSym("i8"), alSym("bp"), []any{alSym("+"), alSym("off"), alSym("i")}},
								},
							},
							[]any{
								alSym("ret"),
								[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("zext"), alSym("i64"), alSym("b")}, 3}},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_slice_eq",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{alSym("tailcall"), "rt_w1d_slice_eq_full", alSym("a"), alSym("b")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("and"), alSym("wa"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("wb"), 7}, 2},
							[]any{
								alSym("tailcall"),
								"rt_w1d_eq_bytes_val",
								[]any{alSym("+"), alSym("wa"), 14},
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 2}},
									8,
								},
								[]any{alSym("+"), alSym("wb"), 14},
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 2}},
									8,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 5},
								[]any{
									alSym("!="),
									[]any{
										alSym("and"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
											0,
										},
										248,
									},
									200,
								},
							},
							[]any{alSym("tailcall"), "rt_w1d_slice_eq_full", alSym("a"), alSym("b")},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("spb"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}}}},
							[]any{
								alSym("tailcall"),
								"rt_w1d_eq_bytes_val",
								[]any{alSym("+"), alSym("wa"), 14},
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 2}},
									8,
								},
								[]any{
									alSym("+"),
									[]any{
										alSym("+"),
										[]any{alSym("val->i64"), []any{alSym("load"), alSym("val"), alSym("spb"), 8}},
										14,
									},
									[]any{alSym("load"), alSym("i64"), alSym("spb"), 16},
								},
								[]any{alSym("load"), alSym("i64"), alSym("spb"), 24},
							},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wa"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
									0,
								},
								248,
							},
							200,
						},
					},
					[]any{alSym("tailcall"), "rt_w1d_slice_eq_full", alSym("a"), alSym("b")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("spa"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}}},
						[]any{
							alSym("pa"),
							alSym("i64"),
							[]any{
								alSym("+"),
								[]any{
									alSym("+"),
									[]any{alSym("val->i64"), []any{alSym("load"), alSym("val"), alSym("spa"), 8}},
									14,
								},
								[]any{alSym("load"), alSym("i64"), alSym("spa"), 16},
							},
						},
						[]any{alSym("la"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("spa"), 24}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("and"), alSym("wb"), 7}, 2},
						[]any{
							alSym("tailcall"),
							"rt_w1d_eq_bytes_val",
							alSym("pa"),
							alSym("la"),
							[]any{alSym("+"), alSym("wb"), 14},
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 2}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 5},
							[]any{
								alSym("!="),
								[]any{
									alSym("and"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
										0,
									},
									248,
								},
								200,
							},
						},
						[]any{alSym("tailcall"), "rt_w1d_slice_eq_full", alSym("a"), alSym("b")},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("spb"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}}}},
						[]any{
							alSym("tailcall"),
							"rt_w1d_eq_bytes_val",
							alSym("pa"),
							alSym("la"),
							[]any{
								alSym("+"),
								[]any{
									alSym("+"),
									[]any{alSym("val->i64"), []any{alSym("load"), alSym("val"), alSym("spb"), 8}},
									14,
								},
								[]any{alSym("load"), alSym("i64"), alSym("spb"), 16},
							},
							[]any{alSym("load"), alSym("i64"), alSym("spb"), 24},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_slice_eq_full",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
					[]any{alSym("ta"), alSym("i64"), []any{alSym("and"), alSym("wa"), 7}},
					[]any{alSym("tb"), alSym("i64"), []any{alSym("and"), alSym("wb"), 7}},
					[]any{alSym("ba"), alSym("i64"), 0},
					[]any{alSym("la"), alSym("i64"), 0},
					[]any{alSym("bb"), alSym("i64"), 0},
					[]any{alSym("lb"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("ta"), 2},
					[]any{
						alSym("progn"),
						[]any{
							alSym("set!"),
							alSym("la"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 2}},
								8,
							},
						},
						[]any{alSym("set!"), alSym("ba"), []any{alSym("+"), []any{alSym("-"), alSym("wa"), 2}, 16}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("ta"), 5},
							[]any{
								alSym("=="),
								[]any{
									alSym("and"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
										0,
									},
									248,
								},
								200,
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}}},
								[]any{alSym("bs"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 8}},
							},
							[]any{alSym("set!"), alSym("la"), []any{alSym("load"), alSym("i64"), alSym("sp"), 24}},
							[]any{
								alSym("set!"),
								alSym("ba"),
								[]any{
									alSym("+"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bs")}, 2}, 16},
									[]any{alSym("load"), alSym("i64"), alSym("sp"), 16},
								},
							},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_str"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tb"), 2},
					[]any{
						alSym("progn"),
						[]any{
							alSym("set!"),
							alSym("lb"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 2}},
								8,
							},
						},
						[]any{alSym("set!"), alSym("bb"), []any{alSym("+"), []any{alSym("-"), alSym("wb"), 2}, 16}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("tb"), 5},
							[]any{
								alSym("=="),
								[]any{
									alSym("and"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
										0,
									},
									248,
								},
								200,
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}}},
								[]any{alSym("bs"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 8}},
							},
							[]any{alSym("set!"), alSym("lb"), []any{alSym("load"), alSym("i64"), alSym("sp"), 24}},
							[]any{
								alSym("set!"),
								alSym("bb"),
								[]any{
									alSym("+"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bs")}, 2}, 16},
									[]any{alSym("load"), alSym("i64"), alSym("sp"), 16},
								},
							},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_str"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("la"), alSym("lb")},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{
						alSym("call-void"),
						"rt_w1d_sb_charge",
						[]any{alSym("+"), 1, []any{alSym("shr"), alSym("la"), 6}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("ba"), alSym("bb")},
					[]any{alSym("ret"), []any{alSym("true")}},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("call"), "rt_w1d_eq_bytes_raw", alSym("ba"), alSym("la"), alSym("bb"), alSym("lb")},
							0,
						},
						[]any{alSym("true")},
						[]any{nil},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_slice_to_string",
			[]any{[]any{alSym("sl"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("sl")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_slice"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								0,
							},
							248,
						},
						200,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_slice"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								24,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<="), alSym("slen"), 0},
						[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("slen"), 1},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}}},
								[]any{alSym("bstr"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 8}},
								[]any{alSym("off"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 16}},
								[]any{
									alSym("b"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i8"),
											[]any{
												alSym("i64->ptr"),
												[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bstr")}, 2}, 16},
											},
											alSym("off"),
										},
									},
								},
								[]any{
									alSym("tbl"),
									alSym("i64"),
									[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_byte_strs"}},
								},
							},
							[]any{
								alSym("ret"),
								[]any{
									alSym("i64->val"),
									[]any{alSym("or"), []any{alSym("+"), alSym("tbl"), []any{alSym("*"), alSym("b"), 24}}, 2},
								},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("slen")}},
							[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}},
							[]any{
								alSym("sp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("sl")}, 5}},
							},
							[]any{alSym("bstr"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 8}},
							[]any{alSym("off"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 16}},
							[]any{
								alSym("src"),
								alSym("i64"),
								[]any{
									alSym("+"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bstr")}, 2}, 16},
									alSym("off"),
								},
							},
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
							[]any{alSym("i64->ptr"), alSym("src")},
							alSym("slen"),
						},
						[]any{alSym("ret"), alSym("out")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_slice_to_symbol",
			[]any{[]any{alSym("sl"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("sl")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_slice"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("sp"), 0}, 248},
							200,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_slice"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("slen"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 24}}},
						[]any{
							alSym("if"),
							[]any{alSym("<="), alSym("slen"), 512},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("bstr"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 8}},
									[]any{alSym("off"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 16}},
									[]any{
										alSym("src"),
										alSym("i64"),
										[]any{
											alSym("+"),
											[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bstr")}, 2}, 16},
											alSym("off"),
										},
									},
								},
								[]any{alSym("tailcall"), "rt_intern_buf_ptr", alSym("src"), alSym("slen")},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("s"), alSym("val"), []any{alSym("call"), "rt_b_slice_to_string", alSym("sl")}}},
								[]any{alSym("tailcall"), "rt_b_string_to_symbol", alSym("s")},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_str_range_eq",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("i"), alSym("val")},
				[]any{alSym("j"), alSym("val")},
				[]any{alSym("other"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("i")}},
					[]any{alSym("wj"), alSym("i64"), []any{alSym("val->i64"), alSym("j")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("wj"), 7}, 0},
					},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("si"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
						[]any{alSym("sj"), alSym("i64"), []any{alSym("sar"), alSym("wj"), 3}},
						[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
						[]any{alSym("ts"), alSym("i64"), []any{alSym("and"), alSym("ws"), 7}},
						[]any{alSym("ba"), alSym("i64"), 0},
						[]any{alSym("slen"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("ts"), 2},
						[]any{
							alSym("progn"),
							[]any{
								alSym("set!"),
								alSym("slen"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
									8,
								},
							},
							[]any{alSym("set!"), alSym("ba"), []any{alSym("+"), []any{alSym("-"), alSym("ws"), 2}, 16}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("ts"), 5},
								[]any{
									alSym("=="),
									[]any{
										alSym("and"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 5}},
											0,
										},
										248,
									},
									200,
								},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("sp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 5}}},
									[]any{alSym("bstr"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 8}},
								},
								[]any{alSym("set!"), alSym("slen"), []any{alSym("load"), alSym("i64"), alSym("sp"), 24}},
								[]any{
									alSym("set!"),
									alSym("ba"),
									[]any{
										alSym("+"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bstr")}, 2}, 16},
										[]any{alSym("load"), alSym("i64"), alSym("sp"), 16},
									},
								},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_err_not_str"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("si"), 0},
							[]any{alSym(">"), alSym("si"), alSym("sj")},
							[]any{alSym(">"), alSym("sj"), alSym("slen")},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("other")}},
							[]any{alSym("to"), alSym("i64"), []any{alSym("and"), alSym("wo"), 7}},
							[]any{alSym("bb"), alSym("i64"), 0},
							[]any{alSym("lb"), alSym("i64"), 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("to"), 2},
							[]any{
								alSym("progn"),
								[]any{
									alSym("set!"),
									alSym("lb"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wo"), 2}},
										8,
									},
								},
								[]any{alSym("set!"), alSym("bb"), []any{alSym("+"), []any{alSym("-"), alSym("wo"), 2}, 16}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{alSym("=="), alSym("to"), 5},
									[]any{
										alSym("=="),
										[]any{
											alSym("and"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wo"), 5}},
												0,
											},
											248,
										},
										200,
									},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("sp2"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("wo"), 5}}},
										[]any{alSym("bstr2"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp2"), 8}},
									},
									[]any{alSym("set!"), alSym("lb"), []any{alSym("load"), alSym("i64"), alSym("sp2"), 24}},
									[]any{
										alSym("set!"),
										alSym("bb"),
										[]any{
											alSym("+"),
											[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bstr2")}, 2}, 16},
											[]any{alSym("load"), alSym("i64"), alSym("sp2"), 16},
										},
									},
								},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_err_not_str"},
									[]any{alSym("ret"), []any{nil}},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("rlen"), alSym("i64"), []any{alSym("-"), alSym("sj"), alSym("si")}}},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("rlen"), alSym("lb")},
								[]any{alSym("ret"), []any{nil}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{
									alSym("call-void"),
									"rt_w1d_sb_charge",
									[]any{alSym("+"), 1, []any{alSym("shr"), alSym("rlen"), 6}},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("+"), alSym("ba"), alSym("si")}, alSym("bb")},
								[]any{alSym("ret"), []any{alSym("true")}},
							},
							[]any{
								alSym("ret"),
								[]any{
									alSym("if"),
									[]any{
										alSym("!="),
										[]any{
											alSym("call"),
											"rt_w1d_eq_bytes_raw",
											[]any{alSym("+"), alSym("ba"), alSym("si")},
											alSym("rlen"),
											alSym("bb"),
											alSym("lb"),
										},
										0,
									},
									[]any{alSym("true")},
									[]any{nil},
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_str_range_to_str",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("i"), alSym("val")},
				[]any{alSym("j"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("i")}},
					[]any{alSym("wj"), alSym("i64"), []any{alSym("val->i64"), alSym("j")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("wj"), 7}, 0},
					},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("si"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
						[]any{alSym("sj"), alSym("i64"), []any{alSym("sar"), alSym("wj"), 3}},
						[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
						[]any{alSym("ts"), alSym("i64"), []any{alSym("and"), alSym("ws"), 7}},
						[]any{alSym("slen"), alSym("i64"), 0},
						[]any{alSym("is_slice"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("ts"), 2},
						[]any{
							alSym("set!"),
							alSym("slen"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
								8,
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("ts"), 5},
								[]any{
									alSym("=="),
									[]any{
										alSym("and"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 5}},
											0,
										},
										248,
									},
									200,
								},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("set!"),
									alSym("slen"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 5}},
										24,
									},
								},
								[]any{alSym("set!"), alSym("is_slice"), 1},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_err_not_str"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("si"), 0},
							[]any{alSym(">"), alSym("si"), alSym("sj")},
							[]any{alSym(">"), alSym("sj"), alSym("slen")},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("rlen"), alSym("i64"), []any{alSym("-"), alSym("sj"), alSym("si")}}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("rlen"), 0},
							[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("rlen")}},
								[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}},
								[]any{alSym("src"), alSym("i64"), 0},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("is_slice"), 0},
								[]any{
									alSym("set!"),
									alSym("src"),
									[]any{
										alSym("+"),
										[]any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2},
										[]any{alSym("+"), 16, alSym("si")},
									},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("sp"),
											alSym("ptr"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 5}},
										},
										[]any{alSym("bstr"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 8}},
										[]any{alSym("off"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 16}},
									},
									[]any{
										alSym("set!"),
										alSym("src"),
										[]any{
											alSym("+"),
											[]any{
												alSym("+"),
												[]any{alSym("-"), []any{alSym("val->i64"), alSym("bstr")}, 2},
												[]any{alSym("+"), 16, alSym("off")},
											},
											alSym("si"),
										},
									},
								},
							},
							[]any{
								alSym("memcpy"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
								[]any{alSym("i64->ptr"), alSym("src")},
								alSym("rlen"),
							},
							[]any{alSym("ret"), alSym("out")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_str_range_to_sym",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("i"), alSym("val")},
				[]any{alSym("j"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("i")}},
					[]any{alSym("wj"), alSym("i64"), []any{alSym("val->i64"), alSym("j")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("wj"), 7}, 0},
					},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("si"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
						[]any{alSym("sj"), alSym("i64"), []any{alSym("sar"), alSym("wj"), 3}},
						[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
						[]any{alSym("ts"), alSym("i64"), []any{alSym("and"), alSym("ws"), 7}},
						[]any{alSym("slen"), alSym("i64"), 0},
						[]any{alSym("is_slice"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("ts"), 2},
						[]any{
							alSym("set!"),
							alSym("slen"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
								8,
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("and"),
								[]any{alSym("=="), alSym("ts"), 5},
								[]any{
									alSym("=="),
									[]any{
										alSym("and"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 5}},
											0,
										},
										248,
									},
									200,
								},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("set!"),
									alSym("slen"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 5}},
										24,
									},
								},
								[]any{alSym("set!"), alSym("is_slice"), 1},
							},
							[]any{
								alSym("progn"),
								[]any{alSym("call-void"), "rt_err_not_str"},
								[]any{alSym("ret"), []any{nil}},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("si"), 0},
							[]any{alSym(">"), alSym("si"), alSym("sj")},
							[]any{alSym(">"), alSym("sj"), alSym("slen")},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("rlen"), alSym("i64"), []any{alSym("-"), alSym("sj"), alSym("si")}}},
						[]any{
							alSym("if"),
							[]any{alSym("<="), alSym("rlen"), 512},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("src"), alSym("i64"), 0}},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("is_slice"), 0},
									[]any{
										alSym("set!"),
										alSym("src"),
										[]any{
											alSym("+"),
											[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}, 16},
											alSym("si"),
										},
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("sp"),
												alSym("ptr"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 5}},
											},
											[]any{alSym("bstr"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 8}},
											[]any{alSym("off"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("sp"), 16}},
										},
										[]any{
											alSym("set!"),
											alSym("src"),
											[]any{
												alSym("+"),
												[]any{
													alSym("+"),
													[]any{alSym("-"), []any{alSym("val->i64"), alSym("bstr")}, 2},
													[]any{alSym("+"), 16, alSym("off")},
												},
												alSym("si"),
											},
										},
									},
								},
								[]any{alSym("tailcall"), "rt_intern_buf_ptr", alSym("src"), alSym("rlen")},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("tmp"),
										alSym("val"),
										[]any{alSym("call"), "rt_str_range_to_str", alSym("s"), alSym("i"), alSym("j")},
									},
								},
								[]any{alSym("tailcall"), "rt_b_string_to_symbol", alSym("tmp")},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_string_eq_at",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("idx"), alSym("val")},
				[]any{alSym("sub"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wsub"), alSym("i64"), []any{alSym("val->i64"), alSym("sub")}},
					[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
						[]any{alSym("!="), []any{alSym("and"), alSym("wsub"), 7}, 2},
						[]any{alSym("!="), []any{alSym("and"), alSym("wi"), 7}, 0},
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					},
					[]any{alSym("tailcall"), "rt_w1d_string_eq_at_full", alSym("s"), alSym("idx"), alSym("sub")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("i"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
								8,
							},
						},
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wsub"), 2}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("i"), 0},
							[]any{alSym(">"), alSym("i"), []any{alSym("-"), alSym("slen"), alSym("n")}},
						},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("impl"),
						[]any{
							alSym("x86-64"),
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("a"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), []any{alSym("+"), alSym("i"), 14}}},
									},
									[]any{alSym("b"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("wsub"), 14}}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("n"), 16},
									[]any{
										alSym("progn"),
										[]any{
											alSym("if"),
											[]any{alSym(">="), alSym("n"), 8},
											[]any{
												alSym("progn"),
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{
															alSym("=="),
															[]any{alSym("load"), alSym("i64"), alSym("a"), 0},
															[]any{alSym("load"), alSym("i64"), alSym("b"), 0},
														},
														[]any{
															alSym("=="),
															[]any{alSym("load"), alSym("i64"), alSym("a"), []any{alSym("-"), alSym("n"), 8}},
															[]any{alSym("load"), alSym("i64"), alSym("b"), []any{alSym("-"), alSym("n"), 8}},
														},
													},
													[]any{alSym("ret"), []any{alSym("true")}},
												},
												[]any{alSym("ret"), []any{nil}},
											},
										},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("j"), alSym("i64"), 0}},
											[]any{
												alSym("while"),
												[]any{alSym("<"), alSym("j"), alSym("n")},
												[]any{
													alSym("if"),
													[]any{
														alSym("!="),
														[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("a"), alSym("j")}},
														[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("b"), alSym("j")}},
													},
													[]any{alSym("ret"), []any{nil}},
												},
												[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
											},
											[]any{alSym("ret"), []any{alSym("true")}},
										},
									},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), []any{alSym("-"), alSym("n"), 1}, 4}}},
									[]any{
										alSym("if"),
										[]any{
											alSym("!="),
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
											65535,
										},
										[]any{alSym("ret"), []any{nil}},
									},
									[]any{
										alSym("while"),
										[]any{alSym(">"), alSym("k"), 0},
										[]any{
											alSym("if"),
											[]any{
												alSym("!="),
												[]any{
													alSym("vmask"),
													[]any{
														alSym("veq"),
														[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("a"), 0},
														[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("b"), 0},
													},
												},
												65535,
											},
											[]any{alSym("ret"), []any{nil}},
										},
										[]any{alSym("set!"), alSym("a"), []any{alSym("ptr+"), alSym("a"), 16}},
										[]any{alSym("set!"), alSym("b"), []any{alSym("ptr+"), alSym("b"), 16}},
										[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
									},
									[]any{alSym("ret"), []any{alSym("true")}},
								},
							},
						},
						[]any{
							alSym("aarch64"),
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("a"),
										alSym("ptr"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), []any{alSym("+"), alSym("i"), 14}}},
									},
									[]any{alSym("b"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("wsub"), 14}}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("n"), 16},
									[]any{
										alSym("progn"),
										[]any{
											alSym("if"),
											[]any{alSym(">="), alSym("n"), 8},
											[]any{
												alSym("progn"),
												[]any{
													alSym("if"),
													[]any{
														alSym("and"),
														[]any{
															alSym("=="),
															[]any{alSym("load"), alSym("i64"), alSym("a"), 0},
															[]any{alSym("load"), alSym("i64"), alSym("b"), 0},
														},
														[]any{
															alSym("=="),
															[]any{alSym("load"), alSym("i64"), alSym("a"), []any{alSym("-"), alSym("n"), 8}},
															[]any{alSym("load"), alSym("i64"), alSym("b"), []any{alSym("-"), alSym("n"), 8}},
														},
													},
													[]any{alSym("ret"), []any{alSym("true")}},
												},
												[]any{alSym("ret"), []any{nil}},
											},
										},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("j"), alSym("i64"), 0}},
											[]any{
												alSym("while"),
												[]any{alSym("<"), alSym("j"), alSym("n")},
												[]any{
													alSym("if"),
													[]any{
														alSym("!="),
														[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("a"), alSym("j")}},
														[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("b"), alSym("j")}},
													},
													[]any{alSym("ret"), []any{nil}},
												},
												[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
											},
											[]any{alSym("ret"), []any{alSym("true")}},
										},
									},
								},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), []any{alSym("-"), alSym("n"), 1}, 4}}},
									[]any{
										alSym("if"),
										[]any{
											alSym("=="),
											[]any{
												alSym("vred"),
												alSym("max"),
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
											0,
										},
										[]any{alSym("ret"), []any{nil}},
									},
									[]any{
										alSym("while"),
										[]any{alSym(">"), alSym("k"), 0},
										[]any{
											alSym("if"),
											[]any{
												alSym("=="),
												[]any{
													alSym("vred"),
													alSym("max"),
													[]any{
														alSym("veq"),
														[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("a"), 0},
														[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("b"), 0},
													},
												},
												0,
											},
											[]any{alSym("ret"), []any{nil}},
										},
										[]any{alSym("set!"), alSym("a"), []any{alSym("ptr+"), alSym("a"), 16}},
										[]any{alSym("set!"), alSym("b"), []any{alSym("ptr+"), alSym("b"), 16}},
										[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
									},
									[]any{alSym("ret"), []any{alSym("true")}},
								},
							},
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1d_eq_bytes_val",
						[]any{alSym("+"), []any{alSym("+"), []any{alSym("-"), alSym("ws"), 2}, 16}, alSym("i")},
						alSym("n"),
						[]any{alSym("+"), []any{alSym("-"), alSym("wsub"), 2}, 16},
						alSym("n"),
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_eq_bytes_val",
			[]any{
				[]any{alSym("pa"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("pb"), alSym("i64")},
				[]any{alSym("lb"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{alSym("if"), []any{alSym("!="), alSym("n"), alSym("lb")}, []any{alSym("ret"), []any{nil}}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("pa"), alSym("pb")},
						[]any{alSym("ret"), []any{alSym("true")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("n"), 16},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("a"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pa")}},
								[]any{alSym("b"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pb")}},
								[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), []any{alSym("-"), alSym("n"), 1}, 4}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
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
									65535,
								},
								[]any{alSym("ret"), []any{nil}},
							},
							[]any{
								alSym("while"),
								[]any{alSym(">"), alSym("k"), 0},
								[]any{
									alSym("if"),
									[]any{
										alSym("!="),
										[]any{
											alSym("vmask"),
											[]any{
												alSym("veq"),
												[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("a"), 0},
												[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("b"), 0},
											},
										},
										65535,
									},
									[]any{alSym("ret"), []any{nil}},
								},
								[]any{alSym("set!"), alSym("a"), []any{alSym("ptr+"), alSym("a"), 16}},
								[]any{alSym("set!"), alSym("b"), []any{alSym("ptr+"), alSym("b"), 16}},
								[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
							},
							[]any{alSym("ret"), []any{alSym("true")}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("n"), 8},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{
										alSym("=="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pa")}, 0},
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pb")}, 0},
									},
									[]any{
										alSym("=="),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("pa")},
											[]any{alSym("-"), alSym("n"), 8},
										},
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("pb")},
											[]any{alSym("-"), alSym("n"), 8},
										},
									},
								},
								[]any{alSym("ret"), []any{alSym("true")}},
							},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("i"), alSym("i64"), 0}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("n")},
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("pa")}, alSym("i")},
									},
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("pb")}, alSym("i")},
									},
								},
								[]any{alSym("ret"), []any{nil}},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{alSym("ret"), []any{alSym("true")}},
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{alSym("if"), []any{alSym("!="), alSym("n"), alSym("lb")}, []any{alSym("ret"), []any{nil}}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("pa"), alSym("pb")},
						[]any{alSym("ret"), []any{alSym("true")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("n"), 16},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("a"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pa")}},
								[]any{alSym("b"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pb")}},
								[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), []any{alSym("-"), alSym("n"), 1}, 4}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{
										alSym("vred"),
										alSym("max"),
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
									0,
								},
								[]any{alSym("ret"), []any{nil}},
							},
							[]any{
								alSym("while"),
								[]any{alSym(">"), alSym("k"), 0},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{
											alSym("vred"),
											alSym("max"),
											[]any{
												alSym("veq"),
												[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("a"), 0},
												[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("b"), 0},
											},
										},
										0,
									},
									[]any{alSym("ret"), []any{nil}},
								},
								[]any{alSym("set!"), alSym("a"), []any{alSym("ptr+"), alSym("a"), 16}},
								[]any{alSym("set!"), alSym("b"), []any{alSym("ptr+"), alSym("b"), 16}},
								[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
							},
							[]any{alSym("ret"), []any{alSym("true")}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("n"), 8},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{
									alSym("and"),
									[]any{
										alSym("=="),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pa")}, 0},
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pb")}, 0},
									},
									[]any{
										alSym("=="),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("pa")},
											[]any{alSym("-"), alSym("n"), 8},
										},
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("pb")},
											[]any{alSym("-"), alSym("n"), 8},
										},
									},
								},
								[]any{alSym("ret"), []any{alSym("true")}},
							},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("i"), alSym("i64"), 0}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("n")},
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("pa")}, alSym("i")},
									},
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("pb")}, alSym("i")},
									},
								},
								[]any{alSym("ret"), []any{nil}},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{alSym("ret"), []any{alSym("true")}},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("ret"),
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{alSym("call"), "rt_w1d_eq_bytes_raw", alSym("pa"), alSym("n"), alSym("pb"), alSym("lb")},
								0,
							},
							[]any{alSym("true")},
							[]any{nil},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_string_eq_at_full",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("idx"), alSym("val")},
				[]any{alSym("sub"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wsub"), alSym("i64"), []any{alSym("val->i64"), alSym("sub")}},
					[]any{alSym("wi"), alSym("i64"), []any{alSym("val->i64"), alSym("idx")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
						[]any{alSym("!="), []any{alSym("and"), alSym("wsub"), 7}, 2},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ti"), alSym("i64"), []any{alSym("and"), alSym("wi"), 7}}},
					[]any{alSym("if"), []any{alSym("=="), alSym("ti"), 6}, []any{alSym("ret"), []any{nil}}},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("ti"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_num"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("i"), alSym("i64"), []any{alSym("sar"), alSym("wi"), 3}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
								8,
							},
						},
						[]any{
							alSym("sublen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wsub"), 2}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("i"), 0},
							[]any{alSym(">"), []any{alSym("+"), alSym("i"), alSym("sublen")}, alSym("slen")},
						},
						[]any{alSym("ret"), []any{nil}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{alSym("+"), 1, []any{alSym("shr"), alSym("sublen"), 6}},
						},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{
									alSym("call"),
									"rt_w1d_eq_bytes_raw",
									[]any{alSym("+"), []any{alSym("+"), []any{alSym("-"), alSym("ws"), 2}, 16}, alSym("i")},
									alSym("sublen"),
									[]any{alSym("+"), []any{alSym("-"), alSym("wsub"), 2}, 16},
									alSym("sublen"),
								},
								0,
							},
							[]any{alSym("true")},
							[]any{nil},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_string_find",
			[]any{
				[]any{alSym("hay"), alSym("val")},
				[]any{alSym("needle"), alSym("val")},
				[]any{alSym("start"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wh"), alSym("i64"), []any{alSym("val->i64"), alSym("hay")}},
					[]any{alSym("wn"), alSym("i64"), []any{alSym("val->i64"), alSym("needle")}},
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("start")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wh"), 7}, 2},
						[]any{alSym("!="), []any{alSym("and"), alSym("wn"), 7}, 2},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("hlen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wh"), 2}},
								8,
							},
						},
						[]any{
							alSym("nlen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wn"), 2}},
								8,
							},
						},
						[]any{alSym("si"), alSym("i64"), []any{alSym("sar"), alSym("ws"), 3}},
					},
					[]any{alSym("if"), []any{alSym("<"), alSym("si"), 0}, []any{alSym("set!"), alSym("si"), 0}},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("nlen"), 0},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
							},
							[]any{
								alSym("ret"),
								[]any{
									alSym("if"),
									[]any{alSym(">"), alSym("si"), alSym("hlen")},
									[]any{alSym("i64->val"), -8},
									[]any{alSym("fix-word"), []any{alSym("shl"), alSym("si"), 3}},
								},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("lim"), alSym("i64"), []any{alSym("-"), alSym("hlen"), alSym("nlen")}}},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("si"), alSym("lim")},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
									[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
								},
								[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
							},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("c0"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i8"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("-"), alSym("wn"), 2}, 16}},
											0,
										},
									},
								},
								[]any{alSym("last_idx"), alSym("i64"), []any{alSym("-"), alSym("nlen"), 1}},
								[]any{
									alSym("clast"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i8"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("-"), alSym("wn"), 2}, 16}},
											alSym("last_idx"),
										},
									},
								},
								[]any{alSym("ones"), alSym("i64"), 72340172838076673},
								[]any{alSym("highs"), alSym("i64"), -9187201950435737472},
								[]any{alSym("pat"), alSym("i64"), []any{alSym("*"), alSym("c0"), alSym("ones")}},
								[]any{alSym("swar_lim"), alSym("i64"), []any{alSym("-"), alSym("lim"), 7}},
								[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}},
								[]any{alSym("pos"), alSym("i64"), alSym("si")},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("sb"), 2},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
									[]any{
										alSym("while"),
										[]any{alSym("<="), alSym("pos"), alSym("lim")},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("hp1"),
													alSym("ptr"),
													[]any{
														alSym("i64->ptr"),
														[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hay")}, 2}, 16},
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("!="),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i8"), alSym("hp1"), alSym("pos")},
													},
													alSym("c0"),
												},
												[]any{
													alSym("progn"),
													[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
													[]any{
														alSym("if"),
														[]any{alSym("=="), []any{alSym("and"), alSym("pos"), 63}, 0},
														[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
													},
												},
												[]any{
													alSym("let"),
													[]any{[]any{alSym("k"), alSym("i64"), 1}, []any{alSym("ok"), alSym("i64"), 1}},
													[]any{
														alSym("while"),
														[]any{alSym("<"), alSym("k"), alSym("nlen")},
														[]any{
															alSym("if"),
															[]any{alSym("=="), []any{alSym("and"), alSym("k"), 63}, 0},
															[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
														},
														[]any{
															alSym("let"),
															[]any{
																[]any{
																	alSym("hp2"),
																	alSym("ptr"),
																	[]any{
																		alSym("i64->ptr"),
																		[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hay")}, 2}, 16},
																	},
																},
																[]any{
																	alSym("np2"),
																	alSym("ptr"),
																	[]any{
																		alSym("i64->ptr"),
																		[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("needle")}, 2}, 16},
																	},
																},
															},
															[]any{
																alSym("if"),
																[]any{
																	alSym("!="),
																	[]any{
																		alSym("zext"),
																		alSym("i64"),
																		[]any{alSym("load"), alSym("i8"), alSym("hp2"), []any{alSym("+"), alSym("pos"), alSym("k")}},
																	},
																	[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("np2"), alSym("k")}},
																},
																[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
															},
														},
														[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
													},
													[]any{
														alSym("if"),
														[]any{alSym("!="), alSym("ok"), 0},
														[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
													},
													[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
													[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
												},
											},
										},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("hp"),
											alSym("ptr"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("-"), alSym("wh"), 2}, 16}},
										},
										[]any{
											alSym("np"),
											alSym("ptr"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("-"), alSym("wn"), 2}, 16}},
										},
									},
									[]any{
										alSym("while"),
										[]any{alSym("<="), alSym("pos"), alSym("lim")},
										[]any{
											alSym("while"),
											[]any{alSym("<="), alSym("pos"), alSym("swar_lim")},
											[]any{
												alSym("let*"),
												[]any{
													[]any{alSym("w"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("hp"), alSym("pos")}},
													[]any{alSym("x"), alSym("i64"), []any{alSym("xor"), alSym("w"), alSym("pat")}},
													[]any{
														alSym("hz"),
														alSym("i64"),
														[]any{
															alSym("and"),
															[]any{
																alSym("and"),
																[]any{alSym("-"), alSym("x"), alSym("ones")},
																[]any{alSym("xor"), alSym("x"), -1},
															},
															alSym("highs"),
														},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("hz"), 0},
													[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 8}},
													[]any{
														alSym("progn"),
														[]any{
															alSym("set!"),
															alSym("pos"),
															[]any{alSym("+"), alSym("pos"), []any{alSym("shr"), []any{alSym("ctz"), alSym("hz")}, 3}},
														},
														[]any{alSym("break")},
													},
												},
											},
										},
										[]any{alSym("if"), []any{alSym(">"), alSym("pos"), alSym("lim")}, []any{alSym("break")}},
										[]any{
											alSym("if"),
											[]any{
												alSym("and"),
												[]any{
													alSym("=="),
													[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("hp"), alSym("pos")}},
													alSym("c0"),
												},
												[]any{
													alSym("=="),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{
															alSym("load"),
															alSym("i8"),
															alSym("hp"),
															[]any{alSym("+"), alSym("pos"), alSym("last_idx")},
														},
													},
													alSym("clast"),
												},
											},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("k"), alSym("i64"), 1}, []any{alSym("ok"), alSym("i64"), 1}},
												[]any{
													alSym("while"),
													[]any{alSym("<="), []any{alSym("+"), alSym("k"), 8}, alSym("last_idx")},
													[]any{
														alSym("if"),
														[]any{
															alSym("!="),
															[]any{alSym("load"), alSym("i64"), alSym("hp"), []any{alSym("+"), alSym("pos"), alSym("k")}},
															[]any{alSym("load"), alSym("i64"), alSym("np"), alSym("k")},
														},
														[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
													},
													[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("ok"), 0},
													[]any{
														alSym("while"),
														[]any{alSym("<"), alSym("k"), alSym("last_idx")},
														[]any{
															alSym("if"),
															[]any{
																alSym("!="),
																[]any{
																	alSym("zext"),
																	alSym("i64"),
																	[]any{alSym("load"), alSym("i8"), alSym("hp"), []any{alSym("+"), alSym("pos"), alSym("k")}},
																},
																[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("np"), alSym("k")}},
															},
															[]any{alSym("progn"), []any{alSym("set!"), alSym("ok"), 0}, []any{alSym("break")}},
														},
														[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("!="), alSym("ok"), 0},
													[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
												},
											},
										},
										[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
									},
								},
							},
							[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
						},
					},
				},
			},
		},
	}
}

// Typed Alien-S raw byte-scan leaf (`rt_w1d_find_byte_raw`, flattened slice + start + target -> i64, noguard).
// Scans from `max(0, start)` 8 bytes at a time (SWAR zero-byte test of `word xor target*0x01..01`: borrows
// only mark lanes above a match, so the lowest marked lane is the first match), then byte by byte; a target
// outside 0..255 can never match a byte, so it returns -1 at once. All reads are checked and proven in bounds.
func xaAirRtW1dFindByteRawRoutine() any {
	return xaAirRtSExpand(
		[]any{
			alSym("def"),
			alSym("rt_w1d_find_byte_raw"),
			[]any{
				[]any{alSym("bytes"), []any{alSym("slice"), alSym("u8")}},
				[]any{alSym("start"), alSym("i64")},
				[]any{alSym("target"), alSym("i64")},
			},
			alSym("->"),
			alSym("i64"),
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("n"), alSym("i64"), []any{alSym("len"), alSym("bytes")}},
					[]any{
						alSym("i"),
						alSym("i64"),
						[]any{alSym("if"), []any{alSym("<"), alSym("start"), 0}, 0, alSym("start")},
					},
				},
				[]any{alSym("if"), []any{alSym("u>"), alSym("target"), 255}, []any{alSym("return"), -1}},
				[]any{
					alSym("if"),
					[]any{alSym(">="), alSym("n"), 8},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("last"), alSym("i64"), []any{alSym("-"), alSym("n"), 8}},
							[]any{alSym("ones"), alSym("i64"), 72340172838076673},
							[]any{alSym("highs"), alSym("i64"), -9187201950435737472},
							[]any{alSym("pat"), alSym("i64"), []any{alSym("*"), alSym("target"), alSym("ones")}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<="), alSym("i"), alSym("last")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("x"),
										alSym("i64"),
										[]any{alSym("bit-xor"), []any{alSym("load-u64"), alSym("bytes"), alSym("i")}, alSym("pat")},
									},
									[]any{
										alSym("hit"),
										alSym("i64"),
										[]any{
											alSym("bit-and"),
											[]any{
												alSym("bit-and"),
												[]any{alSym("-"), alSym("x"), alSym("ones")},
												[]any{alSym("bit-xor"), alSym("x"), -1},
											},
											alSym("highs"),
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("hit"), 0},
									[]any{
										alSym("return"),
										[]any{alSym("+"), alSym("i"), []any{alSym("shr"), []any{alSym("ctz"), alSym("hit")}, 3}},
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
						},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n")},
					[]any{
						alSym("if"),
						[]any{alSym("="), []any{alSym("at"), alSym("bytes"), alSym("i")}, alSym("target")},
						[]any{alSym("return"), alSym("i")},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("return"), -1},
			},
		},
	)
}

// Returns Wave 1 Data packed typed vector routines (i64, f64, f32, i32, u8),
// FBIP in-place mutators, and chunked arithmetic/reduction/dot/axpy kernels.
func xaAirRtW1dPvecRoutines() any {
	return alCons(xaAirRtW1dFindByteRawRoutine(), []any{
		[]any{
			alSym("routine"),
			"rt_b_i64_vecp",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
									0,
								},
								248,
							},
							136,
						},
						[]any{alSym("true")},
						[]any{nil},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_i64_vec_len",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_i64v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("vp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("vp"), 0}, 248},
							136,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_i64v", alSym("w")},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("fix-word"),
							[]any{alSym("shl"), []any{alSym("load"), alSym("i64"), alSym("vp"), 8}, 3},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_i64_vec_make",
			[]any{[]any{alSym("n_v"), alSym("val")}, []any{alSym("init"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wn"), alSym("i64"), []any{alSym("val->i64"), alSym("n_v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wn"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("n"), alSym("i64"), []any{alSym("sar"), alSym("wn"), 3}}},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<"), alSym("n"), 0}, []any{alSym(">"), alSym("n"), 33554432}},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_vsz", 33554432},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("n"), 1}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("iv"), alSym("i64"), []any{alSym("call"), "rt_w1d_val_to_i64", alSym("init")}},
							[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 8}}},
							[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
							[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
							[]any{alSym("i"), alSym("i64"), 0},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("pp"),
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 136},
						},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("n")},
							[]any{alSym("storex"), alSym("i64"), alSym("pp"), alSym("i"), 8, 16, alSym("iv")},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_i64_vec_from_list",
			[]any{[]any{alSym("lst"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("cur"), alSym("val"), alSym("lst")}, []any{alSym("n"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
					},
					[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("n"), 33554432},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("set!"),
						alSym("cur"),
						[]any{
							alSym("load"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
							16,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("val->i64"), alSym("cur")}, 7},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_pair"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 8}}},
						[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
						[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
						[]any{alSym("c2"), alSym("val"), alSym("lst")},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("pp"),
						0,
						[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 136},
					},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("n")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("cp"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c2")}, 1}},
								},
								[]any{alSym("el"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 8}},
								[]any{alSym("tl"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 16}},
								[]any{alSym("ev"), alSym("i64"), []any{alSym("call"), "rt_w1d_val_to_i64", alSym("el")}},
							},
							[]any{
								alSym("storex"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("p")},
								alSym("i"),
								8,
								16,
								alSym("ev"),
							},
							[]any{alSym("set!"), alSym("c2"), alSym("tl")},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_i64_vec_ref",
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("idx"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_i64v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
								248,
							},
							136,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_i64v", alSym("w")},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("n"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 8},
							},
							[]any{
								alSym("i"),
								alSym("i64"),
								[]any{alSym("call"), "rt_w1d_idx_bounds", alSym("idx"), alSym("n")},
							},
						},
						[]any{
							alSym("tailcall"),
							"rt_w1d_i64_to_val",
							[]any{
								alSym("loadx"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
								alSym("i"),
								8,
								16,
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_i64_vec_set",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("idx"), alSym("val")},
				[]any{alSym("val_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_i64v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								0,
							},
							248,
						},
						136,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_i64v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								8,
							},
						},
						[]any{
							alSym("i"),
							alSym("i64"),
							[]any{alSym("call"), "rt_w1d_idx_bounds", alSym("idx"), alSym("n")},
						},
						[]any{alSym("nv"), alSym("i64"), []any{alSym("call"), "rt_w1d_val_to_i64", alSym("val_v")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{alSym("+"), []any{alSym("shr"), alSym("n"), 6}, 1},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 8}}},
							[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
							[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), alSym("p")},
							[]any{alSym("i64->ptr"), alSym("ov")},
							alSym("totb"),
						},
						[]any{
							alSym("storex"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("p")},
							alSym("i"),
							8,
							16,
							alSym("nv"),
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_i64_vec_set",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("idx"), alSym("val")},
				[]any{alSym("val_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{alSym("tailcall"), "rt_b_i64_vec_set", alSym("v"), alSym("idx"), alSym("val_v")},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_i64v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								0,
							},
							248,
						},
						136,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_i64v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{alSym("call"), "rt_w1d_in_nursery", []any{alSym("-"), alSym("w"), 5}},
						0,
					},
					[]any{alSym("tailcall"), "rt_b_i64_vec_set", alSym("v"), alSym("idx"), alSym("val_v")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								8,
							},
						},
						[]any{
							alSym("i"),
							alSym("i64"),
							[]any{alSym("call"), "rt_w1d_idx_bounds", alSym("idx"), alSym("n")},
						},
						[]any{alSym("nv"), alSym("i64"), []any{alSym("call"), "rt_w1d_val_to_i64", alSym("val_v")}},
					},
					[]any{
						alSym("storex"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
						alSym("i"),
						8,
						16,
						alSym("nv"),
					},
					[]any{alSym("ret"), alSym("v")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_i64_sum_lanes",
			[]any{
				[]any{alSym("p"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("out"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("c"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
					[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), alSym("n"), 2}},
					[]any{alSym("sh"), alSym("i64"), 0},
					[]any{alSym("sl"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("k"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("x0"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("c"), 0}},
							[]any{alSym("x1"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("c"), 8}},
							[]any{alSym("x2"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("c"), 16}},
							[]any{alSym("x3"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("c"), 24}},
						},
						[]any{
							alSym("set!"),
							alSym("sh"),
							[]any{
								alSym("+"),
								alSym("sh"),
								[]any{
									alSym("+"),
									[]any{alSym("+"), []any{alSym("sar"), alSym("x0"), 32}, []any{alSym("sar"), alSym("x1"), 32}},
									[]any{alSym("+"), []any{alSym("sar"), alSym("x2"), 32}, []any{alSym("sar"), alSym("x3"), 32}},
								},
							},
						},
						[]any{
							alSym("set!"),
							alSym("sl"),
							[]any{
								alSym("+"),
								alSym("sl"),
								[]any{
									alSym("+"),
									[]any{
										alSym("+"),
										[]any{alSym("and"), alSym("x0"), 4294967295},
										[]any{alSym("and"), alSym("x1"), 4294967295},
									},
									[]any{
										alSym("+"),
										[]any{alSym("and"), alSym("x2"), 4294967295},
										[]any{alSym("and"), alSym("x3"), 4294967295},
									},
								},
							},
						},
					},
					[]any{alSym("set!"), alSym("c"), []any{alSym("ptr+"), alSym("c"), 32}},
					[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
				},
				[]any{alSym("set!"), alSym("k"), []any{alSym("and"), alSym("n"), 3}},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("k"), 0},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("x"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("c"), 0}}},
						[]any{
							alSym("set!"),
							alSym("sh"),
							[]any{alSym("+"), alSym("sh"), []any{alSym("sar"), alSym("x"), 32}},
						},
						[]any{
							alSym("set!"),
							alSym("sl"),
							[]any{alSym("+"), alSym("sl"), []any{alSym("and"), alSym("x"), 4294967295}},
						},
					},
					[]any{alSym("set!"), alSym("c"), []any{alSym("ptr+"), alSym("c"), 8}},
					[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("out")}, 0, alSym("sh")},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("out")}, 8, alSym("sl")},
				[]any{alSym("ret")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_i64_vec_sum",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_i64v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
								248,
							},
							136,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_i64v", alSym("w")},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("n"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 8},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("n"), 1}},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("hs"), alSym("ptr"), []any{alSym("alloca"), 16}}},
							[]any{
								alSym("call-void"),
								"rt_w1d_i64_sum_lanes",
								[]any{alSym("+"), []any{alSym("val->i64"), alSym("v")}, 11},
								alSym("n"),
								[]any{alSym("ptr->i64"), alSym("hs")},
							},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("sh"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("hs"), 0}},
									[]any{alSym("sl"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("hs"), 8}},
									[]any{
										alSym("lo"),
										alSym("i64"),
										[]any{alSym("+"), []any{alSym("shl"), alSym("sh"), 32}, alSym("sl")},
									},
									[]any{
										alSym("hi"),
										alSym("i64"),
										[]any{
											alSym("+"),
											[]any{alSym("sar"), alSym("sh"), 32},
											[]any{alSym("if"), []any{alSym("u<"), alSym("lo"), alSym("sl")}, 1, 0},
										},
									},
								},
								[]any{alSym("tailcall"), "rt_w1d_i128_to_val", alSym("lo"), alSym("hi")},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f64_vecp",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
									0,
								},
								248,
							},
							56,
						},
						[]any{alSym("true")},
						[]any{nil},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f64_vec_len",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f64v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("vp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("vp"), 0}, 248},
							56,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_f64v", alSym("w")},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("fix-word"),
							[]any{alSym("shl"), []any{alSym("load"), alSym("i64"), alSym("vp"), 8}, 3},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f64_vec_from_list",
			[]any{[]any{alSym("lst"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("cur"), alSym("val"), alSym("lst")}, []any{alSym("n"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
					},
					[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("n"), 33554432},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("set!"),
						alSym("cur"),
						[]any{
							alSym("load"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
							16,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("val->i64"), alSym("cur")}, 7},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_pair"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 8}}},
						[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
						[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
						[]any{alSym("c2"), alSym("val"), alSym("lst")},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("pp"),
						0,
						[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 56},
					},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("n")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("cp"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c2")}, 1}},
								},
								[]any{alSym("el"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 8}},
								[]any{alSym("tl"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 16}},
								[]any{alSym("fv"), alSym("f64"), []any{alSym("call"), "rt_w1d_val_to_f64", alSym("el")}},
							},
							[]any{
								alSym("storex"),
								alSym("f64"),
								[]any{alSym("i64->ptr"), alSym("p")},
								alSym("i"),
								8,
								16,
								alSym("fv"),
							},
							[]any{alSym("set!"), alSym("c2"), alSym("tl")},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f64_vec_ref",
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("idx"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f64v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
								248,
							},
							56,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_f64v", alSym("w")},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("n"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 8},
							},
							[]any{
								alSym("i"),
								alSym("i64"),
								[]any{alSym("call"), "rt_w1d_idx_bounds", alSym("idx"), alSym("n")},
							},
							[]any{
								alSym("fv"),
								alSym("f64"),
								[]any{
									alSym("loadx"),
									alSym("f64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
									alSym("i"),
									8,
									16,
								},
							},
						},
						[]any{alSym("tailcall"), "rt_f64_box", alSym("fv")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f64_vec_set",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("idx"), alSym("val")},
				[]any{alSym("val_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f64v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								0,
							},
							248,
						},
						56,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f64v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								8,
							},
						},
						[]any{
							alSym("i"),
							alSym("i64"),
							[]any{alSym("call"), "rt_w1d_idx_bounds", alSym("idx"), alSym("n")},
						},
						[]any{alSym("fv"), alSym("f64"), []any{alSym("call"), "rt_w1d_val_to_f64", alSym("val_v")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{alSym("+"), []any{alSym("shr"), alSym("n"), 6}, 1},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 8}}},
							[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
							[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), alSym("p")},
							[]any{alSym("i64->ptr"), alSym("ov")},
							alSym("totb"),
						},
						[]any{
							alSym("storex"),
							alSym("f64"),
							[]any{alSym("i64->ptr"), alSym("p")},
							alSym("i"),
							8,
							16,
							alSym("fv"),
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_f64_vec_set",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("idx"), alSym("val")},
				[]any{alSym("val_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{alSym("tailcall"), "rt_b_f64_vec_set", alSym("v"), alSym("idx"), alSym("val_v")},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f64v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								0,
							},
							248,
						},
						56,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f64v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{alSym("call"), "rt_w1d_in_nursery", []any{alSym("-"), alSym("w"), 5}},
						0,
					},
					[]any{alSym("tailcall"), "rt_b_f64_vec_set", alSym("v"), alSym("idx"), alSym("val_v")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								8,
							},
						},
						[]any{
							alSym("i"),
							alSym("i64"),
							[]any{alSym("call"), "rt_w1d_idx_bounds", alSym("idx"), alSym("n")},
						},
						[]any{alSym("fv"), alSym("f64"), []any{alSym("call"), "rt_w1d_val_to_f64", alSym("val_v")}},
					},
					[]any{
						alSym("storex"),
						alSym("f64"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
						alSym("i"),
						8,
						16,
						alSym("fv"),
					},
					[]any{alSym("ret"), alSym("v")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f64_sum_chunk",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("start"), alSym("i64")},
				[]any{alSym("m"), alSym("i64")},
				[]any{alSym("has_avx"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("f64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("cur"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{
										alSym("+"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}, 16},
										[]any{alSym("shl"), alSym("start"), 3},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("=="), alSym("has_avx"), 0}, []any{alSym("<"), alSym("m"), 4}},
							[]any{alSym("tailcall"), "rt_w1x_f64_sum_sse", alSym("cur"), alSym("m")},
						},
						[]any{alSym("tailcall"), "rt_w1x_f64_sum_avx", alSym("cur"), alSym("m")},
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("cur"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{
										alSym("+"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}, 16},
										[]any{alSym("shl"), alSym("start"), 3},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("=="), alSym("has_avx"), 0}, []any{alSym("<"), alSym("m"), 4}},
							[]any{alSym("tailcall"), "rt_w1x_f64_sum_sse", alSym("cur"), alSym("m")},
						},
						[]any{alSym("tailcall"), "rt_w1x_f64_sum_avx", alSym("cur"), alSym("m")},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("cur"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{
										alSym("+"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}, 16},
										[]any{alSym("shl"), alSym("start"), 3},
									},
								},
							},
							[]any{alSym("k"), alSym("i64"), 0},
							[]any{alSym("res"), alSym("f64"), []any{alSym("f"), 0.0}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("and"), []any{alSym("!="), alSym("has_avx"), 0}, []any{alSym(">="), alSym("m"), 4}},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("y00"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y01"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y02"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y03"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y10"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y11"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y12"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y13"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y20"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y21"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y22"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y23"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y30"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y31"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y32"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y33"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("lim16"), alSym("i64"), []any{alSym("and"), alSym("m"), -16}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("k"), alSym("lim16")},
									[]any{
										alSym("set!"),
										alSym("y00"),
										[]any{alSym("fadd"), alSym("y00"), []any{alSym("load"), alSym("f64"), alSym("cur"), 0}},
									},
									[]any{
										alSym("set!"),
										alSym("y01"),
										[]any{alSym("fadd"), alSym("y01"), []any{alSym("load"), alSym("f64"), alSym("cur"), 8}},
									},
									[]any{
										alSym("set!"),
										alSym("y02"),
										[]any{alSym("fadd"), alSym("y02"), []any{alSym("load"), alSym("f64"), alSym("cur"), 16}},
									},
									[]any{
										alSym("set!"),
										alSym("y03"),
										[]any{alSym("fadd"), alSym("y03"), []any{alSym("load"), alSym("f64"), alSym("cur"), 24}},
									},
									[]any{
										alSym("set!"),
										alSym("y10"),
										[]any{alSym("fadd"), alSym("y10"), []any{alSym("load"), alSym("f64"), alSym("cur"), 32}},
									},
									[]any{
										alSym("set!"),
										alSym("y11"),
										[]any{alSym("fadd"), alSym("y11"), []any{alSym("load"), alSym("f64"), alSym("cur"), 40}},
									},
									[]any{
										alSym("set!"),
										alSym("y12"),
										[]any{alSym("fadd"), alSym("y12"), []any{alSym("load"), alSym("f64"), alSym("cur"), 48}},
									},
									[]any{
										alSym("set!"),
										alSym("y13"),
										[]any{alSym("fadd"), alSym("y13"), []any{alSym("load"), alSym("f64"), alSym("cur"), 56}},
									},
									[]any{
										alSym("set!"),
										alSym("y20"),
										[]any{alSym("fadd"), alSym("y20"), []any{alSym("load"), alSym("f64"), alSym("cur"), 64}},
									},
									[]any{
										alSym("set!"),
										alSym("y21"),
										[]any{alSym("fadd"), alSym("y21"), []any{alSym("load"), alSym("f64"), alSym("cur"), 72}},
									},
									[]any{
										alSym("set!"),
										alSym("y22"),
										[]any{alSym("fadd"), alSym("y22"), []any{alSym("load"), alSym("f64"), alSym("cur"), 80}},
									},
									[]any{
										alSym("set!"),
										alSym("y23"),
										[]any{alSym("fadd"), alSym("y23"), []any{alSym("load"), alSym("f64"), alSym("cur"), 88}},
									},
									[]any{
										alSym("set!"),
										alSym("y30"),
										[]any{alSym("fadd"), alSym("y30"), []any{alSym("load"), alSym("f64"), alSym("cur"), 96}},
									},
									[]any{
										alSym("set!"),
										alSym("y31"),
										[]any{alSym("fadd"), alSym("y31"), []any{alSym("load"), alSym("f64"), alSym("cur"), 104}},
									},
									[]any{
										alSym("set!"),
										alSym("y32"),
										[]any{alSym("fadd"), alSym("y32"), []any{alSym("load"), alSym("f64"), alSym("cur"), 112}},
									},
									[]any{
										alSym("set!"),
										alSym("y33"),
										[]any{alSym("fadd"), alSym("y33"), []any{alSym("load"), alSym("f64"), alSym("cur"), 120}},
									},
									[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 128}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 16}},
								},
								[]any{alSym("set!"), alSym("y00"), []any{alSym("fadd"), alSym("y00"), alSym("y10")}},
								[]any{alSym("set!"), alSym("y01"), []any{alSym("fadd"), alSym("y01"), alSym("y11")}},
								[]any{alSym("set!"), alSym("y02"), []any{alSym("fadd"), alSym("y02"), alSym("y12")}},
								[]any{alSym("set!"), alSym("y03"), []any{alSym("fadd"), alSym("y03"), alSym("y13")}},
								[]any{alSym("set!"), alSym("y20"), []any{alSym("fadd"), alSym("y20"), alSym("y30")}},
								[]any{alSym("set!"), alSym("y21"), []any{alSym("fadd"), alSym("y21"), alSym("y31")}},
								[]any{alSym("set!"), alSym("y22"), []any{alSym("fadd"), alSym("y22"), alSym("y32")}},
								[]any{alSym("set!"), alSym("y23"), []any{alSym("fadd"), alSym("y23"), alSym("y33")}},
								[]any{alSym("set!"), alSym("y00"), []any{alSym("fadd"), alSym("y00"), alSym("y20")}},
								[]any{alSym("set!"), alSym("y01"), []any{alSym("fadd"), alSym("y01"), alSym("y21")}},
								[]any{alSym("set!"), alSym("y02"), []any{alSym("fadd"), alSym("y02"), alSym("y22")}},
								[]any{alSym("set!"), alSym("y03"), []any{alSym("fadd"), alSym("y03"), alSym("y23")}},
								[]any{
									alSym("while"),
									[]any{alSym("<="), []any{alSym("+"), alSym("k"), 4}, alSym("m")},
									[]any{
										alSym("set!"),
										alSym("y00"),
										[]any{alSym("fadd"), alSym("y00"), []any{alSym("load"), alSym("f64"), alSym("cur"), 0}},
									},
									[]any{
										alSym("set!"),
										alSym("y01"),
										[]any{alSym("fadd"), alSym("y01"), []any{alSym("load"), alSym("f64"), alSym("cur"), 8}},
									},
									[]any{
										alSym("set!"),
										alSym("y02"),
										[]any{alSym("fadd"), alSym("y02"), []any{alSym("load"), alSym("f64"), alSym("cur"), 16}},
									},
									[]any{
										alSym("set!"),
										alSym("y03"),
										[]any{alSym("fadd"), alSym("y03"), []any{alSym("load"), alSym("f64"), alSym("cur"), 24}},
									},
									[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 32}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 4}},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("x0"), alSym("f64"), []any{alSym("fadd"), alSym("y00"), alSym("y02")}},
										[]any{alSym("x1"), alSym("f64"), []any{alSym("fadd"), alSym("y01"), alSym("y03")}},
									},
									[]any{
										alSym("while"),
										[]any{alSym("<="), []any{alSym("+"), alSym("k"), 2}, alSym("m")},
										[]any{
											alSym("set!"),
											alSym("x0"),
											[]any{alSym("fadd"), alSym("x0"), []any{alSym("load"), alSym("f64"), alSym("cur"), 0}},
										},
										[]any{
											alSym("set!"),
											alSym("x1"),
											[]any{alSym("fadd"), alSym("x1"), []any{alSym("load"), alSym("f64"), alSym("cur"), 8}},
										},
										[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 16}},
										[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 2}},
									},
									[]any{alSym("set!"), alSym("res"), []any{alSym("fadd"), alSym("x0"), alSym("x1")}},
									[]any{
										alSym("if"),
										[]any{alSym("<"), alSym("k"), alSym("m")},
										[]any{
											alSym("set!"),
											alSym("res"),
											[]any{alSym("fadd"), alSym("res"), []any{alSym("load"), alSym("f64"), alSym("cur"), 0}},
										},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("x00"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("x01"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("x10"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("x11"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("x20"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("x21"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("x30"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("x31"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("lim8"), alSym("i64"), []any{alSym("and"), alSym("m"), -8}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("k"), alSym("lim8")},
									[]any{
										alSym("set!"),
										alSym("x00"),
										[]any{alSym("fadd"), alSym("x00"), []any{alSym("load"), alSym("f64"), alSym("cur"), 0}},
									},
									[]any{
										alSym("set!"),
										alSym("x01"),
										[]any{alSym("fadd"), alSym("x01"), []any{alSym("load"), alSym("f64"), alSym("cur"), 8}},
									},
									[]any{
										alSym("set!"),
										alSym("x10"),
										[]any{alSym("fadd"), alSym("x10"), []any{alSym("load"), alSym("f64"), alSym("cur"), 16}},
									},
									[]any{
										alSym("set!"),
										alSym("x11"),
										[]any{alSym("fadd"), alSym("x11"), []any{alSym("load"), alSym("f64"), alSym("cur"), 24}},
									},
									[]any{
										alSym("set!"),
										alSym("x20"),
										[]any{alSym("fadd"), alSym("x20"), []any{alSym("load"), alSym("f64"), alSym("cur"), 32}},
									},
									[]any{
										alSym("set!"),
										alSym("x21"),
										[]any{alSym("fadd"), alSym("x21"), []any{alSym("load"), alSym("f64"), alSym("cur"), 40}},
									},
									[]any{
										alSym("set!"),
										alSym("x30"),
										[]any{alSym("fadd"), alSym("x30"), []any{alSym("load"), alSym("f64"), alSym("cur"), 48}},
									},
									[]any{
										alSym("set!"),
										alSym("x31"),
										[]any{alSym("fadd"), alSym("x31"), []any{alSym("load"), alSym("f64"), alSym("cur"), 56}},
									},
									[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 64}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
								},
								[]any{alSym("set!"), alSym("x00"), []any{alSym("fadd"), alSym("x00"), alSym("x10")}},
								[]any{alSym("set!"), alSym("x01"), []any{alSym("fadd"), alSym("x01"), alSym("x11")}},
								[]any{alSym("set!"), alSym("x20"), []any{alSym("fadd"), alSym("x20"), alSym("x30")}},
								[]any{alSym("set!"), alSym("x21"), []any{alSym("fadd"), alSym("x21"), alSym("x31")}},
								[]any{alSym("set!"), alSym("x00"), []any{alSym("fadd"), alSym("x00"), alSym("x20")}},
								[]any{alSym("set!"), alSym("x01"), []any{alSym("fadd"), alSym("x01"), alSym("x21")}},
								[]any{
									alSym("while"),
									[]any{alSym("<="), []any{alSym("+"), alSym("k"), 2}, alSym("m")},
									[]any{
										alSym("set!"),
										alSym("x00"),
										[]any{alSym("fadd"), alSym("x00"), []any{alSym("load"), alSym("f64"), alSym("cur"), 0}},
									},
									[]any{
										alSym("set!"),
										alSym("x01"),
										[]any{alSym("fadd"), alSym("x01"), []any{alSym("load"), alSym("f64"), alSym("cur"), 8}},
									},
									[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 16}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 2}},
								},
								[]any{alSym("set!"), alSym("res"), []any{alSym("fadd"), alSym("x00"), alSym("x01")}},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("k"), alSym("m")},
									[]any{
										alSym("set!"),
										alSym("res"),
										[]any{alSym("fadd"), alSym("res"), []any{alSym("load"), alSym("f64"), alSym("cur"), 0}},
									},
								},
							},
						},
						[]any{alSym("ret"), alSym("res")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f64_dot_chunk",
			[]any{
				[]any{alSym("a"), alSym("val")},
				[]any{alSym("b"), alSym("val")},
				[]any{alSym("start"), alSym("i64")},
				[]any{alSym("m"), alSym("i64")},
				[]any{alSym("has_avx"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("f64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ca"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{
										alSym("+"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 5}, 16},
										[]any{alSym("shl"), alSym("start"), 3},
									},
								},
							},
							[]any{
								alSym("cb"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{
										alSym("+"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 5}, 16},
										[]any{alSym("shl"), alSym("start"), 3},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("=="), alSym("has_avx"), 0}, []any{alSym("<"), alSym("m"), 4}},
							[]any{alSym("tailcall"), "rt_w1x_f64_dot_sse", alSym("ca"), alSym("cb"), alSym("m")},
						},
						[]any{alSym("tailcall"), "rt_w1x_f64_dot_avx", alSym("ca"), alSym("cb"), alSym("m")},
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ca"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{
										alSym("+"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 5}, 16},
										[]any{alSym("shl"), alSym("start"), 3},
									},
								},
							},
							[]any{
								alSym("cb"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{
										alSym("+"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 5}, 16},
										[]any{alSym("shl"), alSym("start"), 3},
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("=="), alSym("has_avx"), 0}, []any{alSym("<"), alSym("m"), 4}},
							[]any{alSym("tailcall"), "rt_w1x_f64_dot_sse", alSym("ca"), alSym("cb"), alSym("m")},
						},
						[]any{alSym("tailcall"), "rt_w1x_f64_dot_avx", alSym("ca"), alSym("cb"), alSym("m")},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ca"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{
										alSym("+"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 5}, 16},
										[]any{alSym("shl"), alSym("start"), 3},
									},
								},
							},
							[]any{
								alSym("cb"),
								alSym("ptr"),
								[]any{
									alSym("i64->ptr"),
									[]any{
										alSym("+"),
										[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 5}, 16},
										[]any{alSym("shl"), alSym("start"), 3},
									},
								},
							},
							[]any{alSym("k"), alSym("i64"), 0},
							[]any{alSym("res"), alSym("f64"), []any{alSym("f"), 0.0}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("and"), []any{alSym("!="), alSym("has_avx"), 0}, []any{alSym(">="), alSym("m"), 4}},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("y00"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y01"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y02"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y03"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y10"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y11"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y12"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y13"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y20"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y21"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y22"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y23"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y30"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y31"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y32"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("y33"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("lim16"), alSym("i64"), []any{alSym("and"), alSym("m"), -16}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("k"), alSym("lim16")},
									[]any{
										alSym("set!"),
										alSym("y00"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 0},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 0},
											alSym("y00"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y01"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 8},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 8},
											alSym("y01"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y02"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 16},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 16},
											alSym("y02"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y03"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 24},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 24},
											alSym("y03"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y10"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 32},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 32},
											alSym("y10"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y11"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 40},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 40},
											alSym("y11"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y12"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 48},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 48},
											alSym("y12"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y13"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 56},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 56},
											alSym("y13"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y20"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 64},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 64},
											alSym("y20"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y21"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 72},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 72},
											alSym("y21"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y22"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 80},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 80},
											alSym("y22"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y23"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 88},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 88},
											alSym("y23"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y30"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 96},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 96},
											alSym("y30"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y31"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 104},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 104},
											alSym("y31"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y32"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 112},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 112},
											alSym("y32"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y33"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 120},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 120},
											alSym("y33"),
										},
									},
									[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 128}},
									[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 128}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 16}},
								},
								[]any{alSym("set!"), alSym("y00"), []any{alSym("fadd"), alSym("y00"), alSym("y10")}},
								[]any{alSym("set!"), alSym("y01"), []any{alSym("fadd"), alSym("y01"), alSym("y11")}},
								[]any{alSym("set!"), alSym("y02"), []any{alSym("fadd"), alSym("y02"), alSym("y12")}},
								[]any{alSym("set!"), alSym("y03"), []any{alSym("fadd"), alSym("y03"), alSym("y13")}},
								[]any{alSym("set!"), alSym("y20"), []any{alSym("fadd"), alSym("y20"), alSym("y30")}},
								[]any{alSym("set!"), alSym("y21"), []any{alSym("fadd"), alSym("y21"), alSym("y31")}},
								[]any{alSym("set!"), alSym("y22"), []any{alSym("fadd"), alSym("y22"), alSym("y32")}},
								[]any{alSym("set!"), alSym("y23"), []any{alSym("fadd"), alSym("y23"), alSym("y33")}},
								[]any{alSym("set!"), alSym("y00"), []any{alSym("fadd"), alSym("y00"), alSym("y20")}},
								[]any{alSym("set!"), alSym("y01"), []any{alSym("fadd"), alSym("y01"), alSym("y21")}},
								[]any{alSym("set!"), alSym("y02"), []any{alSym("fadd"), alSym("y02"), alSym("y22")}},
								[]any{alSym("set!"), alSym("y03"), []any{alSym("fadd"), alSym("y03"), alSym("y23")}},
								[]any{
									alSym("while"),
									[]any{alSym("<="), []any{alSym("+"), alSym("k"), 4}, alSym("m")},
									[]any{
										alSym("set!"),
										alSym("y00"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 0},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 0},
											alSym("y00"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y01"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 8},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 8},
											alSym("y01"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y02"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 16},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 16},
											alSym("y02"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y03"),
										[]any{
											alSym("fma"),
											[]any{alSym("load"), alSym("f64"), alSym("ca"), 24},
											[]any{alSym("load"), alSym("f64"), alSym("cb"), 24},
											alSym("y03"),
										},
									},
									[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 32}},
									[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 32}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 4}},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{alSym("x0"), alSym("f64"), []any{alSym("fadd"), alSym("y00"), alSym("y02")}},
										[]any{alSym("x1"), alSym("f64"), []any{alSym("fadd"), alSym("y01"), alSym("y03")}},
									},
									[]any{
										alSym("while"),
										[]any{alSym("<="), []any{alSym("+"), alSym("k"), 2}, alSym("m")},
										[]any{
											alSym("set!"),
											alSym("x0"),
											[]any{
												alSym("fadd"),
												alSym("x0"),
												[]any{
													alSym("fmul"),
													[]any{alSym("load"), alSym("f64"), alSym("ca"), 0},
													[]any{alSym("load"), alSym("f64"), alSym("cb"), 0},
												},
											},
										},
										[]any{
											alSym("set!"),
											alSym("x1"),
											[]any{
												alSym("fadd"),
												alSym("x1"),
												[]any{
													alSym("fmul"),
													[]any{alSym("load"), alSym("f64"), alSym("ca"), 8},
													[]any{alSym("load"), alSym("f64"), alSym("cb"), 8},
												},
											},
										},
										[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 16}},
										[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 16}},
										[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 2}},
									},
									[]any{alSym("set!"), alSym("res"), []any{alSym("fadd"), alSym("x0"), alSym("x1")}},
									[]any{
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
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("x00"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("x01"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("x10"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("x11"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("x20"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("x21"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("x30"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("x31"), alSym("f64"), []any{alSym("f"), 0.0}},
									[]any{alSym("lim8"), alSym("i64"), []any{alSym("and"), alSym("m"), -8}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("k"), alSym("lim8")},
									[]any{
										alSym("set!"),
										alSym("x00"),
										[]any{
											alSym("fadd"),
											alSym("x00"),
											[]any{
												alSym("fmul"),
												[]any{alSym("load"), alSym("f64"), alSym("ca"), 0},
												[]any{alSym("load"), alSym("f64"), alSym("cb"), 0},
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("x01"),
										[]any{
											alSym("fadd"),
											alSym("x01"),
											[]any{
												alSym("fmul"),
												[]any{alSym("load"), alSym("f64"), alSym("ca"), 8},
												[]any{alSym("load"), alSym("f64"), alSym("cb"), 8},
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("x10"),
										[]any{
											alSym("fadd"),
											alSym("x10"),
											[]any{
												alSym("fmul"),
												[]any{alSym("load"), alSym("f64"), alSym("ca"), 16},
												[]any{alSym("load"), alSym("f64"), alSym("cb"), 16},
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("x11"),
										[]any{
											alSym("fadd"),
											alSym("x11"),
											[]any{
												alSym("fmul"),
												[]any{alSym("load"), alSym("f64"), alSym("ca"), 24},
												[]any{alSym("load"), alSym("f64"), alSym("cb"), 24},
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("x20"),
										[]any{
											alSym("fadd"),
											alSym("x20"),
											[]any{
												alSym("fmul"),
												[]any{alSym("load"), alSym("f64"), alSym("ca"), 32},
												[]any{alSym("load"), alSym("f64"), alSym("cb"), 32},
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("x21"),
										[]any{
											alSym("fadd"),
											alSym("x21"),
											[]any{
												alSym("fmul"),
												[]any{alSym("load"), alSym("f64"), alSym("ca"), 40},
												[]any{alSym("load"), alSym("f64"), alSym("cb"), 40},
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("x30"),
										[]any{
											alSym("fadd"),
											alSym("x30"),
											[]any{
												alSym("fmul"),
												[]any{alSym("load"), alSym("f64"), alSym("ca"), 48},
												[]any{alSym("load"), alSym("f64"), alSym("cb"), 48},
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("x31"),
										[]any{
											alSym("fadd"),
											alSym("x31"),
											[]any{
												alSym("fmul"),
												[]any{alSym("load"), alSym("f64"), alSym("ca"), 56},
												[]any{alSym("load"), alSym("f64"), alSym("cb"), 56},
											},
										},
									},
									[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 64}},
									[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 64}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
								},
								[]any{alSym("set!"), alSym("x00"), []any{alSym("fadd"), alSym("x00"), alSym("x10")}},
								[]any{alSym("set!"), alSym("x01"), []any{alSym("fadd"), alSym("x01"), alSym("x11")}},
								[]any{alSym("set!"), alSym("x20"), []any{alSym("fadd"), alSym("x20"), alSym("x30")}},
								[]any{alSym("set!"), alSym("x21"), []any{alSym("fadd"), alSym("x21"), alSym("x31")}},
								[]any{alSym("set!"), alSym("x00"), []any{alSym("fadd"), alSym("x00"), alSym("x20")}},
								[]any{alSym("set!"), alSym("x01"), []any{alSym("fadd"), alSym("x01"), alSym("x21")}},
								[]any{
									alSym("while"),
									[]any{alSym("<="), []any{alSym("+"), alSym("k"), 2}, alSym("m")},
									[]any{
										alSym("set!"),
										alSym("x00"),
										[]any{
											alSym("fadd"),
											alSym("x00"),
											[]any{
												alSym("fmul"),
												[]any{alSym("load"), alSym("f64"), alSym("ca"), 0},
												[]any{alSym("load"), alSym("f64"), alSym("cb"), 0},
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("x01"),
										[]any{
											alSym("fadd"),
											alSym("x01"),
											[]any{
												alSym("fmul"),
												[]any{alSym("load"), alSym("f64"), alSym("ca"), 8},
												[]any{alSym("load"), alSym("f64"), alSym("cb"), 8},
											},
										},
									},
									[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 16}},
									[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 16}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 2}},
								},
								[]any{alSym("set!"), alSym("res"), []any{alSym("fadd"), alSym("x00"), alSym("x01")}},
								[]any{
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
								},
							},
						},
						[]any{alSym("ret"), alSym("res")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f64_vec_sum",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f64v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
								248,
							},
							56,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_f64v", alSym("w")},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("n"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 8},
							},
							[]any{alSym("acc"), alSym("f64"), []any{alSym("f"), 0.0}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("n"), 1}},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("has_avx"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">="), alSym("n"), 16384},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("ch"), alSym("i64"), []any{alSym("and"), []any{alSym("shr"), alSym("n"), 2}, -8}},
										[]any{
											alSym("c0"),
											alSym("f64"),
											[]any{alSym("call"), "rt_w1d_f64_sum_chunk", alSym("v"), 0, alSym("ch"), alSym("has_avx")},
										},
										[]any{
											alSym("c1"),
											alSym("f64"),
											[]any{
												alSym("call"),
												"rt_w1d_f64_sum_chunk",
												alSym("v"),
												alSym("ch"),
												alSym("ch"),
												alSym("has_avx"),
											},
										},
										[]any{
											alSym("c2"),
											alSym("f64"),
											[]any{
												alSym("call"),
												"rt_w1d_f64_sum_chunk",
												alSym("v"),
												[]any{alSym("*"), alSym("ch"), 2},
												alSym("ch"),
												alSym("has_avx"),
											},
										},
										[]any{alSym("s3"), alSym("i64"), []any{alSym("*"), alSym("ch"), 3}},
										[]any{
											alSym("c3"),
											alSym("f64"),
											[]any{
												alSym("call"),
												"rt_w1d_f64_sum_chunk",
												alSym("v"),
												alSym("s3"),
												[]any{alSym("-"), alSym("n"), alSym("s3")},
												alSym("has_avx"),
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{
											alSym("fadd"),
											[]any{alSym("fadd"), alSym("c0"), alSym("c1")},
											[]any{alSym("fadd"), alSym("c2"), alSym("c3")},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("acc"),
									[]any{alSym("call"), "rt_w1d_f64_sum_chunk", alSym("v"), 0, alSym("n"), alSym("has_avx")},
								},
							},
						},
						[]any{alSym("tailcall"), "rt_f64_box", alSym("acc")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f64_add_lanes",
			[]any{
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("pa"), alSym("i64")},
				[]any{alSym("pb"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
								0,
							},
							0,
						},
						[]any{
							alSym("tailcall"),
							"rt_w1x_f64_add_sse",
							alSym("dp"),
							alSym("pa"),
							alSym("pb"),
							alSym("n"),
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1x_f64_add_avx",
						alSym("dp"),
						alSym("pa"),
						alSym("pb"),
						alSym("n"),
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("tailcall"),
						"rt_w1x_f64_add_sse",
						alSym("dp"),
						alSym("pa"),
						alSym("pb"),
						alSym("n"),
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("d"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dp")}},
							[]any{alSym("x"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pa")}},
							[]any{alSym("y"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pb")}},
							[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), alSym("n"), 2}},
						},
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
									[]any{alSym("load"), alSym("f64"), alSym("x"), 0},
									[]any{alSym("load"), alSym("f64"), alSym("y"), 0},
								},
							},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								8,
								[]any{
									alSym("fadd"),
									[]any{alSym("load"), alSym("f64"), alSym("x"), 8},
									[]any{alSym("load"), alSym("f64"), alSym("y"), 8},
								},
							},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								16,
								[]any{
									alSym("fadd"),
									[]any{alSym("load"), alSym("f64"), alSym("x"), 16},
									[]any{alSym("load"), alSym("f64"), alSym("y"), 16},
								},
							},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								24,
								[]any{
									alSym("fadd"),
									[]any{alSym("load"), alSym("f64"), alSym("x"), 24},
									[]any{alSym("load"), alSym("f64"), alSym("y"), 24},
								},
							},
							[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), 32}},
							[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), 32}},
							[]any{alSym("set!"), alSym("y"), []any{alSym("ptr+"), alSym("y"), 32}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("and"), alSym("n"), 3}},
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
									[]any{alSym("load"), alSym("f64"), alSym("x"), 0},
									[]any{alSym("load"), alSym("f64"), alSym("y"), 0},
								},
							},
							[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), 8}},
							[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), 8}},
							[]any{alSym("set!"), alSym("y"), []any{alSym("ptr+"), alSym("y"), 8}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{alSym("ret")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f64_vec_add",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wa"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
									0,
								},
								248,
							},
							56,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f64v", alSym("wa")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
									0,
								},
								248,
							},
							56,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f64v", alSym("wb")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("na"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
								8,
							},
						},
						[]any{
							alSym("nb"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("na"), alSym("nb")},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("na"), 1}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("*"), alSym("na"), 8}}},
							[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
							[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("pp"),
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 56},
						},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("na")},
						[]any{
							alSym("call-void"),
							"rt_w1d_f64_add_lanes",
							[]any{alSym("+"), alSym("p"), 16},
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("a")}, 11},
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("b")}, 11},
							alSym("na"),
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f64_mul_lanes",
			[]any{
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("pa"), alSym("i64")},
				[]any{alSym("pb"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
								0,
							},
							0,
						},
						[]any{
							alSym("tailcall"),
							"rt_w1x_f64_mul_sse",
							alSym("dp"),
							alSym("pa"),
							alSym("pb"),
							alSym("n"),
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1x_f64_mul_avx",
						alSym("dp"),
						alSym("pa"),
						alSym("pb"),
						alSym("n"),
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("tailcall"),
						"rt_w1x_f64_mul_sse",
						alSym("dp"),
						alSym("pa"),
						alSym("pb"),
						alSym("n"),
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("d"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dp")}},
							[]any{alSym("x"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pa")}},
							[]any{alSym("y"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pb")}},
							[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), alSym("n"), 2}},
						},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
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
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								8,
								[]any{
									alSym("fmul"),
									[]any{alSym("load"), alSym("f64"), alSym("x"), 8},
									[]any{alSym("load"), alSym("f64"), alSym("y"), 8},
								},
							},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								16,
								[]any{
									alSym("fmul"),
									[]any{alSym("load"), alSym("f64"), alSym("x"), 16},
									[]any{alSym("load"), alSym("f64"), alSym("y"), 16},
								},
							},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								24,
								[]any{
									alSym("fmul"),
									[]any{alSym("load"), alSym("f64"), alSym("x"), 24},
									[]any{alSym("load"), alSym("f64"), alSym("y"), 24},
								},
							},
							[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), 32}},
							[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), 32}},
							[]any{alSym("set!"), alSym("y"), []any{alSym("ptr+"), alSym("y"), 32}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("and"), alSym("n"), 3}},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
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
							[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), 8}},
							[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), 8}},
							[]any{alSym("set!"), alSym("y"), []any{alSym("ptr+"), alSym("y"), 8}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{alSym("ret")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f64_vec_mul",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wa"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
									0,
								},
								248,
							},
							56,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f64v", alSym("wa")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
									0,
								},
								248,
							},
							56,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f64v", alSym("wb")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("na"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
								8,
							},
						},
						[]any{
							alSym("nb"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("na"), alSym("nb")},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("na"), 1}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("*"), alSym("na"), 8}}},
							[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
							[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("pp"),
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 56},
						},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("na")},
						[]any{
							alSym("call-void"),
							"rt_w1d_f64_mul_lanes",
							[]any{alSym("+"), alSym("p"), 16},
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("a")}, 11},
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("b")}, 11},
							alSym("na"),
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f64_scale_lanes",
			[]any{
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("pv"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("sc"), alSym("f64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
								0,
							},
							0,
						},
						[]any{
							alSym("tailcall"),
							"rt_w1x_f64_scale_sse",
							alSym("dp"),
							alSym("pv"),
							alSym("n"),
							alSym("sc"),
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1x_f64_scale_avx",
						alSym("dp"),
						alSym("pv"),
						alSym("n"),
						alSym("sc"),
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("tailcall"),
						"rt_w1x_f64_scale_sse",
						alSym("dp"),
						alSym("pv"),
						alSym("n"),
						alSym("sc"),
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("d"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dp")}},
							[]any{alSym("x"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pv")}},
							[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), alSym("n"), 2}},
						},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								0,
								[]any{alSym("fmul"), []any{alSym("load"), alSym("f64"), alSym("x"), 0}, alSym("sc")},
							},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								8,
								[]any{alSym("fmul"), []any{alSym("load"), alSym("f64"), alSym("x"), 8}, alSym("sc")},
							},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								16,
								[]any{alSym("fmul"), []any{alSym("load"), alSym("f64"), alSym("x"), 16}, alSym("sc")},
							},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								24,
								[]any{alSym("fmul"), []any{alSym("load"), alSym("f64"), alSym("x"), 24}, alSym("sc")},
							},
							[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), 32}},
							[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), 32}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("and"), alSym("n"), 3}},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								0,
								[]any{alSym("fmul"), []any{alSym("load"), alSym("f64"), alSym("x"), 0}, alSym("sc")},
							},
							[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), 8}},
							[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), 8}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{alSym("ret")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f64_vec_scale",
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("s"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wv"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wv"), 5}},
									0,
								},
								248,
							},
							56,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f64v", alSym("wv")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("sc"), alSym("f64"), []any{alSym("call"), "rt_w1d_scalar_f64", alSym("s")}},
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
								8,
							},
						},
						[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 8}}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("n"), 1}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
							[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("pp"),
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 56},
						},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
						[]any{
							alSym("call-void"),
							"rt_w1d_f64_scale_lanes",
							[]any{alSym("+"), alSym("p"), 16},
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("v")}, 11},
							alSym("n"),
							alSym("sc"),
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f64_vec_dot",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wa"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
									0,
								},
								248,
							},
							56,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f64v", alSym("wa")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
									0,
								},
								248,
							},
							56,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f64v", alSym("wb")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("na"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
								8,
							},
						},
						[]any{
							alSym("nb"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("na"), alSym("nb")},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("na"), 1}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("has_avx"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
									0,
								},
							},
							[]any{alSym("acc"), alSym("f64"), []any{alSym("f"), 0.0}},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("na"), 16384},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("ch"), alSym("i64"), []any{alSym("and"), []any{alSym("shr"), alSym("na"), 2}, -8}},
									[]any{
										alSym("c0"),
										alSym("f64"),
										[]any{
											alSym("call"),
											"rt_w1d_f64_dot_chunk",
											alSym("a"),
											alSym("b"),
											0,
											alSym("ch"),
											alSym("has_avx"),
										},
									},
									[]any{
										alSym("c1"),
										alSym("f64"),
										[]any{
											alSym("call"),
											"rt_w1d_f64_dot_chunk",
											alSym("a"),
											alSym("b"),
											alSym("ch"),
											alSym("ch"),
											alSym("has_avx"),
										},
									},
									[]any{
										alSym("c2"),
										alSym("f64"),
										[]any{
											alSym("call"),
											"rt_w1d_f64_dot_chunk",
											alSym("a"),
											alSym("b"),
											[]any{alSym("*"), alSym("ch"), 2},
											alSym("ch"),
											alSym("has_avx"),
										},
									},
									[]any{alSym("s3"), alSym("i64"), []any{alSym("*"), alSym("ch"), 3}},
									[]any{
										alSym("c3"),
										alSym("f64"),
										[]any{
											alSym("call"),
											"rt_w1d_f64_dot_chunk",
											alSym("a"),
											alSym("b"),
											alSym("s3"),
											[]any{alSym("-"), alSym("na"), alSym("s3")},
											alSym("has_avx"),
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("acc"),
									[]any{
										alSym("fadd"),
										[]any{alSym("fadd"), alSym("c0"), alSym("c1")},
										[]any{alSym("fadd"), alSym("c2"), alSym("c3")},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("acc"),
								[]any{
									alSym("call"),
									"rt_w1d_f64_dot_chunk",
									alSym("a"),
									alSym("b"),
									0,
									alSym("na"),
									alSym("has_avx"),
								},
							},
						},
						[]any{alSym("tailcall"), "rt_f64_box", alSym("acc")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f64_axpy_lanes",
			[]any{
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("px"), alSym("i64")},
				[]any{alSym("py"), alSym("i64")},
				[]any{alSym("nf"), alSym("i64")},
				[]any{alSym("nu"), alSym("i64")},
				[]any{alSym("sc"), alSym("f64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("nf"), 0},
						[]any{
							alSym("tailcall"),
							"rt_w1x_f64_axpy_avx",
							alSym("dp"),
							alSym("px"),
							alSym("py"),
							alSym("nf"),
							alSym("nu"),
							alSym("sc"),
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1x_f64_axpy_sse",
						alSym("dp"),
						alSym("px"),
						alSym("py"),
						alSym("nu"),
						alSym("sc"),
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("nf"), 0},
						[]any{
							alSym("tailcall"),
							"rt_w1x_f64_axpy_avx",
							alSym("dp"),
							alSym("px"),
							alSym("py"),
							alSym("nf"),
							alSym("nu"),
							alSym("sc"),
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1x_f64_axpy_sse",
						alSym("dp"),
						alSym("px"),
						alSym("py"),
						alSym("nu"),
						alSym("sc"),
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("d"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dp")}},
							[]any{alSym("x"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("px")}},
							[]any{alSym("y"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("py")}},
							[]any{alSym("k"), alSym("i64"), alSym("nf")},
						},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								0,
								[]any{
									alSym("fma"),
									alSym("sc"),
									[]any{alSym("load"), alSym("f64"), alSym("x"), 0},
									[]any{alSym("load"), alSym("f64"), alSym("y"), 0},
								},
							},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								8,
								[]any{
									alSym("fma"),
									alSym("sc"),
									[]any{alSym("load"), alSym("f64"), alSym("x"), 8},
									[]any{alSym("load"), alSym("f64"), alSym("y"), 8},
								},
							},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								16,
								[]any{
									alSym("fma"),
									alSym("sc"),
									[]any{alSym("load"), alSym("f64"), alSym("x"), 16},
									[]any{alSym("load"), alSym("f64"), alSym("y"), 16},
								},
							},
							[]any{
								alSym("store"),
								alSym("f64"),
								alSym("d"),
								24,
								[]any{
									alSym("fma"),
									alSym("sc"),
									[]any{alSym("load"), alSym("f64"), alSym("x"), 24},
									[]any{alSym("load"), alSym("f64"), alSym("y"), 24},
								},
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
						[]any{alSym("ret")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f64_vec_axpy",
			[]any{
				[]any{alSym("a"), alSym("val")},
				[]any{alSym("x"), alSym("val")},
				[]any{alSym("y"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("sc"), alSym("f64"), []any{alSym("call"), "rt_w1d_scalar_f64", alSym("a")}},
					[]any{alSym("wx"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}},
					[]any{alSym("wy"), alSym("i64"), []any{alSym("val->i64"), alSym("y")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wx"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wx"), 5}},
									0,
								},
								248,
							},
							56,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f64v", alSym("wx")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wy"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wy"), 5}},
									0,
								},
								248,
							},
							56,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f64v", alSym("wy")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("nx"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wx"), 5}},
								8,
							},
						},
						[]any{
							alSym("ny"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wy"), 5}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("nx"), alSym("ny")},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("nx"), 1}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("totb"), alSym("i64"), []any{alSym("+"), 16, []any{alSym("*"), alSym("nx"), 8}}},
							[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
							[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
							[]any{
								alSym("has_avx"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
									0,
								},
							},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("pp"),
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 56},
						},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("nx")},
						[]any{
							alSym("call-void"),
							"rt_w1d_f64_axpy_lanes",
							[]any{alSym("+"), alSym("p"), 16},
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("x")}, 11},
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("y")}, 11},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("has_avx"), 0},
								[]any{alSym("shr"), alSym("nx"), 2},
								0,
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("has_avx"), 0},
								[]any{alSym("and"), alSym("nx"), 3},
								alSym("nx"),
							},
							alSym("sc"),
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_f64_vec_axpy",
			[]any{
				[]any{alSym("a"), alSym("val")},
				[]any{alSym("x"), alSym("val")},
				[]any{alSym("y"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{alSym("tailcall"), "rt_b_f64_vec_axpy", alSym("a"), alSym("x"), alSym("y")},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("sc"), alSym("f64"), []any{alSym("call"), "rt_w1d_scalar_f64", alSym("a")}},
					[]any{alSym("wx"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}},
					[]any{alSym("wy"), alSym("i64"), []any{alSym("val->i64"), alSym("y")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wx"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wx"), 5}},
									0,
								},
								248,
							},
							56,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f64v", alSym("wx")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wy"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wy"), 5}},
									0,
								},
								248,
							},
							56,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f64v", alSym("wy")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{alSym("call"), "rt_w1d_in_nursery", []any{alSym("-"), alSym("wy"), 5}},
						0,
					},
					[]any{alSym("tailcall"), "rt_b_f64_vec_axpy", alSym("a"), alSym("x"), alSym("y")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("nx"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("x")}, 5}},
								8,
							},
						},
						[]any{
							alSym("ny"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("y")}, 5}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("nx"), alSym("ny")},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("nx"), 1}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("has_avx"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
									0,
								},
							},
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_f64_axpy_lanes",
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("y")}, 11},
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("x")}, 11},
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("y")}, 11},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("has_avx"), 0},
								[]any{alSym("shr"), alSym("nx"), 2},
								0,
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("has_avx"), 0},
								[]any{alSym("and"), alSym("nx"), 3},
								alSym("nx"),
							},
							alSym("sc"),
						},
						[]any{alSym("ret"), alSym("y")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f32_vecp",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
									0,
								},
								248,
							},
							88,
						},
						[]any{alSym("true")},
						[]any{nil},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f32_vec_len",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f32v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("vp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("vp"), 0}, 248},
							88,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_f32v", alSym("w")},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("fix-word"),
							[]any{alSym("shl"), []any{alSym("load"), alSym("i64"), alSym("vp"), 8}, 3},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f32_vec_make",
			[]any{[]any{alSym("n_v"), alSym("val")}, []any{alSym("init"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wn"), alSym("i64"), []any{alSym("val->i64"), alSym("n_v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wn"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("n"), alSym("i64"), []any{alSym("sar"), alSym("wn"), 3}}},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<"), alSym("n"), 0}, []any{alSym(">"), alSym("n"), 134217724}},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_vsz", 134217724},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("n"), 1}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("fb"), alSym("i32"), []any{alSym("call"), "rt_w1d_val_to_f32_bits", alSym("init")}},
							[]any{
								alSym("totb"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 4}}, 7},
									-8,
								},
							},
							[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
							[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
							[]any{alSym("i"), alSym("i64"), 0},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("pp"),
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 88},
						},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("n"), 0},
							[]any{alSym("store"), alSym("i64"), alSym("pp"), []any{alSym("-"), alSym("totb"), 8}, 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("n")},
							[]any{alSym("storex"), alSym("i32"), alSym("pp"), alSym("i"), 4, 16, alSym("fb")},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f32_vec_from_list",
			[]any{[]any{alSym("lst"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("cur"), alSym("val"), alSym("lst")}, []any{alSym("n"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
					},
					[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("n"), 134217724},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("set!"),
						alSym("cur"),
						[]any{
							alSym("load"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
							16,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("val->i64"), alSym("cur")}, 7},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_pair"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("totb"),
							alSym("i64"),
							[]any{
								alSym("and"),
								[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 4}}, 7},
								-8,
							},
						},
						[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
						[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
						[]any{alSym("c2"), alSym("val"), alSym("lst")},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("pp"),
						0,
						[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 88},
					},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("n"), 0},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), []any{alSym("-"), alSym("totb"), 8}, 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("n")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("cp"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c2")}, 1}},
								},
								[]any{alSym("el"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 8}},
								[]any{alSym("tl"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 16}},
								[]any{alSym("fb"), alSym("i32"), []any{alSym("call"), "rt_w1d_val_to_f32_bits", alSym("el")}},
							},
							[]any{
								alSym("storex"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("p")},
								alSym("i"),
								4,
								16,
								alSym("fb"),
							},
							[]any{alSym("set!"), alSym("c2"), alSym("tl")},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f32_vec_ref",
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("idx"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f32v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
								248,
							},
							88,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_f32v", alSym("w")},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("n"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 8},
							},
							[]any{
								alSym("i"),
								alSym("i64"),
								[]any{alSym("call"), "rt_w1d_idx_bounds", alSym("idx"), alSym("n")},
							},
							[]any{
								alSym("fv"),
								alSym("f32"),
								[]any{
									alSym("loadx"),
									alSym("f32"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
									alSym("i"),
									4,
									16,
								},
							},
						},
						[]any{alSym("tailcall"), "rt_f64_box", []any{alSym("f32->f64"), alSym("fv")}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f32_vec_set",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("idx"), alSym("val")},
				[]any{alSym("val_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f32v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								0,
							},
							248,
						},
						88,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f32v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								8,
							},
						},
						[]any{
							alSym("i"),
							alSym("i64"),
							[]any{alSym("call"), "rt_w1d_idx_bounds", alSym("idx"), alSym("n")},
						},
						[]any{alSym("fb"), alSym("i32"), []any{alSym("call"), "rt_w1d_val_to_f32_bits", alSym("val_v")}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{alSym("+"), []any{alSym("shr"), alSym("n"), 6}, 1},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("totb"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 4}}, 7},
									-8,
								},
							},
							[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
							[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), alSym("p")},
							[]any{alSym("i64->ptr"), alSym("ov")},
							alSym("totb"),
						},
						[]any{
							alSym("storex"),
							alSym("i32"),
							[]any{alSym("i64->ptr"), alSym("p")},
							alSym("i"),
							4,
							16,
							alSym("fb"),
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_f32_vec_set",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("idx"), alSym("val")},
				[]any{alSym("val_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{alSym("tailcall"), "rt_b_f32_vec_set", alSym("v"), alSym("idx"), alSym("val_v")},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f32v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								0,
							},
							248,
						},
						88,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f32v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{alSym("call"), "rt_w1d_in_nursery", []any{alSym("-"), alSym("w"), 5}},
						0,
					},
					[]any{alSym("tailcall"), "rt_b_f32_vec_set", alSym("v"), alSym("idx"), alSym("val_v")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								8,
							},
						},
						[]any{
							alSym("i"),
							alSym("i64"),
							[]any{alSym("call"), "rt_w1d_idx_bounds", alSym("idx"), alSym("n")},
						},
						[]any{alSym("fb"), alSym("i32"), []any{alSym("call"), "rt_w1d_val_to_f32_bits", alSym("val_v")}},
					},
					[]any{
						alSym("storex"),
						alSym("i32"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
						alSym("i"),
						4,
						16,
						alSym("fb"),
					},
					[]any{alSym("ret"), alSym("v")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f32_sum4_lanes",
			[]any{
				[]any{alSym("p"), alSym("i64")},
				[]any{alSym("nb"), alSym("i64")},
				[]any{alSym("out"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("c"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
					[]any{alSym("k"), alSym("i64"), alSym("nb")},
					[]any{
						alSym("s0"),
						alSym("f64"),
						[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("out")}, 0},
					},
					[]any{
						alSym("s1"),
						alSym("f64"),
						[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("out")}, 8},
					},
					[]any{
						alSym("s2"),
						alSym("f64"),
						[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("out")}, 16},
					},
					[]any{
						alSym("s3"),
						alSym("f64"),
						[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("out")}, 24},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("k"), 0},
					[]any{
						alSym("set!"),
						alSym("s0"),
						[]any{
							alSym("fadd"),
							alSym("s0"),
							[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("c"), 0}},
						},
					},
					[]any{
						alSym("set!"),
						alSym("s1"),
						[]any{
							alSym("fadd"),
							alSym("s1"),
							[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("c"), 4}},
						},
					},
					[]any{
						alSym("set!"),
						alSym("s2"),
						[]any{
							alSym("fadd"),
							alSym("s2"),
							[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("c"), 8}},
						},
					},
					[]any{
						alSym("set!"),
						alSym("s3"),
						[]any{
							alSym("fadd"),
							alSym("s3"),
							[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("c"), 12}},
						},
					},
					[]any{alSym("set!"), alSym("c"), []any{alSym("ptr+"), alSym("c"), 64}},
					[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("o"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("out")}}},
					[]any{alSym("store"), alSym("f64"), alSym("o"), 0, alSym("s0")},
					[]any{alSym("store"), alSym("f64"), alSym("o"), 8, alSym("s1")},
					[]any{alSym("store"), alSym("f64"), alSym("o"), 16, alSym("s2")},
					[]any{alSym("store"), alSym("f64"), alSym("o"), 24, alSym("s3")},
				},
				[]any{alSym("ret")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f32_dot4_lanes",
			[]any{
				[]any{alSym("pa"), alSym("i64")},
				[]any{alSym("pb"), alSym("i64")},
				[]any{alSym("nb"), alSym("i64")},
				[]any{alSym("out"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ca"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pa")}},
					[]any{alSym("cb"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pb")}},
					[]any{alSym("k"), alSym("i64"), alSym("nb")},
					[]any{
						alSym("s0"),
						alSym("f64"),
						[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("out")}, 0},
					},
					[]any{
						alSym("s1"),
						alSym("f64"),
						[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("out")}, 8},
					},
					[]any{
						alSym("s2"),
						alSym("f64"),
						[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("out")}, 16},
					},
					[]any{
						alSym("s3"),
						alSym("f64"),
						[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("out")}, 24},
					},
				},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("k"), 0},
					[]any{
						alSym("set!"),
						alSym("s0"),
						[]any{
							alSym("fma"),
							[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("ca"), 0}},
							[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("cb"), 0}},
							alSym("s0"),
						},
					},
					[]any{
						alSym("set!"),
						alSym("s1"),
						[]any{
							alSym("fma"),
							[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("ca"), 4}},
							[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("cb"), 4}},
							alSym("s1"),
						},
					},
					[]any{
						alSym("set!"),
						alSym("s2"),
						[]any{
							alSym("fma"),
							[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("ca"), 8}},
							[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("cb"), 8}},
							alSym("s2"),
						},
					},
					[]any{
						alSym("set!"),
						alSym("s3"),
						[]any{
							alSym("fma"),
							[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("ca"), 12}},
							[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("cb"), 12}},
							alSym("s3"),
						},
					},
					[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 64}},
					[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 64}},
					[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("o"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("out")}}},
					[]any{alSym("store"), alSym("f64"), alSym("o"), 0, alSym("s0")},
					[]any{alSym("store"), alSym("f64"), alSym("o"), 8, alSym("s1")},
					[]any{alSym("store"), alSym("f64"), alSym("o"), 16, alSym("s2")},
					[]any{alSym("store"), alSym("f64"), alSym("o"), 24, alSym("s3")},
				},
				[]any{alSym("ret")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f32_red_tiled",
			[]any{
				[]any{alSym("ca"), alSym("i64")},
				[]any{alSym("cb"), alSym("i64")},
				[]any{alSym("nb"), alSym("i64")},
				[]any{alSym("dot"), alSym("i64")},
				[]any{alSym("yi"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("y"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("yi")}},
					[]any{alSym("j"), alSym("i64"), 0},
					[]any{true, alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("j"), 16},
					[]any{alSym("storex"), alSym("i64"), alSym("y"), alSym("j"), 8, 0, 0},
					[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), true, alSym("nb")},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("tb"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("<"), []any{alSym("-"), alSym("nb"), true}, 128},
									[]any{alSym("-"), alSym("nb"), true},
									128,
								},
							},
							[]any{alSym("off"), alSym("i64"), []any{alSym("shl"), true, 6}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), alSym("dot"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("call-void"),
									"rt_w1d_f32_dot4_lanes",
									[]any{alSym("+"), alSym("ca"), alSym("off")},
									[]any{alSym("+"), alSym("cb"), alSym("off")},
									alSym("tb"),
									alSym("yi"),
								},
								[]any{
									alSym("call-void"),
									"rt_w1d_f32_dot4_lanes",
									[]any{alSym("+"), alSym("ca"), []any{alSym("+"), alSym("off"), 16}},
									[]any{alSym("+"), alSym("cb"), []any{alSym("+"), alSym("off"), 16}},
									alSym("tb"),
									[]any{alSym("+"), alSym("yi"), 32},
								},
								[]any{
									alSym("call-void"),
									"rt_w1d_f32_dot4_lanes",
									[]any{alSym("+"), alSym("ca"), []any{alSym("+"), alSym("off"), 32}},
									[]any{alSym("+"), alSym("cb"), []any{alSym("+"), alSym("off"), 32}},
									alSym("tb"),
									[]any{alSym("+"), alSym("yi"), 64},
								},
								[]any{
									alSym("call-void"),
									"rt_w1d_f32_dot4_lanes",
									[]any{alSym("+"), alSym("ca"), []any{alSym("+"), alSym("off"), 48}},
									[]any{alSym("+"), alSym("cb"), []any{alSym("+"), alSym("off"), 48}},
									alSym("tb"),
									[]any{alSym("+"), alSym("yi"), 96},
								},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("call-void"),
									"rt_w1d_f32_sum4_lanes",
									[]any{alSym("+"), alSym("ca"), alSym("off")},
									alSym("tb"),
									alSym("yi"),
								},
								[]any{
									alSym("call-void"),
									"rt_w1d_f32_sum4_lanes",
									[]any{alSym("+"), alSym("ca"), []any{alSym("+"), alSym("off"), 16}},
									alSym("tb"),
									[]any{alSym("+"), alSym("yi"), 32},
								},
								[]any{
									alSym("call-void"),
									"rt_w1d_f32_sum4_lanes",
									[]any{alSym("+"), alSym("ca"), []any{alSym("+"), alSym("off"), 32}},
									alSym("tb"),
									[]any{alSym("+"), alSym("yi"), 64},
								},
								[]any{
									alSym("call-void"),
									"rt_w1d_f32_sum4_lanes",
									[]any{alSym("+"), alSym("ca"), []any{alSym("+"), alSym("off"), 48}},
									alSym("tb"),
									[]any{alSym("+"), alSym("yi"), 96},
								},
							},
						},
						[]any{alSym("set!"), true, []any{alSym("+"), true, alSym("tb")}},
					},
				},
				[]any{alSym("ret")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f32_red_chunk",
			[]any{
				[]any{alSym("a"), alSym("val")},
				[]any{alSym("b"), alSym("val")},
				[]any{alSym("start"), alSym("i64")},
				[]any{alSym("m"), alSym("i64")},
				[]any{alSym("has_avx"), alSym("i64")},
				[]any{alSym("dot"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("f64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ca"),
								alSym("i64"),
								[]any{
									alSym("+"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 5}, 16},
									[]any{alSym("shl"), alSym("start"), 2},
								},
							},
							[]any{
								alSym("cb"),
								alSym("i64"),
								[]any{
									alSym("+"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 5}, 16},
									[]any{alSym("shl"), alSym("start"), 2},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("and"), []any{alSym("!="), alSym("has_avx"), 0}, []any{alSym(">="), alSym("m"), 8}},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("dot"), 0},
									[]any{alSym("tailcall"), "rt_w1x_f32_dot_avx", alSym("ca"), alSym("cb"), alSym("m")},
								},
								[]any{alSym("tailcall"), "rt_w1x_f32_sum_avx", alSym("ca"), alSym("m")},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("pa"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ca")}},
								[]any{alSym("pb"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cb")}},
								[]any{alSym("k"), alSym("i64"), 0},
								[]any{alSym("acc"), alSym("f64"), []any{alSym("f"), 0.0}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("dot"), 0},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("k"), alSym("m")},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{
											alSym("fadd"),
											alSym("acc"),
											[]any{
												alSym("fmul"),
												[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pa"), 0}},
												[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pb"), 0}},
											},
										},
									},
									[]any{alSym("set!"), alSym("pa"), []any{alSym("ptr+"), alSym("pa"), 4}},
									[]any{alSym("set!"), alSym("pb"), []any{alSym("ptr+"), alSym("pb"), 4}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("k"), alSym("m")},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{
											alSym("fadd"),
											alSym("acc"),
											[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pa"), 0}},
										},
									},
									[]any{alSym("set!"), alSym("pa"), []any{alSym("ptr+"), alSym("pa"), 4}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
								},
							},
							[]any{alSym("ret"), alSym("acc")},
						},
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ca"),
								alSym("i64"),
								[]any{
									alSym("+"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 5}, 16},
									[]any{alSym("shl"), alSym("start"), 2},
								},
							},
							[]any{
								alSym("cb"),
								alSym("i64"),
								[]any{
									alSym("+"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 5}, 16},
									[]any{alSym("shl"), alSym("start"), 2},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("and"), []any{alSym("!="), alSym("has_avx"), 0}, []any{alSym(">="), alSym("m"), 8}},
							[]any{
								alSym("progn"),
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("dot"), 0},
									[]any{alSym("tailcall"), "rt_w1x_f32_dot_avx", alSym("ca"), alSym("cb"), alSym("m")},
								},
								[]any{alSym("tailcall"), "rt_w1x_f32_sum_avx", alSym("ca"), alSym("m")},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("pa"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ca")}},
								[]any{alSym("pb"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cb")}},
								[]any{alSym("k"), alSym("i64"), 0},
								[]any{alSym("acc"), alSym("f64"), []any{alSym("f"), 0.0}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("dot"), 0},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("k"), alSym("m")},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{
											alSym("fadd"),
											alSym("acc"),
											[]any{
												alSym("fmul"),
												[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pa"), 0}},
												[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pb"), 0}},
											},
										},
									},
									[]any{alSym("set!"), alSym("pa"), []any{alSym("ptr+"), alSym("pa"), 4}},
									[]any{alSym("set!"), alSym("pb"), []any{alSym("ptr+"), alSym("pb"), 4}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("k"), alSym("m")},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{
											alSym("fadd"),
											alSym("acc"),
											[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pa"), 0}},
										},
									},
									[]any{alSym("set!"), alSym("pa"), []any{alSym("ptr+"), alSym("pa"), 4}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
								},
							},
							[]any{alSym("ret"), alSym("acc")},
						},
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("ca"),
								alSym("i64"),
								[]any{
									alSym("+"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("a")}, 5}, 16},
									[]any{alSym("shl"), alSym("start"), 2},
								},
							},
							[]any{
								alSym("cb"),
								alSym("i64"),
								[]any{
									alSym("+"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("b")}, 5}, 16},
									[]any{alSym("shl"), alSym("start"), 2},
								},
							},
							[]any{alSym("k"), alSym("i64"), 0},
							[]any{alSym("acc"), alSym("f64"), []any{alSym("f"), 0.0}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("and"), []any{alSym("!="), alSym("has_avx"), 0}, []any{alSym(">="), alSym("m"), 8}},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("ys"), alSym("ptr"), []any{alSym("alloca"), 128}},
									[]any{alSym("nb"), alSym("i64"), []any{alSym("shr"), alSym("m"), 4}},
								},
								[]any{
									alSym("call-void"),
									"rt_w1d_f32_red_tiled",
									alSym("ca"),
									alSym("cb"),
									alSym("nb"),
									alSym("dot"),
									[]any{alSym("ptr->i64"), alSym("ys")},
								},
								[]any{alSym("set!"), alSym("k"), []any{alSym("and"), alSym("m"), -16}},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("pa"),
											alSym("ptr"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ca"), []any{alSym("shl"), alSym("k"), 2}}},
										},
										[]any{
											alSym("pb"),
											alSym("ptr"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("cb"), []any{alSym("shl"), alSym("k"), 2}}},
										},
										[]any{
											alSym("y0"),
											alSym("f64"),
											[]any{
												alSym("fadd"),
												[]any{alSym("load"), alSym("f64"), alSym("ys"), 0},
												[]any{alSym("load"), alSym("f64"), alSym("ys"), 32},
											},
										},
										[]any{
											alSym("y1"),
											alSym("f64"),
											[]any{
												alSym("fadd"),
												[]any{alSym("load"), alSym("f64"), alSym("ys"), 8},
												[]any{alSym("load"), alSym("f64"), alSym("ys"), 40},
											},
										},
										[]any{
											alSym("y2"),
											alSym("f64"),
											[]any{
												alSym("fadd"),
												[]any{alSym("load"), alSym("f64"), alSym("ys"), 16},
												[]any{alSym("load"), alSym("f64"), alSym("ys"), 48},
											},
										},
										[]any{
											alSym("y3"),
											alSym("f64"),
											[]any{
												alSym("fadd"),
												[]any{alSym("load"), alSym("f64"), alSym("ys"), 24},
												[]any{alSym("load"), alSym("f64"), alSym("ys"), 56},
											},
										},
										[]any{
											alSym("z0"),
											alSym("f64"),
											[]any{
												alSym("fadd"),
												[]any{alSym("load"), alSym("f64"), alSym("ys"), 64},
												[]any{alSym("load"), alSym("f64"), alSym("ys"), 96},
											},
										},
										[]any{
											alSym("z1"),
											alSym("f64"),
											[]any{
												alSym("fadd"),
												[]any{alSym("load"), alSym("f64"), alSym("ys"), 72},
												[]any{alSym("load"), alSym("f64"), alSym("ys"), 104},
											},
										},
										[]any{
											alSym("z2"),
											alSym("f64"),
											[]any{
												alSym("fadd"),
												[]any{alSym("load"), alSym("f64"), alSym("ys"), 80},
												[]any{alSym("load"), alSym("f64"), alSym("ys"), 112},
											},
										},
										[]any{
											alSym("z3"),
											alSym("f64"),
											[]any{
												alSym("fadd"),
												[]any{alSym("load"), alSym("f64"), alSym("ys"), 88},
												[]any{alSym("load"), alSym("f64"), alSym("ys"), 120},
											},
										},
									},
									[]any{alSym("set!"), alSym("y0"), []any{alSym("fadd"), alSym("y0"), alSym("z0")}},
									[]any{alSym("set!"), alSym("y1"), []any{alSym("fadd"), alSym("y1"), alSym("z1")}},
									[]any{alSym("set!"), alSym("y2"), []any{alSym("fadd"), alSym("y2"), alSym("z2")}},
									[]any{alSym("set!"), alSym("y3"), []any{alSym("fadd"), alSym("y3"), alSym("z3")}},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("dot"), 0},
										[]any{
											alSym("while"),
											[]any{alSym("<="), []any{alSym("+"), alSym("k"), 4}, alSym("m")},
											[]any{
												alSym("set!"),
												alSym("y0"),
												[]any{
													alSym("fma"),
													[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pa"), 0}},
													[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pb"), 0}},
													alSym("y0"),
												},
											},
											[]any{
												alSym("set!"),
												alSym("y1"),
												[]any{
													alSym("fma"),
													[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pa"), 4}},
													[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pb"), 4}},
													alSym("y1"),
												},
											},
											[]any{
												alSym("set!"),
												alSym("y2"),
												[]any{
													alSym("fma"),
													[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pa"), 8}},
													[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pb"), 8}},
													alSym("y2"),
												},
											},
											[]any{
												alSym("set!"),
												alSym("y3"),
												[]any{
													alSym("fma"),
													[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pa"), 12}},
													[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pb"), 12}},
													alSym("y3"),
												},
											},
											[]any{alSym("set!"), alSym("pa"), []any{alSym("ptr+"), alSym("pa"), 16}},
											[]any{alSym("set!"), alSym("pb"), []any{alSym("ptr+"), alSym("pb"), 16}},
											[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 4}},
										},
										[]any{
											alSym("while"),
											[]any{alSym("<="), []any{alSym("+"), alSym("k"), 4}, alSym("m")},
											[]any{
												alSym("set!"),
												alSym("y0"),
												[]any{
													alSym("fadd"),
													alSym("y0"),
													[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pa"), 0}},
												},
											},
											[]any{
												alSym("set!"),
												alSym("y1"),
												[]any{
													alSym("fadd"),
													alSym("y1"),
													[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pa"), 4}},
												},
											},
											[]any{
												alSym("set!"),
												alSym("y2"),
												[]any{
													alSym("fadd"),
													alSym("y2"),
													[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pa"), 8}},
												},
											},
											[]any{
												alSym("set!"),
												alSym("y3"),
												[]any{
													alSym("fadd"),
													alSym("y3"),
													[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pa"), 12}},
												},
											},
											[]any{alSym("set!"), alSym("pa"), []any{alSym("ptr+"), alSym("pa"), 16}},
											[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 4}},
										},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{
											alSym("fadd"),
											[]any{
												alSym("fadd"),
												[]any{alSym("fadd"), []any{alSym("fadd"), alSym("acc"), alSym("y0")}, alSym("y1")},
												alSym("y2"),
											},
											alSym("y3"),
										},
									},
									[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr->i64"), alSym("pa")}},
									[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr->i64"), alSym("pb")}},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("pa"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("ca")}},
								[]any{alSym("pb"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("cb")}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("dot"), 0},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("k"), alSym("m")},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{
											alSym("fadd"),
											alSym("acc"),
											[]any{
												alSym("fmul"),
												[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pa"), 0}},
												[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pb"), 0}},
											},
										},
									},
									[]any{alSym("set!"), alSym("pa"), []any{alSym("ptr+"), alSym("pa"), 4}},
									[]any{alSym("set!"), alSym("pb"), []any{alSym("ptr+"), alSym("pb"), 4}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("k"), alSym("m")},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{
											alSym("fadd"),
											alSym("acc"),
											[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("pa"), 0}},
										},
									},
									[]any{alSym("set!"), alSym("pa"), []any{alSym("ptr+"), alSym("pa"), 4}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
								},
							},
						},
						[]any{alSym("ret"), alSym("acc")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f32_vec_sum",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f32v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
								248,
							},
							88,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_f32v", alSym("w")},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("n"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 8},
							},
							[]any{alSym("acc"), alSym("f64"), []any{alSym("f"), 0.0}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("n"), 1}},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("has_avx"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
										0,
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">="), alSym("n"), 32768},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("ch"), alSym("i64"), []any{alSym("and"), []any{alSym("shr"), alSym("n"), 2}, -16}},
										[]any{
											alSym("c0"),
											alSym("f64"),
											[]any{
												alSym("call"),
												"rt_w1d_f32_red_chunk",
												alSym("v"),
												alSym("v"),
												0,
												alSym("ch"),
												alSym("has_avx"),
												0,
											},
										},
										[]any{
											alSym("c1"),
											alSym("f64"),
											[]any{
												alSym("call"),
												"rt_w1d_f32_red_chunk",
												alSym("v"),
												alSym("v"),
												alSym("ch"),
												alSym("ch"),
												alSym("has_avx"),
												0,
											},
										},
										[]any{
											alSym("c2"),
											alSym("f64"),
											[]any{
												alSym("call"),
												"rt_w1d_f32_red_chunk",
												alSym("v"),
												alSym("v"),
												[]any{alSym("*"), alSym("ch"), 2},
												alSym("ch"),
												alSym("has_avx"),
												0,
											},
										},
										[]any{alSym("s3"), alSym("i64"), []any{alSym("*"), alSym("ch"), 3}},
										[]any{
											alSym("c3"),
											alSym("f64"),
											[]any{
												alSym("call"),
												"rt_w1d_f32_red_chunk",
												alSym("v"),
												alSym("v"),
												alSym("s3"),
												[]any{alSym("-"), alSym("n"), alSym("s3")},
												alSym("has_avx"),
												0,
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{
											alSym("fadd"),
											[]any{alSym("fadd"), alSym("c0"), alSym("c1")},
											[]any{alSym("fadd"), alSym("c2"), alSym("c3")},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("acc"),
									[]any{
										alSym("call"),
										"rt_w1d_f32_red_chunk",
										alSym("v"),
										alSym("v"),
										0,
										alSym("n"),
										alSym("has_avx"),
										0,
									},
								},
							},
						},
						[]any{alSym("tailcall"), "rt_f64_box", alSym("acc")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f32_add_lanes",
			[]any{
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("pa"), alSym("i64")},
				[]any{alSym("pb"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
								0,
							},
							0,
						},
						[]any{
							alSym("tailcall"),
							"rt_w1x_f32_add_sse",
							alSym("dp"),
							alSym("pa"),
							alSym("pb"),
							alSym("n"),
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1x_f32_add_avx",
						alSym("dp"),
						alSym("pa"),
						alSym("pb"),
						alSym("n"),
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("tailcall"),
						"rt_w1x_f32_add_sse",
						alSym("dp"),
						alSym("pa"),
						alSym("pb"),
						alSym("n"),
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("d"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dp")}},
							[]any{alSym("x"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pa")}},
							[]any{alSym("y"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pb")}},
							[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), alSym("n"), 2}},
						},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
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
							[]any{
								alSym("store"),
								alSym("f32"),
								alSym("d"),
								4,
								[]any{
									alSym("f32-add"),
									[]any{alSym("load"), alSym("f32"), alSym("x"), 4},
									[]any{alSym("load"), alSym("f32"), alSym("y"), 4},
								},
							},
							[]any{
								alSym("store"),
								alSym("f32"),
								alSym("d"),
								8,
								[]any{
									alSym("f32-add"),
									[]any{alSym("load"), alSym("f32"), alSym("x"), 8},
									[]any{alSym("load"), alSym("f32"), alSym("y"), 8},
								},
							},
							[]any{
								alSym("store"),
								alSym("f32"),
								alSym("d"),
								12,
								[]any{
									alSym("f32-add"),
									[]any{alSym("load"), alSym("f32"), alSym("x"), 12},
									[]any{alSym("load"), alSym("f32"), alSym("y"), 12},
								},
							},
							[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), 16}},
							[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), 16}},
							[]any{alSym("set!"), alSym("y"), []any{alSym("ptr+"), alSym("y"), 16}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("and"), alSym("n"), 3}},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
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
							[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), 4}},
							[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), 4}},
							[]any{alSym("set!"), alSym("y"), []any{alSym("ptr+"), alSym("y"), 4}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{alSym("ret")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f32_vec_add",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wa"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
									0,
								},
								248,
							},
							88,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f32v", alSym("wa")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
									0,
								},
								248,
							},
							88,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f32v", alSym("wb")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("na"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
								8,
							},
						},
						[]any{
							alSym("nb"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("na"), alSym("nb")},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_f32add_len"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("na"), 1}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("totb"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("*"), alSym("na"), 4}}, 7},
									-8,
								},
							},
							[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
							[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("pp"),
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 88},
						},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("na")},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("na"), 0},
							[]any{alSym("store"), alSym("i64"), alSym("pp"), []any{alSym("-"), alSym("totb"), 8}, 0},
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_f32_add_lanes",
							[]any{alSym("+"), alSym("p"), 16},
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("a")}, 11},
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("b")}, 11},
							alSym("na"),
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_f32_scale_lanes",
			[]any{
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("pv"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("sc64"), alSym("f64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
								0,
							},
							0,
						},
						[]any{
							alSym("tailcall"),
							"rt_w1x_f32_scale_sse",
							alSym("dp"),
							alSym("pv"),
							alSym("n"),
							alSym("sc64"),
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1x_f32_scale_avx",
						alSym("dp"),
						alSym("pv"),
						alSym("n"),
						alSym("sc64"),
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("tailcall"),
						"rt_w1x_f32_scale_sse",
						alSym("dp"),
						alSym("pv"),
						alSym("n"),
						alSym("sc64"),
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("d"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dp")}},
							[]any{alSym("x"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pv")}},
							[]any{alSym("sc"), alSym("f32"), []any{alSym("f64->f32"), alSym("sc64")}},
							[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), alSym("n"), 2}},
						},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
							[]any{
								alSym("store"),
								alSym("f32"),
								alSym("d"),
								0,
								[]any{alSym("f32-mul"), []any{alSym("load"), alSym("f32"), alSym("x"), 0}, alSym("sc")},
							},
							[]any{
								alSym("store"),
								alSym("f32"),
								alSym("d"),
								4,
								[]any{alSym("f32-mul"), []any{alSym("load"), alSym("f32"), alSym("x"), 4}, alSym("sc")},
							},
							[]any{
								alSym("store"),
								alSym("f32"),
								alSym("d"),
								8,
								[]any{alSym("f32-mul"), []any{alSym("load"), alSym("f32"), alSym("x"), 8}, alSym("sc")},
							},
							[]any{
								alSym("store"),
								alSym("f32"),
								alSym("d"),
								12,
								[]any{alSym("f32-mul"), []any{alSym("load"), alSym("f32"), alSym("x"), 12}, alSym("sc")},
							},
							[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), 16}},
							[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), 16}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{alSym("set!"), alSym("k"), []any{alSym("and"), alSym("n"), 3}},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("k"), 0},
							[]any{
								alSym("store"),
								alSym("f32"),
								alSym("d"),
								0,
								[]any{alSym("f32-mul"), []any{alSym("load"), alSym("f32"), alSym("x"), 0}, alSym("sc")},
							},
							[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), 4}},
							[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), 4}},
							[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
						},
						[]any{alSym("ret")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f32_vec_scale",
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("s"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wv"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wv"), 5}},
									0,
								},
								248,
							},
							88,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f32v", alSym("wv")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("sc"),
							alSym("f32"),
							[]any{alSym("bits->f32"), []any{alSym("call"), "rt_w1d_val_to_f32_bits", alSym("s")}},
						},
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
								8,
							},
						},
						[]any{
							alSym("totb"),
							alSym("i64"),
							[]any{
								alSym("and"),
								[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 4}}, 7},
								-8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("n"), 1}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
							[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("pp"),
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 88},
						},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("n"), 0},
							[]any{alSym("store"), alSym("i64"), alSym("pp"), []any{alSym("-"), alSym("totb"), 8}, 0},
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_f32_scale_lanes",
							[]any{alSym("+"), alSym("p"), 16},
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("v")}, 11},
							alSym("n"),
							[]any{alSym("f32->f64"), alSym("sc")},
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_f32_vec_dot",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wa"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
									0,
								},
								248,
							},
							88,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f32v", alSym("wa")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
									0,
								},
								248,
							},
							88,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_f32v", alSym("wb")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("na"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
								8,
							},
						},
						[]any{
							alSym("nb"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("na"), alSym("nb")},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("na"), 1}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("has_avx"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
									0,
								},
							},
							[]any{alSym("acc"), alSym("f64"), []any{alSym("f"), 0.0}},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("na"), 32768},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("ch"), alSym("i64"), []any{alSym("and"), []any{alSym("shr"), alSym("na"), 2}, -16}},
									[]any{
										alSym("c0"),
										alSym("f64"),
										[]any{
											alSym("call"),
											"rt_w1d_f32_red_chunk",
											alSym("a"),
											alSym("b"),
											0,
											alSym("ch"),
											alSym("has_avx"),
											1,
										},
									},
									[]any{
										alSym("c1"),
										alSym("f64"),
										[]any{
											alSym("call"),
											"rt_w1d_f32_red_chunk",
											alSym("a"),
											alSym("b"),
											alSym("ch"),
											alSym("ch"),
											alSym("has_avx"),
											1,
										},
									},
									[]any{
										alSym("c2"),
										alSym("f64"),
										[]any{
											alSym("call"),
											"rt_w1d_f32_red_chunk",
											alSym("a"),
											alSym("b"),
											[]any{alSym("*"), alSym("ch"), 2},
											alSym("ch"),
											alSym("has_avx"),
											1,
										},
									},
									[]any{alSym("s3"), alSym("i64"), []any{alSym("*"), alSym("ch"), 3}},
									[]any{
										alSym("c3"),
										alSym("f64"),
										[]any{
											alSym("call"),
											"rt_w1d_f32_red_chunk",
											alSym("a"),
											alSym("b"),
											alSym("s3"),
											[]any{alSym("-"), alSym("na"), alSym("s3")},
											alSym("has_avx"),
											1,
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("acc"),
									[]any{
										alSym("fadd"),
										[]any{alSym("fadd"), alSym("c0"), alSym("c1")},
										[]any{alSym("fadd"), alSym("c2"), alSym("c3")},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("acc"),
								[]any{
									alSym("call"),
									"rt_w1d_f32_red_chunk",
									alSym("a"),
									alSym("b"),
									0,
									alSym("na"),
									alSym("has_avx"),
									1,
								},
							},
						},
						[]any{alSym("tailcall"), "rt_f64_box", alSym("acc")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_i32_vecp",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
									0,
								},
								248,
							},
							184,
						},
						[]any{alSym("true")},
						[]any{nil},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_i32_vec_len",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_i32v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("vp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("vp"), 0}, 248},
							184,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_i32v", alSym("w")},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("fix-word"),
							[]any{alSym("shl"), []any{alSym("load"), alSym("i64"), alSym("vp"), 8}, 3},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_i32_vec_make",
			[]any{[]any{alSym("n_v"), alSym("val")}, []any{alSym("init"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wn"), alSym("i64"), []any{alSym("val->i64"), alSym("n_v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wn"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("n"), alSym("i64"), []any{alSym("sar"), alSym("wn"), 3}}},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<"), alSym("n"), 0}, []any{alSym(">"), alSym("n"), 134217724}},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_vsz", 134217724},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("n"), 1}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("iv"),
								alSym("i32"),
								[]any{alSym("trunc"), alSym("i32"), []any{alSym("call"), "rt_w1d_val_to_i32", alSym("init")}},
							},
							[]any{
								alSym("totb"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 4}}, 7},
									-8,
								},
							},
							[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
							[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
							[]any{alSym("i"), alSym("i64"), 0},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("pp"),
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 184},
						},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("n"), 0},
							[]any{alSym("store"), alSym("i64"), alSym("pp"), []any{alSym("-"), alSym("totb"), 8}, 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("n")},
							[]any{alSym("storex"), alSym("i32"), alSym("pp"), alSym("i"), 4, 16, alSym("iv")},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_i32_vec_from_list",
			[]any{[]any{alSym("lst"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("cur"), alSym("val"), alSym("lst")}, []any{alSym("n"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
					},
					[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("n"), 134217724},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("set!"),
						alSym("cur"),
						[]any{
							alSym("load"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
							16,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("val->i64"), alSym("cur")}, 7},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_pair"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("totb"),
							alSym("i64"),
							[]any{
								alSym("and"),
								[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 4}}, 7},
								-8,
							},
						},
						[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
						[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
						[]any{alSym("c2"), alSym("val"), alSym("lst")},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("pp"),
						0,
						[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 184},
					},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("n"), 0},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), []any{alSym("-"), alSym("totb"), 8}, 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("n")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("cp"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c2")}, 1}},
								},
								[]any{alSym("el"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 8}},
								[]any{alSym("tl"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 16}},
								[]any{
									alSym("iv"),
									alSym("i32"),
									[]any{alSym("trunc"), alSym("i32"), []any{alSym("call"), "rt_w1d_val_to_i32", alSym("el")}},
								},
							},
							[]any{
								alSym("storex"),
								alSym("i32"),
								[]any{alSym("i64->ptr"), alSym("p")},
								alSym("i"),
								4,
								16,
								alSym("iv"),
							},
							[]any{alSym("set!"), alSym("c2"), alSym("tl")},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_i32_vec_ref",
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("idx"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_i32v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
								248,
							},
							184,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_i32v", alSym("w")},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("n"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 8},
							},
							[]any{
								alSym("i"),
								alSym("i64"),
								[]any{alSym("call"), "rt_w1d_idx_bounds", alSym("idx"), alSym("n")},
							},
							[]any{
								alSym("sv"),
								alSym("i64"),
								[]any{
									alSym("sext"),
									alSym("i64"),
									[]any{
										alSym("loadx"),
										alSym("i32"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
										alSym("i"),
										4,
										16,
									},
								},
							},
						},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("sv"), 3}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_i32_vec_set",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("idx"), alSym("val")},
				[]any{alSym("val_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_i32v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								0,
							},
							248,
						},
						184,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_i32v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								8,
							},
						},
						[]any{
							alSym("i"),
							alSym("i64"),
							[]any{alSym("call"), "rt_w1d_idx_bounds", alSym("idx"), alSym("n")},
						},
						[]any{
							alSym("iv"),
							alSym("i32"),
							[]any{alSym("trunc"), alSym("i32"), []any{alSym("call"), "rt_w1d_val_to_i32", alSym("val_v")}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{alSym("+"), []any{alSym("shr"), alSym("n"), 6}, 1},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("totb"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("*"), alSym("n"), 4}}, 7},
									-8,
								},
							},
							[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
							[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), alSym("p")},
							[]any{alSym("i64->ptr"), alSym("ov")},
							alSym("totb"),
						},
						[]any{
							alSym("storex"),
							alSym("i32"),
							[]any{alSym("i64->ptr"), alSym("p")},
							alSym("i"),
							4,
							16,
							alSym("iv"),
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_i32_vec_set",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("idx"), alSym("val")},
				[]any{alSym("val_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{alSym("tailcall"), "rt_b_i32_vec_set", alSym("v"), alSym("idx"), alSym("val_v")},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_i32v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								0,
							},
							248,
						},
						184,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_i32v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{alSym("call"), "rt_w1d_in_nursery", []any{alSym("-"), alSym("w"), 5}},
						0,
					},
					[]any{alSym("tailcall"), "rt_b_i32_vec_set", alSym("v"), alSym("idx"), alSym("val_v")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								8,
							},
						},
						[]any{
							alSym("i"),
							alSym("i64"),
							[]any{alSym("call"), "rt_w1d_idx_bounds", alSym("idx"), alSym("n")},
						},
						[]any{
							alSym("iv"),
							alSym("i32"),
							[]any{alSym("trunc"), alSym("i32"), []any{alSym("call"), "rt_w1d_val_to_i32", alSym("val_v")}},
						},
					},
					[]any{
						alSym("storex"),
						alSym("i32"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
						alSym("i"),
						4,
						16,
						alSym("iv"),
					},
					[]any{alSym("ret"), alSym("v")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_i32_sum_lanes",
			[]any{[]any{alSym("p"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("if"),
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
						[]any{alSym("tailcall"), "rt_w1x_i32_sum_avx", alSym("p"), alSym("n")},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("c"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
							[]any{alSym("i"), alSym("i64"), 0},
							[]any{alSym("n4"), alSym("i64"), []any{alSym("and"), alSym("n"), -4}},
							[]any{alSym("s"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("n4")},
							[]any{
								alSym("set!"),
								alSym("s"),
								[]any{
									alSym("+"),
									alSym("s"),
									[]any{
										alSym("+"),
										[]any{
											alSym("+"),
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i32"), alSym("c"), alSym("i"), 4, 0},
											},
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i32"), alSym("c"), alSym("i"), 4, 4},
											},
										},
										[]any{
											alSym("+"),
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i32"), alSym("c"), alSym("i"), 4, 8},
											},
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i32"), alSym("c"), alSym("i"), 4, 12},
											},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 4}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("n")},
							[]any{
								alSym("set!"),
								alSym("s"),
								[]any{
									alSym("+"),
									alSym("s"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("loadx"), alSym("i32"), alSym("c"), alSym("i"), 4, 0},
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{alSym("ret"), alSym("s")},
					},
				},
				[]any{alSym("aarch64"), []any{alSym("tailcall"), "rt_w1x_i32_sum_avx", alSym("p"), alSym("n")}},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("c"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
							[]any{alSym("i"), alSym("i64"), 0},
							[]any{alSym("n4"), alSym("i64"), []any{alSym("and"), alSym("n"), -4}},
							[]any{alSym("s"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("n4")},
							[]any{
								alSym("set!"),
								alSym("s"),
								[]any{
									alSym("+"),
									alSym("s"),
									[]any{
										alSym("+"),
										[]any{
											alSym("+"),
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i32"), alSym("c"), alSym("i"), 4, 0},
											},
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i32"), alSym("c"), alSym("i"), 4, 4},
											},
										},
										[]any{
											alSym("+"),
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i32"), alSym("c"), alSym("i"), 4, 8},
											},
											[]any{
												alSym("sext"),
												alSym("i64"),
												[]any{alSym("loadx"), alSym("i32"), alSym("c"), alSym("i"), 4, 12},
											},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 4}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("n")},
							[]any{
								alSym("set!"),
								alSym("s"),
								[]any{
									alSym("+"),
									alSym("s"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("loadx"), alSym("i32"), alSym("c"), alSym("i"), 4, 0},
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{alSym("ret"), alSym("s")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_i32_vec_sum",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_i32v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
								248,
							},
							184,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_i32v", alSym("w")},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("n"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 8},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("n"), 1}},
						},
						[]any{
							alSym("tailcall"),
							"rt_w1d_i64_to_val",
							[]any{
								alSym("call"),
								"rt_w1d_i32_sum_lanes",
								[]any{alSym("+"), []any{alSym("val->i64"), alSym("v")}, 11},
								alSym("n"),
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_i32_add_lanes",
			[]any{
				[]any{alSym("dp"), alSym("i64")},
				[]any{alSym("pa"), alSym("i64")},
				[]any{alSym("pb"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("impl"),
				[]any{
					alSym("x86-64"),
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_avx2_fma"}},
								0,
							},
							0,
						},
						[]any{
							alSym("tailcall"),
							"rt_w1x_i32_add_sse",
							alSym("dp"),
							alSym("pa"),
							alSym("pb"),
							alSym("n"),
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1x_i32_add_avx",
						alSym("dp"),
						alSym("pa"),
						alSym("pb"),
						alSym("n"),
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("tailcall"),
						"rt_w1x_i32_add_sse",
						alSym("dp"),
						alSym("pa"),
						alSym("pb"),
						alSym("n"),
					},
				},
				[]any{
					alSym("portable"),
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("d"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dp")}},
							[]any{alSym("x"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pa")}},
							[]any{alSym("y"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pb")}},
							[]any{alSym("i"), alSym("i64"), 0},
							[]any{alSym("n2"), alSym("i64"), []any{alSym("and"), alSym("n"), -2}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("n2")},
							[]any{
								alSym("storex"),
								alSym("i32"),
								alSym("d"),
								alSym("i"),
								4,
								0,
								[]any{
									alSym("trunc"),
									alSym("i32"),
									[]any{
										alSym("+"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("x"), alSym("i"), 4, 0},
										},
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("y"), alSym("i"), 4, 0},
										},
									},
								},
							},
							[]any{
								alSym("storex"),
								alSym("i32"),
								alSym("d"),
								alSym("i"),
								4,
								4,
								[]any{
									alSym("trunc"),
									alSym("i32"),
									[]any{
										alSym("+"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("x"), alSym("i"), 4, 4},
										},
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("y"), alSym("i"), 4, 4},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 2}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("i"), alSym("n")},
							[]any{
								alSym("storex"),
								alSym("i32"),
								alSym("d"),
								alSym("i"),
								4,
								0,
								[]any{
									alSym("trunc"),
									alSym("i32"),
									[]any{
										alSym("+"),
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("x"), alSym("i"), 4, 0},
										},
										[]any{
											alSym("sext"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i32"), alSym("y"), alSym("i"), 4, 0},
										},
									},
								},
							},
						},
						[]any{alSym("ret")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_i32_vec_add",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wa"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
									0,
								},
								248,
							},
							184,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_i32v", alSym("wa")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
									0,
								},
								248,
							},
							184,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_i32v", alSym("wb")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("na"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
								8,
							},
						},
						[]any{
							alSym("nb"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("na"), alSym("nb")},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_i32add_len"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("na"), 1}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("totb"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{alSym("+"), []any{alSym("+"), 16, []any{alSym("*"), alSym("na"), 4}}, 7},
									-8,
								},
							},
							[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
							[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("pp"),
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 184},
						},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("na")},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("na"), 0},
							[]any{alSym("store"), alSym("i64"), alSym("pp"), []any{alSym("-"), alSym("totb"), 8}, 0},
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_i32_add_lanes",
							[]any{alSym("+"), alSym("p"), 16},
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("a")}, 11},
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("b")}, 11},
							alSym("na"),
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_i32_dot_lanes",
			[]any{
				[]any{alSym("pa"), alSym("i64")},
				[]any{alSym("pb"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
				[]any{alSym("out"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("x"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pa")}},
					[]any{alSym("y"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pb")}},
					[]any{alSym("i"), alSym("i64"), 0},
					[]any{alSym("sh"), alSym("i64"), 0},
					[]any{alSym("sl"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("pr"),
								alSym("i64"),
								[]any{
									alSym("*"),
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("loadx"), alSym("i32"), alSym("x"), alSym("i"), 4, 0},
									},
									[]any{
										alSym("sext"),
										alSym("i64"),
										[]any{alSym("loadx"), alSym("i32"), alSym("y"), alSym("i"), 4, 0},
									},
								},
							},
						},
						[]any{
							alSym("set!"),
							alSym("sh"),
							[]any{alSym("+"), alSym("sh"), []any{alSym("sar"), alSym("pr"), 32}},
						},
						[]any{
							alSym("set!"),
							alSym("sl"),
							[]any{alSym("+"), alSym("sl"), []any{alSym("and"), alSym("pr"), 4294967295}},
						},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("out")}, 0, alSym("sh")},
				[]any{alSym("store"), alSym("i64"), []any{alSym("i64->ptr"), alSym("out")}, 8, alSym("sl")},
				[]any{alSym("ret")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_i32_vec_dot",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wa"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
									0,
								},
								248,
							},
							184,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_i32v", alSym("wa")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 5},
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
									0,
								},
								248,
							},
							184,
						},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_i32v", alSym("wb")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("na"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wa"), 5}},
								8,
							},
						},
						[]any{
							alSym("nb"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wb"), 5}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("na"), alSym("nb")},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("na"), 1}},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("hs"), alSym("ptr"), []any{alSym("alloca"), 16}}},
						[]any{
							alSym("call-void"),
							"rt_w1d_i32_dot_lanes",
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("a")}, 11},
							[]any{alSym("+"), []any{alSym("val->i64"), alSym("b")}, 11},
							alSym("na"),
							[]any{alSym("ptr->i64"), alSym("hs")},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("sh"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("hs"), 0}},
								[]any{alSym("sl"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("hs"), 8}},
								[]any{
									alSym("lo"),
									alSym("i64"),
									[]any{alSym("+"), []any{alSym("shl"), alSym("sh"), 32}, alSym("sl")},
								},
								[]any{
									alSym("hi"),
									alSym("i64"),
									[]any{
										alSym("+"),
										[]any{alSym("sar"), alSym("sh"), 32},
										[]any{alSym("if"), []any{alSym("u<"), alSym("lo"), alSym("sl")}, 1, 0},
									},
								},
							},
							[]any{alSym("tailcall"), "rt_w1d_i128_to_val", alSym("lo"), alSym("hi")},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_u8_vecp",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{alSym("ret"), []any{nil}},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
									0,
								},
								248,
							},
							248,
						},
						[]any{alSym("true")},
						[]any{nil},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_u8_vec_len",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_u8v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("vp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("vp"), 0}, 248},
							248,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_u8v", alSym("w")},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("ret"),
						[]any{
							alSym("fix-word"),
							[]any{alSym("shl"), []any{alSym("load"), alSym("i64"), alSym("vp"), 8}, 3},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_u8_vec_make",
			[]any{[]any{alSym("n_v"), alSym("val")}, []any{alSym("init"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("wn"), alSym("i64"), []any{alSym("val->i64"), alSym("n_v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wn"), 7}, 0},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_num"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("n"), alSym("i64"), []any{alSym("sar"), alSym("wn"), 3}}},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<"), alSym("n"), 0}, []any{alSym(">"), alSym("n"), 268435456}},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_vsz", 268435456},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{alSym("+"), []any{alSym("shr"), alSym("n"), 3}, 1},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("bv"),
								alSym("i8"),
								[]any{alSym("trunc"), alSym("i8"), []any{alSym("call"), "rt_w1d_val_to_u8", alSym("init")}},
							},
							[]any{
								alSym("totb"),
								alSym("i64"),
								[]any{alSym("and"), []any{alSym("+"), []any{alSym("+"), 16, alSym("n")}, 7}, -8},
							},
							[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
							[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
						},
						[]any{
							alSym("store"),
							alSym("i64"),
							alSym("pp"),
							0,
							[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 248},
						},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("n"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("store"), alSym("i64"), alSym("pp"), []any{alSym("-"), alSym("totb"), 8}, 0},
								[]any{
									alSym("memset"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("p"), 16}},
									alSym("bv"),
									alSym("n"),
								},
							},
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_u8_vec_from_list",
			[]any{[]any{alSym("lst"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("cur"), alSym("val"), alSym("lst")}, []any{alSym("n"), alSym("i64"), 0}},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
					},
					[]any{alSym("set!"), alSym("n"), []any{alSym("+"), alSym("n"), 1}},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("n"), 268435456},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("set!"),
						alSym("cur"),
						[]any{
							alSym("load"),
							alSym("val"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
							16,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("val->i64"), alSym("cur")}, 7},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_pair"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("totb"),
							alSym("i64"),
							[]any{alSym("and"), []any{alSym("+"), []any{alSym("+"), 16, alSym("n")}, 7}, -8},
						},
						[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
						[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
						[]any{alSym("c2"), alSym("val"), alSym("lst")},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("store"),
						alSym("i64"),
						alSym("pp"),
						0,
						[]any{alSym("or"), []any{alSym("shl"), alSym("totb"), 8}, 248},
					},
					[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, alSym("n")},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("n"), 0},
						[]any{alSym("store"), alSym("i64"), alSym("pp"), []any{alSym("-"), alSym("totb"), 8}, 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("n")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("cp"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("c2")}, 1}},
								},
								[]any{alSym("el"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 8}},
								[]any{alSym("tl"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 16}},
								[]any{
									alSym("bv"),
									alSym("i8"),
									[]any{alSym("trunc"), alSym("i8"), []any{alSym("call"), "rt_w1d_val_to_u8", alSym("el")}},
								},
							},
							[]any{
								alSym("storex"),
								alSym("i8"),
								[]any{alSym("i64->ptr"), alSym("p")},
								alSym("i"),
								1,
								16,
								alSym("bv"),
							},
							[]any{alSym("set!"), alSym("c2"), alSym("tl")},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
					[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_u8_vec_ref",
			[]any{[]any{alSym("v"), alSym("val")}, []any{alSym("idx"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_u8v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
								248,
							},
							248,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_u8v", alSym("w")},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("n"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 8},
							},
							[]any{
								alSym("i"),
								alSym("i64"),
								[]any{alSym("call"), "rt_w1d_idx_bounds", alSym("idx"), alSym("n")},
							},
							[]any{
								alSym("uv"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{
										alSym("loadx"),
										alSym("i8"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
										alSym("i"),
										1,
										16,
									},
								},
							},
						},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("uv"), 3}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_u8_vec_set",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("idx"), alSym("val")},
				[]any{alSym("val_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_u8v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								0,
							},
							248,
						},
						248,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_u8v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								8,
							},
						},
						[]any{
							alSym("i"),
							alSym("i64"),
							[]any{alSym("call"), "rt_w1d_idx_bounds", alSym("idx"), alSym("n")},
						},
						[]any{
							alSym("bv"),
							alSym("i8"),
							[]any{alSym("trunc"), alSym("i8"), []any{alSym("call"), "rt_w1d_val_to_u8", alSym("val_v")}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{alSym("+"), []any{alSym("shr"), alSym("n"), 6}, 1},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("totb"),
								alSym("i64"),
								[]any{alSym("and"), []any{alSym("+"), []any{alSym("+"), 16, alSym("n")}, 7}, -8},
							},
							[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", alSym("totb")}},
							[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), alSym("p")},
							[]any{alSym("i64->ptr"), alSym("ov")},
							alSym("totb"),
						},
						[]any{
							alSym("storex"),
							alSym("i8"),
							[]any{alSym("i64->ptr"), alSym("p")},
							alSym("i"),
							1,
							16,
							alSym("bv"),
						},
						[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 5}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_fbip_u8_vec_set",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("idx"), alSym("val")},
				[]any{alSym("val_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
				[]any{alSym("tailcall"), "rt_b_u8_vec_set", alSym("v"), alSym("idx"), alSym("val_v")},
			},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_u8v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("!="),
						[]any{
							alSym("and"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								0,
							},
							248,
						},
						248,
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_u8v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("=="),
						[]any{alSym("call"), "rt_w1d_in_nursery", []any{alSym("-"), alSym("w"), 5}},
						0,
					},
					[]any{alSym("tailcall"), "rt_b_u8_vec_set", alSym("v"), alSym("idx"), alSym("val_v")},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("n"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								8,
							},
						},
						[]any{
							alSym("i"),
							alSym("i64"),
							[]any{alSym("call"), "rt_w1d_idx_bounds", alSym("idx"), alSym("n")},
						},
						[]any{
							alSym("bv"),
							alSym("i8"),
							[]any{alSym("trunc"), alSym("i8"), []any{alSym("call"), "rt_w1d_val_to_u8", alSym("val_v")}},
						},
					},
					[]any{
						alSym("storex"),
						alSym("i8"),
						[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
						alSym("i"),
						1,
						16,
						alSym("bv"),
					},
					[]any{alSym("ret"), alSym("v")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_u8_sum_lanes",
			[]any{[]any{alSym("p"), alSym("i64")}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("c"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
					[]any{alSym("nw"), alSym("i64"), []any{alSym("shr"), alSym("n"), 3}},
					[]any{alSym("tot"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym(">"), alSym("nw"), 0},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("blk"),
								alSym("i64"),
								[]any{alSym("if"), []any{alSym("u<"), alSym("nw"), 128}, alSym("nw"), 128},
							},
							[]any{alSym("ln"), alSym("i64"), 0},
						},
						[]any{alSym("set!"), alSym("nw"), []any{alSym("-"), alSym("nw"), alSym("blk")}},
						[]any{
							alSym("while"),
							[]any{alSym(">"), alSym("blk"), 0},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("c"), 0}}},
								[]any{
									alSym("set!"),
									alSym("ln"),
									[]any{
										alSym("+"),
										alSym("ln"),
										[]any{
											alSym("+"),
											[]any{alSym("and"), alSym("w"), 71777214294589695},
											[]any{alSym("and"), []any{alSym("shr"), alSym("w"), 8}, 71777214294589695},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("c"), []any{alSym("ptr+"), alSym("c"), 8}},
							[]any{alSym("set!"), alSym("blk"), []any{alSym("-"), alSym("blk"), 1}},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("l2"),
									alSym("i64"),
									[]any{
										alSym("+"),
										[]any{alSym("and"), alSym("ln"), 281470681808895},
										[]any{alSym("and"), []any{alSym("shr"), alSym("ln"), 16}, 281470681808895},
									},
								},
							},
							[]any{
								alSym("set!"),
								alSym("tot"),
								[]any{
									alSym("+"),
									alSym("tot"),
									[]any{
										alSym("+"),
										[]any{alSym("and"), alSym("l2"), 4294967295},
										[]any{alSym("shr"), alSym("l2"), 32},
									},
								},
							},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("r"), alSym("i64"), []any{alSym("and"), alSym("n"), 7}}},
					[]any{
						alSym("while"),
						[]any{alSym(">"), alSym("r"), 0},
						[]any{
							alSym("set!"),
							alSym("tot"),
							[]any{
								alSym("+"),
								alSym("tot"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("c"), 0}},
							},
						},
						[]any{alSym("set!"), alSym("c"), []any{alSym("ptr+"), alSym("c"), 1}},
						[]any{alSym("set!"), alSym("r"), []any{alSym("-"), alSym("r"), 1}},
					},
				},
				[]any{alSym("ret"), alSym("tot")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_u8_vec_sum",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_u8v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
								248,
							},
							248,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_u8v", alSym("w")},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("n"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 8},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{
								alSym("call-void"),
								"rt_w1d_sb_charge",
								[]any{alSym("+"), []any{alSym("shr"), alSym("n"), 3}, 1},
							},
						},
						[]any{
							alSym("ret"),
							[]any{
								alSym("fix-word"),
								[]any{
									alSym("shl"),
									[]any{
										alSym("call"),
										"rt_w1d_u8_sum_lanes",
										[]any{alSym("+"), []any{alSym("val->i64"), alSym("v")}, 11},
										alSym("n"),
									},
									3,
								},
							},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_u8_vec_find",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("bv"), alSym("val")},
				[]any{alSym("start"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("bv")}},
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("start")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
						[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 0},
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					},
					[]any{alSym("tailcall"), "rt_w1d_u8_vec_find_full", alSym("v"), alSym("bv"), alSym("start")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}},
						[]any{alSym("target"), alSym("i64"), []any{alSym("sar"), alSym("wb"), 3}},
						[]any{alSym("si"), alSym("i64"), []any{alSym("sar"), alSym("ws"), 3}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{
								alSym("!="),
								[]any{
									alSym("and"),
									[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
									248,
								},
								248,
							},
							[]any{alSym("u>"), alSym("target"), 255},
						},
						[]any{alSym("tailcall"), "rt_w1d_u8_vec_find_full", alSym("v"), alSym("bv"), alSym("start")},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("n"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 8},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("<"), alSym("si"), 0},
								[]any{alSym(">"), alSym("si"), alSym("n")},
							},
							[]any{alSym("tailcall"), "rt_w1d_u8_vec_find_full", alSym("v"), alSym("bv"), alSym("start")},
						},
						[]any{
							alSym("tailcall"),
							"rt_w1d_find_byte_words",
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ov"), 16}},
							alSym("si"),
							alSym("n"),
							alSym("target"),
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_u8_vec_find_full",
			[]any{
				[]any{alSym("v"), alSym("val")},
				[]any{alSym("bv"), alSym("val")},
				[]any{alSym("start"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("w"), 7}, 5},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_u8v", alSym("w")},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ov"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{
								alSym("and"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ov")}, 0},
								248,
							},
							248,
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_u8v", alSym("w")},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("target"), alSym("i64"), []any{alSym("call"), "rt_w1d_val_to_u8", alSym("bv")}},
							[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("start")}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 0},
							[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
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
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}},
										8,
									},
								},
								[]any{alSym("si"), alSym("i64"), []any{alSym("sar"), alSym("ws"), 3}},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("<"), alSym("si"), 0},
									[]any{alSym(">"), alSym("si"), alSym("n")},
								},
								[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{
									alSym("call-void"),
									"rt_w1d_sb_charge",
									[]any{alSym("+"), []any{alSym("shr"), []any{alSym("-"), alSym("n"), alSym("si")}, 3}, 1},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("idx"),
										alSym("i64"),
										[]any{
											alSym("call"),
											"rt_w1d_find_byte_raw",
											[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("v")}, 5}, 16},
											alSym("n"),
											alSym("si"),
											alSym("target"),
										},
									},
								},
								[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("idx"), 3}}},
							},
						},
					},
				},
			},
		},
	})
}

// Returns Wave 1 Data raw byte-buffer routines for little-endian integer packing/patching,
// word-at-a-time byte scanning, whitespace/atom skipping, and binary file output.
func xaAirRtW1dBytesRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_b_bytes_byte",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}},
					[]any{
						alSym("n"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("w"), 7}, 0},
							[]any{alSym("sar"), alSym("w"), 3},
							[]any{alSym("call"), "rt_w1d_val_to_u64", alSym("x")},
						},
					},
					[]any{alSym("b"), alSym("i64"), []any{alSym("and"), alSym("n"), 255}},
					[]any{
						alSym("tbl"),
						alSym("i64"),
						[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_byte_strs"}},
					},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("i64->val"),
						[]any{alSym("or"), []any{alSym("+"), alSym("tbl"), []any{alSym("*"), alSym("b"), 24}}, 2},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_u32",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}},
					[]any{
						alSym("v"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("w"), 7}, 0},
							[]any{alSym("sar"), alSym("w"), 3},
							[]any{alSym("call"), "rt_w1d_val_to_u64", alSym("x")},
						},
					},
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", 24}},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
				},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 0, 6160},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, 4},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("pp"),
					16,
					[]any{alSym("and"), alSym("v"), 4294967295},
				},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 2}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_u64",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}},
					[]any{
						alSym("v"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("and"), alSym("w"), 7}, 0},
							[]any{alSym("sar"), alSym("w"), 3},
							[]any{alSym("call"), "rt_w1d_val_to_u64", alSym("x")},
						},
					},
					[]any{alSym("p"), alSym("i64"), []any{alSym("call"), "rt_alloc", 32}},
					[]any{alSym("pp"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
				},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 0, 8208},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 8, 8},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 16, alSym("v")},
				[]any{alSym("store"), alSym("i64"), alSym("pp"), 24, 0},
				[]any{alSym("ret"), []any{alSym("i64->val"), []any{alSym("or"), alSym("p"), 2}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_concat",
			[]any{[]any{alSym("lst"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("tailcall"), "rt_b_string_join", alSym("lst"), []any{alSym("data"), "rt_d_empty"}},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_u32_at",
			[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("off"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("off")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wo"), 7}, 0},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("o"), alSym("i64"), []any{alSym("sar"), alSym("wo"), 3}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("o"), 0},
							[]any{alSym(">="), alSym("o"), alSym("slen")},
							[]any{alSym("<"), []any{alSym("-"), alSym("slen"), alSym("o")}, 4},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("u"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i32"),
										[]any{
											alSym("i64->ptr"),
											[]any{alSym("+"), []any{alSym("-"), alSym("ws"), 2}, []any{alSym("+"), 16, alSym("o")}},
										},
										0,
									},
								},
							},
						},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("u"), 3}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_u64_at",
			[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("off"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("off")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wo"), 7}, 0},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("o"), alSym("i64"), []any{alSym("sar"), alSym("wo"), 3}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("o"), 0},
							[]any{alSym(">="), alSym("o"), alSym("slen")},
							[]any{alSym("<"), []any{alSym("-"), alSym("slen"), alSym("o")}, 8},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("u"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{
										alSym("i64->ptr"),
										[]any{alSym("+"), []any{alSym("-"), alSym("ws"), 2}, []any{alSym("+"), 16, alSym("o")}},
									},
									0,
								},
							},
						},
						[]any{alSym("tailcall"), "rt_w1d_u64_to_val", alSym("u")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_i64_at",
			[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("off"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("off")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wo"), 7}, 0},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("o"), alSym("i64"), []any{alSym("sar"), alSym("wo"), 3}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("o"), 0},
							[]any{alSym(">="), alSym("o"), alSym("slen")},
							[]any{alSym("<"), []any{alSym("-"), alSym("slen"), alSym("o")}, 8},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("v"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{
										alSym("i64->ptr"),
										[]any{alSym("+"), []any{alSym("-"), alSym("ws"), 2}, []any{alSym("+"), 16, alSym("o")}},
									},
									0,
								},
							},
						},
						[]any{alSym("tailcall"), "rt_w1d_i64_to_val", alSym("v")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_patch_u32",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("off"), alSym("val")},
				[]any{alSym("val_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wo"), alSym("i64"), []any{alSym("val->i64"), alSym("off")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wo"), 7}, 0},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("o"), alSym("i64"), []any{alSym("sar"), alSym("wo"), 3}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("<"), alSym("o"), 0},
							[]any{alSym(">="), alSym("o"), alSym("slen")},
							[]any{alSym(">"), []any{alSym("+"), alSym("o"), 4}, alSym("slen")},
						},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("call-void"),
						"rt_w1d_sb_charge",
						[]any{alSym("+"), 1, []any{alSym("shr"), alSym("slen"), 6}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("wv"), alSym("i64"), []any{alSym("val->i64"), alSym("val_v")}},
							[]any{
								alSym("uv"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("and"), alSym("wv"), 7}, 0},
									[]any{alSym("sar"), alSym("wv"), 3},
									[]any{alSym("call"), "rt_w1d_val_to_u64", alSym("val_v")},
								},
							},
							[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("slen")}},
							[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}},
							[]any{alSym("os"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}},
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}},
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("os"), 16}},
							alSym("slen"),
						},
						[]any{
							alSym("store"),
							alSym("i32"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("oo"), 16}, alSym("o")}},
							0,
							[]any{alSym("trunc"), alSym("i32"), alSym("uv")},
						},
						[]any{alSym("ret"), alSym("out")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_find_byte_words",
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
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym(">="), []any{alSym("-"), alSym("slen"), alSym("start")}, 64},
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
						[]any{
							alSym("tailcall"),
							"rt_w1x_find_byte_avx",
							alSym("sp"),
							alSym("start"),
							alSym("slen"),
							alSym("target"),
						},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1x_find_byte_sse",
						alSym("sp"),
						alSym("start"),
						alSym("slen"),
						alSym("target"),
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("if"),
						[]any{alSym(">="), []any{alSym("-"), alSym("slen"), alSym("start")}, 16},
						[]any{
							alSym("tailcall"),
							"rt_w1x_find_byte_sse",
							alSym("sp"),
							alSym("start"),
							alSym("slen"),
							alSym("target"),
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("pos"), alSym("i64"), alSym("start")},
							[]any{alSym("lim"), alSym("i64"), []any{alSym("-"), alSym("slen"), 8}},
							[]any{alSym("ones"), alSym("i64"), 72340172838076673},
							[]any{alSym("highs"), alSym("i64"), -9187201950435737472},
							[]any{alSym("pat"), alSym("i64"), []any{alSym("*"), alSym("target"), alSym("ones")}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<="), alSym("pos"), alSym("lim")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("x"),
										alSym("i64"),
										[]any{alSym("xor"), []any{alSym("load"), alSym("i64"), alSym("sp"), alSym("pos")}, alSym("pat")},
									},
									[]any{
										alSym("hz"),
										alSym("i64"),
										[]any{
											alSym("and"),
											[]any{
												alSym("and"),
												[]any{alSym("-"), alSym("x"), alSym("ones")},
												[]any{alSym("xor"), alSym("x"), -1},
											},
											alSym("highs"),
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("hz"), 0},
									[]any{
										alSym("ret"),
										[]any{
											alSym("fix-word"),
											[]any{
												alSym("shl"),
												[]any{alSym("+"), alSym("pos"), []any{alSym("shr"), []any{alSym("ctz"), alSym("hz")}, 3}},
												3,
											},
										},
									},
								},
								[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 8}},
							},
						},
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
					alSym("portable"),
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("pos"), alSym("i64"), alSym("start")},
							[]any{alSym("lim"), alSym("i64"), []any{alSym("-"), alSym("slen"), 8}},
							[]any{alSym("ones"), alSym("i64"), 72340172838076673},
							[]any{alSym("highs"), alSym("i64"), -9187201950435737472},
							[]any{alSym("pat"), alSym("i64"), []any{alSym("*"), alSym("target"), alSym("ones")}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<="), alSym("pos"), alSym("lim")},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("x"),
										alSym("i64"),
										[]any{alSym("xor"), []any{alSym("load"), alSym("i64"), alSym("sp"), alSym("pos")}, alSym("pat")},
									},
									[]any{
										alSym("hz"),
										alSym("i64"),
										[]any{
											alSym("and"),
											[]any{
												alSym("and"),
												[]any{alSym("-"), alSym("x"), alSym("ones")},
												[]any{alSym("xor"), alSym("x"), -1},
											},
											alSym("highs"),
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("hz"), 0},
									[]any{
										alSym("ret"),
										[]any{
											alSym("fix-word"),
											[]any{
												alSym("shl"),
												[]any{alSym("+"), alSym("pos"), []any{alSym("shr"), []any{alSym("ctz"), alSym("hz")}, 3}},
												3,
											},
										},
									},
								},
								[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 8}},
							},
						},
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
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_find_byte",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("start"), alSym("val")},
				[]any{alSym("byte_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wstart"), alSym("i64"), []any{alSym("val->i64"), alSym("start")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("byte_v")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
						[]any{alSym("!="), []any{alSym("and"), alSym("wstart"), 7}, 0},
						[]any{alSym("<"), alSym("wstart"), 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 0},
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1d_bytes_find_byte_full",
						alSym("s"),
						alSym("start"),
						alSym("byte_v"),
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("pos"), alSym("i64"), []any{alSym("sar"), alSym("wstart"), 3}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
								8,
							},
						},
						[]any{
							alSym("target"),
							alSym("i64"),
							[]any{alSym("and"), []any{alSym("sar"), alSym("wb"), 3}, 255},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("pos"), alSym("slen")},
						[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), alSym("ws")},
									[]any{alSym("+"), alSym("pos"), 14},
								},
							},
							alSym("target"),
						},
						[]any{alSym("ret"), alSym("start")},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1d_find_byte_words",
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), 14}},
						[]any{alSym("+"), alSym("pos"), 1},
						alSym("slen"),
						alSym("target"),
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_skip_ws",
			[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("start"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wstart"), alSym("i64"), []any{alSym("val->i64"), alSym("start")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
						[]any{alSym("!="), []any{alSym("and"), alSym("wstart"), 7}, 0},
						[]any{alSym("<"), alSym("wstart"), 0},
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					},
					[]any{alSym("tailcall"), "rt_w1d_bytes_skip_ws_full", alSym("s"), alSym("start")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("pos"), alSym("i64"), []any{alSym("sar"), alSym("wstart"), 3}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("pos"), alSym("slen")},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("=="),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i8"),
									[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_lut_ws"}}},
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i8"),
											[]any{alSym("i64->ptr"), alSym("ws")},
											[]any{alSym("+"), alSym("pos"), 14},
										},
									},
								},
							},
							0,
						},
						[]any{alSym("ret"), alSym("start")},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1d_skip_ws_rest",
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), 14}},
						[]any{alSym("+"), alSym("pos"), 1},
						alSym("slen"),
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_skip_ws_rest",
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
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym(">="), []any{alSym("-"), alSym("slen"), alSym("pos")}, 32},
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
						[]any{alSym("tailcall"), "rt_w1x_skip_ws_avx", alSym("sp"), alSym("pos"), alSym("slen")},
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("if"),
						[]any{alSym(">="), []any{alSym("-"), alSym("slen"), alSym("pos")}, 16},
						[]any{alSym("tailcall"), "rt_w1x_skip_ws_avx", alSym("sp"), alSym("pos"), alSym("slen")},
					},
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("lut"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_lut_ws"}}},
					},
					[]any{alSym("lim8"), alSym("i64"), []any{alSym("-"), alSym("slen"), 7}},
					[]any{alSym("lim4"), alSym("i64"), []any{alSym("-"), alSym("slen"), 3}},
				},
				[]any{
					alSym("while"),
					[]any{
						alSym("and"),
						[]any{alSym("<"), alSym("pos"), alSym("lim8")},
						[]any{
							alSym("=="),
							[]any{alSym("load"), alSym("i64"), alSym("sp"), alSym("pos")},
							2314885530818453536,
						},
					},
					[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 8}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("pos"), alSym("lim4")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("c0"),
								alSym("i64"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c0")}},
								0,
							},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("c1"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), alSym("sp"), []any{alSym("+"), alSym("pos"), 1}},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c1")}},
								0,
							},
							[]any{
								alSym("ret"),
								[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("+"), alSym("pos"), 1}, 3}},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("c2"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), alSym("sp"), []any{alSym("+"), alSym("pos"), 2}},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c2")}},
								0,
							},
							[]any{
								alSym("ret"),
								[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("+"), alSym("pos"), 2}, 3}},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("c3"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), alSym("sp"), []any{alSym("+"), alSym("pos"), 3}},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c3")}},
								0,
							},
							[]any{
								alSym("ret"),
								[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("+"), alSym("pos"), 3}, 3}},
							},
						},
					},
					[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 4}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("pos"), alSym("slen")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("c"),
								alSym("i64"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c")}},
								0,
							},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
						},
					},
					[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
				},
				[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_scan_atom",
			[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("start"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wstart"), alSym("i64"), []any{alSym("val->i64"), alSym("start")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
						[]any{alSym("!="), []any{alSym("and"), alSym("wstart"), 7}, 0},
						[]any{alSym("<"), alSym("wstart"), 0},
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					},
					[]any{alSym("tailcall"), "rt_w1d_bytes_scan_atom_full", alSym("s"), alSym("start")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("pos"), alSym("i64"), []any{alSym("sar"), alSym("wstart"), 3}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("pos"), alSym("slen")},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
					},
					[]any{
						alSym("tailcall"),
						"rt_w1d_scan_atom_rest",
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ws"), 14}},
						alSym("pos"),
						alSym("slen"),
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_scan_atom_rest",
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
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym(">="), []any{alSym("-"), alSym("slen"), alSym("pos")}, 32},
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
						[]any{alSym("tailcall"), "rt_w1x_scan_atom_avx", alSym("sp"), alSym("pos"), alSym("slen")},
					},
				},
				[]any{
					alSym("aarch64"),
					[]any{
						alSym("if"),
						[]any{alSym(">="), []any{alSym("-"), alSym("slen"), alSym("pos")}, 16},
						[]any{alSym("tailcall"), "rt_w1x_scan_atom_avx", alSym("sp"), alSym("pos"), alSym("slen")},
					},
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("lut"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_lut_delim"}}},
					},
					[]any{alSym("lim4"), alSym("i64"), []any{alSym("-"), alSym("slen"), 3}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("pos"), alSym("lim4")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("c0"),
								alSym("i64"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c0")}},
								0,
							},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("c1"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), alSym("sp"), []any{alSym("+"), alSym("pos"), 1}},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c1")}},
								0,
							},
							[]any{
								alSym("ret"),
								[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("+"), alSym("pos"), 1}, 3}},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("c2"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), alSym("sp"), []any{alSym("+"), alSym("pos"), 2}},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c2")}},
								0,
							},
							[]any{
								alSym("ret"),
								[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("+"), alSym("pos"), 2}, 3}},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("c3"),
								alSym("i64"),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), alSym("sp"), []any{alSym("+"), alSym("pos"), 3}},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c3")}},
								0,
							},
							[]any{
								alSym("ret"),
								[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("+"), alSym("pos"), 3}, 3}},
							},
						},
					},
					[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 4}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("pos"), alSym("slen")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("c"),
								alSym("i64"),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("!="),
								[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c")}},
								0,
							},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
						},
					},
					[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
				},
				[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_bytes_find_byte_full",
			[]any{
				[]any{alSym("s"), alSym("val")},
				[]any{alSym("start"), alSym("val")},
				[]any{alSym("byte_v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wstart"), alSym("i64"), []any{alSym("val->i64"), alSym("start")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("byte_v")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wstart"), 7}, 0},
						[]any{alSym("!="), []any{alSym("and"), alSym("wb"), 7}, 0},
					},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("pos"), alSym("i64"), []any{alSym("sar"), alSym("wstart"), 3}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
								8,
							},
						},
						[]any{
							alSym("target"),
							alSym("i64"),
							[]any{alSym("and"), []any{alSym("sar"), alSym("wb"), 3}, 255},
						},
					},
					[]any{alSym("if"), []any{alSym("<"), alSym("pos"), 0}, []any{alSym("set!"), alSym("pos"), 0}},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("pos"), alSym("slen")},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
							[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("-"), alSym("ws"), 2}, 16}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
									[]any{
										alSym("f"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 328}},
											0,
										},
									},
									[]any{alSym("start_pos"), alSym("i64"), alSym("pos")},
									[]any{alSym("lim"), alSym("i64"), alSym("slen")},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<="), alSym("f"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
										[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("<="), alSym("f"), 1048576},
										[]any{
											alSym("<"),
											[]any{alSym("+"), alSym("start_pos"), []any{alSym("shl"), alSym("f"), 6}},
											alSym("slen"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("lim"),
										[]any{alSym("+"), alSym("start_pos"), []any{alSym("shl"), alSym("f"), 6}},
									},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("pos"), alSym("lim")},
									[]any{
										alSym("if"),
										[]any{
											alSym("=="),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
											alSym("target"),
										},
										[]any{
											alSym("progn"),
											[]any{
												alSym("call-void"),
												"rt_w1d_sb_charge",
												[]any{
													alSym("+"),
													1,
													[]any{alSym("shr"), []any{alSym("-"), alSym("pos"), alSym("start_pos")}, 6},
												},
											},
											[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
										},
									},
									[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("lim"), alSym("slen")},
									[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("f"), 1}},
									[]any{
										alSym("call-void"),
										"rt_w1d_sb_charge",
										[]any{
											alSym("+"),
											1,
											[]any{alSym("shr"), []any{alSym("-"), alSym("slen"), alSym("start_pos")}, 6},
										},
									},
								},
								[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
							},
						},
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
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("pos"), alSym("slen")},
							[]any{alSym("ret"), []any{alSym("i64->val"), -8}},
						},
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
						[]any{
							alSym("if"),
							[]any{alSym("<="), alSym("pos"), []any{alSym("-"), alSym("slen"), 16}},
							[]any{
								alSym("tailcall"),
								"rt_w1d_find_byte_words",
								alSym("sp"),
								alSym("pos"),
								alSym("slen"),
								alSym("target"),
							},
						},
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
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_bytes_skip_ws_full",
			[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("start"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wstart"), alSym("i64"), []any{alSym("val->i64"), alSym("start")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wstart"), 7}, 0},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("pos"), alSym("i64"), []any{alSym("sar"), alSym("wstart"), 3}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
								8,
							},
						},
					},
					[]any{alSym("if"), []any{alSym("<"), alSym("pos"), 0}, []any{alSym("set!"), alSym("pos"), 0}},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("pos"), alSym("slen")},
						[]any{
							alSym("progn"),
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
							},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("-"), alSym("ws"), 2}, 16}},
							},
							[]any{
								alSym("lut"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_lut_ws"}}},
							},
							[]any{alSym("lim8"), alSym("i64"), []any{alSym("-"), alSym("slen"), 7}},
							[]any{alSym("lim4"), alSym("i64"), []any{alSym("-"), alSym("slen"), 3}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
									[]any{
										alSym("f"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 328}},
											0,
										},
									},
									[]any{alSym("start_pos"), alSym("i64"), alSym("pos")},
									[]any{alSym("lim"), alSym("i64"), alSym("slen")},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<="), alSym("f"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
										[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("<="), alSym("f"), 1048576},
										[]any{
											alSym("<"),
											[]any{alSym("+"), alSym("start_pos"), []any{alSym("shl"), alSym("f"), 6}},
											alSym("slen"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("lim"),
										[]any{alSym("+"), alSym("start_pos"), []any{alSym("shl"), alSym("f"), 6}},
									},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("pos"), alSym("lim")},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("c"),
												alSym("i64"),
												[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("=="),
												[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c")}},
												0,
											},
											[]any{
												alSym("progn"),
												[]any{
													alSym("call-void"),
													"rt_w1d_sb_charge",
													[]any{
														alSym("+"),
														1,
														[]any{alSym("shr"), []any{alSym("-"), alSym("pos"), alSym("start_pos")}, 6},
													},
												},
												[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
											},
										},
									},
									[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("lim"), alSym("slen")},
									[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("f"), 1}},
									[]any{
										alSym("call-void"),
										"rt_w1d_sb_charge",
										[]any{
											alSym("+"),
											1,
											[]any{alSym("shr"), []any{alSym("-"), alSym("slen"), alSym("start_pos")}, 6},
										},
									},
								},
								[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("=="),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{
										alSym("load"),
										alSym("i8"),
										alSym("lut"),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
									},
								},
								0,
							},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
						},
						[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
						[]any{
							alSym("while"),
							[]any{
								alSym("and"),
								[]any{alSym("<"), alSym("pos"), alSym("lim8")},
								[]any{
									alSym("=="),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{
											alSym("i64->ptr"),
											[]any{alSym("+"), []any{alSym("-"), alSym("ws"), 2}, []any{alSym("+"), 16, alSym("pos")}},
										},
										0,
									},
									2314885530818453536,
								},
							},
							[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 8}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("pos"), alSym("lim4")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("c0"),
										alSym("i64"),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c0")}},
										0,
									},
									[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("c1"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), alSym("sp"), []any{alSym("+"), alSym("pos"), 1}},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c1")}},
										0,
									},
									[]any{
										alSym("ret"),
										[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("+"), alSym("pos"), 1}, 3}},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("c2"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), alSym("sp"), []any{alSym("+"), alSym("pos"), 2}},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c2")}},
										0,
									},
									[]any{
										alSym("ret"),
										[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("+"), alSym("pos"), 2}, 3}},
									},
								},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("c3"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), alSym("sp"), []any{alSym("+"), alSym("pos"), 3}},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c3")}},
										0,
									},
									[]any{
										alSym("ret"),
										[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("+"), alSym("pos"), 3}, 3}},
									},
								},
							},
							[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 4}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("pos"), alSym("slen")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("c"),
										alSym("i64"),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("=="),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c")}},
										0,
									},
									[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
								},
							},
							[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
						},
						[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_bytes_scan_atom_full",
			[]any{[]any{alSym("s"), alSym("val")}, []any{alSym("start"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}},
					[]any{alSym("wstart"), alSym("i64"), []any{alSym("val->i64"), alSym("start")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("wstart"), 7}, 0},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("pos"), alSym("i64"), []any{alSym("sar"), alSym("wstart"), 3}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
								8,
							},
						},
					},
					[]any{alSym("if"), []any{alSym("<"), alSym("pos"), 0}, []any{alSym("set!"), alSym("pos"), 0}},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("pos"), alSym("slen")},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("-"), alSym("ws"), 2}, 16}},
							},
							[]any{
								alSym("lut"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_lut_delim"}}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
							[]any{
								alSym("let*"),
								[]any{
									[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
									[]any{
										alSym("f"),
										alSym("i64"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 328}},
											0,
										},
									},
									[]any{alSym("start_pos"), alSym("i64"), alSym("pos")},
									[]any{alSym("lim"), alSym("i64"), alSym("slen")},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<="), alSym("f"), 0},
									[]any{
										alSym("progn"),
										[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
										[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{alSym("<="), alSym("f"), 1048576},
										[]any{
											alSym("<"),
											[]any{alSym("+"), alSym("start_pos"), []any{alSym("shl"), alSym("f"), 6}},
											alSym("slen"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("lim"),
										[]any{alSym("+"), alSym("start_pos"), []any{alSym("shl"), alSym("f"), 6}},
									},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("pos"), alSym("lim")},
									[]any{
										alSym("let"),
										[]any{
											[]any{
												alSym("c"),
												alSym("i64"),
												[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("!="),
												[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c")}},
												0,
											},
											[]any{
												alSym("progn"),
												[]any{
													alSym("call-void"),
													"rt_w1d_sb_charge",
													[]any{
														alSym("+"),
														1,
														[]any{alSym("shr"), []any{alSym("-"), alSym("pos"), alSym("start_pos")}, 6},
													},
												},
												[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
											},
										},
									},
									[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("lim"), alSym("slen")},
									[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("f"), 1}},
									[]any{
										alSym("call-void"),
										"rt_w1d_sb_charge",
										[]any{
											alSym("+"),
											1,
											[]any{alSym("shr"), []any{alSym("-"), alSym("slen"), alSym("start_pos")}, 6},
										},
									},
								},
								[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("lim4"), alSym("i64"), []any{alSym("-"), alSym("slen"), 3}}},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("pos"), alSym("lim4")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("c0"),
											alSym("i64"),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("!="),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c0")}},
											0,
										},
										[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("c1"),
											alSym("i64"),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i8"), alSym("sp"), []any{alSym("+"), alSym("pos"), 1}},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("!="),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c1")}},
											0,
										},
										[]any{
											alSym("ret"),
											[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("+"), alSym("pos"), 1}, 3}},
										},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("c2"),
											alSym("i64"),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i8"), alSym("sp"), []any{alSym("+"), alSym("pos"), 2}},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("!="),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c2")}},
											0,
										},
										[]any{
											alSym("ret"),
											[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("+"), alSym("pos"), 2}, 3}},
										},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("c3"),
											alSym("i64"),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i8"), alSym("sp"), []any{alSym("+"), alSym("pos"), 3}},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("!="),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c3")}},
											0,
										},
										[]any{
											alSym("ret"),
											[]any{alSym("fix-word"), []any{alSym("shl"), []any{alSym("+"), alSym("pos"), 3}, 3}},
										},
									},
								},
								[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 4}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("pos"), alSym("slen")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("c"),
											alSym("i64"),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("sp"), alSym("pos")}},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("!="),
											[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("lut"), alSym("c")}},
											0,
										},
										[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("pos"), 3}}},
									},
								},
								[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 1}},
							},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_bytes_write_file",
			[]any{
				[]any{alSym("data_v"), alSym("val")},
				[]any{alSym("path"), alSym("val")},
				[]any{alSym("mode"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("call-void"), "rt_sb_chk_cap", 4},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("sb"), alSym("i64"), []any{alSym("tc-load"), alSym("sandbox")}}},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("wp"), alSym("i64"), []any{alSym("val->i64"), alSym("path")}},
						[]any{alSym("wd"), alSym("i64"), []any{alSym("val->i64"), alSym("data_v")}},
						[]any{alSym("wm"), alSym("i64"), []any{alSym("val->i64"), alSym("mode")}},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("!="), []any{alSym("and"), alSym("wp"), 7}, 2},
							[]any{alSym("!="), []any{alSym("and"), alSym("wd"), 7}, 2},
						},
						[]any{
							alSym("progn"),
							[]any{alSym("call-void"), "rt_err_not_str"},
							[]any{alSym("ret"), []any{nil}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wm"), 7}, 0},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_prim_oob"}, []any{alSym("ret"), []any{nil}}},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("plen"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wp"), 2}},
									8,
								},
							},
							[]any{alSym("pbuf"), alSym("i64"), []any{alSym("+"), []any{alSym("-"), alSym("wp"), 2}, 16}},
							[]any{alSym("i"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), alSym("plen")},
							[]any{
								alSym("if"),
								[]any{
									alSym("=="),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("pbuf")}, alSym("i")},
									},
									0,
								},
								[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_nul"}, []any{alSym("ret"), []any{nil}}},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("m"), alSym("i64"), []any{alSym("and"), []any{alSym("sar"), alSym("wm"), 3}, 4095}},
								[]any{
									alSym("oflags"),
									alSym("i64"),
									[]any{alSym("if"), []any{alSym("=="), alSym("sb"), 2}, 526913, 524865},
								},
								[]any{
									alSym("fd"),
									alSym("i64"),
									[]any{alSym("sys"), alSym("openat"), -100, alSym("pbuf"), alSym("oflags"), alSym("m")},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("fd"), 0},
								[]any{alSym("progn"), []any{alSym("call-void"), "rt_err_io"}, []any{alSym("ret"), []any{nil}}},
							},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}}},
								[]any{
									alSym("store"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
									0,
									[]any{alSym("+"), alSym("fd"), 1},
								},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sb"), 2},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("st"), alSym("ptr"), []any{alSym("alloca"), 48}},
											[]any{
												alSym("src"),
												alSym("i64"),
												[]any{alSym("call"), "rt_w1s_stat_fd", alSym("fd"), alSym("st")},
											},
											[]any{
												alSym("st_mode"),
												alSym("i64"),
												[]any{
													alSym("if"),
													[]any{alSym("<"), alSym("src"), 0},
													0,
													[]any{alSym("load"), alSym("i64"), alSym("st"), 0},
												},
											},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("or"),
												[]any{alSym("<"), alSym("src"), 0},
												[]any{alSym("!="), []any{alSym("and"), alSym("st_mode"), 61440}, 32768},
											},
											[]any{
												alSym("progn"),
												[]any{
													alSym("store"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
													0,
													0,
												},
												[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
												[]any{alSym("call-void"), "rt_err_io"},
												[]any{alSym("ret"), []any{nil}},
											},
										},
									},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("dlen"),
											alSym("i64"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wd"), 2}},
												8,
											},
										},
										[]any{alSym("dbuf"), alSym("i64"), []any{alSym("+"), []any{alSym("-"), alSym("wd"), 2}, 16}},
										[]any{alSym("off"), alSym("i64"), 0},
									},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("off"), alSym("dlen")},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("rc"),
													alSym("i64"),
													[]any{
														alSym("sys"),
														alSym("write"),
														alSym("fd"),
														[]any{alSym("+"), alSym("dbuf"), alSym("off")},
														[]any{alSym("-"), alSym("dlen"), alSym("off")},
													},
												},
											},
											[]any{alSym("if"), []any{alSym("=="), alSym("rc"), -4}, []any{alSym("continue")}},
											[]any{
												alSym("if"),
												[]any{alSym("<="), alSym("rc"), 0},
												[]any{
													alSym("progn"),
													[]any{
														alSym("store"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
														0,
														0,
													},
													[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
													[]any{alSym("call-void"), "rt_err_io"},
													[]any{alSym("ret"), []any{nil}},
												},
											},
											[]any{alSym("set!"), alSym("off"), []any{alSym("+"), alSym("off"), alSym("rc")}},
										},
									},
									[]any{alSym("sys-void"), alSym("fchmod"), alSym("fd"), alSym("m")},
									[]any{
										alSym("store"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 65520}},
										0,
										0,
									},
									[]any{alSym("sys-void"), alSym("close"), alSym("fd")},
									[]any{alSym("ret"), []any{alSym("true")}},
								},
							},
						},
					},
				},
			},
		},
	}
}

// Returns Wave 1 Data streaming SHA-256 (init, block compression, update, final) and HMAC-SHA256 routines.
func xaAirRtW1dCryptoRoutines() any {
	return alCons(xaAirRtW1dSha256BlockRoutine(), []any{
		[]any{
			alSym("routine"),
			"rt_w1d_sha256_block",
			[]any{[]any{alSym("st"), alSym("ptr")}, []any{alSym("blk"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{
					alSym("!="),
					[]any{
						alSym("load"),
						alSym("i64"),
						[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_sha_ni"}},
						0,
					},
					0,
				},
				[]any{alSym("tailcall"), "rt_sha256_blocks_shani", alSym("st"), alSym("blk"), 1},
				[]any{alSym("tailcall"), "rt_w1d_sha256_block_scalar", alSym("st"), alSym("blk")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sha_init",
			[]any{[]any{alSym("st"), alSym("ptr")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("memcpy"),
				alSym("st"),
				[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_sha_h0"}}},
				32,
			},
			[]any{alSym("store"), alSym("i64"), alSym("st"), 32, 0},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sha_update",
			[]any{
				[]any{alSym("st"), alSym("ptr")},
				[]any{alSym("buf"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("tot0"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 32}},
					[]any{alSym("fill"), alSym("i64"), []any{alSym("and"), alSym("tot0"), 63}},
					[]any{alSym("pos"), alSym("i64"), 0},
					[]any{alSym("sbuf"), alSym("i64"), []any{alSym("+"), []any{alSym("ptr->i64"), alSym("st")}, 40}},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("st"),
					32,
					[]any{alSym("+"), alSym("tot0"), alSym("n")},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym(">"), alSym("fill"), 0},
						[]any{alSym(">="), []any{alSym("+"), alSym("fill"), alSym("n")}, 64},
					},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("need"), alSym("i64"), []any{alSym("-"), 64, alSym("fill")}}},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sbuf"), alSym("fill")}},
							[]any{alSym("i64->ptr"), alSym("buf")},
							alSym("need"),
						},
						[]any{alSym("call-void"), "rt_w1d_sha256_block", alSym("st"), alSym("sbuf")},
						[]any{alSym("set!"), alSym("pos"), alSym("need")},
						[]any{alSym("set!"), alSym("fill"), 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("n"), alSym("pos")},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("rem_b"),
								alSym("i64"),
								[]any{alSym("shr"), []any{alSym("-"), alSym("n"), alSym("pos")}, 6},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("rem_b"), 0},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("end_p"),
										alSym("i64"),
										[]any{alSym("+"), alSym("pos"), []any{alSym("shl"), alSym("rem_b"), 6}},
									},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("!="),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_sha_ni"}},
											0,
										},
										0,
									},
									[]any{
										alSym("progn"),
										[]any{
											alSym("call-void"),
											"rt_sha256_blocks_shani",
											alSym("st"),
											[]any{alSym("+"), alSym("buf"), alSym("pos")},
											alSym("rem_b"),
										},
										[]any{alSym("set!"), alSym("pos"), alSym("end_p")},
									},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("pos"), alSym("end_p")},
										[]any{
											alSym("call-void"),
											"rt_w1d_sha256_block_scalar",
											alSym("st"),
											[]any{alSym("+"), alSym("buf"), alSym("pos")},
										},
										[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 64}},
									},
								},
							},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("n"), alSym("pos")}}},
					[]any{
						alSym("if"),
						[]any{alSym(">"), alSym("rem"), 0},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sbuf"), alSym("fill")}},
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("buf"), alSym("pos")}},
							alSym("rem"),
						},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sha_final",
			[]any{[]any{alSym("st"), alSym("ptr")}, []any{alSym("out32"), alSym("i64")}},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("tot"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("st"), 32}},
					[]any{alSym("fill"), alSym("i64"), []any{alSym("and"), alSym("tot"), 63}},
					[]any{alSym("sbuf"), alSym("i64"), []any{alSym("+"), []any{alSym("ptr->i64"), alSym("st")}, 40}},
					[]any{alSym("sptr"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("sbuf")}},
				},
				[]any{
					alSym("store"),
					alSym("i8"),
					alSym("sptr"),
					alSym("fill"),
					[]any{alSym("trunc"), alSym("i8"), 128},
				},
				[]any{alSym("set!"), alSym("fill"), []any{alSym("+"), alSym("fill"), 1}},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("fill"), 56},
					[]any{
						alSym("progn"),
						[]any{
							alSym("if"),
							[]any{alSym("<"), alSym("fill"), 64},
							[]any{
								alSym("memset"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sbuf"), alSym("fill")}},
								[]any{alSym("trunc"), alSym("i8"), 0},
								[]any{alSym("-"), 64, alSym("fill")},
							},
						},
						[]any{alSym("call-void"), "rt_w1d_sha256_block", alSym("st"), alSym("sbuf")},
						[]any{alSym("set!"), alSym("fill"), 0},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<"), alSym("fill"), 56},
					[]any{
						alSym("memset"),
						[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sbuf"), alSym("fill")}},
						[]any{alSym("trunc"), alSym("i8"), 0},
						[]any{alSym("-"), 56, alSym("fill")},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("bits"), alSym("i64"), []any{alSym("shl"), alSym("tot"), 3}}},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("sptr"),
						56,
						[]any{
							alSym("bswap32"),
							[]any{alSym("trunc"), alSym("i32"), []any{alSym("shr"), alSym("bits"), 32}},
						},
					},
					[]any{
						alSym("store"),
						alSym("i32"),
						alSym("sptr"),
						60,
						[]any{alSym("bswap32"), []any{alSym("trunc"), alSym("i32"), alSym("bits")}},
					},
				},
				[]any{alSym("call-void"), "rt_w1d_sha256_block", alSym("st"), alSym("sbuf")},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("out32")}},
						[]any{alSym("j"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("j"), 8},
						[]any{
							alSym("storex"),
							alSym("i32"),
							alSym("op"),
							alSym("j"),
							4,
							0,
							[]any{alSym("bswap32"), []any{alSym("loadx"), alSym("i32"), alSym("st"), alSym("j"), 4, 0}},
						},
						[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_sha256_raw",
			[]any{
				[]any{alSym("msg_ptr"), alSym("i64")},
				[]any{alSym("mlen"), alSym("i64")},
				[]any{alSym("out32_ptr"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("st"), alSym("ptr"), []any{alSym("alloca"), 112}}},
				[]any{alSym("call-void"), "rt_w1d_sha_init", alSym("st")},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("mlen"), 0},
					[]any{alSym("call-void"), "rt_w1d_sha_update", alSym("st"), alSym("msg_ptr"), alSym("mlen")},
				},
				[]any{alSym("call-void"), "rt_w1d_sha_final", alSym("st"), alSym("out32_ptr")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_sha256",
			[]any{[]any{alSym("s"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("ws"), alSym("i64"), []any{alSym("val->i64"), alSym("s")}}},
				[]any{
					alSym("if"),
					[]any{alSym("!="), []any{alSym("and"), alSym("ws"), 7}, 2},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("slen0"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("ws"), 2}},
								8,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{alSym("+"), 1, []any{alSym("shr"), alSym("slen0"), 6}},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", 32}},
						[]any{alSym("os"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}},
						[]any{
							alSym("slen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("os")}, 8},
						},
						[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}},
					},
					[]any{
						alSym("call-void"),
						"rt_sha256_raw",
						[]any{alSym("+"), alSym("os"), 16},
						alSym("slen"),
						[]any{alSym("+"), alSym("oo"), 16},
					},
					[]any{alSym("ret"), alSym("out")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_hmac_sha256_raw",
			[]any{
				[]any{alSym("kp"), alSym("i64")},
				[]any{alSym("klen"), alSym("i64")},
				[]any{alSym("mp"), alSym("i64")},
				[]any{alSym("mlen"), alSym("i64")},
				[]any{alSym("outp"), alSym("i64")},
			},
			alSym("->"),
			nil,
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("scratch"), alSym("ptr"), []any{alSym("alloca"), 160}},
					[]any{alSym("st"), alSym("ptr"), alSym("scratch")},
					[]any{alSym("blk"), alSym("ptr"), []any{alSym("ptr+"), alSym("scratch"), 32}},
					[]any{alSym("opad"), alSym("ptr"), []any{alSym("ptr+"), alSym("scratch"), 96}},
					[]any{
						alSym("h0p"),
						alSym("ptr"),
						[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_sha_h0"}}},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("klen"), 64},
					[]any{
						alSym("progn"),
						[]any{
							alSym("call-void"),
							"rt_sha256_raw",
							alSym("kp"),
							alSym("klen"),
							[]any{alSym("ptr->i64"), alSym("blk")},
						},
						[]any{alSym("store"), alSym("i64"), alSym("blk"), 32, 0},
						[]any{alSym("store"), alSym("i64"), alSym("blk"), 40, 0},
						[]any{alSym("store"), alSym("i64"), alSym("blk"), 48, 0},
						[]any{alSym("store"), alSym("i64"), alSym("blk"), 56, 0},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("kptr"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("kp")}},
							[]any{alSym("i"), alSym("i64"), 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("klen"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("while"),
									[]any{alSym("<="), []any{alSym("+"), alSym("i"), 8}, alSym("klen")},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("blk"),
										alSym("i"),
										[]any{alSym("load"), alSym("i64"), alSym("kptr"), alSym("i")},
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("i"), alSym("klen")},
									[]any{
										alSym("store"),
										alSym("i8"),
										alSym("blk"),
										alSym("i"),
										[]any{alSym("load"), alSym("i8"), alSym("kptr"), alSym("i")},
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
							},
						},
						[]any{
							alSym("while"),
							[]any{
								alSym("and"),
								[]any{alSym("<"), alSym("i"), 64},
								[]any{alSym("!="), []any{alSym("and"), alSym("i"), 7}, 0},
							},
							[]any{
								alSym("store"),
								alSym("i8"),
								alSym("blk"),
								alSym("i"),
								[]any{alSym("trunc"), alSym("i8"), 0},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("i"), 64},
							[]any{alSym("store"), alSym("i64"), alSym("blk"), alSym("i"), 0},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("i"), alSym("i64"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), 8},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("kw"),
									alSym("i64"),
									[]any{alSym("loadx"), alSym("i64"), alSym("blk"), alSym("i"), 8, 0},
								},
							},
							[]any{
								alSym("storex"),
								alSym("i64"),
								alSym("blk"),
								alSym("i"),
								8,
								0,
								[]any{alSym("xor"), alSym("kw"), 3906369333256140342},
							},
							[]any{
								alSym("storex"),
								alSym("i64"),
								alSym("opad"),
								alSym("i"),
								8,
								0,
								[]any{alSym("xor"), alSym("kw"), 6655295901103053916},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("st"),
					0,
					[]any{alSym("load"), alSym("i64"), alSym("h0p"), 0},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("st"),
					8,
					[]any{alSym("load"), alSym("i64"), alSym("h0p"), 8},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("st"),
					16,
					[]any{alSym("load"), alSym("i64"), alSym("h0p"), 16},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("st"),
					24,
					[]any{alSym("load"), alSym("i64"), alSym("h0p"), 24},
				},
				[]any{
					alSym("call-void"),
					"rt_w1d_sha256_block",
					alSym("st"),
					[]any{alSym("ptr->i64"), alSym("blk")},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("pos"), alSym("i64"), 0}},
					[]any{
						alSym("if"),
						[]any{alSym(">="), alSym("mlen"), 64},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("nblks"), alSym("i64"), []any{alSym("shr"), alSym("mlen"), 6}}},
							[]any{
								alSym("if"),
								[]any{
									alSym("!="),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("sym-addr"), "rt_has_sha_ni"}},
										0,
									},
									0,
								},
								[]any{
									alSym("progn"),
									[]any{alSym("call-void"), "rt_sha256_blocks_shani", alSym("st"), alSym("mp"), alSym("nblks")},
									[]any{alSym("set!"), alSym("pos"), []any{alSym("shl"), alSym("nblks"), 6}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 64}, alSym("mlen")},
									[]any{
										alSym("call-void"),
										"rt_w1d_sha256_block_scalar",
										alSym("st"),
										[]any{alSym("+"), alSym("mp"), alSym("pos")},
									},
									[]any{alSym("set!"), alSym("pos"), []any{alSym("+"), alSym("pos"), 64}},
								},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("rem"), alSym("i64"), []any{alSym("-"), alSym("mlen"), alSym("pos")}},
							[]any{
								alSym("mptr"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("mp"), alSym("pos")}},
							},
							[]any{alSym("i"), alSym("i64"), 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("rem"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("while"),
									[]any{alSym("<="), []any{alSym("+"), alSym("i"), 8}, alSym("rem")},
									[]any{
										alSym("store"),
										alSym("i64"),
										alSym("blk"),
										alSym("i"),
										[]any{alSym("load"), alSym("i64"), alSym("mptr"), alSym("i")},
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("i"), alSym("rem")},
									[]any{
										alSym("store"),
										alSym("i8"),
										alSym("blk"),
										alSym("i"),
										[]any{alSym("load"), alSym("i8"), alSym("mptr"), alSym("i")},
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
							},
						},
						[]any{
							alSym("store"),
							alSym("i8"),
							alSym("blk"),
							alSym("rem"),
							[]any{alSym("trunc"), alSym("i8"), 128},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("rem"), 1}},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("rem"), 56},
							[]any{
								alSym("progn"),
								[]any{
									alSym("while"),
									[]any{
										alSym("and"),
										[]any{alSym("<"), alSym("i"), 64},
										[]any{alSym("!="), []any{alSym("and"), alSym("i"), 7}, 0},
									},
									[]any{
										alSym("store"),
										alSym("i8"),
										alSym("blk"),
										alSym("i"),
										[]any{alSym("trunc"), alSym("i8"), 0},
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("i"), 64},
									[]any{alSym("store"), alSym("i64"), alSym("blk"), alSym("i"), 0},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
								},
								[]any{
									alSym("call-void"),
									"rt_w1d_sha256_block",
									alSym("st"),
									[]any{alSym("ptr->i64"), alSym("blk")},
								},
								[]any{alSym("store"), alSym("i64"), alSym("blk"), 0, 0},
								[]any{alSym("store"), alSym("i64"), alSym("blk"), 8, 0},
								[]any{alSym("store"), alSym("i64"), alSym("blk"), 16, 0},
								[]any{alSym("store"), alSym("i64"), alSym("blk"), 24, 0},
								[]any{alSym("store"), alSym("i64"), alSym("blk"), 32, 0},
								[]any{alSym("store"), alSym("i64"), alSym("blk"), 40, 0},
								[]any{alSym("store"), alSym("i64"), alSym("blk"), 48, 0},
							},
							[]any{
								alSym("progn"),
								[]any{
									alSym("while"),
									[]any{
										alSym("and"),
										[]any{alSym("<"), alSym("i"), 56},
										[]any{alSym("!="), []any{alSym("and"), alSym("i"), 7}, 0},
									},
									[]any{
										alSym("store"),
										alSym("i8"),
										alSym("blk"),
										alSym("i"),
										[]any{alSym("trunc"), alSym("i8"), 0},
									},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("i"), 56},
									[]any{alSym("store"), alSym("i64"), alSym("blk"), alSym("i"), 0},
									[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("bits"), alSym("i64"), []any{alSym("shl"), []any{alSym("+"), 64, alSym("mlen")}, 3}}},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("blk"),
								56,
								[]any{
									alSym("bswap32"),
									[]any{alSym("trunc"), alSym("i32"), []any{alSym("shr"), alSym("bits"), 32}},
								},
							},
							[]any{
								alSym("store"),
								alSym("i32"),
								alSym("blk"),
								60,
								[]any{alSym("bswap32"), []any{alSym("trunc"), alSym("i32"), alSym("bits")}},
							},
						},
						[]any{
							alSym("call-void"),
							"rt_w1d_sha256_block",
							alSym("st"),
							[]any{alSym("ptr->i64"), alSym("blk")},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("j"), alSym("i64"), 0}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("j"), 8},
						[]any{
							alSym("storex"),
							alSym("i32"),
							alSym("blk"),
							alSym("j"),
							4,
							0,
							[]any{alSym("bswap32"), []any{alSym("loadx"), alSym("i32"), alSym("st"), alSym("j"), 4, 0}},
						},
						[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
					},
				},
				[]any{alSym("store"), alSym("i64"), alSym("blk"), 32, 128},
				[]any{alSym("store"), alSym("i64"), alSym("blk"), 40, 0},
				[]any{alSym("store"), alSym("i64"), alSym("blk"), 48, 0},
				[]any{alSym("store"), alSym("i64"), alSym("blk"), 56, 844424930131968},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("st"),
					0,
					[]any{alSym("load"), alSym("i64"), alSym("h0p"), 0},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("st"),
					8,
					[]any{alSym("load"), alSym("i64"), alSym("h0p"), 8},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("st"),
					16,
					[]any{alSym("load"), alSym("i64"), alSym("h0p"), 16},
				},
				[]any{
					alSym("store"),
					alSym("i64"),
					alSym("st"),
					24,
					[]any{alSym("load"), alSym("i64"), alSym("h0p"), 24},
				},
				[]any{
					alSym("call-void"),
					"rt_w1d_sha256_block",
					alSym("st"),
					[]any{alSym("ptr->i64"), alSym("opad")},
				},
				[]any{
					alSym("call-void"),
					"rt_w1d_sha256_block",
					alSym("st"),
					[]any{alSym("ptr->i64"), alSym("blk")},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("outp")}},
						[]any{alSym("j"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("j"), 8},
						[]any{
							alSym("storex"),
							alSym("i32"),
							alSym("op"),
							alSym("j"),
							4,
							0,
							[]any{alSym("bswap32"), []any{alSym("loadx"), alSym("i32"), alSym("st"), alSym("j"), 4, 0}},
						},
						[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_hmac_sha256",
			[]any{[]any{alSym("key"), alSym("val")}, []any{alSym("msg"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wk"), alSym("i64"), []any{alSym("val->i64"), alSym("key")}},
					[]any{alSym("wm"), alSym("i64"), []any{alSym("val->i64"), alSym("msg")}},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("or"),
						[]any{alSym("!="), []any{alSym("and"), alSym("wk"), 7}, 2},
						[]any{alSym("!="), []any{alSym("and"), alSym("wm"), 7}, 2},
					},
					[]any{
						alSym("progn"),
						[]any{alSym("call-void"), "rt_err_not_str"},
						[]any{alSym("ret"), []any{nil}},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("klen0"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wk"), 2}},
								8,
							},
						},
						[]any{
							alSym("mlen0"),
							alSym("i64"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("wm"), 2}},
								8,
							},
						},
						[]any{
							alSym("kcost"),
							alSym("i64"),
							[]any{alSym("if"), []any{alSym(">"), alSym("klen0"), 64}, alSym("klen0"), 0},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{
							alSym("call-void"),
							"rt_w1d_sb_charge",
							[]any{alSym("+"), 2, []any{alSym("shr"), []any{alSym("+"), alSym("kcost"), alSym("mlen0")}, 6}},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", 32}},
						[]any{alSym("ok"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("key")}, 2}},
						[]any{
							alSym("klen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ok")}, 8},
						},
						[]any{alSym("om"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("msg")}, 2}},
						[]any{
							alSym("mlen"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("om")}, 8},
						},
						[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}},
					},
					[]any{
						alSym("call-void"),
						"rt_hmac_sha256_raw",
						[]any{alSym("+"), alSym("ok"), 16},
						alSym("klen"),
						[]any{alSym("+"), alSym("om"), 16},
						alSym("mlen"),
						[]any{alSym("+"), alSym("oo"), 16},
					},
					[]any{alSym("ret"), alSym("out")},
				},
			},
		},
	})
}

// Returns Wave 1 Data upgraded polymorphic routines (equal, len, at, put, format-sexp, str, sym)
// that override M4a core stubs to handle maps, slices, packed vectors, and BigInts.
func xaAirRtW1dPolyRoutines() any {
	return []any{
		[]any{
			alSym("routine"),
			"rt_w1d_eq_bytes",
			[]any{
				[]any{alSym("b1"), alSym("i64")},
				[]any{alSym("b2"), alSym("i64")},
				[]any{alSym("n"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{alSym("if"), []any{alSym("=="), alSym("b1"), alSym("b2")}, []any{alSym("ret"), 1}},
			[]any{
				alSym("if"),
				[]any{alSym(">"), alSym("n"), 64},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("shr"), alSym("n"), 6}},
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("p1"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("b1")}},
					[]any{alSym("p2"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("b2")}},
					[]any{alSym("i"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<="), []any{alSym("+"), alSym("i"), 8}, alSym("n")},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("load"), alSym("i64"), alSym("p1"), alSym("i")},
							[]any{alSym("load"), alSym("i64"), alSym("p2"), alSym("i")},
						},
						[]any{alSym("ret"), 0},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 8}},
				},
				[]any{
					alSym("while"),
					[]any{alSym("<"), alSym("i"), alSym("n")},
					[]any{
						alSym("if"),
						[]any{
							alSym("!="),
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p1"), alSym("i")}},
							[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p2"), alSym("i")}},
						},
						[]any{alSym("ret"), 0},
					},
					[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
				},
				[]any{alSym("ret"), 1},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_eq_cross_struct",
			[]any{
				[]any{alSym("rs"), alSym("val")},
				[]any{alSym("bv"), alSym("val")},
				[]any{alSym("is_i64"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("rp_i"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("rs")}, 5}},
					[]any{alSym("bp_i"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bv")}, 5}},
					[]any{
						alSym("hdr"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("rp_i")}, 0},
					},
					[]any{
						alSym("n"),
						alSym("i64"),
						[]any{alSym("shr"), []any{alSym("-"), []any{alSym("shr"), alSym("hdr"), 8}, 8}, 3},
					},
					[]any{
						alSym("bn"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("bp_i")}, 8},
					},
				},
				[]any{alSym("if"), []any{alSym("!="), alSym("n"), alSym("bn")}, []any{alSym("ret"), 0}},
				[]any{alSym("if"), []any{alSym("<="), alSym("n"), 0}, []any{alSym("ret"), 1}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
					[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("n"), 1}},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("s0"),
							alSym("val"),
							[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("rp_i")}, 8},
						},
						[]any{
							alSym("v0"),
							alSym("val"),
							[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("bp_i")}, 0, 8, 16},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("call"), "rt_equal_bool", alSym("s0"), alSym("v0")}, 0},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("i"), alSym("i64"), 1}},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("n")},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("rp_c"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("rs")}, 5}},
								[]any{alSym("bp_c"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bv")}, 5}},
								[]any{
									alSym("vel"),
									alSym("val"),
									[]any{alSym("loadx"), alSym("val"), []any{alSym("i64->ptr"), alSym("bp_c")}, alSym("i"), 8, 16},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("is_i64"), 0},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("rw"),
											alSym("i64"),
											[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("rp_c")}, alSym("i"), 8, 8},
										},
										[]any{alSym("vw"), alSym("i64"), []any{alSym("val->i64"), alSym("vel")}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("and"), alSym("vw"), 7}, 0},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("rw"), []any{alSym("sar"), alSym("vw"), 3}},
											[]any{alSym("ret"), 0},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("and"), alSym("vw"), 7}, 6},
											[]any{
												alSym("let*"),
												[]any{
													[]any{alSym("qp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("vw"), 6}}},
													[]any{alSym("sn"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("qp"), 8}},
													[]any{alSym("nl"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("qp"), 16}},
												},
												[]any{alSym("if"), []any{alSym("u>"), alSym("nl"), 2}, []any{alSym("ret"), 0}},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("mg"),
															alSym("i64"),
															[]any{
																alSym("if"),
																[]any{alSym(">"), alSym("nl"), 0},
																[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("qp"), 24}},
																0,
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym(">"), alSym("nl"), 1},
														[]any{
															alSym("set!"),
															alSym("mg"),
															[]any{
																alSym("or"),
																alSym("mg"),
																[]any{
																	alSym("shl"),
																	[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i32"), alSym("qp"), 28}},
																	32,
																},
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{alSym(">="), alSym("sn"), 0},
														[]any{
															alSym("if"),
															[]any{
																alSym("or"),
																[]any{alSym("<"), alSym("mg"), 0},
																[]any{alSym("!="), alSym("rw"), alSym("mg")},
															},
															[]any{alSym("ret"), 0},
														},
														[]any{
															alSym("if"),
															[]any{
																alSym("or"),
																[]any{alSym("u>"), alSym("mg"), -9223372036854775808},
																[]any{alSym("!="), alSym("rw"), []any{alSym("-"), 0, alSym("mg")}},
															},
															[]any{alSym("ret"), 0},
														},
													},
												},
											},
											[]any{alSym("ret"), 0},
										},
									},
								},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("rf"),
											alSym("f64"),
											[]any{alSym("loadx"), alSym("f64"), []any{alSym("i64->ptr"), alSym("rp_c")}, alSym("i"), 8, 8},
										},
										[]any{alSym("vw"), alSym("i64"), []any{alSym("val->i64"), alSym("vel")}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("and"), alSym("vw"), 7}, 5},
										[]any{alSym("ret"), 0},
									},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("vp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("vw"), 5}}}},
										[]any{
											alSym("if"),
											[]any{
												alSym("!="),
												[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("vp"), 0}, 248},
												216,
											},
											[]any{alSym("ret"), 0},
										},
										[]any{
											alSym("if"),
											[]any{
												alSym("not"),
												[]any{alSym("f=="), alSym("rf"), []any{alSym("load"), alSym("f64"), alSym("vp"), 8}},
											},
											[]any{alSym("ret"), 0},
										},
									},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{alSym("ret"), 1},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_eq_ieee_obj",
			[]any{[]any{alSym("w"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("sub"),
						alSym("i64"),
						[]any{
							alSym("and"),
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
								0,
							},
							248,
						},
					},
				},
				[]any{
					alSym("ret"),
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("sub"), 216},
							[]any{alSym("=="), alSym("sub"), 56},
							[]any{alSym("=="), alSym("sub"), 88},
							[]any{alSym("=="), alSym("sub"), 120},
						},
						1,
						0,
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_eq_self_kind",
			[]any{[]any{alSym("w"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}}},
				[]any{alSym("if"), []any{alSym("=="), alSym("tg"), 1}, []any{alSym("ret"), 2}},
				[]any{alSym("if"), []any{alSym("!="), alSym("tg"), 5}, []any{alSym("ret"), 0}},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("sub"),
							alSym("i64"),
							[]any{
								alSym("and"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
									0,
								},
								248,
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("=="), alSym("sub"), 104}, []any{alSym("=="), alSym("sub"), 168}},
						[]any{alSym("ret"), 2},
					},
					[]any{alSym("tailcall"), "rt_w1d_eq_ieee_obj", alSym("w")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_key_eq",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("wa"), alSym("wb")},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("call"), "rt_w1d_eq_self_kind", alSym("wa")}, 0},
						[]any{alSym("ret"), 1},
						[]any{alSym("tailcall"), "rt_equal_bool", alSym("a"), alSym("b")},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ta"), alSym("i64"), []any{alSym("and"), alSym("wa"), 7}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("!="), alSym("ta"), []any{alSym("and"), alSym("wb"), 7}},
							[]any{alSym("=="), alSym("ta"), 0},
							[]any{alSym("=="), alSym("ta"), 3},
							[]any{alSym("=="), alSym("ta"), 7},
						},
						[]any{alSym("ret"), 0},
					},
					[]any{alSym("tailcall"), "rt_equal_bool", alSym("a"), alSym("b")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_nan_cand",
			[]any{[]any{alSym("w"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}}},
				[]any{alSym("if"), []any{alSym("=="), alSym("tg"), 1}, []any{alSym("ret"), 1}},
				[]any{alSym("if"), []any{alSym("!="), alSym("tg"), 5}, []any{alSym("ret"), 0}},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}}},
						[]any{
							alSym("sub"),
							alSym("i64"),
							[]any{alSym("and"), []any{alSym("load"), alSym("i64"), alSym("op"), 0}, 248},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("sub"), 216},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("fv"), alSym("f64"), []any{alSym("load"), alSym("f64"), alSym("op"), 8}}},
							[]any{alSym("ret"), []any{alSym("if"), []any{alSym("f-ord"), alSym("fv"), alSym("fv")}, 0, 2}},
						},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("=="), alSym("sub"), 56},
							[]any{alSym("=="), alSym("sub"), 88},
							[]any{alSym("=="), alSym("sub"), 104},
							[]any{alSym("=="), alSym("sub"), 120},
							[]any{alSym("=="), alSym("sub"), 168},
							[]any{alSym("=="), alSym("sub"), 232},
						},
						[]any{alSym("ret"), 1},
					},
					[]any{alSym("ret"), 0},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_sb_try_charge",
			[]any{[]any{alSym("tc"), alSym("i64")}, []any{alSym("cost"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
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
							[]any{alSym("ret"), 0},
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
			[]any{alSym("ret"), 1},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_has_nan_mmap",
			[]any{
				[]any{alSym("tc"), alSym("i64")},
				[]any{alSym("nbytes"), alSym("i64")},
				[]any{alSym("other_bytes"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("sb"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 320}},
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("sb"), 2},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("total"), alSym("i64"), []any{alSym("+"), alSym("nbytes"), alSym("other_bytes")}},
							[]any{alSym("cur_hp"), alSym("i64"), []any{alSym("hp-get")}},
							[]any{
								alSym("sbhp"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 408}},
									0,
								},
							},
							[]any{
								alSym("used"),
								alSym("i64"),
								[]any{
									alSym("if"),
									[]any{alSym("u>"), alSym("cur_hp"), alSym("sbhp")},
									[]any{alSym("-"), alSym("cur_hp"), alSym("sbhp")},
									0,
								},
							},
							[]any{
								alSym("mlft"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 336}},
									0,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("u>"), alSym("total"), 67108864},
								[]any{alSym("u>"), alSym("used"), alSym("mlft")},
								[]any{alSym("u>"), alSym("total"), []any{alSym("-"), alSym("mlft"), alSym("used")}},
							},
							[]any{alSym("ret"), 0, 3},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("m"),
							alSym("i64"),
							[]any{alSym("sys"), alSym("mmap"), 0, alSym("nbytes"), 3, 34, -1, 0},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("or"), []any{alSym("<="), alSym("m"), 0}, []any{alSym("u>"), alSym("m"), -4096}},
						[]any{alSym("ret"), 0, []any{alSym("if"), []any{alSym("=="), alSym("sb"), 2}, 3, 4}},
					},
					[]any{alSym("ret"), alSym("m"), 0},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_has_nan_v_grow",
			[]any{
				[]any{alSym("tc"), alSym("i64")},
				[]any{alSym("v_ptr"), alSym("i64")},
				[]any{alSym("v_cap"), alSym("i64")},
				[]any{alSym("other_bytes"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("u>="), alSym("v_cap"), 67108864},
				[]any{
					alSym("ret"),
					0,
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
						3,
						4,
					},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("ncap"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("v_cap"), 64},
							512,
							[]any{alSym("shl"), alSym("v_cap"), 1},
						},
					},
					[]any{alSym("nbytes"), alSym("i64"), []any{alSym("shl"), alSym("ncap"), 3}},
					[]any{
						alSym("old_b"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("v_cap"), 64},
							0,
							[]any{alSym("shl"), alSym("v_cap"), 3},
						},
					},
				},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("nv"), alSym("i64")}, []any{alSym("err"), alSym("i64")}},
					[]any{
						alSym("call"),
						"rt_w1d_has_nan_mmap",
						alSym("tc"),
						alSym("nbytes"),
						[]any{alSym("+"), alSym("other_bytes"), alSym("old_b")},
					},
					[]any{alSym("if"), []any{alSym("!="), alSym("err"), 0}, []any{alSym("ret"), 0, alSym("err")}},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("nmask"), alSym("i64"), []any{alSym("-"), alSym("ncap"), 1}},
							[]any{alSym("ri"), alSym("i64"), 0},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("ri"), alSym("v_cap")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("ek"),
										alSym("i64"),
										[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("v_ptr")}, alSym("ri"), 8, 0},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("!="), alSym("ek"), 0},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("rk"), alSym("i64"), []any{alSym("shr"), alSym("ek"), 3}},
											[]any{
												alSym("rj"),
												alSym("i64"),
												[]any{
													alSym("and"),
													[]any{
														alSym("*"),
														[]any{alSym("xor"), alSym("rk"), []any{alSym("shr"), alSym("rk"), 30}},
														-7046029254386353131,
													},
													alSym("nmask"),
												},
											},
										},
										[]any{
											alSym("while"),
											[]any{
												alSym("!="),
												[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("nv")}, alSym("rj"), 8, 0},
												0,
											},
											[]any{
												alSym("set!"),
												alSym("rj"),
												[]any{alSym("and"), []any{alSym("+"), alSym("rj"), 1}, alSym("nmask")},
											},
										},
										[]any{
											alSym("storex"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), alSym("nv")},
											alSym("rj"),
											8,
											0,
											alSym("ek"),
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("ri"), []any{alSym("+"), alSym("ri"), 1}},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("v_cap"), 64},
						[]any{
							alSym("sys-void"),
							alSym("munmap"),
							alSym("v_ptr"),
							[]any{alSym("shl"), alSym("v_cap"), 3},
						},
					},
					[]any{alSym("ret"), alSym("nv"), 0},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_has_nan_s_grow",
			[]any{
				[]any{alSym("tc"), alSym("i64")},
				[]any{alSym("s_ptr"), alSym("i64")},
				[]any{alSym("s_cap"), alSym("i64")},
				[]any{alSym("s_len"), alSym("i64")},
				[]any{alSym("other_bytes"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("i64"), alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("if"),
				[]any{alSym("u>="), alSym("s_cap"), 67108864},
				[]any{
					alSym("ret"),
					0,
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
						3,
						4,
					},
				},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("ncap"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("s_cap"), 64},
							512,
							[]any{alSym("shl"), alSym("s_cap"), 1},
						},
					},
					[]any{alSym("nbytes"), alSym("i64"), []any{alSym("shl"), alSym("ncap"), 3}},
					[]any{
						alSym("old_b"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("s_cap"), 64},
							0,
							[]any{alSym("shl"), alSym("s_cap"), 3},
						},
					},
				},
				[]any{
					alSym("let-mv"),
					[]any{[]any{alSym("ns"), alSym("i64")}, []any{alSym("err"), alSym("i64")}},
					[]any{
						alSym("call"),
						"rt_w1d_has_nan_mmap",
						alSym("tc"),
						alSym("nbytes"),
						[]any{alSym("+"), alSym("other_bytes"), alSym("old_b")},
					},
					[]any{alSym("if"), []any{alSym("!="), alSym("err"), 0}, []any{alSym("ret"), 0, alSym("err")}},
					[]any{
						alSym("memcpy"),
						[]any{alSym("i64->ptr"), alSym("ns")},
						[]any{alSym("i64->ptr"), alSym("s_ptr")},
						[]any{alSym("shl"), alSym("s_len"), 3},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("s_cap"), 64},
						[]any{
							alSym("sys-void"),
							alSym("munmap"),
							alSym("s_ptr"),
							[]any{alSym("shl"), alSym("s_cap"), 3},
						},
					},
					[]any{alSym("ret"), alSym("ns"), 0},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_has_nan",
			[]any{[]any{alSym("root_w"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("tc"), alSym("i64"), []any{alSym("tc-load"), alSym("base")}},
					[]any{
						alSym("slim"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("tc"), 504}},
							0,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{
						alSym("and"),
						[]any{alSym("!="), alSym("slim"), 0},
						[]any{alSym("u<="), []any{alSym("fp-get")}, alSym("slim")},
					},
					[]any{alSym("progn"), []any{alSym("call-void"), "rt_sb_stack_err"}, []any{alSym("ret"), 0}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("v_ptr"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 512}}},
						[]any{alSym("s_ptr"), alSym("i64"), []any{alSym("ptr->i64"), []any{alSym("alloca"), 512}}},
						[]any{alSym("v_cap"), alSym("i64"), 64},
						[]any{alSym("v_len"), alSym("i64"), 0},
						[]any{alSym("s_cap"), alSym("i64"), 64},
						[]any{alSym("s_len"), alSym("i64"), 0},
						[]any{alSym("cur"), alSym("i64"), alSym("root_w")},
						[]any{alSym("res"), alSym("i64"), 0},
						[]any{alSym("zi"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("zi"), 64},
						[]any{
							alSym("storex"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), alSym("v_ptr")},
							alSym("zi"),
							8,
							0,
							0,
						},
						[]any{alSym("set!"), alSym("zi"), []any{alSym("+"), alSym("zi"), 1}},
					},
					[]any{
						alSym("while"),
						[]any{alSym("=="), 1, 1},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("cur"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("if"), []any{alSym("=="), alSym("s_len"), 0}, []any{alSym("break")}},
								[]any{alSym("set!"), alSym("s_len"), []any{alSym("-"), alSym("s_len"), 1}},
								[]any{
									alSym("set!"),
									alSym("cur"),
									[]any{
										alSym("loadx"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), alSym("s_ptr")},
										alSym("s_len"),
										8,
										0,
									},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), []any{alSym("call"), "rt_w1d_sb_try_charge", alSym("tc"), 1}, 0},
							[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 2}, []any{alSym("break")}},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{alSym("mask"), alSym("i64"), []any{alSym("-"), alSym("v_cap"), 1}},
								[]any{alSym("hk"), alSym("i64"), []any{alSym("shr"), alSym("cur"), 3}},
								[]any{
									alSym("idx"),
									alSym("i64"),
									[]any{
										alSym("and"),
										[]any{
											alSym("*"),
											[]any{alSym("xor"), alSym("hk"), []any{alSym("shr"), alSym("hk"), 30}},
											-7046029254386353131,
										},
										alSym("mask"),
									},
								},
								[]any{alSym("seen"), alSym("i64"), 0},
							},
							[]any{
								alSym("while"),
								[]any{alSym("=="), 1, 1},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("ek"),
											alSym("i64"),
											[]any{
												alSym("loadx"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("v_ptr")},
												alSym("idx"),
												8,
												0,
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("ek"), alSym("cur")},
										[]any{alSym("progn"), []any{alSym("set!"), alSym("seen"), 1}, []any{alSym("break")}},
									},
									[]any{alSym("if"), []any{alSym("=="), alSym("ek"), 0}, []any{alSym("break")}},
									[]any{
										alSym("set!"),
										alSym("idx"),
										[]any{alSym("and"), []any{alSym("+"), alSym("idx"), 1}, alSym("mask")},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), alSym("seen"), 0},
								[]any{alSym("progn"), []any{alSym("set!"), alSym("cur"), 0}, []any{alSym("continue")}},
							},
							[]any{
								alSym("if"),
								[]any{alSym(">="), []any{alSym("shl"), alSym("v_len"), 1}, alSym("v_cap")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("other_b"),
											alSym("i64"),
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("s_cap"), 64},
												0,
												[]any{alSym("shl"), alSym("s_cap"), 3},
											},
										},
									},
									[]any{
										alSym("let-mv"),
										[]any{[]any{alSym("nv"), alSym("i64")}, []any{alSym("err"), alSym("i64")}},
										[]any{
											alSym("call"),
											"rt_w1d_has_nan_v_grow",
											alSym("tc"),
											alSym("v_ptr"),
											alSym("v_cap"),
											alSym("other_b"),
										},
										[]any{
											alSym("if"),
											[]any{alSym("!="), alSym("err"), 0},
											[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), alSym("err")}, []any{alSym("break")}},
										},
										[]any{alSym("set!"), alSym("v_ptr"), alSym("nv")},
										[]any{
											alSym("set!"),
											alSym("v_cap"),
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("v_cap"), 64},
												512,
												[]any{alSym("shl"), alSym("v_cap"), 1},
											},
										},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("nmask"), alSym("i64"), []any{alSym("-"), alSym("v_cap"), 1}}},
											[]any{
												alSym("set!"),
												alSym("idx"),
												[]any{
													alSym("and"),
													[]any{
														alSym("*"),
														[]any{alSym("xor"), alSym("hk"), []any{alSym("shr"), alSym("hk"), 30}},
														-7046029254386353131,
													},
													alSym("nmask"),
												},
											},
											[]any{
												alSym("while"),
												[]any{
													alSym("!="),
													[]any{
														alSym("loadx"),
														alSym("i64"),
														[]any{alSym("i64->ptr"), alSym("v_ptr")},
														alSym("idx"),
														8,
														0,
													},
													0,
												},
												[]any{
													alSym("set!"),
													alSym("idx"),
													[]any{alSym("and"), []any{alSym("+"), alSym("idx"), 1}, alSym("nmask")},
												},
											},
										},
									},
								},
							},
							[]any{
								alSym("storex"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), alSym("v_ptr")},
								alSym("idx"),
								8,
								0,
								alSym("cur"),
							},
							[]any{alSym("set!"), alSym("v_len"), []any{alSym("+"), alSym("v_len"), 1}},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("cur"), 7}}},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("tg"), 1},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("cur"), 1}}},
										[]any{alSym("hd"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 8}},
										[]any{alSym("tl"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 16}},
										[]any{alSym("hc"), alSym("i64"), []any{alSym("call"), "rt_w1d_nan_cand", alSym("hd")}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("hc"), 2},
										[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 1}, []any{alSym("break")}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("hc"), 1},
										[]any{
											alSym("progn"),
											[]any{
												alSym("if"),
												[]any{alSym(">="), alSym("s_len"), alSym("s_cap")},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("other_b"),
															alSym("i64"),
															[]any{
																alSym("if"),
																[]any{alSym("=="), alSym("v_cap"), 64},
																0,
																[]any{alSym("shl"), alSym("v_cap"), 3},
															},
														},
													},
													[]any{
														alSym("let-mv"),
														[]any{[]any{alSym("ns"), alSym("i64")}, []any{alSym("err"), alSym("i64")}},
														[]any{
															alSym("call"),
															"rt_w1d_has_nan_s_grow",
															alSym("tc"),
															alSym("s_ptr"),
															alSym("s_cap"),
															alSym("s_len"),
															alSym("other_b"),
														},
														[]any{
															alSym("if"),
															[]any{alSym("!="), alSym("err"), 0},
															[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), alSym("err")}, []any{alSym("break")}},
														},
														[]any{alSym("set!"), alSym("s_ptr"), alSym("ns")},
														[]any{
															alSym("set!"),
															alSym("s_cap"),
															[]any{
																alSym("if"),
																[]any{alSym("=="), alSym("s_cap"), 64},
																512,
																[]any{alSym("shl"), alSym("s_cap"), 1},
															},
														},
													},
												},
											},
											[]any{
												alSym("storex"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("s_ptr")},
												alSym("s_len"),
												8,
												0,
												alSym("hd"),
											},
											[]any{alSym("set!"), alSym("s_len"), []any{alSym("+"), alSym("s_len"), 1}},
										},
									},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("tc_c"), alSym("i64"), []any{alSym("call"), "rt_w1d_nan_cand", alSym("tl")}}},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("tc_c"), 2},
											[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 1}, []any{alSym("break")}},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("tc_c"), 1},
											[]any{alSym("progn"), []any{alSym("set!"), alSym("cur"), alSym("tl")}, []any{alSym("continue")}},
										},
									},
									[]any{alSym("set!"), alSym("cur"), 0},
									[]any{alSym("continue")},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("tg"), 5},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("cur"), 5}}},
										[]any{alSym("hdr"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 0}},
										[]any{alSym("sub"), alSym("i64"), []any{alSym("and"), alSym("hdr"), 248}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("sub"), 216},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("fv"), alSym("f64"), []any{alSym("load"), alSym("f64"), alSym("op"), 8}}},
											[]any{
												alSym("if"),
												[]any{alSym("not"), []any{alSym("f-ord"), alSym("fv"), alSym("fv")}},
												[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 1}, []any{alSym("break")}},
											},
											[]any{alSym("set!"), alSym("cur"), 0},
											[]any{alSym("continue")},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("sub"), 56},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 8}}},
											[]any{
												alSym("if"),
												[]any{
													alSym("=="),
													[]any{
														alSym("call"),
														"rt_w1d_sb_try_charge",
														alSym("tc"),
														[]any{alSym("+"), []any{alSym("shr"), alSym("n"), 3}, 1},
													},
													0,
												},
												[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 2}, []any{alSym("break")}},
											},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("k"), alSym("i64"), 0}},
												[]any{
													alSym("while"),
													[]any{alSym("<"), alSym("k"), alSym("n")},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("fv"),
																alSym("f64"),
																[]any{alSym("loadx"), alSym("f64"), alSym("op"), alSym("k"), 8, 16},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("not"), []any{alSym("f-ord"), alSym("fv"), alSym("fv")}},
															[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 1}, []any{alSym("break")}},
														},
													},
													[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
												},
											},
											[]any{alSym("if"), []any{alSym("!="), alSym("res"), 0}, []any{alSym("break")}},
											[]any{alSym("set!"), alSym("cur"), 0},
											[]any{alSym("continue")},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("sub"), 88},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("n"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 8}}},
											[]any{
												alSym("if"),
												[]any{
													alSym("=="),
													[]any{
														alSym("call"),
														"rt_w1d_sb_try_charge",
														alSym("tc"),
														[]any{alSym("+"), []any{alSym("shr"), alSym("n"), 3}, 1},
													},
													0,
												},
												[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 2}, []any{alSym("break")}},
											},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("k"), alSym("i64"), 0}},
												[]any{
													alSym("while"),
													[]any{alSym("<"), alSym("k"), alSym("n")},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("fv"),
																alSym("f64"),
																[]any{alSym("f32->f64"), []any{alSym("loadx"), alSym("f32"), alSym("op"), alSym("k"), 4, 16}},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("not"), []any{alSym("f-ord"), alSym("fv"), alSym("fv")}},
															[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 1}, []any{alSym("break")}},
														},
													},
													[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
												},
											},
											[]any{alSym("if"), []any{alSym("!="), alSym("res"), 0}, []any{alSym("break")}},
											[]any{alSym("set!"), alSym("cur"), 0},
											[]any{alSym("continue")},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("sub"), 120},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("n"),
													alSym("i64"),
													[]any{alSym("shr"), []any{alSym("-"), []any{alSym("shr"), alSym("hdr"), 8}, 16}, 3},
												},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("=="),
													[]any{
														alSym("call"),
														"rt_w1d_sb_try_charge",
														alSym("tc"),
														[]any{alSym("+"), []any{alSym("shr"), alSym("n"), 3}, 1},
													},
													0,
												},
												[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 2}, []any{alSym("break")}},
											},
											[]any{
												alSym("let*"),
												[]any{
													[]any{alSym("s0"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 8}},
													[]any{alSym("sc"), alSym("i64"), []any{alSym("call"), "rt_w1d_nan_cand", alSym("s0")}},
												},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("sc"), 2},
													[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 1}, []any{alSym("break")}},
												},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("sc"), 1},
													[]any{
														alSym("progn"),
														[]any{
															alSym("if"),
															[]any{alSym(">="), alSym("s_len"), alSym("s_cap")},
															[]any{
																alSym("let"),
																[]any{
																	[]any{
																		alSym("other_b"),
																		alSym("i64"),
																		[]any{
																			alSym("if"),
																			[]any{alSym("=="), alSym("v_cap"), 64},
																			0,
																			[]any{alSym("shl"), alSym("v_cap"), 3},
																		},
																	},
																},
																[]any{
																	alSym("let-mv"),
																	[]any{[]any{alSym("ns"), alSym("i64")}, []any{alSym("err"), alSym("i64")}},
																	[]any{
																		alSym("call"),
																		"rt_w1d_has_nan_s_grow",
																		alSym("tc"),
																		alSym("s_ptr"),
																		alSym("s_cap"),
																		alSym("s_len"),
																		alSym("other_b"),
																	},
																	[]any{
																		alSym("if"),
																		[]any{alSym("!="), alSym("err"), 0},
																		[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), alSym("err")}, []any{alSym("break")}},
																	},
																	[]any{alSym("set!"), alSym("s_ptr"), alSym("ns")},
																	[]any{
																		alSym("set!"),
																		alSym("s_cap"),
																		[]any{
																			alSym("if"),
																			[]any{alSym("=="), alSym("s_cap"), 64},
																			512,
																			[]any{alSym("shl"), alSym("s_cap"), 1},
																		},
																	},
																},
															},
														},
														[]any{
															alSym("storex"),
															alSym("i64"),
															[]any{alSym("i64->ptr"), alSym("s_ptr")},
															alSym("s_len"),
															8,
															0,
															alSym("s0"),
														},
														[]any{alSym("set!"), alSym("s_len"), []any{alSym("+"), alSym("s_len"), 1}},
													},
												},
											},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("k"), alSym("i64"), 0}},
												[]any{
													alSym("while"),
													[]any{alSym("<"), alSym("k"), alSym("n")},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("fv"),
																alSym("f64"),
																[]any{alSym("loadx"), alSym("f64"), alSym("op"), alSym("k"), 8, 16},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("not"), []any{alSym("f-ord"), alSym("fv"), alSym("fv")}},
															[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 1}, []any{alSym("break")}},
														},
													},
													[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
												},
											},
											[]any{alSym("if"), []any{alSym("!="), alSym("res"), 0}, []any{alSym("break")}},
											[]any{alSym("set!"), alSym("cur"), 0},
											[]any{alSym("continue")},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("sub"), 168},
										[]any{
											alSym("let"),
											[]any{[]any{alSym("cnt"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 8}}},
											[]any{
												alSym("if"),
												[]any{alSym("<="), alSym("cnt"), 0},
												[]any{alSym("progn"), []any{alSym("set!"), alSym("cur"), 0}, []any{alSym("continue")}},
											},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("rh"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("op"), 16}}},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("rh"), 7},
													[]any{alSym("progn"), []any{alSym("set!"), alSym("cur"), 0}, []any{alSym("continue")}},
												},
												[]any{alSym("set!"), alSym("cur"), alSym("rh")},
												[]any{alSym("continue")},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("or"), []any{alSym("=="), alSym("sub"), 104}, []any{alSym("=="), alSym("sub"), 232}},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("n"),
													alSym("i64"),
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("sub"), 104},
														[]any{alSym("load"), alSym("i64"), alSym("op"), 8},
														[]any{alSym("shr"), []any{alSym("-"), []any{alSym("shr"), alSym("hdr"), 8}, 16}, 3},
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("=="),
													[]any{alSym("call"), "rt_w1d_sb_try_charge", alSym("tc"), []any{alSym("+"), alSym("n"), 1}},
													0,
												},
												[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 2}, []any{alSym("break")}},
											},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("k"), alSym("i64"), 0}},
												[]any{
													alSym("while"),
													[]any{alSym("<"), alSym("k"), alSym("n")},
													[]any{
														alSym("let*"),
														[]any{
															[]any{
																alSym("el"),
																alSym("i64"),
																[]any{alSym("loadx"), alSym("i64"), alSym("op"), alSym("k"), 8, 16},
															},
															[]any{alSym("ec"), alSym("i64"), []any{alSym("call"), "rt_w1d_nan_cand", alSym("el")}},
														},
														[]any{
															alSym("if"),
															[]any{alSym("=="), alSym("ec"), 2},
															[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), 1}, []any{alSym("break")}},
														},
														[]any{
															alSym("if"),
															[]any{alSym("=="), alSym("ec"), 1},
															[]any{
																alSym("progn"),
																[]any{
																	alSym("if"),
																	[]any{alSym(">="), alSym("s_len"), alSym("s_cap")},
																	[]any{
																		alSym("let"),
																		[]any{
																			[]any{
																				alSym("other_b"),
																				alSym("i64"),
																				[]any{
																					alSym("if"),
																					[]any{alSym("=="), alSym("v_cap"), 64},
																					0,
																					[]any{alSym("shl"), alSym("v_cap"), 3},
																				},
																			},
																		},
																		[]any{
																			alSym("let-mv"),
																			[]any{[]any{alSym("ns"), alSym("i64")}, []any{alSym("err"), alSym("i64")}},
																			[]any{
																				alSym("call"),
																				"rt_w1d_has_nan_s_grow",
																				alSym("tc"),
																				alSym("s_ptr"),
																				alSym("s_cap"),
																				alSym("s_len"),
																				alSym("other_b"),
																			},
																			[]any{
																				alSym("if"),
																				[]any{alSym("!="), alSym("err"), 0},
																				[]any{alSym("progn"), []any{alSym("set!"), alSym("res"), alSym("err")}, []any{alSym("break")}},
																			},
																			[]any{alSym("set!"), alSym("s_ptr"), alSym("ns")},
																			[]any{
																				alSym("set!"),
																				alSym("s_cap"),
																				[]any{
																					alSym("if"),
																					[]any{alSym("=="), alSym("s_cap"), 64},
																					512,
																					[]any{alSym("shl"), alSym("s_cap"), 1},
																				},
																			},
																		},
																	},
																},
																[]any{
																	alSym("storex"),
																	alSym("i64"),
																	[]any{alSym("i64->ptr"), alSym("s_ptr")},
																	alSym("s_len"),
																	8,
																	0,
																	alSym("el"),
																},
																[]any{alSym("set!"), alSym("s_len"), []any{alSym("+"), alSym("s_len"), 1}},
															},
														},
													},
													[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
												},
											},
											[]any{alSym("if"), []any{alSym("!="), alSym("res"), 0}, []any{alSym("break")}},
											[]any{alSym("set!"), alSym("cur"), 0},
											[]any{alSym("continue")},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("cur"), 0},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("v_cap"), 64},
						[]any{
							alSym("sys-void"),
							alSym("munmap"),
							alSym("v_ptr"),
							[]any{alSym("shl"), alSym("v_cap"), 3},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("!="), alSym("s_cap"), 64},
						[]any{
							alSym("sys-void"),
							alSym("munmap"),
							alSym("s_ptr"),
							[]any{alSym("shl"), alSym("s_cap"), 3},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("res"), 2},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_sandbox_fuel_err"}, []any{alSym("ret"), 0}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("res"), 3},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_sandbox_mem_err"}, []any{alSym("ret"), 0}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("res"), 4},
						[]any{alSym("progn"), []any{alSym("call-void"), "rt_gc_oom"}, []any{alSym("ret"), 0}},
					},
					[]any{alSym("ret"), alSym("res")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_eq_inner",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("ca"), alSym("val"), alSym("a")},
					[]any{alSym("cb"), alSym("val"), alSym("b")},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), 1, 1},
					[]any{
						alSym("if"),
						[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
						[]any{alSym("call-void"), "rt_w1d_sb_charge", 1},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("ca")}},
							[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("cb")}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("wa"), alSym("wb")},
							[]any{
								alSym("let"),
								[]any{[]any{alSym("sk"), alSym("i64"), []any{alSym("call"), "rt_w1d_eq_self_kind", alSym("wa")}}},
								[]any{alSym("if"), []any{alSym("=="), alSym("sk"), 0}, []any{alSym("ret"), 1}},
								[]any{
									alSym("if"),
									[]any{alSym("=="), alSym("sk"), 2},
									[]any{
										alSym("ret"),
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("call"), "rt_w1d_has_nan", alSym("wa")}, 0},
											1,
											0,
										},
									},
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("ta"), alSym("i64"), []any{alSym("and"), alSym("wa"), 7}},
								[]any{alSym("tb"), alSym("i64"), []any{alSym("and"), alSym("wb"), 7}},
							},
							[]any{alSym("if"), []any{alSym("!="), alSym("ta"), alSym("tb")}, []any{alSym("ret"), 0}},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("ta"), 2},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("oa"), alSym("i64"), []any{alSym("-"), alSym("wa"), 2}},
										[]any{alSym("ob"), alSym("i64"), []any{alSym("-"), alSym("wb"), 2}},
										[]any{
											alSym("la"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oa")}, 8},
										},
										[]any{
											alSym("lb"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("ob")}, 8},
										},
									},
									[]any{alSym("if"), []any{alSym("!="), alSym("la"), alSym("lb")}, []any{alSym("ret"), 0}},
									[]any{
										alSym("tailcall"),
										"rt_w1d_eq_bytes",
										[]any{alSym("+"), alSym("oa"), 16},
										[]any{alSym("+"), alSym("ob"), 16},
										alSym("la"),
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("ta"), 6},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("pa_i"), alSym("i64"), []any{alSym("-"), alSym("wa"), 6}},
										[]any{alSym("pb_i"), alSym("i64"), []any{alSym("-"), alSym("wb"), 6}},
										[]any{
											alSym("sa"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pa_i")}, 8},
										},
										[]any{
											alSym("sb"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pb_i")}, 8},
										},
										[]any{
											alSym("na"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pa_i")}, 16},
										},
										[]any{
											alSym("nb"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pb_i")}, 16},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("or"),
											[]any{alSym("!="), alSym("sa"), alSym("sb")},
											[]any{alSym("!="), alSym("na"), alSym("nb")},
										},
										[]any{alSym("ret"), 0},
									},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("na"), 8},
										[]any{
											alSym("if"),
											[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
											[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("shr"), alSym("na"), 3}},
										},
									},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("k"), alSym("i64"), 0}},
										[]any{
											alSym("while"),
											[]any{alSym("<"), alSym("k"), alSym("na")},
											[]any{
												alSym("if"),
												[]any{
													alSym("!="),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("loadx"), alSym("i32"), []any{alSym("i64->ptr"), alSym("pa_i")}, alSym("k"), 4, 24},
													},
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("loadx"), alSym("i32"), []any{alSym("i64->ptr"), alSym("pb_i")}, alSym("k"), 4, 24},
													},
												},
												[]any{alSym("ret"), 0},
											},
											[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
										},
										[]any{alSym("ret"), 1},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("ta"), 1},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("pa_i"), alSym("i64"), []any{alSym("-"), alSym("wa"), 1}},
										[]any{alSym("pb_i"), alSym("i64"), []any{alSym("-"), alSym("wb"), 1}},
										[]any{
											alSym("ha"),
											alSym("val"),
											[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("pa_i")}, 8},
										},
										[]any{
											alSym("hb"),
											alSym("val"),
											[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("pb_i")}, 8},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), []any{alSym("call"), "rt_equal_bool", alSym("ha"), alSym("hb")}, 0},
										[]any{alSym("ret"), 0},
									},
									[]any{
										alSym("set!"),
										alSym("ca"),
										[]any{
											alSym("load"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("ca")}, 1}},
											16,
										},
									},
									[]any{
										alSym("set!"),
										alSym("cb"),
										[]any{
											alSym("load"),
											alSym("val"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cb")}, 1}},
											16,
										},
									},
									[]any{alSym("continue")},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("ta"), 5},
								[]any{
									alSym("let*"),
									[]any{
										[]any{alSym("pa_i"), alSym("i64"), []any{alSym("-"), alSym("wa"), 5}},
										[]any{alSym("pb_i"), alSym("i64"), []any{alSym("-"), alSym("wb"), 5}},
										[]any{
											alSym("hdra"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pa_i")}, 0},
										},
										[]any{
											alSym("hdrb"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pb_i")}, 0},
										},
										[]any{alSym("suba"), alSym("i64"), []any{alSym("and"), alSym("hdra"), 248}},
										[]any{alSym("subb"), alSym("i64"), []any{alSym("and"), alSym("hdrb"), 248}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), alSym("suba"), alSym("subb")},
										[]any{
											alSym("progn"),
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym("=="), alSym("suba"), 152},
													[]any{alSym("=="), alSym("subb"), 104},
												},
												[]any{alSym("tailcall"), "rt_w1d_eq_cross_struct", alSym("ca"), alSym("cb"), 1},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym("=="), alSym("suba"), 104},
													[]any{alSym("=="), alSym("subb"), 152},
												},
												[]any{alSym("tailcall"), "rt_w1d_eq_cross_struct", alSym("cb"), alSym("ca"), 1},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym("=="), alSym("suba"), 120},
													[]any{alSym("=="), alSym("subb"), 104},
												},
												[]any{alSym("tailcall"), "rt_w1d_eq_cross_struct", alSym("ca"), alSym("cb"), 0},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym("=="), alSym("suba"), 104},
													[]any{alSym("=="), alSym("subb"), 120},
												},
												[]any{alSym("tailcall"), "rt_w1d_eq_cross_struct", alSym("cb"), alSym("ca"), 0},
											},
											[]any{alSym("ret"), 0},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("suba"), 72},
										[]any{
											alSym("ret"),
											[]any{
												alSym("if"),
												[]any{
													alSym("=="),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pa_i")}, 8},
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pb_i")}, 8},
												},
												1,
												0,
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("suba"), 216},
										[]any{
											alSym("ret"),
											[]any{
												alSym("if"),
												[]any{
													alSym("f=="),
													[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pa_i")}, 8},
													[]any{alSym("load"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pb_i")}, 8},
												},
												1,
												0,
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("suba"), 200},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("la"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pa_i")}, 24},
												},
												[]any{
													alSym("lb"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pb_i")}, 24},
												},
											},
											[]any{alSym("if"), []any{alSym("!="), alSym("la"), alSym("lb")}, []any{alSym("ret"), 0}},
											[]any{
												alSym("let*"),
												[]any{
													[]any{
														alSym("bsa"),
														alSym("val"),
														[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("pa_i")}, 8},
													},
													[]any{
														alSym("bsb"),
														alSym("val"),
														[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("pb_i")}, 8},
													},
													[]any{
														alSym("oa"),
														alSym("i64"),
														[]any{
															alSym("+"),
															[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bsa")}, 2}, 16},
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pa_i")}, 16},
														},
													},
													[]any{
														alSym("ob"),
														alSym("i64"),
														[]any{
															alSym("+"),
															[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("bsb")}, 2}, 16},
															[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pb_i")}, 16},
														},
													},
												},
												[]any{alSym("tailcall"), "rt_w1d_eq_bytes", alSym("oa"), alSym("ob"), alSym("la")},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("suba"), 168},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("ca_cnt"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pa_i")}, 8},
												},
												[]any{
													alSym("cb_cnt"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pb_i")}, 8},
												},
											},
											[]any{alSym("if"), []any{alSym("!="), alSym("ca_cnt"), alSym("cb_cnt")}, []any{alSym("ret"), 0}},
											[]any{alSym("if"), []any{alSym("=="), alSym("ca_cnt"), 0}, []any{alSym("ret"), 1}},
											[]any{
												alSym("tailcall"),
												"rt_w1d_hnode_subset",
												[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("pa_i")}, 16},
												alSym("cb"),
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("suba"), 104},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("la"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pa_i")}, 8},
												},
												[]any{
													alSym("lb"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pb_i")}, 8},
												},
											},
											[]any{alSym("if"), []any{alSym("!="), alSym("la"), alSym("lb")}, []any{alSym("ret"), 0}},
											[]any{
												alSym("if"),
												[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
												[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("la"), 1}},
											},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("k"), alSym("i64"), 0}},
												[]any{
													alSym("while"),
													[]any{alSym("<"), alSym("k"), alSym("la")},
													[]any{
														alSym("let"),
														[]any{
															[]any{
																alSym("ea"),
																alSym("val"),
																[]any{
																	alSym("loadx"),
																	alSym("val"),
																	[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("ca")}, 5}},
																	alSym("k"),
																	8,
																	16,
																},
															},
															[]any{
																alSym("eb"),
																alSym("val"),
																[]any{
																	alSym("loadx"),
																	alSym("val"),
																	[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cb")}, 5}},
																	alSym("k"),
																	8,
																	16,
																},
															},
														},
														[]any{
															alSym("if"),
															[]any{alSym("=="), []any{alSym("call"), "rt_equal_bool", alSym("ea"), alSym("eb")}, 0},
															[]any{alSym("ret"), 0},
														},
													},
													[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
												},
												[]any{alSym("ret"), 1},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("suba"), 136},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("la"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pa_i")}, 8},
												},
												[]any{
													alSym("lb"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pb_i")}, 8},
												},
											},
											[]any{alSym("if"), []any{alSym("!="), alSym("la"), alSym("lb")}, []any{alSym("ret"), 0}},
											[]any{
												alSym("tailcall"),
												"rt_w1d_eq_bytes",
												[]any{alSym("+"), alSym("pa_i"), 16},
												[]any{alSym("+"), alSym("pb_i"), 16},
												[]any{alSym("shl"), alSym("la"), 3},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("suba"), 56},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("la"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pa_i")}, 8},
												},
												[]any{
													alSym("lb"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pb_i")}, 8},
												},
											},
											[]any{alSym("if"), []any{alSym("!="), alSym("la"), alSym("lb")}, []any{alSym("ret"), 0}},
											[]any{
												alSym("if"),
												[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
												[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("la"), 1}},
											},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("k"), alSym("i64"), 0}},
												[]any{
													alSym("while"),
													[]any{alSym("<"), alSym("k"), alSym("la")},
													[]any{
														alSym("if"),
														[]any{
															alSym("not"),
															[]any{
																alSym("f=="),
																[]any{alSym("loadx"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pa_i")}, alSym("k"), 8, 16},
																[]any{alSym("loadx"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pb_i")}, alSym("k"), 8, 16},
															},
														},
														[]any{alSym("ret"), 0},
													},
													[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
												},
												[]any{alSym("ret"), 1},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("suba"), 88},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("la"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pa_i")}, 8},
												},
												[]any{
													alSym("lb"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pb_i")}, 8},
												},
											},
											[]any{alSym("if"), []any{alSym("!="), alSym("la"), alSym("lb")}, []any{alSym("ret"), 0}},
											[]any{
												alSym("if"),
												[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
												[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("la"), 1}},
											},
											[]any{
												alSym("let"),
												[]any{[]any{alSym("k"), alSym("i64"), 0}},
												[]any{
													alSym("while"),
													[]any{alSym("<"), alSym("k"), alSym("la")},
													[]any{
														alSym("if"),
														[]any{
															alSym("not"),
															[]any{
																alSym("f=="),
																[]any{
																	alSym("f32->f64"),
																	[]any{alSym("loadx"), alSym("f32"), []any{alSym("i64->ptr"), alSym("pa_i")}, alSym("k"), 4, 16},
																},
																[]any{
																	alSym("f32->f64"),
																	[]any{alSym("loadx"), alSym("f32"), []any{alSym("i64->ptr"), alSym("pb_i")}, alSym("k"), 4, 16},
																},
															},
														},
														[]any{alSym("ret"), 0},
													},
													[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
												},
												[]any{alSym("ret"), 1},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("suba"), 184},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("la"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pa_i")}, 8},
												},
												[]any{
													alSym("lb"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pb_i")}, 8},
												},
											},
											[]any{alSym("if"), []any{alSym("!="), alSym("la"), alSym("lb")}, []any{alSym("ret"), 0}},
											[]any{
												alSym("tailcall"),
												"rt_w1d_eq_bytes",
												[]any{alSym("+"), []any{alSym("-"), alSym("wa"), 5}, 16},
												[]any{alSym("+"), []any{alSym("-"), alSym("wb"), 5}, 16},
												[]any{alSym("*"), alSym("la"), 4},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("suba"), 248},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("la"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pa_i")}, 8},
												},
												[]any{
													alSym("lb"),
													alSym("i64"),
													[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pb_i")}, 8},
												},
											},
											[]any{alSym("if"), []any{alSym("!="), alSym("la"), alSym("lb")}, []any{alSym("ret"), 0}},
											[]any{
												alSym("tailcall"),
												"rt_w1d_eq_bytes",
												[]any{alSym("+"), []any{alSym("-"), alSym("wa"), 5}, 16},
												[]any{alSym("+"), []any{alSym("-"), alSym("wb"), 5}, 16},
												alSym("la"),
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("or"),
											[]any{alSym("=="), alSym("suba"), 120},
											[]any{alSym("=="), alSym("suba"), 152},
										},
										[]any{
											alSym("progn"),
											[]any{alSym("if"), []any{alSym("!="), alSym("hdra"), alSym("hdrb")}, []any{alSym("ret"), 0}},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("n"),
														alSym("i64"),
														[]any{alSym("shr"), []any{alSym("-"), []any{alSym("shr"), alSym("hdra"), 8}, 16}, 3},
													},
												},
												[]any{
													alSym("if"),
													[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
													[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("+"), alSym("n"), 1}},
												},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("s0a"),
															alSym("val"),
															[]any{
																alSym("load"),
																alSym("val"),
																[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("ca")}, 5}},
																8,
															},
														},
														[]any{
															alSym("s0b"),
															alSym("val"),
															[]any{
																alSym("load"),
																alSym("val"),
																[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cb")}, 5}},
																8,
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("!="),
															[]any{alSym("val->i64"), alSym("s0a")},
															[]any{alSym("val->i64"), alSym("s0b")},
														},
														[]any{
															alSym("if"),
															[]any{alSym("=="), []any{alSym("call"), "rt_equal_bool", alSym("s0a"), alSym("s0b")}, 0},
															[]any{alSym("ret"), 0},
														},
													},
												},
												[]any{
													alSym("let"),
													[]any{[]any{alSym("k"), alSym("i64"), 0}},
													[]any{
														alSym("while"),
														[]any{alSym("<"), alSym("k"), alSym("n")},
														[]any{
															alSym("let"),
															[]any{
																[]any{alSym("pa_c"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("ca")}, 5}},
																[]any{alSym("pb_c"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cb")}, 5}},
															},
															[]any{
																alSym("if"),
																[]any{alSym("=="), alSym("suba"), 120},
																[]any{
																	alSym("if"),
																	[]any{
																		alSym("not"),
																		[]any{
																			alSym("f=="),
																			[]any{alSym("loadx"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pa_c")}, alSym("k"), 8, 16},
																			[]any{alSym("loadx"), alSym("f64"), []any{alSym("i64->ptr"), alSym("pb_c")}, alSym("k"), 8, 16},
																		},
																	},
																	[]any{alSym("ret"), 0},
																},
																[]any{
																	alSym("if"),
																	[]any{
																		alSym("!="),
																		[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pa_c")}, alSym("k"), 8, 16},
																		[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pb_c")}, alSym("k"), 8, 16},
																	},
																	[]any{alSym("ret"), 0},
																},
															},
														},
														[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
													},
													[]any{alSym("ret"), 1},
												},
											},
										},
									},
								},
							},
							[]any{alSym("ret"), 0},
						},
					},
				},
				[]any{alSym("ret"), 0},
			},
		},
		[]any{
			alSym("routine"),
			"rt_equal_bool",
			[]any{[]any{alSym("a"), alSym("val")}, []any{alSym("b"), alSym("val")}},
			alSym("->"),
			[]any{alSym("i64")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let"),
				[]any{
					[]any{alSym("wa"), alSym("i64"), []any{alSym("val->i64"), alSym("a")}},
					[]any{alSym("wb"), alSym("i64"), []any{alSym("val->i64"), alSym("b")}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("wa"), alSym("wb")},
					[]any{
						alSym("let"),
						[]any{[]any{alSym("sk"), alSym("i64"), []any{alSym("call"), "rt_w1d_eq_self_kind", alSym("wa")}}},
						[]any{alSym("if"), []any{alSym("=="), alSym("sk"), 0}, []any{alSym("ret"), 1}},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sk"), 2},
							[]any{
								alSym("ret"),
								[]any{
									alSym("if"),
									[]any{alSym("=="), []any{alSym("call"), "rt_w1d_has_nan", alSym("wa")}, 0},
									1,
									0,
								},
							},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("ta"), alSym("i64"), []any{alSym("and"), alSym("wa"), 7}}},
					[]any{
						alSym("if"),
						[]any{
							alSym("or"),
							[]any{alSym("!="), alSym("ta"), []any{alSym("and"), alSym("wb"), 7}},
							[]any{alSym("=="), alSym("ta"), 0},
						},
						[]any{alSym("ret"), 0},
					},
				},
			},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("d"),
						alSym("i64"),
						[]any{alSym("+"), []any{alSym("tc-load"), alSym("equal-depth")}, 1},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym(">"), alSym("d"), 512},
					[]any{
						alSym("progn"),
						[]any{alSym("tc-store"), alSym("equal-depth"), 0},
						[]any{alSym("call-void"), "rt_err_depth"},
						[]any{alSym("ret"), 0},
					},
				},
				[]any{alSym("tc-store"), alSym("equal-depth"), alSym("d")},
				[]any{
					alSym("let"),
					[]any{
						[]any{
							alSym("res"),
							alSym("i64"),
							[]any{alSym("call"), "rt_w1d_eq_inner", alSym("a"), alSym("b")},
						},
					},
					[]any{alSym("tc-store"), alSym("equal-depth"), []any{alSym("-"), alSym("d"), 1}},
					[]any{alSym("ret"), alSym("res")},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_len",
			[]any{[]any{alSym("v"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{alSym("attrs"), alSym("noguard")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("v")}},
					[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("w"), 7},
					[]any{alSym("ret"), []any{alSym("i64->val"), 0}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 2},
					[]any{alSym("tailcall"), "rt_b_string_length", alSym("v")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 1},
					[]any{alSym("tailcall"), "rt_b_length", alSym("v")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 5},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("vp"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}}},
							[]any{alSym("hdr"), alSym("i64"), []any{alSym("load"), alSym("i64"), alSym("vp"), 0}},
							[]any{alSym("sub"), alSym("i64"), []any{alSym("and"), alSym("hdr"), 248}},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("=="), alSym("sub"), 104},
								[]any{alSym("=="), alSym("sub"), 168},
								[]any{alSym("=="), alSym("sub"), 136},
								[]any{alSym("=="), alSym("sub"), 56},
								[]any{alSym("=="), alSym("sub"), 88},
								[]any{alSym("=="), alSym("sub"), 184},
								[]any{alSym("=="), alSym("sub"), 248},
							},
							[]any{
								alSym("ret"),
								[]any{
									alSym("fix-word"),
									[]any{alSym("shl"), []any{alSym("load"), alSym("i64"), alSym("vp"), 8}, 3},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 200},
							[]any{
								alSym("ret"),
								[]any{
									alSym("fix-word"),
									[]any{alSym("shl"), []any{alSym("load"), alSym("i64"), alSym("vp"), 24}, 3},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("=="), alSym("sub"), 120}, []any{alSym("=="), alSym("sub"), 152}},
							[]any{
								alSym("ret"),
								[]any{alSym("fix-word"), []any{alSym("-"), []any{alSym("shr"), alSym("hdr"), 8}, 8}},
							},
						},
					},
				},
				[]any{alSym("call-void"), "rt_err_len_type", alSym("v")},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_raws_at",
			[]any{
				[]any{alSym("col"), alSym("val")},
				[]any{alSym("idx"), alSym("val")},
				[]any{alSym("is_i64"), alSym("i64")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("hdr"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("col")}, 5}},
							0,
						},
					},
					[]any{
						alSym("n"),
						alSym("i64"),
						[]any{alSym("shr"), []any{alSym("-"), []any{alSym("shr"), alSym("hdr"), 8}, 8}, 3},
					},
					[]any{
						alSym("i"),
						alSym("i64"),
						[]any{alSym("call"), "rt_w1d_idx_bounds", alSym("idx"), alSym("n")},
					},
					[]any{alSym("oc"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("col")}, 5}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("i"), 0},
					[]any{
						alSym("ret"),
						[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("oc")}, 8},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("!="), alSym("is_i64"), 0},
					[]any{
						alSym("tailcall"),
						"rt_w1d_i64_to_val",
						[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oc")}, alSym("i"), 8, 8},
					},
					[]any{
						alSym("tailcall"),
						"rt_f64_box",
						[]any{alSym("loadx"), alSym("f64"), []any{alSym("i64->ptr"), alSym("oc")}, alSym("i"), 8, 8},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_at",
			[]any{[]any{alSym("col"), alSym("val")}, []any{alSym("idx"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("col")}},
					[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 2},
					[]any{alSym("tailcall"), "rt_b_char_code_at", alSym("col"), alSym("idx")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("tg"), 1}, []any{alSym("=="), alSym("w"), 7}},
					[]any{alSym("tailcall"), "rt_b_nth", alSym("idx"), alSym("col")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 5},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sub"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
										0,
									},
									248,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 104},
							[]any{alSym("tailcall"), "rt_b_vec_ref", alSym("col"), alSym("idx")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 120},
							[]any{alSym("tailcall"), "rt_w1d_raws_at", alSym("col"), alSym("idx"), 0},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 152},
							[]any{alSym("tailcall"), "rt_w1d_raws_at", alSym("col"), alSym("idx"), 1},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 200},
							[]any{alSym("tailcall"), "rt_b_slice_ref", alSym("col"), alSym("idx")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 136},
							[]any{alSym("tailcall"), "rt_b_i64_vec_ref", alSym("col"), alSym("idx")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 56},
							[]any{alSym("tailcall"), "rt_b_f64_vec_ref", alSym("col"), alSym("idx")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 88},
							[]any{alSym("tailcall"), "rt_b_f32_vec_ref", alSym("col"), alSym("idx")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 184},
							[]any{alSym("tailcall"), "rt_b_i32_vec_ref", alSym("col"), alSym("idx")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 248},
							[]any{alSym("tailcall"), "rt_b_u8_vec_ref", alSym("col"), alSym("idx")},
						},
					},
				},
				[]any{alSym("call-void"), "rt_err_expects", []any{alSym("data"), "rt_d_ef_at"}, alSym("w")},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_put",
			[]any{
				[]any{alSym("col"), alSym("val")},
				[]any{alSym("k"), alSym("val")},
				[]any{alSym("v"), alSym("val")},
			},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("col")}},
					[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 5},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sub"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
										0,
									},
									248,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{
								alSym("or"),
								[]any{alSym("=="), alSym("sub"), 104},
								[]any{alSym("=="), alSym("sub"), 120},
								[]any{alSym("=="), alSym("sub"), 152},
							},
							[]any{alSym("tailcall"), "rt_b_vec_set", alSym("col"), alSym("k"), alSym("v")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 168},
							[]any{alSym("tailcall"), "rt_b_map_put", alSym("col"), alSym("k"), alSym("v")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 136},
							[]any{alSym("tailcall"), "rt_b_i64_vec_set", alSym("col"), alSym("k"), alSym("v")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 56},
							[]any{alSym("tailcall"), "rt_b_f64_vec_set", alSym("col"), alSym("k"), alSym("v")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 88},
							[]any{alSym("tailcall"), "rt_b_f32_vec_set", alSym("col"), alSym("k"), alSym("v")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 184},
							[]any{alSym("tailcall"), "rt_b_i32_vec_set", alSym("col"), alSym("k"), alSym("v")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 248},
							[]any{alSym("tailcall"), "rt_b_u8_vec_set", alSym("col"), alSym("k"), alSym("v")},
						},
					},
				},
				[]any{alSym("call-void"), "rt_err_expects", []any{alSym("data"), "rt_d_ef_put"}, alSym("w")},
				[]any{alSym("ret"), []any{nil}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_big_to_str",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{
					[]any{
						alSym("nl"),
						alSym("i64"),
						[]any{
							alSym("load"),
							alSym("i64"),
							[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("x")}, 6}},
							16,
						},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("<="), alSym("nl"), 0},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("max_dig"), alSym("i64"), []any{alSym("+"), []any{alSym("*"), alSym("nl"), 10}, 2}},
						[]any{
							alSym("wstr"),
							alSym("val"),
							[]any{
								alSym("if"),
								[]any{alSym(">"), alSym("nl"), 256},
								[]any{alSym("call"), "rt_str_alloc", []any{alSym("shl"), alSym("nl"), 2}},
								[]any{nil},
							},
						},
						[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("max_dig")}},
						[]any{
							alSym("sbuf"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("<="), alSym("nl"), 256},
								[]any{alSym("ptr->i64"), []any{alSym("alloca"), 1024}},
								0,
							},
						},
						[]any{
							alSym("wbuf_i"),
							alSym("i64"),
							[]any{
								alSym("if"),
								[]any{alSym("<="), alSym("nl"), 256},
								alSym("sbuf"),
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("wstr")}, 2}, 16},
							},
						},
						[]any{alSym("src_i"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("x")}, 6}},
						[]any{
							alSym("sign2"),
							alSym("i64"),
							[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("src_i")}, 8},
						},
						[]any{alSym("wp"), alSym("i64"), alSym("max_dig")},
						[]any{alSym("rem_nl"), alSym("i64"), alSym("nl")},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("rem_nl")},
						[]any{
							alSym("storex"),
							alSym("i32"),
							[]any{alSym("i64->ptr"), alSym("wbuf_i")},
							alSym("i"),
							4,
							0,
							[]any{alSym("loadx"), alSym("i32"), []any{alSym("i64->ptr"), alSym("src_i")}, alSym("i"), 4, 24},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{
						alSym("while"),
						[]any{alSym(">"), alSym("rem_nl"), 0},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("rem_nl"), 64},
							[]any{
								alSym("if"),
								[]any{alSym("=="), []any{alSym("tc-load"), alSym("sandbox")}, 2},
								[]any{alSym("call-void"), "rt_w1d_sb_charge", []any{alSym("shr"), alSym("rem_nl"), 5}},
							},
						},
						[]any{
							alSym("let"),
							[]any{
								[]any{alSym("rem"), alSym("i64"), 0},
								[]any{alSym("k"), alSym("i64"), []any{alSym("-"), alSym("rem_nl"), 1}},
							},
							[]any{
								alSym("while"),
								[]any{alSym(">="), alSym("k"), 0},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("cur"),
											alSym("i64"),
											[]any{
												alSym("or"),
												[]any{alSym("shl"), alSym("rem"), 32},
												[]any{
													alSym("zext"),
													alSym("i64"),
													[]any{alSym("loadx"), alSym("i32"), []any{alSym("i64->ptr"), alSym("wbuf_i")}, alSym("k"), 4, 0},
												},
											},
										},
										[]any{alSym("q"), alSym("i64"), []any{alSym("udiv"), alSym("cur"), 10}},
									},
									[]any{alSym("set!"), alSym("rem"), []any{alSym("urem"), alSym("cur"), 10}},
									[]any{
										alSym("storex"),
										alSym("i32"),
										[]any{alSym("i64->ptr"), alSym("wbuf_i")},
										alSym("k"),
										4,
										0,
										[]any{alSym("trunc"), alSym("i32"), alSym("q")},
									},
								},
								[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
							},
							[]any{
								alSym("while"),
								[]any{
									alSym("and"),
									[]any{alSym(">"), alSym("rem_nl"), 0},
									[]any{
										alSym("=="),
										[]any{
											alSym("loadx"),
											alSym("i32"),
											[]any{alSym("i64->ptr"), alSym("wbuf_i")},
											[]any{alSym("-"), alSym("rem_nl"), 1},
											4,
											0,
										},
										0,
									},
								},
								[]any{alSym("set!"), alSym("rem_nl"), []any{alSym("-"), alSym("rem_nl"), 1}},
							},
							[]any{alSym("set!"), alSym("wp"), []any{alSym("-"), alSym("wp"), 1}},
							[]any{
								alSym("store"),
								alSym("i8"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}, 16},
								},
								alSym("wp"),
								[]any{alSym("trunc"), alSym("i8"), []any{alSym("+"), alSym("rem"), 48}},
							},
						},
					},
					[]any{
						alSym("if"),
						[]any{alSym("<"), alSym("sign2"), 0},
						[]any{
							alSym("progn"),
							[]any{alSym("set!"), alSym("wp"), []any{alSym("-"), alSym("wp"), 1}},
							[]any{
								alSym("store"),
								alSym("i8"),
								[]any{
									alSym("i64->ptr"),
									[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}, 16},
								},
								alSym("wp"),
								[]any{alSym("trunc"), alSym("i8"), 45},
							},
						},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("dlen"), alSym("i64"), []any{alSym("-"), alSym("max_dig"), alSym("wp")}},
							[]any{alSym("res"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("dlen")}},
							[]any{alSym("ro"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("res")}, 2}},
							[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}},
						},
						[]any{
							alSym("memcpy"),
							[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("ro"), 16}},
							[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("oo"), 16}, alSym("wp")}},
							alSym("dlen"),
						},
						[]any{alSym("ret"), alSym("res")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_quote_bytes",
			[]any{[]any{alSym("s_or_sl"), alSym("val")}, []any{alSym("is_slice"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("slen"),
						alSym("i64"),
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("is_slice"), 0},
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s_or_sl")}, 2}},
								8,
							},
							[]any{
								alSym("load"),
								alSym("i64"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s_or_sl")}, 5}},
								24,
							},
						},
					},
					[]any{alSym("extra"), alSym("i64"), 2},
					[]any{alSym("src0"), alSym("i64"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("is_slice"), 0},
					[]any{
						alSym("set!"),
						alSym("src0"),
						[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s_or_sl")}, 2}, 16},
					},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("sp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s_or_sl")}, 5}},
							},
							[]any{alSym("bs"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 8}},
						},
						[]any{
							alSym("set!"),
							alSym("src0"),
							[]any{
								alSym("+"),
								[]any{alSym("-"), []any{alSym("val->i64"), alSym("bs")}, 2},
								[]any{alSym("+"), 16, []any{alSym("load"), alSym("i64"), alSym("sp"), 16}},
							},
						},
					},
				},
				[]any{
					alSym("let"),
					[]any{
						[]any{alSym("p0"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("src0")}},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("slen")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("c"),
									alSym("i64"),
									[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p0"), alSym("i")}},
								},
							},
							[]any{
								alSym("if"),
								[]any{
									alSym("or"),
									[]any{alSym("=="), alSym("c"), 34},
									[]any{alSym("=="), alSym("c"), 92},
									[]any{alSym("=="), alSym("c"), 10},
									[]any{alSym("=="), alSym("c"), 9},
									[]any{alSym("=="), alSym("c"), 13},
								},
								[]any{alSym("set!"), alSym("extra"), []any{alSym("+"), alSym("extra"), 1}},
							},
							[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{
							alSym("out"),
							alSym("val"),
							[]any{alSym("call"), "rt_str_alloc", []any{alSym("+"), alSym("slen"), alSym("extra")}},
						},
						[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}},
						[]any{alSym("src1"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("is_slice"), 0},
						[]any{
							alSym("set!"),
							alSym("src1"),
							[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s_or_sl")}, 2}, 16},
						},
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("sp"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s_or_sl")}, 5}},
								},
								[]any{alSym("bs"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("sp"), 8}},
							},
							[]any{
								alSym("set!"),
								alSym("src1"),
								[]any{
									alSym("+"),
									[]any{alSym("-"), []any{alSym("val->i64"), alSym("bs")}, 2},
									[]any{alSym("+"), 16, []any{alSym("load"), alSym("i64"), alSym("sp"), 16}},
								},
							},
						},
					},
					[]any{
						alSym("let"),
						[]any{
							[]any{alSym("p1"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("src1")}},
							[]any{alSym("op"), alSym("ptr"), []any{alSym("i64->ptr"), []any{alSym("+"), alSym("oo"), 16}}},
							[]any{alSym("wp"), alSym("i64"), 1},
							[]any{alSym("j"), alSym("i64"), 0},
						},
						[]any{alSym("store"), alSym("i8"), alSym("op"), 0, []any{alSym("trunc"), alSym("i8"), 34}},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("j"), alSym("slen")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("c"),
										alSym("i64"),
										[]any{alSym("zext"), alSym("i64"), []any{alSym("load"), alSym("i8"), alSym("p1"), alSym("j")}},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("or"), []any{alSym("=="), alSym("c"), 34}, []any{alSym("=="), alSym("c"), 92}},
									[]any{
										alSym("progn"),
										[]any{
											alSym("store"),
											alSym("i8"),
											alSym("op"),
											alSym("wp"),
											[]any{alSym("trunc"), alSym("i8"), 92},
										},
										[]any{
											alSym("store"),
											alSym("i8"),
											alSym("op"),
											[]any{alSym("+"), alSym("wp"), 1},
											[]any{alSym("trunc"), alSym("i8"), alSym("c")},
										},
										[]any{alSym("set!"), alSym("wp"), []any{alSym("+"), alSym("wp"), 2}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("c"), 10},
										[]any{
											alSym("progn"),
											[]any{
												alSym("store"),
												alSym("i8"),
												alSym("op"),
												alSym("wp"),
												[]any{alSym("trunc"), alSym("i8"), 92},
											},
											[]any{
												alSym("store"),
												alSym("i8"),
												alSym("op"),
												[]any{alSym("+"), alSym("wp"), 1},
												[]any{alSym("trunc"), alSym("i8"), 110},
											},
											[]any{alSym("set!"), alSym("wp"), []any{alSym("+"), alSym("wp"), 2}},
										},
										[]any{
											alSym("if"),
											[]any{alSym("=="), alSym("c"), 9},
											[]any{
												alSym("progn"),
												[]any{
													alSym("store"),
													alSym("i8"),
													alSym("op"),
													alSym("wp"),
													[]any{alSym("trunc"), alSym("i8"), 92},
												},
												[]any{
													alSym("store"),
													alSym("i8"),
													alSym("op"),
													[]any{alSym("+"), alSym("wp"), 1},
													[]any{alSym("trunc"), alSym("i8"), 116},
												},
												[]any{alSym("set!"), alSym("wp"), []any{alSym("+"), alSym("wp"), 2}},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("c"), 13},
												[]any{
													alSym("progn"),
													[]any{
														alSym("store"),
														alSym("i8"),
														alSym("op"),
														alSym("wp"),
														[]any{alSym("trunc"), alSym("i8"), 92},
													},
													[]any{
														alSym("store"),
														alSym("i8"),
														alSym("op"),
														[]any{alSym("+"), alSym("wp"), 1},
														[]any{alSym("trunc"), alSym("i8"), 114},
													},
													[]any{alSym("set!"), alSym("wp"), []any{alSym("+"), alSym("wp"), 2}},
												},
												[]any{
													alSym("progn"),
													[]any{
														alSym("store"),
														alSym("i8"),
														alSym("op"),
														alSym("wp"),
														[]any{alSym("trunc"), alSym("i8"), alSym("c")},
													},
													[]any{alSym("set!"), alSym("wp"), []any{alSym("+"), alSym("wp"), 1}},
												},
											},
										},
									},
								},
							},
							[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
						},
						[]any{
							alSym("store"),
							alSym("i8"),
							alSym("op"),
							alSym("wp"),
							[]any{alSym("trunc"), alSym("i8"), 34},
						},
						[]any{alSym("ret"), alSym("out")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_fmt_sym",
			[]any{[]any{alSym("sym"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("sn"), alSym("val"), []any{alSym("call"), "rt_b_symbol_to_string", alSym("sym")}},
					[]any{alSym("os"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("sn")}, 2}},
					[]any{
						alSym("slen"),
						alSym("i64"),
						[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("os")}, 8},
					},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("slen"), 0},
					[]any{
						alSym("ret"),
						[]any{
							alSym("call"),
							"rt_str_append2",
							[]any{alSym("data"), "rt_d_fmt_bar"},
							[]any{alSym("data"), "rt_d_fmt_bar"},
						},
					},
				},
				[]any{
					alSym("let*"),
					[]any{
						[]any{alSym("sp_i"), alSym("i64"), []any{alSym("+"), alSym("os"), 16}},
						[]any{
							alSym("lut_i"),
							alSym("i64"),
							[]any{alSym("val->i64"), []any{alSym("data"), "rt_d_lut_delim"}},
						},
						[]any{alSym("needs_bar"), alSym("i64"), 0},
						[]any{alSym("esc_extra"), alSym("i64"), 0},
						[]any{
							alSym("c0"),
							alSym("i64"),
							[]any{
								alSym("zext"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("sp_i")}, 0},
							},
						},
						[]any{alSym("i"), alSym("i64"), 0},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("c0"), 35},
						[]any{alSym("set!"), alSym("needs_bar"), 1},
					},
					[]any{
						alSym("if"),
						[]any{alSym("and"), []any{alSym("=="), alSym("slen"), 1}, []any{alSym("=="), alSym("c0"), 46}},
						[]any{alSym("set!"), alSym("needs_bar"), 1},
					},
					[]any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("=="), alSym("slen"), 3},
							[]any{alSym("=="), alSym("c0"), 110},
							[]any{
								alSym("=="),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("sp_i")}, 1},
								},
								105,
							},
							[]any{
								alSym("=="),
								[]any{
									alSym("zext"),
									alSym("i64"),
									[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("sp_i")}, 2},
								},
								108,
							},
						},
						[]any{alSym("set!"), alSym("needs_bar"), 1},
					},
					[]any{
						alSym("while"),
						[]any{alSym("<"), alSym("i"), alSym("slen")},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("c"),
									alSym("i64"),
									[]any{
										alSym("zext"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("sp_i")}, alSym("i")},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("or"), []any{alSym("=="), alSym("c"), 124}, []any{alSym("=="), alSym("c"), 92}},
								[]any{
									alSym("progn"),
									[]any{alSym("set!"), alSym("needs_bar"), 1},
									[]any{alSym("set!"), alSym("esc_extra"), []any{alSym("+"), alSym("esc_extra"), 1}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("or"),
										[]any{
											alSym("!="),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("lut_i")}, alSym("c")},
											},
											0,
										},
										[]any{alSym("and"), []any{alSym(">="), alSym("c"), 65}, []any{alSym("<="), alSym("c"), 90}},
									},
									[]any{alSym("set!"), alSym("needs_bar"), 1},
								},
							},
						},
						[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
					},
					[]any{
						alSym("if"),
						[]any{alSym("=="), alSym("needs_bar"), 0},
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("k0"),
									alSym("i64"),
									[]any{
										alSym("if"),
										[]any{alSym("and"), []any{alSym("=="), alSym("c0"), 45}, []any{alSym(">"), alSym("slen"), 1}},
										1,
										0,
									},
								},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("k0"), alSym("slen")},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("dk"),
											alSym("i64"),
											[]any{
												alSym("zext"),
												alSym("i64"),
												[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("sp_i")}, alSym("k0")},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("or"), []any{alSym("<"), alSym("dk"), 48}, []any{alSym(">"), alSym("dk"), 57}},
										[]any{alSym("break")},
									},
								},
								[]any{alSym("set!"), alSym("k0"), []any{alSym("+"), alSym("k0"), 1}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("=="), alSym("k0"), alSym("slen")},
								[]any{alSym("set!"), alSym("needs_bar"), 1},
								[]any{
									alSym("let"),
									[]any{
										[]any{
											alSym("p1"),
											alSym("i64"),
											[]any{
												alSym("if"),
												[]any{alSym("or"), []any{alSym("=="), alSym("c0"), 45}, []any{alSym("=="), alSym("c0"), 43}},
												1,
												0,
											},
										},
										[]any{alSym("e1"), alSym("i64"), 0},
									},
									[]any{alSym("set!"), alSym("e1"), alSym("p1")},
									[]any{
										alSym("while"),
										[]any{alSym("<"), alSym("e1"), alSym("slen")},
										[]any{
											alSym("let"),
											[]any{
												[]any{
													alSym("d1"),
													alSym("i64"),
													[]any{
														alSym("zext"),
														alSym("i64"),
														[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("sp_i")}, alSym("e1")},
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("or"), []any{alSym("<"), alSym("d1"), 48}, []any{alSym(">"), alSym("d1"), 57}},
												[]any{alSym("break")},
											},
										},
										[]any{alSym("set!"), alSym("e1"), []any{alSym("+"), alSym("e1"), 1}},
									},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("e1"), alSym("p1")},
										[]any{
											alSym("let"),
											[]any{
												[]any{alSym("e2"), alSym("i64"), alSym("e1")},
												[]any{alSym("has_dot"), alSym("i64"), 0},
												[]any{alSym("bad_dot"), alSym("i64"), 0},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{alSym("<"), alSym("e1"), alSym("slen")},
													[]any{
														alSym("=="),
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("sp_i")}, alSym("e1")},
														},
														46,
													},
												},
												[]any{
													alSym("progn"),
													[]any{alSym("set!"), alSym("e2"), []any{alSym("+"), alSym("e1"), 1}},
													[]any{
														alSym("while"),
														[]any{alSym("<"), alSym("e2"), alSym("slen")},
														[]any{
															alSym("let"),
															[]any{
																[]any{
																	alSym("d2"),
																	alSym("i64"),
																	[]any{
																		alSym("zext"),
																		alSym("i64"),
																		[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("sp_i")}, alSym("e2")},
																	},
																},
															},
															[]any{
																alSym("if"),
																[]any{alSym("or"), []any{alSym("<"), alSym("d2"), 48}, []any{alSym(">"), alSym("d2"), 57}},
																[]any{alSym("break")},
															},
														},
														[]any{alSym("set!"), alSym("e2"), []any{alSym("+"), alSym("e2"), 1}},
													},
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("e2"), []any{alSym("+"), alSym("e1"), 1}},
														[]any{alSym("set!"), alSym("bad_dot"), 1},
														[]any{alSym("set!"), alSym("has_dot"), 1},
													},
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("=="), alSym("bad_dot"), 0},
												[]any{
													alSym("let"),
													[]any{[]any{alSym("e3"), alSym("i64"), alSym("e2")}, []any{alSym("has_exp"), alSym("i64"), 0}},
													[]any{
														alSym("if"),
														[]any{alSym("<"), alSym("e2"), alSym("slen")},
														[]any{
															alSym("let"),
															[]any{
																[]any{
																	alSym("ce"),
																	alSym("i64"),
																	[]any{
																		alSym("zext"),
																		alSym("i64"),
																		[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("sp_i")}, alSym("e2")},
																	},
																},
															},
															[]any{
																alSym("if"),
																[]any{alSym("or"), []any{alSym("=="), alSym("ce"), 101}, []any{alSym("=="), alSym("ce"), 69}},
																[]any{
																	alSym("let"),
																	[]any{[]any{alSym("j"), alSym("i64"), []any{alSym("+"), alSym("e2"), 1}}},
																	[]any{
																		alSym("if"),
																		[]any{alSym("<"), alSym("j"), alSym("slen")},
																		[]any{
																			alSym("let"),
																			[]any{
																				[]any{
																					alSym("cs"),
																					alSym("i64"),
																					[]any{
																						alSym("zext"),
																						alSym("i64"),
																						[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("sp_i")}, alSym("j")},
																					},
																				},
																			},
																			[]any{
																				alSym("if"),
																				[]any{alSym("or"), []any{alSym("=="), alSym("cs"), 45}, []any{alSym("=="), alSym("cs"), 43}},
																				[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
																			},
																		},
																	},
																	[]any{alSym("set!"), alSym("e3"), alSym("j")},
																	[]any{
																		alSym("while"),
																		[]any{alSym("<"), alSym("e3"), alSym("slen")},
																		[]any{
																			alSym("let"),
																			[]any{
																				[]any{
																					alSym("d3"),
																					alSym("i64"),
																					[]any{
																						alSym("zext"),
																						alSym("i64"),
																						[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("sp_i")}, alSym("e3")},
																					},
																				},
																			},
																			[]any{
																				alSym("if"),
																				[]any{alSym("or"), []any{alSym("<"), alSym("d3"), 48}, []any{alSym(">"), alSym("d3"), 57}},
																				[]any{alSym("break")},
																			},
																		},
																		[]any{alSym("set!"), alSym("e3"), []any{alSym("+"), alSym("e3"), 1}},
																	},
																	[]any{
																		alSym("if"),
																		[]any{alSym(">"), alSym("e3"), alSym("j")},
																		[]any{alSym("set!"), alSym("has_exp"), 1},
																		[]any{alSym("set!"), alSym("e3"), -1},
																	},
																},
															},
														},
													},
													[]any{
														alSym("if"),
														[]any{
															alSym("and"),
															[]any{alSym("=="), alSym("e3"), alSym("slen")},
															[]any{
																alSym("or"),
																[]any{alSym("!="), alSym("has_dot"), 0},
																[]any{alSym("!="), alSym("has_exp"), 0},
															},
														},
														[]any{alSym("set!"), alSym("needs_bar"), 1},
													},
												},
											},
										},
									},
								},
							},
						},
					},
					[]any{alSym("if"), []any{alSym("=="), alSym("needs_bar"), 0}, []any{alSym("ret"), alSym("sn")}},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("out"),
								alSym("val"),
								[]any{
									alSym("call"),
									"rt_str_alloc",
									[]any{alSym("+"), []any{alSym("+"), alSym("slen"), alSym("esc_extra")}, 2},
								},
							},
							[]any{
								alSym("sp2"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("sn")}, 2}, 16},
							},
							[]any{
								alSym("op2"),
								alSym("i64"),
								[]any{alSym("+"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}, 16},
							},
							[]any{alSym("wp"), alSym("i64"), 1},
							[]any{alSym("j"), alSym("i64"), 0},
						},
						[]any{
							alSym("store"),
							alSym("i8"),
							[]any{alSym("i64->ptr"), alSym("op2")},
							0,
							[]any{alSym("trunc"), alSym("i8"), 124},
						},
						[]any{
							alSym("while"),
							[]any{alSym("<"), alSym("j"), alSym("slen")},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("c"),
										alSym("i64"),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("sp2")}, alSym("j")},
										},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("or"), []any{alSym("=="), alSym("c"), 124}, []any{alSym("=="), alSym("c"), 92}},
									[]any{
										alSym("progn"),
										[]any{
											alSym("store"),
											alSym("i8"),
											[]any{alSym("i64->ptr"), alSym("op2")},
											alSym("wp"),
											[]any{alSym("trunc"), alSym("i8"), 92},
										},
										[]any{
											alSym("store"),
											alSym("i8"),
											[]any{alSym("i64->ptr"), alSym("op2")},
											[]any{alSym("+"), alSym("wp"), 1},
											[]any{alSym("trunc"), alSym("i8"), alSym("c")},
										},
										[]any{alSym("set!"), alSym("wp"), []any{alSym("+"), alSym("wp"), 2}},
									},
									[]any{
										alSym("progn"),
										[]any{
											alSym("store"),
											alSym("i8"),
											[]any{alSym("i64->ptr"), alSym("op2")},
											alSym("wp"),
											[]any{alSym("trunc"), alSym("i8"), alSym("c")},
										},
										[]any{alSym("set!"), alSym("wp"), []any{alSym("+"), alSym("wp"), 1}},
									},
								},
							},
							[]any{alSym("set!"), alSym("j"), []any{alSym("+"), alSym("j"), 1}},
						},
						[]any{
							alSym("store"),
							alSym("i8"),
							[]any{alSym("i64->ptr"), alSym("op2")},
							alSym("wp"),
							[]any{alSym("trunc"), alSym("i8"), 124},
						},
						[]any{alSym("ret"), alSym("out")},
					},
				},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_fmt_tag_len",
			[]any{[]any{alSym("pfx"), alSym("val")}, []any{alSym("n"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("ns"), alSym("val"), []any{alSym("call"), "rt_w1d_u64_to_str", alSym("n")}},
					[]any{
						alSym("s1"),
						alSym("val"),
						[]any{alSym("call"), "rt_str_append2", alSym("pfx"), alSym("ns")},
					},
				},
				[]any{alSym("tailcall"), "rt_str_append2", alSym("s1"), []any{alSym("data"), "rt_d_fmt_gt"}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_join_rev_chunks",
			[]any{[]any{alSym("rchunks"), alSym("val")}, []any{alSym("tot_len"), alSym("i64")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("<="), alSym("tot_len"), 0},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_empty"}},
			},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("out"), alSym("val"), []any{alSym("call"), "rt_str_alloc", alSym("tot_len")}},
					[]any{alSym("oo"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("out")}, 2}},
					[]any{alSym("pos"), alSym("i64"), alSym("tot_len")},
					[]any{alSym("cur"), alSym("val"), alSym("rchunks")},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("cp"),
								alSym("ptr"),
								[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
							},
							[]any{alSym("s"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 8}},
							[]any{alSym("tl"), alSym("val"), []any{alSym("load"), alSym("val"), alSym("cp"), 16}},
							[]any{alSym("os"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}},
							[]any{
								alSym("slen"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("os")}, 8},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">"), alSym("slen"), 0},
							[]any{
								alSym("progn"),
								[]any{alSym("set!"), alSym("pos"), []any{alSym("-"), alSym("pos"), alSym("slen")}},
								[]any{
									alSym("memcpy"),
									[]any{alSym("i64->ptr"), []any{alSym("+"), []any{alSym("+"), alSym("oo"), 16}, alSym("pos")}},
									[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("os"), 16}},
									alSym("slen"),
								},
							},
						},
						[]any{alSym("set!"), alSym("cur"), alSym("tl")},
					},
				},
				[]any{alSym("ret"), alSym("out")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_fmt_list",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{
						alSym("stk"),
						alSym("val"),
						[]any{
							alSym("call"),
							"rt_b_cons",
							[]any{alSym("call"), "rt_b_cons", []any{alSym("fix-word"), 8}, alSym("x")},
							[]any{nil},
						},
					},
					[]any{alSym("out"), alSym("val"), []any{nil}},
					[]any{alSym("tot"), alSym("i64"), 0},
				},
				[]any{
					alSym("while"),
					[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("stk")}, 7}, 1},
					[]any{
						alSym("let*"),
						[]any{
							[]any{
								alSym("ent"),
								alSym("val"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("stk")}, 1}},
									8,
								},
							},
							[]any{
								alSym("rest"),
								alSym("val"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("stk")}, 1}},
									16,
								},
							},
							[]any{
								alSym("tag"),
								alSym("i64"),
								[]any{
									alSym("load"),
									alSym("i64"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("ent")}, 1}},
									8,
								},
							},
							[]any{
								alSym("item"),
								alSym("val"),
								[]any{
									alSym("load"),
									alSym("val"),
									[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("ent")}, 1}},
									16,
								},
							},
						},
						[]any{alSym("set!"), alSym("stk"), alSym("rest")},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("tag"), 0},
							[]any{
								alSym("progn"),
								[]any{
									alSym("set!"),
									alSym("out"),
									[]any{alSym("call"), "rt_b_cons", alSym("item"), alSym("out")},
								},
								[]any{
									alSym("set!"),
									alSym("tot"),
									[]any{
										alSym("+"),
										alSym("tot"),
										[]any{
											alSym("load"),
											alSym("i64"),
											[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("item")}, 2}},
											8,
										},
									},
								},
							},
							[]any{
								alSym("if"),
								[]any{alSym("!="), []any{alSym("and"), []any{alSym("val->i64"), alSym("item")}, 7}, 1},
								[]any{
									alSym("let"),
									[]any{[]any{alSym("s"), alSym("val"), []any{alSym("call"), "rt_w1d_fmt_inner", alSym("item")}}},
									[]any{alSym("set!"), alSym("out"), []any{alSym("call"), "rt_b_cons", alSym("s"), alSym("out")}},
									[]any{
										alSym("set!"),
										alSym("tot"),
										[]any{
											alSym("+"),
											alSym("tot"),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("s")}, 2}},
												8,
											},
										},
									},
								},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("hd"),
											alSym("val"),
											[]any{
												alSym("load"),
												alSym("val"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("item")}, 1}},
												8,
											},
										},
										[]any{
											alSym("tl"),
											alSym("val"),
											[]any{
												alSym("load"),
												alSym("val"),
												[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("item")}, 1}},
												16,
											},
										},
										[]any{alSym("isq"), alSym("i64"), 0},
									},
									[]any{
										alSym("if"),
										[]any{
											alSym("and"),
											[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("hd")}, 7}, 3},
											[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("tl")}, 7}, 1},
											[]any{
												alSym("=="),
												[]any{
													alSym("val->i64"),
													[]any{
														alSym("load"),
														alSym("val"),
														[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("tl")}, 1}},
														16,
													},
												},
												7,
											},
										},
										[]any{
											alSym("let*"),
											[]any{
												[]any{
													alSym("sn"),
													alSym("val"),
													[]any{
														alSym("load"),
														alSym("val"),
														[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("hd")}, 3}},
														8,
													},
												},
												[]any{alSym("sn_i"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("sn")}, 2}},
											},
											[]any{
												alSym("if"),
												[]any{
													alSym("and"),
													[]any{
														alSym("=="),
														[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("sn_i")}, 8},
														5,
													},
													[]any{
														alSym("=="),
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{
																alSym("load"),
																alSym("i8"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sn_i"), 16}},
																0,
															},
														},
														113,
													},
													[]any{
														alSym("=="),
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{
																alSym("load"),
																alSym("i8"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sn_i"), 16}},
																1,
															},
														},
														117,
													},
													[]any{
														alSym("=="),
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{
																alSym("load"),
																alSym("i8"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sn_i"), 16}},
																2,
															},
														},
														111,
													},
													[]any{
														alSym("=="),
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{
																alSym("load"),
																alSym("i8"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sn_i"), 16}},
																3,
															},
														},
														116,
													},
													[]any{
														alSym("=="),
														[]any{
															alSym("zext"),
															alSym("i64"),
															[]any{
																alSym("load"),
																alSym("i8"),
																[]any{alSym("i64->ptr"), []any{alSym("+"), alSym("sn_i"), 16}},
																4,
															},
														},
														101,
													},
												},
												[]any{alSym("set!"), alSym("isq"), 1},
											},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("=="), alSym("isq"), 1},
										[]any{
											alSym("progn"),
											[]any{
												alSym("set!"),
												alSym("out"),
												[]any{alSym("call"), "rt_b_cons", []any{alSym("data"), "rt_d_fmt_squote"}, alSym("out")},
											},
											[]any{alSym("set!"), alSym("tot"), []any{alSym("+"), alSym("tot"), 1}},
											[]any{
												alSym("set!"),
												alSym("stk"),
												[]any{
													alSym("call"),
													"rt_b_cons",
													[]any{
														alSym("call"),
														"rt_b_cons",
														[]any{alSym("fix-word"), 8},
														[]any{
															alSym("load"),
															alSym("val"),
															[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("tl")}, 1}},
															8,
														},
													},
													alSym("stk"),
												},
											},
										},
										[]any{
											alSym("let"),
											[]any{
												[]any{alSym("rl"), alSym("val"), []any{nil}},
												[]any{alSym("cur"), alSym("val"), alSym("item")},
												[]any{alSym("fst"), alSym("i64"), 1},
											},
											[]any{
												alSym("set!"),
												alSym("out"),
												[]any{alSym("call"), "rt_b_cons", []any{alSym("data"), "rt_d_lparen"}, alSym("out")},
											},
											[]any{alSym("set!"), alSym("tot"), []any{alSym("+"), alSym("tot"), 1}},
											[]any{
												alSym("while"),
												[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("cur")}, 7}, 1},
												[]any{
													alSym("let"),
													[]any{
														[]any{
															alSym("el"),
															alSym("val"),
															[]any{
																alSym("load"),
																alSym("val"),
																[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
																8,
															},
														},
													},
													[]any{alSym("set!"), alSym("rl"), []any{alSym("call"), "rt_b_cons", alSym("el"), alSym("rl")}},
													[]any{
														alSym("set!"),
														alSym("cur"),
														[]any{
															alSym("load"),
															alSym("val"),
															[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("cur")}, 1}},
															16,
														},
													},
												},
											},
											[]any{
												alSym("set!"),
												alSym("stk"),
												[]any{
													alSym("call"),
													"rt_b_cons",
													[]any{
														alSym("call"),
														"rt_b_cons",
														[]any{alSym("fix-word"), 0},
														[]any{alSym("data"), "rt_d_rparen"},
													},
													alSym("stk"),
												},
											},
											[]any{
												alSym("if"),
												[]any{alSym("!="), []any{alSym("val->i64"), alSym("cur")}, 7},
												[]any{
													alSym("progn"),
													[]any{
														alSym("set!"),
														alSym("stk"),
														[]any{
															alSym("call"),
															"rt_b_cons",
															[]any{alSym("call"), "rt_b_cons", []any{alSym("fix-word"), 8}, alSym("cur")},
															alSym("stk"),
														},
													},
													[]any{
														alSym("set!"),
														alSym("stk"),
														[]any{
															alSym("call"),
															"rt_b_cons",
															[]any{alSym("call"), "rt_b_cons", []any{alSym("fix-word"), 0}, []any{alSym("data"), "rt_d_dot"}},
															alSym("stk"),
														},
													},
												},
											},
											[]any{
												alSym("while"),
												[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("rl")}, 7}, 1},
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("fst"), 0},
													[]any{
														alSym("set!"),
														alSym("stk"),
														[]any{
															alSym("call"),
															"rt_b_cons",
															[]any{alSym("call"), "rt_b_cons", []any{alSym("fix-word"), 0}, []any{alSym("data"), "rt_d_sp"}},
															alSym("stk"),
														},
													},
												},
												[]any{
													alSym("set!"),
													alSym("stk"),
													[]any{
														alSym("call"),
														"rt_b_cons",
														[]any{
															alSym("call"),
															"rt_b_cons",
															[]any{alSym("fix-word"), 8},
															[]any{
																alSym("load"),
																alSym("val"),
																[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("rl")}, 1}},
																8,
															},
														},
														alSym("stk"),
													},
												},
												[]any{alSym("set!"), alSym("fst"), 0},
												[]any{
													alSym("set!"),
													alSym("rl"),
													[]any{
														alSym("load"),
														alSym("val"),
														[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("rl")}, 1}},
														16,
													},
												},
											},
										},
									},
								},
							},
						},
					},
				},
				[]any{alSym("tailcall"), "rt_w1d_join_rev_chunks", alSym("out"), alSym("tot")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_w1d_fmt_inner",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}},
					[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("w"), 7},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_nil"}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("w"), []any{alSym("val->i64"), []any{alSym("true")}}},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_t"}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 0},
					[]any{alSym("tailcall"), "rt_b_number_to_string", alSym("x")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 6},
					[]any{alSym("tailcall"), "rt_b_number_to_string", alSym("x")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 2},
					[]any{alSym("tailcall"), "rt_w1d_quote_bytes", alSym("x"), 0},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 3},
					[]any{alSym("tailcall"), "rt_w1d_fmt_sym", alSym("x")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 4},
					[]any{alSym("ret"), []any{alSym("data"), "rt_d_clo_str"}},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 1},
					[]any{alSym("tailcall"), "rt_w1d_fmt_list", alSym("x")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 5},
					[]any{
						alSym("let*"),
						[]any{
							[]any{alSym("op_i"), alSym("i64"), []any{alSym("-"), alSym("w"), 5}},
							[]any{
								alSym("hdr"),
								alSym("i64"),
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("op_i")}, 0},
							},
							[]any{alSym("sub"), alSym("i64"), []any{alSym("and"), alSym("hdr"), 248}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 216},
							[]any{alSym("ret"), []any{alSym("call-rt"), "rt_b_f64_to_str", alSym("x")}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 200},
							[]any{alSym("tailcall"), "rt_w1d_quote_bytes", alSym("x"), 1},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 168},
							[]any{
								alSym("tailcall"),
								"rt_w1d_fmt_tag_len",
								[]any{alSym("data"), "rt_d_fmt_map_pfx"},
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("op_i")}, 8},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 136},
							[]any{
								alSym("tailcall"),
								"rt_w1d_fmt_tag_len",
								[]any{alSym("data"), "rt_d_fmt_i64v_pfx"},
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("op_i")}, 8},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 56},
							[]any{
								alSym("tailcall"),
								"rt_w1d_fmt_tag_len",
								[]any{alSym("data"), "rt_d_fmt_f64v_pfx"},
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("op_i")}, 8},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 88},
							[]any{
								alSym("tailcall"),
								"rt_w1d_fmt_tag_len",
								[]any{alSym("data"), "rt_d_fmt_f32v_pfx"},
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("op_i")}, 8},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 184},
							[]any{
								alSym("tailcall"),
								"rt_w1d_fmt_tag_len",
								[]any{alSym("data"), "rt_d_fmt_i32v_pfx"},
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("op_i")}, 8},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 248},
							[]any{
								alSym("tailcall"),
								"rt_w1d_fmt_tag_len",
								[]any{alSym("data"), "rt_d_fmt_u8v_pfx"},
								[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("op_i")}, 8},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 176},
							[]any{alSym("ret"), []any{alSym("data"), "rt_d_fmt_fut"}},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 72},
							[]any{
								alSym("let*"),
								[]any{
									[]any{
										alSym("pv"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("op_i")}, 8},
									},
									[]any{
										alSym("ns"),
										alSym("val"),
										[]any{alSym("call"), "rt_w1d_u64_to_str", []any{alSym("shr"), alSym("pv"), 32}},
									},
									[]any{
										alSym("ls"),
										alSym("val"),
										[]any{alSym("call"), "rt_w1d_u64_to_str", []any{alSym("and"), alSym("pv"), 4294967295}},
									},
									[]any{
										alSym("s1"),
										alSym("val"),
										[]any{alSym("call"), "rt_str_append2", []any{alSym("data"), "rt_d_fmt_pid_pfx"}, alSym("ns")},
									},
									[]any{
										alSym("s2"),
										alSym("val"),
										[]any{alSym("call"), "rt_str_append2", alSym("s1"), []any{alSym("data"), "rt_d_fmt_dotch"}},
									},
									[]any{
										alSym("s3"),
										alSym("val"),
										[]any{alSym("call"), "rt_str_append2", alSym("s2"), alSym("ls")},
									},
								},
								[]any{alSym("tailcall"), "rt_str_append2", alSym("s3"), []any{alSym("data"), "rt_d_fmt_gt"}},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 104},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("n"),
										alSym("i64"),
										[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("op_i")}, 8},
									},
									[]any{
										alSym("rchunks"),
										alSym("val"),
										[]any{alSym("call"), "rt_b_cons", []any{alSym("data"), "rt_d_vec_open"}, []any{nil}},
									},
									[]any{alSym("tot"), alSym("i64"), 2},
									[]any{alSym("i"), alSym("i64"), 0},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("i"), alSym("n")},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("i"), 0},
										[]any{
											alSym("progn"),
											[]any{
												alSym("set!"),
												alSym("rchunks"),
												[]any{alSym("call"), "rt_b_cons", []any{alSym("data"), "rt_d_sp"}, alSym("rchunks")},
											},
											[]any{alSym("set!"), alSym("tot"), []any{alSym("+"), alSym("tot"), 1}},
										},
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{
												alSym("el"),
												alSym("val"),
												[]any{
													alSym("loadx"),
													alSym("val"),
													[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("x")}, 5}},
													alSym("i"),
													8,
													16,
												},
											},
											[]any{alSym("es"), alSym("val"), []any{alSym("call"), "rt_b_format_sexp", alSym("el")}},
										},
										[]any{
											alSym("set!"),
											alSym("rchunks"),
											[]any{alSym("call"), "rt_b_cons", alSym("es"), alSym("rchunks")},
										},
										[]any{
											alSym("set!"),
											alSym("tot"),
											[]any{
												alSym("+"),
												alSym("tot"),
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("es")}, 2}},
													8,
												},
											},
										},
										[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
									},
								},
								[]any{
									alSym("set!"),
									alSym("rchunks"),
									[]any{alSym("call"), "rt_b_cons", []any{alSym("data"), "rt_d_rparen"}, alSym("rchunks")},
								},
								[]any{
									alSym("tailcall"),
									"rt_w1d_join_rev_chunks",
									alSym("rchunks"),
									[]any{alSym("+"), alSym("tot"), 1},
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("or"), []any{alSym("=="), alSym("sub"), 120}, []any{alSym("=="), alSym("sub"), 152}},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("n"),
										alSym("i64"),
										[]any{alSym("shr"), []any{alSym("-"), []any{alSym("shr"), alSym("hdr"), 8}, 8}, 3},
									},
									[]any{
										alSym("rchunks"),
										alSym("val"),
										[]any{alSym("call"), "rt_b_cons", []any{alSym("data"), "rt_d_vec_open"}, []any{nil}},
									},
									[]any{alSym("tot"), alSym("i64"), 2},
									[]any{alSym("i"), alSym("i64"), 0},
								},
								[]any{
									alSym("while"),
									[]any{alSym("<"), alSym("i"), alSym("n")},
									[]any{
										alSym("if"),
										[]any{alSym(">"), alSym("i"), 0},
										[]any{
											alSym("progn"),
											[]any{
												alSym("set!"),
												alSym("rchunks"),
												[]any{alSym("call"), "rt_b_cons", []any{alSym("data"), "rt_d_sp"}, alSym("rchunks")},
											},
											[]any{alSym("set!"), alSym("tot"), []any{alSym("+"), alSym("tot"), 1}},
										},
									},
									[]any{
										alSym("let*"),
										[]any{
											[]any{alSym("oc"), alSym("i64"), []any{alSym("-"), []any{alSym("val->i64"), alSym("x")}, 5}},
											[]any{
												alSym("el"),
												alSym("val"),
												[]any{
													alSym("if"),
													[]any{alSym("=="), alSym("i"), 0},
													[]any{alSym("load"), alSym("val"), []any{alSym("i64->ptr"), alSym("oc")}, 8},
													[]any{
														alSym("if"),
														[]any{alSym("=="), alSym("sub"), 120},
														[]any{
															alSym("call"),
															"rt_f64_box",
															[]any{alSym("loadx"), alSym("f64"), []any{alSym("i64->ptr"), alSym("oc")}, alSym("i"), 8, 8},
														},
														[]any{
															alSym("call"),
															"rt_w1d_i64_to_val",
															[]any{alSym("loadx"), alSym("i64"), []any{alSym("i64->ptr"), alSym("oc")}, alSym("i"), 8, 8},
														},
													},
												},
											},
											[]any{alSym("es"), alSym("val"), []any{alSym("call"), "rt_b_format_sexp", alSym("el")}},
										},
										[]any{
											alSym("set!"),
											alSym("rchunks"),
											[]any{alSym("call"), "rt_b_cons", alSym("es"), alSym("rchunks")},
										},
										[]any{
											alSym("set!"),
											alSym("tot"),
											[]any{
												alSym("+"),
												alSym("tot"),
												[]any{
													alSym("load"),
													alSym("i64"),
													[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("es")}, 2}},
													8,
												},
											},
										},
										[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
									},
								},
								[]any{
									alSym("set!"),
									alSym("rchunks"),
									[]any{alSym("call"), "rt_b_cons", []any{alSym("data"), "rt_d_rparen"}, alSym("rchunks")},
								},
								[]any{
									alSym("tailcall"),
									"rt_w1d_join_rev_chunks",
									alSym("rchunks"),
									[]any{alSym("+"), alSym("tot"), 1},
								},
							},
						},
					},
				},
				[]any{alSym("ret"), []any{alSym("data"), "rt_d_obj_str"}},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_format_sexp",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("if"),
				[]any{alSym("=="), []any{alSym("and"), []any{alSym("val->i64"), alSym("x")}, 7}, 1},
				[]any{alSym("tailcall"), "rt_w1d_fmt_list", alSym("x")},
			},
			[]any{alSym("tailcall"), "rt_w1d_fmt_inner", alSym("x")},
		},
		[]any{
			alSym("routine"),
			"rt_b_str",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let*"),
				[]any{
					[]any{alSym("w"), alSym("i64"), []any{alSym("val->i64"), alSym("x")}},
					[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), alSym("w"), 7}},
				},
				[]any{alSym("if"), []any{alSym("=="), alSym("tg"), 2}, []any{alSym("ret"), alSym("x")}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 0},
					[]any{alSym("tailcall"), "rt_b_number_to_string", alSym("x")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 6},
					[]any{alSym("tailcall"), "rt_b_number_to_string", alSym("x")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("or"), []any{alSym("=="), alSym("tg"), 3}, []any{alSym("=="), alSym("w"), 7}},
					[]any{alSym("tailcall"), "rt_b_symbol_to_string", alSym("x")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 5},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sub"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), alSym("w"), 5}},
										0,
									},
									248,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 200},
							[]any{alSym("tailcall"), "rt_b_slice_to_string", alSym("x")},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 216},
							[]any{alSym("ret"), []any{alSym("call-rt"), "rt_b_f64_to_str", alSym("x")}},
						},
					},
				},
				[]any{alSym("tailcall"), "rt_b_format_sexp", alSym("x")},
			},
		},
		[]any{
			alSym("routine"),
			"rt_b_sym",
			[]any{[]any{alSym("x"), alSym("val")}},
			alSym("->"),
			[]any{alSym("val")},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("tg"), alSym("i64"), []any{alSym("and"), []any{alSym("val->i64"), alSym("x")}, 7}}},
				[]any{alSym("if"), []any{alSym("=="), alSym("tg"), 3}, []any{alSym("ret"), alSym("x")}},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 2},
					[]any{alSym("tailcall"), "rt_b_string_to_symbol", alSym("x")},
				},
				[]any{
					alSym("if"),
					[]any{alSym("=="), alSym("tg"), 5},
					[]any{
						alSym("let"),
						[]any{
							[]any{
								alSym("sub"),
								alSym("i64"),
								[]any{
									alSym("and"),
									[]any{
										alSym("load"),
										alSym("i64"),
										[]any{alSym("i64->ptr"), []any{alSym("-"), []any{alSym("val->i64"), alSym("x")}, 5}},
										0,
									},
									248,
								},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym("=="), alSym("sub"), 200},
							[]any{alSym("tailcall"), "rt_b_slice_to_symbol", alSym("x")},
						},
					},
				},
				[]any{
					alSym("call-void"),
					"rt_err_expects",
					[]any{alSym("data"), "rt_d_ef_sym"},
					[]any{alSym("val->i64"), alSym("x")},
				},
				[]any{alSym("ret"), []any{nil}},
			},
		},
	}
}

// Builds an x86-64 elementwise kernel d[i] = x[i] OP y[i] (or x[i] OP s, s broadcast from the expression `bcast` over
// the f64 param sc) over n lanes: four W-byte vector steps per iteration, single vector steps, then scalar lanes via
// `tail`. W = 32 (AVX/AVX2, ending in vzeroupper) or 16 (SSE2); per-lane ops make every width match the portable code.
// The 16-byte body is also the AArch64 arm (NEON).
func xaAirRtW1dX64EwRoutine(rname any, vop any, vt any, w any, shGrp any, shVec any, msk any, esz any, bcast any, tail any) any {
	step := func() any {
		if alTruthy(bcast) {
			return []any{
				alSym("vstore"),
				vt,
				alSym("d"),
				alSym("off"),
				[]any{vop, []any{alSym("vload"), vt, alSym("x"), alSym("off")}, alSym("vs")},
			}
		} else {
			return []any{
				alSym("vstore"),
				vt,
				alSym("d"),
				alSym("off"),
				[]any{
					vop,
					[]any{alSym("vload"), vt, alSym("x"), alSym("off")},
					[]any{alSym("vload"), vt, alSym("y"), alSym("off")},
				},
			}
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
			return []any{
				[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), esz}},
				[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), esz}},
			}
		} else {
			return []any{
				[]any{alSym("set!"), alSym("d"), []any{alSym("ptr+"), alSym("d"), esz}},
				[]any{alSym("set!"), alSym("x"), []any{alSym("ptr+"), alSym("x"), esz}},
				[]any{alSym("set!"), alSym("y"), []any{alSym("ptr+"), alSym("y"), esz}},
			}
		}
	}()
	grpLoop := append(
		[]any{alSym("while"), []any{alSym(">"), alSym("k"), 0}, s0, s1, s2, s3},
		append(
			xaAirRtW1dX64SubstSymList(adv4, alSym("grp"), (4 * w)),
			[]any{[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}}},
		),
	)
	vecLoop := append(
		[]any{alSym("while"), []any{alSym(">"), alSym("k"), 0}, s0},
		append(
			xaAirRtW1dX64SubstSymList(adv1, alSym("vw"), w),
			[]any{[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}}},
		),
	)
	tailLoop := append(
		[]any{alSym("while"), []any{alSym(">"), alSym("k"), 0}, tail},
		append(adve, []any{[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}}}),
	)
	vsBind := func() any { if alTruthy(bcast) { return []any{[]any{alSym("vs"), vt, []any{alSym("vbcast"), vt, bcast}}} }; return nil }()
	body := append(
		[]any{
			[]any{alSym("set!"), alSym("k"), []any{alSym("shr"), alSym("n"), shGrp}},
			grpLoop,
			[]any{alSym("set!"), alSym("k"), []any{alSym("and"), []any{alSym("shr"), alSym("n"), shVec}, 3}},
			vecLoop,
		},
		append(
			func() any { if (w == 32) { return []any{[]any{alSym("vzeroupper")}} }; return nil }(),
			[]any{
				[]any{alSym("set!"), alSym("k"), []any{alSym("and"), alSym("n"), msk}},
				tailLoop,
				[]any{alSym("ret")},
			},
		),
	)
	params := func() any {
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
	binds := append(
		[]any{
			[]any{alSym("d"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("dp")}},
			[]any{alSym("x"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("xp")}},
		},
		append(
			func() any { if alTruthy(bcast) { return nil }; return []any{[]any{alSym("y"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("yp")}}} }(),
			append([]any{[]any{alSym("k"), alSym("i64"), 0}}, vsBind),
		),
	)
	return []any{
		alSym("routine"),
		rname,
		params,
		alSym("->"),
		nil,
		[]any{alSym("attrs"), alSym("noguard")},
		alCons(alSym("impl"), alCons([]any{alSym("x86-64"), alCons(alSym("let"), alCons(binds, body))}, func() any {
			if (w == 16) {
				return []any{
					[]any{alSym("aarch64"), alCons(alSym("let"), alCons(binds, body))},
					[]any{alSym("portable"), []any{alSym("ret")}},
				}
			} else {
				return []any{[]any{alSym("portable"), []any{alSym("ret")}}}
			}
		}())),
	}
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
			return xaAirRtW1dX64SubstWalk(alCons(alCons(alHead(up), alCons(built, alTail(up))), alTail(alTail(stk))), from, to_2)
		}
	} else if pairp(alHead(pending)) {
		return xaAirRtW1dX64SubstWalk(alCons(alCons(alHead(pending), nil), alCons(alCons(alTail(pending), done), alTail(stk))), from, to_2)
	} else {
		x := alHead(pending)
		return xaAirRtW1dX64SubstWalk(alCons(alCons(alTail(pending), alCons(func() any { if alEq(x, from) { return to_2 }; return x }(), done)), alTail(stk)), from, to_2)
	}
}

// Returns the generated x86-64 elementwise kernels (AVX2 and SSE2 variants) behind the f64/f32/i32 vector add/mul/
// scale lane routines.
func xaAirRtW1dX64EwRoutines() any {
	return []any{
		xaAirRtW1dX64EwRoutine("rt_w1x_f64_add_avx", alSym("vadd"), []any{alSym("vec"), alSym("f64"), 4}, 32, 4, 2, 3, 8, nil, []any{
			alSym("store"),
			alSym("f64"),
			alSym("d"),
			0,
			[]any{
				alSym("fadd"),
				[]any{alSym("load"), alSym("f64"), alSym("x"), 0},
				[]any{alSym("load"), alSym("f64"), alSym("y"), 0},
			},
		}),
		xaAirRtW1dX64EwRoutine("rt_w1x_f64_add_sse", alSym("vadd"), []any{alSym("vec"), alSym("f64"), 2}, 16, 3, 1, 1, 8, nil, []any{
			alSym("store"),
			alSym("f64"),
			alSym("d"),
			0,
			[]any{
				alSym("fadd"),
				[]any{alSym("load"), alSym("f64"), alSym("x"), 0},
				[]any{alSym("load"), alSym("f64"), alSym("y"), 0},
			},
		}),
		xaAirRtW1dX64EwRoutine("rt_w1x_f64_mul_avx", alSym("vmul"), []any{alSym("vec"), alSym("f64"), 4}, 32, 4, 2, 3, 8, nil, []any{
			alSym("store"),
			alSym("f64"),
			alSym("d"),
			0,
			[]any{
				alSym("fmul"),
				[]any{alSym("load"), alSym("f64"), alSym("x"), 0},
				[]any{alSym("load"), alSym("f64"), alSym("y"), 0},
			},
		}),
		xaAirRtW1dX64EwRoutine("rt_w1x_f64_mul_sse", alSym("vmul"), []any{alSym("vec"), alSym("f64"), 2}, 16, 3, 1, 1, 8, nil, []any{
			alSym("store"),
			alSym("f64"),
			alSym("d"),
			0,
			[]any{
				alSym("fmul"),
				[]any{alSym("load"), alSym("f64"), alSym("x"), 0},
				[]any{alSym("load"), alSym("f64"), alSym("y"), 0},
			},
		}),
		xaAirRtW1dX64EwRoutine("rt_w1x_f64_scale_avx", alSym("vmul"), []any{alSym("vec"), alSym("f64"), 4}, 32, 4, 2, 3, 8, alSym("sc"), []any{
			alSym("store"),
			alSym("f64"),
			alSym("d"),
			0,
			[]any{alSym("fmul"), []any{alSym("load"), alSym("f64"), alSym("x"), 0}, alSym("sc")},
		}),
		xaAirRtW1dX64EwRoutine("rt_w1x_f64_scale_sse", alSym("vmul"), []any{alSym("vec"), alSym("f64"), 2}, 16, 3, 1, 1, 8, alSym("sc"), []any{
			alSym("store"),
			alSym("f64"),
			alSym("d"),
			0,
			[]any{alSym("fmul"), []any{alSym("load"), alSym("f64"), alSym("x"), 0}, alSym("sc")},
		}),
		xaAirRtW1dX64EwRoutine("rt_w1x_f32_add_avx", alSym("vadd"), []any{alSym("vec"), alSym("f32"), 8}, 32, 5, 3, 7, 4, nil, []any{
			alSym("store"),
			alSym("f32"),
			alSym("d"),
			0,
			[]any{
				alSym("f32-add"),
				[]any{alSym("load"), alSym("f32"), alSym("x"), 0},
				[]any{alSym("load"), alSym("f32"), alSym("y"), 0},
			},
		}),
		xaAirRtW1dX64EwRoutine("rt_w1x_f32_add_sse", alSym("vadd"), []any{alSym("vec"), alSym("f32"), 4}, 16, 4, 2, 3, 4, nil, []any{
			alSym("store"),
			alSym("f32"),
			alSym("d"),
			0,
			[]any{
				alSym("f32-add"),
				[]any{alSym("load"), alSym("f32"), alSym("x"), 0},
				[]any{alSym("load"), alSym("f32"), alSym("y"), 0},
			},
		}),
		xaAirRtW1dX64EwRoutine("rt_w1x_f32_scale_avx", alSym("vmul"), []any{alSym("vec"), alSym("f32"), 8}, 32, 5, 3, 7, 4, []any{alSym("f64->f32"), alSym("sc")}, []any{
			alSym("store"),
			alSym("f32"),
			alSym("d"),
			0,
			[]any{
				alSym("f32-mul"),
				[]any{alSym("load"), alSym("f32"), alSym("x"), 0},
				[]any{alSym("f64->f32"), alSym("sc")},
			},
		}),
		xaAirRtW1dX64EwRoutine("rt_w1x_f32_scale_sse", alSym("vmul"), []any{alSym("vec"), alSym("f32"), 4}, 16, 4, 2, 3, 4, []any{alSym("f64->f32"), alSym("sc")}, []any{
			alSym("store"),
			alSym("f32"),
			alSym("d"),
			0,
			[]any{
				alSym("f32-mul"),
				[]any{alSym("load"), alSym("f32"), alSym("x"), 0},
				[]any{alSym("f64->f32"), alSym("sc")},
			},
		}),
		xaAirRtW1dX64EwRoutine("rt_w1x_i32_add_avx", alSym("vadd"), []any{alSym("vec"), alSym("i32"), 8}, 32, 5, 3, 7, 4, nil, []any{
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
		}),
		xaAirRtW1dX64EwRoutine("rt_w1x_i32_add_sse", alSym("vadd"), []any{alSym("vec"), alSym("i32"), 4}, 16, 4, 2, 3, 4, nil, []any{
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
		}),
	}
}

// Names of the 16-byte SSE2 kernels whose x86-64 body is also their AArch64 (NEON) arm, unchanged.
func xaAirRtW1dA64Shared() any {
	return []any{"rt_w1x_f64_sum_sse", "rt_w1x_f64_dot_sse", "rt_w1x_f64_axpy_sse"}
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
		return xaAirRtW1dShareX64Arms(names, alTail(forms), alCons(func() any { if alTruthy(xaAirRtW1dInListP(nth(1, f), names)) { return xaAirRtW1dAddA64Arm(f) }; return f }(), acc))
	}
}

// Number of routine forms in `forms` named `name`.
func xaAirRtW1dNameCount(forms any, name any, n any) any {
	if (forms == nil) {
		return n
	} else {
		return xaAirRtW1dNameCount(alTail(forms), name, func() any { if alEqual(nth(1, alHead(forms)), name) { return alWrap((n + 1)) }; return n }())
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

// Returns the register-resident SIMD kernels behind the f64/f32/i32/u8 vector primitives and byte scans. Each keeps the
// exact lane grouping and reduction order of its portable caller (and of the legacy x86-64 runtime), so results are
// bit-identical; 256-bit (AVX2) regions end in a single vzeroupper. AArch64 mirrors the AVX2+FMA order
// (rt_has_avx2_fma = 1): the `_avx` routines carry 128-bit NEON arms of the same order and the 16-byte SSE2 bodies
// double as NEON arms (xa-air-rt-w1d-a64-shared). Only the x86-64 and aarch64 arms of the callers' `impl` forms reach
// them, so their portable arms are unreachable stubs.
func xaAirRtW1dX64SimdRoutines() any {
	return xaAppendFast(
		xaAirRtW1dX64EwRoutines(),
		xaAirRtW1dShareX64Arms(xaAirRtW1dA64Shared(), []any{
			[]any{
				alSym("routine"),
				"rt_w1x_f64_sum_avx",
				[]any{[]any{alSym("p"), alSym("ptr")}, []any{alSym("m"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("f64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("impl"),
					[]any{
						alSym("x86-64"),
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("y0"),
									[]any{alSym("vec"), alSym("f64"), 4},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 4}},
								},
								[]any{
									alSym("y1"),
									[]any{alSym("vec"), alSym("f64"), 4},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 4}},
								},
								[]any{
									alSym("y2"),
									[]any{alSym("vec"), alSym("f64"), 4},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 4}},
								},
								[]any{
									alSym("y3"),
									[]any{alSym("vec"), alSym("f64"), 4},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 4}},
								},
								[]any{alSym("cur"), alSym("ptr"), alSym("p")},
								[]any{alSym("k"), alSym("i64"), 0},
								[]any{alSym("lim16"), alSym("i64"), []any{alSym("and"), alSym("m"), -16}},
								[]any{alSym("lim32"), alSym("i64"), []any{alSym("and"), alSym("m"), -32}},
								[]any{alSym("res"), alSym("f64"), []any{alSym("f"), 0.0}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("k"), alSym("lim32")},
								[]any{
									alSym("set!"),
									alSym("y0"),
									[]any{
										alSym("vadd"),
										alSym("y0"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cur"), 0},
									},
								},
								[]any{
									alSym("set!"),
									alSym("y1"),
									[]any{
										alSym("vadd"),
										alSym("y1"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cur"), 32},
									},
								},
								[]any{
									alSym("set!"),
									alSym("y2"),
									[]any{
										alSym("vadd"),
										alSym("y2"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cur"), 64},
									},
								},
								[]any{
									alSym("set!"),
									alSym("y3"),
									[]any{
										alSym("vadd"),
										alSym("y3"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cur"), 96},
									},
								},
								[]any{
									alSym("set!"),
									alSym("y0"),
									[]any{
										alSym("vadd"),
										alSym("y0"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cur"), 128},
									},
								},
								[]any{
									alSym("set!"),
									alSym("y1"),
									[]any{
										alSym("vadd"),
										alSym("y1"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cur"), 160},
									},
								},
								[]any{
									alSym("set!"),
									alSym("y2"),
									[]any{
										alSym("vadd"),
										alSym("y2"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cur"), 192},
									},
								},
								[]any{
									alSym("set!"),
									alSym("y3"),
									[]any{
										alSym("vadd"),
										alSym("y3"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cur"), 224},
									},
								},
								[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 256}},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 32}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("k"), alSym("lim16")},
								[]any{
									alSym("progn"),
									[]any{
										alSym("set!"),
										alSym("y0"),
										[]any{
											alSym("vadd"),
											alSym("y0"),
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cur"), 0},
										},
									},
									[]any{
										alSym("set!"),
										alSym("y1"),
										[]any{
											alSym("vadd"),
											alSym("y1"),
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cur"), 32},
										},
									},
									[]any{
										alSym("set!"),
										alSym("y2"),
										[]any{
											alSym("vadd"),
											alSym("y2"),
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cur"), 64},
										},
									},
									[]any{
										alSym("set!"),
										alSym("y3"),
										[]any{
											alSym("vadd"),
											alSym("y3"),
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cur"), 96},
										},
									},
									[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 128}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 16}},
								},
							},
							[]any{alSym("set!"), alSym("y0"), []any{alSym("vadd"), alSym("y0"), alSym("y1")}},
							[]any{alSym("set!"), alSym("y2"), []any{alSym("vadd"), alSym("y2"), alSym("y3")}},
							[]any{alSym("set!"), alSym("y0"), []any{alSym("vadd"), alSym("y0"), alSym("y2")}},
							[]any{
								alSym("while"),
								[]any{alSym("<="), []any{alSym("+"), alSym("k"), 4}, alSym("m")},
								[]any{
									alSym("set!"),
									alSym("y0"),
									[]any{
										alSym("vadd"),
										alSym("y0"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cur"), 0},
									},
								},
								[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 32}},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 4}},
							},
							[]any{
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
									alSym("let"),
									[]any{
										[]any{
											alSym("x"),
											[]any{alSym("vec"), alSym("f64"), 2},
											[]any{alSym("vadd"), alSym("lo"), alSym("hi")},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("<="), []any{alSym("+"), alSym("k"), 2}, alSym("m")},
										[]any{
											alSym("progn"),
											[]any{
												alSym("set!"),
												alSym("x"),
												[]any{
													alSym("vadd"),
													alSym("x"),
													[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cur"), 0},
												},
											},
											[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 16}},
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
									[]any{
										alSym("if"),
										[]any{alSym("<"), alSym("k"), alSym("m")},
										[]any{
											alSym("set!"),
											alSym("res"),
											[]any{alSym("fadd"), alSym("res"), []any{alSym("load"), alSym("f64"), alSym("cur"), 0}},
										},
									},
								},
							},
							[]any{alSym("ret"), alSym("res")},
						},
					},
					[]any{
						alSym("aarch64"),
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("a0"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("b0"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("a1"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("b1"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("a2"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("b2"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("a3"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("b3"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{alSym("cur"), alSym("ptr"), alSym("p")},
								[]any{alSym("k"), alSym("i64"), 0},
								[]any{alSym("lim16"), alSym("i64"), []any{alSym("and"), alSym("m"), -16}},
								[]any{alSym("res"), alSym("f64"), []any{alSym("f"), 0.0}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("k"), alSym("lim16")},
								[]any{
									alSym("set!"),
									alSym("a0"),
									[]any{
										alSym("vadd"),
										alSym("a0"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cur"), 0},
									},
								},
								[]any{
									alSym("set!"),
									alSym("b0"),
									[]any{
										alSym("vadd"),
										alSym("b0"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cur"), 16},
									},
								},
								[]any{
									alSym("set!"),
									alSym("a1"),
									[]any{
										alSym("vadd"),
										alSym("a1"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cur"), 32},
									},
								},
								[]any{
									alSym("set!"),
									alSym("b1"),
									[]any{
										alSym("vadd"),
										alSym("b1"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cur"), 48},
									},
								},
								[]any{
									alSym("set!"),
									alSym("a2"),
									[]any{
										alSym("vadd"),
										alSym("a2"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cur"), 64},
									},
								},
								[]any{
									alSym("set!"),
									alSym("b2"),
									[]any{
										alSym("vadd"),
										alSym("b2"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cur"), 80},
									},
								},
								[]any{
									alSym("set!"),
									alSym("a3"),
									[]any{
										alSym("vadd"),
										alSym("a3"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cur"), 96},
									},
								},
								[]any{
									alSym("set!"),
									alSym("b3"),
									[]any{
										alSym("vadd"),
										alSym("b3"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cur"), 112},
									},
								},
								[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 128}},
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
								[]any{
									alSym("set!"),
									alSym("a0"),
									[]any{
										alSym("vadd"),
										alSym("a0"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cur"), 0},
									},
								},
								[]any{
									alSym("set!"),
									alSym("b0"),
									[]any{
										alSym("vadd"),
										alSym("b0"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cur"), 16},
									},
								},
								[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 32}},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 4}},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("x"),
										[]any{alSym("vec"), alSym("f64"), 2},
										[]any{alSym("vadd"), alSym("a0"), alSym("b0")},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<="), []any{alSym("+"), alSym("k"), 2}, alSym("m")},
									[]any{
										alSym("progn"),
										[]any{
											alSym("set!"),
											alSym("x"),
											[]any{
												alSym("vadd"),
												alSym("x"),
												[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cur"), 0},
											},
										},
										[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 16}},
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
								[]any{
									alSym("if"),
									[]any{alSym("<"), alSym("k"), alSym("m")},
									[]any{
										alSym("set!"),
										alSym("res"),
										[]any{alSym("fadd"), alSym("res"), []any{alSym("load"), alSym("f64"), alSym("cur"), 0}},
									},
								},
							},
							[]any{alSym("ret"), alSym("res")},
						},
					},
					[]any{alSym("portable"), []any{alSym("ret"), []any{alSym("f"), 0.0}}},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1x_f64_sum_sse",
				[]any{[]any{alSym("p"), alSym("ptr")}, []any{alSym("m"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("f64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("impl"),
					[]any{
						alSym("x86-64"),
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("x0"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("x1"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("x2"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("x3"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{alSym("cur"), alSym("ptr"), alSym("p")},
								[]any{alSym("k"), alSym("i64"), 0},
								[]any{alSym("lim8"), alSym("i64"), []any{alSym("and"), alSym("m"), -8}},
								[]any{alSym("res"), alSym("f64"), []any{alSym("f"), 0.0}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("k"), alSym("lim8")},
								[]any{
									alSym("set!"),
									alSym("x0"),
									[]any{
										alSym("vadd"),
										alSym("x0"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cur"), 0},
									},
								},
								[]any{
									alSym("set!"),
									alSym("x1"),
									[]any{
										alSym("vadd"),
										alSym("x1"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cur"), 16},
									},
								},
								[]any{
									alSym("set!"),
									alSym("x2"),
									[]any{
										alSym("vadd"),
										alSym("x2"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cur"), 32},
									},
								},
								[]any{
									alSym("set!"),
									alSym("x3"),
									[]any{
										alSym("vadd"),
										alSym("x3"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cur"), 48},
									},
								},
								[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 64}},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
							},
							[]any{alSym("set!"), alSym("x0"), []any{alSym("vadd"), alSym("x0"), alSym("x1")}},
							[]any{alSym("set!"), alSym("x2"), []any{alSym("vadd"), alSym("x2"), alSym("x3")}},
							[]any{alSym("set!"), alSym("x0"), []any{alSym("vadd"), alSym("x0"), alSym("x2")}},
							[]any{
								alSym("while"),
								[]any{alSym("<="), []any{alSym("+"), alSym("k"), 2}, alSym("m")},
								[]any{
									alSym("set!"),
									alSym("x0"),
									[]any{
										alSym("vadd"),
										alSym("x0"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cur"), 0},
									},
								},
								[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 16}},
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
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("k"), alSym("m")},
								[]any{
									alSym("set!"),
									alSym("res"),
									[]any{alSym("fadd"), alSym("res"), []any{alSym("load"), alSym("f64"), alSym("cur"), 0}},
								},
							},
							[]any{alSym("ret"), alSym("res")},
						},
					},
					[]any{alSym("portable"), []any{alSym("ret"), []any{alSym("f"), 0.0}}},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1x_f64_dot_avx",
				[]any{
					[]any{alSym("pa"), alSym("ptr")},
					[]any{alSym("pb"), alSym("ptr")},
					[]any{alSym("m"), alSym("i64")},
				},
				alSym("->"),
				[]any{alSym("f64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("impl"),
					[]any{
						alSym("x86-64"),
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("y0"),
									[]any{alSym("vec"), alSym("f64"), 4},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 4}},
								},
								[]any{
									alSym("y1"),
									[]any{alSym("vec"), alSym("f64"), 4},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 4}},
								},
								[]any{
									alSym("y2"),
									[]any{alSym("vec"), alSym("f64"), 4},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 4}},
								},
								[]any{
									alSym("y3"),
									[]any{alSym("vec"), alSym("f64"), 4},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 4}},
								},
								[]any{alSym("ca"), alSym("ptr"), alSym("pa")},
								[]any{alSym("cb"), alSym("ptr"), alSym("pb")},
								[]any{alSym("k"), alSym("i64"), 0},
								[]any{alSym("lim16"), alSym("i64"), []any{alSym("and"), alSym("m"), -16}},
								[]any{alSym("lim32"), alSym("i64"), []any{alSym("and"), alSym("m"), -32}},
								[]any{alSym("res"), alSym("f64"), []any{alSym("f"), 0.0}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("k"), alSym("lim32")},
								[]any{
									alSym("set!"),
									alSym("y0"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("ca"), 0},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cb"), 0},
										alSym("y0"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("y1"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("ca"), 32},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cb"), 32},
										alSym("y1"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("y2"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("ca"), 64},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cb"), 64},
										alSym("y2"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("y3"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("ca"), 96},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cb"), 96},
										alSym("y3"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("y0"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("ca"), 128},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cb"), 128},
										alSym("y0"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("y1"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("ca"), 160},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cb"), 160},
										alSym("y1"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("y2"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("ca"), 192},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cb"), 192},
										alSym("y2"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("y3"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("ca"), 224},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cb"), 224},
										alSym("y3"),
									},
								},
								[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 256}},
								[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 256}},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 32}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("k"), alSym("lim16")},
								[]any{
									alSym("progn"),
									[]any{
										alSym("set!"),
										alSym("y0"),
										[]any{
											alSym("vfma"),
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("ca"), 0},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cb"), 0},
											alSym("y0"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y1"),
										[]any{
											alSym("vfma"),
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("ca"), 32},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cb"), 32},
											alSym("y1"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y2"),
										[]any{
											alSym("vfma"),
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("ca"), 64},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cb"), 64},
											alSym("y2"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y3"),
										[]any{
											alSym("vfma"),
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("ca"), 96},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cb"), 96},
											alSym("y3"),
										},
									},
									[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 128}},
									[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 128}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 16}},
								},
							},
							[]any{alSym("set!"), alSym("y0"), []any{alSym("vadd"), alSym("y0"), alSym("y1")}},
							[]any{alSym("set!"), alSym("y2"), []any{alSym("vadd"), alSym("y2"), alSym("y3")}},
							[]any{alSym("set!"), alSym("y0"), []any{alSym("vadd"), alSym("y0"), alSym("y2")}},
							[]any{
								alSym("while"),
								[]any{alSym("<="), []any{alSym("+"), alSym("k"), 4}, alSym("m")},
								[]any{
									alSym("set!"),
									alSym("y0"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("ca"), 0},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 4}, alSym("cb"), 0},
										alSym("y0"),
									},
								},
								[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 32}},
								[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 32}},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 4}},
							},
							[]any{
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
									alSym("let"),
									[]any{
										[]any{
											alSym("x"),
											[]any{alSym("vec"), alSym("f64"), 2},
											[]any{alSym("vadd"), alSym("lo"), alSym("hi")},
										},
									},
									[]any{
										alSym("if"),
										[]any{alSym("<="), []any{alSym("+"), alSym("k"), 2}, alSym("m")},
										[]any{
											alSym("progn"),
											[]any{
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
											},
											[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 16}},
											[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 16}},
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
									[]any{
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
									},
								},
							},
							[]any{alSym("ret"), alSym("res")},
						},
					},
					[]any{
						alSym("aarch64"),
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("a0"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("b0"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("a1"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("b1"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("a2"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("b2"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("a3"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("b3"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{alSym("ca"), alSym("ptr"), alSym("pa")},
								[]any{alSym("cb"), alSym("ptr"), alSym("pb")},
								[]any{alSym("k"), alSym("i64"), 0},
								[]any{alSym("lim16"), alSym("i64"), []any{alSym("and"), alSym("m"), -16}},
								[]any{alSym("res"), alSym("f64"), []any{alSym("f"), 0.0}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("k"), alSym("lim16")},
								[]any{
									alSym("set!"),
									alSym("a0"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 0},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 0},
										alSym("a0"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("b0"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 16},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 16},
										alSym("b0"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("a1"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 32},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 32},
										alSym("a1"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("b1"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 48},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 48},
										alSym("b1"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("a2"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 64},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 64},
										alSym("a2"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("b2"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 80},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 80},
										alSym("b2"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("a3"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 96},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 96},
										alSym("a3"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("b3"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 112},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 112},
										alSym("b3"),
									},
								},
								[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 128}},
								[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 128}},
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
								[]any{
									alSym("set!"),
									alSym("a0"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 0},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 0},
										alSym("a0"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("b0"),
									[]any{
										alSym("vfma"),
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 16},
										[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 16},
										alSym("b0"),
									},
								},
								[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 32}},
								[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 32}},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 4}},
							},
							[]any{
								alSym("let"),
								[]any{
									[]any{
										alSym("x"),
										[]any{alSym("vec"), alSym("f64"), 2},
										[]any{alSym("vadd"), alSym("a0"), alSym("b0")},
									},
								},
								[]any{
									alSym("if"),
									[]any{alSym("<="), []any{alSym("+"), alSym("k"), 2}, alSym("m")},
									[]any{
										alSym("progn"),
										[]any{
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
										},
										[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 16}},
										[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 16}},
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
								[]any{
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
								},
							},
							[]any{alSym("ret"), alSym("res")},
						},
					},
					[]any{alSym("portable"), []any{alSym("ret"), []any{alSym("f"), 0.0}}},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1x_f64_dot_sse",
				[]any{
					[]any{alSym("pa"), alSym("ptr")},
					[]any{alSym("pb"), alSym("ptr")},
					[]any{alSym("m"), alSym("i64")},
				},
				alSym("->"),
				[]any{alSym("f64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("impl"),
					[]any{
						alSym("x86-64"),
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("x0"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("x1"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("x2"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("x3"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{alSym("ca"), alSym("ptr"), alSym("pa")},
								[]any{alSym("cb"), alSym("ptr"), alSym("pb")},
								[]any{alSym("k"), alSym("i64"), 0},
								[]any{alSym("lim8"), alSym("i64"), []any{alSym("and"), alSym("m"), -8}},
								[]any{alSym("res"), alSym("f64"), []any{alSym("f"), 0.0}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("k"), alSym("lim8")},
								[]any{
									alSym("set!"),
									alSym("x0"),
									[]any{
										alSym("vadd"),
										alSym("x0"),
										[]any{
											alSym("vmul"),
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 0},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 0},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("x1"),
									[]any{
										alSym("vadd"),
										alSym("x1"),
										[]any{
											alSym("vmul"),
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 16},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 16},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("x2"),
									[]any{
										alSym("vadd"),
										alSym("x2"),
										[]any{
											alSym("vmul"),
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 32},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 32},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("x3"),
									[]any{
										alSym("vadd"),
										alSym("x3"),
										[]any{
											alSym("vmul"),
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 48},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 48},
										},
									},
								},
								[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 64}},
								[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 64}},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 8}},
							},
							[]any{alSym("set!"), alSym("x0"), []any{alSym("vadd"), alSym("x0"), alSym("x1")}},
							[]any{alSym("set!"), alSym("x2"), []any{alSym("vadd"), alSym("x2"), alSym("x3")}},
							[]any{alSym("set!"), alSym("x0"), []any{alSym("vadd"), alSym("x0"), alSym("x2")}},
							[]any{
								alSym("while"),
								[]any{alSym("<="), []any{alSym("+"), alSym("k"), 2}, alSym("m")},
								[]any{
									alSym("set!"),
									alSym("x0"),
									[]any{
										alSym("vadd"),
										alSym("x0"),
										[]any{
											alSym("vmul"),
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("ca"), 0},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f64"), 2}, alSym("cb"), 0},
										},
									},
								},
								[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 16}},
								[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 16}},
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
							[]any{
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
							},
							[]any{alSym("ret"), alSym("res")},
						},
					},
					[]any{alSym("portable"), []any{alSym("ret"), []any{alSym("f"), 0.0}}},
				},
			},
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
							[]any{alSym("ret")},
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
							[]any{alSym("ret")},
						},
					},
					[]any{alSym("portable"), []any{alSym("ret")}},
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
							[]any{alSym("ret")},
						},
					},
					[]any{alSym("portable"), []any{alSym("ret")}},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1x_f32_sum_avx",
				[]any{[]any{alSym("p"), alSym("i64")}, []any{alSym("m"), alSym("i64")}},
				alSym("->"),
				[]any{alSym("f64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("impl"),
					[]any{
						alSym("x86-64"),
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("y0"),
									[]any{alSym("vec"), alSym("f64"), 4},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 4}},
								},
								[]any{
									alSym("y1"),
									[]any{alSym("vec"), alSym("f64"), 4},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 4}},
								},
								[]any{
									alSym("y2"),
									[]any{alSym("vec"), alSym("f64"), 4},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 4}},
								},
								[]any{
									alSym("y3"),
									[]any{alSym("vec"), alSym("f64"), 4},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 4}},
								},
								[]any{alSym("cur"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
								[]any{alSym("k"), alSym("i64"), 0},
								[]any{alSym("lim16"), alSym("i64"), []any{alSym("and"), alSym("m"), -16}},
								[]any{alSym("lim32"), alSym("i64"), []any{alSym("and"), alSym("m"), -32}},
								[]any{alSym("acc"), alSym("f64"), []any{alSym("f"), 0.0}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("k"), alSym("lim32")},
								[]any{
									alSym("set!"),
									alSym("y0"),
									[]any{
										alSym("vadd"),
										alSym("y0"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 4},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("cur"), 0},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("y1"),
									[]any{
										alSym("vadd"),
										alSym("y1"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 4},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("cur"), 16},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("y2"),
									[]any{
										alSym("vadd"),
										alSym("y2"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 4},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("cur"), 32},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("y3"),
									[]any{
										alSym("vadd"),
										alSym("y3"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 4},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("cur"), 48},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("y0"),
									[]any{
										alSym("vadd"),
										alSym("y0"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 4},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("cur"), 64},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("y1"),
									[]any{
										alSym("vadd"),
										alSym("y1"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 4},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("cur"), 80},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("y2"),
									[]any{
										alSym("vadd"),
										alSym("y2"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 4},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("cur"), 96},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("y3"),
									[]any{
										alSym("vadd"),
										alSym("y3"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 4},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("cur"), 112},
										},
									},
								},
								[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 128}},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 32}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("k"), alSym("lim16")},
								[]any{
									alSym("progn"),
									[]any{
										alSym("set!"),
										alSym("y0"),
										[]any{
											alSym("vadd"),
											alSym("y0"),
											[]any{
												alSym("vwiden"),
												[]any{alSym("vec"), alSym("f64"), 4},
												[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("cur"), 0},
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("y1"),
										[]any{
											alSym("vadd"),
											alSym("y1"),
											[]any{
												alSym("vwiden"),
												[]any{alSym("vec"), alSym("f64"), 4},
												[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("cur"), 16},
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("y2"),
										[]any{
											alSym("vadd"),
											alSym("y2"),
											[]any{
												alSym("vwiden"),
												[]any{alSym("vec"), alSym("f64"), 4},
												[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("cur"), 32},
											},
										},
									},
									[]any{
										alSym("set!"),
										alSym("y3"),
										[]any{
											alSym("vadd"),
											alSym("y3"),
											[]any{
												alSym("vwiden"),
												[]any{alSym("vec"), alSym("f64"), 4},
												[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("cur"), 48},
											},
										},
									},
									[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 64}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 16}},
								},
							},
							[]any{alSym("set!"), alSym("y0"), []any{alSym("vadd"), alSym("y0"), alSym("y1")}},
							[]any{alSym("set!"), alSym("y2"), []any{alSym("vadd"), alSym("y2"), alSym("y3")}},
							[]any{alSym("set!"), alSym("y0"), []any{alSym("vadd"), alSym("y0"), alSym("y2")}},
							[]any{
								alSym("while"),
								[]any{alSym("<="), []any{alSym("+"), alSym("k"), 4}, alSym("m")},
								[]any{
									alSym("set!"),
									alSym("y0"),
									[]any{
										alSym("vadd"),
										alSym("y0"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 4},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("cur"), 0},
										},
									},
								},
								[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 16}},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 4}},
							},
							[]any{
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
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("k"), alSym("m")},
								[]any{
									alSym("set!"),
									alSym("acc"),
									[]any{
										alSym("fadd"),
										alSym("acc"),
										[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("cur"), 0}},
									},
								},
								[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 4}},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
							},
							[]any{alSym("ret"), alSym("acc")},
						},
					},
					[]any{
						alSym("aarch64"),
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("a0"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("b0"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("a1"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("b1"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("a2"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("b2"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("a3"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("b3"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{alSym("cur"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("p")}},
								[]any{alSym("k"), alSym("i64"), 0},
								[]any{alSym("lim16"), alSym("i64"), []any{alSym("and"), alSym("m"), -16}},
								[]any{alSym("acc"), alSym("f64"), []any{alSym("f"), 0.0}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("k"), alSym("lim16")},
								[]any{
									alSym("set!"),
									alSym("a0"),
									[]any{
										alSym("vadd"),
										alSym("a0"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 2},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 2}, alSym("cur"), 0},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("b0"),
									[]any{
										alSym("vadd"),
										alSym("b0"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 2},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 2}, alSym("cur"), 8},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("a1"),
									[]any{
										alSym("vadd"),
										alSym("a1"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 2},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 2}, alSym("cur"), 16},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("b1"),
									[]any{
										alSym("vadd"),
										alSym("b1"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 2},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 2}, alSym("cur"), 24},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("a2"),
									[]any{
										alSym("vadd"),
										alSym("a2"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 2},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 2}, alSym("cur"), 32},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("b2"),
									[]any{
										alSym("vadd"),
										alSym("b2"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 2},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 2}, alSym("cur"), 40},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("a3"),
									[]any{
										alSym("vadd"),
										alSym("a3"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 2},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 2}, alSym("cur"), 48},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("b3"),
									[]any{
										alSym("vadd"),
										alSym("b3"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 2},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 2}, alSym("cur"), 56},
										},
									},
								},
								[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 64}},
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
								[]any{
									alSym("set!"),
									alSym("a0"),
									[]any{
										alSym("vadd"),
										alSym("a0"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 2},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 2}, alSym("cur"), 0},
										},
									},
								},
								[]any{
									alSym("set!"),
									alSym("b0"),
									[]any{
										alSym("vadd"),
										alSym("b0"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 2},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 2}, alSym("cur"), 8},
										},
									},
								},
								[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 16}},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 4}},
							},
							[]any{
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
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("k"), alSym("m")},
								[]any{
									alSym("set!"),
									alSym("acc"),
									[]any{
										alSym("fadd"),
										alSym("acc"),
										[]any{alSym("f32->f64"), []any{alSym("load"), alSym("f32"), alSym("cur"), 0}},
									},
								},
								[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 4}},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
							},
							[]any{alSym("ret"), alSym("acc")},
						},
					},
					[]any{alSym("portable"), []any{alSym("ret"), []any{alSym("f"), 0.0}}},
				},
			},
			[]any{
				alSym("routine"),
				"rt_w1x_f32_dot_avx",
				[]any{
					[]any{alSym("pa"), alSym("i64")},
					[]any{alSym("pb"), alSym("i64")},
					[]any{alSym("m"), alSym("i64")},
				},
				alSym("->"),
				[]any{alSym("f64")},
				[]any{alSym("attrs"), alSym("noguard")},
				[]any{
					alSym("impl"),
					[]any{
						alSym("x86-64"),
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("y0"),
									[]any{alSym("vec"), alSym("f64"), 4},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 4}},
								},
								[]any{
									alSym("y1"),
									[]any{alSym("vec"), alSym("f64"), 4},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 4}},
								},
								[]any{
									alSym("y2"),
									[]any{alSym("vec"), alSym("f64"), 4},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 4}},
								},
								[]any{
									alSym("y3"),
									[]any{alSym("vec"), alSym("f64"), 4},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 4}},
								},
								[]any{alSym("ca"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pa")}},
								[]any{alSym("cb"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pb")}},
								[]any{alSym("k"), alSym("i64"), 0},
								[]any{alSym("lim16"), alSym("i64"), []any{alSym("and"), alSym("m"), -16}},
								[]any{alSym("lim32"), alSym("i64"), []any{alSym("and"), alSym("m"), -32}},
								[]any{alSym("acc"), alSym("f64"), []any{alSym("f"), 0.0}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("k"), alSym("lim32")},
								[]any{
									alSym("set!"),
									alSym("y0"),
									[]any{
										alSym("vfma"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 4},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("ca"), 0},
										},
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 4},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("cb"), 0},
										},
										alSym("y0"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("y1"),
									[]any{
										alSym("vfma"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 4},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("ca"), 16},
										},
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 4},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("cb"), 16},
										},
										alSym("y1"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("y2"),
									[]any{
										alSym("vfma"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 4},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("ca"), 32},
										},
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 4},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("cb"), 32},
										},
										alSym("y2"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("y3"),
									[]any{
										alSym("vfma"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 4},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("ca"), 48},
										},
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 4},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("cb"), 48},
										},
										alSym("y3"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("y0"),
									[]any{
										alSym("vfma"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 4},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("ca"), 64},
										},
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 4},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("cb"), 64},
										},
										alSym("y0"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("y1"),
									[]any{
										alSym("vfma"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 4},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("ca"), 80},
										},
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 4},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("cb"), 80},
										},
										alSym("y1"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("y2"),
									[]any{
										alSym("vfma"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 4},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("ca"), 96},
										},
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 4},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("cb"), 96},
										},
										alSym("y2"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("y3"),
									[]any{
										alSym("vfma"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 4},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("ca"), 112},
										},
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 4},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("cb"), 112},
										},
										alSym("y3"),
									},
								},
								[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 128}},
								[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 128}},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 32}},
							},
							[]any{
								alSym("if"),
								[]any{alSym("<"), alSym("k"), alSym("lim16")},
								[]any{
									alSym("progn"),
									[]any{
										alSym("set!"),
										alSym("y0"),
										[]any{
											alSym("vfma"),
											[]any{
												alSym("vwiden"),
												[]any{alSym("vec"), alSym("f64"), 4},
												[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("ca"), 0},
											},
											[]any{
												alSym("vwiden"),
												[]any{alSym("vec"), alSym("f64"), 4},
												[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("cb"), 0},
											},
											alSym("y0"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y1"),
										[]any{
											alSym("vfma"),
											[]any{
												alSym("vwiden"),
												[]any{alSym("vec"), alSym("f64"), 4},
												[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("ca"), 16},
											},
											[]any{
												alSym("vwiden"),
												[]any{alSym("vec"), alSym("f64"), 4},
												[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("cb"), 16},
											},
											alSym("y1"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y2"),
										[]any{
											alSym("vfma"),
											[]any{
												alSym("vwiden"),
												[]any{alSym("vec"), alSym("f64"), 4},
												[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("ca"), 32},
											},
											[]any{
												alSym("vwiden"),
												[]any{alSym("vec"), alSym("f64"), 4},
												[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("cb"), 32},
											},
											alSym("y2"),
										},
									},
									[]any{
										alSym("set!"),
										alSym("y3"),
										[]any{
											alSym("vfma"),
											[]any{
												alSym("vwiden"),
												[]any{alSym("vec"), alSym("f64"), 4},
												[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("ca"), 48},
											},
											[]any{
												alSym("vwiden"),
												[]any{alSym("vec"), alSym("f64"), 4},
												[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("cb"), 48},
											},
											alSym("y3"),
										},
									},
									[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 64}},
									[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 64}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 16}},
								},
							},
							[]any{alSym("set!"), alSym("y0"), []any{alSym("vadd"), alSym("y0"), alSym("y1")}},
							[]any{alSym("set!"), alSym("y2"), []any{alSym("vadd"), alSym("y2"), alSym("y3")}},
							[]any{alSym("set!"), alSym("y0"), []any{alSym("vadd"), alSym("y0"), alSym("y2")}},
							[]any{
								alSym("while"),
								[]any{alSym("<="), []any{alSym("+"), alSym("k"), 4}, alSym("m")},
								[]any{
									alSym("set!"),
									alSym("y0"),
									[]any{
										alSym("vfma"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 4},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("ca"), 0},
										},
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 4},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 4}, alSym("cb"), 0},
										},
										alSym("y0"),
									},
								},
								[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 16}},
								[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 16}},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 4}},
							},
							[]any{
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
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("k"), alSym("m")},
								[]any{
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
								},
								[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 4}},
								[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 4}},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
							},
							[]any{alSym("ret"), alSym("acc")},
						},
					},
					[]any{
						alSym("aarch64"),
						[]any{
							alSym("let"),
							[]any{
								[]any{
									alSym("a0"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("b0"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("a1"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("b1"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("a2"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("b2"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("a3"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{
									alSym("b3"),
									[]any{alSym("vec"), alSym("f64"), 2},
									[]any{alSym("vzero"), []any{alSym("vec"), alSym("f64"), 2}},
								},
								[]any{alSym("ca"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pa")}},
								[]any{alSym("cb"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pb")}},
								[]any{alSym("k"), alSym("i64"), 0},
								[]any{alSym("lim16"), alSym("i64"), []any{alSym("and"), alSym("m"), -16}},
								[]any{alSym("acc"), alSym("f64"), []any{alSym("f"), 0.0}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("k"), alSym("lim16")},
								[]any{
									alSym("set!"),
									alSym("a0"),
									[]any{
										alSym("vfma"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 2},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 2}, alSym("ca"), 0},
										},
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 2},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 2}, alSym("cb"), 0},
										},
										alSym("a0"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("b0"),
									[]any{
										alSym("vfma"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 2},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 2}, alSym("ca"), 8},
										},
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 2},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 2}, alSym("cb"), 8},
										},
										alSym("b0"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("a1"),
									[]any{
										alSym("vfma"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 2},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 2}, alSym("ca"), 16},
										},
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 2},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 2}, alSym("cb"), 16},
										},
										alSym("a1"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("b1"),
									[]any{
										alSym("vfma"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 2},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 2}, alSym("ca"), 24},
										},
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 2},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 2}, alSym("cb"), 24},
										},
										alSym("b1"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("a2"),
									[]any{
										alSym("vfma"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 2},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 2}, alSym("ca"), 32},
										},
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 2},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 2}, alSym("cb"), 32},
										},
										alSym("a2"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("b2"),
									[]any{
										alSym("vfma"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 2},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 2}, alSym("ca"), 40},
										},
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 2},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 2}, alSym("cb"), 40},
										},
										alSym("b2"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("a3"),
									[]any{
										alSym("vfma"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 2},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 2}, alSym("ca"), 48},
										},
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 2},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 2}, alSym("cb"), 48},
										},
										alSym("a3"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("b3"),
									[]any{
										alSym("vfma"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 2},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 2}, alSym("ca"), 56},
										},
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 2},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 2}, alSym("cb"), 56},
										},
										alSym("b3"),
									},
								},
								[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 64}},
								[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 64}},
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
								[]any{
									alSym("set!"),
									alSym("a0"),
									[]any{
										alSym("vfma"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 2},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 2}, alSym("ca"), 0},
										},
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 2},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 2}, alSym("cb"), 0},
										},
										alSym("a0"),
									},
								},
								[]any{
									alSym("set!"),
									alSym("b0"),
									[]any{
										alSym("vfma"),
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 2},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 2}, alSym("ca"), 8},
										},
										[]any{
											alSym("vwiden"),
											[]any{alSym("vec"), alSym("f64"), 2},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("f32"), 2}, alSym("cb"), 8},
										},
										alSym("b0"),
									},
								},
								[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 16}},
								[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 16}},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 4}},
							},
							[]any{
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
							},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("k"), alSym("m")},
								[]any{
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
								},
								[]any{alSym("set!"), alSym("ca"), []any{alSym("ptr+"), alSym("ca"), 4}},
								[]any{alSym("set!"), alSym("cb"), []any{alSym("ptr+"), alSym("cb"), 4}},
								[]any{alSym("set!"), alSym("k"), []any{alSym("+"), alSym("k"), 1}},
							},
							[]any{alSym("ret"), alSym("acc")},
						},
					},
					[]any{alSym("portable"), []any{alSym("ret"), []any{alSym("f"), 0.0}}},
				},
			},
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
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("n"), 16},
							[]any{
								alSym("let"),
								[]any{
									[]any{alSym("a"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pa")}},
									[]any{alSym("b"), alSym("ptr"), []any{alSym("i64->ptr"), alSym("pb")}},
									[]any{alSym("k"), alSym("i64"), []any{alSym("shr"), []any{alSym("-"), alSym("n"), 1}, 4}},
								},
								[]any{
									alSym("if"),
									[]any{
										alSym("!="),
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
												alSym("vmask"),
												[]any{
													alSym("veq"),
													[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("a"), 0},
													[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("b"), 0},
												},
											},
											65535,
										},
										[]any{alSym("ret"), 0},
									},
									[]any{alSym("set!"), alSym("a"), []any{alSym("ptr+"), alSym("a"), 16}},
									[]any{alSym("set!"), alSym("b"), []any{alSym("ptr+"), alSym("b"), 16}},
									[]any{alSym("set!"), alSym("k"), []any{alSym("-"), alSym("k"), 1}},
								},
								[]any{alSym("ret"), 1},
							},
						},
						[]any{
							alSym("if"),
							[]any{alSym(">="), alSym("n"), 8},
							[]any{
								alSym("ret"),
								[]any{
									alSym("if"),
									[]any{
										alSym("and"),
										[]any{
											alSym("=="),
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pa")}, 0},
											[]any{alSym("load"), alSym("i64"), []any{alSym("i64->ptr"), alSym("pb")}, 0},
										},
										[]any{
											alSym("=="),
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("pa")},
												[]any{alSym("-"), alSym("n"), 8},
											},
											[]any{
												alSym("load"),
												alSym("i64"),
												[]any{alSym("i64->ptr"), alSym("pb")},
												[]any{alSym("-"), alSym("n"), 8},
											},
										},
									},
									1,
									0,
								},
							},
						},
						[]any{
							alSym("let"),
							[]any{[]any{alSym("i"), alSym("i64"), 0}},
							[]any{
								alSym("while"),
								[]any{alSym("<"), alSym("i"), alSym("n")},
								[]any{
									alSym("if"),
									[]any{
										alSym("!="),
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("pa")}, alSym("i")},
										},
										[]any{
											alSym("zext"),
											alSym("i64"),
											[]any{alSym("load"), alSym("i8"), []any{alSym("i64->ptr"), alSym("pb")}, alSym("i")},
										},
									},
									[]any{alSym("ret"), 0},
								},
								[]any{alSym("set!"), alSym("i"), []any{alSym("+"), alSym("i"), 1}},
							},
							[]any{alSym("ret"), 1},
						},
					},
					[]any{alSym("portable"), []any{alSym("ret"), 0}},
				},
			},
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
									alSym("k"),
									alSym("i64"),
									[]any{alSym("shr"), []any{alSym("-"), alSym("slen"), alSym("start")}, 6},
								},
							},
							[]any{
								alSym("while"),
								[]any{alSym(">"), alSym("k"), 0},
								[]any{
									alSym("if"),
									[]any{
										alSym("!="),
										[]any{
											alSym("vmask"),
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
										0,
									},
									[]any{alSym("break")},
								},
								[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 64}},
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
				"rt_w1x_find_byte_sse",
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
				},
			},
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
							},
							[]any{
								alSym("while"),
								[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 32}, alSym("slen")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("v"),
											[]any{alSym("vec"), alSym("i8"), 32},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("cur"), 0},
										},
										[]any{
											alSym("m"),
											alSym("i64"),
											[]any{
												alSym("vmask"),
												[]any{
													alSym("vor"),
													[]any{
														alSym("vor"),
														[]any{alSym("veq"), alSym("v"), alSym("k0")},
														[]any{alSym("veq"), alSym("v"), alSym("k1")},
													},
													[]any{
														alSym("vor"),
														[]any{alSym("veq"), alSym("v"), alSym("k2")},
														[]any{alSym("veq"), alSym("v"), alSym("k3")},
													},
												},
											},
										},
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
								},
								[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 32}},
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
											alSym("v"),
											[]any{alSym("vec"), alSym("i8"), 32},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("sp"), alSym("last")},
										},
										[]any{
											alSym("m"),
											alSym("i64"),
											[]any{
												alSym("and"),
												[]any{
													alSym("xor"),
													[]any{
														alSym("vmask"),
														[]any{
															alSym("vor"),
															[]any{
																alSym("vor"),
																[]any{alSym("veq"), alSym("v"), alSym("k0")},
																[]any{alSym("veq"), alSym("v"), alSym("k1")},
															},
															[]any{
																alSym("vor"),
																[]any{alSym("veq"), alSym("v"), alSym("k2")},
																[]any{alSym("veq"), alSym("v"), alSym("k3")},
															},
														},
													},
													alSym("all"),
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
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
						},
					},
					[]any{
						alSym("aarch64"),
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
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("v"),
											[]any{alSym("vec"), alSym("i8"), 16},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("cur"), 0},
										},
										[]any{
											alSym("w"),
											[]any{alSym("vec"), alSym("i8"), 16},
											[]any{
												alSym("vor"),
												[]any{
													alSym("vor"),
													[]any{alSym("veq"), alSym("v"), alSym("k0")},
													[]any{alSym("veq"), alSym("v"), alSym("k1")},
												},
												[]any{
													alSym("vor"),
													[]any{alSym("veq"), alSym("v"), alSym("k2")},
													[]any{alSym("veq"), alSym("v"), alSym("k3")},
												},
											},
										},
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
												[]any{
													alSym("xor"),
													[]any{
														alSym("vmask"),
														[]any{
															alSym("vor"),
															[]any{
																alSym("vor"),
																[]any{alSym("veq"), alSym("v"), alSym("k0")},
																[]any{alSym("veq"), alSym("v"), alSym("k1")},
															},
															[]any{
																alSym("vor"),
																[]any{alSym("veq"), alSym("v"), alSym("k2")},
																[]any{alSym("veq"), alSym("v"), alSym("k3")},
															},
														},
													},
													65535,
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
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
						},
					},
					[]any{alSym("portable"), []any{alSym("ret"), []any{nil}}},
				},
			},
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
									alSym("tb"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_simd_delim"}}},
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
								[]any{
									alSym("k4"),
									[]any{alSym("vec"), alSym("i8"), 32},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("tb"), 128},
								},
								[]any{
									alSym("k5"),
									[]any{alSym("vec"), alSym("i8"), 32},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("tb"), 160},
								},
								[]any{
									alSym("k6"),
									[]any{alSym("vec"), alSym("i8"), 32},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("tb"), 192},
								},
								[]any{
									alSym("k7"),
									[]any{alSym("vec"), alSym("i8"), 32},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("tb"), 224},
								},
								[]any{
									alSym("k8"),
									[]any{alSym("vec"), alSym("i8"), 32},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("tb"), 256},
								},
								[]any{
									alSym("k9"),
									[]any{alSym("vec"), alSym("i8"), 32},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("tb"), 288},
								},
								[]any{
									alSym("k10"),
									[]any{alSym("vec"), alSym("i8"), 32},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("tb"), 320},
								},
								[]any{alSym("cur"), alSym("ptr"), []any{alSym("ptr+"), alSym("sp"), alSym("pos")}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 32}, alSym("slen")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("v"),
											[]any{alSym("vec"), alSym("i8"), 32},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("cur"), 0},
										},
										[]any{
											alSym("acc"),
											[]any{alSym("vec"), alSym("i8"), 32},
											[]any{alSym("veq"), alSym("v"), alSym("k0")},
										},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k1")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k2")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k3")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k4")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k5")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k6")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k7")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k8")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k9")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k10")}},
									},
									[]any{
										alSym("let"),
										[]any{[]any{alSym("m"), alSym("i64"), []any{alSym("vmask"), alSym("acc")}}},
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
								[]any{alSym("set!"), alSym("cur"), []any{alSym("ptr+"), alSym("cur"), 32}},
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
											alSym("v"),
											[]any{alSym("vec"), alSym("i8"), 32},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 32}, alSym("sp"), alSym("last")},
										},
										[]any{
											alSym("acc"),
											[]any{alSym("vec"), alSym("i8"), 32},
											[]any{alSym("veq"), alSym("v"), alSym("k0")},
										},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k1")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k2")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k3")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k4")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k5")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k6")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k7")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k8")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k9")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k10")}},
									},
									[]any{
										alSym("let*"),
										[]any{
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
													[]any{alSym("vmask"), alSym("acc")},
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
							},
							[]any{alSym("vzeroupper")},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
						},
					},
					[]any{
						alSym("aarch64"),
						[]any{
							alSym("let*"),
							[]any{
								[]any{
									alSym("tb"),
									alSym("ptr"),
									[]any{alSym("i64->ptr"), []any{alSym("val->i64"), []any{alSym("data"), "rt_d_simd_delim"}}},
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
								[]any{
									alSym("k4"),
									[]any{alSym("vec"), alSym("i8"), 16},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("tb"), 128},
								},
								[]any{
									alSym("k5"),
									[]any{alSym("vec"), alSym("i8"), 16},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("tb"), 160},
								},
								[]any{
									alSym("k6"),
									[]any{alSym("vec"), alSym("i8"), 16},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("tb"), 192},
								},
								[]any{
									alSym("k7"),
									[]any{alSym("vec"), alSym("i8"), 16},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("tb"), 224},
								},
								[]any{
									alSym("k8"),
									[]any{alSym("vec"), alSym("i8"), 16},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("tb"), 256},
								},
								[]any{
									alSym("k9"),
									[]any{alSym("vec"), alSym("i8"), 16},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("tb"), 288},
								},
								[]any{
									alSym("k10"),
									[]any{alSym("vec"), alSym("i8"), 16},
									[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("tb"), 320},
								},
								[]any{alSym("cur"), alSym("ptr"), []any{alSym("ptr+"), alSym("sp"), alSym("pos")}},
							},
							[]any{
								alSym("while"),
								[]any{alSym("<="), []any{alSym("+"), alSym("pos"), 16}, alSym("slen")},
								[]any{
									alSym("let*"),
									[]any{
										[]any{
											alSym("v"),
											[]any{alSym("vec"), alSym("i8"), 16},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("cur"), 0},
										},
										[]any{
											alSym("acc"),
											[]any{alSym("vec"), alSym("i8"), 16},
											[]any{alSym("veq"), alSym("v"), alSym("k0")},
										},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k1")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k2")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k3")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k4")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k5")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k6")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k7")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k8")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k9")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k10")}},
									},
									[]any{
										alSym("if"),
										[]any{alSym("!="), []any{alSym("vred"), alSym("min"), alSym("acc")}, 0},
										[]any{
											alSym("ret"),
											[]any{
												alSym("fix-word"),
												[]any{
													alSym("shl"),
													[]any{alSym("+"), alSym("pos"), []any{alSym("ctz"), []any{alSym("vmask"), alSym("acc")}}},
													3,
												},
											},
										},
									},
								},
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
											alSym("v"),
											[]any{alSym("vec"), alSym("i8"), 16},
											[]any{alSym("vload"), []any{alSym("vec"), alSym("i8"), 16}, alSym("sp"), alSym("last")},
										},
										[]any{
											alSym("acc"),
											[]any{alSym("vec"), alSym("i8"), 16},
											[]any{alSym("veq"), alSym("v"), alSym("k0")},
										},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k1")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k2")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k3")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k4")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k5")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k6")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k7")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k8")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k9")}},
									},
									[]any{
										alSym("set!"),
										alSym("acc"),
										[]any{alSym("vor"), alSym("acc"), []any{alSym("veq"), alSym("v"), alSym("k10")}},
									},
									[]any{
										alSym("let*"),
										[]any{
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
													[]any{alSym("vmask"), alSym("acc")},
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
							},
							[]any{alSym("ret"), []any{alSym("fix-word"), []any{alSym("shl"), alSym("slen"), 3}}},
						},
					},
					[]any{alSym("portable"), []any{alSym("ret"), []any{nil}}},
				},
			},
		}, nil),
	)
}

// Public export assembling all Wave 1 Data Alien-S v2 routine groups for AIR runtime lowering.
func xaAirRtW1dRoutines() any {
	__th_1 := xaAirRtW1dHelperRoutines()
	__th_2 := xaAppendFast(xaAirRtW1dMapRoutines(), __th_1)
	__th_3 := xaAppendFast(xaAirRtW1dSliceRoutines(), __th_2)
	__th_4 := xaAppendFast(xaAirRtW1dPvecRoutines(), __th_3)
	__th_5 := xaAppendFast(xaAirRtW1dX64SimdRoutines(), __th_4)
	__th_6 := xaAppendFast(xaAirRtW1dBytesRoutines(), __th_5)
	__th_7 := xaAppendFast(xaAirRtW1dCryptoRoutines(), __th_6)
	return xaAppendFast(xaAirRtW1dPolyRoutines(), __th_7)
}

