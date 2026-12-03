// [Alien pure view (go) | 100 fns, 0 structs | 28 effectful]
// effects: sys-exec=7, spawn=1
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
func alAt(v any, i int64) any {
	switch x := v.(type) {
	case string:
		if i < 0 { i += int64(len(x)) }
		return int64(x[i])
	case []any:
		if i < 0 { i += int64(len(x)) }
		return x[i]
	default:
		return nil
	}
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
func alRecv() any { return nil }
func alValues(xs ...any) []any { return xs }

// List of string tokens (argument vectors, generator pools, variable names, lines).
type XafzStrList = []string

// In-scope generated variable binding paired with its fix61-safety flag.
type XafzVarEntry = struct{ Head string; Tail bool }

// Lexical environment of generated integer variables.
type XafzVarList = []XafzVarEntry

// Map from string case ID to formatted JIT output string.
type XafzStrMap = map[string]string

// Heterogeneous runtime configuration map for fuzz flags and helper binary paths.
type XafzCfg = map[string]any

// Sampled JIT-batch case pairing case index with Alien source text.
type XafzEvalCase = struct{ Head int64; Tail string }

// List of sampled JIT-batch cases to cross-check against alien-eval.
type XafzEvalCaseList = []XafzEvalCase

// Success/failure status paired with a string payload (path or diagnostic message).
type XafzOkStr = struct{ Head bool; Tail string }

// Success/failure status paired with an optional payload or diagnostic value.
type XafzOkAny = struct{ Head bool; Tail any }

// List of actor pool job descriptors or curated regression case tuples.
type XafzJobList = [][]any

// List of worker actor process IDs in the bounded parallel pool.
type XafzPidList = []AlPid

// Map from worker actor PID to active job metadata.
type XafzActiveMap = map[AlPid][]any

// Map from deterministic job index to settled worker result tuple.
type XafzPoolResMap = map[int64][]any

// Predicate over an ASCII byte code for string scanning helpers.
type XafzBytePred = func(int64) bool

// Check whether a byte code is ASCII whitespace (space, tab, LF, CR).
func xafIsWs(cc int64) bool {
	return ((cc == 32) || (cc == 9) || (cc == 10) || (cc == 13))
}

// Check whether a byte code is an ASCII newline byte (LF or CR).
func xafIsNl(cc int64) bool {
	return ((cc == 10) || (cc == 13))
}

// Advance from idx up to n while ASCII bytes satisfy the given byte predicate.
func xafScanLeftWhile(s string, idx int64, n int64, pred XafzBytePred) int64 {
	if (idx >= n) {
		return n
	} else if alTruthy(pred(alAt(s, idx))) {
		return xafScanLeftWhile(s, alWrap((idx + 1)), n, pred)
	} else {
		return idx
	}
}

// Retreat from end down to lo while preceding ASCII bytes satisfy the given byte predicate.
func xafScanRightWhile(s string, end int64, lo int64, pred XafzBytePred) int64 {
	if (end <= lo) {
		return lo
	} else if alTruthy(pred(alAt(s, alWrap((end - 1))))) {
		return xafScanRightWhile(s, alWrap((end - 1)), lo, pred)
	} else {
		return end
	}
}

// Advance past leading ASCII whitespace to find the first non-blank index.
func xafTrimLeft(s string, idx int64, n int64) int64 {
	return xafScanLeftWhile(s, idx, n, xafIsWs)
}

// Retreat past trailing ASCII whitespace to find the trimmed exclusive end index.
func xafTrimRight(s string, end int64, lo int64) int64 {
	return xafScanRightWhile(s, end, lo, xafIsWs)
}

// Strip leading and trailing ASCII whitespace from captured tool output.
func xafTrim(s string) string {
	n := alLen(s)
	lo := xafTrimLeft(s, 0, n)
	hi := xafTrimRight(s, n, lo)
	if (lo >= hi) {
		return ""
	} else {
		return alSub(s, lo, hi)
	}
}

// Test whether a substring appears anywhere in a string (used for output/axiom checks).
func xafContains(hay string, needle string) bool {
	return (stringFind(hay, needle, 0) >= 0)
}

// Truncate diagnostic output to a bounded prefix for compact failure reports.
func xafTrunc(s string, maxn int64) string {
	if (alLen(s) <= maxn) {
		return s
	} else {
		return alSub(s, 0, maxn)
	}
}

// Join a directory and relative filename with a single slash separator.
func xafPathJoin(dir string, name string) string {
	n := alLen(dir)
	if (n == 0) {
		return name
	} else if (alAt(dir, alWrap((n - 1))) == 47) {
		return alCat(dir, name)
	} else {
		return alCat(dir, "/", name)
	}
}

// Check whether a path exists on disk via sys-stat.
// !caps: !fs-ro
func xafFileExistsP(path string) bool {
	return (!(sysStat(path) == nil))
}

// Check that a path is a non-directory entry with at least one execute mode bit set.
// !caps: !fs-ro
func xafExecutableP(path string) bool {
	st := sysStat(path)
	return ((!(st == nil)) && (!(alTruthy(nth(3, st)))) && (!((nth(2, st) & 73) == 0)))
}

// Compute non-negative elapsed milliseconds since a monotonic nanosecond timestamp.
// !caps: !io
func xafMsSince(t0 any) any {
	dt := (sysTimeNs() - t0)
	if (dt < 0) {
		return 0
	} else {
		return alDiv(dt, 1000000)
	}
}

// Tail-recursively parse unsigned base-10 ASCII digits, returning nil on non-digits.
func xafParseUintLoop(s string, i int64, n int64, acc any) any {
	if (i >= n) {
		return acc
	} else {
		c := alAt(s, i)
		if ((c >= 48) && (c <= 57)) {
			return xafParseUintLoop(s, alWrap((i + 1)), n, ((acc * 10) + alWrap((c - 48))))
		} else {
			return nil
		}
	}
}

// Parse a non-empty unsigned decimal integer string for CLI flags and batch counts.
func xafParseUint(s string) any {
	n := alLen(s)
	if (n == 0) {
		return nil
	} else {
		return xafParseUintLoop(s, 0, n, 0)
	}
}

// Return the element at a zero-based index in a list, or default if out of range.
func xafNthListOr[A any](xs []A, idx int64, default_ A) A {
	if (idx <= 0) {
		return alListHeadOr(xs, default_)
	} else if (xs == nil) {
		return default_
	} else {
		return xafNthListOr(alTail(xs), alWrap((idx - 1)), default_)
	}
}

// Return the element at a zero-based index in a list, or nil if out of range.
func xafNthList[A any](xs []A, idx int64) any {
	if (xs == nil) {
		return nil
	} else if (idx <= 0) {
		return alHead(xs)
	} else {
		return xafNthList(alTail(xs), alWrap((idx - 1)))
	}
}

// Tail-recursive accumulator helper counting elements in a list.
func xafListLenLoop[A any](xs []A, acc int64) int64 {
	if (xs == nil) {
		return acc
	} else {
		return xafListLenLoop(alTail(xs), alWrap((acc + 1)))
	}
}

// Compute the length of a list without deep call-stack growth.
func xafListLen[A any](xs []A) int64 {
	return xafListLenLoop(xs, 0)
}

// Deduplicate shadowed variables and retain only fix61-safe bindings for Lean-compatible generation.
func xafFilterFixVars(vars XafzVarList, seen XafzStrList, acc XafzVarList) XafzVarList {
	if (vars == nil) {
		return reverse(acc)
	} else {
		ent := alHead(vars)
		nm := alHead(ent)
		if alTruthy(member(nm, seen)) {
			return xafFilterFixVars(alTail(vars), seen, acc)
		} else {
			return xafFilterFixVars(alTail(vars), alCons(nm, seen), func() any { if alTruthy(alTail(ent)) { return alCons(ent, acc) }; return acc }())
		}
	}
}

// Step the deterministic 32-bit Xorshift PRNG (seeding 0 to a nonzero default) and return state + 31-bit value.
func xafRngNext(seed int64) (any, any) {
	s0 := (seed & 4294967295)
	s1 := func() any { if (s0 == 0) { return 2463534242 }; return s0 }()
	x1 := ((s1 ^ alWrap((s1 << 13))) & 4294967295)
	x2 := (x1 ^ (x1 >> 17))
	x3 := ((x2 ^ alWrap((x2 << 5))) & 4294967295)
	return x3, (x3 & 2147483647)
}

// Sample a uniform integer in [0, n) from the pure Xorshift32 PRNG stream.
func xafRngRange(seed int64, n int64) (any, any) {
	s2, r := xafRngNext(seed)
	return s2, func() any { if (n <= 0) { return 0 }; return alMod(r, n) }()
}

// Select a random element from a list using the pure PRNG stream.
func xafRngPick[A any](seed int64, xs []A) (any, any) {
	n := xafListLen(xs)
	s2, idx := xafRngRange(seed, n)
	return s2, xafNthList(xs, idx)
}

// Pool of integer literals emphasizing zero, small values, and signed 61-bit fixnum extremes.
func xafIntBoundaryPool() XafzStrList {
	return []any{
		"0",
		"1",
		"-1",
		"2",
		"-3",
		"7",
		"42",
		"1000",
		"1152921504606846975",
		"-1152921504606846976",
	}
}

// Pool of small integer constants used for ADT leaves, struct fields, and stress parameters.
func xafSmallIntPool() XafzStrList {
	return []any{"0", "1", "-1", "2", "3", "5", "7", "11", "42", "100"}
}

// Map an index to a generic arbitrary-precision integer comparison operator.
func xafIntCmpOp(idx int64) string {
	return xafNthListOr([]any{"<", "<=", ">", ">=", "="}, idx, "<")
}

// Map an index to a fixnum-specialized comparison operator.
func xafFxCmpOp(idx int64) string {
	return xafNthListOr([]any{"fx<", "fx<=", "fx>", "fx>=", "fx="}, idx, "fx<")
}

// Map an index to a generic arbitrary-precision integer binary arithmetic operator.
func xafIntBinOp(idx int64) string {
	return xafNthListOr([]any{"+", "-", "*"}, idx, "+")
}

// Map an index to a fixnum-specialized binary arithmetic operator.
func xafFxBinOp(idx int64) string {
	return xafNthListOr([]any{"fx+", "fx-", "fx*"}, idx, "fx+")
}

// Generate an integer expression leaf, choosing an in-scope variable or a boundary constant.
func xafGenIntLeaf(seed int64, vars XafzVarList, fixOnly bool) (any, any) {
	pool := func() any { if alTruthy(fixOnly) { return xafFilterFixVars(vars, nil, nil) }; return vars }()
	s2, k := xafRngRange(seed, 4)
	if ((!(pool == nil)) && (k == 0)) {
		s3, ent := xafRngPick(s2, pool)
		return s3, alHead(ent)
	} else {
		return xafRngPick(s2, xafIntBoundaryPool())
	}
}

// Note: xa_lean.aln xal-fix61-expr-p accepts constants, fix-marked vars,
// fx+ / fx- / fx*, and (if ...) of fix61 exprs (never let/let* inside fx args).
// Recursively synthesize a random integer/fixnum S-expression with branches, let, and shadowing let*.
func xafGenIntExpr(seed int64, depth int64, vars XafzVarList, vid int64, fixOnly bool) (any, any, any) {
	if (depth <= 0) {
		s2, leaf := xafGenIntLeaf(seed, vars, fixOnly)
		return s2, vid, leaf
	} else {
		s2, mode := xafRngRange(seed, func() any { if alTruthy(fixOnly) { return 5 }; return 8 }())
		if (mode == 0) {
			s3, leaf := xafGenIntLeaf(s2, vars, fixOnly)
			return s3, vid, leaf
		} else if ((mode == 1) || (mode == 2)) {
			s3, opIdx := xafRngRange(s2, 3)
			op := func() any { if alTruthy(fixOnly) { return xafFxBinOp(opIdx) }; return xafIntBinOp(opIdx) }()
			s4, v2, e1 := xafGenIntExpr(s3, alWrap((depth - 1)), vars, vid, fixOnly)
			s5, v3, e2 := xafGenIntExpr(s4, alWrap((depth - 1)), vars, v2, fixOnly)
			return s5, v3, alCat("(", op, " ", e1, " ", e2, ")")
		} else if (mode == 3) {
			s3, opIdx := xafRngRange(s2, 5)
			cop := func() any { if alTruthy(fixOnly) { return xafFxCmpOp(opIdx) }; return xafIntCmpOp(opIdx) }()
			s4, v2, c1 := xafGenIntExpr(s3, alWrap((depth - 1)), vars, vid, fixOnly)
			s5, v3, c2 := xafGenIntExpr(s4, alWrap((depth - 1)), vars, v2, fixOnly)
			s6, v4, t1 := xafGenIntExpr(s5, alWrap((depth - 1)), vars, v3, fixOnly)
			s7, v5, t2 := xafGenIntExpr(s6, alWrap((depth - 1)), vars, v4, fixOnly)
			return s7, v5, alCat("(if (", cop, " ", c1, " ", c2, ") ", t1, " ", t2, ")")
		} else if (mode == 4) {
			s3, opIdx := xafRngRange(s2, 3)
			op := xafFxBinOp(opIdx)
			s4, v2, e1 := xafGenIntExpr(s3, alWrap((depth - 1)), vars, vid, true)
			s5, v3, e2 := xafGenIntExpr(s4, alWrap((depth - 1)), vars, v2, true)
			return s5, v3, alCat("(", op, " ", e1, " ", e2, ")")
		} else if (mode == 5) {
			n1 := alCat("v", alStr(vid))
			n2 := alCat("v", alStr(alWrap((vid + 1))))
			vid2 := alWrap((vid + 2))
			s3, f1r := xafRngRange(s2, 2)
			s4, f2r := xafRngRange(s3, 2)
			f1 := (f1r == 0)
			f2 := (f2r == 0)
			s5, v3, e1 := xafGenIntExpr(s4, alWrap((depth - 1)), vars, vid2, f1)
			s6, v4, e2 := xafGenIntExpr(s5, alWrap((depth - 1)), vars, v3, f2)
			vars2 := alCons(alCons(n1, f1), alCons(alCons(n2, f2), vars))
			s7, v5, bd := xafGenIntExpr(s6, alWrap((depth - 1)), vars2, v4, nil)
			return s7, v5, alCat("(let ((", n1, " ", e1, ") (", n2, " ", e2, ")) ", bd, ")")
		} else {
			n1 := alCat("v", alStr(vid))
			vid1 := alWrap((vid + 1))
			s3, shR := xafRngRange(s2, 3)
			s4, f1r := xafRngRange(s3, 2)
			s5, f2r := xafRngRange(s4, 2)
			f1 := (f1r == 0)
			f2 := (f2r == 0)
			shad := ((shR == 0) && (!(vars == nil)))
			n2 := func() any { if alTruthy(shad) { return alHead(alHead(vars)) }; return alCat("v", alStr(vid1)) }()
			vid2 := func() any { if alTruthy(shad) { return vid1 }; return alWrap((vid1 + 1)) }()
			s6, v3, e1 := xafGenIntExpr(s5, alWrap((depth - 1)), vars, vid2, f1)
			vars1 := alCons(alCons(n1, f1), vars)
			s7, v4, e2 := xafGenIntExpr(s6, alWrap((depth - 1)), vars1, v3, f2)
			vars2 := alCons(alCons(n2, f2), vars1)
			s8, v5, bd := xafGenIntExpr(s7, alWrap((depth - 1)), vars2, v4, nil)
			return s8, v5, alCat("(let* ((", n1, " ", e1, ") (", n2, " ", e2, ")) ", bd, ")")
		}
	}
}

// Synthesize a full typed integer/fixnum fuzz program (f-help + fuzz-main) compatible with the Lean 4 oracle.
func xafGenIntProg(seed int64) (any, any) {
	hvars := []any{alCons("a", true), alCons("b", true)}
	s2, v1, hbody := xafGenIntExpr(seed, 2, hvars, 0, nil)
	s3, v2, arg1 := xafGenIntExpr(s2, 2, nil, v1, true)
	s4, v3, arg2 := xafGenIntExpr(s3, 2, nil, v2, true)
	s5, v4, mbody := xafGenIntExpr(s4, 3, nil, v3, nil)
	src := stringJoin(
		[]any{
			alCat("(def f-help ((a i64) (b i64)) ", hbody, ")"),
			alCat("(def fuzz-main () (+ (f-help ", arg1, " ", arg2, ") ", mbody, "))"),
		},
		"\n",
	)
	return s5, src
}

// Recursively synthesize a random FTree ADT literal up to the requested nesting depth.
func xafGenFtree(seed int64, depth int64) (any, any) {
	if (depth <= 0) {
		s2, kind := xafRngRange(seed, 3)
		if (kind == 0) {
			return s2, "(FZero)"
		} else {
			s3, c := xafRngPick(s2, xafSmallIntPool())
			return s3, alCat("(FLeaf ", c, ")")
		}
	} else {
		s2, kind := xafRngRange(seed, 4)
		if (kind == 0) {
			return s2, "(FZero)"
		} else if (kind == 1) {
			s3, c := xafRngPick(s2, xafSmallIntPool())
			return s3, alCat("(FLeaf ", c, ")")
		} else {
			s3, l := xafGenFtree(s2, alWrap((depth - 1)))
			s4, r := xafGenFtree(s3, alWrap((depth - 1)))
			return s4, alCat("(FNode ", l, " ", r, ")")
		}
	}
}

// Synthesize an ADT/struct/nested-match fuzz program exercising FTree constructors, FPair updates, and wildcards.
func xafGenAdtProg(seed int64) (any, any) {
	s2, w1 := xafRngPick(seed, xafSmallIntPool())
	s3, w2 := xafRngPick(s2, xafSmallIntPool())
	s4, w3 := xafRngPick(s3, xafSmallIntPool())
	s5, w4 := xafRngPick(s4, xafSmallIntPool())
	s6, t1 := xafGenFtree(s5, 3)
	s7, t2 := xafGenFtree(s6, 2)
	s8, wildKind := xafRngRange(s7, 2)
	s9, useUpdate := xafRngRange(s8, 2)
	wildTok := func() any { if (wildKind == 0) { return "_" }; return "t" }()
	pExpr := func() any { if (useUpdate == 0) { return alCat("(make-fpair ", w1, " ", w2, ")") }; return alCat("(fpair-with-a (make-fpair ", w1, " ", w2, ") ", w3, ")") }()
	src := stringJoin(
		[]any{
			"(data FTree (FZero) (FLeaf (v i64)) (FNode (l FTree) (r FTree)))",
			"(struct FPair (a i64) (b i64))",
			"(def eval-ft ((tr FTree)) -> i64",
			"  (match tr",
			alCat("    ((FZero) ", w1, ")"),
			"    ((FLeaf v) v)",
			alCat("    ((FNode (FLeaf x) (FLeaf y)) (+ ", w2, " (+ x y)))"),
			alCat("    ((FNode (FLeaf x) _) (+ ", w3, " x))"),
			"    ((FNode l r) (+ (eval-ft l) (eval-ft r)))))",
			"(def mix-fp ((p FPair) (k i64)) -> i64",
			"  (+ (fpair-a p) (+ (fpair-b p) k)))",
			"(def nested-chk ((tr FTree)) -> i64",
			"  (match tr",
			alCat("    ((FNode (FNode (FLeaf a) _) _) (+ a ", w4, "))"),
			"    ((FNode _ (FLeaf b)) b)",
			"    ((FLeaf v) v)",
			alCat("    (", wildTok, " ", w1, ")))"),
			"(def fuzz-main () -> i64",
			alCat("  (let* ((tr1 ", t1, ")"),
			alCat("         (tr2 ", t2, ")"),
			alCat("         (fp ", pExpr, "))"),
			"    (+ (eval-ft tr1) (+ (nested-chk tr2) (mix-fp fp (eval-ft tr2))))))",
		},
		"\n",
	)
	return s9, src
}

// Synthesize a -O2 stress program covering lexical shadowing, closure capture, FBIP vector loops, aliasing, and LICM.
// Avoids reserved __xa_licm_0 naming when generating programs destined for the JIT batch harness.
func xafGenO2StressProgEx(seed int64, forJit bool) (any, any) {
	s2, nRaw := xafRngRange(seed, 20)
	s3, itRaw := xafRngRange(s2, 35)
	s4, k1 := xafRngPick(s3, xafSmallIntPool())
	s5, k2 := xafRngPick(s4, xafSmallIntPool())
	s6, k3 := xafRngPick(s5, xafSmallIntPool())
	s7, licmN := xafRngRange(s6, 15)
	vlen := alWrap((8 + nRaw))
	iters := alWrap((12 + itRaw))
	ln := alWrap((3 + licmN))
	licmBind := func() any { if alTruthy(forJit) { return "    (let ((licm-tmp (f64 999))" }; return "    (let ((__xa_licm_0 (f64 999))" }()
	src := stringJoin(
		[]any{
			"(def- o2-let-shad ((x i64) (y i64) (z i64) g)",
			"  (let ((a (cons x y)) (fx+ g))",
			"    (fx+ (fx+ x y) (fx+ (car a) z))))",
			"(def- o2-let-clo ((x i64) (k i64))",
			"  (let* ((a (cons x k))",
			"         (f (let ((c (car a))) (lambda (u) (+ u c))))",
			"         (k (fx+ k 7)))",
			"    (list (funcall f k) (cdr a))))",
			"(def- o2-iv-loop ((i i64) (n i64) (v i64-vec) (m i64)) -> i64-vec",
			"  (if (fx>= i n) v",
			"    (o2-iv-loop (fx+ i 1) n (i64-vec-set v (fxmod i m) (fx+ i 1)) m)))",
			"(def- o2-fv-loop ((i i64) (n i64) (v f64-vec) (m i64)) -> f64-vec",
			"  (if (fx>= i n) v",
			"    (o2-fv-loop (fx+ i 1) n (f64-vec-set v (fxmod i m) (f64 (fx+ i 2))) m)))",
			"(def- o2-vv-loop ((i i64) (n i64) (v vec) (m i64)) -> vec",
			"  (if (fx>= i n) v",
			"    (o2-vv-loop (fx+ i 1) n (vec-set v (fxmod i m) (fx+ i 3)) m)))",
			"(def- o2-mk-f64-list ((n i64) (acc list)) -> list",
			"  (if (fx<= n 0) acc (o2-mk-f64-list (fx- n 1) (cons (f64 1) acc))))",
			"(def- o2-vec-sum ((v vec) (i i64) (n i64) (acc i64)) -> i64",
			"  (if (fx>= i n) acc (o2-vec-sum v (fx+ i 1) n (fx+ acc (vec-ref v i)))))",
			"(def- o2-licm-loop ((a f64) (b f64) (c f64) (n i64)) -> f64",
			"  (if (fx<= n 0) a",
			licmBind,
			"          (inv (f64+ (f64+ b b) (f64* c (f64 2)))))",
			"      (o2-licm-loop (f64+ a inv) b c (fx- n 1)))))",
			"(def fuzz-main ()",
			alCat("  (let* ((sh (o2-let-shad ", k1, " ", k2, " ", k3, " (lambda (u v) (+ u (* v 2)))))"),
			alCat("         (cl (o2-let-clo ", k1, " ", k2, "))"),
			alCat("         (iv0 (i64-vec-make ", alStr(vlen), " 5))"),
			alCat("         (iv1 (o2-iv-loop 0 ", alStr(iters), " iv0 ", alStr(vlen), "))"),
			alCat("         (fv0 (f64-vec-from-list (o2-mk-f64-list ", alStr(vlen), " nil)))"),
			alCat("         (fv1 (o2-fv-loop 0 ", alStr(iters), " fv0 ", alStr(vlen), "))"),
			"         (vv0 (vec 0 0 0 0 0 0 0 0))",
			alCat("         (vv1 (o2-vv-loop 0 ", alStr(iters), " vv0 8))"),
			"         (al0 (i64-vec-make 4 7))",
			"         (al1 (o2-iv-loop 0 4 al0 4))",
			alCat("         (lc (f64->int (o2-licm-loop (f64 0) (f64 ", k1, ") (f64 ", k2, ") ", alStr(ln), "))))"),
			"    (list sh cl (i64-vec-sum iv1) (f64->int (f64-vec-sum fv1))",
			"          (o2-vec-sum vv1 0 8 0) (i64-vec-ref al0 0) (i64-vec-ref al1 0) lc)))",
		},
		"\n",
	)
	return s7, src
}

// Synthesize the default AOT -O2 stress program (including __xa_licm_0 collision testing).
func xafGenO2StressProg(seed int64) any {
	return xafGenO2StressProgEx(seed, nil)
}

// Pool of out-of-bounds and fixnum-extreme indices for adversarial bounds-check fuzzing.
func xafAdvOobPool() XafzStrList {
	return []any{"1000", "-1000", "99", "-99", "1152921504606846975", "-1152921504606846976"}
}

// Pool of ill-typed runtime values used to provoke dynamic type-tag errors under xa-try.
func xafAdvBadPool() XafzStrList {
	return []any{"0", "nil", "t", "(vec 1 2)", "'(1 2)", "(f64 1)"}
}

// Synthesize one adversarial xa-try check probing OOB indexing or wrong-type string/vector operations.
func xafAdvPickOne(seed int64, idx int64) (any, any) {
	s2, oob := xafRngPick(seed, xafAdvOobPool())
	s3, bad := xafRngPick(s2, xafAdvBadPool())
	s4, kind := xafRngRange(s3, 14)
	expr := func() any {
		__xar_case_k := kind
		switch __xar_case_k {
		case 0:
			return alCat("(adv-err-p (xa-try (lambda () (string-ref \"a\" ", oob, "))))")
		case 1:
			return alCat("(adv-err-p (xa-try (lambda () (char-code-at \"abc\" ", oob, "))))")
		case 2:
			return alCat("(adv-err-p (xa-try (lambda () (vec-ref (vec 1 2) ", oob, "))))")
		case 3:
			return alCat("(adv-err-p (xa-try (lambda () (i64-vec-ref (i64-vec-make 2 7) ", oob, "))))")
		case 4:
			return alCat("(adv-err-p (xa-try (lambda () (f64-vec-ref (f64-vec-from-list (list (f64 1) (f64 1))) ", oob, "))))")
		case 5:
			return alCat("(stringp (substring \"abc\" ", oob, " 2))")
		case 6:
			return alCat("(adv-err-p (xa-try (lambda () (string-ref (adv-dyn ", bad, ") 0))))")
		case 7:
			return alCat("(adv-err-p (xa-try (lambda () (substring (adv-dyn ", bad, ") 0 1))))")
		case 8:
			return alCat("(adv-err-p (xa-try (lambda () (string-length (adv-dyn ", bad, ")))))")
		case 9:
			return alCat("(adv-err-p (xa-try (lambda () (char-code (adv-dyn ", bad, ")))))")
		case 10:
			return alCat("(adv-err-p (xa-try (lambda () (string-downcase (adv-dyn ", bad, ")))))")
		case 11:
			return alCat("(adv-err-p (xa-try (lambda () (string-append (adv-dyn ", bad, ") \"x\"))))")
		case 12:
			return alCat("(adv-err-p (xa-try (lambda () (string-eq-at (adv-dyn ", bad, ") 0 \"a\"))))")
		default:
			return alCat("(adv-err-p (xa-try (lambda () (string-find (adv-dyn ", bad, ") \"a\" 0))))")
		}
	}()
	return s4, expr
}

// Generate a list of k adversarial safety check expressions for a single fuzz program.
func xafAdvGenList(seed int64, k int64, acc XafzStrList) (any, any) {
	if (k <= 0) {
		return seed, reverse(acc)
	} else {
		s2, e := xafAdvPickOne(seed, k)
		return xafAdvGenList(s2, alWrap((k - 1)), alCons(e, acc))
	}
}

// Synthesize a !try adversarial safety program pairing mandatory core probes with randomized OOB/type checks.
func xafGenAdvProg(seed int64) (any, any) {
	s2, checks := xafAdvGenList(seed, 7, nil)
	allChks := alCons("(adv-err-p (xa-try (lambda () (string-length (adv-dyn 0)))))", alCons("(adv-err-p (xa-try (lambda () (char-code (adv-dyn 0)))))", alCons("(adv-err-p (xa-try (lambda () (symbol-to-string (adv-dyn 0)))))", alCons("(adv-err-p (xa-try (lambda () (string-to-number (adv-dyn 0)))))", checks))))
	src := stringJoin(
		[]any{
			"(def adv-dyn (x) x)",
			"(def adv-err-p (r) (and (vecp r) (eq (at r 0) 'err)))",
			"(def fuzz-main () !try",
			alCat("  (list ", stringJoin(allChks, " "), "))"),
		},
		"\n",
	)
	return s2, src
}

// Pool of large f64 factors whose product overflows fixnum into BigInt during f64->int conversion.
func xafBigF64MulPool() XafzStrList {
	return []any{
		"1500000000",
		"2000000000",
		"2500000000",
		"3000000000",
		"4000000000",
		"-2000000000",
		"-3000000000",
	}
}

// Pool of small prime multipliers for closure and multi-value stress expressions.
func xafSmallCoefPool() XafzStrList {
	return []any{"2", "3", "5", "7", "11"}
}

// First disjoint pool of string keys for HAMT map put/get/del stress.
func xafStrKeyPoolA() XafzStrList {
	return []any{"\"ka\"", "\"alpha\"", "\"k0\"", "\"red\""}
}

// Second disjoint pool of string keys for HAMT map put/get/del stress.
func xafStrKeyPoolB() XafzStrList {
	return []any{"\"kb\"", "\"beta\"", "\"k1\"", "\"blue\""}
}

// Third disjoint pool of string keys for HAMT map put/get/del stress.
func xafStrKeyPoolC() XafzStrList {
	return []any{"\"kc\"", "\"gamma\"", "\"k2\"", "\"green\""}
}

// First disjoint pool of integer keys for HAMT map put/get/del stress.
func xafIntKeyPoolA() XafzStrList {
	return []any{"-7", "-3", "101", "505"}
}

// Second disjoint pool of integer keys for HAMT map put/get/del stress.
func xafIntKeyPoolB() XafzStrList {
	return []any{"77", "202", "999", "-42"}
}

// Synthesize a comprehensive stress program targeting builtin shadowing, closures, multi-values, HAMT maps, f64->int BigInt, and GC64K TCO.
func xafGenJitStressProg(seed int64) (any, any) {
	s1, k1 := xafRngPick(seed, xafSmallIntPool())
	s2, k2 := xafRngPick(s1, xafSmallIntPool())
	s3, k3 := xafRngPick(s2, xafSmallIntPool())
	s4, c1 := xafRngPick(s3, xafSmallCoefPool())
	s5, c2 := xafRngPick(s4, xafSmallCoefPool())
	s6, c3 := xafRngPick(s5, xafSmallCoefPool())
	s7, sk1 := xafRngPick(s6, xafStrKeyPoolA())
	s8, sk2 := xafRngPick(s7, xafStrKeyPoolB())
	s9, sk3 := xafRngPick(s8, xafStrKeyPoolC())
	s10, ik1 := xafRngPick(s9, xafIntKeyPoolA())
	s11, ik2 := xafRngPick(s10, xafIntKeyPoolB())
	s12, bigMul := xafRngPick(s11, xafBigF64MulPool())
	s13, mvRaw := xafRngRange(s12, 12)
	s14, itRaw := xafRngRange(s13, 141)
	s15, topShKind := xafRngRange(s14, 2)
	s16, biShKind := xafRngRange(s15, 2)
	mvN := alWrap((4 + mvRaw))
	tcoIters := alWrap((120 + itRaw))
	topShDef := func() any { if (topShKind == 0) { return "(def i64-vec-len (x) (cat \"sh:\" (str x)))" }; return "(def i64-vec-len (x) (list \"sh\" x (+ x 1)))" }()
	biClo := func() any { if (biShKind == 0) { return alCat("(lambda (v) (cat \"v:\" (str (+ (* v ", c1, ") ", c2, "))))") }; return alCat("(lambda (v) (+ (* v ", c1, ") ", c2, "))") }()
	src := stringJoin(
		[]any{
			topShDef,
			alCat("(def error (x) (if (numberp x) (+ x ", k1, ") 0))"),
			"(def- f-id (v) v)",
			"(def f-typed-id ((n int)) -> int n)",
			"(def f-shad-bi (vec-len x) (vec-len x))",
			"(def f-shad-fx (fx+ x y) (fx+ x y))",
			"(def f-shad-fx2 (fx+ x) (progn (fx+ x \"ok\") x))",
			"(def- f-mv2 ((a i64) (b i64))",
			"  (values (+ a b) (- a b)))",
			"(def- f-mv3 ((n i64) (s i64) (p i64))",
			"  (if (fx<= n 0)",
			"    (values s p (+ s p))",
			alCat("    (f-mv3 (fx- n 1) (+ s n) (+ p (fx* n ", c2, ")))))"),
			"(def- f-mk-clo ((base i64) (mult i64))",
			"  (let ((tag (cons base mult)))",
			"    (lambda (u v) (+ (* (+ u (car tag)) (cdr tag)) v))))",
			"(def- f-gc-tco ((i i64) (n i64) (lacc list) (vacc vec) (macc map) (sacc i64))",
			"  (if (fx>= i n)",
			"    (list sacc (len lacc) (vec-ref vacc 0) (vec-ref vacc 3) (len macc))",
			"    (let* ((nv (vec i (fx+ i 1) (fx+ i 2) (fx+ i 3) (fx+ i 4) (fx+ i 5)))",
			"           (nl (cons (fx+ i (vec-ref nv 2)) lacc))",
			"           (nm (put macc (fxmod i 16) (vec-ref nv 1))))",
			"      (f-gc-tco (fx+ i 1) n nl nv nm (fx+ sacc (vec-ref nv 4))))))",
			"(def fuzz-main ()",
			alCat("  (bind (mv-a mv-b) (f-mv2 ", k1, " ", k2, ")"),
			alCat("    (bind (mv-s mv-p mv-t) (f-mv3 ", alStr(mvN), " mv-a mv-b)"),
			alCat("      (let* ((sh-top (f-id (i64-vec-len ", k2, ")))"),
			alCat("             (sh-err (if nil \"dead\" (error ", k3, ")))"),
			alCat("             (sh-bi (f-shad-bi ", biClo, " ", k1, "))"),
			alCat("             (sh-fx (f-shad-fx (lambda (u v) (+ u (* v ", c3, "))) ", k2, " ", k3, "))"),
			alCat("             (sh-fx2 (f-shad-fx2 (lambda (u s) s) (f-typed-id ", k2, ")))"),
			alCat("             (clo (f-mk-clo ", k1, " ", c2, "))"),
			alCat("             (fc1 (funcall clo ", k2, " ", k3, "))"),
			alCat("             (fc2 (apply clo (list ", k3, " ", k1, ")))"),
			alCat("             (m0 (map ", sk1, " ", k1, " ", ik1, " ", k2, "))"),
			alCat("             (m1 (put (put m0 ", sk2, " ", k3, ") ", ik2, " (+ ", k1, " ", k2, ")))"),
			alCat("             (m2 (del m1 ", sk1, "))"),
			alCat("             (m3 (put (del m2 ", ik1, ") ", sk3, " (+ ", k2, " ", k3, ")))"),
			alCat("             (m-res (list (get m0 ", sk1, ") (has m2 ", sk1, ") (has m1 ", sk1, ")"),
			alCat("                          (get m3 ", sk2, ") (get m3 ", sk3, ") (has m3 ", ik1, ")"),
			alCat("                          (get m3 ", ik2, ") (len m3)))"),
			alCat("             (fi-sm (f64->int (f64+ (f64 ", k1, ") (f64* (f64 ", k2, ") (f64 ", c3, ")))))"),
			alCat("             (ii-sm (int (f64- (f64 ", k3, ") (f64 ", k1, "))))"),
			alCat("             (fb-big (f64* (f64 1000000000) (f64 ", bigMul, ")))"),
			"             (bi1 (f64->int fb-big))",
			"             (bi2 (int fb-big))",
			alCat("             (bi-res (list bi1 (+ bi1 ", k1, ") bi2 (- bi2 ", k2, ") (+ bi1 bi2)))"),
			alCat("             (tco-res (f-gc-tco 0 ", alStr(tcoIters), " nil (vec 0 0 0 0) (map) 0)))"),
			"        (list sh-top sh-err sh-bi sh-fx sh-fx2",
			"              (list mv-a mv-b mv-s mv-p mv-t)",
			"              (list fc1 fc2) m-res",
			"              (list fi-sm ii-sm) bi-res tco-res)))))",
		},
		"\n",
	)
	return s16, src
}

// Return the 5 deterministic curated regression programs run under --self-test across all generator families.
func xafCuratedCases() XafzJobList {
	return []any{
		[]any{
			0,
			"curated-int-boundary",
			stringJoin(
				[]any{
					"(def f-help ((a i64) (b i64)) -> i64",
					"  (if (fx< a b) (fx+ a 1) (fx- b 1)))",
					"(def fuzz-main ()",
					"  (let* ((x 1152921504606846975)",
					"         (y (- 0 1152921504606846976))",
					"         (z (fx+ x 1)))",
					"    (+ (+ x y) (+ z (f-help x 0)))))",
				},
				"\n",
			),
		},
		[]any{
			1,
			"curated-adt-struct",
			stringJoin(
				[]any{
					"(data FTree (FZero) (FLeaf (v i64)) (FNode (l FTree) (r FTree)))",
					"(struct FPair (a i64) (b i64))",
					"(def eval-ft ((tr FTree)) -> i64",
					"  (match tr",
					"    ((FZero) 0)",
					"    ((FLeaf v) v)",
					"    ((FNode (FLeaf x) (FLeaf y)) (+ x y))",
					"    ((FNode l r) (+ (eval-ft l) (eval-ft r)))))",
					"(def fuzz-main () -> i64",
					"  (let ((p (fpair-with-a (make-fpair 10 20) 30))",
					"        (tr (FNode (FLeaf 7) (FNode (FLeaf 8) (FZero)))))",
					"    (match tr",
					"      ((FNode (FLeaf a) (FNode (FLeaf b) _)) (+ (+ a b) (+ (fpair-a p) (fpair-b p))))",
					"      (t (eval-ft tr)))))",
				},
				"\n",
			),
		},
		[]any{
			2,
			"curated-o2-stress",
			stringJoin(
				[]any{
					"(def- o2-shad ((x i64) (y i64) (z i64) g)",
					"  (let ((a (cons x y)) (fx+ g))",
					"    (fx+ (fx+ x y) (fx+ (car a) z))))",
					"(def- o2-iv ((i i64) (n i64) (v i64-vec)) -> i64-vec",
					"  (if (fx>= i n) v (o2-iv (fx+ i 1) n (i64-vec-set v i (fx* i 2)))))",
					"(def- o2-licm ((a f64) (b f64) (n i64)) -> f64",
					"  (if (fx<= n 0) a (let ((__xa_licm_0 (f64 777))) (o2-licm (f64+ a (f64+ b b)) b (fx- n 1)))))",
					"(def fuzz-main ()",
					"  (let ((v (o2-iv 0 10 (i64-vec-make 10 0))))",
					"    (list (o2-shad 3 4 5 (lambda (u v) (+ u (* v 2)))) (i64-vec-sum v) (f64->int (o2-licm (f64 0) (f64 3) 4)))))",
				},
				"\n",
			),
		},
		[]any{
			3,
			"curated-adv-safety",
			stringJoin(
				[]any{
					"(def adv-dyn (x) x)",
					"(def adv-err-p (r) (and (vecp r) (eq (at r 0) 'err)))",
					"(def fuzz-main () !try",
					"  (list",
					"    (adv-err-p (xa-try (lambda () (string-ref \"a\" 1000))))",
					"    (adv-err-p (xa-try (lambda () (string-ref \"a\" -1000))))",
					"    (adv-err-p (xa-try (lambda () (string-ref (adv-dyn 0) 0))))",
					"    (adv-err-p (xa-try (lambda () (string-length (adv-dyn 0)))))",
					"    (adv-err-p (xa-try (lambda () (char-code (adv-dyn 0)))))",
					"    (adv-err-p (xa-try (lambda () (substring (adv-dyn 0) 0 1))))",
					"    (adv-err-p (xa-try (lambda () (char-code-at \"abc\" 99))))",
					"    (adv-err-p (xa-try (lambda () (vec-ref (vec 1 2) 9))))))",
				},
				"\n",
			),
		},
		[]any{
			4,
			"curated-jit-shadow-hamt-mv",
			stringJoin(
				[]any{
					"(def i64-vec-len (x) (cat \"sh:\" (str x)))",
					"(def error (x) (if (numberp x) (+ x 11) 0))",
					"(def- f-id (v) v)",
					"(def f-typed-id ((n int)) -> int n)",
					"(def f-shad-bi (vec-len x) (vec-len x))",
					"(def f-shad-fx (fx+ x y) (fx+ x y))",
					"(def f-shad-fx2 (fx+ x) (progn (fx+ x \"ok\") x))",
					"(def- f-mv2 ((a i64) (b i64)) (values (+ a b) (- a b)))",
					"(def- f-mv3 ((n i64) (s i64) (p i64))",
					"  (if (fx<= n 0) (values s p (+ s p))",
					"    (f-mv3 (fx- n 1) (+ s n) (+ p (fx* n 3)))))",
					"(def- f-mk-clo ((base i64) (mult i64))",
					"  (let ((tag (cons base mult)))",
					"    (lambda (u v) (+ (* (+ u (car tag)) (cdr tag)) v))))",
					"(def- f-gc-tco ((i i64) (n i64) (lacc list) (vacc vec) (macc map) (sacc i64))",
					"  (if (fx>= i n)",
					"    (list sacc (len lacc) (vec-ref vacc 0) (vec-ref vacc 3) (len macc))",
					"    (let* ((nv (vec i (fx+ i 1) (fx+ i 2) (fx+ i 3) (fx+ i 4) (fx+ i 5)))",
					"           (nl (cons (fx+ i (vec-ref nv 2)) lacc))",
					"           (nm (put macc (fxmod i 16) (vec-ref nv 1))))",
					"      (f-gc-tco (fx+ i 1) n nl nv nm (fx+ sacc (vec-ref nv 4))))))",
					"(def fuzz-main ()",
					"  (bind (mv-a mv-b) (f-mv2 17 5)",
					"    (bind (mv-s mv-p mv-t) (f-mv3 10 mv-a mv-b)",
					"      (let* ((sh-top (f-id (i64-vec-len 42)))",
					"             (sh-err (if nil \"dead\" (error 9)))",
					"             (sh-bi (f-shad-bi (lambda (v) (cat \"v:\" (str (+ v 5)))) 7))",
					"             (sh-fx (f-shad-fx (lambda (u v) (+ u (* v 3))) 4 6))",
					"             (sh-fx2 (f-shad-fx2 (lambda (u s) s) (f-typed-id 7)))",
					"             (clo (f-mk-clo 10 3))",
					"             (fc1 (funcall clo 4 5))",
					"             (fc2 (apply clo (list 6 7)))",
					"             (m0 (map \"alpha\" 10 -7 20))",
					"             (m1 (put (put m0 \"beta\" 30) 202 40))",
					"             (m2 (del m1 \"alpha\"))",
					"             (m3 (put (del m2 -7) \"gamma\" 50))",
					"             (m-res (list (get m0 \"alpha\") (has m2 \"alpha\") (has m1 \"alpha\")",
					"                          (get m3 \"beta\") (get m3 \"gamma\") (has m3 -7)",
					"                          (get m3 202) (len m3)))",
					"             (fi-sm (f64->int (f64+ (f64 7) (f64* (f64 11) (f64 3)))))",
					"             (ii-sm (int (f64- (f64 42) (f64 17))))",
					"             (fb-big (f64* (f64 1000000000) (f64 2000000000)))",
					"             (bi1 (f64->int fb-big))",
					"             (bi2 (int fb-big))",
					"             (bi-res (list bi1 (+ bi1 1) bi2 (+ bi2 2) (+ bi1 bi2)))",
					"             (tco-res (f-gc-tco 0 180 nil (vec 0 0 0 0) (map) 0)))",
					"        (list sh-top sh-err sh-bi sh-fx sh-fx2",
					"              (list mv-a mv-b mv-s mv-p mv-t)",
					"              (list fc1 fc2) m-res",
					"              (list fi-sm ii-sm) bi-res tco-res)))))",
				},
				"\n",
			),
		},
	}
}

// Locate an executable Lean 4 binary from an explicit path, owner-verified ~/.local/~/.elan installs, or PATH.
// !caps: (!fs-ro !exec)
func xafResolveLean(explicit any) any {
	if ((!(explicit == nil)) && alTruthy(xafExecutableP(explicit))) {
		return explicit
	} else {
		shCmd := "chk() { [ -O \"$1\" ] || return 1; m=$(ls -ldL -- \"$1\" 2>/dev/null) || return 1; case \"$m\" in ????????w*) return 1;; ?????w*) set -- \"$1\" $m; g=$(id -gn 2>/dev/null) || return 1; [ \"$5\" = \"$g\" ] || return 1;; esac; return 0; }; nl='\n'; case \"$HOME\" in /*) case \"$HOME\" in */..|*/../*|*\"$nl\"*) ;; *) for c in \"$HOME/.local/lean4/bin/lean\" \"$HOME/.local/bin/lean\" \"$HOME/.elan/bin/lean\"; do if [ -f \"$c\" ] && [ -x \"$c\" ] && chk \"${c%/*}\" && chk \"$c\"; then printf '%s' \"$c\"; exit 0; fi; done ;; esac ;; esac; p=$(command -v lean 2>/dev/null || true); case \"$p\" in /*) if [ -f \"$p\" ] && [ -x \"$p\" ]; then printf '%s' \"$p\"; fi ;; esac"
		ex := sysExec([]any{"/bin/sh", "-c", shCmd}, "")
		found := func() any { if (nth(0, ex) == 0) { return xafTrim(nth(1, ex)) }; return "" }()
		if ((alLen(found) > 0) && alTruthy(xafExecutableP(found))) {
			return found
		} else if alTruthy(xafExecutableP("/usr/local/bin/lean")) {
			return "/usr/local/bin/lean"
		} else if alTruthy(xafExecutableP("/usr/bin/lean")) {
			return "/usr/bin/lean"
		} else {
			return nil
		}
	}
}

// Execute a subprocess and classify exit codes into ok output, normal failure, or signal crash diagnostics.
// !caps: !exec
func xafRunCmd(argv XafzStrList, label string) any {
	res := sysExec(argv, "")
	rc := nth(0, res)
	out := nth(1, res)
	err := nth(2, res)
	if ((rc < 0) || (rc >= 128)) {
		return alValues(nil, alCat(label, " SIGNAL CRASH rc=", alStr(rc), " out=", xafTrunc(out, 160), " err=", xafTrunc(err, 160)))
	} else if (!(rc == 0)) {
		return alValues(nil, alCat(label, " failed rc=", alStr(rc), " out=", xafTrunc(out, 160), " err=", xafTrunc(err, 160)))
	} else {
		return alValues(true, out)
	}
}

// Parenthesize negative integer literals so they parse unambiguously in Lean 4 theorem statements.
func xafFormatLeanInt(s string) string {
	if ((alLen(s) > 0) && (alAt(s, 0) == 45)) {
		return alCat("(", s, ")")
	} else {
		return s
	}
}

// Scan forward from an offset to the next LF byte or end of string.
func xafFindNl(s string, i int64, n int64) int64 {
	return xafScanLeftWhile(s, i, n, func(c any) any {
		return (!(c == 10))
	})
}

// Whitelist standard Lean 4 kernel axioms (propext, Classical.choice, Quot.sound) for oracle proofs.
func xafAllowedAxiomP(ax string) bool {
	return (alEqual(ax, "propext") || alEqual(ax, "Classical.choice") || alEqual(ax, "Quot.sound"))
}

// Validate every comma-separated axiom name reported by Lean's #print axioms against the whitelist.
func xafCheckAxiomsCsv(s string, i int64, n int64) XafzOkAny {
	if (i > n) {
		return alCons(true, nil)
	} else {
		comma := stringFind(s, ",", i)
		end := func() any { if (comma < 0) { return n }; return comma }()
		item := xafTrim(alSub(s, i, end))
		nxt := func() any { if (comma < 0) { return alWrap((n + 1)) }; return alWrap((comma + 1)) }()
		if (alLen(item) == 0) {
			return xafCheckAxiomsCsv(s, nxt, n)
		} else if alTruthy(xafAllowedAxiomP(item)) {
			return xafCheckAxiomsCsv(s, nxt, n)
		} else {
			return alCons(nil, item)
		}
	}
}

// Scan Lean 4 output line by line to reject warnings/forbidden axioms and require an oracle_match axiom report.
func xafVerifyOracleAxiomsLoop(text string, i int64, n int64, foundOk bool) XafzOkAny {
	if (i >= n) {
		if alTruthy(foundOk) {
			return alCons(true, nil)
		} else {
			return alCons(nil, "missing #print axioms oracle_match report")
		}
	} else {
		nl := xafFindNl(text, i, n)
		line := alSub(text, i, nl)
		nxt := func() any { if (nl < n) { return alWrap((nl + 1)) }; return n }()
		low := stringDowncase(line)
		if alTruthy(xafContains(low, "warning:")) {
			return alCons(nil, alCat("lean emitted warning: ", xafTrunc(line, 160)))
		} else {
			noaxP := xafContains(line, "'oracle_match' does not depend on any axioms")
			depPos := stringFind(line, "' depends on axioms: [", 0)
			if alTruthy(noaxP) {
				return xafVerifyOracleAxiomsLoop(text, nxt, n, true)
			} else if (depPos >= 0) {
				lb := alWrap((depPos + 22))
				rb := stringFind(line, "]", lb)
				if (rb < 0) {
					return alCons(nil, alCat("malformed axiom line: ", xafTrunc(line, 160)))
				} else {
					chk := xafCheckAxiomsCsv(alSub(line, lb, rb), 0, alWrap((rb - lb)))
					if (alHead(chk) == nil) {
						return alCons(nil, alCat("forbidden axiom in Lean oracle: ", alTail(chk)))
					} else {
						return xafVerifyOracleAxiomsLoop(text, nxt, n, alOr(foundOk, func() any { return xafContains(line, "'oracle_match' depends on axioms:") }))
					}
				}
			} else {
				return xafVerifyOracleAxiomsLoop(text, nxt, n, foundOk)
			}
		}
	}
}

// Extract a fuzz case to Lean 4 via alien-lean, append an oracle_match decide theorem, and kernel-check it with zero sorry/warnings.
// !caps: (!fs !exec)
func xafVerifyLeanOracle(cfg XafzCfg, td string, caseId string, lp string, nativeOut string) any {
	leanTool := alGet(cfg, "lean")
	leanBin := alGet(cfg, "lean-bin")
	if ((leanBin == nil) || (!alTruthy(xafFileExistsP(leanTool)))) {
		return alCat(caseId, " Lean oracle requested but lean tool/binary unavailable")
	} else {
		leanFile := xafPathJoin(td, alCat(caseId, ".lean"))
		okEx, msgEx := xafRunCmd([]any{leanTool, "--file", lp, "--module", "FuzzCheck", "--out", leanFile}, alCat(caseId, " alien-lean"))
		if (okEx == nil) {
			return msgEx
		} else {
			lsrc := readFile(leanFile)
			lint := xafFormatLeanInt(nativeOut)
			hasTyped := xafContains(lsrc, "def fuzz_main_typed")
			thm := func() any { if alTruthy(hasTyped) { return alCat("\n-- Differential fuzz oracle\n", "theorem oracle_match : FuzzCheck.fuzz_main_typed = ", lint, " := by decide\n", "#print axioms oracle_match\n") }; return alCat("\n-- Differential fuzz oracle (BigInt/AVal)\n", "theorem oracle_match : FuzzCheck.fuzz_main = .int ", lint, " := by decide\n", "#print axioms oracle_match\n") }()
			fullLean := alCat(lsrc, thm)
			if alTruthy(xafContains(fullLean, "sorry")) {
				return alCat(caseId, " generated Lean file contains sorry")
			} else {
				writeFile(leanFile, fullLean)
				res := sysExec([]any{leanBin, leanFile}, "")
				rc := nth(0, res)
				out := nth(1, res)
				err := nth(2, res)
				fullOut := alCat(out, "\n", err)
				btSorry := alCat("uses ", bytesByte(96), "sorry", bytesByte(96))
				if ((rc < 0) || (rc >= 128)) {
					return alCat(caseId, " lean SIGNAL CRASH rc=", alStr(rc))
				} else if (!(rc == 0)) {
					return alCat(caseId, " lean oracle mismatch rc=", alStr(rc), " expected=", nativeOut, " err=", xafTrunc(err, 240), " out=", xafTrunc(out, 240))
				} else if (alTruthy(xafContains(fullOut, "sorryAx")) ||
					alTruthy(xafContains(fullOut, "uses 'sorry'")) ||
					alTruthy(xafContains(fullOut, btSorry))) {
					return alCat(caseId, " lean oracle used sorryAx/sorry")
				} else {
					axChk := xafVerifyOracleAxiomsLoop(fullOut, 0, alLen(fullOut), nil)
					if (alHead(axChk) == nil) {
						return alCat(caseId, " lean oracle axiom/warning check failed: ", alTail(axChk))
					} else {
						return nil
					}
				}
			}
		}
	}
}

// Run the live alien-ir-verify CFG verifier on a fuzz program and require an explicit IR-VERIFY PASS marker.
// !caps: !exec
func xafVerifyIrCase(cfg XafzCfg, caseId string, lp string) any {
	if (!(alTruthy(alGet(cfg, "ir-verify")))) {
		return nil
	} else {
		irVer := alGet(cfg, "ir-verifier")
		comp := alGet(cfg, "compiler")
		res := sysExec([]any{irVer, "--compiler", comp, "--file", lp}, "")
		rc := nth(0, res)
		out := nth(1, res)
		err := nth(2, res)
		if ((rc < 0) || (rc >= 128)) {
			return alCat(caseId, " alien-ir-verify SIGNAL CRASH rc=", alStr(rc), " out=", xafTrunc(out, 320), " err=", xafTrunc(err, 320))
		} else if (!(rc == 0)) {
			return alCat(caseId, " alien-ir-verify FAILED rc=", alStr(rc), " out=", xafTrunc(out, 320), " err=", xafTrunc(err, 320))
		} else if (!(alTruthy(xafContains(out, "IR-VERIFY PASS")))) {
			return alCat(caseId, " alien-ir-verify missing IR-VERIFY PASS marker", " out=", xafTrunc(out, 320), " err=", xafTrunc(err, 320))
		} else {
			return nil
		}
	}
}

// Compile and execute an adversarial !try case across -O1, -O2, and GC64K, ensuring all guards fire with parity and pass IR verification.
// !caps: !exec
func xafVerifyAdvCase(cfg XafzCfg, td string, caseId string, lp string) any {
	comp := alGet(cfg, "compiler")
	bp1 := xafPathJoin(td, alCat(caseId, "_o1"))
	bp2 := xafPathJoin(td, alCat(caseId, "_o2"))
	okC1, mC1 := xafRunCmd([]any{comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", lp, "--out-elf", bp1}, alCat(caseId, " compile -O1"))
	if (okC1 == nil) {
		return mC1
	} else {
		okC2, mC2 := xafRunCmd([]any{comp, "--call", "xa-compile-to-elf-o2", "--aln-file-arg", lp, "--out-elf", bp2}, alCat(caseId, " compile -O2"))
		if (okC2 == nil) {
			return mC2
		} else {
			ok1, out1 := xafRunCmd([]any{bp1, "--call", "fuzz-main"}, alCat(caseId, " run -O1"))
			if (ok1 == nil) {
				return out1
			} else {
				ok2, out2 := xafRunCmd([]any{bp2, "--call", "fuzz-main"}, alCat(caseId, " run -O2"))
				if (ok2 == nil) {
					return out2
				} else {
					okg, outg := xafRunCmd([]any{bp2, "--gc-size", "65536", "--call", "fuzz-main"}, alCat(caseId, " run GC64K"))
					if (okg == nil) {
						return outg
					} else {
						s1 := xafTrim(out1)
						s2 := xafTrim(out2)
						sg := xafTrim(outg)
						if alTruthy(xafContains(s1, "nil")) {
							return alCat(caseId, " adv check returned nil in -O1: ", s1)
						} else if (!(alEqual(s1, s2))) {
							return alCat(caseId, " adv -O1 vs -O2 mismatch: O1=", s1, " O2=", s2)
						} else if (!(alEqual(s1, sg))) {
							return alCat(caseId, " adv -O2 vs GC64K mismatch: O2=", s2, " GC=", sg)
						} else {
							return xafVerifyIrCase(cfg, caseId, lp)
						}
					}
				}
			}
		}
	}
}

// Run the full differential pipeline on a pure case: -O1, -O2, GC64K, alien-opt + -O2, alien-eval, optional IR verify, and Lean 4 oracle.
// !caps: (!fs !exec)
func xafVerifyPureCase(cfg XafzCfg, td string, caseId string, mode int64, lp string) any {
	comp := alGet(cfg, "compiler")
	evalBin := alGet(cfg, "eval")
	optBin := alGet(cfg, "opt")
	bp1 := xafPathJoin(td, alCat(caseId, "_o1"))
	bp2 := xafPathJoin(td, alCat(caseId, "_o2"))
	lpOpt := xafPathJoin(td, alCat(caseId, "_opt.aln"))
	bpOpt := xafPathJoin(td, alCat(caseId, "_opt_o2"))
	okC1, mC1 := xafRunCmd([]any{comp, "--call", "xa-compile-to-elf-packed", "--aln-file-arg", lp, "--out-elf", bp1}, alCat(caseId, " compile -O1"))
	if (okC1 == nil) {
		return mC1
	} else {
		okC2, mC2 := xafRunCmd([]any{comp, "--call", "xa-compile-to-elf-o2", "--aln-file-arg", lp, "--out-elf", bp2}, alCat(caseId, " compile -O2"))
		if (okC2 == nil) {
			return mC2
		} else {
			ok1, out1 := xafRunCmd([]any{bp1, "--call", "fuzz-main"}, alCat(caseId, " run -O1"))
			if (ok1 == nil) {
				return out1
			} else {
				ok2, out2 := xafRunCmd([]any{bp2, "--call", "fuzz-main"}, alCat(caseId, " run -O2"))
				if (ok2 == nil) {
					return out2
				} else {
					okg, outg := xafRunCmd([]any{bp2, "--gc-size", "65536", "--call", "fuzz-main"}, alCat(caseId, " run GC64K"))
					if (okg == nil) {
						return outg
					} else {
						s1 := xafTrim(out1)
						s2 := xafTrim(out2)
						sg := xafTrim(outg)
						if (!(alEqual(s1, s2))) {
							return alCat(caseId, " -O1 vs -O2 mismatch: O1=", s1, " O2=", s2)
						} else if (!(alEqual(s1, sg))) {
							return alCat(caseId, " -O2 vs GC64K mismatch: O2=", s2, " GC=", sg)
						} else {
							eOpt := func() any {
								if (!alTruthy(xafFileExistsP(optBin))) {
									return alCat(caseId, " alien-opt binary not found: ", optBin)
								} else {
									oko, mo := xafRunCmd([]any{optBin, "--file", lp, "--out", lpOpt}, alCat(caseId, " alien-opt"))
									if (oko == nil) {
										return mo
									} else {
										okco, mco := xafRunCmd([]any{comp, "--call", "xa-compile-to-elf-o2", "--aln-file-arg", lpOpt, "--out-elf", bpOpt}, alCat(caseId, " compile opt-O2"))
										if (okco == nil) {
											return mco
										} else {
											okro, outo := xafRunCmd([]any{bpOpt, "--call", "fuzz-main"}, alCat(caseId, " run opt-O2"))
											if (okro == nil) {
												return outo
											} else if alEqual(xafTrim(outo), s1) {
												return nil
											} else {
												return alCat(caseId, " OPT-O2 mismatch: O1=", s1, " OPT=", xafTrim(outo))
											}
										}
									}
								}
							}()
							if (!(eOpt == nil)) {
								return eOpt
							} else {
								eEv := func() any {
									if (!alTruthy(xafFileExistsP(evalBin))) {
										return alCat(caseId, " alien-eval binary not found: ", evalBin)
									} else {
										okev, outev := xafRunCmd([]any{evalBin, "--eval-file", lp, "--call", "fuzz-main"}, alCat(caseId, " alien-eval"))
										if (okev == nil) {
											return outev
										} else if alEqual(xafTrim(outev), s1) {
											return nil
										} else {
											return alCat(caseId, " eval mismatch: O1=", s1, " EVAL=", xafTrim(outev))
										}
									}
								}()
								if (!(eEv == nil)) {
									return eEv
								} else {
									eIr := xafVerifyIrCase(cfg, caseId, lp)
									if (!(eIr == nil)) {
										return eIr
									} else if (alTruthy(alGet(cfg, "lean-oracle")) && ((mode == 0) || (mode == 1))) {
										return xafVerifyLeanOracle(cfg, td, caseId, lp, s1)
									} else {
										return nil
									}
								}
							}
						}
					}
				}
			}
		}
	}
}

// Materialize a fuzz case source file in the temp workspace and dispatch to either adversarial or pure verification.
// !caps: (!fs !exec)
func xafRunCase(cfg XafzCfg, td string, caseId string, mode int64, src string) any {
	lp := xafPathJoin(td, alCat(caseId, ".aln"))
	writeFile(lp, src)
	if (mode == 3) {
		return xafVerifyAdvCase(cfg, td, caseId, lp)
	} else {
		return xafVerifyPureCase(cfg, td, caseId, mode, lp)
	}
}

// Sequentially execute curated --self-test cases, stopping on the first mismatch while tallying Lean and IR checks.
// !caps: (!fs !exec)
func xafRunCuratedLoop(cfg XafzCfg, td string, cases XafzJobList, leanCnt int64, irCnt int64) (any, any, any) {
	if (cases == nil) {
		return nil, leanCnt, irCnt
	} else {
		c := alHead(cases)
		mode := nth(0, c)
		cname := nth(1, c)
		src := nth(2, c)
		err := xafRunCase(cfg, td, cname, mode, src)
		if (!(err == nil)) {
			return err, leanCnt, irCnt
		} else {
			nlean := func() any { if (alTruthy(alMapGetOr(cfg, "lean-oracle", nil)) && ((mode == 0) || (mode == 1))) { return alWrap((leanCnt + 1)) }; return leanCnt }()
			nir := func() any { if alTruthy(alMapGetOr(cfg, "ir-verify", nil)) { return alWrap((irCnt + 1)) }; return irCnt }()
			return xafRunCuratedLoop(cfg, td, alTail(cases), nlean, nir)
		}
	}
}

// Dispatch a PRNG seed and generator mode (0..4) to the corresponding fuzz program synthesizer.
func xafGenByMode(seed int64, mode int64) any {
	__xar_case_k := mode
	switch __xar_case_k {
	case 0:
		return xafGenIntProg(seed)
	case 1:
		return xafGenAdtProg(seed)
	case 2:
		return xafGenO2StressProg(seed)
	case 3:
		return xafGenAdvProg(seed)
	default:
		return xafGenJitStressProg(seed)
	}
}

// Sequentially synthesize and differentially verify random fuzz cases cycling across all 5 generator modes.
// !caps: (!fs !exec)
func xafRunFuzzLoop(cfg XafzCfg, td string, i int64, total int64, seed int64, leanCnt int64, irCnt int64) (any, any, any, any) {
	if (i >= total) {
		return nil, leanCnt, irCnt, seed
	} else {
		mode := alMod(i, 5)
		cid := alCat("fuzz_", alStr(i))
		s2, src := xafGenByMode(seed, mode)
		err := xafRunCase(cfg, td, cid, mode, src)
		if (!(err == nil)) {
			return err, leanCnt, irCnt, s2
		} else {
			nlean := func() any { if (alTruthy(alMapGetOr(cfg, "lean-oracle", nil)) && ((mode == 0) || (mode == 1))) { return alWrap((leanCnt + 1)) }; return leanCnt }()
			nir := func() any { if alTruthy(alMapGetOr(cfg, "ir-verify", nil)) { return alWrap((irCnt + 1)) }; return irCnt }()
			return xafRunFuzzLoop(cfg, td, alWrap((i + 1)), total, s2, nlean, nir)
		}
	}
}

// Dispatch a JIT-batch generator mode (0,1,2,4) to a pure synthesizer safe for in-process JIT sandboxing.
func xafGenJitBatchByMode(seed int64, mode int64) any {
	__xar_case_k := mode
	switch __xar_case_k {
	case 0:
		return xafGenIntProg(seed)
	case 1:
		return xafGenAdtProg(seed)
	case 2:
		return xafGenO2StressProgEx(seed, true)
	default:
		return xafGenJitStressProg(seed)
	}
}

// Synthesize a batch of JIT fuzz cases into one S-expression table while sampling up to 16 cases for alien-eval cross-checking.
func xafGenJitBatchLoop(i int64, n int64, seed int64, accLines XafzStrList, evalCases XafzEvalCaseList, evalCnt int64) (any, any, any) {
	if (i >= n) {
		return seed, stringJoin(reverse(accLines), "\n"), reverse(evalCases)
	} else {
		mode := xafNthListOr([]any{0, 1, 2, 4}, alMod(i, 4), 0)
		s2, src := xafGenJitBatchByMode(seed, mode)
		datum := alCat("(", alStr(i), " ", formatSexp(src), " (", src, "))")
		takeEv := ((alMod(i, 5) == 0) && (evalCnt < 16))
		nevs := func() any { if alTruthy(takeEv) { return alCons(alCons(i, src), evalCases) }; return evalCases }()
		nevc := func() any { if alTruthy(takeEv) { return alWrap((evalCnt + 1)) }; return evalCnt }()
		return xafGenJitBatchLoop(alWrap((i + 1)), n, s2, alCons(datum, accLines), nevs, nevc)
	}
}

// Return the Alien driver source executed inside --jit-aln to run Tier-1 JIT and sampled Tier-2 seccomp-bpf parity checks.
func xafJitBatchDriverSrc() string {
	return stringJoin(
		[]any{
			"(def xaf-jb-ok-p (r)",
			"  (and (vecp r) (and (fx>= (len r) 2) (eq (at r 0) 'ok))))",
			"(def xaf-jb-loop (cases idx total t2-cnt) (!io !jit)",
			"  (if (null cases)",
			"    (progn",
			"      (print (cat \"BATCH_OK \" (str total) \" \" (str t2-cnt)))",
			"      0)",
			"    (let* ((ent (car cases))",
			"           (cid (nth 0 ent))",
			"           (src-str (nth 1 ent))",
			"           (forms (nth 2 ent))",
			"           (r1 (xa-jit-sandbox forms \"fuzz-main\" nil \"none\" 16777216 500000)))",
			"      (if (not (xaf-jb-ok-p r1))",
			"        (progn",
			"          (print (cat \"BATCH_ERR jit_batch_\" (str cid) \" Tier1 JIT failed: \" (format-sexp r1)))",
			"          1)",
			"        (let ((s1 (format-sexp (at r1 1)))",
			"              (do-t2 (fx= (fxmod idx 4) (fxmod (fxshr idx 2) 4))))",
			"          (if (not do-t2)",
			"            (progn",
			"              (print (cat \"CASE \" (str cid) \" \" s1))",
			"              (xaf-jb-loop (cdr cases) (fx+ idx 1) (fx+ total 1) t2-cnt))",
			"            (let ((r2 (xa-jit-sandbox-isolated src-str \"fuzz-main\" nil \"none\" 16777216 500000 5000)))",
			"              (if (not (xaf-jb-ok-p r2))",
			"                (progn",
			"                  (print (cat \"BATCH_ERR jit_batch_\" (str cid) \" Tier2 seccomp JIT failed: \" (format-sexp r2)))",
			"                  1)",
			"                (let ((s2 (format-sexp (at r2 1))))",
			"                  (if (not (equal s1 s2))",
			"                    (progn",
			"                      (print (cat \"BATCH_ERR jit_batch_\" (str cid) \" Tier1 vs Tier2 seccomp mismatch: T1=\" s1 \" T2=\" s2))",
			"                      1)",
			"                    (progn",
			"                      (print (cat \"CASE \" (str cid) \" \" s1))",
			"                      (xaf-jb-loop (cdr cases) (fx+ idx 1) (fx+ total 1) (fx+ t2-cnt 1)))))))))))))",
			"(def xaf-jit-batch-run (cases) (!io !jit)",
			"  (xaf-jb-loop cases 0 0 0))",
		},
		"\n",
	)
}

// Parse CASE, BATCH_OK, and BATCH_ERR lines from the JIT batch driver and verify exact case and Tier-2 counts.
func xafParseBatchOutLoop(text string, i int64, n int64, expN int64, resMap XafzStrMap, okP bool, t2Cnt int64) (any, any, any, any) {
	if (i >= n) {
		if (alTruthy(okP) && (alLen(resMap) == expN)) {
			return true, resMap, t2Cnt, nil
		} else {
			return nil, resMap, t2Cnt, alCat("jit-batch incomplete output: parsed=", alStr(alLen(resMap)), " expected=", alStr(expN))
		}
	} else {
		nl := xafFindNl(text, i, n)
		line := xafTrim(alSub(text, i, nl))
		ln := alLen(line)
		nxt := func() any { if (nl < n) { return alWrap((nl + 1)) }; return n }()
		if ((ln >= 10) && alEqual(alSub(line, 0, 10), "BATCH_ERR ")) {
			return nil, resMap, t2Cnt, alSub(line, 10, ln)
		} else if ((ln >= 5) && alEqual(alSub(line, 0, 5), "CASE ")) {
			sp := stringFind(line, " ", 5)
			if (sp <= 5) {
				return nil, resMap, t2Cnt, alCat("malformed CASE line: ", xafTrunc(line, 160))
			} else {
				cidS := alSub(line, 5, sp)
				valS := xafTrim(alSub(line, alWrap((sp + 1)), ln))
				return xafParseBatchOutLoop(text, nxt, n, expN, alPut(resMap, cidS, valS), okP, t2Cnt)
			}
		} else if ((ln >= 9) && alEqual(alSub(line, 0, 9), "BATCH_OK ")) {
			sp := stringFind(line, " ", 9)
			if (sp <= 9) {
				return nil, resMap, t2Cnt, alCat("malformed BATCH_OK line: ", xafTrunc(line, 160))
			} else {
				cntN := xafParseUint(alSub(line, 9, sp))
				t2N := xafParseUint(xafTrim(alSub(line, alWrap((sp + 1)), ln)))
				if ((cntN == nil) || (t2N == nil) || (!((cntN == expN) && ((expN <= 0) || (t2N > 0))))) {
					return nil, resMap, t2Cnt, alCat("unexpected BATCH_OK counts: ", xafTrunc(line, 160))
				} else {
					return xafParseBatchOutLoop(text, nxt, n, expN, resMap, true, t2N)
				}
			}
		} else {
			return xafParseBatchOutLoop(text, nxt, n, expN, resMap, okP, t2Cnt)
		}
	}
}

// Locate the first differing line between normal and GC64K JIT batch transcripts for failure diagnostics.
func xafFirstLineDiff(s1 string, s2 string, i1 int64, i2 int64, n1 int64, n2 int64, lno int64) string {
	if ((i1 >= n1) && (i2 >= n2)) {
		return "outputs differed only in trailing whitespace"
	} else {
		nl1 := xafFindNl(s1, i1, n1)
		nl2 := xafFindNl(s2, i2, n2)
		l1 := func() any { if (i1 >= n1) { return "<EOF>" }; return alSub(s1, i1, nl1) }()
		l2 := func() any { if (i2 >= n2) { return "<EOF>" }; return alSub(s2, i2, nl2) }()
		nx1 := func() any { if (nl1 < n1) { return alWrap((nl1 + 1)) }; return n1 }()
		nx2 := func() any { if (nl2 < n2) { return alWrap((nl2 + 1)) }; return n2 }()
		if (!(alEqual(l1, l2))) {
			return alCat("line ", alStr(lno), " NORM=", xafTrunc(l1, 120), " GC64K=", xafTrunc(l2, 120))
		} else {
			return xafFirstLineDiff(s1, s2, nx1, nx2, n1, n2, alWrap((lno + 1)))
		}
	}
}

// Cross-check sampled JIT batch outputs against the standalone alien-eval interpreter.
// !caps: (!fs !exec)
func xafVerifyJitEvalLoop(evalBin string, td string, evalCases XafzEvalCaseList, resMap XafzStrMap, checked int64) (any, any) {
	if (evalCases == nil) {
		return nil, checked
	} else {
		ent := alHead(evalCases)
		cid := alHead(ent)
		src := alTail(ent)
		cidS := alStr(cid)
		lp := xafPathJoin(td, alCat("jit_ev_", cidS, ".aln"))
		if (!(alHas(resMap, cidS))) {
			return alCat("jit_batch_", cidS, " missing JIT result for eval cross-check"), checked
		} else {
			jval := alMapGetOr(resMap, cidS, "")
			writeFile(lp, src)
			okev, outev := xafRunCmd([]any{evalBin, "--eval-file", lp, "--call", "fuzz-main"}, alCat("jit_batch_", cidS, " alien-eval"))
			if (okev == nil) {
				return outev, checked
			} else {
				evS := xafTrim(outev)
				if (!(alEqual(evS, jval))) {
					return alCat("jit_batch_", cidS, " JIT vs alien-eval mismatch: JIT=", jval, " EVAL=", evS), checked
				} else {
					return xafVerifyJitEvalLoop(evalBin, td, alTail(evalCases), resMap, alWrap((checked + 1)))
				}
			}
		}
	}
}

// Execute the fast JIT batch harness under normal and GC64K heaps (Tier-1 + Tier-2 seccomp-bpf) and cross-check sampled cases with alien-eval.
// !caps: (!fs !exec)
func xafRunJitBatch(cfg XafzCfg, td string, jitN int64, seed int64) (any, any, any) {
	if (jitN <= 0) {
		return nil, 0, 0
	} else {
		comp := alGet(cfg, "compiler")
		evalBin := alGet(cfg, "eval")
		dataLp := xafPathJoin(td, "jit_batch.aln")
		drvLp := xafPathJoin(td, "jit_batch_drv.aln")
		_s2, dataSrc, evalCases := xafGenJitBatchLoop(0, jitN, (seed ^ 1659781337), nil, nil, 0)
		writeFile(dataLp, dataSrc)
		writeFile(drvLp, xafJitBatchDriverSrc())
		ok1, out1 := xafRunCmd([]any{comp, "--jit-aln", drvLp, "--call", "xaf-jit-batch-run", "--aln-file-arg", dataLp}, "jit-batch Run 1 (Tier1 + Tier2 seccomp)")
		if (ok1 == nil) {
			return out1, 0, 0
		} else {
			pok1, resMap, t2Cnt, perr1 := xafParseBatchOutLoop(out1, 0, alLen(out1), jitN, map[any]any{}, nil, 0)
			if (pok1 == nil) {
				return alCat("jit-batch Run 1 failed: ", perr1), 0, 0
			} else {
				ok2, out2 := xafRunCmd([]any{
	comp,
	"--gc-size",
	"65536",
	"--jit-aln",
	drvLp,
	"--call",
	"xaf-jit-batch-run",
	"--aln-file-arg",
	dataLp,
}, "jit-batch Run 2 (GC64K Tier1 + Tier2 seccomp)")
				if (ok2 == nil) {
					return out2, 0, 0
				} else {
					t1 := xafTrim(out1)
					t2 := xafTrim(out2)
					if (!(alEqual(t1, t2))) {
						return alCat("jit-batch normal vs GC64K mismatch: ", xafFirstLineDiff(t1, t2, 0, 0, alLen(t1), alLen(t2), 1)), 0, 0
					} else {
						eev, jeCnt := xafVerifyJitEvalLoop(evalBin, td, evalCases, resMap, 0)
						if (!(eev == nil)) {
							return eev, 0, 0
						} else {
							return nil, t2Cnt, jeCnt
						}
					}
				}
			}
		}
	}
}

// Return the smaller of two fixnum integers.
func xafMin2(a int64, b int64) int64 {
	if (a < b) {
		return a
	} else {
		return b
	}
}

// Pack the read-only worker tool paths and flags into a map for actor pool workers.
func xafWorkerCfg(comp string, optBin string, evalBin string, irVer string, irVerify bool, leanTool string, leanBin any, leanOracle bool) XafzCfg {
	m := map[any]any{}
	m_2 := alPut(m, "compiler", comp)
	m_3 := alPut(m_2, "opt", optBin)
	m_4 := alPut(m_3, "eval", evalBin)
	m_5 := alPut(m_4, "ir-verifier", irVer)
	m_6 := alPut(m_5, "ir-verify", irVerify)
	m_7 := alPut(m_6, "lean", leanTool)
	m_8 := alPut(m_7, "lean-bin", leanBin)
	m_9 := alPut(m_8, "lean-oracle", leanOracle)
	return m_9
}

// Execute one queued pool job (either a full differential case or the JIT batch) inside a worker actor.
// !caps: (!fs !exec)
func xafExecPoolJob(cfg XafzCfg, td string, job []any) []any {
	kind := nth(0, job)
	idx := nth(1, job)
	if alEq(kind, alSym("case")) {
		cid := nth(2, job)
		mode := nth(3, job)
		src := nth(4, job)
		err := xafRunCase(cfg, td, cid, mode, src)
		return []any{idx, cid, err, 0, 0}
	} else {
		jitN := nth(2, job)
		seedAfter := nth(3, job)
		err, t2N, jeN := xafRunJitBatch(cfg, td, jitN, seedAfter)
		return []any{idx, "jit-batch", err, t2N, jeN}
	}
}

// Extract the job index and human-readable case id for active-worker tracking and crash attribution.
func xafJobMeta(job []any) []any {
	idx := nth(1, job)
	cid := func() any { if alEq(nth(0, job), alSym("case")) { return nth(2, job) }; return "jit-batch" }()
	return []any{idx, cid}
}

// Receive fuzz jobs from the coordinator, run each under xa-try, and send tagged results back until nil shutdown.
// !caps: (!actors !fs !exec !try)
func xafPoolWorkerLoop(parent AlPid, cfg XafzCfg, td string) any {
	cont := func() any {
		__xar_msg := alRecv() // recv-match
		if (__xar_msg == nil) {
			return nil
		}
		job := __xar_msg
		tr := xaTry(
			func() any {
				return xafExecPoolJob(cfg, td, job)
			},
		)
		res := func() any {
			if (vecp(tr) && alEq(alVecGetOr(tr, 0, nil), alSym("ok"))) {
				return alVecGetOr(tr, 1, nil)
			} else {
				meta := xafJobMeta(job)
				idx := nth(0, meta)
				cid := nth(1, meta)
				return []any{idx, cid, alCat("fuzz worker exception: ", alStr(alVecGetOr(tr, 1, nil))), 0, 0}
			}
		}()
		send(parent, alCons(self(), res))
		return true
	}()
	if alTruthy(cont) {
		return xafPoolWorkerLoop(parent, cfg, td)
	} else {
		return nil
	}
}

// Actor entrypoint that reconstructs worker config from spawn arguments and enters the job loop.
// !caps: (!actors !fs !exec !try)
func xafPoolWorker(parent AlPid, td string, comp string, optBin string, evalBin string, irVer string, irVerify bool, leanTool string, leanBin any, leanOracle bool) any {
	cfg := xafWorkerCfg(comp, optBin, evalBin, irVer, irVerify, leanTool, leanBin, leanOracle)
	return xafPoolWorkerLoop(parent, cfg, td)
}

// Spawn and monitor n worker actors for bounded parallel fuzz execution.
// !caps: (!actors !fs !exec !try)
func xafSpawnPoolWorkers(parent AlPid, n int64, td string, cfg XafzCfg, acc XafzPidList) XafzPidList {
	if (n <= 0) {
		return acc
	} else {
		pid := spawn(
			xafPoolWorker,
			[]any{
				parent,
				td,
				alGet(cfg, "compiler"),
				alGet(cfg, "opt"),
				alGet(cfg, "eval"),
				alGet(cfg, "ir-verifier"),
				alGet(cfg, "ir-verify"),
				alGet(cfg, "lean"),
				alGet(cfg, "lean-bin"),
				alGet(cfg, "lean-oracle"),
			},
		)
		monitor(pid)
		return xafSpawnPoolWorkers(parent, alWrap((n - 1)), td, cfg, alCons(pid, acc))
	}
}

// Prime each spawned worker actor with its first queued job (or nil if fewer jobs than workers).
// !caps: !actors
func xafDispatchInit(pids XafzPidList, jobs XafzJobList, pending int64, active XafzActiveMap) any {
	if (pids == nil) {
		return alValues(jobs, pending, active)
	} else if (jobs == nil) {
		send(alHead(pids), nil)
		return xafDispatchInit(alTail(pids), nil, pending, active)
	} else {
		wpid := alHead(pids)
		job := alHead(jobs)
		send(wpid, job)
		return xafDispatchInit(alTail(pids), alTail(jobs), alWrap((pending + 1)), alPut(active, wpid, xafJobMeta(job)))
	}
}

// Mark all remaining undispatched jobs as failed when no live workers remain after worker crashes.
func xafFailQueued(remJobs XafzJobList, reason any, resMap XafzPoolResMap) XafzPoolResMap {
	if (remJobs == nil) {
		return resMap
	} else {
		meta := xafJobMeta(alHead(remJobs))
		idx := nth(0, meta)
		cid := nth(1, meta)
		msg := alCat("fuzz worker crashed on ", cid, ": ", alStr(reason))
		return xafFailQueued(alTail(remJobs), reason, alPut(resMap, idx, []any{cid, msg, 0, 0}))
	}
}

// Coordinate worker completions, monitor 'down crash notices, and feed queued jobs until all results settle.
// !caps: !actors
func xafPoolLoop(remJobs XafzJobList, pending int64, resMap XafzPoolResMap, active XafzActiveMap) XafzPoolResMap {
	if (pending <= 0) {
		return resMap
	} else {
		wrap := recv()
		if (pairp(wrap) && alEq(alHead(wrap), alSym("down"))) {
			wpid := nth(1, wrap)
			reason := nth(2, wrap)
			meta := alMapGetOr(active, wpid, nil)
			if (meta == nil) {
				return xafPoolLoop(remJobs, pending, resMap, active)
			} else {
				idx := nth(0, meta)
				cid := nth(1, meta)
				msg := alCat("fuzz worker crashed on ", cid, ": ", alStr(reason))
				nactive := func() any { if alHas(active, wpid) { return alDel(active, wpid) }; return active }()
				nrm := alPut(resMap, idx, []any{cid, msg, 0, 0})
				npend := alWrap((pending - 1))
				if ((npend <= 0) && pairp(remJobs)) {
					return xafPoolLoop(nil, 0, xafFailQueued(remJobs, reason, nrm), nactive)
				} else {
					return xafPoolLoop(remJobs, npend, nrm, nactive)
				}
			}
		} else {
			wpid := alHead(wrap)
			res := alTail(wrap)
			idx := nth(0, res)
			nactive := func() any { if alHas(active, wpid) { return alDel(active, wpid) }; return active }()
			nrm := alPut(resMap, idx, alTail(res))
			if (remJobs == nil) {
				send(wpid, nil)
				return xafPoolLoop(nil, alWrap((pending - 1)), nrm, nactive)
			} else {
				njob := alHead(remJobs)
				send(wpid, njob)
				return xafPoolLoop(alTail(remJobs), pending, nrm, alPut(nactive, wpid, xafJobMeta(njob)))
			}
		}
	}
}

// Wrap curated --self-test cases into indexed actor pool jobs and pre-count expected Lean/IR checks.
func xafBuildCuratedJobs(cases XafzJobList, idx int64, wantLean bool, wantIr bool, leanCnt int64, irCnt int64, acc XafzJobList) (any, any, any, any) {
	if (cases == nil) {
		return reverse(acc), idx, leanCnt, irCnt
	} else {
		c := alHead(cases)
		mode := nth(0, c)
		cname := nth(1, c)
		src := nth(2, c)
		job := []any{alSym("case"), idx, cname, mode, src}
		nlean := func() any { if (alTruthy(wantLean) && ((mode == 0) || (mode == 1))) { return alWrap((leanCnt + 1)) }; return leanCnt }()
		nir := func() any { if alTruthy(wantIr) { return alWrap((irCnt + 1)) }; return irCnt }()
		return xafBuildCuratedJobs(alTail(cases), alWrap((idx + 1)), wantLean, wantIr, nlean, nir, alCons(job, acc))
	}
}

// Pre-generate deterministic random fuzz programs into indexed actor pool jobs so parallelism preserves seed order.
func xafBuildFuzzJobs(i int64, total int64, idx int64, seed int64, wantLean bool, wantIr bool, leanCnt int64, irCnt int64, acc XafzJobList) (any, any, any, any, any) {
	if (i >= total) {
		return reverse(acc), idx, seed, leanCnt, irCnt
	} else {
		mode := alMod(i, 5)
		cid := alCat("fuzz_", alStr(i))
		s2, src := xafGenByMode(seed, mode)
		job := []any{alSym("case"), idx, cid, mode, src}
		nlean := func() any { if (alTruthy(wantLean) && ((mode == 0) || (mode == 1))) { return alWrap((leanCnt + 1)) }; return leanCnt }()
		nir := func() any { if alTruthy(wantIr) { return alWrap((irCnt + 1)) }; return irCnt }()
		return xafBuildFuzzJobs(alWrap((i + 1)), total, alWrap((idx + 1)), s2, wantLean, wantIr, nlean, nir, alCons(job, acc))
	}
}

// Scan settled pool results in deterministic index order and return the first missing or failing case error.
func xafCheckPoolCases(resMap XafzPoolResMap, i int64, total int64) any {
	if (i >= total) {
		return nil
	} else {
		ent := alMapGetOr(resMap, i, nil)
		if (ent == nil) {
			return alCat("missing pool result for case idx=", alStr(i))
		} else if (!(nth(1, ent) == nil)) {
			return nth(1, ent)
		} else {
			return xafCheckPoolCases(resMap, alWrap((i + 1)), total)
		}
	}
}

// Run curated, random, and JIT-batch fuzz suites sequentially (--jobs 1).
// !caps: (!fs !exec)
func xafRunSerial(cfg XafzCfg, td string, selfTest bool, count int64, jitN int64) (any, any, any, any, any) {
	eCur, leanC0, irC0 := func() any { if alTruthy(selfTest) { return xafRunCuratedLoop(cfg, td, xafCuratedCases(), 0, 0) }; return alValues(nil, 0, 0) }()
	if (!(eCur == nil)) {
		return eCur, leanC0, irC0, 0, 0
	} else {
		eRnd, leanC1, irC1, seedAfter := xafRunFuzzLoop(cfg, td, 0, count, alMapGetOr(cfg, "seed", 1337), leanC0, irC0)
		if (!(eRnd == nil)) {
			return eRnd, leanC1, irC1, 0, 0
		} else {
			eJb, t2N, jeN := xafRunJitBatch(cfg, td, jitN, seedAfter)
			if (!(eJb == nil)) {
				return eJb, leanC1, irC1, 0, 0
			} else {
				return nil, leanC1, irC1, t2N, jeN
			}
		}
	}
}

// Run curated, random, and JIT-batch fuzz suites across a bounded !actors worker pool with deterministic failure reporting.
// !caps: (!actors !fs !exec !try)
func xafRunParallel(cfg XafzCfg, td string, selfTest bool, count int64, jitN int64, jobs int64) (any, any, any, any, any) {
	wantLean := alMapGetOr(cfg, "lean-oracle", nil)
	wantIr := alMapGetOr(cfg, "ir-verify", nil)
	seed0 := alMapGetOr(cfg, "seed", 1337)
	curJobs, idx1, leanC0, irC0 := func() any { if alTruthy(selfTest) { return xafBuildCuratedJobs(xafCuratedCases(), 0, wantLean, wantIr, 0, 0, nil) }; return alValues(nil, 0, 0, 0) }()
	rndJobs, idx2, seedAfter, leanC1, irC1 := xafBuildFuzzJobs(0, count, idx1, seed0, wantLean, wantIr, leanC0, irC0, nil)
	caseJobs := append(curJobs, rndJobs)
	allJobs := func() any { if (jitN > 0) { return alCons([]any{alSym("jit"), idx2, jitN, seedAfter}, caseJobs) }; return caseJobs }()
	totJobs := xafListLen(allJobs)
	if (totJobs <= 0) {
		return nil, leanC1, irC1, 0, 0
	} else {
		nw := xafMin2(jobs, totJobs)
		pids := xafSpawnPoolWorkers(self(), nw, td, cfg, nil)
		rem, pend, active := xafDispatchInit(pids, allJobs, 0, map[any]any{})
		resMap := xafPoolLoop(rem, pend, map[any]any{}, active)
		caseErr := xafCheckPoolCases(resMap, 0, idx2)
		if (!(caseErr == nil)) {
			return caseErr, leanC1, irC1, 0, 0
		} else if (jitN <= 0) {
			return nil, leanC1, irC1, 0, 0
		} else {
			jres := alMapGetOr(resMap, idx2, nil)
			if (jres == nil) {
				return "missing pool result for jit-batch", leanC1, irC1, 0, 0
			} else if (!(nth(1, jres) == nil)) {
				return nth(1, jres), leanC1, irC1, 0, 0
			} else {
				return nil, leanC1, irC1, nth(2, jres), nth(3, jres)
			}
		}
	}
}

// Print CLI usage, flags, and default sibling-binary paths for alien-fuzz.
// !caps: !io
func xafPrintHelp() int64 {
	print("Alien Pure Differential Fuzzer + IR Verifier + Batch JIT + Lean 4 Oracle")
	print("")
	print("Usage: alien-fuzz [options]")
	print("  --seed <N>            PRNG seed (default: 1337)")
	print("  --count <K>           Full ELF/opt/eval/IR fuzz count (default: 15 self-test, 25 default)")
	print("  --jit-batch <N>       Fast batch JIT/GC64K/seccomp count (default: 40 self-test, 60 default; 0 disables)")
	print("  --jobs <N>            Parallel worker actors 1..16 (default: 6)")
	print("  --compiler <path>     Compiler binary (default: next to this executable: alien-compiler)")
	print("  --eval <path>         Evaluator binary (default: next to this executable: alien-eval)")
	print("  --opt <path>          Optimizer binary (default: next to this executable: alien-opt)")
	print("  --ir-verifier <path>  Live IR CFG verifier binary (default: next to this executable: alien-ir-verify)")
	print("  --ir-verify           Require live IR CFG verification on every full fuzz case")
	print("  --no-ir-verify        Disable live IR CFG verification")
	print("  --lean <path>         Lean extractor binary (default: next to this executable: alien-lean)")
	print("  --lean-bin <path>     Lean 4 binary (auto-detects PATH or ~/.local/lean4/bin/lean)")
	print("  --lean-oracle         Enable Lean 4 differential oracle")
	print("  --self-test           Run deterministic curated + random + batch JIT fuzz suite")
	print("  --help, -h            Show this help message")
	return 0
}

// Default helper binaries are siblings of this executable (kernel view via /proc, symlinks
// resolved), never CWD-relative: running a tool inside an untrusted checkout must not
// execute that checkout's build/ binaries.  Explicit --flag <path> overrides still win.
// Scan backward to find the last '/' separator in an absolute executable path.
func xafLastSlash(s string, i int64) int64 {
	if (i < 0) {
		return -1
	} else if (alAt(s, i) == 47) {
		return i
	} else {
		return xafLastSlash(s, alWrap((i - 1)))
	}
}

// Resolve the directory containing the running alien-fuzz binary via /proc/$PPID/exe.
// !caps: !exec
func xafSelfDir() any {
	ex := sysExec([]any{"/bin/sh", "-c", "/bin/readlink -f \"/proc/$PPID/exe\" 2>/dev/null"}, "")
	raw := nth(1, ex)
	n0 := alLen(raw)
	out := func() any { if ((n0 > 0) && (alAt(raw, alWrap((n0 - 1))) == 10)) { return alSub(raw, 0, alWrap((n0 - 1))) }; return raw }()
	n := alLen(out)
	if ((nth(0, ex) == 0) && (n > 1) && (alAt(out, 0) == 47)) {
		i := xafLastSlash(out, alWrap((n - 1)))
		if (i > 0) {
			return alSub(out, 0, i)
		} else {
			return "/"
		}
	} else {
		return nil
	}
}

// Construct a sibling binary path under the resolved executable directory.
func xafDefaultPath(dir any, name string) string {
	if (dir == nil) {
		return ""
	} else if alEqual(dir, "/") {
		return alCat("/", name)
	} else {
		return alCat(dir, "/", name)
	}
}

// Populate an unset tool-path config key with its default sibling executable path.
func xafFillDefault(cfg XafzCfg, key string, name string, dir any) XafzCfg {
	if (alMapGetOr(cfg, key, nil) == nil) {
		return alPut(cfg, key, xafDefaultPath(dir, name))
	} else {
		return cfg
	}
}

// Resolve sibling default paths for compiler, eval, opt, ir-verifier, and lean helper binaries.
// !caps: !exec
func xafFillDefaults(cfg XafzCfg) XafzCfg {
	dir := xafSelfDir()
	c1 := xafFillDefault(cfg, "compiler", "alien-compiler", dir)
	c2 := xafFillDefault(c1, "eval", "alien-eval", dir)
	c3 := xafFillDefault(c2, "opt", "alien-opt", dir)
	c4 := xafFillDefault(c3, "ir-verifier", "alien-ir-verify", dir)
	return xafFillDefault(c4, "lean", "alien-lean", dir)
}

// Build the initial configuration map with default seed, concurrency, and unset tool overrides.
func xafDefaultCfg() XafzCfg {
	m := map[any]any{}
	m_2 := alPut(m, "seed", 1337)
	m_3 := alPut(m_2, "count", nil)
	m_4 := alPut(m_3, "jit-batch", nil)
	m_5 := alPut(m_4, "jobs", 6)
	m_6 := alPut(m_5, "compiler", nil)
	m_7 := alPut(m_6, "eval", nil)
	m_8 := alPut(m_7, "opt", nil)
	m_9 := alPut(m_8, "ir-verifier", nil)
	m_10 := alPut(m_9, "ir-verify-mode", alSym("auto"))
	m_11 := alPut(m_10, "ir-verify", nil)
	m_12 := alPut(m_11, "lean", nil)
	m_13 := alPut(m_12, "lean-bin", nil)
	m_14 := alPut(m_13, "lean-oracle", nil)
	m_15 := alPut(m_14, "self-test", nil)
	m_16 := alPut(m_15, "help", nil)
	return m_16
}

// Parse and validate alien-fuzz CLI flags into the configuration map.
func xafParseArgsLoop(args XafzStrList, cfg XafzCfg) XafzOkAny {
	if (args == nil) {
		return alCons(true, cfg)
	} else {
		a := alHead(args)
		rem := alTail(args)
		if (alEqual(a, "--help") || alEqual(a, "-h")) {
			return xafParseArgsLoop(rem, alPut(cfg, "help", true))
		} else if alEqual(a, "--seed") {
			if (rem == nil) {
				return alCons(nil, "missing value for --seed")
			} else {
				v := xafParseUint(alHead(rem))
				if ((v == nil) || (v > 4294967295)) {
					return alCons(nil, alCat("invalid integer for --seed (expected 0..4294967295): ", alHead(rem)))
				} else {
					return xafParseArgsLoop(alTail(rem), alPut(cfg, "seed", v))
				}
			}
		} else if alEqual(a, "--count") {
			if (rem == nil) {
				return alCons(nil, "missing value for --count")
			} else {
				v := xafParseUint(alHead(rem))
				if ((v == nil) || (v > 1000000)) {
					return alCons(nil, alCat("invalid integer for --count (expected 0..1000000): ", alHead(rem)))
				} else {
					return xafParseArgsLoop(alTail(rem), alPut(cfg, "count", v))
				}
			}
		} else if alEqual(a, "--jit-batch") {
			if (rem == nil) {
				return alCons(nil, "missing value for --jit-batch")
			} else {
				v := xafParseUint(alHead(rem))
				if ((v == nil) || (v > 1000000)) {
					return alCons(nil, alCat("invalid integer for --jit-batch (expected 0..1000000): ", alHead(rem)))
				} else {
					return xafParseArgsLoop(alTail(rem), alPut(cfg, "jit-batch", v))
				}
			}
		} else if alEqual(a, "--jobs") {
			if (rem == nil) {
				return alCons(nil, "missing value for --jobs")
			} else {
				v := xafParseUint(alHead(rem))
				if ((v == nil) || (v < 1) || (v > 16)) {
					return alCons(nil, alCat("invalid value for --jobs (expected 1..16): ", alHead(rem)))
				} else {
					return xafParseArgsLoop(alTail(rem), alPut(cfg, "jobs", v))
				}
			}
		} else if alEqual(a, "--compiler") {
			if (rem == nil) {
				return alCons(nil, "missing value for --compiler")
			} else {
				return xafParseArgsLoop(alTail(rem), alPut(cfg, "compiler", alHead(rem)))
			}
		} else if alEqual(a, "--eval") {
			if (rem == nil) {
				return alCons(nil, "missing value for --eval")
			} else {
				return xafParseArgsLoop(alTail(rem), alPut(cfg, "eval", alHead(rem)))
			}
		} else if alEqual(a, "--opt") {
			if (rem == nil) {
				return alCons(nil, "missing value for --opt")
			} else {
				return xafParseArgsLoop(alTail(rem), alPut(cfg, "opt", alHead(rem)))
			}
		} else if alEqual(a, "--ir-verifier") {
			if (rem == nil) {
				return alCons(nil, "missing value for --ir-verifier")
			} else {
				return xafParseArgsLoop(alTail(rem), alPut(cfg, "ir-verifier", alHead(rem)))
			}
		} else if alEqual(a, "--ir-verify") {
			return xafParseArgsLoop(rem, alPut(cfg, "ir-verify-mode", alSym("on")))
		} else if alEqual(a, "--no-ir-verify") {
			return xafParseArgsLoop(rem, alPut(cfg, "ir-verify-mode", alSym("off")))
		} else if alEqual(a, "--lean") {
			if (rem == nil) {
				return alCons(nil, "missing value for --lean")
			} else {
				return xafParseArgsLoop(alTail(rem), alPut(cfg, "lean", alHead(rem)))
			}
		} else if alEqual(a, "--lean-bin") {
			if (rem == nil) {
				return alCons(nil, "missing value for --lean-bin")
			} else {
				return xafParseArgsLoop(alTail(rem), alPut(cfg, "lean-bin", alHead(rem)))
			}
		} else if alEqual(a, "--lean-oracle") {
			return xafParseArgsLoop(rem, alPut(cfg, "lean-oracle", true))
		} else if alEqual(a, "--self-test") {
			return xafParseArgsLoop(rem, alPut(cfg, "self-test", true))
		} else {
			return alCons(nil, alCat("unknown argument: ", a))
		}
	}
}

// Strip trailing LF/CR bytes up to end using the shared right-scan helper.
func xafRstripNlLoop(s string, end int64) string {
	hi := xafScanRightWhile(s, end, 0, xafIsNl)
	if (hi <= 0) {
		return ""
	} else {
		return alSub(s, 0, hi)
	}
}

// Strip trailing newline bytes from a string.
func xafRstripNl(s string) string {
	return xafRstripNlLoop(s, alLen(s))
}

// Create a private (umask 077) temporary workspace directory for per-run fuzz artifacts.
// !caps: !exec
func xafMktempDir() XafzOkStr {
	ex := sysExec(
		[]any{
			"/bin/sh",
			"-c",
			"PATH=/usr/bin:/bin; umask 077; mktemp -d \"${TMPDIR:-/tmp}/xa_fuzz.XXXXXXXX\"",
		},
		"",
	)
	rc := nth(0, ex)
	td := xafRstripNl(nth(1, ex))
	if ((rc == 0) && (alLen(td) > 0) && (alAt(td, 0) == 47)) {
		return alCons(true, td)
	} else {
		return alCons(nil, "failed to create private temporary directory")
	}
}

// Remove the temporary fuzz workspace, print the timed PASS/SKIP/FAIL summary, and return the exit status.
// !caps: (!io !exec)
func xafCleanupAndExit(td any, t0 any, okP any, msg string) int64 {
	_rm := func() any { if ((!(td == nil)) && (alLen(td) > 0) && (alAt(td, 0) == 47)) { return sysExec([]any{"/bin/rm", "-rf", "--", td}, "") }; return nil }()
	ms := xafMsSince(t0)
	if alTruthy(okP) {
		if alEqual(okP, "skip") {
			print(alCat("FUZZ PASSED WITH SKIPPED CHECKS (lean not found; Lean oracle NOT verified) (", alStr(ms), " ms): ", msg))
		} else {
			print(alCat("FUZZ PASS (", alStr(ms), " ms): ", msg))
		}
		return 0
	} else {
		print(alCat("FUZZ FAIL (", alStr(ms), " ms): ", msg))
		return 1
	}
}

// Standalone alien-fuzz entrypoint: parse flags, preflight tools, run serial/parallel fuzz suites, and report results.
// !caps: (!io !fs !exec !actors !try)
func xaCliMain() int64 {
	t0 := sysTimeNs()
	pres := xafParseArgsLoop(alTail(sysArgv()), xafDefaultCfg())
	if (alHead(pres) == nil) {
		print(alCat("alien-fuzz: error: ", alTail(pres)))
		return 2
	} else {
		cfg0 := xafFillDefaults(alTail(pres))
		if alTruthy(alGet(cfg0, "help")) {
			return xafPrintHelp()
		} else {
			selfTest := alGet(cfg0, "self-test")
			rawCnt := alGet(cfg0, "count")
			count := func() any { if (rawCnt == nil) { return func() any { if alTruthy(selfTest) { return 15 }; return 25 }() }; return rawCnt }()
			rawJb := alGet(cfg0, "jit-batch")
			jitN := func() any { if (rawJb == nil) { return func() any { if alTruthy(selfTest) { return 40 }; return 60 }() }; return rawJb }()
			leanBin := xafResolveLean(alGet(cfg0, "lean-bin"))
			leanSkip := alAnd(
				(leanBin == nil),
				func() any {
					return alOr(alGet(cfg0, "lean-oracle"), func() any { return selfTest })
				},
			)
			_lsk := func() any { if alTruthy(leanSkip) { return print("[SKIP] Lean 4 differential oracle: lean not found") }; return nil }()
			wantLean := alAnd(
				(!(leanBin == nil)),
				func() any {
					return alOr(alGet(cfg0, "lean-oracle"), func() any { return selfTest })
				},
			)
			irVer := alGet(cfg0, "ir-verifier")
			irMode0 := alGet(cfg0, "ir-verify-mode")
			irMode := func() any { if (alTruthy(selfTest) && alEq(irMode0, alSym("auto"))) { return alSym("on") }; return irMode0 }()
			irAvail := xafExecutableP(irVer)
			wantIr := func() any {
				if alEq(irMode, alSym("on")) {
					return true
				} else if alEq(irMode, alSym("off")) {
					return nil
				} else {
					return irAvail
				}
			}()
			cfg1 := alPut(cfg0, "lean-bin", leanBin)
			cfg2 := alPut(cfg1, "lean-oracle", wantLean)
			cfg := alPut(cfg2, "ir-verify", wantIr)
			comp := alGet(cfg, "compiler")
			optBin := alGet(cfg, "opt")
			evalBin := alGet(cfg, "eval")
			jobs := alGet(cfg, "jobs")
			if (!alTruthy(xafFileExistsP(comp))) {
				print(alCat("alien-fuzz: compiler not found: ", comp))
				return 1
			} else if (!alTruthy(xafFileExistsP(optBin))) {
				print(alCat("alien-fuzz: optimizer not found: ", optBin))
				return 1
			} else if (!alTruthy(xafFileExistsP(evalBin))) {
				print(alCat("alien-fuzz: evaluator not found: ", evalBin))
				return 1
			} else if (alEq(irMode, alSym("on")) && (!alTruthy(irAvail))) {
				print(alCat("alien-fuzz: --ir-verify enabled but verifier not executable: ", irVer))
				return 1
			} else {
				tdRes := xafMktempDir()
				if (alHead(tdRes) == nil) {
					print(alCat("alien-fuzz: ", alTail(tdRes)))
					return 1
				} else {
					td := alTail(tdRes)
					runErr, leanC1, irC1, t2N, jeN := func() any { if (jobs <= 1) { return xafRunSerial(cfg, td, selfTest, count, jitN) }; return xafRunParallel(cfg, td, selfTest, count, jitN, jobs) }()
					if (!(runErr == nil)) {
						return xafCleanupAndExit(td, t0, nil, runErr)
					} else {
						curN := func() any { if alTruthy(selfTest) { return xafListLen(xafCuratedCases()) }; return 0 }()
						tot := alWrap((alWrap((curN + count)) + jitN))
						return xafCleanupAndExit(td, t0, func() any { if alTruthy(leanSkip) { return "skip" }; return true }(), alCat("cases=", alStr(tot), " curated=", alStr(curN), " random=", alStr(count), " seed=", alStr(alGet(cfg, "seed")), " lean_oracles=", alStr(leanC1), func() any { if alTruthy(leanSkip) { return "(SKIPPED: lean not found)" }; return "" }(), " ir_verified=", alStr(irC1), " jit_batch=", alStr(jitN), " tier2_seccomp=", alStr(t2N), " jit_eval=", alStr(jeN), " mismatches=0 crashes=0"))
					}
				}
			}
		}
	}
}

