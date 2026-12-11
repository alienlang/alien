// [Alien pure view (go) | 13 fns, 0 structs | 1 effectful]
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
func alMapGetOr(m any, k any, d any) any {
	mp, ok := m.(map[any]any)
	if !ok {
		panic("map-get-or: expected map")
	}
	if v, found := mp[k]; found {
		return v
	}
	return d
}

// Recognize effect tokens without folding a unique type annotation into an effect argument.
// local
func xafT18bEffectTokenP(nd []any) bool {
	name := xafSymLow(nd)
	return ((!(name == nil)) &&
		(alLen(name) > 1) &&
		(alAt(name, 0) == 33) &&
		alTruthy(func() any {
			base := alSub(name, 1, alLen(name))
			return ((!alTruthy(member(
					base,
					[]any{
						"vec",
						"map",
						"record",
						"strbuf",
						"i64-vec",
						"f64-vec",
						"f32-vec",
						"i32-vec",
						"u8-vec",
						"unique",
					},
				))) &&
				(bytesFindByte(name, 0, 47) < 0))
		}()))
}

// Detect a direct effect argument or parameter, including a grouped effect list.
// local
func xafT18bEffectArgP(nd []any) bool {
	return (alTruthy(xafT18bEffectTokenP(nd)) ||
		(alEq(alAt(nd, 0), alSym("list")) &&
			pairp(alAt(nd, 1)) &&
			alTruthy(xafAllP(
				alAt(nd, 1),
				func(it any) any {
					return xafT18bEffectTokenP(xafItemNode(it))
				},
			))))
}

// Recognize the effect-parameter spelling, distinct from a concrete impl's !cap argument.
// local
func xafT18bEffectParamP(nd []any) bool {
	return (alTruthy(xafT18bEffectTokenP(nd)) && (!alTruthy(xafCapSymP(xafSymLow(nd)))))
}

// Identify the new impl prefix independently of the effect arguments in its target.
func xafT18bImplPrefixP(nd []any) bool {
	return (alEq(alAt(nd, 0), alSym("list")) &&
		pairp(alAt(nd, 1)) &&
		alTruthy(func() any {
			pre, whereIt, constraints := xafT15SplitWhere(alAt(nd, 1), nil)
			return alAnd(
				pairp(pre),
				func() any {
					return alAnd(
						xafAllP(pre, xafImplConsElemP),
						func() any {
							return alOr(
								((!(whereIt == nil)) && pairp(constraints)),
								func() any {
									return xafAnyP(
										pre,
										func(it any) any {
											return xafT18bEffectParamP(xafItemNode(it))
										},
									)
								},
							)
						},
					)
				},
			)
		}()))
}

// Render one header item inline only when doing so preserves every comment and quoted atom.
// local
func xafT18bHeaderItem(src string, it []any, col int64) any {
	if ((!(xafItemTriv(it) == nil)) || (alLen(xafItemEol(it)) > 0)) {
		return nil
	} else {
		return xafT18bHeaderNode(src, xafItemNode(it), col)
	}
}

// Reflow whitespace in a comment-free header, with no line-break budget for effect argument lists.
// local
func xafT18bHeaderList(src string, items [][]any, col int64, acc []string) any {
	if (items == nil) {
		return stringJoin(reverse(acc), " ")
	} else {
		part := xafT18bHeaderItem(src, alHead(items), col)
		if (part == nil) {
			return nil
		} else {
			return xafT18bHeaderList(
				src,
				alTail(items),
				alWrap((col + alWrap((alLen(part) + 1)))),
				alCons(part, acc),
			)
		}
	}
}

// Preserve ordinary atom spelling; fall back to the existing emitter for comment-bearing or complex headers.
// local
func xafT18bHeaderNode(src string, nd []any, col int64) any {
	if alEq(alAt(nd, 0), alSym("list")) {
		if (!(alAt(nd, 2) == nil)) {
			return nil
		} else {
			inside := xafT18bHeaderList(src, alAt(nd, 1), alWrap((col + 1)), nil)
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

// Find a direct effect argument or one within a supertrait / :where application.
// local
func xafT18bHeaderEffectP(nd []any) bool {
	return (alTruthy(xafT18bEffectArgP(nd)) ||
		(alEq(alAt(nd, 0), alSym("list")) &&
			alTruthy(xafAnyP(
				alAt(nd, 1),
				func(it any) any {
					return xafT18bHeaderEffectP(xafItemNode(it))
				},
			))))
}

// Flatten an effectful generic header only when width and trivia permit its normal inline layout.
func xafT18bFlatEffectHeader(src string, nd []any, col int64) any {
	if alTruthy(xafT18bHeaderEffectP(nd)) {
		return xafT18bHeaderNode(src, nd, col)
	} else {
		return nil
	}
}

// Hand the ordinary emitter the same item whenever comments, not width, need to break the line.
func xafT18bEmitTraitHdrItem(src string, it []any, col int64) string {
	nd := xafItemNode(it)
	flat := func() any { if alTruthy(xafT18bHeaderEffectP(nd)) { return xafT18bHeaderItem(src, it, col) }; return nil }()
	if (flat == nil) {
		return xafEmitItemBody(src, it, col)
	} else {
		return flat
	}
}

// Force a declaration rebuild only where a comment-free effect header is not already canonical.
func xafT18bTraitHdrChangeP(hdr [][]any, bound any) bool {
	src := alMapGetOr(bound, "__xaf_src__", "")
	return ((alLen(src) > 0) &&
		alTruthy(xafAnyP(
			hdr,
			func(it any) any {
				nd := xafItemNode(it)
				start := xafNodeStart(nd)
				stop := xafNodeEnd(nd)
				flat := func() any { if ((start >= 0) && alTruthy(xafT18bHeaderEffectP(nd))) { return xafT18bHeaderItem(src, it, xafNodeCol(nd)) }; return nil }()
				return ((!(flat == nil)) && (!(alEqual(flat, alSub(src, start, stop)))))
			},
		)))
}

// Rebuild only the receiver expression of a pack, leaving the effect-bearing trait spec as type syntax.
func xafT18bXformPack(nd any, items any, bound any, flags any) (any, any) {
	if (!(xafListLen(items) == 3)) {
		return nil, nd
	} else {
		receiver := nth(2, items)
		changed, value := xafXformNode(xafItemNode(receiver), bound, flags)
		return xafRetListIf(
			changed,
			[]any{alHead(items), alHead(alTail(items)), xafItemWithNode(receiver, value)},
			alAt(nd, 2),
			nd,
		)
	}
}

// Exercise reflow and idempotence for explicit, grouped and constraint-determined effects.
// !caps: (!io !fs !exec)
func xafRunWaveT18bSelfTests() any {
	flags := []any{true, true, true, true, nil, nil}
	return xafAllPass(
		xafStCase(
			"t18b-effect-impl-header-reflow",
			alCat("(impl (s !e :where (Store s !e)) (Store (Cached s)\n", "  !e)\n", "  (def store-get ((x (Cached s))) -> str !e (store-get (Cached-inner x))))\n"),
			alCat("(impl (s !e :where (Store s !e)) (Store (Cached s) !e)\n", "  (def store-get ((x (Cached s))) -> str !e (store-get (Cached-inner x))))\n"),
			flags,
		),
		xafStUnchanged(
			"t18b-headers-and-pack",
			alCat("(trait (Store s !e)\n", "  (store-get ((x s)) -> str !e))\n", "(impl (Store Db (!io !fs))\n", "  (def store-get ((x Db)) -> str (!io !fs) (Db-label x)))\n", "(def (get-store s !e :where (Store s !e)) ((x s)) -> str !e\n", "  (store-get x))\n", "(def wrap ((x Db)) -> (dyn (Store (!io !fs)))\n", "  (pack-dyn (Store (!io !fs)) x))\n"),
			flags,
		),
		xafStCase(
			"t18b-where-effect-arguments-stay-with-constraint",
			alCat("(def (load s :where (Store s\n", "  (!io !fs))) ((x s)) -> str\n", "  (store-get x))\n"),
			alCat("(def (load s :where (Store s (!io !fs))) ((x s)) -> str\n", "  (store-get x))\n"),
			flags,
		),
	)
}

