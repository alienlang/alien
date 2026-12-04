// [Alien pure view (go) | 883 fns, 0 structs | 141 effectful]
// effects: sys-exec=4, xa-jit-call=1, spawn=3, pmap=1, io=9
package alien

// Alien semantics helpers used below
type AlSym string

type AlPid any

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
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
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
func alVecFromList(xs any) []any {
	if s, ok := xs.([]any); ok {
		out := make([]any, len(s))
		copy(out, s)
		return out
	}
	var out []any
	for p, ok := xs.(AlPair); ok; p, ok = xs.(AlPair) {
		out = append(out, p.Head)
		xs = p.Tail
	}
	return out
}
func alVecGetOr(v any, i any, d any) any {
	xs, ok := v.([]any)
	if !ok {
		panic("vec-get-or: expected vec")
	}
	var idx int64
	switch iv := i.(type) {
	case int64:
		idx = iv
	case int:
		idx = int64(iv)
	default:
		panic("vec-get-or: expected integer index")
	}
	if idx < 0 {
		idx += int64(len(xs))
	}
	if idx < 0 || idx >= int64(len(xs)) {
		return d
	}
	return xs[idx]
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
func alInt(x any) int64 {
	switch v := x.(type) {
	case int64:
		return v
	case float64:
		return int64(v)
	default:
		return 0
	}
}
func alStr(x any) string { if s, ok := x.(string); ok { return s }; return "" }
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alListHeadOr(xs any, d any) any {
	if xs == nil {
		return d
	}
	switch v := xs.(type) {
	case AlPair:
		return v.Head
	case []any:
		if len(v) == 0 {
			return d
		}
		return v[0]
	default:
		panic("list-head-or: expected list")
	}
}
func alTail(x any) any { return x.(AlPair).Tail }
func alList(xs ...any) []any { return xs }
func alGet(m map[any]any, k any) any { return m[k] }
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
func alDel(m map[any]any, k any) map[any]any {
	out := make(map[any]any, len(m))
	for mk, mv := range m { if mk != k { out[mk] = mv } }
	return out
}
func alApply(fn any, args any) any { _ = args; return fn }
func alBigInt(s string) any { return s } // arbitrary-precision Alien integer
func alCatchReturn(fn func() any) (res any) {
	defer func() {
		if r := recover(); r != nil {
			res = r
		}
	}()
	return fn()
}
func alReturnVal(v any) any { panic(v) }
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }
func alValues(xs ...any) []any { return xs }

// List of strings (escaped chunks, formatted lines, exports, CLI argv, suite names).
type XaeStrList = []string

// List of symbols (builtin names, parameter lists, symbol key lists).
type XaeSymList = []AlSym

// Set of string keys (type params, alias DFS sets, module export/def sets, lexical shadow sets).
type XaeStrSet = map[string]bool

// String-to-string lookup table (module privacy maps).
type XaeStrMap = map[string]string

// String-to-integer lookup table (module type-arity maps, macro gensym ownership maps).
type XaeStrIntMap = map[string]int64

// Symbol-keyed table holding arbitrary evaluator values (global bindings, struct/type registry).
type XaeSymMap = map[AlSym]any

// Pair of strings (module prefix and local name).
type XaeStrPair = struct{ Head string; Tail string }

// Lexical environment association list mapping bound symbols to runtime values.
type XaeLenv = []struct{ Head AlSym; Tail any }

// Token stream or iterative formatter work stack of tagged items (tag-code . payload).
type XaeTaggedList = []struct{ Head int64; Tail any }

// Interpreted callable (closure, builtin, or future) represented as a 0-arg descriptor thunk.
type XaeCallable = func() []any

// Result pair from high-level try helpers: (ok-bool . value-or-error-msg).
type XaeTryRes = struct{ Head bool; Tail any }

// Polymorphic predicate function type used by higher-order list helpers.
type XaePred[A any] = func(A) bool

// Unforgeable marker tagging normal return values inside catch-return envelopes.
func xaeOkSentinel() any {
	return nil
}

// Unforgeable marker tagging (return-val ...) unwind envelopes inside catch-return.
func xaeRetSentinel() any {
	return nil
}

// Unforgeable marker tagging raised runtime errors across catch-return boundaries.
func xaeErrSentinel() any {
	return nil
}

// Unforgeable cons-head marker distinguishing packed multi-values from ordinary lists.
func xaeMvSentinel() any {
	return nil
}

// Unforgeable vector-slot-0 marker identifying interpreted future thunks.
func xaeFutureSentinel() any {
	return nil
}

// Unforgeable vector-slot-0 marker distinguishing genuine unboxed raw-struct instances from plain boxed vectors.
func xaeRawStructTag() any {
	return nil
}

// Wraps an inner struct vector (#(__struct_name f1 ... fn)) as a genuine unboxed raw-i64 or raw-f64 struct instance.
func xaeMakeRawStruct(rkind AlSym, inner []any) []any {
	return []any{xaeRawStructTag, rkind, inner}
}

// Recognizes genuine unboxed raw-struct instances without matching user-forged boxed vectors.
func xaeRawStructP(v any) bool {
	return (vecp(v) && (alLen(v) == 3) && alEq(alAt(v, 0), xaeRawStructTag))
}

// Returns the raw-struct kind ('raw-i64 or 'raw-f64) stored on a genuine raw-struct wrapper.
func xaeRawStructRkind(v []any) AlSym {
	return alAt(v, 1)
}

// Returns the inner #(__struct_name f1 ... fn) payload vector of a genuine raw-struct wrapper.
func xaeRawStructInner(v []any) []any {
	return alAt(v, 2)
}

// Returns the underlying payload vector for either a genuine raw-struct wrapper or a plain boxed vec.
func xaeVecUnwrap(v []any) []any {
	if alTruthy(xaeRawStructP(v)) {
		return alAt(v, 2)
	} else {
		return v
	}
}

// Unwinds evaluation to the enclosing evaluator boundary with an error envelope.
func xaeRaise(msg string) any {
	alReturnVal(alCons(xaeErrSentinel, msg))
}

// Errors the compiled runtime reports WITHOUT a trailing newline (user (error ...) and parse-lisp errors): xa-try must return
// exactly the same string as compiled code, so these are carried as #(nonl msg) and unwrapped at the boundaries.
func xaeRaiseNonl(msg string) any {
	alReturnVal(alCons(xaeErrSentinel, []any{alSym("nonl"), msg}))
}

// Unwraps the raw error string from either a plain message or a #(nonl msg) wrapper.
func xaeErrText(m any) any {
	if vecp(m) {
		return alAt(m, 1)
	} else {
		return m
	}
}

// Recognizes packed multi-value envelopes produced by (values ...) with 2+ results.
func xaeMvp(v any) bool {
	return (pairp(v) && alEq(alHead(v), xaeMvSentinel))
}

// Truncates a multi-value envelope to its primary (first) value for single-value contexts.
func xaeSingle(v any) any {
	if (pairp(v) && alEq(alHead(v), xaeMvSentinel)) {
		return alListHeadOr(alTail(v), nil)
	} else {
		return v
	}
}

// Checks whether an integer fits in Alien's signed 61-bit tagged fixnum range.
func xaeFix61p(n any) any {
	return ((n >= -1152921504606846976) && (n <= 1152921504606846975))
}

// Wraps an arbitrary-precision integer modulo 2^61 into signed 61-bit fixnum range.
func xaeToFix61(n any) any {
	if alTruthy(xaeFix61p(n)) {
		return n
	} else {
		m := alMod(n, 2305843009213693952)
		if (m >= 1152921504606846976) {
			return (m - 2305843009213693952)
		} else {
			return m
		}
	}
}

// Interpreted closures and builtins are represented as native 0-arg pure closures
// returning a descriptor vector, so native functionp/vecp/pairp/mapp/pidp/eq/equal
// all behave with 100% exact parity without tag collisions or escaping effects.
// Precomputes closure dispatch bitmask: bit0=has-contracts, bit1=has-ptypes, bit2=has-ret-type.
func xaeCloFlags(reqs any, ens any, decs any, ptypes any, rt any) int64 {
	f0 := func() any { if ((!(reqs == nil)) || (!(ens == nil)) || (!(decs == nil))) { return 1 }; return 0 }()
	f1 := func() any { if (!(ptypes == nil)) { return (f0 | 2) }; return f0 }()
	hasRt := ((!(rt == nil)) &&
		(alEqual(rt, "any") || alEqual(rt, "bool") || (!alTruthy(xaePtTrivialP(rt)))))
	if alTruthy(hasRt) {
		return (f1 | 4)
	} else {
		return f1
	}
}

// Builds an interpreted closure carrying contracts plus parameter/return runtime type guards in a uniform 12-slot vector.
func xaeMakeCloT(params any, body any, lenv XaeLenv, genv []any, name any, reqs any, ens any, decs any, ptypes any, rt any) XaeCallable {
	desc := []any{
		alSym("xae-clo"),
		params,
		body,
		lenv,
		genv,
		name,
		reqs,
		ens,
		decs,
		ptypes,
		rt,
		xaeCloFlags(reqs, ens, decs, ptypes, rt),
	}
	return func() any {
		return desc
	}
}

// Builds an interpreted closure with requires, ensures, and decreases contracts (no runtime type guards).
func xaeMakeCloCd(params any, body any, lenv XaeLenv, genv []any, name any, reqs any, ens any, decs any) XaeCallable {
	return xaeMakeCloT(params, body, lenv, genv, name, reqs, ens, decs, nil, nil)
}

// Builds an interpreted closure with requires/ensures contracts and no decreases or type guards.
func xaeMakeCloC(params any, body any, lenv XaeLenv, genv []any, name any, reqs any, ens any) XaeCallable {
	return xaeMakeCloCd(params, body, lenv, genv, name, reqs, ens, nil)
}

// Builds a plain interpreted closure with no contracts or runtime type annotations.
func xaeMakeClo(params any, body any, lenv XaeLenv, genv []any, name any) XaeCallable {
	return xaeMakeCloC(params, body, lenv, genv, name, nil, nil)
}

// Wraps a builtin name in a zero-arg descriptor closure for uniform functionp/eq parity.
func xaeMakeBuiltin(bname AlSym) XaeCallable {
	desc := []any{alSym("xae-builtin"), bname}
	return func() any {
		return desc
	}
}

// Wraps an unboxed raw-struct constructor descriptor so user code cannot forge raw struct instances via vec.
func xaeMakeRawCtor(params any, tag AlSym, rkind AlSym, ptypes any, genv []any, name any) XaeCallable {
	desc := []any{alSym("xae-raw-ctor"), params, tag, rkind, ptypes, genv, name}
	return func() any {
		return desc
	}
}

// Wraps a thunk closure and memoization id in a future descriptor closure.
func xaeMakeFutureId(fid int64, val any) XaeCallable {
	desc := []any{xaeFutureSentinel, val, fid}
	return func() any {
		return desc
	}
}

// Wraps a restored or uncached thunk in a future descriptor closure with id -1.
func xaeMakeFuture(val any) XaeCallable {
	return xaeMakeFutureId(-1, val)
}

// Recognizes interpreted future objects without misclassifying ordinary closures.
func xaeFuturep(v any) bool {
	return alAnd(
		functionp(v),
		func() any {
			return func() any {
				desc := v()
				return (vecp(desc) && (alLen(desc) >= 2) && alEq(alAt(desc, 0), xaeFutureSentinel))
			}()
		},
	)
}

// genv = (vec bindings node peers crashed is-child structs stash env-id depth ctr chk fcache barrier try-depth nest-try)
// Reads the global symbol-to-value binding map from evaluator state.
func xaeGenvBindings(genv []any) XaeSymMap {
	return alAt(genv, 0)
}

// Reads the local distributed-actor node descriptor from evaluator state.
func xaeGenvNode(genv []any) any {
	return alAt(genv, 1)
}

// Reads the map of connected remote actor peer nodes from evaluator state.
func xaeGenvPeers(genv []any) map[any]any {
	return alAt(genv, 2)
}

// Reads the set of child actor pids that reported internal crash tags.
func xaeGenvCrashed(genv []any) map[any]any {
	return alAt(genv, 3)
}

// Returns whether this evaluator instance runs inside a spawned child actor thread.
func xaeGenvIsChild(genv []any) bool {
	return alAt(genv, 4)
}

// Reads the struct/ADT descriptor and type-declaration registry from evaluator state.
func xaeGenvStructs(genv []any) XaeSymMap {
	return alAt(genv, 5)
}

// Reads the selective-receive mailbox stash of unmatched actor messages.
func xaeGenvStash(genv []any) []any {
	return alAt(genv, 6)
}

// Reads the unique environment identity used to detect cross-environment closure calls.
func xaeGenvId(genv []any) any {
	return alAt(genv, 7)
}

// Returns t iff genv is a sandboxed pure macro-expansion environment where effectful builtins are forbidden.
func xaeGenvPureP(genv []any) bool {
	gid := xaeGenvId(genv)
	return (pairp(gid) && alEq(alHead(gid), alSym("pure-env")))
}

// Reads the current non-tail evaluation nesting depth for recursion-limit enforcement.
func xaeGenvDepth(genv []any) int64 {
	return alAt(genv, 8)
}

// Reads whether --check-contracts runtime contract checking is enabled.
func xaeGenvCtr(genv []any) bool {
	return alAt(genv, 9)
}

// Reads the (depth . pending-return-types) frame used for O(1)-stack typed tail calls.
func xaeGenvChk(genv []any) any {
	return alAt(genv, 10)
}

// Reads the (next-id . results-map) future memoization cache from evaluator state.
func xaeGenvFcache(genv []any) any {
	return alAt(genv, 11)
}

// 12: task barrier flag (t while evaluating a pmap/pmap-vec/pfold/force/par-let task body outside any catch-return of that body)
func xaeGenvBarrier(genv []any) bool {
	return alAt(genv, 12)
}

// Reads the current xa-try nesting depth from evaluator state (0 outside xa-try).
func xaeGenvTryDepth(genv []any) int64 {
	return alAt(genv, 13)
}

// Reads the cached native xa-try nestability probe result (0 unchecked, 1 nestable, -1 not nestable).
func xaeGenvNestTry(genv []any) int64 {
	return alAt(genv, 14)
}

// Reads the active with-arena nesting depth (capped at 64 for compiled-runtime parity).
func xaeGenvArenaDepth(genv []any) int64 {
	return alAt(genv, 15)
}

// Returns non-zero once any hot pure builtin has been globally redefined, disabling direct fast paths.
func xaeGenvHotRedef(genv []any) int64 {
	return alAt(genv, 16)
}

// Returns updated evaluator state with a replaced global binding map.
func xaeGenvWithBindings(genv []any, nb XaeSymMap) []any {
	return alPut(genv, 0, nb)
}

// Returns updated evaluator state with a replaced local distributed node descriptor.
func xaeGenvWithNode(genv []any, nn any) []any {
	return alPut(genv, 1, nn)
}

// Returns updated evaluator state with a replaced remote actor peer table.
func xaeGenvWithPeers(genv []any, np map[any]any) []any {
	return alPut(genv, 2, np)
}

// Returns updated evaluator state with a replaced crashed-child pid set.
func xaeGenvWithCrashed(genv []any, nc map[any]any) []any {
	return alPut(genv, 3, nc)
}

// Returns updated evaluator state with a replaced struct/ADT metadata registry.
func xaeGenvWithStructs(genv []any, ns XaeSymMap) []any {
	return alPut(genv, 5, ns)
}

// Returns updated evaluator state with a replaced selective-receive message stash.
func xaeGenvWithStash(genv []any, nst []any) []any {
	return alPut(genv, 6, nst)
}

// Returns updated evaluator state with a replaced non-tail recursion depth counter.
func xaeGenvWithDepth(genv []any, nd int64) []any {
	return alPut(genv, 8, nd)
}

// Returns updated evaluator state with contract-checking mode toggled.
func xaeGenvWithCtr(genv []any, nc bool) []any {
	return alPut(genv, 9, nc)
}

// Returns updated evaluator state with a replaced pending typed-return check frame.
func xaeGenvWithChk(genv []any, nck any) []any {
	return alPut(genv, 10, nck)
}

// Returns updated evaluator state with a replaced future memoization cache.
func xaeGenvWithFcache(genv []any, nfc any) []any {
	return alPut(genv, 11, nfc)
}

// Returns updated evaluator state with the parallel-task catch-return barrier flag updated.
func xaeGenvWithBarrier(genv []any, nb bool) []any {
	return alPut(genv, 12, nb)
}

// Returns updated evaluator state with a replaced xa-try nesting depth.
func xaeGenvWithTryDepth(genv []any, td int64) []any {
	return alPut(genv, 13, td)
}

// Returns updated evaluator state with a replaced native xa-try nestability cache flag.
func xaeGenvWithNestTry(genv []any, nt int64) []any {
	return alPut(genv, 14, nt)
}

// Returns updated evaluator state with the active with-arena nesting depth updated.
func xaeGenvWithArenaDepth(genv []any, nad int64) []any {
	return alPut(genv, 15, nad)
}

// Searches lexical bindings by symbol identity. Two entries per turn reduce loop overhead on misses.
func xaeLenvFind[K any, V any](sym K, lenv []struct{ Head K; Tail V }) any {
	if (lenv == nil) {
		return nil
	} else {
		ent := alHead(lenv)
		rest := alTail(lenv)
		if alEq(alHead(ent), sym) {
			return ent
		} else if (rest == nil) {
			return nil
		} else {
			next := alHead(rest)
			if alEq(alHead(next), sym) {
				return next
			} else {
				return xaeLenvFind(sym, alTail(rest))
			}
		}
	}
}

// Private missing-binding marker keeps bound nil distinct from an absent global.
func xaeUnboundSentinel() any {
	return nil
}

// Resolves lexical and global bindings before falling back to the unbound t/nil constants.
func xaeEnvLookup(sym AlSym, lenv XaeLenv, genv []any) any {
	ent := xaeLenvFind(sym, lenv)
	if alTruthy(ent) {
		return alTail(ent)
	} else {
		v := alMapGetOr(xaeGenvBindings(genv), sym, xaeUnboundSentinel)
		if (!(alEq(v, xaeUnboundSentinel))) {
			return v
		} else if alEq(sym, true) {
			return true
		} else if alEq(sym, alSym("nil")) {
			return nil
		} else {
			return xaeRaise(alCat("Unbound symbol: ", alStr(sym)))
		}
	}
}

// Returns t iff sym is one of the hot pure builtins eligible for unshadowed direct dispatch in xae-eval-special-d.
func xaeHotBiP(sym AlSym) bool {
	__xar_case_k := sym
	switch __xar_case_k {
	case alSym("="), alSym("-"), alSym("+"), alSym("*"), alSym("<"), alSym(">"), alSym("<="), alSym(">="), alSym("cons"), alSym("car"), alSym("cdr"), alSym("list"), alSym("apply"), alSym("funcall"), alSym("null"), alSym("not"), alSym("eq"), alSym("fx+"), alSym("fx-"), alSym("fx="), alSym("fx<"), alSym("fx>"), alSym("fx<="), alSym("fx>="), alSym("f64+"), alSym("f64-"):
		return true
	default:
		return nil
	}
}

// Inserts or overwrites a top-level symbol binding in the threaded global environment, invalidating hot-builtin fast paths if needed.
func xaeEnvDefineGlobal(sym AlSym, val any, genv []any) []any {
	g1 := xaeGenvWithBindings(genv, alPut(xaeGenvBindings(genv), sym, val))
	if ((xaeGenvHotRedef(g1) == 0) && alTruthy(xaeHotBiP(sym))) {
		return alPut(g1, 16, 1)
	} else {
		return g1
	}
}

// Tests whether every element of a proper list satisfies a predicate (tail-recursive).
func xaeListAllP[A any](pred XaePred[A], xs []A) bool {
	if (xs == nil) {
		return true
	} else if alTruthy(pred(alHead(xs))) {
		return xaeListAllP(pred, alTail(xs))
	} else {
		return nil
	}
}

// Tests whether any element of a proper list satisfies a predicate (tail-recursive).
func xaeListAnyP[A any](pred XaePred[A], xs []A) bool {
	if (xs == nil) {
		return nil
	} else if alTruthy(pred(alHead(xs))) {
		return true
	} else {
		return xaeListAnyP(pred, alTail(xs))
	}
}

// Maps a function over a proper list using an accumulator (tail-recursive).
func xaeListMapAcc[A any, B any](f func(A) B, xs []A, acc []B) []B {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaeListMapAcc(f, alTail(xs), alCons(f(alHead(xs)), acc))
	}
}

// Counts elements of a proper list tail-recursively, returning -1 on improper/dotted tails.
func xaeProperListLenLoop(xs any, acc int64) int64 {
	if (xs == nil) {
		return acc
	} else if pairp(xs) {
		return xaeProperListLenLoop(alTail(xs), alWrap((acc + 1)))
	} else {
		return -1
	}
}

// Verifies a value is a proper list and returns its length, raising a formatted error otherwise.
func xaeCheckProperList(xs any, who string) int64 {
	n := xaeProperListLenLoop(xs, 0)
	if (n < 0) {
		return xaeRaise(alCat(who, ": expected proper list, got ", xaeFormatSexp(xs)))
	} else {
		return n
	}
}

// Maps a runtime value to the compiler-parity type name used in error diagnostics.
func xaeTypeName(v any) string {
	if (v == nil) {
		return "nil"
	} else if numberp(v) {
		return "integer"
	} else if pairp(v) {
		return "pair"
	} else if stringp(v) {
		return "string"
	} else if symbolp(v) {
		return "symbol"
	} else if alTruthy(xaeFuturep(v)) {
		return "object"
	} else if alTruthy(functionp(v)) {
		return "function"
	} else if f64p(v) {
		return "f64"
	} else if alTruthy(xaeRawStructP(v)) {
		return "struct"
	} else if vecp(v) {
		return "vec"
	} else if mapp(v) {
		return "map"
	} else if alTruthy(slicep(v)) {
		return "slice"
	} else if alTruthy(pidp(v)) {
		return "pid"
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
	} else {
		return "object"
	}
}

// Normalizes anonymous lambda/future/empty names to "function" for arity mismatch messages.
func xaeArityDisplayName(fnName any) string {
	if ((fnName == nil) ||
		alEqual(fnName, "") ||
		alEqual(fnName, "<lambda>") ||
		alEqual(fnName, "<future>")) {
		return "function"
	} else {
		return fnName
	}
}

// Raises an exact-arity mismatch error matching the compiled runtime's diagnostic format.
func xaeRaiseArity(fnName any, expected int64, got int64) any {
	return xaeRaise(alCat("Arity mismatch: ", xaeArityDisplayName(fnName), " expects ", alStr(expected), func() any { if (expected == 1) { return " argument, got " }; return " arguments, got " }(), alStr(got)))
}

// Raises a minimum-arity mismatch error for variadic callables like funcall and apply.
func xaeRaiseArityMin(fnName any, minN int64, got int64) any {
	return xaeRaise(alCat("Arity mismatch: ", xaeArityDisplayName(fnName), " expects at least ", alStr(minN), func() any { if (minN == 1) { return " argument, got " }; return " arguments, got " }(), alStr(got)))
}

// Tests whether a list has strictly more than a threshold number of pairs without scanning the full tail.
func xaeLenGtP(xs any, lim int64) bool {
	if (lim <= 0) {
		return pairp(xs)
	} else if pairp(xs) {
		return xaeLenGtP(alTail(xs), alWrap((lim - 1)))
	} else {
		return nil
	}
}

// Enforces zero-argument arity for nullary builtins.
func xaeArity0(args any, name any) any {
	if (args == nil) {
		return nil
	} else {
		return xaeRaiseArity("function", 0, xaeProperListLenLoop(args, 0))
	}
}

// Enforces unary arity and extracts the single argument for 1-arg builtins.
func xaeArity1(args any, name any) any {
	if (pairp(args) && (alTail(args) == nil)) {
		return alHead(args)
	} else {
		return xaeRaiseArity("function", 1, xaeProperListLenLoop(args, 0))
	}
}

// Enforces binary arity for 2-arg builtins.
func xaeArity2(args any, name any) any {
	if (pairp(args) && pairp(alTail(args)) && (alTail(alTail(args)) == nil)) {
		return args
	} else {
		return xaeRaiseArity("function", 2, xaeProperListLenLoop(args, 0))
	}
}

// Enforces ternary arity for 3-arg builtins.
func xaeArity3(args any, name any) any {
	if (pairp(args) &&
		pairp(alTail(args)) &&
		pairp(alTail(alTail(args))) &&
		(alTail(alTail(alTail(args))) == nil)) {
		return args
	} else {
		return xaeRaiseArity("function", 3, xaeProperListLenLoop(args, 0))
	}
}

// Enforces 4-argument arity for 4-arg builtins.
func xaeArity4(args any, name any) any {
	if (pairp(args) &&
		pairp(alTail(args)) &&
		pairp(alTail(alTail(args))) &&
		pairp(alTail(alTail(alTail(args)))) &&
		(alTail(alTail(alTail(alTail(args)))) == nil)) {
		return args
	} else {
		return xaeRaiseArity("function", 4, xaeProperListLenLoop(args, 0))
	}
}

// Validates that a builtin argument is an integer (fixnum or BigInt).
func xaeExpectInt(v any, name any) any {
	if numberp(v) {
		return v
	} else {
		return xaeRaise("Expected integer")
	}
}

// Validates that an index argument is a 61-bit fixnum, rejecting BigInt indices for AOT parity.
func xaeExpectIdx(v any, name any) any {
	if (numberp(v) && alTruthy(xaeFix61p(v))) {
		return v
	} else {
		return xaeRaise("Expected integer")
	}
}

// Validates that a value is an integer within signed 64-bit raw i64 range, raising overflow or type error.
func xaeExpectI64(v any, name any) any {
	if alTruthy(xaeFix64p(v)) {
		return v
	} else if numberp(v) {
		return xaeRaise("i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)")
	} else {
		return xaeRaise(alCat("Type error: expected i64, got ", xaeTypeName(v)))
	}
}

// Validates that a builtin argument is a string.
func xaeExpectStr(v any, name any) any {
	if stringp(v) {
		return v
	} else {
		return xaeRaise("Expected string")
	}
}

// Validates that an argument is a vector, matching compiled runtime error messages per caller builtin.
func xaeExpectVec(v any, name any) any {
	if vecp(v) {
		return v
	} else if (alEqual(name, "vec-ref") || alEqual(name, "vec-set")) {
		return xaeRaise(alCat(name, " expects vec, got ", xaeTypeName(v)))
	} else if alEqual(name, "vec-len") {
		return xaeRaise("Index out of bounds")
	} else if alEqual(name, "pmap-vec") {
		return xaeRaise("Runtime type error")
	} else {
		return xaeRaise("Expected vector")
	}
}

// Validates that a builtin argument is a map.
func xaeExpectMap(v any, name any) any {
	if mapp(v) {
		return v
	} else {
		return xaeRaise("Expected map")
	}
}

// Validates that a builtin argument is an actor pid.
func xaeExpectPid(v any, name any) any {
	if alTruthy(pidp(v)) {
		return v
	} else {
		return xaeRaise("Expected pid")
	}
}

// Validates that a builtin argument is a byte slice.
func xaeExpectSlice(v any, name any) any {
	if alTruthy(slicep(v)) {
		return v
	} else {
		return xaeRaise("Expected slice")
	}
}

// Validates that an argument is numeric (f64 or integer) with caller-specific type error parity.
func xaeExpectF64num(v any, name any) any {
	if (f64p(v) || numberp(v)) {
		return v
	} else if (alEqual(name, "f64-vec-from-list") || alEqual(name, "f64-vec-set")) {
		return xaeRaise(alCat("expected an f64 value, got ", xaeTypeName(v)))
	} else {
		return xaeRaise("Expected integer")
	}
}

// Validates that a proper list contains only strings.
func xaeCheckStrList(xs any, who any) any {
	if (xs == nil) {
		return true
	} else if pairp(xs) {
		xaeExpectStr(alHead(xs), who)
		return xaeCheckStrList(alTail(xs), who)
	} else {
		return xaeRaise(alCat(who, " expects proper list of strings"))
	}
}

// Validates string elements for >1030-arg string-append calls with compiler-parity diagnostics.
func xaeCheckStrListLong(xs any) any {
	if (xs == nil) {
		return true
	} else if pairp(xs) {
		if stringp(alHead(xs)) {
			return xaeCheckStrListLong(alTail(xs))
		} else {
			return xaeRaise(alCat("string-append expects strings, got ", xaeTypeName(alHead(xs))))
		}
	} else {
		return xaeRaise("Expected string")
	}
}

// Validates that a proper list contains only symbols (used by export and macro forms).
func xaeCheckSymList(xs any, who any) any {
	if (xs == nil) {
		return true
	} else if pairp(xs) {
		if symbolp(alHead(xs)) {
			return xaeCheckSymList(alTail(xs), who)
		} else {
			return xaeRaise(alCat(who, " expects symbol, got ", xaeFormatSexp(alHead(xs))))
		}
	} else {
		return xaeRaise(alCat(who, " expects proper list of symbols"))
	}
}

// Maps escapable ASCII control/quote/backslash byte codes to their Lisp string-literal escapes.
func xaeEscChar(cc int64, ch string) string {
	__xar_case_k := cc
	switch __xar_case_k {
	case 92:
		return "\\\\"
	case 34:
		return "\\\""
	case 10:
		return "\\n"
	case 9:
		return "\\t"
	case 13:
		return "\\r"
	default:
		return ch
	}
}

// Tail-recursively scans string bytes and wraps the escaped text in double quotes.
func xaeEscLoop(s string, idx int64, lim int64, acc XaeStrList) string {
	if (idx >= lim) {
		return bytesConcat(reverse(alCons("\"", acc)))
	} else {
		cc := alAt(s, idx)
		rep := func() any { if ((cc == 92) || (cc == 34) || (cc == 10) || (cc == 9) || (cc == 13)) { return xaeEscChar(cc, "") }; return stringRef(s, idx) }()
		return xaeEscLoop(s, alWrap((idx + 1)), lim, alCons(rep, acc))
	}
}

// Formats a string as a double-quoted Lisp literal with standard backslash escapes.
func xaeEscapeStr(s string) string {
	return xaeEscLoop(s, 0, alLen(s), []any{"\""})
}

// Recognizes 2-element (quote x) lists so the formatter prints them using shorthand 'x syntax.
func xaeIsQuoteForm(v any) bool {
	return (pairp(v) && alEq(alHead(v), alSym("quote")) && pairp(alTail(v)) && (alTail(alTail(v)) == nil))
}

// Splits a pair chain into reversed proper elements and its final tail (nil or dotted cdr).
func xaeCollectList(cur any, acc []any) struct{ Head []any; Tail any } {
	if pairp(cur) {
		return xaeCollectList(alTail(cur), alCons(alHead(cur), acc))
	} else {
		return alCons(acc, cur)
	}
}

// Pushes reversed list elements separated by spaces onto the iterative formatter work stack.
func xaePushRevElems(relems []any, stk XaeTaggedList) XaeTaggedList {
	if (relems == nil) {
		return stk
	} else {
		s1 := alCons(alCons(1, alHead(relems)), stk)
		nxt := alTail(relems)
		if (nxt == nil) {
			return s1
		} else {
			return xaePushRevElems(nxt, alCons(alCons(0, " "), s1))
		}
	}
}

// Pushes vector elements in index order separated by spaces onto the iterative formatter stack.
func xaePushVecElems(v []any, idx int64, stk XaeTaggedList) XaeTaggedList {
	if (idx < 0) {
		return stk
	} else {
		s1 := alCons(alCons(1, alAt(v, idx)), stk)
		if (idx == 0) {
			return s1
		} else {
			return xaePushVecElems(v, alWrap((idx - 1)), alCons(alCons(0, " "), s1))
		}
	}
}

// Stack-driven iterative S-expression serializer matching native format-sexp plus #<fn>/#<future>.
func xaeFmtLoop(stk XaeTaggedList, out XaeStrList) string {
	if (stk == nil) {
		return bytesConcat(reverse(out))
	} else {
		top := alHead(stk)
		rem := alTail(stk)
		tag := alHead(top)
		item := alTail(top)
		if (tag == 0) {
			return xaeFmtLoop(rem, alCons(item, out))
		} else if (item == nil) {
			return xaeFmtLoop(rem, alCons("nil", out))
		} else if symbolp(item) {
			return xaeFmtLoop(rem, alCons(xaStdSymRepr(alStr(item)), out))
		} else if numberp(item) {
			return xaeFmtLoop(rem, alCons(alStr(item), out))
		} else if stringp(item) {
			return xaeFmtLoop(rem, alCons(xaeEscapeStr(item), out))
		} else if alTruthy(xaeRawStructP(item)) {
			iv := xaeRawStructInner(item)
			n := alLen(iv)
			s1 := alCons(alCons(0, ")"), rem)
			s2 := xaePushVecElems(iv, alWrap((n - 1)), s1)
			return xaeFmtLoop(s2, alCons("#(", out))
		} else if vecp(item) {
			n := alLen(item)
			s1 := alCons(alCons(0, ")"), rem)
			s2 := xaePushVecElems(item, alWrap((n - 1)), s1)
			return xaeFmtLoop(s2, alCons("#(", out))
		} else if mapp(item) {
			return xaeFmtLoop(rem, alCons(alCat("#<map:", alStr(alLen(item)), ">"), out))
		} else if alTruthy(pidp(item)) {
			return xaeFmtLoop(rem, alCons(formatSexp(item), out))
		} else if f64p(item) {
			return xaeFmtLoop(rem, alCons(alStr(item), out))
		} else if (i64Vecp(item) || f64Vecp(item) || f32Vecp(item) || i32Vecp(item) || u8Vecp(item)) {
			return xaeFmtLoop(rem, alCons(formatSexp(item), out))
		} else if alTruthy(slicep(item)) {
			return xaeFmtLoop(rem, alCons(xaeEscapeStr(alStr(item)), out))
		} else if alTruthy(functionp(item)) {
			return xaeFmtLoop(
				rem,
				alCons(func() any { if alTruthy(xaeFuturep(item)) { return "#<future>" }; return "#<fn>" }(), out),
			)
		} else if pairp(item) {
			if alTruthy(xaeIsQuoteForm(item)) {
				return xaeFmtLoop(alCons(alCons(1, alHead(alTail(item))), rem), alCons("'", out))
			} else {
				col := xaeCollectList(item, nil)
				relems := alHead(col)
				tail := alTail(col)
				s1 := alCons(alCons(0, ")"), rem)
				s2 := func() any { if (tail == nil) { return s1 }; return alCons(alCons(0, " . "), alCons(alCons(1, tail), s1)) }()
				s3 := xaePushRevElems(relems, s2)
				return xaeFmtLoop(s3, alCons("(", out))
			}
		} else {
			return xaeFmtLoop(rem, alCons("#<obj>", out))
		}
	}
}

// Formats any Alien runtime value into its canonical S-expression string representation.
func xaeFormatSexp(val any) string {
	return xaeFmtLoop([]any{alCons(1, val)}, nil)
}

// Tail-recursively builds an indentation string using 8-space chunks to minimize consing.
func xaeSpacesLoop(n int64, acc XaeStrList) string {
	if (n <= 0) {
		return bytesConcat(acc)
	} else if (n >= 8) {
		return xaeSpacesLoop(alWrap((n - 8)), alCons("        ", acc))
	} else {
		return xaeSpacesLoop(alWrap((n - 1)), alCons(" ", acc))
	}
}

// Returns a string of n ASCII spaces for pretty-printer indentation.
func xaeSpaces(n int64) string {
	return xaeSpacesLoop(n, nil)
}

// Formats a list of values with xae-format-sexp joined by a fixed separator string.
func xaeFmtListSep(xs []any, sep string, acc XaeStrList) string {
	if (xs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		s := xaeFormatSexp(alHead(xs))
		nxt := alTail(xs)
		if (nxt == nil) {
			return bytesConcat(reverse(alCons(s, acc)))
		} else {
			return xaeFmtListSep(nxt, sep, alCons(sep, alCons(s, acc)))
		}
	}
}

// Formats each sub-form with xae-format-pretty prefixed by a newline-plus-indent pad.
func xaeFmtPrettyItems(xs []any, ind int64, pad string, acc XaeStrList) string {
	if (xs == nil) {
		return bytesConcat(reverse(acc))
	} else {
		s := alCat(pad, xaeFormatPretty(alHead(xs), ind))
		return xaeFmtPrettyItems(alTail(xs), ind, pad, alCons(s, acc))
	}
}

// 88-column pretty printer for def/let/par-let/if/progn forms matching native format-program.
func xaeFormatPretty(val any, ind int64) string {
	if (pairp(val) &&
		(alEq(alHead(val), alSym("defun")) ||
			alEq(alHead(val), alSym("defun-local")) ||
			alEq(alHead(val), alSym("def")) ||
			alEq(alHead(val), alSym("def-")))) {
		n := xaeProperListLenLoop(val, 0)
		if (n >= 4) {
			kw := alStr(alHead(val))
			nm := xaeFormatSexp(nth(1, val))
			ps := nth(2, val)
			pstr := xaeFormatSexp(ps)
			body := alTail(alTail(alTail(val)))
			hdr := alCat("(", kw, " ", nm, " ", pstr)
			flat := alCat(hdr, " ", xaeFmtListSep(body, " ", nil), ")")
			if (alWrap((alLen(flat) + ind)) <= 88) {
				return flat
			} else {
				nind := alWrap((ind + 2))
				pad := alCat("\n", xaeSpaces(nind))
				return alCat(hdr, xaeFmtPrettyItems(body, nind, pad, nil), ")")
			}
		} else {
			return xaeFormatSexp(val)
		}
	} else {
		flat := xaeFormatSexp(val)
		if ((alWrap((alLen(flat) + ind)) <= 88) || (!pairp(val))) {
			return flat
		} else {
			n := xaeProperListLenLoop(val, 0)
			if (n < 0) {
				return flat
			} else {
				hd := alHead(val)
				nind := alWrap((ind + 2))
				pad := alCat("\n", xaeSpaces(nind))
				if ((alEq(hd, alSym("let")) || alEq(hd, alSym("par-let"))) && (n >= 3) && pairp(nth(1, val))) {
					kw := alStr(hd)
					bnds := nth(1, val)
					bindind := alWrap((ind + func() any { if alEq(hd, alSym("let")) { return 6 }; return 10 }()))
					bpad := alCat("\n", xaeSpaces(bindind))
					firstB := xaeFormatPretty(alHead(bnds), bindind)
					restB := xaeFmtPrettyItems(alTail(bnds), bindind, bpad, nil)
					body := alTail(alTail(val))
					return alCat("(", kw, " (", firstB, restB, ")", xaeFmtPrettyItems(body, nind, pad, nil), ")")
				} else if (alEq(hd, alSym("if")) && ((n == 3) || (n == 4))) {
					tst := xaeFormatPretty(nth(1, val), alWrap((ind + 4)))
					thn := xaeFormatPretty(nth(2, val), nind)
					if (n == 4) {
						return alCat("(if ", tst, pad, thn, pad, xaeFormatPretty(nth(3, val), nind), ")")
					} else {
						return alCat("(if ", tst, pad, thn, ")")
					}
				} else if (alEq(hd, alSym("progn")) && (n >= 2)) {
					return alCat("(progn", xaeFmtPrettyItems(alTail(val), nind, pad, nil), ")")
				} else {
					return flat
				}
			}
		}
	}
}

// Formats top-level forms separated by blank lines with a single trailing newline.
func xaeFormatProgramLoop(forms []any, acc XaeStrList) string {
	if (forms == nil) {
		return bytesConcat(reverse(alCons("\n", acc)))
	} else {
		s := xaeFormatPretty(alHead(forms), 0)
		nxt := alTail(forms)
		if (nxt == nil) {
			return xaeFormatProgramLoop(nxt, alCons(s, acc))
		} else {
			return xaeFormatProgramLoop(nxt, alCons("\n\n", alCons(s, acc)))
		}
	}
}

// Validates a proper list of forms and pretty-prints them as a complete Alien source file.
func xaeFormatProgram(forms any) string {
	xaeCheckProperList(forms, "format-program")
	if (forms == nil) {
		return ""
	} else {
		return xaeFormatProgramLoop(forms, nil)
	}
}

// Tests whether an ASCII byte code is S-expression whitespace (space, tab, LF, CR).
func xaeIsWs(cc int64) bool {
	return ((cc == 32) || (cc == 9) || (cc == 10) || (cc == 13))
}

// Tests whether an ASCII byte code terminates an unquoted atom token.
func xaeIsDelim(cc int64) bool {
	return alOr(
		xaeIsWs(cc),
		func() any {
			return ((cc == 40) || (cc == 41) || (cc == 59) || (cc == 34) || (cc == 39) || (cc == 44) || (cc == 96))
		},
	)
}

// Advances the scanner index past a semicolon line comment up to the terminating newline or EOF.
func xaeSkipComment(s string, idx int64, n int64) int64 {
	if (idx >= n) {
		return idx
	} else if (alAt(s, idx) == 10) {
		return idx
	} else {
		return xaeSkipComment(s, alWrap((idx + 1)), n)
	}
}

// Advances the scanner index across an unquoted symbol or numeric atom until the next delimiter.
func xaeScanAtom(s string, idx int64, n int64) int64 {
	if (idx >= n) {
		return idx
	} else if alTruthy(xaeIsDelim(alAt(s, idx))) {
		return idx
	} else {
		return xaeScanAtom(s, alWrap((idx + 1)), n)
	}
}

// Translates backslash escape characters inside string and |symbol| literals.
func xaeUnescChar(cc int64, ch string) string {
	__xar_case_k := cc
	switch __xar_case_k {
	case 110:
		return "\n"
	case 116:
		return "\t"
	case 114:
		return "\r"
	case 34:
		return "\""
	case 92:
		return "\\"
	default:
		return ch
	}
}

// Scans a quoted string or |...| escaped symbol until its matching terminator, raising on EOF.
func xaeScanStr(s string, idx int64, n int64, segStart int64, acc XaeStrList, term int64) struct{ Head int64; Tail string } {
	if (idx >= n) {
		return xaeRaise(func() any { if (term == 34) { return "Unterminated string literal" }; return "Unterminated |symbol|" }())
	} else {
		cc := alAt(s, idx)
		if (cc == term) {
			acc2 := func() any { if (idx > segStart) { return alCons(alSub(s, segStart, idx), acc) }; return acc }()
			return alCons(alWrap((idx + 1)), bytesConcat(reverse(acc2)))
		} else if ((cc == 92) && (alWrap((idx + 1)) < n)) {
			acc2 := func() any { if (idx > segStart) { return alCons(alSub(s, segStart, idx), acc) }; return acc }()
			ncc := alAt(s, alWrap((idx + 1)))
			rep := func() any { if ((ncc == 110) || (ncc == 116) || (ncc == 114) || (ncc == 34) || (ncc == 92)) { return xaeUnescChar(ncc, "") }; return stringRef(s, alWrap((idx + 1))) }()
			return xaeScanStr(s, alWrap((idx + 2)), n, alWrap((idx + 2)), alCons(rep, acc2), term)
		} else {
			return xaeScanStr(s, alWrap((idx + 1)), n, segStart, acc, term)
		}
	}
}

// Token kinds: 1=LPAREN, 2=RPAREN, 3=QUOTE, 4=STR, 5=ATOM, 6=HASH_LPAREN, 7=QUASIQUOTE, 8=UNQUOTE, 9=UNQUOTE_SPLICING, 10=|SYMBOL|
// Lexes Alien source text into tagged tokens covering parens, #(...), quotes, strings, |syms|, and atoms.
func xaeTokLoop(s string, idx int64, n int64, acc XaeTaggedList) XaeTaggedList {
	if (idx >= n) {
		return reverse(acc)
	} else {
		cc := alAt(s, idx)
		if alTruthy(xaeIsWs(cc)) {
			return xaeTokLoop(s, alWrap((idx + 1)), n, acc)
		} else if (cc == 59) {
			return xaeTokLoop(s, xaeSkipComment(s, alWrap((idx + 1)), n), n, acc)
		} else if ((cc == 35) && (alWrap((idx + 1)) < n) && (alAt(s, alWrap((idx + 1))) == 40)) {
			return xaeTokLoop(s, alWrap((idx + 2)), n, alCons(alCons(6, nil), acc))
		} else if (cc == 40) {
			return xaeTokLoop(s, alWrap((idx + 1)), n, alCons(alCons(1, nil), acc))
		} else if (cc == 41) {
			return xaeTokLoop(s, alWrap((idx + 1)), n, alCons(alCons(2, nil), acc))
		} else if (cc == 39) {
			return xaeTokLoop(s, alWrap((idx + 1)), n, alCons(alCons(3, nil), acc))
		} else if (cc == 96) {
			return xaeTokLoop(s, alWrap((idx + 1)), n, alCons(alCons(7, nil), acc))
		} else if (cc == 44) {
			if ((alWrap((idx + 1)) < n) && (alAt(s, alWrap((idx + 1))) == 64)) {
				return xaeTokLoop(s, alWrap((idx + 2)), n, alCons(alCons(9, nil), acc))
			} else {
				return xaeTokLoop(s, alWrap((idx + 1)), n, alCons(alCons(8, nil), acc))
			}
		} else if (cc == 34) {
			res := xaeScanStr(s, alWrap((idx + 1)), n, alWrap((idx + 1)), nil, 34)
			return xaeTokLoop(s, alHead(res), n, alCons(alCons(4, alTail(res)), acc))
		} else if (cc == 124) {
			res := xaeScanStr(s, alWrap((idx + 1)), n, alWrap((idx + 1)), nil, 124)
			return xaeTokLoop(s, alHead(res), n, alCons(alCons(10, alTail(res)), acc))
		} else {
			end := xaeScanAtom(s, idx, n)
			return xaeTokLoop(s, end, n, alCons(alCons(5, alSub(s, idx, end)), acc))
		}
	}
}

// Checks whether every byte in a string slice is an ASCII decimal digit.
func xaeAllDigits(s string, idx int64, n int64) bool {
	if (idx >= n) {
		return true
	} else {
		cc := alAt(s, idx)
		if ((cc < 48) || (cc > 57)) {
			return nil
		} else {
			return xaeAllDigits(s, alWrap((idx + 1)), n)
		}
	}
}

// Recognizes optional-minus decimal integer literals for exact Fixnum/BigInt parsing.
func xaeIsIntStr(s string) bool {
	n := alLen(s)
	if (n == 0) {
		return nil
	} else {
		c0 := alAt(s, 0)
		if ((c0 == 45) && (n > 1)) {
			return xaeAllDigits(s, 1, n)
		} else {
			return xaeAllDigits(s, 0, n)
		}
	}
}

// f64 literal token: [+-]? D+ ( "." D+ )? ( [eE] [+-]? D+ )? with a fraction or an exponent (1.5 -0.5 1e5 1.0e+22);
// "1." ".5" "1e" "e5" "1.2.3" "0x1f" "a.b" stay symbols. Same grammar as the runtime reader / xa-std-fl-lit-p.
// Advances past a run of ASCII decimal digits while matching the f64 literal grammar.
func xaeFlDigits(s string, i int64, n int64) int64 {
	if (i >= n) {
		return i
	} else {
		c := alAt(s, i)
		if ((c >= 48) && (c <= 57)) {
			return xaeFlDigits(s, (i + 1), n)
		} else {
			return i
		}
	}
}

// Parses an optional [eE][+-]?D+ float exponent suffix, returning -1 if the exponent has no digits.
func xaeFlExpEnd(s string, i int64, n int64) int64 {
	if ((i < n) && (alEqual(alAt(s, i), 101) || alEqual(alAt(s, i), 69))) {
		j := func() any { if (((i + 1) < n) && (alEqual(alAt(s, (i + 1)), 45) || alEqual(alAt(s, (i + 1)), 43))) { return (i + 2) }; return (i + 1) }()
		k := xaeFlDigits(s, j, n)
		if alEqual(k, j) {
			return -1
		} else {
			return k
		}
	} else {
		return i
	}
}

// Validates the runtime f64 literal grammar so invalid forms like 1. or .5 remain symbols.
func xaeFlLitP(s string) bool {
	n := alLen(s)
	c0 := func() any { if (n > 0) { return alAt(s, 0) }; return 0 }()
	i1 := func() any { if (alEqual(c0, 45) || alEqual(c0, 43)) { return 1 }; return 0 }()
	e1 := xaeFlDigits(s, i1, n)
	if alEqual(e1, i1) {
		return nil
	} else {
		dot := ((e1 < n) && alEqual(alAt(s, e1), 46))
		e2 := func() any { if alTruthy(dot) { return xaeFlDigits(s, (e1 + 1), n) }; return e1 }()
		if (alTruthy(dot) && alEqual(e2, (e1 + 1))) {
			return nil
		} else {
			e3 := xaeFlExpEnd(s, e2, n)
			return alAnd(alEqual(e3, n), func() any { return alOr(dot, func() any { return (e3 > e2) }) })
		}
	}
}

// Converts a bare atom token into nil, t, Fixnum/BigInt, f64, dotted-pair sentinel, or symbol.
func xaeParseAtom(s string) any {
	low := stringDowncase(s)
	if alEqual(low, "nil") {
		return nil
	} else if alEqual(low, "t") {
		return true
	} else if alTruthy(xaeIsIntStr(s)) {
		return alInt(s)
	} else if alTruthy(xaeFlLitP(s)) {
		return f64_2(s)
	} else if alEqual(s, ".") {
		return xaeDotMarker()
	} else {
		return alSym(s)
	}
}

// Applies stacked prefix reader macros (', `, ,, ,@) around a parsed datum from innermost outward.
func xaeWrapQuotes(val any, qs []int64) any {
	if (qs == nil) {
		return val
	} else {
		q := alHead(qs)
		if (q == 7) {
			return xaeWrapQuotes([]any{alSym("quasiquote"), val}, alTail(qs))
		} else if (q == 8) {
			return xaeWrapQuotes([]any{alSym("unquote"), val}, alTail(qs))
		} else if (q == 9) {
			return xaeWrapQuotes([]any{alSym("unquote-splicing"), val}, alTail(qs))
		} else {
			return xaeWrapQuotes([]any{alSym("quote"), val}, alTail(qs))
		}
	}
}

// A bare unescaped "." token is the dotted-pair marker (an f64 NaN: no token can produce one); the quoted tokens |.| and
// (quote .) are ordinary symbols. A marker that is not the penultimate item of a list turns back into the symbol '.
func xaeDotMarker() float64 {
	return (f64_2(0) / f64_2(0))
}

// Detects the NaN dotted-pair sentinel produced exclusively by an unescaped bare "." token.
func xaeDotP(x any) bool {
	return (f64p(x) && (!(x == x)))
}

// Converts a non-structural dotted-pair sentinel back into the ordinary symbol '.
func xaeUndot(x any) any {
	if alTruthy(xaeDotP(x)) {
		return alSym(".")
	} else {
		return x
	}
}

// Reverses accumulated frame elements while restoring any non-structural dot sentinels to symbols.
func xaeFixDots(ritems []any, acc []any) []any {
	if (ritems == nil) {
		return acc
	} else {
		return xaeFixDots(alTail(ritems), alCons(xaeUndot(alHead(ritems)), acc))
	}
}

// Reverses elements before a penultimate dot onto the dotted tail cdr.
func xaeBuildDottedRev(ritems []any, acc any) any {
	if (ritems == nil) {
		return acc
	} else {
		return xaeBuildDottedRev(alTail(ritems), alCons(xaeUndot(alHead(ritems)), acc))
	}
}

// Checks whether a reversed frame ends with the valid dotted-pair pattern (a ... . b).
func xaeHasDotPenult(ritems []any) bool {
	return alAnd(
		pairp(ritems),
		func() any {
			return alAnd(
				pairp(alTail(ritems)),
				func() any {
					return alAnd(pairp(alTail(alTail(ritems))), func() any { return xaeDotP(alHead(alTail(ritems))) })
				},
			)
		},
	)
}

// Finalizes a closed list or #(...) vector frame, rejecting dotted pairs inside vector literals.
func xaeCloseFrame(fkind int64, ritems []any) any {
	if (fkind == 2) {
		if alTruthy(xaeHasDotPenult(ritems)) {
			return xaeRaise("Dotted pair syntax not allowed inside vector literal")
		} else {
			return alApply(vec, xaeFixDots(ritems, nil))
		}
	} else if alTruthy(xaeHasDotPenult(ritems)) {
		return xaeBuildDottedRev(alTail(alTail(ritems)), xaeUndot(alHead(ritems)))
	} else {
		return xaeFixDots(ritems, nil)
	}
}

// Wraps a completed datum in any pending prefix quotes and appends it to the active parser frame.
func xaeParseAttach(val any, stk [][]any, kstk []int64, qstk [][]int64, toks XaeTaggedList) []any {
	qs := alHead(qstk)
	w := xaeWrapQuotes(func() any { if (!(qs == nil)) { return xaeUndot(val) }; return val }(), qs)
	nstk := alCons(alCons(w, alHead(stk)), alTail(stk))
	nqstk := alCons(nil, alTail(qstk))
	return xaeParseLoop(toks, nstk, kstk, nqstk)
}

// kstk kinds: 0=TOP, 1=LIST, 2=VEC
// Iterative shift-reduce S-expression parser enforcing balanced frames, quotes, and dotted-pair rules.
func xaeParseLoop(toks XaeTaggedList, stk [][]any, kstk []int64, qstk [][]int64) []any {
	if (toks == nil) {
		if (pairp(alTail(stk)) || (!(alHead(qstk) == nil))) {
			return xaeRaise("Unclosed '(' or '#(' or dangling quote")
		} else {
			return xaeFixDots(alHead(stk), nil)
		}
	} else {
		tok := alHead(toks)
		rem := alTail(toks)
		kind := alHead(tok)
		val := alTail(tok)
		__xar_case_k := kind
		switch __xar_case_k {
		case 3:
			return xaeParseLoop(rem, stk, kstk, alCons(alCons(3, alHead(qstk)), alTail(qstk)))
		case 7:
			return xaeParseLoop(rem, stk, kstk, alCons(alCons(7, alHead(qstk)), alTail(qstk)))
		case 8:
			return xaeParseLoop(rem, stk, kstk, alCons(alCons(8, alHead(qstk)), alTail(qstk)))
		case 9:
			return xaeParseLoop(rem, stk, kstk, alCons(alCons(9, alHead(qstk)), alTail(qstk)))
		case 1:
			return xaeParseLoop(rem, alCons(nil, stk), alCons(1, kstk), alCons(nil, qstk))
		case 6:
			return xaeParseLoop(rem, alCons(nil, stk), alCons(2, kstk), alCons(nil, qstk))
		case 2:
			if (alTail(stk) == nil) {
				return xaeRaise("Unexpected ')'")
			} else if (!(alHead(qstk) == nil)) {
				return xaeRaise("Dangling quote before ')'")
			} else {
				closed := xaeCloseFrame(alHead(kstk), alHead(stk))
				return xaeParseAttach(closed, alTail(stk), alTail(kstk), alTail(qstk), rem)
			}
		case 4:
			return xaeParseAttach(val, stk, kstk, qstk, rem)
		case 10:
			return xaeParseAttach(alSym(val), stk, kstk, qstk, rem)
		default:
			return xaeParseAttach(xaeParseAtom(val), stk, kstk, qstk, rem)
		}
	}
}

// The compiler merges identical string / BigInt literals into one constant, so
// (eq "ab" "ab") is t in compiled code: intern literals per source text.
func xaeInternToks(toks XaeTaggedList, m map[any]any, acc XaeTaggedList) XaeTaggedList {
	if (toks == nil) {
		return reverse(acc)
	} else {
		tok := alHead(toks)
		kind := alHead(tok)
		val := alTail(tok)
		if (kind == 4) {
			hit := alGet(m, val)
			if (hit == nil) {
				return xaeInternToks(alTail(toks), alPut(m, val, []any{val}), alCons(tok, acc))
			} else {
				return xaeInternToks(alTail(toks), m, alCons(alCons(4, alHead(hit)), acc))
			}
		} else if ((kind == 5) && (alLen(val) >= 19) && alTruthy(xaeIsIntStr(val))) {
			n := alInt(val)
			key := []any{alSym("big"), val}
			hit := alGet(m, key)
			if (hit == nil) {
				return xaeInternToks(alTail(toks), alPut(m, key, []any{n}), alCons(alCons(4, n), acc))
			} else {
				return xaeInternToks(alTail(toks), m, alCons(alCons(4, alHead(hit)), acc))
			}
		} else {
			return xaeInternToks(alTail(toks), m, alCons(tok, acc))
		}
	}
}

// Return the byte offset immediately after an optional Unix `#!` shebang line at offset 0 (0 if absent).
func xaeSkipShebang(s string, n int64) int64 {
	if ((n >= 2) && (alAt(s, 0) == 35) && (alAt(s, 1) == 33)) {
		nl := xaeSkipComment(s, 2, n)
		if (nl < n) {
			return alWrap((nl + 1))
		} else {
			return n
		}
	} else {
		return 0
	}
}

// Tokenizes, interns string/BigInt literals for eq parity, and parses Alien source into a form list.
func xaeParseLisp(src string) []any {
	n := alLen(src)
	start := xaeSkipShebang(src, n)
	toks := xaeInternToks(xaeTokLoop(src, start, n, nil), map[any]any{}, nil)
	return xaeParseLoop(toks, []any{nil}, []any{0}, []any{nil})
}

// Pushes vector elements onto an iterative work stack.
func xaePushVecWork[A any](v []A, idx int64, stk []A) []A {
	if (idx < 0) {
		return stk
	} else {
		return xaePushVecWork(v, alWrap((idx - 1)), alCons(alAt(v, idx), stk))
	}
}

// Pushes map keys and values onto an iterative work stack.
func xaePushMapWork[K any, V any](m map[K]V, ks []K, stk []any) []any {
	if (ks == nil) {
		return stk
	} else {
		k0 := alHead(ks)
		return xaePushMapWork(m, alTail(ks), alCons(k0, alCons(alGet(m, k0), stk)))
	}
}

// Iteratively verifies that a value graph contains only pure immutable data (no closures or futures).
func xaePureLoop(stk []any) bool {
	if (stk == nil) {
		return true
	} else {
		item := alHead(stk)
		rem := alTail(stk)
		if ((item == nil) ||
			numberp(item) ||
			stringp(item) ||
			symbolp(item) ||
			alTruthy(pidp(item)) ||
			f64p(item) ||
			alTruthy(slicep(item)) ||
			i64Vecp(item) ||
			f64Vecp(item) ||
			f32Vecp(item) ||
			i32Vecp(item) ||
			u8Vecp(item)) {
			return xaePureLoop(rem)
		} else if pairp(item) {
			return xaePureLoop(alCons(alHead(item), alCons(alTail(item), rem)))
		} else if alTruthy(xaeRawStructP(item)) {
			return xaePureLoop(alCons(xaeRawStructInner(item), rem))
		} else if vecp(item) {
			return xaePureLoop(xaePushVecWork(item, alWrap((alLen(item) - 1)), rem))
		} else if mapp(item) {
			return xaePureLoop(xaePushMapWork(item, mapKeys(item), rem))
		} else if alTruthy(xaeFuturep(item)) {
			return nil
		} else {
			return nil
		}
	}
}

// Returns true iff a value and all nested containers are pure immutable values safe to send across actors.
func xaeIsPureP(val any) bool {
	return xaePureLoop([]any{val})
}

// Enforces pure immutability for actor message sends and spawn args, raising a descriptive error on failure.
func xaeCheckPure(val any, who string) any {
	if alTruthy(xaeIsPureP(val)) {
		return val
	} else {
		return xaeRaise(alCat(who, ": value is not pure immutable: ", xaeFormatSexp(val)))
	}
}

// Iteratively tests whether a value tree contains any raw-struct wrapper or reserved wire-marker vector.
func xaeWireNeedsPackLoop(stk []any) bool {
	if (stk == nil) {
		return nil
	} else {
		item := alHead(stk)
		rem := alTail(stk)
		if alTruthy(xaeRawStructP(item)) {
			return true
		} else if vecp(item) {
			if ((alLen(item) >= 1) &&
				(alEq(alAt(item, 0), alSym("__xae_wire_raw")) || alEq(alAt(item, 0), alSym("__xae_wire_esc")))) {
				return true
			} else {
				return xaeWireNeedsPackLoop(xaePushVecWork(item, alWrap((alLen(item) - 1)), rem))
			}
		} else if pairp(item) {
			return xaeWireNeedsPackLoop(alCons(alHead(item), alCons(alTail(item), rem)))
		} else if mapp(item) {
			return xaeWireNeedsPackLoop(xaePushMapWork(item, mapKeys(item), rem))
		} else {
			return xaeWireNeedsPackLoop(rem)
		}
	}
}

// Packs each element of a boxed vector for pure actor wire transport.
func xaeWirePackVec(v []any, i int64, n int64, acc []any) []any {
	if (i >= n) {
		return alApply(vec, reverse(acc))
	} else {
		return xaeWirePackVec(v, alWrap((i + 1)), n, alCons(xaeWirePackGo(alAt(v, i)), acc))
	}
}

// Packs all keys and values of a map for pure actor wire transport.
func xaeWirePackMap(m map[any]any, ks []any, acc map[any]any) map[any]any {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		return xaeWirePackMap(m, alTail(ks), alPut(acc, xaeWirePackGo(k), xaeWirePackGo(alGet(m, k))))
	}
}

// Recursively encodes raw-struct wrappers and escapes colliding user wire markers into native-pure values.
func xaeWirePackGo(val any) any {
	if alTruthy(xaeRawStructP(val)) {
		return []any{alSym("__xae_wire_raw"), xaeRawStructRkind(val), xaeRawStructInner(val)}
	} else if vecp(val) {
		pv := xaeWirePackVec(val, 0, alLen(val), nil)
		if ((alLen(pv) >= 1) &&
			(alEq(alAt(pv, 0), alSym("__xae_wire_raw")) || alEq(alAt(pv, 0), alSym("__xae_wire_esc")))) {
			return []any{alSym("__xae_wire_esc"), pv}
		} else {
			return pv
		}
	} else if pairp(val) {
		return alCons(xaeWirePackGo(alHead(val)), xaeWirePackGo(alTail(val)))
	} else if mapp(val) {
		return xaeWirePackMap(val, mapKeys(val), map[any]any{})
	} else {
		return val
	}
}

// Encodes raw-struct wrappers for OS-thread actor spawn/send with a zero-allocation fast path when absent.
func xaeWirePack(val any) any {
	if alTruthy(xaeWireNeedsPackLoop([]any{val})) {
		return xaeWirePackGo(val)
	} else {
		return val
	}
}

// Iteratively tests whether a received actor payload contains any wire-encoded raw-struct or escape markers.
func xaeWireNeedsUnpackLoop(stk []any) bool {
	if (stk == nil) {
		return nil
	} else {
		item := alHead(stk)
		rem := alTail(stk)
		if vecp(item) {
			if ((alLen(item) >= 1) &&
				(alEq(alAt(item, 0), alSym("__xae_wire_raw")) || alEq(alAt(item, 0), alSym("__xae_wire_esc")))) {
				return true
			} else {
				return xaeWireNeedsUnpackLoop(xaePushVecWork(item, alWrap((alLen(item) - 1)), rem))
			}
		} else if pairp(item) {
			return xaeWireNeedsUnpackLoop(alCons(alHead(item), alCons(alTail(item), rem)))
		} else if mapp(item) {
			return xaeWireNeedsUnpackLoop(xaePushMapWork(item, mapKeys(item), rem))
		} else {
			return xaeWireNeedsUnpackLoop(rem)
		}
	}
}

// Unpacks each element of a boxed vector received across an actor boundary.
func xaeWireUnpackVec(v []any, i int64, n int64, acc []any) []any {
	if (i >= n) {
		return alApply(vec, reverse(acc))
	} else {
		return xaeWireUnpackVec(v, alWrap((i + 1)), n, alCons(xaeWireUnpackGo(alAt(v, i)), acc))
	}
}

// Unpacks all keys and values of a map received across an actor boundary.
func xaeWireUnpackMap(m map[any]any, ks []any, acc map[any]any) map[any]any {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		return xaeWireUnpackMap(m, alTail(ks), alPut(acc, xaeWireUnpackGo(k), xaeWireUnpackGo(alGet(m, k))))
	}
}

// Recursively decodes wire-packed raw-struct wrappers and unescapes user vectors after actor receipt.
func xaeWireUnpackGo(val any) any {
	if vecp(val) {
		if ((alLen(val) == 3) &&
			alEq(alAt(val, 0), alSym("__xae_wire_raw")) &&
			symbolp(alAt(val, 1)) &&
			vecp(alAt(val, 2))) {
			return xaeMakeRawStruct(alAt(val, 1), alAt(val, 2))
		} else if ((alLen(val) == 2) && alEq(alAt(val, 0), alSym("__xae_wire_esc")) && vecp(alAt(val, 1))) {
			inner := alAt(val, 1)
			return xaeWireUnpackVec(inner, 0, alLen(inner), nil)
		} else {
			return xaeWireUnpackVec(val, 0, alLen(val), nil)
		}
	} else if pairp(val) {
		return alCons(xaeWireUnpackGo(alHead(val)), xaeWireUnpackGo(alTail(val)))
	} else if mapp(val) {
		return xaeWireUnpackMap(val, mapKeys(val), map[any]any{})
	} else {
		return val
	}
}

// Decodes wire-packed raw-struct wrappers after actor receipt with a zero-allocation fast path when absent.
func xaeWireUnpack(val any) any {
	if alTruthy(xaeWireNeedsUnpackLoop([]any{val})) {
		return xaeWireUnpackGo(val)
	} else {
		return val
	}
}

// Extracts the numeric node id from a formatted #<pid node.local> value.
func xaePidNodeId(pid AlPid) int64 {
	s := formatSexp(pid)
	dot := stringFind(s, ".", 6)
	return alInt(alSub(s, 6, dot))
}

// Extracts the numeric local actor id from a formatted #<pid node.local> value.
func xaePidLocalId(pid AlPid) int64 {
	s := formatSexp(pid)
	dot := stringFind(s, ".", 6)
	n := alLen(s)
	return alInt(alSub(s, alWrap((dot + 1)), alWrap((n - 1))))
}

// Serializes an interpreted closure descriptor and its captured lexical snapshot into a pure vector for spawn.
func xaeSnapClo(desc []any, sub XaeLenv) []any {
	return []any{
		alSym("sc"),
		alAt(desc, 1),
		alAt(desc, 2),
		sub,
		alAt(desc, 5),
		alAt(desc, 6),
		alAt(desc, 7),
		alVecGetOr(desc, 9, nil),
		alVecGetOr(desc, 10, nil),
	}
}

// Snapshots pure values, builtins, futures, and closures (up to bounded depth) from a lexical env for child actors.
func xaeSnapLenv(lenv XaeLenv, depth int64, acc XaeLenv) XaeLenv {
	if (lenv == nil) {
		return reverse(acc)
	} else {
		ent := alHead(lenv)
		sym := alHead(ent)
		v := alTail(ent)
		if alTruthy(xaeFuturep(v)) {
			if (depth > 0) {
				tdesc := (alAt(v(), 1))()
				sub := xaeSnapLenv(alAt(tdesc, 3), alWrap((depth - 1)), nil)
				return xaeSnapLenv(
					alTail(lenv),
					depth,
					alCons(alCons(sym, []any{alSym("sfut"), xaeSnapClo(tdesc, sub)}), acc),
				)
			} else {
				return xaeSnapLenv(alTail(lenv), depth, acc)
			}
		} else if alTruthy(xaeIsPureP(v)) {
			return xaeSnapLenv(alTail(lenv), depth, alCons(alCons(sym, []any{alSym("sv"), xaeWirePack(v)}), acc))
		} else if alTruthy(functionp(v)) {
			desc := v()
			if alEq(alAt(desc, 0), alSym("xae-builtin")) {
				return xaeSnapLenv(alTail(lenv), depth, alCons(alCons(sym, []any{alSym("sb"), alAt(desc, 1)}), acc))
			} else if alEq(alAt(desc, 0), alSym("xae-raw-ctor")) {
				return xaeSnapLenv(
					alTail(lenv),
					depth,
					alCons(alCons(sym, []any{alSym("sraw"), alAt(desc, 1), alAt(desc, 2), alAt(desc, 3), alAt(desc, 4), alAt(desc, 6)}), acc),
				)
			} else if (alEq(alAt(desc, 0), alSym("xae-clo")) && (depth > 0)) {
				sub := xaeSnapLenv(alAt(desc, 3), alWrap((depth - 1)), nil)
				return xaeSnapLenv(alTail(lenv), depth, alCons(alCons(sym, xaeSnapClo(desc, sub)), acc))
			} else {
				return xaeSnapLenv(alTail(lenv), depth, acc)
			}
		} else {
			return xaeSnapLenv(alTail(lenv), depth, acc)
		}
	}
}

// Serializes a top-level builtin or closure value into a sendable snapshot vector for actor spawn.
func xaeSnapFn(fn XaeCallable) []any {
	desc := fn()
	if alEq(alAt(desc, 0), alSym("xae-builtin")) {
		return []any{alSym("sb"), alAt(desc, 1)}
	} else if alEq(alAt(desc, 0), alSym("xae-raw-ctor")) {
		return []any{alSym("sraw"), alAt(desc, 1), alAt(desc, 2), alAt(desc, 3), alAt(desc, 4), alAt(desc, 6)}
	} else {
		return xaeSnapClo(desc, xaeSnapLenv(alAt(desc, 3), 4, nil))
	}
}

// Serializes non-default global bindings into pure snapshot entries transferable across OS-thread actors.
func xaeSnapGenvLoop(m XaeSymMap, ks XaeSymList, acc XaeSymMap) XaeSymMap {
	if (ks == nil) {
		return acc
	} else {
		sym := alHead(ks)
		v := alGet(m, sym)
		if alTruthy(functionp(v)) {
			desc := v()
			if alEq(alAt(desc, 0), xaeFutureSentinel) {
				return xaeSnapGenvLoop(m, alTail(ks), alPut(acc, sym, []any{alSym("sfut"), xaeSnapFn(alAt(desc, 1))}))
			} else if alEq(alAt(desc, 0), alSym("xae-builtin")) {
				if alEq(alAt(desc, 1), sym) {
					return xaeSnapGenvLoop(m, alTail(ks), acc)
				} else {
					return xaeSnapGenvLoop(m, alTail(ks), alPut(acc, sym, []any{alSym("sb"), alAt(desc, 1)}))
				}
			} else if alEq(alAt(desc, 0), alSym("xae-raw-ctor")) {
				return xaeSnapGenvLoop(
					m,
					alTail(ks),
					alPut(acc, sym, []any{alSym("sraw"), alAt(desc, 1), alAt(desc, 2), alAt(desc, 3), alAt(desc, 4), alAt(desc, 6)}),
				)
			} else {
				sub := xaeSnapLenv(alAt(desc, 3), 4, nil)
				return xaeSnapGenvLoop(m, alTail(ks), alPut(acc, sym, xaeSnapClo(desc, sub)))
			}
		} else if alTruthy(xaeIsPureP(v)) {
			return xaeSnapGenvLoop(m, alTail(ks), alPut(acc, sym, []any{alSym("sv"), xaeWirePack(v)}))
		} else {
			return xaeSnapGenvLoop(m, alTail(ks), acc)
		}
	}
}

// Bundles global bindings, node/peer state, struct metadata, and contract mode for spawning a child actor.
func xaeSnapGenv(genv []any) []any {
	m := xaeGenvBindings(genv)
	return []any{
		xaeSnapGenvLoop(m, mapKeys(m), map[any]any{}),
		xaeGenvNode(genv),
		xaeGenvPeers(genv),
		xaeGenvStructs(genv),
		xaeGenvCtr(genv),
	}
}

// Reconstructs a live lexical environment from a spawned actor's serialized closure snapshot.
func xaeRestoreLenv(entries XaeLenv, genv []any, acc XaeLenv) XaeLenv {
	if (entries == nil) {
		return reverse(acc)
	} else {
		ent := alHead(entries)
		sym := alHead(ent)
		val := xaeRestoreVal(alTail(ent), genv)
		return xaeRestoreLenv(alTail(entries), genv, alCons(alCons(sym, val), acc))
	}
}

// Materializes a serialized pure value, builtin, future, or closure snapshot inside a child actor's genv.
func xaeRestoreVal(sval []any, genv []any) any {
	tag := alAt(sval, 0)
	if alEq(tag, alSym("sv")) {
		return xaeWireUnpack(alAt(sval, 1))
	} else if alEq(tag, alSym("sfut")) {
		return xaeMakeFuture(xaeRestoreVal(alAt(sval, 1), genv))
	} else if alEq(tag, alSym("sb")) {
		return alGet(xaeGenvBindings(genv), alAt(sval, 1))
	} else if alEq(tag, alSym("sraw")) {
		return xaeMakeRawCtor(alAt(sval, 1), alAt(sval, 2), alAt(sval, 3), alAt(sval, 4), genv, alAt(sval, 5))
	} else {
		rlenv := xaeRestoreLenv(alAt(sval, 3), genv, nil)
		reqs := alVecGetOr(sval, 5, nil)
		ens := alVecGetOr(sval, 6, nil)
		return xaeMakeCloT(
			alAt(sval, 1),
			alAt(sval, 2),
			rlenv,
			genv,
			alAt(sval, 4),
			reqs,
			ens,
			nil,
			alVecGetOr(sval, 7, nil),
			alVecGetOr(sval, 8, nil),
		)
	}
}

// Populates a newly spawned child actor's global environment from the parent's binding snapshot.
func xaeRestoreGenvLoop(snapMap XaeSymMap, ks XaeSymList, genv []any) []any {
	if (ks == nil) {
		return genv
	} else {
		sym := alHead(ks)
		val := xaeRestoreVal(alGet(snapMap, sym), genv)
		ng := xaeEnvDefineGlobal(sym, val, genv)
		return xaeRestoreGenvLoop(snapMap, alTail(ks), ng)
	}
}

// Top-level zero-capture entry point invoked by native OS-thread (spawn ...)
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeActorEntry(fnSnap any, args any, genvSnap any, spawnerPid any) any {
	cg0 := xaeMakeEnvEx(true)
	cg1 := xaeGenvWithNode(cg0, alAt(genvSnap, 1))
	cg2 := xaeGenvWithPeers(cg1, alAt(genvSnap, 2))
	cg3 := xaeGenvWithStructs(cg2, alAt(genvSnap, 3))
	cg4 := xaeGenvWithCtr(cg3, alAt(genvSnap, 4))
	smap := alAt(genvSnap, 0)
	cgenv := xaeRestoreGenvLoop(smap, mapKeys(smap), cg4)
	fn := xaeRestoreVal(fnSnap, cgenv)
	uargs := xaeWireUnpack(args)
	res := alCatchReturn(func() any {
		v, _ng := xaeApplyTail(fn, uargs, cgenv)
		return alCons(xaeOkSentinel, v)
	})
	if (pairp(res) && alEq(alHead(res), xaeOkSentinel)) {
		_ = nil
	} else {
		panic("actor-crash")
	}
	return nil
}

// Blocking mailbox receive pulling directly from the host actor TLS[65480] stash and MPSC mailbox.
// !caps: !actors
func xaeRecvRawBlocking(genv any) (any, any) {
	return xaeWireUnpack(recv()), genv
}

// Timed mailbox receive pulling directly from the host actor TLS[65480] stash and MPSC mailbox.
// !caps: !actors
func xaeRecvRawTimeout(ms any, genv any) (any, any) {
	r := recvTimeout(ms)
	return func() any { if (r == nil) { return nil }; return alCons(alHead(r), xaeWireUnpack(alTail(r))) }(), genv
}

// Polls the actor mailbox until a monotonic nanosecond deadline (or indefinitely if negative) for recv-match.
// !caps: (!io !actors)
func xaeRecvMboxUntil(deadline any, genv any) any {
	if (deadline < 0) {
		return alValues(alCons(alSym("ok"), xaeWireUnpack(recv())), genv)
	} else if (deadline == 0) {
		r := recvTimeout(0)
		return alValues(func() any { if (r == nil) { return nil }; return alCons(alHead(r), xaeWireUnpack(alTail(r))) }(), genv)
	} else {
		rem := (deadline - sysTimeNs())
		if (rem <= 0) {
			return alValues(nil, genv)
		} else {
			wms0 := alDiv(rem, 1000000)
			wms := func() any { if (wms0 <= 0) { return 1 }; return wms0 }()
			hit := recvTimeout(wms)
			if (hit == nil) {
				return xaeRecvMboxUntil(deadline, genv)
			} else {
				return alValues(alCons(alHead(hit), xaeWireUnpack(alTail(hit))), genv)
			}
		}
	}
}

// Serves (recv) directly via the host actor mailbox and TLS[65480] stash so unwinds preserve FIFO order.
// !caps: !actors
func xaeRecvLoop(genv any) any {
	return xaeRecvRawBlocking(genv)
}

// Serves (recv-timeout) directly via the host actor mailbox and TLS[65480] stash so unwinds preserve FIFO order.
// !caps: !actors
func xaeRecvTimeoutLoop(ms any, genv any) any {
	return xaeRecvRawTimeout(ms, genv)
}

// Skip the actor-state lookup below both non-tail stack limits.
func xaeDepthLimitP(d int64, genv []any) bool {
	return alAnd(
		(d >= 2500),
		func() any {
			return alOr((d >= 12000), func() any { return alAt(genv, 4) })
		},
	)
}

// Syncs unboxed depth `d` into genv slot 8 only when crossing from the fast `-d` evaluator into a cold helper.
func xaeSyncDepth(genv []any, d int64) []any {
	if (d == xaeGenvDepth(genv)) {
		return genv
	} else {
		return xaeGenvWithDepth(genv, d)
	}
}

// Restores original genv slot 8 after a cold helper returns `(values v ng)` from a depth-synced call.
func xaeUnsyncDepth(genv []any, gSync []any, ng []any) []any {
	if alEq(ng, gSync) {
		return genv
	} else {
		d0 := xaeGenvDepth(genv)
		if (d0 == xaeGenvDepth(ng)) {
			return ng
		} else {
			return xaeGenvWithDepth(ng, d0)
		}
	}
}

// Fast non-tail evaluation threading unboxed depth `d` without allocating a genv copy per subexpression.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalNtRawD(expr any, lenv any, genv any, d int64) any {
	if pairp(expr) {
		if alTruthy(xaeDepthLimitP(d, genv)) {
			return xaeRaise("Maximum recursion depth exceeded")
		} else {
			return xaeEvalRawD(expr, lenv, genv, alWrap((d + 1)))
		}
	} else {
		return xaeEvalRawD(expr, lenv, genv, d)
	}
}

// Non-tail evaluation: bounds native recursion depth (clean LispError instead of
// SIGSEGV) and isolates pending typed-return checks of the enclosing tail chain.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalNtRaw(expr any, lenv any, genv any) any {
	return xaeEvalNtRawD(expr, lenv, genv, xaeGenvDepth(genv))
}

// Fast single-value non-tail evaluation threading unboxed depth `d` (bound variables never hold multi-value envelopes).
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalNtD(expr any, lenv any, genv any, d int64) any {
	if symbolp(expr) {
		return alValues(xaeEnvLookup(expr, lenv, genv), genv)
	} else if pairp(expr) {
		if alTruthy(xaeDepthLimitP(d, genv)) {
			return xaeRaise("Maximum recursion depth exceeded")
		} else {
			v, ng := xaeEvalRawD(expr, lenv, genv, alWrap((d + 1)))
			return alValues(xaeSingle(v), ng)
		}
	} else {
		return alValues(expr, genv)
	}
}

// Evaluates atoms directly and truncates any multi-value expression result to its first value.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalNt(expr any, lenv any, genv any) any {
	return xaeEvalNtD(expr, lenv, genv, xaeGenvDepth(genv))
}

// Non-tail closure application from a builtin (pmap, xa-try, ...).
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeApplyNt(fn any, args any, genv any) (any, any) {
	d := xaeGenvDepth(genv)
	if alTruthy(xaeDepthLimitP(d, genv)) {
		return xaeRaise("Maximum recursion depth exceeded")
	} else {
		v, ng := xaeApplyTailD(fn, args, genv, alWrap((d + 1)))
		return xaeSingle(v), ng
	}
}

// Task boundary (pmap, pmap-vec, pfold, force, par-let): like the compiled runtime's task barrier a (return-val ...) inside a task body
// cannot unwind into the caller's catch-return; it raises "return-val outside catch-return" (a plain error) instead. This is a flag in
// the evaluator state (not a native catch-return record, so deep pmap recursion does not use up the catch-return table): set while a
// task body runs, cleared inside a catch-return of that body, checked by return-val.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeApplyTask(fn any, args any, genv any) (any, any) {
	b0 := xaeGenvBarrier(genv)
	v, ng := xaeApplyTail(fn, args, xaeGenvWithBarrier(genv, true))
	return v, xaeGenvWithBarrier(ng, b0)
}

// Applies a parallel-task body in non-tail position under both the recursion-depth cap and task barrier.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeApplyTaskNt(fn any, args any, genv any) (any, any) {
	d := xaeGenvDepth(genv)
	if alTruthy(xaeDepthLimitP(d, genv)) {
		return xaeRaise("Maximum recursion depth exceeded")
	} else {
		v, ng := xaeApplyTask(fn, args, xaeGenvWithDepth(genv, alWrap((d + 1))))
		return xaeSingle(v), xaeGenvWithDepth(ng, d)
	}
}

// Evaluates an implicit progn body sequentially with explicit unboxed depth `d`, preserving tail position on the last form.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalSeqD(forms any, lenv any, genv any, d int64) any {
	if (forms == nil) {
		return alValues(nil, genv)
	} else if (alTail(forms) == nil) {
		return xaeEvalRawD(alHead(forms), lenv, genv, d)
	} else {
		_v, ng := xaeEvalNtRawD(alHead(forms), lenv, genv, d)
		return xaeEvalSeqD(alTail(forms), lenv, ng, d)
	}
}

// Evaluates an implicit progn body sequentially, preserving tail position and multi-values for the last form.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalSeq(forms any, lenv any, genv any) any {
	return xaeEvalSeqD(forms, lenv, genv, xaeGenvDepth(genv))
}

// Evaluates call arguments left-to-right in single-value non-tail context with unboxed depth `d`.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalArgsLoopD(exprs any, lenv any, genv any, d int64, acc any) any {
	if (exprs == nil) {
		return alValues(reverse(acc), genv)
	} else if pairp(exprs) {
		v, ng := xaeEvalNtD(alHead(exprs), lenv, genv, d)
		return xaeEvalArgsLoopD(alTail(exprs), lenv, ng, d, alCons(v, acc))
	} else {
		return xaeRaise("Malformed argument list")
	}
}

// Builds short (0..3) call argument lists directly with unboxed depth `d`, preserving left-to-right effects and errors.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalArgsD(exprs any, lenv any, genv any, d int64) any {
	if (exprs == nil) {
		return alValues(nil, genv)
	} else if pairp(exprs) {
		a, ng1 := xaeEvalNtD(alHead(exprs), lenv, genv, d)
		r1 := alTail(exprs)
		if (r1 == nil) {
			return alValues([]any{a}, ng1)
		} else if pairp(r1) {
			b, ng2 := xaeEvalNtD(alHead(r1), lenv, ng1, d)
			r2 := alTail(r1)
			if (r2 == nil) {
				return alValues([]any{a, b}, ng2)
			} else if pairp(r2) {
				c, ng3 := xaeEvalNtD(alHead(r2), lenv, ng2, d)
				r3 := alTail(r2)
				if (r3 == nil) {
					return alValues([]any{a, b, c}, ng3)
				} else {
					return xaeEvalArgsLoopD(r3, lenv, ng3, d, []any{c, b, a})
				}
			} else {
				return xaeRaise("Malformed argument list")
			}
		} else {
			return xaeRaise("Malformed argument list")
		}
	} else {
		return xaeRaise("Malformed argument list")
	}
}

// Builds short call argument lists directly while preserving left-to-right effects and errors.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalArgs(exprs any, lenv any, genv any) any {
	return xaeEvalArgsD(exprs, lenv, genv, xaeGenvDepth(genv))
}

// Parses a let/let* binding LHS (bare symbol or typed pair), validating any ! uniqueness annotation.
func xaeExtractBindLhs(lhs any) any {
	if symbolp(lhs) {
		return lhs
	} else if (pairp(lhs) && symbolp(alHead(lhs)) && pairp(alTail(lhs)) && (alTail(alTail(lhs)) == nil)) {
		_chk := xaeValidateTypeExprBangs(alHead(alTail(lhs)))
		return alHead(lhs)
	} else {
		return nil
	}
}

// Bind parallel let initializers against the original lexical scope, while building
// the body scope directly in reverse binding order. Duplicate names are case-insensitive.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalLetBndsD(bnds any, lenv any, genv any, d int64, bodyEnv XaeLenv, seen any, who any) any {
	if (bnds == nil) {
		return alValues(bodyEnv, genv)
	} else if pairp(bnds) {
		b := alHead(bnds)
		vsym := func() any { if (pairp(b) && pairp(alTail(b)) && (alTail(alTail(b)) == nil)) { return xaeExtractBindLhs(alHead(b)) }; return nil }()
		if (!(vsym == nil)) {
			key := stringDowncase(alStr(vsym))
			if (alTruthy(seen) && alHas(seen, key)) {
				return xaeRaise(alCat("Duplicate binding ", alStr(vsym), " in ", who))
			} else {
				v, ng := xaeEvalNtD(alHead(alTail(b)), lenv, genv, d)
				rest := alTail(bnds)
				nextEnv := alCons(alCons(vsym, v), bodyEnv)
				if (rest == nil) {
					return alValues(nextEnv, ng)
				} else {
					return xaeEvalLetBndsD(
						rest,
						lenv,
						ng,
						d,
						nextEnv,
						alPut(alOr(seen, func() any { return map[any]any{} }), key, true),
						who,
					)
				}
			}
		} else {
			return xaeRaise(alCat("Invalid ", who, " binding: ", xaeFormatSexp(b)))
		}
	} else {
		return xaeRaise(alCat("Malformed ", who, " bindings list"))
	}
}

// Evaluates sequential let* bindings left-to-right, extending the lexical environment after each initializer.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalLetstarBndsD(bnds any, lenv any, genv any, d int64) any {
	if (bnds == nil) {
		return alValues(lenv, genv)
	} else if pairp(bnds) {
		b := alHead(bnds)
		vsym := func() any { if (pairp(b) && pairp(alTail(b)) && (alTail(alTail(b)) == nil)) { return xaeExtractBindLhs(alHead(b)) }; return nil }()
		if (!(vsym == nil)) {
			v, ng := xaeEvalNtD(alHead(alTail(b)), lenv, genv, d)
			return xaeEvalLetstarBndsD(alTail(bnds), alCons(alCons(vsym, v), lenv), ng, d)
		} else {
			return xaeRaise(alCat("Invalid let* binding: ", xaeFormatSexp(b)))
		}
	} else {
		return xaeRaise("Malformed let* bindings list")
	}
}

// Binds mv-let/bind target variables to positional multi-values, padding missing values with nil.
func xaeBindMvVars(vars XaeSymList, mvals []any, lenv XaeLenv) XaeLenv {
	if (vars == nil) {
		return lenv
	} else {
		v := alListHeadOr(mvals, nil)
		rm := func() any { if pairp(mvals) { return alTail(mvals) }; return nil }()
		return xaeBindMvVars(alTail(vars), rm, alCons(alCons(alHead(vars), v), lenv))
	}
}

// Checks whether a case key equals any datum in a clause's datum list.
func xaeCaseMatchList(key any, datums any) any {
	if (datums == nil) {
		return nil
	} else if pairp(datums) {
		if alTruthy(xaeEqual(key, alHead(datums))) {
			return true
		} else {
			return xaeCaseMatchList(key, alTail(datums))
		}
	} else {
		return xaeRaise("Malformed case datum list")
	}
}

// Validates that a case clause datum list is a proper list before matching.
func xaeCaseCheckDatums(ds any) any {
	if alTruthy(xaeCaseProperP(ds)) {
		return ds
	} else {
		return xaeRaise("Malformed case datum list")
	}
}

// Proper-list predicate specialized for validating case clause datum lists.
func xaeCaseProperP(ds any) any {
	if (ds == nil) {
		return true
	} else if pairp(ds) {
		return xaeCaseProperP(alTail(ds))
	} else {
		return nil
	}
}

// Detects disallowed f64 literals in a case clause head or datum list for AOT compiler parity.
func xaeCaseFloatKeyP(chd any) any {
	if f64p(chd) {
		return true
	} else if pairp(chd) {
		if f64p(alHead(chd)) {
			return true
		} else {
			return xaeCaseFloatKeyP(alTail(chd))
		}
	} else {
		return nil
	}
}

// Recognizes unshadowed t, else, or otherwise cond tests so shadowed variables still evaluate normally.
func xaeCondDefaultP(tst any, lenv any, genv any) any {
	if alEq(tst, true) {
		return (xaeLenvFind(true, lenv) == nil)
	} else if (alEq(tst, alSym("else")) || alEq(tst, alSym("otherwise"))) {
		return ((xaeLenvFind(tst, lenv) == nil) && (!(alHas(xaeGenvBindings(genv), tst))))
	} else {
		return nil
	}
}

// Preserve the task barrier for par-let and use the same parallel lexical binding rules as let.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalParLetBndsD(bnds any, lenv any, genv any, d int64) (any, any) {
	b0 := xaeGenvBarrier(genv)
	bodyEnv, ng := xaeEvalLetBndsD(bnds, lenv, xaeGenvWithBarrier(genv, true), d, lenv, nil, "par-let")
	return bodyEnv, xaeGenvWithBarrier(ng, b0)
}

// Evaluates a catch-return block, clearing the task barrier inside and restoring depth/type-check/barrier/arena state on exit.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalCatch(body any, lenv any, genv any) (any, any) {
	d0 := xaeGenvDepth(genv)
	c0 := xaeGenvChk(genv)
	b0 := xaeGenvBarrier(genv)
	a0 := xaeGenvArenaDepth(genv)
	caught := alCatchReturn(func() any {
		v, ng := xaeEvalNtRaw(alCons(alSym("progn"), body), lenv, xaeGenvWithBarrier(genv, nil))
		return []any{xaeOkSentinel, v, ng}
	})
	if (vecp(caught) &&
		(alLen(caught) == 3) &&
		(alEq(alAt(caught, 0), xaeOkSentinel) || alEq(alAt(caught, 0), xaeRetSentinel))) {
		return alAt(caught, 1), xaeGenvWithArenaDepth(
			xaeGenvWithBarrier(xaeGenvWithChk(xaeGenvWithDepth(alAt(caught, 2), d0), c0), b0),
			a0,
		)
	} else {
		alReturnVal(caught)
	}
}

// Evaluates a with-arena body non-tail with explicit depth `d`, enforcing the 64-level nesting limit and restoring depth on exit.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalWithArenaD(args any, lenv any, genv any, d int64) (any, any) {
	ad := xaeGenvArenaDepth(genv)
	if (ad >= 64) {
		return xaeRaiseNonl("with-arena nesting depth exceeded")
	} else {
		deeper := xaeGenvWithArenaDepth(genv, alWrap((ad + 1)))
		v, ng := xaeEvalSeqD(args, lenv, deeper, d)
		return v, func() any { if alEq(ng, deeper) { return genv }; return xaeGenvWithArenaDepth(ng, ad) }()
	}
}

// Evaluates a with-arena body non-tail while enforcing the 64-level nesting limit and restoring depth on exit.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalWithArena(args any, lenv any, genv any) any {
	return xaeEvalWithArenaD(args, lenv, genv, xaeGenvDepth(genv))
}

// Binds positional call arguments to parameter names while enforcing exact arity.
func xaeBindParamsLoop(params XaeSymList, args []any, lenv XaeLenv, fnName any, nDone int64) XaeLenv {
	if (params == nil) {
		if (args == nil) {
			return lenv
		} else {
			return xaeRaiseArity(fnName, nDone, alWrap((nDone + xaeProperListLenLoop(args, 0))))
		}
	} else if (args == nil) {
		return xaeRaiseArity(fnName, alWrap((nDone + xaeProperListLenLoop(params, 0))), nDone)
	} else {
		return xaeBindParamsLoop(
			alTail(params),
			alTail(args),
			alCons(alCons(alHead(params), alHead(args)), lenv),
			fnName,
			alWrap((nDone + 1)),
		)
	}
}

// Entry helper binding a closure's formal parameters to its evaluated call arguments.
func xaeBindParams(params XaeSymList, args []any, lenv XaeLenv, fnName any) XaeLenv {
	return xaeBindParamsLoop(params, args, lenv, fnName, 0)
}

// Identifies variadic builtins (+, *, list, vec, append, string-append, cat) exempt from the 1030-arg apply cap.
func xaeLargeApplyBuiltinP(fn any) bool {
	if ((!alTruthy(functionp(fn))) || alTruthy(xaeFuturep(fn))) {
		return nil
	} else {
		desc := fn()
		if alEq(alAt(desc, 0), alSym("xae-builtin")) {
			bn := alAt(desc, 1)
			return (alEq(bn, alSym("+")) ||
				alEq(bn, alSym("*")) ||
				alEq(bn, alSym("list")) ||
				alEq(bn, alSym("vec")) ||
				alEq(bn, alSym("append")) ||
				alEq(bn, alSym("string-append")) ||
				alEq(bn, alSym("cat")))
		} else {
			panic("non-exhaustive")
		}
	}
}

// Extracts the display name of an apply target for argument-limit mismatch diagnostics.
func xaeCalleeApplyName(fn XaeCallable) string {
	desc := fn()
	if alEq(alAt(desc, 0), alSym("xae-clo")) {
		return xaeArityDisplayName(alAt(desc, 5))
	} else if alEq(alAt(desc, 0), alSym("xae-raw-ctor")) {
		return xaeArityDisplayName(alAt(desc, 6))
	} else {
		return "function"
	}
}

// Raises the compiled-runtime-parity error when apply exceeds 1030 arguments on a non-exempt callable.
func xaeRaiseApplyLimit(fn any) any {
	if ((!alTruthy(functionp(fn))) || alTruthy(xaeFuturep(fn))) {
		return xaeRaise("Not callable")
	} else {
		return xaeRaise(alCat("Arity mismatch: apply of ", xaeCalleeApplyName(fn), " with more than 1030 arguments exceeds the apply argument limit of 1030 (only +, *, list, vec, append and string-append accept longer lists)"))
	}
}

// Validates the final apply list argument is proper, checking the 1030-arg cap lazily only if length reaches 1031.
func xaeWalkApplyTail(cur any, cnt int64, fn any) any {
	if (cur == nil) {
		return cnt
	} else if pairp(cur) {
		ncnt := alWrap((cnt + 1))
		if (ncnt == 1031) {
			if alTruthy(xaeLargeApplyBuiltinP(fn)) {
				return xaeWalkApplyTailUnbounded(alTail(cur), ncnt)
			} else {
				return xaeRaiseApplyLimit(fn)
			}
		} else {
			return xaeWalkApplyTail(alTail(cur), ncnt, fn)
		}
	} else {
		return xaeRaise(alCat("apply expects a proper list as its last argument, got ", xaeTypeName(cur)))
	}
}

// Validates properness of an apply tail list beyond 1030 args for exempt variadic builtins.
func xaeWalkApplyTailUnbounded(cur any, cnt int64) any {
	if (cur == nil) {
		return cnt
	} else if pairp(cur) {
		return xaeWalkApplyTailUnbounded(alTail(cur), alWrap((cnt + 1)))
	} else {
		return xaeRaise(alCat("apply expects a proper list as its last argument, got ", xaeTypeName(cur)))
	}
}

// Flattens apply's prefix arguments with its validated final list, fast-pathing 0 and 1 prefix args.
func xaeFlattenApplyArgs(fn any, xs any, acc any, npfx int64) any {
	if (alTail(xs) == nil) {
		lastL := alHead(xs)
		_chk0 := func() any { if ((npfx > 1030) && (!alTruthy(xaeLargeApplyBuiltinP(fn)))) { return xaeRaiseApplyLimit(fn) }; return nil }()
		_tot := func() any { if (npfx > 1030) { return xaeWalkApplyTailUnbounded(lastL, npfx) }; return xaeWalkApplyTail(lastL, npfx, fn) }()
		if (acc == nil) {
			return lastL
		} else if (alTail(acc) == nil) {
			return alCons(alHead(acc), lastL)
		} else {
			return xaeRevAppend(acc, lastL)
		}
	} else {
		return xaeFlattenApplyArgs(fn, alTail(xs), alCons(alHead(xs), acc), alWrap((npfx + 1)))
	}
}

// Evaluates requires or ensures contract predicates under --check-contracts, raising on any falsy clause.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeCheckContractList(exprs any, lenv any, genv any, kind any, cname any) (any, any) {
	if (exprs == nil) {
		return true, genv
	} else {
		e := alHead(exprs)
		v, ng := xaeEvalNt(e, lenv, genv)
		if alTruthy(v) {
			return xaeCheckContractList(alTail(exprs), lenv, ng, kind, cname)
		} else {
			return xaeRaise(alCat("Contract violation (", kind, ") in ", cname, ": ", xaeFormatSexp(e)))
		}
	}
}

// Evaluates decreases termination measures under --check-contracts, requiring non-negative integer values.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeCheckDecreasesList(exprs any, lenv any, genv any, cname any) (any, any) {
	if (exprs == nil) {
		return true, genv
	} else {
		e := alHead(exprs)
		v, ng := xaeEvalNt(e, lenv, genv)
		if (numberp(v) && (v >= 0)) {
			return xaeCheckDecreasesList(alTail(exprs), lenv, ng, cname)
		} else {
			return xaeRaise(alCat("Contract violation (decreases) in ", cname, ": ", xaeFormatSexp(e)))
		}
	}
}

// Fast-path parameter binder for 0, 1, 2, and 3 positional args before falling back to xae-bind-params-loop.
func xaeBindParamsFast(params XaeSymList, args []any, lenv XaeLenv, fnName any) XaeLenv {
	if (params == nil) {
		if (args == nil) {
			return lenv
		} else {
			return xaeBindParamsLoop(params, args, lenv, fnName, 0)
		}
	} else if (args == nil) {
		return xaeBindParamsLoop(params, args, lenv, fnName, 0)
	} else if (alTail(params) == nil) {
		if (alTail(args) == nil) {
			return alCons(alCons(alHead(params), alHead(args)), lenv)
		} else {
			return xaeBindParamsLoop(params, args, lenv, fnName, 0)
		}
	} else if (alTail(args) == nil) {
		return xaeBindParamsLoop(params, args, lenv, fnName, 0)
	} else if (alTail(alTail(params)) == nil) {
		if (alTail(alTail(args)) == nil) {
			return alCons(alCons(alHead(alTail(params)), alHead(alTail(args))), alCons(alCons(alHead(params), alHead(args)), lenv))
		} else {
			return xaeBindParamsLoop(params, args, lenv, fnName, 0)
		}
	} else if (alTail(alTail(args)) == nil) {
		return xaeBindParamsLoop(params, args, lenv, fnName, 0)
	} else if (alTail(alTail(alTail(params))) == nil) {
		if (alTail(alTail(alTail(args))) == nil) {
			return alCons(alCons(alHead(alTail(alTail(params))), alHead(alTail(alTail(args)))), alCons(alCons(alHead(alTail(params)), alHead(alTail(args))), alCons(alCons(alHead(params), alHead(args)), lenv)))
		} else {
			return xaeBindParamsLoop(params, args, lenv, fnName, 0)
		}
	} else {
		return xaeBindParamsLoop(params, args, lenv, fnName, 0)
	}
}

// Dispatches the hottest pure builtins directly without syncing depth into genv, falling back to xae-dispatch-builtin.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeDispatchBuiltinD(bname AlSym, argVals any, genv any, d int64) any {
	__xar_case_k := bname
	switch __xar_case_k {
	case alSym("="):
		return alValues(xaeBNumEq(argVals, genv), genv)
	case alSym("-"):
		return alValues(xaeBSub(argVals, genv), genv)
	case alSym("+"):
		return alValues(xaeBAdd(argVals, genv), genv)
	case alSym("*"):
		return alValues(xaeBMul(argVals, genv), genv)
	case alSym("cons"):
		return alValues(xaeBCons(argVals, genv), genv)
	case alSym("car"):
		return alValues(xaeBCar(argVals, genv), genv)
	case alSym("cdr"):
		return alValues(xaeBCdr(argVals, genv), genv)
	case alSym("list"):
		return alValues(xaeBList(argVals, genv), genv)
	case alSym("null"):
		return alValues(xaeBNull(argVals, genv), genv)
	case alSym("not"):
		return alValues(xaeBNot(argVals, genv), genv)
	case alSym("eq"):
		return alValues(xaeBEq(argVals, genv), genv)
	case alSym("<"):
		return alValues(xaeBLt(argVals, genv), genv)
	case alSym(">"):
		return alValues(xaeBGt(argVals, genv), genv)
	case alSym("<="):
		return alValues(xaeBLe(argVals, genv), genv)
	case alSym(">="):
		return alValues(xaeBGe(argVals, genv), genv)
	case alSym("fx+"):
		return alValues(xaeBFxAdd(argVals, genv), genv)
	case alSym("fx-"):
		return alValues(xaeBFxSub(argVals, genv), genv)
	case alSym("fx*"):
		return alValues(xaeBFxMul(argVals, genv), genv)
	case alSym("fx="):
		return alValues(xaeBFxEq(argVals, genv), genv)
	case alSym("fx<"):
		return alValues(xaeBFxLt(argVals, genv), genv)
	case alSym("fx>"):
		return alValues(xaeBFxGt(argVals, genv), genv)
	case alSym("fx<="):
		return alValues(xaeBFxLe(argVals, genv), genv)
	case alSym("fx>="):
		return alValues(xaeBFxGe(argVals, genv), genv)
	case alSym("pairp"):
		return alValues(xaeBPairp(argVals, genv), genv)
	case alSym("equal"):
		return alValues(xaeBEqual(argVals, genv), genv)
	case alSym("cadr"):
		return alValues(xaeBCadr(argVals, genv), genv)
	case alSym("cddr"):
		return alValues(xaeBCddr(argVals, genv), genv)
	case alSym("mod"):
		return alValues(xaeBMod(argVals, genv), genv)
	case alSym("get"), alSym("map-get"):
		return alValues(xaeBMapGet(argVals, genv), genv)
	case alSym("put"):
		return alValues(xaeBPut(argVals, genv), genv)
	case alSym("map-put"):
		return alValues(xaeBMapPut(argVals, genv), genv)
	case alSym("numberp"):
		return alValues(xaeBNumberp(argVals, genv), genv)
	case alSym("symbolp"):
		return alValues(xaeBSymbolp(argVals, genv), genv)
	default:
		gSync := xaeSyncDepth(genv, d)
		v, ng := xaeDispatchBuiltin(bname, argVals, gSync)
		return alValues(v, xaeUnsyncDepth(genv, gSync, ng))
	}
}

// Tail-applies builtins or interpreted closures with explicit unboxed depth `d` and single descriptor lookup.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeApplyTailD(fn any, argVals any, genv any, d int64) any {
	if (!alTruthy(functionp(fn))) {
		return xaeRaise("Not callable")
	} else {
		desc := fn()
		kind := alAt(desc, 0)
		if alEq(kind, alSym("xae-clo")) {
			params := alAt(desc, 1)
			body := alAt(desc, 2)
			clenv := alAt(desc, 3)
			cgenv := alAt(desc, 4)
			cname := alAt(desc, 5)
			flags := alAt(desc, 11)
			sameEnv := alEq(xaeGenvId(cgenv), xaeGenvId(genv))
			if ((flags == 0) && alTruthy(sameEnv)) {
				return xaeEvalSeqD(body, xaeBindParamsFast(params, argVals, clenv, cname), genv, d)
			} else {
				reqs := alAt(desc, 6)
				ens := alAt(desc, 7)
				decs := alAt(desc, 8)
				ptypes := alAt(desc, 9)
				rt := alAt(desc, 10)
				useGenv := func() any {
					if alTruthy(sameEnv) {
						return genv
					} else {
						return xaeGenvWithArenaDepth(
							xaeGenvWithNestTry(
								xaeGenvWithTryDepth(
									xaeGenvWithBarrier(xaeGenvWithDepth(cgenv, d), xaeGenvBarrier(genv)),
									xaeGenvTryDepth(genv),
								),
								xaeGenvNestTry(genv),
							),
							xaeGenvArenaDepth(genv),
						)
					}
				}()
				chkCtr := xaeGenvCtr(useGenv)
				hasRt := (!((flags & 4) == 0))
				callLenv := xaeBindParamsFast(params, argVals, clenv, cname)
				if (!((flags & 2) == 0)) {
					xaeCheckPtypes(ptypes, argVals, xaeGenvStructs(useGenv), cname)
				}
				if (((chkCtr == nil) || ((flags & 1) == 0)) && alTruthy(sameEnv)) {
					if alTruthy(hasRt) {
						return xaeEvalSeqRtD(body, callLenv, useGenv, rt, cname, d)
					} else {
						return xaeEvalSeqD(body, callLenv, useGenv, d)
					}
				} else {
					gSync := xaeSyncDepth(useGenv, d)
					_rq, ng1 := func() any { if ((reqs == nil) || (chkCtr == nil)) { return alValues(true, gSync) }; return xaeCheckContractList(reqs, callLenv, gSync, "requires", cname) }()
					_dc, ng2 := func() any { if ((decs == nil) || (chkCtr == nil)) { return alValues(true, ng1) }; return xaeCheckDecreasesList(decs, callLenv, ng1, cname) }()
					if ((ens == nil) || (chkCtr == nil)) {
						if alTruthy(sameEnv) {
							ng2u := xaeUnsyncDepth(genv, gSync, ng2)
							if alTruthy(hasRt) {
								return xaeEvalSeqRtD(body, callLenv, ng2u, rt, cname, d)
							} else {
								return xaeEvalSeqD(body, callLenv, ng2u, d)
							}
						} else {
							res, _ng3 := func() any { if alTruthy(hasRt) { return xaeEvalSeqRtD(body, callLenv, ng2, rt, cname, d) }; return xaeEvalSeqD(body, callLenv, ng2, d) }()
							return alValues(res, genv)
						}
					} else {
						res, ng3 := func() any { if alTruthy(hasRt) { return xaeEvalSeqRtD(body, callLenv, ng2, rt, cname, d) }; return xaeEvalSeqD(body, callLenv, ng2, d) }()
						sres := xaeSingle(res)
						ensLenv := alCons(alCons(alSym("result"), sres), callLenv)
						_en, ng4 := xaeCheckContractList(ens, ensLenv, ng3, "ensures", cname)
						return alValues(res, func() any { if alTruthy(sameEnv) { return xaeUnsyncDepth(genv, gSync, ng4) }; return genv }())
					}
				}
			}
		} else if alEq(kind, alSym("xae-builtin")) {
			bname := alAt(desc, 1)
			if alEq(bname, alSym("funcall")) {
				if (argVals == nil) {
					return xaeRaiseArityMin("funcall", 1, 0)
				} else {
					return xaeApplyTailD(alHead(argVals), alTail(argVals), genv, d)
				}
			} else if alEq(bname, alSym("apply")) {
				if ((argVals == nil) || (alTail(argVals) == nil)) {
					return xaeRaiseArityMin("apply", 2, xaeProperListLenLoop(argVals, 0))
				} else {
					return xaeApplyTailD(
						alHead(argVals),
						xaeFlattenApplyArgs(alHead(argVals), alTail(argVals), nil, 0),
						genv,
						d,
					)
				}
			} else {
				return xaeDispatchBuiltinD(bname, argVals, genv, d)
			}
		} else if alEq(kind, alSym("xae-raw-ctor")) {
			params := alAt(desc, 1)
			tag := alAt(desc, 2)
			rkind := alAt(desc, 3)
			ptypes := alAt(desc, 4)
			cgenv := alAt(desc, 5)
			cname := alAt(desc, 6)
			sameEnv := alEq(xaeGenvId(cgenv), xaeGenvId(genv))
			smap := xaeGenvStructs(func() any { if alTruthy(sameEnv) { return genv }; return cgenv }())
			xaeBindParamsFast(params, argVals, nil, cname)
			if (!(ptypes == nil)) {
				xaeCheckPtypes(ptypes, argVals, smap, cname)
			}
			return alValues(xaeMakeRawStruct(rkind, alApply(vec, alCons(tag, argVals))), genv)
		} else {
			return xaeRaise("Not callable")
		}
	}
}

// Tail-applies builtins or interpreted closures, enforcing arity, runtime type guards, contracts, and typed TCO.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeApplyTail(fn any, argVals any, genv any) any {
	return xaeApplyTailD(fn, argVals, genv, xaeGenvDepth(genv))
}

// Matches a fixed-length (list ...) pattern element-by-element against a runtime list value.
func xaeMatchListElems(pats any, val any, lenv any, genv any) any {
	if (pats == nil) {
		if (val == nil) {
			return alCons(true, lenv)
		} else {
			return nil
		}
	} else if (!pairp(val)) {
		return nil
	} else {
		r1 := xaeMatchPat(alHead(pats), alHead(val), lenv, genv)
		if (r1 == nil) {
			return nil
		} else {
			return xaeMatchListElems(alTail(pats), alTail(val), alTail(r1), genv)
		}
	}
}

// Matches positional sub-patterns against vector or struct/ADT payload slots starting at a given index.
func xaeMatchVecElems(pats any, val any, idx any, n any, lenv any, genv any) any {
	if (idx >= n) {
		return alCons(true, lenv)
	} else {
		r1 := xaeMatchPat(alHead(pats), alAt(val, idx), lenv, genv)
		if (r1 == nil) {
			return nil
		} else {
			return xaeMatchVecElems(alTail(pats), val, alWrap((idx + 1)), n, alTail(r1), genv)
		}
	}
}

// Evaluates an (or ...) pattern left-to-right, returning bindings from the first matching alternative.
func xaeMatchOrPats(pats any, val any, lenv any, genv any) any {
	if (pats == nil) {
		return nil
	} else {
		r1 := xaeMatchPat(alHead(pats), val, lenv, genv)
		if alTruthy(r1) {
			return r1
		} else {
			return xaeMatchOrPats(alTail(pats), val, lenv, genv)
		}
	}
}

// Looks up a struct or ADT variant descriptor in the registry with case-insensitive symbol fallback.
func xaeStructLookup(s any, smap XaeSymMap) any {
	return alOr(
		alGet(smap, s),
		func() any {
			return func() any { if symbolp(s) { return alGet(smap, alSym(stringDowncase(alStr(s)))) }; return nil }()
		},
	)
}

// Tests whether a symbol names a registered ADT variant (identified by an integer variant tag).
func xaeIsAdtVariantSymP(s any, smap XaeSymMap) bool {
	if (!symbolp(s)) {
		return nil
	} else {
		st := xaeStructLookup(s, smap)
		return ((!(st == nil)) && numberp(alHead(st)))
	}
}

// Determines whether a match form targets an ADT so exhaustiveness, wildcard, and t/else rules match AOT.
func xaeIsAdtMatchP(cls any, smap XaeSymMap) bool {
	if ((cls == nil) || (!pairp(cls))) {
		return nil
	} else {
		cl := alHead(cls)
		if (!pairp(cl)) {
			return xaeIsAdtMatchP(alTail(cls), smap)
		} else {
			pat := alHead(cl)
			if (pairp(pat) && symbolp(alHead(pat))) {
				if alTruthy(xaeIsAdtVariantSymP(alHead(pat), smap)) {
					return true
				} else {
					return xaeIsAdtMatchP(alTail(cls), smap)
				}
			} else if symbolp(pat) {
				sn := stringDowncase(alStr(pat))
				if (alEqual(sn, "_") || alEqual(sn, "else") || alEqual(sn, "t") || alEqual(sn, "nil")) {
					return xaeIsAdtMatchP(alTail(cls), smap)
				} else if alTruthy(xaeIsAdtVariantSymP(pat, smap)) {
					return true
				} else {
					return xaeIsAdtMatchP(alTail(cls), smap)
				}
			} else {
				return xaeIsAdtMatchP(alTail(cls), smap)
			}
		}
	}
}

// Normalizes a bare top-level else clause head to the non-binding wildcard _ in every match and recv-match
// (top-level t only in ADT matches), like the compiler; an else nested in a pattern is an ordinary variable.
func xaeNormTopPat(pat any, isAdt any) any {
	if (symbolp(pat) && (!(pat == nil)) && alEqual(stringDowncase(alStr(pat)), "else")) {
		return alSym("_")
	} else if (alTruthy(isAdt) && alEq(pat, true)) {
		return alSym("_")
	} else {
		return pat
	}
}

// Matches a single pattern (literal, variable, wildcard, list, cons, vec, or, struct, ADT variant) against a value.
func xaeMatchPat(pat any, val any, lenv any, genv any) any {
	if (pat == nil) {
		if (val == nil) {
			return alCons(true, lenv)
		} else {
			return nil
		}
	} else if alEq(pat, true) {
		if alEq(val, true) {
			return alCons(true, lenv)
		} else {
			return nil
		}
	} else if (numberp(pat) || stringp(pat)) {
		if alEqual(val, pat) {
			return alCons(true, lenv)
		} else {
			return nil
		}
	} else if symbolp(pat) {
		if alEq(pat, alSym("_")) {
			return alCons(true, lenv)
		} else if alEq(pat, nil) {
			if (val == nil) {
				return alCons(true, lenv)
			} else {
				return nil
			}
		} else if alEq(pat, true) {
			if alEq(val, true) {
				return alCons(true, lenv)
			} else {
				return nil
			}
		} else {
			st := xaeStructLookup(pat, xaeGenvStructs(genv))
			if ((!(st == nil)) && numberp(alHead(st))) {
				vtag := alHead(st)
				nf := alTail(st)
				if (!(nf == 0)) {
					return xaeRaise(alCat("match: wrong arity for variant ", alStr(pat)))
				} else if (vecp(val) &&
					(!alTruthy(xaeRawStructP(val))) &&
					(alLen(val) == 1) &&
					numberp(alAt(val, 0)) &&
					(alAt(val, 0) == vtag)) {
					return alCons(true, lenv)
				} else {
					return nil
				}
			} else {
				return alCons(true, alCons(alCons(pat, val), lenv))
			}
		}
	} else if (!pairp(pat)) {
		if alTruthy(xaeEqual(val, pat)) {
			return alCons(true, lenv)
		} else {
			return nil
		}
	} else {
		hd := alHead(pat)
		pargs := alTail(pat)
		if (!symbolp(hd)) {
			return xaeRaise("match: invalid pattern")
		} else if alEq(hd, alSym("quote")) {
			if (pairp(pargs) && alTruthy(xaeEqual(val, alHead(pargs)))) {
				return alCons(true, lenv)
			} else {
				return nil
			}
		} else if alEq(hd, alSym("__xa_vec_lit")) {
			if alTruthy(xaeEqual(val, alApply(vec, pargs))) {
				return alCons(true, lenv)
			} else {
				return nil
			}
		} else if alEq(hd, alSym("list")) {
			return xaeMatchListElems(pargs, val, lenv, genv)
		} else if alEq(hd, alSym("cons")) {
			if (!(pairp(pargs) && pairp(alTail(pargs)) && (alTail(alTail(pargs)) == nil))) {
				return xaeRaise("match: cons pattern expects 2 args")
			} else if (!pairp(val)) {
				return nil
			} else {
				r1 := xaeMatchPat(alHead(pargs), alHead(val), lenv, genv)
				if (r1 == nil) {
					return nil
				} else {
					return xaeMatchPat(alHead(alTail(pargs)), alTail(val), alTail(r1), genv)
				}
			}
		} else if alEq(hd, alSym("vec")) {
			k := xaeProperListLenLoop(pargs, 0)
			if vecp(val) {
				iv := xaeVecUnwrap(val)
				if (alLen(iv) == k) {
					return xaeMatchVecElems(pargs, iv, 0, k, lenv, genv)
				} else {
					return nil
				}
			} else {
				return nil
			}
		} else if alEq(hd, alSym("or")) {
			return xaeMatchOrPats(pargs, val, lenv, genv)
		} else {
			st := xaeStructLookup(hd, xaeGenvStructs(genv))
			if (st == nil) {
				return xaeRaise(alCat("match: unknown pattern head: ", alStr(hd)))
			} else {
				tag := alHead(st)
				nf := alTail(st)
				np := xaeProperListLenLoop(pargs, 0)
				if (!(np == nf)) {
					return xaeRaise(alCat("match: wrong arity for struct ", alStr(hd)))
				} else if vecp(val) {
					if symbolp(tag) {
						iv := xaeVecUnwrap(val)
						if ((alLen(iv) == alWrap((nf + 1))) && alEq(alAt(iv, 0), tag)) {
							return xaeMatchVecElems(pargs, iv, 1, alWrap((nf + 1)), lenv, genv)
						} else {
							return nil
						}
					} else if ((!alTruthy(xaeRawStructP(val))) &&
						(alLen(val) == alWrap((nf + 1))) &&
						alEqual(alAt(val, 0), tag)) {
						return xaeMatchVecElems(pargs, val, 1, alWrap((nf + 1)), lenv, genv)
					} else {
						return nil
					}
				} else {
					return nil
				}
			}
		}
	}
}

// Checks a sequence of sub-patterns for duplicate bound variable names.
func xaePatCheckDupsList(pats any, genv any, seen any) any {
	if (pats == nil) {
		return seen
	} else if (!pairp(pats)) {
		return xaeRaise("match: invalid pattern list")
	} else {
		return xaePatCheckDupsList(alTail(pats), genv, xaePatCheckDups(alHead(pats), genv, seen))
	}
}

// Checks duplicate variables within each (or ...) alternative against the shared outer seen set.
func xaePatCheckDupsOr(pats any, genv any, baseSeen any, mergedSeen any) any {
	if (pats == nil) {
		return mergedSeen
	} else if (!pairp(pats)) {
		return xaeRaise("match: invalid or pattern")
	} else {
		bseen := xaePatCheckDups(alHead(pats), genv, baseSeen)
		return xaePatCheckDupsOr(alTail(pats), genv, baseSeen, mapMerge(mergedSeen, bseen))
	}
}

// Rejects duplicate pattern variable bindings within a match arm for compiler parity.
func xaePatCheckDups(pat any, genv any, seen any) any {
	if ((pat == nil) || alEq(pat, true) || numberp(pat) || stringp(pat)) {
		return seen
	} else if symbolp(pat) {
		if (alEq(pat, alSym("_")) || alEq(pat, nil) || alEq(pat, true)) {
			return seen
		} else {
			st := xaeStructLookup(pat, xaeGenvStructs(genv))
			if ((!(st == nil)) && numberp(alHead(st))) {
				return seen
			} else if alHas(seen, pat) {
				return xaeRaise(alCat("Match error: duplicate pattern variable ", alStr(pat)))
			} else {
				return alPut(seen, pat, true)
			}
		}
	} else if (!pairp(pat)) {
		return seen
	} else {
		hd := alHead(pat)
		pargs := alTail(pat)
		if (!symbolp(hd)) {
			return xaeRaise("match: invalid pattern")
		} else if (alEq(hd, alSym("quote")) || alEq(hd, alSym("__xa_vec_lit"))) {
			if alTruthy(xaeProperListP(pargs)) {
				return seen
			} else {
				return xaeRaise("match: invalid pattern list")
			}
		} else if alEq(hd, alSym("or")) {
			return xaePatCheckDupsOr(pargs, genv, seen, seen)
		} else {
			return xaePatCheckDupsList(pargs, genv, seen)
		}
	}
}

// Collects the variables one or-pattern alternative binds (a nested or-pattern contributes its first
// alternative), mirroring the compiler's binder-consistency rule.
func xaePatOrVars(pat any, genv any, acc any) any {
	if ((pat == nil) || alEq(pat, true) || numberp(pat) || stringp(pat)) {
		return acc
	} else if symbolp(pat) {
		if (alEq(pat, alSym("_")) || alEq(pat, nil) || alEq(pat, true)) {
			return acc
		} else {
			st := xaeStructLookup(pat, xaeGenvStructs(genv))
			if ((!(st == nil)) && numberp(alHead(st))) {
				return acc
			} else {
				return alPut(acc, pat, true)
			}
		}
	} else if ((!pairp(pat)) || (!symbolp(alHead(pat)))) {
		return acc
	} else if (alEq(alHead(pat), alSym("quote")) || alEq(alHead(pat), alSym("__xa_vec_lit"))) {
		return acc
	} else if alEq(alHead(pat), alSym("or")) {
		if pairp(alTail(pat)) {
			return xaePatOrVars(alHead(alTail(pat)), genv, acc)
		} else {
			return acc
		}
	} else {
		return xaePatOrVarsList(alTail(pat), genv, acc)
	}
}

// Folds xae-pat-or-vars over the sub-patterns of a compound pattern.
func xaePatOrVarsList(pats any, genv any, acc any) any {
	if pairp(pats) {
		return xaePatOrVarsList(alTail(pats), genv, xaePatOrVars(alHead(pats), genv, acc))
	} else {
		return acc
	}
}

// Tests whether every key of a variable list is present in a variable map.
func xaeVarKeysInP(ks any, m any) any {
	if (ks == nil) {
		return true
	} else if alHas(m, alHead(ks)) {
		return xaeVarKeysInP(alTail(ks), m)
	} else {
		return nil
	}
}

// Rejects an or-pattern alternative whose bound variables differ from the first alternative's.
func xaePatCheckOrAlts(alts any, genv any, ref any) any {
	if (alts == nil) {
		return true
	} else {
		vs := xaePatOrVars(alHead(alts), genv, map[any]any{})
		if ((alLen(vs) == alLen(ref)) && alTruthy(xaeVarKeysInP(mapKeys(vs), ref))) {
			return xaePatCheckOrAlts(alTail(alts), genv, ref)
		} else {
			return xaeRaise("Match error: or-pattern alternatives must bind identical variables")
		}
	}
}

// Validates every or-pattern nested anywhere in a match pattern (non-empty proper list, identical binders),
// raising the compiler's diagnostics.
func xaePatCheckOrs(pat any, genv any) any {
	if ((!pairp(pat)) || (!symbolp(alHead(pat)))) {
		return true
	} else if (alEq(alHead(pat), alSym("quote")) || alEq(alHead(pat), alSym("__xa_vec_lit"))) {
		return true
	} else {
		if alEq(alHead(pat), alSym("or")) {
			if ((alTail(pat) == nil) || (xaeProperListLenLoop(alTail(pat), 0) < 0)) {
				xaeRaise("Match error: invalid or-pattern")
			} else {
				xaePatCheckOrAlts(
					alTail(alTail(pat)),
					genv,
					xaePatOrVars(alHead(alTail(pat)), genv, map[any]any{}),
				)
			}
		} else {
			_ = true
		}
		return xaePatCheckOrsList(alTail(pat), genv)
	}
}

// Applies xae-pat-check-ors to each sub-pattern of a compound pattern.
func xaePatCheckOrsList(pats any, genv any) any {
	if pairp(pats) {
		xaePatCheckOrs(alHead(pats), genv)
		return xaePatCheckOrsList(alTail(pats), genv)
	} else {
		return true
	}
}

// Parses a match clause into #(pat has-guard guard-expr body-forms), validating optional :when guards.
func xaeSplitMatchClause(cl any) any {
	if ((!pairp(cl)) || (xaeProperListLenLoop(cl, 0) < 0)) {
		return xaeRaise("Match error: invalid match clause")
	} else {
		pat := alHead(cl)
		crest := alTail(cl)
		if (pairp(crest) &&
			symbolp(alHead(crest)) &&
			alEqual(stringDowncase(alStr(alHead(crest))), ":when")) {
			if (!pairp(alTail(crest))) {
				return xaeRaise("Match error: :when expects guard expression")
			} else if (!pairp(alTail(alTail(crest)))) {
				return xaeRaise("Match error: missing body after :when guard")
			} else {
				return []any{pat, true, alHead(alTail(crest)), alTail(alTail(crest))}
			}
		} else {
			return []any{pat, nil, true, crest}
		}
	}
}

// Validates all match arms up front for syntax, duplicate binders, and unreachable arms after ADT wildcards.
func xaeValidateMatchClauses(cls any, genv any, isAdt any) any {
	if (cls == nil) {
		return true
	} else if (!pairp(cls)) {
		return xaeRaise("Malformed match clauses")
	} else {
		sc := xaeSplitMatchClause(alHead(cls))
		pat := alAt(sc, 0)
		npat := xaeNormTopPat(pat, isAdt)
		xaePatCheckDups(npat, genv, map[any]any{})
		xaePatCheckOrs(npat, genv)
		if (alTruthy(isAdt) && (!(alTruthy(alAt(sc, 1)))) && alEq(npat, alSym("_")) && pairp(alTail(cls))) {
			return xaeRaise("Match error: unreachable arm after wildcard")
		} else {
			return xaeValidateMatchClauses(alTail(cls), genv, isAdt)
		}
	}
}

// Evaluates match arms in order with explicit unboxed depth `d`, preserving tail-call optimization for arm bodies.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalMatchClausesD(scrut any, cls any, lenv any, genv any, isAdt any, d int64) any {
	if (cls == nil) {
		if alTruthy(isAdt) {
			return xaeRaise("Match failure")
		} else {
			return alValues(nil, genv)
		}
	} else if (!pairp(cls)) {
		return xaeRaise("Malformed match clauses")
	} else {
		sc := xaeSplitMatchClause(alHead(cls))
		pat := alAt(sc, 0)
		hasg := alAt(sc, 1)
		guard := alAt(sc, 2)
		body := alAt(sc, 3)
		res := xaeMatchPat(xaeNormTopPat(pat, isAdt), scrut, lenv, genv)
		if (res == nil) {
			return xaeEvalMatchClausesD(scrut, alTail(cls), lenv, genv, isAdt, d)
		} else if (!alTruthy(hasg)) {
			if (body == nil) {
				return alValues(nil, genv)
			} else {
				return xaeEvalSeqD(body, alTail(res), genv, d)
			}
		} else {
			gv, ng := xaeEvalNtD(guard, alTail(res), genv, d)
			if alTruthy(gv) {
				if (body == nil) {
					return alValues(nil, ng)
				} else {
					return xaeEvalSeqD(body, alTail(res), ng, d)
				}
			} else {
				return xaeEvalMatchClausesD(scrut, alTail(cls), lenv, ng, isAdt, d)
			}
		}
	}
}

// Evaluates match arms in order with optional :when guards, raising Match failure on unmatched ADT scrutinees.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalMatchClauses(scrut any, cls any, lenv any, genv any, isAdt any) any {
	return xaeEvalMatchClausesD(scrut, cls, lenv, genv, isAdt, xaeGenvDepth(genv))
}

// Recognizes built-in Alien type names and reserved keywords that cannot be used as generic type parameters.
func xaeKnownTypeSymP(sym any) any {
	if (!symbolp(sym)) {
		return nil
	} else {
		s := stringDowncase(alStr(sym))
		return (alEqual(s, "i64") ||
			alEqual(s, "int") ||
			alEqual(s, "fixnum") ||
			alEqual(s, "f64") ||
			alEqual(s, "float") ||
			alEqual(s, "bool") ||
			alEqual(s, "boolean") ||
			alEqual(s, "str") ||
			alEqual(s, "string") ||
			alEqual(s, "sym") ||
			alEqual(s, "symbol") ||
			alEqual(s, "slice") ||
			alEqual(s, "f64-vec") ||
			alEqual(s, "i64-vec") ||
			alEqual(s, "f32-vec") ||
			alEqual(s, "i32-vec") ||
			alEqual(s, "u8-vec") ||
			alEqual(s, "vec") ||
			alEqual(s, "vector") ||
			alEqual(s, "pvec") ||
			alEqual(s, "map") ||
			alEqual(s, "pid") ||
			alEqual(s, "any") ||
			alEqual(s, "t") ||
			alEqual(s, "nil") ||
			alEqual(s, "_") ||
			alEqual(s, "list") ||
			alEqual(s, "pair") ||
			alEqual(s, "fn") ||
			alEqual(s, "function") ||
			alEqual(s, "values") ||
			alEqual(s, "future") ||
			alEqual(s, "tuple") ||
			alEqual(s, "?") ||
			alEqual(s, "struct") ||
			alEqual(s, "data") ||
			alEqual(s, "type") ||
			alEqual(s, "module") ||
			alEqual(s, "import"))
	}
}

// Recognizes built-in atomic type names valid bare in type positions (excluding declaration keywords and non-atomic ctors).
func xaeAtomicTypeSymP(sym any) any {
	if (!symbolp(sym)) {
		return nil
	} else {
		s := stringDowncase(alStr(sym))
		return (alEqual(s, "i64") ||
			alEqual(s, "int") ||
			alEqual(s, "fixnum") ||
			alEqual(s, "f64") ||
			alEqual(s, "float") ||
			alEqual(s, "bool") ||
			alEqual(s, "boolean") ||
			alEqual(s, "str") ||
			alEqual(s, "string") ||
			alEqual(s, "sym") ||
			alEqual(s, "symbol") ||
			alEqual(s, "slice") ||
			alEqual(s, "f64-vec") ||
			alEqual(s, "i64-vec") ||
			alEqual(s, "f32-vec") ||
			alEqual(s, "i32-vec") ||
			alEqual(s, "u8-vec") ||
			alEqual(s, "vec") ||
			alEqual(s, "vector") ||
			alEqual(s, "pvec") ||
			alEqual(s, "map") ||
			alEqual(s, "pid") ||
			alEqual(s, "any") ||
			alEqual(s, "t") ||
			alEqual(s, "nil") ||
			alEqual(s, "_") ||
			alEqual(s, "list") ||
			alEqual(s, "pair") ||
			alEqual(s, "fn") ||
			alEqual(s, "function") ||
			alEqual(s, "future"))
	}
}

// Lists the container base types eligible for ! uniqueness/FBIP annotations.
func xaeTypeFbipBaseP(s any) any {
	return (alEqual(s, "vec") ||
		alEqual(s, "map") ||
		alEqual(s, "i64-vec") ||
		alEqual(s, "f64-vec") ||
		alEqual(s, "f32-vec") ||
		alEqual(s, "i32-vec") ||
		alEqual(s, "u8-vec"))
}

// Tests whether a symbol starts with '!' (used for capability and uniqueness type annotations).
func xaeSymBangP(x any) any {
	return alAnd(
		symbolp(x),
		func() any {
			return func() any {
				s := alStr(x)
				return ((alLen(s) > 0) && (alAt(s, 0) == 33))
			}()
		},
	)
}

// Checks whether a surface type expression carries a top-level !-prefixed uniqueness annotation.
func xaeTypeHasTopBangP(texpr any) bool {
	return alOr(
		xaeSymBangP(texpr),
		func() any {
			return alAnd(pairp(texpr), func() any { return xaeSymBangP(alHead(texpr)) })
		},
	)
}

// Checks whether a symbol has the syntactic shape of a single !cap/!e/!pure effect atom (length >= 2).
func xaeFnEffSymShapeP(x any) bool {
	return alAnd(
		symbolp(x),
		func() any {
			return func() any {
				s := alStr(x)
				return ((alLen(s) >= 2) && (alAt(s, 0) == 33))
			}()
		},
	)
}

// Checks whether a non-empty list is a proper list of !-prefixed effect symbols.
func xaeFnEffListShapeP(xs any) bool {
	if (xs == nil) {
		return true
	} else if (pairp(xs) && alTruthy(xaeFnEffSymShapeP(alHead(xs)))) {
		return xaeFnEffListShapeP(alTail(xs))
	} else {
		return nil
	}
}

// Checks whether an optional third argument to (fn (A ...) R eff) has valid effect clause syntax.
func xaeFnEffShapeP(eff any) bool {
	if (eff == nil) {
		return true
	} else if alTruthy(xaeFnEffSymShapeP(eff)) {
		return true
	} else if pairp(eff) {
		return xaeFnEffListShapeP(eff)
	} else {
		return nil
	}
}

// Raises a Type error when a (fn (A ...) R eff) effect clause fails basic syntactic shape validation.
func xaeValidateFnEffShape(eff any) any {
	if alTruthy(xaeFnEffShapeP(eff)) {
		return true
	} else {
		return xaeRaise(alCat("Type error: invalid fn effect specifier ", xaeFormatSexp(eff)))
	}
}

// Validates every effect symbol inside a (fn (A ...) R (!cap1 !e ...)) effect list against builtin caps and effset.
func xaeValidateFnEffList(xs any, effset any) any {
	if (xs == nil) {
		return true
	} else if (!pairp(xs)) {
		return xaeRaise("Type error: invalid fn effect list")
	} else {
		c := alHead(xs)
		if (!alTruthy(xaeFnEffSymShapeP(c))) {
			return xaeRaise(alCat("Type error: invalid fn effect specifier ", xaeFormatSexp(c)))
		} else {
			low := stringDowncase(alStr(c))
			base := alSub(low, 1, alLen(low))
			if (alTruthy(xaeCapNameValidP(base)) || alHas(effset, low)) {
				return xaeValidateFnEffList(alTail(xs), effset)
			} else {
				return xaeRaise(alCat("Type error: unknown effect ", low))
			}
		}
	}
}

// Validates a (fn (A ...) R eff) effect clause: (), !pure, a single !cap/declared !e, or a proper list of !cap/declared !e.
func xaeValidateFnEff(eff any, effset any) any {
	if (eff == nil) {
		return true
	} else if symbolp(eff) {
		if (!alTruthy(xaeFnEffSymShapeP(eff))) {
			return xaeRaise(alCat("Type error: invalid fn effect specifier ", xaeFormatSexp(eff)))
		} else {
			low := stringDowncase(alStr(eff))
			base := alSub(low, 1, alLen(low))
			if (alEqual(base, "pure") || alTruthy(xaeCapNameValidP(base)) || alHas(effset, low)) {
				return true
			} else {
				return xaeRaise(alCat("Type error: unknown effect ", low))
			}
		}
	} else if pairp(eff) {
		return xaeValidateFnEffList(eff, effset)
	} else {
		return xaeRaise(alCat("Type error: invalid fn effect specifier ", xaeFormatSexp(eff)))
	}
}

// Validates a !-prefixed uniqueness type annotation and returns its lowercase base container name.
func xaeCheckBangType(typ any) any {
	s := func() any { if stringp(typ) { return typ }; return alStr(typ) }()
	base := func() any { if (alLen(s) > 1) { return stringDowncase(alSub(s, 1, alLen(s))) }; return "" }()
	if alTruthy(xaeTypeFbipBaseP(base)) {
		return base
	} else {
		return xaeRaise("Uniqueness annotation ! only supported on vec/map/i64-vec/f64-vec/f32-vec/i32-vec/u8-vec")
	}
}

// Validates every type expression element in a proper type argument list with the given allow-bang policy.
func xaeValidateTypeExprList(xs any, allowBang any) any {
	if (xs == nil) {
		return true
	} else if pairp(xs) {
		xaeValidateTypeExprBangsIn(alHead(xs), allowBang)
		return xaeValidateTypeExprList(alTail(xs), allowBang)
	} else {
		return xaeRaise("Type error: malformed type argument list")
	}
}

// Validates !-uniqueness annotations (disallowing nested !), container arities, and non-type/reserved/wildcard args inside type expressions.
func xaeValidateTypeExprBangsIn(texpr any, allowBang any) any {
	if (texpr == nil) {
		if alTruthy(allowBang) {
			return true
		} else {
			return xaeRaise("Type error: invalid type argument nil")
		}
	} else if symbolp(texpr) {
		s := stringDowncase(alStr(texpr))
		if alTruthy(xaeSymBangP(texpr)) {
			if alTruthy(allowBang) {
				xaeCheckBangType(texpr)
				return true
			} else {
				return xaeRaise("Type error: uniqueness annotation ! is only allowed at top level")
			}
		} else if (alEqual(s, "?") || alEqual(s, "tuple")) {
			return xaeRaise(alCat("Type error: invalid type expression ", s))
		} else if (!alTruthy(allowBang)) {
			if (alEqual(s, "values") ||
				alEqual(s, "struct") ||
				alEqual(s, "data") ||
				alEqual(s, "type") ||
				alEqual(s, "module") ||
				alEqual(s, "import") ||
				alEqual(s, "_") ||
				alEqual(s, "nil") ||
				alEqual(s, "t")) {
				return xaeRaise(alCat("Type error: invalid type argument ", s))
			} else {
				return true
			}
		} else {
			return true
		}
	} else if pairp(texpr) {
		if (symbolp(alHead(texpr)) && (!(alHead(texpr) == nil)) && (xaeProperListLenLoop(texpr, 0) >= 0)) {
			hd := alHead(texpr)
			args := alTail(texpr)
			isb := xaeSymBangP(hd)
			s := func() any { if alTruthy(isb) { return xaeCheckBangType(hd) }; return stringDowncase(alStr(hd)) }()
			n := xaeProperListLenLoop(args, 0)
			if (alTruthy(isb) && (!alTruthy(allowBang))) {
				return xaeRaise("Type error: uniqueness annotation ! is only allowed at top level")
			} else if (alTruthy(isb) && alEqual(s, "vec")) {
				if (!(n == 1)) {
					return xaeRaise("Type error: !vec expects 1 type argument")
				} else {
					return xaeValidateTypeExprList(args, nil)
				}
			} else if (alTruthy(isb) && alEqual(s, "map")) {
				if (!(n == 2)) {
					return xaeRaise("Type error: !map expects 2 type arguments")
				} else {
					return xaeValidateTypeExprList(args, nil)
				}
			} else if alTruthy(isb) {
				return xaeRaise(alCat("Type error: uniqueness annotation !", s, " cannot be parameterized"))
			} else if (alEqual(s, "vec") ||
				alEqual(s, "list") ||
				alEqual(s, "pvec") ||
				alEqual(s, "?") ||
				alEqual(s, "future")) {
				if (!(n == 1)) {
					return xaeRaise(alCat("Type error: ", s, " expects 1 type argument"))
				} else {
					return xaeValidateTypeExprList(args, nil)
				}
			} else if (alEqual(s, "map") || alEqual(s, "pair")) {
				if (!(n == 2)) {
					return xaeRaise(alCat("Type error: ", s, " expects 2 type arguments"))
				} else {
					return xaeValidateTypeExprList(args, nil)
				}
			} else if (alEqual(s, "values") || alEqual(s, "tuple")) {
				if (n < 1) {
					return xaeRaise(alCat("Type error: ", s, " expects at least 1 type argument"))
				} else {
					return xaeValidateTypeExprList(args, nil)
				}
			} else if alEqual(s, "struct") {
				if ((!(n == 1)) || (!symbolp(alHead(args))) || (alHead(args) == nil)) {
					return xaeRaise("Type error: invalid struct type specifier")
				} else {
					return true
				}
			} else if (alEqual(s, "fn") || alEqual(s, "function")) {
				if (((!(n == 2)) && (!(n == 3))) || (xaeProperListLenLoop(alHead(args), 0) < 0)) {
					return xaeRaise(alCat("Type error: invalid ", s, " type specifier"))
				} else {
					xaeValidateTypeExprList(alHead(args), nil)
					xaeValidateTypeExprBangsIn(alHead(alTail(args)), nil)
					if (n == 3) {
						return xaeValidateFnEffShape(nth(2, args))
					} else {
						return true
					}
				}
			} else {
				return xaeValidateTypeExprList(args, nil)
			}
		} else {
			return xaeRaise(alCat("Type error: invalid type expression ", xaeFormatSexp(texpr)))
		}
	} else {
		if alTruthy(allowBang) {
			return xaeRaise(alCat("Type error: invalid type expression ", xaeFormatSexp(texpr)))
		} else {
			return xaeRaise(alCat("Type error: invalid type argument ", xaeFormatSexp(texpr)))
		}
	}
}

// Top-level entry validating !-uniqueness annotations and container type arguments inside a type expression.
func xaeValidateTypeExprBangs(texpr any) any {
	return xaeValidateTypeExprBangsIn(texpr, true)
}

// Recognizes built-in parameterized type constructors (vec, pvec, list, map, pair, values, fn, function, struct, ?, tuple, future).
func xaeBuiltinTypeCtorP(s any) any {
	return (alEqual(s, "vec") ||
		alEqual(s, "pvec") ||
		alEqual(s, "list") ||
		alEqual(s, "map") ||
		alEqual(s, "pair") ||
		alEqual(s, "values") ||
		alEqual(s, "fn") ||
		alEqual(s, "function") ||
		alEqual(s, "struct") ||
		alEqual(s, "?") ||
		alEqual(s, "tuple") ||
		alEqual(s, "future"))
}

// Validates and lowercases generic type parameters for struct/data/type headers, rejecting reserved names, slashes, !-prefixes, and duplicates.
func xaeParseTparamsLoop(ps any, nstr any, seen any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		p := alHead(ps)
		if (!symbolp(p)) {
			return xaeRaise(alCat("Type error: invalid type parameter ", alStr(p), " in ", nstr))
		} else {
			raw := alStr(p)
			low := stringDowncase(raw)
			if ((alLen(raw) == 0) ||
				(alAt(raw, 0) == 33) ||
				(stringFind(raw, "/", 0) >= 0) ||
				alTruthy(xaeKnownTypeSymP(p))) {
				return xaeRaise(alCat("Type error: invalid type parameter ", raw, " in ", nstr))
			} else if alHas(seen, low) {
				return xaeRaise(alCat("Type error: duplicate type parameter ", low, " in ", nstr))
			} else {
				return xaeParseTparamsLoop(alTail(ps), nstr, alPut(seen, low, true), alCons(low, acc))
			}
		}
	}
}

// Validates generic type parameters and !-prefixed effect parameters in a def/defun header, returning (values tparams eparams).
func xaeParseFnTparamsLoop(ps any, nstr any, seen any, tpacc any, epacc any) (any, any) {
	if (ps == nil) {
		return reverse(tpacc), reverse(epacc)
	} else {
		p := alHead(ps)
		if (!symbolp(p)) {
			return xaeRaise(alCat("Type error: invalid type parameter ", alStr(p), " in ", nstr))
		} else {
			raw := alStr(p)
			low := stringDowncase(raw)
			if ((alLen(raw) == 0) || (stringFind(raw, "/", 0) >= 0)) {
				return xaeRaise(alCat("Type error: invalid type parameter ", raw, " in ", nstr))
			} else if (alAt(raw, 0) == 33) {
				base := func() any { if (alLen(low) > 1) { return alSub(low, 1, alLen(low)) }; return "" }()
				if ((alLen(base) == 0) ||
					alEqual(base, "pure") ||
					alTruthy(xaeCapNameValidP(base)) ||
					alTruthy(xaeTypeFbipBaseP(base))) {
					return xaeRaise(alCat("Type error: invalid effect parameter ", raw, " in ", nstr))
				} else if alHas(seen, low) {
					return xaeRaise(alCat("Type error: duplicate effect parameter ", low, " in ", nstr))
				} else {
					return xaeParseFnTparamsLoop(alTail(ps), nstr, alPut(seen, low, true), tpacc, alCons(low, epacc))
				}
			} else if alTruthy(xaeKnownTypeSymP(p)) {
				return xaeRaise(alCat("Type error: invalid type parameter ", raw, " in ", nstr))
			} else if alHas(seen, low) {
				return xaeRaise(alCat("Type error: duplicate type parameter ", low, " in ", nstr))
			} else {
				return xaeParseFnTparamsLoop(alTail(ps), nstr, alPut(seen, low, true), alCons(low, tpacc), epacc)
			}
		}
	}
}

// Parses a struct or data type header (bare name or generic (Name T ...)) into #(name arity tparams).
func xaeParseTypeHdr(hdr any, errpfx any) any {
	if (symbolp(hdr) && (!(hdr == nil))) {
		return []any{stringDowncase(alStr(hdr)), 0, nil}
	} else if (pairp(hdr) &&
		(xaeProperListLenLoop(hdr, 0) >= 0) &&
		symbolp(alHead(hdr)) &&
		(!(alHead(hdr) == nil))) {
		nstr := stringDowncase(alStr(alHead(hdr)))
		if (!pairp(alTail(hdr))) {
			return xaeRaise(alCat("Type error: generic ", nstr, " expects at least 1 type parameter"))
		} else {
			tps := xaeParseTparamsLoop(alTail(hdr), nstr, map[any]any{}, nil)
			return []any{nstr, xaeProperListLenLoop(tps, 0), tps}
		}
	} else {
		return xaeRaise(alCat(errpfx, ": expected type name"))
	}
}

// Extracts the function or type name symbol from a plain symbol or generic (Name T ...) header, or nil if invalid.
func xaeDefHdrName(hdr any) any {
	if (symbolp(hdr) && (!(hdr == nil))) {
		return hdr
	} else if (pairp(hdr) && symbolp(alHead(hdr)) && (!(alHead(hdr) == nil))) {
		return alHead(hdr)
	} else {
		return nil
	}
}

// Parses a def/def-/defun/defun-local header (name or (name tp1 ... !e ...)) into #(name-sym tparams tpset eparams effset).
func xaeParseFnHdr(hdr any) any {
	if (symbolp(hdr) && (!(hdr == nil))) {
		return []any{hdr, nil, map[any]any{}, nil, map[any]any{}}
	} else if pairp(hdr) {
		if (xaeProperListLenLoop(hdr, 0) < 0) {
			return xaeRaise("Type error: malformed generic function header")
		} else if ((!symbolp(alHead(hdr))) || (alHead(hdr) == nil)) {
			return xaeRaise("Type error: invalid generic function header")
		} else if (!pairp(alTail(hdr))) {
			return xaeRaise(alCat("Type error: generic ", stringDowncase(alStr(alHead(hdr))), " expects at least 1 type parameter"))
		} else {
			nstr := stringDowncase(alStr(alHead(hdr)))
			tps, eps := xaeParseFnTparamsLoop(alTail(hdr), nstr, map[any]any{}, nil, nil)
			return []any{alHead(hdr), tps, xaeTparamSet(tps, map[any]any{}), eps, xaeTparamSet(eps, map[any]any{})}
		}
	} else {
		return xaeRaise("defun requires name, params, and body")
	}
}

// Parses a (type Alias ...) or (type (Alias tp1 ...) ...) header into #(name arity tparams), rejecting reserved or invalid names.
func xaeParseTypeAliasHdr(hdr any) any {
	if (symbolp(hdr) && (!(hdr == nil))) {
		raw := alStr(hdr)
		low := stringDowncase(raw)
		if ((alLen(raw) == 0) || alTruthy(xaeSymBangP(hdr)) || alTruthy(xaeKnownTypeSymP(hdr))) {
			return xaeRaise(alCat("Type error: invalid type alias name ", raw))
		} else {
			return []any{low, 0, nil}
		}
	} else if pairp(hdr) {
		if (xaeProperListLenLoop(hdr, 0) < 0) {
			return xaeRaise("Type error: malformed type alias header")
		} else if ((!symbolp(alHead(hdr))) || (alHead(hdr) == nil)) {
			return xaeRaise("Type error: invalid type alias header")
		} else {
			raw := alStr(alHead(hdr))
			low := stringDowncase(raw)
			if ((alLen(raw) == 0) ||
				alTruthy(xaeSymBangP(alHead(hdr))) ||
				alTruthy(xaeKnownTypeSymP(alHead(hdr)))) {
				return xaeRaise(alCat("Type error: invalid type alias name ", raw))
			} else if (!pairp(alTail(hdr))) {
				return xaeRaise(alCat("Type error: generic ", low, " expects at least 1 type parameter"))
			} else {
				tps := xaeParseTparamsLoop(alTail(hdr), low, map[any]any{}, nil)
				return []any{low, xaeProperListLenLoop(tps, 0), tps}
			}
		}
	} else {
		return xaeRaise("Type error: invalid type alias header")
	}
}

// Scans for the rightmost '/' in a qualified name to separate module prefix from local type name.
func xaeSplitModPrefixLoop(s string, i int64, last int64) XaeStrPair {
	if (i >= alLen(s)) {
		if (last < 0) {
			return alCons("", s)
		} else {
			return alCons(alSub(s, 0, alWrap((last + 1))), alSub(s, alWrap((last + 1)), alLen(s)))
		}
	} else {
		return xaeSplitModPrefixLoop(
			s,
			alWrap((i + 1)),
			func() any { if (alAt(s, i) == 47) { return i }; return last }(),
		)
	}
}

// Splits a possibly module-qualified type name into (prefix-with-slash . base-name).
func xaeSplitModPrefix(s string) XaeStrPair {
	return xaeSplitModPrefixLoop(s, 0, -1)
}

// Queries the registered generic type-parameter arity for a declared struct, data type, or type alias.
func xaeLookupTdeclArity(nm string, smap XaeSymMap) any {
	hit := alGet(smap, alSym(alCat("__typ_decl:", nm)))
	if (!(hit == nil)) {
		return hit
	} else {
		return nil
	}
}

// Looks up a registered type alias record #(tparams rhs) by lowercase name, returning nil when absent.
func xaeLookupAlias(nm string, smap XaeSymMap) any {
	return alGet(smap, alSym(alCat("__typ_alias:", nm)))
}

// Collects all alias names referenced across a list of type expressions for cycle detection.
func xaeAliasRefsList(xs any, tpset XaeStrSet, smap XaeSymMap, acc XaeStrList) XaeStrList {
	if (!pairp(xs)) {
		return acc
	} else {
		return xaeAliasRefsList(alTail(xs), tpset, smap, xaeAliasRefsLoop(alHead(xs), tpset, smap, acc))
	}
}

// Walks a type expression collecting every referenced type alias name while ignoring bound type parameters.
func xaeAliasRefsLoop(texpr any, tpset XaeStrSet, smap XaeSymMap, acc XaeStrList) XaeStrList {
	if (texpr == nil) {
		return acc
	} else if symbolp(texpr) {
		if alTruthy(xaeSymBangP(texpr)) {
			return acc
		} else {
			s := stringDowncase(alStr(texpr))
			if (alHas(tpset, s) || (xaeLookupAlias(s, smap) == nil)) {
				return acc
			} else {
				return alCons(s, acc)
			}
		}
	} else if (pairp(texpr) &&
		(xaeProperListLenLoop(texpr, 0) >= 0) &&
		symbolp(alHead(texpr)) &&
		(!(alHead(texpr) == nil))) {
		hd := alHead(texpr)
		hs := stringDowncase(alStr(hd))
		args := alTail(texpr)
		acc1 := func() any { if (alTruthy(xaeSymBangP(hd)) || (xaeLookupAlias(hs, smap) == nil)) { return acc }; return alCons(hs, acc) }()
		if ((alEqual(hs, "fn") || alEqual(hs, "function")) &&
			pairp(args) &&
			pairp(alTail(args)) &&
			((alTail(alTail(args)) == nil) || (alTail(alTail(alTail(args))) == nil))) {
			return xaeAliasRefsLoop(
				alHead(alTail(args)),
				tpset,
				smap,
				xaeAliasRefsList(alHead(args), tpset, smap, acc1),
			)
		} else {
			return xaeAliasRefsList(args, tpset, smap, acc1)
		}
	} else if pairp(texpr) {
		return xaeAliasRefsLoop(alTail(texpr), tpset, smap, xaeAliasRefsLoop(alHead(texpr), tpset, smap, acc))
	} else {
		return acc
	}
}

// Runs DFS cycle detection over a list of alias dependency names, threading the completed-node set.
func xaeAliasCheckDfsList(refs XaeStrList, visiting XaeStrSet, done XaeStrSet, smap XaeSymMap) XaeStrSet {
	if (refs == nil) {
		return done
	} else {
		return xaeAliasCheckDfsList(
			alTail(refs),
			visiting,
			xaeAliasCheckDfs(alHead(refs), visiting, done, smap),
			smap,
		)
	}
}

// Detects direct or mutual cycles in type alias definitions via DFS and raises a Type error on cycles.
func xaeAliasCheckDfs(nm string, visiting XaeStrSet, done XaeStrSet, smap XaeSymMap) XaeStrSet {
	if alHas(visiting, nm) {
		return xaeRaise(alCat("Type error: cyclic type alias ", nm))
	} else if alHas(done, nm) {
		return done
	} else {
		arec := xaeLookupAlias(nm, smap)
		if (arec == nil) {
			return alPut(done, nm, true)
		} else {
			tpset := xaeTparamSet(alAt(arec, 0), map[any]any{})
			rhs := alAt(arec, 1)
			refs := xaeAliasRefsLoop(rhs, tpset, smap, nil)
			done1 := xaeAliasCheckDfsList(refs, alPut(visiting, nm, true), done, smap)
			return alPut(done1, nm, true)
		}
	}
}

// Checks all registered type alias names in a batch for direct or mutual dependency cycles.
func xaeAliasCheckAll(names XaeStrList, done XaeStrSet, smap XaeSymMap) XaeStrSet {
	if (names == nil) {
		return done
	} else {
		return xaeAliasCheckAll(
			alTail(names),
			xaeAliasCheckDfs(alHead(names), map[any]any{}, done, smap),
			smap,
		)
	}
}

// Validates every element of a type argument list against declared types, arities, and in-scope type/effect parameters.
func xaeValidateTypeList(xs any, smap any, tpset any, effset any, intarg any) any {
	if (xs == nil) {
		return true
	} else if pairp(xs) {
		xaeValidateTypeExpr(alHead(xs), smap, tpset, effset, intarg)
		return xaeValidateTypeList(alTail(xs), smap, tpset, effset, intarg)
	} else {
		return xaeRaise("Type error: malformed type argument list")
	}
}

// Strictly validates a surface type expression: !-uniqueness, builtin/user/alias arities, fn/eff types, and scoped type params.
func xaeValidateTypeExpr(texpr any, smap any, tpset any, effset any, intarg any) any {
	if (texpr == nil) {
		if alTruthy(intarg) {
			return xaeRaise("Type error: invalid type argument nil")
		} else {
			return true
		}
	} else if symbolp(texpr) {
		s := stringDowncase(alStr(texpr))
		if alTruthy(xaeSymBangP(texpr)) {
			if alTruthy(intarg) {
				return xaeRaise("Type error: uniqueness annotation ! is only allowed at top level")
			} else {
				xaeCheckBangType(texpr)
				return true
			}
		} else if alTruthy(xaeAtomicTypeSymP(texpr)) {
			if (alTruthy(intarg) && (alEqual(s, "t") || alEqual(s, "nil") || alEqual(s, "_"))) {
				return xaeRaise(alCat("Type error: invalid type argument ", s))
			} else {
				return true
			}
		} else if alTruthy(xaeKnownTypeSymP(texpr)) {
			return xaeRaise(alCat("Type error: invalid type expression ", s))
		} else if alHas(tpset, s) {
			return true
		} else {
			ar := xaeLookupTdeclArity(s, smap)
			if (ar == nil) {
				return xaeRaise(alCat("Type error: unknown type ", s))
			} else if (ar == 0) {
				return true
			} else {
				return xaeRaise(alCat("Type error: type ", s, " expects ", alStr(ar), func() any { if (ar == 1) { return " type argument, got 0" }; return " type arguments, got 0" }()))
			}
		}
	} else if pairp(texpr) {
		if (!((xaeProperListLenLoop(texpr, 0) >= 0) && symbolp(alHead(texpr)) && (!(alHead(texpr) == nil)))) {
			return xaeRaise(alCat("Type error: invalid type expression ", xaeFormatSexp(texpr)))
		} else {
			hd := alHead(texpr)
			args := alTail(texpr)
			isb := xaeSymBangP(hd)
			s := func() any { if alTruthy(isb) { return xaeCheckBangType(hd) }; return stringDowncase(alStr(hd)) }()
			n := xaeProperListLenLoop(args, 0)
			if (alTruthy(isb) && alTruthy(intarg)) {
				return xaeRaise("Type error: uniqueness annotation ! is only allowed at top level")
			} else if (alTruthy(isb) && alEqual(s, "vec")) {
				if (!(n == 1)) {
					return xaeRaise("Type error: !vec expects 1 type argument")
				} else {
					return xaeValidateTypeExpr(alHead(args), smap, tpset, effset, true)
				}
			} else if (alTruthy(isb) && alEqual(s, "map")) {
				if (!(n == 2)) {
					return xaeRaise("Type error: !map expects 2 type arguments")
				} else {
					return xaeValidateTypeList(args, smap, tpset, effset, true)
				}
			} else if alTruthy(isb) {
				return xaeRaise(alCat("Type error: uniqueness annotation !", s, " cannot be parameterized"))
			} else if (alEqual(s, "vec") ||
				alEqual(s, "list") ||
				alEqual(s, "pvec") ||
				alEqual(s, "?") ||
				alEqual(s, "future")) {
				if (!(n == 1)) {
					return xaeRaise(alCat("Type error: ", s, " expects 1 type argument"))
				} else {
					return xaeValidateTypeExpr(alHead(args), smap, tpset, effset, true)
				}
			} else if (alEqual(s, "map") || alEqual(s, "pair")) {
				if (!(n == 2)) {
					return xaeRaise(alCat("Type error: ", s, " expects 2 type arguments"))
				} else {
					return xaeValidateTypeList(args, smap, tpset, effset, true)
				}
			} else if (alEqual(s, "values") || alEqual(s, "tuple")) {
				if (n < 1) {
					return xaeRaise(alCat("Type error: ", s, " expects at least 1 type argument"))
				} else {
					return xaeValidateTypeList(args, smap, tpset, effset, true)
				}
			} else if alEqual(s, "struct") {
				if ((!(n == 1)) || (!symbolp(alHead(args))) || (alHead(args) == nil)) {
					return xaeRaise("Type error: invalid struct type specifier")
				} else {
					return true
				}
			} else if (alEqual(s, "fn") || alEqual(s, "function")) {
				if (((!(n == 2)) && (!(n == 3))) || (xaeProperListLenLoop(alHead(args), 0) < 0)) {
					return xaeRaise(alCat("Type error: invalid ", s, " type specifier"))
				} else {
					xaeValidateTypeList(alHead(args), smap, tpset, effset, true)
					xaeValidateTypeExpr(alHead(alTail(args)), smap, tpset, effset, true)
					if (n == 3) {
						return xaeValidateFnEff(nth(2, args), effset)
					} else {
						return true
					}
				}
			} else {
				ar := xaeLookupTdeclArity(s, smap)
				if (!(ar == nil)) {
					if (!(n == ar)) {
						return xaeRaise(alCat("Type error: type ", s, " expects ", alStr(ar), func() any { if (ar == 1) { return " type argument, got " }; return " type arguments, got " }(), alStr(n)))
					} else {
						return xaeValidateTypeList(args, smap, tpset, effset, true)
					}
				} else if alTruthy(xaeKnownTypeSymP(hd)) {
					return xaeRaise(alCat("Type error: type ", s, " expects 0 type arguments, got ", alStr(n)))
				} else {
					return xaeRaise(alCat("Type error: unknown parameterized type ", s))
				}
			}
		}
	} else {
		return xaeRaise(alCat("Type error: invalid type expression ", xaeFormatSexp(texpr)))
	}
}

// Builds a simultaneous type-parameter substitution map pairing each formal tparam string with (expanded-type . node-size).
func xaeBindTparamSub(tps any, args any, szs any, acc any) any {
	if ((tps == nil) || (args == nil)) {
		return acc
	} else {
		return xaeBindTparamSub(
			alTail(tps),
			alTail(args),
			alTail(szs),
			alPut(acc, alHead(tps), alCons(alHead(args), alHead(szs))),
		)
	}
}

// Expands all type aliases across a list of type expressions while threading expanded node sizes and the shared budget.
func xaeExpandTypeListIn(xs any, smap any, tpset any, submap any, visiting any, budget any, eacc any, szacc any, totSz any) (any, any, any, any) {
	if (xs == nil) {
		return reverse(eacc), reverse(szacc), totSz, budget
	} else {
		et, sz, b1 := xaeExpandTypeIn(alHead(xs), smap, tpset, submap, visiting, budget)
		return xaeExpandTypeListIn(
			alTail(xs),
			smap,
			tpset,
			submap,
			visiting,
			b1,
			alCons(et, eacc),
			alCons(sz, szacc),
			alWrap((totSz + sz)),
		)
	}
}

// Hygienically expands type aliases with simultaneous substitution, cycle detection, and a shared 4096-node budget.
func xaeExpandTypeIn(texpr any, smap any, tpset any, submap any, visiting any, budget any) any {
	if (budget <= 0) {
		return xaeRaise("Type error: type alias expansion limit exceeded")
	} else {
		b0 := alWrap((budget - 1))
		if (texpr == nil) {
			return alValues(nil, 1, b0)
		} else if symbolp(texpr) {
			if alTruthy(xaeSymBangP(texpr)) {
				return alValues(texpr, 1, b0)
			} else {
				s := stringDowncase(alStr(texpr))
				if alHas(submap, s) {
					ent := alGet(submap, s)
					sz := alTail(ent)
					if (budget < sz) {
						return xaeRaise("Type error: type alias expansion limit exceeded")
					} else {
						return alValues(alHead(ent), sz, alWrap((budget - sz)))
					}
				} else if alHas(tpset, s) {
					return alValues(texpr, 1, b0)
				} else {
					arec := xaeLookupAlias(s, smap)
					if (arec == nil) {
						return alValues(texpr, 1, b0)
					} else {
						tps := alAt(arec, 0)
						rhs := alAt(arec, 1)
						if (!(tps == nil)) {
							want := xaeProperListLenLoop(tps, 0)
							return xaeRaise(alCat("Type error: type ", s, " expects ", alStr(want), func() any { if (want == 1) { return " type argument, got 0" }; return " type arguments, got 0" }()))
						} else if alHas(visiting, s) {
							return xaeRaise(alCat("Type error: cyclic type alias ", s))
						} else {
							return xaeExpandTypeIn(rhs, smap, map[any]any{}, map[any]any{}, alPut(visiting, s, true), b0)
						}
					}
				}
			}
		} else if (pairp(texpr) && symbolp(alHead(texpr)) && (!(alHead(texpr) == nil))) {
			hd := alHead(texpr)
			args := alTail(texpr)
			hs := stringDowncase(alStr(hd))
			if (alEqual(hs, "fn") || alEqual(hs, "function")) {
				if (pairp(args) && pairp(alTail(args)) && (alTail(alTail(args)) == nil)) {
					eparams, _pszs, psz, b1 := xaeExpandTypeListIn(alHead(args), smap, tpset, submap, visiting, b0, nil, nil, 0)
					eret, rsz, b2 := xaeExpandTypeIn(alHead(alTail(args)), smap, tpset, submap, visiting, b1)
					return alValues([]any{hd, eparams, eret}, alWrap((1 + alWrap((psz + rsz)))), b2)
				} else if (pairp(args) &&
					pairp(alTail(args)) &&
					pairp(alTail(alTail(args))) &&
					(alTail(alTail(alTail(args))) == nil)) {
					eparams, _pszs, psz, b1 := xaeExpandTypeListIn(alHead(args), smap, tpset, submap, visiting, b0, nil, nil, 0)
					eret, rsz, b2 := xaeExpandTypeIn(alHead(alTail(args)), smap, tpset, submap, visiting, b1)
					return alValues([]any{hd, eparams, eret, nth(2, args)}, alWrap((2 + alWrap((psz + rsz)))), b2)
				} else {
					return alValues(texpr, 1, b0)
				}
			} else if alEqual(hs, "?") {
				if (pairp(args) && (alTail(args) == nil)) {
					et, esz, b1 := xaeExpandTypeIn(alHead(args), smap, tpset, submap, visiting, b0)
					if (pairp(et) && symbolp(alHead(et)) && alEqual(stringDowncase(alStr(alHead(et))), "?")) {
						return alValues(et, esz, b1)
					} else {
						return alValues([]any{hd, et}, alWrap((1 + esz)), b1)
					}
				} else {
					return alValues(texpr, 1, b0)
				}
			} else if alEqual(hs, "struct") {
				if (pairp(args) && (alTail(args) == nil) && symbolp(alHead(args))) {
					et, esz, b1 := xaeExpandTypeIn(alHead(args), smap, tpset, submap, visiting, b0)
					return alValues(func() any { if symbolp(et) { return []any{hd, et} }; return et }(), alWrap((1 + esz)), b1)
				} else {
					return alValues(texpr, 1, b0)
				}
			} else {
				arec := func() any { if alTruthy(xaeSymBangP(hd)) { return nil }; return xaeLookupAlias(hs, smap) }()
				if (arec == nil) {
					eargs, _szs, asz, b1 := xaeExpandTypeListIn(args, smap, tpset, submap, visiting, b0, nil, nil, 0)
					return alValues(alCons(hd, eargs), alWrap((1 + asz)), b1)
				} else {
					tps := alAt(arec, 0)
					rhs := alAt(arec, 1)
					want := xaeProperListLenLoop(tps, 0)
					got := xaeProperListLenLoop(args, 0)
					if (!(want == got)) {
						return xaeRaise(alCat("Type error: type ", hs, " expects ", alStr(want), func() any { if (want == 1) { return " type argument, got " }; return " type arguments, got " }(), alStr(got)))
					} else {
						eargs, eszs, _asz, b1 := xaeExpandTypeListIn(args, smap, tpset, submap, visiting, b0, nil, nil, 0)
						if alHas(visiting, hs) {
							return xaeRaise(alCat("Type error: cyclic type alias ", hs))
						} else {
							return xaeExpandTypeIn(
								rhs,
								smap,
								map[any]any{},
								xaeBindTparamSub(tps, eargs, eszs, map[any]any{}),
								alPut(visiting, hs, true),
								b1,
							)
						}
					}
				}
			}
		} else {
			return alValues(texpr, 1, b0)
		}
	}
}

// Entry point expanding all type aliases in a type expression under a bounded 4096-node expansion budget.
func xaeExpandType(texpr any, smap any, tpset any, submap any, visiting any) any {
	et, _sz, _rem := xaeExpandTypeIn(texpr, smap, tpset, submap, visiting, 4096)
	return et
}

// Validates a surface type expression, expands all type aliases, and re-validates the expanded target type.
func xaeValidateAndExpandType(texpr any, smap any, tpset any, effset any) any {
	xaeValidateTypeExpr(texpr, smap, tpset, effset, nil)
	et := xaeExpandType(texpr, smap, tpset, map[any]any{}, map[any]any{})
	xaeValidateTypeExpr(et, smap, tpset, effset, nil)
	return et
}

// Validates and expands a lambda/bind type annotation while rejecting top-level ! uniqueness annotations (directly or via alias).
func xaeValidateTypeNobang(texpr any, smap any, tpset any, effset any) any {
	if alTruthy(xaeTypeHasTopBangP(texpr)) {
		return xaeRaise("Type error: uniqueness annotation ! is not supported in lambda/bind")
	} else {
		et := xaeValidateAndExpandType(texpr, smap, tpset, effset)
		if alTruthy(xaeTypeHasTopBangP(et)) {
			return xaeRaise("Type error: uniqueness annotation ! is not supported in lambda/bind")
		} else {
			return et
		}
	}
}

// Walks elements of a quasiquoted vector literal to validate typed annotations inside depth-0 unquote holes.
func xaeValidateQqVecTypes(v any, i any, n any, depth any, smap any, tpset any, effset any) any {
	if (i >= n) {
		return true
	} else {
		xaeValidateQqTypes(alAt(v, i), depth, smap, tpset, effset)
		return xaeValidateQqVecTypes(v, alWrap((i + 1)), n, depth, smap, tpset, effset)
	}
}

// Walks quasiquote templates (lists and vectors) to validate typed annotations inside depth-0 unquote holes.
func xaeValidateQqTypes(form any, depth any, smap any, tpset any, effset any) any {
	if vecp(form) {
		return xaeValidateQqVecTypes(form, 0, alLen(form), depth, smap, tpset, effset)
	} else if (!pairp(form)) {
		return true
	} else {
		hd := alHead(form)
		tl := alTail(form)
		if (symbolp(hd) &&
			alTruthy(func() any {
				hn := stringDowncase(alStr(hd))
				return (alEqual(hn, "unquote") || alEqual(hn, "unquote-splicing"))
			}()) &&
			pairp(tl) &&
			(alTail(tl) == nil)) {
			if (depth == 0) {
				return xaeValidateExprTypes(alHead(tl), smap, tpset, effset)
			} else {
				return xaeValidateQqTypes(alHead(tl), alWrap((depth - 1)), smap, tpset, effset)
			}
		} else if (symbolp(hd) &&
			alEqual(stringDowncase(alStr(hd)), "quasiquote") &&
			pairp(tl) &&
			(alTail(tl) == nil)) {
			return xaeValidateQqTypes(alHead(tl), alWrap((depth + 1)), smap, tpset, effset)
		} else {
			xaeValidateQqTypes(hd, depth, smap, tpset, effset)
			return xaeValidateQqTypes(tl, depth, smap, tpset, effset)
		}
	}
}

// Validates typed annotations across both test and body expressions of every cond clause.
func xaeValidateCondTypes(cls any, smap any, tpset any, effset any) any {
	if (!pairp(cls)) {
		return true
	} else {
		cl := alHead(cls)
		if pairp(cl) {
			xaeValidateExprsTypes(cl, smap, tpset, effset)
		} else {
			xaeValidateExprTypes(cl, smap, tpset, effset)
		}
		return xaeValidateCondTypes(alTail(cls), smap, tpset, effset)
	}
}

// Validates type annotations and initializer expressions across a let/let*/par-let binding list.
func xaeValidateLetBndsTypes(bnds any, smap any, tpset any, effset any) any {
	if (!pairp(bnds)) {
		return true
	} else {
		b := alHead(bnds)
		if (pairp(b) && pairp(alTail(b)) && (alTail(alTail(b)) == nil)) {
			lhs := alHead(b)
			if (pairp(lhs) && symbolp(alHead(lhs)) && pairp(alTail(lhs)) && (alTail(alTail(lhs)) == nil)) {
				xaeValidateAndExpandType(alHead(alTail(lhs)), smap, tpset, effset)
			} else {
				_ = true
			}
			xaeValidateExprTypes(alHead(alTail(b)), smap, tpset, effset)
		} else {
			_ = true
		}
		return xaeValidateLetBndsTypes(alTail(bnds), smap, tpset, effset)
	}
}

// Validates typed annotations inside case clause bodies while skipping literal datum keys.
func xaeValidateCaseTypes(cls any, smap any, tpset any, effset any) any {
	if (!pairp(cls)) {
		return true
	} else {
		cl := alHead(cls)
		if pairp(cl) {
			xaeValidateExprsTypes(alTail(cl), smap, tpset, effset)
		} else {
			_ = true
		}
		return xaeValidateCaseTypes(alTail(cls), smap, tpset, effset)
	}
}

// Validates typed annotations inside match/recv-match guards, bodies, and :after timeouts while skipping patterns.
func xaeValidateMatchTypes(cls any, isrecv any, smap any, tpset any, effset any) any {
	if (!pairp(cls)) {
		return true
	} else {
		cl := alHead(cls)
		if pairp(cl) {
			pat := alHead(cl)
			rem := alTail(cl)
			if (alTruthy(isrecv) &&
				pairp(pat) &&
				symbolp(alHead(pat)) &&
				alEqual(stringDowncase(alStr(alHead(pat))), ":after") &&
				pairp(alTail(pat))) {
				xaeValidateExprTypes(alHead(alTail(pat)), smap, tpset, effset)
				xaeValidateExprsTypes(rem, smap, tpset, effset)
			} else if (pairp(rem) &&
				symbolp(alHead(rem)) &&
				alEqual(stringDowncase(alStr(alHead(rem))), ":when") &&
				pairp(alTail(rem))) {
				xaeValidateExprsTypes(alTail(rem), smap, tpset, effset)
			} else {
				xaeValidateExprsTypes(rem, smap, tpset, effset)
			}
		} else {
			_ = true
		}
		return xaeValidateMatchTypes(alTail(cls), isrecv, smap, tpset, effset)
	}
}

// Recursively validates typed annotations across a list of expressions under the active function tpset and effset.
func xaeValidateExprsTypes(exprs any, smap any, tpset any, effset any) any {
	if (!pairp(exprs)) {
		return true
	} else {
		xaeValidateExprTypes(alHead(exprs), smap, tpset, effset)
		return xaeValidateExprsTypes(alTail(exprs), smap, tpset, effset)
	}
}

// Walks an expression tree to enforce scoped type/effect parameter and alias validation on nested let/lambda/bind forms.
func xaeValidateExprTypes(expr any, smap any, tpset any, effset any) any {
	if (!pairp(expr)) {
		return true
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		if (!symbolp(hd)) {
			return xaeValidateExprsTypes(expr, smap, tpset, effset)
		} else {
			hn := stringDowncase(alStr(hd))
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
				return true
			} else if alEqual(hn, "quasiquote") {
				if (pairp(args) && (alTail(args) == nil)) {
					return xaeValidateQqTypes(alHead(args), 0, smap, tpset, effset)
				} else {
					return true
				}
			} else if (alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) {
				if pairp(args) {
					xaeValidateLetBndsTypes(alHead(args), smap, tpset, effset)
					return xaeValidateExprsTypes(alTail(args), smap, tpset, effset)
				} else {
					return true
				}
			} else if alEqual(hn, "lambda") {
				if pairp(args) {
					_ps := xaeParseLambdaBindParams(alHead(args), "lambda", smap, tpset, effset)
					after := alTail(args)
					hasRet := (pairp(after) && symbolp(alHead(after)) && alEqual(stringDowncase(alStr(alHead(after))), "->"))
					if alTruthy(hasRet) {
						if (pairp(alTail(after)) && pairp(alTail(alTail(after)))) {
							xaeValidateTypeNobang(alHead(alTail(after)), smap, tpset, effset)
							return xaeValidateExprsTypes(alTail(alTail(after)), smap, tpset, effset)
						} else {
							return xaeRaise("lambda -> requires return type and body")
						}
					} else {
						return xaeValidateExprsTypes(after, smap, tpset, effset)
					}
				} else {
					return true
				}
			} else if (alEqual(hn, "mv-let") || alEqual(hn, "bind")) {
				if pairp(args) {
					xaeParseLambdaBindParams(alHead(args), hn, smap, tpset, effset)
					return xaeValidateExprsTypes(alTail(args), smap, tpset, effset)
				} else {
					return true
				}
			} else if alEqual(hn, "case") {
				if pairp(args) {
					xaeValidateExprTypes(alHead(args), smap, tpset, effset)
					return xaeValidateCaseTypes(alTail(args), smap, tpset, effset)
				} else {
					return true
				}
			} else if alEqual(hn, "cond") {
				return xaeValidateCondTypes(args, smap, tpset, effset)
			} else if alEqual(hn, "match") {
				if pairp(args) {
					xaeValidateExprTypes(alHead(args), smap, tpset, effset)
					return xaeValidateMatchTypes(alTail(args), nil, smap, tpset, effset)
				} else {
					return true
				}
			} else if alEqual(hn, "recv-match") {
				return xaeValidateMatchTypes(args, true, smap, tpset, effset)
			} else if (alEqual(hn, "def") ||
				alEqual(hn, "def-") ||
				alEqual(hn, "defun") ||
				alEqual(hn, "defun-local") ||
				alEqual(hn, "struct") ||
				alEqual(hn, "defstruct") ||
				alEqual(hn, "data") ||
				alEqual(hn, "export")) {
				return true
			} else {
				return xaeValidateExprsTypes(args, smap, tpset, effset)
			}
		}
	}
}

// Validates typed annotations in top-level expressions (descending into top-level progn) using empty tpset and effset.
func xaeValidateTopTypes(forms any, smap any) any {
	if (forms == nil) {
		return true
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			(!(alHead(f) == nil)) &&
			alEqual(stringDowncase(alStr(alHead(f))), "progn") &&
			alTruthy(xaeProperListP(f))) {
			xaeValidateTopTypes(alTail(f), smap)
		} else if (pairp(f) &&
			symbolp(alHead(f)) &&
			(!(alHead(f) == nil)) &&
			alEqual(stringDowncase(alStr(alHead(f))), "type")) {
			_ = true
		} else {
			xaeValidateExprTypes(f, smap, map[any]any{}, map[any]any{})
		}
		return xaeValidateTopTypes(alTail(forms), smap)
	}
}

// Lowercases a type symbol and strips any leading '!' uniqueness sigil.
func xaeUnbangTypeStr(sym any) any {
	s := stringDowncase(alStr(sym))
	if ((alLen(s) > 1) && (alAt(s, 0) == 33)) {
		return alSub(s, 1, alLen(s))
	} else {
		return s
	}
}

// Checks that every element of a list is a well-formed type expression.
func xaeTypeExprListP(xs any, smap any, tpset any) any {
	if (xs == nil) {
		return true
	} else if (pairp(xs) && alTruthy(xaeTypeExprP(alHead(xs), smap, tpset))) {
		return xaeTypeExprListP(alTail(xs), smap, tpset)
	} else {
		return nil
	}
}

// Recognizes valid type expressions so return-type refinements (T pred) are not confused with parameterized types.
func xaeTypeExprP(expr any, smap any, tpset any) any {
	if symbolp(expr) {
		s := xaeUnbangTypeStr(expr)
		return alOr(
			xaeAtomicTypeSymP(expr),
			func() any {
				return alOr(
					alAnd(xaeSymBangP(expr), func() any { return xaeTypeFbipBaseP(s) }),
					func() any {
						return alOr(
							alHas(tpset, stringDowncase(alStr(expr))),
							func() any {
								return func() any {
									ar := xaeLookupTdeclArity(s, smap)
									return ((!(ar == nil)) && (ar == 0))
								}()
							},
						)
					},
				)
			},
		)
	} else if (pairp(expr) &&
		(xaeProperListLenLoop(expr, 0) >= 0) &&
		symbolp(alHead(expr)) &&
		(!(alHead(expr) == nil)) &&
		(!(alEq(alHead(expr), true)))) {
		hd := alHead(expr)
		args := alTail(expr)
		rawS := stringDowncase(alStr(hd))
		isBang := xaeSymBangP(hd)
		s := xaeUnbangTypeStr(hd)
		n := xaeProperListLenLoop(args, 0)
		if (alTruthy(isBang) && alEqual(s, "vec")) {
			return alAnd((n == 1), func() any { return xaeTypeExprP(alHead(args), smap, tpset) })
		} else if (alTruthy(isBang) && alEqual(s, "map")) {
			return alAnd((n == 2), func() any { return xaeTypeExprListP(args, smap, tpset) })
		} else if alTruthy(isBang) {
			return nil
		} else if (alEqual(s, "list") ||
			alEqual(s, "vec") ||
			alEqual(s, "pvec") ||
			alEqual(s, "?") ||
			alEqual(s, "future")) {
			return alAnd((n == 1), func() any { return xaeTypeExprP(alHead(args), smap, tpset) })
		} else if (alEqual(s, "map") || alEqual(s, "pair")) {
			return alAnd((n == 2), func() any { return xaeTypeExprListP(args, smap, tpset) })
		} else if (alEqual(s, "values") || alEqual(s, "tuple")) {
			return alAnd((n >= 1), func() any { return xaeTypeExprListP(args, smap, tpset) })
		} else if alEqual(s, "struct") {
			return alAnd((n == 1), func() any { return xaeTypeExprP(alHead(args), smap, tpset) })
		} else if (alEqual(s, "fn") || alEqual(s, "function")) {
			return alAnd(
				alOr(
					(n == 2),
					func() any {
						return alAnd((n == 3), func() any { return xaeFnEffShapeP(nth(2, args)) })
					},
				),
				func() any {
					return alAnd(
						(xaeProperListLenLoop(alHead(args), 0) >= 0),
						func() any {
							return alAnd(
								xaeTypeExprListP(alHead(args), smap, tpset),
								func() any {
									return xaeTypeExprP(alHead(alTail(args)), smap, tpset)
								},
							)
						},
					)
				},
			)
		} else {
			ar := xaeLookupTdeclArity(rawS, smap)
			return alAnd(
				(!(ar == nil)),
				func() any {
					return alAnd(
						(ar > 0),
						func() any {
							return alAnd((n == ar), func() any { return xaeTypeExprListP(args, smap, tpset) })
						},
					)
				},
			)
		}
	} else {
		return nil
	}
}

// Explicit-stack walk checking whether a return-annotation subform contains an unquoted reference to result.
func xaeRetMentionsResultLoop(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		expr := alHead(stk)
		rem := alTail(stk)
		if (symbolp(expr) && (!(expr == nil))) {
			if alEqual(stringDowncase(alStr(expr)), "result") {
				return true
			} else {
				return xaeRetMentionsResultLoop(rem)
			}
		} else if pairp(expr) {
			hd := alHead(expr)
			if (symbolp(hd) &&
				(!(hd == nil)) &&
				alTruthy(func() any {
					hn := stringDowncase(alStr(hd))
					return (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit"))
				}())) {
				return xaeRetMentionsResultLoop(rem)
			} else {
				return xaeRetMentionsResultLoop(alCons(hd, alCons(alTail(expr), rem)))
			}
		} else {
			return xaeRetMentionsResultLoop(rem)
		}
	}
}

// Detects whether a return-annotation subform mentions result, distinguishing refinement predicates from type args.
func xaeRetMentionsResultP(expr any) any {
	return xaeRetMentionsResultLoop([]any{expr})
}

// Recognizes known refinement predicate head operators to distinguish (list (= x 999)) from invalid (vec (Bogus)).
func xaeRetPredHeadP(p0 any) any {
	return alAnd(
		pairp(p0),
		func() any {
			return alAnd(
				symbolp(alHead(p0)),
				func() any {
					return alAnd(
						(!(alHead(p0) == nil)),
						func() any {
							return func() any {
								s := stringDowncase(alStr(alHead(p0)))
								return (alEqual(s, "=") ||
									alEqual(s, "<") ||
									alEqual(s, ">") ||
									alEqual(s, "<=") ||
									alEqual(s, ">=") ||
									alEqual(s, "fx=") ||
									alEqual(s, "fx<") ||
									alEqual(s, "fx>") ||
									alEqual(s, "fx<=") ||
									alEqual(s, "fx>=") ||
									alEqual(s, "f64=") ||
									alEqual(s, "f64<") ||
									alEqual(s, "f64>") ||
									alEqual(s, "f64<=") ||
									alEqual(s, "f64>=") ||
									alEqual(s, "and") ||
									alEqual(s, "or") ||
									alEqual(s, "not") ||
									alEqual(s, "eq") ||
									alEqual(s, "equal") ||
									alEqual(s, "null") ||
									alEqual(s, "pairp") ||
									alEqual(s, "vecp") ||
									alEqual(s, "pvecp") ||
									alEqual(s, "mapp") ||
									alEqual(s, "numberp") ||
									alEqual(s, "stringp") ||
									alEqual(s, "symbolp"))
							}()
						},
					)
				},
			)
		},
	)
}

// Separates a declared return type from an optional refinement predicate (T pred) attached to -> annotations.
func xaeSplitRetRefinement(rawret any, smap any, tpset any) any {
	if (pairp(rawret) && (xaeProperListLenLoop(rawret, 0) == 2)) {
		t0 := alHead(rawret)
		p0 := alHead(alTail(rawret))
		resTp := alHas(tpset, "result")
		resTy := func() any {
			ar := xaeLookupTdeclArity("result", smap)
			return ((!(ar == nil)) && (ar == 0))
		}()
		t0NonAtomic := alAnd(
			symbolp(t0),
			func() any {
				return alAnd(
					(!(t0 == nil)),
					func() any {
						return func() any {
							ts := stringDowncase(alStr(t0))
							return (alEqual(ts, "values") ||
								alEqual(ts, "fn") ||
								alEqual(ts, "function") ||
								alEqual(ts, "struct") ||
								alEqual(ts, "?") ||
								alEqual(ts, "tuple"))
						}()
					},
				)
			},
		)
		hasRes := alAnd((!alTruthy(resTp)), func() any { return xaeRetMentionsResultP(p0) })
		if ((!alTruthy(resTp)) &&
			(!alTruthy(resTy)) &&
			(!alTruthy(t0NonAtomic)) &&
			alEq(p0, alSym("result"))) {
			return alCons(t0, p0)
		} else if (!pairp(p0)) {
			return alCons(rawret, nil)
		} else if (symbolp(t0) && (!(t0 == nil))) {
			ts := stringDowncase(alStr(t0))
			if (alEqual(ts, "values") ||
				alEqual(ts, "fn") ||
				alEqual(ts, "function") ||
				alEqual(ts, "struct") ||
				alEqual(ts, "?") ||
				alEqual(ts, "tuple")) {
				return alCons(rawret, nil)
			} else if (alEqual(ts, "list") ||
				alEqual(ts, "vec") ||
				alEqual(ts, "pvec") ||
				alEqual(ts, "!vec") ||
				alEqual(ts, "map") ||
				alEqual(ts, "!map") ||
				alEqual(ts, "pair") ||
				alEqual(ts, "future")) {
				if (alTruthy(hasRes) || alTruthy(xaeRetPredHeadP(p0))) {
					return alCons(t0, p0)
				} else {
					return alCons(rawret, nil)
				}
			} else {
				ar := xaeLookupTdeclArity(ts, smap)
				if ((!(ar == nil)) && (ar > 0)) {
					if ((ar == 1) && (!alTruthy(hasRes)) && alTruthy(xaeTypeExprP(p0, smap, tpset))) {
						return alCons(rawret, nil)
					} else if alTruthy(hasRes) {
						return alCons(t0, p0)
					} else {
						return alCons(rawret, nil)
					}
				} else if alTruthy(xaeTypeExprP(rawret, smap, tpset)) {
					return alCons(rawret, nil)
				} else {
					return alCons(t0, p0)
				}
			}
		} else {
			return alCons(t0, p0)
		}
	} else {
		return alCons(rawret, nil)
	}
}

// Validates lowercase capability names against Alien's supported capability set.
func xaeCapNameValidP(low any) any {
	return (alEqual(low, "io") ||
		alEqual(low, "fs-ro") ||
		alEqual(low, "fs-rw") ||
		alEqual(low, "fs") ||
		alEqual(low, "net") ||
		alEqual(low, "exec") ||
		alEqual(low, "actors") ||
		alEqual(low, "jit") ||
		alEqual(low, "try") ||
		alEqual(low, "dyn"))
}

// Validates a single !cap or declared !e annotation on a def header, rejecting the removed !pure annotation.
func xaeCheckOneCap(sym any, effset any) any {
	if (!symbolp(sym)) {
		return xaeRaise(alCat("Unknown capability annotation: ", xaeFormatSexp(sym)))
	} else {
		raw := alStr(sym)
		if ((alLen(raw) < 2) || (!(alAt(raw, 0) == 33))) {
			return xaeRaise(alCat("Unknown capability annotation: ", raw))
		} else {
			lowFull := stringDowncase(raw)
			low := alSub(lowFull, 1, alLen(lowFull))
			if alEqual(low, "pure") {
				return xaeRaise("Capability error: functions are pure by default; !pure is removed")
			} else if alTruthy(xaeCapNameValidP(low)) {
				return low
			} else if alHas(effset, lowFull) {
				return lowFull
			} else {
				return xaeRaise(alCat("Unknown capability annotation: ", raw))
			}
		}
	}
}

// Validates every capability or declared effect-variable symbol inside a parenthesized (!cap1 !e ...) clause.
func xaeCheckCapListLoop(xs any, effset any) any {
	if (xs == nil) {
		return true
	} else if (!pairp(xs)) {
		return xaeRaise("Unknown capability annotation: invalid capability list")
	} else {
		xaeCheckOneCap(alHead(xs), effset)
		return xaeCheckCapListLoop(alTail(xs), effset)
	}
}

// Validates either a single capability/effect-var symbol or a list of them on a function definition.
func xaeCheckCapSpec(c0 any, effset any) any {
	if symbolp(c0) {
		xaeCheckOneCap(c0, effset)
		return true
	} else if pairp(c0) {
		return xaeCheckCapListLoop(c0, effset)
	} else {
		return xaeRaise("Unknown capability annotation: invalid capability spec")
	}
}

// Consumes and validates an optional capability/effect-var specification immediately before a function's contracts/body.
func xaeSplitDefunCap(rest any, effset any) any {
	if (pairp(rest) && pairp(alTail(rest))) {
		c0 := alHead(rest)
		if (alTruthy(xaeSymBangP(c0)) || (pairp(c0) && alTruthy(xaeSymBangP(alHead(c0))))) {
			xaeCheckCapSpec(c0, effset)
			return alTail(rest)
		} else {
			return rest
		}
	} else {
		return rest
	}
}

// Tail-recursively prepends reversed list elements onto a target list.
func xaeRevAppend[A any](rxs []A, tail []A) []A {
	if (rxs == nil) {
		return tail
	} else {
		return xaeRevAppend(alTail(rxs), alCons(alHead(rxs), tail))
	}
}

// Peels leading (requires ...), (ensures ...), and (decreases ...) clauses off a function body.
func xaeSplitContractsLoop(forms any, reqsRev any, ensRev any, decsRev any) any {
	if (pairp(forms) && pairp(alTail(forms)) && pairp(alHead(forms)) && symbolp(alHead(alHead(forms)))) {
		hd := stringDowncase(alStr(alHead(alHead(forms))))
		if alEqual(hd, "requires") {
			return xaeSplitContractsLoop(
				alTail(forms),
				xaeRevAppend(alTail(alHead(forms)), reqsRev),
				ensRev,
				decsRev,
			)
		} else if alEqual(hd, "ensures") {
			return xaeSplitContractsLoop(
				alTail(forms),
				reqsRev,
				xaeRevAppend(alTail(alHead(forms)), ensRev),
				decsRev,
			)
		} else if alEqual(hd, "decreases") {
			return xaeSplitContractsLoop(
				alTail(forms),
				reqsRev,
				ensRev,
				xaeRevAppend(alTail(alHead(forms)), decsRev),
			)
		} else {
			return []any{reverse(reqsRev), reverse(ensRev), reverse(decsRev), forms}
		}
	} else {
		return []any{reverse(reqsRev), reverse(ensRev), reverse(decsRev), forms}
	}
}

// Strips type annotations from parameter or field declarations while validating and expanding types in scope.
func xaeStripParamTypesLoop(xs any, who string, smap XaeSymMap, tpset XaeStrSet, acc XaeSymList) XaeSymList {
	if (xs == nil) {
		return reverse(acc)
	} else if pairp(xs) {
		p := alHead(xs)
		if symbolp(p) {
			return xaeStripParamTypesLoop(alTail(xs), who, smap, tpset, alCons(p, acc))
		} else if (pairp(p) && symbolp(alHead(p)) && pairp(alTail(p)) && (alTail(alTail(p)) == nil)) {
			xaeValidateAndExpandType(alHead(alTail(p)), smap, tpset, map[any]any{})
			return xaeStripParamTypesLoop(alTail(xs), who, smap, tpset, alCons(alHead(p), acc))
		} else {
			return xaeRaise(alCat(who, " expects symbol or (name type), got ", xaeFormatSexp(p)))
		}
	} else {
		return xaeRaise(alCat(who, " expects proper list"))
	}
}

// Extracts bare parameter/field symbol names from an optionally typed declaration list.
func xaeStripParamTypes(xs any, who string, smap XaeSymMap, tpset XaeStrSet) XaeSymList {
	return xaeStripParamTypesLoop(xs, who, smap, tpset, nil)
}

// Parses def parameters of shape x, (x T), or refined (x T pred), validating types/effects and collecting inline requires.
func xaeParseParamsWithReqsLoop(xs any, who any, smap any, tpset any, effset any, pacc any, racc any) any {
	if (xs == nil) {
		return alCons(reverse(pacc), reverse(racc))
	} else if pairp(xs) {
		p := alHead(xs)
		if symbolp(p) {
			return xaeParseParamsWithReqsLoop(alTail(xs), who, smap, tpset, effset, alCons(p, pacc), racc)
		} else if (pairp(p) && symbolp(alHead(p)) && pairp(alTail(p)) && (alTail(alTail(p)) == nil)) {
			xaeValidateAndExpandType(alHead(alTail(p)), smap, tpset, effset)
			return xaeParseParamsWithReqsLoop(alTail(xs), who, smap, tpset, effset, alCons(alHead(p), pacc), racc)
		} else if (pairp(p) &&
			symbolp(alHead(p)) &&
			pairp(alTail(p)) &&
			pairp(alTail(alTail(p))) &&
			(alTail(alTail(alTail(p))) == nil)) {
			xaeValidateAndExpandType(alHead(alTail(p)), smap, tpset, effset)
			return xaeParseParamsWithReqsLoop(
				alTail(xs),
				who,
				smap,
				tpset,
				effset,
				alCons(alHead(p), pacc),
				alCons(nth(2, p), racc),
			)
		} else {
			return xaeRaise(alCat(who, " expects symbol, (name type), or (name type pred), got ", xaeFormatSexp(p)))
		}
	} else {
		return xaeRaise(alCat(who, " expects proper list"))
	}
}

// Parses lambda/bind/mv-let binders (bare non-nil symbol or (var Type)), rejecting duplicates, malformed entries, and ! unique types.
func xaeParseLambdaBindParamsLoop(xs any, who any, smap any, tpset any, effset any, seen any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if pairp(xs) {
		p := alHead(xs)
		if (symbolp(p) && (!(p == nil))) {
			key := stringDowncase(alStr(p))
			if alHas(seen, key) {
				return xaeRaise(alCat("Duplicate ", func() any { if alEqual(who, "lambda") { return "parameter " }; return "variable " }(), alStr(p), " in ", who))
			} else {
				return xaeParseLambdaBindParamsLoop(
					alTail(xs),
					who,
					smap,
					tpset,
					effset,
					alPut(seen, key, true),
					alCons(p, acc),
				)
			}
		} else if (pairp(p) &&
			symbolp(alHead(p)) &&
			(!(alHead(p) == nil)) &&
			pairp(alTail(p)) &&
			(alTail(alTail(p)) == nil)) {
			nm := alHead(p)
			key := stringDowncase(alStr(nm))
			if alHas(seen, key) {
				return xaeRaise(alCat("Duplicate ", func() any { if alEqual(who, "lambda") { return "parameter " }; return "variable " }(), alStr(nm), " in ", who))
			} else {
				xaeValidateTypeNobang(alHead(alTail(p)), smap, tpset, effset)
				return xaeParseLambdaBindParamsLoop(
					alTail(xs),
					who,
					smap,
					tpset,
					effset,
					alPut(seen, key, true),
					alCons(nm, acc),
				)
			}
		} else {
			return xaeRaise(alCat(who, " expects symbol or (name type), got ", xaeFormatSexp(p)))
		}
	} else {
		return xaeRaise(alCat(who, " expects proper list"))
	}
}

// Extracts validated bare binder symbol names from a lambda, bind, or mv-let parameter list.
func xaeParseLambdaBindParams(xs any, who any, smap any, tpset any, effset any) any {
	return xaeParseLambdaBindParamsLoop(xs, who, smap, tpset, effset, map[any]any{}, nil)
}

// Extracts parameter names and any inline refinement predicates from a function parameter list.
func xaeParseParamsWithReqs(xs any, who any, smap any, tpset any, effset any) any {
	return xaeParseParamsWithReqsLoop(xs, who, smap, tpset, effset, nil, nil)
}

// Runtime type descriptors (mirror of the compiler's normalised types):
//   0 any / 1 i64 (fixnum) / "i64raw" (raw all-i64 struct field: any int64)
//   "f64" "bool" "str" "sym" "slice" "f64-vec" "i64-vec" "f32-vec" "i32-vec"
//   "u8-vec" "vec" "pvec" "map" "pid" "pair" "list" "fn" "future"
//   "tup:<N>" fixed-length tuple / "opt:<inner>" nullable type
//   (name-sym . dtype-key-sym)  struct / data type reference
// Constructs the (name-sym . __dtype:name) runtime type descriptor pair for struct/ADT checks.
func xaeStructPt(s string) struct{ Head AlSym; Tail AlSym } {
	return alCons(alSym(s), alSym(alCat("__dtype:", s)))
}

// Normalizes a lowercase atomic type name into the evaluator's compact runtime type descriptor.
func xaeNormSymType(s any) any {
	if (alEqual(s, "any") || alEqual(s, "t") || alEqual(s, "nil") || alEqual(s, "_")) {
		return 0
	} else if (alEqual(s, "i64") || alEqual(s, "int") || alEqual(s, "fixnum")) {
		return 1
	} else if (alEqual(s, "f64") || alEqual(s, "float")) {
		return "f64"
	} else if (alEqual(s, "bool") || alEqual(s, "boolean")) {
		return "bool"
	} else if (alEqual(s, "str") || alEqual(s, "string")) {
		return "str"
	} else if (alEqual(s, "sym") || alEqual(s, "symbol")) {
		return "sym"
	} else if (alEqual(s, "slice") ||
		alEqual(s, "f64-vec") ||
		alEqual(s, "i64-vec") ||
		alEqual(s, "f32-vec") ||
		alEqual(s, "i32-vec") ||
		alEqual(s, "u8-vec")) {
		return s
	} else if (alEqual(s, "vec") || alEqual(s, "vector")) {
		return "vec"
	} else if (alEqual(s, "pvec") ||
		alEqual(s, "map") ||
		alEqual(s, "pid") ||
		alEqual(s, "pair") ||
		alEqual(s, "list") ||
		alEqual(s, "future")) {
		return s
	} else if (alEqual(s, "fn") || alEqual(s, "function")) {
		return "fn"
	} else {
		return xaeStructPt(s)
	}
}

// Checks whether a runtime descriptor value is a string starting with the given prefix.
func xaeStrPfxP(s any, pfx string) bool {
	return (stringp(s) && (alLen(s) >= alLen(pfx)) && alEqual(alSub(s, 0, alLen(pfx)), pfx))
}

// Normalizes the inner runtime descriptor of an optional (? T) type, collapsing nested optionals and preserving nil-compatible types.
func xaeNormOptType(inner any) any {
	if (alEqual(inner, 0) || alEqual(inner, "bool") || alEqual(inner, "list")) {
		return inner
	} else if alEqual(inner, 1) {
		return "opt:i64"
	} else if alTruthy(xaeStrPfxP(inner, "opt:")) {
		return inner
	} else if stringp(inner) {
		return alCat("opt:", inner)
	} else if pairp(inner) {
		return alCat("opt:struct:", alStr(alHead(inner)))
	} else {
		return 0
	}
}

// Normalizes a surface type expression (expanding aliases, stripping !, and erasing generic type params) into a runtime descriptor.
func xaeNormType(typ0 any, tpset any, smap any) any {
	typ := xaeExpandType(typ0, smap, tpset, map[any]any{}, map[any]any{})
	if (typ == nil) {
		return 0
	} else if symbolp(typ) {
		s := stringDowncase(alStr(typ))
		if ((alLen(s) > 1) && (alAt(s, 0) == 33)) {
			return xaeNormSymType(alSub(s, 1, alLen(s)))
		} else if alHas(tpset, s) {
			return 0
		} else {
			return xaeNormSymType(s)
		}
	} else if (pairp(typ) && symbolp(alHead(typ))) {
		hs := xaeUnbangTypeStr(alHead(typ))
		if (alEqual(hs, "vec") ||
			alEqual(hs, "pvec") ||
			alEqual(hs, "list") ||
			alEqual(hs, "map") ||
			alEqual(hs, "pair") ||
			alEqual(hs, "future")) {
			return hs
		} else if (alEqual(hs, "fn") || alEqual(hs, "function")) {
			return "fn"
		} else if alEqual(hs, "values") {
			return 0
		} else if alEqual(hs, "tuple") {
			n := xaeProperListLenLoop(alTail(typ), 0)
			if (n >= 1) {
				return alCat("tup:", alStr(n))
			} else {
				return 0
			}
		} else if alEqual(hs, "?") {
			return xaeNormOptType(func() any { if pairp(alTail(typ)) { return xaeNormType(alHead(alTail(typ)), tpset, smap) }; return 0 }())
		} else if (alEqual(hs, "struct") && pairp(alTail(typ)) && symbolp(alHead(alTail(typ)))) {
			return xaeStructPt(stringDowncase(alStr(alHead(alTail(typ)))))
		} else {
			return xaeStructPt(hs)
		}
	} else {
		return 0
	}
}

// Return-type marker of a declared `-> T`: the normalised type, or "any" for a declared type that needs no check
// (any/t/nil/bool-like) so the function still truncates its result to ONE value like the compiled modes do;
// `-> (values ...)` declares multiple results and keeps them (marker nil).
// Recognizes a (values ...) return-type annotation so multiple return values are not truncated.
func xaeValuesTypeP(typ any) any {
	return (pairp(typ) && symbolp(alHead(typ)) && alEqual(stringDowncase(alStr(alHead(typ))), "values"))
}

// Produces the return-type check marker for a -> annotation, expanding aliases and preserving multi-values for -> (values ...).
func xaeRetMarker(typ0 any, tpset any, smap any) any {
	typ := xaeExpandType(typ0, smap, tpset, map[any]any{}, map[any]any{})
	if alTruthy(xaeValuesTypeP(typ)) {
		return nil
	} else {
		nt := xaeNormType(typ, tpset, smap)
		if alEqual(nt, 0) {
			return "any"
		} else {
			return nt
		}
	}
}

// Normalizes a list of surface return types into runtime descriptors for multi-value lambda return slot checks.
func xaeNormTypesList(ts any, tpset any, smap any, acc any) any {
	if (ts == nil) {
		return reverse(acc)
	} else {
		return xaeNormTypesList(alTail(ts), tpset, smap, alCons(xaeNormType(alHead(ts), tpset, smap), acc))
	}
}

// Produces the return-type check marker for a lambda -> annotation, encoding multi-slot (values T1 ... TN) for per-slot runtime checks.
func xaeLamRetMarker(typ0 any, tpset any, smap any) any {
	typ := xaeExpandType(typ0, smap, tpset, map[any]any{}, map[any]any{})
	if alTruthy(xaeValuesTypeP(typ)) {
		slots := alTail(typ)
		if (!pairp(slots)) {
			return nil
		} else if (alTail(slots) == nil) {
			return xaeNormType(alHead(slots), tpset, smap)
		} else {
			return alCons(alSym("mv"), xaeNormTypesList(slots, tpset, smap, nil))
		}
	} else {
		nt := xaeNormType(typ, tpset, smap)
		if alEqual(nt, 0) {
			return "any"
		} else {
			return nt
		}
	}
}

// Checks whether an integer fits in signed 64-bit two's-complement raw i64 range.
func xaeFix64p(v any) any {
	return (numberp(v) && (!f64p(v)) && (v >= -9223372036854775808) && (v <= 9223372036854775807))
}

// Parses an unsigned decimal integer suffix starting at index i in s, returning -1 on non-digits.
func xaeParseUintLoop(s string, i int64, n int64, acc int64) int64 {
	if (i >= n) {
		return acc
	} else {
		c := alAt(s, i)
		if ((c >= 48) && (c <= 57)) {
			return xaeParseUintLoop(s, alWrap((i + 1)), n, alWrap((alWrap((acc * 10)) + alWrap((c - 48)))))
		} else {
			return -1
		}
	}
}

// Returns the raw-struct kind ('raw-i64 or 'raw-f64) for a struct tag symbol in smap, or nil for boxed structs and other values.
func xaeRawStructKind(tag any, smap any) any {
	if symbolp(tag) {
		return alGet(smap, alSym(alCat("__raw_tag:", alStr(tag))))
	} else {
		return nil
	}
}

// Checks whether every field slot [i..nf] of a raw-i64 or raw-f64 struct vector satisfies its unboxed field representation.
func xaeRawStructFieldsOkP(v []any, i int64, nf int64, rkind AlSym) bool {
	if (i > nf) {
		return true
	} else if alEq(rkind, alSym("raw-i64")) {
		return alAnd(
			xaeFix64p(alAt(v, i)),
			func() any {
				return xaeRawStructFieldsOkP(v, alWrap((i + 1)), nf, rkind)
			},
		)
	} else if alEq(rkind, alSym("raw-f64")) {
		return alAnd(
			f64p(alAt(v, i)),
			func() any {
				return xaeRawStructFieldsOkP(v, alWrap((i + 1)), nf, rkind)
			},
		)
	} else {
		return true
	}
}

// Evaluates a normalized runtime type guard against a value, matching AOT struct, ADT, tuple, future, optional, and i64 checks.
func xaeTypeOkP(pt any, v any, smap any) any {
	if alEqual(pt, 0) {
		return true
	} else if alEqual(pt, "any") {
		return true
	} else if alEqual(pt, 1) {
		return alAnd(numberp(v), func() any { return xaeFix61p(v) })
	} else if pairp(pt) {
		st := alGet(smap, alHead(pt))
		if ((!(st == nil)) && symbolp(alHead(st))) {
			rk := xaeRawStructKind(alHead(st), smap)
			if (rk == nil) {
				return (vecp(v) &&
					(!alTruthy(xaeRawStructP(v))) &&
					(alLen(v) == alWrap((alTail(st) + 1))) &&
					alEq(alAt(v, 0), alHead(st)))
			} else {
				return alAnd(
					xaeRawStructP(v),
					func() any {
						return alAnd(
							alEq(xaeRawStructRkind(v), rk),
							func() any {
								return func() any {
									iv := xaeRawStructInner(v)
									return alAnd(
										(alLen(iv) == alWrap((alTail(st) + 1))),
										func() any {
											return alAnd(
												alEq(alAt(iv, 0), alHead(st)),
												func() any {
													return xaeRawStructFieldsOkP(iv, 1, alTail(st), rk)
												},
											)
										},
									)
								}()
							},
						)
					},
				)
			}
		} else {
			dt := alGet(smap, alTail(pt))
			if (dt == nil) {
				return true
			} else {
				return alAnd(
					vecp(v),
					func() any {
						return alAnd(
							(!alTruthy(xaeRawStructP(v))),
							func() any {
								return alAnd(
									(alLen(v) >= 1),
									func() any {
										return func() any {
											tg := alAt(v, 0)
											return alAnd(
												numberp(tg),
												func() any {
													return alAnd(
														xaeFix61p(tg),
														func() any {
															return ((tg >= alHead(dt)) && (tg < alWrap((alHead(dt) + alTail(dt)))))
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
			}
		}
	} else if alEqual(pt, "f64") {
		return f64p(v)
	} else if alEqual(pt, "str") {
		return stringp(v)
	} else if alEqual(pt, "sym") {
		return symbolp(v)
	} else if alEqual(pt, "bool") {
		return true
	} else if alEqual(pt, "list") {
		return ((v == nil) || pairp(v))
	} else if alEqual(pt, "pair") {
		return pairp(v)
	} else if alEqual(pt, "fn") {
		return alAnd(functionp(v), func() any { return (!alTruthy(xaeFuturep(v))) })
	} else if alEqual(pt, "future") {
		return xaeFuturep(v)
	} else if alEqual(pt, "vec") {
		return vecp(v)
	} else if alEqual(pt, "pvec") {
		return pvecp(v)
	} else if alEqual(pt, "map") {
		return mapp(v)
	} else if alEqual(pt, "slice") {
		return slicep(v)
	} else if alEqual(pt, "pid") {
		return pidp(v)
	} else if alEqual(pt, "i64-vec") {
		return i64Vecp(v)
	} else if alEqual(pt, "f32-vec") {
		return f32Vecp(v)
	} else if alEqual(pt, "i32-vec") {
		return i32Vecp(v)
	} else if alEqual(pt, "u8-vec") {
		return u8Vecp(v)
	} else if alEqual(pt, "f64-vec") {
		return f64Vecp(v)
	} else if alEqual(pt, "i64raw") {
		return xaeFix64p(v)
	} else if (stringp(pt) && (alLen(pt) > 4) && alEqual(alSub(pt, 0, 4), "tup:")) {
		tn := xaeParseUintLoop(pt, 4, alLen(pt), 0)
		return ((tn >= 1) && vecp(v) && (!alTruthy(xaeRawStructP(v))) && (alLen(v) == tn))
	} else if (stringp(pt) && (alLen(pt) > 4) && alEqual(alSub(pt, 0, 4), "opt:")) {
		if (v == nil) {
			return true
		} else {
			inS := alSub(pt, 4, alLen(pt))
			if alEqual(inS, "i64") {
				return xaeTypeOkP(1, v, smap)
			} else if ((alLen(inS) > 7) && alEqual(alSub(inS, 0, 7), "struct:")) {
				return xaeTypeOkP(xaeStructPt(alSub(inS, 7, alLen(inS))), v, smap)
			} else {
				return xaeTypeOkP(inS, v, smap)
			}
		}
	} else {
		return true
	}
}

// Checks all typed call arguments against parameter descriptors, raising compiler-parity overflow or type errors.
func xaeCheckPtypes(pts any, vals any, smap any, cname any) any {
	if ((pts == nil) || (vals == nil)) {
		return true
	} else if alTruthy(xaeTypeOkP(alHead(pts), alHead(vals), smap)) {
		return xaeCheckPtypes(alTail(pts), alTail(vals), smap, cname)
	} else if (alEqual(alHead(pts), 1) || alEqual(alHead(pts), "opt:i64")) {
		if (numberp(alHead(vals)) && (!f64p(alHead(vals)))) {
			return xaeRaise("i64 overflow: value is outside the 61-bit i64 range (-1152921504606846976 to 1152921504606846975)")
		} else {
			return xaeRaise(alCat("Type error: expected i64, got ", xaeTypeName(alHead(vals))))
		}
	} else if alEqual(alHead(pts), "i64raw") {
		if (numberp(alHead(vals)) && (!f64p(alHead(vals)))) {
			return xaeRaise("i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)")
		} else {
			return xaeRaise(alCat("Type error: expected i64, got ", xaeTypeName(alHead(vals))))
		}
	} else {
		return xaeRaise("Runtime type error")
	}
}

// Recognizes a multi-value lambda return descriptor (mv pt0 pt1 ...), distinct from (struct-name . __dtype:name) pairs.
func xaeMvPtP(pt any) bool {
	return (pairp(pt) && alEq(alHead(pt), alSym("mv")) && pairp(alTail(pt)))
}

// Validates each slot of a multi-value lambda return against its declared per-slot type descriptors, padding missing slots with nil.
func xaeCheckMvSlots(pts any, mvals any, idx int64, smap any) any {
	if (pts == nil) {
		return true
	} else {
		v := func() any { if pairp(mvals) { return alHead(mvals) }; return nil }()
		rest := func() any { if pairp(mvals) { return alTail(mvals) }; return nil }()
		if alTruthy(xaeTypeOkP(alHead(pts), v, smap)) {
			return xaeCheckMvSlots(alTail(pts), rest, alWrap((idx + 1)), smap)
		} else {
			return xaeRaise(alCat("Type error: lambda return slot ", alStr(idx), " failed runtime type check"))
		}
	}
}

// Checks a function's return value against all accumulated tail-chain return-type descriptors, preserving multi-values unless truncated by a single-value marker.
func xaeCheckRets(pend any, v any, smap any, cname any) any {
	if (pend == nil) {
		return v
	} else {
		pt := alHead(pend)
		if alTruthy(xaeMvPtP(pt)) {
			mvals := func() any { if alTruthy(xaeMvp(v)) { return alTail(v) }; return []any{v} }()
			xaeCheckMvSlots(alTail(pt), mvals, 0, smap)
			return xaeCheckRets(alTail(pend), v, smap, cname)
		} else {
			sv := xaeSingle(v)
			if alTruthy(xaeTypeOkP(pt, sv, smap)) {
				return xaeCheckRets(alTail(pend), sv, smap, cname)
			} else if (alEqual(pt, 1) || alEqual(pt, "opt:i64")) {
				if (numberp(sv) && (!f64p(sv))) {
					return xaeRaise("i64 overflow: value is outside the 61-bit i64 range (-1152921504606846976 to 1152921504606846975)")
				} else {
					return xaeRaise(alCat("Type error: expected i64, got ", xaeTypeName(sv)))
				}
			} else if alEqual(pt, "i64raw") {
				if (numberp(sv) && (!f64p(sv))) {
					return xaeRaise("i64 overflow: value is outside the 64-bit raw i64 range (-9223372036854775808 to 9223372036854775807)")
				} else {
					return xaeRaise(alCat("Type error: expected i64, got ", xaeTypeName(sv)))
				}
			} else {
				return xaeRaise("Runtime type error")
			}
		}
	}
}

// Identifies type descriptors (nil, any/0, bool) that impose no runtime representation check.
func xaePtTrivialP(pt any) bool {
	return ((pt == nil) || alEqual(pt, 0) || alEqual(pt, "bool"))
}

// Removes existing occurrences of `pt` from a tail frame's pending return-type list for move-to-front dedup.
func xaePtRemove(pt any, xs []any, acc []any) []any {
	if (xs == nil) {
		return reverse(acc)
	} else if alEqual(pt, alHead(xs)) {
		return xaePtRemove(pt, alTail(xs), acc)
	} else {
		return xaePtRemove(pt, alTail(xs), alCons(alHead(xs), acc))
	}
}

// Typed return with tail-call preservation using explicit unboxed depth `d` so self-tail loops avoid genv copies,
// moving each tail return type to the front (deduplicated) to preserve exact inner-to-outer error ordering.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalSeqRtD(body any, lenv any, cgenv any, rt any, cname any, d int64) any {
	cur := xaeGenvChk(cgenv)
	if ((!(cur == nil)) && (alHead(cur) == d)) {
		ps := alTail(cur)
		g1 := func() any { if (pairp(ps) && alEqual(rt, alHead(ps))) { return cgenv }; return xaeGenvWithChk(cgenv, alCons(d, alCons(rt, xaePtRemove(rt, ps, nil)))) }()
		return xaeEvalSeqD(body, lenv, g1, d)
	} else if alTruthy(xaeDepthLimitP(d, cgenv)) {
		return xaeRaise("Maximum recursion depth exceeded")
	} else {
		nd := alWrap((d + 1))
		g1 := xaeGenvWithChk(cgenv, alCons(nd, []any{rt}))
		res, ng := xaeEvalSeqD(body, lenv, g1, nd)
		pendPair := xaeGenvChk(ng)
		pend := func() any { if (pairp(pendPair) && (alHead(pendPair) == nd)) { return alTail(pendPair) }; return []any{rt} }()
		ng1 := func() any { if alEq(ng, g1) { return cgenv }; return xaeGenvWithChk(ng, cur) }()
		res1 := xaeCheckRets(pend, res, xaeGenvStructs(ng1), cname)
		return alValues(res1, ng1)
	}
}

// Typed return wrapper delegating to xae-eval-seq-rt-d at genv's stored depth.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalSeqRt(body any, lenv any, cgenv any, rt any, cname any) any {
	return xaeEvalSeqRtD(body, lenv, cgenv, rt, cname, xaeGenvDepth(cgenv))
}

// Extracts normalized runtime type descriptors for each parameter in a function signature.
func xaeParamsPtypes(xs any, tpset any, smap any) any {
	if pairp(xs) {
		return alCons(func() any { if (pairp(alHead(xs)) && pairp(alTail(alHead(xs)))) { return xaeNormType(alHead(alTail(alHead(xs))), tpset, smap) }; return 0 }(), xaeParamsPtypes(alTail(xs), tpset, smap))
	} else {
		return nil
	}
}

// Checks whether every parameter type descriptor is untyped (0) so call-time type checks can be skipped.
func xaeAllTrivialP(pts []any) bool {
	return xaeListAllP(
		func(pt any) any {
			return alEqual(pt, 0)
		},
		pts,
	)
}

// Heuristic distinguishing a single typed struct field (f T) from a list of untyped field names.
func xaeFieldTexprP(texpr any, tpset any, smap any) any {
	if alTruthy(xaeKnownTypeSymP(texpr)) {
		return true
	} else if alTruthy(xaeSymBangP(texpr)) {
		xaeCheckBangType(texpr)
		return true
	} else if symbolp(texpr) {
		low := stringDowncase(alStr(texpr))
		return ((stringFind(low, "/", 0) >= 0) ||
			alHas(tpset, low) ||
			(!(alGet(smap, texpr) == nil)) ||
			(!(alGet(smap, alSym(low)) == nil)) ||
			(!(alGet(smap, alSym(alCat("__typ_decl:", low))) == nil)))
	} else if (pairp(texpr) && (xaeProperListLenLoop(texpr, 0) >= 0) && symbolp(alHead(texpr))) {
		return true
	} else {
		return nil
	}
}

// Normalizes both (struct S (f1 f2)) and (struct S f1 f2) field-list syntaxes into a uniform field list.
func xaeDefstructRawFields(r2 any, tpset any, smap any) any {
	if (r2 == nil) {
		return nil
	} else if ((alTail(r2) == nil) && ((alHead(r2) == nil) || pairp(alHead(r2)))) {
		f0 := alHead(r2)
		if (f0 == nil) {
			return nil
		} else if (symbolp(alHead(f0)) &&
			pairp(alTail(f0)) &&
			(alTail(alTail(f0)) == nil) &&
			alTruthy(xaeFieldTexprP(alHead(alTail(f0)), tpset, smap))) {
			return []any{f0}
		} else {
			return f0
		}
	} else {
		return r2
	}
}

// Extracts normalized runtime type descriptors for each declared struct or ADT variant field.
func xaeFieldPts(rawFields any, tpset any, smap any) any {
	if pairp(rawFields) {
		return alCons(func() any { if (pairp(alHead(rawFields)) && pairp(alTail(alHead(rawFields)))) { return xaeNormType(alHead(alTail(alHead(rawFields))), tpset, smap) }; return 0 }(), xaeFieldPts(alTail(rawFields), tpset, smap))
	} else {
		return nil
	}
}

// Detects unboxed all-i64 structs (1..6 fields, non-generic) whose fields accept full 64-bit raw i64s in AOT.
func xaeAllI64PtsP(pts []any) bool {
	return xaeListAllP(
		func(pt any) any {
			return alEqual(pt, 1)
		},
		pts,
	)
}

// Detects unboxed all-f64 structs (1..6 fields, non-generic) matching AOT's xa-raw-f64-struct-p.
func xaeAllF64PtsP(pts []any) bool {
	return xaeListAllP(
		func(pt any) any {
			return alEqual(pt, "f64")
		},
		pts,
	)
}

// Replaces fixnum-i64 descriptors with "i64raw" descriptors for unboxed all-i64 struct constructors and updaters.
func xaeRawI64Pts(pts []any) XaeStrList {
	return xaeListMapAcc(
		func(_p any) any {
			return "i64raw"
		},
		pts,
		nil,
	)
}

// Returns nil when all parameter descriptors are trivial so closures omit unnecessary runtime type checks.
func xaeOptPts(pts []any) []any {
	if alTruthy(xaeAllTrivialP(pts)) {
		return nil
	} else {
		return pts
	}
}

// Extracts lowercase symbol strings from a generic struct/data tparam list without raising on malformed items.
func xaeCollectSymStrs(xs any, acc XaeStrList) XaeStrList {
	if (!pairp(xs)) {
		return acc
	} else if (symbolp(alHead(xs)) && (!(alHead(xs) == nil))) {
		return xaeCollectSymStrs(alTail(xs), alCons(stringDowncase(alStr(alHead(xs))), acc))
	} else {
		return xaeCollectSymStrs(alTail(xs), acc)
	}
}

// Records generic struct/data type-parameter strings in smap under '__all_tparams (matching compiler legacy implicit scope).
func xaeSmapAddAllTparams(smap XaeSymMap, tps XaeStrList) XaeSymMap {
	if (tps == nil) {
		return smap
	} else {
		cur := alMapGetOr(smap, alSym("__all_tparams"), map[any]any{})
		return alPut(smap, alSym("__all_tparams"), xaeTparamSet(tps, cur))
	}
}

// Builds a lookup set map from a list of keys to erase generic type parameters during normalization.
func xaeTparamSet[K any](tps []K, acc map[K]bool) map[K]bool {
	if (tps == nil) {
		return acc
	} else {
		return xaeTparamSet(alTail(tps), alPut(acc, alHead(tps), true))
	}
}

// Rejects top-level definitions and struct/data-generated bindings that would hijack private stdlib twins.
func xaeChkReservedName(nm AlSym) bool {
	__xar_case_k := alSym(stringDowncase(alStr(nm)))
	switch __xar_case_k {
	case alSym("xa-pvec-ok-p"), alSym("xa-pvec-len"), alSym("xa-pvec-ref"), alSym("xa-std-parse-lisp-try"):
		return xaeRaise(alCat("Reserved internal name: ", alStr(nm)))
	default:
		return true
	}
}

// Defines typed struct-field accessor (S-f) and functional updater (S-with-f) closures in global scope.
func xaeDefstructFieldsLoop(nstr any, fields any, idx any, genv any, pts any, cpts any, rawi64 any) any {
	if (fields == nil) {
		return genv
	} else {
		fstr := alStr(alHead(fields))
		accsym := alSym(alCat(nstr, "-", fstr))
		updsym := alSym(alCat(nstr, "-with-", fstr))
		_ra := xaeChkReservedName(accsym)
		_ru := xaeChkReservedName(updsym)
		stpt := xaeStructPt(nstr)
		g1 := xaeEnvDefineGlobal(
			accsym,
			xaeMakeCloT(
				[]any{alSym("v")},
				[]any{[]any{alSym("__xae_b_vec-ref"), alSym("v"), idx}},
				nil,
				genv,
				alStr(accsym),
				nil,
				nil,
				nil,
				[]any{stpt},
				func() any { if alTruthy(rawi64) { return "i64raw" }; return alHead(pts) }(),
			),
			genv,
		)
		g2 := xaeEnvDefineGlobal(
			updsym,
			xaeMakeCloT(
				[]any{alSym("v"), alSym("nv")},
				[]any{[]any{alSym("__xae_b_vec-set"), alSym("v"), idx, alSym("nv")}},
				nil,
				g1,
				alStr(updsym),
				nil,
				nil,
				nil,
				[]any{stpt, alHead(cpts)},
				nil,
			),
			g1,
		)
		return xaeDefstructFieldsLoop(
			nstr,
			alTail(fields),
			alWrap((idx + 1)),
			g2,
			alTail(pts),
			alTail(cpts),
			rawi64,
		)
	}
}

// Mirrors the compiler's xa-mac-validate-fields with identical messages: every struct/variant field spec is a bare
// symbol or a 2-element proper (field type) list with a symbol name, and field names are unique case-insensitively.
func xaeValidateFields(fields any, pfx string, ctx string, seen XaeStrSet) bool {
	if (fields == nil) {
		return true
	} else if (!pairp(fields)) {
		return xaeRaise(alCat(pfx, ": malformed field list in ", ctx))
	} else {
		sp := alHead(fields)
		if (!(symbolp(sp) ||
			(pairp(sp) && symbolp(alHead(sp)) && pairp(alTail(sp)) && (alTail(alTail(sp)) == nil)))) {
			return xaeRaise(alCat(pfx, ": invalid field specification in ", ctx))
		} else {
			fnm := stringDowncase(alStr(func() any { if pairp(sp) { return alHead(sp) }; return sp }()))
			if alHas(seen, fnm) {
				return xaeRaise(alCat(pfx, ": duplicate field name ", fnm, " in ", ctx))
			} else {
				return xaeValidateFields(alTail(fields), pfx, ctx, alPut(seen, fnm, true))
			}
		}
	}
}

// Mirrors the compiler's struct header checks: a struct may reuse neither an evaluated data type's name nor an earlier
// struct's (the `__typ_decl:` prescan entries exist for every declaration, so evaluation-only markers are used).
func xaeChkStructRedecl(nstr string, smap any) bool {
	if (!(alGet(smap, alSym(alCat("__dtype:", nstr))) == nil)) {
		return xaeRaise(alCat("Struct error: type ", nstr, " conflicts with existing data type"))
	} else if (!(alGet(smap, alSym(alCat("__stype:", nstr))) == nil)) {
		return xaeRaise(alCat("Struct error: duplicate struct type ", nstr))
	} else {
		return true
	}
}

// Evaluates (struct/defstruct ...), registering metadata and binding constructor, predicate, accessors, and updaters.
func xaeEvalDefstruct(args any, genv any) (any, any) {
	if (!pairp(args)) {
		return xaeRaise("defstruct requires struct name")
	} else {
		hinfo := xaeParseTypeHdr(alHead(args), "Struct error")
		nstr := alAt(hinfo, 0)
		_dchk := xaeChkStructRedecl(nstr, xaeGenvStructs(genv))
		_pchk := func() any { if alTruthy(xaeProperListP(args)) { return true }; return xaeRaise("Struct error: malformed struct form") }()
		ntparams := alAt(hinfo, 1)
		tparams := alAt(hinfo, 2)
		tpset := xaeTparamSet(tparams, map[any]any{})
		sname := alSym(nstr)
		smap := xaeGenvStructs(genv)
		smap0 := xaeSmapAddAllTparams(alPut(smap, alSym(alCat("__typ_decl:", nstr)), ntparams), tparams)
		r2 := alTail(args)
		rawFields := xaeDefstructRawFields(r2, tpset, smap0)
		_fchk := xaeValidateFields(rawFields, "Struct error", nstr, map[any]any{})
		fields := xaeStripParamTypes(rawFields, "defstruct", smap0, tpset)
		nf := xaeProperListLenLoop(fields, 0)
		pts := xaeFieldPts(rawFields, tpset, smap0)
		rawi64 := alAnd(
			(ntparams == 0),
			func() any {
				return alAnd(
					(nf >= 1),
					func() any {
						return alAnd((nf <= 6), func() any { return xaeAllI64PtsP(pts) })
					},
				)
			},
		)
		rawf64 := alAnd(
			(ntparams == 0),
			func() any {
				return alAnd(
					(nf >= 1),
					func() any {
						return alAnd((nf <= 6), func() any { return xaeAllF64PtsP(pts) })
					},
				)
			},
		)
		cpts := func() any { if alTruthy(rawi64) { return xaeRawI64Pts(pts) }; return pts }()
		tag := alSym(alCat("__struct_", nstr))
		rawKind := func() any {
			if alTruthy(rawi64) {
				return alSym("raw-i64")
			} else if alTruthy(rawf64) {
				return alSym("raw-f64")
			} else {
				return nil
			}
		}()
		mp := xaeSplitModPrefix(nstr)
		mksym := alSym(alCat(alHead(mp), "make-", alTail(mp)))
		predsym := alSym(alCat(nstr, "-p"))
		_rm := xaeChkReservedName(mksym)
		_rp := xaeChkReservedName(predsym)
		smap1 := alPut(alPut(alPut(smap0, sname, alCons(tag, nf)), alSym(alCat("__raw_tag:", alStr(tag))), rawKind), alSym(alCat("__stype:", nstr)), true)
		g1 := xaeGenvWithStructs(genv, smap1)
		g2 := xaeEnvDefineGlobal(
			mksym,
			func() any {
				if (rawKind == nil) {
					return xaeMakeCloT(
						fields,
						[]any{alCons(alSym("__xae_b_vec"), alCons([]any{alSym("quote"), tag}, fields))},
						nil,
						g1,
						alStr(mksym),
						nil,
						nil,
						nil,
						xaeOptPts(cpts),
						nil,
					)
				} else {
					return xaeMakeRawCtor(fields, tag, rawKind, xaeOptPts(cpts), g1, alStr(mksym))
				}
			}(),
			g1,
		)
		g3 := xaeEnvDefineGlobal(
			predsym,
			xaeMakeClo(
				[]any{alSym("v")},
				[]any{
					[]any{
						alSym("and"),
						[]any{alSym("__xae_b_vecp"), alSym("v")},
						[]any{
							alSym("and"),
							[]any{alSym("__xae_b_fx="), []any{alSym("__xae_b_vec-len"), alSym("v")}, alWrap((nf + 1))},
							[]any{
								alSym("__xae_b_eq"),
								[]any{alSym("__xae_b_vec-ref"), alSym("v"), 0},
								[]any{alSym("quote"), tag},
							},
						},
					},
				},
				nil,
				g2,
				alStr(predsym),
			),
			g2,
		)
		g4 := xaeDefstructFieldsLoop(nstr, fields, 1, g3, pts, cpts, rawi64)
		return sname, g4
	}
}

// Computes the polynomial rolling hash over an ADT type name matching the compiler's variant tag base.
func xaeDataHashLoop(s any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaeDataHashLoop(s, alWrap((i + 1)), n, alMod(((acc * 31) + alAt(s, i)), 100000))
	}
}

// Derives an ADT's deterministic integer base tag (1000 + hash*64) reserving a 64-tag slot per type.
func xaeDataBaseTag(tlow any) any {
	h := xaeDataHashLoop(tlow, 0, alLen(tlow), 7)
	return (1000 + (alMod(h, 100000) * 64))
}

// Defines variant-checked field accessor closures (V-f) for one ADT variant in global scope.
func xaeDataFieldsLoop(vlow any, fields any, idx any, nf any, vtag any, genv any, pts any, tpt any) any {
	if (fields == nil) {
		return genv
	} else {
		fstr := stringDowncase(alStr(alHead(fields)))
		accsym := alSym(alCat(vlow, "-", fstr))
		_ra := xaeChkReservedName(accsym)
		chk := []any{
			alSym("and"),
			[]any{alSym("__xae_b_vecp"), alSym("v")},
			[]any{
				alSym("and"),
				[]any{alSym("__xae_b_fx="), []any{alSym("__xae_b_vec-len"), alSym("v")}, alWrap((nf + 1))},
				[]any{
					alSym("and"),
					[]any{alSym("__xae_b_numberp"), []any{alSym("__xae_b_vec-ref"), alSym("v"), 0}},
					[]any{alSym("__xae_b_fx="), []any{alSym("__xae_b_vec-ref"), alSym("v"), 0}, vtag},
				},
			},
		}
		body := []any{
			alSym("if"),
			chk,
			[]any{alSym("__xae_b_vec-ref"), alSym("v"), idx},
			[]any{alSym("__xa_b_error"), alCat(vlow, "-", fstr, ": wrong variant")},
		}
		g1 := xaeEnvDefineGlobal(
			accsym,
			xaeMakeCloT(
				[]any{alSym("v")},
				[]any{body},
				nil,
				genv,
				alStr(accsym),
				nil,
				nil,
				nil,
				[]any{tpt},
				alHead(pts),
			),
			genv,
		)
		return xaeDataFieldsLoop(vlow, alTail(fields), alWrap((idx + 1)), nf, vtag, g1, alTail(pts), tpt)
	}
}

// Mirrors the compiler's per-variant `data` checks in declaration order (malformed variant list, 64-variant cap, variant
// spec shape, reserved nil/t/_ names, field specs) with identical messages, before duplicate-variant checks.
func xaeDataPrecheckLoop(tstr string, variants any, k int64) bool {
	if (variants == nil) {
		return true
	} else if (!pairp(variants)) {
		return xaeRaise(alCat("Data error: malformed data declaration in ", tstr))
	} else if (k >= 64) {
		return xaeRaise(alCat("Data error: too many variants (max 64) in ", tstr))
	} else {
		v := alHead(variants)
		if (!(symbolp(v) || (pairp(v) && alTruthy(xaeProperListP(v)) && symbolp(alHead(v))))) {
			return xaeRaise(alCat("Data error: invalid variant spec in ", tstr))
		} else {
			vlow := stringDowncase(alStr(func() any { if symbolp(v) { return v }; return alHead(v) }()))
			if (alEqual(vlow, "nil") || alEqual(vlow, "t") || alEqual(vlow, "_")) {
				return xaeRaise(alCat("Data error: reserved variant name ", vlow))
			} else {
				xaeValidateFields(
					func() any { if pairp(v) { return alTail(v) }; return nil }(),
					"Data error",
					alCat(tstr, "/", vlow),
					map[any]any{},
				)
				return xaeDataPrecheckLoop(tstr, alTail(variants), alWrap((k + 1)))
			}
		}
	}
}

// Validates ADT variant declarations up front (max 64 variants, unique names, valid field types) before mutating genv.
func xaeDataValidateLoop(tstr any, variants any, k any, smap any, seen any, acc any, tpset any) any {
	if (variants == nil) {
		return reverse(acc)
	} else if (!pairp(variants)) {
		return xaeRaise("data: malformed variant list")
	} else if (k >= 64) {
		return xaeRaise(alCat("Data error: too many variants (max 64) in ", tstr))
	} else {
		v := alHead(variants)
		if (!(symbolp(v) || (pairp(v) && symbolp(alHead(v))))) {
			return xaeRaise(alCat("data: malformed variant ", xaeFormatSexp(v)))
		} else {
			vsymRaw := func() any { if symbolp(v) { return v }; return alHead(v) }()
			vlow := stringDowncase(alStr(vsymRaw))
			vsym := alSym(vlow)
			if (alHas(seen, vlow) || (!(alGet(smap, vsym) == nil))) {
				return xaeRaise(alCat("Data error: duplicate variant name ", vlow))
			} else {
				rawFields := func() any { if pairp(v) { return alTail(v) }; return nil }()
				fields := xaeStripParamTypes(rawFields, "data", smap, tpset)
				return xaeDataValidateLoop(
					tstr,
					alTail(variants),
					alWrap((k + 1)),
					smap,
					alPut(seen, vlow, true),
					alCons([]any{vsym, fields, xaeFieldPts(rawFields, tpset, smap)}, acc),
					tpset,
				)
			}
		}
	}
}

// Registers each validated ADT variant tag and defines its constructor, variant predicate, and field accessors.
func xaeDataCommitLoop(vspecs any, baseTag any, k any, genv any, aritiesRev any, tpt any) (any, any) {
	if (vspecs == nil) {
		return reverse(aritiesRev), genv
	} else {
		spec := alHead(vspecs)
		vsymRaw := alAt(spec, 0)
		vlow := stringDowncase(alStr(vsymRaw))
		vsym := alSym(vlow)
		fields := alAt(spec, 1)
		fpts := alAt(spec, 2)
		nf := xaeProperListLenLoop(fields, 0)
		vtag := (baseTag + k)
		vpredsym := alSym(alCat(vlow, "-p"))
		_rv := xaeChkReservedName(vsym)
		_rp := xaeChkReservedName(vpredsym)
		g1 := xaeGenvWithStructs(genv, alPut(xaeGenvStructs(genv), vsym, alCons(vtag, nf)))
		g2 := xaeEnvDefineGlobal(
			vsym,
			xaeMakeCloT(
				fields,
				[]any{alCons(alSym("__xae_b_vec"), alCons(vtag, fields))},
				nil,
				g1,
				vlow,
				nil,
				nil,
				nil,
				xaeOptPts(fpts),
				nil,
			),
			g1,
		)
		g3 := xaeEnvDefineGlobal(
			vpredsym,
			xaeMakeClo(
				[]any{alSym("v")},
				[]any{
					[]any{
						alSym("and"),
						[]any{alSym("__xae_b_vecp"), alSym("v")},
						[]any{
							alSym("and"),
							[]any{alSym("__xae_b_fx="), []any{alSym("__xae_b_vec-len"), alSym("v")}, alWrap((nf + 1))},
							[]any{
								alSym("and"),
								[]any{alSym("__xae_b_numberp"), []any{alSym("__xae_b_vec-ref"), alSym("v"), 0}},
								[]any{alSym("__xae_b_fx="), []any{alSym("__xae_b_vec-ref"), alSym("v"), 0}, vtag},
							},
						},
					},
				},
				nil,
				g2,
				alStr(vpredsym),
			),
			g2,
		)
		g4 := xaeDataFieldsLoop(vlow, fields, 1, nf, vtag, g3, fpts, tpt)
		return xaeDataCommitLoop(alTail(vspecs), baseTag, alWrap((k + 1)), g4, alCons(nf, aritiesRev), tpt)
	}
}

// Evaluates (data ...), checking duplicate/hash-collision tags and defining the type predicate plus all variants.
func xaeEvalData(args any, genv any) (any, any) {
	if (!pairp(args)) {
		return xaeRaise("data requires type name")
	} else {
		hinfo := xaeParseTypeHdr(alHead(args), "Data error")
		tlow := alAt(hinfo, 0)
		ntparams := alAt(hinfo, 1)
		tname := alSym(tlow)
		baseTag := xaeDataBaseTag(tlow)
		bkey := alSym(alCat("__data_base:", alStr(baseTag)))
		smap := xaeGenvStructs(genv)
		bhit := alGet(smap, bkey)
		if (!(bhit == nil)) {
			if alEqual(bhit, tlow) {
				return xaeRaise(alCat("Data error: duplicate data type ", tlow))
			} else {
				return xaeRaise(alCat("Data error: tag hash collision for ", tlow))
			}
		} else {
			_sclash := func() any { if (alGet(smap, alSym(alCat("__stype:", tlow))) == nil) { return true }; return xaeRaise(alCat("Data error: type ", tlow, " conflicts with existing struct type")) }()
			tpredsym := alSym(alCat(tlow, "-p"))
			_rtp := xaeChkReservedName(tpredsym)
			smap0 := xaeSmapAddAllTparams(alPut(smap, alSym(alCat("__typ_decl:", tlow)), ntparams), alAt(hinfo, 2))
			_vchk := xaeDataPrecheckLoop(tlow, alTail(args), 0)
			vspecs := xaeDataValidateLoop(
				tlow,
				alTail(args),
				0,
				smap0,
				map[any]any{},
				nil,
				xaeTparamSet(alAt(hinfo, 2), map[any]any{}),
			)
			g1 := xaeGenvWithStructs(
				genv,
				alPut(alPut(smap0, bkey, tlow), alSym(alCat("__dtype:", tlow)), alCons(baseTag, xaeProperListLenLoop(vspecs, 0))),
			)
			arities, g2 := xaeDataCommitLoop(vspecs, baseTag, 0, g1, nil, xaeStructPt(tlow))
			nv := xaeProperListLenLoop(arities, 0)
			g3 := func() any {
				if (nv == 0) {
					return xaeEnvDefineGlobal(
						tpredsym,
						xaeMakeClo([]any{alSym("v")}, []any{nil}, nil, g2, alStr(tpredsym)),
						g2,
					)
				} else {
					avec := alApply(vec, arities)
					return xaeEnvDefineGlobal(
						tpredsym,
						xaeMakeClo(
							[]any{alSym("v")},
							[]any{
								[]any{
									alSym("and"),
									[]any{alSym("__xae_b_vecp"), alSym("v")},
									[]any{
										alSym("and"),
										[]any{alSym("__xae_b_fx>="), []any{alSym("__xae_b_vec-len"), alSym("v")}, 1},
										[]any{
											alSym("and"),
											[]any{alSym("__xae_b_numberp"), []any{alSym("__xae_b_vec-ref"), alSym("v"), 0}},
											[]any{
												alSym("let"),
												[]any{
													[]any{
														alSym("idx"),
														[]any{alSym("__xae_b_fx-"), []any{alSym("__xae_b_vec-ref"), alSym("v"), 0}, baseTag},
													},
												},
												[]any{
													alSym("and"),
													[]any{alSym("__xae_b_fx>="), alSym("idx"), 0},
													[]any{
														alSym("and"),
														[]any{alSym("__xae_b_fx<"), alSym("idx"), nv},
														[]any{
															alSym("__xae_b_fx="),
															[]any{alSym("__xae_b_vec-len"), alSym("v")},
															[]any{
																alSym("__xae_b_fx+"),
																[]any{alSym("__xae_b_vec-ref"), []any{alSym("quote"), avec}, alSym("idx")},
																1,
															},
														},
													},
												},
											},
										},
									},
								},
							},
							nil,
							g2,
							alStr(tpredsym),
						),
						g2,
					)
				}
			}()
			return tname, g3
		}
	}
}

// Evaluates a (type Alias Target) or (type (Alias T ...) Target) declaration as a no-op returning nil after validation.
func xaeEvalType(args any, genv any) any {
	if (!(xaeProperListLenLoop(args, 0) == 2)) {
		return xaeRaise("Type error: malformed type alias (expected (type Name Target) or (type (Name T ...) Target))")
	} else {
		hinfo := xaeParseTypeAliasHdr(alHead(args))
		aname := alAt(hinfo, 0)
		ntparams := alAt(hinfo, 1)
		tparams := alAt(hinfo, 2)
		rhs := alHead(alTail(args))
		smap := xaeGenvStructs(genv)
		prev := xaeLookupAlias(aname, smap)
		decl := xaeLookupTdeclArity(aname, smap)
		if ((!(prev == nil)) && alEqual(alAt(prev, 0), tparams) && alEqual(alAt(prev, 1), rhs)) {
			return alValues(nil, genv)
		} else if (!(prev == nil)) {
			return xaeRaise(alCat("Type error: duplicate type alias ", aname))
		} else if (!(decl == nil)) {
			return xaeRaise(alCat("Type error: duplicate type definition ", aname))
		} else {
			smap1 := alPut(alPut(smap, alSym(alCat("__typ_decl:", aname)), ntparams), alSym(alCat("__typ_alias:", aname)), []any{tparams, rhs})
			_cyc := xaeAliasCheckDfs(aname, map[any]any{}, map[any]any{}, smap1)
			_val := xaeValidateAndExpandType(rhs, smap1, xaeTparamSet(tparams, map[any]any{}), map[any]any{})
			return alValues(nil, xaeGenvWithStructs(genv, smap1))
		}
	}
}

// Parses recv-match clauses and optional trailing ((:after ms) body...) timeout arm.
func xaeParseRecvClausesLoop(clauses any, seenAfter any, pcls any, afterSpec any) any {
	if (clauses == nil) {
		if ((pcls == nil) && (seenAfter == nil)) {
			return xaeRaise("recv-match: expected at least one clause")
		} else {
			return []any{reverse(pcls), seenAfter, afterSpec}
		}
	} else {
		cl := alHead(clauses)
		if (!pairp(cl)) {
			return xaeRaise("recv-match: invalid clause")
		} else if alTruthy(seenAfter) {
			return xaeRaise("recv-match: :after clause must be last")
		} else {
			c0 := alHead(cl)
			if (symbolp(c0) && alEqual(stringDowncase(alStr(c0)), ":after")) {
				return xaeRaise("recv-match: :after clause must be ((:after timeout-ms) body...)")
			} else if (pairp(c0) && symbolp(alHead(c0)) && alEqual(stringDowncase(alStr(alHead(c0))), ":after")) {
				if ((!pairp(alTail(c0))) || (!(alTail(alTail(c0)) == nil))) {
					return xaeRaise("recv-match: :after expects 1 timeout expression")
				} else {
					return xaeParseRecvClausesLoop(alTail(clauses), true, pcls, alCons(alHead(alTail(c0)), alTail(cl)))
				}
			} else {
				sc := xaeSplitMatchClause(cl)
				return xaeParseRecvClausesLoop(alTail(clauses), nil, alCons(sc, pcls), afterSpec)
			}
		}
	}
}

// Detects whether any recv-match arm mentions an ADT variant to apply ADT pattern rules.
func xaeRecvMatchAdtP(pcls any, smap any) any {
	if (pcls == nil) {
		return nil
	} else {
		pat := alAt(alHead(pcls), 0)
		if alTruthy(xaeIsAdtMatchP([]any{[]any{pat}}, smap)) {
			return true
		} else {
			return xaeRecvMatchAdtP(alTail(pcls), smap)
		}
	}
}

// Checks all parsed recv-match clauses up front for duplicate pattern binders and asymmetric or-patterns.
func xaeRecvCheckPcls(pcls any, genv any, isAdt any) any {
	if (pcls == nil) {
		return true
	} else {
		npat := xaeNormTopPat(alAt(alHead(pcls), 0), isAdt)
		xaePatCheckDups(npat, genv, map[any]any{})
		xaePatCheckOrs(npat, genv)
		return xaeRecvCheckPcls(alTail(pcls), genv, isAdt)
	}
}

// Walks the post-guard stash `cur` against the pre-guard FIFO envelopes `sf` (which end at the peeked envelope
// `menv`) by envelope identity, returning `(sk-rev tail stolen)`: survivors of the skipped prefix stay tested.
func xaeRecvReconcilePrefix(sf any, cur any, menv any, nsk any) any {
	if (pairp(cur) && (!(alEq(alHead(sf), menv)))) {
		if alEq(alHead(cur), alHead(sf)) {
			return xaeRecvReconcilePrefix(alTail(sf), alTail(cur), menv, alCons(alHead(cur), nsk))
		} else {
			return xaeRecvReconcilePrefix(alTail(sf), cur, menv, nsk)
		}
	} else if (pairp(cur) && alEq(alHead(cur), menv)) {
		return alValues(nsk, alTail(cur), nil)
	} else {
		return alValues(nsk, cur, true)
	}
}

// Reconciles the post-guard host stash against the installed `saved` envelope list (O(1) when untouched), so
// duplicate `eq`/`equal` messages are never confused across nested receives, rebuilds or unwinds.
func xaeRecvReconcile(post any, saved any, menv any, skRev any, q any) (any, any, any) {
	if alEq(post, saved) {
		return skRev, q, nil
	} else {
		return xaeRecvReconcilePrefix(saved, post, menv, nil)
	}
}

// Tries recv-match arms and their :when guards against one message (envelope `menv`) using unboxed depth `d`,
// preserving the host TLS[65480] FIFO envelope stash across guard unwinds and threading genv updates.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeRecvMatchFirstArmD(pcls any, msg any, menv any, lenv any, genv any, isAdt any, skRev any, q any, q0ok any, d int64) (any, any, any, any, any, any) {
	if (pcls == nil) {
		return nil, genv, skRev, q, nil, q0ok
	} else {
		sc := alHead(pcls)
		pat := alAt(sc, 0)
		hasg := alAt(sc, 1)
		guard := alAt(sc, 2)
		body := alAt(sc, 3)
		res := xaeMatchPat(xaeNormTopPat(pat, isAdt), msg, lenv, genv)
		if (res == nil) {
			return xaeRecvMatchFirstArmD(alTail(pcls), msg, menv, lenv, genv, isAdt, skRev, q, q0ok, d)
		} else if (!alTruthy(hasg)) {
			return alCons(alTail(res), body), genv, skRev, q, nil, q0ok
		} else {
			saved := xaeRevAppend(skRev, alCons(menv, q))
			__xa_recv_stash_put(saved)
			gv, ng := xaeEvalNtD(guard, alTail(res), genv, d)
			post := __xa_recv_stash_take()
			nq0ok := func() any { if alEq(post, saved) { return q0ok }; return nil }()
			nsk, nq, stolen := xaeRecvReconcile(post, saved, menv, skRev, q)
			if alTruthy(gv) {
				return alCons(alTail(res), body), ng, nsk, nq, stolen, nq0ok
			} else if alTruthy(stolen) {
				return nil, ng, nsk, nq, true, nq0ok
			} else {
				return xaeRecvMatchFirstArmD(alTail(pcls), msg, menv, lenv, ng, isAdt, nsk, nq, nq0ok, d)
			}
		}
	}
}

// Scans host TLS[65480] stashed envelopes, then newly arriving mailbox messages (enveloped on arrival), with depth
// `d`, reusing the untouched incoming stash list on MPSC matches and keeping FIFO order across guard unwinds.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeRecvMatchLoopD(pcls any, isAdt any, deadline any, q any, skRev any, q0st any, hasAfter any, abody any, lenv any, genv any, d int64) (any, any) {
	q0 := alHead(q0st)
	q0ok := alTail(q0st)
	if pairp(q) {
		menv := alHead(q)
		msg := alHead(menv)
		nq := alTail(q)
		hit, ng, nsk, nq2, stolen, nq0ok := xaeRecvMatchFirstArmD(pcls, msg, menv, lenv, genv, isAdt, skRev, nq, q0ok, d)
		if alTruthy(hit) {
			__xa_recv_stash_put(xaeRevAppend(nsk, nq2))
			if (alTail(hit) == nil) {
				return nil, ng
			} else {
				return xaeEvalSeqD(alTail(hit), alHead(hit), ng, d)
			}
		} else {
			nq0st := func() any { if alEq(nq0ok, q0ok) { return q0st }; return alCons(q0, nq0ok) }()
			return xaeRecvMatchLoopD(
				pcls,
				isAdt,
				deadline,
				nq2,
				func() any { if alTruthy(stolen) { return nsk }; return alCons(menv, nsk) }(),
				nq0st,
				hasAfter,
				abody,
				lenv,
				ng,
				d,
			)
		}
	} else {
		got, ng1 := xaeRecvMboxUntil(deadline, genv)
		if (got == nil) {
			__xa_recv_stash_put(
				func() any {
					if alTruthy(q0ok) {
						return q0
					} else if (skRev == nil) {
						return nil
					} else {
						return reverse(skRev)
					}
				}(),
			)
			if (abody == nil) {
				return nil, ng1
			} else {
				return xaeEvalSeqD(abody, lenv, ng1, d)
			}
		} else {
			msg := alTail(got)
			menv := alCons(msg, nil)
			hit, ng2, nsk, nq2, stolen, nq0ok := xaeRecvMatchFirstArmD(pcls, msg, menv, lenv, ng1, isAdt, skRev, nil, q0ok, d)
			if alTruthy(hit) {
				__xa_recv_stash_put(func() any { if alTruthy(nq0ok) { return q0 }; return xaeRevAppend(nsk, nq2) }())
				if (alTail(hit) == nil) {
					return nil, ng2
				} else {
					return xaeEvalSeqD(alTail(hit), alHead(hit), ng2, d)
				}
			} else {
				nq0st := func() any { if (q0ok == nil) { return q0st }; return alCons(q0, nil) }()
				return xaeRecvMatchLoopD(
					pcls,
					isAdt,
					deadline,
					nq2,
					func() any { if alTruthy(stolen) { return nsk }; return alCons(menv, nsk) }(),
					nq0st,
					hasAfter,
					abody,
					lenv,
					ng2,
					d,
				)
			}
		}
	}
}

// Evaluates selective actor receive (recv-match ...) with explicit depth `d`, host TLS[65480] stash
// preservation across unwinds, fixnum :after timeout parity, and TCO for arm bodies.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalRecvMatchD(clauses any, lenv any, genv any, d int64) any {
	parsed := xaeParseRecvClausesLoop(clauses, nil, nil, nil)
	pcls := alAt(parsed, 0)
	hasAfter := alAt(parsed, 1)
	aspec := alAt(parsed, 2)
	isAdt := xaeRecvMatchAdtP(pcls, xaeGenvStructs(genv))
	xaeRecvCheckPcls(pcls, genv, isAdt)
	ams, ng1 := func() any {
	if alTruthy(hasAfter) {
		av, ng0 := xaeEvalNtD(alHead(aspec), lenv, genv, d)
		iv := xaeExpectInt(av, "recv-match :after")
		if alTruthy(xaeFix61p(iv)) {
			return alValues(iv, ng0)
		} else {
			return xaeRaise("Expected integer")
		}
	} else {
		return alValues(-1, genv)
	}
}()
	deadline := func() any {
		if (!alTruthy(hasAfter)) {
			return -1
		} else if (ams <= 0) {
			return 0
		} else {
			cms := func() any { if (ams > 1000000000) { return 1000000000 }; return ams }()
			return (sysTimeNs() + (cms * 1000000))
		}
	}()
	abody := func() any { if alTruthy(hasAfter) { return alTail(aspec) }; return nil }()
	q := __xa_recv_stash_take()
	return xaeRecvMatchLoopD(pcls, isAdt, deadline, q, nil, alCons(q, true), hasAfter, abody, lenv, ng1, d)
}

// Evaluates selective actor receive (recv-match ...) with pattern guards, mailbox stashing, and bounded timeouts.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalRecvMatch(clauses any, lenv any, genv any) any {
	return xaeEvalRecvMatchD(clauses, lenv, genv, xaeGenvDepth(genv))
}

// Recognizes unshadowable control/effectful builtins that module macro templates shield via __xa_b_* aliases.
func xaeMtpShieldedBiP(nm string) bool {
	return ((stringFind(nm, "|", 0) < 0) &&
		(stringFind(
			"|error|xa-try|read-file|mmap-file|write-file|append-file|bytes-write-file|sys-exec|proc-spawn|proc-write|proc-read-line|proc-wait|print|print-err|write-stdout|read-line|cli-args|sys-argv|sys-time-ns|sys-stat|sys-readdir|sys-lstat|sys-readlink|sys-getcwd|sys-mkdir|sys-rename|sys-unlink|make-pid|node-listen|node-connect|unix-listen|unix-accept|unix-connect|unix-read-line|unix-read-line-bounded|unix-write|unix-write-bounded|unix-close|spawn|self|send|recv|recv-timeout|monitor|pmap|xa-write-elf-raw|xa-jit-call|xa-jit-sandbox|xa-jit-sandbox-stats|xa-jit-sandbox-isolated|",
			alCat("|", alCat(nm, "|")),
			0,
		) >= 0))
}

// Extracts the canonical builtin name from a shielded __xa_b_* alias string, or nil when not a shielded alias.
func xaeShieldedBiAliasName(s string) any {
	if ((alLen(s) > 7) && (alAt(s, 0) == 95) && (alAt(s, 1) == 95)) {
		low := stringDowncase(s)
		if alEqual(alSub(low, 0, 7), "__xa_b_") {
			bn := alSub(low, 7, alLen(low))
			if alTruthy(xaeMtpShieldedBiP(bn)) {
				return bn
			} else {
				return nil
			}
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Standard symbol-head function call path (used when a hot builtin is shadowed, redefined, or called with non-fast arity).
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalCallSlow(hd any, args any, lenv any, genv any, d int64) any {
	bn := xaeShieldedBiAliasName(alStr(hd))
	if alTruthy(bn) {
		if ((!(alEqual(bn, "error"))) && alTruthy(xaeGenvPureP(genv))) {
			return xaeRaise(alCat("Undefined variable: ", alStr(hd)))
		} else {
			argVals, ng1 := xaeEvalArgsD(args, lenv, genv, d)
			return xaeDispatchBuiltinD(alSym(bn), argVals, ng1, d)
		}
	} else {
		fn := xaeEnvLookup(hd, lenv, genv)
		argVals, ng1 := xaeEvalArgsD(args, lenv, genv, d)
		return xaeApplyTailD(fn, argVals, ng1, d)
	}
}

// Returns t iff hot builtin symbol hd has neither been globally redefined nor lexically shadowed in lenv.
func xaeHotUnshadowedP(hd AlSym, lenv XaeLenv, genv []any) bool {
	return ((xaeGenvHotRedef(genv) == 0) && (xaeLenvFind(hd, lenv) == nil))
}

// Dispatches Alien special forms via O(1) `case` with explicit unboxed depth `d`, preserving Wave 1+2 typing and direct unshadowed hot-builtin fast paths.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalSpecialD(hd any, args any, lenv any, genv any, d int64) any {
	__xar_case_k := hd
	switch __xar_case_k {
	case alSym("if"):
		if ((!pairp(args)) ||
			(!pairp(alTail(args))) ||
			(pairp(alTail(alTail(args))) && (!(alTail(alTail(alTail(args))) == nil)))) {
			return xaeRaise("Malformed if")
		} else {
			cv, ng1 := xaeEvalNtD(alHead(args), lenv, genv, d)
			if alTruthy(cv) {
				return xaeEvalRawD(alHead(alTail(args)), lenv, ng1, d)
			} else {
				rest2 := alTail(alTail(args))
				if pairp(rest2) {
					return xaeEvalRawD(alHead(rest2), lenv, ng1, d)
				} else {
					return alValues(nil, ng1)
				}
			}
		}
	case alSym("="):
		if (pairp(args) &&
			pairp(alTail(args)) &&
			(alTail(alTail(args)) == nil) &&
			alTruthy(xaeHotUnshadowedP(alSym("="), lenv, genv))) {
			a, ng1 := xaeEvalNtD(alHead(args), lenv, genv, d)
			b, ng2 := xaeEvalNtD(alHead(alTail(args)), lenv, ng1, d)
			if (numberp(a) && numberp(b)) {
				return alValues((a == b), ng2)
			} else {
				return alValues(xaeBNumEq([]any{a, b}, ng2), ng2)
			}
		} else {
			return xaeEvalCallSlow(hd, args, lenv, genv, d)
		}
	case alSym("-"):
		if (pairp(args) &&
			pairp(alTail(args)) &&
			(alTail(alTail(args)) == nil) &&
			alTruthy(xaeHotUnshadowedP(alSym("-"), lenv, genv))) {
			a, ng1 := xaeEvalNtD(alHead(args), lenv, genv, d)
			b, ng2 := xaeEvalNtD(alHead(alTail(args)), lenv, ng1, d)
			if (numberp(a) && numberp(b)) {
				return alValues((a - b), ng2)
			} else {
				return alValues(xaeBSub([]any{a, b}, ng2), ng2)
			}
		} else {
			return xaeEvalCallSlow(hd, args, lenv, genv, d)
		}
	case alSym("+"):
		if (pairp(args) &&
			pairp(alTail(args)) &&
			(alTail(alTail(args)) == nil) &&
			alTruthy(xaeHotUnshadowedP(alSym("+"), lenv, genv))) {
			a, ng1 := xaeEvalNtD(alHead(args), lenv, genv, d)
			b, ng2 := xaeEvalNtD(alHead(alTail(args)), lenv, ng1, d)
			if (numberp(a) && numberp(b)) {
				return alValues((a + b), ng2)
			} else {
				return alValues(xaeBAdd([]any{a, b}, ng2), ng2)
			}
		} else {
			return xaeEvalCallSlow(hd, args, lenv, genv, d)
		}
	case alSym("*"):
		if (pairp(args) &&
			pairp(alTail(args)) &&
			(alTail(alTail(args)) == nil) &&
			alTruthy(xaeHotUnshadowedP(alSym("*"), lenv, genv))) {
			a, ng1 := xaeEvalNtD(alHead(args), lenv, genv, d)
			b, ng2 := xaeEvalNtD(alHead(alTail(args)), lenv, ng1, d)
			if (numberp(a) && numberp(b)) {
				return alValues((a * b), ng2)
			} else {
				return alValues(xaeBMul([]any{a, b}, ng2), ng2)
			}
		} else {
			return xaeEvalCallSlow(hd, args, lenv, genv, d)
		}
	case alSym("<"):
		if (pairp(args) &&
			pairp(alTail(args)) &&
			(alTail(alTail(args)) == nil) &&
			alTruthy(xaeHotUnshadowedP(alSym("<"), lenv, genv))) {
			a, ng1 := xaeEvalNtD(alHead(args), lenv, genv, d)
			b, ng2 := xaeEvalNtD(alHead(alTail(args)), lenv, ng1, d)
			if (numberp(a) && numberp(b)) {
				return alValues((a < b), ng2)
			} else {
				return alValues(xaeBLt([]any{a, b}, ng2), ng2)
			}
		} else {
			return xaeEvalCallSlow(hd, args, lenv, genv, d)
		}
	case alSym(">"):
		if (pairp(args) &&
			pairp(alTail(args)) &&
			(alTail(alTail(args)) == nil) &&
			alTruthy(xaeHotUnshadowedP(alSym(">"), lenv, genv))) {
			a, ng1 := xaeEvalNtD(alHead(args), lenv, genv, d)
			b, ng2 := xaeEvalNtD(alHead(alTail(args)), lenv, ng1, d)
			if (numberp(a) && numberp(b)) {
				return alValues((a > b), ng2)
			} else {
				return alValues(xaeBGt([]any{a, b}, ng2), ng2)
			}
		} else {
			return xaeEvalCallSlow(hd, args, lenv, genv, d)
		}
	case alSym("<="):
		if (pairp(args) &&
			pairp(alTail(args)) &&
			(alTail(alTail(args)) == nil) &&
			alTruthy(xaeHotUnshadowedP(alSym("<="), lenv, genv))) {
			a, ng1 := xaeEvalNtD(alHead(args), lenv, genv, d)
			b, ng2 := xaeEvalNtD(alHead(alTail(args)), lenv, ng1, d)
			if (numberp(a) && numberp(b)) {
				return alValues((a <= b), ng2)
			} else {
				return alValues(xaeBLe([]any{a, b}, ng2), ng2)
			}
		} else {
			return xaeEvalCallSlow(hd, args, lenv, genv, d)
		}
	case alSym(">="):
		if (pairp(args) &&
			pairp(alTail(args)) &&
			(alTail(alTail(args)) == nil) &&
			alTruthy(xaeHotUnshadowedP(alSym(">="), lenv, genv))) {
			a, ng1 := xaeEvalNtD(alHead(args), lenv, genv, d)
			b, ng2 := xaeEvalNtD(alHead(alTail(args)), lenv, ng1, d)
			if (numberp(a) && numberp(b)) {
				return alValues((a >= b), ng2)
			} else {
				return alValues(xaeBGe([]any{a, b}, ng2), ng2)
			}
		} else {
			return xaeEvalCallSlow(hd, args, lenv, genv, d)
		}
	case alSym("cons"):
		if (pairp(args) &&
			pairp(alTail(args)) &&
			(alTail(alTail(args)) == nil) &&
			alTruthy(xaeHotUnshadowedP(alSym("cons"), lenv, genv))) {
			a, ng1 := xaeEvalNtD(alHead(args), lenv, genv, d)
			b, ng2 := xaeEvalNtD(alHead(alTail(args)), lenv, ng1, d)
			return alValues(alCons(a, b), ng2)
		} else {
			return xaeEvalCallSlow(hd, args, lenv, genv, d)
		}
	case alSym("car"):
		if (pairp(args) && (alTail(args) == nil) && alTruthy(xaeHotUnshadowedP(alSym("car"), lenv, genv))) {
			a, ng1 := xaeEvalNtD(alHead(args), lenv, genv, d)
			return alValues(xaeSafeCar(a, "car"), ng1)
		} else {
			return xaeEvalCallSlow(hd, args, lenv, genv, d)
		}
	case alSym("cdr"):
		if (pairp(args) && (alTail(args) == nil) && alTruthy(xaeHotUnshadowedP(alSym("cdr"), lenv, genv))) {
			a, ng1 := xaeEvalNtD(alHead(args), lenv, genv, d)
			return alValues(xaeSafeCdr(a, "cdr"), ng1)
		} else {
			return xaeEvalCallSlow(hd, args, lenv, genv, d)
		}
	case alSym("list"):
		if alTruthy(xaeHotUnshadowedP(alSym("list"), lenv, genv)) {
			return xaeEvalArgsD(args, lenv, genv, d)
		} else {
			return xaeEvalCallSlow(hd, args, lenv, genv, d)
		}
	case alSym("null"), alSym("not"):
		if (pairp(args) && (alTail(args) == nil) && alTruthy(xaeHotUnshadowedP(hd, lenv, genv))) {
			a, ng1 := xaeEvalNtD(alHead(args), lenv, genv, d)
			return alValues((a == nil), ng1)
		} else {
			return xaeEvalCallSlow(hd, args, lenv, genv, d)
		}
	case alSym("eq"):
		if (pairp(args) &&
			pairp(alTail(args)) &&
			(alTail(alTail(args)) == nil) &&
			alTruthy(xaeHotUnshadowedP(alSym("eq"), lenv, genv))) {
			a, ng1 := xaeEvalNtD(alHead(args), lenv, genv, d)
			b, ng2 := xaeEvalNtD(alHead(alTail(args)), lenv, ng1, d)
			return alValues(alEq(a, b), ng2)
		} else {
			return xaeEvalCallSlow(hd, args, lenv, genv, d)
		}
	case alSym("funcall"):
		if (pairp(args) && alTruthy(xaeHotUnshadowedP(alSym("funcall"), lenv, genv))) {
			fn, ng1 := xaeEvalNtD(alHead(args), lenv, genv, d)
			avals, ng2 := xaeEvalArgsD(alTail(args), lenv, ng1, d)
			return xaeApplyTailD(fn, avals, ng2, d)
		} else {
			return xaeEvalCallSlow(hd, args, lenv, genv, d)
		}
	case alSym("apply"):
		if (pairp(args) && pairp(alTail(args)) && alTruthy(xaeHotUnshadowedP(alSym("apply"), lenv, genv))) {
			if (alTail(alTail(args)) == nil) {
				fn, ng1 := xaeEvalNtD(alHead(args), lenv, genv, d)
				lastL, ng2 := xaeEvalNtD(alHead(alTail(args)), lenv, ng1, d)
				_tot := xaeWalkApplyTail(lastL, 0, fn)
				return xaeApplyTailD(fn, lastL, ng2, d)
			} else {
				fn, ng1 := xaeEvalNtD(alHead(args), lenv, genv, d)
				restVals, ng2 := xaeEvalArgsD(alTail(args), lenv, ng1, d)
				return xaeApplyTailD(fn, xaeFlattenApplyArgs(fn, restVals, nil, 0), ng2, d)
			}
		} else {
			return xaeEvalCallSlow(hd, args, lenv, genv, d)
		}
	case alSym("f64+"):
		if (pairp(args) &&
			pairp(alTail(args)) &&
			(alTail(alTail(args)) == nil) &&
			alTruthy(xaeHotUnshadowedP(alSym("f64+"), lenv, genv))) {
			a, ng1 := xaeEvalNtD(alHead(args), lenv, genv, d)
			b, ng2 := xaeEvalNtD(alHead(alTail(args)), lenv, ng1, d)
			if (f64p(a) && f64p(b)) {
				return alValues((a + b), ng2)
			} else {
				return alValues(xaeBF64Add([]any{a, b}, ng2), ng2)
			}
		} else {
			return xaeEvalCallSlow(hd, args, lenv, genv, d)
		}
	case alSym("f64-"):
		if (pairp(args) &&
			pairp(alTail(args)) &&
			(alTail(alTail(args)) == nil) &&
			alTruthy(xaeHotUnshadowedP(alSym("f64-"), lenv, genv))) {
			a, ng1 := xaeEvalNtD(alHead(args), lenv, genv, d)
			b, ng2 := xaeEvalNtD(alHead(alTail(args)), lenv, ng1, d)
			if (f64p(a) && f64p(b)) {
				return alValues((a - b), ng2)
			} else {
				return alValues(xaeBF64Sub([]any{a, b}, ng2), ng2)
			}
		} else {
			return xaeEvalCallSlow(hd, args, lenv, genv, d)
		}
	case alSym("fx+"):
		if (pairp(args) &&
			pairp(alTail(args)) &&
			(alTail(alTail(args)) == nil) &&
			alTruthy(xaeHotUnshadowedP(alSym("fx+"), lenv, genv))) {
			a, ng1 := xaeEvalNtD(alHead(args), lenv, genv, d)
			b, ng2 := xaeEvalNtD(alHead(alTail(args)), lenv, ng1, d)
			if (numberp(a) && alTruthy(xaeFix61p(a)) && numberp(b) && alTruthy(xaeFix61p(b))) {
				return alValues(alWrap((a + b)), ng2)
			} else {
				return alValues(xaeBFxAdd([]any{a, b}, ng2), ng2)
			}
		} else {
			return xaeEvalCallSlow(hd, args, lenv, genv, d)
		}
	case alSym("fx-"):
		if (pairp(args) &&
			pairp(alTail(args)) &&
			(alTail(alTail(args)) == nil) &&
			alTruthy(xaeHotUnshadowedP(alSym("fx-"), lenv, genv))) {
			a, ng1 := xaeEvalNtD(alHead(args), lenv, genv, d)
			b, ng2 := xaeEvalNtD(alHead(alTail(args)), lenv, ng1, d)
			if (numberp(a) && alTruthy(xaeFix61p(a)) && numberp(b) && alTruthy(xaeFix61p(b))) {
				return alValues(alWrap((a - b)), ng2)
			} else {
				return alValues(xaeBFxSub([]any{a, b}, ng2), ng2)
			}
		} else {
			return xaeEvalCallSlow(hd, args, lenv, genv, d)
		}
	case alSym("fx="):
		if (pairp(args) &&
			pairp(alTail(args)) &&
			(alTail(alTail(args)) == nil) &&
			alTruthy(xaeHotUnshadowedP(alSym("fx="), lenv, genv))) {
			a, ng1 := xaeEvalNtD(alHead(args), lenv, genv, d)
			b, ng2 := xaeEvalNtD(alHead(alTail(args)), lenv, ng1, d)
			if (numberp(a) && alTruthy(xaeFix61p(a)) && numberp(b) && alTruthy(xaeFix61p(b))) {
				return alValues((a == b), ng2)
			} else {
				return alValues(xaeBFxEq([]any{a, b}, ng2), ng2)
			}
		} else {
			return xaeEvalCallSlow(hd, args, lenv, genv, d)
		}
	case alSym("fx<"):
		if (pairp(args) &&
			pairp(alTail(args)) &&
			(alTail(alTail(args)) == nil) &&
			alTruthy(xaeHotUnshadowedP(alSym("fx<"), lenv, genv))) {
			a, ng1 := xaeEvalNtD(alHead(args), lenv, genv, d)
			b, ng2 := xaeEvalNtD(alHead(alTail(args)), lenv, ng1, d)
			if (numberp(a) && alTruthy(xaeFix61p(a)) && numberp(b) && alTruthy(xaeFix61p(b))) {
				return alValues((a < b), ng2)
			} else {
				return alValues(xaeBFxLt([]any{a, b}, ng2), ng2)
			}
		} else {
			return xaeEvalCallSlow(hd, args, lenv, genv, d)
		}
	case alSym("fx>"):
		if (pairp(args) &&
			pairp(alTail(args)) &&
			(alTail(alTail(args)) == nil) &&
			alTruthy(xaeHotUnshadowedP(alSym("fx>"), lenv, genv))) {
			a, ng1 := xaeEvalNtD(alHead(args), lenv, genv, d)
			b, ng2 := xaeEvalNtD(alHead(alTail(args)), lenv, ng1, d)
			if (numberp(a) && alTruthy(xaeFix61p(a)) && numberp(b) && alTruthy(xaeFix61p(b))) {
				return alValues((a > b), ng2)
			} else {
				return alValues(xaeBFxGt([]any{a, b}, ng2), ng2)
			}
		} else {
			return xaeEvalCallSlow(hd, args, lenv, genv, d)
		}
	case alSym("fx<="):
		if (pairp(args) &&
			pairp(alTail(args)) &&
			(alTail(alTail(args)) == nil) &&
			alTruthy(xaeHotUnshadowedP(alSym("fx<="), lenv, genv))) {
			a, ng1 := xaeEvalNtD(alHead(args), lenv, genv, d)
			b, ng2 := xaeEvalNtD(alHead(alTail(args)), lenv, ng1, d)
			if (numberp(a) && alTruthy(xaeFix61p(a)) && numberp(b) && alTruthy(xaeFix61p(b))) {
				return alValues((a <= b), ng2)
			} else {
				return alValues(xaeBFxLe([]any{a, b}, ng2), ng2)
			}
		} else {
			return xaeEvalCallSlow(hd, args, lenv, genv, d)
		}
	case alSym("fx>="):
		if (pairp(args) &&
			pairp(alTail(args)) &&
			(alTail(alTail(args)) == nil) &&
			alTruthy(xaeHotUnshadowedP(alSym("fx>="), lenv, genv))) {
			a, ng1 := xaeEvalNtD(alHead(args), lenv, genv, d)
			b, ng2 := xaeEvalNtD(alHead(alTail(args)), lenv, ng1, d)
			if (numberp(a) && alTruthy(xaeFix61p(a)) && numberp(b) && alTruthy(xaeFix61p(b))) {
				return alValues((a >= b), ng2)
			} else {
				return alValues(xaeBFxGe([]any{a, b}, ng2), ng2)
			}
		} else {
			return xaeEvalCallSlow(hd, args, lenv, genv, d)
		}
	case alSym("quote"):
		if (pairp(args) && (alTail(args) == nil)) {
			return alValues(alHead(args), genv)
		} else {
			return xaeRaise("quote expects 1 arg")
		}
	case alSym("let"):
		if ((!pairp(args)) || (!pairp(alTail(args)))) {
			return xaeRaise("Malformed let")
		} else {
			bnds := alHead(args)
			if (pairp(bnds) &&
				(alTail(bnds) == nil) &&
				pairp(alHead(bnds)) &&
				symbolp(alHead(alHead(bnds))) &&
				pairp(alTail(alHead(bnds))) &&
				(alTail(alTail(alHead(bnds))) == nil)) {
				b := alHead(bnds)
				v, ng1 := xaeEvalNtD(alHead(alTail(b)), lenv, genv, d)
				return xaeEvalSeqD(alTail(args), alCons(alCons(alHead(b), v), lenv), ng1, d)
			} else {
				bodyEnv, ng1 := xaeEvalLetBndsD(bnds, lenv, genv, d, lenv, nil, "let")
				return xaeEvalSeqD(alTail(args), bodyEnv, ng1, d)
			}
		}
	case alSym("par-let"):
		if ((!pairp(args)) || (!pairp(alTail(args)))) {
			return xaeRaise("Malformed par-let")
		} else {
			bodyEnv, ng1 := xaeEvalParLetBndsD(alHead(args), lenv, genv, d)
			return xaeEvalSeqD(alTail(args), bodyEnv, ng1, d)
		}
	case alSym("values"):
		vals, ng1 := xaeEvalArgsD(args, lenv, genv, d)
		if (vals == nil) {
			return alValues(nil, ng1)
		} else if (alTail(vals) == nil) {
			return alValues(alHead(vals), ng1)
		} else {
			return alValues(alCons(xaeMvSentinel, vals), ng1)
		}
	case alSym("mv-let"), alSym("bind"):
		if ((!pairp(args)) || (!pairp(alTail(args))) || (!pairp(alTail(alTail(args))))) {
			return xaeRaise("mv-let requires vars, producer, and body")
		} else {
			smap := xaeGenvStructs(genv)
			tsent := xaeLenvFind(alSym("__xa_tscope"), lenv)
			tpset := func() any { if (tsent == nil) { return map[any]any{} }; return alHead(alTail(tsent)) }()
			effset := func() any { if (tsent == nil) { return map[any]any{} }; return alTail(alTail(tsent)) }()
			vars := xaeParseLambdaBindParams(alHead(args), stringDowncase(alStr(hd)), smap, tpset, effset)
			prodE := alHead(alTail(args))
			body := alTail(alTail(args))
			prod, ng1 := xaeEvalNtRawD(prodE, lenv, genv, d)
			mvals := func() any { if alTruthy(xaeMvp(prod)) { return alTail(prod) }; return []any{prod} }()
			nlenv := xaeBindMvVars(vars, mvals, lenv)
			return xaeEvalSeqD(body, nlenv, ng1, d)
		}
	case alSym("progn"):
		return xaeEvalSeqD(args, lenv, genv, d)
	case alSym("with-arena"):
		return xaeEvalWithArenaD(args, lenv, genv, d)
	case alSym("and"):
		return xaeEvalAndD(args, lenv, genv, d)
	case alSym("or"):
		return xaeEvalOrD(args, lenv, genv, d)
	case alSym("cond"):
		return xaeEvalCondClausesD(args, lenv, genv, d)
	case alSym("case"):
		if (!pairp(args)) {
			return xaeRaise("case requires a key expression")
		} else {
			kv, ng1 := xaeEvalNtD(alHead(args), lenv, genv, d)
			return xaeEvalCaseClausesD(kv, alTail(args), lenv, ng1, d)
		}
	case alSym("lambda"):
		if ((!pairp(args)) || (!pairp(alTail(args)))) {
			return xaeRaise("lambda requires params and body")
		} else {
			smap := xaeGenvStructs(genv)
			tsent := xaeLenvFind(alSym("__xa_tscope"), lenv)
			tpset := func() any { if (tsent == nil) { return map[any]any{} }; return alHead(alTail(tsent)) }()
			effset := func() any { if (tsent == nil) { return map[any]any{} }; return alTail(alTail(tsent)) }()
			params := xaeParseLambdaBindParams(alHead(args), "lambda", smap, tpset, effset)
			after := alTail(args)
			hasRet := (pairp(after) && symbolp(alHead(after)) && alEqual(stringDowncase(alStr(alHead(after))), "->"))
			rawret := func() any { if alTruthy(hasRet) { return func() any { if (pairp(alTail(after)) && pairp(alTail(alTail(after)))) { return alHead(alTail(after)) }; return xaeRaise("lambda -> requires return type and body") }() }; return nil }()
			_rchk := func() any { if alTruthy(hasRet) { return xaeValidateTypeNobang(rawret, smap, tpset, effset) }; return true }()
			body := func() any { if alTruthy(hasRet) { return alTail(alTail(after)) }; return after }()
			ptypes := xaeOptPts(xaeParamsPtypes(alHead(args), tpset, smap))
			rt := func() any { if alTruthy(hasRet) { return xaeLamRetMarker(rawret, tpset, smap) }; return nil }()
			return alValues(xaeMakeCloT(params, body, lenv, genv, "<lambda>", nil, nil, nil, ptypes, rt), genv)
		}
	case alSym("let*"):
		if ((!pairp(args)) || (!pairp(alTail(args)))) {
			return xaeRaise("let* requires bindings and body")
		} else {
			nlenv, ng1 := xaeEvalLetstarBndsD(alHead(args), lenv, genv, d)
			return xaeEvalSeqD(alTail(args), nlenv, ng1, d)
		}
	case alSym("future"):
		if (pairp(args) && (alTail(args) == nil)) {
			fc := xaeGenvFcache(genv)
			fid := alHead(fc)
			ng := xaeGenvWithFcache(genv, alCons(alWrap((fid + 1)), alTail(fc)))
			return alValues(xaeMakeFutureId(fid, xaeMakeClo(nil, []any{alHead(args)}, lenv, genv, "<future>")), ng)
		} else {
			return xaeRaise("future expects 1 arg")
		}
	case alSym("quasiquote"):
		if (pairp(args) && (alTail(args) == nil)) {
			gSync := xaeSyncDepth(genv, d)
			v, ng1 := xaeEvalQq(alHead(args), 0, lenv, gSync)
			return alValues(v, xaeUnsyncDepth(genv, gSync, ng1))
		} else {
			return xaeRaise("quasiquote expects 1 arg")
		}
	case alSym("unquote"):
		return xaeRaise("unquote (,) outside quasiquote")
	case alSym("unquote-splicing"):
		return xaeRaise("unquote-splicing (,@) outside quasiquote")
	case alSym("->>"):
		if ((!pairp(args)) || (!alTruthy(xaeProperListP(args)))) {
			return xaeRaise("Syntax error: ->> requires at least 1 argument")
		} else if (alTail(args) == nil) {
			return xaeEvalRawD(alHead(args), lenv, genv, d)
		} else {
			_chk := xaeThreadValidateSteps(alTail(args))
			v0, ng1 := xaeEvalNtD(alHead(args), lenv, genv, d)
			return xaeEvalThreadStepsD(alTail(args), v0, lenv, ng1, d)
		}
	case alSym("defvar"), alSym("setq"), alSym("while"):
		return xaeRaise(alCat("Pure error: Alien is strictly pure; ", alStr(hd), " is not supported"))
	case alSym("catch-return"):
		gSync := xaeSyncDepth(genv, d)
		v, ng1 := xaeEvalCatch(args, lenv, gSync)
		return alValues(v, xaeUnsyncDepth(genv, gSync, ng1))
	case alSym("return-val"):
		gSync := xaeSyncDepth(genv, d)
		v, ng1 := func() any { if pairp(args) { return xaeEvalRaw(alHead(args), lenv, gSync) }; return alValues(nil, gSync) }()
		if alTruthy(xaeGenvBarrier(ng1)) {
			return xaeRaise("return-val outside catch-return")
		} else {
			alReturnVal([]any{xaeRetSentinel, v, ng1})
		}
	case alSym("defun"), alSym("defun-local"), alSym("def"), alSym("def-"):
		if ((!pairp(args)) || (!pairp(alTail(args))) || (!pairp(alTail(alTail(args))))) {
			return xaeRaise("defun requires name, params, and body")
		} else {
			hinfo := xaeParseFnHdr(alHead(args))
			fname := alAt(hinfo, 0)
			_reserved := xaeChkReservedName(fname)
			smap := xaeGenvStructs(genv)
			tpset := func() any { if pairp(alHead(args)) { return alAt(hinfo, 2) }; return alMapGetOr(smap, alSym("__all_tparams"), map[any]any{}) }()
			effset := alAt(hinfo, 4)
			pinfo := xaeParseParamsWithReqs(alHead(alTail(args)), "defun", smap, tpset, effset)
			params := alHead(pinfo)
			preqs := alTail(pinfo)
			after := alTail(alTail(args))
			hasRet := (pairp(after) && symbolp(alHead(after)) && alEqual(stringDowncase(alStr(alHead(after))), "->"))
			rawret := func() any { if alTruthy(hasRet) { return func() any { if (pairp(alTail(after)) && pairp(alTail(alTail(after)))) { return alHead(alTail(after)) }; return xaeRaise("defun -> requires return type and body") }() }; return nil }()
			rpair := func() any { if alTruthy(hasRet) { return xaeSplitRetRefinement(rawret, smap, tpset) }; return alCons(nil, nil) }()
			_retchk := func() any { if alTruthy(hasRet) { return xaeValidateAndExpandType(alHead(rpair), smap, tpset, effset) }; return true }()
			rpred := alTail(rpair)
			after1 := func() any { if alTruthy(hasRet) { return alTail(alTail(after)) }; return after }()
			rem := xaeSplitDefunCap(after1, effset)
			cinfo := xaeSplitContractsLoop(rem, nil, nil, nil)
			reqs := append(preqs, alAt(cinfo, 0))
			ens0 := alAt(cinfo, 1)
			ens := func() any { if (rpred == nil) { return ens0 }; return alCons(rpred, ens0) }()
			decs := alAt(cinfo, 2)
			body := alAt(cinfo, 3)
			_bchk := xaeValidateExprsTypes(body, smap, tpset, effset)
			_qchk := xaeValidateExprsTypes(reqs, smap, tpset, effset)
			_echk := xaeValidateExprsTypes(ens, smap, tpset, effset)
			_dchk := xaeValidateExprsTypes(decs, smap, tpset, effset)
			clenv := func() any { if ((!(alLen(tpset) == 0)) || (!(alLen(effset) == 0))) { return alCons(alCons(alSym("__xa_tscope"), alCons(tpset, effset)), lenv) }; return lenv }()
			clo := xaeMakeCloT(
				params,
				body,
				clenv,
				genv,
				alStr(fname),
				reqs,
				ens,
				decs,
				xaeOptPts(xaeParamsPtypes(alHead(alTail(args)), tpset, smap)),
				func() any { if alTruthy(hasRet) { return xaeRetMarker(alHead(rpair), tpset, smap) }; return nil }(),
			)
			ng := xaeEnvDefineGlobal(fname, clo, genv)
			return alValues(fname, ng)
		}
	case alSym("export"):
		xaeCheckSymList(args, "export")
		return alValues(nil, genv)
	case alSym("defstruct"), alSym("struct"):
		return xaeEvalDefstruct(args, genv)
	case alSym("data"):
		return xaeEvalData(args, genv)
	case alSym("match"):
		if (!pairp(args)) {
			return xaeRaise("match requires a scrutinee expression")
		} else {
			scrut, ng1 := xaeEvalNtD(alHead(args), lenv, genv, d)
			cls := alTail(args)
			isAdt := xaeIsAdtMatchP(cls, xaeGenvStructs(ng1))
			xaeValidateMatchClauses(cls, ng1, isAdt)
			return xaeEvalMatchClausesD(scrut, cls, lenv, ng1, isAdt, d)
		}
	case alSym("recv-match"):
		return xaeEvalRecvMatchD(args, lenv, genv, d)
	case alSym("module"):
		return xaeRaise("Module error: module must be at top level")
	case alSym("import"):
		return xaeRaise("Module error: import must be at top level")
	case alSym("__xa_vec_lit"):
		return alValues(alApply(vec, args), genv)
	case alSym("__xae_b_vec"), alSym("__xae_b_vecp"), alSym("__xae_b_vec-len"), alSym("__xae_b_vec-ref"), alSym("__xae_b_vec-set"), alSym("__xae_b_eq"), alSym("__xae_b_fx="), alSym("__xae_b_fx>="), alSym("__xae_b_fx<"), alSym("__xae_b_fx-"), alSym("__xae_b_fx+"), alSym("__xae_b_numberp"):
		argVals, ng1 := xaeEvalArgsD(args, lenv, genv, d)
		s := alStr(hd)
		return xaeDispatchBuiltinD(alSym(alSub(s, 8, alLen(s))), argVals, ng1, d)
	case alSym("fxshl"), alSym("fxshr"):
		if (pairp(args) &&
			pairp(alTail(args)) &&
			(alTail(alTail(args)) == nil) &&
			numberp(alHead(alTail(args))) &&
			(!alTruthy(xaeFix61p(alHead(alTail(args)))))) {
			return xaeEvalRawD([]any{hd, alHead(args), alMod(alHead(alTail(args)), 64)}, lenv, genv, d)
		} else {
			return xaeEvalCallSlow(hd, args, lenv, genv, d)
		}
	default:
		return xaeEvalCallSlow(hd, args, lenv, genv, d)
	}
}

// Short-circuiting logical conjunction threading unboxed depth `d` and preserving tail position on the final form.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalAndD(args any, lenv any, genv any, d int64) any {
	if (args == nil) {
		return alValues(true, genv)
	} else if (alTail(args) == nil) {
		return xaeEvalRawD(alHead(args), lenv, genv, d)
	} else {
		v, ng := xaeEvalNtD(alHead(args), lenv, genv, d)
		if (v == nil) {
			return alValues(nil, ng)
		} else {
			return xaeEvalAndD(alTail(args), lenv, ng, d)
		}
	}
}

// Short-circuiting logical disjunction threading unboxed depth `d` and preserving tail position on the final form.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalOrD(args any, lenv any, genv any, d int64) any {
	if (args == nil) {
		return alValues(nil, genv)
	} else if (alTail(args) == nil) {
		return xaeEvalRawD(alHead(args), lenv, genv, d)
	} else {
		v, ng := xaeEvalNtD(alHead(args), lenv, genv, d)
		if alTruthy(v) {
			return alValues(v, ng)
		} else {
			return xaeEvalOrD(alTail(args), lenv, ng, d)
		}
	}
}

// Evaluates cond clauses sequentially with explicit unboxed depth `d` and tail-position body evaluation.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalCondClausesD(cls any, lenv any, genv any, d int64) any {
	if (cls == nil) {
		return alValues(nil, genv)
	} else if pairp(cls) {
		cl := alHead(cls)
		if (!pairp(cl)) {
			return xaeRaise("Empty cond clause")
		} else {
			tst := alHead(cl)
			body := alTail(cl)
			if alTruthy(xaeCondDefaultP(tst, lenv, genv)) {
				if (body == nil) {
					return alValues(true, genv)
				} else {
					return xaeEvalSeqD(body, lenv, genv, d)
				}
			} else {
				cv, ng := xaeEvalNtD(tst, lenv, genv, d)
				if alTruthy(cv) {
					if (body == nil) {
						return alValues(cv, ng)
					} else {
						return xaeEvalSeqD(body, lenv, ng, d)
					}
				} else {
					return xaeEvalCondClausesD(alTail(cls), lenv, ng, d)
				}
			}
		}
	} else {
		return xaeRaise("Malformed cond clauses")
	}
}

// Dispatches case clauses in order with explicit unboxed depth `d` and tail-position body evaluation.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalCaseClausesD(key any, cls any, lenv any, genv any, d int64) any {
	if (cls == nil) {
		return alValues(nil, genv)
	} else if pairp(cls) {
		cl := alHead(cls)
		if (!pairp(cl)) {
			return xaeRaise("Empty or malformed case clause")
		} else {
			chd := alHead(cl)
			cbody := alTail(cl)
			hit := func() any {
				if (alEq(chd, alSym("else")) || alEq(chd, true)) {
					return true
				} else if alTruthy(xaeCaseFloatKeyP(chd)) {
					return xaeRaise("Float literal not allowed as a case key (case keys are symbols, integers and strings; compare floats with f64= in an if)")
				} else if pairp(chd) {
					return xaeCaseMatchList(key, xaeCaseCheckDatums(chd))
				} else if (chd == nil) {
					return nil
				} else {
					return xaeEqual(key, chd)
				}
			}()
			if alTruthy(hit) {
				if (cbody == nil) {
					return alValues(nil, genv)
				} else {
					return xaeEvalSeqD(cbody, lenv, genv, d)
				}
			} else {
				return xaeEvalCaseClausesD(key, alTail(cls), lenv, genv, d)
			}
		}
	} else {
		return xaeRaise("Malformed case clauses")
	}
}

// Dispatches all Alien special forms and falls back to symbol lookup plus tail-call application.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalSpecial(hd any, args any, lenv any, genv any) any {
	return xaeEvalSpecialD(hd, args, lenv, genv, xaeGenvDepth(genv))
}

// Evaluates quasiquoted vector elements at nesting depth, handling ,@ splicing at depth 0.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalQqVecLoop(v any, i any, n any, depth any, lenv any, genv any, acc any) (any, any) {
	if (i >= n) {
		return alApply(vec, reverse(acc)), genv
	} else {
		el := alAt(v, i)
		if ((depth == 0) && pairp(el) && alEq(alHead(el), alSym("unquote-splicing"))) {
			if (!(pairp(alTail(el)) && (alTail(alTail(el)) == nil))) {
				return xaeRaise("Malformed unquote-splicing: expects 1 argument")
			} else {
				sp, ng1 := xaeEvalNt(alHead(alTail(el)), lenv, genv)
				xaeCheckProperList(sp, "unquote-splicing")
				return xaeEvalQqVecLoop(v, alWrap((i + 1)), n, depth, lenv, ng1, append(reverse(sp), acc))
			}
		} else {
			ev, ng1 := xaeEvalQq(el, depth, lenv, genv)
			return xaeEvalQqVecLoop(v, alWrap((i + 1)), n, depth, lenv, ng1, alCons(ev, acc))
		}
	}
}

// Evaluates quasiquote templates tracking nesting depth for nested `, ,, and ,@ forms and vector literals.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalQq(form any, depth any, lenv any, genv any) any {
	if vecp(form) {
		return xaeEvalQqVecLoop(form, 0, alLen(form), depth, lenv, genv, nil)
	} else if (!pairp(form)) {
		return alValues(form, genv)
	} else {
		hd := alHead(form)
		tl := alTail(form)
		if ((depth == 0) && alEq(hd, alSym("__xa_vec_lit"))) {
			els, ng := xaeEvalQq(tl, 0, lenv, genv)
			xaeCheckProperList(els, "quasiquote vector")
			return alValues(alApply(vec, els), ng)
		} else if alEq(hd, alSym("unquote")) {
			if (!(pairp(tl) && (alTail(tl) == nil))) {
				return xaeRaise("Malformed unquote: expects 1 argument")
			} else if (depth == 0) {
				return xaeEvalNt(alHead(tl), lenv, genv)
			} else {
				v, ng := xaeEvalQq(alHead(tl), alWrap((depth - 1)), lenv, genv)
				return alValues([]any{alSym("unquote"), v}, ng)
			}
		} else if alEq(hd, alSym("unquote-splicing")) {
			if (!(pairp(tl) && (alTail(tl) == nil))) {
				return xaeRaise("Malformed unquote-splicing: expects 1 argument")
			} else if (depth == 0) {
				return xaeRaise("unquote-splicing (,@) only valid inside list quasiquote")
			} else {
				v, ng := xaeEvalQq(alHead(tl), alWrap((depth - 1)), lenv, genv)
				return alValues([]any{alSym("unquote-splicing"), v}, ng)
			}
		} else if alEq(hd, alSym("quasiquote")) {
			if (!(pairp(tl) && (alTail(tl) == nil))) {
				return xaeRaise("Malformed quasiquote: expects 1 argument")
			} else {
				v, ng := xaeEvalQq(alHead(tl), alWrap((depth + 1)), lenv, genv)
				return alValues([]any{alSym("quasiquote"), v}, ng)
			}
		} else if ((depth == 0) && pairp(hd) && alEq(alHead(hd), alSym("unquote-splicing"))) {
			if (!(pairp(alTail(hd)) && (alTail(alTail(hd)) == nil))) {
				return xaeRaise("Malformed unquote-splicing: expects 1 argument")
			} else {
				sp, ng1 := xaeEvalNt(alHead(alTail(hd)), lenv, genv)
				xaeCheckProperList(sp, "unquote-splicing")
				rest, ng2 := xaeEvalQq(tl, 0, lenv, ng1)
				return alValues(append(sp, rest), ng2)
			}
		} else {
			a, ng1 := xaeEvalQq(hd, depth, lenv, genv)
			d, ng2 := xaeEvalQq(tl, depth, lenv, ng1)
			return alValues(alCons(a, d), ng2)
		}
	}
}

// Returns true iff a value is nil or a nil-terminated pair chain.
func xaeProperListP(xs any) any {
	if (xs == nil) {
		return true
	} else if pairp(xs) {
		return xaeProperListP(alTail(xs))
	} else {
		return nil
	}
}

// Rejects special forms and reserved keywords as ->> thread-last step heads for compiler parity.
func xaeThreadBadHeadP(hn any) any {
	return (alEqual(hn, "quote") ||
		alEqual(hn, "quasiquote") ||
		alEqual(hn, "unquote") ||
		alEqual(hn, "unquote-splicing") ||
		alEqual(hn, "defmacro") ||
		alEqual(hn, "__xa_vec_lit") ||
		alEqual(hn, "if") ||
		alEqual(hn, "cond") ||
		alEqual(hn, "case") ||
		alEqual(hn, "match") ||
		alEqual(hn, "recv-match") ||
		alEqual(hn, "let") ||
		alEqual(hn, "let*") ||
		alEqual(hn, "par-let") ||
		alEqual(hn, "mv-let") ||
		alEqual(hn, "bind") ||
		alEqual(hn, "lambda") ||
		alEqual(hn, "progn") ||
		alEqual(hn, "and") ||
		alEqual(hn, "or") ||
		alEqual(hn, "def") ||
		alEqual(hn, "defun") ||
		alEqual(hn, "def-") ||
		alEqual(hn, "defun-local") ||
		alEqual(hn, "struct") ||
		alEqual(hn, "defstruct") ||
		alEqual(hn, "data") ||
		alEqual(hn, "module") ||
		alEqual(hn, "import") ||
		alEqual(hn, "export") ||
		alEqual(hn, "setq") ||
		alEqual(hn, "defvar") ||
		alEqual(hn, "while") ||
		alEqual(hn, "with-arena") ||
		alEqual(hn, "catch-return") ||
		alEqual(hn, "return-val") ||
		alEqual(hn, "values") ||
		alEqual(hn, "future") ||
		alEqual(hn, "map") ||
		alEqual(hn, "->>"))
}

// Validates that a single ->> pipeline step is a callable symbol or proper list with an allowed head.
func xaeThreadValidateStep(step any) any {
	if symbolp(step) {
		if ((step == nil) || alTruthy(xaeThreadBadHeadP(stringDowncase(alStr(step))))) {
			return xaeRaise(alCat("Invalid ->> step: ", xaeFormatSexp(step)))
		} else {
			return true
		}
	} else if (pairp(step) && alTruthy(xaeProperListP(step))) {
		shd := alHead(step)
		if (pairp(shd) || (symbolp(shd) && (!alTruthy(xaeThreadBadHeadP(stringDowncase(alStr(shd))))))) {
			return true
		} else {
			return xaeRaise(alCat("Invalid ->> step: ", xaeFormatSexp(step)))
		}
	} else {
		return xaeRaise(alCat("Invalid ->> step: ", xaeFormatSexp(step)))
	}
}

// Validates every step in a ->> pipeline before evaluating its seed expression.
func xaeThreadValidateSteps(steps any) any {
	if (steps == nil) {
		return true
	} else {
		xaeThreadValidateStep(alHead(steps))
		return xaeThreadValidateSteps(alTail(steps))
	}
}

// Rewrites one ->> step by appending the quoted prior result as its final argument.
func xaeThreadBuildStep(step any, val any) any {
	_chk := xaeThreadValidateStep(step)
	qval := []any{alSym("quote"), val}
	if symbolp(step) {
		return []any{step, qval}
	} else {
		return append(step, []any{qval})
	}
}

// Evaluates a ->> pipeline step-by-step with explicit unboxed depth `d`, preserving tail position on the final step.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalThreadStepsD(steps any, val any, lenv any, genv any, d int64) any {
	if (alTail(steps) == nil) {
		return xaeEvalRawD(xaeThreadBuildStep(alHead(steps), val), lenv, genv, d)
	} else {
		nv, ng1 := xaeEvalNtD(xaeThreadBuildStep(alHead(steps), val), lenv, genv, d)
		return xaeEvalThreadStepsD(alTail(steps), nv, lenv, ng1, d)
	}
}

// Evaluates a ->> pipeline step-by-step while preserving tail position for the final step.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalThreadSteps(steps any, val any, lenv any, genv any) any {
	return xaeEvalThreadStepsD(steps, val, lenv, genv, xaeGenvDepth(genv))
}

// Core tail-position expression evaluator threading unboxed depth `d` without per-subexpression genv copies.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalRawD(expr any, lenv any, genv any, d int64) any {
	if symbolp(expr) {
		return alValues(xaeEnvLookup(expr, lenv, genv), genv)
	} else if (!pairp(expr)) {
		return alValues(expr, genv)
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		if symbolp(hd) {
			return xaeEvalSpecialD(hd, args, lenv, genv, d)
		} else {
			fn, ng1 := xaeEvalNtD(hd, lenv, genv, d)
			argVals, ng2 := xaeEvalArgsD(args, lenv, ng1, d)
			return xaeApplyTailD(fn, argVals, ng2, d)
		}
	}
}

// Core tail-position expression evaluator returning raw values (including multi-value envelopes) and updated genv.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalRaw(expr any, lenv any, genv any) any {
	return xaeEvalRawD(expr, lenv, genv, xaeGenvDepth(genv))
}

// Evaluates a top-level progn body sequentially, dispatching nested top-level type declarations via xae-eval.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalTopProgn(forms any, genv any, last any) (any, any) {
	if (forms == nil) {
		return last, genv
	} else {
		v, ng := xaeEval(alHead(forms), genv)
		return xaeEvalTopProgn(alTail(forms), ng, v)
	}
}

// Top-level single-value expression evaluator in an empty lexical environment, dispatching top-level type aliases.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEval(expr any, genv any) any {
	if (pairp(expr) && symbolp(alHead(expr)) && alEq(alHead(expr), alSym("type"))) {
		return xaeEvalType(alTail(expr), genv)
	} else if (pairp(expr) &&
		symbolp(alHead(expr)) &&
		alEq(alHead(expr), alSym("progn")) &&
		alTruthy(xaeProperListP(expr))) {
		return xaeEvalTopProgn(alTail(expr), genv, nil)
	} else {
		return xaeEvalNt(expr, nil, genv)
	}
}

// Wraps a generated builtin argument expression in the matching xae-expect-* runtime type guard.
func xaeBmacWrapArg(expr any, kind any, bname any) any {
	__xar_case_k := kind
	switch __xar_case_k {
	case alSym("any"):
		return expr
	case alSym("str"):
		return []any{alSym("xae-expect-str"), expr, bname}
	case alSym("int"):
		return []any{alSym("xae-expect-int"), expr, bname}
	case alSym("idx"):
		return []any{alSym("xae-expect-idx"), expr, bname}
	case alSym("vec"):
		return []any{alSym("xae-expect-vec"), expr, bname}
	case alSym("map"):
		return []any{alSym("xae-expect-map"), expr, bname}
	case alSym("pid"):
		return []any{alSym("xae-expect-pid"), expr, bname}
	case alSym("slice"):
		return []any{alSym("xae-expect-slice"), expr, bname}
	case alSym("f64"):
		return []any{alSym("xae-expect-f64"), expr, bname}
	case alSym("f64num"):
		return []any{alSym("xae-expect-f64num"), expr, bname}
	case alSym("f64num-f64"):
		return []any{alSym("f64"), []any{alSym("xae-expect-f64num"), expr, bname}}
	case alSym("f64vec"):
		return []any{alSym("xae-expect-f64vec"), expr, bname}
	case alSym("i64vec"):
		return []any{alSym("xae-expect-i64vec"), expr, bname}
	case alSym("f32vec"):
		return []any{alSym("xae-expect-f32vec"), expr, bname}
	case alSym("i32vec"):
		return []any{alSym("xae-expect-i32vec"), expr, bname}
	case alSym("u8vec"):
		return []any{alSym("xae-expect-u8vec"), expr, bname}
	case alSym("i32"):
		return []any{alSym("xae-expect-i32"), expr, bname}
	case alSym("u8"):
		return []any{alSym("xae-expect-u8"), expr, bname}
	case alSym("pvec"):
		return []any{alSym("xae-expect-pvec"), expr, bname}
	default:
		panic(alCat("Unknown xae-def-b arg kind: ", alStr(kind)))
	}
}

// Builds a 0-to-3-arg builtin handler def with arity checking, argument guards, and optional capability annotation.
func xaeBmacBuild(fname any, bname any, caps any, op any, kinds any, asym any, gsym any) any {
	body := func() any {
		if (kinds == nil) {
			return []any{[]any{alSym("xae-arity0"), asym, bname}, []any{op}}
		} else if (alTail(kinds) == nil) {
			return []any{[]any{op, xaeBmacWrapArg([]any{alSym("xae-arity1"), asym, bname}, alHead(kinds), bname)}}
		} else if (alTail(alTail(kinds)) == nil) {
			return []any{
				[]any{alSym("xae-arity2"), asym, bname},
				[]any{
					op,
					xaeBmacWrapArg([]any{alSym("car"), asym}, alHead(kinds), bname),
					xaeBmacWrapArg([]any{alSym("cadr"), asym}, alHead(alTail(kinds)), bname),
				},
			}
		} else if (alTail(alTail(alTail(kinds))) == nil) {
			return []any{
				[]any{alSym("xae-arity3"), asym, bname},
				[]any{
					op,
					xaeBmacWrapArg([]any{alSym("car"), asym}, alHead(kinds), bname),
					xaeBmacWrapArg([]any{alSym("cadr"), asym}, alHead(alTail(kinds)), bname),
					xaeBmacWrapArg([]any{alSym("nth"), 2, asym}, nth(2, kinds), bname),
				},
			}
		} else {
			panic(alCat("Unsupported xae-def-b arity for ", bname))
		}
	}()
	if (caps == nil) {
		return alCons(alSym("def"), alCons(fname, alCons([]any{asym, gsym}, body)))
	} else {
		return alCons(alSym("def"), alCons(fname, alCons([]any{asym, gsym}, alCons(caps, body))))
	}
}

// Defines a pure 0-to-3-arg builtin handler delegating to a native Alien primitive after arity/type checks.
// macro
func xaeDefB(fname any, bname any, op any, kinds ...any) any {
	return xaeBmacBuild(fname, bname, nil, op, kinds, alQuasiquote(alSym("a#")), alQuasiquote(alSym("g#")))
}

// Defines a capability-annotated 0-to-3-arg builtin handler delegating to a native Alien primitive.
// macro
func xaeDefBCap(fname any, bname any, caps any, op any, kinds ...any) any {
	return xaeBmacBuild(
		fname,
		bname,
		caps,
		op,
		kinds,
		alQuasiquote(alSym("a#")),
		alQuasiquote(alSym("g#")),
	)
}

// Defines a 2-arg indexed-read builtin supporting negative indexing and caller-specific out-of-bounds errors.
// macro
func xaeDefBRef(fname any, bname any, ckind any, ikind any, lenFn any, refFn any) any {
	asym := alQuasiquote(alSym("a#"))
	gsym := alQuasiquote(alSym("g#"))
	cExpr := xaeBmacWrapArg([]any{alSym("car"), asym}, ckind, bname)
	iExpr := xaeBmacWrapArg([]any{alSym("cadr"), asym}, ikind, bname)
	isPvec := alEqual(bname, "pvec-ref")
	oobExpr := func() any { if alTruthy(isPvec) { return []any{alSym("xae-raise-nonl"), "pvec-ref: index out of bounds"} }; return []any{alSym("xae-raise"), "Index out of bounds"} }()
	return alQuasiquote(alList(alSym("def"), alUnquote(fname), alList(alUnquote(asym), alUnquote(gsym)), alList(alSym("xae-arity2"), alUnquote(asym), alUnquote(bname)), alList(alSym("let*"), alList(alList(alSym("v#"), alUnquote(cExpr)), alList(alSym("idx#"), alUnquote(iExpr)), alList(alSym("n#"), alList(alUnquote(lenFn), alSym("v#"))), alList(alSym("ridx#"), alList(alSym("if"), alList(alSym("<"), alSym("idx#"), 0), alList(alSym("+"), alSym("idx#"), alSym("n#")), alSym("idx#")))), alList(alSym("if"), alList(alSym("or"), alList(alSym("<"), alSym("ridx#"), 0), alList(alSym(">="), alSym("ridx#"), alSym("n#"))), alUnquote(oobExpr), alList(alUnquote(refFn), alSym("v#"), alSym("ridx#"))))))
}

// Defines a 3-arg indexed-write builtin supporting negative indexing and caller-specific out-of-bounds errors.
// macro
func xaeDefBSet(fname any, bname any, ckind any, vkind any, lenFn any, setFn any) any {
	asym := alQuasiquote(alSym("a#"))
	gsym := alQuasiquote(alSym("g#"))
	cExpr := xaeBmacWrapArg([]any{alSym("car"), asym}, ckind, bname)
	iExpr := []any{alSym("xae-expect-int"), []any{alSym("cadr"), asym}, bname}
	vExpr := xaeBmacWrapArg([]any{alSym("nth"), 2, asym}, vkind, bname)
	isPvec := alEqual(bname, "pvec-set")
	oobExpr := func() any { if alTruthy(isPvec) { return []any{alSym("xae-raise-nonl"), "pvec-set: index out of bounds"} }; return []any{alSym("xae-raise"), "Index out of bounds"} }()
	return alQuasiquote(alList(alSym("def"), alUnquote(fname), alList(alUnquote(asym), alUnquote(gsym)), alList(alSym("xae-arity3"), alUnquote(asym), alUnquote(bname)), alList(alSym("let*"), alList(alList(alSym("v#"), alUnquote(cExpr)), alList(alSym("idx#"), alUnquote(iExpr)), alList(alSym("val#"), alUnquote(vExpr)), alList(alSym("n#"), alList(alUnquote(lenFn), alSym("v#"))), alList(alSym("ridx#"), alList(alSym("if"), alList(alSym("<"), alSym("idx#"), 0), alList(alSym("+"), alSym("idx#"), alSym("n#")), alSym("idx#")))), alList(alSym("if"), alList(alSym("or"), alList(alSym("<"), alSym("ridx#"), 0), alList(alSym(">="), alSym("ridx#"), alSym("n#"))), alUnquote(oobExpr), alList(alUnquote(setFn), alSym("v#"), alSym("ridx#"), alSym("val#"))))))
}

// Defines a binary typed-vector builtin that checks equal vector lengths before delegating to the native op.
// macro
func xaeDefBVeclen2(fname any, bname any, vkind any, lenFn any, op any) any {
	asym := alQuasiquote(alSym("a#"))
	gsym := alQuasiquote(alSym("g#"))
	aExpr := xaeBmacWrapArg([]any{alSym("car"), asym}, vkind, bname)
	bExpr := xaeBmacWrapArg([]any{alSym("cadr"), asym}, vkind, bname)
	mm := func() any { if (alEqual(bname, "f32-vec-add") || alEqual(bname, "i32-vec-add")) { return alCat(bname, " length mismatch") }; return "Index out of bounds" }()
	return alQuasiquote(alList(alSym("def"), alUnquote(fname), alList(alUnquote(asym), alUnquote(gsym)), alList(alSym("xae-arity2"), alUnquote(asym), alUnquote(bname)), alList(alSym("let"), alList(alList(alSym("x#"), alUnquote(aExpr)), alList(alSym("y#"), alUnquote(bExpr))), alList(alSym("if"), alList(alSym("not"), alList(alSym("fx="), alList(alUnquote(lenFn), alSym("x#")), alList(alUnquote(lenFn), alSym("y#")))), alList(alSym("xae-raise"), alUnquote(mm)), alList(alUnquote(op), alSym("x#"), alSym("y#"))))))
}

// Defines a fixed-width binary byte-buffer reader checking offset + width bounds against string length.
// macro
func xaeDefBBytesAt(fname any, bname any, width any, op any) any {
	return alQuasiquote(alList(alSym("def"), alUnquote(fname), alList(alSym("a#"), alSym("g#")), alList(alSym("xae-arity2"), alSym("a#"), alUnquote(bname)), alList(alSym("let*"), alList(alList(alSym("s#"), alList(alSym("xae-expect-str"), alList(alSym("car"), alSym("a#")), alUnquote(bname))), alList(alSym("off#"), alList(alSym("cadr"), alSym("a#"))), alList(alSym("n#"), alList(alSym("len"), alSym("s#")))), alList(alSym("if"), alList(alSym("or"), alList(alSym("not"), alList(alSym("and"), alList(alSym("numberp"), alSym("off#")), alList(alSym("xae-fix61p"), alSym("off#")))), alList(alSym("<"), alSym("off#"), 0), alList(alSym(">"), alList(alSym("+"), alSym("off#"), alUnquote(width)), alSym("n#"))), alList(alSym("xae-raise"), "Index out of bounds"), alList(alUnquote(op), alSym("s#"), alSym("off#"))))))
}

func init() {
	xaeDefB(xaeBCons, "cons", cons, any, any)
}

// Implements nil-tolerant car matching compiled runtime semantics (nil -> nil, non-pair -> error).
func xaeSafeCar(x any, who any) any {
	if (x == nil) {
		return nil
	} else if pairp(x) {
		return alHead(x)
	} else {
		return xaeRaise("Expected pair")
	}
}

// Implements nil-tolerant cdr matching compiled runtime semantics (nil -> nil, non-pair -> error).
func xaeSafeCdr(x any, who any) any {
	if (x == nil) {
		return nil
	} else if pairp(x) {
		return alTail(x)
	} else {
		return xaeRaise("Expected pair")
	}
}

// Builtin handler for car with nil-tolerance and non-pair error parity.
func xaeBCar(args any, genv any) any {
	return xaeSafeCar(xaeArity1(args, "car"), "car")
}

// Builtin handler for cdr with nil-tolerance and non-pair error parity.
func xaeBCdr(args any, genv any) any {
	return xaeSafeCdr(xaeArity1(args, "cdr"), "cdr")
}

// Builtin handler for cadr composing nil-tolerant cdr then car.
func xaeBCadr(args any, genv any) any {
	return xaeSafeCar(xaeSafeCdr(xaeArity1(args, "cadr"), "cadr"), "cadr")
}

// Builtin handler for cddr composing two nil-tolerant cdr steps.
func xaeBCddr(args any, genv any) any {
	return xaeSafeCdr(xaeSafeCdr(xaeArity1(args, "cddr"), "cddr"), "cddr")
}

// Builtin handler for caar composing two nil-tolerant car steps.
func xaeBCaar(args any, genv any) any {
	return xaeSafeCar(xaeSafeCar(xaeArity1(args, "caar"), "caar"), "caar")
}

// Builtin handler for cdar composing nil-tolerant car then cdr.
func xaeBCdar(args any, genv any) any {
	return xaeSafeCdr(xaeSafeCar(xaeArity1(args, "cdar"), "cdar"), "cdar")
}

// Builtin handler for list returning its evaluated argument list directly.
func xaeBList(args any, genv any) any {
	return args
}

func init() {
	xaeDefB(xaeBNull, "null", null, any)
}

func init() {
	xaeDefB(xaeBNot, "not", not, any)
}

func init() {
	xaeDefB(xaeBPairp, "pairp", pairp, any)
}

func init() {
	xaeDefB(xaeBSymbolp, "symbolp", symbolp, any)
}

func init() {
	xaeDefB(xaeBStringp, "stringp", stringp, any)
}

func init() {
	xaeDefB(xaeBNumberp, "numberp", numberp, any)
}

// Builtin handler for functionp that excludes interpreted futures from matching as functions.
func xaeBFunctionp(args any, genv any) any {
	v := xaeArity1(args, "functionp")
	return alAnd(functionp(v), func() any { return (!alTruthy(xaeFuturep(v))) })
}

func init() {
	xaeDefB(xaeBEq, "eq", eq, any, any)
}

// Pushes paired elements of two equal-length vectors with incremented depth onto the equality work stack.
func xaePushEqVec(a []any, b []any, i int64, nd int64, stk []any) []any {
	if (i < 0) {
		return stk
	} else {
		return xaePushEqVec(a, b, alWrap((i - 1)), nd, alCons(alCons(nd, alCons(alAt(a, i), alAt(b, i))), stk))
	}
}

// Scans map keys for one structurally equal to k via xae-equal, returning (cons t key) or nil.
func xaeMapFindEqKey(m map[any]any, k any, ks []any) any {
	if (ks == nil) {
		return nil
	} else if alTruthy(xaeEqual(alHead(ks), k)) {
		return alCons(true, alHead(ks))
	} else {
		return xaeMapFindEqKey(m, k, alTail(ks))
	}
}

// Looks up key k in map m with raw-struct-vs-vec structural key parity, returning default on miss.
func xaeMapGetEq(m map[any]any, k any, default_ any) any {
	hit := alMapGetOr(m, k, xaeUnboundSentinel)
	if (!(alEq(hit, xaeUnboundSentinel))) {
		return hit
	} else if alTruthy(xaeRawStructP(k)) {
		h2 := alMapGetOr(m, xaeRawStructInner(k), xaeUnboundSentinel)
		if (!(alEq(h2, xaeUnboundSentinel))) {
			return h2
		} else {
			return default_
		}
	} else if (vecp(k) || pairp(k) || mapp(k)) {
		found := xaeMapFindEqKey(m, k, mapKeys(m))
		if alTruthy(found) {
			return alGet(m, alTail(found))
		} else {
			return default_
		}
	} else {
		return default_
	}
}

// Tests whether map m contains any key structurally equal to k (including raw-struct/vec pairs).
func xaeMapHasEq(m map[any]any, k any) bool {
	return (!(alEq(xaeMapGetEq(m, k, xaeUnboundSentinel), xaeUnboundSentinel)))
}

// Inserts k -> v into map m while replacing any existing key structurally equal to k.
func xaeMapPutEq(m map[any]any, k any, v any) map[any]any {
	if alHas(m, k) {
		return alPut(m, k, v)
	} else if alTruthy(xaeRawStructP(k)) {
		iv := xaeRawStructInner(k)
		if alHas(m, iv) {
			return alPut(alDel(m, iv), k, v)
		} else {
			return alPut(m, k, v)
		}
	} else if (vecp(k) || pairp(k) || mapp(k)) {
		found := xaeMapFindEqKey(m, k, mapKeys(m))
		if alTruthy(found) {
			return alPut(alDel(m, alTail(found)), k, v)
		} else {
			return alPut(m, k, v)
		}
	} else {
		return alPut(m, k, v)
	}
}

// Removes any key structurally equal to k from map m, matching AOT raw-struct/vec map key hashing.
func xaeMapDelEq(m map[any]any, k any) map[any]any {
	if alHas(m, k) {
		return alDel(m, k)
	} else if alTruthy(xaeRawStructP(k)) {
		iv := xaeRawStructInner(k)
		if alHas(m, iv) {
			return alDel(m, iv)
		} else {
			return m
		}
	} else if (vecp(k) || pairp(k) || mapp(k)) {
		found := xaeMapFindEqKey(m, k, mapKeys(m))
		if alTruthy(found) {
			return alDel(m, alTail(found))
		} else {
			return m
		}
	} else {
		return m
	}
}

// Pushes paired map values with incremented depth onto the equality work stack, returning nil on missing key.
func xaePushEqMap(ma map[any]any, mb map[any]any, ks []any, nd int64, stk []any) any {
	if (ks == nil) {
		return alCons(true, stk)
	} else {
		k := alHead(ks)
		vb := xaeMapGetEq(mb, k, xaeUnboundSentinel)
		if alEq(vb, xaeUnboundSentinel) {
			return nil
		} else {
			return xaePushEqMap(ma, mb, alTail(ks), nd, alCons(alCons(nd, alCons(alGet(ma, k), vb)), stk))
		}
	}
}

// Checks pointer identity membership (eq) in a list without triggering structural hashing or equality.
func xaeMemq(x any, xs []any) bool {
	if (xs == nil) {
		return nil
	} else if alEq(x, alHead(xs)) {
		return true
	} else {
		return xaeMemq(x, alTail(xs))
	}
}

// Iteratively compares depth-tagged pairs on stk matching AOT rt_equal_bool (512 depth limit, DAG-safe eq self-memo,
// IEEE NaN != NaN, and raw-struct vs boxed-vec structural equality).
func xaeEqualLoop(stk []any, okSelf []any, okCnt int64) bool {
	if (stk == nil) {
		return true
	} else {
		ent := alHead(stk)
		rem := alTail(stk)
		d := alHead(ent)
		p := alTail(ent)
		if (d < 0) {
			if (okCnt < 1024) {
				return xaeEqualLoop(rem, alCons(p, okSelf), alWrap((okCnt + 1)))
			} else {
				return xaeEqualLoop(rem, okSelf, okCnt)
			}
		} else if (d > 512) {
			return xaeRaise("Maximum recursion depth exceeded")
		} else {
			a := alHead(p)
			b := alTail(p)
			if (alEq(a, b) && ((a == nil) || symbolp(a) || stringp(a) || (numberp(a) && (!f64p(a))))) {
				return xaeEqualLoop(rem, okSelf, okCnt)
			} else if (alEq(a, b) && alTruthy(xaeMemq(a, okSelf))) {
				return xaeEqualLoop(rem, okSelf, okCnt)
			} else {
				aa := func() any { if alTruthy(xaeRawStructP(a)) { return xaeRawStructInner(a) }; return a }()
				bb := func() any { if alTruthy(xaeRawStructP(b)) { return xaeRawStructInner(b) }; return b }()
				rem2 := func() any { if alEq(a, b) { return alCons(alCons(-1, a), rem) }; return rem }()
				if (pairp(aa) && pairp(bb)) {
					nd := alWrap((d + 1))
					return xaeEqualLoop(
						alCons(alCons(nd, alCons(alHead(aa), alHead(bb))), alCons(alCons(nd, alCons(alTail(aa), alTail(bb))), rem2)),
						okSelf,
						okCnt,
					)
				} else if (vecp(aa) && vecp(bb)) {
					if (alLen(aa) == alLen(bb)) {
						return xaeEqualLoop(
							xaePushEqVec(aa, bb, alWrap((alLen(aa) - 1)), alWrap((d + 1)), rem2),
							okSelf,
							okCnt,
						)
					} else {
						panic("non-exhaustive")
					}
				} else if (mapp(aa) && mapp(bb)) {
					if (alLen(aa) == alLen(bb)) {
						pushed := xaePushEqMap(aa, bb, mapKeys(aa), alWrap((d + 1)), rem2)
						if alTruthy(pushed) {
							return xaeEqualLoop(alTail(pushed), okSelf, okCnt)
						} else {
							panic("non-exhaustive")
						}
					} else {
						panic("non-exhaustive")
					}
				} else if alEqual(aa, bb) {
					return xaeEqualLoop(rem, okSelf, okCnt)
				} else {
					return nil
				}
			}
		}
	}
}

// Structural equality matching AOT semantics (512 recursion depth limit, DAG-safe NaN, raw-struct vs boxed-vec parity).
func xaeEqual(a any, b any) bool {
	return xaeEqualLoop([]any{alCons(1, alCons(a, b))}, nil, 0)
}

func init() {
	xaeDefB(xaeBEqual, "equal", xaeEqual, any, any)
}

// Validates that all non-final arguments to append are proper lists.
func xaeAppendCheckPrefix(xs any) any {
	if (alTail(xs) == nil) {
		return true
	} else {
		xaeCheckProperList(alHead(xs), "append")
		return xaeAppendCheckPrefix(alTail(xs))
	}
}

// Checks prefix arguments for >1030-arg append calls with compiled-runtime type error parity.
func xaeAppendChkLongRev(rxs any) any {
	if (rxs == nil) {
		return true
	} else {
		a := alHead(rxs)
		if ((a == nil) || pairp(a)) {
			return xaeAppendChkLongRev(alTail(rxs))
		} else {
			return xaeRaise(alCat("append expects lists, got ", xaeTypeName(a)))
		}
	}
}

// Builtin handler for append matching compiled non-list tolerance for <=1030 args and strict checks above.
func xaeBAppend(args any, genv any) any {
	if (args == nil) {
		return nil
	} else if alTruthy(xaeLenGtP(args, 1030)) {
		xaeAppendChkLongRev(alTail(reverse(args)))
		return alApply(append, args)
	} else {
		return alApply(append, args)
	}
}

func init() {
	xaeDefB(xaeBReverse, "reverse", reverse, any)
}

func init() {
	xaeDefB(xaeBLength, "length", length, any)
}

// Walks a list up to index idx, tolerating non-list tails by returning nil for out-of-range positions.
func xaeNthWalk(idx any, cur any) any {
	if ((idx <= 0) || (!pairp(cur))) {
		if ((idx == 0) && pairp(cur)) {
			return alHead(cur)
		} else {
			return nil
		}
	} else {
		return xaeNthWalk((idx - 1), alTail(cur))
	}
}

// Builtin handler for nth rejecting BigInt indices and returning nil for negative or out-of-bounds indices.
func xaeBNth(args any, genv any) any {
	xaeArity2(args, "nth")
	idx := xaeExpectIdx(alHead(args), "nth")
	lst := alHead(alTail(args))
	if (idx < 0) {
		return nil
	} else {
		return xaeNthWalk(idx, lst)
	}
}

// Builtin handler for polymorphic sequence indexing across vectors, strings (with negative index), and lists.
func xaeBElt(args any, genv any) any {
	xaeArity2(args, "elt")
	seq := alHead(args)
	idx := xaeExpectIdx(alHead(alTail(args)), "elt")
	if vecp(seq) {
		return xaeBVecRef(args, genv)
	} else if stringp(seq) {
		n := alLen(seq)
		ridx := func() any { if (idx < 0) { return (idx + n) }; return idx }()
		if ((ridx < 0) || (ridx >= n)) {
			return xaeRaise("Index out of bounds")
		} else {
			return stringRef(seq, ridx)
		}
	} else {
		if (idx < 0) {
			return nil
		} else {
			return xaeNthWalk(idx, seq)
		}
	}
}

// Tail-recursively searches an alist using xae-equal, skipping non-pair entries for AOT parity.
func xaeAssocLoop(k any, xs any) any {
	if (!pairp(xs)) {
		return nil
	} else if (pairp(alHead(xs)) && alTruthy(xaeEqual(caar(xs), k))) {
		return alHead(xs)
	} else {
		return xaeAssocLoop(k, alTail(xs))
	}
}

// Tail-recursively searches a list tail for an element matching k via xae-equal, tolerating non-list tails.
func xaeMemberLoop(k any, xs any) any {
	if (!pairp(xs)) {
		return nil
	} else if alTruthy(xaeEqual(alHead(xs), k)) {
		return xs
	} else {
		return xaeMemberLoop(k, alTail(xs))
	}
}

func init() {
	xaeDefB(xaeBAssoc, "assoc", xaeAssocLoop, any, any)
}

func init() {
	xaeDefB(xaeBMember, "member", xaeMemberLoop, any, any)
}

// Validates that a value is an f64 float, raising a descriptive type error otherwise.
func xaeExpectF64(v any, name any) any {
	if f64p(v) {
		return v
	} else {
		return xaeRaise(alCat("expected an f64 value, got ", xaeTypeName(v)))
	}
}

// Accumulates variadic integer addition while type-checking each operand.
func xaeAddLoop(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaeAddLoop(alTail(xs), (acc + xaeExpectInt(alHead(xs), "+")))
	}
}

// Accumulates variadic f64 addition after binary float dispatch.
func xaeF64AddLoop(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaeF64AddLoop(alTail(xs), (acc + xaeExpectF64(alHead(xs), "+")))
	}
}

// Builtin handler for + supporting 0-arg identity, arbitrary-precision ints, and 2+-arg f64 addition.
func xaeBAdd(args any, genv any) any {
	if (args == nil) {
		return 0
	} else if (alTail(args) == nil) {
		return xaeExpectInt(alHead(args), "+")
	} else if (f64p(alHead(args)) && f64p(alHead(alTail(args)))) {
		return xaeF64AddLoop(alTail(alTail(args)), (alHead(args) + alHead(alTail(args))))
	} else {
		return xaeAddLoop(args, 0)
	}
}

// Accumulates variadic integer subtraction while type-checking each operand.
func xaeSubLoop(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaeSubLoop(alTail(xs), (acc - xaeExpectInt(alHead(xs), "-")))
	}
}

// Accumulates variadic f64 subtraction after binary float dispatch.
func xaeF64SubLoop(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaeF64SubLoop(alTail(xs), (acc - xaeExpectF64(alHead(xs), "-")))
	}
}

// Builtin handler for - supporting unary integer negation and variadic integer or f64 subtraction.
func xaeBSub(args any, genv any) any {
	if (args == nil) {
		return xaeRaise("Arity mismatch")
	} else {
		a0 := alHead(args)
		if (alTail(args) == nil) {
			return (0 - xaeExpectInt(a0, "-"))
		} else if (f64p(a0) && f64p(alHead(alTail(args)))) {
			return xaeF64SubLoop(alTail(alTail(args)), (a0 - alHead(alTail(args))))
		} else {
			return xaeSubLoop(alTail(args), xaeExpectInt(a0, "-"))
		}
	}
}

// Accumulates variadic integer multiplication while type-checking each operand.
func xaeMulLoop(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaeMulLoop(alTail(xs), (acc * xaeExpectInt(alHead(xs), "*")))
	}
}

// Accumulates variadic f64 multiplication after binary float dispatch.
func xaeF64MulLoop(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaeF64MulLoop(alTail(xs), (acc * xaeExpectF64(alHead(xs), "*")))
	}
}

// Builtin handler for * supporting 0-arg identity, arbitrary-precision ints, and 2+-arg f64 products.
func xaeBMul(args any, genv any) any {
	if (args == nil) {
		return 1
	} else if (alTail(args) == nil) {
		return xaeExpectInt(alHead(args), "*")
	} else if (f64p(alHead(args)) && f64p(alHead(alTail(args)))) {
		return xaeF64MulLoop(alTail(alTail(args)), (alHead(args) * alHead(alTail(args))))
	} else {
		return xaeMulLoop(args, 1)
	}
}

// Builtin handler for / dispatching f64 division vs exact integer division with zero-divisor error.
func xaeBDiv(args any, genv any) any {
	xaeArity2(args, "/")
	if (f64p(alHead(args)) && f64p(alHead(alTail(args)))) {
		return (alHead(args) / alHead(alTail(args)))
	} else {
		a := xaeExpectInt(alHead(args), "/")
		b := xaeExpectInt(alHead(alTail(args)), "/")
		if (b == 0) {
			return xaeRaise("Division by zero")
		} else {
			return alDiv(a, b)
		}
	}
}

// Builtin handler for mod enforcing integer operands and raising Division by zero on 0 divisor.
func xaeBMod(args any, genv any) any {
	xaeArity2(args, "mod")
	a := xaeExpectInt(alHead(args), "mod")
	b := xaeExpectInt(alHead(alTail(args)), "mod")
	if (b == 0) {
		return xaeRaise("Division by zero")
	} else {
		return alMod(a, b)
	}
}

// Builtin handler for < dispatching f64 comparison when both operands are f64, else integer comparison.
func xaeBLt(args any, genv any) any {
	xaeArity2(args, "<")
	if (f64p(alHead(args)) && f64p(alHead(alTail(args)))) {
		return (alHead(args) < alHead(alTail(args)))
	} else {
		return (xaeExpectInt(alHead(args), "<") < xaeExpectInt(alHead(alTail(args)), "<"))
	}
}

// Builtin handler for > dispatching f64 comparison when both operands are f64, else integer comparison.
func xaeBGt(args any, genv any) any {
	xaeArity2(args, ">")
	if (f64p(alHead(args)) && f64p(alHead(alTail(args)))) {
		return (alHead(args) > alHead(alTail(args)))
	} else {
		return (xaeExpectInt(alHead(args), ">") > xaeExpectInt(alHead(alTail(args)), ">"))
	}
}

func init() {
	xaeDefB(xaeBLe, "<=", LtEq, int, int)
}

func init() {
	xaeDefB(xaeBGe, ">=", GtEq, int, int)
}

// Builtin handler for = dispatching IEEE f64= when both operands are f64, else integer equality.
func xaeBNumEq(args any, genv any) any {
	xaeArity2(args, "=")
	if (f64p(alHead(args)) && f64p(alHead(alTail(args)))) {
		return (alHead(args) == alHead(alTail(args)))
	} else {
		return (xaeExpectInt(alHead(args), "=") == xaeExpectInt(alHead(alTail(args)), "="))
	}
}

func init() {
	xaeDefB(xaeBStringLength, "string-length", len, str)
}

func init() {
	xaeDefBRef(xaeBStringRef, "string-ref", str, idx, len, stringRef)
}

func init() {
	xaeDefB(xaeBSubstring, "substring", sub, str, idx, idx)
}

// Builtin handler for string-append using compiler-parity >1030-arg diagnostics and bytes-concat.
func xaeBStringAppend(args any, genv any) any {
	if alTruthy(xaeLenGtP(args, 1030)) {
		xaeCheckStrListLong(args)
	} else {
		xaeCheckStrList(args, "string-append")
	}
	return bytesConcat(args)
}

func init() {
	xaeDefB(xaeBSha256, "sha256", sha256, str)
}

func init() {
	xaeDefB(xaeBHmacSha256, "hmac-sha256", hmacSha256, str, str)
}

func init() {
	xaeDefB(xaeBStringDowncase, "string-downcase", stringDowncase, str)
}

func init() {
	xaeDefB(xaeBCharCode, "char-code", charCode, str)
}

func init() {
	xaeDefB(xaeBStringToSymbol, "string-to-symbol", sym, str)
}

// Builtin handler for symbol-to-string mapping nil to "nil" and rejecting non-symbols with Runtime type error.
func xaeBSymbolToString(args any, genv any) any {
	x := xaeArity1(args, "symbol-to-string")
	if (x == nil) {
		return "nil"
	} else if symbolp(x) {
		return alStr(x)
	} else {
		return xaeRaise("Runtime type error")
	}
}

func init() {
	xaeDefB(xaeBStringToNumber, "string-to-number", int, str)
}

func init() {
	xaeDefB(xaeBNumberToString, "number-to-string", str, int)
}

func init() {
	xaeDefBRef(xaeBCharCodeAt, "char-code-at", str, idx, len, at)
}

// Builtin handler for string-eq-at returning nil for negative or BigInt offsets instead of trapping.
func xaeBStringEqAt(args any, genv any) any {
	xaeArity3(args, "string-eq-at")
	s := xaeExpectStr(alHead(args), "string-eq-at")
	off := xaeExpectInt(alHead(alTail(args)), "string-eq-at")
	pat := xaeExpectStr(nth(2, args), "string-eq-at")
	if ((off < 0) || (!alTruthy(xaeFix61p(off)))) {
		return nil
	} else {
		return stringEqAt(s, off, pat)
	}
}

// Builtin handler for string-find rejecting BigInt start indices and clamping negative starts to 0.
func xaeBStringFind(args any, genv any) any {
	xaeArity3(args, "string-find")
	s := xaeExpectStr(alHead(args), "string-find")
	pat := xaeExpectStr(alHead(alTail(args)), "string-find")
	st := xaeExpectIdx(nth(2, args), "string-find")
	rst := func() any { if (st < 0) { return 0 }; return st }()
	return stringFind(s, pat, rst)
}

// Validates a proper list of strings for string-join and bytes-concat with compiler-parity errors.
func xaeCheckJoinList(xs any) any {
	if (xs == nil) {
		return true
	} else if pairp(xs) {
		if stringp(alHead(xs)) {
			return xaeCheckJoinList(alTail(xs))
		} else {
			return xaeRaise("Expected string")
		}
	} else {
		return xaeRaise("Expected pair")
	}
}

// Builtin handler for string-join checking separator and string-list types before delegating natively.
func xaeBStringJoin(args any, genv any) any {
	xaeArity2(args, "string-join")
	xs := alHead(args)
	sep := alHead(alTail(args))
	if (!stringp(sep)) {
		return xaeRaise("Expected string")
	} else {
		xaeCheckJoinList(xs)
		return stringJoin(xs, sep)
	}
}

// Builtin handler for funcall enforcing >=1 argument and tail-applying the target callable.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeBFuncall(args any, genv any) any {
	if (args == nil) {
		return xaeRaiseArityMin("funcall", 1, 0)
	} else {
		return xaeApplyTail(alHead(args), alTail(args), genv)
	}
}

// Builtin handler for apply flattening prefix args with the final list under the 1030-arg limit.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeBApply(args any, genv any) any {
	if ((args == nil) || (alTail(args) == nil)) {
		return xaeRaiseArityMin("apply", 2, xaeProperListLenLoop(args, 0))
	} else {
		return xaeApplyTail(alHead(args), xaeFlattenApplyArgs(alHead(args), alTail(args), nil, 0), genv)
	}
}

// Builtin handler for read-file verifying file existence via sys-stat before reading bytes.
// !caps: !fs-ro
func xaeBReadFile(args any, genv any) any {
	p := xaeExpectStr(xaeArity1(args, "read-file"), "read-file")
	if (sysStat(p) == nil) {
		return xaeRaise(alCat("read-file failed: ", p))
	} else {
		return readFile(p)
	}
}

func init() {
	xaeDefBCap(xaeBWriteFile, "write-file", Bangfs, writeFile, str, str)
}

func init() {
	xaeDefBCap(xaeBWriteStdout, "write-stdout", Bangio, writeStdout, str)
}

func init() {
	xaeDefBCap(xaeBAppendFile, "append-file", Bangfs, appendFile, str, str)
}

func init() {
	xaeDefBCap(xaeBReadLine, "read-line", Bangio, readLine)
}

func init() {
	xaeDefBCap(xaeBCliArgs, "cli-args", Bangio, cliArgs)
}

func init() {
	xaeDefB(xaeBFormatSexp, "format-sexp", xaeFormatSexp, any)
}

func init() {
	xaeDefB(xaeBFormatProgram, "format-program", xaeFormatProgram, any)
}

// Builtin handler for parse-lisp wrapping reader errors via xae-raise-nonl for compiled xa-try parity.
func xaeBParseLisp(args any, genv any) any {
	src := xaeExpectStr(xaeArity1(args, "parse-lisp"), "parse-lisp")
	res := alCatchReturn(func() any {
		return alCons(xaeOkSentinel, xaeParseLisp(src))
	})
	if (pairp(res) && alEq(alHead(res), xaeOkSentinel)) {
		return alTail(res)
	} else {
		return xaeRaiseNonl(xaeErrText(alTail(res)))
	}
}

// Builtin handler for pure try-parse-lisp returning #(ok forms) or #(err msg) without !try.
func xaeBTryParseLisp(args any, genv any) any {
	src := xaeExpectStr(xaeArity1(args, "try-parse-lisp"), "try-parse-lisp")
	res := alCatchReturn(func() any {
		return alCons(xaeOkSentinel, xaeParseLisp(src))
	})
	if (pairp(res) && alEq(alHead(res), xaeOkSentinel)) {
		return []any{alSym("ok"), alTail(res)}
	} else {
		return []any{alSym("err"), xaeErrText(alTail(res))}
	}
}

// Private stdlib twin of `try-parse-lisp` (reserved by the compiler; lib/result.aln's parse-lisp-result calls it).
func xaeBXaStdParseLispTry(args any, genv any) any {
	return xaeBTryParseLisp(args, genv)
}

// Formats print/print-err/error arguments space-separated (strings unquoted) and tracks the last value.
func xaeFmtPrintItems(args any, acc any, last any) any {
	if (args == nil) {
		return alCons(stringJoin(reverse(acc), " "), last)
	} else {
		x := alHead(args)
		s := func() any { if stringp(x) { return x }; return xaeFormatSexp(x) }()
		return xaeFmtPrintItems(alTail(args), alCons(s, acc), x)
	}
}

// Builtin handler for print writing space-separated formatted args to stdout and returning the last value.
// !caps: !io
func xaeBPrint(args any, genv any) any {
	res := xaeFmtPrintItems(args, nil, nil)
	print(alHead(res))
	return alTail(res)
}

// Builtin handler for print-err writing space-separated formatted args to stderr and returning the last value.
// !caps: !io
func xaeBPrintErr(args any, genv any) any {
	res := xaeFmtPrintItems(args, nil, nil)
	printErr(alHead(res))
	return alTail(res)
}

// Builtin handler for user (error ...) raising a no-trailing-newline error matching compiled runtime output.
func xaeBError(args any, genv any) any {
	res := xaeFmtPrintItems(args, nil, nil)
	return xaeRaiseNonl(alHead(res))
}

// Builtin handler for vec constructing an immutable vector from arbitrary evaluated arguments.
func xaeBVec(args any, genv any) any {
	return alApply(vec, args)
}

// Returns the visible element count of a plain boxed vec or genuine raw-struct wrapper.
func xaeVecLenVal(v []any) int64 {
	return alLen(xaeVecUnwrap(v))
}

// Reads slot idx from a plain boxed vec or genuine raw-struct wrapper.
func xaeVecRefVal(v []any, idx int64) any {
	return alAt(xaeVecUnwrap(v), idx)
}

func init() {
	xaeDefBRef(xaeBVecRef, "vec-ref", vec, int, xaeVecLenVal, xaeVecRefVal)
}

// Builtin handler for vec-set matching AOT raw-struct preservation on representable field writes and widening to boxed vec otherwise.
func xaeBVecSet(args any, genv any) any {
	xaeArity3(args, "vec-set")
	v := xaeExpectVec(alHead(args), "vec-set")
	idx := xaeExpectInt(alHead(alTail(args)), "vec-set")
	val := nth(2, args)
	isRaw := xaeRawStructP(v)
	iv := func() any { if alTruthy(isRaw) { return xaeRawStructInner(v) }; return v }()
	n := alLen(iv)
	ridx := func() any { if (idx < 0) { return (idx + n) }; return idx }()
	if ((ridx < 0) || (ridx >= n)) {
		return xaeRaise("Index out of bounds")
	} else {
		nv := alPut(iv, ridx, val)
		if alTruthy(isRaw) {
			rk := xaeRawStructRkind(v)
			if ((ridx > 0) &&
				((alEq(rk, alSym("raw-i64")) && alTruthy(xaeFix64p(val))) ||
					(alEq(rk, alSym("raw-f64")) && f64p(val)))) {
				return xaeMakeRawStruct(rk, nv)
			} else {
				return nv
			}
		} else {
			return nv
		}
	}
}

func init() {
	xaeDefB(xaeBVecLen, "vec-len", xaeVecLenVal, vec)
}

func init() {
	xaeDefB(xaeBVecp, "vecp", vecp, any)
}

func init() {
	xaeDefB(xaeBMakeMap, "make-map", map_)
}

// Builtin handler for map-get / get supporting raw-struct and boxed-vec key equivalence.
func xaeBMapGet(args any, genv any) any {
	xaeArity2(args, "map-get")
	return xaeMapGetEq(xaeExpectMap(alHead(args), "map-get"), alHead(alTail(args)), nil)
}

func init() {
	xaeDefB(xaeBMapPut, "map-put", xaeMapPutEq, map_, any, any)
}

func init() {
	xaeDefB(xaeBMapDel, "map-del", xaeMapDelEq, map_, any)
}

func init() {
	xaeDefB(xaeBMapHas, "map-has", xaeMapHasEq, map_, any)
}

func init() {
	xaeDefB(xaeBMapLen, "map-len", len, map_)
}

// Tests whether a key value contains any nested raw-struct wrapper (DAG-safe via eq-list seen set).
func xaeValHasRawLoop(stk []any, seen []any, scnt int64) bool {
	if (stk == nil) {
		return nil
	} else {
		item := alHead(stk)
		rem := alTail(stk)
		if alTruthy(xaeRawStructP(item)) {
			return true
		} else if (pairp(item) || vecp(item) || mapp(item)) {
			if alTruthy(xaeMemq(item, seen)) {
				return xaeValHasRawLoop(rem, seen, scnt)
			} else {
				ns := func() any { if (scnt < 1024) { return alCons(item, seen) }; return seen }()
				nc := func() any { if (scnt < 1024) { return alWrap((scnt + 1)) }; return scnt }()
				if pairp(item) {
					return xaeValHasRawLoop(alCons(alHead(item), alCons(alTail(item), rem)), ns, nc)
				} else if vecp(item) {
					return xaeValHasRawLoop(xaePushVecWork(item, alWrap((alLen(item) - 1)), rem), ns, nc)
				} else {
					return xaeValHasRawLoop(xaePushMapWork(item, mapKeys(item), rem), ns, nc)
				}
			}
		} else {
			return xaeValHasRawLoop(rem, seen, scnt)
		}
	}
}

// Recursively unwraps raw-struct wrappers inside a vector for canonical map-keys sorting.
func xaeUnwrapRawVec(v []any, i int64, n int64, acc []any) []any {
	if (i >= n) {
		return alApply(vec, reverse(acc))
	} else {
		return xaeUnwrapRawVec(v, alWrap((i + 1)), n, alCons(xaeUnwrapRawDeep(alAt(v, i)), acc))
	}
}

// Recursively unwraps raw-struct wrappers inside a map for canonical map-keys sorting.
func xaeUnwrapRawMap(m map[any]any, ks []any, acc map[any]any) map[any]any {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		return xaeUnwrapRawMap(m, alTail(ks), alPut(acc, xaeUnwrapRawDeep(k), xaeUnwrapRawDeep(alGet(m, k))))
	}
}

// Recursively unwraps raw-struct wrappers to their inner boxed vectors for canonical sort comparison only.
func xaeUnwrapRawDeep(v any) any {
	if alTruthy(xaeRawStructP(v)) {
		return xaeUnwrapRawDeep(xaeRawStructInner(v))
	} else if pairp(v) {
		return alCons(xaeUnwrapRawDeep(alHead(v)), xaeUnwrapRawDeep(alTail(v)))
	} else if vecp(v) {
		return xaeUnwrapRawVec(v, 0, alLen(v), nil)
	} else if mapp(v) {
		return xaeUnwrapRawMap(v, mapKeys(v), map[any]any{})
	} else {
		return v
	}
}

// Decorates each key with (xa-std-deco (xae-unwrap-raw-deep k)) while retaining original key identity.
func xaeDecoKeysLoop(ks []any, acc []any) []any {
	if (ks == nil) {
		return reverse(acc)
	} else {
		k := alHead(ks)
		return xaeDecoKeysLoop(alTail(ks), alCons(alCons(xaStdDeco(xaeUnwrapRawDeep(k)), k), acc))
	}
}

// Merges two ascending decorated-key runs using xa-std-dcmp on their unwrapped sort decorations.
func xaeRawMsMerge(a []any, b []any, acc []any) []any {
	if (a == nil) {
		return append(reverse(acc), b)
	} else if (b == nil) {
		return append(reverse(acc), a)
	} else if (xaStdDcmp(alHead(alHead(a)), alHead(alHead(b))) <= 0) {
		return xaeRawMsMerge(alTail(a), b, alCons(alHead(a), acc))
	} else {
		return xaeRawMsMerge(a, alTail(b), alCons(alHead(b), acc))
	}
}

// Performs one bottom-up merge pass over decorated-key runs.
func xaeRawMsPass(runs []any, acc []any) []any {
	if (runs == nil) {
		return reverse(acc)
	} else if (alTail(runs) == nil) {
		return reverse(alCons(alHead(runs), acc))
	} else {
		return xaeRawMsPass(
			alTail(alTail(runs)),
			alCons(xaeRawMsMerge(alHead(runs), alHead(alTail(runs)), nil), acc),
		)
	}
}

// Iterates bottom-up merge passes until one sorted run remains, returning the original keys.
func xaeRawMsLoop(runs []any) []any {
	if (alTail(runs) == nil) {
		return xaeRawUndeco(alHead(runs), nil)
	} else {
		return xaeRawMsLoop(xaeRawMsPass(runs, nil))
	}
}

// Strips sort decorations from a sorted (deco . orig-key) list while preserving original key order.
func xaeRawUndeco(xs []any, acc []any) []any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaeRawUndeco(alTail(xs), alCons(alTail(alHead(xs)), acc))
	}
}

// Wraps each decorated entry as a singleton run for bottom-up merge sort.
func xaeRawSingles(xs []any, acc []any) []any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaeRawSingles(alTail(xs), alCons([]any{alHead(xs)}, acc))
	}
}

// Returns map keys in canonical AOT order, sorting raw-struct keys by their unwrapped vector representation while preserving key identity.
func xaeMapKeys(m map[any]any) []any {
	ks := mapKeys(m)
	if ((ks == nil) || (alTail(ks) == nil) || (!(alTruthy(xaeValHasRawLoop(ks, nil, 0))))) {
		return ks
	} else {
		return xaeRawMsLoop(xaeRawSingles(xaeDecoKeysLoop(ks, nil), nil))
	}
}

func init() {
	xaeDefB(xaeBMapKeys, "map-keys", xaeMapKeys, map_)
}

func init() {
	xaeDefB(xaeBMapp, "mapp", mapp, any)
}

func init() {
	xaeDefB(xaeBBytesByte, "bytes-byte", bytesByte, int)
}

func init() {
	xaeDefB(xaeBBytesU32, "bytes-u32", bytesU32, int)
}

func init() {
	xaeDefB(xaeBBytesU64, "bytes-u64", bytesU64, int)
}

// Builtin handler for bytes-concat validating a proper list of byte strings before concatenating.
func xaeBBytesConcat(args any, genv any) any {
	xs := xaeArity1(args, "bytes-concat")
	xaeCheckJoinList(xs)
	return bytesConcat(xs)
}

// Check byte offsets before inspecting the patch value, matching native type and bounds errors.
func xaeBBytesPatchU32(args any, genv any) any {
	xaeArity3(args, "bytes-patch-u32")
	s := xaeExpectStr(alHead(args), "bytes-patch-u32")
	off := alHead(alTail(args))
	if ((!(numberp(off) && alTruthy(xaeFix61p(off)))) || (off < 0) || ((off + 4) > alLen(s))) {
		return xaeRaise("Index out of bounds")
	} else {
		return bytesPatchU32(s, off, alMod(xaeExpectInt(nth(2, args), "bytes-patch-u32"), 4294967296))
	}
}

func init() {
	xaeDefBCap(xaeBBytesWriteFile, "bytes-write-file", Bangfs, bytesWriteFile, str, str, idx)
}

func init() {
	xaeDefBBytesAt(xaeBBytesU32At, "bytes-u32-at", 4, bytesU32At)
}

func init() {
	xaeDefBBytesAt(xaeBBytesU64At, "bytes-u64-at", 8, bytesU64At)
}

func init() {
	xaeDefB(xaeBFxAdd, "fx+", fxPlus, idx, idx)
}

// Builtin handler for fx- supporting both unary negation and binary 61-bit fixnum subtraction.
func xaeBFxSub(args any, genv any) any {
	if (pairp(args) && (alTail(args) == nil)) {
		return alWrap((-(xaeExpectIdx(alHead(args), "fx-"))))
	} else if (pairp(args) && pairp(alTail(args)) && (alTail(alTail(args)) == nil)) {
		return alWrap((xaeExpectIdx(alHead(args), "fx-") - xaeExpectIdx(alHead(alTail(args)), "fx-")))
	} else {
		return xaeRaise("Arity mismatch")
	}
}

func init() {
	xaeDefB(xaeBFxMul, "fx*", fxStar, idx, idx)
}

// Builtin handler for fx/ enforcing 61-bit fixnum operands and raising Division by zero on 0 divisor.
func xaeBFxDiv(args any, genv any) any {
	xaeArity2(args, "fx/")
	a := xaeExpectIdx(alHead(args), "fx/")
	b := xaeExpectIdx(alHead(alTail(args)), "fx/")
	if (b == 0) {
		return xaeRaise("Division by zero")
	} else {
		return alWrap(alDiv(a, b))
	}
}

// Builtin handler for fxmod enforcing 61-bit fixnum operands and raising Division by zero on 0 divisor.
func xaeBFxMod(args any, genv any) any {
	xaeArity2(args, "fxmod")
	a := xaeExpectIdx(alHead(args), "fxmod")
	b := xaeExpectIdx(alHead(alTail(args)), "fxmod")
	if (b == 0) {
		return xaeRaise("Division by zero")
	} else {
		return alMod(a, b)
	}
}

func init() {
	xaeDefB(xaeBFxLt, "fx<", fxLt, idx, idx)
}

func init() {
	xaeDefB(xaeBFxGt, "fx>", fxGt, idx, idx)
}

func init() {
	xaeDefB(xaeBFxLe, "fx<=", fxLtEq, idx, idx)
}

func init() {
	xaeDefB(xaeBFxGe, "fx>=", fxGtEq, idx, idx)
}

func init() {
	xaeDefB(xaeBFxEq, "fx=", fxEq, idx, idx)
}

func init() {
	xaeDefB(xaeBFxand, "fxand", fxand, idx, idx)
}

func init() {
	xaeDefB(xaeBFxor, "fxor", fxor, idx, idx)
}

func init() {
	xaeDefB(xaeBFxxor, "fxxor", fxxor, idx, idx)
}

func init() {
	xaeDefB(xaeBFxshl, "fxshl", fxshl, idx, idx)
}

func init() {
	xaeDefB(xaeBFxshr, "fxshr", fxshr, idx, idx)
}

// Raises spawn's argument-list error with the improper tail's type, as both compiled runtimes report it (like apply).
func xaeCheckSpawnArgs(xs any) any {
	if (xs == nil) {
		return nil
	} else if pairp(xs) {
		return xaeCheckSpawnArgs(alTail(xs))
	} else {
		return xaeRaise(alCat("spawn: expected proper list, got ", xaeTypeName(xs)))
	}
}

// Builtin handler for spawn snapshotting callable and genv to launch a real OS-thread actor running xae-actor-entry.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeBSpawn(args any, genv any) any {
	xaeArity2(args, "spawn")
	fn := alHead(args)
	aList := alHead(alTail(args))
	if ((!alTruthy(functionp(fn))) || alTruthy(xaeFuturep(fn))) {
		return xaeRaise("Not callable")
	} else {
		xaeCheckSpawnArgs(aList)
		xaeCheckPure(aList, "spawn")
		fnSnap := xaeSnapFn(fn)
		genvSnap := xaeSnapGenv(genv)
		return spawn(xaeActorEntry, []any{fnSnap, xaeWirePack(aList), genvSnap, self()})
	}
}

func init() {
	xaeDefBCap(xaeBSelf, "self", Bangactors, self)
}

func init() {
	xaeDefB(xaeBPidp, "pidp", pidp, any)
}

// Builtin handler for make-pid validating unsigned 32-bit node and local actor ids before constructing a pid.
// !caps: !net
func xaeBMakePid(args any, genv any) any {
	xaeArity2(args, "make-pid")
	nid := alHead(args)
	lid := alHead(alTail(args))
	if ((!numberp(nid)) ||
		(!numberp(lid)) ||
		(nid < 0) ||
		(lid < 0) ||
		(nid > 4294967295) ||
		(lid > 4294967295)) {
		return xaeRaise("make-pid expects node and local ids in 0..4294967295")
	} else {
		return makePid(nid, lid)
	}
}

// Builtin handler for send enforcing pure payload immutability and connected-peer checks for remote nodes.
// !caps: !actors
func xaeBSend(args any, genv any) any {
	xaeArity2(args, "send")
	pid := xaeExpectPid(alHead(args), "send")
	msg := alHead(alTail(args))
	xaeCheckPure(msg, "send")
	if (!alTruthy(xaeGenvIsChild(genv))) {
		tnid := xaePidNodeId(pid)
		lnid := xaePidNodeId(self())
		if ((!(tnid == lnid)) && (!(alHas(xaeGenvPeers(genv), tnid)))) {
			xaeRaise(alCat("send: remote node ", alStr(tnid), " is not connected"))
		}
	}
	return send(pid, xaeWirePack(msg))
}

// Builtin handler for recv pulling from the selective-receive stash or blocking on the actor mailbox.
// !caps: !actors
func xaeBRecv(args any, genv any) any {
	xaeArity0(args, "recv")
	return xaeRecvLoop(genv)
}

// Builtin handler for recv-timeout rejecting BigInt timeouts and draining the stash before waiting.
// !caps: !actors
func xaeBRecvTimeout(args any, genv any) any {
	ms := xaeExpectInt(xaeArity1(args, "recv-timeout"), "recv-timeout")
	if alTruthy(xaeFix61p(ms)) {
		return xaeRecvTimeoutLoop(ms, genv)
	} else {
		return xaeRaise("Expected integer")
	}
}

func init() {
	xaeDefBCap(xaeBMonitor, "monitor", Bangactors, monitor, pid)
}

// Security: the interpreter delegates to the host runtime's node-listen / node-connect, so it speaks the identical
// authenticated transport: 127.0.0.1-only bind (opt-in ALIEN_NODE_BIND), mandatory env ALIEN_NODE_COOKIE (>= 16 bytes)
// and the mutual HMAC-SHA256 challenge-response handshake (the cookie never crosses the wire) before any frame
// (see src/xa_rt_actors.aln, rt_nsec_*); sha256 / hmac-sha256 are the same host builtins.
// !caps: !net
func xaeBNodeListen(args any, genv any) (any, any) {
	xaeArity2(args, "node-listen")
	nid := xaeExpectInt(alHead(args), "node-listen")
	port := xaeExpectInt(alHead(alTail(args)), "node-listen")
	if ((nid < 0) || (port < 0) || (port > 65535)) {
		return xaeRaise("node-listen expects valid node-id and port 0..65535")
	} else {
		r := nodeListen(nid, port)
		return r, xaeGenvWithNode(genv, nid)
	}
}

// Builtin handler for node-connect validating peer id/port, opening authenticated TCP link, and recording peer in genv.
// !caps: !net
func xaeBNodeConnect(args any, genv any) (any, any) {
	xaeArity3(args, "node-connect")
	peer := xaeExpectInt(alHead(args), "node-connect")
	host := xaeExpectStr(alHead(alTail(args)), "node-connect")
	port := xaeExpectInt(nth(2, args), "node-connect")
	if ((peer < 0) || (port <= 0) || (port > 65535)) {
		return xaeRaise("node-connect expects valid peer-node-id and port 1..65535")
	} else {
		r := nodeConnect(peer, host, port)
		return r, xaeGenvWithPeers(genv, alPut(xaeGenvPeers(genv), peer, true))
	}
}

// Checks whether an ASCII byte code is a valid leading identifier character (A-Z, a-z, _).
func xaeModAlphaP(c any) any {
	return (((c >= 65) && (c <= 90)) || ((c >= 97) && (c <= 122)) || (c == 95))
}

// Checks whether an ASCII byte code is valid inside a module/alias segment (alphanumeric, _, -).
func xaeModRestP(c any) any {
	return alOr(xaeModAlphaP(c), func() any { return (((c >= 48) && (c <= 57)) || (c == 45)) })
}

// Scans remaining bytes of a module alias segment to ensure all match xae-mod-rest-p.
func xaeModValidSegLoop(s any, i any, n any) any {
	if (i >= n) {
		return true
	} else if alTruthy(xaeModRestP(alAt(s, i))) {
		return xaeModValidSegLoop(s, alWrap((i + 1)), n)
	} else {
		return nil
	}
}

// Validates a single 1..64 char module alias identifier starting with an ASCII letter or underscore.
func xaeModValidSegP(s any) any {
	return alAnd(
		stringp(s),
		func() any {
			return alAnd(
				(alLen(s) >= 1),
				func() any {
					return alAnd(
						(alLen(s) <= 64),
						func() any {
							return alAnd(xaeModAlphaP(alAt(s, 0)), func() any { return xaeModValidSegLoop(s, 1, alLen(s)) })
						},
					)
				},
			)
		},
	)
}

// Validates dot-separated module path segments (at most 8 segments, each starting with alpha/_).
func xaeModValidNameLoop(s any, i any, n any, dotstart any, segCnt any) any {
	if (i >= n) {
		return ((i > dotstart) && (segCnt <= 8))
	} else {
		c := alAt(s, i)
		if (c == 46) {
			if ((i == dotstart) || (segCnt >= 8)) {
				return nil
			} else {
				return xaeModValidNameLoop(s, alWrap((i + 1)), n, alWrap((i + 1)), alWrap((segCnt + 1)))
			}
		} else if (i == dotstart) {
			if alTruthy(xaeModAlphaP(c)) {
				return xaeModValidNameLoop(s, alWrap((i + 1)), n, dotstart, segCnt)
			} else {
				return nil
			}
		} else if alTruthy(xaeModRestP(c)) {
			return xaeModValidNameLoop(s, alWrap((i + 1)), n, dotstart, segCnt)
		} else {
			return nil
		}
	}
}

// Validates a dotted module name (1..64 bytes, 1..8 valid segments) for AOT module parity.
func xaeModValidNameP(s any) any {
	return alAnd(
		stringp(s),
		func() any {
			return alAnd(
				(alLen(s) >= 1),
				func() any {
					return alAnd((alLen(s) <= 64), func() any { return xaeModValidNameLoop(s, 0, alLen(s), 0, 1) })
				},
			)
		},
	)
}

// Finds the byte index of the rightmost '/' in a string, or -1 if unqualified.
func xaeModLastSlash(s string, i int64, last int64) int64 {
	if (i >= alLen(s)) {
		return last
	} else {
		return xaeModLastSlash(
			s,
			alWrap((i + 1)),
			func() any { if (alAt(s, i) == 47) { return i }; return last }(),
		)
	}
}

// Fast-path check testing whether a top-level form list contains any module or import declarations.
func xaeModHasFormsP(forms []any) bool {
	if (forms == nil) {
		return nil
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if (alEqual(hn, "module") || alEqual(hn, "import")) {
				return true
			} else {
				return xaeModHasFormsP(alTail(forms))
			}
		} else {
			return xaeModHasFormsP(alTail(forms))
		}
	}
}

// Validates a module-local identifier symbol, rejecting any '/' character and returning lowercase text.
func xaeModCheckNoSlashSym(sym any, what string) string {
	if (!symbolp(sym)) {
		return xaeRaise(alCat("Module error: expected identifier for ", what))
	} else {
		s := alStr(sym)
		if (stringFind(s, "/", 0) >= 0) {
			return xaeRaise(alCat("Module error: identifier cannot contain '/': ", s))
		} else {
			return stringDowncase(s)
		}
	}
}

// Registers generated struct field accessors (S-f) and updaters (S-with-f) in a module's local def table, stopping at
// an improper tail so the expanded struct's field validator reports it (as the compiler does).
func xaeModAddStructDefs(nstr string, fields any, defmap XaeStrSet) XaeStrSet {
	if (!pairp(fields)) {
		return defmap
	} else {
		f0 := alHead(fields)
		fsym := func() any { if pairp(f0) { return alHead(f0) }; return f0 }()
		fnm := stringDowncase(alStr(fsym))
		d1 := alPut(defmap, alCat(nstr, "-", fnm), true)
		d2 := alPut(d1, alCat(nstr, "-with-", fnm), true)
		return xaeModAddStructDefs(nstr, alTail(fields), d2)
	}
}

// Registers generated ADT variant field accessors (V-f) in a module's local def table, stopping at an improper tail
// so the expanded `data` validator reports it (as the compiler does).
func xaeModAddDataVarDefs(vname string, fspecs any, defmap XaeStrSet) XaeStrSet {
	if (!pairp(fspecs)) {
		return defmap
	} else {
		f0 := alHead(fspecs)
		fsym := func() any { if pairp(f0) { return alHead(f0) }; return f0 }()
		fnm := stringDowncase(alStr(fsym))
		return xaeModAddDataVarDefs(vname, alTail(fspecs), alPut(defmap, alCat(vname, "-", fnm), true))
	}
}

// Registers ADT variant constructors, predicates, accessors, and nullary/ctor tags for a module's data decl (an
// improper variant list or field list is left to the expanded `data` validator, matching the compiler).
func xaeModAddDataVars(tname string, vars any, defmap XaeStrSet, adtset map[string]AlSym) struct{ Head XaeStrSet; Tail map[string]AlSym } {
	if (!pairp(vars)) {
		return alCons(defmap, adtset)
	} else {
		v := alHead(vars)
		vsym := func() any {
			if symbolp(v) {
				return v
			} else if pairp(v) {
				return alHead(v)
			} else {
				return nil
			}
		}()
		vn := xaeModCheckNoSlashSym(vsym, alCat("variant of ", tname))
		fspecs := func() any { if symbolp(v) { return nil }; return alTail(v) }()
		d1 := alPut(alPut(defmap, vn, true), alCat(vn, "-p"), true)
		d2 := xaeModAddDataVarDefs(vn, fspecs, d1)
		a1 := alPut(adtset, vn, func() any { if (fspecs == nil) { return alSym("nullary") }; return alSym("ctor") }())
		return xaeModAddDataVars(tname, alTail(vars), d2, a1)
	}
}

// Collects validated lowercase symbol names from an (export ...) form inside a module body.
func xaeModAddExportsLoop(syms []any, mname string, exps XaeStrList) XaeStrList {
	if (syms == nil) {
		return exps
	} else {
		nm := xaeModCheckNoSlashSym(alHead(syms), alCat("export in module ", mname))
		return xaeModAddExportsLoop(alTail(syms), mname, alCons(nm, exps))
	}
}

// Module-pass heuristic distinguishing a typed struct field (f T) from an untyped field name list.
func xaeModFieldTexprP(texpr any, tpset XaeStrSet, typmap XaeStrIntMap) bool {
	if alTruthy(xaeKnownTypeSymP(texpr)) {
		return true
	} else if alTruthy(xaeSymBangP(texpr)) {
		xaeCheckBangType(texpr)
		return true
	} else if symbolp(texpr) {
		low := stringDowncase(alStr(texpr))
		return ((stringFind(low, "/", 0) >= 0) || alHas(tpset, low) || alHas(typmap, low))
	} else if (pairp(texpr) && (xaeProperListLenLoop(texpr, 0) >= 0) && symbolp(alHead(texpr))) {
		return true
	} else {
		return nil
	}
}

// Normalizes parenthesized vs flat struct field lists during module definition scanning.
func xaeModRawStructFields(r2 any, tpset any, typmap any) any {
	if (r2 == nil) {
		return nil
	} else if ((alTail(r2) == nil) && ((alHead(r2) == nil) || pairp(alHead(r2)))) {
		f0 := alHead(r2)
		if (f0 == nil) {
			return nil
		} else if (symbolp(alHead(f0)) &&
			pairp(alTail(f0)) &&
			(alTail(alTail(f0)) == nil) &&
			alTruthy(xaeModFieldTexprP(alHead(alTail(f0)), tpset, typmap))) {
			return []any{f0}
		} else {
			return f0
		}
	} else {
		return r2
	}
}

// Counts elements of a type-parameter list when every element is a symbol, returning -1 otherwise.
func xaeModSymListLen(xs any, acc int64) int64 {
	if (xs == nil) {
		return acc
	} else if (pairp(xs) && symbolp(alHead(xs)) && (!(alHead(xs) == nil)) && (!(alEq(alHead(xs), true)))) {
		return xaeModSymListLen(alTail(xs), alWrap((acc + 1)))
	} else {
		return -1
	}
}

// Non-throwing parser for a type header (`Name` or `(Name T ...)`) returning `(name . arity)` or nil.
func xaeModTryTypeHdr(hdr any) any {
	if (symbolp(hdr) && (!(hdr == nil)) && (!(alEq(hdr, true)))) {
		return alCons(stringDowncase(alStr(hdr)), 0)
	} else if (pairp(hdr) && symbolp(alHead(hdr)) && (!(alHead(hdr) == nil)) && (!(alEq(alHead(hdr), true)))) {
		n := xaeModSymListLen(alTail(hdr), 0)
		if (n >= 0) {
			return alCons(stringDowncase(alStr(alHead(hdr))), n)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Non-throwing prescan of declared struct/data/type arities in a module body for cross-module import hints.
func xaeModPrescanTypesSafe(body any, acc any) any {
	if (body == nil) {
		return acc
	} else {
		f := alHead(body)
		if (pairp(f) && symbolp(alHead(f)) && pairp(alTail(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if (alEqual(hn, "struct") ||
				alEqual(hn, "defstruct") ||
				alEqual(hn, "data") ||
				alEqual(hn, "type")) {
				hi := xaeModTryTypeHdr(alHead(alTail(f)))
				if (hi == nil) {
					return xaeModPrescanTypesSafe(alTail(body), acc)
				} else {
					return xaeModPrescanTypesSafe(alTail(body), alPut(acc, alHead(hi), alTail(hi)))
				}
			} else {
				return xaeModPrescanTypesSafe(alTail(body), acc)
			}
		} else {
			return xaeModPrescanTypesSafe(alTail(body), acc)
		}
	}
}

// Collects raw exported symbol names from one `(export ...)` clause without throwing on malformed items.
func xaeModPrescanExpSyms(syms any, acc any) any {
	if (syms == nil) {
		return acc
	} else if (pairp(syms) && symbolp(alHead(syms))) {
		return xaeModPrescanExpSyms(alTail(syms), alPut(acc, stringDowncase(alStr(alHead(syms))), true))
	} else if pairp(syms) {
		return xaeModPrescanExpSyms(alTail(syms), acc)
	} else {
		return acc
	}
}

// Walks a module body collecting all declared export names into a map set.
func xaeModPrescanModExports(body any, acc any) any {
	if (body == nil) {
		return acc
	} else {
		f := alHead(body)
		if (pairp(f) && symbolp(alHead(f)) && alEqual(stringDowncase(alStr(alHead(f))), "export")) {
			return xaeModPrescanModExports(alTail(body), xaeModPrescanExpSyms(alTail(f), acc))
		} else {
			return xaeModPrescanModExports(alTail(body), acc)
		}
	}
}

// Restricts a module's prescanned type arity map to the type names listed in its `(export ...)` clauses.
func xaeModFilterExpTypes(ks any, typmap any, expset any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		if alHas(expset, k) {
			return xaeModFilterExpTypes(alTail(ks), typmap, expset, alPut(acc, k, alGet(typmap, k)))
		} else {
			return xaeModFilterExpTypes(alTail(ks), typmap, expset, acc)
		}
	}
}

// Pre-indexes every module's exported type names/arities so sibling `(import ...)` forms disambiguate 1-field structs.
func xaeModPrescanModExptyps(forms any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			alEqual(stringDowncase(alStr(alHead(f))), "module") &&
			pairp(alTail(f)) &&
			symbolp(alHead(alTail(f))) &&
			alTruthy(xaeProperListP(f))) {
			mname := stringDowncase(alStr(alHead(alTail(f))))
			if (alTruthy(xaeModValidNameP(mname)) && (!(alHas(acc, mname)))) {
				body := alTail(alTail(f))
				typs := xaeModPrescanTypesSafe(body, map[any]any{})
				exps := xaeModPrescanModExports(body, map[any]any{})
				exptyps := xaeModFilterExpTypes(mapKeys(typs), typs, exps, map[any]any{})
				return xaeModPrescanModExptyps(alTail(forms), alPut(acc, mname, exptyps))
			} else {
				return xaeModPrescanModExptyps(alTail(forms), acc)
			}
		} else {
			return xaeModPrescanModExptyps(alTail(forms), acc)
		}
	}
}

// Non-throwing option scan for `(import mod ...)` returning `#(has-as has-only onlyset)` for field-type hints.
func xaeModScanImpOpts(opts any, hasas any, hasonly any, onlyset any) any {
	if (!pairp(opts)) {
		return []any{hasas, hasonly, onlyset}
	} else {
		kw := alHead(opts)
		if (!symbolp(kw)) {
			return []any{true, nil, map[any]any{}}
		} else {
			ks := stringDowncase(alStr(kw))
			if alEqual(ks, ":as") {
				if pairp(alTail(opts)) {
					return xaeModScanImpOpts(alTail(alTail(opts)), true, hasonly, onlyset)
				} else {
					return []any{true, nil, map[any]any{}}
				}
			} else if alEqual(ks, ":only") {
				if (pairp(alTail(opts)) && alTruthy(xaeProperListP(alHead(alTail(opts))))) {
					return xaeModScanImpOpts(
						alTail(alTail(opts)),
						hasas,
						true,
						xaeModPrescanExpSyms(alHead(alTail(opts)), onlyset),
					)
				} else {
					return []any{true, nil, map[any]any{}}
				}
			} else {
				return []any{true, nil, map[any]any{}}
			}
		}
	}
}

// Merges exported types from an unqualified imported module (filtered by `:only` if present) into `acc`.
func xaeModPutImpTypes(ks any, exptyps any, hasonly any, onlyset any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		if (alTruthy(hasonly) && (!(alHas(onlyset, k)))) {
			return xaeModPutImpTypes(alTail(ks), exptyps, hasonly, onlyset, acc)
		} else {
			return xaeModPutImpTypes(alTail(ks), exptyps, hasonly, onlyset, alPut(acc, k, alGet(exptyps, k)))
		}
	}
}

// Updates a module body's field-type map when an unqualified `(import mod ...)` brings exported types in scope.
func xaeModScanImpTypes(impform any, modExptyps any, fieldTypes any) any {
	if (alTruthy(xaeProperListP(impform)) &&
		pairp(alTail(impform)) &&
		symbolp(alHead(alTail(impform)))) {
		tname := stringDowncase(alStr(alHead(alTail(impform))))
		if (!(alHas(modExptyps, tname))) {
			return fieldTypes
		} else {
			opts := xaeModScanImpOpts(alTail(alTail(impform)), nil, nil, map[any]any{})
			hasas := alAt(opts, 0)
			hasonly := alAt(opts, 1)
			onlyset := alAt(opts, 2)
			exptyps := alGet(modExptyps, tname)
			if alTruthy(hasas) {
				return fieldTypes
			} else {
				return xaeModPutImpTypes(mapKeys(exptyps), exptyps, hasonly, onlyset, fieldTypes)
			}
		}
	} else {
		return fieldTypes
	}
}

// Prescans type headers so forward declarations and outer types disambiguate one-field structs.
func xaeModPrescanTypes(forms any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		f := alHead(forms)
		hn := func() any { if (pairp(f) && symbolp(alHead(f)) && pairp(alTail(f))) { return stringDowncase(alStr(alHead(f))) }; return "" }()
		if alEqual(hn, "type") {
			hinfo := xaeParseTypeAliasHdr(alHead(alTail(f)))
			return xaeModPrescanTypes(alTail(forms), alPut(acc, alAt(hinfo, 0), alAt(hinfo, 1)))
		} else if (alEqual(hn, "struct") || alEqual(hn, "defstruct") || alEqual(hn, "data")) {
			hinfo := xaeParseTypeHdr(alHead(alTail(f)), "Type error")
			return xaeModPrescanTypes(alTail(forms), alPut(acc, alAt(hinfo, 0), alAt(hinfo, 1)))
		} else {
			return xaeModPrescanTypes(alTail(forms), acc)
		}
	}
}

// Scans a module body to collect exports, local definitions, type arities, and ADT constructors, rejecting nested modules/defvar.
func xaeModScanBody(fieldTypes any, modExptyps any, body any, mname any, exps any, defmap any, typmap any, adtset any) any {
	if (body == nil) {
		return []any{reverse(exps), defmap, typmap, adtset}
	} else {
		f := alHead(body)
		if (pairp(f) && symbolp(alHead(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if alEqual(hn, "module") {
				return xaeRaise("Module error: nested modules are not allowed")
			} else if alEqual(hn, "import") {
				return xaeModScanBody(
					xaeModScanImpTypes(f, modExptyps, fieldTypes),
					modExptyps,
					alTail(body),
					mname,
					exps,
					defmap,
					typmap,
					adtset,
				)
			} else if alEqual(hn, "export") {
				if (xaeProperListLenLoop(f, 0) < 0) {
					return xaeRaise(alCat("Module error: invalid export form in module ", mname))
				} else {
					return xaeModScanBody(
						fieldTypes,
						modExptyps,
						alTail(body),
						mname,
						xaeModAddExportsLoop(alTail(f), mname, exps),
						defmap,
						typmap,
						adtset,
					)
				}
			} else if (alEqual(hn, "def") ||
				alEqual(hn, "def-") ||
				alEqual(hn, "defun") ||
				alEqual(hn, "defun-local")) {
				if (!pairp(alTail(f))) {
					return xaeRaise(alCat("Module error: malformed definition in module ", mname))
				} else {
					hinfo := xaeParseFnHdr(alHead(alTail(f)))
					nm := xaeModCheckNoSlashSym(alAt(hinfo, 0), alCat(hn, " in module ", mname))
					return xaeModScanBody(
						fieldTypes,
						modExptyps,
						alTail(body),
						mname,
						exps,
						alPut(defmap, nm, true),
						typmap,
						adtset,
					)
				}
			} else if alEqual(hn, "defmacro") {
				if (!pairp(alTail(f))) {
					return xaeRaise(alCat("Module error: malformed definition in module ", mname))
				} else {
					nm := xaeModCheckNoSlashSym(alHead(alTail(f)), alCat(hn, " in module ", mname))
					return xaeModScanBody(
						fieldTypes,
						modExptyps,
						alTail(body),
						mname,
						exps,
						alPut(defmap, nm, true),
						typmap,
						adtset,
					)
				}
			} else if alEqual(hn, "type") {
				if (!(xaeProperListLenLoop(f, 0) == 3)) {
					return xaeRaise("Type error: malformed type alias (expected (type Name Target) or (type (Name T ...) Target))")
				} else {
					hinfo := xaeParseTypeAliasHdr(alHead(alTail(f)))
					aname := alAt(hinfo, 0)
					ntparams := alAt(hinfo, 1)
					_chk := func() any { if (stringFind(aname, "/", 0) >= 0) { return xaeRaise(alCat("Module error: type alias name cannot contain '/': ", aname)) }; return true }()
					return xaeModScanBody(
						fieldTypes,
						modExptyps,
						alTail(body),
						mname,
						exps,
						alPut(defmap, aname, true),
						alPut(typmap, aname, ntparams),
						adtset,
					)
				}
			} else if alEqual(hn, "defvar") {
				return xaeRaise("Pure error: Alien is strictly pure; defvar is not supported")
			} else if (alEqual(hn, "struct") || alEqual(hn, "defstruct")) {
				if (!pairp(alTail(f))) {
					return xaeRaise(alCat("Module error: invalid struct in module ", mname))
				} else {
					hinfo := xaeParseTypeHdr(alHead(alTail(f)), "Struct error")
					sname := alAt(hinfo, 0)
					ntparams := alAt(hinfo, 1)
					_chk := func() any { if (stringFind(sname, "/", 0) >= 0) { return xaeRaise(alCat("Module error: struct name cannot contain '/': ", sname)) }; return true }()
					_pchk := func() any { if alTruthy(xaeProperListP(f)) { return true }; return xaeRaise("Struct error: malformed struct form") }()
					tpset := xaeTparamSet(alAt(hinfo, 2), map[any]any{})
					fields := xaeModRawStructFields(alTail(alTail(f)), tpset, mapMerge(fieldTypes, typmap))
					d0 := alPut(alPut(alPut(defmap, sname, true), alCat("make-", sname), true), alCat(sname, "-p"), true)
					d1 := xaeModAddStructDefs(sname, fields, d0)
					return xaeModScanBody(
						fieldTypes,
						modExptyps,
						alTail(body),
						mname,
						exps,
						d1,
						alPut(typmap, sname, ntparams),
						adtset,
					)
				}
			} else if alEqual(hn, "data") {
				if (!pairp(alTail(f))) {
					return xaeRaise(alCat("Module error: invalid data type in module ", mname))
				} else {
					hinfo := xaeParseTypeHdr(alHead(alTail(f)), "Data error")
					tname := alAt(hinfo, 0)
					ntparams := alAt(hinfo, 1)
					_chk := func() any { if (stringFind(tname, "/", 0) >= 0) { return xaeRaise(alCat("Module error: data name cannot contain '/': ", tname)) }; return true }()
					d0 := alPut(alPut(defmap, tname, true), alCat(tname, "-p"), true)
					res := xaeModAddDataVars(tname, alTail(alTail(f)), d0, adtset)
					return xaeModScanBody(
						fieldTypes,
						modExptyps,
						alTail(body),
						mname,
						exps,
						alHead(res),
						alPut(typmap, tname, ntparams),
						alTail(res),
					)
				}
			} else {
				return xaeModScanBody(fieldTypes, modExptyps, alTail(body), mname, exps, defmap, typmap, adtset)
			}
		} else {
			return xaeModScanBody(fieldTypes, modExptyps, alTail(body), mname, exps, defmap, typmap, adtset)
		}
	}
}

// Verifies every symbol named in (export ...) is actually defined in the module and builds the export map.
func xaeModVerifyExports(exps XaeStrList, defmap XaeStrSet, mname string, acc XaeStrSet) XaeStrSet {
	if (exps == nil) {
		return acc
	} else {
		e := alHead(exps)
		if (!(alHas(defmap, e))) {
			return xaeRaise(alCat("Module error: exported symbol ", e, " is not defined in module ", mname))
		} else {
			return xaeModVerifyExports(alTail(exps), defmap, mname, alPut(acc, e, true))
		}
	}
}

// Collects lowercase names of all defmacro definitions inside a module body for import conflict checks.
func xaeModMacroNames(body any, acc XaeStrSet) XaeStrSet {
	if (!pairp(body)) {
		return acc
	} else {
		f := alHead(body)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			alEqual(stringDowncase(alStr(alHead(f))), "defmacro") &&
			pairp(alTail(f)) &&
			symbolp(alHead(alTail(f)))) {
			return xaeModMacroNames(alTail(body), alPut(acc, stringDowncase(alStr(alHead(alTail(f)))), true))
		} else {
			return xaeModMacroNames(alTail(body), acc)
		}
	}
}

// First pass over a program indexing all modules and top-level definitions/types/ADTs before rewriting.
func xaeModCollectLoop(outerTypes any, modExptyps any, forms any, modmap any, topdefs any, toptypes any, topadt any) any {
	if (forms == nil) {
		return []any{modmap, topdefs, toptypes, topadt}
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if alEqual(hn, "module") {
				if ((xaeProperListLenLoop(f, 0) < 0) || (!pairp(alTail(f))) || (!symbolp(alHead(alTail(f))))) {
					return xaeRaise("Module error: expected (module name ...)")
				} else {
					mname := stringDowncase(alStr(alHead(alTail(f))))
					if (!alTruthy(xaeModValidNameP(mname))) {
						return xaeRaise(alCat("Module error: invalid module name ", alStr(alHead(alTail(f)))))
					} else if alHas(modmap, mname) {
						return xaeRaise(alCat("Module error: duplicate module ", mname))
					} else {
						localTypes := xaeModPrescanTypes(alTail(alTail(f)), map[any]any{})
						sc := xaeModScanBody(
							outerTypes,
							modExptyps,
							alTail(alTail(f)),
							mname,
							nil,
							map[any]any{},
							localTypes,
							map[any]any{},
						)
						expmap := xaeModVerifyExports(alAt(sc, 0), alAt(sc, 1), mname, map[any]any{})
						mrec := []any{
							expmap,
							alAt(sc, 1),
							alAt(sc, 2),
							alAt(sc, 3),
							xaeModMacroNames(alTail(alTail(f)), map[any]any{}),
						}
						return xaeModCollectLoop(
							outerTypes,
							modExptyps,
							alTail(forms),
							alPut(modmap, mname, mrec),
							topdefs,
							toptypes,
							topadt,
						)
					}
				}
			} else if (alEqual(hn, "def") ||
				alEqual(hn, "def-") ||
				alEqual(hn, "defun") ||
				alEqual(hn, "defun-local")) {
				if pairp(alTail(f)) {
					hinfo := xaeParseFnHdr(alHead(alTail(f)))
					nm := xaeModCheckNoSlashSym(alAt(hinfo, 0), hn)
					return xaeModCollectLoop(
						outerTypes,
						modExptyps,
						alTail(forms),
						modmap,
						alPut(topdefs, nm, true),
						toptypes,
						topadt,
					)
				} else {
					return xaeModCollectLoop(outerTypes, modExptyps, alTail(forms), modmap, topdefs, toptypes, topadt)
				}
			} else if alEqual(hn, "defmacro") {
				if pairp(alTail(f)) {
					nm := xaeModCheckNoSlashSym(alHead(alTail(f)), hn)
					return xaeModCollectLoop(
						outerTypes,
						modExptyps,
						alTail(forms),
						modmap,
						alPut(topdefs, nm, true),
						toptypes,
						topadt,
					)
				} else {
					return xaeModCollectLoop(outerTypes, modExptyps, alTail(forms), modmap, topdefs, toptypes, topadt)
				}
			} else if alEqual(hn, "type") {
				if (!(xaeProperListLenLoop(f, 0) == 3)) {
					return xaeRaise("Type error: malformed type alias (expected (type Name Target) or (type (Name T ...) Target))")
				} else {
					hinfo := xaeParseTypeAliasHdr(alHead(alTail(f)))
					aname := alAt(hinfo, 0)
					ntparams := alAt(hinfo, 1)
					_chk := func() any { if (stringFind(aname, "/", 0) >= 0) { return xaeRaise(alCat("Module error: identifier cannot contain '/': ", aname)) }; return true }()
					return xaeModCollectLoop(
						outerTypes,
						modExptyps,
						alTail(forms),
						modmap,
						topdefs,
						alPut(toptypes, aname, ntparams),
						topadt,
					)
				}
			} else if alEqual(hn, "defvar") {
				return xaeRaise("Pure error: Alien is strictly pure; defvar is not supported")
			} else if (alEqual(hn, "struct") || alEqual(hn, "defstruct")) {
				if (!pairp(alTail(f))) {
					return xaeRaise("Struct error: invalid struct form")
				} else {
					hinfo := xaeParseTypeHdr(alHead(alTail(f)), "Struct error")
					sname := alAt(hinfo, 0)
					ntparams := alAt(hinfo, 1)
					_chk := func() any { if (stringFind(sname, "/", 0) >= 0) { return xaeRaise(alCat("Module error: identifier cannot contain '/': ", sname)) }; return true }()
					_pchk := func() any { if alTruthy(xaeProperListP(f)) { return true }; return xaeRaise("Struct error: malformed struct form") }()
					return xaeModCollectLoop(
						outerTypes,
						modExptyps,
						alTail(forms),
						modmap,
						topdefs,
						alPut(toptypes, sname, ntparams),
						topadt,
					)
				}
			} else if alEqual(hn, "data") {
				if (!pairp(alTail(f))) {
					return xaeRaise("Data error: invalid data form")
				} else {
					hinfo := xaeParseTypeHdr(alHead(alTail(f)), "Data error")
					tname := alAt(hinfo, 0)
					ntparams := alAt(hinfo, 1)
					_chk := func() any { if (stringFind(tname, "/", 0) >= 0) { return xaeRaise(alCat("Module error: identifier cannot contain '/': ", tname)) }; return true }()
					res := xaeModAddDataVars(tname, alTail(alTail(f)), topdefs, topadt)
					return xaeModCollectLoop(
						outerTypes,
						modExptyps,
						alTail(forms),
						modmap,
						alHead(res),
						alPut(toptypes, tname, ntparams),
						alTail(res),
					)
				}
			} else {
				return xaeModCollectLoop(outerTypes, modExptyps, alTail(forms), modmap, topdefs, toptypes, topadt)
			}
		} else {
			return xaeModCollectLoop(outerTypes, modExptyps, alTail(forms), modmap, topdefs, toptypes, topadt)
		}
	}
}

// Validates every symbol in an import's :only (...) list against the target module's exports.
func xaeModParseOnlyList(syms []any, tname string, expmap XaeStrSet, onlyset XaeStrSet) XaeStrSet {
	if (syms == nil) {
		return onlyset
	} else {
		s := xaeModCheckNoSlashSym(alHead(syms), alCat(":only import of ", tname))
		if (!(alHas(expmap, s))) {
			return xaeRaise(alCat("Module error: symbol ", s, " is not exported by module ", tname))
		} else {
			return xaeModParseOnlyList(alTail(syms), tname, expmap, alPut(onlyset, s, true))
		}
	}
}

// Parses optional :as alias and :only (...) modifiers on an (import ...) form, rejecting duplicates or unknown keys.
func xaeModParseImpOpts(opts any, tname any, expmap any, alias any, onlyset any, hasonly any) any {
	if (opts == nil) {
		return []any{alias, onlyset, hasonly}
	} else {
		kw := alHead(opts)
		if (!symbolp(kw)) {
			return xaeRaise(alCat("Module error: invalid import option in import of ", tname))
		} else {
			ks := stringDowncase(alStr(kw))
			if alEqual(ks, ":as") {
				if (!(alias == nil)) {
					return xaeRaise(alCat("Module error: duplicate :as option in import of ", tname))
				} else if ((!pairp(alTail(opts))) || (!symbolp(alHead(alTail(opts))))) {
					return xaeRaise(alCat("Module error: invalid :as option in import of ", tname))
				} else {
					al := stringDowncase(alStr(alHead(alTail(opts))))
					if (!alTruthy(xaeModValidSegP(al))) {
						return xaeRaise(alCat("Module error: invalid import alias ", alStr(alHead(alTail(opts)))))
					} else {
						return xaeModParseImpOpts(alTail(alTail(opts)), tname, expmap, al, onlyset, hasonly)
					}
				}
			} else if alEqual(ks, ":only") {
				if (alTruthy(hasonly) ||
					(!pairp(alTail(opts))) ||
					(xaeProperListLenLoop(alHead(alTail(opts)), 0) < 0)) {
					return xaeRaise(alCat("Module error: invalid :only option in import of ", tname))
				} else {
					os := xaeModParseOnlyList(alHead(alTail(opts)), tname, expmap, map[any]any{})
					return xaeModParseImpOpts(alTail(alTail(opts)), tname, expmap, alias, os, true)
				}
			} else {
				return xaeRaise(alCat("Module error: unknown import option ", ks))
			}
		}
	}
}

// Binds unqualified imported names while rejecting conflicts with local defs, top-level defs, top-level macros, or other imports.
func xaeModBindUnqualKeys(keys XaeStrList, tname string, curmod any, localdefs XaeStrSet, unqual map[string]XaeStrPair, macset XaeStrSet) map[string]XaeStrPair {
	if (keys == nil) {
		return unqual
	} else {
		k := alHead(keys)
		if ((!(curmod == nil)) && alHas(localdefs, k)) {
			return xaeRaise(alCat("Module error: ambiguous import of ", k, " conflicts with local definition in ", curmod))
		} else {
			prev := alGet(unqual, k)
			nq := alCat(tname, "/", k)
			if ((curmod == nil) && alHas(localdefs, k)) {
				if alHas(macset, k) {
					xaeRaise(alCat("Module error: local definition of ", k, " conflicts with imported macro ", nq))
				} else {
					xaeRaise(alCat("Module error: top-level definition of ", k, " conflicts with imported ", nq))
				}
			}
			if ((!(prev == nil)) && (!(alEqual(alTail(prev), nq)))) {
				return xaeRaise(alCat("Module error: ambiguous unqualified import of ", k, " from ", alHead(prev), " and ", tname))
			} else {
				return xaeModBindUnqualKeys(
					alTail(keys),
					tname,
					curmod,
					localdefs,
					alPut(unqual, k, alCons(tname, nq)),
					macset,
				)
			}
		}
	}
}

// Validates an (import ...) declaration against modmap and updates unqualified bindings and alias tables.
func xaeModProcessImport(impform any, curmod any, localdefs any, unqual any, aliases any, modmap any) any {
	if ((xaeProperListLenLoop(impform, 0) < 0) ||
		(!pairp(alTail(impform))) ||
		(!symbolp(alHead(alTail(impform))))) {
		return xaeRaise("Module error: invalid import declaration")
	} else {
		tname := stringDowncase(alStr(alHead(alTail(impform))))
		if (!alTruthy(xaeModValidNameP(tname))) {
			return xaeRaise(alCat("Module error: invalid module name ", alStr(alHead(alTail(impform)))))
		} else if ((!(curmod == nil)) && alEqual(tname, curmod)) {
			return xaeRaise(alCat("Module error: module cannot import itself: ", curmod))
		} else {
			mrec := alGet(modmap, tname)
			if (mrec == nil) {
				return xaeRaise(alCat("Module error: unknown module ", tname))
			} else {
				expmap := alAt(mrec, 0)
				opts := xaeModParseImpOpts(alTail(alTail(impform)), tname, expmap, nil, map[any]any{}, nil)
				alias := alAt(opts, 0)
				onlyset := alAt(opts, 1)
				hasonly := alAt(opts, 2)
				allowed := func() any { if alTruthy(hasonly) { return onlyset }; return expmap }()
				qallowed := func() any { if (alias == nil) { return expmap }; return allowed }()
				apfx := func() any { if (alias == nil) { return tname }; return alias }()
				aprev := alGet(aliases, apfx)
				if ((!(aprev == nil)) && (!(alEqual(alAt(aprev, 0), tname)))) {
					return xaeRaise(alCat("Module error: duplicate import alias ", apfx))
				} else {
					naliases := alPut(aliases, apfx, []any{tname, qallowed, expmap})
					if (alias == nil) {
						nunqual := xaeModBindUnqualKeys(mapKeys(allowed), tname, curmod, localdefs, unqual, alAt(mrec, 4))
						return alCons(nunqual, naliases)
					} else {
						return alCons(unqual, naliases)
					}
				}
			}
		}
	}
}

// Checks whether a symbol is both exported and declared as a struct/data type by a given module.
func xaeModIsExportedTypeP(tmod string, nm string, modmap map[string][]any) bool {
	mrec := alGet(modmap, tmod)
	if (mrec == nil) {
		return nil
	} else {
		return (alHas(alAt(mrec, 0), nm) && alHas(alAt(mrec, 2), nm))
	}
}

// Checks whether an unqualified name resolves to a local or imported nullary ADT variant constructor.
func xaeModIsAdtCtorP(nm any, unqual any, env any) any {
	curmod := alAt(env, 0)
	adtset := alAt(env, 3)
	modmap := alAt(env, 6)
	if ((!(curmod == nil)) && alEq(alGet(adtset, nm), alSym("nullary"))) {
		return true
	} else {
		uhit := alGet(unqual, nm)
		if (uhit == nil) {
			return nil
		} else {
			mrec := alGet(modmap, alHead(uhit))
			if (mrec == nil) {
				return nil
			} else {
				return (alHas(alAt(mrec, 0), nm) && alEq(alGet(alAt(mrec, 3), nm), alSym("nullary")))
			}
		}
	}
}

// Qualifies a free symbol reference using lexical shadowing, alias/module lookup, and export visibility rules.
func xaeModRwSym(s any, lex any, istype any, env any) any {
	if (!symbolp(s)) {
		return s
	} else {
		nm := stringDowncase(alStr(s))
		if (alEqual(nm, "/") || alEqual(nm, "fx/") || alEqual(nm, "f64/") || alHas(lex, nm)) {
			return s
		} else {
			curmod := alAt(env, 0)
			defmap := alAt(env, 1)
			typmap := alAt(env, 2)
			unqual := alAt(env, 4)
			aliases := alAt(env, 5)
			modmap := alAt(env, 6)
			sl := xaeModLastSlash(nm, 0, -1)
			if (sl >= 0) {
				pfx := alSub(nm, 0, sl)
				mem := alSub(nm, alWrap((sl + 1)), alLen(nm))
				if ((alLen(pfx) == 0) || (alLen(mem) == 0)) {
					return xaeRaise(alCat("Module error: invalid qualified symbol ", nm))
				} else {
					ahit := alGet(aliases, pfx)
					if (ahit == nil) {
						mrec := alGet(modmap, pfx)
						if (mrec == nil) {
							return xaeRaise(alCat("Module error: undefined alias ", pfx, " in ", nm))
						} else if (!(alHas(alAt(mrec, 0), mem))) {
							return xaeRaise(alCat("Module error: symbol ", mem, " is not exported by module ", pfx))
						} else {
							return xaeRaise(alCat("Module error: module ", pfx, " is not imported for ", nm))
						}
					} else {
						tm := alAt(ahit, 0)
						if (!(alHas(alAt(ahit, 2), mem))) {
							return xaeRaise(alCat("Module error: symbol ", mem, " is not exported by module ", tm))
						} else if (!(alHas(alAt(ahit, 1), mem))) {
							return xaeRaise(alCat("Module error: symbol ", mem, " is not imported from module ", tm))
						} else {
							return alSym(alCat(tm, "/", mem))
						}
					}
				}
			} else if alTruthy(istype) {
				if ((!(curmod == nil)) && alHas(typmap, nm)) {
					return alSym(alCat(curmod, "/", nm))
				} else {
					uhit := alGet(unqual, nm)
					if ((!(uhit == nil)) && alTruthy(xaeModIsExportedTypeP(alHead(uhit), nm, modmap))) {
						return alSym(alTail(uhit))
					} else {
						return s
					}
				}
			} else if ((!(curmod == nil)) && alHas(defmap, nm)) {
				return alSym(alCat(curmod, "/", nm))
			} else {
				uhit := alGet(unqual, nm)
				if (!(uhit == nil)) {
					return alSym(alTail(uhit))
				} else {
					return s
				}
			}
		}
	}
}

// Reads the active function type-parameter set stored on slot 11 of a module rewrite env, or an empty map.
func xaeModEnvTpset(env []any) XaeStrSet {
	return alVecGetOr(env, 11, map[any]any{})
}

// Returns a copy of a module rewrite env with its active function type-parameter set replaced on slot 11.
func xaeModEnvWithTpset(env []any, tpset XaeStrSet) []any {
	return []any{
		alAt(env, 0),
		alAt(env, 1),
		alAt(env, 2),
		alAt(env, 3),
		alAt(env, 4),
		alAt(env, 5),
		alAt(env, 6),
		alAt(env, 7),
		alAt(env, 8),
		alAt(env, 9),
		alAt(env, 10),
		tpset,
	}
}

// Qualifies user-defined struct/data/alias type names inside a type expression while leaving ! types, effects, and generics intact.
func xaeModRwType(texpr any, tpset any, env any) any {
	if (texpr == nil) {
		return nil
	} else if symbolp(texpr) {
		s := alStr(texpr)
		if ((alLen(s) > 0) && (alAt(s, 0) == 33)) {
			return texpr
		} else {
			return xaeModRwSym(texpr, tpset, true, env)
		}
	} else if (pairp(texpr) && (xaeProperListLenLoop(texpr, 0) >= 0)) {
		hd := alHead(texpr)
		args := alTail(texpr)
		if (symbolp(hd) &&
			(!(hd == nil)) &&
			alTruthy(func() any {
				hs := stringDowncase(alStr(hd))
				return (alEqual(hs, "fn") || alEqual(hs, "function"))
			}()) &&
			pairp(args) &&
			pairp(alTail(args)) &&
			((alTail(alTail(args)) == nil) || (alTail(alTail(alTail(args))) == nil))) {
			ps := alHead(args)
			rps := func() any { if (pairp(ps) && (xaeProperListLenLoop(ps, 0) >= 0)) { return xaeModRwTypeList(ps, tpset, env, nil) }; return xaeModRwType(ps, tpset, env) }()
			rret := xaeModRwType(alHead(alTail(args)), tpset, env)
			if (alTail(alTail(args)) == nil) {
				return []any{hd, rps, rret}
			} else {
				return []any{hd, rps, rret, nth(2, args)}
			}
		} else {
			return xaeModRwTypeList(texpr, tpset, env, nil)
		}
	} else {
		return texpr
	}
}

// Maps xae-mod-rw-type across argument type expressions inside a compound type form.
func xaeModRwTypeList(xs any, tpset any, env any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaeModRwTypeList(alTail(xs), tpset, env, alCons(xaeModRwType(alHead(xs), tpset, env), acc))
	}
}

// Rewrites pattern constructor heads/nullary ADT variants to qualified names while collecting pattern-bound variables
// (a bare top-level else clause head binds nothing; an else nested in a pattern is a variable, like the compiler).
func xaeModPatEval(pat any, headp any, env any, pvars any) any {
	if (symbolp(pat) && (!(pat == nil)) && alEqual(stringDowncase(alStr(pat)), "else")) {
		return alCons(pat, pvars)
	} else {
		return xaeModSubpatEval(pat, headp, env, pvars)
	}
}

// Rewrites one (sub-)pattern for xae-mod-pat-eval, collecting every bound variable (else included).
func xaeModSubpatEval(pat any, headp any, env any, pvars any) any {
	if ((pat == nil) || alEq(pat, true) || numberp(pat) || stringp(pat)) {
		return alCons(pat, pvars)
	} else if symbolp(pat) {
		sn := stringDowncase(alStr(pat))
		if (alEqual(sn, "_") || alEqual(sn, "nil") || alEqual(sn, "t")) {
			return alCons(pat, pvars)
		} else if alTruthy(headp) {
			return alCons(xaeModRwSym(pat, map[any]any{}, nil, env), pvars)
		} else if ((xaeModLastSlash(sn, 0, -1) >= 0) || alTruthy(xaeModIsAdtCtorP(sn, alAt(env, 4), env))) {
			return alCons(xaeModRwSym(pat, map[any]any{}, nil, env), pvars)
		} else {
			return alCons(pat, alPut(pvars, sn, true))
		}
	} else if (!pairp(pat)) {
		return alCons(pat, pvars)
	} else {
		hd := alHead(pat)
		if (!symbolp(hd)) {
			return alCons(pat, pvars)
		} else {
			hn := stringDowncase(alStr(hd))
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
				return alCons(pat, pvars)
			} else if (!alTruthy(xaeProperListP(alTail(pat)))) {
				return xaeRaise(func() any { if alEqual(hn, "or") { return "match: invalid or pattern" }; return "match: invalid pattern list" }())
			} else {
				nhd := func() any { if (alEqual(hn, "cons") || alEqual(hn, "vec") || alEqual(hn, "list") || alEqual(hn, "or")) { return hd }; return xaeModRwSym(hd, map[any]any{}, nil, env) }()
				res := xaeModPatList(alTail(pat), env, pvars, nil)
				return alCons(alCons(nhd, alHead(res)), alTail(res))
			}
		}
	}
}

// Rewrites a list of sub-patterns left-to-right, threading accumulated pattern variable bindings.
func xaeModPatList(xs any, env any, pvars any, acc any) any {
	if (xs == nil) {
		return alCons(reverse(acc), pvars)
	} else {
		r1 := xaeModSubpatEval(alHead(xs), nil, env, pvars)
		return xaeModPatList(alTail(xs), env, alTail(r1), alCons(alHead(r1), acc))
	}
}

// Adds parameter or binding variable names (bare or typed pairs) into a lexical shadowing map.
func xaeModAddSymsLex(xs []any, lex XaeStrSet) XaeStrSet {
	if (xs == nil) {
		return lex
	} else {
		x := alHead(xs)
		s := func() any { if pairp(x) { return alHead(x) }; return x }()
		nlex := func() any { if symbolp(s) { return alPut(lex, stringDowncase(alStr(s)), true) }; return lex }()
		return xaeModAddSymsLex(alTail(xs), nlex)
	}
}

// Rewrites the optional type annotation on a let/let* binding LHS without renaming the bound variable.
func xaeModRwBndPair(b any, lex any, env any) any {
	if pairp(b) {
		lhs := alHead(b)
		if pairp(lhs) {
			return []any{alHead(lhs), xaeModRwType(alHead(alTail(lhs)), xaeModEnvTpset(env), env)}
		} else {
			return lhs
		}
	} else {
		return b
	}
}

// Extracts the variable symbols from a reversed list of rewritten let binding pairs.
func xaeModRwBndNames(rbnds any, acc any) any {
	if (rbnds == nil) {
		return reverse(acc)
	} else {
		lhs := alHead(alHead(rbnds))
		s := func() any { if pairp(lhs) { return alHead(lhs) }; return lhs }()
		return xaeModRwBndNames(alTail(rbnds), alCons(s, acc))
	}
}

// Rewrites let/par-let/let* binding initializers and returns rewritten bindings plus the extended lexical map.
func xaeModRwLetBnds(bnds any, lex any, baselex any, isstar any, env any, acc any) any {
	if (bnds == nil) {
		rbnds := reverse(acc)
		return alCons(rbnds, func() any { if alTruthy(isstar) { return lex }; return xaeModAddSymsLex(xaeModRwBndNames(rbnds, nil), baselex) }())
	} else {
		b := alHead(bnds)
		nlhs := xaeModRwBndPair(b, lex, env)
		nrhs := xaeModRwExpr(alHead(alTail(b)), lex, env)
		vname := stringDowncase(alStr(func() any { if pairp(nlhs) { return alHead(nlhs) }; return nlhs }()))
		nlex := func() any { if alTruthy(isstar) { return alPut(lex, vname, true) }; return lex }()
		return xaeModRwLetBnds(alTail(bnds), nlex, baselex, isstar, env, alCons([]any{nlhs, nrhs}, acc))
	}
}

// Rewrites test and body expressions across every clause of a cond form.
func xaeModRwCondCls(cls any, lex any, env any, acc any) any {
	if (cls == nil) {
		return reverse(acc)
	} else {
		return xaeModRwCondCls(alTail(cls), lex, env, alCons(xaeModRwExprs(alHead(cls), lex, env), acc))
	}
}

// Rewrites case clause bodies while leaving literal datum keys untouched.
func xaeModRwCaseCls(cls any, lex any, env any, acc any) any {
	if (cls == nil) {
		return reverse(acc)
	} else {
		cl := alHead(cls)
		return xaeModRwCaseCls(
			alTail(cls),
			lex,
			env,
			alCons(alCons(alHead(cl), xaeModRwExprs(alTail(cl), lex, env)), acc),
		)
	}
}

// Rewrites match and recv-match clauses (including :after timeouts) with per-arm pattern-bound lexical scopes.
func xaeModRwMatchCls(cls any, isrecv any, lex any, env any, acc any) any {
	if (cls == nil) {
		return reverse(acc)
	} else {
		cl := alHead(cls)
		if (alTruthy(isrecv) &&
			pairp(alHead(cl)) &&
			symbolp(alHead(alHead(cl))) &&
			alEqual(stringDowncase(alStr(alHead(alHead(cl)))), ":after")) {
			a0 := alHead(cl)
			nt := xaeModRwExpr(alHead(alTail(a0)), lex, env)
			nb := xaeModRwExprs(alTail(cl), lex, env)
			return xaeModRwMatchCls(
				alTail(cls),
				isrecv,
				lex,
				env,
				alCons(alCons([]any{alSym(":after"), nt}, nb), acc),
			)
		} else {
			pr := xaeModPatEval(alHead(cl), nil, env, lex)
			npat := alHead(pr)
			clex := alTail(pr)
			nb := xaeModRwExprs(alTail(cl), clex, env)
			return xaeModRwMatchCls(alTail(cls), isrecv, lex, env, alCons(alCons(npat, nb), acc))
		}
	}
}

// Extends lexical scope with function parameter names and rewrites parameter type/refinement expressions.
func xaeModRwParams(ps any, lex any, env any) any {
	nlex := xaeModAddSymsLex(ps, lex)
	return alCons(xaeModRwParamsLoop(ps, nlex, env, nil), nlex)
}

// Rewrites parameter type annotations and optional refinement predicates for each parameter entry.
func xaeModRwParamsLoop(ps any, lex any, env any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		p := alHead(ps)
		if pairp(p) {
			nt := xaeModRwType(alHead(alTail(p)), xaeModEnvTpset(env), env)
			if (pairp(alTail(p)) && pairp(alTail(alTail(p)))) {
				np := xaeModRwExpr(nth(2, p), lex, env)
				return xaeModRwParamsLoop(alTail(ps), lex, env, alCons([]any{alHead(p), nt, np}, acc))
			} else {
				return xaeModRwParamsLoop(alTail(ps), lex, env, alCons([]any{alHead(p), nt}, acc))
			}
		} else {
			return xaeModRwParamsLoop(alTail(ps), lex, env, alCons(p, acc))
		}
	}
}

// ---- flow analysis: which quasiquote nodes / quoted symbols of a module's macros (and of the helper functions
// whose result reaches a macro result) can become part of an expansion ----
// fl is t when the value of the expression may reach the macro result (the default for anything the analysis does
// not positively know to be consumed as data). The only constructs that stop the flow are listed in
// xae-mfl-consume-p (comparisons, predicates, arithmetic, string builders), conditions of if/cond, case keys and
// the key/probe arguments of lookups (assoc/member/map-get/get). acc collects the nodes (pairs) that are
// templates and, as strings, the names of variables and functions that were seen in a flowing position (fv, the
// set of those names from the previous pass, makes let-bound variables and helper results flow: fixpoint).
// Identifies data-consuming primitives (comparisons, predicates, math, string builders) that halt template flow.
func xaeMflConsumeP(hn any) any {
	return (alEqual(hn, "equal") ||
		alEqual(hn, "eq") ||
		alEqual(hn, "null") ||
		alEqual(hn, "not") ||
		alEqual(hn, "pairp") ||
		alEqual(hn, "symbolp") ||
		alEqual(hn, "numberp") ||
		alEqual(hn, "stringp") ||
		alEqual(hn, "atom") ||
		alEqual(hn, "length") ||
		alEqual(hn, "len") ||
		alEqual(hn, "has") ||
		alEqual(hn, "map-has") ||
		alEqual(hn, "str") ||
		alEqual(hn, "cat") ||
		alEqual(hn, "format-sexp") ||
		alEqual(hn, "error") ||
		alEqual(hn, "=") ||
		alEqual(hn, "<") ||
		alEqual(hn, ">") ||
		alEqual(hn, "<=") ||
		alEqual(hn, ">=") ||
		alEqual(hn, "+") ||
		alEqual(hn, "-") ||
		alEqual(hn, "*") ||
		alEqual(hn, "/") ||
		alEqual(hn, "mod") ||
		alEqual(hn, "fx=") ||
		alEqual(hn, "fx<") ||
		alEqual(hn, "fx>") ||
		alEqual(hn, "fx<=") ||
		alEqual(hn, "fx>=") ||
		alEqual(hn, "fx+") ||
		alEqual(hn, "fx-"))
}

// results are (parts of) their arguments: the arguments flow when the call's value does
func xaeMflDeriveP(hn any) any {
	return (alEqual(hn, "car") ||
		alEqual(hn, "cdr") ||
		alEqual(hn, "cadr") ||
		alEqual(hn, "cddr") ||
		alEqual(hn, "caar") ||
		alEqual(hn, "nth") ||
		alEqual(hn, "first") ||
		alEqual(hn, "second") ||
		alEqual(hn, "third") ||
		alEqual(hn, "rest") ||
		alEqual(hn, "last"))
}

// Recognizes lookup primitives (assoc, member, map-get, get) whose quoted probe keys are data, not templates.
func xaeMflLookupP(hn any) any {
	return (alEqual(hn, "assoc") || alEqual(hn, "member") || alEqual(hn, "map-get") || alEqual(hn, "get"))
}

// Pointer-identity membership test used to recognize flow-tagged AST template nodes without structural equality.
func xaeMflMemq[A any](x A, xs []A) bool {
	if (xs == nil) {
		return nil
	} else if alEq(x, alHead(xs)) {
		return true
	} else {
		return xaeMflMemq(x, alTail(xs))
	}
}

// Checks whether a symbol's lowercase name is in the set of flowing variable/helper names.
func xaeMflNameInP(v any, fv any) any {
	return (symbolp(v) && (!(v == nil)) && (!(alGet(fv, stringDowncase(alStr(v))) == nil)))
}

// Checks whether any variable in a bind/mv-let target list (bare or typed pair) is in the flowing-names set.
func xaeMflNamesInP(vs any, fv any) any {
	if (pairp(vs) == nil) {
		return nil
	} else if alTruthy(xaeMflNameInP(
		func() any { if pairp(alHead(vs)) { return alHead(alHead(vs)) }; return alHead(vs) }(),
		fv,
	)) {
		return true
	} else {
		return xaeMflNamesInP(alTail(vs), fv)
	}
}

// Recognizes (quote ...) AST nodes during macro template flow analysis.
func xaeMflQuoteFormP(x any) any {
	return (pairp(x) &&
		symbolp(alHead(x)) &&
		alEqual(stringDowncase(alStr(alHead(x))), "quote") &&
		pairp(alTail(x)))
}

// Recognizes quoted def/defun/def-/defun-local/defmacro keywords so emitted definition names stay use-site local.
func xaeMflDefinerQuoteP(x any) any {
	return alAnd(
		xaeMflQuoteFormP(x),
		func() any {
			return alAnd(
				symbolp(nth(1, x)),
				func() any {
					return func() any {
						s := stringDowncase(alStr(nth(1, x)))
						return (alEqual(s, "def") ||
							alEqual(s, "defun") ||
							alEqual(s, "def-") ||
							alEqual(s, "defun-local") ||
							alEqual(s, "defmacro"))
					}()
				},
			)
		},
	)
}

// Mutual-recursion helper dispatching sub-expression flow analysis to xae-mfl-expr.
func xaeMflSub(e any, fl any, fv any, acc any) any {
	return xaeMflExpr(e, fl, fv, acc)
}

// Runs flow analysis across every expression in a list with a uniform flowing flag.
func xaeMflList(xs any, fl any, fv any, acc any) any {
	if pairp(xs) {
		return xaeMflList(alTail(xs), fl, fv, xaeMflSub(alHead(xs), fl, fv, acc))
	} else {
		return acc
	}
}

// lookup arguments: quoted probes are only compared, the other arguments (the table) flow with the call
// a table that is itself computed (a call) and probed with a quoted key is data: its quoted keys must keep matching the
// plain probe, so it is not a template and the helpers building it keep their run-time values
// Recognizes non-quote call expressions when detecting computed lookup tables probed by quoted keys.
func xaeMflCallFormP(x any) any {
	return (pairp(x) && symbolp(alHead(x)) && (!alTruthy(xaeMflQuoteFormP(x))))
}

// Checks whether any argument to a lookup call is a quoted probe literal.
func xaeMflAnyQuoteP(xs any) any {
	if (!pairp(xs)) {
		return nil
	} else if alTruthy(xaeMflQuoteFormP(alHead(xs))) {
		return true
	} else {
		return xaeMflAnyQuoteP(alTail(xs))
	}
}

// Analyzes lookup arguments so quoted probes and computed tables probed by quoted keys do not flow as templates.
func xaeMflLookupArgsIn(xs any, fl any, qp any, fv any, acc any) any {
	if pairp(xs) {
		return xaeMflLookupArgsIn(
			alTail(xs),
			fl,
			qp,
			fv,
			xaeMflSub(
				alHead(xs),
				alAnd(
					fl,
					func() any {
						return ((!alTruthy(xaeMflQuoteFormP(alHead(xs)))) &&
							(!(alTruthy(qp) && alTruthy(xaeMflCallFormP(alHead(xs))))))
					},
				),
				fv,
				acc,
			),
		)
	} else {
		return acc
	}
}

// Entry wrapper analyzing assoc/member/map-get/get arguments for data-vs-template flow.
func xaeMflLookupArgs(xs any, fl any, fv any, acc any) any {
	return xaeMflLookupArgsIn(xs, fl, xaeMflAnyQuoteP(xs), fv, acc)
}

// (list 'def 'name ...) builds a definition: the quoted name belongs to the use site
func xaeMflListArgs(xs any, fv any, acc any) any {
	if (pairp(xs) && alTruthy(xaeMflDefinerQuoteP(alHead(xs))) && pairp(alTail(xs))) {
		return xaeMflList(
			alTail(alTail(xs)),
			true,
			fv,
			xaeMflSub(nth(1, xs), (!(alTruthy(xaeMflQuoteFormP(nth(1, xs))))), fv, acc),
		)
	} else {
		return xaeMflList(xs, true, fv, acc)
	}
}

// Iterative quasiquote walker that propagates flow into depth-0 unquote holes except under quoted holes ',x.
func xaeMflQqLoop(stk any, fl any, fv any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		top := alHead(stk)
		q := alHead(top)
		depth := alTail(top)
		rem := alTail(stk)
		if (pairp(q) == nil) {
			return xaeMflQqLoop(rem, fl, fv, acc)
		} else {
			hd := alHead(q)
			tl := alTail(q)
			if (symbolp(hd) &&
				(alEqual(stringDowncase(alStr(hd)), "unquote") ||
					alEqual(stringDowncase(alStr(hd)), "unquote-splicing")) &&
				pairp(tl) &&
				(alTail(tl) == nil)) {
				if alEqual(depth, 0) {
					return xaeMflQqLoop(rem, fl, fv, xaeMflSub(alHead(tl), fl, fv, acc))
				} else {
					return xaeMflQqLoop(alCons(alCons(alHead(tl), (depth - 1)), rem), fl, fv, acc)
				}
			} else if (symbolp(hd) &&
				alEqual(stringDowncase(alStr(hd)), "quasiquote") &&
				pairp(tl) &&
				(alTail(tl) == nil)) {
				return xaeMflQqLoop(alCons(alCons(alHead(tl), (depth + 1)), rem), fl, fv, acc)
			} else if (symbolp(hd) &&
				alEqual(stringDowncase(alStr(hd)), "quote") &&
				alEqual(depth, 0) &&
				pairp(tl) &&
				(alTail(tl) == nil) &&
				alTruthy(xaeMtpHoleP(alHead(tl)))) {
				return xaeMflQqLoop(rem, fl, fv, xaeMflSub(nth(1, alHead(tl)), nil, fv, acc))
			} else {
				return xaeMflQqLoop(alCons(alCons(hd, depth), alCons(alCons(tl, depth), rem)), fl, fv, acc)
			}
		}
	}
}

// Analyzes cond clauses treating tests as non-flowing conditions and trailing bodies as flowing with the cond.
func xaeMflClauses(cls any, fl any, fv any, acc any) any {
	if (pairp(cls) == nil) {
		return acc
	} else {
		cl := alHead(cls)
		return xaeMflClauses(
			alTail(cls),
			fl,
			fv,
			func() any {
				if (pairp(cl) == nil) {
					return acc
				} else if (pairp(alTail(cl)) == nil) {
					return xaeMflSub(alHead(cl), fl, fv, acc)
				} else {
					return xaeMflList(alTail(cl), fl, fv, xaeMflSub(alHead(cl), nil, fv, acc))
				}
			}(),
		)
	}
}

// Analyzes case/match/recv-match arm bodies while ignoring pattern/key heads.
func xaeMflBodyClauses(cls any, fl any, fv any, acc any) any {
	if (pairp(cls) == nil) {
		return acc
	} else {
		cl := alHead(cls)
		return xaeMflBodyClauses(
			alTail(cls),
			fl,
			fv,
			func() any { if pairp(cl) { return xaeMflList(alTail(cl), fl, fv, acc) }; return acc }(),
		)
	}
}

// Propagates flow to a let binding's initializer only if the bound variable itself is in the flowing-names set.
func xaeMflLetBnds(bnds any, fv any, acc any) any {
	if (pairp(bnds) == nil) {
		return acc
	} else {
		b := alHead(bnds)
		return xaeMflLetBnds(
			alTail(bnds),
			fv,
			func() any {
				if (pairp(b) && pairp(alTail(b))) {
					return xaeMflSub(
						nth(1, b),
						xaeMflNameInP(
							func() any { if pairp(alHead(b)) { return alHead(alHead(b)) }; return alHead(b) }(),
							fv,
						),
						fv,
						acc,
					)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Records flowing call nodes/callee names and routes argument flow according to consume/derive/lookup/list rules.
func xaeMflCall(e any, hd any, hn any, tl any, fl any, fv any, acc any) any {
	acc1 := func() any { if (alTruthy(fl) && (!(hd == nil))) { return alCons(e, alCons(hn, acc)) }; return acc }()
	if alTruthy(xaeMflConsumeP(hn)) {
		return xaeMflList(tl, nil, fv, acc1)
	} else if alTruthy(xaeMflDeriveP(hn)) {
		return xaeMflList(tl, fl, fv, acc1)
	} else if alTruthy(xaeMflLookupP(hn)) {
		return xaeMflLookupArgs(tl, fl, fv, acc1)
	} else if (alEqual(hn, "map-get-or") || alEqual(hn, "get-or")) {
		if (pairp(tl) && pairp(alTail(tl))) {
			acc2 := xaeMflLookupArgs([]any{alHead(tl), alHead(alTail(tl))}, fl, fv, acc1)
			return xaeMflList(alTail(alTail(tl)), fl, fv, acc2)
		} else {
			return xaeMflList(tl, fl, fv, acc1)
		}
	} else if alEqual(hn, "list") {
		return xaeMflListArgs(tl, fv, acc1)
	} else {
		return xaeMflList(tl, true, fv, acc1)
	}
}

// Core flow-analysis visitor collecting quasiquote/quoted-symbol template nodes and flowing variable/helper names.
func xaeMflExpr(e any, fl any, fv any, acc any) any {
	if symbolp(e) {
		if (alTruthy(fl) && (!(e == nil))) {
			return alCons(stringDowncase(alStr(e)), acc)
		} else {
			return acc
		}
	} else if (pairp(e) == nil) {
		return acc
	} else {
		hd := alHead(e)
		tl := alTail(e)
		if (symbolp(hd) == nil) {
			return xaeMflList(e, true, fv, acc)
		} else {
			hn := stringDowncase(alStr(hd))
			if alEqual(hn, "__xa_vec_lit") {
				return acc
			} else if alEqual(hn, "quote") {
				if (alTruthy(fl) && pairp(tl) && symbolp(alHead(tl)) && (!(alHead(tl) == nil))) {
					return alCons(e, acc)
				} else {
					return acc
				}
			} else if alEqual(hn, "quasiquote") {
				if (pairp(tl) && (alTail(tl) == nil)) {
					return xaeMflQqLoop(
						[]any{alCons(alHead(tl), 0)},
						fl,
						fv,
						func() any { if alTruthy(fl) { return alCons(e, acc) }; return acc }(),
					)
				} else {
					return acc
				}
			} else if alEqual(hn, "if") {
				if pairp(tl) {
					return xaeMflList(alTail(tl), fl, fv, xaeMflSub(alHead(tl), nil, fv, acc))
				} else {
					return acc
				}
			} else if alEqual(hn, "cond") {
				return xaeMflClauses(tl, fl, fv, acc)
			} else if (alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) {
				if pairp(tl) {
					return xaeMflList(alTail(tl), fl, fv, xaeMflLetBnds(alHead(tl), fv, acc))
				} else {
					return acc
				}
			} else if (alEqual(hn, "bind") || alEqual(hn, "mv-let")) {
				if (pairp(tl) && pairp(alTail(tl))) {
					return xaeMflList(
						alTail(alTail(tl)),
						fl,
						fv,
						xaeMflSub(nth(1, tl), xaeMflNamesInP(alHead(tl), fv), fv, acc),
					)
				} else {
					return acc
				}
			} else if alEqual(hn, "lambda") {
				if pairp(tl) {
					after := alTail(tl)
					body := func() any {
						if (pairp(after) &&
							symbolp(alHead(after)) &&
							alEqual(stringDowncase(alStr(alHead(after))), "->") &&
							pairp(alTail(after))) {
							return alTail(alTail(after))
						} else {
							return after
						}
					}()
					return xaeMflList(body, fl, fv, acc)
				} else {
					return acc
				}
			} else if alEqual(hn, "case") {
				if pairp(tl) {
					return xaeMflBodyClauses(alTail(tl), fl, fv, xaeMflSub(alHead(tl), nil, fv, acc))
				} else {
					return acc
				}
			} else if alEqual(hn, "match") {
				if pairp(tl) {
					return xaeMflBodyClauses(alTail(tl), fl, fv, xaeMflSub(alHead(tl), true, fv, acc))
				} else {
					return acc
				}
			} else if alEqual(hn, "recv-match") {
				return xaeMflBodyClauses(tl, fl, fv, acc)
			} else if (alEqual(hn, "and") ||
				alEqual(hn, "or") ||
				alEqual(hn, "progn") ||
				alEqual(hn, "values") ||
				alEqual(hn, "catch-return") ||
				alEqual(hn, "return-val") ||
				alEqual(hn, "with-arena") ||
				alEqual(hn, "future") ||
				alEqual(hn, "->>")) {
				return xaeMflList(tl, fl, fv, acc)
			} else {
				return xaeMflCall(e, hd, hn, tl, fl, fv, acc)
			}
		}
	}
}

// Analyzes a function/macro body so only the final tail expression flows into its return value.
func xaeMflBodyLoop(xs any, fv any, acc any) any {
	if (pairp(xs) == nil) {
		return acc
	} else if (pairp(alTail(xs)) == nil) {
		return xaeMflSub(alHead(xs), true, fv, acc)
	} else {
		return xaeMflBodyLoop(alTail(xs), fv, xaeMflSub(alHead(xs), nil, fv, acc))
	}
}

// body forms of a (def name params [-> ret] [!caps] body...) form
func xaeMflDefBody(f any) any {
	after := alTail(alTail(alTail(f)))
	hasret := (pairp(after) && symbolp(alHead(after)) && alEqual(stringDowncase(alStr(alHead(after))), "->"))
	after1 := func() any { if alTruthy(hasret) { return alTail(alTail(after)) }; return after }()
	hascap := alAnd(
		pairp(after1),
		func() any {
			return alAnd(
				pairp(alTail(after1)),
				func() any {
					return alOr(
						xaeSymBangP(alHead(after1)),
						func() any {
							return alAnd(pairp(alHead(after1)), func() any { return xaeSymBangP(alHead(alHead(after1))) })
						},
					)
				},
			)
		},
	)
	if alTruthy(hascap) {
		return alTail(after1)
	} else {
		return after1
	}
}

// the analysable functions of a module: (macro-p name body-forms); macros always return their body's value,
// helper functions only when some flowing position names them (name in fv)
func xaeMflSpecs(forms any, acc any) any {
	if (pairp(forms) == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		return xaeMflSpecs(
			alTail(forms),
			func() any {
				if (pairp(f) && symbolp(alHead(f)) && pairp(alTail(f)) && pairp(alTail(alTail(f)))) {
					hn := stringDowncase(alStr(alHead(f)))
					if (alEqual(hn, "defmacro") && symbolp(nth(1, f))) {
						return alCons([]any{true, "", alTail(alTail(alTail(f)))}, acc)
					} else if ((alEqual(hn, "def") ||
							alEqual(hn, "defun") ||
							alEqual(hn, "def-") ||
							alEqual(hn, "defun-local")) &&
						(!(xaeDefHdrName(nth(1, f)) == nil))) {
						return alCons([]any{nil, stringDowncase(alStr(xaeDefHdrName(nth(1, f)))), xaeMflDefBody(f)}, acc)
					} else {
						return acc
					}
				} else {
					return acc
				}
			}(),
		)
	}
}

// Checks whether a module defines at least one defmacro so hygiene flow analysis can be skipped otherwise.
func xaeMflHasMacroP(specs any) any {
	if (specs == nil) {
		return nil
	} else if alTruthy(alHead(alHead(specs))) {
		return true
	} else {
		return xaeMflHasMacroP(alTail(specs))
	}
}

// Runs one flow-analysis pass over all module macros and any helper functions currently marked flowing.
func xaeMflPass(specs any, fv any, acc any) any {
	if (specs == nil) {
		return acc
	} else {
		sp := alHead(specs)
		return xaeMflPass(
			alTail(specs),
			fv,
			func() any { if (alTruthy(nth(0, sp)) || (!(alGet(fv, nth(1, sp)) == nil))) { return xaeMflBodyLoop(nth(2, sp), fv, acc) }; return acc }(),
		)
	}
}

// Adds newly discovered flowing variable and helper names into the fixpoint set fv.
func xaeMflGrow(acc any, fv any) any {
	if (acc == nil) {
		return fv
	} else if (stringp(alHead(acc)) && (alGet(fv, alHead(acc)) == nil)) {
		return xaeMflGrow(alTail(acc), alPut(fv, alHead(acc), true))
	} else {
		return xaeMflGrow(alTail(acc), fv)
	}
}

// Filters collected flow-analysis entries down to the pair AST nodes representing hygienic templates.
func xaeMflNodes(acc any, out any) any {
	if (acc == nil) {
		return out
	} else if pairp(alHead(acc)) {
		return xaeMflNodes(alTail(acc), alCons(alHead(acc), out))
	} else {
		return xaeMflNodes(alTail(acc), out)
	}
}

// Iterates flow-analysis passes until the flowing-names set reaches a fixpoint, returning (fv . template-nodes).
func xaeMflFix(specs any, fv any) any {
	acc := xaeMflPass(specs, fv, nil)
	nf := xaeMflGrow(acc, fv)
	if alEq(nf, fv) {
		return alCons(fv, xaeMflNodes(acc, nil))
	} else {
		return xaeMflFix(specs, nf)
	}
}

// (flowing-names . template-nodes) of a module body (list of forms)
func xaeMflModule(forms any) any {
	specs := xaeMflSpecs(forms, nil)
	if alTruthy(xaeMflHasMacroP(specs)) {
		return xaeMflFix(specs, map[any]any{})
	} else {
		return alCons(map[any]any{}, nil)
	}
}

// ---- scope-aware template walker ----
// Recognizes unary (unquote ...) and (unquote-splicing ...) holes inside a quasiquote template.
func xaeMtpHoleP(x any) any {
	return alAnd(
		pairp(x),
		func() any {
			return alAnd(
				symbolp(alHead(x)),
				func() any {
					return alAnd(
						pairp(alTail(x)),
						func() any {
							return alAnd(
								(alTail(alTail(x)) == nil),
								func() any {
									return func() any {
										hn := stringDowncase(alStr(alHead(x)))
										return (alEqual(hn, "unquote") || alEqual(hn, "unquote-splicing"))
									}()
								},
							)
						},
					)
				},
			)
		},
	)
}

// Rewrites the expression inside an unquote/unquote-splicing hole using the macro's own lexical scope.
func xaeMtpHole(x any, mlex any, env any) any {
	return []any{alHead(x), xaeModRwExpr(nth(1, x), mlex, env)}
}

// template data / unsupported shapes: nothing is renamed, only unquote holes are processed
func xaeMtpOpaque(f any, mlex any, env any) any {
	return xaeModRwQq(f, 0, mlex, env)
}

// Qualifies a free template symbol in the defining module, leaving unknown-prefix slash symbols untouched.
func xaeMtpSym(s any, sc any, env any) any {
	nm := stringDowncase(alStr(s))
	sl := xaeModLastSlash(nm, 0, -1)
	if ((sl >= 0) && ((sl <= 0) || (alGet(alAt(env, 5), alSub(nm, 0, sl)) == nil))) {
		return s
	} else {
		return xaeModRwSym(s, sc, nil, env)
	}
}

// Records a template-introduced binder (skipping &rest and unquote holes) into the template lexical scope.
func xaeMtpBind(x any, sc any) any {
	s := func() any { if (pairp(x) && (xaeMtpHoleP(x) == nil)) { return alHead(x) }; return x }()
	if (symbolp(s) && (!(s == nil)) && (!(alEqual(stringDowncase(alStr(s)), "&rest")))) {
		return alPut(sc, stringDowncase(alStr(s)), true)
	} else {
		return sc
	}
}

// Reverses accumulated template elements onto a possibly dotted tail without losing improper-list shape.
func xaeMtpRevOnto(acc any, tail any) any {
	if (acc == nil) {
		return tail
	} else {
		return xaeMtpRevOnto(alTail(acc), alCons(alHead(acc), tail))
	}
}

// Mutual-recursion helper dispatching template sub-form rewriting to xae-mtp-expr.
func xaeMtpSub(f any, sc any, mlex any, env any) any {
	return xaeMtpExpr(f, sc, mlex, env)
}

// Rewrites a sequence of template expressions while preserving dotted tails and tail unquote holes.
func xaeMtpListLoop(xs any, sc any, mlex any, env any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if (pairp(xs) == nil) {
		return xaeMtpRevOnto(acc, xs)
	} else if alTruthy(xaeMtpHoleP(xs)) {
		return xaeMtpRevOnto(acc, xaeMtpHole(xs, mlex, env))
	} else {
		return xaeMtpListLoop(alTail(xs), sc, mlex, env, alCons(xaeMtpSub(alHead(xs), sc, mlex, env), acc))
	}
}

// Rewrites a list of template sub-expressions under the current template and macro lexical scopes.
func xaeMtpList(xs any, sc any, mlex any, env any) any {
	return xaeMtpListLoop(xs, sc, mlex, env, nil)
}

// names a (proper) parameter / variable list binds; nil when the shape is not a plain list of symbols,
// typed pairs (name type [default]) and unquote holes
func xaeMtpParamsOk(ps any) any {
	if (ps == nil) {
		return true
	} else if (pairp(ps) == nil) {
		return nil
	} else if alTruthy(xaeMtpHoleP(ps)) {
		return true
	} else {
		p := alHead(ps)
		if (symbolp(p) ||
			alTruthy(xaeMtpHoleP(p)) ||
			(pairp(p) &&
				symbolp(alHead(p)) &&
				pairp(alTail(p)) &&
				alTruthy(xaeProperListP(p)) &&
				(xaeProperListLenLoop(p, 0) <= 3))) {
			return xaeMtpParamsOk(alTail(ps))
		} else {
			return nil
		}
	}
}

// Maps xae-mtp-rw-type across compound type arguments inside a hygienic macro template.
func xaeMtpRwTypeList(xs any, mlex any, env any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaeMtpRwTypeList(alTail(xs), mlex, env, alCons(xaeMtpRwType(alHead(xs), mlex, env), acc))
	}
}

// Rewrites a type expression inside a macro template, honoring unquote holes, active generic tparams, and fn effect clauses.
func xaeMtpRwType(texpr any, mlex any, env any) any {
	if (texpr == nil) {
		return nil
	} else if alTruthy(xaeMtpHoleP(texpr)) {
		return xaeMtpHole(texpr, mlex, env)
	} else if symbolp(texpr) {
		return xaeModRwType(texpr, xaeModEnvTpset(env), env)
	} else if (pairp(texpr) && alTruthy(xaeProperListP(texpr))) {
		hd := alHead(texpr)
		args := alTail(texpr)
		if (symbolp(hd) &&
			(!(hd == nil)) &&
			alTruthy(func() any {
				hs := stringDowncase(alStr(hd))
				return (alEqual(hs, "fn") || alEqual(hs, "function"))
			}()) &&
			pairp(args) &&
			pairp(alTail(args)) &&
			((alTail(alTail(args)) == nil) || (alTail(alTail(alTail(args))) == nil))) {
			ps := alHead(args)
			rps := func() any {
				if alTruthy(xaeMtpHoleP(ps)) {
					return xaeMtpHole(ps, mlex, env)
				} else if (pairp(ps) && alTruthy(xaeProperListP(ps))) {
					return xaeMtpRwTypeList(ps, mlex, env, nil)
				} else {
					return xaeMtpRwType(ps, mlex, env)
				}
			}()
			rret := xaeMtpRwType(alHead(alTail(args)), mlex, env)
			if (alTail(alTail(args)) == nil) {
				return []any{hd, rps, rret}
			} else {
				return []any{hd, rps, rret, xaeMtpOpaque(nth(2, args), mlex, env)}
			}
		} else {
			return xaeMtpRwTypeList(texpr, mlex, env, nil)
		}
	} else {
		return xaeMtpOpaque(texpr, mlex, env)
	}
}

// Checks that every type parameter entry in a template generic def header is a non-nil symbol or unquote hole.
func xaeMtpHdrTpsOk(tps any) any {
	if (tps == nil) {
		return true
	} else if (pairp(tps) == nil) {
		return nil
	} else if ((symbolp(alHead(tps)) && (!(alHead(tps) == nil))) || alTruthy(xaeMtpHoleP(alHead(tps)))) {
		return xaeMtpHdrTpsOk(alTail(tps))
	} else {
		return nil
	}
}

// Checks whether a template def header is a valid plain name, unquote hole, or generic (name tp1 ...) list.
func xaeMtpHdrOk(hdr any) any {
	return alOr(
		(symbolp(hdr) && (!(hdr == nil))),
		func() any {
			return alOr(
				xaeMtpHoleP(hdr),
				func() any {
					return alAnd(
						pairp(hdr),
						func() any {
							return alAnd(
								xaeProperListP(hdr),
								func() any {
									return alAnd(
										pairp(alTail(hdr)),
										func() any {
											return alAnd(
												alOr(
													(symbolp(alHead(hdr)) && (!(alHead(hdr) == nil))),
													func() any {
														return xaeMtpHoleP(alHead(hdr))
													},
												),
												func() any {
													return xaeMtpHdrTpsOk(alTail(hdr))
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
}

// Collects literal value type-parameter names (skipping ! effect params) from a template generic def header into a tpset map.
func xaeMtpHdrTpset(tps any, acc XaeStrSet) XaeStrSet {
	if (pairp(tps) == nil) {
		return acc
	} else if (symbolp(alHead(tps)) && (!(alHead(tps) == nil)) && (!alTruthy(xaeSymBangP(alHead(tps))))) {
		return xaeMtpHdrTpset(alTail(tps), alPut(acc, stringDowncase(alStr(alHead(tps))), true))
	} else {
		return xaeMtpHdrTpset(alTail(tps), acc)
	}
}

// Rewrites unquote holes inside a generic template def header while leaving literal name and tparams intact.
func xaeMtpRwHdrList(xs any, mlex any, env any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		x := alHead(xs)
		return xaeMtpRwHdrList(
			alTail(xs),
			mlex,
			env,
			alCons(func() any { if alTruthy(xaeMtpHoleP(x)) { return xaeMtpHole(x, mlex, env) }; return x }(), acc),
		)
	}
}

// Rewrites a plain or generic template def header, processing only unquote holes.
func xaeMtpRwHdr(hdr any, mlex any, env any) any {
	if alTruthy(xaeMtpHoleP(hdr)) {
		return xaeMtpHole(hdr, mlex, env)
	} else if pairp(hdr) {
		return xaeMtpRwHdrList(hdr, mlex, env, nil)
	} else {
		return hdr
	}
}

// Rewrites a template def's -> return type or (T pred) refinement hygienically under the def's tpset and scope.
func xaeMtpRwRet(rawret any, sc any, mlex any, env any) any {
	if alTruthy(xaeMtpHoleP(rawret)) {
		return xaeMtpHole(rawret, mlex, env)
	} else {
		typs := xaeModAllTypesMap(env)
		aliases := alAt(env, 5)
		modmap := alAt(env, 6)
		tpset := xaeModEnvTpset(env)
		if (pairp(rawret) && (xaeProperListLenLoop(rawret, 0) == 2)) {
			t0 := alHead(rawret)
			p0 := alHead(alTail(rawret))
			resTp := alHas(tpset, "result")
			resTy := func() any {
				ar := xaeModLookupTypeArity("result", typs, aliases, modmap)
				return ((!(ar == nil)) && (ar == 0))
			}()
			t0NonAtomic := alAnd(
				symbolp(t0),
				func() any {
					return alAnd(
						(!(t0 == nil)),
						func() any {
							return func() any {
								ts := stringDowncase(alStr(t0))
								return (alEqual(ts, "values") ||
									alEqual(ts, "fn") ||
									alEqual(ts, "function") ||
									alEqual(ts, "struct") ||
									alEqual(ts, "?") ||
									alEqual(ts, "tuple"))
							}()
						},
					)
				},
			)
			hasRes := alAnd((!alTruthy(resTp)), func() any { return xaeRetMentionsResultP(p0) })
			if alTruthy(xaeMtpHoleP(p0)) {
				return xaeMtpRwType(rawret, mlex, env)
			} else if ((!alTruthy(resTp)) &&
				(!alTruthy(resTy)) &&
				(!alTruthy(t0NonAtomic)) &&
				alEq(p0, alSym("result"))) {
				return []any{xaeMtpRwType(t0, mlex, env), xaeMtpSub(p0, sc, mlex, env)}
			} else if (!pairp(p0)) {
				return xaeMtpRwType(rawret, mlex, env)
			} else if (symbolp(t0) && (!(t0 == nil))) {
				ts := stringDowncase(alStr(t0))
				if (alEqual(ts, "values") ||
					alEqual(ts, "fn") ||
					alEqual(ts, "function") ||
					alEqual(ts, "struct") ||
					alEqual(ts, "?") ||
					alEqual(ts, "tuple")) {
					return xaeMtpRwType(rawret, mlex, env)
				} else if (alEqual(ts, "list") ||
					alEqual(ts, "vec") ||
					alEqual(ts, "pvec") ||
					alEqual(ts, "!vec") ||
					alEqual(ts, "map") ||
					alEqual(ts, "!map") ||
					alEqual(ts, "pair") ||
					alEqual(ts, "future")) {
					if (alTruthy(hasRes) || alTruthy(xaeRetPredHeadP(p0))) {
						return []any{xaeMtpRwType(t0, mlex, env), xaeMtpSub(p0, sc, mlex, env)}
					} else {
						return xaeMtpRwType(rawret, mlex, env)
					}
				} else {
					ar := xaeModLookupTypeArity(ts, typs, aliases, modmap)
					if ((!(ar == nil)) && (ar > 0)) {
						if ((ar == 1) &&
							(!alTruthy(hasRes)) &&
							alTruthy(xaeModTypeExprP(p0, typs, aliases, modmap, tpset))) {
							return xaeMtpRwType(rawret, mlex, env)
						} else if alTruthy(hasRes) {
							return []any{xaeMtpRwType(t0, mlex, env), xaeMtpSub(p0, sc, mlex, env)}
						} else {
							return xaeMtpRwType(rawret, mlex, env)
						}
					} else if alTruthy(xaeModTypeExprP(rawret, typs, aliases, modmap, tpset)) {
						return xaeMtpRwType(rawret, mlex, env)
					} else {
						return []any{xaeMtpRwType(t0, mlex, env), xaeMtpSub(p0, sc, mlex, env)}
					}
				}
			} else {
				return []any{xaeMtpRwType(t0, mlex, env), xaeMtpSub(p0, sc, mlex, env)}
			}
		} else {
			return xaeMtpRwType(rawret, mlex, env)
		}
	}
}

// Collects literal parameter names before rewriting refinements, leaving unquote holes opaque.
func xaeMtpParamsScope(ps any, sc any) any {
	if ((pairp(ps) == nil) || alTruthy(xaeMtpHoleP(ps))) {
		return sc
	} else {
		return xaeMtpParamsScope(alTail(ps), xaeMtpBind(alHead(ps), sc))
	}
}

// Rewrites template parameter types, in-scope refinements, and unquote holes.
func xaeMtpParamsLoop(ps any, sc any, mlex any, env any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else if (pairp(ps) == nil) {
		return xaeMtpRevOnto(acc, ps)
	} else if alTruthy(xaeMtpHoleP(ps)) {
		return xaeMtpRevOnto(acc, xaeMtpHole(ps, mlex, env))
	} else {
		p := alHead(ps)
		return xaeMtpParamsLoop(
			alTail(ps),
			sc,
			mlex,
			env,
			alCons(func() any {
				if alTruthy(xaeMtpHoleP(p)) {
					return xaeMtpHole(p, mlex, env)
				} else if pairp(p) {
					if pairp(alTail(alTail(p))) {
						return []any{alHead(p), xaeMtpRwType(nth(1, p), mlex, env), xaeMtpSub(nth(2, p), sc, mlex, env)}
					} else {
						return []any{alHead(p), xaeMtpRwType(nth(1, p), mlex, env)}
					}
				} else {
					return p
				}
			}(), acc),
		)
	}
}

// Returns rewritten template parameters and their scope for the surrounding body and contracts.
func xaeMtpParams(ps any, sc any, mlex any, env any) any {
	psc := xaeMtpParamsScope(ps, sc)
	return alCons(xaeMtpParamsLoop(ps, psc, mlex, env, nil), psc)
}

// Scope-aware template rewriter for (lambda params [-> RetType] body...), falling back to opaque on non-standard shapes.
func xaeMtpLambda(f any, sc any, mlex any, env any) any {
	if (pairp(alTail(f)) && alTruthy(xaeMtpParamsOk(nth(1, f)))) {
		pr := xaeMtpParams(nth(1, f), sc, mlex, env)
		after := alTail(alTail(f))
		hasret := (pairp(after) &&
			symbolp(alHead(after)) &&
			alEqual(stringDowncase(alStr(alHead(after))), "->") &&
			pairp(alTail(after)) &&
			pairp(alTail(alTail(after))))
		if alTruthy(hasret) {
			return alCons(alHead(f), alCons(alHead(pr), alCons(alHead(after), alCons(xaeMtpRwType(alHead(alTail(after)), mlex, env), xaeMtpList(alTail(alTail(after)), alTail(pr), mlex, env)))))
		} else {
			return alCons(alHead(f), alCons(alHead(pr), xaeMtpList(after, alTail(pr), mlex, env)))
		}
	} else {
		return xaeMtpOpaque(f, mlex, env)
	}
}

// Rewrites leading requires/ensures/decreases clauses of a template def body, scoping result only inside ensures.
func xaeMtpContractsBody(xs any, sc any, mlex any, env any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if (pairp(xs) == nil) {
		return xaeMtpRevOnto(acc, xs)
	} else if alTruthy(xaeMtpHoleP(xs)) {
		return xaeMtpRevOnto(acc, xaeMtpHole(xs, mlex, env))
	} else {
		f := alHead(xs)
		if alTruthy(xaeMtpHoleP(f)) {
			return xaeMtpContractsBody(alTail(xs), sc, mlex, env, alCons(xaeMtpHole(f, mlex, env), acc))
		} else if ((!(alTail(xs) == nil)) && pairp(f) && symbolp(alHead(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if alEqual(hn, "ensures") {
				return xaeMtpContractsBody(
					alTail(xs),
					sc,
					mlex,
					env,
					alCons(alCons(alHead(f), xaeMtpList(alTail(f), alPut(sc, "result", true), mlex, env)), acc),
				)
			} else if (alEqual(hn, "requires") || alEqual(hn, "decreases")) {
				return xaeMtpContractsBody(
					alTail(xs),
					sc,
					mlex,
					env,
					alCons(alCons(alHead(f), xaeMtpList(alTail(f), sc, mlex, env)), acc),
				)
			} else {
				return xaeMtpListLoop(xs, sc, mlex, env, acc)
			}
		} else {
			return xaeMtpListLoop(xs, sc, mlex, env, acc)
		}
	}
}

// (def name|(name tp1 ...) params [-> ret] [!caps] body...) emitted by a template: name/tparams belong to use site; params scope contracts/body (`result` only in return refinements and `ensures`).
func xaeMtpDef(f any, sc any, mlex any, env any) any {
	hdr := func() any { if pairp(alTail(f)) { return nth(1, f) }; return nil }()
	after := func() any { if (pairp(alTail(f)) && pairp(alTail(alTail(f)))) { return alTail(alTail(alTail(f))) }; return nil }()
	isdm := alEqual(stringDowncase(alStr(alHead(f))), "defmacro")
	if (pairp(alTail(f)) &&
		pairp(alTail(alTail(f))) &&
		alTruthy(xaeMtpHdrOk(hdr)) &&
		(symbolp(hdr) || alTruthy(xaeMtpHoleP(hdr)) || (!alTruthy(isdm))) &&
		alTruthy(xaeMtpParamsOk(nth(2, f)))) {
		hasret := ((!alTruthy(isdm)) &&
			pairp(after) &&
			symbolp(alHead(after)) &&
			alEqual(stringDowncase(alStr(alHead(after))), "->"))
		retok := ((!alTruthy(hasret)) || (pairp(alTail(after)) && pairp(alTail(alTail(after)))))
		if (!alTruthy(retok)) {
			return xaeMtpOpaque(f, mlex, env)
		} else {
			tpset := func() any { if (pairp(hdr) && (!alTruthy(xaeMtpHoleP(hdr)))) { return xaeMtpHdrTpset(alTail(hdr), map[any]any{}) }; return map[any]any{} }()
			env1 := xaeModEnvWithTpset(env, tpset)
			pr := xaeMtpParams(nth(2, f), sc, mlex, env1)
			bsc := alTail(pr)
			nhdr := xaeMtpRwHdr(hdr, mlex, env)
			nret := func() any { if alTruthy(hasret) { return xaeMtpRwRet(alHead(alTail(after)), alPut(bsc, "result", true), mlex, env1) }; return nil }()
			after1 := func() any { if alTruthy(hasret) { return alTail(alTail(after)) }; return after }()
			hascap := alAnd(
				(!alTruthy(isdm)),
				func() any {
					return alAnd(
						pairp(after1),
						func() any {
							return alAnd(
								pairp(alTail(after1)),
								func() any {
									return alOr(
										xaeSymBangP(alHead(after1)),
										func() any {
											return alAnd(pairp(alHead(after1)), func() any { return xaeSymBangP(alHead(alHead(after1))) })
										},
									)
								},
							)
						},
					)
				},
			)
			rem := func() any { if alTruthy(hascap) { return alTail(after1) }; return after1 }()
			nbody := func() any { if alTruthy(isdm) { return xaeMtpList(rem, bsc, mlex, env1) }; return xaeMtpContractsBody(rem, bsc, mlex, env1, nil) }()
			wcap := func() any { if alTruthy(hascap) { return alCons(alHead(after1), nbody) }; return nbody }()
			nrest := func() any { if alTruthy(hasret) { return alCons(alHead(after), alCons(nret, wcap)) }; return wcap }()
			return alCons(alHead(f), alCons(nhdr, alCons(alHead(pr), nrest)))
		}
	} else {
		return xaeMtpOpaque(f, mlex, env)
	}
}

// Validates that a template let/let* binding list has standard symbol, hole, or (lhs init) entries.
func xaeMtpBndsOk(bnds any) any {
	if (bnds == nil) {
		return true
	} else if (pairp(bnds) == nil) {
		return nil
	} else {
		b := alHead(bnds)
		if ((symbolp(b) && (!(b == nil))) ||
			alTruthy(xaeMtpHoleP(b)) ||
			(pairp(b) &&
				alTruthy(xaeProperListP(b)) &&
				pairp(alTail(b)) &&
				(alTail(alTail(b)) == nil) &&
				(symbolp(alHead(b)) ||
					alTruthy(xaeMtpHoleP(alHead(b))) ||
					(pairp(alHead(b)) &&
						symbolp(alHead(alHead(b))) &&
						pairp(alTail(alHead(b))) &&
						(alTail(alTail(alHead(b))) == nil))))) {
			return xaeMtpBndsOk(alTail(bnds))
		} else {
			return nil
		}
	}
}

// rewrite the inits of a let-style binding list; returns (rewritten-bindings . scope-for-body)
func xaeMtpBndsLoop(bnds any, sc any, isstar any, nsc any, mlex any, env any, acc any) any {
	if (pairp(bnds) == nil) {
		return alCons(reverse(acc), nsc)
	} else {
		b := alHead(bnds)
		if alTruthy(xaeMtpHoleP(b)) {
			return xaeMtpBndsLoop(alTail(bnds), sc, isstar, nsc, mlex, env, alCons(xaeMtpHole(b, mlex, env), acc))
		} else if pairp(b) {
			lhs := alHead(b)
			init := xaeMtpSub(nth(1, b), func() any { if alTruthy(isstar) { return nsc }; return sc }(), mlex, env)
			nlhs := func() any {
				if alTruthy(xaeMtpHoleP(lhs)) {
					return xaeMtpHole(lhs, mlex, env)
				} else if pairp(lhs) {
					return []any{alHead(lhs), xaeMtpRwType(nth(1, lhs), mlex, env)}
				} else {
					return lhs
				}
			}()
			return xaeMtpBndsLoop(
				alTail(bnds),
				sc,
				isstar,
				xaeMtpBind(lhs, nsc),
				mlex,
				env,
				alCons([]any{nlhs, init}, acc),
			)
		} else {
			return xaeMtpBndsLoop(alTail(bnds), sc, isstar, xaeMtpBind(b, nsc), mlex, env, alCons(b, acc))
		}
	}
}

// Scope-aware template rewriter for let/let*/par-let, propagating sequential vs parallel binder scopes.
func xaeMtpLet(f any, sc any, mlex any, env any) any {
	bnds := nth(1, f)
	if (pairp(alTail(f)) == nil) {
		return xaeMtpOpaque(f, mlex, env)
	} else if alTruthy(xaeMtpHoleP(bnds)) {
		return alCons(alHead(f), alCons(xaeMtpHole(bnds, mlex, env), xaeMtpList(alTail(alTail(f)), sc, mlex, env)))
	} else if alTruthy(xaeMtpBndsOk(bnds)) {
		isstar := alEqual(stringDowncase(alStr(alHead(f))), "let*")
		br := xaeMtpBndsLoop(bnds, sc, isstar, sc, mlex, env, nil)
		return alCons(alHead(f), alCons(alHead(br), xaeMtpList(alTail(alTail(f)), alTail(br), mlex, env)))
	} else {
		return xaeMtpOpaque(f, mlex, env)
	}
}

// Scope-aware template rewriter for (bind/mv-let vars producer body...), scoping vars only over body.
func xaeMtpBindForm(f any, sc any, mlex any, env any) any {
	if (pairp(alTail(f)) && pairp(alTail(alTail(f))) && alTruthy(xaeMtpParamsOk(nth(1, f)))) {
		pr := xaeMtpParams(nth(1, f), sc, mlex, env)
		return alCons(alHead(f), alCons(alHead(pr), alCons(xaeMtpSub(nth(2, f), sc, mlex, env), xaeMtpList(alTail(alTail(alTail(f))), alTail(pr), mlex, env))))
	} else {
		return xaeMtpOpaque(f, mlex, env)
	}
}

// Rewrites template cond clauses while preserving unquote holes and dotted tails.
func xaeMtpCondCls(cls any, sc any, mlex any, env any, acc any) any {
	if (cls == nil) {
		return reverse(acc)
	} else if (pairp(cls) == nil) {
		return xaeMtpRevOnto(acc, cls)
	} else if alTruthy(xaeMtpHoleP(cls)) {
		return xaeMtpRevOnto(acc, xaeMtpHole(cls, mlex, env))
	} else {
		cl := alHead(cls)
		return xaeMtpCondCls(
			alTail(cls),
			sc,
			mlex,
			env,
			alCons(func() any { if alTruthy(xaeMtpHoleP(cl)) { return xaeMtpHole(cl, mlex, env) }; return xaeMtpList(cl, sc, mlex, env) }(), acc),
		)
	}
}

// Rewrites template case clauses keeping datum keys opaque (holes only) and rewriting arm bodies.
func xaeMtpCaseCls(cls any, sc any, mlex any, env any, acc any) any {
	if (cls == nil) {
		return reverse(acc)
	} else if (pairp(cls) == nil) {
		return xaeMtpRevOnto(acc, cls)
	} else if alTruthy(xaeMtpHoleP(cls)) {
		return xaeMtpRevOnto(acc, xaeMtpHole(cls, mlex, env))
	} else {
		cl := alHead(cls)
		return xaeMtpCaseCls(
			alTail(cls),
			sc,
			mlex,
			env,
			alCons(func() any {
				if alTruthy(xaeMtpHoleP(cl)) {
					return xaeMtpHole(cl, mlex, env)
				} else if pairp(cl) {
					return alCons(xaeMtpOpaque(alHead(cl), mlex, env), xaeMtpList(alTail(cl), sc, mlex, env))
				} else {
					return cl
				}
			}(), acc),
		)
	}
}

// Iteratively detects whether a match pattern contains any unquote/unquote-splicing hole.
func xaeMtpPatHasHole(stk any) any {
	if (stk == nil) {
		return nil
	} else if alTruthy(xaeMtpHoleP(alHead(stk))) {
		return true
	} else if pairp(alHead(stk)) {
		return xaeMtpPatHasHole(alCons(alHead(alHead(stk)), alCons(alTail(alHead(stk)), alTail(stk))))
	} else {
		return xaeMtpPatHasHole(alTail(stk))
	}
}

// variables an opaque (hole-carrying) pattern may bind: every symbol except list heads, quoted data, _ and t
func xaeMtpPatSyms(stk any, sc any) any {
	if (stk == nil) {
		return sc
	} else if symbolp(alHead(stk)) {
		s := stringDowncase(alStr(alHead(stk)))
		if ((alHead(stk) == nil) || alEqual(s, "_") || alEqual(s, "t")) {
			return xaeMtpPatSyms(alTail(stk), sc)
		} else {
			return xaeMtpPatSyms(alTail(stk), alPut(sc, s, true))
		}
	} else if pairp(alHead(stk)) {
		p := alHead(stk)
		if (symbolp(alHead(p)) &&
			(alEqual(stringDowncase(alStr(alHead(p))), "quote") ||
				alEqual(stringDowncase(alStr(alHead(p))), "__xa_vec_lit"))) {
			return xaeMtpPatSyms(alTail(stk), sc)
		} else {
			return xaeMtpPatSyms(
				alCons(func() any { if symbolp(alHead(p)) { return alTail(p) }; return alHead(p) }(), alCons(func() any { if symbolp(alHead(p)) { return nil }; return alTail(p) }(), alTail(stk))),
				sc,
			)
		}
	} else {
		return xaeMtpPatSyms(alTail(stk), sc)
	}
}

// Rewrites template match/recv-match clauses (including :after and hole-carrying patterns) with per-arm scopes.
func xaeMtpMatchCls(cls any, isrecv any, sc any, mlex any, env any, acc any) any {
	if (cls == nil) {
		return reverse(acc)
	} else if (pairp(cls) == nil) {
		return xaeMtpRevOnto(acc, cls)
	} else if alTruthy(xaeMtpHoleP(cls)) {
		return xaeMtpRevOnto(acc, xaeMtpHole(cls, mlex, env))
	} else {
		cl := alHead(cls)
		return xaeMtpMatchCls(
			alTail(cls),
			isrecv,
			sc,
			mlex,
			env,
			alCons(func() any {
				if alTruthy(xaeMtpHoleP(cl)) {
					return xaeMtpHole(cl, mlex, env)
				} else if (pairp(cl) == nil) {
					return cl
				} else if (alTruthy(isrecv) &&
					pairp(alHead(cl)) &&
					symbolp(alHead(alHead(cl))) &&
					alEqual(stringDowncase(alStr(alHead(alHead(cl)))), ":after") &&
					pairp(alTail(alHead(cl)))) {
					return alCons([]any{alHead(alHead(cl)), xaeMtpSub(nth(1, alHead(cl)), sc, mlex, env)}, xaeMtpList(alTail(cl), sc, mlex, env))
				} else if alTruthy(xaeMtpPatHasHole([]any{alHead(cl)})) {
					return alCons(xaeMtpOpaque(alHead(cl), mlex, env), xaeMtpList(alTail(cl), xaeMtpPatSyms([]any{alHead(cl)}, sc), mlex, env))
				} else {
					pr := xaeModPatEval(alHead(cl), nil, env, sc)
					return alCons(alHead(pr), xaeMtpList(alTail(cl), alTail(pr), mlex, env))
				}
			}(), acc),
		)
	}
}

// Qualifies a macro-template call head, rewriting unshadowed control/effectful builtins to unshadowable __xa_b_* aliases.
func xaeMtpCallHead(s any, sc any, env any) any {
	r := xaeMtpSym(s, sc, env)
	if (symbolp(r) && alEq(r, s) && (!(s == nil))) {
		nm := stringDowncase(alStr(s))
		if ((alHas(sc, nm) == nil) && alTruthy(xaeMtpShieldedBiP(nm))) {
			return alSym(alCat("__xa_b_", nm))
		} else {
			return r
		}
	} else {
		return r
	}
}

// Main scope-aware quasiquote template rewriter qualifying free module symbols without capturing template binders.
func xaeMtpExpr(f any, sc any, mlex any, env any) any {
	if vecp(f) {
		return xaeMtpOpaque(f, mlex, env)
	} else if (pairp(f) == nil) {
		if (symbolp(f) && (!(f == nil))) {
			return xaeMtpSym(f, sc, env)
		} else {
			return f
		}
	} else if alTruthy(xaeMtpHoleP(f)) {
		return xaeMtpHole(f, mlex, env)
	} else if (xaeProperListP(f) == nil) {
		return xaeMtpOpaque(f, mlex, env)
	} else if (symbolp(alHead(f)) == nil) {
		return xaeMtpList(f, sc, mlex, env)
	} else {
		hn := stringDowncase(alStr(alHead(f)))
		if (alEqual(hn, "quote") ||
			alEqual(hn, "__xa_vec_lit") ||
			alEqual(hn, "quasiquote") ||
			alEqual(hn, "unquote") ||
			alEqual(hn, "unquote-splicing") ||
			alEqual(hn, "struct") ||
			alEqual(hn, "defstruct") ||
			alEqual(hn, "data") ||
			alEqual(hn, "type") ||
			alEqual(hn, "module") ||
			alEqual(hn, "import") ||
			alEqual(hn, "export")) {
			return xaeMtpOpaque(f, mlex, env)
		} else if (alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) {
			return xaeMtpLet(f, sc, mlex, env)
		} else if alEqual(hn, "lambda") {
			return xaeMtpLambda(f, sc, mlex, env)
		} else if (alEqual(hn, "bind") || alEqual(hn, "mv-let")) {
			return xaeMtpBindForm(f, sc, mlex, env)
		} else if (alEqual(hn, "def") ||
			alEqual(hn, "defun") ||
			alEqual(hn, "def-") ||
			alEqual(hn, "defun-local") ||
			alEqual(hn, "defmacro")) {
			return xaeMtpDef(f, sc, mlex, env)
		} else if alEqual(hn, "cond") {
			return alCons(alHead(f), xaeMtpCondCls(alTail(f), sc, mlex, env, nil))
		} else if alEqual(hn, "case") {
			if pairp(alTail(f)) {
				return alCons(alHead(f), alCons(xaeMtpSub(nth(1, f), sc, mlex, env), xaeMtpCaseCls(alTail(alTail(f)), sc, mlex, env, nil)))
			} else {
				return f
			}
		} else if alEqual(hn, "match") {
			if pairp(alTail(f)) {
				return alCons(alHead(f), alCons(xaeMtpSub(nth(1, f), sc, mlex, env), xaeMtpMatchCls(alTail(alTail(f)), nil, sc, mlex, env, nil)))
			} else {
				return f
			}
		} else if alEqual(hn, "recv-match") {
			return alCons(alHead(f), xaeMtpMatchCls(alTail(f), true, sc, mlex, env, nil))
		} else if (alEqual(hn, "if") ||
			alEqual(hn, "and") ||
			alEqual(hn, "or") ||
			alEqual(hn, "progn") ||
			alEqual(hn, "__xa_while") ||
			alEqual(hn, "catch-return") ||
			alEqual(hn, "return-val") ||
			alEqual(hn, "values") ||
			alEqual(hn, "with-arena") ||
			alEqual(hn, "future") ||
			alEqual(hn, "->>")) {
			return alCons(alHead(f), xaeMtpList(alTail(f), sc, mlex, env))
		} else {
			return alCons(xaeMtpCallHead(alHead(f), sc, env), xaeMtpList(alTail(f), sc, mlex, env))
		}
	}
}

// names a template defines itself (def/defun/defmacro heads at any depth): they belong to the use site
func xaeMtpDefNames(stk any, sc any) any {
	if (stk == nil) {
		return sc
	} else if (pairp(alHead(stk)) == nil) {
		return xaeMtpDefNames(alTail(stk), sc)
	} else {
		x := alHead(stk)
		hd := alHead(x)
		hn := func() any { if symbolp(hd) { return stringDowncase(alStr(hd)) }; return "" }()
		dnm := func() any {
			if ((alEqual(hn, "def") ||
					alEqual(hn, "defun") ||
					alEqual(hn, "def-") ||
					alEqual(hn, "defun-local") ||
					alEqual(hn, "defmacro")) &&
				pairp(alTail(x))) {
				return xaeDefHdrName(nth(1, x))
			} else {
				return nil
			}
		}()
		sc2 := func() any { if (!(dnm == nil)) { return alPut(sc, stringDowncase(alStr(dnm)), true) }; return sc }()
		return xaeMtpDefNames(alCons(alHead(x), alCons(alTail(x), alTail(stk))), sc2)
	}
}

// Entry point for hygienic module template rewriting, pre-seeding scope with use-site def names in the template.
func xaeModTplRoot(form any, mlex any, env any) any {
	return xaeMtpExpr(form, xaeMtpDefNames([]any{form}, map[any]any{}), mlex, env)
}

// Rewrites expressions inside unquote holes within a quasiquoted vector literal.
func xaeModRwQqVec(v any, i any, n any, depth any, lex any, env any, acc any) any {
	if (i >= n) {
		return alApply(vec, reverse(acc))
	} else {
		return xaeModRwQqVec(
			v,
			alWrap((i + 1)),
			n,
			depth,
			lex,
			env,
			alCons(xaeModRwQq(alAt(v, i), depth, lex, env), acc),
		)
	}
}

// Non-template quasiquote rewriter that leaves template data untouched and rewrites only depth-0 unquote holes.
func xaeModRwQq(form any, depth any, lex any, env any) any {
	if vecp(form) {
		return xaeModRwQqVec(form, 0, alLen(form), depth, lex, env, nil)
	} else if (!pairp(form)) {
		return form
	} else {
		hd := alHead(form)
		tl := alTail(form)
		if (symbolp(hd) &&
			(alEqual(stringDowncase(alStr(hd)), "unquote") ||
				alEqual(stringDowncase(alStr(hd)), "unquote-splicing")) &&
			pairp(tl) &&
			(alTail(tl) == nil)) {
			if (depth == 0) {
				return []any{hd, xaeModRwExpr(alHead(tl), lex, env)}
			} else {
				return []any{hd, xaeModRwQq(alHead(tl), alWrap((depth - 1)), lex, env)}
			}
		} else if (symbolp(hd) &&
			alEqual(stringDowncase(alStr(hd)), "quasiquote") &&
			pairp(tl) &&
			(alTail(tl) == nil)) {
			return []any{hd, xaeModRwQq(alHead(tl), alWrap((depth + 1)), lex, env)}
		} else {
			return alCons(xaeModRwQq(hd, depth, lex, env), xaeModRwQq(tl, depth, lex, env))
		}
	}
}

// macro-time code (a defmacro body, a macro-time helper copy) calls a flowing module helper through its
// macro-time copy `<mod>/__xa_mh_<name>`; the helper's own run-time definition is never altered
func xaeModRwCsym(s any, lex any, env any, callp any) any {
	r := xaeModRwSym(s, lex, nil, env)
	if (alTruthy(callp) &&
		(alLen(env) > 10) &&
		(!(alAt(env, 7) == nil)) &&
		(!(alAt(env, 0) == nil)) &&
		symbolp(s) &&
		(!(s == nil))) {
		nm := stringDowncase(alStr(s))
		if ((!(alHas(lex, nm))) &&
			alHas(alAt(env, 10), nm) &&
			alEqual(stringDowncase(alStr(r)), alCat(alAt(env, 0), "/", nm))) {
			return alSym(alCat(alAt(env, 0), "/__xa_mh_", nm))
		} else {
			return r
		}
	} else {
		return r
	}
}

// A let-shaped datum is rewritten as a binding form only if every entry is (lhs rhs).
func xaeModBndsPairListP(xs any) any {
	if (xs == nil) {
		return true
	} else if (!pairp(xs)) {
		return nil
	} else {
		b := alHead(xs)
		return alAnd(
			pairp(b),
			func() any {
				return alAnd(
					pairp(alTail(b)),
					func() any {
						return alAnd((alTail(alTail(b)) == nil), func() any { return xaeModBndsPairListP(alTail(xs)) })
					},
				)
			},
		)
	}
}

// Clause walkers require a proper list of nonempty proper clauses, not raw macro data.
func xaeModAllProperPairsP(xs any) any {
	if (xs == nil) {
		return true
	} else if (!pairp(xs)) {
		return nil
	} else if (pairp(alHead(xs)) && alTruthy(xaeProperListP(alHead(xs)))) {
		return xaeModAllProperPairsP(alTail(xs))
	} else {
		return nil
	}
}

// Rewrites module expressions without applying special-form walkers to opaque macro arguments.
func xaeModRwExpr(expr any, lex any, env any) any {
	if (!pairp(expr)) {
		if symbolp(expr) {
			return xaeModRwCsym(expr, lex, env, true)
		} else {
			return expr
		}
	} else if (!alTruthy(xaeProperListP(alTail(expr)))) {
		return expr
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		if (!symbolp(hd)) {
			return xaeModRwExprs(expr, lex, env)
		} else {
			hn := stringDowncase(alStr(hd))
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
				if (alEqual(hn, "quote") &&
					(alLen(env) > 7) &&
					(!(alAt(env, 7) == nil)) &&
					pairp(args) &&
					alTruthy(xaeMflMemq(expr, alAt(env, 8)))) {
					return []any{hd, xaeMtpSym(alHead(args), map[any]any{}, env)}
				} else {
					return expr
				}
			} else if alEqual(hn, "quasiquote") {
				if (!(pairp(args) && (alTail(args) == nil))) {
					return xaeRaise("Malformed quasiquote: expects 1 argument")
				} else {
					return []any{
						hd,
						func() any { if ((alLen(env) > 7) && (!(alAt(env, 7) == nil)) && alTruthy(xaeMflMemq(expr, alAt(env, 8)))) { return xaeModTplRoot(alHead(args), lex, env) }; return xaeModRwQq(alHead(args), 0, lex, env) }(),
					}
				}
			} else if alEqual(hn, "module") {
				return xaeRaise("Module error: module must be at top level")
			} else if alEqual(hn, "import") {
				return xaeRaise("Module error: import must be at top level")
			} else if ((alEqual(hn, "let") || alEqual(hn, "par-let") || alEqual(hn, "let*")) &&
				pairp(args) &&
				alTruthy(xaeModBndsPairListP(alHead(args)))) {
				br := xaeModRwLetBnds(alHead(args), lex, lex, alEqual(hn, "let*"), env, nil)
				rbnds := alHead(br)
				blex := alTail(br)
				return alCons(hd, alCons(rbnds, xaeModRwExprs(alTail(args), blex, env)))
			} else if ((alEqual(hn, "mv-let") || alEqual(hn, "bind")) &&
				pairp(args) &&
				pairp(alTail(args)) &&
				alTruthy(xaeProperListP(alHead(args)))) {
				pr := xaeModRwParams(alHead(args), lex, env)
				nbnds := alHead(pr)
				nlex := alTail(pr)
				return alCons(hd, alCons(nbnds, alCons(xaeModRwExpr(alHead(alTail(args)), lex, env), xaeModRwExprs(alTail(alTail(args)), nlex, env))))
			} else if (alEqual(hn, "lambda") && pairp(args) && alTruthy(xaeProperListP(alHead(args)))) {
				pr := xaeModRwParams(alHead(args), lex, env)
				nparams := alHead(pr)
				nlex := alTail(pr)
				after := alTail(args)
				hasret := (pairp(after) &&
					symbolp(alHead(after)) &&
					alEqual(stringDowncase(alStr(alHead(after))), "->") &&
					pairp(alTail(after)))
				if alTruthy(hasret) {
					nret := xaeModRwType(alHead(alTail(after)), xaeModEnvTpset(env), env)
					return alCons(hd, alCons(nparams, alCons(alHead(after), alCons(nret, xaeModRwExprs(alTail(alTail(after)), nlex, env)))))
				} else {
					return alCons(hd, alCons(nparams, xaeModRwExprs(after, nlex, env)))
				}
			} else if (alEqual(hn, "case") && pairp(args) && alTruthy(xaeModAllProperPairsP(alTail(args)))) {
				return alCons(hd, alCons(xaeModRwExpr(alHead(args), lex, env), xaeModRwCaseCls(alTail(args), lex, env, nil)))
			} else if (alEqual(hn, "cond") && alTruthy(xaeModAllProperPairsP(args))) {
				return alCons(hd, xaeModRwCondCls(args, lex, env, nil))
			} else if (alEqual(hn, "match") && pairp(args) && alTruthy(xaeModAllProperPairsP(alTail(args)))) {
				return alCons(hd, alCons(xaeModRwExpr(alHead(args), lex, env), xaeModRwMatchCls(alTail(args), nil, lex, env, nil)))
			} else if (alEqual(hn, "recv-match") && alTruthy(xaeModAllProperPairsP(args))) {
				return alCons(hd, xaeModRwMatchCls(args, true, lex, env, nil))
			} else if (alEqual(hn, "if") ||
				alEqual(hn, "and") ||
				alEqual(hn, "or") ||
				alEqual(hn, "progn") ||
				alEqual(hn, "catch-return") ||
				alEqual(hn, "return-val") ||
				alEqual(hn, "values") ||
				alEqual(hn, "with-arena") ||
				alEqual(hn, "future") ||
				alEqual(hn, "->>") ||
				alEqual(hn, "let") ||
				alEqual(hn, "let*") ||
				alEqual(hn, "par-let") ||
				alEqual(hn, "mv-let") ||
				alEqual(hn, "bind") ||
				alEqual(hn, "lambda") ||
				alEqual(hn, "case") ||
				alEqual(hn, "cond") ||
				alEqual(hn, "match") ||
				alEqual(hn, "recv-match")) {
				return alCons(hd, xaeModRwExprs(args, lex, env))
			} else if (alEqual(hn, "setq") || alEqual(hn, "defvar") || alEqual(hn, "while")) {
				return xaeRaise(alCat("Pure error: Alien is strictly pure; ", hn, " is not supported"))
			} else {
				nhd := xaeModRwCsym(hd, lex, env, xaeMflMemq(expr, alAt(env, 8)))
				return alCons(nhd, xaeModRwExprs(args, lex, env))
			}
		}
	}
}

// Tail-recursively applies xae-mod-rw-expr across a list of expressions.
func xaeModRwExprsLoop(xs any, lex any, env any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaeModRwExprsLoop(alTail(xs), lex, env, alCons(xaeModRwExpr(alHead(xs), lex, env), acc))
	}
}

// Rewrites a list of module expressions under the current lexical shadowing map.
func xaeModRwExprs(xs any, lex any, env any) any {
	if (xs == nil) {
		return nil
	} else {
		return xaeModRwExprsLoop(xs, lex, env, nil)
	}
}

// Merges local module type arities with exported types brought in via unqualified imports.
func xaeModAllTypesMap(env []any) XaeStrIntMap {
	typmap := alAt(env, 2)
	unqual := alAt(env, 4)
	modmap := alAt(env, 6)
	return xaeModCollectTypsUnqual(mapKeys(unqual), unqual, modmap, typmap)
}

// Populates a type-arity map with every unqualified-imported symbol that names an exported struct or data type.
func xaeModCollectTypsUnqual(ks XaeStrList, unqual map[string]XaeStrPair, modmap map[string][]any, acc XaeStrIntMap) XaeStrIntMap {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		tmod := alHead(alGet(unqual, k))
		if alTruthy(xaeModIsExportedTypeP(tmod, k, modmap)) {
			mrec := alGet(modmap, tmod)
			ar0 := func() any { if (mrec == nil) { return 0 }; return alGet(alAt(mrec, 2), k) }()
			ar := func() any { if numberp(ar0) { return ar0 }; return 0 }()
			return xaeModCollectTypsUnqual(alTail(ks), unqual, modmap, alPut(acc, k, ar))
		} else {
			return xaeModCollectTypsUnqual(alTail(ks), unqual, modmap, acc)
		}
	}
}

// Resolves the generic parameter arity of a local or alias/module-qualified type name.
func xaeModLookupTypeArity(hs any, typs any, aliases any, modmap any) any {
	sl := xaeModLastSlash(hs, 0, -1)
	if ((sl > 0) && (alWrap((sl + 1)) < alLen(hs))) {
		pfx := alSub(hs, 0, sl)
		mem := alSub(hs, alWrap((sl + 1)), alLen(hs))
		ah := func() any { if (aliases == nil) { return nil }; return alGet(aliases, pfx) }()
		tm := func() any { if (ah == nil) { return pfx }; return alAt(ah, 0) }()
		mrec := func() any { if (modmap == nil) { return nil }; return alGet(modmap, tm) }()
		if (mrec == nil) {
			return nil
		} else {
			return alGet(alAt(mrec, 2), mem)
		}
	} else {
		return alGet(typs, hs)
	}
}

// Checks that every argument in a module-level compound type expression is a valid type expression.
func xaeModTypeExprListP(xs any, typs any, aliases any, modmap any, tpset any) any {
	if (xs == nil) {
		return true
	} else if (pairp(xs) && alTruthy(xaeModTypeExprP(alHead(xs), typs, aliases, modmap, tpset))) {
		return xaeModTypeExprListP(alTail(xs), typs, aliases, modmap, tpset)
	} else {
		return nil
	}
}

// Module-pass predicate distinguishing valid type expressions from return-type refinement pairs (T pred).
func xaeModTypeExprP(expr any, typs any, aliases any, modmap any, tpset any) any {
	if symbolp(expr) {
		ls := xaeUnbangTypeStr(expr)
		return alOr(
			xaeAtomicTypeSymP(expr),
			func() any {
				return alOr(
					alAnd(xaeSymBangP(expr), func() any { return xaeTypeFbipBaseP(ls) }),
					func() any {
						return alOr(
							alHas(tpset, stringDowncase(alStr(expr))),
							func() any {
								return func() any {
									ar := xaeModLookupTypeArity(ls, typs, aliases, modmap)
									return ((!(ar == nil)) && (ar == 0))
								}()
							},
						)
					},
				)
			},
		)
	} else if (pairp(expr) &&
		(xaeProperListLenLoop(expr, 0) >= 0) &&
		symbolp(alHead(expr)) &&
		(!(alHead(expr) == nil)) &&
		(!(alEq(alHead(expr), true)))) {
		hd := alHead(expr)
		args := alTail(expr)
		rawS := stringDowncase(alStr(hd))
		isBang := xaeSymBangP(hd)
		s := xaeUnbangTypeStr(hd)
		n := xaeProperListLenLoop(args, 0)
		if (alTruthy(isBang) && alEqual(s, "vec")) {
			return alAnd(
				(n == 1),
				func() any {
					return xaeModTypeExprP(alHead(args), typs, aliases, modmap, tpset)
				},
			)
		} else if (alTruthy(isBang) && alEqual(s, "map")) {
			return alAnd((n == 2), func() any { return xaeModTypeExprListP(args, typs, aliases, modmap, tpset) })
		} else if alTruthy(isBang) {
			return nil
		} else if (alEqual(s, "list") ||
			alEqual(s, "vec") ||
			alEqual(s, "pvec") ||
			alEqual(s, "?") ||
			alEqual(s, "future")) {
			return alAnd(
				(n == 1),
				func() any {
					return xaeModTypeExprP(alHead(args), typs, aliases, modmap, tpset)
				},
			)
		} else if (alEqual(s, "map") || alEqual(s, "pair")) {
			return alAnd((n == 2), func() any { return xaeModTypeExprListP(args, typs, aliases, modmap, tpset) })
		} else if (alEqual(s, "values") || alEqual(s, "tuple")) {
			return alAnd((n >= 1), func() any { return xaeModTypeExprListP(args, typs, aliases, modmap, tpset) })
		} else if alEqual(s, "struct") {
			return alAnd(
				(n == 1),
				func() any {
					return xaeModTypeExprP(alHead(args), typs, aliases, modmap, tpset)
				},
			)
		} else if (alEqual(s, "fn") || alEqual(s, "function")) {
			return alAnd(
				alOr(
					(n == 2),
					func() any {
						return alAnd((n == 3), func() any { return xaeFnEffShapeP(nth(2, args)) })
					},
				),
				func() any {
					return alAnd(
						(xaeProperListLenLoop(alHead(args), 0) >= 0),
						func() any {
							return alAnd(
								xaeModTypeExprListP(alHead(args), typs, aliases, modmap, tpset),
								func() any {
									return xaeModTypeExprP(alHead(alTail(args)), typs, aliases, modmap, tpset)
								},
							)
						},
					)
				},
			)
		} else {
			ar := xaeModLookupTypeArity(rawS, typs, aliases, modmap)
			return alAnd(
				(!(ar == nil)),
				func() any {
					return alAnd(
						(ar > 0),
						func() any {
							return alAnd((n == ar), func() any { return xaeModTypeExprListP(args, typs, aliases, modmap, tpset) })
						},
					)
				},
			)
		}
	} else {
		return nil
	}
}

// Rewrites a function's -> return type and optional refinement predicate (binding result in scope).
func xaeModRwRetSig(rawret any, lex any, env any) any {
	typs := xaeModAllTypesMap(env)
	aliases := alAt(env, 5)
	modmap := alAt(env, 6)
	tpset := xaeModEnvTpset(env)
	if (pairp(rawret) && (xaeProperListLenLoop(rawret, 0) == 2)) {
		t0 := alHead(rawret)
		p0 := alHead(alTail(rawret))
		resTp := alHas(tpset, "result")
		resTy := func() any {
			ar := xaeModLookupTypeArity("result", typs, aliases, modmap)
			return ((!(ar == nil)) && (ar == 0))
		}()
		t0NonAtomic := alAnd(
			symbolp(t0),
			func() any {
				return alAnd(
					(!(t0 == nil)),
					func() any {
						return func() any {
							ts := stringDowncase(alStr(t0))
							return (alEqual(ts, "values") ||
								alEqual(ts, "fn") ||
								alEqual(ts, "function") ||
								alEqual(ts, "struct") ||
								alEqual(ts, "?") ||
								alEqual(ts, "tuple"))
						}()
					},
				)
			},
		)
		hasRes := alAnd((!alTruthy(resTp)), func() any { return xaeRetMentionsResultP(p0) })
		if ((!alTruthy(resTp)) &&
			(!alTruthy(resTy)) &&
			(!alTruthy(t0NonAtomic)) &&
			alEq(p0, alSym("result"))) {
			return []any{xaeModRwType(t0, tpset, env), xaeModRwExpr(p0, alPut(lex, "result", true), env)}
		} else if (!pairp(p0)) {
			return xaeModRwType(rawret, tpset, env)
		} else if (symbolp(t0) && (!(t0 == nil))) {
			ts := stringDowncase(alStr(t0))
			if (alEqual(ts, "values") ||
				alEqual(ts, "fn") ||
				alEqual(ts, "function") ||
				alEqual(ts, "struct") ||
				alEqual(ts, "?") ||
				alEqual(ts, "tuple")) {
				return xaeModRwType(rawret, tpset, env)
			} else if (alEqual(ts, "list") ||
				alEqual(ts, "vec") ||
				alEqual(ts, "pvec") ||
				alEqual(ts, "!vec") ||
				alEqual(ts, "map") ||
				alEqual(ts, "!map") ||
				alEqual(ts, "pair") ||
				alEqual(ts, "future")) {
				if (alTruthy(hasRes) || alTruthy(xaeRetPredHeadP(p0))) {
					return []any{xaeModRwType(t0, tpset, env), xaeModRwExpr(p0, alPut(lex, "result", true), env)}
				} else {
					return xaeModRwType(rawret, tpset, env)
				}
			} else {
				ar := xaeModLookupTypeArity(ts, typs, aliases, modmap)
				if ((!(ar == nil)) && (ar > 0)) {
					if ((ar == 1) &&
						(!alTruthy(hasRes)) &&
						alTruthy(xaeModTypeExprP(p0, typs, aliases, modmap, tpset))) {
						return xaeModRwType(rawret, tpset, env)
					} else if alTruthy(hasRes) {
						return []any{xaeModRwType(t0, tpset, env), xaeModRwExpr(p0, alPut(lex, "result", true), env)}
					} else {
						return xaeModRwType(rawret, tpset, env)
					}
				} else if alTruthy(xaeModTypeExprP(rawret, typs, aliases, modmap, tpset)) {
					return xaeModRwType(rawret, tpset, env)
				} else {
					return []any{xaeModRwType(t0, tpset, env), xaeModRwExpr(p0, alPut(lex, "result", true), env)}
				}
			}
		} else {
			return []any{xaeModRwType(t0, tpset, env), xaeModRwExpr(p0, alPut(lex, "result", true), env)}
		}
	} else {
		return xaeModRwType(rawret, tpset, env)
	}
}

// Rewrites leading requires/decreases/ensures contract clauses (binding result in ensures) followed by body forms.
func xaeModRwContractsBody(xs any, lex any, env any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		f := alHead(xs)
		if (pairp(f) && symbolp(alHead(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if alEqual(hn, "ensures") {
				return xaeModRwContractsBody(
					alTail(xs),
					lex,
					env,
					alCons(alCons(alHead(f), xaeModRwExprs(alTail(f), alPut(lex, "result", true), env)), acc),
				)
			} else if (alEqual(hn, "requires") || alEqual(hn, "decreases")) {
				return xaeModRwContractsBody(
					alTail(xs),
					lex,
					env,
					alCons(alCons(alHead(f), xaeModRwExprs(alTail(f), lex, env)), acc),
				)
			} else {
				return append(reverse(acc), xaeModRwExprs(xs, lex, env))
			}
		} else {
			return append(reverse(acc), xaeModRwExprs(xs, lex, env))
		}
	}
}

// the same environment in macro-time mode: templates are qualified and flowing helpers are called through their copies
func xaeModEnvMt(env any) any {
	return []any{
		alAt(env, 0),
		alAt(env, 1),
		alAt(env, 2),
		alAt(env, 3),
		alAt(env, 4),
		alAt(env, 5),
		alAt(env, 6),
		true,
		alAt(env, 8),
		alAt(env, 9),
		alAt(env, 10),
		xaeModEnvTpset(env),
	}
}

// names of the module's function definitions that some flowing position names (they get a macro-time copy)
func xaeMflCopyset(forms any, fv any, acc any) any {
	if (!pairp(forms)) {
		return acc
	} else {
		f := alHead(forms)
		return xaeMflCopyset(
			alTail(forms),
			fv,
			func() any {
				dnm := func() any {
					if (pairp(f) &&
						symbolp(alHead(f)) &&
						pairp(alTail(f)) &&
						pairp(alTail(alTail(f))) &&
						alTruthy(func() any {
							hn := stringDowncase(alStr(alHead(f)))
							return (alEqual(hn, "def") ||
								alEqual(hn, "defun") ||
								alEqual(hn, "def-") ||
								alEqual(hn, "defun-local"))
						}())) {
						return xaeDefHdrName(alHead(alTail(f)))
					} else {
						return nil
					}
				}()
				if ((!(dnm == nil)) && alHas(fv, stringDowncase(alStr(dnm)))) {
					return alPut(acc, stringDowncase(alStr(dnm)), true)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Rewrites a def/defun/def-/defun-local definition, qualifying its name, params, return sig, contracts, and body.
func xaeModRwDefForm(f any, env any) any {
	curmod := alAt(env, 0)
	hdr := alHead(alTail(f))
	hinfo := xaeParseFnHdr(hdr)
	fnm := alAt(hinfo, 0)
	tpset := alAt(hinfo, 2)
	nfnm := func() any { if (curmod == nil) { return fnm }; return alSym(alCat(curmod, "/", stringDowncase(alStr(fnm)))) }()
	nhdr := func() any { if pairp(hdr) { return alCons(nfnm, alTail(hdr)) }; return nfnm }()
	env1 := xaeModEnvWithTpset(env, tpset)
	pr := xaeModRwParams(nth(2, f), map[any]any{}, env1)
	nparams := alHead(pr)
	lex0 := alTail(pr)
	after := alTail(alTail(alTail(f)))
	hasret := (pairp(after) && symbolp(alHead(after)) && alEqual(stringDowncase(alStr(alHead(after))), "->"))
	nret := func() any { if alTruthy(hasret) { return xaeModRwRetSig(alHead(alTail(after)), lex0, env1) }; return nil }()
	after1 := func() any { if alTruthy(hasret) { return alTail(alTail(after)) }; return after }()
	hascap := alAnd(
		pairp(after1),
		func() any {
			return alAnd(
				pairp(alTail(after1)),
				func() any {
					return alOr(
						xaeSymBangP(alHead(after1)),
						func() any {
							return alAnd(pairp(alHead(after1)), func() any { return xaeSymBangP(alHead(alHead(after1))) })
						},
					)
				},
			)
		},
	)
	rawcap := func() any { if alTruthy(hascap) { return alHead(after1) }; return nil }()
	rem := func() any { if alTruthy(hascap) { return alTail(after1) }; return after1 }()
	nbody := xaeModRwContractsBody(rem, lex0, env1, nil)
	withcap := func() any { if alTruthy(hascap) { return alCons(rawcap, nbody) }; return nbody }()
	nrest := func() any { if alTruthy(hasret) { return alCons(alSym("->"), alCons(nret, withcap)) }; return withcap }()
	return alCons(alHead(f), alCons(nhdr, alCons(nparams, nrest)))
}

// Rewrites field type annotations inside a module struct or ADT variant declaration, keeping extra spec elements and an
// improper tail verbatim so the expanded declaration is still rejected exactly as it would be at top level.
func xaeModRwStructFields(fields any, tpset any, env any, acc any) any {
	if (fields == nil) {
		return reverse(acc)
	} else if (!pairp(fields)) {
		return xaeRevOnto(acc, fields)
	} else {
		sp := alHead(fields)
		if (pairp(sp) && pairp(alTail(sp))) {
			return xaeModRwStructFields(
				alTail(fields),
				tpset,
				env,
				alCons(alCons(alHead(sp), alCons(xaeModRwType(alHead(alTail(sp)), tpset, env), alTail(alTail(sp)))), acc),
			)
		} else {
			return xaeModRwStructFields(alTail(fields), tpset, env, alCons(sp, acc))
		}
	}
}

// Prepends the reversed accumulator onto tail (restoring source order before an improper tail).
func xaeRevOnto(acc any, tail any) any {
	if pairp(acc) {
		return xaeRevOnto(alTail(acc), alCons(alHead(acc), tail))
	} else {
		return tail
	}
}

// Rewrites ADT variant constructors and field types, qualifying variant names with the enclosing module and keeping
// malformed variants and an improper variant tail verbatim for the expanded `data` validator.
func xaeModRwDataVars(vars any, curmod any, tpset any, env any, acc any) any {
	if (vars == nil) {
		return reverse(acc)
	} else if (!pairp(vars)) {
		return xaeRevOnto(acc, vars)
	} else {
		v := alHead(vars)
		if symbolp(v) {
			vn := stringDowncase(alStr(v))
			nv := func() any { if (curmod == nil) { return v }; return alSym(alCat(curmod, "/", vn)) }()
			return xaeModRwDataVars(alTail(vars), curmod, tpset, env, alCons(nv, acc))
		} else if pairp(v) {
			vn := stringDowncase(alStr(alHead(v)))
			nv := func() any { if (curmod == nil) { return alHead(v) }; return alSym(alCat(curmod, "/", vn)) }()
			rfs := xaeModRwStructFields(alTail(v), tpset, env, nil)
			return xaeModRwDataVars(alTail(vars), curmod, tpset, env, alCons(alCons(nv, rfs), acc))
		} else {
			return xaeModRwDataVars(alTail(vars), curmod, tpset, env, alCons(v, acc))
		}
	}
}

// Qualifies a bare or generic struct/data header type name with the enclosing module prefix.
func xaeModRwTopHdr(hdr any, curmod any) any {
	if (curmod == nil) {
		return hdr
	} else if symbolp(hdr) {
		return alSym(alCat(curmod, "/", stringDowncase(alStr(hdr))))
	} else {
		return alCons(alSym(alCat(curmod, "/", stringDowncase(alStr(alHead(hdr))))), alTail(hdr))
	}
}

// the macro-time copy of a flowing helper definition: same source, qualified templates, copy-calling, fresh name
func xaeModRwDefCopy(f any, env any) any {
	curmod := alAt(env, 0)
	hdr := alHead(alTail(f))
	fnm := xaeDefHdrName(hdr)
	lowfn := func() any { if (fnm == nil) { return "" }; return stringDowncase(alStr(fnm)) }()
	if ((!(curmod == nil)) && (!(fnm == nil)) && (alLen(env) > 10) && alHas(alAt(env, 10), lowfn)) {
		mhsym := alSym(alCat("__xa_mh_", lowfn))
		mhhdr := func() any { if pairp(hdr) { return alCons(mhsym, alTail(hdr)) }; return mhsym }()
		cf := xaeModRwDefForm(alCons(alHead(f), alCons(mhhdr, alTail(alTail(f)))), xaeModEnvMt(env))
		return alCons(alSym("defun-local"), alTail(cf))
	} else {
		return nil
	}
}

// Flattens modules and imports into top-level qualified forms, emitting macro-time helper copies and __xa_mod_top wrappers.
func xaeModRwTopList(outerTypes any, forms any, env any, stk any, acc any) any {
	if (forms == nil) {
		if (stk == nil) {
			return reverse(acc)
		} else {
			top := alHead(stk)
			return xaeModRwTopList(outerTypes, alTail(top), alHead(top), alTail(stk), acc)
		}
	} else {
		f := alHead(forms)
		curmod := alAt(env, 0)
		if (pairp(f) && symbolp(alHead(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if alEqual(hn, "module") {
				mname := stringDowncase(alStr(alHead(alTail(f))))
				mrec := alGet(alAt(env, 6), mname)
				mfl := xaeMflModule(alTail(alTail(f)))
				menv := []any{
					mname,
					alAt(mrec, 1),
					alAt(mrec, 2),
					alAt(mrec, 3),
					map[any]any{},
					map[any]any{},
					alAt(env, 6),
					nil,
					alTail(mfl),
					alHead(mfl),
					func() any { if (alLen(alHead(mfl)) == 0) { return map[any]any{} }; return xaeMflCopyset(alTail(alTail(f)), alHead(mfl), map[any]any{}) }(),
				}
				return xaeModRwTopList(
					outerTypes,
					alTail(alTail(f)),
					menv,
					alCons(alCons(env, alTail(forms)), stk),
					acc,
				)
			} else if alEqual(hn, "import") {
				res := xaeModProcessImport(f, curmod, alAt(env, 1), alAt(env, 4), alAt(env, 5), alAt(env, 6))
				nenv := []any{
					curmod,
					alAt(env, 1),
					alAt(env, 2),
					alAt(env, 3),
					alHead(res),
					alTail(res),
					alAt(env, 6),
					nil,
					alAt(env, 8),
					alAt(env, 9),
					alAt(env, 10),
				}
				return xaeModRwTopList(outerTypes, alTail(forms), nenv, stk, acc)
			} else if alEqual(hn, "export") {
				if (curmod == nil) {
					return xaeModRwTopList(outerTypes, alTail(forms), env, stk, alCons(f, acc))
				} else {
					return xaeModRwTopList(outerTypes, alTail(forms), env, stk, acc)
				}
			} else if (alEqual(hn, "def") ||
				alEqual(hn, "def-") ||
				alEqual(hn, "defun") ||
				alEqual(hn, "defun-local")) {
				cp := xaeModRwDefCopy(f, env)
				return xaeModRwTopList(
					outerTypes,
					alTail(forms),
					env,
					stk,
					func() any { if (cp == nil) { return alCons(xaeModRwDefForm(f, env), acc) }; return alCons(cp, alCons(xaeModRwDefForm(f, env), acc)) }(),
				)
			} else if alEqual(hn, "defmacro") {
				if ((!alTruthy(xaeProperListP(f))) ||
					(xaeProperListLenLoop(f, 0) < 4) ||
					(!symbolp(alHead(alTail(f))))) {
					return xaeRaise("Malformed defmacro")
				} else {
					fnm := alHead(alTail(f))
					nfnm := func() any { if (curmod == nil) { return fnm }; return alSym(alCat(curmod, "/", stringDowncase(alStr(fnm)))) }()
					ps := nth(2, f)
					mlex := xaeMacBindPs(ps, map[any]any{})
					menv2 := func() any { if ((curmod == nil) && (alLen(alAt(env, 4)) == 0) && (alLen(alAt(env, 5)) == 0)) { return env }; return xaeModEnvMt(env) }()
					nbody := xaeModRwExprs(alTail(alTail(alTail(f))), mlex, menv2)
					return xaeModRwTopList(
						outerTypes,
						alTail(forms),
						env,
						stk,
						alCons(alCons(alSym("defmacro"), alCons(nfnm, alCons(ps, nbody))), acc),
					)
				}
			} else if (alEqual(hn, "struct") || alEqual(hn, "defstruct")) {
				hinfo := xaeParseTypeHdr(alHead(alTail(f)), "Struct error")
				_pchk := func() any { if alTruthy(xaeProperListP(f)) { return true }; return xaeRaise("Struct error: malformed struct form") }()
				tpset := xaeTparamSet(alAt(hinfo, 2), map[any]any{})
				typs := mapMerge(outerTypes, xaeModAllTypesMap(env))
				fields := xaeModRawStructFields(alTail(alTail(f)), tpset, typs)
				qname := func() any { if (curmod == nil) { return alAt(hinfo, 0) }; return alCat(curmod, "/", alAt(hinfo, 0)) }()
				_fchk := xaeValidateFields(fields, "Struct error", qname, map[any]any{})
				nhdr := xaeModRwTopHdr(alHead(alTail(f)), curmod)
				nfs := xaeModRwStructFields(fields, tpset, env, nil)
				return xaeModRwTopList(
					outerTypes,
					alTail(forms),
					env,
					stk,
					alCons(alCons(alHead(f), alCons(nhdr, nfs)), acc),
				)
			} else if alEqual(hn, "data") {
				hinfo := xaeParseTypeHdr(alHead(alTail(f)), "Data error")
				tpset := xaeTparamSet(alAt(hinfo, 2), map[any]any{})
				nhdr := xaeModRwTopHdr(alHead(alTail(f)), curmod)
				nvs := xaeModRwDataVars(alTail(alTail(f)), curmod, tpset, env, nil)
				return xaeModRwTopList(
					outerTypes,
					alTail(forms),
					env,
					stk,
					alCons(alCons(alSym("data"), alCons(nhdr, nvs)), acc),
				)
			} else if alEqual(hn, "type") {
				if (!(xaeProperListLenLoop(f, 0) == 3)) {
					return xaeRaise("Type error: malformed type alias (expected (type Name Target) or (type (Name T ...) Target))")
				} else {
					hinfo := xaeParseTypeAliasHdr(alHead(alTail(f)))
					tpset := xaeTparamSet(alAt(hinfo, 2), map[any]any{})
					nhdr := xaeModRwTopHdr(alHead(alTail(f)), curmod)
					nrhs := xaeModRwType(nth(2, f), tpset, env)
					return xaeModRwTopList(
						outerTypes,
						alTail(forms),
						env,
						stk,
						alCons([]any{alSym("type"), nhdr, nrhs}, acc),
					)
				}
			} else if alEqual(hn, "defvar") {
				return xaeRaise("Pure error: Alien is strictly pure; defvar is not supported")
			} else {
				rw := xaeModRwExpr(f, map[any]any{}, env)
				outf := func() any { if (curmod == nil) { return rw }; return []any{alSym("__xa_mod_top"), curmod, rw} }()
				return xaeModRwTopList(outerTypes, alTail(forms), env, stk, alCons(outf, acc))
			}
		} else {
			rw := xaeModRwExpr(f, map[any]any{}, env)
			outf := func() any { if (curmod == nil) { return rw }; return []any{alSym("__xa_mod_top"), curmod, rw} }()
			return xaeModRwTopList(outerTypes, alTail(forms), env, stk, alCons(outf, acc))
		}
	}
}

// Records all non-exported module definitions as qualified private keys mapped to their owning module.
func xaeModAddPrivsFor(mname string, ks XaeStrList, expmap XaeStrSet, acc XaeStrMap) XaeStrMap {
	if (ks == nil) {
		return acc
	} else {
		d := alHead(ks)
		if alHas(expmap, d) {
			return xaeModAddPrivsFor(mname, alTail(ks), expmap, acc)
		} else {
			return xaeModAddPrivsFor(mname, alTail(ks), expmap, alPut(acc, alCat(mname, "/", d), mname))
		}
	}
}

// Builds the global map of private qualified module symbols used to enforce encapsulation after macro expansion.
func xaeModBuildPrivmapLoop(mns XaeStrList, modmap map[string][]any, acc XaeStrMap) XaeStrMap {
	if (mns == nil) {
		return acc
	} else {
		mn := alHead(mns)
		mrec := alGet(modmap, mn)
		expmap := alAt(mrec, 0)
		defmap := alAt(mrec, 1)
		return xaeModBuildPrivmapLoop(alTail(mns), modmap, xaeModAddPrivsFor(mn, mapKeys(defmap), expmap, acc))
	}
}

// Extracts the owning module prefix from a qualified function name, or nil for top-level definitions.
func xaeModPrivOfFn(fnm string) any {
	low := stringDowncase(fnm)
	sl := xaeModLastSlash(low, 0, -1)
	if (sl < 0) {
		return nil
	} else {
		return alSub(low, 0, sl)
	}
}

// Iteratively scans an AST tree and raises a Module error if any private symbol is referenced outside its owning module.
func xaeModChkPrivStk(stk []any, privmap XaeStrMap, ownmod any) bool {
	if ((alLen(privmap) == 0) || (stk == nil)) {
		return true
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if symbolp(x) {
			low := stringDowncase(alStr(x))
			pmod := alGet(privmap, low)
			if ((!(pmod == nil)) && ((ownmod == nil) || (!(alEqual(pmod, ownmod))))) {
				sl := xaeModLastSlash(low, 0, -1)
				mem := func() any { if (sl < 0) { return low }; return alSub(low, alWrap((sl + 1)), alLen(low)) }()
				return xaeRaise(alCat("Module error: symbol ", mem, " is not exported by module ", pmod))
			} else {
				return xaeModChkPrivStk(rem, privmap, ownmod)
			}
		} else if pairp(x) {
			return xaeModChkPrivStk(alCons(alHead(x), alCons(alTail(x), rem)), privmap, ownmod)
		} else if vecp(x) {
			return xaeModChkPrivStk(xaePushVecWork(x, alWrap((alLen(x) - 1)), rem), privmap, ownmod)
		} else {
			return xaeModChkPrivStk(rem, privmap, ownmod)
		}
	}
}

// Enforces module privacy across all top-level forms and unwraps internal __xa_mod_top ownership markers.
func xaeModEnforcePrivsLoop(forms []any, privmap XaeStrMap, acc []any) []any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if (alEqual(hn, "__xa_mod_top") &&
				pairp(alTail(f)) &&
				pairp(alTail(alTail(f))) &&
				(alTail(alTail(alTail(f))) == nil)) {
				own := alHead(alTail(f))
				inn := nth(2, f)
				_ok := xaeModChkPrivStk([]any{inn}, privmap, own)
				return xaeModEnforcePrivsLoop(alTail(forms), privmap, alCons(inn, acc))
			} else if ((alEqual(hn, "def") ||
					alEqual(hn, "defun") ||
					alEqual(hn, "def-") ||
					alEqual(hn, "defun-local")) &&
				pairp(alTail(f)) &&
				(!(xaeDefHdrName(alHead(alTail(f))) == nil))) {
				own := xaeModPrivOfFn(alStr(xaeDefHdrName(alHead(alTail(f)))))
				_ok := xaeModChkPrivStk(alTail(alTail(f)), privmap, own)
				return xaeModEnforcePrivsLoop(alTail(forms), privmap, alCons(f, acc))
			} else if (alEqual(hn, "type") && pairp(alTail(f)) && (!(xaeDefHdrName(alHead(alTail(f))) == nil))) {
				own := xaeModPrivOfFn(alStr(xaeDefHdrName(alHead(alTail(f)))))
				_ok := xaeModChkPrivStk(alTail(alTail(f)), privmap, own)
				return xaeModEnforcePrivsLoop(alTail(forms), privmap, alCons(f, acc))
			} else if (alEqual(hn, "struct") || alEqual(hn, "defstruct") || alEqual(hn, "data")) {
				return xaeModEnforcePrivsLoop(alTail(forms), privmap, alCons(f, acc))
			} else {
				_ok := xaeModChkPrivStk([]any{f}, privmap, nil)
				return xaeModEnforcePrivsLoop(alTail(forms), privmap, alCons(f, acc))
			}
		} else {
			_ok := xaeModChkPrivStk([]any{f}, privmap, nil)
			return xaeModEnforcePrivsLoop(alTail(forms), privmap, alCons(f, acc))
		}
	}
}

// Collects lowercase symbol names from a top-level import's :only list without raising on malformed input.
func xaeModImpOnlySet(syms any, acc any) any {
	if (syms == nil) {
		return alCons(true, acc)
	} else if (pairp(syms) && symbolp(alHead(syms)) && (!(alHead(syms) == nil))) {
		return xaeModImpOnlySet(alTail(syms), alPut(acc, stringDowncase(alStr(alHead(syms))), true))
	} else {
		return nil
	}
}

// Parses top-level import options to detect unqualified imports (:as absent) and any :only filter without raising.
func xaeModImpUnqualOpts(opts any, hasonly any, onlyset any) any {
	if (opts == nil) {
		return []any{true, hasonly, onlyset}
	} else if (!symbolp(alHead(opts))) {
		return nil
	} else {
		ks := stringDowncase(alStr(alHead(opts)))
		if alEqual(ks, ":as") {
			return nil
		} else if alEqual(ks, ":only") {
			if (alTruthy(hasonly) ||
				(!pairp(alTail(opts))) ||
				(!alTruthy(xaeProperListP(alHead(alTail(opts)))))) {
				return nil
			} else {
				os := xaeModImpOnlySet(alHead(alTail(opts)), map[any]any{})
				if (os == nil) {
					return nil
				} else {
					return xaeModImpUnqualOpts(alTail(alTail(opts)), true, alTail(os))
				}
			}
		} else {
			return nil
		}
	}
}

// Adds unqualified-imported exported type arities from one module into the top-level type map for struct parsing.
func xaeModImpAddTypes(ks any, expmap any, typmap any, hasonly any, onlyset any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		if (alHas(expmap, k) && ((hasonly == nil) || alHas(onlyset, k))) {
			ar0 := alGet(typmap, k)
			ar := func() any { if numberp(ar0) { return ar0 }; return 0 }()
			return xaeModImpAddTypes(alTail(ks), expmap, typmap, hasonly, onlyset, alPut(acc, k, ar))
		} else {
			return xaeModImpAddTypes(alTail(ks), expmap, typmap, hasonly, onlyset, acc)
		}
	}
}

// Extends top-level type arities with exported types brought into scope by an unqualified top-level (import ...).
func xaeModImpTypesStep(impform any, modmap any, typs any) any {
	if ((!alTruthy(xaeProperListP(impform))) ||
		(!pairp(alTail(impform))) ||
		(!symbolp(alHead(alTail(impform))))) {
		return typs
	} else {
		mrec := alGet(modmap, stringDowncase(alStr(alHead(alTail(impform)))))
		if (mrec == nil) {
			return typs
		} else {
			opts := xaeModImpUnqualOpts(alTail(alTail(impform)), nil, map[any]any{})
			if (opts == nil) {
				return typs
			} else {
				typmap := alAt(mrec, 2)
				return xaeModImpAddTypes(mapKeys(typmap), alAt(mrec, 0), typmap, alAt(opts, 1), alAt(opts, 2), typs)
			}
		}
	}
}

// Adds the names a top-level struct/data/type declaration defines (type name, constructor, predicate, accessors,
// updaters) to the top-level definition set, tracking unqualified imported types in source order so single-field
// structs referencing imported types parse accurately before collision checks.
func xaeModTopDeclDefs(forms any, modmap any, toptypes any, defs any) any {
	if (forms == nil) {
		return defs
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f)) && pairp(alTail(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if alEqual(hn, "import") {
				return xaeModTopDeclDefs(alTail(forms), modmap, xaeModImpTypesStep(f, modmap, toptypes), defs)
			} else if (alEqual(hn, "struct") || alEqual(hn, "defstruct")) {
				hinfo := xaeParseTypeHdr(alHead(alTail(f)), "Struct error")
				sname := alAt(hinfo, 0)
				d0 := alPut(alPut(alPut(defs, sname, true), alCat("make-", sname), true), alCat(sname, "-p"), true)
				d1 := func() any {
					if alTruthy(xaeProperListP(f)) {
						fields := xaeModRawStructFields(alTail(alTail(f)), xaeTparamSet(alAt(hinfo, 2), map[any]any{}), toptypes)
						if alTruthy(xaeProperListP(fields)) {
							return xaeModAddStructDefs(sname, fields, d0)
						} else {
							return d0
						}
					} else {
						return d0
					}
				}()
				return xaeModTopDeclDefs(alTail(forms), modmap, toptypes, d1)
			} else if alEqual(hn, "data") {
				tname := alAt(xaeParseTypeHdr(alHead(alTail(f)), "Data error"), 0)
				return xaeModTopDeclDefs(
					alTail(forms),
					modmap,
					toptypes,
					alPut(alPut(defs, tname, true), alCat(tname, "-p"), true),
				)
			} else if alEqual(hn, "type") {
				aname := alAt(xaeParseTypeAliasHdr(alHead(alTail(f))), 0)
				return xaeModTopDeclDefs(alTail(forms), modmap, toptypes, alPut(defs, aname, true))
			} else {
				return xaeModTopDeclDefs(alTail(forms), modmap, toptypes, defs)
			}
		} else {
			return xaeModTopDeclDefs(alTail(forms), modmap, toptypes, defs)
		}
	}
}

// Runs module collection, rewriting, and privacy-map construction, returning (rewritten-forms . privmap).
func xaeExpandModulesWithPrivs(forms any) any {
	outerTypes := xaeModPrescanTypes(forms, map[any]any{})
	modExptyps := xaeModPrescanModExptyps(forms, map[any]any{})
	col := xaeModCollectLoop(
		outerTypes,
		modExptyps,
		forms,
		map[any]any{},
		map[any]any{},
		map[any]any{},
		map[any]any{},
	)
	modmap := alAt(col, 0)
	privmap := xaeModBuildPrivmapLoop(mapKeys(modmap), modmap, map[any]any{})
	topdefs := xaeModTopDeclDefs(forms, modmap, alAt(col, 2), alAt(col, 1))
	topmfl := func() any { if (alLen(modmap) == 0) { return alCons(map[any]any{}, nil) }; return xaeMflModule(forms) }()
	env0 := []any{
		nil,
		topdefs,
		alAt(col, 2),
		alAt(col, 3),
		map[any]any{},
		map[any]any{},
		modmap,
		nil,
		alTail(topmfl),
		alHead(topmfl),
		map[any]any{},
	}
	rewritten := xaeModRwTopList(outerTypes, forms, env0, nil, nil)
	return alCons(rewritten, privmap)
}

// Expands all module/import forms and immediately enforces module export privacy.
func xaeExpandModules(forms any) any {
	pr := xaeExpandModulesWithPrivs(forms)
	return xaeModEnforcePrivsLoop(alHead(pr), alTail(pr), nil)
}

// Pass 1 of type prescanning: indexes struct, data, and type alias arities/bodies while rejecting alias name collisions.
func xaePrescanCollectLoop(forms any, smap any, sdSeen any, alSeen any, alNames any) any {
	if (forms == nil) {
		return alCons(smap, reverse(alNames))
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f)) && pairp(alTail(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if (alEqual(hn, "progn") && alTruthy(xaeProperListP(f))) {
				return xaePrescanCollectLoop(append(alTail(f), alTail(forms)), smap, sdSeen, alSeen, alNames)
			} else if (alEqual(hn, "struct") || alEqual(hn, "defstruct") || alEqual(hn, "data")) {
				hdr := alHead(alTail(f))
				if (symbolp(hdr) && (!(hdr == nil))) {
					nm := stringDowncase(alStr(hdr))
					if alHas(alSeen, nm) {
						return xaeRaise(alCat("Type error: duplicate type definition ", nm))
					} else {
						return xaePrescanCollectLoop(
							alTail(forms),
							alPut(smap, alSym(alCat("__typ_decl:", nm)), 0),
							alPut(sdSeen, nm, true),
							alSeen,
							alNames,
						)
					}
				} else if (pairp(hdr) &&
					symbolp(alHead(hdr)) &&
					(!(alHead(hdr) == nil)) &&
					(xaeProperListLenLoop(alTail(hdr), 0) > 0)) {
					nm := stringDowncase(alStr(alHead(hdr)))
					ar := xaeProperListLenLoop(alTail(hdr), 0)
					tps := xaeCollectSymStrs(alTail(hdr), nil)
					if alHas(alSeen, nm) {
						return xaeRaise(alCat("Type error: duplicate type definition ", nm))
					} else {
						return xaePrescanCollectLoop(
							alTail(forms),
							xaeSmapAddAllTparams(alPut(smap, alSym(alCat("__typ_decl:", nm)), ar), tps),
							alPut(sdSeen, nm, true),
							alSeen,
							alNames,
						)
					}
				} else {
					return xaePrescanCollectLoop(alTail(forms), smap, sdSeen, alSeen, alNames)
				}
			} else if alEqual(hn, "type") {
				if (!(xaeProperListLenLoop(f, 0) == 3)) {
					return xaeRaise("Type error: malformed type alias (expected (type Name Target) or (type (Name T ...) Target))")
				} else {
					hinfo := xaeParseTypeAliasHdr(alHead(alTail(f)))
					nm := alAt(hinfo, 0)
					ar := alAt(hinfo, 1)
					tps := alAt(hinfo, 2)
					rhs := nth(2, f)
					if alHas(alSeen, nm) {
						return xaeRaise(alCat("Type error: duplicate type alias ", nm))
					} else if alHas(sdSeen, nm) {
						return xaeRaise(alCat("Type error: duplicate type definition ", nm))
					} else {
						sm1 := alPut(alPut(smap, alSym(alCat("__typ_decl:", nm)), ar), alSym(alCat("__typ_alias:", nm)), []any{tps, rhs})
						return xaePrescanCollectLoop(alTail(forms), sm1, sdSeen, alPut(alSeen, nm, true), alCons(nm, alNames))
					}
				}
			} else {
				return xaePrescanCollectLoop(alTail(forms), smap, sdSeen, alSeen, alNames)
			}
		} else {
			return xaePrescanCollectLoop(alTail(forms), smap, sdSeen, alSeen, alNames)
		}
	}
}

// Pass 2 of type prescanning: validates every collected type alias RHS for boundness, arities, and expanded validity.
func xaePrescanValidateAliases(alNames any, smap any) any {
	if (alNames == nil) {
		return true
	} else {
		arec := xaeLookupAlias(alHead(alNames), smap)
		if (!(arec == nil)) {
			xaeValidateAndExpandType(
				alAt(arec, 1),
				smap,
				xaeTparamSet(alAt(arec, 0), map[any]any{}),
				map[any]any{},
			)
		} else {
			_ = true
		}
		return xaePrescanValidateAliases(alTail(alNames), smap)
	}
}

// Lenient type prescan for intermediate macro-expansion waves where macro-emitted types may not yet be expanded.
func xaePrescanTypeDeclsSoft(forms any, smap any) any {
	res := alCatchReturn(func() any {
		return alCons(xaeOkSentinel, alHead(xaePrescanCollectLoop(forms, smap, map[any]any{}, map[any]any{}, nil)))
	})
	if (pairp(res) && alEq(alHead(res), xaeOkSentinel)) {
		return alTail(res)
	} else {
		return smap
	}
}

// Pre-populates struct, data, and type alias declarations into smap and verifies alias acyclicity and well-formedness.
func xaePrescanTypeDeclsLoop(forms any, smap any) any {
	res := xaePrescanCollectLoop(forms, smap, map[any]any{}, map[any]any{}, nil)
	sm1 := alHead(res)
	alNames := alTail(res)
	if (!(alNames == nil)) {
		xaeAliasCheckAll(alNames, map[any]any{}, sm1)
		xaePrescanValidateAliases(alNames, sm1)
	} else {
		_ = true
	}
	return sm1
}

// Up-front program validation (parity with the compiler's xa-check-no-internal-ops): the whole program is walked
// before anything runs, so malformed special-form shapes (let/case/cond/lambda/... anywhere in a body, reachable or not),
// duplicate else clauses and forbidden internal compiler names are rejected exactly like the compilers do.
// Returns proper list length or -1 for improper tails during up-front AST validation.
func xaePvPlen(xs any, n any) any {
	if pairp(xs) {
		return xaePvPlen(alTail(xs), (n + 1))
	} else if (xs == nil) {
		return n
	} else {
		return -1
	}
}

// String-equality membership check over small fixed keyword and internal-op lists.
func xaePvMember(s string, names XaeStrList) bool {
	return xaeListAnyP(
		func(nm any) any {
			return alEqual(s, nm)
		},
		names,
	)
}

// Recognizes compiler-internal __xa_* operator names forbidden in user code.
func xaePvInternalOpP(hn any) any {
	return xaePvMember(
		hn,
		[]any{
			"__xa_raw_f64_struct",
			"__xa_raw_f64_ref",
			"__xa_raw_i64_struct",
			"__xa_raw_i64_ref",
			"__xa_recv_stash_take",
			"__xa_recv_stash_put",
			"__xa_recv_deadline",
			"__xa_recv_mbox_raw",
			"__xa_uniq",
			"__xa_while",
			"__xa_setq",
			"__xa_str_range_to_sym",
			"__xa_map_get_str_range",
			"__xa_mod_priv_meta",
			"__xa_mod_top",
			"__xa_contract_fail",
			"__xa_contract_nonnegative",
			"__xa_str_range_eq",
			"__xa_str_range_to_str",
			"__xa_slice_chk",
			"__xa_struct_meta",
			"__xa_data_meta",
			"__xa_par_run",
			"__xa_future",
			"__xa_par_vec",
			"__xa_par_ref",
		},
	)
}

// Checks whether a symbol name carries the reserved __xa_ compiler prefix.
func xaePvXaPfxP(s any) any {
	return ((alLen(s) >= 5) && alEqual(alSub(stringDowncase(s), 0, 5), "__xa_"))
}

// Checks whether a symbol name carries the __xa_licm_ loop-invariant code motion prefix allowed in let/setq.
func xaePvLicmPfxP(s any) any {
	return ((alLen(s) >= 10) && alEqual(alSub(stringDowncase(s), 0, 10), "__xa_licm_"))
}

// Rejects forbidden internal names (__xa_*, __xam_*, quote, __xa_vec_lit) in binder positions.
func xaePvBadBindP(s any, allowLicm any) any {
	low := stringDowncase(s)
	if (alEqual(low, "quote") || alEqual(low, "__xa_vec_lit")) {
		return true
	} else if alTruthy(xaePvInternalOpP(low)) {
		return true
	} else if alTruthy(xaeMacXamPfxP(low)) {
		return true
	} else if alTruthy(xaePvXaPfxP(low)) {
		if alTruthy(allowLicm) {
			return (xaePvLicmPfxP(low) == nil)
		} else {
			return true
		}
	} else {
		return nil
	}
}

// Rejects forbidden internal compiler symbols appearing in expression value positions.
func xaePvBadValSymP(s any) any {
	low := stringDowncase(s)
	return alOr(
		alEqual(low, "__xa_vec_lit"),
		func() any {
			return alOr(
				xaePvInternalOpP(low),
				func() any {
					return alOr(
						xaeMacXamPfxP(low),
						func() any {
							return alAnd(xaePvXaPfxP(low), func() any { return (xaePvLicmPfxP(low) == nil) })
						},
					)
				},
			)
		},
	)
}

// Rejects forbidden internal compiler symbols in call-head position (permitting __xa_vec_lit and shielded hygienic builtin aliases).
func xaePvBadOpHeadP(s any) any {
	low := stringDowncase(s)
	return alOr(
		xaePvInternalOpP(low),
		func() any {
			return alOr(
				xaeMacXamPfxP(low),
				func() any {
					return alOr(
						((alLen(low) >= 8) && alEqual(alSub(low, 0, 8), "__xae_b_")),
						func() any {
							return alAnd(
								xaePvXaPfxP(low),
								func() any {
									return ((!(alEqual(low, "__xa_vec_lit"))) && (xaeShieldedBiAliasName(low) == nil))
								},
							)
						},
					)
				},
			)
		},
	)
}

// Raises the compiler-parity error for forbidden internal compiler operators in user code.
func xaePvForbid(s any) any {
	return xaeRaise(alCat("Forbidden internal compiler op in user code: ", s))
}

// Recognizes case default clause heads else and t for duplicate-else detection.
func xaePvCaseElseP(hd any) any {
	if (symbolp(hd) == nil) {
		return nil
	} else {
		nm := alStr(hd)
		return (alEqual(nm, "else") || alEqual(nm, "t"))
	}
}

// Identifies special forms whose argument list shape is validated up front before execution.
func xaePvShapeSpecialP(hn any) any {
	return xaePvMember(
		hn,
		[]any{
			"if",
			"let",
			"par-let",
			"let*",
			"quote",
			"setq",
			"while",
			"lambda",
			"bind",
			"mv-let",
			"case",
			"cond",
			"defvar",
			"match",
			"def",
			"defun",
			"def-",
			"defun-local",
			"return-val",
			"progn",
			"and",
			"or",
			"with-arena",
			"catch-return",
			"values",
			"future",
			"->>",
		},
	)
}

// Validates that every let/par-let/let* binding entry is a proper 2-element (lhs init) pair.
func xaePvShapeLetBnds(bnds any, hn any) any {
	if (bnds == nil) {
		return true
	} else if (pairp(bnds) == nil) {
		return xaeRaise(alCat("Malformed ", hn, " bindings list"))
	} else {
		b := alHead(bnds)
		n := func() any { if pairp(b) { return xaePvPlen(b, 0) }; return -1 }()
		if (alEqual(n, 2) &&
			((alHead(b) == nil) == nil) &&
			(symbolp(alHead(b)) || (pairp(alHead(b)) && symbolp(alHead(alHead(b)))))) {
			return xaePvShapeLetBnds(alTail(bnds), hn)
		} else {
			return xaeRaise(alCat("Invalid ", hn, " binding: ", xaeFormatSexp(b)))
		}
	}
}

// Validates that a parameter/binder list is a proper list of non-nil symbols or (name ...) pairs.
func xaePvShapeParams(ps any) any {
	if (ps == nil) {
		return true
	} else if (pairp(ps) == nil) {
		return xaeRaise("Malformed argument list")
	} else {
		p := alHead(ps)
		if ((symbolp(p) && ((p == nil) == nil)) || (pairp(p) && symbolp(alHead(p)))) {
			return xaePvShapeParams(alTail(ps))
		} else {
			return xaeRaise("Malformed argument list")
		}
	}
}

// Validates lambda/bind/mv-let binders (bare non-nil symbol or 2-elem (sym Type)) while rejecting top-level ! unique types.
func xaePvShapeLambdaBindParams(ps any) any {
	if (ps == nil) {
		return true
	} else if (pairp(ps) == nil) {
		return xaeRaise("Malformed argument list")
	} else {
		p := alHead(ps)
		if (symbolp(p) && (!(p == nil))) {
			return xaePvShapeLambdaBindParams(alTail(ps))
		} else if (pairp(p) &&
			symbolp(alHead(p)) &&
			(!(alHead(p) == nil)) &&
			pairp(alTail(p)) &&
			(alTail(alTail(p)) == nil)) {
			if alTruthy(xaeTypeHasTopBangP(alHead(alTail(p)))) {
				return xaeRaise("Type error: uniqueness annotation ! is not supported in lambda/bind")
			} else {
				return xaePvShapeLambdaBindParams(alTail(ps))
			}
		} else {
			return xaeRaise("Malformed argument list")
		}
	}
}

// Validates case clause shapes, proper datum lists, and rejects duplicate else/t clauses.
func xaePvShapeCaseCls(cls any, seen any) any {
	if (cls == nil) {
		return true
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			return xaeRaise("Malformed case clauses")
		} else if (xaePvPlen(cl, 0) < 1) {
			return xaeRaise("Malformed case clauses")
		} else if (pairp(alHead(cl)) && (xaePvPlen(alHead(cl), 0) < 0)) {
			return xaeRaise("Malformed case datum list")
		} else if alTruthy(xaePvCaseElseP(alHead(cl))) {
			if alTruthy(seen) {
				return xaeRaise("Duplicate else clause in case")
			} else {
				return xaePvShapeCaseCls(alTail(cls), true)
			}
		} else {
			return xaePvShapeCaseCls(alTail(cls), seen)
		}
	}
}

// Validates that every cond clause is a non-empty proper list.
func xaePvShapeCondCls(cls any) any {
	if (cls == nil) {
		return true
	} else {
		cl := alHead(cls)
		if (cl == nil) {
			return xaeRaise("Empty cond clause")
		} else if (xaePvPlen(cl, 0) < 1) {
			return xaeRaise("Malformed cond clauses")
		} else {
			return xaePvShapeCondCls(alTail(cls))
		}
	}
}

// Validates that every match clause is a non-empty proper list.
func xaePvShapeMatchCls(cls any) any {
	if (cls == nil) {
		return true
	} else if (xaePvPlen(alHead(cls), 0) < 1) {
		return xaeRaise("Malformed match clauses")
	} else {
		return xaePvShapeMatchCls(alTail(cls))
	}
}

// Validates arity and sub-clause structure for case, cond, defvar, match, def*, return-val, future, and ->>.
func xaePvShapeFormB(hn any, args any, n any) any {
	if alEqual(hn, "case") {
		if (n < 1) {
			return xaeRaise("case requires a key expression")
		} else {
			return xaePvShapeCaseCls(alTail(args), nil)
		}
	} else if alEqual(hn, "cond") {
		return xaePvShapeCondCls(args)
	} else if alEqual(hn, "defvar") {
		if (alEqual(n, 2) && symbolp(alHead(args)) && ((alHead(args) == nil) == nil)) {
			return true
		} else {
			return xaeRaise("defvar requires name and value")
		}
	} else if alEqual(hn, "match") {
		if (n < 1) {
			return xaeRaise("match requires a scrutinee expression")
		} else {
			return xaePvShapeMatchCls(alTail(args))
		}
	} else if (alEqual(hn, "def") ||
		alEqual(hn, "defun") ||
		alEqual(hn, "def-") ||
		alEqual(hn, "defun-local")) {
		if (n < 3) {
			return xaeRaise("defun requires name, params, and body")
		} else {
			_h := xaeParseFnHdr(alHead(args))
			return xaePvShapeParams(nth(1, args))
		}
	} else if alEqual(hn, "return-val") {
		if (n > 1) {
			return xaeRaise("return-val expects at most 1 arg")
		} else {
			return true
		}
	} else if alEqual(hn, "future") {
		if alEqual(n, 1) {
			return true
		} else {
			return xaeRaise("future expects 1 arg")
		}
	} else if alEqual(hn, "->>") {
		if (n < 1) {
			return xaeRaise("Syntax error: ->> requires at least 1 argument")
		} else {
			return xaeThreadValidateSteps(alTail(args))
		}
	} else {
		return true
	}
}

// Validates arity and binder structure for if, let*, quote, setq, while, lambda, and bind/mv-let.
func xaePvShapeFormA(hn any, args any, n any) any {
	if alEqual(hn, "if") {
		if ((n < 2) || (n > 3)) {
			return xaeRaise("Malformed if")
		} else {
			return true
		}
	} else if (alEqual(hn, "let") || alEqual(hn, "par-let") || alEqual(hn, "let*")) {
		if (n < 2) {
			return xaeRaise(alCat("Malformed ", hn))
		} else {
			return xaePvShapeLetBnds(alHead(args), hn)
		}
	} else if alEqual(hn, "quote") {
		if alEqual(n, 1) {
			return true
		} else {
			return xaeRaise("quote expects 1 arg")
		}
	} else if alEqual(hn, "setq") {
		if (alEqual(n, 2) == nil) {
			return xaeRaise("Malformed setq")
		} else if (symbolp(alHead(args)) && ((alHead(args) == nil) == nil)) {
			return true
		} else {
			return xaeRaise(alCat("setq target must be symbol: ", xaeFormatSexp(alHead(args))))
		}
	} else if alEqual(hn, "while") {
		if (n < 1) {
			return xaeRaise("Malformed while")
		} else {
			return true
		}
	} else if alEqual(hn, "lambda") {
		if (n < 2) {
			return xaeRaise("lambda requires params and body")
		} else {
			_p := xaePvShapeLambdaBindParams(alHead(args))
			after := alTail(args)
			hasRet := (pairp(after) && symbolp(alHead(after)) && alEqual(stringDowncase(alStr(alHead(after))), "->"))
			if alTruthy(hasRet) {
				if (n < 4) {
					return xaeRaise("lambda -> requires return type and body")
				} else if alTruthy(xaeTypeHasTopBangP(alHead(alTail(after)))) {
					return xaeRaise("Type error: uniqueness annotation ! is not supported in lambda/bind")
				} else {
					return true
				}
			} else {
				return true
			}
		}
	} else if (alEqual(hn, "bind") || alEqual(hn, "mv-let")) {
		if (n < 3) {
			return xaeRaise("mv-let requires vars, producer, and body")
		} else {
			return xaePvShapeLambdaBindParams(alHead(args))
		}
	} else {
		return xaePvShapeFormB(hn, args, n)
	}
}

// Rejects impure setq/while/defvar up front and delegates remaining special-form shape checks.
func xaePvShapeForm(hn any, args any) any {
	if (alEqual(hn, "setq") || alEqual(hn, "while") || alEqual(hn, "defvar")) {
		return xaeRaise(alCat("Pure error: Alien is strictly pure; ", hn, " is not supported"))
	} else {
		return xaePvShapeFormC(hn, args)
	}
}

// Verifies proper argument lists on recognized special forms before dispatching shape validation.
func xaePvShapeFormC(hn any, args any) any {
	if alTruthy(xaePvShapeSpecialP(hn)) {
		n := xaePvPlen(args, 0)
		if (n < 0) {
			return xaeRaise(alCat("Malformed ", hn, ": improper argument list"))
		} else {
			return xaePvShapeFormA(hn, args, n)
		}
	} else {
		return true
	}
}

// declarations (type names, binder heads): every symbol is checked as a binder name
func xaePvDecl(d any) any {
	if symbolp(d) {
		if alTruthy(xaePvBadBindP(alStr(d), nil)) {
			return xaePvForbid(alStr(d))
		} else {
			return true
		}
	} else if pairp(d) {
		return xaePvDeclList(d)
	} else {
		return true
	}
}

// Walks a declaration list or dotted pair validating every symbol with xae-pv-decl.
func xaePvDeclList(d any) any {
	if pairp(d) {
		_a := xaePvDecl(alHead(d))
		return xaePvDeclList(alTail(d))
	} else if (d == nil) {
		return true
	} else {
		return xaePvDecl(d)
	}
}

// Recursively runs up-front program validation over every expression in a list.
func xaePvExprs(xs any, istop any) any {
	if pairp(xs) {
		_a := xaePvExpr(alHead(xs), istop)
		return xaePvExprs(alTail(xs), istop)
	} else if (xs == nil) {
		return true
	} else {
		return xaePvExpr(xs, istop)
	}
}

// Validates only the body expressions of case/match clauses (skipping literal keys/patterns).
func xaePvClausesBodies(cls any) any {
	if pairp(cls) {
		cl := alHead(cls)
		_a := func() any { if pairp(cl) { return xaePvExprs(alTail(cl), nil) }; return xaePvExpr(cl, nil) }()
		return xaePvClausesBodies(alTail(cls))
	} else {
		return true
	}
}

// Validates both test and body expressions of every cond clause.
func xaePvClausesAll(cls any) any {
	if pairp(cls) {
		cl := alHead(cls)
		_a := func() any { if pairp(cl) { return xaePvExprs(cl, nil) }; return xaePvExpr(cl, nil) }()
		return xaePvClausesAll(alTail(cls))
	} else {
		return true
	}
}

// Validates recv-match clause timeouts (:after), guards (:when), and bodies while skipping pattern heads.
func xaePvRecvClauses(cls any) any {
	if pairp(cls) {
		cl := alHead(cls)
		_a := func() any {
			if (pairp(cl) == nil) {
				return xaePvExpr(cl, nil)
			} else {
				pat := alHead(cl)
				if (pairp(pat) && symbolp(alHead(pat)) && alEqual(stringDowncase(alStr(alHead(pat))), ":after")) {
					_b := xaePvExprs(alTail(pat), nil)
					return xaePvExprs(alTail(cl), nil)
				} else {
					rest := alTail(cl)
					return xaePvExprs(
						func() any { if (pairp(rest) && symbolp(alHead(rest)) && alEqual(stringDowncase(alStr(alHead(rest))), ":when")) { return alTail(rest) }; return rest }(),
						nil,
					)
				}
			}
		}()
		return xaePvRecvClauses(alTail(cls))
	} else {
		return true
	}
}

// Validates let/par-let/let* binding names against forbidden internal symbols and checks initializer expressions.
func xaePvLetBnds(bnds any) any {
	if pairp(bnds) {
		b := alHead(bnds)
		_a := func() any {
			if pairp(b) {
				v := alHead(b)
				_n := func() any {
					if symbolp(v) {
						if alTruthy(xaePvBadBindP(alStr(v), true)) {
							return xaePvForbid(alStr(v))
						} else {
							return true
						}
					} else if (pairp(v) && symbolp(alHead(v))) {
						_h := func() any { if alTruthy(xaePvBadBindP(alStr(alHead(v)), true)) { return xaePvForbid(alStr(alHead(v))) }; return true }()
						return xaePvDeclList(alTail(v))
					} else if pairp(v) {
						return xaePvDecl(v)
					} else {
						return true
					}
				}()
				return xaePvExprs(alTail(b), nil)
			} else if (symbolp(b) && alTruthy(xaePvBadBindP(alStr(b), true))) {
				return xaePvForbid(alStr(b))
			} else {
				return true
			}
		}()
		return xaePvLetBnds(alTail(bnds))
	} else {
		return true
	}
}

// Validates lambda/mv-let/bind/export binder lists against forbidden internal symbols.
func xaePvSymsOrExprs(xs any, allowLicm any) any {
	if (xs == nil) {
		return true
	} else if (pairp(xs) == nil) {
		if symbolp(xs) {
			if alTruthy(xaePvBadBindP(alStr(xs), allowLicm)) {
				return xaePvForbid(alStr(xs))
			} else {
				return true
			}
		} else {
			return xaePvExpr(xs, nil)
		}
	} else {
		x := alHead(xs)
		_a := func() any { if symbolp(x) { return func() any { if alTruthy(xaePvBadBindP(alStr(x), allowLicm)) { return xaePvForbid(alStr(x)) }; return true }() }; return xaePvExpr(x, nil) }()
		return xaePvSymsOrExprs(alTail(xs), allowLicm)
	}
}

// Validates def/defun typed parameter lists (plain, (name type), or (name type pred)) against forbidden internal names.
func xaePvTypedParams(ps any) any {
	if (ps == nil) {
		return true
	} else if (pairp(ps) == nil) {
		if (symbolp(ps) && alTruthy(xaePvBadBindP(alStr(ps), nil))) {
			return xaePvForbid(alStr(ps))
		} else {
			return true
		}
	} else {
		p := alHead(ps)
		_a := func() any {
			if symbolp(p) {
				if alTruthy(xaePvBadBindP(alStr(p), nil)) {
					return xaePvForbid(alStr(p))
				} else {
					return true
				}
			} else if (pairp(p) && pairp(alTail(p)) && pairp(alTail(alTail(p))) && (alTail(alTail(alTail(p))) == nil)) {
				_n := func() any { if symbolp(alHead(p)) { return func() any { if alTruthy(xaePvBadBindP(alStr(alHead(p)), nil)) { return xaePvForbid(alStr(alHead(p))) }; return true }() }; return xaePvDecl(alHead(p)) }()
				_t := xaePvDecl(alHead(alTail(p)))
				return xaePvExpr(nth(2, p), nil)
			} else if pairp(p) {
				return xaePvDecl(p)
			} else {
				return true
			}
		}()
		return xaePvTypedParams(alTail(ps))
	}
}

// Checks whether a def parameter list has valid bare-symbol, (name type), or (name type pred) entries.
func xaePvParamListP(ps any) any {
	if (ps == nil) {
		return true
	} else if (pairp(ps) == nil) {
		return nil
	} else {
		p := alHead(ps)
		if (symbolp(p) ||
			(pairp(p) && symbolp(alHead(p)) && pairp(alTail(p)) && (alTail(alTail(p)) == nil)) ||
			(pairp(p) &&
				symbolp(alHead(p)) &&
				pairp(alTail(p)) &&
				pairp(alTail(alTail(p))) &&
				(alTail(alTail(alTail(p))) == nil))) {
			return xaePvParamListP(alTail(ps))
		} else {
			return nil
		}
	}
}

// Validates a top-level def/defun name (or generic header), parameter list, optional -> return type, and body expressions.
func xaePvDefForm(args any) any {
	fn := func() any { if pairp(args) { return xaeDefHdrName(alHead(args)) }; return nil }()
	if ((!(fn == nil)) && pairp(alTail(args)) && alTruthy(xaePvParamListP(nth(1, args)))) {
		_f := func() any { if alTruthy(xaePvBadBindP(alStr(fn), nil)) { return xaePvForbid(alStr(fn)) }; return true }()
		_tp := func() any { if pairp(alHead(args)) { return xaePvDeclList(alTail(alHead(args))) }; return true }()
		_p := xaePvTypedParams(nth(1, args))
		rest := alTail(alTail(args))
		if (pairp(rest) &&
			symbolp(alHead(rest)) &&
			alEqual(alStr(alHead(rest)), "->") &&
			pairp(alTail(rest))) {
			_r := xaePvDecl(nth(1, rest))
			return xaePvExprs(alTail(alTail(rest)), nil)
		} else {
			return xaePvExprs(rest, nil)
		}
	} else {
		return xaePvExprs(args, nil)
	}
}

// Dispatches AST validation for lambda, bind, setq/defvar, top-level defs, struct/data/type, export, and module forms.
func xaePvFormB(hn any, args any, istop any) any {
	if alEqual(hn, "lambda") {
		if pairp(args) {
			_a := xaePvTypedParams(alHead(args))
			after := alTail(args)
			if (pairp(after) &&
				symbolp(alHead(after)) &&
				alEqual(stringDowncase(alStr(alHead(after))), "->") &&
				pairp(alTail(after))) {
				_r := xaePvDecl(alHead(alTail(after)))
				return xaePvExprs(alTail(alTail(after)), nil)
			} else {
				return xaePvExprs(after, nil)
			}
		} else {
			return xaePvExprs(args, nil)
		}
	} else if (alEqual(hn, "mv-let") || alEqual(hn, "bind")) {
		if pairp(args) {
			_a := xaePvTypedParams(alHead(args))
			return xaePvExprs(alTail(args), nil)
		} else {
			return xaePvExprs(args, nil)
		}
	} else if (alEqual(hn, "setq") || alEqual(hn, "defvar")) {
		if (pairp(args) && symbolp(alHead(args))) {
			if alTruthy(xaePvBadBindP(alStr(alHead(args)), alEqual(hn, "setq"))) {
				return xaePvForbid(alStr(alHead(args)))
			} else {
				return xaePvExprs(alTail(args), nil)
			}
		} else {
			return xaePvExprs(args, nil)
		}
	} else if (alTruthy(istop) && alEqual(hn, "progn")) {
		return xaePvExprs(args, true)
	} else if (alTruthy(istop) &&
		(alEqual(hn, "defun") ||
			alEqual(hn, "def") ||
			alEqual(hn, "def-") ||
			alEqual(hn, "defun-local"))) {
		return xaePvDefForm(args)
	} else if (alTruthy(istop) && (alEqual(hn, "defstruct") || alEqual(hn, "struct") || alEqual(hn, "data"))) {
		return xaePvDeclList(args)
	} else if (alTruthy(istop) && alEqual(hn, "type")) {
		n := xaePvPlen(args, 0)
		if (!(alEqual(n, 2))) {
			return xaeRaise("Type error: malformed type alias (expected (type Name Target) or (type (Name T ...) Target))")
		} else {
			_h := xaeParseTypeAliasHdr(alHead(args))
			return xaePvDeclList(args)
		}
	} else if (alTruthy(istop) && alEqual(hn, "export")) {
		return xaePvSymsOrExprs(args, nil)
	} else if (alTruthy(istop) && alEqual(hn, "module")) {
		return xaePvExprs(func() any { if pairp(args) { return alTail(args) }; return args }(), true)
	} else {
		return xaePvExprs(args, nil)
	}
}

// Walks elements of a quasiquote list during up-front program validation.
func xaePvQqList(xs any, depth any) any {
	if pairp(xs) {
		_a := xaePvQqWalk(alHead(xs), depth)
		return xaePvQqList(alTail(xs), depth)
	} else if (xs == nil) {
		return true
	} else {
		return xaePvQqWalk(xs, depth)
	}
}

// Walks elements of a quasiquote vector during up-front program validation.
func xaePvQqVec(v any, i any, n any, depth any) any {
	if (i >= n) {
		return true
	} else {
		_a := xaePvQqWalk(alAt(v, i), depth)
		return xaePvQqVec(v, alWrap((i + 1)), n, depth)
	}
}

// Tracks quasiquote nesting depth so only depth-0 unquote/unquote-splicing holes are validated as code.
func xaePvQqWalk(e any, depth any) any {
	if vecp(e) {
		return xaePvQqVec(e, 0, alLen(e), depth)
	} else if (pairp(e) == nil) {
		return true
	} else {
		hd := alHead(e)
		tl := alTail(e)
		if symbolp(hd) {
			hn := stringDowncase(alStr(hd))
			if ((alEqual(hn, "unquote") || alEqual(hn, "unquote-splicing")) &&
				pairp(tl) &&
				(alTail(tl) == nil)) {
				if (depth == 0) {
					return xaePvExpr(alHead(tl), nil)
				} else {
					return xaePvQqWalk(alHead(tl), alWrap((depth - 1)))
				}
			} else if (alEqual(hn, "quasiquote") && pairp(tl) && (alTail(tl) == nil)) {
				return xaePvQqWalk(alHead(tl), alWrap((depth + 1)))
			} else {
				_a := xaePvQqWalk(hd, depth)
				return xaePvQqList(tl, depth)
			}
		} else {
			_a := xaePvQqWalk(hd, depth)
			return xaePvQqList(tl, depth)
		}
	}
}

// Duplicate binder / case-key checks (mirror of the compiler's xa-chk-dup-form; same messages)
// Extracts the bare symbol name from a plain or (name ...) binder form for duplicate-binder checking.
func xaePvBinderName(b any) any {
	if symbolp(b) {
		return b
	} else if (pairp(b) && symbolp(alHead(b))) {
		return alHead(b)
	} else {
		return nil
	}
}

// Rejects case-insensitive duplicate parameter or variable names in def/lambda/bind/mv-let forms.
func xaePvDupBinders(xs any, seen any, what any, ctx any) any {
	if (pairp(xs) == nil) {
		return true
	} else {
		nm := xaePvBinderName(alHead(xs))
		if (nm == nil) {
			return xaePvDupBinders(alTail(xs), seen, what, ctx)
		} else {
			key := stringDowncase(alStr(nm))
			if alHas(seen, key) {
				return xaeRaise(alCat("Duplicate ", what, " ", alStr(nm), " in ", ctx))
			} else {
				return xaePvDupBinders(alTail(xs), alPut(seen, key, true), what, ctx)
			}
		}
	}
}

// Rejects case-insensitive duplicate binding names in let and par-let forms.
func xaePvDupLetBnds(bnds any, seen any, hn any) any {
	if (pairp(bnds) == nil) {
		return true
	} else {
		b := alHead(bnds)
		nm := func() any { if pairp(b) { return xaePvBinderName(alHead(b)) }; return xaePvBinderName(b) }()
		if (nm == nil) {
			return xaePvDupLetBnds(alTail(bnds), seen, hn)
		} else {
			key := stringDowncase(alStr(nm))
			if alHas(seen, key) {
				return xaeRaise(alCat("Duplicate binding ", alStr(nm), " in ", hn))
			} else {
				return xaePvDupLetBnds(alTail(bnds), alPut(seen, key, true), hn)
			}
		}
	}
}

// Encodes a case datum with a type prefix (y:/n:/s:/o:) so distinct types with matching string forms do not collide.
func xaePvCaseKeyTag(k any) any {
	if (k == nil) {
		return "o:nil"
	} else if symbolp(k) {
		return alCat("y:", stringDowncase(alStr(k)))
	} else if numberp(k) {
		return alCat("n:", alStr(k))
	} else if stringp(k) {
		return alCat("s:", k)
	} else {
		return alCat("o:", alStr(k))
	}
}

// Checks a clause's case keys against already-seen tags, raising on duplicate case keys.
func xaePvCaseKeys(ks any, seen any) any {
	if (pairp(ks) == nil) {
		return seen
	} else {
		tag := xaePvCaseKeyTag(alHead(ks))
		if alHas(seen, tag) {
			return xaeRaise(alCat("Duplicate case key ", func() any { if (alHead(ks) == nil) { return "nil" }; return alStr(alHead(ks)) }()))
		} else {
			return xaePvCaseKeys(alTail(ks), alPut(seen, tag, true))
		}
	}
}

// Scans all non-else clauses of a case form to reject duplicate datum keys across arms.
func xaePvCaseDups(cls any, seen any) any {
	if (pairp(cls) == nil) {
		return true
	} else {
		cl := alHead(cls)
		if (pairp(cl) && (xaePvCaseElseP(alHead(cl)) == nil)) {
			hd := alHead(cl)
			return xaePvCaseDups(
				alTail(cls),
				xaePvCaseKeys(
					func() any {
						if pairp(hd) {
							return hd
						} else if (hd == nil) {
							return nil
						} else {
							return []any{hd}
						}
					}(),
					seen,
				),
			)
		} else {
			return xaePvCaseDups(alTail(cls), seen)
		}
	}
}

// Dispatches up-front duplicate binder and duplicate case-key checks for binding and case forms.
func xaePvDupForm(hn any, args any) any {
	if (alEqual(hn, "def") ||
		alEqual(hn, "defun") ||
		alEqual(hn, "def-") ||
		alEqual(hn, "defun-local")) {
		fn := func() any { if pairp(args) { return xaeDefHdrName(alHead(args)) }; return nil }()
		if ((!(fn == nil)) && pairp(alTail(args))) {
			return xaePvDupBinders(nth(1, args), map[any]any{}, "parameter", alStr(fn))
		} else {
			return true
		}
	} else if alEqual(hn, "lambda") {
		if pairp(args) {
			return xaePvDupBinders(alHead(args), map[any]any{}, "parameter", "lambda")
		} else {
			return true
		}
	} else if (alEqual(hn, "bind") || alEqual(hn, "mv-let")) {
		if pairp(args) {
			return xaePvDupBinders(alHead(args), map[any]any{}, "variable", hn)
		} else {
			return true
		}
	} else if (alEqual(hn, "let") || alEqual(hn, "par-let")) {
		if pairp(args) {
			return xaePvDupLetBnds(alHead(args), map[any]any{}, hn)
		} else {
			return true
		}
	} else if (alEqual(hn, "case") && pairp(args)) {
		return xaePvCaseDups(alTail(args), map[any]any{})
	} else {
		return true
	}
}

// Validates one special form or call expression for shape, duplicates, forbidden ops, and sub-expressions.
func xaePvForm(hd any, hn any, args any, istop any) any {
	_shape := xaePvShapeForm(hn, args)
	_dup := func() any { if alEqual(hn, "quote") { return true }; return xaePvDupForm(hn, args) }()
	if alEqual(hn, "quote") {
		return true
	} else if alEqual(hn, "quasiquote") {
		if (pairp(args) && (alTail(args) == nil)) {
			return xaePvQqWalk(alHead(args), 0)
		} else {
			return xaeRaise("quasiquote expects 1 arg")
		}
	} else if alEqual(hn, "__xa_vec_lit") {
		if (xaePvPlen(args, 0) < 0) {
			return xaeRaise("Malformed vector literal: improper argument list")
		} else {
			return true
		}
	} else if alTruthy(xaePvBadOpHeadP(hn)) {
		return xaePvForbid(alStr(hd))
	} else if (alEqual(hn, "let") || alEqual(hn, "par-let") || alEqual(hn, "let*")) {
		if pairp(args) {
			_a := xaePvLetBnds(alHead(args))
			return xaePvExprs(alTail(args), nil)
		} else {
			return xaePvExprs(args, nil)
		}
	} else if alEqual(hn, "cond") {
		return xaePvClausesAll(args)
	} else if (alEqual(hn, "case") || alEqual(hn, "match")) {
		if pairp(args) {
			_a := xaePvExpr(alHead(args), nil)
			return xaePvClausesBodies(alTail(args))
		} else {
			return xaePvExprs(args, nil)
		}
	} else if alEqual(hn, "recv-match") {
		return xaePvRecvClauses(args)
	} else {
		return xaePvFormB(hn, args, istop)
	}
}

// Recursively validates a single expression node for forbidden symbols and malformed special forms.
func xaePvExpr(e any, istop any) any {
	if symbolp(e) {
		if (((e == nil) == nil) && alTruthy(xaePvBadValSymP(alStr(e)))) {
			return xaePvForbid(alStr(e))
		} else {
			return true
		}
	} else if (pairp(e) == nil) {
		return true
	} else if symbolp(alHead(e)) {
		return xaePvForm(alHead(e), stringDowncase(alStr(alHead(e))), alTail(e), istop)
	} else {
		return xaePvExprs(e, nil)
	}
}

// Entry point running full up-front compiler-parity program validation across top-level forms.
func xaePrevalidate(forms any) any {
	return xaePvExprs(forms, true)
}

// Pre-macro internal-op scan (runs even when defmacro is present so unexpanded
// defmacro bodies, discarded macro args, and def/def- __xam_* names are checked).
// Walks a quasiquote list during the pre-macro internal-op scan.
func xaePviQqList(xs any, depth any) any {
	if pairp(xs) {
		_a := xaePviQqWalk(alHead(xs), depth)
		return xaePviQqList(alTail(xs), depth)
	} else if (xs == nil) {
		return true
	} else {
		return xaePviQqWalk(xs, depth)
	}
}

// Walks a quasiquote vector during the pre-macro internal-op scan.
func xaePviQqVec(v any, i any, n any, depth any) any {
	if (i >= n) {
		return true
	} else {
		_a := xaePviQqWalk(alAt(v, i), depth)
		return xaePviQqVec(v, alWrap((i + 1)), n, depth)
	}
}

// Tracks quasiquote nesting depth during the pre-macro scan to check depth-0 unquote holes for forbidden ops.
func xaePviQqWalk(e any, depth any) any {
	if vecp(e) {
		return xaePviQqVec(e, 0, alLen(e), depth)
	} else if (pairp(e) == nil) {
		return true
	} else {
		hd := alHead(e)
		tl := alTail(e)
		if symbolp(hd) {
			hn := stringDowncase(alStr(hd))
			if ((alEqual(hn, "unquote") || alEqual(hn, "unquote-splicing")) &&
				pairp(tl) &&
				(alTail(tl) == nil)) {
				if (depth == 0) {
					return xaePviExpr(alHead(tl))
				} else {
					return xaePviQqWalk(alHead(tl), alWrap((depth - 1)))
				}
			} else if (alEqual(hn, "quasiquote") && pairp(tl) && (alTail(tl) == nil)) {
				return xaePviQqWalk(alHead(tl), alWrap((depth + 1)))
			} else {
				_a := xaePviQqWalk(hd, depth)
				return xaePviQqList(tl, depth)
			}
		} else {
			_a := xaePviQqWalk(hd, depth)
			return xaePviQqList(tl, depth)
		}
	}
}

// Checks let/par-let/let* bindings for forbidden __xa_/__xam_ symbols before macro expansion runs.
func xaePviLetBnds(bnds any) any {
	if pairp(bnds) {
		b := alHead(bnds)
		_a := func() any {
			if pairp(b) {
				v := alHead(b)
				_n := func() any {
					if symbolp(v) {
						if alTruthy(xaePvBadBindP(alStr(v), true)) {
							return xaePvForbid(alStr(v))
						} else {
							return true
						}
					} else if (pairp(v) && symbolp(alHead(v))) {
						_h := func() any { if alTruthy(xaePvBadBindP(alStr(alHead(v)), true)) { return xaePvForbid(alStr(alHead(v))) }; return true }()
						return xaePvDeclList(alTail(v))
					} else if pairp(v) {
						return xaePvDecl(v)
					} else {
						return true
					}
				}()
				return xaePviList(alTail(b))
			} else if (symbolp(b) && alTruthy(xaePvBadBindP(alStr(b), true))) {
				return xaePvForbid(alStr(b))
			} else {
				return true
			}
		}()
		return xaePviLetBnds(alTail(bnds))
	} else {
		return true
	}
}

// Runs the pre-macro internal-op scan across every form in a list.
func xaePviList(xs any) any {
	if pairp(xs) {
		_a := xaePviExpr(alHead(xs))
		return xaePviList(alTail(xs))
	} else if (xs == nil) {
		return true
	} else {
		return xaePviExpr(xs)
	}
}

// Rejects forbidden internal prefixes in defmacro parameter lists before macro registration.
func xaePviMacParams(ps any) any {
	if (ps == nil) {
		return true
	} else if symbolp(ps) {
		low := stringDowncase(alStr(ps))
		if (alTruthy(xaePvXaPfxP(low)) || alTruthy(xaeMacXamPfxP(low)) || alTruthy(xaePvInternalOpP(low))) {
			return xaePvForbid(alStr(ps))
		} else {
			return true
		}
	} else if pairp(ps) {
		_a := xaePviMacParams(alHead(ps))
		return xaePviMacParams(alTail(ps))
	} else {
		return true
	}
}

// Rejects forbidden internal prefixes in def/defun parameter names, types, and refinement predicates pre-macro.
func xaePviDefParams(ps any) any {
	if (ps == nil) {
		return true
	} else if symbolp(ps) {
		if alTruthy(xaePvBadBindP(alStr(ps), nil)) {
			return xaePvForbid(alStr(ps))
		} else {
			return true
		}
	} else if pairp(ps) {
		p := alHead(ps)
		_a := func() any {
			if symbolp(p) {
				if alTruthy(xaePvBadBindP(alStr(p), nil)) {
					return xaePvForbid(alStr(p))
				} else {
					return true
				}
			} else if (pairp(p) && pairp(alTail(p)) && pairp(alTail(alTail(p)))) {
				_n := func() any { if symbolp(alHead(p)) { return func() any { if alTruthy(xaePvBadBindP(alStr(alHead(p)), nil)) { return xaePvForbid(alStr(alHead(p))) }; return true }() }; return xaePvDecl(alHead(p)) }()
				_t := xaePvDecl(alHead(alTail(p)))
				return xaePviList(alTail(alTail(p)))
			} else if pairp(p) {
				return xaePvDecl(p)
			} else {
				return true
			}
		}()
		return xaePviDefParams(alTail(ps))
	} else {
		return true
	}
}

// Pre-macro AST walker rejecting forbidden internal ops and malformed quote/quasiquote/vector literals even in unexpanded code.
func xaePviExpr(e any) any {
	if symbolp(e) {
		if ((!(e == nil)) && alTruthy(xaePvBadValSymP(alStr(e)))) {
			return xaePvForbid(alStr(e))
		} else {
			return true
		}
	} else if (!pairp(e)) {
		return true
	} else if symbolp(alHead(e)) {
		hd := alHead(e)
		hn := stringDowncase(alStr(hd))
		tl := alTail(e)
		if alEqual(hn, "quote") {
			if (pairp(tl) && (alTail(tl) == nil)) {
				return true
			} else {
				return xaeRaise("Malformed quote: expects 1 argument")
			}
		} else if alEqual(hn, "__xa_vec_lit") {
			if (xaePvPlen(tl, 0) < 0) {
				return xaeRaise("Malformed vector literal: improper argument list")
			} else {
				return true
			}
		} else if alEqual(hn, "quasiquote") {
			if (pairp(tl) && (alTail(tl) == nil)) {
				return xaePviQqWalk(alHead(tl), 0)
			} else {
				return xaeRaise("quasiquote expects 1 arg")
			}
		} else if alTruthy(xaePvBadOpHeadP(hn)) {
			return xaePvForbid(alStr(hd))
		} else if (alEqual(hn, "let") || alEqual(hn, "par-let") || alEqual(hn, "let*")) {
			if pairp(tl) {
				_a := xaePviLetBnds(alHead(tl))
				return xaePviList(alTail(tl))
			} else {
				return xaePviList(tl)
			}
		} else if alEqual(hn, "defmacro") {
			_n := func() any { if (pairp(tl) && symbolp(alHead(tl)) && alTruthy(xaePvBadBindP(alStr(alHead(tl)), nil))) { return xaePvForbid(alStr(alHead(tl))) }; return true }()
			if (pairp(tl) && pairp(alTail(tl))) {
				_p := xaePviMacParams(alHead(alTail(tl)))
				return xaePviList(alTail(alTail(tl)))
			} else {
				return xaePviList(func() any { if pairp(tl) { return alTail(tl) }; return tl }())
			}
		} else if (alEqual(hn, "def") ||
			alEqual(hn, "defun") ||
			alEqual(hn, "def-") ||
			alEqual(hn, "defun-local")) {
			fn := func() any { if pairp(tl) { return xaeDefHdrName(alHead(tl)) }; return nil }()
			_n := func() any { if ((!(fn == nil)) && alTruthy(xaePvBadBindP(alStr(fn), nil))) { return xaePvForbid(alStr(fn)) }; return true }()
			_tp := func() any { if (pairp(tl) && pairp(alHead(tl))) { return xaePvDeclList(alTail(alHead(tl))) }; return true }()
			if (pairp(tl) && pairp(alTail(tl))) {
				_p := xaePviDefParams(alHead(alTail(tl)))
				return xaePviList(alTail(alTail(tl)))
			} else {
				return xaePviList(func() any { if pairp(tl) { return alTail(tl) }; return tl }())
			}
		} else {
			return xaePviList(tl)
		}
	} else {
		return xaePviList(e)
	}
}

// Pre-macro internal-op scan for one top-level form, treating only top-level/module/progn `(type ...)` as declarations.
func xaePviTop(e any) any {
	if (pairp(e) && symbolp(alHead(e))) {
		hn := stringDowncase(alStr(alHead(e)))
		tl := alTail(e)
		if alEqual(hn, "type") {
			return xaePvDeclList(tl)
		} else if alEqual(hn, "progn") {
			return xaePviTopList(tl)
		} else if (alEqual(hn, "module") && pairp(tl)) {
			return xaePviTopList(alTail(tl))
		} else {
			return xaePviExpr(e)
		}
	} else {
		return xaePviExpr(e)
	}
}

// Runs the top-level pre-macro internal-op scan across a sequence of top-level forms.
func xaePviTopList(xs any) any {
	if pairp(xs) {
		_a := xaePviTop(alHead(xs))
		return xaePviTopList(alTail(xs))
	} else if (xs == nil) {
		return true
	} else {
		return xaePviExpr(xs)
	}
}

// Entry point running the pre-macro internal-op scan over a raw program before defmacro expansion.
func xaePviForms(forms any) any {
	return xaePviTopList(forms)
}

// Evaluates a sequence of top-level forms in order, threading genv and returning the final form's value.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalFormsLoop(forms any, genv any, last any) (any, any) {
	if (forms == nil) {
		return last, genv
	} else {
		v, ng := xaeEval(alHead(forms), genv)
		return xaeEvalFormsLoop(alTail(forms), ng, v)
	}
}

// Adds one non-&rest parameter or binding symbol into a macro-shadowing lexical map.
func xaeMacBindOne(p any, lex any) any {
	s := func() any { if pairp(p) { return alHead(p) }; return p }()
	if (symbolp(s) && (!(s == nil)) && (!(alEq(s, alSym("&rest"))))) {
		return alPut(lex, stringDowncase(alStr(s)), true)
	} else {
		return lex
	}
}

// Adds a proper or dotted parameter list into a macro-shadowing lexical map.
func xaeMacBindPs(ps any, lex any) any {
	if (ps == nil) {
		return lex
	} else if pairp(ps) {
		return xaeMacBindPs(alTail(ps), xaeMacBindOne(alHead(ps), lex))
	} else {
		return xaeMacBindOne(ps, lex)
	}
}

// Fast-path check testing whether a program (including inside modules) defines any defmacro.
func xaeHasDefmacroP(forms any) any {
	if (forms == nil) {
		return nil
	} else if (pairp(alHead(forms)) && symbolp(alHead(alHead(forms)))) {
		hn := stringDowncase(alStr(alHead(alHead(forms))))
		if alEqual(hn, "defmacro") {
			return true
		} else if (alEqual(hn, "module") && pairp(alTail(alHead(forms))) && pairp(alTail(alTail(alHead(forms))))) {
			return alOr(
				xaeHasDefmacroP(alTail(alTail(alHead(forms)))),
				func() any {
					return xaeHasDefmacroP(alTail(forms))
				},
			)
		} else {
			return xaeHasDefmacroP(alTail(forms))
		}
	} else {
		return xaeHasDefmacroP(alTail(forms))
	}
}

// Detects !cap annotations on defmacro bodies so impure macros can be rejected.
func xaeMacCapSpecP(x any) any {
	return alOr(
		xaeSymBangP(x),
		func() any {
			return alAnd(pairp(x), func() any { return xaeSymBangP(alHead(x)) })
		},
	)
}

// Checks whether a symbol carries the reserved __xam_ internal macro-expander prefix.
func xaeMacXamPfxP(s any) any {
	low := stringDowncase(s)
	return ((alLen(low) >= 6) && alEqual(alSub(low, 0, 6), "__xam_"))
}

// Lists special forms, contract/proof keywords, and reserved prefixes that cannot be named by defmacro.
func xaeMacReservedP(hn any) any {
	return (alEqual(hn, "nil") ||
		alEqual(hn, "t") ||
		alEqual(hn, "quote") ||
		alEqual(hn, "quasiquote") ||
		alEqual(hn, "unquote") ||
		alEqual(hn, "unquote-splicing") ||
		alEqual(hn, "if") ||
		alEqual(hn, "cond") ||
		alEqual(hn, "case") ||
		alEqual(hn, "match") ||
		alEqual(hn, "recv-match") ||
		alEqual(hn, "let") ||
		alEqual(hn, "let*") ||
		alEqual(hn, "par-let") ||
		alEqual(hn, "mv-let") ||
		alEqual(hn, "bind") ||
		alEqual(hn, "lambda") ||
		alEqual(hn, "progn") ||
		alEqual(hn, "and") ||
		alEqual(hn, "or") ||
		alEqual(hn, "def") ||
		alEqual(hn, "defun") ||
		alEqual(hn, "def-") ||
		alEqual(hn, "defun-local") ||
		alEqual(hn, "defmacro") ||
		alEqual(hn, "struct") ||
		alEqual(hn, "defstruct") ||
		alEqual(hn, "data") ||
		alEqual(hn, "type") ||
		alEqual(hn, "module") ||
		alEqual(hn, "import") ||
		alEqual(hn, "export") ||
		alEqual(hn, "law") ||
		alEqual(hn, "bidi-law") ||
		alEqual(hn, "verify-theorem") ||
		alEqual(hn, "requires") ||
		alEqual(hn, "ensures") ||
		alEqual(hn, "decreases") ||
		alEqual(hn, "setq") ||
		alEqual(hn, "defvar") ||
		alEqual(hn, "while") ||
		alEqual(hn, "with-arena") ||
		alEqual(hn, "catch-return") ||
		alEqual(hn, "return-val") ||
		alEqual(hn, "values") ||
		alEqual(hn, "future") ||
		alEqual(hn, "map") ||
		alEqual(hn, "->>") ||
		((alLen(hn) >= 5) && alEqual(alSub(hn, 0, 5), "__xa_")) ||
		((alLen(hn) >= 6) && alEqual(alSub(hn, 0, 6), "__xam_")) ||
		((alLen(hn) >= 7) && alEqual(alSub(hn, 0, 7), "xa-std-")) ||
		((alLen(hn) >= 8) && alEqual(alSub(hn, 0, 8), "xa-pvec-")))
}

// Parses the numeric expansion id out of a __mg_<id>_... gensym name, returning -1 if malformed.
func xaeMacMgidLoop(s any, i any, n any, acc any) any {
	if (i >= n) {
		return -1
	} else {
		c := alAt(s, i)
		if (c == 95) {
			if (i > 5) {
				return acc
			} else {
				return -1
			}
		} else if ((c >= 48) && (c <= 57)) {
			return xaeMacMgidLoop(s, alWrap((i + 1)), n, ((acc * 10) + alWrap((c - 48))))
		} else {
			return -1
		}
	}
}

// Collects all __mg_<id>_... gensym symbols passed into a macro via its arguments as legitimate pass-throughs.
func xaeMacMgCollect(stk []any, am XaeStrSet) XaeStrSet {
	if (stk == nil) {
		return am
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if symbolp(x) {
			s := stringDowncase(alStr(x))
			if ((alLen(s) >= 7) &&
				alEqual(alSub(s, 0, 5), "__mg_") &&
				(xaeMacMgidLoop(s, 5, alLen(s), 0) >= 0)) {
				return xaeMacMgCollect(rem, alPut(am, s, true))
			} else {
				return xaeMacMgCollect(rem, am)
			}
		} else if pairp(x) {
			return xaeMacMgCollect(alCons(alHead(x), alCons(alTail(x), rem)), am)
		} else if vecp(x) {
			return xaeMacMgCollect(xaePushVecWork(x, alWrap((alLen(x) - 1)), rem), am)
		} else {
			return xaeMacMgCollect(rem, am)
		}
	}
}

// Macro output may only contain gensym-prefixed (__mg_<id>_...) symbols that this expansion generated itself
// (id == its own expansion id) or that were handed to it in its arguments; anything else is a forged name.
// Inserts a list of allowed keys into a membership set map.
func xaeMacIdsPut[K any](ids []K, am map[K]bool) map[K]bool {
	if (ids == nil) {
		return am
	} else {
		return xaeMacIdsPut(alTail(ids), alPut(am, alHead(ids), true))
	}
}

// a name derived from a received/defined gensym: the full name followed by a suffix whose first character is not alphanumeric
func xaeMacDerivedP(s string, am XaeStrSet, i int64, n int64) bool {
	if (i >= n) {
		return nil
	} else if alTruthy(func() any {
		c := alAt(s, i)
		return (!(((c >= 48) && (c <= 57)) || ((c >= 97) && (c <= 122)) || ((c >= 65) && (c <= 90))))
	}()) {
		if alHas(am, alSub(s, 0, i)) {
			return true
		} else {
			return xaeMacDerivedP(s, am, alWrap((i + 1)), n)
		}
	} else {
		return xaeMacDerivedP(s, am, alWrap((i + 1)), n)
	}
}

// Audits macro expansion output, rejecting emitted __xa_/__xam_ internals and forged/colliding __mg_ gensyms; returns updated global gensym map.
func xaeMacChkOutLoop(stk []any, args any, mid any, am any, dids XaeStrList, gm map[string]any) map[string]any {
	if (stk == nil) {
		return gm
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if symbolp(x) {
			s := stringDowncase(alStr(x))
			if (((alLen(s) >= 5) && alEqual(alSub(s, 0, 5), "__xa_")) ||
				((alLen(s) >= 6) && alEqual(alSub(s, 0, 6), "__xam_"))) {
				return xaeRaise(alCat("Macro output cannot emit internal symbol ", alStr(x)))
			} else if ((alLen(s) >= 7) && alEqual(alSub(s, 0, 5), "__mg_")) {
				id := xaeMacMgidLoop(s, 5, alLen(s), 0)
				if (id < 0) {
					return xaeMacChkOutLoop(rem, args, mid, am, dids, gm)
				} else if (id == mid) {
					return xaeMacChkOutLoop(rem, args, mid, am, dids, alPut(gm, s, mid))
				} else {
					am2 := func() any { if numberp(am) { return xaeMacIdsPut(dids, xaeMacMgCollect([]any{args}, map[any]any{})) }; return am }()
					if alHas(am2, s) {
						return xaeMacChkOutLoop(rem, args, mid, am2, dids, gm)
					} else if (alTruthy(xaeMacDerivedP(s, am2, 7, alLen(s))) &&
						alTruthy(func() any {
							ow := alGet(gm, s)
							return ((ow == nil) || alEqual(ow, mid))
						}())) {
						return xaeMacChkOutLoop(rem, args, mid, am2, dids, alPut(gm, s, mid))
					} else {
						return xaeRaise(alCat("Macro output cannot emit reserved gensym symbol ", alStr(x)))
					}
				}
			} else {
				return xaeMacChkOutLoop(rem, args, mid, am, dids, gm)
			}
		} else if pairp(x) {
			if (symbolp(alHead(x)) &&
				alTruthy(func() any {
					sh := stringDowncase(alStr(alHead(x)))
					return (alEqual(sh, "__xa_vec_lit") || (!(xaeShieldedBiAliasName(sh) == nil)))
				}())) {
				return xaeMacChkOutLoop(alCons(alTail(x), rem), args, mid, am, dids, gm)
			} else {
				return xaeMacChkOutLoop(alCons(alHead(x), alCons(alTail(x), rem)), args, mid, am, dids, gm)
			}
		} else if vecp(x) {
			return xaeMacChkOutLoop(xaePushVecWork(x, alWrap((alLen(x) - 1)), rem), args, mid, am, dids, gm)
		} else {
			return xaeMacChkOutLoop(rem, args, mid, am, dids, gm)
		}
	}
}

// Verifies user source code contains no forbidden __xam_ internal macro symbols.
func xaeMacChkNoXam(stk any) any {
	if (stk == nil) {
		return true
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if symbolp(x) {
			if alTruthy(xaeMacXamPfxP(alStr(x))) {
				return xaeRaise(alCat("Forbidden internal macro symbol in user code: ", alStr(x)))
			} else {
				return xaeMacChkNoXam(rem)
			}
		} else if pairp(x) {
			return xaeMacChkNoXam(alCons(alHead(x), alCons(alTail(x), rem)))
		} else if vecp(x) {
			return xaeMacChkNoXam(xaePushVecWork(x, alWrap((alLen(x) - 1)), rem))
		} else {
			return xaeMacChkNoXam(rem)
		}
	}
}

// Parses defmacro fixed and &rest/dotted parameters, rejecting reserved, internal, and duplicate names.
func xaeMacParseParams(ps any, seen any, fixed any, mname any) any {
	if (ps == nil) {
		return alCons(reverse(fixed), nil)
	} else if symbolp(ps) {
		pn := stringDowncase(alStr(ps))
		if (alEqual(pn, "nil") ||
			alEqual(pn, "t") ||
			alEqual(pn, "&rest") ||
			alTruthy(xaeMacXamPfxP(pn)) ||
			alTruthy(xaePvBadBindP(pn, nil))) {
			return xaeRaise(alCat("Invalid defmacro rest parameter in ", mname))
		} else if alHas(seen, pn) {
			return xaeRaise(alCat("Duplicate defmacro parameter ", pn, " in ", mname))
		} else {
			return alCons(reverse(fixed), ps)
		}
	} else if pairp(ps) {
		p := alHead(ps)
		tl := alTail(ps)
		if ((symbolp(p) == nil) || (p == nil) || alEq(p, true)) {
			return xaeRaise(alCat("Invalid defmacro parameter in ", mname))
		} else {
			pn := stringDowncase(alStr(p))
			if alEqual(pn, "&rest") {
				if ((!pairp(tl)) ||
					(!(alTail(tl) == nil)) ||
					(!symbolp(alHead(tl))) ||
					(alHead(tl) == nil) ||
					alEq(alHead(tl), true)) {
					return xaeRaise(alCat("Malformed &rest parameter in defmacro ", mname))
				} else {
					rn := stringDowncase(alStr(alHead(tl)))
					if (alEqual(rn, "&rest") || alTruthy(xaeMacXamPfxP(rn)) || alTruthy(xaePvBadBindP(rn, nil))) {
						return xaeRaise(alCat("Invalid &rest parameter name in defmacro ", mname))
					} else if alHas(seen, rn) {
						return xaeRaise(alCat("Duplicate defmacro parameter ", rn, " in ", mname))
					} else {
						return alCons(reverse(fixed), alHead(tl))
					}
				}
			} else if (alTruthy(xaeMacXamPfxP(pn)) || alTruthy(xaePvBadBindP(pn, nil))) {
				return xaeRaise(alCat("Invalid defmacro parameter ", pn, " in ", mname))
			} else if alHas(seen, pn) {
				return xaeRaise(alCat("Duplicate defmacro parameter ", pn, " in ", mname))
			} else {
				return xaeMacParseParams(tl, alPut(seen, pn, true), alCons(p, fixed), mname)
			}
		}
	} else {
		return xaeRaise(alCat("Malformed parameter list in defmacro ", mname))
	}
}

// Rewrites auto-gensym foo# symbols inside quasiquoted vectors within a defmacro body.
func xaeMacRwGsVec(v any, i any, n any, depth any, acc any) any {
	if (i >= n) {
		return alApply(vec, reverse(acc))
	} else {
		return xaeMacRwGsVec(v, alWrap((i + 1)), n, depth, alCons(xaeMacRwGs(alAt(v, i), true, depth), acc))
	}
}

// Rewrites depth-0 quasiquoted foo# symbols into ,(sym (cat "__mg_" (str __xam_mid) "_foo")) hygiene forms.
func xaeMacRwGs(form any, inQq any, depth any) any {
	if symbolp(form) {
		if (alTruthy(inQq) && (depth == 0)) {
			st := alStr(form)
			n := alLen(st)
			if ((n >= 2) && (alAt(st, alWrap((n - 1))) == 35)) {
				return []any{
					alSym("unquote"),
					[]any{
						alSym("sym"),
						[]any{
							alSym("cat"),
							"__mg_",
							[]any{alSym("str"), alSym("__xam_mid")},
							alCat("_", alSub(st, 0, alWrap((n - 1)))),
						},
					},
				}
			} else {
				return form
			}
		} else {
			return form
		}
	} else if vecp(form) {
		if alTruthy(inQq) {
			return xaeMacRwGsVec(form, 0, alLen(form), depth, nil)
		} else {
			return form
		}
	} else if (!pairp(form)) {
		return form
	} else {
		hd := alHead(form)
		tl := alTail(form)
		if (!alTruthy(inQq)) {
			if (symbolp(hd) &&
				alTruthy(func() any {
					hn := stringDowncase(alStr(hd))
					return (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit"))
				}())) {
				return form
			} else if (symbolp(hd) &&
				alEqual(stringDowncase(alStr(hd)), "quasiquote") &&
				pairp(tl) &&
				(alTail(tl) == nil)) {
				return []any{hd, xaeMacRwGs(alHead(tl), true, 0)}
			} else {
				return alCons(xaeMacRwGs(hd, nil, 0), xaeMacRwGs(tl, nil, 0))
			}
		} else if (symbolp(hd) &&
			alTruthy(func() any {
				hn := stringDowncase(alStr(hd))
				return (alEqual(hn, "unquote") || alEqual(hn, "unquote-splicing"))
			}()) &&
			pairp(tl) &&
			(alTail(tl) == nil)) {
			if (depth == 0) {
				return []any{hd, xaeMacRwGs(alHead(tl), nil, 0)}
			} else {
				return []any{hd, xaeMacRwGs(alHead(tl), true, alWrap((depth - 1)))}
			}
		} else if (symbolp(hd) &&
			alEqual(stringDowncase(alStr(hd)), "quasiquote") &&
			pairp(tl) &&
			(alTail(tl) == nil)) {
			return []any{hd, xaeMacRwGs(alHead(tl), true, alWrap((depth + 1)))}
		} else {
			return alCons(xaeMacRwGs(hd, true, depth), xaeMacRwGs(tl, true, depth))
		}
	}
}

// Parses the numeric expansion id from a __mg_<id>_... symbol while scanning macro definitions and inputs.
func xaeMacParseMgId(s any, i any, n any, acc any) any {
	if (i >= n) {
		return -1
	} else {
		c := alAt(s, i)
		if (c == 95) {
			if (i > 5) {
				return acc
			} else {
				return -1
			}
		} else if ((c >= 48) && (c <= 57)) {
			return xaeMacParseMgId(s, alWrap((i + 1)), n, ((acc * 10) + alWrap((c - 48))))
		} else {
			return -1
		}
	}
}

// Collects all pre-existing __mg_<id>_... symbol names embedded in a defmacro's own definition body.
func xaeMacMgIds(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if symbolp(x) {
			s := stringDowncase(alStr(x))
			n := alLen(s)
			v := func() any { if ((n > 6) && alEqual(alSub(s, 0, 5), "__mg_")) { return xaeMacParseMgId(s, 5, n, 0) }; return -1 }()
			return xaeMacMgIds(rem, func() any { if (v >= 0) { return alCons(s, acc) }; return acc }())
		} else if pairp(x) {
			return xaeMacMgIds(alCons(alHead(x), alCons(alTail(x), rem)), acc)
		} else if vecp(x) {
			return xaeMacMgIds(xaePushVecWork(x, alWrap((alLen(x) - 1)), rem), acc)
		} else {
			return xaeMacMgIds(rem, acc)
		}
	}
}

// Finds the highest __mg_<id>_... expansion id already present in source so fresh gensym ids never collide.
func xaeMacMaxMg(stk any, best any) any {
	if (stk == nil) {
		return best
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if symbolp(x) {
			s := stringDowncase(alStr(x))
			n := alLen(s)
			if ((n > 6) && alEqual(alSub(s, 0, 5), "__mg_")) {
				v := xaeMacParseMgId(s, 5, n, 0)
				return xaeMacMaxMg(rem, func() any { if (v > best) { return v }; return best }())
			} else {
				return xaeMacMaxMg(rem, best)
			}
		} else if pairp(x) {
			return xaeMacMaxMg(alCons(alHead(x), alCons(alTail(x), rem)), best)
		} else if vecp(x) {
			return xaeMacMaxMg(xaePushVecWork(x, alWrap((alLen(x) - 1)), rem), best)
		} else {
			return xaeMacMaxMg(rem, best)
		}
	}
}

// Checks whether any depth-0 unquote hole inside a quasiquoted vector references a macro in mset.
func xaeMacUsesCodeQqVec(v any, i any, n any, depth any, mset any, lex any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(xaeMacUsesCodeQq(alAt(v, i), depth, mset, lex)) {
		return true
	} else {
		return xaeMacUsesCodeQqVec(v, alWrap((i + 1)), n, depth, mset, lex)
	}
}

// Walks a quasiquote template to detect unshadowed macro references inside evaluated unquote holes.
func xaeMacUsesCodeQq(form any, depth any, mset any, lex any) any {
	if vecp(form) {
		return xaeMacUsesCodeQqVec(form, 0, alLen(form), depth, mset, lex)
	} else if (!pairp(form)) {
		return nil
	} else {
		hd := alHead(form)
		tl := alTail(form)
		if (symbolp(hd) &&
			alTruthy(func() any {
				hn := stringDowncase(alStr(hd))
				return (alEqual(hn, "unquote") || alEqual(hn, "unquote-splicing"))
			}()) &&
			pairp(tl) &&
			(alTail(tl) == nil)) {
			if (depth == 0) {
				return xaeMacUsesCode([]any{alCons(alHead(tl), lex)}, mset)
			} else {
				return xaeMacUsesCodeQq(alHead(tl), alWrap((depth - 1)), mset, lex)
			}
		} else if (symbolp(hd) &&
			alEqual(stringDowncase(alStr(hd)), "quasiquote") &&
			pairp(tl) &&
			(alTail(tl) == nil)) {
			return xaeMacUsesCodeQq(alHead(tl), alWrap((depth + 1)), mset, lex)
		} else {
			return alOr(
				xaeMacUsesCodeQq(hd, depth, mset, lex),
				func() any {
					return xaeMacUsesCodeQq(tl, depth, mset, lex)
				},
			)
		}
	}
}

// Pushes each sub-expression paired with the current lexical map onto the macro-usage search work stack.
func xaeMacPushLex(xs any, lex any, stk any) any {
	if (xs == nil) {
		return stk
	} else if pairp(xs) {
		return xaeMacPushLex(alTail(xs), lex, alCons(alCons(alHead(xs), lex), stk))
	} else {
		return alCons(alCons(xs, lex), stk)
	}
}

// Pushes let/let*/par-let initializers with appropriate shadowing maps onto the macro-usage work stack.
func xaeMacUsesLetBnds(bnds any, lex any, blex any, isStar any, stk any) any {
	if (!pairp(bnds)) {
		return alCons(stk, blex)
	} else {
		b := alHead(bnds)
		if (pairp(b) && pairp(alTail(b)) && (alTail(alTail(b)) == nil)) {
			return xaeMacUsesLetBnds(
				alTail(bnds),
				lex,
				xaeMacBindOne(alHead(b), blex),
				isStar,
				alCons(alCons(alHead(alTail(b)), func() any { if alTruthy(isStar) { return blex }; return lex }()), stk),
			)
		} else {
			nb := func() any { if pairp(b) { return xaeMacBindOne(alHead(b), blex) }; return xaeMacBindOne(b, blex) }()
			return xaeMacUsesLetBnds(alTail(bnds), lex, nb, isStar, stk)
		}
	}
}

// Pushes case clause bodies (skipping literal keys) onto the macro-usage work stack.
func xaeMacUsesCaseCls(cls any, lex any, stk any) any {
	if (!pairp(cls)) {
		return stk
	} else {
		cl := alHead(cls)
		return xaeMacUsesCaseCls(
			alTail(cls),
			lex,
			func() any { if pairp(cl) { return xaeMacPushLex(alTail(cl), lex, stk) }; return stk }(),
		)
	}
}

// Pushes match/recv-match arm bodies (and :after timeouts) with pattern-bound shadowing onto the work stack.
func xaeMacUsesMatchCls(cls any, isrecv any, lex any, stk any) any {
	if (!pairp(cls)) {
		return stk
	} else {
		cl := alHead(cls)
		if (!pairp(cl)) {
			return xaeMacUsesMatchCls(alTail(cls), isrecv, lex, stk)
		} else {
			pat := alHead(cl)
			crem := alTail(cl)
			if (alTruthy(isrecv) &&
				pairp(pat) &&
				symbolp(alHead(pat)) &&
				alEqual(stringDowncase(alStr(alHead(pat))), ":after") &&
				pairp(alTail(pat))) {
				return xaeMacUsesMatchCls(
					alTail(cls),
					isrecv,
					lex,
					alCons(alCons(alHead(alTail(pat)), lex), xaeMacPushLex(crem, lex, stk)),
				)
			} else {
				nlex := xaeMacClausePatLex(pat, lex)
				return xaeMacUsesMatchCls(alTail(cls), isrecv, lex, xaeMacPushLex(crem, nlex, stk))
			}
		}
	}
}

// Scope-aware check testing whether an AST contains any unshadowed reference to a macro in mset.
func xaeMacUsesCode(stk any, mset any) any {
	if (stk == nil) {
		return nil
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		x := alHead(it)
		lex := alTail(it)
		if symbolp(x) {
			sn := stringDowncase(alStr(x))
			if (alHas(mset, sn) && (!(alHas(lex, sn)))) {
				return true
			} else {
				return xaeMacUsesCode(rem, mset)
			}
		} else if (!pairp(x)) {
			return xaeMacUsesCode(rem, mset)
		} else if (!symbolp(alHead(x))) {
			return xaeMacUsesCode(xaeMacPushLex(x, lex, rem), mset)
		} else {
			hd := alHead(x)
			tl := alTail(x)
			hn := stringDowncase(alStr(alHead(x)))
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
				return xaeMacUsesCode(rem, mset)
			} else if (alEqual(hn, "quasiquote") && pairp(tl) && (alTail(tl) == nil)) {
				if alTruthy(xaeMacUsesCodeQq(alHead(tl), 0, mset, lex)) {
					return true
				} else {
					return xaeMacUsesCode(rem, mset)
				}
			} else if ((alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) && pairp(tl)) {
				pr := xaeMacUsesLetBnds(alHead(tl), lex, lex, alEqual(hn, "let*"), rem)
				return xaeMacUsesCode(xaeMacPushLex(alTail(tl), alTail(pr), alHead(pr)), mset)
			} else if ((alEqual(hn, "mv-let") || alEqual(hn, "bind")) && pairp(tl) && pairp(alTail(tl))) {
				nlex := xaeMacBindPs(alHead(tl), lex)
				return xaeMacUsesCode(
					alCons(alCons(alHead(alTail(tl)), lex), xaeMacPushLex(alTail(alTail(tl)), nlex, rem)),
					mset,
				)
			} else if (alEqual(hn, "lambda") && pairp(tl)) {
				after := alTail(tl)
				body := func() any {
					if (pairp(after) &&
						symbolp(alHead(after)) &&
						alEqual(stringDowncase(alStr(alHead(after))), "->") &&
						pairp(alTail(after))) {
						return alTail(alTail(after))
					} else {
						return after
					}
				}()
				return xaeMacUsesCode(xaeMacPushLex(body, xaeMacBindPs(alHead(tl), lex), rem), mset)
			} else if (alEqual(hn, "case") && pairp(tl)) {
				return xaeMacUsesCode(alCons(alCons(alHead(tl), lex), xaeMacUsesCaseCls(alTail(tl), lex, rem)), mset)
			} else if (alEqual(hn, "match") && pairp(tl)) {
				return xaeMacUsesCode(
					alCons(alCons(alHead(tl), lex), xaeMacUsesMatchCls(alTail(tl), nil, lex, rem)),
					mset,
				)
			} else if alEqual(hn, "recv-match") {
				return xaeMacUsesCode(xaeMacUsesMatchCls(tl, true, lex, rem), mset)
			} else {
				return xaeMacUsesCode(alCons(alCons(hd, lex), xaeMacPushLex(tl, lex, rem)), mset)
			}
		}
	}
}

// Fast syntactic pre-check testing whether any symbol in an AST matches a registered macro name.
func xaeMacUsesAny(stk []any, mset XaeStrSet) bool {
	if (stk == nil) {
		return nil
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if symbolp(x) {
			if alHas(mset, stringDowncase(alStr(x))) {
				return true
			} else {
				return xaeMacUsesAny(rem, mset)
			}
		} else if pairp(x) {
			return xaeMacUsesAny(alCons(alHead(x), alCons(alTail(x), rem)), mset)
		} else if vecp(x) {
			return xaeMacUsesAny(xaePushVecWork(x, alWrap((alLen(x) - 1)), rem), mset)
		} else {
			return xaeMacUsesAny(rem, mset)
		}
	}
}

// Pre-scans top-level defmacro forms to validate names, purity, uniqueness, and parameters before expansion.
func xaeMacCollectSet(forms []any, acc XaeStrSet) XaeStrSet {
	if (forms == nil) {
		return acc
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f)) && alEqual(stringDowncase(alStr(alHead(f))), "defmacro")) {
			if ((!alTruthy(xaeProperListP(f))) ||
				(xaeProperListLenLoop(f, 0) < 4) ||
				(!symbolp(alHead(alTail(f))))) {
				return xaeRaise("Malformed defmacro")
			} else {
				mn := stringDowncase(alStr(alHead(alTail(f))))
				body := alTail(alTail(alTail(f)))
				if alTruthy(xaeMacReservedP(mn)) {
					return xaeRaise(alCat("Cannot define defmacro with reserved name: ", mn))
				} else if alHas(acc, mn) {
					return xaeRaise(alCat("Duplicate defmacro: ", mn))
				} else if (pairp(alTail(body)) && alTruthy(xaeMacCapSpecP(alHead(body)))) {
					return xaeRaise(alCat("defmacro must be pure; capability annotations are not allowed on ", mn))
				} else {
					_p := xaeMacParseParams(nth(2, f), map[any]any{}, nil, mn)
					return xaeMacCollectSet(alTail(forms), alPut(acc, mn, true))
				}
			}
		} else {
			return xaeMacCollectSet(alTail(forms), acc)
		}
	}
}

// Binds macro call arguments to fixed parameters and an optional &rest parameter, raising on arity mismatch.
func xaeMacBindArgs(fixed any, restSym any, args any, lenv any, mname any) any {
	if (fixed == nil) {
		if (restSym == nil) {
			if (args == nil) {
				return lenv
			} else {
				return xaeRaise(alCat("Macro ", mname, " arity mismatch"))
			}
		} else {
			return alCons(alCons(restSym, args), lenv)
		}
	} else if (!pairp(args)) {
		return xaeRaise(alCat("Macro ", mname, " expects more arguments"))
	} else {
		return xaeMacBindArgs(
			alTail(fixed),
			restSym,
			alTail(args),
			alCons(alCons(alHead(fixed), alHead(args)), lenv),
			mname,
		)
	}
}

// Executes one defmacro invocation in the sandboxed macro env with a fresh __xam_mid and audits its output against gm.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeMacApply(mrec any, args any, mid any, menv any, gm any) (any, any) {
	mname := alAt(mrec, 0)
	fixed := alAt(mrec, 1)
	restSym := alAt(mrec, 2)
	body := alAt(mrec, 3)
	lenv0 := []any{alCons(alSym("__xam_mid"), mid)}
	nargs := xaeProperListLenLoop(args, 0)
	nfix := xaeProperListLenLoop(fixed, 0)
	_arity := func() any {
		if (nargs < 0) {
			return true
		} else if ((restSym == nil) && (!(nargs == nfix))) {
			return xaeRaise(alCat("Macro ", mname, " expects ", alStr(nfix), " arg(s)"))
		} else if ((!(restSym == nil)) && (nargs < nfix)) {
			return xaeRaise(alCat("Macro ", mname, " expects at least ", alStr(nfix), " arg(s)"))
		} else {
			return true
		}
	}()
	lenv := xaeMacBindArgs(fixed, restSym, args, lenv0, mname)
	res, _ng := xaeEvalNt(body, lenv, menv)
	gm2 := xaeMacChkOutLoop([]any{res}, args, mid, 0, alVecGetOr(mrec, 4, nil), gm)
	return res, gm2
}

// Macro-expands a list of expressions left-to-right, threading the gensym counter and total expansion budget.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeMacExpList(xs any, mmap any, lex any, mid any, tot any, menv any, acc any) (any, any, any) {
	if (xs == nil) {
		return reverse(acc), mid, tot
	} else {
		v, m1, t1 := xaeMacExpExpr(alHead(xs), mmap, lex, 0, mid, tot, menv)
		return xaeMacExpList(alTail(xs), mmap, lex, m1, t1, menv, alCons(v, acc))
	}
}

// Macro-expands unquote holes inside a quasiquoted vector literal.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeMacExpQqVec(v any, i any, n any, depth any, mmap any, lex any, mid any, tot any, menv any, acc any) (any, any, any) {
	if (i >= n) {
		return alApply(vec, reverse(acc)), mid, tot
	} else {
		ev, m1, t1 := xaeMacExpQq(alAt(v, i), depth, mmap, lex, mid, tot, menv)
		return xaeMacExpQqVec(v, alWrap((i + 1)), n, depth, mmap, lex, m1, t1, menv, alCons(ev, acc))
	}
}

// Macro-expands only depth-0 unquote/unquote-splicing holes inside quasiquote templates.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeMacExpQq(form any, depth any, mmap any, lex any, mid any, tot any, menv any) any {
	if vecp(form) {
		return xaeMacExpQqVec(form, 0, alLen(form), depth, mmap, lex, mid, tot, menv, nil)
	} else if (!pairp(form)) {
		return alValues(form, mid, tot)
	} else {
		hd := alHead(form)
		tl := alTail(form)
		if (symbolp(hd) &&
			alTruthy(func() any {
				hn := stringDowncase(alStr(hd))
				return (alEqual(hn, "unquote") || alEqual(hn, "unquote-splicing"))
			}()) &&
			pairp(tl) &&
			(alTail(tl) == nil)) {
			if (depth == 0) {
				v, m1, t1 := xaeMacExpExpr(alHead(tl), mmap, lex, 0, mid, tot, menv)
				return alValues([]any{hd, v}, m1, t1)
			} else {
				v, m1, t1 := xaeMacExpQq(alHead(tl), alWrap((depth - 1)), mmap, lex, mid, tot, menv)
				return alValues([]any{hd, v}, m1, t1)
			}
		} else if (symbolp(hd) &&
			alEqual(stringDowncase(alStr(hd)), "quasiquote") &&
			pairp(tl) &&
			(alTail(tl) == nil)) {
			v, m1, t1 := xaeMacExpQq(alHead(tl), alWrap((depth + 1)), mmap, lex, mid, tot, menv)
			return alValues([]any{hd, v}, m1, t1)
		} else {
			a, m1, t1 := xaeMacExpQq(hd, depth, mmap, lex, mid, tot, menv)
			d, m2, t2 := xaeMacExpQq(tl, depth, mmap, lex, m1, t1, menv)
			return alValues(alCons(a, d), m2, t2)
		}
	}
}

// Macro-expands let/let*/par-let initializers while tracking sequential vs parallel lexical shadowing of macros.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeMacExpLetBnds(bnds any, mmap any, lex any, blex any, isStar any, mid any, tot any, menv any, acc any) (any, any, any, any) {
	if (!pairp(bnds)) {
		return reverse(acc), blex, mid, tot
	} else {
		b := alHead(bnds)
		if (pairp(b) && pairp(alTail(b)) && (alTail(alTail(b)) == nil)) {
			v, m1, t1 := xaeMacExpExpr(
	alHead(alTail(b)),
	mmap,
	func() any { if alTruthy(isStar) { return blex }; return lex }(),
	0,
	mid,
	tot,
	menv,
)
			return xaeMacExpLetBnds(
				alTail(bnds),
				mmap,
				lex,
				xaeMacBindOne(alHead(b), blex),
				isStar,
				m1,
				t1,
				menv,
				alCons([]any{alHead(b), v}, acc),
			)
		} else if (pairp(b) && (alTail(b) == nil)) {
			return xaeMacExpLetBnds(
				alTail(bnds),
				mmap,
				lex,
				xaeMacBindOne(alHead(b), blex),
				isStar,
				mid,
				tot,
				menv,
				alCons(b, acc),
			)
		} else if symbolp(b) {
			return xaeMacExpLetBnds(
				alTail(bnds),
				mmap,
				lex,
				xaeMacBindOne(b, blex),
				isStar,
				mid,
				tot,
				menv,
				alCons(b, acc),
			)
		} else {
			return xaeMacExpLetBnds(alTail(bnds), mmap, lex, blex, isStar, mid, tot, menv, alCons(b, acc))
		}
	}
}

// Macro-expands test and body forms across all clauses of a cond expression.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeMacExpCond(cls any, mmap any, lex any, mid any, tot any, menv any, acc any) (any, any, any) {
	if (!pairp(cls)) {
		return reverse(acc), mid, tot
	} else {
		cl := alHead(cls)
		if pairp(cl) {
			ncl, m1, t1 := xaeMacExpList(cl, mmap, lex, mid, tot, menv, nil)
			return xaeMacExpCond(alTail(cls), mmap, lex, m1, t1, menv, alCons(ncl, acc))
		} else {
			return xaeMacExpCond(alTail(cls), mmap, lex, mid, tot, menv, alCons(cl, acc))
		}
	}
}

// Macro-expands body expressions of case clauses while leaving datum keys unexpanded.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeMacExpCase(cls any, mmap any, lex any, mid any, tot any, menv any, acc any) (any, any, any) {
	if (!pairp(cls)) {
		return reverse(acc), mid, tot
	} else {
		cl := alHead(cls)
		if pairp(cl) {
			nb, m1, t1 := xaeMacExpList(alTail(cl), mmap, lex, mid, tot, menv, nil)
			return xaeMacExpCase(alTail(cls), mmap, lex, m1, t1, menv, alCons(alCons(alHead(cl), nb), acc))
		} else {
			return xaeMacExpCase(alTail(cls), mmap, lex, mid, tot, menv, alCons(cl, acc))
		}
	}
}

// Pushes all elements (and dotted tail) of a pattern list onto the pattern-binder extraction stack.
func xaeMacPushAny(xs any, stk any) any {
	if (xs == nil) {
		return stk
	} else if pairp(xs) {
		return xaeMacPushAny(alTail(xs), alCons(alHead(xs), stk))
	} else {
		return alCons(xs, stk)
	}
}

// Extracts pattern-bound variable names into the lexical map so macro calls shadowed by match vars are skipped; a
// nested `else` binds like any name (a bare top-level `else` head is handled by `xae-mac-clause-pat-lex`).
func xaeMacPatLex(stk any, lex any) any {
	if (stk == nil) {
		return lex
	} else {
		p := alHead(stk)
		rem := alTail(stk)
		if ((p == nil) || alEq(p, true) || numberp(p) || stringp(p)) {
			return xaeMacPatLex(rem, lex)
		} else if symbolp(p) {
			s := stringDowncase(alStr(p))
			if alEqual(s, "_") {
				return xaeMacPatLex(rem, lex)
			} else {
				return xaeMacPatLex(rem, alPut(lex, s, true))
			}
		} else if pairp(p) {
			if (symbolp(alHead(p)) &&
				(alEq(alHead(p), alSym("quote")) || alEq(alHead(p), alSym("__xa_vec_lit")))) {
				return xaeMacPatLex(rem, lex)
			} else {
				return xaeMacPatLex(xaeMacPushAny(alTail(p), rem), lex)
			}
		} else {
			return xaeMacPatLex(rem, lex)
		}
	}
}

// Shadowing scope of one clause pattern: a bare top-level `else` catch-all binds nothing, mirroring the compiler.
func xaeMacClausePatLex(pat any, lex any) any {
	if (symbolp(pat) && (!(pat == nil)) && alEqual(stringDowncase(alStr(pat)), "else")) {
		return lex
	} else {
		return xaeMacPatLex([]any{pat}, lex)
	}
}

// Macro-expands match/recv-match guards, bodies, and :after timeouts under per-arm pattern-bound scopes.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeMacExpMatch(cls any, isrecv any, mmap any, lex any, mid any, tot any, menv any, acc any) (any, any, any) {
	if (!pairp(cls)) {
		return reverse(acc), mid, tot
	} else {
		cl := alHead(cls)
		if (!(pairp(cl) && pairp(alTail(cl)))) {
			return xaeMacExpMatch(alTail(cls), isrecv, mmap, lex, mid, tot, menv, alCons(cl, acc))
		} else {
			pat := alHead(cl)
			crem := alTail(cl)
			if (alTruthy(isrecv) &&
				pairp(pat) &&
				symbolp(alHead(pat)) &&
				alEqual(stringDowncase(alStr(alHead(pat))), ":after") &&
				pairp(alTail(pat))) {
				nt, m1, t1 := xaeMacExpExpr(alHead(alTail(pat)), mmap, lex, 0, mid, tot, menv)
				nb, m2, t2 := xaeMacExpList(crem, mmap, lex, m1, t1, menv, nil)
				return xaeMacExpMatch(
					alTail(cls),
					isrecv,
					mmap,
					lex,
					m2,
					t2,
					menv,
					alCons(alCons([]any{alHead(pat), nt}, nb), acc),
				)
			} else {
				nlex := xaeMacClausePatLex(pat, lex)
				if (symbolp(alHead(crem)) &&
					alEqual(stringDowncase(alStr(alHead(crem))), ":when") &&
					pairp(alTail(crem)) &&
					pairp(alTail(alTail(crem)))) {
					ng, m1, t1 := xaeMacExpExpr(alHead(alTail(crem)), mmap, nlex, 0, mid, tot, menv)
					nb, m2, t2 := xaeMacExpList(alTail(alTail(crem)), mmap, nlex, m1, t1, menv, nil)
					return xaeMacExpMatch(
						alTail(cls),
						isrecv,
						mmap,
						lex,
						m2,
						t2,
						menv,
						alCons(alCons(pat, alCons(alHead(crem), alCons(ng, nb))), acc),
					)
				} else {
					nb, m1, t1 := xaeMacExpList(crem, mmap, nlex, mid, tot, menv, nil)
					return xaeMacExpMatch(alTail(cls), isrecv, mmap, lex, m1, t1, menv, alCons(alCons(pat, nb), acc))
				}
			}
		}
	}
}

// Macro-expands ->> pipeline steps: expands arguments for symbol-headed steps and head+arguments for compound-headed steps.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeMacExpTsteps(sts any, mmap any, lex any, mid any, tot any, menv any, acc any) (any, any, any) {
	if (!pairp(sts)) {
		return reverse(acc), mid, tot
	} else {
		st := alHead(sts)
		if (pairp(st) && symbolp(alHead(st))) {
			na, m1, t1 := xaeMacExpList(alTail(st), mmap, lex, mid, tot, menv, nil)
			return xaeMacExpTsteps(alTail(sts), mmap, lex, m1, t1, menv, alCons(alCons(alHead(st), na), acc))
		} else if (pairp(st) && pairp(alHead(st)) && alTruthy(xaeProperListP(st))) {
			ns, m1, t1 := xaeMacExpList(st, mmap, lex, mid, tot, menv, nil)
			return xaeMacExpTsteps(alTail(sts), mmap, lex, m1, t1, menv, alCons(ns, acc))
		} else {
			return xaeMacExpTsteps(alTail(sts), mmap, lex, mid, tot, menv, alCons(st, acc))
		}
	}
}

// Core recursive macro expander enforcing lexical shadowing, depth limit (256), and total count limit (200,000).
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeMacExpExpr(expr any, mmap any, lex any, step any, mid any, tot any, menv any) any {
	if (!pairp(expr)) {
		return alValues(expr, mid, tot)
	} else if ((step == 0) && (!(alTruthy(xaeMacUsesAny([]any{expr}, mmap))))) {
		return alValues(expr, mid, tot)
	} else if (!alTruthy(xaeProperListP(expr))) {
		if (symbolp(alHead(expr)) &&
			alTruthy(func() any {
				hn := stringDowncase(alStr(alHead(expr)))
				return (alHas(mmap, hn) && (!(alHas(lex, hn))))
			}())) {
			return xaeRaise(alCat("Malformed macro call: improper argument list in ", alStr(alHead(expr))))
		} else {
			return alValues(expr, mid, tot)
		}
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		if (!symbolp(hd)) {
			return xaeMacExpList(expr, mmap, lex, mid, tot, menv, nil)
		} else {
			hn := stringDowncase(alStr(hd))
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
				return alValues(expr, mid, tot)
			} else if (alEqual(hn, "quasiquote") && pairp(args) && (alTail(args) == nil)) {
				v, m1, t1 := xaeMacExpQq(alHead(args), 0, mmap, lex, mid, tot, menv)
				return alValues([]any{hd, v}, m1, t1)
			} else if ((alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) && pairp(args)) {
				nb, blex, m1, t1 := xaeMacExpLetBnds(alHead(args), mmap, lex, lex, alEqual(hn, "let*"), mid, tot, menv, nil)
				nbody, m2, t2 := xaeMacExpList(alTail(args), mmap, blex, m1, t1, menv, nil)
				return alValues(alCons(hd, alCons(nb, nbody)), m2, t2)
			} else if ((alEqual(hn, "bind") || alEqual(hn, "mv-let")) && pairp(args) && pairp(alTail(args))) {
				np, m1, t1 := xaeMacExpExpr(alHead(alTail(args)), mmap, lex, 0, mid, tot, menv)
				nbody, m2, t2 := xaeMacExpList(alTail(alTail(args)), mmap, xaeMacBindPs(alHead(args), lex), m1, t1, menv, nil)
				return alValues(alCons(hd, alCons(alHead(args), alCons(np, nbody))), m2, t2)
			} else if (alEqual(hn, "lambda") && pairp(args)) {
				after := alTail(args)
				hasret := (pairp(after) &&
					symbolp(alHead(after)) &&
					alEqual(stringDowncase(alStr(alHead(after))), "->") &&
					pairp(alTail(after)))
				nlex := xaeMacBindPs(alHead(args), lex)
				if alTruthy(hasret) {
					nbody, m1, t1 := xaeMacExpList(alTail(alTail(after)), mmap, nlex, mid, tot, menv, nil)
					return alValues(alCons(hd, alCons(alHead(args), alCons(alHead(after), alCons(alHead(alTail(after)), nbody)))), m1, t1)
				} else {
					nbody, m1, t1 := xaeMacExpList(after, mmap, nlex, mid, tot, menv, nil)
					return alValues(alCons(hd, alCons(alHead(args), nbody)), m1, t1)
				}
			} else if alEqual(hn, "cond") {
				ncls, m1, t1 := xaeMacExpCond(args, mmap, lex, mid, tot, menv, nil)
				return alValues(alCons(hd, ncls), m1, t1)
			} else if (alEqual(hn, "case") && pairp(args)) {
				nk, m1, t1 := xaeMacExpExpr(alHead(args), mmap, lex, 0, mid, tot, menv)
				ncls, m2, t2 := xaeMacExpCase(alTail(args), mmap, lex, m1, t1, menv, nil)
				return alValues(alCons(hd, alCons(nk, ncls)), m2, t2)
			} else if (alEqual(hn, "match") && pairp(args)) {
				ns, m1, t1 := xaeMacExpExpr(alHead(args), mmap, lex, 0, mid, tot, menv)
				ncls, m2, t2 := xaeMacExpMatch(alTail(args), nil, mmap, lex, m1, t1, menv, nil)
				return alValues(alCons(hd, alCons(ns, ncls)), m2, t2)
			} else if alEqual(hn, "recv-match") {
				ncls, m1, t1 := xaeMacExpMatch(args, true, mmap, lex, mid, tot, menv, nil)
				return alValues(alCons(hd, ncls), m1, t1)
			} else if (alEqual(hn, "->>") && pairp(args)) {
				nf, m1, t1 := xaeMacExpExpr(alHead(args), mmap, lex, 0, mid, tot, menv)
				nsts, m2, t2 := xaeMacExpTsteps(alTail(args), mmap, lex, m1, t1, menv, nil)
				return alValues(alCons(hd, alCons(nf, nsts)), m2, t2)
			} else if (alHas(mmap, hn) && (!(alHas(lex, hn)))) {
				if (step >= 256) {
					return xaeRaise(alCat("Macro expansion depth limit exceeded in ", hn))
				} else if (alHead(tot) >= 200000) {
					return xaeRaise("Macro expansion count limit exceeded")
				} else {
					ex, gm2 := xaeMacApply(alGet(mmap, hn), args, mid, menv, alTail(tot))
					return xaeMacExpExpr(
						ex,
						mmap,
						lex,
						alWrap((step + 1)),
						(mid + 1),
						alCons(alWrap((alHead(tot) + 1)), gm2),
						menv,
					)
				}
			} else {
				na, m1, t1 := xaeMacExpList(args, mmap, lex, mid, tot, menv, nil)
				return alValues(alCons(hd, na), m1, t1)
			}
		}
	}
}

// Repeatedly expands a top-level macro call until its head is no longer a macro, enforcing depth/count limits.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeMacExpTopMac(f any, mmap any, step any, mid any, tot any, menv any) (any, any, any) {
	if (pairp(f) && symbolp(alHead(f)) && alHas(mmap, stringDowncase(alStr(alHead(f))))) {
		hn := stringDowncase(alStr(alHead(f)))
		if (!alTruthy(xaeProperListP(f))) {
			return xaeRaise(alCat("Malformed macro call in ", hn))
		} else if (step >= 256) {
			return xaeRaise(alCat("Macro expansion depth limit exceeded in ", hn))
		} else if (alHead(tot) >= 200000) {
			return xaeRaise("Macro expansion count limit exceeded")
		} else {
			ex, gm2 := xaeMacApply(alGet(mmap, hn), alTail(f), mid, menv, alTail(tot))
			return xaeMacExpTopMac(
				ex,
				mmap,
				alWrap((step + 1)),
				(mid + 1),
				alCons(alWrap((alHead(tot) + 1)), gm2),
				menv,
			)
		}
	} else {
		return f, mid, tot
	}
}

// Macro-expands inline refinement predicates on typed (name type pred) parameters.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeMacExpParams(ps any, mmap any, lex any, mid any, tot any, menv any, acc any) (any, any, any) {
	if (!pairp(ps)) {
		return reverse(acc), mid, tot
	} else {
		p := alHead(ps)
		if (pairp(p) && (xaeProperListLenLoop(p, 0) == 3)) {
			np, m1, t1 := xaeMacExpExpr(nth(2, p), mmap, lex, 0, mid, tot, menv)
			return xaeMacExpParams(
				alTail(ps),
				mmap,
				lex,
				m1,
				t1,
				menv,
				alCons([]any{alHead(p), alHead(alTail(p)), np}, acc),
			)
		} else {
			return xaeMacExpParams(alTail(ps), mmap, lex, mid, tot, menv, alCons(p, acc))
		}
	}
}

// Re-wraps macro-expanded forms emitted inside a module body with __xa_mod_top ownership tags.
func xaeMacWrapMtopOnto(own any, xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaeMacWrapMtopOnto(own, alTail(xs), alCons([]any{alSym("__xa_mod_top"), own, alHead(xs)}, acc))
	}
}

// Checks whether a 2-element return-type form (t0 p0) carries a refinement predicate eligible for macro expansion rather than a compound type constructor.
func xaeMacRetRefinementP(rawret any) bool {
	if (pairp(rawret) && (xaeProperListLenLoop(rawret, 0) == 2) && pairp(alHead(alTail(rawret)))) {
		t0 := alHead(rawret)
		p0 := alHead(alTail(rawret))
		if (symbolp(t0) && (!(t0 == nil))) {
			ts := stringDowncase(alStr(t0))
			if (alEqual(ts, "values") ||
				alEqual(ts, "fn") ||
				alEqual(ts, "function") ||
				alEqual(ts, "struct") ||
				alEqual(ts, "?") ||
				alEqual(ts, "tuple")) {
				return nil
			} else if (alEqual(ts, "list") ||
				alEqual(ts, "vec") ||
				alEqual(ts, "pvec") ||
				alEqual(ts, "!vec") ||
				alEqual(ts, "map") ||
				alEqual(ts, "!map") ||
				alEqual(ts, "pair") ||
				alEqual(ts, "future")) {
				return alOr(xaeRetMentionsResultP(p0), func() any { return xaeRetPredHeadP(p0) })
			} else {
				return true
			}
		} else {
			return true
		}
	} else {
		panic("non-exhaustive")
	}
}

// Expands top-level forms (splicing progn outputs, rejecting emitted modules, and expanding defs/laws).
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeMacExpTopLoop(todo any, mmap any, mid any, tot any, menv any, acc any) (any, any, any) {
	if (todo == nil) {
		return reverse(acc), mid, tot
	} else {
		f := alHead(todo)
		rem := alTail(todo)
		if (pairp(f) && symbolp(alHead(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if alEqual(hn, "module") {
				return xaeRaise("Macro expansion cannot emit (module ...) declarations")
			} else if alEqual(hn, "defmacro") {
				if (pairp(alTail(f)) &&
					symbolp(alHead(alTail(f))) &&
					alHas(mmap, stringDowncase(alStr(alHead(alTail(f)))))) {
					return xaeMacExpTopLoop(rem, mmap, mid, tot, menv, acc)
				} else if (alTruthy(xaeMacUsesAny([]any{f}, mmap)) && (xaeProperListLenLoop(f, 0) >= 4)) {
					mlex := xaeMacBindPs(nth(2, f), map[any]any{})
					nb, m1, t1 := xaeMacExpList(alTail(alTail(alTail(f))), mmap, mlex, mid, tot, menv, nil)
					return xaeMacExpTopLoop(
						rem,
						mmap,
						m1,
						t1,
						menv,
						alCons(alCons(alHead(f), alCons(alHead(alTail(f)), alCons(nth(2, f), nb))), acc),
					)
				} else {
					return xaeMacExpTopLoop(rem, mmap, mid, tot, menv, alCons(f, acc))
				}
			} else if alHas(mmap, hn) {
				ef, m1, t1 := xaeMacExpTopMac(f, mmap, 0, mid, tot, menv)
				if (pairp(ef) &&
					symbolp(alHead(ef)) &&
					alEqual(stringDowncase(alStr(alHead(ef))), "progn") &&
					alTruthy(xaeProperListP(ef))) {
					return xaeMacExpTopLoop(append(alTail(ef), rem), mmap, m1, t1, menv, acc)
				} else {
					return xaeMacExpTopLoop(alCons(ef, rem), mmap, m1, t1, menv, acc)
				}
			} else if (alEqual(hn, "progn") && alTruthy(xaeProperListP(f))) {
				return xaeMacExpTopLoop(append(alTail(f), rem), mmap, mid, tot, menv, acc)
			} else if (alEqual(hn, "struct") ||
				alEqual(hn, "defstruct") ||
				alEqual(hn, "data") ||
				alEqual(hn, "type") ||
				alEqual(hn, "export")) {
				return xaeMacExpTopLoop(rem, mmap, mid, tot, menv, alCons(f, acc))
			} else if (!(alTruthy(xaeMacUsesAny([]any{f}, mmap)))) {
				return xaeMacExpTopLoop(rem, mmap, mid, tot, menv, alCons(f, acc))
			} else if (alEqual(hn, "__xa_mod_top") && (xaeProperListLenLoop(f, 0) == 3)) {
				own := alHead(alTail(f))
				inn := nth(2, f)
				eout, m1, t1 := xaeMacExpTopLoop([]any{inn}, mmap, mid, tot, menv, nil)
				return xaeMacExpTopLoop(rem, mmap, m1, t1, menv, xaeMacWrapMtopOnto(own, eout, acc))
			} else if ((alEqual(hn, "law") || alEqual(hn, "bidi-law") || alEqual(hn, "verify-theorem")) &&
				(xaeProperListLenLoop(f, 0) == 5)) {
				lex := xaeMacBindPs(nth(2, f), map[any]any{})
				e1, m1, t1 := xaeMacExpExpr(nth(3, f), mmap, lex, 0, mid, tot, menv)
				e2, m2, t2 := xaeMacExpExpr(nth(4, f), mmap, lex, 0, m1, t1, menv)
				return xaeMacExpTopLoop(
					rem,
					mmap,
					m2,
					t2,
					menv,
					alCons([]any{alHead(f), alHead(alTail(f)), nth(2, f), e1, e2}, acc),
				)
			} else if ((alEqual(hn, "def") ||
					alEqual(hn, "defun") ||
					alEqual(hn, "def-") ||
					alEqual(hn, "defun-local")) &&
				pairp(alTail(f)) &&
				pairp(alTail(alTail(f))) &&
				pairp(alTail(alTail(alTail(f))))) {
				ps := nth(2, f)
				lex := xaeMacBindPs(ps, map[any]any{})
				after := alTail(alTail(alTail(f)))
				hasRet := (pairp(after) &&
					symbolp(alHead(after)) &&
					alEqual(stringDowncase(alStr(alHead(after))), "->") &&
					pairp(alTail(after)) &&
					pairp(alTail(alTail(after))))
				after1 := func() any { if alTruthy(hasRet) { return alTail(alTail(after)) }; return after }()
				hasCap := alAnd(
					pairp(after1),
					func() any {
						return alAnd(pairp(alTail(after1)), func() any { return xaeMacCapSpecP(alHead(after1)) })
					},
				)
				body := func() any { if alTruthy(hasCap) { return alTail(after1) }; return after1 }()
				nps, m0, t0 := xaeMacExpParams(ps, mmap, lex, mid, tot, menv, nil)
				nret, m1, t1 := func() any {
	if (alTruthy(hasRet) && alTruthy(xaeMacRetRefinementP(alHead(alTail(after))))) {
		rp, mr, tr := xaeMacExpExpr(
	alHead(alTail(alHead(alTail(after)))),
	mmap,
	alPut(lex, "result", true),
	0,
	m0,
	t0,
	menv,
)
		return alValues([]any{alHead(alHead(alTail(after))), rp}, mr, tr)
	} else {
		return alValues(func() any { if alTruthy(hasRet) { return alHead(alTail(after)) }; return nil }(), m0, t0)
	}
}()
				nb, m2, t2 := xaeMacExpList(body, mmap, lex, m1, t1, menv, nil)
				wcap := func() any { if alTruthy(hasCap) { return alCons(alHead(after1), nb) }; return nb }()
				wret := func() any { if alTruthy(hasRet) { return alCons(alHead(after), alCons(nret, wcap)) }; return wcap }()
				nf := alCons(alHead(f), alCons(alHead(alTail(f)), alCons(nps, wret)))
				return xaeMacExpTopLoop(rem, mmap, m2, t2, menv, alCons(nf, acc))
			} else {
				ef, m1, t1 := xaeMacExpExpr(f, mmap, map[any]any{}, 0, mid, tot, menv)
				return xaeMacExpTopLoop(rem, mmap, m1, t1, menv, alCons(ef, acc))
			}
		} else {
			return xaeMacExpTopLoop(rem, mmap, mid, tot, menv, alCons(f, acc))
		}
	}
}

// Checks whether a def/defun carries a capability annotation so impure helpers are excluded from the macro env.
func xaeMacDefHasCapP(f any) any {
	after := alTail(alTail(alTail(f)))
	hasRet := (pairp(after) &&
		symbolp(alHead(after)) &&
		alEqual(stringDowncase(alStr(alHead(after))), "->") &&
		pairp(alTail(after)) &&
		pairp(alTail(alTail(after))))
	after1 := func() any { if alTruthy(hasRet) { return alTail(alTail(after)) }; return after }()
	return alAnd(
		pairp(after1),
		func() any {
			return alAnd(pairp(alTail(after1)), func() any { return xaeMacCapSpecP(alHead(after1)) })
		},
	)
}

// Single pass marking helper functions as blocked if they reference any currently blocked macro or helper.
func xaeMacBlockedPass(forms any, blocked any, changed any) any {
	if (forms == nil) {
		return alCons(blocked, changed)
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			pairp(alTail(f)) &&
			(!(xaeDefHdrName(alHead(alTail(f))) == nil))) {
			hn := stringDowncase(alStr(alHead(f)))
			if ((alEqual(hn, "def") ||
					alEqual(hn, "defun") ||
					alEqual(hn, "def-") ||
					alEqual(hn, "defun-local")) &&
				pairp(alTail(alTail(f))) &&
				pairp(alTail(alTail(alTail(f))))) {
				nm := stringDowncase(alStr(xaeDefHdrName(alHead(alTail(f)))))
				hlex := xaeMacBindPs(nth(2, f), map[any]any{})
				if ((!(alHas(blocked, nm))) &&
					alTruthy(xaeMacUsesCode(xaeMacPushLex(alTail(alTail(alTail(f))), hlex, nil), blocked))) {
					return xaeMacBlockedPass(alTail(forms), alPut(blocked, nm, true), true)
				} else {
					return xaeMacBlockedPass(alTail(forms), blocked, changed)
				}
			} else {
				return xaeMacBlockedPass(alTail(forms), blocked, changed)
			}
		} else {
			return xaeMacBlockedPass(alTail(forms), blocked, changed)
		}
	}
}

// Computes the transitive closure of definitions depending on active macros so wave expansion orders dependencies.
func xaeMacBlockedClosure(forms any, blocked any) any {
	r := xaeMacBlockedPass(forms, blocked, nil)
	if alTruthy(alTail(r)) {
		return xaeMacBlockedClosure(forms, alHead(r))
	} else {
		return alHead(r)
	}
}

// Evaluates a pure helper or type form into the sandboxed macro env, skipping forms that depend on unexpanded macro types.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeMacTryEval(f any, menv any) any {
	res := alCatchReturn(func() any {
		_v, ng := xaeEval(f, menv)
		return alCons(xaeOkSentinel, ng)
	})
	if (pairp(res) && alEq(alHead(res), xaeOkSentinel)) {
		return alTail(res)
	} else {
		return menv
	}
}

// Registers unblocked defmacros and evaluates unblocked pure helpers/types into the sandboxed macro environment.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeMacPrepWave(forms any, blocked any, menv any, mmap any) (any, any) {
	if (forms == nil) {
		return menv, mmap
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if alEqual(hn, "defmacro") {
				mname := stringDowncase(alStr(alHead(alTail(f))))
				rawBody := alTail(alTail(alTail(f)))
				body0 := func() any { if (alTail(rawBody) == nil) { return alHead(rawBody) }; return alCons(alSym("progn"), rawBody) }()
				mlex := xaeMacBindPs(nth(2, f), map[any]any{})
				if alTruthy(xaeMacUsesCode([]any{alCons(body0, mlex)}, blocked)) {
					return xaeMacPrepWave(alTail(forms), blocked, menv, mmap)
				} else {
					_nx := xaeMacChkNoXam([]any{f})
					ps := xaeMacParseParams(nth(2, f), map[any]any{}, nil, mname)
					body1 := xaeMacRwGs(body0, nil, 0)
					return xaeMacPrepWave(
						alTail(forms),
						blocked,
						menv,
						alPut(mmap, mname, []any{mname, alHead(ps), alTail(ps), body1, xaeMacMgIds([]any{body0}, nil)}),
					)
				}
			} else if (alEqual(hn, "def") ||
				alEqual(hn, "defun") ||
				alEqual(hn, "def-") ||
				alEqual(hn, "defun-local")) {
				fnm := func() any { if pairp(alTail(f)) { return xaeDefHdrName(alHead(alTail(f))) }; return nil }()
				nm := func() any { if (!(fnm == nil)) { return stringDowncase(alStr(fnm)) }; return "" }()
				if (alTruthy(xaeMacXamPfxP(nm)) ||
					alTruthy(xaeMacDefHasCapP(f)) ||
					(pairp(alTail(alTail(f))) &&
						pairp(alTail(alTail(alTail(f)))) &&
						alTruthy(xaeMacUsesCode(
							xaeMacPushLex(alTail(alTail(alTail(f))), xaeMacBindPs(nth(2, f), map[any]any{}), nil),
							blocked,
						)))) {
					return xaeMacPrepWave(alTail(forms), blocked, menv, mmap)
				} else {
					return xaeMacPrepWave(alTail(forms), blocked, xaeMacTryEval(f, menv), mmap)
				}
			} else if (alEqual(hn, "struct") ||
				alEqual(hn, "defstruct") ||
				alEqual(hn, "data") ||
				alEqual(hn, "type")) {
				if alTruthy(xaeMacUsesCode([]any{alCons(f, map[any]any{})}, blocked)) {
					return xaeMacPrepWave(alTail(forms), blocked, menv, mmap)
				} else {
					return xaeMacPrepWave(alTail(forms), blocked, xaeMacTryEval(f, menv), mmap)
				}
			} else {
				return xaeMacPrepWave(alTail(forms), blocked, menv, mmap)
			}
		} else {
			return xaeMacPrepWave(alTail(forms), blocked, menv, mmap)
		}
	}
}

// Rejects programs that define the same symbol as both a function and a defmacro.
func xaeMacChkFnClash(forms any, mset any) any {
	if (!pairp(forms)) {
		return true
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			pairp(alTail(f)) &&
			(!(xaeDefHdrName(alHead(alTail(f))) == nil))) {
			hn := stringDowncase(alStr(alHead(f)))
			nm := stringDowncase(alStr(xaeDefHdrName(alHead(alTail(f)))))
			if ((alEqual(hn, "def") ||
					alEqual(hn, "defun") ||
					alEqual(hn, "def-") ||
					alEqual(hn, "defun-local")) &&
				alHas(mset, nm)) {
				return xaeRaise(alCat("Name defined as both a function and a macro: ", nm))
			} else {
				return xaeMacChkFnClash(alTail(forms), mset)
			}
		} else {
			return xaeMacChkFnClash(alTail(forms), mset)
		}
	}
}

// Iterates multi-wave macro expansion (up to 16 meta-passes) until no defmacro forms remain or a cycle is detected.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeMacRunWaves(forms any, startId any, passNum any) any {
	if (!alTruthy(xaeHasDefmacroP(forms))) {
		return forms
	} else if (passNum >= 16) {
		return xaeRaise("Macro expansion meta-pass limit exceeded (max 16)")
	} else {
		allMset := xaeMacCollectSet(forms, map[any]any{})
		_clash := xaeMacChkFnClash(forms, allMset)
		blocked := xaeMacBlockedClosure(forms, allMset)
		menv0 := xaeMakePureEnv()
		menv1 := xaeGenvWithStructs(menv0, xaePrescanTypeDeclsSoft(forms, xaeGenvStructs(menv0)))
		menv, mmap := xaeMacPrepWave(forms, blocked, menv1, map[any]any{})
		if (alLen(mmap) == 0) {
			return xaeRaise("Macro dependency cycle: no defmacro can expand without another active defmacro")
		} else {
			nforms, nid, _tot := xaeMacExpTopLoop(
	forms,
	mmap,
	startId,
	alCons(0, xaeMacMgCollect([]any{forms}, map[any]any{})),
	menv,
	nil,
)
			return xaeMacRunWaves(nforms, nid, alWrap((passNum + 1)))
		}
	}
}

// Pre-macro privacy audit checking that no form (including defmacro bodies) references another module's private symbols.
func xaeModChkAllPrivsPre(forms any, privmap any) any {
	if ((alLen(privmap) == 0) || (forms == nil)) {
		return true
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if (alEqual(hn, "__xa_mod_top") &&
				pairp(alTail(f)) &&
				pairp(alTail(alTail(f))) &&
				(alTail(alTail(alTail(f))) == nil)) {
				xaeModChkPrivStk([]any{nth(2, f)}, privmap, alHead(alTail(f)))
				return xaeModChkAllPrivsPre(alTail(forms), privmap)
			} else if ((alEqual(hn, "def") ||
					alEqual(hn, "defun") ||
					alEqual(hn, "def-") ||
					alEqual(hn, "defun-local") ||
					alEqual(hn, "defmacro")) &&
				pairp(alTail(f)) &&
				(!(xaeDefHdrName(alHead(alTail(f))) == nil))) {
				xaeModChkPrivStk(
					alTail(alTail(f)),
					privmap,
					xaeModPrivOfFn(alStr(xaeDefHdrName(alHead(alTail(f))))),
				)
				return xaeModChkAllPrivsPre(alTail(forms), privmap)
			} else if (alEqual(hn, "type") && pairp(alTail(f)) && (!(xaeDefHdrName(alHead(alTail(f))) == nil))) {
				xaeModChkPrivStk(
					alTail(alTail(f)),
					privmap,
					xaeModPrivOfFn(alStr(xaeDefHdrName(alHead(alTail(f))))),
				)
				return xaeModChkAllPrivsPre(alTail(forms), privmap)
			} else if (alEqual(hn, "struct") || alEqual(hn, "defstruct") || alEqual(hn, "data")) {
				return xaeModChkAllPrivsPre(alTail(forms), privmap)
			} else {
				xaeModChkPrivStk([]any{f}, privmap, nil)
				return xaeModChkAllPrivsPre(alTail(forms), privmap)
			}
		} else {
			xaeModChkPrivStk([]any{f}, privmap, nil)
			return xaeModChkAllPrivsPre(alTail(forms), privmap)
		}
	}
}

// Normalize f64 literals in code position -> (quote <f64>) before macro expansion
// (matching the compiler's xa-norm-vec-lits AST view while keeping vecp as vecp).
// Iteratively scans an AST to check whether any f64 literal is present before running normalization.
func xaeNflHasF64(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		x := alHead(stk)
		if pairp(x) {
			return xaeNflHasF64(alCons(alHead(x), alCons(alTail(x), alTail(stk))))
		} else if vecp(x) {
			return xaeNflHasF64(xaePushVecWork(x, alWrap((alLen(x) - 1)), alTail(stk)))
		} else if f64p(x) {
			return true
		} else {
			return xaeNflHasF64(alTail(stk))
		}
	}
}

// Pushes vector elements in index order paired with their normalization mode onto the iterative f64-literal stack.
func xaeNflPushVecElems(v any, i any, mode any, acc any) any {
	if (i < 0) {
		return acc
	} else {
		return xaeNflPushVecElems(v, alWrap((i - 1)), mode, alCons(alCons(mode, alAt(v, i)), acc))
	}
}

// Collects pair-chain elements in reverse order for iterative f64-literal AST traversal.
func xaeNflRevKids(x any, acc any) any {
	if pairp(x) {
		return xaeNflRevKids(alTail(x), alCons(alHead(x), acc))
	} else {
		return acc
	}
}

// Pushes reversed list children onto the f64-literal normalization stack with distinct modes for positions 0, 1, and >=2.
func xaeNflPk3(rev any, i any, ma any, mb any, mc any, stk any) any {
	if (rev == nil) {
		return stk
	} else {
		return xaeNflPk3(
			alTail(rev),
			alWrap((i - 1)),
			ma,
			mb,
			mc,
			alCons(alCons(func() any {
				if (i == 0) {
					return ma
				} else if (i == 1) {
					return mb
				} else {
					return mc
				}
			}(), alHead(rev)), stk),
		)
	}
}

// Counts cons cells along the spine of a possibly improper list for iterative f64-literal reconstruction.
func xaeNflListLen(x any, n any) any {
	if pairp(x) {
		return xaeNflListLen(alTail(x), alWrap((n + 1)))
	} else {
		return n
	}
}

// Returns the terminating tail (nil or dotted cdr) of a pair chain for f64-literal reconstruction.
func xaeNflListTail(x any) any {
	if pairp(x) {
		return xaeNflListTail(alTail(x))
	} else {
		return x
	}
}

// Pops n reconstructed child values from a value stack onto a target tail (list or dotted atom).
func xaeNflPopN(n int64, vals []any, acc any) AlPair {
	if (n == 0) {
		return alCons(acc, vals)
	} else {
		return xaeNflPopN(alWrap((n - 1)), alTail(vals), alCons(alHead(vals), acc))
	}
}

// Wraps an f64 literal as (quote x) in code position, leaves it bare in quoted data, and rejects it as a case key.
func xaeNflF64Atom(kind any, x any) any {
	if (kind == 4) {
		return x
	} else if (kind == 6) {
		return xaeRaise("Float literal not allowed as a case key (case keys are symbols, integers and strings; compare floats with f64= in an if)")
	} else {
		return []any{alSym("quote"), x}
	}
}

// Keeps case-key rejection mode inside vectors while treating all other vector contents as quoted data.
func xaeNflVecMode(kind any) any {
	if (kind == 6) {
		return kind
	} else {
		return 4
	}
}

// Selects child traversal modes (code, quoted data, case clause, case key) based on parent mode and head symbol.
func xaeNflModes(kind any, hn any) any {
	if (kind == 4) {
		return []any{4, 4, 4}
	} else if (kind == 6) {
		return []any{6, 6, 6}
	} else if (kind == 5) {
		return []any{6, 1, 1}
	} else if alEqual(hn, "quote") {
		return []any{1, 4, 4}
	} else if alEqual(hn, "case") {
		return []any{1, 1, 5}
	} else if alEqual(hn, "__xa_vec_lit") {
		return []any{4, 4, 4}
	} else {
		return []any{1, 1, 1}
	}
}

// Expands a pair node into child work items and a reconstruction frame on the iterative f64-literal normalizer stack.
func xaeNflVisitPair(kind any, x any, stk any, vals any) any {
	n := xaeNflListLen(x, 0)
	tl := xaeNflListTail(x)
	hn := func() any { if symbolp(alHead(x)) { return stringDowncase(alStr(alHead(x))) }; return "" }()
	md := xaeNflModes(kind, hn)
	stk1 := func() any { if ((!(tl == nil)) && ((kind == 4) || ((kind == 6) && f64p(tl)))) { return alCons(alCons(nth(2, md), tl), alCons(alCons(7, n), stk)) }; return alCons(alCons(2, alCons(n, tl)), stk) }()
	return xaeNflLoop(
		xaeNflPk3(xaeNflRevKids(x, nil), alWrap((n - 1)), alHead(md), nth(1, md), nth(2, md), stk1),
		vals,
	)
}

// Dispatches a single node (pair, vector, f64, or other atom) during iterative f64-literal normalization.
func xaeNflVisit(kind any, x any, stk any, vals any) any {
	if pairp(x) {
		return xaeNflVisitPair(kind, x, stk, vals)
	} else if vecp(x) {
		n := alLen(x)
		return xaeNflLoop(
			xaeNflPushVecElems(x, alWrap((n - 1)), xaeNflVecMode(kind), alCons(alCons(3, n), stk)),
			vals,
		)
	} else if f64p(x) {
		return xaeNflLoop(stk, alCons(xaeNflF64Atom(kind, x), vals))
	} else {
		return xaeNflLoop(stk, alCons(x, vals))
	}
}

// Iterative stack machine normalizing code-position f64 literals to (quote <f64>) and rejecting float case keys.
func xaeNflLoop(stk any, vals any) any {
	if (stk == nil) {
		return alHead(vals)
	} else {
		fr := alHead(stk)
		kind := alHead(fr)
		x := alTail(fr)
		if (kind == 2) {
			pr := xaeNflPopN(alHead(x), vals, alTail(x))
			return xaeNflLoop(alTail(stk), alCons(alHead(pr), alTail(pr)))
		} else if (kind == 3) {
			pr := xaeNflPopN(x, vals, nil)
			return xaeNflLoop(alTail(stk), alCons(alApply(vec, alHead(pr)), alTail(pr)))
		} else if (kind == 7) {
			pr := xaeNflPopN(x, alTail(vals), alHead(vals))
			return xaeNflLoop(alTail(stk), alCons(alHead(pr), alTail(pr)))
		} else {
			return xaeNflVisit(kind, x, alTail(stk), vals)
		}
	}
}

// Fast-path entry normalizing code-position f64 literals only when the program actually contains an f64 value.
func xaeNormF64Lits(forms any) any {
	if alTruthy(xaeNflHasF64([]any{forms})) {
		return xaeNflLoop([]any{alCons(1, forms)}, nil)
	} else {
		return forms
	}
}

// macro-time helper copies only serve the macro expansion: drop them from the expanded program
func xaeMhCopyFormP(f any) any {
	fnm := func() any { if (pairp(f) && symbolp(alHead(f)) && pairp(alTail(f))) { return xaeDefHdrName(alHead(alTail(f))) }; return nil }()
	return alAnd(
		(!(fnm == nil)),
		func() any {
			return alAnd(
				func() any {
					hn := stringDowncase(alStr(alHead(f)))
					return (alEqual(hn, "def") ||
						alEqual(hn, "defun") ||
						alEqual(hn, "def-") ||
						alEqual(hn, "defun-local"))
				}(),
				func() any {
					return (stringFind(stringDowncase(alStr(fnm)), "/__xa_mh_", 0) >= 0)
				},
			)
		},
	)
}

// Strips temporary /__xa_mh_* macro-time helper copies out of the form list after macro expansion completes.
func xaeMhStripLoop(forms any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else if alTruthy(xaeMhCopyFormP(alHead(forms))) {
		return xaeMhStripLoop(alTail(forms), acc)
	} else {
		return xaeMhStripLoop(alTail(forms), alCons(alHead(forms), acc))
	}
}

// Full program pipeline: normalize f64 lits, prevalidate, expand modules & macros, enforce privacy, prescan types, and eval.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeEvalProgram(forms0 any, genv any) any {
	forms := xaeNormF64Lits(forms0)
	_nxam := func() any { if alTruthy(xaeHasDefmacroP(forms)) { return xaeMacChkNoXam(forms) }; return true }()
	hasmac := xaeHasDefmacroP(forms)
	_pv0 := func() any { if alTruthy(hasmac) { return xaePviForms(forms) }; return xaePrevalidate(forms) }()
	hasm := xaeModHasFormsP(forms)
	mpr := func() any { if alTruthy(hasm) { return xaeExpandModulesWithPrivs(forms) }; return alCons(forms, map[any]any{}) }()
	expanded0 := alHead(mpr)
	privmap := alTail(mpr)
	_pchk0 := func() any { if alTruthy(hasm) { return xaeModChkAllPrivsPre(expanded0, privmap) }; return true }()
	expanded1 := func() any { if alTruthy(xaeHasDefmacroP(expanded0)) { return xaeMacRunWaves(expanded0, (xaeMacMaxMg([]any{expanded0}, 0) + 1), 0) }; return expanded0 }()
	expanded := func() any { if alTruthy(hasm) { return xaeModEnforcePrivsLoop(xaeMhStripLoop(expanded1, nil), privmap, nil) }; return expanded1 }()
	_pv1 := func() any { if alTruthy(hasmac) { return xaePrevalidate(expanded) }; return true }()
	smap1 := xaePrescanTypeDeclsLoop(expanded, xaeGenvStructs(genv))
	_tchk := xaeValidateTopTypes(expanded, smap1)
	g1 := xaeGenvWithStructs(genv, smap1)
	return xaeEvalFormsLoop(expanded, g1, nil)
}

// Builtin handler for xa-jit-call evaluating forms in a fresh isolated env and invoking only a newly defined user closure.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeBXaJitCall(args any, genv any) any {
	xaeArity3(args, "xa-jit-call")
	forms := alHead(args)
	fnName := xaeExpectStr(alHead(alTail(args)), "xa-jit-call")
	callArgs := nth(2, args)
	xaeCheckProperList(forms, "xa-jit-call")
	xaeCheckProperList(callArgs, "xa-jit-call")
	jitEnv0 := xaeGenvWithNestTry(
		xaeGenvWithTryDepth(xaeMakeEnv(), xaeGenvTryDepth(genv)),
		xaeGenvNestTry(genv),
	)
	fnSym := alSym(fnName)
	bm0 := xaeGenvBindings(jitEnv0)
	preVal := alMapGetOr(bm0, fnSym, xaeOkSentinel)
	_res, jitEnv1 := xaeEvalProgram(forms, jitEnv0)
	bm1 := xaeGenvBindings(jitEnv1)
	if (!(alHas(bm1, fnSym))) {
		return xaeRaise(alCat("Unknown user function in xa-jit-call: ", fnName))
	} else {
		fn := alGet(bm1, fnSym)
		if (alEq(fn, preVal) ||
			(!alTruthy(functionp(fn))) ||
			(!(alEq(alAt(fn(), 0), alSym("xae-clo")) || alEq(alAt(fn(), 0), alSym("xae-raw-ctor"))))) {
			return xaeRaise(alCat("Unknown user function in xa-jit-call: ", fnName))
		} else {
			cres, _jitEnv2 := xaeApplyTail(fn, callArgs, jitEnv1)
			return xaeSingle(cres)
		}
	}
}

func init() {
	xaeDefBCap(xaeBSysArgv, "sys-argv", Bangio, sysArgv)
}

func init() {
	xaeDefBCap(xaeBSysStat, "sys-stat", BangfsRo, sysStat, str)
}

func init() {
	xaeDefBCap(xaeBSysLstat, "sys-lstat", BangfsRo, sysLstat, str)
}

func init() {
	xaeDefBCap(xaeBSysReadlink, "sys-readlink", BangfsRo, sysReadlink, str)
}

func init() {
	xaeDefBCap(xaeBSysGetcwd, "sys-getcwd", BangfsRo, sysGetcwd)
}

func init() {
	xaeDefBCap(xaeBSysMkdir, "sys-mkdir", Bangfs, sysMkdir, str)
}

func init() {
	xaeDefBCap(xaeBSysRename, "sys-rename", Bangfs, sysRename, str, str)
}

func init() {
	xaeDefBCap(xaeBSysUnlink, "sys-unlink", Bangfs, sysUnlink, str)
}

func init() {
	xaeDefBCap(xaeBSysTimeNs, "sys-time-ns", Bangio, sysTimeNs)
}

func init() {
	xaeDefBCap(xaeBSysReaddir, "sys-readdir", BangfsRo, sysReaddir, str)
}

// Builtin handler for sys-exec validating a non-empty string argv list and string stdin before executing.
// !caps: !exec
func xaeBSysExec(args any, genv any) any {
	xaeArity2(args, "sys-exec")
	argv := alHead(args)
	stdinS := xaeExpectStr(alHead(alTail(args)), "sys-exec")
	if (!pairp(argv)) {
		return xaeRaise("sys-exec expects non-empty argv list")
	} else {
		xaeCheckStrList(argv, "sys-exec")
		return sysExec(argv, stdinS)
	}
}

// Builtin handler for proc-spawn delegating argv validation to the host runtime so every error message (Expected pair,
// Expected string, NUL byte, >256 args) is byte-identical to the compiled backends.
// !caps: !exec
func xaeBProcSpawn(args any, genv any) any {
	return procSpawn(xaeArity1(args, "proc-spawn"))
}

// Builtin handler for proc-write delegating to the host runtime, which validates the handle before the data argument
// exactly like the compiled backends (binary-safe string write, or nil to close the child's stdin).
// !caps: !exec
func xaeBProcWrite(args any, genv any) any {
	xaeArity2(args, "proc-write")
	return procWrite(alHead(args), alHead(alTail(args)))
}

// Builtin handler for proc-read-line reading one dynamic newline-delimited line from child stdout.
// !caps: !exec
func xaeBProcReadLine(args any, genv any) any {
	h := xaeArity1(args, "proc-read-line")
	return procReadLine(h)
}

// Builtin handler for proc-wait closing stdin, draining stdout to EOF, reaping the child, and returning normalized exit status.
// !caps: !exec
func xaeBProcWait(args any, genv any) any {
	h := xaeArity1(args, "proc-wait")
	return procWait(h)
}

// Sequentially evaluates pmap over a proper list under the non-tail task barrier, preserving compiled error parity.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaePmapLoop(fn any, xs any, genv any, acc any) any {
	if (xs == nil) {
		return alValues(reverse(acc), genv)
	} else if pairp(xs) {
		v, ng := xaeApplyTaskNt(fn, []any{alHead(xs)}, genv)
		return xaePmapLoop(fn, alTail(xs), ng, alCons(v, acc))
	} else {
		return xaeRaise("pmap expects proper list")
	}
}

// Builtin handler for pmap validating a callable function (excluding futures) and mapping over a proper list.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeBPmap(args any, genv any) any {
	xaeArity2(args, "pmap")
	fn := alHead(args)
	xs := alHead(alTail(args))
	if ((!alTruthy(functionp(fn))) || alTruthy(xaeFuturep(fn))) {
		return xaeRaise("Not callable")
	} else {
		return xaePmapLoop(fn, xs, genv, nil)
	}
}

// Builtin handler for force evaluating a future thunk under the task barrier and memoizing the result by future id.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeBForce(args any, genv any) (any, any) {
	f := xaeArity1(args, "force")
	if alTruthy(xaeFuturep(f)) {
		desc := f()
		thunk := alAt(desc, 1)
		fid := alVecGetOr(desc, 2, -1)
		fc := xaeGenvFcache(genv)
		cmap := alTail(fc)
		if ((fid >= 0) && alHas(cmap, fid)) {
			return alGet(cmap, fid), genv
		} else {
			v, ng := xaeApplyTask(thunk, nil, genv)
			sv := xaeSingle(v)
			fc2 := xaeGenvFcache(ng)
			ng2 := func() any { if (fid >= 0) { return xaeGenvWithFcache(ng, alCons(alHead(fc2), alPut(alTail(fc2), fid, sv))) }; return ng }()
			return sv, ng2
		}
	} else {
		return xaeRaise(alCat("force expects future, got ", xaeFormatSexp(f)))
	}
}

func init() {
	xaeDefB(xaeBFuturep, "futurep", xaeFuturep, any)
}

// Maps a callable across vector elements under the task barrier, returning a new immutable vector.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaePmapVecLoop(fn any, v any, i any, n any, genv any, acc any) (any, any) {
	if (i >= n) {
		return alApply(vec, reverse(acc)), genv
	} else {
		val, ng := xaeApplyTask(fn, []any{alAt(v, i)}, genv)
		return xaePmapVecLoop(fn, v, alWrap((i + 1)), n, ng, alCons(xaeSingle(val), acc))
	}
}

// Builtin handler for pmap-vec validating callable and boxed-vector arguments (rejecting raw structs for AOT parity) before task-isolated mapping.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeBPmapVec(args any, genv any) any {
	xaeArity2(args, "pmap-vec")
	fn := alHead(args)
	v := alHead(alTail(args))
	if ((!alTruthy(functionp(fn))) || alTruthy(xaeFuturep(fn))) {
		return xaeRaise("Not callable")
	} else if ((!vecp(v)) || alTruthy(xaeRawStructP(v))) {
		return xaeRaise("Runtime type error")
	} else {
		return xaePmapVecLoop(fn, v, 0, alLen(v), genv, nil)
	}
}

// Evaluates one pfold element by applying fn then combine under the task barrier.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaePfoldStep(fn any, combine any, el any, acc any, genv any) (any, any) {
	mapped, ng1 := xaeApplyTask(fn, []any{el}, genv)
	nacc, ng2 := xaeApplyTask(combine, []any{acc, xaeSingle(mapped)}, ng1)
	return xaeSingle(nacc), ng2
}

// Folds a proper list left-to-right with xae-pfold-step under the task barrier.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaePfoldListLoop(fn any, combine any, xs any, acc any, genv any) any {
	if (xs == nil) {
		return alValues(acc, genv)
	} else if pairp(xs) {
		nacc, ng := xaePfoldStep(fn, combine, alHead(xs), acc, genv)
		return xaePfoldListLoop(fn, combine, alTail(xs), nacc, ng)
	} else {
		return xaeRaise("pfold expects proper list")
	}
}

// Reads element i from a generic or packed typed vector (vec, i64, f64, f32, i32, u8) for pfold.
func xaePfoldElem(coll any, kind any, i any) any {
	__xar_case_k := kind
	switch __xar_case_k {
	case alSym("vec"):
		return alAt(coll, i)
	case alSym("i64"):
		return alVecRef(coll, i)
	case alSym("f64"):
		return alVecRef(coll, i)
	case alSym("f32"):
		return alVecRef(coll, i)
	case alSym("i32"):
		return alVecRef(coll, i)
	default:
		return alVecRef(coll, i)
	}
}

// Folds a contiguous chunk [i, n) of an indexed collection using xae-pfold-step.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaePfoldIdxLoop(fn any, combine any, coll any, kind any, i any, n any, acc any, genv any) (any, any) {
	if (i >= n) {
		return acc, genv
	} else {
		nacc, ng := xaePfoldStep(fn, combine, xaePfoldElem(coll, kind, i), acc, genv)
		return xaePfoldIdxLoop(fn, combine, coll, kind, alWrap((i + 1)), n, nacc, ng)
	}
}

// Computes the chunk count floor(n/32) clamped to [1, 4096], matching the compiled runtime's pfold reduction tree.
func xaePfoldK(n any) any {
	k := alDiv(n, 32)
	if (k < 1) {
		return 1
	} else if (k > 4096) {
		return 4096
	} else {
		return k
	}
}

// Reduces chunks independently from init and merges chunk totals with combine to mirror compiled pfold associativity.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaePfoldChunks(fn any, combine any, init any, coll any, kind any, n any, k any, j any, lo any, total any, genv any) (any, any) {
	if (j >= k) {
		return total, genv
	} else {
		hi := alDiv(((j + 1) * n), k)
		r, g1 := xaePfoldIdxLoop(fn, combine, coll, kind, lo, hi, init, genv)
		if (j == 0) {
			return xaePfoldChunks(fn, combine, init, coll, kind, n, k, (j + 1), hi, r, g1)
		} else {
			nt, g2 := xaeApplyTask(combine, []any{total, xaeSingle(r)}, g1)
			return xaePfoldChunks(fn, combine, init, coll, kind, n, k, (j + 1), hi, xaeSingle(nt), g2)
		}
	}
}

// Dispatches chunked pfold reduction over an indexed collection, returning init directly when empty.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaePfoldRun(fn any, combine any, init any, coll any, kind any, n any, genv any) (any, any) {
	if (n <= 0) {
		return init, genv
	} else {
		return xaePfoldChunks(fn, combine, init, coll, kind, n, xaePfoldK(n), 0, 0, nil, genv)
	}
}

// Builtin handler for pfold validating callables and dispatching across vec, packed vectors, and proper lists.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeBPfold(args any, genv any) any {
	xaeArity4(args, "pfold")
	fn := alHead(args)
	combine := alHead(alTail(args))
	init := nth(2, args)
	coll := nth(3, args)
	if ((!alTruthy(functionp(fn))) || alTruthy(xaeFuturep(fn))) {
		return xaeRaise("Not callable")
	} else if ((!alTruthy(functionp(combine))) || alTruthy(xaeFuturep(combine))) {
		return xaeRaise("Not callable")
	} else if alTruthy(xaeRawStructP(coll)) {
		return xaeRaise("Runtime type error")
	} else if vecp(coll) {
		return xaePfoldRun(fn, combine, init, coll, alSym("vec"), alLen(coll), genv)
	} else if i64Vecp(coll) {
		return xaePfoldRun(fn, combine, init, coll, alSym("i64"), alLen(coll), genv)
	} else if f32Vecp(coll) {
		return xaePfoldRun(fn, combine, init, coll, alSym("f32"), alLen(coll), genv)
	} else if i32Vecp(coll) {
		return xaePfoldRun(fn, combine, init, coll, alSym("i32"), alLen(coll), genv)
	} else if u8Vecp(coll) {
		return xaePfoldRun(fn, combine, init, coll, alSym("u8"), alLen(coll), genv)
	} else if f64Vecp(coll) {
		return xaePfoldRun(fn, combine, init, coll, alSym("f64"), alLen(coll), genv)
	} else if ((coll == nil) || pairp(coll)) {
		xaeCheckProperList(coll, "pfold")
		return xaePfoldRun(fn, combine, init, alApply(vec, coll), alSym("vec"), alLen(coll), genv)
	} else {
		return xaeRaise(alCat("pfold expects vec, packed vec, or proper list, got ", xaeFormatSexp(coll)))
	}
}

// Scan only after native-style fixnum checks (scanner positions are clamped, not bounds-checked).
func xaeBByteScan(args any, name any, op any) any {
	xaeArity2(args, name)
	s := xaeExpectStr(alHead(args), name)
	i := alHead(alTail(args))
	if (numberp(i) && alTruthy(xaeFix61p(i))) {
		return op(s, i)
	} else {
		return xaeRaise("Index out of bounds")
	}
}

// Dispatch the ASCII-whitespace scanner with native offset errors.
func xaeBBytesSkipWs(args any, genv any) any {
	return xaeBByteScan(args, "bytes-skip-ws", bytesSkipWs)
}

// Dispatch the atom-delimiter scanner with native offset errors.
func xaeBBytesScanAtom(args any, genv any) any {
	return xaeBByteScan(args, "bytes-scan-atom", bytesScanAtom)
}

// Check both fixnum arguments before searching; a valid fixnum needle is masked to a byte.
func xaeBBytesFindByte(args any, genv any) any {
	xaeArity3(args, "bytes-find-byte")
	s := xaeExpectStr(alHead(args), "bytes-find-byte")
	i := alHead(alTail(args))
	b := nth(2, args)
	if (numberp(i) && alTruthy(xaeFix61p(i)) && numberp(b) && alTruthy(xaeFix61p(b))) {
		return bytesFindByte(s, i, b)
	} else {
		return xaeRaise("Index out of bounds")
	}
}

func init() {
	xaeDefBBytesAt(xaeBBytesI64At, "bytes-i64-at", 8, bytesI64At)
}

// Builtin handler for slice validating string/slice bounds (0 <= start <= end <= len) before creating a sub-slice.
func xaeBSlice(args any, genv any) any {
	xaeArity3(args, "slice")
	src := alHead(args)
	n := func() any {
		if stringp(src) {
			return alLen(src)
		} else if alTruthy(slicep(src)) {
			return alLen(src)
		} else {
			return xaeRaise("Expected string")
		}
	}()
	st := xaeExpectInt(alHead(alTail(args)), "slice")
	en := xaeExpectInt(nth(2, args), "slice")
	if ((st < 0) || (st > en) || (en > n)) {
		return xaeRaise("Index out of bounds")
	} else {
		return alSub(src, st, en)
	}
}

func init() {
	xaeDefB(xaeBSlicep, "slicep", slicep, any)
}

func init() {
	xaeDefB(xaeBSliceLen, "slice-len", len, slice)
}

func init() {
	xaeDefBRef(xaeBSliceRef, "slice-ref", slice, int, len, at)
}

func init() {
	xaeDefB(xaeBSliceToString, "slice-to-string", str, slice)
}

func init() {
	xaeDefB(xaeBSliceToSymbol, "slice-to-symbol", sym, slice)
}

// Builtin handler for slice-eq comparing byte contents of any combination of strings and slices.
func xaeBSliceEq(args any, genv any) any {
	xaeArity2(args, "slice-eq")
	a := alHead(args)
	b := alHead(alTail(args))
	if ((stringp(a) || alTruthy(slicep(a))) && (stringp(b) || alTruthy(slicep(b)))) {
		return sliceEq(a, b)
	} else {
		return xaeRaise("Expected string")
	}
}

// Validates that a value is a proper list of cons pairs for map-from-pairs.
func xaeCheckAlist(xs any, who any) any {
	if (xs == nil) {
		return true
	} else if (pairp(xs) && pairp(alHead(xs))) {
		return xaeCheckAlist(alTail(xs), who)
	} else {
		return xaeRaise(alCat(who, ": expected proper list of pairs"))
	}
}

// Inserts key-value pairs from a validated alist into acc with raw-struct key equivalence.
func xaeMapFromPairsLoop(ps any, acc map[any]any) map[any]any {
	if (ps == nil) {
		return acc
	} else {
		p := alHead(ps)
		return xaeMapFromPairsLoop(alTail(ps), xaeMapPutEq(acc, alHead(p), alTail(p)))
	}
}

// Builtin handler for map-from-pairs returning an empty map for non-list inputs and validating alists otherwise.
func xaeBMapFromPairs(args any, genv any) any {
	ps := xaeArity1(args, "map-from-pairs")
	if ((ps == nil) || pairp(ps)) {
		xaeCheckAlist(ps, "map-from-pairs")
		return xaeMapFromPairsLoop(ps, map[any]any{})
	} else {
		return map[any]any{}
	}
}

// Merges entries of map b over map a with raw-struct key equivalence.
func xaeMapMergeLoop(b map[any]any, ks []any, acc map[any]any) map[any]any {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		return xaeMapMergeLoop(b, alTail(ks), xaeMapPutEq(acc, k, alGet(b, k)))
	}
}

// Builtin handler for map-merge overlaying b's keys onto a with raw-struct key equivalence.
func xaeBMapMerge(args any, genv any) any {
	xaeArity2(args, "map-merge")
	a := xaeExpectMap(alHead(args), "map-merge")
	b := xaeExpectMap(alHead(alTail(args)), "map-merge")
	return xaeMapMergeLoop(b, mapKeys(b), a)
}

// Validates a proper list of f64 or integer values for f64-vec-from-list.
func xaeCheckF64numList(xs any, who any) any {
	if (xs == nil) {
		return true
	} else if pairp(xs) {
		xaeExpectF64num(alHead(xs), who)
		return xaeCheckF64numList(alTail(xs), who)
	} else {
		return xaeRaise("Expected pair")
	}
}

// Validates that a builtin argument is a packed f64-vec.
func xaeExpectF64vec(v any, name any) any {
	if f64Vecp(v) {
		return v
	} else {
		return xaeRaise(alCat("f64-vec operation expects an f64-vec, got ", xaeTypeName(v)))
	}
}

func init() {
	xaeDefB(xaeBF64Vecp, "f64-vecp", f64Vecp, any)
}

// Builtin handler for f64-vec-from-list checking numeric list elements before constructing a packed f64-vec.
func xaeBF64VecFromList(args any, genv any) any {
	xs := xaeArity1(args, "f64-vec-from-list")
	xaeCheckF64numList(xs, "f64-vec-from-list")
	return alVecFromList(xs)
}

func init() {
	xaeDefB(xaeBF64VecLen, "f64-vec-len", f64VecLen, f64vec)
}

func init() {
	xaeDefBRef(xaeBF64VecRef, "f64-vec-ref", f64vec, idx, f64VecLen, f64VecRef)
}

func init() {
	xaeDefBSet(xaeBF64VecSet, "f64-vec-set", f64vec, f64numF64, f64VecLen, f64VecSet)
}

func init() {
	xaeDefBVeclen2(xaeBF64VecDot, "f64-vec-dot", f64vec, f64VecLen, f64VecDot)
}

func init() {
	xaeDefBVeclen2(xaeBF64VecAdd, "f64-vec-add", f64vec, f64VecLen, f64VecAdd)
}

func init() {
	xaeDefBVeclen2(xaeBF64VecMul, "f64-vec-mul", f64vec, f64VecLen, f64VecMul)
}

func init() {
	xaeDefB(xaeBF64VecScale, "f64-vec-scale", f64VecScale, f64vec, f64_2)
}

func init() {
	xaeDefB(xaeBF64VecSum, "f64-vec-sum", f64VecSum, f64vec)
}

// Builtin handler for f64-vec-axpy verifying scalar f64 and matching vector lengths before computing a*x + y.
func xaeBF64VecAxpy(args any, genv any) any {
	xaeArity3(args, "f64-vec-axpy")
	a := xaeExpectF64(alHead(args), "f64-vec-axpy")
	x := xaeExpectF64vec(alHead(alTail(args)), "f64-vec-axpy")
	y := xaeExpectF64vec(alHead(alTail(alTail(args))), "f64-vec-axpy")
	if (!(alLen(x) == alLen(y))) {
		return xaeRaise("Index out of bounds")
	} else {
		return f64VecAxpy(a, x, y)
	}
}

// Validates that a builtin argument is a packed i64-vec.
func xaeExpectI64vec(v any, name any) any {
	if i64Vecp(v) {
		return v
	} else {
		return xaeRaise(alCat("i64-vec operation expects an i64-vec, got ", xaeTypeName(v)))
	}
}

// Checks a packed i64 lane before calling the native builtin, preserving its integer error.
func xaeExpectI64Elem(v any) any {
	if alTruthy(xaeFix64p(v)) {
		return v
	} else {
		return xaeRaise("Expected integer")
	}
}

// Validates a proper list of signed 64-bit integers for i64-vec-from-list.
func xaeCheckI64List(xs any) any {
	if (xs == nil) {
		return true
	} else if pairp(xs) {
		xaeExpectI64Elem(alHead(xs))
		return xaeCheckI64List(alTail(xs))
	} else {
		return xaeRaise("Expected pair")
	}
}

func init() {
	xaeDefB(xaeBI64Vecp, "i64-vecp", i64Vecp, any)
}

func init() {
	xaeDefB(xaeBI64VecLen, "i64-vec-len", i64VecLen, i64vec)
}

// Builtin handler for i64-vec-make enforcing size 0..33554432 and a signed 64-bit fill value.
func xaeBI64VecMake(args any, genv any) any {
	xaeArity2(args, "i64-vec-make")
	n := xaeExpectIdx(alHead(args), "i64-vec-make")
	if ((n < 0) || (n > 33554432)) {
		return xaeRaise("Vector size out of range (valid sizes are 0 to 33554432 elements)")
	} else {
		fill := xaeExpectI64Elem(alHead(alTail(args)))
		return i64VecMake(n, fill)
	}
}

// Builtin handler for i64-vec-from-list checking signed 64-bit elements before constructing a packed i64-vec.
func xaeBI64VecFromList(args any, genv any) any {
	xs := xaeArity1(args, "i64-vec-from-list")
	xaeCheckI64List(xs)
	return alVecFromList(xs)
}

func init() {
	xaeDefBRef(xaeBI64VecRef, "i64-vec-ref", i64vec, int, i64VecLen, i64VecRef)
}

// Builtin handler for i64-vec-set supporting negative fixnum indices and signed 64-bit elements.
func xaeBI64VecSet(args any, genv any) any {
	xaeArity3(args, "i64-vec-set")
	v := xaeExpectI64vec(alHead(args), "i64-vec-set")
	idx := xaeExpectIdx(alHead(alTail(args)), "i64-vec-set")
	n := alLen(v)
	ridx := func() any { if (idx < 0) { return (idx + n) }; return idx }()
	if ((ridx < 0) || (ridx >= n)) {
		return xaeRaise("Index out of bounds")
	} else {
		val := xaeExpectI64Elem(nth(2, args))
		return i64VecSet(v, ridx, val)
	}
}

func init() {
	xaeDefB(xaeBI64VecSum, "i64-vec-sum", i64VecSum, i64vec)
}

// Validates that a builtin argument is a packed f32-vec.
func xaeExpectF32vec(v any, name any) any {
	if f32Vecp(v) {
		return v
	} else {
		return xaeRaise(alCat("f32-vec operation expects an f32-vec, got ", xaeTypeName(v)))
	}
}

// Validates that a builtin argument is a packed i32-vec.
func xaeExpectI32vec(v any, name any) any {
	if i32Vecp(v) {
		return v
	} else {
		return xaeRaise(alCat("i32-vec operation expects an i32-vec, got ", xaeTypeName(v)))
	}
}

// Validates that a builtin argument is a packed u8-vec.
func xaeExpectU8vec(v any, name any) any {
	if u8Vecp(v) {
		return v
	} else {
		return xaeRaise(alCat("u8-vec operation expects a u8-vec, got ", xaeTypeName(v)))
	}
}

// Validates that a value is an integer within signed 32-bit range (-2^31..2^31-1).
func xaeExpectI32(v any, name any) any {
	n := xaeExpectInt(v, name)
	if ((n >= -2147483648) && (n <= 2147483647)) {
		return n
	} else {
		return xaeRaise("i32 element out of range (expected -2147483648..2147483647)")
	}
}

// Validates that a value is an integer within unsigned byte range (0..255).
func xaeExpectU8(v any, name any) any {
	n := xaeExpectInt(v, name)
	if ((n >= 0) && (n <= 255)) {
		return n
	} else {
		return xaeRaise("u8 element out of range (expected 0..255)")
	}
}

// Validates a proper list of i32 elements within the 134,217,724-element i32-vec cap.
func xaeCheckI32List(xs any, who any, cnt any) any {
	if (xs == nil) {
		return true
	} else if pairp(xs) {
		if (cnt >= 134217724) {
			return xaeRaise(alCat(who, ": list exceeds max i32-vec length"))
		} else {
			xaeExpectI32(alHead(xs), who)
			return xaeCheckI32List(alTail(xs), who, (cnt + 1))
		}
	} else {
		return xaeRaise("Expected pair")
	}
}

// Validates a proper list of u8 bytes within the 268,435,456-element u8-vec cap.
func xaeCheckU8List(xs any, who any, cnt any) any {
	if (xs == nil) {
		return true
	} else if pairp(xs) {
		if (cnt >= 268435456) {
			return xaeRaise(alCat(who, ": list exceeds max u8-vec length"))
		} else {
			xaeExpectU8(alHead(xs), who)
			return xaeCheckU8List(alTail(xs), who, (cnt + 1))
		}
	} else {
		return xaeRaise("Expected pair")
	}
}

// Validates a proper list of numeric f32 elements within the 134,217,724-element f32-vec cap.
func xaeCheckF32List(xs any, who any, cnt any) any {
	if (xs == nil) {
		return true
	} else if pairp(xs) {
		if (cnt >= 134217724) {
			return xaeRaise(alCat(who, ": list exceeds max f32-vec length"))
		} else {
			xaeExpectF64num(alHead(xs), who)
			return xaeCheckF32List(alTail(xs), who, (cnt + 1))
		}
	} else {
		return xaeRaise("Expected pair")
	}
}

func init() {
	xaeDefB(xaeBF32Vecp, "f32-vecp", f32Vecp, any)
}

func init() {
	xaeDefB(xaeBF32VecLen, "f32-vec-len", f32VecLen, f32vec)
}

// Builtin handler for f32-vec-make enforcing size 0..134217724 and numeric fill value.
func xaeBF32VecMake(args any, genv any) any {
	xaeArity2(args, "f32-vec-make")
	n := xaeExpectIdx(alHead(args), "f32-vec-make")
	if ((n < 0) || (n > 134217724)) {
		return xaeRaise("Vector size out of range (valid sizes are 0 to 134217724 elements)")
	} else {
		fill := xaeExpectF64num(alHead(alTail(args)), "f32-vec-make")
		return f32VecMake(n, fill)
	}
}

// Builtin handler for f32-vec-from-list checking list length and element types before building an f32-vec.
func xaeBF32VecFromList(args any, genv any) any {
	xs := xaeArity1(args, "f32-vec-from-list")
	xaeCheckF32List(xs, "f32-vec-from-list", 0)
	return alVecFromList(xs)
}

func init() {
	xaeDefBRef(xaeBF32VecRef, "f32-vec-ref", f32vec, int, f32VecLen, f32VecRef)
}

func init() {
	xaeDefBSet(xaeBF32VecSet, "f32-vec-set", f32vec, f64num, f32VecLen, f32VecSet)
}

func init() {
	xaeDefBVeclen2(xaeBF32VecDot, "f32-vec-dot", f32vec, f32VecLen, f32VecDot)
}

func init() {
	xaeDefBVeclen2(xaeBF32VecAdd, "f32-vec-add", f32vec, f32VecLen, f32VecAdd)
}

func init() {
	xaeDefB(xaeBF32VecScale, "f32-vec-scale", f32VecScale, f32vec, f64num)
}

func init() {
	xaeDefB(xaeBF32VecSum, "f32-vec-sum", f32VecSum, f32vec)
}

func init() {
	xaeDefB(xaeBI32Vecp, "i32-vecp", i32Vecp, any)
}

func init() {
	xaeDefB(xaeBI32VecLen, "i32-vec-len", i32VecLen, i32vec)
}

// Builtin handler for i32-vec-make enforcing size 0..134217724 and signed 32-bit fill value.
func xaeBI32VecMake(args any, genv any) any {
	xaeArity2(args, "i32-vec-make")
	n := xaeExpectIdx(alHead(args), "i32-vec-make")
	if ((n < 0) || (n > 134217724)) {
		return xaeRaise("Vector size out of range (valid sizes are 0 to 134217724 elements)")
	} else {
		fill := xaeExpectI32(alHead(alTail(args)), "i32-vec-make")
		return i32VecMake(n, fill)
	}
}

// Builtin handler for i32-vec-from-list checking list length and i32 element range before building an i32-vec.
func xaeBI32VecFromList(args any, genv any) any {
	xs := xaeArity1(args, "i32-vec-from-list")
	xaeCheckI32List(xs, "i32-vec-from-list", 0)
	return alVecFromList(xs)
}

func init() {
	xaeDefBRef(xaeBI32VecRef, "i32-vec-ref", i32vec, int, i32VecLen, i32VecRef)
}

func init() {
	xaeDefBSet(xaeBI32VecSet, "i32-vec-set", i32vec, i32, i32VecLen, i32VecSet)
}

func init() {
	xaeDefBVeclen2(xaeBI32VecAdd, "i32-vec-add", i32vec, i32VecLen, i32VecAdd)
}

// i32-vec-dot is exact (mathematical integer, BigInt when needed).
func xaeI32DotLoop(a any, b any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaeI32DotLoop(a, b, alWrap((i + 1)), n, (acc + (alVecRef(a, i) * alVecRef(b, i))))
	}
}

// Builtin handler for i32-vec-dot checking equal lengths and computing an exact arbitrary-precision dot product.
func xaeBI32VecDot(args any, genv any) any {
	xaeArity2(args, "i32-vec-dot")
	a := xaeExpectI32vec(alHead(args), "i32-vec-dot")
	b := xaeExpectI32vec(alHead(alTail(args)), "i32-vec-dot")
	if (!(alLen(a) == alLen(b))) {
		return xaeRaise("Index out of bounds")
	} else {
		return xaeI32DotLoop(a, b, 0, alLen(a), 0)
	}
}

func init() {
	xaeDefB(xaeBI32VecSum, "i32-vec-sum", i32VecSum, i32vec)
}

func init() {
	xaeDefB(xaeBU8Vecp, "u8-vecp", u8Vecp, any)
}

func init() {
	xaeDefB(xaeBU8VecLen, "u8-vec-len", u8VecLen, u8vec)
}

// Builtin handler for u8-vec-make enforcing size 0..268435456 and byte fill value in 0..255.
func xaeBU8VecMake(args any, genv any) any {
	xaeArity2(args, "u8-vec-make")
	n := xaeExpectIdx(alHead(args), "u8-vec-make")
	if ((n < 0) || (n > 268435456)) {
		return xaeRaise("Vector size out of range (valid sizes are 0 to 268435456 elements)")
	} else {
		fill := xaeExpectU8(alHead(alTail(args)), "u8-vec-make")
		return u8VecMake(n, fill)
	}
}

// Builtin handler for u8-vec-from-list checking list length and byte element range before building a u8-vec.
func xaeBU8VecFromList(args any, genv any) any {
	xs := xaeArity1(args, "u8-vec-from-list")
	xaeCheckU8List(xs, "u8-vec-from-list", 0)
	return alVecFromList(xs)
}

func init() {
	xaeDefBRef(xaeBU8VecRef, "u8-vec-ref", u8vec, int, u8VecLen, u8VecRef)
}

func init() {
	xaeDefBSet(xaeBU8VecSet, "u8-vec-set", u8vec, u8, u8VecLen, u8VecSet)
}

// Builtin handler for u8-vec-find checking target byte range and start offset in 0..len before scanning.
func xaeBU8VecFind(args any, genv any) any {
	xaeArity3(args, "u8-vec-find")
	v := xaeExpectU8vec(alHead(args), "u8-vec-find")
	b := xaeExpectU8(alHead(alTail(args)), "u8-vec-find")
	st := xaeExpectInt(nth(2, args), "u8-vec-find")
	n := alLen(v)
	if ((st < 0) || (st > n)) {
		return xaeRaise("Index out of bounds")
	} else {
		return u8VecFind(v, b, st)
	}
}

func init() {
	xaeDefB(xaeBU8VecSum, "u8-vec-sum", u8VecSum, u8vec)
}

// Builtin handler for f64 converting an integer, f64, or numeric string into an IEEE-754 f64.
func xaeBF64(args any, genv any) any {
	v := xaeArity1(args, "f64")
	if (numberp(v) || f64p(v) || stringp(v)) {
		return f64_2(v)
	} else {
		return xaeRaise("Expected integer")
	}
}

func init() {
	xaeDefB(xaeBF64ToInt, "f64->int", f64ToInt, f64num)
}

func init() {
	xaeDefB(xaeBF64ToStr, "f64->str", f64ToStr, f64num)
}

func init() {
	xaeDefB(xaeBF64p, "f64p", f64p, any)
}

func init() {
	xaeDefB(xaeBF64Add, "f64+", f64Plus, f64num, f64num)
}

func init() {
	xaeDefB(xaeBF64Sub, "f64-", f64, f64num, f64num)
}

func init() {
	xaeDefB(xaeBF64Mul, "f64*", f64Star, f64num, f64num)
}

func init() {
	xaeDefB(xaeBF64Div, "f64/", f64Div, f64num, f64num)
}

func init() {
	xaeDefB(xaeBF64sqrt, "f64sqrt", f64sqrt, f64num)
}

func init() {
	xaeDefB(xaeBF64Lt, "f64<", f64Lt, f64num, f64num)
}

func init() {
	xaeDefB(xaeBF64Gt, "f64>", f64Gt, f64num, f64num)
}

func init() {
	xaeDefB(xaeBF64Eq, "f64=", f64Eq, f64num, f64num)
}

// Validates that a builtin argument is a persistent vector (pvec), raising a nonl error matching AOT.
func xaeExpectPvec(v any, name any) any {
	if alTruthy(pvecp(v)) {
		return v
	} else {
		return xaeRaiseNonl(alCat(name, ": expected pvec"))
	}
}

func init() {
	xaeDefB(xaeBPvecEmpty, "pvec-empty", pvecEmpty)
}

func init() {
	xaeDefB(xaeBPvecp, "pvecp", pvecp, any)
}

func init() {
	xaeDefB(xaeBPvecLen, "pvec-len", pvecLen, pvec)
}

func init() {
	xaeDefBRef(xaeBPvecRef, "pvec-ref", pvec, int, pvecLen, pvecRef)
}

func init() {
	xaeDefBSet(xaeBPvecSet, "pvec-set", pvec, any, pvecLen, pvecSet)
}

func init() {
	xaeDefB(xaeBPvecPush, "pvec-push", pvecPush, pvec, any)
}

// Private stdlib twin of `pvecp` (reserved by the compiler; lib/result.aln calls it so user overrides cannot hijack it).
func xaeBXaPvecOkP(args any, genv any) any {
	return xaeBPvecp(args, genv)
}

// Private stdlib twin of `pvec-len` used by lib/result.aln (same checks and messages as the public builtin).
func xaeBXaPvecLen(args any, genv any) any {
	return xaeBPvecLen(args, genv)
}

// Private stdlib twin of `pvec-ref` used by lib/result.aln (same checks and messages as the public builtin).
func xaeBXaPvecRef(args any, genv any) any {
	return xaeBPvecRef(args, genv)
}

// Builds a persistent map from flat alternating key/value arguments, raising on odd argument counts.
func xaeMapKvLoop(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else if (alTail(xs) == nil) {
		return xaeRaise("map expects even number of key/value arguments")
	} else {
		return xaeMapKvLoop(alTail(alTail(xs)), xaeMapPutEq(acc, alHead(xs), alHead(alTail(xs))))
	}
}

// Builtin handler for variadic (map k1 v1 ...) map construction.
func xaeBMap(args any, genv any) any {
	return xaeMapKvLoop(args, map[any]any{})
}

// Builtin handler for polymorphic len across nil, strings, vecs, packed vecs, maps, slices, pvecs, and lists.
func xaeBLen(args any, genv any) any {
	x := xaeArity1(args, "len")
	if (x == nil) {
		return 0
	} else if stringp(x) {
		return alLen(x)
	} else if vecp(x) {
		return alLen(xaeVecUnwrap(x))
	} else if i64Vecp(x) {
		return alLen(x)
	} else if f64Vecp(x) {
		return alLen(x)
	} else if f32Vecp(x) {
		return alLen(x)
	} else if i32Vecp(x) {
		return alLen(x)
	} else if u8Vecp(x) {
		return alLen(x)
	} else if mapp(x) {
		return alLen(x)
	} else if alTruthy(slicep(x)) {
		return alLen(x)
	} else if alTruthy(pvecp(x)) {
		return pvecLen(x)
	} else if pairp(x) {
		return alLen(x)
	} else {
		return xaeRaise(alCat("len expects str, vec, map, slice, or list, got ", xaeTypeName(x)))
	}
}

// Builtin handler for polymorphic at dispatching indexed access across vecs, packed vecs, pvecs, slices, strings, and lists.
func xaeBAt(args any, genv any) any {
	xaeArity2(args, "at")
	seq := alHead(args)
	if vecp(seq) {
		return xaeBVecRef(args, genv)
	} else if i64Vecp(seq) {
		return xaeBI64VecRef(args, genv)
	} else if f64Vecp(seq) {
		return xaeBF64VecRef(args, genv)
	} else if f32Vecp(seq) {
		return xaeBF32VecRef(args, genv)
	} else if i32Vecp(seq) {
		return xaeBI32VecRef(args, genv)
	} else if u8Vecp(seq) {
		return xaeBU8VecRef(args, genv)
	} else if alTruthy(pvecp(seq)) {
		return xaeBPvecRef(args, genv)
	} else if alTruthy(slicep(seq)) {
		return xaeBSliceRef(args, genv)
	} else if stringp(seq) {
		return xaeBCharCodeAt(args, genv)
	} else if (pairp(seq) || (seq == nil)) {
		idx := xaeExpectIdx(alHead(alTail(args)), "at")
		if (idx < 0) {
			return nil
		} else {
			return xaeNthWalk(idx, seq)
		}
	} else {
		return xaeRaise(alCat("at expects str, list, vec, typed vec, or slice, got ", xaeTypeName(seq)))
	}
}

// Builtin handler for polymorphic put dispatching functional update across maps, vecs, packed vecs, and pvecs.
func xaeBPut(args any, genv any) any {
	xaeArity3(args, "put")
	col := alHead(args)
	if mapp(col) {
		return xaeMapPutEq(col, alHead(alTail(args)), nth(2, args))
	} else if vecp(col) {
		return xaeBVecSet(args, genv)
	} else if i64Vecp(col) {
		return xaeBI64VecSet(args, genv)
	} else if f32Vecp(col) {
		return xaeBF32VecSet(args, genv)
	} else if i32Vecp(col) {
		return xaeBI32VecSet(args, genv)
	} else if u8Vecp(col) {
		return xaeBU8VecSet(args, genv)
	} else if alTruthy(pvecp(col)) {
		return xaeBPvecSet(args, genv)
	} else if f64Vecp(col) {
		return xaeBF64VecSet(args, genv)
	} else {
		return xaeRaise(alCat("put expects vec, typed vec, f64-vec, or map, got ", xaeTypeName(col)))
	}
}

// Builtin handler for polymorphic str converting atoms directly and falling back to xae-format-sexp for containers.
func xaeBStr(args any, genv any) any {
	x := xaeArity1(args, "str")
	if stringp(x) {
		return x
	} else if (x == nil) {
		return "nil"
	} else if alEq(x, true) {
		return "t"
	} else if symbolp(x) {
		return alStr(x)
	} else if numberp(x) {
		return alStr(x)
	} else if f64p(x) {
		return alStr(x)
	} else if alTruthy(slicep(x)) {
		return alStr(x)
	} else {
		return xaeFormatSexp(x)
	}
}

// Builtin handler for sym interning a symbol from a symbol, string, or byte slice.
func xaeBSym(args any, genv any) any {
	x := xaeArity1(args, "sym")
	if symbolp(x) {
		return x
	} else if stringp(x) {
		return alSym(x)
	} else if alTruthy(slicep(x)) {
		return alSym(x)
	} else {
		return xaeRaise(alCat("sym expects str, sym, or slice, got ", xaeTypeName(x)))
	}
}

// Builtin handler for int converting integers, f64s, or lenient decimal strings into integers.
func xaeBInt(args any, genv any) any {
	x := xaeArity1(args, "int")
	if numberp(x) {
		return x
	} else if f64p(x) {
		return alInt(x)
	} else if stringp(x) {
		return alInt(x)
	} else {
		return xaeRaise(alCat("int expects integer, str, or f64, got ", xaeTypeName(x)))
	}
}

// Builtin handler for byte aliasing 2-arg char-code-at string byte indexing.
func xaeBByte(args any, genv any) any {
	xaeArity2(args, "byte")
	return xaeBCharCodeAt(args, genv)
}

// Builtin handler for 3-arg map-get-or / get-or returning the stored value (including nil) when present or default otherwise.
func xaeBMapGetOr(args any, genv any) any {
	xaeArity3(args, "map-get-or")
	m := alHead(args)
	k := alHead(alTail(args))
	default_ := nth(2, args)
	if (!mapp(m)) {
		return xaeRaiseNonl("map-get-or: expected map")
	} else {
		return xaeMapGetEq(m, k, default_)
	}
}

// Builtin handler for 3-arg vec-get-or supporting negative indices and returning default when out of bounds.
func xaeBVecGetOr(args any, genv any) any {
	xaeArity3(args, "vec-get-or")
	v := alHead(args)
	i := alHead(alTail(args))
	default_ := nth(2, args)
	if (!vecp(v)) {
		return xaeRaiseNonl("vec-get-or: expected vec")
	} else if (!numberp(i)) {
		return xaeRaiseNonl("vec-get-or: expected integer index")
	} else {
		return alVecGetOr(xaeVecUnwrap(v), i, default_)
	}
}

// Builtin handler for 3-arg pvec-get-or supporting negative indices and returning default when out of bounds.
func xaeBPvecGetOr(args any, genv any) any {
	xaeArity3(args, "pvec-get-or")
	v := alHead(args)
	i := alHead(alTail(args))
	default_ := nth(2, args)
	if (!alTruthy(pvecp(v))) {
		return xaeRaiseNonl("pvec-get-or: expected pvec")
	} else if (!numberp(i)) {
		return xaeRaiseNonl("pvec-get-or: expected integer index")
	} else {
		return alVecGetOr(v, i, default_)
	}
}

// Builtin handler for 2-arg list-head-or returning car on pairs, default on nil, or raising on non-lists.
func xaeBListHeadOr(args any, genv any) any {
	xaeArity2(args, "list-head-or")
	xs := alHead(args)
	default_ := alHead(alTail(args))
	if pairp(xs) {
		return alHead(xs)
	} else if (xs == nil) {
		return default_
	} else {
		return xaeRaiseNonl("list-head-or: expected list")
	}
}

// Probes once whether the host compiled runtime supports native nested xa-try (1 yes, -1 no).
// !caps: !try
func xaeProbeNativeNestTry() any {
	p := xaTry(
		func() any {
			return xaTry(
				func() any {
					return true
				},
			)
		},
	)
	if (vecp(p) &&
		alEq(alAt(p, 0), alSym("ok")) &&
		vecp(alAt(p, 1)) &&
		alEq(alAt(alAt(p, 1), 0), alSym("ok"))) {
		return 1
	} else {
		return -1
	}
}

// (xa-try thunk) -> #(ok v) | #(err msg); catches evaluator errors and native
// runtime errors alike (used for batch differential testing). Nestable both
// before and after native nestable xa-try lands.
// Translates native xa-try + catch-return envelopes into #(ok v) or #(err msg) with AOT newline parity and state restoration.
func xaeTryUnwrap(r any, genv any) (any, any) {
	d0 := xaeGenvDepth(genv)
	c0 := xaeGenvChk(genv)
	b0 := xaeGenvBarrier(genv)
	td0 := xaeGenvTryDepth(genv)
	if alEq(alAt(r, 0), alSym("ok")) {
		res := alAt(r, 1)
		if (vecp(res) && (alLen(res) == 3) && alEq(alAt(res, 0), xaeOkSentinel)) {
			return []any{alSym("ok"), alAt(res, 1)}, xaeGenvWithTryDepth(
				xaeGenvWithBarrier(xaeGenvWithChk(xaeGenvWithDepth(alAt(res, 2), d0), c0), b0),
				td0,
			)
		} else if (pairp(res) && alEq(alHead(res), xaeErrSentinel)) {
			return []any{
				alSym("err"),
				func() any { if vecp(alTail(res)) { return alAt(alTail(res), 1) }; return alCat(alTail(res), "\n") }(),
			}, genv
		} else if (vecp(res) && (alLen(res) == 3) && alEq(alAt(res, 0), xaeRetSentinel)) {
			return []any{alSym("err"), "return-val outside catch-return\n"}, genv
		} else {
			alReturnVal(res)
		}
	} else {
		return r, genv
	}
}

// Builtin handler for nestable xa-try catching both evaluator-raised and native runtime errors into #(ok v) or #(err msg).
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeBXaTry(args any, genv any) any {
	f := xaeArity1(args, "xa-try")
	if ((!alTruthy(functionp(f))) || alTruthy(xaeFuturep(f))) {
		return xaeRaise("xa-try expects a 0-arg function")
	} else {
		td := xaeGenvTryDepth(genv)
		nc0 := xaeGenvNestTry(genv)
		nc := func() any { if ((td == 0) && (nc0 == 0)) { return xaeProbeNativeNestTry() }; return nc0 }()
		g0 := func() any { if (nc == nc0) { return genv }; return xaeGenvWithNestTry(genv, nc) }()
		igenv := xaeGenvWithTryDepth(xaeGenvWithBarrier(g0, nil), alWrap((td + 1)))
		if ((td > 0) && (!(nc == 1))) {
			return xaeTryUnwrap(
				[]any{
					alSym("ok"),
					alCatchReturn(func() any {
						v, ng := xaeApplyNt(f, nil, igenv)
						return []any{xaeOkSentinel, v, ng}
					}),
				},
				g0,
			)
		} else {
			return xaeTryUnwrap(
				xaTry(
					func() any {
						return alCatchReturn(func() any {
								v, ng := xaeApplyNt(f, nil, igenv)
								return []any{xaeOkSentinel, v, ng}
							})
					},
				),
				g0,
			)
		}
	}
}

// Second-stage pure builtin case dispatcher covering fixnum ops, slices, packed vectors, f64, pvec, and 1-token aliases.
func xaeDispatchPure2(bname any, argVals any, genv any) any {
	__xar_case_k := bname
	switch __xar_case_k {
	case alSym("fx+"):
		return xaeBFxAdd(argVals, genv)
	case alSym("fx-"):
		return xaeBFxSub(argVals, genv)
	case alSym("fx*"):
		return xaeBFxMul(argVals, genv)
	case alSym("fx/"):
		return xaeBFxDiv(argVals, genv)
	case alSym("fxmod"):
		return xaeBFxMod(argVals, genv)
	case alSym("fx<"):
		return xaeBFxLt(argVals, genv)
	case alSym("fx>"):
		return xaeBFxGt(argVals, genv)
	case alSym("fx<="):
		return xaeBFxLe(argVals, genv)
	case alSym("fx>="):
		return xaeBFxGe(argVals, genv)
	case alSym("fx="):
		return xaeBFxEq(argVals, genv)
	case alSym("fxand"):
		return xaeBFxand(argVals, genv)
	case alSym("fxor"):
		return xaeBFxor(argVals, genv)
	case alSym("fxxor"):
		return xaeBFxxor(argVals, genv)
	case alSym("fxshl"):
		return xaeBFxshl(argVals, genv)
	case alSym("fxshr"):
		return xaeBFxshr(argVals, genv)
	case alSym("bytes-skip-ws"):
		return xaeBBytesSkipWs(argVals, genv)
	case alSym("bytes-scan-atom"):
		return xaeBBytesScanAtom(argVals, genv)
	case alSym("bytes-find-byte"):
		return xaeBBytesFindByte(argVals, genv)
	case alSym("bytes-i64-at"):
		return xaeBBytesI64At(argVals, genv)
	case alSym("slice"):
		return xaeBSlice(argVals, genv)
	case alSym("slicep"):
		return xaeBSlicep(argVals, genv)
	case alSym("slice-len"):
		return xaeBSliceLen(argVals, genv)
	case alSym("slice-ref"):
		return xaeBSliceRef(argVals, genv)
	case alSym("slice-to-string"):
		return xaeBSliceToString(argVals, genv)
	case alSym("slice-to-symbol"):
		return xaeBSliceToSymbol(argVals, genv)
	case alSym("slice-eq"):
		return xaeBSliceEq(argVals, genv)
	case alSym("map-from-pairs"):
		return xaeBMapFromPairs(argVals, genv)
	case alSym("map-merge"):
		return xaeBMapMerge(argVals, genv)
	case alSym("f64-vec-from-list"):
		return xaeBF64VecFromList(argVals, genv)
	case alSym("f64-vec-len"):
		return xaeBF64VecLen(argVals, genv)
	case alSym("f64-vec-ref"):
		return xaeBF64VecRef(argVals, genv)
	case alSym("f64-vec-set"):
		return xaeBF64VecSet(argVals, genv)
	case alSym("f64-vec-dot"):
		return xaeBF64VecDot(argVals, genv)
	case alSym("f64-vec-add"):
		return xaeBF64VecAdd(argVals, genv)
	case alSym("f64-vec-mul"):
		return xaeBF64VecMul(argVals, genv)
	case alSym("f64-vec-scale"):
		return xaeBF64VecScale(argVals, genv)
	case alSym("f64-vec-sum"):
		return xaeBF64VecSum(argVals, genv)
	case alSym("f64-vecp"):
		return xaeBF64Vecp(argVals, genv)
	case alSym("f64-vec-axpy"):
		return xaeBF64VecAxpy(argVals, genv)
	case alSym("i64-vec-make"):
		return xaeBI64VecMake(argVals, genv)
	case alSym("i64-vec-from-list"):
		return xaeBI64VecFromList(argVals, genv)
	case alSym("i64-vec-len"):
		return xaeBI64VecLen(argVals, genv)
	case alSym("i64-vec-ref"):
		return xaeBI64VecRef(argVals, genv)
	case alSym("i64-vec-set"):
		return xaeBI64VecSet(argVals, genv)
	case alSym("i64-vec-sum"):
		return xaeBI64VecSum(argVals, genv)
	case alSym("i64-vecp"):
		return xaeBI64Vecp(argVals, genv)
	case alSym("f32-vec-make"):
		return xaeBF32VecMake(argVals, genv)
	case alSym("f32-vec-from-list"):
		return xaeBF32VecFromList(argVals, genv)
	case alSym("f32-vecp"):
		return xaeBF32Vecp(argVals, genv)
	case alSym("f32-vec-len"):
		return xaeBF32VecLen(argVals, genv)
	case alSym("f32-vec-ref"):
		return xaeBF32VecRef(argVals, genv)
	case alSym("f32-vec-set"):
		return xaeBF32VecSet(argVals, genv)
	case alSym("f32-vec-dot"):
		return xaeBF32VecDot(argVals, genv)
	case alSym("f32-vec-add"):
		return xaeBF32VecAdd(argVals, genv)
	case alSym("f32-vec-scale"):
		return xaeBF32VecScale(argVals, genv)
	case alSym("f32-vec-sum"):
		return xaeBF32VecSum(argVals, genv)
	case alSym("i32-vec-make"):
		return xaeBI32VecMake(argVals, genv)
	case alSym("i32-vec-from-list"):
		return xaeBI32VecFromList(argVals, genv)
	case alSym("i32-vecp"):
		return xaeBI32Vecp(argVals, genv)
	case alSym("i32-vec-len"):
		return xaeBI32VecLen(argVals, genv)
	case alSym("i32-vec-ref"):
		return xaeBI32VecRef(argVals, genv)
	case alSym("i32-vec-set"):
		return xaeBI32VecSet(argVals, genv)
	case alSym("i32-vec-add"):
		return xaeBI32VecAdd(argVals, genv)
	case alSym("i32-vec-dot"):
		return xaeBI32VecDot(argVals, genv)
	case alSym("i32-vec-sum"):
		return xaeBI32VecSum(argVals, genv)
	case alSym("u8-vec-make"):
		return xaeBU8VecMake(argVals, genv)
	case alSym("u8-vec-from-list"):
		return xaeBU8VecFromList(argVals, genv)
	case alSym("u8-vecp"):
		return xaeBU8Vecp(argVals, genv)
	case alSym("u8-vec-len"):
		return xaeBU8VecLen(argVals, genv)
	case alSym("u8-vec-ref"):
		return xaeBU8VecRef(argVals, genv)
	case alSym("u8-vec-set"):
		return xaeBU8VecSet(argVals, genv)
	case alSym("u8-vec-find"):
		return xaeBU8VecFind(argVals, genv)
	case alSym("u8-vec-sum"):
		return xaeBU8VecSum(argVals, genv)
	case alSym("f64"):
		return xaeBF64(argVals, genv)
	case alSym("f64->int"):
		return xaeBF64ToInt(argVals, genv)
	case alSym("f64->str"):
		return xaeBF64ToStr(argVals, genv)
	case alSym("f64p"):
		return xaeBF64p(argVals, genv)
	case alSym("f64+"):
		return xaeBF64Add(argVals, genv)
	case alSym("f64-"):
		return xaeBF64Sub(argVals, genv)
	case alSym("f64*"):
		return xaeBF64Mul(argVals, genv)
	case alSym("f64/"):
		return xaeBF64Div(argVals, genv)
	case alSym("f64sqrt"):
		return xaeBF64sqrt(argVals, genv)
	case alSym("f64<"):
		return xaeBF64Lt(argVals, genv)
	case alSym("f64>"):
		return xaeBF64Gt(argVals, genv)
	case alSym("f64="):
		return xaeBF64Eq(argVals, genv)
	case alSym("pvec-empty"):
		return xaeBPvecEmpty(argVals, genv)
	case alSym("pvecp"):
		return xaeBPvecp(argVals, genv)
	case alSym("pvec-len"):
		return xaeBPvecLen(argVals, genv)
	case alSym("pvec-ref"):
		return xaeBPvecRef(argVals, genv)
	case alSym("pvec-set"):
		return xaeBPvecSet(argVals, genv)
	case alSym("pvec-push"):
		return xaeBPvecPush(argVals, genv)
	case alSym("xa-pvec-ok-p"):
		return xaeBXaPvecOkP(argVals, genv)
	case alSym("xa-pvec-len"):
		return xaeBXaPvecLen(argVals, genv)
	case alSym("xa-pvec-ref"):
		return xaeBXaPvecRef(argVals, genv)
	case alSym("map"):
		return xaeBMap(argVals, genv)
	case alSym("len"):
		return xaeBLen(argVals, genv)
	case alSym("at"):
		return xaeBAt(argVals, genv)
	case alSym("put"):
		return xaeBPut(argVals, genv)
	case alSym("str"):
		return xaeBStr(argVals, genv)
	case alSym("sym"):
		return xaeBSym(argVals, genv)
	case alSym("int"):
		return xaeBInt(argVals, genv)
	case alSym("cat"):
		return xaeBStringAppend(argVals, genv)
	case alSym("sub"):
		return xaeBSubstring(argVals, genv)
	case alSym("byte"):
		return xaeBByte(argVals, genv)
	case alSym("get"):
		return xaeBMapGet(argVals, genv)
	case alSym("has"):
		return xaeBMapHas(argVals, genv)
	case alSym("del"):
		return xaeBMapDel(argVals, genv)
	case alSym("map-get-or"):
		return xaeBMapGetOr(argVals, genv)
	case alSym("get-or"):
		return xaeBMapGetOr(argVals, genv)
	case alSym("vec-get-or"):
		return xaeBVecGetOr(argVals, genv)
	case alSym("pvec-get-or"):
		return xaeBPvecGetOr(argVals, genv)
	case alSym("list-head-or"):
		return xaeBListHeadOr(argVals, genv)
	case alSym("try-parse-lisp"):
		return xaeBTryParseLisp(argVals, genv)
	case alSym("xa-std-parse-lisp-try"):
		return xaeBXaStdParseLispTry(argVals, genv)
	case alSym("futurep"):
		return xaeBFuturep(argVals, genv)
	default:
		return xaeRaise(alCat("Unknown builtin: ", alStr(bname)))
	}
}

// First-stage pure builtin case dispatcher covering pairs, arithmetic, strings, vecs, maps, bytes, and formatting.
func xaeDispatchPure1(bname any, argVals any, genv any) any {
	__xar_case_k := bname
	switch __xar_case_k {
	case alSym("cons"):
		return xaeBCons(argVals, genv)
	case alSym("car"):
		return xaeBCar(argVals, genv)
	case alSym("cdr"):
		return xaeBCdr(argVals, genv)
	case alSym("cadr"):
		return xaeBCadr(argVals, genv)
	case alSym("cddr"):
		return xaeBCddr(argVals, genv)
	case alSym("caar"):
		return xaeBCaar(argVals, genv)
	case alSym("cdar"):
		return xaeBCdar(argVals, genv)
	case alSym("list"):
		return xaeBList(argVals, genv)
	case alSym("null"):
		return xaeBNull(argVals, genv)
	case alSym("not"):
		return xaeBNot(argVals, genv)
	case alSym("pairp"):
		return xaeBPairp(argVals, genv)
	case alSym("symbolp"):
		return xaeBSymbolp(argVals, genv)
	case alSym("stringp"):
		return xaeBStringp(argVals, genv)
	case alSym("numberp"):
		return xaeBNumberp(argVals, genv)
	case alSym("functionp"):
		return xaeBFunctionp(argVals, genv)
	case alSym("eq"):
		return xaeBEq(argVals, genv)
	case alSym("equal"):
		return xaeBEqual(argVals, genv)
	case alSym("append"):
		return xaeBAppend(argVals, genv)
	case alSym("reverse"):
		return xaeBReverse(argVals, genv)
	case alSym("length"):
		return xaeBLength(argVals, genv)
	case alSym("nth"):
		return xaeBNth(argVals, genv)
	case alSym("elt"):
		return xaeBElt(argVals, genv)
	case alSym("assoc"):
		return xaeBAssoc(argVals, genv)
	case alSym("member"):
		return xaeBMember(argVals, genv)
	case alSym("+"):
		return xaeBAdd(argVals, genv)
	case alSym("-"):
		return xaeBSub(argVals, genv)
	case alSym("*"):
		return xaeBMul(argVals, genv)
	case alSym("/"):
		return xaeBDiv(argVals, genv)
	case alSym("mod"):
		return xaeBMod(argVals, genv)
	case alSym("<"):
		return xaeBLt(argVals, genv)
	case alSym(">"):
		return xaeBGt(argVals, genv)
	case alSym("<="):
		return xaeBLe(argVals, genv)
	case alSym(">="):
		return xaeBGe(argVals, genv)
	case alSym("="):
		return xaeBNumEq(argVals, genv)
	case alSym("string-length"):
		return xaeBStringLength(argVals, genv)
	case alSym("string-ref"):
		return xaeBStringRef(argVals, genv)
	case alSym("substring"):
		return xaeBSubstring(argVals, genv)
	case alSym("string-append"):
		return xaeBStringAppend(argVals, genv)
	case alSym("string-downcase"):
		return xaeBStringDowncase(argVals, genv)
	case alSym("sha256"):
		return xaeBSha256(argVals, genv)
	case alSym("hmac-sha256"):
		return xaeBHmacSha256(argVals, genv)
	case alSym("char-code"):
		return xaeBCharCode(argVals, genv)
	case alSym("string-to-symbol"):
		return xaeBStringToSymbol(argVals, genv)
	case alSym("symbol-to-string"):
		return xaeBSymbolToString(argVals, genv)
	case alSym("string-to-number"):
		return xaeBStringToNumber(argVals, genv)
	case alSym("number-to-string"):
		return xaeBNumberToString(argVals, genv)
	case alSym("format-sexp"):
		return xaeBFormatSexp(argVals, genv)
	case alSym("format-program"):
		return xaeBFormatProgram(argVals, genv)
	case alSym("parse-lisp"):
		return xaeBParseLisp(argVals, genv)
	case alSym("error"):
		return xaeBError(argVals, genv)
	case alSym("vec"):
		return xaeBVec(argVals, genv)
	case alSym("vec-ref"):
		return xaeBVecRef(argVals, genv)
	case alSym("vec-set"):
		return xaeBVecSet(argVals, genv)
	case alSym("vec-len"):
		return xaeBVecLen(argVals, genv)
	case alSym("vecp"):
		return xaeBVecp(argVals, genv)
	case alSym("make-map"):
		return xaeBMakeMap(argVals, genv)
	case alSym("map-get"):
		return xaeBMapGet(argVals, genv)
	case alSym("map-put"):
		return xaeBMapPut(argVals, genv)
	case alSym("map-del"):
		return xaeBMapDel(argVals, genv)
	case alSym("map-has"):
		return xaeBMapHas(argVals, genv)
	case alSym("map-len"):
		return xaeBMapLen(argVals, genv)
	case alSym("map-keys"):
		return xaeBMapKeys(argVals, genv)
	case alSym("mapp"):
		return xaeBMapp(argVals, genv)
	case alSym("bytes-byte"):
		return xaeBBytesByte(argVals, genv)
	case alSym("bytes-u32"):
		return xaeBBytesU32(argVals, genv)
	case alSym("bytes-u64"):
		return xaeBBytesU64(argVals, genv)
	case alSym("bytes-concat"):
		return xaeBBytesConcat(argVals, genv)
	case alSym("bytes-patch-u32"):
		return xaeBBytesPatchU32(argVals, genv)
	case alSym("bytes-u32-at"):
		return xaeBBytesU32At(argVals, genv)
	case alSym("bytes-u64-at"):
		return xaeBBytesU64At(argVals, genv)
	case alSym("char-code-at"):
		return xaeBCharCodeAt(argVals, genv)
	case alSym("string-eq-at"):
		return xaeBStringEqAt(argVals, genv)
	case alSym("string-find"):
		return xaeBStringFind(argVals, genv)
	case alSym("string-join"):
		return xaeBStringJoin(argVals, genv)
	case alSym("pidp"):
		return xaeBPidp(argVals, genv)
	default:
		return xaeDispatchPure2(bname, argVals, genv)
	}
}

// Top-level builtin dispatcher handling effectful, state-threading, and higher-order builtins before pure fallback.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeDispatchBuiltin(bname any, argVals any, genv any) any {
	__xar_case_k := bname
	switch __xar_case_k {
	case alSym("funcall"):
		return xaeBFuncall(argVals, genv)
	case alSym("apply"):
		return xaeBApply(argVals, genv)
	case alSym("read-file"):
		return alValues(xaeBReadFile(argVals, genv), genv)
	case alSym("mmap-file"):
		return alValues(xaeBReadFile(argVals, genv), genv)
	case alSym("write-file"):
		return alValues(xaeBWriteFile(argVals, genv), genv)
	case alSym("write-stdout"):
		return alValues(xaeBWriteStdout(argVals, genv), genv)
	case alSym("append-file"):
		return alValues(xaeBAppendFile(argVals, genv), genv)
	case alSym("read-line"):
		return alValues(xaeBReadLine(argVals, genv), genv)
	case alSym("cli-args"):
		return alValues(xaeBCliArgs(argVals, genv), genv)
	case alSym("print"):
		return alValues(xaeBPrint(argVals, genv), genv)
	case alSym("print-err"):
		return alValues(xaeBPrintErr(argVals, genv), genv)
	case alSym("bytes-write-file"):
		return alValues(xaeBBytesWriteFile(argVals, genv), genv)
	case alSym("spawn"):
		return alValues(xaeBSpawn(argVals, genv), genv)
	case alSym("self"):
		return alValues(xaeBSelf(argVals, genv), genv)
	case alSym("make-pid"):
		return alValues(xaeBMakePid(argVals, genv), genv)
	case alSym("send"):
		return alValues(xaeBSend(argVals, genv), genv)
	case alSym("recv"):
		return xaeBRecv(argVals, genv)
	case alSym("recv-timeout"):
		return xaeBRecvTimeout(argVals, genv)
	case alSym("monitor"):
		return alValues(xaeBMonitor(argVals, genv), genv)
	case alSym("node-listen"):
		return xaeBNodeListen(argVals, genv)
	case alSym("node-connect"):
		return xaeBNodeConnect(argVals, genv)
	case alSym("xa-jit-call"):
		return alValues(xaeBXaJitCall(argVals, genv), genv)
	case alSym("sys-argv"):
		return alValues(xaeBSysArgv(argVals, genv), genv)
	case alSym("sys-stat"):
		return alValues(xaeBSysStat(argVals, genv), genv)
	case alSym("sys-lstat"):
		return alValues(xaeBSysLstat(argVals, genv), genv)
	case alSym("sys-readlink"):
		return alValues(xaeBSysReadlink(argVals, genv), genv)
	case alSym("sys-getcwd"):
		return alValues(xaeBSysGetcwd(argVals, genv), genv)
	case alSym("sys-mkdir"):
		return alValues(xaeBSysMkdir(argVals, genv), genv)
	case alSym("sys-rename"):
		return alValues(xaeBSysRename(argVals, genv), genv)
	case alSym("sys-unlink"):
		return alValues(xaeBSysUnlink(argVals, genv), genv)
	case alSym("sys-time-ns"):
		return alValues(xaeBSysTimeNs(argVals, genv), genv)
	case alSym("sys-readdir"):
		return alValues(xaeBSysReaddir(argVals, genv), genv)
	case alSym("sys-exec"):
		return alValues(xaeBSysExec(argVals, genv), genv)
	case alSym("proc-spawn"):
		return alValues(xaeBProcSpawn(argVals, genv), genv)
	case alSym("proc-write"):
		return alValues(xaeBProcWrite(argVals, genv), genv)
	case alSym("proc-read-line"):
		return alValues(xaeBProcReadLine(argVals, genv), genv)
	case alSym("proc-wait"):
		return alValues(xaeBProcWait(argVals, genv), genv)
	case alSym("pmap"):
		return xaeBPmap(argVals, genv)
	case alSym("xa-try"):
		return xaeBXaTry(argVals, genv)
	case alSym("pmap-vec"):
		return xaeBPmapVec(argVals, genv)
	case alSym("pfold"):
		return xaeBPfold(argVals, genv)
	case alSym("force"):
		return xaeBForce(argVals, genv)
	default:
		return alValues(xaeDispatchPure1(bname, argVals, genv), genv)
	}
}

// Registers a list of builtin symbol names as descriptor closures in the global binding map.
func xaeRegBuiltins(m XaeSymMap, specs XaeSymList) XaeSymMap {
	if (specs == nil) {
		return m
	} else {
		sym := alHead(specs)
		return xaeRegBuiltins(alPut(m, sym, xaeMakeBuiltin(sym)), alTail(specs))
	}
}

// Constructs a fresh full evaluator genv populated with all 115+ builtins and child-actor flag.
func xaeMakeEnvEx(isChild bool) []any {
	m0 := map[any]any{}
	m1 := xaeRegBuiltins(
		m0,
		[]any{
			alSym("cons"),
			alSym("car"),
			alSym("cdr"),
			alSym("cadr"),
			alSym("cddr"),
			alSym("caar"),
			alSym("cdar"),
			alSym("list"),
			alSym("null"),
			alSym("not"),
			alSym("pairp"),
			alSym("symbolp"),
			alSym("stringp"),
			alSym("numberp"),
			alSym("functionp"),
			alSym("eq"),
			alSym("equal"),
			alSym("append"),
			alSym("reverse"),
			alSym("length"),
			alSym("nth"),
			alSym("elt"),
			alSym("assoc"),
			alSym("member"),
			alSym("+"),
			alSym("-"),
			alSym("*"),
			alSym("/"),
			alSym("mod"),
			alSym("<"),
			alSym(">"),
			alSym("<="),
			alSym(">="),
			alSym("="),
			alSym("string-length"),
			alSym("string-ref"),
			alSym("substring"),
			alSym("string-append"),
			alSym("string-downcase"),
			alSym("sha256"),
			alSym("hmac-sha256"),
			alSym("char-code"),
			alSym("string-to-symbol"),
			alSym("symbol-to-string"),
			alSym("string-to-number"),
			alSym("number-to-string"),
			alSym("funcall"),
			alSym("apply"),
			alSym("read-file"),
			alSym("mmap-file"),
			alSym("write-file"),
			alSym("write-stdout"),
			alSym("append-file"),
			alSym("read-line"),
			alSym("cli-args"),
			alSym("format-sexp"),
			alSym("format-program"),
			alSym("parse-lisp"),
			alSym("print"),
			alSym("print-err"),
			alSym("error"),
		},
	)
	m2 := xaeRegBuiltins(
		m1,
		[]any{
			alSym("vec"),
			alSym("vec-ref"),
			alSym("vec-set"),
			alSym("vec-len"),
			alSym("vecp"),
			alSym("make-map"),
			alSym("map-get"),
			alSym("map-put"),
			alSym("map-del"),
			alSym("map-has"),
			alSym("map-len"),
			alSym("map-keys"),
			alSym("mapp"),
			alSym("bytes-byte"),
			alSym("bytes-u32"),
			alSym("bytes-u64"),
			alSym("bytes-concat"),
			alSym("bytes-patch-u32"),
			alSym("bytes-write-file"),
			alSym("bytes-u32-at"),
			alSym("bytes-u64-at"),
			alSym("char-code-at"),
			alSym("string-eq-at"),
			alSym("string-find"),
			alSym("string-join"),
			alSym("fx+"),
			alSym("fx-"),
			alSym("fx*"),
			alSym("fx/"),
			alSym("fxmod"),
			alSym("fx<"),
			alSym("fx>"),
			alSym("fx<="),
			alSym("fx>="),
			alSym("fx="),
			alSym("fxand"),
			alSym("fxor"),
			alSym("fxxor"),
			alSym("fxshl"),
			alSym("fxshr"),
			alSym("spawn"),
			alSym("self"),
			alSym("pidp"),
			alSym("make-pid"),
			alSym("send"),
			alSym("recv"),
			alSym("recv-timeout"),
			alSym("monitor"),
			alSym("node-listen"),
			alSym("node-connect"),
			alSym("xa-jit-call"),
			alSym("sys-argv"),
			alSym("sys-stat"),
			alSym("sys-lstat"),
			alSym("sys-readlink"),
			alSym("sys-getcwd"),
			alSym("sys-mkdir"),
			alSym("sys-rename"),
			alSym("sys-unlink"),
			alSym("sys-time-ns"),
			alSym("sys-readdir"),
			alSym("sys-exec"),
			alSym("proc-spawn"),
			alSym("proc-write"),
			alSym("proc-read-line"),
			alSym("proc-wait"),
			alSym("pmap"),
			alSym("pmap-vec"),
			alSym("pfold"),
			alSym("force"),
			alSym("futurep"),
			alSym("bytes-skip-ws"),
			alSym("bytes-scan-atom"),
			alSym("bytes-find-byte"),
			alSym("bytes-i64-at"),
			alSym("slice"),
			alSym("slicep"),
			alSym("slice-len"),
			alSym("slice-ref"),
			alSym("slice-to-string"),
			alSym("slice-to-symbol"),
			alSym("slice-eq"),
			alSym("map-from-pairs"),
			alSym("map-merge"),
			alSym("f64-vec-from-list"),
			alSym("f64-vec-len"),
			alSym("f64-vec-ref"),
			alSym("f64-vec-set"),
			alSym("f64-vec-dot"),
			alSym("f64-vec-add"),
			alSym("f64-vec-mul"),
			alSym("f64-vec-scale"),
			alSym("f64-vec-sum"),
			alSym("f64-vecp"),
			alSym("f64-vec-axpy"),
			alSym("i64-vec-make"),
			alSym("i64-vec-from-list"),
			alSym("i64-vec-len"),
			alSym("i64-vec-ref"),
			alSym("i64-vec-set"),
			alSym("i64-vec-sum"),
			alSym("i64-vecp"),
			alSym("f32-vec-make"),
			alSym("f32-vec-from-list"),
			alSym("f32-vecp"),
			alSym("f32-vec-len"),
			alSym("f32-vec-ref"),
			alSym("f32-vec-set"),
			alSym("f32-vec-dot"),
			alSym("f32-vec-add"),
			alSym("f32-vec-scale"),
			alSym("f32-vec-sum"),
			alSym("i32-vec-make"),
			alSym("i32-vec-from-list"),
			alSym("i32-vecp"),
			alSym("i32-vec-len"),
			alSym("i32-vec-ref"),
			alSym("i32-vec-set"),
			alSym("i32-vec-add"),
			alSym("i32-vec-dot"),
			alSym("i32-vec-sum"),
			alSym("u8-vec-make"),
			alSym("u8-vec-from-list"),
			alSym("u8-vecp"),
			alSym("u8-vec-len"),
			alSym("u8-vec-ref"),
			alSym("u8-vec-set"),
			alSym("u8-vec-find"),
			alSym("u8-vec-sum"),
			alSym("f64"),
			alSym("f64->int"),
			alSym("f64->str"),
			alSym("f64p"),
			alSym("f64+"),
			alSym("f64-"),
			alSym("f64*"),
			alSym("f64/"),
			alSym("f64sqrt"),
			alSym("f64<"),
			alSym("f64>"),
			alSym("f64="),
			alSym("pvec-empty"),
			alSym("pvecp"),
			alSym("pvec-len"),
			alSym("pvec-ref"),
			alSym("pvec-set"),
			alSym("pvec-push"),
			alSym("xa-pvec-ok-p"),
			alSym("xa-pvec-len"),
			alSym("xa-pvec-ref"),
			alSym("xa-std-parse-lisp-try"),
			alSym("map"),
			alSym("len"),
			alSym("at"),
			alSym("put"),
			alSym("str"),
			alSym("sym"),
			alSym("int"),
			alSym("cat"),
			alSym("sub"),
			alSym("byte"),
			alSym("xa-try"),
			alSym("get"),
			alSym("has"),
			alSym("del"),
			alSym("map-get-or"),
			alSym("get-or"),
			alSym("vec-get-or"),
			alSym("pvec-get-or"),
			alSym("list-head-or"),
			alSym("try-parse-lisp"),
		},
	)
	return []any{
		m2,
		0,
		map[any]any{},
		map[any]any{},
		isChild,
		map[any]any{},
		nil,
		alCons(alSym("env-id"), isChild),
		0,
		nil,
		nil,
		alCons(0, map[any]any{}),
		nil,
		0,
		0,
		0,
		0,
	}
}

// Removes a list of keys from a map (used to strip impure builtins from macro environments).
func xaeDelSyms[K any, V any](m map[K]V, syms []K) map[K]V {
	if (syms == nil) {
		return m
	} else {
		return xaeDelSyms(alDel(m, alHead(syms)), alTail(syms))
	}
}

// Constructs a sandboxed pure evaluator environment for macro expansion by stripping all IO/FS/net/actor/JIT builtins.
func xaeMakePureEnv() []any {
	env := xaeMakeEnvEx(nil)
	bm := xaeDelSyms(
		xaeGenvBindings(env),
		[]any{
			alSym("read-file"),
			alSym("mmap-file"),
			alSym("write-file"),
			alSym("write-stdout"),
			alSym("append-file"),
			alSym("read-line"),
			alSym("cli-args"),
			alSym("print"),
			alSym("print-err"),
			alSym("bytes-write-file"),
			alSym("spawn"),
			alSym("self"),
			alSym("make-pid"),
			alSym("send"),
			alSym("recv"),
			alSym("recv-timeout"),
			alSym("monitor"),
			alSym("node-listen"),
			alSym("node-connect"),
			alSym("xa-jit-call"),
			alSym("sys-argv"),
			alSym("sys-stat"),
			alSym("sys-lstat"),
			alSym("sys-readlink"),
			alSym("sys-getcwd"),
			alSym("sys-mkdir"),
			alSym("sys-rename"),
			alSym("sys-unlink"),
			alSym("sys-time-ns"),
			alSym("sys-readdir"),
			alSym("sys-exec"),
			alSym("proc-spawn"),
			alSym("proc-write"),
			alSym("proc-read-line"),
			alSym("proc-wait"),
			alSym("xa-try"),
		},
	)
	return alPut(xaeGenvWithBindings(env, bm), 7, alCons(alSym("pure-env"), nil))
}

// Constructs a fresh top-level evaluator environment with default (non-contract-checking) settings.
func xaeMakeEnv() []any {
	return xaeMakeEnvEx(nil)
}

// Contracts (requires/ensures/decreases/refinements) are only checked when
// enabled (CLI --check-contracts), matching the compiled default.
func xaeMakeEnvCt() []any {
	return xaeGenvWithCtr(xaeMakeEnvEx(nil), true)
}

// Returns (values ok-p val-or-err new-genv).
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeTryRunEx(src string, genv []any) any {
	res := alCatchReturn(func() any {
		forms := xaeParseLisp(src)
		v, ng := xaeEvalProgram(forms, genv)
		return []any{xaeOkSentinel, v, ng}
	})
	if (vecp(res) && (alLen(res) == 3) && alEq(alAt(res, 0), xaeOkSentinel)) {
		return alValues(true, alAt(res, 1), alAt(res, 2))
	} else if (pairp(res) && alEq(alHead(res), xaeErrSentinel)) {
		return alValues(nil, xaeErrText(alTail(res)), genv)
	} else {
		return alValues(nil, "Uncaught return-val outside catch-return", genv)
	}
}

// Returns (cons t value) on success, or (cons nil err-msg) on interpreter error.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeTryRun(src string, genv []any) XaeTryRes {
	ok, v, _ng := xaeTryRunEx(src, genv)
	return alCons(ok, v)
}

// Invokes a named global function with pre-parsed args inside catch-return, returning (t . val) or (nil . err).
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeTryCall(genv []any, fnName string, callArgs []any) XaeTryRes {
	res := alCatchReturn(func() any {
		fn := xaeEnvLookup(alSym(fnName), nil, genv)
		v, _ng := xaeApplyTail(fn, callArgs, genv)
		return alCons(xaeOkSentinel, xaeSingle(v))
	})
	if (pairp(res) && alEq(alHead(res), xaeOkSentinel)) {
		return alCons(true, alTail(res))
	} else if (pairp(res) && alEq(alHead(res), xaeErrSentinel)) {
		return alCons(nil, xaeErrText(alTail(res)))
	} else {
		return alCons(nil, "Uncaught return-val outside catch-return")
	}
}

// Parses the CLI --args string and validates it is a single proper list S-expression.
func xaeTryParseArgs(argsStr string) XaeTryRes {
	res := alCatchReturn(func() any {
		forms := xaeParseLisp(argsStr)
		if (pairp(forms) && (alTail(forms) == nil)) {
			al := alHead(forms)
			xaeCheckProperList(al, "cli --args")
			return alCons(xaeOkSentinel, al)
		} else {
			return xaeRaise("--args must be a single proper list S-expression")
		}
	})
	if (pairp(res) && alEq(alHead(res), xaeOkSentinel)) {
		return alCons(true, alTail(res))
	} else {
		return alCons(nil, xaeErrText(alTail(res)))
	}
}

// Self-test assertion comparing an actual value against expected via equal and printing diagnostic details on mismatch.
// !caps: !io
func xaeAssertOk(label any, got any, exp any) any {
	if alTruthy(xaeEqual(got, exp)) {
		return true
	} else {
		print("FAIL", label, "GOT:", xaeFormatSexp(got), "EXP:", xaeFormatSexp(exp))
		return nil
	}
}

// Self-test helper evaluating Alien source in genv, asserting expected value, and returning (values ok-p new-genv).
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeAssertRunEx(label any, src any, exp any, genv any) (any, any) {
	ok, v, ng := xaeTryRunEx(src, genv)
	if alTruthy(ok) {
		return xaeAssertOk(label, v, exp), ng
	} else {
		print("FAIL", label, "UNEXPECTED ERROR:", v)
		return nil, ng
	}
}

// Self-test helper evaluating Alien source in genv and asserting the resulting value equals expected.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeAssertRun(label any, src any, exp any, genv any) any {
	ok, _ng := xaeAssertRunEx(label, src, exp, genv)
	return ok
}

// Self-test helper asserting that evaluating Alien source raises an interpreter error.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeAssertErr(label any, src any, genv any) any {
	r := xaeTryRun(src, genv)
	if (alHead(r) == nil) {
		return true
	} else {
		print("FAIL", label, "EXPECTED ERROR, GOT:", xaeFormatSexp(alTail(r)))
		return nil
	}
}

// Suite 1: Flat Immutable Vectors (vec)
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeTestVec() any {
	env := xaeMakeEnv()
	return alAnd(
		xaeAssertRun(
			"vec-main",
			"(let* ((v0 #())\n                (v1 #(1 2 3))\n                (v2 (vec 1 2 3))\n                (v3 (vec-set v1 1 99))\n                (v4 (vec-set v1 -1 77))\n                (nested #(1 (a #(2 3)) \"hi\")))\n           (list\n             (vecp v0) (vecp v1) (vecp '(1 2)) (vecp nil)\n             (if v0 'truthy 'falsy)\n             (vec-len v0) (vec-len v1)\n             (length v1) (elt v1 1) (elt v1 -1)\n             (vec-ref v1 0) (vec-ref v1 2) (vec-ref v1 -1) (vec-ref v1 -3)\n             (vec-ref v3 1) (vec-ref v1 1)\n             (vec-ref v4 2) (vec-ref v1 2)\n             (equal v1 v2) (eq v1 v2) (eq v1 v1)\n             (equal nested (vec 1 (list 'a (vec 2 3)) \"hi\"))\n             (equal '#(a b) (vec 'a 'b))\n             (format-sexp v0)\n             (format-sexp v1)\n             (format-sexp nested)\n             (format-sexp (list v0 v1))\n             (format-sexp (cons v1 v0))\n             (car (cdr (assoc #(1 2) (list (list #(1 2) 'found) (list #(3 4) 'other)))))\n             (not (null (member #(2 3) (list #(1 2) #(2 3)))))))",
			[]any{
				true,
				true,
				nil,
				nil,
				alSym("truthy"),
				0,
				3,
				3,
				2,
				3,
				1,
				3,
				3,
				1,
				99,
				2,
				77,
				3,
				true,
				nil,
				true,
				true,
				true,
				"#()",
				"#(1 2 3)",
				"#(1 (a #(2 3)) \"hi\")",
				"(#() #(1 2 3))",
				"(#(1 2 3) . #())",
				alSym("found"),
				true,
			},
			env,
		),
		func() any {
			return alAnd(
				xaeAssertErr("generated builtin is not source syntax", "(__xae_b_vec-set (vec 1) 0 9)", env),
				func() any {
					return alAnd(
						xaeAssertErr(
							"macro cannot emit a generated builtin",
							"(defmacro bad () (list (sym \"__xae_b_vec-set\") '(vec 1) 0 9)) (bad)",
							env,
						),
						func() any {
							return alAnd(
								xaeAssertOk(
									"vec-quote-fmt",
									xaeFormatSexp(alHead(xaeParseLisp("'#(1 2 #(3))"))),
									"'#(1 2 #(3))",
								),
								func() any {
									return alAnd(
										xaeAssertRun("vec-quote-eval", "'#(1 2 #(3))", []any{1, 2, []any{3}}, xaeMakeEnv()),
										func() any {
											return alAnd(
												xaeAssertErr("vec-oob-pos", "(vec-ref #(1 2) 2)", xaeMakeEnv()),
												func() any {
													return alAnd(
														xaeAssertErr("vec-oob-neg", "(vec-ref #(1 2) -3)", xaeMakeEnv()),
														func() any {
															return alAnd(
																xaeAssertErr("vec-nonvec", "(vec-ref '(1 2) 0)", xaeMakeEnv()),
																func() any {
																	return alAnd(
																		xaeAssertErr("vec-set-empty", "(vec-set #() 0 1)", xaeMakeEnv()),
																		func() any {
																			return alAnd(
																				xaeAssertErr("vec-len-nonvec", "(vec-len '(1 2))", xaeMakeEnv()),
																				func() any {
																					return alAnd(
																						xaeAssertErr("vec-dotted", "#(1 . 2)", xaeMakeEnv()),
																						func() any {
																							return xaeAssertErr("vec-unclosed", "#(1 2", xaeMakeEnv())
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
}

// Suite 2: Multiple Return Values (mv)
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeTestMv() any {
	env := xaeMakeEnv()
	ok1, env1 := xaeAssertRunEx(
	"mv-main",
	"(defun divmod (a b) (values (/ a b) (mod a b)))\n         (defun quad (x) (values x (+ x 1) (+ x 2) (+ x 3)))\n         (defun tail-chain (flag x)\n           (if flag\n             (let ((y (+ x 10)))\n               (let* ((z (+ y 5)))\n                 (progn\n                   (+ 1 1)\n                   (cond\n                     ((= x 0) (values 0 0 0))\n                     (t (mv-let (q r) (divmod z 4) (values q r (+ q r))))))))\n             (values -1 -2 -3)))\n         (defun tco-mv (n acc)\n           (if (= n 0)\n             (values n acc (+ acc 1))\n             (tco-mv (- n 1) (+ acc n))))\n         (defun catch-mv (k)\n           (catch-return\n             (if (= k 1) (return-val (values 11 22 33)) nil)\n             (values 44 55 66)))\n         (list\n           (mv-let (q r) (divmod 17 5) (list q r))\n           (mv-let (a b c d) (quad 10) (list a b c d))\n           (mv-let (a b) (values) (list a b))\n           (mv-let (a b c) (values 42) (list a b c))\n           (mv-let (a b) (quad 10) (list a b))\n           (mv-let (a b c d e) (divmod 7 3) (list a b c d e))\n           (mv-let (a b) 99 (list a b))\n           (mv-let () (divmod 9 2) 'discarded)\n           (+ (divmod 17 5) 10)\n           (let ((x (divmod 17 5))) x)\n           (if (values nil 123) 'bad 'good)\n           (if (values 1 nil) 'good 'bad)\n           ((lambda (s) s) (values 88 99))\n           (and (values 1 nil) (values 2 3))\n           (or (values nil 5) (values 7 8))\n           (mv-let (a b c) (tail-chain t 5) (list a b c))\n           (mv-let (a b c) (tail-chain nil 5) (list a b c))\n           (mv-let (a b c) (funcall (lambda (k) (values k (* k 2) (* k 3))) 4) (list a b c))\n           (mv-let (q r) (apply divmod '(23 6)) (list q r))\n           (mv-let (x y z) (catch-mv 1) (list x y z))\n           (mv-let (x y z) (catch-mv 0) (list x y z))\n           (mv-let (z s s1) (tco-mv 20000 0) (list z s s1))\n           (let ((x 1)) (let ((x (values 2 3)) (y x)) (list x y)))\n           (let* ((x 1) (y (values (+ x 1) 3)) (x y)) (list x y))\n           (let ((x 1)) (par-let ((x (values 2 3)) (y x)) (list x y))))",
	[]any{
		[]any{3, 2},
		[]any{10, 11, 12, 13},
		[]any{nil, nil},
		[]any{42, nil, nil},
		[]any{10, 11},
		[]any{2, 1, nil, nil, nil},
		[]any{99, nil},
		alSym("discarded"),
		13,
		3,
		alSym("good"),
		alSym("good"),
		88,
		2,
		7,
		[]any{5, 0, 5},
		[]any{-1, -2, -3},
		[]any{4, 8, 12},
		[]any{3, 5},
		[]any{11, 22, 33},
		[]any{44, 55, 66},
		[]any{0, 200010000, 200010001},
		[]any{2, 1},
		[]any{2, 2},
		[]any{2, 1},
	},
	env,
)
	return alAnd(
		ok1,
		func() any {
			return alAnd(
				xaeAssertRun("mv-top", "(values 101 202 303)", 101, xaeMakeEnv()),
				func() any {
					return alAnd(
						xaeAssertRun("mv-empty", "(values)", nil, xaeMakeEnv()),
						func() any {
							return func() any {
								c := xaeTryCall(env1, "divmod", []any{17, 5})
								return alAnd(alHead(c), func() any { return xaeAssertOk("mv-call", alTail(c), 3) })
							}()
						},
					)
				},
			)
		},
	)
}

// Suite 3: 61-Bit Signed Fixnum & Bitwise (fx)
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeTestFx() any {
	max61 := 1152921504606846975
	min61 := -1152921504606846976
	return alAnd(
		xaeAssertRun(
			"fx-main",
			"(list\n           (fx+ 10 25)\n           (fx+ 1152921504606846975 1)\n           (fx- -1152921504606846976 1)\n           (fx- 42)\n           (fx- -1152921504606846976)\n           (fx* 1152921504606846975 2)\n           (fx/ -7 2)\n           (fxmod -7 2)\n           (fx/ 7 -2)\n           (fxmod 7 -2)\n           (fx< -5 3) (fx< 3 -5)\n           (fx> 5 3) (fx> 3 5)\n           (fx<= 3 3) (fx<= 4 3)\n           (fx>= 3 3) (fx>= 2 3)\n           (fx= 7 7) (fx= 7 8)\n           (fxand -1 255)\n           (fxand 12 10)\n           (fxor 12 10)\n           (fxxor 12 10)\n           (fxxor -1 0)\n           (fxshl 1 60)\n           (fxshl 1 61)\n           (fxshl 1 64)\n           (fxshr -16 2)\n           (fxshr -1 60)\n           (fxshr -1152921504606846976 60)\n           (fxshr 1152921504606846975 59)\n           (funcall fx- 19)\n           (funcall fx- 19 7))",
			[]any{
				35,
				min61,
				max61,
				-42,
				min61,
				-2,
				-4,
				1,
				-4,
				-1,
				true,
				nil,
				true,
				nil,
				true,
				nil,
				true,
				nil,
				true,
				nil,
				255,
				8,
				14,
				6,
				-1,
				min61,
				0,
				1,
				-4,
				-1,
				-1,
				1,
				-19,
				12,
			},
			xaeMakeEnv(),
		),
		func() any {
			return alAnd(
				xaeAssertErr("fx-div0", "(fx/ 1 0)", xaeMakeEnv()),
				func() any {
					return alAnd(
						xaeAssertErr("fx-mod0", "(fxmod 1 0)", xaeMakeEnv()),
						func() any {
							return xaeAssertErr("fx-badtype", "(fx+ \"a\" 1)", xaeMakeEnv())
						},
					)
				},
			)
		},
	)
}

// Suite 4: Dispatch Special Form (case)
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeTestCase() any {
	return xaeAssertRun(
		"case-main",
		"(defun bump (x) (send (self) 'key-eval) x)\n     (let ((r1 (case (bump 2) ((1) 'one) ((2 3) 'two-or-three) (else 'other)))\n           (eval-count (if (and (equal (recv-timeout 0) '(ok . key-eval)) (null (recv-timeout 0))) 1 0))\n           (r2 (case 'beta ((alpha) 1) ((beta gamma) 2) (t 3)))\n           (r3 (case \"hi\" ((\"lo\") 10) ((\"mid\" \"hi\") 20) (else 30)))\n           (r4 (case 999 ((1 2) 'a) (else 'fallback-else)))\n           (r5 (case 999 ((1 2) 'a) (t 'fallback-t)))\n           (r6 (case 999 ((1 2) 'a) ((3 4) 'b)))\n           (r7 (case #(1 2) ((#(1 2)) 'vec-hit) (else 'miss)))\n           (r8 (case 't (((1) 2) 'no) ((t) 'matched-t-sym) (else 'miss)))\n           (r9 (mv-let (a b) (case 1 ((1) (values 10 20)) (else (values 0 0))) (list a b)))\n           (r10 (case nil (() 'empty-list-no-match) ((nil) 'matched-nil) (else 'miss)))\n           (r11 (case 0 (0 'single-zero) (1 'single-one) (else 'miss))))\n       (list eval-count r1 r2 r3 r4 r5 r6 r7 r8 r9 r10 r11))",
		[]any{
			1,
			alSym("two-or-three"),
			2,
			20,
			alSym("fallback-else"),
			alSym("fallback-t"),
			nil,
			alSym("vec-hit"),
			alSym("matched-t-sym"),
			[]any{10, 20},
			alSym("matched-nil"),
			alSym("single-zero"),
		},
		xaeMakeEnv(),
	)
}

// Suite 5: Pure Immutable Persistent Maps (pmap)
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeTestPmap() any {
	return alAnd(
		xaeAssertRun(
			"pmap-main",
			"(let* ((m0 (make-map))\n              (m1 (map-put m0 42 \"forty-two\"))\n              (m2 (map-put m1 \"str-key\" 100))\n              (m3 (map-put m2 'sym-key 'sym-val))\n              (m4 (map-put m3 (list 1 2) 'pair-val))\n              (m5 (map-put m4 #(3 4) 'vec-val))\n              (m6 (map-put m5 'nil-val-key nil))\n              (m7 (map-put m6 (list 1 2) 'pair-val-2))\n              (m8 (map-del m7 'sym-key))\n              (m9 (map-del m8 'sym-key))\n              (branch-a (map-put m1 'k 'a))\n              (branch-b (map-put m1 'k 'b))\n              (ord1 (map-put (map-put (map-put (make-map) 'a 1) 'b 2) #(9) '(x y)))\n              (ord2 (map-del (map-put (map-put (map-put (map-put (make-map) #(9) '(x y)) 'b 2) 'tmp 99) 'a 1) 'tmp))\n              (outer (map-put (make-map) ord1 'found-map-key))\n              (pid-map (map-put (make-map) (make-pid 2 7) 'pid-val))\n              (ks (map-keys m8)))\n         (list\n           (mapp m0) (mapp nil) (mapp '(1 2)) (if m0 'truthy 'falsy)\n           (format-sexp m0) (format-sexp m6) (format-sexp (list m8))\n           (map-len m0) (map-has m0 42)\n           (map-len m1) (map-get m1 \"str-key\")\n           (map-get m6 (list 1 2)) (map-get m7 (list 1 2))\n           (map-get branch-a 'k) (map-get branch-b 'k) (map-has m1 'k)\n           (map-get m7 42)\n           (map-get m7 \"str-key\")\n           (map-get m7 (vec 3 4))\n           (map-has m7 'nil-val-key) (map-get m7 'nil-val-key)\n           (map-has m7 'absent) (map-get m7 'absent)\n           (map-len m7) (map-len m8) (map-len m9)\n           (map-has m7 'sym-key) (map-has m8 'sym-key)\n           (length ks) (not (null (member #(3 4) ks)))\n           (equal ord1 ord2)\n           (equal branch-a branch-b)\n           (map-get outer ord2)\n           (map-get pid-map (make-pid 2 7))))",
			[]any{
				true,
				nil,
				nil,
				alSym("truthy"),
				"#<map:0>",
				"#<map:6>",
				"(#<map:5>)",
				0,
				nil,
				1,
				nil,
				alSym("pair-val"),
				alSym("pair-val-2"),
				alSym("a"),
				alSym("b"),
				nil,
				"forty-two",
				100,
				alSym("vec-val"),
				true,
				nil,
				nil,
				nil,
				6,
				5,
				5,
				true,
				nil,
				5,
				true,
				true,
				nil,
				alSym("found-map-key"),
				alSym("pid-val"),
			},
			xaeMakeEnv(),
		),
		func() any {
			return alAnd(
				xaeAssertRun(
					"pmap-stress",
					"(defun pmap-put-loop (m i n)\n         (if (fx>= i n) m\n           (pmap-put-loop (map-put m (list 'k i) (fx* i i)) (fx+ i 1) n)))\n       (defun pmap-del-loop (m j n)\n         (if (fx>= j n) m\n           (pmap-del-loop (map-del m (list 'k (fx* j 2))) (fx+ j 1) n)))\n       (let* ((snap (pmap-put-loop (make-map) 0 500))\n              (m (pmap-del-loop snap 0 250)))\n         (list (map-len snap) (map-len m)\n               (map-get snap '(k 0)) (map-has m '(k 0))\n               (map-get snap '(k 498)) (map-has m '(k 498))\n               (map-get m '(k 499)) (map-get snap '(k 499))\n               (length (map-keys m))))",
					[]any{500, 250, 0, nil, 248004, nil, 249001, 249001, 250},
					xaeMakeEnv(),
				),
				func() any {
					return alAnd(
						xaeAssertErr("pmap-badtype", "(map-get '(1) 'a)", xaeMakeEnv()),
						func() any {
							return alAnd(
								xaeAssertErr("pmap-no-tbl", "(make-tbl)", xaeMakeEnv()),
								func() any {
									return xaeAssertErr("pmap-no-tblp", "(tblp nil)", xaeMakeEnv())
								},
							)
						},
					)
				},
			)
		},
	)
}

// Suite 6: Pure Immutable Byte Operations (bytes)
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeTestBytes() any {
	tmp := alCat("/tmp/xae_bytes_", alStr(sysTimeNs()), ".bin")
	code := alCat("(let* ((orig (bytes-concat (list (bytes-byte 127) \"ELF\" (bytes-u32 0) (bytes-u64 72623859790382856))))\n                         (patched (bytes-patch-u32 orig 4 -1))\n                         (w (bytes-write-file patched \"", tmp, "\" 493))\n                         (st (sys-stat \"", tmp, "\"))\n                         (raw (read-file \"", tmp, "\"))\n                         (code (bytes-concat (list (bytes-byte 72) (bytes-byte 137) (bytes-byte 229) (bytes-byte 195))))\n                         (raw-c3a9 (bytes-concat (list (bytes-byte 195) (bytes-byte 169)))))\n                    (list\n                      (string-length orig)\n                      (string-length patched)\n                      (char-code-at orig 4) (char-code-at orig 7)\n                      (char-code-at patched 4) (char-code-at patched 7)\n                      (equal orig patched)\n                      (bytes-u32-at orig 4)\n                      (bytes-u32-at patched 4)\n                      (bytes-u64-at patched 8)\n                      (equal raw patched)\n                      (fxand (nth 2 st) 511)\n                      (string-length code) (char-code-at code 0) (char-code-at code 3)\n                      (string-length raw-c3a9) (char-code-at raw-c3a9 0) (char-code-at raw-c3a9 1)\n                      (bytes-concat nil)\n                      w))")
	ok := alAnd(
		xaeAssertRun(
			"bytes-main",
			code,
			[]any{
				16,
				16,
				0,
				0,
				255,
				255,
				nil,
				0,
				4294967295,
				72623859790382856,
				true,
				493,
				4,
				72,
				195,
				2,
				195,
				169,
				"",
				true,
			},
			xaeMakeEnv(),
		),
		func() any {
			return alAnd(
				xaeAssertErr("bytes-patch-short", "(bytes-patch-u32 \"abc\" 0 1)", xaeMakeEnv()),
				func() any {
					return alAnd(
						xaeAssertErr("bytes-patch-neg", "(bytes-patch-u32 \"abcd\" -1 1)", xaeMakeEnv()),
						func() any {
							return alAnd(
								xaeAssertErr("bytes-patch-oob", "(bytes-patch-u32 \"abcd\" 1 1)", xaeMakeEnv()),
								func() any {
									return alAnd(
										xaeAssertErr("bytes-u32at-oob", "(bytes-u32-at \"abc\" 0)", xaeMakeEnv()),
										func() any {
											return alAnd(
												xaeAssertErr("bytes-u64at-oob", "(bytes-u64-at \"abcdefg\" 0)", xaeMakeEnv()),
												func() any {
													return alAnd(
														xaeAssertErr("bytes-no-buf", "(make-buf)", xaeMakeEnv()),
														func() any {
															return xaeAssertErr("bytes-no-bufp", "(bufp nil)", xaeMakeEnv())
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
	sysUnlink(tmp)
	return ok
}

// Suite 7: Zero-Alloc String Builtins (str)
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeTestStr() any {
	return alAnd(
		xaeAssertRun(
			"str-main",
			"(list\n         (char-code-at \"ABC\" 0)\n         (char-code-at \"ABC\" 2)\n         (char-code-at \"ABC\" -1)\n         (char-code-at \"ABC\" -3)\n         (string-eq-at \"hello world\" 0 \"hello\")\n         (string-eq-at \"hello world\" 6 \"world\")\n         (string-eq-at \"hello world\" 6 \"worlds\")\n         (string-eq-at \"hello world\" -1 \"h\")\n         (string-eq-at \"hello\" 5 \"\")\n         (string-eq-at \"hello\" 6 \"\")\n         (string-find \"abracadabra\" \"abra\" 0)\n         (string-find \"abracadabra\" \"abra\" 1)\n         (string-find \"abracadabra\" \"abra\" -10)\n         (string-find \"abracadabra\" \"xyz\" 0)\n         (string-find \"abracadabra\" \"abra\" 8)\n         (string-join '(\"a\" \"b\" \"c\") \"-\")\n         (string-join '(\"solo\") \",\")\n         (string-join nil \",\"))",
			[]any{65, 67, 67, 65, true, true, nil, nil, true, nil, 0, 7, 0, -1, -1, "a-b-c", "solo", ""},
			xaeMakeEnv(),
		),
		func() any {
			return alAnd(
				xaeAssertErr("str-oob-pos", "(char-code-at \"ab\" 2)", xaeMakeEnv()),
				func() any {
					return xaeAssertErr("str-oob-neg", "(char-code-at \"ab\" -3)", xaeMakeEnv())
				},
			)
		},
	)
}

// Suite 8: Visibility Special Forms (vis)
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeTestVis() any {
	env := xaeMakeEnv()
	ok1, env1 := xaeAssertRunEx(
	"vis-main",
	"(export public-fn another-fn)\n         (defun-local secret-helper (x) (+ x 100))\n         (defun public-fn (x) (secret-helper (* x 2)))\n         (list (export foo bar) (public-fn 7) (secret-helper 5))",
	[]any{nil, 114, 105},
	env,
)
	return alAnd(
		ok1,
		func() any {
			return func() any {
				c1 := xaeTryCall(env1, "public-fn", []any{10})
				c2 := xaeTryCall(env1, "secret-helper", []any{10})
				return alAnd(
					alHead(c1),
					func() any {
						return alAnd(
							xaeAssertOk("vis-c1", alTail(c1), 120),
							func() any {
								return alAnd(alHead(c2), func() any { return xaeAssertOk("vis-c2", alTail(c2), 110) })
							},
						)
					},
				)
			}()
		},
	)
}

// Suite 9: In-Process JIT Builtin (jit)
// Self-test helper asserting that evaluating source fails with an error message containing an expected substring.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeAssertErrMsg(label any, src any, substr any, genv any) any {
	r := xaeTryRun(src, genv)
	if ((alHead(r) == nil) && stringp(alTail(r)) && (stringFind(alTail(r), substr, 0) >= 0)) {
		return true
	} else {
		print("FAIL", label, "EXPECTED ERR CONTAINING:", substr, "GOT:", xaeFormatSexp(r))
		return nil
	}
}

// Suite 9 self-test verifying xa-jit-call isolation, nested JIT calls, and rejection of host builtins/defvar.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeTestJit() any {
	return alAnd(
		xaeAssertRun(
			"jit-main",
			"(defun outer-val () 999)\n       (let* ((prog '((defun outer-val () 1)\n                      (defun-local helper (a b) (fx+ a b))\n                      (export entry)\n                      (defun entry (v k)\n                        (mv-let (x y) (values (vec-ref v 0) (helper (vec-ref v 1) k))\n                          (let ((m (map-put (make-map) 'sum (fx+ x y))))\n                            (list x y (outer-val) (map-get m 'sum)))))))\n              (jit-res (xa-jit-call prog \"entry\" (list #(10 20) 5)))\n              (nested-jit (xa-jit-call\n                            '((defun run (n)\n                                (xa-jit-call '((defun sq (z) (* z z))) \"sq\" (list n))))\n                            \"run\"\n                            '(9)))\n              (sym-arg-jit (xa-jit-call '((defun id (x) x)) \"id\" '(hello))))\n         (list jit-res (outer-val) nested-jit sym-arg-jit))",
			[]any{[]any{10, 25, 1, 35}, 999, 81, alSym("hello")},
			xaeMakeEnv(),
		),
		func() any {
			return alAnd(
				xaeAssertErrMsg(
					"jit-no-host-sys-exec",
					"(xa-jit-call '() \"sys-exec\" '((\"/bin/sh\" \"-c\" \"echo pwn\") \"\"))",
					"Unknown user function in xa-jit-call",
					xaeMakeEnv(),
				),
				func() any {
					return alAnd(
						xaeAssertErrMsg(
							"jit-no-host-read-file",
							"(xa-jit-call '() \"read-file\" '(\"/etc/passwd\"))",
							"Unknown user function in xa-jit-call",
							xaeMakeEnv(),
						),
						func() any {
							return alAnd(
								xaeAssertErrMsg(
									"jit-no-host-write-file",
									"(xa-jit-call '() \"write-file\" '(\"/tmp/xae_pwn_blocked\" \"x\"))",
									"Unknown user function in xa-jit-call",
									xaeMakeEnv(),
								),
								func() any {
									return alAnd(
										xaeAssertErrMsg(
											"jit-no-defvar",
											"(xa-jit-call '((defvar myexec sys-exec)) \"myexec\" '((\"/bin/sh\" \"-c\" \"echo pwn\") \"\"))",
											"Pure error",
											xaeMakeEnv(),
										),
										func() any {
											return xaeAssertErrMsg(
												"jit-unknown-user-fn",
												"(xa-jit-call '((defun foo (x) x)) \"bar\" '(1))",
												"Unknown user function in xa-jit-call",
												xaeMakeEnv(),
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
}

// Suite 10: Erlang-Style Multicore Actors (actor)
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeTestActor() any {
	env := xaeMakeEnv()
	return alAnd(
		xaeAssertRun(
			"actor-main",
			"(defun worker-sq (reply-to tag n)\n           (send reply-to (list tag (self) (map-put (make-map) 'sq (fx* n n)))))\n         (defun waiter-normal (parent)\n           (send parent (cons 'ready (self)))\n           (let ((cmd (recv)))\n             (send parent (cons 'done cmd))))\n         (defun waiter-crash (parent)\n           (send parent (cons 'ready-crash (self)))\n           (recv)\n           (error \"intentional-actor-crash\"))\n         (defun collect-sq (cnt acc)\n           (if (fx>= cnt 4)\n             acc\n             (let ((msg (recv)))\n               (collect-sq (fx+ cnt 1)\n                 (map-put acc (car msg) (map-get (car (cdr (cdr msg))) 'sq))))))\n         (let* ((me (self))\n                (p-manual (make-pid 0 1))\n                (p-other (make-pid 3 42))\n                (s1 (send me 'ping))\n                (r1 (recv))\n                (s2 (send me nil))\n                (r2 (recv-timeout 500))\n                (s3 (send me 123))\n                (r3 (recv-timeout 500))\n                (r-to (recv-timeout 15))\n                (w1 (spawn worker-sq (list me 'w1 3)))\n                (w2 (spawn worker-sq (list me 'w2 4)))\n                (w3 (spawn worker-sq (list me 'w3 5)))\n                (w4 (spawn worker-sq (list me 'w4 6)))\n                (acc (collect-sq 0 (make-map))))\n           (let* ((pn (spawn waiter-normal (list me)))\n                  (rdy-n (recv))\n                  (m-ok-n (monitor pn)))\n             (send pn 'go)\n             (let* ((done-n (recv))\n                    (down-n (recv))\n                    (pe (spawn waiter-crash (list me)))\n                    (rdy-e (recv))\n                    (m-ok-e (monitor pe)))\n               (send pe 'boom)\n               (let* ((down-e (recv))\n                      (m-ok-dead (monitor pn))\n                      (down-dead (recv))\n                      (ghost (make-pid 0 9999))\n                      (m-ok-ghost (monitor ghost))\n                      (down-ghost (recv)))\n                 (list\n                   (pidp me) (pidp nil) (if me 'truthy 'falsy)\n                   (equal me p-manual) (equal me p-other)\n                   (format-sexp me) (format-sexp p-other)\n                   s1 r1 s2 r2 s3 r3 (format-sexp r3) r-to\n                   (map-get acc 'w1) (map-get acc 'w2) (map-get acc 'w3) (map-get acc 'w4)\n                   (equal (cdr rdy-n) pn) m-ok-n done-n\n                   (equal down-n (list 'down pn 'normal))\n                   (equal (cdr rdy-e) pe) m-ok-e\n                   (equal down-e (list 'down pe 'error))\n                   m-ok-dead (equal down-dead (list 'down pn 'noproc))\n                   m-ok-ghost (equal down-ghost (list 'down ghost 'noproc)))))))",
			[]any{
				true,
				nil,
				alSym("truthy"),
				true,
				nil,
				"#<pid:0.1>",
				"#<pid:3.42>",
				alSym("ping"),
				alSym("ping"),
				nil,
				alCons(alSym("ok"), nil),
				123,
				alCons(alSym("ok"), 123),
				"(ok . 123)",
				nil,
				9,
				16,
				25,
				36,
				true,
				true,
				alCons(alSym("done"), alSym("go")),
				true,
				true,
				true,
				true,
				true,
				true,
				true,
				true,
			},
			env,
		),
		func() any {
			return alAnd(
				xaeAssertErr("actor-send-clo", "(send (self) (lambda (x) x))", env),
				func() any {
					return alAnd(
						xaeAssertErr("actor-send-nest", "(send (self) (list 1 (vec (lambda (x) x))))", env),
						func() any {
							return alAnd(
								xaeAssertErr("actor-send-map", "(send (self) (map-put (make-map) 'f (lambda (x) x)))", env),
								func() any {
									return alAnd(
										xaeAssertErr("actor-spawn-clo", "(spawn (lambda (x) x) (list (lambda (y) y)))", env),
										func() any {
											return xaeAssertErr("actor-spawn-bad", "(spawn 123 nil)", env)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
}

// Suite 11: Real 2-Process Loopback TCP Distributed Messaging (dist)
// Needs env ALIEN_NODE_COOKIE (>= 16 bytes, `make test` generates one); the child process inherits it via sys-exec.
// Helper worker executed in child OS process via `--dist-node2 <p1> <p2> <echo-lid>`
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeRunDistNode2(p1Str any, p2Str any, elidStr any) any {
	env2 := xaeMakeEnv()
	code := alCat("(let* ((ok-l (node-listen 2 ", p2Str, "))\n                         (ok-c (node-connect 1 \"127.0.0.1\" ", p1Str, "))\n                         (raw-bin (bytes-concat (list (bytes-u32 -1) (bytes-byte 195) (bytes-byte 169))))\n                         (pm (map-put (map-put (make-map) 'k1 #(10 20)) \"bin\" raw-bin))\n                         (payload (list 'hello 1000000000000000000000123456789 nil (cons 'dot 99) pm (self) \"dist-utf8-ok\"))\n                         (target-main (make-pid 1 1))\n                         (target-echo (make-pid 1 ", elidStr, ")))\n                    (send target-main (list 'ready-n2 (self) ", p2Str, "))\n                    (let ((ack (recv-timeout 5000)))\n                      (send target-echo (cons (self) payload))\n                      (send target-main (list 'direct-hi (self) 777))\n                      (let ((reply (recv-timeout 5000)))\n                        (list ok-l ok-c (format-sexp (self)) (car ack)\n                              (car reply) (car (cdr reply))\n                              (equal (car (cdr (cdr (cdr reply)))) payload)\n                              (string-length (map-get (nth 4 (car (cdr (cdr (cdr reply))))) \"bin\"))\n                              (char-code-at (map-get (nth 4 (car (cdr (cdr (cdr reply))))) \"bin\") 4)\n                              (char-code-at (map-get (nth 4 (car (cdr (cdr (cdr reply))))) \"bin\") 5)))))")
	r := xaeTryRun(code, env2)
	errUnconn := xaeTryRun("(send (make-pid 99 1) 'nope)", env2)
	if (alTruthy(alHead(r)) &&
		(alHead(errUnconn) == nil) &&
		alEqual(alTail(r), []any{true, true, "#<pid:2.1>", alSym("ok"), alSym("ok"), alSym("echo-from"), true, 6, 195, 169})) {
		print("DIST_NODE2_PASS")
		return 0
	} else {
		print("DIST_NODE2_FAIL", xaeFormatSexp(r), xaeFormatSexp(errUnconn))
		return 1
	}
}

// Helper actor thread invoking the evaluator binary with --dist-node2 via sys-exec and reporting its result to parent.
// !caps: (!exec !actors)
func xaeDistChildRunner(parent any, exe any, p1S any, p2S any, elidS any) any {
	res := sysExec([]any{exe, "--dist-node2", p1S, p2S, elidS}, "")
	return send(parent, alCons(alSym("child-done"), res))
}

// Ports are chosen below the kernel ephemeral range (32768-60999) so outgoing
// connections cannot steal them; a bind collision is retried on a fresh port pair.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeTestDist() any {
	return xaeTestDistTry(3)
}

// Retries Suite 11 distributed loopback TCP tests up to left times on fresh non-ephemeral port pairs.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeTestDistTry(left any) any {
	if alTruthy(xaeTestDistAt(alWrap((19000 + alMod(alShr(sysTimeNs(), 7), 990))))) {
		return true
	} else if (left > 1) {
		return xaeTestDistTry(alWrap((left - 1)))
	} else {
		return nil
	}
}

// Executes one 2-process loopback TCP actor round-trip test using ports base and base+1.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeTestDistAt(base any) any {
	exe := alHead(sysArgv())
	p1 := base
	p2 := alWrap((base + 1))
	p1S := alStr(p1)
	p2S := alStr(p2)
	env1 := xaeMakeEnv()
	initOk, initVal, env2 := xaeTryRunEx(
	alCat("(defun remote-echo ()\n             (let ((msg (recv)))\n               (let ((reply-to (car msg))\n                     (payload (cdr msg)))\n                 (send reply-to (list 'echo-from (self) payload)))))\n           (let* ((ok-l (node-listen 1 ", p1S, "))\n                  (me1 (self))\n                  (echo-pid (spawn remote-echo nil)))\n             (list ok-l (format-sexp me1) echo-pid))"),
	env1,
)
	if (!alTruthy(initOk)) {
		print("FAIL dist-init", initVal)
		return nil
	} else {
		okL := nth(0, initVal)
		me1S := nth(1, initVal)
		echoPid := nth(2, initVal)
		elidS := alStr(xaePidLocalId(echoPid))
		driver := spawn(xaeDistChildRunner, []any{self(), exe, p1S, p2S, elidS})
		n2Ok, n2Val, env3 := xaeTryRunEx(
	"(let ((m1 (recv-timeout 5000)))\n                 (if (and (pairp m1) (pairp (cdr m1)) (eq (car (cdr m1)) 'ready-n2))\n                   (let* ((rpid (nth 1 (cdr m1)))\n                          (rport (nth 2 (cdr m1)))\n                          (ok-c (node-connect 2 \"127.0.0.1\" rport)))\n                     (send rpid 'go-n2)\n                     (let ((direct (recv-timeout 5000)))\n                       (list ok-c direct)))\n                   (list 'bad-m1 m1)))",
	env2,
)
		childMsg := recvTimeout(5000)
		cOk := (pairp(childMsg) &&
			pairp(alTail(childMsg)) &&
			alEq(alHead(alTail(childMsg)), alSym("child-done")))
		cRes := func() any { if alTruthy(cOk) { return alTail(alTail(childMsg)) }; return nil }()
		cRc := func() any { if alTruthy(cOk) { return nth(0, cRes) }; return -1 }()
		cOut := func() any { if alTruthy(cOk) { return nth(1, cRes) }; return "" }()
		return alAnd(
			xaeAssertOk("dist-ok-l", okL, true),
			func() any {
				return alAnd(
					xaeAssertOk("dist-me1", me1S, "#<pid:1.1>"),
					func() any {
						return alAnd(
							xaeAssertOk(
								"dist-n1-rx",
								alAnd(n2Ok, func() any { return n2Val }),
								[]any{true, alCons(alSym("ok"), []any{alSym("direct-hi"), makePid(2, 1), 777})},
							),
							func() any {
								return alAnd(
									xaeAssertOk("dist-child-rc", cRc, 0),
									func() any {
										return alAnd(
											xaeAssertOk("dist-child-out", (stringFind(cOut, "DIST_NODE2_PASS", 0) >= 0), true),
											func() any {
												return xaeAssertErr("dist-unconn", "(send (make-pid 99 1) 'nope)", env3)
											},
										)
									},
								)
							},
						)
					},
				)
			},
		)
	}
}

// Suite 12: OS Builtins (sys)
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeTestSys() any {
	dir := alCat("/tmp/xae_sys_", alStr(sysTimeNs()))
	f1 := alCat(dir, "/alpha.txt")
	f2 := alCat(dir, "/beta.txt")
	code := alCat("(let* ((av (sys-argv))\n                         (t0 (sys-time-ns))\n                         (mk (sys-mkdir \"", dir, "\"))\n                         (st-d (sys-stat \"", dir, "\"))\n                         (wf (write-file \"", f1, "\" \"hello-sys\"))\n                         (st-f (sys-stat \"", f1, "\"))\n                         (rd1 (sys-readdir \"", dir, "\"))\n                         (rn (sys-rename \"", f1, "\" \"", f2, "\"))\n                         (st-old (sys-stat \"", f1, "\"))\n                         (st-new (sys-stat \"", f2, "\"))\n                         (rd2 (sys-readdir \"", dir, "\"))\n                         (ex (sys-exec '(\"/bin/cat\") \"pipe-ok\"))\n                         (ul (sys-unlink \"", f2, "\"))\n                         (st-gone (sys-stat \"", f2, "\"))\n                         (t1 (sys-time-ns)))\n                    (list\n                      (and (pairp av) (stringp (car av)))\n                      mk\n                      (nth 3 st-d)\n                      wf\n                      (nth 0 st-f)\n                      (nth 3 st-f)\n                      (not (null (member \"alpha.txt\" rd1)))\n                      rn\n                      st-old\n                      (nth 0 st-new)\n                      (not (null (member \"beta.txt\" rd2)))\n                      ex\n                      ul\n                      st-gone\n                      (>= t1 t0)))")
	ok := xaeAssertRun(
		"sys-main",
		code,
		[]any{
			true,
			true,
			true,
			true,
			9,
			nil,
			true,
			true,
			nil,
			9,
			true,
			[]any{0, "pipe-ok", ""},
			true,
			nil,
			true,
		},
		xaeMakeEnv(),
	)
	sysUnlink(f1)
	sysUnlink(f2)
	sysExec([]any{"/bin/rmdir", dir}, "")
	return ok
}

// Suite 13: Wave 1-3 Builtins, pvec, defstruct, match & sequential pmap (v2)
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeTestV2() any {
	return alAnd(
		xaeAssertRun(
			"v2-main",
			"(defstruct xpt x y)\n       (defstruct tpt (x i64) (y i64))\n       (defstruct tbox (val i64))\n       (defstruct lpt (a b))\n       (defun typed-add ((x i64) (y i64)) -> i64 (+ x y))\n       (defun-local typed-scale ((p tpt) (k i64)) -> i64 (fx* (tpt-x p) k))\n       (defun msum (xs acc)\n         (match xs\n           (nil acc)\n           ((cons h tl) (msum tl (fx+ acc h)))))\n       (let* ((sl (slice (slice \"xxFooBarzz\" 2 8) 3 6))\n              (mp (map-from-pairs '((a . 1) (b . 2))))\n              (mm (map-merge mp (map-from-pairs '((b . 9) (c . 3)))))\n              (va (f64-vec-from-list (list (f64 \"1.5\") 2)))\n              (vb (f64-vec-from-list '(4 5)))\n              (pv (pvec-push (pvec-push (pvec-empty) 10) 20))\n              (pv2 (pvec-set pv 0 99))\n              (pt (make-xpt 3 4))\n              (tp (make-tpt 5 6))\n              (tb (make-tbox 42))\n              (lp (make-lpt 8 9)))\n         (list\n           (bytes-skip-ws \"  \\tfoo\" 0)\n           (bytes-scan-atom \"foo(bar)\" 0)\n           (bytes-find-byte \"hello\" 0 108)\n           (bytes-find-byte \"hello\" 0 122)\n           (bytes-i64-at (bytes-u64 -7) 0)\n           (slicep sl) (slice-len sl) (slice-ref sl -1)\n           (slice-to-string sl) (slice-to-symbol sl) (slice-eq sl \"Bar\")\n           (map-get mm 'a) (map-get mm 'b) (map-get mm 'c)\n           (f64p (f64 1)) (f64->int (f64 \"3.9\")) (f64->str (f64sqrt (f64 \"2.25\")))\n           (f64->str (f64/ (f64- (f64* (f64+ (f64 1) (f64 2)) (f64 3)) (f64 1)) (f64 4)))\n           (f64< (f64 1) (f64 2)) (f64> (f64 2) (f64 1)) (f64= (f64 2) (f64 \"2.0\"))\n           (f64-vec-len va) (f64->str (f64-vec-ref va 0)) (f64->str (f64-vec-dot va vb))\n           (pvecp pv) (pvec-len pv) (pvec-ref pv 0) (pvec-ref pv2 0) (pvec-ref pv2 -1)\n           (pmap (lambda (x) (fx* x x)) '(1 2 3 4))\n           (xpt-p pt) (xpt-x (xpt-with-x pt 7))\n           (tpt-p tp) (tpt-y tp) (tbox-p tb) (tbox-val tb) (lpt-p lp) (lpt-b lp)\n           (typed-add 10 20) (typed-scale tp 3)\n           (match pt ((xpt a b) (fx+ a b)) (_ 0))\n           (msum '(1 2 3 4 5) 0)))",
			[]any{
				3,
				3,
				2,
				-1,
				-7,
				true,
				3,
				114,
				"Bar",
				alSym("bar"),
				true,
				1,
				9,
				3,
				true,
				3,
				"1.5",
				"2.0",
				true,
				true,
				true,
				2,
				"1.5",
				"16.0",
				true,
				2,
				10,
				99,
				20,
				[]any{1, 4, 9, 16},
				true,
				7,
				true,
				6,
				true,
				42,
				true,
				9,
				30,
				15,
				7,
				15,
			},
			xaeMakeEnv(),
		),
		func() any {
			return alAnd(
				xaeAssertRun(
					"v2-short-syntax",
					"(struct dpt (x i64) (y i64))\n       (def dadd ((a i64) (b i64)) -> i64 (+ a b))\n       (def- dmul2 (x) (* x 2))\n       (bind (q r) (values 7 8)\n         (let* ((dp (make-dpt q r))\n                (m0 (map 'a 10 'b 20))\n                (m1 (put m0 'c 30))\n                (m2 (del m1 'a))\n                (v0 (put #(1 2 3) 1 99))\n                (sl (slice \"hello\" 1 4)))\n           (list\n             (dpt-p dp) (dpt-x (dpt-with-x dp 9)) (dadd (dpt-x dp) (dpt-y dp)) (dmul2 6)\n             (len (map)) (len m0) (get m0 'a) (has m0 'b) (get m1 'c) (has m2 'a)\n             (at v0 1) (at v0 -1)\n             (len \"hello\") (len #(1 2 3 4)) (len '(1 2)) (len nil) (len sl)\n             (at \"hello\" 1) (at \"hello\" -1) (at '(10 20 30) 1) (at sl 0)\n             (str 42) (str (f64 \"1.5\")) (str 'abc) (str \"hi\") (str sl)\n             (sym \"foo\") (sym sl) (sym 'bar)\n             (int \"42\") (int (f64 \"3.9\")) (int 7)\n             (cat \"ab\" \"cd\") (sub \"abcdef\" 1 4) (byte \"ABC\" 1) (byte \"ABC\" -1)\n             (str (+ (f64 \"1.5\") (f64 \"2.5\")))\n             (str (- (f64 \"5.0\") (f64 \"1.5\")))\n             (str (f64- (f64 \"0.0\") (f64 \"2.5\")))\n             (str (* (f64 \"2.0\") (f64 \"3.5\")))\n             (str (/ (f64 \"7.0\") (f64 \"2.0\")))\n             (< (f64 \"1.5\") (f64 \"2.5\"))\n             (> (f64 \"2.5\") (f64 \"1.5\"))\n             (= (f64 \"2.0\") (f64 2)))))",
					[]any{
						true,
						9,
						15,
						12,
						0,
						2,
						10,
						true,
						30,
						nil,
						99,
						3,
						5,
						4,
						2,
						0,
						3,
						101,
						111,
						20,
						101,
						"42",
						"1.5",
						"abc",
						"hi",
						"ell",
						alSym("foo"),
						alSym("ell"),
						alSym("bar"),
						42,
						3,
						7,
						"abcd",
						"bcd",
						66,
						67,
						"4.0",
						"3.5",
						"-2.5",
						"7.0",
						"3.5",
						true,
						true,
						true,
					},
					xaeMakeEnv(),
				),
				func() any {
					return alAnd(
						xaeAssertRun(
							"v2-contracts-and-wave1",
							"(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n         (requires (<= lo hi))\n         (ensures (and (>= result lo) (<= result hi)))\n         (if (< x lo) lo (if (> x hi) hi x)))\n       (def abs-val ((x i64)) -> i64\n         (ensures (>= result 0))\n         (if (< x 0) (- 0 x) x))\n       (let* ((iv0 (i64-vec-make 3 10))\n              (iv1 (i64-vec-from-list '(1 2 3 4)))\n              (iv2 (i64-vec-set iv0 1 25))\n              (fv1 (f64-vec-from-list (list (f64 \"1.5\") (f64 \"2.5\"))))\n              (fv2 (f64-vec-from-list (list (f64 \"2.0\") (f64 \"4.0\"))))\n              (fv-add (f64-vec-add fv1 fv2))\n              (fv-mul (f64-vec-mul fv1 fv2))\n              (fv-sc (f64-vec-scale fv1 (f64 \"2.0\")))\n              (fv-set (f64-vec-set fv1 1 5))\n              (fv-put (put fv1 -1 9)))\n         (list\n           (clamp 5 1 10) (clamp -3 1 10) (clamp 99 1 10)\n           (abs-val -7) (abs-val 4)\n           (i64-vecp iv0) (i64-vecp '(1 2))\n           (i64-vec-len iv0) (i64-vec-ref iv2 1) (i64-vec-ref iv0 1) (i64-vec-ref iv1 -1)\n           (i64-vec-sum iv1) (i64-vec-sum iv2)\n           (len iv1) (at iv1 2) (i64-vec-ref (put iv1 0 99) 0)\n           (f64->str (f64-vec-sum fv-add))\n           (f64->str (f64-vec-sum fv-mul))\n           (f64->str (f64-vec-sum fv-sc))\n           (f64->str (f64-vec-sum fv-set))\n           (f64->str (f64-vec-ref fv-put 1))))",
							[]any{
								5,
								1,
								10,
								7,
								4,
								true,
								nil,
								3,
								25,
								10,
								4,
								10,
								45,
								4,
								3,
								99,
								"10.0",
								"13.0",
								"8.0",
								"6.5",
								"9.0",
							},
							xaeMakeEnv(),
						),
						func() any {
							return alAnd(
								xaeAssertErr(
									"v2-contract-requires-err",
									"(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n         (requires (<= lo hi))\n         (ensures (and (>= result lo) (<= result hi)))\n         (if (< x lo) lo (if (> x hi) hi x)))\n       (clamp 5 10 1)",
									xaeMakeEnvCt(),
								),
								func() any {
									return alAnd(
										xaeAssertRun(
											"v2-contract-off-by-default",
											"(def clamp ((x i64) (lo i64) (hi i64)) -> i64\n         (requires (<= lo hi))\n         (ensures (and (>= result lo) (<= result hi)))\n         (if (< x lo) lo (if (> x hi) hi x)))\n       (def bad-dec ((n i64)) -> i64 (decreases n) n)\n       (def pos ((x i64 (> x 0))) -> (i64 (> result 0)) (- x 5))\n       (list (clamp 5 10 1) (bad-dec -1) (pos 1))",
											[]any{10, -1, -4},
											xaeMakeEnv(),
										),
										func() any {
											return alAnd(
												xaeAssertErr(
													"v2-contract-ensures-err",
													"(def bad-abs ((x i64)) -> i64\n         (ensures (>= result 0))\n         x)\n       (bad-abs -5)",
													xaeMakeEnvCt(),
												),
												func() any {
													return alAnd(
														xaeAssertRun(
															"v2-data-decreases-axpy",
															"(data Expr (Lit (n i64)) (Add (a Expr) (b Expr)))\n       (def eval-expr ((e Expr)) -> i64\n         (match e\n           ((Lit n) n)\n           ((Add a b) (+ (eval-expr a) (eval-expr b)))))\n       (def sum-to ((n i64)) -> i64\n         (requires (>= n 0))\n         (decreases n)\n         (ensures (>= result 0))\n         (if (= n 0) 0 (+ n (sum-to (- n 1)))))\n       (let* ((e (Add (Lit 10) (Add (Lit 20) (Lit 12))))\n              (fv1 (f64-vec-from-list (list (f64 \"1.5\") (f64 \"2.5\"))))\n              (fv2 (f64-vec-from-list (list (f64 \"2.0\") (f64 \"4.0\"))))\n              (ax (f64-vec-axpy (f64 \"2.0\") fv1 fv2)))\n         (list\n           (expr-p e) (expr-p (Lit 1)) (expr-p #(1 2))\n           (lit-p (Lit 5)) (add-p (Lit 5)) (add-p e)\n           (lit-n (Lit 7)) (lit-n (add-a e))\n           (eval-expr e)\n           (sum-to 5)\n           (f64->str (f64-vec-sum ax))\n           (mmap-file \"/dev/null\")))",
															[]any{true, true, nil, true, nil, true, 7, 10, 42, 15, "14.0", ""},
															xaeMakeEnv(),
														),
														func() any {
															return alAnd(
																xaeAssertErr(
																	"v2-contract-decreases-err",
																	"(def bad-dec ((n i64)) -> i64\n         (decreases n)\n         n)\n       (bad-dec -1)",
																	xaeMakeEnvCt(),
																),
																func() any {
																	return alAnd(
																		xaeAssertRun(
																			"v2-adt-0field-match",
																			"(data Opt (None) (Some (val i64)))\n       (def opt-or ((o Opt) (d i64)) -> i64\n         (match o (None d) ((Some v) v)))\n       (list (opt-or (Some 42) 77) (opt-or (None) 77))",
																			[]any{42, 77},
																			xaeMakeEnv(),
																		),
																		func() any {
																			return alAnd(
																				xaeAssertErr("v2-match-dup-pvar", "(match (cons 1 2) ((cons x x) x))", xaeMakeEnv()),
																				func() any {
																					return alAnd(
																						xaeAssertErr("v2-match-dup-or-pvar", "(match (cons 1 2) ((cons (or x y) x) x))", xaeMakeEnv()),
																						func() any {
																							return alAnd(
																								xaeAssertRun(
																									"v2-match-valid-or-pvar",
																									"(match (cons 7 2) ((or (cons x 1) (cons x 2)) x) (_ 0))",
																									7,
																									xaeMakeEnv(),
																								),
																								func() any {
																									return alAnd(
																										xaeAssertErr("v2-data-dup-variant", "(data Dup (A) (A))", xaeMakeEnv()),
																										func() any {
																											return alAnd(
																												xaeAssertErr("v2-data-dup-variant-case", "(data DupCase (Foo) (foo))", xaeMakeEnv()),
																												func() any {
																													return alAnd(
																														xaeAssertErr("v2-data-redef-same-name", "(data Redef (R1)) (data Redef (R2))", xaeMakeEnv()),
																														func() any {
																															return alAnd(
																																xaeAssertRun(
																																	"v2-adt-top-t-wildcard-vs-nested",
																																	"(data FlagBox (FB (v any)) (FBEmpty))\n       (list\n         (match (FB 42) ((FBEmpty) 1) (t 2))\n         (match (FB nil) ((FB t) 1) (t 2))\n         (match (FB t) ((FB t) 1) (t 2))\n         (match 5 (t 1) (_ 2)))",
																																	[]any{2, 2, 1, 2},
																																	xaeMakeEnv(),
																																),
																																func() any {
																																	return alAnd(
																																		xaeAssertErr("v2-data-hash-collision", "(data aaaa (V1)) (data dlbz (V2))", xaeMakeEnv()),
																																		func() any {
																																			return xaeAssertErr(
																																				"v2-data-over-64-variants",
																																				"(data TooMany\n         v0 v1 v2 v3 v4 v5 v6 v7 v8 v9\n         v10 v11 v12 v13 v14 v15 v16 v17 v18 v19\n         v20 v21 v22 v23 v24 v25 v26 v27 v28 v29\n         v30 v31 v32 v33 v34 v35 v36 v37 v38 v39\n         v40 v41 v42 v43 v44 v45 v46 v47 v48 v49\n         v50 v51 v52 v53 v54 v55 v56 v57 v58 v59\n         v60 v61 v62 v63 v64)",
																																				xaeMakeEnv(),
																																			)
																																		},
																																	)
																																},
																															)
																														},
																													)
																												},
																											)
																										},
																									)
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
}

// Suite 14: Sprint 2-4 Parity (27 packed vecs, !T, !caps, with-arena, generics, refinements, :when, recv-match, module/import)
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeTestSprint234() any {
	return alAnd(
		xaeAssertRun(
			"sp234-packed-vecs",
			"(let* ((fv0 (f32-vec-make 3 (f64 \"1.5\")))\n              (fv1 (f32-vec-from-list (list 2 (f64 \"3.5\") -1)))\n              (fv2 (f32-vec-set fv1 -1 (f64 \"4.0\")))\n              (fva (f32-vec-add fv0 fv2))\n              (fvs (f32-vec-scale fv1 (f64 \"2.0\")))\n              (iv0 (i32-vec-make 2 2147483647))\n              (iv1 (i32-vec-from-list '(1 2)))\n              (iv-wrap (i32-vec-add iv0 iv1))\n              (iv-big (i32-vec-from-list '(2147483647 2147483647)))\n              (iv-d1 (i32-vec-from-list '(46341 46341)))\n              (iv-set (i32-vec-set iv1 -1 -5))\n              (uv0 (u8-vec-make 4 65))\n              (uv1 (u8-vec-from-list '(10 65 200 65 255)))\n              (uv2 (u8-vec-set uv1 -1 0)))\n         (list\n           (f32-vecp fv0) (f32-vecp uv0) (f32-vec-len fv0)\n           (f64->str (f32-vec-ref fv0 1)) (f64->str (f32-vec-ref fv2 -1))\n           (f64->str (f32-vec-ref fv1 2))\n           (f64->str (f32-vec-dot fv0 fv2))\n           (f64->str (f32-vec-sum fva))\n           (f64->str (f32-vec-sum fvs))\n           (i32-vecp iv0) (i32-vec-len iv-wrap)\n           (i32-vec-ref iv-wrap 0) (i32-vec-ref iv-wrap -1)\n           (i32-vec-ref iv-set 1)\n           (i32-vec-sum iv-big)\n           (i32-vec-dot iv-d1 iv-d1)\n           (u8-vecp uv1) (u8-vec-len uv1)\n           (u8-vec-ref uv1 -1) (u8-vec-ref uv2 4)\n           (u8-vec-find uv1 65 0) (u8-vec-find uv1 65 2) (u8-vec-find uv1 99 0)\n           (u8-vec-sum uv1)\n           (len fv0) (len iv1) (len uv1)\n           (f64->str (at fv1 1)) (at iv-set -1) (at uv1 2)\n           (i32-vec-ref (put iv1 0 77) 0) (u8-vec-ref (put uv2 0 123) 0)\n           (equal (f32-vec-from-list '(1 2)) (f32-vec-from-list '(1 2)))\n           (equal (i32-vec-from-list '(1 2)) (i32-vec-from-list '(1 3)))\n           (equal (u8-vec-from-list '(1 2)) (u8-vec-from-list '(1 2)))\n           (progn (send (self) (list fv0 iv1 uv1))\n                  (let ((m (recv)))\n                    (list (f32-vecp (nth 0 m)) (i32-vec-sum (nth 1 m)) (u8-vec-sum (nth 2 m)))))))",
			[]any{
				true,
				nil,
				3,
				"1.5",
				"4.0",
				"-1.0",
				"14.25",
				"14.0",
				"9.0",
				true,
				2,
				-2147483648,
				-2147483647,
				-5,
				4294967294,
				4294976562,
				true,
				5,
				255,
				0,
				1,
				3,
				-1,
				595,
				3,
				2,
				5,
				"3.5",
				-5,
				200,
				77,
				123,
				true,
				nil,
				true,
				[]any{true, 3, 595},
			},
			xaeMakeEnv(),
		),
		func() any {
			return alAnd(
				xaeAssertErr("sp234-u8-find-neg", "(u8-vec-find (u8-vec-from-list '(1 2)) 1 -1)", xaeMakeEnv()),
				func() any {
					return alAnd(
						xaeAssertErr("sp234-u8-find-oob", "(u8-vec-find (u8-vec-from-list '(1 2)) 1 3)", xaeMakeEnv()),
						func() any {
							return alAnd(
								xaeAssertErr("sp234-u8-oob-val", "(u8-vec-make 2 256)", xaeMakeEnv()),
								func() any {
									return alAnd(
										xaeAssertErr("sp234-i32-oob-val", "(i32-vec-from-list '(2147483648))", xaeMakeEnv()),
										func() any {
											return alAnd(
												xaeAssertErr(
													"sp234-f32-len-mis",
													"(f32-vec-dot (f32-vec-make 2 1) (f32-vec-make 3 1))",
													xaeMakeEnv(),
												),
												func() any {
													return alAnd(
														xaeAssertRun(
															"sp234-arena-caps-gen-ref-when",
															"(data (Option a) (None) (Some (val a)))\n       (data (Result a e) (Ok (val a)) (Err (err e)))\n       (struct (Box a) (val a))\n       (def mk-pos ((x i64 (> x 0))) -> (i64 (> result 0))\n         (+ x 1))\n       (def safe-opt ((o (Option i64))) -> ((Option i64) (some-p result)) (!io !fs-ro)\n         o)\n       (def dyn-apply ((f (fn (i64) i64)) (x i64)) -> i64 !dyn\n         (funcall f x))\n       (def fall ((o (Option i64))) -> i64\n         (match o\n           ((Some v) :when (> v 10) v)\n           ((Some v) (+ v 100))\n           (None -1)))\n       (def var-fall ((x i64)) -> i64\n         (match x\n           (n :when (> n 5) (* n 2))\n           (_ 0)))\n       (with-arena\n         (let (((v !f32-vec) (f32-vec-make 2 3))\n               ((bx (Box (Option i64))) (make-box (Some 12))))\n           (list\n             (mk-pos 4)\n             (some-val (safe-opt (box-val bx)))\n             (fall (box-val bx))\n             (fall (Some 3))\n             (fall (None))\n             (var-fall 7)\n             (var-fall 3)\n             (ok-p (Ok 1)) (err-p (Err \"e\"))\n             (box-p bx) (f64->int (f32-vec-sum v)))))",
															[]any{5, 12, 12, 103, -1, 14, 0, true, true, true, 6},
															xaeMakeEnv(),
														),
														func() any {
															return alAnd(
																xaeAssertErr(
																	"sp234-bad-param-ref",
																	"(def mk-pos ((x i64 (> x 0))) -> i64 x) (mk-pos 0)",
																	xaeMakeEnvCt(),
																),
																func() any {
																	return alAnd(
																		xaeAssertErr(
																			"sp234-bad-ret-ref",
																			"(def mk-bad ((x i64)) -> (i64 (> result 0)) (- x 10)) (mk-bad 5)",
																			xaeMakeEnvCt(),
																		),
																		func() any {
																			return alAnd(
																				xaeAssertErr("sp234-bad-cap", "(def f (x) (!pure !io) x)", xaeMakeEnv()),
																				func() any {
																					return alAnd(
																						xaeAssertErr("sp234-reject-pure-cap", "(def f (x) !pure x)", xaeMakeEnv()),
																						func() any {
																							return alAnd(
																								xaeAssertErr("sp234-reject-defvar", "(defvar g 1)", xaeMakeEnv()),
																								func() any {
																									return alAnd(
																										xaeAssertErr("sp234-reject-setq", "(let ((x 1)) (setq x 2))", xaeMakeEnv()),
																										func() any {
																											return alAnd(
																												xaeAssertErr("sp234-reject-while", "(while nil 1)", xaeMakeEnv()),
																												func() any {
																													return alAnd(
																														xaeAssertRun(
																															"sp234-accept-dyn-cap",
																															"(def f (g x) (!io !dyn) (funcall g x)) (f (lambda (u) (+ u 1)) 41)",
																															42,
																															xaeMakeEnv(),
																														),
																														func() any {
																															return alAnd(
																																xaeAssertErr("sp234-bad-bang", "(def f ((x !i64)) x)", xaeMakeEnv()),
																																func() any {
																																	return alAnd(
																																		xaeAssertRun(
																																			"sp234-bigint-str-idx-and-arena-depth",
																																			"(def arena-n (n) (if (= n 0) 7 (with-arena (arena-n (- n 1)))))\n       (def arena-esc (n) (if (= n 0) (return-val 9) (with-arena (arena-esc (- n 1)))))\n       (list\n         (xa-try (lambda () (string-ref \"abc\" 18446744073709551616)))\n         (xa-try (lambda () (char-code-at \"abc\" -9223372036854775809)))\n         (arena-n 64)\n         (xa-try (lambda () (arena-n 65)))\n         (catch-return (arena-esc 40))\n         (arena-n 64))",
																																			[]any{
																																				[]any{alSym("err"), "Expected integer\n"},
																																				[]any{alSym("err"), "Expected integer\n"},
																																				7,
																																				[]any{alSym("err"), "with-arena nesting depth exceeded"},
																																				9,
																																				7,
																																			},
																																			xaeMakeEnv(),
																																		),
																																		func() any {
																																			return alAnd(
																																				xaeAssertRun(
																																					"sp234-recv-match",
																																					"(data Msg (Ping (n i64)) (Pong (s str)))\n       (defun sender (p)\n         (send p (Pong \"hi\"))\n         (send p (Ping 42)))\n       (let ((me (self)))\n         (send me 1)\n         (send me 20)\n         (send me 3)\n         (let* ((a (recv-match\n                     (n :when (> n 10) n)))\n                (b (recv-match\n                     ((:after 0) 'empty)))\n                (c (recv-match\n                     (x :when (< x 5) (* x 10))\n                     ((:after 0) 'none)))\n                (d (recv-timeout 100)))\n           (spawn sender (list me))\n           (let* ((p1 (recv-match\n                        ((Ping v) :when (> v 10) v)\n                        ((:after 2000) -1)))\n                  (s1 (recv-match\n                        ((Pong s) s)\n                        ((:after 2000) \"miss\"))))\n             (list a b c d p1 s1))))",
																																					[]any{20, alSym("empty"), 10, alCons(alSym("ok"), 3), 42, "hi"},
																																					xaeMakeEnv(),
																																				),
																																				func() any {
																																					return alAnd(
																																						xaeAssertRun(
																																							"sp234-module-import",
																																							"(module Core\n         (export Pair make-pair pair-a Option None Some box-it Box make-box box-val)\n         (data (Option a) (None) (Some (val a)))\n         (struct (Box a) (val a))\n         (struct Pair (a i64) (b i64))\n         (def box-it ((x i64)) -> (Box i64) (make-box x)))\n       (module Use\n         (export run-use)\n         (import Core :only (make-pair pair-a Some None box-it box-val) :as c)\n         (import Core)\n         (def run-use ((k i64)) -> i64\n           (let* ((p (c/make-pair k 9))\n                  (bx (c/box-it (c/pair-a p)))\n                  (o (Some (box-val bx))))\n             (match o\n               ((Some v) :when (> v 0) v)\n               ((Some _) 0)\n               (None -1)))))\n       (import Use :as u)\n       (list (u/run-use 7) (u/run-use -2))",
																																							[]any{7, 0},
																																							xaeMakeEnv(),
																																						),
																																						func() any {
																																							return alAnd(
																																								xaeAssertErr(
																																									"sp234-mod-unexported",
																																									"(module A (export pub) (def priv () 1) (def pub () (priv)))\n       (module B (import A) (def f () (A/priv)))",
																																									xaeMakeEnv(),
																																								),
																																								func() any {
																																									return alAnd(
																																										xaeAssertRun(
																																											"sp234-parlet-future-pmapvec-pfold",
																																											"(module ParMod\n         (export compute)\n         (def compute ((x i64)) -> (list any)\n           (par-let (((x i64) (+ x 10))\n                     (y x))\n             (let* ((f1 (future (+ x y)))\n                    (f2 (future (+ x y)))\n                    (flazy (future (/ 1 0)))\n                    (v (pmap-vec (lambda (n) (* n 2)) #(1 2 3)))\n                    (f64s (pfold (lambda (k) k) (lambda (a b) (f64+ a b)) (f64 \"0.0\")\n                                 (f64-vec-from-list (list (f64 \"1.5\") (f64 \"2.5\")))))\n                    (f32s (pfold (lambda (k) k) (lambda (a b) (f64+ a b)) (f64 \"0.0\")\n                                 (f32-vec-from-list (list (f64 \"1.5\") (f64 \"2.5\"))))))\n               (list\n                 (+ x y)\n                 (futurep f1)\n                 (futurep flazy)\n                 (futurep 42)\n                 (functionp f1)\n                 (vecp f1)\n                 (format-sexp f1)\n                 (equal f1 f1)\n                 (equal f1 f2)\n                 (force f1)\n                 (force f1)\n                 (pfold (lambda (k) k) (lambda (a b) (cons b a)) nil '(1 2 3))\n                 (pfold (lambda (k) (+ k 1)) (lambda (a b) (+ a b)) 0 v)\n                 (pfold (lambda (k) k) (lambda (a b) (- a b)) 100 (i64-vec-from-list '(10 20 30)))\n                 (pfold (lambda (k) k) (lambda (a b) (+ a b)) 0 (i32-vec-from-list '(4 5)))\n                 (pfold (lambda (k) k) (lambda (a b) (+ a b)) 0 (u8-vec-from-list '(1 2 3)))\n                 (f64->str f64s)\n                 (f64->str f32s))))))\n       (import ParMod :only (compute))\n       (list (let ((f (future (/ 1 0)))) 42) (compute 5))",
																																											[]any{
																																												42,
																																												[]any{
																																													20,
																																													true,
																																													true,
																																													nil,
																																													nil,
																																													nil,
																																													"#<future>",
																																													true,
																																													nil,
																																													20,
																																													20,
																																													[]any{3, 2, 1},
																																													15,
																																													40,
																																													9,
																																													6,
																																													"4.0",
																																													"4.0",
																																												},
																																											},
																																											xaeMakeEnv(),
																																										),
																																										func() any {
																																											return alAnd(
																																												xaeAssertErr("sp234-force-non-future", "(force 42)", xaeMakeEnv()),
																																												func() any {
																																													return alAnd(
																																														xaeAssertErr("sp234-force-lazy-err", "(let ((f (future (/ 1 0)))) (force f))", xaeMakeEnv()),
																																														func() any {
																																															return alAnd(
																																																xaeAssertErr("sp234-call-future", "((future 1))", xaeMakeEnv()),
																																																func() any {
																																																	return alAnd(
																																																		xaeAssertErr("sp234-pmapvec-non-vec", "(pmap-vec (lambda (x) x) '(1 2))", xaeMakeEnv()),
																																																		func() any {
																																																			return alAnd(
																																																				xaeAssertErr("sp234-pfold-dotted", "(pfold (lambda (x) x) + 0 '(1 . 2))", xaeMakeEnv()),
																																																				func() any {
																																																					return alAnd(
																																																						xaeAssertRun(
																																																							"sp234-future-memo",
																																																							"(let ((f (future (vec 1 2)))) (eq (force f) (force f)))",
																																																							true,
																																																							xaeMakeEnv(),
																																																						),
																																																						func() any {
																																																							return alAnd(
																																																								xaeAssertErr("sp234-future-send-reject", "(send (self) (future 42))", xaeMakeEnv()),
																																																								func() any {
																																																									return alAnd(
																																																										xaeAssertRun(
																																																											"sp234-future-spawn-capture",
																																																											"(let ((me (self)) (f (future 42))) (spawn (lambda () (send me (force f))) nil) (recv))",
																																																											42,
																																																											xaeMakeEnv(),
																																																										),
																																																										func() any {
																																																											return alAnd(
																																																												xaeAssertErr("sp234-parlet-dup", "(par-let ((x 1) (x 2)) x)", xaeMakeEnv()),
																																																												func() any {
																																																													return xaeAssertErr("sp234-let-dup", "(let ((x 1) (x 2)) x)", xaeMakeEnv())
																																																												},
																																																											)
																																																										},
																																																									)
																																																								},
																																																							)
																																																						},
																																																					)
																																																				},
																																																			)
																																																		},
																																																	)
																																																},
																																															)
																																														},
																																													)
																																												},
																																											)
																																										},
																																									)
																																								},
																																							)
																																						},
																																					)
																																				},
																																			)
																																		},
																																	)
																																},
																															)
																														},
																													)
																												},
																											)
																										},
																									)
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
}

// Dispatches a single built-in self-test suite by short name across all 15 verification suites.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeRunSuiteByName(nm any) any {
	if alEqual(nm, "vec") {
		return xaeTestVec()
	} else if alEqual(nm, "mv") {
		return xaeTestMv()
	} else if alEqual(nm, "fx") {
		return xaeTestFx()
	} else if alEqual(nm, "case") {
		return xaeTestCase()
	} else if alEqual(nm, "pmap") {
		return xaeTestPmap()
	} else if alEqual(nm, "bytes") {
		return xaeTestBytes()
	} else if alEqual(nm, "str") {
		return xaeTestStr()
	} else if alEqual(nm, "vis") {
		return xaeTestVis()
	} else if alEqual(nm, "jit") {
		return xaeTestJit()
	} else if alEqual(nm, "actor") {
		return xaeTestActor()
	} else if alEqual(nm, "dist") {
		return xaeTestDist()
	} else if alEqual(nm, "sys") {
		return xaeTestSys()
	} else if alEqual(nm, "v2") {
		return xaeTestV2()
	} else if alEqual(nm, "sprint234") {
		return xaeTestSprint234()
	} else if alEqual(nm, "parity") {
		return xaeTestParity()
	} else {
		return nil
	}
}

// An error (or return-val unwinding) must not leave stale recursion-depth /
// pending-return-check state behind in a reused environment.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeParityStateReuse() any {
	ok, _v, env := xaeTryRunEx(
	"(def deep (n) (if (= n 0) 0 (+ 1 (deep (- n 1))))) (def tt ((n i64)) -> i64 (if (= n 0) 0 (+ 1 (tt (- n 1)))))",
	xaeMakeEnv(),
)
	return alAnd(
		ok,
		func() any {
			return alAnd(
				xaeAssertErr("par-state-1", "(deep 1000000)", env),
				func() any {
					return alAnd(
						xaeAssertErr("par-state-2", "(tt 1000000)", env),
						func() any {
							return alAnd(
								xaeAssertErr("par-state-3", "(tt \"x\")", env),
								func() any {
									return xaeAssertRun(
										"par-state-4",
										"(list (deep 3000) (tt 3000) (catch-return (+ 1 (return-val 5))))",
										[]any{3000, 3000, 5},
										env,
									)
								},
							)
						},
					)
				},
			)
		},
	)
}

// Suite 15: compiled-runtime parity regressions (reference evaluator must agree with AOT)
// Error-message wording parity with the compiled runtime (DF-7 / DF-11 / apply limit / arity / string-append).
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeParityErrorWording() any {
	return xaeAssertRun(
		"par-err-wording",
		"(def id (x) x)\n     (def two (a b) (+ a b))\n     (def ti ((x i64)) (+ x 1))\n     (def il (n acc) (if (<= n 0) acc (il (- n 1) (cons n acc))))\n     (def rt-msg (e) (if (and (vecp e) (eq (at e 0) 'err)) (at e 1) e))\n     (list\n       (rt-msg (xa-try (lambda () (parse-lisp (id nil)))))\n       (rt-msg (xa-try (lambda () (apply two (il 1031 nil)))))\n       (rt-msg (xa-try (lambda () (apply (lambda (x) x) 1 (il 1031 nil)))))\n       (rt-msg (xa-try (lambda () (apply (id car) (il 1031 nil)))))\n       (rt-msg (xa-try (lambda () (apply string-append (il 1100 nil)))))\n       (rt-msg (xa-try (lambda () (apply cat (il 1100 nil)))))\n       (rt-msg (xa-try (lambda () (apply append (il 1 nil) (il 1100 nil)))))\n       (rt-msg (xa-try (lambda () (string-append (id 5) \"a\"))))\n       (rt-msg (xa-try (lambda () (cat (id 5)))))\n       (rt-msg (xa-try (lambda () (funcall (id two) 1))))\n       (rt-msg (xa-try (lambda () (funcall (id two) 1 2 3))))\n       (rt-msg (xa-try (lambda () (funcall (lambda (a) a)))))\n       (rt-msg (xa-try (lambda () ((id (lambda (a) a)) 1 2))))\n       (rt-msg (xa-try (lambda () (apply (id two) (cons 1 2)))))\n       (rt-msg (xa-try (lambda () ((id 5) 1))))\n       (rt-msg (xa-try (lambda () (ti (id \"s\")))))\n       (rt-msg (xa-try (lambda () (vec-ref (vec 1 2) (id 5)))))\n       (rt-msg (xa-try (lambda () (+ 1 (id \"a\")))))\n       (rt-msg (xa-try (lambda () (map-get (id 5) 1))))\n       (rt-msg (xa-try (lambda () (i64-vec-make (id -1) 0))))\n       (rt-msg (xa-try (lambda () (u8-vec-make (id 999999999) 0))))\n       (rt-msg (xa-try (lambda () (i64-vec-ref (id (vec 1)) 0))))\n       (rt-msg (xa-try (lambda () (f64-vec-sum (id 5)))))\n       (rt-msg (xa-try (lambda () (u8-vec-ref (id \"s\") 0))))\n       (rt-msg (xa-try (lambda () (f64-vec-scale (f64-vec-from-list (list 1.5)) (id 2)))))\n       (rt-msg (xa-try (lambda () (f64-vec-axpy (id \"s\") (f64-vec-from-list (list 1.5)) (f64-vec-from-list (list 1.5))))))\n       (rt-msg (xa-try (lambda () (len (id 5)))))\n       (rt-msg (xa-try (lambda () (error \"user boom\")))))",
		[]any{
			"Expected string\n",
			"Arity mismatch: apply of two with more than 1030 arguments exceeds the apply argument limit of 1030 (only +, *, list, vec, append and string-append accept longer lists)\n",
			"Arity mismatch: apply of function with more than 1030 arguments exceeds the apply argument limit of 1030 (only +, *, list, vec, append and string-append accept longer lists)\n",
			"Arity mismatch: apply of function with more than 1030 arguments exceeds the apply argument limit of 1030 (only +, *, list, vec, append and string-append accept longer lists)\n",
			"string-append expects strings, got integer\n",
			"string-append expects strings, got integer\n",
			"append expects lists, got integer\n",
			"Expected string\n",
			"Expected string\n",
			"Arity mismatch: two expects 2 arguments, got 1\n",
			"Arity mismatch: two expects 2 arguments, got 3\n",
			"Arity mismatch: function expects 1 argument, got 0\n",
			"Arity mismatch: function expects 1 argument, got 2\n",
			"apply expects a proper list as its last argument, got integer\n",
			"Not callable\n",
			"Type error: expected i64, got string\n",
			"Index out of bounds\n",
			"Expected integer\n",
			"Expected map\n",
			"Vector size out of range (valid sizes are 0 to 33554432 elements)\n",
			"Vector size out of range (valid sizes are 0 to 268435456 elements)\n",
			"i64-vec operation expects an i64-vec, got vec\n",
			"f64-vec operation expects an f64-vec, got integer\n",
			"u8-vec operation expects a u8-vec, got string\n",
			"expected an f64 value, got integer\n",
			"expected an f64 value, got string\n",
			"len expects str, vec, map, slice, or list, got integer\n",
			"user boom",
		},
		xaeMakeEnv(),
	)
}

// Protect the runtime twins across def/struct/data/defmacro spellings, including mixed-case generic headers.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeTestReservedTwins() any {
	env := xaeMakeEnv()
	return alAnd(
		xaeAssertErrMsg(
			"reserved-pvec-p",
			"(def xa-pvec-ok-p (x) nil)",
			"Reserved internal name: xa-pvec-ok-p",
			env,
		),
		func() any {
			return alAnd(
				xaeAssertErrMsg(
					"reserved-pvec-len",
					"(defun xa-pvec-len (x) nil)",
					"Reserved internal name: xa-pvec-len",
					env,
				),
				func() any {
					return alAnd(
						xaeAssertErrMsg(
							"reserved-pvec-ref",
							"(def- xa-pvec-ref (x i) nil)",
							"Reserved internal name: xa-pvec-ref",
							env,
						),
						func() any {
							return alAnd(
								xaeAssertErrMsg(
									"reserved-parse",
									"(defun-local (|XA-Std-Parse-Lisp-Try| a) ((x a)) x)",
									"Reserved internal name:",
									env,
								),
								func() any {
									return alAnd(
										xaeAssertErrMsg(
											"reserved-data-parse",
											"(data Fake (xa-std-parse-lisp-try (x any)))",
											"Reserved internal name: xa-std-parse-lisp-try",
											env,
										),
										func() any {
											return alAnd(
												xaeAssertErrMsg(
													"reserved-data-pvec-len",
													"(data Fake (xa-pvec-len (x any)))",
													"Reserved internal name: xa-pvec-len",
													env,
												),
												func() any {
													return alAnd(
														xaeAssertErrMsg(
															"reserved-data-pvec-pred",
															"(data xa-pvec-ok (V))",
															"Reserved internal name: xa-pvec-ok-p",
															env,
														),
														func() any {
															return alAnd(
																xaeAssertErrMsg(
																	"reserved-data-var-pred",
																	"(data Fake (xa-pvec-ok (x any)))",
																	"Reserved internal name: xa-pvec-ok-p",
																	env,
																),
																func() any {
																	return alAnd(
																		xaeAssertErrMsg(
																			"reserved-data-field-acc",
																			"(data Fake (xa-pvec (ref any)))",
																			"Reserved internal name: xa-pvec-ref",
																			env,
																		),
																		func() any {
																			return alAnd(
																				xaeAssertErrMsg(
																					"reserved-struct-pred",
																					"(struct xa-pvec-ok (v i64))",
																					"Reserved internal name: xa-pvec-ok-p",
																					env,
																				),
																				func() any {
																					return alAnd(
																						xaeAssertErrMsg(
																							"reserved-struct-pvec-acc",
																							"(struct xa-pvec (len i64) (ref i64))",
																							"Reserved internal name: xa-pvec-len",
																							env,
																						),
																						func() any {
																							return alAnd(
																								xaeAssertErrMsg(
																									"reserved-struct-parse-acc",
																									"(struct xa-std-parse-lisp (try i64))",
																									"Reserved internal name: xa-std-parse-lisp-try",
																									env,
																								),
																								func() any {
																									return alAnd(
																										xaeAssertErrMsg(
																											"reserved-defmacro-pvec",
																											"(defmacro xa-pvec-len (x) 999) (xa-pvec-len (pvec-empty))",
																											"reserved name",
																											env,
																										),
																										func() any {
																											return xaeAssertRun(
																												"public-pvec-override",
																												"(def pvec-len (pv) 987) (list (pvec-len (pvec-empty)) (xa-pvec-len (pvec-empty)))",
																												[]any{987, 0},
																												env,
																											)
																										},
																									)
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
}

// Suite 15 self-test covering compiled-runtime parity: non-list tolerance, lenient int, BigInt indices, typed guards, TCO, macros, and error wording.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeTestParity() any {
	return alAnd(
		xaeTestReservedTwins(),
		func() any {
			return alAnd(
				xaeAssertRun(
					"par-seq-nonlist",
					"(list (at \"abc\" 0) (at \"abc\" -1) (at (list 1 2 3) -1) (at (list 1 2 3) 1) (length (cons 1 2)) (length 5) (length \"abc\") (length nil) (append 1 (list 2)) (append (cons 1 2) (list 3)) (reverse (cons 1 2)) (reverse 5) (char-code \"\") (char-code \"A\") (len (cons 1 2)))",
					[]any{97, 99, nil, 2, 1, 0, 3, 0, []any{2}, []any{1, 3}, []any{1}, nil, 0, 65, 1},
					xaeMakeEnv(),
				),
				func() any {
					return alAnd(
						xaeAssertRun(
							"par-int-lenient",
							"(list (int \"12\") (int \"abc\") (int \"\") (int \"12abc\") (int \" 12\") (int \"-\") (int \"1.5\") (int \"+5\") (int \"-0\") (int \"00012\") (int \"--5\") (int \"99999999999999999999999\") (int \"-123456789012345678901234567890x\") (string-to-number \"12\") (string-to-number \"abc\") (string-to-number \"-5\") (string-to-number \"+5\") (string-to-number \"1e3\") (string-to-number \"\"))",
							[]any{
								12,
								0,
								0,
								12,
								12,
								0,
								1,
								5,
								0,
								12,
								0,
								alBigInt("99999999999999999999999"),
								alBigInt("-123456789012345678901234567890"),
								12,
								0,
								-5,
								5,
								1,
								0,
							},
							xaeMakeEnv(),
						),
						func() any {
							return alAnd(
								xaeAssertRun(
									"par-lenient-lists",
									"(list (f64->str 1) (f64->int 7) (f64-vec-ref (f64-vec-from-list (list 1 2 3)) -1) (mapp (map-from-pairs 5)) (eq \"ab\" \"ab\") (eq 100000000000000000000 100000000000000000000) (eq (cat \"a\" \"b\") \"ab\"))",
									[]any{"1.0", 7, f64_2("3.0"), true, true, true, nil},
									xaeMakeEnv(),
								),
								func() any {
									return alAnd(
										xaeAssertErr("par-df10-bytes-concat-nonlist", "(bytes-concat 5)", xaeMakeEnv()),
										func() any {
											return alAnd(
												xaeAssertErr("par-df10-bytes-concat-improper", "(bytes-concat (cons \"a\" 5))", xaeMakeEnv()),
												func() any {
													return alAnd(
														xaeAssertErr("par-df10-string-join-nonlist", "(string-join 5 \",\")", xaeMakeEnv()),
														func() any {
															return alAnd(
																xaeAssertErr(
																	"par-df10-string-join-improper",
																	"(string-join (cons \"a\" 5) \",\")",
																	xaeMakeEnv(),
																),
																func() any {
																	return alAnd(
																		xaeAssertErr("par-df10-slice-eq-nonstring-a", "(slice-eq 1 \"a\")", xaeMakeEnv()),
																		func() any {
																			return alAnd(
																				xaeAssertErr("par-df10-slice-eq-nonstring-b", "(slice-eq \"a\" 1)", xaeMakeEnv()),
																				func() any {
																					return alAnd(
																						xaeAssertErr("par-bigidx-nth", "(nth 100000000000000000000 (list 1 2))", xaeMakeEnv()),
																						func() any {
																							return alAnd(
																								xaeAssertErr("par-bigidx-sub", "(sub \"hello\" 0 100000000000000000000)", xaeMakeEnv()),
																								func() any {
																									return alAnd(
																										xaeAssertErr(
																											"par-bigidx-substring",
																											"(substring \"hello\" 100000000000000000000 2)",
																											xaeMakeEnv(),
																										),
																										func() any {
																											return alAnd(
																												xaeAssertErr(
																													"par-bigidx-string-find",
																													"(string-find \"hello\" \"l\" 100000000000000000000)",
																													xaeMakeEnv(),
																												),
																												func() any {
																													return alAnd(
																														xaeAssertErr("par-bigidx-elt", "(elt (list 1) 100000000000000000000)", xaeMakeEnv()),
																														func() any {
																															return alAnd(
																																xaeAssertErr("par-bigidx-at", "(at (list 1) 100000000000000000000)", xaeMakeEnv()),
																																func() any {
																																	return alAnd(
																																		xaeAssertErr("par-bigidx-fx+", "(fx+ 1 100000000000000000000)", xaeMakeEnv()),
																																		func() any {
																																			return alAnd(
																																				xaeAssertErr(
																																					"par-bigidx-fxshl-dynamic",
																																					"(let ((n 100000000000000000000)) (fxshl 1 n))",
																																					xaeMakeEnv(),
																																				),
																																				func() any {
																																					return alAnd(
																																						xaeAssertRun(
																																							"par-bigidx-fxshl-literal-masked",
																																							"(fxshl 1 100000000000000000003)",
																																							8,
																																							xaeMakeEnv(),
																																						),
																																						func() any {
																																							return alAnd(
																																								xaeAssertRun(
																																									"par-bigidx-fxshr-literal-neg-masked",
																																									"(fxshr -1024 -100000000000000000001)",
																																									-1,
																																									xaeMakeEnv(),
																																								),
																																								func() any {
																																									return alAnd(
																																										xaeAssertErr("par-bigidx-fx<", "(fx< 0 100000000000000000000)", xaeMakeEnv()),
																																										func() any {
																																											return alAnd(
																																												xaeAssertErr(
																																													"par-bigidx-bytes-find-byte",
																																													"(bytes-find-byte \"hello\" 100000000000000000000 1)",
																																													xaeMakeEnv(),
																																												),
																																												func() any {
																																													return alAnd(
																																														xaeAssertErr(
																																															"par-bigidx-bytes-skip-ws",
																																															"(bytes-skip-ws \"hello\" 100000000000000000000)",
																																															xaeMakeEnv(),
																																														),
																																														func() any {
																																															return alAnd(
																																																xaeAssertErr(
																																																	"par-f64-vec-scale-int",
																																																	"(f64-vec-scale (f64-vec-from-list (list (f64 1))) 5)",
																																																	xaeMakeEnv(),
																																																),
																																																func() any {
																																																	return alAnd(
																																																		xaeAssertErr(
																																																			"par-f64-vec-axpy-int",
																																																			"(f64-vec-axpy 1 (f64-vec-from-list (list (f64 1))) (f64-vec-from-list (list (f64 1))))",
																																																			xaeMakeEnv(),
																																																		),
																																																		func() any {
																																																			return alAnd(
																																																				xaeAssertRun(
																																																					"par-i32-dot-exact",
																																																					"(list (i32-vec-dot (i32-vec-from-list (list 2147483647 2147483647 2147483647)) (i32-vec-from-list (list 2147483647 2147483647 2147483647))) (i32-vec-dot (i32-vec-from-list (list -2147483648 -2147483648)) (i32-vec-from-list (list -2147483648 -2147483648))))",
																																																					[]any{alBigInt("13835058042397261827"), alBigInt("9223372036854775808")},
																																																					xaeMakeEnv(),
																																																				),
																																																				func() any {
																																																					return alAnd(
																																																						xaeAssertRun(
																																																							"par-typed-ok",
																																																							"(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (list (lit-n (Lit 5)) (lit-n (add-l (Add (Lit 1) (Lit 2)))) (nm-s (Nm \"a\")) (fl-f (Fl (f64 2))) (ls-x (Ls nil)) (ls-x (Ls (list 1))) (pt-x (make-pt 3 \"a\")) (pt-s (pt-with-s (make-pt 3 \"a\") \"b\")) (iq-a (make-iq 1152921504606846976)) (fv-v (make-fv (f64-vec-from-list nil))) (zero-p (Zero)))",
																																																							[]any{
																																																								5,
																																																								1,
																																																								"a",
																																																								f64_2("2.0"),
																																																								nil,
																																																								[]any{1},
																																																								3,
																																																								"b",
																																																								1152921504606846976,
																																																								alVecFromList(nil),
																																																								true,
																																																							},
																																																							xaeMakeEnv(),
																																																						),
																																																						func() any {
																																																							return alAnd(
																																																								xaeAssertErr(
																																																									"par-typed-data-ctor-str",
																																																									"(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Lit (id \"s\"))",
																																																									xaeMakeEnv(),
																																																								),
																																																								func() any {
																																																									return alAnd(
																																																										xaeAssertErr(
																																																											"par-typed-data-ctor-nil",
																																																											"(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Lit (id nil))",
																																																											xaeMakeEnv(),
																																																										),
																																																										func() any {
																																																											return alAnd(
																																																												xaeAssertErr(
																																																													"par-typed-data-ctor-big",
																																																													"(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Lit (id 1152921504606846976))",
																																																													xaeMakeEnv(),
																																																												),
																																																												func() any {
																																																													return alAnd(
																																																														xaeAssertErr(
																																																															"par-typed-data-ctor-nested",
																																																															"(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Add (Lit 1) (id 2))",
																																																															xaeMakeEnv(),
																																																														),
																																																														func() any {
																																																															return alAnd(
																																																																xaeAssertErr(
																																																																	"par-typed-data-ctor-str-field",
																																																																	"(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Nm (id 5))",
																																																																	xaeMakeEnv(),
																																																																),
																																																																func() any {
																																																																	return alAnd(
																																																																		xaeAssertErr(
																																																																			"par-typed-data-ctor-f64",
																																																																			"(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Fl (id 5))",
																																																																			xaeMakeEnv(),
																																																																		),
																																																																		func() any {
																																																																			return alAnd(
																																																																				xaeAssertErr(
																																																																					"par-typed-data-ctor-list",
																																																																					"(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (Ls (id 1))",
																																																																					xaeMakeEnv(),
																																																																				),
																																																																				func() any {
																																																																					return alAnd(
																																																																						xaeAssertErr(
																																																																							"par-typed-struct-ctor",
																																																																							"(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (make-pt (id \"x\") \"a\")",
																																																																							xaeMakeEnv(),
																																																																						),
																																																																						func() any {
																																																																							return alAnd(
																																																																								xaeAssertErr(
																																																																									"par-typed-struct-ctor2",
																																																																									"(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (make-pt 1 (id 2))",
																																																																									xaeMakeEnv(),
																																																																								),
																																																																								func() any {
																																																																									return alAnd(
																																																																										xaeAssertErr(
																																																																											"par-typed-struct-with",
																																																																											"(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (pt-with-x (make-pt 1 \"a\") (id \"z\"))",
																																																																											xaeMakeEnv(),
																																																																										),
																																																																										func() any {
																																																																											return alAnd(
																																																																												xaeAssertErr(
																																																																													"par-typed-raw-i64-big",
																																																																													"(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (make-iq (id 100000000000000000000))",
																																																																													xaeMakeEnv(),
																																																																												),
																																																																												func() any {
																																																																													return alAnd(
																																																																														xaeAssertErr(
																																																																															"par-typed-f64vec-field",
																																																																															"(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (make-fv (id \"hello\"))",
																																																																															xaeMakeEnv(),
																																																																														),
																																																																														func() any {
																																																																															return alAnd(
																																																																																xaeAssertErr(
																																																																																	"par-typed-forged-accessor",
																																																																																	"(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (lit-n (id (vec-set (Lit 5) 1 \"evil\")))",
																																																																																	xaeMakeEnv(),
																																																																																),
																																																																																func() any {
																																																																																	return alAnd(
																																																																																		xaeAssertErr(
																																																																																			"par-typed-forged-add",
																																																																																			"(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (add-l (id (vec-set (Add (Lit 1) (Lit 2)) 1 5)))",
																																																																																			xaeMakeEnv(),
																																																																																		),
																																																																																		func() any {
																																																																																			return alAnd(
																																																																																				xaeAssertErr(
																																																																																					"par-typed-forged-struct",
																																																																																					"(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (pt-x (id (vec-set (make-pt 1 \"a\") 1 \"evil\")))",
																																																																																					xaeMakeEnv(),
																																																																																				),
																																																																																				func() any {
																																																																																					return alAnd(
																																																																																						xaeAssertErr(
																																																																																							"par-typed-wrong-struct",
																																																																																							"(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (pt-x (id (Lit 1)))",
																																																																																							xaeMakeEnv(),
																																																																																						),
																																																																																						func() any {
																																																																																							return alAnd(
																																																																																								xaeAssertErr(
																																																																																									"par-typed-wrong-data",
																																																																																									"(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (lit-n (id 5))",
																																																																																									xaeMakeEnv(),
																																																																																								),
																																																																																								func() any {
																																																																																									return alAnd(
																																																																																										xaeAssertErr(
																																																																																											"par-typed-param",
																																																																																											"(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (def f1 ((x i64)) x) (f1 (id \"a\"))",
																																																																																											xaeMakeEnv(),
																																																																																										),
																																																																																										func() any {
																																																																																											return alAnd(
																																																																																												xaeAssertErr(
																																																																																													"par-typed-param-struct",
																																																																																													"(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (def f2 ((p Pt)) 1) (f2 (id (Lit 1)))",
																																																																																													xaeMakeEnv(),
																																																																																												),
																																																																																												func() any {
																																																																																													return alAnd(
																																																																																														xaeAssertErr(
																																																																																															"par-typed-param-data",
																																																																																															"(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (def f3 ((e Expr)) 1) (f3 (id nil))",
																																																																																															xaeMakeEnv(),
																																																																																														),
																																																																																														func() any {
																																																																																															return alAnd(
																																																																																																xaeAssertErr(
																																																																																																	"par-typed-return",
																																																																																																	"(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (def f4 (x) -> i64 x) (f4 (id \"a\"))",
																																																																																																	xaeMakeEnv(),
																																																																																																),
																																																																																																func() any {
																																																																																																	return alAnd(
																																																																																																		xaeAssertErr(
																																																																																																			"par-typed-return-tail",
																																																																																																			"(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (def f5 (x) -> i64 (f6 x)) (def f6 (x) -> str x) (f5 (id 5))",
																																																																																																			xaeMakeEnv(),
																																																																																																		),
																																																																																																		func() any {
																																																																																																			return alAnd(
																																																																																																				xaeAssertRun(
																																																																																																					"par-typed-match-unchecked",
																																																																																																					"(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (list (match (id (vec-set (Lit 5) 1 \"evil\")) ((Lit n) n) (_ 0)) (let ((p (id 7))) p))",
																																																																																																					[]any{"evil", 7},
																																																																																																					xaeMakeEnv(),
																																																																																																				),
																																																																																																				func() any {
																																																																																																					return alAnd(
																																																																																																						xaeAssertRun(
																																																																																																							"par-typed-tco",
																																																																																																							"(data Expr (Lit (n i64)) (Add (l Expr) (r Expr)) (Nm (s str)) (Fl (f f64)) (Ls (x list)) (Zero)) (struct Pt (x i64) (s str)) (struct Iq (a i64)) (struct Fv (v f64-vec)) (def id (x) x) (def lp ((n i64) (acc i64)) -> i64 (if (= n 0) acc (lp (- n 1) (+ acc 1)))) (def ev1 ((n i64)) -> i64 (if (= n 0) 0 (od1 (- n 1)))) (def od1 ((n i64)) -> i64 (if (= n 0) 1 (ev1 (- n 1)))) (list (lp 300000 0) (ev1 300001))",
																																																																																																							[]any{300000, 1},
																																																																																																							xaeMakeEnv(),
																																																																																																						),
																																																																																																						func() any {
																																																																																																							return alAnd(
																																																																																																								xaeAssertRun(
																																																																																																									"par-deep-ok",
																																																																																																									"(def deep (n) (if (= n 0) 0 (+ 1 (deep (- n 1))))) (deep 3000)",
																																																																																																									3000,
																																																																																																									xaeMakeEnv(),
																																																																																																								),
																																																																																																								func() any {
																																																																																																									return alAnd(
																																																																																																										xaeAssertErr(
																																																																																																											"par-deep-overflow",
																																																																																																											"(def deep (n) (if (= n 0) 0 (+ 1 (deep (- n 1))))) (deep 1000000)",
																																																																																																											xaeMakeEnv(),
																																																																																																										),
																																																																																																										func() any {
																																																																																																											return alAnd(
																																																																																																												xaeAssertErr("par-unary-sub-f64", "(- (f64 \"1.5\"))", xaeMakeEnv()),
																																																																																																												func() any {
																																																																																																													return alAnd(
																																																																																																														xaeAssertErr("par-if-extra-args", "(if t 1 2 3)", xaeMakeEnv()),
																																																																																																														func() any {
																																																																																																															return alAnd(
																																																																																																																xaeAssertErr(
																																																																																																																	"par-deep-overflow-let",
																																																																																																																	"(def deep (n) (if (= n 0) 0 (let ((r (deep (- n 1)))) (+ r 1)))) (deep 1000000)",
																																																																																																																	xaeMakeEnv(),
																																																																																																																),
																																																																																																																func() any {
																																																																																																																	return alAnd(
																																																																																																																		xaeAssertErr(
																																																																																																																			"par-deep-overflow-typed",
																																																																																																																			"(def deep ((n i64)) -> i64 (if (= n 0) 0 (+ 1 (deep (- n 1))))) (deep 1000000)",
																																																																																																																			xaeMakeEnv(),
																																																																																																																		),
																																																																																																																		func() any {
																																																																																																																			return alAnd(
																																																																																																																				xaeAssertErr(
																																																																																																																					"par-deep-overflow-pmap",
																																																																																																																					"(def deep (n) (if (= n 0) 0 (+ 1 (car (pmap deep (list (- n 1))))))) (deep 1000000)",
																																																																																																																					xaeMakeEnv(),
																																																																																																																				),
																																																																																																																				func() any {
																																																																																																																					return alAnd(
																																																																																																																						xaeAssertRun(
																																																																																																																							"par-deep-recovers",
																																																																																																																							"(def deep (n) (if (= n 0) 0 (+ 1 (deep (- n 1))))) (list (vec-ref (xa-try (lambda () (deep 1000000))) 0) (deep 100))",
																																																																																																																							[]any{alSym("err"), 100},
																																																																																																																							xaeMakeEnv(),
																																																																																																																						),
																																																																																																																						func() any {
																																																																																																																							return alAnd(
																																																																																																																								xaeAssertRun(
																																																																																																																									"par-xa-try",
																																																																																																																									"(list (vec-ref (xa-try (lambda () (car 5))) 0) (xa-try (lambda () 7)) (vec-ref (xa-try (lambda () (vec-ref (vec 1) 5))) 0) (vec-ref (xa-try (lambda () (nth 100000000000000000000 (list 1)))) 0))",
																																																																																																																									[]any{alSym("err"), []any{alSym("ok"), 7}, alSym("err"), alSym("err")},
																																																																																																																									xaeMakeEnv(),
																																																																																																																								),
																																																																																																																								func() any {
																																																																																																																									return alAnd(
																																																																																																																										xaeAssertErr("par-mod-9seg", "(module a.b.c.d.e.f.g.h.i (export f) (def f () 1))", xaeMakeEnv()),
																																																																																																																										func() any {
																																																																																																																											return alAnd(
																																																																																																																												xaeAssertErr(
																																																																																																																													"par-mac-vec-out-mtop",
																																																																																																																													"(defmacro bad () (vec (sym \"__xa_mod_top\"))) (bad)",
																																																																																																																													xaeMakeEnv(),
																																																																																																																												),
																																																																																																																												func() any {
																																																																																																																													return alAnd(
																																																																																																																														xaeAssertErr(
																																																																																																																															"par-mac-vec-out-vlit",
																																																																																																																															"(defmacro bad2 () (vec (sym \"__xa_vec_lit\"))) (bad2)",
																																																																																																																															xaeMakeEnv(),
																																																																																																																														),
																																																																																																																														func() any {
																																																																																																																															return alAnd(
																																																																																																																																xaeAssertRun(
																																																																																																																																	"par-mac-vec-rw-gs",
																																																																																																																																	"(defmacro m (v) `(let ((a# 10)) (list #(a# ,v) a#))) (let ((r (m 20))) (list (vecp (car r)) (symbolp (vec-ref (car r) 0)) (not (equal (vec-ref (car r) 0) 'a#)) (vec-ref (car r) 1) (cadr r)))",
																																																																																																																																	[]any{true, true, true, 20, 10},
																																																																																																																																	xaeMakeEnv(),
																																																																																																																																),
																																																																																																																																func() any {
																																																																																																																																	return alAnd(
																																																																																																																																		xaeAssertRun(
																																																																																																																																			"par-mac-max-mg-bigint",
																																																																																																																																			"(defmacro m () `(let ((a# 99)) (list 'a# a#))) (let ((__mg_1000000000000000_a 42) (v #(__mg_1000000000000000_a)) (r (m))) (list __mg_1000000000000000_a (not (eq (car r) (vec-ref v 0))) (cadr r)))",
																																																																																																																																			[]any{42, true, 99},
																																																																																																																																			xaeMakeEnv(),
																																																																																																																																		),
																																																																																																																																		func() any {
																																																																																																																																			return alAnd(
																																																																																																																																				xaeAssertRun(
																																																																																																																																					"par-mac-uses-code-qq-vec",
																																																																																																																																					"(defmacro m1 (x) `(+ ,x 1)) (defmacro m2 (y) `#(,(m1 y))) (m2 41)",
																																																																																																																																					[]any{42},
																																																																																																																																					xaeMakeEnv(),
																																																																																																																																				),
																																																																																																																																				func() any {
																																																																																																																																					return alAnd(
																																																																																																																																						xaeAssertRun(
																																																																																																																																							"par-mac-uses-any-vec",
																																																																																																																																							"(defmacro inc (x) `(+ ,x 1)) `#(1 ,(inc 41) ,@(list (inc 2)))",
																																																																																																																																							[]any{1, 42, 3},
																																																																																																																																							xaeMakeEnv(),
																																																																																																																																						),
																																																																																																																																						func() any {
																																																																																																																																							return alAnd(
																																																																																																																																								xaeAssertRun(
																																																																																																																																									"par-mod-rw-qq-vec",
																																																																																																																																									"(module m (export f) (def- h () 42) (def f () `#(,(h)))) (import m) (m/f)",
																																																																																																																																									[]any{42},
																																																																																																																																									xaeMakeEnv(),
																																																																																																																																								),
																																																																																																																																								func() any {
																																																																																																																																									return alAnd(
																																																																																																																																										xaeAssertErr("par-preval-unused-mac", "(defmacro unused () __xa_raw_i64_ref) 42", xaeMakeEnv()),
																																																																																																																																										func() any {
																																																																																																																																											return alAnd(
																																																																																																																																												xaeAssertErr(
																																																																																																																																													"par-preval-drop-mac",
																																																																																																																																													"(defmacro drop (x) 42) (drop __xa_raw_i64_ref)",
																																																																																																																																													xaeMakeEnv(),
																																																																																																																																												),
																																																																																																																																												func() any {
																																																																																																																																													return alAnd(
																																																																																																																																														xaeAssertErr("par-preval-qq-vec", "(defmacro id (x) x) `#(,__xa_raw_i64_ref)", xaeMakeEnv()),
																																																																																																																																														func() any {
																																																																																																																																															return alAnd(
																																																																																																																																																xaeAssertErr("par-preval-def-xam", "(def __xam_bad () 1) 42", xaeMakeEnv()),
																																																																																																																																																func() any {
																																																																																																																																																	return alAnd(
																																																																																																																																																		xaeAssertErr("par-preval-defminus-xam", "(def- __xam_bad () 1) 42", xaeMakeEnv()),
																																																																																																																																																		func() any {
																																																																																																																																																			return alAnd(
																																																																																																																																																				xaeAssertErr("par-preval-vec-xam", "(defmacro id (x) x) #(__xam_bad)", xaeMakeEnv()),
																																																																																																																																																				func() any {
																																																																																																																																																					return alAnd(
																																																																																																																																																						xaeAssertErr("par-mac-param-quote", "(defmacro m (quote) 1) 42", xaeMakeEnv()),
																																																																																																																																																						func() any {
																																																																																																																																																							return alAnd(
																																																																																																																																																								xaeAssertErr("par-mac-param-rest-quote", "(defmacro m (&rest quote) 1) 42", xaeMakeEnv()),
																																																																																																																																																								func() any {
																																																																																																																																																									return alAnd(
																																																																																																																																																										xaeAssertErr("par-mac-param-dot-quote", "(defmacro m (a . quote) 1) 42", xaeMakeEnv()),
																																																																																																																																																										func() any {
																																																																																																																																																											return alAnd(
																																																																																																																																																												xaeAssertRun(
																																																																																																																																																													"par-mac-f64-ast",
																																																																																																																																																													"(defmacro m (x) (f64p x)) (list (m 2.0) (m '2.0))",
																																																																																																																																																													[]any{nil, nil},
																																																																																																																																																													xaeMakeEnv(),
																																																																																																																																																												),
																																																																																																																																																												func() any {
																																																																																																																																																													return alAnd(
																																																																																																																																																														xaeAssertRun(
																																																																																																																																																															"par-qq-f64",
																																																																																																																																																															"(list (f64p (car `(2.0))) (f64p (car `(,2.0))) (f64p (vec-ref `#(2.0) 0)))",
																																																																																																																																																															[]any{nil, true, true},
																																																																																																																																																															xaeMakeEnv(),
																																																																																																																																																														),
																																																																																																																																																														func() any {
																																																																																																																																																															return alAnd(
																																																																																																																																																																xaeAssertRun(
																																																																																																																																																																	"par-stdlib-get-or",
																																																																																																																																																																	"(let ((m (map 'a 1 'b nil)) (v #(10 20 30)) (pv (pvec-push (pvec-push (pvec-empty) 7) 8)))\n         (list\n           (map-get-or m 'a 99)\n           (map-get-or m 'b 99)\n           (map-get-or m 'c 99)\n           (get-or m 'a 99)\n           (get-or m 'b 99)\n           (get-or m 'c 99)\n           (vec-get-or v 0 -1)\n           (vec-get-or v -1 -1)\n           (vec-get-or v 3 -1)\n           (vec-get-or v -4 -1)\n           (vec-get-or v 100000000000000000000 -1)\n           (vec-get-or #() 0 -1)\n           (pvec-get-or pv 0 -1)\n           (pvec-get-or pv -1 -1)\n           (pvec-get-or pv 2 -1)\n           (pvec-get-or pv -3 -1)\n           (pvec-get-or (pvec-empty) 0 -1)\n           (list-head-or '(5 6) -1)\n           (list-head-or nil -1)\n           (list-head-or (cons 9 10) -1)\n           (try-parse-lisp \"(+ 1 2) 3\")\n           (vec-ref (try-parse-lisp \"(1 2\") 0)))",
																																																																																																																																																																	[]any{
																																																																																																																																																																		1,
																																																																																																																																																																		nil,
																																																																																																																																																																		99,
																																																																																																																																																																		1,
																																																																																																																																																																		nil,
																																																																																																																																																																		99,
																																																																																																																																																																		10,
																																																																																																																																																																		30,
																																																																																																																																																																		-1,
																																																																																																																																																																		-1,
																																																																																																																																																																		-1,
																																																																																																																																																																		-1,
																																																																																																																																																																		7,
																																																																																																																																																																		8,
																																																																																																																																																																		-1,
																																																																																																																																																																		-1,
																																																																																																																																																																		-1,
																																																																																																																																																																		5,
																																																																																																																																																																		-1,
																																																																																																																																																																		9,
																																																																																																																																																																		[]any{alSym("ok"), []any{[]any{alSym("+"), 1, 2}, 3}},
																																																																																																																																																																		alSym("err"),
																																																																																																																																																																	},
																																																																																																																																																																	xaeMakePureEnv(),
																																																																																																																																																																),
																																																																																																																																																																func() any {
																																																																																																																																																																	return alAnd(
																																																																																																																																																																		xaeAssertRun(
																																																																																																																																																																			"par-stdlib-get-or-errs",
																																																																																																																																																																			"(list\n         (xa-try (lambda () (map-get-or 5 'a 0)))\n         (xa-try (lambda () (get-or 5 'a 0)))\n         (xa-try (lambda () (vec-get-or '(1) 0 0)))\n         (xa-try (lambda () (vec-get-or #(1) \"x\" 0)))\n         (xa-try (lambda () (pvec-get-or #(1) 0 0)))\n         (xa-try (lambda () (pvec-get-or (pvec-empty) \"x\" 0)))\n         (xa-try (lambda () (list-head-or 42 0)))\n         (xa-try (lambda () (try-parse-lisp 123)))\n         (equal (vec-ref (try-parse-lisp \"(a b\") 1)\n                (vec-ref (xa-try (lambda () (parse-lisp \"(a b\"))) 1)))",
																																																																																																																																																																			[]any{
																																																																																																																																																																				[]any{alSym("err"), "map-get-or: expected map"},
																																																																																																																																																																				[]any{alSym("err"), "map-get-or: expected map"},
																																																																																																																																																																				[]any{alSym("err"), "vec-get-or: expected vec"},
																																																																																																																																																																				[]any{alSym("err"), "vec-get-or: expected integer index"},
																																																																																																																																																																				[]any{alSym("err"), "pvec-get-or: expected pvec"},
																																																																																																																																																																				[]any{alSym("err"), "pvec-get-or: expected integer index"},
																																																																																																																																																																				[]any{alSym("err"), "list-head-or: expected list"},
																																																																																																																																																																				[]any{alSym("err"), "Expected string\n"},
																																																																																																																																																																				true,
																																																																																																																																																																			},
																																																																																																																																																																			xaeMakeEnv(),
																																																																																																																																																																		),
																																																																																																																																																																		func() any {
																																																																																																																																																																			return alAnd(
																																																																																																																																																																				xaeAssertRun(
																																																																																																																																																																					"par-xa-try-nested",
																																																																																																																																																																					"(list\n         (xa-try (lambda () (xa-try (lambda () (error \"inner\")))))\n         (xa-try (lambda () (xa-try (lambda () (xa-try (lambda () 42))))))\n         (xa-try (lambda ()\n                   (let ((r1 (xa-try (lambda () (error \"e1\"))))\n                         (r2 (xa-try (lambda () 7))))\n                     (list r1 r2))))\n         (xa-try (lambda ()\n                   (let ((_ (xa-try (lambda () 1))))\n                     (error \"outer\"))))\n         (catch-return\n           (xa-try (lambda ()\n                     (xa-try (lambda () (return-val 99)))))))",
																																																																																																																																																																					[]any{
																																																																																																																																																																						[]any{alSym("ok"), []any{alSym("err"), "inner"}},
																																																																																																																																																																						[]any{alSym("ok"), []any{alSym("ok"), []any{alSym("ok"), 42}}},
																																																																																																																																																																						[]any{alSym("ok"), []any{[]any{alSym("err"), "e1"}, []any{alSym("ok"), 7}}},
																																																																																																																																																																						[]any{alSym("err"), "outer"},
																																																																																																																																																																						[]any{alSym("ok"), []any{alSym("err"), "return-val outside catch-return\n"}},
																																																																																																																																																																					},
																																																																																																																																																																					xaeMakeEnv(),
																																																																																																																																																																				),
																																																																																																																																																																				func() any {
																																																																																																																																																																					return alAnd(
																																																																																																																																																																						xaeAssertRun(
																																																																																																																																																																							"par-param-containers",
																																																																																																																																																																							"(struct Box (vs (vec i64)) (pv (pvec i64)) (mp (map str i64)) (pr (pair str i64)) (ls (list i64)))\n       (data Cont (CV (v (!vec i64))) (CM (m (!map str i64))) (CP (pv (pvec i64))))\n       (def f-uv ((v (!vec i64))) -> (!vec i64) (vec-set v 0 99))\n       (def f-um ((m (!map str i64))) -> (!map str i64) (map-put m \"k\" 7))\n       (def f-pv ((p (pvec i64))) -> (pvec i64) (pvec-push p 5))\n       (def f-ls ((xs (list i64)) (pr (pair str i64))) -> (pair str i64) (cons (car pr) (list-head-or xs 0)))\n       (let* (((v (!vec i64)) #(1 2))\n              ((m (!map str i64)) (map \"a\" 1))\n              ((p (pvec i64)) (pvec-push (pvec-empty) 3))\n              (b (make-box v p m (cons \"x\" 4) '(10 20))))\n         (list (vec-ref (f-uv v) 0)\n               (map-get (f-um m) \"k\")\n               (pvec-len (f-pv p))\n               (f-ls (box-ls b) (box-pr b))\n               (cv-p (CV v))\n               (cm-p (CM m))\n               (cp-p (CP p))))",
																																																																																																																																																																							[]any{99, 7, 2, alCons("x", 10), true, true, true},
																																																																																																																																																																							xaeMakeEnv(),
																																																																																																																																																																						),
																																																																																																																																																																						func() any {
																																																																																																																																																																							return alAnd(
																																																																																																																																																																								xaeAssertErr(
																																																																																																																																																																									"par-param-container-bad-uv",
																																																																																																																																																																									"(def f ((v (!vec i64))) -> (!vec i64) v) (f '(1 2))",
																																																																																																																																																																									xaeMakeEnv(),
																																																																																																																																																																								),
																																																																																																																																																																								func() any {
																																																																																																																																																																									return alAnd(
																																																																																																																																																																										xaeAssertErr(
																																																																																																																																																																											"par-param-container-bad-um",
																																																																																																																																																																											"(def f ((m (!map str i64))) -> (!map str i64) m) (f #(1))",
																																																																																																																																																																											xaeMakeEnv(),
																																																																																																																																																																										),
																																																																																																																																																																										func() any {
																																																																																																																																																																											return alAnd(
																																																																																																																																																																												xaeAssertErr(
																																																																																																																																																																													"par-param-container-bad-pv",
																																																																																																																																																																													"(def f ((p (pvec i64))) -> (pvec i64) p) (f #(1 2))",
																																																																																																																																																																													xaeMakeEnv(),
																																																																																																																																																																												),
																																																																																																																																																																												func() any {
																																																																																																																																																																													return alAnd(
																																																																																																																																																																														xaeAssertErr(
																																																																																																																																																																															"par-param-container-bad-bang-list",
																																																																																																																																																																															"(def f ((xs (!list i64))) xs) (f '(1))",
																																																																																																																																																																															xaeMakeEnv(),
																																																																																																																																																																														),
																																																																																																																																																																														func() any {
																																																																																																																																																																															return alAnd(
																																																																																																																																																																																xaeAssertErr(
																																																																																																																																																																																	"par-param-container-bad-arity-uvec",
																																																																																																																																																																																	"(def f ((v (!vec i64 str))) v) (f #(1 2))",
																																																																																																																																																																																	xaeMakeEnv(),
																																																																																																																																																																																),
																																																																																																																																																																																func() any {
																																																																																																																																																																																	return alAnd(
																																																																																																																																																																																		xaeAssertErr(
																																																																																																																																																																																			"par-param-container-bad-arity-umap",
																																																																																																																																																																																			"(def f ((m (!map i64))) m) (f (map 'a 1))",
																																																																																																																																																																																			xaeMakeEnv(),
																																																																																																																																																																																		),
																																																																																																																																																																																		func() any {
																																																																																																																																																																																			return alAnd(
																																																																																																																																																																																				xaeAssertErr(
																																																																																																																																																																																					"par-param-container-bad-bang-i64vec",
																																																																																																																																																																																					"(def f ((v (!i64-vec i64))) v) (f \"bad\")",
																																																																																																																																																																																					xaeMakeEnv(),
																																																																																																																																																																																				),
																																																																																																																																																																																				func() any {
																																																																																																																																																																																					return alAnd(
																																																																																																																																																																																						xaeAssertErr(
																																																																																																																																																																																							"par-param-container-bad-arity-vec",
																																																																																																																																																																																							"(def f ((v (vec i64 str))) v) (f #(1 2))",
																																																																																																																																																																																							xaeMakeEnv(),
																																																																																																																																																																																						),
																																																																																																																																																																																						func() any {
																																																																																																																																																																																							return alAnd(
																																																																																																																																																																																								xaeAssertErr("par-param-container-bad-arity-map", "(struct S (m (map i64))) 1", xaeMakeEnv()),
																																																																																																																																																																																								func() any {
																																																																																																																																																																																									return alAnd(
																																																																																																																																																																																										xaeAssertErr(
																																																																																																																																																																																											"par-param-function-type-check",
																																																																																																																																																																																											"(def f ((g (function (i64) i64))) g) (f 123)",
																																																																																																																																																																																											xaeMakeEnv(),
																																																																																																																																																																																										),
																																																																																																																																																																																										func() any {
																																																																																																																																																																																											return alAnd(
																																																																																																																																																																																												xaeAssertRun(
																																																																																																																																																																																													"par-mod-mac-map-get-or-default",
																																																																																																																																																																																													"(module M\n         (def helper (x) (+ x 10))\n         (def- mk (x) `(helper ,x))\n         (defmacro m1 (x) (map-get-or (map 'a 1) 'missing `(helper ,x)))\n         (defmacro m2 (x) (get-or (map 'a 1) 'missing (mk x)))\n         (export helper m1 m2))\n       (import M :only (m1 m2))\n       (list (m1 5) (m2 7))",
																																																																																																																																																																																													[]any{15, 17},
																																																																																																																																																																																													xaeMakeEnv(),
																																																																																																																																																																																												),
																																																																																																																																																																																												func() any {
																																																																																																																																																																																													return alAnd(
																																																																																																																																																																																														xaeAssertRun(
																																																																																																																																																																																															"par-xa-try-nested-jit-call",
																																																																																																																																																																																															"(xa-try (lambda ()\n         (xa-jit-call '((def f () !try (xa-try (lambda () (error \"inner\"))))) \"f\" nil)))",
																																																																																																																																																																																															[]any{alSym("ok"), []any{alSym("err"), "inner"}},
																																																																																																																																																																																															xaeMakeEnv(),
																																																																																																																																																																																														),
																																																																																																																																																																																														func() any {
																																																																																																																																																																																															return alAnd(
																																																																																																																																																																																																xaeParityStateReuse(),
																																																																																																																																																																																																func() any {
																																																																																																																																																																																																	return alAnd(
																																																																																																																																																																																																		xaeParityErrorWording(),
																																																																																																																																																																																																		func() any {
																																																																																																																																																																																																			return alAnd(xaeParityWave2Typing(), func() any { return xaeParityT7Types() })
																																																																																																																																																																																																		},
																																																																																																																																																																																																	)
																																																																																																																																																																																																},
																																																																																																																																																																																															)
																																																																																																																																																																																														},
																																																																																																																																																																																													)
																																																																																																																																																																																												},
																																																																																																																																																																																											)
																																																																																																																																																																																										},
																																																																																																																																																																																									)
																																																																																																																																																																																								},
																																																																																																																																																																																							)
																																																																																																																																																																																						},
																																																																																																																																																																																					)
																																																																																																																																																																																				},
																																																																																																																																																																																			)
																																																																																																																																																																																		},
																																																																																																																																																																																	)
																																																																																																																																																																																},
																																																																																																																																																																															)
																																																																																																																																																																														},
																																																																																																																																																																													)
																																																																																																																																																																												},
																																																																																																																																																																											)
																																																																																																																																																																										},
																																																																																																																																																																									)
																																																																																																																																																																								},
																																																																																																																																																																							)
																																																																																																																																																																						},
																																																																																																																																																																					)
																																																																																																																																																																				},
																																																																																																																																																																			)
																																																																																																																																																																		},
																																																																																																																																																																	)
																																																																																																																																																																},
																																																																																																																																																															)
																																																																																																																																																														},
																																																																																																																																																													)
																																																																																																																																																												},
																																																																																																																																																											)
																																																																																																																																																										},
																																																																																																																																																									)
																																																																																																																																																								},
																																																																																																																																																							)
																																																																																																																																																						},
																																																																																																																																																					)
																																																																																																																																																				},
																																																																																																																																																			)
																																																																																																																																																		},
																																																																																																																																																	)
																																																																																																																																																},
																																																																																																																																															)
																																																																																																																																														},
																																																																																																																																													)
																																																																																																																																												},
																																																																																																																																											)
																																																																																																																																										},
																																																																																																																																									)
																																																																																																																																								},
																																																																																																																																							)
																																																																																																																																						},
																																																																																																																																					)
																																																																																																																																				},
																																																																																																																																			)
																																																																																																																																		},
																																																																																																																																	)
																																																																																																																																},
																																																																																																																															)
																																																																																																																														},
																																																																																																																													)
																																																																																																																												},
																																																																																																																											)
																																																																																																																										},
																																																																																																																									)
																																																																																																																								},
																																																																																																																							)
																																																																																																																						},
																																																																																																																					)
																																																																																																																				},
																																																																																																																			)
																																																																																																																		},
																																																																																																																	)
																																																																																																																},
																																																																																																															)
																																																																																																														},
																																																																																																													)
																																																																																																												},
																																																																																																											)
																																																																																																										},
																																																																																																									)
																																																																																																								},
																																																																																																							)
																																																																																																						},
																																																																																																					)
																																																																																																				},
																																																																																																			)
																																																																																																		},
																																																																																																	)
																																																																																																},
																																																																																															)
																																																																																														},
																																																																																													)
																																																																																												},
																																																																																											)
																																																																																										},
																																																																																									)
																																																																																								},
																																																																																							)
																																																																																						},
																																																																																					)
																																																																																				},
																																																																																			)
																																																																																		},
																																																																																	)
																																																																																},
																																																																															)
																																																																														},
																																																																													)
																																																																												},
																																																																											)
																																																																										},
																																																																									)
																																																																								},
																																																																							)
																																																																						},
																																																																					)
																																																																				},
																																																																			)
																																																																		},
																																																																	)
																																																																},
																																																															)
																																																														},
																																																													)
																																																												},
																																																											)
																																																										},
																																																									)
																																																								},
																																																							)
																																																						},
																																																					)
																																																				},
																																																			)
																																																		},
																																																	)
																																																},
																																															)
																																														},
																																													)
																																												},
																																											)
																																										},
																																									)
																																								},
																																							)
																																						},
																																					)
																																				},
																																			)
																																		},
																																	)
																																},
																															)
																														},
																													)
																												},
																											)
																										},
																									)
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
}

// Verifies Wave 2 Haskell-style typing parity: generic fn tparams, scoped tparams, type aliases, cycles, modules, and fn types.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeParityWave2Typing() any {
	return alAnd(
		xaeAssertRun(
			"w2-generic-defs",
			"(def (swap a b) ((p (pair a b))) -> (pair b a)\n         (let (((fst a) (car p))\n               ((snd b) (cdr p)))\n           (cons snd fst)))\n       (def- (id a) ((x a)) -> a x)\n       (defun (wrap-pair a b) ((x a) (y b)) -> (pair a b) (cons x y))\n       (defun-local (second-of a b) ((p (pair a b))) -> b (cdr p))\n       (list\n         (swap (cons 1 \"hi\"))\n         (id 42)\n         (id \"ok\")\n         (wrap-pair 'k 9)\n         (second-of (cons \"a\" 7)))",
			[]any{alCons("hi", 1), 42, "ok", alCons(alSym("k"), 9), 7},
			xaeMakeEnv(),
		),
		func() any {
			return alAnd(
				xaeAssertErr(
					"w2-generic-swap-param-guard",
					"(def (swap a b) ((p (pair a b))) -> (pair b a) (cons (cdr p) (car p)))\n       (swap 42)",
					xaeMakeEnv(),
				),
				func() any {
					return alAnd(
						xaeAssertErrMsg(
							"w2-tparam-no-leak-param",
							"(def (fn1 a) ((x a)) -> a x)\n       (def fn2 ((x a)) -> a x)\n       (fn2 1)",
							"Type error:",
							xaeMakeEnv(),
						),
						func() any {
							return alAnd(
								xaeAssertErrMsg(
									"w2-tparam-no-leak-ret",
									"(def (fn1 a) ((x a)) -> a x)\n       (def fn2 (x) -> a x)\n       (fn2 1)",
									"Type error:",
									xaeMakeEnv(),
								),
								func() any {
									return alAnd(
										xaeAssertErrMsg(
											"w2-tparam-no-leak-body-let",
											"(def (fn1 a) ((x a)) -> a (let (((y a) x)) y))\n       (def fn2 (x) (let (((y a) x)) y))\n       (fn1 1)",
											"Type error:",
											xaeMakeEnv(),
										),
										func() any {
											return alAnd(
												xaeAssertErrMsg(
													"w2-tparam-unbound-in-own-let",
													"(def (fn1 a) ((x a)) -> a (let (((y b) x)) y))\n       (fn1 1)",
													"Type error:",
													xaeMakeEnv(),
												),
												func() any {
													return alAnd(
														xaeAssertErrMsg(
															"w2-tparam-no-leak-top-let",
															"(def (fn1 a) ((x a)) -> a x)\n       (let (((y a) 1)) y)",
															"Type error:",
															xaeMakeEnv(),
														),
														func() any {
															return alAnd(
																xaeAssertErrMsg("w2-bad-hdr-empty", "(def (f) (x) x)", "Type error:", xaeMakeEnv()),
																func() any {
																	return alAnd(
																		xaeAssertErrMsg("w2-bad-hdr-dup", "(def (f a a) ((x a)) x)", "Type error:", xaeMakeEnv()),
																		func() any {
																			return alAnd(
																				xaeAssertErrMsg("w2-bad-hdr-dup-case", "(def (f a A) ((x a)) x)", "Type error:", xaeMakeEnv()),
																				func() any {
																					return alAnd(
																						xaeAssertErrMsg(
																							"w2-bad-hdr-builtin-i64",
																							"(def (f i64) ((x i64)) x)",
																							"Type error:",
																							xaeMakeEnv(),
																						),
																						func() any {
																							return alAnd(
																								xaeAssertErrMsg(
																									"w2-bad-hdr-builtin-type",
																									"(def (f type) ((x type)) x)",
																									"Type error:",
																									xaeMakeEnv(),
																								),
																								func() any {
																									return alAnd(
																										xaeAssertErrMsg("w2-bad-hdr-bang", "(def (f !vec) (x) x)", "Type error:", xaeMakeEnv()),
																										func() any {
																											return alAnd(
																												xaeAssertErrMsg("w2-bad-hdr-slash", "(def (f m/a) (x) x)", "Type error:", xaeMakeEnv()),
																												func() any {
																													return alAnd(
																														xaeAssertErrMsg("w2-bad-hdr-nonsym", "(def (f 123) (x) x)", "Type error:", xaeMakeEnv()),
																														func() any {
																															return alAnd(
																																xaeAssertErrMsg("w2-bad-hdr-improper", "(def (f a . b) (x) x)", "Type error:", xaeMakeEnv()),
																																func() any {
																																	return alAnd(
																																		xaeAssertRun("w2-type-alias-noop", "(type Score i64)", nil, xaeMakeEnv()),
																																		func() any {
																																			return alAnd(
																																				xaeAssertRun(
																																					"w2-type-aliases-core",
																																					"(type Score i64)\n       (type Env (map str Score))\n       (type (Table v) (map str v))\n       (type (Pair2 a) (pair a a))\n       (type Quad (Pair2 (Pair2 Score)))\n       (type (Multi a b) (values a b))\n       (struct Record (hi Score) (env Env))\n       (data Entry (EScore (s Score)) (EEmpty))\n       (def add-score ((a Score) (b Score)) -> Score (+ a b))\n       (def (tbl-get v) ((t (Table v)) (k str)) -> v (map-get t k))\n       (def (mk-pair2 a) ((x a)) -> (Pair2 a) (cons x x))\n       (def (dup2 a) ((x a)) -> (Multi a a) (values x x))\n       (let* (((e Env) (map \"x\" 10))\n              ((q Quad) (cons (cons 1 2) (cons 3 4)))\n              (r (make-record 99 e))\n              (en (EScore 7)))\n         (bind (u v) (dup2 5)\n           (list (add-score 3 4)\n                 (tbl-get e \"x\")\n                 (mk-pair2 8)\n                 (car (car q))\n                 (record-hi r)\n                 (escore-s en)\n                 (+ u v))))",
																																					[]any{7, 10, alCons(8, 8), 1, 99, 7, 10},
																																					xaeMakeEnv(),
																																				),
																																				func() any {
																																					return alAnd(
																																						xaeAssertErrMsg(
																																							"w2-alias-param-guard",
																																							"(type Score i64)\n       (def inc-score ((s Score)) -> Score (+ s 1))\n       (inc-score \"bad\")",
																																							"Type error: expected i64",
																																							xaeMakeEnv(),
																																						),
																																						func() any {
																																							return alAnd(
																																								xaeAssertErrMsg(
																																									"w2-alias-ret-guard",
																																									"(type Score i64)\n       (def bad-ret (x) -> Score x)\n       (bad-ret \"nope\")",
																																									"Type error: expected i64",
																																									xaeMakeEnv(),
																																								),
																																								func() any {
																																									return alAnd(
																																										xaeAssertErr(
																																											"w2-alias-env-param-guard",
																																											"(type Env (map str i64))\n       (def f ((e Env)) -> Env e)\n       (f '(1 2))",
																																											xaeMakeEnv(),
																																										),
																																										func() any {
																																											return alAnd(
																																												xaeAssertErrMsg(
																																													"w2-alias-struct-field-guard",
																																													"(type Score i64)\n       (struct S (x Score))\n       (make-s \"bad\")",
																																													"Type error: expected i64",
																																													xaeMakeEnv(),
																																												),
																																												func() any {
																																													return alAnd(
																																														xaeAssertErrMsg(
																																															"w2-alias-data-field-guard",
																																															"(type Score i64)\n       (data D (DS (x Score)))\n       (DS \"bad\")",
																																															"Type error: expected i64",
																																															xaeMakeEnv(),
																																														),
																																														func() any {
																																															return alAnd(
																																																xaeAssertErrMsg(
																																																	"w2-alias-cycle-direct",
																																																	"(type Loop (list Loop))\n       1",
																																																	"Type error: cyclic type alias",
																																																	xaeMakeEnv(),
																																																),
																																																func() any {
																																																	return alAnd(
																																																		xaeAssertErrMsg(
																																																			"w2-alias-cycle-self",
																																																			"(type A A)\n       1",
																																																			"Type error: cyclic type alias",
																																																			xaeMakeEnv(),
																																																		),
																																																		func() any {
																																																			return alAnd(
																																																				xaeAssertErrMsg(
																																																					"w2-alias-cycle-mutual",
																																																					"(type A (vec B))\n       (type B (map str A))\n       1",
																																																					"Type error: cyclic type alias",
																																																					xaeMakeEnv(),
																																																				),
																																																				func() any {
																																																					return alAnd(
																																																						xaeAssertErrMsg(
																																																							"w2-alias-cycle-param",
																																																							"(type (F a) (G a))\n       (type (G b) (pair b (F b)))\n       1",
																																																							"Type error: cyclic type alias",
																																																							xaeMakeEnv(),
																																																						),
																																																						func() any {
																																																							return alAnd(
																																																								xaeAssertErrMsg(
																																																									"w2-alias-arity-too-many",
																																																									"(type (Table v) (map str v))\n       (def f ((t (Table i64 str))) t)\n       1",
																																																									"Type error:",
																																																									xaeMakeEnv(),
																																																								),
																																																								func() any {
																																																									return alAnd(
																																																										xaeAssertErrMsg(
																																																											"w2-alias-arity-bare",
																																																											"(type (Table v) (map str v))\n       (def f ((t Table)) t)\n       1",
																																																											"Type error:",
																																																											xaeMakeEnv(),
																																																										),
																																																										func() any {
																																																											return alAnd(
																																																												xaeAssertErrMsg(
																																																													"w2-alias-arity-on-zero",
																																																													"(type Score i64)\n       (def f ((s (Score i64))) s)\n       1",
																																																													"Type error:",
																																																													xaeMakeEnv(),
																																																												),
																																																												func() any {
																																																													return alAnd(
																																																														xaeAssertErrMsg(
																																																															"w2-alias-unbound-rhs",
																																																															"(type (Bad a) (pair a b))\n       1",
																																																															"Type error:",
																																																															xaeMakeEnv(),
																																																														),
																																																														func() any {
																																																															return alAnd(
																																																																xaeAssertErrMsg(
																																																																	"w2-alias-malformed-arity",
																																																																	"(type OnlyName)\n       1",
																																																																	"Type error:",
																																																																	xaeMakeEnv(),
																																																																),
																																																																func() any {
																																																																	return alAnd(
																																																																		xaeAssertErrMsg(
																																																																			"w2-alias-empty-tparams",
																																																																			"(type (Bad) i64)\n       1",
																																																																			"Type error:",
																																																																			xaeMakeEnv(),
																																																																		),
																																																																		func() any {
																																																																			return alAnd(
																																																																				xaeAssertErrMsg(
																																																																					"w2-alias-builtin-name",
																																																																					"(type i64 str)\n       1",
																																																																					"Type error:",
																																																																					xaeMakeEnv(),
																																																																				),
																																																																				func() any {
																																																																					return alAnd(
																																																																						xaeAssertRun(
																																																																							"w2-module-aliases-and-generic-defs",
																																																																							"(module M\n         (export Env Table Score swap put-tbl bump)\n         (type PrivInt i64)\n         (type Score PrivInt)\n         (type Env (map str Score))\n         (type (Table v) (map str v))\n         (def (swap a b) ((p (pair a b))) -> (pair b a)\n           (cons (cdr p) (car p)))\n         (def (put-tbl v) ((t (Table v)) (k str) (x v)) -> (Table v)\n           (map-put t k x))\n         (def bump ((s PrivInt)) -> Score (+ s 1)))\n       (import M :as m)\n       (import M :only (Env swap))\n       (def read-env ((e m/Env) (k str)) -> m/Score (map-get e k))\n       (let* (((e Env) (m/put-tbl (map) \"a\" 10))\n              (sw1 (m/swap (cons 1 \"x\")))\n              (sw2 (swap (cons \"y\" 2))))\n         (list (read-env e \"a\") (m/bump 41) sw1 sw2))",
																																																																							[]any{10, 42, alCons("x", 1), alCons(2, "y")},
																																																																							xaeMakeEnv(),
																																																																						),
																																																																						func() any {
																																																																							return alAnd(
																																																																								xaeAssertErrMsg(
																																																																									"w2-module-alias-guard",
																																																																									"(module M\n         (export Score bump)\n         (type Score i64)\n         (def bump ((s Score)) -> Score (+ s 1)))\n       (import M :as m)\n       (m/bump \"bad\")",
																																																																									"Type error: expected i64",
																																																																									xaeMakeEnv(),
																																																																								),
																																																																								func() any {
																																																																									return alAnd(
																																																																										xaeAssertErrMsg(
																																																																											"w2-module-private-alias-blocked",
																																																																											"(module M\n         (export pub)\n         (type Priv i64)\n         (def pub () 1))\n       (import M :as m)\n       (def f ((x m/Priv)) x)\n       1",
																																																																											"Module error:",
																																																																											xaeMakeEnv(),
																																																																										),
																																																																										func() any {
																																																																											return alAnd(
																																																																												xaeAssertRun(
																																																																													"w2-fn-types-with-tparams-and-aliases",
																																																																													"(type Score i64)\n       (type (Mapper a b) (fn (a) b))\n       (type (Thunk a) (fn () a))\n       (def (apply-fn a b) ((f (fn (a) b)) (x a)) -> b (f x))\n       (def (apply-mapper a b) ((f (Mapper a b)) (x a)) -> b (f x))\n       (def (run-thunk a) ((f (fn () a))) -> a (f))\n       (def (run-thunk-alias a) ((f (Thunk a))) -> a (f))\n       (def (combine a b c) ((f (fn (a b) c)) (x a) (y b)) -> c (f x y))\n       (def apply-nested ((f (fn ((pair Score str)) (list Score))) (p (pair Score str))) -> (list Score)\n         (f p))\n       (list\n         (apply-fn (lambda (n) (+ n 1)) 41)\n         (apply-mapper (lambda (s) (len s)) \"hello\")\n         (run-thunk (lambda () 99))\n         (run-thunk-alias (lambda () \"ok\"))\n         (combine (lambda (x y) (cons y x)) 1 \"a\")\n         (apply-nested (lambda (p) (list (car p) (+ (car p) 1))) (cons 10 \"k\")))",
																																																																													[]any{42, 5, 99, "ok", alCons("a", 1), []any{10, 11}},
																																																																													xaeMakeEnv(),
																																																																												),
																																																																												func() any {
																																																																													return alAnd(
																																																																														xaeAssertErr(
																																																																															"w2-fn-type-param-guard",
																																																																															"(def (apply-fn a b) ((f (fn (a) b)) (x a)) -> b (f x))\n       (apply-fn 123 1)",
																																																																															xaeMakeEnv(),
																																																																														),
																																																																														func() any {
																																																																															return alAnd(
																																																																																xaeAssertErr(
																																																																																	"w2-fn-thunk-param-guard",
																																																																																	"(def (run-thunk a) ((f (fn () a))) -> a (f))\n       (run-thunk 123)",
																																																																																	xaeMakeEnv(),
																																																																																),
																																																																																func() any {
																																																																																	return alAnd(
																																																																																		xaeAssertErrMsg(
																																																																																			"w2-fn-type-malformed-noparen",
																																																																																			"(def f ((g (fn i64 i64))) g)\n       1",
																																																																																			"Type error:",
																																																																																			xaeMakeEnv(),
																																																																																		),
																																																																																		func() any {
																																																																																			return alAnd(
																																																																																				xaeAssertErrMsg(
																																																																																					"w2-fn-type-malformed-arity",
																																																																																					"(def f ((g (fn (i64)))) g)\n       1",
																																																																																					"Type error:",
																																																																																					xaeMakeEnv(),
																																																																																				),
																																																																																				func() any {
																																																																																					return alAnd(
																																																																																						xaeAssertErrMsg(
																																																																																							"w2-m5-nested-bang-uvec-umap",
																																																																																							"(def f ((v (!vec (!map str i64)))) v) 1",
																																																																																							"Type error:",
																																																																																							xaeMakeEnv(),
																																																																																						),
																																																																																						func() any {
																																																																																							return alAnd(
																																																																																								xaeAssertErrMsg(
																																																																																									"w2-m5-nested-bang-vec-uvec",
																																																																																									"(def f ((v (vec (!vec i64)))) v) 1",
																																																																																									"Type error:",
																																																																																									xaeMakeEnv(),
																																																																																								),
																																																																																								func() any {
																																																																																									return alAnd(
																																																																																										xaeAssertErrMsg(
																																																																																											"w2-m5-nested-bang-vec-bare",
																																																																																											"(def f ((v (vec !vec))) v) 1",
																																																																																											"Type error:",
																																																																																											xaeMakeEnv(),
																																																																																										),
																																																																																										func() any {
																																																																																											return alAnd(
																																																																																												xaeAssertErrMsg(
																																																																																													"w2-m5-nested-bang-let",
																																																																																													"(let (((v (vec !vec)) #(1))) v)",
																																																																																													"Type error:",
																																																																																													xaeMakeEnv(),
																																																																																												),
																																																																																												func() any {
																																																																																													return alAnd(
																																																																																														xaeAssertErrMsg(
																																																																																															"w2-m5-nested-bang-via-alias",
																																																																																															"(type UVec (!vec i64)) (def f ((xs (list UVec))) xs) 1",
																																																																																															"Type error:",
																																																																																															xaeMakeEnv(),
																																																																																														),
																																																																																														func() any {
																																																																																															return alAnd(
																																																																																																xaeAssertErrMsg(
																																																																																																	"w2-m5-container-arg-int",
																																																																																																	"(def f ((v (vec 1))) v) 1",
																																																																																																	"Type error:",
																																																																																																	xaeMakeEnv(),
																																																																																																),
																																																																																																func() any {
																																																																																																	return alAnd(
																																																																																																		xaeAssertErrMsg(
																																																																																																			"w2-m5-container-arg-str",
																																																																																																			"(def f ((xs (list \"foo\"))) xs) 1",
																																																																																																			"Type error:",
																																																																																																			xaeMakeEnv(),
																																																																																																		),
																																																																																																		func() any {
																																																																																																			return alAnd(
																																																																																																				xaeAssertErrMsg(
																																																																																																					"w2-m5-container-arg-values",
																																																																																																					"(def f ((v (vec values))) v) 1",
																																																																																																					"Type error:",
																																																																																																					xaeMakeEnv(),
																																																																																																				),
																																																																																																				func() any {
																																																																																																					return alAnd(
																																																																																																						xaeAssertErrMsg(
																																																																																																							"w2-m5-container-arg-wild",
																																																																																																							"(def f ((xs (list _))) xs) 1",
																																																																																																							"Type error:",
																																																																																																							xaeMakeEnv(),
																																																																																																						),
																																																																																																						func() any {
																																																																																																							return alAnd(
																																																																																																								xaeAssertErrMsg(
																																																																																																									"w2-m5-container-arg-nil",
																																																																																																									"(def f ((p (pair nil i64))) p) 1",
																																																																																																									"Type error:",
																																																																																																									xaeMakeEnv(),
																																																																																																								),
																																																																																																								func() any {
																																																																																																									return alAnd(
																																																																																																										xaeAssertErrMsg(
																																																																																																											"w2-m5-container-arg-t",
																																																																																																											"(def f ((v (vec t))) v) 1",
																																																																																																											"Type error:",
																																																																																																											xaeMakeEnv(),
																																																																																																										),
																																																																																																										func() any {
																																																																																																											return alAnd(
																																																																																																												xaeAssertErrMsg(
																																																																																																													"w2-m5-ret-vec-bogus",
																																																																																																													"(def f () -> (vec (Bogus)) #(1)) (f)",
																																																																																																													"Type error:",
																																																																																																													xaeMakeEnv(),
																																																																																																												),
																																																																																																												func() any {
																																																																																																													return alAnd(
																																																																																																														xaeAssertErrMsg(
																																																																																																															"w2-m5-ret-vec-bad-arity",
																																																																																																															"(def f () -> (vec (vec i64 str)) #(1)) (f)",
																																																																																																															"Type error:",
																																																																																																															xaeMakeEnv(),
																																																																																																														),
																																																																																																														func() any {
																																																																																																															return alAnd(
																																																																																																																xaeAssertErrMsg(
																																																																																																																	"w2-m5-ret-pvec-bogus",
																																																																																																																	"(def f () -> (pvec (Bogus)) (pvec-empty)) (f)",
																																																																																																																	"Type error:",
																																																																																																																	xaeMakeEnv(),
																																																																																																																),
																																																																																																																func() any {
																																																																																																																	return alAnd(
																																																																																																																		xaeAssertErrMsg(
																																																																																																																			"w2-m5-ret-uvec-bogus",
																																																																																																																			"(def f () -> (!vec (Bogus)) #(1)) (f)",
																																																																																																																			"Type error:",
																																																																																																																			xaeMakeEnv(),
																																																																																																																		),
																																																																																																																		func() any {
																																																																																																																			return alAnd(
																																																																																																																				xaeAssertErrMsg(
																																																																																																																					"w2-m5-mod-ret-vec-bogus",
																																																																																																																					"(module M (export f) (def f () -> (vec (Bogus)) #(1))) (import M) (M/f)",
																																																																																																																					"Type error:",
																																																																																																																					xaeMakeEnv(),
																																																																																																																				),
																																																																																																																				func() any {
																																																																																																																					return alAnd(
																																																																																																																						xaeAssertRun(
																																																																																																																							"w2-m5-ret-refinement-still-works",
																																																																																																																							"(def f ((x i64)) -> (list (= x 5)) (list x))\n       (def g () -> (vec (> (vec-len result) 0)) #(1 2))\n       (list (f 5) (vec-len (g)))",
																																																																																																																							[]any{[]any{5}, 2},
																																																																																																																							xaeMakeEnvCt(),
																																																																																																																						),
																																																																																																																						func() any {
																																																																																																																							return alAnd(
																																																																																																																								xaeAssertErr(
																																																																																																																									"w2-m5-ret-refinement-enforced",
																																																																																																																									"(def f ((x i64)) -> (list (= x 5)) (list x)) (f 6)",
																																																																																																																									xaeMakeEnvCt(),
																																																																																																																								),
																																																																																																																								func() any {
																																																																																																																									return alAnd(
																																																																																																																										xaeAssertRun(
																																																																																																																											"w2-macro-emitted-alias",
																																																																																																																											"(defmacro mk-alias (n ty) `(type ,n ,ty))\n       (mk-alias Score i64)\n       (def (id a) ((x a)) -> a x)\n       (def f ((s Score)) -> Score (+ (id s) 1))\n       (f 41)",
																																																																																																																											42,
																																																																																																																											xaeMakeEnv(),
																																																																																																																										),
																																																																																																																										func() any {
																																																																																																																											return alAnd(
																																																																																																																												xaeAssertRun(
																																																																																																																													"w2-h1-tparam-named-result",
																																																																																																																													"(struct (Box a) (val a))\n       (def (f result) ((x (Box (vec result)))) -> (Box (vec result)) x)\n       (def (g result) ((x (list result))) -> (list result) x)\n       (list (vec-ref (box-val (f (make-box #(10 20)))) 1) (car (g '(7 8))))",
																																																																																																																													[]any{20, 7},
																																																																																																																													xaeMakeEnvCt(),
																																																																																																																												),
																																																																																																																												func() any {
																																																																																																																													return alAnd(
																																																																																																																														xaeAssertRun(
																																																																																																																															"w2-h1-mod-tparam-named-result",
																																																																																																																															"(module M\n         (export Box make-box box-val f g)\n         (struct (Box a) (val a))\n         (def (f result) ((x (Box (vec result)))) -> (Box (vec result)) x)\n         (def (g result) ((x (list result))) -> (list result) x))\n       (import M)\n       (list (vec-ref (box-val (f (make-box #(3 4)))) 0) (cadr (g '(5 6))))",
																																																																																																																															[]any{3, 6},
																																																																																																																															xaeMakeEnvCt(),
																																																																																																																														),
																																																																																																																														func() any {
																																																																																																																															return alAnd(
																																																																																																																																xaeAssertRun(
																																																																																																																																	"w2-h2-mod-macro-generic-def-hygiene",
																																																																																																																																	"(module M\n         (export Score helper mk-swap)\n         (type Score i64)\n         (type a str)\n         (def helper ((x i64)) -> i64 (+ x 1))\n         (defmacro mk-swap (nm)\n           `(def (,nm a b) ((p (pair a b)) (s Score)) -> (pair b Score)\n              (let (((fst a) (car p))\n                    ((snd b) (cdr p))\n                    ((n Score) (helper s)))\n                (cons snd n)))))\n       (import M :only (mk-swap))\n       (mk-swap do-swap)\n       (do-swap (cons 99 \"ok\") 41)",
																																																																																																																																	alCons("ok", 42),
																																																																																																																																	xaeMakeEnv(),
																																																																																																																																),
																																																																																																																																func() any {
																																																																																																																																	return alAnd(
																																																																																																																																		xaeAssertErrMsg(
																																																																																																																																			"w2-h2-mod-macro-generic-def-alias-guard",
																																																																																																																																			"(module M\n         (export Score helper mk-swap)\n         (type Score i64)\n         (def helper ((x i64)) -> i64 (+ x 1))\n         (defmacro mk-swap (nm)\n           `(def (,nm a b) ((p (pair a b)) (s Score)) -> (pair b Score)\n              (cons (cdr p) (helper s)))))\n       (import M :only (mk-swap))\n       (mk-swap do-swap)\n       (do-swap (cons 1 \"ok\") \"bad\")",
																																																																																																																																			"Type error: expected i64",
																																																																																																																																			xaeMakeEnv(),
																																																																																																																																		),
																																																																																																																																		func() any {
																																																																																																																																			return alAnd(
																																																																																																																																				xaeAssertErrMsg(
																																																																																																																																					"w2-m1-ret-map-bogus",
																																																																																																																																					"(def f () -> (map (Bogus)) (map)) (f)",
																																																																																																																																					"Type error:",
																																																																																																																																					xaeMakeEnv(),
																																																																																																																																				),
																																																																																																																																				func() any {
																																																																																																																																					return alAnd(
																																																																																																																																						xaeAssertErrMsg(
																																																																																																																																							"w2-m1-ret-pair-bogus",
																																																																																																																																							"(def f () -> (pair (Bogus)) (cons 1 2)) (f)",
																																																																																																																																							"Type error:",
																																																																																																																																							xaeMakeEnv(),
																																																																																																																																						),
																																																																																																																																						func() any {
																																																																																																																																							return alAnd(
																																																																																																																																								xaeAssertErrMsg(
																																																																																																																																									"w2-m1-ret-umap-bogus",
																																																																																																																																									"(def f () -> (!map (Bogus)) (map)) (f)",
																																																																																																																																									"Type error:",
																																																																																																																																									xaeMakeEnv(),
																																																																																																																																								),
																																																																																																																																								func() any {
																																																																																																																																									return alAnd(
																																																																																																																																										xaeAssertErrMsg(
																																																																																																																																											"w2-m1-mod-ret-map-bogus",
																																																																																																																																											"(module M (export f) (def f () -> (map (Bogus)) (map))) (import M) (M/f)",
																																																																																																																																											"Type error:",
																																																																																																																																											xaeMakeEnv(),
																																																																																																																																										),
																																																																																																																																										func() any {
																																																																																																																																											return alAnd(
																																																																																																																																												xaeAssertRun(
																																																																																																																																													"w2-m1-ret-map-refinement-ok",
																																																																																																																																													"(def f () -> (map (> (len result) 0)) (map \"k\" 1)) (map-get (f) \"k\")",
																																																																																																																																													1,
																																																																																																																																													xaeMakeEnvCt(),
																																																																																																																																												),
																																																																																																																																												func() any {
																																																																																																																																													return alAnd(
																																																																																																																																														xaeAssertErr(
																																																																																																																																															"w2-m1-ret-map-refinement-enforced",
																																																																																																																																															"(def f () -> (map (> (len result) 0)) (map)) (f)",
																																																																																																																																															xaeMakeEnvCt(),
																																																																																																																																														),
																																																																																																																																														func() any {
																																																																																																																																															return alAnd(
																																																																																																																																																xaeAssertErrMsg(
																																																																																																																																																	"w2-m2-nontop-type-in-def",
																																																																																																																																																	"(def f () (type Bad i64) 1) (f)",
																																																																																																																																																	"Unbound symbol: type",
																																																																																																																																																	xaeMakeEnv(),
																																																																																																																																																),
																																																																																																																																																func() any {
																																																																																																																																																	return alAnd(
																																																																																																																																																		xaeAssertErrMsg(
																																																																																																																																																			"w2-m2-nontop-type-in-let",
																																																																																																																																																			"(let ((x 1)) (type Bad i64) x)",
																																																																																																																																																			"Unbound symbol: type",
																																																																																																																																																			xaeMakeEnv(),
																																																																																																																																																		),
																																																																																																																																																		func() any {
																																																																																																																																																			return alAnd(
																																																																																																																																																				xaeAssertErrMsg(
																																																																																																																																																					"w2-m2-nontop-type-in-mod-def",
																																																																																																																																																					"(module M (export f) (def f () (type Bad i64) 1)) (import M) (M/f)",
																																																																																																																																																					"Unbound symbol: type",
																																																																																																																																																					xaeMakeEnv(),
																																																																																																																																																				),
																																																																																																																																																				func() any {
																																																																																																																																																					return alAnd(
																																																																																																																																																						xaeAssertRun(
																																																																																																																																																							"w2-m2-def-and-shadow-type-ok",
																																																																																																																																																							"(type Score i64)\n       (def type ((x Score)) -> Score (+ x 1))\n       (def f () -> (list i64)\n         (list (type 10)\n               (->> 10 type)\n               (let ((type (lambda (a b) (+ a b)))) (type 10 20))))\n       (f)",
																																																																																																																																																							[]any{11, 11, 30},
																																																																																																																																																							xaeMakeEnv(),
																																																																																																																																																						),
																																																																																																																																																						func() any {
																																																																																																																																																							return alAnd(
																																																																																																																																																								xaeAssertRun(
																																																																																																																																																									"w2-m2-mod-def-type-ok",
																																																																																																																																																									"(module M\n         (export type call-t)\n         (def type ((x i64)) -> i64 (+ x 1))\n         (def call-t () -> i64 (type 10)))\n       (import M)\n       (+ (M/call-t) (M/type 20))",
																																																																																																																																																									32,
																																																																																																																																																									xaeMakeEnv(),
																																																																																																																																																								),
																																																																																																																																																								func() any {
																																																																																																																																																									return alAnd(
																																																																																																																																																										xaeAssertErrMsg(
																																																																																																																																																											"w2-m2-progn-struct-type-collision",
																																																																																																																																																											"(progn (struct Foo (x i64)) (type Foo str)) 1",
																																																																																																																																																											"Type error:",
																																																																																																																																																											xaeMakeEnv(),
																																																																																																																																																										),
																																																																																																																																																										func() any {
																																																																																																																																																											return alAnd(
																																																																																																																																																												xaeAssertRun(
																																																																																																																																																													"w2-m2-progn-top-type-ok",
																																																																																																																																																													"(progn (type Score i64) (let (((x Score) 42)) x))",
																																																																																																																																																													42,
																																																																																																																																																													xaeMakeEnv(),
																																																																																																																																																												),
																																																																																																																																																												func() any {
																																																																																																																																																													return alAnd(
																																																																																																																																																														xaeAssertErrMsg(
																																																																																																																																																															"w2-m3-cond-def-clause-type",
																																																																																																																																																															"(let ((def t)) (cond (def (let (((y UnknownType) 1)) y))))",
																																																																																																																																																															"Type error:",
																																																																																																																																																															xaeMakeEnv(),
																																																																																																																																																														),
																																																																																																																																																														func() any {
																																																																																																																																																															return alAnd(
																																																																																																																																																																xaeAssertErrMsg(
																																																																																																																																																																	"w2-m3-qq-vec-unquote-type",
																																																																																																																																																																	"`#(,(let (((y UnknownType) 1)) y))",
																																																																																																																																																																	"Type error:",
																																																																																																																																																																	xaeMakeEnv(),
																																																																																																																																																																),
																																																																																																																																																																func() any {
																																																																																																																																																																	return alAnd(
																																																																																																																																																																		xaeAssertRun(
																																																																																																																																																																			"w2-m3-qq-vec-generic-tparam-ok",
																																																																																																																																																																			"(def (f a) ((x a)) `#(,(let (((y a) x)) y))) (f 7)",
																																																																																																																																																																			[]any{7},
																																																																																																																																																																			xaeMakeEnv(),
																																																																																																																																																																		),
																																																																																																																																																																		func() any {
																																																																																																																																																																			return alAnd(
																																																																																																																																																																				xaeAssertRun(
																																																																																																																																																																					"w2-l1-ret-pred-f64-le-ge",
																																																																																																																																																																					"(def f64<= (a b) (or (f64< a b) (f64= a b)))\n       (def f64>= (a b) (or (f64> a b) (f64= a b)))\n       (def f () -> (list (f64<= (f64 1) (f64 2))) '(1))\n       (def g () -> (list (f64>= (f64 2) (f64 1))) '(2))\n       (list (car (f)) (car (g)))",
																																																																																																																																																																					[]any{1, 2},
																																																																																																																																																																					xaeMakeEnvCt(),
																																																																																																																																																																				),
																																																																																																																																																																				func() any {
																																																																																																																																																																					return alAnd(
																																																																																																																																																																						xaeAssertErr(
																																																																																																																																																																							"w2-l1-ret-pred-f64-le-enforced",
																																																																																																																																																																							"(def f64<= (a b) (or (f64< a b) (f64= a b)))\n       (def f () -> (list (f64<= (f64 3) (f64 2))) '(1))\n       (f)",
																																																																																																																																																																							xaeMakeEnvCt(),
																																																																																																																																																																						),
																																																																																																																																																																						func() any {
																																																																																																																																																																							return alAnd(
																																																																																																																																																																								xaeAssertErrMsg(
																																																																																																																																																																									"w2-alias-exp-blowup-budget",
																																																																																																																																																																									"(type (D0 a) (pair a a))\n       (type (D1 a) (D0 (D0 a)))\n       (type (D2 a) (D1 (D1 a)))\n       (type (D3 a) (D2 (D2 a)))\n       (type (D4 a) (D3 (D3 a)))\n       (type (D5 a) (D4 (D4 a)))\n       (def f ((x (D5 i64))) x)\n       1",
																																																																																																																																																																									"Type error: type alias expansion limit exceeded",
																																																																																																																																																																									xaeMakeEnv(),
																																																																																																																																																																								),
																																																																																																																																																																								func() any {
																																																																																																																																																																									return xaeAssertRun(
																																																																																																																																																																										"thread-compound-head-macro-parity",
																																																																																																																																																																										"(defmacro add10 (x) `(+ ,x 10))\n       (defmacro get-adder (k) `(lambda (x) (+ ,k x)))\n       (list\n         (->> 1 ((lambda (a b) (add10 (+ a b))) (add10 2)))\n         (->> 10 ((get-adder 5))))",
																																																																																																																																																																										[]any{23, 15},
																																																																																																																																																																										xaeMakeEnv(),
																																																																																																																																																																									)
																																																																																																																																																																								},
																																																																																																																																																																							)
																																																																																																																																																																						},
																																																																																																																																																																					)
																																																																																																																																																																				},
																																																																																																																																																																			)
																																																																																																																																																																		},
																																																																																																																																																																	)
																																																																																																																																																																},
																																																																																																																																																															)
																																																																																																																																																														},
																																																																																																																																																													)
																																																																																																																																																												},
																																																																																																																																																											)
																																																																																																																																																										},
																																																																																																																																																									)
																																																																																																																																																								},
																																																																																																																																																							)
																																																																																																																																																						},
																																																																																																																																																					)
																																																																																																																																																				},
																																																																																																																																																			)
																																																																																																																																																		},
																																																																																																																																																	)
																																																																																																																																																},
																																																																																																																																															)
																																																																																																																																														},
																																																																																																																																													)
																																																																																																																																												},
																																																																																																																																											)
																																																																																																																																										},
																																																																																																																																									)
																																																																																																																																								},
																																																																																																																																							)
																																																																																																																																						},
																																																																																																																																					)
																																																																																																																																				},
																																																																																																																																			)
																																																																																																																																		},
																																																																																																																																	)
																																																																																																																																},
																																																																																																																															)
																																																																																																																														},
																																																																																																																													)
																																																																																																																												},
																																																																																																																											)
																																																																																																																										},
																																																																																																																									)
																																																																																																																								},
																																																																																																																							)
																																																																																																																						},
																																																																																																																					)
																																																																																																																				},
																																																																																																																			)
																																																																																																																		},
																																																																																																																	)
																																																																																																																},
																																																																																																															)
																																																																																																														},
																																																																																																													)
																																																																																																												},
																																																																																																											)
																																																																																																										},
																																																																																																									)
																																																																																																								},
																																																																																																							)
																																																																																																						},
																																																																																																					)
																																																																																																				},
																																																																																																			)
																																																																																																		},
																																																																																																	)
																																																																																																},
																																																																																															)
																																																																																														},
																																																																																													)
																																																																																												},
																																																																																											)
																																																																																										},
																																																																																									)
																																																																																								},
																																																																																							)
																																																																																						},
																																																																																					)
																																																																																				},
																																																																																			)
																																																																																		},
																																																																																	)
																																																																																},
																																																																															)
																																																																														},
																																																																													)
																																																																												},
																																																																											)
																																																																										},
																																																																									)
																																																																								},
																																																																							)
																																																																						},
																																																																					)
																																																																				},
																																																																			)
																																																																		},
																																																																	)
																																																																},
																																																															)
																																																														},
																																																													)
																																																												},
																																																											)
																																																										},
																																																									)
																																																								},
																																																							)
																																																						},
																																																					)
																																																				},
																																																			)
																																																		},
																																																	)
																																																},
																																															)
																																														},
																																													)
																																												},
																																											)
																																										},
																																									)
																																								},
																																							)
																																						},
																																					)
																																				},
																																			)
																																		},
																																	)
																																},
																															)
																														},
																													)
																												},
																											)
																										},
																									)
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
}

// Verifies T7 typing & effect parity: (? T), (tuple ...), (future T)/future, (values ...), (fn ... [eff]), effect-poly defs, typed lambda/bind.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeParityT7Types() any {
	return alAnd(
		xaeAssertRun(
			"t7-opt-core",
			"(struct Pt (x i64) (y i64))\n       (struct OptBox (v (? i64)))\n       (data Maybe (Just (v i64)) Nothing)\n       (type OptInt (? i64))\n       (type OptOptInt (? OptInt))\n       (def inc-opt ((x (? i64))) -> (? i64) (if (null x) nil (+ x 1)))\n       (def get-opt2 ((x OptOptInt)) -> (? (? i64)) x)\n       (def opt-str ((s (? str))) -> (? str) s)\n       (def opt-pt ((p (? Pt))) -> (? Pt) p)\n       (def opt-adt ((m (? Maybe))) -> (? Maybe) m)\n       (def opt-list ((xs (? (list i64)))) -> (? (list i64)) xs)\n       (def opt-any ((x (? any))) -> (? any) x)\n       (def opt-bool ((b (? bool))) -> (? bool) b)\n       (list\n         (inc-opt nil)\n         (inc-opt 41)\n         (get-opt2 nil)\n         (get-opt2 9)\n         (opt-str nil)\n         (opt-str \"ok\")\n         (opt-pt nil)\n         (pt-x (opt-pt (make-pt 7 8)))\n         (opt-adt nil)\n         (just-v (opt-adt (Just 5)))\n         (opt-list nil)\n         (opt-list '(1 2))\n         (opt-any \"anything\")\n         (opt-bool nil)\n         (optbox-v (make-optbox nil))\n         (optbox-v (make-optbox 99)))",
			[]any{nil, 42, nil, 9, nil, "ok", nil, 7, nil, 5, nil, []any{1, 2}, "anything", nil, nil, 99},
			xaeMakeEnv(),
		),
		func() any {
			return alAnd(
				xaeAssertErr(
					"t7-opt-param-guard",
					"(def f ((x (? i64))) -> (? i64) x) (f \"bad\")",
					xaeMakeEnv(),
				),
				func() any {
					return alAnd(
						xaeAssertErr("t7-opt-ret-guard", "(def f (x) -> (? str) x) (f 123)", xaeMakeEnv()),
						func() any {
							return alAnd(
								xaeAssertErr(
									"t7-opt-struct-field-guard",
									"(struct OptBox (v (? i64))) (make-optbox \"bad\")",
									xaeMakeEnv(),
								),
								func() any {
									return alAnd(
										xaeAssertErr(
											"t7-opt-struct-ref-guard",
											"(struct Pt (x i64)) (def f ((p (? Pt))) p) (f 42)",
											xaeMakeEnv(),
										),
										func() any {
											return alAnd(
												xaeAssertErrMsg("t7-opt-bare-rejected", "(def f ((x ?)) x) 1", "Type error:", xaeMakeEnv()),
												func() any {
													return alAnd(
														xaeAssertErrMsg(
															"t7-opt-arity-rejected",
															"(def f ((x (? i64 str))) x) 1",
															"Type error:",
															xaeMakeEnv(),
														),
														func() any {
															return alAnd(
																xaeAssertErrMsg(
																	"t7-opt-nested-bang-rejected",
																	"(def f ((x (? !vec))) x) 1",
																	"Type error:",
																	xaeMakeEnv(),
																),
																func() any {
																	return alAnd(
																		xaeAssertRun(
																			"t7-tuple-core",
																			"(type Pair2 (tuple i64 str))\n       (struct WrapT (t (tuple i64 str bool)))\n       (def mk-t ((n i64) (s str)) -> Pair2 (vec n s))\n       (def fst-t ((t (tuple i64 str))) -> i64 (vec-ref t 0))\n       (def opt-t ((t (? (tuple i64 str)))) -> (? (tuple i64 str)) t)\n       (let ((p (mk-t 10 \"hi\"))\n             (w (make-wrapt (vec 1 \"a\" t))))\n         (list (fst-t p) (vec-ref (wrapt-t w) 1) (opt-t nil) (vec-len (opt-t p))))",
																			[]any{10, "a", nil, 2},
																			xaeMakeEnv(),
																		),
																		func() any {
																			return alAnd(
																				xaeAssertErr(
																					"t7-tuple-wrong-len-param",
																					"(def f ((t (tuple i64 str))) t) (f #(1 2 3))",
																					xaeMakeEnv(),
																				),
																				func() any {
																					return alAnd(
																						xaeAssertErr(
																							"t7-tuple-non-vec-param",
																							"(def f ((t (tuple i64 str))) t) (f '(1 \"a\"))",
																							xaeMakeEnv(),
																						),
																						func() any {
																							return alAnd(
																								xaeAssertErr("t7-tuple-wrong-len-ret", "(def f () -> (tuple i64 str) #(1)) (f)", xaeMakeEnv()),
																								func() any {
																									return alAnd(
																										xaeAssertErrMsg(
																											"t7-tuple-empty-rejected",
																											"(def f ((t (tuple))) t) 1",
																											"Type error:",
																											xaeMakeEnv(),
																										),
																										func() any {
																											return alAnd(
																												xaeAssertErrMsg(
																													"t7-tuple-bare-rejected",
																													"(def f ((t tuple)) t) 1",
																													"Type error:",
																													xaeMakeEnv(),
																												),
																												func() any {
																													return alAnd(
																														xaeAssertErrMsg(
																															"t7-tuple-nested-bang-rejected",
																															"(def f ((t (tuple !vec i64))) t) 1",
																															"Type error:",
																															xaeMakeEnv(),
																														),
																														func() any {
																															return alAnd(
																																xaeAssertRun(
																																	"t7-future-core",
																																	"(type IntFut (future i64))\n       (def mk-fut ((x i64)) -> (future i64) (future (+ x 1)))\n       (def run-fut ((f IntFut)) -> i64 (force f))\n       (def run-bare ((f future)) -> i64 (force f))\n       (def opt-fut ((f (? (future i64)))) -> (? i64) (if (null f) nil (force f)))\n       (list (run-fut (mk-fut 41)) (run-bare (future 7)) (opt-fut nil) (opt-fut (future 9)))",
																																	[]any{42, 7, nil, 9},
																																	xaeMakeEnv(),
																																),
																																func() any {
																																	return alAnd(
																																		xaeAssertErr(
																																			"t7-future-param-guard-int",
																																			"(def f ((x (future i64))) (force x)) (f 42)",
																																			xaeMakeEnv(),
																																		),
																																		func() any {
																																			return alAnd(
																																				xaeAssertErr(
																																					"t7-future-param-guard-clo",
																																					"(def f ((x future)) (force x)) (f (lambda () 42))",
																																					xaeMakeEnv(),
																																				),
																																				func() any {
																																					return alAnd(
																																						xaeAssertErr("t7-future-ret-guard", "(def f () -> (future i64) 42) (f)", xaeMakeEnv()),
																																						func() any {
																																							return alAnd(
																																								xaeAssertErrMsg(
																																									"t7-future-arity-rejected",
																																									"(def f ((x (future i64 str))) x) 1",
																																									"Type error:",
																																									xaeMakeEnv(),
																																								),
																																								func() any {
																																									return alAnd(
																																										xaeAssertErrMsg(
																																											"t7-future-nested-bang-rejected",
																																											"(def f ((x (future !vec))) x) 1",
																																											"Type error:",
																																											xaeMakeEnv(),
																																										),
																																										func() any {
																																											return alAnd(
																																												xaeAssertRun(
																																													"t7-eff-poly-and-fn-eff",
																																													"(type (PureFn a b) (fn (a) b !pure))\n       (type (EmptyEffFn a b) (fn (a) b ()))\n       (type (IoFn a b) (fn (a) b !io))\n       (def (apply-eff a b !e) ((f (fn (a) b !e)) (x a)) -> b !e (f x))\n       (def (apply-io-eff a b !e) ((f (fn (a) b (!io !e))) (x a)) -> b (!io !e) (f x))\n       (def (run-only-eff !e) ((f (fn () i64 !e))) -> i64 !e (f))\n       (def (use-pure a b) ((f (PureFn a b)) (g (EmptyEffFn a b)) (x a)) -> (pair b b) (cons (f x) (g x)))\n       (module M\n         (export Box make-box box-v map-box)\n         (struct (Box a) (v a))\n         (def (map-box a b !e) ((bx (Box a)) (f (fn (a) b !e))) -> (Box b) !e\n           (make-box (f (box-v bx)))))\n       (import M :as m)\n       (list\n         (apply-eff (lambda ((n i64)) -> i64 (+ n 1)) 41)\n         (apply-io-eff (lambda ((n i64)) -> i64 (* n 2)) 21)\n         (run-only-eff (lambda () -> i64 99))\n         (use-pure (lambda (x) (+ x 1)) (lambda (x) (+ x 2)) 10)\n         (m/box-v (m/map-box (m/make-box 5) (lambda ((k i64)) -> i64 (* k 3)))))",
																																													[]any{42, 42, 99, alCons(11, 12), 15},
																																													xaeMakeEnv(),
																																												),
																																												func() any {
																																													return alAnd(
																																														xaeAssertErrMsg(
																																															"t7-undeclared-eff-in-fn",
																																															"(def (f a) ((g (fn (a) a !e)) (x a)) -> a (g x)) 1",
																																															"Type error:",
																																															xaeMakeEnv(),
																																														),
																																														func() any {
																																															return alAnd(
																																																xaeAssertErrMsg(
																																																	"t7-undeclared-eff-in-cap",
																																																	"(def (f a) ((x a)) -> a !e x) 1",
																																																	"Unknown capability annotation:",
																																																	xaeMakeEnv(),
																																																),
																																																func() any {
																																																	return alAnd(
																																																		xaeAssertErrMsg(
																																																			"t7-eff-param-builtin-cap-rejected",
																																																			"(def (f !io) (x) x) 1",
																																																			"Type error:",
																																																			xaeMakeEnv(),
																																																		),
																																																		func() any {
																																																			return alAnd(
																																																				xaeAssertErrMsg(
																																																					"t7-eff-param-pure-rejected",
																																																					"(def (f !pure) (x) x) 1",
																																																					"Type error:",
																																																					xaeMakeEnv(),
																																																				),
																																																				func() any {
																																																					return alAnd(
																																																						xaeAssertErrMsg(
																																																							"t7-eff-param-dup-rejected",
																																																							"(def (f !e !E) (x) x) 1",
																																																							"Type error:",
																																																							xaeMakeEnv(),
																																																						),
																																																						func() any {
																																																							return alAnd(
																																																								xaeAssertErrMsg(
																																																									"t7-eff-param-in-struct-rejected",
																																																									"(struct (S !e) (x i64)) 1",
																																																									"Type error:",
																																																									xaeMakeEnv(),
																																																								),
																																																								func() any {
																																																									return alAnd(
																																																										xaeAssertErrMsg(
																																																											"t7-eff-param-in-data-rejected",
																																																											"(data (D !e) (Mk (x i64))) 1",
																																																											"Type error:",
																																																											xaeMakeEnv(),
																																																										),
																																																										func() any {
																																																											return alAnd(
																																																												xaeAssertErrMsg(
																																																													"t7-eff-param-in-type-rejected",
																																																													"(type (T !e) i64) 1",
																																																													"Type error:",
																																																													xaeMakeEnv(),
																																																												),
																																																												func() any {
																																																													return alAnd(
																																																														xaeAssertErrMsg(
																																																															"t7-fn-bad-eff-spec-rejected",
																																																															"(def f ((g (fn (i64) i64 io))) g) 1",
																																																															"Type error:",
																																																															xaeMakeEnv(),
																																																														),
																																																														func() any {
																																																															return alAnd(
																																																																xaeAssertErrMsg(
																																																																	"t7-fn-pure-in-eff-list-rejected",
																																																																	"(def f ((g (fn (i64) i64 (!pure)))) g) 1",
																																																																	"Type error:",
																																																																	xaeMakeEnv(),
																																																																),
																																																																func() any {
																																																																	return alAnd(
																																																																		xaeAssertRun(
																																																																			"t7-typed-lambda-core",
																																																																			"(type Score i64)\n       (module LM\n         (export Pt make-pt pt-x mk-adder)\n         (struct Pt (x i64))\n         (def mk-adder () -> (fn (Pt) Pt)\n           (lambda ((p Pt)) -> Pt (make-pt (+ (pt-x p) 1)))))\n       (import LM :as lm)\n       (def (wrap-lam a !e) ((x a) (f (fn (a) a !e))) -> a !e\n         (let ((g (lambda ((y a)) -> a (f y))))\n           (g x)))\n       (let* ((f1 (lambda ((x Score) y) -> Score (+ x y)))\n              (f2 (lambda ((x i64)) -> (values i64 str) (values (+ x 1) \"ok\")))\n              (f3 (lambda ((x (? i64))) -> (? i64) x))\n              (adder (lm/mk-adder)))\n         (bind ((a i64) (b str)) (f2 41)\n           (list (f1 10 20) a b (f3 nil) (f3 7) (lm/pt-x (adder (lm/make-pt 9)))\n                 (wrap-lam 5 (lambda ((n i64)) -> i64 (* n 4))))))",
																																																																			[]any{30, 42, "ok", nil, 7, 10, 20},
																																																																			xaeMakeEnv(),
																																																																		),
																																																																		func() any {
																																																																			return alAnd(
																																																																				xaeAssertErrMsg(
																																																																					"t7-typed-lambda-param-guard",
																																																																					"(let ((f (lambda ((x i64)) -> i64 (+ x 1)))) (f \"bad\"))",
																																																																					"Type error: expected i64",
																																																																					xaeMakeEnv(),
																																																																				),
																																																																				func() any {
																																																																					return alAnd(
																																																																						xaeAssertErrMsg(
																																																																							"t7-typed-lambda-ret-guard",
																																																																							"(let ((f (lambda (x) -> i64 x))) (f \"bad\"))",
																																																																							"Type error: expected i64",
																																																																							xaeMakeEnv(),
																																																																						),
																																																																						func() any {
																																																																							return alAnd(
																																																																								xaeAssertErr(
																																																																									"t7-typed-lambda-tuple-guard",
																																																																									"(let ((f (lambda ((t (tuple i64 str))) (vec-ref t 0)))) (f #(1)))",
																																																																									xaeMakeEnv(),
																																																																								),
																																																																								func() any {
																																																																									return alAnd(
																																																																										xaeAssertErrMsg(
																																																																											"t7-typed-lambda-bang-param-rejected",
																																																																											"(lambda ((v !vec)) v)",
																																																																											"Type error: uniqueness annotation ! is not supported in lambda/bind",
																																																																											xaeMakeEnv(),
																																																																										),
																																																																										func() any {
																																																																											return alAnd(
																																																																												xaeAssertErrMsg(
																																																																													"t7-typed-lambda-bang-uvec-param-rejected",
																																																																													"(lambda ((v (!vec i64))) v)",
																																																																													"Type error: uniqueness annotation ! is not supported in lambda/bind",
																																																																													xaeMakeEnv(),
																																																																												),
																																																																												func() any {
																																																																													return alAnd(
																																																																														xaeAssertErrMsg(
																																																																															"t7-typed-lambda-bang-ret-rejected",
																																																																															"(lambda (v) -> !vec v)",
																																																																															"Type error: uniqueness annotation ! is not supported in lambda/bind",
																																																																															xaeMakeEnv(),
																																																																														),
																																																																														func() any {
																																																																															return alAnd(
																																																																																xaeAssertErrMsg(
																																																																																	"t7-typed-lambda-bang-alias-rejected",
																																																																																	"(type UV (!vec i64)) (lambda ((v UV)) v)",
																																																																																	"Type error: uniqueness annotation ! is not supported in lambda/bind",
																																																																																	xaeMakeEnv(),
																																																																																),
																																																																																func() any {
																																																																																	return alAnd(
																																																																																		xaeAssertErrMsg(
																																																																																			"t7-typed-lambda-empty-body-after-arrow",
																																																																																			"(lambda ((x i64)) -> i64)",
																																																																																			"lambda -> requires return type and body",
																																																																																			xaeMakeEnv(),
																																																																																		),
																																																																																		func() any {
																																																																																			return alAnd(
																																																																																				xaeAssertErrMsg(
																																																																																					"t7-typed-lambda-dup-param",
																																																																																					"(lambda ((x i64) (X str)) x)",
																																																																																					"Duplicate parameter",
																																																																																					xaeMakeEnv(),
																																																																																				),
																																																																																				func() any {
																																																																																					return alAnd(
																																																																																						xaeAssertErr("t7-typed-lambda-malformed-param", "(lambda ((x i64 extra)) x)", xaeMakeEnv()),
																																																																																						func() any {
																																																																																							return alAnd(
																																																																																								xaeAssertErrMsg(
																																																																																									"t7-typed-lambda-unknown-type",
																																																																																									"(lambda ((x UnknownT)) x)",
																																																																																									"Type error:",
																																																																																									xaeMakeEnv(),
																																																																																								),
																																																																																								func() any {
																																																																																									return alAnd(
																																																																																										xaeAssertRun(
																																																																																											"t7-typed-bind-core",
																																																																																											"(module BM\n         (export PairBox make-pairbox pairbox-a run-bm)\n         (struct PairBox (a i64))\n         (def run-bm () -> (tuple i64 str)\n           (bind ((p PairBox) (s str)) (values (make-pairbox 11) \"hi\")\n             (mv-let ((n i64) tag) (values (pairbox-a p) s)\n               (vec n tag)))))\n       (import BM :as bm)\n       (def (swap-mv a b) ((x a) (y b)) -> (pair b a)\n         (bind ((u a) (v b)) (values x y)\n           (cons v u)))\n       (list (bm/run-bm) (swap-mv 1 \"z\"))",
																																																																																											[]any{[]any{11, "hi"}, alCons("z", 1)},
																																																																																											xaeMakeEnv(),
																																																																																										),
																																																																																										func() any {
																																																																																											return alAnd(
																																																																																												xaeAssertErrMsg(
																																																																																													"t7-typed-bind-bang-rejected",
																																																																																													"(bind ((v !vec)) (values #(1)) v)",
																																																																																													"Type error: uniqueness annotation ! is not supported in lambda/bind",
																																																																																													xaeMakeEnv(),
																																																																																												),
																																																																																												func() any {
																																																																																													return alAnd(
																																																																																														xaeAssertErrMsg(
																																																																																															"t7-typed-mvlet-bang-uvec-rejected",
																																																																																															"(mv-let ((v (!vec i64))) (values #(1)) v)",
																																																																																															"Type error: uniqueness annotation ! is not supported in lambda/bind",
																																																																																															xaeMakeEnv(),
																																																																																														),
																																																																																														func() any {
																																																																																															return alAnd(
																																																																																																xaeAssertErrMsg(
																																																																																																	"t7-typed-bind-bang-alias-rejected",
																																																																																																	"(type UV (!vec i64)) (bind ((v UV)) (values #(1)) v)",
																																																																																																	"Type error: uniqueness annotation ! is not supported in lambda/bind",
																																																																																																	xaeMakeEnv(),
																																																																																																),
																																																																																																func() any {
																																																																																																	return alAnd(
																																																																																																		xaeAssertErrMsg(
																																																																																																			"t7-typed-bind-dup-var",
																																																																																																			"(bind ((a i64) (A str)) (values 1 \"x\") a)",
																																																																																																			"Duplicate variable",
																																																																																																			xaeMakeEnv(),
																																																																																																		),
																																																																																																		func() any {
																																																																																																			return alAnd(
																																																																																																				xaeAssertErr("t7-typed-bind-malformed", "(bind ((a)) (values 1) a)", xaeMakeEnv()),
																																																																																																				func() any {
																																																																																																					return alAnd(
																																																																																																						xaeAssertErrMsg(
																																																																																																							"t7-typed-bind-unknown-type",
																																																																																																							"(bind ((a UnknownT)) (values 1) a)",
																																																																																																							"Type error:",
																																																																																																							xaeMakeEnv(),
																																																																																																						),
																																																																																																						func() any {
																																																																																																							return alAnd(
																																																																																																								xaeAssertRun(
																																																																																																									"t7-adv-mod-4param-fn-starting-with-fn",
																																																																																																									"(module M\n         (export Pt make-pt pt-x call4 mk)\n         (struct Pt (x i64))\n         (def (call4 !e) ((f (fn (fn i64 i64 Pt) i64 !e)) (g fn) (a i64) (b i64) (p Pt)) -> i64 !e\n           (f g a b p))\n         (defmacro mk ()\n           `(lambda ((f (fn (fn i64 i64 Pt) i64)) (g fn) (a i64) (b i64) (p Pt)) -> i64\n              (f g a b p))))\n       (import M :as m)\n       (let ((h (m/mk)))\n         (list\n           (m/call4 (lambda (g a b p) (+ a b (m/pt-x p))) (lambda (x) x) 10 20 (m/make-pt 12))\n           (h (lambda (g a b p) (+ a b (m/pt-x p))) (lambda (x) x) 1 2 (m/make-pt 3))))",
																																																																																																									[]any{42, 6},
																																																																																																									xaeMakeEnv(),
																																																																																																								),
																																																																																																								func() any {
																																																																																																									return alAnd(
																																																																																																										xaeAssertRun(
																																																																																																											"t7-adv-user-type-named-result",
																																																																																																											"(data Result (Ok (v i64)) Err)\n       (def f ((x i64)) -> (? Result) (if (> x 0) (Ok x) nil))\n       (def g ((x i64)) -> (tuple Result) (vec (Ok x)))\n       (def h ((x i64)) -> (future Result) (future (Ok x)))\n       (module RM\n         (export Result make-result result-v mk)\n         (struct Result (v i64))\n         (def mk ((x i64)) -> (? Result) (if (> x 0) (make-result x) nil)))\n       (import RM :as rm)\n       (list (f 0) (ok-v (f 42)) (ok-v (vec-ref (g 7) 0)) (ok-v (force (h 9))) (rm/result-v (rm/mk 11)))",
																																																																																																											[]any{nil, 42, 7, 9, 11},
																																																																																																											xaeMakeEnvCt(),
																																																																																																										),
																																																																																																										func() any {
																																																																																																											return alAnd(
																																																																																																												xaeAssertRun(
																																																																																																													"t7-adv-macro-named-tuple-in-ret-type",
																																																																																																													"(defmacro tuple (&rest xs) `(vec ,@xs))\n       (def f () -> (? (tuple i64 str)) (tuple 1 \"a\"))\n       (vec-ref (f) 0)",
																																																																																																													1,
																																																																																																													xaeMakeEnv(),
																																																																																																												),
																																																																																																												func() any {
																																																																																																													return alAnd(
																																																																																																														xaeAssertErrMsg(
																																																																																																															"t7-h1-lam-mv-ret-slot0",
																																																																																																															"(def mk (x y) (funcall (lambda () -> (values i64 str) (values x y))))\n       (bind (a b) (mk \"bad\" 123) a)",
																																																																																																															"Type error: lambda return slot 0 failed runtime type check",
																																																																																																															xaeMakeEnv(),
																																																																																																														),
																																																																																																														func() any {
																																																																																																															return alAnd(
																																																																																																																xaeAssertErrMsg(
																																																																																																																	"t7-h1-lam-mv-ret-slot1",
																																																																																																																	"(def mk (x y) (funcall (lambda () -> (values i64 str) (values x y))))\n       (bind (a b) (mk 42 123) a)",
																																																																																																																	"Type error: lambda return slot 1 failed runtime type check",
																																																																																																																	xaeMakeEnv(),
																																																																																																																),
																																																																																																																func() any {
																																																																																																																	return alAnd(
																																																																																																																		xaeAssertErrMsg(
																																																																																																																			"t7-h1-lam-mv-ret-missing-slot",
																																																																																																																			"(def mk (x) (funcall (lambda () -> (values i64 str) x)))\n       (bind (a b) (mk 42) a)",
																																																																																																																			"Type error: lambda return slot 1 failed runtime type check",
																																																																																																																			xaeMakeEnv(),
																																																																																																																		),
																																																																																																																		func() any {
																																																																																																																			return alAnd(
																																																																																																																				xaeAssertErrMsg(
																																																																																																																					"t7-h1-lam-mv-1slot-bad",
																																																																																																																					"(def mk (x) (funcall (lambda () -> (values i64) x)))\n       (mk \"bad\")",
																																																																																																																					"Type error: expected i64",
																																																																																																																					xaeMakeEnv(),
																																																																																																																				),
																																																																																																																				func() any {
																																																																																																																					return alAnd(
																																																																																																																						xaeAssertErrMsg(
																																																																																																																							"t7-h1-lam-mv-tail-in-def",
																																																																																																																							"(def f (x y) -> i64 (funcall (lambda () -> (values i64 str) (values x y))))\n       (f 42 123)",
																																																																																																																							"Type error: lambda return slot 1 failed runtime type check",
																																																																																																																							xaeMakeEnv(),
																																																																																																																						),
																																																																																																																						func() any {
																																																																																																																							return alAnd(
																																																																																																																								xaeAssertRun(
																																																																																																																									"t7-h1-lam-mv-ret-ok-and-def-no-mv-guard",
																																																																																																																									"(def mk-ok (x y) (funcall (lambda () -> (values i64 str) (values x y))))\n       (def mk-opt (x) (funcall (lambda () -> (values i64 (? str)) x)))\n       (def mk-1 (x) (funcall (lambda () -> (values i64) x)))\n       (def mk-def (x y) -> (values i64 str) (values x y))\n       (def tail-ok (x y) -> i64 (funcall (lambda () -> (values i64 str) (values x y))))\n       (bind (a b) (mk-ok 42 \"ok\")\n         (bind (c d) (mk-opt 7)\n           (bind (e f) (mk-def \"raw\" 99)\n             (list a b c d (mk-1 11) e f (tail-ok 5 \"z\")))))",
																																																																																																																									[]any{42, "ok", 7, nil, 11, "raw", 99, 5},
																																																																																																																									xaeMakeEnv(),
																																																																																																																								),
																																																																																																																								func() any {
																																																																																																																									return alAnd(
																																																																																																																										xaeAssertErrMsg(
																																																																																																																											"t7-h2-raw-i64-forged-str",
																																																																																																																											"(struct Pt (x i64) (y i64))\n       (def f ((p Pt)) -> i64 42)\n       (f (vec '__struct_pt \"bad\" 2))",
																																																																																																																											"Runtime type error",
																																																																																																																											xaeMakeEnv(),
																																																																																																																										),
																																																																																																																										func() any {
																																																																																																																											return alAnd(
																																																																																																																												xaeAssertErrMsg(
																																																																																																																													"t7-h2-raw-i64-forged-ovf",
																																																																																																																													"(struct Pt (x i64) (y i64))\n       (def f ((p Pt)) -> i64 42)\n       (f (vec '__struct_pt 99999999999999999999 2))",
																																																																																																																													"Runtime type error",
																																																																																																																													xaeMakeEnv(),
																																																																																																																												),
																																																																																																																												func() any {
																																																																																																																													return alAnd(
																																																																																																																														xaeAssertErrMsg(
																																																																																																																															"t7-h2-raw-i64-opt-forged",
																																																																																																																															"(struct Pt (x i64) (y i64))\n       (def f ((p (? Pt))) -> i64 42)\n       (f (vec '__struct_pt '(1) 2))",
																																																																																																																															"Runtime type error",
																																																																																																																															xaeMakeEnv(),
																																																																																																																														),
																																																																																																																														func() any {
																																																																																																																															return alAnd(
																																																																																																																																xaeAssertErrMsg(
																																																																																																																																	"t7-h2-raw-f64-forged-int",
																																																																																																																																	"(struct V2 (x f64) (y f64))\n       (def f ((v V2)) -> i64 42)\n       (f (vec '__struct_v2 1 2))",
																																																																																																																																	"Runtime type error",
																																																																																																																																	xaeMakeEnv(),
																																																																																																																																),
																																																																																																																																func() any {
																																																																																																																																	return alAnd(
																																																																																																																																		xaeAssertErrMsg(
																																																																																																																																			"t7-h2-tup-rejects-raw-i64-struct",
																																																																																																																																			"(struct Pt (x i64) (y i64))\n       (def f ((t (tuple any any any))) -> i64 (vec-len t))\n       (f (make-pt 1 2))",
																																																																																																																																			"Runtime type error",
																																																																																																																																			xaeMakeEnv(),
																																																																																																																																		),
																																																																																																																																		func() any {
																																																																																																																																			return alAnd(
																																																																																																																																				xaeAssertErrMsg(
																																																																																																																																					"t7-h2-tup-rejects-raw-f64-struct",
																																																																																																																																					"(struct V2 (x f64) (y f64))\n       (def f ((t (tuple any any any))) -> i64 (vec-len t))\n       (f (make-v2 1.0 2.0))",
																																																																																																																																					"Runtime type error",
																																																																																																																																					xaeMakeEnv(),
																																																																																																																																				),
																																																																																																																																				func() any {
																																																																																																																																					return alAnd(
																																																																																																																																						xaeAssertRun(
																																																																																																																																							"t7-h2-raw-struct-and-tup-valid",
																																																																																																																																							"(struct Pt (x i64) (y i64))\n       (struct V2 (x f64) (y f64))\n       (struct Boxed (s str) (n i64))\n       (def fp ((p Pt)) -> i64 (pt-y p))\n       (def fv ((v V2)) -> f64 (v2-x v))\n       (def ft ((t (tuple any any any))) -> i64 (vec-len t))\n       (list (fp (make-pt 2000000000000000000 7))\n             (f64->int (fv (make-v2 3.0 4.0)))\n             (ft (vec 'tag 1 2))\n             (ft (make-boxed \"a\" 1)))",
																																																																																																																																							[]any{7, 3, 3, 3},
																																																																																																																																							xaeMakeEnv(),
																																																																																																																																						),
																																																																																																																																						func() any {
																																																																																																																																							return alAnd(
																																																																																																																																								xaeAssertErrMsg(
																																																																																																																																									"t7-l2-opt-i64-param-bigint-ovf",
																																																																																																																																									"(def f ((x (? i64))) -> (? i64) x)\n       (f 2000000000000000000)",
																																																																																																																																									"i64 overflow:",
																																																																																																																																									xaeMakeEnv(),
																																																																																																																																								),
																																																																																																																																								func() any {
																																																																																																																																									return alAnd(
																																																																																																																																										xaeAssertErrMsg(
																																																																																																																																											"t7-l2-opt-i64-ret-bigint-ovf",
																																																																																																																																											"(def f (x) -> (? i64) x)\n       (f 2000000000000000000)",
																																																																																																																																											"i64 overflow:",
																																																																																																																																											xaeMakeEnv(),
																																																																																																																																										),
																																																																																																																																										func() any {
																																																																																																																																											return alAnd(
																																																																																																																																												xaeAssertErrMsg(
																																																																																																																																													"t7-l2-opt-i64-param-non-int",
																																																																																																																																													"(def f ((x (? i64))) -> (? i64) x)\n       (f \"bad\")",
																																																																																																																																													"Type error: expected i64, got string",
																																																																																																																																													xaeMakeEnv(),
																																																																																																																																												),
																																																																																																																																												func() any {
																																																																																																																																													return alAnd(
																																																																																																																																														xaeAssertRun(
																																																																																																																																															"t7-m3-raw-vs-boxed-both-directions",
																																																																																																																																															"(struct Pt (x i64) (y i64))\n       (struct FPt (x f64) (y f64))\n       (struct Pt1 (x i64))\n       (struct Pt4 (a i64) (b i64) (c i64) (d i64))\n       (def take-pt ((p Pt)) -> i64 (Pt-x p))\n       (def take-fpt ((p FPt)) -> f64 (FPt-x p))\n       (def take-tup3 ((t (tuple any any any))) -> i64 99)\n       (def take-opt-pt ((p (? Pt))) -> i64 (if (null p) -1 (Pt-x p)))\n       (def ok-val (th) !try\n         (let ((r (xa-try th)))\n           (if (and (vecp r) (eq (at r 0) 'ok)) (list 'ok (at r 1)) 'err)))\n       (let* ((rp (make-Pt 1 2))\n              (rfp (make-FPt 1.0 2.0))\n              (fp (vec '__struct_Pt 1 2))\n              (ffp (vec '__struct_FPt 1.0 2.0))\n              (rp2 (Pt-with-x rp 10))\n              (rfp2 (FPt-with-x rfp 10.0))\n              (vs-keep (vec-set rp 1 77))\n              (vs-prom0 (vec-set rp 0 '__struct_Pt))\n              (vs-proms (vec-set rp 1 \"hi\"))\n              (vs-fkeep (vec-set rfp 1 77.0))\n              (vs-fprom (vec-set rfp 1 5))\n              (f-lam-pt (lambda ((p Pt)) -> i64 (Pt-x p)))\n              (f-lam-tup3 (lambda ((t (tuple any any any))) -> i64 99))\n              (m1 (put (map) rp 'from-rp))\n              (m2 (put (map) fp 'from-fp)))\n         (list\n           ;; Forge rejection & real acceptance\n           (ok-val (lambda () (take-pt fp)))\n           (ok-val (lambda () (take-fpt ffp)))\n           (ok-val (lambda () (take-tup3 fp)))\n           (ok-val (lambda () (take-tup3 ffp)))\n           (ok-val (lambda () (take-pt rp)))\n           (ok-val (lambda () (take-tup3 rp)))\n           (ok-val (lambda () (take-tup3 rfp)))\n           (ok-val (lambda () (take-opt-pt fp)))\n           (ok-val (lambda () (take-opt-pt rp)))\n           (ok-val (lambda () (Pt-x fp)))\n           (ok-val (lambda () (FPt-x ffp)))\n           (ok-val (lambda () (Pt-with-x fp 10)))\n           (ok-val (lambda () (FPt-with-x ffp 10.0)))\n           ;; Updaters stay raw\n           (ok-val (lambda () (take-pt rp2)))\n           (ok-val (lambda () (take-tup3 rp2)))\n           (ok-val (lambda () (take-tup3 rfp2)))\n           ;; vec-set preserves on representable field write and promotes on slot-0 / non-representable write\n           (ok-val (lambda () (take-pt vs-keep)))\n           (ok-val (lambda () (take-tup3 vs-keep)))\n           (ok-val (lambda () (take-tup3 vs-prom0)))\n           (ok-val (lambda () (take-pt vs-prom0)))\n           (ok-val (lambda () (take-tup3 vs-proms)))\n           (ok-val (lambda () (take-pt vs-proms)))\n           (ok-val (lambda () (take-tup3 vs-fkeep)))\n           (ok-val (lambda () (take-tup3 vs-fprom)))\n           (ok-val (lambda () (take-fpt vs-fprom)))\n           ;; Typed lambda\n           (ok-val (lambda () (f-lam-pt rp)))\n           (ok-val (lambda () (f-lam-pt fp)))\n           (ok-val (lambda () (f-lam-tup3 rp)))\n           (ok-val (lambda () (f-lam-tup3 fp)))\n           ;; Vector interop, lengths (1/2/4 fields), equal, format-sexp/str, predicates, match, pmap-vec/pfold, maps\n           (vecp rp) (vec-len rp) (len rp) (vec-len (make-Pt1 9)) (vec-len (make-Pt4 1 2 3 4))\n           (vec-ref rp 0) (vec-ref rp 1) (at rp -1) (vec-get-or rp 2 -1)\n           (equal rp fp) (equal fp rp) (equal rfp ffp) (equal (list rp) (list fp))\n           (format-sexp rp) (str rp)\n           (Pt-p rp) (Pt-p fp) (FPt-p rfp) (FPt-p ffp)\n           (match rp ((Pt x y) (+ x y)) (_ -1))\n           (match fp ((Pt x y) (+ x y)) (_ -1))\n           (ok-val (lambda () (pmap-vec (lambda (x) (str x)) rp)))\n           (ok-val (lambda () (pfold (lambda (a b) (cat a b)) (lambda (x) (str x)) \"\" rp)))\n           (get m1 (make-Pt 1 2)) (get m1 fp) (get m2 rp)\n           (ok-val (lambda () (take-pt (car (map-keys m1)))))))",
																																																																																																																																															[]any{
																																																																																																																																																alSym("err"),
																																																																																																																																																alSym("err"),
																																																																																																																																																[]any{alSym("ok"), 99},
																																																																																																																																																[]any{alSym("ok"), 99},
																																																																																																																																																[]any{alSym("ok"), 1},
																																																																																																																																																alSym("err"),
																																																																																																																																																alSym("err"),
																																																																																																																																																alSym("err"),
																																																																																																																																																[]any{alSym("ok"), 1},
																																																																																																																																																alSym("err"),
																																																																																																																																																alSym("err"),
																																																																																																																																																alSym("err"),
																																																																																																																																																alSym("err"),
																																																																																																																																																[]any{alSym("ok"), 10},
																																																																																																																																																alSym("err"),
																																																																																																																																																alSym("err"),
																																																																																																																																																[]any{alSym("ok"), 77},
																																																																																																																																																alSym("err"),
																																																																																																																																																[]any{alSym("ok"), 99},
																																																																																																																																																alSym("err"),
																																																																																																																																																[]any{alSym("ok"), 99},
																																																																																																																																																alSym("err"),
																																																																																																																																																alSym("err"),
																																																																																																																																																[]any{alSym("ok"), 99},
																																																																																																																																																alSym("err"),
																																																																																																																																																[]any{alSym("ok"), 1},
																																																																																																																																																alSym("err"),
																																																																																																																																																alSym("err"),
																																																																																																																																																[]any{alSym("ok"), 99},
																																																																																																																																																true,
																																																																																																																																																3,
																																																																																																																																																3,
																																																																																																																																																2,
																																																																																																																																																5,
																																																																																																																																																alSym("__struct_pt"),
																																																																																																																																																1,
																																																																																																																																																2,
																																																																																																																																																2,
																																																																																																																																																true,
																																																																																																																																																true,
																																																																																																																																																true,
																																																																																																																																																true,
																																																																																																																																																"#(__struct_pt 1 2)",
																																																																																																																																																"#(__struct_pt 1 2)",
																																																																																																																																																true,
																																																																																																																																																true,
																																																																																																																																																true,
																																																																																																																																																true,
																																																																																																																																																3,
																																																																																																																																																3,
																																																																																																																																																alSym("err"),
																																																																																																																																																alSym("err"),
																																																																																																																																																alSym("from-rp"),
																																																																																																																																																alSym("from-rp"),
																																																																																																																																																alSym("from-fp"),
																																																																																																																																																[]any{alSym("ok"), 1},
																																																																																																																																															},
																																																																																																																																															xaeMakeEnv(),
																																																																																																																																														),
																																																																																																																																														func() any {
																																																																																																																																															return xaeAssertRun(
																																																																																																																																																"t7-m3-raw-struct-actor-roundtrip",
																																																																																																																																																"(struct Pt (x i64) (y i64))\n       (def take-pt ((p Pt)) -> i64 (Pt-x p))\n       (def take-tup3 ((t (tuple any any any))) -> i64 99)\n       (def echo (dst p) !actors (send dst p))\n       (let* ((rp (make-Pt 41 42))\n              (me (self))\n              (_c (spawn echo (list me rp)))\n              (got (recv))\n              (r-tup (xa-try (lambda () (take-tup3 got)))))\n         (list (take-pt got) (at r-tup 0)))",
																																																																																																																																																[]any{41, alSym("err")},
																																																																																																																																																xaeMakeEnv(),
																																																																																																																																															)
																																																																																																																																														},
																																																																																																																																													)
																																																																																																																																												},
																																																																																																																																											)
																																																																																																																																										},
																																																																																																																																									)
																																																																																																																																								},
																																																																																																																																							)
																																																																																																																																						},
																																																																																																																																					)
																																																																																																																																				},
																																																																																																																																			)
																																																																																																																																		},
																																																																																																																																	)
																																																																																																																																},
																																																																																																																															)
																																																																																																																														},
																																																																																																																													)
																																																																																																																												},
																																																																																																																											)
																																																																																																																										},
																																																																																																																									)
																																																																																																																								},
																																																																																																																							)
																																																																																																																						},
																																																																																																																					)
																																																																																																																				},
																																																																																																																			)
																																																																																																																		},
																																																																																																																	)
																																																																																																																},
																																																																																																															)
																																																																																																														},
																																																																																																													)
																																																																																																												},
																																																																																																											)
																																																																																																										},
																																																																																																									)
																																																																																																								},
																																																																																																							)
																																																																																																						},
																																																																																																					)
																																																																																																				},
																																																																																																			)
																																																																																																		},
																																																																																																	)
																																																																																																},
																																																																																															)
																																																																																														},
																																																																																													)
																																																																																												},
																																																																																											)
																																																																																										},
																																																																																									)
																																																																																								},
																																																																																							)
																																																																																						},
																																																																																					)
																																																																																				},
																																																																																			)
																																																																																		},
																																																																																	)
																																																																																},
																																																																															)
																																																																														},
																																																																													)
																																																																												},
																																																																											)
																																																																										},
																																																																									)
																																																																								},
																																																																							)
																																																																						},
																																																																					)
																																																																				},
																																																																			)
																																																																		},
																																																																	)
																																																																},
																																																															)
																																																														},
																																																													)
																																																												},
																																																											)
																																																										},
																																																									)
																																																								},
																																																							)
																																																						},
																																																					)
																																																				},
																																																			)
																																																		},
																																																	)
																																																},
																																															)
																																														},
																																													)
																																												},
																																											)
																																										},
																																									)
																																								},
																																							)
																																						},
																																					)
																																				},
																																			)
																																		},
																																	)
																																},
																															)
																														},
																													)
																												},
																											)
																										},
																									)
																								},
																							)
																						},
																					)
																				},
																			)
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
									)
								},
							)
						},
					)
				},
			)
		},
	)
}

// Runs the list of self-test suite names, tallying passes and failures and printing the aggregate summary.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeRunAllSuites(suites XaeStrList, passed XaeStrList, failed XaeStrList) int64 {
	if (suites == nil) {
		if (failed == nil) {
			print(alCat("xa_eval_ext self-test PASS (15/15 suites: ", stringJoin(reverse(passed), ", "), ")"))
			return 0
		} else {
			print(alCat("xa_eval_ext self-test FAIL (failed: ", stringJoin(reverse(failed), ", "), ")"))
			return 1
		}
	} else {
		nm := alHead(suites)
		ok := xaeRunSuiteByName(nm)
		if alTruthy(ok) {
			return xaeRunAllSuites(alTail(suites), alCons(nm, passed), failed)
		} else {
			return xaeRunAllSuites(alTail(suites), passed, alCons(nm, failed))
		}
	}
}

// Runs all 15 built-in reference-evaluator verification suites for CLI --self-test.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeRunSelfTest() int64 {
	return xaeRunAllSuites(
		[]any{
			"vec",
			"mv",
			"fx",
			"case",
			"pmap",
			"bytes",
			"str",
			"vis",
			"jit",
			"actor",
			"dist",
			"sys",
			"v2",
			"sprint234",
			"parity",
		},
		nil,
		nil,
	)
}

// Parse flags once so a path or argument that spells --check-contracts stays data.
func xaeCliParse(argv XaeStrList, mode any, evalFile any, callFn any, argsStr any, rawFlag bool, evalExpr any, distArgs any, contracts bool) []any {
	if (argv == nil) {
		return []any{mode, evalFile, callFn, argsStr, rawFlag, evalExpr, distArgs, contracts}
	} else {
		a := alHead(argv)
		rem := alTail(argv)
		if alEqual(a, "--") {
			return []any{mode, evalFile, callFn, argsStr, rawFlag, evalExpr, distArgs, contracts}
		} else if (alEqual(a, "--gc-size") || alEqual(a, "--gc-thresh")) {
			if pairp(rem) {
				return xaeCliParse(
					alTail(rem),
					mode,
					evalFile,
					callFn,
					argsStr,
					rawFlag,
					evalExpr,
					distArgs,
					contracts,
				)
			} else {
				return []any{alSym("err"), alCat("Missing value for ", a)}
			}
		} else if (alEqual(a, "--gc-stats") || alEqual(a, "--profile")) {
			return xaeCliParse(rem, mode, evalFile, callFn, argsStr, rawFlag, evalExpr, distArgs, contracts)
		} else if alEqual(a, "--check-contracts") {
			return xaeCliParse(rem, mode, evalFile, callFn, argsStr, rawFlag, evalExpr, distArgs, true)
		} else if (alEqual(a, "--help") || alEqual(a, "-h")) {
			return []any{alSym("help")}
		} else if alEqual(a, "--self-test") {
			return xaeCliParse(
				rem,
				alSym("self-test"),
				evalFile,
				callFn,
				argsStr,
				rawFlag,
				evalExpr,
				distArgs,
				contracts,
			)
		} else if alEqual(a, "--raw") {
			return xaeCliParse(rem, mode, evalFile, callFn, argsStr, true, evalExpr, distArgs, contracts)
		} else if alEqual(a, "--eval-file") {
			if pairp(rem) {
				return xaeCliParse(
					alTail(rem),
					alSym("eval-file"),
					alHead(rem),
					callFn,
					argsStr,
					rawFlag,
					evalExpr,
					distArgs,
					contracts,
				)
			} else {
				return []any{alSym("err"), "Missing path for --eval-file"}
			}
		} else if alEqual(a, "--call") {
			if pairp(rem) {
				return xaeCliParse(
					alTail(rem),
					mode,
					evalFile,
					alHead(rem),
					argsStr,
					rawFlag,
					evalExpr,
					distArgs,
					contracts,
				)
			} else {
				return []any{alSym("err"), "Missing fn for --call"}
			}
		} else if alEqual(a, "--args") {
			if pairp(rem) {
				return xaeCliParse(
					alTail(rem),
					mode,
					evalFile,
					callFn,
					alHead(rem),
					rawFlag,
					evalExpr,
					distArgs,
					contracts,
				)
			} else {
				return []any{alSym("err"), "Missing sexp for --args"}
			}
		} else if alEqual(a, "--eval") {
			if pairp(rem) {
				return xaeCliParse(
					alTail(rem),
					alSym("eval-expr"),
					evalFile,
					callFn,
					argsStr,
					rawFlag,
					alHead(rem),
					distArgs,
					contracts,
				)
			} else {
				return []any{alSym("err"), "Missing expr for --eval"}
			}
		} else if alEqual(a, "--dist-node2") {
			if (pairp(rem) && pairp(alTail(rem)) && pairp(alTail(alTail(rem)))) {
				return xaeCliParse(
					alTail(alTail(alTail(rem))),
					alSym("dist-node2"),
					evalFile,
					callFn,
					argsStr,
					rawFlag,
					evalExpr,
					[]any{alHead(rem), alHead(alTail(rem)), nth(2, rem)},
					contracts,
				)
			} else {
				return []any{alSym("err"), "Missing args for --dist-node2"}
			}
		} else {
			return []any{alSym("err"), alCat("Unknown CLI option: ", a)}
		}
	}
}

// Prints an evaluation result either raw (for strings under --raw) or formatted via xae-format-sexp.
// !caps: !io
func xaePrintResult(val any, rawFlag any) any {
	if (alTruthy(rawFlag) && stringp(val)) {
		return print(val)
	} else {
		return print(xaeFormatSexp(val))
	}
}

// Loads and evaluates a source file from disk, optionally invoking --call with parsed --args, and returns a process exit code.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeCliEvalFile(path any, callFn any, argsStr any, rawFlag any, contracts bool) any {
	if (sysStat(path) == nil) {
		print("Error: file not found:", path)
		return 1
	} else {
		src := readFile(path)
		env := func() any { if alTruthy(contracts) { return xaeMakeEnvCt() }; return xaeMakeEnv() }()
		loadOk, loadVal, env1 := xaeTryRunEx(src, env)
		if (!alTruthy(loadOk)) {
			print("LispError:", loadVal)
			return 1
		} else if (callFn == nil) {
			xaePrintResult(loadVal, rawFlag)
			return 0
		} else {
			parsedA := func() any { if (argsStr == nil) { return alCons(true, nil) }; return xaeTryParseArgs(argsStr) }()
			if (!alTruthy(alHead(parsedA))) {
				print("LispError:", alTail(parsedA))
				return 1
			} else {
				callR := xaeTryCall(env1, callFn, alTail(parsedA))
				if (!alTruthy(alHead(callR))) {
					print("LispError:", alTail(callR))
					return 1
				} else {
					xaePrintResult(alTail(callR), rawFlag)
					return 0
				}
			}
		}
	}
}

// Evaluates an inline --eval expression string (honoring --check-contracts and --raw) and returns a process exit code.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaeCliEvalExpr(src any, rawFlag any, contracts bool) any {
	env := func() any { if alTruthy(contracts) { return xaeMakeEnvCt() }; return xaeMakeEnv() }()
	r := xaeTryRun(src, env)
	if alTruthy(alHead(r)) {
		xaePrintResult(alTail(r), rawFlag)
		return 0
	} else {
		print("LispError:", alTail(r))
		return 1
	}
}

// Returns the canonical CLI usage line for alien-eval.
func xaeUsageLine() string {
	return "Usage: alien-eval --self-test | --eval-file <path> [--call <fn>] [--args <sexp>] [--raw] [--check-contracts] | --eval <expr> [--raw] [--check-contracts] | --help"
}

// Standalone CLI entry point for alien-eval dispatching self-test, file/expr evaluation, distributed test worker, and help.
// !caps: (!io !fs !net !exec !actors !jit !try)
func xaCliMain() any {
	cfg := xaeCliParse(alTail(sysArgv()), nil, nil, nil, nil, nil, nil, nil, nil)
	mode := alAt(cfg, 0)
	if alEq(mode, alSym("self-test")) {
		return xaeRunSelfTest()
	} else if alEq(mode, alSym("eval-file")) {
		return xaeCliEvalFile(alAt(cfg, 1), alAt(cfg, 2), alAt(cfg, 3), alAt(cfg, 4), alAt(cfg, 7))
	} else if alEq(mode, alSym("eval-expr")) {
		return xaeCliEvalExpr(alAt(cfg, 5), alAt(cfg, 4), alAt(cfg, 7))
	} else if alEq(mode, alSym("dist-node2")) {
		da := alAt(cfg, 6)
		return xaeRunDistNode2(nth(0, da), nth(1, da), nth(2, da))
	} else if alEq(mode, alSym("err")) {
		print("Error:", alAt(cfg, 1))
		return 1
	} else if alEq(mode, alSym("help")) {
		print(xaeUsageLine())
		return 0
	} else {
		print(xaeUsageLine())
		return 1
	}
}

