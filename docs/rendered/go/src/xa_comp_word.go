// [Alien pure view (go) | 34 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alAnd(a any, b func() any) any { if alTruthy(a) { return b() }; return nil }
func alOr(a any, b func() any) any { if alTruthy(a) { return a }; return b() }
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
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }

// Builtin table partition for the word builtins, consulted by xa-builtin-info-b, -fx and -st after their own
// entries: `(arity direct-rt-label closure-rt-label)`, or nil for any other name.
func xaWordBuiltinInfo(name any) any {
	if alEqual(name, "bytes-u16-at") {
		return []any{2, "rt_b_bytes_u16_at", "rt_clo_bytes_u16_at"}
	} else if alEqual(name, "bytes-u56-at") {
		return []any{2, "rt_b_bytes_u56_at", "rt_clo_bytes_u56_at"}
	} else if alEqual(name, "bytes-u16be-at") {
		return []any{2, "rt_b_bytes_u16be_at", "rt_clo_bytes_u16be_at"}
	} else if alEqual(name, "bytes-u32be-at") {
		return []any{2, "rt_b_bytes_u32be_at", "rt_clo_bytes_u32be_at"}
	} else if alEqual(name, "fxmulhi") {
		return []any{2, "rt_b_fxmulhi", "rt_clo_fxmulhi"}
	} else if alEqual(name, "strbuf-push-u16!") {
		return []any{2, "rt_b_strbuf_push_u16", "rt_clo_strbuf_push_u16"}
	} else if alEqual(name, "strbuf-push-u32!") {
		return []any{2, "rt_b_strbuf_push_u32", "rt_clo_strbuf_push_u32"}
	} else if alEqual(name, "strbuf-push-u56!") {
		return []any{2, "rt_b_strbuf_push_u56", "rt_clo_strbuf_push_u56"}
	} else if alEqual(name, "strbuf-push-u64!") {
		return []any{2, "rt_b_strbuf_push_u64", "rt_clo_strbuf_push_u64"}
	} else if alEqual(name, "bytes-f64-at") {
		return []any{2, "rt_b_bytes_f64_at", "rt_clo_bytes_f64_at"}
	} else if alEqual(name, "bytes-f32-at") {
		return []any{2, "rt_b_bytes_f32_at", "rt_clo_bytes_f32_at"}
	} else if alEqual(name, "bytes-f64be-at") {
		return []any{2, "rt_b_bytes_f64be_at", "rt_clo_bytes_f64be_at"}
	} else if alEqual(name, "f64-vec-make") {
		return []any{2, "rt_b_f64_vec_make", "rt_clo_f64_vec_make"}
	} else if alEqual(name, "bytes-ascii-upcase") {
		return []any{1, "rt_b_bytes_ascii_upcase", "rt_clo_bytes_ascii_upcase"}
	} else if alEqual(name, "bytes-ascii-downcase") {
		return []any{1, "rt_b_bytes_ascii_downcase", "rt_clo_bytes_ascii_downcase"}
	} else {
		return nil
	}
}

// The strbuf integer appends: two arguments, builder first, returning the builder (an affine update for FBIP).
func xaWordPushP(hn any) any {
	return xaStrIn(hn, "strbuf-push-u16!", "strbuf-push-u32!", "strbuf-push-u56!", "strbuf-push-u64!")
}

// Pure two-argument word builtins (the existing `bytes-u32-at` included) that never allocate and always return a
// fixnum (static type `i64`).
func xaWordPure2P(hn any) any {
	return xaStrIn(
		hn,
		"bytes-u16-at",
		"bytes-u32-at",
		"bytes-u56-at",
		"bytes-u16be-at",
		"bytes-u32be-at",
		"fxmulhi",
	)
}

// The float string loads: little-endian f64, little-endian f32 widened to f64 and big-endian f64.
func xaWordF64loadP(hn any) any {
	return xaStrIn(hn, "bytes-f64-at", "bytes-f32-at", "bytes-f64be-at")
}

// The ASCII case maps, each returning its argument itself when no byte changes.
func xaWordCaseP(hn any) any {
	return xaStrIn(hn, "bytes-ascii-upcase", "bytes-ascii-downcase")
}

// Static return type of a wave-2 builtin call (0 when unknown): f64 for the float loads, an f64-vec for
// f64-vec-make and a string for the ASCII case maps.
func xaWordRetType(hn any, argc any) any {
	if (alEqual(argc, 2) && alTruthy(xaWordF64loadP(hn))) {
		return "f64"
	} else if (alEqual(argc, 2) && alEqual(hn, "f64-vec-make")) {
		return "f64-vec"
	} else if (alEqual(argc, 1) && alTruthy(xaWordCaseP(hn))) {
		return "str"
	} else {
		return 0
	}
}

// Static argument type of a wave-2 builtin call (0 = any): the loads take a string and an integer offset,
// f64-vec-make an integer count and any number, the ASCII case maps a string.
func xaWordArgType(hn any, argc any, idx any) any {
	if (alEqual(argc, 2) && alTruthy(xaWordF64loadP(hn))) {
		if alEqual(idx, 0) {
			return "str"
		} else {
			return 1
		}
	} else if (alEqual(argc, 2) && alEqual(hn, "f64-vec-make")) {
		if alEqual(idx, 0) {
			return 1
		} else {
			return 0
		}
	} else if (alEqual(argc, 1) && alTruthy(xaWordCaseP(hn))) {
		return "str"
	} else {
		return 0
	}
}

// Runtime labels of the float string loads: each returns a boxed f64 that the inline lowering keeps unboxed.
func xaWordRtF64P(rtn any) any {
	return xaStrIn(rtn, "rt_b_bytes_f64_at", "rt_b_bytes_f32_at", "rt_b_bytes_f64be_at")
}

// Proven result kind of a wave-2 runtime label for the AIR-H facts and the H-to-L kind map, or nil.
func xaWordRtKind(rtn any) any {
	if alTruthy(xaWordRtF64P(rtn)) {
		return "f64"
	} else if alEqual(rtn, "rt_b_f64_vec_make") {
		return "f64-vec"
	} else if alTruthy(xaStrIn(rtn, "rt_b_bytes_ascii_upcase", "rt_b_bytes_ascii_downcase")) {
		return "string"
	} else {
		return nil
	}
}

// Runtime labels of the pure word builtins: they return a fixnum, never allocate and never reach a safepoint.
func xaWordRtFixP(rtn any) any {
	return xaStrIn(
		rtn,
		"rt_b_bytes_u16_at",
		"rt_b_bytes_u32_at",
		"rt_b_bytes_u56_at",
		"rt_b_bytes_u16be_at",
		"rt_b_bytes_u32be_at",
		"rt_b_fxmulhi",
	)
}

// Runtime calls the word lowering emits that never allocate or reach a safepoint: the pure word builtins and the
// in-place writability probe of the inline appends (both backend kits omit their GC frame bookkeeping).
func xaWordRtNogcP(rtn any) any {
	return alOr(xaWordRtFixP(rtn), func() any { return alEqual(rtn, "rt_w1d_strbuf_writable") })
}

// Runtime labels of the word builtins, their affine appends, the float loads and f64-vec-make, all of fixed
// arity two (backend ABI descriptors).
func xaWordRtArity2P(rtn any) any {
	return alOr(
		xaWordRtFixP(rtn),
		func() any {
			return alOr(
				(xaWordPushRtWidth(rtn) > 0),
				func() any {
					return alOr(xaWordRtF64P(rtn), func() any { return alEqual(rtn, "rt_b_f64_vec_make") })
				},
			)
		},
	)
}

// Runtime labels taking exactly one argument for the backend ABI descriptors: the ASCII case maps and the inline
// FBIP ownership probes, so call liveness keeps only the first argument register (AArch64 calls the probes;
// x86-64 expands `rt_w1d_in_nursery` and `rt_w1d_vec_writable` inline).
func xaWordRtArity1P(rtn any) any {
	return xaStrIn(
		rtn,
		"rt_b_bytes_ascii_upcase",
		"rt_b_bytes_ascii_downcase",
		"rt_w1d_strbuf_writable",
		"rt_w1d_vec_writable",
		"rt_w1d_in_nursery",
	)
}

// Byte width of an append routine (`rt_b_` or `rt_fbip_strbuf_push_uN`), or 0 for any other label.
func xaWordPushRtWidth(rtn any) any {
	if alTruthy(xaStrIn(rtn, "rt_b_strbuf_push_u16", "rt_fbip_strbuf_push_u16")) {
		return 2
	} else if alTruthy(xaStrIn(rtn, "rt_b_strbuf_push_u32", "rt_fbip_strbuf_push_u32")) {
		return 4
	} else if alTruthy(xaStrIn(rtn, "rt_b_strbuf_push_u56", "rt_fbip_strbuf_push_u56")) {
		return 7
	} else if alTruthy(xaStrIn(rtn, "rt_b_strbuf_push_u64", "rt_fbip_strbuf_push_u64")) {
		return 8
	} else {
		return 0
	}
}

// Load kind of a string word read routine for xa-air-h2l-emit-str-word, or nil for any other label.
func xaWordLoadRtKind(rtn any) any {
	if alEqual(rtn, "rt_b_bytes_u32_at") {
		return "i32"
	} else if alEqual(rtn, "rt_b_bytes_u16_at") {
		return "i16"
	} else if alEqual(rtn, "rt_b_bytes_u56_at") {
		return "u56"
	} else if alEqual(rtn, "rt_b_bytes_u16be_at") {
		return "be16"
	} else if alEqual(rtn, "rt_b_bytes_u32be_at") {
		return "be32"
	} else {
		return nil
	}
}

// Selects the word builtin `call.rt` sites lowered inline by xa-air-h2l-word-emit: a word load on a proven string,
// an affine append (`rt_fbip_strbuf_push_uN`) and `fxmulhi`, each with two tagged `val` arguments.
func xaAirH2lWordP(cname any, args any, origArgs any, ak1 any, kmap any, valtbl any, dst any) any {
	return alAnd(
		(xaListLen(args) == 3),
		func() any {
			return alAnd(
				alEqual(xaAirVOpType(nth(1, args), valtbl), "val"),
				func() any {
					return alAnd(
						alEqual(xaAirVOpType(nth(2, args), valtbl), "val"),
						func() any {
							return func() any {
								if (!(xaWordLoadRtKind(cname) == nil)) {
									return xaAirH2lArgKindP(1, ak1, origArgs, args, kmap, "string")
								} else if alEqual(cname, "rt_b_fxmulhi") {
									return (!(dst == nil))
								} else if (xaWordPushRtWidth(cname) > 0) {
									return alAnd(
										stringEqAt(cname, 0, "rt_fbip_"),
										func() any {
											return ((!(dst == nil)) && alEq(xaAirVOpTag(nth(1, args)), alSym("var")))
										},
									)
								} else {
									return nil
								}
							}()
						},
					)
				},
			)
		},
	)
}

// Lowers a call accepted by xa-air-h2l-word-p. A constant or proven-fixnum operand drops its tag check.
func xaAirH2lWordEmit(cname any, args any, origArgs any, ak1 any, ak2 any, kmap any, valtbl any, blocks any, dst any, st any) any {
	a1 := nth(1, args)
	a2 := nth(2, args)
	c2 := xaAirH2lConstFixnum(a2, valtbl, blocks)
	kf2 := alOr(
		alEqual(ak2, "fix"),
		func() any {
			return alOr(
				xaAirH2lOpIsKindP(a2, kmap, "fix"),
				func() any {
					return xaAirH2lOpKnownFixP(a2, valtbl, blocks)
				},
			)
		},
	)
	lk := xaWordLoadRtKind(cname)
	if (!(lk == nil)) {
		ck := xaAirH2lConstNonnegIdx(a2, nil, c2, 268435450)
		return xaAirH2lEmitStrWord(a1, a2, nil, true, kf2, ck, lk, cname, dst, st)
	} else if alEqual(cname, "rt_b_fxmulhi") {
		c1 := xaAirH2lConstFixnum(a1, valtbl, blocks)
		return xaAirH2lWordEmitMulhi(
			a1,
			a2,
			alOr(
				(!(c1 == nil)),
				func() any {
					return xaAirH2lArgFixP(1, ak1, origArgs, args, kmap, valtbl, blocks)
				},
			),
			alOr((!(c2 == nil)), func() any { return kf2 }),
			c1,
			c2,
			dst,
			st,
		)
	} else {
		return xaAirH2lWordEmitPush(args, xaWordPushRtWidth(cname), kf2, dst, st)
	}
}

// `fxmulhi`: the signed high word of the tagged product is floor(a * b / 2^58); doubling it and clearing the low
// three bits gives the tagged floor(a * b / 2^60), wrapping only for a = b = -2^60. The final `and -8` (not the
// equal `(H & -4) << 1`) lets alien-ir-verify prove a tagged fixnum live across safepoints. Non-fixnums trap.
func xaAirH2lWordEmitMulhi(aOp any, bOp any, aFix any, bFix any, aConst any, bConst any, dst any, st any) any {
	gr := xaAirH2lGuardFx2(aOp, bOp, aFix, bFix, aConst, bConst, st)
	hr := xaAirH2lEmitFresh("i64", "l.mulh", []any{nth(0, gr), nth(1, gr)}, nth(2, gr))
	sr := xaAirH2lEmitFresh(
		"i64",
		"l.shl",
		[]any{[]any{alSym("var"), alHead(hr)}, []any{alSym("imm-i"), 1}},
		alTail(hr),
	)
	mr := xaAirH2lEmitFresh(
		"i64",
		"l.and",
		[]any{[]any{alSym("var"), alHead(sr)}, []any{alSym("imm-i"), -8}},
		alTail(sr),
	)
	return xaAirH2lEmitDst(
		dst,
		"val",
		"l.fix.word",
		[]any{[]any{alSym("var"), alHead(mr)}},
		[]any{[]any{"tag0", true}},
		alTail(mr),
	)
}

// Continue in a fresh block when the `b1` comparison `cmp` holds, else branch to `fail`.
func xaAirH2lWordGuard(cmp any, args any, fail any, src any, st any) any {
	test := xaAirH2lEmitFresh("b1", cmp, args, st)
	next := xaAirH2lFreshBlk(alTail(test))
	__th_1 := alTail(next)
	__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(test), alHead(next), nil, fail, nil, src), __th_1)
	return xaAirH2lOpenBlk(alHead(next), nil, nil, __th_2)
}

// In-place ownership guard of the inline FBIP fast paths for a tagged heap object `v-op` (a string builder; the
// packed-vector setters emit the same probe): `rt_w1d_vec_writable` on its base address, the nursery or current
// arena, or old space outside arenas and the sandbox, exactly the test the runtime FBIP routines and
// `rt_w1d_strbuf_writable` apply, so large builders stay inline (x86-64 expands the probe without a call). Returns
// the state in the block where `v-op` may be updated in place; a frozen, arena-foreign or sandboxed object
// branches to `fail`.
func xaAirH2lWordOwnerGuard(vOp any, fail any, src any, st any) any {
	vw := xaAirH2lEmitFresh("i64", "l.val.bits", []any{vOp}, st)
	obj := xaAirH2lEmitFresh(
		"i64",
		"l.sub",
		[]any{[]any{alSym("var"), alHead(vw)}, []any{alSym("imm-i"), 5}},
		alTail(vw),
	)
	own := xaAirH2lEmitFresh(
		"i64",
		"call.rt",
		[]any{[]any{alSym("imm-sym"), "rt_w1d_vec_writable"}, []any{alSym("var"), alHead(obj)}},
		alTail(obj),
	)
	return xaAirH2lWordGuard(
		"l.ne",
		[]any{[]any{alSym("var"), alHead(own)}, []any{alSym("imm-i"), 0}},
		fail,
		src,
		alTail(own),
	)
}

// Store the low `k` bytes of raw word `raw` at the builder's length `n`: one exact-width store for 2, 4 or 8 bytes,
// one 8-byte store for 7 (the guard reserved 8 bytes; the extra byte lies past the new length and is never read).
func xaAirH2lWordPushStore(sbOp any, nOp any, rawOp any, k any, st any) any {
	sty := func() any {
		if (k == 2) {
			return "i16"
		} else if (k == 4) {
			return "i32"
		} else {
			return "i64"
		}
	}()
	vr := func() any {
		if alEqual(sty, "i64") {
			return alCons(rawOp, st)
		} else {
			tr := xaAirH2lEmitFresh(sty, "l.trunc", []any{[]any{alSym("imm-type"), sty}, rawOp}, st)
			return alCons([]any{alSym("var"), alHead(tr)}, alTail(tr))
		}
	}()
	return xaAirH2lEmitFacts(
		nil,
		"l.storex",
		[]any{
			[]any{alSym("imm-type"), sty},
			sbOp,
			nOp,
			[]any{alSym("imm-i"), 1},
			[]any{alSym("imm-i"), 19},
			alHead(vr),
		},
		nil,
		nil,
		alTail(vr),
	)
}

// Inline an affine strbuf integer append into a writable builder with room for the store (xa-air-h2l-word-owner-guard:
// the nursery or current arena, or old space outside arenas, so large builders stay inline): length and capacity
// loads, the store and a length bump. Sandbox mode 2, a non-builder, a frozen or short builder and a non-fixnum
// value (BigInts included) branch to the cold `rt_fbip_strbuf_push_uN` routine, which owns those cases.
func xaAirH2lWordEmitPush(args any, k any, kf any, dst any, st any) any {
	sbOp := nth(1, args)
	xOp := nth(2, args)
	src := xaAirH2lStSrc(st)
	slow := xaAirH2lFreshBlk(st)
	fail := alHead(slow)
	join := xaAirH2lFreshBlk(alTail(slow))
	sbm := xaAirH2lEmitFresh(
		"i64",
		"l.tc.load",
		[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("imm-sym"), "sandbox"}},
		alTail(join),
	)
	s0 := xaAirH2lWordGuard(
		"l.ne",
		[]any{[]any{alSym("var"), alHead(sbm)}, []any{alSym("imm-i"), 2}},
		fail,
		src,
		alTail(sbm),
	)
	s1 := xaAirH2lEmitSubtagGuard(sbOp, 208, fail, src, s0)
	s2 := func() any { if alTruthy(kf) { return s1 }; return xaAirH2lEmitFixGuard(xOp, fail, src, s1) }()
	s3 := xaAirH2lWordOwnerGuard(sbOp, fail, src, s2)
	nr := xaAirH2lEmitFresh(
		"i64",
		"l.load",
		[]any{[]any{alSym("imm-type"), "i64"}, sbOp, []any{alSym("imm-i"), 3}},
		s3,
	)
	capr := xaAirH2lEmitFresh(
		"i64",
		"l.load",
		[]any{[]any{alSym("imm-type"), "i64"}, sbOp, []any{alSym("imm-i"), 11}},
		alTail(nr),
	)
	endr := xaAirH2lEmitFresh(
		"i64",
		"l.add",
		[]any{
			[]any{alSym("var"), alHead(nr)},
			[]any{alSym("imm-i"), func() any { if (k == 7) { return 8 }; return k }()},
		},
		alTail(capr),
	)
	s4 := xaAirH2lWordGuard(
		"l.ule",
		[]any{[]any{alSym("var"), alHead(endr)}, []any{alSym("var"), alHead(capr)}},
		fail,
		src,
		alTail(endr),
	)
	xw := xaAirH2lEmitFresh("i64", "l.val.bits", []any{xOp}, s4)
	raw := xaAirH2lEmitFresh(
		"i64",
		"l.sar",
		[]any{[]any{alSym("var"), alHead(xw)}, []any{alSym("imm-i"), 3}},
		alTail(xw),
	)
	s5 := xaAirH2lWordPushStore(
		sbOp,
		[]any{alSym("var"), alHead(nr)},
		[]any{alSym("var"), alHead(raw)},
		k,
		alTail(raw),
	)
	n1 := xaAirH2lEmitFresh(
		"i64",
		"l.add",
		[]any{[]any{alSym("var"), alHead(nr)}, []any{alSym("imm-i"), k}},
		s5,
	)
	s6 := xaAirH2lEmitFacts(
		nil,
		"l.store",
		[]any{
			[]any{alSym("imm-type"), "i64"},
			sbOp,
			[]any{alSym("imm-i"), 3},
			[]any{alSym("var"), alHead(n1)},
		},
		nil,
		nil,
		alTail(n1),
	)
	s7 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(alHead(join), []any{xaAirVOpArg1(sbOp)}, src), s6)
	s8 := xaAirH2lOpenBlk(fail, nil, []any{"cold"}, s7)
	ret := xaAirH2lEmitFresh("val", "call.rt", args, s8)
	s9 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(alHead(join), []any{alHead(ret)}, src), alTail(ret))
	return xaAirH2lOpenBlk(alHead(join), []any{[]any{dst, "val", nil}}, nil, s9)
}

// Bytes spanned by a string word load kind (see xa-air-h2l-emit-str-word).
func xaAirH2lWordSpan(ty any) any {
	if alEqual(ty, "i8") {
		return 1
	} else if alTruthy(xaStrIn(ty, "i16", "be16")) {
		return 2
	} else if alEqual(ty, "u56") {
		return 7
	} else {
		return 4
	}
}

// `(memory-type . payload-displacement)` of a string word load kind. The payload starts at +14 from the tagged
// pointer; `be16` reads the 32-bit word ending at offset + 2 and `u56` the 64-bit word ending at offset + 7, so
// neither touches a byte past the string (both stay inside the length word at offset 0).
func xaAirH2lWordMem(ty any) any {
	if alEqual(ty, "u56") {
		return alCons("i64", 13)
	} else if alEqual(ty, "be16") {
		return alCons("i32", 12)
	} else if alEqual(ty, "be32") {
		return alCons("i32", 14)
	} else {
		return alCons(ty, 14)
	}
}

// Turn the loaded `mty` word `wv` into the zero-extended unsigned value of load kind `ty`: `(var . state)`.
func xaAirH2lWordValue(ty any, mty any, wv any, st any) any {
	if alEqual(ty, "u56") {
		return xaAirH2lEmitFresh("i64", "l.shr", []any{[]any{alSym("var"), wv}, []any{alSym("imm-i"), 8}}, st)
	} else if alTruthy(xaStrIn(ty, "be16", "be32")) {
		sw := xaAirH2lEmitFresh(mty, "l.bswap", []any{[]any{alSym("var"), wv}}, st)
		zr := xaAirH2lEmitFresh(
			"i64",
			"l.zext",
			[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), alHead(sw)}},
			alTail(sw),
		)
		if alEqual(ty, "be32") {
			return zr
		} else {
			return xaAirH2lEmitFresh(
				"i64",
				"l.and",
				[]any{[]any{alSym("var"), alHead(zr)}, []any{alSym("imm-i"), 65535}},
				alTail(zr),
			)
		}
	} else {
		return xaAirH2lEmitFresh(
			"i64",
			"l.zext",
			[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), wv}},
			st,
		)
	}
}

// Emit the string tag and fixnum index checks of a word load (each skipped when proven) and return the state
// positioned in the block where both passed; a failed check branches to `sblk`.
func xaAirH2lWordStrGuards(sOp any, idxOp any, knownStr any, idxKnown any, sblk any, src any, st1 any) any {
	if (alTruthy(knownStr) && alTruthy(idxKnown)) {
		return st1
	} else if alTruthy(knownStr) {
		brl := xaAirH2lFreshBlk(st1)
		lblk := alHead(brl)
		wir := xaAirH2lEmitFresh("i64", "l.val.bits", []any{idxOp}, alTail(brl))
		itr := xaAirH2lEmitFresh(
			"i64",
			"l.and",
			[]any{[]any{alSym("var"), alHead(wir)}, []any{alSym("imm-i"), 7}},
			alTail(wir),
		)
		ifr := xaAirH2lEmitFresh(
			"b1",
			"l.eq",
			[]any{[]any{alSym("var"), alHead(itr)}, []any{alSym("imm-i"), 0}},
			alTail(itr),
		)
		s0 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(ifr), lblk, nil, sblk, nil, src), alTail(ifr))
		return xaAirH2lOpenBlk(lblk, nil, nil, s0)
	} else {
		brl := xaAirH2lFreshBlk(st1)
		lblk := alHead(brl)
		wr := xaAirH2lEmitFresh("i64", "l.val.bits", []any{sOp}, alTail(brl))
		tgr := xaAirH2lEmitFresh(
			"i64",
			"l.and",
			[]any{[]any{alSym("var"), alHead(wr)}, []any{alSym("imm-i"), 7}},
			alTail(wr),
		)
		i2r := xaAirH2lEmitFresh(
			"b1",
			"l.eq",
			[]any{[]any{alSym("var"), alHead(tgr)}, []any{alSym("imm-i"), 2}},
			alTail(tgr),
		)
		s0 := func() any {
			if alTruthy(idxKnown) {
				return xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(i2r), lblk, nil, sblk, nil, src), alTail(i2r))
			} else {
				brix := xaAirH2lFreshBlk(alTail(i2r))
				ixblk := alHead(brix)
				s0a := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(i2r), ixblk, nil, sblk, nil, src), alTail(brix))
				s0b := xaAirH2lOpenBlk(ixblk, nil, nil, s0a)
				wir := xaAirH2lEmitFresh("i64", "l.val.bits", []any{idxOp}, s0b)
				itr := xaAirH2lEmitFresh(
					"i64",
					"l.and",
					[]any{[]any{alSym("var"), alHead(wir)}, []any{alSym("imm-i"), 7}},
					alTail(wir),
				)
				ifr := xaAirH2lEmitFresh(
					"b1",
					"l.eq",
					[]any{[]any{alSym("var"), alHead(itr)}, []any{alSym("imm-i"), 0}},
					alTail(itr),
				)
				return xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(ifr), lblk, nil, sblk, nil, src), alTail(ifr))
			}
		}()
		return xaAirH2lOpenBlk(lblk, nil, nil, s0)
	}
}

// Checked inline string read (`ty` "i8" for `byte`/`char-code-at`, else a word load) into a fixnum `dst`: a bad index
// reaches the shared `bounds` trap and a failed guard re-runs `rtn`, so the hot path keeps no call and no join.
func xaAirH2lEmitStrWord(sOp any, idxOp any, isI64Idx any, knownStr any, knownFixIdx any, constK any, ty any, rtn any, dst any, st any) any {
	src := xaAirH2lStSrc(st)
	hasConstK := (!(constK == nil))
	span := xaAirH2lWordSpan(ty)
	mem := xaAirH2lWordMem(ty)
	idxKnown := alOr(isI64Idx, func() any { return alOr(knownFixIdx, func() any { return hasConstK }) })
	brg := xaAirH2lFreshBlk(st)
	brt := xaAirH2lEnsureTypeTrapBlk("bounds", src, alTail(brg))
	st4 := xaAirH2lWordStrGuards(sOp, idxOp, knownStr, idxKnown, alHead(brg), src, alTail(brt))
	uir := xaAirH2lWordRawIdx(idxOp, isI64Idx, constK, st4)
	lr := xaAirH2lEmitFresh(
		"i64",
		"l.load",
		[]any{[]any{alSym("imm-type"), "i64"}, sOp, []any{alSym("imm-i"), 6}},
		alTail(uir),
	)
	cr := xaAirH2lWordBoundsTr(
		alHead(uir),
		alHead(lr),
		span,
		((span == 1) && (!alTruthy(hasConstK))),
		alHead(brt),
		src,
		alTail(lr),
	)
	st5 := func() any {
		__th_1 := alTail(alTail(cr))
		__th_2 := xaAirH2lFinishLocalTrapBlk("bounds", alHead(brt), src, __th_1)
		return xaAirH2lWordGuardTrap(
			alAnd(knownStr, func() any { return idxKnown }),
			alHead(brg),
			sOp,
			idxOp,
			isI64Idx,
			rtn,
			src,
			__th_2,
		)
	}()
	st6 := xaAirH2lOpenBlk(
		alHead(cr),
		func() any { if (nth(1, cr) == nil) { return nil }; return []any{[]any{nth(1, cr), "i64", nil}} }(),
		nil,
		st5,
	)
	uiOp := func() any { if (nth(1, cr) == nil) { return alHead(uir) }; return []any{alSym("var"), nth(1, cr)} }()
	b8r := func() any {
		if alTruthy(hasConstK) {
			return xaAirH2lEmitFresh(
				alHead(mem),
				"l.load",
				[]any{[]any{alSym("imm-type"), alHead(mem)}, sOp, []any{alSym("imm-i"), (alTail(mem) + constK)}},
				st6,
			)
		} else {
			return xaAirH2lEmitFresh(
				alHead(mem),
				"l.loadx",
				[]any{
					[]any{alSym("imm-type"), alHead(mem)},
					sOp,
					uiOp,
					[]any{alSym("imm-i"), 1},
					[]any{alSym("imm-i"), alTail(mem)},
				},
				st6,
			)
		}
	}()
	zr := xaAirH2lWordValue(ty, alHead(mem), alHead(b8r), alTail(b8r))
	shr := xaAirH2lEmitFresh(
		"i64",
		"l.shl",
		[]any{[]any{alSym("var"), alHead(zr)}, []any{alSym("imm-i"), 3}},
		alTail(zr),
	)
	return xaAirH2lEmitDst(
		dst,
		"val",
		"l.fix.word",
		[]any{[]any{alSym("var"), alHead(shr)}},
		[]any{[]any{"tag0", true}},
		alTail(shr),
	)
}

// Check untagged `ui-op` (first byte, then a word's last) against length `n` into a fresh load block, else `tblk`;
// `rebase` re-enters a negative index plus `n` from a cold block. Returns `(load-blk index-param-or-nil . st)`.
func xaAirH2lWordBoundsTr(uiOp any, n any, span any, rebase any, tblk any, src any, st any) any {
	brl := xaAirH2lFreshBlk(st)
	pr := func() any { if alTruthy(rebase) { return xaAirH2lFreshVal(alTail(brl)) }; return alCons(nil, alTail(brl)) }()
	st1 := func() any {
		if (alTruthy(rebase) && (!(alEq(xaAirVOpTag(uiOp), alSym("var"))))) {
			ar := xaAirH2lEmitFresh("i64", "l.add", []any{[]any{alSym("var"), n}, uiOp}, alTail(pr))
			c2 := xaAirH2lEmitFresh(
				"b1",
				"l.ult",
				[]any{[]any{alSym("var"), alHead(ar)}, []any{alSym("var"), n}},
				alTail(ar),
			)
			return xaAirH2lCloseBlk(
				xaAirH2lBrTerm(alHead(c2), alHead(brl), []any{alHead(ar)}, tblk, nil, src),
				alTail(c2),
			)
		} else if alTruthy(rebase) {
			c1 := xaAirH2lEmitFresh("b1", "l.ult", []any{uiOp, []any{alSym("var"), n}}, alTail(pr))
			brn := xaAirH2lFreshBlk(alTail(c1))
			s0 := func() any {
				__th_1 := alTail(brn)
				__th_2 := xaAirH2lCloseBlk(
					xaAirH2lBrTerm(alHead(c1), alHead(brl), []any{xaAirVOpArg1(uiOp)}, alHead(brn), nil, src),
					__th_1,
				)
				return xaAirH2lOpenBlk(alHead(brn), nil, []any{"cold"}, __th_2)
			}()
			ar := xaAirH2lEmitFresh("i64", "l.add", []any{uiOp, []any{alSym("var"), n}}, s0)
			c2 := xaAirH2lEmitFresh(
				"b1",
				"l.ult",
				[]any{[]any{alSym("var"), alHead(ar)}, []any{alSym("var"), n}},
				alTail(ar),
			)
			return xaAirH2lCloseBlk(
				xaAirH2lBrTerm(alHead(c2), alHead(brl), []any{alHead(ar)}, tblk, nil, src),
				alTail(c2),
			)
		} else {
			c1 := xaAirH2lEmitFresh("b1", "l.ult", []any{uiOp, []any{alSym("var"), n}}, alTail(pr))
			more := xaAirH2lFreshBlk(alTail(c1))
			c2 := func() any {
				if (span == 1) {
					return alCons(alHead(c1), alTail(more))
				} else {
					s0 := func() any {
						__th_1 := alTail(more)
						__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(c1), alHead(more), nil, tblk, nil, src), __th_1)
						return xaAirH2lOpenBlk(alHead(more), nil, nil, __th_2)
					}()
					last := xaAirH2lEmitFresh("i64", "l.add", []any{uiOp, []any{alSym("imm-i"), alWrap((span - 1))}}, s0)
					return xaAirH2lEmitFresh(
						"b1",
						"l.ult",
						[]any{[]any{alSym("var"), alHead(last)}, []any{alSym("var"), n}},
						alTail(last),
					)
				}
			}()
			return xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(c2), alHead(brl), nil, tblk, nil, src), alTail(c2))
		}
	}()
	return alCons(alHead(brl), alCons(alHead(pr), st1))
}

// Unless `skip`, emit the cold block `gblk` of a failed string or index guard: `rtn` on the original operands (a raw
// i64 index boxed, saturating) raises the exact error.
func xaAirH2lWordGuardTrap(skip any, gblk any, sOp any, idxOp any, isI64Idx any, rtn any, src any, st any) any {
	if alTruthy(skip) {
		return st
	} else {
		st1 := xaAirH2lOpenBlk(gblk, nil, []any{"cold"}, st)
		boxr := func() any { if alTruthy(isI64Idx) { return xaAirH2lBoxI64Idx(idxOp, st1) }; return alCons(idxOp, st1) }()
		return xaAirH2lCloseTrapCall(rtn, sOp, alHead(boxr), src, alTail(boxr))
	}
}

// Raw string index operand of a checked read: the constant offset, the raw i64 index, or the untagged fixnum
// index, as `(operand . state)`.
func xaAirH2lWordRawIdx(idxOp any, isI64Idx any, constK any, st any) any {
	if (!(constK == nil)) {
		return alCons([]any{alSym("imm-i"), constK}, st)
	} else if alTruthy(isI64Idx) {
		return alCons(idxOp, st)
	} else {
		wir := xaAirH2lEmitFresh("i64", "l.val.bits", []any{idxOp}, st)
		sr := xaAirH2lEmitFresh(
			"i64",
			"l.sar",
			[]any{[]any{alSym("var"), alHead(wir)}, []any{alSym("imm-i"), 3}},
			alTail(wir),
		)
		return alCons([]any{alSym("var"), alHead(sr)}, alTail(sr))
	}
}

// Unsigned bounds check of a span-byte string read at raw index ui-op against the length at +6: the first byte,
// then (span > 1) the last one, since adding span - 1 to an index below the length cannot wrap. Returns the state
// opened in `fblk`, where both held; a failure branches to `sblk`.
func xaAirH2lWordBounds(sOp any, uiOp any, span any, fblk any, sblk any, src any, st any) any {
	lr := xaAirH2lEmitFresh(
		"i64",
		"l.load",
		[]any{[]any{alSym("imm-type"), "i64"}, sOp, []any{alSym("imm-i"), 6}},
		st,
	)
	bndr := func() any {
		if (span == 1) {
			return xaAirH2lEmitFresh("b1", "l.ult", []any{uiOp, []any{alSym("var"), alHead(lr)}}, alTail(lr))
		} else {
			first := xaAirH2lEmitFresh("b1", "l.ult", []any{uiOp, []any{alSym("var"), alHead(lr)}}, alTail(lr))
			more := xaAirH2lFreshBlk(alTail(first))
			sb := func() any {
				__th_1 := alTail(more)
				__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(first), alHead(more), nil, sblk, nil, src), __th_1)
				return xaAirH2lOpenBlk(alHead(more), nil, nil, __th_2)
			}()
			last := xaAirH2lEmitFresh("i64", "l.add", []any{uiOp, []any{alSym("imm-i"), alWrap((span - 1))}}, sb)
			return xaAirH2lEmitFresh(
				"b1",
				"l.ult",
				[]any{[]any{alSym("var"), alHead(last)}, []any{alSym("var"), alHead(lr)}},
				alTail(last),
			)
		}
	}()
	__th_1 := alTail(bndr)
	__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(bndr), fblk, nil, sblk, nil, src), __th_1)
	return xaAirH2lOpenBlk(fblk, nil, nil, __th_2)
}

// Selects the float string load `call.rt` sites lowered inline by xa-air-h2l-word-emit-f64 (two tagged arguments);
// the H-to-L box-elision scan uses the same test, since every such site joins an unboxed f64.
func xaAirH2lWordF64P(cname any, args any, valtbl any) any {
	return alAnd(
		xaWordRtF64P(cname),
		func() any {
			return ((xaListLen(args) == 3) &&
				alEqual(xaAirVOpType(nth(1, args), valtbl), "val") &&
				alEqual(xaAirVOpType(nth(2, args), valtbl), "val"))
		},
	)
}

// Load the float at raw index ui-op (constant offset ck when known) as `(f64-var . state)`: one unaligned f64 load,
// an f32 load widened by `l.cvt.f64.f32` (exact), or a byte-swapped i64 bitcast to f64 for the big-endian load.
func xaAirH2lWordF64Load(cname any, sOp any, uiOp any, ck any, st any) any {
	mty := func() any {
		if alEqual(cname, "rt_b_bytes_f64_at") {
			return "f64"
		} else if alEqual(cname, "rt_b_bytes_f32_at") {
			return "f32"
		} else {
			return "i64"
		}
	}()
	lr := func() any {
		if (ck == nil) {
			return xaAirH2lEmitFresh(
				mty,
				"l.loadx",
				[]any{
					[]any{alSym("imm-type"), mty},
					sOp,
					uiOp,
					[]any{alSym("imm-i"), 1},
					[]any{alSym("imm-i"), 14},
				},
				st,
			)
		} else {
			return xaAirH2lEmitFresh(
				mty,
				"l.load",
				[]any{[]any{alSym("imm-type"), mty}, sOp, []any{alSym("imm-i"), (14 + ck)}},
				st,
			)
		}
	}()
	if alEqual(mty, "f64") {
		return lr
	} else if alEqual(mty, "f32") {
		return xaAirH2lEmitFresh("f64", "l.cvt.f64.f32", []any{[]any{alSym("var"), alHead(lr)}}, alTail(lr))
	} else {
		sw := xaAirH2lEmitFresh("i64", "l.bswap", []any{[]any{alSym("var"), alHead(lr)}}, alTail(lr))
		return xaAirH2lEmitFresh(
			"f64",
			"l.bitcast",
			[]any{[]any{alSym("imm-type"), "f64"}, []any{alSym("var"), alHead(sw)}},
			alTail(sw),
		)
	}
}

// Lowers a float string load inline: string tag and fixnum index guards (each skipped when proven), the unsigned
// bounds check, one load converted to an unboxed f64 and its box, which an f64 consumer elides. A failed check
// calls the runtime routine (cold) for the error, whose boxed result the join unboxes.
func xaAirH2lWordEmitF64(cname any, args any, origArgs any, ak1 any, ak2 any, kmap any, valtbl any, blocks any, dst any, facts any, attrs any, st any) any {
	sOp := nth(1, args)
	idxOp := nth(2, args)
	ck := xaAirH2lConstNonnegIdx(idxOp, nil, xaAirH2lConstFixnum(idxOp, valtbl, blocks), 268435450)
	kf := alOr(
		(!(ck == nil)),
		func() any {
			return alOr(
				alEqual(ak2, "fix"),
				func() any {
					return alOr(
						xaAirH2lOpIsKindP(idxOp, kmap, "fix"),
						func() any {
							return xaAirH2lOpKnownFixP(idxOp, valtbl, blocks)
						},
					)
				},
			)
		},
	)
	src := xaAirH2lStSrc(st)
	brf := xaAirH2lFreshBlk(st)
	brs := xaAirH2lFreshBlk(alTail(brf))
	sblk := alHead(brs)
	brj := xaAirH2lFreshBlk(alTail(brs))
	jblk := alHead(brj)
	st4 := xaAirH2lWordStrGuards(
		sOp,
		idxOp,
		xaAirH2lArgKindP(1, ak1, origArgs, args, kmap, "string"),
		kf,
		sblk,
		src,
		alTail(brj),
	)
	uir := xaAirH2lWordRawIdx(idxOp, nil, ck, st4)
	st6 := xaAirH2lWordBounds(
		sOp,
		alHead(uir),
		func() any { if alEqual(cname, "rt_b_bytes_f32_at") { return 4 }; return 8 }(),
		alHead(brf),
		sblk,
		src,
		alTail(uir),
	)
	fr := xaAirH2lWordF64Load(cname, sOp, alHead(uir), ck, st6)
	st7 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(fr)}, src), alTail(fr))
	st8 := xaAirH2lOpenBlk(sblk, nil, []any{"cold"}, st7)
	svr := xaAirH2lEmitFresh("val", "call.rt", []any{[]any{alSym("imm-sym"), cname}, sOp, idxOp}, st8)
	uvr := xaAirH2lEmitFresh(
		"f64",
		"call.rt",
		[]any{[]any{alSym("imm-sym"), "rt_f64_unbox"}, []any{alSym("var"), alHead(svr)}},
		alTail(svr),
	)
	st9 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(uvr)}, src), alTail(uvr))
	fvr := xaAirH2lFreshVal(st9)
	st10 := xaAirH2lOpenBlk(jblk, []any{[]any{alHead(fvr), "f64", nil}}, nil, alTail(fvr))
	return alTail(xaAirH2lBoxF64To(alHead(fvr), dst, facts, attrs, st10))
}

