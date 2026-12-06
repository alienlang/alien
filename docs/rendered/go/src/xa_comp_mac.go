// [Alien pure view (go) | 889 fns, 0 structs | 0 effectful]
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
func alStr(x any) string { if s, ok := x.(string); ok { return s }; return "" }
func alCat(parts ...any) string { out := ""; for _, p := range parts { if s, ok := p.(string); ok { out += s } }; return out }
func alCons(h, t any) AlPair { return AlPair{Head: h, Tail: t} }
func alHead(x any) any { return x.(AlPair).Head }
func alTail(x any) any { return x.(AlPair).Tail }
func alList(xs ...any) []any { return xs }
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
func alQuasiquote(x any) any { return x }
func alUnquote(x any) any { return x }

// List of strings used in compiler-analysis symbol and binding passes.
type XaCompAnaStrList = []string

// Pair of strings used in compiler-analysis rename and alias maps.
type XaCompAnaStrPair = struct{ Head string; Tail string }

// Generic list of `(a . b)` pairs for compiler-analysis association tables.
type XaCompAnaPairList[A any, B any] = []struct{ Head A; Tail B }

// Constructs the 26-field compiler module state (hot/cold code streams, label counter, and 23-slot metadata vector).
func makeXaCmod(xcmcode any, xcmcold any, xcmid any, xcmfuns any, xcmfunord any, xcmglobs any, xcmglobord any, xcmtops any, xcmlams any, xcmsyms any, xcmsymord any, xcmstrs any, xcmstrord any, xcmbigs any, xcmbigord any, xcmquos any, xcmdata any, xcminline any, xcmlocals any, xcmexports any, xcmfixparams any, xcmprof any, xcmobjpfx any, xcmpure any, xcmo2 any, xcmqlbls any) any {
	return alCons(xcmcode, alCons(xcmcold, alCons(xcmid, []any{
		xcmfuns,
		xcmfunord,
		xcmglobs,
		xcmglobord,
		xcmtops,
		xcmlams,
		xcmsyms,
		xcmsymord,
		xcmstrs,
		xcmstrord,
		xcmbigs,
		xcmbigord,
		xcmquos,
		xcmdata,
		xcminline,
		xcmlocals,
		xcmexports,
		xcmfixparams,
		xcmprof,
		xcmobjpfx,
		xcmpure,
		xcmo2,
		xcmqlbls,
	})))
}

// Functionally replaces the 23-slot metadata vector of an xa-cmod while keeping its hot/cold code lists and id counter.
func xaCmodWithV(mod any, nv any) any {
	r1 := alTail(mod)
	r2 := alTail(r1)
	return alCons(alHead(mod), alCons(alHead(r1), alCons(alHead(r2), nv)))
}

// Returns the module's hot IR instruction stream (stored in reverse emission order).
func xaCmodXcmcode(item any) any {
	return alHead(item)
}

// Returns the module's cold IR instruction stream for slow paths and runtime error traps.
func xaCmodXcmcold(item any) any {
	return alHead(alTail(item))
}

// Returns the module's next monotonic numeric id for labels, symbols, strings, and quoted data.
func xaCmodXcmid(item any) any {
	return alHead(alTail(alTail(item)))
}

// Returns the module's compiled function table mapping function names to metadata.
func xaCmodXcmfuns(item any) any {
	return alAt(alTail(alTail(alTail(item))), 0)
}

// Returns the deterministic emission order list of compiled functions in the module.
func xaCmodXcmfunord(item any) any {
	return alAt(alTail(alTail(alTail(item))), 1)
}

// Returns the module's global variable table.
func xaCmodXcmglobs(item any) any {
	return alAt(alTail(alTail(alTail(item))), 2)
}

// Returns the deterministic declaration order list of module globals.
func xaCmodXcmglobord(item any) any {
	return alAt(alTail(alTail(alTail(item))), 3)
}

// Returns the list of top-level initialization expressions to emit into the module entry point.
func xaCmodXcmtops(item any) any {
	return alAt(alTail(alTail(alTail(item))), 4)
}

// Returns the table of closure-lifted anonymous lambda definitions in the module.
func xaCmodXcmlams(item any) any {
	return alAt(alTail(alTail(alTail(item))), 5)
}

// Returns the interned symbol lookup map (lowercased name -> numeric symbol id).
func xaCmodXcmsyms(item any) any {
	return alAt(alTail(alTail(alTail(item))), 6)
}

// Returns the deterministic registration order of interned symbols for static data emission.
func xaCmodXcmsymord(item any) any {
	return alAt(alTail(alTail(alTail(item))), 7)
}

// Returns the interned string literal map (string -> numeric string id).
func xaCmodXcmstrs(item any) any {
	return alAt(alTail(alTail(alTail(item))), 8)
}

// Returns the deterministic registration order of interned string literals.
func xaCmodXcmstrord(item any) any {
	return alAt(alTail(alTail(alTail(item))), 9)
}

// Returns the interned bigint literal map (decimal string -> numeric bigint id).
func xaCmodXcmbigs(item any) any {
	return alAt(alTail(alTail(alTail(item))), 10)
}

// Returns the deterministic registration order of interned bigint literals.
func xaCmodXcmbigord(item any) any {
	return alAt(alTail(alTail(alTail(item))), 11)
}

// Returns the list of registered quoted-datum constants awaiting static/init construction.
func xaCmodXcmquos(item any) any {
	return alAt(alTail(alTail(alTail(item))), 12)
}

// Returns the module's static data segment entries.
func xaCmodXcmdata(item any) any {
	return alAt(alTail(alTail(alTail(item))), 13)
}

// Returns the inline-candidate table populated for direct function inlining.
func xaCmodXcminline(item any) any {
	return alAt(alTail(alTail(alTail(item))), 14)
}

// Returns the set of module-local (`defun-local`/`def-`) function names.
func xaCmodXcmlocals(item any) any {
	return alAt(alTail(alTail(alTail(item))), 15)
}

// Returns the module's explicit export list for cross-module visibility and tree shaking.
func xaCmodXcmexports(item any) any {
	return alAt(alTail(alTail(alTail(item))), 16)
}

// Returns the fixnum-parameter analysis table recording parameters proven to hold tagged fixnums.
func xaCmodXcmfixparams(item any) any {
	return alAt(alTail(alTail(alTail(item))), 17)
}

// Returns whether compiler profiling instrumentation is enabled for the module.
func xaCmodXcmprof(item any) any {
	return alAt(alTail(alTail(alTail(item))), 18)
}

// Returns the symbol/label prefix used when compiling separate `.xao` object files.
func xaCmodXcmobjpfx(item any) any {
	return alAt(alTail(alTail(alTail(item))), 19)
}

// Returns whether `--pure` immutability semantics are enforced on the module.
func xaCmodXcmpure(item any) any {
	return alAt(alTail(alTail(alTail(item))), 20)
}

// Returns the `-O2` flag or extended analysis tuple `(o2-p lintbl typtbl cflags retguard extra)`.
func xaCmodXcmo2(item any) any {
	return alAt(alTail(alTail(alTail(item))), 21)
}

// Reports whether `-O2` optimization mode is enabled, handling both bare boolean and tuple `xcmo2` forms.
func xaCmodO2P(mod any) any {
	o2 := xaCmodXcmo2(mod)
	if pairp(o2) {
		return alHead(o2)
	} else {
		return (!(o2 == nil))
	}
}

// Extracts the FBIP linear-ownership table from slot 1 of the module's `xcmo2` tuple.
func xaCmodLintbl(mod any) any {
	o2 := xaCmodXcmo2(mod)
	if pairp(o2) {
		r1 := alTail(o2)
		if pairp(r1) {
			return alHead(r1)
		} else {
			return r1
		}
	} else {
		return nil
	}
}

// Extracts the gradual type-checker table `(fntypes . stypes)` from slot 2 of `xcmo2`.
func xaCmodTyptbl(mod any) any {
	o2 := xaCmodXcmo2(mod)
	if (pairp(o2) && pairp(alTail(o2)) && pairp(alTail(alTail(o2)))) {
		return nth(2, o2)
	} else {
		return nil
	}
}

// Extracts the compiler-flags tuple `(contracts caps sandbox trace-fn)` from slot 3 of `xcmo2`.
func xaCmodCflags(mod any) any {
	o2 := xaCmodXcmo2(mod)
	if (pairp(o2) &&
		pairp(alTail(o2)) &&
		pairp(alTail(alTail(o2))) &&
		pairp(alTail(alTail(alTail(o2))))) {
		return nth(3, o2)
	} else {
		return nil
	}
}

// Reports whether runtime `requires`/`ensures`/`decreases` contract checking is active.
func xaCmodContractsP(mod any) any {
	cf := xaCmodCflags(mod)
	if pairp(cf) {
		return (!(alHead(cf) == nil))
	} else {
		return nil
	}
}

// Extracts the static `--caps` capability allowlist from the module's compiler flags.
func xaCmodCaps(mod any) any {
	cf := xaCmodCflags(mod)
	if (pairp(cf) && pairp(alTail(cf))) {
		return nth(1, cf)
	} else {
		return nil
	}
}

// Reports whether sandbox compilation mode is enabled (disallowing JIT and capability escapes).
func xaCmodSandboxP(mod any) any {
	cf := xaCmodCflags(mod)
	if (pairp(cf) && pairp(alTail(cf)) && pairp(alTail(alTail(cf)))) {
		return (!(nth(2, cf) == nil))
	} else {
		return nil
	}
}

// Extracts the optional `--trace` target function pattern from the module's compiler flags.
func xaCmodTraceFn(mod any) any {
	cf := xaCmodCflags(mod)
	if (pairp(cf) &&
		pairp(alTail(cf)) &&
		pairp(alTail(alTail(cf))) &&
		pairp(alTail(alTail(alTail(cf))))) {
		return nth(3, cf)
	} else {
		return nil
	}
}

// Returns t when `fname` is an internal embedded stdlib helper excluded from `--trace "*"` (preventing recursive
// tracing when the tracer calls `xa-std-json-str` -> `xa-json-*` escapers, or traced key sorts reach `xa-u32-cmp`).
func xaTraceStdHelperP(fname string) bool {
	n := alLen(fname)
	return (((n >= 7) && alEqual(alSub(fname, 0, 7), "xa-std-")) ||
		((n >= 8) && alEqual(alSub(fname, 0, 8), "xa-json-")) ||
		((n >= 7) && alEqual(alSub(fname, 0, 7), "xa-u32-")) ||
		((n >= 8) && alEqual(alSub(fname, 0, 8), "xa-kcmp-")) ||
		((n >= 8) && alEqual(alSub(fname, 0, 8), "xa-pvec-")))
}

// Tests whether a function name matches the `--trace` filter; wildcard `*` excludes internal stdlib helpers.
func xaTraceMatchesP(tfn any, fname string) bool {
	if ((tfn == nil) || alEqual(alLen(tfn), 0) || alEqual(alLen(fname), 0)) {
		return nil
	} else if alEqual(tfn, "*") {
		return (!alTruthy(xaTraceStdHelperP(fname)))
	} else {
		return alEqual(tfn, fname)
	}
}

// Bounds-safe list indexing helper for reading optional trailing slots of versioned metadata tuples.
func xaNthSafe(n any, xs any) any {
	if (pairp(xs) == nil) {
		return nil
	} else if alEqual(n, 0) {
		return alHead(xs)
	} else {
		return xaNthSafe((n - 1), alTail(xs))
	}
}

// Rejects incompatible `--strict-types` and `--no-typecheck` flags when both `cflags` slots 6 and 8 are set.
func xaCheckStrictNotcConflict(mod any) any {
	cf := xaCmodCflags(mod)
	if ((!(xaNthSafe(6, cf) == nil)) && (!(xaNthSafe(8, cf) == nil))) {
		panic("CLI error: --strict-types cannot be combined with --no-typecheck")
	} else {
		return true
	}
}

// Extracts the return-guard analysis table from slot 4 of the module's `xcmo2` tuple.
func xaCmodRetguard(mod any) any {
	o2 := xaCmodXcmo2(mod)
	if pairp(o2) {
		return xaNthSafe(4, o2)
	} else {
		return nil
	}
}

// Extracts the extended analysis pair `(utbl fncaps)` from slot 5 of `xcmo2`.
func xaCmodExtra(mod any) any {
	o2 := xaCmodXcmo2(mod)
	if pairp(o2) {
		return xaNthSafe(5, o2)
	} else {
		return nil
	}
}

// Functionally replaces slot 21 (`xcmo2`) inside the module's metadata vector.
func xaCmodSetO2(mod any, o2val any) any {
	return xaCmodWithV(mod, alPut(alTail(alTail(alTail(mod))), 21, o2val))
}

// Updates the FBIP linear-ownership table inside `xcmo2` while preserving all sibling slots.
func xaCmodSetLintbl(mod any, lintbl any) any {
	return xaCmodSetO2(
		mod,
		[]any{
			xaCmodO2P(mod),
			lintbl,
			xaCmodTyptbl(mod),
			xaCmodCflags(mod),
			xaCmodRetguard(mod),
			xaCmodExtra(mod),
		},
	)
}

// Updates the gradual type table inside `xcmo2` while preserving all sibling slots.
func xaCmodSetTyptbl(mod any, typtbl any) any {
	return xaCmodSetO2(
		mod,
		[]any{
			xaCmodO2P(mod),
			xaCmodLintbl(mod),
			typtbl,
			xaCmodCflags(mod),
			xaCmodRetguard(mod),
			xaCmodExtra(mod),
		},
	)
}

// Updates the compiler-flags tuple inside `xcmo2` while preserving all sibling slots.
func xaCmodSetCflags(mod any, cflags any) any {
	return xaCmodSetO2(
		mod,
		[]any{
			xaCmodO2P(mod),
			xaCmodLintbl(mod),
			xaCmodTyptbl(mod),
			cflags,
			xaCmodRetguard(mod),
			xaCmodExtra(mod),
		},
	)
}

// Updates the extended analysis tuple `(utbl fncaps)` in slot 5 of `xcmo2`.
func xaCmodSetExtra(mod any, extra any) any {
	return xaCmodSetO2(
		mod,
		[]any{
			xaCmodO2P(mod),
			xaCmodLintbl(mod),
			xaCmodTyptbl(mod),
			xaCmodCflags(mod),
			xaCmodRetguard(mod),
			extra,
		},
	)
}

// Extracts the affine/linear uniqueness (`!T`) ownership table from the module's extra payload.
func xaCmodUtbl(mod any) any {
	ex := xaCmodExtra(mod)
	if pairp(ex) {
		return alHead(ex)
	} else {
		return nil
	}
}

// Updates the uniqueness-ownership table in the module's extra payload while keeping `fncaps` and `ffi`.
func xaCmodSetUtbl(mod any, utbl any) any {
	return xaCmodSetExtra(mod, []any{utbl, xaCmodFncaps(mod), xaCmodFfi(mod)})
}

// Extracts the per-function capability table from slot 1 of the module's extra payload.
func xaCmodFncaps(mod any) any {
	ex := xaCmodExtra(mod)
	if (pairp(ex) && pairp(alTail(ex))) {
		return alHead(alTail(ex))
	} else {
		return nil
	}
}

// Updates the per-function capability table in the module's extra payload while keeping `utbl` and `ffi`.
func xaCmodSetFncaps(mod any, fncaps any) any {
	return xaCmodSetExtra(mod, []any{xaCmodUtbl(mod), fncaps, xaCmodFfi(mod)})
}

// Extracts the FFI declarations pair `(externs . exports)` from slot 2 of the module's extra payload.
func xaCmodFfi(mod any) any {
	ex := xaCmodExtra(mod)
	if (pairp(ex) && pairp(alTail(ex)) && pairp(alTail(alTail(ex)))) {
		return alHead(alTail(alTail(ex)))
	} else {
		return nil
	}
}

// Updates the FFI declarations pair `(externs . exports)` in the module's extra payload while keeping `utbl` and `fncaps`.
func xaCmodSetFfi(mod any, ffi any) any {
	return xaCmodSetExtra(mod, []any{xaCmodUtbl(mod), xaCmodFncaps(mod), ffi})
}

// Constructs the 14-slot per-function codegen context tracking stack layout, lexical env, TCO/leaf state, and regs.
func makeXaFnctx(xfcfn any, xfcbodylbl any, xfcenv any, xfcparlocs any, xfcslot any, xfcmaxslot any, xfcboxed any, xfccapt any, xfcparams any, xfcmut any, xfcleaf any, xfcfreeregs any, xfcinlinedepth any, xfcfix any) any {
	return []any{
		xfcfn,
		xfcbodylbl,
		xfcenv,
		xfcparlocs,
		xfcslot,
		xfcmaxslot,
		xfcboxed,
		xfccapt,
		xfcparams,
		xfcmut,
		xfcleaf,
		xfcfreeregs,
		xfcinlinedepth,
		xfcfix,
	}
}

// Returns the name of the function currently being compiled.
func xaFnctxXfcfn(item any) any {
	return alAt(item, 0)
}

// Returns the loop-entry label used by self-tail-call optimization (self-TCO).
func xaFnctxXfcbodylbl(item any) any {
	return alAt(item, 1)
}

// Returns the lexical variable-to-location environment for the current function.
func xaFnctxXfcenv(item any) any {
	return alAt(item, 2)
}

// Returns the ordered parameter storage locations used to reload arguments on self-TCO jumps.
func xaFnctxXfcparlocs(item any) any {
	return alAt(item, 3)
}

// Returns the next available stack-frame spill slot index.
func xaFnctxXfcslot(item any) any {
	return alAt(item, 4)
}

// Returns the high-water mark of stack slots allocated in the current function frame.
func xaFnctxXfcmaxslot(item any) any {
	return alAt(item, 5)
}

// Returns the set of mutable captured variables allocated in heap boxes.
func xaFnctxXfcboxed(item any) any {
	return alAt(item, 6)
}

// Returns the closure capture list for the current lambda or function.
func xaFnctxXfccapt(item any) any {
	return alAt(item, 7)
}

// Returns the current function's formal parameter list.
func xaFnctxXfcparams(item any) any {
	return alAt(item, 8)
}

// Returns the set of variables mutated via assignment inside the current function.
func xaFnctxXfcmut(item any) any {
	return alAt(item, 9)
}

// Returns whether the current function is a zero-call leaf eligible for frameless/fast codegen.
func xaFnctxXfcleaf(item any) any {
	return alAt(item, 10)
}

// Returns the list of currently unallocated callee-saved registers available for local bindings.
func xaFnctxXfcfreeregs(item any) any {
	return alAt(item, 11)
}

// Returns the current direct-inlining recursion depth to bound code growth.
func xaFnctxXfcinlinedepth(item any) any {
	return alAt(item, 12)
}

// Returns the set of variables statically known to hold tagged fixnums in the current function.
func xaFnctxXfcfix(item any) any {
	return alAt(item, 13)
}

// Linear string-key alist lookup used by the `xa-cmod-upd` and `xa-fnctx-upd` record-update macros.
func xaUpdAssocGet(k any, al any) any {
	if (al == nil) {
		return nil
	} else if alEqual(k, alHead(alHead(al))) {
		return alHead(al)
	} else {
		return xaUpdAssocGet(k, alTail(al))
	}
}

// Validates keyword/value pairs for record-update macros, rejecting odd counts, unknown fields, and duplicates.
func xaUpdParseKvs(kvs any, fields any, seen any) any {
	if (kvs == nil) {
		return seen
	} else if (pairp(alTail(kvs)) == nil) {
		panic("xa-upd: odd number of keyword/value arguments")
	} else if (symbolp(alHead(kvs)) == nil) {
		panic("xa-upd: expected keyword symbol")
	} else {
		kn := stringDowncase(alStr(alHead(kvs)))
		if (xaUpdAssocGet(kn, fields) == nil) {
			panic(alCat("xa-upd: unknown field ", kn))
		} else if (!(xaUpdAssocGet(kn, seen) == nil)) {
			panic(alCat("xa-upd: duplicate field ", kn))
		} else {
			return xaUpdParseKvs(alTail(alTail(kvs)), fields, alCons(alCons(kn, alHead(alTail(kvs))), seen))
		}
	}
}

// Builds the positional constructor argument list for a record-update macro, keeping unchanged fields via getters.
func xaUpdBuildArgs(fields any, mvar any, kvmap any, acc any) any {
	if (fields == nil) {
		return reverse(acc)
	} else {
		f := alHead(fields)
		hit := xaUpdAssocGet(alHead(f), kvmap)
		expr := func() any { if (hit == nil) { return []any{alTail(f), mvar} }; return alTail(hit) }()
		return xaUpdBuildArgs(alTail(fields), mvar, kvmap, alCons(expr, acc))
	}
}

// Canonical ordered keyword-to-accessor table for all 26 `xa-cmod` fields, driving `xa-cmod-upd`.
func xaCmodFieldsAlist() any {
	return []any{
		alCons(":code", alSym("xa-cmod-xcmcode")),
		alCons(":cold", alSym("xa-cmod-xcmcold")),
		alCons(":id", alSym("xa-cmod-xcmid")),
		alCons(":funs", alSym("xa-cmod-xcmfuns")),
		alCons(":funord", alSym("xa-cmod-xcmfunord")),
		alCons(":globs", alSym("xa-cmod-xcmglobs")),
		alCons(":globord", alSym("xa-cmod-xcmglobord")),
		alCons(":tops", alSym("xa-cmod-xcmtops")),
		alCons(":lams", alSym("xa-cmod-xcmlams")),
		alCons(":syms", alSym("xa-cmod-xcmsyms")),
		alCons(":symord", alSym("xa-cmod-xcmsymord")),
		alCons(":strs", alSym("xa-cmod-xcmstrs")),
		alCons(":strord", alSym("xa-cmod-xcmstrord")),
		alCons(":bigs", alSym("xa-cmod-xcmbigs")),
		alCons(":bigord", alSym("xa-cmod-xcmbigord")),
		alCons(":quos", alSym("xa-cmod-xcmquos")),
		alCons(":data", alSym("xa-cmod-xcmdata")),
		alCons(":inline", alSym("xa-cmod-xcminline")),
		alCons(":locals", alSym("xa-cmod-xcmlocals")),
		alCons(":exports", alSym("xa-cmod-xcmexports")),
		alCons(":fixparams", alSym("xa-cmod-xcmfixparams")),
		alCons(":prof", alSym("xa-cmod-xcmprof")),
		alCons(":objpfx", alSym("xa-cmod-xcmobjpfx")),
		alCons(":pure", alSym("xa-cmod-xcmpure")),
		alCons(":o2", alSym("xa-cmod-xcmo2")),
		alCons(":qlbls", alSym("xa-cmod-xcmqlbls")),
	}
}

// Canonical ordered keyword-to-accessor table for all 14 `xa-fnctx` fields, driving `xa-fnctx-upd`.
func xaFnctxFieldsAlist() any {
	return []any{
		alCons(":fn", alSym("xa-fnctx-xfcfn")),
		alCons(":bodylbl", alSym("xa-fnctx-xfcbodylbl")),
		alCons(":env", alSym("xa-fnctx-xfcenv")),
		alCons(":parlocs", alSym("xa-fnctx-xfcparlocs")),
		alCons(":slot", alSym("xa-fnctx-xfcslot")),
		alCons(":maxslot", alSym("xa-fnctx-xfcmaxslot")),
		alCons(":boxed", alSym("xa-fnctx-xfcboxed")),
		alCons(":capt", alSym("xa-fnctx-xfccapt")),
		alCons(":params", alSym("xa-fnctx-xfcparams")),
		alCons(":mut", alSym("xa-fnctx-xfcmut")),
		alCons(":leaf", alSym("xa-fnctx-xfcleaf")),
		alCons(":freeregs", alSym("xa-fnctx-xfcfreeregs")),
		alCons(":inlinedepth", alSym("xa-fnctx-xfcinlinedepth")),
		alCons(":fix", alSym("xa-fnctx-xfcfix")),
	}
}

// Functional record-update macro for `xa-cmod`; binds non-symbol targets once to avoid duplicate evaluation.
// macro
func xaCmodUpd(mod any, kvs ...any) any {
	fields := xaCmodFieldsAlist()
	kvmap := xaUpdParseKvs(kvs, fields, nil)
	if symbolp(mod) {
		return alCons(alSym("make-xa-cmod"), xaUpdBuildArgs(fields, mod, kvmap, nil))
	} else {
		mv := alQuasiquote(alSym("m#"))
		return alQuasiquote(alList(alSym("let"), alList(alList(alUnquote(mv), alUnquote(mod))), alUnquote(alCons(alSym("make-xa-cmod"), xaUpdBuildArgs(fields, mv, kvmap, nil)))))
	}
}

// Functional record-update macro for `xa-fnctx`; binds non-symbol targets once to avoid duplicate evaluation.
// macro
func xaFnctxUpd(ctx any, kvs ...any) any {
	fields := xaFnctxFieldsAlist()
	kvmap := xaUpdParseKvs(kvs, fields, nil)
	if symbolp(ctx) {
		return alCons(alSym("make-xa-fnctx"), xaUpdBuildArgs(fields, ctx, kvmap, nil))
	} else {
		cv := alQuasiquote(alSym("c#"))
		return alQuasiquote(alList(alSym("let"), alList(alList(alUnquote(cv), alUnquote(ctx))), alUnquote(alCons(alSym("make-xa-fnctx"), xaUpdBuildArgs(fields, cv, kvmap, nil)))))
	}
}

// Expands a list of string keys into `(equal v ...)` test forms for `xa-str-in` and `xa-str-case`.
// local
func xaStrEqList(v any, ks any, acc any) any {
	if (ks == nil) {
		return reverse(acc)
	} else if (pairp(ks) && stringp(alHead(ks))) {
		return xaStrEqList(v, alTail(ks), alCons([]any{alSym("equal"), v, alHead(ks)}, acc))
	} else {
		panic("xa-str-case: invalid key pattern")
	}
}

// Lowers `xa-str-case` branches into `cond` clauses, validating string/list keys and requiring `else`/`t` last.
// local
func xaStrCaseClauses(v any, cls any, acc any) any {
	if (cls == nil) {
		return reverse(acc)
	} else {
		cl := alHead(cls)
		if ((pairp(cl) == nil) || (alTail(cl) == nil)) {
			panic("xa-str-case: malformed clause")
		} else {
			pat := alHead(cl)
			body := alTail(cl)
			if (symbolp(pat) && (alEq(pat, true) || alEqual(stringDowncase(alStr(pat)), "else"))) {
				if (!(alTail(cls) == nil)) {
					panic("xa-str-case: else/t clause must be last")
				} else {
					return xaStrCaseClauses(v, alTail(cls), alCons(alCons(true, body), acc))
				}
			} else if stringp(pat) {
				return xaStrCaseClauses(v, alTail(cls), alCons(alCons([]any{alSym("equal"), v, pat}, body), acc))
			} else if (pairp(pat) && (alTail(pat) == nil) && stringp(alHead(pat))) {
				return xaStrCaseClauses(
					v,
					alTail(cls),
					alCons(alCons([]any{alSym("equal"), v, alHead(pat)}, body), acc),
				)
			} else if pairp(pat) {
				return xaStrCaseClauses(
					v,
					alTail(cls),
					alCons(alCons(alCons(alSym("or"), xaStrEqList(v, pat, nil)), body), acc),
				)
			} else {
				panic("xa-str-case: invalid key pattern")
			}
		}
	}
}

// Stage-0 string membership macro expanding to `equal` tests while evaluating non-atomic scrutinees once.
// macro
func xaStrIn(v any, ks ...any) any {
	if (ks == nil) {
		if (symbolp(v) || stringp(v) || numberp(v)) {
			return nil
		} else {
			return alQuasiquote(alList(alSym("progn"), alUnquote(v), nil))
		}
	} else if (alTail(ks) == nil) {
		return alQuasiquote(alList(alSym("equal"), alUnquote(v), alUnquote(alHead(ks))))
	} else if (symbolp(v) && (!(v == nil)) && (!(alEq(v, true)))) {
		return alCons(alSym("or"), xaStrEqList(v, ks, nil))
	} else {
		sv := alQuasiquote(alSym("v#"))
		return alQuasiquote(alList(alSym("let"), alList(alList(alUnquote(sv), alUnquote(v))), alUnquote(alCons(alSym("or"), xaStrEqList(sv, ks, nil)))))
	}
}

// Stage-0 string dispatch macro expanding to `cond` over `equal` tests with single scrutinee evaluation.
// macro
func xaStrCase(v any, clauses ...any) any {
	if (clauses == nil) {
		if (symbolp(v) || stringp(v) || numberp(v)) {
			return nil
		} else {
			return alQuasiquote(alList(alSym("progn"), alUnquote(v), nil))
		}
	} else if (symbolp(v) && (!(v == nil)) && (!(alEq(v, true)))) {
		return alCons(alSym("cond"), xaStrCaseClauses(v, clauses, nil))
	} else {
		sv := alQuasiquote(alSym("v#"))
		return alQuasiquote(alList(alSym("let"), alList(alList(alUnquote(sv), alUnquote(v))), alUnquote(alCons(alSym("cond"), xaStrCaseClauses(sv, clauses, nil)))))
	}
}

// Initializes a fresh empty `xa-cmod` with label counter 1, `--pure` enabled by default, and empty tables.
func xaCmodNew() any {
	return makeXaCmod(
		nil,
		nil,
		1,
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
		"",
		true,
		nil,
		nil,
	)
}

// Allocates the next monotonic integer id from `xa-cmod` in O(1) without copying the 23-slot metadata vector.
func xaCmodNextId(mod any) any {
	r1 := alTail(mod)
	r2 := alTail(r1)
	nid := alHead(r2)
	__th_1 := alCons(alWrap((nid + 1)), alTail(r2))
	__th_2 := alCons(alHead(r1), __th_1)
	__th_3 := alCons(alHead(mod), __th_2)
	return alCons(nid, __th_3)
}

// Allocates a fresh numeric code label id on the module.
func xaCmodLabel(pfx any, mod any) any {
	return xaCmodNextId(mod)
}

// Prepends one IR instruction to the module's hot code stream in O(1).
func xaCmodEmit(ins any, mod any) any {
	return alCons(alCons(ins, alHead(mod)), alTail(mod))
}

// Prepends one static data item to the module's data segment (metadata slot 13).
func xaCmodEmitData(ins any, mod any) any {
	v := alTail(alTail(alTail(mod)))
	return xaCmodWithV(mod, alPut(v, 13, alCons(ins, alAt(v, 13))))
}

// Case-insensitively interns a symbol in the module table, assigning a deterministic id and recording emission order.
func xaCmodInternSym(sname any, mod any) any {
	low := stringDowncase(sname)
	hit := xaSbGetVal(low, xaCmodXcmsyms(mod))
	if (!(hit == nil)) {
		return alCons(hit, mod)
	} else {
		pair := xaCmodNextId(mod)
		sid := alHead(pair)
		mod2 := alTail(pair)
		v := alTail(alTail(alTail(mod2)))
		ntbl := xaSbPut(low, sid, alAt(v, 6))
		__th_1 := alCons(alCons(sid, low), alAt(v, 7))
		__th_2 := alPut(alPut(v, 6, ntbl), 7, __th_1)
		__th_3 := xaCmodWithV(mod2, __th_2)
		return alCons(sid, __th_3)
	}
}

// Interns a string literal in the module pool, deduplicating static data while preserving emission order.
func xaCmodInternStr(sval any, mod any) any {
	hit := xaSbGetVal(sval, xaCmodXcmstrs(mod))
	if (!(hit == nil)) {
		return alCons(hit, mod)
	} else {
		pair := xaCmodNextId(mod)
		sid := alHead(pair)
		mod2 := alTail(pair)
		v := alTail(alTail(alTail(mod2)))
		ntbl := xaSbPut(sval, sid, alAt(v, 8))
		__th_1 := alCons(alCons(sid, sval), alAt(v, 9))
		__th_2 := alPut(alPut(v, 8, ntbl), 9, __th_1)
		__th_3 := xaCmodWithV(mod2, __th_2)
		return alCons(sid, __th_3)
	}
}

// Interns a decimal bigint literal string in the module pool for static initialization.
func xaCmodInternBig(decstr any, mod any) any {
	hit := xaSbGetVal(decstr, xaCmodXcmbigs(mod))
	if (!(hit == nil)) {
		return alCons(hit, mod)
	} else {
		pair := xaCmodNextId(mod)
		bid := alHead(pair)
		mod2 := alTail(pair)
		v := alTail(alTail(alTail(mod2)))
		ntbl := xaSbPut(decstr, bid, alAt(v, 10))
		__th_1 := alCons(alCons(bid, decstr), alAt(v, 11))
		__th_2 := alPut(alPut(v, 10, ntbl), 11, __th_1)
		__th_3 := xaCmodWithV(mod2, __th_2)
		return alCons(bid, __th_3)
	}
}

// Registers a quoted datum in the module's quote table under a fresh id.
func xaCmodAddQuote(qval any, mod any) any {
	pair := xaCmodNextId(mod)
	qid := alHead(pair)
	mod2 := alTail(pair)
	v := alTail(alTail(alTail(mod2)))
	nq := alCons(alCons(qid, qval), alAt(v, 12))
	return alCons(qid, xaCmodWithV(mod2, alPut(v, 12, nq)))
}

// Checks whether a non-f64 integer fits in Alien's 61-bit signed tagged fixnum range `[-2^60, 2^60 - 1]`.
func xaFixnumFits(n any) any {
	return ((!f64p(n)) && (n >= -1152921504606846976) && (n <= 1152921504606846975))
}

// Builtin table partition (`a*`): maps name to `(arity direct-rt-label closure-rt-label)`.
func xaBuiltinInfoA(name any) any {
	if alEqual(name, "at") {
		return []any{2, "rt_b_at", "rt_clo_at"}
	} else if alEqual(name, "append") {
		return []any{-1, "rt_b_append", "rt_clo_append"}
	} else if alEqual(name, "append-file") {
		return []any{2, "rt_b_append_file", "rt_clo_append_file"}
	} else if alEqual(name, "assoc") {
		return []any{2, "rt_b_assoc", "rt_clo_assoc"}
	} else if alEqual(name, "apply") {
		return []any{-1, "rt_b_apply", "rt_clo_apply"}
	} else {
		return nil
	}
}

// Builtin table partition (`b*`): byte/bytes primitives mapped to `(arity direct-rt-label closure-rt-label)`.
func xaBuiltinInfoB(name any) any {
	if alEqual(name, "byte") {
		return []any{2, "rt_b_char_code_at", "rt_clo_char_code_at"}
	} else if alEqual(name, "bytes-byte") {
		return []any{1, "rt_b_bytes_byte", "rt_clo_bytes_byte"}
	} else if alEqual(name, "bytes-u32") {
		return []any{1, "rt_b_bytes_u32", "rt_clo_bytes_u32"}
	} else if alEqual(name, "bytes-u64") {
		return []any{1, "rt_b_bytes_u64", "rt_clo_bytes_u64"}
	} else if alEqual(name, "bytes-concat") {
		return []any{1, "rt_b_bytes_concat", "rt_clo_bytes_concat"}
	} else if alEqual(name, "bytes-patch-u32") {
		return []any{3, "rt_b_bytes_patch_u32", "rt_clo_bytes_patch_u32"}
	} else if alEqual(name, "bytes-write-file") {
		return []any{3, "rt_b_bytes_write_file", "rt_clo_bytes_write_file"}
	} else if alEqual(name, "bytes-u32-at") {
		return []any{2, "rt_b_bytes_u32_at", "rt_clo_bytes_u32_at"}
	} else if alEqual(name, "bytes-u64-at") {
		return []any{2, "rt_b_bytes_u64_at", "rt_clo_bytes_u64_at"}
	} else if alEqual(name, "bytes-skip-ws") {
		return []any{2, "rt_b_bytes_skip_ws", "rt_clo_bytes_skip_ws"}
	} else if alEqual(name, "bytes-scan-atom") {
		return []any{2, "rt_b_bytes_scan_atom", "rt_clo_bytes_scan_atom"}
	} else if alEqual(name, "bytes-find-byte") {
		return []any{3, "rt_b_bytes_find_byte", "rt_clo_bytes_find_byte"}
	} else if alEqual(name, "bytes-find-non-ascii") {
		return []any{2, "rt_b_bytes_find_non_ascii", "rt_clo_bytes_find_non_ascii"}
	} else if alEqual(name, "bytes-find-byte-in") {
		return []any{4, "rt_b_bytes_find_byte_in", "rt_clo_bytes_find_byte_in"}
	} else if alEqual(name, "bytes-find-json-special") {
		return []any{3, "rt_b_bytes_find_json_special", "rt_clo_bytes_find_json_special"}
	} else if alEqual(name, "bytes-skip-json-ws") {
		return []any{3, "rt_b_bytes_skip_json_ws", "rt_clo_bytes_skip_json_ws"}
	} else if alEqual(name, "bytes-span-eq") {
		return []any{3, "rt_b_string_eq_at", "rt_clo_string_eq_at"}
	} else if alEqual(name, "bytes-i64-at") {
		return []any{2, "rt_b_bytes_i64_at", "rt_clo_bytes_i64_at"}
	} else {
		return nil
	}
}

// Builtin table partition (`c*`): cons/list/char/cli primitives mapped to `(arity direct-rt-label closure-rt-label)`.
func xaBuiltinInfoC(name any) any {
	if alEqual(name, "cat") {
		return []any{-1, "rt_b_string_append", "rt_clo_string_append"}
	} else if alEqual(name, "cons") {
		return []any{2, "rt_b_cons", "rt_clo_cons"}
	} else if alEqual(name, "car") {
		return []any{1, "rt_b_car", "rt_clo_car"}
	} else if alEqual(name, "cdr") {
		return []any{1, "rt_b_cdr", "rt_clo_cdr"}
	} else if alEqual(name, "cadr") {
		return []any{1, "rt_b_cadr", "rt_clo_cadr"}
	} else if alEqual(name, "cddr") {
		return []any{1, "rt_b_cddr", "rt_clo_cddr"}
	} else if alEqual(name, "caar") {
		return []any{1, "rt_b_caar", "rt_clo_caar"}
	} else if alEqual(name, "cdar") {
		return []any{1, "rt_b_cdar", "rt_clo_cdar"}
	} else if alEqual(name, "char-code") {
		return []any{1, "rt_b_char_code", "rt_clo_char_code"}
	} else if alEqual(name, "char-code-at") {
		return []any{2, "rt_b_char_code_at", "rt_clo_char_code_at"}
	} else if alEqual(name, "cli-args") {
		return []any{0, "rt_b_cli_args", "rt_clo_cli_args"}
	} else {
		return nil
	}
}

// Builtin table partition (`e*`): equality, element access, and error mapped to runtime labels.
func xaBuiltinInfoE(name any) any {
	if alEqual(name, "eq") {
		return []any{2, "rt_b_eq", "rt_clo_eq"}
	} else if alEqual(name, "equal") {
		return []any{2, "rt_b_equal", "rt_clo_equal"}
	} else if alEqual(name, "elt") {
		return []any{2, "rt_b_elt", "rt_clo_elt"}
	} else if alEqual(name, "error") {
		return []any{-1, "rt_b_error", "rt_clo_error"}
	} else {
		return nil
	}
}

// Builtin table partition (`fx*`): tagged fixnum arithmetic, comparisons, and bitwise ops.
func xaBuiltinInfoFx(name any) any {
	if alEqual(name, "fx+") {
		return []any{2, "rt_b_fx_add", "rt_clo_fx_add"}
	} else if alEqual(name, "fx-") {
		return []any{-1, "rt_b_fx_sub_v", "rt_clo_fx_sub"}
	} else if alEqual(name, "fx*") {
		return []any{2, "rt_b_fx_mul", "rt_clo_fx_mul"}
	} else if alEqual(name, "fx/") {
		return []any{2, "rt_b_fx_div", "rt_clo_fx_div"}
	} else if alEqual(name, "fxmod") {
		return []any{2, "rt_b_fx_mod", "rt_clo_fx_mod"}
	} else if alEqual(name, "fx<") {
		return []any{2, "rt_b_fx_lt", "rt_clo_fx_lt"}
	} else if alEqual(name, "fx>") {
		return []any{2, "rt_b_fx_gt", "rt_clo_fx_gt"}
	} else if alEqual(name, "fx<=") {
		return []any{2, "rt_b_fx_le", "rt_clo_fx_le"}
	} else if alEqual(name, "fx>=") {
		return []any{2, "rt_b_fx_ge", "rt_clo_fx_ge"}
	} else if alEqual(name, "fx=") {
		return []any{2, "rt_b_fx_eq", "rt_clo_fx_eq"}
	} else if alEqual(name, "fxand") {
		return []any{2, "rt_b_fxand", "rt_clo_fxand"}
	} else if alEqual(name, "fxor") {
		return []any{2, "rt_b_fxor", "rt_clo_fxor"}
	} else if alEqual(name, "fxxor") {
		return []any{2, "rt_b_fxxor", "rt_clo_fxxor"}
	} else if alEqual(name, "fxshl") {
		return []any{2, "rt_b_fxshl", "rt_clo_fxshl"}
	} else if alEqual(name, "fxshr") {
		return []any{2, "rt_b_fxshr", "rt_clo_fxshr"}
	} else {
		return nil
	}
}

// Builtin table partition (`f64*`): scalar f64 math and unboxed f64-vec SIMD/vector ops.
func xaBuiltinInfoF64(name any) any {
	if alEqual(name, "f64-vec-from-list") {
		return []any{1, "rt_b_f64_vec_from_list", "rt_clo_f64_vec_from_list"}
	} else if alEqual(name, "f64-vec-len") {
		return []any{1, "rt_b_f64_vec_len", "rt_clo_f64_vec_len"}
	} else if alEqual(name, "f64-vec-ref") {
		return []any{2, "rt_b_f64_vec_ref", "rt_clo_f64_vec_ref"}
	} else if alEqual(name, "f64-vec-dot") {
		return []any{2, "rt_b_f64_vec_dot", "rt_clo_f64_vec_dot"}
	} else if alEqual(name, "f64-vec-add") {
		return []any{2, "rt_b_f64_vec_add", "rt_clo_f64_vec_add"}
	} else if alEqual(name, "f64-vec-mul") {
		return []any{2, "rt_b_f64_vec_mul", "rt_clo_f64_vec_mul"}
	} else if alEqual(name, "f64-vec-scale") {
		return []any{2, "rt_b_f64_vec_scale", "rt_clo_f64_vec_scale"}
	} else if alEqual(name, "f64-vec-sum") {
		return []any{1, "rt_b_f64_vec_sum", "rt_clo_f64_vec_sum"}
	} else if alEqual(name, "f64") {
		return []any{1, "rt_b_f64", "rt_clo_f64"}
	} else if alEqual(name, "f64->int") {
		return []any{1, "rt_b_f64_to_int", "rt_clo_f64_to_int"}
	} else if alEqual(name, "f64->str") {
		return []any{1, "rt_b_f64_to_str", "rt_clo_f64_to_str"}
	} else if alEqual(name, "f64p") {
		return []any{1, "rt_b_f64p", "rt_clo_f64p"}
	} else if alEqual(name, "f64+") {
		return []any{2, "rt_b_f64_add", "rt_clo_f64_add"}
	} else if alEqual(name, "f64-") {
		return []any{2, "rt_b_f64_sub", "rt_clo_f64_sub"}
	} else if alEqual(name, "f64*") {
		return []any{2, "rt_b_f64_mul", "rt_clo_f64_mul"}
	} else if alEqual(name, "f64/") {
		return []any{2, "rt_b_f64_div", "rt_clo_f64_div"}
	} else if alEqual(name, "f64sqrt") {
		return []any{1, "rt_b_f64_sqrt", "rt_clo_f64_sqrt"}
	} else if alEqual(name, "f64<") {
		return []any{2, "rt_b_f64_lt", "rt_clo_f64_lt"}
	} else if alEqual(name, "f64>") {
		return []any{2, "rt_b_f64_gt", "rt_clo_f64_gt"}
	} else if alEqual(name, "f64=") {
		return []any{2, "rt_b_f64_eq", "rt_clo_f64_eq"}
	} else if alEqual(name, "f64-vec-axpy") {
		return []any{3, "rt_b_f64_vec_axpy", "rt_clo_f64_vec_axpy"}
	} else if alEqual(name, "f64-vec-set") {
		return []any{3, "rt_b_f64_vec_set", "rt_clo_f64_vec_set"}
	} else if alEqual(name, "f64-vecp") {
		return []any{1, "rt_b_f64_vecp", "rt_clo_f64_vecp"}
	} else {
		return nil
	}
}

// Builtin table partition (`f32*`): unboxed f32-vec constructors, element ops, and reductions.
func xaBuiltinInfoF32(name any) any {
	if alEqual(name, "f32-vec-make") {
		return []any{2, "rt_b_f32_vec_make", "rt_clo_f32_vec_make"}
	} else if alEqual(name, "f32-vec-from-list") {
		return []any{1, "rt_b_f32_vec_from_list", "rt_clo_f32_vec_from_list"}
	} else if alEqual(name, "f32-vecp") {
		return []any{1, "rt_b_f32_vecp", "rt_clo_f32_vecp"}
	} else if alEqual(name, "f32-vec-len") {
		return []any{1, "rt_b_f32_vec_len", "rt_clo_f32_vec_len"}
	} else if alEqual(name, "f32-vec-ref") {
		return []any{2, "rt_b_f32_vec_ref", "rt_clo_f32_vec_ref"}
	} else if alEqual(name, "f32-vec-set") {
		return []any{3, "rt_b_f32_vec_set", "rt_clo_f32_vec_set"}
	} else if alEqual(name, "f32-vec-dot") {
		return []any{2, "rt_b_f32_vec_dot", "rt_clo_f32_vec_dot"}
	} else if alEqual(name, "f32-vec-add") {
		return []any{2, "rt_b_f32_vec_add", "rt_clo_f32_vec_add"}
	} else if alEqual(name, "f32-vec-scale") {
		return []any{2, "rt_b_f32_vec_scale", "rt_clo_f32_vec_scale"}
	} else if alEqual(name, "f32-vec-sum") {
		return []any{1, "rt_b_f32_vec_sum", "rt_clo_f32_vec_sum"}
	} else {
		return nil
	}
}

// Builtin table partition (`ffi-*`): foreign memory and null-pointer primitives.
func xaBuiltinInfoFfi(name any) any {
	if alEqual(name, "ffi-null-ptr") {
		return []any{0, "rt_ffi_null_ptr", "rt_clo_ffi_null_ptr"}
	} else if alEqual(name, "ffi-ptr-null?") {
		return []any{1, "rt_ffi_ptr_null_p", "rt_clo_ffi_ptr_null_p"}
	} else if alEqual(name, "ffi-ptr-add") {
		return []any{2, "rt_ffi_ptr_add", "rt_clo_ffi_ptr_add"}
	} else if alEqual(name, "ffi-read-bytes") {
		return []any{2, "rt_ffi_read_bytes", "rt_clo_ffi_read_bytes"}
	} else if alEqual(name, "ffi-write-bytes") {
		return []any{3, "rt_ffi_write_bytes", "rt_clo_ffi_write_bytes"}
	} else if alEqual(name, "ffi-read-str") {
		return []any{2, "rt_ffi_read_str", "rt_clo_ffi_read_str"}
	} else if alEqual(name, "ffi-read-cstr") {
		return []any{2, "rt_ffi_read_cstr", "rt_clo_ffi_read_cstr"}
	} else if alEqual(name, "ffi-read-i64") {
		return []any{2, "rt_ffi_read_i64", "rt_clo_ffi_read_i64"}
	} else if alEqual(name, "ffi-write-i64") {
		return []any{3, "rt_ffi_write_i64", "rt_clo_ffi_write_i64"}
	} else if alEqual(name, "ffi-read-f64") {
		return []any{2, "rt_ffi_read_f64", "rt_clo_ffi_read_f64"}
	} else if alEqual(name, "ffi-write-f64") {
		return []any{3, "rt_ffi_write_f64", "rt_clo_ffi_write_f64"}
	} else if alEqual(name, "ffi-alloc-buf") {
		return []any{1, "rt_ffi_alloc_buf", "rt_clo_ffi_alloc_buf"}
	} else if alEqual(name, "ffi-free-buf") {
		return []any{2, "rt_ffi_free_buf", "rt_clo_ffi_free_buf"}
	} else if alEqual(name, "ffi-read-u8") {
		return []any{2, "rt_ffi_read_u8", "rt_clo_ffi_read_u8"}
	} else if alEqual(name, "ffi-write-u8") {
		return []any{3, "rt_ffi_write_u8", "rt_clo_ffi_write_u8"}
	} else if alEqual(name, "ffi-memcpy") {
		return []any{3, "rt_ffi_memcpy", "rt_clo_ffi_memcpy"}
	} else if alEqual(name, "ffi-find-json-special") {
		return []any{3, "rt_ffi_find_json_special", "rt_clo_ffi_find_json_special"}
	} else if alEqual(name, "ffi-skip-json-ws") {
		return []any{3, "rt_ffi_skip_json_ws", "rt_clo_ffi_skip_json_ws"}
	} else if alEqual(name, "ffi-memset") {
		return []any{3, "rt_ffi_memset", "rt_clo_ffi_memset"}
	} else if alEqual(name, "ffi-span-eq") {
		return []any{3, "rt_ffi_span_eq", "rt_clo_ffi_span_eq"}
	} else if alEqual(name, "ffi-copy-at") {
		return []any{5, "rt_ffi_copy_at", "rt_clo_ffi_copy_at"}
	} else if alEqual(name, "ffi-scan-copy-json-str") {
		return []any{6, "rt_ffi_scan_copy_json_str", "rt_clo_ffi_scan_copy_json_str"}
	} else if alEqual(name, "ffi-parse-i64-to") {
		return []any{5, "rt_ffi_parse_i64_to", "rt_clo_ffi_parse_i64_to"}
	} else if alEqual(name, "ffi-parse-f64-to") {
		return []any{5, "rt_ffi_parse_f64_to", "rt_clo_ffi_parse_f64_to"}
	} else if alEqual(name, "ffi-read-f64-vec") {
		return []any{2, "rt_ffi_read_f64_vec", "rt_clo_ffi_read_f64_vec"}
	} else if alEqual(name, "ffi-read-f64-vec-into!") {
		return []any{3, "rt_ffi_read_f64_vec_into", "rt_clo_ffi_read_f64_vec_into"}
	} else if alEqual(name, "ffi-write-f64-vec") {
		return []any{3, "rt_ffi_write_f64_vec", "rt_clo_ffi_write_f64_vec"}
	} else if alEqual(name, "ffi-read-i64-vec") {
		return []any{2, "rt_ffi_read_i64_vec", "rt_clo_ffi_read_i64_vec"}
	} else if alEqual(name, "ffi-write-i64-vec") {
		return []any{3, "rt_ffi_write_i64_vec", "rt_clo_ffi_write_i64_vec"}
	} else if alEqual(name, "ffi-f64-dot-ptr") {
		return []any{3, "rt_ffi_f64_dot_ptr", "rt_clo_ffi_f64_dot_ptr"}
	} else if alEqual(name, "ffi-f64-dot-norm-ptr") {
		return []any{3, "rt_ffi_f64_dot_norm_ptr", "rt_clo_ffi_f64_dot_norm_ptr"}
	} else {
		return nil
	}
}

// Second-char dispatcher for `f*` builtins (`fx*`, `f64*`, `f32*`, `ffi-*`, function/future/format/force).
func xaBuiltinInfoF(name any) any {
	if (alLen(name) < 2) {
		return nil
	} else {
		__xar_case_k := alAt(name, 1)
		switch __xar_case_k {
		case 102:
			return xaBuiltinInfoFfi(name)
		case 120:
			return xaBuiltinInfoFx(name)
		case 54:
			return xaBuiltinInfoF64(name)
		case 51:
			return xaBuiltinInfoF32(name)
		case 117:
			if alEqual(name, "functionp") {
				return []any{1, "rt_b_functionp", "rt_clo_functionp"}
			} else if alEqual(name, "funcall") {
				return []any{-1, "rt_b_funcall", "rt_clo_funcall"}
			} else if alEqual(name, "futurep") {
				return []any{1, "rt_b_futurep", "rt_clo_futurep"}
			} else {
				return nil
			}
		case 100:
			return xaBuiltinInfoFd(name)
		case 105:
			if alEqual(name, "fixnump") {
				return []any{1, "rt_b_fixnump", "rt_clo_fixnump"}
			} else {
				return nil
			}
		case 111:
			if alEqual(name, "format-sexp") {
				return []any{1, "rt_b_format_sexp", "rt_clo_format_sexp"}
			} else if alEqual(name, "format-program") {
				return []any{1, "rt_b_format_program", "rt_clo_format_program"}
			} else if alEqual(name, "force") {
				return []any{1, "rt_b_force", "rt_clo_force"}
			} else {
				return nil
			}
		default:
			return nil
		}
	}
}

// Builtin table partition for `fd-*` file descriptor I/O builtins.
func xaBuiltinInfoFd(name any) any {
	if alEqual(name, "fd-open") {
		return []any{3, "rt_b_fd_open", "rt_clo_fd_open"}
	} else if alEqual(name, "fd-close") {
		return []any{1, "rt_b_fd_close", "rt_clo_fd_close"}
	} else if alEqual(name, "fd-size") {
		return []any{1, "rt_b_fd_size", "rt_clo_fd_size"}
	} else if alEqual(name, "fd-pread") {
		return []any{3, "rt_b_fd_pread", "rt_clo_fd_pread"}
	} else if alEqual(name, "fd-pwrite") {
		return []any{3, "rt_b_fd_pwrite", "rt_clo_fd_pwrite"}
	} else if alEqual(name, "fd-write-append") {
		return []any{2, "rt_b_fd_write_append", "rt_clo_fd_write_append"}
	} else if alEqual(name, "fd-pread-u8") {
		return []any{3, "rt_b_fd_pread_u8", "rt_clo_fd_pread_u8"}
	} else if alEqual(name, "fd-pwrite-u8") {
		return []any{5, "rt_b_fd_pwrite_u8", "rt_clo_fd_pwrite_u8"}
	} else if alEqual(name, "fd-fdatasync") {
		return []any{1, "rt_b_fd_fdatasync", "rt_clo_fd_fdatasync"}
	} else if alEqual(name, "fd-ftruncate") {
		return []any{2, "rt_b_fd_ftruncate", "rt_clo_fd_ftruncate"}
	} else if alEqual(name, "fd-fsync-dir") {
		return []any{1, "rt_b_fd_fsync_dir", "rt_clo_fd_fsync_dir"}
	} else if alEqual(name, "fd-flock") {
		return []any{2, "rt_b_fd_flock", "rt_clo_fd_flock"}
	} else if alEqual(name, "fd-mmap-ro") {
		return []any{3, "rt_b_fd_mmap_ro", "rt_clo_fd_mmap_ro"}
	} else if alEqual(name, "fd-munmap") {
		return []any{1, "rt_b_fd_munmap", "rt_clo_fd_munmap"}
	} else if alEqual(name, "fd-mmap-len") {
		return []any{1, "rt_b_fd_mmap_len", "rt_clo_fd_mmap_len"}
	} else if alEqual(name, "fd-mmap-read-u8") {
		return []any{3, "rt_b_fd_mmap_read_u8", "rt_clo_fd_mmap_read_u8"}
	} else if alEqual(name, "fd-mmap-read-i64") {
		return []any{2, "rt_b_fd_mmap_read_i64", "rt_clo_fd_mmap_read_i64"}
	} else if alEqual(name, "fd-mmap-read-i64-vec") {
		return []any{3, "rt_b_fd_mmap_read_i64_vec", "rt_clo_fd_mmap_read_i64_vec"}
	} else if alEqual(name, "fd-mmap-read-f64-vec") {
		return []any{3, "rt_b_fd_mmap_read_f64_vec", "rt_clo_fd_mmap_read_f64_vec"}
	} else {
		return nil
	}
}

// Builtin table partition (`m*`): HAMT map, actor monitor, mmap, and list member ops.
func xaBuiltinInfoM(name any) any {
	if alEqual(name, "mod") {
		return []any{2, "rt_mod2", "rt_clo_mod"}
	} else if alEqual(name, "member") {
		return []any{2, "rt_b_member", "rt_clo_member"}
	} else if alEqual(name, "make-map") {
		return []any{0, "rt_b_make_map", "rt_clo_make_map"}
	} else if alEqual(name, "map") {
		return []any{-1, "rt_b_map_new", "rt_clo_map"}
	} else if alEqual(name, "make-pid") {
		return []any{2, "rt_b_make_pid", "rt_clo_make_pid"}
	} else if alEqual(name, "map-get") {
		return []any{2, "rt_b_map_get", "rt_clo_map_get"}
	} else if alEqual(name, "map-put") {
		return []any{3, "rt_b_map_put", "rt_clo_map_put"}
	} else if alEqual(name, "map-has") {
		return []any{2, "rt_b_map_has", "rt_clo_map_has"}
	} else if alEqual(name, "map-del") {
		return []any{2, "rt_b_map_del", "rt_clo_map_del"}
	} else if alEqual(name, "map-len") {
		return []any{1, "rt_b_map_len", "rt_clo_map_len"}
	} else if alEqual(name, "map-keys") {
		return []any{1, "rt_b_map_keys", "rt_clo_map_keys"}
	} else if alEqual(name, "mapp") {
		return []any{1, "rt_b_mapp", "rt_clo_mapp"}
	} else if alEqual(name, "map-from-pairs") {
		return []any{1, "rt_b_map_from_pairs", "rt_clo_map_from_pairs"}
	} else if alEqual(name, "map-merge") {
		return []any{2, "rt_b_map_merge", "rt_clo_map_merge"}
	} else if alEqual(name, "monitor") {
		return []any{1, "rt_b_monitor", "rt_clo_monitor"}
	} else if alEqual(name, "mmap-file") {
		return []any{1, "rt_b_mmap_file", "rt_clo_mmap_file"}
	} else {
		return nil
	}
}

// Builtin table partition (`n*`): null/not/number predicates, nth, and distributed node ops.
func xaBuiltinInfoN(name any) any {
	if alEqual(name, "null") {
		return []any{1, "rt_b_null", "rt_clo_null"}
	} else if alEqual(name, "not") {
		return []any{1, "rt_b_not", "rt_clo_not"}
	} else if alEqual(name, "numberp") {
		return []any{1, "rt_b_numberp", "rt_clo_numberp"}
	} else if alEqual(name, "nth") {
		return []any{2, "rt_b_nth", "rt_clo_nth"}
	} else if alEqual(name, "number-to-string") {
		return []any{1, "rt_b_number_to_string", "rt_clo_number_to_string"}
	} else if alEqual(name, "node-listen") {
		return []any{2, "rt_b_node_listen", "rt_clo_node_listen"}
	} else if alEqual(name, "node-connect") {
		return []any{3, "rt_b_node_connect", "rt_clo_node_connect"}
	} else {
		return nil
	}
}

// Builtin table partition (`p*`): pair/pid predicates, I/O print, parallel map/fold, and Lisp parser.
func xaBuiltinInfoP(name any) any {
	if alEqual(name, "put") {
		return []any{3, "rt_b_put", "rt_clo_put"}
	} else if alEqual(name, "pairp") {
		return []any{1, "rt_b_pairp", "rt_clo_pairp"}
	} else if alEqual(name, "print") {
		return []any{-1, "rt_b_print", "rt_clo_print"}
	} else if alEqual(name, "print-err") {
		return []any{-1, "rt_b_print_err", "rt_clo_print_err"}
	} else if alEqual(name, "pidp") {
		return []any{1, "rt_b_pidp", "rt_clo_pidp"}
	} else if alEqual(name, "pmap") {
		return []any{2, "rt_b_pmap", "rt_clo_pmap"}
	} else if alEqual(name, "pmap-vec") {
		return []any{2, "rt_b_pmap_vec", "rt_clo_pmap_vec"}
	} else if alEqual(name, "pfold") {
		return []any{4, "rt_b_pfold", "rt_clo_pfold"}
	} else if alEqual(name, "parse-lisp") {
		return []any{1, "rt_b_parse_lisp", "rt_clo_parse_lisp"}
	} else if alEqual(name, "proc-spawn") {
		return []any{1, "rt_b_proc_spawn", "rt_clo_proc_spawn"}
	} else if alEqual(name, "proc-write") {
		return []any{2, "rt_b_proc_write", "rt_clo_proc_write"}
	} else if alEqual(name, "proc-read-line") {
		return []any{1, "rt_b_proc_read_line", "rt_clo_proc_read_line"}
	} else if alEqual(name, "proc-wait") {
		return []any{1, "rt_b_proc_wait", "rt_clo_proc_wait"}
	} else {
		return nil
	}
}

// Builtin table partition (`r*`): list reverse, file/stdin reads, and actor mailbox recv.
func xaBuiltinInfoR(name any) any {
	if alEqual(name, "reverse") {
		return []any{1, "rt_b_reverse", "rt_clo_reverse"}
	} else if alEqual(name, "read-file") {
		return []any{1, "rt_b_read_file", "rt_clo_read_file"}
	} else if alEqual(name, "read-line") {
		return []any{0, "rt_b_read_line", "rt_clo_read_line"}
	} else if alEqual(name, "recv") {
		return []any{0, "rt_b_recv", "rt_clo_recv"}
	} else if alEqual(name, "recv-timeout") {
		return []any{1, "rt_b_recv_timeout", "rt_clo_recv_timeout"}
	} else {
		return nil
	}
}

// Builtin table partition (`st*`): string inspection, search, join, and conversion primitives.
func xaBuiltinInfoSt(name any) any {
	if alEqual(name, "strbuf-new") {
		return []any{1, "rt_b_strbuf_new", "rt_clo_strbuf_new"}
	} else if alEqual(name, "strbufp") {
		return []any{1, "rt_b_strbufp", "rt_clo_strbufp"}
	} else if alEqual(name, "strbuf-len") {
		return []any{1, "rt_b_strbuf_len", "rt_clo_strbuf_len"}
	} else if alEqual(name, "strbuf-push-byte!") {
		return []any{2, "rt_b_strbuf_push_byte", "rt_clo_strbuf_push_byte"}
	} else if alEqual(name, "strbuf-push-str!") {
		return []any{2, "rt_b_strbuf_push_str", "rt_clo_strbuf_push_str"}
	} else if alEqual(name, "strbuf-push-slice!") {
		return []any{4, "rt_b_strbuf_push_slice", "rt_clo_strbuf_push_slice"}
	} else if alEqual(name, "strbuf-push-backref!") {
		return []any{3, "rt_b_strbuf_push_backref", "rt_clo_strbuf_push_backref"}
	} else if alEqual(name, "strbuf-push-i64!") {
		return []any{2, "rt_b_strbuf_push_i64", "rt_clo_strbuf_push_i64"}
	} else if alEqual(name, "strbuf-to-str") {
		return []any{1, "rt_b_strbuf_to_str", "rt_clo_strbuf_to_str"}
	} else if alEqual(name, "strbuf-clear!") {
		return []any{1, "rt_b_strbuf_clear", "rt_clo_strbuf_clear"}
	} else if alEqual(name, "str") {
		return []any{1, "rt_b_str", "rt_clo_str"}
	} else if alEqual(name, "stringp") {
		return []any{1, "rt_b_stringp", "rt_clo_stringp"}
	} else if alEqual(name, "string-length") {
		return []any{1, "rt_b_string_length", "rt_clo_string_length"}
	} else if alEqual(name, "string-ref") {
		return []any{2, "rt_b_string_ref", "rt_clo_string_ref"}
	} else if alEqual(name, "string-append") {
		return []any{-1, "rt_b_string_append", "rt_clo_string_append"}
	} else if alEqual(name, "string-downcase") {
		return []any{1, "rt_b_string_downcase", "rt_clo_string_downcase"}
	} else if alEqual(name, "string-to-symbol") {
		return []any{1, "rt_b_string_to_symbol", "rt_clo_string_to_symbol"}
	} else if alEqual(name, "string-to-number") {
		return []any{1, "rt_b_string_to_number", "rt_clo_string_to_number"}
	} else if alEqual(name, "string-eq-at") {
		return []any{3, "rt_b_string_eq_at", "rt_clo_string_eq_at"}
	} else if alEqual(name, "string-find") {
		return []any{3, "rt_b_string_find", "rt_clo_string_find"}
	} else if alEqual(name, "string-join") {
		return []any{2, "rt_b_string_join", "rt_clo_string_join"}
	} else {
		return nil
	}
}

// Builtin table partition (`sy*`): symbol conversions and Linux filesystem/process syscalls.
func xaBuiltinInfoSy(name any) any {
	if alEqual(name, "sym") {
		return []any{1, "rt_b_sym", "rt_clo_sym"}
	} else if alEqual(name, "symbolp") {
		return []any{1, "rt_b_symbolp", "rt_clo_symbolp"}
	} else if alEqual(name, "symbol-to-string") {
		return []any{1, "rt_b_symbol_to_string", "rt_clo_symbol_to_string"}
	} else if alEqual(name, "sys-argv") {
		return []any{0, "rt_b_sys_argv", "rt_clo_sys_argv"}
	} else if alEqual(name, "sys-stat") {
		return []any{1, "rt_b_sys_stat", "rt_clo_sys_stat"}
	} else if alEqual(name, "sys-random-bytes") {
		return []any{1, "rt_b_sys_random_bytes", "rt_clo_sys_random_bytes"}
	} else if alEqual(name, "sys-lstat") {
		return []any{1, "rt_b_sys_lstat", "rt_clo_sys_lstat"}
	} else if alEqual(name, "sys-readlink") {
		return []any{1, "rt_b_sys_readlink", "rt_clo_sys_readlink"}
	} else if alEqual(name, "sys-getcwd") {
		return []any{0, "rt_b_sys_getcwd", "rt_clo_sys_getcwd"}
	} else if alEqual(name, "sys-mkdir") {
		return []any{1, "rt_b_sys_mkdir", "rt_clo_sys_mkdir"}
	} else if alEqual(name, "sys-rename") {
		return []any{2, "rt_b_sys_rename", "rt_clo_sys_rename"}
	} else if alEqual(name, "sys-unlink") {
		return []any{1, "rt_b_sys_unlink", "rt_clo_sys_unlink"}
	} else if alEqual(name, "sys-time-ns") {
		return []any{0, "rt_b_sys_time_ns", "rt_clo_sys_time_ns"}
	} else if alEqual(name, "sys-readdir") {
		return []any{1, "rt_b_sys_readdir", "rt_clo_sys_readdir"}
	} else if alEqual(name, "sys-exec") {
		return []any{2, "rt_b_sys_exec", "rt_clo_sys_exec"}
	} else if alEqual(name, "sys-fd-read-ptr") {
		return []any{3, "rt_b_sys_fd_read_ptr", "rt_clo_sys_fd_read_ptr"}
	} else if alEqual(name, "sys-fd-read-exact-ptr") {
		return []any{3, "rt_b_sys_fd_read_exact_ptr", "rt_clo_sys_fd_read_exact_ptr"}
	} else if alEqual(name, "sys-fd-write-ptr") {
		return []any{3, "rt_b_sys_fd_write_ptr", "rt_clo_sys_fd_write_ptr"}
	} else if alEqual(name, "sys-fd-read-bytes") {
		return []any{2, "rt_b_sys_fd_read_bytes", "rt_clo_sys_fd_read_bytes"}
	} else if alEqual(name, "sys-fd-write-bytes") {
		return []any{4, "rt_b_sys_fd_write_bytes", "rt_clo_sys_fd_write_bytes"}
	} else {
		return nil
	}
}

// Builtin table partition (`sl*`): zero-copy string slice primitives.
func xaBuiltinInfoSl(name any) any {
	if alEqual(name, "slice") {
		return []any{3, "rt_b_slice", "rt_clo_slice"}
	} else if alEqual(name, "slicep") {
		return []any{1, "rt_b_slicep", "rt_clo_slicep"}
	} else if alEqual(name, "slice-len") {
		return []any{1, "rt_b_slice_len", "rt_clo_slice_len"}
	} else if alEqual(name, "slice-ref") {
		return []any{2, "rt_b_slice_ref", "rt_clo_slice_ref"}
	} else if alEqual(name, "slice-to-string") {
		return []any{1, "rt_b_slice_to_string", "rt_clo_slice_to_string"}
	} else if alEqual(name, "slice-to-symbol") {
		return []any{1, "rt_b_slice_to_symbol", "rt_clo_slice_to_symbol"}
	} else if alEqual(name, "slice-eq") {
		return []any{2, "rt_b_slice_eq", "rt_clo_slice_eq"}
	} else {
		return nil
	}
}

// Second-char dispatcher for `s*` builtins (`st*`, `sy*`, `sl*`, `sha256`, `shm-ring-*`, `sub`, `spawn`, `self`, `send`).
func xaBuiltinInfoS(name any) any {
	if (alLen(name) < 2) {
		return nil
	} else {
		__xar_case_k := alAt(name, 1)
		switch __xar_case_k {
		case 116:
			return xaBuiltinInfoSt(name)
		case 104:
			if alEqual(name, "sha256") {
				return []any{1, "rt_b_sha256", "rt_clo_sha256"}
			} else if alEqual(name, "shm-ring-attach") {
				return []any{1, "rt_b_shm_ring_attach", "rt_clo_shm_ring_attach"}
			} else if alEqual(name, "shm-ring-call") {
				return []any{3, "rt_b_shm_ring_call", "rt_clo_shm_ring_call"}
			} else if alEqual(name, "shm-ring-close") {
				return []any{1, "rt_b_shm_ring_close", "rt_clo_shm_ring_close"}
			} else {
				return nil
			}
		case 121:
			return xaBuiltinInfoSy(name)
		case 108:
			return xaBuiltinInfoSl(name)
		case 117:
			if (alEqual(name, "substring") || alEqual(name, "sub")) {
				return []any{3, "rt_b_substring", "rt_clo_substring"}
			} else {
				return nil
			}
		case 112:
			if alEqual(name, "spawn") {
				return []any{2, "rt_b_spawn", "rt_clo_spawn"}
			} else {
				return nil
			}
		case 101:
			if alEqual(name, "self") {
				return []any{0, "rt_b_self", "rt_clo_self"}
			} else if alEqual(name, "send") {
				return []any{2, "rt_b_send", "rt_clo_send"}
			} else {
				return nil
			}
		default:
			return nil
		}
	}
}

// Builtin table partition (`v*`): boxed polymorphic vector primitives.
func xaBuiltinInfoV(name any) any {
	if alEqual(name, "vec") {
		return []any{-1, "rt_b_vec", "rt_clo_vec"}
	} else if alEqual(name, "vec-ref") {
		return []any{2, "rt_b_vec_ref", "rt_clo_vec_ref"}
	} else if alEqual(name, "vec-set") {
		return []any{3, "rt_b_vec_set", "rt_clo_vec_set"}
	} else if alEqual(name, "vec-len") {
		return []any{1, "rt_b_vec_len", "rt_clo_vec_len"}
	} else if alEqual(name, "vecp") {
		return []any{1, "rt_b_vecp", "rt_clo_vecp"}
	} else {
		return nil
	}
}

// Builtin table partition (`i32*`): unboxed i32-vec constructors, element ops, and reductions.
func xaBuiltinInfoI32(name any) any {
	if alEqual(name, "i32-vec-make") {
		return []any{2, "rt_b_i32_vec_make", "rt_clo_i32_vec_make"}
	} else if alEqual(name, "i32-vec-from-list") {
		return []any{1, "rt_b_i32_vec_from_list", "rt_clo_i32_vec_from_list"}
	} else if alEqual(name, "i32-vecp") {
		return []any{1, "rt_b_i32_vecp", "rt_clo_i32_vecp"}
	} else if alEqual(name, "i32-vec-len") {
		return []any{1, "rt_b_i32_vec_len", "rt_clo_i32_vec_len"}
	} else if alEqual(name, "i32-vec-ref") {
		return []any{2, "rt_b_i32_vec_ref", "rt_clo_i32_vec_ref"}
	} else if alEqual(name, "i32-vec-set") {
		return []any{3, "rt_b_i32_vec_set", "rt_clo_i32_vec_set"}
	} else if alEqual(name, "i32-vec-add") {
		return []any{2, "rt_b_i32_vec_add", "rt_clo_i32_vec_add"}
	} else if alEqual(name, "i32-vec-dot") {
		return []any{2, "rt_b_i32_vec_dot", "rt_clo_i32_vec_dot"}
	} else if alEqual(name, "i32-vec-sum") {
		return []any{1, "rt_b_i32_vec_sum", "rt_clo_i32_vec_sum"}
	} else {
		return nil
	}
}

// Builtin table partition (`i*`): `int` conversion, the exact-integer predicate, unboxed `i64-vec*`, and fallback to `i32-vec*`.
func xaBuiltinInfoI(name any) any {
	if alEqual(name, "int") {
		return []any{1, "rt_b_int", "rt_clo_int"}
	} else if alEqual(name, "integerp") {
		return []any{1, "rt_b_numberp", "rt_clo_numberp"}
	} else if alEqual(name, "i64-vec-make") {
		return []any{2, "rt_b_i64_vec_make", "rt_clo_i64_vec_make"}
	} else if alEqual(name, "i64-vec-from-list") {
		return []any{1, "rt_b_i64_vec_from_list", "rt_clo_i64_vec_from_list"}
	} else if alEqual(name, "i64-vec-len") {
		return []any{1, "rt_b_i64_vec_len", "rt_clo_i64_vec_len"}
	} else if alEqual(name, "i64-vec-ref") {
		return []any{2, "rt_b_i64_vec_ref", "rt_clo_i64_vec_ref"}
	} else if alEqual(name, "i64-vec-set") {
		return []any{3, "rt_b_i64_vec_set", "rt_clo_i64_vec_set"}
	} else if alEqual(name, "i64-vec-sum") {
		return []any{1, "rt_b_i64_vec_sum", "rt_clo_i64_vec_sum"}
	} else if alEqual(name, "i64-vecp") {
		return []any{1, "rt_b_i64_vecp", "rt_clo_i64_vecp"}
	} else {
		return xaBuiltinInfoI32(name)
	}
}

// Builtin table partition (`u8*`): unboxed byte-vector (`u8-vec`) constructors, indexing, find, and sum.
func xaBuiltinInfoU8(name any) any {
	if alEqual(name, "u8-vec-make") {
		return []any{2, "rt_b_u8_vec_make", "rt_clo_u8_vec_make"}
	} else if alEqual(name, "u8-vec-from-list") {
		return []any{1, "rt_b_u8_vec_from_list", "rt_clo_u8_vec_from_list"}
	} else if alEqual(name, "u8-vecp") {
		return []any{1, "rt_b_u8_vecp", "rt_clo_u8_vecp"}
	} else if alEqual(name, "u8-vec-len") {
		return []any{1, "rt_b_u8_vec_len", "rt_clo_u8_vec_len"}
	} else if alEqual(name, "u8-vec-ref") {
		return []any{2, "rt_b_u8_vec_ref", "rt_clo_u8_vec_ref"}
	} else if alEqual(name, "u8-vec-set") {
		return []any{3, "rt_b_u8_vec_set", "rt_clo_u8_vec_set"}
	} else if alEqual(name, "u8-vec-copy-str") {
		return []any{3, "rt_b_u8_vec_copy_str", "rt_clo_u8_vec_copy_str"}
	} else if alEqual(name, "u8-vec-find") {
		return []any{3, "rt_b_u8_vec_find", "rt_clo_u8_vec_find"}
	} else if alEqual(name, "u8-vec-sum") {
		return []any{1, "rt_b_u8_vec_sum", "rt_clo_u8_vec_sum"}
	} else {
		return nil
	}
}

// Builtin table partition (`u*`): Unix-domain socket I/O primitives with fallback to `u8-vec*`.
func xaBuiltinInfoU(name any) any {
	if alEqual(name, "unix-listen") {
		return []any{1, "rt_b_unix_listen", "rt_clo_unix_listen"}
	} else if alEqual(name, "unix-accept") {
		return []any{1, "rt_b_unix_accept", "rt_clo_unix_accept"}
	} else if alEqual(name, "unix-connect") {
		return []any{1, "rt_b_unix_connect", "rt_clo_unix_connect"}
	} else if alEqual(name, "unix-read-line") {
		return []any{1, "rt_b_unix_read_line", "rt_clo_unix_read_line"}
	} else if alEqual(name, "unix-read-line-bounded") {
		return []any{3, "rt_b_unix_read_line_bounded", "rt_clo_unix_read_line_bounded"}
	} else if alEqual(name, "unix-write") {
		return []any{2, "rt_b_unix_write", "rt_clo_unix_write"}
	} else if alEqual(name, "unix-write-bounded") {
		return []any{3, "rt_b_unix_write_bounded", "rt_clo_unix_write_bounded"}
	} else if alEqual(name, "unix-close") {
		return []any{1, "rt_b_unix_close", "rt_clo_unix_close"}
	} else if alEqual(name, "uring-probe") {
		return []any{0, "rt_b_uring_probe", "rt_clo_uring_probe"}
	} else if alEqual(name, "uring-batch-pwrite-sync") {
		return []any{4, "rt_b_uring_batch_pwrite_sync", "rt_clo_uring_batch_pwrite_sync"}
	} else if alEqual(name, "uring-batch-pread-u8") {
		return []any{3, "rt_b_uring_batch_pread_u8", "rt_clo_uring_batch_pread_u8"}
	} else {
		return xaBuiltinInfoU8(name)
	}
}

// Builtin table partition (`__*`): internal compiler runtime hooks for `recv-match`, `par-let`, and `future`.
func xaBuiltinInfoUnder(name any) any {
	if alEqual(name, "__xa_recv_stash_take") {
		return []any{0, "rt_b_recv_stash_take", "rt_clo_recv_stash_take"}
	} else if alEqual(name, "__xa_recv_stash_put") {
		return []any{1, "rt_b_recv_stash_put", "rt_clo_recv_stash_put"}
	} else if alEqual(name, "__xa_recv_deadline") {
		return []any{1, "rt_b_recv_deadline", "rt_clo_recv_deadline"}
	} else if alEqual(name, "__xa_recv_mbox_raw") {
		return []any{1, "rt_b_recv_mbox_raw", "rt_clo_recv_mbox_raw"}
	} else if alEqual(name, "__xa_par_run") {
		return []any{1, "rt_b_par_run", "rt_clo_par_run"}
	} else if alEqual(name, "__xa_par_vec") {
		return []any{-1, "rt_b_vec", "rt_clo_vec"}
	} else if alEqual(name, "__xa_par_ref") {
		return []any{2, "rt_b_vec_ref", "rt_clo_vec_ref"}
	} else if alEqual(name, "__xa_future") {
		return []any{1, "rt_b_future", "rt_clo_future"}
	} else {
		return nil
	}
}

// First-character indexed lookup for the 142+ runtime builtins returning `(arity direct-label closure-label)` or nil.
func xaBuiltinInfo(name any) any {
	if (alLen(name) == 0) {
		return nil
	} else {
		__xar_case_k := alAt(name, 0)
		switch __xar_case_k {
		case 42:
			if alEqual(name, "*") {
				return []any{-1, "rt_b_mul", "rt_clo_mul"}
			} else {
				return nil
			}
		case 43:
			if alEqual(name, "+") {
				return []any{-1, "rt_b_add", "rt_clo_add"}
			} else {
				return nil
			}
		case 45:
			if alEqual(name, "-") {
				return []any{-1, "rt_b_sub", "rt_clo_sub"}
			} else {
				return nil
			}
		case 47:
			if alEqual(name, "/") {
				return []any{2, "rt_div2", "rt_clo_div"}
			} else {
				return nil
			}
		case 60:
			if alEqual(name, "<") {
				return []any{2, "rt_b_lt", "rt_clo_lt"}
			} else if alEqual(name, "<=") {
				return []any{2, "rt_b_le", "rt_clo_le"}
			} else {
				return nil
			}
		case 61:
			if alEqual(name, "=") {
				return []any{2, "rt_b_num_eq", "rt_clo_num_eq"}
			} else {
				return nil
			}
		case 62:
			if alEqual(name, ">") {
				return []any{2, "rt_b_gt", "rt_clo_gt"}
			} else if alEqual(name, ">=") {
				return []any{2, "rt_b_ge", "rt_clo_ge"}
			} else {
				return nil
			}
		case 95:
			return xaBuiltinInfoUnder(name)
		case 97:
			return xaBuiltinInfoA(name)
		case 98:
			return xaBuiltinInfoB(name)
		case 99:
			return xaBuiltinInfoC(name)
		case 100:
			if alEqual(name, "del") {
				return []any{2, "rt_b_map_del", "rt_clo_map_del"}
			} else {
				return nil
			}
		case 101:
			return xaBuiltinInfoE(name)
		case 102:
			return xaBuiltinInfoF(name)
		case 103:
			if alEqual(name, "get") {
				return []any{2, "rt_b_map_get", "rt_clo_map_get"}
			} else {
				return nil
			}
		case 105:
			return xaBuiltinInfoI(name)
		case 104:
			if alEqual(name, "has") {
				return []any{2, "rt_b_map_has", "rt_clo_map_has"}
			} else if alEqual(name, "hmac-sha256") {
				return []any{2, "rt_b_hmac_sha256", "rt_clo_hmac_sha256"}
			} else {
				return nil
			}
		case 108:
			if alEqual(name, "len") {
				return []any{1, "rt_b_len", "rt_clo_len"}
			} else if alEqual(name, "list") {
				return []any{-1, "rt_b_list", "rt_clo_list"}
			} else if alEqual(name, "length") {
				return []any{1, "rt_b_length", "rt_clo_length"}
			} else {
				return nil
			}
		case 109:
			return xaBuiltinInfoM(name)
		case 110:
			return xaBuiltinInfoN(name)
		case 112:
			return xaBuiltinInfoP(name)
		case 114:
			return xaBuiltinInfoR(name)
		case 115:
			return xaBuiltinInfoS(name)
		case 117:
			return xaBuiltinInfoU(name)
		case 118:
			return xaBuiltinInfoV(name)
		case 119:
			if alEqual(name, "write-file") {
				return []any{2, "rt_b_write_file", "rt_clo_write_file"}
			} else if alEqual(name, "write-stdout") {
				return []any{1, "rt_b_write_stdout", "rt_clo_write_stdout"}
			} else {
				return nil
			}
		case 120:
			if alEqual(name, "xa-jit-call") {
				return []any{3, "rt_b_xa_jit_call", "rt_clo_xa_jit_call"}
			} else if alEqual(name, "xa-jit-sandbox") {
				return []any{-1, "rt_b_xa_jit_sandbox", "rt_clo_xa_jit_sandbox"}
			} else if alEqual(name, "xa-jit-sandbox-stats") {
				return []any{-1, "rt_b_xa_jit_sandbox_stats", "rt_clo_xa_jit_sandbox_stats"}
			} else if alEqual(name, "xa-jit-sandbox-isolated") {
				return []any{-1, "rt_b_xa_jit_sandbox_isolated", "rt_clo_xa_jit_sandbox_isolated"}
			} else if alEqual(name, "xa-write-elf-raw") {
				return []any{2, "rt_b_write_elf_raw", "rt_clo_write_elf_raw"}
			} else if alEqual(name, "xa-try") {
				return []any{1, "rt_b_xa_try", "rt_clo_xa_try"}
			} else {
				return nil
			}
		default:
			return nil
		}
	}
}

// Accepted argument-count range (min . max, max -1 = unbounded) of a builtin. Fixed-arity entries accept exactly
// their table arity; the variadic (-1) entries are listed here from their runtime implementations.
func xaBuiltinArityRange(name any, arity any) any {
	if (arity >= 0) {
		return alCons(arity, arity)
	} else if alEqual(name, "-") {
		return alCons(1, -1)
	} else if alEqual(name, "apply") {
		return alCons(2, -1)
	} else if alEqual(name, "funcall") {
		return alCons(1, -1)
	} else if alEqual(name, "fx-") {
		return alCons(1, 2)
	} else if (alEqual(name, "xa-jit-sandbox") || alEqual(name, "xa-jit-sandbox-stats")) {
		return alCons(6, 6)
	} else if alEqual(name, "xa-jit-sandbox-isolated") {
		return alCons(6, 7)
	} else {
		return alCons(0, -1)
	}
}

// Formats and raises a compile-time arity mismatch error from an `(min . max)` range and actual count.
func xaArityError(name any, rng any, argc any) any {
	panic(alCat("Arity mismatch: ", alCat(name, alCat(" expects ", alCat(func() any {
	if alEqual(alHead(rng), alTail(rng)) {
		return alCat(alStr(alHead(rng)), func() any { if alEqual(alHead(rng), 1) { return " argument" }; return " arguments" }())
	} else if (alTail(rng) < 0) {
		return alCat("at least ", alCat(alStr(alHead(rng)), func() any { if alEqual(alHead(rng), 1) { return " argument" }; return " arguments" }()))
	} else {
		return alCat(alStr(alHead(rng)), alCat(" to ", alCat(alStr(alTail(rng)), " arguments")))
	}
}(), alCat(", got ", alStr(argc)))))))
}

// Verifies an argument count satisfies an `(min . max)` range (negative max = unbounded), failing on mismatch.
func xaArityCheck(name any, rng any, argc any) any {
	if ((argc >= alHead(rng)) && ((alTail(rng) < 0) || (argc <= alTail(rng)))) {
		return true
	} else {
		return xaArityError(name, rng, argc)
	}
}

// Recognizes container base types eligible for `!T` affine uniqueness ownership and FBIP in-place updates.
func xaTypeFbipBaseP(s any) any {
	return (alEqual(s, "strbuf") ||
		alEqual(s, "vec") ||
		alEqual(s, "map") ||
		alEqual(s, "i64-vec") ||
		alEqual(s, "f64-vec") ||
		alEqual(s, "f32-vec") ||
		alEqual(s, "i32-vec") ||
		alEqual(s, "u8-vec"))
}

// Recognizes the five packed length-indexed vector constructors, whose element type is fixed by the kind
// itself so `(f64-vec N)` takes only the compile-time length.
func xaVecnPackedKindP(s any) any {
	return (alEqual(s, "f64-vec") ||
		alEqual(s, "i64-vec") ||
		alEqual(s, "f32-vec") ||
		alEqual(s, "i32-vec") ||
		alEqual(s, "u8-vec"))
}

// Upper bound on a compile-time vector length index; it keeps `(vec T N)` lengths inside the fixnum range
// every static length computation (index bounds, descriptor strings) assumes.
func xaVecnMaxLen() any {
	return 1048576
}

// Tests whether `n` is a usable compile-time vector length literal (a non-negative fixnum within the budget).
func xaVecnLenOkP(n any) any {
	return (numberp(n) && (f64p(n) == nil) && (n >= 0) && (n <= xaVecnMaxLen()))
}

// Element type term of a packed length-indexed vector kind (`f64`-valued vs `i64`-valued lanes).
func xaVecnPackedElem(kind any) any {
	if (alEqual(kind, "f64-vec") || alEqual(kind, "f32-vec")) {
		return "f64"
	} else {
		return "i64"
	}
}

// Runtime descriptor prefix of a length-indexed vector kind, the locked `xa-norm-type` contract shared with
// the AIR lowering and evaluator guards (`(f64-vec 16)` -> `"f64vn:16"`).
func xaVecnDescPfx(kind any) any {
	if alEqual(kind, "vec") {
		return "vecn:"
	} else if alEqual(kind, "f64-vec") {
		return "f64vn:"
	} else if alEqual(kind, "i64-vec") {
		return "i64vn:"
	} else if alEqual(kind, "f32-vec") {
		return "f32vn:"
	} else if alEqual(kind, "i32-vec") {
		return "i32vn:"
	} else {
		return "u8vn:"
	}
}

// Builds the runtime descriptor string of a length-indexed vector type.
func xaVecnDesc(kind any, n any) any {
	return alCat(xaVecnDescPfx(kind), alStr(n))
}

// Recovers the vector kind of a length-indexed runtime descriptor string, or `nil` for any other type code.
func xaTypVecnKind(tp any) any {
	if ((stringp(tp) == nil) || (alLen(tp) < 6)) {
		return nil
	} else if alEqual(alSub(tp, 0, 5), "vecn:") {
		return "vec"
	} else if alEqual(alSub(tp, 0, 6), "f64vn:") {
		return "f64-vec"
	} else if alEqual(alSub(tp, 0, 6), "i64vn:") {
		return "i64-vec"
	} else if alEqual(alSub(tp, 0, 6), "f32vn:") {
		return "f32-vec"
	} else if alEqual(alSub(tp, 0, 6), "i32vn:") {
		return "i32-vec"
	} else if alEqual(alSub(tp, 0, 5), "u8vn:") {
		return "u8-vec"
	} else {
		return nil
	}
}

// Tests whether a runtime descriptor string is length-indexed.
func xaTypIsVecnP(tp any) any {
	return (!(xaTypVecnKind(tp) == nil))
}

// Parses the declared length out of a length-indexed runtime descriptor string.
func xaTypVecnLen(tp any) any {
	k := xaTypVecnKind(tp)
	if (k == nil) {
		return nil
	} else {
		return xaParseUintStr(alSub(tp, alLen(xaVecnDescPfx(k)), alLen(tp)), 0, 0)
	}
}

// Recognizes the generic-unifier term of a length-indexed vector, `("vn" kind elem N)`.
func xaGtypVnP(tp any) any {
	return (pairp(tp) && alEqual(alHead(tp), "vn"))
}

// Constructs the generic-unifier term of a length-indexed vector type.
func xaGtypMkVn(kind any, elem any, n any) any {
	return []any{"vn", kind, elem, n}
}

// Constructs a length-indexed vector term keeping the `'inf` marker of an INFERRED length (a `*-make`
// call), which constant-index bounds rejection must not treat as a programmer-declared length.
func xaGtypMkVnK(kind any, elem any, n any, inf any) any {
	if (inf == nil) {
		return []any{"vn", kind, elem, n}
	} else {
		return []any{"vn", kind, elem, n, inf}
	}
}

// Tests whether a length-indexed vector term's length was inferred from a constructor rather than declared.
func xaGtypVnInferredP(tp any) any {
	return (!(xaNthSafe(4, tp) == nil))
}

// Predicate testing whether a type symbol or string carries the `!` uniqueness-ownership prefix.
func xaTypeIsUniqueP(typ any) any {
	if (symbolp(typ) || stringp(typ)) {
		s := func() any { if stringp(typ) { return typ }; return alStr(typ) }()
		return ((alLen(s) > 0) && alEqual(alAt(s, 0), 33))
	} else if (pairp(typ) && symbolp(alHead(typ))) {
		s := alStr(alHead(typ))
		return ((alLen(s) > 0) && alEqual(alAt(s, 0), 33))
	} else {
		return nil
	}
}

// Recognizes a length-indexed vector type expression (`(vec T N)`, `(!vec T N)`, `(f64-vec N)`, `(!u8-vec N)`),
// returning `(kind elem-raw raw-N)` with the length argument still unvalidated, else `nil`.
func xaVecnParse(typ any) any {
	if ((pairp(typ) == nil) || (symbolp(alHead(typ)) == nil) || (xaProperListP(typ) == nil)) {
		return nil
	} else {
		raw := stringDowncase(alStr(alHead(typ)))
		kind := func() any { if ((alLen(raw) > 1) && alEqual(alAt(raw, 0), 33)) { return alSub(raw, 1, alLen(raw)) }; return raw }()
		args := alTail(typ)
		argc := xaListLen(args)
		if (alEqual(kind, "vec") && alEqual(argc, 2) && alTruthy(xaVecnIntLitP(nth(1, args)))) {
			return []any{kind, nth(0, args), nth(1, args)}
		} else if (alTruthy(xaVecnPackedKindP(kind)) && alEqual(argc, 1) && alTruthy(xaVecnIntLitP(nth(0, args)))) {
			return []any{kind, nil, nth(0, args)}
		} else {
			return nil
		}
	}
}

// Tests whether a type argument is an integer literal, the only shape that turns `(vec T x)` into a
// length-indexed vector instead of the historical wrong-arity diagnostic.
func xaVecnIntLitP(n any) any {
	return (numberp(n) && (f64p(n) == nil))
}

// Validates the length argument of a parsed length-indexed vector type, raising a compile-time error for a
// negative or over-budget `N`.
func xaVecnCheckLen(pr any, typ any) any {
	n := nth(2, pr)
	if alTruthy(xaVecnLenOkP(n)) {
		return n
	} else {
		panic(alCat("Type error: ", alCat(nth(0, pr), alCat(" length must be a non-negative integer literal <= 1048576, got ", alStr(nth(2, pr))))))
	}
}

// Strips the `!` prefix and enforces that only FBIP-capable container types carry uniqueness annotations.
func xaTypeUniqueBase(typ any) any {
	if (symbolp(typ) || stringp(typ)) {
		s := func() any { if stringp(typ) { return typ }; return alStr(typ) }()
		base := func() any { if (alLen(s) > 1) { return stringDowncase(alSub(s, 1, alLen(s))) }; return "" }()
		if alTruthy(xaTypeFbipBaseP(base)) {
			return base
		} else {
			panic("Uniqueness annotation ! only supported on vec/map/i64-vec/f64-vec/f32-vec/i32-vec/u8-vec")
		}
	} else if (pairp(typ) && symbolp(alHead(typ))) {
		if (xaProperListP(typ) == nil) {
			panic(alCat("Type error: invalid unique parameterized type ", alStr(typ)))
		} else {
			s := alStr(alHead(typ))
			base := func() any { if (alLen(s) > 1) { return stringDowncase(alSub(s, 1, alLen(s))) }; return "" }()
			argc := xaListLen(alTail(typ))
			if alEqual(base, "vec") {
				if alEqual(argc, 1) {
					return "vec"
				} else if (alEqual(argc, 2) && (!(xaVecnParse(typ) == nil))) {
					return "vec"
				} else {
					panic(alCat("Type error: Type !vec expects 1 type argument, got ", alStr(argc)))
				}
			} else if alEqual(base, "map") {
				if alEqual(argc, 2) {
					return "map"
				} else {
					panic(alCat("Type error: Type !map expects 2 type arguments, got ", alStr(argc)))
				}
			} else if (alTruthy(xaVecnPackedKindP(base)) && alEqual(argc, 1) && (!(xaVecnParse(typ) == nil))) {
				return base
			} else {
				panic(alCat("Uniqueness annotation ! parameterized form only supported on (!vec T), (!vec T N), (!map K V) and (!f64-vec N), got ", s))
			}
		}
	} else {
		panic("Uniqueness annotation ! only supported on vec/map/i64-vec/f64-vec/f32-vec/i32-vec/u8-vec")
	}
}

// Recognizes built-in parameterized type constructors (`vec`, `list`, `pvec`, `map`, `pair`, `values`, `fn`, `struct`, `?`, `tuple`, `future`, `pid`, `or`).
func xaBuiltinTypeCtorP(s any) any {
	return (alEqual(s, "vec") ||
		alEqual(s, "list") ||
		alEqual(s, "pvec") ||
		alEqual(s, "map") ||
		alEqual(s, "pair") ||
		alEqual(s, "values") ||
		alEqual(s, "fn") ||
		alEqual(s, "struct") ||
		alEqual(s, "?") ||
		alEqual(s, "tuple") ||
		alEqual(s, "future") ||
		alEqual(s, "pid") ||
		alEqual(s, "or"))
}

// Recognizes the Wave-T11 numeric type names `num` / `number`. They are ordinary built-in types that any
// declaration may still shadow (a pre-existing `(trait (Num a) ...)` or `(type num i64)` keeps working), so
// they stay out of the reserved-name list and are recognized as atomic type arguments here instead.
func xaNumericTypeNameP(s any) any {
	return (alEqual(s, "num") || alEqual(s, "number"))
}

// Recognizes reserved built-in type names so generic declarations reject them as type parameter names.
func xaBuiltinTypeNameP(s any) any {
	return xaStrIn(
		s,
		"any",
		"t",
		"nil",
		"_",
		"i64",
		"int",
		"fixnum",
		"f64",
		"float",
		"bool",
		"boolean",
		"str",
		"string",
		"sym",
		"symbol",
		"slice",
		"strbuf",
		"f64-vec",
		"i64-vec",
		"f32-vec",
		"i32-vec",
		"u8-vec",
		"vec",
		"vector",
		"pvec",
		"map",
		"pid",
		"pair",
		"list",
		"fn",
		"function",
		"values",
		"struct",
		"data",
		"type",
		"module",
		"import",
		"?",
		"tuple",
		"future",
		"or",
	)
}

// True for the two Wave-T11 numeric-tower spellings. They name the `num` primitive in every signature, but a
// user program may still declare a `Num` struct, ADT, alias or trait that shadows them, so they are kept out
// of `xa-builtin-type-name-p`, which is what guards declaration names.
func xaNumPrimNameP(s any) any {
	return (alEqual(s, "num") || alEqual(s, "number"))
}

// True for every name a type annotation resolves to a primitive: the builtin type names plus `num` and
// `number`. This is the predicate a type-parameter name is rejected against, so `(trait (Ord num) ...)`,
// `(def (pick (num Ord)) ...)` and `(impl ((num Show)) ...)` are refused exactly as `alien-eval` and
// `alien-verify` refuse them.
func xaPrimTypeNameP(s any) any {
	return alOr(xaBuiltinTypeNameP(s), func() any { return xaNumPrimNameP(s) })
}

// True when the program declares a struct, ADT or type alias named `s`. The normalizer is handed two shapes
// of declaration table: the `__typ_decl:` map macro expansion builds, and the `struct:` / `data:` /
// ` ?typmeta:` keys of the struct-type table the later passes carry. Only `num` and `number` ever need this
// question asked, so both shapes are consulted rather than threading a flag through every caller.
func xaTdeclAnyP(s any, stbl any) any {
	return ((!(stbl == nil)) &&
		((!(xaAvlGet(alCat("__typ_decl:", s), stbl) == nil)) ||
			(!(xaSbGetVal(alCat(" ?typmeta:", s), stbl) == nil)) ||
			(!(xaSbHasP(alCat("data:", s), stbl) == nil)) ||
			(!(xaSbHasP(alCat("struct:", s), stbl) == nil))))
}

// True when `s` names a primitive *here*: as `xa-prim-type-name-p`, except that a `num` or `number` the
// program declares a struct, ADT or alias for resolves to that declaration instead. Recognition sites ask
// this one so a user `(struct Num (v i64))` shadows the primitive cleanly.
func xaPrimTypeNameInP(s any, stbl any, isstypes any) any {
	return alOr(
		xaBuiltinTypeNameP(s),
		func() any {
			return alAnd(
				xaNumPrimNameP(s),
				func() any {
					return ((xaLookupTdeclInfo(s, stbl, isstypes) == nil) && (xaTdeclAnyP(s, stbl) == nil))
				},
			)
		},
	)
}

// Tail-recursive scan locating the final `/` in a qualified name to separate module prefix from local name.
func xaSplitModPrefixLoop(s string, i int64, last int64) XaCompAnaStrPair {
	if (i >= alLen(s)) {
		if (last < 0) {
			return alCons("", s)
		} else {
			return alCons(alSub(s, 0, (last + 1)), alSub(s, (last + 1), alLen(s)))
		}
	} else {
		return xaSplitModPrefixLoop(
			s,
			(i + 1),
			func() any { if alEqual(alAt(s, i), 47) { return i }; return last }(),
		)
	}
}

// Splits a qualified name into `(mod-prefix-with-slash . base-name)` so generated helpers preserve module scope.
func xaSplitModPrefix(s string) XaCompAnaStrPair {
	return xaSplitModPrefixLoop(s, 0, -1)
}

// Builds an AVL membership set from a list of strings for O(log n) type-parameter and name lookups.
func xaStrListToAvl(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaStrListToAvl(alTail(xs), xaAvlPut(alHead(xs), true, acc))
	}
}

// Tail-recursively checks that a list is nil-terminated (rejecting improper dotted lists).
func xaProperListP(xs any) any {
	if (xs == nil) {
		return true
	} else if pairp(xs) {
		return xaProperListP(alTail(xs))
	} else {
		return nil
	}
}

// Validates generic type parameters on `struct`/`data` headers, rejecting non-symbols, `!`, `/`, builtins, and dups.
func xaParseTparamsLoop(ps any, nstr any, seen any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		p := alHead(ps)
		if (symbolp(p) == nil) {
			panic(alCat("Type error: invalid type parameter ", alCat(alStr(p), alCat(" in ", nstr))))
		} else {
			raw := alStr(p)
			low := stringDowncase(raw)
			if (alEqual(alLen(raw), 0) ||
				alEqual(alAt(raw, 0), 33) ||
				(stringFind(raw, "/", 0) >= 0) ||
				alTruthy(xaPrimTypeNameP(low))) {
				panic(alCat("Type error: invalid type parameter ", alCat(raw, alCat(" in ", nstr))))
			} else if (!(xaSbHasP(low, seen) == nil)) {
				panic(alCat("Type error: duplicate type parameter ", alCat(low, alCat(" in ", nstr))))
			} else {
				return xaParseTparamsLoop(alTail(ps), nstr, xaAvlPut(low, true, seen), alCons(low, acc))
			}
		}
	}
}

// Validates the parameters of a `struct`/`data`/`type` header in declaration order, accepting generic type
// parameters and `!e` effect parameters (kept with their `!` prefix) while rejecting `/`-qualified names,
// builtin type names, concrete capabilities such as `!io` as binders, and duplicates in either namespace.
func xaParseTparamsOrdLoop(ps any, nstr any, seen_tp any, seen_eff any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		p := alHead(ps)
		if (symbolp(p) == nil) {
			panic(alCat("Type error: invalid type parameter ", alCat(alStr(p), alCat(" in ", nstr))))
		} else {
			raw := alStr(p)
			low := stringDowncase(raw)
			if (alEqual(alLen(raw), 0) || (stringFind(raw, "/", 0) >= 0)) {
				panic(alCat("Type error: invalid type parameter ", alCat(raw, alCat(" in ", nstr))))
			} else if alEqual(alAt(raw, 0), 33) {
				ename := func() any { if (alLen(low) > 1) { return alSub(low, 1, alLen(low)) }; return "" }()
				if (alEqual(alLen(ename), 0) ||
					alEqual(ename, "pure") ||
					alEqual(ename, "unique") ||
					alTruthy(xaCapNameValidP(ename)) ||
					alTruthy(xaTypeFbipBaseP(ename))) {
					panic(alCat("Type error: invalid effect parameter ", alCat(raw, alCat(" in ", nstr))))
				} else if (!(xaSbHasP(ename, seen_eff) == nil)) {
					panic(alCat("Type error: duplicate effect parameter ", alCat(raw, alCat(" in ", nstr))))
				} else {
					return xaParseTparamsOrdLoop(
						alTail(ps),
						nstr,
						seen_tp,
						xaAvlPut(ename, true, seen_eff),
						alCons(low, acc),
					)
				}
			} else if alTruthy(xaPrimTypeNameP(low)) {
				panic(alCat("Type error: invalid type parameter ", alCat(raw, alCat(" in ", nstr))))
			} else if (!(xaSbHasP(low, seen_tp) == nil)) {
				panic(alCat("Type error: duplicate type parameter ", alCat(low, alCat(" in ", nstr))))
			} else {
				return xaParseTparamsOrdLoop(
					alTail(ps),
					nstr,
					xaAvlPut(low, true, seen_tp),
					seen_eff,
					alCons(low, acc),
				)
			}
		}
	}
}

// Keeps only the generic type parameters of an ordered header parameter list.
func xaHdrTparamsOnly(ps any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else if alEqual(alAt(alHead(ps), 0), 33) {
		return xaHdrTparamsOnly(alTail(ps), acc)
	} else {
		return xaHdrTparamsOnly(alTail(ps), alCons(alHead(ps), acc))
	}
}

// Keeps only the effect parameters of an ordered header parameter list, without their `!` prefix.
func xaHdrEffparamsOnly(ps any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else if alEqual(alAt(alHead(ps), 0), 33) {
		return xaHdrEffparamsOnly(alTail(ps), alCons(alSub(alHead(ps), 1, alLen(alHead(ps))), acc))
	} else {
		return xaHdrEffparamsOnly(alTail(ps), acc)
	}
}

// Parses a plain or generic `(Name T1 ... !e ...)` type header into
// `(name arity ordered-params effparams)`; `ordered-params` keeps declaration order with effect parameters
// marked by their `!` prefix, so arity checks and positional type-argument binding stay uniform.
func xaParseTypeHdr(hdr any, errpfx any) any {
	if symbolp(hdr) {
		return []any{stringDowncase(alStr(hdr)), 0, nil, nil}
	} else if (pairp(hdr) && alTruthy(xaProperListP(hdr)) && symbolp(alHead(hdr))) {
		nstr := stringDowncase(alStr(alHead(hdr)))
		if (pairp(alTail(hdr)) == nil) {
			panic(alCat("Type error: generic ", alCat(nstr, " expects at least 1 type parameter")))
		} else {
			tps := xaParseTparamsOrdLoop(alTail(hdr), nstr, nil, nil, nil)
			return []any{nstr, xaListLen(tps), tps, xaHdrEffparamsOnly(tps, nil)}
		}
	} else {
		panic(alCat(errpfx, ": expected type name"))
	}
}

// Tests whether a `(a Trait1 Trait2)` constraint list names only plain trait symbols.
func xaTrCnamesOkP(xs any) any {
	if (xs == nil) {
		return true
	} else if (pairp(xs) == nil) {
		return nil
	} else if (symbolp(alHead(xs)) && ((alHead(xs) == nil) == nil) && (xaSymBangP(alHead(xs)) == nil)) {
		return xaTrCnamesOkP(alTail(xs))
	} else {
		return nil
	}
}

// Unwraps a trait-constrained header parameter `(a Ord)` to its bare type-parameter symbol so every
// existing header consumer keeps seeing a plain parameter list; plain parameters pass through.
func xaTrHdrParamSym(p any, nstr any) any {
	if (pairp(p) == nil) {
		return p
	} else if (alTruthy(xaProperListP(p)) &&
		symbolp(alHead(p)) &&
		((alHead(p) == nil) == nil) &&
		(xaSymBangP(alHead(p)) == nil) &&
		pairp(alTail(p)) &&
		alTruthy(xaTrCnamesOkP(alTail(p)))) {
		return alHead(p)
	} else {
		panic(alCat("Type error: invalid type parameter ", alCat(formatSexp(p), alCat(" in ", nstr))))
	}
}

// Validates generic type parameters and `!e` effect parameters on a `def`/`defun` header, separating them into `(tparams effparams)`.
func xaParseFnTparamsLoop(ps any, nstr any, seen_tp any, seen_eff any, tp_acc any, eff_acc any) any {
	if (ps == nil) {
		return []any{reverse(tp_acc), reverse(eff_acc)}
	} else {
		p := xaTrHdrParamSym(alHead(ps), nstr)
		if (symbolp(p) == nil) {
			panic(alCat("Type error: invalid type parameter ", alCat(alStr(p), alCat(" in ", nstr))))
		} else {
			raw := alStr(p)
			low := stringDowncase(raw)
			if (alEqual(alLen(raw), 0) || (stringFind(raw, "/", 0) >= 0)) {
				panic(alCat("Type error: invalid type parameter ", alCat(raw, alCat(" in ", nstr))))
			} else if alEqual(alAt(raw, 0), 33) {
				ename := func() any { if (alLen(low) > 1) { return alSub(low, 1, alLen(low)) }; return "" }()
				if (alEqual(alLen(ename), 0) ||
					alEqual(ename, "pure") ||
					alEqual(ename, "unique") ||
					alTruthy(xaCapNameValidP(ename)) ||
					alTruthy(xaTypeFbipBaseP(ename))) {
					panic(alCat("Type error: invalid effect parameter ", alCat(raw, alCat(" in ", nstr))))
				} else if (!(xaSbHasP(ename, seen_eff) == nil)) {
					panic(alCat("Type error: duplicate effect parameter ", alCat(raw, alCat(" in ", nstr))))
				} else {
					return xaParseFnTparamsLoop(
						alTail(ps),
						nstr,
						seen_tp,
						xaAvlPut(ename, true, seen_eff),
						tp_acc,
						alCons(ename, eff_acc),
					)
				}
			} else if alTruthy(xaPrimTypeNameP(low)) {
				panic(alCat("Type error: invalid type parameter ", alCat(raw, alCat(" in ", nstr))))
			} else if (!(xaSbHasP(low, seen_tp) == nil)) {
				panic(alCat("Type error: duplicate type parameter ", alCat(low, alCat(" in ", nstr))))
			} else {
				return xaParseFnTparamsLoop(
					alTail(ps),
					nstr,
					xaAvlPut(low, true, seen_tp),
					seen_eff,
					alCons(low, tp_acc),
					eff_acc,
				)
			}
		}
	}
}

// Parses a plain or generic `(Name T1 ... !e ...)` function header into `(name ntparams tparams effparams)`.
func xaParseFnHdr(hdr any, errpfx any) any {
	if symbolp(hdr) {
		return []any{stringDowncase(alStr(hdr)), 0, nil, nil}
	} else if (pairp(hdr) && alTruthy(xaProperListP(hdr)) && symbolp(alHead(hdr))) {
		nstr := stringDowncase(alStr(alHead(hdr)))
		if (pairp(alTail(hdr)) == nil) {
			panic(alCat("Type error: generic ", alCat(nstr, " expects at least 1 type parameter")))
		} else {
			res := xaParseFnTparamsLoop(alTail(hdr), nstr, nil, nil, nil, nil)
			tps := nth(0, res)
			eps := nth(1, res)
			return []any{nstr, xaListLen(tps), tps, eps}
		}
	} else {
		panic(alCat(errpfx, ": expected function name"))
	}
}

// Checks whether every element of an effect-spec list `(!c1 !e1 ...)` is a syntactically valid capability or effect var.
func xaFnEffListSyntaxP(xs any) any {
	if (xs == nil) {
		return true
	} else if (pairp(xs) == nil) {
		return nil
	} else if symbolp(alHead(xs)) {
		raw := alStr(alHead(xs))
		low := func() any { if (alLen(raw) > 1) { return stringDowncase(alSub(raw, 1, alLen(raw))) }; return "" }()
		if ((alLen(raw) > 1) &&
			alEqual(alAt(raw, 0), 33) &&
			(stringFind(raw, "/", 0) < 0) &&
			(!(alEqual(low, "pure"))) &&
			(alTruthy(xaCapNameValidP(low)) || (xaTypeFbipBaseP(low) == nil))) {
			return xaFnEffListSyntaxP(alTail(xs))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Classifies a bare `!x` symbol appearing in type position: `'cap` for a concrete capability or `!pure`,
// the lowercase variable name for an effect variable, and `nil` for a uniqueness annotation (`!vec`,
// `!map`, `!f64-vec`, ...) or anything that is not an effect token at all.
func xaEffTokenName(x any) any {
	if (symbolp(x) == nil) {
		return nil
	} else {
		raw := alStr(x)
		if ((alLen(raw) < 2) || (alEqual(alAt(raw, 0), 33) == nil) || (stringFind(raw, "/", 0) >= 0)) {
			return nil
		} else {
			low := stringDowncase(alSub(raw, 1, alLen(raw)))
			if alEqual(low, "pure") {
				return alSym("cap")
			} else if alTruthy(xaCapNameValidP(low)) {
				return alSym("cap")
			} else if alTruthy(xaTypeFbipBaseP(low)) {
				return nil
			} else {
				return low
			}
		}
	}
}

// Predicate testing syntactic validity of a `(fn (A ...) R eff)` effect argument (`()`, `!pure`, `!cap`, `!e`, or `(!c ...)`).
func xaFnEffSyntaxP(eff any) any {
	if (eff == nil) {
		return true
	} else if symbolp(eff) {
		raw := alStr(eff)
		low := func() any { if (alLen(raw) > 1) { return stringDowncase(alSub(raw, 1, alLen(raw))) }; return "" }()
		return alAnd(
			(alLen(raw) > 1),
			func() any {
				return alAnd(
					alEqual(alAt(raw, 0), 33),
					func() any {
						return alAnd(
							(stringFind(raw, "/", 0) < 0),
							func() any {
								return alOr(
									alEqual(low, "pure"),
									func() any {
										return alOr(xaCapNameValidP(low), func() any { return (xaTypeFbipBaseP(low) == nil) })
									},
								)
							},
						)
					},
				)
			},
		)
	} else if (pairp(eff) && alTruthy(xaProperListP(eff))) {
		return xaFnEffListSyntaxP(eff)
	} else {
		return nil
	}
}

// Parses a non-empty list of `!cap`/`!e` items inside `(fn (A ...) R (!c ...))` into `("eff" mask evars)`.
func xaParseFnTypeEffList(xs any, effset any, checkScope any, mask any, seen any, evs any) any {
	if (xs == nil) {
		return []any{"eff", mask, reverse(evs)}
	} else {
		it := alHead(xs)
		if (symbolp(it) == nil) {
			panic(alCat("Type error: invalid fn effect specifier ", alStr(it)))
		} else {
			raw := alStr(it)
			if ((alLen(raw) < 2) || (!(alEqual(alAt(raw, 0), 33))) || (stringFind(raw, "/", 0) >= 0)) {
				panic(alCat("Type error: invalid fn effect specifier ", raw))
			} else {
				low := stringDowncase(alSub(raw, 1, alLen(raw)))
				if alEqual(low, "pure") {
					panic("Type error: !pure cannot be combined inside an effect list")
				} else if alTruthy(xaCapNameValidP(low)) {
					return xaParseFnTypeEffList(alTail(xs), effset, checkScope, (mask | xaCapOneMask(low)), seen, evs)
				} else if alTruthy(xaTypeFbipBaseP(low)) {
					panic(alCat("Type error: invalid fn effect specifier ", raw))
				} else if (alTruthy(checkScope) && ((effset == nil) || (xaSbHasP(low, effset) == nil))) {
					panic(alCat("Capability error: undeclared effect variable ", raw))
				} else if alTruthy(xaSbHasP(low, seen)) {
					return xaParseFnTypeEffList(alTail(xs), effset, checkScope, mask, seen, evs)
				} else {
					return xaParseFnTypeEffList(
						alTail(xs),
						effset,
						checkScope,
						mask,
						xaAvlPut(low, true, seen),
						alCons(low, evs),
					)
				}
			}
		}
	}
}

// Parses and validates the optional 3rd effect argument of `(fn (A ...) R eff)` into `("eff" mask evars)`.
func xaParseFnTypeEff(eff any, effset any, checkScope any) any {
	if (eff == nil) {
		return []any{"eff", 0, nil}
	} else if symbolp(eff) {
		raw := alStr(eff)
		if ((alLen(raw) < 2) || (!(alEqual(alAt(raw, 0), 33))) || (stringFind(raw, "/", 0) >= 0)) {
			panic(alCat("Type error: invalid fn effect specifier ", raw))
		} else {
			low := stringDowncase(alSub(raw, 1, alLen(raw)))
			if alEqual(low, "pure") {
				return []any{"eff", 0, nil}
			} else if alTruthy(xaCapNameValidP(low)) {
				return []any{"eff", xaCapOneMask(low), nil}
			} else if alTruthy(xaTypeFbipBaseP(low)) {
				panic(alCat("Type error: invalid fn effect specifier ", raw))
			} else if (alTruthy(checkScope) && ((effset == nil) || (xaSbHasP(low, effset) == nil))) {
				panic(alCat("Capability error: undeclared effect variable ", raw))
			} else {
				return []any{"eff", 0, []any{low}}
			}
		}
	} else if (pairp(eff) && alTruthy(xaProperListP(eff))) {
		return xaParseFnTypeEffList(eff, effset, checkScope, 0, nil, nil)
	} else {
		panic(alCat("Type error: invalid fn effect specifier ", alStr(eff)))
	}
}

// Queries declared type existence and generic arity from either the typechecker's `stypes` or macro AVL table.
func xaLookupTdeclInfo(nm any, stbl any, isstypes any) any {
	if (stbl == nil) {
		return nil
	} else if alTruthy(isstypes) {
		tm := xaSbGetVal(alCat(" ?typmeta:", nm), stbl)
		if (!(tm == nil)) {
			return []any{true, alHead(tm)}
		} else if alTruthy(xaSbHasP(alCat("data:", nm), stbl)) {
			return []any{true, 0}
		} else if alTruthy(xaSbHasP(alCat("struct:", nm), stbl)) {
			return []any{true, 0}
		} else {
			return nil
		}
	} else {
		th := xaAvlGet(alCat("__typ_decl:", nm), stbl)
		if ((th == nil) == nil) {
			return []any{true, nth(1, alTail(th))}
		} else {
			return nil
		}
	}
}

// Non-nil members of a closed union's member list, in order. A `nil` member spells nullability, so
// `(or nil T ...)` is exactly `(? (or T ...))`; only the other members are type arguments.
func xaOrNonnilArgs(xs any, acc any) any {
	if (pairp(xs) == nil) {
		return reverse(acc)
	} else if (alHead(xs) == nil) {
		return xaOrNonnilArgs(alTail(xs), acc)
	} else {
		return xaOrNonnilArgs(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Maps every `nil` member of a closed union's member list to the `"nil"` type the canonicalizer hoists into
// the surrounding `(? ...)`, so a raw `(or nil T)` infers as `(? T)` instead of being poisoned to `any`.
func xaOrNilMembersAsType(xs any, acc any) any {
	if (pairp(xs) == nil) {
		return reverse(acc)
	} else if (alHead(xs) == nil) {
		return xaOrNilMembersAsType(alTail(xs), alCons("nil", acc))
	} else {
		return xaOrNilMembersAsType(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Checks whether a name appears in the module-wide set of declared generic type parameter names.
func xaAllTparamsHasP(low any, stbl any, isstypes any) any {
	if (stbl == nil) {
		return nil
	} else if alTruthy(isstypes) {
		hit := xaSbGet(" ?all_tparams", stbl)
		if (hit == nil) {
			return nil
		} else {
			return (!(xaSbHasP(low, alTail(hit)) == nil))
		}
	} else {
		hit := xaAvlGet("__all_tparams", stbl)
		if (hit == nil) {
			return nil
		} else {
			return (!(xaSbHasP(low, alTail(hit)) == nil))
		}
	}
}

// Pushes type arguments onto an explicit validation worklist tagged with `intarg` context.
func xaPushTargsTag(xs any, tag any, stk any) any {
	if (xs == nil) {
		return stk
	} else {
		return xaPushTargsTag(alTail(xs), tag, alCons(alCons(alHead(xs), tag), stk))
	}
}

// Explicit-stack walk checking whether an expression contains an unquoted reference to `result`.
func xaRetMentionsResultLoop(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		expr := alHead(stk)
		rem := alTail(stk)
		if symbolp(expr) {
			if alEqual(stringDowncase(alStr(expr)), "result") {
				return true
			} else {
				return xaRetMentionsResultLoop(rem)
			}
		} else if pairp(expr) {
			hd := alHead(expr)
			if (symbolp(hd) &&
				(alEqual(stringDowncase(alStr(hd)), "quote") || alEqual(alStr(hd), "__xa_vec_lit"))) {
				return xaRetMentionsResultLoop(rem)
			} else {
				return xaRetMentionsResultLoop(alCons(alHead(expr), alCons(alTail(expr), rem)))
			}
		} else {
			return xaRetMentionsResultLoop(rem)
		}
	}
}

// Detects whether a return-annotation subform mentions `result`, distinguishing refinement predicates from type args.
func xaRetMentionsResultP(expr any) any {
	return xaRetMentionsResultLoop([]any{expr})
}

// Recognizes the list spelling of an effect type argument, `(!io !actors)`, so an effect-parameterized struct,
// ADT or alias takes several effects where a bare `!io` token supplies one; `(!vec i64)` stays a uniqueness
// annotation because its head is an FBIP base, not a capability or effect variable.
func xaEffListTargP(expr any) any {
	return alAnd(
		pairp(expr),
		func() any {
			return alAnd(
				xaProperListP(expr),
				func() any {
					return alAnd(symbolp(alHead(expr)), func() any { return xaFnEffListSyntaxP(expr) })
				},
			)
		},
	)
}

// Explicit-stack predicate verifying syntactic well-formedness and arity of a gradual/generic type expression.
func xaIsTypeExprLoop(stk any, stbl any, isstypes any, tpset any, allow_alltp any, strict any) any {
	if (stk == nil) {
		return true
	} else {
		expr := alHead(alHead(stk))
		intarg := alTail(alHead(stk))
		rem := alTail(stk)
		if symbolp(expr) {
			s := stringDowncase(alStr(expr))
			if ((alLen(s) > 1) && alEqual(alAt(s, 0), 33)) {
				if (!(xaEffTokenName(expr) == nil)) {
					return xaIsTypeExprLoop(rem, stbl, isstypes, tpset, allow_alltp, strict)
				} else if ((intarg == nil) && alTruthy(xaTypeFbipBaseP(alSub(s, 1, alLen(s))))) {
					return xaIsTypeExprLoop(rem, stbl, isstypes, tpset, allow_alltp, strict)
				} else {
					return nil
				}
			} else if alTruthy(xaPrimTypeNameInP(s, stbl, isstypes)) {
				if (alEqual(s, "values") ||
					alEqual(s, "struct") ||
					alEqual(s, "data") ||
					alEqual(s, "type") ||
					alEqual(s, "module") ||
					alEqual(s, "import") ||
					alEqual(s, "t") ||
					alEqual(s, "nil") ||
					alEqual(s, "_") ||
					alEqual(s, "?") ||
					alEqual(s, "or") ||
					alEqual(s, "tuple")) {
					return nil
				} else {
					return xaIsTypeExprLoop(rem, stbl, isstypes, tpset, allow_alltp, strict)
				}
			} else if ((!(tpset == nil)) && (!(xaSbHasP(s, tpset) == nil))) {
				return xaIsTypeExprLoop(rem, stbl, isstypes, tpset, allow_alltp, strict)
			} else if (alTruthy(allow_alltp) && alTruthy(xaAllTparamsHasP(s, stbl, isstypes))) {
				return xaIsTypeExprLoop(rem, stbl, isstypes, tpset, allow_alltp, strict)
			} else {
				td := xaLookupTdeclInfo(s, stbl, isstypes)
				if (td == nil) {
					if (alTruthy(strict) || alTruthy(intarg)) {
						return nil
					} else {
						return xaIsTypeExprLoop(rem, stbl, isstypes, tpset, allow_alltp, strict)
					}
				} else if (nth(1, td) > 0) {
					return nil
				} else {
					return xaIsTypeExprLoop(rem, stbl, isstypes, tpset, allow_alltp, strict)
				}
			}
		} else if (pairp(expr) && alTruthy(xaProperListP(expr)) && symbolp(alHead(expr))) {
			s := stringDowncase(alStr(alHead(expr)))
			args := alTail(expr)
			argc := xaListLen(args)
			td := xaLookupTdeclInfo(s, stbl, isstypes)
			if ((!(intarg == nil)) && alTruthy(xaEffListTargP(expr))) {
				return xaIsTypeExprLoop(rem, stbl, isstypes, tpset, allow_alltp, strict)
			} else if ((!(td == nil)) && (nth(1, td) > 0)) {
				if alEqual(nth(1, td), argc) {
					return xaIsTypeExprLoop(
						xaPushTargsTag(reverse(args), true, rem),
						stbl,
						isstypes,
						tpset,
						allow_alltp,
						strict,
					)
				} else {
					return nil
				}
			} else if (!(xaVecnParse(expr) == nil)) {
				pr := xaVecnParse(expr)
				if (xaVecnLenOkP(nth(2, pr)) == nil) {
					return nil
				} else if (alEqual(alAt(s, 0), 33) && (!(intarg == nil))) {
					return nil
				} else if alEqual(nth(0, pr), "vec") {
					return xaIsTypeExprLoop(
						alCons(alCons(nth(1, pr), true), rem),
						stbl,
						isstypes,
						tpset,
						allow_alltp,
						strict,
					)
				} else {
					return xaIsTypeExprLoop(rem, stbl, isstypes, tpset, allow_alltp, strict)
				}
			} else if alEqual(s, "!vec") {
				if ((intarg == nil) && alEqual(argc, 1)) {
					return xaIsTypeExprLoop(
						xaPushTargsTag(reverse(args), true, rem),
						stbl,
						isstypes,
						tpset,
						allow_alltp,
						strict,
					)
				} else {
					return nil
				}
			} else if alEqual(s, "!map") {
				if ((intarg == nil) && alEqual(argc, 2)) {
					return xaIsTypeExprLoop(
						xaPushTargsTag(reverse(args), true, rem),
						stbl,
						isstypes,
						tpset,
						allow_alltp,
						strict,
					)
				} else {
					return nil
				}
			} else if alTruthy(xaBuiltinTypeCtorP(s)) {
				if alEqual(s, "struct") {
					if (alEqual(argc, 1) && symbolp(alHead(args))) {
						return xaIsTypeExprLoop(rem, stbl, isstypes, tpset, allow_alltp, strict)
					} else {
						return nil
					}
				} else if (alEqual(s, "vec") ||
					alEqual(s, "list") ||
					alEqual(s, "pvec") ||
					alEqual(s, "?") ||
					alEqual(s, "future") ||
					alEqual(s, "pid")) {
					if alEqual(argc, 1) {
						return xaIsTypeExprLoop(
							xaPushTargsTag(reverse(args), true, rem),
							stbl,
							isstypes,
							tpset,
							allow_alltp,
							strict,
						)
					} else {
						return nil
					}
				} else if alEqual(s, "or") {
					nn := xaOrNonnilArgs(args, nil)
					if ((argc >= 2) && pairp(nn)) {
						return xaIsTypeExprLoop(
							xaPushTargsTag(reverse(nn), true, rem),
							stbl,
							isstypes,
							tpset,
							allow_alltp,
							strict,
						)
					} else {
						return nil
					}
				} else if (alEqual(s, "map") || alEqual(s, "pair")) {
					if alEqual(argc, 2) {
						return xaIsTypeExprLoop(
							xaPushTargsTag(reverse(args), true, rem),
							stbl,
							isstypes,
							tpset,
							allow_alltp,
							strict,
						)
					} else {
						return nil
					}
				} else if (alEqual(s, "values") || alEqual(s, "tuple")) {
					if (argc >= 1) {
						return xaIsTypeExprLoop(
							xaPushTargsTag(reverse(args), true, rem),
							stbl,
							isstypes,
							tpset,
							allow_alltp,
							strict,
						)
					} else {
						return nil
					}
				} else if ((alEqual(argc, 2) || (alEqual(argc, 3) && alTruthy(xaFnEffSyntaxP(nth(2, args))))) &&
					alTruthy(xaProperListP(alHead(args)))) {
					return xaIsTypeExprLoop(
						xaPushTargsTag(reverse(alHead(args)), true, alCons(alCons(nth(1, args), true), rem)),
						stbl,
						isstypes,
						tpset,
						allow_alltp,
						strict,
					)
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
}

// Validates a type expression, leaving a field provisional only in isolated XIF discovery.
func xaNormTypeValidateLoop(stk any, stbl any, isstypes any, tpset any, allow_alltp any) any {
	return xaNormTypeValidateCore(
		stk,
		stbl,
		isstypes,
		tpset,
		allow_alltp,
		((isstypes == nil) && (!(xaAvlGet("__xif_partial_fields", stbl) == nil))),
		nil,
	)
}

// Explicit-stack validation; returns nil if a Phase-1 field refers to any unresolved external type argument. A nested
// `(values ...)` is rejected except in a `(fn (A ...) R)` return slot (tagged `'fnret`); it is only a return type.
func xaNormTypeValidateCore(stk any, stbl any, isstypes any, tpset any, allow_alltp any, partial any, pending any) any {
	if (stk == nil) {
		return (pending == nil)
	} else {
		expr := alHead(alHead(stk))
		intarg := alTail(alHead(stk))
		rem := alTail(stk)
		if ((expr == nil) || alEqual(expr, 0) || alEqual(expr, 1)) {
			if alTruthy(intarg) {
				panic(alCat("Type error: invalid type argument ", alStr(expr)))
			} else {
				return xaNormTypeValidateCore(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
			}
		} else if stringp(expr) {
			if alTruthy(intarg) {
				panic(alCat("Type error: invalid type argument ", expr))
			} else {
				return xaNormTypeValidateCore(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
			}
		} else if symbolp(expr) {
			s := stringDowncase(alStr(expr))
			if ((alLen(s) > 0) && alEqual(alAt(s, 0), 33)) {
				if (!(xaEffTokenName(expr) == nil)) {
					return xaNormTypeValidateCore(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
				} else if alTruthy(intarg) {
					panic("Type error: uniqueness annotation ! is only allowed at top level")
				} else {
					_ub := xaTypeUniqueBase(s)
					return xaNormTypeValidateCore(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
				}
			} else if alTruthy(xaPrimTypeNameInP(s, stbl, isstypes)) {
				if alEqual(s, "?") {
					panic("Type error: Type ? expects 1 type argument, got 0")
				} else if alEqual(s, "or") {
					panic("Type error: Type or expects at least 2 type arguments, got 0")
				} else if alEqual(s, "tuple") {
					panic("Type error: tuple expects at least 1 type argument")
				} else if ((intarg == nil) && alEqual(s, "values")) {
					panic("Type error: invalid type expression values")
				} else if (alEqual(s, "values") ||
					alEqual(s, "struct") ||
					alEqual(s, "data") ||
					alEqual(s, "type") ||
					alEqual(s, "module") ||
					alEqual(s, "import") ||
					alEqual(s, "_")) {
					panic(alCat(func() any { if alTruthy(intarg) { return "Type error: invalid type argument " }; return "Type error: invalid type " }(), s))
				} else if (alTruthy(intarg) && (alEqual(s, "t") || alEqual(s, "nil"))) {
					panic(alCat("Type error: invalid type argument ", s))
				} else {
					return xaNormTypeValidateCore(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
				}
			} else if (((!(tpset == nil)) && (!(xaSbHasP(s, tpset) == nil))) ||
				(alTruthy(allow_alltp) && alTruthy(xaAllTparamsHasP(s, stbl, isstypes)))) {
				return xaNormTypeValidateCore(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
			} else {
				td := xaLookupTdeclInfo(s, stbl, isstypes)
				if ((!(td == nil)) && (nth(1, td) > 0)) {
					panic(alCat("Type error: Type ", alCat(s, alCat(" expects ", alCat(alStr(nth(1, td)), alCat(func() any { if alEqual(nth(1, td), 1) { return " type argument" }; return " type arguments" }(), ", got 0"))))))
				} else if ((td == nil) && alTruthy(intarg) && alTruthy(xaNumericTypeNameP(s))) {
					return xaNormTypeValidateCore(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
				} else if ((td == nil) && alTruthy(intarg)) {
					if alTruthy(partial) {
						return xaNormTypeValidateCore(rem, stbl, isstypes, tpset, allow_alltp, partial, true)
					} else {
						panic(alCat("Type error: unknown type argument ", s))
					}
				} else {
					return xaNormTypeValidateCore(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
				}
			}
		} else if (pairp(expr) && alTruthy(xaProperListP(expr)) && symbolp(alHead(expr))) {
			hs := stringDowncase(alStr(alHead(expr)))
			args := alTail(expr)
			td := xaLookupTdeclInfo(hs, stbl, isstypes)
			got := xaListLen(args)
			if (!(xaVecnParse(expr) == nil)) {
				pr := xaVecnParse(expr)
				_n := xaVecnCheckLen(pr, expr)
				if (alEqual(alAt(hs, 0), 33) && (!(intarg == nil))) {
					panic("Type error: uniqueness annotation ! is only allowed at top level")
				} else if alEqual(nth(0, pr), "vec") {
					return xaNormTypeValidateCore(
						alCons(alCons(nth(1, pr), true), rem),
						stbl,
						isstypes,
						tpset,
						allow_alltp,
						partial,
						pending,
					)
				} else {
					return xaNormTypeValidateCore(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
				}
			} else if ((alLen(hs) > 0) && alEqual(alAt(hs, 0), 33)) {
				if ((!(intarg == nil)) && alTruthy(xaEffListTargP(expr))) {
					return xaNormTypeValidateCore(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
				} else if alTruthy(intarg) {
					panic("Type error: uniqueness annotation ! is only allowed at top level")
				} else {
					_ub := xaTypeUniqueBase(expr)
					return xaNormTypeValidateCore(
						xaPushTargsTag(reverse(args), true, rem),
						stbl,
						isstypes,
						tpset,
						allow_alltp,
						partial,
						pending,
					)
				}
			} else if ((!(td == nil)) && (nth(1, td) > 0)) {
				want := nth(1, td)
				if (!(alEqual(want, got))) {
					panic(alCat("Type error: Type ", alCat(hs, alCat(" expects ", alCat(alStr(want), alCat(func() any { if alEqual(want, 1) { return " type argument, got " }; return " type arguments, got " }(), alStr(got)))))))
				} else {
					return xaNormTypeValidateCore(
						xaPushTargsTag(reverse(args), true, rem),
						stbl,
						isstypes,
						tpset,
						allow_alltp,
						partial,
						pending,
					)
				}
			} else if alTruthy(xaBuiltinTypeCtorP(hs)) {
				if alEqual(hs, "struct") {
					if ((!(alEqual(got, 1))) || (symbolp(alHead(args)) == nil)) {
						panic("Type error: invalid struct type specifier")
					} else {
						return xaNormTypeValidateCore(rem, stbl, isstypes, tpset, allow_alltp, partial, pending)
					}
				} else if (alEqual(hs, "vec") ||
					alEqual(hs, "list") ||
					alEqual(hs, "pvec") ||
					alEqual(hs, "?") ||
					alEqual(hs, "future") ||
					alEqual(hs, "pid")) {
					if (!(alEqual(got, 1))) {
						panic(alCat("Type error: Type ", alCat(hs, alCat(" expects 1 type argument, got ", alStr(got)))))
					} else {
						return xaNormTypeValidateCore(
							xaPushTargsTag(reverse(args), true, rem),
							stbl,
							isstypes,
							tpset,
							allow_alltp,
							partial,
							pending,
						)
					}
				} else if alEqual(hs, "or") {
					nn := xaOrNonnilArgs(args, nil)
					if (got < 2) {
						panic(alCat("Type error: Type or expects at least 2 type arguments, got ", alStr(got)))
					} else if (nn == nil) {
						panic("Type error: union type or cannot contain only nil")
					} else {
						return xaNormTypeValidateCore(
							xaPushTargsTag(reverse(nn), true, rem),
							stbl,
							isstypes,
							tpset,
							allow_alltp,
							partial,
							pending,
						)
					}
				} else if (alEqual(hs, "map") || alEqual(hs, "pair")) {
					if (!(alEqual(got, 2))) {
						panic(alCat("Type error: Type ", alCat(hs, alCat(" expects 2 type arguments, got ", alStr(got)))))
					} else {
						return xaNormTypeValidateCore(
							xaPushTargsTag(reverse(args), true, rem),
							stbl,
							isstypes,
							tpset,
							allow_alltp,
							partial,
							pending,
						)
					}
				} else if alEqual(hs, "values") {
					if (got < 1) {
						panic("Type error: Type values expects at least 1 type argument, got 0")
					} else if (alTruthy(intarg) && (!(alEq(intarg, alSym("fnret"))))) {
						panic(alCat("Type error: (values ...) is only allowed as a return type, got ", formatSexp(expr)))
					} else {
						return xaNormTypeValidateCore(
							xaPushTargsTag(reverse(args), true, rem),
							stbl,
							isstypes,
							tpset,
							allow_alltp,
							partial,
							pending,
						)
					}
				} else if alEqual(hs, "tuple") {
					if (got < 1) {
						panic("Type error: tuple expects at least 1 type argument")
					} else {
						return xaNormTypeValidateCore(
							xaPushTargsTag(reverse(args), true, rem),
							stbl,
							isstypes,
							tpset,
							allow_alltp,
							partial,
							pending,
						)
					}
				} else if alEqual(hs, "fn") {
					if (((!(alEqual(got, 2))) && (!(alEqual(got, 3)))) || (xaProperListP(alHead(args)) == nil)) {
						panic("Type error: invalid fn type specifier")
					} else {
						_eff := func() any { if alEqual(got, 3) { return xaParseFnTypeEff(nth(2, args), nil, nil) }; return nil }()
						return xaNormTypeValidateCore(
							xaPushTargsTag(reverse(alHead(args)), true, alCons(alCons(nth(1, args), alSym("fnret")), rem)),
							stbl,
							isstypes,
							tpset,
							allow_alltp,
							partial,
							pending,
						)
					}
				} else {
					panic(alCat("Type error: invalid type expression ", alStr(expr)))
				}
			} else if (td == nil) {
				if alTruthy(xaPrimTypeNameP(hs)) {
					panic(alCat("Type error: Type ", alCat(hs, alCat(" expects 0 type arguments, got ", alStr(got)))))
				} else if alTruthy(partial) {
					return xaNormTypeValidateCore(
						xaPushTargsTag(reverse(args), true, rem),
						stbl,
						isstypes,
						tpset,
						allow_alltp,
						partial,
						true,
					)
				} else {
					panic(alCat("Type error: unknown parameterized type ", hs))
				}
			} else {
				want := nth(1, td)
				if (!(alEqual(want, got))) {
					panic(alCat("Type error: Type ", alCat(hs, alCat(" expects ", alCat(alStr(want), alCat(func() any { if alEqual(want, 1) { return " type argument, got " }; return " type arguments, got " }(), alStr(got)))))))
				} else {
					return xaNormTypeValidateCore(
						xaPushTargsTag(reverse(args), true, rem),
						stbl,
						isstypes,
						tpset,
						allow_alltp,
						partial,
						pending,
					)
				}
			}
		} else {
			panic(alCat("Type error: invalid type expression ", alStr(expr)))
		}
	}
}

// Validates a surface type expression against declared types and normalizes it to internal gradual-type form.
func xaNormTypeValIn(typ any, stbl any, isstypes any, tpset any, allow_alltp any) any {
	_v := xaNormTypeValidateLoop([]any{alCons(typ, nil)}, stbl, isstypes, tpset, allow_alltp)
	return xaNormTypeIn(typ, stbl, isstypes, tpset, allow_alltp)
}

// Peels one or more `(? ...)` nullable wrappers and normalizes the inner type to its runtime guard code.
func xaNormOptTypeIn(inner any, stbl any, isstypes any, tpset any, allow_alltp any) any {
	if (pairp(inner) &&
		symbolp(alHead(inner)) &&
		alEqual(stringDowncase(alStr(alHead(inner))), "?") &&
		pairp(alTail(inner))) {
		return xaNormOptTypeIn(nth(1, inner), stbl, isstypes, tpset, allow_alltp)
	} else {
		c := xaNormTypeIn(inner, stbl, isstypes, tpset, allow_alltp)
		if (alEqual(c, 0) || alEqual(c, "bool") || alEqual(c, "list")) {
			return c
		} else if alEqual(c, 1) {
			return "opt:i64"
		} else if (stringp(c) && (alLen(c) >= 4) && alEqual(alSub(c, 0, 4), "opt:")) {
			return c
		} else if stringp(c) {
			return alCat("opt:", c)
		} else if (pairp(c) && alEq(alHead(c), alSym("opt"))) {
			return c
		} else if alTruthy(xaNormOrDescP(c)) {
			return alCons(alSym("opt"), c)
		} else {
			return 0
		}
	}
}

// Tests whether a normalized runtime type descriptor is the closed-union form `(or m1 m2 ...)`.
func xaNormOrDescP(c any) any {
	return (pairp(c) && alEq(alHead(c), alSym("or")))
}

// Tests whether a normalized runtime type descriptor carries no runtime information (`any`-like), so a
// union containing it degrades to the unguarded `0` descriptor.
func xaNormOrTrivialP(c any) any {
	return (alEqual(c, 0) || alEqual(c, "any") || alEqual(c, "bool"))
}

// Tail-recursive membership test deduplicating normalized union members by structural equality.
func xaNormDescMemberP(c any, xs any) any {
	if (xs == nil) {
		return nil
	} else if alEqual(alHead(xs), c) {
		return true
	} else {
		return xaNormDescMemberP(c, alTail(xs))
	}
}

// Prepends one normalized member to a union accumulator `(reversed-members . nullable-flag)`, flattening
// nested `(or ...)` / `(opt ...)` descriptors, hoisting `"opt:<inner>"` nullability, and skipping duplicates.
func xaNormOrAdd(c any, acc any) any {
	if alTruthy(xaNormOrDescP(c)) {
		return xaNormOrAddList(alTail(c), acc)
	} else if (pairp(c) && alEq(alHead(c), alSym("opt"))) {
		return xaNormOrAdd(alTail(c), alCons(alHead(acc), true))
	} else if (stringp(c) && alTruthy(xaTypIsOptP(c))) {
		return xaNormOrAdd(xaTypOptInner(c), alCons(alHead(acc), true))
	} else if alTruthy(xaNormDescMemberP(c, alHead(acc))) {
		return acc
	} else {
		return alCons(alCons(c, alHead(acc)), alTail(acc))
	}
}

// Folds a member list into a deduplicated union accumulator.
func xaNormOrAddList(ms any, acc any) any {
	if (ms == nil) {
		return acc
	} else {
		return xaNormOrAddList(alTail(ms), xaNormOrAdd(alHead(ms), acc))
	}
}

// Finalizes normalized union members into a runtime descriptor, keeping the legacy `"opt:<inner>"` string
// form for a single nullable member so existing guard emitters stay unchanged.
func xaNormOrFin(rs any, optp any) any {
	if (rs == nil) {
		return 0
	} else if ((alTail(rs) == nil) && (optp == nil)) {
		return alHead(rs)
	} else if (alTail(rs) == nil) {
		m := alHead(rs)
		if alEqual(m, 1) {
			return "opt:i64"
		} else if stringp(m) {
			return alCat("opt:", m)
		} else {
			return alCons(alSym("opt"), m)
		}
	} else if alTruthy(optp) {
		return alCons(alSym("opt"), alCons(alSym("or"), rs))
	} else {
		return alCons(alSym("or"), rs)
	}
}

// Normalizes `(or T1 T2 ...)` to its runtime descriptor: `0` when any member is trivial (`any`/`bool`),
// otherwise the deduplicated, nullability-hoisted `(or ...)` / `(opt or ...)` descriptor (a `nil` member
// only marks the union nullable).
func xaNormOrMembers(ms any, stbl any, isstypes any, tpset any, allow_alltp any, acc any) any {
	if (ms == nil) {
		return xaNormOrFin(reverse(alHead(acc)), alTail(acc))
	} else if (alHead(ms) == nil) {
		return xaNormOrMembers(alTail(ms), stbl, isstypes, tpset, allow_alltp, alCons(alHead(acc), true))
	} else {
		c := xaNormTypeIn(alHead(ms), stbl, isstypes, tpset, allow_alltp)
		if alTruthy(xaNormOrTrivialP(c)) {
			return 0
		} else {
			return xaNormOrMembers(alTail(ms), stbl, isstypes, tpset, allow_alltp, xaNormOrAdd(c, acc))
		}
	}
}

// Normalizes a closed union type expression's member list to one runtime descriptor.
func xaNormOrTypeIn(ms any, stbl any, isstypes any, tpset any, allow_alltp any) any {
	return xaNormOrMembers(ms, stbl, isstypes, tpset, allow_alltp, alCons(nil, nil))
}

// Normalizes a type annotation to internal representation (`0`=any, `1`=i64, or canonical string), erasing type vars.
func xaNormTypeIn(typ any, stbl any, isstypes any, tpset any, allow_alltp any) any {
	resolved := alOr(
		(stbl == nil),
		func() any {
			return xaNormTypeValidateLoop([]any{alCons(typ, nil)}, stbl, isstypes, tpset, allow_alltp)
		},
	)
	if ((resolved == nil) || (typ == nil)) {
		return 0
	} else if (alEqual(typ, 0) || alEqual(typ, 1)) {
		return typ
	} else if (!(xaVecnParse(typ) == nil)) {
		pr := xaVecnParse(typ)
		return xaVecnDesc(nth(0, pr), xaVecnCheckLen(pr, typ))
	} else if alTruthy(xaTypeIsUniqueP(typ)) {
		return xaTypeUniqueBase(typ)
	} else if stringp(typ) {
		if alEqual(typ, "any") {
			return 0
		} else if (alEqual(typ, "i64") || alEqual(typ, "fixnum")) {
			return 1
		} else if alEqual(typ, "int") {
			return "int"
		} else if (alEqual(typ, "num") || alEqual(typ, "number")) {
			return "num"
		} else {
			return typ
		}
	} else if symbolp(typ) {
		s := stringDowncase(alStr(typ))
		if (((!(tpset == nil)) && (!(xaSbHasP(s, tpset) == nil))) ||
			(alTruthy(allow_alltp) && alTruthy(xaAllTparamsHasP(s, stbl, isstypes)))) {
			return 0
		} else if (alTruthy(xaNumPrimNameP(s)) &&
			((!(xaLookupTdeclInfo(s, stbl, isstypes) == nil)) || alTruthy(xaTdeclAnyP(s, stbl)))) {
			return alCat("struct:", s)
		} else {
			return xaNormSymType(s)
		}
	} else if (pairp(typ) && symbolp(alHead(typ))) {
		hs := stringDowncase(alStr(alHead(typ)))
		td := xaLookupTdeclInfo(hs, stbl, isstypes)
		if ((!(td == nil)) && (nth(1, td) > 0)) {
			return alCat("struct:", hs)
		} else if alEqual(hs, "vec") {
			return "vec"
		} else if alEqual(hs, "list") {
			return "list"
		} else if alEqual(hs, "pvec") {
			return "pvec"
		} else if alEqual(hs, "map") {
			return "map"
		} else if alEqual(hs, "pair") {
			return "pair"
		} else if alEqual(hs, "values") {
			return 0
		} else if alEqual(hs, "fn") {
			return "fn"
		} else if alEqual(hs, "future") {
			return "future"
		} else if alEqual(hs, "pid") {
			return "pid"
		} else if alEqual(hs, "or") {
			return xaNormOrTypeIn(alTail(typ), stbl, isstypes, tpset, allow_alltp)
		} else if alEqual(hs, "tuple") {
			return alCat("tup:", alStr(xaListLen(alTail(typ))))
		} else if alEqual(hs, "?") {
			return xaNormOptTypeIn(nth(1, typ), stbl, isstypes, tpset, allow_alltp)
		} else if (alEqual(hs, "struct") && pairp(alTail(typ)) && symbolp(nth(1, typ))) {
			return alCat("struct:", stringDowncase(alStr(nth(1, typ))))
		} else {
			return alCat("struct:", hs)
		}
	} else {
		return 0
	}
}

// Maps a lowercased atomic type symbol to `0` (`any`), `1` (`i64`), a primitive tag, or `"struct:<name>"`.
func xaNormSymType(s any) any {
	if (alEqual(s, "any") || alEqual(s, "t") || alEqual(s, "nil")) {
		return 0
	} else if (alEqual(s, "i64") || alEqual(s, "fixnum")) {
		return 1
	} else if alEqual(s, "int") {
		return "int"
	} else if (alEqual(s, "num") || alEqual(s, "number")) {
		return "num"
	} else if (alEqual(s, "f64") || alEqual(s, "float")) {
		return "f64"
	} else if (alEqual(s, "bool") || alEqual(s, "boolean")) {
		return "bool"
	} else if (alEqual(s, "str") || alEqual(s, "string")) {
		return "str"
	} else if (alEqual(s, "sym") || alEqual(s, "symbol")) {
		return "sym"
	} else if alEqual(s, "slice") {
		return "slice"
	} else if alEqual(s, "strbuf") {
		return "strbuf"
	} else if (alEqual(s, "f64-vec") ||
		alEqual(s, "i64-vec") ||
		alEqual(s, "f32-vec") ||
		alEqual(s, "i32-vec") ||
		alEqual(s, "u8-vec")) {
		return s
	} else if (alEqual(s, "vec") || alEqual(s, "vector")) {
		return "vec"
	} else if alEqual(s, "pvec") {
		return "pvec"
	} else if alEqual(s, "map") {
		return "map"
	} else if alEqual(s, "pid") {
		return "pid"
	} else if alEqual(s, "pair") {
		return "pair"
	} else if alEqual(s, "list") {
		return "list"
	} else if (alEqual(s, "fn") || alEqual(s, "function")) {
		return "fn"
	} else if alEqual(s, "future") {
		return "future"
	} else {
		return alCat("struct:", s)
	}
}

// Formats an internal gradual-type tag (`0`, `1`, string, or `(or ...)` / `(opt ...)` descriptor) back into a displayable name for error messages.
func xaTypName(typ any) any {
	if alEqual(typ, 0) {
		return "any"
	} else if alEqual(typ, 1) {
		return "i64"
	} else if stringp(typ) {
		return typ
	} else if pairp(typ) {
		return xaTypDescName(typ)
	} else {
		return "any"
	}
}

// Formats a compound runtime type descriptor (`(or m ...)`, `(opt . inner)`) for diagnostics.
func xaTypDescName(typ any) any {
	if alEq(alHead(typ), alSym("or")) {
		return alCat("(or", alCat(xaTypNameJoin(alTail(typ), ""), ")"))
	} else if alEq(alHead(typ), alSym("opt")) {
		return alCat("(? ", alCat(xaTypName(alTail(typ)), ")"))
	} else {
		return "any"
	}
}

// Appends space-separated displayable names of every union member onto `acc`.
func xaTypNameJoin(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaTypNameJoin(alTail(xs), alCat(acc, alCat(" ", xaTypName(alHead(xs)))))
	}
}

// Tests whether an internal gradual type represents a user-defined struct or ADT (`"struct:..."`).
func xaTypIsStructP(tp any) any {
	return (stringp(tp) && (alLen(tp) >= 7) && alEqual(alSub(tp, 0, 7), "struct:"))
}

// Tests whether an internal gradual type represents a nullable wrapper (`"opt:..."`).
func xaTypIsOptP(tp any) any {
	return (stringp(tp) && (alLen(tp) >= 4) && alEqual(alSub(tp, 0, 4), "opt:"))
}

// Unwraps an `"opt:..."` internal gradual type to its underlying non-nullable code (`"opt:i64"` -> `1`).
func xaTypOptInner(tp any) any {
	s := alSub(tp, 4, alLen(tp))
	if alEqual(s, "i64") {
		return 1
	} else {
		return s
	}
}

// Tests whether an internal gradual type represents a fixed-arity tuple (`"tup:..."`).
func xaTypIsTupP(tp any) any {
	return (stringp(tp) && (alLen(tp) >= 4) && alEqual(alSub(tp, 0, 4), "tup:"))
}

// Coarse mono-pass compatibility between a length-indexed vector descriptor and another type code: a
// length-indexed vector interoperates with its own unindexed kind (and `vec` with tuples/structs), while
// precise length agreement is enforced by the generic checker.
func xaTypVecnCompatP(t1 any, t2 any) any {
	k1 := xaTypVecnKind(t1)
	k2 := xaTypVecnKind(t2)
	if ((!(k1 == nil)) && (!(k2 == nil))) {
		return alEqual(k1, k2)
	} else if (!(k1 == nil)) {
		return alOr(
			alEqual(t2, k1),
			func() any {
				return alAnd(
					alEqual(k1, "vec"),
					func() any {
						return alOr(xaTypIsTupP(t2), func() any { return xaTypIsStructP(t2) })
					},
				)
			},
		)
	} else {
		return alOr(
			alEqual(t1, k2),
			func() any {
				return alAnd(
					alEqual(k2, "vec"),
					func() any {
						return alOr(xaTypIsTupP(t1), func() any { return xaTypIsStructP(t1) })
					},
				)
			},
		)
	}
}

// Exact-integer and numeric widening of the mono pass's descriptors: `i64 <: int <: num` and `f64 <: num`
// hold one way only, so a `num` or `int` actual never satisfies a narrower `i64`/`f64` slot and only a
// predicate refinement (`fixnump`, `integerp`, `f64p`) can recover the narrower type.
func xaTypNumWidenOkP(t1 any, t2 any) any {
	if alEqual(t2, "num") {
		return (alEqual(t1, 1) || alEqual(t1, "int") || alEqual(t1, "f64") || alEqual(t1, "num"))
	} else if alEqual(t2, "int") {
		return (alEqual(t1, 1) || alEqual(t1, "int"))
	} else {
		return nil
	}
}

// Gradual type compatibility predicate for non-optional base types: `any` matches all, structs/tuples match `vec`, and `list`/`pair` interoperate.
func xaTypCompatCoreP(t1 any, t2 any) any {
	if (alEqual(t1, 0) || alEqual(t2, 0)) {
		return true
	} else if alEqual(t1, t2) {
		return true
	} else if alTruthy(xaTypNumWidenOkP(t1, t2)) {
		return true
	} else if (alTruthy(xaTypIsVecnP(t1)) || alTruthy(xaTypIsVecnP(t2))) {
		return xaTypVecnCompatP(t1, t2)
	} else if (alTruthy(xaTypIsStructP(t1)) && alEqual(t2, "vec")) {
		return true
	} else if (alTruthy(xaTypIsTupP(t1)) && alEqual(t2, "vec")) {
		return true
	} else if (alEqual(t1, "vec") && alTruthy(xaTypIsTupP(t2))) {
		return true
	} else {
		return ((alEqual(t1, "list") && alEqual(t2, "pair")) || (alEqual(t1, "pair") && alEqual(t2, "list")))
	}
}

// Tests whether `nil` inhabits some member of a mono union descriptor (`nil`, `bool`, `list`, or a
// nullable `opt:` member), so `nil` may flow into `(or (list i64) str)` and `(or bool i64)`.
func xaTypNilOkSomeP(ms any) any {
	if (ms == nil) {
		return nil
	} else if (alEqual(alHead(ms), "nil") ||
		alEqual(alHead(ms), "bool") ||
		alEqual(alHead(ms), "list") ||
		alTruthy(xaTypIsOptP(alHead(ms))) ||
		(pairp(alHead(ms)) && alEq(alHead(alHead(ms)), alSym("opt")))) {
		return true
	} else {
		return xaTypNilOkSomeP(alTail(ms))
	}
}

// Coarse gradual type compatibility predicate for the legacy mono pass: enforces `"nil"` vs non-nullable
// types while unwrapping `opt:` so flow-sensitive narrowing is enforced by `xa-gtyp-check-mod-lim`. Closed-union
// descriptors stay permissive here (one matching member suffices); `xa-gtyp-check-mod-lim` applies the precise rule.
func xaTypCompatP(t1 any, t2 any) any {
	if (alEqual(t1, 0) || alEqual(t2, 0)) {
		return true
	} else if (alEqual(t1, "nil") && alTruthy(xaNormOrDescP(t2))) {
		return xaTypNilOkSomeP(alTail(t2))
	} else if alTruthy(xaNormOrDescP(t2)) {
		return xaTypCompatIntoSomeP(alTail(t2), t1)
	} else if alTruthy(xaNormOrDescP(t1)) {
		return xaTypCompatSomeP(alTail(t1), t2)
	} else if (pairp(t2) && alEq(alHead(t2), alSym("opt"))) {
		return alOr(alEqual(t1, "nil"), func() any { return xaTypCompatP(t1, alTail(t2)) })
	} else if (pairp(t1) && alEq(alHead(t1), alSym("opt"))) {
		return xaTypCompatP(alTail(t1), t2)
	} else if alEqual(t1, "nil") {
		return alOr(
			alEqual(t2, "nil"),
			func() any {
				return alOr(
					alEqual(t2, "bool"),
					func() any {
						return alOr(alEqual(t2, "list"), func() any { return xaTypIsOptP(t2) })
					},
				)
			},
		)
	} else if alEqual(t2, "nil") {
		return nil
	} else if alEqual(t1, t2) {
		return true
	} else if (alTruthy(xaTypIsOptP(t1)) || alTruthy(xaTypIsOptP(t2))) {
		return xaTypCompatCoreP(
			func() any { if alTruthy(xaTypIsOptP(t1)) { return xaTypOptInner(t1) }; return t1 }(),
			func() any { if alTruthy(xaTypIsOptP(t2)) { return xaTypOptInner(t2) }; return t2 }(),
		)
	} else {
		return xaTypCompatCoreP(t1, t2)
	}
}

// Tests whether actual type `ta` is mono-compatible with some member of an expected union descriptor,
// keeping the widening direction (`i64` flows into `(or int str)`, `int` does not flow into `(or i64 str)`).
func xaTypCompatIntoSomeP(ms any, ta any) any {
	if (ms == nil) {
		return nil
	} else if alTruthy(xaTypCompatP(ta, alHead(ms))) {
		return true
	} else {
		return xaTypCompatIntoSomeP(alTail(ms), ta)
	}
}

// Tests whether any member of a union descriptor is mono-compatible with `tk`.
func xaTypCompatSomeP(ms any, tk any) any {
	if (ms == nil) {
		return nil
	} else if alTruthy(xaTypCompatP(alHead(ms), tk)) {
		return true
	} else {
		return xaTypCompatSomeP(alTail(ms), tk)
	}
}

// Looks up a struct's `(field-count . field-types)` entry in `stypes`, adding `"struct:"` prefix if bare.
func xaTypStructRec(sname any, mod any) any {
	tt := xaCmodTyptbl(mod)
	if (tt == nil) {
		return nil
	} else {
		st := alHead(alTail(tt))
		if (st == nil) {
			return nil
		} else {
			hit := xaSbGetVal(sname, st)
			if (!(hit == nil)) {
				return hit
			} else if ((alLen(sname) >= 7) && alEqual(alSub(sname, 0, 7), "struct:")) {
				return nil
			} else {
				return xaSbGetVal(alCat("struct:", stringDowncase(sname)), st)
			}
		}
	}
}

// Looks up an ADT's metadata entry in `stypes`, normalizing bare or `"struct:"` keys to `"data:<name>"`.
func xaTypDataRec(dname any, mod any) any {
	tt := xaCmodTyptbl(mod)
	if (tt == nil) {
		return nil
	} else {
		st := alHead(alTail(tt))
		if (st == nil) {
			return nil
		} else {
			low := stringDowncase(dname)
			key := func() any {
				if ((alLen(low) >= 5) && alEqual(alSub(low, 0, 5), "data:")) {
					return low
				} else if ((alLen(low) >= 7) && alEqual(alSub(low, 0, 7), "struct:")) {
					return alCat("data:", alSub(low, 7, alLen(low)))
				} else {
					return alCat("data:", low)
				}
			}()
			return xaSbGetVal(key, st)
		}
	}
}

// Returns a struct's field count from `stypes`, or nil for unknown or negative-tagged ADT records.
func xaTypStructNf(sname any, mod any) any {
	rec := xaTypStructRec(sname, mod)
	if (rec == nil) {
		return nil
	} else if (alHead(rec) < 0) {
		return nil
	} else {
		return alHead(rec)
	}
}

// Verifies a struct has 1–6 fields and all are `f64`, qualifying it for unboxed raw-f64 layout.
func xaTypAllF64FieldsLoop(ftypes any, cnt any) any {
	if (ftypes == nil) {
		return ((cnt > 0) && (cnt <= 6))
	} else if alEqual(alHead(ftypes), "f64") {
		if (cnt >= 6) {
			return nil
		} else {
			return xaTypAllF64FieldsLoop(alTail(ftypes), (cnt + 1))
		}
	} else {
		return nil
	}
}

// Tests whether a field-type list qualifies for unboxed raw-f64 struct representation (1–6 `f64` fields).
func xaTypAllF64FieldsP(ftypes any) any {
	return xaTypAllF64FieldsLoop(ftypes, 0)
}

// Checks `" ?typmeta:"` in `stypes` to see if a struct/ADT is generic (generic types stay boxed).
func xaTypStypesGenericP(sname any, stypes any) any {
	if ((stringp(sname) == nil) || (stypes == nil)) {
		return nil
	} else {
		base := func() any { if ((alLen(sname) >= 7) && alEqual(alSub(sname, 0, 7), "struct:")) { return alSub(sname, 7, alLen(sname)) }; return stringDowncase(sname) }()
		hit := xaSbGetVal(alCat(" ?typmeta:", base), stypes)
		return ((!(hit == nil)) && (alHead(hit) > 0))
	}
}

// Reports whether a named struct/ADT in the module is parameterized, blocking raw unboxed struct lowering.
func xaTypStructGenericP(sname any, mod any) any {
	tt := xaCmodTyptbl(mod)
	if (tt == nil) {
		return nil
	} else {
		return xaTypStypesGenericP(sname, alHead(alTail(tt)))
	}
}

// Reports whether a non-generic struct uses the unboxed raw-f64 struct representation.
func xaTypStructAllF64P(st any, mod any) any {
	if ((stringp(st) == nil) || alTruthy(xaTypStructGenericP(st, mod))) {
		return nil
	} else {
		rec := xaTypStructRec(st, mod)
		if (rec == nil) {
			return nil
		} else if (alHead(rec) < 0) {
			return nil
		} else {
			return xaTypAllF64FieldsP(alTail(rec))
		}
	}
}

// Verifies a struct has 1–6 fields and all are `i64`, qualifying it for unboxed raw-i64 layout.
func xaTypAllI64FieldsLoop(ftypes any, cnt any) any {
	if (ftypes == nil) {
		return ((cnt > 0) && (cnt <= 6))
	} else if (alEqual(alHead(ftypes), 1) || alEqual(alHead(ftypes), "i64")) {
		if (cnt >= 6) {
			return nil
		} else {
			return xaTypAllI64FieldsLoop(alTail(ftypes), (cnt + 1))
		}
	} else {
		return nil
	}
}

// Tests whether a field-type list qualifies for unboxed raw-i64 struct representation (1–6 `i64` fields).
func xaTypAllI64FieldsP(ftypes any) any {
	return xaTypAllI64FieldsLoop(ftypes, 0)
}

// Reports whether a non-generic struct uses the unboxed raw-i64 struct representation.
func xaTypStructAllI64P(st any, mod any) any {
	if ((stringp(st) == nil) || alTruthy(xaTypStructGenericP(st, mod))) {
		return nil
	} else {
		rec := xaTypStructRec(st, mod)
		if (rec == nil) {
			return nil
		} else if (alHead(rec) < 0) {
			return nil
		} else {
			return xaTypAllI64FieldsP(alTail(rec))
		}
	}
}

// Builtin gradual-type return table partition for tagged-fixnum (`1`) returning primitives by arity.
func xaTypBuiltinRetFix(hname any, argc any) any {
	if alEqual(argc, 0) {
		if alEqual(hname, "ffi-null-ptr") {
			return 1
		} else {
			return 0
		}
	} else if alEqual(argc, 1) {
		if alTruthy(xaStrIn(
			hname,
			"fx-",
			"string-length",
			"char-code",
			"length",
			"vec-len",
			"len",
			"map-len",
			"pvec-len",
			"slice-len",
			"f64-vec-len",
			"i64-vec-len",
			"f32-vec-len",
			"i32-vec-len",
			"u8-vec-len",
			"u8-vec-sum",
			"strbuf-len",
			"ffi-alloc-buf",
		)) {
			return 1
		} else {
			return 0
		}
	} else if alEqual(argc, 2) {
		if alTruthy(xaStrIn(
			hname,
			"fx-",
			"fx+",
			"fx*",
			"fx/",
			"fxmod",
			"fxand",
			"fxor",
			"fxxor",
			"fxshl",
			"fxshr",
			"char-code-at",
			"byte",
			"bytes-skip-ws",
			"bytes-scan-atom",
			"slice-ref",
			"i32-vec-ref",
			"u8-vec-ref",
			"ffi-ptr-add",
			"ffi-read-i64",
			"ffi-read-u8",
		)) {
			return 1
		} else {
			return 0
		}
	} else if alEqual(argc, 3) {
		if alTruthy(xaStrIn(
			hname,
			"string-find",
			"bytes-find-byte",
			"u8-vec-find",
			"ffi-write-bytes",
			"bytes-find-json-special",
			"bytes-skip-json-ws",
			"ffi-find-json-special",
			"ffi-skip-json-ws",
			"sys-fd-read-ptr",
			"sys-fd-read-exact-ptr",
			"sys-fd-write-ptr",
			"ffi-memcpy",
			"ffi-memset",
			"ffi-write-f64-vec",
			"ffi-write-i64-vec",
		)) {
			return 1
		} else {
			return 0
		}
	} else if alEqual(argc, 4) {
		if alTruthy(xaStrIn(hname, "bytes-find-byte-in", "sys-fd-write-bytes")) {
			return 1
		} else {
			return 0
		}
	} else if (alEqual(argc, 5) &&
		alTruthy(xaStrIn(hname, "ffi-copy-at", "ffi-parse-i64-to", "ffi-parse-f64-to"))) {
		return 1
	} else if (alEqual(argc, 6) && alEqual(hname, "ffi-scan-copy-json-str")) {
		return 1
	} else {
		return 0
	}
}

// Builtin gradual-type return table partition for boolean (`"bool"`) predicates and comparisons by arity.
func xaTypBuiltinRetBool(hname any, argc any) any {
	if (alEqual(argc, 3) && alTruthy(xaStrIn(hname, "bytes-span-eq", "ffi-span-eq"))) {
		return "bool"
	} else if alEqual(argc, 1) {
		if alTruthy(xaStrIn(
			hname,
			"null",
			"not",
			"pairp",
			"numberp",
			"integerp",
			"fixnump",
			"stringp",
			"symbolp",
			"vecp",
			"pvecp",
			"mapp",
			"pidp",
			"slicep",
			"f64p",
			"i64-vecp",
			"f64-vecp",
			"f32-vecp",
			"i32-vecp",
			"u8-vecp",
			"strbufp",
			"functionp",
			"futurep",
			"unix-close",
			"ffi-ptr-null?",
			"shm-ring-close",
		)) {
			return "bool"
		} else {
			return 0
		}
	} else if alEqual(argc, 2) {
		if alTruthy(xaStrIn(
			hname,
			"eq",
			"equal",
			"map-has",
			"has",
			"slice-eq",
			"unix-write",
			"fx<",
			"fx>",
			"fx<=",
			"fx>=",
			"fx=",
			"f64<",
			"f64>",
			"f64=",
			"<",
			">",
			"<=",
			">=",
			"=",
		)) {
			return "bool"
		} else {
			return 0
		}
	} else {
		return 0
	}
}

// Builtin gradual-type return table partition for string (`"str"`) primitives by arity.
func xaTypBuiltinRetStr(hname any, argc any) any {
	if alTruthy(xaStrIn(hname, "string-append", "cat")) {
		return "str"
	} else if alEqual(argc, 1) {
		if alTruthy(xaStrIn(
			hname,
			"string-downcase",
			"number-to-string",
			"sha256",
			"symbol-to-string",
			"slice-to-string",
			"f64->str",
			"bytes-concat",
			"str",
			"mmap-file",
			"strbuf-to-str",
		)) {
			return "str"
		} else {
			return 0
		}
	} else if alEqual(argc, 2) {
		if alTruthy(xaStrIn(hname, "hmac-sha256", "string-ref", "ffi-read-str")) {
			return "str"
		} else {
			return 0
		}
	} else if alEqual(argc, 3) {
		if alTruthy(xaStrIn(hname, "substring", "sub")) {
			return "str"
		} else {
			return 0
		}
	} else {
		return 0
	}
}

// Infers the gradual return type of a builtin call at a given arity across scalar, typed-vec, map, slice, and pid ops.
func xaTypBuiltinRet(hname any, argc any) any {
	fx := xaTypBuiltinRetFix(hname, argc)
	if (!(alEqual(fx, 0))) {
		return fx
	} else {
		bl := xaTypBuiltinRetBool(hname, argc)
		if (!(alEqual(bl, 0))) {
			return bl
		} else {
			sr := xaTypBuiltinRetStr(hname, argc)
			if (!(alEqual(sr, 0))) {
				return sr
			} else if ((alEqual(argc, 1) && alTruthy(xaStrIn(hname, "strbuf-new", "strbuf-clear!"))) ||
				alTruthy(xaStrbufUpdateP(hname, argc))) {
				return "strbuf"
			} else if ((alEqual(argc, 1) && alTruthy(xaStrIn(hname, "f64", "f64sqrt", "f64-vec-sum", "f32-vec-sum"))) ||
				(alEqual(argc, 2) &&
					alTruthy(xaStrIn(
						hname,
						"f64+",
						"f64-",
						"f64*",
						"f64/",
						"f64-vec-ref",
						"f64-vec-dot",
						"f32-vec-ref",
						"f32-vec-dot",
						"ffi-read-f64",
					))) ||
				(alEqual(argc, 3) && alEqual(hname, "ffi-f64-dot-ptr"))) {
				return "f64"
			} else if ((alEqual(argc, 1) && alEqual(hname, "f64-vec-from-list")) ||
				(alEqual(argc, 2) && alTruthy(xaStrIn(hname, "f64-vec-add", "f64-vec-mul", "f64-vec-scale"))) ||
				(alEqual(argc, 2) && alEqual(hname, "ffi-read-f64-vec")) ||
				(alEqual(argc, 3) &&
					alTruthy(xaStrIn(hname, "f64-vec-axpy", "f64-vec-set", "ffi-read-f64-vec-into!")))) {
				return "f64-vec"
			} else if ((alEqual(argc, 1) && alEqual(hname, "f32-vec-from-list")) ||
				(alEqual(argc, 2) && alTruthy(xaStrIn(hname, "f32-vec-make", "f32-vec-add", "f32-vec-scale"))) ||
				(alEqual(argc, 3) && alEqual(hname, "f32-vec-set"))) {
				return "f32-vec"
			} else if ((alEqual(argc, 2) && alEqual(hname, "i64-vec-make")) ||
				(alEqual(argc, 1) && alEqual(hname, "i64-vec-from-list")) ||
				(alEqual(argc, 2) && alEqual(hname, "ffi-read-i64-vec")) ||
				(alEqual(argc, 3) && alEqual(hname, "i64-vec-set"))) {
				return "i64-vec"
			} else if ((alEqual(argc, 1) && alEqual(hname, "i32-vec-from-list")) ||
				(alEqual(argc, 2) && alTruthy(xaStrIn(hname, "i32-vec-make", "i32-vec-add"))) ||
				(alEqual(argc, 3) && alEqual(hname, "i32-vec-set"))) {
				return "i32-vec"
			} else if ((alEqual(argc, 1) && alEqual(hname, "u8-vec-from-list")) ||
				(alEqual(argc, 2) &&
					alTruthy(xaStrIn(hname, "u8-vec-make", "ffi-read-bytes", "sys-fd-read-bytes"))) ||
				(alEqual(argc, 3) && alEqual(hname, "u8-vec-set"))) {
				return "u8-vec"
			} else if (alEqual(argc, 2) && alEqual(hname, "ffi-read-cstr")) {
				return "opt:str"
			} else if (alEqual(argc, 1) && alTruthy(xaStrIn(hname, "string-to-symbol", "slice-to-symbol", "sym"))) {
				return "sym"
			} else if (alEqual(argc, 3) && alEqual(hname, "slice")) {
				return "slice"
			} else if ((alEqual(argc, 0) && alEqual(hname, "make-map")) ||
				(alEqual(argc, 1) && alEqual(hname, "map-from-pairs")) ||
				(alEqual(argc, 2) && alTruthy(xaStrIn(hname, "map-del", "del", "map-merge"))) ||
				(alEqual(argc, 3) && alEqual(hname, "map-put"))) {
				return "map"
			} else if ((alEqual(argc, 0) && alEqual(hname, "pvec-empty")) ||
				(alEqual(argc, 2) && alEqual(hname, "pvec-push")) ||
				(alEqual(argc, 3) && alEqual(hname, "pvec-set"))) {
				return "pvec"
			} else if (alTruthy(xaStrIn(
					hname,
					"vec",
					"__xa_par_vec",
					"xa-jit-sandbox",
					"xa-jit-sandbox-stats",
					"xa-jit-sandbox-isolated",
				)) ||
				(alEqual(argc, 1) && alEqual(hname, "try-parse-lisp")) ||
				(alEqual(argc, 2) && alEqual(hname, "pmap-vec")) ||
				(alEqual(argc, 1) && alEqual(hname, "__xa_par_run")) ||
				(alEqual(argc, 3) && alEqual(hname, "vec-set"))) {
				return "vec"
			} else if ((alEqual(argc, 0) && alEqual(hname, "self")) ||
				(alEqual(argc, 2) && alTruthy(xaStrIn(hname, "spawn", "make-pid")))) {
				return "pid"
			} else {
				return 0
			}
		}
	}
}

// Scans a string slice for any ASCII uppercase byte (`A`–`Z`) so frontend and macro scanners can skip
// `string-downcase` on already-lowercase identifiers.
func xaStrHasUpperP(s any, i any, n any) any {
	if (i >= n) {
		return nil
	} else {
		c := alAt(s, i)
		if ((c >= 65) && (c <= 90)) {
			return true
		} else {
			return xaStrHasUpperP(s, alWrap((i + 1)), n)
		}
	}
}

// Records any `__xm_`, `__pl_`, or `__th_` symbol (case-insensitively) into the used-name AVL set so
// macro gensyms never collide with user identifiers.
func xaMacUsedSym(item any, names any) any {
	raw := alStr(item)
	n := alLen(raw)
	if ((n >= 5) && (alAt(raw, 0) == 95) && (alAt(raw, 1) == 95) && (alAt(raw, 4) == 95)) {
		name := stringDowncase(raw)
		pfx := alSub(name, 0, 5)
		if (alEqual(pfx, "__xm_") || alEqual(pfx, "__pl_") || alEqual(pfx, "__th_")) {
			return xaAvlPut(name, true, names)
		} else {
			return names
		}
	} else {
		return names
	}
}

// Inner list-walking step of `xa-mac-used-names` that checks the 5-char `__*_` prefix inline before calling `xa-mac-used-sym`.
func xaMacUsedList(xs any, rest any, names any) any {
	if pairp(xs) {
		hd := alHead(xs)
		tl := alTail(xs)
		if symbolp(hd) {
			raw := alStr(hd)
			if ((alLen(raw) >= 5) && (alAt(raw, 0) == 95) && (alAt(raw, 1) == 95) && (alAt(raw, 4) == 95)) {
				return xaMacUsedList(tl, rest, xaMacUsedSym(hd, names))
			} else {
				return xaMacUsedList(tl, rest, names)
			}
		} else if pairp(hd) {
			return xaMacUsedList(tl, alCons(hd, rest), names)
		} else {
			return xaMacUsedList(tl, rest, names)
		}
	} else if symbolp(xs) {
		raw := alStr(xs)
		if ((alLen(raw) >= 5) && (alAt(raw, 0) == 95) && (alAt(raw, 1) == 95) && (alAt(raw, 4) == 95)) {
			return xaMacUsedNames(rest, xaMacUsedSym(xs, names))
		} else {
			return xaMacUsedNames(rest, names)
		}
	} else {
		return xaMacUsedNames(rest, names)
	}
}

// Explicit-stack scan recording existing `__xm_`/`__pl_`/`__th_` user symbols so macro gensyms never collide.
func xaMacUsedNames(stk any, names any) any {
	if (stk == nil) {
		return names
	} else {
		item := alHead(stk)
		rest := alTail(stk)
		if pairp(item) {
			return xaMacUsedList(item, rest, names)
		} else if symbolp(item) {
			raw := alStr(item)
			if ((alLen(raw) >= 5) && (alAt(raw, 0) == 95) && (alAt(raw, 1) == 95) && (alAt(raw, 4) == 95)) {
				return xaMacUsedNames(rest, xaMacUsedSym(item, names))
			} else {
				return xaMacUsedNames(rest, names)
			}
		} else {
			return xaMacUsedNames(rest, names)
		}
	}
}

// Generates a hygienic macro symbol with the requested prefix, realizing a lazy used-name set on first gensym.
func xaMacGensymPfx(pfx any, gid any) any {
	u0 := alTail(gid)
	used := func() any { if (pairp(u0) && alEq(alHead(u0), alSym("lazy"))) { return xaMacUsedNames(alTail(u0), nil) }; return u0 }()
	name := alCat(pfx, alStr(alHead(gid)))
	next := alCons((alHead(gid) + 1), used)
	if alTruthy(xaAvlGet(name, used)) {
		return xaMacGensymPfx(pfx, next)
	} else {
		return alCons(alSym(name), next)
	}
}

// Generates a fresh `__xm_<n>` hygienic macro temporary symbol.
func xaMacGensym(gid any) any {
	return xaMacGensymPfx("__xm_", gid)
}

// Checks whether a `let`/`let*` binding list contains any typed `((x T) init)` binder needing desugaring.
func xaMacBndsTypedP(bnds any) any {
	if (pairp(bnds) == nil) {
		return nil
	} else if (pairp(alHead(bnds)) && pairp(alHead(alHead(bnds)))) {
		return true
	} else {
		return xaMacBndsTypedP(alTail(bnds))
	}
}

// Extracts the variable symbol from a plain `(x init)` or typed `((x T) init)` binding entry.
func xaMacBndVar(b any) any {
	v := alHead(b)
	if pairp(v) {
		return alHead(v)
	} else {
		return v
	}
}

// Tests even list length to recognize `(map k1 v1 ...)` map-literal sugar.
func xaMacEvenLenP(xs any) any {
	if (xs == nil) {
		return true
	} else if (pairp(xs) == nil) {
		return nil
	} else if (pairp(alTail(xs)) == nil) {
		return nil
	} else {
		return xaMacEvenLenP(alTail(alTail(xs)))
	}
}

// Reverses elements of `xs` onto `acc`, tolerating improper dotted tails without crashing.
func xaRevPrependSafe(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else if pairp(xs) {
		return xaRevPrependSafe(alTail(xs), alCons(alHead(xs), acc))
	} else {
		return alCons(xs, acc)
	}
}

// Desugars alternating key/value pairs from `(map ...)` into nested `(map-put ...)` calls.
func xaMacBuildMapPut(kvs any, acc any) any {
	if ((kvs == nil) || (alTail(kvs) == nil)) {
		return acc
	} else {
		return xaMacBuildMapPut(
			alTail(alTail(kvs)),
			[]any{alSym("map-put"), acc, alHead(kvs), alHead(alTail(kvs))},
		)
	}
}

// Case-normalized fallback for `xa-mac-has-match-loop` that detects macro-expandable forms on mixed-case
// or `_`-prefixed heads and resumes the worklist scan.
func xaMacHasMatchStr(hn any, args any, rem any) any {
	if (alEqual(hn, "match") ||
		alEqual(hn, "bind") ||
		alEqual(hn, "recv-match") ||
		alEqual(hn, "par-let") ||
		alEqual(hn, "future") ||
		alEqual(hn, "->>") ||
		alEqual(hn, "quasiquote") ||
		alEqual(hn, "unquote") ||
		alEqual(hn, "unquote-splicing")) {
		return true
	} else if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
		return xaMacHasMatchLoop(rem)
	} else if (alEqual(hn, "map") && alTruthy(xaMacEvenLenP(args))) {
		return true
	} else if (alEqual(hn, "let") || alEqual(hn, "let*")) {
		if (pairp(args) == nil) {
			return xaMacHasMatchLoop(rem)
		} else if alTruthy(xaMacBndsTypedP(alHead(args))) {
			return true
		} else {
			return xaMacHasMatchLoop(xaRevPrependSafe(alTail(args), xaPushMcRhssSafe(alHead(args), rem)))
		}
	} else if alEqual(hn, "mv-let") {
		if (pairp(args) == nil) {
			return xaMacHasMatchLoop(rem)
		} else {
			return xaMacHasMatchLoop(xaRevPrependSafe(alTail(args), rem))
		}
	} else if alEqual(hn, "lambda") {
		if (pairp(args) == nil) {
			return xaMacHasMatchLoop(rem)
		} else {
			return xaMacHasMatchLoop(xaRevPrependSafe(nth(4, xaParseLambdaHdr(args)), rem))
		}
	} else if alEqual(hn, "case") {
		if (pairp(args) == nil) {
			return xaMacHasMatchLoop(rem)
		} else {
			return xaMacHasMatchLoop(alCons(alHead(args), xaRefScanPushCase(alTail(args), rem)))
		}
	} else if alEqual(hn, "cond") {
		return xaMacHasMatchLoop(xaLeafCondPush(args, rem))
	} else if alEqual(hn, "__xa_setq") {
		if (pairp(args) && pairp(alTail(args))) {
			return xaMacHasMatchLoop(alCons(nth(1, args), rem))
		} else {
			return xaMacHasMatchLoop(rem)
		}
	} else {
		return xaMacHasMatchLoop(xaRevPrependSafe(args, rem))
	}
}

// Fast-path scan detecting whether an AST contains sugar forms (`match`, `bind`, `->>`, quasiquote, typed `let`, etc.).
func xaMacHasMatchLoop(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		expr := alHead(stk)
		rem := alTail(stk)
		if (pairp(expr) == nil) {
			return xaMacHasMatchLoop(rem)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return xaMacHasMatchLoop(xaRevPrependSafe(expr, rem))
			} else {
				__xar_case_k := hd
				switch __xar_case_k {
				case alSym("match"), alSym("bind"), alSym("recv-match"), alSym("par-let"), alSym("future"), alSym("->>"), alSym("quasiquote"), alSym("unquote"), alSym("unquote-splicing"):
					return true
				case alSym("quote"):
					return xaMacHasMatchLoop(rem)
				case alSym("map"):
					if alTruthy(xaMacEvenLenP(args)) {
						return true
					} else {
						return xaMacHasMatchLoop(xaRevPrependSafe(args, rem))
					}
				case alSym("let"), alSym("let*"):
					if (pairp(args) == nil) {
						return xaMacHasMatchLoop(rem)
					} else if alTruthy(xaMacBndsTypedP(alHead(args))) {
						return true
					} else {
						return xaMacHasMatchLoop(xaRevPrependSafe(alTail(args), xaPushMcRhssSafe(alHead(args), rem)))
					}
				case alSym("mv-let"):
					if (pairp(args) == nil) {
						return xaMacHasMatchLoop(rem)
					} else {
						return xaMacHasMatchLoop(xaRevPrependSafe(alTail(args), rem))
					}
				case alSym("lambda"):
					if (pairp(args) == nil) {
						return xaMacHasMatchLoop(rem)
					} else {
						return xaMacHasMatchLoop(xaRevPrependSafe(nth(4, xaParseLambdaHdr(args)), rem))
					}
				case alSym("case"):
					if (pairp(args) == nil) {
						return xaMacHasMatchLoop(rem)
					} else {
						return xaMacHasMatchLoop(alCons(alHead(args), xaRefScanPushCase(alTail(args), rem)))
					}
				case alSym("cond"):
					return xaMacHasMatchLoop(xaLeafCondPush(args, rem))
				default:
					raw := alStr(hd)
					n := alLen(raw)
					if ((n < 3) || (n > 16)) {
						return xaMacHasMatchLoop(xaRevPrependSafe(args, rem))
					} else {
						__xar_case_k_2 := alAt(raw, 0)
						switch __xar_case_k_2 {
						case 95, 66, 67, 70, 76, 77, 80, 81, 82, 85:
							return xaMacHasMatchStr(stringDowncase(raw), args, rem)
						case 98, 99, 102, 108, 109, 112, 113, 114, 117:
							if alTruthy(xaStrHasUpperP(raw, 1, n)) {
								return xaMacHasMatchStr(stringDowncase(raw), args, rem)
							} else {
								return xaMacHasMatchLoop(xaRevPrependSafe(args, rem))
							}
						default:
							return xaMacHasMatchLoop(xaRevPrependSafe(args, rem))
						}
					}
				}
			}
		}
	}
}

// Checks whether a `defun` signature tail begins with `-> <ret-type>` followed by body forms.
func xaDefunHasRetP(rest any) any {
	return (pairp(rest) &&
		symbolp(alHead(rest)) &&
		alEqual(alStr(alHead(rest)), "->") &&
		pairp(alTail(rest)) &&
		pairp(alTail(alTail(rest))))
}

// Parses a `lambda` argument tail `(params [-> RetType] body...)` into `(rawps pnames hasret rawret body)`.
func xaParseLambdaHdr(args any) any {
	if (pairp(args) == nil) {
		return []any{nil, nil, nil, nil, nil}
	} else {
		rawps := alHead(args)
		pnames := xaPureParamNames(rawps, nil)
		rest := alTail(args)
		hasret := xaDefunHasRetP(rest)
		rawret := func() any { if alTruthy(hasret) { return nth(1, rest) }; return nil }()
		body := func() any { if alTruthy(hasret) { return alTail(alTail(rest)) }; return rest }()
		return []any{rawps, pnames, hasret, rawret, body}
	}
}

// Tests whether a datum is a `!`-prefixed annotation symbol (capability or uniqueness).
func xaSymBangP(x any) any {
	return alAnd(
		symbolp(x),
		func() any {
			return func() any {
				s := alStr(x)
				return ((alLen(s) > 0) && alEqual(alAt(s, 0), 33))
			}()
		},
	)
}

// Separates an optional `!cap` or `(!c1 !c2)` capability annotation from a `defun` body.
func xaDefunSplitCap(rest any) any {
	if (pairp(rest) && pairp(alTail(rest))) {
		c0 := alHead(rest)
		if alTruthy(xaSymBangP(c0)) {
			return []any{true, c0, alTail(rest)}
		} else if (pairp(c0) && alTruthy(xaSymBangP(alHead(c0)))) {
			return []any{true, c0, alTail(rest)}
		} else {
			return []any{nil, nil, rest}
		}
	} else {
		return []any{nil, nil, rest}
	}
}

// Parses a `defun` tail after its parameter list into `(has-ret raw-ret has-cap raw-cap body)`.
func xaSplitDefunSig(rest any) any {
	hasret := xaDefunHasRetP(rest)
	rawret := func() any { if alTruthy(hasret) { return nth(1, rest) }; return nil }()
	afterret := func() any { if alTruthy(hasret) { return alTail(alTail(rest)) }; return rest }()
	cr := xaDefunSplitCap(afterret)
	return []any{hasret, rawret, alHead(cr), nth(1, cr), nth(2, cr)}
}

// Names a refinement predicate head (`(= result 1)`, `(and ...)`): the vocabulary that tells a refinement
// apart from a nested type argument in a 2-element return spec.
func xaRetPredHeadSymP(hd any) any {
	return alAnd(
		symbolp(hd),
		func() any {
			return alAnd(
				(!(hd == nil)),
				func() any {
					return xaStrIn(
						stringDowncase(alStr(hd)),
						"=",
						"<",
						">",
						"<=",
						">=",
						"fx=",
						"fx<",
						"fx>",
						"fx<=",
						"fx>=",
						"f64=",
						"f64<",
						"f64>",
						"and",
						"or",
						"not",
						"eq",
						"equal",
						"null",
						"pairp",
						"vecp",
						"pvecp",
						"mapp",
						"numberp",
						"stringp",
						"symbolp",
						"futurep",
					)
				},
			)
		},
	)
}

// Tests whether `hd` names a declared parameterized user type (a generic struct, ADT, or type alias) in the
// caller's declaration context `ctx`: `(tbl stbl isstypes)` for the scanner's type table, `(env env)` for
// module and template rewriting, `(ta sdmap tamap)` for the alias pass, or `nil` (no user types known).
// The reader folds symbol case, so only the declarations can tell `(Box i64)` from a predicate call.
func xaRetUserTypeHeadP(hd any, ctx any) any {
	if ((ctx == nil) || (hd == nil) || (symbolp(hd) == nil)) {
		return nil
	} else {
		nm := stringDowncase(alStr(hd))
		k := alHead(ctx)
		if alEq(k, alSym("tbl")) {
			td := xaLookupTdeclInfo(nm, nth(1, ctx), nth(2, ctx))
			return ((!(td == nil)) && numberp(nth(1, td)) && (nth(1, td) > 0))
		} else if alEq(k, alSym("env")) {
			ar := xaModTypeArity(hd, nth(1, ctx))
			return (numberp(ar) && (ar > 0))
		} else if alEq(k, alSym("ta")) {
			sh := xaAvlGet(nm, nth(1, ctx))
			ah := xaAvlGet(nm, nth(2, ctx))
			return (((!(sh == nil)) && numberp(alTail(sh)) && (alTail(sh) > 0)) ||
				((!(ah == nil)) && pairp(alTail(ah)) && numberp(nth(0, alTail(ah))) && (nth(0, alTail(ah)) > 0)))
		} else {
			return nil
		}
	}
}

// Recognizes the shape of a closed union form `(or T1 T2 ...)`: a proper list with at least two arguments.
func xaRetOrUnionShapeP(p0 any) any {
	return alAnd(
		pairp(p0),
		func() any {
			return alAnd(
				symbolp(alHead(p0)),
				func() any {
					return alAnd(
						(!(alHead(p0) == nil)),
						func() any {
							return alAnd(
								alEqual(stringDowncase(alStr(alHead(p0))), "or"),
								func() any {
									return alAnd(xaProperListP(p0), func() any { return (xaListLen(alTail(p0)) >= 2) })
								},
							)
						},
					)
				},
			)
		},
	)
}

// Explicit-stack check that every pending `(or ...)` argument reads as a type rather than as a predicate call: a bare
// symbol (`i64`), the nullable `nil` member, a builtin container application, an application of a user type declared
// in `ctx` (see `xa-ret-user-type-head-p`), or a nested closed union, whose own arguments are pushed in turn.
func xaRetOrTypeArgsLoop(stk any, ctx any) any {
	if (stk == nil) {
		return true
	} else {
		a := alHead(stk)
		rem := alTail(stk)
		if ((a == nil) || symbolp(a)) {
			return xaRetOrTypeArgsLoop(rem, ctx)
		} else if (pairp(a) == nil) {
			return nil
		} else if (symbolp(alHead(a)) == nil) {
			return nil
		} else if alTruthy(xaRetOrUnionShapeP(a)) {
			return xaRetOrTypeArgsLoop(xaRevPrependSafe(alTail(a), rem), ctx)
		} else if alTruthy(xaRetPredHeadSymP(alHead(a))) {
			return nil
		} else if (alTruthy(xaRetUserTypeHeadP(alHead(a), ctx)) ||
			alTruthy(xaStrIn(
				stringDowncase(alStr(alHead(a))),
				"list",
				"vec",
				"pvec",
				"!vec",
				"map",
				"!map",
				"pair",
				"tuple",
				"fn",
				"?",
				"pid",
				"future",
				"slice",
				"i64-vec",
				"f64-vec",
				"f32-vec",
				"i32-vec",
				"u8-vec",
				"!i64-vec",
				"!f64-vec",
				"!f32-vec",
				"!i32-vec",
				"!u8-vec",
			))) {
			return xaRetOrTypeArgsLoop(rem, ctx)
		} else {
			return nil
		}
	}
}

// Recognizes a closed union TYPE argument `(or T1 T2 ...)` (nested unions and `nil` members included), so the `or`
// refinement head never swallows the element type of `-> (<container> (or ...))`.
func xaRetOrTypeUnionP(p0 any, ctx any) any {
	return alAnd(xaRetOrUnionShapeP(p0), func() any { return xaRetOrTypeArgsLoop(alTail(p0), ctx) })
}

// Tests whether a 2-element return spec's second item starts with a known refinement predicate head,
// distinguishing `(list (= x 999))` refinements from nested type arguments like `(list (or i64 str))` and
// `(list (or (Box i64) str))` (whose user type `ctx` declares; see `xa-ret-user-type-head-p`).
func xaRetPredHeadCtxP(p0 any, ctx any) any {
	return alAnd(
		pairp(p0),
		func() any {
			return alAnd(xaRetPredHeadSymP(alHead(p0)), func() any { return (xaRetOrTypeUnionP(p0, ctx) == nil) })
		},
	)
}

// Context-free `xa-ret-pred-head-ctx-p`, for callers that know no user type declarations.
func xaRetPredHeadP(p0 any) any {
	return xaRetPredHeadCtxP(p0, nil)
}

// Splits a return refinement `(T (pred result ...))` under optional local `tpset` while leaving generic return types intact.
func xaSplitRetRefinementTp(rawret any, stbl any, isstypes any, tpset any) any {
	if (pairp(rawret) &&
		alTruthy(xaProperListP(rawret)) &&
		pairp(alTail(rawret)) &&
		(alTail(alTail(rawret)) == nil)) {
		t0 := alHead(rawret)
		p0 := nth(1, rawret)
		resIsTp := ((!(tpset == nil)) && (!(xaSbHasP("result", tpset) == nil)))
		mentRes := alAnd((resIsTp == nil), func() any { return xaRetMentionsResultP(p0) })
		if (pairp(p0) == nil) {
			return alCons(rawret, nil)
		} else if symbolp(t0) {
			ts := stringDowncase(alStr(t0))
			if (alEqual(ts, "values") ||
				alEqual(ts, "fn") ||
				alEqual(ts, "struct") ||
				alEqual(ts, "?") ||
				alEqual(ts, "tuple")) {
				return alCons(rawret, nil)
			} else {
				td := xaLookupTdeclInfo(ts, stbl, isstypes)
				if ((!(td == nil)) && (nth(1, td) > 0)) {
					if (alEqual(nth(1, td), 1) &&
						(mentRes == nil) &&
						alTruthy(xaIsTypeExprLoop([]any{alCons(p0, true)}, stbl, isstypes, tpset, true, true))) {
						return alCons(rawret, nil)
					} else if alTruthy(mentRes) {
						return alCons(t0, p0)
					} else {
						return alCons(rawret, nil)
					}
				} else if (alEqual(ts, "list") ||
					alEqual(ts, "vec") ||
					alEqual(ts, "pvec") ||
					alEqual(ts, "!vec") ||
					alEqual(ts, "future") ||
					alEqual(ts, "pid")) {
					if (alTruthy(mentRes) || alTruthy(xaRetPredHeadCtxP(p0, []any{alSym("tbl"), stbl, isstypes}))) {
						return alCons(t0, p0)
					} else {
						return alCons(rawret, nil)
					}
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

// Splits a return refinement `(T (pred result ...))` while leaving generic return types like `(list T)` intact.
func xaSplitRetRefinementIn(rawret any, stbl any, isstypes any) any {
	return xaSplitRetRefinementTp(rawret, stbl, isstypes, nil)
}

// Whitelist of valid capability annotation names (`io`, `fs-ro`, `fs-rw`, `fs`, `net`, `exec`, `actors`,
// `jit`, `try`, `dyn`, `ffi`).
func xaCapNameValidP(low any) any {
	return (alEqual(low, "io") ||
		alEqual(low, "fs-ro") ||
		alEqual(low, "fs-rw") ||
		alEqual(low, "fs") ||
		alEqual(low, "net") ||
		alEqual(low, "exec") ||
		alEqual(low, "actors") ||
		alEqual(low, "jit") ||
		alEqual(low, "try") ||
		alEqual(low, "dyn") ||
		alEqual(low, "ffi"))
}

// Formats a list of capability symbols into `(!c1 !c2)` syntax for diagnostics and metadata.
func xaFmtCapListLoop(xs any, acc any) any {
	if (xs == nil) {
		return alCat(acc, ")")
	} else {
		sep := func() any { if alEqual(alLen(acc), 1) { return "" }; return " " }()
		return xaFmtCapListLoop(alTail(xs), alCat(acc, alCat(sep, alStr(alHead(xs)))))
	}
}

// Validates one `!cap` or declared `!e` effect variable annotation against `effset`, returning `('cap . low)` or `('evar . low)`.
func xaParseOneCapIn(sym any, effset any) any {
	if (symbolp(sym) == nil) {
		panic(alCat("Unknown capability annotation: ", alStr(sym)))
	} else {
		raw := alStr(sym)
		if ((alLen(raw) < 2) || (!(alEqual(alAt(raw, 0), 33)))) {
			panic(alCat("Unknown capability annotation: ", raw))
		} else {
			low := stringDowncase(alSub(raw, 1, alLen(raw)))
			if alEqual(low, "pure") {
				panic("Capability error: functions are pure by default; !pure is removed")
			} else if alTruthy(xaCapNameValidP(low)) {
				return alCons(alSym("cap"), low)
			} else if ((!(effset == nil)) && alTruthy(xaSbHasP(low, effset))) {
				return alCons(alSym("evar"), low)
			} else {
				panic(alCat("Unknown capability annotation: ", raw))
			}
		}
	}
}

// Validates a list of `!cap`/`!e` capability annotations against `effset`, partitioning them into `(caps evars)`.
func xaParseCapListIn(xs any, effset any, caps any, evs any) any {
	if (xs == nil) {
		return []any{reverse(caps), reverse(evs)}
	} else if (pairp(xs) == nil) {
		panic("Unknown capability annotation: invalid capability list")
	} else {
		pr := xaParseOneCapIn(alHead(xs), effset)
		if alEq(alHead(pr), alSym("evar")) {
			return xaParseCapListIn(alTail(xs), effset, caps, alCons(alTail(pr), evs))
		} else {
			return xaParseCapListIn(alTail(xs), effset, alCons(alTail(pr), caps), evs)
		}
	}
}

// Parses a `defun` capability annotation allowing declared effect variables in `effset`, returning `(list (cons caps rawstr) evars)`.
func xaParseFnCapSpecIn(c0 any, effset any) any {
	if symbolp(c0) {
		pr := xaParseOneCapIn(c0, effset)
		if alEq(alHead(pr), alSym("evar")) {
			return []any{alCons(nil, alStr(c0)), []any{alTail(pr)}}
		} else {
			return []any{alCons([]any{alTail(pr)}, alStr(c0)), nil}
		}
	} else if pairp(c0) {
		res := xaParseCapListIn(c0, effset, nil, nil)
		caps := nth(0, res)
		evs := nth(1, res)
		if ((caps == nil) && (evs == nil)) {
			panic("Unknown capability annotation: empty capability list")
		} else {
			return []any{alCons(caps, xaFmtCapListLoop(c0, "(")), evs}
		}
	} else {
		panic("Unknown capability annotation: invalid capability spec")
	}
}

// Peels leading `requires`, `ensures`, and `decreases` contract clauses off a function body.
func xaSplitDefunContracts(body any, reqs any, enss any, decs any) any {
	if (pairp(body) && pairp(alTail(body))) {
		form := alHead(body)
		if (pairp(form) && symbolp(alHead(form))) {
			hn := stringDowncase(alStr(alHead(form)))
			if alEqual(hn, "requires") {
				return xaSplitDefunContracts(alTail(body), xaAppendFast(reqs, alTail(form)), enss, decs)
			} else if alEqual(hn, "ensures") {
				return xaSplitDefunContracts(alTail(body), reqs, xaAppendFast(enss, alTail(form)), decs)
			} else if alEqual(hn, "decreases") {
				return xaSplitDefunContracts(alTail(body), reqs, enss, xaAppendFast(decs, alTail(form)))
			} else {
				return []any{reqs, enss, decs, body}
			}
		} else {
			return []any{reqs, enss, decs, body}
		}
	} else {
		return []any{reqs, enss, decs, body}
	}
}

// Wraps a return expression in runtime `ensures` checks triggering `__xa_contract_fail` on failure.
func xaWrapEnsuresLoop(revs any, fname any, acc any) any {
	if (revs == nil) {
		return acc
	} else {
		msg := alCat("Contract violation: ensures in ", fname)
		nacc := []any{alSym("if"), alHead(revs), acc, []any{alSym("__xa_contract_fail"), msg}}
		return xaWrapEnsuresLoop(alTail(revs), fname, nacc)
	}
}

// Wraps a function body in runtime `requires` precondition checks triggering `__xa_contract_fail`.
func xaWrapRequiresLoop(revs any, fname any, acc any) any {
	if (revs == nil) {
		return acc
	} else {
		msg := alCat("Contract violation: requires in ", fname)
		nacc := []any{alSym("if"), alHead(revs), acc, []any{alSym("__xa_contract_fail"), msg}}
		return xaWrapRequiresLoop(alTail(revs), fname, nacc)
	}
}

// Wraps a function body in runtime non-negativity checks for `decreases` termination measures.
func xaWrapDecreasesLoop(revs any, fname any, acc any) any {
	if (revs == nil) {
		return acc
	} else {
		msg := alCat("Contract violation: decreases < 0 in ", fname)
		nacc := []any{
			alSym("if"),
			[]any{alSym("__xa_contract_nonnegative"), alHead(revs), 0},
			acc,
			[]any{alSym("__xa_contract_fail"), msg},
		}
		return xaWrapDecreasesLoop(alTail(revs), fname, nacc)
	}
}

// Generates `(result __xa_cr1 ... __xa_cr<N-1>)` binder names for multi-value `ensures` contract checks.
func xaContractResultNames(n any, idx any, acc any) any {
	if (idx >= n) {
		return reverse(acc)
	} else {
		return xaContractResultNames(
			n,
			alWrap((idx + 1)),
			alCons(func() any { if (idx == 0) { return alSym("result") }; return alSym(alCat("__xa_cr", alStr(idx))) }(), acc),
		)
	}
}

// Emits a persistent vector update through the builtin closure, never the FBIP updater.
// The predicate and nonempty guard make the same-element update total on valid input.
func xaCcCopyVec(v any, base any) any {
	pred := alSym(alCat("__xa_b_", alCat(base, "p")))
	lenop := alSym(alCat("__xa_b_", alCat(base, "-len")))
	refop := alSym(alCat("__xa_b_", alCat(base, "-ref")))
	setop := alSym(alCat("__xa_b_", alCat(base, "-set")))
	idx := func() any { if alEqual(base, "vec") { return []any{alSym("if"), []any{alSym("__xa_b_fx>"), []any{lenop, v}, 1}, 1, 0} }; return 0 }()
	return []any{
		alSym("if"),
		[]any{alSym("and"), []any{pred, v}, []any{alSym("__xa_b_fx>"), []any{lenop, v}, 0}},
		[]any{alSym("__xa_b_funcall"), setop, v, idx, []any{refop, v, idx}},
		v,
	}
}

// Copy the body input, leaving the original handle in scope for `ensures`. Persistent insertion and
// deletion of a fresh identity key give the body a new HAMT header; its older shared nodes are not FBIP-owned.
func xaCcCopyMap(v any) any {
	key := alSym("__xa_cc_key")
	return []any{
		alSym("if"),
		[]any{alSym("__xa_b_mapp"), v},
		[]any{
			alSym("let"),
			[]any{[]any{key, []any{alSym("lambda"), nil, nil}}},
			[]any{
				alSym("__xa_b_map-del"),
				[]any{alSym("__xa_b_funcall"), alSym("__xa_b_map-put"), v, key, nil},
				key,
			},
		},
		v,
	}
}

// Recognizes a contract snapshot wrapper tag `(cc-copy <param-sym>)` carrying the original parameter symbol.
func xaCcCopyTagP(tag any) any {
	return (pairp(tag) &&
		alEq(alHead(tag), alSym("cc-copy")) &&
		pairp(alTail(tag)) &&
		symbolp(nth(1, tag)))
}

// Tests whether parameter name `s` is already in a small provenance list `xs`.
func xaCcStrMemP(s any, xs any) any {
	if (xs == nil) {
		return nil
	} else if alEqual(s, alHead(xs)) {
		return true
	} else {
		return xaCcStrMemP(s, alTail(xs))
	}
}

// Unions two parameter-provenance string lists without duplicates.
func xaCcPsetUnion(a any, b any) any {
	if (a == nil) {
		return b
	} else if (b == nil) {
		return a
	} else if alTruthy(xaCcStrMemP(alHead(a), b)) {
		return xaCcPsetUnion(alTail(a), b)
	} else {
		return xaCcPsetUnion(alTail(a), alCons(alHead(a), b))
	}
}

// Marks every parameter name in provenance list `ps` as potentially mutated in AVL set `mut`.
func xaCcMutMark(ps any, mut any) any {
	if (ps == nil) {
		return mut
	} else {
		return xaCcMutMark(alTail(ps), xaAvlPut(alHead(ps), true, mut))
	}
}

// Initializes provenance env mapping each `!T` parameter name to `(name)` and non-unique params to `nil`.
func xaCcMutInitEnv(params any, pu any, env any) any {
	if (params == nil) {
		return env
	} else {
		nm := alStr(alHead(params))
		u := func() any { if pairp(pu) { return alHead(pu) }; return nil }()
		rpu := func() any { if pairp(pu) { return alTail(pu) }; return nil }()
		return xaCcMutInitEnv(
			alTail(params),
			rpu,
			xaAvlPut(nm, func() any { if alTruthy(u) { return []any{nm} }; return nil }(), env),
		)
	}
}

// Shadows a list of local binder symbols in provenance `env` by mapping each to `nil`.
func xaCcMutShadowSyms(syms any, env any) any {
	if (syms == nil) {
		return env
	} else {
		return xaCcMutShadowSyms(alTail(syms), xaAvlPut(alStr(alHead(syms)), nil, env))
	}
}

// Marks parameter provenances for every argument passed to a callee's `!T` parameter slot.
func xaCcMutMarkCall(pvals any, pu any, mut any) any {
	if ((pvals == nil) || (pu == nil)) {
		return mut
	} else {
		mut1 := func() any { if alTruthy(alHead(pu)) { return xaCcMutMark(alHead(pvals), mut) }; return mut }()
		return xaCcMutMarkCall(alTail(pvals), alTail(pu), mut1)
	}
}

// Evaluates a sequence of forms in the contract mutation-provenance scan, forwarding only the final provenance.
func xaCcMutSeq(forms any, env any, mut any, kstk any, state any) any {
	if (forms == nil) {
		return xaCcMutCont(nil, mut, kstk, state)
	} else if (alTail(forms) == nil) {
		return xaCcMutEval(alHead(forms), env, mut, kstk, state)
	} else {
		return xaCcMutEval(
			alHead(forms),
			env,
			mut,
			alCons([]any{alSym("seq"), alTail(forms), env}, kstk),
			state,
		)
	}
}

// Starts parallel `let` provenance evaluation, binding all evaluated RHS provenances before scanning `body`.
func xaCcMutEvalLet(bnds any, body any, oenv any, cenv any, mut any, kstk any, state any) any {
	if (bnds == nil) {
		return xaCcMutSeq(body, cenv, mut, kstk, state)
	} else {
		b0 := alHead(bnds)
		if ((pairp(b0) == nil) || (pairp(alTail(b0)) == nil)) {
			return xaCcMutEvalLet(alTail(bnds), body, oenv, cenv, mut, kstk, state)
		} else {
			return xaCcMutEval(
				nth(1, b0),
				oenv,
				mut,
				alCons([]any{alSym("let-bnd"), alStr(xaMacBndVar(b0)), alTail(bnds), body, oenv, cenv}, kstk),
				state,
			)
		}
	}
}

// Starts sequential `let*` provenance evaluation, extending `cenv` after each binding RHS.
func xaCcMutEvalLetstar(bnds any, body any, cenv any, mut any, kstk any, state any) any {
	if (bnds == nil) {
		return xaCcMutSeq(body, cenv, mut, kstk, state)
	} else {
		b0 := alHead(bnds)
		if ((pairp(b0) == nil) || (pairp(alTail(b0)) == nil)) {
			return xaCcMutEvalLetstar(alTail(bnds), body, cenv, mut, kstk, state)
		} else {
			return xaCcMutEval(
				nth(1, b0),
				cenv,
				mut,
				alCons([]any{alSym("letstar-bnd"), alStr(xaMacBndVar(b0)), alTail(bnds), body, cenv}, kstk),
				state,
			)
		}
	}
}

// Evaluates `cond` clauses in the mutation-provenance scan, unioning all arm provenances.
func xaCcMutEvalCond(cls any, env any, acc any, mut any, kstk any, state any) any {
	if (cls == nil) {
		return xaCcMutCont(acc, mut, kstk, state)
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			return xaCcMutEvalCond(alTail(cls), env, acc, mut, kstk, state)
		} else {
			return xaCcMutEval(
				alHead(cl),
				env,
				mut,
				alCons([]any{alSym("cond-tst"), cl, alTail(cls), env, acc}, kstk),
				state,
			)
		}
	}
}

// Evaluates `case` clauses in the mutation-provenance scan, unioning all arm provenances.
func xaCcMutEvalCase(cls any, env any, acc any, mut any, kstk any, state any) any {
	if (cls == nil) {
		return xaCcMutCont(acc, mut, kstk, state)
	} else {
		cl := alHead(cls)
		if ((pairp(cl) == nil) || (pairp(alTail(cl)) == nil)) {
			return xaCcMutEvalCase(alTail(cls), env, acc, mut, kstk, state)
		} else {
			return xaCcMutSeq(
				alTail(cl),
				env,
				mut,
				alCons([]any{alSym("case-cl"), alTail(cls), env, acc}, kstk),
				state,
			)
		}
	}
}

// Evaluates `or` operands left-to-right in the mutation-provenance scan, unioning their provenances.
func xaCcMutEvalOr(args any, env any, acc any, mut any, kstk any, state any) any {
	if (args == nil) {
		return xaCcMutCont(acc, mut, kstk, state)
	} else {
		return xaCcMutEval(
			alHead(args),
			env,
			mut,
			alCons([]any{alSym("or-arg"), alTail(args), env, acc}, kstk),
			state,
		)
	}
}

// Applies callee `!T` parameter and FBIP updater mutation effects once all call arguments are evaluated.
func xaCcMutFinishCall(hn any, pvals any, env any, mut any, kstk any, state any) any {
	isBi := xaBiAliasP(hn)
	bhn := func() any { if alTruthy(isBi) { return xaBiName(hn) }; return hn }()
	funs := nth(0, state)
	if ((isBi == nil) && (!(xaSbHasP(hn, env) == nil))) {
		return xaCcMutCont(nil, mut, kstk, state)
	} else {
		frec := func() any {
			if alTruthy(isBi) {
				return nil
			} else {
				fh0 := xaSbGetVal(hn, funs)
				if (fh0 == nil) {
					return xaSbGetVal(stringDowncase(hn), funs)
				} else {
					return fh0
				}
			}
		}()
		if (!(frec == nil)) {
			utbl := nth(1, state)
			uhit := xaUqUtblGet(hn, utbl)
			pu := func() any { if ((uhit == nil) || (alTail(uhit) == nil)) { return nil }; return alHead(alTail(uhit)) }()
			mut1 := xaCcMutMarkCall(pvals, pu, mut)
			return xaCcMutCont(nil, mut1, kstk, state)
		} else {
			tidx := xaUqUpdTargetIdx(bhn, xaListLen(pvals))
			if (tidx >= 0) {
				tp := nth(tidx, pvals)
				return xaCcMutCont(tp, xaCcMutMark(tp, mut), kstk, state)
			} else if (alEqual(bhn, "send") && alEqual(xaListLen(pvals), 2)) {
				return xaCcMutCont(nil, xaCcMutMark(nth(1, pvals), mut), kstk, state)
			} else {
				return xaCcMutCont(nil, mut, kstk, state)
			}
		}
	}
}

// Explicit-stack provenance evaluator tracking which `!T` parameters reach an FBIP updater or `!T` callee slot.
func xaCcMutEval(expr any, env any, mut any, kstk any, state any) any {
	if ((expr == nil) || numberp(expr) || stringp(expr) || alEq(expr, true)) {
		return xaCcMutCont(nil, mut, kstk, state)
	} else if symbolp(expr) {
		return xaCcMutCont(xaSbGetVal(alStr(expr), env), mut, kstk, state)
	} else if (pairp(expr) == nil) {
		return xaCcMutCont(nil, mut, kstk, state)
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		if (symbolp(hd) == nil) {
			return xaCcMutSeq(expr, env, mut, alCons([]any{alSym("discard-nil")}, kstk), state)
		} else {
			hn := alStr(hd)
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit") || alEqual(hn, "function")) {
				return xaCcMutCont(nil, mut, kstk, state)
			} else if alEqual(hn, "__xa_uniq") {
				if pairp(alTail(args)) {
					return xaCcMutEval(nth(1, args), env, mut, kstk, state)
				} else {
					return xaCcMutCont(nil, mut, kstk, state)
				}
			} else if (alEqual(hn, "progn") || alEqual(hn, "with-arena") || alEqual(hn, "and")) {
				return xaCcMutSeq(args, env, mut, kstk, state)
			} else if alEqual(hn, "or") {
				return xaCcMutEvalOr(args, env, nil, mut, kstk, state)
			} else if alEqual(hn, "let") {
				if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
					return xaCcMutCont(nil, mut, kstk, state)
				} else {
					return xaCcMutEvalLet(alHead(args), alTail(args), env, env, mut, kstk, state)
				}
			} else if alEqual(hn, "let*") {
				if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
					return xaCcMutCont(nil, mut, kstk, state)
				} else {
					return xaCcMutEvalLetstar(alHead(args), alTail(args), env, mut, kstk, state)
				}
			} else if alEqual(hn, "mv-let") {
				if ((pairp(args) == nil) || (pairp(alTail(args)) == nil) || (pairp(alTail(alTail(args))) == nil)) {
					return xaCcMutCont(nil, mut, kstk, state)
				} else {
					return xaCcMutEval(
						nth(1, args),
						env,
						mut,
						alCons([]any{alSym("mvlet"), alHead(args), alTail(alTail(args)), env}, kstk),
						state,
					)
				}
			} else if alEqual(hn, "lambda") {
				if (pairp(args) == nil) {
					return xaCcMutCont(nil, mut, kstk, state)
				} else {
					lh := xaParseLambdaHdr(args)
					lenv := xaCcMutShadowSyms(nth(1, lh), env)
					return xaCcMutSeq(nth(4, lh), lenv, mut, alCons([]any{alSym("discard-nil")}, kstk), state)
				}
			} else if alEqual(hn, "__xa_while") {
				return xaCcMutSeq(args, env, mut, alCons([]any{alSym("discard-nil")}, kstk), state)
			} else if alEqual(hn, "__xa_setq") {
				if pairp(alTail(args)) {
					return xaCcMutEval(nth(1, args), env, mut, kstk, state)
				} else {
					return xaCcMutCont(nil, mut, kstk, state)
				}
			} else if alEqual(hn, "if") {
				argc := xaListLen(args)
				if ((argc < 2) || (argc > 3)) {
					return xaCcMutSeq(args, env, mut, alCons([]any{alSym("discard-nil")}, kstk), state)
				} else {
					return xaCcMutEval(
						alHead(args),
						env,
						mut,
						alCons([]any{
							alSym("if-thn"),
							nth(1, args),
							func() any { if alEqual(argc, 3) { return nth(2, args) }; return nil }(),
							alEqual(argc, 3),
							env,
						}, kstk),
						state,
					)
				}
			} else if alEqual(hn, "cond") {
				return xaCcMutEvalCond(args, env, nil, mut, kstk, state)
			} else if alEqual(hn, "case") {
				if (pairp(args) == nil) {
					return xaCcMutCont(nil, mut, kstk, state)
				} else {
					return xaCcMutEval(
						alHead(args),
						env,
						mut,
						alCons([]any{alSym("case-key"), alTail(args), env}, kstk),
						state,
					)
				}
			} else if (alEqual(hn, "catch-return") ||
				alEqual(hn, "return-val") ||
				alEqual(hn, "values") ||
				alEqual(hn, "__xa_par_run") ||
				alEqual(hn, "__xa_future") ||
				alEqual(hn, "__xa_par_vec") ||
				alEqual(hn, "__xa_par_ref")) {
				return xaCcMutSeq(args, env, mut, alCons([]any{alSym("discard-nil")}, kstk), state)
			} else if (args == nil) {
				return xaCcMutFinishCall(hn, nil, env, mut, kstk, state)
			} else {
				return xaCcMutEval(
					alHead(args),
					env,
					mut,
					alCons([]any{alSym("call-arg"), hn, nil, alTail(args), env}, kstk),
					state,
				)
			}
		}
	}
}

// Continuation machine for `xa-cc-mut-eval`, returning `(provenance . mutated-param-set)` when `kstk` empties.
func xaCcMutCont(pval any, mut any, kstk any, state any) any {
	if (kstk == nil) {
		return alCons(pval, mut)
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alHead(fr)
		if alEq(kind, alSym("seq")) {
			return xaCcMutSeq(nth(1, fr), nth(2, fr), mut, rem, state)
		} else if alEq(kind, alSym("discard-nil")) {
			return xaCcMutCont(nil, mut, rem, state)
		} else if alEq(kind, alSym("let-bnd")) {
			nenv := xaAvlPut(nth(1, fr), pval, nth(5, fr))
			return xaCcMutEvalLet(nth(2, fr), nth(3, fr), nth(4, fr), nenv, mut, rem, state)
		} else if alEq(kind, alSym("letstar-bnd")) {
			nenv := xaAvlPut(nth(1, fr), pval, nth(4, fr))
			return xaCcMutEvalLetstar(nth(2, fr), nth(3, fr), nenv, mut, rem, state)
		} else if alEq(kind, alSym("mvlet")) {
			nenv := xaCcMutShadowSyms(nth(1, fr), nth(3, fr))
			return xaCcMutSeq(nth(2, fr), nenv, mut, rem, state)
		} else if alEq(kind, alSym("if-thn")) {
			return xaCcMutEval(
				nth(1, fr),
				nth(4, fr),
				mut,
				alCons([]any{alSym("if-els"), nth(2, fr), nth(3, fr), nth(4, fr)}, rem),
				state,
			)
		} else if alEq(kind, alSym("if-els")) {
			if alTruthy(nth(2, fr)) {
				return xaCcMutEval(nth(1, fr), nth(3, fr), mut, alCons([]any{alSym("if-done"), pval}, rem), state)
			} else {
				return xaCcMutCont(pval, mut, rem, state)
			}
		} else if alEq(kind, alSym("if-done")) {
			return xaCcMutCont(xaCcPsetUnion(nth(1, fr), pval), mut, rem, state)
		} else if alEq(kind, alSym("cond-tst")) {
			cl := nth(1, fr)
			if pairp(alTail(cl)) {
				return xaCcMutSeq(
					alTail(cl),
					nth(3, fr),
					mut,
					alCons([]any{alSym("cond-arm"), nth(2, fr), nth(3, fr), nth(4, fr)}, rem),
					state,
				)
			} else {
				return xaCcMutEvalCond(nth(2, fr), nth(3, fr), xaCcPsetUnion(nth(4, fr), pval), mut, rem, state)
			}
		} else if alEq(kind, alSym("cond-arm")) {
			return xaCcMutEvalCond(nth(1, fr), nth(2, fr), xaCcPsetUnion(nth(3, fr), pval), mut, rem, state)
		} else if alEq(kind, alSym("case-key")) {
			return xaCcMutEvalCase(nth(1, fr), nth(2, fr), nil, mut, rem, state)
		} else if alEq(kind, alSym("case-cl")) {
			return xaCcMutEvalCase(nth(1, fr), nth(2, fr), xaCcPsetUnion(nth(3, fr), pval), mut, rem, state)
		} else if alEq(kind, alSym("or-arg")) {
			return xaCcMutEvalOr(nth(1, fr), nth(2, fr), xaCcPsetUnion(nth(3, fr), pval), mut, rem, state)
		} else {
			ndone := alCons(pval, nth(2, fr))
			todo := nth(3, fr)
			env := nth(4, fr)
			if (todo == nil) {
				return xaCcMutFinishCall(nth(1, fr), reverse(ndone), env, mut, rem, state)
			} else {
				return xaCcMutEval(
					alHead(todo),
					env,
					mut,
					alCons([]any{alSym("call-arg"), nth(1, fr), ndone, alTail(todo), env}, rem),
					state,
				)
			}
		}
	}
}

// Checks whether any unique parameter appearing free in `ensures` was consumed in the body.
func xaCcAnyConsumedFreeP(params any, pu any, dead any, free any, uid any) any {
	if ((params == nil) || (pu == nil)) {
		return nil
	} else if (alTruthy(alHead(pu)) &&
		alTruthy(xaUqDeadHasP(uid, dead)) &&
		alTruthy(xaSbHasP(alStr(alHead(params)), free))) {
		return true
	} else {
		return xaCcAnyConsumedFreeP(alTail(params), alTail(pu), dead, free, alWrap((uid + 1)))
	}
}

// Give the body a private input when it may mutate a handle, keeping the original alive for `ensures`.
// Non-mutating moves only rebind ownership so pointer identity `(eq result p)` is preserved.
func xaCcCopyBind(p any, base any, copyP any) any {
	v := alSym("__xa_cc_input")
	borrow := []any{alSym("__xa_uniq"), nil, p, alSym("cc-borrow")}
	input := func() any {
		if alTruthy(copyP) {
			return []any{
				alSym("let"),
				[]any{[]any{v, borrow}},
				func() any { if alEqual(base, "map") { return xaCcCopyMap(v) }; return xaCcCopyVec(v, base) }(),
			}
		} else {
			return borrow
		}
	}()
	return []any{p, []any{alSym("__xa_uniq"), base, input, []any{alSym("cc-copy"), p}}}
}

// Rebind postcondition inputs as shared. Even an update in a predicate must not mutate the original
// handle or any HAMT nodes the body retained from it.
func xaCcSharedBinds(copies any, acc any) any {
	if (copies == nil) {
		return reverse(acc)
	} else {
		p := alHead(alHead(copies))
		return xaCcSharedBinds(
			alTail(copies),
			alCons([]any{p, []any{alSym("__xa_uniq"), nil, p, alSym("cc-borrow")}}, acc),
		)
	}
}

// Copies only array/map values that may be mutated in place; non-mutating moves and direct returns only rebind ownership.
// Postconditions still see the entry value and run after the body, in their original order.
func xaCcCopyBindsLoop(params any, pu any, dead any, val any, free any, mut any, uid any, acc any) any {
	if ((params == nil) || (pu == nil)) {
		return reverse(acc)
	} else {
		p := alHead(params)
		base := alHead(pu)
		ps := alStr(p)
		consumed := xaUqDeadHasP(uid, dead)
		returned := (pairp(val) && alEq(alHead(val), alSym("uvar")) && alEqual(uid, nth(2, val)))
		copyP := (!(xaSbHasP(ps, mut) == nil))
		next := func() any { if (alTruthy(base) && (alTruthy(consumed) || alTruthy(returned)) && alTruthy(xaSbHasP(ps, free))) { return alCons(xaCcCopyBind(p, base, copyP), acc) }; return acc }()
		return xaCcCopyBindsLoop(alTail(params), alTail(pu), dead, val, free, mut, alWrap((uid + 1)), next)
	}
}

// Reuse the affine checker (including lexical shadowing and callee ownership) to detect moves and
// potential in-place mutations in the body.
func xaCcCopyBinds(fname any, params any, pu any, enss any, body any, results any, state any) any {
	if (pu == nil) {
		return nil
	} else {
		pset := xaO2UniqParamNames(params, pu, nil)
		bnd := xaSymSetAddList(results, nil)
		free := alHead(xaFreeVarsLoop(xaPushExprsWith(bnd, nil, enss), pset, nil, nil))
		if (xaCcAnyFreeP(params, pu, free) == nil) {
			return nil
		} else {
			bp := xaUqBindParams(params, pu, nil, 1)
			env := []any{alHead(bp), 0, 0, 0}
			r := xaUqEvalSeq(
				body,
				env,
				alCons(nil, nil),
				alTail(bp),
				nil,
				[]any{nth(0, state), nth(1, state), nth(2, state), fname, nth(3, state)},
			)
			dead := nth(1, r)
			mut := func() any { if alTruthy(xaCcAnyConsumedFreeP(params, pu, dead, free, 1)) { return alTail(xaCcMutSeq(body, xaCcMutInitEnv(params, pu, nil), nil, nil, state)) }; return nil }()
			return xaCcCopyBindsLoop(params, pu, dead, alHead(r), free, mut, 1, nil)
		}
	}
}

// Skip the ownership walk when no unique parameter appears free in a postcondition.
func xaCcAnyFreeP(params any, pu any, free any) any {
	if ((params == nil) || (pu == nil)) {
		return nil
	} else if (alTruthy(alHead(pu)) && alTruthy(xaSbHasP(alStr(alHead(params)), free))) {
		return true
	} else {
		return xaCcAnyFreeP(alTail(params), alTail(pu), free)
	}
}

// Lower runtime checks without moving postcondition evaluation across the body, guards, or earlier clauses.
func xaWrapContractsMvUq(fname any, reqs any, enss any, decs any, body any, retcnt any, copies any, runiq any) any {
	body1 := func() any {
		if (enss == nil) {
			return body
		} else {
			bexpr0 := func() any { if (alTail(body) == nil) { return alHead(body) }; return alCons(alSym("let"), alCons(nil, body)) }()
			ncap := func() any { if (retcnt > 8) { return 8 }; return retcnt }()
			results := func() any { if (ncap <= 1) { return nil }; return xaContractResultNames(ncap, 0, nil) }()
			input := func() any { if (copies == nil) { return bexpr0 }; return []any{alSym("let"), copies, bexpr0} }()
			bexpr := func() any { if ((ncap <= 1) && (!(runiq == nil))) { return []any{alSym("__xa_uniq"), runiq, input} }; return input }()
			retExpr := func() any { if (ncap <= 1) { return alSym("result") }; return alCons(alSym("values"), results) }()
			checks0 := xaWrapEnsuresLoop(reverse(enss), fname, retExpr)
			checks := func() any { if (copies == nil) { return checks0 }; return []any{alSym("let"), xaCcSharedBinds(copies, nil), checks0} }()
			if (ncap <= 1) {
				return []any{[]any{alSym("let"), []any{[]any{alSym("result"), bexpr}}, checks}}
			} else {
				return []any{[]any{alSym("mv-let"), results, bexpr, checks}}
			}
		}
	}()
	body2 := func() any {
		if (decs == nil) {
			return body1
		} else {
			inner1 := func() any { if (alTail(body1) == nil) { return alHead(body1) }; return alCons(alSym("let"), alCons(nil, body1)) }()
			return []any{xaWrapDecreasesLoop(reverse(decs), fname, inner1)}
		}
	}()
	if (reqs == nil) {
		return body2
	} else {
		inner2 := func() any { if (alTail(body2) == nil) { return alHead(body2) }; return alCons(alSym("let"), alCons(nil, body2)) }()
		return []any{xaWrapRequiresLoop(reverse(reqs), fname, inner2)}
	}
}

// Checks whether any typed parameter default expression contains macro/sugar forms needing expansion.
func xaMacParamsNeedP(ps any) any {
	if (ps == nil) {
		return nil
	} else {
		p := alHead(ps)
		if (pairp(p) && pairp(alTail(p)) && pairp(alTail(alTail(p)))) {
			if alTruthy(xaMacHasMatchLoop([]any{nth(2, p)})) {
				return true
			} else {
				return xaMacParamsNeedP(alTail(ps))
			}
		} else {
			return xaMacParamsNeedP(alTail(ps))
		}
	}
}

// Checks whether a compound return-type or refinement expression contains sugar forms needing expansion.
func xaMacRetNeedsP(hasret any, rawret any) any {
	if (hasret == nil) {
		return nil
	} else if pairp(rawret) {
		return xaMacHasMatchLoop([]any{rawret})
	} else {
		return nil
	}
}

// Whole-program fast path deciding whether the struct/data/match/sugar expansion pass can be skipped.
func xaMacTopNeedsP(forms any) any {
	if (forms == nil) {
		return nil
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if (alEqual(hn, "defstruct") ||
				alEqual(hn, "struct") ||
				alEqual(hn, "data") ||
				alEqual(hn, "type") ||
				alEqual(hn, "trait") ||
				alEqual(hn, "impl") ||
				alEqual(hn, "def") ||
				alEqual(hn, "def-") ||
				alEqual(hn, "__xa_mod_priv_meta") ||
				alEqual(hn, "__xa_mod_top")) {
				return true
			} else if (alEqual(hn, "export") ||
				alEqual(hn, "extern-c") ||
				alEqual(hn, "export-c") ||
				alEqual(hn, "__xa_type_meta") ||
				alEqual(hn, "__xa_struct_meta") ||
				alEqual(hn, "__xa_data_meta")) {
				return xaMacTopNeedsP(alTail(forms))
			} else if (alEqual(hn, "defun") || alEqual(hn, "defun-local")) {
				sig := xaSplitDefunSig(alTail(alTail(alTail(f))))
				if (pairp(nth(1, f)) ||
					alTruthy(xaMacHasMatchLoop(nth(4, sig))) ||
					alTruthy(nth(2, sig)) ||
					alTruthy(xaMacParamsNeedP(nth(2, f))) ||
					alTruthy(xaMacRetNeedsP(alHead(sig), nth(1, sig)))) {
					return true
				} else {
					return xaMacTopNeedsP(alTail(forms))
				}
			} else if alTruthy(xaMacHasMatchLoop([]any{f})) {
				return true
			} else {
				return xaMacTopNeedsP(alTail(forms))
			}
		} else if alTruthy(xaMacHasMatchLoop([]any{f})) {
			return true
		} else {
			return xaMacTopNeedsP(alTail(forms))
		}
	}
}

// Extracts the field name symbol from a bare `f` or typed `(f T)` struct/variant field specification.
func xaMacFieldName(spec any) any {
	if pairp(spec) {
		return alHead(spec)
	} else {
		return spec
	}
}

// Extracts and normalizes a field's optional type annotation within the active type and generic scope.
func xaMacFieldTypeIn(spec any, stbl any, tpset any) any {
	if (pairp(spec) && pairp(alTail(spec))) {
		_vchk := xaChkNotValuesType(nth(1, spec))
		return xaNormTypeIn(nth(1, spec), stbl, nil, tpset, nil)
	} else {
		return 0
	}
}

// Rejects a `(values ...)` annotation on a parameter, binder or field: it is only valid as a function return type.
func xaChkNotValuesType(rawt any) any {
	if (pairp(rawt) && symbolp(alHead(rawt)) && alEqual(stringDowncase(alStr(alHead(rawt))), "values")) {
		panic(alCat("Type error: (values ...) is only allowed as a return type, got ", formatSexp(rawt)))
	} else {
		return true
	}
}

// Heuristic identifying type expressions in 2-element lists to disambiguate `(defstruct S (x T))` vs
// `(defstruct S (x y))`.
func xaMacFieldTexprPIn(texpr any, stbl any, tpset any) any {
	if alTruthy(xaIsTypeExprLoop([]any{alCons(texpr, nil)}, stbl, nil, tpset, nil, true)) {
		return true
	} else if (pairp(texpr) && alTruthy(xaProperListP(texpr)) && symbolp(alHead(texpr))) {
		return true
	} else if symbolp(texpr) {
		nm := stringDowncase(alStr(texpr))
		if (stringFind(nm, "/", 0) >= 0) {
			return true
		} else if (!(stbl == nil)) {
			return ((!(xaSbHasP(nm, stbl) == nil)) ||
				(!(xaSbHasP(alCat("__data_type:", nm), stbl) == nil)) ||
				(!(xaSbHasP(alCat("__typ_decl:", nm), stbl) == nil)))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Extracts field specs from either `(defstruct S (f1 f2))` or `(defstruct S (f1 T1) (f2 T2))` syntax.
func xaMacStructFieldsInWith(form any, stbl any, tpset any) any {
	r2 := alTail(alTail(form))
	if (r2 == nil) {
		return nil
	} else {
		f0 := alHead(r2)
		if (alTail(r2) == nil) {
			if (f0 == nil) {
				return nil
			} else if pairp(f0) {
				if (symbolp(alHead(f0)) &&
					pairp(alTail(f0)) &&
					(alTail(alTail(f0)) == nil) &&
					alTruthy(xaMacFieldTexprPIn(nth(1, f0), stbl, tpset))) {
					return r2
				} else {
					return f0
				}
			} else {
				return r2
			}
		} else {
			return r2
		}
	}
}

// Deterministic polynomial hash (mod 100000) seeding an ADT's variant discriminant base tag.
func xaDataStrHash(s any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaDataStrHash(s, (i + 1), n, alMod(((acc * 31) + alAt(s, i)), 100000))
	}
}

// Linear-probing allocator assigning each ADT a collision-free 64-tag discriminant range starting at 1000.
func xaDataAllocBaseLoop(h any, cnt any, stbl any) any {
	if (cnt >= 100000) {
		panic("Data error: exhausted ADT tag space")
	} else {
		base := (1000 + (h * 64))
		if (xaSbHasP(alCat("__data_base:", alStr(base)), stbl) == nil) {
			return base
		} else {
			return xaDataAllocBaseLoop(alMod((h + 1), 100000), (cnt + 1), stbl)
		}
	}
}

// Allocates a unique base integer tag for an ADT from its lowercased name. Under separate compilation the linker pins
// the base (`__data_base_pin:<name>`, seeded from `__xa_data_base`) to the whole-program allocation, failing closed if
// another type already holds that base in this unit.
func xaDataAllocBaseTag(tname any, stbl any) any {
	low := stringDowncase(tname)
	pin := xaAvlGet(alCat("__data_base_pin:", low), stbl)
	if (pin == nil) {
		return xaDataAllocBaseLoop(xaDataStrHash(low, 0, alLen(low), 7), 0, stbl)
	} else {
		owner := xaAvlGet(alCat("__data_base:", alStr(alTail(pin))), stbl)
		if (owner == nil) {
			return alTail(pin)
		} else {
			panic(alCat("Data error: pinned ADT tag base ", alCat(alStr(alTail(pin)), alCat(" of ", alCat(low, alCat(" is taken by ", alTail(owner)))))))
		}
	}
}

// Collects and validates normalized field types for a struct or ADT variant.
func xaMacStructFtypesIn(fields any, stbl any, tpset any, acc any) any {
	if (fields == nil) {
		return reverse(acc)
	} else {
		return xaMacStructFtypesIn(
			alTail(fields),
			stbl,
			tpset,
			alCons(xaMacFieldTypeIn(alHead(fields), stbl, tpset), acc),
		)
	}
}

// Collects raw surface field type expressions for generic instantiation and static typechecking.
func xaMacStructRawftypes(fields any, acc any) any {
	if (fields == nil) {
		return reverse(acc)
	} else {
		sp := alHead(fields)
		rt := func() any { if (pairp(sp) && pairp(alTail(sp))) { return nth(1, sp) }; return 0 }()
		return xaMacStructRawftypes(alTail(fields), alCons(rt, acc))
	}
}

// Validates that every struct/variant field spec is either a bare symbol or a 2-element
// proper list `(field type)` with a symbol name, rejecting malformed or duplicate fields.
func xaMacValidateFields(fields any, pfx any, ctx any, seen any) any {
	if (fields == nil) {
		return true
	} else if (!pairp(fields)) {
		panic(alCat(pfx, alCat(": malformed field list in ", ctx)))
	} else {
		sp := alHead(fields)
		if (!(symbolp(sp) ||
			(pairp(sp) && symbolp(alHead(sp)) && pairp(alTail(sp)) && (alTail(alTail(sp)) == nil)))) {
			panic(alCat(pfx, alCat(": invalid field specification in ", ctx)))
		} else {
			fnm := stringDowncase(alStr(func() any { if pairp(sp) { return alHead(sp) }; return sp }()))
			if (!(xaSbHasP(fnm, seen) == nil)) {
				panic(alCat(pfx, alCat(": duplicate field name ", alCat(fnm, alCat(" in ", ctx)))))
			} else {
				return xaMacValidateFields(alTail(fields), pfx, ctx, xaSbPut(fnm, true, seen))
			}
		}
	}
}

// Validates up to 64 ADT variants (forbidding `nil`/`t`/`_`) and constructs variant tag and field metadata.
func xaMacDataBuildVmetaIn(tname any, vars any, base any, idx any, acc any, racc any, stbl any, tpset any) any {
	if (vars == nil) {
		return alCons(reverse(acc), reverse(racc))
	} else if (!pairp(vars)) {
		panic(alCat("Data error: malformed data declaration in ", tname))
	} else if (idx >= 64) {
		panic(alCat("Data error: too many variants (max 64) in ", tname))
	} else {
		v := alHead(vars)
		if (!(symbolp(v) || (pairp(v) && alTruthy(xaProperListP(v)) && symbolp(alHead(v))))) {
			panic(alCat("Data error: invalid variant spec in ", tname))
		} else {
			vname := func() any { if symbolp(v) { return stringDowncase(alStr(v)) }; return stringDowncase(alStr(alHead(v))) }()
			if (alEqual(vname, "nil") || alEqual(vname, "t") || alEqual(vname, "_")) {
				panic(alCat("Data error: reserved variant name ", vname))
			} else {
				fspecs := func() any { if pairp(v) { return alTail(v) }; return nil }()
				_fchk := xaMacValidateFields(fspecs, "Data error", alCat(tname, alCat("/", vname)), nil)
				fnames := xaMacStructFnames(fspecs, nil)
				ftypes := xaMacStructFtypesIn(fspecs, stbl, tpset, nil)
				rawftypes := xaMacStructRawftypes(fspecs, nil)
				entry := []any{vname, (base + idx), fnames, ftypes}
				return xaMacDataBuildVmetaIn(
					tname,
					alTail(vars),
					base,
					(idx + 1),
					alCons(entry, acc),
					alCons(alCons(vname, rawftypes), racc),
					stbl,
					tpset,
				)
			}
		}
	}
}

// Registers every ADT variant in the macro table under `"__data_var:<vname>"`, rejecting duplicate variant names.
func xaMacDataPutVars(vmeta any, tname any, base any, allv any, stbl any) any {
	if (vmeta == nil) {
		return stbl
	} else {
		ent := alHead(vmeta)
		vname := alHead(ent)
		vkey := alCat("__data_var:", vname)
		if (!(xaSbHasP(vkey, stbl) == nil)) {
			panic(alCat("Data error: duplicate variant name ", vname))
		} else {
			tagk := nth(1, ent)
			fnames := nth(2, ent)
			ftypes := nth(3, ent)
			vrec := []any{tname, base, tagk, fnames, ftypes, allv}
			return xaMacDataPutVars(alTail(vmeta), tname, base, allv, xaAvlPut(vkey, vrec, stbl))
		}
	}
}

// Rejects a user `struct`/`data` name that is empty, starts with `!`, or is a builtin type name, which annotations
// would never resolve to (`i64` stays the builtin) yet generated constructors and guards would silently use.
func xaChkUserTypeName(nm any, pfx any) any {
	if (alEqual(alLen(nm), 0) || alEqual(alAt(nm, 0), 33) || alTruthy(xaBuiltinTypeNameP(nm))) {
		panic(alCat(pfx, alCat(": cannot redefine builtin type ", nm)))
	} else {
		return true
	}
}

// Recognizes builtin names used in compiler-generated struct/ADT helpers that must switch to `__xa_b_*` if shadowed.
func xaMacShadBiP(nm any) any {
	return xaStrIn(
		nm,
		"vec",
		"vecp",
		"vec-len",
		"vec-ref",
		"vec-set",
		"eq",
		"fx=",
		"numberp",
		">=",
		"<",
		"error",
	)
}

// Marks a shadowed builtin name inside `stbl` so generated struct/ADT helpers emit its unshadowable `__xa_b_` alias.
func xaMacMarkShadBi(nm any, stbl any) any {
	if ((!(nm == nil)) && alTruthy(xaMacShadBiP(nm))) {
		return xaAvlPut(alCat("__shad_bi:", nm), true, stbl)
	} else {
		return stbl
	}
}

// Records accessor and updater names that can shadow builtins in generated helpers.
func xaMacMarkFieldShad(owner any, fields any, isstruct any, stbl any) any {
	if (pairp(fields) == nil) {
		return stbl
	} else {
		field := xaMacFieldName(alHead(fields))
		name := func() any { if symbolp(field) { return stringDowncase(alStr(field)) }; return nil }()
		s1 := func() any { if (name == nil) { return stbl }; return xaMacMarkShadBi(alCat(owner, alCat("-", name)), stbl) }()
		s2 := func() any { if (alTruthy(isstruct) && alTruthy(name)) { return xaMacMarkShadBi(alCat(owner, alCat("-with-", name)), s1) }; return s1 }()
		return xaMacMarkFieldShad(owner, alTail(fields), isstruct, s2)
	}
}

// Records variant constructor, predicate and accessor names that shadow generated helper builtins.
func xaMacMarkDataShad(vars any, stbl any) any {
	if (pairp(vars) == nil) {
		return stbl
	} else {
		v := alHead(vars)
		vs := func() any {
			if symbolp(v) {
				return stringDowncase(alStr(v))
			} else if (pairp(v) && symbolp(alHead(v))) {
				return stringDowncase(alStr(alHead(v)))
			} else {
				return nil
			}
		}()
		s1 := xaMacMarkShadBi(vs, stbl)
		s2 := func() any { if (vs == nil) { return s1 }; return xaMacMarkShadBi(alCat(vs, "-p"), s1) }()
		s3 := func() any { if (alTruthy(vs) && pairp(v)) { return xaMacMarkFieldShad(vs, alTail(v), nil, s2) }; return s2 }()
		return xaMacMarkDataShad(alTail(vars), s3)
	}
}

// Returns the builtin symbol `nm`, or its unshadowable `__xa_b_<nm>` alias whenever user code shadows `nm`.
func xaMacBiSym(nm any, stbl any) any {
	if (!(xaSbHasP(alCat("__shad_bi:", nm), stbl) == nil)) {
		return alSym(alCat("__xa_b_", nm))
	} else {
		return alSym(nm)
	}
}

// Pass 1 of type collection: registers struct/data headers, cross-module metas, and generic type params for
// mutual recursion.
func xaMacCollectHdrs(forms any, stbl any, alltp any) any {
	if (forms == nil) {
		return xaAvlPut("__all_tparams", alltp, stbl)
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f))) {
			hn := alStr(alHead(f))
			if (alEqual(hn, "defstruct") || alEqual(hn, "struct")) {
				if (pairp(alTail(f)) == nil) {
					panic("Struct error: expected struct name")
				} else {
					hinfo := xaParseTypeHdr(nth(1, f), "Struct error")
					nstr := nth(0, hinfo)
					_bchk := xaChkUserTypeName(nstr, "Struct error")
					_dupchk := func() any {
						if (!(xaSbHasP(alCat("__data_type:", nstr), stbl) == nil)) {
							panic(alCat("Struct error: type ", alCat(nstr, " conflicts with existing data type")))
						} else if (!(xaSbHasP(alCat("__typ_decl:", nstr), stbl) == nil)) {
							panic(alCat("Struct error: duplicate struct type ", nstr))
						} else {
							return true
						}
					}()
					ntparams := nth(1, hinfo)
					tparams := nth(2, hinfo)
					st1 := xaAvlPut(alCat("__typ_decl:", nstr), []any{nil, ntparams, tparams}, stbl)
					return xaMacCollectHdrs(alTail(forms), st1, xaStrListToAvl(tparams, alltp))
				}
			} else if alEqual(hn, "data") {
				if (pairp(alTail(f)) == nil) {
					panic("Data error: expected type name")
				} else {
					hinfo := xaParseTypeHdr(nth(1, f), "Data error")
					tname := nth(0, hinfo)
					_bchk := xaChkUserTypeName(tname, "Data error")
					ntparams := nth(1, hinfo)
					tparams := nth(2, hinfo)
					if (!(xaSbHasP(alCat("__data_type:", tname), stbl) == nil)) {
						panic(alCat("Data error: duplicate data type ", tname))
					} else if (!(xaSbHasP(alCat("__typ_decl:", tname), stbl) == nil)) {
						panic(alCat("Data error: type ", alCat(tname, " conflicts with existing struct type")))
					} else {
						base := xaDataAllocBaseTag(tname, stbl)
						st0 := xaAvlPut(alCat("__data_base:", alStr(base)), tname, stbl)
						st1 := xaAvlPut(alCat("__data_type:", tname), []any{tname, base, nil, ntparams, tparams, nil}, st0)
						st2 := xaAvlPut(alCat("__typ_decl:", tname), []any{true, ntparams, tparams}, st1)
						st3 := xaMacMarkDataShad(alTail(alTail(f)), st2)
						return xaMacCollectHdrs(alTail(forms), st3, xaStrListToAvl(tparams, alltp))
					}
				}
			} else if (alEqual(hn, "def") ||
				alEqual(hn, "defun") ||
				alEqual(hn, "def-") ||
				alEqual(hn, "defun-local")) {
				fnm := func() any { if pairp(alTail(f)) { return xaDefHdrName(nth(1, f)) }; return nil }()
				st1 := func() any { if (fnm == nil) { return stbl }; return xaMacMarkShadBi(stringDowncase(alStr(fnm)), stbl) }()
				return xaMacCollectHdrs(alTail(forms), st1, alltp)
			} else if alEqual(hn, "__xa_struct_meta") {
				nstr := nth(1, f)
				ntparams := func() any { if (pairp(alTail(alTail(alTail(alTail(f))))) && numberp(nth(4, f))) { return nth(4, f) }; return 0 }()
				tparams := func() any { if pairp(alTail(alTail(alTail(alTail(alTail(alTail(f))))))) { return nth(6, f) }; return nil }()
				st1 := xaAvlPut(alCat("__typ_decl:", nstr), []any{nil, ntparams, tparams}, stbl)
				return xaMacCollectHdrs(alTail(forms), st1, xaStrListToAvl(tparams, alltp))
			} else if alEqual(hn, "__xa_data_meta") {
				tname := nth(1, f)
				ntparams := func() any { if (pairp(alTail(alTail(alTail(alTail(f))))) && numberp(nth(4, f))) { return nth(4, f) }; return 0 }()
				tparams := func() any { if pairp(alTail(alTail(alTail(alTail(alTail(f)))))) { return nth(5, f) }; return nil }()
				st1 := xaAvlPut(alCat("__typ_decl:", tname), []any{true, ntparams, tparams}, stbl)
				return xaMacCollectHdrs(alTail(forms), st1, xaStrListToAvl(tparams, alltp))
			} else {
				return xaMacCollectHdrs(alTail(forms), stbl, alltp)
			}
		} else {
			return xaMacCollectHdrs(alTail(forms), stbl, alltp)
		}
	}
}

// Pass 2 of type collection: validates struct fields and ADT variants against all headers and fills the macro table.
func xaMacCollectBodies(forms any, stbl any) any {
	if (forms == nil) {
		return stbl
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f))) {
			hn := alStr(alHead(f))
			if (alEqual(hn, "defstruct") || alEqual(hn, "struct")) {
				_pchk := func() any { if (alTruthy(xaProperListP(f)) && pairp(alTail(f))) { return true }; return func() any { panic("Struct error: malformed struct form") }() }()
				hinfo := xaParseTypeHdr(nth(1, f), "Struct error")
				nstr := nth(0, hinfo)
				ntparams := nth(1, hinfo)
				tparams := nth(2, hinfo)
				tpset := xaStrListToAvl(tparams, nil)
				fields := xaMacStructFieldsInWith(f, stbl, tpset)
				_fchk := xaMacValidateFields(fields, "Struct error", nstr, nil)
				ftypes := xaMacStructFtypesIn(fields, stbl, tpset, nil)
				isf64raw := alAnd(alEqual(ntparams, 0), func() any { return xaTypAllF64FieldsP(ftypes) })
				isi64raw := func() any { if alTruthy(isf64raw) { return nil }; return alAnd(alEqual(ntparams, 0), func() any { return xaTypAllI64FieldsP(ftypes) }) }()
				rk := func() any {
					if alTruthy(isf64raw) {
						return alSym("f64")
					} else if alTruthy(isi64raw) {
						return alSym("i64")
					} else {
						return nil
					}
				}()
				tag := alSym(alCat("__struct_", nstr))
				nf := xaListLen(fields)
				st1 := xaMacMarkFieldShad(nstr, fields, true, stbl)
				st2 := func() any { if (rk == nil) { return st1 }; return xaAvlPut(alCat("__struct_raw:", nstr), rk, st1) }()
				return xaMacCollectBodies(alTail(forms), xaAvlPut(nstr, alCons(tag, nf), st2))
			} else if alEqual(hn, "data") {
				hinfo := xaParseTypeHdr(nth(1, f), "Data error")
				tname := nth(0, hinfo)
				ntparams := nth(1, hinfo)
				tparams := nth(2, hinfo)
				tpset := xaStrListToAvl(tparams, nil)
				drec := alTail(xaAvlGet(alCat("__data_type:", tname), stbl))
				base := nth(1, drec)
				vres := xaMacDataBuildVmetaIn(tname, alTail(alTail(f)), base, 0, nil, nil, stbl, tpset)
				vmeta := alHead(vres)
				rawvars := alTail(vres)
				__th_1 := stbl
				__th_2 := xaAvlPut(
					alCat("__data_type:", tname),
					[]any{tname, base, vmeta, ntparams, tparams, rawvars},
					__th_1,
				)
				__th_3 := xaMacDataPutVars(vmeta, tname, base, vmeta, __th_2)
				return xaMacCollectBodies(alTail(forms), __th_3)
			} else {
				return xaMacCollectBodies(alTail(forms), stbl)
			}
		} else {
			return xaMacCollectBodies(alTail(forms), stbl)
		}
	}
}

// Two-pass entry point collecting all `defstruct`/`struct`/`data` declarations before macro expansion.
func xaMacCollectStructs(forms any, stbl any) any {
	st1 := xaMacCollectHdrs(forms, stbl, nil)
	return xaMacCollectBodies(forms, st1)
}

// Extracts the ordered list of field name symbols from a struct or variant field-spec list.
func xaMacStructFnames(fields any, acc any) any {
	if (fields == nil) {
		return reverse(acc)
	} else {
		return xaMacStructFnames(alTail(fields), alCons(xaMacFieldName(alHead(fields)), acc))
	}
}

// Converts struct/variant field specs into typed formal parameters for the generated constructor.
func xaMacStructMkParams(fields any, acc any) any {
	if (fields == nil) {
		return reverse(acc)
	} else {
		sp := alHead(fields)
		item := func() any { if (pairp(sp) && pairp(alTail(sp))) { return []any{alHead(sp), nth(1, sp)} }; return xaMacFieldName(sp) }()
		return xaMacStructMkParams(alTail(fields), alCons(item, acc))
	}
}

// Rebuilds a raw-i64 struct around one replacement so updaters use the constructor's signed-range checks.
func xaMacRawI64UpdateFields(i any, count any, updated any, acc any) any {
	if (i > count) {
		return reverse(acc)
	} else {
		return xaMacRawI64UpdateFields(
			(i + 1),
			count,
			updated,
			alCons(func() any { if alEqual(i, updated) { return alSym("nv") }; return []any{alSym("__xa_raw_i64_ref"), alSym("v"), i} }(), acc),
		)
	}
}

// Wraps a generated struct/ADT function name with generic type parameters when `tpsyms` is non-empty.
func xaMacGenHdr(sym0 any, tpsyms any) any {
	if (tpsyms == nil) {
		return sym0
	} else {
		return alCons(sym0, tpsyms)
	}
}

// Collects the `!e` effect-parameter symbols of a generated type header, in declaration order.
func xaMacGenEffSyms(tpsyms any, acc any) any {
	if (tpsyms == nil) {
		return reverse(acc)
	} else {
		return xaMacGenEffSyms(
			alTail(tpsyms),
			func() any { if stringp(xaEffTokenName(alHead(tpsyms))) { return alCons(alHead(tpsyms), acc) }; return acc }(),
		)
	}
}

// Capability annotation a generated struct/ADT helper carries: the type's own effect parameters, so an
// effect-carrying field may be constructed, read, or updated without `!dyn`; `nil` when there are none.
func xaMacGenCaps(tpsyms any) any {
	es := xaMacGenEffSyms(tpsyms, nil)
	if (es == nil) {
		return nil
	} else if (alTail(es) == nil) {
		return alHead(es)
	} else {
		return es
	}
}

// Builds one generated struct/ADT helper `defun` with a return type, inserting the effect-parameter
// capability annotation only when the type declares effect parameters. Used for the helpers that BIND an
// effect-carrying field value (constructors and updaters), whose parameter would otherwise escape into the
// built value without a declared effect variable.
func xaMacGenDefun(sym0 any, tpsyms any, params any, rett any, body any) any {
	caps := xaMacGenCaps(tpsyms)
	if (caps == nil) {
		return []any{alSym("defun"), xaMacGenHdr(sym0, tpsyms), params, alSym("->"), rett, body}
	} else {
		return []any{alSym("defun"), xaMacGenHdr(sym0, tpsyms), params, alSym("->"), rett, caps, body}
	}
}

// Builds one generated struct/ADT READER `defun` (a field accessor) with a return type and no capability
// annotation: reading a field is pure even when the type carries effect parameters, so
// `(def get-name ((r (Router !io))) -> str (Router-name r))` stays a pure function. The `!e` parameters stay
// in the header so the field type may still name them, which keeps CALLING the extracted callback checked.
func xaMacGenDefunPure(sym0 any, tpsyms any, params any, rett any, body any) any {
	return []any{alSym("defun"), xaMacGenHdr(sym0, tpsyms), params, alSym("->"), rett, body}
}

// Generates typed `<struct>-<field>` accessor and `<struct>-with-<field>` updater `defun`s using raw or boxed ops.
func xaMacStructFieldFns(nstr any, ptsym any, tpsyms any, fields any, idx any, accop any, setop any, tag any, nf any, acc any) any {
	if (fields == nil) {
		return acc
	} else {
		sp := alHead(fields)
		fstr := stringDowncase(alStr(xaMacFieldName(sp)))
		accsym := alSym(alCat(nstr, alCat("-", fstr)))
		updsym := alSym(alCat(nstr, alCat("-with-", fstr)))
		hastyp := (pairp(sp) && pairp(alTail(sp)))
		accfn := func() any {
			if alTruthy(hastyp) {
				return xaMacGenDefunPure(
					accsym,
					tpsyms,
					[]any{[]any{alSym("v"), ptsym}},
					nth(1, sp),
					[]any{accop, alSym("v"), idx},
				)
			} else {
				return []any{
					alSym("defun"),
					xaMacGenHdr(accsym, tpsyms),
					[]any{[]any{alSym("v"), ptsym}},
					[]any{accop, alSym("v"), idx},
				}
			}
		}()
		updBody := func() any { if alEq(accop, alSym("__xa_raw_i64_ref")) { return alCons(alSym("__xa_raw_i64_struct"), alCons([]any{alSym("quote"), tag}, xaMacRawI64UpdateFields(1, nf, idx, nil))) }; return []any{setop, alSym("v"), idx, alSym("nv")} }()
		updfn := func() any {
			if alTruthy(hastyp) {
				return xaMacGenDefun(
					updsym,
					tpsyms,
					[]any{[]any{alSym("v"), ptsym}, []any{alSym("nv"), nth(1, sp)}},
					ptsym,
					updBody,
				)
			} else {
				return []any{
					alSym("defun"),
					xaMacGenHdr(updsym, tpsyms),
					[]any{[]any{alSym("v"), ptsym}, alSym("nv")},
					alSym("->"),
					ptsym,
					updBody,
				}
			}
		}()
		return xaMacStructFieldFns(
			nstr,
			ptsym,
			tpsyms,
			alTail(fields),
			(idx + 1),
			accop,
			setop,
			tag,
			nf,
			alCons(updfn, alCons(accfn, acc)),
		)
	}
}

// Expands `defstruct`/`struct` into `__xa_struct_meta`, constructor (raw-f64/raw-i64 when eligible),
// predicate, and accessors.
func xaMacExpandDefstruct(form any, stbl any, acc any) any {
	hdr := nth(1, form)
	hinfo := xaParseTypeHdr(hdr, "Struct error")
	nstr := nth(0, hinfo)
	ntparams := nth(1, hinfo)
	tparams := nth(2, hinfo)
	tpsyms := func() any { if pairp(hdr) { return alTail(hdr) }; return nil }()
	tpset := xaStrListToAvl(tparams, nil)
	fields := xaMacStructFieldsInWith(form, stbl, tpset)
	tag := alSym(alCat("__struct_", nstr))
	nf := xaListLen(fields)
	fnames := xaMacStructFnames(fields, nil)
	ftypes := xaMacStructFtypesIn(fields, stbl, tpset, nil)
	rawftypes := xaMacStructRawftypes(fields, nil)
	ptsym := hdr
	isf64raw := alAnd(alEqual(ntparams, 0), func() any { return xaTypAllF64FieldsP(ftypes) })
	isi64raw := func() any { if alTruthy(isf64raw) { return nil }; return alAnd(alEqual(ntparams, 0), func() any { return xaTypAllI64FieldsP(ftypes) }) }()
	vrefop := xaMacBiSym("vec-ref", stbl)
	vsetop := xaMacBiSym("vec-set", stbl)
	accop := func() any {
		if alTruthy(isf64raw) {
			return alSym("__xa_raw_f64_ref")
		} else if alTruthy(isi64raw) {
			return alSym("__xa_raw_i64_ref")
		} else {
			return vrefop
		}
	}()
	mkop := func() any {
		if alTruthy(isf64raw) {
			return alSym("__xa_raw_f64_struct")
		} else if alTruthy(isi64raw) {
			return alSym("__xa_raw_i64_struct")
		} else {
			return xaMacBiSym("vec", stbl)
		}
	}()
	metafn := []any{alSym("__xa_struct_meta"), nstr, nf, ftypes, ntparams, rawftypes, tparams}
	mp := xaSplitModPrefix(nstr)
	mksym := alSym(alCat(alHead(mp), alCat("make-", alTail(mp))))
	predsym := alSym(alCat(nstr, "-p"))
	mkparams := xaMacStructMkParams(fields, nil)
	mkbody := alCons(mkop, alCons([]any{alSym("quote"), tag}, fnames))
	mkfn := xaMacGenDefun(mksym, tpsyms, mkparams, ptsym, mkbody)
	predbody := func() any {
		if alTruthy(isf64raw) {
			return []any{alSym("__xa_raw_f64_struct_p"), alSym("v"), nf, []any{alSym("quote"), tag}}
		} else if alTruthy(isi64raw) {
			return []any{alSym("__xa_raw_i64_struct_p"), alSym("v"), nf, []any{alSym("quote"), tag}}
		} else {
			return []any{
				alSym("and"),
				[]any{alSym("__xa_plain_vec_p"), alSym("v")},
				[]any{
					alSym("and"),
					[]any{xaMacBiSym("fx=", stbl), []any{xaMacBiSym("vec-len", stbl), alSym("v")}, (nf + 1)},
					[]any{xaMacBiSym("eq", stbl), []any{vrefop, alSym("v"), 0}, []any{alSym("quote"), tag}},
				},
			}
		}
	}()
	predfn := []any{alSym("defun"), predsym, []any{alSym("v")}, alSym("->"), alSym("bool"), predbody}
	return xaMacStructFieldFns(
		nstr,
		ptsym,
		tpsyms,
		fields,
		1,
		accop,
		vsetop,
		tag,
		nf,
		alCons(predfn, alCons(mkfn, alCons(metafn, acc))),
	)
}

// Generates tag-and-length-checked `<variant>-<field>` accessor `defun`s for each field of an ADT variant.
func xaMacDataFieldFns(vname any, tsym any, tpsyms any, tagk any, nf any, fspecs any, idx any, tpset any, stbl any, acc any) any {
	if (fspecs == nil) {
		return acc
	} else {
		sp := alHead(fspecs)
		fstr := stringDowncase(alStr(xaMacFieldName(sp)))
		accsym := alSym(alCat(vname, alCat("-", fstr)))
		ftyp := xaMacFieldTypeIn(sp, nil, tpset)
		rawt := func() any { if (pairp(sp) && pairp(alTail(sp))) { return nth(1, sp) }; return nil }()
		istv := ((!(tpset == nil)) && symbolp(rawt) && (!(xaSbHasP(stringDowncase(alStr(rawt)), tpset) == nil)))
		hastyp := alAnd(
			pairp(sp),
			func() any {
				return alAnd(
					pairp(alTail(sp)),
					func() any {
						return alOr((!(alEqual(ftyp, 0))), func() any { return alOr(istv, func() any { return pairp(rawt) }) })
					},
				)
			},
		)
		vrefop := xaMacBiSym("vec-ref", stbl)
		chk := []any{
			alSym("if"),
			[]any{
				alSym("and"),
				[]any{xaMacBiSym("vecp", stbl), alSym("x")},
				[]any{
					alSym("and"),
					[]any{xaMacBiSym("fx=", stbl), []any{xaMacBiSym("vec-len", stbl), alSym("x")}, (nf + 1)},
					[]any{xaMacBiSym("eq", stbl), []any{vrefop, alSym("x"), 0}, tagk},
				},
			},
			[]any{vrefop, alSym("x"), idx},
			[]any{
				alSym("__xa_b_error"),
				alCat("ADT accessor tag mismatch: ", alCat(vname, alCat("-", fstr))),
			},
		}
		accfn := func() any { if alTruthy(hastyp) { return xaMacGenDefunPure(accsym, tpsyms, []any{[]any{alSym("x"), tsym}}, rawt, chk) }; return []any{alSym("defun"), xaMacGenHdr(accsym, tpsyms), []any{[]any{alSym("x"), tsym}}, chk} }()
		return xaMacDataFieldFns(
			vname,
			tsym,
			tpsyms,
			tagk,
			nf,
			alTail(fspecs),
			(idx + 1),
			tpset,
			stbl,
			alCons(accfn, acc),
		)
	}
}

// Generates variant constructors, `<variant>-p` predicates, and field accessors for all variants of an ADT.
func xaMacDataExpandVars(vars any, tsym any, tpsyms any, base any, idx any, tpset any, stbl any, acc any) any {
	if (vars == nil) {
		return acc
	} else {
		v := alHead(vars)
		vname := func() any { if symbolp(v) { return stringDowncase(alStr(v)) }; return stringDowncase(alStr(alHead(v))) }()
		fspecs := func() any { if symbolp(v) { return nil }; return alTail(v) }()
		tagk := (base + idx)
		m := xaListLen(fspecs)
		fnames := xaMacStructFnames(fspecs, nil)
		mkparams := xaMacStructMkParams(fspecs, nil)
		vsym := alSym(vname)
		vpredsym := alSym(alCat(vname, "-p"))
		mkbody := func() any { if (m == 0) { return []any{alSym("__xa_vec_lit"), tagk} }; return alCons(xaMacBiSym("vec", stbl), alCons(tagk, fnames)) }()
		mkfn := xaMacGenDefun(vsym, tpsyms, mkparams, tsym, mkbody)
		vpredfn := []any{
			alSym("defun"),
			vpredsym,
			[]any{alSym("x")},
			alSym("->"),
			alSym("bool"),
			[]any{
				alSym("if"),
				[]any{xaMacBiSym("vecp", stbl), alSym("x")},
				[]any{
					alSym("if"),
					[]any{xaMacBiSym("fx=", stbl), []any{xaMacBiSym("vec-len", stbl), alSym("x")}, (m + 1)},
					[]any{xaMacBiSym("eq", stbl), []any{xaMacBiSym("vec-ref", stbl), alSym("x"), 0}, tagk},
					nil,
				},
				nil,
			},
		}
		acc1 := xaMacDataFieldFns(
			vname,
			tsym,
			tpsyms,
			tagk,
			m,
			fspecs,
			1,
			tpset,
			stbl,
			alCons(vpredfn, alCons(mkfn, acc)),
		)
		return xaMacDataExpandVars(alTail(vars), tsym, tpsyms, base, (idx + 1), tpset, stbl, acc1)
	}
}

// Expands a `data` ADT declaration into `__xa_data_meta`, tag-range predicate `<type>-p`, and all variant helpers.
func xaMacExpandData(form any, stbl any, acc any) any {
	hdr := nth(1, form)
	hinfo := xaParseTypeHdr(hdr, "Data error")
	tname := nth(0, hinfo)
	dhit := xaAvlGet(alCat("__data_type:", tname), stbl)
	drec := alTail(dhit)
	base := nth(1, drec)
	vmeta := nth(2, drec)
	ntparams := nth(3, drec)
	tparams := nth(4, drec)
	tpsyms := func() any { if pairp(hdr) { return alTail(hdr) }; return nil }()
	rawvars := nth(5, drec)
	tpset := xaStrListToAvl(tparams, nil)
	nvars := xaListLen(vmeta)
	tsym := hdr
	predsym := alSym(alCat(tname, "-p"))
	metafn := []any{alSym("__xa_data_meta"), tname, base, vmeta, ntparams, tparams, rawvars}
	geop := xaMacBiSym(">=", stbl)
	predfn := []any{
		alSym("defun"),
		predsym,
		[]any{alSym("x")},
		alSym("->"),
		alSym("bool"),
		[]any{
			alSym("if"),
			[]any{xaMacBiSym("vecp", stbl), alSym("x")},
			[]any{
				alSym("if"),
				[]any{geop, []any{xaMacBiSym("vec-len", stbl), alSym("x")}, 1},
				[]any{
					alSym("let"),
					[]any{[]any{alSym("__dt"), []any{xaMacBiSym("vec-ref", stbl), alSym("x"), 0}}},
					[]any{
						alSym("if"),
						[]any{xaMacBiSym("numberp", stbl), alSym("__dt")},
						[]any{
							alSym("if"),
							[]any{geop, alSym("__dt"), base},
							[]any{xaMacBiSym("<", stbl), alSym("__dt"), (base + nvars)},
							nil,
						},
						nil,
					},
				},
				nil,
			},
			nil,
		},
	}
	return xaMacDataExpandVars(
		alTail(alTail(form)),
		tsym,
		tpsyms,
		base,
		0,
		tpset,
		stbl,
		alCons(predfn, alCons(metafn, acc)),
	)
}

// Wraps multiple forms in `progn`, returning `nil` or the single form directly when no wrapper is needed.
func xaMacMkProgn(xs any) any {
	if (xs == nil) {
		return nil
	} else if (alTail(xs) == nil) {
		return alHead(xs)
	} else {
		return alCons(alSym("progn"), xs)
	}
}

// Right-folds a reversed list of test expressions into nested binary `(and ...)` forms.
func xaMacMkAndLoop(rxs any, acc any) any {
	if (rxs == nil) {
		return acc
	} else {
		return xaMacMkAndLoop(alTail(rxs), []any{alSym("and"), alHead(rxs), acc})
	}
}

// Conjoins pattern test expressions into nested `and` forms (`t` when empty).
func xaMacMkAnd(xs any) any {
	if (xs == nil) {
		return true
	} else if (alTail(xs) == nil) {
		return alHead(xs)
	} else {
		rxs := reverse(xs)
		return xaMacMkAndLoop(alTail(rxs), alHead(rxs))
	}
}

// Checks whether any disjunct is constant `t` so `xa-mac-mk-or` can collapse the whole disjunction to `t`.
func xaMacHasTrueP(xs any) any {
	if (xs == nil) {
		return nil
	} else if alEq(alHead(xs), true) {
		return true
	} else {
		return xaMacHasTrueP(alTail(xs))
	}
}

// Right-folds a reversed list of test expressions into nested binary `(or ...)` forms.
func xaMacMkOrLoop(rxs any, acc any) any {
	if (rxs == nil) {
		return acc
	} else {
		return xaMacMkOrLoop(alTail(rxs), []any{alSym("or"), alHead(rxs), acc})
	}
}

// Disjoins pattern test expressions into nested `or` forms, collapsing to `t` if any branch is trivially true.
func xaMacMkOr(xs any) any {
	if (xs == nil) {
		return nil
	} else if alTruthy(xaMacHasTrueP(xs)) {
		return true
	} else if (alTail(xs) == nil) {
		return alHead(xs)
	} else {
		rxs := reverse(xs)
		return xaMacMkOrLoop(alTail(rxs), alHead(rxs))
	}
}

// Right-folds reversed `(list ...)` pattern elements into nested `(cons ... nil)` patterns.
func xaMacDesugarListLoop(rpats any, acc any) any {
	if (rpats == nil) {
		return acc
	} else {
		return xaMacDesugarListLoop(alTail(rpats), []any{alSym("cons"), alHead(rpats), acc})
	}
}

// Lowers a `(list p1 ... pn)` match pattern into nested `cons` patterns.
func xaMacDesugarList(pats any) any {
	return xaMacDesugarListLoop(reverse(pats), nil)
}

// Tests whether a pattern atom is a binding variable (excluding wildcard `_` and literals `nil`, `t`); `else`
// binds like any name, only a bare top-level `else` clause head is a catch-all (`xa-mac-norm-top-else`).
func xaMacPatIsVarP(pat any) any {
	if (symbolp(pat) == nil) {
		return nil
	} else {
		nm := stringDowncase(alStr(pat))
		return ((!(alEqual(nm, "_"))) && (!(alEqual(nm, "nil"))) && (!(alEqual(nm, "t"))))
	}
}

// Explicit-stack walk testing whether a pattern contains any binding variables outside quoted literals.
func xaMacPatHasVarsLoop(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		p := alHead(stk)
		rem := alTail(stk)
		if alTruthy(xaMacPatIsVarP(p)) {
			return true
		} else if (pairp(p) == nil) {
			return xaMacPatHasVarsLoop(rem)
		} else {
			hd := alHead(p)
			if (symbolp(hd) &&
				(alEqual(stringDowncase(alStr(hd)), "quote") || alEqual(alStr(hd), "__xa_vec_lit"))) {
				return xaMacPatHasVarsLoop(rem)
			} else {
				return xaMacPatHasVarsLoop(xaRevPrepend(alTail(p), rem))
			}
		}
	}
}

// Predicate reporting whether a match pattern binds at least one variable.
func xaMacPatHasVarsP(pat any) any {
	return xaMacPatHasVarsLoop([]any{pat})
}

// The user-form preflight reserves __xa_ binders before match expansion.
// Generated tests and projections can therefore call __xa_b_ aliases directly.
// Pairs each vector, struct, or ADT subpattern with its `__xa_b_vec-ref` projection expression.
func xaMacPtVecItems(args any, vs any, idx any, acc any) any {
	if (args == nil) {
		return reverse(acc)
	} else {
		return xaMacPtVecItems(
			alTail(args),
			vs,
			(idx + 1),
			alCons(alCons(alHead(args), []any{alSym("__xa_b_vec-ref"), vs, idx}), acc),
		)
	}
}

// Pairs every alternative of an `or`-pattern with the same scrutinee symbol for test compilation.
func xaMacPtOrItems(args any, vs any, acc any) any {
	if (args == nil) {
		return reverse(acc)
	} else {
		return xaMacPtOrItems(alTail(args), vs, alCons(alCons(alHead(args), vs), acc))
	}
}

// Emits the tightest equality test (`__xa_b_null`, `__xa_b_eq` for symbols/fixnums, else `__xa_b_equal`)
// for a quote pattern.
func xaMacPtQuote(pat any, qv any, vexpr any) any {
	if (qv == nil) {
		return []any{alSym("__xa_b_null"), vexpr}
	} else if (symbolp(qv) || (numberp(qv) && alTruthy(xaFixnumFits(qv)))) {
		return []any{alSym("__xa_b_eq"), vexpr, pat}
	} else {
		return []any{alSym("__xa_b_equal"), vexpr, pat}
	}
}

// Explicit-stack continuation compiler lowering a `match` pattern to a boolean predicate over a scrutinee.
func xaMacPtEval(pat any, vexpr any, allowAdt any, kstk any, stbl any, gid any) any {
	if (pat == nil) {
		return xaMacPtCont([]any{alSym("__xa_b_null"), vexpr}, allowAdt, kstk, stbl, gid)
	} else if alEq(pat, true) {
		return xaMacPtCont(
			[]any{alSym("__xa_b_eq"), vexpr, []any{alSym("quote"), true}},
			allowAdt,
			kstk,
			stbl,
			gid,
		)
	} else if numberp(pat) {
		if alTruthy(xaFixnumFits(pat)) {
			return xaMacPtCont([]any{alSym("__xa_b_eq"), vexpr, pat}, allowAdt, kstk, stbl, gid)
		} else {
			return xaMacPtCont([]any{alSym("__xa_b_equal"), vexpr, pat}, allowAdt, kstk, stbl, gid)
		}
	} else if stringp(pat) {
		return xaMacPtCont([]any{alSym("__xa_b_equal"), vexpr, pat}, allowAdt, kstk, stbl, gid)
	} else if symbolp(pat) {
		nm := stringDowncase(alStr(pat))
		if alEqual(nm, "nil") {
			return xaMacPtCont([]any{alSym("__xa_b_null"), vexpr}, allowAdt, kstk, stbl, gid)
		} else if alEqual(nm, "t") {
			return xaMacPtCont(
				[]any{alSym("__xa_b_eq"), vexpr, []any{alSym("quote"), true}},
				allowAdt,
				kstk,
				stbl,
				gid,
			)
		} else {
			vhit := func() any { if alTruthy(allowAdt) { return xaAvlGet(alCat("__data_var:", nm), stbl) }; return nil }()
			if (vhit == nil) {
				return xaMacPtCont(true, allowAdt, kstk, stbl, gid)
			} else {
				vrec := alTail(vhit)
				nf := xaListLen(nth(3, vrec))
				if (!(alEqual(nf, 0))) {
					panic(alCat("Match error: variant ", alCat(nm, alCat(" expects ", alCat(alStr(nf), " fields, got 0")))))
				} else {
					tagk := nth(2, vrec)
					if symbolp(vexpr) {
						return xaMacPtCont(
							[]any{
								alSym("and"),
								[]any{alSym("__xa_b_vecp"), vexpr},
								[]any{
									alSym("and"),
									[]any{alSym("__xa_b_fx="), []any{alSym("__xa_b_vec-len"), vexpr}, 1},
									[]any{alSym("__xa_b_eq"), []any{alSym("__xa_b_vec-ref"), vexpr, 0}, tagk},
								},
							},
							allowAdt,
							kstk,
							stbl,
							gid,
						)
					} else {
						gp := xaMacGensym(gid)
						vs := alHead(gp)
						gid1 := alTail(gp)
						hdr := []any{
							alSym("and"),
							[]any{alSym("__xa_b_vecp"), vs},
							[]any{
								alSym("and"),
								[]any{alSym("__xa_b_fx="), []any{alSym("__xa_b_vec-len"), vs}, 1},
								[]any{alSym("__xa_b_eq"), []any{alSym("__xa_b_vec-ref"), vs, 0}, tagk},
							},
						}
						return xaMacPtCont(hdr, allowAdt, alCons([]any{2, vs, vexpr}, kstk), stbl, gid1)
					}
				}
			}
		}
	} else if (pairp(pat) == nil) {
		return xaMacPtCont([]any{alSym("__xa_b_equal"), vexpr, pat}, allowAdt, kstk, stbl, gid)
	} else {
		hd := alHead(pat)
		args := alTail(pat)
		if (symbolp(hd) == nil) {
			panic("match: invalid pattern")
		} else {
			hn := stringDowncase(alStr(hd))
			if alEqual(hn, "quote") {
				return xaMacPtCont(xaMacPtQuote(pat, alHead(args), vexpr), allowAdt, kstk, stbl, gid)
			} else if alEqual(hn, "__xa_vec_lit") {
				return xaMacPtCont([]any{alSym("__xa_b_equal"), vexpr, pat}, allowAdt, kstk, stbl, gid)
			} else if alEqual(hn, "list") {
				return xaMacPtEval(xaMacDesugarList(args), vexpr, allowAdt, kstk, stbl, gid)
			} else {
				return xaMacPtCompound(hn, args, vexpr, allowAdt, kstk, stbl, gid)
			}
		}
	}
}

// Hoists a non-symbol scrutinee into a fresh gensym before compiling compound pattern tests so it evaluates once.
func xaMacPtCompound(hn any, args any, vexpr any, allowAdt any, kstk any, stbl any, gid any) any {
	if symbolp(vexpr) {
		return xaMacPtCompoundSym(hn, args, vexpr, allowAdt, kstk, stbl, gid)
	} else {
		gp := xaMacGensym(gid)
		vs := alHead(gp)
		gid1 := alTail(gp)
		return xaMacPtCompoundSym(hn, args, vs, allowAdt, alCons([]any{2, vs, vexpr}, kstk), stbl, gid1)
	}
}

// Compiles structural predicates for `cons`, `vec`, `or`, struct, and ADT variant patterns with arity checking.
func xaMacPtCompoundSym(hn any, args any, vs any, allowAdt any, kstk any, stbl any, gid any) any {
	if alEqual(hn, "cons") {
		if (!(alEqual(xaListLen(args), 2))) {
			panic("match: cons pattern expects 2 args")
		} else {
			p1 := alHead(args)
			p2 := nth(1, args)
			fr := []any{
				0,
				[]any{[]any{alSym("__xa_b_pairp"), vs}},
				[]any{alCons(p2, []any{alSym("__xa_b_cdr"), vs})},
			}
			return xaMacPtEval(p1, []any{alSym("__xa_b_car"), vs}, allowAdt, alCons(fr, kstk), stbl, gid)
		}
	} else if alEqual(hn, "vec") {
		k := xaListLen(args)
		hdr := []any{
			alSym("and"),
			[]any{alSym("__xa_b_vecp"), vs},
			[]any{alSym("__xa_b_fx="), []any{alSym("__xa_b_vec-len"), vs}, k},
		}
		if (args == nil) {
			return xaMacPtCont(hdr, allowAdt, kstk, stbl, gid)
		} else {
			items := xaMacPtVecItems(args, vs, 0, nil)
			fr := []any{0, []any{hdr}, alTail(items)}
			return xaMacPtEval(alHead(alHead(items)), alTail(alHead(items)), allowAdt, alCons(fr, kstk), stbl, gid)
		}
	} else if alEqual(hn, "or") {
		if (args == nil) {
			return xaMacPtCont(nil, allowAdt, kstk, stbl, gid)
		} else {
			items := xaMacPtOrItems(args, vs, nil)
			fr := []any{1, nil, alTail(items)}
			return xaMacPtEval(alHead(alHead(items)), alTail(alHead(items)), allowAdt, alCons(fr, kstk), stbl, gid)
		}
	} else {
		shit := xaAvlGet(stringDowncase(hn), stbl)
		if (shit == nil) {
			vhit := xaAvlGet(alCat("__data_var:", stringDowncase(hn)), stbl)
			if (vhit == nil) {
				panic(alCat("match: unknown pattern head: ", hn))
			} else {
				vrec := alTail(vhit)
				tagk := nth(2, vrec)
				nf := xaListLen(nth(3, vrec))
				if (!(alEqual(xaListLen(args), nf))) {
					panic(alCat("Match error: variant ", alCat(stringDowncase(hn), alCat(" expects ", alCat(alStr(nf), alCat(" fields, got ", alStr(xaListLen(args))))))))
				} else {
					hdr := []any{
						alSym("and"),
						[]any{alSym("__xa_plain_vec_p"), vs},
						[]any{
							alSym("and"),
							[]any{alSym("__xa_b_fx="), []any{alSym("__xa_b_vec-len"), vs}, (nf + 1)},
							[]any{alSym("__xa_b_eq"), []any{alSym("__xa_b_vec-ref"), vs, 0}, tagk},
						},
					}
					if (args == nil) {
						return xaMacPtCont(hdr, allowAdt, kstk, stbl, gid)
					} else {
						items := xaMacPtVecItems(args, vs, 1, nil)
						fr := []any{0, []any{hdr}, alTail(items)}
						return xaMacPtEval(alHead(alHead(items)), alTail(alHead(items)), allowAdt, alCons(fr, kstk), stbl, gid)
					}
				}
			}
		} else {
			tag := alHead(alTail(shit))
			nf := alTail(alTail(shit))
			rhit := xaAvlGet(alCat("__struct_raw:", stringDowncase(hn)), stbl)
			rk := func() any { if (rhit == nil) { return nil }; return alTail(rhit) }()
			if (!(alEqual(xaListLen(args), nf))) {
				panic(alCat("match: wrong arity for struct ", hn))
			} else {
				hdr := func() any {
					if alEq(rk, alSym("f64")) {
						return []any{alSym("__xa_raw_f64_struct_p"), vs, nf, []any{alSym("quote"), tag}}
					} else if alEq(rk, alSym("i64")) {
						return []any{alSym("__xa_raw_i64_struct_p"), vs, nf, []any{alSym("quote"), tag}}
					} else {
						return []any{
							alSym("and"),
							[]any{alSym("__xa_plain_vec_p"), vs},
							[]any{
								alSym("and"),
								[]any{alSym("__xa_b_fx="), []any{alSym("__xa_b_vec-len"), vs}, (nf + 1)},
								[]any{alSym("__xa_b_eq"), []any{alSym("__xa_b_vec-ref"), vs, 0}, []any{alSym("quote"), tag}},
							},
						}
					}
				}()
				if (args == nil) {
					return xaMacPtCont(hdr, allowAdt, kstk, stbl, gid)
				} else {
					items := xaMacPtVecItems(args, vs, 1, nil)
					fr := []any{0, []any{hdr}, alTail(items)}
					return xaMacPtEval(alHead(alHead(items)), alTail(alHead(items)), allowAdt, alCons(fr, kstk), stbl, gid)
				}
			}
		}
	}
}

// Continuation handler for `xa-mac-pt-eval` combining tests with `and`, `or`, or hoisted scrutinee `let` bindings.
func xaMacPtCont(val any, allowAdt any, kstk any, stbl any, gid any) any {
	if (kstk == nil) {
		return alCons(val, gid)
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alHead(fr)
		if alEqual(kind, 0) {
			done := nth(1, fr)
			todo := nth(2, fr)
			ndone := func() any { if alEq(val, true) { return done }; return alCons(val, done) }()
			if (todo == nil) {
				return xaMacPtCont(xaMacMkAnd(reverse(ndone)), allowAdt, rem, stbl, gid)
			} else {
				nxt := alHead(todo)
				return xaMacPtEval(
					alHead(nxt),
					alTail(nxt),
					allowAdt,
					alCons([]any{0, ndone, alTail(todo)}, rem),
					stbl,
					gid,
				)
			}
		} else if alEqual(kind, 1) {
			done := nth(1, fr)
			todo := nth(2, fr)
			ndone := alCons(val, done)
			if (todo == nil) {
				return xaMacPtCont(xaMacMkOr(reverse(ndone)), allowAdt, rem, stbl, gid)
			} else {
				nxt := alHead(todo)
				return xaMacPtEval(
					alHead(nxt),
					alTail(nxt),
					allowAdt,
					alCons([]any{1, ndone, alTail(todo)}, rem),
					stbl,
					gid,
				)
			}
		} else {
			vs := nth(1, fr)
			vexpr := nth(2, fr)
			wrapped := func() any { if alEq(val, true) { return true }; return []any{alSym("let"), []any{[]any{vs, vexpr}}, val} }()
			return xaMacPtCont(wrapped, allowAdt, rem, stbl, gid)
		}
	}
}

// Pushes variable-bearing vector/struct/variant subpatterns onto the binding worklist with `__xa_b_vec-ref`
// projections.
func xaMacPbPushVec(pats any, vs any, idx any, stk any) any {
	if (pats == nil) {
		return stk
	} else {
		p := alHead(pats)
		nstk := func() any { if alTruthy(xaMacPatHasVarsP(p)) { return alCons(alCons(p, []any{alSym("__xa_b_vec-ref"), vs, idx}), stk) }; return stk }()
		return xaMacPbPushVec(alTail(pats), vs, (idx - 1), nstk)
	}
}

// Explicit-stack extractor producing `let*` variable bindings from a matched pattern without re-testing structure.
func xaMacPbLoop(stk any, allowAdt any, bnds any, stbl any, gid any) any {
	if (stk == nil) {
		return alCons(reverse(bnds), gid)
	} else {
		top := alHead(stk)
		rem := alTail(stk)
		p := alHead(top)
		ve := alTail(top)
		if alTruthy(func() any { if alTruthy(xaMacPatIsVarP(p)) { return ((allowAdt == nil) || (xaSbHasP(alCat("__data_var:", stringDowncase(alStr(p))), stbl) == nil)) }; return nil }()) {
			return xaMacPbLoop(rem, allowAdt, alCons([]any{p, ve}, bnds), stbl, gid)
		} else if (pairp(p) == nil) {
			return xaMacPbLoop(rem, allowAdt, bnds, stbl, gid)
		} else {
			hd := alHead(p)
			args := alTail(p)
			if (symbolp(hd) == nil) {
				return xaMacPbLoop(rem, allowAdt, bnds, stbl, gid)
			} else {
				hn := stringDowncase(alStr(hd))
				if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit") || alEqual(hn, "or")) {
					return xaMacPbLoop(rem, allowAdt, bnds, stbl, gid)
				} else if alEqual(hn, "list") {
					return xaMacPbLoop(alCons(alCons(xaMacDesugarList(args), ve), rem), allowAdt, bnds, stbl, gid)
				} else if (xaMacPatHasVarsP(p) == nil) {
					return xaMacPbLoop(rem, allowAdt, bnds, stbl, gid)
				} else {
					return xaMacPbCompound(hn, args, ve, rem, allowAdt, bnds, stbl, gid)
				}
			}
		}
	}
}

// Binds a non-symbol projection expression to a gensym before destructuring its subpatterns.
func xaMacPbCompound(hn any, args any, ve any, rem any, allowAdt any, bnds any, stbl any, gid any) any {
	if symbolp(ve) {
		return xaMacPbCompoundSym(hn, args, ve, rem, allowAdt, bnds, stbl, gid)
	} else {
		gp := xaMacGensym(gid)
		vs := alHead(gp)
		gid1 := alTail(gp)
		return xaMacPbCompoundSym(hn, args, vs, rem, allowAdt, alCons([]any{vs, ve}, bnds), stbl, gid1)
	}
}

// Dispatches subpattern binding extraction for `cons`, `vec`, struct, and ADT variant patterns.
func xaMacPbCompoundSym(hn any, args any, vs any, rem any, allowAdt any, bnds any, stbl any, gid any) any {
	if alEqual(hn, "cons") {
		p1 := alHead(args)
		p2 := nth(1, args)
		s1 := func() any { if alTruthy(xaMacPatHasVarsP(p2)) { return alCons(alCons(p2, []any{alSym("__xa_b_cdr"), vs}), rem) }; return rem }()
		s2 := func() any { if alTruthy(xaMacPatHasVarsP(p1)) { return alCons(alCons(p1, []any{alSym("__xa_b_car"), vs}), s1) }; return s1 }()
		return xaMacPbLoop(s2, allowAdt, bnds, stbl, gid)
	} else if alEqual(hn, "vec") {
		k := xaListLen(args)
		s1 := xaMacPbPushVec(reverse(args), vs, (k - 1), rem)
		return xaMacPbLoop(s1, allowAdt, bnds, stbl, gid)
	} else {
		shit := xaAvlGet(stringDowncase(hn), stbl)
		if (shit == nil) {
			vhit := xaAvlGet(alCat("__data_var:", stringDowncase(hn)), stbl)
			if (vhit == nil) {
				return xaMacPbLoop(rem, allowAdt, bnds, stbl, gid)
			} else {
				nf := xaListLen(nth(3, alTail(vhit)))
				s1 := xaMacPbPushVec(reverse(args), vs, nf, rem)
				return xaMacPbLoop(s1, allowAdt, bnds, stbl, gid)
			}
		} else {
			nf := alTail(alTail(shit))
			s1 := xaMacPbPushVec(reverse(args), vs, nf, rem)
			return xaMacPbLoop(s1, allowAdt, bnds, stbl, gid)
		}
	}
}

// Wraps a match arm body in a `let*` for all bindings of an `or`-free pattern (no-op when no variables are bound).
func xaMacBindSimple(pat any, vsym any, allowAdt any, body any, stbl any, gid any) any {
	if (xaMacPatHasVarsP(pat) == nil) {
		return alCons(body, gid)
	} else {
		res := xaMacPbLoop([]any{alCons(pat, vsym)}, allowAdt, nil, stbl, gid)
		bnds := alHead(res)
		gid1 := alTail(res)
		if (bnds == nil) {
			return alCons(body, gid1)
		} else {
			return alCons([]any{alSym("let*"), bnds, body}, gid1)
		}
	}
}

// Rewrites a bare top-level `else` clause head to the non-binding wildcard `_` (in every `match` and
// `recv-match`); an `else` nested inside a pattern stays an ordinary binding variable.
func xaMacNormTopElse(pat any) any {
	if (symbolp(pat) && (!(pat == nil)) && alEqual(stringDowncase(alStr(pat)), "else")) {
		return alSym("_")
	} else {
		return pat
	}
}

// Splits a `match` clause `(pat [:when guard] body...)` into `(pat has-guard guard body)` and validates its shape.
func xaMacSplitMatchClause(cl any) any {
	if ((pairp(cl) == nil) || (xaMacProperListP(cl) == nil)) {
		panic("Match error: invalid match clause")
	} else {
		pat := xaMacNormTopElse(alHead(cl))
		crest := alTail(cl)
		if (pairp(crest) &&
			symbolp(alHead(crest)) &&
			alEqual(stringDowncase(alStr(alHead(crest))), ":when")) {
			if (pairp(alTail(crest)) == nil) {
				panic("Match error: :when expects guard expression")
			} else if (pairp(alTail(alTail(crest))) == nil) {
				panic("Match error: missing body after :when guard")
			} else {
				return []any{pat, true, nth(1, crest), alTail(alTail(crest))}
			}
		} else {
			return []any{pat, nil, true, crest}
		}
	}
}

// Checks whether every key in a list is present in an AVL set for `or`-pattern binder equality verification.
func xaMacAvlSubsetP(ks any, b any) any {
	if (ks == nil) {
		return true
	} else if (xaSbHasP(alHead(ks), b) == nil) {
		return nil
	} else {
		return xaMacAvlSubsetP(alTail(ks), b)
	}
}

// Tests whether two AVL variable sets contain identical keys.
func xaMacAvlSetEqP(a any, b any) any {
	la := func() any { if (a == nil) { return 0 }; return alLen(a) }()
	lb := func() any { if (b == nil) { return 0 }; return alLen(b) }()
	if (!(la == lb)) {
		return nil
	} else if (la == 0) {
		return true
	} else {
		return xaMacAvlSubsetP(mapKeys(a), b)
	}
}

// Distinguishes a pattern binding variable from a nullary ADT variant constructor name.
func xaMacPatVarSymP(p any, allowAdt any, stbl any) any {
	if alTruthy(xaMacPatIsVarP(p)) {
		if alTruthy(allowAdt) {
			return (xaSbHasP(alCat("__data_var:", stringDowncase(alStr(p))), stbl) == nil)
		} else {
			return true
		}
	} else {
		return nil
	}
}

// Collects the AVL set of variables bound by a pattern (sampling the first alternative of each `or`-pattern).
func xaMacPatFlatVarsLoop(stk any, allowAdt any, stbl any, vset any) any {
	if (stk == nil) {
		return vset
	} else {
		p := alHead(stk)
		rem := alTail(stk)
		if alTruthy(xaMacPatVarSymP(p, allowAdt, stbl)) {
			return xaMacPatFlatVarsLoop(rem, allowAdt, stbl, xaAvlPut(stringDowncase(alStr(p)), alStr(p), vset))
		} else if (pairp(p) == nil) {
			return xaMacPatFlatVarsLoop(rem, allowAdt, stbl, vset)
		} else {
			hd := alHead(p)
			if (symbolp(hd) == nil) {
				return xaMacPatFlatVarsLoop(rem, allowAdt, stbl, vset)
			} else {
				hn := stringDowncase(alStr(hd))
				if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
					return xaMacPatFlatVarsLoop(rem, allowAdt, stbl, vset)
				} else if alEqual(hn, "or") {
					if pairp(alTail(p)) {
						return xaMacPatFlatVarsLoop(alCons(alHead(alTail(p)), rem), allowAdt, stbl, vset)
					} else {
						return xaMacPatFlatVarsLoop(rem, allowAdt, stbl, vset)
					}
				} else {
					return xaMacPatFlatVarsLoop(xaRevPrepend(alTail(p), rem), allowAdt, stbl, vset)
				}
			}
		}
	}
}

// Prepends all values for the given key list from a map/tree onto the accumulator for `xa-mac-avl-vals-stk`.
func xaMacAvlValsCollect(ks any, tr any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		return xaMacAvlValsCollect(alTail(ks), tr, alCons(alGet(tr, alHead(ks)), acc))
	}
}

// Explicit-stack traversal returning all values stored in an AVL tree.
func xaMacAvlValsStk(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		tr := alHead(stk)
		rem := alTail(stk)
		if (tr == nil) {
			return xaMacAvlValsStk(rem, acc)
		} else {
			return xaMacAvlValsStk(rem, xaMacAvlValsCollect(mapKeys(tr), tr, acc))
		}
	}
}

// Explicit-stack scan collecting the alternative lists of every `or`-subpattern for binder consistency checks.
func xaMacCollectOrsLoop(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		p := alHead(stk)
		rem := alTail(stk)
		if ((pairp(p) == nil) || (symbolp(alHead(p)) == nil)) {
			return xaMacCollectOrsLoop(rem, acc)
		} else {
			hn := stringDowncase(alStr(alHead(p)))
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
				return xaMacCollectOrsLoop(rem, acc)
			} else {
				nacc := func() any { if alEqual(hn, "or") { return alCons(alTail(p), acc) }; return acc }()
				return xaMacCollectOrsLoop(xaRevPrepend(alTail(p), rem), nacc)
			}
		}
	}
}

// Verifies every remaining alternative of an `or`-pattern binds the exact same variable set as the first.
func xaMacCheckOrAltsLoop(alts any, ref any, allowAdt any, stbl any) any {
	if (alts == nil) {
		return true
	} else {
		vi := xaMacPatFlatVarsLoop([]any{alHead(alts)}, allowAdt, stbl, nil)
		if alTruthy(xaMacAvlSetEqP(ref, vi)) {
			return xaMacCheckOrAltsLoop(alTail(alts), ref, allowAdt, stbl)
		} else {
			panic("Match error: or-pattern alternatives must bind identical variables")
		}
	}
}

// Validates one `or`-pattern is a non-empty proper list whose alternatives all bind identical variables.
func xaMacCheckOneOr(args any, allowAdt any, stbl any) any {
	if ((xaMacProperListP(args) == nil) || (args == nil)) {
		panic("Match error: invalid or-pattern")
	} else {
		ref := xaMacPatFlatVarsLoop([]any{alHead(args)}, allowAdt, stbl, nil)
		return xaMacCheckOrAltsLoop(alTail(args), ref, allowAdt, stbl)
	}
}

// Iteratively validates all `or`-subpatterns collected from a match arm.
func xaMacCheckOrListLoop(ors any, allowAdt any, stbl any) any {
	if (ors == nil) {
		return true
	} else {
		_ok := xaMacCheckOneOr(alHead(ors), allowAdt, stbl)
		return xaMacCheckOrListLoop(alTail(ors), allowAdt, stbl)
	}
}

// Enforces the invariant that all alternatives of every `or`-pattern in a clause bind the same variables.
func xaMacCheckOrVarsPat(pat any, allowAdt any, stbl any) any {
	return xaMacCheckOrListLoop(xaMacCollectOrsLoop([]any{pat}, nil), allowAdt, stbl)
}

// Explicit-stack scan detecting whether any `or`-subpattern binds variables.
func xaMacPatHasOrVarsLoop(stk any, allowAdt any, stbl any) any {
	if (stk == nil) {
		return nil
	} else {
		p := alHead(stk)
		rem := alTail(stk)
		if ((pairp(p) == nil) || (symbolp(alHead(p)) == nil)) {
			return xaMacPatHasOrVarsLoop(rem, allowAdt, stbl)
		} else {
			hn := stringDowncase(alStr(alHead(p)))
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
				return xaMacPatHasOrVarsLoop(rem, allowAdt, stbl)
			} else if alEqual(hn, "or") {
				if (!(xaMacPatFlatVarsLoop([]any{p}, allowAdt, stbl, nil) == nil)) {
					return true
				} else {
					return xaMacPatHasOrVarsLoop(rem, allowAdt, stbl)
				}
			} else {
				return xaMacPatHasOrVarsLoop(xaRevPrepend(alTail(p), rem), allowAdt, stbl)
			}
		}
	}
}

// Predicate deciding whether a pattern needs `or`-pattern binding distribution.
func xaMacPatHasOrVarsP(pat any, allowAdt any, stbl any) any {
	return xaMacPatHasOrVarsLoop([]any{pat}, allowAdt, stbl)
}

// Substitutes each alternative of a located `or`-subpattern back into its surrounding zipper context.
func xaMacPatPlugOrAlts(alts any, ctx any, acc any) any {
	if (alts == nil) {
		return reverse(acc)
	} else {
		return xaMacPatPlugOrAlts(alTail(alts), ctx, alCons(xaMacPatPlugCtx(alHead(alts), ctx), acc))
	}
}

// Rebuilds a pattern by zipping a replacement subpattern back through its enclosing list frames.
func xaMacPatPlugCtx(val any, ctx any) any {
	if (ctx == nil) {
		return val
	} else {
		fr := alHead(ctx)
		done := nth(0, fr)
		todo := nth(1, fr)
		return xaMacPatPlugCtx(xaRevPrepend(done, alCons(val, todo)), alTail(ctx))
	}
}

// Explicit-zipper search finding the leftmost `or`-subpattern and returning its one-step distributed expansion.
func xaMacPatFindOr(cur any, ctx any, stk any) any {
	if pairp(cur) {
		hd := alHead(cur)
		if (symbolp(hd) &&
			(alEqual(stringDowncase(alStr(hd)), "quote") || alEqual(alStr(hd), "__xa_vec_lit"))) {
			return xaMacPatFindOrCont(cur, ctx, stk)
		} else if (symbolp(hd) && alEqual(stringDowncase(alStr(hd)), "or")) {
			return xaMacPatPlugOrAlts(alTail(cur), ctx, nil)
		} else {
			return xaMacPatFindOr(alHead(cur), alCons([]any{nil, alTail(cur)}, ctx), stk)
		}
	} else {
		return xaMacPatFindOrCont(cur, ctx, stk)
	}
}

// Continuation step of `xa-mac-pat-find-or` moving across sibling pattern elements and ascending zipper frames.
func xaMacPatFindOrCont(val any, ctx any, stk any) any {
	if (ctx == nil) {
		return nil
	} else {
		fr := alHead(ctx)
		ndone := alCons(val, nth(0, fr))
		todo := nth(1, fr)
		if pairp(todo) {
			return xaMacPatFindOr(alHead(todo), alCons([]any{ndone, alTail(todo)}, alTail(ctx)), stk)
		} else {
			return xaMacPatFindOrCont(reverse(ndone), alTail(ctx), stk)
		}
	}
}

// Distributes nested `or`-patterns into a flat disjunct list, rejecting expansions exceeding 128 branches.
func xaMacPatDistOrs(todo any, done any, cnt any) any {
	if (todo == nil) {
		return reverse(done)
	} else {
		p := alHead(todo)
		expanded := xaMacPatFindOr(p, nil, nil)
		if (expanded == nil) {
			return xaMacPatDistOrs(alTail(todo), alCons(p, done), cnt)
		} else {
			nc := (cnt + xaListLen(expanded))
			if (nc > 128) {
				panic("Match error: or-pattern expansion exceeds 128 branches")
			} else {
				return xaMacPatDistOrs(xaAppendFast(expanded, alTail(todo)), done, nc)
			}
		}
	}
}

// Converts a list of variable-name strings into symbols for multi-value `or`-pattern bindings.
func xaMacStrsToSyms(xs any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaMacStrsToSyms(alTail(xs), alCons(alSym(alHead(xs)), acc))
	}
}

// Constructs a list of `n` `nil` values used as failure defaults in `mv-let` `or`-pattern matching.
func xaMacMkNils(n any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		return xaMacMkNils((n - 1), alCons(nil, acc))
	}
}

// Builds `let` bindings unpacking matched `or`-pattern variables from a boxed vector when > 7 variables are bound.
func xaMacVecPackBnds(vsyms any, pkgsym any, idx any, acc any) any {
	if (vsyms == nil) {
		return reverse(acc)
	} else {
		return xaMacVecPackBnds(
			alTail(vsyms),
			pkgsym,
			(idx + 1),
			alCons([]any{alHead(vsyms), []any{alSym("__xa_b_vec-ref"), pkgsym, idx}}, acc),
		)
	}
}

// Generates an `if` cascade testing each `or` disjunct and returning bound variables on the first match.
func xaMacOrValsLoop(rdisjs any, vsym any, allowAdt any, succVals any, stbl any, gid any, acc any) any {
	if (rdisjs == nil) {
		return alCons(acc, gid)
	} else {
		dj := alHead(rdisjs)
		tr := xaMacPtEval(dj, vsym, allowAdt, nil, stbl, gid)
		tst := alHead(tr)
		gid1 := alTail(tr)
		br := xaMacBindSimple(dj, vsym, allowAdt, succVals, stbl, gid1)
		bexpr := alHead(br)
		gid2 := alTail(br)
		nacc := func() any { if alEq(tst, true) { return bexpr }; return []any{alSym("if"), tst, bexpr, acc} }()
		return xaMacOrValsLoop(alTail(rdisjs), vsym, allowAdt, succVals, stbl, gid2, nacc)
	}
}

// Compiles a disjunction of variable-free ADT variant field tests into a single boolean predicate.
func xaMacAdtOrTests(disjs any, vsym any, stbl any, gid any, acc any) any {
	if (disjs == nil) {
		return alCons(xaMacMkOr(reverse(acc)), gid)
	} else {
		fr := xaMacAdtFieldsEval(alHead(disjs), vsym, 1, stbl, gid, nil)
		return xaMacAdtOrTests(alTail(disjs), vsym, stbl, alTail(fr), alCons(alHead(fr), acc))
	}
}

// Gives each selected pattern value a hidden slot so fallthrough retains the enclosing lexical scope.
func xaMacOrMvSlots(vars any, gid any, slots any, bnds any) any {
	if (vars == nil) {
		return []any{reverse(slots), reverse(bnds), gid}
	} else {
		gp := xaMacGensym(gid)
		return xaMacOrMvSlots(
			alTail(vars),
			alTail(gp),
			alCons(alHead(gp), slots),
			alCons([]any{alHead(vars), alHead(gp)}, bnds),
		)
	}
}

// Projects the immutable bindings for the guard and accepted body while keeping both continuations in tail position.
func xaMacOrSelectedArm(ok any, bnds any, hasg any, guard any, body any, fallback any) any {
	test := func() any { if alTruthy(hasg) { return []any{alSym("if"), ok, []any{alSym("let"), bnds, guard}, nil} }; return ok }()
	return []any{alSym("if"), test, []any{alSym("let"), bnds, body}, fallback}
}

// Compiles a variable-bearing `or`-pattern without duplicating the arm body (`mv-let` for <= 7 vars, packed vec above).
func xaMacOrBindOnce(disjs any, vsym any, allowAdt any, vnames any, hasg any, guard any, body any, nextAcc any, stbl any, gid any, isadt any) any {
	vsyms := xaMacStrsToSyms(vnames, nil)
	if (vsyms == nil) {
		tr := func() any {
			if alTruthy(isadt) {
				return xaMacAdtOrTests(disjs, vsym, stbl, gid, nil)
			} else {
				return xaMacPtEval(
					func() any { if (alTail(disjs) == nil) { return alHead(disjs) }; return alCons(alSym("or"), disjs) }(),
					vsym,
					allowAdt,
					nil,
					stbl,
					gid,
				)
			}
		}()
		tst := alHead(tr)
		gid1 := alTail(tr)
		ft := func() any { if alTruthy(hasg) { return func() any { if alEq(tst, true) { return guard }; return []any{alSym("and"), tst, guard} }() }; return tst }()
		return alCons(func() any { if alEq(ft, true) { return body }; return []any{alSym("if"), ft, body, nextAcc} }(), gid1)
	} else if (xaListLen(vsyms) <= 7) {
		gp := xaMacGensym(gid)
		oksym := alHead(gp)
		gid1 := alTail(gp)
		defvals := alCons(alSym("values"), xaMacMkNils((xaListLen(vsyms) + 1), nil))
		succvals := alCons(alSym("values"), alCons([]any{alSym("quote"), true}, vsyms))
		mr := func() any { if alTruthy(isadt) { return xaMacAdtSubOrVals(reverse(disjs), vsym, succvals, stbl, gid1, defvals) }; return xaMacOrValsLoop(reverse(disjs), vsym, allowAdt, succvals, stbl, gid1, defvals) }()
		slots := xaMacOrMvSlots(vsyms, alTail(mr), nil, nil)
		arm := xaMacOrSelectedArm(oksym, nth(1, slots), hasg, guard, body, nextAcc)
		return alCons([]any{alSym("mv-let"), alCons(oksym, alHead(slots)), alHead(mr), arm}, nth(2, slots))
	} else {
		gp := xaMacGensym(gid)
		pkgsym := alHead(gp)
		gid1 := alTail(gp)
		succpkg := alCons(alSym("__xa_b_vec"), alCons([]any{alSym("quote"), true}, vsyms))
		mr := func() any { if alTruthy(isadt) { return xaMacAdtSubOrVals(reverse(disjs), vsym, succpkg, stbl, gid1, nil) }; return xaMacOrValsLoop(reverse(disjs), vsym, allowAdt, succpkg, stbl, gid1, nil) }()
		bnds := xaMacVecPackBnds(vsyms, pkgsym, 1, nil)
		return alCons([]any{
			alSym("let"),
			[]any{[]any{pkgsym, alHead(mr)}},
			xaMacOrSelectedArm(pkgsym, bnds, hasg, guard, body, nextAcc),
		}, alTail(mr))
	}
}

// Top-level pattern binder for `bind` and match arms, routing variable-bearing `or`-patterns through
// `xa-mac-or-bind-once`.
func xaMacPatBind(pat any, vsym any, allowAdt any, body any, stbl any, gid any) any {
	if (xaMacPatHasVarsP(pat) == nil) {
		return alCons(body, gid)
	} else if alTruthy(xaMacPatHasOrVarsP(pat, allowAdt, stbl)) {
		disjs := xaMacPatDistOrs([]any{pat}, nil, 0)
		vnames := reverse(xaMacAvlValsStk([]any{xaMacPatFlatVarsLoop([]any{pat}, allowAdt, stbl, nil)}, nil))
		return xaMacOrBindOnce(disjs, vsym, allowAdt, vnames, nil, true, body, nil, stbl, gid, nil)
	} else {
		return xaMacBindSimple(pat, vsym, allowAdt, body, stbl, gid)
	}
}

// Compiles one `match` arm (plain, `:when`-guarded, or variable-bearing `or`-pattern) into an `if`/`let*` branch.
func xaMacMatchClauseOne(pat any, hasg any, guard any, body any, vsym any, allowAdt any, stbl any, gid any, nextAcc any) any {
	if (xaMacPatHasOrVarsP(pat, allowAdt, stbl) == nil) {
		tr := xaMacPtEval(pat, vsym, allowAdt, nil, stbl, gid)
		tst := alHead(tr)
		gid1 := alTail(tr)
		if (hasg == nil) {
			br := xaMacPatBind(pat, vsym, allowAdt, body, stbl, gid1)
			bexpr := alHead(br)
			gid2 := alTail(br)
			return alCons(func() any { if alEq(tst, true) { return bexpr }; return []any{alSym("if"), tst, bexpr, nextAcc} }(), gid2)
		} else {
			res := xaMacPbLoop([]any{alCons(pat, vsym)}, allowAdt, nil, stbl, gid1)
			bnds := alHead(res)
			gid2 := alTail(res)
			if (bnds == nil) {
				ft := func() any { if alEq(tst, true) { return guard }; return []any{alSym("and"), tst, guard} }()
				return alCons([]any{alSym("if"), ft, body, nextAcc}, gid2)
			} else {
				gc := []any{alSym("let*"), bnds, []any{alSym("if"), guard, true, nil}}
				ft := func() any { if alEq(tst, true) { return gc }; return []any{alSym("if"), tst, gc, nil} }()
				tb := []any{alSym("let*"), bnds, body}
				return alCons([]any{alSym("if"), ft, tb, nextAcc}, gid2)
			}
		}
	} else {
		disjs := xaMacPatDistOrs([]any{pat}, nil, 0)
		vnames := reverse(xaMacAvlValsStk([]any{xaMacPatFlatVarsLoop([]any{pat}, allowAdt, stbl, nil)}, nil))
		return xaMacOrBindOnce(disjs, vsym, allowAdt, vnames, hasg, guard, body, nextAcc, stbl, gid, nil)
	}
}

// Right-folds reversed split `match` clauses into an `if` chain while enforcing sandbox AST size caps per arm.
func xaMacMatchSclsLoop(rscls any, vsym any, allowAdt any, stbl any, gid any, acc any) any {
	if (rscls == nil) {
		return alCons(acc, gid)
	} else {
		scl := alHead(rscls)
		pat := nth(0, scl)
		hasg := nth(1, scl)
		guard := nth(2, scl)
		body := xaMacMkProgn(nth(3, scl))
		mr := xaMacMatchClauseOne(pat, hasg, guard, body, vsym, allowAdt, stbl, gid, acc)
		_chk := xaMacSbxChk(alHead(mr), stbl)
		return xaMacMatchSclsLoop(alTail(rscls), vsym, allowAdt, stbl, alTail(mr), alHead(mr))
	}
}

// Pre-parses all raw `match` clauses into `(pat has-guard guard body)` tuples.
func xaMacSplitAllClauses(clauses any, acc any) any {
	if (clauses == nil) {
		return reverse(acc)
	} else {
		return xaMacSplitAllClauses(alTail(clauses), alCons(xaMacSplitMatchClause(alHead(clauses)), acc))
	}
}

// Tail-recursive proper-list predicate used across `match` and ADT pattern validation.
func xaMacProperListP(xs any) any {
	if (xs == nil) {
		return true
	} else if pairp(xs) {
		return xaMacProperListP(alTail(xs))
	} else {
		return nil
	}
}

// Explicit-stack scan finding whether a top-level pattern (including `or` branches) names an ADT variant.
func xaMacAdtDetectPat(stk any, stbl any) any {
	if (stk == nil) {
		return nil
	} else {
		pat := alHead(stk)
		rem := alTail(stk)
		if (pairp(pat) && symbolp(alHead(pat))) {
			hn := stringDowncase(alStr(alHead(pat)))
			if alEqual(hn, "or") {
				return xaMacAdtDetectPat(
					xaAppendFast(
						func() any { if alTruthy(xaMacProperListP(alTail(pat))) { return alTail(pat) }; return nil }(),
						rem,
					),
					stbl,
				)
			} else {
				vhit := xaAvlGet(alCat("__data_var:", hn), stbl)
				if (vhit == nil) {
					return xaMacAdtDetectPat(rem, stbl)
				} else {
					vrec := alTail(vhit)
					return []any{alHead(vrec), nth(5, vrec)}
				}
			}
		} else if symbolp(pat) {
			sn := stringDowncase(alStr(pat))
			if (alEqual(sn, "_") || alEqual(sn, "else") || alEqual(sn, "t") || alEqual(sn, "nil")) {
				return xaMacAdtDetectPat(rem, stbl)
			} else {
				vhit := xaAvlGet(alCat("__data_var:", sn), stbl)
				if (vhit == nil) {
					return xaMacAdtDetectPat(rem, stbl)
				} else {
					vrec := alTail(vhit)
					return []any{alHead(vrec), nth(5, vrec)}
				}
			}
		} else {
			return xaMacAdtDetectPat(rem, stbl)
		}
	}
}

// Detects whether a `match` targets an ADT so exhaustiveness checking and `case` jump-table lowering can run.
func xaMacAdtDetect(clauses any, stbl any) any {
	if (clauses == nil) {
		return nil
	} else {
		cl := alHead(clauses)
		hit := func() any { if pairp(cl) { return xaMacAdtDetectPat([]any{alHead(cl)}, stbl) }; return nil }()
		if (hit == nil) {
			return xaMacAdtDetect(alTail(clauses), stbl)
		} else {
			return hit
		}
	}
}

// Explicit-stack scan checking whether an ADT variant appears at any depth inside a pattern.
func xaMacHasAnyAdtPat(stk any, stbl any) any {
	if (stk == nil) {
		return nil
	} else {
		pat := alHead(stk)
		rem := alTail(stk)
		if (pairp(pat) && symbolp(alHead(pat))) {
			hn := stringDowncase(alStr(alHead(pat)))
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
				return xaMacHasAnyAdtPat(rem, stbl)
			} else if (!(xaSbHasP(alCat("__data_var:", hn), stbl) == nil)) {
				return true
			} else {
				return xaMacHasAnyAdtPat(
					xaAppendFast(
						func() any { if alTruthy(xaMacProperListP(alTail(pat))) { return alTail(pat) }; return nil }(),
						rem,
					),
					stbl,
				)
			}
		} else if symbolp(pat) {
			sn := stringDowncase(alStr(pat))
			if (alEqual(sn, "_") || alEqual(sn, "else") || alEqual(sn, "t") || alEqual(sn, "nil")) {
				return xaMacHasAnyAdtPat(rem, stbl)
			} else if (!(xaSbHasP(alCat("__data_var:", sn), stbl) == nil)) {
				return true
			} else {
				return xaMacHasAnyAdtPat(rem, stbl)
			}
		} else {
			return xaMacHasAnyAdtPat(rem, stbl)
		}
	}
}

// Reports whether any clause in a `match` mentions an ADT variant anywhere inside its pattern.
func xaMacHasAnyAdtP(clauses any, stbl any) any {
	if (clauses == nil) {
		return nil
	} else {
		cl := alHead(clauses)
		if (pairp(cl) && alTruthy(xaMacHasAnyAdtPat([]any{alHead(cl)}, stbl))) {
			return true
		} else {
			return xaMacHasAnyAdtP(alTail(clauses), stbl)
		}
	}
}

// Reports whether any parsed `recv-match` clause mentions an ADT variant anywhere inside its pattern.
func xaMacHasAnyAdtRecv(pcls any, stbl any) any {
	if (pcls == nil) {
		return nil
	} else {
		cl := alHead(pcls)
		if (pairp(cl) && pairp(alHead(cl)) && alTruthy(xaMacHasAnyAdtPat([]any{alHead(alHead(cl))}, stbl))) {
			return true
		} else {
			return xaMacHasAnyAdtRecv(alTail(pcls), stbl)
		}
	}
}

// Structural equality check detecting duplicate unguarded ADT variant patterns in earlier match arms.
func xaMacAdtPatInListP(p any, ps any) any {
	if (ps == nil) {
		return nil
	} else if alEqual(p, alHead(ps)) {
		return true
	} else {
		return xaMacAdtPatInListP(p, alTail(ps))
	}
}

// Checks whether an ADT variant pattern's fields are all plain variables/wildcards (no literals or nested
// constructors).
func xaMacAdtSimpleFieldsP(pats any, stbl any) any {
	if (pats == nil) {
		return true
	} else {
		p := alHead(pats)
		if symbolp(p) {
			nm := stringDowncase(alStr(p))
			if (alEqual(nm, "nil") || alEqual(nm, "t")) {
				return nil
			} else if (!(xaSbHasP(alCat("__data_var:", nm), stbl) == nil)) {
				return nil
			} else {
				return xaMacAdtSimpleFieldsP(alTail(pats), stbl)
			}
		} else {
			return nil
		}
	}
}

// Normalizes top-level `t`/`else` catch-all patterns in an ADT `match` to `_` before validation and
// exhaustiveness checks.
func xaMacAdtNormScls(scls any, acc any) any {
	if (scls == nil) {
		return reverse(acc)
	} else {
		scl := alHead(scls)
		pat := nth(0, scl)
		npat := func() any {
			if (symbolp(pat) &&
				(alEqual(stringDowncase(alStr(pat)), "t") || alEqual(stringDowncase(alStr(pat)), "else"))) {
				return alSym("_")
			} else {
				return pat
			}
		}()
		return xaMacAdtNormScls(alTail(scls), alCons([]any{npat, nth(1, scl), nth(2, scl), nth(3, scl)}, acc))
	}
}

// Generates `let` bindings projecting each non-wildcard field of a simple ADT variant pattern via `__xa_b_vec-ref`.
func xaMacAdtBuildBnds(pats any, vsym any, idx any, acc any) any {
	if (pats == nil) {
		return reverse(acc)
	} else {
		p := alHead(pats)
		nacc := func() any { if alEqual(alStr(p), "_") { return acc }; return alCons([]any{p, []any{alSym("__xa_b_vec-ref"), vsym, idx}}, acc) }()
		return xaMacAdtBuildBnds(alTail(pats), vsym, (idx + 1), nacc)
	}
}

// Tests whether a Maranget pattern-matrix cell is a wildcard/binding variable rather than a literal or nullary variant.
func xaMacMatIsWildP(p any, stbl any) any {
	if symbolp(p) {
		sn := stringDowncase(alStr(p))
		if alEqual(sn, "_") {
			return true
		} else if (alEqual(sn, "nil") || alEqual(sn, "t")) {
			return nil
		} else {
			return (xaSbHasP(alCat("__data_var:", sn), stbl) == nil)
		}
	} else {
		return nil
	}
}

// Checks whether every cell in a pattern-matrix row is a wildcard, making that row unconditionally matching.
func xaMacMatRowWildP(row any, stbl any) any {
	if (row == nil) {
		return true
	} else if alTruthy(xaMacMatIsWildP(alHead(row), stbl)) {
		return xaMacMatRowWildP(alTail(row), stbl)
	} else {
		return nil
	}
}

// Reports whether a pattern matrix contains an all-wildcard row that satisfies exhaustiveness.
func xaMacMatAnyWildRowP(rows any, stbl any) any {
	if (rows == nil) {
		return nil
	} else if alTruthy(xaMacMatRowWildP(alHead(rows), stbl)) {
		return true
	} else {
		return xaMacMatAnyWildRowP(alTail(rows), stbl)
	}
}

// Builds `n` `_` wildcards used when specializing a wildcard cell for an `n`-ary ADT constructor.
func xaMacMatMkWilds(n any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		return xaMacMatMkWilds((n - 1), alCons(alSym("_"), acc))
	}
}

// Replaces column `c` in a pattern-matrix row with a subpattern list during specialization or `or` expansion.
func xaMacMatReplaceCol(row any, c any, sub any, acc any) any {
	if (row == nil) {
		return reverse(acc)
	} else if alEqual(c, 0) {
		return xaMacMatReplaceCol(alTail(row), (c - 1), sub, xaRevPrepend(sub, acc))
	} else {
		return xaMacMatReplaceCol(alTail(row), (c - 1), sub, alCons(alHead(row), acc))
	}
}

// Flattens nested `(or ...)` patterns in a matrix cell into a flat list of alternatives.
func xaMacMatFlatOrs(stk any, acc any) any {
	if (stk == nil) {
		return reverse(acc)
	} else {
		p := alHead(stk)
		rem := alTail(stk)
		if (pairp(p) && symbolp(alHead(p)) && alEqual(stringDowncase(alStr(alHead(p))), "or")) {
			return xaMacMatFlatOrs(xaAppendFast(alTail(p), rem), acc)
		} else {
			return xaMacMatFlatOrs(rem, alCons(p, acc))
		}
	}
}

// Duplicates a pattern-matrix row once per flattened `or`-alternative at column `c`.
func xaMacMatExpandColAlts(row any, c any, alts any, acc any) any {
	if (alts == nil) {
		return acc
	} else {
		return xaMacMatExpandColAlts(
			row,
			c,
			alTail(alts),
			alCons(xaMacMatReplaceCol(row, c, []any{alHead(alts)}, nil), acc),
		)
	}
}

// Expands all `or`-patterns in column `c` across a pattern matrix prior to constructor specialization.
func xaMacMatExpandColRows(rows any, c any, acc any) any {
	if (rows == nil) {
		return reverse(acc)
	} else {
		row := alHead(rows)
		pc := nth(c, row)
		if (pairp(pc) && symbolp(alHead(pc)) && alEqual(stringDowncase(alStr(alHead(pc))), "or")) {
			alts := xaMacMatFlatOrs(alTail(pc), nil)
			return xaMacMatExpandColRows(alTail(rows), c, xaMacMatExpandColAlts(row, c, reverse(alts), acc))
		} else {
			return xaMacMatExpandColRows(alTail(rows), c, alCons(row, acc))
		}
	}
}

// Checks whether column `c` of a pattern matrix contains at least one non-wildcard constructor.
func xaMacMatColHasNonwildP(rows any, c any, stbl any) any {
	if (rows == nil) {
		return nil
	} else if alTruthy(xaMacMatIsWildP(nth(c, alHead(rows)), stbl)) {
		return xaMacMatColHasNonwildP(alTail(rows), c, stbl)
	} else {
		return true
	}
}

// Picks the leftmost column with a non-wildcard pattern for Maranget matrix splitting (or `-1` if all wild).
func xaMacMatFindCol(rows any, c any, ncols any, stbl any) any {
	if (c >= ncols) {
		return -1
	} else if alTruthy(xaMacMatColHasNonwildP(rows, c, stbl)) {
		return c
	} else {
		return xaMacMatFindCol(rows, (c + 1), ncols, stbl)
	}
}

// Tests whether a name is an explicit type parameter of the enclosing function (`(def (name tp ...) ...)`), recorded
// under "__fn_tparams" in the definition-scoped macro table.
func xaMacFnTparamP(s any, stbl any) any {
	h := func() any { if (stbl == nil) { return nil }; return xaAvlGet("__fn_tparams", stbl) }()
	if (h == nil) {
		return nil
	} else {
		return (!(xaSbHasP(s, alTail(h)) == nil))
	}
}

// Resolves an instantiated raw (or normalized "struct:") column type to `(data-record . type-args)` for a declared
// ADT; type variables, builtins, structs and unknown instantiations (0) yield nil, an open domain.
func xaMacMatResolve(rt any, stbl any) any {
	if (rt == nil) {
		return nil
	} else if symbolp(rt) {
		s := stringDowncase(alStr(rt))
		if (alTruthy(xaAllTparamsHasP(s, stbl, nil)) || alTruthy(xaMacFnTparamP(s, stbl))) {
			return nil
		} else {
			d := xaSbGetVal(alCat("__data_type:", s), stbl)
			if (d == nil) {
				return nil
			} else {
				return alCons(d, nil)
			}
		}
	} else if (pairp(rt) && symbolp(alHead(rt)) && (!(alHead(rt) == nil)) && alTruthy(xaProperListP(rt))) {
		d := xaSbGetVal(alCat("__data_type:", stringDowncase(alStr(alHead(rt)))), stbl)
		if (d == nil) {
			return nil
		} else {
			return alCons(d, alTail(rt))
		}
	} else if alTruthy(xaTypIsStructP(rt)) {
		d := xaSbGetVal(alCat("__data_type:", alSub(rt, 7, alLen(rt))), stbl)
		if (d == nil) {
			return nil
		} else {
			return alCons(d, nil)
		}
	} else {
		return nil
	}
}

// Returns the type argument bound to the ADT type parameter `s` (0 when the instantiation is unknown), or
// `rt` unchanged when `s` is not one of the ADT's parameters.
func xaMacMatTargFor(s any, rt any, tps any, targs any) any {
	if (tps == nil) {
		return rt
	} else if alEqual(s, alHead(tps)) {
		if pairp(targs) {
			return alHead(targs)
		} else {
			return 0
		}
	} else {
		return xaMacMatTargFor(
			s,
			rt,
			alTail(tps),
			func() any { if pairp(targs) { return alTail(targs) }; return nil }(),
		)
	}
}

// Explicit-stack substitution of an ADT's type parameters inside a raw field type, so nested generic fields
// carry the scrutinee's instantiation (an unknown parameter becomes 0, an open domain).
func xaMacMatSubstEval(rt any, tps any, targs any, kstk any) any {
	if (symbolp(rt) && (!(rt == nil))) {
		return xaMacMatSubstCont(xaMacMatTargFor(stringDowncase(alStr(rt)), rt, tps, targs), tps, targs, kstk)
	} else if (pairp(rt) && pairp(alTail(rt)) && alTruthy(xaProperListP(rt))) {
		return xaMacMatSubstEval(
			alHead(alTail(rt)),
			tps,
			targs,
			alCons([]any{alHead(rt), nil, alTail(alTail(rt))}, kstk),
		)
	} else {
		return xaMacMatSubstCont(rt, tps, targs, kstk)
	}
}

// Continuation step of `xa-mac-mat-subst-eval` rebuilding substituted `(Head arg...)` type applications.
func xaMacMatSubstCont(val any, tps any, targs any, kstk any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		ndone := alCons(val, nth(1, fr))
		todo := nth(2, fr)
		if (todo == nil) {
			return xaMacMatSubstCont(alCons(nth(0, fr), reverse(ndone)), tps, targs, alTail(kstk))
		} else {
			return xaMacMatSubstEval(
				alHead(todo),
				tps,
				targs,
				alCons([]any{nth(0, fr), ndone, alTail(todo)}, alTail(kstk)),
			)
		}
	}
}

// Instantiates a variant's field domains for the exhaustiveness matrix from its raw field types under the
// column's type arguments, falling back to the normalized field type when no raw type was recorded.
func xaMacMatFieldDomains(types any, raw any, tps any, targs any, acc any) any {
	if (types == nil) {
		return reverse(acc)
	} else {
		return xaMacMatFieldDomains(
			alTail(types),
			func() any { if pairp(raw) { return alTail(raw) }; return nil }(),
			tps,
			targs,
			alCons(func() any { if pairp(raw) { return xaMacMatSubstEval(alHead(raw), tps, targs, nil) }; return alHead(types) }(), acc),
		)
	}
}

// Specializes a pattern matrix on column `c` for one ADT variant, keeping matching rows and expanding wildcards.
func xaMacMatSpecRows(rows any, c any, vname any, varity any, stbl any, acc any) any {
	if (rows == nil) {
		return reverse(acc)
	} else {
		row := alHead(rows)
		pc := nth(c, row)
		if alTruthy(xaMacMatIsWildP(pc, stbl)) {
			nr := xaMacMatReplaceCol(row, c, xaMacMatMkWilds(varity, nil), nil)
			return xaMacMatSpecRows(alTail(rows), c, vname, varity, stbl, alCons(nr, acc))
		} else if (alTruthy(vname) &&
			pairp(pc) &&
			symbolp(alHead(pc)) &&
			alEqual(stringDowncase(alStr(alHead(pc))), vname) &&
			alEqual(xaListLen(alTail(pc)), varity)) {
			nr := xaMacMatReplaceCol(row, c, alTail(pc), nil)
			return xaMacMatSpecRows(alTail(rows), c, vname, varity, stbl, alCons(nr, acc))
		} else if (alTruthy(vname) &&
			symbolp(pc) &&
			alEqual(stringDowncase(alStr(pc)), vname) &&
			alEqual(varity, 0)) {
			nr := xaMacMatReplaceCol(row, c, nil, nil)
			return xaMacMatSpecRows(alTail(rows), c, vname, varity, stbl, alCons(nr, acc))
		} else {
			return xaMacMatSpecRows(alTail(rows), c, vname, varity, stbl, acc)
		}
	}
}

// Pushes each constructor's specialized rows with the corresponding field types.
func xaMacMatPushVmeta(vmeta any, drec any, targs any, rows any, types any, c any, stbl any, work any) any {
	if (vmeta == nil) {
		return work
	} else {
		vent := alHead(vmeta)
		raw := alTail(assoc(alHead(vent), nth(5, drec)))
		fields := xaMacMatFieldDomains(nth(3, vent), raw, nth(4, drec), targs, nil)
		srows := xaMacMatSpecRows(rows, c, alHead(vent), xaListLen(fields), stbl, nil)
		stypes := xaMacMatReplaceCol(types, c, fields, nil)
		return xaMacMatPushVmeta(
			alTail(vmeta),
			drec,
			targs,
			rows,
			types,
			c,
			stbl,
			alCons(alCons(srows, stypes), work),
		)
	}
}

// Proves nested ADT coverage over declared field domains using a pattern-matrix worklist.
func xaMacMatExhaustLoop(work any, stbl any) any {
	if (work == nil) {
		return true
	} else {
		rows := alHead(alHead(work))
		types := alTail(alHead(work))
		rem := alTail(work)
		if (rows == nil) {
			return nil
		} else if alTruthy(xaMacMatAnyWildRowP(rows, stbl)) {
			return xaMacMatExhaustLoop(rem, stbl)
		} else {
			c := xaMacMatFindCol(rows, 0, xaListLen(types), stbl)
			erows := xaMacMatExpandColRows(rows, c, nil)
			dr := xaMacMatResolve(nth(c, types), stbl)
			if alTruthy(dr) {
				return xaMacMatExhaustLoop(
					xaMacMatPushVmeta(nth(2, alHead(dr)), alHead(dr), alTail(dr), erows, types, c, stbl, rem),
					stbl,
				)
			} else {
				defaults := xaMacMatSpecRows(erows, c, nil, 0, stbl, nil)
				stypes := xaMacMatReplaceCol(types, c, nil, nil)
				return xaMacMatExhaustLoop(alCons(alCons(defaults, stypes), rem), stbl)
			}
		}
	}
}

// Gathers unguarded field-pattern rows for one ADT variant to prove exhaustiveness of nested subpatterns.
func xaMacAdtUngVrows(scls any, vn any, acc any) any {
	if (scls == nil) {
		return reverse(acc)
	} else {
		scl := alHead(scls)
		if alTruthy(nth(1, scl)) {
			return xaMacAdtUngVrows(alTail(scls), vn, acc)
		} else {
			subs := xaMacAdtCollectSubs([]any{scl}, vn, nil)
			return xaMacAdtUngVrows(alTail(scls), vn, xaMacAdtUngSubsRows(subs, acc))
		}
	}
}

// Extracts field-pattern lists from collected unguarded variant sub-clauses into pattern-matrix rows.
func xaMacAdtUngSubsRows(subs any, acc any) any {
	if (subs == nil) {
		return acc
	} else {
		return xaMacAdtUngSubsRows(alTail(subs), alCons(nth(0, alHead(subs)), acc))
	}
}

// Finds the declared type arguments of a scrutinee naming a typed, never-rebound parameter of the enclosing
// definition (see `xa-mac-def-scope-stbl`) whose type is the matched ADT; nil leaves type parameters open.
func xaMacScrutTargs(scrut any, tname any, stbl any) any {
	pm := func() any { if (symbolp(scrut) && (!(scrut == nil))) { return xaSbGetVal(" ?mtparams", stbl) }; return nil }()
	if (pm == nil) {
		return nil
	} else {
		rt := xaSbGetVal(stringDowncase(alStr(scrut)), pm)
		if (pairp(rt) &&
			symbolp(alHead(rt)) &&
			(!(alHead(rt) == nil)) &&
			alEqual(stringDowncase(alStr(alHead(rt))), tname)) {
			return alTail(rt)
		} else {
			return nil
		}
	}
}

// Enforces ADT match exhaustiveness across all declared variants via direct hits or Maranget matrix solving.
// `targs` are the scrutinee's declared type arguments (nil when unknown, leaving type-parameter fields open).
func xaMacAdtCheckExhaust(vmeta any, seen any, tname any, scls any, targs any, stbl any) any {
	if (vmeta == nil) {
		return true
	} else {
		vn := alHead(alHead(vmeta))
		if (!(xaSbHasP(vn, seen) == nil)) {
			return xaMacAdtCheckExhaust(alTail(vmeta), seen, tname, scls, targs, stbl)
		} else {
			rows := xaMacAdtUngVrows(scls, vn, nil)
			drec := xaSbGetVal(alCat("__data_type:", tname), stbl)
			raw := alTail(assoc(vn, nth(5, drec)))
			types := xaMacMatFieldDomains(nth(3, alHead(vmeta)), raw, nth(4, drec), targs, nil)
			if ((!(rows == nil)) && alTruthy(xaMacMatExhaustLoop([]any{alCons(rows, types)}, stbl))) {
				return xaMacAdtCheckExhaust(alTail(vmeta), seen, tname, scls, targs, stbl)
			} else {
				panic(alCat("Non-exhaustive match on ", alCat(tname, alCat(": missing variant ", vn))))
			}
		}
	}
}

// Validates ADT `or`-pattern branches for variant membership, field arity, duplicates, and wildcard mixing.
func xaMacAdtOrCheck2(stk any, tname any, stbl any, hasg any, preseen any, seen any, seenpats any, owild any, ohasvar any) any {
	if (stk == nil) {
		return []any{seen, seenpats, owild, ohasvar}
	} else {
		p := alHead(stk)
		rem := alTail(stk)
		if ((p == nil) || (symbolp(p) && alEqual(stringDowncase(alStr(p)), "nil"))) {
			panic("Match error: invalid nil pattern in data match")
		} else if (pairp(p) && symbolp(alHead(p))) {
			hn := stringDowncase(alStr(alHead(p)))
			fargs := alTail(p)
			if (xaMacProperListP(fargs) == nil) {
				panic("Match error: invalid pattern list in data match")
			} else if alEqual(hn, "or") {
				if (fargs == nil) {
					panic("Match error: empty or-pattern in data match")
				} else {
					return xaMacAdtOrCheck2(
						xaAppendFast(fargs, rem),
						tname,
						stbl,
						hasg,
						preseen,
						seen,
						seenpats,
						owild,
						ohasvar,
					)
				}
			} else {
				vhit := xaAvlGet(alCat("__data_var:", hn), stbl)
				if (vhit == nil) {
					panic(alCat("Match error: unknown variant ", hn))
				} else {
					vrec := alTail(vhit)
					vtname := alHead(vrec)
					if (!(alEqual(vtname, tname))) {
						panic(alCat("Match error: variant ", alCat(hn, alCat(" does not belong to data type ", tname))))
					} else {
						exp := xaListLen(nth(3, vrec))
						got := xaListLen(fargs)
						if (!(alEqual(got, exp))) {
							panic(alCat("Match error: variant ", alCat(hn, alCat(" expects ", alCat(alStr(exp), alCat(" fields, got ", alStr(got)))))))
						} else if (!(xaSbHasP(hn, preseen) == nil)) {
							panic(alCat("Match error: duplicate pattern for variant ", hn))
						} else if ((hasg == nil) && alTruthy(xaMacAdtPatInListP(p, seenpats))) {
							panic(alCat("Match error: duplicate pattern for variant ", hn))
						} else {
							nseen := func() any { if ((hasg == nil) && alTruthy(xaMacAdtSimpleFieldsP(fargs, stbl))) { return xaAvlPut(hn, true, seen) }; return seen }()
							nspats := func() any { if alTruthy(hasg) { return seenpats }; return alCons(p, seenpats) }()
							return xaMacAdtOrCheck2(rem, tname, stbl, hasg, preseen, nseen, nspats, owild, true)
						}
					}
				}
			}
		} else if symbolp(p) {
			sn := stringDowncase(alStr(p))
			if alEqual(sn, "t") {
				return xaMacAdtOrCheck2(rem, tname, stbl, hasg, preseen, seen, seenpats, owild, ohasvar)
			} else {
				vhit := xaAvlGet(alCat("__data_var:", sn), stbl)
				if (vhit == nil) {
					return xaMacAdtOrCheck2(rem, tname, stbl, hasg, preseen, seen, seenpats, true, ohasvar)
				} else {
					vrec := alTail(vhit)
					vtname := alHead(vrec)
					if (!(alEqual(vtname, tname))) {
						panic(alCat("Match error: variant ", alCat(sn, alCat(" does not belong to data type ", tname))))
					} else {
						exp := xaListLen(nth(3, vrec))
						if (!(alEqual(exp, 0))) {
							panic(alCat("Match error: variant ", alCat(sn, alCat(" expects ", alCat(alStr(exp), " fields, got 0")))))
						} else if (!(xaSbHasP(sn, preseen) == nil)) {
							panic(alCat("Match error: duplicate pattern for variant ", sn))
						} else if ((hasg == nil) && alTruthy(xaMacAdtPatInListP(p, seenpats))) {
							panic(alCat("Match error: duplicate pattern for variant ", sn))
						} else {
							nseen := func() any { if alTruthy(hasg) { return seen }; return xaAvlPut(sn, true, seen) }()
							nspats := func() any { if alTruthy(hasg) { return seenpats }; return alCons(p, seenpats) }()
							return xaMacAdtOrCheck2(rem, tname, stbl, hasg, preseen, nseen, nspats, owild, true)
						}
					}
				}
			}
		} else {
			panic("Match error: invalid pattern in data match")
		}
	}
}

// Validates ADT `match` clauses (forbidding `nil`, foreign variants, duplicates, unreachable arms) and
// jump-table eligibility.
func xaMacAdtValidateScls(scls any, tname any, stbl any, seen any, seenpats any, haswild any, sawgwild any, canjtbl any) any {
	if (scls == nil) {
		return []any{seen, haswild, canjtbl}
	} else if alTruthy(haswild) {
		panic("Match error: unreachable arm after wildcard")
	} else {
		scl := alHead(scls)
		pat := nth(0, scl)
		hasg := nth(1, scl)
		if ((pat == nil) || (symbolp(pat) && alEqual(stringDowncase(alStr(pat)), "nil"))) {
			panic("Match error: invalid nil pattern in data match")
		} else if (pairp(pat) && symbolp(alHead(pat))) {
			hn := stringDowncase(alStr(alHead(pat)))
			fargs := alTail(pat)
			if (xaMacProperListP(fargs) == nil) {
				panic("Match error: invalid pattern list in data match")
			} else if alEqual(hn, "or") {
				if (fargs == nil) {
					panic("Match error: empty or-pattern in data match")
				} else {
					ores := xaMacAdtOrCheck2(fargs, tname, stbl, hasg, seen, seen, seenpats, nil, nil)
					nseen := nth(0, ores)
					nseenpats := nth(1, ores)
					owild := nth(2, ores)
					ohasvar := nth(3, ores)
					nj := func() any { if (alTruthy(sawgwild) || (alTruthy(owild) && alTruthy(ohasvar))) { return nil }; return canjtbl }()
					nsgw := alOr(sawgwild, func() any { return alAnd(hasg, func() any { return owild }) })
					nhw := func() any { if ((hasg == nil) && alTruthy(owild)) { return true }; return haswild }()
					return xaMacAdtValidateScls(alTail(scls), tname, stbl, nseen, nseenpats, nhw, nsgw, nj)
				}
			} else {
				vhit := xaAvlGet(alCat("__data_var:", hn), stbl)
				if (vhit == nil) {
					panic(alCat("Match error: unknown variant ", hn))
				} else {
					vrec := alTail(vhit)
					vtname := alHead(vrec)
					if (!(alEqual(vtname, tname))) {
						panic(alCat("Match error: variant ", alCat(hn, alCat(" does not belong to data type ", tname))))
					} else {
						exp := xaListLen(nth(3, vrec))
						got := xaListLen(fargs)
						if (!(alEqual(got, exp))) {
							panic(alCat("Match error: variant ", alCat(hn, alCat(" expects ", alCat(alStr(exp), alCat(" fields, got ", alStr(got)))))))
						} else if (!(xaSbHasP(hn, seen) == nil)) {
							panic(alCat("Match error: duplicate pattern for variant ", hn))
						} else if ((hasg == nil) && alTruthy(xaMacAdtPatInListP(pat, seenpats))) {
							panic(alCat("Match error: duplicate pattern for variant ", hn))
						} else {
							nj := func() any { if alTruthy(sawgwild) { return nil }; return canjtbl }()
							nseen := func() any { if ((hasg == nil) && alTruthy(xaMacAdtSimpleFieldsP(fargs, stbl))) { return xaAvlPut(hn, true, seen) }; return seen }()
							nspats := func() any { if alTruthy(hasg) { return seenpats }; return alCons(pat, seenpats) }()
							return xaMacAdtValidateScls(alTail(scls), tname, stbl, nseen, nspats, haswild, sawgwild, nj)
						}
					}
				}
			}
		} else if symbolp(pat) {
			sn := stringDowncase(alStr(pat))
			if (alEqual(sn, "_") || alEqual(sn, "else") || alEqual(sn, "t")) {
				if alTruthy(hasg) {
					return xaMacAdtValidateScls(alTail(scls), tname, stbl, seen, seenpats, haswild, true, canjtbl)
				} else {
					return xaMacAdtValidateScls(alTail(scls), tname, stbl, seen, seenpats, true, sawgwild, canjtbl)
				}
			} else {
				vhit := xaAvlGet(alCat("__data_var:", sn), stbl)
				if (vhit == nil) {
					if alTruthy(hasg) {
						return xaMacAdtValidateScls(alTail(scls), tname, stbl, seen, seenpats, haswild, true, canjtbl)
					} else {
						return xaMacAdtValidateScls(alTail(scls), tname, stbl, seen, seenpats, true, sawgwild, canjtbl)
					}
				} else {
					vrec := alTail(vhit)
					vtname := alHead(vrec)
					if (!(alEqual(vtname, tname))) {
						panic(alCat("Match error: variant ", alCat(sn, alCat(" does not belong to data type ", tname))))
					} else {
						exp := xaListLen(nth(3, vrec))
						if (!(alEqual(exp, 0))) {
							panic(alCat("Match error: variant ", alCat(sn, alCat(" expects ", alCat(alStr(exp), " fields, got 0")))))
						} else if (!(xaSbHasP(sn, seen) == nil)) {
							panic(alCat("Match error: duplicate pattern for variant ", sn))
						} else if ((hasg == nil) && alTruthy(xaMacAdtPatInListP(pat, seenpats))) {
							panic(alCat("Match error: duplicate pattern for variant ", sn))
						} else {
							nj := func() any { if alTruthy(sawgwild) { return nil }; return canjtbl }()
							nseen := func() any { if alTruthy(hasg) { return seen }; return xaAvlPut(sn, true, seen) }()
							nspats := func() any { if alTruthy(hasg) { return seenpats }; return alCons(pat, seenpats) }()
							return xaMacAdtValidateScls(alTail(scls), tname, stbl, nseen, nspats, haswild, sawgwild, nj)
						}
					}
				}
			}
		} else {
			panic("Match error: invalid pattern in data match")
		}
	}
}

// Checks whether a top-level ADT pattern (or any `or` branch inside it) acts as a wildcard catch-all.
func xaMacAdtPatHasWildLoop(stk any, stbl any) any {
	if (stk == nil) {
		return nil
	} else {
		p := alHead(stk)
		rem := alTail(stk)
		if symbolp(p) {
			sn := stringDowncase(alStr(p))
			if (alEqual(sn, "_") ||
				alEqual(sn, "else") ||
				alEqual(sn, "t") ||
				(xaSbHasP(alCat("__data_var:", sn), stbl) == nil)) {
				return true
			} else {
				return xaMacAdtPatHasWildLoop(rem, stbl)
			}
		} else if (pairp(p) && symbolp(alHead(p)) && alEqual(stringDowncase(alStr(alHead(p))), "or")) {
			return xaMacAdtPatHasWildLoop(xaAppendFast(alTail(p), rem), stbl)
		} else {
			return xaMacAdtPatHasWildLoop(rem, stbl)
		}
	}
}

// Splits ADT `match` clauses at the first wildcard into leading variant arms (for `case`) and trailing fallbacks.
func xaMacAdtSplitWilds(scls any, stbl any, vacc any) any {
	if (scls == nil) {
		return alCons(reverse(vacc), nil)
	} else {
		scl := alHead(scls)
		if alTruthy(xaMacAdtPatHasWildLoop([]any{nth(0, scl)}, stbl)) {
			return alCons(reverse(vacc), scls)
		} else {
			return xaMacAdtSplitWilds(alTail(scls), stbl, alCons(scl, vacc))
		}
	}
}

// Flattens an `or`-pattern in an ADT arm and extracts field sub-clauses belonging to one variant.
func xaMacAdtCollectSubOr(alts any, vname any, hasg any, guard any, body any, acc any) any {
	if (alts == nil) {
		return acc
	} else {
		p := alHead(alts)
		if (pairp(p) && symbolp(alHead(p)) && alEqual(stringDowncase(alStr(alHead(p))), "or")) {
			return xaMacAdtCollectSubOr(xaAppendFast(alTail(p), alTail(alts)), vname, hasg, guard, body, acc)
		} else if (pairp(p) && symbolp(alHead(p)) && alEqual(stringDowncase(alStr(alHead(p))), vname)) {
			return xaMacAdtCollectSubOr(
				alTail(alts),
				vname,
				hasg,
				guard,
				body,
				alCons([]any{alTail(p), hasg, guard, body}, acc),
			)
		} else if (symbolp(p) && alEqual(stringDowncase(alStr(p)), vname)) {
			return xaMacAdtCollectSubOr(
				alTail(alts),
				vname,
				hasg,
				guard,
				body,
				alCons([]any{nil, hasg, guard, body}, acc),
			)
		} else {
			return xaMacAdtCollectSubOr(alTail(alts), vname, hasg, guard, body, acc)
		}
	}
}

// Collects all variant-prefix sub-clauses matching a specific ADT variant name.
func xaMacAdtCollectSubs(vcls any, vname any, acc any) any {
	if (vcls == nil) {
		return reverse(acc)
	} else {
		scl := alHead(vcls)
		pat := nth(0, scl)
		hasg := nth(1, scl)
		guard := nth(2, scl)
		body := nth(3, scl)
		if (pairp(pat) && symbolp(alHead(pat))) {
			hn := stringDowncase(alStr(alHead(pat)))
			if alEqual(hn, "or") {
				return xaMacAdtCollectSubs(
					alTail(vcls),
					vname,
					xaMacAdtCollectSubOr(alTail(pat), vname, hasg, guard, body, acc),
				)
			} else if alEqual(hn, vname) {
				return xaMacAdtCollectSubs(alTail(vcls), vname, alCons([]any{alTail(pat), hasg, guard, body}, acc))
			} else {
				return xaMacAdtCollectSubs(alTail(vcls), vname, acc)
			}
		} else if (symbolp(pat) && alEqual(stringDowncase(alStr(pat)), vname)) {
			return xaMacAdtCollectSubs(alTail(vcls), vname, alCons([]any{nil, hasg, guard, body}, acc))
		} else {
			return xaMacAdtCollectSubs(alTail(vcls), vname, acc)
		}
	}
}

// Compiles conjunctive field-pattern predicates for an ADT variant arm over `__xa_b_vec-ref` slots starting at 1.
func xaMacAdtFieldsEval(fargs any, vsym any, idx any, stbl any, gid any, tests any) any {
	if (fargs == nil) {
		return alCons(xaMacMkAnd(reverse(tests)), gid)
	} else {
		tr := xaMacPtEval(alHead(fargs), []any{alSym("__xa_b_vec-ref"), vsym, idx}, true, nil, stbl, gid)
		ntests := func() any { if alEq(alHead(tr), true) { return tests }; return alCons(alHead(tr), tests) }()
		return xaMacAdtFieldsEval(alTail(fargs), vsym, (idx + 1), stbl, alTail(tr), ntests)
	}
}

// Pushes variable-bearing ADT field subpatterns onto the binding worklist paired with `__xa_b_vec-ref` projections.
func xaMacAdtFieldsPush(fargs any, vsym any, idx any, stk any) any {
	if (fargs == nil) {
		return stk
	} else {
		fa := alHead(fargs)
		nstk := func() any { if alTruthy(xaMacPatHasVarsP(fa)) { return alCons(alCons(fa, []any{alSym("__xa_b_vec-ref"), vsym, idx}), stk) }; return stk }()
		return xaMacAdtFieldsPush(alTail(fargs), vsym, (idx + 1), nstk)
	}
}

// Extracts `let*` variable bindings for all fields of a matched ADT variant.
func xaMacAdtFieldsBnds(fargs any, vsym any, stbl any, gid any) any {
	stk := reverse(xaMacAdtFieldsPush(fargs, vsym, 1, nil))
	if (stk == nil) {
		return alCons(nil, gid)
	} else {
		return xaMacPbLoop(stk, true, nil, stbl, gid)
	}
}

// Checks whether any field pattern of an ADT variant arm contains a variable-bearing `or`-pattern.
func xaMacAdtFieldsHasOrVarsP(fargs any, stbl any) any {
	if (fargs == nil) {
		return nil
	} else if alTruthy(xaMacPatHasOrVarsP(alHead(fargs), true, stbl)) {
		return true
	} else {
		return xaMacAdtFieldsHasOrVarsP(alTail(fargs), stbl)
	}
}

// Compiles one `or`-free ADT variant sub-clause (with optional `:when` guard) into a conditional branch.
func xaMacAdtSubOneFlat(fargs any, hasg any, guard any, body any, vsym any, stbl any, gid any, nextAcc any) any {
	fr := xaMacAdtFieldsEval(fargs, vsym, 1, stbl, gid, nil)
	tst := alHead(fr)
	gid1 := alTail(fr)
	br := xaMacAdtFieldsBnds(fargs, vsym, stbl, gid1)
	bnds := alHead(br)
	gid2 := alTail(br)
	if (hasg == nil) {
		bexpr := func() any { if (bnds == nil) { return body }; return []any{alSym("let*"), bnds, body} }()
		return alCons(func() any { if alEq(tst, true) { return bexpr }; return []any{alSym("if"), tst, bexpr, nextAcc} }(), gid2)
	} else if (bnds == nil) {
		ft := func() any { if alEq(tst, true) { return guard }; return []any{alSym("and"), tst, guard} }()
		return alCons([]any{alSym("if"), ft, body, nextAcc}, gid2)
	} else {
		gc := []any{alSym("let*"), bnds, []any{alSym("if"), guard, true, nil}}
		ft := func() any { if alEq(tst, true) { return gc }; return []any{alSym("if"), tst, gc, nil} }()
		tb := []any{alSym("let*"), bnds, body}
		return alCons([]any{alSym("if"), ft, tb, nextAcc}, gid2)
	}
}

// Builds an `if` cascade over distributed ADT field-pattern disjuncts returning matched bindings on first hit.
func xaMacAdtSubOrVals(rfpats any, vsym any, succVals any, stbl any, gid any, acc any) any {
	if (rfpats == nil) {
		return alCons(acc, gid)
	} else {
		fa := alHead(rfpats)
		fr := xaMacAdtFieldsEval(fa, vsym, 1, stbl, gid, nil)
		tst := alHead(fr)
		gid1 := alTail(fr)
		br := xaMacAdtFieldsBnds(fa, vsym, stbl, gid1)
		bnds := alHead(br)
		gid2 := alTail(br)
		bexpr := func() any { if (bnds == nil) { return succVals }; return []any{alSym("let*"), bnds, succVals} }()
		nacc := func() any { if alEq(tst, true) { return bexpr }; return []any{alSym("if"), tst, bexpr, acc} }()
		return xaMacAdtSubOrVals(alTail(rfpats), vsym, succVals, stbl, gid2, nacc)
	}
}

// Strips the temporary `__xa_flds` wrapper symbol from distributed ADT field-list disjuncts.
func xaMacAdtSubDisjArgs(fdisjs any, acc any) any {
	if (fdisjs == nil) {
		return reverse(acc)
	} else {
		return xaMacAdtSubDisjArgs(alTail(fdisjs), alCons(alTail(alHead(fdisjs)), acc))
	}
}

// Lowers one ADT variant sub-clause, routing variable-bearing field `or`-patterns through `xa-mac-or-bind-once`.
func xaMacAdtSubOne(fargs any, hasg any, guard any, body any, vsym any, stbl any, gid any, nextAcc any) any {
	if (xaMacAdtFieldsHasOrVarsP(fargs, stbl) == nil) {
		return xaMacAdtSubOneFlat(fargs, hasg, guard, body, vsym, stbl, gid, nextAcc)
	} else {
		fpat := alCons(alSym("__xa_flds"), fargs)
		fdisjs := xaMacAdtSubDisjArgs(xaMacPatDistOrs([]any{fpat}, nil, 0), nil)
		vnames := reverse(xaMacAvlValsStk([]any{xaMacPatFlatVarsLoop(fargs, true, stbl, nil)}, nil))
		return xaMacOrBindOnce(fdisjs, vsym, true, vnames, hasg, guard, body, nextAcc, stbl, gid, true)
	}
}

// Bounded AST node counter. Walk each cdr spine directly and queue only nested pair heads.
func xaMacCountNodesSpine(e any, stk any, cnt any, maxcnt any) any {
	if (cnt > maxcnt) {
		return cnt
	} else if (!pairp(e)) {
		return xaMacCountNodesLim(stk, (cnt + 1), maxcnt)
	} else if pairp(alHead(e)) {
		return xaMacCountNodesSpine(alTail(e), alCons(alHead(e), stk), (cnt + 1), maxcnt)
	} else {
		return xaMacCountNodesSpine(alTail(e), stk, (cnt + 2), maxcnt)
	}
}

// Bounded explicit-stack AST node counter used to short-circuit sandbox size checks.
func xaMacCountNodesLim(stk any, cnt any, maxcnt any) any {
	if (stk == nil) {
		return cnt
	} else if (cnt > maxcnt) {
		return cnt
	} else {
		return xaMacCountNodesSpine(alHead(stk), alTail(stk), cnt, maxcnt)
	}
}

// Enforces the sandbox expansion size limit (`__sbx_nodelim`) to block exponential macro-expansion bombs.
func xaMacSbxChk(expr any, stbl any) any {
	hit := xaAvlGet("__sbx_nodelim", stbl)
	if (hit == nil) {
		return true
	} else {
		lim := alTail(hit)
		if (xaMacCountNodesLim([]any{expr}, 0, lim) > lim) {
			panic("Sandbox error: expanded expression too large")
		} else {
			return true
		}
	}
}

// Right-folds multiple sub-clauses for the same ADT variant into a fallback chain ending at `elsebody`.
func xaMacAdtSubchainLoop(rsubs any, vsym any, stbl any, gid any, acc any) any {
	if (rsubs == nil) {
		return alCons(acc, gid)
	} else {
		sc := alHead(rsubs)
		fargs := nth(0, sc)
		hasg := nth(1, sc)
		guard := nth(2, sc)
		body := xaMacMkProgn(nth(3, sc))
		sr := xaMacAdtSubOne(fargs, hasg, guard, body, vsym, stbl, gid, acc)
		_chk := xaMacSbxChk(alHead(sr), stbl)
		return xaMacAdtSubchainLoop(alTail(rsubs), vsym, stbl, alTail(sr), alHead(sr))
	}
}

// Emits `case` jump-table arms per ADT variant with runtime arity-corruption guards and fast direct `let` bindings.
func xaMacAdtBuildArms(vmeta any, vcls any, vsym any, stbl any, elsebody any, gid any, arms any) any {
	if (vmeta == nil) {
		return alCons(reverse(arms), gid)
	} else {
		vent := alHead(vmeta)
		vname := nth(0, vent)
		tagk := nth(1, vent)
		exp := xaListLen(nth(2, vent))
		subs := xaMacAdtCollectSubs(vcls, vname, nil)
		if (subs == nil) {
			return xaMacAdtBuildArms(alTail(vmeta), vcls, vsym, stbl, elsebody, gid, arms)
		} else {
			s0 := alHead(subs)
			if ((alTail(subs) == nil) &&
				(nth(1, s0) == nil) &&
				alTruthy(xaMacAdtSimpleFieldsP(nth(0, s0), stbl))) {
				bnds := xaMacAdtBuildBnds(nth(0, s0), vsym, 1, nil)
				bexpr := xaMacMkProgn(nth(3, s0))
				armbody0 := func() any { if (bnds == nil) { return bexpr }; return []any{alSym("let"), bnds, bexpr} }()
				armbody := []any{
					alSym("if"),
					[]any{alSym("__xa_b_fx="), []any{alSym("__xa_b_vec-len"), vsym}, (exp + 1)},
					armbody0,
					[]any{alSym("__xa_b_error"), "Match error: corrupted ADT arity"},
				}
				arm := []any{[]any{tagk}, armbody}
				return xaMacAdtBuildArms(alTail(vmeta), vcls, vsym, stbl, elsebody, gid, alCons(arm, arms))
			} else {
				cr := xaMacAdtSubchainLoop(reverse(subs), vsym, stbl, gid, elsebody)
				armbody := []any{
					alSym("if"),
					[]any{alSym("__xa_b_fx="), []any{alSym("__xa_b_vec-len"), vsym}, (exp + 1)},
					alHead(cr),
					[]any{alSym("__xa_b_error"), "Match error: corrupted ADT arity"},
				}
				arm := []any{[]any{tagk}, armbody}
				return xaMacAdtBuildArms(alTail(vmeta), vcls, vsym, stbl, elsebody, alTail(cr), alCons(arm, arms))
			}
		}
	}
}

// Pushes `or`-pattern alternatives onto the duplicate-variable checker worklist, capping expansion at 64 branches.
func xaMacPatDupPushOr(args any, rem any, seen any, alts any, brcnt any) any {
	if (args == nil) {
		return alCons(alts, brcnt)
	} else {
		nb := (brcnt + 1)
		if (nb > 64) {
			panic("Match error: pattern or-expansion limit exceeded")
		} else {
			return xaMacPatDupPushOr(
				alTail(args),
				rem,
				seen,
				alCons(alCons(alCons(alHead(args), rem), seen), alts),
				nb,
			)
		}
	}
}

// Explicit-stack checker verifying no match pattern binds the same variable twice along any `or` path.
func xaMacPatDupLoop(stk any, seen any, alts any, allowAdt any, stbl any, brcnt any, orsteps any, steps any) any {
	if (steps > 65536) {
		panic("Match pattern complexity limit exceeded")
	} else {
		nsteps := (steps + 1)
		if (stk == nil) {
			if (alts == nil) {
				return true
			} else {
				nx := alHead(alts)
				return xaMacPatDupLoop(alHead(nx), alTail(nx), alTail(alts), allowAdt, stbl, brcnt, orsteps, nsteps)
			}
		} else {
			p := alHead(stk)
			rem := alTail(stk)
			if alTruthy(func() any { if alTruthy(xaMacPatIsVarP(p)) { return func() any { if alTruthy(allowAdt) { return (xaSbHasP(alCat("__data_var:", stringDowncase(alStr(p))), stbl) == nil) }; return true }() }; return nil }()) {
				nm := alStr(p)
				low := stringDowncase(nm)
				if (!(xaSbHasP(low, seen) == nil)) {
					panic(alCat("Match error: duplicate pattern variable ", nm))
				} else {
					return xaMacPatDupLoop(rem, xaAvlPut(low, true, seen), alts, allowAdt, stbl, brcnt, orsteps, nsteps)
				}
			} else if (pairp(p) == nil) {
				return xaMacPatDupLoop(rem, seen, alts, allowAdt, stbl, brcnt, orsteps, nsteps)
			} else {
				hd := alHead(p)
				if (symbolp(hd) == nil) {
					return xaMacPatDupLoop(rem, seen, alts, allowAdt, stbl, brcnt, orsteps, nsteps)
				} else {
					hn := stringDowncase(alStr(hd))
					if (xaProperListP(alTail(p)) == nil) {
						panic(func() any { if alEqual(hn, "or") { return "match: invalid or pattern" }; return "match: invalid pattern list" }())
					} else if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
						return xaMacPatDupLoop(rem, seen, alts, allowAdt, stbl, brcnt, orsteps, nsteps)
					} else if alEqual(hn, "or") {
						nos := (orsteps + 1)
						if (nos > 512) {
							panic("Match error: pattern or-expansion limit exceeded")
						} else if (alTail(p) == nil) {
							return xaMacPatDupLoop(rem, seen, alts, allowAdt, stbl, brcnt, nos, nsteps)
						} else {
							pr := xaMacPatDupPushOr(alTail(alTail(p)), rem, seen, alts, brcnt)
							return xaMacPatDupLoop(
								alCons(alHead(alTail(p)), rem),
								seen,
								alHead(pr),
								allowAdt,
								stbl,
								alTail(pr),
								nos,
								nsteps,
							)
						}
					} else {
						return xaMacPatDupLoop(
							xaRevPrepend(alTail(p), rem),
							seen,
							alts,
							allowAdt,
							stbl,
							brcnt,
							orsteps,
							nsteps,
						)
					}
				}
			}
		}
	}
}

// Enforces duplicate-variable and `or`-variable-consistency invariants across every clause of a `match`.
func xaMacCheckClauseDups(scls any, allowAdt any, stbl any) any {
	if (scls == nil) {
		return true
	} else {
		cl := alHead(scls)
		_ok := func() any { if pairp(cl) { return xaMacPatDupLoop([]any{alHead(cl)}, nil, nil, allowAdt, stbl, 1, 0, 0) }; return true }()
		_orok := func() any { if pairp(cl) { return xaMacCheckOrVarsPat(alHead(cl), allowAdt, stbl) }; return true }()
		return xaMacCheckClauseDups(alTail(scls), allowAdt, stbl)
	}
}

// Tests whether an ADT `or`-pattern spans more than one variant, disabling single-variant `case` grouping.
func xaMacAdtOrMultiP(alts any, seen any) any {
	if (alts == nil) {
		return nil
	} else {
		p := alHead(alts)
		if (pairp(p) && symbolp(alHead(p))) {
			hn := stringDowncase(alStr(alHead(p)))
			if alEqual(hn, "or") {
				return xaMacAdtOrMultiP(xaAppendFast(alTail(p), alTail(alts)), seen)
			} else if (seen == nil) {
				return xaMacAdtOrMultiP(alTail(alts), hn)
			} else if alEqual(hn, seen) {
				return xaMacAdtOrMultiP(alTail(alts), seen)
			} else {
				return true
			}
		} else if symbolp(p) {
			sn := stringDowncase(alStr(p))
			if (seen == nil) {
				return xaMacAdtOrMultiP(alTail(alts), sn)
			} else if alEqual(sn, seen) {
				return xaMacAdtOrMultiP(alTail(alts), seen)
			} else {
				return true
			}
		} else {
			return true
		}
	}
}

// Forces sequential lowering when grouping an OR arm by tag could change its guard or alternative order.
func xaMacAdtNeedsSequentialOrP(vcls any, stbl any) any {
	if (vcls == nil) {
		return nil
	} else {
		pat := nth(0, alHead(vcls))
		if (pairp(pat) && symbolp(alHead(pat)) && alEqual(stringDowncase(alStr(alHead(pat))), "or")) {
			if (alTruthy(nth(1, alHead(vcls))) || alTruthy(xaMacAdtOrMultiP(alTail(pat), nil))) {
				return true
			} else {
				return xaMacAdtNeedsSequentialOrP(alTail(vcls), stbl)
			}
		} else {
			return xaMacAdtNeedsSequentialOrP(alTail(vcls), stbl)
		}
	}
}

// Counts unquoted occurrences of a placeholder symbol to check whether `case` arms fall back to the `else` expression.
func xaMacCountSymLoop(stk any, target any, cnt any) any {
	if (stk == nil) {
		return cnt
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if alEq(e, target) {
			return xaMacCountSymLoop(rem, target, (cnt + 1))
		} else if pairp(e) {
			hd := alHead(e)
			if (symbolp(hd) &&
				(alEqual(stringDowncase(alStr(hd)), "quote") || alEqual(alStr(hd), "__xa_vec_lit"))) {
				return xaMacCountSymLoop(rem, target, cnt)
			} else {
				return xaMacCountSymLoop(alCons(alHead(e), alCons(alTail(e), rem)), target, cnt)
			}
		} else {
			return xaMacCountSymLoop(rem, target, cnt)
		}
	}
}

// Explicit-stack rewriter substituting the `else` placeholder symbol inside generated ADT `case` arms.
func xaMacSubstSymEval(expr any, target any, rep any, kstk any) any {
	if alEq(expr, target) {
		return xaMacSubstSymCont(rep, target, rep, kstk)
	} else if pairp(expr) {
		hd := alHead(expr)
		if (symbolp(hd) &&
			(alEqual(stringDowncase(alStr(hd)), "quote") || alEqual(alStr(hd), "__xa_vec_lit"))) {
			return xaMacSubstSymCont(expr, target, rep, kstk)
		} else {
			return xaMacSubstSymEval(hd, target, rep, alCons([]any{0, alTail(expr)}, kstk))
		}
	} else {
		return xaMacSubstSymCont(expr, target, rep, kstk)
	}
}

// Continuation step of `xa-mac-subst-sym-eval` rebuilding cons cells bottom-up.
func xaMacSubstSymCont(val any, target any, rep any, kstk any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		if alEqual(alHead(fr), 0) {
			return xaMacSubstSymEval(nth(1, fr), target, rep, alCons([]any{1, val}, rem))
		} else {
			return xaMacSubstSymCont(alCons(nth(1, fr), val), target, rep, rem)
		}
	}
}

// Main `match` macro expander: validates patterns, checks ADT exhaustiveness, and emits a tag `case` table
// or `if` chain.
func xaMacExpandMatch(scrut any, clauses any, stbl any, gid any) any {
	scls0 := xaMacSplitAllClauses(clauses, nil)
	adt := xaMacAdtDetect(clauses, stbl)
	allowAdt := alOr((!(adt == nil)), func() any { return xaMacHasAnyAdtP(clauses, stbl) })
	_dup := xaMacCheckClauseDups(scls0, allowAdt, stbl)
	gp := xaMacGensym(gid)
	vsym := alHead(gp)
	gid1 := alTail(gp)
	res := func() any {
		if (adt == nil) {
			cr := xaMacMatchSclsLoop(reverse(scls0), vsym, allowAdt, stbl, gid1, nil)
			return alCons([]any{alSym("let"), []any{[]any{vsym, scrut}}, alHead(cr)}, alTail(cr))
		} else {
			tname := alHead(adt)
			vmeta := nth(1, adt)
			scls := xaMacAdtNormScls(scls0, nil)
			vres := xaMacAdtValidateScls(scls, tname, stbl, nil, nil, nil, nil, true)
			seen := nth(0, vres)
			haswild := nth(1, vres)
			canjtbl := nth(2, vres)
			targs := xaMacScrutTargs(scrut, tname, stbl)
			_ok := func() any { if (haswild == nil) { return xaMacAdtCheckExhaust(vmeta, seen, tname, scls, targs, stbl) }; return true }()
			sp := func() any { if alTruthy(canjtbl) { return xaMacAdtSplitWilds(scls, stbl, nil) }; return nil }()
			if ((canjtbl == nil) || alTruthy(xaMacAdtNeedsSequentialOrP(alHead(sp), stbl))) {
				cr := xaMacMatchSclsLoop(
					reverse(scls),
					vsym,
					true,
					stbl,
					gid1,
					func() any { if alTruthy(haswild) { return nil }; return []any{alSym("__xa_b_error"), "Match failure"} }(),
				)
				return alCons([]any{alSym("let"), []any{[]any{vsym, scrut}}, alHead(cr)}, alTail(cr))
			} else {
				vcls := alHead(sp)
				wcls := alTail(sp)
				egp := xaMacGensym(gid1)
				esym := alHead(egp)
				ar := xaMacAdtBuildArms(vmeta, vcls, vsym, stbl, esym, alTail(egp), nil)
				scnt := xaMacCountSymLoop([]any{alHead(ar)}, esym, 0)
				if ((scnt > 0) && (!(wcls == nil))) {
					cr := xaMacMatchSclsLoop(
						reverse(scls),
						vsym,
						true,
						stbl,
						alTail(egp),
						func() any { if alTruthy(haswild) { return nil }; return []any{alSym("__xa_b_error"), "Match failure"} }(),
					)
					return alCons([]any{alSym("let"), []any{[]any{vsym, scrut}}, alHead(cr)}, alTail(cr))
				} else {
					er := func() any {
						if (wcls == nil) {
							return alCons([]any{alSym("__xa_b_error"), "Match failure"}, alTail(ar))
						} else {
							return xaMacMatchSclsLoop(
								reverse(wcls),
								vsym,
								true,
								stbl,
								alTail(ar),
								func() any { if alTruthy(haswild) { return nil }; return []any{alSym("__xa_b_error"), "Match failure"} }(),
							)
						}
					}()
					elsebody := alHead(er)
					arms2 := func() any { if alEqual(scnt, 0) { return alHead(ar) }; return xaMacSubstSymEval(alHead(ar), esym, elsebody, nil) }()
					tagexpr := []any{
						alSym("if"),
						[]any{
							alSym("and"),
							[]any{alSym("__xa_b_vecp"), vsym},
							[]any{alSym("__xa_b_fx>="), []any{alSym("__xa_b_vec-len"), vsym}, 1},
						},
						[]any{alSym("__xa_b_vec-ref"), vsym, 0},
						-1,
					}
					caseexpr := alCons(alSym("case"), alCons(tagexpr, xaAppendFast(arms2, []any{[]any{alSym("else"), elsebody}})))
					return alCons([]any{alSym("let"), []any{[]any{vsym, scrut}}, caseexpr}, alTail(er))
				}
			}
		}
	}()
	_chk := xaMacSbxChk(alHead(res), stbl)
	return res
}

// Explicit-stack continuation helper recursively macro-expanding every element of a list.
func xaMacRwList(xs any, kstk any, stbl any, gid any) any {
	if (xs == nil) {
		return xaMacRwCont(nil, kstk, stbl, gid)
	} else {
		return xaMacRwEval(alHead(xs), alCons([]any{0, nil, alTail(xs)}, kstk), stbl, gid)
	}
}

// Explicit-stack continuation helper macro-expanding `case` clause bodies while leaving key datums intact.
func xaMacRwClauses(cls any, kstk any, stbl any, gid any) any {
	if (cls == nil) {
		return xaMacRwCont(nil, kstk, stbl, gid)
	} else {
		cl0 := alHead(cls)
		return xaMacRwList(alTail(cl0), alCons([]any{4, nil, alTail(cls), alHead(cl0)}, kstk), stbl, gid)
	}
}

// Validates a typed `let`/`let*` binder `((x T) init)` and returns `(unique-base . raw-type)` so macro
// expansion preserves the declared type for `xa-gtyp-*` checking.
func xaMacRwBndTypeIn(b any, stbl any) any {
	if (pairp(b) && pairp(alHead(b))) {
		lhs := alHead(b)
		if ((symbolp(alHead(lhs)) == nil) ||
			(pairp(alTail(lhs)) == nil) ||
			(!(alTail(alTail(lhs)) == nil))) {
			panic("Invalid typed binding in let/let*")
		} else {
			rawt := nth(1, lhs)
			_vchk := xaChkNotValuesType(rawt)
			fntp := func() any {
				if (stbl == nil) {
					return nil
				} else {
					h := xaAvlGet("__fn_tparams", stbl)
					if (h == nil) {
						return nil
					} else {
						return alTail(h)
					}
				}
			}()
			_chk := xaNormTypeValIn(rawt, stbl, nil, fntp, true)
			utyp := func() any { if alTruthy(xaTypeIsUniqueP(rawt)) { return xaTypeUniqueBase(rawt) }; return nil }()
			return alCons(utyp, rawt)
		}
	} else {
		return nil
	}
}

// Validates a typed `let`/`let*` binder `((x T) init)` and returns the base container name when `T` is `!T`.
func xaMacRwBndUniqueIn(b any, stbl any) any {
	ti := xaMacRwBndTypeIn(b, stbl)
	if (ti == nil) {
		return nil
	} else {
		return alHead(ti)
	}
}

// Explicit-stack macro rewriter for `let`/`let*` that strips/checks binder types and tags `!T` bindings
// with `__xa_uniq`.
func xaMacRwLet(hd any, args any, kstk any, stbl any, gid any) any {
	bnds := alHead(args)
	body := alTail(args)
	if (bnds == nil) {
		return xaMacRwList(body, alCons([]any{1, []any{hd, nil}}, kstk), stbl, gid)
	} else {
		b0 := alHead(bnds)
		return xaMacRwEval(
			nth(1, b0),
			alCons([]any{2, hd, nil, alTail(bnds), body, xaMacBndVar(b0), xaMacRwBndTypeIn(b0, stbl)}, kstk),
			stbl,
			gid,
		)
	}
}

// Explicit-stack macro rewriter expanding all test and body expressions of a `cond` form.
func xaMacRwCond(hd any, args any, kstk any, stbl any, gid any) any {
	if (args == nil) {
		return xaMacRwCont([]any{hd}, kstk, stbl, gid)
	} else {
		k1 := alCons([]any{1, []any{hd}}, kstk)
		return xaMacRwList(alHead(args), alCons([]any{3, nil, alTail(args)}, k1), stbl, gid)
	}
}

// Parses `recv-match` clauses (patterns, `:when` guards, and final `((:after ms) ...)` timeout) with syntax checks.
func xaMacParseRecvRaw(clauses any, seenAfter any, pcls any, afterSpec any) any {
	if (clauses == nil) {
		if ((pcls == nil) && (seenAfter == nil)) {
			panic("recv-match: expected at least one clause")
		} else {
			return []any{reverse(pcls), seenAfter, afterSpec}
		}
	} else if (pairp(clauses) == nil) {
		panic("Malformed recv-match: improper argument list")
	} else {
		cl := alHead(clauses)
		if ((pairp(cl) == nil) || (xaProperListP(cl) == nil)) {
			panic("recv-match: invalid clause")
		} else if alTruthy(seenAfter) {
			panic("recv-match: :after clause must be last")
		} else {
			c0 := alHead(cl)
			if (symbolp(c0) && alEqual(stringDowncase(alStr(c0)), ":after")) {
				panic("recv-match: :after clause must be ((:after timeout-ms) body...)")
			} else if (pairp(c0) && symbolp(alHead(c0)) && alEqual(stringDowncase(alStr(alHead(c0))), ":after")) {
				if ((pairp(alTail(c0)) == nil) || (!(alTail(alTail(c0)) == nil))) {
					panic("recv-match: :after expects 1 timeout expression")
				} else {
					return xaMacParseRecvRaw(alTail(clauses), true, pcls, alCons(nth(1, c0), alTail(cl)))
				}
			} else {
				crest := alTail(cl)
				if (pairp(crest) &&
					symbolp(alHead(crest)) &&
					alEqual(stringDowncase(alStr(alHead(crest))), ":when")) {
					if (pairp(alTail(crest)) == nil) {
						panic("recv-match: :when expects guard expression")
					} else {
						item := []any{xaMacNormTopElse(c0), true, nth(1, crest), alTail(alTail(crest))}
						return xaMacParseRecvRaw(alTail(clauses), nil, alCons(item, pcls), afterSpec)
					}
				} else {
					item := []any{xaMacNormTopElse(c0), nil, true, crest}
					return xaMacParseRecvRaw(alTail(clauses), nil, alCons(item, pcls), afterSpec)
				}
			}
		}
	}
}

// Encodes parsed `recv-match` clauses as pseudo-clauses so `xa-mac-rw-clauses` expands guards and bodies uniformly.
func xaMacRecvToClausesLoop(pcls any, acc any) any {
	if (pcls == nil) {
		return reverse(acc)
	} else {
		cl := alHead(pcls)
		enc := alCons([]any{alHead(cl), nth(1, cl)}, alCons(nth(2, cl), nth(3, cl)))
		return xaMacRecvToClausesLoop(alTail(pcls), alCons(enc, acc))
	}
}

// Appends any `:after` timeout arm under `__xa_after_tag` onto the encoded `recv-match` clause list.
func xaMacRecvToClauses(parsed any) any {
	base := xaMacRecvToClausesLoop(alHead(parsed), nil)
	if alTruthy(nth(1, parsed)) {
		return xaAppendFast(base, []any{alCons([]any{alSym("__xa_after_tag")}, nth(2, parsed))})
	} else {
		return base
	}
}

// Scans `recv-match` pattern heads for ADT variants to enable ADT pattern matching on mailbox messages.
func xaMacAdtDetectRecv(pcls any, stbl any) any {
	if (pcls == nil) {
		return nil
	} else {
		cl := alHead(pcls)
		hit := xaMacAdtDetectPat([]any{alHead(alHead(cl))}, stbl)
		if (hit == nil) {
			return xaMacAdtDetectRecv(alTail(pcls), stbl)
		} else {
			return hit
		}
	}
}

// Separates expanded `recv-match` pattern clauses from the optional `__xa_after_tag` timeout arm.
func xaMacRecvSplitAfter(rws any, pacc any) any {
	if (rws == nil) {
		return []any{reverse(pacc), nil, nil}
	} else {
		cl := alHead(rws)
		if alEqual(alHead(alHead(cl)), alSym("__xa_after_tag")) {
			return []any{reverse(pacc), true, alTail(cl)}
		} else {
			return xaMacRecvSplitAfter(alTail(rws), alCons(cl, pacc))
		}
	}
}

// Emits the AST loop restoring skipped message envelopes to the actor stash in original arrival order.
func xaMacRecvStashExpr(qsym any, sksym any) any {
	return []any{
		alSym("progn"),
		[]any{
			alSym("__xa_while"),
			[]any{alSym("__xa_b_pairp"), sksym},
			[]any{
				alSym("progn"),
				[]any{
					alSym("__xa_setq"),
					qsym,
					[]any{alSym("__xa_b_cons"), []any{alSym("__xa_b_car"), sksym}, qsym},
				},
				[]any{alSym("__xa_setq"), sksym, []any{alSym("__xa_b_cdr"), sksym}},
			},
		},
		[]any{alSym("__xa_recv_stash_put"), qsym},
	}
}

// Wraps a `recv-match` `:when` guard: installs the skipped, peeked and remaining stash envelopes in `TLS[65480]` FIFO
// order (enveloping an MPSC message once), then reconciles the post-guard stash purely by envelope identity. The
// installed view is cached in the view symbol (rsyms 10) and reused while it stays exact (skipping a message keeps
// its content), so a scan of N messages whose guards all run builds the view once instead of N times.
func xaMacRecvGuardWrap(rguard any, rsyms any, gid any) any {
	mgsym := nth(0, rsyms)
	qsym := nth(1, rsyms)
	sksym := nth(2, rsyms)
	stlsym := nth(5, rsyms)
	q0oksym := nth(7, rsyms)
	mesym := nth(9, rsyms)
	vwsym := nth(10, rsyms)
	g0 := xaMacGensym(gid)
	accsym := alHead(g0)
	g1 := xaMacGensym(alTail(g0))
	tmpsym := alHead(g1)
	g2 := xaMacGensym(alTail(g1))
	savedsym := alHead(g2)
	g3 := xaMacGensym(alTail(g2))
	gvsym := alHead(g3)
	g4 := xaMacGensym(alTail(g3))
	postsym := alHead(g4)
	g5 := xaMacGensym(alTail(g4))
	sfsym := alHead(g5)
	g6 := xaMacGensym(alTail(g5))
	cursym := alHead(g6)
	g7 := xaMacGensym(alTail(g6))
	nsksym := alHead(g7)
	buildSaved := []any{
		alSym("let"),
		[]any{[]any{accsym, []any{alSym("__xa_b_cons"), mesym, qsym}}, []any{tmpsym, sksym}},
		[]any{
			alSym("__xa_while"),
			[]any{alSym("__xa_b_pairp"), tmpsym},
			[]any{
				alSym("progn"),
				[]any{
					alSym("__xa_setq"),
					accsym,
					[]any{alSym("__xa_b_cons"), []any{alSym("__xa_b_car"), tmpsym}, accsym},
				},
				[]any{alSym("__xa_setq"), tmpsym, []any{alSym("__xa_b_cdr"), tmpsym}},
			},
		},
		accsym,
	}
	reconcile := []any{
		alSym("let"),
		[]any{[]any{sfsym, savedsym}, []any{cursym, postsym}, []any{nsksym, nil}},
		[]any{alSym("__xa_setq"), q0oksym, nil},
		[]any{alSym("__xa_setq"), vwsym, nil},
		[]any{
			alSym("__xa_while"),
			[]any{
				alSym("and"),
				[]any{alSym("__xa_b_pairp"), cursym},
				[]any{alSym("__xa_b_not"), []any{alSym("__xa_b_eq"), []any{alSym("__xa_b_car"), sfsym}, mesym}},
			},
			[]any{
				alSym("if"),
				[]any{alSym("__xa_b_eq"), []any{alSym("__xa_b_car"), cursym}, []any{alSym("__xa_b_car"), sfsym}},
				[]any{
					alSym("progn"),
					[]any{
						alSym("__xa_setq"),
						nsksym,
						[]any{alSym("__xa_b_cons"), []any{alSym("__xa_b_car"), cursym}, nsksym},
					},
					[]any{alSym("__xa_setq"), cursym, []any{alSym("__xa_b_cdr"), cursym}},
					[]any{alSym("__xa_setq"), sfsym, []any{alSym("__xa_b_cdr"), sfsym}},
				},
				[]any{alSym("__xa_setq"), sfsym, []any{alSym("__xa_b_cdr"), sfsym}},
			},
		},
		[]any{alSym("__xa_setq"), sksym, nsksym},
		[]any{
			alSym("if"),
			[]any{
				alSym("and"),
				[]any{alSym("__xa_b_pairp"), cursym},
				[]any{alSym("__xa_b_eq"), []any{alSym("__xa_b_car"), cursym}, mesym},
			},
			[]any{alSym("__xa_setq"), qsym, []any{alSym("__xa_b_cdr"), cursym}},
			[]any{
				alSym("progn"),
				[]any{alSym("__xa_setq"), stlsym, true},
				[]any{alSym("__xa_setq"), qsym, cursym},
			},
		},
	}
	wrapped := []any{
		alSym("progn"),
		[]any{
			alSym("if"),
			mesym,
			nil,
			[]any{alSym("__xa_setq"), mesym, []any{alSym("__xa_b_cons"), mgsym, nil}},
		},
		[]any{
			alSym("let"),
			[]any{
				[]any{
					savedsym,
					[]any{
						alSym("progn"),
						[]any{alSym("if"), vwsym, nil, []any{alSym("__xa_setq"), vwsym, buildSaved}},
						vwsym,
					},
				},
			},
			[]any{alSym("__xa_recv_stash_put"), savedsym},
			[]any{
				alSym("let"),
				[]any{[]any{gvsym, rguard}},
				[]any{
					alSym("let"),
					[]any{[]any{postsym, []any{alSym("__xa_recv_stash_take")}}},
					[]any{alSym("if"), []any{alSym("__xa_b_eq"), postsym, savedsym}, nil, reconcile},
				},
				gvsym,
			},
		},
	}
	return alCons(wrapped, alTail(g7))
}

// Checks whether any parsed `recv-match` pattern clause carries a `:when` guard.
func xaMacRecvHasGuardP(pcls any) any {
	if (pcls == nil) {
		return nil
	} else if alTruthy(nth(1, alHead(alHead(pcls)))) {
		return true
	} else {
		return xaMacRecvHasGuardP(alTail(pcls))
	}
}

// Returns list of pattern variable symbols for a `recv-match` pattern.
func xaMacRecvPvars(pat any, allowAdt any, stbl any) any {
	return xaMacStrsToSyms(
		reverse(xaMacAvlValsStk([]any{xaMacPatFlatVarsLoop([]any{pat}, allowAdt, stbl, nil)}, nil)),
		nil,
	)
}

// Generates gensym capture temporaries for each pattern variable.
func xaMacRecvGenCaps(pvars any, gid any, acc any) any {
	if (pvars == nil) {
		return alCons(reverse(acc), gid)
	} else {
		g := xaMacGensym(gid)
		return xaMacRecvGenCaps(alTail(pvars), alTail(g), alCons(alHead(g), acc))
	}
}

// Builds `__xa_setq` capture chain copying pattern variables into their capture temps.
func xaMacRecvCapSetqs(pvars any, caps any, acc any) any {
	if (pvars == nil) {
		return reverse(acc)
	} else {
		return xaMacRecvCapSetqs(
			alTail(pvars),
			alTail(caps),
			alCons([]any{alSym("__xa_setq"), alHead(caps), alHead(pvars)}, acc),
		)
	}
}

// Accumulates `(cap nil)` let-bindings for capture temporaries.
func xaMacRecvAccCapbnds(caps any, acc any) any {
	if (caps == nil) {
		return acc
	} else {
		return xaMacRecvAccCapbnds(alTail(caps), alCons([]any{alHead(caps), nil}, acc))
	}
}

// Zips pattern variable symbols and capture temps into `((v1 cap1) ...)` let-bindings.
func xaMacRecvZipBnds(pvars any, caps any, acc any) any {
	if (pvars == nil) {
		return reverse(acc)
	} else {
		return xaMacRecvZipBnds(alTail(pvars), alTail(caps), alCons([]any{alHead(pvars), alHead(caps)}, acc))
	}
}

// Wraps a clause body in a `let` rebinding pattern variables from their capture temporaries.
func xaMacRecvRebindBody(pvars any, caps any, bexpr any) any {
	if (pvars == nil) {
		return bexpr
	} else {
		return []any{alSym("let"), xaMacRecvZipBnds(pvars, caps, nil), bexpr}
	}
}

// Tail-recursively folds reversed dispatch entries into an `if`-chain dispatching on `armsym`.
func xaMacRecvBuildDispatchLoop(rdinfo any, armsym any, acc any) any {
	if (rdinfo == nil) {
		return acc
	} else {
		entry := alHead(rdinfo)
		aidx := alHead(entry)
		pvars := nth(1, entry)
		caps := nth(2, entry)
		bexpr := nth(3, entry)
		rbody := xaMacRecvRebindBody(pvars, caps, bexpr)
		return xaMacRecvBuildDispatchLoop(
			alTail(rdinfo),
			armsym,
			[]any{alSym("if"), []any{alSym("__xa_b_eq"), armsym, aidx}, rbody, acc},
		)
	}
}

// Builds an `if`-chain dispatching on `armsym` to evaluate each clause body in tail position.
// When `has-fb` is nil, the last arm becomes the unconditional else branch (no dead-nil residual).
func xaMacRecvBuildDispatch(dinfo any, armsym any, hasFb any, fallback any) any {
	if (dinfo == nil) {
		return fallback
	} else {
		rd := reverse(dinfo)
		if alTruthy(hasFb) {
			return xaMacRecvBuildDispatchLoop(rd, armsym, fallback)
		} else {
			lastE := alHead(rd)
			lastBody := xaMacRecvRebindBody(nth(1, lastE), nth(2, lastE), nth(3, lastE))
			return xaMacRecvBuildDispatchLoop(alTail(rd), armsym, lastBody)
		}
	}
}

// Compiles `recv-match` arms with TCO: pattern tests capture variables and set an arm index inside the loop,
// then clause bodies execute in tail position after the loop via dispatch on the arm index.
func xaMacRecvClausesLoop(rcls any, rsyms any, anyG any, allowAdt any, stbl any, gid any, acc any, aidx any, dacc any, capbnds any) any {
	if (rcls == nil) {
		mexpr := func() any {
			if (acc == nil) {
				return nil
			} else if (alTail(acc) == nil) {
				return alHead(acc)
			} else {
				return alCons(alSym("or"), acc)
			}
		}()
		return []any{mexpr, gid, reverse(dacc), reverse(capbnds)}
	} else {
		mgsym := nth(0, rsyms)
		qsym := nth(1, rsyms)
		sksym := nth(2, rsyms)
		rssym := nth(3, rsyms)
		dnsym := nth(4, rsyms)
		stlsym := nth(5, rsyms)
		q0sym := nth(6, rsyms)
		q0oksym := nth(7, rsyms)
		fromqsym := nth(8, rsyms)
		cl := alHead(rcls)
		hdr := alHead(cl)
		pat := alHead(hdr)
		hasg := nth(1, hdr)
		rguard0 := alHead(alTail(cl))
		rbody := alTail(alTail(cl))
		_dup := xaMacPatDupLoop([]any{pat}, nil, nil, allowAdt, stbl, 1, 0, 0)
		_orok := xaMacCheckOrVarsPat(pat, allowAdt, stbl)
		bexpr0 := xaMacMkProgn(rbody)
		pvars := xaMacRecvPvars(pat, allowAdt, stbl)
		gc := xaMacRecvGenCaps(pvars, gid, nil)
		caps := alHead(gc)
		gid1 := alTail(gc)
		capSetqs := xaMacRecvCapSetqs(pvars, caps, nil)
		act := alCons(alSym("progn"), alCons([]any{
			alSym("if"),
			[]any{alSym("and"), []any{alSym("__xa_b_not"), fromqsym}, q0oksym},
			[]any{alSym("__xa_recv_stash_put"), q0sym},
			xaMacRecvStashExpr(qsym, sksym),
		}, xaAppendFast(
			capSetqs,
			[]any{[]any{alSym("__xa_setq"), rssym, aidx}, []any{alSym("__xa_setq"), dnsym, true}, true},
		)))
		gw := func() any { if alTruthy(hasg) { return xaMacRecvGuardWrap(rguard0, rsyms, gid1) }; return alCons(rguard0, gid1) }()
		mr := xaMacMatchClauseOne(pat, hasg, alHead(gw), act, mgsym, allowAdt, stbl, alTail(gw), nil)
		clExpr := func() any { if alTruthy(anyG) { return []any{alSym("if"), stlsym, nil, alHead(mr)} }; return alHead(mr) }()
		dentry := []any{aidx, pvars, caps, bexpr0}
		newCapbnds := xaMacRecvAccCapbnds(caps, capbnds)
		return xaMacRecvClausesLoop(
			alTail(rcls),
			rsyms,
			anyG,
			allowAdt,
			stbl,
			alTail(mr),
			alCons(clExpr, acc),
			(aidx + 1),
			alCons(dentry, dacc),
			newCapbnds,
		)
	}
}

// Emits the guarded `recv-match` mailbox drain run after each blocking pull: it invalidates the cached guard view and
// moves up to 64 + (messages drained so far) further already-queued messages into the scan queue as envelopes, so the
// view is rebuilt once per batch rather than once per message. Draining stops at an empty mailbox (never blocks).
func xaMacRecvDrainExprs(qsym any, q0oksym any, vwsym any, dtsym any, dasym any, dcsym any, dmsym any, dgsym any) any {
	return []any{
		[]any{alSym("__xa_setq"), vwsym, nil},
		[]any{
			alSym("let"),
			[]any{[]any{dasym, nil}, []any{dcsym, 0}, []any{dmsym, true}},
			[]any{
				alSym("__xa_while"),
				dmsym,
				[]any{
					alSym("if"),
					[]any{alSym("__xa_b_fx<"), dcsym, []any{alSym("__xa_b_fx+"), dtsym, 64}},
					[]any{
						alSym("let"),
						[]any{[]any{dgsym, []any{alSym("__xa_recv_mbox_raw"), 0}}},
						[]any{
							alSym("if"),
							[]any{alSym("__xa_b_null"), dgsym},
							[]any{alSym("__xa_setq"), dmsym, nil},
							[]any{
								alSym("progn"),
								[]any{
									alSym("__xa_setq"),
									dasym,
									[]any{
										alSym("__xa_b_cons"),
										[]any{alSym("__xa_b_cons"), []any{alSym("__xa_b_cdr"), dgsym}, nil},
										dasym,
									},
								},
								[]any{alSym("__xa_setq"), dcsym, []any{alSym("__xa_b_fx+"), dcsym, 1}},
							},
						},
					},
					[]any{alSym("__xa_setq"), dmsym, nil},
				},
			},
			[]any{
				alSym("if"),
				[]any{alSym("__xa_b_null"), dasym},
				nil,
				[]any{
					alSym("progn"),
					[]any{alSym("__xa_setq"), qsym, []any{alSym("__xa_b_reverse"), dasym}},
					[]any{alSym("__xa_setq"), q0oksym, nil},
					[]any{alSym("__xa_setq"), dtsym, []any{alSym("__xa_b_fx+"), dtsym, dcsym}},
				},
			},
		},
	}
}

// Lowers `recv-match` into an actor mailbox-scanning `__xa_while` loop with TCO: clause bodies execute in tail
// position after the loop via arm-index dispatch, enabling self-recursive actor loops without stack overflow.
func xaMacExpandRecvMatch(rws any, stbl any, gid any) any {
	sp := xaMacRecvSplitAfter(rws, nil)
	pcls := alHead(sp)
	hasafter := nth(1, sp)
	aspec := nth(2, sp)
	anyG := xaMacRecvHasGuardP(pcls)
	allowAdt := alOr(
		(!(xaMacAdtDetectRecv(pcls, stbl) == nil)),
		func() any {
			return xaMacHasAnyAdtRecv(pcls, stbl)
		},
	)
	g0 := xaMacGensym(gid)
	dlsym := alHead(g0)
	g1 := xaMacGensym(alTail(g0))
	q0sym := alHead(g1)
	g2 := xaMacGensym(alTail(g1))
	qsym := alHead(g2)
	g3 := xaMacGensym(alTail(g2))
	q0oksym := alHead(g3)
	g4 := xaMacGensym(alTail(g3))
	fromqsym := alHead(g4)
	g5 := xaMacGensym(alTail(g4))
	sksym := alHead(g5)
	g6 := xaMacGensym(alTail(g5))
	rssym := alHead(g6)
	g7 := xaMacGensym(alTail(g6))
	dnsym := alHead(g7)
	g8 := xaMacGensym(alTail(g7))
	hvsym := alHead(g8)
	g9 := xaMacGensym(alTail(g8))
	mgsym := alHead(g9)
	g10 := xaMacGensym(alTail(g9))
	gotsym := alHead(g10)
	g11 := xaMacGensym(alTail(g10))
	stlsym := alHead(g11)
	g12 := xaMacGensym(alTail(g11))
	mesym := alHead(g12)
	g13 := func() any { if alTruthy(anyG) { return xaMacGensym(alTail(g12)) }; return g12 }()
	vwsym := func() any { if alTruthy(anyG) { return alHead(g13) }; return nil }()
	rsyms := []any{mgsym, qsym, sksym, rssym, dnsym, stlsym, q0sym, q0oksym, fromqsym, mesym, vwsym}
	cr := xaMacRecvClausesLoop(reverse(pcls), rsyms, anyG, allowAdt, stbl, alTail(g13), nil, 1, nil, nil)
	matchExpr := alHead(cr)
	gd0 := func() any { if alTruthy(anyG) { return xaMacGensym(nth(1, cr)) }; return nil }()
	dtsym := func() any { if alTruthy(anyG) { return alHead(gd0) }; return nil }()
	gd1 := func() any { if alTruthy(anyG) { return xaMacGensym(alTail(gd0)) }; return nil }()
	dasym := func() any { if alTruthy(anyG) { return alHead(gd1) }; return nil }()
	gd2 := func() any { if alTruthy(anyG) { return xaMacGensym(alTail(gd1)) }; return nil }()
	dcsym := func() any { if alTruthy(anyG) { return alHead(gd2) }; return nil }()
	gd3 := func() any { if alTruthy(anyG) { return xaMacGensym(alTail(gd2)) }; return nil }()
	dmsym := func() any { if alTruthy(anyG) { return alHead(gd3) }; return nil }()
	gd4 := func() any { if alTruthy(anyG) { return xaMacGensym(alTail(gd3)) }; return nil }()
	dgsym := func() any { if alTruthy(anyG) { return alHead(gd4) }; return nil }()
	gidF := func() any { if alTruthy(anyG) { return alTail(gd4) }; return nth(1, cr) }()
	dispatchInfo := nth(2, cr)
	captureBnds := nth(3, cr)
	ams := func() any { if alTruthy(hasafter) { return alHead(aspec) }; return nil }()
	abody := func() any { if alTruthy(hasafter) { return xaMacMkProgn(alTail(aspec)) }; return nil }()
	afterFallback := func() any { if alTruthy(hasafter) { return abody }; return nil }()
	dispatch := xaMacRecvBuildDispatch(dispatchInfo, rssym, hasafter, afterFallback)
	toAct := []any{
		alSym("progn"),
		[]any{
			alSym("__xa_recv_stash_put"),
			[]any{
				alSym("if"),
				q0oksym,
				q0sym,
				[]any{
					alSym("if"),
					[]any{alSym("__xa_b_null"), sksym},
					nil,
					[]any{alSym("__xa_b_reverse"), sksym},
				},
			},
		},
		[]any{alSym("__xa_setq"), rssym, 0},
		[]any{alSym("__xa_setq"), hvsym, nil},
		[]any{alSym("__xa_setq"), dnsym, true},
	}
	popOrWait := []any{
		alSym("if"),
		[]any{alSym("__xa_b_pairp"), qsym},
		[]any{
			alSym("progn"),
			[]any{alSym("__xa_setq"), mesym, []any{alSym("__xa_b_car"), qsym}},
			[]any{alSym("__xa_setq"), mgsym, []any{alSym("__xa_b_car"), mesym}},
			[]any{alSym("__xa_setq"), qsym, []any{alSym("__xa_b_cdr"), qsym}},
			[]any{alSym("__xa_setq"), fromqsym, true},
			[]any{alSym("__xa_setq"), stlsym, nil},
			[]any{alSym("__xa_setq"), hvsym, true},
		},
		[]any{
			alSym("let"),
			[]any{[]any{gotsym, []any{alSym("__xa_recv_mbox_raw"), dlsym}}},
			[]any{
				alSym("if"),
				[]any{alSym("__xa_b_null"), gotsym},
				toAct,
				xaAppendFast(
					[]any{
						alSym("progn"),
						[]any{alSym("__xa_setq"), mgsym, []any{alSym("__xa_b_cdr"), gotsym}},
						[]any{alSym("__xa_setq"), mesym, nil},
						[]any{alSym("__xa_setq"), fromqsym, nil},
						[]any{alSym("__xa_setq"), stlsym, nil},
						[]any{alSym("__xa_setq"), hvsym, true},
					},
					func() any { if alTruthy(anyG) { return xaMacRecvDrainExprs(qsym, q0oksym, vwsym, dtsym, dasym, dcsym, dmsym, dgsym) }; return nil }(),
				),
			},
		},
	}
	skipAct := []any{
		alSym("progn"),
		[]any{alSym("if"), fromqsym, nil, []any{alSym("__xa_setq"), q0oksym, nil}},
		[]any{
			alSym("__xa_setq"),
			sksym,
			[]any{
				alSym("__xa_b_cons"),
				[]any{alSym("if"), mesym, mesym, []any{alSym("__xa_b_cons"), mgsym, nil}},
				sksym,
			},
		},
	}
	disp := func() any {
		if (matchExpr == nil) {
			return skipAct
		} else {
			return []any{
				alSym("if"),
				matchExpr,
				nil,
				func() any { if alTruthy(anyG) { return []any{alSym("if"), stlsym, nil, skipAct} }; return skipAct }(),
			}
		}
	}()
	wloop := []any{
		alSym("__xa_while"),
		[]any{alSym("__xa_b_not"), dnsym},
		[]any{alSym("progn"), popOrWait, []any{alSym("if"), hvsym, disp, nil}},
	}
	form := []any{
		alSym("let"),
		[]any{
			[]any{dlsym, []any{alSym("__xa_recv_deadline"), ams}},
			[]any{q0sym, []any{alSym("__xa_recv_stash_take")}},
		},
		[]any{
			alSym("let"),
			xaAppendFast(
				[]any{
					[]any{qsym, q0sym},
					[]any{q0oksym, true},
					[]any{fromqsym, nil},
					[]any{sksym, nil},
					[]any{dnsym, nil},
					[]any{rssym, nil},
					[]any{hvsym, nil},
					[]any{mgsym, nil},
					[]any{mesym, nil},
					[]any{stlsym, nil},
				},
				xaAppendFast(
					func() any { if alTruthy(anyG) { return []any{[]any{vwsym, q0sym}, []any{dtsym, 0}} }; return nil }(),
					captureBnds,
				),
			),
			wloop,
			dispatch,
		},
	}
	_chk := xaMacSbxChk(form, stbl)
	return alCons(form, gidF)
}

// Validates `par-let` binding list shapes and any typed/`!T` binder annotations before thunk generation.
func xaMacParValidateBnds(bnds any, stbl any) any {
	if (bnds == nil) {
		return true
	} else {
		b := alHead(bnds)
		if ((pairp(b) == nil) ||
			(xaProperListP(b) == nil) ||
			(pairp(alTail(b)) == nil) ||
			(!(alTail(alTail(b)) == nil))) {
			panic("par-let: expected bindings and body")
		} else {
			lhs := alHead(b)
			if symbolp(lhs) {
				return xaMacParValidateBnds(alTail(bnds), stbl)
			} else if pairp(lhs) {
				_chk := xaMacRwBndUniqueIn(b, stbl)
				return xaMacParValidateBnds(alTail(bnds), stbl)
			} else {
				panic("par-let: expected bindings and body")
			}
		}
	}
}

// Wraps each `par-let` initializer in a zero-arg lambda thunk (preserving `__xa_uniq` wrappers) for `__xa_par_run`.
func xaMacParBuildThunks(lhss any, vals any, stbl any, acc any) any {
	if (lhss == nil) {
		return reverse(acc)
	} else {
		lhs := alHead(lhss)
		val0 := alHead(vals)
		tinfo := xaMacRwBndTypeIn([]any{lhs, nil}, stbl)
		tbody := func() any { if (tinfo == nil) { return val0 }; return []any{alSym("__xa_uniq"), alHead(tinfo), val0, []any{alSym("quote"), alTail(tinfo)}} }()
		return xaMacParBuildThunks(
			alTail(lhss),
			alTail(vals),
			stbl,
			alCons([]any{alSym("lambda"), nil, tbody}, acc),
		)
	}
}

// Builds `let` bindings extracting each `par-let` result via `__xa_par_ref` and re-applying `__xa_uniq` tags.
func xaMacParBuildExtracts(lhss any, gsym any, idx any, stbl any, acc any) any {
	if (lhss == nil) {
		return reverse(acc)
	} else {
		lhs := alHead(lhss)
		rawrhs := []any{alSym("__xa_par_ref"), gsym, idx}
		tinfo := xaMacRwBndTypeIn([]any{lhs, nil}, stbl)
		bvar := xaMacBndVar([]any{lhs, nil})
		vrhs := func() any { if (tinfo == nil) { return rawrhs }; return []any{alSym("__xa_uniq"), alHead(tinfo), rawrhs, []any{alSym("quote"), alTail(tinfo)}} }()
		return xaMacParBuildExtracts(alTail(lhss), gsym, (idx + 1), stbl, alCons([]any{bvar, vrhs}, acc))
	}
}

// Explicit-stack macro rewriter lowering `par-let` into parallel thunk execution via `__xa_par_run`.
func xaMacRwParLet(args any, kstk any, stbl any, gid any) any {
	if ((pairp(args) == nil) ||
		(xaProperListP(args) == nil) ||
		(pairp(alTail(args)) == nil) ||
		(xaProperListP(alHead(args)) == nil)) {
		panic("par-let: expected bindings and body")
	} else {
		bnds := alHead(args)
		body := alTail(args)
		_ok := xaMacParValidateBnds(bnds, stbl)
		if (bnds == nil) {
			return xaMacRwList(body, alCons([]any{12, nil, nil}, kstk), stbl, gid)
		} else {
			b0 := alHead(bnds)
			return xaMacRwEval(
				nth(1, b0),
				alCons([]any{11, nil, alTail(bnds), []any{alHead(b0)}, body}, kstk),
				stbl,
				gid,
			)
		}
	}
}

// Explicit-stack macro rewriter validating 1-arg `(future e)` and lowering it to `(__xa_future (lambda () e))`.
func xaMacRwFuture(args any, kstk any, stbl any, gid any) any {
	if ((pairp(args) == nil) || (xaProperListP(args) == nil) || (!(alTail(args) == nil))) {
		panic("future expects 1 argument")
	} else {
		return xaMacRwEval(alHead(args), alCons([]any{10}, kstk), stbl, gid)
	}
}

// Rejects special forms and macro/definition heads as `->>` pipeline steps (preserving One Reader parity).
func xaMacThreadBadHeadP(hn any) any {
	return xaStrIn(
		hn,
		"quote",
		"__xa_vec_lit",
		"if",
		"cond",
		"case",
		"match",
		"recv-match",
		"let",
		"let*",
		"par-let",
		"mv-let",
		"bind",
		"lambda",
		"progn",
		"and",
		"or",
		"def",
		"defun",
		"def-",
		"defun-local",
		"struct",
		"defstruct",
		"data",
		"module",
		"import",
		"export",
		"setq",
		"defvar",
		"while",
		"with-arena",
		"catch-return",
		"return-val",
		"values",
		"future",
		"map",
		"->>",
		"quasiquote",
		"unquote",
		"unquote-splicing",
		"defmacro",
	)
}

// Validates every `->>` pipeline step is a callable symbol or proper list with a non-special-form head.
func xaChkShapeThreadSteps(steps any) any {
	if (steps == nil) {
		return true
	} else {
		st := alHead(steps)
		if symbolp(st) {
			if ((st == nil) || alTruthy(xaMacThreadBadHeadP(stringDowncase(alStr(st))))) {
				panic(alCat("Invalid ->> step: ", formatSexp(st)))
			} else {
				return xaChkShapeThreadSteps(alTail(steps))
			}
		} else if (pairp(st) && (xaChkPlen(st, 0) > 0)) {
			shd := alHead(st)
			if (pairp(shd) || (symbolp(shd) && (xaMacThreadBadHeadP(stringDowncase(alStr(shd))) == nil))) {
				return xaChkShapeThreadSteps(alTail(steps))
			} else {
				panic(alCat("Invalid ->> step: ", formatSexp(st)))
			}
		} else {
			panic(alCat("Invalid ->> step: ", formatSexp(st)))
		}
	}
}

// Appends the threaded temp after the shape pass has validated every pipeline step.
func xaMacThreadApply(step any, tsym any) any {
	if symbolp(step) {
		return []any{step, tsym}
	} else {
		return xaAppendFast(step, []any{tsym})
	}
}

// Builds the `let*` chain threading a single hygienic `__th_` variable left-to-right through `->>` steps.
func xaMacThreadBuild(steps any, tsym any, acc any) any {
	if (alTail(steps) == nil) {
		return []any{alSym("let*"), reverse(acc), xaMacThreadApply(alHead(steps), tsym)}
	} else {
		return xaMacThreadBuild(
			alTail(steps),
			tsym,
			alCons([]any{tsym, xaMacThreadApply(alHead(steps), tsym)}, acc),
		)
	}
}

// Expands `->>` thread-last pipelines with sandbox size checks and recursively expands the result.
func xaMacRwThread(args any, kstk any, stbl any, gid any) any {
	if ((pairp(args) == nil) || (xaProperListP(args) == nil)) {
		panic("Syntax error: ->> requires at least 1 argument")
	} else {
		_chk := xaChkShapeThreadSteps(alTail(args))
		if (alTail(args) == nil) {
			return xaMacRwEval(alHead(args), kstk, stbl, gid)
		} else {
			gs := xaMacGensymPfx("__th_", gid)
			tsym := alHead(gs)
			gid1 := alTail(gs)
			form := xaMacThreadBuild(alTail(args), tsym, []any{[]any{tsym, alHead(args)}})
			_sbx := xaMacSbxChk(form, stbl)
			return xaMacRwEval(form, kstk, stbl, gid1)
		}
	}
}

// Tests whether a quasiquote-lowered expression is a compile-time constant eligible for `quote` folding.
func xaQqConstP(e any) any {
	return ((e == nil) ||
		alEq(e, true) ||
		numberp(e) ||
		stringp(e) ||
		(pairp(e) && alEq(alHead(e), alSym("quote")) && pairp(alTail(e)) && (alTail(alTail(e)) == nil)))
}

// Extracts the runtime datum from a `quote` form or self-evaluating literal during quasiquote folding.
func xaQqConstVal(e any) any {
	if (pairp(e) && alEq(alHead(e), alSym("quote"))) {
		return nth(1, e)
	} else {
		return e
	}
}

// Smart quasiquote list constructor folding constant pairs into `quote` and coalescing into `list` (<=64
// args) or `append`.
func xaQqMkCons(a any, b any) any {
	if (alTruthy(xaQqConstP(a)) && alTruthy(xaQqConstP(b))) {
		return []any{alSym("quote"), alCons(xaQqConstVal(a), xaQqConstVal(b))}
	} else if (b == nil) {
		return []any{alSym("list"), a}
	} else if (pairp(b) && alEq(alHead(b), alSym("list")) && (xaListLen(alTail(b)) < 64)) {
		return alCons(alSym("list"), alCons(a, alTail(b)))
	} else if (pairp(b) && alEq(alHead(b), alSym("list"))) {
		return []any{alSym("append"), []any{alSym("list"), a}, b}
	} else if (pairp(b) &&
		alEq(alHead(b), alSym("append")) &&
		pairp(alTail(b)) &&
		pairp(alTail(alTail(b))) &&
		(alTail(alTail(alTail(b))) == nil) &&
		pairp(nth(1, b)) &&
		alEq(alHead(nth(1, b)), alSym("list"))) {
		if (xaListLen(alTail(nth(1, b))) < 64) {
			return []any{alSym("append"), alCons(alSym("list"), alCons(a, alTail(nth(1, b)))), nth(2, b)}
		} else {
			return []any{alSym("append"), []any{alSym("list"), a}, b}
		}
	} else if (pairp(b) && alEq(alHead(b), alSym("append"))) {
		return []any{alSym("append"), []any{alSym("list"), a}, b}
	} else if (pairp(b) &&
		alEq(alHead(b), alSym("quote")) &&
		pairp(alTail(b)) &&
		(alTail(alTail(b)) == nil) &&
		alTruthy(xaProperListP(nth(1, b)))) {
		return []any{alSym("append"), []any{alSym("list"), a}, b}
	} else {
		return []any{alSym("cons"), a, b}
	}
}

// Checks that `quasiquote`, `unquote`, or `unquote-splicing` carries exactly one operand.
func xaQqOneArgP(tl any) any {
	return (pairp(tl) && (alTail(tl) == nil))
}

// Converts a raw vector into a list of its elements for quasiquote lowering.
func xaQqVecToList(v any, i any, acc any) any {
	if (i < 0) {
		return acc
	} else {
		return xaQqVecToList(v, (i - 1), alCons(alVecRef(v, i), acc))
	}
}

// Explicit-stack quasiquote element walker for `__xa_vec_lit` templates; handles depth-0 `,@` splicing
// element-by-element without misinterpreting tail sublists as dotted unquote/quasiquote forms.
func xaQqVecEval(elems any, depth any, kstk any) any {
	if (elems == nil) {
		return xaQqCont(nil, kstk)
	} else {
		el := alHead(elems)
		rest := alTail(elems)
		if (alEqual(depth, 0) &&
			pairp(el) &&
			symbolp(alHead(el)) &&
			alEqual(stringDowncase(alStr(alHead(el))), "unquote-splicing")) {
			if (xaQqOneArgP(alTail(el)) == nil) {
				panic("Malformed unquote-splicing: expects 1 argument")
			} else {
				return xaQqVecEval(rest, 0, alCons([]any{2, nth(1, el)}, kstk))
			}
		} else {
			return xaQqEval(el, depth, alCons([]any{5, rest, depth}, kstk))
		}
	}
}

// Explicit-stack quasiquote compiler tracking nesting depth and lowering `,`, `,@`, and `__xa_vec_lit` templates.
func xaQqEval(form any, depth any, kstk any) any {
	if vecp(form) {
		return xaQqVecEval(xaQqVecToList(form, (alLen(form) - 1), nil), depth, alCons([]any{4, nil}, kstk))
	} else if (pairp(form) == nil) {
		lit := func() any { if ((form == nil) || alEq(form, true) || numberp(form) || stringp(form)) { return form }; return []any{alSym("quote"), form} }()
		return xaQqCont(lit, kstk)
	} else {
		hd := alHead(form)
		tl := alTail(form)
		if (symbolp(hd) && alEqual(stringDowncase(alStr(hd)), "__xa_vec_lit")) {
			if (xaProperListP(tl) == nil) {
				panic("Malformed vector literal")
			} else {
				return xaQqVecEval(tl, depth, alCons([]any{4, nil}, kstk))
			}
		} else if (symbolp(hd) && alEqual(stringDowncase(alStr(hd)), "unquote")) {
			if (xaQqOneArgP(tl) == nil) {
				panic("Malformed unquote: expects 1 argument")
			} else if alEqual(depth, 0) {
				return xaQqCont(alHead(tl), kstk)
			} else {
				return xaQqEval(alHead(tl), (depth - 1), alCons([]any{3, alSym("unquote")}, kstk))
			}
		} else if (symbolp(hd) && alEqual(stringDowncase(alStr(hd)), "unquote-splicing")) {
			if (xaQqOneArgP(tl) == nil) {
				panic("Malformed unquote-splicing: expects 1 argument")
			} else if alEqual(depth, 0) {
				panic("unquote-splicing (,@) only valid inside list quasiquote")
			} else {
				return xaQqEval(alHead(tl), (depth - 1), alCons([]any{3, alSym("unquote-splicing")}, kstk))
			}
		} else if (symbolp(hd) && alEqual(stringDowncase(alStr(hd)), "quasiquote")) {
			if (xaQqOneArgP(tl) == nil) {
				panic("Malformed quasiquote: expects 1 argument")
			} else {
				return xaQqEval(alHead(tl), (depth + 1), alCons([]any{3, alSym("quasiquote")}, kstk))
			}
		} else if (alEqual(depth, 0) &&
			pairp(hd) &&
			symbolp(alHead(hd)) &&
			alEqual(stringDowncase(alStr(alHead(hd))), "unquote-splicing")) {
			if (xaQqOneArgP(alTail(hd)) == nil) {
				panic("Malformed unquote-splicing: expects 1 argument")
			} else {
				return xaQqEval(tl, 0, alCons([]any{2, nth(1, hd)}, kstk))
			}
		} else {
			return xaQqEval(hd, depth, alCons([]any{0, tl, depth}, kstk))
		}
	}
}

// Continuation handler for `xa-qq-eval` assembling folded cons/list/append trees, splice checks, and vector builds.
func xaQqCont(val any, kstk any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alHead(fr)
		if alEqual(kind, 0) {
			return xaQqEval(nth(1, fr), nth(2, fr), alCons([]any{1, val}, rem))
		} else if alEqual(kind, 1) {
			return xaQqCont(xaQqMkCons(nth(1, fr), val), rem)
		} else if alEqual(kind, 2) {
			spl := xaQqSpliceChk(nth(1, fr))
			return xaQqCont(
				func() any { if (val == nil) { return spl }; return []any{alSym("append"), spl, val} }(),
				rem,
			)
		} else if alEqual(kind, 4) {
			vres := func() any { if alTruthy(xaQqConstP(val)) { return alCons(alSym("__xa_vec_lit"), xaQqConstVal(val)) }; return []any{alSym("apply"), alSym("vec"), val} }()
			return xaQqCont(vres, rem)
		} else if alEqual(kind, 5) {
			return xaQqVecEval(nth(1, fr), nth(2, fr), alCons([]any{1, val}, rem))
		} else {
			return xaQqCont(xaQqMkCons([]any{alSym("quote"), nth(1, fr)}, xaQqMkCons(val, nil)), rem)
		}
	}
}

// run-time check of a ,@ operand: one non-allocating pass over the list (xa-std-proper-list-p), same error text as alien-eval
func xaQqSpliceChk(x any) any {
	return []any{
		alSym("let"),
		[]any{[]any{alSym("__xa_qs"), x}},
		[]any{
			alSym("if"),
			[]any{alSym("xa-std-proper-list-p"), alSym("__xa_qs")},
			alSym("__xa_qs"),
			[]any{
				alSym("error"),
				[]any{
					alSym("cat"),
					"unquote-splicing: expected proper list, got ",
					[]any{alSym("format-sexp"), alSym("__xa_qs")},
				},
			},
		},
	}
}

// Entry point validating 1-arg `quasiquote` and lowering its template via `xa-qq-eval`.
func xaQqExpandArgs(args any) any {
	if (xaQqOneArgP(args) == nil) {
		panic("Malformed quasiquote: expects 1 argument")
	} else {
		return xaQqEval(alHead(args), 0, nil)
	}
}

// Expands a `quasiquote` form, checks sandbox size limits, and recursively macro-expands the lowered AST.
func xaMacRwQq(args any, kstk any, stbl any, gid any) any {
	form := xaQqExpandArgs(args)
	_sbx := xaMacSbxChk(form, stbl)
	return xaMacRwEval(form, kstk, stbl, gid)
}

// Main explicit-stack macro-expansion evaluator dispatching special forms, `match`, `recv-match`,
// `par-let`, `->>`, and `map`.
func xaMacRwEval(expr any, kstk any, stbl any, gid any) any {
	if (pairp(expr) == nil) {
		return xaMacRwCont(expr, kstk, stbl, gid)
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		if (symbolp(hd) == nil) {
			return xaMacRwList(expr, kstk, stbl, gid)
		} else {
			hn := stringDowncase(alStr(hd))
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
				return xaMacRwCont(expr, kstk, stbl, gid)
			} else if (alEqual(hn, "let") || alEqual(hn, "let*")) {
				return xaMacRwLet(hd, args, kstk, stbl, gid)
			} else if alEqual(hn, "par-let") {
				return xaMacRwParLet(args, kstk, stbl, gid)
			} else if alEqual(hn, "future") {
				return xaMacRwFuture(args, kstk, stbl, gid)
			} else if alEqual(hn, "->>") {
				return xaMacRwThread(args, kstk, stbl, gid)
			} else if alEqual(hn, "quasiquote") {
				return xaMacRwQq(args, kstk, stbl, gid)
			} else if alEqual(hn, "unquote") {
				panic("Syntax error: unquote outside quasiquote")
			} else if alEqual(hn, "unquote-splicing") {
				panic("Syntax error: unquote-splicing outside quasiquote")
			} else if alEqual(hn, "cond") {
				return xaMacRwCond(hd, args, kstk, stbl, gid)
			} else if alEqual(hn, "lambda") {
				lh := xaParseLambdaHdr(args)
				pfx := func() any { if alTruthy(nth(2, lh)) { return []any{hd, nth(0, lh), alSym("->"), nth(3, lh)} }; return []any{hd, nth(0, lh)} }()
				return xaMacRwList(nth(4, lh), alCons([]any{1, pfx}, kstk), stbl, gid)
			} else if (alEqual(hn, "mv-let") || alEqual(hn, "bind")) {
				nhd := func() any { if alEqual(hn, "bind") { return alSym("mv-let") }; return hd }()
				return xaMacRwList(alTail(args), alCons([]any{1, []any{nhd, alHead(args)}}, kstk), stbl, gid)
			} else if alEqual(hn, "__xa_setq") {
				return xaMacRwList(alTail(args), alCons([]any{1, []any{hd, alHead(args)}}, kstk), stbl, gid)
			} else if alEqual(hn, "case") {
				return xaMacRwEval(alHead(args), alCons([]any{5, hd, alTail(args)}, kstk), stbl, gid)
			} else if alEqual(hn, "match") {
				return xaMacRwEval(alHead(args), alCons([]any{6, alTail(args)}, kstk), stbl, gid)
			} else if alEqual(hn, "recv-match") {
				parsed := xaMacParseRecvRaw(args, nil, nil, nil)
				return xaMacRwClauses(xaMacRecvToClauses(parsed), alCons([]any{9}, kstk), stbl, gid)
			} else if (alEqual(hn, "map") && alTruthy(xaMacEvenLenP(args))) {
				if (args == nil) {
					return xaMacRwCont([]any{alSym("make-map")}, kstk, stbl, gid)
				} else {
					return xaMacRwList(args, alCons([]any{8}, kstk), stbl, gid)
				}
			} else {
				return xaMacRwList(args, alCons([]any{1, []any{hd}}, kstk), stbl, gid)
			}
		}
	}
}

// Continuation machine for `xa-mac-rw-eval` rebuilding rewritten forms, `__xa_uniq` tags, match trees, and
// parallel thunks.
func xaMacRwCont(val any, kstk any, stbl any, gid any) any {
	if (kstk == nil) {
		return alCons(val, gid)
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alHead(fr)
		if alEqual(kind, 0) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaMacRwCont(reverse(ndone), rem, stbl, gid)
			} else {
				return xaMacRwEval(alHead(todo), alCons([]any{0, ndone, alTail(todo)}, rem), stbl, gid)
			}
		} else if alEqual(kind, 1) {
			return xaMacRwCont(xaAppendFast(nth(1, fr), val), rem, stbl, gid)
		} else if alEqual(kind, 2) {
			hd := nth(1, fr)
			tinfo := nth(6, fr)
			bval := func() any { if (tinfo == nil) { return val }; return []any{alSym("__xa_uniq"), alHead(tinfo), val, []any{alSym("quote"), alTail(tinfo)}} }()
			ndone := alCons([]any{nth(5, fr), bval}, nth(2, fr))
			btodo := nth(3, fr)
			body := nth(4, fr)
			if (btodo == nil) {
				return xaMacRwList(body, alCons([]any{1, []any{hd, reverse(ndone)}}, rem), stbl, gid)
			} else {
				bn := alHead(btodo)
				return xaMacRwEval(
					nth(1, bn),
					alCons([]any{2, hd, ndone, alTail(btodo), body, xaMacBndVar(bn), xaMacRwBndTypeIn(bn, stbl)}, rem),
					stbl,
					gid,
				)
			}
		} else if alEqual(kind, 3) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaMacRwCont(reverse(ndone), rem, stbl, gid)
			} else {
				return xaMacRwList(alHead(todo), alCons([]any{3, ndone, alTail(todo)}, rem), stbl, gid)
			}
		} else if alEqual(kind, 4) {
			ncl := alCons(nth(3, fr), val)
			ndone := alCons(ncl, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaMacRwCont(reverse(ndone), rem, stbl, gid)
			} else {
				nxt := alHead(todo)
				return xaMacRwList(alTail(nxt), alCons([]any{4, ndone, alTail(todo), alHead(nxt)}, rem), stbl, gid)
			}
		} else if alEqual(kind, 5) {
			return xaMacRwClauses(nth(2, fr), alCons([]any{1, []any{nth(1, fr), val}}, rem), stbl, gid)
		} else if alEqual(kind, 6) {
			return xaMacRwClauses(nth(1, fr), alCons([]any{7, val}, rem), stbl, gid)
		} else if alEqual(kind, 7) {
			mr := xaMacExpandMatch(nth(1, fr), val, stbl, gid)
			return xaMacRwCont(alHead(mr), rem, stbl, alTail(mr))
		} else if alEqual(kind, 8) {
			return xaMacRwCont(xaMacBuildMapPut(val, []any{alSym("make-map")}), rem, stbl, gid)
		} else if alEqual(kind, 9) {
			mr := xaMacExpandRecvMatch(val, stbl, gid)
			return xaMacRwCont(alHead(mr), rem, stbl, alTail(mr))
		} else if alEqual(kind, 10) {
			form := []any{alSym("__xa_future"), []any{alSym("lambda"), nil, val}}
			_chk := xaMacSbxChk(form, stbl)
			return xaMacRwCont(form, rem, stbl, gid)
		} else if alEqual(kind, 11) {
			ndone := alCons(val, nth(1, fr))
			btodo := nth(2, fr)
			lhss := nth(3, fr)
			body := nth(4, fr)
			if (btodo == nil) {
				return xaMacRwList(body, alCons([]any{12, reverse(lhss), reverse(ndone)}, rem), stbl, gid)
			} else {
				bn := alHead(btodo)
				return xaMacRwEval(
					nth(1, bn),
					alCons([]any{11, ndone, alTail(btodo), alCons(alHead(bn), lhss), body}, rem),
					stbl,
					gid,
				)
			}
		} else {
			lhss := nth(1, fr)
			vals := nth(2, fr)
			if (lhss == nil) {
				form := alCons(alSym("let"), alCons(nil, val))
				_chk := xaMacSbxChk(form, stbl)
				return xaMacRwCont(form, rem, stbl, gid)
			} else {
				gs := xaMacGensymPfx("__pl_", gid)
				gsym := alHead(gs)
				gid1 := alTail(gs)
				thunks := xaMacParBuildThunks(lhss, vals, stbl, nil)
				extbnds := xaMacParBuildExtracts(lhss, gsym, 0, stbl, nil)
				inner := alCons(alSym("let"), alCons(extbnds, val))
				form := []any{
					alSym("let"),
					[]any{[]any{gsym, []any{alSym("__xa_par_run"), alCons(alSym("__xa_par_vec"), thunks)}}},
					inner,
				}
				_chk := xaMacSbxChk(form, stbl)
				return xaMacRwCont(form, rem, stbl, gid1)
			}
		}
	}
}

// Macro-expands any refinement predicate expressions attached to typed `defun` parameters.
func xaMacRwParamPreds(ps any, stbl any, gid any, acc any) any {
	if (ps == nil) {
		return alCons(reverse(acc), gid)
	} else {
		p := alHead(ps)
		if (pairp(p) && pairp(alTail(p)) && pairp(alTail(alTail(p)))) {
			pred := nth(2, p)
			if alTruthy(xaMacHasMatchLoop([]any{pred})) {
				rw := xaMacRwEval(pred, nil, stbl, gid)
				return xaMacRwParamPreds(
					alTail(ps),
					stbl,
					alTail(rw),
					alCons([]any{nth(0, p), nth(1, p), alHead(rw)}, acc),
				)
			} else {
				return xaMacRwParamPreds(alTail(ps), stbl, gid, alCons(p, acc))
			}
		} else {
			return xaMacRwParamPreds(alTail(ps), stbl, gid, alCons(p, acc))
		}
	}
}

// Macro-expands an optional return-type refinement predicate while leaving plain/generic return types untouched.
func xaMacRwRetPred(hasret any, rawret any, stbl any, gid any) any {
	if (hasret == nil) {
		return alCons(rawret, gid)
	} else {
		fntp := func() any {
			if (stbl == nil) {
				return nil
			} else {
				h := xaAvlGet("__fn_tparams", stbl)
				if (h == nil) {
					return nil
				} else {
					return alTail(h)
				}
			}
		}()
		sp := xaSplitRetRefinementTp(rawret, stbl, nil, fntp)
		if (alTail(sp) == nil) {
			return alCons(rawret, gid)
		} else if alTruthy(xaMacHasMatchLoop([]any{alTail(sp)})) {
			rw := xaMacRwEval(alTail(sp), nil, stbl, gid)
			return alCons([]any{alHead(sp), alHead(rw)}, alTail(rw))
		} else {
			return alCons(rawret, gid)
		}
	}
}

// Adds the names bound by a parameter list (bare symbols and `(name T ...)` entries) to an AVL set.
func xaMacParamNamesAvl(ps any, acc any) any {
	if (pairp(ps) == nil) {
		if (symbolp(ps) && (!(ps == nil))) {
			return xaAvlPut(stringDowncase(alStr(ps)), true, acc)
		} else {
			return acc
		}
	} else {
		p := alHead(ps)
		return xaMacParamNamesAvl(
			alTail(ps),
			func() any {
				if (symbolp(p) && (!(p == nil))) {
					return xaAvlPut(stringDowncase(alStr(p)), true, acc)
				} else if (pairp(p) && symbolp(alHead(p)) && (!(alHead(p) == nil))) {
					return xaAvlPut(stringDowncase(alStr(alHead(p))), true, acc)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Adds the binder names of a `let`/`let*`/`par-let` binding list (plain or typed binders) to an AVL set.
func xaMacBndNamesAvl(bnds any, acc any) any {
	if (pairp(bnds) == nil) {
		return acc
	} else {
		b := alHead(bnds)
		v := func() any {
			if symbolp(b) {
				return b
			} else if pairp(b) {
				return xaMacBndVar(b)
			} else {
				return nil
			}
		}()
		return xaMacBndNamesAvl(
			alTail(bnds),
			func() any { if (symbolp(v) && (!(v == nil))) { return xaAvlPut(stringDowncase(alStr(v)), true, acc) }; return acc }(),
		)
	}
}

// Adds every symbol of a pattern (any of them may be a pattern variable) to an AVL set.
func xaMacPatSymsAvl(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		p := alHead(stk)
		if pairp(p) {
			return xaMacPatSymsAvl(alCons(alHead(p), alCons(alTail(p), alTail(stk))), acc)
		} else if (symbolp(p) && (!(p == nil))) {
			return xaMacPatSymsAvl(alTail(stk), xaAvlPut(stringDowncase(alStr(p)), true, acc))
		} else {
			return xaMacPatSymsAvl(alTail(stk), acc)
		}
	}
}

// Adds the pattern symbols of every `match`/`recv-match` clause to an AVL set.
func xaMacClsPatSymsAvl(cls any, acc any) any {
	if (pairp(cls) == nil) {
		return acc
	} else if pairp(alHead(cls)) {
		return xaMacClsPatSymsAvl(alTail(cls), xaMacPatSymsAvl([]any{alHead(alHead(cls))}, acc))
	} else {
		return xaMacClsPatSymsAvl(alTail(cls), acc)
	}
}

// Explicit-stack scan collecting every name a definition body may rebind or assign: let/lambda/bind binders,
// nested definition names and parameters, match/recv-match pattern symbols, and setq/defvar targets.
func xaMacBodyBinders(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if (pairp(e) == nil) {
			return xaMacBodyBinders(rem, acc)
		} else {
			hd := alHead(e)
			args := alTail(e)
			hn := func() any { if (symbolp(hd) && (!(hd == nil))) { return stringDowncase(alStr(hd)) }; return "" }()
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
				return xaMacBodyBinders(rem, acc)
			} else {
				nacc := func() any {
					if (pairp(args) == nil) {
						return acc
					} else if (alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) {
						return xaMacBndNamesAvl(alHead(args), acc)
					} else if (alEqual(hn, "lambda") || alEqual(hn, "mv-let") || alEqual(hn, "bind")) {
						return xaMacParamNamesAvl(alHead(args), acc)
					} else if (alEqual(hn, "def") ||
						alEqual(hn, "defun") ||
						alEqual(hn, "def-") ||
						alEqual(hn, "defun-local") ||
						alEqual(hn, "defmacro")) {
						return xaMacParamNamesAvl(
							func() any { if pairp(alTail(args)) { return nth(1, args) }; return nil }(),
							xaMacParamNamesAvl([]any{alHead(args)}, acc),
						)
					} else if (alEqual(hn, "setq") || alEqual(hn, "defvar")) {
						return xaMacParamNamesAvl([]any{alHead(args)}, acc)
					} else if alEqual(hn, "match") {
						return xaMacClsPatSymsAvl(alTail(args), acc)
					} else if alEqual(hn, "recv-match") {
						return xaMacClsPatSymsAvl(args, acc)
					} else {
						return acc
					}
				}()
				return xaMacBodyBinders(xaModPushAny(e, rem), nacc)
			}
		}
	}
}

// Collects `name -> raw type` for the typed parameters `(name T ...)` that the body never rebinds.
func xaMacTypedParams(params any, rebound any, acc any) any {
	if (pairp(params) == nil) {
		return acc
	} else {
		p := alHead(params)
		nacc := func() any {
			if (pairp(p) &&
				symbolp(alHead(p)) &&
				(!(alHead(p) == nil)) &&
				pairp(alTail(p)) &&
				(xaSbHasP(stringDowncase(alStr(alHead(p))), rebound) == nil)) {
				return xaAvlPut(stringDowncase(alStr(alHead(p))), nth(1, p), acc)
			} else {
				return acc
			}
		}()
		return xaMacTypedParams(alTail(params), rebound, nacc)
	}
}

// Scopes a definition body's macro table with typed parameters that are never rebound. Untyped definitions
// cannot contribute an ADT type argument, so they do not need a whole-body binder scan.
func xaMacDefScopeStbl(params any, body any, stbl any) any {
	typed := xaMacTypedParams(params, nil, nil)
	scoped := func() any {
		if (typed == nil) {
			return nil
		} else {
			rebound := xaMacBodyBinders(body, nil)
			if (rebound == nil) {
				return typed
			} else {
				return xaMacTypedParams(params, rebound, nil)
			}
		}
	}()
	return xaAvlPut(" ?mtparams", scoped, stbl)
}

// Count only the new output spine cells and their forms. Its unchanged suffix is already counted.
func xaMacTopCountNew(acc any, prev any, cnt any, lim any) any {
	if (cnt > lim) {
		panic("Sandbox error: expanded expression too large")
	} else if alEq(acc, prev) {
		return cnt
	} else {
		return xaMacTopCountNew(alTail(acc), prev, xaMacCountNodesSpine(alHead(acc), nil, (cnt + 1), lim), lim)
	}
}

// Check the size of newly emitted forms before expanding the next top-level form.
func xaMacTopNext(forms any, stbl any, gid any, acc any, prev any, lim any, cnt any) any {
	n := func() any { if (lim == nil) { return cnt }; return xaMacTopCountNew(acc, prev, cnt, lim) }()
	return xaMacExpandTopCounted(forms, stbl, gid, acc, lim, n)
}

// Iterate the top-level expansion, retaining the sandbox node count across steps.
func xaMacExpandTopCounted(forms any, stbl any, gid any, acc any, lim any, cnt any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if (pairp(f) && symbolp(alHead(f))) {
			hn := alStr(alHead(f))
			if (alEqual(hn, "defstruct") || alEqual(hn, "struct")) {
				return xaMacTopNext(rem, stbl, gid, xaMacExpandDefstruct(f, stbl, acc), acc, lim, cnt)
			} else if alEqual(hn, "data") {
				return xaMacTopNext(rem, stbl, gid, xaMacExpandData(f, stbl, acc), acc, lim, cnt)
			} else if (alEqual(hn, "export") ||
				alEqual(hn, "extern-c") ||
				alEqual(hn, "export-c") ||
				alEqual(hn, "__xa_mod_priv_meta") ||
				alEqual(hn, "__xa_struct_meta") ||
				alEqual(hn, "__xa_data_meta") ||
				alEqual(hn, "__xa_type_meta")) {
				return xaMacTopNext(rem, stbl, gid, alCons(f, acc), acc, lim, cnt)
			} else if alEqual(hn, "__xa_mod_top") {
				inner := nth(2, f)
				if (xaMacHasMatchLoop([]any{inner}) == nil) {
					return xaMacTopNext(rem, stbl, gid, alCons(f, acc), acc, lim, cnt)
				} else {
					rw := xaMacRwEval(inner, nil, stbl, gid)
					return xaMacTopNext(
						rem,
						stbl,
						alTail(rw),
						alCons([]any{alSym("__xa_mod_top"), nth(1, f), alHead(rw)}, acc),
						acc,
						lim,
						cnt,
					)
				}
			} else if (alEqual(hn, "defun") ||
				alEqual(hn, "defun-local") ||
				alEqual(hn, "def") ||
				alEqual(hn, "def-")) {
				normhd := func() any { if (alEqual(hn, "def") || alEqual(hn, "defun")) { return alSym("defun") }; return alSym("defun-local") }()
				hdr := nth(1, f)
				fnstbl := func() any {
					if pairp(hdr) {
						hi := xaParseFnHdr(hdr, "Function error")
						return xaAvlPut("__fn_tparams", xaStrListToAvl(nth(2, hi), nil), stbl)
					} else {
						return stbl
					}
				}()
				sig := xaSplitDefunSig(alTail(alTail(alTail(f))))
				hasret := nth(0, sig)
				rawret := nth(1, sig)
				hascap := nth(2, sig)
				rawcap := nth(3, sig)
				body := nth(4, sig)
				bodyNeeds := xaMacHasMatchLoop(body)
				if ((bodyNeeds == nil) &&
					(xaMacParamsNeedP(nth(2, f)) == nil) &&
					(xaMacRetNeedsP(hasret, rawret) == nil)) {
					nf := func() any { if (alEqual(hn, "def") || alEqual(hn, "def-")) { return alCons(normhd, alTail(f)) }; return f }()
					return xaMacTopNext(rem, stbl, gid, alCons(nf, acc), acc, lim, cnt)
				} else {
					rwp := xaMacRwParamPreds(nth(2, f), fnstbl, gid, nil)
					rwr := xaMacRwRetPred(hasret, rawret, fnstbl, alTail(rwp))
					rw := func() any { if alTruthy(bodyNeeds) { return xaMacRwList(body, nil, xaMacDefScopeStbl(nth(2, f), body, fnstbl), alTail(rwr)) }; return alCons(body, alTail(rwr)) }()
					withcap := func() any { if alTruthy(hascap) { return alCons(rawcap, alHead(rw)) }; return alHead(rw) }()
					nrest := func() any { if alTruthy(hasret) { return alCons(alSym("->"), alCons(alHead(rwr), withcap)) }; return withcap }()
					nf := alCons(normhd, alCons(hdr, alCons(alHead(rwp), nrest)))
					return xaMacTopNext(rem, stbl, alTail(rw), alCons(nf, acc), acc, lim, cnt)
				}
			} else if (xaMacHasMatchLoop([]any{f}) == nil) {
				return xaMacTopNext(rem, stbl, gid, alCons(f, acc), acc, lim, cnt)
			} else {
				rw := xaMacRwEval(f, nil, stbl, gid)
				return xaMacTopNext(rem, stbl, alTail(rw), alCons(alHead(rw), acc), acc, lim, cnt)
			}
		} else if (xaMacHasMatchLoop([]any{f}) == nil) {
			return xaMacTopNext(rem, stbl, gid, alCons(f, acc), acc, lim, cnt)
		} else {
			rw := xaMacRwEval(f, nil, stbl, gid)
			return xaMacTopNext(rem, stbl, alTail(rw), alCons(alHead(rw), acc), acc, lim, cnt)
		}
	}
}

// Lower top-level sugar and enforce the same size bound after each step, without rescanning prior output.
func xaMacExpandTopLoop(forms any, stbl any, gid any, acc any) any {
	hit := xaAvlGet("__sbx_nodelim", stbl)
	lim := alTail(hit)
	cnt := func() any { if (hit == nil) { return 0 }; return xaMacCountNodesSpine(acc, nil, 0, lim) }()
	if (alTruthy(hit) && (cnt > lim)) {
		panic("Sandbox error: expanded expression too large")
	} else {
		return xaMacExpandTopCounted(forms, stbl, gid, acc, lim, cnt)
	}
}

// Whitelist of compiler-synthesized `__xa_*` internal ops forbidden in raw user source code.
func xaInternalOpNameP(hn any) any {
	return xaStrIn(
		hn,
		"__xa_raw_f64_struct",
		"__xa_raw_f64_ref",
		"__xa_raw_i64_struct",
		"__xa_raw_i64_ref",
		"__xa_raw_f64_struct_p",
		"__xa_raw_i64_struct_p",
		"__xa_plain_vec_p",
		"__xa_lam_ret",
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
		"__xa_mod_meta",
		"__xa_mod_top",
		"__xa_contract_fail",
		"__xa_contract_nonnegative",
		"__xa_str_range_eq",
		"__xa_str_range_to_str",
		"__xa_slice_chk",
		"__xa_struct_meta",
		"__xa_data_meta",
		"__xa_type_meta",
		"__xa_par_run",
		"__xa_future",
		"__xa_par_vec",
		"__xa_par_ref",
		"__xa_ffi_cb",
	)
}

// Tests whether an identifier uses the `__xa_licm_` prefix exempted for compiler-hoisted LICM bindings.
func xaChkLicmPfxP(s any) any {
	return ((alLen(s) >= 10) &&
		(alAt(s, 0) == 95) &&
		(alAt(s, 1) == 95) &&
		alEqual(alSub(stringDowncase(s), 0, 10), "__xa_licm_"))
}

// Rejects binding `quote`, `__xa_vec_lit`, internal compiler ops, or reserved `__xa_` names (optionally
// allowing `__xa_licm_`).
func xaChkBadBindP(s any, allowLicm any) any {
	n := alLen(s)
	if (n < 5) {
		return nil
	} else {
		c0 := alAt(s, 0)
		if (c0 == 95) {
			if (alAt(s, 1) == 95) {
				low := stringDowncase(s)
				if alEqual(low, "__xa_vec_lit") {
					return true
				} else if alTruthy(xaInternalOpNameP(low)) {
					return true
				} else if alEqual(alSub(low, 0, 5), "__xa_") {
					if alTruthy(allowLicm) {
						return (xaChkLicmPfxP(low) == nil)
					} else {
						return true
					}
				} else {
					return nil
				}
			} else {
				return nil
			}
		} else if ((n == 5) && ((c0 == 113) || (c0 == 81))) {
			return alEqual(stringDowncase(s), "quote")
		} else {
			return nil
		}
	}
}

// Rejects value-position references to internal compiler ops or reserved `__xa_` symbols outside LICM temps.
func xaChkBadValSymP(s any) any {
	if ((alLen(s) >= 5) && (alAt(s, 0) == 95) && (alAt(s, 1) == 95)) {
		low := stringDowncase(s)
		if (alEqual(low, "__xa_vec_lit") || alTruthy(xaInternalOpNameP(low))) {
			return true
		} else {
			return (alEqual(alSub(low, 0, 5), "__xa_") && (xaChkLicmPfxP(low) == nil))
		}
	} else {
		return nil
	}
}

// Recognizes unshadowable control/effectful builtins that module macro templates shield via `__xa_b_*`
// aliases (`error` plus every non-internal capability-bearing builtin in `xa-op-required-cap`).
func xaMtpShieldedBiP(nm any) any {
	return (alEqual(nm, "error") ||
		((!((alLen(nm) >= 5) && alEqual(alSub(nm, 0, 5), "__xa_"))) && (!(xaOpRequiredCap(nm) == nil))))
}

// Rejects call-head uses of internal compiler ops or reserved `__xa_` symbols (allowing reader-generated
// `__xa_vec_lit`, shielded hygienic macro builtin aliases, and stash hooks only in trusted evaluator builds).
func xaChkBadOpHeadOpts(s any, allowStash any) any {
	if ((alLen(s) >= 5) && (alAt(s, 0) == 95) && (alAt(s, 1) == 95)) {
		low := stringDowncase(s)
		if (alTruthy(allowStash) &&
			(alEqual(low, "__xa_recv_stash_take") || alEqual(low, "__xa_recv_stash_put"))) {
			return nil
		} else if alTruthy(xaInternalOpNameP(low)) {
			return true
		} else if alEqual(low, "__xa_vec_lit") {
			return nil
		} else if ((alLen(low) > 7) &&
			alEqual(alSub(low, 0, 7), "__xa_b_") &&
			alTruthy(xaMtpShieldedBiP(alSub(low, 7, alLen(low))))) {
			return nil
		} else {
			return alEqual(alSub(low, 0, 5), "__xa_")
		}
	} else {
		return nil
	}
}

// Pushes all elements (including any improper dotted tail) of a list onto an explicit validation worklist.
func xaChkPushList(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else if pairp(xs) {
		return xaChkPushList(alTail(xs), alCons(alHead(xs), acc))
	} else {
		return alCons(xs, acc)
	}
}

// Pushes expressions tagged with top-level flag onto the internal-op preflight validation stack.
func xaChkPushExprs(xs any, istop any, acc any) any {
	if (xs == nil) {
		return acc
	} else if pairp(xs) {
		return xaChkPushExprs(alTail(xs), istop, alCons(alCons(alHead(xs), istop), acc))
	} else {
		return alCons(alCons(xs, istop), acc)
	}
}

// Pushes all elements of a proper expression list onto the validation worklist, rejecting dotted tails.
func xaChkPushProperList(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else if pairp(xs) {
		return xaChkPushProperList(alTail(xs), alCons(alHead(xs), acc))
	} else {
		panic("Malformed expression: improper argument list")
	}
}

// Pushes expressions of a proper list tagged with top-level flag onto the validation stack, rejecting dotted tails.
func xaChkPushProperExprs(xs any, istop any, acc any) any {
	if (xs == nil) {
		return acc
	} else if pairp(xs) {
		return xaChkPushProperExprs(alTail(xs), istop, alCons(alCons(alHead(xs), istop), acc))
	} else {
		panic("Malformed expression: improper argument list")
	}
}

// Explicit-stack check ensuring struct/data/type declarations contain no forbidden internal compiler symbols.
func xaChkDeclLoop(dstk any) any {
	if (dstk == nil) {
		return true
	} else {
		d := alHead(dstk)
		rem := alTail(dstk)
		if symbolp(d) {
			dn := alStr(d)
			if alTruthy(xaChkBadBindP(dn, nil)) {
				panic(alCat("Forbidden internal compiler op in user code: ", dn))
			} else {
				return xaChkDeclLoop(rem)
			}
		} else if pairp(d) {
			return xaChkDeclLoop(xaChkPushList(d, rem))
		} else {
			return xaChkDeclLoop(rem)
		}
	}
}

// Validates `let`/`let*`/`par-let` binding names and type specs against reserved internal ops while
// queueing RHS expressions.
func xaChkLetBnds(bnds any, acc any) any {
	if (bnds == nil) {
		return acc
	} else if (pairp(bnds) == nil) {
		return alCons(alCons(bnds, nil), acc)
	} else {
		b := alHead(bnds)
		if pairp(b) {
			v := alHead(b)
			_ok := func() any {
				if symbolp(v) {
					if alTruthy(xaChkBadBindP(alStr(v), true)) {
						panic(alCat("Forbidden internal compiler op in user code: ", alStr(v)))
					} else {
						return true
					}
				} else if pairp(v) {
					vn := alHead(v)
					if symbolp(vn) {
						_vok := func() any { if alTruthy(xaChkBadBindP(alStr(vn), true)) { return func() any { panic(alCat("Forbidden internal compiler op in user code: ", alStr(vn))) }() }; return true }()
						return xaChkDeclLoop(xaChkPushList(alTail(v), nil))
					} else {
						return xaChkDeclLoop([]any{v})
					}
				} else {
					return true
				}
			}()
			return xaChkLetBnds(alTail(bnds), xaChkPushExprs(alTail(b), nil, acc))
		} else {
			_ok := func() any { if (symbolp(b) && alTruthy(xaChkBadBindP(alStr(b), true))) { return func() any { panic(alCat("Forbidden internal compiler op in user code: ", alStr(b))) }() }; return true }()
			return xaChkLetBnds(alTail(bnds), acc)
		}
	}
}

// Queues all test and body subexpressions of `cond` clauses for internal-op and shape validation.
func xaChkCondCls(cls any, acc any) any {
	if (cls == nil) {
		return acc
	} else if (pairp(cls) == nil) {
		return alCons(alCons(cls, nil), acc)
	} else {
		cl := alHead(cls)
		if pairp(cl) {
			return xaChkCondCls(alTail(cls), xaChkPushExprs(cl, nil, acc))
		} else {
			return xaChkCondCls(alTail(cls), alCons(alCons(cl, nil), acc))
		}
	}
}

// Queues `case` clause bodies for validation while skipping literal datum key lists.
func xaChkCaseCls(cls any, acc any) any {
	if (cls == nil) {
		return acc
	} else if (pairp(cls) == nil) {
		return alCons(alCons(cls, nil), acc)
	} else {
		cl := alHead(cls)
		if pairp(cl) {
			return xaChkCaseCls(alTail(cls), xaChkPushExprs(alTail(cl), nil, acc))
		} else {
			return xaChkCaseCls(alTail(cls), alCons(alCons(cl, nil), acc))
		}
	}
}

// Explicit-stack validator rejecting forbidden `__xa_*` binders or op heads inside `match`/`recv-match` patterns.
func xaChkPatLoop(pstk any) any {
	if (pstk == nil) {
		return true
	} else {
		p := alHead(pstk)
		rem := alTail(pstk)
		if symbolp(p) {
			pn := alStr(p)
			if alTruthy(xaChkBadBindP(pn, nil)) {
				panic(alCat("Forbidden internal compiler op in user code: ", pn))
			} else {
				return xaChkPatLoop(rem)
			}
		} else if (pairp(p) == nil) {
			return xaChkPatLoop(rem)
		} else {
			hd := alHead(p)
			if symbolp(hd) {
				hn := stringDowncase(alStr(hd))
				if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
					return xaChkPatLoop(rem)
				} else if alTruthy(xaChkBadBindP(hn, nil)) {
					panic(alCat("Forbidden internal compiler op in user code: ", alStr(hd)))
				} else {
					return xaChkPatLoop(xaChkPushList(alTail(p), rem))
				}
			} else {
				return xaChkPatLoop(xaChkPushList(p, rem))
			}
		}
	}
}

// Validates patterns and queues guard/body expressions for every clause of a `match` form.
func xaChkMatchCls(cls any, acc any) any {
	if (cls == nil) {
		return acc
	} else if (pairp(cls) == nil) {
		return alCons(alCons(cls, nil), acc)
	} else {
		cl := alHead(cls)
		if pairp(cl) {
			_pok := xaChkPatLoop([]any{alHead(cl)})
			return xaChkMatchCls(alTail(cls), xaChkPushExprs(alTail(cl), nil, acc))
		} else {
			return xaChkMatchCls(alTail(cls), alCons(alCons(cl, nil), acc))
		}
	}
}

// Validates `recv-match` patterns, `:when` guards, bodies, and `:after` timeout clauses against internal compiler ops.
func xaChkRecvCls(cls any, acc any) any {
	if (cls == nil) {
		return acc
	} else if (pairp(cls) == nil) {
		return alCons(alCons(cls, nil), acc)
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			return xaChkRecvCls(alTail(cls), alCons(alCons(cl, nil), acc))
		} else {
			pat := alHead(cl)
			if (pairp(pat) && symbolp(alHead(pat)) && alEqual(stringDowncase(alStr(alHead(pat))), ":after")) {
				return xaChkRecvCls(
					alTail(cls),
					xaChkPushExprs(alTail(cl), nil, xaChkPushExprs(alTail(pat), nil, acc)),
				)
			} else {
				_pok := xaChkPatLoop([]any{pat})
				rest := alTail(cl)
				exprs := func() any { if (pairp(rest) && symbolp(alHead(rest)) && alEqual(stringDowncase(alStr(alHead(rest))), ":when")) { return alTail(rest) }; return rest }()
				return xaChkRecvCls(alTail(cls), xaChkPushExprs(exprs, nil, acc))
			}
		}
	}
}

// Validates symbol elements as non-internal binders and queues any compound elements for expression checking.
func xaChkSymsOrExprs(xs any, allowLicm any, rem any) any {
	if (xs == nil) {
		return rem
	} else if (pairp(xs) == nil) {
		if symbolp(xs) {
			if alTruthy(xaChkBadBindP(alStr(xs), allowLicm)) {
				panic(alCat("Forbidden internal compiler op in user code: ", alStr(xs)))
			} else {
				return rem
			}
		} else {
			return alCons(alCons(xs, nil), rem)
		}
	} else {
		x := alHead(xs)
		if symbolp(x) {
			if alTruthy(xaChkBadBindP(alStr(x), allowLicm)) {
				panic(alCat("Forbidden internal compiler op in user code: ", alStr(x)))
			} else {
				return xaChkSymsOrExprs(alTail(xs), allowLicm, rem)
			}
		} else {
			return xaChkSymsOrExprs(alTail(xs), allowLicm, alCons(alCons(x, nil), rem))
		}
	}
}

// Checks whether a `defun` parameter list consists exclusively of symbols or `(name type ...)` specs
// (an inline refinement spec `(x i64 (> x 0))` included), so parameter and `&rest` validation still runs
// on a signature whose earlier parameters carry refinements.
func xaChkParamListP(ps any) any {
	if (ps == nil) {
		return true
	} else if (pairp(ps) == nil) {
		return nil
	} else {
		p := alHead(ps)
		if symbolp(p) {
			return xaChkParamListP(alTail(ps))
		} else if (pairp(p) && symbolp(alHead(p)) && alTruthy(xaProperListP(p)) && pairp(alTail(p))) {
			return xaChkParamListP(alTail(ps))
		} else {
			return nil
		}
	}
}

// Recognizes the `&rest` variadic marker in a `defun`/`lambda` parameter list. Every reader and
// `string-to-symbol` fold ASCII case on interning, so `&REST` and `|&Rest|` are this very symbol and one
// identity test replaces the per-symbol string copies the whole-program `&rest` scans used to pay.
func xaRestMarkerP(p any) any {
	return alEq(p, alSym("&rest"))
}

// Returns the 0-based position of the `&rest` marker in a parameter list (names or specs), or `-1`.
func xaRestMarkerIdx(ps any, i any) any {
	if (pairp(ps) == nil) {
		return -1
	} else if alTruthy(xaRestMarkerP(alHead(ps))) {
		return i
	} else {
		return xaRestMarkerIdx(alTail(ps), (i + 1))
	}
}

// Tests whether a raw `&rest` annotation denotes a list type (`list` or `(list T)`); a missing annotation
// stays gradual and is accepted.
func xaRestListTypeP(rawt any) any {
	if (rawt == nil) {
		return true
	} else if symbolp(rawt) {
		return alEqual(stringDowncase(alStr(rawt)), "list")
	} else if (pairp(rawt) && symbolp(alHead(rawt))) {
		return alEqual(stringDowncase(alStr(alHead(rawt))), "list")
	} else {
		return nil
	}
}

// Validates a `&rest` annotation that has already been through type-alias expansion: a list type is
// required and `!unique` is rejected.
func xaChkRestType(rawt any) any {
	if alTruthy(xaTypeIsUniqueP(rawt)) {
		panic("Type error: &rest parameter cannot be unique")
	} else if alTruthy(xaRestListTypeP(rawt)) {
		return true
	} else {
		panic("Type error: &rest parameter annotation must be a list type")
	}
}

// Validates the raw annotation of the rest parameter following a `&rest` marker, if any.
func xaChkRestTailType(rest any) any {
	if (pairp(rest) && pairp(alHead(rest)) && pairp(alTail(alHead(rest)))) {
		return xaChkRestType(nth(1, alHead(rest)))
	} else {
		return true
	}
}

// Validates the shape of a parameter list after `&rest`: exactly one rest parameter, bare or `(name T)`,
// and never `!unique` (the list-type requirement is enforced after type-alias expansion).
func xaChkRestTail(rest any) any {
	if (pairp(rest) == nil) {
		panic("Type error: &rest must be followed by a rest parameter")
	} else if (!(alTail(rest) == nil)) {
		panic("Type error: no parameters may follow &rest")
	} else if symbolp(alHead(rest)) {
		if alTruthy(xaChkBadBindP(alStr(alHead(rest)), nil)) {
			panic(alCat("Forbidden internal compiler op in user code: ", alStr(alHead(rest))))
		} else {
			return true
		}
	} else if (pairp(alHead(rest)) &&
		alTruthy(xaProperListP(alHead(rest))) &&
		symbolp(alHead(alHead(rest))) &&
		pairp(alTail(alHead(rest))) &&
		(alTail(alTail(alHead(rest))) == nil)) {
		if alTruthy(xaChkBadBindP(alStr(alHead(alHead(rest))), nil)) {
			panic(alCat("Forbidden internal compiler op in user code: ", alStr(alHead(alHead(rest)))))
		} else if alTruthy(xaTypeIsUniqueP(nth(1, alHead(rest)))) {
			panic("Type error: &rest parameter cannot be unique")
		} else {
			return xaChkDeclLoop([]any{alHead(rest)})
		}
	} else {
		panic("Type error: invalid &rest parameter specification")
	}
}

// Validates typed `defun`/`lambda` parameter specs, rejecting internal compiler ops and malformed `&rest` tails.
func xaChkTypedParams(ps any) any {
	if (ps == nil) {
		return true
	} else if (pairp(ps) == nil) {
		if (symbolp(ps) && alTruthy(xaChkBadBindP(alStr(ps), nil))) {
			panic(alCat("Forbidden internal compiler op in user code: ", alStr(ps)))
		} else {
			return true
		}
	} else {
		p := alHead(ps)
		if alTruthy(xaRestMarkerP(p)) {
			return xaChkRestTail(alTail(ps))
		} else if symbolp(p) {
			if alTruthy(xaChkBadBindP(alStr(p), nil)) {
				panic(alCat("Forbidden internal compiler op in user code: ", alStr(p)))
			} else {
				return xaChkTypedParams(alTail(ps))
			}
		} else if pairp(p) {
			_ok := xaChkDeclLoop([]any{p})
			return xaChkTypedParams(alTail(ps))
		} else {
			return xaChkTypedParams(alTail(ps))
		}
	}
}

// Duplicate binder / case-key checks (run on the raw user forms before expansion).
// Extracts the bound symbol from a bare binder or typed `(name ...)` binder spec for duplicate checking.
func xaChkBinderName(b any) any {
	if symbolp(b) {
		return b
	} else if (pairp(b) && symbolp(alHead(b))) {
		return alHead(b)
	} else {
		return nil
	}
}

// Rejects case-insensitive duplicate parameter or variable names in `defun`, `lambda`, `bind`, and `mv-let`.
func xaChkDupBinders(xs any, seen any, what any, ctx any) any {
	if (pairp(xs) == nil) {
		return true
	} else {
		nm := xaChkBinderName(alHead(xs))
		if (nm == nil) {
			return xaChkDupBinders(alTail(xs), seen, what, ctx)
		} else {
			key := stringDowncase(alStr(nm))
			if ((xaSbHasP(key, seen) == nil) == nil) {
				panic(alCat("Duplicate ", alCat(what, alCat(" ", alCat(alStr(nm), alCat(" in ", ctx))))))
			} else {
				return xaChkDupBinders(alTail(xs), xaAvlPut(key, true, seen), what, ctx)
			}
		}
	}
}

// Rejects duplicate variable bindings within parallel `let` and `par-let` binding lists.
func xaChkDupLetBnds(bnds any, seen any, hn any) any {
	if (pairp(bnds) == nil) {
		return true
	} else {
		b := alHead(bnds)
		nm := func() any { if pairp(b) { return xaChkBinderName(alHead(b)) }; return xaChkBinderName(b) }()
		if (nm == nil) {
			return xaChkDupLetBnds(alTail(bnds), seen, hn)
		} else {
			key := stringDowncase(alStr(nm))
			if ((xaSbHasP(key, seen) == nil) == nil) {
				panic(alCat("Duplicate binding ", alCat(alStr(nm), alCat(" in ", hn))))
			} else {
				return xaChkDupLetBnds(alTail(bnds), xaAvlPut(key, true, seen), hn)
			}
		}
	}
}

// Encodes a `case` key datum with a type prefix (`y:`, `n:`, `s:`, `o:`) so distinct types never falsely collide.
func xaChkCaseKeyTag(k any) any {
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

// Inserts `case` clause keys into an AVL set and raises on any duplicate key across arms.
func xaChkCaseKeys(ks any, seen any) any {
	if (pairp(ks) == nil) {
		return seen
	} else {
		tag := xaChkCaseKeyTag(alHead(ks))
		if ((xaSbHasP(tag, seen) == nil) == nil) {
			panic(alCat("Duplicate case key ", func() any { if (alHead(ks) == nil) { return "nil" }; return alStr(alHead(ks)) }()))
		} else {
			return xaChkCaseKeys(alTail(ks), xaAvlPut(tag, true, seen))
		}
	}
}

// Walks all non-default `case` arms to enforce uniqueness of every match key before lowering.
func xaChkCaseDups(cls any, seen any) any {
	if (pairp(cls) == nil) {
		return true
	} else {
		cl := alHead(cls)
		if (pairp(cl) && (xaCaseIsDefHeadP(alHead(cl)) == nil)) {
			hd := alHead(cl)
			return xaChkCaseDups(
				alTail(cls),
				xaChkCaseKeys(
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
			return xaChkCaseDups(alTail(cls), seen)
		}
	}
}

// Dispatches pre-expansion duplicate-binder and duplicate-case-key checks by special-form head.
func xaChkDupForm(hn any, args any) any {
	if (alEqual(hn, "def") ||
		alEqual(hn, "defun") ||
		alEqual(hn, "def-") ||
		alEqual(hn, "defun-local")) {
		fn0 := func() any { if pairp(args) { return xaDefHdrName(alHead(args)) }; return nil }()
		if ((!(fn0 == nil)) && pairp(alTail(args))) {
			return xaChkDupBinders(nth(1, args), nil, "parameter", alStr(fn0))
		} else {
			return true
		}
	} else if alEqual(hn, "lambda") {
		if pairp(args) {
			return xaChkDupBinders(alHead(args), nil, "parameter", "lambda")
		} else {
			return true
		}
	} else if (alEqual(hn, "bind") || alEqual(hn, "mv-let")) {
		if pairp(args) {
			return xaChkDupBinders(alHead(args), nil, "variable", hn)
		} else {
			return true
		}
	} else if (alEqual(hn, "let") || alEqual(hn, "par-let")) {
		if pairp(args) {
			return xaChkDupLetBnds(alHead(args), nil, hn)
		} else {
			return true
		}
	} else if (alEqual(hn, "case") && pairp(args)) {
		return xaChkCaseDups(alTail(args), nil)
	} else {
		return true
	}
}

// Special-form shape checks (run on the raw user forms, so every pipeline -- AOT, JIT, sandbox, --eval-fast -- rejects
// malformed special forms with a clear message instead of silently compiling them to nil / the first argument).
// The messages mirror the reference evaluator's.
// Computes the length of a proper list or returns `-1` if the list is improper (dotted).
func xaChkPlen(xs any, n any) any {
	if pairp(xs) {
		return xaChkPlen(alTail(xs), (n + 1))
	} else if (xs == nil) {
		return n
	} else {
		return -1
	}
}

// Identifies special forms whose argument list shape and arity are strictly checked before expansion.
func xaChkShapeSpecialP(hn any) any {
	return xaStrIn(
		hn,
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
		"recv-match",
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
		"quasiquote",
		"unquote",
		"unquote-splicing",
	)
}

// Validates that a `let`/`let*`/`par-let` binding list is a proper list of 2-element `(binder init)` pairs.
func xaChkShapeLetBnds(bnds any, hn any) any {
	if (bnds == nil) {
		return true
	} else if (pairp(bnds) == nil) {
		panic(alCat("Malformed ", alCat(hn, " bindings list")))
	} else {
		b := alHead(bnds)
		n := func() any { if pairp(b) { return xaChkPlen(b, 0) }; return -1 }()
		if (alEqual(n, 2) &&
			((alHead(b) == nil) == nil) &&
			(symbolp(alHead(b)) || (pairp(alHead(b)) && symbolp(alHead(alHead(b)))))) {
			return xaChkShapeLetBnds(alTail(bnds), hn)
		} else {
			panic(alCat("Invalid ", alCat(hn, alCat(" binding: ", formatSexp(b)))))
		}
	}
}

// Validates that a parameter list is a proper list of non-nil symbols or `(symbol ...)` typed specs.
func xaChkShapeParams(ps any) any {
	if (ps == nil) {
		return true
	} else if (pairp(ps) == nil) {
		panic("Malformed argument list")
	} else {
		p := alHead(ps)
		if ((symbolp(p) && ((p == nil) == nil)) || (pairp(p) && symbolp(alHead(p)))) {
			return xaChkShapeParams(alTail(ps))
		} else {
			panic("Malformed argument list")
		}
	}
}

// Validates that a `lambda`/`bind`/`mv-let` parameter list contains only non-nil symbols or 2-element `(sym Type)` pairs without `!` unique types.
func xaChkShapeLamBindParams(ps any) any {
	if (ps == nil) {
		return true
	} else if (pairp(ps) == nil) {
		panic("Malformed argument list")
	} else {
		p := alHead(ps)
		if (symbolp(p) && ((p == nil) == nil)) {
			return xaChkShapeLamBindParams(alTail(ps))
		} else if (pairp(p) && alEqual(xaChkPlen(p, 0), 2) && symbolp(alHead(p)) && ((alHead(p) == nil) == nil)) {
			if alTruthy(xaTypeIsUniqueP(nth(1, p))) {
				panic("Type error: uniqueness annotation ! is not supported in lambda/bind (unique typed parameters are not supported)")
			} else {
				return xaChkShapeLamBindParams(alTail(ps))
			}
		} else {
			panic("Malformed argument list")
		}
	}
}

// Validates `case` clause syntax, rejecting improper datum lists and duplicate `else`/`t` default arms.
func xaChkShapeCaseCls(cls any, seen any) any {
	if (cls == nil) {
		return true
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			panic("Malformed case clauses")
		} else if (xaChkPlen(cl, 0) < 1) {
			panic("Malformed case clauses")
		} else if (pairp(alHead(cl)) && (xaChkPlen(alHead(cl), 0) < 0)) {
			panic("Malformed case datum list")
		} else if alTruthy(xaCaseIsDefHeadP(alHead(cl))) {
			if alTruthy(seen) {
				panic("Duplicate else clause in case")
			} else {
				return xaChkShapeCaseCls(alTail(cls), true)
			}
		} else {
			return xaChkShapeCaseCls(alTail(cls), seen)
		}
	}
}

// Validates that every `cond` clause is a non-empty proper list.
func xaChkShapeCondCls(cls any) any {
	if (cls == nil) {
		return true
	} else {
		cl := alHead(cls)
		if (cl == nil) {
			panic("Empty cond clause")
		} else if (xaChkPlen(cl, 0) < 1) {
			panic("Malformed cond clauses")
		} else {
			return xaChkShapeCondCls(alTail(cls))
		}
	}
}

// Validates that every `match` clause is a non-empty proper list.
func xaChkShapeMatchCls(cls any) any {
	if (cls == nil) {
		return true
	} else {
		cl := alHead(cls)
		if (xaChkPlen(cl, 0) < 1) {
			panic("Malformed match clauses")
		} else {
			return xaChkShapeMatchCls(alTail(cls))
		}
	}
}

// Second half of special-form shape validation covering `case`, `cond`, `defvar`, `match`, `def*`,
// `return-val`, `future`, and `->>`.
func xaChkShapeFormB(hn any, args any, n any) any {
	if alEqual(hn, "case") {
		if (n < 1) {
			panic("case requires a key expression")
		} else {
			return xaChkShapeCaseCls(alTail(args), nil)
		}
	} else if alEqual(hn, "cond") {
		return xaChkShapeCondCls(args)
	} else if alEqual(hn, "defvar") {
		if (alEqual(n, 2) && symbolp(alHead(args)) && ((alHead(args) == nil) == nil)) {
			return true
		} else {
			panic("defvar requires name and value")
		}
	} else if alEqual(hn, "match") {
		if (n < 1) {
			panic("match requires a scrutinee expression")
		} else {
			return xaChkShapeMatchCls(alTail(args))
		}
	} else if alEqual(hn, "recv-match") {
		if (n < 1) {
			panic("recv-match: expected at least one clause")
		} else {
			return xaChkShapeMatchCls(args)
		}
	} else if (alEqual(hn, "def") ||
		alEqual(hn, "defun") ||
		alEqual(hn, "def-") ||
		alEqual(hn, "defun-local")) {
		if ((n >= 3) && symbolp(alHead(args)) && ((alHead(args) == nil) == nil)) {
			return xaChkShapeParams(nth(1, args))
		} else if ((n >= 3) &&
			pairp(alHead(args)) &&
			alTruthy(xaProperListP(alHead(args))) &&
			symbolp(alHead(alHead(args))) &&
			((alHead(alHead(args)) == nil) == nil)) {
			_hi := xaParseFnHdr(alHead(args), "Function error")
			return xaChkShapeParams(nth(1, args))
		} else {
			panic("defun requires name, params, and body")
		}
	} else if alEqual(hn, "return-val") {
		if (n > 1) {
			panic("return-val expects at most 1 arg")
		} else {
			return true
		}
	} else if alEqual(hn, "future") {
		if alEqual(n, 1) {
			return true
		} else {
			panic("future expects 1 arg")
		}
	} else if alEqual(hn, "->>") {
		if (n < 1) {
			panic("Syntax error: ->> requires at least 1 argument")
		} else {
			return xaChkShapeThreadSteps(alTail(args))
		}
	} else {
		return true
	}
}

// Reports whether a lambda return type (or any slot of `(values ...)`) contains an unsupported `!` uniqueness annotation;
// a dotted `(values i64 . str)` tail is no slot, so it is left to type validation's clean error.
func xaLamRetHasUniqListP(xs any) any {
	if (!pairp(xs)) {
		return nil
	} else if alTruthy(xaTypeIsUniqueP(alHead(xs))) {
		return true
	} else {
		return xaLamRetHasUniqListP(alTail(xs))
	}
}

// Reports whether a lambda `-> RetType` annotation uses `!` uniqueness (including inside `(values ...)`).
func xaLamRetHasUniqP(rt any) any {
	if alTruthy(xaTypeIsUniqueP(rt)) {
		return true
	} else if (pairp(rt) &&
		symbolp(alHead(rt)) &&
		alEqual(stringDowncase(alStr(alHead(rt))), "values") &&
		pairp(alTail(rt))) {
		return xaLamRetHasUniqListP(alTail(rt))
	} else {
		return nil
	}
}

// First half of special-form shape validation covering `if`, `let*`, quote/quasiquote forms, `setq`,
// `while`, `lambda`, and `mv-let`.
func xaChkShapeFormA(hn any, args any, n any) any {
	if alEqual(hn, "if") {
		if ((n < 2) || (n > 3)) {
			panic("Malformed if")
		} else {
			return true
		}
	} else if (alEqual(hn, "let") || alEqual(hn, "par-let") || alEqual(hn, "let*")) {
		if (n < 2) {
			panic(alCat("Malformed ", hn))
		} else {
			return xaChkShapeLetBnds(alHead(args), hn)
		}
	} else if alEqual(hn, "quote") {
		if alEqual(n, 1) {
			return true
		} else {
			panic("quote expects 1 arg")
		}
	} else if alEqual(hn, "quasiquote") {
		if alEqual(n, 1) {
			return true
		} else {
			panic("quasiquote expects 1 arg")
		}
	} else if alEqual(hn, "unquote") {
		if alEqual(n, 1) {
			return true
		} else {
			panic("unquote expects 1 arg")
		}
	} else if alEqual(hn, "unquote-splicing") {
		if alEqual(n, 1) {
			return true
		} else {
			panic("unquote-splicing expects 1 arg")
		}
	} else if alEqual(hn, "setq") {
		if (alEqual(n, 2) == nil) {
			panic("Malformed setq")
		} else if (symbolp(alHead(args)) && ((alHead(args) == nil) == nil)) {
			return true
		} else {
			panic(alCat("setq target must be symbol: ", formatSexp(alHead(args))))
		}
	} else if alEqual(hn, "while") {
		if (n < 1) {
			panic("Malformed while")
		} else {
			return true
		}
	} else if alEqual(hn, "lambda") {
		if (n < 2) {
			panic("lambda requires params and body")
		} else if (pairp(alTail(args)) && symbolp(nth(1, args)) && alEqual(alStr(nth(1, args)), "->") && (n < 4)) {
			panic("Malformed lambda: -> return type requires a body")
		} else if (pairp(alTail(args)) &&
			symbolp(nth(1, args)) &&
			alEqual(alStr(nth(1, args)), "->") &&
			alTruthy(xaLamRetHasUniqP(nth(2, args)))) {
			panic("Type error: uniqueness annotation ! is not supported in lambda return type")
		} else {
			return xaChkShapeLamBindParams(alHead(args))
		}
	} else if (alEqual(hn, "bind") || alEqual(hn, "mv-let")) {
		if (n < 3) {
			panic("mv-let requires vars, producer, and body")
		} else {
			return xaChkShapeLamBindParams(alHead(args))
		}
	} else {
		return xaChkShapeFormB(hn, args, n)
	}
}

// Enforces proper argument list and arity/shape invariants for all recognized special forms before expansion.
func xaChkShapeForm(hn any, args any) any {
	if alTruthy(xaChkShapeSpecialP(hn)) {
		n := xaChkPlen(args, 0)
		if (n < 0) {
			panic(alCat("Malformed ", alCat(hn, ": improper argument list")))
		} else {
			return xaChkShapeFormA(hn, args, n)
		}
	} else {
		return true
	}
}

// Runs shape, duplicate-binder, and internal-op checks on a compound user form before macro expansion.
func xaChkInternalForm(hd any, hn any, args any, istop any, rem any, allowStash any) any {
	_shape := xaChkShapeForm(hn, args)
	if alEqual(hn, "quote") {
		return xaCheckInternalLoop(rem, allowStash)
	} else if alEqual(hn, "__xa_vec_lit") {
		if (xaChkPlen(args, 0) < 0) {
			panic("Malformed vector literal: improper argument list")
		} else {
			return xaCheckInternalLoop(rem, allowStash)
		}
	} else {
		_dup := xaChkDupForm(hn, args)
		return xaChkInternalFormB(hd, hn, args, istop, rem, allowStash)
	}
}

// Pushes each element of a quasiquoted vector's element list onto a `(expr . depth)` worklist.
func xaChkPushQqList(xs any, d any, stk any) any {
	if (xs == nil) {
		return stk
	} else if pairp(xs) {
		return xaChkPushQqList(alTail(xs), d, alCons(alCons(alHead(xs), d), stk))
	} else {
		return alCons(alCons(xs, d), stk)
	}
}

// Extracts depth-0 `,` and `,@` unquoted expressions from a `quasiquote` template onto the top-level-tagged
// check stack.
func xaChkPushQqUnq(stk any, out any) any {
	if (stk == nil) {
		return out
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		e := alHead(it)
		d := alTail(it)
		if (pairp(e) == nil) {
			return xaChkPushQqUnq(rem, out)
		} else {
			hd := alHead(e)
			tl := alTail(e)
			if (symbolp(hd) && alEqual(stringDowncase(alStr(hd)), "__xa_vec_lit")) {
				return xaChkPushQqUnq(xaChkPushQqList(tl, d, rem), out)
			} else if (symbolp(hd) &&
				(alEqual(stringDowncase(alStr(hd)), "unquote") ||
					alEqual(stringDowncase(alStr(hd)), "unquote-splicing")) &&
				pairp(tl) &&
				(alTail(tl) == nil)) {
				if alEqual(d, 0) {
					return xaChkPushQqUnq(rem, alCons(alCons(alHead(tl), nil), out))
				} else {
					return xaChkPushQqUnq(alCons(alCons(alHead(tl), (d - 1)), rem), out)
				}
			} else if (symbolp(hd) &&
				alEqual(stringDowncase(alStr(hd)), "quasiquote") &&
				pairp(tl) &&
				(alTail(tl) == nil)) {
				return xaChkPushQqUnq(alCons(alCons(alHead(tl), (d + 1)), rem), out)
			} else {
				return xaChkPushQqUnq(alCons(alCons(hd, d), alCons(alCons(tl, d), rem)), out)
			}
		}
	}
}

// Extracts depth-0 `,` and `,@` unquoted expressions from a `quasiquote` template onto a flat symbol-check stack.
func xaChkPushQqUnqRaw(stk any, out any) any {
	if (stk == nil) {
		return out
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		e := alHead(it)
		d := alTail(it)
		if (pairp(e) == nil) {
			return xaChkPushQqUnqRaw(rem, out)
		} else {
			hd := alHead(e)
			tl := alTail(e)
			if (symbolp(hd) && alEqual(stringDowncase(alStr(hd)), "__xa_vec_lit")) {
				return xaChkPushQqUnqRaw(xaChkPushQqList(tl, d, rem), out)
			} else if (symbolp(hd) &&
				(alEqual(stringDowncase(alStr(hd)), "unquote") ||
					alEqual(stringDowncase(alStr(hd)), "unquote-splicing")) &&
				pairp(tl) &&
				(alTail(tl) == nil)) {
				if alEqual(d, 0) {
					return xaChkPushQqUnqRaw(rem, alCons(alHead(tl), out))
				} else {
					return xaChkPushQqUnqRaw(alCons(alCons(alHead(tl), (d - 1)), rem), out)
				}
			} else if (symbolp(hd) &&
				alEqual(stringDowncase(alStr(hd)), "quasiquote") &&
				pairp(tl) &&
				(alTail(tl) == nil)) {
				return xaChkPushQqUnqRaw(alCons(alCons(alHead(tl), (d + 1)), rem), out)
			} else {
				return xaChkPushQqUnqRaw(alCons(alCons(hd, d), alCons(alCons(tl, d), rem)), out)
			}
		}
	}
}

// Validates `defmacro` parameter lists (including dotted rest params) against forbidden internal compiler names.
func xaChkDefmacroParamsBad(ps any) any {
	if (ps == nil) {
		return true
	} else if symbolp(ps) {
		if alTruthy(xaChkBadBindP(alStr(ps), nil)) {
			panic(alCat("Forbidden internal compiler op in user code: ", alStr(ps)))
		} else {
			return true
		}
	} else if pairp(ps) {
		p := alHead(ps)
		_ok := func() any { if (symbolp(p) && alTruthy(xaChkBadBindP(alStr(p), nil))) { return func() any { panic(alCat("Forbidden internal compiler op in user code: ", alStr(p))) }() }; return true }()
		return xaChkDefmacroParamsBad(alTail(ps))
	} else {
		return true
	}
}

// Dispatches per-special-form traversal rules for the pre-expansion internal-op security and hygiene check; a top-level
// `module` body is walked as top-level forms (as in the frontend scan), so its definitions get definition rules.
func xaChkInternalFormB(hd any, hn any, args any, istop any, rem any, allowStash any) any {
	if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
		return xaCheckInternalLoop(rem, allowStash)
	} else if alEqual(hn, "quasiquote") {
		if (pairp(args) && (alTail(args) == nil)) {
			return xaCheckInternalLoop(xaChkPushQqUnq([]any{alCons(alHead(args), 0)}, rem), allowStash)
		} else {
			return xaCheckInternalLoop(rem, allowStash)
		}
	} else if (alTruthy(istop) && alEqual(hn, "defmacro")) {
		if (pairp(args) && pairp(alTail(args)) && pairp(alTail(alTail(args)))) {
			_mok := func() any { if (symbolp(alHead(args)) && alTruthy(xaChkBadBindP(alStr(alHead(args)), nil))) { return func() any { panic(alCat("Forbidden internal compiler op in user code: ", alStr(alHead(args)))) }() }; return true }()
			_pok := xaChkDefmacroParamsBad(nth(1, args))
			return xaCheckInternalLoop(xaChkPushExprs(alTail(alTail(args)), nil, rem), allowStash)
		} else {
			return xaCheckInternalLoop(rem, allowStash)
		}
	} else if alTruthy(xaChkBadOpHeadOpts(hn, allowStash)) {
		panic(alCat("Forbidden internal compiler op in user code: ", alStr(hd)))
	} else if (alTruthy(istop) && alEqual(hn, "trait")) {
		return xaCheckInternalLoop(xaChkTraitArgs(args, rem), allowStash)
	} else if (alTruthy(istop) && alEqual(hn, "impl")) {
		if pairp(args) {
			_dok := xaChkDeclLoop([]any{alHead(args)})
			return xaCheckInternalLoop(xaChkPushExprs(alTail(args), true, rem), allowStash)
		} else {
			return xaCheckInternalLoop(rem, allowStash)
		}
	} else if (alEqual(hn, "let") || alEqual(hn, "par-let") || alEqual(hn, "let*")) {
		if pairp(args) {
			return xaCheckInternalLoop(
				xaChkPushExprs(alTail(args), nil, xaChkLetBnds(alHead(args), rem)),
				allowStash,
			)
		} else {
			return xaCheckInternalLoop(xaChkPushExprs(args, nil, rem), allowStash)
		}
	} else if alEqual(hn, "cond") {
		return xaCheckInternalLoop(xaChkCondCls(args, rem), allowStash)
	} else if alEqual(hn, "case") {
		if pairp(args) {
			return xaCheckInternalLoop(
				alCons(alCons(alHead(args), nil), xaChkCaseCls(alTail(args), rem)),
				allowStash,
			)
		} else {
			return xaCheckInternalLoop(xaChkPushExprs(args, nil, rem), allowStash)
		}
	} else if alEqual(hn, "match") {
		if pairp(args) {
			return xaCheckInternalLoop(
				alCons(alCons(alHead(args), nil), xaChkMatchCls(alTail(args), rem)),
				allowStash,
			)
		} else {
			return xaCheckInternalLoop(xaChkPushExprs(args, nil, rem), allowStash)
		}
	} else if alEqual(hn, "recv-match") {
		return xaCheckInternalLoop(xaChkRecvCls(args, rem), allowStash)
	} else if alEqual(hn, "lambda") {
		if pairp(args) {
			_pok := xaChkTypedParams(alHead(args))
			lh := xaParseLambdaHdr(args)
			_rok := func() any { if alTruthy(nth(2, lh)) { return xaChkDeclLoop([]any{nth(3, lh)}) }; return true }()
			return xaCheckInternalLoop(xaChkPushExprs(nth(4, lh), nil, rem), allowStash)
		} else {
			return xaCheckInternalLoop(xaChkPushExprs(args, nil, rem), allowStash)
		}
	} else if (alEqual(hn, "mv-let") || alEqual(hn, "bind")) {
		if pairp(args) {
			_pok := xaChkTypedParams(alHead(args))
			return xaCheckInternalLoop(xaChkPushExprs(alTail(args), nil, rem), allowStash)
		} else {
			return xaCheckInternalLoop(xaChkPushExprs(args, nil, rem), allowStash)
		}
	} else if (alEqual(hn, "setq") || alEqual(hn, "defvar")) {
		if pairp(args) {
			vn := alHead(args)
			if symbolp(vn) {
				if alTruthy(xaChkBadBindP(alStr(vn), alEqual(hn, "setq"))) {
					panic(alCat("Forbidden internal compiler op in user code: ", alStr(vn)))
				} else {
					return xaCheckInternalLoop(xaChkPushExprs(alTail(args), nil, rem), allowStash)
				}
			} else {
				return xaCheckInternalLoop(xaChkPushExprs(args, nil, rem), allowStash)
			}
		} else {
			return xaCheckInternalLoop(xaChkPushExprs(args, nil, rem), allowStash)
		}
	} else if (alTruthy(istop) &&
		(alEqual(hn, "defun") ||
			alEqual(hn, "def") ||
			alEqual(hn, "def-") ||
			alEqual(hn, "defun-local"))) {
		fn := func() any { if pairp(args) { return xaDefHdrName(alHead(args)) }; return nil }()
		if ((!(fn == nil)) && pairp(alTail(args)) && alTruthy(xaChkParamListP(nth(1, args)))) {
			_fnok := func() any { if alTruthy(xaChkBadBindP(alStr(fn), nil)) { return func() any { panic(alCat("Forbidden internal compiler op in user code: ", alStr(fn))) }() }; return true }()
			_hdok := func() any { if pairp(alHead(args)) { return xaChkDeclLoop([]any{alHead(args)}) }; return true }()
			_pok := xaChkTypedParams(nth(1, args))
			rest := alTail(alTail(args))
			if alTruthy(xaDefunHasRetP(rest)) {
				_rok := xaChkDeclLoop([]any{nth(1, rest)})
				return xaCheckInternalLoop(xaChkPushExprs(alTail(alTail(rest)), nil, rem), allowStash)
			} else {
				return xaCheckInternalLoop(xaChkPushExprs(rest, nil, rem), allowStash)
			}
		} else {
			return xaCheckInternalLoop(xaChkPushExprs(args, nil, rem), allowStash)
		}
	} else if (alTruthy(istop) &&
		(alEqual(hn, "defstruct") ||
			alEqual(hn, "struct") ||
			alEqual(hn, "data") ||
			alEqual(hn, "type"))) {
		_dok := xaChkDeclLoop(xaChkPushList(args, nil))
		return xaCheckInternalLoop(rem, allowStash)
	} else if (alTruthy(istop) && alEqual(hn, "export")) {
		return xaCheckInternalLoop(xaChkSymsOrExprs(args, nil, rem), allowStash)
	} else if (alTruthy(istop) && (alEqual(hn, "extern-c") || alEqual(hn, "export-c"))) {
		_dok := xaChkDeclLoop(xaChkPushList(args, nil))
		return xaCheckInternalLoop(rem, allowStash)
	} else if (alTruthy(istop) && alEqual(hn, "module") && pairp(args) && alTruthy(xaProperListP(args))) {
		return xaCheckInternalLoop(
			alCons(alCons(alHead(args), nil), xaChkPushExprs(alTail(args), true, rem)),
			allowStash,
		)
	} else {
		return xaCheckInternalLoop(xaChkPushProperExprs(args, nil, rem), allowStash)
	}
}

// Explicit-stack driver checking all user forms for malformed special forms, duplicate binders, and
// forbidden `__xa_*` ops.
func xaCheckInternalLoop(stk any, allowStash any) any {
	if (stk == nil) {
		return true
	} else {
		top := alHead(stk)
		rem := alTail(stk)
		expr := alHead(top)
		istop := alTail(top)
		if symbolp(expr) {
			sn := alStr(expr)
			if alTruthy(xaChkBadValSymP(sn)) {
				panic(alCat("Forbidden internal compiler op in user code: ", sn))
			} else {
				return xaCheckInternalLoop(rem, allowStash)
			}
		} else if (pairp(expr) == nil) {
			return xaCheckInternalLoop(rem, allowStash)
		} else {
			hd := alHead(expr)
			if symbolp(hd) {
				return xaChkInternalForm(hd, stringDowncase(alStr(hd)), alTail(expr), istop, rem, allowStash)
			} else {
				return xaCheckInternalLoop(xaChkPushProperExprs(expr, nil, rem), allowStash)
			}
		}
	}
}

// Preflight gate ensuring forms contain no malformed special forms, duplicate binders, or internal ops
// (optionally allowing host stash ops in trusted evaluator builds).
func xaCheckNoInternalOpsOpts(forms any, allowStash any) any {
	return xaCheckInternalLoop(xaChkPushExprs(forms, true, nil), allowStash)
}

// Preflight gate ensuring raw user code contains no malformed special forms, duplicate binders, or internal
// `__xa_*` ops.
func xaCheckNoInternalOps(forms any) any {
	return xaCheckNoInternalOpsOpts(forms, nil)
}

// Lightweight explicit-stack scan rejecting forbidden `__xa_*` symbols without re-running full special-form
// shape checks.
func xaChkIntSymsLoop(stk any, allowStash any) any {
	if (stk == nil) {
		return true
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if symbolp(e) {
			sn := alStr(e)
			if alTruthy(xaChkBadValSymP(sn)) {
				panic(alCat("Forbidden internal compiler op in user code: ", sn))
			} else {
				return xaChkIntSymsLoop(rem, allowStash)
			}
		} else if (pairp(e) == nil) {
			return xaChkIntSymsLoop(rem, allowStash)
		} else {
			hd := alHead(e)
			tl := alTail(e)
			if symbolp(hd) {
				hn := stringDowncase(alStr(hd))
				if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
					return xaChkIntSymsLoop(rem, allowStash)
				} else if alEqual(hn, "quasiquote") {
					if (pairp(tl) && (alTail(tl) == nil)) {
						return xaChkIntSymsLoop(xaChkPushQqUnqRaw([]any{alCons(alHead(tl), 0)}, rem), allowStash)
					} else {
						return xaChkIntSymsLoop(rem, allowStash)
					}
				} else if alTruthy(xaChkBadOpHeadOpts(hn, allowStash)) {
					panic(alCat("Forbidden internal compiler op in user code: ", alStr(hd)))
				} else {
					return xaChkIntSymsLoop(xaChkPushList(tl, rem), allowStash)
				}
			} else {
				return xaChkIntSymsLoop(xaChkPushList(e, rem), allowStash)
			}
		}
	}
}

// Post-module/macro guard ensuring expanded code introduces no forbidden `__xa_*` references
// (optionally allowing host stash ops in trusted evaluator builds).
func xaCheckNoInternalSymsOnlyOpts(forms any, allowStash any) any {
	return xaChkIntSymsLoop(xaChkPushList(forms, nil), allowStash)
}

// Post-module/macro guard ensuring expanded code introduces no forbidden user-facing `__xa_*` symbol references.
func xaCheckNoInternalSymsOnly(forms any) any {
	return xaCheckNoInternalSymsOnlyOpts(forms, nil)
}

// Recognizes reserved `xa-std-*`, `xa-pvec-*`, and `__xa_*` internal names that sandboxed code may not redefine.
func xaSbStdOrIntNameP(s any) any {
	low := stringDowncase(s)
	return (((alLen(low) >= 7) && alEqual(alSub(low, 0, 7), "xa-std-")) ||
		((alLen(low) >= 8) && alEqual(alSub(low, 0, 8), "xa-pvec-")) ||
		((alLen(low) >= 5) && alEqual(alSub(low, 0, 5), "__xa_")))
}

// Sandbox preflight rejecting top-level definitions that attempt to shadow `xa-std-*` or `__xa_*` names.
func xaSbCheckNoStdRedef(forms any) any {
	if (forms == nil) {
		return true
	} else {
		f0 := alHead(forms)
		f := func() any { if (pairp(f0) && alEqual(alHead(f0), alSym("__xa_mod_top")) && pairp(alTail(alTail(f0)))) { return nth(2, f0) }; return f0 }()
		if (pairp(f) && symbolp(alHead(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if (alEqual(hn, "defun") ||
				alEqual(hn, "defun-local") ||
				alEqual(hn, "def") ||
				alEqual(hn, "def-") ||
				alEqual(hn, "defvar")) {
				nm := func() any { if pairp(alTail(f)) { return xaDefHdrName(nth(1, f)) }; return nil }()
				if ((!(nm == nil)) && alTruthy(xaSbStdOrIntNameP(alStr(nm)))) {
					panic("Sandbox forbids redefining stdlib/internal functions")
				} else {
					return xaSbCheckNoStdRedef(alTail(forms))
				}
			} else {
				return xaSbCheckNoStdRedef(alTail(forms))
			}
		} else {
			return xaSbCheckNoStdRedef(alTail(forms))
		}
	}
}

// Verifies a list is proper and bounded by `lim` elements under sandbox AST resource limits.
func xaSbCheckProperList(xs any, lim any) any {
	if (xs == nil) {
		return true
	} else if (lim <= 0) {
		panic("Sandbox quoted literal too large")
	} else if pairp(xs) {
		return xaSbCheckProperList(alTail(xs), (lim - 1))
	} else {
		panic("Sandbox improper list in code position")
	}
}

// Explicit-stack quota checker bounding quoted-datum size (<=4096 conses) and nesting depth (<=128) in sandbox mode.
func xaSbCheckQuotedLoop(qstk any, qcnt any) any {
	if (qcnt > 4096) {
		panic("Sandbox quoted literal too large")
	} else if (qstk == nil) {
		return qcnt
	} else {
		top := alHead(qstk)
		rem := alTail(qstk)
		val := alHead(top)
		d := alTail(top)
		if (d > 128) {
			panic("Sandbox AST depth limit exceeded")
		} else if pairp(val) {
			s1 := alCons(alCons(alTail(val), d), rem)
			return xaSbCheckQuotedLoop(alCons(alCons(alHead(val), (d + 1)), s1), (qcnt + 1))
		} else {
			return xaSbCheckQuotedLoop(rem, qcnt)
		}
	}
}

// Validates a quoted literal against sandbox depth/size caps and charges its nodes to the 32,768 total AST budget.
func xaSbCheckQuoted(datum any, depth any, nodes any) any {
	qcnt := xaSbCheckQuotedLoop([]any{alCons(datum, depth)}, 0)
	nn := (nodes + (qcnt + 1))
	if (nn > 32768) {
		panic("Sandbox AST node limit exceeded")
	} else {
		return nn
	}
}

// Walks a quasiquoted `__xa_vec_lit` element list under sandbox quotas, queueing depth-0 `,@` splices as code
// and other elements individually without treating tail sublists as dotted unquote/quasiquote forms.
func xaSbCheckQqVec(xs any, d any, qqd any, qstk any, astk any, nodes any, qcnt any) any {
	if (qcnt > 4096) {
		panic("Sandbox quoted literal too large")
	} else if (nodes > 32768) {
		panic("Sandbox AST node limit exceeded")
	} else if (xs == nil) {
		return xaSbCheckQqLoop(qstk, astk, nodes, qcnt)
	} else if (pairp(xs) == nil) {
		panic("Malformed vector literal")
	} else {
		el := alHead(xs)
		rest := alTail(xs)
		if (alEqual(qqd, 0) &&
			pairp(el) &&
			symbolp(alHead(el)) &&
			alEqual(stringDowncase(alStr(alHead(el))), "unquote-splicing")) {
			if (xaQqOneArgP(alTail(el)) == nil) {
				panic("Sandbox improper list in code position")
			} else {
				return xaSbCheckQqVec(
					rest,
					d,
					qqd,
					qstk,
					alCons(alCons(nth(1, el), (d + 1)), astk),
					(nodes + 2),
					(qcnt + 1),
				)
			}
		} else {
			return xaSbCheckQqVec(
				rest,
				d,
				qqd,
				alCons([]any{el, (d + 1), qqd}, qstk),
				astk,
				(nodes + 1),
				(qcnt + 1),
			)
		}
	}
}

// Sandbox AST quota validator for `quasiquote` templates that bounds literal nodes while queueing depth-0 unquotes.
func xaSbCheckQqLoop(qstk any, astk any, nodes any, qcnt any) any {
	if (qcnt > 4096) {
		panic("Sandbox quoted literal too large")
	} else if (nodes > 32768) {
		panic("Sandbox AST node limit exceeded")
	} else if (qstk == nil) {
		return alCons(astk, nodes)
	} else {
		top := alHead(qstk)
		rem := alTail(qstk)
		val := nth(0, top)
		d := nth(1, top)
		qqd := nth(2, top)
		if (d > 128) {
			panic("Sandbox AST depth limit exceeded")
		} else if (pairp(val) == nil) {
			return xaSbCheckQqLoop(rem, astk, (nodes + 1), qcnt)
		} else {
			hd := alHead(val)
			tl := alTail(val)
			if (symbolp(hd) && alEqual(stringDowncase(alStr(hd)), "__xa_vec_lit")) {
				return xaSbCheckQqVec(tl, d, qqd, rem, astk, (nodes + 1), (qcnt + 1))
			} else if (symbolp(hd) && alEqual(stringDowncase(alStr(hd)), "unquote")) {
				if (xaQqOneArgP(tl) == nil) {
					panic("Sandbox improper list in code position")
				} else if alEqual(qqd, 0) {
					return xaSbCheckQqLoop(rem, alCons(alCons(alHead(tl), (d + 1)), astk), (nodes + 2), qcnt)
				} else {
					return xaSbCheckQqLoop(
						alCons([]any{alHead(tl), (d + 1), (qqd - 1)}, rem),
						astk,
						(nodes + 1),
						(qcnt + 1),
					)
				}
			} else if (symbolp(hd) && alEqual(stringDowncase(alStr(hd)), "unquote-splicing")) {
				if (xaQqOneArgP(tl) == nil) {
					panic("Sandbox improper list in code position")
				} else if alEqual(qqd, 0) {
					panic("unquote-splicing (,@) only valid inside list quasiquote")
				} else {
					return xaSbCheckQqLoop(
						alCons([]any{alHead(tl), (d + 1), (qqd - 1)}, rem),
						astk,
						(nodes + 1),
						(qcnt + 1),
					)
				}
			} else if (symbolp(hd) && alEqual(stringDowncase(alStr(hd)), "quasiquote")) {
				if (xaQqOneArgP(tl) == nil) {
					panic("Sandbox improper list in code position")
				} else {
					return xaSbCheckQqLoop(
						alCons([]any{alHead(tl), (d + 1), (qqd + 1)}, rem),
						astk,
						(nodes + 1),
						(qcnt + 1),
					)
				}
			} else if (alEqual(qqd, 0) &&
				pairp(hd) &&
				symbolp(alHead(hd)) &&
				alEqual(stringDowncase(alStr(alHead(hd))), "unquote-splicing")) {
				if (xaQqOneArgP(alTail(hd)) == nil) {
					panic("Sandbox improper list in code position")
				} else {
					return xaSbCheckQqLoop(
						alCons([]any{tl, d, 0}, rem),
						alCons(alCons(nth(1, hd), (d + 1)), astk),
						(nodes + 2),
						(qcnt + 1),
					)
				}
			} else {
				s1 := alCons([]any{tl, d, qqd}, rem)
				return xaSbCheckQqLoop(alCons([]any{hd, (d + 1), qqd}, s1), astk, (nodes + 1), (qcnt + 1))
			}
		}
	}
}

// Pushes a proper list's elements onto the sandbox AST check stack while enforcing the 32,768-node budget.
func xaSbPushListChecked(xs any, depth any, stk any, nodes any) any {
	if (nodes > 32768) {
		panic("Sandbox AST node limit exceeded")
	} else if (xs == nil) {
		return alCons(stk, nodes)
	} else if (pairp(xs) == nil) {
		panic("Sandbox improper list in code position")
	} else {
		return xaSbPushListChecked(alTail(xs), depth, alCons(alCons(alHead(xs), depth), stk), (nodes + 1))
	}
}

// Validates type/struct declaration subtrees against sandbox proper-list, depth (<=128), and total node limits.
func xaSbCheckDeclLoop(dstk any, nodes any) any {
	if (nodes > 32768) {
		panic("Sandbox AST node limit exceeded")
	} else if (dstk == nil) {
		return nodes
	} else {
		top := alHead(dstk)
		rem := alTail(dstk)
		node := alHead(top)
		d := alTail(top)
		if (d > 128) {
			panic("Sandbox AST depth limit exceeded")
		} else if (pairp(node) == nil) {
			return xaSbCheckDeclLoop(rem, (nodes + 1))
		} else {
			pr := xaSbPushListChecked(node, (d + 1), rem, (nodes + 1))
			return xaSbCheckDeclLoop(alHead(pr), alTail(pr))
		}
	}
}

// Validates `let`/`let*` bindings and optional type annotations under sandbox AST depth and node caps.
func xaSbCheckLetBnds(bnds any, depth any, stk any, nodes any) any {
	if (nodes > 32768) {
		panic("Sandbox AST node limit exceeded")
	} else if (bnds == nil) {
		return alCons(stk, nodes)
	} else if (pairp(bnds) == nil) {
		panic("Sandbox improper list in code position")
	} else {
		b := alHead(bnds)
		if ((pairp(b) == nil) || (pairp(alTail(b)) == nil) || (!(alTail(alTail(b)) == nil))) {
			panic("Sandbox improper list in code position")
		} else {
			lhs := alHead(b)
			rhs := nth(1, b)
			if symbolp(lhs) {
				return xaSbCheckLetBnds(alTail(bnds), depth, alCons(alCons(rhs, (depth + 2)), stk), (nodes + 2))
			} else if (pairp(lhs) && symbolp(alHead(lhs)) && pairp(alTail(lhs)) && (alTail(alTail(lhs)) == nil)) {
				nn := xaSbCheckDeclLoop([]any{alCons(nth(1, lhs), (depth + 2))}, (nodes + 2))
				return xaSbCheckLetBnds(alTail(bnds), depth, alCons(alCons(rhs, (depth + 2)), stk), nn)
			} else {
				panic("Sandbox improper list in code position")
			}
		}
	}
}

// Validates `cond` clause shapes and charges their subexpressions to the sandbox AST node budget.
func xaSbCheckCondCls(cls any, depth any, stk any, nodes any) any {
	if (nodes > 32768) {
		panic("Sandbox AST node limit exceeded")
	} else if (cls == nil) {
		return alCons(stk, nodes)
	} else if (pairp(cls) == nil) {
		panic("Sandbox improper list in code position")
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			panic("Sandbox improper list in code position")
		} else {
			pr := xaSbPushListChecked(cl, (depth + 2), stk, (nodes + 1))
			return xaSbCheckCondCls(alTail(cls), depth, alHead(pr), alTail(pr))
		}
	}
}

// Validates `case` key datums as quoted literals and queues clause bodies under sandbox AST caps.
func xaSbCheckCaseCls(cls any, depth any, stk any, nodes any) any {
	if (nodes > 32768) {
		panic("Sandbox AST node limit exceeded")
	} else if (cls == nil) {
		return alCons(stk, nodes)
	} else if (pairp(cls) == nil) {
		panic("Sandbox improper list in code position")
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			panic("Sandbox improper list in code position")
		} else {
			nn := xaSbCheckQuoted(alHead(cl), (depth + 2), (nodes + 1))
			pr := xaSbPushListChecked(alTail(cl), (depth + 2), stk, nn)
			return xaSbCheckCaseCls(alTail(cls), depth, alHead(pr), alTail(pr))
		}
	}
}

// Pushes pattern constructor arguments onto the sandbox pattern-complexity stack while counting `or` arity.
func xaSbPushPatArgs(xs any, depth any, ordepth any, pstk any, nodes any, arms any) any {
	if (nodes > 32768) {
		panic("Sandbox AST node limit exceeded")
	} else if (xs == nil) {
		return []any{pstk, nodes, arms}
	} else if (pairp(xs) == nil) {
		panic("Sandbox improper list in code position")
	} else {
		return xaSbPushPatArgs(
			alTail(xs),
			depth,
			ordepth,
			alCons([]any{alHead(xs), depth, ordepth}, pstk),
			(nodes + 1),
			(arms + 1),
		)
	}
}

// Enforces sandbox limits on match patterns: depth <=128, `or` arity <=16, `or` nesting <=4, and Cartesian
// product <=64.
func xaSbCheckPatLoop(pstk any, nodes any, orprod any) any {
	if (nodes > 32768) {
		panic("Sandbox AST node limit exceeded")
	} else if (pstk == nil) {
		return alCons(nodes, orprod)
	} else {
		top := alHead(pstk)
		rem := alTail(pstk)
		pat := nth(0, top)
		d := nth(1, top)
		od := nth(2, top)
		if (d > 128) {
			panic("Sandbox AST depth limit exceeded")
		} else if (pairp(pat) == nil) {
			return xaSbCheckPatLoop(rem, (nodes + 1), orprod)
		} else {
			hd := alHead(pat)
			if symbolp(hd) {
				hn := stringDowncase(alStr(hd))
				if alEqual(hn, "quote") {
					if ((pairp(alTail(pat)) == nil) || (!(alTail(alTail(pat)) == nil))) {
						panic("Sandbox improper list in code position")
					} else {
						nn := xaSbCheckQuoted(nth(1, pat), (d + 1), (nodes + 1))
						return xaSbCheckPatLoop(rem, nn, orprod)
					}
				} else if alEqual(hn, "__xa_vec_lit") {
					_ok := xaSbCheckProperList(alTail(pat), 4096)
					nn := xaSbCheckQuoted(alTail(pat), (d + 1), (nodes + 1))
					return xaSbCheckPatLoop(rem, nn, orprod)
				} else if alEqual(hn, "or") {
					nod := (od + 1)
					pr := xaSbPushPatArgs(alTail(pat), (d + 1), nod, rem, (nodes + 1), 0)
					arms := nth(2, pr)
					mult := func() any { if (arms > 1) { return arms }; return 1 }()
					nprod := (orprod * mult)
					if ((arms > 16) || (nod > 4) || (nprod > 64)) {
						panic("Sandbox match complexity limit exceeded: pattern or-expansion limit exceeded")
					} else {
						return xaSbCheckPatLoop(alHead(pr), nth(1, pr), nprod)
					}
				} else {
					pr := xaSbPushPatArgs(alTail(pat), (d + 1), od, rem, (nodes + 1), 0)
					return xaSbCheckPatLoop(alHead(pr), nth(1, pr), orprod)
				}
			} else {
				pr := xaSbPushPatArgs(pat, (d + 1), od, rem, (nodes + 1), 0)
				return xaSbCheckPatLoop(alHead(pr), nth(1, pr), orprod)
			}
		}
	}
}

// Validates all `match` clauses under sandbox pattern-expansion (total product <=256) and AST node caps.
func xaSbCheckMatchCls(cls any, depth any, stk any, nodes any, ormult any) any {
	if (nodes > 32768) {
		panic("Sandbox AST node limit exceeded")
	} else if (cls == nil) {
		return []any{stk, nodes, ormult}
	} else if (pairp(cls) == nil) {
		panic("Sandbox improper list in code position")
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			panic("Sandbox improper list in code position")
		} else {
			ppr := xaSbCheckPatLoop([]any{[]any{alHead(cl), (depth + 2), 0}}, (nodes + 1), 1)
			nn := alHead(ppr)
			nm := func() any { if (alTail(ppr) > 1) { return (ormult + alTail(ppr)) }; return ormult }()
			if (nm > 256) {
				panic("Sandbox match complexity limit exceeded")
			} else {
				pr := xaSbPushListChecked(alTail(cl), (depth + 2), stk, nn)
				return xaSbCheckMatchCls(alTail(cls), depth, alHead(pr), alTail(pr), nm)
			}
		}
	}
}

// Validates `recv-match` patterns, `:when` guards, bodies, and `:after` arms under sandbox complexity limits.
func xaSbCheckRecvCls(cls any, depth any, stk any, nodes any, ormult any) any {
	if (nodes > 32768) {
		panic("Sandbox AST node limit exceeded")
	} else if (cls == nil) {
		return []any{stk, nodes, ormult}
	} else if (pairp(cls) == nil) {
		panic("Sandbox improper list in code position")
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			panic("Sandbox improper list in code position")
		} else {
			pat := alHead(cl)
			if (pairp(pat) && symbolp(alHead(pat)) && alEqual(stringDowncase(alStr(alHead(pat))), ":after")) {
				pr1 := xaSbPushListChecked(alTail(pat), (depth + 2), stk, (nodes + 1))
				pr2 := xaSbPushListChecked(alTail(cl), (depth + 2), alHead(pr1), alTail(pr1))
				return xaSbCheckRecvCls(alTail(cls), depth, alHead(pr2), alTail(pr2), ormult)
			} else {
				ppr := xaSbCheckPatLoop([]any{[]any{pat, (depth + 2), 0}}, (nodes + 1), 1)
				nn := alHead(ppr)
				nm := func() any { if (alTail(ppr) > 1) { return (ormult + alTail(ppr)) }; return ormult }()
				if (nm > 256) {
					panic("Sandbox match complexity limit exceeded")
				} else {
					rest := alTail(cl)
					exprs := func() any { if (pairp(rest) && symbolp(alHead(rest)) && alEqual(stringDowncase(alStr(alHead(rest))), ":when")) { return alTail(rest) }; return rest }()
					pr := xaSbPushListChecked(exprs, (depth + 2), stk, nn)
					return xaSbCheckRecvCls(alTail(cls), depth, alHead(pr), alTail(pr), nm)
				}
			}
		}
	}
}

// Validates typed `lambda`/`bind`/`mv-let` binders (bare symbols or 2-element `(sym Type)` pairs) under sandbox AST limits.
func xaSbCheckLamParams(ps any, depth any, nodes any) any {
	if (nodes > 32768) {
		panic("Sandbox AST node limit exceeded")
	} else if (ps == nil) {
		return nodes
	} else if (pairp(ps) == nil) {
		panic("Sandbox improper list in code position")
	} else {
		p := alHead(ps)
		if symbolp(p) {
			return xaSbCheckLamParams(alTail(ps), depth, (nodes + 1))
		} else if (pairp(p) && symbolp(alHead(p)) && pairp(alTail(p)) && (alTail(alTail(p)) == nil)) {
			nn := xaSbCheckDeclLoop([]any{alCons(nth(1, p), (depth + 2))}, (nodes + 1))
			return xaSbCheckLamParams(alTail(ps), depth, nn)
		} else {
			panic("Sandbox improper list in code position")
		}
	}
}

// Validates typed `defun` parameters (including optional type expressions and refinement predicates) under
// sandbox caps.
func xaSbCheckTypedParams(ps any, depth any, nodes any) any {
	if (nodes > 32768) {
		panic("Sandbox AST node limit exceeded")
	} else if (ps == nil) {
		return nodes
	} else if (pairp(ps) == nil) {
		panic("Sandbox improper list in code position")
	} else {
		p := alHead(ps)
		if symbolp(p) {
			return xaSbCheckTypedParams(alTail(ps), depth, (nodes + 1))
		} else if (pairp(p) && symbolp(alHead(p)) && pairp(alTail(p))) {
			if (alTail(alTail(p)) == nil) {
				nn := xaSbCheckDeclLoop([]any{alCons(nth(1, p), (depth + 2))}, (nodes + 1))
				return xaSbCheckTypedParams(alTail(ps), depth, nn)
			} else if (alTail(alTail(alTail(p))) == nil) {
				nn := xaSbCheckDeclLoop([]any{alCons(nth(1, p), (depth + 2))}, (nodes + 1))
				nn2 := xaSbAstLoop([]any{alCons(nth(2, p), (depth + 2))}, nn, 0)
				return xaSbCheckTypedParams(alTail(ps), depth, nn2)
			} else {
				panic("Sandbox improper list in code position")
			}
		} else {
			panic("Sandbox improper list in code position")
		}
	}
}

// Ensures sandboxed `data` declarations do not define ADT variants shadowing `xa-std-*` or `__xa_*` names.
func xaSbCheckDataVars(vs any) any {
	if (vs == nil) {
		return true
	} else if (pairp(vs) == nil) {
		panic("Sandbox improper list in code position")
	} else {
		v := alHead(vs)
		vn := func() any {
			if symbolp(v) {
				return alStr(v)
			} else if (pairp(v) && symbolp(alHead(v))) {
				return alStr(alHead(v))
			} else {
				return ""
			}
		}()
		if ((alLen(vn) > 0) && alTruthy(xaSbStdOrIntNameP(vn))) {
			panic("Sandbox forbids redefining stdlib/internal functions")
		} else {
			return xaSbCheckDataVars(alTail(vs))
		}
	}
}

// Per-special-form sandbox AST validator checking proper-list shapes, stdlib redefinition bans, and complexity caps.
func xaSbAstForm(hd any, hn any, args any, depth any, rem any, nodes any, ormult any) any {
	if alEqual(hn, "quote") {
		if ((pairp(args) == nil) || (!(alTail(args) == nil))) {
			panic("Sandbox improper list in code position")
		} else {
			nn := xaSbCheckQuoted(alHead(args), (depth + 1), nodes)
			return xaSbAstLoop(rem, nn, ormult)
		}
	} else if alEqual(hn, "quasiquote") {
		if ((pairp(args) == nil) || (!(alTail(args) == nil))) {
			panic("Sandbox improper list in code position")
		} else {
			qpr := xaSbCheckQqLoop([]any{[]any{alHead(args), (depth + 1), 0}}, rem, (nodes + 1), 0)
			return xaSbAstLoop(alHead(qpr), alTail(qpr), ormult)
		}
	} else if alEqual(hn, "__xa_vec_lit") {
		_ok := xaSbCheckProperList(args, 4096)
		nn := xaSbCheckQuoted(args, (depth + 1), nodes)
		return xaSbAstLoop(rem, nn, ormult)
	} else if (alEqual(hn, "let") || alEqual(hn, "let*")) {
		if (pairp(args) == nil) {
			panic("Sandbox improper list in code position")
		} else {
			bpr := xaSbCheckLetBnds(alHead(args), depth, rem, nodes)
			pr := xaSbPushListChecked(alTail(args), (depth + 1), alHead(bpr), alTail(bpr))
			return xaSbAstLoop(alHead(pr), alTail(pr), ormult)
		}
	} else if alEqual(hn, "cond") {
		pr := xaSbCheckCondCls(args, depth, rem, nodes)
		return xaSbAstLoop(alHead(pr), alTail(pr), ormult)
	} else if alEqual(hn, "case") {
		if (pairp(args) == nil) {
			panic("Sandbox improper list in code position")
		} else {
			cpr := xaSbCheckCaseCls(
				alTail(args),
				depth,
				alCons(alCons(alHead(args), (depth + 1)), rem),
				(nodes + 1),
			)
			return xaSbAstLoop(alHead(cpr), alTail(cpr), ormult)
		}
	} else if alEqual(hn, "match") {
		if (pairp(args) == nil) {
			panic("Sandbox improper list in code position")
		} else {
			mpr := xaSbCheckMatchCls(
				alTail(args),
				depth,
				alCons(alCons(alHead(args), (depth + 1)), rem),
				(nodes + 1),
				ormult,
			)
			return xaSbAstLoop(nth(0, mpr), nth(1, mpr), nth(2, mpr))
		}
	} else if alEqual(hn, "recv-match") {
		rpr := xaSbCheckRecvCls(args, depth, rem, (nodes + 1), ormult)
		return xaSbAstLoop(nth(0, rpr), nth(1, rpr), nth(2, rpr))
	} else if alEqual(hn, "lambda") {
		if (pairp(args) == nil) {
			panic("Sandbox improper list in code position")
		} else {
			nn := xaSbCheckLamParams(alHead(args), depth, nodes)
			lh := xaParseLambdaHdr(args)
			rn := func() any { if alTruthy(nth(2, lh)) { return xaSbCheckDeclLoop([]any{alCons(nth(3, lh), (depth + 1))}, nn) }; return nn }()
			pr := xaSbPushListChecked(nth(4, lh), (depth + 1), rem, rn)
			return xaSbAstLoop(alHead(pr), alTail(pr), ormult)
		}
	} else if (alEqual(hn, "mv-let") || alEqual(hn, "bind")) {
		if (pairp(args) == nil) {
			panic("Sandbox improper list in code position")
		} else {
			nn := xaSbCheckLamParams(alHead(args), depth, nodes)
			pr := xaSbPushListChecked(alTail(args), (depth + 1), rem, nn)
			return xaSbAstLoop(alHead(pr), alTail(pr), ormult)
		}
	} else if (alEqual(hn, "defun") ||
		alEqual(hn, "def") ||
		alEqual(hn, "def-") ||
		alEqual(hn, "defun-local")) {
		fn0 := func() any { if pairp(args) { return xaDefHdrName(alHead(args)) }; return nil }()
		if ((pairp(args) == nil) || (fn0 == nil) || (pairp(alTail(args)) == nil)) {
			panic("Sandbox improper list in code position")
		} else if alTruthy(xaSbStdOrIntNameP(alStr(fn0))) {
			panic("Sandbox forbids redefining stdlib/internal functions")
		} else {
			hn0 := func() any { if pairp(alHead(args)) { return xaSbCheckDeclLoop([]any{alCons(alHead(args), (depth + 1))}, (nodes + 1)) }; return (nodes + 1) }()
			pn := xaSbCheckTypedParams(nth(1, args), depth, hn0)
			rest := alTail(alTail(args))
			if alTruthy(xaDefunHasRetP(rest)) {
				rn := xaSbCheckDeclLoop([]any{alCons(nth(1, rest), (depth + 1))}, pn)
				pr := xaSbPushListChecked(alTail(alTail(rest)), (depth + 1), rem, rn)
				return xaSbAstLoop(alHead(pr), alTail(pr), ormult)
			} else {
				pr := xaSbPushListChecked(rest, (depth + 1), rem, pn)
				return xaSbAstLoop(alHead(pr), alTail(pr), ormult)
			}
		}
	} else if alEqual(hn, "defvar") {
		if ((pairp(args) == nil) || (symbolp(alHead(args)) == nil)) {
			panic("Sandbox improper list in code position")
		} else if alTruthy(xaSbStdOrIntNameP(alStr(alHead(args)))) {
			panic("Sandbox forbids redefining stdlib/internal functions")
		} else {
			pr := xaSbPushListChecked(alTail(args), (depth + 1), rem, (nodes + 1))
			return xaSbAstLoop(alHead(pr), alTail(pr), ormult)
		}
	} else if (alEqual(hn, "defstruct") ||
		alEqual(hn, "struct") ||
		alEqual(hn, "data") ||
		alEqual(hn, "type")) {
		if ((pairp(args) == nil) ||
			((symbolp(alHead(args)) == nil) && (!(pairp(alHead(args)) && symbolp(alHead(alHead(args))))))) {
			panic("Sandbox improper list in code position")
		} else {
			tn0 := func() any { if symbolp(alHead(args)) { return alHead(args) }; return alHead(alHead(args)) }()
			if alTruthy(xaSbStdOrIntNameP(alStr(tn0))) {
				panic("Sandbox forbids redefining stdlib/internal functions")
			} else {
				_dok := func() any { if alEqual(hn, "data") { return xaSbCheckDataVars(alTail(args)) }; return true }()
				dpr := xaSbPushListChecked(
					func() any { if pairp(alHead(args)) { return args }; return alTail(args) }(),
					(depth + 1),
					nil,
					(nodes + 1),
				)
				nn := xaSbCheckDeclLoop(alHead(dpr), alTail(dpr))
				return xaSbAstLoop(rem, nn, ormult)
			}
		}
	} else {
		pr := xaSbPushListChecked(args, (depth + 1), rem, nodes)
		return xaSbAstLoop(alHead(pr), alTail(pr), ormult)
	}
}

// Explicit-stack sandbox AST validation driver enforcing max depth (128), max nodes (32,768), and match expansion caps.
func xaSbAstLoop(stk any, nodes any, ormult any) any {
	if (nodes > 32768) {
		panic("Sandbox AST node limit exceeded")
	} else if (stk == nil) {
		return nodes
	} else {
		top := alHead(stk)
		rem := alTail(stk)
		node := alHead(top)
		depth := alTail(top)
		if (depth > 128) {
			panic("Sandbox AST depth limit exceeded")
		} else if (pairp(node) == nil) {
			return xaSbAstLoop(rem, nodes, ormult)
		} else {
			hd := alHead(node)
			if symbolp(hd) {
				return xaSbAstForm(hd, stringDowncase(alStr(hd)), alTail(node), depth, rem, nodes, ormult)
			} else {
				pr := xaSbPushListChecked(node, (depth + 1), rem, nodes)
				return xaSbAstLoop(alHead(pr), alTail(pr), ormult)
			}
		}
	}
}

// Entry point validating raw user forms against all sandbox AST resource and redefinition invariants.
func xaSbValidateAst(forms any) any {
	init := xaSbPushListChecked(forms, 0, nil, 0)
	return xaSbAstLoop(alHead(init), alTail(init), 0)
}

// Pushes expressions tagged with lexical bound-var set and top-level flag onto the `--pure` syntax check stack.
func xaPurePushItems(xs any, bnd any, istop any, stk any) any {
	if (xs == nil) {
		return stk
	} else {
		return xaPurePushItems(alTail(xs), bnd, istop, alCons([]any{alHead(xs), bnd, istop}, stk))
	}
}

// Extracts parameter symbol names (from bare or typed specs) to extend lexical scope during `--pure` checking.
func xaPureParamNames(ps any, acc any) any {
	if (pairp(ps) == nil) {
		return reverse(acc)
	} else {
		p := alHead(ps)
		sym0 := func() any { if pairp(p) { return alHead(p) }; return p }()
		nacc := func() any { if symbolp(sym0) { return alCons(sym0, acc) }; return acc }()
		return xaPureParamNames(alTail(ps), nacc)
	}
}

// Queues parameter refinement predicates onto the `--pure` syntax check stack under the function's parameter scope.
func xaPurePushParamPreds(ps any, bnd any, stk any) any {
	if (ps == nil) {
		return stk
	} else {
		p := alHead(ps)
		ns := func() any { if (pairp(p) && pairp(alTail(p)) && pairp(alTail(alTail(p)))) { return alCons([]any{nth(2, p), bnd, nil}, stk) }; return stk }()
		return xaPurePushParamPreds(alTail(ps), bnd, ns)
	}
}

// Queues `let`/`par-let` initializer RHSs under outer scope and body forms under the extended lexical scope.
func xaPurePushLet(bnds any, bnd any, body any, stk any, acc any) any {
	if (bnds == nil) {
		return xaPurePushItems(body, xaSymSetAddList(acc, bnd), nil, stk)
	} else {
		b := alHead(bnds)
		if (pairp(b) && pairp(alTail(b))) {
			bv := xaMacBndVar(b)
			nacc := func() any { if symbolp(bv) { return alCons(bv, acc) }; return acc }()
			return xaPurePushLet(alTail(bnds), bnd, body, alCons([]any{nth(1, b), bnd, nil}, stk), nacc)
		} else {
			return xaPurePushLet(alTail(bnds), bnd, body, stk, acc)
		}
	}
}

// Queues `let*` initializer RHSs sequentially with incrementally extended lexical scope before checking the body.
func xaPurePushLetstar(bnds any, bnd any, body any, stk any) any {
	if (bnds == nil) {
		return xaPurePushItems(body, bnd, nil, stk)
	} else {
		b := alHead(bnds)
		if (pairp(b) && pairp(alTail(b))) {
			bv := xaMacBndVar(b)
			nbnd := func() any { if symbolp(bv) { return xaAvlPut(alStr(bv), true, bnd) }; return bnd }()
			return xaPurePushLetstar(alTail(bnds), nbnd, body, alCons([]any{nth(1, b), bnd, nil}, stk))
		} else {
			return xaPurePushLetstar(alTail(bnds), bnd, body, stk)
		}
	}
}

// Queues all test and body subforms of `cond` clauses onto the `--pure` syntax check stack.
func xaPurePushCond(cls any, bnd any, stk any) any {
	if (cls == nil) {
		return stk
	} else {
		cl := alHead(cls)
		ns := func() any { if pairp(cl) { return xaPurePushItems(cl, bnd, nil, stk) }; return stk }()
		return xaPurePushCond(alTail(cls), bnd, ns)
	}
}

// Queues `case` clause body expressions for `--pure` syntax checking while skipping datum keys.
func xaPurePushCase(cls any, bnd any, stk any) any {
	if (cls == nil) {
		return stk
	} else {
		cl := alHead(cls)
		ns := func() any { if pairp(cl) { return xaPurePushItems(alTail(cl), bnd, nil, stk) }; return stk }()
		return xaPurePushCase(alTail(cls), bnd, ns)
	}
}

// Queues `match`/`recv-match` clause guards, bodies, and `:after` timeouts with pattern-bound variables in scope.
func xaPurePushMatch(cls any, bnd any, isrecv any, stk any) any {
	if (cls == nil) {
		return stk
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			return xaPurePushMatch(alTail(cls), bnd, isrecv, stk)
		} else {
			pat := alHead(cl)
			crest := alTail(cl)
			if (alTruthy(isrecv) &&
				pairp(pat) &&
				symbolp(alHead(pat)) &&
				alEqual(stringDowncase(alStr(alHead(pat))), ":after")) {
				s1 := func() any { if pairp(alTail(pat)) { return alCons([]any{nth(1, pat), bnd, nil}, stk) }; return stk }()
				return xaPurePushMatch(alTail(cls), bnd, isrecv, xaPurePushItems(crest, bnd, nil, s1))
			} else {
				pvs := xaMacAvlValsStk([]any{xaMacPatFlatVarsLoop([]any{pat}, nil, nil, nil)}, nil)
				pbnd := xaSymSetAddList(pvs, bnd)
				exprs := func() any {
					if (pairp(crest) &&
						symbolp(alHead(crest)) &&
						alEqual(stringDowncase(alStr(alHead(crest))), ":when")) {
						return alTail(crest)
					} else {
						return crest
					}
				}()
				return xaPurePushMatch(alTail(cls), bnd, isrecv, xaPurePushItems(exprs, pbnd, nil, stk))
			}
		}
	}
}

// Recognizes declarative top-level forms (`import`, `export`, `struct`, `data`, internal metas) skipped by
// `--pure` checking.
func xaPureTopSkipP(hn any) any {
	return (alEqual(hn, "import") ||
		alEqual(hn, "export") ||
		alEqual(hn, "extern-c") ||
		alEqual(hn, "export-c") ||
		alEqual(hn, "defstruct") ||
		alEqual(hn, "struct") ||
		alEqual(hn, "data") ||
		alEqual(hn, "type") ||
		alEqual(hn, "__xa_struct_meta") ||
		alEqual(hn, "__xa_data_meta") ||
		alEqual(hn, "__xa_type_meta") ||
		alEqual(hn, "__xa_mod_priv_meta"))
}

// Explicit-stack `--pure` syntax gate rejecting imperative forms (`defvar`, `setq`, `while`) and typed
// `lambda`/`bind` params.
func xaPureSyntaxLoop(stk any) any {
	if (stk == nil) {
		return true
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		expr := nth(0, it)
		bnd := nth(1, it)
		istop := nth(2, it)
		if (pairp(expr) == nil) {
			return xaPureSyntaxLoop(rem)
		} else {
			hd := alHead(expr)
			args := alTail(expr)
			if (symbolp(hd) == nil) {
				return xaPureSyntaxLoop(xaPurePushItems(expr, bnd, nil, rem))
			} else {
				raw := alStr(hd)
				hn := stringDowncase(raw)
				if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
					return xaPureSyntaxLoop(rem)
				} else if alEqual(hn, "quasiquote") {
					if (pairp(args) && (alTail(args) == nil)) {
						return xaPureSyntaxLoop(alCons([]any{xaQqExpandArgs(args), bnd, nil}, rem))
					} else {
						return xaPureSyntaxLoop(rem)
					}
				} else if (alTruthy(istop) && alEqual(hn, "defmacro")) {
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil) || (pairp(alTail(alTail(args))) == nil)) {
						return xaPureSyntaxLoop(rem)
					} else {
						return xaPureSyntaxLoop(xaPurePushItems(alTail(alTail(args)), bnd, nil, rem))
					}
				} else if (alTruthy(istop) && alEqual(hn, "module")) {
					if (pairp(args) && pairp(alTail(args))) {
						return xaPureSyntaxLoop(xaPurePushItems(alTail(args), bnd, true, rem))
					} else {
						return xaPureSyntaxLoop(rem)
					}
				} else if (alTruthy(istop) && alEqual(hn, "__xa_mod_top")) {
					if (pairp(args) && pairp(alTail(args))) {
						return xaPureSyntaxLoop(alCons([]any{nth(1, args), bnd, true}, rem))
					} else {
						return xaPureSyntaxLoop(rem)
					}
				} else if (alTruthy(istop) && alTruthy(xaPureTopSkipP(hn))) {
					return xaPureSyntaxLoop(rem)
				} else if alEqual(hn, "defvar") {
					panic("Pure error: Alien is strictly pure; defvar is not supported")
				} else if alEqual(hn, "setq") {
					panic("Pure error: Alien is strictly pure; setq is not supported")
				} else if alEqual(hn, "while") {
					panic("Pure error: Alien is strictly pure; while is not supported")
				} else if (alEqual(hn, "defun") ||
					alEqual(hn, "defun-local") ||
					alEqual(hn, "def") ||
					alEqual(hn, "def-")) {
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil) || (pairp(alTail(alTail(args))) == nil)) {
						return xaPureSyntaxLoop(rem)
					} else {
						ps := nth(1, args)
						fntps := func() any { if pairp(alHead(args)) { return xaStrListToAvl(nth(2, xaParseFnHdr(alHead(args), "Function error")), nil) }; return nil }()
						nbnd := xaSymSetAddList(xaPureParamNames(ps, nil), bnd)
						sig := xaSplitDefunSig(alTail(alTail(args)))
						s1 := xaPurePushItems(nth(4, sig), nbnd, nil, xaPurePushParamPreds(ps, nbnd, rem))
						sp := func() any { if (alTruthy(alHead(sig)) && pairp(nth(1, sig))) { return xaSplitRetRefinementTp(nth(1, sig), nil, nil, fntps) }; return alCons(nil, nil) }()
						s2 := func() any { if (alTail(sp) == nil) { return s1 }; return alCons([]any{alTail(sp), xaAvlPut("result", true, nbnd), nil}, s1) }()
						return xaPureSyntaxLoop(s2)
					}
				} else if (alEqual(hn, "let") || alEqual(hn, "par-let")) {
					if (pairp(args) == nil) {
						return xaPureSyntaxLoop(rem)
					} else if alTruthy(xaProperListP(alHead(args))) {
						return xaPureSyntaxLoop(xaPurePushLet(alHead(args), bnd, alTail(args), rem, nil))
					} else {
						return xaPureSyntaxLoop(xaPurePushItems(args, bnd, nil, rem))
					}
				} else if alEqual(hn, "let*") {
					if (pairp(args) == nil) {
						return xaPureSyntaxLoop(rem)
					} else {
						return xaPureSyntaxLoop(xaPurePushLetstar(alHead(args), bnd, alTail(args), rem))
					}
				} else if (alEqual(hn, "mv-let") || alEqual(hn, "bind")) {
					if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
						return xaPureSyntaxLoop(rem)
					} else {
						nbnd := xaSymSetAddList(xaPureParamNames(xaPureIdChk(alHead(args)), nil), bnd)
						return xaPureSyntaxLoop(alCons([]any{nth(1, args), bnd, nil}, xaPurePushItems(alTail(alTail(args)), nbnd, nil, rem)))
					}
				} else if alEqual(hn, "lambda") {
					if (pairp(args) == nil) {
						return xaPureSyntaxLoop(rem)
					} else {
						_idok := xaPureIdChk(alHead(args))
						lh := xaParseLambdaHdr(args)
						_retok := func() any { if (alTruthy(nth(2, lh)) && alTruthy(xaLamRetHasUniqP(nth(3, lh)))) { return func() any { panic("Type error: uniqueness annotation ! is not supported in lambda return type") }() }; return true }()
						nbnd := xaSymSetAddList(nth(1, lh), bnd)
						return xaPureSyntaxLoop(xaPurePushItems(nth(4, lh), nbnd, nil, rem))
					}
				} else if alEqual(hn, "cond") {
					return xaPureSyntaxLoop(xaPurePushCond(args, bnd, rem))
				} else if alEqual(hn, "case") {
					if (pairp(args) == nil) {
						return xaPureSyntaxLoop(rem)
					} else {
						return xaPureSyntaxLoop(alCons([]any{alHead(args), bnd, nil}, xaPurePushCase(alTail(args), bnd, rem)))
					}
				} else if alEqual(hn, "match") {
					if (pairp(args) == nil) {
						return xaPureSyntaxLoop(rem)
					} else {
						return xaPureSyntaxLoop(alCons([]any{alHead(args), bnd, nil}, xaPurePushMatch(alTail(args), bnd, nil, rem)))
					}
				} else if alEqual(hn, "recv-match") {
					return xaPureSyntaxLoop(xaPurePushMatch(args, bnd, true, rem))
				} else {
					return xaPureSyntaxLoop(xaPurePushItems(args, bnd, nil, rem))
				}
			}
		}
	}
}

// Reports whether any binder in a `lambda`/`bind`/`mv-let` binder list carries a `(var Type)` annotation.
func xaPureTypedBinderP(ps any) any {
	if pairp(ps) {
		if pairp(alHead(ps)) {
			return true
		} else {
			return xaPureTypedBinderP(alTail(ps))
		}
	} else {
		return nil
	}
}

// Tail-recursive validator for `lambda`/`bind`/`mv-let` binder lists accepting bare non-nil symbols or 2-elem `(sym Type)` without `!` unique types.
func xaPureIdChkLoop(ps any) any {
	if (ps == nil) {
		return true
	} else if (pairp(ps) == nil) {
		panic("Malformed lambda/bind parameter specification")
	} else {
		p := alHead(ps)
		if (symbolp(p) && ((p == nil) == nil)) {
			return xaPureIdChkLoop(alTail(ps))
		} else if (pairp(p) &&
			alTruthy(xaProperListP(p)) &&
			symbolp(alHead(p)) &&
			((alHead(p) == nil) == nil) &&
			pairp(alTail(p)) &&
			(alTail(alTail(p)) == nil)) {
			if alTruthy(xaTypeIsUniqueP(nth(1, p))) {
				panic("Type error: uniqueness annotation ! is not supported in lambda/bind (unique typed parameters are not supported)")
			} else {
				return xaPureIdChkLoop(alTail(ps))
			}
		} else {
			panic("Malformed lambda/bind parameter specification")
		}
	}
}

// Validates `lambda`/`bind`/`mv-let` binder lists, allowing optional 2-elem `(var Type)` annotations while rejecting `!` unique types and malformed binders.
func xaPureIdChk(ps any) any {
	_ok := xaPureIdChkLoop(ps)
	return ps
}

// Post-alias-expansion twin of the `!` check in `xa-pure-id-chk-loop` for `lambda`/`bind`/`mv-let` binders, so a binder
// typed through `(type UV (!vec i64))` is rejected at every optimization level (and on every target) with the same message.
func xaChkBinderUniqLoop(ps any) any {
	if (pairp(ps) == nil) {
		return true
	} else if (pairp(alHead(ps)) &&
		pairp(alTail(alHead(ps))) &&
		alTruthy(xaTypeIsUniqueP(nth(1, alHead(ps))))) {
		panic("Type error: uniqueness annotation ! is not supported in lambda/bind (unique typed parameters are not supported)")
	} else {
		return xaChkBinderUniqLoop(alTail(ps))
	}
}

// Post-alias-expansion check rejecting `(values ...)` annotations on `lambda`/`bind`/`mv-let` binders even under
// `--no-typecheck`.
func xaChkBinderNotValuesLoop(ps any) any {
	if (pairp(ps) == nil) {
		return true
	} else if (pairp(alHead(ps)) && pairp(alTail(alHead(ps)))) {
		_ok := xaChkNotValuesType(nth(1, alHead(ps)))
		return xaChkBinderNotValuesLoop(alTail(ps))
	} else {
		return xaChkBinderNotValuesLoop(alTail(ps))
	}
}

// Post-alias-expansion validation for `lambda` headers: rejects `!` unique parameter or return annotations and
// `(values ...)` parameter annotations uniformly across optimization levels and `--no-typecheck`.
func xaChkLamHdrTypes(lh any) any {
	ps := nth(0, lh)
	_uq := xaChkBinderUniqLoop(ps)
	_nv := xaChkBinderNotValuesLoop(ps)
	if (alTruthy(nth(2, lh)) && alTruthy(xaLamRetHasUniqP(nth(3, lh)))) {
		panic("Type error: uniqueness annotation ! is not supported in lambda/bind")
	} else {
		return true
	}
}

// Entry point verifying that all user forms obey Alien's pure-functional syntax subset (`--pure`).
func xaCheckPureSyntax(forms any) any {
	return xaPureSyntaxLoop(xaPurePushItems(forms, nil, true, nil))
}

// Tests whether an ASCII byte is a valid leading character for a module name segment (`A-Z`, `a-z`, `_`).
func xaModAlphaP(c any) any {
	return (((c >= 65) && (c <= 90)) || ((c >= 97) && (c <= 122)) || alEqual(c, 95))
}

// Tests whether an ASCII byte is valid after the first character of a module name segment (alphanumeric, `_`, `-`).
func xaModRestP(c any) any {
	return alOr(xaModAlphaP(c), func() any { return (((c >= 48) && (c <= 57)) || alEqual(c, 45)) })
}

// Tail-recursive character check over positions `1..n-1` of a single module name or alias segment.
func xaModValidSegLoop(s any, i any, n any) any {
	if (i >= n) {
		return true
	} else if alTruthy(xaModRestP(alAt(s, i))) {
		return xaModValidSegLoop(s, (i + 1), n)
	} else {
		return nil
	}
}

// Validates a single module alias segment (1–64 chars, leading alpha/underscore, rest alphanumeric/`_`/`-`).
func xaModValidSegP(s any) any {
	return alAnd(
		stringp(s),
		func() any {
			return alAnd(
				(alLen(s) >= 1),
				func() any {
					return alAnd(
						(alLen(s) <= 64),
						func() any {
							return alAnd(xaModAlphaP(alAt(s, 0)), func() any { return xaModValidSegLoop(s, 1, alLen(s)) })
						},
					)
				},
			)
		},
	)
}

// Tail-recursive validator for dotted module names ensuring 1–8 non-empty valid segments separated by `.`.
func xaModValidNameLoop(s any, i any, n any, dotstart any, segCnt any) any {
	if (i >= n) {
		return ((i > dotstart) && (segCnt <= 8))
	} else {
		c := alAt(s, i)
		if alEqual(c, 46) {
			if (alEqual(i, dotstart) || (segCnt >= 8)) {
				return nil
			} else {
				return xaModValidNameLoop(s, (i + 1), n, (i + 1), (segCnt + 1))
			}
		} else if alEqual(i, dotstart) {
			if alTruthy(xaModAlphaP(c)) {
				return xaModValidNameLoop(s, (i + 1), n, dotstart, segCnt)
			} else {
				return nil
			}
		} else if alTruthy(xaModRestP(c)) {
			return xaModValidNameLoop(s, (i + 1), n, dotstart, segCnt)
		} else {
			return nil
		}
	}
}

// Validates a module name string (1–64 chars, 1–8 dot-separated identifier segments).
func xaModValidNameP(s any) any {
	return alAnd(
		stringp(s),
		func() any {
			return alAnd(
				(alLen(s) >= 1),
				func() any {
					return alAnd((alLen(s) <= 64), func() any { return xaModValidNameLoop(s, 0, alLen(s), 0, 1) })
				},
			)
		},
	)
}

// Tail-recursively locates the last `/` byte index in a symbol name (or `-1` if unqualified).
func xaModLastSlash(s any, i any, last any) any {
	if (i >= alLen(s)) {
		return last
	} else {
		return xaModLastSlash(
			s,
			(i + 1),
			func() any { if alEqual(alAt(s, i), 47) { return i }; return last }(),
		)
	}
}

// Fast-path scan checking whether top-level forms contain any `module` or `import` declarations.
func xaModHasFormsP(forms any) any {
	if (forms == nil) {
		return nil
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if (alEqual(hn, "module") || alEqual(hn, "import")) {
				return true
			} else {
				return xaModHasFormsP(alTail(forms))
			}
		} else {
			return xaModHasFormsP(alTail(forms))
		}
	}
}

// Validates that a declared or exported identifier is a symbol without `/` and returns its lowercased name.
func xaModCheckNoSlashSym(sym any, what any) any {
	if (symbolp(sym) == nil) {
		panic(alCat("Module error: expected identifier for ", what))
	} else {
		s := alStr(sym)
		if (stringFind(s, "/", 0) >= 0) {
			panic(alCat("Module error: identifier cannot contain '/': ", s))
		} else {
			return stringDowncase(s)
		}
	}
}

// Lowercase name of a `(trait (Name a) ...)` declaration inside a module, rejecting a hand-written `/`.
func xaModTraitDeclName(f any, mname any) any {
	hdr := func() any { if pairp(alTail(f)) { return nth(1, f) }; return nil }()
	if (pairp(hdr) && symbolp(alHead(hdr))) {
		return xaModCheckNoSlashSym(alHead(hdr), alCat("trait in module ", mname))
	} else {
		panic(alCat("Trait error: expected (trait (Name a) (method ((x a) ...) -> R) ...) in module ", mname))
	}
}

// Recognizes a Wave-T11 default method entry of a trait body, `(def le ((x a) (y a)) -> bool ...)` (also
// spelled `defun`), whose member name is its second element and not its head. A trait method is always a
// member of the trait, so the private `def-` and `defun-local` heads are not default method entries and
// `xa-tr-chk-trait-entry` rejects a trait that uses one.
func xaModTraitDefEntryP(m any) any {
	return alAnd(
		pairp(m),
		func() any {
			return alAnd(
				symbolp(alHead(m)),
				func() any {
					return alAnd(
						(!(alHead(m) == nil)),
						func() any {
							return alAnd(
								xaTrTraitDefHeadP(stringDowncase(alStr(alHead(m)))),
								func() any {
									return (pairp(alTail(m)) && symbolp(nth(1, m)) && (!(nth(1, m) == nil)))
								},
							)
						},
					)
				},
			)
		},
	)
}

// Lowercase method names a module trait declares, each a member of the module callable as `m/<method>`; a
// default method contributes its own name (`le`), never the `def` head that introduces it, so a defaulted
// method is exported, kept private and imported exactly as a declared one is. The `:super` clause and its
// operand name no method and are skipped; a malformed method is left for the trait validator to report.
func xaModTraitMethodNames(ms any, mname any, acc any) any {
	if (pairp(ms) == nil) {
		return reverse(acc)
	} else if alTruthy(xaTrSuperKwP(alHead(ms))) {
		return xaModTraitMethodNames(
			func() any { if pairp(alTail(ms)) { return alTail(alTail(ms)) }; return nil }(),
			mname,
			acc,
		)
	} else {
		m := alHead(ms)
		_pv := xaTrChkTraitEntry(m, alCat("in module ", mname))
		mh := func() any {
			if alTruthy(xaModTraitDefEntryP(m)) {
				return nth(1, m)
			} else if pairp(m) {
				return alHead(m)
			} else {
				return nil
			}
		}()
		return xaModTraitMethodNames(
			alTail(ms),
			mname,
			func() any { if (symbolp(mh) && (!(mh == nil))) { return alCons(xaModCheckNoSlashSym(mh, alCat("trait method in module ", mname)), acc) }; return acc }(),
		)
	}
}

// Registers a module trait and its methods in the module definition table, so they are qualified, exported,
// kept private and imported exactly as the module's functions and types are.
func xaModAddTraitDefs(names any, defmap any) any {
	if (names == nil) {
		return defmap
	} else {
		return xaModAddTraitDefs(alTail(names), xaAvlPut(alHead(names), true, defmap))
	}
}

// Maps each trait a module declares to its method names, so `(export Ord)` exports the trait's methods with it.
func xaModTraitExpMap(body any, mname any, acc any) any {
	if (body == nil) {
		return acc
	} else {
		f := alHead(body)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			alEqual(stringDowncase(alStr(alHead(f))), "trait") &&
			pairp(alTail(f))) {
			return xaModTraitExpMap(
				alTail(body),
				mname,
				xaAvlPut(
					xaModTraitDeclName(f, mname),
					xaModTraitMethodNames(alTail(alTail(f)), mname, nil),
					acc,
				),
			)
		} else {
			return xaModTraitExpMap(alTail(body), mname, acc)
		}
	}
}

// Extends an export list with the methods of every exported trait: exporting a trait exports the interface it
// declares, while an unexported trait and its methods stay private to the module.
func xaModAddTraitExports(exps any, tmap any, acc any) any {
	if (exps == nil) {
		return reverse(acc)
	} else {
		e := alHead(exps)
		hit := xaAvlGet(e, tmap)
		nacc := func() any { if (hit == nil) { return alCons(e, acc) }; return xaRevPrepend(alTail(hit), alCons(e, acc)) }()
		return xaModAddTraitExports(alTail(exps), tmap, nacc)
	}
}

// Registers generated `<struct>-<field>` and `<struct>-with-<field>` names in a module's definition table, stopping
// at an improper tail so the field validator (not a car of a non-pair) reports a malformed field list.
func xaModAddStructDefs(nstr any, fields any, defmap any) any {
	if (!pairp(fields)) {
		return defmap
	} else {
		fnm := stringDowncase(alStr(xaMacFieldName(alHead(fields))))
		__th_1 := defmap
		__th_2 := xaAvlPut(alCat(nstr, alCat("-", fnm)), true, __th_1)
		__th_3 := xaAvlPut(alCat(nstr, alCat("-with-", fnm)), true, __th_2)
		return xaModAddStructDefs(nstr, alTail(fields), __th_3)
	}
}

// Registers generated `<variant>-<field>` accessor names in a module's definition table, stopping at an improper
// tail so the post-expansion variant validator reports the malformed spec.
func xaModAddDataVarDefs(vname any, fspecs any, defmap any) any {
	if (!pairp(fspecs)) {
		return defmap
	} else {
		fnm := stringDowncase(alStr(xaMacFieldName(alHead(fspecs))))
		return xaModAddDataVarDefs(
			vname,
			alTail(fspecs),
			xaAvlPut(alCat(vname, alCat("-", fnm)), true, defmap),
		)
	}
}

// Registers ADT variant constructors, `<variant>-p` predicates, field accessors, and nullary/ctor tags for a module
// (an improper variant list is left to the post-expansion `data` validator).
func xaModAddDataVars(tname any, vars any, defmap any, adtset any, mname any) any {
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
		vn := xaModCheckNoSlashSym(vsym, alCat("variant of ", tname))
		fspecs := func() any { if symbolp(v) { return nil }; return alTail(v) }()
		d1 := xaAvlPut(vn, true, xaAvlPut(alCat(vn, "-p"), true, defmap))
		d2 := xaModAddDataVarDefs(vn, fspecs, d1)
		a1 := xaAvlPut(
			vn,
			func() any { if (fspecs == nil) { return alSym("nullary") }; return alSym("ctor") }(),
			adtset,
		)
		return xaModAddDataVars(tname, alTail(vars), d2, a1, mname)
	}
}

// Collects and validates bare symbol names from an `(export ...)` declaration inside a module.
func xaModAddExportsLoop(syms any, mname any, exps any) any {
	if (syms == nil) {
		return exps
	} else {
		nm := xaModCheckNoSlashSym(alHead(syms), alCat("export in module ", mname))
		return xaModAddExportsLoop(alTail(syms), mname, alCons(nm, exps))
	}
}

// Prescans a module body to seed `typmap` with all declared struct, data, and type alias arities so single-field structs resolve forward type references.
func xaModPrescanTypes(body any, acc any) any {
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
				hinfo := xaParseTypeHdr(nth(1, f), "Type error")
				tn := nth(0, hinfo)
				return xaModPrescanTypes(alTail(body), xaAvlPut(tn, nth(1, hinfo), acc))
			} else {
				return xaModPrescanTypes(alTail(body), acc)
			}
		} else {
			return xaModPrescanTypes(alTail(body), acc)
		}
	}
}

// Rejects a module-level `type`/`struct`/`data` name that is empty, starts with `!`, or is a builtin type name
// (`i64`, `str`, `t`, `any`, ...): flattening would rebind it to `<mod>/<name>` in every importer's annotations.
func xaModChkTypeName(tname any, mname any) any {
	if (alEqual(alLen(tname), 0) || alEqual(alAt(tname, 0), 33) || alTruthy(xaBuiltinTypeNameP(tname))) {
		panic(alCat("Module error: cannot define builtin type name ", alCat(tname, alCat(" in module ", mname))))
	} else {
		return true
	}
}

// Counts elements of a type-parameter list when every element is a symbol, returning -1 otherwise.
func xaModSymListLen(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else if (pairp(xs) && symbolp(alHead(xs)) && (!(alHead(xs) == nil)) && (!(alEq(alHead(xs), true)))) {
		return xaModSymListLen(alTail(xs), (acc + 1))
	} else {
		return -1
	}
}

// Non-throwing parser for a type header (`Name` or `(Name T ...)`) returning `(name . arity)` or nil.
func xaModTryTypeHdr(hdr any) any {
	if (symbolp(hdr) && (!(hdr == nil)) && (!(alEq(hdr, true)))) {
		return alCons(stringDowncase(alStr(hdr)), 0)
	} else if (pairp(hdr) && symbolp(alHead(hdr)) && (!(alHead(hdr) == nil)) && (!(alEq(alHead(hdr), true)))) {
		n := xaModSymListLen(alTail(hdr), 0)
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
func xaModPrescanTypesSafe(body any, acc any) any {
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
				hi := xaModTryTypeHdr(nth(1, f))
				if (hi == nil) {
					return xaModPrescanTypesSafe(alTail(body), acc)
				} else {
					return xaModPrescanTypesSafe(alTail(body), xaAvlPut(alHead(hi), alTail(hi), acc))
				}
			} else {
				return xaModPrescanTypesSafe(alTail(body), acc)
			}
		} else {
			return xaModPrescanTypesSafe(alTail(body), acc)
		}
	}
}

// Collects raw exported symbol names from one `(export ...)` clause without throwing on malformed items.
func xaModPrescanExpSyms(syms any, acc any) any {
	if (syms == nil) {
		return acc
	} else if (pairp(syms) && symbolp(alHead(syms))) {
		return xaModPrescanExpSyms(alTail(syms), xaAvlPut(stringDowncase(alStr(alHead(syms))), true, acc))
	} else if pairp(syms) {
		return xaModPrescanExpSyms(alTail(syms), acc)
	} else {
		return acc
	}
}

// Walks a module body collecting all declared export names into an AVL set.
func xaModPrescanModExports(body any, acc any) any {
	if (body == nil) {
		return acc
	} else {
		f := alHead(body)
		if (pairp(f) && symbolp(alHead(f)) && alEqual(stringDowncase(alStr(alHead(f))), "export")) {
			return xaModPrescanModExports(alTail(body), xaModPrescanExpSyms(alTail(f), acc))
		} else {
			return xaModPrescanModExports(alTail(body), acc)
		}
	}
}

// Restricts a module's prescanned type arity map to the type names listed in its `(export ...)` clauses.
func xaModFilterExpTypes(ks any, typmap any, expset any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		if (!(xaSbHasP(k, expset) == nil)) {
			return xaModFilterExpTypes(alTail(ks), typmap, expset, xaAvlPut(k, alTail(xaAvlGet(k, typmap)), acc))
		} else {
			return xaModFilterExpTypes(alTail(ks), typmap, expset, acc)
		}
	}
}

// Pre-indexes every module's exported type names/arities so sibling `(import ...)` forms disambiguate 1-field structs.
func xaModPrescanModExptyps(forms any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			alEqual(stringDowncase(alStr(alHead(f))), "module") &&
			pairp(alTail(f)) &&
			symbolp(nth(1, f)) &&
			alTruthy(xaProperListP(f))) {
			mname := stringDowncase(alStr(nth(1, f)))
			if (alTruthy(xaModValidNameP(mname)) && (xaAvlGet(mname, acc) == nil)) {
				body := alTail(alTail(f))
				typs := xaModPrescanTypesSafe(body, nil)
				exps := xaModPrescanModExports(body, nil)
				exptyps := xaModFilterExpTypes(xaAvlKeysStk([]any{typs}, nil), typs, exps, nil)
				return xaModPrescanModExptyps(alTail(forms), xaAvlPut(mname, exptyps, acc))
			} else {
				return xaModPrescanModExptyps(alTail(forms), acc)
			}
		} else {
			return xaModPrescanModExptyps(alTail(forms), acc)
		}
	}
}

// Non-throwing option scan for `(import mod ...)` returning `(has-as has-only onlyset)` for field-type hints.
func xaModScanImpOpts(opts any, hasas any, hasonly any, onlyset any) any {
	if (pairp(opts) == nil) {
		return []any{hasas, hasonly, onlyset}
	} else {
		kw := alHead(opts)
		if (!symbolp(kw)) {
			return []any{true, nil, nil}
		} else {
			ks := stringDowncase(alStr(kw))
			if alEqual(ks, ":as") {
				if pairp(alTail(opts)) {
					return xaModScanImpOpts(alTail(alTail(opts)), true, hasonly, onlyset)
				} else {
					return []any{true, nil, nil}
				}
			} else if alEqual(ks, ":only") {
				if (pairp(alTail(opts)) && alTruthy(xaProperListP(nth(1, opts)))) {
					return xaModScanImpOpts(alTail(alTail(opts)), hasas, true, xaModPrescanExpSyms(nth(1, opts), onlyset))
				} else {
					return []any{true, nil, nil}
				}
			} else {
				return []any{true, nil, nil}
			}
		}
	}
}

// Copies exported type declarations from an unqualified imported module (optionally filtered by `:only`) into `stbl`.
func xaModPutImpTdecls(ks any, typmap any, hasonly any, onlyset any, stbl any) any {
	if (ks == nil) {
		return stbl
	} else {
		k := alHead(ks)
		if (alTruthy(hasonly) && (xaSbHasP(k, onlyset) == nil)) {
			return xaModPutImpTdecls(alTail(ks), typmap, hasonly, onlyset, stbl)
		} else {
			ar := alTail(xaAvlGet(k, typmap))
			return xaModPutImpTdecls(
				alTail(ks),
				typmap,
				hasonly,
				onlyset,
				xaAvlPut(alCat("__typ_decl:", k), []any{true, ar, nil}, stbl),
			)
		}
	}
}

// Updates a module body's field-type declaration table when an unqualified `(import mod ...)` brings types in scope.
func xaModScanImpDecls(impform any, modExptyps any, decls any) any {
	if (alTruthy(xaProperListP(impform)) && pairp(alTail(impform)) && symbolp(nth(1, impform))) {
		tname := stringDowncase(alStr(nth(1, impform)))
		mhit := xaAvlGet(tname, modExptyps)
		if (mhit == nil) {
			return decls
		} else {
			opts := xaModScanImpOpts(alTail(alTail(impform)), nil, nil, nil)
			hasas := nth(0, opts)
			hasonly := nth(1, opts)
			onlyset := nth(2, opts)
			exptyps := alTail(mhit)
			if alTruthy(hasas) {
				return decls
			} else {
				return xaModPutImpTdecls(xaAvlKeysStk([]any{exptyps}, nil), exptyps, hasonly, onlyset, decls)
			}
		}
	} else {
		return decls
	}
}

// Scans a `module` body to collect exports, local defs, type arities, and ADT constructors while forbidding
// nested modules.
func xaModScanBody(body any, mname any, exps any, defmap any, typmap any, adtset any, fieldDecls any, modExptyps any) any {
	if (body == nil) {
		return []any{reverse(exps), defmap, typmap, adtset}
	} else {
		f := alHead(body)
		if (pairp(f) && symbolp(alHead(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if alEqual(hn, "module") {
				panic("Module error: nested modules are not allowed")
			} else if alEqual(hn, "import") {
				return xaModScanBody(
					alTail(body),
					mname,
					exps,
					defmap,
					typmap,
					adtset,
					xaModScanImpDecls(f, modExptyps, fieldDecls),
					modExptyps,
				)
			} else if alEqual(hn, "export") {
				if (xaProperListP(f) == nil) {
					panic(alCat("Module error: invalid export form in module ", mname))
				} else {
					return xaModScanBody(
						alTail(body),
						mname,
						xaModAddExportsLoop(alTail(f), mname, exps),
						defmap,
						typmap,
						adtset,
						fieldDecls,
						modExptyps,
					)
				}
			} else if (alEqual(hn, "def") ||
				alEqual(hn, "def-") ||
				alEqual(hn, "defun") ||
				alEqual(hn, "defun-local")) {
				hdr := nth(1, f)
				nm := func() any {
					if pairp(hdr) {
						hi := xaParseFnHdr(hdr, "Function error")
						return xaModCheckNoSlashSym(alHead(hdr), alCat(hn, " in module ", mname))
					} else {
						return xaModCheckNoSlashSym(hdr, alCat(hn, " in module ", mname))
					}
				}()
				return xaModScanBody(
					alTail(body),
					mname,
					exps,
					xaAvlPut(nm, true, defmap),
					typmap,
					adtset,
					fieldDecls,
					modExptyps,
				)
			} else if alEqual(hn, "defmacro") {
				nm := xaModCheckNoSlashSym(nth(1, f), alCat(hn, " in module ", mname))
				return xaModScanBody(
					alTail(body),
					mname,
					exps,
					xaAvlPut(nm, true, defmap),
					typmap,
					adtset,
					fieldDecls,
					modExptyps,
				)
			} else if (alEqual(hn, "struct") || alEqual(hn, "defstruct")) {
				if (pairp(alTail(f)) == nil) {
					panic(alCat("Module error: invalid struct in module ", mname))
				} else {
					hinfo := xaParseTypeHdr(nth(1, f), "Struct error")
					sname := nth(0, hinfo)
					_chk := func() any { if (stringFind(sname, "/", 0) >= 0) { return func() any { panic(alCat("Module error: struct name cannot contain '/': ", sname)) }() }; return true }()
					_bchk := xaModChkTypeName(sname, mname)
					_pchk := func() any { if alTruthy(xaProperListP(f)) { return true }; return func() any { panic("Struct error: malformed struct form") }() }()
					mp := xaSplitModPrefix(sname)
					tpset := xaStrListToAvl(nth(2, hinfo), nil)
					stbl := xaModPutTdecls(xaAvlKeysStk([]any{typmap}, nil), typmap, fieldDecls)
					fields := xaMacStructFieldsInWith(f, stbl, tpset)
					d0 := xaAvlPut(
						sname,
						true,
						xaAvlPut(alCat("make-", sname), true, xaAvlPut(alCat(sname, "-p"), true, defmap)),
					)
					d1 := xaModAddStructDefs(sname, fields, d0)
					return xaModScanBody(
						alTail(body),
						mname,
						exps,
						d1,
						xaAvlPut(sname, nth(1, hinfo), typmap),
						adtset,
						fieldDecls,
						modExptyps,
					)
				}
			} else if alEqual(hn, "data") {
				if (pairp(alTail(f)) == nil) {
					panic(alCat("Module error: invalid data type in module ", mname))
				} else {
					hinfo := xaParseTypeHdr(nth(1, f), "Data error")
					tname := nth(0, hinfo)
					_chk := func() any { if (stringFind(tname, "/", 0) >= 0) { return func() any { panic(alCat("Module error: data name cannot contain '/': ", tname)) }() }; return true }()
					_bchk := xaModChkTypeName(tname, mname)
					d0 := xaAvlPut(tname, true, xaAvlPut(alCat(tname, "-p"), true, defmap))
					res := xaModAddDataVars(tname, alTail(alTail(f)), d0, adtset, mname)
					return xaModScanBody(
						alTail(body),
						mname,
						exps,
						alHead(res),
						xaAvlPut(tname, nth(1, hinfo), typmap),
						alTail(res),
						fieldDecls,
						modExptyps,
					)
				}
			} else if alEqual(hn, "type") {
				if ((xaProperListP(f) == nil) || (!(alEqual(xaListLen(f), 3)))) {
					panic("Type error: expected (type Name Target)")
				} else {
					hinfo := xaParseTypeHdr(nth(1, f), "Type error")
					tname := nth(0, hinfo)
					_chk := func() any { if (stringFind(tname, "/", 0) >= 0) { return func() any { panic(alCat("Module error: type alias name cannot contain '/': ", tname)) }() }; return true }()
					_bchk := xaModChkTypeName(tname, mname)
					return xaModScanBody(
						alTail(body),
						mname,
						exps,
						xaAvlPut(tname, true, defmap),
						xaAvlPut(tname, nth(1, hinfo), typmap),
						adtset,
						fieldDecls,
						modExptyps,
					)
				}
			} else if alEqual(hn, "trait") {
				return xaModScanBody(
					alTail(body),
					mname,
					exps,
					xaModAddTraitDefs(
						alCons(xaModTraitDeclName(f, mname), xaModTraitMethodNames(alTail(alTail(f)), mname, nil)),
						defmap,
					),
					typmap,
					adtset,
					fieldDecls,
					modExptyps,
				)
			} else {
				return xaModScanBody(alTail(body), mname, exps, defmap, typmap, adtset, fieldDecls, modExptyps)
			}
		} else {
			return xaModScanBody(alTail(body), mname, exps, defmap, typmap, adtset, fieldDecls, modExptyps)
		}
	}
}

// Verifies every symbol listed in `(export ...)` is actually defined in the module and builds its export AVL set.
func xaModVerifyExports(exps any, defmap any, mname any, acc any) any {
	if (exps == nil) {
		return acc
	} else {
		e := alHead(exps)
		if (xaSbHasP(e, defmap) == nil) {
			panic(alCat("Module error: exported symbol ", alCat(e, alCat(" is not defined in module ", mname))))
		} else {
			return xaModVerifyExports(alTail(exps), defmap, mname, xaAvlPut(e, true, acc))
		}
	}
}

// Collects the set of `defmacro` names defined inside a module body for import-clash and hygiene checks.
func xaModMacroNames(body any, acc any) any {
	if (body == nil) {
		return acc
	} else {
		f := alHead(body)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			alEqual(stringDowncase(alStr(alHead(f))), "defmacro") &&
			pairp(alTail(f)) &&
			symbolp(nth(1, f))) {
			return xaModMacroNames(alTail(body), xaAvlPut(stringDowncase(alStr(nth(1, f))), true, acc))
		} else {
			return xaModMacroNames(alTail(body), acc)
		}
	}
}

// Pass 1 of module expansion: registers all module interfaces (exports/defs/types/ADTs/macros) and top-level symbols.
func xaModCollectLoop(forms any, modmap any, topdefs any, toptypes any, topadt any, globalDecls any, modExptyps any) any {
	if (forms == nil) {
		return []any{modmap, topdefs, toptypes, topadt}
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if alEqual(hn, "module") {
				if ((xaProperListP(f) == nil) || (pairp(alTail(f)) == nil) || (symbolp(nth(1, f)) == nil)) {
					panic("Module error: expected (module name ...)")
				} else {
					mname := stringDowncase(alStr(nth(1, f)))
					if (xaModValidNameP(mname) == nil) {
						panic(alCat("Module error: invalid module name ", alStr(nth(1, f))))
					} else if (!(xaSbHasP(mname, modmap) == nil)) {
						panic(alCat("Module error: duplicate module ", mname))
					} else {
						pretyps := xaModPrescanTypes(alTail(alTail(f)), nil)
						sc := xaModScanBody(alTail(alTail(f)), mname, nil, nil, pretyps, nil, globalDecls, modExptyps)
						exps := xaModAddTraitExports(nth(0, sc), xaModTraitExpMap(alTail(alTail(f)), mname, nil), nil)
						defmap := nth(1, sc)
						typmap := nth(2, sc)
						adtset := nth(3, sc)
						expmap := xaModVerifyExports(exps, defmap, mname, nil)
						mrec := []any{expmap, defmap, typmap, adtset, xaModMacroNames(alTail(alTail(f)), nil)}
						return xaModCollectLoop(
							alTail(forms),
							xaAvlPut(mname, mrec, modmap),
							topdefs,
							toptypes,
							topadt,
							globalDecls,
							modExptyps,
						)
					}
				}
			} else if (alEqual(hn, "def") ||
				alEqual(hn, "def-") ||
				alEqual(hn, "defun") ||
				alEqual(hn, "defun-local")) {
				hdr := nth(1, f)
				nm := func() any {
					if pairp(hdr) {
						hi := xaParseFnHdr(hdr, "Function error")
						return xaModCheckNoSlashSym(alHead(hdr), hn)
					} else {
						return xaModCheckNoSlashSym(hdr, hn)
					}
				}()
				return xaModCollectLoop(
					alTail(forms),
					modmap,
					xaAvlPut(nm, true, topdefs),
					toptypes,
					topadt,
					globalDecls,
					modExptyps,
				)
			} else if alEqual(hn, "defmacro") {
				nm := xaModCheckNoSlashSym(nth(1, f), hn)
				return xaModCollectLoop(
					alTail(forms),
					modmap,
					xaAvlPut(nm, true, topdefs),
					toptypes,
					topadt,
					globalDecls,
					modExptyps,
				)
			} else if (alEqual(hn, "struct") || alEqual(hn, "defstruct")) {
				hinfo := xaParseTypeHdr(nth(1, f), "Struct error")
				sname := nth(0, hinfo)
				_chk := func() any { if (stringFind(sname, "/", 0) >= 0) { return func() any { panic(alCat("Module error: identifier cannot contain '/': ", sname)) }() }; return true }()
				return xaModCollectLoop(
					alTail(forms),
					modmap,
					topdefs,
					xaAvlPut(sname, nth(1, hinfo), toptypes),
					topadt,
					globalDecls,
					modExptyps,
				)
			} else if alEqual(hn, "data") {
				hinfo := xaParseTypeHdr(nth(1, f), "Data error")
				tname := nth(0, hinfo)
				_chk := func() any { if (stringFind(tname, "/", 0) >= 0) { return func() any { panic(alCat("Module error: identifier cannot contain '/': ", tname)) }() }; return true }()
				res := xaModAddDataVars(tname, alTail(alTail(f)), topdefs, topadt, "")
				return xaModCollectLoop(
					alTail(forms),
					modmap,
					alHead(res),
					xaAvlPut(tname, nth(1, hinfo), toptypes),
					alTail(res),
					globalDecls,
					modExptyps,
				)
			} else if alEqual(hn, "type") {
				if ((xaProperListP(f) == nil) || (!(alEqual(xaListLen(f), 3)))) {
					panic("Type error: expected (type Name Target)")
				} else {
					hinfo := xaParseTypeHdr(nth(1, f), "Type error")
					tname := nth(0, hinfo)
					_chk := func() any { if (stringFind(tname, "/", 0) >= 0) { return func() any { panic(alCat("Module error: identifier cannot contain '/': ", tname)) }() }; return true }()
					return xaModCollectLoop(
						alTail(forms),
						modmap,
						topdefs,
						xaAvlPut(tname, nth(1, hinfo), toptypes),
						topadt,
						globalDecls,
						modExptyps,
					)
				}
			} else {
				return xaModCollectLoop(alTail(forms), modmap, topdefs, toptypes, topadt, globalDecls, modExptyps)
			}
		} else {
			return xaModCollectLoop(alTail(forms), modmap, topdefs, toptypes, topadt, globalDecls, modExptyps)
		}
	}
}

// Validates an `:only (...)` import list against the target module's export table.
func xaModParseOnlyList(syms any, tname any, expmap any, onlyset any) any {
	if (syms == nil) {
		return onlyset
	} else {
		s := xaModCheckNoSlashSym(alHead(syms), alCat(":only import of ", tname))
		if (xaSbHasP(s, expmap) == nil) {
			panic(alCat("Module error: symbol ", alCat(s, alCat(" is not exported by module ", tname))))
		} else {
			return xaModParseOnlyList(alTail(syms), tname, expmap, xaAvlPut(s, true, onlyset))
		}
	}
}

// Parses `:as <alias>` and `:only (...)` clauses on an `(import ...)` declaration, rejecting duplicates or
// unknown options.
func xaModParseImpOpts(opts any, tname any, expmap any, alias any, onlyset any, hasonly any) any {
	if (opts == nil) {
		return []any{alias, onlyset, hasonly}
	} else {
		kw := alHead(opts)
		if (symbolp(kw) == nil) {
			panic(alCat("Module error: invalid import option in import of ", tname))
		} else {
			ks := stringDowncase(alStr(kw))
			if alEqual(ks, ":as") {
				if (!(alias == nil)) {
					panic(alCat("Module error: duplicate :as option in import of ", tname))
				} else if ((pairp(alTail(opts)) == nil) || (symbolp(nth(1, opts)) == nil)) {
					panic(alCat("Module error: invalid :as option in import of ", tname))
				} else {
					al := stringDowncase(alStr(nth(1, opts)))
					if (xaModValidSegP(al) == nil) {
						panic(alCat("Module error: invalid import alias ", alStr(nth(1, opts))))
					} else {
						return xaModParseImpOpts(alTail(alTail(opts)), tname, expmap, al, onlyset, hasonly)
					}
				}
			} else if alEqual(ks, ":only") {
				if (alTruthy(hasonly) || (pairp(alTail(opts)) == nil) || (xaProperListP(nth(1, opts)) == nil)) {
					panic(alCat("Module error: invalid :only option in import of ", tname))
				} else {
					os := xaModParseOnlyList(nth(1, opts), tname, expmap, nil)
					return xaModParseImpOpts(alTail(alTail(opts)), tname, expmap, alias, os, true)
				}
			} else {
				panic(alCat("Module error: unknown import option ", ks))
			}
		}
	}
}

// Binds unqualified imported names, rejecting conflicts with module-local or top-level definitions (deferred in
// isolated Phase-1 XIF discovery where an unknown sibling type may still be provisional), imported macros, or
// other imports.
func xaModBindUnqualKeys(keys any, tname any, curmod any, localdefs any, unqual any, macset any, partial any) any {
	if (keys == nil) {
		return unqual
	} else {
		k := alHead(keys)
		if ((partial == nil) && (!(curmod == nil)) && (!(xaSbHasP(k, localdefs) == nil))) {
			panic(alCat("Module error: ambiguous import of ", alCat(k, alCat(" conflicts with local definition in ", curmod))))
		} else {
			_mclash := func() any {
				if ((!(partial == nil)) || (!(curmod == nil)) || (xaSbHasP(k, localdefs) == nil)) {
					return true
				} else if (!(xaSbHasP(k, macset) == nil)) {
					panic(alCat("Module error: local definition of ", alCat(k, alCat(" conflicts with imported macro ", alCat(tname, alCat("/", k))))))
				} else {
					panic(alCat("Module error: top-level definition of ", alCat(k, alCat(" conflicts with imported ", alCat(tname, alCat("/", k))))))
				}
			}()
			prev := xaAvlGet(k, unqual)
			nq := alCat(tname, alCat("/", k))
			if ((!(prev == nil)) && (!(alEqual(alTail(alTail(prev)), nq)))) {
				panic(alCat("Module error: ambiguous unqualified import of ", alCat(k, alCat(" from ", alCat(alHead(alTail(prev)), alCat(" and ", tname))))))
			} else {
				return xaModBindUnqualKeys(
					alTail(keys),
					tname,
					curmod,
					localdefs,
					xaAvlPut(k, alCons(tname, nq), unqual),
					macset,
					partial,
				)
			}
		}
	}
}

// Copies all keys from an AVL set `ks` into `dst` (used to union repeated `:as` `:only` import sets).
func xaModAvlUnion(ks any, dst any) any {
	if (ks == nil) {
		return dst
	} else {
		return xaModAvlUnion(alTail(ks), xaAvlPut(alHead(ks), true, dst))
	}
}

// Parses `:as <alias>` and `:only (...)` options on a deferred Phase-1 sibling `(import ...)` without validating export membership yet.
func xaModParseDeferredImpOpts(opts any, tname any, alias any, hasonly any) any {
	if (opts == nil) {
		return alias
	} else {
		kw := alHead(opts)
		if (symbolp(kw) == nil) {
			panic(alCat("Module error: invalid import option in import of ", tname))
		} else {
			ks := stringDowncase(alStr(kw))
			if alEqual(ks, ":as") {
				if (!(alias == nil)) {
					panic(alCat("Module error: duplicate :as option in import of ", tname))
				} else if ((pairp(alTail(opts)) == nil) || (symbolp(nth(1, opts)) == nil)) {
					panic(alCat("Module error: invalid :as option in import of ", tname))
				} else {
					al := stringDowncase(alStr(nth(1, opts)))
					if (xaModValidSegP(al) == nil) {
						panic(alCat("Module error: invalid import alias ", alStr(nth(1, opts))))
					} else {
						return xaModParseDeferredImpOpts(alTail(alTail(opts)), tname, al, hasonly)
					}
				}
			} else if alEqual(ks, ":only") {
				if (alTruthy(hasonly) || (pairp(alTail(opts)) == nil) || (xaProperListP(nth(1, opts)) == nil)) {
					panic(alCat("Module error: invalid :only option in import of ", tname))
				} else {
					return xaModParseDeferredImpOpts(alTail(alTail(opts)), tname, alias, true)
				}
			} else {
				panic(alCat("Module error: unknown import option ", ks))
			}
		}
	}
}

// Processes one `(import mod [:as alias] [:only ...])` form, validating module existence and updating
// alias/unqualified maps.
func xaModProcessImport(impform any, curmod any, localdefs any, unqual any, aliases any, modmap any, partial any) any {
	if ((xaProperListP(impform) == nil) ||
		(pairp(alTail(impform)) == nil) ||
		(symbolp(nth(1, impform)) == nil)) {
		panic("Module error: invalid import declaration")
	} else {
		tname := stringDowncase(alStr(nth(1, impform)))
		if (xaModValidNameP(tname) == nil) {
			panic(alCat("Module error: invalid module name ", alStr(nth(1, impform))))
		} else if ((!(curmod == nil)) && alEqual(tname, curmod)) {
			panic(alCat("Module error: module cannot import itself: ", curmod))
		} else {
			mhit := xaAvlGet(tname, modmap)
			if (mhit == nil) {
				if (partial == nil) {
					panic(alCat("Module error: unknown module ", tname))
				} else {
					alias := xaModParseDeferredImpOpts(alTail(alTail(impform)), tname, nil, nil)
					apfx := func() any { if (alias == nil) { return tname }; return alias }()
					aprev := xaAvlGet(apfx, aliases)
					if ((!(aprev == nil)) && (!(alEqual(alHead(alTail(aprev)), tname)))) {
						panic(alCat("Module error: duplicate import alias ", apfx))
					} else {
						return alCons(unqual, xaAvlPut(apfx, []any{tname, nil, nil, true}, aliases))
					}
				}
			} else {
				mrec := alTail(mhit)
				expmap := nth(0, mrec)
				opts := xaModParseImpOpts(alTail(alTail(impform)), tname, expmap, nil, nil, nil)
				alias := nth(0, opts)
				onlyset := nth(1, opts)
				hasonly := nth(2, opts)
				allowed := func() any { if alTruthy(hasonly) { return onlyset }; return expmap }()
				qallowed := func() any { if (alias == nil) { return expmap }; return allowed }()
				apfx := func() any { if (alias == nil) { return tname }; return alias }()
				aprev := xaAvlGet(apfx, aliases)
				if ((!(aprev == nil)) && (!(alEqual(alHead(alTail(aprev)), tname)))) {
					panic(alCat("Module error: duplicate import alias ", apfx))
				} else {
					mqallowed := func() any { if (aprev == nil) { return qallowed }; return xaModAvlUnion(xaAvlKeysStk([]any{nth(1, alTail(aprev))}, nil), qallowed) }()
					naliases := xaAvlPut(apfx, []any{tname, mqallowed, expmap}, aliases)
					if (alias == nil) {
						keys := xaAvlKeysStk([]any{allowed}, nil)
						nunqual := xaModBindUnqualKeys(keys, tname, curmod, localdefs, unqual, nth(4, mrec), partial)
						return alCons(nunqual, naliases)
					} else {
						return alCons(unqual, naliases)
					}
				}
			}
		}
	}
}

// Tests whether a module exports a declared `struct` or `data` type of the given name.
func xaModIsExportedTypeP(tmod any, nm any, modmap any) any {
	mhit := xaAvlGet(tmod, modmap)
	if (mhit == nil) {
		return nil
	} else {
		mrec := alTail(mhit)
		return ((!(xaSbHasP(nm, nth(0, mrec)) == nil)) && (!(xaSbHasP(nm, nth(2, mrec)) == nil)))
	}
}

// Looks up the generic type-parameter arity of an exported type in another module, or nil if not exported.
func xaModExportedTypeArity(tmod any, nm any, modmap any) any {
	mhit := xaAvlGet(tmod, modmap)
	if (mhit == nil) {
		return nil
	} else {
		mrec := alTail(mhit)
		if (xaSbHasP(nm, nth(0, mrec)) == nil) {
			return nil
		} else {
			thit := xaAvlGet(nm, nth(2, mrec))
			if (thit == nil) {
				return nil
			} else {
				return alTail(thit)
			}
		}
	}
}

// Tests whether a name is recorded as a nullary ADT variant constructor in an `adtset` table.
func xaModIsNullaryAdtP(nm any, adtset any) any {
	hit := xaAvlGet(nm, adtset)
	return ((!(hit == nil)) && alEq(alTail(hit), alSym("nullary")))
}

// Checks whether an unqualified name resolves to a local or imported nullary ADT variant (rather than a
// pattern variable).
func xaModIsAdtCtorP(nm any, unqual any, env any) any {
	curmod := nth(0, env)
	adtset := nth(3, env)
	modmap := nth(6, env)
	if ((!(curmod == nil)) && alTruthy(xaModIsNullaryAdtP(nm, adtset))) {
		return true
	} else {
		uhit := xaAvlGet(nm, unqual)
		if (uhit == nil) {
			return nil
		} else {
			tmod := alHead(alTail(uhit))
			mhit := xaAvlGet(tmod, modmap)
			if (mhit == nil) {
				return nil
			} else {
				mrec := alTail(mhit)
				return alAnd(
					(!(xaSbHasP(nm, nth(0, mrec)) == nil)),
					func() any {
						return xaModIsNullaryAdtP(nm, nth(3, mrec))
					},
				)
			}
		}
	}
}

// Resolves and qualifies a symbol reference (value or type) against lexical scope, aliases, local defs, and imports.
func xaModRwSym(s any, lex any, istype any, env any) any {
	if (symbolp(s) == nil) {
		return s
	} else {
		nm := stringDowncase(alStr(s))
		if (alEqual(nm, "/") || alEqual(nm, "fx/") || alEqual(nm, "f64/")) {
			return s
		} else if ((istype == nil) && (!(xaSbHasP(nm, lex) == nil))) {
			return s
		} else if (alTruthy(istype) && (!(xaSbHasP(nm, lex) == nil))) {
			return s
		} else {
			curmod := nth(0, env)
			defmap := nth(1, env)
			typmap := nth(2, env)
			unqual := nth(4, env)
			aliases := nth(5, env)
			modmap := nth(6, env)
			sl := xaModLastSlash(nm, 0, -1)
			if (sl >= 0) {
				pfx := alSub(nm, 0, sl)
				mem := alSub(nm, (sl + 1), alLen(nm))
				if (alEqual(alLen(pfx), 0) || alEqual(alLen(mem), 0)) {
					panic(alCat("Module error: invalid qualified symbol ", nm))
				} else {
					ahit := xaAvlGet(pfx, aliases)
					if (ahit == nil) {
						mhit := xaAvlGet(pfx, modmap)
						if (mhit == nil) {
							panic(alCat("Module error: undefined alias ", alCat(pfx, alCat(" in ", nm))))
						} else if (xaSbHasP(mem, nth(0, alTail(mhit))) == nil) {
							panic(alCat("Module error: symbol ", alCat(mem, alCat(" is not exported by module ", pfx))))
						} else {
							panic(alCat("Module error: module ", alCat(pfx, alCat(" is not imported for ", nm))))
						}
					} else {
						rec := alTail(ahit)
						tm := nth(0, rec)
						if (pairp(alTail(alTail(alTail(rec)))) && alTruthy(nth(3, rec))) {
							return alSym(alCat(tm, alCat("/", mem)))
						} else if (xaSbHasP(mem, nth(2, rec)) == nil) {
							panic(alCat("Module error: symbol ", alCat(mem, alCat(" is not exported by module ", tm))))
						} else if (xaSbHasP(mem, nth(1, rec)) == nil) {
							panic(alCat("Module error: symbol ", alCat(mem, alCat(" is not imported from module ", tm))))
						} else {
							return alSym(alCat(tm, alCat("/", mem)))
						}
					}
				}
			} else if alTruthy(istype) {
				if ((!(curmod == nil)) && (!(xaSbHasP(nm, typmap) == nil))) {
					return alSym(alCat(curmod, alCat("/", nm)))
				} else {
					uhit := xaAvlGet(nm, unqual)
					if ((!(uhit == nil)) && alTruthy(xaModIsExportedTypeP(alHead(alTail(uhit)), nm, modmap))) {
						return alSym(alTail(alTail(uhit)))
					} else {
						return s
					}
				}
			} else if ((!(curmod == nil)) && (!(xaSbHasP(nm, defmap) == nil))) {
				return alSym(alCat(curmod, alCat("/", nm)))
			} else {
				uhit := xaAvlGet(nm, unqual)
				if (!(uhit == nil)) {
					return alSym(alTail(alTail(uhit)))
				} else {
					return s
				}
			}
		}
	}
}

// Explicit-stack helper qualifying all sub-expressions inside a compound type annotation during module rewriting.
func xaModRwTypeList(xs any, tpset any, env any, kstk any) any {
	if (xs == nil) {
		return xaModRwTypeCont(nil, tpset, env, kstk)
	} else {
		return xaModRwTypeEval(alHead(xs), tpset, env, alCons([]any{0, nil, alTail(xs)}, kstk))
	}
}

// Qualifies user-defined type names inside a type expression while preserving `!T` unique annotations and
// type parameters.
func xaModRwTypeEval(texpr any, tpset any, env any, kstk any) any {
	if symbolp(texpr) {
		s := alStr(texpr)
		if ((alLen(s) > 0) && alEqual(alAt(s, 0), 33)) {
			return xaModRwTypeCont(texpr, tpset, env, kstk)
		} else {
			return xaModRwTypeCont(xaModRwSym(texpr, tpset, true, env), tpset, env, kstk)
		}
	} else if (pairp(texpr) && alTruthy(xaProperListP(texpr))) {
		return xaModRwTypeList(texpr, tpset, env, kstk)
	} else {
		return xaModRwTypeCont(texpr, tpset, env, kstk)
	}
}

// Continuation step of `xa-mod-rw-type-eval` rebuilding rewritten compound type lists.
func xaModRwTypeCont(val any, tpset any, env any, kstk any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		ndone := alCons(val, nth(1, fr))
		todo := nth(2, fr)
		if (todo == nil) {
			return xaModRwTypeCont(reverse(ndone), tpset, env, rem)
		} else {
			return xaModRwTypeEval(alHead(todo), tpset, env, alCons([]any{0, ndone, alTail(todo)}, rem))
		}
	}
}

// Entry point qualifying module-scoped type references in a surface type annotation.
func xaModRwType(texpr any, tpset any, env any) any {
	return xaModRwTypeEval(texpr, tpset, env, nil)
}

// Explicit-stack pattern rewriter qualifying struct/ADT heads and nullary variants while collecting bound
// pattern variables (a bare top-level `else` head binds nothing; a nested `else` is a variable).
func xaModPatEval(pat any, headp any, env any, pvars any, kstk any) any {
	if ((pat == nil) || alEq(pat, true) || numberp(pat) || stringp(pat)) {
		return xaModPatCont(pat, pvars, env, kstk)
	} else if symbolp(pat) {
		sn := stringDowncase(alStr(pat))
		if (alEqual(sn, "_") ||
			alEqual(sn, "nil") ||
			alEqual(sn, "t") ||
			(alEqual(sn, "else") && (kstk == nil))) {
			return xaModPatCont(pat, pvars, env, kstk)
		} else if alTruthy(headp) {
			return xaModPatCont(xaModRwSym(pat, nil, nil, env), pvars, env, kstk)
		} else if ((xaModLastSlash(sn, 0, -1) >= 0) || alTruthy(xaModIsAdtCtorP(sn, nth(4, env), env))) {
			return xaModPatCont(xaModRwSym(pat, nil, nil, env), pvars, env, kstk)
		} else if ((xaModIsNullaryAdtP(sn, nth(3, env)) == nil) &&
			(xaAvlGet(sn, nth(4, env)) == nil) &&
			alTruthy(xaModIsNullaryAdtP(sn, xaNthSafe(13, env)))) {
			return xaModPatCont(pat, pvars, env, kstk)
		} else {
			return xaModPatCont(pat, xaAvlPut(sn, true, pvars), env, kstk)
		}
	} else if (pairp(pat) == nil) {
		return xaModPatCont(pat, pvars, env, kstk)
	} else {
		hd := alHead(pat)
		if (symbolp(hd) == nil) {
			return xaModPatCont(pat, pvars, env, kstk)
		} else {
			hn := stringDowncase(alStr(hd))
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
				return xaModPatCont(pat, pvars, env, kstk)
			} else if (xaProperListP(alTail(pat)) == nil) {
				panic(func() any { if alEqual(hn, "or") { return "match: invalid or pattern" }; return "match: invalid pattern list" }())
			} else {
				nhd := func() any { if (alEqual(hn, "cons") || alEqual(hn, "vec") || alEqual(hn, "list") || alEqual(hn, "or")) { return hd }; return xaModRwSym(hd, nil, nil, env) }()
				return xaModPatList(alTail(pat), env, pvars, alCons([]any{0, []any{nhd}}, kstk))
			}
		}
	}
}

// Explicit-stack helper rewriting subpattern lists inside compound `match` patterns during module expansion.
func xaModPatList(xs any, env any, pvars any, kstk any) any {
	if (xs == nil) {
		return xaModPatCont(nil, pvars, env, kstk)
	} else {
		return xaModPatEval(alHead(xs), nil, env, pvars, alCons([]any{1, nil, alTail(xs)}, kstk))
	}
}

// Continuation step of `xa-mod-pat-eval` reconstructing rewritten patterns and threading collected pattern variables.
func xaModPatCont(val any, pvars any, env any, kstk any) any {
	if (kstk == nil) {
		return alCons(val, pvars)
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		if alEqual(alHead(fr), 0) {
			return xaModPatCont(xaAppendFast(nth(1, fr), val), pvars, env, rem)
		} else {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaModPatCont(reverse(ndone), pvars, env, rem)
			} else {
				return xaModPatEval(alHead(todo), nil, env, pvars, alCons([]any{1, ndone, alTail(todo)}, rem))
			}
		}
	}
}

// Qualifies the type annotation on a typed `let` binder `((x T) init)` while leaving the bound variable name bare; a
// malformed binder (no type, extra elements, or a dotted tail) keeps its shape so `xa-mac-rw-bnd-type-in` rejects it.
func xaModRwBndPair(b any, lex any, tpset any, env any) any {
	if pairp(b) {
		lhs := alHead(b)
		if (pairp(lhs) && pairp(alTail(lhs))) {
			tps := func() any { if (tpset == nil) { return xaNthSafe(11, env) }; return tpset }()
			return alCons(alHead(lhs), alCons(xaModRwType(nth(1, lhs), tps, env), alTail(alTail(lhs))))
		} else {
			return lhs
		}
	} else {
		return b
	}
}

// Explicit-stack helper rewriting a list of module expressions under the same lexical scope.
func xaModRwExprList(xs any, lex any, env any, kstk any) any {
	if (xs == nil) {
		return xaModRwExprCont(nil, lex, env, kstk)
	} else {
		return xaModRwExprEval(alHead(xs), lex, env, alCons([]any{0, nil, alTail(xs), lex}, kstk))
	}
}

// Extends a module-rewriting lexical scope AVL set with all variables bound by a `let`/`let*` binding list.
func xaModLexAddBnds(bnds any, set any) any {
	if (bnds == nil) {
		return set
	} else {
		b := alHead(bnds)
		nm := func() any { if pairp(b) { return stringDowncase(alStr(xaMacBndVar(b))) }; return stringDowncase(alStr(b)) }()
		return xaModLexAddBnds(alTail(bnds), xaAvlPut(nm, true, set))
	}
}

// Tests whether a `let` binding list consists strictly of 2-element `(lhs rhs)` pairs before module rewriting.
func xaModBndsPairListP(xs any) any {
	if (xs == nil) {
		return true
	} else if (pairp(xs) == nil) {
		return nil
	} else {
		b := alHead(xs)
		if (pairp(b) && pairp(alTail(b)) && (alTail(alTail(b)) == nil)) {
			return xaModBndsPairListP(alTail(xs))
		} else {
			return nil
		}
	}
}

// Tests whether `xs` is a proper (nil-terminated) list before module rewriting.
func xaModProperListP(xs any) any {
	if (xs == nil) {
		return true
	} else if (pairp(xs) == nil) {
		return nil
	} else {
		return xaModProperListP(alTail(xs))
	}
}

// Tests whether `xs` is a proper list whose every element is a non-empty proper list (for cond/case/match clauses).
func xaModAllProperPairsP(xs any) any {
	if (xs == nil) {
		return true
	} else if (pairp(xs) == nil) {
		return nil
	} else if (pairp(alHead(xs)) && alTruthy(xaModProperListP(alTail(alHead(xs))))) {
		return xaModAllProperPairsP(alTail(xs))
	} else {
		return nil
	}
}

// ---- flow analysis: which quasiquote nodes / quoted symbols of a module's macros (and of the helper functions
// whose result reaches a macro result) can become part of an expansion ----
// fl is t when the value of the expression may reach the macro result (the default for anything the analysis does
// not positively know to be consumed as data). The only constructs that stop the flow are listed in
// xa-mfl-consume-p (comparisons, predicates, arithmetic, string builders), conditions of if/cond, case keys and
// the key/probe arguments of lookups (assoc/member/map-get/get). acc collects the nodes (pairs) that are
// templates and, as strings, the names of variables and functions that were seen in a flowing position (fv, the
// set of those names from the previous pass, makes let-bound variables and helper results flow: fixpoint).
// Builtins that consume arguments as data (predicates, comparisons, arithmetic, string builders), stopping
// macro-template flow.
func xaMflConsumeP(hn any) any {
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
func xaMflDeriveP(hn any) any {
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

// Table-lookup primitives (`assoc`, `member`, `map-get`, `get`) whose quoted key probes do not flow into macro output.
func xaMflLookupP(hn any) any {
	return (alEqual(hn, "assoc") || alEqual(hn, "member") || alEqual(hn, "map-get") || alEqual(hn, "get"))
}

// Pointer-identity (`eq`) list membership check matching AST cons nodes collected by macro-hygiene flow analysis.
func xaMflMemq(x any, xs any) any {
	if (xs == nil) {
		return nil
	} else if alEq(x, alHead(xs)) {
		return true
	} else {
		return xaMflMemq(x, alTail(xs))
	}
}

// Checks whether a symbol appears in the current flowing-names AVL set `fv` during macro-hygiene fixpoint iteration.
func xaMflNameInP(v any, fv any) any {
	return (symbolp(v) && (!(v == nil)) && (!(xaSbHasP(stringDowncase(alStr(v)), fv) == nil)))
}

// Tests whether any variable in a `bind`/`mv-let` binder list is in the flowing-names set `fv`.
func xaMflNamesInP(vs any, fv any) any {
	if (pairp(vs) == nil) {
		return nil
	} else if alTruthy(xaMflNameInP(alHead(vs), fv)) {
		return true
	} else {
		return xaMflNamesInP(alTail(vs), fv)
	}
}

// Recognizes `(quote ...)` forms during macro-hygiene flow analysis.
func xaMflQuoteFormP(x any) any {
	return (pairp(x) &&
		symbolp(alHead(x)) &&
		alEqual(stringDowncase(alStr(alHead(x))), "quote") &&
		pairp(alTail(x)))
}

// Recognizes quoted definition heads (`'def`, `'defun`, `'def-`, `'defun-local`, `'defmacro`) in `(list ...)` builders.
func xaMflDefinerQuoteP(x any) any {
	return alAnd(
		xaMflQuoteFormP(x),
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

// Thin recursive dispatch helper invoking `xa-mfl-expr` on a subexpression during macro-hygiene flow analysis.
func xaMflSub(e any, fl any, fv any, acc any) any {
	return xaMflExpr(e, fl, fv, acc)
}

// Folds `xa-mfl-sub` across an expression list under a uniform flow flag `fl`.
func xaMflList(xs any, fl any, fv any, acc any) any {
	if pairp(xs) {
		return xaMflList(alTail(xs), fl, fv, xaMflSub(alHead(xs), fl, fv, acc))
	} else {
		return acc
	}
}

// lookup arguments: quoted probes are only compared, the other arguments (the table) flow with the call
// a table that is itself computed (a call) and probed with a quoted key is data: its quoted keys must keep matching the
// plain probe, so it is not a template and the helpers building it keep their run-time values
// Recognizes non-quote call expressions so computed lookup tables probed by quoted keys stay unrewritten data.
func xaMflCallFormP(x any) any {
	return (pairp(x) && symbolp(alHead(x)) && (!alTruthy(xaMflQuoteFormP(x))))
}

// Checks whether any argument to a lookup call is a quoted probe literal.
func xaMflAnyQuoteP(xs any) any {
	if (!pairp(xs)) {
		return nil
	} else if alTruthy(xaMflQuoteFormP(alHead(xs))) {
		return true
	} else {
		return xaMflAnyQuoteP(alTail(xs))
	}
}

// Propagates macro-hygiene flow to lookup table arguments while excluding quoted probes and computed tables
// probed by quotes.
func xaMflLookupArgsIn(xs any, fl any, qp any, fv any, acc any) any {
	if pairp(xs) {
		return xaMflLookupArgsIn(
			alTail(xs),
			fl,
			qp,
			fv,
			xaMflSub(
				alHead(xs),
				alAnd(
					fl,
					func() any {
						return ((!alTruthy(xaMflQuoteFormP(alHead(xs)))) &&
							(!(alTruthy(qp) && alTruthy(xaMflCallFormP(alHead(xs))))))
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

// Entry point propagating macro-hygiene flow across `assoc`/`member`/`map-get`/`get` call arguments.
func xaMflLookupArgs(xs any, fl any, fv any, acc any) any {
	return xaMflLookupArgsIn(xs, fl, xaMflAnyQuoteP(xs), fv, acc)
}

// (list 'def 'name ...) builds a definition: the quoted name belongs to the use site
func xaMflListArgs(xs any, fv any, acc any) any {
	if (pairp(xs) && alTruthy(xaMflDefinerQuoteP(alHead(xs))) && pairp(alTail(xs))) {
		return xaMflList(
			alTail(alTail(xs)),
			true,
			fv,
			xaMflSub(nth(1, xs), (!(alTruthy(xaMflQuoteFormP(nth(1, xs))))), fv, acc),
		)
	} else {
		return xaMflList(xs, true, fv, acc)
	}
}

// Explicit-stack walk over a `quasiquote` body propagating macro-hygiene flow to depth-0 unquotes (except
// quoted `',x` data).
func xaMflQqLoop(stk any, fl any, fv any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		top := alHead(stk)
		q := alHead(top)
		depth := alTail(top)
		rem := alTail(stk)
		if (pairp(q) == nil) {
			return xaMflQqLoop(rem, fl, fv, acc)
		} else {
			hd := alHead(q)
			tl := alTail(q)
			if (symbolp(hd) && alEqual(stringDowncase(alStr(hd)), "__xa_vec_lit")) {
				return xaMflQqLoop(xaChkPushQqList(tl, depth, rem), fl, fv, acc)
			} else if (symbolp(hd) &&
				(alEqual(stringDowncase(alStr(hd)), "unquote") ||
					alEqual(stringDowncase(alStr(hd)), "unquote-splicing")) &&
				pairp(tl) &&
				(alTail(tl) == nil)) {
				if alEqual(depth, 0) {
					return xaMflQqLoop(rem, fl, fv, xaMflSub(alHead(tl), fl, fv, acc))
				} else {
					return xaMflQqLoop(alCons(alCons(alHead(tl), (depth - 1)), rem), fl, fv, acc)
				}
			} else if (symbolp(hd) &&
				alEqual(stringDowncase(alStr(hd)), "quasiquote") &&
				pairp(tl) &&
				(alTail(tl) == nil)) {
				return xaMflQqLoop(alCons(alCons(alHead(tl), (depth + 1)), rem), fl, fv, acc)
			} else if (symbolp(hd) &&
				alEqual(stringDowncase(alStr(hd)), "quote") &&
				alEqual(depth, 0) &&
				pairp(tl) &&
				(alTail(tl) == nil) &&
				alTruthy(xaMtpHoleP(alHead(tl)))) {
				return xaMflQqLoop(rem, fl, fv, xaMflSub(nth(1, alHead(tl)), nil, fv, acc))
			} else {
				return xaMflQqLoop(alCons(alCons(hd, depth), alCons(alCons(tl, depth), rem)), fl, fv, acc)
			}
		}
	}
}

// Propagates macro-hygiene flow across `cond` clauses, treating tests as non-flowing data and bodies as flowing.
func xaMflClauses(cls any, fl any, fv any, acc any) any {
	if (pairp(cls) == nil) {
		return acc
	} else {
		cl := alHead(cls)
		return xaMflClauses(
			alTail(cls),
			fl,
			fv,
			func() any {
				if (pairp(cl) == nil) {
					return acc
				} else if (pairp(alTail(cl)) == nil) {
					return xaMflSub(alHead(cl), fl, fv, acc)
				} else {
					return xaMflList(alTail(cl), fl, fv, xaMflSub(alHead(cl), nil, fv, acc))
				}
			}(),
		)
	}
}

// Propagates macro-hygiene flow across `case`/`match`/`recv-match` clause bodies while skipping keys/patterns.
func xaMflBodyClauses(cls any, fl any, fv any, acc any) any {
	if (pairp(cls) == nil) {
		return acc
	} else {
		cl := alHead(cls)
		return xaMflBodyClauses(
			alTail(cls),
			fl,
			fv,
			func() any { if pairp(cl) { return xaMflList(alTail(cl), fl, fv, acc) }; return acc }(),
		)
	}
}

// Propagates macro-hygiene flow into `let`/`let*` initializers only when their bound variable name is in `fv`.
func xaMflLetBnds(bnds any, fv any, acc any) any {
	if (pairp(bnds) == nil) {
		return acc
	} else {
		b := alHead(bnds)
		return xaMflLetBnds(
			alTail(bnds),
			fv,
			func() any {
				if (pairp(b) && pairp(alTail(b))) {
					return xaMflSub(
						nth(1, b),
						xaMflNameInP(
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

// Records flowing call nodes/callees and dispatches argument flow rules for consumer, derive, lookup,
// `list`, and general calls.
func xaMflCall(e any, hd any, hn any, tl any, fl any, fv any, acc any) any {
	acc1 := func() any { if (alTruthy(fl) && (!(hd == nil))) { return alCons(e, alCons(hn, acc)) }; return acc }()
	if alTruthy(xaMflConsumeP(hn)) {
		return xaMflList(tl, nil, fv, acc1)
	} else if alTruthy(xaMflDeriveP(hn)) {
		return xaMflList(tl, fl, fv, acc1)
	} else if alTruthy(xaMflLookupP(hn)) {
		return xaMflLookupArgs(tl, fl, fv, acc1)
	} else if (alEqual(hn, "map-get-or") || alEqual(hn, "get-or")) {
		if (pairp(tl) && pairp(alTail(tl))) {
			acc2 := xaMflLookupArgs([]any{alHead(tl), nth(1, tl)}, fl, fv, acc1)
			return xaMflList(alTail(alTail(tl)), fl, fv, acc2)
		} else {
			return xaMflList(tl, fl, fv, acc1)
		}
	} else if alEqual(hn, "list") {
		return xaMflListArgs(tl, fv, acc1)
	} else {
		return xaMflList(tl, true, fv, acc1)
	}
}

// Core macro-hygiene flow walker collecting template quasiquotes, flowing quoted symbols, and flowing
// variable/helper names.
func xaMflExpr(e any, fl any, fv any, acc any) any {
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
			return xaMflList(e, true, fv, acc)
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
					return xaMflQqLoop(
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
					return xaMflList(alTail(tl), fl, fv, xaMflSub(alHead(tl), nil, fv, acc))
				} else {
					return acc
				}
			} else if alEqual(hn, "cond") {
				return xaMflClauses(tl, fl, fv, acc)
			} else if (alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) {
				if pairp(tl) {
					return xaMflList(alTail(tl), fl, fv, xaMflLetBnds(alHead(tl), fv, acc))
				} else {
					return acc
				}
			} else if (alEqual(hn, "bind") || alEqual(hn, "mv-let")) {
				if (pairp(tl) && pairp(alTail(tl))) {
					return xaMflList(
						alTail(alTail(tl)),
						fl,
						fv,
						xaMflSub(nth(1, tl), xaMflNamesInP(alHead(tl), fv), fv, acc),
					)
				} else {
					return acc
				}
			} else if alEqual(hn, "lambda") {
				if pairp(tl) {
					return xaMflList(alTail(tl), fl, fv, acc)
				} else {
					return acc
				}
			} else if alEqual(hn, "case") {
				if pairp(tl) {
					return xaMflBodyClauses(alTail(tl), fl, fv, xaMflSub(alHead(tl), nil, fv, acc))
				} else {
					return acc
				}
			} else if alEqual(hn, "match") {
				if pairp(tl) {
					return xaMflBodyClauses(alTail(tl), fl, fv, xaMflSub(alHead(tl), true, fv, acc))
				} else {
					return acc
				}
			} else if alEqual(hn, "recv-match") {
				return xaMflBodyClauses(tl, fl, fv, acc)
			} else if (alEqual(hn, "and") ||
				alEqual(hn, "or") ||
				alEqual(hn, "progn") ||
				alEqual(hn, "values") ||
				alEqual(hn, "catch-return") ||
				alEqual(hn, "return-val") ||
				alEqual(hn, "with-arena") ||
				alEqual(hn, "future") ||
				alEqual(hn, "->>")) {
				return xaMflList(tl, fl, fv, acc)
			} else {
				return xaMflCall(e, hd, hn, tl, fl, fv, acc)
			}
		}
	}
}

// Walks a function/macro body sequence so only the final tail expression inherits return flow `t`.
func xaMflBodyLoop(xs any, fv any, acc any) any {
	if (pairp(xs) == nil) {
		return acc
	} else if (pairp(alTail(xs)) == nil) {
		return xaMflSub(alHead(xs), true, fv, acc)
	} else {
		return xaMflBodyLoop(alTail(xs), fv, xaMflSub(alHead(xs), nil, fv, acc))
	}
}

// the analysable functions of a module: (macro-p name body-forms); macros always return their body's value,
// helper functions only when some flowing position names them (name in fv)
func xaMflSpecs(forms any, acc any) any {
	if (pairp(forms) == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		return xaMflSpecs(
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
						(!(xaDefHdrName(nth(1, f)) == nil))) {
						return alCons([]any{
							nil,
							stringDowncase(alStr(xaDefHdrName(nth(1, f)))),
							nth(4, xaSplitDefunSig(alTail(alTail(alTail(f))))),
						}, acc)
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

// Fast-path check reporting whether a module defines at least one `defmacro` needing hygiene flow analysis.
func xaMflHasMacroP(specs any) any {
	if (specs == nil) {
		return nil
	} else if alTruthy(alHead(alHead(specs))) {
		return true
	} else {
		return xaMflHasMacroP(alTail(specs))
	}
}

// Runs one flow-analysis sweep over all module macros plus any helper functions currently in `fv`.
func xaMflPass(specs any, fv any, acc any) any {
	if (specs == nil) {
		return acc
	} else {
		sp := alHead(specs)
		return xaMflPass(
			alTail(specs),
			fv,
			func() any { if (alTruthy(nth(0, sp)) || (!(xaSbHasP(nth(1, sp), fv) == nil))) { return xaMflBodyLoop(nth(2, sp), fv, acc) }; return acc }(),
		)
	}
}

// Adds newly discovered flowing variable and helper names from a pass accumulator into the `fv` AVL set.
func xaMflGrow(acc any, fv any) any {
	if (acc == nil) {
		return fv
	} else if (stringp(alHead(acc)) && (xaSbHasP(alHead(acc), fv) == nil)) {
		return xaMflGrow(alTail(acc), xaAvlPut(alHead(acc), true, fv))
	} else {
		return xaMflGrow(alTail(acc), fv)
	}
}

// Filters the pass accumulator down to AST pair nodes proven to flow into macro expansions.
func xaMflNodes(acc any, out any) any {
	if (acc == nil) {
		return out
	} else if pairp(alHead(acc)) {
		return xaMflNodes(alTail(acc), alCons(alHead(acc), out))
	} else {
		return xaMflNodes(alTail(acc), out)
	}
}

// Iterates `xa-mfl-pass` to a fixpoint over `fv`, returning `(flowing-names . template-nodes)` for the module.
func xaMflFix(specs any, fv any) any {
	acc := xaMflPass(specs, fv, nil)
	nf := xaMflGrow(acc, fv)
	if alEq(nf, fv) {
		return alCons(fv, xaMflNodes(acc, nil))
	} else {
		return xaMflFix(specs, nf)
	}
}

// (flowing-names . template-nodes) of a module body (list of forms)
func xaMflModule(forms any) any {
	specs := xaMflSpecs(forms, nil)
	if alTruthy(xaMflHasMacroP(specs)) {
		return xaMflFix(specs, nil)
	} else {
		return alCons(nil, nil)
	}
}

// ---- scope-aware template walker ----
// Recognizes 1-argument `unquote` or `unquote-splicing` template holes inside a quasiquote.
func xaMtpHoleP(x any) any {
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

// Rewrites the expression inside a macro-template `,x` or `,@x` hole in the defining macro's lexical environment.
func xaMtpHole(x any, mlex any, env any) any {
	return []any{alHead(x), xaModRwExpr(nth(1, x), mlex, env)}
}

// template data / unsupported shapes: nothing is renamed, only unquote holes are processed
func xaMtpOpaque(f any, mlex any, env any) any {
	return xaModRwQqEval(f, 0, mlex, env, nil)
}

// Qualifies a free symbol inside a macro template while leaving unrecognized pre-qualified `other/name`
// symbols untouched.
func xaMtpSym(s any, sc any, env any) any {
	nm := stringDowncase(alStr(s))
	sl := xaModLastSlash(nm, 0, -1)
	if ((sl >= 0) && ((sl <= 0) || (xaSbHasP(alSub(nm, 0, sl), nth(5, env)) == nil))) {
		return s
	} else {
		return xaModRwSym(s, sc, nil, env)
	}
}

// Adds a parameter or binder symbol (ignoring `&rest` and holes) to the template walker's local scope set.
func xaMtpBind(x any, sc any) any {
	s := func() any { if (pairp(x) && (xaMtpHoleP(x) == nil)) { return alHead(x) }; return x }()
	if (symbolp(s) && (!(s == nil)) && (!(alEqual(stringDowncase(alStr(s)), "&rest")))) {
		return xaAvlPut(stringDowncase(alStr(s)), true, sc)
	} else {
		return sc
	}
}

// Reverses accumulated prefix elements onto a dotted or unquoted tail during template list rewriting.
func xaMtpRevOnto(acc any, tail any) any {
	if (acc == nil) {
		return tail
	} else {
		return xaMtpRevOnto(alTail(acc), alCons(alHead(acc), tail))
	}
}

// Thin dispatch helper invoking `xa-mtp-expr-tp` on a template subform with the active type-parameter set.
func xaMtpSub(f any, sc any, mlex any, env any, tpset any) any {
	return xaMtpExprTp(f, sc, mlex, env, tpset)
}

// Rewrites a template list element-by-element while preserving improper tails and unquote-tail holes.
func xaMtpListLoop(xs any, sc any, mlex any, env any, tpset any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if (pairp(xs) == nil) {
		return xaMtpRevOnto(acc, xs)
	} else if alTruthy(xaMtpHoleP(xs)) {
		return xaMtpRevOnto(acc, xaMtpHole(xs, mlex, env))
	} else {
		return xaMtpListLoop(
			alTail(xs),
			sc,
			mlex,
			env,
			tpset,
			alCons(xaMtpSub(alHead(xs), sc, mlex, env, tpset), acc),
		)
	}
}

// Entry point rewriting all elements of a code list inside a macro quasiquote template.
func xaMtpList(xs any, sc any, mlex any, env any, tpset any) any {
	return xaMtpListLoop(xs, sc, mlex, env, tpset, nil)
}

// names a (proper) parameter / variable list binds; nil when the shape is not a plain list of symbols,
// typed pairs (name type [default]) and unquote holes
func xaMtpParamsOk(ps any) any {
	if (ps == nil) {
		return true
	} else if (pairp(ps) == nil) {
		return nil
	} else if alTruthy(xaMtpHoleP(ps)) {
		return true
	} else {
		p := alHead(ps)
		if (symbolp(p) ||
			alTruthy(xaMtpHoleP(p)) ||
			(pairp(p) &&
				(symbolp(alHead(p)) || alTruthy(xaMtpHoleP(alHead(p)))) &&
				pairp(alTail(p)) &&
				alTruthy(xaProperListP(p)) &&
				(xaListLen(p) <= 3))) {
			return xaMtpParamsOk(alTail(ps))
		} else {
			return nil
		}
	}
}

// Qualifies a non-hole type symbol inside a macro template while keeping `!T` unique annotations, `tpset` type
// parameters, and unrecognized pre-qualified `other/T` symbols unprefixed.
func xaMtpTypeSym(s any, tpset any, env any) any {
	raw := alStr(s)
	if ((alLen(raw) > 0) && alEqual(alAt(raw, 0), 33)) {
		return s
	} else {
		nm := stringDowncase(raw)
		sl := xaModLastSlash(nm, 0, -1)
		if ((sl >= 0) && ((sl <= 0) || (xaSbHasP(alSub(nm, 0, sl), nth(5, env)) == nil))) {
			return s
		} else {
			return xaModRwSym(s, tpset, true, env)
		}
	}
}

// Explicit-stack evaluator qualifying compound template type annotations while routing unquote holes at any depth
// through `xa-mtp-hole` in the macro's lexical environment.
func xaMtpTypeEval(texpr any, tpset any, mlex any, env any, kstk any) any {
	if alTruthy(xaMtpHoleP(texpr)) {
		return xaMtpTypeCont(xaMtpHole(texpr, mlex, env), tpset, mlex, env, kstk)
	} else if (symbolp(texpr) && (!(texpr == nil))) {
		return xaMtpTypeCont(xaMtpTypeSym(texpr, tpset, env), tpset, mlex, env, kstk)
	} else if pairp(texpr) {
		return xaMtpTypeEval(alHead(texpr), tpset, mlex, env, alCons([]any{0, nil, alTail(texpr)}, kstk))
	} else {
		return xaMtpTypeCont(texpr, tpset, mlex, env, kstk)
	}
}

// Continuation step of `xa-mtp-type-eval` rebuilding rewritten compound template type lists and unquote tails.
func xaMtpTypeCont(val any, tpset any, mlex any, env any, kstk any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		ndone := alCons(val, nth(1, fr))
		todo := nth(2, fr)
		if (todo == nil) {
			return xaMtpTypeCont(reverse(ndone), tpset, mlex, env, rem)
		} else if alTruthy(xaMtpHoleP(todo)) {
			return xaMtpTypeCont(xaMtpRevOnto(ndone, xaMtpHole(todo, mlex, env)), tpset, mlex, env, rem)
		} else if (pairp(todo) == nil) {
			return xaMtpTypeCont(xaMtpRevOnto(ndone, todo), tpset, mlex, env, rem)
		} else {
			return xaMtpTypeEval(alHead(todo), tpset, mlex, env, alCons([]any{0, ndone, alTail(todo)}, rem))
		}
	}
}

// Rewrites a template type annotation recursively so unquote holes at any depth run in the macro's lexical
// environment while non-hole type names are module-qualified with `tpset` left unprefixed.
func xaMtpType(texpr any, tpset any, mlex any, env any) any {
	return xaMtpTypeEval(texpr, tpset, mlex, env, nil)
}

// Collects literal parameter binders before any refinement is rewritten, leaving unquote holes opaque.
func xaMtpParamsScope(ps any, sc any) any {
	if ((pairp(ps) == nil) || alTruthy(xaMtpHoleP(ps))) {
		return sc
	} else {
		return xaMtpParamsScope(alTail(ps), xaMtpBind(alHead(ps), sc))
	}
}

// Rewrites parameter type annotations and refinements using the full parameter scope for predicates.
func xaMtpParamsLoop(ps any, sc any, mlex any, env any, tpset any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else if (pairp(ps) == nil) {
		return xaMtpRevOnto(acc, ps)
	} else if alTruthy(xaMtpHoleP(ps)) {
		return xaMtpRevOnto(acc, xaMtpHole(ps, mlex, env))
	} else {
		p := alHead(ps)
		return xaMtpParamsLoop(
			alTail(ps),
			sc,
			mlex,
			env,
			tpset,
			alCons(func() any {
				if alTruthy(xaMtpHoleP(p)) {
					return xaMtpHole(p, mlex, env)
				} else if pairp(p) {
					pn := func() any { if alTruthy(xaMtpHoleP(alHead(p))) { return xaMtpHole(alHead(p), mlex, env) }; return alHead(p) }()
					if pairp(alTail(alTail(p))) {
						return []any{pn, xaMtpType(nth(1, p), tpset, mlex, env), xaMtpSub(nth(2, p), sc, mlex, env, tpset)}
					} else {
						return []any{pn, xaMtpType(nth(1, p), tpset, mlex, env)}
					}
				} else {
					return p
				}
			}(), acc),
		)
	}
}

// Returns the rewritten binder list and its full lexical scope for the template's body and contracts.
func xaMtpParams(ps any, sc any, mlex any, env any, tpset any) any {
	psc := xaMtpParamsScope(ps, sc)
	return alCons(xaMtpParamsLoop(ps, psc, mlex, env, tpset, nil), psc)
}

// Rewrites a `(lambda params [-> ret] body...)` form inside a macro template with parameter scoping, falling back to
// opaque on exotic shapes.
func xaMtpLambda(f any, sc any, mlex any, env any, tpset any) any {
	if (pairp(alTail(f)) && alTruthy(xaMtpParamsOk(nth(1, f)))) {
		pr := xaMtpParams(nth(1, f), sc, mlex, env, tpset)
		rest := alTail(alTail(f))
		if alTruthy(xaDefunHasRetP(rest)) {
			return alCons(alHead(f), alCons(alHead(pr), alCons(alSym("->"), alCons(xaMtpType(nth(1, rest), tpset, mlex, env), xaMtpList(alTail(alTail(rest)), alTail(pr), mlex, env, tpset)))))
		} else {
			return alCons(alHead(f), alCons(alHead(pr), xaMtpList(rest, alTail(pr), mlex, env, tpset)))
		}
	} else {
		return xaMtpOpaque(f, mlex, env)
	}
}

// Validates a template def header: a symbol, a hole, or a generic `(name tp...)` whose head is a symbol or hole
// and whose type parameters are plain symbols.
func xaMtpDefHdrOk(hdr any) any {
	if symbolp(hdr) {
		return (!(hdr == nil))
	} else if alTruthy(xaMtpHoleP(hdr)) {
		return true
	} else if (pairp(hdr) &&
		alTruthy(xaProperListP(hdr)) &&
		pairp(alTail(hdr)) &&
		((symbolp(alHead(hdr)) && (!(alHead(hdr) == nil))) || alTruthy(xaMtpHoleP(alHead(hdr))))) {
		return xaMtpSymsP(alTail(hdr))
	} else {
		return nil
	}
}

// Tests that every element of a proper list is a non-nil symbol (template generic type parameters).
func xaMtpSymsP(xs any) any {
	if (xs == nil) {
		return true
	} else if (symbolp(alHead(xs)) && (!(alHead(xs) == nil))) {
		return xaMtpSymsP(alTail(xs))
	} else {
		return nil
	}
}

// Explicit-stack predicate detecting whether a template return-annotation subform mentions `result` outside
// quoted data and unquote holes.
func xaMtpMentionsResultP(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		expr := alHead(stk)
		rem := alTail(stk)
		if alTruthy(xaMtpHoleP(expr)) {
			return xaMtpMentionsResultP(rem)
		} else if symbolp(expr) {
			if alEqual(stringDowncase(alStr(expr)), "result") {
				return true
			} else {
				return xaMtpMentionsResultP(rem)
			}
		} else if pairp(expr) {
			hd := alHead(expr)
			if (symbolp(hd) &&
				(alEqual(stringDowncase(alStr(hd)), "quote") || alEqual(alStr(hd), "__xa_vec_lit"))) {
				return xaMtpMentionsResultP(rem)
			} else {
				return xaMtpMentionsResultP(alCons(alHead(expr), alCons(alTail(expr), rem)))
			}
		} else {
			return xaMtpMentionsResultP(rem)
		}
	}
}

// Mirrors `xa-mod-rw-ret-sig`: decides whether a 2-element `(T P)` template return spec is a refinement
// `(Type (pred result ...))` rather than a generic type application, handling unquote holes cleanly.
func xaMtpRetRefinedP(rawret any, env any, tpset any) any {
	t0 := alHead(rawret)
	p0 := nth(1, rawret)
	resIsTp := ((!(tpset == nil)) && (!(xaSbHasP("result", tpset) == nil)))
	mentRes := alAnd((resIsTp == nil), func() any { return xaMtpMentionsResultP([]any{p0}) })
	if ((pairp(p0) == nil) || alTruthy(xaMtpHoleP(p0))) {
		return nil
	} else if alTruthy(xaMtpHoleP(t0)) {
		return alOr(mentRes, func() any { return xaRetPredHeadCtxP(p0, []any{alSym("env"), env}) })
	} else if symbolp(t0) {
		ts := stringDowncase(alStr(t0))
		if (alEqual(ts, "values") ||
			alEqual(ts, "fn") ||
			alEqual(ts, "struct") ||
			alEqual(ts, "?") ||
			alEqual(ts, "tuple")) {
			return nil
		} else if (alEqual(xaModTypeArity(t0, env), 1) && (mentRes == nil)) {
			return nil
		} else if ((alEqual(ts, "list") ||
				alEqual(ts, "vec") ||
				alEqual(ts, "pvec") ||
				alEqual(ts, "!vec") ||
				alEqual(ts, "future") ||
				alEqual(ts, "pid")) &&
			(mentRes == nil) &&
			(xaRetPredHeadCtxP(p0, []any{alSym("env"), env}) == nil)) {
			return nil
		} else {
			return true
		}
	} else {
		return true
	}
}

// Rewrites a template def's `->` return spec: a hole in the macro's lexical environment, a refinement as a
// rewritten type plus a predicate scoped over params and `result`, otherwise a rewritten compound type.
func xaMtpRet(rawret any, sc any, mlex any, env any, tpset any) any {
	if alTruthy(xaMtpHoleP(rawret)) {
		return xaMtpHole(rawret, mlex, env)
	} else if (pairp(rawret) &&
		alTruthy(xaProperListP(rawret)) &&
		pairp(alTail(rawret)) &&
		(alTail(alTail(rawret)) == nil) &&
		alTruthy(xaMtpRetRefinedP(rawret, env, tpset))) {
		return []any{
			xaMtpType(alHead(rawret), tpset, mlex, env),
			xaMtpExprTp(nth(1, rawret), xaAvlPut("result", true, sc), mlex, env, tpset),
		}
	} else {
		return xaMtpType(rawret, tpset, mlex, env)
	}
}

// Rewrites leading `requires`/`ensures`/`decreases` clauses of a template `def` body (putting `result` in scope
// only inside `ensures`), then rewrites the remaining body forms without `result` in scope.
func xaMtpContractsBody(xs any, sc any, mlex any, env any, tpset any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else if (pairp(xs) == nil) {
		return xaMtpRevOnto(acc, xs)
	} else if alTruthy(xaMtpHoleP(xs)) {
		return xaMtpRevOnto(acc, xaMtpHole(xs, mlex, env))
	} else {
		f := alHead(xs)
		if alTruthy(xaMtpHoleP(f)) {
			return xaMtpContractsBody(alTail(xs), sc, mlex, env, tpset, alCons(xaMtpHole(f, mlex, env), acc))
		} else if ((!(alTail(xs) == nil)) && pairp(f) && symbolp(alHead(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if alEqual(hn, "ensures") {
				return xaMtpContractsBody(
					alTail(xs),
					sc,
					mlex,
					env,
					tpset,
					alCons(alCons(alHead(f), xaMtpList(alTail(f), xaAvlPut("result", true, sc), mlex, env, tpset)), acc),
				)
			} else if (alEqual(hn, "requires") || alEqual(hn, "decreases")) {
				return xaMtpContractsBody(
					alTail(xs),
					sc,
					mlex,
					env,
					tpset,
					alCons(alCons(alHead(f), xaMtpList(alTail(f), sc, mlex, env, tpset)), acc),
				)
			} else {
				return xaMtpListLoop(xs, sc, mlex, env, tpset, acc)
			}
		} else {
			return xaMtpListLoop(xs, sc, mlex, env, tpset, acc)
		}
	}
}

// (def name params [-> ret] [caps] body...) emitted by a template, with a plain, hole, or generic `(name tp...)`
// header (a nested `defmacro` keeps its plain body): the name belongs to the use site, params scope contracts and
// body (`result` only in return refinements and `ensures`), and parameter/return/body types thread `tpset`.
func xaMtpDef(f any, sc any, mlex any, env any, tpset any) any {
	hdr := func() any { if pairp(alTail(f)) { return nth(1, f) }; return nil }()
	shapeOk := alAnd(
		pairp(alTail(f)),
		func() any {
			return alAnd(
				pairp(alTail(alTail(f))),
				func() any {
					return alAnd(
						xaMtpDefHdrOk(hdr),
						func() any {
							return alAnd(
								alOr(
									symbolp(hdr),
									func() any {
										return alOr(
											xaMtpHoleP(hdr),
											func() any {
												return (alEqual(stringDowncase(alStr(alHead(f))), "defmacro") == nil)
											},
										)
									},
								),
								func() any {
									return xaMtpParamsOk(nth(2, f))
								},
							)
						},
					)
				},
			)
		},
	)
	isdm := alEqual(stringDowncase(alStr(alHead(f))), "defmacro")
	sig := func() any {
		if (shapeOk == nil) {
			return nil
		} else if alTruthy(isdm) {
			return []any{nil, nil, nil, nil, alTail(alTail(alTail(f)))}
		} else {
			return xaSplitDefunSig(alTail(alTail(alTail(f))))
		}
	}()
	if alTruthy(shapeOk) {
		genp := (pairp(hdr) && (xaMtpHoleP(hdr) == nil))
		tpset1 := func() any { if alTruthy(genp) { return xaStrListToAvl(xaMtpTparamNames(alTail(hdr), nil), tpset) }; return tpset }()
		pr := xaMtpParams(nth(2, f), sc, mlex, env, tpset1)
		bsc := alTail(pr)
		nhdr := func() any {
			if alTruthy(xaMtpHoleP(hdr)) {
				return xaMtpHole(hdr, mlex, env)
			} else if (alTruthy(genp) && alTruthy(xaMtpHoleP(alHead(hdr)))) {
				return alCons(xaMtpHole(alHead(hdr), mlex, env), alTail(hdr))
			} else {
				return hdr
			}
		}()
		nret := func() any { if alTruthy(nth(0, sig)) { return xaMtpRet(nth(1, sig), bsc, mlex, env, tpset1) }; return nil }()
		nbody := func() any { if alTruthy(isdm) { return xaMtpList(nth(4, sig), bsc, mlex, env, tpset1) }; return xaMtpContractsBody(nth(4, sig), bsc, mlex, env, tpset1, nil) }()
		withcap := func() any { if alTruthy(nth(2, sig)) { return alCons(xaMtpOpaque(nth(3, sig), mlex, env), nbody) }; return nbody }()
		return alCons(alHead(f), alCons(nhdr, alCons(alHead(pr), func() any { if alTruthy(nth(0, sig)) { return alCons(alSym("->"), alCons(nret, withcap)) }; return withcap }())))
	} else {
		return xaMtpOpaque(f, mlex, env)
	}
}

// Lowercase names of a template def's generic type parameter symbols.
func xaMtpTparamNames(tps any, acc any) any {
	if (tps == nil) {
		return reverse(acc)
	} else {
		return xaMtpTparamNames(alTail(tps), alCons(stringDowncase(alStr(alHead(tps))), acc))
	}
}

// Validates that a template `let`/`let*`/`par-let` binding list has recognizable binder shapes before
// scope-aware rewriting.
func xaMtpBndsOk(bnds any) any {
	if (bnds == nil) {
		return true
	} else if (pairp(bnds) == nil) {
		return nil
	} else {
		b := alHead(bnds)
		if ((symbolp(b) && (!(b == nil))) ||
			alTruthy(xaMtpHoleP(b)) ||
			(pairp(b) &&
				alTruthy(xaProperListP(b)) &&
				pairp(alTail(b)) &&
				(alTail(alTail(b)) == nil) &&
				(symbolp(alHead(b)) ||
					alTruthy(xaMtpHoleP(alHead(b))) ||
					(pairp(alHead(b)) &&
						(symbolp(alHead(alHead(b))) || alTruthy(xaMtpHoleP(alHead(alHead(b))))) &&
						pairp(alTail(alHead(b))) &&
						(alTail(alTail(alHead(b))) == nil))))) {
			return xaMtpBndsOk(alTail(bnds))
		} else {
			return nil
		}
	}
}

// rewrite the inits of a let-style binding list; returns (rewritten-bindings . scope-for-body)
func xaMtpBndsLoop(bnds any, sc any, isstar any, nsc any, mlex any, env any, tpset any, acc any) any {
	if (pairp(bnds) == nil) {
		return alCons(reverse(acc), nsc)
	} else {
		b := alHead(bnds)
		if alTruthy(xaMtpHoleP(b)) {
			return xaMtpBndsLoop(
				alTail(bnds),
				sc,
				isstar,
				nsc,
				mlex,
				env,
				tpset,
				alCons(xaMtpHole(b, mlex, env), acc),
			)
		} else if pairp(b) {
			lhs := alHead(b)
			init := xaMtpSub(
				nth(1, b),
				func() any { if alTruthy(isstar) { return nsc }; return sc }(),
				mlex,
				env,
				tpset,
			)
			nlhs := func() any {
				if alTruthy(xaMtpHoleP(lhs)) {
					return xaMtpHole(lhs, mlex, env)
				} else if pairp(lhs) {
					return []any{
						func() any { if alTruthy(xaMtpHoleP(alHead(lhs))) { return xaMtpHole(alHead(lhs), mlex, env) }; return alHead(lhs) }(),
						xaMtpType(nth(1, lhs), tpset, mlex, env),
					}
				} else {
					return lhs
				}
			}()
			return xaMtpBndsLoop(
				alTail(bnds),
				sc,
				isstar,
				xaMtpBind(lhs, nsc),
				mlex,
				env,
				tpset,
				alCons([]any{nlhs, init}, acc),
			)
		} else {
			return xaMtpBndsLoop(alTail(bnds), sc, isstar, xaMtpBind(b, nsc), mlex, env, tpset, alCons(b, acc))
		}
	}
}

// Rewrites a template `let`/`let*`/`par-let` with proper parallel/sequential scoping, falling back to
// opaque on exotic shapes.
func xaMtpLet(f any, sc any, mlex any, env any, tpset any) any {
	bnds := nth(1, f)
	if (pairp(alTail(f)) == nil) {
		return xaMtpOpaque(f, mlex, env)
	} else if alTruthy(xaMtpHoleP(bnds)) {
		return alCons(alHead(f), alCons(xaMtpHole(bnds, mlex, env), xaMtpList(alTail(alTail(f)), sc, mlex, env, tpset)))
	} else if alTruthy(xaMtpBndsOk(bnds)) {
		isstar := alEqual(stringDowncase(alStr(alHead(f))), "let*")
		br := xaMtpBndsLoop(bnds, sc, isstar, sc, mlex, env, tpset, nil)
		return alCons(alHead(f), alCons(alHead(br), xaMtpList(alTail(alTail(f)), alTail(br), mlex, env, tpset)))
	} else {
		return xaMtpOpaque(f, mlex, env)
	}
}

// Rewrites a template `bind`/`mv-let` form, qualifying the producer in outer scope and body in extended binder scope.
func xaMtpBindForm(f any, sc any, mlex any, env any, tpset any) any {
	if (pairp(alTail(f)) && pairp(alTail(alTail(f))) && alTruthy(xaMtpParamsOk(nth(1, f)))) {
		pr := xaMtpParams(nth(1, f), sc, mlex, env, tpset)
		return alCons(alHead(f), alCons(alHead(pr), alCons(xaMtpSub(nth(2, f), sc, mlex, env, tpset), xaMtpList(alTail(alTail(alTail(f))), alTail(pr), mlex, env, tpset))))
	} else {
		return xaMtpOpaque(f, mlex, env)
	}
}

// Rewrites all `cond` clauses inside a macro template while preserving unquote-hole clauses and dotted tails.
func xaMtpCondCls(cls any, sc any, mlex any, env any, tpset any, acc any) any {
	if (cls == nil) {
		return reverse(acc)
	} else if (pairp(cls) == nil) {
		return xaMtpRevOnto(acc, cls)
	} else if alTruthy(xaMtpHoleP(cls)) {
		return xaMtpRevOnto(acc, xaMtpHole(cls, mlex, env))
	} else {
		cl := alHead(cls)
		return xaMtpCondCls(
			alTail(cls),
			sc,
			mlex,
			env,
			tpset,
			alCons(func() any { if alTruthy(xaMtpHoleP(cl)) { return xaMtpHole(cl, mlex, env) }; return xaMtpList(cl, sc, mlex, env, tpset) }(), acc),
		)
	}
}

// Rewrites `case` clause bodies inside a macro template while keeping key datums opaque (only expanding unquote holes).
func xaMtpCaseCls(cls any, sc any, mlex any, env any, tpset any, acc any) any {
	if (cls == nil) {
		return reverse(acc)
	} else if (pairp(cls) == nil) {
		return xaMtpRevOnto(acc, cls)
	} else if alTruthy(xaMtpHoleP(cls)) {
		return xaMtpRevOnto(acc, xaMtpHole(cls, mlex, env))
	} else {
		cl := alHead(cls)
		return xaMtpCaseCls(
			alTail(cls),
			sc,
			mlex,
			env,
			tpset,
			alCons(func() any {
				if alTruthy(xaMtpHoleP(cl)) {
					return xaMtpHole(cl, mlex, env)
				} else if pairp(cl) {
					return alCons(xaMtpOpaque(alHead(cl), mlex, env), xaMtpList(alTail(cl), sc, mlex, env, tpset))
				} else {
					return cl
				}
			}(), acc),
		)
	}
}

// Explicit-stack check detecting whether a template match pattern contains any `,` or `,@` unquote holes.
func xaMtpPatHasHole(stk any) any {
	if (stk == nil) {
		return nil
	} else if alTruthy(xaMtpHoleP(alHead(stk))) {
		return true
	} else if pairp(alHead(stk)) {
		return xaMtpPatHasHole(alCons(alHead(alHead(stk)), alCons(alTail(alHead(stk)), alTail(stk))))
	} else {
		return xaMtpPatHasHole(alTail(stk))
	}
}

// variables an opaque (hole-carrying) pattern may bind: every symbol except list heads, quoted data, _ and t
func xaMtpPatSyms(stk any, sc any) any {
	if (stk == nil) {
		return sc
	} else if symbolp(alHead(stk)) {
		s := stringDowncase(alStr(alHead(stk)))
		if ((alHead(stk) == nil) || alEqual(s, "_") || alEqual(s, "t")) {
			return xaMtpPatSyms(alTail(stk), sc)
		} else {
			return xaMtpPatSyms(alTail(stk), xaAvlPut(s, true, sc))
		}
	} else if pairp(alHead(stk)) {
		p := alHead(stk)
		if (symbolp(alHead(p)) &&
			(alEqual(stringDowncase(alStr(alHead(p))), "quote") ||
				alEqual(stringDowncase(alStr(alHead(p))), "__xa_vec_lit"))) {
			return xaMtpPatSyms(alTail(stk), sc)
		} else {
			return xaMtpPatSyms(
				alCons(func() any { if symbolp(alHead(p)) { return alTail(p) }; return alHead(p) }(), alCons(func() any { if symbolp(alHead(p)) { return nil }; return alTail(p) }(), alTail(stk))),
				sc,
			)
		}
	} else {
		return xaMtpPatSyms(alTail(stk), sc)
	}
}

// Rewrites `match`/`recv-match` clauses in a macro template with pattern-bound variables shadowing module bindings.
func xaMtpMatchCls(cls any, isrecv any, sc any, mlex any, env any, tpset any, acc any) any {
	if (cls == nil) {
		return reverse(acc)
	} else if (pairp(cls) == nil) {
		return xaMtpRevOnto(acc, cls)
	} else if alTruthy(xaMtpHoleP(cls)) {
		return xaMtpRevOnto(acc, xaMtpHole(cls, mlex, env))
	} else {
		cl := alHead(cls)
		return xaMtpMatchCls(
			alTail(cls),
			isrecv,
			sc,
			mlex,
			env,
			tpset,
			alCons(func() any {
				if alTruthy(xaMtpHoleP(cl)) {
					return xaMtpHole(cl, mlex, env)
				} else if (pairp(cl) == nil) {
					return cl
				} else if (alTruthy(isrecv) &&
					pairp(alHead(cl)) &&
					symbolp(alHead(alHead(cl))) &&
					alEqual(stringDowncase(alStr(alHead(alHead(cl)))), ":after") &&
					pairp(alTail(alHead(cl)))) {
					return alCons([]any{alHead(alHead(cl)), xaMtpSub(nth(1, alHead(cl)), sc, mlex, env, tpset)}, xaMtpList(alTail(cl), sc, mlex, env, tpset))
				} else if alTruthy(xaMtpPatHasHole([]any{alHead(cl)})) {
					return alCons(xaMtpOpaque(alHead(cl), mlex, env), xaMtpList(alTail(cl), xaMtpPatSyms([]any{alHead(cl)}, sc), mlex, env, tpset))
				} else {
					pr := xaModPatEval(alHead(cl), nil, env, sc, nil)
					return alCons(alHead(pr), xaMtpList(alTail(cl), alTail(pr), mlex, env, tpset))
				}
			}(), acc),
		)
	}
}

// Qualifies a macro-template call head, rewriting unshadowed control/effectful builtins to unshadowable `__xa_b_*` aliases.
func xaMtpCallHead(s any, sc any, env any) any {
	r := xaMtpSym(s, sc, env)
	if (symbolp(r) && alEq(r, s) && (!(s == nil))) {
		nm := stringDowncase(alStr(s))
		if ((xaSbHasP(nm, sc) == nil) && alTruthy(xaMtpShieldedBiP(nm))) {
			return alSym(alCat("__xa_b_", nm))
		} else {
			return r
		}
	} else {
		return r
	}
}

// Core scope-aware macro-template walker qualifying free module symbols while threading `tpset` into nested
// type annotations and leaving binders, quotes, and decls intact.
func xaMtpExprTp(f any, sc any, mlex any, env any, tpset any) any {
	if (pairp(f) == nil) {
		if (symbolp(f) && (!(f == nil))) {
			return xaMtpSym(f, sc, env)
		} else {
			return f
		}
	} else if alTruthy(xaMtpHoleP(f)) {
		return xaMtpHole(f, mlex, env)
	} else if (xaProperListP(f) == nil) {
		return xaMtpOpaque(f, mlex, env)
	} else if (symbolp(alHead(f)) == nil) {
		return xaMtpList(f, sc, mlex, env, tpset)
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
			return xaMtpOpaque(f, mlex, env)
		} else if (alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) {
			return xaMtpLet(f, sc, mlex, env, tpset)
		} else if alEqual(hn, "lambda") {
			return xaMtpLambda(f, sc, mlex, env, tpset)
		} else if (alEqual(hn, "bind") || alEqual(hn, "mv-let")) {
			return xaMtpBindForm(f, sc, mlex, env, tpset)
		} else if (alEqual(hn, "def") ||
			alEqual(hn, "defun") ||
			alEqual(hn, "def-") ||
			alEqual(hn, "defun-local") ||
			alEqual(hn, "defmacro")) {
			return xaMtpDef(f, sc, mlex, env, tpset)
		} else if alEqual(hn, "cond") {
			return alCons(alHead(f), xaMtpCondCls(alTail(f), sc, mlex, env, tpset, nil))
		} else if alEqual(hn, "case") {
			if pairp(alTail(f)) {
				return alCons(alHead(f), alCons(xaMtpSub(nth(1, f), sc, mlex, env, tpset), xaMtpCaseCls(alTail(alTail(f)), sc, mlex, env, tpset, nil)))
			} else {
				return f
			}
		} else if alEqual(hn, "match") {
			if pairp(alTail(f)) {
				return alCons(alHead(f), alCons(xaMtpSub(nth(1, f), sc, mlex, env, tpset), xaMtpMatchCls(alTail(alTail(f)), nil, sc, mlex, env, tpset, nil)))
			} else {
				return f
			}
		} else if alEqual(hn, "recv-match") {
			return alCons(alHead(f), xaMtpMatchCls(alTail(f), true, sc, mlex, env, tpset, nil))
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
			return alCons(alHead(f), xaMtpList(alTail(f), sc, mlex, env, tpset))
		} else {
			return alCons(xaMtpCallHead(alHead(f), sc, env), xaMtpList(alTail(f), sc, mlex, env, tpset))
		}
	}
}

// Entry point for scope-aware macro-template expression walking with an initially empty type-parameter set.
func xaMtpExpr(f any, sc any, mlex any, env any) any {
	return xaMtpExprTp(f, sc, mlex, env, nil)
}

// names a template defines itself (def/defun/defmacro heads at any depth): they belong to the use site
func xaMtpDefNames(stk any, sc any) any {
	if (stk == nil) {
		return sc
	} else if (pairp(alHead(stk)) == nil) {
		return xaMtpDefNames(alTail(stk), sc)
	} else {
		x := alHead(stk)
		hd := alHead(x)
		hn := func() any { if symbolp(hd) { return stringDowncase(alStr(hd)) }; return "" }()
		sc2 := func() any {
			if ((alEqual(hn, "def") ||
					alEqual(hn, "defun") ||
					alEqual(hn, "def-") ||
					alEqual(hn, "defun-local") ||
					alEqual(hn, "defmacro")) &&
				pairp(alTail(x)) &&
				(!(xaDefHdrName(nth(1, x)) == nil))) {
				return xaAvlPut(stringDowncase(alStr(xaDefHdrName(nth(1, x)))), true, sc)
			} else {
				return sc
			}
		}()
		return xaMtpDefNames(alCons(alHead(x), alCons(alTail(x), alTail(stk))), sc2)
	}
}

// Entry point for template hygiene rewriting; pre-seeds scope with names defined by the template so they
// stay use-site local.
func xaModTplRoot(form any, mlex any, env any) any {
	return xaMtpExpr(form, xaMtpDefNames([]any{form}, nil), mlex, env)
}

// Element-by-element quasiquote rewriter for `__xa_vec_lit` bodies so literal `unquote`/`quasiquote` symbols
// inside vectors never hijack the tail spine.
func xaModRwQqVec(xs any, depth any, lex any, env any, kstk any) any {
	if (pairp(xs) == nil) {
		return xaModRwQqCont(xs, lex, env, kstk)
	} else {
		return xaModRwQqEval(alHead(xs), depth, lex, env, alCons([]any{3, alTail(xs), depth}, kstk))
	}
}

// Explicit-stack quasiquote rewriter for non-template data: leaves template structure untouched and
// qualifies depth-0 unquotes.
func xaModRwQqEval(form any, depth any, lex any, env any, kstk any) any {
	if (pairp(form) == nil) {
		return xaModRwQqCont(form, lex, env, kstk)
	} else {
		hd := alHead(form)
		tl := alTail(form)
		if (symbolp(hd) && alEqual(stringDowncase(alStr(hd)), "__xa_vec_lit")) {
			return xaModRwQqVec(tl, depth, lex, env, alCons([]any{1, hd}, kstk))
		} else if (symbolp(hd) &&
			(alEqual(stringDowncase(alStr(hd)), "unquote") ||
				alEqual(stringDowncase(alStr(hd)), "unquote-splicing")) &&
			pairp(tl) &&
			(alTail(tl) == nil)) {
			if alEqual(depth, 0) {
				return xaModRwQqCont([]any{hd, xaModRwExpr(alHead(tl), lex, env)}, lex, env, kstk)
			} else {
				return xaModRwQqEval(alHead(tl), (depth - 1), lex, env, alCons([]any{2, hd}, kstk))
			}
		} else if (symbolp(hd) &&
			alEqual(stringDowncase(alStr(hd)), "quasiquote") &&
			pairp(tl) &&
			(alTail(tl) == nil)) {
			return xaModRwQqEval(alHead(tl), (depth + 1), lex, env, alCons([]any{2, hd}, kstk))
		} else {
			return xaModRwQqEval(hd, depth, lex, env, alCons([]any{0, tl, depth}, kstk))
		}
	}
}

// Continuation step of `xa-mod-rw-qq-eval` rebuilding rewritten quasiquote cons trees and nested unquote wrappers.
func xaModRwQqCont(val any, lex any, env any, kstk any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alHead(fr)
		if alEqual(kind, 0) {
			return xaModRwQqEval(nth(1, fr), nth(2, fr), lex, env, alCons([]any{1, val}, rem))
		} else if alEqual(kind, 1) {
			return xaModRwQqCont(alCons(nth(1, fr), val), lex, env, rem)
		} else if alEqual(kind, 3) {
			return xaModRwQqVec(nth(1, fr), nth(2, fr), lex, env, alCons([]any{1, val}, rem))
		} else {
			return xaModRwQqCont([]any{nth(1, fr), val}, lex, env, rem)
		}
	}
}

// macro-time code (a defmacro body, a macro-time helper copy) calls a flowing module helper through its
// macro-time copy `<mod>/__xa_mh_<name>`; the helper's own run-time definition is never altered
func xaModRwCsym(s any, lex any, env any, callp any) any {
	r := xaModRwSym(s, lex, nil, env)
	if (alTruthy(callp) &&
		(!(nth(7, env) == nil)) &&
		(!(nth(0, env) == nil)) &&
		symbolp(s) &&
		(!(s == nil)) &&
		(!(nth(10, env) == nil))) {
		nm := stringDowncase(alStr(s))
		if ((xaSbHasP(nm, lex) == nil) &&
			(!(xaSbHasP(nm, nth(10, env)) == nil)) &&
			alEqual(stringDowncase(alStr(r)), alCat(nth(0, env), alCat("/", nm)))) {
			return alSym(alCat(nth(0, env), alCat("/__xa_mh_", nm)))
		} else {
			return r
		}
	} else {
		return r
	}
}

// Main explicit-stack module-expression rewriter resolving imports, aliases, local defs, and hygienic
// macro-time templates.
func xaModRwExprEval(expr any, lex any, env any, kstk any) any {
	if (pairp(expr) == nil) {
		if symbolp(expr) {
			return xaModRwExprCont(xaModRwCsym(expr, lex, env, true), lex, env, kstk)
		} else {
			return xaModRwExprCont(expr, lex, env, kstk)
		}
	} else if (xaModProperListP(alTail(expr)) == nil) {
		return xaModRwExprCont(expr, lex, env, kstk)
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		if (symbolp(hd) == nil) {
			return xaModRwExprList(expr, lex, env, kstk)
		} else {
			hn := stringDowncase(alStr(hd))
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
				return xaModRwExprCont(
					func() any {
						if (alEqual(hn, "quote") &&
							(!(nth(7, env) == nil)) &&
							pairp(args) &&
							alTruthy(xaMflMemq(expr, nth(8, env)))) {
							return []any{hd, xaMtpSym(alHead(args), nil, env)}
						} else {
							return expr
						}
					}(),
					lex,
					env,
					kstk,
				)
			} else if alEqual(hn, "quasiquote") {
				if (pairp(args) && (alTail(args) == nil)) {
					return xaModRwExprCont(
						[]any{
							hd,
							func() any { if ((!(nth(7, env) == nil)) && alTruthy(xaMflMemq(expr, nth(8, env)))) { return xaModTplRoot(alHead(args), lex, env) }; return xaModRwQqEval(alHead(args), 0, lex, env, nil) }(),
						},
						lex,
						env,
						kstk,
					)
				} else {
					panic("Malformed quasiquote: expects 1 argument")
				}
			} else if alEqual(hn, "module") {
				panic("Module error: module must be at top level")
			} else if alEqual(hn, "import") {
				panic("Module error: (import ...) is only allowed at top level or inside (module ...)")
			} else if ((alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) &&
				pairp(args) &&
				alTruthy(xaModBndsPairListP(alHead(args)))) {
				bnds := alHead(args)
				body := alTail(args)
				if (bnds == nil) {
					return xaModRwExprList(body, lex, env, alCons([]any{1, []any{hd, nil}}, kstk))
				} else {
					b0 := alHead(bnds)
					nlhs := xaModRwBndPair(b0, lex, nil, env)
					return xaModRwExprEval(
						nth(1, b0),
						lex,
						env,
						alCons([]any{2, hd, nil, alTail(bnds), body, nlhs, lex, alEqual(hn, "let*"), lex}, kstk),
					)
				}
			} else if ((alEqual(hn, "mv-let") || alEqual(hn, "bind")) &&
				pairp(args) &&
				pairp(alTail(args)) &&
				alTruthy(xaModProperListP(alHead(args)))) {
				pr := xaModRwParams(alHead(args), lex, env)
				return xaModRwExprEval(
					nth(1, args),
					lex,
					env,
					alCons([]any{3, hd, nth(0, pr), alTail(alTail(args)), nth(1, pr)}, kstk),
				)
			} else if (alEqual(hn, "lambda") && pairp(args) && alTruthy(xaModProperListP(alHead(args)))) {
				lh := xaParseLambdaHdr(args)
				pr := xaModRwParams(nth(0, lh), lex, env)
				pfx := func() any { if alTruthy(nth(2, lh)) { return []any{hd, nth(0, pr), alSym("->"), xaModRwType(nth(3, lh), xaNthSafe(11, env), env)} }; return []any{hd, nth(0, pr)} }()
				return xaModRwExprList(nth(4, lh), nth(1, pr), env, alCons([]any{1, pfx}, kstk))
			} else if (alEqual(hn, "case") && pairp(args) && alTruthy(xaModAllProperPairsP(alTail(args)))) {
				return xaModRwExprEval(alHead(args), lex, env, alCons([]any{4, hd, alTail(args), lex}, kstk))
			} else if (alEqual(hn, "cond") && alTruthy(xaModAllProperPairsP(args))) {
				return xaModRwExprCond(args, lex, env, kstk)
			} else if (alEqual(hn, "match") && pairp(args) && alTruthy(xaModAllProperPairsP(alTail(args)))) {
				return xaModRwExprEval(alHead(args), lex, env, alCons([]any{6, hd, alTail(args), lex}, kstk))
			} else if (alEqual(hn, "recv-match") && alTruthy(xaModAllProperPairsP(args))) {
				return xaModRwExprMatchcls(args, true, lex, env, alCons([]any{1, []any{hd}}, kstk))
			} else if (alEqual(hn, "if") ||
				alEqual(hn, "and") ||
				alEqual(hn, "or") ||
				alEqual(hn, "progn") ||
				alEqual(hn, "__xa_while") ||
				alEqual(hn, "catch-return") ||
				alEqual(hn, "return-val") ||
				alEqual(hn, "values") ||
				alEqual(hn, "with-arena") ||
				alEqual(hn, "let") ||
				alEqual(hn, "let*") ||
				alEqual(hn, "par-let") ||
				alEqual(hn, "mv-let") ||
				alEqual(hn, "bind") ||
				alEqual(hn, "lambda") ||
				alEqual(hn, "case") ||
				alEqual(hn, "cond") ||
				alEqual(hn, "match") ||
				alEqual(hn, "recv-match") ||
				alEqual(hn, "future") ||
				alEqual(hn, "->>")) {
				return xaModRwExprList(args, lex, env, alCons([]any{1, []any{hd}}, kstk))
			} else if alEqual(hn, "__xa_setq") {
				v := xaModRwSym(alHead(args), lex, nil, env)
				return xaModRwExprList(alTail(args), lex, env, alCons([]any{1, []any{hd, v}}, kstk))
			} else {
				nhd := xaModRwCsym(hd, lex, env, xaMflMemq(expr, nth(8, env)))
				return xaModRwExprList(args, lex, env, alCons([]any{1, []any{nhd}}, kstk))
			}
		}
	}
}

// Explicit-stack helper rewriting every test and body expression of a `cond` form during module qualification.
func xaModRwExprCond(cls any, lex any, env any, kstk any) any {
	if (cls == nil) {
		return xaModRwExprCont([]any{alSym("cond")}, lex, env, kstk)
	} else {
		return xaModRwExprList(
			alHead(cls),
			lex,
			env,
			alCons([]any{5, nil, alTail(cls), lex}, alCons([]any{1, []any{alSym("cond")}}, kstk)),
		)
	}
}

// Explicit-stack helper rewriting `case` clause bodies during module qualification while keeping key datums literal.
func xaModRwExprCasecls(cls any, lex any, env any, kstk any) any {
	if (cls == nil) {
		return xaModRwExprCont(nil, lex, env, kstk)
	} else {
		cl0 := alHead(cls)
		return xaModRwExprList(
			alTail(cl0),
			lex,
			env,
			alCons([]any{7, nil, alTail(cls), alHead(cl0), lex}, kstk),
		)
	}
}

// Explicit-stack helper qualifying `match`/`recv-match` patterns, `:after` timeouts, and arm bodies with pattern scope.
func xaModRwExprMatchcls(cls any, isrecv any, lex any, env any, kstk any) any {
	if (cls == nil) {
		return xaModRwExprCont(nil, lex, env, kstk)
	} else {
		cl0 := alHead(cls)
		if (alTruthy(isrecv) &&
			pairp(alHead(cl0)) &&
			symbolp(alHead(alHead(cl0))) &&
			alEqual(stringDowncase(alStr(alHead(alHead(cl0)))), ":after")) {
			a0 := alHead(cl0)
			return xaModRwExprEval(
				nth(1, a0),
				lex,
				env,
				alCons([]any{9, nil, alTail(cls), alTail(cl0), isrecv, lex}, kstk),
			)
		} else {
			pr := xaModPatEval(alHead(cl0), nil, env, lex, nil)
			npat := alHead(pr)
			clex := alTail(pr)
			return xaModRwExprList(
				alTail(cl0),
				clex,
				env,
				alCons([]any{8, nil, alTail(cls), npat, isrecv, lex}, kstk),
			)
		}
	}
}

// Continuation machine for `xa-mod-rw-expr-eval` reconstructing qualified `let*`, `mv-let`, `case`, `cond`,
// and `match` forms.
func xaModRwExprCont(val any, lex any, env any, kstk any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alHead(fr)
		if alEqual(kind, 0) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaModRwExprCont(reverse(ndone), lex, env, rem)
			} else {
				return xaModRwExprEval(
					alHead(todo),
					nth(3, fr),
					env,
					alCons([]any{0, ndone, alTail(todo), nth(3, fr)}, rem),
				)
			}
		} else if alEqual(kind, 1) {
			return xaModRwExprCont(xaAppendFast(nth(1, fr), val), lex, env, rem)
		} else if alEqual(kind, 2) {
			hd := nth(1, fr)
			ndone := alCons([]any{nth(5, fr), val}, nth(2, fr))
			btodo := nth(3, fr)
			body := nth(4, fr)
			curlex := nth(6, fr)
			isstar := nth(7, fr)
			baselex := nth(8, fr)
			vn := stringDowncase(alStr(xaMacBndVar([]any{nth(5, fr), nil})))
			nextlex := func() any { if alTruthy(isstar) { return xaAvlPut(vn, true, curlex) }; return curlex }()
			if (btodo == nil) {
				rbnds := reverse(ndone)
				f_lex := func() any { if alTruthy(isstar) { return nextlex }; return xaModLexAddBnds(rbnds, baselex) }()
				return xaModRwExprList(body, f_lex, env, alCons([]any{1, []any{hd, rbnds}}, rem))
			} else {
				bn := alHead(btodo)
				nlhs := xaModRwBndPair(bn, nextlex, nil, env)
				return xaModRwExprEval(
					nth(1, bn),
					nextlex,
					env,
					alCons([]any{2, hd, ndone, alTail(btodo), body, nlhs, nextlex, isstar, baselex}, rem),
				)
			}
		} else if alEqual(kind, 3) {
			return xaModRwExprList(
				nth(3, fr),
				nth(4, fr),
				env,
				alCons([]any{1, []any{nth(1, fr), nth(2, fr), val}}, rem),
			)
		} else if alEqual(kind, 4) {
			return xaModRwExprCasecls(nth(2, fr), nth(3, fr), env, alCons([]any{1, []any{nth(1, fr), val}}, rem))
		} else if alEqual(kind, 5) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaModRwExprCont(reverse(ndone), lex, env, rem)
			} else {
				return xaModRwExprList(
					alHead(todo),
					nth(3, fr),
					env,
					alCons([]any{5, ndone, alTail(todo), nth(3, fr)}, rem),
				)
			}
		} else if alEqual(kind, 6) {
			return xaModRwExprMatchcls(
				nth(2, fr),
				nil,
				nth(3, fr),
				env,
				alCons([]any{1, []any{nth(1, fr), val}}, rem),
			)
		} else if alEqual(kind, 7) {
			ncl := alCons(nth(3, fr), val)
			ndone := alCons(ncl, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaModRwExprCont(reverse(ndone), lex, env, rem)
			} else {
				nxt := alHead(todo)
				return xaModRwExprList(
					alTail(nxt),
					nth(4, fr),
					env,
					alCons([]any{7, ndone, alTail(todo), alHead(nxt), nth(4, fr)}, rem),
				)
			}
		} else if alEqual(kind, 8) {
			ncl := alCons(nth(3, fr), val)
			ndone := alCons(ncl, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaModRwExprCont(reverse(ndone), lex, env, rem)
			} else {
				nxt := alHead(todo)
				if (alTruthy(nth(4, fr)) &&
					pairp(alHead(nxt)) &&
					symbolp(alHead(alHead(nxt))) &&
					alEqual(stringDowncase(alStr(alHead(alHead(nxt)))), ":after")) {
					return xaModRwExprEval(
						nth(1, alHead(nxt)),
						nth(5, fr),
						env,
						alCons([]any{9, ndone, alTail(todo), alTail(nxt), true, nth(5, fr)}, rem),
					)
				} else {
					pr := xaModPatEval(alHead(nxt), nil, env, nth(5, fr), nil)
					return xaModRwExprList(
						alTail(nxt),
						alTail(pr),
						env,
						alCons([]any{8, ndone, alTail(todo), alHead(pr), nth(4, fr), nth(5, fr)}, rem),
					)
				}
			}
		} else {
			abody := xaModRwExprs(nth(3, fr), nth(5, fr), env)
			ncl := alCons([]any{alSym(":after"), val}, abody)
			ndone := alCons(ncl, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaModRwExprCont(reverse(ndone), lex, env, rem)
			} else {
				nxt := alHead(todo)
				pr := xaModPatEval(alHead(nxt), nil, env, nth(5, fr), nil)
				return xaModRwExprList(
					alTail(nxt),
					alTail(pr),
					env,
					alCons([]any{8, ndone, alTail(todo), alHead(pr), true, nth(5, fr)}, rem),
				)
			}
		}
	}
}

// Entry point qualifying all module-scoped references in an expression under a given lexical scope.
func xaModRwExpr(expr any, lex any, env any) any {
	return xaModRwExprEval(expr, lex, env, nil)
}

// Qualifies a list of expressions under a shared lexical scope during module expansion.
func xaModRwExprs(xs any, lex any, env any) any {
	if (xs == nil) {
		return nil
	} else {
		return xaModRwExprsLoop(xs, lex, env, nil)
	}
}

// Tail-recursive driver applying `xa-mod-rw-expr` across a list of expressions.
func xaModRwExprsLoop(xs any, lex any, env any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaModRwExprsLoop(alTail(xs), lex, env, alCons(xaModRwExpr(alHead(xs), lex, env), acc))
	}
}

// Adds all parameter names of a `defun`/`lambda` to the lexical scope AVL set before rewriting predicates and bodies
// (stopping at a bare-symbol or dotted parameter tail, which the post-expansion shape check rejects).
func xaModParamLexLoop(ps any, lex any) any {
	if (!pairp(ps)) {
		return lex
	} else {
		p := alHead(ps)
		nm := stringDowncase(func() any { if pairp(p) { return alStr(alHead(p)) }; return alStr(p) }())
		return xaModParamLexLoop(alTail(ps), xaAvlPut(nm, true, lex))
	}
}

// Qualifies parameter type annotations and optional refinement predicates while building the rewritten parameter list;
// a bare-symbol or dotted parameter tail is kept verbatim so the post-expansion shape check still reports it.
func xaModRwParamsLoop(ps any, lex any, env any, acc any) any {
	if (ps == nil) {
		return []any{reverse(acc), lex}
	} else if (!pairp(ps)) {
		return []any{xaRevPrepend(acc, ps), lex}
	} else {
		return xaModRwParamsLoop(alTail(ps), lex, env, alCons(xaModRwParamSpec(alHead(ps), lex, env), acc))
	}
}

// Qualifies one `(x T [pred])` parameter's type and refinement predicate, keeping any other shape verbatim (`(x)`,
// `(x . T)`, extra elements, a dotted tail) so the post-expansion checks reject it exactly as in a module-free program.
func xaModRwParamSpec(p any, lex any, env any) any {
	if (pairp(p) && pairp(alTail(p))) {
		nt := xaModRwType(nth(1, p), xaNthSafe(11, env), env)
		tl := alTail(alTail(p))
		if pairp(tl) {
			return alCons(alHead(p), alCons(nt, alCons(xaModRwExpr(alHead(tl), lex, env), alTail(tl))))
		} else {
			return alCons(alHead(p), alCons(nt, tl))
		}
	} else {
		return p
	}
}

// Qualifies a parameter list and returns `(rewritten-params extended-lex-scope)` with parameters in scope
// for predicates.
func xaModRwParams(ps any, lex any, env any) any {
	nlex := xaModParamLexLoop(ps, lex)
	return xaModRwParamsLoop(ps, nlex, env, nil)
}

// Qualifies leading `requires`/`ensures`/`decreases` clauses (adding `result` to scope for `ensures`) and
// the function body.
func xaModRwContractsBody(xs any, lex any, env any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		f := alHead(xs)
		if ((!(alTail(xs) == nil)) && pairp(f) && symbolp(alHead(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if alEqual(hn, "ensures") {
				elex := xaAvlPut("result", true, lex)
				return xaModRwContractsBody(
					alTail(xs),
					lex,
					env,
					alCons(alCons(alHead(f), xaModRwExprs(alTail(f), elex, env)), acc),
				)
			} else if (alEqual(hn, "requires") || alEqual(hn, "decreases")) {
				return xaModRwContractsBody(
					alTail(xs),
					lex,
					env,
					alCons(alCons(alHead(f), xaModRwExprs(alTail(f), lex, env)), acc),
				)
			} else {
				return xaModRwExprsRev(xs, lex, env, acc)
			}
		} else {
			return xaModRwExprsRev(xs, lex, env, acc)
		}
	}
}

// Tail-recursively qualifies remaining body forms onto an existing reversed accumulator.
func xaModRwExprsRev(xs any, lex any, env any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		return xaModRwExprsRev(alTail(xs), lex, env, alCons(xaModRwExpr(alHead(xs), lex, env), acc))
	}
}

// Merges local module type arities with unqualified imported exported types into one lookup map.
func xaModAllTypesEnv(env any) any {
	typmap := nth(2, env)
	unqual := nth(4, env)
	modmap := nth(6, env)
	return xaModCollectTypsUnqual(xaAvlKeysStk([]any{unqual}, nil), unqual, modmap, typmap)
}

// Populates an AVL map with generic arities of all unqualified imported exported types.
func xaModCollectTypsUnqual(ks any, unqual any, modmap any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		tmod := alHead(alTail(xaAvlGet(k, unqual)))
		ar := xaModExportedTypeArity(tmod, k, modmap)
		if (!(ar == nil)) {
			return xaModCollectTypsUnqual(alTail(ks), unqual, modmap, xaAvlPut(k, ar, acc))
		} else {
			return xaModCollectTypsUnqual(alTail(ks), unqual, modmap, acc)
		}
	}
}

// Resolves the declared generic type-parameter arity of a bare or alias-qualified type symbol in the
// current module env.
func xaModTypeArity(t0 any, env any) any {
	if (symbolp(t0) == nil) {
		return nil
	} else {
		nm := stringDowncase(alStr(t0))
		sl := xaModLastSlash(nm, 0, -1)
		if (sl < 0) {
			typmap := xaModAllTypesEnv(env)
			thit := xaAvlGet(nm, typmap)
			if (!(thit == nil)) {
				return alTail(thit)
			} else {
				tophit := xaAvlGet(nm, xaNthSafe(12, env))
				if (tophit == nil) {
					return nil
				} else {
					return alTail(tophit)
				}
			}
		} else {
			pfx := alSub(nm, 0, sl)
			mem := alSub(nm, (sl + 1), alLen(nm))
			ahit := xaAvlGet(pfx, nth(5, env))
			if (ahit == nil) {
				return nil
			} else {
				rec := alTail(ahit)
				tm := nth(0, rec)
				if ((xaSbHasP(mem, nth(2, rec)) == nil) || (xaSbHasP(mem, nth(1, rec)) == nil)) {
					return nil
				} else {
					return xaModExportedTypeArity(tm, mem, nth(6, env))
				}
			}
		}
	}
}

// Qualifies a `->` return annotation, distinguishing generic type args from `(Type (pred result ...))` refinements.
func xaModRwRetSig(rawret any, lex any, env any) any {
	typmap := xaModAllTypesEnv(env)
	fntps := xaNthSafe(11, env)
	if (pairp(rawret) &&
		alTruthy(xaProperListP(rawret)) &&
		pairp(alTail(rawret)) &&
		(alTail(alTail(rawret)) == nil)) {
		t0 := alHead(rawret)
		p0 := nth(1, rawret)
		resIsTp := ((!(fntps == nil)) && (!(xaSbHasP("result", fntps) == nil)))
		mentRes := alAnd((resIsTp == nil), func() any { return xaRetMentionsResultP(p0) })
		if (pairp(p0) == nil) {
			return xaModRwType(rawret, fntps, env)
		} else if symbolp(t0) {
			ts := stringDowncase(alStr(t0))
			if (alEqual(ts, "values") ||
				alEqual(ts, "fn") ||
				alEqual(ts, "struct") ||
				alEqual(ts, "?") ||
				alEqual(ts, "tuple")) {
				return xaModRwType(rawret, fntps, env)
			} else {
				ar := xaModTypeArity(t0, env)
				if (((!(ar == nil)) && alEqual(ar, 1) && (mentRes == nil)) ||
					((alEqual(ts, "list") ||
							alEqual(ts, "vec") ||
							alEqual(ts, "pvec") ||
							alEqual(ts, "!vec") ||
							alEqual(ts, "future") ||
							alEqual(ts, "pid")) &&
						(mentRes == nil) &&
						(xaRetPredHeadCtxP(p0, []any{alSym("env"), env}) == nil))) {
					return xaModRwType(rawret, fntps, env)
				} else {
					return []any{xaModRwType(t0, fntps, env), xaModRwExpr(p0, xaAvlPut("result", true, lex), env)}
				}
			}
		} else {
			return []any{xaModRwType(t0, fntps, env), xaModRwExpr(p0, xaAvlPut("result", true, lex), env)}
		}
	} else {
		return xaModRwType(rawret, fntps, env)
	}
}

// Qualifies field type annotations on a `struct`/`defstruct` or ADT variant while preserving generic type parameters.
// Extra spec elements and an improper tail are kept verbatim, so the field validator still rejects them after expansion.
func xaModRwStructFields(fields any, tpset any, env any, acc any) any {
	if (fields == nil) {
		return reverse(acc)
	} else if (!pairp(fields)) {
		return xaRevPrepend(acc, fields)
	} else {
		sp := alHead(fields)
		if (pairp(sp) && pairp(alTail(sp))) {
			return xaModRwStructFields(
				alTail(fields),
				tpset,
				env,
				alCons(alCons(alHead(sp), alCons(xaModRwType(nth(1, sp), tpset, env), alTail(alTail(sp)))), acc),
			)
		} else {
			return xaModRwStructFields(alTail(fields), tpset, env, alCons(sp, acc))
		}
	}
}

// Qualifies ADT variant constructor names with the current module prefix and qualifies each variant's field types,
// keeping malformed variants and an improper variant tail verbatim for the post-expansion `data` validator.
func xaModRwDataVars(vars any, curmod any, tpset any, env any, acc any) any {
	if (vars == nil) {
		return reverse(acc)
	} else if (!pairp(vars)) {
		return xaRevPrepend(acc, vars)
	} else {
		v := alHead(vars)
		if symbolp(v) {
			vn := stringDowncase(alStr(v))
			nv := func() any { if (curmod == nil) { return v }; return alSym(alCat(curmod, alCat("/", vn))) }()
			return xaModRwDataVars(alTail(vars), curmod, tpset, env, alCons(nv, acc))
		} else if pairp(v) {
			vn := stringDowncase(alStr(alHead(v)))
			nv := func() any { if (curmod == nil) { return alHead(v) }; return alSym(alCat(curmod, alCat("/", vn))) }()
			rfs := xaModRwStructFields(alTail(v), tpset, env, nil)
			return xaModRwDataVars(alTail(vars), curmod, tpset, env, alCons(alCons(nv, rfs), acc))
		} else {
			return xaModRwDataVars(alTail(vars), curmod, tpset, env, alCons(v, acc))
		}
	}
}

// Qualifies a top-level `struct`/`data` header symbol (or generic `(Name T...)` head) with the current module prefix.
func xaModRwTopHdr(hdr any, curmod any) any {
	if (curmod == nil) {
		return hdr
	} else if symbolp(hdr) {
		return alSym(alCat(curmod, alCat("/", stringDowncase(alStr(hdr)))))
	} else {
		return alCons(alSym(alCat(curmod, alCat("/", stringDowncase(alStr(alHead(hdr)))))), alTail(hdr))
	}
}

// Attaches a function-scoped type-parameter set to slot 11 of a module rewrite environment so `tparams` stay unprefixed.
func xaModEnvWithTpset(env any, tpset any) any {
	return []any{
		xaNthSafe(0, env),
		xaNthSafe(1, env),
		xaNthSafe(2, env),
		xaNthSafe(3, env),
		xaNthSafe(4, env),
		xaNthSafe(5, env),
		xaNthSafe(6, env),
		xaNthSafe(7, env),
		xaNthSafe(8, env),
		xaNthSafe(9, env),
		xaNthSafe(10, env),
		tpset,
		xaNthSafe(12, env),
		xaNthSafe(13, env),
	}
}

// Resolves the trait names of one `(a Ord ...)` constrained type parameter of a `def` header in the module's
// scope, so a generic constrained by a module trait names the one canonical trait `m/Ord`.
func xaModRwHdrTnames(ts any, env any, acc any) any {
	if (ts == nil) {
		return reverse(acc)
	} else if (!pairp(ts)) {
		return xaRevPrepend(acc, ts)
	} else {
		return xaModRwHdrTnames(
			alTail(ts),
			env,
			alCons(func() any { if symbolp(alHead(ts)) { return xaModRwSym(alHead(ts), nil, nil, env) }; return alHead(ts) }(), acc),
		)
	}
}

// Resolves the trait constraints of one header type parameter, leaving a plain or malformed one untouched.
func xaModRwHdrTcon(p any, env any) any {
	if (pairp(p) && alTruthy(xaProperListP(p)) && symbolp(alHead(p)) && pairp(alTail(p))) {
		return alCons(alHead(p), xaModRwHdrTnames(alTail(p), env, nil))
	} else {
		return p
	}
}

// Resolves every trait constraint of a `(f (a Ord) !e)` generic header; a plain `f` header has none.
func xaModRwHdrTcons(ps any, env any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else if (!pairp(ps)) {
		return xaRevPrepend(acc, ps)
	} else {
		return xaModRwHdrTcons(alTail(ps), env, alCons(xaModRwHdrTcon(alHead(ps), env), acc))
	}
}

// Resolves the trait constraints of a definition header before it is qualified.
func xaModRwDefHdrCons(hdr any, env any) any {
	if (pairp(hdr) && alTruthy(xaProperListP(hdr)) && symbolp(alHead(hdr))) {
		return alCons(alHead(hdr), xaModRwHdrTcons(alTail(hdr), env, nil))
	} else {
		return hdr
	}
}

// Rewrites a `def`/`defun` form: qualifies its name, marks non-exported module defs `defun-local`, and
// qualifies signature/body.
func xaModRwDefForm(f any, env any) any {
	curmod := nth(0, env)
	hn := stringDowncase(alStr(alHead(f)))
	hdr := nth(1, f)
	isgen := pairp(hdr)
	hinfo := func() any { if alTruthy(isgen) { return xaParseFnHdr(hdr, "Function error") }; return nil }()
	lowfn := func() any { if alTruthy(isgen) { return nth(0, hinfo) }; return stringDowncase(alStr(hdr)) }()
	nhdr := xaModRwTopHdr(xaModRwDefHdrCons(hdr, env), curmod)
	env1 := func() any { if alTruthy(isgen) { return xaModEnvWithTpset(env, xaStrListToAvl(nth(2, hinfo), nil)) }; return env }()
	expmap := func() any { if (curmod == nil) { return nil }; return nth(0, alTail(xaAvlGet(curmod, nth(6, env)))) }()
	isloc := (alEqual(hn, "def-") ||
		alEqual(hn, "defun-local") ||
		((!(curmod == nil)) && (xaSbHasP(lowfn, expmap) == nil)))
	outhd := func() any { if alTruthy(isloc) { return alSym("defun-local") }; return alSym("defun") }()
	pr := xaModRwParams(nth(2, f), nil, env1)
	nparams := nth(0, pr)
	lex0 := nth(1, pr)
	sig := xaSplitDefunSig(alTail(alTail(alTail(f))))
	hasret := nth(0, sig)
	nret := func() any { if alTruthy(hasret) { return xaModRwRetSig(nth(1, sig), lex0, env1) }; return nil }()
	hascap := nth(2, sig)
	rawcap := nth(3, sig)
	nbody := xaModRwContractsBody(nth(4, sig), lex0, env1, nil)
	withcap := func() any { if alTruthy(hascap) { return alCons(rawcap, nbody) }; return nbody }()
	nrest := func() any { if alTruthy(hasret) { return alCons(alSym("->"), alCons(nret, withcap)) }; return withcap }()
	return alCons(outhd, alCons(nhdr, alCons(nparams, nrest)))
}

// Copies module type-arity entries into a temporary `__typ_decl:` AVL table for `xa-mac-struct-fields-in-with`.
func xaModPutTdecls(ks any, typmap any, stbl any) any {
	if (ks == nil) {
		return stbl
	} else {
		k := alHead(ks)
		thit := xaAvlGet(k, typmap)
		ar := func() any { if (thit == nil) { return 0 }; return alTail(thit) }()
		return xaModPutTdecls(
			alTail(ks),
			typmap,
			xaAvlPut(alCat("__typ_decl:", k), []any{true, ar, nil}, stbl),
		)
	}
}

// Collects `defmacro` parameter names (including dotted rest args, ignoring `&rest`) into the macro's lexical scope.
func xaModMacParamLex(ps any, lex any) any {
	if (ps == nil) {
		return lex
	} else if symbolp(ps) {
		return xaAvlPut(stringDowncase(alStr(ps)), true, lex)
	} else if pairp(ps) {
		p := alHead(ps)
		if (symbolp(p) && (alEqual(stringDowncase(alStr(p)), "&rest") == nil)) {
			return xaModMacParamLex(alTail(ps), xaAvlPut(stringDowncase(alStr(p)), true, lex))
		} else {
			return xaModMacParamLex(alTail(ps), lex)
		}
	} else {
		return lex
	}
}

// the same environment in macro-time mode: templates are qualified and flowing helpers are called through their copies
func xaModEnvMt(env any) any {
	return []any{
		nth(0, env),
		nth(1, env),
		nth(2, env),
		nth(3, env),
		nth(4, env),
		nth(5, env),
		nth(6, env),
		true,
		nth(8, env),
		nth(9, env),
		nth(10, env),
		xaNthSafe(11, env),
		xaNthSafe(12, env),
		xaNthSafe(13, env),
	}
}

// names of the module's function definitions that some flowing position names (they get a macro-time copy)
func xaMflCopyset(forms any, fv any, acc any) any {
	if (pairp(forms) == nil) {
		return acc
	} else {
		f := alHead(forms)
		fn0 := func() any { if (pairp(f) && pairp(alTail(f))) { return xaDefHdrName(nth(1, f)) }; return nil }()
		return xaMflCopyset(
			alTail(forms),
			fv,
			func() any {
				if (pairp(f) &&
					symbolp(alHead(f)) &&
					(!(fn0 == nil)) &&
					pairp(alTail(alTail(f))) &&
					alTruthy(func() any {
						hn := stringDowncase(alStr(alHead(f)))
						return (alEqual(hn, "def") ||
							alEqual(hn, "defun") ||
							alEqual(hn, "def-") ||
							alEqual(hn, "defun-local"))
					}()) &&
					(!(xaSbHasP(stringDowncase(alStr(fn0)), fv) == nil))) {
					return xaAvlPut(stringDowncase(alStr(fn0)), true, acc)
				} else {
					return acc
				}
			}(),
		)
	}
}

// the macro-time copy of a flowing helper definition: same source, qualified templates, copy-calling, fresh name
func xaModRwDefCopy(f any, env any) any {
	curmod := nth(0, env)
	hdr := nth(1, f)
	fn0 := xaDefHdrName(hdr)
	lowfn := func() any { if (fn0 == nil) { return "" }; return stringDowncase(alStr(fn0)) }()
	if ((!(curmod == nil)) && (!(fn0 == nil)) && (!(xaSbHasP(lowfn, nth(10, env)) == nil))) {
		mhsym := alSym(alCat("__xa_mh_", lowfn))
		mhhdr := func() any { if pairp(hdr) { return alCons(mhsym, alTail(hdr)) }; return mhsym }()
		cf := xaModRwDefForm(alCons(alHead(f), alCons(mhhdr, alTail(alTail(f)))), xaModEnvMt(env))
		return alCons(alSym("defun-local"), alTail(cf))
	} else {
		return nil
	}
}

// Qualifies a `defmacro` name and rewrites its body in macro-time hygiene mode (`xa-mod-env-mt`).
func xaModRwDefmacroForm(f any, env any) any {
	if ((xaProperListP(f) == nil) || (xaListLen(f) < 4) || (symbolp(nth(1, f)) == nil)) {
		panic("Malformed defmacro: expected (defmacro name (params...) body...)")
	} else {
		curmod := nth(0, env)
		fnm := nth(1, f)
		lowfn := stringDowncase(alStr(fnm))
		nfnm := func() any { if (curmod == nil) { return fnm }; return alSym(alCat(curmod, alCat("/", lowfn))) }()
		ps := nth(2, f)
		lex0 := xaModMacParamLex(ps, nil)
		env2 := func() any { if ((curmod == nil) && (nth(4, env) == nil) && (nth(5, env) == nil)) { return env }; return xaModEnvMt(env) }()
		nbody := xaModRwExprsRev(alTail(alTail(alTail(f))), lex0, env2, nil)
		return alCons(alSym("defmacro"), alCons(nfnm, alCons(ps, nbody)))
	}
}

// Qualifies the name a `trait` declaration binds inside a module (`Ord` -> `m/Ord`). A declared name is a
// binder, never a reference, so a `/` written by hand is rejected with the trait pass's own diagnostic: a
// qualified binder would otherwise claim a name another module owns.
func xaModRwTraitName(s any, curmod any) any {
	nm := stringDowncase(alStr(s))
	if (stringFind(nm, "/", 0) >= 0) {
		panic(alCat("Trait error: invalid trait name ", nm))
	} else if (curmod == nil) {
		return alSym(nm)
	} else {
		return alSym(alCat(curmod, alCat("/", nm)))
	}
}

// Qualifies a method name a `trait` or `impl` block declares inside a module (`cmp` -> `m/cmp`). An impl of
// another module's trait defines its methods under the module writing it, which is what keeps each impl body
// with the privacy of its own module; a `/` written by hand is rejected as in a trait declaration.
func xaModRwMethodName(s any, curmod any, tdisp any) any {
	nm := stringDowncase(alStr(s))
	if (stringFind(nm, "/", 0) >= 0) {
		panic(alCat("Trait error: invalid method name ", alCat(nm, alCat(" in trait ", tdisp))))
	} else if (curmod == nil) {
		return alSym(nm)
	} else {
		return alSym(alCat(curmod, alCat("/", nm)))
	}
}

// Collects the type-parameter names of a `(Name a)` trait header into a lexical set, so the trait's own type
// parameter stays unqualified in every method signature.
func xaModTpSet(ps any, acc any) any {
	if (pairp(ps) == nil) {
		return acc
	} else {
		return xaModTpSet(
			alTail(ps),
			func() any { if symbolp(alHead(ps)) { return xaAvlPut(stringDowncase(alStr(alHead(ps))), true, acc) }; return acc }(),
		)
	}
}

// Qualifies the `requires` / `ensures` / `decreases` clauses that may follow a trait method's signature (no body
// follows them, so unlike a function's contracts every remaining clause is one).
func xaModRwTraitCtrs(cs any, lex any, env any, acc any) any {
	if (pairp(cs) == nil) {
		return reverse(acc)
	} else {
		c := alHead(cs)
		if (pairp(c) && symbolp(alHead(c)) && alTruthy(xaProperListP(c))) {
			elex := func() any { if alEqual(stringDowncase(alStr(alHead(c))), "ensures") { return xaAvlPut("result", true, lex) }; return lex }()
			return xaModRwTraitCtrs(
				alTail(cs),
				lex,
				env,
				alCons(alCons(alHead(c), xaModRwExprs(alTail(c), elex, env)), acc),
			)
		} else {
			return xaModRwTraitCtrs(alTail(cs), lex, env, alCons(c, acc))
		}
	}
}

// Qualifies the `-> R [!eff] [contracts ...]` tail of one trait method signature, leaving a malformed tail for
// the trait validator to report.
func xaModRwTraitMsig(rest any, lex any, env any) any {
	if ((pairp(rest) &&
		symbolp(alHead(rest)) &&
		alEqual(alStr(alHead(rest)), "->") &&
		pairp(alTail(rest))) == nil) {
		return rest
	} else {
		nret := xaModRwType(nth(1, rest), xaNthSafe(11, env), env)
		tail := alTail(alTail(rest))
		has := alAnd(pairp(tail), func() any { return xaTrCapSpecP(alHead(tail)) })
		ctrs := xaModRwTraitCtrs(
			func() any { if alTruthy(has) { return alTail(tail) }; return tail }(),
			lex,
			env,
			nil,
		)
		wcap := func() any { if alTruthy(has) { return alCons(alHead(tail), ctrs) }; return ctrs }()
		return alCons(alHead(rest), alCons(nret, wcap))
	}
}

// Qualifies one `(m ((x a) ...) -> R ...)` trait method declaration: its name becomes a member of the enclosing
// module and every type and contract expression is resolved in the module's scope. A Wave-T11 default method
// `(def le ((x a) (y a)) -> bool ...)` is qualified like an impl method, so the module prefix lands on the
// method name (`m/le`, a real exported member) and never on the `def` keyword that heads the entry.
func xaModRwTraitMethod(m any, curmod any, tpset any, env any, tdisp any) any {
	if (xaTrChkTraitEntry(m, tdisp) == nil) {
		return m
	} else if alTruthy(xaModTraitDefEntryP(m)) {
		return xaModRwImplMethod(m, curmod, xaModEnvWithTpset(env, tpset), tdisp)
	} else if (alAnd(
		pairp(m),
		func() any {
			return alAnd(
				symbolp(alHead(m)),
				func() any {
					return alAnd(
						(!(alHead(m) == nil)),
						func() any {
							return alAnd(xaProperListP(m), func() any { return pairp(alTail(m)) })
						},
					)
				},
			)
		},
	) == nil) {
		return m
	} else {
		nm := xaModRwMethodName(alHead(m), curmod, tdisp)
		env1 := xaModEnvWithTpset(env, tpset)
		pr := xaModRwParams(nth(1, m), nil, env1)
		nsig := xaModRwTraitMsig(alTail(alTail(m)), nth(1, pr), env1)
		return alCons(nm, alCons(nth(0, pr), nsig))
	}
}

// Qualifies every method declaration of one trait, parsing an optional `:super <spec>` clause rather than
// mistaking the keyword's spec for a method declaration. The spec's trait names resolve in the module's own
// scope, so `:super (Eq a)` written inside `(module m ...)` becomes `:super (m/Eq a)` and `:super (m1/Eq a)`
// keeps the one canonical identity of the imported trait; `((Eq a) (Show a))` resolves each entry. Neither the
// `:super` keyword nor any entry of its spec is ever qualified as a trait method.
func xaModRwTraitMethods(ms any, curmod any, tpset any, env any, tdisp any, acc any) any {
	if (pairp(ms) == nil) {
		return reverse(acc)
	} else if (alTruthy(xaTrSuperKwP(alHead(ms))) && pairp(alTail(ms))) {
		return xaModRwTraitMethods(
			alTail(alTail(ms)),
			curmod,
			tpset,
			env,
			tdisp,
			alCons(xaModRwSuperSpec(nth(1, ms), env), alCons(alHead(ms), acc)),
		)
	} else {
		return xaModRwTraitMethods(
			alTail(ms),
			curmod,
			tpset,
			env,
			tdisp,
			alCons(xaModRwTraitMethod(alHead(ms), curmod, tpset, env, tdisp), acc),
		)
	}
}

// Resolves the trait names of a `:super` clause spec in the module's scope. A single `(Eq a)` entry and the
// `((Eq a) (Show a))` list of several are told apart exactly as `xa-tr-split-super` tells them apart, by
// whether the spec's first element is the trait name or a nested entry; a malformed spec is left for the
// trait validator to report.
func xaModRwSuperSpec(spec any, env any) any {
	if (alAnd(pairp(spec), func() any { return xaProperListP(spec) }) == nil) {
		return spec
	} else if symbolp(alHead(spec)) {
		return xaModRwSuperEntry(spec, env)
	} else {
		return xaModRwSuperList(spec, env, nil)
	}
}

// Resolves each entry of a multi-supertrait `:super` spec.
func xaModRwSuperList(es any, env any, acc any) any {
	if (es == nil) {
		return reverse(acc)
	} else if (!pairp(es)) {
		return xaRevPrepend(acc, es)
	} else {
		return xaModRwSuperList(alTail(es), env, alCons(xaModRwSuperEntry(alHead(es), env), acc))
	}
}

// Resolves one `(Super a)` entry of a `:super` clause: only the trait name is qualified, the declaring trait's
// own type parameter stays exactly as written.
func xaModRwSuperEntry(e any, env any) any {
	if (pairp(e) && alTruthy(xaProperListP(e)) && symbolp(alHead(e)) && (!(alHead(e) == nil))) {
		return alCons(xaModRwSym(alHead(e), nil, nil, env), alTail(e))
	} else {
		return e
	}
}

// Qualifies a `(trait (Name a) ...)` declaration written inside `(module m ...)`: the trait becomes `m/Name` and
// each method `m/<method>`, the names an importer of `m` reaches them by, so a trait is exported, kept private
// and aliased exactly as a struct or a function of the same module is.
func xaModRwTraitForm(f any, env any) any {
	curmod := nth(0, env)
	hdr := func() any { if pairp(alTail(f)) { return nth(1, f) }; return nil }()
	_sh := func() any {
		if (alTruthy(xaProperListP(f)) &&
			pairp(hdr) &&
			alTruthy(xaProperListP(hdr)) &&
			symbolp(alHead(hdr))) {
			return true
		} else {
			panic("Trait error: expected (trait (Name a) (method ((x a) ...) -> R) ...)")
		}
	}()
	tdisp := stringDowncase(alStr(alHead(hdr)))
	nname := xaModRwTraitName(alHead(hdr), curmod)
	tpset := xaModTpSet(alTail(hdr), nil)
	nms := xaModRwTraitMethods(alTail(alTail(f)), curmod, tpset, env, tdisp, nil)
	return alCons(alHead(f), alCons(alCons(nname, alTail(hdr)), nms))
}

// Qualifies one `(def method ((x T) ...) -> R body)` of an impl block: the method name is qualified by the
// module writing the impl, and its signature, contracts and body are resolved in that module's scope.
func xaModRwImplMethod(d any, curmod any, env any, tdisp any) any {
	if (alAnd(
		pairp(d),
		func() any {
			return alAnd(
				symbolp(alHead(d)),
				func() any {
					return alAnd(
						xaProperListP(d),
						func() any {
							return alAnd(
								xaStrIn(stringDowncase(alStr(alHead(d))), "def", "defun"),
								func() any {
									return (pairp(alTail(d)) && symbolp(nth(1, d)) && (!(nth(1, d) == nil)) && pairp(alTail(alTail(d))))
								},
							)
						},
					)
				},
			)
		},
	) == nil) {
		return d
	} else {
		nm := xaModRwMethodName(nth(1, d), curmod, tdisp)
		pr := xaModRwParams(nth(2, d), nil, env)
		lex := nth(1, pr)
		sig := xaSplitDefunSig(alTail(alTail(alTail(d))))
		hasret := nth(0, sig)
		nret := func() any { if alTruthy(hasret) { return xaModRwRetSig(nth(1, sig), lex, env) }; return nil }()
		hascap := nth(2, sig)
		nbody := xaModRwContractsBody(nth(4, sig), lex, env, nil)
		withcap := func() any { if alTruthy(hascap) { return alCons(nth(3, sig), nbody) }; return nbody }()
		nrest := func() any { if alTruthy(hasret) { return alCons(alSym("->"), alCons(nret, withcap)) }; return withcap }()
		return alCons(alHead(d), alCons(nm, alCons(nth(0, pr), nrest)))
	}
}

// Qualifies every method of one impl block.
func xaModRwImplMethods(ds any, curmod any, env any, tdisp any, acc any) any {
	if (pairp(ds) == nil) {
		return reverse(acc)
	} else {
		return xaModRwImplMethods(
			alTail(ds),
			curmod,
			env,
			tdisp,
			alCons(xaModRwImplMethod(alHead(ds), curmod, env, tdisp), acc),
		)
	}
}

// Qualifies an `(impl ...)` declaration, concrete or parameterized. The two spellings are told apart by the
// one shared predicate Pass A uses (`xa-tr-pimpl-form-p`), so module flattening and trait lowering can never
// disagree about which shape a form has.
func xaModRwImplForm(f any, env any) any {
	if alTruthy(xaTrPimplFormP(f)) {
		return xaModRwPimplForm(f, env)
	} else {
		return xaModRwCimplForm(f, env)
	}
}

// Qualifies a concrete `(impl (Trait Type) ...)` declaration: the trait name resolves through the module's own
// declarations and imports to the one canonical identity `m/Trait` (rejecting a trait module `m` keeps private),
// and the target type through the same type scope every signature uses, so one `(trait, type)` pair names one
// impl across the whole program wherever either side was declared.
func xaModRwCimplForm(f any, env any) any {
	curmod := nth(0, env)
	hdr := func() any { if pairp(alTail(f)) { return nth(1, f) }; return nil }()
	_sh := func() any {
		if (alTruthy(xaProperListP(f)) &&
			pairp(hdr) &&
			alTruthy(xaProperListP(hdr)) &&
			symbolp(alHead(hdr)) &&
			pairp(alTail(hdr)) &&
			(alTail(alTail(hdr)) == nil)) {
			return true
		} else {
			panic("Impl error: expected (impl (Trait Type) (def method ((x T) ...) -> R body) ...)")
		}
	}()
	tdisp := stringDowncase(alStr(alHead(hdr)))
	ntr := xaModRwSym(alHead(hdr), nil, nil, env)
	nty := xaModRwType(nth(1, hdr), nil, env)
	nds := xaModRwImplMethods(alTail(alTail(f)), curmod, env, tdisp, nil)
	return alCons(alHead(f), alCons([]any{ntr, nty}, nds))
}

// Qualifies a parameterized `(impl ((a Trait) ...) (Trait (C a ...)) (def method ...) ...)` declaration, the
// bare `(impl (a) ...)` spelling of an unconstrained parameter included. The impl's own type parameters are
// put in scope first, so they stay unqualified in the target type and in every method signature, while each
// constraint trait, the header trait and the target constructor resolve exactly as in a concrete impl. Before
// Wave-T11 this form fell into the concrete shape check and failed any program that declared a module.
func xaModRwPimplForm(f any, env any) any {
	curmod := nth(0, env)
	tpsraw := nth(1, f)
	hdr := nth(2, f)
	_sh := func() any {
		if (alTruthy(xaProperListP(f)) &&
			alTruthy(xaProperListP(tpsraw)) &&
			alTruthy(xaProperListP(hdr)) &&
			symbolp(alHead(hdr)) &&
			pairp(alTail(hdr)) &&
			(alTail(alTail(hdr)) == nil)) {
			return true
		} else {
			panic("Impl error: expected (impl ((a Trait) ...) (Trait (C a ...)) (def method ...) ...)")
		}
	}()
	tpset := xaModPimplTpSet(tpsraw, xaNthSafe(11, env))
	env1 := xaModEnvWithTpset(env, tpset)
	tdisp := stringDowncase(alStr(alHead(hdr)))
	ntps := xaModRwPimplTps(tpsraw, env, nil)
	ntr := xaModRwSym(alHead(hdr), nil, nil, env)
	nty := xaModRwType(nth(1, hdr), tpset, env1)
	nds := xaModRwImplMethods(alTail(alTail(alTail(f))), curmod, env1, tdisp, nil)
	return alCons(alHead(f), alCons(ntps, alCons([]any{ntr, nty}, nds)))
}

// Collects the type-parameter names a parameterized impl declares, the bare `a` and the constrained
// `(a Trait ...)` spellings alike, onto the enclosing type-parameter scope.
func xaModPimplTpSet(ps any, acc any) any {
	if (pairp(ps) == nil) {
		return acc
	} else {
		return xaModPimplTpSet(
			alTail(ps),
			func() any {
				p := alHead(ps)
				if (symbolp(p) && (!(p == nil))) {
					return xaAvlPut(stringDowncase(alStr(p)), true, acc)
				} else if (pairp(p) && symbolp(alHead(p)) && (!(alHead(p) == nil))) {
					return xaAvlPut(stringDowncase(alStr(alHead(p))), true, acc)
				} else {
					return acc
				}
			}(),
		)
	}
}

// Resolves the trait names constraining each type parameter of a parameterized impl through the module's
// scope, leaving a bare or malformed parameter for the trait validator to report.
func xaModRwPimplTps(ps any, env any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else if (!pairp(ps)) {
		return xaRevPrepend(acc, ps)
	} else {
		return xaModRwPimplTps(alTail(ps), env, alCons(xaModRwHdrTcon(alHead(ps), env), acc))
	}
}

// Explicit-stack Pass 2 of module expansion returning `(rewritten-forms . top-unqual)`: flattens `module` bodies,
// processes `import`s, emits helper copies, and qualifies forms while preserving top-level unqualified imports.
func xaModRwTopListU(globalDecls any, partial any, forms any, env any, stk any, acc any) any {
	if (forms == nil) {
		if (stk == nil) {
			return alCons(reverse(acc), nth(4, env))
		} else {
			top := alHead(stk)
			return xaModRwTopListU(globalDecls, partial, alTail(top), alHead(top), alTail(stk), acc)
		}
	} else {
		f := alHead(forms)
		curmod := nth(0, env)
		if (pairp(f) && symbolp(alHead(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if alEqual(hn, "module") {
				mname := stringDowncase(alStr(nth(1, f)))
				mrec := alTail(xaAvlGet(mname, nth(6, env)))
				mfl := xaMflModule(alTail(alTail(f)))
				menv := []any{
					mname,
					nth(1, mrec),
					nth(2, mrec),
					nth(3, mrec),
					nil,
					nil,
					nth(6, env),
					nil,
					alTail(mfl),
					alHead(mfl),
					func() any { if (alHead(mfl) == nil) { return nil }; return xaMflCopyset(alTail(alTail(f)), alHead(mfl), nil) }(),
					nil,
					xaNthSafe(12, env),
					xaNthSafe(13, env),
				}
				return xaModRwTopListU(
					globalDecls,
					partial,
					alTail(alTail(f)),
					menv,
					alCons(alCons(env, alTail(forms)), stk),
					acc,
				)
			} else if alEqual(hn, "import") {
				res := xaModProcessImport(f, curmod, nth(1, env), nth(4, env), nth(5, env), nth(6, env), partial)
				nenv := []any{
					curmod,
					nth(1, env),
					nth(2, env),
					nth(3, env),
					alHead(res),
					alTail(res),
					nth(6, env),
					nil,
					nth(8, env),
					nth(9, env),
					nth(10, env),
					xaNthSafe(11, env),
					xaNthSafe(12, env),
					xaNthSafe(13, env),
				}
				return xaModRwTopListU(globalDecls, partial, alTail(forms), nenv, stk, acc)
			} else if alEqual(hn, "export") {
				if (curmod == nil) {
					return xaModRwTopListU(globalDecls, partial, alTail(forms), env, stk, alCons(f, acc))
				} else {
					return xaModRwTopListU(globalDecls, partial, alTail(forms), env, stk, acc)
				}
			} else if (alEqual(hn, "def") ||
				alEqual(hn, "def-") ||
				alEqual(hn, "defun") ||
				alEqual(hn, "defun-local")) {
				cp := xaModRwDefCopy(f, env)
				return xaModRwTopListU(
					globalDecls,
					partial,
					alTail(forms),
					env,
					stk,
					func() any { if (cp == nil) { return alCons(xaModRwDefForm(f, env), acc) }; return alCons(cp, alCons(xaModRwDefForm(f, env), acc)) }(),
				)
			} else if alEqual(hn, "trait") {
				return xaModRwTopListU(
					globalDecls,
					partial,
					alTail(forms),
					env,
					stk,
					alCons(xaModRwTraitForm(f, env), acc),
				)
			} else if alEqual(hn, "impl") {
				return xaModRwTopListU(
					globalDecls,
					partial,
					alTail(forms),
					env,
					stk,
					alCons(xaModRwImplForm(f, env), acc),
				)
			} else if alEqual(hn, "defmacro") {
				return xaModRwTopListU(
					globalDecls,
					partial,
					alTail(forms),
					env,
					stk,
					alCons(xaModRwDefmacroForm(f, env), acc),
				)
			} else if (alEqual(hn, "struct") || alEqual(hn, "defstruct")) {
				hinfo := xaParseTypeHdr(nth(1, f), "Struct error")
				_pchk := func() any { if alTruthy(xaProperListP(f)) { return true }; return func() any { panic("Struct error: malformed struct form") }() }()
				tpset := xaStrListToAvl(nth(2, hinfo), nil)
				alltypmap := xaModAllTypesEnv(env)
				alltyps := xaModPutTdecls(
					xaAvlKeysStk([]any{alltypmap}, nil),
					alltypmap,
					xaAvlPut("__all_tparams", tpset, globalDecls),
				)
				fields := xaMacStructFieldsInWith(f, alltyps, tpset)
				qname := func() any { if (curmod == nil) { return nth(0, hinfo) }; return alCat(curmod, alCat("/", nth(0, hinfo))) }()
				_fchk := xaMacValidateFields(fields, "Struct error", qname, nil)
				nhdr := xaModRwTopHdr(nth(1, f), curmod)
				nfs := xaModRwStructFields(fields, tpset, env, nil)
				return xaModRwTopListU(
					globalDecls,
					partial,
					alTail(forms),
					env,
					stk,
					alCons(alCons(alHead(f), alCons(nhdr, nfs)), acc),
				)
			} else if alEqual(hn, "data") {
				hinfo := xaParseTypeHdr(nth(1, f), "Data error")
				tpset := xaStrListToAvl(nth(2, hinfo), nil)
				nhdr := xaModRwTopHdr(nth(1, f), curmod)
				nvs := xaModRwDataVars(alTail(alTail(f)), curmod, tpset, env, nil)
				return xaModRwTopListU(
					globalDecls,
					partial,
					alTail(forms),
					env,
					stk,
					alCons(alCons(alSym("data"), alCons(nhdr, nvs)), acc),
				)
			} else if alEqual(hn, "type") {
				if ((xaProperListP(f) == nil) || (!(alEqual(xaListLen(f), 3)))) {
					panic("Type error: expected (type Name Target)")
				} else {
					hinfo := xaParseTypeHdr(nth(1, f), "Type error")
					tpset := xaStrListToAvl(nth(2, hinfo), nil)
					nhdr := xaModRwTopHdr(nth(1, f), curmod)
					ntgt := xaModRwType(nth(2, f), tpset, env)
					return xaModRwTopListU(
						globalDecls,
						partial,
						alTail(forms),
						env,
						stk,
						alCons([]any{alSym("type"), nhdr, ntgt}, acc),
					)
				}
			} else {
				nf := xaModRwExpr(f, nil, env)
				outf := func() any { if (curmod == nil) { return nf }; return []any{alSym("__xa_mod_top"), curmod, nf} }()
				return xaModRwTopListU(globalDecls, partial, alTail(forms), env, stk, alCons(outf, acc))
			}
		} else {
			nf := xaModRwExpr(f, nil, env)
			outf := func() any { if (curmod == nil) { return nf }; return []any{alSym("__xa_mod_top"), curmod, nf} }()
			return xaModRwTopListU(globalDecls, partial, alTail(forms), env, stk, alCons(outf, acc))
		}
	}
}

// Explicit-stack Pass 2 of module expansion returning only the rewritten forms.
func xaModRwTopList(globalDecls any, partial any, forms any, env any, stk any, acc any) any {
	return alHead(xaModRwTopListU(globalDecls, partial, forms, env, stk, acc))
}

// Records every non-exported `mod/name` symbol of one module into the module-privacy map.
func xaModPrivKeysLoop(ks any, mname any, expmap any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		d := alHead(ks)
		nacc := func() any { if (xaSbHasP(d, expmap) == nil) { return xaAvlPut(alCat(mname, alCat("/", d)), mname, acc) }; return acc }()
		return xaModPrivKeysLoop(alTail(ks), mname, expmap, nacc)
	}
}

// Builds the whole-program privacy map (`mod/name -> owning-mod`) across all declared modules.
func xaModBuildPrivmapLoop(mnames any, modmap any, acc any) any {
	if (mnames == nil) {
		return acc
	} else {
		mname := alHead(mnames)
		mrec := alTail(xaAvlGet(mname, modmap))
		expmap := nth(0, mrec)
		defmap := nth(1, mrec)
		nacc := xaModPrivKeysLoop(xaAvlKeysStk([]any{defmap}, nil), mname, expmap, acc)
		return xaModBuildPrivmapLoop(alTail(mnames), modmap, nacc)
	}
}

// Increments the authorized definition count for a module-qualified `fn:`/`mac:`/`typ:` key.
func xaModAcInc(key any, acc any) any {
	hit := xaAvlGet(key, acc)
	return xaAvlPut(key, func() any { if (hit == nil) { return 1 }; return (alTail(hit) + 1) }(), acc)
}

// Increments authorized definition counts for a list of generated symbol keys.
func xaModAcIncList(keys any, acc any) any {
	if (keys == nil) {
		return acc
	} else {
		return xaModAcIncList(alTail(keys), xaModAcInc(alHead(keys), acc))
	}
}

// Consumes one authorized slot for a module-qualified definition, failing if user/macro code forged an
// unauthorized `mod/name` def.
func xaModAcConsume(key any, acc any) any {
	hit := xaAvlGet(key, acc)
	if ((hit == nil) || (alTail(hit) <= 0)) {
		return alCons(nil, acc)
	} else {
		return alCons(true, xaAvlPut(key, (alTail(hit) - 1), acc))
	}
}

// Generates authorized `fn:` keys for a module-qualified struct's `<name>-<field>` and `<name>-with-<field>` functions
// (an improper tail is skipped: the expanded declaration is rejected later by the field validator).
func xaModStructFieldKeys(sname any, fields any, acc any) any {
	if (!pairp(fields)) {
		return acc
	} else {
		fnm := stringDowncase(alStr(xaMacFieldName(alHead(fields))))
		return xaModStructFieldKeys(
			sname,
			alTail(fields),
			alCons(alCat("fn:", alCat(sname, alCat("-", fnm))), alCons(alCat("fn:", alCat(sname, alCat("-with-", fnm))), acc)),
		)
	}
}

// Generates the complete list of authorized `fn:` keys (`make-*`, `*-p`, accessors/updaters) for a module struct.
func xaModStructGenKeys(sname any, fields any) any {
	mp := xaSplitModPrefix(sname)
	mk := alCat("fn:", alCat(alHead(mp), alCat("make-", alTail(mp))))
	pr := alCat("fn:", alCat(sname, "-p"))
	return xaModStructFieldKeys(sname, fields, []any{mk, pr})
}

// Generates authorized `fn:` keys for an ADT variant's `<variant>-<field>` accessors, skipping an improper tail that the
// expanded `data` validator rejects.
func xaModDataFieldKeys(vname any, fspecs any, acc any) any {
	if (!pairp(fspecs)) {
		return acc
	} else {
		fnm := stringDowncase(alStr(xaMacFieldName(alHead(fspecs))))
		return xaModDataFieldKeys(
			vname,
			alTail(fspecs),
			alCons(alCat("fn:", alCat(vname, alCat("-", fnm))), acc),
		)
	}
}

// Generates authorized `fn:` keys for every ADT variant's constructor, `-p` predicate, and field accessors, tolerating
// malformed variants (rejected later by the expanded `data` validator).
func xaModDataVarKeys(vars any, acc any) any {
	if (!pairp(vars)) {
		return acc
	} else {
		v := alHead(vars)
		vname := stringDowncase(alStr(func() any { if pairp(v) { return alHead(v) }; return v }()))
		fspecs := func() any { if symbolp(v) { return nil }; return alTail(v) }()
		a1 := alCons(alCat("fn:", vname), alCons(alCat("fn:", alCat(vname, "-p")), acc))
		return xaModDataVarKeys(alTail(vars), xaModDataFieldKeys(vname, fspecs, a1))
	}
}

// Generates the complete list of authorized `fn:` keys for a module-qualified `data` declaration.
func xaModDataGenKeys(tname any, vars any) any {
	return xaModDataVarKeys(vars, []any{alCat("fn:", alCat(tname, "-p"))})
}

// Associates a module-qualified struct/data type with its expansion-authorized `fn:` keys under `"exp:<tname>"`.
func xaModPutExpKeys(tname any, gkeys any, acc any) any {
	ehit := xaAvlGet(alCat("exp:", tname), acc)
	prev := func() any { if (ehit == nil) { return nil }; return alTail(ehit) }()
	return xaAvlPut(alCat("exp:", tname), xaAppendFast(gkeys, prev), acc)
}

// Tallies every legitimate module-qualified function, macro, struct, and ADT emitted by `xa-expand-modules`
// to block forged `/` defs.
func xaModBuildAuthcounts(stbl any, forms any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f)) && pairp(alTail(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if ((alEqual(hn, "defun") ||
					alEqual(hn, "defun-local") ||
					alEqual(hn, "def") ||
					alEqual(hn, "def-")) &&
				(!(xaDefHdrName(nth(1, f)) == nil))) {
				low := stringDowncase(alStr(xaDefHdrName(nth(1, f))))
				if (stringFind(low, "/", 0) >= 0) {
					return xaModBuildAuthcounts(stbl, alTail(forms), xaModAcInc(alCat("fn:", low), acc))
				} else {
					return xaModBuildAuthcounts(stbl, alTail(forms), acc)
				}
			} else if (alEqual(hn, "defmacro") && symbolp(nth(1, f))) {
				low := stringDowncase(alStr(nth(1, f)))
				if (stringFind(low, "/", 0) >= 0) {
					return xaModBuildAuthcounts(stbl, alTail(forms), xaModAcInc(alCat("mac:", low), acc))
				} else {
					return xaModBuildAuthcounts(stbl, alTail(forms), acc)
				}
			} else if (alEqual(hn, "struct") || alEqual(hn, "defstruct")) {
				hinfo := xaParseTypeHdr(nth(1, f), "Struct error")
				sname := nth(0, hinfo)
				if (stringFind(sname, "/", 0) >= 0) {
					tpset := xaStrListToAvl(nth(2, hinfo), nil)
					fields := xaMacStructFieldsInWith(f, stbl, tpset)
					gkeys := xaModStructGenKeys(sname, fields)
					__th_1 := acc
					__th_2 := xaModAcInc(alCat("typ:", sname), __th_1)
					__th_3 := xaModPutExpKeys(sname, gkeys, __th_2)
					return xaModBuildAuthcounts(stbl, alTail(forms), __th_3)
				} else {
					return xaModBuildAuthcounts(stbl, alTail(forms), acc)
				}
			} else if alEqual(hn, "data") {
				hinfo := xaParseTypeHdr(nth(1, f), "Data error")
				tname := nth(0, hinfo)
				if (stringFind(tname, "/", 0) >= 0) {
					gkeys := xaModDataGenKeys(tname, alTail(alTail(f)))
					__th_1 := acc
					__th_2 := xaModAcInc(alCat("typ:", tname), __th_1)
					__th_3 := xaModPutExpKeys(tname, gkeys, __th_2)
					return xaModBuildAuthcounts(stbl, alTail(forms), __th_3)
				} else {
					return xaModBuildAuthcounts(stbl, alTail(forms), acc)
				}
			} else if alEqual(hn, "type") {
				hinfo := xaParseTypeHdr(nth(1, f), "Type error")
				tname := nth(0, hinfo)
				if (stringFind(tname, "/", 0) >= 0) {
					return xaModBuildAuthcounts(stbl, alTail(forms), xaModAcInc(alCat("typ:", tname), acc))
				} else {
					return xaModBuildAuthcounts(stbl, alTail(forms), acc)
				}
			} else {
				return xaModBuildAuthcounts(stbl, alTail(forms), acc)
			}
		} else {
			return xaModBuildAuthcounts(stbl, alTail(forms), acc)
		}
	}
}

// Collects lowercase symbol names from a top-level import's `:only` list without throwing on malformed input.
func xaModImpOnlySet(syms any, acc any) any {
	if (syms == nil) {
		return alCons(true, acc)
	} else if (pairp(syms) && symbolp(alHead(syms)) && (!(alHead(syms) == nil))) {
		return xaModImpOnlySet(alTail(syms), xaAvlPut(stringDowncase(alStr(alHead(syms))), true, acc))
	} else {
		return nil
	}
}

// Parses top-level import options to detect unqualified imports (`:as` absent) and any `:only` filter without throwing.
func xaModImpUnqualOpts(opts any, hasonly any, onlyset any) any {
	if (opts == nil) {
		return []any{true, hasonly, onlyset}
	} else if (symbolp(alHead(opts)) == nil) {
		return nil
	} else {
		ks := stringDowncase(alStr(alHead(opts)))
		if alEqual(ks, ":as") {
			return nil
		} else if alEqual(ks, ":only") {
			if (alTruthy(hasonly) || (pairp(alTail(opts)) == nil) || (xaProperListP(nth(1, opts)) == nil)) {
				return nil
			} else {
				os := xaModImpOnlySet(nth(1, opts), nil)
				if (os == nil) {
					return nil
				} else {
					return xaModImpUnqualOpts(alTail(alTail(opts)), true, alTail(os))
				}
			}
		} else {
			return nil
		}
	}
}

// Adds unqualified-imported exported type declarations from one module into `stbl` for top-level struct parsing.
func xaModImpAddTypes(ks any, expmap any, typmap any, hasonly any, onlyset any, stbl any) any {
	if (ks == nil) {
		return stbl
	} else {
		k := alHead(ks)
		if ((!(xaSbHasP(k, expmap) == nil)) && ((hasonly == nil) || (!(xaSbHasP(k, onlyset) == nil)))) {
			thit := xaAvlGet(k, typmap)
			ar := func() any { if (thit == nil) { return 0 }; return alTail(thit) }()
			return xaModImpAddTypes(
				alTail(ks),
				expmap,
				typmap,
				hasonly,
				onlyset,
				xaAvlPut(alCat("__typ_decl:", k), []any{true, ar, nil}, stbl),
			)
		} else {
			return xaModImpAddTypes(alTail(ks), expmap, typmap, hasonly, onlyset, stbl)
		}
	}
}

// Extends `stbl` with exported type declarations brought into scope by an unqualified top-level `(import ...)`.
func xaModImpTypesStep(impform any, modmap any, stbl any) any {
	if ((xaProperListP(impform) == nil) ||
		(pairp(alTail(impform)) == nil) ||
		(symbolp(nth(1, impform)) == nil)) {
		return stbl
	} else {
		mhit := xaAvlGet(stringDowncase(alStr(nth(1, impform))), modmap)
		if (mhit == nil) {
			return stbl
		} else {
			opts := xaModImpUnqualOpts(alTail(alTail(impform)), nil, nil)
			if (opts == nil) {
				return stbl
			} else {
				mrec := alTail(mhit)
				typmap := nth(2, mrec)
				return xaModImpAddTypes(
					xaAvlKeysStk([]any{typmap}, nil),
					nth(0, mrec),
					typmap,
					nth(1, opts),
					nth(2, opts),
					stbl,
				)
			}
		}
	}
}

// Adds the names a top-level `struct`/`data`/`type`/`trait` declaration defines (type or trait name, constructor,
// predicate, field accessors and updaters) to the top-level definition set, tracking unqualified imported types in
// source order so single-field structs referencing imported types parse accurately before collision checks.
func xaModTopDeclDefs(forms any, modmap any, stbl any, defs any) any {
	if (forms == nil) {
		return defs
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f)) && pairp(alTail(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if alEqual(hn, "import") {
				return xaModTopDeclDefs(alTail(forms), modmap, xaModImpTypesStep(f, modmap, stbl), defs)
			} else if (alEqual(hn, "struct") || alEqual(hn, "defstruct")) {
				hinfo := xaParseTypeHdr(nth(1, f), "Struct error")
				sname := nth(0, hinfo)
				d0 := xaAvlPut(
					sname,
					true,
					xaAvlPut(alCat("make-", sname), true, xaAvlPut(alCat(sname, "-p"), true, defs)),
				)
				d1 := func() any {
					if alTruthy(xaProperListP(f)) {
						fields := xaMacStructFieldsInWith(f, stbl, xaStrListToAvl(nth(2, hinfo), nil))
						if alTruthy(xaProperListP(fields)) {
							return xaModAddStructDefs(sname, fields, d0)
						} else {
							return d0
						}
					} else {
						return d0
					}
				}()
				return xaModTopDeclDefs(alTail(forms), modmap, stbl, d1)
			} else if alEqual(hn, "data") {
				tname := nth(0, xaParseTypeHdr(nth(1, f), "Data error"))
				return xaModTopDeclDefs(
					alTail(forms),
					modmap,
					stbl,
					xaAvlPut(tname, true, xaAvlPut(alCat(tname, "-p"), true, defs)),
				)
			} else if alEqual(hn, "type") {
				tname := nth(0, xaParseTypeHdr(nth(1, f), "Type error"))
				return xaModTopDeclDefs(alTail(forms), modmap, stbl, xaAvlPut(tname, true, defs))
			} else if (alEqual(hn, "trait") &&
				pairp(nth(1, f)) &&
				symbolp(alHead(nth(1, f))) &&
				(!(alHead(nth(1, f)) == nil))) {
				return xaModTopDeclDefs(
					alTail(forms),
					modmap,
					stbl,
					xaAvlPut(stringDowncase(alStr(alHead(nth(1, f)))), true, defs),
				)
			} else {
				return xaModTopDeclDefs(alTail(forms), modmap, stbl, defs)
			}
		} else {
			return xaModTopDeclDefs(alTail(forms), modmap, stbl, defs)
		}
	}
}

// Checks whether `xs` is a proper list of non-empty strings (for validating `__xa_mod_meta` lists).
func xaModValidStrListP(xs any) any {
	if (xs == nil) {
		return true
	} else if (pairp(xs) == nil) {
		return nil
	} else if (stringp(alHead(xs)) && (alLen(alHead(xs)) > 0)) {
		return xaModValidStrListP(alTail(xs))
	} else {
		return nil
	}
}

// Checks whether `xs` is a proper list of `(name . arity)` pairs with non-empty string names and non-negative fixnum arities.
func xaModValidTypListP(xs any) any {
	if (xs == nil) {
		return true
	} else if (pairp(xs) == nil) {
		return nil
	} else {
		e := alHead(xs)
		if (pairp(e) &&
			stringp(alHead(e)) &&
			(alLen(alHead(e)) > 0) &&
			numberp(alTail(e)) &&
			alTruthy(xaFixnumFits(alTail(e))) &&
			(alTail(e) >= 0)) {
			return xaModValidTypListP(alTail(xs))
		} else {
			return nil
		}
	}
}

// Validates the shape and invariants of an `(__xa_mod_meta name exps typs nullaries macs)` XIF record.
func xaModValidMetaP(m any) any {
	return alAnd(
		pairp(m),
		func() any {
			return alAnd(
				xaProperListP(m),
				func() any {
					return alAnd(
						alEqual(xaListLen(m), 6),
						func() any {
							return alAnd(
								symbolp(alHead(m)),
								func() any {
									return alAnd(
										alEqual(stringDowncase(alStr(alHead(m))), "__xa_mod_meta"),
										func() any {
											return alAnd(
												stringp(nth(1, m)),
												func() any {
													return alAnd(
														xaModValidNameP(stringDowncase(nth(1, m))),
														func() any {
															return alAnd(
																xaModValidStrListP(nth(2, m)),
																func() any {
																	return alAnd(
																		xaModValidTypListP(nth(3, m)),
																		func() any {
																			return alAnd(xaModValidStrListP(nth(4, m)), func() any { return xaModValidStrListP(nth(5, m)) })
																		},
																	)
																},
															)
														},
													)
												},
											)
										},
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

// Inserts every lowercased string in `xs` into an AVL map bound to `val`.
func xaModAvlFromStrs(xs any, val any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaModAvlFromStrs(alTail(xs), val, xaAvlPut(stringDowncase(alHead(xs)), val, acc))
	}
}

// Inserts every `(name . arity)` entry in `xs` into a type-arity AVL map.
func xaModAvlFromTyps(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		e := alHead(xs)
		return xaModAvlFromTyps(alTail(xs), xaAvlPut(stringDowncase(alHead(e)), alTail(e), acc))
	}
}

// Extracts sibling `(__xa_mod_meta ...)` records from XIF metadata into an initial `modmap` for cross-unit imports.
func xaModIfmMods(ifm any, acc any) any {
	if (ifm == nil) {
		return acc
	} else {
		m := alHead(ifm)
		if (pairp(m) && symbolp(alHead(m)) && alEqual(stringDowncase(alStr(alHead(m))), "__xa_mod_meta")) {
			if (xaModValidMetaP(m) == nil) {
				panic("Module error: malformed __xa_mod_meta record")
			} else {
				mnm := stringDowncase(nth(1, m))
				expmap := xaModAvlFromStrs(nth(2, m), true, nil)
				typmap := xaModAvlFromTyps(nth(3, m), nil)
				adtset := xaModAvlFromStrs(nth(4, m), alSym("nullary"), nil)
				macset := xaModAvlFromStrs(nth(5, m), true, nil)
				mrec := []any{expmap, expmap, typmap, adtset, macset}
				return xaModIfmMods(alTail(ifm), xaAvlPut(mnm, mrec, acc))
			}
		} else {
			return xaModIfmMods(alTail(ifm), acc)
		}
	}
}

// Seeds `mod-exptyps` (module -> exported type-arity AVL map) from pre-seeded sibling module interfaces.
func xaModSeedExptyps(ks any, modmap any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		mrec := alTail(xaAvlGet(k, modmap))
		expmap := nth(0, mrec)
		typmap := nth(2, mrec)
		exptyps := xaModFilterExpTypes(xaAvlKeysStk([]any{typmap}, nil), typmap, expmap, nil)
		return xaModSeedExptyps(alTail(ks), modmap, xaAvlPut(k, exptyps, acc))
	}
}

// Collects exported `(name . arity)` pairs from a module's `typmap` and `expmap`.
func xaModExportedTypPairs(ks any, typmap any, expmap any, acc any) any {
	if (ks == nil) {
		return reverse(acc)
	} else {
		k := alHead(ks)
		if (!(xaSbHasP(k, expmap) == nil)) {
			return xaModExportedTypPairs(
				alTail(ks),
				typmap,
				expmap,
				alCons(alCons(k, alTail(xaAvlGet(k, typmap))), acc),
			)
		} else {
			return xaModExportedTypPairs(alTail(ks), typmap, expmap, acc)
		}
	}
}

// Collects exported nullary ADT variant names from a module's `adtset` and `expmap`.
func xaModExportedNullaries(ks any, adtset any, expmap any, acc any) any {
	if (ks == nil) {
		return reverse(acc)
	} else {
		k := alHead(ks)
		if ((!(xaSbHasP(k, expmap) == nil)) && alTruthy(xaModIsNullaryAdtP(k, adtset))) {
			return xaModExportedNullaries(alTail(ks), adtset, expmap, alCons(k, acc))
		} else {
			return xaModExportedNullaries(alTail(ks), adtset, expmap, acc)
		}
	}
}

// Collects exported `defmacro` names from a module's `macset` and `expmap`.
func xaModExportedMacs(ks any, expmap any, acc any) any {
	if (ks == nil) {
		return reverse(acc)
	} else {
		k := alHead(ks)
		if (!(xaSbHasP(k, expmap) == nil)) {
			return xaModExportedMacs(alTail(ks), expmap, alCons(k, acc))
		} else {
			return xaModExportedMacs(alTail(ks), expmap, acc)
		}
	}
}

// Serializes one module's collected interface `mrec` into an XIF `(__xa_mod_meta ...)` form.
func xaModMrecToMeta(mname any, mrec any) any {
	expmap := nth(0, mrec)
	typmap := nth(2, mrec)
	adtset := nth(3, mrec)
	macset := nth(4, mrec)
	exps := xaAvlKeysStk([]any{expmap}, nil)
	typs := xaModExportedTypPairs(xaAvlKeysStk([]any{typmap}, nil), typmap, expmap, nil)
	nullaries := xaModExportedNullaries(xaAvlKeysStk([]any{adtset}, nil), adtset, expmap, nil)
	macs := xaModExportedMacs(xaAvlKeysStk([]any{macset}, nil), expmap, nil)
	return []any{alSym("__xa_mod_meta"), mname, exps, typs, nullaries, macs}
}

// Extracts `(__xa_mod_meta ...)` forms and local module names for all `(module ...)` blocks declared in `forms`.
func xaModExtractMetasLoop(forms any, modmap any, macc any, nacc any) any {
	if (forms == nil) {
		return alCons(reverse(macc), reverse(nacc))
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			alEqual(stringDowncase(alStr(alHead(f))), "module") &&
			pairp(alTail(f)) &&
			symbolp(nth(1, f))) {
			mname := stringDowncase(alStr(nth(1, f)))
			mhit := xaAvlGet(mname, modmap)
			if (mhit == nil) {
				return xaModExtractMetasLoop(alTail(forms), modmap, macc, nacc)
			} else {
				return xaModExtractMetasLoop(
					alTail(forms),
					modmap,
					alCons(xaModMrecToMeta(mname, alTail(mhit)), macc),
					alCons(mname, nacc),
				)
			}
		} else {
			return xaModExtractMetasLoop(alTail(forms), modmap, macc, nacc)
		}
	}
}

// Computes `(mod-metas . privmap)` for all `(module ...)` blocks declared in a compilation unit, seeded by sibling `ifm`.
func xaModUnitIface(forms any, ifm any) any {
	outerTypes := xaModIfmTypes(ifm, nil)
	seedMods := xaModIfmMods(ifm, nil)
	globalTypes := xaModPrescanTypes(forms, outerTypes)
	globalDecls := xaModPutTdecls(xaAvlKeysStk([]any{globalTypes}, nil), globalTypes, nil)
	modExptyps := xaModPrescanModExptyps(
		forms,
		xaModSeedExptyps(xaAvlKeysStk([]any{seedMods}, nil), seedMods, nil),
	)
	col := xaModCollectLoop(forms, seedMods, nil, nil, nil, globalDecls, modExptyps)
	modmap := nth(0, col)
	ex := xaModExtractMetasLoop(forms, modmap, nil, nil)
	privmap := xaModBuildPrivmapLoop(alTail(ex), modmap, nil)
	return alCons(alHead(ex), privmap)
}

// Rewrites generated `defun`/`def` forms that `xa-mod-priv-hit` finds private in `privmap` to `defun-local` so private
// module struct/data helpers, impl helpers of private traits and specializations of private generics stay unexported.
func xaModLocalizePrivDefs(forms any, privmap any, acc any) any {
	if (privmap == nil) {
		return forms
	} else if (forms == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		nf := func() any {
			if (pairp(f) &&
				symbolp(alHead(f)) &&
				pairp(alTail(f)) &&
				alTruthy(func() any {
					hn := stringDowncase(alStr(alHead(f)))
					return (alEqual(hn, "defun") || alEqual(hn, "def"))
				}())) {
				fn0 := xaDefHdrName(nth(1, f))
				if ((!(fn0 == nil)) && (!(xaModPrivHit(stringDowncase(alStr(fn0)), privmap) == nil))) {
					return alCons(alSym("defun-local"), alTail(f))
				} else {
					return f
				}
			} else {
				return f
			}
		}()
		return xaModLocalizePrivDefs(alTail(forms), privmap, alCons(nf, acc))
	}
}

// Filters a list of generated `defun` forms to only those `xa-mod-priv-hit` does not find module-private in
// `privmap` (impl helpers of private traits and specializations of private generics included), returning
// `(pub-defs . pub-name-set)`.
func xaModFilterPubDefs(defs any, privmap any, dacc any, nset any) any {
	if (defs == nil) {
		return alCons(reverse(dacc), nset)
	} else {
		f := alHead(defs)
		fn0 := func() any { if (pairp(f) && pairp(alTail(f))) { return xaDefHdrName(nth(1, f)) }; return nil }()
		low := func() any { if (fn0 == nil) { return "" }; return stringDowncase(alStr(fn0)) }()
		if ((!(privmap == nil)) && (!(fn0 == nil)) && (!(xaModPrivHit(low, privmap) == nil))) {
			return xaModFilterPubDefs(alTail(defs), privmap, dacc, nset)
		} else {
			return xaModFilterPubDefs(
				alTail(defs),
				privmap,
				alCons(f, dacc),
				func() any { if (fn0 == nil) { return nset }; return xaAvlPut(low, true, nset) }(),
			)
		}
	}
}

// Checks whether any public generated function name in `ks` has prefix `pfx` (`"<struct>-"`).
func xaModAnyKeyPrefixP(ks any, pfx any, plen any) any {
	if (ks == nil) {
		return nil
	} else if ((alLen(alHead(ks)) >= plen) && alEqual(alSub(alHead(ks), 0, plen), pfx)) {
		return true
	} else {
		return xaModAnyKeyPrefixP(alTail(ks), pfx, plen)
	}
}

// Checks whether any variant constructor, predicate, or field accessor of a `data` meta is publicly exported in `pub-set`.
func xaModAnyVmetaPubP(vmeta any, pubSet any, pubKeys any) any {
	if (vmeta == nil) {
		return nil
	} else {
		vname := stringDowncase(alHead(alHead(vmeta)))
		vpfx := alCat(vname, "-")
		if ((!(xaSbHasP(vname, pubSet) == nil)) ||
			(!(xaSbHasP(alCat(vname, "-p"), pubSet) == nil)) ||
			alTruthy(xaModAnyKeyPrefixP(pubKeys, vpfx, alLen(vpfx)))) {
			return true
		} else {
			return xaModAnyVmetaPubP(alTail(vmeta), pubSet, pubKeys)
		}
	}
}

// Filters XIF1 metas to omit completely private module types unless referenced in an exported function's signature (`sig-types`),
// keeping `(__xa_data_base name base)` reservations for private `data` ADTs so whole-program tag-base allocation never collides.
func xaModFilterPubMetas(metas any, privmap any, pubSet any, pubKeys any, sigTypes any, acc any) any {
	if (privmap == nil) {
		return metas
	} else if (metas == nil) {
		return reverse(acc)
	} else {
		m := alHead(metas)
		mh := func() any { if (pairp(m) && symbolp(alHead(m))) { return stringDowncase(alStr(alHead(m))) }; return "" }()
		nm := func() any { if (pairp(m) && pairp(alTail(m)) && stringp(nth(1, m))) { return stringDowncase(nth(1, m)) }; return "" }()
		inSig := ((!(sigTypes == nil)) && (!(xaSbHasP(nm, sigTypes) == nil)))
		keep := func() any {
			if alEqual(mh, "__xa_type_meta") {
				return alOr((xaSbHasP(nm, privmap) == nil), func() any { return inSig })
			} else if alEqual(mh, "__xa_struct_meta") {
				if ((xaSbHasP(nm, privmap) == nil) || alTruthy(inSig)) {
					return true
				} else {
					mp := xaSplitModPrefix(nm)
					mk := alCat(alHead(mp), alCat("make-", alTail(mp)))
					spfx := alCat(nm, "-")
					return alOr(
						(!(xaSbHasP(mk, pubSet) == nil)),
						func() any {
							return alOr(
								(!(xaSbHasP(alCat(nm, "-p"), pubSet) == nil)),
								func() any {
									return xaModAnyKeyPrefixP(pubKeys, spfx, alLen(spfx))
								},
							)
						},
					)
				}
			} else if alEqual(mh, "__xa_data_meta") {
				if ((xaSbHasP(nm, privmap) == nil) || alTruthy(inSig)) {
					return true
				} else {
					return alOr(
						(!(xaSbHasP(alCat(nm, "-p"), pubSet) == nil)),
						func() any {
							return alAnd(
								pairp(alTail(alTail(alTail(m)))),
								func() any {
									return xaModAnyVmetaPubP(nth(3, m), pubSet, pubKeys)
								},
							)
						},
					)
				}
			} else {
				return true
			}
		}()
		acc1 := func() any {
			if alTruthy(keep) {
				return alCons(m, acc)
			} else if (alEqual(mh, "__xa_data_meta") && pairp(alTail(alTail(m)))) {
				return alCons([]any{alSym("__xa_data_base"), nm, nth(2, m)}, acc)
			} else {
				return acc
			}
		}()
		return xaModFilterPubMetas(alTail(metas), privmap, pubSet, pubKeys, sigTypes, acc1)
	}
}

// Collects XIF type names for field parsing without treating them as local module members.
func xaModIfmTypes(ifm any, acc any) any {
	if (ifm == nil) {
		return acc
	} else {
		m := alHead(ifm)
		hn := func() any { if (pairp(m) && symbolp(alHead(m))) { return alHead(m) }; return nil }()
		if ((hn == nil) || alEqual(hn, alSym("__xa_mod_meta")) || alEqual(hn, alSym("__xa_data_base"))) {
			return xaModIfmTypes(alTail(ifm), acc)
		} else {
			nm := stringDowncase(nth(1, m))
			arity := func() any {
				if alEqual(hn, alSym("__xa_type_meta")) {
					return nth(2, m)
				} else if (pairp(alTail(alTail(alTail(alTail(m))))) && numberp(nth(4, m))) {
					return nth(4, m)
				} else {
					return 0
				}
			}()
			return xaModIfmTypes(alTail(ifm), xaAvlPut(nm, arity, acc))
		}
	}
}

// Module-system expander returning `(expanded-forms . top-unqual)` with optional sibling metadata and trait checks.
func xaExpandModulesIfExt(forms any, ifm any) any {
	return xaExpandModulesWithModsExt(forms, xaModIfmTypes(ifm, nil), xaModIfmMods(ifm, nil), ifm, nil)
}

// Module-system expander with optional sibling type and module metadata and Phase-1 XIF partial-discovery flag.
func xaExpandModulesIfOpt(forms any, ifm any, partial any) any {
	return alHead(xaExpandModulesWithModsExt(forms, xaModIfmTypes(ifm, nil), xaModIfmMods(ifm, nil), ifm, partial))
}

// Module-system expander with optional sibling type and module metadata for XAO builds.
func xaExpandModulesIf(forms any, ifm any) any {
	return xaExpandModulesIfOpt(forms, ifm, nil)
}

// Flatten modules with outer types and pre-seeded sibling interfaces, rejecting unqualified imports (and module-body
// bindings, `xa-mod-chk-scope-traits`) that collide with trait methods in `forms` or `tr-ifm`; returns
// `(expanded-forms . top-unqual)` for macro-wave and XAO checks.
func xaExpandModulesWithModsExt(forms any, outerTypes any, seedMods any, trIfm any, partial any) any {
	globalTypes := xaModPrescanTypes(forms, outerTypes)
	globalDecls := xaModPutTdecls(xaAvlKeysStk([]any{globalTypes}, nil), globalTypes, nil)
	seedExptyps := func() any { if (seedMods == nil) { return nil }; return xaModSeedExptyps(xaAvlKeysStk([]any{seedMods}, nil), seedMods, nil) }()
	modExptyps := xaModPrescanModExptyps(forms, seedExptyps)
	col := xaModCollectLoop(forms, seedMods, nil, nil, nil, globalDecls, modExptyps)
	modmap := nth(0, col)
	toptypes := nth(2, col)
	topadt := nth(3, col)
	topdefs := xaModTopDeclDefs(forms, modmap, globalDecls, nth(1, col))
	topmfl := func() any { if (modmap == nil) { return alCons(nil, nil) }; return xaMflModule(forms) }()
	env0 := []any{
		nil,
		topdefs,
		toptypes,
		topadt,
		nil,
		nil,
		modmap,
		nil,
		alTail(topmfl),
		alHead(topmfl),
		nil,
		nil,
		toptypes,
		topadt,
	}
	rwp := xaModRwTopListU(globalDecls, partial, forms, env0, nil, nil)
	rws := alHead(rwp)
	topUnqual := alTail(rwp)
	_tic := xaTrChkUnqualImports(forms, trIfm, topUnqual)
	_msc := xaModChkScopeTraits(forms, trIfm, modmap)
	out := func() any {
		if (modmap == nil) {
			return rws
		} else {
			privmap := xaModBuildPrivmapLoop(xaAvlKeysStk([]any{modmap}, nil), modmap, nil)
			authcounts := xaModBuildAuthcounts(globalDecls, rws, nil)
			return alCons([]any{alSym("__xa_mod_priv_meta"), privmap, authcounts}, rws)
		}
	}()
	return alCons(out, topUnqual)
}

// Flatten modules with outer types and pre-seeded sibling module interfaces available; `partial` defers unknown
// sibling imports and local/import collisions only during isolated Phase-1 XIF discovery before sibling metas arrive.
func xaExpandModulesWithModsOpt(forms any, outerTypes any, seedMods any, partial any) any {
	return alHead(xaExpandModulesWithModsExt(forms, outerTypes, seedMods, nil, partial))
}

// Flatten modules with outer and imported types available for field syntax; `partial` defers local/import
// collisions only during isolated Phase-1 XIF discovery before sibling types arrive.
func xaExpandModulesWithTypesOpt(forms any, outerTypes any, partial any) any {
	return xaExpandModulesWithModsOpt(forms, outerTypes, nil, partial)
}

// Flatten modules with the outer type namespace available for field syntax, not member qualification.
func xaExpandModulesWithTypes(forms any, outerTypes any) any {
	return xaExpandModulesWithTypesOpt(forms, outerTypes, nil)
}

// Standalone module expansion has no sibling XIF metadata.
func xaExpandModules(forms any) any {
	return xaExpandModulesIf(forms, nil)
}

// Pushes parameter refinement predicates onto a worklist for nested-module or privacy validation (a non-list or dotted
// parameter list stops the walk, leaving its diagnostic to the frontend shape check).
func xaModPushParamPreds(ps any, stk any) any {
	if (!pairp(ps)) {
		return stk
	} else {
		p := alHead(ps)
		ns := func() any { if (pairp(p) && pairp(alTail(p)) && pairp(alTail(alTail(p)))) { return alCons(nth(2, p), stk) }; return stk }()
		return xaModPushParamPreds(alTail(ps), ns)
	}
}

// Pushes `case`/`match`/`recv-match` clause bodies onto a validation stack while skipping keys/patterns.
func xaModPushClauseBodies(cls any, stk any) any {
	if (cls == nil) {
		return stk
	} else {
		cl := alHead(cls)
		ns := func() any { if pairp(cl) { return xaRevPrepend(alTail(cl), stk) }; return stk }()
		return xaModPushClauseBodies(alTail(cls), ns)
	}
}

// Pushes all elements (including improper tails) of a list onto a module-validation stack.
func xaModPushAny(xs any, stk any) any {
	if (xs == nil) {
		return stk
	} else if pairp(xs) {
		return xaModPushAny(alTail(xs), alCons(alHead(xs), stk))
	} else {
		return alCons(xs, stk)
	}
}

// Pushes only compound `pairp` elements of a list onto a module-validation stack, skipping atoms inline.
func xaModPushPairs(xs any, stk any) any {
	if pairp(xs) {
		el := alHead(xs)
		return xaModPushPairs(alTail(xs), func() any { if pairp(el) { return alCons(el, stk) }; return stk }())
	} else {
		return stk
	}
}

// Case-folded fallback step of `xa-mod-chk-expr-loop` for heads containing uppercase letters or internal `__xa_` prefixes.
func xaModChkExprSlow(hn any, args any, rem any) any {
	if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
		return xaModChkExprLoop(rem)
	} else if alEqual(hn, "quasiquote") {
		return xaModChkExprLoop(
			xaChkPushQqUnqRaw(
				func() any { if pairp(args) { return []any{alCons(alHead(args), 0)} }; return nil }(),
				rem,
			),
		)
	} else if alEqual(hn, "defmacro") {
		mbody := func() any { if (pairp(args) && pairp(alTail(args))) { return alTail(alTail(args)) }; return nil }()
		return xaModChkExprLoop(xaModPushPairs(mbody, rem))
	} else if alEqual(hn, "module") {
		panic("Module error: module must be at top level")
	} else if alEqual(hn, "import") {
		panic("Module error: (import ...) is only allowed at top level or inside (module ...)")
	} else if (alEqual(hn, "defun") ||
		alEqual(hn, "defun-local") ||
		alEqual(hn, "def") ||
		alEqual(hn, "def-")) {
		if (pairp(args) && pairp(alTail(args))) {
			return xaModChkExprLoop(xaModPushParamPreds(nth(1, args), xaModPushPairs(alTail(alTail(args)), rem)))
		} else {
			return xaModChkExprLoop(xaModPushPairs(args, rem))
		}
	} else if (alEqual(hn, "struct") ||
		alEqual(hn, "defstruct") ||
		alEqual(hn, "data") ||
		alEqual(hn, "type")) {
		return xaModChkExprLoop(rem)
	} else if (alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) {
		if pairp(args) {
			return xaModChkExprLoop(xaModPushPairs(alTail(args), xaPushMcRhssSafe(alHead(args), rem)))
		} else {
			return xaModChkExprLoop(rem)
		}
	} else if alEqual(hn, "lambda") {
		if pairp(args) {
			return xaModChkExprLoop(xaModPushPairs(nth(4, xaParseLambdaHdr(args)), rem))
		} else {
			return xaModChkExprLoop(rem)
		}
	} else if (alEqual(hn, "mv-let") || alEqual(hn, "bind")) {
		if (pairp(args) && pairp(alTail(args))) {
			return xaModChkExprLoop(alCons(nth(1, args), xaModPushPairs(alTail(alTail(args)), rem)))
		} else {
			return xaModChkExprLoop(xaModPushPairs(args, rem))
		}
	} else if alEqual(hn, "__xa_setq") {
		if (pairp(args) && pairp(alTail(args))) {
			return xaModChkExprLoop(alCons(nth(1, args), rem))
		} else {
			return xaModChkExprLoop(rem)
		}
	} else if (alEqual(hn, "match") || alEqual(hn, "case")) {
		if pairp(args) {
			return xaModChkExprLoop(alCons(alHead(args), xaModPushClauseBodies(alTail(args), rem)))
		} else {
			return xaModChkExprLoop(rem)
		}
	} else if alEqual(hn, "recv-match") {
		return xaModChkExprLoop(xaModPushClauseBodies(args, rem))
	} else {
		return xaModChkExprLoop(xaModPushPairs(args, rem))
	}
}

// Explicit-stack check ensuring `(module ...)` and `(import ...)` never appear nested inside expressions or
// definitions.
func xaModChkExprLoop(stk any) any {
	if (stk == nil) {
		return true
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if (pairp(e) == nil) {
			return xaModChkExprLoop(rem)
		} else {
			hd := alHead(e)
			args := alTail(e)
			if (symbolp(hd) == nil) {
				return xaModChkExprLoop(xaModPushPairs(e, rem))
			} else {
				__xar_case_k := hd
				switch __xar_case_k {
				case alSym("quote"):
					return xaModChkExprLoop(rem)
				case alSym("quasiquote"):
					return xaModChkExprLoop(
						xaChkPushQqUnqRaw(
							func() any { if pairp(args) { return []any{alCons(alHead(args), 0)} }; return nil }(),
							rem,
						),
					)
				case alSym("defmacro"):
					mbody := func() any { if (pairp(args) && pairp(alTail(args))) { return alTail(alTail(args)) }; return nil }()
					return xaModChkExprLoop(xaModPushPairs(mbody, rem))
				case alSym("module"):
					panic("Module error: module must be at top level")
				case alSym("import"):
					panic("Module error: (import ...) is only allowed at top level or inside (module ...)")
				case alSym("defun"), alSym("defun-local"), alSym("def"), alSym("def-"):
					if (pairp(args) && pairp(alTail(args))) {
						return xaModChkExprLoop(xaModPushParamPreds(nth(1, args), xaModPushPairs(alTail(alTail(args)), rem)))
					} else {
						return xaModChkExprLoop(xaModPushPairs(args, rem))
					}
				case alSym("struct"), alSym("defstruct"), alSym("data"), alSym("type"):
					return xaModChkExprLoop(rem)
				case alSym("let"), alSym("let*"), alSym("par-let"):
					if pairp(args) {
						return xaModChkExprLoop(xaModPushPairs(alTail(args), xaPushMcRhssSafe(alHead(args), rem)))
					} else {
						return xaModChkExprLoop(rem)
					}
				case alSym("lambda"):
					if pairp(args) {
						return xaModChkExprLoop(xaModPushPairs(nth(4, xaParseLambdaHdr(args)), rem))
					} else {
						return xaModChkExprLoop(rem)
					}
				case alSym("mv-let"), alSym("bind"):
					if (pairp(args) && pairp(alTail(args))) {
						return xaModChkExprLoop(alCons(nth(1, args), xaModPushPairs(alTail(alTail(args)), rem)))
					} else {
						return xaModChkExprLoop(xaModPushPairs(args, rem))
					}
				case alSym("match"), alSym("case"):
					if pairp(args) {
						return xaModChkExprLoop(alCons(alHead(args), xaModPushClauseBodies(alTail(args), rem)))
					} else {
						return xaModChkExprLoop(rem)
					}
				case alSym("recv-match"):
					return xaModChkExprLoop(xaModPushClauseBodies(args, rem))
				default:
					raw := alStr(hd)
					n := alLen(raw)
					if ((n > 0) && (!(alAt(raw, 0) == 95)) && (xaStrHasUpperP(raw, 0, n) == nil)) {
						return xaModChkExprLoop(xaModPushPairs(args, rem))
					} else {
						return xaModChkExprSlow(stringDowncase(raw), args, rem)
					}
				}
			}
		}
	}
}

// Pushes non-`import` forms of a top-level `module` body onto the nested-module/import check stack.
func xaModChkModbody(body any, stk any) any {
	if (body == nil) {
		return stk
	} else {
		f := alHead(body)
		ns := func() any { if (pairp(f) && symbolp(alHead(f)) && alEqual(stringDowncase(alStr(alHead(f))), "import")) { return stk }; return alCons(f, stk) }()
		return xaModChkModbody(alTail(body), ns)
	}
}

// Pushes top-level forms (unwrapping top-level `module` bodies and allowing top-level `import`) for nesting validation.
func xaModChkTopPush(forms any, stk any) any {
	if (forms == nil) {
		return stk
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if alEqual(hn, "module") {
				return xaModChkTopPush(alTail(forms), xaModChkModbody(alTail(alTail(f)), stk))
			} else if alEqual(hn, "import") {
				return xaModChkTopPush(alTail(forms), stk)
			} else {
				return xaModChkTopPush(alTail(forms), alCons(f, stk))
			}
		} else {
			return xaModChkTopPush(alTail(forms), alCons(f, stk))
		}
	}
}

// Preflight gate rejecting misplaced `(module ...)` or `(import ...)` forms anywhere outside top level.
func xaModChkNestedModimp(forms any) any {
	return xaModChkExprLoop(xaModChkTopPush(forms, nil))
}

// Extracts the owning module name before the final `/` of a qualified function name (or nil if top-level).
func xaModPrivOfFn(fnm any) any {
	low := stringDowncase(fnm)
	sl := xaModLastSlash(low, 0, -1)
	if (sl < 0) {
		return nil
	} else {
		return alSub(low, 0, sl)
	}
}

// Walks quoted/quasiquoted data to ensure macro expansions cannot smuggle private `mod/sym` references across modules.
func xaModChkPrivQuote(stk any, privmap any, ownmod any) any {
	if (stk == nil) {
		return true
	} else {
		stk0 := func() any { if pairp(stk) { return stk }; return []any{stk} }()
		q := alHead(stk0)
		rem := alTail(stk0)
		if symbolp(q) {
			_ok := xaModPrivFail(stringDowncase(alStr(q)), privmap, ownmod)
			return xaModChkPrivQuote(rem, privmap, ownmod)
		} else if pairp(q) {
			return xaModChkPrivQuote(alCons(alHead(q), alCons(alTail(q), rem)), privmap, ownmod)
		} else {
			return xaModChkPrivQuote(rem, privmap, ownmod)
		}
	}
}

// Collects type expressions from typed `(var Type ...)` parameter or `bind`/`mv-let` binder entries.
func xaModPushParamTypes(ps any, acc any) any {
	if (pairp(ps) == nil) {
		return acc
	} else {
		p := alHead(ps)
		return xaModPushParamTypes(
			alTail(ps),
			func() any { if (pairp(p) && pairp(alTail(p))) { return alCons(nth(1, p), acc) }; return acc }(),
		)
	}
}

// Collects type expressions from typed `((var Type) init)` bindings in `let`/`let*`/`par-let`.
func xaModPushLetLhsTypes(bnds any, acc any) any {
	if (pairp(bnds) == nil) {
		return acc
	} else {
		b := alHead(bnds)
		return xaModPushLetLhsTypes(
			alTail(bnds),
			func() any { if (pairp(b) && pairp(alHead(b)) && pairp(alTail(alHead(b)))) { return alCons(nth(1, alHead(b)), acc) }; return acc }(),
		)
	}
}

// Explicit-stack post-expansion privacy enforcer ensuring no code outside a module references its non-exported symbols
// (checking inline `let`/`lambda`/`bind` type annotations too when `chk-types-p` is non-nil; a dotted tail such as an
// improper field spec is walked as one more element, leaving its diagnostic to the validators).
func xaModChkPrivLoopEx(stk any, privmap any, ownmod any, chkTypesP any) any {
	if ((privmap == nil) || (stk == nil)) {
		return true
	} else {
		stk0 := func() any { if pairp(stk) { return stk }; return []any{stk} }()
		e := alHead(stk0)
		rem := alTail(stk0)
		if symbolp(e) {
			_ok := xaModPrivFail(stringDowncase(alStr(e)), privmap, ownmod)
			return xaModChkPrivLoopEx(rem, privmap, ownmod, chkTypesP)
		} else if (pairp(e) == nil) {
			return xaModChkPrivLoopEx(rem, privmap, ownmod, chkTypesP)
		} else {
			hd := alHead(e)
			args := alTail(e)
			if symbolp(hd) {
				hn := stringDowncase(alStr(hd))
				if (alEqual(hn, "__xa_vec_lit") || alEqual(hn, "quote") || alEqual(hn, "quasiquote")) {
					_qok := xaModChkPrivQuote(args, privmap, ownmod)
					return xaModChkPrivLoopEx(rem, privmap, ownmod, chkTypesP)
				} else if (alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) {
					_tok := func() any { if (alTruthy(chkTypesP) && pairp(args)) { return xaModChkPrivQuote(xaModPushLetLhsTypes(alHead(args), nil), privmap, ownmod) }; return true }()
					return xaModChkPrivLoopEx(
						xaRevPrependSafe(alTail(args), xaPushMcRhssSafe(alHead(args), rem)),
						privmap,
						ownmod,
						chkTypesP,
					)
				} else if alEqual(hn, "lambda") {
					lh := xaParseLambdaHdr(args)
					_tok := func() any {
						if alTruthy(chkTypesP) {
							ts0 := xaModPushParamTypes(nth(0, lh), nil)
							ts1 := func() any { if alTruthy(nth(2, lh)) { return alCons(nth(3, lh), ts0) }; return ts0 }()
							return xaModChkPrivQuote(ts1, privmap, ownmod)
						} else {
							return true
						}
					}()
					return xaModChkPrivLoopEx(xaRevPrependSafe(nth(4, lh), rem), privmap, ownmod, chkTypesP)
				} else if (alEqual(hn, "mv-let") || alEqual(hn, "bind")) {
					_tok := func() any { if (alTruthy(chkTypesP) && pairp(args)) { return xaModChkPrivQuote(xaModPushParamTypes(alHead(args), nil), privmap, ownmod) }; return true }()
					return xaModChkPrivLoopEx(
						alCons(nth(1, args), xaRevPrependSafe(alTail(alTail(args)), rem)),
						privmap,
						ownmod,
						chkTypesP,
					)
				} else if alEqual(hn, "case") {
					return xaModChkPrivLoopEx(
						alCons(alHead(args), xaModPushClauseBodies(alTail(args), rem)),
						privmap,
						ownmod,
						chkTypesP,
					)
				} else if alEqual(hn, "__xa_setq") {
					return xaModChkPrivLoopEx(alCons(alHead(args), alCons(nth(1, args), rem)), privmap, ownmod, chkTypesP)
				} else {
					return xaModChkPrivLoopEx(alCons(hd, xaRevPrependSafe(args, rem)), privmap, ownmod, chkTypesP)
				}
			} else {
				return xaModChkPrivLoopEx(alCons(hd, xaRevPrependSafe(args, rem)), privmap, ownmod, chkTypesP)
			}
		}
	}
}

// Wrapper for `xa-mod-chk-priv-loop-ex` with type-annotation privacy enforcement enabled.
func xaModChkPrivLoop(stk any, privmap any, ownmod any) any {
	return xaModChkPrivLoopEx(stk, privmap, ownmod, true)
}

// Rejects top-level `(export ...)` declarations that try to re-export a private module-qualified symbol (impl helpers
// and specializations included, through `xa-mod-priv-hit`).
func xaModChkExportPriv(syms any, privmap any) any {
	if (syms == nil) {
		return true
	} else {
		s := alHead(syms)
		_ok := func() any {
			if symbolp(s) {
				low := stringDowncase(alStr(s))
				if (!(xaModPrivHit(low, privmap) == nil)) {
					panic(alCat("Module error: cannot export private module symbol ", alStr(s)))
				} else {
					return true
				}
			} else {
				return true
			}
		}()
		return xaModChkExportPriv(alTail(syms), privmap)
	}
}

// Enforces module privacy across a `defun`'s parameter types/predicates, return type/refinement, and body under `ownmod`.
func xaModChkDefunPrivInEx(f any, privmap any, ownmod any, chkTypesP any) any {
	fntps := func() any { if pairp(nth(1, f)) { return xaStrListToAvl(nth(2, xaParseFnHdr(nth(1, f), "Function error")), nil) }; return nil }()
	s0 := xaModPushParamPreds(nth(2, f), nil)
	sig := xaSplitDefunSig(alTail(alTail(alTail(f))))
	sp := func() any { if alTruthy(alHead(sig)) { return xaSplitRetRefinementTp(nth(1, sig), nil, nil, fntps) }; return alCons(nil, nil) }()
	_tok := func() any {
		if alTruthy(chkTypesP) {
			ts0 := xaModPushParamTypes(nth(2, f), nil)
			ts1 := func() any { if (alTruthy(alHead(sig)) && (!(alHead(sp) == nil))) { return alCons(alHead(sp), ts0) }; return ts0 }()
			return xaModChkPrivQuote(ts1, privmap, ownmod)
		} else {
			return true
		}
	}()
	s1 := func() any { if (!(alTail(sp) == nil)) { return alCons(alTail(sp), s0) }; return s0 }()
	s2 := xaRevPrependSafe(nth(4, sig), s1)
	return xaModChkPrivLoopEx(s2, privmap, ownmod, chkTypesP)
}

// Wrapper for `xa-mod-chk-defun-priv-in-ex` with type-annotation privacy enforcement enabled.
func xaModChkDefunPrivIn(f any, privmap any, ownmod any) any {
	return xaModChkDefunPrivInEx(f, privmap, ownmod, true)
}

// Scans expanded forms for `__xa_mod_priv_meta` and `__xa_mod_top` markers to recover `privmap` and `authcounts`.
func xaModFindPrivmeta(forms any, hasmeta any, privmap any, hasauth any, authcounts any) any {
	if (forms == nil) {
		return []any{hasmeta, privmap, hasauth, authcounts}
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if alEqual(hn, "__xa_mod_priv_meta") {
				npm := func() any { if (privmap == nil) { return nth(1, f) }; return privmap }()
				nha := alOr(hasauth, func() any { return pairp(alTail(alTail(f))) })
				nac := func() any { if ((authcounts == nil) && pairp(alTail(alTail(f)))) { return nth(2, f) }; return authcounts }()
				return xaModFindPrivmeta(alTail(forms), true, npm, nha, nac)
			} else if alEqual(hn, "__xa_mod_top") {
				return xaModFindPrivmeta(alTail(forms), true, privmap, hasauth, authcounts)
			} else {
				return xaModFindPrivmeta(alTail(forms), hasmeta, privmap, hasauth, authcounts)
			}
		} else {
			return xaModFindPrivmeta(alTail(forms), hasmeta, privmap, hasauth, authcounts)
		}
	}
}

// Rejects definitions emitted inside `__xa_mod_top` whose names contain `/` (forged cross-module definitions).
func xaModChkMtopInnerDef(inner any) any {
	if (pairp(inner) && symbolp(alHead(inner)) && pairp(alTail(inner))) {
		hn := stringDowncase(alStr(alHead(inner)))
		if (alEqual(hn, "defun") ||
			alEqual(hn, "defun-local") ||
			alEqual(hn, "def") ||
			alEqual(hn, "def-") ||
			alEqual(hn, "defmacro")) {
			fn0 := xaDefHdrName(nth(1, inner))
			if (!(fn0 == nil)) {
				return xaModCheckNoSlashSym(fn0, hn)
			} else {
				return true
			}
		} else if (alEqual(hn, "struct") ||
			alEqual(hn, "defstruct") ||
			alEqual(hn, "data") ||
			alEqual(hn, "type")) {
			hinfo := xaParseTypeHdr(
				nth(1, inner),
				func() any {
					if alEqual(hn, "data") {
						return "Data error"
					} else if alEqual(hn, "type") {
						return "Type error"
					} else {
						return "Struct error"
					}
				}(),
			)
			tname := nth(0, hinfo)
			if (stringFind(tname, "/", 0) >= 0) {
				panic(alCat("Module error: identifier cannot contain '/': ", tname))
			} else {
				return true
			}
		} else {
			return true
		}
	} else {
		return true
	}
}

// Reports whether `nm` is a generated XAO prelude-mangled name `__xam_p<digits>_...`, whose embedded `/` is
// internal mangling rather than a module qualifier.
func xaModXamMangledP(nm any) any {
	return alAnd(
		(alLen(nm) >= 8),
		func() any {
			return alAnd(
				alEqual(alSub(nm, 0, 7), "__xam_p"),
				func() any {
					return func() any {
						c := alAt(nm, 7)
						return ((c >= 48) && (c <= 57))
					}()
				},
			)
		},
	)
}

// Owning module of a definition the enforcement pass walks: the module prefix of a `mod/name` definition, or,
// for an impl helper the trait lowering generated under the shared global naming contract, the module whose
// `(impl ...)` wrote it, recorded by Pass B under `__xat_own:<helper>`.
func xaModOwnOfDef(lowfn any, hassl any, privmap any) any {
	if alTruthy(hassl) {
		return xaModPrivOfFn(lowfn)
	} else {
		hit := func() any { if alTruthy(xaTrImplHelperP(lowfn)) { return xaAvlGet(alCat("__xat_own:", lowfn), privmap) }; return nil }()
		if (hit == nil) {
			return nil
		} else {
			return alTail(hit)
		}
	}
}

// Tests whether a name is one of the `__xat_impl_` helpers the trait lowering owns.
func xaTrImplHelperP(nm any) any {
	return (stringp(nm) && (alLen(nm) >= 11) && alEqual(alSub(nm, 0, 11), "__xat_impl_"))
}

// Module that wrote one surface `(trait ...)` or `(impl ...)` block, read from the names module flattening
// qualified: a trait declares itself under its module, and an impl defines its methods under the module that
// wrote it, whichever module declared the trait. A top-level declaration is owned by no module.
func xaModDeclOwn(f any) any {
	hn := stringDowncase(alStr(alHead(f)))
	if alEqual(hn, "trait") {
		hdr := func() any { if pairp(alTail(f)) { return nth(1, f) }; return nil }()
		if (pairp(hdr) && symbolp(alHead(hdr))) {
			return xaTrNameMod(stringDowncase(alStr(alHead(hdr))))
		} else {
			return nil
		}
	} else {
		return xaTrImplOwner(f)
	}
}

// Post-expansion module security pass stripping `__xa_mod_*` wrappers, enforcing privacy, and verifying
// authorized `/` defs (`chk-types-p` enables type-annotation privacy checks before type-alias expansion).
func xaModEnforceLoop(forms any, privmap any, hasauth any, authcounts any, chkTypesP any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if alEqual(hn, "__xa_mod_priv_meta") {
				return xaModEnforceLoop(alTail(forms), privmap, hasauth, authcounts, chkTypesP, acc)
			} else if alEqual(hn, "__xa_type_meta") {
				return xaModEnforceLoop(alTail(forms), privmap, hasauth, authcounts, chkTypesP, alCons(f, acc))
			} else if alEqual(hn, "__xa_mod_top") {
				ownmod := nth(1, f)
				inner := nth(2, f)
				_ns := xaModChkMtopInnerDef(inner)
				_ok := xaModChkPrivLoopEx([]any{inner}, privmap, ownmod, chkTypesP)
				return xaModEnforceLoop(alTail(forms), privmap, hasauth, authcounts, chkTypesP, alCons(inner, acc))
			} else if (alEqual(hn, "defun") ||
				alEqual(hn, "defun-local") ||
				alEqual(hn, "def") ||
				alEqual(hn, "def-")) {
				fn0 := func() any { if pairp(alTail(f)) { return xaDefHdrName(nth(1, f)) }; return nil }()
				if ((!(fn0 == nil)) && pairp(alTail(alTail(f)))) {
					lowfn := stringDowncase(alStr(fn0))
					isXamp := xaModXamMangledP(lowfn)
					hassl := ((!alTruthy(isXamp)) && (stringFind(lowfn, "/", 0) >= 0))
					cr := func() any { if (alTruthy(hassl) && alTruthy(hasauth)) { return xaModAcConsume(alCat("fn:", lowfn), authcounts) }; return alCons(true, authcounts) }()
					_auth := func() any { if (alHead(cr) == nil) { return func() any { panic(alCat("Module error: identifier cannot contain '/': ", alStr(fn0))) }() }; return true }()
					ownmod := xaModOwnOfDef(lowfn, hassl, privmap)
					_ok := xaModChkDefunPrivInEx(f, privmap, ownmod, chkTypesP)
					nf := func() any { if ((alEqual(hn, "defun") || alEqual(hn, "def")) && (!(xaModPrivHit(lowfn, privmap) == nil))) { return alCons(alSym("defun-local"), alTail(f)) }; return f }()
					return xaModEnforceLoop(alTail(forms), privmap, hasauth, alTail(cr), chkTypesP, alCons(nf, acc))
				} else {
					_ok := xaModChkPrivLoopEx([]any{f}, privmap, nil, chkTypesP)
					return xaModEnforceLoop(alTail(forms), privmap, hasauth, authcounts, chkTypesP, alCons(f, acc))
				}
			} else if alEqual(hn, "defmacro") {
				if (pairp(alTail(f)) && symbolp(nth(1, f))) {
					lowfn := stringDowncase(alStr(nth(1, f)))
					isXamp := xaModXamMangledP(lowfn)
					hassl := ((!alTruthy(isXamp)) && (stringFind(lowfn, "/", 0) >= 0))
					cr := func() any { if (alTruthy(hassl) && alTruthy(hasauth)) { return xaModAcConsume(alCat("mac:", lowfn), authcounts) }; return alCons(true, authcounts) }()
					_auth := func() any { if (alHead(cr) == nil) { return func() any { panic(alCat("Module error: identifier cannot contain '/': ", alStr(nth(1, f)))) }() }; return true }()
					ownmod := func() any { if alTruthy(hassl) { return xaModPrivOfFn(lowfn) }; return nil }()
					_ok := xaModChkPrivLoopEx(alTail(alTail(alTail(f))), privmap, ownmod, chkTypesP)
					return xaModEnforceLoop(alTail(forms), privmap, hasauth, alTail(cr), chkTypesP, alCons(f, acc))
				} else {
					_ok := xaModChkPrivLoopEx([]any{f}, privmap, nil, chkTypesP)
					return xaModEnforceLoop(alTail(forms), privmap, hasauth, authcounts, chkTypesP, alCons(f, acc))
				}
			} else if (alEqual(hn, "struct") ||
				alEqual(hn, "defstruct") ||
				alEqual(hn, "data") ||
				alEqual(hn, "type")) {
				if pairp(alTail(f)) {
					hinfo := xaParseTypeHdr(
						nth(1, f),
						func() any {
							if alEqual(hn, "data") {
								return "Data error"
							} else if alEqual(hn, "type") {
								return "Type error"
							} else {
								return "Struct error"
							}
						}(),
					)
					tname := nth(0, hinfo)
					hassl := (stringFind(tname, "/", 0) >= 0)
					cr := func() any { if (alTruthy(hassl) && alTruthy(hasauth)) { return xaModAcConsume(alCat("typ:", tname), authcounts) }; return alCons(true, authcounts) }()
					_auth := func() any { if (alHead(cr) == nil) { return func() any { panic(alCat("Module error: identifier cannot contain '/': ", tname)) }() }; return true }()
					ownmod := func() any { if alTruthy(hassl) { return xaModPrivOfFn(tname) }; return nil }()
					_ok := xaModChkPrivLoopEx(alTail(alTail(f)), privmap, ownmod, chkTypesP)
					return xaModEnforceLoop(alTail(forms), privmap, hasauth, alTail(cr), chkTypesP, alCons(f, acc))
				} else {
					_ok := xaModChkPrivLoopEx([]any{f}, privmap, nil, chkTypesP)
					return xaModEnforceLoop(alTail(forms), privmap, hasauth, authcounts, chkTypesP, alCons(f, acc))
				}
			} else if alEqual(hn, "export") {
				_ok := xaModChkExportPriv(alTail(f), privmap)
				return xaModEnforceLoop(alTail(forms), privmap, hasauth, authcounts, chkTypesP, alCons(f, acc))
			} else if (alEqual(hn, "trait") || alEqual(hn, "impl")) {
				_ok := xaModChkPrivLoopEx([]any{f}, privmap, xaModDeclOwn(f), chkTypesP)
				return xaModEnforceLoop(alTail(forms), privmap, hasauth, authcounts, chkTypesP, alCons(f, acc))
			} else if (alEqual(hn, "__xa_struct_meta") || alEqual(hn, "__xa_data_meta")) {
				if (alTruthy(hasauth) && pairp(alTail(f)) && stringp(nth(1, f))) {
					tname := nth(1, f)
					if (stringFind(tname, "/", 0) >= 0) {
						cr := xaModAcConsume(alCat("typ:", tname), authcounts)
						_auth := func() any { if (alHead(cr) == nil) { return func() any { panic(alCat("Module error: identifier cannot contain '/': ", tname)) }() }; return true }()
						ehit := xaAvlGet(alCat("exp:", tname), alTail(cr))
						ac2 := func() any { if (ehit == nil) { return alTail(cr) }; return xaModAcIncList(alTail(ehit), alTail(cr)) }()
						return xaModEnforceLoop(alTail(forms), privmap, hasauth, ac2, chkTypesP, alCons(f, acc))
					} else {
						return xaModEnforceLoop(alTail(forms), privmap, hasauth, authcounts, chkTypesP, alCons(f, acc))
					}
				} else {
					return xaModEnforceLoop(alTail(forms), privmap, hasauth, authcounts, chkTypesP, alCons(f, acc))
				}
			} else {
				_ok := xaModChkPrivLoopEx([]any{f}, privmap, nil, chkTypesP)
				return xaModEnforceLoop(alTail(forms), privmap, hasauth, authcounts, chkTypesP, alCons(f, acc))
			}
		} else {
			_ok := xaModChkPrivLoopEx([]any{f}, privmap, nil, chkTypesP)
			return xaModEnforceLoop(alTail(forms), privmap, hasauth, authcounts, chkTypesP, alCons(f, acc))
		}
	}
}

// Entry point running post-expansion module privacy and authorization enforcement with explicit `chk-types-p`.
func xaModEnforcePrivsOpts(forms any, chkTypesP any) any {
	mr := xaModFindPrivmeta(forms, nil, nil, nil, nil)
	if (nth(0, mr) == nil) {
		return forms
	} else {
		return xaModEnforceLoop(forms, nth(1, mr), nth(2, mr), nth(3, mr), chkTypesP, nil)
	}
}

// Non-stripping pre-pass checking module privacy and `authcounts` before alias expansion or between macro waves.
func xaModChkPrivsPre(forms any) any {
	mr := xaModFindPrivmeta(forms, nil, nil, nil, nil)
	if (nth(0, mr) == nil) {
		return true
	} else {
		_ok := xaModEnforceLoop(forms, nth(1, mr), nth(2, mr), nth(3, mr), true, nil)
		return true
	}
}

// Entry point running post-expansion module privacy and authorization enforcement whenever module metadata is present.
func xaModEnforcePrivs(forms any) any {
	return xaModEnforcePrivsOpts(forms, true)
}

// Extracts the function name symbol from either a plain symbol or a generic `(name tp1 ...)` header.
func xaDefHdrName(hdr any) any {
	if symbolp(hdr) {
		return hdr
	} else if (pairp(hdr) && symbolp(alHead(hdr))) {
		return alHead(hdr)
	} else {
		return nil
	}
}

// Fast-path scan checking whether top-level forms or XIF metas contain any `(type ...)` alias definitions.
func xaTaHasAliasP(forms any, ifm any) any {
	if pairp(forms) {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f)) && alEqual(stringDowncase(alStr(alHead(f))), "type")) {
			return true
		} else {
			return xaTaHasAliasP(alTail(forms), ifm)
		}
	} else if pairp(ifm) {
		m := alHead(ifm)
		if (pairp(m) && symbolp(alHead(m)) && alEqual(stringDowncase(alStr(alHead(m))), "__xa_type_meta")) {
			return true
		} else {
			return xaTaHasAliasP(nil, alTail(ifm))
		}
	} else {
		return nil
	}
}

// Collects lowercased `struct`/`defstruct`/`data` and XIF meta type names with arities to detect alias collisions.
func xaTaCollectSdLoop(forms any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f)) && pairp(alTail(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if (alEqual(hn, "struct") || alEqual(hn, "defstruct") || alEqual(hn, "data")) {
				hinfo := xaParseTypeHdr(
					nth(1, f),
					func() any { if alEqual(hn, "data") { return "Data error" }; return "Struct error" }(),
				)
				return xaTaCollectSdLoop(alTail(forms), xaAvlPut(nth(0, hinfo), nth(1, hinfo), acc))
			} else if (alEqual(hn, "__xa_struct_meta") || alEqual(hn, "__xa_data_meta")) {
				nt := func() any { if (pairp(alTail(alTail(alTail(alTail(f))))) && numberp(nth(4, f))) { return nth(4, f) }; return 0 }()
				return xaTaCollectSdLoop(alTail(forms), xaAvlPut(nth(1, f), nt, acc))
			} else {
				return xaTaCollectSdLoop(alTail(forms), acc)
			}
		} else {
			return xaTaCollectSdLoop(alTail(forms), acc)
		}
	}
}

// Validates that a `__xa_type_meta` type-parameter list is a proper list of distinct non-reserved strings.
// An `!e` entry is an EFFECT parameter and is accepted under the same rules a `(type (Handler !e) ...)`
// header parses, so a cross-unit effect-parameterized alias survives XIF/XAO interface validation.
func xaTaValidTparamsP(tps any, seen any) any {
	if (tps == nil) {
		return true
	} else if (pairp(tps) == nil) {
		return nil
	} else {
		p := alHead(tps)
		if (stringp(p) == nil) {
			return nil
		} else {
			low := stringDowncase(p)
			if (alEqual(alLen(p), 0) || (stringFind(p, "/", 0) >= 0)) {
				return nil
			} else if alEqual(alAt(p, 0), 33) {
				en := func() any { if (alLen(low) > 1) { return alSub(low, 1, alLen(low)) }; return "" }()
				if (alEqual(alLen(en), 0) ||
					alEqual(en, "pure") ||
					alTruthy(xaCapNameValidP(en)) ||
					alTruthy(xaTypeFbipBaseP(en)) ||
					(!(xaSbHasP(low, seen) == nil))) {
					return nil
				} else {
					return xaTaValidTparamsP(alTail(tps), xaAvlPut(low, true, seen))
				}
			} else if alTruthy(xaPrimTypeNameP(low)) {
				return nil
			} else if (!(xaSbHasP(low, seen) == nil)) {
				return nil
			} else {
				return xaTaValidTparamsP(alTail(tps), xaAvlPut(low, true, seen))
			}
		}
	}
}

// Validates the shape and invariants of an `(__xa_type_meta name arity tparams target)` XIF record.
func xaTaValidMetaP(m any) any {
	return alAnd(
		pairp(m),
		func() any {
			return alAnd(
				xaProperListP(m),
				func() any {
					return alAnd(
						alEqual(xaListLen(m), 5),
						func() any {
							return alAnd(
								symbolp(alHead(m)),
								func() any {
									return alAnd(
										alEqual(stringDowncase(alStr(alHead(m))), "__xa_type_meta"),
										func() any {
											return func() any {
												nm := nth(1, m)
												ar := nth(2, m)
												tps := nth(3, m)
												return alAnd(
													stringp(nm),
													func() any {
														return alAnd(
															(alLen(nm) > 0),
															func() any {
																return alAnd(
																	(!(alEqual(alAt(nm, 0), 33))),
																	func() any {
																		return alAnd(
																			(xaBuiltinTypeNameP(stringDowncase(nm)) == nil),
																			func() any {
																				return alAnd(
																					numberp(ar),
																					func() any {
																						return alAnd(
																							xaFixnumFits(ar),
																							func() any {
																								return alAnd(
																									(ar >= 0),
																									func() any {
																										return alAnd(xaTaValidTparamsP(tps, nil), func() any { return alEqual(xaListLen(tps), ar) })
																									},
																								)
																							},
																						)
																					},
																				)
																			},
																		)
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
				},
			)
		},
	)
}

// Seeds the type-alias table from sibling-module `(__xa_type_meta name arity tparams target)` XIF records,
// rejecting malformed records, builtin hijacks, and struct/data collisions.
func xaTaSeedMetas(ifm any, sdmap any, tamap any) any {
	if (ifm == nil) {
		return tamap
	} else {
		m := alHead(ifm)
		if (pairp(m) && symbolp(alHead(m)) && alEqual(stringDowncase(alStr(alHead(m))), "__xa_type_meta")) {
			if (xaTaValidMetaP(m) == nil) {
				panic("Type error: malformed __xa_type_meta record")
			} else {
				nm := stringDowncase(nth(1, m))
				ent := []any{nth(2, m), nth(3, m), nth(4, m)}
				prev := xaAvlGet(nm, tamap)
				if (!(xaSbHasP(nm, sdmap) == nil)) {
					panic(alCat("Type error: type alias ", alCat(nm, " conflicts with struct/data definition")))
				} else if ((!(prev == nil)) && (!(alEqual(alTail(prev), ent)))) {
					panic(alCat("Type error: duplicate type alias ", nm))
				} else {
					return xaTaSeedMetas(alTail(ifm), sdmap, xaAvlPut(nm, ent, tamap))
				}
			}
		} else {
			return xaTaSeedMetas(alTail(ifm), sdmap, tamap)
		}
	}
}

// Collects and validates top-level `(type hdr target)` definitions, rejecting builtins, duplicates, and struct/data collisions.
func xaTaCollectAliases(forms any, sdmap any, tamap any, order any) any {
	if (forms == nil) {
		return alCons(tamap, reverse(order))
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f)) && alEqual(stringDowncase(alStr(alHead(f))), "type")) {
			if ((xaProperListP(f) == nil) || (!(alEqual(xaListLen(f), 3)))) {
				panic("Type error: expected (type Name Target)")
			} else {
				hinfo := xaParseTypeHdr(nth(1, f), "Type error")
				tname := nth(0, hinfo)
				ar := nth(1, hinfo)
				tps := nth(2, hinfo)
				tgt := nth(2, f)
				_effok := xaValidateTdeclEffs([]any{tgt}, xaHdrEffparamsOnly(tps, nil))
				if (alEqual(alLen(tname), 0) || alEqual(alAt(tname, 0), 33)) {
					panic(alCat("Type error: invalid type alias name ", tname))
				} else if alTruthy(xaBuiltinTypeNameP(tname)) {
					panic(alCat("Type error: cannot redefine builtin type ", tname))
				} else if (!(xaSbHasP(tname, tamap) == nil)) {
					panic(alCat("Type error: duplicate type alias ", tname))
				} else if (!(xaSbHasP(tname, sdmap) == nil)) {
					panic(alCat("Type error: type alias ", alCat(tname, " conflicts with struct/data definition")))
				} else {
					return xaTaCollectAliases(
						alTail(forms),
						sdmap,
						xaAvlPut(tname, []any{ar, tps, tgt}, tamap),
						alCons(tname, order),
					)
				}
			}
		} else {
			return xaTaCollectAliases(alTail(forms), sdmap, tamap, order)
		}
	}
}

// Builds an identity substitution map for enclosing generic type parameters so they shadow top-level type aliases.
func xaTaTpsetSubmap(tps any, acc any) any {
	if (tps == nil) {
		return acc
	} else {
		return xaTaTpsetSubmap(alTail(tps), xaAvlPut(alHead(tps), alSym(alHead(tps)), acc))
	}
}

// Zips formal type-alias parameters with already-expanded argument types into a fresh capture-avoiding substitution map.
func xaTaBindSubmap(tps any, vals any, acc any) any {
	if ((tps == nil) || (vals == nil)) {
		return acc
	} else {
		return xaTaBindSubmap(alTail(tps), alTail(vals), xaAvlPut(alHead(tps), alHead(vals), acc))
	}
}

// Resolves one `!e` token of an alias body against the substitution map, returning the effect argument the
// instantiation bound to it, or the token unchanged when the alias does not parameterize it.
func xaTaSubEffTok(x any, submap any) any {
	if (symbolp(x) == nil) {
		return x
	} else {
		hit := xaAvlGet(stringDowncase(alStr(x)), submap)
		if (hit == nil) {
			return x
		} else {
			return alTail(hit)
		}
	}
}

// Substitutes effect arguments into every item of an `(!c1 !e ...)` effect list, splicing a list-valued
// argument in place and dropping `!pure` (the empty effect), which may not appear inside an effect list.
func xaTaSubEffList(xs any, submap any, acc any) any {
	if (pairp(xs) == nil) {
		return reverse(acc)
	} else {
		v := xaTaSubEffTok(alHead(xs), submap)
		if (v == nil) {
			return xaTaSubEffList(alTail(xs), submap, acc)
		} else if (symbolp(v) && alEqual(stringDowncase(alStr(v)), "!pure")) {
			return xaTaSubEffList(alTail(xs), submap, acc)
		} else if (pairp(v) && alTruthy(xaProperListP(v))) {
			return xaTaSubEffList(alTail(xs), submap, xaRevPrepend(v, acc))
		} else {
			return xaTaSubEffList(alTail(xs), submap, alCons(v, acc))
		}
	}
}

// Substitutes the instantiated effect arguments into the `eff` slot of a `(fn (A ...) R eff)` inside a type
// alias body, so `(type (Handler !e) (fn (i64) i64 !e))` expands to `(fn (i64) i64 !pure)` at `(Handler !pure)`
// and to `(fn (i64) i64 !io)` at `(Handler !io)`. Without it the alias leaves an out-of-scope `!e` behind,
// which both rejects legitimate parameters and silently casts an effectful callback to a pure one.
func xaTaSubEff(eff any, submap any) any {
	if (submap == nil) {
		return eff
	} else {
		r := func() any {
			if symbolp(eff) {
				return xaTaSubEffTok(eff, submap)
			} else if (pairp(eff) && alTruthy(xaProperListP(eff))) {
				l := xaTaSubEffList(eff, submap, nil)
				if (l == nil) {
					return alSym("!pure")
				} else {
					return l
				}
			} else {
				return eff
			}
		}()
		if alTruthy(xaFnEffSyntaxP(r)) {
			return r
		} else {
			panic("Type error: a type alias effect parameter needs an effect argument")
		}
	}
}

// Explicit-stack type-alias expander enforcing arity, capture-avoiding substitution (wrapping bare 0-arity
// struct/data names inside alias bodies as `(struct Name)`), cycle detection, and a work bound: `steps0` starts at
// minus the budget and every visited node (plus every alias application) counts one step until it passes 0.
func xaTaExpEval(texpr any, submap any, vis any, sdmap any, tamap any, kstk any, steps0 any) any {
	steps := (steps0 + 1)
	return xaTaExpEvalAt(texpr, submap, vis, sdmap, tamap, kstk, steps)
}

// Dispatch body of `xa-ta-exp-eval` for one node once its visit has been charged to `steps`.
func xaTaExpEvalAt(texpr any, submap any, vis any, sdmap any, tamap any, kstk any, steps any) any {
	if (steps > 0) {
		panic("Type error: type alias expansion limit exceeded")
	} else if symbolp(texpr) {
		low := stringDowncase(alStr(texpr))
		shit := xaAvlGet(low, submap)
		if (!(shit == nil)) {
			return xaTaExpCont(alTail(shit), sdmap, tamap, kstk, steps)
		} else {
			ent := xaSbGetVal(low, tamap)
			if (ent == nil) {
				arity := func() any { if alTruthy(vis) { return xaSbGetVal(low, sdmap) }; return nil }()
				if alEqual(arity, 0) {
					return xaTaExpCont([]any{alSym("struct"), texpr}, sdmap, tamap, kstk, steps)
				} else {
					return xaTaExpCont(texpr, sdmap, tamap, kstk, steps)
				}
			} else {
				ar := alHead(ent)
				tgt := nth(2, ent)
				if (ar > 0) {
					panic(alCat("Type error: Type alias ", alCat(low, alCat(" expects ", alCat(alStr(ar), func() any { if alEqual(ar, 1) { return " type argument, got 0" }; return " type arguments, got 0" }())))))
				} else if (!(xaSbHasP(low, vis) == nil)) {
					panic(alCat("Type error: cyclic type alias ", low))
				} else {
					return xaTaExpEval(tgt, nil, xaAvlPut(low, true, vis), sdmap, tamap, kstk, (steps + 1))
				}
			}
		}
	} else if (pairp(texpr) && alTruthy(xaProperListP(texpr)) && symbolp(alHead(texpr))) {
		hd := alHead(texpr)
		hs := stringDowncase(alStr(hd))
		args := alTail(texpr)
		if alEqual(hs, "struct") {
			return xaTaExpCont(texpr, sdmap, tamap, kstk, steps)
		} else if alEqual(hs, "fn") {
			alen := xaListLen(args)
			if ((alEqual(alen, 2) || alEqual(alen, 3)) && alTruthy(xaProperListP(alHead(args)))) {
				fps := alHead(args)
				fret := nth(1, args)
				haseff := alEqual(alen, 3)
				feff := func() any { if alEqual(alen, 3) { return xaTaSubEff(nth(2, args), submap) }; return nil }()
				if (fps == nil) {
					return xaTaExpEval(
						fret,
						submap,
						vis,
						sdmap,
						tamap,
						alCons([]any{2, hd, nil, haseff, feff}, kstk),
						steps,
					)
				} else {
					return xaTaExpEval(
						alHead(fps),
						submap,
						vis,
						sdmap,
						tamap,
						alCons([]any{1, hd, nil, alTail(fps), fret, submap, vis, haseff, feff}, kstk),
						steps,
					)
				}
			} else {
				return xaTaExpCont(texpr, sdmap, tamap, kstk, steps)
			}
		} else {
			ent := xaSbGetVal(hs, tamap)
			if alTruthy(ent) {
				ar := alHead(ent)
				tps := nth(1, ent)
				tgt := nth(2, ent)
				got := xaListLen(args)
				if (!(alEqual(ar, got))) {
					panic(alCat("Type error: Type alias ", alCat(hs, alCat(" expects ", alCat(alStr(ar), alCat(func() any { if alEqual(ar, 1) { return " type argument, got " }; return " type arguments, got " }(), alStr(got)))))))
				} else if (!(xaSbHasP(hs, vis) == nil)) {
					panic(alCat("Type error: cyclic type alias ", hs))
				} else if (args == nil) {
					return xaTaExpEval(tgt, nil, xaAvlPut(hs, true, vis), sdmap, tamap, kstk, (steps + 1))
				} else {
					return xaTaExpEval(
						alHead(args),
						submap,
						vis,
						sdmap,
						tamap,
						alCons([]any{3, hs, tps, tgt, nil, alTail(args), submap, vis}, kstk),
						(steps + 1),
					)
				}
			} else if (args == nil) {
				return xaTaExpCont(texpr, sdmap, tamap, kstk, steps)
			} else {
				return xaTaExpEval(
					alHead(args),
					submap,
					vis,
					sdmap,
					tamap,
					alCons([]any{0, hd, nil, alTail(args), submap, vis}, kstk),
					steps,
				)
			}
		}
	} else {
		return xaTaExpCont(texpr, sdmap, tamap, kstk, steps)
	}
}

// Continuation machine for `xa-ta-exp-eval` rebuilding expanded type constructors, `fn` signatures, and alias instantiations
// (a bottom `(4)` frame returns `(value . steps)` so callers can charge the work to a shared budget).
func xaTaExpCont(val any, sdmap any, tamap any, kstk any, steps any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alHead(fr)
		if alEqual(kind, 0) {
			ndone := alCons(val, nth(2, fr))
			todo := nth(3, fr)
			if (todo == nil) {
				return xaTaExpCont(alCons(nth(1, fr), reverse(ndone)), sdmap, tamap, rem, steps)
			} else {
				return xaTaExpEval(
					alHead(todo),
					nth(4, fr),
					nth(5, fr),
					sdmap,
					tamap,
					alCons([]any{0, nth(1, fr), ndone, alTail(todo), nth(4, fr), nth(5, fr)}, rem),
					steps,
				)
			}
		} else if alEqual(kind, 1) {
			ndone := alCons(val, nth(2, fr))
			todo := nth(3, fr)
			if (todo == nil) {
				return xaTaExpEval(
					nth(4, fr),
					nth(5, fr),
					nth(6, fr),
					sdmap,
					tamap,
					alCons([]any{2, nth(1, fr), reverse(ndone), nth(7, fr), nth(8, fr)}, rem),
					steps,
				)
			} else {
				return xaTaExpEval(
					alHead(todo),
					nth(5, fr),
					nth(6, fr),
					sdmap,
					tamap,
					alCons([]any{
						1,
						nth(1, fr),
						ndone,
						alTail(todo),
						nth(4, fr),
						nth(5, fr),
						nth(6, fr),
						nth(7, fr),
						nth(8, fr),
					}, rem),
					steps,
				)
			}
		} else if alEqual(kind, 2) {
			if alTruthy(nth(3, fr)) {
				return xaTaExpCont([]any{nth(1, fr), nth(2, fr), val, nth(4, fr)}, sdmap, tamap, rem, steps)
			} else {
				return xaTaExpCont([]any{nth(1, fr), nth(2, fr), val}, sdmap, tamap, rem, steps)
			}
		} else if alEqual(kind, 4) {
			return alCons(val, steps)
		} else {
			ndone := alCons(val, nth(4, fr))
			todo := nth(5, fr)
			if (todo == nil) {
				sub1 := xaTaBindSubmap(nth(2, fr), reverse(ndone), nil)
				return xaTaExpEval(
					nth(3, fr),
					sub1,
					xaAvlPut(nth(1, fr), true, nth(7, fr)),
					sdmap,
					tamap,
					rem,
					(steps + 1),
				)
			} else {
				return xaTaExpEval(
					alHead(todo),
					nth(6, fr),
					nth(7, fr),
					sdmap,
					tamap,
					alCons([]any{3, nth(1, fr), nth(2, fr), nth(3, fr), ndone, alTail(todo), nth(6, fr), nth(7, fr)}, rem),
					steps,
				)
			}
		}
	}
}

// Per-expansion type size/work cap (`tlim`): 2048 nodes in the Tier-1 sandbox (`nodelim` > 0), 100000 otherwise.
func xaTaTypeLim(nodelim any) any {
	if (nodelim > 0) {
		return 2048
	} else {
		return 100000
	}
}

// Total budget for eagerly expanding every declared alias (used or not): the sandbox node limit, else 1000000.
func xaTaTotalLim(nodelim any) any {
	if (nodelim > 0) {
		return nodelim
	} else {
		return 1000000
	}
}

// Rejects an expanded type whose tree size (shared alias arguments counted once per occurrence) exceeds `lim`
// nodes, so every later tree walk over it stays bounded; returns the node count otherwise.
func xaTaChkSize(etgt any, lim any) any {
	n := func() any { if pairp(etgt) { return xaMacCountNodesLim([]any{etgt}, 0, lim) }; return 1 }()
	if (n > lim) {
		panic("Type error: type alias expansion exceeds the type size budget")
	} else {
		return n
	}
}

// Expands all type aliases inside a single surface type expression under active type-parameter shadowing `submap`,
// bounding both the expansion work and the expanded tree size by `tlim`.
func xaTaRwType(texpr any, submap any, sdmap any, tamap any, tlim any) any {
	et := xaTaExpEval(texpr, submap, nil, sdmap, tamap, nil, (0 - tlim))
	_n := xaTaChkSize(et, tlim)
	return et
}

// Validates a fully expanded type-alias target expression against declared types and the alias's own `tpset`.
func xaTaCheckTarget(etgt any, declstbl any, tpset any) any {
	_v := xaNormTypeValidateLoop([]any{alCons(etgt, nil)}, declstbl, nil, tpset, nil)
	if symbolp(etgt) {
		s := stringDowncase(alStr(etgt))
		if ((alLen(s) > 0) && alEqual(alAt(s, 0), 33)) {
			return true
		} else if alTruthy(xaPrimTypeNameInP(s, declstbl, nil)) {
			if (alEqual(s, "values") ||
				alEqual(s, "struct") ||
				alEqual(s, "data") ||
				alEqual(s, "type") ||
				alEqual(s, "module") ||
				alEqual(s, "import") ||
				alEqual(s, "t") ||
				alEqual(s, "nil") ||
				alEqual(s, "_") ||
				alEqual(s, "?") ||
				alEqual(s, "tuple")) {
				panic(alCat("Type error: invalid type alias target ", s))
			} else {
				return true
			}
		} else if ((!(tpset == nil)) && (!(xaSbHasP(s, tpset) == nil))) {
			return true
		} else if (!(xaLookupTdeclInfo(s, declstbl, nil) == nil)) {
			return true
		} else {
			panic(alCat("Type error: unknown type ", s))
		}
	} else if pairp(etgt) {
		return true
	} else {
		panic(alCat("Type error: invalid type alias target ", alStr(etgt)))
	}
}

// Eagerly expands every declared alias body to catch unused cycles/arity/unknown-type errors and builds `__xa_type_meta`
// records. Expansion work plus expanded size of all aliases share one `budget` (each also capped by `tlim`), so even
// unused declarations (`(type (D1 a) (D0 (D0 a)))` chains) fail fast before any tree walk over their targets.
func xaTaValidateAll(order any, sdmap any, declstbl any, tamap any, strict any, tlim any, budget any, acc any) any {
	if (order == nil) {
		return reverse(acc)
	} else {
		nm := alHead(order)
		ent := xaSbGetVal(nm, tamap)
		ar := nth(0, ent)
		tps := nth(1, ent)
		tgt := nth(2, ent)
		tpset := xaStrListToAvl(tps, nil)
		sub0 := xaTaTpsetSubmap(tps, nil)
		vis0 := xaAvlPut(nm, true, nil)
		cap_2 := func() any { if (budget < tlim) { return budget }; return tlim }()
		r := xaTaExpEval(tgt, sub0, vis0, sdmap, tamap, []any{[]any{4}}, (0 - cap_2))
		etgt := alHead(r)
		used := (cap_2 + alTail(r))
		rest := (budget - used)
		n := xaTaChkSize(etgt, func() any { if (rest < tlim) { return rest }; return tlim }())
		_chk := func() any { if alTruthy(strict) { return xaTaCheckTarget(etgt, declstbl, tpset) }; return true }()
		return xaTaValidateAll(
			alTail(order),
			sdmap,
			declstbl,
			tamap,
			strict,
			tlim,
			(rest - n),
			alCons([]any{alSym("__xa_type_meta"), nm, ar, tps, etgt}, acc),
		)
	}
}

// Explicit-stack helper expanding alias types inside a list of expressions.
func xaTaRwExprList(xs any, submap any, sdmap any, tamap any, tlim any, kstk any) any {
	if (xs == nil) {
		return xaTaRwExprCont(nil, submap, sdmap, tamap, tlim, kstk)
	} else {
		return xaTaRwExprEval(alHead(xs), submap, sdmap, tamap, tlim, alCons([]any{0, nil, alTail(xs)}, kstk))
	}
}

// Explicit-stack helper expanding alias types inside `case`/`match`/`recv-match` clause bodies while keeping keys/patterns intact.
func xaTaRwExprClauses(cls any, isrecv any, submap any, sdmap any, tamap any, tlim any, kstk any) any {
	if (cls == nil) {
		return xaTaRwExprCont(nil, submap, sdmap, tamap, tlim, kstk)
	} else {
		cl0 := alHead(cls)
		if (pairp(cl0) == nil) {
			return xaTaRwExprClauses(alTail(cls), isrecv, submap, sdmap, tamap, tlim, kstk)
		} else if (alTruthy(isrecv) &&
			pairp(alHead(cl0)) &&
			symbolp(alHead(alHead(cl0))) &&
			alEqual(stringDowncase(alStr(alHead(alHead(cl0)))), ":after") &&
			pairp(alTail(alHead(cl0)))) {
			return xaTaRwExprEval(
				nth(1, alHead(cl0)),
				submap,
				sdmap,
				tamap,
				tlim,
				alCons([]any{5, nil, alTail(cls), alTail(cl0), isrecv}, kstk),
			)
		} else {
			return xaTaRwExprList(
				alTail(cl0),
				submap,
				sdmap,
				tamap,
				tlim,
				alCons([]any{4, nil, alTail(cls), alHead(cl0), isrecv}, kstk),
			)
		}
	}
}

// Rewrites a single `let`/`let*`/`par-let` binding LHS to expand any type alias in `((x T) init)`; a malformed typed
// binder keeps its extra elements or dotted tail so `xa-mac-rw-bnd-type-in` still rejects it.
func xaTaRwBndLhs(b any, submap any, sdmap any, tamap any, tlim any) any {
	if (pairp(b) && pairp(alHead(b)) && pairp(alTail(alHead(b)))) {
		return alCons(alHead(alHead(b)), alCons(xaTaRwType(nth(1, alHead(b)), submap, sdmap, tamap, tlim), alTail(alTail(alHead(b)))))
	} else if pairp(b) {
		return alHead(b)
	} else {
		return b
	}
}

// Tests whether a binding list holds only proper untyped `(name init)` pairs, which `xa-ta-rw-expr-eval` rebuilds
// unchanged (a typed `((x T) init)` binder or any other shape may be rewritten or rejected).
func xaTaRwBndsPlainP(bnds any) any {
	if (bnds == nil) {
		return true
	} else if (pairp(bnds) == nil) {
		return nil
	} else {
		b := alHead(bnds)
		if (pairp(b) &&
			pairp(alTail(b)) &&
			(alTail(alTail(b)) == nil) &&
			(!(pairp(alHead(b)) && pairp(alTail(alHead(b)))))) {
			return xaTaRwBndsPlainP(alTail(bnds))
		} else {
			return nil
		}
	}
}

// Compound-expression step of `xa-rw-need-loop` mode 1, dispatching on the head exactly as `xa-ta-rw-expr-eval` does
// (symbols are interned case-folded); every form that can carry a type (typed binders, `lambda`, `mv-let`, `bind`,
// `recv-match`) counts as needing the rewrite.
func xaTaRwNeedExpr(x any, kind any, rest any, stk any) any {
	hd := alHead(x)
	args := alTail(x)
	if (symbolp(hd) == nil) {
		return xaRwNeedLoop(0, x, xaRwNeedPush(kind, rest, stk), 1)
	} else {
		__xar_case_k := hd
		switch __xar_case_k {
		case alSym("quote"), alSym("quasiquote"):
			return xaRwNeedLoop(kind, rest, stk, 1)
		case alSym("let"), alSym("let*"):
			return xaTaRwNeedLet(args, kind, rest, stk)
		case alSym("par-let"):
			if (pairp(args) && alTruthy(xaModBndsPairListP(alHead(args)))) {
				return xaTaRwNeedLet(args, kind, rest, stk)
			} else {
				return xaRwNeedLoop(0, args, xaRwNeedPush(kind, rest, stk), 1)
			}
		case alSym("lambda"), alSym("mv-let"), alSym("bind"):
			if pairp(args) {
				return true
			} else {
				return xaRwNeedLoop(kind, rest, stk, 1)
			}
		case alSym("cond"):
			if (args == nil) {
				return xaRwNeedLoop(kind, rest, stk, 1)
			} else {
				return xaRwNeedLoop(2, args, xaRwNeedPush(kind, rest, stk), 1)
			}
		case alSym("case"), alSym("match"):
			if pairp(args) {
				return xaRwNeedLoop(4, args, xaRwNeedPush(kind, rest, stk), 1)
			} else {
				return xaRwNeedLoop(kind, rest, stk, 1)
			}
		case alSym("recv-match"):
			return true
		default:
			hn := alStr(hd)
			if alEqual(hn, "__xa_vec_lit") {
				return xaRwNeedLoop(kind, rest, stk, 1)
			} else if alEqual(hn, "__xa_setq") {
				if pairp(args) {
					return xaRwNeedLoop(0, alTail(args), xaRwNeedPush(kind, rest, stk), 1)
				} else {
					return xaRwNeedLoop(kind, rest, stk, 1)
				}
			} else {
				return xaRwNeedLoop(0, args, xaRwNeedPush(kind, rest, stk), 1)
			}
		}
	}
}

// `let`/`let*`/`par-let` step of `xa-ta-rw-need-expr`: plain bindings are scanned (initializers, then the body),
// anything else needs the rewrite.
func xaTaRwNeedLet(args any, kind any, rest any, stk any) any {
	if (pairp(args) && alTruthy(xaTaRwBndsPlainP(alHead(args)))) {
		return xaRwNeedLoop(1, alHead(args), xaRwNeedPush(0, alTail(args), xaRwNeedPush(kind, rest, stk)), 1)
	} else {
		return true
	}
}

// Explicit-stack expression walker expanding type aliases in typed `let`/`let*`/`par-let` bindings across function bodies.
func xaTaRwExprEval(expr any, submap any, sdmap any, tamap any, tlim any, kstk any) any {
	if (pairp(expr) == nil) {
		return xaTaRwExprCont(expr, submap, sdmap, tamap, tlim, kstk)
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		if (symbolp(hd) == nil) {
			return xaTaRwExprList(expr, submap, sdmap, tamap, tlim, kstk)
		} else {
			hn := stringDowncase(alStr(hd))
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit") || alEqual(hn, "quasiquote")) {
				return xaTaRwExprCont(expr, submap, sdmap, tamap, tlim, kstk)
			} else if (alEqual(hn, "let") ||
				alEqual(hn, "let*") ||
				(alEqual(hn, "par-let") && pairp(args) && alTruthy(xaModBndsPairListP(alHead(args))))) {
				bnds := alHead(args)
				body := alTail(args)
				if (bnds == nil) {
					return xaTaRwExprList(body, submap, sdmap, tamap, tlim, alCons([]any{1, []any{hd, nil}}, kstk))
				} else {
					b0 := alHead(bnds)
					nlhs := xaTaRwBndLhs(b0, submap, sdmap, tamap, tlim)
					return xaTaRwExprEval(
						nth(1, b0),
						submap,
						sdmap,
						tamap,
						tlim,
						alCons([]any{2, hd, nil, alTail(bnds), body, nlhs}, kstk),
					)
				}
			} else if alEqual(hn, "lambda") {
				if pairp(args) {
					lh := xaParseLambdaHdr(args)
					nps := xaTaRwParams(nth(0, lh), submap, sdmap, tamap, tlim, nil)
					pfx := func() any { if alTruthy(nth(2, lh)) { return []any{hd, nps, alSym("->"), xaTaRwType(nth(3, lh), submap, sdmap, tamap, tlim)} }; return []any{hd, nps} }()
					return xaTaRwExprList(nth(4, lh), submap, sdmap, tamap, tlim, alCons([]any{1, pfx}, kstk))
				} else {
					return xaTaRwExprCont(expr, submap, sdmap, tamap, tlim, kstk)
				}
			} else if (alEqual(hn, "mv-let") || alEqual(hn, "bind")) {
				if pairp(args) {
					nps := xaTaRwParams(alHead(args), submap, sdmap, tamap, tlim, nil)
					return xaTaRwExprList(alTail(args), submap, sdmap, tamap, tlim, alCons([]any{1, []any{hd, nps}}, kstk))
				} else {
					return xaTaRwExprCont(expr, submap, sdmap, tamap, tlim, kstk)
				}
			} else if alEqual(hn, "__xa_setq") {
				if pairp(args) {
					return xaTaRwExprList(
						alTail(args),
						submap,
						sdmap,
						tamap,
						tlim,
						alCons([]any{1, []any{hd, alHead(args)}}, kstk),
					)
				} else {
					return xaTaRwExprCont(expr, submap, sdmap, tamap, tlim, kstk)
				}
			} else if alEqual(hn, "cond") {
				if (args == nil) {
					return xaTaRwExprCont(expr, submap, sdmap, tamap, tlim, kstk)
				} else {
					return xaTaRwExprList(
						alHead(args),
						submap,
						sdmap,
						tamap,
						tlim,
						alCons([]any{3, nil, alTail(args)}, alCons([]any{1, []any{hd}}, kstk)),
					)
				}
			} else if (alEqual(hn, "case") || alEqual(hn, "match")) {
				if pairp(args) {
					return xaTaRwExprEval(
						alHead(args),
						submap,
						sdmap,
						tamap,
						tlim,
						alCons([]any{6, hd, alTail(args)}, kstk),
					)
				} else {
					return xaTaRwExprCont(expr, submap, sdmap, tamap, tlim, kstk)
				}
			} else if alEqual(hn, "recv-match") {
				return xaTaRwExprClauses(args, true, submap, sdmap, tamap, tlim, alCons([]any{1, []any{hd}}, kstk))
			} else {
				return xaTaRwExprList(args, submap, sdmap, tamap, tlim, alCons([]any{1, []any{hd}}, kstk))
			}
		}
	}
}

// Continuation machine for `xa-ta-rw-expr-eval` reconstructing rewritten expression trees.
func xaTaRwExprCont(val any, submap any, sdmap any, tamap any, tlim any, kstk any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alHead(fr)
		if alEqual(kind, 0) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaTaRwExprCont(reverse(ndone), submap, sdmap, tamap, tlim, rem)
			} else {
				return xaTaRwExprEval(
					alHead(todo),
					submap,
					sdmap,
					tamap,
					tlim,
					alCons([]any{0, ndone, alTail(todo)}, rem),
				)
			}
		} else if alEqual(kind, 1) {
			return xaTaRwExprCont(xaAppendFast(nth(1, fr), val), submap, sdmap, tamap, tlim, rem)
		} else if alEqual(kind, 2) {
			hd := nth(1, fr)
			ndone := alCons([]any{nth(5, fr), val}, nth(2, fr))
			btodo := nth(3, fr)
			body := nth(4, fr)
			if (btodo == nil) {
				return xaTaRwExprList(
					body,
					submap,
					sdmap,
					tamap,
					tlim,
					alCons([]any{1, []any{hd, reverse(ndone)}}, rem),
				)
			} else {
				bn := alHead(btodo)
				nlhs := xaTaRwBndLhs(bn, submap, sdmap, tamap, tlim)
				return xaTaRwExprEval(
					nth(1, bn),
					submap,
					sdmap,
					tamap,
					tlim,
					alCons([]any{2, hd, ndone, alTail(btodo), body, nlhs}, rem),
				)
			}
		} else if alEqual(kind, 3) {
			ndone := alCons(val, nth(1, fr))
			todo := nth(2, fr)
			if (todo == nil) {
				return xaTaRwExprCont(reverse(ndone), submap, sdmap, tamap, tlim, rem)
			} else {
				return xaTaRwExprList(
					alHead(todo),
					submap,
					sdmap,
					tamap,
					tlim,
					alCons([]any{3, ndone, alTail(todo)}, rem),
				)
			}
		} else if alEqual(kind, 4) {
			ndone := alCons(alCons(nth(3, fr), val), nth(1, fr))
			todo := nth(2, fr)
			isrecv := nth(4, fr)
			if (todo == nil) {
				return xaTaRwExprCont(reverse(ndone), submap, sdmap, tamap, tlim, rem)
			} else {
				nxt := alHead(todo)
				if (alTruthy(isrecv) &&
					pairp(alHead(nxt)) &&
					symbolp(alHead(alHead(nxt))) &&
					alEqual(stringDowncase(alStr(alHead(alHead(nxt)))), ":after") &&
					pairp(alTail(alHead(nxt)))) {
					return xaTaRwExprEval(
						nth(1, alHead(nxt)),
						submap,
						sdmap,
						tamap,
						tlim,
						alCons([]any{5, ndone, alTail(todo), alTail(nxt), isrecv}, rem),
					)
				} else {
					return xaTaRwExprList(
						alTail(nxt),
						submap,
						sdmap,
						tamap,
						tlim,
						alCons([]any{4, ndone, alTail(todo), alHead(nxt), isrecv}, rem),
					)
				}
			}
		} else if alEqual(kind, 5) {
			return xaTaRwExprList(
				nth(3, fr),
				submap,
				sdmap,
				tamap,
				tlim,
				alCons([]any{4, nth(1, fr), nth(2, fr), []any{alSym(":after"), val}, nth(4, fr)}, rem),
			)
		} else {
			return xaTaRwExprClauses(
				nth(2, fr),
				nil,
				submap,
				sdmap,
				tamap,
				tlim,
				alCons([]any{1, []any{nth(1, fr), val}}, rem),
			)
		}
	}
}

// Expands type aliases across a function's formal parameter types and any inline refinement predicates; any other
// shape (extra elements, a dotted entry, a bare-symbol or dotted list tail) is kept verbatim for the later checks.
func xaTaRwParams(ps any, submap any, sdmap any, tamap any, tlim any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else if (!pairp(ps)) {
		return xaRevPrepend(acc, ps)
	} else {
		p := alHead(ps)
		if (pairp(p) && pairp(alTail(p))) {
			nt := xaTaRwType(nth(1, p), submap, sdmap, tamap, tlim)
			tl := alTail(alTail(p))
			return xaTaRwParams(
				alTail(ps),
				submap,
				sdmap,
				tamap,
				tlim,
				alCons(func() any { if pairp(tl) { return alCons(alHead(p), alCons(nt, alCons(xaTaRwExprEval(alHead(tl), submap, sdmap, tamap, tlim, nil), alTail(tl)))) }; return alCons(alHead(p), alCons(nt, tl)) }(), acc),
			)
		} else {
			return xaTaRwParams(alTail(ps), submap, sdmap, tamap, tlim, alCons(p, acc))
		}
	}
}

// Expands type aliases in a `->` return annotation, separating `(Type (pred result ...))` refinements from parameterized types.
func xaTaRwRet(rawret any, submap any, sdmap any, tamap any, tlim any) any {
	if (pairp(rawret) &&
		alTruthy(xaProperListP(rawret)) &&
		pairp(alTail(rawret)) &&
		(alTail(alTail(rawret)) == nil) &&
		pairp(nth(1, rawret))) {
		t0 := alHead(rawret)
		p0 := nth(1, rawret)
		resIsTp := ((!(submap == nil)) && (!(xaSbHasP("result", submap) == nil)))
		mentRes := alAnd((resIsTp == nil), func() any { return xaRetMentionsResultP(p0) })
		if symbolp(t0) {
			ts := stringDowncase(alStr(t0))
			if (alEqual(ts, "values") ||
				alEqual(ts, "fn") ||
				alEqual(ts, "struct") ||
				alEqual(ts, "?") ||
				alEqual(ts, "tuple")) {
				return xaTaRwType(rawret, submap, sdmap, tamap, tlim)
			} else if (!(xaAvlGet(ts, tamap) == nil)) {
				ar := nth(0, alTail(xaAvlGet(ts, tamap)))
				if (alEqual(ar, 1) && (mentRes == nil)) {
					return xaTaRwType(rawret, submap, sdmap, tamap, tlim)
				} else {
					return []any{
						xaTaRwType(t0, submap, sdmap, tamap, tlim),
						xaTaRwExprEval(p0, submap, sdmap, tamap, tlim, nil),
					}
				}
			} else if (!(xaAvlGet(ts, sdmap) == nil)) {
				ar := alTail(xaAvlGet(ts, sdmap))
				if (alEqual(ar, 1) && (mentRes == nil)) {
					return xaTaRwType(rawret, submap, sdmap, tamap, tlim)
				} else {
					return []any{
						xaTaRwType(t0, submap, sdmap, tamap, tlim),
						xaTaRwExprEval(p0, submap, sdmap, tamap, tlim, nil),
					}
				}
			} else if (alEqual(ts, "list") ||
				alEqual(ts, "vec") ||
				alEqual(ts, "pvec") ||
				alEqual(ts, "!vec") ||
				alEqual(ts, "future") ||
				alEqual(ts, "pid")) {
				if (alTruthy(mentRes) || alTruthy(xaRetPredHeadCtxP(p0, []any{alSym("ta"), sdmap, tamap}))) {
					return []any{
						xaTaRwType(t0, submap, sdmap, tamap, tlim),
						xaTaRwExprEval(p0, submap, sdmap, tamap, tlim, nil),
					}
				} else {
					return xaTaRwType(rawret, submap, sdmap, tamap, tlim)
				}
			} else {
				return []any{
					xaTaRwType(t0, submap, sdmap, tamap, tlim),
					xaTaRwExprEval(p0, submap, sdmap, tamap, tlim, nil),
				}
			}
		} else {
			return []any{
				xaTaRwType(t0, submap, sdmap, tamap, tlim),
				xaTaRwExprEval(p0, submap, sdmap, tamap, tlim, nil),
			}
		}
	} else {
		return xaTaRwType(rawret, submap, sdmap, tamap, tlim)
	}
}

// Expands type aliases across `struct`/`defstruct` or ADT variant field type annotations, keeping extra spec elements and
// an improper tail verbatim so `xa-mac-validate-fields` still rejects them after this pass.
func xaTaRwStructFields(fields any, submap any, sdmap any, tamap any, tlim any, acc any) any {
	if (fields == nil) {
		return reverse(acc)
	} else if (!pairp(fields)) {
		return xaRevPrepend(acc, fields)
	} else {
		sp := alHead(fields)
		if (pairp(sp) && pairp(alTail(sp))) {
			return xaTaRwStructFields(
				alTail(fields),
				submap,
				sdmap,
				tamap,
				tlim,
				alCons(alCons(alHead(sp), alCons(xaTaRwType(nth(1, sp), submap, sdmap, tamap, tlim), alTail(alTail(sp)))), acc),
			)
		} else {
			return xaTaRwStructFields(alTail(fields), submap, sdmap, tamap, tlim, alCons(sp, acc))
		}
	}
}

// Expands type aliases across all variant field lists of a `data` declaration (an improper variant tail is kept).
func xaTaRwDataVars(vars any, submap any, sdmap any, tamap any, tlim any, acc any) any {
	if (vars == nil) {
		return reverse(acc)
	} else if (!pairp(vars)) {
		return xaRevPrepend(acc, vars)
	} else {
		v := alHead(vars)
		if pairp(v) {
			return xaTaRwDataVars(
				alTail(vars),
				submap,
				sdmap,
				tamap,
				tlim,
				alCons(alCons(alHead(v), xaTaRwStructFields(alTail(v), submap, sdmap, tamap, tlim, nil)), acc),
			)
		} else {
			return xaTaRwDataVars(alTail(vars), submap, sdmap, tamap, tlim, alCons(v, acc))
		}
	}
}

// Populates a temporary `__typ_decl:` lookup table from struct/data/alias maps for single-field struct parsing.
func xaTaPutDecls(ks any, src any, ista any, stbl any) any {
	if (ks == nil) {
		return stbl
	} else {
		k := alHead(ks)
		v := alTail(xaAvlGet(k, src))
		ar := func() any { if alTruthy(ista) { return nth(0, v) }; return v }()
		return xaTaPutDecls(
			alTail(ks),
			src,
			ista,
			xaAvlPut(alCat("__typ_decl:", k), []any{true, ar, nil}, stbl),
		)
	}
}

// Top-level type-alias expansion driver: strips `(type ...)` forms and expands aliases in all type positions.
func xaTaRwTopLoop(forms any, sdmap any, declstbl any, tamap any, tlim any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		if (pairp(f) && symbolp(alHead(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if alEqual(hn, "type") {
				return xaTaRwTopLoop(alTail(forms), sdmap, declstbl, tamap, tlim, acc)
			} else if (alEqual(hn, "export") ||
				alEqual(hn, "extern-c") ||
				alEqual(hn, "export-c") ||
				alEqual(hn, "__xa_mod_priv_meta") ||
				alEqual(hn, "__xa_struct_meta") ||
				alEqual(hn, "__xa_data_meta") ||
				alEqual(hn, "__xa_type_meta")) {
				return xaTaRwTopLoop(alTail(forms), sdmap, declstbl, tamap, tlim, alCons(f, acc))
			} else if alEqual(hn, "__xa_mod_top") {
				ni := xaTaRwExprEval(nth(2, f), nil, sdmap, tamap, tlim, nil)
				return xaTaRwTopLoop(
					alTail(forms),
					sdmap,
					declstbl,
					tamap,
					tlim,
					alCons([]any{alSym("__xa_mod_top"), nth(1, f), ni}, acc),
				)
			} else if (alEqual(hn, "struct") || alEqual(hn, "defstruct")) {
				hdr := nth(1, f)
				hinfo := xaParseTypeHdr(hdr, "Struct error")
				tps := nth(2, hinfo)
				tpset := xaStrListToAvl(tps, nil)
				sub0 := xaTaTpsetSubmap(tps, nil)
				fields := xaMacStructFieldsInWith(f, declstbl, tpset)
				nfields := xaTaRwStructFields(fields, sub0, sdmap, tamap, tlim, nil)
				return xaTaRwTopLoop(
					alTail(forms),
					sdmap,
					declstbl,
					tamap,
					tlim,
					alCons(alCons(alHead(f), alCons(hdr, nfields)), acc),
				)
			} else if alEqual(hn, "data") {
				hdr := nth(1, f)
				hinfo := xaParseTypeHdr(hdr, "Data error")
				sub0 := xaTaTpsetSubmap(nth(2, hinfo), nil)
				nvs := xaTaRwDataVars(alTail(alTail(f)), sub0, sdmap, tamap, tlim, nil)
				return xaTaRwTopLoop(
					alTail(forms),
					sdmap,
					declstbl,
					tamap,
					tlim,
					alCons(alCons(alHead(f), alCons(hdr, nvs)), acc),
				)
			} else if (alEqual(hn, "def") ||
				alEqual(hn, "def-") ||
				alEqual(hn, "defun") ||
				alEqual(hn, "defun-local")) {
				hdr := nth(1, f)
				tps := func() any { if pairp(hdr) { return nth(2, xaParseFnHdr(hdr, "Function error")) }; return nil }()
				sub0 := xaTaTpsetSubmap(tps, nil)
				nps := xaTaRwParams(nth(2, f), sub0, sdmap, tamap, tlim, nil)
				sig := xaSplitDefunSig(alTail(alTail(alTail(f))))
				hasret := nth(0, sig)
				nret := func() any { if alTruthy(hasret) { return xaTaRwRet(nth(1, sig), sub0, sdmap, tamap, tlim) }; return nil }()
				hascap := nth(2, sig)
				rawcap := nth(3, sig)
				body := nth(4, sig)
				nbody := func() any { if alTruthy(xaRwNeedLoop(0, body, nil, 1)) { return xaTaRwExprList(body, sub0, sdmap, tamap, tlim, nil) }; return body }()
				withcap := func() any { if alTruthy(hascap) { return alCons(rawcap, nbody) }; return nbody }()
				nrest := func() any { if alTruthy(hasret) { return alCons(alSym("->"), alCons(nret, withcap)) }; return withcap }()
				return xaTaRwTopLoop(
					alTail(forms),
					sdmap,
					declstbl,
					tamap,
					tlim,
					alCons(alCons(alHead(f), alCons(hdr, alCons(nps, nrest))), acc),
				)
			} else {
				return xaTaRwTopLoop(
					alTail(forms),
					sdmap,
					declstbl,
					tamap,
					tlim,
					alCons(xaTaRwExprEval(f, nil, sdmap, tamap, tlim, nil), acc),
				)
			}
		} else {
			return xaTaRwTopLoop(alTail(forms), sdmap, declstbl, tamap, tlim, alCons(f, acc))
		}
	}
}

// Expands all local and XIF-seeded type aliases across `forms` before struct/data collection and macro expansion.
func xaExpandTypeAliasesIf(forms any, ifm any) any {
	return xaExpandTypeAliasesLim(forms, ifm, 0)
}

// Alias expansion under the size/work budgets selected by `nodelim` (> 0 in the Tier-1 sandbox, 0 for trusted builds).
func xaExpandTypeAliasesLim(forms any, ifm any, nodelim any) any {
	if (xaTaHasAliasP(forms, ifm) == nil) {
		return forms
	} else {
		sdmap := xaTaCollectSdLoop(ifm, xaTaCollectSdLoop(forms, nil))
		ta0 := xaTaSeedMetas(ifm, sdmap, nil)
		col := xaTaCollectAliases(forms, sdmap, ta0, nil)
		tamap := alHead(col)
		order := alTail(col)
		tlim := xaTaTypeLim(nodelim)
		dst0 := xaTaPutDecls(xaAvlKeysStk([]any{sdmap}, nil), sdmap, nil, nil)
		dst1 := xaTaPutDecls(xaAvlKeysStk([]any{tamap}, nil), tamap, true, dst0)
		tmetas := xaTaValidateAll(order, sdmap, dst0, tamap, true, tlim, xaTaTotalLim(nodelim), nil)
		return xaAppendFast(tmetas, xaTaRwTopLoop(forms, sdmap, dst1, tamap, tlim, nil))
	}
}

// The unit's own `(type ...)` aliases as validated `__xa_type_meta` records (expanded through sibling metas `ifm`),
// or nil, without rewriting the forms: sibling signature stubs that name a caller-defined alias expand with them.
func xaTaOwnMetas(forms any, ifm any) any {
	if (xaTaHasAliasP(forms, nil) == nil) {
		return nil
	} else {
		sdmap := xaTaCollectSdLoop(ifm, xaTaCollectSdLoop(forms, nil))
		col := xaTaCollectAliases(forms, sdmap, xaTaSeedMetas(ifm, sdmap, nil), nil)
		tamap := alHead(col)
		dst0 := xaTaPutDecls(xaAvlKeysStk([]any{sdmap}, nil), sdmap, nil, nil)
		return xaTaValidateAll(alTail(col), sdmap, dst0, tamap, nil, xaTaTypeLim(0), xaTaTotalLim(0), nil)
	}
}

// `xa-ta-xif-expand-if` seeded with sibling XIF metas `ifm` (interface phase 2): foreign aliases and struct/data names
// take part in expansion and single-field struct parsing, while only the unit's own aliases are returned as metas.
func xaTaXifExpandIf(forms any, ifm any) any {
	if (xaTaHasAliasP(forms, ifm) == nil) {
		return alCons(forms, nil)
	} else {
		sdmap := xaTaCollectSdLoop(ifm, xaTaCollectSdLoop(forms, nil))
		col := xaTaCollectAliases(forms, sdmap, xaTaSeedMetas(ifm, sdmap, nil), nil)
		tamap := alHead(col)
		order := alTail(col)
		tlim := xaTaTypeLim(0)
		dst0 := xaTaPutDecls(xaAvlKeysStk([]any{sdmap}, nil), sdmap, nil, nil)
		dst1 := xaTaPutDecls(xaAvlKeysStk([]any{tamap}, nil), tamap, true, dst0)
		tmetas := xaTaValidateAll(order, sdmap, dst0, tamap, nil, tlim, xaTaTotalLim(0), nil)
		return alCons(xaTaRwTopLoop(forms, sdmap, dst1, tamap, tlim, nil), tmetas)
	}
}

// Collects structs/ADTs, expands all top-level sugar/match/struct forms under an optional node budget, and
// enforces privacy.
func xaExpandMacrosBody(forms0 any, nodelim any) any {
	_pre := xaModChkPrivsPre(forms0)
	need := xaTrNeedsP(forms0)
	pa := func() any { if alTruthy(need) { return xaTrPassA(forms0, nil) }; return nil }()
	forms := xaExpandTypeAliasesLim(
		func() any { if alTruthy(need) { return alHead(pa) }; return forms0 }(),
		nil,
		nodelim,
	)
	stbl0 := xaMacCollectStructs(forms, nil)
	stbl := func() any { if (nodelim > 0) { return xaAvlPut("__sbx_nodelim", nodelim, stbl0) }; return stbl0 }()
	res0 := xaMacExpandTopLoop(forms, stbl, alCons(1, alCons(alSym("lazy"), forms)), nil)
	res := func() any { if alTruthy(need) { return xaTrPassB(res0, alTail(pa)) }; return res0 }()
	_chk := func() any { if (nodelim > 0) { return xaMacSbxChk(res, stbl) }; return true }()
	return xaModEnforcePrivsOpts(res, nil)
}

// Bounded macro-expansion entry point that skips the pass only when `xa-mac-top-needs-p` finds no expandable forms
// and `xa-tr-needs-p` finds neither trait syntax nor a binder taking the reserved `__xat_` namespace: a unit of
// plain `defun` / `defun-local` / `extern-c` forms still reaches Pass A's reserved-name check, so it can never
// define an impl helper or specialization name another unit links against.
func xaExpandMacrosLim(forms any, nodelim any) any {
	if ((xaMacTopNeedsP(forms) == nil) && (xaTrNeedsP(forms) == nil)) {
		return forms
	} else {
		return xaExpandMacrosBody(forms, nodelim)
	}
}

// Unbounded macro-expansion entry point used by whole-program AOT and JIT compilation.
func xaExpandMacros(forms any) any {
	return xaExpandMacrosLim(forms, 0)
}

// Returns the module's AIR quote-label table (metadata slot 22): `vec` data label -> list of `(payload . quote-id)`.
func xaCmodXcmqlbls(item any) any {
	return alAt(alTail(alTail(alTail(item))), 22)
}

// Finds the quote id recorded for the data entry whose payload object is `payload` (identity, not contents).
func xaCmodQlblFind(ents any, payload any) any {
	if (ents == nil) {
		return nil
	} else if alEq(alHead(alHead(ents)), payload) {
		return alTail(alHead(ents))
	} else {
		return xaCmodQlblFind(alTail(ents), payload)
	}
}

// Quote id already registered for `vec` data label `lbl` with this payload, or nil; matching the payload object too
// keeps two data namespaces that reuse one label name inside a module apart.
func xaCmodQuoteLblGet(lbl any, payload any, mod any) any {
	tbl := xaCmodXcmqlbls(mod)
	if (tbl == nil) {
		return nil
	} else {
		return xaCmodQlblFind(xaSbGetVal(alStr(lbl), tbl), payload)
	}
}

// Registers normalized datum `qval` of `vec` data label `lbl` once per module, returning `(quote-id . mod)`: inlined
// copies, the out-of-line copy and other functions' references to the label share one `xq_` object, so `eq` holds.
func xaCmodAddQuoteLbl(lbl any, payload any, qval any, mod any) any {
	hit := xaCmodQuoteLblGet(lbl, payload, mod)
	if (!(hit == nil)) {
		return alCons(hit, mod)
	} else {
		key := alStr(lbl)
		pr := xaCmodAddQuote(qval, mod)
		mod2 := alTail(pr)
		v := alTail(alTail(alTail(mod2)))
		tbl := alAt(v, 22)
		return alCons(alHead(pr), xaCmodWithV(
			mod2,
			alPut(v, 22, xaSbPut(key, alCons(alCons(payload, alHead(pr)), xaSbGetVal(key, tbl)), tbl)),
		))
	}
}

// Pre-registers the quote of one `vec` data entry (both backends normalize data identically); other kinds and labels
// already registered leave `mod` unchanged.
func xaCmodPreregQuote(lbl any, kind any, payload any, mod any) any {
	if (alEqual(kind, "vec") && (xaCmodQuoteLblGet(lbl, payload, mod) == nil)) {
		return alTail(xaCmodAddQuoteLbl(lbl, payload, xaBeX64NormQval(payload), mod))
	} else {
		return mod
	}
}

// `xa-cmod-prereg-quote` for one AIR module data item `(label kind payload)`, run on the parent module before
// parallel codegen workers fork so every worker resolves the label to the parent's single quote.
func xaCmodPreregQuoteItem(it any, mod any) any {
	return xaCmodPreregQuote(nth(0, it), alStr(nth(1, it)), nth(2, it), mod)
}

// Pre-registers the `vec` entries among labels `ks` of `data-map` (label -> `(kind payload)`) in list order.
func xaCmodPreregQuoteKeys(ks any, dataMap any, mod any) any {
	if (ks == nil) {
		return mod
	} else {
		e := alGet(dataMap, alHead(ks))
		return xaCmodPreregQuoteKeys(
			alTail(ks),
			dataMap,
			func() any { if pairp(e) { return xaCmodPreregQuote(alHead(ks), alStr(nth(0, e)), nth(1, e), mod) }; return mod }(),
		)
	}
}

// Data-map form of `xa-cmod-prereg-quote-item` (canonical `map-keys` order) for parallel codegen paths whose caller
// holds no module data list.
func xaCmodPreregQuoteDm(dataMap any, mod any) any {
	if (dataMap == nil) {
		return mod
	} else {
		return xaCmodPreregQuoteKeys(mapKeys(dataMap), dataMap, mod)
	}
}

