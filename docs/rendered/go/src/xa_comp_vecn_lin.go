// [Alien pure view (go) | 81 fns, 0 structs | 0 effectful]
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

// Identifies the compound slot; atomic counts and type parameter terms are unchanged.
func xaVlinP(x any) any {
	return (pairp(x) && alEqual(alHead(x), "lin"))
}

// Gives every variable an identity independent of its diagnostic spelling.
func xaVlinKey(v any) any {
	if alTruthy(xaVecnLenVarP(v)) {
		k := xaGtypUvKey(nth(1, v))
		return alCat(func() any { if numberp(k) { return "un:" }; return "us:" }(), alStr(k))
	} else if alTruthy(xaVecnLenRigidP(v)) {
		return alCat("r:", xaStdFormatSexp(nth(1, v)))
	} else {
		return alCat("s:", v)
	}
}

// Expands a valid slot into its constant and coefficient list for bounded arithmetic.
func xaVlinParts(x any) any {
	if alTruthy(xaVlinP(x)) {
		return alTail(x)
	} else if alTruthy(xaVecnIntLitP(x)) {
		return []any{x, nil}
	} else if (stringp(x) || alTruthy(xaVecnLenVarP(x)) || alTruthy(xaVecnLenRigidP(x))) {
		return []any{0, []any{alCons(x, 1)}}
	} else {
		return nil
	}
}

// Checks signed bounds without negating an arbitrary input first.
func xaVlinInBoundP(x any, lim any) any {
	return alAnd(xaVecnIntLitP(x), func() any { return ((x >= (0 - lim)) && (x <= lim)) })
}

// Adds signed coefficients by identity and drops zero terms immediately; `vk` is `v`'s identity key, computed once
// per insertion by the caller rather than on every step of the sorted walk.
func xaVlinInsert(v any, vk any, c any, ts any, acc any) any {
	if alEqual(c, 0) {
		return alCons(true, xaAppendFast(reverse(acc), ts))
	} else if (ts == nil) {
		return alCons(true, reverse(alCons(alCons(v, c), acc)))
	} else {
		e := alHead(ts)
		ek := xaVlinKey(alHead(e))
		if alTruthy(xaRecStrLt(vk, ek)) {
			return alCons(true, xaAppendFast(reverse(alCons(alCons(v, c), acc)), ts))
		} else if alTruthy(xaRecStrLt(ek, vk)) {
			return xaVlinInsert(v, vk, c, alTail(ts), alCons(e, acc))
		} else {
			n := (c + alTail(e))
			if (xaVlinInBoundP(n, 1073741824) == nil) {
				return nil
			} else if alEqual(n, 0) {
				return alCons(true, xaAppendFast(reverse(acc), alTail(ts)))
			} else {
				return alCons(true, xaAppendFast(reverse(alCons(alCons(v, n), acc)), alTail(ts)))
			}
		}
	}
}

// Merges a bounded list of terms; a tagged result distinguishes cancellation from overflow.
func xaVlinInsertAll(xs any, ts any) any {
	if (xs == nil) {
		return alCons(true, ts)
	} else {
		v := alHead(alHead(xs))
		c := alTail(alHead(xs))
		r := func() any { if alTruthy(xaVlinInBoundP(c, 1073741824)) { return xaVlinInsert(v, xaVlinKey(v), c, ts, nil) }; return nil }()
		if (r == nil) {
			return nil
		} else {
			return xaVlinInsertAll(alTail(xs), alTail(r))
		}
	}
}

// Checks the canonical coefficient budget after cancellations have been folded.
func xaVlinCoeffsInBoundP(ts any, lim any) any {
	if (ts == nil) {
		return true
	} else if alTruthy(xaVlinInBoundP(alTail(alHead(ts)), lim)) {
		return xaVlinCoeffsInBoundP(alTail(ts), lim)
	} else {
		return nil
	}
}

// Collapses a canonical coefficient list to an atomic slot whenever possible.
func xaVlinCollapse(c any, ts any) any {
	if (ts == nil) {
		return c
	} else if (alEqual(c, 0) && (alTail(ts) == nil) && alEqual(alTail(alHead(ts)), 1)) {
		return alHead(alHead(ts))
	} else {
		return []any{"lin", c, ts}
	}
}

// Canonicalizes a sum, widening rather than returning an over-budget inferred slot.
func xaVlinPack(c any, terms any) any {
	if (alTruthy(xaVlinInBoundP(c, 1048576)) && (xaListLen(terms) <= 16)) {
		r := xaVlinInsertAll(terms, nil)
		if (alTruthy(r) && alTruthy(xaVlinCoeffsInBoundP(alTail(r), 1048576))) {
			return xaVlinCollapse(c, alTail(r))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Scales already bounded work terms; no unchecked wide multiplication can reach the compiler.
func xaVlinScaleTerms(ts any, k any, acc any) any {
	if (ts == nil) {
		return alCons(true, reverse(acc))
	} else {
		n := (k * alTail(alHead(ts)))
		if alTruthy(xaVlinInBoundP(n, 1073741824)) {
			return xaVlinScaleTerms(
				alTail(ts),
				k,
				func() any { if alEqual(n, 0) { return acc }; return alCons(alCons(alHead(alHead(ts)), n), acc) }(),
			)
		} else {
			return nil
		}
	}
}

// Combines work forms before imposing the final canonical scale limit.
func xaVlinWorkAdd(a any, b any) any {
	if (alTruthy(a) && alTruthy(b)) {
		c := (alHead(a) + alHead(b))
		r := xaVlinInsertAll(nth(1, b), nth(1, a))
		if (alTruthy(r) && alTruthy(xaVlinInBoundP(c, 1073741824)) && (xaListLen(alTail(r)) <= 16)) {
			return []any{c, alTail(r)}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Scales a work form within the intermediate limit, not the final declaration limit.
func xaVlinWorkScale(a any, k any) any {
	if (alTruthy(a) && alTruthy(xaVlinInBoundP(k, 1073741824))) {
		c := (alHead(a) * k)
		r := xaVlinScaleTerms(nth(1, a), k, nil)
		if (alTruthy(r) && alTruthy(xaVlinInBoundP(c, 1073741824))) {
			return []any{c, alTail(r)}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Reifies a work result only when it is small enough to remain a static slot.
func xaVlinWorkSlot(w any) any {
	if (alTruthy(w) &&
		alTruthy(xaVlinInBoundP(alHead(w), 1048576)) &&
		alTruthy(xaVlinCoeffsInBoundP(nth(1, w), 1048576))) {
		return xaVlinCollapse(alHead(w), nth(1, w))
	} else {
		return nil
	}
}

// Computes a bounded affine sum for length inference.
func xaVlinAdd(a any, b any) any {
	return xaVlinWorkSlot(xaVlinWorkAdd(xaVlinParts(a), xaVlinParts(b)))
}

// Computes a bounded affine difference for inference and entailment.
func xaVlinSub(a any, b any) any {
	return xaVlinWorkSlot(xaVlinWorkAdd(xaVlinParts(a), xaVlinWorkScale(xaVlinParts(b), -1)))
}

// Computes a bounded affine multiple for length inference.
func xaVlinScale(a any, k any) any {
	return xaVlinWorkSlot(xaVlinWorkScale(xaVlinParts(a), k))
}

// C7 keeps budget failures identical across the parser and canonicalizer.
func xaVlinBudgetError(expr any) any {
	panic(alCat("Type error: length ", alCat(xaStdFormatSexp(expr), " exceeds the length budget")))
}

// Names a negative literal or folded constant in a C1 diagnostic.
func xaVlinNegativeError(n any) any {
	panic(alCat("Type error: length ", alCat(alStr(n), " is negative")))
}

// Scans operand nodes and source variable names, even variables that later cancel.
func xaVlinScan(pending any, count any, names any, expr any, signed any) any {
	if (pending == nil) {
		ks := xaAvlKeysStk([]any{names}, nil)
		if (xaListLen(ks) > 8) {
			return xaVlinBudgetError(expr)
		} else {
			return ks
		}
	} else if ((count >= 32) || (alTail(alHead(pending)) > 8)) {
		return xaVlinBudgetError(expr)
	} else {
		node := alHead(alHead(pending))
		depth := alTail(alHead(pending))
		r := alTail(pending)
		nm := xaVecnLenSymName(node)
		if (pairp(node) && alTruthy(xaProperListP(node))) {
			return xaVlinScan(xaVlinPushNodes(alTail(node), (depth + 1), r), (count + 1), names, expr, signed)
		} else if (alTruthy(xaVecnIntLitP(node)) && (!alTruthy(signed)) && (node < 0)) {
			return xaVlinNegativeError(node)
		} else {
			return xaVlinScan(
				r,
				(count + 1),
				func() any { if alTruthy(nm) { return xaAvlPut(nm, true, names) }; return names }(),
				expr,
				signed,
			)
		}
	}
}

// Adds the operands of one application to the bounded parser worklist.
func xaVlinPushNodes(xs any, depth any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaVlinPushNodes(alTail(xs), depth, alCons(alCons(alHead(xs), depth), acc))
	}
}

// Normalizes a subexpression while preserving the larger intermediate limit.
func xaVlinParseWork(x any, expr any, signed any) any {
	nm := xaVecnLenSymName(x)
	if alTruthy(xaVlinInBoundP(x, 1048576)) {
		return []any{x, nil}
	} else if alTruthy(xaVecnIntLitP(x)) {
		return xaVlinBudgetError(expr)
	} else if alTruthy(nm) {
		return []any{0, []any{alCons(nm, 1)}}
	} else if (pairp(x) && alTruthy(xaProperListP(x))) {
		return xaVlinParseOp(x, expr, signed)
	} else {
		panic(alCat("Type error: ", alCat(xaStdFormatSexp(x), " is not a length operator; lengths use +, - and * by an integer literal")))
	}
}

// Reduces a variadic sum after syntactic arity has been checked.
func xaVlinParseSum(xs any, w any, expr any, signed any) any {
	if ((xs == nil) || (w == nil)) {
		return w
	} else {
		return xaVlinParseSum(
			alTail(xs),
			xaVlinWorkAdd(w, xaVlinParseWork(alHead(xs), expr, signed)),
			expr,
			signed,
		)
	}
}

// Enforces the only three operations permitted in a vector length expression.
func xaVlinParseOp(x any, expr any, signed any) any {
	op := alStr(alHead(x))
	xs := alTail(x)
	n := xaListLen(xs)
	if alEqual(op, "+") {
		if ((n >= 2) && (n <= 8)) {
			return xaVlinParseSum(xs, []any{0, nil}, expr, signed)
		} else {
			return xaVlinBudgetError(expr)
		}
	} else if alEqual(op, "-") {
		if alEqual(n, 2) {
			return xaVlinWorkAdd(
				xaVlinParseWork(alHead(xs), expr, signed),
				xaVlinWorkScale(xaVlinParseWork(nth(1, xs), expr, signed), -1),
			)
		} else {
			return xaVlinBudgetError(expr)
		}
	} else if alEqual(op, "*") {
		if (!(alEqual(n, 2))) {
			return xaVlinBudgetError(expr)
		} else if alTruthy(xaVlinInBoundP(alHead(xs), 1048576)) {
			return xaVlinWorkScale(xaVlinParseWork(nth(1, xs), expr, signed), alHead(xs))
		} else if alTruthy(xaVlinInBoundP(nth(1, xs), 1048576)) {
			return xaVlinWorkScale(xaVlinParseWork(alHead(xs), expr, signed), nth(1, xs))
		} else if (alTruthy(xaVecnIntLitP(alHead(xs))) || alTruthy(xaVecnIntLitP(nth(1, xs)))) {
			return xaVlinBudgetError(expr)
		} else {
			panic(alCat("Type error: nonlinear length ", alCat(xaStdFormatSexp(x), ": a length may multiply a variable only by a non-negative integer literal")))
		}
	} else {
		panic(alCat("Type error: ", alCat(op, " is not a length operator; lengths use +, - and * by an integer literal")))
	}
}

// Parses a declaration and retains its original variables for declaration and role checks.
func xaVlinParseData(expr any, signed any) any {
	names := xaVlinScan([]any{alCons(expr, 1)}, 0, nil, expr, signed)
	slot := xaVlinWorkSlot(xaVlinParseWork(expr, expr, signed))
	if (slot == nil) {
		return xaVlinBudgetError(expr)
	} else if ((!alTruthy(signed)) && numberp(slot) && (slot < 0)) {
		return xaVlinNegativeError(slot)
	} else {
		return []any{slot, names}
	}
}

// Normalizes a surface length with the declaration grammar and work budget.
func xaVlinParse(expr any) any {
	return alHead(xaVlinParseData(expr, nil))
}

// Prints the stable name of a term; flexible ids without a source name stay anonymous.
func xaVlinName(v any) any {
	if stringp(v) {
		return v
	} else if (alTruthy(xaVecnLenRigidP(v)) && stringp(nth(1, v))) {
		return nth(1, v)
	} else {
		return "_"
	}
}

// Builds a sum of at most eight operands per node via right-associated chunks of seven.
func xaVlinSumTail(xs any, n any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if alEqual(n, 0) {
		return reverse(alCons(xaVlinSumTree(xs), acc))
	} else {
		return xaVlinSumTail(alTail(xs), (n - 1), alCons(alHead(xs), acc))
	}
}

// Gives zero and singleton sums their atomic spelling.
func xaVlinSumTree(xs any) any {
	if (xs == nil) {
		return 0
	} else if (alTail(xs) == nil) {
		return alHead(xs)
	} else if (xaListLen(xs) <= 8) {
		return alCons(alSym("+"), xs)
	} else {
		return alCons(alSym("+"), xaVlinSumTail(xs, 7, nil))
	}
}

// Generates one of the signed, positive or negated-negative term lists.
func xaVlinPrintTerms(ts any, sign any, acc any) any {
	if (ts == nil) {
		return reverse(acc)
	} else {
		it := alHead(ts)
		c := alTail(it)
		v := alSym(xaVlinName(alHead(it)))
		k := func() any { if alEqual(sign, -1) { return (0 - c) }; return c }()
		return xaVlinPrintTerms(
			alTail(ts),
			sign,
			func() any { if (alEqual(sign, 0) || (k > 0)) { return alCons(func() any { if alEqual(k, 1) { return v }; return []any{alSym("*"), k, v} }(), acc) }; return acc }(),
		)
	}
}

// Separates negative terms so all surface literals and multipliers stay non-negative.
func xaVlinUserTree(x any) any {
	w := xaVlinParts(x)
	c := alHead(w)
	ts := nth(1, w)
	ps := xaVlinPrintTerms(ts, 1, func() any { if (c > 0) { return []any{c} }; return nil }())
	ns := xaVlinPrintTerms(ts, -1, func() any { if (c < 0) { return []any{(0 - c)} }; return nil }())
	if (ns == nil) {
		return xaVlinSumTree(ps)
	} else {
		return []any{alSym("-"), xaVlinSumTree(ps), xaVlinSumTree(ns)}
	}
}

// Produces parser-valid diagnostic and XIF text without exposing the descriptor format.
func xaVlinFmtUser(x any) any {
	return xaStdFormatSexp(xaVlinUserTree(x))
}

// Encodes a canonical slot using the uppercase prefix unreachable by lowercase names.
func xaVlinDescSuffix(x any) any {
	c := nth(1, x)
	ts := nth(2, x)
	xs := xaVlinPrintTerms(ts, 0, func() any { if alEqual(c, 0) { return nil }; return []any{c} }())
	return alCat("#L:", xaStdFormatSexp(xaVlinSumTree(xs)))
}

// Detects the compound encoding without confusing it with a bar-quoted length name.
func xaVlinDescSuffixP(s any) any {
	return alAnd(
		stringp(s),
		func() any {
			return alAnd((alLen(s) >= 3), func() any { return stringEqAt(s, 0, "#L:") })
		},
	)
}

// Reads only a compound descriptor's suffix, never source text supplied by a user.
func xaVlinDescParse(s any) any {
	if alTruthy(xaVlinDescSuffixP(s)) {
		return alHead(xaVlinParseData(alHead(xaStdParseLisp(alSub(s, 3, alLen(s)))), true))
	} else {
		return nil
	}
}

// Recognizes a sum whose constant and every coefficient are non-negative.
func xaVlinWorkNonnegP(w any) any {
	return alAnd(
		w,
		func() any {
			return alAnd((alHead(w) >= 0), func() any { return xaVlinTermsNonnegP(nth(1, w)) })
		},
	)
}

// Tests positivity over length variables, all of which denote non-negative integers.
func xaVlinTermsNonnegP(ts any) any {
	if (ts == nil) {
		return true
	} else if (alTail(alHead(ts)) > 0) {
		return xaVlinTermsNonnegP(alTail(ts))
	} else {
		return nil
	}
}

// Tests a length for non-negativity without any other signature hypothesis.
func xaVlinNonnegSynP(x any) any {
	return xaVlinWorkNonnegP(xaVlinParts(x))
}

// Uses one signature fact at a time, avoiding optimistic combinations of inequalities.
func xaVlinNonnegFacts(w any, fs any) any {
	if (fs == nil) {
		return nil
	} else if alTruthy(xaVlinWorkNonnegP(xaVlinWorkAdd(w, xaVlinWorkScale(xaVlinParts(alHead(fs)), -1)))) {
		return true
	} else {
		return xaVlinNonnegFacts(w, alTail(fs))
	}
}

// Entails non-negativity from the orthant or one already established signature fact.
func xaVlinNonnegP(x any, facts any) any {
	w := xaVlinParts(x)
	return alOr(xaVlinWorkNonnegP(w), func() any { return xaVlinNonnegFacts(w, facts) })
}

// Rejects a compound length anywhere inside a record field before record metadata is normalized.
func xaVlinCheckRecordFields(pending any) any {
	if (pending == nil) {
		return true
	} else {
		x := alHead(pending)
		r := alTail(pending)
		p := xaVecnParse(x)
		if (alTruthy(p) && pairp(nth(2, p))) {
			panic(alCat("Type error: record field length ", alCat(xaStdFormatSexp(nth(2, p)), " must be a length variable or a literal")))
		} else if pairp(x) {
			return xaVlinCheckRecordFields(alCons(alHead(x), alCons(alTail(x), r)))
		} else {
			return xaVlinCheckRecordFields(r)
		}
	}
}

// Validates every source variable, including one cancelled by canonicalization.
func xaVlinCheckNames(ns any, typ any, stbl any, isstypes any, tpset any, allow_alltp any) any {
	if (ns == nil) {
		return true
	} else if alTruthy(xaVecnLenDeclaredP(alHead(ns), stbl, isstypes, tpset, allow_alltp)) {
		return xaVlinCheckNames(alTail(ns), typ, stbl, isstypes, tpset, allow_alltp)
	} else {
		panic(alCat("Type error: undeclared length parameter ", alCat(alHead(ns), alCat(" in ", xaStdFormatSexp(typ)))))
	}
}

// Encodes the normalized surface length with the old encodings for atomic results.
func xaVlinNormLen(expr any, typ any, stbl any, isstypes any, tpset any, allow_alltp any) any {
	parsed := xaVlinParseData(expr, nil)
	x := alHead(parsed)
	_ = xaVlinCheckNames(nth(1, parsed), typ, stbl, isstypes, tpset, allow_alltp)
	if alTruthy(xaVlinP(x)) {
		return xaVlinDescSuffix(x)
	} else if stringp(x) {
		return xaVecnSymSuffix(x)
	} else {
		return x
	}
}

// Pushes all names of a compound length into the existing type-parameter role scan.
func xaVlinRoleItems(names any, rem any) any {
	if (names == nil) {
		return rem
	} else {
		return xaVlinRoleItems(alTail(names), alCons(alCons(alSym(alHead(names)), true), rem))
	}
}

// Converts a canonical surface name to the enclosing unifier's rigid or flexible identity.
func xaVlinRawName(nm any, rawt any, tmap any, st0 any) any {
	hit := xaAvlGet(nm, tmap)
	if alTruthy(hit) {
		return alTail(hit)
	} else if alTruthy(xaSbHasP(nm, xaSbGetVal(" ?all_tparams", st0))) {
		return []any{"tp", nm}
	} else {
		panic(alCat("Type error: undeclared length parameter ", alCat(nm, alCat(" in ", xaStdFormatSexp(rawt)))))
	}
}

// Maps each declared coefficient onto a unifier term before sorting by identity again.
func xaVlinRawTerms(ts any, rawt any, tmap any, st0 any, acc any) any {
	if (ts == nil) {
		return acc
	} else {
		it := alHead(ts)
		return xaVlinRawTerms(
			alTail(ts),
			rawt,
			tmap,
			st0,
			alCons(alCons(xaVlinRawName(alHead(it), rawt, tmap, st0), alTail(it)), acc),
		)
	}
}

// Normalizes a raw length in the generic checker and looks up all its source names.
func xaVlinRawLen(expr any, rawt any, tmap any, st0 any) any {
	parsed := xaVlinParseData(expr, nil)
	x := alHead(parsed)
	if alTruthy(xaVlinP(x)) {
		return xaVlinPack(nth(1, x), xaVlinRawTerms(nth(2, x), rawt, tmap, st0, nil))
	} else if stringp(x) {
		return xaVlinRawName(x, rawt, tmap, st0)
	} else {
		return x
	}
}

// Recovers a compound slot from a normalized vector kind, looking through nullability.
func xaVlinPtypeLin(pt any) any {
	return xaVlinDescParse(xaVecnDescSuffix(func() any { if alTruthy(xaVecnPtypeOptP(pt)) { return alSub(pt, 4, alLen(pt)) }; return pt }()))
}

// Recognizes normalized unions, including nullable unions represented as a pair.
func xaVlinPtypeUnionP(pt any) any {
	return alOr(xaAirLTyOrP(pt), func() any { return xaAirLTyOptP(pt) })
}

// Collects normalized compound members from a type with runtime union dispatch.
func xaVlinUnionSlots(members any, acc any) any {
	if (members == nil) {
		return reverse(acc)
	} else {
		x := xaVlinPtypeLin(alHead(members))
		return xaVlinUnionSlots(
			alTail(members),
			func() any { if alTruthy(x) { return alCons(x, acc) }; return acc }(),
		)
	}
}

// Lists all vector lengths directly guarded by a normalized parameter or return type.
func xaVlinPtypeSlots(pt any) any {
	x := xaVlinPtypeLin(pt)
	if alTruthy(x) {
		return []any{x}
	} else if alTruthy(xaVlinPtypeUnionP(pt)) {
		return xaVlinUnionSlots(alTail(xaAirLTyFlatten(pt)), nil)
	} else {
		return nil
	}
}

// Marks union occurrences as conditional so they cannot anchor an unrelated comparison.
func xaVlinUnionOccs(slots any, p any, acc any) any {
	if (slots == nil) {
		return acc
	} else {
		return xaVlinUnionOccs(alTail(slots), p, alCons([]any{p, alHead(slots), true, alSym("union")}, acc))
	}
}

// Validates all variables before dead function elimination, with the declared type in diagnostics.
func xaVlinChkAnchored(slots any, tbl any, raw any) any {
	if (slots == nil) {
		return true
	} else {
		_ = xaVlinChkAnchorNames(nth(2, alHead(slots)), tbl, raw)
		return xaVlinChkAnchored(alTail(slots), tbl, raw)
	}
}

// Verifies each variable in one signature length has a guaranteed-present anchor.
func xaVlinChkAnchorNames(terms any, tbl any, raw any) any {
	if (terms == nil) {
		return true
	} else {
		v := alHead(alHead(terms))
		if alTruthy(xaAvlGet(v, tbl)) {
			return xaVlinChkAnchorNames(alTail(terms), tbl, raw)
		} else {
			panic(alCat("Type error: length parameter ", alCat(v, alCat(" in ", alCat(xaStdFormatSexp(raw), alCat(" has no guaranteed-present anchor; give some non-nullable parameter the length ", v))))))
		}
	}
}

// Walks the parameter list with raw syntax for any missing-anchor diagnostic.
func xaVlinChkParamAnchors(pts any, rawpts any, tbl any) any {
	if (pts == nil) {
		return true
	} else {
		_ = xaVlinChkAnchored(
			xaVlinPtypeSlots(alHead(pts)),
			tbl,
			func() any { if alTruthy(rawpts) { return alHead(rawpts) }; return alHead(pts) }(),
		)
		return xaVlinChkParamAnchors(
			alTail(pts),
			func() any { if alTruthy(rawpts) { return alTail(rawpts) }; return nil }(),
			tbl,
		)
	}
}

// Checks the complete declared signature even if a private function is never called.
func xaVlinCheckSignature(params any, pts any, rtype any, rawpts any, rawret any) any {
	rl := xaVlinPtypeSlots(rtype)
	if (alTruthy(rl) || alTruthy(xaVlinParamsP(pts))) {
		rp := xaAirLCmodRevParamTypes(params, pts, nil, nil)
		tbl := xaVlinAnchorMap(params, pts, xaVecnPrefixOccs(alHead(rp), alTail(rp), nil))
		_ = xaVlinChkParamAnchors(pts, rawpts, tbl)
		rn := xaVecnPtypeSym(rtype)
		if alTruthy(rn) {
			return xaVlinChkAnchorNames([]any{alCons(rn, 1)}, tbl, rawret)
		} else {
			return xaVlinChkAnchored(rl, tbl, rawret)
		}
	} else {
		return true
	}
}

// Distinguishes direct record fields from nested reads that cannot introduce an anchor.
func xaVlinDirectP(exp any, param any) any {
	return (alEqual(exp, param) ||
		(pairp(exp) && alEq(alHead(exp), alSym("__xa_b_map-get")) && alEqual(nth(1, exp), param)))
}

// Collects the leftmost guaranteed atomic anchor for each name.
func xaVlinAtomicAnchors(occs any, p any, tbl any) any {
	if (occs == nil) {
		return tbl
	} else {
		o := alHead(occs)
		v := nth(1, o)
		e := nth(0, o)
		return xaVlinAtomicAnchors(
			alTail(occs),
			p,
			func() any { if (stringp(v) && (nth(2, o) == nil) && alTruthy(xaVlinDirectP(e, p)) && (xaAvlGet(v, tbl) == nil)) { return xaAvlPut(v, []any{[]any{alSym("__xa_b_len"), e}, nil, nil}, tbl) }; return tbl }(),
		)
	}
}

// Counts occurrences in the other parameters, excluding the potential self-anchor.
func xaVlinMentionedP(v any, occs any) any {
	if (occs == nil) {
		return nil
	} else {
		x := nth(1, alHead(occs))
		return alOr(
			alEqual(v, x),
			func() any {
				return alOr(
					alAnd(xaVlinP(x), func() any { return assoc(v, nth(2, x)) }),
					func() any {
						return xaVlinMentionedP(v, alTail(occs))
					},
				)
			},
		)
	}
}

// Installs a self-anchor only for a sole positive multiple of a single name.
func xaVlinSelfAnchor(o any, os any, tbl any) any {
	x := nth(1, o)
	ts := func() any { if alTruthy(xaVlinP(x)) { return nth(2, x) }; return nil }()
	if (pairp(ts) &&
		(alTail(ts) == nil) &&
		(nth(2, o) == nil) &&
		(alTail(alHead(ts)) > 0) &&
		(xaAvlGet(alHead(alHead(ts)), tbl) == nil) &&
		(xaVlinMentionedP(alHead(alHead(ts)), os) == nil)) {
		v := alHead(alHead(ts))
		k := alTail(alHead(ts))
		c := nth(1, x)
		p := nth(0, o)
		n := []any{alSym("__xa_b_len"), p}
		d := []any{alSym("__xa_b_fx-"), n, c}
		g := []any{alSym("__xa_b_fx>="), n, c}
		test := func() any { if alEqual(k, 1) { return g }; return []any{alSym("and"), g, []any{alSym("__xa_b_fx="), []any{alSym("__xa_b_fxmod"), d, k}, 0}} }()
		value := func() any { if alEqual(k, 1) { return d }; return []any{alSym("__xa_b_fx/"), d, k} }()
		return xaAvlPut(v, []any{value, p, test}, tbl)
	} else {
		return tbl
	}
}

// Scans the full signature for required atomic anchors before considering self-anchors.
func xaVlinAnchorAtoms(params any, pts any, tbl any) any {
	if ((params == nil) || (pts == nil)) {
		return tbl
	} else {
		return xaVlinAnchorAtoms(
			alTail(params),
			alTail(pts),
			xaVlinAtomicAnchors(xaVecnOccsOf(alHead(params), alHead(pts)), alHead(params), tbl),
		)
	}
}

// Looks for self-anchors in source order and excludes every other signature occurrence.
func xaVlinAnchorSelves(os any, before any, tbl any) any {
	if (os == nil) {
		return tbl
	} else {
		o := alHead(os)
		tbl1 := func() any { if alTruthy(xaVlinP(nth(1, o))) { return xaVlinSelfAnchor(o, xaAppendFast(before, alTail(os)), tbl) }; return tbl }()
		return xaVlinAnchorSelves(alTail(os), alCons(o, before), tbl1)
	}
}

// Maps each established length name to (value, self-anchor parameter, prerequisite guard).
func xaVlinAnchorMap(params any, pts any, os any) any {
	return xaVlinAnchorSelves(os, nil, xaVlinAnchorAtoms(params, pts, nil))
}

// Reports C3 rather than letting any nullable or missing parameter fabricate a length.
func xaVlinAnchorValue(v any, tbl any, x any) any {
	entry := xaAvlGet(v, tbl)
	if alTruthy(entry) {
		return nth(1, entry)
	} else {
		panic(alCat("Type error: length parameter ", alCat(v, alCat(" in ", alCat(xaVlinFmtUser(x), alCat(" has no guaranteed-present anchor; give some non-nullable parameter the length ", v))))))
	}
}

// Expands each product with exact integer arithmetic, never wrapping fixnum multiplication.
func xaVlinGuardTerms(ts any, tbl any, x any, acc any) any {
	if (ts == nil) {
		return reverse(acc)
	} else {
		it := alHead(ts)
		v := xaVlinAnchorValue(alHead(it), tbl, x)
		k := alTail(it)
		return xaVlinGuardTerms(
			alTail(ts),
			tbl,
			x,
			alCons(func() any { if alEqual(k, 1) { return v }; return []any{alSym("__xa_b_*"), k, v} }(), acc),
		)
	}
}

// Builds binary exact addition so the lowering can recognize every runtime relation.
func xaVlinGuardSum(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaVlinGuardSum(
			alTail(xs),
			func() any { if alEqual(acc, 0) { return alHead(xs) }; return []any{alSym("__xa_b_+"), acc, alHead(xs)} }(),
		)
	}
}

// Substitutes the established anchors into a canonical runtime length relation.
func xaVlinGuardExpr(x any, tbl any) any {
	w := xaVlinParts(x)
	return xaVlinGuardSum(xaVlinGuardTerms(nth(1, w), tbl, x, nil), alHead(w))
}

// Finds the prerequisite of a self-anchor, if this occurrence introduced one.
func xaVlinSelfGuard(o any, tbl any) any {
	x := nth(1, o)
	ts := func() any { if alTruthy(xaVlinP(x)) { return nth(2, x) }; return nil }()
	ent := func() any { if (alTruthy(ts) && (alTail(ts) == nil)) { return xaAvlGet(alHead(alHead(ts)), tbl) }; return nil }()
	if (alTruthy(ent) && alEqual(nth(2, ent), nth(0, o))) {
		return nth(3, ent)
	} else {
		return nil
	}
}

// Keeps bounds comparisons behind their vector kind and any nullable presence check.
func xaVlinParamRelation(o any, tbl any) any {
	p := nth(0, o)
	x := nth(1, o)
	e := xaVlinGuardExpr(x, tbl)
	eqg := []any{alSym("__xa_b_="), []any{alSym("__xa_b_len"), p}, e}
	g := func() any { if alTruthy(nth(2, o)) { return []any{alSym("or"), []any{alSym("__xa_b_null"), p}, eqg} }; return eqg }()
	if alTruthy(xaVlinNonnegSynP(x)) {
		return g
	} else {
		return []any{alSym("and"), []any{alSym("__xa_b_>="), e, 0}, g}
	}
}

// Adds return-only non-negativity after validating that all its variables are anchored.
func xaVlinReturnPre(x any, tbl any) any {
	if (x == nil) {
		return nil
	} else {
		e := xaVlinGuardExpr(x, tbl)
		if alTruthy(xaVlinNonnegSynP(x)) {
			return nil
		} else {
			return []any{alSym("__xa_b_>="), e, 0}
		}
	}
}

// Accumulates the two phases separately so source parameter order cannot affect anchors.
func xaVlinParamGuards(os any, tbl any, as any, rs any) any {
	if (os == nil) {
		return alCons(reverse(as), reverse(rs))
	} else {
		o := alHead(os)
		x := nth(1, o)
		s := xaVlinSelfGuard(o, tbl)
		if alTruthy(s) {
			return xaVlinParamGuards(alTail(os), tbl, alCons(s, as), rs)
		} else if alEq(xaNthSafe(3, o), alSym("union")) {
			return xaVlinParamGuards(alTail(os), tbl, as, rs)
		} else if alTruthy(xaVlinP(x)) {
			return xaVlinParamGuards(alTail(os), tbl, as, alCons(xaVlinParamRelation(o, tbl), rs))
		} else {
			return xaVlinParamGuards(alTail(os), tbl, as, rs)
		}
	}
}

// Wraps a phase's checks around the body without evaluating it on failure.
func xaVlinWrapCheck(gs any, body any) any {
	g := xaVecnConjList(gs)
	if (g == nil) {
		return body
	} else {
		return []any{
			[]any{
				alSym("if"),
				g,
				xaAirLCmodBodyExpr(body),
				[]any{alSym("__xa_b_error"), "Runtime type error\n"},
			},
		}
	}
}

// Tests whether any normalized parameter type carries a compound length.
func xaVlinParamsP(pts any) any {
	return alAnd(
		pts,
		func() any {
			return alOr(xaVlinPtypeSlots(alHead(pts)), func() any { return xaVlinParamsP(alTail(pts)) })
		},
	)
}

// Guards a union alternative's kind before reading a vector length for that alternative.
func xaVlinUnionGuards(p any, ms any, tbl any, captures any, cmod any, acc any) any {
	if (ms == nil) {
		return reverse(acc)
	} else {
		m := alHead(ms)
		x := xaVlinPtypeLin(m)
		g := xaAirLCmodMemberGuardExpr(p, m, cmod)
		if (g == nil) {
			return []any{true}
		} else {
			e := func() any {
				if (x == nil) {
					return nil
				} else if alTruthy(captures) {
					return alTail(xaAvlGet(xaVlinDescSuffix(x), captures))
				} else {
					return xaVlinGuardExpr(x, tbl)
				}
			}()
			h := func() any { if (e == nil) { return g }; return []any{alSym("and"), g, []any{alSym("__xa_b_="), []any{alSym("__xa_b_len"), p}, e}} }()
			return xaVlinUnionGuards(p, alTail(ms), tbl, captures, cmod, alCons(h, acc))
		}
	}
}

// Retains nullable short-circuiting and the normal union member order.
func xaVlinUnionGuard(p any, pt any, tbl any, captures any, cmod any) any {
	fl := xaAirLTyFlatten(pt)
	gs := xaVlinUnionGuards(p, alTail(fl), tbl, captures, cmod, nil)
	return alCons(alSym("or"), func() any { if alTruthy(alHead(fl)) { return alCons([]any{alSym("__xa_b_null"), p}, gs) }; return gs }())
}

// Builds the entry checks for compound lengths nested in guarded union alternatives.
func xaVlinUnionParamGuards(ps any, pts any, tbl any, cmod any, acc any) any {
	if ((ps == nil) || (pts == nil)) {
		return reverse(acc)
	} else {
		pt := alHead(pts)
		xs := func() any { if alTruthy(xaVlinPtypeUnionP(pt)) { return xaVlinPtypeSlots(pt) }; return nil }()
		return xaVlinUnionParamGuards(
			alTail(ps),
			alTail(pts),
			tbl,
			cmod,
			func() any { if alTruthy(xs) { return alCons(xaVlinUnionGuard(alHead(ps), pt, tbl, nil, cmod), xaAppendFast(reverse(xaVlinReturnPres(xs, tbl, nil)), acc)) }; return acc }(),
		)
	}
}

// Builds a non-negative precondition for each required return length.
func xaVlinReturnPres(xs any, tbl any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		g := xaVlinReturnPre(alHead(xs), tbl)
		return xaVlinReturnPres(
			alTail(xs),
			tbl,
			func() any { if alTruthy(g) { return alCons(g, acc) }; return acc }(),
		)
	}
}

// Wraps a whole mixed signature in kind, anchor and relational checks, in that order.
func xaVlinWrapParamGuards(rparams any, rptypes any, body any, cmod any, rtype any) any {
	rl := xaVlinPtypeSlots(rtype)
	if (!(alTruthy(rl) || alTruthy(xaVlinParamsP(rptypes)))) {
		return xaAirLCmodWrapParamGuardsRev(rparams, rptypes, body, cmod)
	} else {
		ps := reverse(rparams)
		pts := reverse(rptypes)
		os := xaVecnPrefixOccs(rparams, rptypes, nil)
		tbl := xaVlinAnchorMap(ps, pts, os)
		phases := xaVlinParamGuards(os, tbl, nil, nil)
		unions := xaVlinUnionParamGuards(ps, pts, tbl, cmod, nil)
		relations := xaAppendFast(alTail(phases), xaAppendFast(unions, xaVlinReturnPres(rl, tbl, nil)))
		return xaAirLCmodWrapParamGuardsRev(
			rparams,
			rptypes,
			xaVlinWrapCheck(alHead(phases), xaVlinWrapCheck(relations, body)),
			cmod,
		)
	}
}

// Snapshots the expected lengths once before any union-returning body can rebind its arguments.
func xaVlinUnionCaptures(xs any, tbl any, gid any, bindings any, captures any) any {
	if (xs == nil) {
		return alCons(reverse(bindings), captures)
	} else {
		x := alHead(xs)
		key := xaVlinDescSuffix(x)
		sym := alSym(alCat("__xa_vlin_expected_", alStr(gid)))
		return xaVlinUnionCaptures(
			alTail(xs),
			tbl,
			(gid + 1),
			alCons([]any{sym, xaVlinGuardExpr(x, tbl)}, bindings),
			xaAvlPut(key, sym, captures),
		)
	}
}

// Enforces a compound length on the chosen return alternative, keeping the value single-evaluated.
func xaVlinWrapRetUnion(body any, rtype any, params any, pts any, cmod any) any {
	xs := func() any { if alTruthy(xaVlinPtypeUnionP(rtype)) { return xaVlinPtypeSlots(rtype) }; return nil }()
	if (xs == nil) {
		return body
	} else {
		rp := xaAirLCmodRevParamTypes(params, pts, nil, nil)
		tbl := xaVlinAnchorMap(params, pts, xaVecnPrefixOccs(alHead(rp), alTail(rp), nil))
		lns := xaVlinUnionCaptures(xs, tbl, 0, nil, nil)
		guard := xaVlinUnionGuard(alSym("__air_ret"), rtype, tbl, alTail(lns), cmod)
		return []any{
			[]any{
				alSym("let"),
				alHead(lns),
				[]any{
					alSym("let"),
					[]any{[]any{alSym("__air_ret"), xaAirLCmodBodyExpr(body)}},
					[]any{
						alSym("if"),
						guard,
						alSym("__air_ret"),
						[]any{alSym("__xa_b_error"), "Runtime type error\n"},
					},
				},
			},
		}
	}
}

// Finds the expected return length even when its atomic name was introduced by a self-anchor.
func xaVlinRetExpected(rtype any, params any, pts any) any {
	rl := xaVlinPtypeLin(rtype)
	rn := xaVecnPtypeSym(rtype)
	if (alTruthy(rl) || (alTruthy(rn) && alTruthy(xaVlinParamsP(pts)))) {
		rp := xaAirLCmodRevParamTypes(params, pts, nil, nil)
		tbl := xaVlinAnchorMap(params, pts, xaVecnPrefixOccs(alHead(rp), alTail(rp), nil))
		ent := func() any { if alTruthy(rn) { return xaAvlGet(rn, tbl) }; return nil }()
		if alTruthy(rl) {
			return xaVlinGuardExpr(rl, tbl)
		} else if alTruthy(ent) {
			return nth(1, ent)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Captures the expected return length before the body could rebind an input parameter.
func xaVlinWrapRetExpected(body any, rtype any, expected any) any {
	pt := func() any { if alTruthy(xaVecnPtypeOptP(rtype)) { return alSub(rtype, 4, alLen(rtype)) }; return rtype }()
	kind := xaTypVecnKind(pt)
	kguard := func() any { if alEqual(kind, "vec") { return []any{alSym("__xa_plain_vec_p"), alSym("__air_ret")} }; return []any{alSym(alCat("__xa_b_", alCat(kind, "p"))), alSym("__air_ret")} }()
	g0 := []any{
		alSym("and"),
		kguard,
		[]any{
			alSym("__xa_b_="),
			[]any{alSym("__xa_b_len"), alSym("__air_ret")},
			alSym("__xa_vlin_expected"),
		},
	}
	g := func() any { if alTruthy(xaVecnPtypeOptP(rtype)) { return []any{alSym("or"), []any{alSym("__xa_b_null"), alSym("__air_ret")}, g0} }; return g0 }()
	return []any{
		[]any{
			alSym("let"),
			[]any{[]any{alSym("__xa_vlin_expected"), expected}},
			[]any{
				alSym("let"),
				[]any{[]any{alSym("__air_ret"), xaAirLCmodBodyExpr(body)}},
				[]any{alSym("if"), g, alSym("__air_ret"), []any{alSym("__xa_b_error"), "Runtime type error\n"}},
			},
		},
	}
}

