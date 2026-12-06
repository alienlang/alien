// [Alien pure view (go) | 53 fns, 0 structs | 0 effectful]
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
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alGet(m any, k any) any { if mp, ok := m.(map[any]any); ok { return mp[k] }; panic("get: expected map[any]any") }
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}
func alHas(m any, k any) bool { if mp, ok := m.(map[any]any); ok { _, ok := mp[k]; return ok }; panic("map-has: expected map") }

// True when indexed memory op scale `isc` and index `idx` access unit-strided lane `u` of stride `sc`:
// either untagged IV `u` with scale `sc`, or (for 8-byte lanes on a tagged IV) raw tagged bits `X` with scale 1.
func xaAirOptLvIdxOkP(idx any, isc any, sc int64, iv any, fx any) any {
	return alOr(
		alAnd(
			alEqual(isc, sc),
			func() any {
				return xaAirOptLoopUP(idx, alVecRef(iv, 1), alVecRef(iv, 2), fx)
			},
		),
		func() any {
			return alAnd(
				(sc == 8),
				func() any {
					return alAnd(
						alVecRef(iv, 2),
						func() any {
							return alAnd(alEqual(isc, 1), func() any { return xaAirOptLoopXP(idx, alVecRef(iv, 1), true, fx) })
						},
					)
				},
			)
		},
	)
}

// True when `op` is a `l.loadx` reading a contiguous unit-indexed element of type `ety`, scale `sc`, offset `off`
// from an invariant vector/string with kind `kind`, using the loop's IV. Returns the base operand or nil.
func xaAirOptLvLoadxBase(ins any, ety any, sc int64, off int64, kind any, lp any, iv any, fx any) any {
	op := xaAirOptLicmOpstr(xaAirInstOp(ins))
	args := xaAirInstArgs(ins)
	if (alEqual(op, "l.loadx") &&
		(xaListLen(args) == 5) &&
		pairp(nth(0, args)) &&
		alEq(alHead(nth(0, args)), alSym("imm-type")) &&
		alEqual(alStr(nth(1, nth(0, args))), ety) &&
		alEqual(xaAirOptLoopImm(nth(4, args)), off) &&
		alTruthy(xaAirOptLvIdxOkP(nth(2, args), xaAirOptLoopImm(nth(3, args)), sc, iv, fx)) &&
		alTruthy(xaAirOptLicmVarP(nth(1, args))) &&
		alTruthy(xaAirOptLoopKindP(xaAirOptLicmFactsOf(nth(1, nth(1, args)), alVecRef(fx, 2)), kind)) &&
		alTruthy(xaAirOptLoopInvP(nth(1, args), lp, fx))) {
		return nth(1, args)
	} else {
		return nil
	}
}

// True when operand `a` is `(l.loadx ...)` matching `xa-air-opt-lv-loadx-base`; returns base operand or nil.
func xaAirOptLvLoadxOp(a any, ety any, sc int64, off int64, kind any, lp any, iv any, fx any) any {
	ins := func() any { if alTruthy(xaAirOptLicmVarP(a)) { return xaAirOptLoopDef(nth(1, a), fx) }; return nil }()
	if (ins == nil) {
		return nil
	} else {
		return xaAirOptLvLoadxBase(ins, ety, sc, off, kind, lp, iv, fx)
	}
}

// True when `a` is an `i64` zero-extension of a contiguous `i8` load from `kind` at offset `off`: returns (base . nil)
// for untagged `(l.zext i64 b)` or (base . t) for tagged `(l.shl (l.zext i64 b) 3)`, else nil.
func xaAirOptLvByteOp(a any, kind any, off int64, lp any, iv any, fx any) any {
	op := xaAirOptLoopDefOp(a, fx)
	args := xaAirOptLoopDefArgs(a, fx)
	if (alEqual(op, "l.zext") && (xaListLen(args) == 2)) {
		b := xaAirOptLvLoadxOp(nth(1, args), "i8", 1, off, kind, lp, iv, fx)
		if (b == nil) {
			return nil
		} else {
			return alCons(b, nil)
		}
	} else if (alEqual(op, "l.shl") && (xaListLen(args) == 2) && alEqual(xaAirOptLoopImm(nth(1, args)), 3)) {
		z := nth(0, args)
		za := func() any { if alEqual(xaAirOptLoopDefOp(z, fx), "l.zext") { return xaAirOptLoopDefArgs(z, fx) }; return nil }()
		b := func() any { if (pairp(za) && (xaListLen(za) == 2)) { return xaAirOptLvLoadxOp(nth(1, za), "i8", 1, off, kind, lp, iv, fx) }; return nil }()
		if (b == nil) {
			return nil
		} else {
			return alCons(b, true)
		}
	} else {
		return nil
	}
}

// Checks that every header parameter of `lp` other than `pidx` and the allowed varying indices `ok-idxs` is loop
// invariant (passed back unchanged by the latch).
func xaAirOptLvOtherInvP(hps any, k int64, pidx any, okIdxs any, lp any, fx any) any {
	if (hps == nil) {
		return true
	} else if ((k == pidx) ||
		alTruthy(xaAirOptLvMemI64P(k, okIdxs)) ||
		alEqual(nth(k, alVecRef(lp, 6)), []any{alSym("var"), nth(0, alHead(hps))})) {
		return xaAirOptLvOtherInvP(alTail(hps), alWrap((k + 1)), pidx, okIdxs, lp, fx)
	} else {
		return nil
	}
}

// True when integer `x` appears in list `xs`.
func xaAirOptLvMemI64P(x int64, xs any) any {
	if (xs == nil) {
		return nil
	} else if (x == alHead(xs)) {
		return true
	} else {
		return xaAirOptLvMemI64P(x, alTail(xs))
	}
}

// Replaces element at index `idx` of list `xs` with `val`.
func xaAirOptLvSetNth(xs any, idx int64, val any, k int64, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaAirOptLvSetNth(
			alTail(xs),
			idx,
			val,
			alWrap((k + 1)),
			alCons(func() any { if (k == idx) { return val }; return alHead(xs) }(), acc),
		)
	}
}

// True when `op` is a pure integer/unsigned comparison producing `b1`.
func xaAirOptLvCmpOpP(op any) any {
	return (alEqual(op, "l.eq") ||
		alEqual(op, "l.ne") ||
		alEqual(op, "l.lt") ||
		alEqual(op, "l.le") ||
		alEqual(op, "l.gt") ||
		alEqual(op, "l.ge") ||
		alEqual(op, "l.ult") ||
		alEqual(op, "l.ule") ||
		alEqual(op, "l.ugt") ||
		alEqual(op, "l.uge"))
}

// True when a block contains no calls, allocs, stores, or region/sync ops (pure reads/ALU/comparisons only).
func xaAirOptLvPureBlkP(blk any) any {
	return xaAirOptLvPureInstsP(xaAirBlkInsts(blk), 0, alLen(xaAirBlkInsts(blk)))
}

// Tail-recursive instruction scan for xa-air-opt-lv-pure-blk-p.
func xaAirOptLvPureInstsP(insts any, i int64, n int64) any {
	if (i >= n) {
		return true
	} else {
		op := xaAirOptLicmOpstr(xaAirInstOp(alVecRef(insts, i)))
		if (alEq(xaAirOptLicmOpClass(op), alSym("pure")) ||
			alTruthy(xaAirOptLvCmpOpP(op)) ||
			alEqual(op, "l.load") ||
			alEqual(op, "l.loadx") ||
			alEqual(op, "l.mul.ovf")) {
			return xaAirOptLvPureInstsP(insts, alWrap((i + 1)), n)
		} else {
			return nil
		}
	}
}

// True when every non-cold block in `bids` is pure (no calls, allocs, stores, or region/sync ops).
func xaAirOptLvNoncoldPureP(bids any, blocks any) any {
	if (bids == nil) {
		return true
	} else {
		blk := alVecRef(blocks, alHead(bids))
		if (alTruthy(xaAirOptLicmTagP(xaAirBlkAttrs(blk), "cold")) || alTruthy(xaAirOptLvPureBlkP(blk))) {
			return xaAirOptLvNoncoldPureP(alTail(bids), blocks)
		} else {
			return nil
		}
	}
}

// Counts `l.loadx` and `l.storex` instructions in `blk`: returns `(nloads . nstores)`.
func xaAirOptLvMemCounts(insts any, i int64, n int64, nl int64, ns int64) any {
	if (i >= n) {
		return alCons(nl, ns)
	} else {
		op := xaAirOptLicmOpstr(xaAirInstOp(alVecRef(insts, i)))
		return xaAirOptLvMemCounts(
			insts,
			alWrap((i + 1)),
			n,
			func() any { if alEqual(op, "l.loadx") { return alWrap((nl + 1)) }; return nl }(),
			func() any { if alEqual(op, "l.storex") { return alWrap((ns + 1)) }; return ns }(),
		)
	}
}

// Builds the common vector loop header block `vhdr`: params copied from `H` (plus `extra-ps`), tests `X <= lim_v`,
// branches to `vbody` or `exit-ref`. Returns `(vhdr-blk vhdr-name h-vars extra-vars xv taken)`.
func xaAirOptLvMkVhdr(lp any, iv any, fx any, limV any, extraPs any, vbodyName any, exitRefFn any, taken any) any {
	hps := xaAirBlkParams(alVecRef(alVecRef(fx, 0), alVecRef(lp, 0)))
	vn := xaAirOptLoopFreshBlk(alVecRef(lp, 5), "_vec", 0, alVecRef(fx, 1), taken)
	r := xaAirOptLoopNameVals(hps, fx, map[any]any{}, alPut(taken, vn, true))
	vps := xaAirOptLoopRenParams(hps, alHead(r), nil)
	hvars := xaAirOptLoopParamVars(vps, nil)
	evars := xaAirOptLoopParamVars(extraPs, nil)
	ms0 := xaAirOptLoopMs(alTail(r))
	ivop := nth(alVecRef(iv, 0), hvars)
	xv := func() any { if alTruthy(alVecRef(iv, 2)) { return xaAirOptLoopEmit(ms0, "lv_vx", "i64", "l.val.bits", []any{ivop}, fx) }; return alCons(ivop, ms0) }()
	cv := xaAirOptLoopEmit(alTail(xv), "lv_vc", "b1", "l.le", []any{alHead(xv), limV}, fx)
	eref := func() any { if stringp(exitRefFn) { return []any{alSym("blk-ref"), exitRefFn, append(hvars, evars)} }; return []any{alSym("blk-ref"), alVecRef(lp, 5), hvars} }()
	term := xaAirMkTerm("br", []any{alHead(cv), []any{alSym("blk-ref"), vbodyName, nil}, eref}, nil, nil)
	blk := xaAirMkBlk(
		-1,
		vn,
		append(vps, extraPs),
		xaAirListToVec(reverse(alVecRef(alTail(cv), 0))),
		term,
		[]any{"loop-header"},
	)
	return []any{blk, vn, hvars, evars, alHead(xv), alVecRef(alTail(cv), 1)}
}

// Emits the common vector preheader range checks (`b0 >= 0`, `lim_v = L - W*step`, `lim_v < L`, `b0 <= lim_v`,
// `L + step > L`, and `u_hi = untag(L - 1)`): returns `#(conds lim_v ml uhi ms)` or nil.
func xaAirOptLvPreRange(lp any, iv any, fx any, dk any, w int64) any {
	am := alVecRef(dk, 2)
	pval := alVecRef(iv, 2)
	step := alVecRef(iv, 5)
	wstep := alWrap((w * step))
	b0 := xaAirOptLoopB0(iv, dk, xaAirOptLoopMs(alVecRef(dk, 3)), fx)
	ml := xaAirOptLoopMat(alVecRef(iv, 4), lp, fx, am, alTail(b0), 0)
	if (ml == nil) {
		return nil
	} else {
		c1 := xaAirOptLoopEmit(
			alTail(ml),
			"lv_nn",
			"b1",
			"l.ge",
			[]any{alHead(b0), []any{alSym("imm-i"), 0}},
			fx,
		)
		limv := xaAirOptLoopEmit(
			alTail(c1),
			"lv_vl",
			"i64",
			"l.sub",
			[]any{alHead(ml), []any{alSym("imm-i"), wstep}},
			fx,
		)
		c2 := xaAirOptLoopEmit(alTail(limv), "lv_vw", "b1", "l.lt", []any{alHead(limv), alHead(ml)}, fx)
		c3 := xaAirOptLoopEmit(alTail(c2), "lv_vt", "b1", "l.le", []any{alHead(b0), alHead(limv)}, fx)
		lc := xaAirOptLoopEmit(
			alTail(c3),
			"lv_lc",
			"i64",
			"l.add",
			[]any{alHead(ml), []any{alSym("imm-i"), step}},
			fx,
		)
		c4 := xaAirOptLoopEmit(alTail(lc), "lv_nw", "b1", "l.gt", []any{alHead(lc), alHead(ml)}, fx)
		lm1 := xaAirOptLoopEmit(
			alTail(c4),
			"lv_m1",
			"i64",
			"l.sub",
			[]any{alHead(ml), []any{alSym("imm-i"), 1}},
			fx,
		)
		uhi := func() any {
			if alTruthy(pval) {
				return xaAirOptLoopEmit(
					alTail(lm1),
					"lv_uh",
					"i64",
					"l.sar",
					[]any{alHead(lm1), []any{alSym("imm-i"), 3}},
					fx,
				)
			} else {
				return lm1
			}
		}()
		return []any{
			[]any{alHead(c1), alHead(c2), alHead(c3), alHead(c4)},
			alHead(limv),
			alHead(ml),
			alHead(uhi),
			alTail(uhi),
		}
	}
}

// Emits a bounds check `uhi < len(v)` for vector/string `v` (length offset `loff`: 3 for pvec, 6 for string):
// returns `(cond . state)`.
func xaAirOptLvChkLen(v any, loff int64, uhi any, ms any, fx any) any {
	ln := xaAirOptLoopEmit(
		ms,
		"lv_ln",
		"i64",
		"l.load",
		[]any{[]any{alSym("imm-type"), "i64"}, v, []any{alSym("imm-i"), loff}},
		fx,
	)
	return xaAirOptLoopEmit(alTail(ln), "lv_bl", "b1", "l.lt", []any{uhi, alHead(ln)}, fx)
}

// Emits the vector IV advance `i_v + w*step` (re-tagged if `pval`): returns `(iv-next . state)`.
func xaAirOptLvStepIv(xv any, iv any, w int64, ms any, fx any) any {
	xn := xaAirOptLoopEmit(
		ms,
		"lv_vn",
		"i64",
		"l.add",
		[]any{xv, []any{alSym("imm-i"), alWrap((w * alVecRef(iv, 5)))}},
		fx,
	)
	if alTruthy(alVecRef(iv, 2)) {
		return xaAirOptLoopEmit(alTail(xn), "lv_vf", "val", "l.fix.word", []any{alHead(xn)}, fx)
	} else {
		return xn
	}
}

// Matches an accumulator increment block `iblk`: computes `acc + step` (8 for tagged `val`, 1 for `i64`) and jumps
// to `jname` with that single result. Returns `acc-val-p` (t or nil) or 'no.
func xaAirOptLvBeqIncP(iblk any, jname any, accNm any, accVal any, fx any) any {
	term := xaAirBlkTerm(iblk)
	args := func() any { if (term == nil) { return nil }; return xaAirTermArgs(term) }()
	if (!(alTruthy(xaAirOptLvPureBlkP(iblk)) &&
		(!(term == nil)) &&
		alEqual(xaAirOptLicmOpstr(xaAirTermOp(term)), "jump") &&
		(xaListLen(args) == 1) &&
		alEqual(nth(1, alHead(args)), jname) &&
		(xaListLen(nth(2, alHead(args))) == 1))) {
		return nil
	} else {
		v := alHead(nth(2, alHead(args)))
		st := xaAirOptLoopPlainStep(v, accNm, accVal, fx)
		return alEqual(st, func() any { if alTruthy(accVal) { return 8 }; return 1 }())
	}
}

// Recognizes a 16-wide byte-equal-count loop: returns `#(src tgt tagged-cmp off loff acc-idx acc-val)` or nil.
func xaAirOptLvMatchBeq(lp any, iv any, fx any) any {
	blocks := alVecRef(fx, 0)
	blkidx := alVecRef(fx, 1)
	bids := alVecRef(lp, 2)
	tbid := alGet(blkidx, nth(1, alVecRef(iv, 6)))
	tblk := func() any { if numberp(tbid) { return alVecRef(blocks, tbid) }; return nil }()
	tterm := func() any { if (tblk == nil) { return nil }; return xaAirBlkTerm(tblk) }()
	targs := func() any { if (tterm == nil) { return nil }; return xaAirTermArgs(tterm) }()
	if (!((xaListLen(bids) == 4) &&
		(!(tblk == nil)) &&
		alTruthy(xaAirOptLvPureBlkP(tblk)) &&
		alEqual(xaAirOptLvMemCounts(xaAirBlkInsts(tblk), 0, alLen(xaAirBlkInsts(tblk)), 0, 0), alCons(1, 0)) &&
		(!(tterm == nil)) &&
		alEqual(xaAirOptLicmOpstr(xaAirTermOp(tterm)), "br") &&
		(xaListLen(targs) == 3) &&
		alEqual(xaAirOptLoopDefOp(nth(0, targs), fx), "l.eq"))) {
		return nil
	} else {
		eqa := xaAirOptLoopDefArgs(nth(0, targs), fx)
		b0 := xaAirOptLvByteOp(nth(0, eqa), "u8-vec", 11, lp, iv, fx)
		b1 := func() any { if (b0 == nil) { return xaAirOptLvByteOp(nth(0, eqa), "string", 14, lp, iv, fx) }; return nil }()
		b2 := func() any { if ((b0 == nil) && (b1 == nil)) { return xaAirOptLvByteOp(nth(1, eqa), "u8-vec", 11, lp, iv, fx) }; return nil }()
		b3 := func() any { if ((b0 == nil) && (b1 == nil) && (b2 == nil)) { return xaAirOptLvByteOp(nth(1, eqa), "string", 14, lp, iv, fx) }; return nil }()
		bt := func() any {
			if (!(b0 == nil)) {
				return b0
			} else if (!(b1 == nil)) {
				return b1
			} else if (!(b2 == nil)) {
				return b2
			} else {
				return b3
			}
		}()
		strP := ((!(b1 == nil)) || (!(b3 == nil)))
		tgt := func() any { if ((!(b0 == nil)) || (!(b1 == nil))) { return nth(1, eqa) }; return nth(0, eqa) }()
		inm := nth(1, nth(1, targs))
		jnm := nth(1, nth(2, targs))
		jargs := nth(2, nth(2, targs))
		ibid := alGet(blkidx, inm)
		jbid := alGet(blkidx, jnm)
		jblk := func() any { if numberp(jbid) { return alVecRef(blocks, jbid) }; return nil }()
		jps := func() any { if (jblk == nil) { return nil }; return xaAirBlkParams(jblk) }()
		hps := xaAirBlkParams(alVecRef(blocks, alVecRef(lp, 0)))
		if (!((!(bt == nil)) &&
			alTruthy(xaAirOptLoopInvI64P(tgt, lp, fx)) &&
			numberp(ibid) &&
			numberp(jbid) &&
			(jbid == alVecRef(lp, 3)) &&
			(xaListLen(jps) == 1) &&
			(alLen(xaAirBlkInsts(jblk)) == 0) &&
			(xaListLen(jargs) == 1) &&
			alTruthy(xaAirOptLicmVarP(alHead(jargs))))) {
			return nil
		} else {
			anm := nth(1, alHead(jargs))
			aidx := xaAirOptLoopParamIdx(hps, anm, 0)
			aty := func() any { if (aidx >= 0) { return nth(1, nth(aidx, hps)) }; return nil }()
			aval := alEqual(aty, "val")
			if ((aidx >= 0) &&
				(!(aidx == alVecRef(iv, 0))) &&
				(alEqual(aty, "i64") || (alTruthy(aval) && alTruthy(xaAirOptLoopFixParamP(anm, lp, fx)))) &&
				alEqual(nth(aidx, alVecRef(lp, 6)), []any{alSym("var"), nth(0, alHead(jps))}) &&
				alTruthy(xaAirOptLvOtherInvP(hps, 0, alVecRef(iv, 0), []any{aidx}, lp, fx)) &&
				alTruthy(xaAirOptLvBeqIncP(alVecRef(blocks, ibid), jnm, anm, aval, fx))) {
				return []any{
					alHead(bt),
					tgt,
					alTail(bt),
					func() any { if alTruthy(strP) { return 14 }; return 11 }(),
					func() any { if alTruthy(strP) { return 6 }; return 3 }(),
					aidx,
					aval,
				}
			} else {
				return nil
			}
		}
	}
}

// Emits the 16-wide `v16i8` byte-equal-count loop in front of `lp`: returns `(new-fn . vhdr-name)` or nil.
func xaAirOptLvEmitBeq(fn any, fx any, lp any, iv any, spec any) any {
	dk := xaAirOptLoopDisp(lp, fx, map[any]any{})
	am := alVecRef(dk, 2)
	pr := xaAirOptLvPreRange(lp, iv, fx, dk, 16)
	msrc := func() any { if (pr == nil) { return nil }; return xaAirOptLoopMat(alVecRef(spec, 0), lp, fx, am, alVecRef(pr, 4), 0) }()
	mtgt := func() any { if (msrc == nil) { return nil }; return xaAirOptLoopMat(alVecRef(spec, 1), lp, fx, am, alTail(msrc), 0) }()
	if (mtgt == nil) {
		return nil
	} else {
		tlow := func() any {
			if alTruthy(alVecRef(spec, 2)) {
				return xaAirOptLoopEmit(
					alTail(mtgt),
					"lv_tl",
					"i64",
					"l.and",
					[]any{alHead(mtgt), []any{alSym("imm-i"), 7}},
					fx,
				)
			} else {
				return alCons(nil, alTail(mtgt))
			}
		}()
		ctag := func() any {
			if alTruthy(alVecRef(spec, 2)) {
				return xaAirOptLoopEmit(
					alTail(tlow),
					"lv_tf",
					"b1",
					"l.eq",
					[]any{alHead(tlow), []any{alSym("imm-i"), 0}},
					fx,
				)
			} else {
				return alCons(nil, alTail(tlow))
			}
		}()
		tgu := func() any {
			if alTruthy(alVecRef(spec, 2)) {
				return xaAirOptLoopEmit(
					alTail(ctag),
					"lv_tu",
					"i64",
					"l.sar",
					[]any{alHead(mtgt), []any{alSym("imm-i"), 3}},
					fx,
				)
			} else {
				return mtgt
			}
		}()
		ct := xaAirOptLoopEmit(
			alTail(tgu),
			"lv_tb",
			"b1",
			"l.ult",
			[]any{alHead(tgu), []any{alSym("imm-i"), 256}},
			fx,
		)
		cl := xaAirOptLvChkLen(alHead(msrc), alVecRef(spec, 4), alVecRef(pr, 3), alTail(ct), fx)
		vt := xaAirOptLoopEmit(
			alTail(cl),
			"lv_vt",
			[]any{alSym("vec"), "i8", 16},
			"v.broadcast",
			[]any{[]any{alSym("imm-type"), []any{alSym("vec"), "i8", 16}}, alHead(tgu)},
			fx,
		)
		cs0 := alCons(alHead(ct), alCons(alHead(cl), alVecRef(pr, 0)))
		cs := func() any { if alTruthy(alVecRef(spec, 2)) { return alCons(alHead(ctag), cs0) }; return cs0 }()
		all := xaAirOptLoopAll(cs, alTail(vt), fx)
		vbNm := xaAirOptLoopFreshBlk(alVecRef(lp, 5), "_vb", 0, alVecRef(fx, 1), alVecRef(alTail(all), 1))
		vh := xaAirOptLvMkVhdr(
			lp,
			iv,
			fx,
			alVecRef(pr, 1),
			nil,
			vbNm,
			nil,
			alPut(alVecRef(alTail(all), 1), vbNm, true),
		)
		vbody := xaAirOptLvBeqBody(
			vbNm,
			nth(1, vh),
			nth(2, vh),
			nth(4, vh),
			alHead(msrc),
			alHead(vt),
			iv,
			spec,
			fx,
			nth(5, vh),
		)
		dps := xaAirOptLoopParamVars(alVecRef(dk, 1), nil)
		dterm := xaAirMkTerm(
			"br",
			[]any{
				alHead(all),
				[]any{alSym("blk-ref"), nth(1, vh), dps},
				[]any{alSym("blk-ref"), alVecRef(lp, 5), dps},
			},
			nil,
			nil,
		)
		dblk := xaAirOptLoopDispBlk(dk, alTail(all), dterm)
		return alCons(xaAirOptLoopAssemble(fn, fx, lp, map[any]any{}, []any{dblk, nth(0, vh), vbody}, alVecRef(dk, 0)), nth(1, vh))
	}
}

// Builds the 16-wide `v16i8` loop body block for byte-equal-count.
func xaAirOptLvBeqBody(vbNm any, vhNm any, hvars any, xv any, msrc any, vt any, iv any, spec any, fx any, taken any) any {
	ms0 := xaAirOptLoopMs(taken)
	u := func() any { if alTruthy(alVecRef(iv, 2)) { return xaAirOptLoopEmit(ms0, "lv_vu", "i64", "l.sar", []any{xv, []any{alSym("imm-i"), 3}}, fx) }; return alCons(xv, ms0) }()
	off := xaAirOptLoopEmit(
		alTail(u),
		"lv_vo",
		"i64",
		"l.add",
		[]any{alHead(u), []any{alSym("imm-i"), alVecRef(spec, 3)}},
		fx,
	)
	ld := xaAirOptLoopEmit(
		alTail(off),
		"lv_vl",
		[]any{alSym("vec"), "i8", 16},
		"v.load",
		[]any{[]any{alSym("imm-type"), []any{alSym("vec"), "i8", 16}}, msrc, alHead(off)},
		fx,
	)
	eq := xaAirOptLoopEmit(
		alTail(ld),
		"lv_ve",
		[]any{alSym("vec"), "i8", 16},
		"v.cmpeq",
		[]any{alHead(ld), vt},
		fx,
	)
	mk := xaAirOptLoopEmit(
		alTail(eq),
		"lv_vm",
		"i64",
		"v.movemask",
		[]any{[]any{alSym("imm-type"), []any{alSym("vec"), "i8", 16}}, alHead(eq)},
		fx,
	)
	pc := xaAirOptLoopEmit(alTail(mk), "lv_vp", "i64", "l.popcnt", []any{alHead(mk)}, fx)
	aidx := alVecRef(spec, 5)
	av := nth(aidx, hvars)
	an := func() any {
		if alTruthy(alVecRef(spec, 6)) {
			p8 := xaAirOptLoopEmit(
				alTail(pc),
				"lv_p8",
				"i64",
				"l.shl",
				[]any{alHead(pc), []any{alSym("imm-i"), 3}},
				fx,
			)
			ab := xaAirOptLoopEmit(alTail(p8), "lv_ab", "i64", "l.val.bits", []any{av}, fx)
			as := xaAirOptLoopEmit(alTail(ab), "lv_as", "i64", "l.add", []any{alHead(ab), alHead(p8)}, fx)
			return xaAirOptLoopEmit(alTail(as), "lv_af", "val", "l.fix.word", []any{alHead(as)}, fx)
		} else {
			return xaAirOptLoopEmit(alTail(pc), "lv_as", "i64", "l.add", []any{av, alHead(pc)}, fx)
		}
	}()
	in := xaAirOptLvStepIv(xv, iv, 16, alTail(an), fx)
	args1 := xaAirOptLvSetNth(hvars, alVecRef(iv, 0), alHead(in), 0, nil)
	args2 := xaAirOptLvSetNth(args1, aidx, alHead(an), 0, nil)
	return xaAirMkBlk(
		-1,
		vbNm,
		nil,
		xaAirListToVec(reverse(alVecRef(alTail(in), 0))),
		xaAirOptLoopJump([]any{alSym("blk-ref"), vhNm, args2}),
		nil,
	)
}

// Maps scalar `i64` reduction op to its SIMD vector op, or nil.
func xaAirOptLvRedVop(op any) any {
	if alEqual(op, "l.add") {
		return "v.add"
	} else if alEqual(op, "l.xor") {
		return "v.xor"
	} else if alEqual(op, "l.and") {
		return "v.and"
	} else if alEqual(op, "l.or") {
		return "v.or"
	} else {
		return nil
	}
}

// Matches `acc OP elem` (or `elem OP acc`) for a direct reduction where `elem` is either `ld` (`i64`) or
// `(l.shl ld 3)` (tagged `val`): returns `(rop src acc-idx acc-val)` or nil.
func xaAirOptLvMatchRedDirect(lp any, iv any, fx any) any {
	blocks := alVecRef(fx, 0)
	bids := alVecRef(lp, 2)
	tbid := alGet(alVecRef(fx, 1), nth(1, alVecRef(iv, 6)))
	tblk := func() any { if numberp(tbid) { return alVecRef(blocks, tbid) }; return nil }()
	hps := xaAirBlkParams(alVecRef(blocks, alVecRef(lp, 0)))
	if (!((xaListLen(bids) == 2) &&
		numberp(tbid) &&
		(tbid == alVecRef(lp, 3)) &&
		alTruthy(xaAirOptLvPureBlkP(tblk)) &&
		alEqual(xaAirOptLvMemCounts(xaAirBlkInsts(tblk), 0, alLen(xaAirBlkInsts(tblk)), 0, 0), alCons(1, 0)))) {
		return nil
	} else {
		return xaAirOptLvFindRedParam(hps, 0, lp, iv, fx, nil)
	}
}

// Finds the unique non-IV varying header parameter that reduces an `i64-vec` load via `add`/`xor`/`and`/`or`.
func xaAirOptLvFindRedParam(hps any, k int64, lp any, iv any, fx any, chk61Src any) any {
	if (hps == nil) {
		return nil
	} else {
		p := alHead(hps)
		pn := nth(0, p)
		pty := nth(1, p)
		la := nth(k, alVecRef(lp, 6))
		if ((k == alVecRef(iv, 0)) || alEqual(la, []any{alSym("var"), pn})) {
			return xaAirOptLvFindRedParam(alTail(hps), alWrap((k + 1)), lp, iv, fx, chk61Src)
		} else {
			aval := alEqual(pty, "val")
			w := func() any {
				if (alTruthy(aval) && alEqual(xaAirOptLoopDefOp(la, fx), "l.fix.word")) {
					return alHead(xaAirOptLoopDefArgs(la, fx))
				} else if alEqual(pty, "i64") {
					return la
				} else {
					return nil
				}
			}()
			rop := func() any { if (w == nil) { return nil }; return xaAirOptLoopDefOp(w, fx) }()
			wa := func() any { if (rop == nil) { return nil }; return xaAirOptLoopDefArgs(w, fx) }()
			hps0 := xaAirBlkParams(alVecRef(alVecRef(fx, 0), alVecRef(lp, 0)))
			if (!((!(xaAirOptLvRedVop(rop) == nil)) &&
				(xaListLen(wa) == 2) &&
				((!alTruthy(aval)) || alTruthy(xaAirOptLoopFixParamP(pn, lp, fx))) &&
				alTruthy(xaAirOptLvOtherInvP(hps0, 0, alVecRef(iv, 0), []any{k}, lp, fx)))) {
				return nil
			} else {
				a0 := nth(0, wa)
				a1 := nth(1, wa)
				o0 := xaAirOptLoopXP(a0, pn, aval, fx)
				o1 := xaAirOptLoopXP(a1, pn, aval, fx)
				eop := func() any {
					if alTruthy(o0) {
						return a1
					} else if alTruthy(o1) {
						return a0
					} else {
						return nil
					}
				}()
				if (eop == nil) {
					return nil
				} else if (!(chk61Src == nil)) {
					if (alTruthy(aval) && alEqual(eop, nth(1, chk61Src))) {
						return []any{nth(0, chk61Src), rop, k, aval, true}
					} else {
						return nil
					}
				} else {
					el := func() any {
						if alTruthy(aval) {
							if (alEqual(xaAirOptLoopDefOp(eop, fx), "l.shl") &&
								alEqual(nth(1, xaAirOptLoopDefArgs(eop, fx)), []any{alSym("imm-i"), 3})) {
								return nth(0, xaAirOptLoopDefArgs(eop, fx))
							} else {
								return nil
							}
						} else {
							return eop
						}
					}()
					src := func() any { if (el == nil) { return nil }; return xaAirOptLvLoadxOp(el, "i64", 8, 11, "i64-vec", lp, iv, fx) }()
					if (src == nil) {
						return nil
					} else {
						return []any{src, rop, k, aval, nil}
					}
				}
			}
		}
	}
}

// True when `cond-op` is `(l.eq (l.and rvar 7) 0)` (fixnum low-tag check).
func xaAirOptLvFixTagCondP(condOp any, rvar any, fx any) any {
	if (!(alEqual(xaAirOptLoopDefOp(condOp, fx), "l.eq"))) {
		return nil
	} else {
		ea := xaAirOptLoopDefArgs(condOp, fx)
		m := func() any {
			if alEqual(nth(1, ea), []any{alSym("imm-i"), 0}) {
				return nth(0, ea)
			} else if alEqual(nth(0, ea), []any{alSym("imm-i"), 0}) {
				return nth(1, ea)
			} else {
				return nil
			}
		}()
		ma := func() any { if ((!(m == nil)) && alEqual(xaAirOptLoopDefOp(m, fx), "l.and")) { return xaAirOptLoopDefArgs(m, fx) }; return nil }()
		return ((!(ma == nil)) &&
			((alEqual(nth(0, ma), rvar) && alEqual(nth(1, ma), []any{alSym("imm-i"), 7})) ||
				(alEqual(nth(1, ma), rvar) && alEqual(nth(0, ma), []any{alSym("imm-i"), 7}))))
	}
}

// Parses the 61-bit fixnum range branch `targs` of an `i64-vec-ref` load block: either the `l.mul.ovf ld 8` form
// (`(br ov cold ok)`) or the `l.eq (l.sar (l.shl ld 3) 3) ld` form (`(br ok ok cold)`). Returns `(src sh-op okb slb)`
// or nil.
func xaAirOptLvChk61Branch(targs any, lp any, iv any, fx any) any {
	blkidx := alVecRef(fx, 1)
	c := nth(0, targs)
	cop := xaAirOptLoopDefOp(c, fx)
	if alEqual(cop, "l.mul.ovf") {
		cins := xaAirOptLoopDef(nth(1, c), fx)
		ca := func() any { if (cins == nil) { return nil }; return xaAirInstArgs(cins) }()
		ds := func() any { if (cins == nil) { return nil }; return xaAirInstDsts(cins) }()
		ldOp := func() any {
			if ((xaListLen(ca) == 2) &&
				(xaListLen(ds) == 2) &&
				alEqual(nth(0, nth(1, ds)), nth(1, c)) &&
				alEqual(xaAirOptLoopImm(nth(1, ca)), 8)) {
				return nth(0, ca)
			} else {
				return nil
			}
		}()
		src := func() any { if (ldOp == nil) { return nil }; return xaAirOptLvLoadxOp(ldOp, "i64", 8, 11, "i64-vec", lp, iv, fx) }()
		if (src == nil) {
			return nil
		} else {
			return []any{
				src,
				[]any{alSym("var"), nth(0, nth(0, ds))},
				alGet(blkidx, nth(1, nth(2, targs))),
				alGet(blkidx, nth(1, nth(1, targs))),
			}
		}
	} else if alEqual(cop, "l.eq") {
		eqa := xaAirOptLoopDefArgs(c, fx)
		sarOp := nth(0, eqa)
		ldOp := nth(1, eqa)
		shOp := func() any {
			if (alEqual(xaAirOptLoopDefOp(sarOp, fx), "l.sar") &&
				alEqual(nth(1, xaAirOptLoopDefArgs(sarOp, fx)), []any{alSym("imm-i"), 3})) {
				return nth(0, xaAirOptLoopDefArgs(sarOp, fx))
			} else {
				return nil
			}
		}()
		src := func() any {
			if ((!(shOp == nil)) &&
				alEqual(xaAirOptLoopDefOp(shOp, fx), "l.shl") &&
				alEqual(nth(1, xaAirOptLoopDefArgs(shOp, fx)), []any{alSym("imm-i"), 3}) &&
				alEqual(nth(0, xaAirOptLoopDefArgs(shOp, fx)), ldOp)) {
				return xaAirOptLvLoadxOp(ldOp, "i64", 8, 11, "i64-vec", lp, iv, fx)
			} else {
				return nil
			}
		}()
		if (src == nil) {
			return nil
		} else {
			return []any{src, shOp, alGet(blkidx, nth(1, nth(1, targs))), alGet(blkidx, nth(1, nth(2, targs)))}
		}
	} else {
		return nil
	}
}

// Recognizes a user-level `i64-vec-ref` reduction with the 61-bit fixnum check (`lb_3`/`lb_0`/`lb_1`/`lb_4`/`lb_5`):
// returns `#(src rop acc-idx t t)` or nil.
func xaAirOptLvMatchRedChk61(lp any, iv any, fx any) any {
	blocks := alVecRef(fx, 0)
	blkidx := alVecRef(fx, 1)
	tbid := alGet(blkidx, nth(1, alVecRef(iv, 6)))
	tblk := func() any { if numberp(tbid) { return alVecRef(blocks, tbid) }; return nil }()
	tterm := func() any { if (tblk == nil) { return nil }; return xaAirBlkTerm(tblk) }()
	targs := func() any { if (tterm == nil) { return nil }; return xaAirTermArgs(tterm) }()
	br61 := func() any {
		if ((xaListLen(alVecRef(lp, 2)) == 6) &&
			(!(tblk == nil)) &&
			alTruthy(xaAirOptLvNoncoldPureP(alVecRef(lp, 2), blocks)) &&
			alEqual(xaAirOptLvMemCounts(xaAirBlkInsts(tblk), 0, alLen(xaAirBlkInsts(tblk)), 0, 0), alCons(1, 0)) &&
			(!(tterm == nil)) &&
			alEqual(xaAirOptLicmOpstr(xaAirTermOp(tterm)), "br")) {
			return xaAirOptLvChk61Branch(targs, lp, iv, fx)
		} else {
			return nil
		}
	}()
	if (br61 == nil) {
		return nil
	} else {
		src := nth(0, br61)
		shOp := nth(1, br61)
		okb := nth(2, br61)
		slb := nth(3, br61)
		lbid := alVecRef(lp, 3)
		lblk := alVecRef(blocks, lbid)
		if (!((!(src == nil)) &&
			numberp(okb) &&
			numberp(slb) &&
			alTruthy(xaAirOptLicmTagP(xaAirBlkAttrs(alVecRef(blocks, slb)), "cold")))) {
			return nil
		} else {
			okt := xaAirBlkTerm(alVecRef(blocks, okb))
			okRef := func() any {
				if ((!(okt == nil)) &&
					alEqual(xaAirOptLicmOpstr(xaAirTermOp(okt)), "jump") &&
					(xaListLen(xaAirTermArgs(okt)) == 1)) {
					return alHead(xaAirTermArgs(okt))
				} else {
					return nil
				}
			}()
			okArg := func() any { if ((!(okRef == nil)) && (xaListLen(nth(2, okRef)) == 1)) { return alHead(nth(2, okRef)) }; return nil }()
			okBoxP := ((!(okArg == nil)) &&
				alEqual(xaAirOptLoopDefOp(okArg, fx), "l.fix.word") &&
				alEqual(xaAirOptLoopDefArgs(okArg, fx), []any{shOp}))
			jbid := func() any { if alTruthy(okBoxP) { return alGet(blkidx, nth(1, okRef)) }; return nil }()
			jblk := func() any { if numberp(jbid) { return alVecRef(blocks, jbid) }; return nil }()
			jps := func() any { if (jblk == nil) { return nil }; return xaAirBlkParams(jblk) }()
			jterm := func() any { if (jblk == nil) { return nil }; return xaAirBlkTerm(jblk) }()
			jargs := func() any { if (jterm == nil) { return nil }; return xaAirTermArgs(jterm) }()
			if (!((!(jblk == nil)) &&
				(xaListLen(jps) == 1) &&
				(!(jterm == nil)) &&
				alEqual(xaAirOptLicmOpstr(xaAirTermOp(jterm)), "br") &&
				alEqual(nth(1, nth(1, jargs)), xaAirBlkName(lblk)) &&
				alTruthy(xaAirOptLvTrapBlkP(alGet(blkidx, nth(1, nth(2, jargs))), blocks)))) {
				return nil
			} else {
				rvar := xaAirOptLvFindValBits(xaAirBlkInsts(jblk), 0, alLen(xaAirBlkInsts(jblk)), nth(0, alHead(jps)))
				if ((rvar == nil) || (!(alTruthy(xaAirOptLvFixTagCondP(nth(0, jargs), rvar, fx))))) {
					return nil
				} else {
					return xaAirOptLvFindRedParam(
						xaAirBlkParams(alVecRef(blocks, alVecRef(lp, 0))),
						0,
						lp,
						iv,
						fx,
						[]any{src, rvar},
					)
				}
			}
		}
	}
}

// True when block id `bid` is a cold trap block (single `trap` terminator, no instructions).
func xaAirOptLvTrapBlkP(bid any, blocks any) any {
	if (!numberp(bid)) {
		return nil
	} else {
		blk := alVecRef(blocks, bid)
		term := xaAirBlkTerm(blk)
		return ((alLen(xaAirBlkInsts(blk)) == 0) &&
			(!(term == nil)) &&
			alEqual(xaAirOptLicmOpstr(xaAirTermOp(term)), "trap"))
	}
}

// Finds `(l.val.bits vn)` in `insts[i..n)` and returns its `(var dst)` operand, or nil.
func xaAirOptLvFindValBits(insts any, i int64, n int64, vn any) any {
	if (i >= n) {
		return nil
	} else {
		ins := alVecRef(insts, i)
		if (alEqual(xaAirOptLicmOpstr(xaAirInstOp(ins)), "l.val.bits") &&
			alEqual(alHead(xaAirInstArgs(ins)), []any{alSym("var"), vn})) {
			return []any{alSym("var"), nth(0, alHead(xaAirInstDsts(ins)))}
		} else {
			return xaAirOptLvFindValBits(insts, alWrap((i + 1)), n, vn)
		}
	}
}

// Emits the 2-wide `v2i64` integer reduction loop in front of `lp`: returns `(new-fn . vhdr-name)` or nil.
func xaAirOptLvEmitI64Red(fn any, fx any, lp any, iv any, spec any) any {
	dk := xaAirOptLoopDisp(lp, fx, map[any]any{})
	am := alVecRef(dk, 2)
	pr := xaAirOptLvPreRange(lp, iv, fx, dk, 2)
	msrc := func() any { if (pr == nil) { return nil }; return xaAirOptLoopMat(alVecRef(spec, 0), lp, fx, am, alVecRef(pr, 4), 0) }()
	if (msrc == nil) {
		return nil
	} else {
		cl := xaAirOptLvChkLen(alHead(msrc), 3, alVecRef(pr, 3), alTail(msrc), fx)
		rop := alVecRef(spec, 1)
		chk61 := alVecRef(spec, 4)
		idv := func() any { if alEqual(rop, "l.and") { return -1 }; return 0 }()
		vid := xaAirOptLoopEmit(
			alTail(cl),
			"lv_vi",
			[]any{alSym("vec"), "i64", 2},
			"v.broadcast",
			[]any{[]any{alSym("imm-type"), []any{alSym("vec"), "i64", 2}}, []any{alSym("imm-i"), idv}},
			fx,
		)
		vb := func() any {
			if alTruthy(chk61) {
				return xaAirOptLoopEmit(
					alTail(vid),
					"lv_vb",
					[]any{alSym("vec"), "i64", 2},
					"v.broadcast",
					[]any{
						[]any{alSym("imm-type"), []any{alSym("vec"), "i64", 2}},
						[]any{alSym("imm-i"), 1152921504606846976},
					},
					fx,
				)
			} else {
				return alCons(nil, alTail(vid))
			}
		}()
		vz := func() any {
			if alTruthy(chk61) {
				return xaAirOptLoopEmit(
					alTail(vb),
					"lv_vz",
					[]any{alSym("vec"), "i64", 2},
					"v.broadcast",
					[]any{[]any{alSym("imm-type"), []any{alSym("vec"), "i64", 2}}, []any{alSym("imm-i"), 0}},
					fx,
				)
			} else {
				return alCons(nil, alTail(vb))
			}
		}()
		all := xaAirOptLoopAll(alCons(alHead(cl), alVecRef(pr, 0)), alTail(vz), fx)
		tk0 := alVecRef(alTail(all), 1)
		vbNm := xaAirOptLoopFreshBlk(alVecRef(lp, 5), "_vb", 0, alVecRef(fx, 1), tk0)
		veNm := xaAirOptLoopFreshBlk(alVecRef(lp, 5), "_ve", 0, alVecRef(fx, 1), alPut(tk0, vbNm, true))
		vaNm := xaAirOptLicmFresh("lv_va", "_", 0, alVecRef(fx, 2), alPut(alPut(tk0, vbNm, true), veNm, true))
		voNm := func() any {
			if alTruthy(chk61) {
				return xaAirOptLicmFresh(
					"lv_vo",
					"_",
					0,
					alVecRef(fx, 2),
					alPut(alPut(alPut(tk0, vbNm, true), veNm, true), vaNm, true),
				)
			} else {
				return nil
			}
		}()
		eps := func() any { if alTruthy(chk61) { return []any{[]any{vaNm, []any{alSym("vec"), "i64", 2}}, []any{voNm, []any{alSym("vec"), "i64", 2}}} }; return []any{[]any{vaNm, []any{alSym("vec"), "i64", 2}}} }()
		tk1 := func() any { if alTruthy(chk61) { return alPut(alPut(alPut(alPut(tk0, vbNm, true), veNm, true), vaNm, true), voNm, true) }; return alPut(alPut(alPut(tk0, vbNm, true), veNm, true), vaNm, true) }()
		vh := xaAirOptLvMkVhdr(lp, iv, fx, alVecRef(pr, 1), eps, vbNm, veNm, tk1)
		vbody := xaAirOptLvI64RedBody(
			vbNm,
			nth(1, vh),
			nth(2, vh),
			nth(3, vh),
			nth(4, vh),
			alHead(msrc),
			alHead(vb),
			iv,
			spec,
			fx,
			nth(5, vh),
		)
		dps := xaAirOptLoopParamVars(alVecRef(dk, 1), nil)
		vexit := xaAirOptLvI64RedExit(veNm, lp, nth(2, vh), nth(3, vh), dps, iv, spec, fx, alTail(vbody))
		initE := func() any { if alTruthy(chk61) { return []any{alHead(vid), alHead(vz)} }; return []any{alHead(vid)} }()
		dterm := xaAirMkTerm(
			"br",
			[]any{
				alHead(all),
				[]any{alSym("blk-ref"), nth(1, vh), append(dps, initE)},
				[]any{alSym("blk-ref"), alVecRef(lp, 5), dps},
			},
			nil,
			nil,
		)
		dblk := xaAirOptLoopDispBlk(dk, alTail(all), dterm)
		return alCons(xaAirOptLoopAssemble(
			fn,
			fx,
			lp,
			map[any]any{},
			[]any{dblk, nth(0, vh), alHead(vbody), vexit},
			alVecRef(dk, 0),
		), nth(1, vh))
	}
}

// Builds the 2-wide `v2i64` loop body block for `i64-vec` reduction: returns `(blk . taken)`.
func xaAirOptLvI64RedBody(vbNm any, vhNm any, hvars any, evars any, xv any, msrc any, vbias any, iv any, spec any, fx any, taken any) any {
	ms0 := xaAirOptLoopMs(taken)
	boff := func() any {
		if alTruthy(alVecRef(iv, 2)) {
			return xaAirOptLoopEmit(ms0, "lv_of", "i64", "l.add", []any{xv, []any{alSym("imm-i"), 11}}, fx)
		} else {
			sh := xaAirOptLoopEmit(ms0, "lv_sh", "i64", "l.shl", []any{xv, []any{alSym("imm-i"), 3}}, fx)
			return xaAirOptLoopEmit(
				alTail(sh),
				"lv_of",
				"i64",
				"l.add",
				[]any{alHead(sh), []any{alSym("imm-i"), 11}},
				fx,
			)
		}
	}()
	ld := xaAirOptLoopEmit(
		alTail(boff),
		"lv_ld",
		[]any{alSym("vec"), "i64", 2},
		"v.load",
		[]any{[]any{alSym("imm-type"), []any{alSym("vec"), "i64", 2}}, msrc, alHead(boff)},
		fx,
	)
	vop := xaAirOptLvRedVop(alVecRef(spec, 1))
	va2 := xaAirOptLoopEmit(
		alTail(ld),
		"lv_va",
		[]any{alSym("vec"), "i64", 2},
		vop,
		[]any{nth(0, evars), alHead(ld)},
		fx,
	)
	vo2 := func() any {
		if alTruthy(alVecRef(spec, 4)) {
			bt := xaAirOptLoopEmit(
				alTail(va2),
				"lv_bt",
				[]any{alSym("vec"), "i64", 2},
				"v.add",
				[]any{alHead(ld), vbias},
				fx,
			)
			return xaAirOptLoopEmit(
				alTail(bt),
				"lv_vo",
				[]any{alSym("vec"), "i64", 2},
				"v.or",
				[]any{nth(1, evars), alHead(bt)},
				fx,
			)
		} else {
			return alCons(nil, alTail(va2))
		}
	}()
	in := xaAirOptLvStepIv(xv, iv, 2, alTail(vo2), fx)
	args1 := xaAirOptLvSetNth(hvars, alVecRef(iv, 0), alHead(in), 0, nil)
	eargs := func() any { if alTruthy(alVecRef(spec, 4)) { return []any{alHead(va2), alHead(vo2)} }; return []any{alHead(va2)} }()
	blk := xaAirMkBlk(
		-1,
		vbNm,
		nil,
		xaAirListToVec(reverse(alVecRef(alTail(in), 0))),
		xaAirOptLoopJump([]any{alSym("blk-ref"), vhNm, append(args1, eargs)}),
		nil,
	)
	return alCons(blk, alVecRef(alTail(in), 1))
}

// Builds the `v2i64` horizontal reduction + optional 61-bit trap-check exit block jumping to scalar `H`.
func xaAirOptLvI64RedExit(veNm any, lp any, hvars any, evars any, dps any, iv any, spec any, fx any, taken any) any {
	hps := xaAirBlkParams(alVecRef(alVecRef(fx, 0), alVecRef(lp, 0)))
	r := xaAirOptLoopNameVals(hps, fx, map[any]any{}, taken)
	eps0 := xaAirOptLoopRenParams(hps, alHead(r), nil)
	hvs := xaAirOptLoopParamVars(eps0, nil)
	vaN := xaAirOptLicmFresh("lv_ea", "_", 0, alVecRef(fx, 2), alTail(r))
	tk1 := alPut(alTail(r), vaN, true)
	voN := func() any { if alTruthy(alVecRef(spec, 4)) { return xaAirOptLicmFresh("lv_eo", "_", 0, alVecRef(fx, 2), tk1) }; return nil }()
	tk2 := func() any { if alTruthy(alVecRef(spec, 4)) { return alPut(tk1, voN, true) }; return tk1 }()
	epx := func() any { if alTruthy(alVecRef(spec, 4)) { return []any{[]any{vaN, []any{alSym("vec"), "i64", 2}}, []any{voN, []any{alSym("vec"), "i64", 2}}} }; return []any{[]any{vaN, []any{alSym("vec"), "i64", 2}}} }()
	ms0 := xaAirOptLoopMs(tk2)
	rop := alVecRef(spec, 1)
	e0 := xaAirOptLoopEmit(
		ms0,
		"lv_e0",
		"i64",
		"v.extract",
		[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), vaN}, []any{alSym("imm-i"), 0}},
		fx,
	)
	e1 := xaAirOptLoopEmit(
		alTail(e0),
		"lv_e1",
		"i64",
		"v.extract",
		[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), vaN}, []any{alSym("imm-i"), 1}},
		fx,
	)
	rd := xaAirOptLoopEmit(alTail(e1), "lv_rd", "i64", rop, []any{alHead(e0), alHead(e1)}, fx)
	aidx := alVecRef(spec, 2)
	av := nth(aidx, hvs)
	comb := func() any {
		if alTruthy(alVecRef(spec, 3)) {
			r8 := xaAirOptLoopEmit(
				alTail(rd),
				"lv_r8",
				"i64",
				"l.shl",
				[]any{alHead(rd), []any{alSym("imm-i"), 3}},
				fx,
			)
			ab := xaAirOptLoopEmit(alTail(r8), "lv_ab", "i64", "l.val.bits", []any{av}, fx)
			ac := xaAirOptLoopEmit(alTail(ab), "lv_ac", "i64", rop, []any{alHead(ab), alHead(r8)}, fx)
			return xaAirOptLoopEmit(alTail(ac), "lv_af", "val", "l.fix.word", []any{alHead(ac)}, fx)
		} else {
			return xaAirOptLoopEmit(alTail(rd), "lv_ac", "i64", rop, []any{av, alHead(rd)}, fx)
		}
	}()
	remArgs := xaAirOptLvSetNth(hvs, aidx, alHead(comb), 0, nil)
	if (!(alTruthy(alVecRef(spec, 4)))) {
		return xaAirMkBlk(
			-1,
			veNm,
			append(eps0, epx),
			xaAirListToVec(reverse(alVecRef(alTail(comb), 0))),
			xaAirOptLoopJump([]any{alSym("blk-ref"), alVecRef(lp, 5), remArgs}),
			nil,
		)
	} else {
		o0 := xaAirOptLoopEmit(
			alTail(comb),
			"lv_o0",
			"i64",
			"v.extract",
			[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), voN}, []any{alSym("imm-i"), 0}},
			fx,
		)
		o1 := xaAirOptLoopEmit(
			alTail(o0),
			"lv_o1",
			"i64",
			"v.extract",
			[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("var"), voN}, []any{alSym("imm-i"), 1}},
			fx,
		)
		oo := xaAirOptLoopEmit(alTail(o1), "lv_oo", "i64", "l.or", []any{alHead(o0), alHead(o1)}, fx)
		om := xaAirOptLoopEmit(
			alTail(oo),
			"lv_om",
			"i64",
			"l.and",
			[]any{alHead(oo), []any{alSym("imm-i"), -2305843009213693952}},
			fx,
		)
		ok := xaAirOptLoopEmit(
			alTail(om),
			"lv_ok",
			"b1",
			"l.eq",
			[]any{alHead(om), []any{alSym("imm-i"), 0}},
			fx,
		)
		return xaAirMkBlk(
			-1,
			veNm,
			append(eps0, epx),
			xaAirListToVec(reverse(alVecRef(alTail(ok), 0))),
			xaAirMkTerm(
				"br",
				[]any{
					alHead(ok),
					[]any{alSym("blk-ref"), alVecRef(lp, 5), remArgs},
					[]any{alSym("blk-ref"), alVecRef(lp, 5), dps},
				},
				nil,
				nil,
			),
			nil,
		)
	}
}

// Maps scalar elementwise op to SIMD op for element type `ety`, or nil.
func xaAirOptLvMapVop(op any, ety any) any {
	if alEqual(ety, "f64") {
		if alEqual(op, "l.fadd") {
			return "v.add"
		} else if alEqual(op, "l.fsub") {
			return "v.sub"
		} else if alEqual(op, "l.fmul") {
			return "v.mul"
		} else {
			return nil
		}
	} else if alEqual(ety, "i64") {
		if alEqual(op, "l.add") {
			return "v.add"
		} else if alEqual(op, "l.sub") {
			return "v.sub"
		} else if alEqual(op, "l.xor") {
			return "v.xor"
		} else if alEqual(op, "l.and") {
			return "v.and"
		} else if alEqual(op, "l.or") {
			return "v.or"
		} else {
			return nil
		}
	} else if alEqual(ety, "i8") {
		if alEqual(op, "l.xor") {
			return "v.xor"
		} else if alEqual(op, "l.and") {
			return "v.and"
		} else if alEqual(op, "l.or") {
			return "v.or"
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Matches one leaf of an elementwise map expression: `('vec base-op)` for a contiguous load or `('sc inv-op)` for a
// loop-invariant scalar of type `ety`, else nil. For `i8`, requires leaf tagging to match `tag-p`.
func xaAirOptLvMapLeaf(a any, ety any, kind any, sc int64, tagP any, lp any, iv any, fx any) any {
	if alEqual(ety, "i8") {
		bo := xaAirOptLvByteOp(a, kind, 11, lp, iv, fx)
		if ((!(bo == nil)) && alEqual(alTail(bo), tagP)) {
			return []any{alSym("vec"), alHead(bo)}
		} else {
			return nil
		}
	} else {
		b := xaAirOptLvLoadxOp(a, ety, sc, 11, kind, lp, iv, fx)
		if (!(b == nil)) {
			return []any{alSym("vec"), b}
		} else if (((!alTruthy(xaAirOptLicmVarP(a))) ||
				alEqual(xaAirOptLicmTypeOf(nth(1, a), alVecRef(fx, 2)), ety)) &&
			alTruthy(xaAirOptLoopInvP(a, lp, fx))) {
			return []any{alSym("sc"), a}
		} else {
			return nil
		}
	}
}

// Matches an elementwise map expression tree (depth <= 2, e.g. `a[i] op b[i]` or `alpha * a[i] + b[i]`): returns
// `('bin vop lhs rhs)` or `('axpy a-vec b-vec alpha-sc mul-swap add-swap)`, or nil.
func xaAirOptLvMapExpr(val any, ety any, kind any, sc int64, lp any, iv any, fx any) any {
	trP := (alEqual(ety, "i8") && alEqual(xaAirOptLoopDefOp(val, fx), "l.trunc"))
	ta := func() any { if alTruthy(trP) { return nth(1, xaAirOptLoopDefArgs(val, fx)) }; return val }()
	tagP := alAnd(
		trP,
		func() any {
			return (alEqual(xaAirOptLoopDefOp(ta, fx), "l.sar") &&
				alEqual(nth(1, xaAirOptLoopDefArgs(ta, fx)), []any{alSym("imm-i"), 3}))
		},
	)
	v0 := func() any { if alTruthy(tagP) { return nth(0, xaAirOptLoopDefArgs(ta, fx)) }; return ta }()
	op := xaAirOptLoopDefOp(v0, fx)
	vop := xaAirOptLvMapVop(op, ety)
	args := xaAirOptLoopDefArgs(v0, fx)
	if ((vop == nil) || (!(xaListLen(args) == 2))) {
		return nil
	} else {
		l0 := xaAirOptLvMapLeaf(nth(0, args), ety, kind, sc, tagP, lp, iv, fx)
		l1 := xaAirOptLvMapLeaf(nth(1, args), ety, kind, sc, tagP, lp, iv, fx)
		if ((!(l0 == nil)) &&
			(!(l1 == nil)) &&
			(alEq(alHead(l0), alSym("vec")) || alEq(alHead(l1), alSym("vec")))) {
			return []any{alSym("bin"), vop, l0, l1}
		} else if (alEqual(ety, "f64") &&
			alEqual(op, "l.fadd") &&
			(!(l1 == nil)) &&
			alEq(alHead(l1), alSym("vec"))) {
			return xaAirOptLvMatchAxpy(nth(0, args), nth(1, l1), nil, lp, iv, fx)
		} else if (alEqual(ety, "f64") &&
			alEqual(op, "l.fadd") &&
			(!(l0 == nil)) &&
			alEq(alHead(l0), alSym("vec"))) {
			return xaAirOptLvMatchAxpy(nth(1, args), nth(1, l0), true, lp, iv, fx)
		} else {
			return nil
		}
	}
}

// Matches `fmul(alpha, a[i])` or `fmul(a[i], alpha)` inside `fadd(..., b[i])`, preserving scalar operand order for
// IEEE-754 NaN payload parity: returns `('axpy a b alpha mul-swap add-swap)` or nil.
func xaAirOptLvMatchAxpy(mulOp any, bVec any, addSwap any, lp any, iv any, fx any) any {
	if (!(alEqual(xaAirOptLoopDefOp(mulOp, fx), "l.fmul"))) {
		return nil
	} else {
		ma := xaAirOptLoopDefArgs(mulOp, fx)
		m0 := xaAirOptLvMapLeaf(nth(0, ma), "f64", "f64-vec", 8, nil, lp, iv, fx)
		m1 := xaAirOptLvMapLeaf(nth(1, ma), "f64", "f64-vec", 8, nil, lp, iv, fx)
		if ((!(m0 == nil)) &&
			(!(m1 == nil)) &&
			alEq(alHead(m0), alSym("vec")) &&
			alEq(alHead(m1), alSym("sc"))) {
			return []any{alSym("axpy"), nth(1, m0), bVec, nth(1, m1), nil, addSwap}
		} else if ((!(m0 == nil)) &&
			(!(m1 == nil)) &&
			alEq(alHead(m1), alSym("vec")) &&
			alEq(alHead(m0), alSym("sc"))) {
			return []any{alSym("axpy"), nth(1, m1), bVec, nth(1, m0), true, addSwap}
		} else {
			return nil
		}
	}
}

// Finds the unique `l.storex` instruction inside blocks `bids`: returns `(blk-id . inst)` or nil if != 1 storex.
func xaAirOptLvFindStorex(bids any, blocks any, found any) any {
	if (bids == nil) {
		return found
	} else {
		blk := alVecRef(blocks, alHead(bids))
		r := xaAirOptLvFindStorexInsts(xaAirBlkInsts(blk), 0, alLen(xaAirBlkInsts(blk)), alHead(bids), found)
		if alEq(r, alSym("many")) {
			return nil
		} else {
			return xaAirOptLvFindStorex(alTail(bids), blocks, r)
		}
	}
}

// Scans insts[i..n) for `l.storex`, returning 'many if more than one is found.
func xaAirOptLvFindStorexInsts(insts any, i int64, n int64, bid any, found any) any {
	if (i >= n) {
		return found
	} else {
		ins := alVecRef(insts, i)
		if alEqual(xaAirOptLicmOpstr(xaAirInstOp(ins)), "l.storex") {
			if (found == nil) {
				return xaAirOptLvFindStorexInsts(insts, alWrap((i + 1)), n, bid, alCons(bid, ins))
			} else {
				return alSym("many")
			}
		} else {
			return xaAirOptLvFindStorexInsts(insts, alWrap((i + 1)), n, bid, found)
		}
	}
}

// Recognizes an elementwise map loop (`f64-vec`, `u8-vec`, or direct `i64-vec`, either 1-block pure store or
// `pwf`-guarded FBIP loop): returns `#(ety kind sc lanes dst-op dst-idx pwf-idx expr)` or nil.
func xaAirOptLvMatchMap(lp any, iv any, fx any) any {
	blocks := alVecRef(fx, 0)
	bids := alVecRef(lp, 2)
	st := xaAirOptLvFindStorex(bids, blocks, nil)
	if (st == nil) {
		return nil
	} else {
		sins := alTail(st)
		sargs := xaAirInstArgs(sins)
		ety := func() any {
			if ((xaListLen(sargs) == 6) &&
				pairp(nth(0, sargs)) &&
				alEq(alHead(nth(0, sargs)), alSym("imm-type"))) {
				return alStr(nth(1, nth(0, sargs)))
			} else {
				return nil
			}
		}()
		sc := func() any {
			if alEqual(ety, "f64") {
				return 8
			} else if alEqual(ety, "i64") {
				return 8
			} else if alEqual(ety, "i8") {
				return 1
			} else {
				return 0
			}
		}()
		kind := func() any {
			if alEqual(ety, "f64") {
				return "f64-vec"
			} else if alEqual(ety, "i64") {
				return "i64-vec"
			} else if alEqual(ety, "i8") {
				return "u8-vec"
			} else {
				return nil
			}
		}()
		lanes := func() any { if alEqual(ety, "i8") { return 16 }; return 2 }()
		dstop := func() any { if (sc > 0) { return nth(1, sargs) }; return nil }()
		hps := xaAirBlkParams(alVecRef(blocks, alVecRef(lp, 0)))
		if (!((sc > 0) &&
			alEqual(xaAirOptLoopImm(nth(4, sargs)), 11) &&
			alTruthy(xaAirOptLvIdxOkP(nth(2, sargs), xaAirOptLoopImm(nth(3, sargs)), sc, iv, fx)) &&
			alTruthy(xaAirOptLicmVarP(dstop)) &&
			alTruthy(xaAirOptLoopKindP(xaAirOptLicmFactsOf(nth(1, dstop), alVecRef(fx, 2)), kind)))) {
			return nil
		} else {
			didx := xaAirOptLoopParamIdx(hps, nth(1, dstop), 0)
			pwfIdx := xaAirOptLvFindPwfIdx(hps, 0, xaAirBlkAttrs(alVecRef(blocks, alVecRef(lp, 0))))
			okIdxs := func() any {
				if ((didx >= 0) && (pwfIdx >= 0)) {
					return []any{didx, pwfIdx}
				} else if (didx >= 0) {
					return []any{didx}
				} else {
					return nil
				}
			}()
			dstOk := alOr(
				alAnd(
					xaAirOptLoopInvP(dstop, lp, fx),
					func() any {
						return alAnd((xaListLen(bids) == 2), func() any { return xaAirOptLvBodySafeMapP(bids, blocks) })
					},
				),
				func() any {
					return alAnd(
						(didx >= 0),
						func() any {
							return xaAirOptLvPwfStoreOkP(alHead(st), nth(1, dstop), lp, fx)
						},
					)
				},
			)
			expr := func() any { if (alTruthy(dstOk) && alTruthy(xaAirOptLvOtherInvP(hps, 0, alVecRef(iv, 0), okIdxs, lp, fx))) { return xaAirOptLvMapExpr(nth(5, sargs), ety, kind, sc, lp, iv, fx) }; return nil }()
			if (expr == nil) {
				return nil
			} else {
				return []any{ety, kind, sc, lanes, dstop, didx, pwfIdx, expr}
			}
		}
	}
}

// Index of the `pwf` header parameter named by `(pwfc-<name>)` attribute, or -1.
func xaAirOptLvFindPwfIdx(hps any, k int64, attrs any) any {
	if (hps == nil) {
		return -1
	} else if alTruthy(xaAirOptLicmTagP(attrs, alCat("pwfc-", nth(0, alHead(hps))))) {
		return k
	} else {
		return xaAirOptLvFindPwfIdx(alTail(hps), alWrap((k + 1)), attrs)
	}
}

// Verifies that a `pwf`-guarded store block `sbid` jumps to the latch passing `(dst, 1)`, and that the non-cold
// body has no calls other than `rt_w1d_vec_writable`.
func xaAirOptLvPwfStoreOkP(sbid any, dnm any, lp any, fx any) any {
	blocks := alVecRef(fx, 0)
	sblk := alVecRef(blocks, sbid)
	sterm := xaAirBlkTerm(sblk)
	sargs := func() any { if (sterm == nil) { return nil }; return xaAirTermArgs(sterm) }()
	lbid := alVecRef(lp, 3)
	lblk := alVecRef(blocks, lbid)
	return alAnd(
		(!(sterm == nil)),
		func() any {
			return alAnd(
				alEqual(xaAirOptLicmOpstr(xaAirTermOp(sterm)), "jump"),
				func() any {
					return alAnd(
						(xaListLen(sargs) == 1),
						func() any {
							return alAnd(
								alEqual(nth(1, alHead(sargs)), xaAirBlkName(lblk)),
								func() any {
									return alAnd(
										(alEqual(nth(2, alHead(sargs)), []any{[]any{alSym("var"), dnm}}) ||
											alEqual(nth(2, alHead(sargs)), []any{[]any{alSym("var"), dnm}, []any{alSym("imm-i"), 1}})),
										func() any {
											return xaAirOptLvBodySafeMapP(alVecRef(lp, 2), blocks)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
}

// True when every non-cold block in `bids` has no calls other than `rt_w1d_vec_writable` and no allocations.
func xaAirOptLvBodySafeMapP(bids any, blocks any) any {
	if (bids == nil) {
		return true
	} else {
		blk := alVecRef(blocks, alHead(bids))
		if (alTruthy(xaAirOptLicmTagP(xaAirBlkAttrs(blk), "cold")) ||
			alTruthy(xaAirOptLvSafeMapInstsP(xaAirBlkInsts(blk), 0, alLen(xaAirBlkInsts(blk))))) {
			return xaAirOptLvBodySafeMapP(alTail(bids), blocks)
		} else {
			return nil
		}
	}
}

// Tail-recursive instruction check for xa-air-opt-lv-body-safe-map-p.
func xaAirOptLvSafeMapInstsP(insts any, i int64, n int64) any {
	if (i >= n) {
		return true
	} else {
		ins := alVecRef(insts, i)
		op := xaAirOptLicmOpstr(xaAirInstOp(ins))
		if (alEq(xaAirOptLicmOpClass(op), alSym("pure")) ||
			alTruthy(xaAirOptLvCmpOpP(op)) ||
			alEqual(op, "l.load") ||
			alEqual(op, "l.loadx") ||
			alEqual(op, "l.storex") ||
			alEqual(op, "l.tc.load") ||
			(alEqual(op, "call.rt") && alEqual(xaAirVCalleeName(xaAirInstArgs(ins)), "rt_w1d_vec_writable"))) {
			return xaAirOptLvSafeMapInstsP(insts, alWrap((i + 1)), n)
		} else {
			return nil
		}
	}
}

// Collects all source vector operands referenced by a map expression `expr`.
func xaAirOptLvExprVecs(expr any) any {
	if alEq(alHead(expr), alSym("axpy")) {
		return []any{nth(1, expr), nth(2, expr)}
	} else {
		l0 := nth(2, expr)
		l1 := nth(3, expr)
		return append(
			func() any { if alEq(alHead(l0), alSym("vec")) { return []any{nth(1, l0)} }; return nil }(),
			func() any { if alEq(alHead(l1), alSym("vec")) { return []any{nth(1, l1)} }; return nil }(),
		)
	}
}

// Materializes all source vectors and emits bounds + pointer-disjointness (`dst != src`) checks: returns
// `(list mat-vecs conds state)` or nil.
func xaAirOptLvMatSrcs(srcs any, dstBits any, uhi any, lp any, fx any, am any, ms any, mvs any, conds any) any {
	if (srcs == nil) {
		return []any{reverse(mvs), conds, ms}
	} else {
		r := xaAirOptLoopMat(alHead(srcs), lp, fx, am, ms, 0)
		if (r == nil) {
			return nil
		} else {
			cl := xaAirOptLvChkLen(alHead(r), 3, uhi, alTail(r), fx)
			sb := xaAirOptLoopEmit(alTail(cl), "lv_sb", "i64", "l.val.bits", []any{alHead(r)}, fx)
			cd := xaAirOptLoopEmit(alTail(sb), "lv_dj", "b1", "l.ne", []any{dstBits, alHead(sb)}, fx)
			return xaAirOptLvMatSrcs(
				alTail(srcs),
				dstBits,
				uhi,
				lp,
				fx,
				am,
				alTail(cd),
				alCons(alHead(r), mvs),
				alCons(alHead(cl), alCons(alHead(cd), conds)),
			)
		}
	}
}

// Emits FBIP writability checks (`sandbox != 2` and `rt_w1d_vec_writable`) when `didx >= 0`: returns `(conds . state)`.
func xaAirOptLvMapWrChks(didx int64, mdst any, ms any, fx any, conds any) any {
	if (didx < 0) {
		return alCons(conds, ms)
	} else {
		sb := xaAirOptLoopEmit(
			ms,
			"lv_sb",
			"i64",
			"l.tc.load",
			[]any{[]any{alSym("imm-type"), "i64"}, []any{alSym("imm-sym"), "sandbox"}},
			fx,
		)
		csb := xaAirOptLoopEmit(
			alTail(sb),
			"lv_ns",
			"b1",
			"l.ne",
			[]any{alHead(sb), []any{alSym("imm-i"), 2}},
			fx,
		)
		db0 := xaAirOptLoopEmit(alTail(csb), "lv_d0", "i64", "l.val.bits", []any{mdst}, fx)
		dp := xaAirOptLoopEmit(
			alTail(db0),
			"lv_dp",
			"i64",
			"l.sub",
			[]any{alHead(db0), []any{alSym("imm-i"), 5}},
			fx,
		)
		wr := xaAirOptLoopEmit(
			alTail(dp),
			"lv_wr",
			"i64",
			"call.rt",
			[]any{[]any{alSym("imm-sym"), "rt_w1d_vec_writable"}, alHead(dp)},
			fx,
		)
		cwr := xaAirOptLoopEmit(
			alTail(wr),
			"lv_cw",
			"b1",
			"l.ne",
			[]any{alHead(wr), []any{alSym("imm-i"), 0}},
			fx,
		)
		return alCons(alCons(alHead(csb), alCons(alHead(cwr), conds)), alTail(cwr))
	}
}

// Emits the 128-bit SIMD elementwise map loop in front of `lp`: returns `(new-fn . vhdr-name)` or nil.
func xaAirOptLvEmitMap(fn any, fx any, lp any, iv any, spec any) any {
	dk := xaAirOptLoopDisp(lp, fx, map[any]any{})
	am := alVecRef(dk, 2)
	lanes := alVecRef(spec, 3)
	pr := xaAirOptLvPreRange(lp, iv, fx, dk, lanes)
	didx := alVecRef(spec, 5)
	mdst := func() any {
		if (pr == nil) {
			return nil
		} else if (didx >= 0) {
			return alCons(alGet(am, nth(1, alVecRef(spec, 4))), alVecRef(pr, 4))
		} else {
			return xaAirOptLoopMat(alVecRef(spec, 4), lp, fx, am, alVecRef(pr, 4), 0)
		}
	}()
	if (mdst == nil) {
		return nil
	} else {
		wc := xaAirOptLvMapWrChks(didx, alHead(mdst), alTail(mdst), fx, alVecRef(pr, 0))
		cdl := xaAirOptLvChkLen(alHead(mdst), 3, alVecRef(pr, 3), alTail(wc), fx)
		db := xaAirOptLoopEmit(alTail(cdl), "lv_db", "i64", "l.val.bits", []any{alHead(mdst)}, fx)
		sr := xaAirOptLvMatSrcs(
			xaAirOptLvExprVecs(alVecRef(spec, 7)),
			alHead(db),
			alVecRef(pr, 3),
			lp,
			fx,
			am,
			alTail(db),
			nil,
			alCons(alHead(cdl), alHead(wc)),
		)
		if (sr == nil) {
			return nil
		} else {
			return xaAirOptLvEmitMapBuild(
				fn,
				fx,
				lp,
				iv,
				spec,
				dk,
				pr,
				alHead(mdst),
				nth(0, sr),
				nth(1, sr),
				nth(2, sr),
			)
		}
	}
}

// Second half of xa-air-opt-lv-emit-map: broadcasts any scalar operand, builds `vhdr`, `vbody`, and dispatch `dblk`.
func xaAirOptLvEmitMapBuild(fn any, fx any, lp any, iv any, spec any, dk any, pr any, mdst any, msrcs any, conds any, ms any) any {
	ety := alVecRef(spec, 0)
	lanes := alVecRef(spec, 3)
	vty := []any{alSym("vec"), ety, lanes}
	expr := alVecRef(spec, 7)
	scOp := func() any {
		if alEq(alHead(expr), alSym("axpy")) {
			return nth(3, expr)
		} else if alEq(alHead(nth(2, expr)), alSym("sc")) {
			return nth(1, nth(2, expr))
		} else if alEq(alHead(nth(3, expr)), alSym("sc")) {
			return nth(1, nth(3, expr))
		} else {
			return nil
		}
	}()
	msc := func() any { if (scOp == nil) { return alCons(nil, ms) }; return xaAirOptLoopMat(scOp, lp, fx, alVecRef(dk, 2), ms, 0) }()
	if (msc == nil) {
		return nil
	} else {
		vsc := func() any {
			if (scOp == nil) {
				return alCons(nil, alTail(msc))
			} else {
				return xaAirOptLoopEmit(
					alTail(msc),
					"lv_vs",
					vty,
					"v.broadcast",
					[]any{[]any{alSym("imm-type"), vty}, alHead(msc)},
					fx,
				)
			}
		}()
		all := xaAirOptLoopAll(conds, alTail(vsc), fx)
		tk0 := alVecRef(alTail(all), 1)
		vbNm := xaAirOptLoopFreshBlk(alVecRef(lp, 5), "_vb", 0, alVecRef(fx, 1), tk0)
		vh := xaAirOptLvMkVhdr(lp, iv, fx, alVecRef(pr, 1), nil, vbNm, nil, alPut(tk0, vbNm, true))
		vbody := xaAirOptLvMapBody(
			vbNm,
			nth(1, vh),
			nth(2, vh),
			nth(4, vh),
			mdst,
			msrcs,
			alHead(vsc),
			iv,
			spec,
			vty,
			fx,
			nth(5, vh),
		)
		dps := xaAirOptLoopParamVars(alVecRef(dk, 1), nil)
		pwfIdx := alVecRef(spec, 6)
		vhArgs := func() any { if (pwfIdx >= 0) { return xaAirOptLvSetNth(dps, pwfIdx, []any{alSym("imm-i"), 1}, 0, nil) }; return dps }()
		dterm := xaAirMkTerm(
			"br",
			[]any{
				alHead(all),
				[]any{alSym("blk-ref"), nth(1, vh), vhArgs},
				[]any{alSym("blk-ref"), alVecRef(lp, 5), dps},
			},
			nil,
			nil,
		)
		dblk := xaAirOptLoopDispBlk(dk, alTail(all), dterm)
		return alCons(xaAirOptLoopAssemble(fn, fx, lp, map[any]any{}, []any{dblk, nth(0, vh), vbody}, alVecRef(dk, 0)), nth(1, vh))
	}
}

// Builds the 128-bit SIMD elementwise map body block.
func xaAirOptLvMapBody(vbNm any, vhNm any, hvars any, xv any, mdst any, msrcs any, vsc any, iv any, spec any, vty any, fx any, taken any) any {
	ms0 := xaAirOptLoopMs(taken)
	sc := alVecRef(spec, 2)
	lanes := alVecRef(spec, 3)
	off := func() any {
		if (sc == 8) {
			if alTruthy(alVecRef(iv, 2)) {
				return xaAirOptLoopEmit(ms0, "lv_of", "i64", "l.add", []any{xv, []any{alSym("imm-i"), 11}}, fx)
			} else {
				sh := xaAirOptLoopEmit(ms0, "lv_sh", "i64", "l.shl", []any{xv, []any{alSym("imm-i"), 3}}, fx)
				return xaAirOptLoopEmit(
					alTail(sh),
					"lv_of",
					"i64",
					"l.add",
					[]any{alHead(sh), []any{alSym("imm-i"), 11}},
					fx,
				)
			}
		} else {
			u := func() any { if alTruthy(alVecRef(iv, 2)) { return xaAirOptLoopEmit(ms0, "lv_vu", "i64", "l.sar", []any{xv, []any{alSym("imm-i"), 3}}, fx) }; return alCons(xv, ms0) }()
			return xaAirOptLoopEmit(
				alTail(u),
				"lv_of",
				"i64",
				"l.add",
				[]any{alHead(u), []any{alSym("imm-i"), 11}},
				fx,
			)
		}
	}()
	expr := alVecRef(spec, 7)
	res := func() any {
		if alEq(alHead(expr), alSym("axpy")) {
			la := xaAirOptLoopEmit(
				alTail(off),
				"lv_la",
				vty,
				"v.load",
				[]any{[]any{alSym("imm-type"), vty}, nth(0, msrcs), alHead(off)},
				fx,
			)
			lb := xaAirOptLoopEmit(
				alTail(la),
				"lv_lb",
				vty,
				"v.load",
				[]any{[]any{alSym("imm-type"), vty}, nth(1, msrcs), alHead(off)},
				fx,
			)
			margs := func() any { if alTruthy(nth(4, expr)) { return []any{vsc, alHead(la)} }; return []any{alHead(la), vsc} }()
			mp := xaAirOptLoopEmit(alTail(lb), "lv_mp", vty, "v.mul", margs, fx)
			aargs := func() any { if alTruthy(nth(5, expr)) { return []any{alHead(lb), alHead(mp)} }; return []any{alHead(mp), alHead(lb)} }()
			return xaAirOptLoopEmit(alTail(mp), "lv_ad", vty, "v.add", aargs, fx)
		} else {
			l0 := nth(2, expr)
			l1 := nth(3, expr)
			o0 := func() any {
				if alEq(alHead(l0), alSym("vec")) {
					return xaAirOptLoopEmit(
						alTail(off),
						"lv_la",
						vty,
						"v.load",
						[]any{[]any{alSym("imm-type"), vty}, nth(0, msrcs), alHead(off)},
						fx,
					)
				} else {
					return alCons(vsc, alTail(off))
				}
			}()
			s1 := func() any { if alEq(alHead(l0), alSym("vec")) { return nth(1, msrcs) }; return nth(0, msrcs) }()
			o1 := func() any {
				if alEq(alHead(l1), alSym("vec")) {
					return xaAirOptLoopEmit(
						alTail(o0),
						"lv_lb",
						vty,
						"v.load",
						[]any{[]any{alSym("imm-type"), vty}, s1, alHead(off)},
						fx,
					)
				} else {
					return alCons(vsc, alTail(o0))
				}
			}()
			return xaAirOptLoopEmit(alTail(o1), "lv_vr", vty, nth(1, expr), []any{alHead(o0), alHead(o1)}, fx)
		}
	}()
	stIns := xaAirMkInst(
		nil,
		"v.store",
		[]any{[]any{alSym("imm-type"), vty}, mdst, alHead(off), alHead(res)},
		nil,
		nil,
		nil,
	)
	ms1 := []any{
		alCons(stIns, alVecRef(alTail(res), 0)),
		alVecRef(alTail(res), 1),
		alVecRef(alTail(res), 2),
	}
	in := xaAirOptLvStepIv(xv, iv, lanes, ms1, fx)
	args1 := xaAirOptLvSetNth(hvars, alVecRef(iv, 0), alHead(in), 0, nil)
	return xaAirMkBlk(
		-1,
		vbNm,
		nil,
		xaAirListToVec(reverse(alVecRef(alTail(in), 0))),
		xaAirOptLoopJump([]any{alSym("blk-ref"), vhNm, args1}),
		nil,
	)
}

// True when every non-header successor of body blocks `bids` is either in `body` or a terminal `trap` block.
func xaAirOptLvClosedOrTrapP(bids any, h any, body any, blocks any, blkidx any) any {
	if (bids == nil) {
		return true
	} else if (alHead(bids) == h) {
		return xaAirOptLvClosedOrTrapP(alTail(bids), h, body, blocks, blkidx)
	} else if alTruthy(xaAirOptLvRefsInOrTrapP(
		xaAirOptLoopBlkRefs(alVecRef(blocks, alHead(bids))),
		body,
		blocks,
		blkidx,
	)) {
		return xaAirOptLvClosedOrTrapP(alTail(bids), h, body, blocks, blkidx)
	} else {
		return nil
	}
}

// True when every block reference targets either a body block or a terminal `trap` block.
func xaAirOptLvRefsInOrTrapP(refs any, body any, blocks any, blkidx any) any {
	if (refs == nil) {
		return true
	} else {
		tid := alGet(blkidx, nth(1, alHead(refs)))
		if (numberp(tid) && (alHas(body, tid) || alTruthy(xaAirOptLvTrapBlkP(tid, blocks)))) {
			return xaAirOptLvRefsInOrTrapP(alTail(refs), body, blocks, blkidx)
		} else {
			return nil
		}
	}
}

// Attempts 128-bit SIMD auto-vectorization on one canonical unit-stride loop `lp`: returns `(new-fn . vhdr-name)` or nil.
func xaAirOptLvTryLoop(fn any, fx any, lp any, iv any) any {
	step := func() any { if alTruthy(alVecRef(iv, 2)) { return 8 }; return 1 }()
	hblk := alVecRef(alVecRef(fx, 0), alVecRef(lp, 0))
	closed := xaAirOptLoopClosedP(
		alVecRef(lp, 2),
		alVecRef(lp, 0),
		alVecRef(lp, 1),
		alVecRef(fx, 0),
		alVecRef(fx, 1),
	)
	noMap := xaAirOptLicmTagP(xaAirFnAttrs(fn), "acr-preempt")
	if (!(alEq(alVecRef(iv, 8), alSym("add")) &&
		(alVecRef(iv, 5) == step) &&
		alTruthy(xaAirOptLvPureBlkP(hblk)))) {
		return nil
	} else {
		s1 := func() any { if alTruthy(closed) { return xaAirOptLvMatchBeq(lp, iv, fx) }; return nil }()
		if (!(s1 == nil)) {
			return xaAirOptLvEmitBeq(fn, fx, lp, iv, s1)
		} else {
			s2 := func() any { if alTruthy(closed) { return xaAirOptLvMatchRedDirect(lp, iv, fx) }; return nil }()
			if (!(s2 == nil)) {
				return xaAirOptLvEmitI64Red(fn, fx, lp, iv, s2)
			} else {
				s3 := func() any {
					if (alTruthy(closed) ||
						alTruthy(xaAirOptLvClosedOrTrapP(
							alVecRef(lp, 2),
							alVecRef(lp, 0),
							alVecRef(lp, 1),
							alVecRef(fx, 0),
							alVecRef(fx, 1),
						))) {
						return xaAirOptLvMatchRedChk61(lp, iv, fx)
					} else {
						return nil
					}
				}()
				if (!(s3 == nil)) {
					return xaAirOptLvEmitI64Red(fn, fx, lp, iv, s3)
				} else {
					s4 := func() any { if (alTruthy(closed) && (!alTruthy(noMap))) { return xaAirOptLvMatchMap(lp, iv, fx) }; return nil }()
					if (!(s4 == nil)) {
						return xaAirOptLvEmitMap(fn, fx, lp, iv, s4)
					} else {
						return nil
					}
				}
			}
		}
	}
}

// Tries vectorization on the headers `hdrs` (inner loops first): returns `(fn done real-p)` or nil.
func xaAirOptLvTryHdrs(hdrs any, fn any, fx any, done any) any {
	if (hdrs == nil) {
		return nil
	} else {
		h := alHead(hdrs)
		hn := xaAirBlkName(alVecRef(alVecRef(fx, 0), h))
		key := alCat("vec:", hn)
		lp := func() any { if alHas(done, key) { return nil }; return xaAirOptLoopRec(h, fx) }()
		iv := func() any { if (lp == nil) { return nil }; return xaAirOptLoopIv(lp, fx) }()
		if alHas(done, key) {
			return xaAirOptLvTryHdrs(alTail(hdrs), fn, fx, done)
		} else if (iv == nil) {
			return xaAirOptLvTryHdrs(alTail(hdrs), fn, fx, alPut(done, key, true))
		} else if alEq(alVecRef(lp, 4), alSym("entry")) {
			return []any{xaAirOptLoopCanonEntry(fn, fx), done, nil}
		} else {
			r := xaAirOptLvTryLoop(fn, fx, lp, iv)
			if ((r == nil) || (!alTruthy(xaAirOptLoopFnOkP(alHead(r))))) {
				return xaAirOptLvTryHdrs(alTail(hdrs), fn, fx, alPut(done, key, true))
			} else {
				vh := alTail(r)
				d1 := alPut(alPut(alPut(alPut(done, key, true), alCat("vec:", vh), true), alCat("lsr:", vh), true), alCat("unroll:", vh), true)
				return []any{alHead(r), d1, true}
			}
		}
	}
}

// Runs the 128-bit SIMD auto-vectorization phase until no candidate loop remains or budget `left` is spent:
// returns `(fn done count)`.
func xaAirOptLoopVecPhase(fn any, done any, cnt int64, left int64) any {
	fx := func() any { if ((left <= 0) || (alLen(xaAirFnBlocks(fn)) > 600)) { return nil }; return xaAirOptLoopFcx(fn) }()
	if (fx == nil) {
		return []any{fn, done, cnt}
	} else {
		r := xaAirOptLvTryHdrs(xaAirOptLicmHeaders(alVecRef(fx, 4), alVecRef(fx, 6), nil), fn, fx, done)
		if (r == nil) {
			return []any{fn, done, cnt}
		} else {
			return xaAirOptLoopVecPhase(
				nth(0, r),
				nth(1, r),
				func() any { if alTruthy(nth(2, r)) { return alWrap((cnt + 1)) }; return cnt }(),
				alWrap((left - 1)),
			)
		}
	}
}

