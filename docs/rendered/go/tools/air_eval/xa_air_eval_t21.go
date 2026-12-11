// [Alien pure view (go) | 24 fns, 0 structs | 3 effectful]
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
	case AlPair:
		var n int64
		cur := v
		for p, ok := cur.(AlPair); ok; p, ok = cur.(AlPair) {
			n++
			cur = p.Tail
		}
		if s, ok := cur.([]any); ok {
			n += int64(len(s))
		}
		return n
	default:
		return 0
	}
}
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alValues(xs ...any) []any { return xs }

// Classifies a dereferenced value into one of the six supported vector families, or nil otherwise.
// local
func xaireVecxFam(v any) *AlSym {
	if vecp(v) {
		return alSym("vec")
	} else if i64Vecp(v) {
		return alSym("i64")
	} else if f64Vecp(v) {
		return alSym("f64")
	} else if f32Vecp(v) {
		return alSym("f32")
	} else if i32Vecp(v) {
		return alSym("i32")
	} else if u8Vecp(v) {
		return alSym("u8")
	} else {
		return nil
	}
}

// Returns the element count of a classified vector value.
// local
func xaireVecxLen(fam AlSym, v any) int64 {
	__xar_case_k := fam
	switch __xar_case_k {
	case alSym("vec"):
		return alLen(v)
	case alSym("i64"):
		return alLen(v)
	case alSym("f64"):
		return alLen(v)
	case alSym("f32"):
		return alLen(v)
	case alSym("i32"):
		return alLen(v)
	default:
		return alLen(v)
	}
}

// Returns the runtime maximum element count enforced for a vector family.
// local
func xaireVecxMax(fam AlSym) int64 {
	__xar_case_k := fam
	switch __xar_case_k {
	case alSym("vec"), alSym("i64"), alSym("f64"):
		return 33554432
	case alSym("f32"), alSym("i32"):
		return 134217724
	default:
		return 268435456
	}
}

// Returns a native-style type name for a value (virtual wrapper or host value) in f64 conversion errors.
// local
func xaireVecxTypeName(v any, mem XaaeMemMap) string {
	vn := xaireVirtualTypeName(v, mem)
	if (!(vn == nil)) {
		return vn
	} else if (v == nil) {
		return "nil"
	} else if alEq(v, true) {
		return "bool"
	} else if symbolp(v) {
		return "symbol"
	} else if stringp(v) {
		return "string"
	} else if vecp(v) {
		return "vec"
	} else if i64Vecp(v) {
		return "i64-vec"
	} else if f64Vecp(v) {
		return "f64-vec"
	} else if f32Vecp(v) {
		return "f32-vec"
	} else if i32Vecp(v) {
		return "i32-vec"
	} else if u8Vecp(v) {
		return "u8-vec"
	} else if mapp(v) {
		return "map"
	} else if pairp(v) {
		return "pair"
	} else if alTruthy(slicep(v)) {
		return "slice"
	} else if alTruthy(pidp(v)) {
		return "pid"
	} else if alTruthy(functionp(v)) {
		return "function"
	} else {
		return "object"
	}
}

// Tail-recursively copies `cnt` boxed vector slots from `src[s-off..]` into unique `dst[d-off..]`.
// local
// !unique: dst: !vec, -> !vec
func xaireVecxCopyVec(dst []any, src []any, sOff int64, dOff int64, cnt int64) []any {
	if (cnt <= 0) {
		return dst
	} else {
		return xaireVecxCopyVec(
			vecSet(dst, dOff, alVecRef(src, sOff)),
			src,
			alWrap((sOff + 1)),
			alWrap((dOff + 1)),
			alWrap((cnt - 1)),
		)
	}
}

// Tail-recursively copies `cnt` i64-vec lanes from `src[s-off..]` into unique `dst[d-off..]`.
// local
// !unique: dst: !i64-vec, -> !i64-vec
func xaireVecxCopyI64(dst []int64, src []int64, sOff int64, dOff int64, cnt int64) []int64 {
	if (cnt <= 0) {
		return dst
	} else {
		return xaireVecxCopyI64(
			i64VecSet(dst, dOff, alVecRef(src, sOff)),
			src,
			alWrap((sOff + 1)),
			alWrap((dOff + 1)),
			alWrap((cnt - 1)),
		)
	}
}

// Tail-recursively copies `cnt` f64-vec lanes from `src[s-off..]` into unique `dst[d-off..]`.
// local
// !unique: dst: !f64-vec, -> !f64-vec
func xaireVecxCopyF64(dst []float64, src []float64, sOff int64, dOff int64, cnt int64) []float64 {
	if (cnt <= 0) {
		return dst
	} else {
		return xaireVecxCopyF64(
			f64VecSet(dst, dOff, alVecRef(src, sOff)),
			src,
			alWrap((sOff + 1)),
			alWrap((dOff + 1)),
			alWrap((cnt - 1)),
		)
	}
}

// Tail-recursively copies `cnt` f32-vec lanes from `src[s-off..]` into unique `dst[d-off..]`.
// local
// !unique: dst: !f32-vec, -> !f32-vec
func xaireVecxCopyF32(dst []float32, src []float32, sOff int64, dOff int64, cnt int64) []float32 {
	if (cnt <= 0) {
		return dst
	} else {
		return xaireVecxCopyF32(
			f32VecSet(dst, dOff, alVecRef(src, sOff)),
			src,
			alWrap((sOff + 1)),
			alWrap((dOff + 1)),
			alWrap((cnt - 1)),
		)
	}
}

// Tail-recursively copies `cnt` i32-vec lanes from `src[s-off..]` into unique `dst[d-off..]`.
// local
// !unique: dst: !i32-vec, -> !i32-vec
func xaireVecxCopyI32(dst []int32, src []int32, sOff int64, dOff int64, cnt int64) []int32 {
	if (cnt <= 0) {
		return dst
	} else {
		return xaireVecxCopyI32(
			i32VecSet(dst, dOff, alVecRef(src, sOff)),
			src,
			alWrap((sOff + 1)),
			alWrap((dOff + 1)),
			alWrap((cnt - 1)),
		)
	}
}

// Tail-recursively copies `cnt` u8-vec lanes from `src[s-off..]` into unique `dst[d-off..]`.
// local
// !unique: dst: !u8-vec, -> !u8-vec
func xaireVecxCopyU8(dst []uint8, src []uint8, sOff int64, dOff int64, cnt int64) []uint8 {
	if (cnt <= 0) {
		return dst
	} else {
		return xaireVecxCopyU8(
			u8VecSet(dst, dOff, alVecRef(src, sOff)),
			src,
			alWrap((sOff + 1)),
			alWrap((dOff + 1)),
			alWrap((cnt - 1)),
		)
	}
}

// Allocates a fresh vector of `fam` containing `a[0..na)` followed by `b[0..nb)`.
// local
func xaireVecxAppendFam(fam AlSym, a any, b any, na int64, nb int64) any {
	tot := alWrap((na + nb))
	__xar_case_k := fam
	switch __xar_case_k {
	case alSym("vec"):
		return xaireVecxCopyVec(xaireVecxCopyVec(vecMake(tot, nil), a, 0, 0, na), b, 0, na, nb)
	case alSym("i64"):
		return xaireVecxCopyI64(xaireVecxCopyI64(i64VecMake(tot, 0), a, 0, 0, na), b, 0, na, nb)
	case alSym("f64"):
		return xaireVecxCopyF64(xaireVecxCopyF64(f64VecMake(tot, 0.0), a, 0, 0, na), b, 0, na, nb)
	case alSym("f32"):
		return xaireVecxCopyF32(xaireVecxCopyF32(f32VecMake(tot, 0.0), a, 0, 0, na), b, 0, na, nb)
	case alSym("i32"):
		return xaireVecxCopyI32(xaireVecxCopyI32(i32VecMake(tot, 0), a, 0, 0, na), b, 0, na, nb)
	default:
		return xaireVecxCopyU8(xaireVecxCopyU8(u8VecMake(tot, 0), a, 0, 0, na), b, 0, na, nb)
	}
}

// Allocates a fresh vector of `fam` containing `v[0..n)` followed by validated element `x`.
// local
func xaireVecxPushFam(fam AlSym, v any, n int64, x any) any {
	tot := alWrap((n + 1))
	__xar_case_k := fam
	switch __xar_case_k {
	case alSym("vec"):
		return vecSet(xaireVecxCopyVec(vecMake(tot, nil), v, 0, 0, n), n, x)
	case alSym("i64"):
		return i64VecSet(xaireVecxCopyI64(i64VecMake(tot, 0), v, 0, 0, n), n, x)
	case alSym("f64"):
		return f64VecSet(xaireVecxCopyF64(f64VecMake(tot, 0.0), v, 0, 0, n), n, x)
	case alSym("f32"):
		return f32VecSet(xaireVecxCopyF32(f32VecMake(tot, 0.0), v, 0, 0, n), n, x)
	case alSym("i32"):
		return i32VecSet(xaireVecxCopyI32(i32VecMake(tot, 0), v, 0, 0, n), n, x)
	default:
		return u8VecSet(xaireVecxCopyU8(u8VecMake(tot, 0), v, 0, 0, n), n, x)
	}
}

// Allocates a fresh vector of `fam` containing the slice `v[lo..lo+cnt)`.
// local
func xaireVecxSubFam(fam AlSym, v any, lo int64, cnt int64) any {
	__xar_case_k := fam
	switch __xar_case_k {
	case alSym("vec"):
		return xaireVecxCopyVec(vecMake(cnt, nil), v, lo, 0, cnt)
	case alSym("i64"):
		return xaireVecxCopyI64(i64VecMake(cnt, 0), v, lo, 0, cnt)
	case alSym("f64"):
		return xaireVecxCopyF64(f64VecMake(cnt, 0.0), v, lo, 0, cnt)
	case alSym("f32"):
		return xaireVecxCopyF32(f32VecMake(cnt, 0.0), v, lo, 0, cnt)
	case alSym("i32"):
		return xaireVecxCopyI32(i32VecMake(cnt, 0), v, lo, 0, cnt)
	default:
		return xaireVecxCopyU8(u8VecMake(cnt, 0), v, lo, 0, cnt)
	}
}

// Validates an element for `vec-push` according to the family's exact `<k>-set` conversion rules.
// local
func xaireVecxChkElem(fam AlSym, rawX any, dgen XaaeGenSet, agen XaaeIntMap, mem XaaeMemMap) (any, any) {
	if alEq(fam, alSym("vec")) {
		return true, rawX
	} else {
		return xaireOkStar(
			(x(xairePackedDeref(rawX, dgen, agen, mem)))(),
			func() any {
				__xar_case_k := fam
				switch __xar_case_k {
				case alSym("i64"):
					if ((!alTruthy(xaireRawP(x))) &&
						numberp(x) &&
						(!f64p(x)) &&
						(x >= -9223372036854775808) &&
						(x <= 9223372036854775807)) {
						return alValues(true, x)
					} else {
						return xaireTrap("type", "Expected integer")
					}
				case alSym("f64"):
					if ((!alTruthy(xaireRawP(x))) && (f64p(x) || numberp(x))) {
						return alValues(true, x)
					} else {
						return xaireTrap("type", alCat("expected an f64 value, got ", xaireVecxTypeName(x, mem)))
					}
				case alSym("f32"):
					if ((!alTruthy(xaireRawP(x))) && (f64p(x) || numberp(x))) {
						return alValues(true, x)
					} else {
						return xaireTrap("type", "Expected integer")
					}
				case alSym("i32"):
					if (alTruthy(xaireRawP(x)) || (!numberp(x)) || f64p(x)) {
						return xaireTrap("type", "Expected integer")
					} else if ((x < -2147483648) || (x > 2147483647)) {
						return xaireTrap("type", "i32 element out of range (expected -2147483648..2147483647)")
					} else {
						return alValues(true, x)
					}
				default:
					if (alTruthy(xaireRawP(x)) || (!numberp(x)) || f64p(x)) {
						return xaireTrap("type", "Expected integer")
					} else if ((x < 0) || (x > 255)) {
						return xaireTrap("type", "u8 element out of range (expected 0..255)")
					} else {
						return alValues(true, x)
					}
				}
			}(),
		)
	}
}

// Requires a tagged 61-bit fixnum index for slicing forms, trapping with Runtime type error otherwise.
// local
func xaireVecxReqFx(v any, dgen XaaeGenSet, agen XaaeIntMap, mem XaaeMemMap) any {
	return xaireOkStar(
		(dv(xairePackedDeref(v, dgen, agen, mem)))(),
		func() any { if ((!alTruthy(xaireRawP(dv))) && (!f64p(dv)) && alTruthy(xaireFixnumP(dv))) { return alValues(true, dv) }; return xaireTrap("type", "Runtime type error") }(),
	)
}

// Executes `rt_b_vecx_append`: checks arg0 kind, arg1 matching family, and family size limit before copying.
// local
func xaireRtVecxAppend(vals XaaeAnyList, st XaaeState) any {
	return xaireWithRtCtx(
		xaireReqArity(
			2,
			"rt_b_vecx_append",
			vals,
			xaireOkStar(
				(a(xairePackedDeref(nth(0, vals), dgen, agen, mem)))(),
				func() any {
					fa := xaireVecxFam(a)
					if (fa == nil) {
						return xaireTrap("type", "Runtime type error")
					} else {
						return xaireOkStar(
							(b(xairePackedDeref(nth(1, vals), dgen, agen, mem)))(),
							func() any {
								fb := xaireVecxFam(b)
								if (!(alEq(fa, fb))) {
									return xaireTrap("type", "Runtime type error")
								} else {
									na := xaireVecxLen(fa, a)
									nb := xaireVecxLen(fa, b)
									if ((na + nb) > xaireVecxMax(fa)) {
										return xaireTrap("bounds", "Index out of bounds")
									} else {
										return alValues(true, []any{xaireWrapArena(xaireVecxAppendFam(fa, a, b, na, nb), astk)})
									}
								}
							}(),
						)
					}
				}(),
			),
		),
	)
}

// Executes `rt_b_vecx_push`: checks arg0 kind, element conversion, and family size limit before copying.
// local
func xaireRtVecxPush(vals XaaeAnyList, st XaaeState) any {
	return xaireWithRtCtx(
		xaireReqArity(
			2,
			"rt_b_vecx_push",
			vals,
			xaireOkStar(
				(v(xairePackedDeref(nth(0, vals), dgen, agen, mem)))(),
				func() any {
					fam := xaireVecxFam(v)
					if (fam == nil) {
						return xaireTrap("type", "Runtime type error")
					} else {
						return xaireOkStar(
							(x(xaireVecxChkElem(fam, nth(1, vals), dgen, agen, mem)))(),
							func() any {
								n := xaireVecxLen(fam, v)
								if ((n + 1) > xaireVecxMax(fam)) {
									return xaireTrap("bounds", "Index out of bounds")
								} else {
									return alValues(true, []any{xaireWrapArena(xaireVecxPushFam(fam, v, n, x), astk)})
								}
							}(),
						)
					}
				}(),
			),
		),
	)
}

// Executes `rt_b_vecx_sub`: checks arg0 kind, fixnum lo/hi, and 0 <= lo <= hi <= len before copying.
// local
func xaireRtVecxSub(vals XaaeAnyList, st XaaeState) any {
	return xaireWithRtCtx(
		xaireReqArity(
			3,
			"rt_b_vecx_sub",
			vals,
			xaireOkStar(
				(v(xairePackedDeref(nth(0, vals), dgen, agen, mem)))(),
				func() any {
					fam := xaireVecxFam(v)
					if (fam == nil) {
						return xaireTrap("type", "Runtime type error")
					} else {
						return xaireOkStar(
							(lo(xaireVecxReqFx(nth(1, vals), dgen, agen, mem)))(hi(xaireVecxReqFx(nth(2, vals), dgen, agen, mem))),
							func() any {
								n := xaireVecxLen(fam, v)
								if ((lo < 0) || (hi < lo) || (hi > n)) {
									return xaireTrap("bounds", "Index out of bounds")
								} else {
									return alValues(true, []any{xaireWrapArena(xaireVecxSubFam(fam, v, lo, alWrap((hi - lo))), astk)})
								}
							}(),
						)
					}
				}(),
			),
		),
	)
}

// Executes `rt_b_vecx_take` or `rt_b_vecx_drop`: checks arg0 kind, fixnum k, and 0 <= k <= len before slicing.
// local
func xaireRtVecxTakeDrop(isTake bool, rname string, vals XaaeAnyList, st XaaeState) any {
	return xaireWithRtCtx(
		xaireReqArity(
			2,
			rname,
			vals,
			xaireOkStar(
				(v(xairePackedDeref(nth(0, vals), dgen, agen, mem)))(),
				func() any {
					fam := xaireVecxFam(v)
					if (fam == nil) {
						return xaireTrap("type", "Runtime type error")
					} else {
						return xaireOkStar(
							(k(xaireVecxReqFx(nth(1, vals), dgen, agen, mem)))(),
							func() any {
								n := xaireVecxLen(fam, v)
								if ((k < 0) || (k > n)) {
									return xaireTrap("bounds", "Index out of bounds")
								} else {
									lo := func() any { if alTruthy(isTake) { return 0 }; return k }()
									cnt := func() any { if alTruthy(isTake) { return k }; return alWrap((n - k)) }()
									return alValues(true, []any{xaireWrapArena(xaireVecxSubFam(fam, v, lo, cnt), astk)})
								}
							}(),
						)
					}
				}(),
			),
		),
	)
}

// Executes `rt_b_vecx_tail`: checks arg0 kind and 1 <= len before returning slice [1, len).
// local
func xaireRtVecxTail(vals XaaeAnyList, st XaaeState) any {
	return xaireWithRtCtx(
		xaireReqArity(
			1,
			"rt_b_vecx_tail",
			vals,
			xaireOkStar(
				(v(xairePackedDeref(nth(0, vals), dgen, agen, mem)))(),
				func() any {
					fam := xaireVecxFam(v)
					if (fam == nil) {
						return xaireTrap("type", "Runtime type error")
					} else {
						n := xaireVecxLen(fam, v)
						if (n < 1) {
							return xaireTrap("bounds", "Index out of bounds")
						} else {
							return alValues(true, []any{xaireWrapArena(xaireVecxSubFam(fam, v, 1, alWrap((n - 1))), astk)})
						}
					}
				}(),
			),
		),
	)
}

// Dispatches the six Wave-T21 Pillar C vector runtime labels for direct and first-class calls.
func xaireRtVecx(rname string, vals XaaeAnyList, st XaaeState) any {
	__xar_case_k := rname
	switch __xar_case_k {
	case "rt_b_vecx_append":
		return xaireRtVecxAppend(vals, st)
	case "rt_b_vecx_push":
		return xaireRtVecxPush(vals, st)
	case "rt_b_vecx_sub":
		return xaireRtVecxSub(vals, st)
	case "rt_b_vecx_take":
		return xaireRtVecxTakeDrop(true, rname, vals, st)
	case "rt_b_vecx_drop":
		return xaireRtVecxTakeDrop(nil, rname, vals, st)
	case "rt_b_vecx_tail":
		return xaireRtVecxTail(vals, st)
	default:
		return xaireTrap("user", alCat("unknown runtime routine: ", rname))
	}
}

// Self-test group 20a: six-family value parity, fresh empty results, tailcall.rt, and first-class closures.
// local
// !caps: (!io !try)
func xaireTests20aValues(acc XaaeStList) XaaeStList {
	mVec := "(air-module m_t21a\n                   (func tail_wrap ((v val)) -> (val)\n                     (block entry ((v val))\n                       (tailcall.rt (sym rt_b_vecx_tail) v)))\n                   (func xa_main () -> (val)\n                     (block entry ()\n                       (= c1 (h.const 1)) (= c2 (h.const 2)) (= c3 (h.const 3)) (= c4 (h.const 4))\n                       (= c0 (h.const 0))\n                       (= va (call.rt (sym rt_b_vec) c1 c2))\n                       (= vb (call.rt (sym rt_b_vec) c3))\n                       (= ap (call.rt (sym rt_b_vecx_append) va vb))\n                       (= pu (call.rt (sym rt_b_vecx_push) ap c4))\n                       (= su (call.rt (sym rt_b_vecx_sub) pu c1 c3))\n                       (= tk (call.rt (sym rt_b_vecx_take) pu c2))\n                       (= dr (call.rt (sym rt_b_vecx_drop) pu c2))\n                       (= tl (call tail_wrap pu))\n                       (= e1 (call.rt (sym rt_b_vecx_sub) va c0 c0))\n                       (= e2 (call.rt (sym rt_b_vecx_sub) va c0 c0))\n                       (= clo_ap (h.clo.new __xa_b_vec-append))\n                       (= ap2 (call.clo clo_ap va vb))\n                       (= clo_pu (h.clo.new vec-push))\n                       (= pu2 (call.clo clo_pu ap2 c4))\n                       (= clo_eq (h.clo.new __xa_b_eq))\n                       (= fresh (call.clo clo_eq e1 e2))\n                       (= r (call.rt (sym rt_b_vec) ap pu su tk dr tl pu2 fresh))\n                       (ret r))))"
	mPackedOk := "(air-module m_t21b\n                         (func xa_main () -> (val)\n                           (block entry ()\n                             (= c0 (h.const 0)) (= c1 (h.const 1)) (= c2 (h.const 2))\n                             (= c10 (h.const 10)) (= c20 (h.const 20)) (= c255 (h.const 255))\n                             (= f1 (call.rt (sym rt_b_f64) c1)) (= f2 (call.rt (sym rt_b_f64) c2))\n                             (= i64a (call.rt (sym rt_b_i64_vec_make) c1 c10))\n                             (= i64p (call.rt (sym rt_b_vecx_push) i64a c20))\n                             (= i64t (call.rt (sym rt_b_vecx_tail) i64p))\n                             (= f64a (call.rt (sym rt_b_f64_vec_make) c1 f1))\n                             (= f64b (call.rt (sym rt_b_vecx_append) f64a f64a))\n                             (= f64p (call.rt (sym rt_b_vecx_push) f64b f2))\n                             (= f32a (call.rt (sym rt_b_f32_vec_make) c1 f1))\n                             (= f32p (call.rt (sym rt_b_vecx_push) f32a f2))\n                             (= i32a (call.rt (sym rt_b_i32_vec_make) c1 c10))\n                             (= i32p (call.rt (sym rt_b_vecx_push) i32a c20))\n                             (= u8a (call.rt (sym rt_b_u8_vec_make) c1 c10))\n                             (= u8p (call.rt (sym rt_b_vecx_push) u8a c255))\n                             (= clo_tk (h.clo.new __xa_b_vec-take))\n                             (= u8tk (call.clo clo_tk u8p c1))\n                             (= clo_dr (h.clo.new __xa_b_vec-drop))\n                             (= u8dr (call.clo clo_dr u8p c1))\n                             (= clo_su (h.clo.new __xa_b_vec-sub))\n                             (= i32su (call.clo clo_su i32p c1 c2))\n                             (= clo_tl (h.clo.new __xa_b_vec-tail))\n                             (= f32tl (call.clo clo_tl f32p))\n                             (= i64_v (call.rt (sym rt_b_i64_vec_ref) i64t c0))\n                             (= f64_v (call.rt (sym rt_b_f64_vec_ref) f64p c2))\n                             (= f32_v (call.rt (sym rt_b_f32_vec_ref) f32tl c0))\n                             (= i32_v (call.rt (sym rt_b_i32_vec_ref) i32su c0))\n                             (= u8_0 (call.rt (sym rt_b_u8_vec_ref) u8tk c0))\n                             (= u8_1 (call.rt (sym rt_b_u8_vec_ref) u8dr c0))\n                             (= r (call.rt (sym rt_b_vec) i64_v f64_v f32_v i32_v u8_0 u8_1))\n                             (ret r))))"
	__th_1 := acc
	__th_2 := xaireStCheck(
		"65a.t21c_vecx_vec_ops_and_fresh",
		mVec,
		"xa_main",
		nil,
		20000,
		nil,
		alSym("done"),
		"#(#(1 2 3) #(1 2 3 4) #(2 3) #(1 2) #(3 4) #(2 3 4) #(1 2 3 4) nil)",
		__th_1,
	)
	return xaireStCheck(
		"65b.t21c_vecx_packed_six_families",
		mPackedOk,
		"xa_main",
		nil,
		20000,
		nil,
		alSym("done"),
		"#(20 2.0 2.0 20 10 255)",
		__th_2,
	)
}

// Self-test group 20b: exact signed 64-bit i64-vec lane bounds and all five error precedence levels.
// local
// !caps: (!io !try)
func xaireTests20bSigned64AndErrors(acc XaaeStList) XaaeStList {
	mS64 := "(air-module m_t21c\n                   (func th_hi () -> (val)\n                     (block entry ()\n                       (= c0 (h.const 0)) (= iv (call.rt (sym rt_b_i64_vec_make) c0 c0))\n                       (= hi (call.rt (sym rt_b_string_to_number) (str \"9223372036854775808\")))\n                       (= r (call.rt (sym rt_b_vecx_push) iv hi)) (ret r)))\n                   (func th_lo () -> (val)\n                     (block entry ()\n                       (= c0 (h.const 0)) (= iv (call.rt (sym rt_b_i64_vec_make) c0 c0))\n                       (= lo (call.rt (sym rt_b_string_to_number) (str \"-9223372036854775809\")))\n                       (= r (call.rt (sym rt_b_vecx_push) iv lo)) (ret r)))\n                   (func xa_main () -> (val)\n                     (block entry ()\n                       (= c0 (h.const 0)) (= c1 (h.const 1))\n                       (= iv0 (call.rt (sym rt_b_i64_vec_make) c0 c0))\n                       (= mx (call.rt (sym rt_b_string_to_number) (str \"9223372036854775807\")))\n                       (= mn (call.rt (sym rt_b_string_to_number) (str \"-9223372036854775808\")))\n                       (= iv1 (call.rt (sym rt_b_vecx_push) iv0 mx))\n                       (= iv2 (call.rt (sym rt_b_vecx_push) iv1 mn))\n                       (= v0 (call.rt (sym rt_b_i64_vec_ref) iv2 c0))\n                       (= v1 (call.rt (sym rt_b_i64_vec_ref) iv2 c1))\n                       (= c_hi (h.clo.new th_hi)) (= e_hi (call.rt (sym rt_b_xa_try) c_hi))\n                       (= c_lo (h.clo.new th_lo)) (= e_lo (call.rt (sym rt_b_xa_try) c_lo))\n                       (= r (call.rt (sym rt_b_vec) v0 v1 e_hi e_lo))\n                       (ret r))))"
	mPrec := "(air-module m_t21d\n                    (func th_kind () -> (val)\n                      (block entry () (= c1 (h.const 1)) (= r (call.rt (sym rt_b_vecx_append) c1 c1)) (ret r)))\n                    (func th_fam () -> (val)\n                      (block entry ()\n                        (= c0 (h.const 0))\n                        (= v (call.rt (sym rt_b_vec)))\n                        (= iv (call.rt (sym rt_b_i64_vec_make) c0 c0))\n                        (= r (call.rt (sym rt_b_vecx_append) v iv)) (ret r)))\n                    (func th_sub_prec () -> (val)\n                      (block entry ()\n                        (= c1 (h.const 1)) (= cm1 (h.const -1)) (= s (h.const (str \"bad\")))\n                        (= v (call.rt (sym rt_b_vec) c1))\n                        (= r (call.rt (sym rt_b_vecx_sub) v cm1 s)) (ret r)))\n                    (func th_take_big () -> (val)\n                      (block entry ()\n                        (= c1 (h.const 1)) (= v (call.rt (sym rt_b_vec) c1))\n                        (= big (call.rt (sym rt_b_string_to_number) (str \"1152921504606846976\")))\n                        (= r (call.rt (sym rt_b_vecx_take) v big)) (ret r)))\n                    (func th_oob () -> (val)\n                      (block entry ()\n                        (= c1 (h.const 1)) (= cm1 (h.const -1))\n                        (= v (call.rt (sym rt_b_vec) c1))\n                        (= r (call.rt (sym rt_b_vecx_sub) v cm1 c1)) (ret r)))\n                    (func th_tail_empty () -> (val)\n                      (block entry ()\n                        (= v (call.rt (sym rt_b_vec)))\n                        (= r (call.rt (sym rt_b_vecx_tail) v)) (ret r)))\n                    (func th_u8_rng () -> (val)\n                      (block entry ()\n                        (= c0 (h.const 0)) (= c256 (h.const 256))\n                        (= v (call.rt (sym rt_b_u8_vec_make) c0 c0))\n                        (= r (call.rt (sym rt_b_vecx_push) v c256)) (ret r)))\n                    (func th_i32_rng () -> (val)\n                      (block entry ()\n                        (= c0 (h.const 0))\n                        (= big (call.rt (sym rt_b_string_to_number) (str \"2147483648\")))\n                        (= v (call.rt (sym rt_b_i32_vec_make) c0 c0))\n                        (= r (call.rt (sym rt_b_vecx_push) v big)) (ret r)))\n                    (func th_f64_conv () -> (val)\n                      (block entry ()\n                        (= c0 (h.const 0)) (= f0 (call.rt (sym rt_b_f64) c0))\n                        (= v (call.rt (sym rt_b_f64_vec_make) c0 f0))\n                        (= s (h.const (str \"no\")))\n                        (= r (call.rt (sym rt_b_vecx_push) v s)) (ret r)))\n                    (func th_f32_conv () -> (val)\n                      (block entry ()\n                        (= c0 (h.const 0)) (= f0 (call.rt (sym rt_b_f64) c0))\n                        (= v (call.rt (sym rt_b_f32_vec_make) c0 f0))\n                        (= s (h.const (str \"no\")))\n                        (= r (call.rt (sym rt_b_vecx_push) v s)) (ret r)))\n                    (func xa_main () -> (val)\n                      (block entry ()\n                        (= t0 (h.clo.new th_kind)) (= r0 (call.rt (sym rt_b_xa_try) t0))\n                        (= t1 (h.clo.new th_fam)) (= r1 (call.rt (sym rt_b_xa_try) t1))\n                        (= t2 (h.clo.new th_sub_prec)) (= r2 (call.rt (sym rt_b_xa_try) t2))\n                        (= t3 (h.clo.new th_take_big)) (= r3 (call.rt (sym rt_b_xa_try) t3))\n                        (= t4 (h.clo.new th_oob)) (= r4 (call.rt (sym rt_b_xa_try) t4))\n                        (= t5 (h.clo.new th_tail_empty)) (= r5 (call.rt (sym rt_b_xa_try) t5))\n                        (= t6 (h.clo.new th_u8_rng)) (= r6 (call.rt (sym rt_b_xa_try) t6))\n                        (= t7 (h.clo.new th_i32_rng)) (= r7 (call.rt (sym rt_b_xa_try) t7))\n                        (= t8 (h.clo.new th_f64_conv)) (= r8 (call.rt (sym rt_b_xa_try) t8))\n                        (= t9 (h.clo.new th_f32_conv)) (= r9 (call.rt (sym rt_b_xa_try) t9))\n                        (= out (call.rt (sym rt_b_vec) r0 r1 r2 r3 r4 r5 r6 r7 r8 r9))\n                        (ret out))))"
	__th_1 := acc
	__th_2 := xaireStCheck(
		"65c.t21c_vecx_signed64_exact",
		mS64,
		"xa_main",
		nil,
		20000,
		nil,
		alSym("done"),
		"#(9223372036854775807 -9223372036854775808 #(err \"Expected integer\") #(err \"Expected integer\"))",
		__th_1,
	)
	return xaireStCheck(
		"65d.t21c_vecx_error_precedence",
		mPrec,
		"xa_main",
		nil,
		30000,
		nil,
		alSym("done"),
		"#(#(err \"Runtime type error\") #(err \"Runtime type error\") #(err \"Runtime type error\") #(err \"Runtime type error\") #(err \"Index out of bounds\") #(err \"Index out of bounds\") #(err \"u8 element out of range (expected 0..255)\") #(err \"i32 element out of range (expected -2147483648..2147483647)\") #(err \"expected an f64 value, got string\") #(err \"Expected integer\"))",
		__th_2,
	)
}

// Runs the Wave-T21 Pillar C AIR-eval self-test group (part 20).
// !caps: (!io !try)
func xaireTests20T21(acc XaaeStList) XaaeStList {
	__th_1 := acc
	__th_2 := xaireTests20aValues(__th_1)
	return xaireTests20bSigned64AndErrors(__th_2)
}

