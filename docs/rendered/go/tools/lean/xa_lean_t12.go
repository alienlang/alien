// [Alien pure view (go) | 69 fns, 0 structs | 0 effectful]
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
	default:
		return 0
	}
}
func alStr(x any) string { if s, ok := x.(string); ok { return s }; return "" }
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alGet(m map[any]any, k any) any { return m[k] }
func alPut(m any, k, v any) any {
	if mp, ok := m.(map[any]any); ok {
		out := make(map[any]any, len(mp)+1)
		for mk, mv := range mp { out[mk] = mv }
		out[k] = v
		return out
	}
	return m
}
func alHas(m map[any]any, k any) bool { _, ok := m[k]; return ok }

// Byte-wise `<` on two strings, used to canonicalize symbol-union member lists so
// two spellings of one closed union produce the identical internal kind.
// local
func xalT12StrLtLoop(a string, b string, i int64, na int64, nb int64) bool {
	if (i >= na) {
		return (nb > na)
	} else if (i >= nb) {
		return nil
	} else {
		ca := alAt(a, i)
		cb := alAt(b, i)
		if (ca < cb) {
			return true
		} else if (ca > cb) {
			return nil
		} else {
			return xalT12StrLtLoop(a, b, alWrap((i + 1)), na, nb)
		}
	}
}

// Total order on member names; `xal-t12-sort-strs` relies on it for a canonical kind.
// local
func xalT12StrLtP(a string, b string) bool {
	return xalT12StrLtLoop(a, b, 0, alLen(a), alLen(b))
}

// Inserts one name into an already sorted list, keeping the ascending order.
// local
func xalT12InsertStr(x string, xs []string, acc []string) []string {
	if (xs == nil) {
		return xalRevAppend(acc, []any{x})
	} else if alTruthy(xalT12StrLtP(x, alHead(xs))) {
		return xalRevAppend(acc, alCons(x, xs))
	} else {
		return xalT12InsertStr(x, alTail(xs), alCons(alHead(xs), acc))
	}
}

// Insertion-sorts member names; unions are tiny, so the quadratic cost is irrelevant.
// local
func xalT12SortStrs(xs []string, acc []string) []string {
	if (xs == nil) {
		return acc
	} else {
		return xalT12SortStrs(alTail(xs), xalT12InsertStr(alHead(xs), acc, nil))
	}
}

// Reports the first name repeated in a sorted list, so a duplicate union arm is rejected
// instead of being silently de-duplicated.
// local
func xalT12SortedDup(xs []string) *string {
	if (xs == nil) {
		return nil
	} else if (alTail(xs) == nil) {
		return nil
	} else if alEqual(alHead(xs), alHead(alTail(xs))) {
		return alHead(xs)
	} else {
		return xalT12SortedDup(alTail(xs))
	}
}

// A singleton symbol literal names a REAL symbol: `'nil`, `'t` and an empty name are not types.
// local
func xalT12SymOkP(s any) bool {
	return (symbolp(s) && (!(s == nil)) && (!(alEq(s, true))) && (alLen(alStr(s)) > 0))
}

// Recognizes the reader form of `'x`, whatever the quoted datum turns out to be.
// local
func xalT12QuoteFormP(ty any) bool {
	return (pairp(ty) &&
		alTruthy(xalProperListP(ty)) &&
		(xalProperListLen(ty) == 2) &&
		alEq(alHead(ty), alSym("quote")))
}

// Interned name of a valid singleton symbol literal type, or nil when the quoted datum is
// not a real symbol (`'nil`, `'t`, `'(a b)`, `'"s"`, `'3` all yield nil).
func xalT12SymlitName(ty any) *string {
	if (alTruthy(xalT12QuoteFormP(ty)) && alTruthy(xalT12SymOkP(alHead(alTail(ty))))) {
		return alStr(alHead(alTail(ty)))
	} else {
		panic("non-exhaustive")
	}
}

// Collects member names of a union whose arms are ALL singleton symbol literals;
// nil as soon as one arm is an ordinary type, which marks the union as mixed, not closed.
// local
func xalT12UnionNames(xs any, acc []string) *[]string {
	if (xs == nil) {
		return reverse(acc)
	} else if (!pairp(xs)) {
		return nil
	} else {
		nm := xalT12SymlitName(alHead(xs))
		if (nm == nil) {
			return nil
		} else {
			return xalT12UnionNames(alTail(xs), alCons(nm, acc))
		}
	}
}

// Is this type expression an `(or ...)` head, under any accepted spelling?
// local
func xalT12OrHeadP(ty any) bool {
	return (pairp(ty) &&
		alTruthy(xalProperListP(ty)) &&
		symbolp(alHead(ty)) &&
		(!(alHead(ty) == nil)) &&
		(!(alEq(alHead(ty), true))) &&
		alEqual(stringDowncase(alStr(alHead(ty))), "or"))
}

// Raw (unsorted, possibly duplicated) member names of a closed singleton symbol union,
// covering both the one-member spelling `'ok` and `(or 'get 'post)`.
// local
func xalT12RawSymset(ty any) *[]string {
	one := xalT12SymlitName(ty)
	if (!(one == nil)) {
		return []any{one}
	} else if alTruthy(xalT12OrHeadP(ty)) {
		return xalT12UnionNames(alTail(ty), nil)
	} else {
		return nil
	}
}

// Drops repeated names from an already sorted list, so the canonical kind really is duplicate
// free (the duplicate-preserving sort is what `xal-t12-symtype-error` needs to REPORT them).
// local
func xalT12DedupSorted(xs []string, acc []string) []string {
	if (xs == nil) {
		return reverse(acc)
	} else if (pairp(acc) && alEqual(alHead(xs), alHead(acc))) {
		return xalT12DedupSorted(alTail(xs), acc)
	} else {
		return xalT12DedupSorted(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Cross-tool parity caps from the shared SPEC: at most 512 arms in a closed symbol union and at
// most 64 predicates in a refinement, so no tool can be driven past another's limit.
func xalT12MaxUnionArms() int64 {
	return 512
}

// Predicate-count cap of one refinement, shared with `alien-verify` and `alien-opt`.
func xalT12MaxPreds() int64 {
	return 64
}

// Canonical internal kind `(symset "a" "b" ...)` of a closed singleton symbol union, with
// members sorted and de-duplicated; nil for every other type expression (a mixed union
// included, since only a closed union drives `case` exhaustiveness).
func xalT12SymsetKind(ty any) any {
	raw := xalT12RawSymset(ty)
	if (raw == nil) {
		return nil
	} else {
		return alCons(alSym("symset"), xalT12DedupSorted(xalT12SortStrs(raw, nil), nil))
	}
}

// Does this internal kind descriptor carry a closed singleton symbol union?
func xalT12SymsetKindP(k any) bool {
	return (pairp(k) &&
		alTruthy(xalProperListP(k)) &&
		alEq(alHead(k), alSym("symset")) &&
		pairp(alTail(k)))
}

// Member name list of a `(symset ...)` kind.
func xalT12SymsetMembers(k any) []string {
	if alTruthy(xalT12SymsetKindP(k)) {
		return alTail(k)
	} else {
		panic("non-exhaustive")
	}
}

// Is `x` one of the member names? Membership drives both `case` reachability and subkinding.
func xalT12MemberP(x string, xs []string) bool {
	if (xs == nil) {
		return nil
	} else if alEqual(x, alHead(xs)) {
		return true
	} else {
		return xalT12MemberP(x, alTail(xs))
	}
}

// `(symset A)` flows into `(symset B)` exactly when A is a subset of B; plain `sym` never does.
func xalT12SymsetSubsetP(a []string, b []string) bool {
	if (a == nil) {
		return true
	} else if alTruthy(xalT12MemberP(alHead(a), b)) {
		return xalT12SymsetSubsetP(alTail(a), b)
	} else {
		return nil
	}
}

// Keeps a typed call site that passes a symbol literal (or a branch over several) to a
// closed-symbol-union position on the typed lane instead of dropping the caller to the AVal
// model. Every receiving position of a closed union carries its membership as a kernel-checked
// obligation (a parameter as `_h_reqN`, a return or a constructor field as a `_spec` conjunct),
// so a member argument is discharged and a non-member such as `'delete` is REFUTED by the Lean
// kernel rather than silently skipped. Membership is deliberately not pre-filtered here: the
// kernel, not this classifier, is what decides it.
func xalT12SymsetFlowOkP(actual any, expected any) bool {
	return (alTruthy(xalT12SymsetKindP(actual)) && alTruthy(xalT12SymsetKindP(expected)))
}

// Least upper bound of two closed-symbol-union kinds at a control-flow merge, so
// `(if c 'get 'post)` is kinded `(symset "get" "post")` rather than failing to join two
// one-member kinds; members stay sorted and de-duplicated to keep kinds comparable with `equal`.
func xalT12SymsetJoin(a any, b any) any {
	if (!(alTruthy(xalT12SymsetKindP(a)) && alTruthy(xalT12SymsetKindP(b)))) {
		return nil
	} else {
		return alCons(alSym("symset"), xalT12DedupSorted(
			xalT12SortStrs(xalAppendFast(xalT12SymsetMembers(a), xalT12SymsetMembers(b)), nil),
			nil,
		))
	}
}

// Rejects the malformed singleton-symbol spellings with a precise message; nil when the type
// expression is either a well-formed closed union or simply not a symbol-literal type at all.
func xalT12SymtypeError(ty any) *string {
	if (alTruthy(xalT12QuoteFormP(ty)) && (xalT12SymlitName(ty) == nil)) {
		return alCat("Type error: singleton symbol literal type must quote a real symbol, not ", formatSexp(alHead(alTail(ty))))
	} else if (alTruthy(xalT12OrHeadP(ty)) && (xalProperListLen(alTail(ty)) > xalT12MaxUnionArms())) {
		return alCat("Type error: singleton symbol union exceeds the ", alStr(xalT12MaxUnionArms()), " arm cap")
	} else if (!alTruthy(xalT12OrHeadP(ty))) {
		return nil
	} else if (alTruthy(xalT12UnionHasNestedOrP(alTail(ty))) && alTruthy(xalT12MentionsSymlitP(ty))) {
		return alCat("Type error: nested union ", formatSexp(ty), " may not carry singleton symbol literals; write one flat (or ...)")
	} else if (!(xalT12UnionDupError(ty) == nil)) {
		return xalT12UnionDupError(ty)
	} else {
		raw := xalT12RawSymset(ty)
		if (raw == nil) {
			return nil
		} else if (xalProperListLen(raw) == 1) {
			return alCat("Type error: one-arm singleton symbol union ", formatSexp(ty), " is not a union; write ", formatSexp(alHead(alTail(ty))))
		} else {
			dup := xalT12SortedDup(xalT12SortStrs(raw, nil))
			if (dup == nil) {
				return nil
			} else {
				return alCat("Type error: duplicate member '", dup, " in singleton symbol union ", formatSexp(ty))
			}
		}
	}
}

// Message naming a symbol-literal arm repeated in a union, whether or not the union is closed.
// local
func xalT12UnionDupError(ty any) *string {
	dup := xalT12SortedDup(xalT12SortStrs(xalT12UnionSymlits(alTail(ty), nil), nil))
	if (dup == nil) {
		return nil
	} else {
		return alCat("Type error: duplicate member '", dup, " in singleton symbol union ", formatSexp(ty))
	}
}

// Member names of the singleton symbol arms of a union, ordinary type arms skipped.  A duplicate
// among them is rejected whether or not the union is closed.
// local
func xalT12UnionSymlits(xs any, acc []string) []string {
	if (!pairp(xs)) {
		return reverse(acc)
	} else {
		nm := xalT12SymlitName(alHead(xs))
		return xalT12UnionSymlits(
			alTail(xs),
			func() any { if (nm == nil) { return acc }; return alCons(nm, acc) }(),
		)
	}
}

// Is one of this union's arms itself an `(or ...)`?  A nested union carrying symbol literals is
// rejected rather than flattened, so both tools read one flat member list.
// local
func xalT12UnionHasNestedOrP(xs any) bool {
	if (!pairp(xs)) {
		return nil
	} else if alTruthy(xalT12OrHeadP(alHead(xs))) {
		return true
	} else {
		return xalT12UnionHasNestedOrP(alTail(xs))
	}
}

// Does a type expression mention a singleton symbol literal anywhere?
// local
func xalT12MentionsSymlitP(ty any) bool {
	if (!(xalT12SymlitName(ty) == nil)) {
		return true
	} else if (!pairp(ty)) {
		return nil
	} else if (!alTruthy(xalProperListP(ty))) {
		return nil
	} else {
		return xalT12MentionsSymlitList(alTail(ty))
	}
}

// Scans a type-argument list for a singleton symbol literal.
// local
func xalT12MentionsSymlitList(xs any) bool {
	if (!pairp(xs)) {
		return nil
	} else if alTruthy(xalT12MentionsSymlitP(alHead(xs))) {
		return true
	} else {
		return xalT12MentionsSymlitList(alTail(xs))
	}
}

// Does any nested position of a type expression hold a quoted symbol? A singleton symbol type
// is only valid in parameter, return, field and alias-target position, so a nested one is rejected.
func xalT12NestedSymlitP(ty any, topP bool) bool {
	if alTruthy(xalT12QuoteFormP(ty)) {
		return (!alTruthy(topP))
	} else if (!pairp(ty)) {
		return nil
	} else if (!alTruthy(xalProperListP(ty))) {
		return nil
	} else if (alTruthy(topP) && alTruthy(xalT12OrHeadP(ty))) {
		return xalT12NestedSymlitTopList(alTail(ty))
	} else {
		return xalT12NestedSymlitList(alTail(ty))
	}
}

// Applies the nested-position test to union arms, which inherit the union's own position.
func xalT12NestedSymlitTopList(xs any) bool {
	if (!pairp(xs)) {
		return nil
	} else if alTruthy(xalT12NestedSymlitP(alHead(xs), true)) {
		return true
	} else {
		return xalT12NestedSymlitTopList(alTail(xs))
	}
}

// Scans a type-argument list for a quoted symbol in a position nothing can discharge.
func xalT12NestedSymlitList(xs any) bool {
	if (!pairp(xs)) {
		return nil
	} else if alTruthy(xalT12NestedSymlitP(alHead(xs), nil)) {
		return true
	} else {
		return xalT12NestedSymlitList(alTail(xs))
	}
}

// A binder must be a real symbol that is not a builtin type name.  It deliberately does NOT have
// to differ from a declared type name: Alien folds symbol case, so `(type P (i64 p ...))` reads as
// `(type p (i64 p ...))`, and there the binder SHADOWS the alias inside the predicate.  The base is
// constrained separately by `xal-t12-atomic-base-p`, so nothing is confused by allowing this.
// local
func xalT12BinderOkP(b any, tmap any) bool {
	return (symbolp(b) &&
		(!(b == nil)) &&
		(!(alEq(b, true))) &&
		(!(alEq(b, alSym("_")))) &&
		(alLen(alStr(b)) > 0) &&
		(!alTruthy(xalKnownTypeSymP(b))) &&
		(true || (tmap == nil)))
}

// Binder hygiene: a refinement binder may not shadow a declared type, struct, ADT or variant name,
// nor a builtin operation.  The alias's OWN name is the one exemption, because Alien folds symbol
// case and module flattening qualifies a binder and its alias to the same symbol, so
// `(type P (i64 p (>= p 1)))` is a legitimate shadow of the alias inside its own predicate.
func xalT12BinderHygieneError(b any, blocked map[any]bool, self any) *string {
	if ((!(self == nil)) && alEq(b, self)) {
		return nil
	} else if alHas(blocked, b) {
		return alCat("Type error: refinement binder ", alStr(b), " shadows a declared type, struct, ADT or variant name")
	} else if (alTruthy(xalPureBuiltinP(b)) || alTruthy(xalImpureOpP(b))) {
		return alCat("Type error: refinement binder ", alStr(b), " shadows the builtin operation ", alStr(b))
	} else {
		return nil
	}
}

// Reports a refinement that declares more predicates than the shared cross-tool cap allows.
func xalT12PredCapError(ty any) *string {
	if (xalProperListLen(alTail(alTail(ty))) <= xalT12MaxPreds()) {
		return nil
	} else {
		return alCat("Type error: refinement ", formatSexp(alHead(ty)), " exceeds the ", alStr(xalT12MaxPreds()), " predicate cap")
	}
}

// The builtin scalar bases an INLINE refinement may refine.  An inline refinement may not chain on
// another refinement alias: `alien-verify` does not model that shape, so both tools require a named
// `(type ...)` chain instead and reject the inline spelling fail closed.
func xalT12BuiltinBaseP(b any) bool {
	if (!(symbolp(b) && (!(b == nil)) && (!(alEq(b, true))))) {
		return nil
	} else {
		s := stringDowncase(alStr(b))
		return (alEqual(s, "i64") ||
			alEqual(s, "int") ||
			alEqual(s, "integer") ||
			alEqual(s, "fixnum") ||
			alEqual(s, "f64") ||
			alEqual(s, "float") ||
			alEqual(s, "bool") ||
			alEqual(s, "boolean") ||
			alEqual(s, "str") ||
			alEqual(s, "string") ||
			alEqual(s, "sym") ||
			alEqual(s, "symbol") ||
			alEqual(s, "num") ||
			alEqual(s, "number"))
	}
}

// A refinement base must name an ATOMIC type: a builtin scalar, or a declared 0-arity user type or
// refinement alias.  Container and length-indexed heads are excluded, so `(i64-vec N)` and
// `(map a (> a 1))` keep their ordinary readings instead of being parsed as refinements.
// local
func xalT12AtomicBaseP(b any, tmap any) bool {
	if (!(symbolp(b) && (!(b == nil)) && (!(alEq(b, true))))) {
		return nil
	} else {
		s := stringDowncase(alStr(b))
		return (alEqual(s, "i64") ||
			alEqual(s, "int") ||
			alEqual(s, "integer") ||
			alEqual(s, "fixnum") ||
			alEqual(s, "f64") ||
			alEqual(s, "float") ||
			alEqual(s, "bool") ||
			alEqual(s, "boolean") ||
			alEqual(s, "str") ||
			alEqual(s, "string") ||
			alEqual(s, "sym") ||
			alEqual(s, "symbol") ||
			alEqual(s, "num") ||
			alEqual(s, "number") ||
			((!alTruthy(xalKnownTypeSymP(b))) &&
				(!(tmap == nil)) &&
				alHas(tmap, b) &&
				alTruthy(xalTmapEntryIsZeroP(alGet(tmap, b)))))
	}
}

// Recognizes the GRAMMAR-LOCKed refinement shape: a proper list of length >= 3 whose head is a
// symbol naming a base type, whose second element is a fresh binder and whose remaining
// elements are all pairs (pure boolean contract expressions over the binder).
func xalT12RefineFormP(ty any, tmap any) bool {
	return (pairp(ty) &&
		alTruthy(xalProperListP(ty)) &&
		(xalProperListLen(ty) >= 3) &&
		alTruthy(xalT12AtomicBaseP(alHead(ty), tmap)) &&
		alTruthy(xalT12BinderOkP(alHead(alTail(ty)), tmap)) &&
		alTruthy(xalT12AllPairsP(alTail(alTail(ty)))))
}

// Every predicate of a refinement must be a compound form; a bare symbol or literal is not one.
func xalT12AllPairsP(xs any) bool {
	if (xs == nil) {
		return true
	} else if (!pairp(xs)) {
		return nil
	} else if (!pairp(alHead(xs))) {
		return nil
	} else {
		return xalT12AllPairsP(alTail(xs))
	}
}

// Flags the length-2 spelling `(i64 p)`, which carries no predicate and is therefore rejected
// rather than silently treated as an ordinary alias with a stray binder.
func xalT12RefineZeroPredP(ty any, tmap any) bool {
	return (pairp(ty) &&
		alTruthy(xalProperListP(ty)) &&
		(xalProperListLen(ty) == 2) &&
		alTruthy(xalT12AtomicBaseP(alHead(ty), tmap)) &&
		alTruthy(xalT12BinderOkP(alHead(alTail(ty)), tmap)))
}

// Collects every symbol occurring anywhere in a form, used to build the parameter and
// lexically-bound name sets the pass compares against.
func xalT12SymsLoop(work []any, acc map[any]bool) map[any]bool {
	if (work == nil) {
		return acc
	} else {
		e := alHead(work)
		rem := alTail(work)
		if (symbolp(e) && (!(e == nil)) && (!(alEq(e, true)))) {
			return xalT12SymsLoop(rem, alPut(acc, e, true))
		} else if pairp(e) {
			return xalT12SymsLoop(alCons(alHead(e), alCons(alTail(e), rem)), acc)
		} else {
			return xalT12SymsLoop(rem, acc)
		}
	}
}

// Is every value position of a refinement predicate either the binder itself or a literal?  A
// predicate that mentions ANY other name is REJECTED: substituting the subject for the binder
// would otherwise capture that name at the use site and yield a vacuous hypothesis such as
// `x < x`, from which the kernel proves anything.  Operator heads are not value positions.
func xalT12PredClosedP(e any, binder any) bool {
	if alTruthy(xalT12QuoteFormP(e)) {
		return true
	} else if (symbolp(e) && (!(e == nil)) && (!(alEq(e, true)))) {
		return alEq(e, binder)
	} else if (!pairp(e)) {
		return true
	} else if (!alTruthy(xalProperListP(e))) {
		return nil
	} else if (symbolp(alHead(e)) && (!(alHead(e) == nil)) && (!(alEq(alHead(e), true)))) {
		return xalT12PredClosedList(alTail(e), binder)
	} else {
		return nil
	}
}

// Applies the closed-predicate test across an argument or predicate list.
func xalT12PredClosedList(xs any, binder any) bool {
	if (!pairp(xs)) {
		return true
	} else if alTruthy(xalT12PredClosedP(alHead(xs), binder)) {
		return xalT12PredClosedList(alTail(xs), binder)
	} else {
		return nil
	}
}

// Reports the refinement whose predicates are not closed over their own binder, naming the
// offending type so the author can see which predicate leaks a free name.
func xalT12RefineOpenError(ty any) *string {
	if alTruthy(xalT12PredClosedList(alTail(alTail(ty)), alHead(alTail(ty)))) {
		return nil
	} else {
		return alCat("Type error: refinement predicate in ", formatSexp(ty), " mentions a name other than its ", "binder ", alStr(alHead(alTail(ty))), "; a refinement predicate must be closed over its binder")
	}
}

// Rewrites every occurrence of the refinement binder to the concrete subject expression.
// Quoted data is rewritten too only when it is not a `quote` form, so `'p` keeps its meaning.
func xalT12Subst(e any, from any, to_2 any) any {
	if alEq(e, from) {
		return to_2
	} else if alTruthy(xalT12QuoteFormP(e)) {
		return e
	} else if pairp(e) {
		return alCons(xalT12Subst(alHead(e), from, to_2), xalT12Subst(alTail(e), from, to_2))
	} else {
		return e
	}
}

// Substitutes the binder across a whole predicate list.
func xalT12SubstList(xs any, from any, to_2 any, acc []any) []any {
	if (!pairp(xs)) {
		return reverse(acc)
	} else {
		return xalT12SubstList(alTail(xs), from, to_2, alCons(xalT12Subst(alHead(xs), from, to_2), acc))
	}
}

// Folds a predicate list into one contract expression: a single predicate stays as written and
// several become the implicit conjunction the grammar lock prescribes.
func xalT12Conj(preds any) any {
	if (!pairp(preds)) {
		return nil
	} else if (alTail(preds) == nil) {
		return alHead(preds)
	} else {
		return alCons(alSym("and"), preds)
	}
}

// The six Wave-T9B length-indexed families and nothing else: `(vec T N)` plus the five packed
// lanes.  Returns the canonical family name for a type head, or nil.
func xalT12VecFamily(hd any) *string {
	if (!symbolp(hd)) {
		return nil
	} else {
		s := xalUnbangTypeStr(hd)
		if (alEqual(s, "vec") || alEqual(s, "vector")) {
			return "vec"
		} else if alEqual(s, "i64-vec") {
			return "i64-vec"
		} else if alEqual(s, "i32-vec") {
			return "i32-vec"
		} else if alEqual(s, "u8-vec") {
			return "u8-vec"
		} else if alEqual(s, "f32-vec") {
			return "f32-vec"
		} else if alEqual(s, "f64-vec") {
			return "f64-vec"
		} else {
			return nil
		}
	}
}

// Length operator the verifier MODELS for a family; nil for the two float lanes, whose length
// is unmodelled and therefore contributes neither an assumption nor an obligation.
func xalT12FamilyLenop(fam string) *AlSym {
	if alEqual(fam, "vec") {
		return alSym("vec-len")
	} else if alEqual(fam, "i64-vec") {
		return alSym("i64-vec-len")
	} else if alEqual(fam, "i32-vec") {
		return alSym("i32-vec-len")
	} else if alEqual(fam, "u8-vec") {
		return alSym("u8-vec-len")
	} else {
		return nil
	}
}

// Index position of the length slot for a family: `(vec T N)` carries it second, the packed
// lanes first.  Returns -1 when the arity does not match a length-indexed spelling.
// local
func xalT12LenSlot(fam string, nargs int64) int64 {
	if (alEqual(fam, "vec") && (nargs == 2)) {
		return 1
	} else if ((!(alEqual(fam, "vec"))) && (nargs == 1)) {
		return 0
	} else {
		return -1
	}
}

// Splits a top-level length-indexed vector type into `(family . length-expression)`, or nil when
// the type is not one of the six families applied with a length slot.
func xalT12VecTypeParts(ty any) any {
	if (!(pairp(ty) && alTruthy(xalProperListP(ty)) && symbolp(alHead(ty)))) {
		return nil
	} else {
		fam := xalT12VecFamily(alHead(ty))
		args := alTail(ty)
		n := xalProperListLen(args)
		if (fam == nil) {
			return nil
		} else {
			slot := xalT12LenSlot(fam, n)
			if (slot < 0) {
				return nil
			} else {
				return alCons(fam, nth(slot, args))
			}
		}
	}
}

// The element type of a `(vec T N)`, needed to reject `N` used as length AND element variable.
func xalT12VecElemType(ty any) any {
	if (pairp(ty) &&
		alTruthy(xalProperListP(ty)) &&
		symbolp(alHead(ty)) &&
		alEqual(xalT12VecFamily(alHead(ty)), "vec") &&
		(xalProperListLen(alTail(ty)) == 2)) {
		return alHead(alTail(ty))
	} else {
		return nil
	}
}

// Length variable carried at the top level of a type, when that symbol is bound by the enclosing
// generic header.  A literal length, an unbound symbol and a non-vector type all yield nil.
func xalT12TypeLenvar(ty any, tparams any) *AlSym {
	parts := xalT12VecTypeParts(ty)
	if (parts == nil) {
		return nil
	} else {
		lv := alTail(parts)
		if (symbolp(lv) && (!(lv == nil)) && (!(alEq(lv, true))) && (!(member(lv, tparams) == nil))) {
			return lv
		} else {
			panic("non-exhaustive")
		}
	}
}

// A length slot holding a symbol the enclosing header does NOT bind is a free length variable and
// must be rejected fail closed rather than read as an element type or ignored.
func xalT12FreeLenvar(ty any, tparams any) *AlSym {
	parts := xalT12VecTypeParts(ty)
	if (parts == nil) {
		return nil
	} else {
		lv := alTail(parts)
		if (symbolp(lv) &&
			(!(lv == nil)) &&
			(!(alEq(lv, true))) &&
			(!(alEq(lv, alSym("_")))) &&
			(member(lv, tparams) == nil) &&
			(xalVecLenLitP(lv) == nil)) {
			return lv
		} else {
			panic("non-exhaustive")
		}
	}
}

// Type arguments of a length-indexed type with its LENGTH slot removed, so a length variable can
// be looked for in every other position of the same type.
// local
func xalT12VecNonlenArgs(ty any, idx int64, slot int64, acc []any) []any {
	if (!pairp(ty)) {
		return reverse(acc)
	} else {
		return xalT12VecNonlenArgs(
			alTail(ty),
			alWrap((idx + 1)),
			slot,
			func() any { if (idx == slot) { return acc }; return alCons(alHead(ty), acc) }(),
		)
	}
}

// Does a type mention `lv` anywhere OTHER than in its own top-level length slot?  A header
// parameter is either a length variable or an element type variable, never both, so any such
// mention is a clash and is rejected fail closed.
func xalT12TyNonlenMentionsP(ty any, lv any) bool {
	if alEq(ty, lv) {
		return true
	} else if (!pairp(ty)) {
		return nil
	} else if (!alTruthy(xalProperListP(ty))) {
		return nil
	} else {
		parts := xalT12VecTypeParts(ty)
		if (parts == nil) {
			return xalT12TyNonlenList(alTail(ty), lv)
		} else {
			return xalT12TyNonlenList(xalT12VecNonlenArgs(alTail(ty), 0, xalT12LenSlotOf(ty), nil), lv)
		}
	}
}

// Scans a type-argument list for a non-length mention of a length variable.
func xalT12TyNonlenList(xs any, lv any) bool {
	if (!pairp(xs)) {
		return nil
	} else if alTruthy(xalT12TyNonlenMentionsP(alHead(xs), lv)) {
		return true
	} else {
		return xalT12TyNonlenList(alTail(xs), lv)
	}
}

// Argument index of the length slot of a length-indexed type (`-1` when it has none).
func xalT12LenSlotOf(ty any) int64 {
	if (!(pairp(ty) && alTruthy(xalProperListP(ty)) && symbolp(alHead(ty)))) {
		return -1
	} else {
		fam := xalT12VecFamily(alHead(ty))
		if (fam == nil) {
			return -1
		} else {
			return xalT12LenSlot(fam, xalProperListLen(alTail(ty)))
		}
	}
}

// Builds the modelled length term `(<lenop> subject)` for a length-indexed type, or nil on an
// unmodelled float lane.
func xalT12LenTerm(ty any, subject any) any {
	parts := xalT12VecTypeParts(ty)
	if (parts == nil) {
		return nil
	} else {
		op := xalT12FamilyLenop(alHead(parts))
		if (op == nil) {
			return nil
		} else {
			return []any{op, subject}
		}
	}
}

// Could this length slot hold a symbolic length variable? Used where the enclosing header is not
// available; the signature audit still rejects a symbol the header does not bind.
func xalT12LenSymP(n any) bool {
	return (symbolp(n) &&
		(!(n == nil)) &&
		(!(alEq(n, true))) &&
		(!(alEq(n, alSym("_")))) &&
		(!alTruthy(xalKnownTypeSymP(n))))
}

// Accepts a length slot that is either a literal within the existing cap or a symbol the type
// environment binds as a 0-arity parameter, so a genuinely free symbol stays rejected.
func xalT12VlenSlotOkP(n any, tmap any) bool {
	return ((!(xalVecLenLitP(n) == nil)) ||
		(alTruthy(xalT12LenSymP(n)) &&
			(!(tmap == nil)) &&
			alHas(tmap, n) &&
			alTruthy(xalTmapEntryIsZeroP(alGet(tmap, n)))))
}

// Is this internal kind a symbol-valued one? Both plain `sym` and a closed `(symset ...)` are
// `AVal` in Lean, so equality between them is ordinary AVal equality.
func xalT12SymishP(k any) bool {
	return (alEq(k, alSym("sym")) || alTruthy(xalT12SymsetKindP(k)))
}

// Are two operand kinds admissible for `eq` / `equal` as symbol values? `AVal` has decidable
// equality in the prelude and the runtime compares interned symbols by value, so the model agrees.
func xalT12SymCmpOkP(a any, b any) bool {
	return (alTruthy(xalT12SymishP(a)) && alTruthy(xalT12SymishP(b)))
}

// Every bare-symbol key of one `case` arm, or nil when the arm carries a key the closed-union
// translation cannot turn into an `AVal.sym` test.
// local
func xalT12ArmKeyNames(ks any, acc []string) *[]string {
	if (!pairp(ks)) {
		return reverse(acc)
	} else if alTruthy(xalT12SymOkP(alHead(ks))) {
		return xalT12ArmKeyNames(alTail(ks), alCons(alStr(alHead(ks)), acc))
	} else {
		return nil
	}
}

// Accumulates the member names an arm list covers; nil as soon as an arm is a catch-all or carries
// a key that is not a bare symbol, since neither case needs the last-arm rewrite.
// local
func xalT12CoverLoop(cls any, acc map[string]bool) *map[string]bool {
	if (!pairp(cls)) {
		return acc
	} else {
		cl := alHead(cls)
		if (!(pairp(cl) && pairp(alTail(cl)))) {
			return nil
		} else if (alEq(alHead(cl), true) || alEq(alHead(cl), alSym("else"))) {
			return nil
		} else {
			keys := alHead(cl)
			nms := xalT12ArmKeyNames(
				func() any { if (pairp(keys) && alTruthy(xalProperListP(keys))) { return keys }; return []any{keys} }(),
				nil,
			)
			if (nms == nil) {
				return nil
			} else {
				return xalT12CoverLoop(alTail(cls), xalT12PutNames(nms, acc))
			}
		}
	}
}

// Adds a list of covered member names to the coverage set.
// local
func xalT12PutNames(nms []string, acc map[string]bool) map[string]bool {
	if (nms == nil) {
		return acc
	} else {
		return xalT12PutNames(alTail(nms), alPut(acc, alHead(nms), true))
	}
}

// Is every member of the closed union covered by the accumulated arm keys?
// local
func xalT12CoversAllP(members []string, seen map[string]bool) bool {
	if (members == nil) {
		return true
	} else if alHas(seen, alHead(members)) {
		return xalT12CoversAllP(alTail(members), seen)
	} else {
		return nil
	}
}

// Replaces the key list of the final clause with `else`.
// local
func xalT12LastAsElse(cls any, acc []any) any {
	if (!pairp(cls)) {
		return reverse(acc)
	} else if (alTail(cls) == nil) {
		return xalRevAppend(acc, []any{alCons(alSym("else"), alTail(alHead(cls)))})
	} else {
		return xalT12LastAsElse(alTail(cls), alCons(alHead(cls), acc))
	}
}

// Drops one member name from a sorted singleton-symbol member list, used by false-branch `(eq x 's)` narrowing.
func xalT12DropMember(nm string, xs []string, acc []string) []string {
	if (xs == nil) {
		return reverse(acc)
	} else if alEqual(alHead(xs), nm) {
		return xalT12DropMember(nm, alTail(xs), acc)
	} else {
		return xalT12DropMember(nm, alTail(xs), alCons(alHead(xs), acc))
	}
}

// Narrows a `(symset ...)` or `sym` variable in `vt` under an `(eq x 's)` / `(equal 's x)` test and polarity.
func xalT12VtNarrowSymEq(a any, b any, truth bool, vt map[any]any) map[any]any {
	an := xalT12SymlitName(a)
	bn := xalT12SymlitName(b)
	v := func() any {
		if (symbolp(a) && (!(bn == nil))) {
			return a
		} else if (symbolp(b) && (!(an == nil))) {
			return b
		} else {
			return nil
		}
	}()
	nm := func() any { if (an == nil) { return bn }; return an }()
	if ((v == nil) || (nm == nil) || (!(alHas(vt, v)))) {
		return vt
	} else {
		k := alGet(vt, v)
		if alTruthy(xalT12SymsetKindP(k)) {
			ms := xalT12SymsetMembers(k)
			if alTruthy(truth) {
				if alTruthy(xalT12MemberP(nm, ms)) {
					return alPut(vt, v, []any{alSym("symset"), nm})
				} else {
					return vt
				}
			} else {
				rest := xalT12DropMember(nm, ms, nil)
				if (rest == nil) {
					return vt
				} else {
					return alPut(vt, v, alCons(alSym("symset"), rest))
				}
			}
		} else if (alTruthy(truth) && alEq(k, alSym("sym"))) {
			return alPut(vt, v, []any{alSym("symset"), nm})
		} else {
			return vt
		}
	}
}

// Turns the LAST arm of a `case` that is exhaustive over a closed singleton symbol union into the
// final `else` branch.  Sound only because the audit pass statically enforces exhaustiveness and
// the entry membership disjunction is a hypothesis on every theorem about the definition; the
// clause list is returned unchanged whenever either condition is not met, which fails closed.
func xalT12CaseExhaustiveElse(clauses any, sk any) any {
	if (!alTruthy(xalT12SymsetKindP(sk))) {
		return clauses
	} else {
		seen := xalT12CoverLoop(clauses, map[any]any{})
		if ((!(seen == nil)) && alTruthy(xalT12CoversAllP(xalT12SymsetMembers(sk), seen))) {
			return xalT12LastAsElse(clauses, nil)
		} else {
			return clauses
		}
	}
}

