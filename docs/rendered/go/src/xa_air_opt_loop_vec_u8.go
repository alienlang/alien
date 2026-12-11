// [Alien pure view (go) | 10 fns, 0 structs | 0 effectful]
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
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}

// Matches an `i8` load index as unit-stride `(cons 'zero nil)` or offset `(cons 'tag off)` / `(cons 'raw off)`.
func xaAirOptLvU8IdxOff(idx any, lp any, iv any, fx any) any {
	pn := alVecRef(iv, 1)
	pval := alVecRef(iv, 2)
	op := xaAirOptLoopDefOp(idx, fx)
	args := xaAirOptLoopDefArgs(idx, fx)
	if alTruthy(xaAirOptLoopUP(idx, pn, pval, fx)) {
		return alCons(alSym("zero"), nil)
	} else if (alTruthy(pval) &&
		alEqual(op, "l.sar") &&
		(xaListLen(args) == 2) &&
		alEqual(xaAirOptLoopImm(nth(1, args)), 3) &&
		alEqual(xaAirOptLoopDefOp(nth(0, args), fx), "l.add")) {
		aa := xaAirOptLoopDefArgs(nth(0, args), fx)
		if (alTruthy(xaAirOptLoopXP(nth(0, aa), pn, true, fx)) &&
			alTruthy(xaAirOptLoopInvI64P(nth(1, aa), lp, fx))) {
			return alCons(alSym("tag"), nth(1, aa))
		} else if (alTruthy(xaAirOptLoopXP(nth(1, aa), pn, true, fx)) &&
			alTruthy(xaAirOptLoopInvI64P(nth(0, aa), lp, fx))) {
			return alCons(alSym("tag"), nth(0, aa))
		} else {
			return nil
		}
	} else if (alEqual(op, "l.add") && (xaListLen(args) == 2)) {
		if (alTruthy(xaAirOptLoopUP(nth(0, args), pn, pval, fx)) &&
			alTruthy(xaAirOptLoopInvI64P(nth(1, args), lp, fx))) {
			return alCons(alSym("raw"), nth(1, args))
		} else if (alTruthy(xaAirOptLoopUP(nth(1, args), pn, pval, fx)) &&
			alTruthy(xaAirOptLoopInvI64P(nth(0, args), lp, fx))) {
			return alCons(alSym("raw"), nth(0, args))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Matches `(l.loadx (type i8) base idx 1 11)` from invariant `u8-vec` with unit-stride or offset index.
func xaAirOptLvU8LoadxOff(a any, lp any, iv any, fx any) any {
	ins := func() any { if alTruthy(xaAirOptLicmVarP(a)) { return xaAirOptLoopDef(nth(1, a), fx) }; return nil }()
	args := func() any { if ((!(ins == nil)) && alEqual(xaAirOptLicmOpstr(xaAirInstOp(ins)), "l.loadx")) { return xaAirInstArgs(ins) }; return nil }()
	io := func() any {
		if ((xaListLen(args) == 5) &&
			pairp(nth(0, args)) &&
			alEq(alHead(nth(0, args)), alSym("imm-type")) &&
			alEqual(alStr(nth(1, nth(0, args))), "i8") &&
			alEqual(xaAirOptLoopImm(nth(3, args)), 1) &&
			alEqual(xaAirOptLoopImm(nth(4, args)), 11) &&
			alTruthy(xaAirOptLicmVarP(nth(1, args))) &&
			alTruthy(xaAirOptLoopKindP(xaAirOptLicmFactsOf(nth(1, nth(1, args)), alVecRef(fx, 2)), "u8-vec")) &&
			alTruthy(xaAirOptLoopInvP(nth(1, args), lp, fx))) {
			return xaAirOptLvU8IdxOff(nth(2, args), lp, iv, fx)
		} else {
			return nil
		}
	}()
	if (io == nil) {
		return nil
	} else {
		return alCons(nth(1, args), io)
	}
}

// Matches `(l.zext i64 ld)` (untagged) or `(l.shl (l.zext i64 ld) 3)` (tagged) over `u8-vec`: `(base . off)` or nil.
func xaAirOptLvU8ZextOff(a any, tagP any, lp any, iv any, fx any) any {
	op := xaAirOptLoopDefOp(a, fx)
	args := xaAirOptLoopDefArgs(a, fx)
	z := func() any {
		if (!alTruthy(tagP)) {
			return a
		} else if (alEqual(op, "l.shl") && (xaListLen(args) == 2) && alEqual(xaAirOptLoopImm(nth(1, args)), 3)) {
			return nth(0, args)
		} else {
			return nil
		}
	}()
	za := func() any { if ((!(z == nil)) && alEqual(xaAirOptLoopDefOp(z, fx), "l.zext")) { return xaAirOptLoopDefArgs(z, fx) }; return nil }()
	if (pairp(za) && (xaListLen(za) == 2)) {
		return xaAirOptLvU8LoadxOff(nth(1, za), lp, iv, fx)
	} else {
		return nil
	}
}

// Matches a signed byte `s8` or masked u7 (`b & m`, `0 <= m <= 127`) `u8-vec` operand: `(list kind base off mask)`.
func xaAirOptLvS8Term(a any, tagP any, lp any, iv any, fx any) any {
	op := xaAirOptLoopDefOp(a, fx)
	args := xaAirOptLoopDefArgs(a, fx)
	bias := func() any { if alTruthy(tagP) { return 1024 }; return 128 }()
	a0 := func() any { if pairp(args) { return nth(0, args) }; return nil }()
	a1 := func() any { if (xaListLen(args) >= 2) { return nth(1, args) }; return nil }()
	k1 := func() any { if (a1 == nil) { return nil }; return xaAirOptLoopImm(a1) }()
	if ((!alTruthy(tagP)) && alEqual(op, "l.sar") && alEqual(k1, 3)) {
		return xaAirOptLvS8Term(a0, true, lp, iv, fx)
	} else if (alTruthy(tagP) && alEqual(op, "l.shl") && alEqual(k1, 3)) {
		return xaAirOptLvS8Term(a0, nil, lp, iv, fx)
	} else if (alEqual(op, "l.sub") && alEqual(k1, bias) && alEqual(xaAirOptLoopDefOp(a0, fx), "l.xor")) {
		xa := xaAirOptLoopDefArgs(a0, fx)
		y := func() any {
			if alEqual(xaAirOptLoopImm(nth(1, xa)), bias) {
				return nth(0, xa)
			} else if alEqual(xaAirOptLoopImm(nth(0, xa)), bias) {
				return nth(1, xa)
			} else {
				return nil
			}
		}()
		ld := func() any { if (y == nil) { return nil }; return xaAirOptLvU8ZextOff(y, tagP, lp, iv, fx) }()
		if (ld == nil) {
			return nil
		} else {
			return []any{alSym("s8"), alHead(ld), alTail(ld), nil}
		}
	} else if ((!alTruthy(tagP)) && alEqual(op, "l.sext") && (xaListLen(args) == 2)) {
		ld := xaAirOptLvU8LoadxOff(a1, lp, iv, fx)
		if (ld == nil) {
			return nil
		} else {
			return []any{alSym("s8"), alHead(ld), alTail(ld), nil}
		}
	} else if ((!alTruthy(tagP)) &&
		alEqual(op, "l.sar") &&
		alEqual(k1, 56) &&
		alEqual(xaAirOptLoopDefOp(a0, fx), "l.shl") &&
		alEqual(xaAirOptLoopImm(nth(1, xaAirOptLoopDefArgs(a0, fx))), 56)) {
		ld := xaAirOptLvU8ZextOff(nth(0, xaAirOptLoopDefArgs(a0, fx)), nil, lp, iv, fx)
		if (ld == nil) {
			return nil
		} else {
			return []any{alSym("s8"), alHead(ld), alTail(ld), nil}
		}
	} else if (alEqual(op, "l.and") && (xaListLen(args) == 2)) {
		k := func() any { if numberp(k1) { return k1 }; return xaAirOptLoopImm(a0) }()
		y := func() any { if numberp(k1) { return a0 }; return a1 }()
		m := func() any {
			if (!numberp(k)) {
				return -1
			} else if alTruthy(tagP) {
				if ((k & 7) == 0) {
					return alShr(k, 3)
				} else {
					return -1
				}
			} else {
				return k
			}
		}()
		ld := func() any { if ((m >= 0) && (m <= 127)) { return xaAirOptLvU8ZextOff(y, tagP, lp, iv, fx) }; return nil }()
		if (ld == nil) {
			return nil
		} else {
			return []any{alSym("mask"), alHead(ld), alTail(ld), m}
		}
	} else {
		return nil
	}
}

// Matches `l.mul` operands `ma` of a Family-4 dot loop as signed-byte / masked-u7 `v.sdot` terms.
func xaAirOptLvMatchU8Mul(ma any, k any, aval any, lp any, iv any, fx any) any {
	s0 := xaAirOptLvS8Term(nth(0, ma), nil, lp, iv, fx)
	s1 := func() any { if (s0 == nil) { return nil }; return xaAirOptLvS8Term(nth(1, ma), aval, lp, iv, fx) }()
	t0 := func() any { if (alTruthy(aval) && ((s0 == nil) || (s1 == nil))) { return xaAirOptLvS8Term(nth(0, ma), true, lp, iv, fx) }; return nil }()
	t1 := func() any { if (t0 == nil) { return nil }; return xaAirOptLvS8Term(nth(1, ma), nil, lp, iv, fx) }()
	if ((!(s0 == nil)) && (!(s1 == nil))) {
		return []any{alSym("u8sdot"), s0, s1, k, aval}
	} else if ((!(t0 == nil)) && (!(t1 == nil))) {
		return []any{alSym("u8sdot"), t0, t1, k, aval}
	} else {
		return nil
	}
}

// Emits overflow-free sum `(mo + hi)` and `(mo + lo)` bounds checks for an offset-indexed `u8-vec` term.
func xaAirOptLvU8ChkOff(mb any, os any, pr any, b0 any, lm1 any, iv any, lp any, fx any, am any, ms any) any {
	mo := xaAirOptLoopMat(alTail(os), lp, fx, am, ms, 0)
	if (mo == nil) {
		return nil
	} else {
		tagP := alEq(alHead(os), alSym("tag"))
		u0 := func() any { if ((!alTruthy(tagP)) && alTruthy(alVecRef(iv, 2))) { return xaAirOptLoopEmit(alTail(mo), "lv_u0", "i64", "l.sar", []any{b0, []any{alSym("imm-i"), 3}}, fx) }; return alCons(b0, alTail(mo)) }()
		loR := xaAirOptLoopEmit2(
			alTail(u0),
			"lv_ol",
			"i64",
			"lv_ov0",
			"b1",
			"l.add.ovf",
			[]any{alHead(mo), alHead(u0)},
			fx,
		)
		hiR := xaAirOptLoopEmit2(
			nth(2, loR),
			"lv_oh",
			"i64",
			"lv_ov1",
			"b1",
			"l.add.ovf",
			[]any{alHead(mo), func() any { if alTruthy(tagP) { return lm1 }; return alVecRef(pr, 3) }()},
			fx,
		)
		z0 := xaAirOptLoopEmit(
			nth(2, hiR),
			"lv_z0",
			"i64",
			"l.zext",
			[]any{[]any{alSym("imm-type"), "i64"}, nth(1, loR)},
			fx,
		)
		z1 := xaAirOptLoopEmit(
			alTail(z0),
			"lv_z1",
			"i64",
			"l.zext",
			[]any{[]any{alSym("imm-type"), "i64"}, nth(1, hiR)},
			fx,
		)
		zo := xaAirOptLoopEmit(alTail(z1), "lv_zo", "i64", "l.or", []any{alHead(z0), alHead(z1)}, fx)
		cOv := xaAirOptLoopEmit(
			alTail(zo),
			"lv_no",
			"b1",
			"l.eq",
			[]any{alHead(zo), []any{alSym("imm-i"), 0}},
			fx,
		)
		ilo := func() any {
			if alTruthy(tagP) {
				return xaAirOptLoopEmit(
					alTail(cOv),
					"lv_il",
					"i64",
					"l.sar",
					[]any{nth(0, loR), []any{alSym("imm-i"), 3}},
					fx,
				)
			} else {
				return alCons(nth(0, loR), alTail(cOv))
			}
		}()
		ihi := func() any {
			if alTruthy(tagP) {
				return xaAirOptLoopEmit(
					alTail(ilo),
					"lv_ih",
					"i64",
					"l.sar",
					[]any{nth(0, hiR), []any{alSym("imm-i"), 3}},
					fx,
				)
			} else {
				return alCons(nth(0, hiR), alTail(ilo))
			}
		}()
		cGe := xaAirOptLoopEmit(
			alTail(ihi),
			"lv_ge",
			"b1",
			"l.ge",
			[]any{alHead(ilo), []any{alSym("imm-i"), 0}},
			fx,
		)
		cLt := xaAirOptLvChkLen(mb, 3, alHead(ihi), alTail(cGe), fx)
		ob := func() any {
			if alTruthy(tagP) {
				return xaAirOptLoopEmit(
					alTail(cLt),
					"lv_ou",
					"i64",
					"l.sar",
					[]any{alHead(mo), []any{alSym("imm-i"), 3}},
					fx,
				)
			} else {
				return alCons(alHead(mo), alTail(cLt))
			}
		}()
		boff := xaAirOptLoopEmit(
			alTail(ob),
			"lv_bo",
			"i64",
			"l.add",
			[]any{alHead(ob), []any{alSym("imm-i"), 11}},
			fx,
		)
		cs0 := []any{alHead(cOv), alHead(cGe), alHead(cLt)}
		if alTruthy(tagP) {
			al := xaAirOptLoopEmit(
				alTail(boff),
				"lv_oa",
				"i64",
				"l.and",
				[]any{alHead(mo), []any{alSym("imm-i"), 7}},
				fx,
			)
			cAl := xaAirOptLoopEmit(
				alTail(al),
				"lv_oc",
				"b1",
				"l.eq",
				[]any{alHead(al), []any{alSym("imm-i"), 0}},
				fx,
			)
			return []any{alHead(boff), alCons(alHead(cAl), cs0), alTail(cAl)}
		} else {
			return []any{alHead(boff), cs0, alTail(boff)}
		}
	}
}

// Materializes base, preheader bounds/overflow guards, byte offset and optional mask broadcast for one `v.sdot` term.
func xaAirOptLvU8ChkTerm(term any, pr any, b0 any, lm1 any, iv any, lp any, fx any, am any, ms any) any {
	mb := xaAirOptLoopMat(nth(1, term), lp, fx, am, ms, 0)
	os := nth(2, term)
	vbty := []any{alSym("vec"), "i8", 16}
	prep := func() any {
		if (mb == nil) {
			return nil
		} else if alEq(alHead(os), alSym("zero")) {
			cl := xaAirOptLvChkLen(alHead(mb), 3, alVecRef(pr, 3), alTail(mb), fx)
			return []any{nil, []any{alHead(cl)}, alTail(cl)}
		} else {
			return xaAirOptLvU8ChkOff(alHead(mb), os, pr, b0, lm1, iv, lp, fx, am, alTail(mb))
		}
	}()
	if (prep == nil) {
		return nil
	} else if alEq(alHead(term), alSym("mask")) {
		vm := xaAirOptLoopEmit(
			nth(2, prep),
			"lv_vm",
			vbty,
			"v.broadcast",
			[]any{[]any{alSym("imm-type"), vbty}, []any{alSym("imm-i"), nth(3, term)}},
			fx,
		)
		return []any{alHead(mb), nth(0, prep), alHead(vm), nth(1, prep), alTail(vm)}
	} else {
		return []any{alHead(mb), nth(0, prep), nil, nth(1, prep), nth(2, prep)}
	}
}

// Checks `b0 >= 0`, `(b0 & 7) == 0`, and `tc <= max_tc`, then builds the 16-wide `v.sdot` loop: `(fn . vhdr)` or nil.
func xaAirOptLvEmitU8Sdot(fn any, fx any, lp any, iv any, spec any) any {
	dk := xaAirOptLoopDisp(lp, fx, map[any]any{})
	am := alVecRef(dk, 2)
	pr := xaAirOptLvPreRange(lp, iv, fx, dk, 16)
	b0 := func() any { if (pr == nil) { return nil }; return xaAirOptLoopB0(iv, dk, alVecRef(pr, 4), fx) }()
	lm1 := func() any {
		if (b0 == nil) {
			return nil
		} else {
			return xaAirOptLoopEmit(
				alTail(b0),
				"lv_lm",
				"i64",
				"l.sub",
				[]any{alVecRef(pr, 2), []any{alSym("imm-i"), 1}},
				fx,
			)
		}
	}()
	tc := func() any { if (lm1 == nil) { return nil }; return xaAirOptLoopEmit(alTail(lm1), "lv_tc", "i64", "l.sub", []any{alVecRef(pr, 2), alHead(b0)}, fx) }()
	cTc := func() any {
		if (tc == nil) {
			return nil
		} else {
			return xaAirOptLoopEmit(
				alTail(tc),
				"lv_cm",
				"b1",
				"l.le",
				[]any{
					alHead(tc),
					[]any{
						alSym("imm-i"),
						func() any { if alTruthy(alVecRef(iv, 2)) { return 4194176 }; return 524272 }(),
					},
				},
				fx,
			)
		}
	}()
	cAl := func() any {
		if (cTc == nil) {
			return nil
		} else if alTruthy(alVecRef(iv, 2)) {
			ba := xaAirOptLoopEmit(
				alTail(cTc),
				"lv_ba",
				"i64",
				"l.and",
				[]any{alHead(b0), []any{alSym("imm-i"), 7}},
				fx,
			)
			return xaAirOptLoopEmit(
				alTail(ba),
				"lv_bc",
				"b1",
				"l.eq",
				[]any{alHead(ba), []any{alSym("imm-i"), 0}},
				fx,
			)
		} else {
			return alCons(nil, alTail(cTc))
		}
	}()
	ta := func() any { if (cAl == nil) { return nil }; return xaAirOptLvU8ChkTerm(alVecRef(spec, 1), pr, alHead(b0), alHead(lm1), iv, lp, fx, am, alTail(cAl)) }()
	tb := func() any { if (ta == nil) { return nil }; return xaAirOptLvU8ChkTerm(alVecRef(spec, 2), pr, alHead(b0), alHead(lm1), iv, lp, fx, am, nth(4, ta)) }()
	if (tb == nil) {
		return nil
	} else {
		vty := []any{alSym("vec"), "i32", 4}
		vz := xaAirOptLoopEmit(
			nth(4, tb),
			"lv_vz",
			vty,
			"v.broadcast",
			[]any{[]any{alSym("imm-type"), vty}, []any{alSym("imm-i"), 0}},
			fx,
		)
		cs0 := append(nth(3, ta), append(nth(3, tb), alCons(alHead(cTc), alVecRef(pr, 0))))
		all := xaAirOptLoopAll(
			func() any { if (alHead(cAl) == nil) { return cs0 }; return alCons(alHead(cAl), cs0) }(),
			alTail(vz),
			fx,
		)
		tk0 := alVecRef(alTail(all), 1)
		vbNm := xaAirOptLoopFreshBlk(alVecRef(lp, 5), "_vb", 0, alVecRef(fx, 1), tk0)
		veNm := xaAirOptLoopFreshBlk(alVecRef(lp, 5), "_ve", 0, alVecRef(fx, 1), alPut(tk0, vbNm, true))
		tk1 := alPut(alPut(tk0, vbNm, true), veNm, true)
		vaN := xaAirOptLicmFresh("lv_va", "_", 0, alVecRef(fx, 2), tk1)
		vh := xaAirOptLvMkVhdr(
			lp,
			iv,
			fx,
			alVecRef(pr, 1),
			[]any{[]any{vaN, vty}},
			vbNm,
			veNm,
			alPut(tk1, vaN, true),
		)
		vbody := xaAirOptLvU8SdotBody(
			vbNm,
			nth(1, vh),
			nth(2, vh),
			nth(3, vh),
			nth(4, vh),
			ta,
			tb,
			iv,
			fx,
			nth(5, vh),
		)
		dps := xaAirOptLoopParamVars(alVecRef(dk, 1), nil)
		dterm := xaAirMkTerm(
			"br",
			[]any{
				alHead(all),
				[]any{alSym("blk-ref"), nth(1, vh), append(dps, []any{alHead(vz)})},
				[]any{alSym("blk-ref"), alVecRef(lp, 5), dps},
			},
			nil,
			nil,
		)
		return alCons(xaAirOptLoopAssemble(
			fn,
			fx,
			lp,
			map[any]any{},
			[]any{
				xaAirOptLoopDispBlk(dk, alTail(all), dterm),
				nth(0, vh),
				alHead(vbody),
				xaAirOptLvU8SdotExit(veNm, lp, spec, fx, alTail(vbody)),
			},
			alVecRef(dk, 0),
		), nth(1, vh))
	}
}

// Builds the 16-wide `v.sdot` loop body block: returns `(blk . taken)`.
func xaAirOptLvU8SdotBody(vbNm any, vhNm any, hvars any, evars any, xv any, ta any, tb any, iv any, fx any, taken any) any {
	vbty := []any{alSym("vec"), "i8", 16}
	vty := []any{alSym("vec"), "i32", 4}
	ms0 := xaAirOptLoopMs(taken)
	u := func() any { if alTruthy(alVecRef(iv, 2)) { return xaAirOptLoopEmit(ms0, "lv_vu", "i64", "l.sar", []any{xv, []any{alSym("imm-i"), 3}}, fx) }; return alCons(xv, ms0) }()
	oa := xaAirOptLoopEmit(
		alTail(u),
		"lv_oa",
		"i64",
		"l.add",
		[]any{
			alHead(u),
			func() any { if (nth(1, ta) == nil) { return []any{alSym("imm-i"), 11} }; return nth(1, ta) }(),
		},
		fx,
	)
	ob := func() any {
		if ((nth(1, ta) == nil) && (nth(1, tb) == nil)) {
			return oa
		} else {
			return xaAirOptLoopEmit(
				alTail(oa),
				"lv_ob",
				"i64",
				"l.add",
				[]any{
					alHead(u),
					func() any { if (nth(1, tb) == nil) { return []any{alSym("imm-i"), 11} }; return nth(1, tb) }(),
				},
				fx,
			)
		}
	}()
	la0 := xaAirOptLoopEmit(
		alTail(ob),
		"lv_la",
		vbty,
		"v.load",
		[]any{[]any{alSym("imm-type"), vbty}, nth(0, ta), alHead(oa)},
		fx,
	)
	la := func() any { if (nth(2, ta) == nil) { return la0 }; return xaAirOptLoopEmit(alTail(la0), "lv_ma", vbty, "v.and", []any{alHead(la0), nth(2, ta)}, fx) }()
	lb0 := xaAirOptLoopEmit(
		alTail(la),
		"lv_lb",
		vbty,
		"v.load",
		[]any{[]any{alSym("imm-type"), vbty}, nth(0, tb), alHead(ob)},
		fx,
	)
	lb := func() any { if (nth(2, tb) == nil) { return lb0 }; return xaAirOptLoopEmit(alTail(lb0), "lv_mb", vbty, "v.and", []any{alHead(lb0), nth(2, tb)}, fx) }()
	va2 := xaAirOptLoopEmit(
		alTail(lb),
		"lv_vd",
		vty,
		"v.sdot",
		[]any{nth(0, evars), alHead(la), alHead(lb)},
		fx,
	)
	in := xaAirOptLvStepIv(xv, iv, 16, alTail(va2), fx)
	blk := xaAirMkBlk(
		-1,
		vbNm,
		nil,
		xaAirListToVec(reverse(alVecRef(alTail(in), 0))),
		xaAirOptLoopJump(
			[]any{
				alSym("blk-ref"),
				vhNm,
				append(xaAirOptLvSetNth(hvars, alVecRef(iv, 0), alHead(in), 0, nil), []any{alHead(va2)}),
			},
		),
		nil,
	)
	return alCons(blk, alVecRef(alTail(in), 1))
}

// Builds the `v.sdot` horizontal reduction exit block jumping to the scalar remainder loop.
func xaAirOptLvU8SdotExit(veNm any, lp any, spec any, fx any, taken any) any {
	vty := []any{alSym("vec"), "i32", 4}
	hps := xaAirBlkParams(alVecRef(alVecRef(fx, 0), alVecRef(lp, 0)))
	r := xaAirOptLoopNameVals(hps, fx, map[any]any{}, taken)
	eps0 := xaAirOptLoopRenParams(hps, alHead(r), nil)
	hvs := xaAirOptLoopParamVars(eps0, nil)
	vaN := xaAirOptLicmFresh("lv_ea", "_", 0, alVecRef(fx, 2), alTail(r))
	sm := xaAirOptLvRed4I32(
		[]any{alSym("var"), vaN},
		"l.add",
		xaAirOptLoopMs(alPut(alTail(r), vaN, true)),
		fx,
	)
	aidx := alVecRef(spec, 3)
	comb := xaAirOptLvAddAcc(alHead(sm), nth(aidx, hvs), alVecRef(spec, 4), alTail(sm), fx)
	return xaAirMkBlk(
		-1,
		veNm,
		append(eps0, []any{[]any{vaN, vty}}),
		xaAirListToVec(reverse(alVecRef(alTail(comb), 0))),
		xaAirOptLoopJump([]any{alSym("blk-ref"), alVecRef(lp, 5), xaAirOptLvSetNth(hvs, aidx, alHead(comb), 0, nil)}),
		nil,
	)
}

