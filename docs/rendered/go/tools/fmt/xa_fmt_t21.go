// [Alien pure view (go) | 16 fns, 0 structs | 1 effectful]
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
	case AlPair:
		y, ok := b.(AlPair)
		return ok && alEqual(x.Head, y.Head) && alEqual(x.Tail, y.Tail)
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
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alValues(xs ...any) []any { return xs }

// Recognize the six Pillar C vector builtins as core symbols safe under opaque imports (not pure-duplicable).
func xafT21VecBuiltinP(s string) bool {
	return (alEqual(s, "vec-append") ||
		alEqual(s, "vec-push") ||
		alEqual(s, "vec-sub") ||
		alEqual(s, "vec-take") ||
		alEqual(s, "vec-drop") ||
		alEqual(s, "vec-tail"))
}

// Recognize polymorphic two-argument length-indexed vector type heads (`vec`, `!vec`, `&vec`, `pvec`).
func xafT21PolyVecHeadP(hn string) bool {
	return (alEqual(hn, "vec") || alEqual(hn, "!vec") || alEqual(hn, "&vec") || alEqual(hn, "pvec"))
}

// Recognize specialized one-argument length-indexed packed vector type heads across plain, `!`, and `&` forms.
func xafT21PackedVecHeadP(hn string) bool {
	return (alEqual(hn, "i64-vec") ||
		alEqual(hn, "!i64-vec") ||
		alEqual(hn, "&i64-vec") ||
		alEqual(hn, "f64-vec") ||
		alEqual(hn, "!f64-vec") ||
		alEqual(hn, "&f64-vec") ||
		alEqual(hn, "f32-vec") ||
		alEqual(hn, "!f32-vec") ||
		alEqual(hn, "&f32-vec") ||
		alEqual(hn, "i32-vec") ||
		alEqual(hn, "!i32-vec") ||
		alEqual(hn, "&i32-vec") ||
		alEqual(hn, "u8-vec") ||
		alEqual(hn, "!u8-vec") ||
		alEqual(hn, "&u8-vec"))
}

// Recognize any length-indexed vector type constructor head.
func xafT21VecnHeadP(hn string) bool {
	return (alTruthy(xafT21PolyVecHeadP(hn)) || alTruthy(xafT21PackedVecHeadP(hn)))
}

// Recognize a linear length arithmetic operator head (`+`, `-`, `*`).
// local
func xafT21LenOpP(hn string) bool {
	return (alEqual(hn, "+") || alEqual(hn, "-") || alEqual(hn, "*"))
}

// Check whether a CST node is a syntactically well-shaped compound length expression (`+`, `-`, `*` tree).
func xafT21LenExprNodeP(nd []any) bool {
	return (alEq(alAt(nd, 0), alSym("list")) &&
		alTruthy(func() any {
			items := alAt(nd, 1)
			return alAnd(
				pairp(items),
				func() any {
					return alAnd(
						pairp(alTail(items)),
						func() any {
							return alAnd(
								pairp(alTail(alTail(items))),
								func() any {
									return func() any {
										hn := xafSymLow(xafItemNode(alHead(items)))
										return alAnd(
											(!(hn == nil)),
											func() any {
												return alAnd(
													xafT21LenOpP(hn),
													func() any {
														return xafAllP(
															alTail(items),
															func(it any) any {
																cnd := xafItemNode(it)
																return alOr(alEq(alAt(cnd, 0), alSym("atom")), func() any { return xafT21LenExprNodeP(cnd) })
															},
														)
													},
												)
											},
										)
									}()
								},
							)
						},
					)
				},
			)
		}()))
}

// Check whether a compound length CST node is completely free of leading, inline, or trailing comments.
// local
func xafT21LenCmtFreeP(nd []any) bool {
	if alEq(alAt(nd, 0), alSym("atom")) {
		return true
	} else if alEq(alAt(nd, 0), alSym("list")) {
		return ((xafStripBlankTriv(alAt(nd, 2), nil) == nil) &&
			alTruthy(xafAllP(
				alAt(nd, 1),
				func(it any) any {
					return alAnd(
						(!alTruthy(xafItemHasCmtsP(it))),
						func() any {
							return xafT21LenCmtFreeP(xafItemNode(it))
						},
					)
				},
			)))
	} else {
		return nil
	}
}

// Render a comment-free CST item inside a compound length expression onto a single line.
// local
func xafT21FlatLenItem(src string, it []any, col int64) any {
	if alTruthy(xafItemHasCmtsP(it)) {
		return nil
	} else {
		return xafT21FlatLenNode(src, xafItemNode(it), col)
	}
}

// Join rendered child items of a comment-free compound length list with single spaces.
// local
func xafT21FlatLenList(src string, items [][]any, col int64, acc []string) any {
	if (items == nil) {
		return stringJoin(reverse(acc), " ")
	} else {
		part := xafT21FlatLenItem(src, alHead(items), col)
		if (part == nil) {
			return nil
		} else {
			return xafT21FlatLenList(
				src,
				alTail(items),
				alWrap((col + alWrap((alLen(part) + 1)))),
				alCons(part, acc),
			)
		}
	}
}

// Render a comment-free compound length CST node as a single line, or nil if comments or newlines block it.
func xafT21FlatLenNode(src string, nd []any, col int64) any {
	if alEq(alAt(nd, 0), alSym("list")) {
		if (!(xafStripBlankTriv(alAt(nd, 2), nil) == nil)) {
			return nil
		} else {
			inside := xafT21FlatLenList(src, alAt(nd, 1), alWrap((col + 1)), nil)
			if (inside == nil) {
				return nil
			} else {
				return alCat("(", inside, ")")
			}
		}
	} else {
		out := xafEmitNode(src, nd, col)
		if alTruthy(xafHasNl(out)) {
			return nil
		} else {
			return out
		}
	}
}

// Rebuild a comment-free compound length CST tree with `'t21-len` tags so the emitter always keeps it on one line.
// local
func xafT21TagLenItems(items [][]any, acc any) any {
	if (items == nil) {
		return reverse(acc)
	} else {
		it := alHead(items)
		cnd := xafItemNode(it)
		nnd := func() any { if alEq(alAt(cnd, 0), alSym("list")) { return xafT21TagLenNode(cnd) }; return cnd }()
		return xafT21TagLenItems(alTail(items), alCons(xafMkItem(nil, nnd, ""), acc))
	}
}

// Construct a synthetic `'t21-len`-tagged CST list node for a comment-free compound length expression.
// local
func xafT21TagLenNode(nd []any) []any {
	return []any{alSym("list"), xafT21TagLenItems(alAt(nd, 1), nil), nil, -1, -1, -1, alSym("t21-len")}
}

// Normalize a compound length slot onto one line when comment-free and not already canonical; preserve comments.
func xafT21XformLenNode(nd []any, src any) (any, any) {
	if ((!alTruthy(xafT21LenExprNodeP(nd))) || (!alTruthy(xafT21LenCmtFreeP(nd)))) {
		return nil, nd
	} else {
		st := xafNodeStart(nd)
		if ((st < 0) || (src == nil)) {
			return nil, nd
		} else {
			flat := xafT21FlatLenNode(src, nd, xafNodeCol(nd))
			orig := alSub(src, st, xafNodeEnd(nd))
			if ((!(flat == nil)) && (!(alEqual(flat, orig)))) {
				return true, xafT21TagLenNode(nd)
			} else {
				return nil, nd
			}
		}
	}
}

// Construct a rebuilt vector type node tagged `'t21-len` when comment-free so `(vec T (+ ...))` stays on one line.
// local
func xafT21RetVecnIf(chg bool, items [][]any, trail any, orig []any) any {
	if (!alTruthy(chg)) {
		return alValues(nil, orig)
	} else if ((xafStripBlankTriv(trail, nil) == nil) &&
		alTruthy(xafAllP(
			items,
			func(it any) any {
				return (!alTruthy(xafItemHasCmtsP(it)))
			},
		))) {
		return alValues(true, []any{alSym("list"), items, nil, -1, -1, -1, alSym("t21-len")})
	} else {
		return alValues(true, xafMkListNode(items, trail))
	}
}

// Transform a length-indexed vector type node, formatting its element type (if any) and keeping compound lengths on one line.
func xafT21XformVecnType(nd []any, items [][]any, bound any, flags any, src any) any {
	hdIt := alHead(items)
	hn := xafSymLow(xafItemNode(hdIt))
	args := alTail(items)
	argc := xafListLen(args)
	if (alTruthy(xafT21PolyVecHeadP(hn)) && (argc == 2)) {
		eIt := alHead(args)
		lIt := alHead(alTail(args))
		echg, e2 := xafXformTypeNode(xafItemNode(eIt), bound, flags)
		lchg, l2 := xafT21XformLenNode(xafItemNode(lIt), src)
		return xafT21RetVecnIf(
			alOr(echg, func() any { return lchg }),
			[]any{hdIt, xafItemWithNode(eIt, e2), xafItemWithNode(lIt, l2)},
			alAt(nd, 2),
			nd,
		)
	} else if (alTruthy(xafT21PackedVecHeadP(hn)) && (argc == 1)) {
		lIt := alHead(args)
		lchg, l2 := xafT21XformLenNode(xafItemNode(lIt), src)
		return xafT21RetVecnIf(lchg, []any{hdIt, xafItemWithNode(lIt, l2)}, alAt(nd, 2), nd)
	} else if (alTruthy(xafT21PolyVecHeadP(hn)) && (argc == 1)) {
		eIt := alHead(args)
		echg, e2 := xafXformTypeNode(xafItemNode(eIt), bound, flags)
		return xafRetListIf(echg, []any{hdIt, xafItemWithNode(eIt, e2)}, alAt(nd, 2), nd)
	} else {
		return alValues(nil, nd)
	}
}

// Exercise one-line compound length reflow, idempotence, comment preservation, refinement disambiguation, and builtin safety.
// !caps: (!io !fs !exec)
func xafRunWaveT21SelfTests() any {
	all := []any{true, true, true, true, nil, nil}
	fold := []any{true, true, true, true, true, nil}
	return xafAllPass(
		xafStCase(
			"t21c-compound-len-reflow-one-line",
			alCat("(def (concat-v M N) ((a (vec i64 M)) (b (vec i64 N)))\n", "  -> (vec i64 (+\n", "               M\n", "               N))\n", "  (vec-append a b))\n", "(def (tail-f N) ((v (f64-vec (+\n", "                               (* 2 N)\n", "                               1)))) -> (f64-vec (-\n", "                                                   (* 2 N)\n", "                                                   0))\n", "  (vec-tail v))\n"),
			alCat("(def (concat-v M N) ((a (vec i64 M)) (b (vec i64 N))) -> (vec i64 (+ M N))\n", "  (vec-append a b))\n", "(def (tail-f N) ((v (f64-vec (+ (* 2 N) 1)))) -> (f64-vec (- (* 2 N) 0))\n", "  (vec-tail v))\n"),
			all,
		),
		xafStCase(
			"t21c-long-compound-len-stays-one-line",
			alCat("(def (wide-concat a b c d e f g h) ((xs (vec i64 (+ 1 (* 2 a) b c d e f (+ g\n", "                                                                          h)))))\n", "  -> (vec i64 (+ 1 (* 2 a) b c d e f (+ g h)))\n", "  xs)\n"),
			alCat("(def (wide-concat a b c d e f g h) ((xs\n", "                                      (vec i64 (+ 1 (* 2 a) b c d e f (+ g h))))) -> (vec i64 (+ 1 (* 2 a) b c d e f (+ g h)))\n", "  xs)\n"),
			all,
		),
		xafStUnchanged(
			"t21c-all-families-and-disambig-idempotent",
			alCat("(def (six M N)\n", "  ((a (vec i64 (+ M N))) (b (!i64-vec (- (+ M N) 1))) (c (&f64-vec (* 2 N)))\n", "   (d (f32-vec (+ M (+ M 1)))) (e (!i32-vec (* N 3))) (f (&u8-vec (+ 1 M))))\n", "  -> (? (vec i64 (+ M N)))\n", "  (vec-append a (vec-push (vec-take a M) 1)))\n", "(def (nine a b c d e f g h) ((v (vec i64 (+ 1 (+ a b c d e f g h)))))\n", "  -> (vec i64 (+ 1 (+ a b c d e f g h)))\n", "  v)\n", "(def (bor-len M N) ((v (&vec i64 (+ M N)))) -> (vec i64 (- (+ M N) 1))\n", "  (vec-tail v))\n"),
			all,
		),
		xafStCmtOk(
			"t21c-compound-len-comments-preserved",
			alCat("(def (f M N)\n", "  ((v (vec i64 (+ M ; left\n", "                  N)))) ; right\n", "  -> (vec i64 (+ M N))\n", "  (let ((x (vec-take v M)))\n", "    (let ((y (vec-drop v M)))\n", "      (vec-append x y))))\n"),
			all,
		),
		xafStCase(
			"t21c-body-letstar-and-builtins-preserved",
			alCat("(def (join-sub M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N))\n", "  (let ((x (vec-sub a 0 M)))\n", "    (let ((y (vec-sub b 0 N)))\n", "      (vec-append x y))))\n"),
			alCat("(def (join-sub M N) ((a (i64-vec M)) (b (i64-vec N))) -> (i64-vec (+ M N))\n", "  (let* ((x (vec-sub a 0 M))\n", "         (y (vec-sub b 0 N)))\n", "    (vec-append x y)))\n"),
			all,
		),
		xafStUnchanged(
			"t21c-fold-macros-does-not-duplicate-vec-push",
			alCat("(defmacro dup2 (x) `(list ,x ,x))\n", "(def f ((v (vec i64))) -> (list (vec i64))\n", "  (list (vec-push v 1) (vec-push v 1)))\n"),
			fold,
		),
		xafStThreadTyping(
			"t21c-compound-uniq-and-bor-no-thread",
			all,
			"(import ext)\n",
			("(def (f-uniq M N) ((v (!vec i64 (+ M N)))) -> (!vec i64 (+ M N))")("v", "a", "b", true),
			("(def (f-bor M N) ((v (&f64-vec (+ M N)))) -> (f64-vec (+ M N))")("v", "a", "b", true),
		),
	)
}

