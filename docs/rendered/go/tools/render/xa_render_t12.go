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
func alValues(xs ...any) []any { return xs }

// Recognize a singleton symbol literal in type position (the reader delivers `'ok` as `(quote ok)`),
// the type whose only inhabitant is that symbol; `'nil` and `'t` stay literals, never types.
func xarT12SymLitP(ty any) bool {
	return (pairp(ty) &&
		alTruthy(xarProperListP(ty)) &&
		pairp(alTail(ty)) &&
		(alTail(alTail(ty)) == nil) &&
		symbolp(alHead(ty)) &&
		(!(alHead(ty) == nil)) &&
		(!(alEq(alHead(ty), true))) &&
		alEqual(alStr(alHead(ty)), "quote") &&
		symbolp(alHead(alTail(ty))) &&
		(!(alHead(alTail(ty)) == nil)) &&
		(!(alEq(alHead(alTail(ty)), true))))
}

// Case-normalized member name of a singleton symbol literal, since Alien symbols are
// case-insensitive and every target spells the member in one canonical casing.
func xarT12SymLitName(ty any) string {
	return stringDowncase(alStr(alHead(alTail(ty))))
}

// Walk a flattened union's alternatives, giving up as soon as one is not a singleton symbol literal
// so a mixed union such as `(or 'ok str)` still renders member by member.
// local
func xarT12SymNamesLoop(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if (pairp(xs) && alTruthy(xarT12SymLitP(alHead(xs)))) {
		return xarT12SymNamesLoop(alTail(xs), alCons(xarT12SymLitName(alHead(xs)), acc))
	} else {
		return nil
	}
}

// Member names of a closed union whose every alternative is a singleton, nil otherwise.
func xarT12SymUnionNames(xs any) any {
	if alTruthy(xarProperListP(xs)) {
		return xarT12SymNamesLoop(xs, nil)
	} else {
		return nil
	}
}

// Join member names back into their Alien spelling (`'get | 'post`) for the targets that keep the
// closed member list in a provenance comment.
// local
func xarT12SymTickJoin(names any, acc any) any {
	if (names == nil) {
		return stringJoin(reverse(acc), " | ")
	} else {
		return xarT12SymTickJoin(alTail(names), alCons(alCat("'", alHead(names)), acc))
	}
}

// `/* 'get | 'post */` provenance comment appended by Rust, Go and C++20, sanitized against block-comment breakout.
func xarT12SymCmt(names any) string {
	return alCat(" /* ", xarCppSanitizeComment(xarT12SymTickJoin(names, nil), true), " */")
}

// Join member names as double-quoted string literals, the shape Python `Literal[...]` and the
// TypeScript/JavaScript literal unions both need.
// local
func xarT12SymQuotedJoin(names any, sep string, acc any) any {
	if (names == nil) {
		return stringJoin(reverse(acc), sep)
	} else {
		return xarT12SymQuotedJoin(alTail(names), sep, alCons(xarEscapeStr(alHead(names)), acc))
	}
}

// Render a closed singleton union for Python (`Literal[...]`), TypeScript and JavaScript (literal
// string unions, matching how both already spell `sym`) or Rust (`Symbol` plus the member comment).
func xarT12SymUnionStr(names any, lang string) string {
	if alEqual(lang, "py") {
		return alCat("Literal[", xarT12SymQuotedJoin(names, ", ", nil), "]")
	} else if alEqual(lang, "ts") {
		return xarT12SymQuotedJoin(names, " | ", nil)
	} else if alEqual(lang, "js") {
		if (alTail(names) == nil) {
			return xarT12SymQuotedJoin(names, " | ", nil)
		} else {
			return alCat("(", xarT12SymQuotedJoin(names, " | ", nil), ")")
		}
	} else {
		return alCat("Symbol", xarT12SymCmt(names))
	}
}

// Go and C++20 both model an Alien symbol as `AlSym`, so a closed singleton union keeps that type
// and carries its member list in a comment.
func xarT12SymUnionAlsym(names any) string {
	return alCat("AlSym", xarT12SymCmt(names))
}

// Erlang is the one target whose type language carries singleton symbols natively: a closed union of
// singletons is an atom union in its `-type` / `-spec`.
func xarT12SymUnionErl(names any, kw any, acc any) string {
	if (names == nil) {
		return stringJoin(reverse(acc), " | ")
	} else {
		return xarT12SymUnionErl(alTail(names), kw, alCons(xarErlAtomIdent(alHead(names), kw), acc))
	}
}

// Recognize a declared header length variable in a vector annotation's length slot: a bare symbol
// the enclosing generic header introduced, as opposed to today's integer literal length.
func xarT12LenVarP(x any, stbl any, tpset any) bool {
	return (symbolp(x) &&
		(!(x == nil)) &&
		(!(alEq(x, true))) &&
		alTruthy(func() any {
			nm := stringDowncase(alStr(x))
			return alOr(((!(tpset == nil)) && alHas(tpset, nm)), func() any { return xarAllTparamsHasP(nm, stbl) })
		}()))
}

// Symbolic or compound linear length of `(vec T L)` / `(pvec T L)`, or "" when none.
func xarT12VecTailLenSym(args any, stbl any, tpset any) string {
	if (pairp(args) && pairp(alTail(args)) && (alTail(alTail(args)) == nil)) {
		slot := alHead(alTail(args))
		if alTruthy(xarT12LenVarP(slot, stbl, tpset)) {
			return alStr(slot)
		} else if alTruthy(xarT21CompoundLenP(slot, stbl, tpset)) {
			return xarT21LenRawStr(slot)
		} else {
			return ""
		}
	} else {
		return ""
	}
}

// Symbolic or compound linear length of a packed `(f64-vec L)`-style annotation, or "" when none.
func xarT12PrimVecLenSym(args any, stbl any, tpset any) string {
	if (pairp(args) && (alTail(args) == nil)) {
		slot := alHead(args)
		if alTruthy(xarT12LenVarP(slot, stbl, tpset)) {
			return alStr(slot)
		} else if alTruthy(xarT21CompoundLenP(slot, stbl, tpset)) {
			return xarT21LenRawStr(slot)
		} else {
			return ""
		}
	} else {
		return ""
	}
}

// `/* len=N */` provenance comment for a symbolic length, sanitized against block-comment breakout.
func xarT12LenCmtS(s string) string {
	return alCat(" /* len=", xarCppSanitizeComment(s, true), " */")
}

// Comment spelling of a symbolic or compound vector length, pascal-casing variable identifiers while keeping compound forms intact.
func xarT12LenIdent(s string, kw any) string {
	return xarT21LenIdent(s, kw)
}

// Python, JavaScript, TypeScript and Rust spelling of a vector whose length is a header length
// variable: erasable everywhere, so only the provenance tag each target can carry survives.
func xarT12SymLenStr(base string, elem string, tsArr string, slen string, lang string, packed bool) string {
	unsized := func() any { if alTruthy(packed) { return base }; return alCat("Vec<", elem, ">") }()
	if alEqual(lang, "py") {
		return alCat("Annotated[", func() any { if alTruthy(packed) { return base }; return alCat("list[", elem, "]") }(), ", ", xarEscapeStr(slen), "]")
	} else if alEqual(lang, "js") {
		if alTruthy(packed) {
			return base
		} else {
			return alCat("Array<", elem, ">")
		}
	} else if alEqual(lang, "ts") {
		return alCat(func() any { if alTruthy(packed) { return base }; return tsArr }(), xarT12LenCmtS(slen))
	} else {
		return alCat(unsized, xarT12LenCmtS(slen))
	}
}

// Signature forms of a declaration (its parameter list and any `-> R`), the only places a length
// variable may be used, so a same-named body local can never be mistaken for one.
// local
func xarT12SigForms(form any) any {
	if (!(pairp(alTail(form)) && pairp(alTail(alTail(form))))) {
		return nil
	} else {
		params := alHead(alTail(alTail(form)))
		rest := alTail(alTail(alTail(form)))
		hasRet := (pairp(rest) && symbolp(alHead(rest)) && alEq(alHead(rest), alSym("->")) && pairp(alTail(rest)))
		if alTruthy(hasRet) {
			return []any{params, alHead(alTail(rest))}
		} else {
			return []any{params}
		}
	}
}

// Split a form into its length slot (nil when it is not a length-indexed vector) and the subforms
// still to walk, so `(f64-vec N)` and `(f64-vec (+ M N))` never file length variables as ordinary type uses.
// local
func xarT12SplitLenSlot(f any) any {
	_, hn := xarStripBang(stringDowncase(alStr(alHead(f))))
	args := alTail(f)
	if (alTruthy(xarPrimVecHeadP(hn)) &&
		pairp(args) &&
		(alTail(args) == nil) &&
		(symbolp(alHead(args)) || alTruthy(xarT21LenShapeP(alHead(args))))) {
		return alValues(alHead(args), nil)
	} else if ((alEqual(hn, "vec") || alEqual(hn, "pvec")) &&
		pairp(args) &&
		pairp(alTail(args)) &&
		(alTail(alTail(args)) == nil) &&
		(symbolp(alHead(alTail(args))) || alTruthy(xarT21LenShapeP(alHead(alTail(args)))))) {
		return alValues(alHead(alTail(args)), []any{alHead(args)})
	} else {
		return alValues(nil, f)
	}
}

// Collect the lowercased symbols a signature uses as a vector length and the ones it uses anywhere
// else, the two sets that separate a length variable from an ordinary type variable.
// local
func xarT12ScanLoop(stk any, lens any, others any) (any, any) {
	if (stk == nil) {
		return lens, others
	} else {
		f := alHead(stk)
		rem := alTail(stk)
		if (symbolp(f) && (!(f == nil)) && (!(alEq(f, true)))) {
			return xarT12ScanLoop(rem, lens, alPut(others, stringDowncase(alStr(f)), true))
		} else if (!(pairp(f) &&
			alTruthy(xarProperListP(f)) &&
			symbolp(alHead(f)) &&
			(!(alHead(f) == nil)) &&
			(!(alEq(alHead(f), true))))) {
			return xarT12ScanLoop(
				func() any { if pairp(f) { return xarPushListRev(f, rem) }; return rem }(),
				lens,
				others,
			)
		} else {
			lslot, subs := xarT12SplitLenSlot(f)
			return xarT12ScanLoop(
				xarPushListRev(subs, rem),
				func() any {
					if (lslot == nil) {
						return lens
					} else if symbolp(lslot) {
						return alPut(lens, stringDowncase(alStr(lslot)), true)
					} else {
						return xarT21CollectLenVars(lslot, lens)
					}
				}(),
				others,
			)
		}
	}
}

// Keep the header parameters that occur only in length slots, in declaration order.
// local
func xarT12PickLenTps(tps any, lens any, others any, acc any) any {
	if (tps == nil) {
		return reverse(acc)
	} else if (alHas(lens, alHead(tps)) && (!(alHas(others, alHead(tps))))) {
		return xarT12PickLenTps(alTail(tps), lens, others, alCons(alHead(tps), acc))
	} else {
		return xarT12PickLenTps(alTail(tps), lens, others, acc)
	}
}

// Drop a declaration's length variables from the generic parameter list a target renders.
func xarT12StripLenTps(tps any, lens any, acc any) any {
	if (tps == nil) {
		return reverse(acc)
	} else if alTruthy(xarStrInListP(alHead(tps), lens)) {
		return xarT12StripLenTps(alTail(tps), lens, acc)
	} else {
		return xarT12StripLenTps(alTail(tps), lens, alCons(alHead(tps), acc))
	}
}

// Length variables of a declaration: the value type parameters it uses only as a vector length, an
// erasable annotation Rust and Go could never infer at a call site if it stayed a generic parameter.
func xarT12LenTparams(form any, tps any) any {
	if (tps == nil) {
		return nil
	} else {
		lens, others := xarT12ScanLoop(xarT12SigForms(form), map[any]any{}, map[any]any{})
		return xarT12PickLenTps(tps, lens, others, nil)
	}
}

// Re-admit erased length variables to the scoped type-parameter set, so `(f64-vec N)` still resolves
// its length while no target declares `N` as a generic parameter.
// local
func xarT12TpsetLensLoop(lens any, m any) any {
	if (lens == nil) {
		return m
	} else {
		return xarT12TpsetLensLoop(
			alTail(lens),
			func() any { if alHas(m, alHead(lens)) { return m }; return alPut(m, alHead(lens), alHead(lens)) }(),
		)
	}
}

// Scoped type-parameter set extended with a declaration's erased length variables.
func xarT12TpsetWithLens(tpset any, lens any) any {
	if (lens == nil) {
		return tpset
	} else {
		return xarT12TpsetLensLoop(
			lens,
			func() any { if (tpset == nil) { return map[any]any{} }; return tpset }(),
		)
	}
}

// Atomic bases a refinement may constrain: the primitive types that take no type arguments.
func xarT12AtomicBaseP(nm string) bool {
	return (alEqual(nm, "i64") ||
		alEqual(nm, "int") ||
		alEqual(nm, "fixnum") ||
		alEqual(nm, "num") ||
		alEqual(nm, "number") ||
		alEqual(nm, "f64") ||
		alEqual(nm, "float") ||
		alEqual(nm, "bool") ||
		alEqual(nm, "boolean") ||
		alEqual(nm, "str") ||
		alEqual(nm, "string") ||
		alEqual(nm, "sym") ||
		alEqual(nm, "symbol") ||
		alEqual(nm, "slice") ||
		alEqual(nm, "any") ||
		alEqual(nm, "val"))
}

// A refinement base names a non-parameterized type: an atomic type, a 0-arity user type, or another
// refinement alias.
func xarT12RefineBaseOkP(nm string, stbl any, modCtx any) bool {
	return (alTruthy(xarT12AtomicBaseP(nm)) || alTruthy(xarHasZeroTypeInCtxP(nm, stbl, modCtx)))
}

// Every element of a list is a pair: the shape that tells a refinement's predicates apart from the
// length of `(vec T N)` and from a parameterized constructor's type arguments.
// local
func xarT12AllPairsP(xs any) bool {
	if (xs == nil) {
		return true
	} else if (pairp(xs) && pairp(alHead(xs))) {
		return xarT12AllPairsP(alTail(xs))
	} else {
		return nil
	}
}

// Recognize a refinement type expression `(Base b p1 p2 ...)`: at least three elements, a fresh
// symbol binder, and pair predicates over it read as an implicit conjunction.
func xarT12RefineP(ty any, stbl any, modCtx any) bool {
	return (pairp(ty) &&
		alTruthy(xarProperListP(ty)) &&
		(xarProperListLen(ty) >= 3) &&
		symbolp(alHead(ty)) &&
		(!(alHead(ty) == nil)) &&
		(!(alEq(alHead(ty), true))) &&
		symbolp(alHead(alTail(ty))) &&
		(!(alHead(alTail(ty)) == nil)) &&
		(!(alEq(alHead(alTail(ty)), true))) &&
		alTruthy(xarT12AllPairsP(alTail(alTail(ty)))) &&
		alTruthy(xarT12RefineBaseOkP(stringDowncase(alStr(alHead(ty))), stbl, modCtx)))
}

// Base type a refinement constrains, the type every target actually represents.
func xarT12RefineBase(ty any) any {
	return alHead(ty)
}

// Print one predicate back in Alien spelling, so each target's refinement note reads identically and
// needs no target expression renderer.
func xarT12SexpStr(x any) string {
	if (x == nil) {
		return "nil"
	} else if alEq(x, true) {
		return "t"
	} else if stringp(x) {
		return xarEscapeStr(x)
	} else if symbolp(x) {
		return alStr(x)
	} else if pairp(x) {
		return alCat("(", xarT12SexpItems(x, nil), ")")
	} else {
		return alStr(x)
	}
}

// Print the elements of a (possibly dotted) predicate list separated by single spaces.
func xarT12SexpItems(xs any, acc any) any {
	if (xs == nil) {
		return stringJoin(reverse(acc), " ")
	} else if pairp(xs) {
		return xarT12SexpItems(alTail(xs), alCons(xarT12SexpStr(alHead(xs)), acc))
	} else {
		return stringJoin(reverse(alCons(alCat(". ", xarT12SexpStr(xs)), acc)), " ")
	}
}

// Join a refinement's predicates with commas, the implicit conjunction spelled out.
// local
func xarT12PredsJoin(xs any, acc any) any {
	if (xs == nil) {
		return stringJoin(reverse(acc), ", ")
	} else {
		return xarT12PredsJoin(alTail(xs), alCons(xarT12SexpStr(alHead(xs)), acc))
	}
}

// Human-readable refinement note (`refine p: (>= p 1), (<= p 65535)`) every target carries in the
// form its syntax allows.
func xarT12RefineNote(ty any) string {
	return alCat("refine ", alStr(alHead(alTail(ty))), ": ", xarT12PredsJoin(alTail(alTail(ty)), nil))
}

// Attach a refinement note to its rendered base type: a Python `Annotated` tag, a block comment for
// TypeScript, Rust, Go and C++20, and the bare base for JavaScript (its types live inside JSDoc,
// which a nested block comment would close) and Erlang (which has no block comment at all).
func xarT12RefineDecorate(base string, note string, lang string) string {
	if alEqual(lang, "py") {
		return alCat("Annotated[", base, ", ", xarEscapeStr(note), "]")
	} else if (alEqual(lang, "js") || alEqual(lang, "erl")) {
		return base
	} else {
		return alCat(base, " /* ", xarCppSanitizeComment(note, true), " */")
	}
}

// Render a closed union for Python, JavaScript, TypeScript or Rust: an all-singleton union becomes
// the target's own literal union, anything else keeps the existing member-by-member spelling.
func xarT12OrStr(args any, lang string, kw any, env any, stbl any) string {
	mems := xarFlattenOrArgs(args)
	sn := xarT12SymUnionNames(mems)
	if (!(sn == nil)) {
		return xarT12SymUnionStr(sn, lang)
	} else {
		ts := xarDedupStrs(xarRenderTypeListIn(mems, lang, kw, env, stbl, nil))
		if (ts == nil) {
			return xarRenderTypeIn(alSym("any"), lang, kw, env, stbl)
		} else if (alTail(ts) == nil) {
			return alHead(ts)
		} else if alEqual(lang, "py") {
			return stringJoin(ts, " | ")
		} else if alEqual(lang, "js") {
			return alCat("(", stringJoin(ts, " | "), ")")
		} else if alEqual(lang, "ts") {
			return stringJoin(ts, " | ")
		} else {
			return alCat("AlienVal<(", stringJoin(ts, ", "), ")>")
		}
	}
}

// Value a non-exhaustive `case` chain falls back to: Rust's `None` cannot stand in for the arms' own
// type, so a Rust chain ends in a diverging `unreachable!()` the way the Go view already panics.
func xarT12CaseFallback(lang string) string {
	if alEqual(lang, "rust") {
		return "unreachable!(\"non-exhaustive case\")"
	} else {
		return xarLitNil(lang)
	}
}

// Record which typing names a Python view must import for one annotation: `Literal` for a singleton
// symbol union, `Annotated` for a refinement.
// local
func xarT12TyFlags(ty any, stbl any, modCtx any, hasSym any, hasRef any) any {
	if alTruthy(xarT12SymLitP(ty)) {
		return alValues(true, hasRef)
	} else if alTruthy(xarT12RefineP(ty, stbl, modCtx)) {
		return alValues(hasSym, true)
	} else if (pairp(ty) && alTruthy(xarProperListP(ty))) {
		return xarT12TyFlagsList(alTail(ty), stbl, modCtx, hasSym, hasRef)
	} else {
		return alValues(hasSym, hasRef)
	}
}

// Fold the typing-import scan across a type expression's arguments.
func xarT12TyFlagsList(tys any, stbl any, modCtx any, hasSym any, hasRef any) (any, any) {
	if (!pairp(tys)) {
		return hasSym, hasRef
	} else {
		s1, r1 := xarT12TyFlags(alHead(tys), stbl, modCtx, hasSym, hasRef)
		return xarT12TyFlagsList(alTail(tys), stbl, modCtx, s1, r1)
	}
}

// Annotated type positions of one declaration (parameter and field types, `-> R`, alias targets),
// the only places Wave-T12 types may appear, so a quoted value never triggers a typing import.
// local
func xarT12DeclTys(f any, acc any) any {
	hn := stringDowncase(alStr(alHead(f)))
	if (alEqual(hn, "def") ||
		alEqual(hn, "def-") ||
		alEqual(hn, "defun") ||
		alEqual(hn, "defun-local")) {
		return xarT12ItemTys(xarT12SigForms(f), acc)
	} else if (alEqual(hn, "struct") || alEqual(hn, "defstruct")) {
		if pairp(alTail(alTail(f))) {
			return xarT12ItemTys(alTail(alTail(f)), acc)
		} else {
			return acc
		}
	} else if alEqual(hn, "data") {
		return xarT12VariantTys(alTail(alTail(f)), acc)
	} else if (alEqual(hn, "lambda") || alEqual(hn, "bind")) {
		if pairp(alTail(f)) {
			return xarT12ItemTys([]any{alHead(alTail(f))}, acc)
		} else {
			return acc
		}
	} else if alEqual(hn, "type") {
		if (pairp(alTail(f)) && pairp(alTail(alTail(f)))) {
			return alCons(alHead(alTail(alTail(f))), acc)
		} else {
			return acc
		}
	} else {
		return acc
	}
}

// Harvest the annotated type of each `(name Type)` item, descending one level into parameter and
// field lists while leaving a bare `(x)` or untyped binder alone.
func xarT12ItemTys(items any, acc any) any {
	if (!pairp(items)) {
		return acc
	} else if (pairp(alHead(items)) && alTruthy(xarProperListP(alHead(items)))) {
		return xarT12ItemTys(alTail(items), xarT12ItemTys(alHead(items), acc))
	} else if (pairp(alHead(items)) && symbolp(alHead(alHead(items)))) {
		return xarT12ItemTys(alTail(items), acc)
	} else {
		return xarT12ItemTys(alTail(items), alCons(alHead(items), acc))
	}
}

// Harvest every `data` variant's field types.
func xarT12VariantTys(vars any, acc any) any {
	if (!pairp(vars)) {
		return acc
	} else {
		return xarT12VariantTys(
			alTail(vars),
			func() any { if (pairp(alHead(vars)) && pairp(alTail(alHead(vars)))) { return xarT12ItemTys(alTail(alHead(vars)), acc) }; return acc }(),
		)
	}
}

// Walk every form for Wave-T12 annotations, so the Python view imports `Literal` and `Annotated`
// exactly when a singleton union or a refinement needs the name.
// local
func xarT12FlagsLoop(stk any, stbl any, hasSym any, hasRef any) (any, any) {
	if (!pairp(stk)) {
		return hasSym, hasRef
	} else {
		f := alHead(stk)
		rem := alTail(stk)
		if (!pairp(f)) {
			return xarT12FlagsLoop(rem, stbl, hasSym, hasRef)
		} else {
			tys := func() any { if (symbolp(alHead(f)) && (!(alHead(f) == nil)) && (!(alEq(alHead(f), true)))) { return xarT12DeclTys(f, nil) }; return nil }()
			s1, r1 := xarT12TyFlagsList(tys, stbl, map[any]any{}, hasSym, hasRef)
			return xarT12FlagsLoop(xarPushListRev(f, rem), stbl, s1, r1)
		}
	}
}

// Flag a program that annotates a singleton symbol union or a refinement anywhere, the two
// Wave-T12 shapes whose Python spelling needs a `typing` import.
func xarT12PrescanFlags(forms any, stbl any) any {
	hasSym, hasRef := xarT12FlagsLoop([]any{forms}, stbl, nil, nil)
	s1 := func() any { if alTruthy(hasSym) { return alPut(stbl, "__has_sym_lit", true) }; return stbl }()
	if alTruthy(hasRef) {
		return alPut(s1, "__has_refine", true)
	} else {
		return s1
	}
}

// True when any field in `fields` has a different lowercase key than `klow` that sanitizes to the same `kstem`.
func xarT15KstemCollP(fields any, klow string, kstem string, kw any) bool {
	if (!pairp(fields)) {
		return nil
	} else if alTruthy(func() any {
		k2 := alStr(alHead(alHead(fields)))
		return ((!(alEqual(stringDowncase(k2), klow))) &&
			alEqual(xarPascalIdent(alSub(k2, 1, alLen(k2)), kw), kstem))
	}()) {
		return true
	} else {
		return xarT15KstemCollP(alTail(fields), klow, kstem, kw)
	}
}

// Bind `match` pattern variables into `st`, using ADT variant field types when known and shadowing outer bindings.
func xarT15MatchPatSt(pat any, st any) any {
	if (symbolp(pat) && (!(pat == nil)) && (!(alEq(pat, true)))) {
		low := stringDowncase(alStr(pat))
		if (alEqual(low, "_") || alEqual(low, "else")) {
			return st
		} else {
			return xarT15Var(st, pat, nil)
		}
	} else if (pairp(pat) && symbolp(alHead(pat)) && (!(alHead(pat) == nil))) {
		sig := xarT15Find(alGet(st, "registry"), "sig/", alHead(pat), alGet(st, "scope"), alGet(st, "imports"))
		return xarT15MatchPatFields(
			alTail(pat),
			func() any { if alTruthy(sig) { return alHead(alTail(sig)) }; return nil }(),
			st,
		)
	} else {
		return st
	}
}

// Bind constructor pattern field variables to their variant field types (or nil when untyped/nested).
// local
func xarT15MatchPatFields(ps any, ftys any, st any) any {
	if (!pairp(ps)) {
		return st
	} else {
		p := alHead(ps)
		ft := func() any { if pairp(ftys) { return alHead(ftys) }; return nil }()
		return xarT15MatchPatFields(
			alTail(ps),
			func() any { if pairp(ftys) { return alTail(ftys) }; return nil }(),
			func() any {
				if (symbolp(p) &&
					(!(p == nil)) &&
					(!(alEq(p, true))) &&
					(!(alEqual(stringDowncase(alStr(p)), "_")))) {
					return xarT15Var(st, p, ft)
				} else {
					return xarT15MatchPatSt(p, st)
				}
			}(),
		)
	}
}

