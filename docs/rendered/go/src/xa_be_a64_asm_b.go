// [Alien pure view (go) | 46 fns, 0 structs | 0 effectful]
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
func alSub(s any, i, j int64) any {
	switch x := s.(type) {
	case string:
		return x[i:j]
	case []any:
		return x[i:j]
	default:
		return nil
	}
}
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

// Test whether static data label `lbl` names an immutable startup-initialized `.data` constant safe to read speculatively.
// local
func xaBeA64PeepConstDataLblP(lbl any) any {
	return alAnd(
		stringp(lbl),
		func() any {
			return alOr(
				alAnd(
					(alLen(lbl) >= 5),
					func() any {
						return func() any {
							p5 := alSub(lbl, 0, 5)
							return (alEqual(p5, "xsym_") || alEqual(p5, "xstr_") || alEqual(p5, "xbig_"))
						}()
					},
				),
				func() any {
					return ((alLen(lbl) >= 3) && alEqual(alSub(lbl, 0, 3), "xq_"))
				},
			)
		},
	)
}

// Return the destination GPR `d` (`0..28`, `d != 16`) if `ins` is a pure non-faulting non-flag-setting op reading no `x16`, else `-1`.
// local
func xaBeA64PeepCselOpDst(ins any) any {
	op := alHead(ins)
	d := nth(1, ins)
	if (!(numberp(d) && (d >= 0) && (d <= 28) && (!(d == 16)))) {
		return -1
	} else {
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("movz"), alSym("movn"), alSym("adr-lbl"), alSym("adr-lbl-add"):
			return d
		case alSym("adr-ldr-x"):
			if alTruthy(xaBeA64PeepConstDataLblP(nth(2, ins))) {
				return d
			} else {
				return -1
			}
		case alSym("mov-rr"), alSym("neg-r"), alSym("mvn-r"), alSym("add-i"), alSym("sub-i"), alSym("add-i12"), alSym("sub-i12"), alSym("and-bm"), alSym("orr-bm"), alSym("eor-bm"), alSym("ubfm"), alSym("sbfm"):
			s := nth(2, ins)
			if ((s >= 0) && (s < 31) && (!(s == 16))) {
				return d
			} else {
				return -1
			}
		case alSym("add-r"), alSym("sub-r"), alSym("and-r"), alSym("orr-r"), alSym("eor-r"), alSym("bic-r"), alSym("orn-r"), alSym("add-r-lsl"), alSym("sub-r-lsl"):
			a := nth(2, ins)
			b := nth(3, ins)
			if ((a >= 0) && (a < 31) && (!(a == 16)) && (b >= 0) && (b < 31) && (!(b == 16))) {
				return d
			} else {
				return -1
			}
		default:
			return -1
		}
	}
}

// Classify a pure `csel` diamond arm as `'zero`, `'one`, `'neg1`, `(cons 'reg s)`, or `'op`.
// local
func xaBeA64PeepCselKind(ins any) any {
	op := alHead(ins)
	if (alEq(op, alSym("movz")) && (nth(3, ins) == 0) && (nth(2, ins) == 0)) {
		return alSym("zero")
	} else if (alEq(op, alSym("movz")) && (nth(3, ins) == 0) && (nth(2, ins) == 1)) {
		return alSym("one")
	} else if (alEq(op, alSym("movn")) && (nth(3, ins) == 0) && (nth(2, ins) == 0)) {
		return alSym("neg1")
	} else if alEq(op, alSym("mov-rr")) {
		return alCons(alSym("reg"), nth(2, ins))
	} else {
		return alSym("op")
	}
}

// Rewrite the destination GPR of a `csel-op-dst`-verified instruction to `nd` (`16`).
// local
func xaBeA64PeepCselRetgt(ins any, nd any) any {
	return alCons(alHead(ins), alCons(nd, alTail(alTail(ins))))
}

// Build a branchless `csel`/`csinc`/`csinv`/`cset` sequence computing `ins-t` when `cc` holds else `ins-f` into `d`, or nil.
// local
func xaBeA64PeepCselPair(d any, insT any, insF any, cc any, x16Dead any) any {
	kt := xaBeA64PeepCselKind(insT)
	kf := xaBeA64PeepCselKind(insF)
	inv := xaBeA64InvertCc(cc)
	if (inv == nil) {
		return nil
	} else if (alEq(kt, alSym("one")) && alEq(kf, alSym("zero"))) {
		return []any{[]any{alSym("cset"), d, cc}}
	} else if (alEq(kt, alSym("zero")) && alEq(kf, alSym("one"))) {
		return []any{[]any{alSym("cset"), d, inv}}
	} else if (alEq(kt, alSym("neg1")) && alEq(kf, alSym("zero"))) {
		return []any{[]any{alSym("csinv"), d, 31, 31, inv}}
	} else if (alEq(kt, alSym("zero")) && alEq(kf, alSym("neg1"))) {
		return []any{[]any{alSym("csinv"), d, 31, 31, cc}}
	} else if (pairp(kt) && pairp(kf)) {
		return []any{[]any{alSym("csel"), d, alTail(kt), alTail(kf), cc}}
	} else if (pairp(kt) && alEq(kf, alSym("zero"))) {
		return []any{[]any{alSym("csel"), d, alTail(kt), 31, cc}}
	} else if (alEq(kt, alSym("zero")) && pairp(kf)) {
		return []any{[]any{alSym("csel"), d, 31, alTail(kf), cc}}
	} else if (pairp(kt) && alEq(kf, alSym("one"))) {
		return []any{[]any{alSym("csinc"), d, alTail(kt), 31, cc}}
	} else if (alEq(kt, alSym("one")) && pairp(kf)) {
		return []any{[]any{alSym("csinc"), d, alTail(kf), 31, inv}}
	} else if (pairp(kt) && alEq(kf, alSym("neg1"))) {
		return []any{[]any{alSym("csinv"), d, alTail(kt), 31, cc}}
	} else if (alEq(kt, alSym("neg1")) && pairp(kf)) {
		return []any{[]any{alSym("csinv"), d, alTail(kf), 31, inv}}
	} else if alEq(kf, alSym("zero")) {
		return []any{insT, []any{alSym("csel"), d, d, 31, cc}}
	} else if alEq(kt, alSym("zero")) {
		return []any{insF, []any{alSym("csel"), d, 31, d, cc}}
	} else if alEq(kf, alSym("one")) {
		return []any{insT, []any{alSym("csinc"), d, d, 31, cc}}
	} else if alEq(kt, alSym("one")) {
		return []any{insF, []any{alSym("csinc"), d, d, 31, inv}}
	} else if alEq(kf, alSym("neg1")) {
		return []any{insT, []any{alSym("csinv"), d, d, 31, cc}}
	} else if alEq(kt, alSym("neg1")) {
		return []any{insF, []any{alSym("csinv"), d, d, 31, inv}}
	} else if pairp(kf) {
		if (!(alTail(kf) == d)) {
			return []any{insT, []any{alSym("csel"), d, d, alTail(kf), cc}}
		} else if alTruthy(x16Dead) {
			return []any{xaBeA64PeepCselRetgt(insT, 16), []any{alSym("csel"), d, 16, alTail(kf), cc}}
		} else {
			return nil
		}
	} else if pairp(kt) {
		if (!(alTail(kt) == d)) {
			return []any{insF, []any{alSym("csel"), d, alTail(kt), d, cc}}
		} else if alTruthy(x16Dead) {
			return []any{xaBeA64PeepCselRetgt(insF, 16), []any{alSym("csel"), d, alTail(kt), 16, cc}}
		} else {
			return nil
		}
	} else if alTruthy(x16Dead) {
		return []any{xaBeA64PeepCselRetgt(insT, 16), insF, []any{alSym("csel"), d, 16, d, cc}}
	} else {
		return nil
	}
}

// Fold zero-scratch skip-1 conditional updates and full 4/5-instruction non-faulting diamonds (`bcond`, `cbz`/`cbnz`,
// `tbz`/`tbnz`) into branchless `csel`/`csinc`/`csinv`/`cset` sequences while strictly preserving NZCV, `x16` hygiene, and refcounts.
// local
func xaBeA64PeepFoldSelectEx(br any, r1 any, tgt any, refM any, backM any, flagM any, x16OkP any) any {
	op := alHead(br)
	if (r1 == nil) {
		return nil
	} else if (alEq(op, alSym("bcond")) && alTruthy(xaBeA64PeepLeadingLblP(alTail(r1), tgt))) {
		sel0 := xaBeA64PeepBranchSelect(br, r1, tgt)
		if (sel0 == nil) {
			return nil
		} else {
			return alCons([]any{sel0}, alTail(r1))
		}
	} else if (alTruthy(xaBeA64PeepLocalLblP(tgt)) &&
		alEqual(alGet(refM, tgt), 1) &&
		(!(alHas(backM, tgt))) &&
		pairp(alTail(r1)) &&
		alEq(alHead(alHead(alTail(r1))), alSym("b")) &&
		pairp(alTail(alTail(r1))) &&
		alEq(alHead(alHead(alTail(alTail(r1)))), alSym("lbl")) &&
		alEqual(nth(1, alHead(alTail(alTail(r1)))), tgt) &&
		pairp(alTail(alTail(alTail(r1))))) {
		insF := alHead(r1)
		lj := nth(1, alHead(alTail(r1)))
		r3 := alTail(alTail(alTail(r1)))
		insT := alHead(r3)
		tail := alTail(r3)
		if (alEqual(tgt, lj) || (!(alTruthy(xaBeA64PeepLeadingLblP(tail, lj))))) {
			return nil
		} else {
			d := xaBeA64PeepCselOpDst(insF)
			if ((d < 0) || (!(xaBeA64PeepCselOpDst(insT) == d))) {
				return nil
			} else {
				condOk := func() any {
					if alEq(op, alSym("bcond")) {
						if (xaBeA64CcCode(nth(1, br)) < 14) {
							return alCons(nil, nth(1, br))
						} else {
							return nil
						}
					} else if (alEq(op, alSym("cbz")) || alEq(op, alSym("cbnz"))) {
						r := nth(1, br)
						if ((r >= 0) && (r <= 28) && (!(r == 16)) && alTruthy(xaBeA64PeepFlagsDeadNextP(tail, flagM, 16))) {
							return alCons([]any{alSym("cmp-i"), r, 0}, func() any { if alEq(op, alSym("cbz")) { return "eq" }; return "ne" }())
						} else {
							return nil
						}
					} else if (alEq(op, alSym("tbz")) || alEq(op, alSym("tbnz"))) {
						r := nth(1, br)
						bit := nth(2, br)
						if ((r >= 0) &&
							(r <= 28) &&
							(!(r == 16)) &&
							(bit >= 0) &&
							(bit <= 63) &&
							alTruthy(xaBeA64PeepFlagsDeadNextP(tail, flagM, 16))) {
							return alCons([]any{alSym("tst-bm"), r, (alWrap((64 - bit)) & 63), 0}, func() any { if alEq(op, alSym("tbz")) { return "eq" }; return "ne" }())
						} else {
							return nil
						}
					} else {
						return nil
					}
				}()
				if (condOk == nil) {
					return nil
				} else {
					preCmp := alHead(condOk)
					cc := alTail(condOk)
					x16Dead := xaBeA64PeepX16DeadTailP(tail, x16OkP, 12)
					seq := xaBeA64PeepCselPair(d, insT, insF, cc, x16Dead)
					if (seq == nil) {
						return nil
					} else {
						return alCons(func() any { if (preCmp == nil) { return seq }; return alCons(preCmp, seq) }(), tail)
					}
				}
			}
		}
	} else {
		return nil
	}
}

// Replace a branch over one register-only assignment with the corresponding conditional select.
// The fallthrough assignment is not an independent entry point; the join label and NZCV stay intact.
func xaBeA64PeepBranchSelect(br any, rest any, tgt any) any {
	if (alEq(alHead(br), alSym("bcond")) &&
		pairp(rest) &&
		alTruthy(xaBeA64PeepLeadingLblP(alTail(rest), tgt)) &&
		(xaBeA64CcCode(nth(1, br)) < 14)) {
		ins := alHead(rest)
		op := alHead(ins)
		d := nth(1, ins)
		s := nth(2, ins)
		cc := nth(1, br)
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("mov-rr"), alSym("neg-r"), alSym("mvn-r"), alSym("add-i"):
			if ((d < 31) && (s < 31) && ((!(alEq(op, alSym("add-i")))) || alEqual(nth(3, ins), 1))) {
				return []any{
					func() any {
						__xar_case_k_2 := op
						switch __xar_case_k_2 {
						case alSym("mov-rr"):
							return alSym("csel")
						case alSym("neg-r"):
							return alSym("csneg")
						case alSym("mvn-r"):
							return alSym("csinv")
						default:
							return alSym("csinc")
						}
					}(),
					d,
					d,
					s,
					cc,
				}
			} else {
				return nil
			}
		case alSym("movn"), alSym("movz"):
			if ((d < 31) && (nth(3, ins) == 0) && ((s == 0) || (alEq(op, alSym("movz")) && (s == 1)))) {
				return []any{
					func() any {
						if alEq(op, alSym("movn")) {
							return alSym("csinv")
						} else if (s == 1) {
							return alSym("csinc")
						} else {
							return alSym("csel")
						}
					}(),
					d,
					d,
					31,
					cc,
				}
			} else {
				return nil
			}
		default:
			return nil
		}
	} else {
		return nil
	}
}

// Exact key-value intersection of two association lists `a1` and `a2`.
func xaBeA64PeepAlIsect(a1 any, a2 any, acc any) any {
	if ((a1 == nil) || (a2 == nil)) {
		return acc
	} else {
		p := alHead(a1)
		hit := xaBeA64PeepAlGet(alHead(p), a2)
		if ((!(hit == nil)) && alEqual(hit, alTail(p))) {
			return xaBeA64PeepAlIsect(alTail(a1), a2, alCons(p, acc))
		} else {
			return xaBeA64PeepAlIsect(alTail(a1), a2, acc)
		}
	}
}

// Intersect two constant-fact alists `(reg . int|'nz)`, preserving exact constants and joining distinct non-zero facts to `'nz`.
func xaBeA64PeepConstIsect(c1 any, c2 any, acc any) any {
	if ((c1 == nil) || (c2 == nil)) {
		return acc
	} else {
		p := alHead(c1)
		k := alHead(p)
		v1 := alTail(p)
		v2 := xaBeA64PeepAlGet(k, c2)
		if (v2 == nil) {
			return xaBeA64PeepConstIsect(alTail(c1), c2, acc)
		} else if alEqual(v1, v2) {
			return xaBeA64PeepConstIsect(alTail(c1), c2, alCons(p, acc))
		} else if ((alEq(v1, alSym("nz")) || (numberp(v1) && (!(v1 == 0)))) &&
			(alEq(v2, alSym("nz")) || (numberp(v2) && (!(v2 == 0))))) {
			return xaBeA64PeepConstIsect(alTail(c1), c2, alCons(alCons(k, alSym("nz")), acc))
		} else {
			return xaBeA64PeepConstIsect(alTail(c1), c2, acc)
		}
	}
}

// Read-only key presence check for single-key alists (`const-m`, `tag-m`).
func xaBeA64PeepAlHasKeyP(k any, al any) any {
	if (al == nil) {
		return nil
	} else if (alHead(alHead(al)) == k) {
		return true
	} else {
		return xaBeA64PeepAlHasKeyP(k, alTail(al))
	}
}

// Tail-recursive single-key filter for `const-m`/`tag-m`.
func xaBeA64PeepAlDelKeyLoop(k any, al any, acc any) any {
	if (al == nil) {
		return acc
	} else {
		p := alHead(al)
		if (alHead(p) == k) {
			return xaBeA64PeepAlDelKeyLoop(k, alTail(al), acc)
		} else {
			return xaBeA64PeepAlDelKeyLoop(k, alTail(al), alCons(p, acc))
		}
	}
}

// Remove key `k` from a single-key alist without allocating when `k` is absent.
func xaBeA64PeepAlDelKey(k any, al any) any {
	if ((al == nil) || (!(alTruthy(xaBeA64PeepAlHasKeyP(k, al))))) {
		return al
	} else {
		return xaBeA64PeepAlDelKeyLoop(k, al, nil)
	}
}

// Kill GPR `d` from `(const-m . tag-m)` pair `kt`.
func xaBeA64PeepKtKill(d any, kt any) any {
	if ((d >= 31) || ((alHead(kt) == nil) && (alTail(kt) == nil))) {
		return kt
	} else {
		return alCons(xaBeA64PeepAlDelKey(d, alHead(kt)), xaBeA64PeepAlDelKey(d, alTail(kt)))
	}
}

// Kill `d` and optionally bind `(d . cval)` in `const-m` and `(d . tval)` in `tag-m`.
func xaBeA64PeepKtSet(d any, cval any, tval any, kt any) any {
	if (d >= 31) {
		return kt
	} else {
		c0 := xaBeA64PeepAlDelKey(d, alHead(kt))
		t0 := xaBeA64PeepAlDelKey(d, alTail(kt))
		c1 := func() any { if (cval == nil) { return c0 }; return alCons(alCons(d, cval), c0) }()
		t1 := func() any { if (tval == nil) { return t0 }; return alCons(alCons(d, tval), t0) }()
		return alCons(c1, t1)
	}
}

// Filter `tag-m` across a call (`bl`): callee-saved `x19..x25` preserve their low 3 tag bits even across copying GC.
func xaBeA64PeepTagKeepCs(tm any, acc any) any {
	if (tm == nil) {
		return acc
	} else {
		p := alHead(tm)
		r := alHead(p)
		if ((r >= 19) && (r <= 25)) {
			return xaBeA64PeepTagKeepCs(alTail(tm), alCons(p, acc))
		} else {
			return xaBeA64PeepTagKeepCs(alTail(tm), acc)
		}
	}
}

// Update `(const-m . tag-m)` across a `bl` call (clearing `const-m` and caller-saved `tag-m`, preserving callee-saved `tag-m`).
func xaBeA64PeepKtBl(kt any) any {
	if (alTail(kt) == nil) {
		return alCons(nil, nil)
	} else {
		return alCons(nil, xaBeA64PeepTagKeepCs(alTail(kt), nil))
	}
}

// Single-pass check returning bitmask of whether `x16` (bit 0) and/or `x17` (bit 1) are upward-exposed after any label in `xs`.
func xaBeA64PeepRegs1617UeLoop(xs any, in16 any, in17 any, ue any) any {
	if ((xs == nil) || (ue == 3)) {
		return ue
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if alEq(op, alSym("lbl")) {
			return xaBeA64PeepRegs1617UeLoop(alTail(xs), ((ue & 1) == 0), ((ue & 2) == 0), ue)
		} else if ((!alTruthy(in16)) && (!alTruthy(in17))) {
			return xaBeA64PeepRegs1617UeLoop(alTail(xs), nil, nil, ue)
		} else if (alEq(op, alSym("bl")) || alEq(op, alSym("ret")) || alEq(op, alSym("brk"))) {
			return xaBeA64PeepRegs1617UeLoop(alTail(xs), nil, nil, ue)
		} else if (alEq(op, alSym("b")) ||
			alEq(op, alSym("b-far")) ||
			alEq(op, alSym("bcond")) ||
			alEq(op, alSym("bcond-far")) ||
			alEq(op, alSym("stp-pre")) ||
			alEq(op, alSym("ldp-post")) ||
			alEq(op, alSym("nop"))) {
			return xaBeA64PeepRegs1617UeLoop(alTail(xs), in16, in17, ue)
		} else if (alEq(op, alSym("cbz")) ||
			alEq(op, alSym("cbnz")) ||
			alEq(op, alSym("cbz-far")) ||
			alEq(op, alSym("cbnz-far")) ||
			alEq(op, alSym("tbz")) ||
			alEq(op, alSym("tbnz")) ||
			alEq(op, alSym("tbz-far")) ||
			alEq(op, alSym("tbnz-far"))) {
			r := alHead(alTail(ins))
			u16 := alAnd(in16, func() any { return alEqual(r, 16) })
			u17 := alAnd(in17, func() any { return alEqual(r, 17) })
			ue1 := (ue | (func() any { if alTruthy(u16) { return 1 }; return 0 }() | func() any { if alTruthy(u17) { return 2 }; return 0 }()))
			return xaBeA64PeepRegs1617UeLoop(
				alTail(xs),
				alAnd(in16, func() any { return (!alTruthy(u16)) }),
				alAnd(in17, func() any { return (!alTruthy(u17)) }),
				ue1,
			)
		} else {
			n16 := func() any {
				if (!alTruthy(in16)) {
					return nil
				} else if alTruthy(xaBeA64PeepKillsGprP(ins, 16)) {
					return nil
				} else if alTruthy(xaBeA64PeepNotReadsGprP(ins, 16)) {
					return true
				} else {
					return alSym("ue")
				}
			}()
			n17 := func() any {
				if (!alTruthy(in17)) {
					return nil
				} else if alTruthy(xaBeA64PeepKillsGprP(ins, 17)) {
					return nil
				} else if alTruthy(xaBeA64PeepNotReadsGprP(ins, 17)) {
					return true
				} else {
					return alSym("ue")
				}
			}()
			ue1 := (ue | (func() any { if alEq(n16, alSym("ue")) { return 1 }; return 0 }() | func() any { if alEq(n17, alSym("ue")) { return 2 }; return 0 }()))
			return xaBeA64PeepRegs1617UeLoop(alTail(xs), alEq(n16, true), alEq(n17, true), ue1)
		}
	}
}

// Check whether GPR `reg` (`16` or `17`) is ever upward-exposed (read before written) after any label in `xs`.
func xaBeA64PeepRegUeP(xs any, reg any, inBlk any) any {
	if (xs == nil) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if alEq(op, alSym("lbl")) {
			return xaBeA64PeepRegUeP(alTail(xs), reg, true)
		} else if (!alTruthy(inBlk)) {
			return xaBeA64PeepRegUeP(alTail(xs), reg, nil)
		} else if (alTruthy(xaBeA64PeepKillsGprP(ins, reg)) ||
			alEq(op, alSym("bl")) ||
			alEq(op, alSym("ret")) ||
			alEq(op, alSym("brk"))) {
			return xaBeA64PeepRegUeP(alTail(xs), reg, nil)
		} else if (alEq(op, alSym("b")) ||
			alEq(op, alSym("b-far")) ||
			alEq(op, alSym("bcond")) ||
			alEq(op, alSym("bcond-far")) ||
			alEq(op, alSym("stp-pre")) ||
			alEq(op, alSym("ldp-post")) ||
			alEq(op, alSym("nop"))) {
			return xaBeA64PeepRegUeP(alTail(xs), reg, inBlk)
		} else if (alEq(op, alSym("cbz")) ||
			alEq(op, alSym("cbnz")) ||
			alEq(op, alSym("cbz-far")) ||
			alEq(op, alSym("cbnz-far")) ||
			alEq(op, alSym("tbz")) ||
			alEq(op, alSym("tbnz")) ||
			alEq(op, alSym("tbz-far")) ||
			alEq(op, alSym("tbnz-far"))) {
			if alEqual(nth(1, ins), reg) {
				return true
			} else {
				return xaBeA64PeepRegUeP(alTail(xs), reg, inBlk)
			}
		} else if alTruthy(xaBeA64PeepNotReadsGprP(ins, reg)) {
			return xaBeA64PeepRegUeP(alTail(xs), reg, inBlk)
		} else {
			return true
		}
	}
}

// Check whether `x16` is ever upward-exposed (read before written) after any label in `xs`.
func xaBeA64PeepX16UeP(xs any, inBlk any) any {
	return xaBeA64PeepRegUeP(xs, 16, inBlk)
}

// Prove `x16` is dead in straight-line `tail` (assuming `x16-ok-p` proves `x16` is never upward-exposed at any label).
func xaBeA64PeepX16DeadTailP(xs any, x16OkP any, fuel any) any {
	if (!alTruthy(x16OkP)) {
		return nil
	} else if ((xs == nil) || (fuel <= 0)) {
		return nil
	} else {
		ins := alHead(xs)
		op := alHead(ins)
		if (alTruthy(xaBeA64PeepKillsGprP(ins, 16)) ||
			alEq(op, alSym("lbl")) ||
			alEq(op, alSym("b")) ||
			alEq(op, alSym("b-far")) ||
			alEq(op, alSym("bl")) ||
			alEq(op, alSym("ret")) ||
			alEq(op, alSym("brk"))) {
			return true
		} else if (alEq(op, alSym("bcond")) ||
			alEq(op, alSym("bcond-far")) ||
			alEq(op, alSym("stp-pre")) ||
			alEq(op, alSym("ldp-post")) ||
			alEq(op, alSym("nop"))) {
			return xaBeA64PeepX16DeadTailP(alTail(xs), x16OkP, alWrap((fuel - 1)))
		} else if (alEq(op, alSym("cbz")) ||
			alEq(op, alSym("cbnz")) ||
			alEq(op, alSym("cbz-far")) ||
			alEq(op, alSym("cbnz-far")) ||
			alEq(op, alSym("tbz")) ||
			alEq(op, alSym("tbnz")) ||
			alEq(op, alSym("tbz-far")) ||
			alEq(op, alSym("tbnz-far"))) {
			if alEqual(nth(1, ins), 16) {
				return nil
			} else {
				return xaBeA64PeepX16DeadTailP(alTail(xs), x16OkP, alWrap((fuel - 1)))
			}
		} else if alTruthy(xaBeA64PeepNotReadsGprP(ins, 16)) {
			return xaBeA64PeepX16DeadTailP(alTail(xs), x16OkP, alWrap((fuel - 1)))
		} else {
			return nil
		}
	}
}

// Statically evaluate `cmp c, imm` (`0 <= imm <= 4095`, signed fixnum `c`) under ARMv8 condition `cc`; returns `'t`, `'f`, or `'unk`.
func xaBeA64PeepEvalCmpCc(cc any, c any, imm any) any {
	if (alEqual(cc, "eq") || alEqual(cc, "e")) {
		if (c == imm) {
			return true
		} else {
			return alSym("f")
		}
	} else if alEqual(cc, "ne") {
		if (!(c == imm)) {
			return true
		} else {
			return alSym("f")
		}
	} else if (alEqual(cc, "lt") || alEqual(cc, "l")) {
		if (c < imm) {
			return true
		} else {
			return alSym("f")
		}
	} else if alEqual(cc, "ge") {
		if (c >= imm) {
			return true
		} else {
			return alSym("f")
		}
	} else if alEqual(cc, "le") {
		if (c <= imm) {
			return true
		} else {
			return alSym("f")
		}
	} else if (alEqual(cc, "gt") || alEqual(cc, "g")) {
		if (c > imm) {
			return true
		} else {
			return alSym("f")
		}
	} else if (alEqual(cc, "cc") || alEqual(cc, "lo") || alEqual(cc, "b")) {
		if ((c >= 0) && (c < imm)) {
			return true
		} else {
			return alSym("f")
		}
	} else if (alEqual(cc, "cs") || alEqual(cc, "hs") || alEqual(cc, "ae")) {
		if ((c < 0) || (c >= imm)) {
			return true
		} else {
			return alSym("f")
		}
	} else if (alEqual(cc, "ls") || alEqual(cc, "be")) {
		if ((c >= 0) && (c <= imm)) {
			return true
		} else {
			return alSym("f")
		}
	} else if (alEqual(cc, "hi") || alEqual(cc, "a")) {
		if ((c < 0) || (c > imm)) {
			return true
		} else {
			return alSym("f")
		}
	} else {
		return alSym("unk")
	}
}

// Skip an optional `(b L_out)` before leading `(lbl L_out)` so un-inverted `b.le L_in; b L_out; L_out:` matches range fusion.
func xaBeA64PeepRangeSkipB(tail any, lOut any) any {
	if (pairp(tail) &&
		alEq(alHead(alHead(tail)), alSym("b")) &&
		alEqual(nth(1, alHead(tail)), lOut) &&
		alTruthy(xaBeA64PeepLeadingLblP(alTail(tail), lOut))) {
		return alTail(tail)
	} else {
		return tail
	}
}

// Try signed range-check fusion on `(cmp-i r lo)` + `r1` with active `copy-m` substitution on the second compare
// (handling direct `b.lt L_out`, un-inverted `b.ge L_mid; b L_out; L_mid:`, closed `[lo, hi]`, and half-open `[lo, hi)`):
// 1) `cmp r, lo; b.lt L_out; cmp r, hi; b.le L_in; [b L_out]; L_out:` -> `sub x16, r, lo; cmp x16, hi-lo; b.ls L_in`
// 2) `cmp r, lo; b.lt L_out; cmp r, hi; b.gt L_out`                   -> `sub x16, r, lo; cmp x16, hi-lo; b.hi L_out`
// 3) `cmp r, lo; b.lt L_out; cmp r, hi; b.lt L_in; [b L_out]; L_out:` -> `sub x16, r, lo; cmp x16, hi-lo; b.cc L_in`
// 4) `cmp r, lo; b.lt L_out; cmp r, hi; b.ge L_out`                   -> `sub x16, r, lo; cmp x16, hi-lo; b.cs L_out`
// Valid for all 64-bit signed `r` when `0 <= lo <= hi <= 4095` (`lo < hi` for half-open), NZCV flags and `x16` are dead.
// local
func xaBeA64PeepFoldRangeCm(r any, lo any, r1 any, refM any, flagM any, x16OkP any, copyM any) any {
	if ((!alTruthy(x16OkP)) ||
		(r < 0) ||
		(r > 28) ||
		(r == 16) ||
		(lo < 0) ||
		(lo > 4095) ||
		(!(pairp(r1) && pairp(alTail(r1)) && pairp(alTail(alTail(r1)))))) {
		return nil
	} else {
		b1 := alHead(r1)
		s1 := func() any {
			if (alEq(alHead(b1), alSym("bcond")) && (alEqual(nth(1, b1), "lt") || alEqual(nth(1, b1), "l"))) {
				return alCons(nth(2, b1), alTail(r1))
			} else if (alEq(alHead(b1), alSym("bcond")) &&
				alEqual(nth(1, b1), "ge") &&
				alEq(alHead(nth(1, r1)), alSym("b")) &&
				alEq(alHead(nth(2, r1)), alSym("lbl")) &&
				alEqual(nth(1, nth(2, r1)), nth(2, b1)) &&
				alEqual(alGet(refM, nth(2, b1)), 1)) {
				return alCons(nth(1, nth(1, r1)), alTail(alTail(alTail(r1))))
			} else {
				return nil
			}
		}()
		if ((s1 == nil) || (!(pairp(alTail(s1)) && pairp(alTail(alTail(s1)))))) {
			return nil
		} else {
			lOut := alHead(s1)
			after1 := alTail(s1)
			c2 := alHead(after1)
			b2 := nth(1, after1)
			tail0 := alTail(alTail(after1))
			if (alEq(alHead(c2), alSym("cmp-i")) &&
				(xaBeA64PeepCpReg(nth(1, c2), copyM) == r) &&
				alTruthy(func() any {
					hi := nth(2, c2)
					return ((hi >= lo) && (hi <= 4095))
				}()) &&
				alEq(alHead(b2), alSym("bcond"))) {
				hi := nth(2, c2)
				cc2 := nth(1, b2)
				lTgt := nth(2, b2)
				tail1 := xaBeA64PeepRangeSkipB(tail0, lOut)
				if (alEqual(cc2, "le") &&
					alTruthy(xaBeA64PeepLeadingLblP(tail1, lOut)) &&
					alTruthy(xaBeA64PeepFlagsDeadBothP(tail1, lTgt, flagM)) &&
					alTruthy(xaBeA64PeepX16DeadTailP(tail1, x16OkP, 12))) {
					return alCons([]any{alSym("sub-i"), 16, r, lo}, alCons([]any{alSym("cmp-i"), 16, alWrap((hi - lo))}, alCons([]any{alSym("bcond"), "ls", lTgt}, tail1)))
				} else if ((alEqual(cc2, "gt") || alEqual(cc2, "g")) &&
					alEqual(lTgt, lOut) &&
					alTruthy(xaBeA64PeepFlagsDeadBothP(tail0, lOut, flagM)) &&
					alTruthy(xaBeA64PeepX16DeadTailP(tail0, x16OkP, 12))) {
					return alCons([]any{alSym("sub-i"), 16, r, lo}, alCons([]any{alSym("cmp-i"), 16, alWrap((hi - lo))}, alCons([]any{alSym("bcond"), "hi", lOut}, tail0)))
				} else if ((hi > lo) &&
					(alEqual(cc2, "lt") || alEqual(cc2, "l")) &&
					alTruthy(xaBeA64PeepLeadingLblP(tail1, lOut)) &&
					alTruthy(xaBeA64PeepFlagsDeadBothP(tail1, lTgt, flagM)) &&
					alTruthy(xaBeA64PeepX16DeadTailP(tail1, x16OkP, 12))) {
					return alCons([]any{alSym("sub-i"), 16, r, lo}, alCons([]any{alSym("cmp-i"), 16, alWrap((hi - lo))}, alCons([]any{alSym("bcond"), "cc", lTgt}, tail1)))
				} else if ((hi > lo) &&
					alEqual(cc2, "ge") &&
					alEqual(lTgt, lOut) &&
					alTruthy(xaBeA64PeepFlagsDeadBothP(tail0, lOut, flagM)) &&
					alTruthy(xaBeA64PeepX16DeadTailP(tail0, x16OkP, 12))) {
					return alCons([]any{alSym("sub-i"), 16, r, lo}, alCons([]any{alSym("cmp-i"), 16, alWrap((hi - lo))}, alCons([]any{alSym("bcond"), "cs", lOut}, tail0)))
				} else {
					return nil
				}
			} else {
				return nil
			}
		}
	}
}

// Public wrapper for signed range-check fusion with empty `copy-m`.
func xaBeA64PeepFoldRange(r any, lo any, r1 any, refM any, flagM any, x16OkP any) any {
	return xaBeA64PeepFoldRangeCm(r, lo, r1, refM, flagM, x16OkP, nil)
}

// Record/intersect forward-only incoming edge state `(copy and slot ext const tag csig mvclr)` at local label `tgt`.
// Strip `x16`/`x17` from every register-tracked map to preserve strict intra-block scratch register discipline.
func xaBeA64PeepRecordEdge(tgt any, copyM any, andM any, slotM any, extM any, kt any, cmpSig any, mvclrP any, backM any, edgeM any) any {
	if ((!alTruthy(xaBeA64PeepLocalLblP(tgt))) || alHas(backM, tgt)) {
		return edgeM
	} else {
		cm0 := func() any { if (copyM == nil) { return nil }; return xaBeA64PeepAlDelCopy(17, xaBeA64PeepAlDelCopy(16, copyM, nil), nil) }()
		am0 := func() any { if (andM == nil) { return nil }; return xaBeA64PeepAlDelAnd(17, xaBeA64PeepAlDelAnd(16, andM, nil), nil) }()
		sm0 := func() any { if (slotM == nil) { return nil }; return xaBeA64PeepAlDelSlotReg(17, xaBeA64PeepAlDelSlotReg(16, slotM, nil), nil) }()
		em0 := func() any { if (extM == nil) { return nil }; return xaBeA64PeepAlDelExt(17, xaBeA64PeepAlDelExt(16, extM, nil), nil) }()
		kc0 := xaBeA64PeepAlDelKey(17, xaBeA64PeepAlDelKey(16, alHead(kt)))
		kt0 := xaBeA64PeepAlDelKey(17, xaBeA64PeepAlDelKey(16, alTail(kt)))
		cs0 := xaBeA64PeepCsigKill(17, xaBeA64PeepCsigKill(16, cmpSig))
		if (!(alHas(edgeM, tgt))) {
			return alPut(edgeM, tgt, []any{cm0, am0, sm0, em0, kc0, kt0, cs0, mvclrP})
		} else {
			prev := alGet(edgeM, tgt)
			return alPut(edgeM, tgt, []any{
				xaBeA64PeepAlIsect(nth(0, prev), cm0, nil),
				xaBeA64PeepAlIsect(nth(1, prev), am0, nil),
				xaBeA64PeepAlIsect(nth(2, prev), sm0, nil),
				xaBeA64PeepAlIsect(nth(3, prev), em0, nil),
				xaBeA64PeepConstIsect(nth(4, prev), kc0, nil),
				xaBeA64PeepAlIsect(nth(5, prev), kt0, nil),
				func() any { if alEqual(nth(6, prev), cs0) { return cs0 }; return nil }(),
				alAnd(nth(7, prev), func() any { return mvclrP }),
			})
		}
	}
}

// Derive branch-sensitive `(taken-kt . fall-kt)` for `(bcond cc tgt)` using `cmp-sig` and `and-m`.
func xaBeA64PeepRefineBcond(cc any, cmpSig any, andM any, kt any) any {
	if (cmpSig == nil) {
		return alCons(kt, kt)
	} else {
		ci := nth(0, cmpSig)
		cop := alHead(ci)
		if (alEq(cop, alSym("cmp-i")) && (nth(1, ci) < 31)) {
			r := nth(1, ci)
			imm := nth(2, ci)
			amHit := func() any { if ((imm >= 0) && (imm <= 7) && (!(andM == nil))) { return xaBeA64PeepAlGet(r, andM) }; return nil }()
			tagBase := func() any {
				if (pairp(amHit) &&
					alEq(nth(1, amHit), alSym("and-bm")) &&
					alEqual(nth(2, amHit), 0) &&
					alEqual(nth(3, amHit), 2)) {
					return nth(0, amHit)
				} else {
					return -1
				}
			}()
			eqKt0 := xaBeA64PeepKtSet(r, imm, (imm & 7), kt)
			eqKt := func() any { if (tagBase >= 0) { return xaBeA64PeepKtSet(tagBase, xaBeA64PeepAlGet(tagBase, alHead(eqKt0)), imm, eqKt0) }; return eqKt0 }()
			neKt := func() any { if ((imm == 0) && (xaBeA64PeepAlGet(r, alHead(kt)) == nil)) { return xaBeA64PeepKtSet(r, alSym("nz"), xaBeA64PeepAlGet(r, alTail(kt)), kt) }; return kt }()
			if (alEqual(cc, "eq") || alEqual(cc, "e")) {
				return alCons(eqKt, neKt)
			} else if alEqual(cc, "ne") {
				return alCons(neKt, eqKt)
			} else {
				return alCons(kt, kt)
			}
		} else if (alEq(cop, alSym("tst-bm")) &&
			(nth(1, ci) < 31) &&
			alEqual(nth(2, ci), 0) &&
			alEqual(nth(3, ci), 2)) {
			r := nth(1, ci)
			zKt := xaBeA64PeepKtSet(r, xaBeA64PeepAlGet(r, alHead(kt)), 0, kt)
			if (alEqual(cc, "eq") || alEqual(cc, "e")) {
				return alCons(zKt, kt)
			} else if alEqual(cc, "ne") {
				return alCons(kt, zKt)
			} else {
				return alCons(kt, kt)
			}
		} else {
			return alCons(kt, kt)
		}
	}
}

// Single-pass O(n) forward AArch64 peephole optimizer with forward-edge state intersection (`edge-m`),
// branch-sensitive `const-m`/`tag-m` propagation, static branch folding, signed range-check fusion,
// `[x28+224]` clear tracking, and `fpd-env` x29-derived alias tracking.
// `cfg` is `(vec ref-m flag-m ret1-m back-m sv-m x16-ok-p)`.
func xaBeA64PeepRunR6(xs any, cfg any, safeSlotMin any, fpdEnv any, fpd any, copyM any, andM any, slotM0 any, qslotM0 any, extM any, kt any, cmpSig any, mvclrP any, edgeM any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		ins0 := alHead(xs)
		ins := func() any { if (copyM == nil) { return ins0 }; return xaBeA64PeepCopyProp(ins0, copyM) }()
		r1 := alTail(xs)
		op := alHead(ins)
		fpdHit := alAnd((!(fpd == 0)), func() any { return xaBeA64PeepFpdStoreHitP(ins, fpd) })
		slotM := func() any { if alTruthy(fpdHit) { return nil }; return slotM0 }()
		qslotM := func() any { if alTruthy(fpdHit) { return nil }; return qslotM0 }()
		fpd1 := func() any { if (fpdEnv == nil) { return 0 }; return xaBeA64PeepFpdStep(ins, fpd, fpdEnv, safeSlotMin) }()
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("lbl"):
			lbl := alHead(alTail(ins))
			refM := alVecRef(cfg, 0)
			backM := alVecRef(cfg, 3)
			fallP := ((acc == nil) ||
				(!(alTruthy(func() any {
					__xar_case_k_2 := alHead(alHead(acc))
					switch __xar_case_k_2 {
					case alSym("b"), alSym("b-far"), alSym("ret"), alSym("brk"), alSym("br"):
						return true
					default:
						return nil
					}
				}()))))
			acc1 := xaBeA64PeepTrimAccLbl(acc, lbl)
			if (alTruthy(xaBeA64PeepLocalLblP(lbl)) && (!(alHas(refM, lbl)))) {
				return xaBeA64PeepRunR6(
					r1,
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					kt,
					cmpSig,
					mvclrP,
					edgeM,
					acc1,
				)
			} else if (alTruthy(xaBeA64PeepLocalLblP(lbl)) && (!(alHas(backM, lbl))) && alHas(edgeM, lbl)) {
				ec := alGet(edgeM, lbl)
				cmIn := func() any { if alTruthy(fallP) { return xaBeA64PeepAlIsect(copyM, nth(0, ec), nil) }; return nth(0, ec) }()
				amIn := func() any { if alTruthy(fallP) { return xaBeA64PeepAlIsect(andM, nth(1, ec), nil) }; return nth(1, ec) }()
				smIn := func() any { if alTruthy(fallP) { return xaBeA64PeepAlIsect(slotM, nth(2, ec), nil) }; return nth(2, ec) }()
				emIn := func() any { if alTruthy(fallP) { return xaBeA64PeepAlIsect(extM, nth(3, ec), nil) }; return nth(3, ec) }()
				kcIn := func() any { if alTruthy(fallP) { return xaBeA64PeepConstIsect(alHead(kt), nth(4, ec), nil) }; return nth(4, ec) }()
				ktIn := func() any { if alTruthy(fallP) { return xaBeA64PeepAlIsect(alTail(kt), nth(5, ec), nil) }; return nth(5, ec) }()
				csIn := func() any { if alTruthy(fallP) { return func() any { if alEqual(cmpSig, nth(6, ec)) { return cmpSig }; return nil }() }; return nth(6, ec) }()
				mvIn := func() any { if alTruthy(fallP) { return alAnd(mvclrP, func() any { return nth(7, ec) }) }; return nth(7, ec) }()
				return xaBeA64PeepRunR6(
					r1,
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					cmIn,
					amIn,
					smIn,
					nil,
					emIn,
					alCons(kcIn, ktIn),
					csIn,
					mvIn,
					edgeM,
					alCons(ins, acc1),
				)
			} else {
				return xaBeA64PeepRunR6(
					r1,
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					nil,
					nil,
					nil,
					nil,
					nil,
					alCons(nil, nil),
					nil,
					nil,
					edgeM,
					alCons(ins, acc1),
				)
			}
		case alSym("mov-rr"):
			d := alHead(alTail(ins))
			s := nth(2, ins)
			fmo := func() any {
				if ((d < 31) && (s < 31) && (!(d == 29)) && (!(d == s)) && pairp(r1)) {
					f0 := xaBeA64PeepFoldMovOp(d, s, alHead(r1))
					if (!(f0 == nil)) {
						return f0
					} else {
						return xaBeA64PeepFoldMovMem(d, s, alHead(r1), alTail(r1))
					}
				} else {
					return nil
				}
			}()
			fmc := func() any { if ((fmo == nil) && (d < 31) && (s < 31) && (!(d == 29)) && (!(d == s))) { return xaBeA64PeepFoldMovCmpBr(d, s, r1, alVecRef(cfg, 2)) }; return nil }()
			if alEqual(d, s) {
				return xaBeA64PeepRunR6(
					r1,
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					kt,
					cmpSig,
					mvclrP,
					edgeM,
					acc,
				)
			} else if (!(fmo == nil)) {
				return xaBeA64PeepRunR6(
					alCons(fmo, alTail(r1)),
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					kt,
					cmpSig,
					mvclrP,
					edgeM,
					acc,
				)
			} else if (!(fmc == nil)) {
				return xaBeA64PeepRunR6(
					fmc,
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					kt,
					cmpSig,
					mvclrP,
					edgeM,
					acc,
				)
			} else if ((d < 31) && (!(d == 29)) && pairp(r1) && alTruthy(xaBeA64PeepKillsGprP(alHead(r1), d))) {
				return xaBeA64PeepRunR6(
					r1,
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					kt,
					cmpSig,
					mvclrP,
					edgeM,
					acc,
				)
			} else if ((d < 31) &&
				(s < 31) &&
				(!(copyM == nil)) &&
				alTruthy(func() any {
					c1 := xaBeA64PeepAlGet(d, copyM)
					c2 := xaBeA64PeepAlGet(s, copyM)
					return (((!(c1 == nil)) && (c1 == s)) || ((!(c2 == nil)) && (c2 == d)))
				}())) {
				return xaBeA64PeepRunR6(
					r1,
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					kt,
					cmpSig,
					mvclrP,
					edgeM,
					acc,
				)
			} else if ((d < 31) && (s < 31)) {
				cm1 := alCons(alCons(d, s), func() any { if (copyM == nil) { return nil }; return xaBeA64PeepAlDelCopy(d, copyM, nil) }())
				am1 := func() any { if (andM == nil) { return nil }; return xaBeA64PeepAlDelAnd(d, andM, nil) }()
				fpRef := (s == 29)
				sm1 := func() any {
					if alTruthy(fpRef) {
						return nil
					} else if (slotM == nil) {
						return nil
					} else {
						return xaBeA64PeepAlDelSlotReg(d, slotM, nil)
					}
				}()
				qsm1 := func() any { if alTruthy(fpRef) { return nil }; return qslotM }()
				sext := func() any { if (extM == nil) { return nil }; return xaBeA64PeepAlGet(s, extM) }()
				em0 := func() any { if (extM == nil) { return nil }; return xaBeA64PeepAlDelExt(d, extM, nil) }()
				em1 := func() any { if (sext == nil) { return em0 }; return alCons(alCons(d, sext), em0) }()
				sc := func() any { if (alHead(kt) == nil) { return nil }; return xaBeA64PeepAlGet(s, alHead(kt)) }()
				st := func() any { if (alTail(kt) == nil) { return nil }; return xaBeA64PeepAlGet(s, alTail(kt)) }()
				kt1 := xaBeA64PeepKtSet(d, sc, st, kt)
				cs1 := xaBeA64PeepCsigKill(d, cmpSig)
				return xaBeA64PeepRunR6(
					r1,
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					cm1,
					am1,
					sm1,
					qsm1,
					em1,
					kt1,
					cs1,
					mvclrP,
					edgeM,
					alCons(ins, acc),
				)
			} else {
				return xaBeA64PeepRunR6(
					r1,
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					nil,
					nil,
					nil,
					nil,
					nil,
					alCons(nil, nil),
					nil,
					nil,
					edgeM,
					alCons(ins, acc),
				)
			}
		case alSym("b"):
			tgt := alHead(alTail(ins))
			backM := alVecRef(cfg, 3)
			if alTruthy(xaBeA64PeepLeadingLblP(r1, tgt)) {
				return xaBeA64PeepRunR6(
					r1,
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					kt,
					cmpSig,
					mvclrP,
					edgeM,
					acc,
				)
			} else if (pairp(acc) &&
				alTruthy(func() any {
					op0 := alHead(alHead(acc))
					return alAnd(
						(alEq(op0, alSym("bcond")) ||
							alEq(op0, alSym("cbz")) ||
							alEq(op0, alSym("cbnz")) ||
							alEq(op0, alSym("tbz")) ||
							alEq(op0, alSym("tbnz"))),
						func() any {
							return xaBeA64PeepLeadingLblP(r1, xaBeA64PeepBrTgt(alHead(acc)))
						},
					)
				}())) {
				inv := xaBeA64PeepInvertBr(alHead(acc), tgt)
				em1 := xaBeA64PeepRecordEdge(tgt, copyM, andM, slotM, extM, kt, cmpSig, mvclrP, backM, edgeM)
				if (!(inv == nil)) {
					return xaBeA64PeepRunR6(
						r1,
						cfg,
						safeSlotMin,
						fpdEnv,
						fpd1,
						nil,
						nil,
						nil,
						nil,
						nil,
						alCons(nil, nil),
						nil,
						nil,
						em1,
						alCons(inv, alTail(acc)),
					)
				} else {
					return xaBeA64PeepRunR6(
						r1,
						cfg,
						safeSlotMin,
						fpdEnv,
						fpd1,
						nil,
						nil,
						nil,
						nil,
						nil,
						alCons(nil, nil),
						nil,
						nil,
						em1,
						alCons(ins, acc),
					)
				}
			} else {
				em1 := xaBeA64PeepRecordEdge(tgt, copyM, andM, slotM, extM, kt, cmpSig, mvclrP, backM, edgeM)
				return xaBeA64PeepRunR6(
					r1,
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					nil,
					nil,
					nil,
					nil,
					nil,
					alCons(nil, nil),
					nil,
					nil,
					em1,
					alCons(ins, acc),
				)
			}
		default:
			return xaBeA64PeepRunR6G2(
				cfg,
				safeSlotMin,
				fpdEnv,
				copyM,
				andM,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				acc,
				ins,
				r1,
				op,
				slotM,
				qslotM,
				fpd1,
			)
		}
	}
}

// Dispatch group 2 of `xa-be-a64-peep-run-r6` covering the `bcond cbz cbnz tbz tbnz` arm, split out to
// respect the function size cap; unmatched keys fall through to `xa-be-a64-peep-run-r6-g3`.
// local
func xaBeA64PeepRunR6G2(cfg any, safeSlotMin any, fpdEnv any, copyM any, andM any, extM any, kt any, cmpSig any, mvclrP any, edgeM any, acc any, ins any, r1 any, op any, slotM any, qslotM any, fpd1 any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("bcond"), alSym("cbz"), alSym("cbnz"), alSym("tbz"), alSym("tbnz"):
		tgt := xaBeA64PeepBrTgt(ins)
		refM := alVecRef(cfg, 0)
		flagM := alVecRef(cfg, 1)
		r1s := xaBeA64PeepSkipUnrefLbls(r1, refM)
		backM := alVecRef(cfg, 3)
		selectEx := xaBeA64PeepFoldSelectEx(ins, r1, tgt, refM, backM, flagM, alVecRef(cfg, 5))
		stat := func() any {
			if (alEq(op, alSym("cbz")) || alEq(op, alSym("cbnz"))) {
				cv := func() any { if (alHead(kt) == nil) { return nil }; return xaBeA64PeepAlGet(nth(1, ins), alHead(kt)) }()
				if (cv == nil) {
					return alSym("unk")
				} else if alEqual(cv, 0) {
					if alEq(op, alSym("cbz")) {
						return true
					} else {
						return alSym("f")
					}
				} else {
					if alEq(op, alSym("cbz")) {
						return alSym("f")
					} else {
						return true
					}
				}
			} else if (alEq(op, alSym("tbz")) || alEq(op, alSym("tbnz"))) {
				r := nth(1, ins)
				bit := nth(2, ins)
				cv := func() any { if (alHead(kt) == nil) { return nil }; return xaBeA64PeepAlGet(r, alHead(kt)) }()
				tv := func() any { if ((bit <= 2) && (!(alTail(kt) == nil))) { return xaBeA64PeepAlGet(r, alTail(kt)) }; return nil }()
				if (numberp(cv) && ((bit <= 59) || (bit == 63))) {
					setP := func() any { if (bit == 63) { return (cv < 0) }; return (!((cv & alWrap(alShl(1, bit))) == 0)) }()
					if alEq(op, alSym("tbnz")) {
						if alTruthy(setP) {
							return true
						} else {
							return alSym("f")
						}
					} else if alTruthy(setP) {
						return alSym("f")
					} else {
						return true
					}
				} else if (!(tv == nil)) {
					setP := (!((tv & alWrap(alShl(1, bit))) == 0))
					if alEq(op, alSym("tbnz")) {
						if alTruthy(setP) {
							return true
						} else {
							return alSym("f")
						}
					} else if alTruthy(setP) {
						return alSym("f")
					} else {
						return true
					}
				} else {
					return alSym("unk")
				}
			} else if (alEq(op, alSym("bcond")) && (!(cmpSig == nil)) && alEq(alHead(nth(0, cmpSig)), alSym("cmp-i"))) {
				ci := nth(0, cmpSig)
				r := nth(1, ci)
				imm := nth(2, ci)
				cc := nth(1, ins)
				cv := func() any { if (alHead(kt) == nil) { return nil }; return xaBeA64PeepAlGet(r, alHead(kt)) }()
				tv := func() any { if (alTail(kt) == nil) { return nil }; return xaBeA64PeepAlGet(r, alTail(kt)) }()
				if numberp(cv) {
					return xaBeA64PeepEvalCmpCc(cc, cv, imm)
				} else if (alEq(cv, alSym("nz")) && (imm == 0) && (alEqual(cc, "eq") || alEqual(cc, "e"))) {
					return alSym("f")
				} else if (alEq(cv, alSym("nz")) && (imm == 0) && alEqual(cc, "ne")) {
					return true
				} else if ((!(tv == nil)) && (!((imm & 7) == tv)) && (alEqual(cc, "eq") || alEqual(cc, "e"))) {
					return alSym("f")
				} else if ((!(tv == nil)) && (!((imm & 7) == tv)) && alEqual(cc, "ne")) {
					return true
				} else {
					return alSym("unk")
				}
			} else {
				return alSym("unk")
			}
		}()
		if alEq(stat, alSym("f")) {
			return xaBeA64PeepRunR6(
				r1,
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				acc,
			)
		} else if alEq(stat, true) {
			return xaBeA64PeepRunR6(
				alCons([]any{alSym("b"), tgt}, r1),
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				acc,
			)
		} else if (!(selectEx == nil)) {
			return xaBeA64PeepRunR6(
				xaAppendFast(alHead(selectEx), alTail(selectEx)),
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				acc,
			)
		} else if alTruthy(xaBeA64PeepLeadingLblP(r1, tgt)) {
			return xaBeA64PeepRunR6(
				r1,
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				acc,
			)
		} else if (pairp(r1s) &&
			alEq(alHead(alHead(r1s)), alSym("b")) &&
			alTruthy(xaBeA64PeepLeadingLblP(alTail(r1s), tgt))) {
			tgt2 := nth(1, alHead(r1s))
			inv := xaBeA64PeepInvertBr(ins, tgt2)
			if (!(inv == nil)) {
				if alTruthy(xaBeA64PeepLeadingLblP(alTail(r1s), tgt2)) {
					return xaBeA64PeepRunR6(
						alTail(r1s),
						cfg,
						safeSlotMin,
						fpdEnv,
						fpd1,
						copyM,
						andM,
						slotM,
						qslotM,
						extM,
						kt,
						cmpSig,
						mvclrP,
						edgeM,
						acc,
					)
				} else {
					return xaBeA64PeepRunR6(
						alCons(inv, alTail(r1s)),
						cfg,
						safeSlotMin,
						fpdEnv,
						fpd1,
						copyM,
						andM,
						slotM,
						qslotM,
						extM,
						kt,
						cmpSig,
						mvclrP,
						edgeM,
						acc,
					)
				}
			} else {
				em1 := xaBeA64PeepRecordEdge(tgt, copyM, andM, slotM, extM, kt, cmpSig, mvclrP, backM, edgeM)
				return xaBeA64PeepRunR6(
					r1,
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					kt,
					cmpSig,
					mvclrP,
					em1,
					alCons(ins, acc),
				)
			}
		} else {
			refPr := func() any {
				if alEq(op, alSym("cbz")) {
					r := nth(1, ins)
					return alCons(xaBeA64PeepKtSet(r, 0, 0, kt), func() any { if (xaBeA64PeepAlGet(r, alHead(kt)) == nil) { return xaBeA64PeepKtSet(r, alSym("nz"), xaBeA64PeepAlGet(r, alTail(kt)), kt) }; return kt }())
				} else if alEq(op, alSym("cbnz")) {
					r := nth(1, ins)
					return alCons(func() any { if (xaBeA64PeepAlGet(r, alHead(kt)) == nil) { return xaBeA64PeepKtSet(r, alSym("nz"), xaBeA64PeepAlGet(r, alTail(kt)), kt) }; return kt }(), xaBeA64PeepKtSet(r, 0, 0, kt))
				} else if alEq(op, alSym("bcond")) {
					return xaBeA64PeepRefineBcond(nth(1, ins), cmpSig, andM, kt)
				} else {
					return alCons(kt, kt)
				}
			}()
			em1 := xaBeA64PeepRecordEdge(
				tgt,
				copyM,
				andM,
				slotM,
				extM,
				alHead(refPr),
				cmpSig,
				mvclrP,
				backM,
				edgeM,
			)
			return xaBeA64PeepRunR6(
				r1,
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				alTail(refPr),
				cmpSig,
				mvclrP,
				em1,
				alCons(ins, acc),
			)
		}
	default:
		return xaBeA64PeepRunR6G3(
			cfg,
			safeSlotMin,
			fpdEnv,
			copyM,
			andM,
			extM,
			kt,
			cmpSig,
			mvclrP,
			edgeM,
			acc,
			ins,
			r1,
			op,
			slotM,
			qslotM,
			fpd1,
		)
	}
}

// Dispatch group 3 of `xa-be-a64-peep-run-r6` covering the `cmp-i` through `cmp-r tst-r cmp-r-lsl cmp-r-lsr cmp-r...` arms, split out to
// respect the function size cap; unmatched keys fall through to `xa-be-a64-peep-run-r6-g4`.
// local
func xaBeA64PeepRunR6G3(cfg any, safeSlotMin any, fpdEnv any, copyM any, andM any, extM any, kt any, cmpSig any, mvclrP any, edgeM any, acc any, ins any, r1 any, op any, slotM any, qslotM any, fpd1 any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("cmp-i"):
		r := alHead(alTail(ins))
		imm := nth(2, ins)
		flagM := alVecRef(cfg, 1)
		nextBcond := (pairp(r1) && alEq(alHead(alHead(r1)), alSym("bcond")))
		stBr := func() any {
			if (alTruthy(nextBcond) && (r < 31) && ((!(alHead(kt) == nil)) || (!(alTail(kt) == nil)))) {
				cv := func() any { if (alHead(kt) == nil) { return nil }; return xaBeA64PeepAlGet(r, alHead(kt)) }()
				tv := func() any { if (alTail(kt) == nil) { return nil }; return xaBeA64PeepAlGet(r, alTail(kt)) }()
				if ((!(cv == nil)) || (!(tv == nil))) {
					cc1 := nth(1, alHead(r1))
					raw := func() any {
						if numberp(cv) {
							return xaBeA64PeepEvalCmpCc(cc1, cv, imm)
						} else if (alEq(cv, alSym("nz")) && (imm == 0) && (alEqual(cc1, "eq") || alEqual(cc1, "e"))) {
							return alSym("f")
						} else if (alEq(cv, alSym("nz")) && (imm == 0) && alEqual(cc1, "ne")) {
							return true
						} else if ((!(tv == nil)) && (!((imm & 7) == tv)) && (alEqual(cc1, "eq") || alEqual(cc1, "e"))) {
							return alSym("f")
						} else if ((!(tv == nil)) && (!((imm & 7) == tv)) && alEqual(cc1, "ne")) {
							return true
						} else {
							return alSym("unk")
						}
					}()
					if (alEq(raw, alSym("f")) && alTruthy(xaBeA64PeepFlagsDeadNextP(alTail(r1), flagM, 16))) {
						return alSym("f")
					} else if (alEq(raw, true) &&
						alTruthy(func() any {
							btgt := nth(2, alHead(r1))
							return ((!alTruthy(xaBeA64PeepLocalLblP(btgt))) || alHas(flagM, btgt))
						}())) {
						return true
					} else {
						return alSym("unk")
					}
				} else {
					return alSym("unk")
				}
			} else {
				return alSym("unk")
			}
		}()
		rng := func() any { if (alTruthy(nextBcond) && alEq(stBr, alSym("unk"))) { return xaBeA64PeepFoldRangeCm(r, imm, r1, alVecRef(cfg, 0), flagM, alVecRef(cfg, 5), copyM) }; return nil }()
		if alEq(stBr, alSym("f")) {
			return xaBeA64PeepRunR6(
				alTail(r1),
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				acc,
			)
		} else if alEq(stBr, true) {
			return xaBeA64PeepRunR6(
				alCons([]any{alSym("b"), nth(2, alHead(r1))}, alTail(r1)),
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				acc,
			)
		} else if (!(rng == nil)) {
			return xaBeA64PeepRunR6(
				rng,
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				acc,
			)
		} else if (alEqual(imm, 0) &&
			(r < 31) &&
			pairp(r1) &&
			alEq(alHead(alHead(r1)), alSym("bcond")) &&
			alTruthy(func() any {
				cc1 := nth(1, alHead(r1))
				return (alEqual(cc1, "eq") ||
					alEqual(cc1, "e") ||
					alEqual(cc1, "ne") ||
					alEqual(cc1, "lt") ||
					alEqual(cc1, "l") ||
					alEqual(cc1, "ge") ||
					alEqual(cc1, "ls") ||
					alEqual(cc1, "be") ||
					alEqual(cc1, "hi") ||
					alEqual(cc1, "a") ||
					alEqual(cc1, "cc") ||
					alEqual(cc1, "lo") ||
					alEqual(cc1, "b") ||
					alEqual(cc1, "cs") ||
					alEqual(cc1, "hs") ||
					alEqual(cc1, "ae"))
			}())) {
			cc1 := nth(1, alHead(r1))
			tgt1 := nth(2, alHead(r1))
			if (alEqual(cc1, "cc") || alEqual(cc1, "lo") || alEqual(cc1, "b")) {
				if alTruthy(xaBeA64PeepFlagsDeadNextP(alTail(r1), flagM, 16)) {
					return xaBeA64PeepRunR6(
						alTail(r1),
						cfg,
						safeSlotMin,
						fpdEnv,
						fpd1,
						copyM,
						andM,
						slotM,
						qslotM,
						extM,
						kt,
						cmpSig,
						mvclrP,
						edgeM,
						acc,
					)
				} else {
					return xaBeA64PeepRunR6(
						r1,
						cfg,
						safeSlotMin,
						fpdEnv,
						fpd1,
						copyM,
						andM,
						slotM,
						qslotM,
						extM,
						kt,
						[]any{ins, r, -1},
						mvclrP,
						edgeM,
						alCons(ins, acc),
					)
				}
			} else if (alEqual(cc1, "cs") || alEqual(cc1, "hs") || alEqual(cc1, "ae")) {
				if ((!alTruthy(xaBeA64PeepLocalLblP(tgt1))) || alHas(flagM, tgt1)) {
					return xaBeA64PeepRunR6(
						alCons([]any{alSym("b"), tgt1}, alTail(r1)),
						cfg,
						safeSlotMin,
						fpdEnv,
						fpd1,
						copyM,
						andM,
						slotM,
						qslotM,
						extM,
						kt,
						cmpSig,
						mvclrP,
						edgeM,
						acc,
					)
				} else {
					return xaBeA64PeepRunR6(
						r1,
						cfg,
						safeSlotMin,
						fpdEnv,
						fpd1,
						copyM,
						andM,
						slotM,
						qslotM,
						extM,
						kt,
						[]any{ins, r, -1},
						mvclrP,
						edgeM,
						alCons(ins, acc),
					)
				}
			} else if alTruthy(xaBeA64PeepFlagsDeadBothP(alTail(r1), tgt1, flagM)) {
				br1 := func() any {
					if (alEqual(cc1, "eq") || alEqual(cc1, "e") || alEqual(cc1, "ls") || alEqual(cc1, "be")) {
						return []any{alSym("cbz"), r, tgt1}
					} else if (alEqual(cc1, "ne") || alEqual(cc1, "hi") || alEqual(cc1, "a")) {
						return []any{alSym("cbnz"), r, tgt1}
					} else if (alEqual(cc1, "lt") || alEqual(cc1, "l")) {
						return []any{alSym("tbnz"), r, 63, tgt1}
					} else {
						return []any{alSym("tbz"), r, 63, tgt1}
					}
				}()
				return xaBeA64PeepRunR6(
					alCons(br1, alTail(r1)),
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					kt,
					cmpSig,
					mvclrP,
					edgeM,
					acc,
				)
			} else {
				return xaBeA64PeepRunR6(
					r1,
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					kt,
					[]any{ins, r, -1},
					mvclrP,
					edgeM,
					alCons(ins, acc),
				)
			}
		} else if ((!(cmpSig == nil)) && alEqual(nth(0, cmpSig), ins)) {
			return xaBeA64PeepRunR6(
				r1,
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				acc,
			)
		} else {
			return xaBeA64PeepRunR6(
				r1,
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				[]any{ins, r, -1},
				mvclrP,
				edgeM,
				alCons(ins, acc),
			)
		}
	case alSym("tst-bm"):
		if (alEqual(nth(3, ins), 0) &&
			(alHead(alTail(ins)) < 31) &&
			pairp(r1) &&
			alEq(alHead(alHead(r1)), alSym("bcond")) &&
			(alEqual(nth(1, alHead(r1)), "eq") || alEqual(nth(1, alHead(r1)), "ne")) &&
			alTruthy(xaBeA64PeepFlagsDeadBothP(alTail(r1), nth(2, alHead(r1)), alVecRef(cfg, 1)))) {
			tb := []any{
				func() any { if alEqual(nth(1, alHead(r1)), "eq") { return alSym("tbz") }; return alSym("tbnz") }(),
				nth(1, ins),
				(alWrap((64 - nth(2, ins))) & 63),
				nth(2, alHead(r1)),
			}
			return xaBeA64PeepRunR6(
				alCons(tb, alTail(r1)),
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				acc,
			)
		} else if ((!(cmpSig == nil)) && alEqual(nth(0, cmpSig), ins)) {
			return xaBeA64PeepRunR6(
				r1,
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				acc,
			)
		} else {
			return xaBeA64PeepRunR6(
				r1,
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				[]any{ins, nth(1, ins), -1},
				mvclrP,
				edgeM,
				alCons(ins, acc),
			)
		}
	case alSym("cmn-i"), alSym("cmp-i12"), alSym("cmn-i12"), alSym("tst-bm0"):
		if ((!(cmpSig == nil)) && alEqual(nth(0, cmpSig), ins)) {
			return xaBeA64PeepRunR6(
				r1,
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				acc,
			)
		} else {
			return xaBeA64PeepRunR6(
				r1,
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				[]any{ins, nth(1, ins), -1},
				mvclrP,
				edgeM,
				alCons(ins, acc),
			)
		}
	case alSym("cmp-r"), alSym("tst-r"), alSym("cmp-r-lsl"), alSym("cmp-r-lsr"), alSym("cmp-r-asr"), alSym("tst-r-lsl"), alSym("tst-r-lsr"), alSym("tst-r-asr"):
		if ((!(cmpSig == nil)) && alEqual(nth(0, cmpSig), ins)) {
			return xaBeA64PeepRunR6(
				r1,
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				acc,
			)
		} else {
			return xaBeA64PeepRunR6(
				r1,
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				[]any{ins, nth(1, ins), nth(2, ins)},
				mvclrP,
				edgeM,
				alCons(ins, acc),
			)
		}
	default:
		return xaBeA64PeepRunR6G4(
			cfg,
			safeSlotMin,
			fpdEnv,
			copyM,
			andM,
			extM,
			kt,
			cmpSig,
			mvclrP,
			edgeM,
			acc,
			ins,
			r1,
			op,
			slotM,
			qslotM,
			fpd1,
		)
	}
}

// Dispatch group 4 of `xa-be-a64-peep-run-r6` covering the `add-i sub-i` through `ubfm sbfm` arms, split out to
// respect the function size cap; unmatched keys fall through to `xa-be-a64-peep-run-r6-g5`.
// local
func xaBeA64PeepRunR6G4(cfg any, safeSlotMin any, fpdEnv any, copyM any, andM any, extM any, kt any, cmpSig any, mvclrP any, edgeM any, acc any, ins any, r1 any, op any, slotM any, qslotM any, fpd1 any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("add-i"), alSym("sub-i"):
		retgt := xaBeA64PeepTryRetarget(ins, r1)
		if (alEqual(nth(1, ins), nth(2, ins)) && alEqual(nth(3, ins), 0)) {
			return xaBeA64PeepRunR6(
				r1,
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				acc,
			)
		} else if (!(retgt == nil)) {
			return xaBeA64PeepRunR6(
				alCons(retgt, alTail(r1)),
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				acc,
			)
		} else {
			aa := func() any { if pairp(r1) { return xaBeA64PeepFoldAddAdd(ins, alHead(r1)) }; return nil }()
			if alEq(aa, alSym("nop")) {
				return xaBeA64PeepRunR6(
					alTail(r1),
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					kt,
					cmpSig,
					mvclrP,
					edgeM,
					acc,
				)
			} else if (!(aa == nil)) {
				return xaBeA64PeepRunR6(
					alCons(aa, alTail(r1)),
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					kt,
					cmpSig,
					mvclrP,
					edgeM,
					acc,
				)
			} else {
				folded := func() any { if pairp(r1) { return xaBeA64PeepFoldAddLoad(ins, alHead(r1)) }; return nil }()
				if (!(folded == nil)) {
					return xaBeA64PeepRunR6(
						alCons(folded, alTail(r1)),
						cfg,
						safeSlotMin,
						fpdEnv,
						fpd1,
						copyM,
						andM,
						slotM,
						qslotM,
						extM,
						kt,
						cmpSig,
						mvclrP,
						edgeM,
						acc,
					)
				} else {
					d := nth(1, ins)
					rn := nth(2, ins)
					imm := nth(3, ins)
					sig := func() any { if ((d < 31) && (rn < 31) && (!(d == rn)) && (!(rn == 29))) { return []any{rn, op, imm} }; return nil }()
					cur := func() any { if ((sig == nil) || (andM == nil)) { return nil }; return xaBeA64PeepAlGet(d, andM) }()
					if ((!(sig == nil)) && alEqual(cur, sig)) {
						return xaBeA64PeepRunR6(
							r1,
							cfg,
							safeSlotMin,
							fpdEnv,
							fpd1,
							copyM,
							andM,
							slotM,
							qslotM,
							extM,
							kt,
							cmpSig,
							mvclrP,
							edgeM,
							acc,
						)
					} else {
						cm1 := func() any { if ((d < 31) && (!(copyM == nil))) { return xaBeA64PeepAlDelCopy(d, copyM, nil) }; return copyM }()
						am0 := func() any { if ((d < 31) && (!(andM == nil))) { return xaBeA64PeepAlDelAnd(d, andM, nil) }; return andM }()
						am1 := func() any { if (sig == nil) { return am0 }; return alCons(alCons(d, sig), am0) }()
						em1 := func() any { if ((d < 31) && (!(extM == nil))) { return xaBeA64PeepAlDelExt(d, extM, nil) }; return extM }()
						fpRef := alEqual(rn, 29)
						sm1 := func() any {
							if alTruthy(fpRef) {
								return nil
							} else if ((d < 31) && (!(slotM == nil))) {
								return xaBeA64PeepAlDelSlotReg(d, slotM, nil)
							} else {
								return slotM
							}
						}()
						qsm1 := func() any { if alTruthy(fpRef) { return nil }; return qslotM }()
						kt1 := xaBeA64PeepKtKill(d, kt)
						cs1 := xaBeA64PeepCsigKill(d, cmpSig)
						return xaBeA64PeepRunR6(
							r1,
							cfg,
							safeSlotMin,
							fpdEnv,
							fpd1,
							cm1,
							am1,
							sm1,
							qsm1,
							em1,
							kt1,
							cs1,
							mvclrP,
							edgeM,
							alCons(ins, acc),
						)
					}
				}
			}
		}
	case alSym("ubfm"), alSym("sbfm"):
		d := nth(1, ins)
		rn := nth(2, ins)
		immr := nth(3, ins)
		imms := nth(4, ins)
		isLsl := (alEq(op, alSym("ubfm")) && (immr >= 1) && (imms == alWrap((immr - 1))))
		lslK := func() any { if alTruthy(isLsl) { return alWrap((64 - immr)) }; return 0 }()
		retgt := xaBeA64PeepTryRetarget(ins, r1)
		shAlu := func() any { if ((retgt == nil) && pairp(r1)) { return xaBeA64PeepFoldShiftAluEx(ins, alHead(r1), alTail(r1)) }; return nil }()
		if (!(retgt == nil)) {
			return xaBeA64PeepRunR6(
				alCons(retgt, alTail(r1)),
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				acc,
			)
		} else if ((immr == 0) &&
			(d < 31) &&
			(rn < 31) &&
			(!(extM == nil)) &&
			alTruthy(xaBeA64PeepExtRedundantP(xaBeA64PeepAlGet(rn, extM), alEq(op, alSym("sbfm")), imms))) {
			if (d == rn) {
				return xaBeA64PeepRunR6(
					r1,
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					kt,
					cmpSig,
					mvclrP,
					edgeM,
					acc,
				)
			} else {
				return xaBeA64PeepRunR6(
					alCons([]any{alSym("mov-rr"), d, rn}, r1),
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					kt,
					cmpSig,
					mvclrP,
					edgeM,
					acc,
				)
			}
		} else if (alTruthy(isLsl) &&
			(d < 31) &&
			(rn < 31) &&
			pairp(r1) &&
			alEq(alHead(alHead(r1)), alSym("and-bm")) &&
			(nth(1, alHead(r1)) < 31) &&
			alEqual(nth(2, alHead(r1)), d) &&
			(nth(3, alHead(r1)) >= 1) &&
			(nth(4, alHead(r1)) == alWrap((nth(3, alHead(r1)) - 1))) &&
			(alWrap((64 - nth(3, alHead(r1)))) <= lslK)) {
			d2 := nth(1, alHead(r1))
			return xaBeA64PeepRunR6(
				func() any { if alEqual(d2, d) { return alCons(ins, alTail(r1)) }; return alCons(ins, alCons([]any{alSym("mov-rr"), d2, d}, alTail(r1))) }(),
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				acc,
			)
		} else if (alTruthy(isLsl) &&
			(d < 31) &&
			(rn < 31) &&
			pairp(r1) &&
			(alEq(alHead(alHead(r1)), alSym("sbfm")) || alEq(alHead(alHead(r1)), alSym("ubfm"))) &&
			alEqual(nth(1, alHead(r1)), d) &&
			alEqual(nth(2, alHead(r1)), d) &&
			(nth(3, alHead(r1)) >= lslK) &&
			alEqual(nth(4, alHead(r1)), 63)) {
			return xaBeA64PeepRunR6(
				alCons([]any{alHead(alHead(r1)), d, rn, alWrap((nth(3, alHead(r1)) - lslK)), alWrap((63 - lslK))}, alTail(r1)),
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				acc,
			)
		} else if (alEq(op, alSym("sbfm")) &&
			(imms == 63) &&
			(d < 31) &&
			(rn < 31) &&
			pairp(r1) &&
			alEq(alHead(alHead(r1)), alSym("sbfm")) &&
			alEqual(nth(1, alHead(r1)), d) &&
			alEqual(nth(2, alHead(r1)), d) &&
			alEqual(nth(3, alHead(r1)), 0) &&
			(alWrap((immr + nth(4, alHead(r1)))) <= 63)) {
			return xaBeA64PeepRunR6(
				alCons([]any{alSym("sbfm"), d, rn, immr, alWrap((immr + nth(4, alHead(r1))))}, alTail(r1)),
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				acc,
			)
		} else if ((alEq(op, alSym("ubfm")) || alEq(op, alSym("sbfm"))) &&
			(imms == 63) &&
			(d < 31) &&
			(rn < 31) &&
			pairp(r1) &&
			alEq(alHead(alHead(r1)), alSym("and-bm")) &&
			alEqual(nth(1, alHead(r1)), d) &&
			alEqual(nth(2, alHead(r1)), d) &&
			alEqual(nth(3, alHead(r1)), 0) &&
			(alWrap((immr + nth(4, alHead(r1)))) <= 63)) {
			return xaBeA64PeepRunR6(
				alCons([]any{alSym("ubfm"), d, rn, immr, alWrap((immr + nth(4, alHead(r1))))}, alTail(r1)),
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				acc,
			)
		} else if (!(shAlu == nil)) {
			return xaBeA64PeepRunR6(
				alCons(shAlu, alTail(r1)),
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				acc,
			)
		} else {
			cm1 := func() any { if ((d < 31) && (!(copyM == nil))) { return xaBeA64PeepAlDelCopy(d, copyM, nil) }; return copyM }()
			am1 := func() any { if ((d < 31) && (!(andM == nil))) { return xaBeA64PeepAlDelAnd(d, andM, nil) }; return andM }()
			sm1 := func() any { if ((d < 31) && (!(slotM == nil))) { return xaBeA64PeepAlDelSlotReg(d, slotM, nil) }; return slotM }()
			em0 := func() any { if ((d < 31) && (!(extM == nil))) { return xaBeA64PeepAlDelExt(d, extM, nil) }; return extM }()
			em1 := func() any { if ((immr == 0) && (d < 31)) { return alCons(alCons(d, alCons(func() any { if alEq(op, alSym("sbfm")) { return alSym("sext") }; return alSym("zext") }(), imms)), em0) }; return em0 }()
			kt1 := func() any { if (alTruthy(isLsl) && (lslK >= 3)) { return xaBeA64PeepKtSet(d, nil, 0, kt) }; return xaBeA64PeepKtKill(d, kt) }()
			cs1 := xaBeA64PeepCsigKill(d, cmpSig)
			return xaBeA64PeepRunR6(
				r1,
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				cm1,
				am1,
				sm1,
				qslotM,
				em1,
				kt1,
				cs1,
				mvclrP,
				edgeM,
				alCons(ins, acc),
			)
		}
	default:
		return xaBeA64PeepRunR6G5(
			cfg,
			safeSlotMin,
			fpdEnv,
			copyM,
			andM,
			extM,
			kt,
			cmpSig,
			mvclrP,
			edgeM,
			acc,
			ins,
			r1,
			op,
			slotM,
			qslotM,
			fpd1,
		)
	}
}

// Dispatch group 5 of `xa-be-a64-peep-run-r6` covering the `and-bm and-bm0` through `cmp-sp cmp-r-asr63 ccmp-i fcmp-d fcmp-s` arms, split out to
// respect the function size cap; unmatched keys fall through to `xa-be-a64-peep-run-r6-g6`.
// local
func xaBeA64PeepRunR6G5(cfg any, safeSlotMin any, fpdEnv any, copyM any, andM any, extM any, kt any, cmpSig any, mvclrP any, edgeM any, acc any, ins any, r1 any, op any, slotM any, qslotM any, fpd1 any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("and-bm"), alSym("and-bm0"):
		d := nth(1, ins)
		rn := nth(2, ins)
		immr := nth(3, ins)
		imms := nth(4, ins)
		retgt := xaBeA64PeepTryRetarget(ins, r1)
		if (!(retgt == nil)) {
			return xaBeA64PeepRunR6(
				alCons(retgt, alTail(r1)),
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				acc,
			)
		} else if (alEq(op, alSym("and-bm")) &&
			(immr == 0) &&
			(d < 31) &&
			(rn < 31) &&
			(!(extM == nil)) &&
			alTruthy(xaBeA64PeepExtRedundantP(xaBeA64PeepAlGet(rn, extM), nil, imms))) {
			if (d == rn) {
				return xaBeA64PeepRunR6(
					r1,
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					kt,
					cmpSig,
					mvclrP,
					edgeM,
					acc,
				)
			} else {
				return xaBeA64PeepRunR6(
					alCons([]any{alSym("mov-rr"), d, rn}, r1),
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					kt,
					cmpSig,
					mvclrP,
					edgeM,
					acc,
				)
			}
		} else if ((d < 31) && (rn < 31)) {
			sig := []any{rn, op, immr, imms}
			cur := func() any { if (andM == nil) { return nil }; return xaBeA64PeepAlGet(d, andM) }()
			if alEqual(cur, sig) {
				return xaBeA64PeepRunR6(
					r1,
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					kt,
					cmpSig,
					mvclrP,
					edgeM,
					acc,
				)
			} else {
				cm1 := func() any { if (copyM == nil) { return nil }; return xaBeA64PeepAlDelCopy(d, copyM, nil) }()
				am0 := func() any { if (andM == nil) { return nil }; return xaBeA64PeepAlDelAnd(d, andM, nil) }()
				am1 := func() any { if (d == rn) { return am0 }; return alCons(alCons(d, sig), am0) }()
				sm1 := func() any { if (slotM == nil) { return nil }; return xaBeA64PeepAlDelSlotReg(d, slotM, nil) }()
				em0 := func() any { if (extM == nil) { return nil }; return xaBeA64PeepAlDelExt(d, extM, nil) }()
				em1 := func() any { if (alEq(op, alSym("and-bm")) && (immr == 0)) { return alCons(alCons(d, alCons(alSym("zext"), imms)), em0) }; return em0 }()
				rt := func() any { if (alEq(op, alSym("and-bm")) && (immr == 0) && (imms == 2) && (!(alTail(kt) == nil))) { return xaBeA64PeepAlGet(rn, alTail(kt)) }; return nil }()
				kt1 := func() any { if (!(rt == nil)) { return xaBeA64PeepKtSet(d, rt, rt, kt) }; return xaBeA64PeepKtKill(d, kt) }()
				cs1 := xaBeA64PeepCsigKill(d, cmpSig)
				return xaBeA64PeepRunR6(
					r1,
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					cm1,
					am1,
					sm1,
					qslotM,
					em1,
					kt1,
					cs1,
					mvclrP,
					edgeM,
					alCons(ins, acc),
				)
			}
		} else if (d < 31) {
			cm1 := func() any { if (copyM == nil) { return nil }; return xaBeA64PeepAlDelCopy(d, copyM, nil) }()
			am1 := func() any { if (andM == nil) { return nil }; return xaBeA64PeepAlDelAnd(d, andM, nil) }()
			sm1 := func() any { if (slotM == nil) { return nil }; return xaBeA64PeepAlDelSlotReg(d, slotM, nil) }()
			em0 := func() any { if (extM == nil) { return nil }; return xaBeA64PeepAlDelExt(d, extM, nil) }()
			em1 := func() any { if (alEq(op, alSym("and-bm")) && (immr == 0)) { return alCons(alCons(d, alCons(alSym("zext"), imms)), em0) }; return em0 }()
			kt1 := xaBeA64PeepKtKill(d, kt)
			cs1 := xaBeA64PeepCsigKill(d, cmpSig)
			return xaBeA64PeepRunR6(
				r1,
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				cm1,
				am1,
				sm1,
				qslotM,
				em1,
				kt1,
				cs1,
				mvclrP,
				edgeM,
				alCons(ins, acc),
			)
		} else {
			return xaBeA64PeepRunR6(
				r1,
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				alCons(ins, acc),
			)
		}
	case alSym("mul"):
		retgt := xaBeA64PeepTryRetarget(ins, r1)
		ma := func() any { if ((retgt == nil) && pairp(r1)) { return xaBeA64PeepFoldMulAdd(ins, alHead(r1)) }; return nil }()
		if (!(retgt == nil)) {
			return xaBeA64PeepRunR6(
				alCons(retgt, alTail(r1)),
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				acc,
			)
		} else if (!(ma == nil)) {
			return xaBeA64PeepRunR6(
				alCons(ma, alTail(r1)),
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				acc,
			)
		} else {
			d := nth(1, ins)
			cm1 := func() any { if ((d < 31) && (!(copyM == nil))) { return xaBeA64PeepAlDelCopy(d, copyM, nil) }; return copyM }()
			am1 := func() any { if ((d < 31) && (!(andM == nil))) { return xaBeA64PeepAlDelAnd(d, andM, nil) }; return andM }()
			sm1 := func() any { if ((d < 31) && (!(slotM == nil))) { return xaBeA64PeepAlDelSlotReg(d, slotM, nil) }; return slotM }()
			em1 := func() any { if ((d < 31) && (!(extM == nil))) { return xaBeA64PeepAlDelExt(d, extM, nil) }; return extM }()
			kt1 := xaBeA64PeepKtKill(d, kt)
			cs1 := xaBeA64PeepCsigKill(d, cmpSig)
			return xaBeA64PeepRunR6(
				r1,
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				cm1,
				am1,
				sm1,
				qslotM,
				em1,
				kt1,
				cs1,
				mvclrP,
				edgeM,
				alCons(ins, acc),
			)
		}
	case alSym("ldur-x"):
		retgt := xaBeA64PeepTryRetarget(ins, r1)
		if (!(retgt == nil)) {
			return xaBeA64PeepRunR6(
				alCons(retgt, alTail(r1)),
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				acc,
			)
		} else {
			rt := nth(1, ins)
			rn := nth(2, ins)
			off := nth(3, ins)
			if (alEqual(rn, 29) && (rt < 31) && (off < 0) && (off >= safeSlotMin)) {
				cached := func() any { if (slotM == nil) { return nil }; return xaBeA64PeepAlGet(off, slotM) }()
				if ((!(cached == nil)) && (cached == rt)) {
					return xaBeA64PeepRunR6(
						r1,
						cfg,
						safeSlotMin,
						fpdEnv,
						fpd1,
						copyM,
						andM,
						slotM,
						qslotM,
						extM,
						kt,
						cmpSig,
						mvclrP,
						edgeM,
						acc,
					)
				} else if (!(cached == nil)) {
					return xaBeA64PeepRunR6(
						alCons([]any{alSym("mov-rr"), rt, cached}, r1),
						cfg,
						safeSlotMin,
						fpdEnv,
						fpd1,
						copyM,
						andM,
						slotM,
						qslotM,
						extM,
						kt,
						cmpSig,
						mvclrP,
						edgeM,
						acc,
					)
				} else {
					cm1 := func() any { if (copyM == nil) { return nil }; return xaBeA64PeepAlDelCopy(rt, copyM, nil) }()
					am1 := func() any { if (andM == nil) { return nil }; return xaBeA64PeepAlDelAnd(rt, andM, nil) }()
					sm0 := func() any { if (slotM == nil) { return nil }; return xaBeA64PeepAlDelSlotReg(rt, xaBeA64PeepAlDelSlotOff(off, slotM, nil), nil) }()
					sm1 := func() any { if (rt == 29) { return sm0 }; return alCons(alCons(off, rt), sm0) }()
					em1 := func() any { if (extM == nil) { return nil }; return xaBeA64PeepAlDelExt(rt, extM, nil) }()
					kt1 := xaBeA64PeepKtKill(rt, kt)
					cs1 := xaBeA64PeepCsigKill(rt, cmpSig)
					return xaBeA64PeepRunR6(
						r1,
						cfg,
						safeSlotMin,
						fpdEnv,
						fpd1,
						cm1,
						am1,
						sm1,
						qslotM,
						em1,
						kt1,
						cs1,
						mvclrP,
						edgeM,
						alCons(ins, acc),
					)
				}
			} else {
				cm1 := func() any { if ((rt < 31) && (!(copyM == nil))) { return xaBeA64PeepAlDelCopy(rt, copyM, nil) }; return copyM }()
				am1 := func() any { if ((rt < 31) && (!(andM == nil))) { return xaBeA64PeepAlDelAnd(rt, andM, nil) }; return andM }()
				sm1 := func() any { if ((rt < 31) && (!(slotM == nil))) { return xaBeA64PeepAlDelSlotReg(rt, slotM, nil) }; return slotM }()
				em1 := func() any { if ((rt < 31) && (!(extM == nil))) { return xaBeA64PeepAlDelExt(rt, extM, nil) }; return extM }()
				kt1 := xaBeA64PeepKtKill(rt, kt)
				cs1 := xaBeA64PeepCsigKill(rt, cmpSig)
				return xaBeA64PeepRunR6(
					r1,
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					cm1,
					am1,
					sm1,
					qslotM,
					em1,
					kt1,
					cs1,
					mvclrP,
					edgeM,
					alCons(ins, acc),
				)
			}
		}
	case alSym("stur-x"):
		rt := nth(1, ins)
		rn := nth(2, ins)
		off := nth(3, ins)
		if (!(alEqual(rn, 29))) {
			return xaBeA64PeepRunR6(
				r1,
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				nil,
				edgeM,
				alCons(ins, acc),
			)
		} else if ((off < 0) && (off >= safeSlotMin)) {
			cached := func() any { if (slotM == nil) { return nil }; return xaBeA64PeepAlGet(off, slotM) }()
			if ((rt < 31) && (!(cached == nil)) && (cached == rt)) {
				return xaBeA64PeepRunR6(
					r1,
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					kt,
					cmpSig,
					mvclrP,
					edgeM,
					acc,
				)
			} else {
				sm0 := func() any { if (slotM == nil) { return nil }; return xaBeA64PeepAlDelSlotOverlap(off, 8, slotM, nil) }()
				sm1 := func() any { if ((rt < 31) && (!(rt == 29))) { return alCons(alCons(off, rt), sm0) }; return sm0 }()
				return xaBeA64PeepRunR6(
					r1,
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					copyM,
					andM,
					sm1,
					nil,
					extM,
					kt,
					cmpSig,
					mvclrP,
					edgeM,
					alCons(ins, acc),
				)
			}
		} else {
			return xaBeA64PeepRunR6(
				r1,
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				nil,
				nil,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				alCons(ins, acc),
			)
		}
	case alSym("ldur-q"):
		rt := nth(1, ins)
		rn := nth(2, ins)
		off := nth(3, ins)
		if (alEqual(rn, 29) && (off < 0) && (off >= safeSlotMin)) {
			cached := func() any { if (qslotM == nil) { return nil }; return xaBeA64PeepAlGet(off, qslotM) }()
			if ((!(cached == nil)) && (cached == rt)) {
				return xaBeA64PeepRunR6(
					r1,
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					kt,
					cmpSig,
					mvclrP,
					edgeM,
					acc,
				)
			} else if (!(cached == nil)) {
				qsm1 := xaBeA64PeepAlDelSlotReg(rt, qslotM, nil)
				return xaBeA64PeepRunR6(
					r1,
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					copyM,
					andM,
					slotM,
					qsm1,
					extM,
					kt,
					cmpSig,
					mvclrP,
					edgeM,
					alCons([]any{alSym("v-mov"), rt, cached}, acc),
				)
			} else {
				qsm0 := func() any { if (qslotM == nil) { return nil }; return xaBeA64PeepAlDelSlotReg(rt, xaBeA64PeepAlDelSlotOff(off, qslotM, nil), nil) }()
				qsm1 := alCons(alCons(off, rt), qsm0)
				return xaBeA64PeepRunR6(
					r1,
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					copyM,
					andM,
					slotM,
					qsm1,
					extM,
					kt,
					cmpSig,
					mvclrP,
					edgeM,
					alCons(ins, acc),
				)
			}
		} else {
			qsm1 := func() any { if (qslotM == nil) { return nil }; return xaBeA64PeepAlDelSlotReg(rt, qslotM, nil) }()
			return xaBeA64PeepRunR6(
				r1,
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qsm1,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				alCons(ins, acc),
			)
		}
	case alSym("stur-q"):
		rt := nth(1, ins)
		rn := nth(2, ins)
		off := nth(3, ins)
		if (!(alEqual(rn, 29))) {
			return xaBeA64PeepRunR6(
				r1,
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				nil,
				edgeM,
				alCons(ins, acc),
			)
		} else if ((off < 0) && (off >= safeSlotMin)) {
			cached := func() any { if (qslotM == nil) { return nil }; return xaBeA64PeepAlGet(off, qslotM) }()
			if ((!(cached == nil)) && (cached == rt)) {
				return xaBeA64PeepRunR6(
					r1,
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					kt,
					cmpSig,
					mvclrP,
					edgeM,
					acc,
				)
			} else {
				qsm0 := func() any { if (qslotM == nil) { return nil }; return xaBeA64PeepAlDelSlotOverlap(off, 16, qslotM, nil) }()
				qsm1 := alCons(alCons(off, rt), qsm0)
				return xaBeA64PeepRunR6(
					r1,
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					copyM,
					andM,
					nil,
					qsm1,
					extM,
					kt,
					cmpSig,
					mvclrP,
					edgeM,
					alCons(ins, acc),
				)
			}
		} else {
			return xaBeA64PeepRunR6(
				r1,
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				nil,
				nil,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				alCons(ins, acc),
			)
		}
	case alSym("cmp-sp"), alSym("cmp-r-asr63"), alSym("ccmp-i"), alSym("fcmp-d"), alSym("fcmp-s"):
		return xaBeA64PeepRunR6(
			r1,
			cfg,
			safeSlotMin,
			fpdEnv,
			fpd1,
			copyM,
			andM,
			slotM,
			qslotM,
			extM,
			kt,
			nil,
			mvclrP,
			edgeM,
			alCons(ins, acc),
		)
	default:
		return xaBeA64PeepRunR6G6(
			cfg,
			safeSlotMin,
			fpdEnv,
			copyM,
			andM,
			extM,
			kt,
			cmpSig,
			mvclrP,
			edgeM,
			acc,
			ins,
			r1,
			op,
			slotM,
			qslotM,
			fpd1,
		)
	}
}

// Dispatch group 6 of `xa-be-a64-peep-run-r6` covering the `bcond-far cbz-far cbnz-far tbz-far tb...` through `add-r add-r-lsl` arms, split out to
// respect the function size cap; unmatched keys fall through to `xa-be-a64-peep-run-r6-g7`.
// local
func xaBeA64PeepRunR6G6(cfg any, safeSlotMin any, fpdEnv any, copyM any, andM any, extM any, kt any, cmpSig any, mvclrP any, edgeM any, acc any, ins any, r1 any, op any, slotM any, qslotM any, fpd1 any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("bcond-far"), alSym("cbz-far"), alSym("cbnz-far"), alSym("tbz-far"), alSym("tbnz-far"):
		return xaBeA64PeepRunR6(
			r1,
			cfg,
			safeSlotMin,
			fpdEnv,
			fpd1,
			copyM,
			andM,
			slotM,
			qslotM,
			extM,
			kt,
			cmpSig,
			mvclrP,
			edgeM,
			alCons(ins, acc),
		)
	case alSym("ldr-d"), alSym("ldur-d"), alSym("ldr-s"), alSym("ldur-s"), alSym("ldr-q"), alSym("ldr-rd"), alSym("ldr-rs"), alSym("ldr-rq"), alSym("fadd-d"), alSym("fsub-d"), alSym("fmul-d"), alSym("fdiv-d"), alSym("fsqrt-d"), alSym("fmadd-d"), alSym("fmsub-d"), alSym("fcsel-d"), alSym("fmov-dd"), alSym("fmov-dx"), alSym("scvtf-dx"), alSym("fadd-s"), alSym("fsub-s"), alSym("fmul-s"), alSym("fdiv-s"), alSym("fsqrt-s"), alSym("fmadd-s"), alSym("fmsub-s"), alSym("fcvt-ds"), alSym("fcvt-sd"), alSym("fmov-ss"), alSym("fmov-sx"), alSym("fcvt-sh"), alSym("fcvt-hs"), alSym("v-fcvtl-h"), alSym("v-fcvtl2-h"), alSym("v-fcvtn-h"), alSym("v-fcvtn2-h"), alSym("cnt-8b"), alSym("addv-8b"), alSym("v-mov"), alSym("v-fcvtl"), alSym("v-fcvtl2"), alSym("v-sxtl"), alSym("v-addp-d"), alSym("v-faddp-d"), alSym("v-dup-s"), alSym("v-dup-d"), alSym("v-movi0"), alSym("fmov-di"), alSym("v-rev32"), alSym("v-sha1c"), alSym("v-sha1p"), alSym("v-sha1m"), alSym("v-sha1su0"), alSym("v-sha1h"), alSym("v-sha1su1"), alSym("v-sha256h"), alSym("v-sha256h2"), alSym("v-sha256su0"), alSym("v-sha256su1"), alSym("v-smull-h8"), alSym("v-smull2-h8"), alSym("v-smull-s4"), alSym("v-smull2-s4"), alSym("v-addp-s4"), alSym("v-saddlp-s4"):
		qsm1 := func() any { if (qslotM == nil) { return nil }; return xaBeA64PeepAlDelSlotReg(nth(1, ins), qslotM, nil) }()
		return xaBeA64PeepRunR6(
			r1,
			cfg,
			safeSlotMin,
			fpdEnv,
			fpd1,
			copyM,
			andM,
			slotM,
			qsm1,
			extM,
			kt,
			cmpSig,
			mvclrP,
			edgeM,
			alCons(ins, acc),
		)
	case alSym("v-add"), alSym("v-sub"), alSym("v-mul"), alSym("v-mla"), alSym("v-smin"), alSym("v-smax"), alSym("v-cmeq"), alSym("v-cmgt"), alSym("v-fadd"), alSym("v-fsub"), alSym("v-fmul"), alSym("v-fdiv"), alSym("v-fsqrt"), alSym("v-fmla"), alSym("v-fmls"), alSym("v-fcmeq"), alSym("v-fcmgt"), alSym("v-orr"), alSym("v-and"), alSym("v-eor"), alSym("v-bsl"), alSym("v-ushr"), alSym("v-usra"), alSym("v-addv"), alSym("v-sminv"), alSym("v-smaxv"), alSym("v-dup-gpr"), alSym("v-dup-elt"):
		qsm1 := func() any { if (qslotM == nil) { return nil }; return xaBeA64PeepAlDelSlotReg(nth(2, ins), qslotM, nil) }()
		return xaBeA64PeepRunR6(
			r1,
			cfg,
			safeSlotMin,
			fpdEnv,
			fpd1,
			copyM,
			andM,
			slotM,
			qsm1,
			extM,
			kt,
			cmpSig,
			mvclrP,
			edgeM,
			alCons(ins, acc),
		)
	case alSym("ldp-d-off"), alSym("ldp-q-off"):
		qsm0 := func() any { if (qslotM == nil) { return nil }; return xaBeA64PeepAlDelSlotReg(nth(1, ins), qslotM, nil) }()
		qsm1 := func() any { if (qsm0 == nil) { return nil }; return xaBeA64PeepAlDelSlotReg(nth(2, ins), qsm0, nil) }()
		return xaBeA64PeepRunR6(
			r1,
			cfg,
			safeSlotMin,
			fpdEnv,
			fpd1,
			copyM,
			andM,
			slotM,
			qsm1,
			extM,
			kt,
			cmpSig,
			mvclrP,
			edgeM,
			alCons(ins, acc),
		)
	case alSym("ldp-off"):
		r0 := nth(1, ins)
		r2 := nth(2, ins)
		cm0 := func() any { if ((r0 < 31) && (!(copyM == nil))) { return xaBeA64PeepAlDelCopy(r0, copyM, nil) }; return copyM }()
		cm1 := func() any { if ((r2 < 31) && (!(cm0 == nil))) { return xaBeA64PeepAlDelCopy(r2, cm0, nil) }; return cm0 }()
		am0 := func() any { if ((r0 < 31) && (!(andM == nil))) { return xaBeA64PeepAlDelAnd(r0, andM, nil) }; return andM }()
		am1 := func() any { if ((r2 < 31) && (!(am0 == nil))) { return xaBeA64PeepAlDelAnd(r2, am0, nil) }; return am0 }()
		sm0 := func() any { if ((r0 < 31) && (!(slotM == nil))) { return xaBeA64PeepAlDelSlotReg(r0, slotM, nil) }; return slotM }()
		sm1 := func() any { if ((r2 < 31) && (!(sm0 == nil))) { return xaBeA64PeepAlDelSlotReg(r2, sm0, nil) }; return sm0 }()
		em0 := func() any { if ((r0 < 31) && (!(extM == nil))) { return xaBeA64PeepAlDelExt(r0, extM, nil) }; return extM }()
		em1 := func() any { if ((r2 < 31) && (!(em0 == nil))) { return xaBeA64PeepAlDelExt(r2, em0, nil) }; return em0 }()
		kt1 := xaBeA64PeepKtKill(r2, xaBeA64PeepKtKill(r0, kt))
		cs1 := xaBeA64PeepCsigKill(r2, xaBeA64PeepCsigKill(r0, cmpSig))
		return xaBeA64PeepRunR6(
			r1,
			cfg,
			safeSlotMin,
			fpdEnv,
			fpd1,
			cm1,
			am1,
			sm1,
			qslotM,
			em1,
			kt1,
			cs1,
			mvclrP,
			edgeM,
			alCons(ins, acc),
		)
	case alSym("adr-str-x"):
		d := nth(2, ins)
		cm1 := func() any { if ((d < 31) && (!(copyM == nil))) { return xaBeA64PeepAlDelCopy(d, copyM, nil) }; return copyM }()
		am1 := func() any { if ((d < 31) && (!(andM == nil))) { return xaBeA64PeepAlDelAnd(d, andM, nil) }; return andM }()
		sm1 := func() any { if ((d < 31) && (!(slotM == nil))) { return xaBeA64PeepAlDelSlotReg(d, slotM, nil) }; return slotM }()
		em1 := func() any { if ((d < 31) && (!(extM == nil))) { return xaBeA64PeepAlDelExt(d, extM, nil) }; return extM }()
		kt1 := xaBeA64PeepKtKill(d, kt)
		cs1 := xaBeA64PeepCsigKill(d, cmpSig)
		return xaBeA64PeepRunR6(
			r1,
			cfg,
			safeSlotMin,
			fpdEnv,
			fpd1,
			cm1,
			am1,
			sm1,
			qslotM,
			em1,
			kt1,
			cs1,
			nil,
			edgeM,
			alCons(ins, acc),
		)
	case alSym("str-x"):
		rt := nth(1, ins)
		rn := nth(2, ins)
		off := nth(3, ins)
		if (alEqual(rt, 31) && alEqual(rn, 28) && alEqual(off, 224)) {
			if alTruthy(mvclrP) {
				return xaBeA64PeepRunR6(
					r1,
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					kt,
					cmpSig,
					true,
					edgeM,
					acc,
				)
			} else {
				return xaBeA64PeepRunR6(
					r1,
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					kt,
					cmpSig,
					true,
					edgeM,
					alCons(ins, acc),
				)
			}
		} else if alEqual(rn, 29) {
			return xaBeA64PeepRunR6(
				r1,
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				nil,
				nil,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				alCons(ins, acc),
			)
		} else {
			return xaBeA64PeepRunR6(
				r1,
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				nil,
				edgeM,
				alCons(ins, acc),
			)
		}
	case alSym("str-w"), alSym("stur-w"), alSym("str-h"), alSym("stur-h"), alSym("str-b"), alSym("stur-b"), alSym("str-d"), alSym("stur-d"), alSym("str-s"), alSym("stur-s"), alSym("str-q"):
		if (!(alEqual(nth(2, ins), 29))) {
			return xaBeA64PeepRunR6(
				r1,
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				nil,
				edgeM,
				alCons(ins, acc),
			)
		} else {
			return xaBeA64PeepRunR6(
				r1,
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				nil,
				nil,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				alCons(ins, acc),
			)
		}
	case alSym("str-rx"), alSym("str-rw"), alSym("str-rh"), alSym("str-rb"), alSym("str-rd"), alSym("str-rs"), alSym("str-rq"):
		if (alEqual(nth(2, ins), 29) || alEqual(nth(3, ins), 29)) {
			return xaBeA64PeepRunR6(
				r1,
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				nil,
				nil,
				extM,
				kt,
				cmpSig,
				nil,
				edgeM,
				alCons(ins, acc),
			)
		} else {
			return xaBeA64PeepRunR6(
				r1,
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				nil,
				edgeM,
				alCons(ins, acc),
			)
		}
	case alSym("stp-off"), alSym("stp-d-off"), alSym("stp-q-off"):
		if (!(alEqual(nth(3, ins), 29))) {
			return xaBeA64PeepRunR6(
				r1,
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				nil,
				edgeM,
				alCons(ins, acc),
			)
		} else {
			return xaBeA64PeepRunR6(
				r1,
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				nil,
				nil,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				alCons(ins, acc),
			)
		}
	case alSym("movz"), alSym("movn"):
		retgt := xaBeA64PeepTryRetarget(ins, r1)
		if (!(retgt == nil)) {
			return xaBeA64PeepRunR6(
				alCons(retgt, alTail(r1)),
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				acc,
			)
		} else {
			d := nth(1, ins)
			imm := nth(2, ins)
			hw := nth(3, ins)
			cval := func() any { if (hw == 0) { return func() any { if alEq(op, alSym("movz")) { return imm }; return alWrap((-1 - imm)) }() }; return nil }()
			hasMovk := (pairp(r1) && alEq(alHead(alHead(r1)), alSym("movk")) && alEqual(nth(1, alHead(r1)), d))
			curC := func() any { if ((!alTruthy(hasMovk)) && (!(cval == nil)) && (d < 31) && (!(alHead(kt) == nil))) { return xaBeA64PeepAlGet(d, alHead(kt)) }; return nil }()
			sig := func() any { if ((d < 31) && (!(d == 29))) { return []any{-1, op, imm, hw} }; return nil }()
			cur := func() any { if ((sig == nil) || (andM == nil)) { return nil }; return xaBeA64PeepAlGet(d, andM) }()
			if (((!(sig == nil)) && alEqual(cur, sig)) ||
				((!alTruthy(hasMovk)) && (!(cval == nil)) && numberp(curC) && (curC == cval))) {
				return xaBeA64PeepRunR6(
					r1,
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					kt,
					cmpSig,
					mvclrP,
					edgeM,
					acc,
				)
			} else {
				cm1 := func() any { if ((d < 31) && (!(copyM == nil))) { return xaBeA64PeepAlDelCopy(d, copyM, nil) }; return copyM }()
				am0 := func() any { if ((d < 31) && (!(andM == nil))) { return xaBeA64PeepAlDelAnd(d, andM, nil) }; return andM }()
				am1 := func() any { if (sig == nil) { return am0 }; return alCons(alCons(d, sig), am0) }()
				sm1 := func() any { if ((d < 31) && (!(slotM == nil))) { return xaBeA64PeepAlDelSlotReg(d, slotM, nil) }; return slotM }()
				em0 := func() any { if ((d < 31) && (!(extM == nil))) { return xaBeA64PeepAlDelExt(d, extM, nil) }; return extM }()
				mext := func() any { if (d < 31) { return func() any { if alEq(op, alSym("movz")) { return xaBeA64PeepMovzExt(imm, hw) }; return xaBeA64PeepMovnExt(imm, hw) }() }; return nil }()
				em1 := func() any { if (mext == nil) { return em0 }; return alCons(alCons(d, mext), em0) }()
				kt1 := func() any { if ((!alTruthy(hasMovk)) && (!(cval == nil))) { return xaBeA64PeepKtSet(d, cval, (cval & 7), kt) }; return xaBeA64PeepKtKill(d, kt) }()
				cs1 := xaBeA64PeepCsigKill(d, cmpSig)
				return xaBeA64PeepRunR6(
					r1,
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					cm1,
					am1,
					sm1,
					qslotM,
					em1,
					kt1,
					cs1,
					mvclrP,
					edgeM,
					alCons(ins, acc),
				)
			}
		}
	case alSym("add-r"), alSym("add-r-lsl"):
		rx := func() any { if pairp(r1) { return xaBeA64PeepFoldAddrRx(ins, alHead(r1), alTail(r1)) }; return nil }()
		if (!(rx == nil)) {
			return xaBeA64PeepRunR6(
				alCons(rx, alTail(r1)),
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				acc,
			)
		} else {
			retgt := xaBeA64PeepTryRetarget(ins, r1)
			if (!(retgt == nil)) {
				return xaBeA64PeepRunR6(
					alCons(retgt, alTail(r1)),
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					copyM,
					andM,
					slotM,
					qslotM,
					extM,
					kt,
					cmpSig,
					mvclrP,
					edgeM,
					acc,
				)
			} else {
				d := nth(1, ins)
				cm1 := func() any { if ((d < 31) && (!(copyM == nil))) { return xaBeA64PeepAlDelCopy(d, copyM, nil) }; return copyM }()
				am1 := func() any { if ((d < 31) && (!(andM == nil))) { return xaBeA64PeepAlDelAnd(d, andM, nil) }; return andM }()
				fpRef := (alEqual(nth(2, ins), 29) || alEqual(nth(3, ins), 29))
				sm1 := func() any {
					if alTruthy(fpRef) {
						return nil
					} else if ((d < 31) && (!(slotM == nil))) {
						return xaBeA64PeepAlDelSlotReg(d, slotM, nil)
					} else {
						return slotM
					}
				}()
				qsm1 := func() any { if alTruthy(fpRef) { return nil }; return qslotM }()
				em1 := func() any { if ((d < 31) && (!(extM == nil))) { return xaBeA64PeepAlDelExt(d, extM, nil) }; return extM }()
				kt1 := xaBeA64PeepKtKill(d, kt)
				cs1 := xaBeA64PeepCsigKill(d, cmpSig)
				return xaBeA64PeepRunR6(
					r1,
					cfg,
					safeSlotMin,
					fpdEnv,
					fpd1,
					cm1,
					am1,
					sm1,
					qsm1,
					em1,
					kt1,
					cs1,
					mvclrP,
					edgeM,
					alCons(ins, acc),
				)
			}
		}
	default:
		return xaBeA64PeepRunR6G7(
			cfg,
			safeSlotMin,
			fpdEnv,
			copyM,
			andM,
			extM,
			kt,
			cmpSig,
			mvclrP,
			edgeM,
			acc,
			ins,
			r1,
			op,
			slotM,
			qslotM,
			fpd1,
		)
	}
}

// Dispatch group 7 of `xa-be-a64-peep-run-r6` covering the `movk add-i12 sub-i12 adds-i subs-i ad...` through `bl` arms, split out to
// respect the function size cap; it also holds the original fallback.
// local
func xaBeA64PeepRunR6G7(cfg any, safeSlotMin any, fpdEnv any, copyM any, andM any, extM any, kt any, cmpSig any, mvclrP any, edgeM any, acc any, ins any, r1 any, op any, slotM any, qslotM any, fpd1 any) any {
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("movk"), alSym("add-i12"), alSym("sub-i12"), alSym("adds-i"), alSym("subs-i"), alSym("adds-i12"), alSym("subs-i12"), alSym("sub-r"), alSym("adds-r"), alSym("subs-r"), alSym("add-r-lsr"), alSym("add-r-asr"), alSym("sub-r-lsl"), alSym("sub-r-lsr"), alSym("sub-r-asr"), alSym("and-r"), alSym("bic-r"), alSym("orr-r"), alSym("eor-r"), alSym("orn-r"), alSym("and-r-lsl"), alSym("and-r-lsr"), alSym("and-r-asr"), alSym("orr-r-lsl"), alSym("orr-r-lsr"), alSym("orr-r-asr"), alSym("eor-r-lsl"), alSym("eor-r-lsr"), alSym("eor-r-asr"), alSym("smulh"), alSym("umulh"), alSym("sdiv"), alSym("udiv"), alSym("udiv32"), alSym("madd"), alSym("msub"), alSym("orr-bm"), alSym("orr-bm0"), alSym("eor-bm"), alSym("eor-bm0"), alSym("lslv"), alSym("lsrv"), alSym("asrv"), alSym("rorv"), alSym("rorv32"), alSym("ror-i32"), alSym("ror-i64"), alSym("rbit"), alSym("clz"), alSym("rev"), alSym("rev32"), alSym("neg-r"), alSym("mvn-r"), alSym("cset"), alSym("csel"), alSym("csinc"), alSym("csinv"), alSym("csneg"), alSym("adr-lbl"), alSym("adr-lbl-add"), alSym("adr-ldr-x"), alSym("fmov-xd"), alSym("fmov-xs"), alSym("fcvtzs-xd"), alSym("v-umov-b"), alSym("v-umov-h"), alSym("v-umov-s"), alSym("v-umov-d"), alSym("v-smov-b"), alSym("v-smov-h"), alSym("v-smov-s"), alSym("ldr-x"), alSym("ldr-w"), alSym("ldur-w"), alSym("ldrsw-x"), alSym("ldursw-x"), alSym("ldr-h"), alSym("ldur-h"), alSym("ldrsh-x"), alSym("ldursh-x"), alSym("ldr-b"), alSym("ldur-b"), alSym("ldrsb-x"), alSym("ldursb-x"), alSym("ldr-rx"), alSym("ldr-rw"), alSym("ldrsw-rx"), alSym("ldr-rh"), alSym("ldrsh-rx"), alSym("ldr-rb"), alSym("ldrsb-rx"):
		retgt := func() any { if alEq(op, alSym("movk")) { return nil }; return xaBeA64PeepTryRetarget(ins, r1) }()
		if (!(retgt == nil)) {
			return xaBeA64PeepRunR6(
				alCons(retgt, alTail(r1)),
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				copyM,
				andM,
				slotM,
				qslotM,
				extM,
				kt,
				cmpSig,
				mvclrP,
				edgeM,
				acc,
			)
		} else {
			d := nth(1, ins)
			cm1 := func() any { if ((d < 31) && (!(copyM == nil))) { return xaBeA64PeepAlDelCopy(d, copyM, nil) }; return copyM }()
			am1 := func() any { if ((d < 31) && (!(andM == nil))) { return xaBeA64PeepAlDelAnd(d, andM, nil) }; return andM }()
			fpRef := alOr(
				alAnd(
					func() any {
						__xar_case_k_2 := op
						switch __xar_case_k_2 {
						case alSym("add-i12"), alSym("sub-i12"), alSym("adds-i"), alSym("subs-i"), alSym("adds-i12"), alSym("subs-i12"), alSym("sub-r"), alSym("adds-r"), alSym("subs-r"), alSym("add-r-lsr"), alSym("add-r-asr"), alSym("sub-r-lsl"), alSym("sub-r-lsr"), alSym("sub-r-asr"):
							return true
						default:
							return nil
						}
					}(),
					func() any {
						return alEqual(nth(2, ins), 29)
					},
				),
				func() any {
					return alAnd(
						func() any {
							__xar_case_k_2 := op
							switch __xar_case_k_2 {
							case alSym("adds-r"), alSym("subs-r"), alSym("add-r-lsr"), alSym("add-r-asr"), alSym("sub-r-lsl"), alSym("sub-r-lsr"), alSym("sub-r-asr"):
								return true
							default:
								return nil
							}
						}(),
						func() any {
							return alEqual(nth(3, ins), 29)
						},
					)
				},
			)
			sm1 := func() any {
				if alTruthy(fpRef) {
					return nil
				} else if ((d < 31) && (!(slotM == nil))) {
					return xaBeA64PeepAlDelSlotReg(d, slotM, nil)
				} else {
					return slotM
				}
			}()
			qsm1 := func() any { if alTruthy(fpRef) { return nil }; return qslotM }()
			em0 := func() any { if ((d < 31) && (!(extM == nil))) { return xaBeA64PeepAlDelExt(d, extM, nil) }; return extM }()
			oext := func() any {
				if (!(d < 31)) {
					return nil
				} else if alEq(op, alSym("csel")) {
					return xaBeA64PeepJoinExt(xaBeA64PeepRegExt(nth(2, ins), extM), xaBeA64PeepRegExt(nth(3, ins), extM))
				} else {
					return xaBeA64PeepOpExt(op)
				}
			}()
			em1 := func() any { if (oext == nil) { return em0 }; return alCons(alCons(d, oext), em0) }()
			kt1 := xaBeA64PeepKtKill(d, kt)
			cs1 := func() any { if alTruthy(xaBeA64PeepFlagSinkP(op)) { return nil }; return xaBeA64PeepCsigKill(d, cmpSig) }()
			return xaBeA64PeepRunR6(
				r1,
				cfg,
				safeSlotMin,
				fpdEnv,
				fpd1,
				cm1,
				am1,
				sm1,
				qsm1,
				em1,
				kt1,
				cs1,
				mvclrP,
				edgeM,
				alCons(ins, acc),
			)
		}
	case alSym("bl"):
		tgt := alHead(alTail(ins))
		svM := alVecRef(cfg, 4)
		mv1 := alOr(
			xaBeA64PeepRtSvP(tgt),
			func() any {
				return ((!(svM == nil)) && (!(alEq(svM, true))) && alHas(svM, tgt))
			},
		)
		return xaBeA64PeepRunR6(
			r1,
			cfg,
			safeSlotMin,
			fpdEnv,
			fpd1,
			nil,
			nil,
			nil,
			nil,
			nil,
			xaBeA64PeepKtBl(kt),
			nil,
			mv1,
			edgeM,
			alCons(ins, acc),
		)
	default:
		return xaBeA64PeepRunR6(
			r1,
			cfg,
			safeSlotMin,
			fpdEnv,
			fpd1,
			nil,
			nil,
			nil,
			nil,
			nil,
			alCons(nil, nil),
			nil,
			nil,
			edgeM,
			alCons(ins, acc),
		)
	}
}

// Single-pass O(n) local peephole optimizer core wrapper delegating to `xa-be-a64-peep-run-r6`.
func xaBeA64PeepRunLoop(xs any, refM any, flagM any, ret1M any, safeSlotMin any, hasJtblP any, fpdEnv any, fpd any, copyM any, andM any, slotM0 any, qslotM0 any, extM any, cmpSig any, mvclrP any, acc any) any {
	return xaBeA64PeepRunR6(
		xs,
		[]any{
			refM,
			flagM,
			ret1M,
			map[any]any{},
			func() any { if alEq(hasJtblP, true) { return nil }; return hasJtblP }(),
			(!(alTruthy(xaBeA64PeepX16UeP(xs, nil)))),
		},
		safeSlotMin,
		fpdEnv,
		fpd,
		copyM,
		andM,
		slotM0,
		qslotM0,
		extM,
		alCons(nil, nil),
		cmpSig,
		mvclrP,
		map[any]any{},
		acc,
	)
}

// Single-pass O(n) local peephole optimizer over lowered AArch64 IR tracking copies, CSE, frame slots, Q-slots, extensions, and NZCV cmp-sig.
// With slot forwarding on (`safe-slot-min < 0`) a pre-scan fixes which registers may hold x29-derived addresses at each label.
func xaBeA64PeepRun(xs any, info any, safeSlotMin any, hasJtblP any, copyM any, andM any, slotM any, qslotM any, extM any, cmpSig any, acc any) any {
	return xaBeA64PeepRunR6(
		xs,
		[]any{
			nth(0, info),
			nth(1, info),
			nth(2, info),
			map[any]any{},
			nil,
			(!(alTruthy(xaBeA64PeepX16UeP(xs, nil)))),
		},
		safeSlotMin,
		xaBeA64PeepFpdEnv(xs, safeSlotMin),
		0,
		copyM,
		andM,
		slotM,
		qslotM,
		extM,
		alCons(nil, nil),
		cmpSig,
		nil,
		map[any]any{},
		acc,
	)
}

// Convert GPR index `0..28` to its 29-bit fixnum liveness bitmask (returns 0 for `x29`/`x30`/`x31`).
func xaBeA64PeepGbit(r int64) int64 {
	if ((r >= 0) && (r <= 28)) {
		return alWrap(alShl(1, r))
	} else {
		return 0
	}
}

// Check whether string `s` begins with ASCII prefix `pfx` without allocating substrings.
func xaBeA64StrPfxLoop(s any, pfx any, i any, n any) any {
	if (i >= n) {
		return true
	} else if (alAt(s, i) == alAt(pfx, i)) {
		return xaBeA64StrPfxLoop(s, pfx, alWrap((i + 1)), n)
	} else {
		return nil
	}
}

// Fast zero-alloc string prefix check used to identify 8-byte-aligned static data symbols.
func xaBeA64StrPfxP(s any, pfx any) any {
	np := alLen(pfx)
	return alAnd((alLen(s) >= np), func() any { return xaBeA64StrPfxLoop(s, pfx, 0, np) })
}

// Identify static `.data` labels guaranteed 8-byte aligned so `adr-lbl + ldr/str/add` can fuse safely.
// Uses exact names for `rt_*` globals (never prefix-matching code labels like `rt_gc_run` or `rt_cli_file_arg`).
func xaBeA64PeepAligned8LblP(lbl any) any {
	if (!stringp(lbl)) {
		return nil
	} else {
		n := alLen(lbl)
		if (n < 3) {
			return nil
		} else {
			__xar_case_k := alAt(lbl, 0)
			switch __xar_case_k {
			case 120:
				__xar_case_k_2 := alAt(lbl, 1)
				switch __xar_case_k_2 {
				case 115:
					return alOr(xaBeA64StrPfxP(lbl, "xsym_"), func() any { return xaBeA64StrPfxP(lbl, "xstr_") })
				case 98:
					return alOr(xaBeA64StrPfxP(lbl, "xbig_"), func() any { return xaBeA64StrPfxP(lbl, "xba_d") })
				case 113:
					return xaBeA64StrPfxP(lbl, "xq_")
				case 112:
					return xaBeA64StrPfxP(lbl, "xpc_")
				case 99:
					return xaBeA64StrPfxP(lbl, "xclo_")
				case 97:
					return (alEqual(lbl, "xa_bss_base") ||
						alEqual(lbl, "xa_exports_table") ||
						alEqual(lbl, "xa_prof_table"))
				default:
					return nil
				}
			case 114:
				if ((n < 8) || (!(alAt(lbl, 1) == 116)) || (!(alAt(lbl, 2) == 95))) {
					return nil
				} else {
					__xar_case_k_2 := alAt(lbl, 3)
					switch __xar_case_k_2 {
					case 97:
						__xar_case_k_3 := n
						switch __xar_case_k_3 {
						case 13:
							return alEqual(lbl, "rt_actor_lock")
						case 16:
							return alEqual(lbl, "rt_actor_buckets")
						case 18:
							return alEqual(lbl, "rt_arena_epoch_gen")
						default:
							return nil
						}
					case 99:
						__xar_case_k_3 := n
						switch __xar_case_k_3 {
						case 11:
							return (alEqual(lbl, "rt_cli_argc") || alEqual(lbl, "rt_cli_argv") || alEqual(lbl, "rt_cli_envp"))
						case 12:
							return alEqual(lbl, "rt_conn_pend")
						case 13:
							return alEqual(lbl, "rt_cpend_next")
						case 15:
							return alEqual(lbl, "rt_const_frozen")
						case 16:
							return alEqual(lbl, "rt_cli_call_args")
						default:
							return nil
						}
					case 100:
						return ((n == 16) && (alEqual(lbl, "rt_dead_thr_head") || alEqual(lbl, "rt_dead_thr_lock")))
					case 102:
						return (((n == 17) && alEqual(lbl, "rt_ffi_state_root")) ||
							((n == 22) && alEqual(lbl, "rt_ffi_handle_next_gen")))
					case 104:
						__xar_case_k_3 := n
						switch __xar_case_k_3 {
						case 10:
							return alEqual(lbl, "rt_hs_next")
						case 11:
							return alEqual(lbl, "rt_hs_slots")
						case 12:
							return (alEqual(lbl, "rt_hash_seed") || alEqual(lbl, "rt_has_sse42"))
						case 13:
							return alEqual(lbl, "rt_has_sha_ni")
						case 15:
							return alEqual(lbl, "rt_has_avx2_fma")
						default:
							return nil
						}
					case 106:
						return ((n == 13) && alEqual(lbl, "rt_jit_symtab"))
					case 108:
						__xar_case_k_3 := n
						switch __xar_case_k_3 {
						case 12:
							return alEqual(lbl, "rt_listen_fd")
						case 14:
							return alEqual(lbl, "rt_listen_port")
						default:
							return nil
						}
					case 109:
						__xar_case_k_3 := n
						switch __xar_case_k_3 {
						case 11:
							return alEqual(lbl, "rt_mmap_tab")
						case 14:
							return alEqual(lbl, "rt_mon_fl_lock")
						case 15:
							return (alEqual(lbl, "rt_mon_freelist") || alEqual(lbl, "rt_msg_slab_cnt"))
						case 16:
							return (alEqual(lbl, "rt_msg_slab_head") || alEqual(lbl, "rt_msg_slab_lock"))
						case 17:
							return alEqual(lbl, "rt_main_stk_limit")
						case 19:
							return alEqual(lbl, "rt_multicore_active")
						default:
							return nil
						}
					case 110:
						__xar_case_k_3 := n
						switch __xar_case_k_3 {
						case 10:
							return alEqual(lbl, "rt_node_id")
						case 14:
							return alEqual(lbl, "rt_nur_rsv_end")
						case 15:
							return alEqual(lbl, "rt_nur_rsv_base")
						case 16:
							return alEqual(lbl, "rt_next_local_id")
						default:
							return nil
						}
					case 111:
						return ((n == 15) && alEqual(lbl, "rt_opt_sbworker"))
					case 112:
						__xar_case_k_3 := n
						switch __xar_case_k_3 {
						case 11:
							return (alEqual(lbl, "rt_perm_end") || alEqual(lbl, "rt_perm_ptr") || alEqual(lbl, "rt_proc_tab"))
						case 12:
							return (alEqual(lbl, "rt_peer_lock") ||
								alEqual(lbl, "rt_perm_lock") ||
								alEqual(lbl, "rt_pool_lock") ||
								alEqual(lbl, "rt_proc_lock"))
						case 14:
							return (alEqual(lbl, "rt_pool_inited") ||
								alEqual(lbl, "rt_pool_l0_gen") ||
								alEqual(lbl, "rt_pool_l0_job") ||
								alEqual(lbl, "rt_pool_l1_job"))
						case 15:
							return (alEqual(lbl, "rt_peer_buckets") ||
								alEqual(lbl, "rt_pool_l0_done") ||
								alEqual(lbl, "rt_pool_l0_lock") ||
								alEqual(lbl, "rt_pool_l1_done") ||
								alEqual(lbl, "rt_pool_l1_lock"))
						case 16:
							return (alEqual(lbl, "rt_pool_fut_head") ||
								alEqual(lbl, "rt_pool_fut_lock") ||
								alEqual(lbl, "rt_pool_fut_ring") ||
								alEqual(lbl, "rt_pool_fut_tail") ||
								alEqual(lbl, "rt_pool_nworkers") ||
								alEqual(lbl, "rt_pool_wake_seq"))
						case 18:
							return (alEqual(lbl, "rt_pool_l0_scratch") ||
								alEqual(lbl, "rt_pool_l1_helpers") ||
								alEqual(lbl, "rt_proc_generation"))
						case 21:
							return (alEqual(lbl, "rt_pool_l0_inline_job") || alEqual(lbl, "rt_pool_l1_inline_job"))
						default:
							return nil
						}
					case 114:
						__xar_case_k_3 := n
						switch __xar_case_k_3 {
						case 14:
							return alEqual(lbl, "rt_remote_pend")
						case 18:
							return alEqual(lbl, "rt_rl_stdin_poison")
						default:
							return nil
						}
					case 115:
						__xar_case_k_3 := n
						switch __xar_case_k_3 {
						case 10:
							return alEqual(lbl, "rt_shm_tab")
						case 11:
							return alEqual(lbl, "rt_sym_lock")
						case 12:
							return (alEqual(lbl, "rt_semi_size") || alEqual(lbl, "rt_str_empty"))
						case 14:
							return alEqual(lbl, "rt_sym_buckets")
						case 17:
							return alEqual(lbl, "rt_shm_generation")
						case 19:
							return alEqual(lbl, "rt_static_roots_end")
						case 21:
							return alEqual(lbl, "rt_static_roots_start")
						default:
							return nil
						}
					case 116:
						return ((n == 15) && alEqual(lbl, "rt_tcp_conn_cnt"))
					case 117:
						__xar_case_k_3 := n
						switch __xar_case_k_3 {
						case 12:
							return alEqual(lbl, "rt_uring_tab")
						case 13:
							return alEqual(lbl, "rt_ux_fd_lock")
						case 14:
							return alEqual(lbl, "rt_unix_fd_tab")
						case 16:
							return alEqual(lbl, "rt_user_cli_list")
						case 19:
							return alEqual(lbl, "rt_ux_fd_generation")
						default:
							return nil
						}
					case 118:
						__xar_case_k_3 := n
						switch __xar_case_k_3 {
						case 8:
							return alEqual(lbl, "rt_val_t")
						case 16:
							return alEqual(lbl, "rt_val_empty_str")
						default:
							return nil
						}
					case 119:
						return ((n == 13) && alEqual(lbl, "rt_weak_swept"))
					case 120:
						__xar_case_k_3 := n
						switch __xar_case_k_3 {
						case 13:
							return alEqual(lbl, "rt_xf_blk_cnt")
						case 14:
							return (alEqual(lbl, "rt_xf_blk_head") || alEqual(lbl, "rt_xf_blk_lock"))
						default:
							return nil
						}
					default:
						return nil
					}
				}
			default:
				return nil
			}
		}
	}
}

// Identify known noreturn runtime error labels (reads at most `x0`, never returns to caller).
func xaBeA64PeepNoreturnTrapP(lbl any) any {
	return (stringp(lbl) &&
		(alLen(lbl) >= 9) &&
		(alAt(lbl, 0) == 114) &&
		(alAt(lbl, 1) == 116) &&
		(alEqual(lbl, "rt_sb_stack_err") ||
			alEqual(lbl, "rt_sandbox_fuel_err") ||
			alEqual(lbl, "rt_err_type") ||
			alEqual(lbl, "rt_err_pair") ||
			alEqual(lbl, "rt_err_not_num") ||
			alEqual(lbl, "rt_err_i64_val") ||
			alEqual(lbl, "rt_prim_oob") ||
			alEqual(lbl, "rt_div_zero") ||
			alEqual(lbl, "rt_err_arity") ||
			alEqual(lbl, "rt_err_i64raw_ovf") ||
			alEqual(lbl, "rt_sb_cap_err") ||
			alEqual(lbl, "rt_gc_oom") ||
			alEqual(lbl, "rt_err_catch_depth")))
}

// Compute the 29-bit GPR use mask of `(bl lbl)`, honoring noreturn traps, `rt_tail_guard_chk` (`x0, x11`), and exact
// per-callee argument masks in `call-use-m` while always preserving GC roots `x19..x22`, `x26..x28` (`x23..x25` if `ladr-p`).
func xaBeA64PeepBlUse(lbl any, blUse any, trapLive any, callUseM any) any {
	if alTruthy(xaBeA64PeepNoreturnTrapP(lbl)) {
		return trapLive
	} else if ((!(callUseM == nil)) && alHas(callUseM, lbl)) {
		v := alGet(callUseM, lbl)
		return ((blUse & 536346624) | func() any { if pairp(v) { return alHead(v) }; return v }())
	} else if alEqual(lbl, "rt_tail_guard_chk") {
		return (trapLive | 2048)
	} else {
		return blUse
	}
}

// Return packed 58-bit fixnum `(use-mask | (def-mask << 29))` for one AArch64 IR instruction (zero allocation).
func xaBeA64PeepLiveUd(ins any, blUse any, trapLive any, callUseM any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("lbl"), alSym("b"), alSym("b-far"), alSym("bcond"), alSym("bcond-far"), alSym("ret"), alSym("dmb-oshld"), alSym("dmb-osh"), alSym("dmb-ishld"), alSym("dmb-ish"), alSym("dsb-ish"), alSym("dsb-ishst"), alSym("dsb-sy"), alSym("isb"), alSym("wfi"), alSym("yield"), alSym("clrex"), alSym("nop"), alSym("align8"), alSym("align16"), alSym("align32"), alSym("brk"), alSym("fadd-d"), alSym("fsub-d"), alSym("fmul-d"), alSym("fdiv-d"), alSym("fsqrt-d"), alSym("fmadd-d"), alSym("fmsub-d"), alSym("fcmp-d"), alSym("fcsel-d"), alSym("fmov-dd"), alSym("fadd-s"), alSym("fsub-s"), alSym("fmul-s"), alSym("fdiv-s"), alSym("fsqrt-s"), alSym("fmadd-s"), alSym("fmsub-s"), alSym("fcmp-s"), alSym("fmov-ss"), alSym("fcvt-ds"), alSym("fcvt-sd"), alSym("fcvt-sh"), alSym("fcvt-hs"), alSym("v-fcvtl-h"), alSym("v-fcvtl2-h"), alSym("v-fcvtn-h"), alSym("v-fcvtn2-h"), alSym("cnt-8b"), alSym("addv-8b"), alSym("v-mov"), alSym("v-fcvtl"), alSym("v-fcvtl2"), alSym("v-sxtl"), alSym("v-addp-d"), alSym("v-faddp-d"), alSym("v-dup-s"), alSym("v-dup-d"), alSym("v-movi0"), alSym("fmov-di"), alSym("v-add"), alSym("v-sub"), alSym("v-mul"), alSym("v-mla"), alSym("v-smin"), alSym("v-smax"), alSym("v-cmeq"), alSym("v-cmgt"), alSym("v-fadd"), alSym("v-fsub"), alSym("v-fmul"), alSym("v-fdiv"), alSym("v-fsqrt"), alSym("v-fmla"), alSym("v-fmls"), alSym("v-fcmeq"), alSym("v-fcmgt"), alSym("v-orr"), alSym("v-and"), alSym("v-eor"), alSym("v-bsl"), alSym("v-rev32"), alSym("v-sha1c"), alSym("v-sha1p"), alSym("v-sha1m"), alSym("v-sha1su0"), alSym("v-sha1h"), alSym("v-sha1su1"), alSym("v-sha256h"), alSym("v-sha256h2"), alSym("v-sha256su0"), alSym("v-sha256su1"), alSym("v-smull-h8"), alSym("v-smull2-h8"), alSym("v-smull-s4"), alSym("v-smull2-s4"), alSym("v-addp-s4"), alSym("v-saddlp-s4"), alSym("v-ushr"), alSym("v-usra"), alSym("v-addv"), alSym("v-sminv"), alSym("v-smaxv"), alSym("v-dup-elt"):
		return 0
	case alSym("movz"), alSym("movn"), alSym("adr-lbl"), alSym("adr-lbl-add"), alSym("adr-ldr-x"), alSym("cset"), alSym("mrs-cntvct"), alSym("mrs-tpidr"), alSym("mrs-ctr-el0"), alSym("mrs-sysreg"), alSym("fmov-xd"), alSym("fmov-xs"), alSym("fcvtzs-xd"), alSym("v-umov-b"), alSym("v-umov-h"), alSym("v-umov-s"), alSym("v-umov-d"), alSym("v-smov-b"), alSym("v-smov-h"), alSym("v-smov-s"):
		return alWrap(alShl(xaBeA64PeepGbit(alHead(alTail(ins))), 29))
	case alSym("movk"):
		return xaBeA64PeepGbit(alHead(alTail(ins)))
	case alSym("mov-rr"), alSym("mvn-r"), alSym("neg-r"), alSym("clz"), alSym("rbit"), alSym("rev"), alSym("rev32"), alSym("ror-i32"), alSym("ror-i64"), alSym("add-i"), alSym("sub-i"), alSym("add-i12"), alSym("sub-i12"), alSym("adds-i"), alSym("subs-i"), alSym("adds-i12"), alSym("subs-i12"), alSym("and-bm"), alSym("and-bm0"), alSym("orr-bm"), alSym("orr-bm0"), alSym("eor-bm"), alSym("eor-bm0"), alSym("ubfm"), alSym("sbfm"), alSym("ldr-x"), alSym("ldur-x"), alSym("ldr-w"), alSym("ldur-w"), alSym("ldrsw-x"), alSym("ldursw-x"), alSym("ldr-h"), alSym("ldur-h"), alSym("ldrsh-x"), alSym("ldursh-x"), alSym("ldr-b"), alSym("ldur-b"), alSym("ldrsb-x"), alSym("ldursb-x"), alSym("ldar-x"), alSym("ldar-w"), alSym("ldar-h"), alSym("ldar-b"), alSym("ldaxr-x"), alSym("ldaxr-w"), alSym("ldaxr-h"), alSym("ldaxr-b"):
		return (xaBeA64PeepGbit(nth(2, ins)) | alWrap(alShl(xaBeA64PeepGbit(alHead(alTail(ins))), 29)))
	case alSym("add-r"), alSym("sub-r"), alSym("adds-r"), alSym("subs-r"), alSym("add-ext"), alSym("sub-ext"), alSym("add-r-lsl"), alSym("add-r-lsr"), alSym("add-r-asr"), alSym("sub-r-lsl"), alSym("sub-r-lsr"), alSym("sub-r-asr"), alSym("and-r"), alSym("bic-r"), alSym("orr-r"), alSym("eor-r"), alSym("orn-r"), alSym("and-r-lsl"), alSym("and-r-lsr"), alSym("and-r-asr"), alSym("orr-r-lsl"), alSym("orr-r-lsr"), alSym("orr-r-asr"), alSym("eor-r-lsl"), alSym("eor-r-lsr"), alSym("eor-r-asr"), alSym("mul"), alSym("smulh"), alSym("umulh"), alSym("sdiv"), alSym("udiv"), alSym("udiv32"), alSym("lslv"), alSym("lsrv"), alSym("asrv"), alSym("rorv"), alSym("rorv32"), alSym("csel"), alSym("csinc"), alSym("csinv"), alSym("csneg"), alSym("ldr-rx"), alSym("ldr-rw"), alSym("ldrsw-rx"), alSym("ldr-rh"), alSym("ldrsh-rx"), alSym("ldr-rb"), alSym("ldrsb-rx"), alSym("stlxr-x"), alSym("stlxr-w"), alSym("stlxr-h"), alSym("stlxr-b"):
		return ((xaBeA64PeepGbit(nth(2, ins)) | xaBeA64PeepGbit(nth(3, ins))) | alWrap(alShl(xaBeA64PeepGbit(alHead(alTail(ins))), 29)))
	case alSym("casal-x"), alSym("casal-w"), alSym("casal-h"), alSym("casal-b"):
		return ((xaBeA64PeepGbit(alHead(alTail(ins))) | (xaBeA64PeepGbit(nth(2, ins)) | xaBeA64PeepGbit(nth(3, ins)))) | alWrap(alShl(xaBeA64PeepGbit(alHead(alTail(ins))), 29)))
	case alSym("ldaddal-x"), alSym("ldaddal-w"), alSym("ldaddal-h"), alSym("ldaddal-b"), alSym("swpal-x"), alSym("swpal-w"), alSym("swpal-h"), alSym("swpal-b"), alSym("ldsetal-x"), alSym("ldsetal-w"), alSym("ldclral-x"), alSym("ldclral-w"):
		return ((xaBeA64PeepGbit(alHead(alTail(ins))) | xaBeA64PeepGbit(nth(3, ins))) | alWrap(alShl(xaBeA64PeepGbit(nth(2, ins)), 29)))
	case alSym("madd"), alSym("msub"):
		return ((xaBeA64PeepGbit(nth(2, ins)) | (xaBeA64PeepGbit(nth(3, ins)) | xaBeA64PeepGbit(nth(4, ins)))) | alWrap(alShl(xaBeA64PeepGbit(alHead(alTail(ins))), 29)))
	case alSym("cmp-i"), alSym("cmn-i"), alSym("cmp-i12"), alSym("cmn-i12"), alSym("ccmp-i"), alSym("tst-bm"), alSym("tst-bm0"), alSym("cbz"), alSym("cbnz"), alSym("cbz-far"), alSym("cbnz-far"), alSym("tbz"), alSym("tbnz"), alSym("tbz-far"), alSym("tbnz-far"), alSym("dc-cvau"), alSym("dc-cvac"), alSym("dc-civac"), alSym("dc-ivac"), alSym("ic-ivau"), alSym("msr-tpidr"), alSym("msr-sysreg"), alSym("br"):
		return xaBeA64PeepGbit(alHead(alTail(ins)))
	case alSym("cmp-r"), alSym("cmp-r-asr63"), alSym("cmp-r-lsl"), alSym("cmp-r-lsr"), alSym("cmp-r-asr"), alSym("tst-r"), alSym("tst-r-lsl"), alSym("tst-r-lsr"), alSym("tst-r-asr"), alSym("str-x"), alSym("stur-x"), alSym("str-w"), alSym("stur-w"), alSym("str-h"), alSym("stur-h"), alSym("str-b"), alSym("stur-b"), alSym("stlr-x"), alSym("stlr-w"), alSym("stlr-h"), alSym("stlr-b"):
		return (xaBeA64PeepGbit(alHead(alTail(ins))) | xaBeA64PeepGbit(nth(2, ins)))
	case alSym("cmp-sp"), alSym("fmov-dx"), alSym("fmov-sx"), alSym("scvtf-dx"), alSym("ldr-d"), alSym("ldur-d"), alSym("ldr-s"), alSym("ldur-s"), alSym("ldr-q"), alSym("ldur-q"), alSym("str-d"), alSym("stur-d"), alSym("str-s"), alSym("stur-s"), alSym("str-q"), alSym("stur-q"):
		return xaBeA64PeepGbit(nth(2, ins))
	case alSym("ldr-rd"), alSym("ldr-rs"), alSym("ldr-rq"), alSym("str-rd"), alSym("str-rs"), alSym("str-rq"):
		return (xaBeA64PeepGbit(nth(2, ins)) | xaBeA64PeepGbit(nth(3, ins)))
	case alSym("str-rx"), alSym("str-rw"), alSym("str-rh"), alSym("str-rb"):
		return (xaBeA64PeepGbit(alHead(alTail(ins))) | (xaBeA64PeepGbit(nth(2, ins)) | xaBeA64PeepGbit(nth(3, ins))))
	case alSym("adr-str-x"):
		return (xaBeA64PeepGbit(alHead(alTail(ins))) | alWrap(alShl(xaBeA64PeepGbit(nth(2, ins)), 29)))
	case alSym("ldp-off"):
		return (xaBeA64PeepGbit(nth(3, ins)) | alWrap(alShl((xaBeA64PeepGbit(alHead(alTail(ins))) | xaBeA64PeepGbit(nth(2, ins))), 29)))
	case alSym("ldp-post"):
		return (xaBeA64PeepGbit(nth(3, ins)) | alWrap(alShl((xaBeA64PeepGbit(alHead(alTail(ins))) | (xaBeA64PeepGbit(nth(2, ins)) | xaBeA64PeepGbit(nth(3, ins)))), 29)))
	case alSym("stp-off"), alSym("stp-pre"):
		return (xaBeA64PeepGbit(alHead(alTail(ins))) | (xaBeA64PeepGbit(nth(2, ins)) | xaBeA64PeepGbit(nth(3, ins))))
	case alSym("stp-d-off"), alSym("ldp-d-off"), alSym("stp-q-off"), alSym("ldp-q-off"), alSym("v-dup-gpr"):
		return xaBeA64PeepGbit(nth(3, ins))
	case alSym("bl"):
		lbl := alHead(alTail(ins))
		v := func() any { if ((!(callUseM == nil)) && alHas(callUseM, lbl)) { return alGet(callUseM, lbl) }; return nil }()
		dmask := func() any { if pairp(v) { return alWrap(alShl(alTail(v), 29)) }; return 140736951484416 }()
		return (xaBeA64PeepBlUse(lbl, blUse, trapLive, callUseM) | dmask)
	case alSym("blr"):
		return ((blUse | xaBeA64PeepGbit(alHead(alTail(ins)))) | 140736951484416)
	case alSym("svc"):
		return 536871231
	default:
		return 536870911
	}
}

// Check whether `ins` is a pure single-GPR-defining instruction safe to delete when its destination `0..25` is dead.
func xaBeA64PeepPureDceP(ins any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("mov-rr"), alSym("movz"), alSym("movn"), alSym("movk"), alSym("add-i"), alSym("sub-i"), alSym("add-i12"), alSym("sub-i12"), alSym("add-r"), alSym("sub-r"), alSym("add-r-lsl"), alSym("add-r-lsr"), alSym("add-r-asr"), alSym("sub-r-lsl"), alSym("sub-r-lsr"), alSym("sub-r-asr"), alSym("and-r"), alSym("bic-r"), alSym("orr-r"), alSym("eor-r"), alSym("orn-r"), alSym("and-r-lsl"), alSym("and-r-lsr"), alSym("and-r-asr"), alSym("orr-r-lsl"), alSym("orr-r-lsr"), alSym("orr-r-asr"), alSym("eor-r-lsl"), alSym("eor-r-lsr"), alSym("eor-r-asr"), alSym("and-bm"), alSym("and-bm0"), alSym("orr-bm"), alSym("orr-bm0"), alSym("eor-bm"), alSym("eor-bm0"), alSym("mul"), alSym("smulh"), alSym("umulh"), alSym("madd"), alSym("msub"), alSym("lslv"), alSym("lsrv"), alSym("asrv"), alSym("rorv"), alSym("rorv32"), alSym("ror-i32"), alSym("ror-i64"), alSym("ubfm"), alSym("sbfm"), alSym("rbit"), alSym("clz"), alSym("rev"), alSym("rev32"), alSym("neg-r"), alSym("mvn-r"), alSym("cset"), alSym("csel"), alSym("csinc"), alSym("csinv"), alSym("csneg"), alSym("adr-lbl"), alSym("adr-lbl-add"), alSym("fmov-xd"), alSym("fmov-xs"), alSym("fcvtzs-xd"), alSym("v-umov-b"), alSym("v-umov-h"), alSym("v-umov-s"), alSym("v-umov-d"), alSym("v-smov-b"), alSym("v-smov-h"), alSym("v-smov-s"):
		d := nth(1, ins)
		return ((d >= 0) && (d <= 25))
	default:
		return nil
	}
}

// Check whether `ins` can be retargeted to a new destination GPR `0..25` by replacing `(nth 1 ins)` (never `x26..x28`).
func xaBeA64PeepRetargetableP(ins any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case alSym("mov-rr"), alSym("movz"), alSym("movn"), alSym("add-i"), alSym("sub-i"), alSym("add-i12"), alSym("sub-i12"), alSym("adds-i"), alSym("subs-i"), alSym("adds-i12"), alSym("subs-i12"), alSym("add-r"), alSym("sub-r"), alSym("adds-r"), alSym("subs-r"), alSym("add-r-lsl"), alSym("add-r-lsr"), alSym("add-r-asr"), alSym("sub-r-lsl"), alSym("sub-r-lsr"), alSym("sub-r-asr"), alSym("and-r"), alSym("bic-r"), alSym("orr-r"), alSym("eor-r"), alSym("orn-r"), alSym("and-r-lsl"), alSym("and-r-lsr"), alSym("and-r-asr"), alSym("orr-r-lsl"), alSym("orr-r-lsr"), alSym("orr-r-asr"), alSym("eor-r-lsl"), alSym("eor-r-lsr"), alSym("eor-r-asr"), alSym("and-bm"), alSym("and-bm0"), alSym("orr-bm"), alSym("orr-bm0"), alSym("eor-bm"), alSym("eor-bm0"), alSym("mul"), alSym("smulh"), alSym("umulh"), alSym("sdiv"), alSym("udiv"), alSym("udiv32"), alSym("madd"), alSym("msub"), alSym("lslv"), alSym("lsrv"), alSym("asrv"), alSym("rorv"), alSym("rorv32"), alSym("ror-i32"), alSym("ror-i64"), alSym("ubfm"), alSym("sbfm"), alSym("rbit"), alSym("clz"), alSym("rev"), alSym("rev32"), alSym("neg-r"), alSym("mvn-r"), alSym("cset"), alSym("csel"), alSym("csinc"), alSym("csinv"), alSym("csneg"), alSym("adr-lbl"), alSym("adr-lbl-add"), alSym("adr-ldr-x"), alSym("fmov-xd"), alSym("fmov-xs"), alSym("fcvtzs-xd"), alSym("v-umov-b"), alSym("v-umov-h"), alSym("v-umov-s"), alSym("v-umov-d"), alSym("v-smov-b"), alSym("v-smov-h"), alSym("v-smov-s"), alSym("ldr-x"), alSym("ldur-x"), alSym("ldr-w"), alSym("ldur-w"), alSym("ldrsw-x"), alSym("ldursw-x"), alSym("ldr-h"), alSym("ldur-h"), alSym("ldrsh-x"), alSym("ldursh-x"), alSym("ldr-b"), alSym("ldur-b"), alSym("ldrsb-x"), alSym("ldursb-x"), alSym("ldr-rx"), alSym("ldr-rw"), alSym("ldrsw-rx"), alSym("ldr-rh"), alSym("ldrsh-rx"), alSym("ldr-rb"), alSym("ldrsb-rx"):
		d := nth(1, ins)
		return ((d >= 0) && (d <= 25))
	default:
		return nil
	}
}

// Partition `ir` into basic blocks `(bid rev-insns buse bdef succ-lbls exit-live fallthrough-p)`,
// computing `buse`/`bdef` incrementally in one pass and tracking local `adr-lbl` (catch handlers) without a pre-scan.
// When `raw-mv-p` is true, `(ret)` always preserves `x0..x7` (`536346879`) even if `(str-x 31 28 224)` ran earlier.
func xaBeA64PeepSplitBlksEx(xs any, bid any, curRev any, curNonlbl any, seenClr any, buse any, bdef any, blUse any, trapLive any, callUseM any, rawMvP any, hasLadr any, lblM any, acc any) any {
	if (xs == nil) {
		acc1 := func() any { if (curRev == nil) { return acc }; return alCons([]any{bid, curRev, buse, bdef, nil, 536870911, nil}, acc) }()
		return []any{acc1, lblM, hasLadr}
	} else {
		ins := alHead(xs)
		r1 := alTail(xs)
		op := alHead(ins)
		__xar_case_k := op
		switch __xar_case_k {
		case alSym("lbl"):
			l := nth(1, ins)
			if alTruthy(curNonlbl) {
				nbid := alWrap((bid + 1))
				return xaBeA64PeepSplitBlksEx(
					r1,
					nbid,
					[]any{ins},
					nil,
					nil,
					0,
					0,
					blUse,
					trapLive,
					callUseM,
					rawMvP,
					hasLadr,
					alPut(lblM, l, nbid),
					alCons([]any{bid, curRev, buse, bdef, nil, 0, true}, acc),
				)
			} else {
				return xaBeA64PeepSplitBlksEx(
					r1,
					bid,
					alCons(ins, curRev),
					nil,
					seenClr,
					buse,
					bdef,
					blUse,
					trapLive,
					callUseM,
					rawMvP,
					hasLadr,
					alPut(lblM, l, bid),
					acc,
				)
			}
		case alSym("b"), alSym("b-far"):
			return xaBeA64PeepSplitBlksEx(
				r1,
				alWrap((bid + 1)),
				nil,
				nil,
				nil,
				0,
				0,
				blUse,
				trapLive,
				callUseM,
				rawMvP,
				hasLadr,
				lblM,
				alCons([]any{bid, alCons(ins, curRev), buse, bdef, []any{nth(1, ins)}, 0, nil}, acc),
			)
		case alSym("bcond"), alSym("bcond-far"), alSym("cbz"), alSym("cbz-far"), alSym("cbnz"), alSym("cbnz-far"), alSym("tbz"), alSym("tbz-far"), alSym("tbnz"), alSym("tbnz-far"):
			ud := xaBeA64PeepLiveUd(ins, blUse, trapLive, callUseM)
			buse1 := (buse | ((ud & 536870911) & (536870911 ^ bdef)))
			tgt := func() any {
				if (alEq(op, alSym("tbz")) ||
					alEq(op, alSym("tbz-far")) ||
					alEq(op, alSym("tbnz")) ||
					alEq(op, alSym("tbnz-far"))) {
					return nth(3, ins)
				} else {
					return nth(2, ins)
				}
			}()
			return xaBeA64PeepSplitBlksEx(
				r1,
				alWrap((bid + 1)),
				nil,
				nil,
				nil,
				0,
				0,
				blUse,
				trapLive,
				callUseM,
				rawMvP,
				hasLadr,
				lblM,
				alCons([]any{bid, alCons(ins, curRev), buse1, bdef, []any{tgt}, 0, true}, acc),
			)
		case alSym("ret"):
			ex := func() any { if (alTruthy(seenClr) && (!alTruthy(rawMvP))) { return 536346625 }; return 536346879 }()
			return xaBeA64PeepSplitBlksEx(
				r1,
				alWrap((bid + 1)),
				nil,
				nil,
				nil,
				0,
				0,
				blUse,
				trapLive,
				callUseM,
				rawMvP,
				hasLadr,
				lblM,
				alCons([]any{bid, alCons(ins, curRev), buse, bdef, nil, ex, nil}, acc),
			)
		case alSym("brk"):
			return xaBeA64PeepSplitBlksEx(
				r1,
				alWrap((bid + 1)),
				nil,
				nil,
				nil,
				0,
				0,
				blUse,
				trapLive,
				callUseM,
				rawMvP,
				hasLadr,
				lblM,
				alCons([]any{bid, alCons(ins, curRev), buse, bdef, nil, 0, nil}, acc),
			)
		case alSym("br"):
			u := xaBeA64PeepGbit(nth(1, ins))
			buse1 := (buse | (u & (536870911 ^ bdef)))
			return xaBeA64PeepSplitBlksEx(
				r1,
				alWrap((bid + 1)),
				nil,
				nil,
				nil,
				0,
				0,
				blUse,
				trapLive,
				callUseM,
				rawMvP,
				hasLadr,
				lblM,
				alCons([]any{bid, alCons(ins, curRev), buse1, bdef, nil, 536870911, nil}, acc),
			)
		default:
			ud := xaBeA64PeepLiveUd(ins, blUse, trapLive, callUseM)
			u := (ud & 536870911)
			d := alShr(ud, 29)
			buse1 := (buse | (u & (536870911 ^ bdef)))
			bdef1 := (bdef | d)
			ladr1 := alOr(
				hasLadr,
				func() any {
					return alOr(
						alAnd(alEq(op, alSym("adr-lbl")), func() any { return xaBeA64PeepLocalLblP(nth(2, ins)) }),
						func() any {
							return alAnd(
								(alEq(op, alSym("bl")) || alEq(op, alSym("u64-lbl")) || alEq(op, alSym("addr"))),
								func() any {
									return xaBeA64PeepLocalLblP(alHead(alTail(ins)))
								},
							)
						},
					)
				},
			)
			sc1 := func() any {
				if (alEq(op, alSym("str-x")) && alEqual(nth(2, ins), 28) && alEqual(nth(3, ins), 224)) {
					return alEqual(nth(1, ins), 31)
				} else if (alEq(op, alSym("bl")) || alEq(op, alSym("blr"))) {
					return nil
				} else {
					return seenClr
				}
			}()
			return xaBeA64PeepSplitBlksEx(
				r1,
				bid,
				alCons(ins, curRev),
				true,
				sc1,
				buse1,
				bdef1,
				blUse,
				trapLive,
				callUseM,
				rawMvP,
				ladr1,
				lblM,
				acc,
			)
		}
	}
}

// Legacy single-ABI wrapper for `xa-be-a64-peep-split-blks-ex` (`raw-mv-p = nil`).
func xaBeA64PeepSplitBlks(xs any, bid any, curRev any, curNonlbl any, seenClr any, buse any, bdef any, blUse any, trapLive any, callUseM any, hasLadr any, lblM any, acc any) any {
	return xaBeA64PeepSplitBlksEx(
		xs,
		bid,
		curRev,
		curNonlbl,
		seenClr,
		buse,
		bdef,
		blUse,
		trapLive,
		callUseM,
		nil,
		hasLadr,
		lblM,
		acc,
	)
}

