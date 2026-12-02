// [Alien pure view (go) | 6 fns, 0 structs | 0 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alTruthy(x any) bool { return x != nil && x != false } // only nil is false (0, "", [] are true)
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alGet(m map[any]any, k any) any { return m[k] }

// import macros

// Increments a number by 1; used as a bare-symbol step in some-> demos.
// local
func inc(n any) any {
	return (n + 1)
}

// Doubles a number; used as a bare-symbol step in -> and cond-> demos.
// local
func dbl(n any) any {
	return (n * 2)
}

// Returns the map value only when strictly positive, yielding nil otherwise to drive conditional macros.
// local
func lookupPos(m any, key any) any {
	v := alGet(m, key)
	if (alTruthy(v) && (v > 0)) {
		return v
	} else {
		return nil
	}
}

// Halves even integers and returns nil for odd ones to exercise nil-short-circuiting pipelines.
// local
func safeHalf(n any) any {
	if (alMod(n, 2) == 0) {
		return alDiv(n, 2)
	} else {
		return nil
	}
}

// Wraps positive numbers in (ok . n) and others in (err . msg) to exercise let-ok unwrapping.
// local
func parsePositive(n any) any {
	if (n > 0) {
		return alCons(alSym("ok"), n)
	} else {
		return alCons(alSym("err"), "non-positive")
	}
}

// Exercises all 12 standard macros from lib/macros.aln and returns a tagged summary list.
func demo() any {
	scores := map[any]any{"alpha": 10, "beta": 0}
	a := when((3 > 2), 10, 11)
	b := unless(nil, 22)
	c := ifLet(v(lookupPos(scores, "alpha")), (v * 3), 0)
	d := whenLet(v(lookupPos(scores, "alpha")), (v + 5))
	e := to(3, 4, dbl)
	f := doto([]any{1, 2}, car(), cdr())
	g := letOk(x(parsePositive(7))(y(parsePositive((x + 3)))), alCons(alSym("ok"), (y * 2)))
	h := condLet(v(lookupPos(scores, "beta"), (v + 100)), v(lookupPos(scores, "alpha"), (v + 5)), else_(0))
	i := someTo(scores, lookupPos("alpha"), safeHalf, inc)
	j := someTo(scores, lookupPos("beta"), safeHalf, inc)
	k := asTo(3, n, (n + 7), (n * 2), (100 - n))
	l := condTo(10, (2 > 1), 5, (2 < 1), 99, true, dbl)
	m := andLetStar((x(lookupPos(scores, "alpha")))(y(safeHalf(x))), (x + y))
	return []any{alSym("macros-ok"), []any{alSym("when"), a, alSym("unless"), b, alSym("if-let"), c, alSym("when-let"), d}, []any{alSym("thread"), e, alSym("doto"), f, alSym("let-ok"), g, alSym("cond-let"), h}, []any{alSym("some-ok"), i, alSym("some-nil"), j, alSym("as"), k, alSym("cond"), l, alSym("and-let"), m}}
}

