// [Alien pure view (go) | 13 fns, 0 structs | 1 effectful]
package alien

// Alien semantics helpers used below
type AlSym string

type AlPair struct {
	Head any
	Tail any
}

func alSym(s string) AlSym { return AlSym(s) }
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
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
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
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

// import macros

// import result as result

// Map associating string keys with 64-bit integer scores for lookup demos.
type ScoreMap = map[string]int64

// Nullable score used by the nil-short-circuiting macro examples.
type OptScore = *int64

// Fixed-shape card pairing an entry label with its normalized score.
type ScoreCard = []any

// Closed-union payload of a parse-positive result: the accepted score or its error message.
type ParseOut = any /* int64 | string */

func init() {
	newtype(score, i64)
}

// Increments a number by 1; used as a bare-symbol step in some-> demos.
// local
func inc(n int64) int64 {
	return (n + 1)
}

// Doubles a number; used as a bare-symbol step in -> and cond-> demos.
// local
func dbl(n int64) int64 {
	return (n * 2)
}

// Returns the map value only when strictly positive, yielding nil otherwise as a typed (? i64).
// local
func lookupPos(m ScoreMap, key string) OptScore {
	v := alMapGetOr(m, key, 0)
	if (v > 0) {
		return v
	} else {
		panic("non-exhaustive")
	}
}

// Halves even integers and returns nil for odd ones as (? i64) to drive nil-short-circuiting pipelines.
// local
func safeHalf(n int64) OptScore {
	if (alMod(n, 2) == 0) {
		return alDiv(n, 2)
	} else {
		panic("non-exhaustive")
	}
}

// Narrows a nullable OptScore to a guaranteed i64 via flow-sensitive null checking.
// local
func scoreOr(v OptScore, fallback int64) int64 {
	if (!(v == nil)) {
		return v
	} else {
		return fallback
	}
}

// Splits an integer into quotient and remainder using statically checked multiple return values.
// local
func splitScore(n int64) (int64, int64) {
	return alDiv(n, 2), alMod(n, 2)
}

// Packs a label and narrowed optional score into a fixed-arity heterogeneous (tuple str i64).
// local
func makeScoreCard(label string, v OptScore) ScoreCard {
	return []any{label, scoreOr(v, 0)}
}

// Applies an effect-polymorphic unary transform (fn (i64) i64 !e) to an integer score.
// local
// !caps: !e
func applyScore(f func(int64) int64, n int64) int64 {
	return f(n)
}

// Wraps positive numbers in (ok . n) and others in (err . msg) to exercise let-ok unwrapping,
// widening each payload into the closed union (or i64 str).
// local
func parsePositive(n int64) struct{ Head AlSym; Tail ParseOut } {
	if (n > 0) {
		var v ParseOut = n
		return struct{ Head AlSym; Tail ParseOut }{Head: alSym("ok"), Tail: v}
	} else {
		var v ParseOut = "non-positive"
		return struct{ Head AlSym; Tail ParseOut }{Head: alSym("err"), Tail: v}
	}
}

// Narrows a let-ok payload to i64 by ruling out the str alternative, falling back to 0 on a message.
// local
func parseOutI64(v ParseOut) int64 {
	if stringp(v) {
		return 0
	} else {
		return v
	}
}

// Wraps positive integers in result/Ok and non-positive ones in result/Err for let-result demos.
// local
func checkPosRes(n int64) result.Result[int64, string] {
	if (n > 0) {
		return result.ok(n)
	} else {
		return result.err("non-positive")
	}
}

// Looks up a strictly positive score as a typed Option for let-some and do-with demos.
// local
func lookupPosOpt(m ScoreMap, key string) result.Option[int64] {
	v := alMapGetOr(m, key, 0)
	if (v > 0) {
		return result.some(v)
	} else {
		return result.none()
	}
}

// Exercises all 16 standard macros from lib/macros.aln alongside T7 typed helpers and returns a tagged summary list.
func demo() []any {
	var scores ScoreMap = map[any]any{"alpha": 10, "beta": 0}
	a := when((3 > 2), 10, 11)
	b := unless(nil, 22)
	c := ifLet(v(lookupPos(scores, "alpha")), (v * 3), 0)
	d := whenLet(v(lookupPos(scores, "alpha")), (v + 5))
	e := to(3, 4, dbl)
	f := doto([]any{1, 2}, car(), cdr())
	g := letOk(
		x(parsePositive(7))(y(parsePositive((parseOutI64(x) + 3)))),
		alCons(alSym("ok"), (parseOutI64(y) * 2)),
	)
	h := condLet(
		v(lookupPos(scores, "beta"), (v + 100)),
		v(lookupPos(scores, "alpha"), (v + 5)),
		else_(0),
	)
	i := someTo(scores, lookupPos("alpha"), safeHalf, inc)
	j := someTo(scores, lookupPos("beta"), safeHalf, inc)
	k := asTo(3, n, (n + 7), (n * 2), (100 - n))
	l := condTo(10, (2 > 1), 5, (2 < 1), 99, true, dbl)
	m := andLetStar((x(lookupPos(scores, "alpha")))(y(safeHalf(x))), (x + y))
	nt := scoreVal(makeScore(42))
	lr := letResult(x(checkPosRes(7))(y(checkPosRes((x + 3)))), result.ok((y * 2)))
	ls := letSome((x(lookupPosOpt(scores, "alpha")))(y(result.some(5))), result.some((x + y)))
	dw := doWith(
		result.optionAndThen,
		(x(lookupPosOpt(scores, "alpha")))(_(result.some(0)), y(result.some(2))),
		result.some((x * y)),
	)
	card := makeScoreCard("alpha", lookupPos(scores, "alpha"))
	boosted := applyScore(
		func(x int64) int64 {
			return (x + 1)
		},
		alAt(card, 1),
	)
	splitSum := func() any {
		q, r := splitScore(boosted)
		return (q + r)
	}()
	return []any{
		alSym("macros-ok"),
		[]any{alSym("when"), a, alSym("unless"), b, alSym("if-let"), c, alSym("when-let"), d},
		[]any{alSym("thread"), e, alSym("doto"), f, alSym("let-ok"), g, alSym("cond-let"), h},
		[]any{
			alSym("some-ok"),
			i,
			alSym("some-nil"),
			j,
			alSym("as"),
			k,
			alSym("cond"),
			l,
			alSym("and-let"),
			m,
		},
		[]any{
			alSym("newtype"),
			nt,
			alSym("let-result"),
			result.resultUnwrapOr(lr, 0),
			alSym("let-some"),
			result.optionUnwrapOr(ls, 0),
			alSym("do-with"),
			result.optionUnwrapOr(dw, 0),
		},
		[]any{
			alSym("card-label"),
			alAt(card, 0),
			alSym("boosted"),
			boosted,
			alSym("split-sum"),
			splitSum,
		},
	}
}

