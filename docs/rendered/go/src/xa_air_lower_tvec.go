// [Alien pure view (go) | 28 fns, 0 structs | 0 effectful]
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

// Element kind name string for packed vector kind tag ('f64 'f32 'i64 'i32 'u8).
func xaAirH2lTvecKindStr(ek any) any {
	if alEq(ek, alSym("f64")) {
		return "f64-vec"
	} else if alEq(ek, alSym("f32")) {
		return "f32-vec"
	} else if alEq(ek, alSym("i64")) {
		return "i64-vec"
	} else if alEq(ek, alSym("i32")) {
		return "i32-vec"
	} else if alEq(ek, alSym("u8")) {
		return "u8-vec"
	} else {
		return nil
	}
}

// Packed vector runtime subtag for element kind tag ('f64 'f32 'i64 'i32 'u8).
func xaAirH2lTvecSubtag(ek any) any {
	if alEq(ek, alSym("f64")) {
		return 56
	} else if alEq(ek, alSym("f32")) {
		return 88
	} else if alEq(ek, alSym("i64")) {
		return 136
	} else if alEq(ek, alSym("i32")) {
		return 184
	} else if alEq(ek, alSym("u8")) {
		return 248
	} else {
		return 0
	}
}

// Packed vector element byte stride for element kind tag ('f64 'f32 'i64 'i32 'u8).
func xaAirH2lTvecScale(ek any) any {
	if (alEq(ek, alSym("f64")) || alEq(ek, alSym("i64"))) {
		return 8
	} else if (alEq(ek, alSym("f32")) || alEq(ek, alSym("i32"))) {
		return 4
	} else {
		return 1
	}
}

// Packed vector raw AIR element type string for element kind tag ('f64 'f32 'i64 'i32 'u8).
func xaAirH2lTvecEty(ek any) any {
	if alEq(ek, alSym("f64")) {
		return "f64"
	} else if alEq(ek, alSym("f32")) {
		return "f32"
	} else if alEq(ek, alSym("i64")) {
		return "i64"
	} else if alEq(ek, alSym("i32")) {
		return "i32"
	} else {
		return "i8"
	}
}

// True when element kind tag produces a boxed/unboxed f64 result ('f64 or 'f32).
func xaAirH2lTvecFloatP(ek any) any {
	return (alEq(ek, alSym("f64")) || alEq(ek, alSym("f32")))
}

// Packed vector kind tag for certified affine FBIP setter routine name, else nil.
func xaAirH2lPackedSetKind(cname any) any {
	if alEqual(cname, "rt_fbip_i64_vec_set") {
		return alSym("i64")
	} else if alEqual(cname, "rt_fbip_f64_vec_set") {
		return alSym("f64")
	} else if alEqual(cname, "rt_fbip_i32_vec_set") {
		return alSym("i32")
	} else if alEqual(cname, "rt_fbip_f32_vec_set") {
		return alSym("f32")
	} else if alEqual(cname, "rt_fbip_u8_vec_set") {
		return alSym("u8")
	} else {
		return nil
	}
}

// Packed vector kind name for explicit `rt_b_*_vec_len` routine name, else nil.
func xaAirH2lTvecLenKind(cname any) any {
	if alEqual(cname, "rt_b_i64_vec_len") {
		return "i64-vec"
	} else if alEqual(cname, "rt_b_f64_vec_len") {
		return "f64-vec"
	} else if alEqual(cname, "rt_b_i32_vec_len") {
		return "i32-vec"
	} else if alEqual(cname, "rt_b_f32_vec_len") {
		return "f32-vec"
	} else if alEqual(cname, "rt_b_u8_vec_len") {
		return "u8-vec"
	} else {
		return nil
	}
}

// Typed element read lowered by `xa-air-h2l-emit-tvec-ref`: 'f64/'f32/'i64/'i32/'u8 for an explicit
// typed vector reader or `at` on a vector of known typed-vector kind, else nil.
func xaAirH2lTvecRefKind(cname any, args any, origArgs any, dsts any, attrs any, kmap any, valtbl any) any {
	if (!((alEqual(cname, "rt_b_at") ||
			alEqual(cname, "rt_b_f64_vec_ref") ||
			alEqual(cname, "rt_b_i64_vec_ref") ||
			alEqual(cname, "rt_b_i32_vec_ref") ||
			alEqual(cname, "rt_b_f32_vec_ref") ||
			alEqual(cname, "rt_b_u8_vec_ref")) &&
		(xaListLen(args) == 3) &&
		pairp(dsts) &&
		(alTail(dsts) == nil) &&
		(!(nth(0, alHead(dsts)) == nil)) &&
		alEq(xaAirVOpTag(nth(1, args)), alSym("var")) &&
		alEqual(xaAirVOpType(nth(1, args), valtbl), "val") &&
		alEqual(xaAirVOpType(nth(2, args), valtbl), "val"))) {
		return nil
	} else if alEqual(cname, "rt_b_f64_vec_ref") {
		return alSym("f64")
	} else if alEqual(cname, "rt_b_f32_vec_ref") {
		return alSym("f32")
	} else if alEqual(cname, "rt_b_i64_vec_ref") {
		return alSym("i64")
	} else if alEqual(cname, "rt_b_i32_vec_ref") {
		return alSym("i32")
	} else if alEqual(cname, "rt_b_u8_vec_ref") {
		return alSym("u8")
	} else {
		ak1h := xaAirVGetAttr(attrs, "k1")
		ak1 := func() any { if (ak1h == nil) { return nil }; return alTail(ak1h) }()
		if alTruthy(xaAirH2lArgKindP(1, ak1, origArgs, args, kmap, "f64-vec")) {
			return alSym("f64")
		} else if alTruthy(xaAirH2lArgKindP(1, ak1, origArgs, args, kmap, "f32-vec")) {
			return alSym("f32")
		} else if alTruthy(xaAirH2lArgKindP(1, ak1, origArgs, args, kmap, "i64-vec")) {
			return alSym("i64")
		} else if alTruthy(xaAirH2lArgKindP(1, ak1, origArgs, args, kmap, "i32-vec")) {
			return alSym("i32")
		} else if alTruthy(xaAirH2lArgKindP(1, ak1, origArgs, args, kmap, "u8-vec")) {
			return alSym("u8")
		} else {
			return nil
		}
	}
}

// True for 8-byte lanes (f64/i64 and boxed `vec` slots): a tagged fixnum index's raw bits (`i << 3`) are already the
// lane's byte offset, so the read indexes with scale 1 and needs no untagging `l.sar`.
func xaAirH2lTvecBitsIdxP(ek any) any {
	return (xaAirH2lTvecScale(ek) == 8)
}

// Emit the raw element load (constant offset or indexed SIB) for a packed typed vector read; an 8-byte lane takes
// `ui-op` as the tagged index bits (byte offset, scale 1), narrower lanes the untagged index.
// local
func xaAirH2lTvecLoadRaw(ek any, xOp any, uiOp any, constK any, st any) any {
	ety := xaAirH2lTvecEty(ek)
	sc := xaAirH2lTvecScale(ek)
	if (!(constK == nil)) {
		return xaAirH2lEmitFresh(
			ety,
			"l.load",
			[]any{
				[]any{alSym("imm-type"), ety},
				xOp,
				[]any{alSym("imm-i"), alWrap((11 + alWrap((sc * constK))))},
			},
			st,
		)
	} else {
		return xaAirH2lEmitFresh(
			ety,
			"l.loadx",
			[]any{
				[]any{alSym("imm-type"), ety},
				xOp,
				uiOp,
				[]any{alSym("imm-i"), func() any { if (sc == 8) { return 1 }; return sc }()},
				[]any{alSym("imm-i"), 11},
			},
			st,
		)
	}
}

// Lower an element read of a packed typed vector inline: fixnum index, unsigned bounds check
// against count at +3, raw element load at +11. Float elements ('f64/'f32) join unboxed into
// `f64-unbox-map`; narrow integers ('i32/'u8) sign/zero-extend directly to fixnums without an
// overflow branch.
func xaAirH2lEmitTvecRef(ek any, rtn any, xOp any, iOp any, known any, constK any, knownFix any, inb any, dst any, facts any, attrs any, st any) any {
	if (alTruthy(inb) && alTruthy(known) && (!(constK == nil)) && (!(alEq(ek, alSym("i64"))))) {
		er := xaAirH2lTvecLoadRaw(ek, xOp, nil, constK, st)
		if alEq(ek, alSym("f64")) {
			return alTail(xaAirH2lBoxF64To(alHead(er), dst, facts, attrs, alTail(er)))
		} else if alEq(ek, alSym("f32")) {
			wr := xaAirH2lEmitFresh("f64", "l.cvt.f64.f32", []any{[]any{alSym("var"), alHead(er)}}, alTail(er))
			return alTail(xaAirH2lBoxF64To(alHead(wr), dst, facts, attrs, alTail(wr)))
		} else {
			extop := func() any { if alEq(ek, alSym("u8")) { return "l.zext" }; return "l.sext" }()
			xr := xaAirH2lEmitFresh(
				"i64",
				extop,
				[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), alHead(er)}},
				alTail(er),
			)
			sr := xaAirH2lEmitFresh(
				"i64",
				"l.shl",
				[]any{[]any{alSym("var"), alHead(xr)}, []any{alSym("imm-i"), 3}},
				alTail(xr),
			)
			return xaAirH2lEmitDst(
				dst,
				"val",
				"l.fix.word",
				[]any{[]any{alSym("var"), alHead(sr)}},
				[]any{[]any{"tag0", true}},
				alTail(sr),
			)
		}
	} else {
		return xaAirH2lEmitTvecRefChk(ek, rtn, xOp, iOp, known, constK, knownFix, inb, dst, facts, attrs, st)
	}
}

// Finish the checked element read once the raw lane value `er` has been loaded.
// local
func xaAirH2lTvecRefFinish(ek any, rtn any, xOp any, iOp any, er any, sblk any, jblk any, src any, dst any, facts any, attrs any, st any) any {
	if alTruthy(xaAirH2lTvecFloatP(ek)) {
		fr := func() any { if alEq(ek, alSym("f32")) { return xaAirH2lEmitFresh("f64", "l.cvt.f64.f32", []any{[]any{alSym("var"), alHead(er)}}, st) }; return alCons(alHead(er), st) }()
		st4 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(fr)}, src), alTail(fr))
		st5 := xaAirH2lOpenBlk(sblk, nil, []any{"cold"}, st4)
		svr := xaAirH2lEmitFresh("val", "call.rt", []any{[]any{alSym("imm-sym"), rtn}, xOp, iOp}, st5)
		uvr := xaAirH2lEmitFresh(
			"f64",
			"call.rt",
			[]any{[]any{alSym("imm-sym"), "rt_f64_unbox"}, []any{alSym("var"), alHead(svr)}},
			alTail(svr),
		)
		st6 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(uvr)}, src), alTail(uvr))
		fvr := xaAirH2lFreshVal(st6)
		st7 := xaAirH2lOpenBlk(jblk, []any{[]any{alHead(fvr), "f64", nil}}, nil, alTail(fvr))
		return alTail(xaAirH2lBoxF64To(alHead(fvr), dst, facts, attrs, st7))
	} else if (alEq(ek, alSym("i32")) || alEq(ek, alSym("u8"))) {
		extop := func() any { if alEq(ek, alSym("u8")) { return "l.zext" }; return "l.sext" }()
		xr := xaAirH2lEmitFresh(
			"i64",
			extop,
			[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), alHead(er)}},
			st,
		)
		sxr := xaAirH2lEmitFresh(
			"i64",
			"l.shl",
			[]any{[]any{alSym("var"), alHead(xr)}, []any{alSym("imm-i"), 3}},
			alTail(xr),
		)
		fwr := xaAirH2lEmitFreshAttrs(
			"val",
			"l.fix.word",
			[]any{[]any{alSym("var"), alHead(sxr)}},
			[]any{[]any{"tag0", true}},
			alTail(sxr),
		)
		st5 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(fwr)}, src), alTail(fwr))
		st6 := xaAirH2lOpenBlk(sblk, nil, []any{"cold"}, st5)
		svr := xaAirH2lEmitFresh("val", "call.rt", []any{[]any{alSym("imm-sym"), rtn}, xOp, iOp}, st6)
		st7 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(svr)}, src), alTail(svr))
		return xaAirH2lOpenBlk(jblk, []any{[]any{dst, "val", nil}}, nil, st7)
	} else {
		sxv := xaAirH2lFreshVal(st)
		ovv := xaAirH2lFreshVal(alTail(sxv))
		s1 := xaAirH2lEmit(
			[]any{[]any{alHead(sxv), "i64"}, []any{alHead(ovv), "b1"}},
			"l.mul.ovf",
			[]any{[]any{alSym("var"), alHead(er)}, []any{alSym("imm-i"), 8}},
			nil,
			alTail(ovv),
		)
		bro := xaAirH2lFreshBlk(s1)
		st4 := func() any {
			__th_1 := alTail(bro)
			__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(ovv), sblk, nil, alHead(bro), nil, src), __th_1)
			return xaAirH2lOpenBlk(alHead(bro), nil, nil, __th_2)
		}()
		fwr := xaAirH2lEmitFreshAttrs(
			"val",
			"l.fix.word",
			[]any{[]any{alSym("var"), alHead(sxv)}},
			[]any{[]any{"tag0", true}},
			st4,
		)
		st5 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(fwr)}, src), alTail(fwr))
		st6 := xaAirH2lOpenBlk(sblk, nil, []any{"cold"}, st5)
		svr := xaAirH2lEmitFresh("val", "call.rt", []any{[]any{alSym("imm-sym"), rtn}, xOp, iOp}, st6)
		st7 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(jblk, []any{alHead(svr)}, src), alTail(svr))
		return xaAirH2lOpenBlk(jblk, []any{[]any{dst, "val", nil}}, nil, st7)
	}
}

// Emit the checked form of a typed element read (`xa-air-h2l-emit-tvec-ref`), skipping the bounds comparison when
// `inb` proves the constant index in range; a read whose every failing check raises takes the call-free trap form.
func xaAirH2lEmitTvecRefChk(ek any, rtn any, xOp any, iOp any, known any, constK any, knownFix any, inb any, dst any, facts any, attrs any, st any) any {
	if alTruthy(xaAirH2lTvecTrapP(ek, rtn, known, attrs)) {
		return xaAirH2lEmitTvecRefTrap(ek, rtn, xOp, iOp, known, constK, knownFix, inb, dst, facts, attrs, st)
	} else {
		return xaAirH2lEmitTvecRefJoin(ek, rtn, xOp, iOp, known, constK, knownFix, inb, dst, facts, attrs, st)
	}
}

// True when every failing check of a typed element read raises (an explicit `rt_b_*_vec_ref`, or `at` on a proven
// receiver) and no lane needs a returning call: an i64 lane outside the fixnum range boxes through `rtn` unless
// `fxuse` proves the immediately following instruction is an `h.fx.*` op that traps `int` on any non-fixnum.
// local
func xaAirH2lTvecTrapP(ek any, rtn any, known any, attrs any) any {
	return alAnd(
		((!(alEq(ek, alSym("i64")))) || (!(xaAirVGetAttr(attrs, "fxuse") == nil))),
		func() any {
			return alOr(known, func() any { return (!(alEqual(rtn, "rt_b_at"))) })
		},
	)
}

// Typed element read whose slow path only raises: a bad index reaches the shared `bounds` trap (the readers' own
// error), a negative one is rebased in a cold block, and a wrong receiver re-runs `rtn` in a never-returning block.
// An `inb` of `'var` (a variable index the vector shape facts proved within `[0, count)`) drops only the bounds
// comparison: the receiver and fixnum index checks stay.
func xaAirH2lEmitTvecRefTrap(ek any, rtn any, xOp any, iOp any, known any, constK any, knownFix any, inb any, dst any, facts any, attrs any, st any) any {
	src := xaAirH2lStSrc(st)
	brg := xaAirH2lFreshBlk(st)
	gblk := alHead(brg)
	bce := alOr(
		alAnd(inb, func() any { return (!(constK == nil)) }),
		func() any {
			return alAnd(alEq(inb, alSym("var")), func() any { return knownFix })
		},
	)
	brt := func() any { if alTruthy(bce) { return alCons(nil, alTail(brg)) }; return xaAirH2lEnsureTypeTrapBlk("bounds", src, alTail(brg)) }()
	tblk := alHead(brt)
	st1 := func() any { if alTruthy(known) { return alTail(brt) }; return xaAirH2lEmitSubtagGuard(xOp, xaAirH2lTvecSubtag(ek), gblk, src, alTail(brt)) }()
	st2 := func() any { if ((!(constK == nil)) || alTruthy(knownFix)) { return st1 }; return xaAirH2lEmitFixGuard(iOp, tblk, src, st1) }()
	cr := func() any {
		if ((constK == nil) && alEq(inb, alSym("var"))) {
			return xaAirH2lTvecVidxInb(ek, iOp, src, st2)
		} else if (constK == nil) {
			return xaAirH2lTvecVidxChk(ek, xOp, iOp, tblk, src, st2)
		} else if (!alTruthy(inb)) {
			return xaAirH2lTvecCidxChk(constK, xOp, tblk, src, st2)
		} else if alTruthy(known) {
			return nil
		} else {
			brl := xaAirH2lFreshBlk(st2)
			return alCons(alHead(brl), alCons(nil, xaAirH2lCloseBlk(xaAirH2lJumpTerm(alHead(brl), nil, src), alTail(brl))))
		}
	}()
	st3 := func() any {
		if (cr == nil) {
			return st2
		} else {
			s0 := func() any { if alTruthy(bce) { return alTail(alTail(cr)) }; return xaAirH2lFinishLocalTrapBlk("bounds", tblk, src, alTail(alTail(cr))) }()
			s1 := func() any { if alTruthy(known) { return s0 }; return xaAirH2lTvecEmitTrapBlk(gblk, rtn, xOp, iOp, src, s0) }()
			return xaAirH2lOpenBlk(
				alHead(cr),
				func() any { if (nth(1, cr) == nil) { return nil }; return []any{[]any{nth(1, cr), "i64", nil}} }(),
				nil,
				s1,
			)
		}
	}()
	uiOp := func() any { if ((!(cr == nil)) && (!(nth(1, cr) == nil))) { return []any{alSym("var"), nth(1, cr)} }; return nil }()
	er := xaAirH2lTvecLoadRaw(ek, xOp, uiOp, constK, st3)
	return xaAirH2lTvecRefFinishTr(ek, er, dst, facts, attrs, alTail(er))
}

// Bounds check of a variable fixnum index: below the count, or negative and rebased by `+ n` in a cold block, it
// enters the load block, else the `bounds` trap `tblk`. An 8-byte lane compares the tagged bits against `n << 3` and
// passes them on as the byte offset. Leaves no block open; returns `(load-blk index-param . st)`.
// local
func xaAirH2lTvecVidxChk(ek any, xOp any, iOp any, tblk any, src any, st any) any {
	bitsP := xaAirH2lTvecBitsIdxP(ek)
	wir := xaAirH2lEmitFresh("i64", "l.val.bits", []any{iOp}, st)
	sr := func() any {
		if alTruthy(bitsP) {
			return wir
		} else {
			return xaAirH2lEmitFresh(
				"i64",
				"l.sar",
				[]any{[]any{alSym("var"), alHead(wir)}, []any{alSym("imm-i"), 3}},
				alTail(wir),
			)
		}
	}()
	lr := xaAirH2lEmitFresh(
		"i64",
		"l.load",
		[]any{[]any{alSym("imm-type"), "i64"}, xOp, []any{alSym("imm-i"), 3}},
		alTail(sr),
	)
	l8r := func() any {
		if alTruthy(bitsP) {
			return xaAirH2lEmitFresh(
				"i64",
				"l.shl",
				[]any{[]any{alSym("var"), alHead(lr)}, []any{alSym("imm-i"), 3}},
				alTail(lr),
			)
		} else {
			return lr
		}
	}()
	cr := xaAirH2lEmitFresh(
		"b1",
		"l.ult",
		[]any{[]any{alSym("var"), alHead(sr)}, []any{alSym("var"), alHead(l8r)}},
		alTail(l8r),
	)
	brl := xaAirH2lFreshBlk(alTail(cr))
	brn := xaAirH2lFreshBlk(alTail(brl))
	st1 := func() any {
		__th_1 := alTail(brn)
		__th_2 := xaAirH2lCloseBlk(
			xaAirH2lBrTerm(alHead(cr), alHead(brl), []any{alHead(sr)}, alHead(brn), nil, src),
			__th_1,
		)
		return xaAirH2lOpenBlk(alHead(brn), nil, []any{"cold"}, __th_2)
	}()
	ur := func() any {
		if alTruthy(bitsP) {
			return xaAirH2lEmitFresh(
				"i64",
				"l.sar",
				[]any{[]any{alSym("var"), alHead(wir)}, []any{alSym("imm-i"), 3}},
				st1,
			)
		} else {
			return alCons(alHead(sr), st1)
		}
	}()
	ar := xaAirH2lEmitFresh(
		"i64",
		"l.add",
		[]any{[]any{alSym("var"), alHead(ur)}, []any{alSym("var"), alHead(lr)}},
		alTail(ur),
	)
	c2r := xaAirH2lEmitFresh(
		"b1",
		"l.ult",
		[]any{[]any{alSym("var"), alHead(ar)}, []any{alSym("var"), alHead(lr)}},
		alTail(ar),
	)
	pxr := func() any {
		if alTruthy(bitsP) {
			return xaAirH2lEmitFresh(
				"i64",
				"l.shl",
				[]any{[]any{alSym("var"), alHead(ar)}, []any{alSym("imm-i"), 3}},
				alTail(c2r),
			)
		} else {
			return alCons(alHead(ar), alTail(c2r))
		}
	}()
	st2 := xaAirH2lCloseBlk(
		xaAirH2lBrTerm(alHead(c2r), alHead(brl), []any{alHead(pxr)}, tblk, nil, src),
		alTail(pxr),
	)
	pr := xaAirH2lFreshVal(st2)
	return alCons(alHead(brl), alCons(alHead(pr), alTail(pr)))
}

// Variable fixnum index proven within `[0, count)`: enter the load block with no comparison, passing the tagged bits
// for an 8-byte lane (already the byte offset) or the untagged index otherwise. Leaves no block open; returns
// `(load-blk index-param . st)` like `xa-air-h2l-tvec-vidx-chk`.
// local
func xaAirH2lTvecVidxInb(ek any, iOp any, src any, st any) any {
	wir := xaAirH2lEmitFresh("i64", "l.val.bits", []any{iOp}, st)
	sr := func() any {
		if alTruthy(xaAirH2lTvecBitsIdxP(ek)) {
			return wir
		} else {
			return xaAirH2lEmitFresh(
				"i64",
				"l.sar",
				[]any{[]any{alSym("var"), alHead(wir)}, []any{alSym("imm-i"), 3}},
				alTail(wir),
			)
		}
	}()
	brl := xaAirH2lFreshBlk(alTail(sr))
	st1 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(alHead(brl), []any{alHead(sr)}, src), alTail(brl))
	pr := xaAirH2lFreshVal(st1)
	return alCons(alHead(brl), alCons(alHead(pr), alTail(pr)))
}

// Bounds check of a constant non-negative index (past the count it branches to `tblk`). Leaves no block open;
// returns `(load-blk nil . st)`.
// local
func xaAirH2lTvecCidxChk(constK any, xOp any, tblk any, src any, st any) any {
	lr := xaAirH2lEmitFresh(
		"i64",
		"l.load",
		[]any{[]any{alSym("imm-type"), "i64"}, xOp, []any{alSym("imm-i"), 3}},
		st,
	)
	cr := xaAirH2lEmitFresh(
		"b1",
		"l.ult",
		[]any{[]any{alSym("imm-i"), constK}, []any{alSym("var"), alHead(lr)}},
		alTail(lr),
	)
	brl := xaAirH2lFreshBlk(alTail(cr))
	return alCons(alHead(brl), alCons(nil, xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(cr), alHead(brl), nil, tblk, nil, src), alTail(brl))))
}

// Cold block `tblk` of a failed receiver guard: `rtn` on the original operands raises the exact type error.
// local
func xaAirH2lTvecEmitTrapBlk(tblk any, rtn any, xOp any, iOp any, src any, st any) any {
	return xaAirH2lCloseTrapCall(rtn, xOp, iOp, src, xaAirH2lOpenBlk(tblk, nil, []any{"cold"}, st))
}

// Close the open cold block with `rtn x i`, a runtime reader call on operands it rejects (it raises and never
// returns), then `unreachable`. Shared by the typed-vector and string reads.
func xaAirH2lCloseTrapCall(rtn any, xOp any, iOp any, src any, st any) any {
	cr := xaAirH2lEmitFresh("val", "call.rt", []any{[]any{alSym("imm-sym"), rtn}, xOp, iOp}, st)
	return xaAirH2lCloseBlk(xaAirMkTerm("unreachable", nil, src, nil), alTail(cr))
}

// Finish a trap-form read in its load block: floats join the unboxed-f64 map, i32/u8 lanes become `tag0`
// fixnums directly in `dst`, and fixnum-consumed i64 lanes check 61-bit range with `l.mul.ovf` and trap `int`.
// local
func xaAirH2lTvecRefFinishTr(ek any, er any, dst any, facts any, attrs any, st any) any {
	if alEq(ek, alSym("f64")) {
		return alTail(xaAirH2lBoxF64To(alHead(er), dst, facts, attrs, st))
	} else if alEq(ek, alSym("f32")) {
		wr := xaAirH2lEmitFresh("f64", "l.cvt.f64.f32", []any{[]any{alSym("var"), alHead(er)}}, st)
		return alTail(xaAirH2lBoxF64To(alHead(wr), dst, facts, attrs, alTail(wr)))
	} else if alEq(ek, alSym("i64")) {
		src := xaAirH2lStSrc(st)
		brt := xaAirH2lEnsureTypeTrapBlk("int", src, st)
		itblk := alHead(brt)
		sxv := xaAirH2lFreshVal(alTail(brt))
		ovv := xaAirH2lFreshVal(alTail(sxv))
		s1 := xaAirH2lEmit(
			[]any{[]any{alHead(sxv), "i64"}, []any{alHead(ovv), "b1"}},
			"l.mul.ovf",
			[]any{[]any{alSym("var"), alHead(er)}, []any{alSym("imm-i"), 8}},
			nil,
			alTail(ovv),
		)
		bro := xaAirH2lFreshBlk(s1)
		s2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(ovv), itblk, nil, alHead(bro), nil, src), alTail(bro))
		s3 := xaAirH2lFinishLocalTrapBlk("int", itblk, src, s2)
		s4 := xaAirH2lOpenBlk(alHead(bro), nil, nil, s3)
		s5 := xaAirH2lEmitDst(
			dst,
			"val",
			"l.fix.word",
			[]any{[]any{alSym("var"), alHead(sxv)}},
			[]any{[]any{"tag0", true}},
			s4,
		)
		return xaAirH2lStSetKinds(s5, xaSbPut(dst, "fix", xaAirH2lStKmap(s5)), xaAirH2lStDkmap(s5))
	} else {
		xr := xaAirH2lEmitFresh(
			"i64",
			func() any { if alEq(ek, alSym("u8")) { return "l.zext" }; return "l.sext" }(),
			[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), alHead(er)}},
			st,
		)
		sr := xaAirH2lEmitFresh(
			"i64",
			"l.shl",
			[]any{[]any{alSym("var"), alHead(xr)}, []any{alSym("imm-i"), 3}},
			alTail(xr),
		)
		return xaAirH2lEmitDst(
			dst,
			"val",
			"l.fix.word",
			[]any{[]any{alSym("var"), alHead(sr)}},
			[]any{[]any{"tag0", true}},
			alTail(sr),
		)
	}
}

// Checked typed element read whose slow path may return (an i64 lane, or `at` on an unproven receiver): every
// failing check calls `rtn` in one cold block that rejoins the fast path's result.
func xaAirH2lEmitTvecRefJoin(ek any, rtn any, xOp any, iOp any, known any, constK any, knownFix any, inb any, dst any, facts any, attrs any, st any) any {
	src := xaAirH2lStSrc(st)
	brs := xaAirH2lFreshBlk(st)
	sblk := alHead(brs)
	brj := xaAirH2lFreshBlk(alTail(brs))
	jblk := alHead(brj)
	st1 := func() any { if alTruthy(known) { return alTail(brj) }; return xaAirH2lEmitSubtagGuard(xOp, xaAirH2lTvecSubtag(ek), sblk, src, alTail(brj)) }()
	st2 := func() any { if ((!(constK == nil)) || alTruthy(knownFix)) { return st1 }; return xaAirH2lEmitFixGuard(iOp, sblk, src, st1) }()
	bitsP := alAnd((constK == nil), func() any { return xaAirH2lTvecBitsIdxP(ek) })
	uir := func() any {
		if (!(constK == nil)) {
			return alCons([]any{alSym("imm-i"), constK}, st2)
		} else {
			wir := xaAirH2lEmitFresh("i64", "l.val.bits", []any{iOp}, st2)
			sr := func() any {
				if alTruthy(bitsP) {
					return wir
				} else {
					return xaAirH2lEmitFresh(
						"i64",
						"l.sar",
						[]any{[]any{alSym("var"), alHead(wir)}, []any{alSym("imm-i"), 3}},
						alTail(wir),
					)
				}
			}()
			return alCons([]any{alSym("var"), alHead(sr)}, alTail(sr))
		}
	}()
	uiOp := alHead(uir)
	bce := alOr(
		alAnd(inb, func() any { return (!(constK == nil)) }),
		func() any {
			return alEq(inb, alSym("var"))
		},
	)
	st3 := func() any {
		if alTruthy(bce) {
			return alTail(uir)
		} else {
			lr0 := xaAirH2lEmitFresh(
				"i64",
				"l.load",
				[]any{[]any{alSym("imm-type"), "i64"}, xOp, []any{alSym("imm-i"), 3}},
				alTail(uir),
			)
			lr := func() any {
				if alTruthy(bitsP) {
					return xaAirH2lEmitFresh(
						"i64",
						"l.shl",
						[]any{[]any{alSym("var"), alHead(lr0)}, []any{alSym("imm-i"), 3}},
						alTail(lr0),
					)
				} else {
					return lr0
				}
			}()
			bndr := xaAirH2lEmitFresh("b1", "l.ult", []any{uiOp, []any{alSym("var"), alHead(lr)}}, alTail(lr))
			brf := xaAirH2lFreshBlk(alTail(bndr))
			__th_1 := alTail(brf)
			__th_2 := xaAirH2lCloseBlk(xaAirH2lBrTerm(alHead(bndr), alHead(brf), nil, sblk, nil, src), __th_1)
			return xaAirH2lOpenBlk(alHead(brf), nil, nil, __th_2)
		}
	}()
	er := xaAirH2lTvecLoadRaw(ek, xOp, uiOp, constK, st3)
	return xaAirH2lTvecRefFinish(ek, rtn, xOp, iOp, er, sblk, jblk, src, dst, facts, attrs, alTail(er))
}

// Unbox/validate lane value `x` for packed setter of kind `ek` and emit `l.storex`. For 8-byte lanes (`f64`/`i64`),
// `i-var` holds the tagged fixnum bits (byte offset, scale 1) matching `xa-air-h2l-tvec-load-raw`.
// local
func xaAirH2lEmitPackedSetStore(ek any, v any, iVar any, x any, knownX any, fail any, src any, st any) any {
	ty := xaAirH2lTvecEty(ek)
	sc0 := xaAirH2lTvecScale(ek)
	sc := func() any { if (sc0 == 8) { return 1 }; return sc0 }()
	if alTruthy(xaAirH2lTvecFloatP(ek)) {
		fr := xaAirH2lUnboxF64Chk(x, knownX, fail, src, st)
		lane := func() any { if alEq(ek, alSym("f32")) { return xaAirH2lEmitFresh("f32", "l.cvt.f32.f64", []any{[]any{alSym("var"), alHead(fr)}}, alTail(fr)) }; return fr }()
		return xaAirH2lEmitFacts(
			nil,
			"l.storex",
			[]any{
				[]any{alSym("imm-type"), ty},
				v,
				[]any{alSym("var"), iVar},
				[]any{alSym("imm-i"), sc},
				[]any{alSym("imm-i"), 11},
				[]any{alSym("var"), alHead(lane)},
			},
			nil,
			nil,
			alTail(lane),
		)
	} else {
		s6 := func() any { if alTruthy(knownX) { return st }; return xaAirH2lEmitFixGuard(x, fail, src, st) }()
		xw := xaAirH2lEmitFresh("i64", "l.val.bits", []any{x}, s6)
		raw := xaAirH2lEmitFresh(
			"i64",
			"l.sar",
			[]any{[]any{alSym("var"), alHead(xw)}, []any{alSym("imm-i"), 3}},
			alTail(xw),
		)
		lane := func() any {
			if alEq(ek, alSym("u8")) {
				ok := xaAirH2lGuard(
					"l.ule",
					[]any{[]any{alSym("var"), alHead(raw)}, []any{alSym("imm-i"), 255}},
					fail,
					src,
					alTail(raw),
				)
				return xaAirH2lEmitFresh(
					"i8",
					"l.trunc",
					[]any{[]any{alSym("imm-type"), "i8"}, []any{alSym("var"), alHead(raw)}},
					ok,
				)
			} else if alEq(ek, alSym("i32")) {
				__th_1 := xaAirH2lGuard(
					"l.ge",
					[]any{[]any{alSym("var"), alHead(raw)}, []any{alSym("imm-i"), -2147483648}},
					fail,
					src,
					alTail(raw),
				)
				__th_2 := xaAirH2lGuard(
					"l.le",
					[]any{[]any{alSym("var"), alHead(raw)}, []any{alSym("imm-i"), 2147483647}},
					fail,
					src,
					__th_1,
				)
				return xaAirH2lEmitFresh(
					"i32",
					"l.trunc",
					[]any{[]any{alSym("imm-type"), "i32"}, []any{alSym("var"), alHead(raw)}},
					__th_2,
				)
			} else {
				return raw
			}
		}()
		return xaAirH2lEmitFacts(
			nil,
			"l.storex",
			[]any{
				[]any{alSym("imm-type"), ty},
				v,
				[]any{alSym("var"), iVar},
				[]any{alSym("imm-i"), sc},
				[]any{alSym("imm-i"), 11},
				[]any{alSym("var"), alHead(lane)},
			},
			nil,
			nil,
			alTail(lane),
		)
	}
}

// Inline certified affine packed vector setters (`rt_fbip_{i64,f64,i32,f32,u8}_vec_set`).
// Checks sandbox != 2, subtag (skipped if `known-v`), in-place ownership via `rt_w1d_vec_writable` (the nursery or
// current arena, or old space outside arenas: the exact test the FBIP routines apply, so large vectors stay inline;
// expanded inline on x86-64, zero privileged TC slot reads in user AIR!), non-negative in-bounds fixnum index, and raw
// lane value (consuming `f64-unbox-map` directly for f64/f32 so box allocation is elided). For 8-byte lanes (`i64`/`f64`),
// checks the tagged fixnum bits directly against `len << 3` and stores with scale 1, sharing the exact bounds expression
// and byte offset with `i64-vec-ref`/`f64-vec-ref`. Cold slow path re-boxes elided f64 if needed and delegates to the
// full FBIP routine for frozen/sandboxed/negative-index/fixnum-to-f64/error cases.
func xaAirH2lEmitPackedSet(ek any, args any, knownV any, knownI any, knownX any, dst any, st any) any {
	v := nth(1, args)
	idx := nth(2, args)
	x := nth(3, args)
	uvX := func() any { if alTruthy(xaAirH2lTvecFloatP(ek)) { return xaAirH2lLookupUnboxedF64(x, st) }; return nil }()
	bitsP := xaAirH2lTvecBitsIdxP(ek)
	src := xaAirH2lStSrc(st)
	slow := xaAirH2lFreshBlk(st)
	fail := alHead(slow)
	join := xaAirH2lFreshBlk(alTail(slow))
	sb := xaAirH2lEmitFresh(
		"i64",
		"l.tc.load",
		[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("imm-sym"), "sandbox"}},
		alTail(join),
	)
	s0 := xaAirH2lGuard(
		"l.ne",
		[]any{[]any{alSym("var"), alHead(sb)}, []any{alSym("imm-i"), 2}},
		fail,
		src,
		alTail(sb),
	)
	s1 := func() any { if alTruthy(knownV) { return s0 }; return xaAirH2lEmitSubtagGuard(v, xaAirH2lTvecSubtag(ek), fail, src, s0) }()
	vw := xaAirH2lEmitFresh("i64", "l.val.bits", []any{v}, s1)
	obj := xaAirH2lEmitFresh(
		"i64",
		"l.sub",
		[]any{[]any{alSym("var"), alHead(vw)}, []any{alSym("imm-i"), 5}},
		alTail(vw),
	)
	owner := xaAirH2lEmitFresh(
		"i64",
		"call.rt",
		[]any{[]any{alSym("imm-sym"), "rt_w1d_vec_writable"}, []any{alSym("var"), alHead(obj)}},
		alTail(obj),
	)
	s3 := xaAirH2lGuard(
		"l.ne",
		[]any{[]any{alSym("var"), alHead(owner)}, []any{alSym("imm-i"), 0}},
		fail,
		src,
		alTail(owner),
	)
	s4 := func() any { if alTruthy(knownI) { return s3 }; return xaAirH2lEmitFixGuard(idx, fail, src, s3) }()
	iw := xaAirH2lEmitFresh("i64", "l.val.bits", []any{idx}, s4)
	i := func() any {
		if alTruthy(bitsP) {
			return iw
		} else {
			return xaAirH2lEmitFresh(
				"i64",
				"l.sar",
				[]any{[]any{alSym("var"), alHead(iw)}, []any{alSym("imm-i"), 3}},
				alTail(iw),
			)
		}
	}()
	lenr0 := xaAirH2lEmitFresh(
		"i64",
		"l.load",
		[]any{[]any{alSym("imm-type"), "i64"}, v, []any{alSym("imm-i"), 3}},
		alTail(i),
	)
	lenr := func() any {
		if alTruthy(bitsP) {
			return xaAirH2lEmitFresh(
				"i64",
				"l.shl",
				[]any{[]any{alSym("var"), alHead(lenr0)}, []any{alSym("imm-i"), 3}},
				alTail(lenr0),
			)
		} else {
			return lenr0
		}
	}()
	s5 := xaAirH2lGuard(
		"l.ult",
		[]any{[]any{alSym("var"), alHead(i)}, []any{alSym("var"), alHead(lenr)}},
		fail,
		src,
		alTail(lenr),
	)
	s7 := xaAirH2lEmitPackedSetStore(
		ek,
		v,
		alHead(i),
		x,
		alOr(knownX, func() any { return (!(uvX == nil)) }),
		fail,
		src,
		s5,
	)
	s8 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(alHead(join), []any{xaAirVOpArg1(v)}, src), s7)
	s9 := xaAirH2lOpenBlk(fail, nil, []any{"cold"}, s8)
	ret := func() any {
		if (!(uvX == nil)) {
			bx := xaAirH2lBoxF64To(uvX, nil, nil, nil, s9)
			return xaAirH2lEmitFresh(
				"val",
				"call.rt",
				[]any{nth(0, args), v, idx, []any{alSym("var"), alHead(bx)}},
				alTail(bx),
			)
		} else {
			return xaAirH2lEmitFresh("val", "call.rt", args, s9)
		}
	}()
	s10 := xaAirH2lCloseBlk(xaAirH2lJumpTerm(alHead(join), []any{alHead(ret)}, src), alTail(ret))
	return xaAirH2lOpenBlk(alHead(join), []any{[]any{dst, "val", nil}}, nil, s10)
}

// Drop the entry guards a guard-eliding worker may skip; B calls this where `__air_lam_<name>_f64` is built.
// The stub drops nothing and returns the function unchanged.
func xaAirLWorkerDropGuards(fn any) any {
	return fn
}

// Module-wide certifier on final AIR-H, run before any chunk split; returns `(fns . data-kinds)`. With no
// proposals in the module (always, until W13-C) both inputs come back unchanged.
func xaAirWproofCertifyFns(fns any, dataKinds any) any {
	return alCons(fns, dataKinds)
}

// AIR-L revalidation of `wproof` call sites at the end of `xa-air-opt-l-fn`; the stub returns the function.
func xaAirWproofLCheck(lfn any) any {
	return lfn
}

// Sound over-approximation of "this module may carry W13-C proof proposals", which keeps chunk-local workers
// (that never see a certificate table) off such modules. The stub reports none.
func xaAirWproofModuleProposalsP(cmod any) any {
	return nil
}

