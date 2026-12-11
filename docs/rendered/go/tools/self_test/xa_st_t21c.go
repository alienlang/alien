// [Alien pure view (go) | 9 fns, 0 structs | 2 effectful]
// effects: sys-exec=1
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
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

// Isolates a named AIR function so a worker cannot satisfy an assertion about its wrapper.
func xatT21cAirFunc(air string, name string) string {
	at0 := stringFind(air, alCat("\n  (func ", alCat(name, " ")), 0)
	if (at0 < 0) {
		return ""
	} else {
		end := stringFind(air, "\n  (func ", (at0 + 1))
		return alSub(air, at0, func() any { if (end < 0) { return alLen(air) }; return end }())
	}
}

// Checks that typed guard rewrapping took place and the specific wrapper still has the relation.
func xatT21cGuardShape(air string, dual bool) bool {
	name := func() any { if alTruthy(dual) { return "dual-tail" }; return "cw-tail" }()
	fn := xatT21cAirFunc(air, name)
	anchor := stringFind(fn, "(sym rt_b_len)", 0)
	sum := func() any { if (anchor < 0) { return -1 }; return stringFind(fn, "(h.add ", anchor) }()
	test := func() any { if (sum < 0) { return -1 }; return stringFind(fn, "(h.ge ", sum) }()
	worker := "__air_lam_dual-tail_f64"
	target := func() any { if alTruthy(dual) { return alCat("(tailcall (sym ", alCat(worker, ")")) }; return "(sym rt_b_print)" }()
	return ((test >= 0) &&
		(stringFind(fn, target, test) >= 0) &&
		alTruthy(func() any { if alTruthy(dual) { return (!(alEqual(xatT21cAirFunc(air, worker), ""))) }; return (stringFind(fn, "__struct_t21guardbox", 0) < 0) }()))
}

// Inspects the live -O2 AIR of one guard fixture before relying on its runtime result.
// !caps: !exec
func xatT21cGuardCase(cfg any, dual any) any {
	stem := func() any { if alTruthy(dual) { return "dual" }; return "cw_rewrap" }()
	src := alCat(alGet(cfg, "regress-dir"), alCat("/t21c_ret_only_guard_", alCat(stem, "_trap.aln")))
	argv := []any{
		alGet(cfg, "cli"),
		"--compiler",
		alGet(cfg, "compiler"),
		"-O2",
		"--emit-air",
		"--file",
		src,
	}
	ex := sysExec(argv, "")
	if (!(alEqual(nth(0, ex), 0))) {
		return alCat(src, alCat(": failed to emit AIR: ", nth(2, ex)))
	} else if (!(alTruthy(xatT21cGuardShape(nth(1, ex), dual)))) {
		return alCat(src, ": missing rewrap or its return-only guard")
	} else {
		return nil
	}
}

// Both paths must retain the return-only entry precondition after closed-world rewriting.
// !caps: !exec
func xatT21cRetGuards(cfg any) any {
	return alOr(xatT21cGuardCase(cfg, nil), func() any { return xatT21cGuardCase(cfg, true) })
}

// Identifies the vector length slots whose compound syntax Stage-0 may only skip in declarations.
func xatT21cCompoundTypeP(ty any) any {
	if ((!pairp(ty)) || (!symbolp(alHead(ty)))) {
		return nil
	} else {
		raw := stringDowncase(alStr(alHead(ty)))
		nm := func() any { if ((alLen(raw) > 1) && ((alAt(raw, 0) == 33) || (alAt(raw, 0) == 38))) { return alSub(raw, 1, alLen(raw)) }; return raw }()
		n := xatListLen(ty)
		return ((alEqual(nm, "vec") && (n == 3) && pairp(nth(2, ty))) ||
			((n == 2) &&
				pairp(nth(1, ty)) &&
				(alEqual(nm, "i64-vec") ||
					alEqual(nm, "f64-vec") ||
					alEqual(nm, "f32-vec") ||
					alEqual(nm, "i32-vec") ||
					alEqual(nm, "u8-vec"))))
	}
}

// Scans type trees separately from value expressions, including nested type arguments.
func xatT21cTypeTree(stk any) any {
	if (stk == nil) {
		return nil
	} else if alTruthy(xatT21cCompoundTypeP(alHead(stk))) {
		return formatSexp(alHead(stk))
	} else if pairp(alHead(stk)) {
		return xatT21cTypeTree(alCons(alHead(alHead(stk)), alCons(alTail(alHead(stk)), alTail(stk))))
	} else {
		return xatT21cTypeTree(alTail(stk))
	}
}

// Extracts a definition's type slots without scanning its body in type mode.
func xatT21cDefTypes(params any, tail any) any {
	p := xatT21cTypeTree([]any{params})
	if alTruthy(p) {
		return p
	} else if (pairp(tail) && alEq(alHead(tail), alSym("->")) && pairp(alTail(tail))) {
		return xatT21cTypeTree([]any{nth(1, tail)})
	} else {
		return nil
	}
}

// Finds the first feature Stage-0 cannot run, ignoring quoted data and compiler-internal strings.
func xatT21cSourceGuard(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		x := alHead(stk)
		rest := alTail(stk)
		hd := func() any { if pairp(x) { return alHead(x) }; return nil }()
		if (!pairp(x)) {
			return xatT21cSourceGuard(rest)
		} else if alEq(hd, alSym("quote")) {
			return xatT21cSourceGuard(rest)
		} else if (alEq(hd, alSym("vec-append")) ||
			alEq(hd, alSym("vec-push")) ||
			alEq(hd, alSym("vec-sub")) ||
			alEq(hd, alSym("vec-take")) ||
			alEq(hd, alSym("vec-drop")) ||
			alEq(hd, alSym("vec-tail"))) {
			return alStr(hd)
		} else if ((alEq(hd, alSym("def")) ||
				alEq(hd, alSym("def-")) ||
				alEq(hd, alSym("defun")) ||
				alEq(hd, alSym("defun-local"))) &&
			pairp(alTail(x)) &&
			pairp(alTail(alTail(x)))) {
			tail := alTail(alTail(alTail(x)))
			bad := xatT21cDefTypes(nth(2, x), tail)
			if alTruthy(bad) {
				return bad
			} else {
				return xatT21cSourceGuard(alCons(tail, rest))
			}
		} else {
			return xatT21cSourceGuard(alCons(hd, alCons(alTail(x), rest)))
		}
	}
}

// Checks both rejection paths before using the Stage-0 source guard on the compiler corpus.
func xatPhase0T21Selfcheck(forms any) any {
	if (!(alEqual(xatT21cSourceGuard([]any{[]any{alSym("def"), alSym("x"), nil, []any{alSym("vec-tail"), alSym("v")}}}), "vec-tail"))) {
		return "call guard did not reject"
	} else if (xatT21cSourceGuard(
		[]any{
			[]any{
				alSym("def"),
				alSym("x"),
				[]any{[]any{alSym("v"), []any{alSym("vec"), alSym("i64"), []any{alSym("+"), 1, alSym("n")}}}},
				alSym("v"),
			},
		},
	) == nil) {
		return "annotation guard did not reject"
	} else if alTruthy(xatT21cSourceGuard(
		[]any{
			[]any{
				alSym("def"),
				alSym("x"),
				nil,
				[]any{alSym("quote"), []any{alSym("vec-tail"), alSym("v")}},
			},
		},
	)) {
		return "guard rejected quoted data"
	} else {
		return xatT21cSourceGuard(forms)
	}
}

