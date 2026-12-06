// [Alien pure view (go) | 1114 fns, 0 structs | 123 effectful]
// effects: sys-exec=2, xa-jit-call=3, io=5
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
func alDiv(a, b int64) int64 { q := a / b; if a%b != 0 && (a < 0) != (b < 0) { return q - 1 }; return q } // floored
func alMod(a, b int64) int64 { m := a % b; if m != 0 && (m < 0) != (b < 0) { return m + b }; return m } // floored
func alWrap(x int64) int64 { return (x << 3) >> 3 } // 61-bit fixnum wrap
func alShl(a, b int64) int64 { return int64(uint64(a) << (uint(b) & 63)) }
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
func alApply(fn any, args any) any { _ = args; return fn }

// List of strings used across compiler-driver symbol, export, and path tables.
type XaCompStrList = []string

// Pair of strings used for compiler-driver name/label mappings.
type XaCompStrPair = struct{ Head string; Tail string }

// Map from string labels or symbols to 64-bit offsets or indices.
type XaCompU64Map = map[string]int64

// Generic association list mapping keys of type `k` to values of type `v`.
type XaCompAlist[K any, V any] = []struct{ Head K; Tail V }

// String-keyed association list alias for compiler-driver tables.
type XaCompStrAlist[V any] = []struct{ Head string; Tail V }

// Fixnum-keyed association list alias for compiler-driver tables.
type XaCompFxAlist[V any] = []struct{ Head int64; Tail V }

// Checked unary predicate function type used by compiler-driver filters.
type XaCompPred[A any] = func(A) bool

// Escape a string for embedding in a JSON literal (delegating to `xa-std-jx-loop`).
func xaJsonEscStr(s any) any {
	return xaStdJxLoop(s, 0, alLen(s), nil)
}

// Generate synthetic `__xa_tr_pN` parameter names so `--trace` instrumentation never collides with user parameter names.
func xaTraceFreshParams(params any, idx any, acc any) any {
	if (params == nil) {
		return reverse(acc)
	} else {
		return xaTraceFreshParams(
			alTail(params),
			(idx + 1),
			alCons(alSym(alCat("__xa_tr_p", alStr(idx))), acc),
		)
	}
}

// Build `((orig-param __xa_tr_pN) ...)` `let` bindings restoring user parameter names inside a traced wrapper body.
func xaTraceParamBnds(params any, tparams any, acc any) any {
	if (params == nil) {
		return reverse(acc)
	} else {
		return xaTraceParamBnds(
			alTail(params),
			alTail(tparams),
			alCons([]any{alHead(params), alHead(tparams)}, acc),
		)
	}
}

// Reuse AIR's return-arity analysis on the uninstrumented functions. A
// dynamic tail call reserves all result slots so its caller can still bind
// any of the values, including the nils supplied for unavailable slots.
func xaTraceRetcntDefs(names any, funs any, declarations any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		name := alHead(names)
		fn := xaSbGetVal(name, funs)
		body := nth(3, fn)
		externP := (body == nil)
		params := xaParamNamesList(nth(2, fn), nil)
		scalarP := alEqual(xaSbGetVal(name, declarations), 1)
		arity := func() any { if (alTruthy(externP) && (!alTruthy(scalarP))) { return -1 }; return 1 }()
		item := []any{
			name,
			nil,
			arity,
			0,
			body,
			nil,
			nil,
			nil,
			alOr(externP, func() any { return scalarP }),
			params,
		}
		return xaTraceRetcntDefs(alTail(names), funs, declarations, alCons(item, acc))
	}
}

// Run AIR's return-arity fixed-point analysis across the module so `--trace` wrappers preserve multi-value returns.
func xaTraceRetcounts(mod any) any {
	funs := xaCmodXcmfuns(mod)
	declarations := xaNthSafe(5, xaCmodCflags(mod))
	defs := xaTraceRetcntDefs(
		func() any { if (funs == nil) { return nil }; return mapKeys(funs) }(),
		funs,
		declarations,
		nil,
	)
	seed := xaAirLFnsigsToRetmapDefs(defs, map[any]any{})
	return xaAirLRetcntFpLoop(defs, seed, alWrap((xaListLen(defs) + 2)))
}

// Test whether a compiler runtime flag consumes the following argv element as its value.
func xaCliValFlagP(a any) any {
	return xaStrIn(
		a,
		"--call",
		"--args",
		"--arg",
		"--int-arg",
		"--file-arg",
		"--file-arg2",
		"--aln-file-arg",
		"--aln-manifest",
		"--out",
		"--out-elf",
		"--out-elf-hex",
		"--out-elf-raw",
		"--jit-aln",
		"--gc-size",
		"--gc-thresh",
		"-s",
		"--bench",
		"--repl-init",
		"--repl-step",
		"--repl-reply",
		"--turn-sep",
		"--script-file",
	)
}

// Scan an argv tail (excluding `argv[0]`) before `--` for `--no-typecheck`, skipping values of value-taking flags.
func xaCliNoTypecheckLoop(argv any) any {
	if (pairp(argv) == nil) {
		return nil
	} else {
		a := alHead(argv)
		if alEqual(a, "--") {
			return nil
		} else if alEqual(a, "--no-typecheck") {
			return true
		} else if alTruthy(xaCliValFlagP(a)) {
			rest := alTail(argv)
			if pairp(rest) {
				return xaCliNoTypecheckLoop(alTail(rest))
			} else {
				return nil
			}
		} else {
			return xaCliNoTypecheckLoop(alTail(argv))
		}
	}
}

// Check the live compiler process argv (skipping `argv[0]`) for `--no-typecheck` directly (safe inside sandbox compile mode 1).
// !caps: !io
func xaCliNoTypecheckDirectP() any {
	av := sysArgv()
	if pairp(av) {
		return xaCliNoTypecheckLoop(alTail(av))
	} else {
		return nil
	}
}

// Check the compiler process argv (skipping `argv[0]`) for `--no-typecheck`, falling back to `nil` under Stage-0 VM where `sys-argv` is absent.
// !caps: (!io !try)
func xaCliNoTypecheckP() any {
	r := xaTry(
		func() any {
			return sysArgv()
		},
	)
	if (alEq(alVecRef(r, 0), alSym("ok")) && pairp(alVecRef(r, 1))) {
		return xaCliNoTypecheckLoop(alTail(alVecRef(r, 1)))
	} else {
		return nil
	}
}

// Scan an argv tail (excluding `argv[0]`) before `--` for `--strict-types`, skipping values of value-taking flags.
func xaCliStrictTypesLoop(argv any) any {
	if (pairp(argv) == nil) {
		return nil
	} else {
		a := alHead(argv)
		if alEqual(a, "--") {
			return nil
		} else if alEqual(a, "--strict-types") {
			return true
		} else if alTruthy(xaCliValFlagP(a)) {
			rest := alTail(argv)
			if pairp(rest) {
				return xaCliStrictTypesLoop(alTail(rest))
			} else {
				return nil
			}
		} else {
			return xaCliStrictTypesLoop(alTail(argv))
		}
	}
}

// Check the live compiler process argv (skipping `argv[0]`) for `--strict-types` directly (safe inside sandbox compile mode 1).
// !caps: !io
func xaCliStrictTypesDirectP() any {
	av := sysArgv()
	if pairp(av) {
		return xaCliStrictTypesLoop(alTail(av))
	} else {
		return nil
	}
}

// Check the compiler process argv (skipping `argv[0]`) for `--strict-types`, falling back to `nil` under Stage-0 VM where `sys-argv` is absent.
// !caps: (!io !try)
func xaCliStrictTypesP() any {
	r := xaTry(
		func() any {
			return sysArgv()
		},
	)
	if (alEq(alVecRef(r, 0), alSym("ok")) && pairp(alVecRef(r, 1))) {
		return xaCliStrictTypesLoop(alTail(alVecRef(r, 1)))
	} else {
		return nil
	}
}

// Return `cflags` with slot 6 (`no-tc`) and slot 8 (`strict-tc`) set, preserving slots 0..5, slot 7 (`pend`), and slot 9 (`mt-opts`).
func xaCflagsWithTc(cflags any, noTc any, strictTc any) any {
	pend := xaNthSafe(7, cflags)
	mt := xaNthSafe(9, cflags)
	if ((noTc == nil) && (strictTc == nil)) {
		return cflags
	} else if (!(mt == nil)) {
		return []any{
			xaNthSafe(0, cflags),
			xaNthSafe(1, cflags),
			xaNthSafe(2, cflags),
			xaNthSafe(3, cflags),
			xaNthSafe(4, cflags),
			xaNthSafe(5, cflags),
			(!(noTc == nil)),
			pend,
			(!(strictTc == nil)),
			mt,
		}
	} else if (strictTc == nil) {
		if (pend == nil) {
			return []any{
				xaNthSafe(0, cflags),
				xaNthSafe(1, cflags),
				xaNthSafe(2, cflags),
				xaNthSafe(3, cflags),
				xaNthSafe(4, cflags),
				xaNthSafe(5, cflags),
				true,
			}
		} else {
			return []any{
				xaNthSafe(0, cflags),
				xaNthSafe(1, cflags),
				xaNthSafe(2, cflags),
				xaNthSafe(3, cflags),
				xaNthSafe(4, cflags),
				xaNthSafe(5, cflags),
				true,
				pend,
			}
		}
	} else {
		return []any{
			xaNthSafe(0, cflags),
			xaNthSafe(1, cflags),
			xaNthSafe(2, cflags),
			xaNthSafe(3, cflags),
			xaNthSafe(4, cflags),
			xaNthSafe(5, cflags),
			(!(noTc == nil)),
			pend,
			true,
		}
	}
}

// Report whether static type checking is disabled on `mod` (`cflags` slot 6 = `no-tc`).
func xaCmodNoTypecheckP(mod any) any {
	return (!(xaNthSafe(6, xaCmodCflags(mod)) == nil))
}

// Report whether strict static type checking is enabled on `mod` (`cflags` slot 8 = `strict-tc`, unless `no-tc` is set).
func xaCmodStrictTypesP(mod any) any {
	cf := xaCmodCflags(mod)
	return ((xaNthSafe(6, cf) == nil) && (!(xaNthSafe(8, cf) == nil)))
}

// Construct a frozen multi-target/object-mode options record stored in `cflags` slot 9.
func xaMtOptsMk(tgtDesc any, outObjP any, libModeP any, libPrefix any, minos any, sdkVer any) any {
	return []any{tgtDesc, outObjP, libModeP, libPrefix, minos, sdkVer}
}

// Return the optional multi-target options record from `mod` (`cflags` slot 9), or nil for stock static ELF64.
func xaCmodMtOpts(mod any) any {
	return xaNthSafe(9, xaCmodCflags(mod))
}

// Return the active target descriptor for `mod` (defaulting to x86-64-linux when unset).
func xaCmodTargetDesc(mod any) any {
	mo := xaCmodMtOpts(mod)
	if (pairp(mo) && (!(nth(0, mo) == nil))) {
		return nth(0, mo)
	} else {
		return xaTgtLookup("x86-64-linux")
	}
}

// Return non-nil when `mod` is compiling to a relocatable object file (--out-obj).
func xaCmodOutObjP(mod any) any {
	mo := xaCmodMtOpts(mod)
	return (pairp(mo) && (!(nth(1, mo) == nil)))
}

// Return non-nil when `mod` is compiling in C-callable library mode (--lib).
func xaCmodLibModeP(mod any) any {
	mo := xaCmodMtOpts(mod)
	return (pairp(mo) && (!(nth(2, mo) == nil)))
}

// Return the --lib-prefix identifier string for `mod` (default "").
func xaCmodLibPrefix(mod any) any {
	mo := xaCmodMtOpts(mod)
	if (pairp(mo) && stringp(nth(3, mo))) {
		return nth(3, mo)
	} else {
		return ""
	}
}

// Return the packed Apple LC_BUILD_VERSION minos value for `mod` (0 if unset).
func xaCmodMinos(mod any) any {
	mo := xaCmodMtOpts(mod)
	if (pairp(mo) && numberp(nth(4, mo))) {
		return nth(4, mo)
	} else {
		return 0
	}
}

// Return the packed Apple LC_BUILD_VERSION sdk value for `mod` (0 = n/a if unset).
func xaCmodSdkVer(mod any) any {
	mo := xaCmodMtOpts(mod)
	if (pairp(mo) && numberp(nth(5, mo))) {
		return nth(5, mo)
	} else {
		return 0
	}
}

// Return `cflags` with slot 9 (`mt-opts`) attached while preserving slots 0..8.
func xaCflagsWithMt(cflags any, mtOpts any) any {
	if (mtOpts == nil) {
		return cflags
	} else {
		return []any{
			xaNthSafe(0, cflags),
			xaNthSafe(1, cflags),
			xaNthSafe(2, cflags),
			xaNthSafe(3, cflags),
			xaNthSafe(4, cflags),
			xaNthSafe(5, cflags),
			xaNthSafe(6, cflags),
			xaNthSafe(7, cflags),
			xaNthSafe(8, cflags),
			mtOpts,
		}
	}
}

// Compute and cache per-function return-value counts in `cflags` once when `--trace` is active.
func xaTraceCacheRetcounts(mod any) any {
	if (xaCmodTraceFn(mod) == nil) {
		return mod
	} else {
		cf := xaCmodCflags(mod)
		return xaCmodSetCflags(
			mod,
			xaCflagsWithTc(
				[]any{
					nth(0, cf),
					nth(1, cf),
					nth(2, cf),
					nth(3, cf),
					xaTraceRetcounts(mod),
					xaNthSafe(5, cf),
					nil,
					xaNthSafe(7, cf),
				},
				xaNthSafe(6, cf),
				xaNthSafe(8, cf),
			),
		)
	}
}

// Query the number of return value lanes a traced function can produce (1 for scalar, or inferred MV capacity).
func xaTraceRetcnt(name any, params any, body any, mod any) any {
	if alEqual(xaCmodDeclaredRetcnt(name, mod), 1) {
		return 1
	} else {
		cached := xaNthSafe(4, xaCmodCflags(mod))
		counts := func() any { if (cached == nil) { return xaTraceRetcounts(mod) }; return cached }()
		return xaAirLRetcntCapacity(xaAirLInferFnRetcnt(body, xaParamNamesList(params, nil), counts))
	}
}

// Generate synthetic `__xa_tr_rN` local variable names to capture all return lanes of a traced function.
func xaTraceResultNames(n any, idx any, acc any) any {
	if (idx >= n) {
		return reverse(acc)
	} else {
		return xaTraceResultNames(n, alWrap((idx + 1)), alCons(alSym(alCat("__xa_tr_r", alStr(idx))), acc))
	}
}

// Rewrite a function body into a `--trace` wrapper that times execution and logs JSON `TRACE {...}` to stderr while preserving MV returns.
func xaWrapTraceBody(fname any, params any, tparams any, body any, retcnt any) any {
	pbnds := xaTraceParamBnds(params, tparams, nil)
	bodyExpr := func() any {
		if (pbnds == nil) {
			if (body == nil) {
				return nil
			} else if (alTail(body) == nil) {
				return alHead(body)
			} else {
				return alCons(alSym("let"), alCons(nil, body))
			}
		} else if (body == nil) {
			return []any{alSym("let"), pbnds, nil}
		} else {
			return alCons(alSym("let"), alCons(pbnds, body))
		}
	}()
	efn := xaJsonEscStr(fname)
	results := xaTraceResultNames(retcnt, 0, nil)
	primary := alHead(results)
	emit := []any{
		alSym("print-err"),
		[]any{
			alSym("cat"),
			alCat("TRACE {\"fn\":\"", alCat(efn, "\",\"args\":")),
			[]any{
				alSym("cat"),
				alSym("__xa_tr_args"),
				[]any{
					alSym("cat"),
					",\"ret\":",
					[]any{
						alSym("cat"),
						[]any{alSym("xa-std-json-str"), []any{alSym("format-sexp"), primary}},
						[]any{
							alSym("cat"),
							",\"ns\":",
							[]any{
								alSym("cat"),
								[]any{alSym("str"), []any{alSym("-"), []any{alSym("sys-time-ns")}, alSym("__xa_tr_t0")}},
								"}",
							},
						},
					},
				},
			},
		},
	}
	resultExpr := func() any { if (retcnt == 1) { return []any{alSym("let"), []any{[]any{primary, bodyExpr}}, emit, primary} }; return []any{alSym("mv-let"), results, bodyExpr, emit, alCons(alSym("values"), results)} }()
	return []any{
		[]any{
			alSym("let"),
			[]any{
				[]any{
					alSym("__xa_tr_args"),
					[]any{alSym("xa-std-json-str"), []any{alSym("format-sexp"), alCons(alSym("list"), tparams)}},
				},
			},
			[]any{alSym("let"), []any{[]any{alSym("__xa_tr_t0"), []any{alSym("sys-time-ns")}}}, resultExpr},
		},
	}
}

// Wrap a function's parameters and body with `--trace` logging if its name matches the active trace filter.
func xaMaybeTraceFn(fname any, params any, body any, mod any) any {
	if alTruthy(xaTraceMatchesP(xaCmodTraceFn(mod), fname)) {
		tparams := xaTraceFreshParams(params, 0, nil)
		retcnt := xaTraceRetcnt(fname, params, body, mod)
		return alCons(tparams, xaWrapTraceBody(fname, params, tparams, body, retcnt))
	} else {
		return alCons(params, body)
	}
}

// Build a module-scoped or XAO-prefixed internal symbol label for literals, strings, symbols, or quotes.
func xaObjSym(pfx any, id any, mod any) any {
	op := xaCmodXcmobjpfx(mod)
	if alEqual(alLen(op), 0) {
		return alCat(pfx, alStr(id))
	} else {
		return xaCat3(op, pfx, alStr(id))
	}
}

// Check whether a function name is module-private (`defun-local`/`def-`) in the current compilation unit.
func xaIsLocalFnP(fname any, mod any) any {
	hit := xaSbGet(fname, xaCmodXcmlocals(mod))
	if (hit == nil) {
		return nil
	} else {
		return alTail(hit)
	}
}

// Resolve the assembly/link label for a function entry point in standalone or XAO object-module mode.
func xaFnLblOf(fid any, fname any, mod any) any {
	op := xaCmodXcmobjpfx(mod)
	if alEqual(alLen(op), 0) {
		return alCat("xfn_", alStr(fid))
	} else if alTruthy(xaIsLocalFnP(fname, mod)) {
		return xaCat3(op, "xfn:", fname)
	} else {
		return alCat("xfn:", fname)
	}
}

// Resolve the static closure-object label for a top-level function in standalone or XAO object-module mode.
func xaCloLblOf(fid any, fname any, mod any) any {
	op := xaCmodXcmobjpfx(mod)
	if alEqual(alLen(op), 0) {
		return alCat("xclo_", alStr(fid))
	} else if alTruthy(xaIsLocalFnP(fname, mod)) {
		return xaCat3(op, "xclo:", fname)
	} else {
		return alCat("xclo:", fname)
	}
}

// Reserve one stack spill slot in the function context and advance the high-water max-slot watermark.
func xaCtxAllocSlot(ctx any) any {
	s := xaFnctxXfcslot(ctx)
	ns := (s + 1)
	mx := xaMax2(xaFnctxXfcmaxslot(ctx), ns)
	nctx := xaFnctxUpd(ctx, _slot, ns, _maxslot, mx)
	return alCons(s, nctx)
}

// Reserve a contiguous run of stack spill slots in the function context and update the max-slot watermark.
func xaCtxAllocSlots(cnt any, ctx any) any {
	s := xaFnctxXfcslot(ctx)
	ns := (s + cnt)
	mx := xaMax2(xaFnctxXfcmaxslot(ctx), ns)
	nctx := xaFnctxUpd(ctx, _slot, ns, _maxslot, mx)
	return alCons(s, nctx)
}

// Rewind the active stack-slot cursor after a scoped subexpression while preserving the max-slot watermark.
func xaCtxRestoreSlot(saved any, ctx any) any {
	return xaFnctxUpd(ctx, _slot, saved)
}

// Materialize an integer literal into a target register, using a tagged fixnum immediate or an interned bignum load.
func xaCgIntInto(n any, reg any, mod any) any {
	if alTruthy(xaFixnumFits(n)) {
		return xaCgIntFixInto(n, reg, mod)
	} else {
		pair := xaCmodInternBig(alStr(n), mod)
		bid := alHead(pair)
		mod2 := alTail(pair)
		lbl := xaObjSym("xbig_", bid, mod2)
		return xaEmit(mod2, movRrip(reg, lbl))
	}
}

// Load a small integer literal as a shifted tagged fixnum (n * 8) directly into a register.
func xaCgIntFixInto(n any, reg any, mod any) any {
	n8 := (n * 8)
	return xaEmit(mod, movRi(reg, n8))
}

// Materialize an integer literal into the primary result register rax.
func xaCgInt(n any, mod any) any {
	return xaCgIntInto(n, 0, mod)
}

// Materialize a string literal into a register, loading the static empty-string singleton or an interned tagged string pointer.
func xaCgStrInto(s any, reg any, mod any) any {
	if alEqual(alLen(s), 0) {
		return xaEmit(mod, movRrip(reg, "rt_val_empty_str"))
	} else {
		pair := xaCmodInternStr(s, mod)
		sid := alHead(pair)
		mod2 := alTail(pair)
		lbl := xaObjSym("xstr_", sid, mod2)
		mod3 := xaEmit(mod2, leaRip(reg, lbl))
		return xaEmit(mod3, addRi(reg, 2))
	}
}

// Materialize a string literal into rax.
func xaCgStr(s any, mod any) any {
	return xaCgStrInto(s, 0, mod)
}

// Materialize a case-folded symbol literal into a register from the interned symbol table or rt_val_t.
func xaCgSymLitInto(sname any, reg any, mod any) any {
	low := stringDowncase(sname)
	if alEqual(low, "t") {
		return xaEmit(mod, movRrip(reg, "rt_val_t"))
	} else {
		pair := xaCmodInternSym(low, mod)
		sid := alHead(pair)
		mod2 := alTail(pair)
		lbl := xaObjSym("xsym_", sid, mod2)
		return xaEmit(mod2, movRrip(reg, lbl))
	}
}

// Materialize a symbol literal into rax.
func xaCgSymLit(sname any, mod any) any {
	return xaCgSymLitInto(sname, 0, mod)
}

// Emit startup code interning every module symbol literal directly onto a reverse IR accumulator without copying `mod`.
func xaInitSymsBuf(symord any, objpfx any, buf any) any {
	if (symord == nil) {
		return buf
	} else {
		ent := alHead(symord)
		sid := alHead(ent)
		nm := alTail(ent)
		idstr := alStr(sid)
		slbl := func() any { if (alLen(objpfx) == 0) { return alCat("xsym_", idstr) }; return xaCat3(objpfx, "xsym_", idstr) }()
		nlbl := func() any { if (alLen(objpfx) == 0) { return alCat("xsymn_", idstr) }; return xaCat3(objpfx, "xsymn_", idstr) }()
		b1 := xaAsm(buf, leaRip(7, nlbl), movRi(6, alLen(nm)), call("rt_intern_buf"), movRipr(slbl, 0))
		return xaInitSymsBuf(alTail(symord), objpfx, b1)
	}
}

// Emit startup code parsing every module bignum literal directly onto a reverse IR accumulator without copying `mod`.
func xaInitBigsBuf(bigord any, objpfx any, buf any) any {
	if (bigord == nil) {
		return buf
	} else {
		ent := alHead(bigord)
		bid := alHead(ent)
		dec := alTail(ent)
		idstr := alStr(bid)
		blbl := func() any { if (alLen(objpfx) == 0) { return alCat("xbig_", idstr) }; return xaCat3(objpfx, "xbig_", idstr) }()
		nlbl := func() any { if (alLen(objpfx) == 0) { return alCat("xbign_", idstr) }; return xaCat3(objpfx, "xbign_", idstr) }()
		b1 := xaAsm(buf, leaRip(7, nlbl), movRi(6, alLen(dec)), call("rt_cstr_to_num"), movRipr(blbl, 0))
		return xaInitBigsBuf(alTail(bigord), objpfx, b1)
	}
}

// Format a quote/literal data label from prefix, numeric id, and optional XAO object prefix.
func xaInitQenvLbl(pfx any, id any, objpfx any) any {
	if (alLen(objpfx) == 0) {
		return alCat(pfx, alStr(id))
	} else {
		return xaCat3(objpfx, pfx, alStr(id))
	}
}

// Pre-intern literals inside elements of a quoted list or vector while tracking max spill slot and node weight.
func xaInitPreinternQelems(xs any, slot any, maxs any, w any, mod any) any {
	if (xs == nil) {
		return []any{maxs, w, mod}
	} else {
		r := xaInitPreinternQval(alHead(xs), slot, maxs, w, mod)
		return xaInitPreinternQelems(alTail(xs), slot, nth(0, r), nth(1, r), nth(2, r))
	}
}

// Pre-intern a quoted map literal's key-value pair list in exact `xa-init-build-qmap` order.
func xaInitPreinternQmap(pairs any, slot any, maxs any, w any, mod any) any {
	return xaInitPreinternQval(pairs, slot, maxs, alWrap((w + 2)), mod)
}

// Pre-intern a quoted vector literal's elements and compute exact stack-slot watermark: a staged literal
// (`xa-init-qvec-staged-p`) holds its `n` elements in slots `slot..slot+n-1`, an in-place one only its heap vector in
// `slot`, and its elements build above those slots.
func xaInitPreinternQvec(elems any, slot any, maxs any, w any, mod any) any {
	if (xaChkPlen(elems, 0) < 0) {
		panic("Malformed vector literal: improper argument list")
	} else {
		n := xaListLen(elems)
		if (n == 0) {
			return []any{maxs, alWrap((w + 3)), mod}
		} else {
			slot1 := func() any { if alTruthy(xaInitQvecStagedP(slot, n)) { return alWrap((slot + n)) }; return alWrap((slot + 1)) }()
			max1 := func() any { if (slot1 > maxs) { return slot1 }; return maxs }()
			return xaInitPreinternQelems(elems, slot1, max1, alWrap((w + 3)), mod)
		}
	}
}

// Pre-intern a quoted list spine (tail first, then elements right-to-left) matching `xa-init-build-qlist-spine` exactly.
func xaInitPreinternQlist(qv any, slot any, maxs any, w any, mod any) any {
	sp := xaQpairSplit(qv, nil)
	revs := alHead(sp)
	tail := alTail(sp)
	slot1 := alWrap((slot + 1))
	max1 := func() any { if (slot1 > maxs) { return slot1 }; return maxs }()
	rt := xaInitPreinternQval(tail, slot1, max1, alWrap((w + 1)), mod)
	return xaInitPreinternQelems(revs, slot1, nth(0, rt), nth(1, rt), nth(2, rt))
}

// Pre-intern every symbol, string, and bignum inside a quoted datum and return `(maxs weight mod)` without emitting IR.
func xaInitPreinternQval(qv any, slot any, maxs any, w any, mod any) any {
	if (qv == nil) {
		return []any{maxs, alWrap((w + 1)), mod}
	} else if numberp(qv) {
		return []any{
			maxs,
			alWrap((w + 1)),
			func() any { if alTruthy(xaFixnumFits(qv)) { return mod }; return alTail(xaCmodInternBig(alStr(qv), mod)) }(),
		}
	} else if stringp(qv) {
		return []any{
			maxs,
			alWrap((w + 1)),
			func() any { if (alLen(qv) == 0) { return mod }; return alTail(xaCmodInternStr(qv, mod)) }(),
		}
	} else if symbolp(qv) {
		low := stringDowncase(alStr(qv))
		return []any{
			maxs,
			alWrap((w + 1)),
			func() any { if alEqual(low, "t") { return mod }; return alTail(xaCmodInternSym(low, mod)) }(),
		}
	} else if f64p(qv) {
		fs := f64ToStr(qv)
		return []any{
			maxs,
			alWrap((w + 2)),
			func() any { if (alLen(fs) == 0) { return mod }; return alTail(xaCmodInternStr(fs, mod)) }(),
		}
	} else if (pairp(qv) == nil) {
		panic(alCat("Unsupported quoted literal value: ", formatSexp(qv)))
	} else if (symbolp(alHead(qv)) && alEqual(alStr(alHead(qv)), "__xa_vec_lit")) {
		return xaInitPreinternQvec(alTail(qv), slot, maxs, w, mod)
	} else if (symbolp(alHead(qv)) && alEqual(alStr(alHead(qv)), "__xa_map_lit")) {
		return xaInitPreinternQmap(alTail(qv), slot, maxs, w, mod)
	} else {
		return xaInitPreinternQlist(qv, slot, maxs, w, mod)
	}
}

// Pre-intern all module quotes in emission order, returning `(maxs total-weight weighted-quos mod)`.
func xaInitPreinternQuotes(quos any, slot any, maxs any, totw any, wacc any, mod any) any {
	if (quos == nil) {
		return []any{maxs, totw, reverse(wacc), mod}
	} else {
		ent := alHead(quos)
		r := xaInitPreinternQval(alTail(ent), slot, maxs, 0, mod)
		nmax := nth(0, r)
		qw := nth(1, r)
		nmod := nth(2, r)
		return xaInitPreinternQuotes(
			alTail(quos),
			slot,
			nmax,
			alWrap((totw + qw)),
			alCons(alCons(qw, ent), wacc),
			nmod,
		)
	}
}

// Emit a pre-interned string literal load into register `reg` as pre-normalized numeric IR onto a reverse accumulator.
func xaInitEmitStrBuf(s any, reg any, qenv any, acc any) any {
	if (alLen(s) == 0) {
		return alCons([]any{16, reg, "rt_val_empty_str"}, acc)
	} else {
		lbl := xaInitQenvLbl("xstr_", alGet(alAt(qenv, 1), s), alAt(qenv, 3))
		return alCons([]any{11, reg, 2}, alCons([]any{15, reg, lbl}, acc))
	}
}

// Test whether a quoted datum can load directly into any GPR without runtime calls, GC, or clobbering rax/rsi.
func xaInitQvalAtomP(qv any) any {
	return ((qv == nil) || (numberp(qv) && (!f64p(qv))) || stringp(qv) || symbolp(qv))
}

// Emit a quoted map literal into rax as pre-normalized numeric IR onto a reverse accumulator.
func xaInitEmitQmapBuf(pairs any, slot any, qenv any, acc any) any {
	a1 := xaInitEmitQvalDst(pairs, 7, slot, qenv, acc)
	return alCons([]any{9, "rt_b_map_from_pairs"}, a1)
}

// Emit quoted vector elements into descending stack slots as pre-normalized numeric IR onto a reverse accumulator.
func xaInitEmitQvecLoopBuf(elems any, sl any, slot1 any, qenv any, acc any) any {
	if (elems == nil) {
		return acc
	} else {
		__th_1 := acc
		__th_2 := xaInitEmitQvalDst(alHead(elems), 0, slot1, qenv, __th_1)
		__th_3 := alCons([]any{3, 5, xaSlotOff(sl), 0}, __th_2)
		return xaInitEmitQvecLoopBuf(alTail(elems), alWrap((sl - 1)), slot1, qenv, __th_3)
	}
}

// Emit a quoted vector literal `#(...)` into rax as pre-normalized numeric IR onto a reverse accumulator. A literal too
// wide for init-frame staging (`xa-init-qvec-staged-p`) is built in place by `xa-init-emit-qvec-heap-buf`.
func xaInitEmitQvecBuf(elems any, slot any, qenv any, acc any) any {
	n := xaListLen(elems)
	if (n == 0) {
		return alCons([]any{9, "rt_b_vec"}, alCons([]any{4, 6, 0}, alCons([]any{4, 7, 0}, acc)))
	} else if alTruthy(xaInitQvecStagedP(slot, n)) {
		slot1 := alWrap((slot + n))
		topsl := alWrap((slot1 - 1))
		a1 := xaInitEmitQvecLoopBuf(elems, topsl, slot1, qenv, acc)
		return alCons([]any{9, "rt_b_vec"}, alCons([]any{14, 6, 5, xaSlotOff(topsl)}, alCons([]any{4, 7, n}, a1)))
	} else {
		return xaInitEmitQvecHeapBuf(elems, n, slot, qenv, acc)
	}
}

// Emit an in-place quoted vector build as pre-normalized numeric IR: `rt_w2p_alloc_vec_nil` allocates the nil-filled
// `n`-element vector (from the old generation when it outgrows the nursery) into GC slot `slot`, then every element,
// built above that slot, is stored through the `rt_rem_slot` write barrier at the vector's current address, reloaded
// from the slot after each build since a collection may move it. Leaves the vector in rax.
func xaInitEmitQvecHeapBuf(elems any, n any, slot any, qenv any, acc any) any {
	voff := xaSlotOff(slot)
	__th_1 := acc
	__th_2 := alCons([]any{4, 7, n}, __th_1)
	__th_3 := alCons([]any{9, "rt_w2p_alloc_vec_nil"}, __th_2)
	__th_4 := alCons([]any{3, 5, voff, 0}, __th_3)
	__th_5 := xaInitEmitQvecHeapLoopBuf(elems, 0, voff, alWrap((slot + 1)), qenv, __th_4)
	return alCons([]any{2, 0, 5, voff}, __th_5)
}

// Store quoted vector elements `i..` into the heap vector rooted at `[rbp+voff]`: build the element into rsi (nested
// data uses slots from `slot1`), load the vector, point rdi at its element `i` (tagged address + 16 - 5 + 8i) and
// call `rt_rem_slot`, which stores and records the slot when an old-generation vector receives a nursery object.
func xaInitEmitQvecHeapLoopBuf(elems any, i any, voff any, slot1 any, qenv any, acc any) any {
	if (elems == nil) {
		return acc
	} else {
		__th_1 := acc
		__th_2 := xaInitEmitQvalDst(alHead(elems), 6, slot1, qenv, __th_1)
		__th_3 := alCons([]any{2, 7, 5, voff}, __th_2)
		__th_4 := alCons([]any{11, 7, alWrap((11 + alWrap((8 * i))))}, __th_3)
		__th_5 := alCons([]any{9, "rt_rem_slot"}, __th_4)
		return xaInitEmitQvecHeapLoopBuf(alTail(elems), alWrap((i + 1)), voff, slot1, qenv, __th_5)
	}
}

// Emit a quoted list's right-to-left `rt_b_cons` loop directly as pre-normalized numeric IR, keeping atom-car
// steps in registers (`mov rsi, rax`) and spilling to GC-rooted `[rbp+toff]` only before compound-car calls.
func xaInitEmitQlistConsBuf(revs any, toff any, slot1 any, qenv any, acc any) any {
	if (revs == nil) {
		return acc
	} else {
		el := alHead(revs)
		if alTruthy(xaInitQvalAtomP(el)) {
			__th_1 := acc
			__th_2 := alCons([]any{1, 6, 0}, __th_1)
			__th_3 := xaInitEmitQvalDst(el, 7, slot1, qenv, __th_2)
			__th_4 := alCons([]any{9, "rt_b_cons"}, __th_3)
			return xaInitEmitQlistConsBuf(alTail(revs), toff, slot1, qenv, __th_4)
		} else {
			a1 := alCons([]any{3, 5, toff, 0}, acc)
			a2 := xaInitEmitQvalDst(el, 7, slot1, qenv, a1)
			a3 := alCons([]any{9, "rt_b_cons"}, alCons([]any{2, 6, 5, toff}, a2))
			return xaInitEmitQlistConsBuf(alTail(revs), toff, slot1, qenv, a3)
		}
	}
}

// Emit a quoted list spine into rax as pre-normalized numeric IR without `xa-cmod` or `xa-fnctx` allocations.
func xaInitEmitQlistBuf(qv any, slot any, qenv any, acc any) any {
	sp := xaQpairSplit(qv, nil)
	revs := alHead(sp)
	tail := alTail(sp)
	toff := xaSlotOff(slot)
	slot1 := alWrap((slot + 1))
	el0 := alHead(revs)
	if alTruthy(xaInitQvalAtomP(el0)) {
		__th_1 := acc
		__th_2 := xaInitEmitQvalDst(tail, 6, slot1, qenv, __th_1)
		__th_3 := xaInitEmitQvalDst(el0, 7, slot1, qenv, __th_2)
		__th_4 := alCons([]any{9, "rt_b_cons"}, __th_3)
		return xaInitEmitQlistConsBuf(alTail(revs), toff, slot1, qenv, __th_4)
	} else {
		a1 := xaInitEmitQvalDst(tail, 0, slot1, qenv, acc)
		a2 := alCons([]any{3, 5, toff, 0}, a1)
		a3 := xaInitEmitQvalDst(el0, 7, slot1, qenv, a2)
		a4 := alCons([]any{9, "rt_b_cons"}, alCons([]any{2, 6, 5, toff}, a3))
		return xaInitEmitQlistConsBuf(alTail(revs), toff, slot1, qenv, a4)
	}
}

// Emit pre-normalized numeric IR materializing a pre-interned quoted datum into GPR `dst` (0=rax, 6=rsi, 7=rdi).
func xaInitEmitQvalDst(qv any, dst any, slot any, qenv any, acc any) any {
	if (qv == nil) {
		return alCons([]any{4, dst, 7}, acc)
	} else if (numberp(qv) && (!f64p(qv))) {
		if alTruthy(xaFixnumFits(qv)) {
			return alCons([]any{4, dst, (qv * 8)}, acc)
		} else {
			lbl := xaInitQenvLbl("xbig_", alGet(alAt(qenv, 2), alStr(qv)), alAt(qenv, 3))
			return alCons([]any{16, dst, lbl}, acc)
		}
	} else if stringp(qv) {
		return xaInitEmitStrBuf(qv, dst, qenv, acc)
	} else if symbolp(qv) {
		low := stringDowncase(alStr(qv))
		if alEqual(low, "t") {
			return alCons([]any{16, dst, "rt_val_t"}, acc)
		} else {
			lbl := xaInitQenvLbl("xsym_", alGet(alAt(qenv, 0), low), alAt(qenv, 3))
			return alCons([]any{16, dst, lbl}, acc)
		}
	} else if f64p(qv) {
		a1 := alCons([]any{9, "rt_b_f64"}, xaInitEmitStrBuf(f64ToStr(qv), 7, qenv, acc))
		if (dst == 0) {
			return a1
		} else {
			return alCons([]any{1, dst, 0}, a1)
		}
	} else if (pairp(qv) == nil) {
		panic(alCat("Unsupported quoted literal value: ", formatSexp(qv)))
	} else if (symbolp(alHead(qv)) && alEqual(alStr(alHead(qv)), "__xa_vec_lit")) {
		a1 := xaInitEmitQvecBuf(alTail(qv), slot, qenv, acc)
		if (dst == 0) {
			return a1
		} else {
			return alCons([]any{1, dst, 0}, a1)
		}
	} else if (symbolp(alHead(qv)) && alEqual(alStr(alHead(qv)), "__xa_map_lit")) {
		a1 := xaInitEmitQmapBuf(alTail(qv), slot, qenv, acc)
		if (dst == 0) {
			return a1
		} else {
			return alCons([]any{1, dst, 0}, a1)
		}
	} else {
		a1 := xaInitEmitQlistBuf(qv, slot, qenv, acc)
		if (dst == 0) {
			return a1
		} else {
			return alCons([]any{1, dst, 0}, a1)
		}
	}
}

// Emit IR materializing a pre-interned quoted datum into `rax` directly onto a reverse IR accumulator.
func xaInitEmitQvalBuf(qv any, slot any, qenv any, acc any) any {
	return xaInitEmitQvalDst(qv, 0, slot, qenv, acc)
}

// Stream-compile a slice of quotes one quote at a time directly from pre-normalized label-free IR into `csst`.
func xaInitParQuotesLoop(quos any, slot any, o2p any, qenv any, csst any) any {
	if (quos == nil) {
		return csst
	} else {
		ent := alHead(quos)
		qid := alHead(ent)
		qv := alTail(ent)
		qlbl := xaInitQenvLbl("xq_", qid, alAt(qenv, 3))
		a1 := xaInitEmitQvalDst(qv, 0, slot, qenv, nil)
		a2 := alCons([]any{17, qlbl, 0}, a1)
		ir := reverse(a2)
		nsst := xaStreamAddFnIrNorm(ir, alHead(csst), 0, nth(1, csst), nth(2, csst))
		return xaInitParQuotesLoop(alTail(quos), slot, o2p, qenv, nsst)
	}
}

// `pmap-vec` worker compiling one contiguous weight-balanced quote chunk into packed `(cpos plen pvec rels)` bytes.
func xaInitParQuoteChunk(task any) any {
	quos := nth(0, task)
	slot := nth(1, task)
	o2p := nth(2, task)
	qenv := nth(3, task)
	csst := xaInitParQuotesLoop(quos, slot, o2p, qenv, xaStreamNew(0, nil))
	cpos := alHead(csst)
	packed := xaParPackCacc(nth(2, csst), 0, nil, nil)
	return []any{cpos, nth(0, packed), nth(1, packed), nth(2, packed)}
}

// Partition weighted quotes into up to `remk` contiguous order-preserving chunks balanced by node weight.
func xaInitSplitWquos(wquos any, remk any, target any, cur any, curw any, acc any) any {
	if (wquos == nil) {
		return reverse(func() any { if (cur == nil) { return acc }; return alCons(reverse(cur), acc) }())
	} else if (remk <= 1) {
		return xaInitSplitWquos(alTail(wquos), 1, target, alCons(alTail(alHead(wquos)), cur), curw, acc)
	} else {
		it := alHead(wquos)
		w := alHead(it)
		ent := alTail(it)
		nw := alWrap((curw + w))
		if ((!(cur == nil)) && (nw >= target)) {
			return xaInitSplitWquos(
				alTail(wquos),
				alWrap((remk - 1)),
				target,
				[]any{ent},
				w,
				alCons(reverse(cur), acc),
			)
		} else {
			return xaInitSplitWquos(alTail(wquos), remk, target, alCons(ent, cur), nw, acc)
		}
	}
}

// Build a vector of parallel quote-worker tasks from partitioned quote chunks.
func xaInitMkQtasks(chunks any, slot any, o2p any, qenv any, acc any) any {
	if (chunks == nil) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaInitMkQtasks(
			alTail(chunks),
			slot,
			o2p,
			qenv,
			alCons([]any{alHead(chunks), slot, o2p, qenv}, acc),
		)
	}
}

// Append packed quote chunks onto streaming assembler state `sst` in exact order without unpacking into cons cells.
func xaInitMergeQchunks(resVec any, idx any, n any, vbase any, pos any, gtbl any, acc any) any {
	if (idx >= n) {
		return []any{pos, gtbl, acc}
	} else {
		ch := alAt(resVec, idx)
		cpos := nth(0, ch)
		plen := nth(1, ch)
		pvec := nth(2, ch)
		rels := nth(3, ch)
		cvbase := alWrap((vbase + pos))
		nacc := func() any { if (plen == 0) { return acc }; return alCons([]any{pvec, plen, rels, cvbase}, acc) }()
		return xaInitMergeQchunks(resVec, alWrap((idx + 1)), n, vbase, alWrap((pos + cpos)), gtbl, nacc)
	}
}

// Stream pre-interned quotes sequentially on the main thread when total quote weight is small (avoids a pmap-vec barrier).
func xaInitStreamSeqQuotes(quos any, slot any, qenv any, vbase any, sst any) any {
	if (quos == nil) {
		return sst
	} else {
		ent := alHead(quos)
		qlbl := xaInitQenvLbl("xq_", alHead(ent), alAt(qenv, 3))
		a1 := xaInitEmitQvalDst(alTail(ent), 0, slot, qenv, nil)
		ir := reverse(alCons([]any{17, qlbl, 0}, a1))
		nsst := xaStreamAddFnIrNorm(ir, alHead(sst), vbase, nth(1, sst), nth(2, sst))
		return xaInitStreamSeqQuotes(alTail(quos), slot, qenv, vbase, nsst)
	}
}

// Compile pre-interned weighted quotes in parallel chunks when total weight justifies thread-pool dispatch, else sequentially.
func xaInitStreamParQuotes(wquos any, rquos any, totw any, slot any, o2p any, mod any, vbase any, sst any) any {
	qenv := []any{xaCmodXcmsyms(mod), xaCmodXcmstrs(mod), xaCmodXcmbigs(mod), xaCmodXcmobjpfx(mod)}
	if (totw < 800) {
		return xaInitStreamSeqQuotes(rquos, slot, qenv, vbase, sst)
	} else {
		nw := func() any { if (totw >= 4000) { return 8 }; return 4 }()
		target := func() any {
			t0 := alWrap(alDiv(alWrap((totw + alWrap((nw - 1)))), nw))
			if (t0 < 1) {
				return 1
			} else {
				return t0
			}
		}()
		chunks := xaInitSplitWquos(wquos, nw, target, nil, 0, nil)
		tasks := xaInitMkQtasks(chunks, slot, o2p, qenv, nil)
		resVec := pmapVec(xaInitParQuoteChunk, tasks)
		return xaInitMergeQchunks(resVec, 0, alLen(resVec), vbase, alHead(sst), nth(1, sst), nth(2, sst))
	}
}

// Emit startup initialization code materializing an arbitrary quoted datum (atoms, f64, vectors, maps, and lists) into rax.
// An f64 is rebuilt from its shortest decimal text by `rt_b_f64` (string in rdi), exactly like `xa-init-emit-qval-buf`.
func xaInitBuildQval(qv any, ctx any, mod any) any {
	if (qv == nil) {
		return alCons(ctx, xaEmit(mod, movRi(0, 7)))
	} else if numberp(qv) {
		return alCons(ctx, xaCgInt(qv, mod))
	} else if stringp(qv) {
		return alCons(ctx, xaCgStr(qv, mod))
	} else if symbolp(qv) {
		return alCons(ctx, xaCgSymLit(alStr(qv), mod))
	} else if f64p(qv) {
		return alCons(ctx, xaEmit(xaCgStrInto(f64ToStr(qv), 7, mod), call("rt_b_f64")))
	} else if (pairp(qv) == nil) {
		panic(alCat("Unsupported quoted literal value: ", formatSexp(qv)))
	} else if (symbolp(alHead(qv)) && alEqual(alStr(alHead(qv)), "__xa_vec_lit")) {
		return xaInitBuildQvec(alTail(qv), ctx, mod)
	} else if (symbolp(alHead(qv)) && alEqual(alStr(alHead(qv)), "__xa_map_lit")) {
		return xaInitBuildQmap(alTail(qv), ctx, mod)
	} else {
		return xaInitBuildQlistSpine(qv, ctx, mod)
	}
}

// Emit startup code constructing a quoted map literal by building its key-value pair list and calling `rt_b_map_from_pairs`.
func xaInitBuildQmap(pairs any, ctx any, mod any) any {
	saved := xaFnctxXfcslot(ctx)
	rr := xaInitBuildQval(pairs, ctx, mod)
	ctx1 := xaCtxRestoreSlot(saved, alHead(rr))
	m1 := xaEmit(alTail(rr), movRr(7, 0), call("rt_b_map_from_pairs"))
	return alCons(ctx1, m1)
}

// Emit startup code evaluating quoted vector elements into descending stack slots for `rt_b_vec`.
func xaInitBuildQvecLoop(elems any, sl any, ctx any, mod any) any {
	if (elems == nil) {
		return alCons(ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		rr := xaInitBuildQval(alHead(elems), ctx, mod)
		ctx1 := xaCtxRestoreSlot(saved, alHead(rr))
		m1 := xaEmit(alTail(rr), movMr(5, xaSlotOff(sl), 0))
		return xaInitBuildQvecLoop(alTail(elems), (sl - 1), ctx1, m1)
	}
}

// Emit startup code constructing a quoted `#(...)` vector literal via `rt_b_vec`, or in place
// (`xa-init-build-qvec-heap`) when its elements would overrun the init-frame staging budget.
func xaInitBuildQvec(elems any, ctx any, mod any) any {
	if (xaChkPlen(elems, 0) < 0) {
		panic("Malformed vector literal: improper argument list")
	} else {
		n := xaListLen(elems)
		if alEqual(n, 0) {
			return xaInitBuildQvec0In(ctx, mod)
		} else if (!(alTruthy(xaInitQvecStagedP(xaFnctxXfcslot(ctx), n)))) {
			return xaInitBuildQvecHeap(elems, n, ctx, mod)
		} else {
			saved := xaFnctxXfcslot(ctx)
			sp := xaCtxAllocSlots(n, ctx)
			base := alHead(sp)
			ctx1 := alTail(sp)
			topsl := ((base + n) - 1)
			ev := xaInitBuildQvecLoop(elems, topsl, ctx1, mod)
			ctx2 := xaCtxRestoreSlot(saved, alHead(ev))
			return alCons(ctx2, xaEmit(xaEmit(alTail(ev), movRi(7, n)), leaRm(6, 5, xaSlotOff(topsl)), call("rt_b_vec")))
		}
	}
}

// Emit startup code building a quoted vector literal too wide for init-frame staging (`xa-init-qvec-staged-p`) in
// place: `rt_w2p_alloc_vec_nil` allocates it nil-filled into one reserved GC slot, then each element, built above that
// slot, is stored through the `rt_rem_slot` barrier at the vector's current (reloaded) address. Leaves it in rax.
func xaInitBuildQvecHeap(elems any, n any, ctx any, mod any) any {
	saved := xaFnctxXfcslot(ctx)
	sp := xaCtxAllocSlot(ctx)
	voff := xaSlotOff(alHead(sp))
	m1 := xaEmit(mod, movRi(7, n), call("rt_w2p_alloc_vec_nil"), movMr(5, voff, 0))
	ev := xaInitBuildQvecHeapLoop(elems, 0, voff, alTail(sp), m1)
	ctx2 := xaCtxRestoreSlot(saved, alHead(ev))
	return alCons(ctx2, xaEmit(alTail(ev), movRm(0, 5, voff)))
}

// Emit startup code storing quoted vector elements `i..` into the heap vector rooted at `[rbp+voff]`: build the
// element into rax, move it to rsi, point rdi at element `i` of the reloaded vector (tagged address + 16 - 5 + 8i)
// and call `rt_rem_slot`, which stores it and records the slot when an old-generation vector gets a nursery object.
func xaInitBuildQvecHeapLoop(elems any, i any, voff any, ctx any, mod any) any {
	if (elems == nil) {
		return alCons(ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		rr := xaInitBuildQval(alHead(elems), ctx, mod)
		ctx1 := xaCtxRestoreSlot(saved, alHead(rr))
		m1 := xaEmit(
			alTail(rr),
			movRr(6, 0),
			movRm(7, 5, voff),
			addRi(7, alWrap((11 + alWrap((8 * i))))),
			call("rt_rem_slot"),
		)
		return xaInitBuildQvecHeapLoop(alTail(elems), alWrap((i + 1)), voff, ctx1, m1)
	}
}

// Fast path emitting startup construction of an empty quoted vector `#()`.
func xaInitBuildQvec0In(ctx any, mod any) any {
	return alCons(ctx, xaEmit(mod, movRi(7, 0), movRi(6, 0), call("rt_b_vec")))
}

// Iteratively split a quoted list spine into reversed elements and final tail, stopping before embedded `__xa_vec_lit`/`__xa_map_lit`.
func xaQpairSplit(xs any, acc any) any {
	if (pairp(xs) == nil) {
		return alCons(acc, xs)
	} else if (symbolp(alHead(xs)) &&
		(alEqual(alStr(alHead(xs)), "__xa_vec_lit") || alEqual(alStr(alHead(xs)), "__xa_map_lit"))) {
		return alCons(acc, xs)
	} else {
		return xaQpairSplit(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Build a quoted list spine right-to-left from reversed elements using `rt_b_cons` against a spilled tail slot.
func xaInitQlistConsLoop(revs any, stail any, ctx any, mod any) any {
	if (revs == nil) {
		return alCons(ctx, mod)
	} else {
		saved := xaFnctxXfcslot(ctx)
		r1 := xaInitBuildQval(alHead(revs), ctx, mod)
		ctx1 := xaCtxRestoreSlot(saved, alHead(r1))
		m1 := xaEmit(alTail(r1), movRr(7, 0))
		m2 := xaEmit(m1, movRm(6, 5, xaSlotOff(stail)))
		m3 := xaEmit(m2, call("rt_b_cons"))
		if (alTail(revs) == nil) {
			return alCons(ctx1, m3)
		} else {
			m4 := xaEmit(m3, movMr(5, xaSlotOff(stail), 0))
			return xaInitQlistConsLoop(alTail(revs), stail, ctx1, m4)
		}
	}
}

// Emit iterative startup code constructing a quoted proper or dotted list without deep recursion.
func xaInitBuildQlistSpine(qv any, ctx any, mod any) any {
	sp := xaQpairSplit(qv, nil)
	revs := alHead(sp)
	tail := alTail(sp)
	saved := xaFnctxXfcslot(ctx)
	slp := xaCtxAllocSlot(ctx)
	stail := alHead(slp)
	ctx1 := alTail(slp)
	rt := xaInitBuildQval(tail, ctx1, mod)
	ctx2 := xaCtxRestoreSlot(xaFnctxXfcslot(ctx1), alHead(rt))
	m1 := xaEmit(alTail(rt), movMr(5, xaSlotOff(stail), 0))
	rl := xaInitQlistConsLoop(revs, stail, ctx2, m1)
	return alCons(xaCtxRestoreSlot(saved, alHead(rl)), alTail(rl))
}

// Emit startup code populating every `xq_*` quoted-aggregate global slot in the module.
func xaInitQuotesLoop(quos any, ctx any, mod any) any {
	if (quos == nil) {
		return alCons(ctx, mod)
	} else {
		ent := alHead(quos)
		qid := alHead(ent)
		qv := alTail(ent)
		saved := xaFnctxXfcslot(ctx)
		rr := xaInitBuildQval(qv, ctx, mod)
		ctx1 := xaCtxRestoreSlot(saved, alHead(rr))
		qlbl := xaObjSym("xq_", qid, alTail(rr))
		m1 := xaEmit(alTail(rr), movRipr(qlbl, 0))
		return xaInitQuotesLoop(alTail(quos), ctx1, m1)
	}
}

// Append top-level expression code to the init function, skipping it in sandbox-worker child processes when `rt_opt_sbworker != 0`.
func xaEmitInitTopcode(topcode any, allowskip any, mod any, buf any) any {
	if (topcode == nil) {
		return alCons(buf, mod)
	} else if (allowskip == nil) {
		return alCons(xaRevPrepend(topcode, buf), mod)
	} else {
		lp := xaCmodLabel(".Lst", mod)
		skiplbl := alHead(lp)
		mod2 := alTail(lp)
		b1 := alCons([]any{16, 0, "rt_opt_sbworker"}, buf)
		b2 := alCons([]any{10, 0, 0}, b1)
		b3 := alCons([]any{5, "ne", skiplbl}, b2)
		b4 := xaRevPrepend(topcode, b3)
		return alCons(alCons([]any{0, skiplbl}, b4), mod2)
	}
}

// Reject any mutable top-level globals at data-emission time under Alien's strict purity guarantee.
func xaEmitDataGlobs(globord any, mod any, acc any) any {
	if (globord == nil) {
		return acc
	} else {
		panic(alCat("Pure error: mutable globals are not supported: ", alTail(alHead(globord))))
	}
}

// Emit zero-initialized 8-byte data slots (`xbig_*`) for interned bignum literals.
func xaEmitDataBigslots(bigord any, mod any, acc any) any {
	if (bigord == nil) {
		return acc
	} else {
		bid := alHead(alHead(bigord))
		lbl := xaObjSym("xbig_", bid, mod)
		return xaAsm(acc, label(lbl), quadData(0), xaEmitDataBigslots(alTail(bigord), mod))
	}
}

// Emit nil-initialized (7) 8-byte data slots (`xq_*`) for startup-built quoted aggregates.
func xaEmitDataQuoslots(quos any, mod any, acc any) any {
	if (quos == nil) {
		return acc
	} else {
		qid := alHead(alHead(quos))
		lbl := xaObjSym("xq_", qid, mod)
		return xaAsm(acc, label(lbl), quadData(7), xaEmitDataQuoslots(alTail(quos), mod))
	}
}

// Emit nil-initialized (7) 8-byte data slots (`xsym_*`) for interned module symbols.
func xaEmitDataSymslots(symord any, mod any, acc any) any {
	if (symord == nil) {
		return acc
	} else {
		ent := alHead(symord)
		sid := alHead(ent)
		slbl := xaObjSym("xsym_", sid, mod)
		return xaAsm(acc, label(slbl), quadData(7), xaEmitDataSymslots(alTail(symord), mod))
	}
}

// Emit NUL-terminated C-string name buffers (`xsymn_*`) passed to `rt_intern_buf` at startup.
func xaEmitDataSymstrs(symord any, mod any, acc any) any {
	if (symord == nil) {
		return acc
	} else {
		ent := alHead(symord)
		sid := alHead(ent)
		nm := alTail(ent)
		nlbl := xaObjSym("xsymn_", sid, mod)
		buf := xaRtDataCstr(nlbl, nm, acc)
		return xaEmitDataSymstrs(alTail(symord), mod, buf)
	}
}

// Emit NUL-terminated decimal C-string buffers (`xbign_*`) passed to `rt_cstr_to_num` at startup.
func xaEmitDataBigstrs(bigord any, mod any, acc any) any {
	if (bigord == nil) {
		return acc
	} else {
		ent := alHead(bigord)
		bid := alHead(ent)
		dec := alTail(ent)
		nlbl := xaObjSym("xbign_", bid, mod)
		buf := xaRtDataCstr(nlbl, dec, acc)
		return xaEmitDataBigstrs(alTail(bigord), mod, buf)
	}
}

// Emit 8-byte-aligned tagged static heap string objects (`xstr_*`, header tag 16) directly in `.data`.
func xaEmitDataStrs(strord any, mod any, acc any) any {
	if (strord == nil) {
		return acc
	} else {
		ent := alHead(strord)
		sid := alHead(ent)
		sval := alTail(ent)
		slen := alLen(sval)
		rawlen := (17 + slen)
		pad8 := xaAlign8Pad(rawlen)
		aligned := (rawlen + pad8)
		hshift := (aligned * 256)
		hdr := (hshift + 16)
		zpad := (1 + pad8)
		lbl := xaObjSym("xstr_", sid, mod)
		return xaAsm(
			acc,
			label(lbl),
			quadData(hdr),
			quadData(slen),
			ascii(sval),
			zeroBytes(zpad),
			xaEmitDataStrs(alTail(strord), mod),
		)
	}
}

// Emit static top-level function name C-strings (`xen_*`) and static closure objects (`xclo_*`) for all module functions.
func xaEmitDataFnclos(names any, mod any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		fname := alHead(names)
		frec := alTail(xaSbGet(fname, xaCmodXcmfuns(mod)))
		fid := alHead(frec)
		arity := nth(1, frec)
		flbl := xaFnLblOf(fid, fname, mod)
		clbl := xaCloLblOf(fid, fname, mod)
		elbl := xaObjSym("xen_", fid, mod)
		__th_1 := acc
		__th_2 := xaRtDataCstr(elbl, fname, __th_1)
		__th_3 := xaRtDataBclo(clbl, flbl, arity, __th_2)
		return xaEmitDataFnclos(alTail(names), mod, __th_3)
	}
}

// Convert a list of exported function names into an AVL string set for O(log n) filtering.
func xaBuildNameSet(names any, tbl any) any {
	if (names == nil) {
		return tbl
	} else {
		return xaBuildNameSet(alTail(names), xaSbPut(alHead(names), true, tbl))
	}
}

// Filter the module's function order down to names present in the explicit `(export ...)` set.
func xaFilterExportNames(names any, eset any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		nm := alHead(names)
		if ((xaSbGet(nm, eset) == nil) == nil) {
			return xaFilterExportNames(alTail(names), eset, alCons(nm, acc))
		} else {
			return xaFilterExportNames(alTail(names), eset, acc)
		}
	}
}

// Determine the list of externally visible exported function names (explicit exports, or all non-private functions).
func xaExportNamesFor(mod any) any {
	exps := xaCmodXcmexports(mod)
	if ((exps == nil) == nil) {
		return xaFilterExportNames(xaCmodXcmfunord(mod), xaBuildNameSet(exps, nil), nil)
	} else {
		return xaShakeCollectPub(xaCmodXcmfunord(mod), xaCmodXcmlocals(mod), nil)
	}
}

// Reject any JIT/sandbox host-callable exported function that declares a unique (`!`) parameter.
func xaJitExportUniqLoop(names any, utbl any) any {
	if (names == nil) {
		return true
	} else {
		uhit := xaUqUtblGet(alHead(names), utbl)
		if ((!(uhit == nil)) &&
			(!(alTail(uhit) == nil)) &&
			alTruthy(xaUqAnyNonnullP(alHead(alTail(uhit))))) {
			panic(alCat("Uniqueness error: function callable by name from the host cannot declare unique (!) parameters: ", alCat(alHead(names), " (host-provided arguments are shared; use def- for helpers that take unique parameters)")))
		} else {
			return xaJitExportUniqLoop(alTail(names), utbl)
		}
	}
}

// JIT / sandbox units are entered by NAME (xa-jit-call, xa-jit-sandbox*), which bypasses the first-class-use
// check of the uniqueness checker. Entry functions receive host-owned (shared) arguments, so FBIP in-place
// updates on a "!" entry parameter would write into host objects. The resolvable names are exactly
// xa-export-names-for (the (export ...) set, else every non-def- function), so reject unique params there.
func xaCheckJitExportUniq(mod any) any {
	_ok := xaJitExportUniqLoop(xaExportNamesFor(mod), xaCmodUtbl(mod))
	return mod
}

// Emit `(name-ptr, closure-ptr, arity)` triples for `xa_exports_table` without a trailing terminator.
func xaEmitDataExportsBody(names any, mod any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		fname := alHead(names)
		frec := alTail(xaSbGet(fname, xaCmodXcmfuns(mod)))
		fid := alHead(frec)
		arity := nth(1, frec)
		clbl := xaCloLblOf(fid, fname, mod)
		elbl := xaObjSym("xen_", fid, mod)
		return xaAsm(
			acc,
			quadLabel(elbl),
			quadLabel(clbl),
			quadData(arity),
			xaEmitDataExportsBody(alTail(names), mod),
		)
	}
}

// Emit the three-qword zero terminator closing an exports or profiling table.
func xaEmitExportsTermOnto(acc any) any {
	return xaAsm(acc, quadData(0), quadData(0), quadData(0))
}

// Emit the 24-byte exports terminator carrying the in-bounds `BTBL` sentinel (`1112817986`) in its second qword.
func xaEmitExportsBtblTermOnto(acc any) any {
	return xaAsm(acc, quadData(0), quadData(1112817986), quadData(0))
}

// Parse an unsigned decimal integer from `s` starting at `i` until delimiter byte `end-ch`, returning `nil` on mismatch.
func xaParseUintUntil(s any, i any, n any, endCh any, acc any, gotP any) any {
	if (i >= n) {
		return nil
	} else {
		c := alAt(s, i)
		if alEqual(c, endCh) {
			if alTruthy(gotP) {
				return acc
			} else {
				return nil
			}
		} else if ((c >= 48) && (c <= 57)) {
			return xaParseUintUntil(
				s,
				alWrap((i + 1)),
				n,
				endCh,
				alWrap((alWrap((acc * 10)) + alWrap((c - 48)))),
				true,
			)
		} else {
			return nil
		}
	}
}

// Extract the owning function id encoded in a lifted-lambda closure label (`<objpfx>xclo_lam_f<fid>_*`), or `nil`.
func xaParseLamBtblFid(lbl any, objpfx any) any {
	pl := alLen(objpfx)
	n := alLen(lbl)
	if ((n >= alWrap((pl + 12))) &&
		((pl == 0) || alTruthy(stringEqAt(lbl, 0, objpfx))) &&
		alTruthy(stringEqAt(lbl, pl, "xclo_lam_f"))) {
		return xaParseUintUntil(lbl, alWrap((pl + 10)), n, 95, 0, nil)
	} else {
		return nil
	}
}

// Emit `BTBL` entries mapping lifted-lambda closure labels to their owning function's name symbol,
// plus a `name = 0` barrier entry before trailing top-level lambdas in non-XAO builds.
func xaEmitDataLamBtblLoop(items any, mod any, acc any) any {
	if (items == nil) {
		return acc
	} else {
		it := alHead(items)
		if (pairp(it) && alEqual(alHead(it), 0) && pairp(alTail(it)) && stringp(nth(1, it))) {
			clbl := nth(1, it)
			if alEqual(clbl, "xa_bt_top_bar_mark") {
				return xaAsm(
					acc,
					quadData(1),
					quadData(0),
					quadLabel("xa_bt_top_bar"),
					xaEmitDataLamBtblLoop(alTail(items), mod),
				)
			} else {
				fid := xaParseLamBtblFid(clbl, xaCmodXcmobjpfx(mod))
				if (fid == nil) {
					return xaEmitDataLamBtblLoop(alTail(items), mod, acc)
				} else {
					elbl := xaObjSym("xen_", fid, mod)
					return xaAsm(
						acc,
						quadLabel(elbl),
						quadLabel(clbl),
						quadData(0),
						xaEmitDataLamBtblLoop(alTail(items), mod),
					)
				}
			}
		} else {
			return xaEmitDataLamBtblLoop(alTail(items), mod, acc)
		}
	}
}

// Emit `(name-ptr, call-count, cycle-total)` profiling table entries (`xpc_*_c`/`xpc_*_t`) for every module function.
func xaEmitDataProfLoop(names any, mod any, acc any) any {
	if (names == nil) {
		return xaEmitExportsTermOnto(acc)
	} else {
		fname := alHead(names)
		frec := alTail(xaSbGet(fname, xaCmodXcmfuns(mod)))
		fid := alHead(frec)
		elbl := xaObjSym("xen_", fid, mod)
		clbl := xaCat3("xpc_", alStr(fid), "_c")
		tlbl := xaCat3("xpc_", alStr(fid), "_t")
		return xaAsm(
			acc,
			quadLabel(elbl),
			label(clbl),
			quadData(0),
			label(tlbl),
			quadData(0),
			xaEmitDataProfLoop(alTail(names), mod),
		)
	}
}

// Emit the aligned `xa_prof_table` symbol (empty single-zero word when `--profile` is disabled).
func xaEmitDataProfTable(mod any, acc any) any {
	b0 := xaAsm(acc, align8())
	b1 := xaAsm(b0, label("xa_prof_table"))
	if (xaCmodXcmprof(mod) == nil) {
		return xaAsm(b1, quadData(0))
	} else {
		return xaEmitDataProfLoop(xaCmodXcmfunord(mod), mod, b1)
	}
}

// Read whole literal qword records; a relocation or any other directive ends the run.
func xaAirPoolQwords(xs any, words any) any {
	if (pairp(xs) && alEq(caar(xs), 46) && numberp(alHead(alTail(alHead(xs))))) {
		return xaAirPoolQwords(alTail(xs), alCons(alHead(alTail(alHead(xs))), words))
	} else {
		return alCons(words, xs)
	}
}

// Compare full payloads after the first-word lookup: distinct tables can share the same first word.
func xaAirPoolQwordsFind(words any, bucket any) any {
	if (bucket == nil) {
		return nil
	} else if alEqual(words, caar(bucket)) {
		return cdar(bucket)
	} else {
		return xaAirPoolQwordsFind(words, alTail(bucket))
	}
}

// Move one already-validated literal run onto the reversed output.
func xaAirPoolQwordsCopy(xs any, end any, acc any) any {
	if alEq(xs, end) {
		return acc
	} else {
		return xaAirPoolQwordsCopy(alTail(xs), end, alCons(alHead(xs), acc))
	}
}

// Pool large backend-generated numeric constants, leaving addresses, strings, boxed data and mutable globals alone.
// Both native backends emit an align8/xb*_dr_ label/qword run for an address of an immutable raw data literal.
func xaAirPoolRawDataLoop(xs any, table any, aliases any, acc any) any {
	if (xs == nil) {
		return alCons(aliases, acc)
	} else {
		f := alHead(xs)
		lab := alHead(alTail(xs))
		nm := func() any { if alEq(alHead(lab), 0) { return alHead(alTail(lab)) }; return nil }()
		body := alTail(alTail(xs))
		if (alEq(alHead(f), 50) &&
			stringp(nm) &&
			(alTruthy(stringEqAt(nm, 0, "xbx_dr_")) || alTruthy(stringEqAt(nm, 0, "xba_dr_"))) &&
			alEq(caar(body), 46)) {
			run := xaAirPoolQwords(body, nil)
			words := alHead(run)
			rest := alTail(run)
			acc1 := alCons(lab, alCons(f, acc))
			if ((xaListLen(words) >= 16) && ((rest == nil) || alEq(caar(rest), 50) || alEq(caar(rest), 0))) {
				key := alHead(alTail(alHead(body)))
				bucket := alGet(table, key)
				canon := xaAirPoolQwordsFind(words, bucket)
				if (canon == nil) {
					return xaAirPoolRawDataLoop(
						rest,
						alPut(table, key, alCons(alCons(words, nm), bucket)),
						aliases,
						xaAirPoolQwordsCopy(body, rest, acc1),
					)
				} else {
					return xaAirPoolRawDataLoop(
						rest,
						table,
						alPut(aliases, canon, alCons(lab, alGet(aliases, canon))),
						alCons(f, acc),
					)
				}
			} else {
				return xaAirPoolRawDataLoop(rest, table, aliases, xaAirPoolQwordsCopy(body, rest, acc1))
			}
		} else {
			return xaAirPoolRawDataLoop(alTail(xs), table, aliases, alCons(f, acc))
		}
	}
}

// Bind every original relocation target at its canonical payload. Put aliases before the canonical label so the
// canonical symbol still spans the full record in object symbol tables.
func xaAirPoolRawDataAliases(xs any, aliases any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		f := alHead(xs)
		more := func() any { if alEq(alHead(f), 0) { return alGet(aliases, alHead(alTail(f))) }; return nil }()
		return xaAirPoolRawDataAliases(alTail(xs), aliases, xaRevPrepend(more, alCons(f, acc)))
	}
}

// Convert reversed data IR to forward order, sharing raw runtime constants without changing code or relocations.
func xaAirPoolRawData(xs any) any {
	r := xaAirPoolRawDataLoop(reverse(xs), map[any]any{}, map[any]any{}, nil)
	aliases := alHead(r)
	if (alLen(aliases) == 0) {
		return reverse(xs)
	} else {
		return xaAirPoolRawDataAliases(alTail(r), aliases, nil)
	}
}

// Assemble user data, optionally pooling native AOT runtime constants before relocation layout.
func xaBuildUserDataOpts(mod any, poolP any) any {
	rbigs := reverse(xaCmodXcmbigord(mod))
	rsyms := reverse(xaCmodXcmsymord(mod))
	d0 := xaAsm(nil, label("xa_user_globals_start"))
	d1 := xaAsm(d0, label("xa_const_globals_start"))
	d2 := xaEmitDataBigslots(rbigs, mod, d1)
	d3 := xaEmitDataQuoslots(reverse(xaCmodXcmquos(mod)), mod, d2)
	d4 := xaEmitDataSymslots(rsyms, mod, d3)
	d4b := xaAsm(d4, label("xa_const_globals_end"))
	d4c := xaAsm(d4b, label("xa_mut_globals_start"))
	d4d := xaEmitDataGlobs(reverse(xaCmodXcmglobord(mod)), mod, d4c)
	d4e := xaAsm(d4d, label("xa_mut_globals_end"))
	d5 := xaAsm(d4e, label("xa_user_globals_end"))
	d6 := xaEmitDataSymstrs(rsyms, mod, d5)
	d7 := xaEmitDataBigstrs(rbigs, mod, d6)
	d8 := xaEmitDataStrs(reverse(xaCmodXcmstrord(mod)), mod, d7)
	d8b := xaRevPrepend(
		func() any { if alTruthy(poolP) { return xaAirPoolRawData(xaCmodXcmdata(mod)) }; return reverse(xaCmodXcmdata(mod)) }(),
		d8,
	)
	d9 := xaEmitDataFnclos(xaCmodXcmfunord(mod), mod, d8b)
	d10 := xaAsm(d9, label("xa_exports_table"))
	expnames := xaExportNamesFor(mod)
	__th_1 := d10
	__th_2 := xaEmitDataExportsBody(expnames, mod, __th_1)
	__th_3 := xaEmitExportsBtblTermOnto(__th_2)
	__th_4 := xaEmitDataExportsBody(xaCmodXcmfunord(mod), mod, __th_3)
	__th_5 := xaEmitDataLamBtblLoop(xaCmodXcmdata(mod), mod, __th_4)
	__th_6 := xaEmitExportsTermOnto(__th_5)
	__th_7 := xaEmitDataProfTable(mod, __th_6)
	return reverse(__th_7)
}

// Preserve the original data layout for JIT and other emitters not using the portable AOT constant pool.
func xaBuildUserData(mod any) any {
	return xaBuildUserDataOpts(mod, nil)
}

// Select pooling only for native AOT finalization; code and labels have all been collected at this point.
func xaBuildUserDataPooled(mod any) any {
	return xaBuildUserDataOpts(mod, true)
}

// Run either `-O2` or standard `-O1` IR peephole optimization on a function's instruction list.
func xaPeepholeForMod(insts any, mod any) any {
	if alTruthy(xaCmodO2P(mod)) {
		return xaPeepholeO2(insts)
	} else {
		return xaPeephole(insts)
	}
}

// Split a list into its first `k` elements and remaining tail for parallel chunk partitioning.
func xaTakeDrop(xs any, k any, acc any) any {
	if ((k <= 0) || (xs == nil)) {
		return alCons(reverse(acc), xs)
	} else {
		return xaTakeDrop(alTail(xs), (k - 1), alCons(alHead(xs), acc))
	}
}

// Fast-clear the module's code buffer (`car`) without rebuilding the outer `cmod` tuple during parallel chunk compilation.
func xaParResetCode(mod any) any {
	return alCons(nil, alTail(mod))
}

// Extract string-named label definitions and chunk-relative offsets from a compiled instruction sequence.
func xaParCollectStrDefs(insts any, tbl any, acc any) any {
	if (insts == nil) {
		return acc
	} else {
		ins := alHead(insts)
		if (alHead(ins) == 0) {
			lbl := nth(1, ins)
			if stringp(lbl) {
				addr := xaSbGetVal(lbl, tbl)
				if (addr == nil) {
					return xaParCollectStrDefs(alTail(insts), tbl, acc)
				} else {
					return xaParCollectStrDefs(alTail(insts), tbl, alCons(alCons(lbl, addr), acc))
				}
			} else {
				return xaParCollectStrDefs(alTail(insts), tbl, acc)
			}
		} else {
			return xaParCollectStrDefs(alTail(insts), tbl, acc)
		}
	}
}

// Stream one numeric worker function and collect named definitions from its layout events, not a third IR walk.
func xaParStreamFn(insts0 any, sst any, sdefs any) any {
	insts := xaX64CompactTcStores(insts0)
	pos := alHead(sst)
	gtbl := nth(1, sst)
	acc := nth(2, sst)
	p1 := xaStreamPass1AlignFn(insts, pos, 0, nil, 0)
	if (p1 == nil) {
		out := xaStreamAddFnIr(insts, 0, sst)
		return alCons(out, xaParCollectStrDefs(insts, nth(1, out), sdefs))
	} else {
		nlbls := nth(3, p1)
		if (nlbls == 0) {
			return alCons([]any{alHead(p1), gtbl, xaStreamFnPass2Loop(insts, pos, gtbl, nil, nil, acc)}, sdefs)
		} else {
			evts := reverse(nth(2, p1))
			usemap := (nlbls > 8)
			ltbl := func() any { if alTruthy(usemap) { return map[any]any{} }; return nil }()
			lay := func() any {
				if alTruthy(nth(4, p1)) {
					tbla := func() any { if alTruthy(usemap) { return xaBuildTblaMap(evts, map[any]any{}) }; return xaBuildTblaAlist(evts, nil) }()
					rel := xaRelaxFnEvents(evts, pos, 0, tbla, usemap, gtbl, ltbl, nil)
					return alCons(alWrap((alHead(rel) + nth(1, p1))), alTail(rel))
				} else {
					tp := xaApplyEvtsNobr(evts, 0, usemap, gtbl, ltbl)
					return []any{alHead(p1), alHead(tp), alTail(tp), nil}
				}
			}()
			g1 := nth(1, lay)
			a1 := xaStreamFnPass2Loop(insts, pos, g1, nth(2, lay), nth(3, lay), acc)
			return alCons([]any{alHead(lay), g1, a1}, xaParAddEventDefs(evts, g1, sdefs))
		}
	}
}

// Export only named labels, in reverse definition order matching the worker's original IR walk.
func xaParAddEventDefs(evts any, tbl any, acc any) any {
	if (evts == nil) {
		return acc
	} else {
		ev := alHead(evts)
		if (pairp(ev) && ((alHead(ev) & 63) == 0)) {
			lbl := alTail(alTail(ev))
			if stringp(lbl) {
				return xaParAddEventDefs(alTail(evts), tbl, alCons(alCons(lbl, alGet(tbl, lbl)), acc))
			} else {
				return xaParAddEventDefs(alTail(evts), tbl, acc)
			}
		} else {
			return xaParAddEventDefs(alTail(evts), tbl, acc)
		}
	}
}

// Pack a chunk's mixed byte-word/relocation accumulator into a compact `i64-vec` plus an indexed relocation list for fast worker transfer.
func xaParPackCacc(cacc any, revIdx any, pkFwd any, relsFwd any) any {
	if (cacc == nil) {
		return []any{revIdx, alVecFromList(pkFwd), relsFwd}
	} else {
		el := alHead(cacc)
		if pairp(el) {
			return xaParPackCacc(
				alTail(cacc),
				alWrap((revIdx + 1)),
				alCons(0, pkFwd),
				alCons(alCons(revIdx, el), relsFwd),
			)
		} else {
			return xaParPackCacc(alTail(cacc), alWrap((revIdx + 1)), alCons(el, pkFwd), relsFwd)
		}
	}
}

// Prepend `n` single-byte `nop` (0x90) instructions to 16-byte-align a parallel code chunk.
func xaPushNops(n any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		return xaPushNops(alWrap((n - 1)), alCons(xaPk1(144), acc))
	}
}

// Relocate a worker chunk's label definitions by adding `chunk-vbase` into the global assembler label table.
func xaParShiftDefs(sdefs any, chunkVbase any, gtbl any) any {
	if (sdefs == nil) {
		return gtbl
	} else {
		d := alHead(sdefs)
		return xaParShiftDefs(
			alTail(sdefs),
			chunkVbase,
			xaLblPut(alHead(d), alWrap((chunkVbase + alTail(d))), gtbl),
		)
	}
}

// Unpack a worker's packed `i64-vec` and shift its relocations by `chunk-vbase` back into the master code accumulator.
func xaParUnpackPvec(pvec any, idx any, plen any, last any, rels any, chunkVbase any, acc any) any {
	if (idx >= plen) {
		return acc
	} else if ((!(rels == nil)) && (idx == alWrap((last - alHead(alHead(rels)))))) {
		el := alTail(alHead(rels))
		ref := alCons(alHead(el), alWrap((chunkVbase + alTail(el))))
		return xaParUnpackPvec(pvec, alWrap((idx + 1)), plen, last, alTail(rels), chunkVbase, alCons(ref, acc))
	} else {
		return xaParUnpackPvec(
			pvec,
			alWrap((idx + 1)),
			plen,
			last,
			rels,
			chunkVbase,
			alCons(alVecRef(pvec, idx), acc),
		)
	}
}

// Merge a worker's newly interned symbol/string/bignum entries into the master module intern table.
func xaParMergeInternMap(ord any, tbl any) any {
	if (ord == nil) {
		return tbl
	} else {
		it := alHead(ord)
		if (xaSbGet(alTail(it), tbl) == nil) {
			return xaParMergeInternMap(alTail(ord), xaSbPut(alTail(it), alHead(it), tbl))
		} else {
			return xaParMergeInternMap(alTail(ord), tbl)
		}
	}
}

// Push all elements of a vector onto the pre-interning traversal stack.
func xaParPushVec(v any, idx any, acc any) any {
	if (idx < 0) {
		return acc
	} else {
		return xaParPushVec(v, (idx - 1), alCons(alAt(v, idx), acc))
	}
}

// Pre-intern a `case` datum (string, bignum, or non-keyword symbol) into the master module before forking parallel workers.
func xaParPreinternCaseKey(k any, mod any) any {
	if (k == nil) {
		return mod
	} else if stringp(k) {
		return alTail(xaCmodInternStr(k, mod))
	} else if numberp(k) {
		if alTruthy(xaFixnumFits(k)) {
			return mod
		} else {
			return alTail(xaCmodInternBig(alStr(k), mod))
		}
	} else if symbolp(k) {
		low := stringDowncase(alStr(k))
		if (alEq(k, true) || alEqual(low, "else") || alEqual(low, "otherwise") || alEqual(low, "default")) {
			return mod
		} else {
			return alTail(xaCmodInternSym(low, mod))
		}
	} else {
		return mod
	}
}

// Pre-intern a list of `case` datums before parallel compilation.
func xaParPreinternCaseKeys(ks any, mod any) any {
	if (pairp(ks) == nil) {
		return mod
	} else {
		return xaParPreinternCaseKeys(alTail(ks), xaParPreinternCaseKey(alHead(ks), mod))
	}
}

// Pre-intern all datum keys of `case` clauses and push their clause bodies onto the pre-intern traversal stack.
func xaParPreinternCaseCls(cls any, mod any, stk any) any {
	if (pairp(cls) == nil) {
		return alCons(mod, stk)
	} else {
		cl := alHead(cls)
		if pairp(cl) {
			kh := alHead(cl)
			m1 := func() any { if pairp(kh) { return xaParPreinternCaseKeys(kh, mod) }; return xaParPreinternCaseKey(kh, mod) }()
			return xaParPreinternCaseCls(alTail(cls), m1, alCons(alTail(cl), stk))
		} else {
			return xaParPreinternCaseCls(alTail(cls), mod, stk)
		}
	}
}

// Classify a pair head for pre-interning: 1 for `quote`, 2 for `case`, else 0 (symbols are interned lowercased,
// so comparing the head symbol with `eq` matches the downcased-name test without building strings).
func xaParPreinternHead(hd any) any {
	if alEq(hd, alSym("quote")) {
		return 1
	} else if alEq(hd, alSym("case")) {
		return 2
	} else {
		return 0
	}
}

// Pre-intern one node; descend into its left child without consing it onto the traversal stack.
func xaParPreinternNode(cur any, rem any, mod any) any {
	if stringp(cur) {
		return xaParPreinternLoop(rem, alTail(xaCmodInternStr(cur, mod)))
	} else if numberp(cur) {
		if alTruthy(xaFixnumFits(cur)) {
			return xaParPreinternLoop(rem, mod)
		} else {
			return xaParPreinternLoop(rem, alTail(xaCmodInternBig(alStr(cur), mod)))
		}
	} else if pairp(cur) {
		hd := alHead(cur)
		tl := alTail(cur)
		name := xaParPreinternHead(hd)
		if (name == 1) {
			return xaParPreinternLoop(
				rem,
				func() any {
					if pairp(tl) {
						qv := alHead(tl)
						if stringp(qv) {
							return alTail(xaCmodInternStr(qv, mod))
						} else if numberp(qv) {
							if alTruthy(xaFixnumFits(qv)) {
								return mod
							} else {
								return alTail(xaCmodInternBig(alStr(qv), mod))
							}
						} else if (symbolp(qv) && (!(qv == nil)) && (!(alEq(qv, true)))) {
							return alTail(xaCmodInternSym(alStr(qv), mod))
						} else {
							return mod
						}
					} else {
						return mod
					}
				}(),
			)
		} else if ((name == 2) && pairp(tl)) {
			pr := xaParPreinternCaseCls(alTail(tl), mod, alCons(alHead(tl), rem))
			return xaParPreinternLoop(alTail(pr), alHead(pr))
		} else {
			return xaParPreinternNode(hd, alCons(tl, rem), mod)
		}
	} else if vecp(cur) {
		return xaParPreinternLoop(xaParPushVec(cur, (alLen(cur) - 1), rem), mod)
	} else {
		return xaParPreinternLoop(rem, mod)
	}
}

// Visit literals in source order so parallel workers share the same pre-assigned IDs.
func xaParPreinternLoop(stk any, mod any) any {
	if (stk == nil) {
		return mod
	} else {
		return xaParPreinternNode(alHead(stk), alTail(stk), mod)
	}
}

// Pre-intern literals across all module functions (including `--trace` wrappers) prior to 4-way parallel codegen.
func xaParPreinternDefuns(names any, mod any) any {
	if (names == nil) {
		return mod
	} else {
		fname := alHead(names)
		frec := alTail(xaSbGet(fname, xaCmodXcmfuns(mod)))
		tr := xaMaybeTraceFn(fname, nth(2, frec), nth(3, frec), mod)
		return xaParPreinternDefuns(alTail(names), xaParPreinternLoop([]any{alTail(tr)}, mod))
	}
}

// Merge parallel worker chunk outputs in `[idx, end-idx)` (relocated code/vecs, labels, cold IR, interned literals, data) into the master module.
func xaParMergeChunksRange(resVec any, idx any, endIdx any, mod1b any, vbase any, pos any, gtbl any, acc any, cold any, syms any, symord any, strs any, strord any, bigs any, bigord any, quos any, data any, keepVecP any) any {
	if (idx >= endIdx) {
		mod2 := xaCmodUpd(
			mod1b,
			_code,
			nil,
			_cold,
			cold,
			_id,
			(xaCmodXcmid(mod1b) + ((endIdx + 1) * 10000000)),
			_lams,
			nil,
			_syms,
			syms,
			_symord,
			symord,
			_strs,
			strs,
			_strord,
			strord,
			_bigs,
			bigs,
			_bigord,
			bigord,
			_quos,
			quos,
			_data,
			data,
		)
		return alCons(mod2, []any{pos, gtbl, acc})
	} else {
		cres := alAt(resVec, idx)
		cpos := nth(0, cres)
		plen := nth(1, cres)
		pvec := nth(2, cres)
		rels := nth(3, cres)
		sdefs := nth(4, cres)
		cvbase := alWrap((vbase + pos))
		gtbl1 := xaParShiftDefs(sdefs, cvbase, gtbl)
		acc1 := func() any { if alTruthy(keepVecP) { return func() any { if (plen == 0) { return acc }; return alCons([]any{pvec, plen, rels, cvbase}, acc) }() }; return xaParUnpackPvec(pvec, 0, plen, alWrap((plen - 1)), rels, cvbase, acc) }()
		cold1 := xaAppendFast(nth(5, cres), cold)
		csyms := nth(6, cres)
		cstrs := nth(7, cres)
		cbigs := nth(8, cres)
		syms1 := xaParMergeInternMap(csyms, syms)
		symord1 := xaAppendFast(csyms, symord)
		strs1 := xaParMergeInternMap(cstrs, strs)
		strord1 := xaAppendFast(cstrs, strord)
		bigs1 := xaParMergeInternMap(cbigs, bigs)
		bigord1 := xaAppendFast(cbigs, bigord)
		quos1 := xaAppendFast(nth(9, cres), quos)
		data1 := xaAppendFast(nth(10, cres), data)
		return xaParMergeChunksRange(
			resVec,
			alWrap((idx + 1)),
			endIdx,
			mod1b,
			vbase,
			alWrap((pos + cpos)),
			gtbl1,
			acc1,
			cold1,
			syms1,
			symord1,
			strs1,
			strord1,
			bigs1,
			bigord1,
			quos1,
			data1,
			keepVecP,
		)
	}
}

// Merge all parallel worker chunk outputs in `res-vec` into the master module.
func xaParMergeChunksOpts(resVec any, idx any, mod1b any, vbase any, pos any, gtbl any, acc any, cold any, syms any, symord any, strs any, strord any, bigs any, bigord any, quos any, data any, keepVecP any) any {
	return xaParMergeChunksRange(
		resVec,
		idx,
		alLen(resVec),
		mod1b,
		vbase,
		pos,
		gtbl,
		acc,
		cold,
		syms,
		symord,
		strs,
		strord,
		bigs,
		bigord,
		quos,
		data,
		keepVecP,
	)
}

// Whether `xa-o2-precheck-types-with` checks anything (it returns non-nil exactly then).
func xaO2PrecheckAppliesP(mod any) any {
	return (!(alTruthy(xaCmodNoTypecheckP(mod)) || alTruthy(xaTypTableEmptyP(xaCmodTyptbl(mod)))))
}

// Run a deferred frontend type check: `(o2pre mod mres)` (the `-O2` declared-type precheck) or `(gtyp names funs tops
// ft2 st0 msets wlim)` (the generic checker over the pre-strip bodies). Both only validate, raising on a type error, so
// this returns `t`.
func xaAirRunDeferredChk(chk any) any {
	if (chk == nil) {
		return true
	} else if alEq(alHead(chk), alSym("o2pre")) {
		_m := xaO2PrecheckTypesWith(nth(1, chk), nth(2, chk))
		return true
	} else {
		_g := xaGtypCheckModLim(
			nth(1, chk),
			nth(2, chk),
			nth(3, chk),
			nth(4, chk),
			nth(5, chk),
			nth(6, chk),
			nth(7, chk),
		)
		return true
	}
}

// Type-check declared annotations on the un-rewritten module before `-O2` transforms can simplify expressions away,
// reusing precomputed `mres-tbl` entries during fixparam inference.
func xaO2PrecheckTypesWith(mod any, mresTbl any) any {
	if (alTruthy(xaCmodNoTypecheckP(mod)) || alTruthy(xaTypTableEmptyP(xaCmodTyptbl(mod)))) {
		return nil
	} else {
		return xaInferTypesModOpts(xaInferFixparamsWith(mod, mresTbl), true, nil)
	}
}

// Dispatch AArch64 W^X JIT compilation to the AIR AArch64 backend.
// !caps: (!jit !io !try)
func xaCompileAirA64ToJit(forms any, symalist any, jitvbase any) any {
	return xaBeA64CompileJit(forms, symalist, jitvbase)
}

// Dispatch sandboxed AArch64 W^X JIT compilation to the AIR AArch64 backend.
// !caps: !io
func xaCompileAirA64ToJitSandbox(forms0 any, symalist any, jitvbase any, caps any) any {
	return xaBeA64CompileJitSandbox(forms0, symalist, jitvbase, caps)
}

// Dispatch x86-64 W^X JIT compilation to the AIR x86-64 backend.
// !caps: (!jit !io !try)
func xaCompileAirX64ToJit(forms any, symalist any, jitvbase any) any {
	return xaBeX64CompileJit(forms, symalist, jitvbase)
}

// Dispatch sandboxed x86-64 W^X JIT compilation to the AIR x86-64 backend.
// !caps: !io
func xaCompileAirX64ToJitSandbox(forms0 any, symalist any, jitvbase any, caps any) any {
	return xaBeX64CompileJitSandbox(forms0, symalist, jitvbase, caps)
}

// Find the JIT host's runtime architecture marker in its `rt_jit_symtab` alist: `air-a64` (AArch64 takes precedence
// if both markers are present), `air-x64`, or nil when the table carries neither marker. `xa-jit-sym-skip` with the
// marker lengths 13 and 17 (mask 139264) jumps between the only entries a marker name could match.
func xaJitHostKind(symalist any, airX64P any) any {
	c := xaJitSymSkip(symalist, 139264)
	if (c == nil) {
		if alTruthy(airX64P) {
			return alSym("air-x64")
		} else {
			return nil
		}
	} else if alEqual(alHead(alHead(c)), "__xa_arch_a64") {
		return alSym("air-a64")
	} else if alEqual(alHead(alHead(c)), "__xa_arch_x64_air") {
		return xaJitHostKind(alTail(c), true)
	} else {
		return xaJitHostKind(alTail(c), airX64P)
	}
}

// Embedded-stdlib functions a demand-compiled `--jit-aln` unit keeps as roots: every hook the whole-program JIT
// shake keeps (`xa-shake-mod`), the variadic `apply` proper-list guard, and the AIR builds' hook-mask roots
// (`xa-air-std-roots`), since lowering may call them by label; a root the program does not define is ignored.
func xaJitAlnStdRoots(mod any, uforms any) any {
	aot := xaAirStdRoots(nil, xaAirNeededHookMask(uforms, nil, nil), xaCmodTraceFn(mod))
	return alCons("xa-std-proper-list-p", alCons("xa-std-parse-lisp", alCons("xa-std-format-sexp", alCons("xa-std-format-program", alCons("xa-std-sort-keys", alCons("xa-std-f64-parse", aot))))))
}

// Restrict a fully checked JIT module to the functions reachable from `entry`, the top-level forms and the stdlib
// roots (BFS over the call graph, as AIR builds shake); lowering and codegen then see only the kept functions.
func xaJitAlnDemandShake(mod any, uforms any, entry any) any {
	r0 := xaShakeSeedNames(xaJitAlnStdRoots(mod, uforms), xaCmodXcmfuns(mod), nil, nil)
	return xaShakeModFinish(mod, []any{entry}, r0)
}

// True when the module declares an `extern-c` or `export-c` binding. The x86-64 JIT host links no FFI runtime, so such
// a unit keeps the whole-program compile and fails exactly as it does, unreachable FFI calls included.
func xaJitAlnFfiP(mod any) any {
	ffi := xaCmodFfi(mod)
	return (pairp(ffi) && ((!(alHead(ffi) == nil)) || (!(alTail(ffi) == nil))))
}

// Scan instructions `i..n-1` of one AIR block: nil on a `call.ext`/`call.ext.raw` (an FFI call the JIT cannot link),
// else `need` extended with the name of every `call.rt` runtime target.
func xaJitAlnScanInsts(insts any, i any, n any, need any) any {
	if (i >= n) {
		return need
	} else {
		ins := xaAirVInstAt(insts, i)
		op := xaAirInstOp(ins)
		if (alEqual(op, "call.ext") || alEqual(op, "call.ext.raw")) {
			return nil
		} else if alEqual(op, "call.rt") {
			a0 := alHead(xaAirInstArgs(ins))
			nm := func() any { if (pairp(a0) && alEq(alHead(a0), alSym("imm-sym"))) { return nth(1, a0) }; return nil }()
			return xaJitAlnScanInsts(
				insts,
				alWrap((i + 1)),
				n,
				func() any { if (stringp(nm) && (!(alHas(need, nm)))) { return alPut(need, nm, true) }; return need }(),
			)
		} else {
			return xaJitAlnScanInsts(insts, alWrap((i + 1)), n, need)
		}
	}
}

// Scan blocks `i..n-1` of one AIR function with `xa-jit-aln-scan-insts` (nil stays nil).
func xaJitAlnScanBlks(blks any, i any, n any, need any) any {
	if (need == nil) {
		return nil
	} else if (i >= n) {
		return need
	} else {
		insts := xaAirBlkInsts(xaAirVBlkAt(blks, i))
		return xaJitAlnScanBlks(
			blks,
			alWrap((i + 1)),
			n,
			xaJitAlnScanInsts(insts, 0, xaAirVNinsts(insts), need),
		)
	}
}

// Scan every function of a lowered AIR module: the set of `call.rt` target names, or nil on an FFI call.
func xaJitAlnScanFns(fns any, need any) any {
	if (need == nil) {
		return nil
	} else if (fns == nil) {
		return need
	} else {
		blks := xaAirFnBlocks(alHead(fns))
		return xaJitAlnScanFns(alTail(fns), xaJitAlnScanBlks(blks, 0, xaAirVNblks(blks), need))
	}
}

// `vec` or `map` when quoted datum `qv` is a cons headed by the `__xa_vec_lit` / `__xa_map_lit` literal tag that
// `xa-init-build-qval` decodes, else nil.
func xaJitAlnQtag(qv any) any {
	if (pairp(qv) && symbolp(alHead(qv))) {
		s := alStr(alHead(qv))
		if alEqual(s, "__xa_vec_lit") {
			return alSym("vec")
		} else if alEqual(s, "__xa_map_lit") {
			return alSym("map")
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Push the elements of a quoted list spine and its tail onto `stk`, stopping like `xa-qpair-split` at a cell headed
// by a literal tag (the init builder decodes that tail as a vector or map literal).
func xaJitAlnQspine(xs any, stk any) any {
	if (!pairp(xs)) {
		return alCons(xs, stk)
	} else if (!(xaJitAlnQtag(xs) == nil)) {
		return alCons(xs, stk)
	} else {
		return xaJitAlnQspine(alTail(xs), alCons(alHead(xs), stk))
	}
}

// Push the entries of a quoted map literal's pair list onto `stk`, or `bad` unless it is a proper list whose every
// entry builds a cons (`rt_b_map_from_pairs` raises "Expected pair" at JIT init on anything else; conservative).
func xaJitAlnQmapEntries(pairs any, stk any) any {
	if (pairs == nil) {
		return stk
	} else if (!pairp(pairs)) {
		return alSym("bad")
	} else if ((!pairp(alHead(pairs))) || (!(xaJitAlnQtag(alHead(pairs)) == nil))) {
		return alSym("bad")
	} else {
		return xaJitAlnQmapEntries(alTail(pairs), alCons(alHead(pairs), stk))
	}
}

// True when every quoted datum on `stk` (normalized as `xa-cmod-add-quote` receives it) builds at JIT init without
// error: the atoms `xa-init-build-qval` accepts, proper `__xa_vec_lit` element lists, list spines and map literals
// whose entries are conses. Anything else is reported unsafe.
func xaJitAlnQvOkP(stk any) any {
	if (stk == nil) {
		return true
	} else {
		qv := alHead(stk)
		rest := alTail(stk)
		if ((qv == nil) || numberp(qv) || stringp(qv) || symbolp(qv) || f64p(qv)) {
			return xaJitAlnQvOkP(rest)
		} else if (!pairp(qv)) {
			return nil
		} else {
			__xar_case_k := xaJitAlnQtag(qv)
			switch __xar_case_k {
			case alSym("vec"):
				if (xaChkPlen(alTail(qv), 0) < 0) {
					return nil
				} else {
					return xaJitAlnQvOkP(xaAppendFast(alTail(qv), rest))
				}
			case alSym("map"):
				s2 := xaJitAlnQmapEntries(alTail(qv), rest)
				if alEq(s2, alSym("bad")) {
					return nil
				} else {
					return xaJitAlnQvOkP(s2)
				}
			default:
				return xaJitAlnQvOkP(xaJitAlnQspine(qv, rest))
			}
		}
	}
}

// True when elements `i..n-1` of a typed-vector data payload are all fixnums.
func xaJitAlnTvecLoop(v any, i any, n any) any {
	if (i >= n) {
		return true
	} else if alTruthy(func() any {
		x := alVecRef(v, i)
		return alAnd(numberp(x), func() any { return xaFixnumFits(x) })
	}()) {
		return xaJitAlnTvecLoop(v, alWrap((i + 1)), n)
	} else {
		return nil
	}
}

// True when every data item of a lowered module (`(label kind payload)`) is one the x86-64 backend emits and the JIT
// init builds without error: quoted pair/vector/map literals pass `xa-jit-aln-qv-ok-p`, typed-vector payloads are nil
// or vectors of fixnums, and other kinds never fail.
func xaJitAlnDataOkP(items any) any {
	if (items == nil) {
		return true
	} else {
		it := alHead(items)
		kind := nth(1, it)
		payload := nth(2, it)
		ok := func() any {
			if (alEqual(kind, "pair") || alEqual(kind, "vec") || alEqual(kind, "map")) {
				return xaJitAlnQvOkP([]any{xaBeX64NormQval(payload)})
			} else if (alEqual(kind, "u8-vec") || alEqual(kind, "i32-vec") || alEqual(kind, "i64-vec")) {
				return alOr(
					(payload == nil),
					func() any {
						return alAnd(vecp(payload), func() any { return xaJitAlnTvecLoop(payload, 0, alLen(payload)) })
					},
				)
			} else {
				return true
			}
		}()
		if alTruthy(ok) {
			return xaJitAlnDataOkP(alTail(items))
		} else {
			return nil
		}
	}
}

// True when the whole module, lowered for diagnostics, holds something whose codegen, linking or init could fail:
// an FFI call, a `call.rt` target missing from the host JIT symbol table, or quoted/typed-vector data the init could
// reject. Such a unit keeps the whole-program compile, so unreachable code fails exactly as it does there.
func xaJitAlnWholeP(hmod any, symalist any) any {
	need := xaJitAlnScanFns(xaAirModFuncs(hmod), map[any]any{})
	if (need == nil) {
		return true
	} else if (!alTruthy(xaJitAlnDataOkP(xaAirModData(hmod)))) {
		return true
	} else if (alLen(need) == 0) {
		return nil
	} else {
		return (!(alLen(xaJitExtTable(symalist, need)) == alLen(need)))
	}
}

// Demand-driven x86-64 compile of the top-level `--jit-aln <file> --call <entry>` unit: every front-end, lowering,
// codegen, link and init diagnostic of the whole program fires as in the whole-program compile (`xa-jit-aln-canon`).
// After user macro expansion the overlapped pipeline (`xa-jit-aln-overlap`) runs; if it raises anything, the
// backend's whole-program JIT front end and the canonical demand compile run instead, outside the trap, so every
// error (and which error wins) is exactly the canonical one. User macros are pure (sandboxed expanders), so the
// fallback may expand them again.
// !caps: (!jit !io !try)
func xaJitAlnCompileX64(forms any, symalist any, jitvbase any, entry any) any {
	upm := xaExpandUserMacrosPm(forms, nil, nil)
	uforms := alHead(upm)
	pm := alTail(upm)
	embed := alOr(xaFormsUseStdP([]any{uforms}), func() any { return xaAirRestApplyPlpP(uforms) })
	r := xaTry(
		func() any {
			return xaJitAlnOverlap(uforms, embed, symalist, jitvbase, entry, pm)
		},
	)
	if alEqual(alAt(r, 0), alSym("ok")) {
		return alAt(r, 1)
	} else {
		fr := xaBeX64JitFrontend(forms)
		return xaJitAlnCanon(alHead(fr), alTail(fr), symalist, jitvbase, entry)
	}
}

// Function count from which `xa-jit-x64-from-cmod` fans its optimizer and codegen out over the worker pool
// (`xa-air-opt-hl-fns`, `xa-be-x64-jit-compile-irs`). A parallel map nested in a pool task runs inline, so a module
// this large compiles on the calling thread after the overlapped checks rather than inside one of their tasks (the
// checks themselves, and the diagnostics lowering, are single-threaded).
func xaJitAlnParMin() any {
	return 24
}

// W^X JIT entry the runtime looks up by name: compile user forms into a relocatable code/data payload at `jitvbase`
// with the AIR backend matching the host runtime's architecture marker; raises when the host carries no marker.
// !caps: (!jit !io !try)
func xaJitCompile(forms any, symalist any, jitvbase any) any {
	__xar_case_k := xaJitHostKind(symalist, nil)
	switch __xar_case_k {
	case alSym("air-a64"):
		return xaBeA64CompileJit(forms, symalist, jitvbase)
	case alSym("air-x64"):
		return xaJitX64Compile(forms, symalist, jitvbase)
	default:
		panic("xa-jit-compile: the JIT host runtime carries no architecture marker")
	}
}

// W^X JIT entry `rt_w2s_jit_cli_exec` alone calls (out of band, by export name) for the top-level
// `--jit-aln <file> --call <entry>` unit; nested `xa-jit-call` compiles and source forms cannot reach it. The x86-64
// backend compiles only what `entry` and the top-level forms reach (`xa-jit-aln-compile-x64`); AArch64 compiles the
// whole program.
// !caps: (!jit !io !try)
func xaJitCompileDemand(forms any, symalist any, jitvbase any, entry any) any {
	__xar_case_k := xaJitHostKind(symalist, nil)
	switch __xar_case_k {
	case alSym("air-a64"):
		return xaBeA64CompileJit(forms, symalist, jitvbase)
	case alSym("air-x64"):
		if (stringp(entry) && (alLen(entry) > 0)) {
			return xaJitAlnCompileX64(forms, symalist, jitvbase, entry)
		} else {
			return xaJitX64Compile(forms, symalist, jitvbase)
		}
	default:
		panic("xa-jit-compile: the JIT host runtime carries no architecture marker")
	}
}

// Sandbox source shape/cost guard. Compilation runs before fuel applies and the compiler recurses over the
// source shape, so hostile sources could (a) overflow the native stack of the host/daemon (nested ~10^5
// deep, one list ~10^5 wide, or a few hundred wide levels whose pending cdr frames add up) or (b) burn
// minutes of compile CPU in super-linear paths: n-ary + - * (quadratic desugaring, ~0.6 s at 1024 args),
// nested lambdas (closure conversion ~cubic in the nesting depth, ~20 s at depth 250) and lambdas that
// capture many variables (~0.14 ms per captured reference per enclosing lambda, ~10 s at 2000 x 24).
// Iterative walk (explicit stack of (form depth lambda-ctx)); every list element sits one level below its
// list (quoted data counts too). Limits: nesting depth 256, 2048 elements per list, 10000 list elements in
// total, lambda nesting depth 24, sum over (+ - *) forms of (argument count)^2 <= 131072 (one 362-argument
// form), and a lambda-capture budget of 1500 (every symbol element inside a lambda, call heads included --
// captured variables can be called, `(v0) (v1) ...` --, counts once per enclosing lambda: an upper bound on
// the captured references). Worst-case compile time at the limits is
// ~0.5 s (many distinct quoted symbols dominate). The loop returns t or the error text.
func xaSbxPushKids(x any, d any, ld any, inq any, wlim any, n any, syms any, stk any) any {
	if pairp(x) {
		if (n >= wlim) {
			return "wide"
		} else {
			stk1 := func() any { if pairp(alHead(x)) { return alCons([]any{alHead(x), d, ld, inq}, stk) }; return stk }()
			syms1 := func() any { if symbolp(alHead(x)) { return (syms + 1) }; return syms }()
			return xaSbxPushKids(alTail(x), d, ld, inq, wlim, (n + 1), syms1, stk1)
		}
	} else {
		return []any{stk, n, syms}
	}
}

// Check whether a list form's head is a symbol matching `nm` for sandbox source shape/cost guards.
func xaSbxHeadIs(form any, nm any) any {
	if pairp(form) {
		hd := alHead(form)
		if symbolp(hd) {
			return alEqual(alStr(hd), nm)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Check whether a form is an n-ary `+`, `-`, or `*` expression subject to the quadratic argument budget.
func xaSbxArithHeadP(form any) any {
	if alTruthy(xaSbxHeadIs(form, "+")) {
		return true
	} else if alTruthy(xaSbxHeadIs(form, "-")) {
		return true
	} else {
		return xaSbxHeadIs(form, "*")
	}
}

// Return the canonical error message for sandbox sources exceeding nesting depth or list-element size limits.
func xaSbxMsgShape() any {
	return "Sandbox source too large (list nesting > 256, > 2048 elements per list or > 10000 in total)"
}

// Return the canonical error message for sandbox sources exceeding arithmetic, lambda-depth, or capture-budget limits.
func xaSbxMsgCost() any {
	return "Sandbox source too expensive to compile (n-ary + - * argument budget, lambda nesting > 24 or lambda capture budget exceeded)"
}

// Update total element count, quadratic arithmetic weight, and lambda-capture budget after expanding one list node.
func xaSbxStep(r any, form any, ld any, tot any, wtot any, lw any, maxd any) any {
	tot2 := (tot + nth(1, r))
	if (tot2 > 10000) {
		return xaSbxMsgShape()
	} else {
		argc := (nth(1, r) - 1)
		w2 := func() any { if alTruthy(xaSbxArithHeadP(form)) { return (wtot + (argc * argc)) }; return wtot }()
		lw2 := (lw + (ld * nth(2, r)))
		if (w2 > 131072) {
			return xaSbxMsgCost()
		} else if (lw2 > 1500) {
			return xaSbxMsgCost()
		} else {
			return xaSbxDepthLoop(alHead(r), maxd, tot2, w2, lw2)
		}
	}
}

// Iterative worklist checker enforcing nesting depth, list width, total size, lambda depth, and compile-cost budgets on sandbox input.
func xaSbxDepthLoop(stk any, maxd any, tot any, wtot any, lw any) any {
	if (stk == nil) {
		return true
	} else {
		top := alHead(stk)
		form := alHead(top)
		d := nth(1, top)
		ld := (nth(2, top) + func() any { if alTruthy(xaSbxHeadIs(form, "lambda")) { return 1 }; return 0 }())
		inq := alOr(nth(3, top), func() any { return xaSbxHeadIs(form, "quote") })
		if (d > maxd) {
			return xaSbxMsgShape()
		} else if (ld > 24) {
			return xaSbxMsgCost()
		} else {
			r := xaSbxPushKids(
				form,
				(d + 1),
				ld,
				inq,
				func() any { if alTruthy(inq) { return 4096 }; return 2048 }(),
				0,
				0,
				alTail(stk),
			)
			if stringp(r) {
				return xaSbxMsgShape()
			} else {
				return xaSbxStep(r, form, ld, tot, wtot, lw, maxd)
			}
		}
	}
}

// Validate sandbox source shape and compile-cost limits before running macro expansion or codegen.
func xaSbxCheckDepth(forms any) any {
	r := xaSbxDepthLoop([]any{[]any{forms, 0, 0, nil}}, 256, 0, 0, 0)
	if stringp(r) {
		panic(r)
	} else {
		return true
	}
}

// Sandbox JIT entry the runtime looks up by name: the hardened AIR sandbox compile (AST shape/cost limits, purity,
// capability isolation, fuel checks, no defmacro) for the host runtime's architecture, routed like `xa-jit-compile`.
// !caps: !io
func xaJitCompileSandbox(forms0 any, symalist any, jitvbase any, caps any) any {
	__xar_case_k := xaJitHostKind(symalist, nil)
	switch __xar_case_k {
	case alSym("air-a64"):
		return xaBeA64CompileJitSandbox(forms0, symalist, jitvbase, caps)
	case alSym("air-x64"):
		return xaBeX64CompileJitSandbox(forms0, symalist, jitvbase, caps)
	default:
		panic("xa-jit-compile-sandbox: the JIT host runtime carries no architecture marker")
	}
}

// Encode a 5-byte relative `jmp`/`call` in an XAO `.text` stream, emitting a 32-bit relocation when `lbl` is external.
func xaXaoTextRel5(opc any, lbl any, pos any, rem any, tbl any, chs any, defs any, rels any) any {
	if (!(alTruthy(xaSbHasP(lbl, tbl)))) {
		return xaXaoTextLoop(
			rem,
			(pos + 5),
			tbl,
			alCons(xaPk1U32(opc, 0), chs),
			defs,
			alCons(alCons((pos + 1), lbl), rels),
		)
	} else {
		return xaXaoTextLoop(rem, (pos + 5), tbl, xaEncRel5Raw(opc, lbl, pos, tbl, chs), defs, rels)
	}
}

// Encode a 6-byte conditional `jcc` in an XAO `.text` stream, deferring unresolved external labels to relocations.
func xaXaoTextJcc(cc any, lbl any, pos any, rem any, tbl any, chs any, defs any, rels any) any {
	if (!(alTruthy(xaSbHasP(lbl, tbl)))) {
		return xaXaoTextJccExt(cc, lbl, pos, rem, tbl, chs, defs, rels)
	} else {
		return xaXaoTextLoop(rem, (pos + 6), tbl, xaEncJccRaw(cc, lbl, pos, tbl, chs), defs, rels)
	}
}

// Emit a placeholder 6-byte `jcc rel32` instruction with an external `TEXT_REL32` relocation entry.
func xaXaoTextJccExt(cc any, lbl any, pos any, rem any, tbl any, chs any, defs any, rels any) any {
	ccnum := xaCcCode(cc)
	opc2 := (128 + ccnum)
	pk := xaPk2U32(15, opc2, 0)
	return xaXaoTextLoop(rem, (pos + 6), tbl, alCons(pk, chs), defs, alCons(alCons((pos + 2), lbl), rels))
}

// Encode a 7-byte RIP-relative `lea`/`mov` in an XAO `.text` stream, emitting a relocation when `lbl` is external.
func xaXaoTextRipop(opc any, r any, lbl any, pos any, rem any, tbl any, chs any, defs any, rels any) any {
	if (!(alTruthy(xaSbHasP(lbl, tbl)))) {
		return xaXaoTextRipopExt(opc, r, lbl, pos, rem, tbl, chs, defs, rels)
	} else {
		return xaXaoTextLoop(rem, (pos + 7), tbl, xaEncRipopRaw(opc, r, lbl, pos, tbl, chs), defs, rels)
	}
}

// Emit a placeholder 7-byte RIP-relative instruction with an external `TEXT_REL32` relocation entry.
func xaXaoTextRipopExt(opc any, r any, lbl any, pos any, rem any, tbl any, chs any, defs any, rels any) any {
	rex := xaRex(1, xaRegHi(r), 0, 0)
	mrm := xaModrm(0, xaRegLo(r), 5)
	pk := xaPk3U32(rex, opc, mrm, 0)
	return xaXaoTextLoop(rem, (pos + 7), tbl, alCons(pk, chs), defs, alCons(alCons((pos + 3), lbl), rels))
}

// Encode an 8/9-byte RIP-relative `movdqu` (op 180) in XAO `.text`, emitting a relocation when `lbl` is external.
func xaXaoTextMovdquXrip(xmm any, lbl any, pos any, rem any, tbl any, chs any, defs any, rels any) any {
	sz := func() any { if (xaRegHi(xaChkReg16(xmm, "movdqu-xrip")) == 1) { return 9 }; return 8 }()
	if (!(alTruthy(xaSbHasP(lbl, tbl)))) {
		return xaXaoTextLoop(
			rem,
			(pos + sz),
			tbl,
			xaEncMovdquXripExt(xmm, chs),
			defs,
			alCons(alCons((pos + (sz - 4)), lbl), rels),
		)
	} else {
		return xaXaoTextLoop(rem, (pos + sz), tbl, xaEncMovdquXripRaw(xmm, lbl, pos, tbl, chs), defs, rels)
	}
}

// Assemble relaxed code IR into an XAO `.text` chunk list, recording local symbol definitions and external 32-bit relocations.
func xaXaoTextLoop(insts any, pos any, tbl any, chs any, defs any, rels any) any {
	if (insts == nil) {
		return []any{pos, reverse(chs), reverse(defs), reverse(rels)}
	} else {
		ins := alHead(insts)
		rem := alTail(insts)
		op := alHead(ins)
		if alEqual(op, 0) {
			return xaXaoTextLbl(nth(1, ins), pos, rem, tbl, chs, defs, rels)
		} else if alEqual(op, 7) {
			return xaXaoTextRel5(233, nth(1, ins), pos, rem, tbl, chs, defs, rels)
		} else if alEqual(op, 9) {
			return xaXaoTextRel5(232, nth(1, ins), pos, rem, tbl, chs, defs, rels)
		} else if alEqual(op, 5) {
			return xaXaoTextJcc(nth(1, ins), nth(2, ins), pos, rem, tbl, chs, defs, rels)
		} else if alEqual(op, 15) {
			return xaXaoTextRipop(141, nth(1, ins), nth(2, ins), pos, rem, tbl, chs, defs, rels)
		} else if alEqual(op, 16) {
			return xaXaoTextRipop(139, nth(1, ins), nth(2, ins), pos, rem, tbl, chs, defs, rels)
		} else if alEqual(op, 17) {
			return xaXaoTextRipop(137, nth(2, ins), nth(1, ins), pos, rem, tbl, chs, defs, rels)
		} else if alEqual(op, 180) {
			return xaXaoTextMovdquXrip(nth(1, ins), nth(2, ins), pos, rem, tbl, chs, defs, rels)
		} else {
			sz := xaInstSize(ins, pos)
			nchs := xaEncInstRaw(ins, pos, tbl, chs)
			return xaXaoTextLoop(rem, (pos + sz), tbl, nchs, defs, rels)
		}
	}
}

// Record a string-named label's `.text` byte offset into the XAO symbol-definition list.
func xaXaoTextLbl(lbl any, pos any, rem any, tbl any, chs any, defs any, rels any) any {
	if stringp(lbl) {
		return xaXaoTextLoop(rem, pos, tbl, chs, alCons(alCons(lbl, pos), defs), rels)
	} else {
		return xaXaoTextLoop(rem, pos, tbl, chs, defs, rels)
	}
}

// Relax code IR at offset 0 and encode it into XAO `.text` chunks, definitions, and relocations.
func xaXaoEncTextChs(codeinsts any) any {
	rel := xaRelaxCodeChunk(codeinsts, 0, 0, nil)
	tbl := nth(1, rel)
	rcode := nth(2, rel)
	return xaXaoTextLoop(rcode, 0, tbl, nil, nil, nil)
}

// Encode XAO `.text` IR into `(length hex-string defs rels)` for text-format `XAO1` objects.
func xaXaoEncText(codeinsts any) any {
	r := xaXaoEncTextChs(codeinsts)
	return []any{nth(0, r), xaChunksToHexLoop(nth(1, r), nil), nth(2, r), nth(3, r)}
}

// Encode XAO `.text` IR into `(length raw-bytes defs rels)` for binary-format `XAO7` objects.
func xaXaoEncTextBin(codeinsts any) any {
	r := xaXaoEncTextChs(codeinsts)
	return []any{nth(0, r), xaChunksToBytes(nth(1, r)), nth(2, r), nth(3, r)}
}

// Assemble normalized data IR into XAO section chunks, recording label definitions and 64-bit pointer relocations.
func xaXaoDataLoop(insts any, pos any, chs any, defs any, rels any) any {
	if (insts == nil) {
		return []any{pos, reverse(chs), reverse(defs), reverse(rels)}
	} else {
		ins := alHead(insts)
		rem := alTail(insts)
		op := alHead(ins)
		if alEqual(op, 0) {
			return xaXaoDataLbl(nth(1, ins), pos, rem, chs, defs, rels)
		} else if alEqual(op, 47) {
			return xaXaoDataLoop(rem, (pos + 8), alCons(-8, chs), defs, alCons(alCons(pos, nth(1, ins)), rels))
		} else {
			sz := xaInstSize(ins, pos)
			nchs := xaEncInstRaw(ins, pos, nil, chs)
			return xaXaoDataLoop(rem, (pos + sz), nchs, defs, rels)
		}
	}
}

// Record a string-named label's data-section byte offset into the XAO symbol-definition list.
func xaXaoDataLbl(lbl any, pos any, rem any, chs any, defs any, rels any) any {
	if stringp(lbl) {
		return xaXaoDataLoop(rem, pos, chs, alCons(alCons(lbl, pos), defs), rels)
	} else {
		return xaXaoDataLoop(rem, pos, chs, defs, rels)
	}
}

// Normalize data IR and encode it into XAO data chunks, definitions, and 64-bit relocations.
func xaXaoEncDataChs(datainsts any) any {
	dnorm := xaNormInsts(datainsts)
	return xaXaoDataLoop(dnorm, 0, nil, nil, nil)
}

// Encode XAO data IR into `(length hex-string defs rels)` for text-format `XAO1` objects.
func xaXaoEncData(datainsts any) any {
	r := xaXaoEncDataChs(datainsts)
	return []any{nth(0, r), xaChunksToHexLoop(nth(1, r), nil), nth(2, r), nth(3, r)}
}

// Encode XAO data IR into `(length raw-bytes defs rels)` for binary-format `XAO7` objects.
func xaXaoEncDataBin(datainsts any) any {
	r := xaXaoEncDataChs(datainsts)
	return []any{nth(0, r), xaChunksToBytes(nth(1, r)), nth(2, r), nth(3, r)}
}

// XAO1 names are whitespace-delimited tokens: escape backslash, space, tab, LF, CR as \\ \s \t \n \r and the empty name as \e
// (tools/xa_xao_linker.aln xal-unesc-slice reverses it). Names without those characters are emitted unchanged.
func xaXaoEscRep(c any) any {
	if alEqual(c, 92) {
		return "\\\\"
	} else if alEqual(c, 32) {
		return "\\s"
	} else if alEqual(c, 9) {
		return "\\t"
	} else if alEqual(c, 10) {
		return "\\n"
	} else if alEqual(c, 13) {
		return "\\r"
	} else {
		return nil
	}
}

// Iteratively escape whitespace/backslash characters in an XAO1 symbol token.
func xaXaoEscLoop(s any, i any, n any, start any, acc any) any {
	if (i >= n) {
		return xaJoinRev(alCons(alSub(s, start, n), acc))
	} else {
		r := xaXaoEscRep(alAt(s, i))
		if (r == nil) {
			return xaXaoEscLoop(s, (i + 1), n, start, acc)
		} else {
			return xaXaoEscLoop(s, (i + 1), n, (i + 1), alCons(r, alCons(alSub(s, start, i), acc)))
		}
	}
}

// Escape a symbol name for whitespace-delimited `XAO1` records (encoding empty strings as `\e`).
func xaXaoEsc(s any) any {
	if alEqual(alLen(s), 0) {
		return "\\e"
	} else {
		return xaXaoEscLoop(s, 0, alLen(s), 0, nil)
	}
}

// Format `(sym . offset)` section definitions as `TEXT_DEF`/`GDATA_DEF`/`MDATA_DEF`/`CDATA_DEF` XAO1 lines.
func xaXaoFmtDefs(tag any, defs any, acc any) any {
	if (defs == nil) {
		return acc
	} else {
		d := alHead(defs)
		ln := xaCat5(tag, " ", xaXaoEsc(alHead(d)), " ", alCat(alStr(alTail(d)), "\n"))
		return xaXaoFmtDefs(tag, alTail(defs), alCons(ln, acc))
	}
}

// Format `(offset . sym)` relocations as `TEXT_REL32` or `CDATA_REL64` XAO1 lines.
func xaXaoFmtRels(tag any, rels any, acc any) any {
	if (rels == nil) {
		return acc
	} else {
		r := alHead(rels)
		ln := xaCat5(tag, " ", alStr(alHead(r)), " ", alCat(xaXaoEsc(alTail(r)), "\n"))
		return xaXaoFmtRels(tag, alTail(rels), alCons(ln, acc))
	}
}

// Format module exports as `EXPORT <name> <clbl> <elbl> <arity>` XAO1 lines.
func xaXaoFmtExports(names any, mod any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		fname := alHead(names)
		frec := alTail(xaSbGet(fname, xaCmodXcmfuns(mod)))
		fid := alHead(frec)
		arity := nth(1, frec)
		clbl := xaCloLblOf(fid, fname, mod)
		elbl := xaObjSym("xen_", fid, mod)
		p1 := xaCat4("EXPORT ", xaXaoEsc(fname), " ", xaXaoEsc(clbl))
		p2 := xaCat5(" ", xaXaoEsc(elbl), " ", alStr(arity), "\n")
		return xaXaoFmtExports(alTail(names), mod, alCons(alCat(p1, p2), acc))
	}
}

// Extract the byte offset of the synthetic `xbt_end` boundary label from `tdefs` and strip it from exported defs.
func xaXaoExtractUserTextEnd(defs any, lbl any, acc any) any {
	if (defs == nil) {
		return alCons(nil, reverse(acc))
	} else {
		d := alHead(defs)
		if alEqual(alHead(d), lbl) {
			return alCons(alTail(d), xaRevPrepend(acc, alTail(defs)))
		} else {
			return xaXaoExtractUserTextEnd(alTail(defs), lbl, alCons(d, acc))
		}
	}
}

// Format `BTBL <clbl> <elbl>` XAO1 lines for every module function (public and private `def-`).
func xaXaoFmtBtblFuns(names any, mod any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		fname := alHead(names)
		frec := alTail(xaSbGet(fname, xaCmodXcmfuns(mod)))
		fid := alHead(frec)
		clbl := xaCloLblOf(fid, fname, mod)
		elbl := xaObjSym("xen_", fid, mod)
		ln := xaCat5("BTBL ", xaXaoEsc(clbl), " ", xaXaoEsc(elbl), "\n")
		return xaXaoFmtBtblFuns(alTail(names), mod, alCons(ln, acc))
	}
}

// Format `BTBL <clbl> <elbl>` XAO1 lines for lifted-lambda closure labels owned by module functions.
func xaXaoFmtBtblLams(items any, mod any, acc any) any {
	if (items == nil) {
		return acc
	} else {
		it := alHead(items)
		if (pairp(it) && alEqual(alHead(it), 0) && pairp(alTail(it)) && stringp(nth(1, it))) {
			clbl := nth(1, it)
			fid := xaParseLamBtblFid(clbl, xaCmodXcmobjpfx(mod))
			if (fid == nil) {
				return xaXaoFmtBtblLams(alTail(items), mod, acc)
			} else {
				elbl := xaObjSym("xen_", fid, mod)
				ln := xaCat5("BTBL ", xaXaoEsc(clbl), " ", xaXaoEsc(elbl), "\n")
				return xaXaoFmtBtblLams(alTail(items), mod, alCons(ln, acc))
			}
		} else {
			return xaXaoFmtBtblLams(alTail(items), mod, acc)
		}
	}
}

// Conditionally format a `USER_TEXT_END <off>` XAO1 directive when a non-user tail boundary is recorded.
func xaXaoFmtUserTextEnd(ute any, acc any) any {
	if (ute == nil) {
		return acc
	} else {
		return alCons(xaCat3("USER_TEXT_END ", alStr(ute), "\n"), acc)
	}
}

// Pack a function's per-parameter uniqueness flags into a 60-bit fixnum bitmask for cross-module XAO metadata.
func xaXaoPuMask(pu any, idx any, acc any) any {
	if (pu == nil) {
		return acc
	} else {
		nacc := func() any { if ((idx < 60) && (!(alHead(pu) == nil))) { return (acc | alWrap(alShl(1, idx))) }; return acc }()
		return xaXaoPuMask(alTail(pu), (idx + 1), nacc)
	}
}

// Emit `UNIQ_EXPORT` XAO1 lines advertising exported functions that require unique (`!`) parameters.
func xaXaoFmtUniqExports(names any, utbl any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		fname := alHead(names)
		uhit := func() any {
			if (utbl == nil) {
				return nil
			} else {
				h1 := xaSbGet(fname, utbl)
				if (h1 == nil) {
					return xaSbGet(stringDowncase(fname), utbl)
				} else {
					return h1
				}
			}
		}()
		if ((uhit == nil) || (alTail(uhit) == nil)) {
			return xaXaoFmtUniqExports(alTail(names), utbl, acc)
		} else {
			umask := xaXaoPuMask(alHead(alTail(uhit)), 0, 0)
			if (umask > 0) {
				ln := xaCat5("UNIQ_EXPORT ", xaXaoEsc(stringDowncase(fname)), " ", alStr(umask), "\n")
				return xaXaoFmtUniqExports(alTail(names), utbl, alCons(ln, acc))
			} else {
				return xaXaoFmtUniqExports(alTail(names), utbl, acc)
			}
		}
	}
}

// Insertion-sort helper placing a `(key . val)` pair in lexicographical key order.
func xaXaoInsPairLoop[V any](p struct{ Head string; Tail V }, xs XaCompStrAlist[V], revpfx XaCompStrAlist[V]) XaCompStrAlist[V] {
	if ((xs == nil) || (xaStrCmp(alHead(p), alHead(alHead(xs))) <= 0)) {
		return xaRevPrepend(revpfx, alCons(p, xs))
	} else {
		return xaXaoInsPairLoop(p, alTail(xs), alCons(alHead(xs), revpfx))
	}
}

// Sort `(key . val)` pairs deterministically by key name so XAO metadata output is reproducible.
func xaXaoSortPairs[V any](xs XaCompStrAlist[V], acc XaCompStrAlist[V]) XaCompStrAlist[V] {
	if (xs == nil) {
		return acc
	} else {
		return xaXaoSortPairs(alTail(xs), xaXaoInsPairLoop(alHead(xs), acc, nil))
	}
}

// Collect `?xu <name>` cross-module checked uniqueness masks stored in the module's globals map.
func xaXaoCollectCheckedUniq(ks any, globs any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		if ((alLen(k) >= 6) && alEqual(alSub(k, 0, 5), " ?xu ")) {
			vhit := xaSbGet(k, globs)
			umask := func() any { if (vhit == nil) { return 0 }; return alTail(vhit) }()
			if (numberp(umask) && (umask > 0)) {
				return xaXaoCollectCheckedUniq(alTail(ks), globs, alCons(alCons(alSub(k, 5, alLen(k)), umask), acc))
			} else {
				return xaXaoCollectCheckedUniq(alTail(ks), globs, acc)
			}
		} else {
			return xaXaoCollectCheckedUniq(alTail(ks), globs, acc)
		}
	}
}

// Format sorted `(name . umask)` entries as `UNIQ_CHECKED` XAO1 lines.
func xaXaoEmitUniqChecked(pairs any, acc any) any {
	if (pairs == nil) {
		return acc
	} else {
		p := alHead(pairs)
		ln := xaCat5("UNIQ_CHECKED ", xaXaoEsc(alHead(p)), " ", alStr(alTail(p)), "\n")
		return xaXaoEmitUniqChecked(alTail(pairs), alCons(ln, acc))
	}
}

// Emit all `UNIQ_CHECKED` XAO1 lines recording caller-verified unique-parameter masks for externs.
func xaXaoFmtUniqChecked(mod any, acc any) any {
	globs := xaCmodXcmglobs(mod)
	if (globs == nil) {
		return acc
	} else {
		pairs := xaXaoCollectCheckedUniq(mapKeys(globs), globs, nil)
		if (pairs == nil) {
			return acc
		} else {
			return xaXaoEmitUniqChecked(xaXaoSortPairs(pairs, nil), acc)
		}
	}
}

// Emit `CAP_EXPORT` XAO1 lines recording each exported function's required capability bitmask.
func xaXaoFmtCapExports(names any, mod any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		fname := alHead(names)
		low := stringDowncase(fname)
		globs := xaCmodXcmglobs(mod)
		xhit := func() any { if (globs == nil) { return nil }; return xaSbGet(alCat(" ?xf ", low), globs) }()
		xmask := func() any { if (xhit == nil) { return 0 }; return alTail(xhit) }()
		fchit := xaSbGet(fname, xaCmodFncaps(mod))
		dcaps := func() any { if ((fchit == nil) || (alTail(fchit) == nil)) { return nil }; return alHead(alTail(fchit)) }()
		cmask := (xmask | xaCapsToMask(dcaps))
		if (cmask > 0) {
			ln := xaCat5("CAP_EXPORT ", xaXaoEsc(low), " ", alStr(cmask), "\n")
			return xaXaoFmtCapExports(alTail(names), mod, alCons(ln, acc))
		} else {
			return xaXaoFmtCapExports(alTail(names), mod, acc)
		}
	}
}

// Collect `?xc <name>` and `?xcok <name>` (setting bit 65536 for compiler-verified effect-poly/typed closure args) into a map.
func xaXaoCollectCheckedCapsMap(ks any, globs any, mp any) any {
	if (ks == nil) {
		return mp
	} else {
		k := alHead(ks)
		if ((alLen(k) >= 6) && alEqual(alSub(k, 0, 5), " ?xc ")) {
			vhit := xaSbGet(k, globs)
			cmask := func() any { if (vhit == nil) { return 0 }; return alTail(vhit) }()
			if (numberp(cmask) && (cmask > 0)) {
				nm := alSub(k, 5, alLen(k))
				prev := alGet(mp, nm)
				nv := func() any { if (prev == nil) { return cmask }; return (prev | cmask) }()
				return xaXaoCollectCheckedCapsMap(alTail(ks), globs, alPut(mp, nm, nv))
			} else {
				return xaXaoCollectCheckedCapsMap(alTail(ks), globs, mp)
			}
		} else if ((alLen(k) >= 8) && alEqual(alSub(k, 0, 7), " ?xcok ")) {
			vhit := xaSbGet(k, globs)
			cmask := func() any { if (vhit == nil) { return 0 }; return alTail(vhit) }()
			if (numberp(cmask) && (cmask > 0)) {
				nm := alSub(k, 7, alLen(k))
				prev := alGet(mp, nm)
				nv := (65536 | func() any { if (prev == nil) { return cmask }; return (prev | cmask) }())
				return xaXaoCollectCheckedCapsMap(alTail(ks), globs, alPut(mp, nm, nv))
			} else {
				return xaXaoCollectCheckedCapsMap(alTail(ks), globs, mp)
			}
		} else {
			return xaXaoCollectCheckedCapsMap(alTail(ks), globs, mp)
		}
	}
}

// Convert a checked-cap map back into `(name . mask)` pairs for `XAO1` serialization.
func xaXaoMapToPairs(ks any, mp any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		k := alHead(ks)
		return xaXaoMapToPairs(alTail(ks), mp, alCons(alCons(k, alGet(mp, k)), acc))
	}
}

// Collect `?xc <name>` and `?xcok <name>` cross-module capability masks into `(name . mask)` pairs.
func xaXaoCollectCheckedCaps(ks any, globs any, acc any) any {
	mp := xaXaoCollectCheckedCapsMap(ks, globs, map[any]any{})
	return xaXaoMapToPairs(mapKeys(mp), mp, acc)
}

// Format sorted `(name . cmask)` entries as `CAP_CHECKED` XAO1 lines.
func xaXaoEmitCapChecked(pairs any, acc any) any {
	if (pairs == nil) {
		return acc
	} else {
		p := alHead(pairs)
		ln := xaCat5("CAP_CHECKED ", xaXaoEsc(alHead(p)), " ", alStr(alTail(p)), "\n")
		return xaXaoEmitCapChecked(alTail(pairs), alCons(ln, acc))
	}
}

// Emit all `CAP_CHECKED` XAO1 lines recording capability requirements assumed for external callees.
func xaXaoFmtCapChecked(mod any, acc any) any {
	globs := xaCmodXcmglobs(mod)
	if (globs == nil) {
		return acc
	} else {
		pairs := xaXaoCollectCheckedCaps(mapKeys(globs), globs, nil)
		if (pairs == nil) {
			return acc
		} else {
			return xaXaoEmitCapChecked(xaXaoSortPairs(pairs, nil), acc)
		}
	}
}

// Conditionally emit a boolean XAO1 header flag line (`EFF_ESCAPE` / `PURE_IND_CALL`) when marked in globals.
func xaXaoFmtGlobFlag(mod any, key any, line any, acc any) any {
	globs := xaCmodXcmglobs(mod)
	hit := func() any { if (globs == nil) { return nil }; return xaSbGet(key, globs) }()
	if ((!(hit == nil)) && alEqual(alTail(hit), 1)) {
		return alCons(line, acc)
	} else {
		return acc
	}
}

// Serialize x86-64 compiled text, data, relocations, exports, backtrace table, uniqueness, and capability metadata into `XAO1`.
func xaXaoFormat(objid any, initsym any, tres any, gres any, mres any, cres any, expnames any, mod any, userTextEnd any) any {
	a0 := alCons(xaCat3("XAO1 ", objid, "\n"), nil)
	a1 := alCons(xaCat3("INIT ", initsym, "\n"), a0)
	a2 := alCons(xaCat3("TEXT_LEN ", alStr(alHead(tres)), "\n"), a1)
	a3 := alCons(xaCat3("TEXT_HEX ", nth(1, tres), "\n"), a2)
	a4 := xaXaoFmtDefs("TEXT_DEF", nth(2, tres), a3)
	a5 := xaXaoFmtRels("TEXT_REL32", nth(3, tres), a4)
	a6 := alCons(xaCat3("GDATA_LEN ", alStr(alHead(gres)), "\n"), a5)
	a7 := alCons(xaCat3("GDATA_HEX ", nth(1, gres), "\n"), a6)
	a8 := xaXaoFmtDefs("GDATA_DEF", nth(2, gres), a7)
	a8b := alCons(xaCat3("MDATA_LEN ", alStr(alHead(mres)), "\n"), a8)
	a8c := alCons(xaCat3("MDATA_HEX ", nth(1, mres), "\n"), a8b)
	a8d := xaXaoFmtDefs("MDATA_DEF", nth(2, mres), a8c)
	a9 := alCons(xaCat3("CDATA_LEN ", alStr(alHead(cres)), "\n"), a8d)
	a10 := alCons(xaCat3("CDATA_HEX ", nth(1, cres), "\n"), a9)
	a11 := xaXaoFmtDefs("CDATA_DEF", nth(2, cres), a10)
	a12 := xaXaoFmtRels("CDATA_REL64", nth(3, cres), a11)
	a13 := xaXaoFmtExports(expnames, mod, a12)
	a13b := xaXaoFmtBtblFuns(xaCmodXcmfunord(mod), mod, a13)
	a13c := xaXaoFmtBtblLams(xaCmodXcmdata(mod), mod, a13b)
	a13d := xaXaoFmtUserTextEnd(userTextEnd, a13c)
	pubs := xaShakeCollectPub(xaCmodXcmfunord(mod), xaCmodXcmlocals(mod), nil)
	__th_1 := a13d
	__th_2 := xaXaoFmtUniqExports(pubs, xaCmodUtbl(mod), __th_1)
	__th_3 := xaXaoFmtUniqChecked(mod, __th_2)
	__th_4 := xaXaoFmtCapExports(pubs, mod, __th_3)
	__th_5 := xaXaoFmtCapChecked(mod, __th_4)
	__th_6 := xaXaoFmtGlobFlag(mod, " ?xe ", "EFF_ESCAPE 1\n", __th_5)
	__th_7 := xaXaoFmtGlobFlag(mod, " ?xi ", "PURE_IND_CALL 1\n", __th_6)
	__th_8 := alCons("END\n", __th_7)
	return xaJoinRev(__th_8)
}

// Pre-populate the module's function and metadata tables with external sibling-module symbols, arities, uniqueness, and cap masks.
func xaXaoSeedExterns(extlist any, mod any) any {
	if (extlist == nil) {
		return mod
	} else {
		ent := alHead(extlist)
		sym := alHead(ent)
		raw := alTail(ent)
		ar := func() any { if pairp(raw) { return alHead(raw) }; return raw }()
		rest := func() any { if pairp(raw) { return alTail(raw) }; return 0 }()
		umask := func() any { if pairp(rest) { return alHead(rest) }; return rest }()
		cmask0 := func() any { if pairp(rest) { return alTail(rest) }; return 0 }()
		cmask := func() any { if numberp(cmask0) { return cmask0 }; return 0 }()
		nm := xaXaoExtName(sym)
		if alEqual(ar, -2) {
			panic(alCat("Pure error: extern mutable globals are not supported: ", nm))
		} else {
			rec := []any{0, ar, nil, nil}
			nfuns := xaSbPut(nm, rec, xaCmodXcmfuns(mod))
			nglobs0 := func() any { if ((ar > 0) && numberp(umask) && (umask > 0)) { return xaSbPut(alCat(" ?xu ", nm), umask, xaCmodXcmglobs(mod)) }; return xaCmodXcmglobs(mod) }()
			nglobs := xaSbPut(alCat(" ?xc ", nm), cmask, nglobs0)
			mod2 := xaCmodUpd(mod, _funs, nfuns, _globs, nglobs)
			return xaXaoSeedExterns(alTail(extlist), mod2)
		}
	}
}

// Normalize an external symbol or string name to lowercase for XAO extern table lookup.
func xaXaoExtName(sym any) any {
	if symbolp(sym) {
		return stringDowncase(alStr(sym))
	} else {
		return stringDowncase(sym)
	}
}

// Emit `n` zero bytes using 8-byte, 4-byte, and 1-byte chunks for binary `XAO7` payloads.
func xaZeroBytesLoop(n any, acc any) any {
	if (n <= 0) {
		return acc
	} else if (n >= 8) {
		return xaZeroBytesLoop(alWrap((n - 8)), alCons(bytesU64(0), acc))
	} else if (n >= 4) {
		return xaZeroBytesLoop(alWrap((n - 4)), alCons(bytesU32(0), acc))
	} else {
		return xaZeroBytesLoop(alWrap((n - 1)), alCons(bytesByte(0), acc))
	}
}

// Unpack a little-endian packed machine-code integer word (`cnt` bytes) into raw byte chunks.
func xaPkBytesLoop(val any, cnt any, acc any) any {
	if (cnt <= 0) {
		return acc
	} else if (cnt >= 4) {
		return xaPkBytesLoop(alShr(val, 32), alWrap((cnt - 4)), alCons(bytesU32((val & 4294967295)), acc))
	} else {
		return xaPkBytesLoop(alShr(val, 8), alWrap((cnt - 1)), alCons(bytesByte((val & 255)), acc))
	}
}

// Convert mixed string, negative zero-run, and packed-word assembler chunks into a flat raw byte string.
func xaChunksToBytesLoop(xs any, acc any) any {
	if (xs == nil) {
		if (acc == nil) {
			return ""
		} else {
			return bytesConcat(reverse(acc))
		}
	} else {
		ch := alHead(xs)
		if stringp(ch) {
			return xaChunksToBytesLoop(alTail(xs), alCons(ch, acc))
		} else if (ch < 0) {
			return xaChunksToBytesLoop(alTail(xs), xaZeroBytesLoop((0 - ch), acc))
		} else {
			cnt := alShr(ch, 56)
			if (cnt == 4) {
				return xaChunksToBytesLoop(alTail(xs), alCons(bytesU32((ch & 4294967295)), acc))
			} else {
				return xaChunksToBytesLoop(alTail(xs), xaPkBytesLoop(ch, cnt, acc))
			}
		}
	}
}

// Entry point materializing an assembler chunk list into a contiguous raw binary string.
func xaChunksToBytes(xs any) any {
	return xaChunksToBytesLoop(xs, nil)
}

// Lexicographically compare two strings byte-by-byte up to `lim`.
func xaXao6StrCmpLoop(a any, b any, i any, lim any) any {
	if (i >= lim) {
		return 0
	} else {
		ca := alAt(a, i)
		cb := alAt(b, i)
		if (ca == cb) {
			return xaXao6StrCmpLoop(a, b, alWrap((i + 1)), lim)
		} else if (ca < cb) {
			return -1
		} else {
			return 1
		}
	}
}

// Strict lexicographical `<` predicate on strings for deterministic `XAO7` table sorting.
func xaXao6StrLt(a any, b any) any {
	la := alLen(a)
	lb := alLen(b)
	lim := func() any { if (la < lb) { return la }; return lb }()
	c := xaXao6StrCmpLoop(a, b, 0, lim)
	if (c == 0) {
		return (la < lb)
	} else {
		return (c < 0)
	}
}

// Merge two sorted lists of strings in ascending lexicographical order.
func xaXao6MergeStr(a XaCompStrList, b XaCompStrList, acc XaCompStrList) XaCompStrList {
	if (a == nil) {
		return xaRevPrepend(acc, b)
	} else if (b == nil) {
		return xaRevPrepend(acc, a)
	} else if alTruthy(xaXao6StrLt(alHead(b), alHead(a))) {
		return xaXao6MergeStr(a, alTail(b), alCons(alHead(b), acc))
	} else {
		return xaXao6MergeStr(alTail(a), b, alCons(alHead(a), acc))
	}
}

// Perform one bottom-up natural merge-sort pass over sorted string runs.
func xaXao6MergeStrPass(runs []XaCompStrList, acc []XaCompStrList) []XaCompStrList {
	if (runs == nil) {
		return reverse(acc)
	} else if (alTail(runs) == nil) {
		return reverse(alCons(alHead(runs), acc))
	} else {
		return xaXao6MergeStrPass(
			alTail(alTail(runs)),
			alCons(xaXao6MergeStr(alHead(runs), alHead(alTail(runs)), nil), acc),
		)
	}
}

// Partition a string list into ascending runs for bottom-up natural merge sort.
func xaXao6RunsStr(xs XaCompStrList, curRev XaCompStrList, runs []XaCompStrList) []XaCompStrList {
	if (xs == nil) {
		return reverse(func() any { if (curRev == nil) { return runs }; return alCons(reverse(curRev), runs) }())
	} else {
		x := alHead(xs)
		if ((curRev == nil) || (!(alTruthy(xaXao6StrLt(x, alHead(curRev)))))) {
			return xaXao6RunsStr(alTail(xs), alCons(x, curRev), runs)
		} else {
			return xaXao6RunsStr(alTail(xs), []any{x}, alCons(reverse(curRev), runs))
		}
	}
}

// Repeatedly merge string runs until a single sorted list remains.
func xaXao6MsortStrRuns(runs []XaCompStrList) XaCompStrList {
	if (runs == nil) {
		return nil
	} else if (alTail(runs) == nil) {
		return alHead(runs)
	} else {
		return xaXao6MsortStrRuns(xaXao6MergeStrPass(runs, nil))
	}
}

// Deterministically sort a list of strings via natural merge sort for `XAO7` binary maps.
func xaXao6SortStrList(xs XaCompStrList) XaCompStrList {
	if ((xs == nil) || (alTail(xs) == nil)) {
		return xs
	} else {
		return xaXao6MsortStrRuns(xaXao6RunsStr(xs, nil, nil))
	}
}

// Merge two lists of `(fixnum-key . val)` pairs sorted ascending by `car`.
func xaXao6MergeFx[V any](a XaCompFxAlist[V], b XaCompFxAlist[V], acc XaCompFxAlist[V]) XaCompFxAlist[V] {
	if (a == nil) {
		return xaRevPrepend(acc, b)
	} else if (b == nil) {
		return xaRevPrepend(acc, a)
	} else if (alHead(alHead(b)) < alHead(alHead(a))) {
		return xaXao6MergeFx(a, alTail(b), alCons(alHead(b), acc))
	} else {
		return xaXao6MergeFx(alTail(a), b, alCons(alHead(a), acc))
	}
}

// Perform one pairwise merge pass over sorted fixnum-keyed runs.
func xaXao6MergeFxPass[V any](runs []XaCompFxAlist[V], acc []XaCompFxAlist[V]) []XaCompFxAlist[V] {
	if (runs == nil) {
		return reverse(acc)
	} else if (alTail(runs) == nil) {
		return reverse(alCons(alHead(runs), acc))
	} else {
		return xaXao6MergeFxPass(
			alTail(alTail(runs)),
			alCons(xaXao6MergeFx(alHead(runs), alHead(alTail(runs)), nil), acc),
		)
	}
}

// Split a fixnum-keyed pair list into ascending runs for natural merge sort.
func xaXao6RunsFx[V any](xs XaCompFxAlist[V], curRev XaCompFxAlist[V], runs []XaCompFxAlist[V]) []XaCompFxAlist[V] {
	if (xs == nil) {
		return reverse(func() any { if (curRev == nil) { return runs }; return alCons(reverse(curRev), runs) }())
	} else {
		x := alHead(xs)
		if ((curRev == nil) || (alHead(x) >= alHead(alHead(curRev)))) {
			return xaXao6RunsFx(alTail(xs), alCons(x, curRev), runs)
		} else {
			return xaXao6RunsFx(alTail(xs), []any{x}, alCons(reverse(curRev), runs))
		}
	}
}

// Iteratively merge fixnum-keyed runs until one sorted list remains.
func xaXao6MsortFxRuns[V any](runs []XaCompFxAlist[V]) XaCompFxAlist[V] {
	if (runs == nil) {
		return nil
	} else if (alTail(runs) == nil) {
		return alHead(runs)
	} else {
		return xaXao6MsortFxRuns(xaXao6MergeFxPass(runs, nil))
	}
}

// Sort relocation pairs ascending by byte offset via natural merge sort.
func xaXao6SortByCarFx[V any](xs XaCompFxAlist[V]) XaCompFxAlist[V] {
	if ((xs == nil) || (alTail(xs) == nil)) {
		return xs
	} else {
		return xaXao6MsortFxRuns(xaXao6RunsFx(xs, nil, nil))
	}
}

// Detect whether a `.text` symbol table defines `_start` (identifying the runtime object).
func xaXao6HasStartDef(defs any) any {
	if (defs == nil) {
		return nil
	} else if alEqual(alHead(alHead(defs)), "_start") {
		return true
	} else {
		return xaXao6HasStartDef(alTail(defs))
	}
}

// Check whether an object ID has the `o*_` prefix used to distinguish module-private symbols in `XAO7`.
func xaXao6ObjHasLocalPfx(objId any) any {
	n := alLen(objId)
	return ((n >= 3) &&
		(!(alEqual(objId, "_runtime"))) &&
		(alAt(objId, 0) == 111) &&
		(alAt(objId, alWrap((n - 1))) == 95))
}

// Check whether a symbol is internal to the current object (prefixed by `obj-id` or a text `xbody:` label).
func xaXao6IsPrivateSym(sym any, objId any, hasPfx any, isText any) any {
	return alOr(
		alAnd(hasPfx, func() any { return stringEqAt(sym, 0, objId) }),
		func() any {
			return alAnd(isText, func() any { return stringEqAt(sym, 0, "xbody:") })
		},
	)
}

// Split section definitions into binary public entries and an internal local-offset map (`bit31 | sec<<29 | off`) for `XAO7`.
func xaXao6SplitDefsLoop(defs any, objId any, hasPfx any, sec any, secLen any, locMap any, gacc any) any {
	if (defs == nil) {
		return alCons(func() any { if (gacc == nil) { return "" }; return bytesConcat(reverse(gacc)) }(), locMap)
	} else {
		d := alHead(defs)
		sym := alHead(d)
		off := alTail(d)
		if ((off < 0) ||
			(off > secLen) ||
			(off >= 536870912) ||
			(((sec == 1) || (sec == 2)) && (secLen == 0))) {
			panic(alCat("Object ", alCat(objId, alCat(": def ", alCat(sym, alCat(" offset ", alCat(alStr(off), " out of range")))))))
		} else if alTruthy(xaXao6IsPrivateSym(sym, objId, hasPfx, (sec == 0))) {
			code := (2147483648 | (alWrap(alShl(sec, 29)) | off))
			return xaXao6SplitDefsLoop(alTail(defs), objId, hasPfx, sec, secLen, alPut(locMap, sym, code), gacc)
		} else {
			return xaXao6SplitDefsLoop(
				alTail(defs),
				objId,
				hasPfx,
				sec,
				secLen,
				locMap,
				alCons(sym, alCons(bytesU32(alLen(sym)), alCons(bytesU32(off), gacc))),
			)
		}
	}
}

// Split `.cdata` definitions into private locals, separate `xclo:` closure exports, and ordinary global data defs.
func xaXao6SplitCdataDefsLoop(defs any, objId any, hasPfx any, clen any, locMap any, xcloMap any, gacc any, xacc any) any {
	if (defs == nil) {
		return []any{
			func() any { if (gacc == nil) { return "" }; return bytesConcat(reverse(gacc)) }(),
			func() any { if (xacc == nil) { return "" }; return bytesConcat(reverse(xacc)) }(),
			locMap,
			xcloMap,
		}
	} else {
		d := alHead(defs)
		sym := alHead(d)
		off := alTail(d)
		if ((off < 0) || (off > clen) || (off >= 536870912) || (clen == 0)) {
			panic(alCat("Object ", alCat(objId, alCat(": CDATA_DEF ", alCat(sym, alCat(" offset ", alCat(alStr(off), " out of range")))))))
		} else if alTruthy(xaXao6IsPrivateSym(sym, objId, hasPfx, nil)) {
			code := (2147483648 | (1610612736 | off))
			return xaXao6SplitCdataDefsLoop(
				alTail(defs),
				objId,
				hasPfx,
				clen,
				alPut(locMap, sym, code),
				xcloMap,
				gacc,
				xacc,
			)
		} else if ((alLen(sym) >= 5) && alTruthy(stringEqAt(sym, 0, "xclo:"))) {
			return xaXao6SplitCdataDefsLoop(
				alTail(defs),
				objId,
				hasPfx,
				clen,
				locMap,
				alPut(xcloMap, sym, off),
				gacc,
				alCons(sym, alCons(bytesU32(alLen(sym)), alCons(bytesU32(off), xacc))),
			)
		} else {
			return xaXao6SplitCdataDefsLoop(
				alTail(defs),
				objId,
				hasPfx,
				clen,
				locMap,
				xcloMap,
				alCons(sym, alCons(bytesU32(alLen(sym)), alCons(bytesU32(off), gacc))),
				xacc,
			)
		}
	}
}

// Map AArch64 relocation tag strings (`CALL26`/`JUMP26`/`ADR21`/`ABS64`) to their 2-bit `XAO7` kind codes (0..3).
func xaXao6A64RelKind(tag any) any {
	if alEqual(tag, "TEXT_REL_A64_CALL26") {
		return 0
	} else if alEqual(tag, "TEXT_REL_A64_JUMP26") {
		return 1
	} else if alEqual(tag, "TEXT_REL_A64_ADR21") {
		return 2
	} else if alEqual(tag, "TEXT_REL_A64_ABS64") {
		return 3
	} else {
		panic(alCat("Unknown AArch64 reloc tag: ", tag))
	}
}

// Pack AArch64 relocation kind and 29-bit byte offset into a single 32-bit word `(kind<<29 | off)` for `XAO7`.
func xaXao6PackA64Trels(rels any, acc any) any {
	if (rels == nil) {
		return reverse(acc)
	} else {
		r := alHead(rels)
		kind := xaXao6A64RelKind(nth(0, r))
		off := nth(1, r)
		sym := nth(2, r)
		if ((off >= 0) && (off < 536870912) && ((kind == 3) || ((off & 3) == 0))) {
			return xaXao6PackA64Trels(alTail(rels), alCons(alCons((alWrap(alShl(kind, 29)) | off), sym), acc))
		} else {
			panic(alCat("Malformed AArch64 XAO7 text reloc offset: ", alStr(off)))
		}
	}
}

// Resolve relocations against local definitions or intern external symbol names into a compact index table for `XAO7`.
func xaXao6InternRelsLoop(rels any, locMap any, smap any, srev any, cnt any, out any) any {
	if (rels == nil) {
		return []any{reverse(out), smap, srev, cnt}
	} else {
		r := alHead(rels)
		off := alHead(r)
		sym := alTail(r)
		lv := alGet(locMap, sym)
		if alTruthy(lv) {
			return xaXao6InternRelsLoop(alTail(rels), locMap, smap, srev, cnt, alCons(alCons(off, lv), out))
		} else {
			sv := alGet(smap, sym)
			if alTruthy(sv) {
				return xaXao6InternRelsLoop(alTail(rels), locMap, smap, srev, cnt, alCons(alCons(off, sv), out))
			} else {
				return xaXao6InternRelsLoop(
					alTail(rels),
					locMap,
					alPut(smap, sym, cnt),
					alCons(sym, srev),
					alWrap((cnt + 1)),
					alCons(alCons(off, cnt), out),
				)
			}
		}
	}
}

// Serialize `(offset . sym-or-local-code)` relocation pairs as packed little-endian `(u32, u32)` records.
func xaXao6PackRelPairsLoop(rps any, acc any) any {
	if (rps == nil) {
		return bytesConcat(reverse(acc))
	} else {
		p := alHead(rps)
		return xaXao6PackRelPairsLoop(
			alTail(rps),
			alCons(bytesU32(alTail(p)), alCons(bytesU32(alHead(p)), acc)),
		)
	}
}

// Sort x86-64 relocations by offset and serialize them into `XAO7` binary format.
func xaXao6PackRelPairs(rps any) any {
	if (rps == nil) {
		return ""
	} else {
		return xaXao6PackRelPairsLoop(xaXao6SortByCarFx(rps), nil)
	}
}

// Extract the 29-bit byte offset from packed AArch64 relocation words as a sort key.
func xaXao6TagOff29(rps any, acc any) any {
	if (rps == nil) {
		return reverse(acc)
	} else {
		p := alHead(rps)
		return xaXao6TagOff29(alTail(rps), alCons(alCons((alHead(p) & 536870911), p), acc))
	}
}

// Strip the temporary 29-bit sort-key wrapper after sorting AArch64 relocations.
func xaXao6UntagRelPairs(tagged any, acc any) any {
	if (tagged == nil) {
		return reverse(acc)
	} else {
		return xaXao6UntagRelPairs(alTail(tagged), alCons(alTail(alHead(tagged)), acc))
	}
}

// Sort AArch64 relocations by their 29-bit byte offset and pack them into `XAO7` binary format.
func xaXao6PackRelPairsA64(rps any) any {
	if (rps == nil) {
		return ""
	} else {
		return xaXao6PackRelPairsLoop(
			xaXao6UntagRelPairs(xaXao6SortByCarFx(xaXao6TagOff29(rps, nil)), nil),
			nil,
		)
	}
}

// Serialize the deduplicated external relocation symbol table as length-prefixed binary strings.
func xaXao6PackSymsLoop(syms any, acc any) any {
	if (syms == nil) {
		return bytesConcat(reverse(acc))
	} else {
		s := alHead(syms)
		return xaXao6PackSymsLoop(alTail(syms), alCons(s, alCons(bytesU32(alLen(s)), acc)))
	}
}

// Serialize exported function records into `XAO7` binary format, replacing local closure/name refs with direct offsets when possible.
func xaXao6PackExportsLoop(names any, mod any, locMap any, xcloMap any, acc any) any {
	if (names == nil) {
		if (acc == nil) {
			return ""
		} else {
			return bytesConcat(reverse(acc))
		}
	} else {
		fn := alHead(names)
		frec := alTail(xaSbGet(fn, xaCmodXcmfuns(mod)))
		fid := alHead(frec)
		ar := nth(1, frec)
		clo := xaCloLblOf(fid, fn, mod)
		cstr := xaObjSym("xen_", fid, mod)
		a0 := alCons(fn, alCons(bytesU32(alLen(fn)), acc))
		xoff := alGet(xcloMap, clo)
		a1 := func() any { if alTruthy(xoff) { return alCons(bytesU32(xoff), a0) }; return alCons(clo, alCons(bytesU32(alLen(clo)), alCons(bytesU32(4294967295), a0))) }()
		lv := alGet(locMap, cstr)
		if (alTruthy(lv) && ((alShr(lv, 29) & 3) == 3)) {
			coff := (lv & 536870911)
			return xaXao6PackExportsLoop(
				alTail(names),
				mod,
				locMap,
				xcloMap,
				alCons(bytesU32(ar), alCons(bytesU32(coff), a1)),
			)
		} else {
			return xaXao6PackExportsLoop(
				alTail(names),
				mod,
				locMap,
				xcloMap,
				alCons(bytesU32(ar), alCons(cstr, alCons(bytesU32(alLen(cstr)), alCons(bytesU32(4294967295), a1)))),
			)
		}
	}
}

// Serialize sorted `(string-key -> u64-mask)` map entries into length-prefixed binary records.
func xaXao6PackU64MapLoop(keys XaCompStrList, mp XaCompU64Map, acc XaCompStrList) string {
	if (keys == nil) {
		if (acc == nil) {
			return ""
		} else {
			return bytesConcat(reverse(acc))
		}
	} else {
		k := alHead(keys)
		return xaXao6PackU64MapLoop(
			alTail(keys),
			mp,
			alCons(bytesU64(alGet(mp, k)), alCons(k, alCons(bytesU32(alLen(k)), acc))),
		)
	}
}

// Sort and serialize a string-to-u64 metadata map for `XAO7` uniqueness/capability sections.
func xaXao6PackU64Map(mp XaCompU64Map) string {
	keys := mapKeys(mp)
	if (keys == nil) {
		return ""
	} else {
		return xaXao6PackU64MapLoop(xaXao6SortStrList(keys), mp, nil)
	}
}

// Collect exported functions' unique-parameter bitmasks into a map for `XAO7`.
func xaXao6CollectUexp(names any, utbl any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		fname := alHead(names)
		uhit := func() any {
			if (utbl == nil) {
				return nil
			} else {
				h1 := xaSbGet(fname, utbl)
				if (h1 == nil) {
					return xaSbGet(stringDowncase(fname), utbl)
				} else {
					return h1
				}
			}
		}()
		if ((uhit == nil) || (alTail(uhit) == nil)) {
			return xaXao6CollectUexp(alTail(names), utbl, acc)
		} else {
			umask := xaXaoPuMask(alHead(alTail(uhit)), 0, 0)
			return xaXao6CollectUexp(
				alTail(names),
				utbl,
				func() any { if (umask > 0) { return alPut(acc, stringDowncase(fname), umask) }; return acc }(),
			)
		}
	}
}

// Convert `(name . mask)` pairs into a lowercased map for `XAO7` serialization.
func xaXao6PairsToMap[V any](pairs XaCompStrAlist[V], mp map[string]V) map[string]V {
	if (pairs == nil) {
		return mp
	} else {
		p := alHead(pairs)
		return xaXao6PairsToMap(alTail(pairs), alPut(mp, stringDowncase(alHead(p)), alTail(p)))
	}
}

// Collect caller-checked extern uniqueness bitmasks into a map for `XAO7`.
func xaXao6CollectUchk(mod any) any {
	globs := xaCmodXcmglobs(mod)
	if (globs == nil) {
		return map[any]any{}
	} else {
		return xaXao6PairsToMap(xaXaoCollectCheckedUniq(mapKeys(globs), globs, nil), map[any]any{})
	}
}

// Collect exported functions' required capability bitmasks into a map for `XAO7`.
func xaXao6CollectCexp(names any, mod any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		fname := alHead(names)
		low := stringDowncase(fname)
		globs := xaCmodXcmglobs(mod)
		xhit := func() any { if (globs == nil) { return nil }; return xaSbGet(alCat(" ?xf ", low), globs) }()
		xmask := func() any { if (xhit == nil) { return 0 }; return alTail(xhit) }()
		fchit := xaSbGet(fname, xaCmodFncaps(mod))
		dcaps := func() any { if ((fchit == nil) || (alTail(fchit) == nil)) { return nil }; return alHead(alTail(fchit)) }()
		cmask := (xmask | xaCapsToMask(dcaps))
		return xaXao6CollectCexp(
			alTail(names),
			mod,
			func() any { if (cmask > 0) { return alPut(acc, low, cmask) }; return acc }(),
		)
	}
}

// Collect caller-checked extern capability bitmasks into a map for `XAO7`.
func xaXao6CollectCchk(mod any) any {
	globs := xaCmodXcmglobs(mod)
	if (globs == nil) {
		return map[any]any{}
	} else {
		return xaXao6PairsToMap(xaXaoCollectCheckedCaps(mapKeys(globs), globs, nil), map[any]any{})
	}
}

// Query whether an integer flag key (`?xe` or `?xi`) is set to 1 in the module's globals map.
func xaXao6GlobFlagP(mod any, key any) any {
	globs := xaCmodXcmglobs(mod)
	hit := func() any { if (globs == nil) { return nil }; return xaSbGet(key, globs) }()
	return ((!(hit == nil)) && alEqual(alTail(hit), 1))
}

// Build a lookup map from every `.cdata` label to its local byte offset for compact `XAO7` `btbl` packing.
func xaXao7BuildCdataMap(defs any, mp any) any {
	if (defs == nil) {
		return mp
	} else {
		d := alHead(defs)
		return xaXao7BuildCdataMap(alTail(defs), alPut(mp, alHead(d), alTail(d)))
	}
}

// Pack one `BTBL` symbol field as a direct `.cdata` offset when local (rejecting out-of-bounds local defs), else as an external symbol name.
func xaXao7PackBtblField(sym any, cmap any, clen any, need any, acc any) any {
	off := alGet(cmap, sym)
	if (!(off == nil)) {
		if ((off >= 0) && (alWrap((off + need)) <= clen)) {
			return alCons(bytesU32(off), acc)
		} else {
			panic(alCat("Malformed XAO7 BTBL local .cdata offset: ", sym))
		}
	} else {
		return alCons(sym, alCons(bytesU32(alLen(sym)), alCons(bytesU32(4294967295), acc)))
	}
}

// Pack `BTBL` `(clo, cstr)` records for all module functions (public and private `def-`) into `XAO7` binary chunks.
func xaXao7PackBtblFuns(names any, mod any, cmap any, clen any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		fname := alHead(names)
		frec := alTail(xaSbGet(fname, xaCmodXcmfuns(mod)))
		fid := alHead(frec)
		clbl := xaCloLblOf(fid, fname, mod)
		elbl := xaObjSym("xen_", fid, mod)
		__th_1 := acc
		__th_2 := xaXao7PackBtblField(clbl, cmap, clen, 16, __th_1)
		__th_3 := xaXao7PackBtblField(elbl, cmap, clen, 1, __th_2)
		return xaXao7PackBtblFuns(alTail(names), mod, cmap, clen, __th_3)
	}
}

// Pack `BTBL` `(clo, cstr)` records for lifted-lambda closure labels owned by module functions into `XAO7` binary chunks.
func xaXao7PackBtblLams(items any, mod any, cmap any, clen any, acc any) any {
	if (items == nil) {
		return acc
	} else {
		it := alHead(items)
		if (pairp(it) && alEqual(alHead(it), 0) && pairp(alTail(it)) && stringp(nth(1, it))) {
			clbl := nth(1, it)
			fid := xaParseLamBtblFid(clbl, xaCmodXcmobjpfx(mod))
			if (fid == nil) {
				return xaXao7PackBtblLams(alTail(items), mod, cmap, clen, acc)
			} else {
				elbl := xaObjSym("xen_", fid, mod)
				__th_1 := acc
				__th_2 := xaXao7PackBtblField(clbl, cmap, clen, 16, __th_1)
				__th_3 := xaXao7PackBtblField(elbl, cmap, clen, 1, __th_2)
				return xaXao7PackBtblLams(alTail(items), mod, cmap, clen, __th_3)
			}
		} else {
			return xaXao7PackBtblLams(alTail(items), mod, cmap, clen, acc)
		}
	}
}

// Assemble the complete binary `XAO7` object container (header, flags, section bytes, defs, relocs, exports, btbl, and uniq/cap maps).
func xaXao7Format(objid any, initsym any, isRt any, tres any, gres any, mres any, cres any, expnames any, mod any, isA64 any, userTextEnd any) any {
	tb := nth(1, tres)
	tdefs := nth(2, tres)
	trels0 := nth(3, tres)
	gb := nth(1, gres)
	gdefs := nth(2, gres)
	mb := nth(1, mres)
	mdefs := nth(2, mres)
	cb := nth(1, cres)
	cdefs := nth(2, cres)
	crels := nth(3, cres)
	rt := alOr(
		isRt,
		func() any {
			return alOr(
				alEqual(objid, "_runtime"),
				func() any {
					return alOr(
						alEqual(objid, "rt"),
						func() any {
							return alOr(alEqual(objid, "runtime"), func() any { return xaXao6HasStartDef(tdefs) })
						},
					)
				},
			)
		},
	)
	hasPfx := alAnd((!alTruthy(rt)), func() any { return xaXao6ObjHasLocalPfx(objid) })
	tdPr := xaXao6SplitDefsLoop(tdefs, objid, hasPfx, 0, alLen(tb), map[any]any{}, nil)
	gdPr := xaXao6SplitDefsLoop(gdefs, objid, hasPfx, 1, alLen(gb), alTail(tdPr), nil)
	mdPr := xaXao6SplitDefsLoop(mdefs, objid, hasPfx, 2, alLen(mb), alTail(gdPr), nil)
	cdRes := xaXao6SplitCdataDefsLoop(cdefs, objid, hasPfx, alLen(cb), alTail(mdPr), map[any]any{}, nil, nil)
	lm4 := nth(2, cdRes)
	xcloMap := nth(3, cdRes)
	trels := func() any { if alTruthy(isA64) { return xaXao6PackA64Trels(trels0, nil) }; return trels0 }()
	ir1 := xaXao6InternRelsLoop(trels, lm4, map[any]any{}, nil, 0, nil)
	ir2 := xaXao6InternRelsLoop(crels, lm4, nth(1, ir1), nth(2, ir1), nth(3, ir1), nil)
	trBin := func() any { if alTruthy(isA64) { return xaXao6PackRelPairsA64(nth(0, ir1)) }; return xaXao6PackRelPairs(nth(0, ir1)) }()
	crBin := xaXao6PackRelPairs(nth(0, ir2))
	srev2 := nth(2, ir2)
	rsBin := func() any { if (srev2 == nil) { return "" }; return xaXao6PackSymsLoop(reverse(srev2), nil) }()
	exBin := func() any { if (expnames == nil) { return "" }; return xaXao6PackExportsLoop(expnames, mod, lm4, xcloMap, nil) }()
	cmap := xaXao7BuildCdataMap(cdefs, map[any]any{})
	btAcc0 := xaXao7PackBtblFuns(xaCmodXcmfunord(mod), mod, cmap, alLen(cb), nil)
	btAcc1 := xaXao7PackBtblLams(xaCmodXcmdata(mod), mod, cmap, alLen(cb), btAcc0)
	btBin := func() any { if (btAcc1 == nil) { return "" }; return bytesConcat(reverse(btAcc1)) }()
	uteU32 := func() any { if (userTextEnd == nil) { return 4294967295 }; return userTextEnd }()
	tdBin := alHead(tdPr)
	gdBin := alHead(gdPr)
	mdBin := alHead(mdPr)
	cdBin := nth(0, cdRes)
	xcBin := nth(1, cdRes)
	pubs := xaShakeCollectPub(xaCmodXcmfunord(mod), xaCmodXcmlocals(mod), nil)
	ueBin := xaXao6PackU64Map(xaXao6CollectUexp(pubs, xaCmodUtbl(mod), map[any]any{}))
	ucBin := xaXao6PackU64Map(xaXao6CollectUchk(mod))
	ceBin := xaXao6PackU64Map(xaXao6CollectCexp(pubs, mod, map[any]any{}))
	ccBin := xaXao6PackU64Map(xaXao6CollectCchk(mod))
	effEsc := xaXao6GlobFlagP(mod, " ?xe ")
	pureInd := xaXao6GlobFlagP(mod, " ?xi ")
	initS := func() any { if alTruthy(initsym) { return initsym }; return "" }()
	flags := (func() any { if alTruthy(rt) { return 1 }; return 0 }() | (func() any { if alTruthy(initsym) { return 2 }; return 0 }() | (func() any { if alTruthy(effEsc) { return 4 }; return 0 }() | (func() any { if alTruthy(pureInd) { return 8 }; return 0 }() | func() any { if alTruthy(isA64) { return 16 }; return 0 }()))))
	return bytesConcat(
		[]any{
			"XAO7",
			bytesU32(flags),
			bytesU32(alLen(objid)),
			bytesU32(alLen(initS)),
			bytesU32(alLen(tb)),
			bytesU32(alLen(gb)),
			bytesU32(alLen(mb)),
			bytesU32(alLen(cb)),
			bytesU32(alLen(tdBin)),
			bytesU32(alLen(gdBin)),
			bytesU32(alLen(mdBin)),
			bytesU32(alLen(cdBin)),
			bytesU32(alLen(trBin)),
			bytesU32(alLen(crBin)),
			bytesU32(alLen(rsBin)),
			bytesU32(alLen(exBin)),
			bytesU32(alLen(xcBin)),
			bytesU32(alLen(ueBin)),
			bytesU32(alLen(ucBin)),
			bytesU32(alLen(ceBin)),
			bytesU32(alLen(ccBin)),
			bytesU32(alLen(btBin)),
			bytesU32(uteU32),
			objid,
			initS,
			tb,
			gb,
			mb,
			cb,
			tdBin,
			gdBin,
			mdBin,
			cdBin,
			trBin,
			crBin,
			rsBin,
			exBin,
			xcBin,
			ueBin,
			ucBin,
			ceBin,
			ccBin,
			btBin,
		},
	)
}

// Extracts variable symbols from a `mv-let`/`bind` binder list (supporting bare `x` and typed `(x T)` binders).
func xaXaoMvBndNames(bnds any, acc any) any {
	if (bnds == nil) {
		return reverse(acc)
	} else {
		b := alHead(bnds)
		if (symbolp(b) && (!(b == nil))) {
			return xaXaoMvBndNames(alTail(bnds), alCons(b, acc))
		} else if (pairp(b) && symbolp(alHead(b)) && (!(alHead(b) == nil))) {
			return xaXaoMvBndNames(alTail(bnds), alCons(alHead(b), acc))
		} else {
			return xaXaoMvBndNames(alTail(bnds), acc)
		}
	}
}

// Builds `(list __xa_ep0 ... __xa_ep{n-1})` parameter symbols for XAO effect-poly eta-wrapping.
func xaXaoMkEtaParams(idx any, n any, acc any) any {
	if (idx >= n) {
		return reverse(acc)
	} else {
		return xaXaoMkEtaParams((idx + 1), n, alCons(alSym(alCat("__xa_ep", alStr(idx))), acc))
	}
}

// Returns a parallel boolean mask marking parameter slots typed as effectful or effect-polymorphic `(fn ... !cap/!e)`, or `nil` if none.
func xaXaoEffpolyParamMask(rawps any, anyp any, acc any) any {
	if (rawps == nil) {
		if alTruthy(anyp) {
			return reverse(acc)
		} else {
			return nil
		}
	} else {
		ef := xaFncapRawtFnEff(alHead(rawps))
		isep := ((!(ef == nil)) && ((nth(1, ef) > 0) || (!(nth(2, ef) == nil))))
		return xaXaoEffpolyParamMask(alTail(rawps), alOr(anyp, func() any { return isep }), alCons(isep, acc))
	}
}

// Looks up a function's capability mask from XAO module `globs` (` ?xf ` local or ` ?xc ` extern).
func xaXaoFnCapMask(nm any, globs any) any {
	low := stringDowncase(nm)
	lh := xaSbGet(alCat(" ?xf ", low), globs)
	if (!(lh == nil)) {
		return alTail(lh)
	} else {
		xh := xaFncapExtLookup(nm, globs)
		if (xh == nil) {
			return 0
		} else {
			return alTail(xh)
		}
	}
}

// Returns the arity (`>= 0`) of an unshadowed effectful user/external function symbol, or `-1` if not eligible.
func xaXaoEffFnArity(arg any, shad any, funs any, globs any) any {
	if ((symbolp(arg) == nil) || (arg == nil) || alEq(arg, true)) {
		return -1
	} else {
		nm := alStr(arg)
		low := stringDowncase(nm)
		if (alTruthy(xaSbHasP(nm, shad)) || alTruthy(xaSbHasP(low, shad))) {
			return -1
		} else {
			frec := func() any {
				h := xaSbGetVal(nm, funs)
				if (h == nil) {
					return xaSbGetVal(low, funs)
				} else {
					return h
				}
			}()
			if ((frec == nil) || (numberp(nth(1, frec)) == nil) || (nth(1, frec) < 0)) {
				return -1
			} else if (xaXaoFnCapMask(nm, globs) > 0) {
				return nth(1, frec)
			} else {
				return -1
			}
		}
	}
}

// Builds a local eta-lambda `(lambda (__xa_ep0 ...) (fn __xa_ep0 ...))` for an eligible effectful function symbol, else returns `arg`.
func xaXaoEtaWrapFn(arg any, shad any, funs any, globs any) any {
	ar := xaXaoEffFnArity(arg, shad, funs, globs)
	if (ar >= 0) {
		ps := xaXaoMkEtaParams(0, ar, nil)
		return []any{alSym("lambda"), ps, alCons(arg, ps)}
	} else {
		return arg
	}
}

// Wraps any direct effectful function symbol in an effect-typed or effect-polymorphic argument slot with a local eta-lambda so XAO emits `xfn:` instead of `xclo:`.
func xaXaoEtaWrapCallArgs(args any, epmask any, shad any, funs any, globs any, acc any) any {
	if (args == nil) {
		return reverse(acc)
	} else {
		a := alHead(args)
		isep := alAnd(pairp(epmask), func() any { return alHead(epmask) })
		na := func() any { if alTruthy(isep) { return xaXaoEtaWrapFn(a, shad, funs, globs) }; return a }()
		return xaXaoEtaWrapCallArgs(
			alTail(args),
			func() any { if pairp(epmask) { return alTail(epmask) }; return nil }(),
			shad,
			funs,
			globs,
			alCons(na, acc),
		)
	}
}

// Wraps only the leading `npos` positional arguments of an `apply` call (leaving the trailing list argument untouched).
func xaXaoEtaWrapApplyArgs(args any, npos any, epmask any, shad any, funs any, globs any, acc any) any {
	if ((args == nil) || (npos <= 0)) {
		return xaRevPrepend(acc, args)
	} else {
		a := alHead(args)
		isep := alAnd(pairp(epmask), func() any { return alHead(epmask) })
		na := func() any { if alTruthy(isep) { return xaXaoEtaWrapFn(a, shad, funs, globs) }; return a }()
		return xaXaoEtaWrapApplyArgs(
			alTail(args),
			(npos - 1),
			func() any { if pairp(epmask) { return alTail(epmask) }; return nil }(),
			shad,
			funs,
			globs,
			alCons(na, acc),
		)
	}
}

// Looks up the effect-parameter boolean mask for an unshadowed callee `cname` when `nargs` matches (or is <= arity for `apply`).
func xaXaoCalleeEffMask(cname any, nargs any, isApply any, shad any, stypes any) any {
	low := stringDowncase(cname)
	if (alTruthy(xaSbHasP(cname, shad)) || alTruthy(xaSbHasP(low, shad)) || (stypes == nil)) {
		return nil
	} else {
		gh := xaSbGetVal(alCat(" ?gfn:", low), stypes)
		if ((!(gh == nil)) &&
			alTruthy(func() any { if alTruthy(isApply) { return (nargs <= xaListLen(alHead(gh))) }; return alEqual(nargs, xaListLen(alHead(gh))) }())) {
			return xaXaoEffpolyParamMask(alHead(gh), nil, nil)
		} else {
			return nil
		}
	}
}

// Explicit-stack AST rewriter eta-wrapping direct effectful function args passed to effect-polymorphic callees in XAO units.
func xaXaoEtaEval(expr any, shad any, funs any, globs any, stypes any, kstk any) any {
	if (pairp(expr) == nil) {
		return xaXaoEtaCont(expr, funs, globs, stypes, kstk)
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		if (symbolp(hd) == nil) {
			return xaXaoEtaEval(hd, shad, funs, globs, stypes, alCons([]any{0, shad, nil, args, nil}, kstk))
		} else {
			hn := alStr(hd)
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
				return xaXaoEtaCont(expr, funs, globs, stypes, kstk)
			} else if (alEqual(hn, "let") || alEqual(hn, "par-let")) {
				if ((pairp(args) == nil) || (pairp(alTail(args)) == nil) || (xaProperListP(alHead(args)) == nil)) {
					return xaXaoEtaCont(expr, funs, globs, stypes, kstk)
				} else {
					bnds := alHead(args)
					bnames := xaO2LetBndNames(bnds, nil)
					nshad := xaSymSetAddList(bnames, shad)
					if (bnds == nil) {
						return xaXaoEtaEval(
							alHead(alTail(args)),
							nshad,
							funs,
							globs,
							stypes,
							alCons([]any{2, hd, nil, nshad, nil, alTail(alTail(args))}, kstk),
						)
					} else {
						b0 := alHead(bnds)
						if (pairp(b0) && pairp(alTail(b0))) {
							return xaXaoEtaEval(
								nth(1, b0),
								shad,
								funs,
								globs,
								stypes,
								alCons([]any{1, hd, nil, alHead(b0), alTail(bnds), shad, nshad, alTail(args), nil}, kstk),
							)
						} else {
							return xaXaoEtaCont(expr, funs, globs, stypes, kstk)
						}
					}
				}
			} else if alEqual(hn, "let*") {
				if ((pairp(args) == nil) || (pairp(alTail(args)) == nil) || (xaProperListP(alHead(args)) == nil)) {
					return xaXaoEtaCont(expr, funs, globs, stypes, kstk)
				} else {
					bnds := alHead(args)
					if (bnds == nil) {
						return xaXaoEtaEval(
							alHead(alTail(args)),
							shad,
							funs,
							globs,
							stypes,
							alCons([]any{2, hd, nil, shad, nil, alTail(alTail(args))}, kstk),
						)
					} else {
						b0 := alHead(bnds)
						if (pairp(b0) && pairp(alTail(b0))) {
							return xaXaoEtaEval(
								nth(1, b0),
								shad,
								funs,
								globs,
								stypes,
								alCons([]any{1, hd, nil, alHead(b0), alTail(bnds), shad, shad, alTail(args), true}, kstk),
							)
						} else {
							return xaXaoEtaCont(expr, funs, globs, stypes, kstk)
						}
					}
				}
			} else if (alEqual(hn, "mv-let") || alEqual(hn, "bind")) {
				if ((pairp(args) == nil) || (pairp(alTail(args)) == nil) || (pairp(alTail(alTail(args))) == nil)) {
					return xaXaoEtaCont(expr, funs, globs, stypes, kstk)
				} else {
					bvars := alHead(args)
					bnames := func() any { if alTruthy(xaProperListP(bvars)) { return xaXaoMvBndNames(bvars, nil) }; return nil }()
					nshad := xaSymSetAddList(bnames, shad)
					return xaXaoEtaEval(
						nth(1, args),
						shad,
						funs,
						globs,
						stypes,
						alCons([]any{3, hd, bvars, nshad, alTail(alTail(args))}, kstk),
					)
				}
			} else if alEqual(hn, "lambda") {
				if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
					return xaXaoEtaCont(expr, funs, globs, stypes, kstk)
				} else {
					lh := xaParseLambdaHdr(args)
					nshad := xaSymSetAddList(nth(1, lh), shad)
					body := nth(4, lh)
					pfx := func() any { if alTruthy(nth(2, lh)) { return []any{hd, alHead(args), alSym("->"), nth(3, lh)} }; return []any{hd, alHead(args)} }()
					if (body == nil) {
						return xaXaoEtaCont(expr, funs, globs, stypes, kstk)
					} else {
						return xaXaoEtaEval(
							alHead(body),
							nshad,
							funs,
							globs,
							stypes,
							alCons([]any{4, pfx, nshad, nil, alTail(body)}, kstk),
						)
					}
				}
			} else if alEqual(hn, "cond") {
				if (args == nil) {
					return xaXaoEtaCont(expr, funs, globs, stypes, kstk)
				} else {
					return xaXaoEtaCondStart(args, shad, nil, funs, globs, stypes, kstk)
				}
			} else if alEqual(hn, "case") {
				if ((pairp(args) == nil) || (pairp(alTail(args)) == nil)) {
					return xaXaoEtaCont(expr, funs, globs, stypes, kstk)
				} else {
					return xaXaoEtaEval(
						alHead(args),
						shad,
						funs,
						globs,
						stypes,
						alCons([]any{6, hd, shad, alTail(args)}, kstk),
					)
				}
			} else {
				lowhn := stringDowncase(hn)
				args1 := func() any {
					if ((alEqual(lowhn, "funcall") || alEqual(lowhn, "__xa_b_funcall")) &&
						(xaSbHasP(hn, shad) == nil) &&
						(xaSbHasP(lowhn, shad) == nil) &&
						pairp(args) &&
						symbolp(alHead(args)) &&
						(!(alHead(args) == nil))) {
						callee := alHead(args)
						cargs := alTail(args)
						epmask := xaXaoCalleeEffMask(alStr(callee), xaListLen(cargs), nil, shad, stypes)
						wcallee := xaXaoEtaWrapFn(callee, shad, funs, globs)
						wcargs := func() any { if (epmask == nil) { return cargs }; return xaXaoEtaWrapCallArgs(cargs, epmask, shad, funs, globs, nil) }()
						return alCons(wcallee, wcargs)
					} else if ((alEqual(lowhn, "apply") || alEqual(lowhn, "__xa_b_apply")) &&
						(xaSbHasP(hn, shad) == nil) &&
						(xaSbHasP(lowhn, shad) == nil) &&
						pairp(args) &&
						pairp(alTail(args)) &&
						symbolp(alHead(args)) &&
						(!(alHead(args) == nil))) {
						callee := alHead(args)
						cargs := alTail(args)
						npos := (xaListLen(cargs) - 1)
						epmask := func() any { if (npos > 0) { return xaXaoCalleeEffMask(alStr(callee), npos, true, shad, stypes) }; return nil }()
						wcallee := xaXaoEtaWrapFn(callee, shad, funs, globs)
						wcargs := func() any { if (epmask == nil) { return cargs }; return xaXaoEtaWrapApplyArgs(cargs, npos, epmask, shad, funs, globs, nil) }()
						return alCons(wcallee, wcargs)
					} else {
						epmask := xaXaoCalleeEffMask(hn, xaListLen(args), nil, shad, stypes)
						if (epmask == nil) {
							return args
						} else {
							return xaXaoEtaWrapCallArgs(args, epmask, shad, funs, globs, nil)
						}
					}
				}()
				if (args1 == nil) {
					return xaXaoEtaCont(expr, funs, globs, stypes, kstk)
				} else {
					return xaXaoEtaEval(
						alHead(args1),
						shad,
						funs,
						globs,
						stypes,
						alCons([]any{0, shad, []any{hd}, alTail(args1), true}, kstk),
					)
				}
			}
		}
	}
}

// Starts rewriting the next `cond` clause in `xa-xao-eta-eval`.
func xaXaoEtaCondStart(cls any, shad any, done any, funs any, globs any, stypes any, kstk any) any {
	if (cls == nil) {
		return xaXaoEtaCont(alCons(alSym("cond"), reverse(done)), funs, globs, stypes, kstk)
	} else {
		cl := alHead(cls)
		if (pairp(cl) && alTruthy(xaProperListP(cl))) {
			return xaXaoEtaEval(
				alHead(cl),
				shad,
				funs,
				globs,
				stypes,
				alCons([]any{5, shad, done, alTail(cls), nil, alTail(cl)}, kstk),
			)
		} else {
			return xaXaoEtaCondStart(alTail(cls), shad, alCons(cl, done), funs, globs, stypes, kstk)
		}
	}
}

// Starts rewriting the next `case` clause body while leaving its datum keys untouched.
func xaXaoEtaCaseStart(hd any, scrut any, cls any, shad any, done any, funs any, globs any, stypes any, kstk any) any {
	if (cls == nil) {
		return xaXaoEtaCont(alCons(hd, alCons(scrut, reverse(done))), funs, globs, stypes, kstk)
	} else {
		cl := alHead(cls)
		if (pairp(cl) && pairp(alTail(cl))) {
			return xaXaoEtaEval(
				nth(1, cl),
				shad,
				funs,
				globs,
				stypes,
				alCons([]any{7, hd, scrut, shad, done, alTail(cls), alHead(cl), nil, alTail(alTail(cl))}, kstk),
			)
		} else {
			return xaXaoEtaCaseStart(hd, scrut, alTail(cls), shad, alCons(cl, done), funs, globs, stypes, kstk)
		}
	}
}

// Continuation step for `xa-xao-eta-eval` rebuilding transformed expressions bottom-up.
func xaXaoEtaCont(val any, funs any, globs any, stypes any, kstk any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		k := alHead(fr)
		if alEqual(k, 0) {
			shad := nth(1, fr)
			ndone := alCons(val, nth(2, fr))
			todo := nth(3, fr)
			if (todo == nil) {
				return xaXaoEtaCont(reverse(ndone), funs, globs, stypes, rem)
			} else {
				return xaXaoEtaEval(
					alHead(todo),
					shad,
					funs,
					globs,
					stypes,
					alCons([]any{0, shad, ndone, alTail(todo), nth(4, fr)}, rem),
				)
			}
		} else if alEqual(k, 1) {
			hd := nth(1, fr)
			bdone := alCons([]any{nth(3, fr), val}, nth(2, fr))
			btodo := nth(4, fr)
			isstar := nth(8, fr)
			evalshad := func() any { if alTruthy(isstar) { return xaSymSetAddList(xaO2LetBndNames([]any{[]any{nth(3, fr), nil}}, nil), nth(5, fr)) }; return nth(5, fr) }()
			nshad := func() any { if alTruthy(isstar) { return evalshad }; return nth(6, fr) }()
			body := nth(7, fr)
			if (btodo == nil) {
				return xaXaoEtaEval(
					alHead(body),
					nshad,
					funs,
					globs,
					stypes,
					alCons([]any{2, hd, reverse(bdone), nshad, nil, alTail(body)}, rem),
				)
			} else {
				b0 := alHead(btodo)
				if (pairp(b0) && pairp(alTail(b0))) {
					return xaXaoEtaEval(
						nth(1, b0),
						evalshad,
						funs,
						globs,
						stypes,
						alCons([]any{1, hd, bdone, alHead(b0), alTail(btodo), evalshad, nshad, body, isstar}, rem),
					)
				} else {
					return xaXaoEtaCont(alCons(hd, alCons(reverse(bdone), body)), funs, globs, stypes, rem)
				}
			}
		} else if alEqual(k, 2) {
			ndone := alCons(val, nth(4, fr))
			todo := nth(5, fr)
			if (todo == nil) {
				return xaXaoEtaCont(alCons(nth(1, fr), alCons(nth(2, fr), reverse(ndone))), funs, globs, stypes, rem)
			} else {
				return xaXaoEtaEval(
					alHead(todo),
					nth(3, fr),
					funs,
					globs,
					stypes,
					alCons([]any{2, nth(1, fr), nth(2, fr), nth(3, fr), ndone, alTail(todo)}, rem),
				)
			}
		} else if alEqual(k, 3) {
			body := nth(4, fr)
			return xaXaoEtaEval(
				alHead(body),
				nth(3, fr),
				funs,
				globs,
				stypes,
				alCons([]any{4, []any{nth(1, fr), nth(2, fr), val}, nth(3, fr), nil, alTail(body)}, rem),
			)
		} else if alEqual(k, 4) {
			ndone := alCons(val, nth(3, fr))
			todo := nth(4, fr)
			if (todo == nil) {
				return xaXaoEtaCont(xaAppendFast(nth(1, fr), reverse(ndone)), funs, globs, stypes, rem)
			} else {
				return xaXaoEtaEval(
					alHead(todo),
					nth(2, fr),
					funs,
					globs,
					stypes,
					alCons([]any{4, nth(1, fr), nth(2, fr), ndone, alTail(todo)}, rem),
				)
			}
		} else if alEqual(k, 5) {
			ndone := alCons(val, nth(4, fr))
			todo := nth(5, fr)
			if (todo == nil) {
				return xaXaoEtaCondStart(
					nth(3, fr),
					nth(1, fr),
					alCons(reverse(ndone), nth(2, fr)),
					funs,
					globs,
					stypes,
					rem,
				)
			} else {
				return xaXaoEtaEval(
					alHead(todo),
					nth(1, fr),
					funs,
					globs,
					stypes,
					alCons([]any{5, nth(1, fr), nth(2, fr), nth(3, fr), ndone, alTail(todo)}, rem),
				)
			}
		} else if alEqual(k, 6) {
			return xaXaoEtaCaseStart(nth(1, fr), val, nth(3, fr), nth(2, fr), nil, funs, globs, stypes, rem)
		} else {
			ndone := alCons(val, nth(7, fr))
			todo := nth(8, fr)
			if (todo == nil) {
				return xaXaoEtaCaseStart(
					nth(1, fr),
					nth(2, fr),
					nth(5, fr),
					nth(3, fr),
					alCons(alCons(nth(6, fr), reverse(ndone)), nth(4, fr)),
					funs,
					globs,
					stypes,
					rem,
				)
			} else {
				return xaXaoEtaEval(
					alHead(todo),
					nth(3, fr),
					funs,
					globs,
					stypes,
					alCons([]any{
						7,
						nth(1, fr),
						nth(2, fr),
						nth(3, fr),
						nth(4, fr),
						nth(5, fr),
						nth(6, fr),
						ndone,
						alTail(todo),
					}, rem),
				)
			}
		}
	}
}

// Rewrites a list of expressions under lexical shadow set `shad` via `xa-xao-eta-eval`.
func xaXaoEtaExprList(exprs any, shad any, funs any, globs any, stypes any, acc any) any {
	if (exprs == nil) {
		return reverse(acc)
	} else {
		return xaXaoEtaExprList(
			alTail(exprs),
			shad,
			funs,
			globs,
			stypes,
			alCons(xaXaoEtaEval(alHead(exprs), shad, funs, globs, stypes, nil), acc),
		)
	}
}

// Applies `xa-xao-eta-expr-list` across every local function body in `names`.
func xaXaoEtaFunsLoop(names any, funs any, globs any, stypes any, nfuns any) any {
	if (names == nil) {
		return nfuns
	} else {
		fn := alHead(names)
		frec := xaSbGetVal(fn, funs)
		if ((frec == nil) || (nth(3, frec) == nil)) {
			return xaXaoEtaFunsLoop(alTail(names), funs, globs, stypes, nfuns)
		} else {
			shad := xaSymSetAddList(nth(2, frec), nil)
			nbody := xaXaoEtaExprList(nth(3, frec), shad, funs, globs, stypes, nil)
			nrec := []any{nth(0, frec), nth(1, frec), nth(2, frec), nbody}
			return xaXaoEtaFunsLoop(alTail(names), funs, globs, stypes, xaSbPut(fn, nrec, nfuns))
		}
	}
}

// Eta-wraps direct effectful function arguments passed to effect-polymorphic callees in an XAO module so cross-unit linking emits `xfn:` instead of `xclo:`.
func xaXaoEtaWrapEffpolyMod(mod any) any {
	tt := xaCmodTyptbl(mod)
	stypes := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
	if (stypes == nil) {
		return mod
	} else {
		funs := xaCmodXcmfuns(mod)
		globs := xaCmodXcmglobs(mod)
		nfuns := xaXaoEtaFunsLoop(xaCmodXcmfunord(mod), funs, globs, stypes, funs)
		ntops := xaXaoEtaExprList(xaCmodXcmtops(mod), nil, funs, globs, stypes, nil)
		return xaCmodUpd(mod, _funs, nfuns, _tops, ntops)
	}
}

// Find a user definition owned by the embedded parser/stdlib, not merely a name sharing its prefix.
func xaXaoStdConflict(std any, defs any) any {
	if (std == nil) {
		return nil
	} else {
		f := alHead(std)
		if (pairp(f) && pairp(alTail(f)) && symbolp(nth(1, f))) {
			nm := stringDowncase(alStr(nth(1, f)))
			if (alTruthy(xaPrepStdNameP(nm)) && alTruthy(xaSbHasP(nm, defs))) {
				return nm
			} else {
				return xaXaoStdConflict(alTail(std), defs)
			}
		} else {
			return xaXaoStdConflict(alTail(std), defs)
		}
	}
}

// Reject private embedded helpers in user units (after struct/data expansion). A unit that carries the complete
// self-hosted stdlib may supply its xa-std-* names; other compiler modules can still use unrelated xa-std-* names.
func xaXaoChkReservedDefs(forms any) any {
	if (xaXaoHasXaDefP(forms) == nil) {
		return true
	} else {
		defs := xaPrepUserStdDefs(forms, nil)
		std := xaStdEmbeddedForms()
		pdef := xaPrepFirstPrivateDef(forms, xaPrepStdPrivateNames(std, nil))
		conflict := func() any { if (defs == nil) { return nil }; return xaXaoStdConflict(std, defs) }()
		if alTruthy(pdef) {
			panic(alCat("Reserved internal name: ", pdef))
		} else if (alTruthy(conflict) && alTruthy(xaPrepStdMissing(std, defs))) {
			panic(alCat("Reserved internal name: ", conflict))
		} else {
			return true
		}
	}
}

// Cheap pre-filter for `xa-xao-chk-reserved-defs`: does any top-level definition name start with `xa-`?
func xaXaoHasXaDefP(forms any) any {
	if (forms == nil) {
		return nil
	} else {
		f := alHead(forms)
		nm := func() any {
			if (pairp(f) &&
				symbolp(alHead(f)) &&
				pairp(alTail(f)) &&
				alTruthy(xaPrepDefHeadP(stringDowncase(alStr(alHead(f)))))) {
				return xaDefHdrName(nth(1, f))
			} else {
				return nil
			}
		}()
		ns := func() any { if (nm == nil) { return "" }; return stringDowncase(alStr(nm)) }()
		if ((alLen(ns) >= 3) && alEqual(alSub(ns, 0, 3), "xa-")) {
			return true
		} else {
			return xaXaoHasXaDefP(alTail(forms))
		}
	}
}

// Validate that every entry of an XAO externs alist is a well-formed `(name . arity|mask-spec)` pair.
func xaXaoChkExtalist(xs any) any {
	if (xs == nil) {
		return true
	} else if (!pairp(xs)) {
		panic("Malformed XAO externs list")
	} else {
		e := alHead(xs)
		if (!pairp(e)) {
			panic("Malformed XAO externs entry")
		} else {
			k := alHead(e)
			v := alTail(e)
			kok := ((symbolp(k) && (!(k == nil))) || stringp(k))
			vok := func() any {
				if numberp(v) {
					return true
				} else if (pairp(v) && numberp(alHead(v))) {
					r := alTail(v)
					return (numberp(r) || (pairp(r) && numberp(alHead(r)) && numberp(alTail(r))))
				} else {
					return nil
				}
			}()
			if (alTruthy(kok) && alTruthy(vok)) {
				return xaXaoChkExtalist(alTail(xs))
			} else {
				panic("Malformed XAO externs entry")
			}
		}
	}
}

// Validate a linker `(__xa_data_base "name" base)` pin: a nonempty type name and a fixnum base on the ADT tag grid
// (1000 + 64 * h, 0 <= h < 100000) that `xa-data-alloc-base-loop` could have produced.
func xaXaoDbasePinOkP(m any) any {
	return alAnd(
		pairp(alTail(m)),
		func() any {
			return alAnd(
				pairp(alTail(alTail(m))),
				func() any {
					return alAnd(
						(alTail(alTail(alTail(m))) == nil),
						func() any {
							return alAnd(
								stringp(nth(1, m)),
								func() any {
									return alAnd(
										(alLen(nth(1, m)) > 0),
										func() any {
											return alAnd(
												numberp(nth(2, m)),
												func() any {
													return alAnd(
														xaFixnumFits(nth(2, m)),
														func() any {
															return ((nth(2, m) >= 1000) && (nth(2, m) < 6401000) && alEqual(alMod((nth(2, m) - 1000), 64), 0))
														},
													)
												},
											)
										},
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

// Validate that every XAO interface item is a well-formed `(xif-meta ...)`, `(xif-sig ...)`, or `(xif-ustd "name")` tuple.
func xaXaoChkIfitems(xs any) any {
	if (xs == nil) {
		return true
	} else if (!pairp(xs)) {
		panic("Malformed XAO interface items")
	} else {
		it := alHead(xs)
		if alTruthy(xaXifItemKindP(it, "xif-meta")) {
			if (pairp(alTail(it)) &&
				(alTail(alTail(it)) == nil) &&
				alTruthy(func() any {
					m := nth(1, it)
					return alAnd(
						pairp(m),
						func() any {
							return alAnd(
								symbolp(alHead(m)),
								func() any {
									return func() any {
										mh := stringDowncase(alStr(alHead(m)))
										return alOr(
											alEqual(mh, "__xa_struct_meta"),
											func() any {
												return alOr(
													alEqual(mh, "__xa_data_meta"),
													func() any {
														return alOr(
															alAnd(alEqual(mh, "__xa_data_base"), func() any { return xaXaoDbasePinOkP(m) }),
															func() any {
																return alOr(
																	alAnd(alEqual(mh, "__xa_type_meta"), func() any { return xaTaValidMetaP(m) }),
																	func() any {
																		return alOr(
																			alAnd(alEqual(mh, "__xa_mod_meta"), func() any { return xaModValidMetaP(m) }),
																			func() any {
																				return alAnd(xaStrIn(mh, "__xa_trait_meta", "__xa_impl_meta"), func() any { return xaTrValidMetaP(m) })
																			},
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
				}())) {
				return xaXaoChkIfitems(alTail(xs))
			} else {
				panic("Malformed XAO interface meta item")
			}
		} else if alTruthy(xaXifItemKindP(it, "xif-sig")) {
			if (pairp(alTail(it)) &&
				pairp(alTail(alTail(it))) &&
				pairp(alTail(alTail(alTail(it)))) &&
				(alTail(alTail(alTail(alTail(it)))) == nil) &&
				stringp(nth(1, it)) &&
				numberp(nth(2, it)) &&
				alTruthy(func() any {
					st := nth(3, it)
					return alAnd(
						pairp(st),
						func() any {
							return alAnd(
								symbolp(alHead(st)),
								func() any {
									return alAnd(
										func() any {
											sh := stringDowncase(alStr(alHead(st)))
											return (alEqual(sh, "def") || alEqual(sh, "defun"))
										}(),
										func() any {
											return alAnd(
												pairp(alTail(st)),
												func() any {
													return alAnd(
														pairp(alTail(alTail(st))),
														func() any {
															return func() any {
																hdn := xaDefHdrName(nth(1, st))
																return (symbolp(hdn) && alEqual(stringDowncase(alStr(hdn)), stringDowncase(nth(1, it))))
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
				}())) {
				return xaXaoChkIfitems(alTail(xs))
			} else {
				panic("Malformed XAO interface sig item")
			}
		} else if alTruthy(xaXifItemKindP(it, "xif-ustd")) {
			if (pairp(alTail(it)) &&
				(alTail(alTail(it)) == nil) &&
				stringp(nth(1, it)) &&
				(alLen(nth(1, it)) > 0)) {
				return xaXaoChkIfitems(alTail(xs))
			} else {
				panic("Malformed XAO interface ustd item")
			}
		} else {
			panic("Unknown XAO interface item")
		}
	}
}

// Validate and unpack `(externs-alist [interface-items])`, failing closed on trailing forms or malformed items.
func xaXaoUnpackExtforms(extforms any) any {
	if (extforms == nil) {
		return alCons(nil, nil)
	} else if (!pairp(extforms)) {
		panic("Malformed XAO extforms")
	} else if (alTail(extforms) == nil) {
		_ok := xaXaoChkExtalist(alHead(extforms))
		return alCons(alHead(extforms), nil)
	} else if (pairp(alTail(extforms)) && (alTail(alTail(extforms)) == nil)) {
		_ok1 := xaXaoChkExtalist(alHead(extforms))
		_ok2 := xaXaoChkIfitems(alHead(alTail(extforms)))
		return alCons(alHead(extforms), alHead(alTail(extforms)))
	} else {
		panic("Malformed XAO extforms: unexpected trailing forms")
	}
}

// Format AArch64 `(tag offset sym)` relocations as `XAO1` text lines.
func xaXaoFmtRelsA64(rels any, acc any) any {
	if (rels == nil) {
		return acc
	} else {
		r := alHead(rels)
		ln := xaCat5(nth(0, r), " ", alStr(nth(1, r)), " ", alCat(xaXaoEsc(nth(2, r)), "\n"))
		return xaXaoFmtRelsA64(alTail(rels), alCons(ln, acc))
	}
}

// Serialize an AArch64 compiled object (with `ARCH aarch64` header) into `XAO1` text format.
func xaXaoFormatA64(objid any, initsym any, tres any, gres any, mres any, cres any, expnames any, mod any, userTextEnd any) any {
	a0 := alCons(xaCat3("XAO1 ", objid, "\n"), nil)
	a0a := alCons("ARCH aarch64\n", a0)
	a1 := alCons(xaCat3("INIT ", initsym, "\n"), a0a)
	a2 := alCons(xaCat3("TEXT_LEN ", alStr(alHead(tres)), "\n"), a1)
	a3 := alCons(xaCat3("TEXT_HEX ", nth(1, tres), "\n"), a2)
	a4 := xaXaoFmtDefs("TEXT_DEF", nth(2, tres), a3)
	a5 := xaXaoFmtRelsA64(nth(3, tres), a4)
	a6 := alCons(xaCat3("GDATA_LEN ", alStr(alHead(gres)), "\n"), a5)
	a7 := alCons(xaCat3("GDATA_HEX ", nth(1, gres), "\n"), a6)
	a8 := xaXaoFmtDefs("GDATA_DEF", nth(2, gres), a7)
	a8b := alCons(xaCat3("MDATA_LEN ", alStr(alHead(mres)), "\n"), a8)
	a8c := alCons(xaCat3("MDATA_HEX ", nth(1, mres), "\n"), a8b)
	a8d := xaXaoFmtDefs("MDATA_DEF", nth(2, mres), a8c)
	a9 := alCons(xaCat3("CDATA_LEN ", alStr(alHead(cres)), "\n"), a8d)
	a10 := alCons(xaCat3("CDATA_HEX ", nth(1, cres), "\n"), a9)
	a11 := xaXaoFmtDefs("CDATA_DEF", nth(2, cres), a10)
	a12 := xaXaoFmtRels("CDATA_REL64", nth(3, cres), a11)
	a13 := xaXaoFmtExports(expnames, mod, a12)
	a13b := xaXaoFmtBtblFuns(xaCmodXcmfunord(mod), mod, a13)
	a13c := xaXaoFmtBtblLams(xaCmodXcmdata(mod), mod, a13b)
	a13d := xaXaoFmtUserTextEnd(userTextEnd, a13c)
	pubs := xaShakeCollectPub(xaCmodXcmfunord(mod), xaCmodXcmlocals(mod), nil)
	__th_1 := a13d
	__th_2 := xaXaoFmtUniqExports(pubs, xaCmodUtbl(mod), __th_1)
	__th_3 := xaXaoFmtUniqChecked(mod, __th_2)
	__th_4 := xaXaoFmtCapExports(pubs, mod, __th_3)
	__th_5 := xaXaoFmtCapChecked(mod, __th_4)
	__th_6 := xaXaoFmtGlobFlag(mod, " ?xe ", "EFF_ESCAPE 1\n", __th_5)
	__th_7 := xaXaoFmtGlobFlag(mod, " ?xi ", "PURE_IND_CALL 1\n", __th_6)
	__th_8 := alCons("END\n", __th_7)
	return xaJoinRev(__th_8)
}

// Extract the declared return counts (including single-value `-> T`) from sibling `xif-sig` interface stubs (expanding
// `alias-metas` first) so AIR lowering knows extern arities; a stub without `->` records nothing (its count stays unknown).
func xaXaoA64MvRetMap(items any, aliasMetas any, acc any) any {
	if (items == nil) {
		return acc
	} else {
		it := alHead(items)
		if alTruthy(xaXifItemKindP(it, "xif-sig")) {
			nm := stringDowncase(nth(1, it))
			stub0 := nth(3, it)
			stub := func() any {
				if (aliasMetas == nil) {
					return stub0
				} else {
					ex := xaExpandTypeAliasesIf([]any{stub0}, aliasMetas)
					if pairp(ex) {
						return alHead(ex)
					} else {
						return stub0
					}
				}
			}()
			sig := xaSplitDefunSig(alTail(alTail(alTail(stub))))
			rawret := func() any { if alTruthy(alHead(sig)) { return nth(1, sig) }; return nil }()
			rc := func() any { if alTruthy(alHead(sig)) { return xaAirLRetCountFromType(rawret) }; return 1 }()
			sname := func() any { if (pairp(alTail(stub)) && symbolp(nth(1, stub))) { return stringDowncase(alStr(nth(1, stub))) }; return nm }()
			acc1 := func() any { if alTruthy(alHead(sig)) { return xaSbPut(nm, rc, acc) }; return acc }()
			acc2 := func() any { if (alTruthy(alHead(sig)) && (!(alEqual(sname, nm)))) { return xaSbPut(sname, rc, acc1) }; return acc1 }()
			return xaXaoA64MvRetMap(alTail(items), aliasMetas, acc2)
		} else {
			return xaXaoA64MvRetMap(alTail(items), aliasMetas, acc)
		}
	}
}

// Build the extern `(arity retcnt capmask)` signature table consumed by AIR lowering. An extern without a declared
// return count (an untyped sibling whose inferred `values` arity is not exported) is dynamic (-1): its callers receive
// through the MV marker exactly as for `funcall`, so a cross-unit `bind` sees every value a whole-program build does.
func xaXaoA64ExtSigsLoop(extlist any, localSet any, mvRetMap any, acc any) any {
	if (extlist == nil) {
		return acc
	} else {
		ent := alHead(extlist)
		sym := alHead(ent)
		raw := alTail(ent)
		ar := func() any { if pairp(raw) { return alHead(raw) }; return raw }()
		rest := func() any { if pairp(raw) { return alTail(raw) }; return 0 }()
		cmask0 := func() any { if pairp(rest) { return alTail(rest) }; return 0 }()
		cmask := func() any { if numberp(cmask0) { return cmask0 }; return 0 }()
		nm := xaXaoExtName(sym)
		if (!(xaSbGet(nm, localSet) == nil)) {
			return xaXaoA64ExtSigsLoop(alTail(extlist), localSet, mvRetMap, acc)
		} else {
			mvh := xaSbGet(nm, mvRetMap)
			rc := func() any { if (mvh == nil) { return -1 }; return alTail(mvh) }()
			return xaXaoA64ExtSigsLoop(alTail(extlist), localSet, mvRetMap, xaSbPut(nm, []any{ar, rc, cmask}, acc))
		}
	}
}

// Map external sibling function names to their cross-object `xfn:<name>` and `xclo:<name>` labels.
func xaXaoA64ExtLblsLoop(extlist any, localSet any, acc any) any {
	if (extlist == nil) {
		return acc
	} else {
		ent := alHead(extlist)
		sym := alHead(ent)
		raw := alTail(ent)
		ar := func() any { if pairp(raw) { return alHead(raw) }; return raw }()
		nm := xaXaoExtName(sym)
		if (!(xaSbGet(nm, localSet) == nil)) {
			return xaXaoA64ExtLblsLoop(alTail(extlist), localSet, acc)
		} else {
			return xaXaoA64ExtLblsLoop(
				alTail(extlist),
				localSet,
				xaSbPut(nm, []any{alCat("xfn:", nm), alCat("xclo:", nm), ar}, acc),
			)
		}
	}
}

// Overlay local module function labels on top of the extern label map so local definitions shadow externs.
func xaXaoA64OverlayMap[Tk any, Tv any](keys []Tk, src map[Tk]Tv, dst map[Tk]Tv) map[Tk]Tv {
	if (keys == nil) {
		return dst
	} else {
		k := alHead(keys)
		h := xaSbGet(k, src)
		return xaXaoA64OverlayMap(
			alTail(keys),
			src,
			func() any { if (h == nil) { return dst }; return xaSbPut(k, alTail(h), dst) }(),
		)
	}
}

// Emit AArch64 branch trampolines for the five runtime-to-stdlib hooks when building the stdlib object.
func xaXaoOptHooksA64(localSet any, force any) any {
	if (!(alTruthy(force) || (!(xaSbGet("xa-std-parse-lisp", localSet) == nil)))) {
		return nil
	} else {
		return []any{
			[]any{alSym("lbl"), "xfn___xa_parse_lisp"},
			[]any{alSym("b"), "xfn:xa-std-parse-lisp"},
			[]any{alSym("lbl"), "xfn___xa_format_sexp"},
			[]any{alSym("b"), "xfn:xa-std-format-sexp"},
			[]any{alSym("lbl"), "xfn___xa_format_program"},
			[]any{alSym("b"), "xfn:xa-std-format-program"},
			[]any{alSym("lbl"), "xfn___xa_sort_keys"},
			[]any{alSym("b"), "xfn:xa-std-sort-keys"},
			[]any{alSym("lbl"), "xfn___xa_f64_parse"},
			[]any{alSym("b"), "xfn:xa-std-f64-parse"},
		}
	}
}

// Compile one AArch64 incremental module through AIR lowering and AArch64 codegen into `XAO1` or `XAO7`.
// !caps: (!jit !io !try)
func xaCompileXaoA64CoreFmt(forms0 any, objid any, extalist any, forcehooks any, ifitems any, xao7P any, xmeP any) any {
	ifm := xaXifPickItemMetas(ifitems, nil)
	unit := func() any { if alTruthy(xmeP) { return xaModXaoPrivmeta(forms0) }; return alCons(forms0, nil) }()
	mforms := xaExpandProgramIf(alHead(unit), ifm)
	privmap := xaModUnitPrivmap(alHead(unit), ifm, alTail(unit))
	_pchk := xaCheckPureSyntax(mforms)
	noTc := xaCliNoTypecheckP()
	strictTc := func() any { if alEqual(objid, "std_") { return nil }; return xaCliStrictTypesP() }()
	mod0a := xaCmodNew()
	mod0b := func() any { if (alTruthy(noTc) || alTruthy(strictTc)) { return xaCmodUpd(mod0a, _o2, []any{nil, nil, nil, xaCflagsWithTc(nil, noTc, strictTc)}) }; return mod0a }()
	mod0 := xaCmodUpd(mod0b, _objpfx, objid)
	mod0e := xaXaoSeedExterns(extalist, mod0)
	mod1a := xaXifScanUnit(mforms, objid, ifitems, ifm, privmap, mod0e)
	mod1 := xaRstlLowerCmod(func() any { if (!(xaSbGet("xa-std-proper-list-p", xaCmodXcmfuns(mod1a)) == nil)) { return mod1a }; return xaXaoSeedExterns([]any{alCons("xa-std-proper-list-p", 1)}, mod1a) }())
	mod1u := xaCheckUniqueMod(xaCheckFnCapsMod(mod1, nil))
	mod1s0 := xaShakeMod(xaTrmKeepImpls(mod1u), nil)
	mod1s := func() any { if alEq(xaCmodXcmfunord(mod1s0), xaCmodXcmfunord(mod1u)) { return mod1s0 }; return xaCheckFnCapsMod(mod1s0, nil) }()
	mod1f := xaInferFixparams(mod1s)
	mod1ty := xaXaoEtaWrapEffpolyMod(xaInferTypesMod(mod1f))
	localSet := xaBuildNameSet(xaCmodXcmfunord(mod1ty), nil)
	extalist1 := func() any { if (!(xaSbGet("xa-std-proper-list-p", localSet) == nil)) { return extalist }; return alCons(alCons("xa-std-proper-list-p", 1), extalist) }()
	aliasMetas := xaAppendFast(ifm, xaTaOwnMetas(mforms, ifm))
	mvRetMap := xaXaoA64MvRetMap(ifitems, aliasMetas, map[any]any{})
	extSigs := xaXaoA64ExtSigsLoop(extalist1, localSet, mvRetMap, map[any]any{})
	fnLblMapExt := xaXaoA64ExtLblsLoop(extalist1, localSet, map[any]any{})
	topFn := xaAirPickTopFnPfx(xaCmodXcmfuns(mod1ty), fnLblMapExt, alCat("xa_top_", objid), 0)
	lr := xaAirLLowerModCmodOpts(mod1ty, topFn, []any{alCat("xao_", objid), true, extSigs})
	hmod := func() any { if alTruthy(xaAirErrP(lr)) { return func() any { panic(alTail(lr)) }() }; return alTail(lr) }()
	hfuncs0 := xaAirModFuncs(hmod)
	modData := xaAirModData(hmod)
	fnLblMapLoc := xaAirBuildFnLblMap(mod1ty, topFn)
	fnLblMap0 := xaXaoA64OverlayMap(mapKeys(fnLblMapLoc), fnLblMapLoc, fnLblMapExt)
	fnLblMap := xaAirRegLiftedLamsPfxLoop(hfuncs0, fnLblMap0, objid, 0)
	lamDacc := xaAirEmitLamClosLoop(hfuncs0, fnLblMap, topFn, xaCmodXcmfuns(mod1ty), xaCmodXcmdata(mod1ty))
	cmod0b := xaBeA64CmodSetData(mod1ty, lamDacc)
	dataMap := xaBeA64BuildDataMapLoop(modData, map[any]any{})
	lmod := xaAirOptCompileHmod(nil, hmod)
	lfuncs := xaAirModFuncs(lmod)
	fSp := xaAirSplitTopFn(lfuncs, topFn, xaCmodXcmfuns(cmod0b), nil, nil)
	uRes := xaBeA64CompileModLoopOpts(alHead(fSp), fnLblMap, dataMap, cmod0b, nil, nil, nil)
	uPl := func() any { if alTruthy(xaAirErrP(uRes)) { return func() any { panic(alTail(uRes)) }() }; return alTail(uRes) }()
	uIrs := nth(0, uPl)
	cmod0c1 := xaBeA64CmodResetCode(nth(1, uPl))
	tRes := func() any { if (alTail(fSp) == nil) { return xaAirOk([]any{nil, cmod0c1}) }; return xaBeA64CompileModLoopOpts(alTail(fSp), fnLblMap, dataMap, cmod0c1, nil, nil, nil) }()
	tPl := func() any { if alTruthy(xaAirErrP(tRes)) { return func() any { panic(alTail(tRes)) }() }; return alTail(tRes) }()
	tIrs := nth(0, tPl)
	cmod0c := xaBeA64CmodResetCode(nth(1, tPl))
	hookIr := xaXaoOptHooksA64(localSet, forcehooks)
	initlbl := alCat("xa_init_", objid)
	ipr := xaBeA64InitProgramIrAs(initlbl, true, cmod0c, topFn, fnLblMap)
	mod5 := alHead(ipr)
	initIr := alTail(ipr)
	btEndLbl := alCat(objid, "xbt_end")
	codeForms := reverse(
		xaRevPrepend(
			initIr,
			xaRevPrepend(
				hookIr,
				xaBeA64FlattenIrs(tIrs, alCons([]any{alSym("lbl"), btEndLbl}, xaBeA64FlattenIrs(uIrs, nil))),
			),
		),
	)
	tres0 := func() any { if alTruthy(xao7P) { return xaBeA64EncTextXaoBin(codeForms) }; return xaBeA64EncTextXao(codeForms) }()
	utePr := xaXaoExtractUserTextEnd(nth(2, tres0), btEndLbl, nil)
	userTextEnd := alHead(utePr)
	tres := []any{nth(0, tres0), nth(1, tres0), alTail(utePr), nth(3, tres0)}
	g2 := xaEmitDataBigslots(reverse(xaCmodXcmbigord(mod5)), mod5, nil)
	g3 := xaEmitDataQuoslots(reverse(xaCmodXcmquos(mod5)), mod5, g2)
	g4 := xaEmitDataSymslots(reverse(xaCmodXcmsymord(mod5)), mod5, g3)
	ga := xaBeA64X86dataToA64Loop(reverse(g4), nil)
	gres := func() any { if alTruthy(xao7P) { return xaBeA64EncDataXaoBin(ga) }; return xaBeA64EncDataXao(ga) }()
	m1 := xaEmitDataGlobs(reverse(xaCmodXcmglobord(mod5)), mod5, nil)
	ma := xaBeA64X86dataToA64Loop(reverse(m1), nil)
	mres := func() any { if alTruthy(xao7P) { return xaBeA64EncDataXaoBin(ma) }; return xaBeA64EncDataXao(ma) }()
	c1 := xaEmitDataSymstrs(reverse(xaCmodXcmsymord(mod5)), mod5, nil)
	c2 := xaEmitDataBigstrs(reverse(xaCmodXcmbigord(mod5)), mod5, c1)
	c3 := xaEmitDataStrs(reverse(xaCmodXcmstrord(mod5)), mod5, c2)
	c4 := xaRevPrepend(reverse(xaCmodXcmdata(mod5)), c3)
	c5 := xaEmitDataFnclos(xaCmodXcmfunord(mod5), mod5, c4)
	ca := xaBeA64X86dataToA64Loop(reverse(c5), nil)
	cres := func() any { if alTruthy(xao7P) { return xaBeA64EncDataXaoBin(ca) }; return xaBeA64EncDataXao(ca) }()
	expnames := xaExportNamesFor(mod5)
	if alTruthy(xao7P) {
		return xaXao7Format(objid, initlbl, nil, tres, gres, mres, cres, expnames, mod5, true, userTextEnd)
	} else {
		return xaXaoFormatA64(objid, initlbl, tres, gres, mres, cres, expnames, mod5, userTextEnd)
	}
}

// Compile one AArch64 module into `XAO1` text format.
// !caps: (!jit !io !try)
func xaCompileXaoA64Core(forms0 any, objid any, extalist any, forcehooks any, ifitems any) any {
	return xaCompileXaoA64CoreFmt(forms0, objid, extalist, forcehooks, ifitems, nil, nil)
}

// Compile one AArch64 module into `XAO7` binary format.
// !caps: (!jit !io !try)
func xaCompileXao7A64Core(forms0 any, objid any, extalist any, forcehooks any, ifitems any) any {
	return xaCompileXaoA64CoreFmt(forms0, objid, extalist, forcehooks, ifitems, true, nil)
}

// Compile the AIR-based AArch64 runtime (with trampolines and JIT symtab) into `_runtime` `XAO1` or `XAO7`.
func xaCompileRtXaoA64Fmt(xao7P any) any {
	rtPr := xaAirRtFullModAndLblMap("aarch64")
	rtMod := alHead(rtPr)
	rtFnLblMap := alTail(rtPr)
	cmod0 := xaCmodUpd(xaCmodNew(), _objpfx, "_rt_")
	rtRes := xaBeA64CompileModParOpts(rtMod, rtFnLblMap, cmod0, nil, true, nil, nil)
	rtPl := func() any { if alTruthy(xaAirErrP(rtRes)) { return func() any { panic(alTail(rtRes)) }() }; return alTail(rtRes) }()
	rtIrs := nth(0, rtPl)
	cmod1 := xaBeA64CmodResetCode(nth(1, rtPl))
	rtCode := reverse(xaBeA64FlattenIrs(rtIrs, xaRevPrepend(xaBeA64TrampolineIr(), nil)))
	bcloRefs := mapKeys(xaAirRtBcloTable())
	extraC := xaBeA64X86dataToA64Loop(
		reverse(
			xaRevPrepend(
				reverse(xaCmodXcmdata(cmod1)),
				xaEmitDataStrs(reverse(xaCmodXcmstrord(cmod1)), cmod1, nil),
			),
		),
		nil,
	)
	rtData0 := xaAppendFast(xaBeA64RtDataForOpts(bcloRefs, nil), extraC)
	defLbls := func() any {
		__th_1 := xaSbPut("xa_bss_base", true, map[any]any{})
		__th_2 := xaBeA64CollectLblsInto(rtCode, __th_1)
		return xaBeA64CollectLblsInto(rtData0, __th_2)
	}()
	jitSyms := xaAirRtFilterDefinedSyms(xaAirRtJitSymsFrom(rtFnLblMap), defLbls, nil)
	rtData := xaAppendFast(xaBeA64RtDataForOpts(bcloRefs, jitSyms), extraC)
	tres := func() any { if alTruthy(xao7P) { return xaBeA64EncTextXaoBin(rtCode) }; return xaBeA64EncTextXao(rtCode) }()
	gres := []any{0, "", nil, nil}
	mres := []any{0, "", nil, nil}
	cres := func() any { if alTruthy(xao7P) { return xaBeA64EncDataXaoBin(rtData) }; return xaBeA64EncDataXao(rtData) }()
	if alTruthy(xao7P) {
		return xaXao7Format("_runtime", nil, true, tres, gres, mres, cres, nil, xaCmodNew(), true, 0)
	} else {
		return xaXaoFormatA64("_runtime", "NONE", tres, gres, mres, cres, nil, xaCmodNew(), 0)
	}
}

// Compile the AArch64 runtime into `XAO1` text format.
func xaCompileRtXaoA64() any {
	return xaCompileRtXaoA64Fmt(nil)
}

// Compile the AArch64 runtime into `XAO7` binary format.
func xaCompileRtXao7A64() any {
	return xaCompileRtXaoA64Fmt(true)
}

// Compile the embedded standard library for AArch64 into a `std_` `XAO1` object.
// !caps: (!jit !io !try)
func xaCompileStdlibXaoA64() any {
	return xaCompileXaoA64Core(xaStdEmbeddedForms(), "std_", nil, true, nil)
}

// Compile the embedded standard library for AArch64 into a `std_` `XAO7` object.
// !caps: (!jit !io !try)
func xaCompileStdlibXao7A64() any {
	return xaCompileXao7A64Core(xaStdEmbeddedForms(), "std_", nil, true, nil)
}

// Public entrypoint compiling user forms and optional extern/interface metadata into an AArch64 `XAO1` object.
// !caps: (!jit !io !try)
func xaCompileXaoA64(forms any, objid any, extforms any) any {
	u := xaXaoUnpackExtforms(extforms)
	return xaCompileXaoA64Core(forms, objid, alHead(u), nil, alTail(u))
}

// Public entrypoint compiling user forms and optional extern/interface metadata into an AArch64 `XAO7` object.
// !caps: (!jit !io !try)
func xaCompileXao7A64(forms any, objid any, extforms any) any {
	u := xaXaoUnpackExtforms(extforms)
	return xaCompileXao7A64Core(forms, objid, alHead(u), nil, alTail(u))
}

// Emit the stdlib runtime-bridge hook trampolines (`xfn___xa_*` -> `xfn:xa-std-*`) for an x86-64 AIR XAO unit
// when forced (the `std_` module) or when the unit itself defines `xa-std-parse-lisp`.
func xaXaoOptHooksAirX64(localSet any, force any) any {
	if (!(alTruthy(force) || (!(xaSbGet("xa-std-parse-lisp", localSet) == nil)))) {
		return nil
	} else {
		return reverse(
			xaAsm(
				nil,
				label("xfn___xa_parse_lisp"),
				jmp("xfn:xa-std-parse-lisp"),
				label("xfn___xa_format_sexp"),
				jmp("xfn:xa-std-format-sexp"),
				label("xfn___xa_format_program"),
				jmp("xfn:xa-std-format-program"),
				label("xfn___xa_sort_keys"),
				jmp("xfn:xa-std-sort-keys"),
				label("xfn___xa_f64_parse"),
				jmp("xfn:xa-std-f64-parse"),
			),
		)
	}
}

// Peephole each per-function x86-64 IR list and prepend it (reversed) onto one flat XAO text accumulator.
func xaAirXaoX64FlattenIrs(irs any, mod any, acc any) any {
	if (irs == nil) {
		return acc
	} else {
		opt := xaPeepholeForMod(alHead(irs), mod)
		return xaAirXaoX64FlattenIrs(alTail(irs), mod, xaRevPrepend(opt, acc))
	}
}

// Emit pre-interned `(weight qid . datum)` quotes in order as straight-line `xq_*` slot stores onto a reverse IR
// accumulator, using M4b's buffer-based quote emitter for AIR XAO7 init.
func xaAirXaoX64QuotesBuf(wquos any, qenv any, acc any) any {
	if (wquos == nil) {
		return acc
	} else {
		ent := alTail(alHead(wquos))
		qlbl := xaInitQenvLbl("xq_", alHead(ent), alAt(qenv, 3))
		a1 := xaInitEmitQvalBuf(alTail(ent), 0, qenv, acc)
		return xaAirXaoX64QuotesBuf(alTail(wquos), qenv, xaAsm(a1, movRipr(qlbl, 0)))
	}
}

// Build an XAO unit's `initlbl` routine (symbol/bignum interning and quoted data) and, when top-level forms exist,
// a separate `xa_top_<objpfx>` routine calling the synthetic top-level function (skipped under `--sandbox-worker`), so
// the linker runs every unit's init, then `rt_freeze_const_globals`, then every `xa_top_*` (constants freeze before
// any top-level form runs). Returns `(cmod . ir)` as one peepholed IR list; slot counts stay odd so calls are
// 16-byte aligned. Sandboxed units keep the top-level call inside `initlbl`.
func xaAirXaoX64InitIrAs(initlbl any, allowskip any, cmod any, topFn any, fnLblMap any) any {
	qmod0 := xaCmodUpd(cmod, _code, nil, _cold, nil)
	pi := xaInitPreinternQuotes(reverse(xaCmodXcmquos(qmod0)), 0, 0, 0, nil, qmod0)
	smod2 := nth(3, pi)
	objpfx := xaCmodXcmobjpfx(smod2)
	qenv := []any{xaCmodXcmsyms(smod2), xaCmodXcmstrs(smod2), xaCmodXcmbigs(smod2), objpfx}
	nslots0 := (3 + nth(0, pi))
	nslots := func() any { if ((nslots0 & 1) == 0) { return alWrap((nslots0 + 1)) }; return nslots0 }()
	buf := xaAsm(nil, label(initlbl))
	buf_2 := xaRtProWith(nslots, 0, buf)
	buf_3 := xaInitSymsBuf(reverse(xaCmodXcmsymord(smod2)), objpfx, buf_2)
	buf_4 := xaInitBigsBuf(reverse(xaCmodXcmbigord(smod2)), objpfx, buf_3)
	buf_5 := xaAirXaoX64QuotesBuf(nth(2, pi), qenv, buf_4)
	hasTop := alOr((!(xaCmodXcmtops(smod2) == nil)), func() any { return xaSbHasP(topFn, fnLblMap) })
	topcode := func() any { if alTruthy(hasTop) { return xaAsm(nil, call(xaBeX64FnLbl(topFn, fnLblMap))) }; return nil }()
	splitP := alAnd(allowskip, func() any { return (xaCmodSandboxP(smod2) == nil) })
	tpr := func() any {
		if (!alTruthy(splitP)) {
			return xaEmitInitTopcode(topcode, allowskip, smod2, buf_5)
		} else if (topcode == nil) {
			return alCons(buf_5, smod2)
		} else {
			return xaEmitInitTopcode(
				topcode,
				true,
				smod2,
				xaRtProWith(nslots, 0, xaAsm(xaRtEpiOnto(buf_5), label(alCat("xa_top_", objpfx)))),
			)
		}
	}()
	smod2b := alTail(tpr)
	buf_6 := xaRtEpiOnto(alHead(tpr))
	opt := xaPeepholeForMod(reverse(buf_6), smod2b)
	smod3 := xaCmodUpd(smod2b, _code, nil)
	return alCons(smod3, opt)
}

// Parallel XAO codegen worker: compile one slice of AIR-L functions to x86-64 IR lists on a code-reset copy of
// the pre-interned module with a disjoint label-id base; returns the `xa-be-x64-compile-mod-loop-opts` result.
func xaAirXaoX64ParChunk(task any) any {
	baseId := nth(0, task)
	chunkFuncs := nth(1, task)
	cmod := nth(2, task)
	fnLblMap := nth(3, task)
	dataMap := nth(4, task)
	m0 := xaCmodUpd(
		cmod,
		_code,
		nil,
		_cold,
		nil,
		_id,
		baseId,
		_lams,
		nil,
		_symord,
		nil,
		_strord,
		nil,
		_bigord,
		nil,
		_quos,
		nil,
		_data,
		nil,
	)
	return xaBeX64CompileModLoopOpts(chunkFuncs, fnLblMap, dataMap, m0, nil, nil, nil)
}

// Merge parallel XAO worker results in chunk order: concatenate IR lists and fold each worker's new
// symbol/string/bignum/quote/data interns back into the master module; propagates the first worker error.
func xaAirXaoX64ParMerge(resVec any, idx any, nchunks any, cmod any, newId any, irsRev any, syms any, symord any, strs any, strord any, bigs any, bigord any, quos any, data any) any {
	if (idx >= nchunks) {
		return xaAirOk(
			[]any{
				reverse(irsRev),
				xaCmodUpd(
					cmod,
					_code,
					nil,
					_cold,
					nil,
					_id,
					newId,
					_syms,
					syms,
					_symord,
					symord,
					_strs,
					strs,
					_strord,
					strord,
					_bigs,
					bigs,
					_bigord,
					bigord,
					_quos,
					quos,
					_data,
					data,
				),
			},
		)
	} else {
		cr := alAt(resVec, idx)
		if alTruthy(xaAirErrP(cr)) {
			return cr
		} else {
			pl := alTail(cr)
			cirs := nth(0, pl)
			cm := nth(1, pl)
			csymord := xaCmodXcmsymord(cm)
			cstrord := xaCmodXcmstrord(cm)
			cbigord := xaCmodXcmbigord(cm)
			return xaAirXaoX64ParMerge(
				resVec,
				alWrap((idx + 1)),
				nchunks,
				cmod,
				newId,
				xaRevPrepend(cirs, irsRev),
				xaParMergeInternMap(csymord, syms),
				xaAppendFast(csymord, symord),
				xaParMergeInternMap(cstrord, strs),
				xaAppendFast(cstrord, strord),
				xaParMergeInternMap(cbigord, bigs),
				xaAppendFast(cbigord, bigord),
				xaAppendFast(xaCmodXcmquos(cm), quos),
				xaAppendFast(xaCmodXcmdata(cm), data),
			)
		}
	}
}

// Compile AIR-L functions to per-function x86-64 IR lists for an XAO object: sequentially below 32 functions,
// else in 8 `pmap-vec` workers over a pre-interned module (label ids stay disjoint per worker).
func xaAirXaoX64CompilePar(funcs any, modData any, fnLblMap any, dataMap any, cmod any) any {
	nfuncs := xaListLen(funcs)
	if (nfuncs < 32) {
		return xaBeX64CompileModLoopOpts(funcs, fnLblMap, dataMap, cmod, nil, nil, nil)
	} else {
		cmodp := func() any { if (modData == nil) { return cmod }; return xaAirPreinternDataLoop(modData, cmod) }()
		nworkers := 8
		q := alDiv(nfuncs, nworkers)
		r := alMod(nfuncs, nworkers)
		id0 := xaCmodXcmid(cmodp)
		tasks := xaAirSplitChunksLoop(
			funcs,
			0,
			nworkers,
			q,
			r,
			id0,
			10000000,
			cmodp,
			fnLblMap,
			dataMap,
			nil,
			nil,
			nil,
		)
		resVec := pmapVec(xaAirXaoX64ParChunk, tasks)
		newId := (id0 + ((nworkers + 1) * 10000000))
		return xaAirXaoX64ParMerge(
			resVec,
			0,
			nworkers,
			cmodp,
			newId,
			nil,
			xaCmodXcmsyms(cmodp),
			xaCmodXcmsymord(cmodp),
			xaCmodXcmstrs(cmodp),
			xaCmodXcmstrord(cmodp),
			xaCmodXcmbigs(cmodp),
			xaCmodXcmbigord(cmodp),
			xaCmodXcmquos(cmodp),
			xaCmodXcmdata(cmodp),
		)
	}
}

// Compile one x86-64 incremental module through the AIR pipeline (shared XAO frontend, AIR lowering/opt, AIR
// x86-64 codegen for the portable runtime) into `XAO1` text or `XAO7` binary, with externs and interface items.
// !caps: (!jit !io !try)
func xaCompileXaoAirX64CoreFmt(forms0 any, objid any, extalist any, forcehooks any, ifitems any, xao7P any, xmeP any) any {
	ifm := xaXifPickItemMetas(ifitems, nil)
	unit := func() any { if alTruthy(xmeP) { return xaModXaoPrivmeta(forms0) }; return alCons(forms0, nil) }()
	mforms := xaExpandProgramIf(alHead(unit), ifm)
	privmap := xaModUnitPrivmap(alHead(unit), ifm, alTail(unit))
	_pchk := xaCheckPureSyntax(mforms)
	noTc := xaCliNoTypecheckP()
	strictTc := func() any { if alEqual(objid, "std_") { return nil }; return xaCliStrictTypesP() }()
	mod0a := xaCmodNew()
	mod0b := func() any { if (alTruthy(noTc) || alTruthy(strictTc)) { return xaCmodUpd(mod0a, _o2, []any{nil, nil, nil, xaCflagsWithTc(nil, noTc, strictTc)}) }; return mod0a }()
	mod0 := xaCmodUpd(mod0b, _objpfx, objid)
	mod0e := xaXaoSeedExterns(extalist, mod0)
	mod1a := xaXifScanUnit(mforms, objid, ifitems, ifm, privmap, mod0e)
	mod1 := xaRstlLowerCmod(func() any { if (!(xaSbGet("xa-std-proper-list-p", xaCmodXcmfuns(mod1a)) == nil)) { return mod1a }; return xaXaoSeedExterns([]any{alCons("xa-std-proper-list-p", 1)}, mod1a) }())
	mod1u := xaCheckUniqueMod(xaCheckFnCapsMod(mod1, nil))
	mod1s0 := xaShakeMod(xaTrmKeepImpls(mod1u), nil)
	mod1s := func() any { if alEq(xaCmodXcmfunord(mod1s0), xaCmodXcmfunord(mod1u)) { return mod1s0 }; return xaCheckFnCapsMod(mod1s0, nil) }()
	mod1f := xaInferFixparams(mod1s)
	mod1ty := xaXaoEtaWrapEffpolyMod(xaInferTypesMod(mod1f))
	localSet := xaBuildNameSet(xaCmodXcmfunord(mod1ty), nil)
	extalist1 := func() any { if (!(xaSbGet("xa-std-proper-list-p", localSet) == nil)) { return extalist }; return alCons(alCons("xa-std-proper-list-p", 1), extalist) }()
	aliasMetas := xaAppendFast(ifm, xaTaOwnMetas(mforms, ifm))
	mvRetMap := xaXaoA64MvRetMap(ifitems, aliasMetas, map[any]any{})
	extSigs := xaXaoA64ExtSigsLoop(extalist1, localSet, mvRetMap, map[any]any{})
	fnLblMapExt := xaXaoA64ExtLblsLoop(extalist1, localSet, map[any]any{})
	topFn := xaAirPickTopFnPfx(xaCmodXcmfuns(mod1ty), fnLblMapExt, alCat("xa_top_", objid), 0)
	lr := xaAirLLowerModCmodOpts(mod1ty, topFn, []any{alCat("xao_", objid), true, extSigs})
	hmod := func() any { if alTruthy(xaAirErrP(lr)) { return func() any { panic(alTail(lr)) }() }; return alTail(lr) }()
	hfuncs0 := xaAirModFuncs(hmod)
	modData := xaAirModData(hmod)
	fnLblMapLoc := xaAirBuildFnLblMap(mod1ty, topFn)
	fnLblMap0 := xaXaoA64OverlayMap(mapKeys(fnLblMapLoc), fnLblMapLoc, fnLblMapExt)
	fnLblMap := xaAirRegLiftedLamsPfxLoop(hfuncs0, fnLblMap0, objid, 0)
	cmod0b := xaAirEmitLamClos(hfuncs0, fnLblMap, topFn, mod1ty)
	dataMap := xaAirBuildDataMapLoop(modData, map[any]any{})
	lmod := xaAirOptCompileHmod(nil, hmod)
	lfuncs := xaAirModFuncs(lmod)
	fSp := xaAirSplitTopFn(lfuncs, topFn, xaCmodXcmfuns(cmod0b), nil, nil)
	uRes := xaAirXaoX64CompilePar(alHead(fSp), modData, fnLblMap, dataMap, cmod0b)
	uPl := func() any { if alTruthy(xaAirErrP(uRes)) { return func() any { panic(alTail(uRes)) }() }; return alTail(uRes) }()
	uIrs := nth(0, uPl)
	cmod0c1 := xaCmodUpd(nth(1, uPl), _code, nil)
	tRes := func() any { if (alTail(fSp) == nil) { return xaAirOk([]any{nil, cmod0c1}) }; return xaAirXaoX64CompilePar(alTail(fSp), modData, fnLblMap, dataMap, cmod0c1) }()
	tPl := func() any { if alTruthy(xaAirErrP(tRes)) { return func() any { panic(alTail(tRes)) }() }; return alTail(tRes) }()
	tIrs := nth(0, tPl)
	cmod0c := xaCmodUpd(nth(1, tPl), _code, nil)
	hookIr := xaXaoOptHooksAirX64(localSet, forcehooks)
	initlbl := alCat("xa_init_", objid)
	ipr := xaAirXaoX64InitIrAs(initlbl, true, cmod0c, topFn, fnLblMap)
	mod5 := alHead(ipr)
	initIr := alTail(ipr)
	btEndLbl := alCat(objid, "xbt_end")
	codeForms := reverse(
		xaRevPrepend(
			initIr,
			xaRevPrepend(
				hookIr,
				xaAirXaoX64FlattenIrs(
					tIrs,
					mod5,
					xaAsm(xaAirXaoX64FlattenIrs(uIrs, mod5, nil), label(btEndLbl)),
				),
			),
		),
	)
	tres0 := func() any { if alTruthy(xao7P) { return xaXaoEncTextBin(codeForms) }; return xaXaoEncText(codeForms) }()
	utePr := xaXaoExtractUserTextEnd(nth(2, tres0), btEndLbl, nil)
	userTextEnd := alHead(utePr)
	tres := []any{nth(0, tres0), nth(1, tres0), alTail(utePr), nth(3, tres0)}
	g2 := xaEmitDataBigslots(reverse(xaCmodXcmbigord(mod5)), mod5, nil)
	g3 := xaEmitDataQuoslots(reverse(xaCmodXcmquos(mod5)), mod5, g2)
	g4 := xaEmitDataSymslots(reverse(xaCmodXcmsymord(mod5)), mod5, g3)
	gres := func() any { if alTruthy(xao7P) { return xaXaoEncDataBin(reverse(g4)) }; return xaXaoEncData(reverse(g4)) }()
	m1 := xaEmitDataGlobs(reverse(xaCmodXcmglobord(mod5)), mod5, nil)
	mres := func() any { if alTruthy(xao7P) { return xaXaoEncDataBin(reverse(m1)) }; return xaXaoEncData(reverse(m1)) }()
	c1 := xaEmitDataSymstrs(reverse(xaCmodXcmsymord(mod5)), mod5, nil)
	c2 := xaEmitDataBigstrs(reverse(xaCmodXcmbigord(mod5)), mod5, c1)
	c3 := xaEmitDataStrs(reverse(xaCmodXcmstrord(mod5)), mod5, c2)
	c4 := xaRevPrepend(reverse(xaCmodXcmdata(mod5)), c3)
	c5 := xaEmitDataFnclos(xaCmodXcmfunord(mod5), mod5, c4)
	cres := func() any { if alTruthy(xao7P) { return xaXaoEncDataBin(reverse(c5)) }; return xaXaoEncData(reverse(c5)) }()
	expnames := xaExportNamesFor(mod5)
	if alTruthy(xao7P) {
		return xaXao7Format(objid, initlbl, nil, tres, gres, mres, cres, expnames, mod5, nil, userTextEnd)
	} else {
		return xaXaoFormat(objid, initlbl, tres, gres, mres, cres, expnames, mod5, userTextEnd)
	}
}

// Compile one x86-64 AIR module into text-format `XAO1`.
// !caps: (!jit !io !try)
func xaCompileXaoAirX64Core(forms0 any, objid any, extalist any, forcehooks any, ifitems any) any {
	return xaCompileXaoAirX64CoreFmt(forms0, objid, extalist, forcehooks, ifitems, nil, nil)
}

// Compile one x86-64 AIR module into binary `XAO7`.
// !caps: (!jit !io !try)
func xaCompileXao7AirX64Core(forms0 any, objid any, extalist any, forcehooks any, ifitems any) any {
	return xaCompileXaoAirX64CoreFmt(forms0, objid, extalist, forcehooks, ifitems, true, nil)
}

// Compile the full (unshaken) portable runtime with the M4b trampolines, JIT compat bridges, and JIT symtab into
// a linkable x86-64 `_runtime` `XAO1`/`XAO7` object (plus an `xa_init__rt_` routine if it interns literals).
func xaCompileRtXaoAirX64Fmt(xao7P any) any {
	rtPr := xaAirRtFullModAndLblMap("x86-64")
	rtMod := alHead(rtPr)
	rtFnLblMap := alTail(rtPr)
	cmod0 := xaCmodUpd(xaCmodNew(), _objpfx, "_rt_")
	rtDm := xaBeX64BuildDataMapLoop(xaAirModData(rtMod), map[any]any{})
	rtRes := xaAirXaoX64CompilePar(xaAirModFuncs(rtMod), xaAirModData(rtMod), rtFnLblMap, rtDm, cmod0)
	rtPl := func() any { if alTruthy(xaAirErrP(rtRes)) { return func() any { panic(alTail(rtRes)) }() }; return alTail(rtRes) }()
	rtIrs := nth(0, rtPl)
	cmod1 := xaCmodUpd(nth(1, rtPl), _code, nil)
	needInit := ((!(xaCmodXcmquos(cmod1) == nil)) ||
		(!(xaCmodXcmsymord(cmod1) == nil)) ||
		(!(xaCmodXcmbigord(cmod1) == nil)))
	ipr := func() any { if alTruthy(needInit) { return xaAirXaoX64InitIrAs("xa_init__rt_", nil, cmod1, "", map[any]any{}) }; return alCons(cmod1, nil) }()
	cmod2 := alHead(ipr)
	initIr := alTail(ipr)
	trampCode := xaAppendFast(xaAirM4bTrampolineIr(), xaAirM4bJitCompatIr())
	rtCode0 := xaAirXaoX64FlattenIrs(rtIrs, cmod2, xaRevPrepend(trampCode, nil))
	rtCode := reverse(func() any { if alTruthy(needInit) { return xaRevPrepend(initIr, rtCode0) }; return rtCode0 }())
	bcloRefs := mapKeys(xaAirRtBcloTable())
	g2 := xaEmitDataBigslots(reverse(xaCmodXcmbigord(cmod2)), cmod2, nil)
	g3 := xaEmitDataQuoslots(reverse(xaCmodXcmquos(cmod2)), cmod2, g2)
	g4 := xaEmitDataSymslots(reverse(xaCmodXcmsymord(cmod2)), cmod2, g3)
	ec1 := xaEmitDataSymstrs(reverse(xaCmodXcmsymord(cmod2)), cmod2, nil)
	ec2 := xaEmitDataBigstrs(reverse(xaCmodXcmbigord(cmod2)), cmod2, ec1)
	ec3 := xaEmitDataStrs(reverse(xaCmodXcmstrord(cmod2)), cmod2, ec2)
	extraC := reverse(xaRevPrepend(reverse(xaCmodXcmdata(cmod2)), ec3))
	rtData0 := xaAppendFast(xaAirM4bRtDataOpts(bcloRefs, nil), extraC)
	defLbls := xaAirM4bCollectDataLbls(
		rtCode,
		xaAirM4bCollectDataLbls(rtData0, xaLblPut("xa_bss_base", true, nil)),
	)
	jitSyms := xaAirRtFilterDefinedSyms(xaAirRtJitSymsFrom(rtFnLblMap), defLbls, nil)
	rtData := xaAppendFast(xaAirM4bRtDataOpts(bcloRefs, jitSyms), extraC)
	tres := func() any { if alTruthy(xao7P) { return xaXaoEncTextBin(rtCode) }; return xaXaoEncText(rtCode) }()
	gres := func() any {
		if (g4 == nil) {
			return []any{0, "", nil, nil}
		} else if alTruthy(xao7P) {
			return xaXaoEncDataBin(reverse(g4))
		} else {
			return xaXaoEncData(reverse(g4))
		}
	}()
	mres := []any{0, "", nil, nil}
	cres := func() any { if alTruthy(xao7P) { return xaXaoEncDataBin(rtData) }; return xaXaoEncData(rtData) }()
	if alTruthy(xao7P) {
		return xaXao7Format(
			"_runtime",
			func() any { if alTruthy(needInit) { return "xa_init__rt_" }; return nil }(),
			true,
			tres,
			gres,
			mres,
			cres,
			nil,
			xaCmodNew(),
			nil,
			0,
		)
	} else {
		return xaXaoFormat(
			"_runtime",
			func() any { if alTruthy(needInit) { return "xa_init__rt_" }; return "NONE" }(),
			tres,
			gres,
			mres,
			cres,
			nil,
			xaCmodNew(),
			0,
		)
	}
}

// Compile the x86-64 portable runtime into a `_runtime` `XAO1` text object.
func xaCompileRtXaoAirX64() any {
	return xaCompileRtXaoAirX64Fmt(nil)
}

// Compile the x86-64 portable runtime into a `_runtime` `XAO7` binary object.
func xaCompileRtXao7AirX64() any {
	return xaCompileRtXaoAirX64Fmt(true)
}

// Compile the embedded standard library into an x86-64 AIR `std_` `XAO1` object with stdlib hooks enabled.
// !caps: (!jit !io !try)
func xaCompileStdlibXaoAirX64() any {
	return xaCompileXaoAirX64Core(xaStdEmbeddedForms(), "std_", nil, true, nil)
}

// Compile the embedded standard library into an x86-64 AIR `std_` `XAO7` object with stdlib hooks enabled.
// !caps: (!jit !io !try)
func xaCompileStdlibXao7AirX64() any {
	return xaCompileXao7AirX64Core(xaStdEmbeddedForms(), "std_", nil, true, nil)
}

// Public entrypoint compiling user forms and validated `(externs-alist [interface-items])` into x86-64 AIR `XAO1`.
// !caps: (!jit !io !try)
func xaCompileXaoAirX64(forms any, objid any, extforms any) any {
	u := xaXaoUnpackExtforms(extforms)
	return xaCompileXaoAirX64Core(forms, objid, alHead(u), nil, alTail(u))
}

// Public entrypoint compiling user forms and validated `(externs-alist [interface-items])` into x86-64 AIR `XAO7`.
// !caps: (!jit !io !try)
func xaCompileXao7AirX64(forms any, objid any, extforms any) any {
	u := xaXaoUnpackExtforms(extforms)
	return xaCompileXao7AirX64Core(forms, objid, alHead(u), nil, alTail(u))
}

// Extract the bare type-parameter symbol of a generic header entry: the entry itself for a plain parameter or an
// `!e` effect variable, and `a` for a constrained pair `(a Ord ...)` whose tail names the traits it implements.
func xaTrmHdrTp(p any) any {
	if (pairp(p) && symbolp(alHead(p)) && (!(alHead(p) == nil))) {
		return alHead(p)
	} else {
		return p
	}
}

// Drop the trait constraints from a generic header tail, keeping the bare type and effect parameters in order.
func xaTrmHdrBareTail(ps any, acc any) any {
	if (pairp(ps) == nil) {
		return reverse(acc)
	} else {
		return xaTrmHdrBareTail(alTail(ps), alCons(xaTrmHdrTp(alHead(ps)), acc))
	}
}

// Rebuild a `def` header without its trait constraints, so a walker that only needs `(name a b !e)` reads the
// same shape whether or not the source constrained the parameters.
func xaTrmHdrBare(hdr any) any {
	if (pairp(hdr) && symbolp(alHead(hdr)) && alTruthy(xaProperListP(hdr))) {
		return alCons(alHead(hdr), xaTrmHdrBareTail(alTail(hdr), nil))
	} else {
		return hdr
	}
}

// Test whether a top-level form head names a function definition that can appear as an impl method.
func xaTrmDefHeadP(hn any) any {
	return (alEqual(hn, "def") ||
		alEqual(hn, "defun") ||
		alEqual(hn, "def-") ||
		alEqual(hn, "defun-local"))
}

// Test whether a top-level form is a `(trait ...)` declaration.
func xaTrmTraitFormP(f any) any {
	return (pairp(f) && symbolp(alHead(f)) && alEqual(stringDowncase(alStr(alHead(f))), "trait"))
}

// Test whether a top-level form is an `(impl ...)` block.
func xaTrmImplFormP(f any) any {
	return (pairp(f) && symbolp(alHead(f)) && alEqual(stringDowncase(alStr(alHead(f))), "impl"))
}

// Test whether an `(impl ...)` block is the Wave-T11 parameterized spelling `(impl ((a Ord)) (Ord (list a)) ...)`,
// whose first form is a constraint list rather than the `(Trait Type)` header: a constraint list's first entry is
// itself a pair `(a Ord)`, while an unparameterized header `(Ord i64)` starts with the bare trait symbol.
func xaTrmImplConstrainedP(f any) any {
	return (pairp(f) && pairp(alTail(f)) && pairp(nth(1, f)) && pairp(alHead(nth(1, f))))
}

// The `(Trait Type)` header form of an `(impl ...)` block, skipping a Wave-T11 leading constraint list, or nil
// when the block carries none.
func xaTrmImplHdrForm(f any) any {
	if alTruthy(xaTrmImplConstrainedP(f)) {
		if pairp(alTail(alTail(f))) {
			return nth(2, f)
		} else {
			return nil
		}
	} else if pairp(alTail(f)) {
		return nth(1, f)
	} else {
		return nil
	}
}

// The method forms of an `(impl ...)` block, skipping its header and any Wave-T11 leading constraint list, so a
// parameterized impl lowers exactly the same methods an unparameterized one does.
func xaTrmImplMethodForms(f any) any {
	if alTruthy(xaTrmImplConstrainedP(f)) {
		if pairp(alTail(alTail(f))) {
			return alTail(alTail(alTail(f)))
		} else {
			return nil
		}
	} else if pairp(alTail(f)) {
		return alTail(alTail(f))
	} else {
		return nil
	}
}

// Test whether a trait body entry is the Wave-T11 `:super` keyword introducing a supertrait specification.
func xaTrmSuperKwP(x any) any {
	return (symbolp(x) && (!(x == nil)) && alEqual(stringDowncase(alStr(x)), ":super"))
}

// Trait body entries with every `:super <spec>` pair removed, so method collection never reads a supertrait
// specification as a method signature.
func xaTrmTraitMembers(ms any, acc any) any {
	if (pairp(ms) == nil) {
		return reverse(acc)
	} else if alTruthy(xaTrmSuperKwP(alHead(ms))) {
		return xaTrmTraitMembers(
			func() any { if pairp(alTail(ms)) { return alTail(alTail(ms)) }; return nil }(),
			acc,
		)
	} else {
		return xaTrmTraitMembers(alTail(ms), alCons(alHead(ms), acc))
	}
}

// Supertrait names declared by the `:super <spec>` entries of a trait body (`(Eq a)` contributes `eq`), which a
// sibling unit using the trait needs the interface of just as much as the trait's own name.
func xaTrmTraitSuperNames(ms any, acc any) any {
	if (pairp(ms) == nil) {
		return acc
	} else if alTruthy(xaTrmSuperKwP(alHead(ms))) {
		sp := func() any { if pairp(alTail(ms)) { return nth(1, ms) }; return nil }()
		sn := func() any {
			if (symbolp(sp) && (!(sp == nil))) {
				return sp
			} else if (pairp(sp) && symbolp(alHead(sp)) && (!(alHead(sp) == nil))) {
				return alHead(sp)
			} else {
				return nil
			}
		}()
		return xaTrmTraitSuperNames(
			func() any { if pairp(alTail(ms)) { return alTail(alTail(ms)) }; return nil }(),
			func() any { if (sn == nil) { return acc }; return alCons(stringDowncase(alStr(sn)), acc) }(),
		)
	} else {
		return xaTrmTraitSuperNames(alTail(ms), acc)
	}
}

// The method name one trait body entry introduces: a bare signature `(cmp ((x a)) -> i64)` or generic
// `((cmp b) ...)` names it directly, and a Wave-T11 default method `(def lt ((x a)) -> bool ...)` names it
// through its definition header, never through the `def` keyword itself. A trait body may not use the private
// `def-` or `defun-local` heads (`xa-tr-trait-def-head-p`), so such an entry is not read as a default method
// here either: the trait validator rejects the whole declaration.
func xaTrmTraitMemberName(m any) any {
	if (pairp(m) == nil) {
		return nil
	} else if (symbolp(alHead(m)) == nil) {
		if (pairp(alHead(m)) && symbolp(alHead(alHead(m))) && (!(alHead(alHead(m)) == nil))) {
			return alHead(alHead(m))
		} else {
			return nil
		}
	} else if (alHead(m) == nil) {
		return nil
	} else if (alTruthy(xaTrTraitDefHeadP(stringDowncase(alStr(alHead(m))))) && pairp(alTail(m))) {
		h := nth(1, m)
		if (symbolp(h) && (!(h == nil))) {
			return h
		} else if (pairp(h) && symbolp(alHead(h)) && (!(alHead(h) == nil))) {
			return alHead(h)
		} else {
			return nil
		}
	} else {
		return alHead(m)
	}
}

// Build the lowered global name `__xat_impl_<trait>_<type>_<method>` of one impl method: exactly the name Pass A
// gives the helper (`xa-tr-impl-name`, z-encoded components), so the interface stub a sibling unit links against
// is the very symbol the unit defines and the `__xa_impl_meta` record names.
func xaTrmImplFnName(trait any, type_ any, method any) any {
	return xaTrImplName(trait, type_, method)
}

// Test whether a name is a lowered impl method, the form tree shaking has to keep reachable from constrained
// generics and trait calls even when only a dispatch site names it.
func xaTrmImplFnP(nm any) any {
	return (stringp(nm) && (alLen(nm) >= 11) && alEqual(alSub(nm, 0, 11), "__xat_impl_"))
}

// Lowercased `(trait . type)` names of an `(impl (Ord i64) ...)` header, or nil when the header is malformed;
// a parameterized impl type `(list a)` contributes its head name, exactly as the lowering contract spells it,
// and a Wave-T11 leading constraint list `((a Ord))` is skipped before the header is read.
func xaTrmImplHead(f any) any {
	h := xaTrmImplHdrForm(f)
	if (pairp(h) && pairp(alTail(h))) {
		tr := alHead(h)
		ty0 := nth(1, h)
		ty := func() any { if pairp(ty0) { return alHead(ty0) }; return ty0 }()
		if (symbolp(tr) && (!(tr == nil)) && symbolp(ty) && (!(ty == nil))) {
			return alCons(stringDowncase(alStr(tr)), stringDowncase(alStr(ty)))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Rewrite one impl method into a top-level definition of its lowered name, keeping the original definition head
// (so a `def-` method stays module-private), the generic header tail, parameter list, return type, effects and
// body; a malformed method yields nil so the unit's own compile diagnoses it.
func xaTrmLowerMethod(m any, trait any, type_ any) any {
	if (pairp(m) &&
		symbolp(alHead(m)) &&
		alTruthy(xaProperListP(m)) &&
		pairp(alTail(m)) &&
		pairp(alTail(alTail(m))) &&
		alTruthy(xaTrmDefHeadP(stringDowncase(alStr(alHead(m)))))) {
		hdr := nth(1, m)
		nm := xaDefHdrName(hdr)
		if (nm == nil) {
			return nil
		} else {
			lname := alSym(xaTrmImplFnName(trait, type_, stringDowncase(alStr(nm))))
			nhdr := func() any { if pairp(hdr) { return alCons(lname, alTail(hdr)) }; return lname }()
			return alCons(alHead(m), alCons(nhdr, alTail(alTail(m))))
		}
	} else {
		return nil
	}
}

// Lower every method of one `(impl ...)` block.
func xaTrmLowerImplMethods(ms any, trait any, type_ any, acc any) any {
	if (pairp(ms) == nil) {
		return reverse(acc)
	} else {
		lw := xaTrmLowerMethod(alHead(ms), trait, type_)
		return xaTrmLowerImplMethods(
			alTail(ms),
			trait,
			type_,
			func() any { if (lw == nil) { return acc }; return alCons(lw, acc) }(),
		)
	}
}

// Lower every `(impl ...)` block of a top-level form list to its `def` methods, in source order.
func xaTrmLowerImpls(forms any, acc any) any {
	if (pairp(forms) == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		return xaTrmLowerImpls(
			alTail(forms),
			func() any {
				if alTruthy(xaTrmImplFormP(f)) {
					hd := xaTrmImplHead(f)
					if (hd == nil) {
						return acc
					} else {
						return xaRevPrepend(xaTrmLowerImplMethods(xaTrmImplMethodForms(f), alHead(hd), alTail(hd), nil), acc)
					}
				} else {
					return acc
				}
			}(),
		)
	}
}

// Collect the method names a `(trait ...)` declaration introduces, so they become interface triggers. Wave-T11
// `:super <spec>` entries contribute no method, and a default `(def lt ...)` method contributes `lt`.
func xaTrmTraitMethodNames(ms any, acc any) any {
	mems := xaTrmTraitMembers(ms, nil)
	return xaTrmTraitMethodNamesLoop(mems, acc)
}

// Fold the method names of already `:super`-filtered trait body entries onto `acc`.
func xaTrmTraitMethodNamesLoop(ms any, acc any) any {
	if (pairp(ms) == nil) {
		return acc
	} else {
		nm := xaTrmTraitMemberName(alHead(ms))
		return xaTrmTraitMethodNamesLoop(
			alTail(ms),
			func() any { if (nm == nil) { return acc }; return alCons(stringDowncase(alStr(nm)), acc) }(),
		)
	}
}

// Collect XIF1 trigger names from every `(trait ...)` and `(impl ...)` form of a unit: the trait name, each
// Wave-T11 `:super` supertrait name, each trait method name (default methods included) and each impl's trait
// and type name, so a sibling unit that mentions any of them pulls this module's interface and its lowered
// impl signatures.
func xaTrmFormTriggers(forms any, acc any) any {
	if (pairp(forms) == nil) {
		return acc
	} else {
		f := alHead(forms)
		if alTruthy(xaTrmTraitFormP(f)) {
			hdr := func() any { if pairp(alTail(f)) { return nth(1, f) }; return nil }()
			tn := func() any {
				if (symbolp(hdr) && (!(hdr == nil))) {
					return hdr
				} else if (pairp(hdr) && symbolp(alHead(hdr)) && (!(alHead(hdr) == nil))) {
					return alHead(hdr)
				} else {
					return nil
				}
			}()
			acc1 := func() any { if (tn == nil) { return acc }; return alCons(stringDowncase(alStr(tn)), acc) }()
			acc2 := xaTrmTraitSuperNames(alTail(alTail(f)), acc1)
			return xaTrmFormTriggers(alTail(forms), xaTrmTraitMethodNames(alTail(alTail(f)), acc2))
		} else if alTruthy(xaTrmImplFormP(f)) {
			hd := xaTrmImplHead(f)
			return xaTrmFormTriggers(
				alTail(forms),
				func() any { if (hd == nil) { return acc }; return alCons(alHead(hd), alCons(alTail(hd), acc)) }(),
			)
		} else {
			return xaTrmFormTriggers(alTail(forms), acc)
		}
	}
}

// Keep only the lowered impl methods of a name list, the tree-shaking roots a trait call or constrained generic
// can reach through a dispatch site no reachability scan can name.
func xaTrmImplRoots(names any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		return xaTrmImplRoots(
			alTail(names),
			func() any { if alTruthy(xaTrmImplFnP(alHead(names))) { return alCons(alHead(names), acc) }; return acc }(),
		)
	}
}

// Extend a module's explicit `(export ...)` roots with its lowered impl methods, so `--shake` with an export list
// never drops an impl a constrained generic or trait call still selects. A module without an explicit export list
// is left alone: its roots are computed from the public (or user) functions, which already cover the impls.
func xaTrmKeepImpls(mod any) any {
	exps := xaCmodXcmexports(mod)
	if (exps == nil) {
		return mod
	} else {
		impls := xaTrmImplRoots(xaCmodXcmfunord(mod), nil)
		if (impls == nil) {
			return mod
		} else {
			return xaCmodWithV(mod, alPut(alTail(alTail(alTail(mod))), 16, xaAppendFast(exps, impls)))
		}
	}
}

// Public shake roots of a module plus every lowered impl method it defines, private (`def-`) impls included.
func xaTrmPubImplRoots(mod any) any {
	return xaAppendFast(
		xaShakeCollectPub(xaCmodXcmfunord(mod), xaCmodXcmlocals(mod), nil),
		xaTrmImplRoots(xaCmodXcmfunord(mod), nil),
	)
}

// Check whether a form's head symbol (case-insensitively) matches one of the names in `names`.
func xaXifHeadInP(f any, names any) any {
	if (pairp(f) && symbolp(alHead(f))) {
		hn := stringDowncase(alStr(alHead(f)))
		return xaXifNameInP(hn, names)
	} else {
		return nil
	}
}

// Linear membership test for a lowercased string in a list of head names.
func xaXifNameInP(hn any, names any) any {
	if (names == nil) {
		return nil
	} else if alEqual(hn, alHead(names)) {
		return true
	} else {
		return xaXifNameInP(hn, alTail(names))
	}
}

// Filter a list of top-level forms down to those whose head symbol appears in `names`.
func xaXifPick(forms any, names any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		return xaXifPick(
			alTail(forms),
			names,
			func() any { if alTruthy(xaXifHeadInP(alHead(forms), names)) { return alCons(alHead(forms), acc) }; return acc }(),
		)
	}
}

// Strip refinement predicates from typed parameter specs, keeping only `(param type)` or bare param names for XIF stubs.
func xaXifStripParams(ps any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		p := alHead(ps)
		return xaXifStripParams(
			alTail(ps),
			alCons(func() any { if (pairp(p) && pairp(alTail(p))) { return []any{alHead(p), nth(1, p)} }; return p }(), acc),
		)
	}
}

// Test whether a parameter-list entry is the `&rest` marker, which names no parameter of its own: the spec after
// it (bare `xs` or typed `(xs (list T))`) is the one bound parameter the tail contributes.
func xaXifRestMarkerP(p any) any {
	return (symbolp(p) && (!(p == nil)) && alEqual(stringDowncase(alStr(p)), "&rest"))
}

// Count the parameters an XIF1 `S` line declares, skipping `&rest` markers so a typed `&rest (xs (list T))` tail
// is counted once, as the definition itself binds it.
func xaXifParamCount(ps any, n any) any {
	if (pairp(ps) == nil) {
		return n
	} else if alTruthy(xaXifRestMarkerP(alHead(ps))) {
		return xaXifParamCount(alTail(ps), n)
	} else {
		return xaXifParamCount(alTail(ps), (n + 1))
	}
}

// Test syntactically whether any parameter in `ps` carries a type annotation `(param type ...)`.
func xaXifParamsTypedP(ps any) any {
	if (pairp(ps) == nil) {
		return nil
	} else if pairp(alHead(ps)) {
		return true
	} else {
		return xaXifParamsTypedP(alTail(ps))
	}
}

// True for the head of a Wave-T9B length-indexed typed vector type (`(f64-vec N)` .. `(u8-vec N)`), including
// its `!`-unique spelling. The plain `(vec T N)` form is headed by `vec`, which every caller already treats as
// a parameterized container.
func xaXifLenvecHeadP(hs any) any {
	return (alEqual(hs, "f64-vec") ||
		alEqual(hs, "i64-vec") ||
		alEqual(hs, "f32-vec") ||
		alEqual(hs, "i32-vec") ||
		alEqual(hs, "u8-vec") ||
		alEqual(hs, "!f64-vec") ||
		alEqual(hs, "!i64-vec") ||
		alEqual(hs, "!f32-vec") ||
		alEqual(hs, "!i32-vec") ||
		alEqual(hs, "!u8-vec"))
}

// True for a fixed length index inside a type application: a non-negative integer literal, never a refinement
// predicate, so `-> (f64-vec 16)` and `-> (vec i64 4)` survive an XIF1 round trip with their length intact.
func xaXifLenIndexP(x any) any {
	return (numberp(x) && (f64p(x) == nil) && (x >= 0))
}

// Syntactically strip a `(Type (pred ...))` return refinement without validating unknown sibling type names.
// `(or ...)` joins the compound type heads that are never a refinement, so a union return type survives the
// round trip; `(pid M)` needs no entry because its module argument is a bare symbol, and adding one would stop
// a genuine `(pid (not (null result)))` refinement from being stripped. A nested union argument
// (`(list (or i64 str))`, `(pid (or i64 str))`) is a type too: `or` heads both a union and a refinement
// predicate, and only the predicate mentions `result`. A length-indexed `(f64-vec 16)` .. `(u8-vec 16)` is a
// type as well: its argument is a fixed-length integer literal, so it is never read as a refinement, while a
// genuine refinement on such a return (`((f64-vec 16) (pred result))`) still strips to `(f64-vec 16)`.
func xaXifStripRetRef(rawret any, fntpset any) any {
	if (pairp(rawret) &&
		alTruthy(xaProperListP(rawret)) &&
		pairp(alTail(rawret)) &&
		(alTail(alTail(rawret)) == nil) &&
		pairp(nth(1, rawret)) &&
		(xaXifLenIndexP(nth(1, rawret)) == nil)) {
		t0 := alHead(rawret)
		p0 := nth(1, rawret)
		resIsTp := ((!(fntpset == nil)) && (!(xaSbHasP("result", fntpset) == nil)))
		mentRes := alAnd((resIsTp == nil), func() any { return xaRetMentionsResultP(p0) })
		if (symbolp(t0) &&
			(alEqual(stringDowncase(alStr(t0)), "values") ||
				alEqual(stringDowncase(alStr(t0)), "fn") ||
				alEqual(stringDowncase(alStr(t0)), "struct") ||
				alEqual(stringDowncase(alStr(t0)), "?") ||
				alEqual(stringDowncase(alStr(t0)), "or") ||
				alEqual(stringDowncase(alStr(t0)), "tuple") ||
				alEqual(stringDowncase(alStr(t0)), "future"))) {
			return rawret
		} else if alTruthy(xaXifUnionTypeArgP(p0, mentRes)) {
			return rawret
		} else if (alTruthy(mentRes) || alTruthy(xaRetPredHeadP(p0))) {
			return t0
		} else {
			return rawret
		}
	} else {
		return rawret
	}
}

// True when the second item of a 2-element return spec is a closed union type argument rather than a
// refinement predicate, so `-> (list (or i64 str))` keeps its element type through an XIF1 stub.
func xaXifUnionTypeArgP(p0 any, mentRes any) any {
	return ((mentRes == nil) &&
		pairp(p0) &&
		symbolp(alHead(p0)) &&
		alEqual(stringDowncase(alStr(alHead(p0))), "or"))
}

// Build an AVL set of lowercase type-parameter names from a generic function header tail, skipping `!e` effect
// vars and reading the bare parameter out of a Wave-T9C constrained pair `(a Ord ...)`.
func xaXifHdrTpset(ps any, acc any) any {
	if (pairp(ps) == nil) {
		return acc
	} else {
		p := xaTrmHdrTp(alHead(ps))
		if (symbolp(p) && (xaSymBangP(p) == nil)) {
			return xaXifHdrTpset(alTail(ps), xaAvlPut(stringDowncase(alStr(p)), true, acc))
		} else {
			return xaXifHdrTpset(alTail(ps), acc)
		}
	}
}

// Test whether a generic function header tail declares any `!e` effect variable (a constrained `(a Ord)` pair
// never is one: effect parameters carry no trait constraints).
func xaXifHdrHasEffvarP(ps any) any {
	if (pairp(ps) == nil) {
		return nil
	} else if alTruthy(xaSymBangP(xaTrmHdrTp(alHead(ps)))) {
		return true
	} else {
		return xaXifHdrHasEffvarP(alTail(ps))
	}
}

// Test whether a raw type worklist contains any effect-annotated `(fn (arg...) ret !caps)` form.
func xaXifRawHasFnEffP(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if (pairp(x) &&
			symbolp(alHead(x)) &&
			alEqual(stringDowncase(alStr(alHead(x))), "fn") &&
			pairp(alTail(x)) &&
			pairp(alTail(alTail(x))) &&
			pairp(alTail(alTail(alTail(x)))) &&
			alTruthy(func() any {
				ef := nth(3, x)
				return alOr(
					xaSymBangP(ef),
					func() any {
						return alAnd(pairp(ef), func() any { return xaSymBangP(alHead(ef)) })
					},
				)
			}())) {
			return true
		} else if pairp(x) {
			return xaXifRawHasFnEffP(alCons(alHead(x), alCons(alTail(x), rem)))
		} else {
			return xaXifRawHasFnEffP(rem)
		}
	}
}

// Map backslash, LF, and CR to single-line XIF1 escapes so S-expression payloads never break line framing.
func xaXifEscLineRep(c any) any {
	if alEqual(c, 92) {
		return "\\\\"
	} else if alEqual(c, 10) {
		return "\\n"
	} else if alEqual(c, 13) {
		return "\\r"
	} else {
		return nil
	}
}

// Iteratively escape backslash, LF, and CR bytes in a formatted XIF1 line payload.
func xaXifEscLineLoop(s any, i any, n any, start any, acc any) any {
	if (i >= n) {
		return xaJoinRev(alCons(alSub(s, start, n), acc))
	} else {
		r := xaXifEscLineRep(alAt(s, i))
		if (r == nil) {
			return xaXifEscLineLoop(s, (i + 1), n, start, acc)
		} else {
			return xaXifEscLineLoop(s, (i + 1), n, (i + 1), alCons(r, alCons(alSub(s, start, i), acc)))
		}
	}
}

// Escape backslash, LF, and CR in an XIF1 `M` or `S` S-expression payload to preserve single-line framing.
func xaXifEscLine(s any) any {
	return xaXifEscLineLoop(s, 0, alLen(s), 0, nil)
}

// Return the last element of a non-empty list, or `nil` if empty.
func xaXifLastForm(xs any) any {
	if (pairp(xs) == nil) {
		return nil
	} else if (alTail(xs) == nil) {
		return alHead(xs)
	} else {
		return xaXifLastForm(alTail(xs))
	}
}

// Build a list of `n` `'any` type symbols for synthesizing an untyped `(values any ...)` XIF1 return stub.
func xaXifMkAnys(n any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		return xaXifMkAnys((n - 1), alCons(alSym("any"), acc))
	}
}

// Explicit-stack tail-recursive walker inferring a static multi-value return count (> 1) from tail expressions, or 1.
func xaXifBodyMvCountStk(stk any) any {
	if (stk == nil) {
		return 1
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if (pairp(e) && symbolp(alHead(e))) {
			hn := stringDowncase(alStr(alHead(e)))
			args := alTail(e)
			if alEqual(hn, "values") {
				n := xaListLen(args)
				if (n > 1) {
					return n
				} else {
					return xaXifBodyMvCountStk(rem)
				}
			} else if (alEqual(hn, "progn") || alEqual(hn, "with-arena")) {
				laste := xaXifLastForm(args)
				return xaXifBodyMvCountStk(func() any { if (laste == nil) { return rem }; return alCons(laste, rem) }())
			} else if (alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) {
				laste := func() any { if pairp(alTail(args)) { return xaXifLastForm(alTail(args)) }; return nil }()
				return xaXifBodyMvCountStk(func() any { if (laste == nil) { return rem }; return alCons(laste, rem) }())
			} else if (alEqual(hn, "bind") || alEqual(hn, "mv-let")) {
				laste := func() any { if (pairp(alTail(args)) && pairp(alTail(alTail(args)))) { return xaXifLastForm(alTail(alTail(args))) }; return nil }()
				return xaXifBodyMvCountStk(func() any { if (laste == nil) { return rem }; return alCons(laste, rem) }())
			} else if alEqual(hn, "if") {
				s1 := func() any { if pairp(alTail(alTail(args))) { return alCons(nth(2, args), rem) }; return rem }()
				s2 := func() any { if pairp(alTail(args)) { return alCons(nth(1, args), s1) }; return s1 }()
				return xaXifBodyMvCountStk(s2)
			} else {
				return xaXifBodyMvCountStk(rem)
			}
		} else {
			return xaXifBodyMvCountStk(rem)
		}
	}
}

// Infer a static multi-value return count (> 1) from an untyped function body's tail expression, or 1 if scalar/unknown.
func xaXifBodyMvCount(body any) any {
	e := xaXifLastForm(body)
	if (e == nil) {
		return 1
	} else {
		return xaXifBodyMvCountStk([]any{e})
	}
}

// Format a typed, generic, unique-annotated, effect-polymorphic, untyped-MV, variadic, or generated function definition as an `S <name> <arity> <stub>` XIF1 line
// without validating types against incomplete single-file `stypes` (full validation runs during compilation with all sibling metas).
// A `&rest` definition always gets a line, typed or not: its `&rest` marker is the only record a sibling unit
// has that the call `(g 10 20)` has to pack its extra arguments into the one rest slot of the compiled arity.
// A Wave-T9C constrained header `(f (a Ord) !e)` is published with its constraints stripped (`(f a !e)`): the
// stub carries the parameter and return types a caller needs, while the trait obligations are checked where the
// generic is defined, and the interface stays the plain symbol-tail header the linker validates.
func xaXifSigLine(f any, stypes any, isgen any) any {
	hdr := nth(1, f)
	isgenfn := pairp(hdr)
	hdn := xaDefHdrName(hdr)
	sthdr := xaTrmHdrBare(hdr)
	fname := func() any { if symbolp(hdn) { return stringDowncase(alStr(hdn)) }; return stringDowncase(alStr(hdr)) }()
	fntpset := func() any { if alTruthy(isgenfn) { return xaXifHdrTpset(alTail(hdr), nil) }; return nil }()
	params := nth(2, f)
	sig := xaSplitDefunSig(alTail(alTail(alTail(f))))
	hasret := alHead(sig)
	rawret := func() any { if alTruthy(hasret) { return xaXifStripRetRef(nth(1, sig), fntpset) }; return nil }()
	hascap := nth(2, sig)
	rawcap := nth(3, sig)
	mvCnt := func() any { if alTruthy(hasret) { return 1 }; return xaXifBodyMvCount(nth(4, sig)) }()
	if (alTruthy(isgen) ||
		alTruthy(isgenfn) ||
		alTruthy(hasret) ||
		alTruthy(xaXifParamsTypedP(params)) ||
		(xaRestMarkerIdx(params, 0) >= 0)) {
		sp := xaXifStripParams(params, nil)
		pts := xaXifParamRawTypes(sp, nil)
		rawtypes := func() any { if alTruthy(hasret) { return alCons(rawret, pts) }; return pts }()
		keepCap := alAnd(
			hascap,
			func() any {
				return alOr(
					alAnd(isgenfn, func() any { return xaXifHdrHasEffvarP(alTail(hdr)) }),
					func() any {
						return xaXifRawHasFnEffP(rawtypes)
					},
				)
			},
		)
		stub := func() any {
			if (alTruthy(hasret) && alTruthy(keepCap)) {
				return []any{alSym("def"), sthdr, sp, alSym("->"), rawret, rawcap, nil}
			} else if alTruthy(hasret) {
				return []any{alSym("def"), sthdr, sp, alSym("->"), rawret, nil}
			} else if ((mvCnt > 1) && alTruthy(keepCap)) {
				return []any{
					alSym("def"),
					sthdr,
					sp,
					alSym("->"),
					alCons(alSym("values"), xaXifMkAnys(mvCnt, nil)),
					rawcap,
					nil,
				}
			} else if (mvCnt > 1) {
				return []any{
					alSym("def"),
					sthdr,
					sp,
					alSym("->"),
					alCons(alSym("values"), xaXifMkAnys(mvCnt, nil)),
					nil,
				}
			} else if alTruthy(keepCap) {
				return []any{alSym("def"), sthdr, sp, rawcap, nil}
			} else {
				return []any{alSym("def"), sthdr, sp, nil}
			}
		}()
		return xaCat5(
			"S ",
			xaXaoEsc(fname),
			" ",
			alStr(xaXifParamCount(params, 0)),
			alCat(" ", xaXifEscLine(xaStdFormatSexp(stub)), "\n"),
		)
	} else if (mvCnt > 1) {
		sp := xaXifStripParams(params, nil)
		stub := []any{
			alSym("def"),
			sthdr,
			sp,
			alSym("->"),
			alCons(alSym("values"), xaXifMkAnys(mvCnt, nil)),
			nil,
		}
		return xaCat5(
			"S ",
			xaXaoEsc(fname),
			" ",
			alStr(xaXifParamCount(params, 0)),
			alCat(" ", xaXifEscLine(xaStdFormatSexp(stub)), "\n"),
		)
	} else {
		return nil
	}
}

// Emit deduplicated `S` signature lines for a list of function definitions into an XIF1 accumulator, recording every
// seen name (even untyped) so later redefinitions shadow earlier typed signatures; a malformed (dotted or too-short)
// definition is skipped here so the unit's own compile reports it with the frontend diagnostic.
func xaXifSigLines(defs any, stypes any, isgen any, seen any, acc any) any {
	if (defs == nil) {
		return alCons(acc, seen)
	} else if (xaXifDefShapeOkP(alHead(defs)) == nil) {
		return xaXifSigLines(alTail(defs), stypes, isgen, seen, acc)
	} else {
		f := alHead(defs)
		nm := stringDowncase(alStr(xaDefHdrName(nth(1, f))))
		if alTruthy(xaSbGet(nm, seen)) {
			return xaXifSigLines(alTail(defs), stypes, isgen, seen, acc)
		} else {
			ln := xaXifSigLine(f, stypes, isgen)
			seen1 := xaSbPut(nm, true, seen)
			if (ln == nil) {
				return xaXifSigLines(alTail(defs), stypes, isgen, seen1, acc)
			} else {
				return xaXifSigLines(alTail(defs), stypes, isgen, seen1, alCons(ln, acc))
			}
		}
	}
}

// Tests that a `def`/`defun` form is a proper list with a header, a proper parameter list (`()` included), and a body
// tail, the only shape `xa-xif-sig-line` can stub without walking a dotted list or a bare-symbol parameter list.
func xaXifDefShapeOkP(f any) any {
	return alAnd(
		xaProperListP(f),
		func() any {
			return alAnd(
				pairp(alTail(f)),
				func() any {
					return alAnd(pairp(alTail(alTail(f))), func() any { return xaProperListP(nth(2, f)) })
				},
			)
		},
	)
}

// Collect all lowercase constructor names from an expanded `__xa_data_meta` variant descriptor list.
func xaXifVariantNames(vmeta any, acc any) any {
	if (vmeta == nil) {
		return acc
	} else {
		return xaXifVariantNames(alTail(vmeta), alCons(stringDowncase(alStr(alHead(alHead(vmeta)))), acc))
	}
}

// Collect type and variant trigger names from `__xa_struct_meta`/`__xa_data_meta` forms for XIF1 `T` lines.
func xaXifMetaTriggers(metas any, acc any) any {
	if (metas == nil) {
		return acc
	} else {
		m := alHead(metas)
		if (alEqual(alHead(m), alSym("__xa_mod_meta")) || alEqual(alHead(m), alSym("__xa_data_base"))) {
			return xaXifMetaTriggers(alTail(metas), acc)
		} else if alEqual(alHead(m), alSym("__xa_data_meta")) {
			return xaXifMetaTriggers(
				alTail(metas),
				xaXifVariantNames(nth(3, m), alCons(stringDowncase(alStr(nth(1, m))), acc)),
			)
		} else {
			return xaXifMetaTriggers(alTail(metas), alCons(stringDowncase(alStr(nth(1, m))), acc))
		}
	}
}

// Collect generated function names (constructors, accessors, predicates) as XIF1 `T` trigger names.
func xaXifDefTriggers(defs any, acc any) any {
	if (defs == nil) {
		return acc
	} else {
		return xaXifDefTriggers(
			alTail(defs),
			alCons(stringDowncase(alStr(xaDefHdrName(nth(1, alHead(defs))))), acc),
		)
	}
}

// Collect `mod:<name>` triggers for top-level `(module <name> ...)` blocks so importers pull their metas.
func xaXifModTriggers(forms any, seen any, acc any) any {
	if (forms == nil) {
		return alCons(seen, acc)
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			alEqual(stringDowncase(alStr(alHead(f))), "module") &&
			pairp(alTail(f))) {
			mp := stringDowncase(alStr(nth(1, f)))
			if (xaAvlGet(mp, seen) == nil) {
				return xaXifModTriggers(alTail(forms), xaAvlPut(mp, true, seen), alCons(alCat("mod:", mp), acc))
			} else {
				return xaXifModTriggers(alTail(forms), seen, acc)
			}
		} else {
			return xaXifModTriggers(alTail(forms), seen, acc)
		}
	}
}

// Derive `mod:<prefix>` triggers from slash-qualified symbol names when definitions were pre-flattened.
func xaXifSlashModTriggers(names any, seen any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		nm := alHead(names)
		sl := stringFind(nm, "/", 0)
		if ((sl > 0) && (xaAvlGet(alSub(nm, 0, sl), seen) == nil)) {
			mp := alSub(nm, 0, sl)
			return xaXifSlashModTriggers(alTail(names), xaAvlPut(mp, true, seen), alCons(alCat("mod:", mp), acc))
		} else {
			return xaXifSlashModTriggers(alTail(names), seen, acc)
		}
	}
}

// Format expanded struct/data metadata forms as `M <meta>` XIF1 lines.
func xaXifMetaLines(metas any, acc any) any {
	if (metas == nil) {
		return acc
	} else {
		return xaXifMetaLines(
			alTail(metas),
			alCons(alCat("M ", xaXifEscLine(xaStdFormatSexp(alHead(metas))), "\n"), acc),
		)
	}
}

// Prepend space-separated escaped trigger names onto an accumulator for building the XIF1 `T` line.
func xaXifJoinNames(ns XaCompStrList, acc XaCompStrList) XaCompStrList {
	if (ns == nil) {
		return acc
	} else {
		return xaXifJoinNames(alTail(ns), alCons(alCat(" ", xaXaoEsc(alHead(ns))), acc))
	}
}

// Strip function bodies across top-level forms and nested `module` blocks to accelerate module expansion during XIF extraction;
// a dotted form list keeps its tail so the module expander reports the malformed `module` form itself.
func xaXifStripForms(forms any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else if (pairp(forms) == nil) {
		return xaRevPrepend(acc, forms)
	} else {
		return xaXifStripForms(alTail(forms), alCons(xaXifStripDef(alHead(forms)), acc))
	}
}

// Replace a `def`/`defun` body with `nil` while preserving its parameter list, return-type arrow, and capability clause for fast XIF extraction.
func xaXifStripDef(f any) any {
	if (pairp(f) && symbolp(alHead(f))) {
		hn := stringDowncase(alStr(alHead(f)))
		if (alEqual(hn, "def") || alEqual(hn, "defun")) {
			if (pairp(alTail(f)) && pairp(alTail(alTail(f))) && pairp(alTail(alTail(alTail(f))))) {
				tail := alTail(alTail(alTail(f)))
				sig := xaSplitDefunSig(tail)
				if (alTruthy(alHead(sig)) && alTruthy(nth(2, sig))) {
					return []any{alHead(f), nth(1, f), nth(2, f), alSym("->"), nth(1, sig), nth(3, sig), nil}
				} else if alTruthy(alHead(sig)) {
					return []any{alHead(f), nth(1, f), nth(2, f), alSym("->"), nth(1, sig), nil}
				} else if alTruthy(nth(2, sig)) {
					return []any{alHead(f), nth(1, f), nth(2, f), nth(3, sig), nil}
				} else {
					return []any{alHead(f), nth(1, f), nth(2, f), nil}
				}
			} else {
				return f
			}
		} else if (alEqual(hn, "module") && pairp(alTail(f))) {
			return alCons(alHead(f), alCons(nth(1, f), xaXifStripForms(alTail(alTail(f)), nil)))
		} else if (alEqual(hn, "impl") && pairp(alTail(f))) {
			return alCons(alHead(f), alCons(nth(1, f), xaXifStripForms(alTail(alTail(f)), nil)))
		} else {
			return f
		}
	} else {
		return f
	}
}

// Derive a module's `XIF1` cross-module interface (triggers, struct/data/type metas, and typed/unique signature stubs) for incremental XAO linking.
// !caps: !jit
func xaXaoIface(forms0 any) any {
	return xaXaoIfaceCore(forms0, nil, nil, true, nil)
}

// Interface phase 2: re-derive the interface with the sibling `(xif-meta ...)` items (`extforms` = `(items)`) the
// unit's own compile will see, so its struct/data metas use cross-unit aliases, type names and the linker's ADT
// tag-base pins exactly as compiled. Pins alone (no sibling metas) repeat the isolated, provisional derivation.
// !caps: !jit
func xaXaoIfaceWith(forms0 any, extforms any) any {
	_shape := func() any { if ((extforms == nil) || (pairp(extforms) && (alTail(extforms) == nil))) { return true }; return func() any { panic("Malformed XAO extforms") }() }()
	items := func() any { if pairp(extforms) { return alHead(extforms) }; return nil }()
	_ok := xaXaoChkIfitems(items)
	ifm := xaXifPickItemMetas(items, nil)
	return xaXaoIfaceCore(forms0, ifm, xaXifPickDbasePins(items, nil), (ifm == nil), nil)
}

// Module-expands a module-using unit's body-stripped forms for its interface, after the whole-program frontend scan
// (`xa-fe-scan-forms-opts`) so a malformed form such as `(def f x -> i64 1)` inside a module gets the whole-program
// diagnostic instead of reaching (and crashing) the module rewriter, which trusts the shapes that scan enforces.
func xaXifExpandModForms(forms0 any, ifm any, partial any) any {
	_fe := xaFeScanFormsOpts(forms0, nil)
	return xaExpandModulesIfOpt(xaXifStripForms(forms0, nil), ifm, partial)
}

// Collects all lowercased symbol names appearing inside a raw type expression tree into an AVL set.
func xaXifCollectTypeSyms(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if symbolp(x) {
			return xaXifCollectTypeSyms(
				rem,
				func() any { if (x == nil) { return acc }; return xaAvlPut(stringDowncase(alStr(x)), true, acc) }(),
			)
		} else if pairp(x) {
			return xaXifCollectTypeSyms(alCons(alHead(x), alCons(alTail(x), rem)), acc)
		} else {
			return xaXifCollectTypeSyms(rem, acc)
		}
	}
}

// Collects all type symbol names referenced in parameter or return annotations of exported `udefs` so opaque private structs/ADTs stay typecheckable.
func xaXifUdefsSigTypes(defs any, acc any) any {
	if (defs == nil) {
		return acc
	} else {
		f := alHead(defs)
		if alTruthy(xaXifDefShapeOkP(f)) {
			return xaXifUdefsSigTypes(alTail(defs), xaXifCollectTypeSyms(xaXifStubRawTypes(f), acc))
		} else {
			return xaXifUdefsSigTypes(alTail(defs), acc)
		}
	}
}

// Shared interface derivation; `ifm` (sibling metas, or nil in isolation) seeds alias expansion and the struct table,
// and `pins` (linker `__xa_data_base` forms) fix the tag bases of the unit's own `data` declarations.
// !caps: !jit
func xaXaoIfaceCore(forms0 any, ifm any, pins any, partial any, xmeP any) any {
	tp0 := func() any { if alTruthy(xmeP) { return xaModXaoPrivmeta(forms0) }; return alCons(forms0, nil) }()
	forms0b := alHead(tp0)
	_pgchk := xaUmacChkPrognDefmacroLoop(xaUmacTagForms(forms0b, nil, nil))
	hasMac := xaUmacHasDefmacroP(forms0b)
	hasMod := func() any { if alTruthy(hasMac) { return nil }; return xaModHasFormsP(forms0b) }()
	mforms0 := func() any {
		if alTruthy(hasMac) {
			return xaExpandProgramIf(forms0b, ifm)
		} else if alTruthy(hasMod) {
			return xaXifExpandModForms(forms0b, ifm, partial)
		} else {
			return forms0b
		}
	}()
	uif := func() any { if alTruthy(xaModHasFormsP(forms0b)) { return xaModUnitIface(forms0b, ifm) }; return alCons(nil, nil) }()
	modMetas := alHead(uif)
	privmap := func() any { if (alTail(tp0) == nil) { return alTail(uif) }; return xaModPrivUnion(xaAvlKeysStk([]any{alTail(tp0)}, nil), alTail(tp0), alTail(uif)) }()
	tares := xaTaXifExpandIf(mforms0, ifm)
	mforms := alHead(tares)
	tmetas := alTail(tares)
	sd0 := xaXifPick(mforms, []any{"struct", "defstruct", "data"}, nil)
	sd := func() any { if alTruthy(hasMac) { return sd0 }; return xaNormVecLits(sd0) }()
	init := func() any { if alTruthy(partial) { return xaAvlPut("__xif_partial_fields", true, nil) }; return nil }()
	seed := xaMacSeedMetas(xaAppendFast(ifm, pins), init, nil)
	alltp := alTail(xaAvlGet("__all_tparams", seed))
	stbl := xaMacCollectBodies(sd, xaMacCollectHdrs(sd, seed, alltp))
	exp := xaMacExpandTopLoop(sd, stbl, alCons(1, nil), nil)
	sdmetas := xaXifPick(exp, []any{"__xa_struct_meta", "__xa_data_meta"}, nil)
	mod1 := xaScanPreMetas(sdmetas, xaCmodNew())
	tt := xaCmodTyptbl(mod1)
	stypes := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
	gdefs0 := xaXifPick(exp, []any{"defun"}, nil)
	_rsv := xaXaoChkReservedDefs(xaAppendFast(mforms, gdefs0))
	gpub := xaModFilterPubDefs(gdefs0, privmap, nil, nil)
	gdefs := alHead(gpub)
	gpubSet := alTail(gpub)
	gpubKeys := func() any { if (privmap == nil) { return nil }; return xaAvlKeysStk([]any{gpubSet}, nil) }()
	udefs0 := xaXifPick(mforms, []any{"def", "defun"}, nil)
	implDefs0 := xaXifPick(xaTrmLowerImpls(mforms, nil), []any{"def", "defun"}, nil)
	implDefs := func() any { if (privmap == nil) { return implDefs0 }; return alHead(xaModFilterPubDefs(implDefs0, privmap, nil, nil)) }()
	udefs := func() any { if (implDefs == nil) { return udefs0 }; return xaAppendFast(udefs0, implDefs) }()
	sigTypes := func() any { if (privmap == nil) { return nil }; return xaXifUdefsSigTypes(udefs, nil) }()
	pubMetas := xaModFilterPubMetas(xaAppendFast(tmetas, sdmetas), privmap, gpubSet, gpubKeys, sigTypes, nil)
	metas := xaAppendFast(
		modMetas,
		xaAppendFast(pubMetas, xaXifPubTraitMetas(xaTrMetas(mforms), privmap, sigTypes, nil)),
	)
	r1 := xaXifSigLines(reverse(udefs), stypes, nil, nil, nil)
	r2 := xaXifSigLines(reverse(gdefs), stypes, true, alTail(r1), alHead(r1))
	trigs0 := xaTrmFormTriggers(mforms, xaXifDefTriggers(gdefs, xaXifMetaTriggers(pubMetas, nil)))
	mtrig := xaXifModTriggers(forms0b, nil, trigs0)
	trigs := xaXifSlashModTriggers(trigs0, alHead(mtrig), alTail(mtrig))
	tline := xaJoinRev(alCons("\n", xaXifJoinNames(trigs, []any{"T"})))
	mlines := xaXifMetaLines(metas, nil)
	return xaJoinRev(xaRevPrepend(reverse(alHead(r2)), xaRevPrepend(reverse(mlines), []any{tline, "XIF1\n"})))
}

// Interface items handed to xa-compile-xao: (xif-meta <meta>) / (xif-sig "<name>" <arity> <stub>)
// Check whether a parsed XIF interface item tuple has head tag `kind` (`xif-meta` or `xif-sig`).
func xaXifItemKindP(it any, kind any) any {
	return (pairp(it) && symbolp(alHead(it)) && alEqual(stringDowncase(alStr(alHead(it))), kind))
}

// Extract the list of raw `__xa_struct_meta`/`__xa_data_meta`/`__xa_type_meta` forms from XIF interface items (the
// linker's `__xa_data_base` tag pins are left to `xa-xif-pick-dbase-pins`).
func xaXifPickItemMetas(items any, acc any) any {
	if (items == nil) {
		return reverse(acc)
	} else {
		it := alHead(items)
		return xaXifPickItemMetas(
			alTail(items),
			func() any { if (alTruthy(xaXifItemKindP(it, "xif-meta")) && (!alTruthy(xaXifDbasePinItemP(it)))) { return alCons(nth(1, it), acc) }; return acc }(),
		)
	}
}

// Check whether an interface item is a linker `(xif-meta (__xa_data_base ...))` ADT tag-base pin.
func xaXifDbasePinItemP(it any) any {
	m := nth(1, it)
	return (pairp(m) && symbolp(alHead(m)) && alEqual(stringDowncase(alStr(alHead(m))), "__xa_data_base"))
}

// Extract the `(__xa_data_base "name" base)` pins the linker computed so this unit's own `data` declarations take the
// same tag bases as in a whole-program build of the manifest.
func xaXifPickDbasePins(items any, acc any) any {
	if (items == nil) {
		return reverse(acc)
	} else {
		it := alHead(items)
		return xaXifPickDbasePins(
			alTail(items),
			func() any { if (alTruthy(xaXifItemKindP(it, "xif-meta")) && alTruthy(xaXifDbasePinItemP(it))) { return alCons(nth(1, it), acc) }; return acc }(),
		)
	}
}

// Record an external function's unique-parameter bitmask under `?xu <name>` in the module's globals map.
func xaXifRecordXu(name any, pu any, mod any) any {
	umask := xaXaoPuMask(pu, 0, 0)
	if (umask > 0) {
		k := alCat(" ?xu ", stringDowncase(name))
		nglobs := xaSbPut(k, umask, xaCmodXcmglobs(mod))
		return xaCmodUpd(mod, _globs, nglobs)
	} else {
		return mod
	}
}

// Check whether any raw type expression in worklist `stk` uses a parameterized container or generic type.
// A Wave-T9B length-indexed vector (`(f64-vec 16)` .. `(u8-vec 16)`, and their `!`-unique spellings) counts:
// its fixed length is part of the signature a sibling unit must see, so the raw form has to be recorded.
// `(vec T N)` needs no entry of its own, as `vec` is already a parameterized head.
func xaXifRawHasParamP(stk any, stypes any) any {
	if (stk == nil) {
		return nil
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if (pairp(x) && symbolp(alHead(x)) && pairp(alTail(x))) {
			hs := stringDowncase(alStr(alHead(x)))
			if (alEqual(hs, "vec") ||
				alEqual(hs, "!vec") ||
				alEqual(hs, "list") ||
				alEqual(hs, "pvec") ||
				alEqual(hs, "map") ||
				alEqual(hs, "!map") ||
				alEqual(hs, "pair") ||
				alEqual(hs, "slice") ||
				alEqual(hs, "fn") ||
				alEqual(hs, "?") ||
				alEqual(hs, "tuple") ||
				alEqual(hs, "future") ||
				alEqual(hs, "values")) {
				return true
			} else if alTruthy(xaXifLenvecHeadP(hs)) {
				return true
			} else if alEqual(hs, "struct") {
				return xaXifRawHasParamP(rem, stypes)
			} else {
				tm := func() any { if (stypes == nil) { return nil }; return xaSbGetVal(alCat(" ?typmeta:", hs), stypes) }()
				if ((!(tm == nil)) && (nth(0, tm) > 0)) {
					return true
				} else {
					return xaXifRawHasParamP(xaRevPrepend(alTail(x), rem), stypes)
				}
			}
		} else if pairp(x) {
			return xaXifRawHasParamP(alCons(alHead(x), alCons(alTail(x), rem)), stypes)
		} else {
			return xaXifRawHasParamP(rem, stypes)
		}
	}
}

// Record a cross-module function's raw parameterized signature under ` ?gfn:<fname>` and optional ` ?gfntp:<fname>` (enabling ` ?has_gen` when needed).
func xaXifRecordGfn(fname any, rawptypes any, rawret any, hasret any, fntps any, needGen any, mod any) any {
	tt := xaCmodTyptbl(mod)
	ft := func() any { if (tt == nil) { return nil }; return alHead(tt) }()
	st0 := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
	st1 := func() any {
		if ((alTruthy(needGen) || (!(fntps == nil))) &&
			((st0 == nil) || (xaSbGet(" ?has_gen", st0) == nil))) {
			return xaSbPut(" ?has_gen", true, st0)
		} else {
			return st0
		}
	}()
	if ((st1 == nil) || (xaSbGet(" ?has_gen", st1) == nil)) {
		return mod
	} else {
		st2 := xaSbPut(
			alCat(" ?gfn:", fname),
			alCons(rawptypes, func() any { if alTruthy(hasret) { return rawret }; return nil }()),
			st1,
		)
		st3 := func() any { if (fntps == nil) { return st2 }; return xaSbPut(alCat(" ?gfntp:", fname), fntps, st2) }()
		return xaCmodSetTyptbl(mod, []any{ft, st3})
	}
}

// Check whether a raw type expression in a sibling XIF stub references only types known to `stypes` or `fntpset`
// (strictly: an unknown bare name is not assumed to be a struct).
func xaXifTypeKnownP(rawt any, stypes any, fntpset any) any {
	return xaIsTypeExprLoop([]any{alCons(rawt, nil)}, stypes, true, fntpset, true, true)
}

// Fails closed when a sibling XIF stub type is unknown to this unit (its own and every pulled sibling's
// struct/data/alias metas are in `stypes` by now), instead of silently erasing it to `any` or misreading
// an alias name as a struct.
func xaXifChkKnownType(rawt any, stypes any, fntpset any, name any) any {
	if alTruthy(xaXifTypeKnownP(rawt, stypes, fntpset)) {
		return true
	} else {
		panic(alCat("Link error: interface of ", alCat(name, alCat(" references unknown type ", xaStdFormatSexp(rawt)))))
	}
}

// Checks every typed parameter of a sibling XIF stub with `xa-xif-chk-known-type`; a string-spelled type
// (`(v "!vec")`) is kept only for the uniqueness mask and drops to an untyped parameter, as before.
func xaXifSanitizeParams(ps any, stypes any, fntpset any, name any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		p := alHead(ps)
		if ((pairp(p) && pairp(alTail(p))) == nil) {
			return xaXifSanitizeParams(alTail(ps), stypes, fntpset, name, alCons(p, acc))
		} else if stringp(nth(1, p)) {
			return xaXifSanitizeParams(alTail(ps), stypes, fntpset, name, alCons(alHead(p), acc))
		} else {
			_ok := xaXifChkKnownType(nth(1, p), stypes, fntpset, name)
			return xaXifSanitizeParams(alTail(ps), stypes, fntpset, name, alCons(p, acc))
		}
	}
}

// Register a sibling module's `xif-sig` stub (expanding any seeded `__xa_type_meta` aliases first) into the current module.
func xaXifApplySigIf(name any, stub0 any, ifm any, mod any) any {
	stub := func() any {
		if (ifm == nil) {
			return stub0
		} else {
			ex := xaExpandTypeAliasesIf([]any{stub0}, ifm)
			if pairp(ex) {
				return alHead(ex)
			} else {
				return stub0
			}
		}
	}()
	tt0 := xaCmodTyptbl(mod)
	stypes := func() any { if (tt0 == nil) { return nil }; return alHead(alTail(tt0)) }()
	hdr := func() any { if pairp(alTail(stub)) { return nth(1, stub) }; return nil }()
	isgenfn := pairp(hdr)
	hinfo := func() any { if alTruthy(isgenfn) { return xaParseFnHdr(hdr, "Function error") }; return nil }()
	fntps := func() any { if alTruthy(isgenfn) { return nth(2, hinfo) }; return nil }()
	fneff := func() any { if alTruthy(isgenfn) { return nth(3, hinfo) }; return nil }()
	fntpset := func() any { if (fntps == nil) { return nil }; return xaStrListToAvl(fntps, nil) }()
	effset := func() any { if (fneff == nil) { return nil }; return xaStrListToAvl(fneff, nil) }()
	rawparams := nth(2, stub)
	pu := xaParseParamUniques(rawparams, nil, nil)
	params := xaXifSanitizeParams(rawparams, stypes, fntpset, name, nil)
	pr := xaParseTypedParamsTp(params, stypes, fntpset, nil, nil, nil, nil, nil)
	sig := xaSplitDefunSig(alTail(alTail(alTail(stub))))
	rawret0 := func() any { if alTruthy(alHead(sig)) { return alHead(xaSplitRetRefinementTp(nth(1, sig), stypes, true, fntpset)) }; return nil }()
	retOk := alAnd(
		alHead(sig),
		func() any {
			return alAnd(
				(!stringp(rawret0)),
				func() any {
					return xaXifChkKnownType(rawret0, stypes, fntpset, name)
				},
			)
		},
	)
	rawret := func() any { if alTruthy(retOk) { return rawret0 }; return nil }()
	rtype := func() any { if alTruthy(retOk) { return xaNormTypeValIn(rawret, stypes, true, fntpset, true) }; return 0 }()
	runiq := func() any { if (alTruthy(alHead(sig)) && alTruthy(xaTypeIsUniqueP(rawret0))) { return xaTypeUniqueBase(rawret0) }; return nil }()
	sname := func() any {
		if alTruthy(isgenfn) {
			return alStr(alHead(hdr))
		} else if symbolp(hdr) {
			return alStr(hdr)
		} else {
			return name
		}
	}()
	rawptypes := nth(4, pr)
	_effok := xaValidateFnTypeEffs(
		func() any { if alTruthy(retOk) { return alCons(rawret, rawptypes) }; return rawptypes }(),
		effset,
	)
	cres := func() any { if alTruthy(nth(2, sig)) { return xaParseFnCapSpecIn(nth(3, sig), effset) }; return nil }()
	fneffdecl := func() any { if (cres == nil) { return nil }; return nth(1, cres) }()
	needGen := alOr(
		isgenfn,
		func() any {
			return alOr(
				(!(fneff == nil)),
				func() any {
					return alOr(
						(!(fneffdecl == nil)),
						func() any {
							return xaXifRawHasParamP(
								func() any { if alTruthy(retOk) { return alCons(rawret, rawptypes) }; return rawptypes }(),
								stypes,
							)
						},
					)
				},
			)
		},
	)
	mod1 := xaXifRecordXu(
		name,
		alHead(pu),
		xaScanRecordFnmeta(sname, alCons(alTail(pu), alHead(pu)), runiq, nil, mod),
	)
	mod2 := xaXifPutExtft(name, nth(1, pr), rtype, nth(2, pr), mod1)
	mod3 := func() any { if alEqual(sname, name) { return mod2 }; return xaXifPutExtft(sname, nth(1, pr), rtype, nth(2, pr), mod2) }()
	mod4 := xaXifRecordGfn(name, rawptypes, rawret, retOk, fntps, needGen, mod3)
	mod5 := func() any { if alEqual(sname, name) { return mod4 }; return xaXifRecordGfn(sname, rawptypes, rawret, retOk, fntps, needGen, mod4) }()
	mod6 := xaScanRecordFneff(name, fneff, fneffdecl, mod5)
	ridx := xaRestMarkerIdx(rawparams, 0)
	mod7 := func() any { if (ridx < 0) { return mod6 }; return xaXifRecordRest(name, ridx, mod6) }()
	if alEqual(sname, name) {
		return mod7
	} else {
		mod8 := xaScanRecordFneff(sname, fneff, fneffdecl, mod7)
		if (ridx < 0) {
			return mod8
		} else {
			return xaXifRecordRest(sname, ridx, mod8)
		}
	}
}

// Record an imported sibling's `&rest` arity under `" ?rest:<name>"` and queue the name in `" ?rest_ext"`,
// the list `xa-rstl-lower-cmod` reads so a cross-unit variadic call packs exactly like a same-file one.
func xaXifRecordRest(name any, ridx any, mod any) any {
	tt := xaCmodTyptbl(mod)
	ft := func() any { if (tt == nil) { return nil }; return alHead(tt) }()
	st := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
	st1 := xaSbPut(alCat(" ?rest:", name), ridx, st)
	return xaCmodSetTyptbl(
		mod,
		[]any{ft, xaSbPut(" ?rest_ext", alCons(name, xaSbGetVal(" ?rest_ext", st1)), st1)},
	)
}

// Append an external function's `(ptypes . rtype)` signature to the `?extft` entry of the module's type table.
func xaXifPutExtft(name any, ptypes any, rtype any, hastyp any, mod any) any {
	if (alTruthy(hastyp) || (!(alEqual(rtype, 0)))) {
		tt := xaCmodTyptbl(mod)
		ft := func() any { if (tt == nil) { return nil }; return alHead(tt) }()
		st := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
		old := func() any {
			h := xaSbGet(" ?extft", st)
			if (h == nil) {
				return nil
			} else {
				return alTail(h)
			}
		}()
		return xaCmodSetTyptbl(
			mod,
			[]any{ft, xaSbPut(" ?extft", alCons(alCons(name, alCons(ptypes, rtype)), old), st)},
		)
	} else {
		return mod
	}
}

// Tail-recursive worker applying all `xif-sig` items with seeded sibling `ifm` type-alias metadata, and marking every
// `xif-ustd` name (a sibling's user definition of a stdlib function) ` ?user_std:` like a same-unit override (U4).
func xaXifApplySigsLoop(items any, ifm any, mod any) any {
	if (items == nil) {
		return mod
	} else {
		it := alHead(items)
		if alTruthy(xaXifItemKindP(it, "xif-sig")) {
			return xaXifApplySigsLoop(alTail(items), ifm, xaXifApplySigIf(nth(1, it), nth(3, it), ifm, mod))
		} else if alTruthy(xaXifItemKindP(it, "xif-ustd")) {
			return xaXifApplySigsLoop(alTail(items), ifm, xaScanPreMarkUserStd(nth(1, it), mod))
		} else {
			return xaXifApplySigsLoop(alTail(items), ifm, mod)
		}
	}
}

// Raw parameter and return type expressions of an (alias-expanded) `xif-sig` stub, skipping string-spelled types.
func xaXifStubRawTypes(stub any) any {
	ps := func() any { if pairp(alTail(alTail(stub))) { return nth(2, stub) }; return nil }()
	sig := xaSplitDefunSig(func() any { if pairp(alTail(alTail(stub))) { return alTail(alTail(alTail(stub))) }; return nil }())
	pts := xaXifParamRawTypes(ps, nil)
	if (alTruthy(alHead(sig)) && (!(stringp(nth(1, sig))))) {
		return alCons(nth(1, sig), pts)
	} else {
		return pts
	}
}

// Collects the declared raw types of a stub parameter list (non-string annotations only).
func xaXifParamRawTypes(ps any, acc any) any {
	if (pairp(ps) == nil) {
		return acc
	} else if (pairp(alHead(ps)) && pairp(alTail(alHead(ps))) && (!(stringp(nth(1, alHead(ps)))))) {
		return xaXifParamRawTypes(alTail(ps), alCons(nth(1, alHead(ps)), acc))
	} else {
		return xaXifParamRawTypes(alTail(ps), acc)
	}
}

// Tests whether any sibling `xif-sig` stub is generic or uses a parameterized type known from the sibling metas, i.e.
// whether applying the stubs will turn on Wave-2 (`" ?has_gen"`).
func xaXifSigsNeedGenP(items any, ifm any, stypes any) any {
	if (items == nil) {
		return nil
	} else {
		it := alHead(items)
		if alTruthy(xaXifItemKindP(it, "xif-sig")) {
			stub0 := nth(3, it)
			stub := func() any {
				if (ifm == nil) {
					return stub0
				} else {
					ex := xaExpandTypeAliasesIf([]any{stub0}, ifm)
					if pairp(ex) {
						return alHead(ex)
					} else {
						return stub0
					}
				}
			}()
			hdr := func() any { if pairp(alTail(stub)) { return nth(1, stub) }; return nil }()
			if (pairp(hdr) || alTruthy(xaXifRawHasParamP(xaXifStubRawTypes(stub), stypes))) {
				return true
			} else {
				return xaXifSigsNeedGenP(alTail(items), ifm, stypes)
			}
		} else {
			return xaXifSigsNeedGenP(alTail(items), ifm, stypes)
		}
	}
}

// Stubs are applied after the unit's own scan, but a generic/parameterized sibling stub must turn on `" ?has_gen"`
// BEFORE it, so own functions record their raw `" ?gfn:"` signatures (and explicit `-> any` stays `any`).
func xaXifPreMarkGen(items any, ifm any, mod any) any {
	tt := xaCmodTyptbl(mod)
	st := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
	if ((!(st == nil)) && alTruthy(xaSbHasP(" ?has_gen", st))) {
		return mod
	} else if alTruthy(xaXifSigsNeedGenP(items, ifm, st)) {
		return xaScanPreMarkGen(mod)
	} else {
		return mod
	}
}

// Expand built-in macros (`struct`/`data`/type aliases) against sibling metas and the linker's ADT tag-base pins,
// localize module-private generated struct/data helpers, enforce reserved stdlib names on expanded defs (unless
// compiling `std_`), resolve caller and sibling aliases for Wave-2 pre-marking, and scan.
func xaXifScanUnit(forms any, objid any, items any, ifm any, privmap any, mod any) any {
	_pchk := xaCheckPureSyntax(forms)
	_nchk := xaModChkNestedModimp(forms)
	mforms := func() any { if alTruthy(xaModHasFormsP(forms)) { return xaExpandModulesIf(forms, ifm) }; return forms }()
	xforms0 := xaExpandMacrosSeeded(mforms, xaAppendFast(ifm, xaXifPickDbasePins(items, nil)))
	xforms := xaModLocalizePrivDefs(xforms0, privmap, nil)
	_rsv := func() any { if alEqual(objid, "std_") { return true }; return xaXaoChkReservedDefs(xforms) }()
	aliasMetas := xaAppendFast(ifm, xaTaOwnMetas(mforms, ifm))
	__th_1 := mod
	__th_2 := xaScanPreMetas(ifm, __th_1)
	__th_3 := xaXifPreMarkGen(items, aliasMetas, __th_2)
	__th_4 := xaScanPreMetas(xforms, __th_3)
	__th_5 := xaScanTopRaw(xforms, __th_4)
	return xaXifApplySigsLoop(items, aliasMetas, __th_5)
}

// Check whether an ASCII byte is horizontal whitespace (space, tab, or CR) for manifest parsing.
func xaUxdWsP(ch int64) bool {
	return (alEqual(ch, 32) || alEqual(ch, 9) || alEqual(ch, 13))
}

// Advance an index past leading horizontal whitespace in a daemon manifest line.
func xaUxdSkipWsL(s string, i int64, end int64) int64 {
	if (i >= end) {
		return i
	} else if alTruthy(xaUxdWsP(alAt(s, i))) {
		return xaUxdSkipWsL(s, (i + 1), end)
	} else {
		return i
	}
}

// Trim trailing horizontal whitespace from a daemon manifest line.
func xaUxdTrimWsR(s string, l0 int64, i int64) int64 {
	if (i <= l0) {
		return i
	} else if alTruthy(xaUxdWsP(alAt(s, (i - 1)))) {
		return xaUxdTrimWsR(s, l0, (i - 1))
	} else {
		return i
	}
}

// Join a base directory and relative file path for daemon manifest resolution.
func xaUxdJoinPath(dir string, rel string) string {
	if alEqual(dir, ".") {
		return rel
	} else if alEqual(dir, "/") {
		return alCat("/", rel)
	} else {
		return alCat(dir, alCat("/", rel))
	}
}

// Check via `sys-stat` whether a path exists and is a regular non-directory file.
// !caps: !fs-ro
func xaUxdRegfileP(p any) any {
	st := sysStat(p)
	if (st == nil) {
		return nil
	} else {
		return (nth(3, st) == nil)
	}
}

// Parse a newline-delimited manifest file (ignoring comments/blanks) and parse all referenced `.aln` source files.
// !caps: !fs-ro
func xaUxdManLoop(text any, pos any, n any, mdir any, acc any) any {
	if (pos >= n) {
		return alCons(true, reverse(acc))
	} else {
		nl := stringFind(text, "\n", pos)
		rawEnd := func() any { if (nl < 0) { return n }; return nl }()
		nxt := func() any { if (nl < 0) { return n }; return (nl + 1) }()
		l0 := xaUxdSkipWsL(text, pos, rawEnd)
		l1 := xaUxdTrimWsR(text, l0, rawEnd)
		if ((l0 >= l1) || alEqual(alAt(text, l0), 35)) {
			return xaUxdManLoop(text, nxt, n, mdir, acc)
		} else {
			entry := alSub(text, l0, l1)
			fpath := func() any { if alEqual(alAt(entry, 0), 47) { return entry }; return xaUxdJoinPath(mdir, entry) }()
			if (xaUxdRegfileP(fpath) == nil) {
				return alCons(nil, alCat("manifest entry not found: ", entry))
			} else {
				pforms := xaStdParseLisp(readFile(fpath))
				return xaUxdManLoop(text, nxt, n, mdir, xaRevPrepend(pforms, acc))
			}
		}
	}
}

// Load and parse all source files listed in a compiler-daemon manifest file.
// !caps: !fs-ro
func xaUxdReadManifest(mpath any, cwd any) any {
	if (xaUxdRegfileP(mpath) == nil) {
		return alCons(nil, alCat("manifest file not found: ", mpath))
	} else {
		text := readFile(mpath)
		return xaUxdManLoop(text, 0, alLen(text), cwd, nil)
	}
}

// Replace CR/LF bytes with spaces so daemon protocol replies remain single-line framed.
func xaUxdOneLineLoop(s string, i int64, n int64, acc XaCompStrList) string {
	if (i >= n) {
		return xaJoinRev(acc)
	} else {
		c := alAt(s, i)
		p := func() any { if (alEqual(c, 10) || alEqual(c, 13)) { return " " }; return alSub(s, i, (i + 1)) }()
		return xaUxdOneLineLoop(s, (i + 1), n, alCons(p, acc))
	}
}

// Sanitize an arbitrary message string into a single-line daemon response.
func xaUxdOneLine(s string) string {
	return xaUxdOneLineLoop(s, 0, alLen(s), nil)
}

// Write a bounded-timeout reply to a client Unix socket fd and close it.
// !caps: !net
func xaUxdReplyClose(cfd any, msg any) any {
	_ = unixWriteBounded(cfd, msg, 2000)
	return unixClose(cfd)
}

// Verify a single capability token requested for daemon eval is empty or `none`.
func xaUxdEvalCapSafeP(c string) bool {
	return (alEqual(c, "") || alEqual(c, "none"))
}

// Verify every comma-separated capability token in a daemon eval request is safe (`none`).
func xaUxdEvalCapsListOkP(xs XaCompStrList) bool {
	if (xs == nil) {
		return true
	} else if alTruthy(xaUxdEvalCapSafeP(alHead(xs))) {
		return xaUxdEvalCapsListOkP(alTail(xs))
	} else {
		return nil
	}
}

// Reject any daemon `(eval ...)` request asking for capabilities beyond `none`.
func xaUxdEvalCapsOkP(caps any) any {
	if (caps == nil) {
		return true
	} else if stringp(caps) {
		if (alEqual(caps, "") || alEqual(caps, "none")) {
			return true
		} else {
			return xaUxdEvalCapsListOkP(xaSplitComma(caps))
		}
	} else {
		return nil
	}
}

// Check that a daemon compile request path is a non-empty absolute path starting with `/`.
func xaUxdAbsolutePathP(path any) any {
	return (stringp(path) && (alLen(path) > 0) && alEqual(alAt(path, 0), 47))
}

// Validate a 13- or 14-element `compile-v2` daemon request (compiler binary fingerprint and absolute paths) and
// read/parse its source or manifest.
// !caps: !fs
func xaUxdReadCompileReq(req any, fingerprint any) any {
	rlen := xaListLen(req)
	if (((!(alEqual(rlen, 13))) && (!(alEqual(rlen, 14)))) || (!(alEqual(nth(11, req), fingerprint)))) {
		return alCons(nil, "bad compile request or compiler identity mismatch")
	} else {
		srcPath := nth(1, req)
		outPath := nth(2, req)
		isMan := nth(9, req)
		if ((xaUxdAbsolutePathP(srcPath) == nil) ||
			(xaUxdAbsolutePathP(outPath) == nil) ||
			(xaUxdAbsolutePathP(nth(12, req)) == nil)) {
			return alCons(nil, "bad compile paths")
		} else if alTruthy(isMan) {
			return xaUxdReadManifest(srcPath, nth(12, req))
		} else if (xaUxdRegfileP(srcPath) == nil) {
			return alCons(nil, "file not found")
		} else {
			return alCons(true, xaStdParseLisp(readFile(srcPath)))
		}
	}
}

// Compile the `(forms . privmap)` of `xa-expand-user-macros-try` for a daemon `compile-v2` request through the AIR
// x86-64 pipeline (request caps, shake, -O2, contracts, trace, and `--no-typecheck`/`--strict-types`, as the cold
// `alien` build) and write the ELF.
// !caps: (!jit !try !fs)
func xaUxdHandleCompileAir(fpm any, req any) any {
	caps := nth(3, req)
	traceFn := nth(8, req)
	tfn := func() any { if (stringp(traceFn) && (alLen(traceFn) > 0)) { return traceFn }; return nil }()
	tcRaw := xaNthSafe(13, req)
	tcMode := func() any {
		if alEq(tcRaw, alSym("strict")) {
			return alSym("strict")
		} else if (!(tcRaw == nil)) {
			return true
		} else {
			return nil
		}
	}()
	cmod := xaAirPrepCmodTc(
		alHead(fpm),
		func() any { if (caps == nil) { return "all" }; return caps }(),
		nth(4, req),
		nth(10, req),
		nth(5, req),
		nth(6, req),
		nth(7, req),
		tfn,
		true,
		tcMode,
		func() any { if (alTail(fpm) == nil) { return true }; return alTail(fpm) }(),
	)
	packed := xaCompileAirM4bCmodElf(cmod, nth(10, req))
	_ = xaWriteElfRaw(nth(2, req), packed)
	return alCat("OK ", alCat(alStr(alHead(packed)), "\n"))
}

// Error payload of a failed `xa-try` (or an error message) as text.
func xaUxdErrText(v any) any {
	if stringp(v) {
		return v
	} else {
		return formatSexp(v)
	}
}

// Single-line `ERR <msg>` daemon reply for an error payload.
func xaUxdErrLine(v any) any {
	return alCat("ERR ", alCat(xaUxdOneLine(xaUxdErrText(v)), "\n"))
}

// Compile a prepared request inside `xa-try` and return its `OK <bytes>` / `ERR <msg>` reply line.
// !caps: (!jit !try !fs)
func xaUxdCompileAirReply(req any, fpm any) any {
	res := xaTry(
		func() any {
			return xaUxdHandleCompileAir(fpm, req)
		},
	)
	if alEqual(alAt(res, 0), alSym("ok")) {
		return alAt(res, 1)
	} else {
		return xaUxdErrLine(alAt(res, 1))
	}
}

// Parse and clamp a 7- or 8-element daemon `(eval ...)` request (checking capability safety, mem/step caps, and optional typecheck mode `nil`/`t`/`strict`).
func xaUxdEvalParse(req any) any {
	rlen := xaListLen(req)
	if ((!(alEqual(rlen, 7))) && (!(alEqual(rlen, 8)))) {
		return alCons(nil, "bad eval request")
	} else {
		formsRaw := nth(1, req)
		fnName := nth(2, req)
		argsRaw := nth(3, req)
		caps := nth(4, req)
		mbRaw := nth(5, req)
		msRaw := nth(6, req)
		tcRaw := xaNthSafe(7, req)
		tcMode := func() any {
			if alEq(tcRaw, alSym("strict")) {
				return alSym("strict")
			} else if (!(tcRaw == nil)) {
				return true
			} else {
				return nil
			}
		}()
		if (stringp(fnName) == nil) {
			return alCons(nil, "bad eval fn name")
		} else if (xaUxdEvalCapsOkP(caps) == nil) {
			return alCons(nil, "eval daemon forbids requested capability")
		} else {
			maxBytes := func() any { if (numberp(mbRaw) && (mbRaw > 0)) { return func() any { if (mbRaw > 67108864) { return 67108864 }; return mbRaw }() }; return 1048576 }()
			maxSteps := func() any { if (numberp(msRaw) && (msRaw > 0)) { return func() any { if (msRaw > 10000000) { return 10000000 }; return msRaw }() }; return 1000000 }()
			forms := func() any { if stringp(formsRaw) { return xaStdParseLisp(formsRaw) }; return formsRaw }()
			args := func() any {
				if stringp(argsRaw) {
					if (alEqual(argsRaw, "") || alEqual(argsRaw, "()")) {
						return nil
					} else {
						ap := xaStdParseLisp(argsRaw)
						if (ap == nil) {
							return nil
						} else {
							return alHead(ap)
						}
					}
				} else {
					return argsRaw
				}
			}()
			return alCons(true, []any{
				forms,
				fnName,
				args,
				func() any { if (caps == nil) { return "none" }; return caps }(),
				maxBytes,
				maxSteps,
				tcMode,
			})
		}
	}
}

// Worker-side evaluator running a single parsed `(eval ...)` request inside `xa-jit-sandbox` and formatting `OK`/`ERR`.
// !caps: !jit
func xaUxdRunEval(line any) any {
	parsed := xaStdParseLisp(line)
	if ((pairp(alHead(parsed)) == nil) ||
		alTruthy(alTail(parsed)) ||
		(!(alEq(alHead(alHead(parsed)), alSym("eval"))))) {
		return "ERR bad eval request"
	} else {
		p := xaUxdEvalParse(alHead(parsed))
		if (alHead(p) == nil) {
			return alCat("ERR ", alTail(p))
		} else {
			spec := alTail(p)
			res := xaJitSandbox(nth(0, spec), nth(1, spec), nth(2, spec), nth(3, spec), nth(4, spec), nth(5, spec))
			if alEqual(alAt(res, 0), alSym("ok")) {
				return alCat("OK ", xaUxdOneLine(formatSexp(alAt(res, 1))))
			} else {
				value := alAt(res, 1)
				return alCat("ERR ", xaUxdOneLine(func() any { if stringp(value) { return value }; return formatSexp(value) }()))
			}
		}
	}
}

// Entry point invoked in an isolated `prlimit`/`timeout` subprocess (`--call xa-uxd-eval-worker`) to run one eval line from stdin.
// !caps: (!io !jit)
func xaUxdEvalWorker() any {
	return xaUxdRunEval(readLine())
}

// Inspect a raw daemon `(eval ...)` wire line via pure `xa-std-parse-lisp-try` to decode its optional 8th element (`nil`, `t`, or `strict`).
func xaUxdEvalTcMode(line string) any {
	pres := xaStdParseLispTry(line)
	if (!(alEq(alAt(pres, 0), alSym("ok")))) {
		return nil
	} else {
		parsed := alAt(pres, 1)
		if (pairp(alHead(parsed)) &&
			(alTail(parsed) == nil) &&
			alEq(alHead(alHead(parsed)), alSym("eval"))) {
			v := xaNthSafe(7, alHead(parsed))
			if alEq(v, alSym("strict")) {
				return alSym("strict")
			} else if (!(v == nil)) {
				return true
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Spawn a CPU/AS/time-bounded child compiler subprocess to execute a daemon `(eval ...)` request safely.
// !caps: (!exec !net)
func xaUxdHandleEval(cfd any, line string) any {
	tcm := xaUxdEvalTcMode(line)
	cmd := func() any {
		if alEq(tcm, alSym("strict")) {
			return "exec /usr/bin/timeout --kill-after=1s 5s /usr/bin/prlimit --cpu=3:3 --as=536870912:536870912 --core=0:0 -- \"/proc/$PPID/exe\" --raw --strict-types --call xa-uxd-eval-worker"
		} else if (!(tcm == nil)) {
			return "exec /usr/bin/timeout --kill-after=1s 5s /usr/bin/prlimit --cpu=3:3 --as=536870912:536870912 --core=0:0 -- \"/proc/$PPID/exe\" --raw --no-typecheck --call xa-uxd-eval-worker"
		} else {
			return "exec /usr/bin/timeout --kill-after=1s 5s /usr/bin/prlimit --cpu=3:3 --as=536870912:536870912 --core=0:0 -- \"/proc/$PPID/exe\" --raw --call xa-uxd-eval-worker"
		}
	}()
	res := sysExec([]any{"/bin/sh", "-c", cmd}, alCat(line, "\n"))
	out := alHead(alTail(res))
	if (alEqual(alHead(res), 0) && (alLen(out) > 0) && (alLen(out) <= 262144)) {
		return xaUxdReplyClose(cfd, alCat(xaUxdOneLine(out), "\n"))
	} else {
		return xaUxdReplyClose(cfd, "ERR eval worker failed or exceeded a resource limit\n")
	}
}

// Parse one `(compile-v2 ...)` wire line (pure `xa-std-parse-lisp-try`), validate it under `xa-try`, read its sources
// and expand user macros: `(t req forms . privmap)` or `(nil . err-msg)`.
// !caps: (!try !fs !jit)
func xaUxdPrepCompile(line string, fingerprint any) any {
	pres := xaStdParseLispTry(line)
	if (!(alEq(alAt(pres, 0), alSym("ok")))) {
		return alCons(nil, "parse error")
	} else {
		parsed := alAt(pres, 1)
		if (!(pairp(alHead(parsed)) &&
			(alTail(parsed) == nil) &&
			alEq(alHead(alHead(parsed)), alSym("compile-v2")))) {
			return alCons(nil, "bad compile request")
		} else {
			req := alHead(parsed)
			rres := xaTry(
				func() any {
					return xaUxdReadCompileReq(req, fingerprint)
				},
			)
			if (!(alEqual(alAt(rres, 0), alSym("ok")))) {
				return alCons(nil, xaUxdErrText(alAt(rres, 1)))
			} else if (alHead(alAt(rres, 1)) == nil) {
				return alCons(nil, alTail(alAt(rres, 1)))
			} else {
				ures := xaExpandUserMacrosTry(alTail(alAt(rres, 1)))
				if (alHead(ures) == nil) {
					return ures
				} else {
					return alCons(true, alCons(req, alTail(ures)))
				}
			}
		}
	}
}

// Handle the control commands of one request line (`(ping)`, `(identity)`, `(eval ...)`, oversized and unknown
// requests reply and return t; `(quit)` replies and returns nil); a `(compile-v2 ...)` line returns 'compile.
// !caps: (!exec !net)
func xaUxdDispatchControl(cfd any, line any, fingerprint any) any {
	if alEqual(line, "(ping)") {
		_ = xaUxdReplyClose(cfd, "PONG\n")
		return true
	} else if alEqual(line, "(identity)") {
		_ = xaUxdReplyClose(cfd, alCat("PONG ", alCat(fingerprint, "\n")))
		return true
	} else if alEqual(line, "(quit)") {
		_ = xaUxdReplyClose(cfd, "BYE\n")
		return nil
	} else if (alLen(line) > 65535) {
		_ = xaUxdReplyClose(cfd, "ERR daemon request too large\n")
		return true
	} else if alTruthy(stringEqAt(line, 0, "(eval ")) {
		_ = xaUxdHandleEval(cfd, line)
		return true
	} else if alTruthy(stringEqAt(line, 0, "(compile-v2 ")) {
		return alSym("compile")
	} else {
		_ = xaUxdReplyClose(cfd, "ERR unknown command\n")
		return true
	}
}

// Route one daemon request: control and eval commands plus compiles; returns nil after `(quit)`.
// !caps: (!exec !net !try !fs !jit)
func xaUxdDispatchAir(cfd any, line any, fingerprint any) any {
	ctl := xaUxdDispatchControl(cfd, line, fingerprint)
	if (!(alEq(ctl, alSym("compile")))) {
		return ctl
	} else {
		pr := xaUxdPrepCompile(line, fingerprint)
		_ = xaUxdReplyClose(
			cfd,
			func() any { if alTruthy(alHead(pr)) { return xaUxdCompileAirReply(alHead(alTail(pr)), alTail(alTail(pr))) }; return xaUxdErrLine(alTail(pr)) }(),
		)
		return true
	}
}

// Close the daemon's listening socket and unlink its path (after `(quit)` or an accept failure), returning 0.
// !caps: (!net !fs)
func xaUxdShutdown(lfd any, sockPath any) any {
	_ = unixClose(lfd)
	_2 := sysUnlink(sockPath)
	return 0
}

// Accept loop of the warm compile daemon: serve one bounded request line per connection until `(quit)`.
// !caps: (!exec !net !try !fs !jit)
func xaUxdLoopAir(lfd any, sockPath any, fingerprint any) any {
	cfd := unixAccept(lfd)
	if (cfd == nil) {
		return xaUxdShutdown(lfd, sockPath)
	} else {
		line := unixReadLineBounded(cfd, 65535, 2000)
		if ((line == nil) || alEqual(alLen(line), 0)) {
			_ = unixClose(cfd)
			return xaUxdLoopAir(lfd, sockPath, fingerprint)
		} else if alTruthy(xaUxdDispatchAir(cfd, line, fingerprint)) {
			return xaUxdLoopAir(lfd, sockPath, fingerprint)
		} else {
			return xaUxdShutdown(lfd, sockPath)
		}
	}
}

// Fingerprint this daemon's own executable (`stat` of `/proc/$PPID/exe` from a child shell) as `dev:ino:size:mtime`.
// !caps: !exec
func xaUxdSelfFingerprint() any {
	identity := sysExec(
		[]any{"/bin/sh", "-c", "exec /usr/bin/stat -Lc '%d:%i:%s:%Y' -- \"/proc/$PPID/exe\""},
		"",
	)
	if (!(alEqual(alHead(identity), 0))) {
		panic("could not fingerprint running compiler")
	} else {
		fp := alHead(alTail(identity))
		return alSub(fp, 0, (alLen(fp) - 1))
	}
}

// Warm compiler daemon (`alien --daemon-start`): listens on `sock-path` and serves AIR x86-64 compiles, evals and
// control requests.
// !caps: (!exec !net !try !fs !jit)
func xaUnixDaemonServeAir(sockPath any) any {
	fingerprint := xaUxdSelfFingerprint()
	lfd := unixListen(sockPath)
	if (lfd == nil) {
		panic(alCat("unix-listen failed: ", sockPath))
	} else {
		return xaUxdLoopAir(lfd, sockPath, fingerprint)
	}
}

// Format a non-negative integer as a Lean 4 `Nat` literal (defaulting invalid values to `999` to fail closed).
func xaLeanNat(n any) any {
	if (numberp(n) && (n >= 0)) {
		return alStr(n)
	} else {
		return "999"
	}
}

// Format a signed integer as a Lean 4 `Int` literal (parenthesizing negatives; invalid values emit out-of-range sentinel).
func xaLeanInt(n any) any {
	if (numberp(n) == nil) {
		return "18446744073709551616"
	} else if (n < 0) {
		return xaCat3("(", alStr(n), ")")
	} else {
		return alStr(n)
	}
}

// Emit a `.invalidOp` Lean 4 `RawEncCheck` record so unrecognized/unresolved IR opcodes fail verification closed.
func xaLeanPushInvalid(op any, acc any) any {
	return alCons(alCat(".invalidOp ", xaLeanNat(op)), acc)
}

// Emit a `.branchRel` Lean 4 `RawEncCheck` with the resolved 32-bit PC-relative displacement.
func xaLeanPushBr(op any, lbl any, nextva any, tbl any, acc any) any {
	dst := xaSbGetVal(lbl, tbl)
	if (dst == nil) {
		return xaLeanPushInvalid(op, acc)
	} else {
		rel := (dst - nextva)
		return alCons(xaCat4(".branchRel ", xaLeanNat(op), " ", xaLeanInt(rel)), acc)
	}
}

// Emit a `.branchRel8` Lean 4 `RawEncCheck` with the resolved 8-bit short-branch displacement.
func xaLeanPushBr8(op any, lbl any, nextva any, tbl any, acc any) any {
	dst := xaSbGetVal(lbl, tbl)
	if (dst == nil) {
		return xaLeanPushInvalid(op, acc)
	} else {
		rel := (dst - nextva)
		return alCons(xaCat4(".branchRel8 ", xaLeanNat(op), " ", xaLeanInt(rel)), acc)
	}
}

// Emit a `.regReg` Lean 4 `RawEncCheck` recording opcode and register operand indices.
func xaLeanPushRegreg(op any, dst any, src any, acc any) any {
	return alCons(xaCat5(".regReg ", xaLeanNat(op), " ", xaLeanNat(dst), alCat(" ", xaLeanNat(src))), acc)
}

// Emit a `.regMem` Lean 4 `RawEncCheck` recording opcode, register, base register, and displacement.
func xaLeanPushRegmem(op any, reg any, base any, disp any, acc any) any {
	p1 := xaCat5(".regMem ", xaLeanNat(op), " ", xaLeanNat(reg), " ")
	return alCons(xaCat4(p1, xaLeanNat(base), " ", xaLeanInt(disp)), acc)
}

// Emit a `.memImm32` Lean 4 `RawEncCheck` for a `mov qword [base+disp], imm32` store (opcode 142 `mov-mi64`, e.g. the
// `-O2` GC slot-count stores and nil fills of `xa-gcd-rewrite`), recording base register, displacement, and immediate.
func xaLeanPushMemimm(op any, base any, disp any, imm any, acc any) any {
	p1 := xaCat5(".memImm32 ", xaLeanNat(op), " ", xaLeanNat(base), " ")
	return alCons(xaCat4(p1, xaLeanInt(disp), " ", xaLeanInt(imm)), acc)
}

// Emit a `.sibOp` Lean 4 `RawEncCheck` recording opcode, register, base, index, scale, and displacement.
func xaLeanPushSib(op any, reg any, base any, idx any, scale any, disp any, acc any) any {
	p1 := xaCat5(".sibOp ", xaLeanNat(op), " ", xaLeanNat(reg), " ")
	p2 := xaCat5(xaLeanNat(base), " ", xaLeanNat(idx), " ", xaLeanNat(scale))
	return alCons(xaCat4(p1, p2, " ", xaLeanInt(disp)), acc)
}

// Emit a `.vexOp` Lean 4 `RawEncCheck` recording a 3-register AVX/VEX opcode and operand register indices.
func xaLeanPushVex(op any, dst any, src1 any, src2 any, acc any) any {
	p1 := xaCat5(".vexOp ", xaLeanNat(op), " ", xaLeanNat(dst), " ")
	return alCons(xaCat4(p1, xaLeanNat(src1), " ", xaLeanNat(src2)), acc)
}

// Emit a `.vexImm` Lean 4 `RawEncCheck` recording a VEX opcode with an 8-bit immediate.
func xaLeanPushVeximm(op any, dst any, src any, imm8 any, acc any) any {
	p1 := xaCat5(".vexImm ", xaLeanNat(op), " ", xaLeanNat(dst), " ")
	return alCons(xaCat4(p1, xaLeanNat(src), " ", xaLeanNat(imm8)), acc)
}

// Emit a `.aluImm32` Lean 4 `RawEncCheck` recording an ALU/TLS immediate instruction.
func xaLeanPushAluimm(op any, dst any, imm any, acc any) any {
	p1 := xaCat5(".aluImm32 ", xaLeanNat(op), " ", xaLeanNat(dst), " ")
	return alCons(alCat(p1, xaLeanInt(imm)), acc)
}

// Emit a `.shiftImm` Lean 4 `RawEncCheck` recording a shift-by-immediate instruction.
func xaLeanPushShiftimm(op any, dst any, imm any, acc any) any {
	p1 := xaCat5(".shiftImm ", xaLeanNat(op), " ", xaLeanNat(dst), " ")
	return alCons(alCat(p1, xaLeanInt(imm)), acc)
}

// Emit a `.movImm64` Lean 4 `RawEncCheck` recording a 64-bit immediate move.
func xaLeanPushMovimm(dst any, imm any, acc any) any {
	return alCons(xaCat4(".movImm64 ", xaLeanNat(dst), " ", xaLeanInt(imm)), acc)
}

// Translate one x86-64 IR instruction at virtual address `va` into Lean 4 `RawEncCheck` encoding-bounds obligations
// (`setcc r8` / `movzx r32, r8` / `bswap r32` as one-register `.regReg`; `lea` with base+index*2^scale+disp32 as `.sibOp`;
// `vmovapd ymm, ymm` as a two-register `.vexOp`; `mov qword gs:[disp32], imm32` as a base-0 `.memImm32`).
func xaLeanInstChecks(ins any, va any, tbl any, acc any) any {
	op := alHead(ins)
	__xar_case_k := op
	switch __xar_case_k {
	case 0, 21, 46, 48, 49, 50, 51, 52, 53, 54, 55, 68, 75, 103, 104, 105:
		return acc
	case 47:
		if (!(alTruthy(xaSbHasP(nth(1, ins), tbl)))) {
			return xaLeanPushInvalid(47, acc)
		} else {
			return acc
		}
	case 1, 22, 23, 24, 25, 26, 27, 28, 29, 30, 37, 56, 69, 78, 139, 79, 80, 82, 83, 84, 85, 86, 87, 88, 89, 90, 91, 92, 93, 94, 99, 100, 101, 102, 116, 117, 118, 119, 132, 133, 152, 153, 154, 156, 158, 159, 160, 163, 168:
		return xaLeanPushRegreg(op, nth(1, ins), nth(2, ins), acc)
	case 2, 14, 38, 81, 95, 97, 106, 111, 114, 121, 126, 127, 134, 135, 143:
		return xaLeanPushRegmem(op, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 3, 39, 72, 73, 74, 96, 98, 107, 115, 122, 128, 136, 144, 151:
		return xaLeanPushRegmem(op, nth(3, ins), nth(1, ins), nth(2, ins), acc)
	case 4:
		return xaLeanPushMovimm(nth(1, ins), nth(2, ins), acc)
	case 142:
		return xaLeanPushMemimm(142, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 5:
		return xaLeanPushBr(5, nth(2, ins), (va + 6), tbl, acc)
	case 6:
		return xaLeanPushBr8(6, nth(2, ins), (va + 2), tbl, acc)
	case 7:
		return xaLeanPushBr(7, nth(1, ins), (va + 5), tbl, acc)
	case 8:
		return xaLeanPushBr8(8, nth(1, ins), (va + 2), tbl, acc)
	case 9:
		return xaLeanPushBr(9, nth(1, ins), (va + 5), tbl, acc)
	case 10, 11, 12, 13, 31, 32, 33, 70:
		return xaLeanPushAluimm(op, nth(1, ins), nth(2, ins), acc)
	case 15, 16:
		a1 := xaLeanPushRegreg(op, nth(1, ins), nth(1, ins), acc)
		return xaLeanPushBr(op, nth(2, ins), (va + 7), tbl, a1)
	case 17:
		a1 := xaLeanPushRegreg(17, nth(2, ins), nth(2, ins), acc)
		return xaLeanPushBr(17, nth(1, ins), (va + 7), tbl, a1)
	case 18, 19, 57, 58, 59, 60, 61, 62, 63, 64, 65, 66, 67, 138:
		return xaLeanPushRegreg(op, nth(1, ins), nth(1, ins), acc)
	case 20:
		return xaLeanPushAluimm(20, 0, nth(1, ins), acc)
	case 34, 35, 36, 137:
		return xaLeanPushShiftimm(op, nth(1, ins), nth(2, ins), acc)
	case 40:
		return xaLeanPushSib(40, nth(1, ins), nth(2, ins), nth(3, ins), 0, xaIdxDisp(ins), acc)
	case 41:
		return xaLeanPushSib(41, nth(3, ins), nth(1, ins), nth(2, ins), 0, xaIdxDisp(ins), acc)
	case 42:
		return xaLeanPushSib(42, nth(1, ins), nth(2, ins), nth(3, ins), 2, xaIdxDisp(ins), acc)
	case 120:
		return xaLeanPushSib(120, nth(1, ins), nth(2, ins), nth(3, ins), 2, xaIdxDisp(ins), acc)
	case 43:
		return xaLeanPushSib(43, nth(3, ins), nth(1, ins), nth(2, ins), 2, xaIdxDisp(ins), acc)
	case 44:
		return xaLeanPushSib(44, nth(1, ins), nth(2, ins), nth(3, ins), 3, xaIdxDisp(ins), acc)
	case 45:
		return xaLeanPushSib(45, nth(3, ins), nth(1, ins), nth(2, ins), 3, xaIdxDisp(ins), acc)
	case 71:
		return xaLeanPushAluimm(71, nth(2, ins), nth(1, ins), acc)
	case 76, 145:
		return xaLeanPushRegreg(op, nth(2, ins), nth(3, ins), acc)
	case 148:
		return xaLeanPushSib(148, nth(1, ins), nth(2, ins), nth(3, ins), nth(4, ins), nth(5, ins), acc)
	case 77:
		a1 := xaLeanPushRegreg(77, nth(1, ins), nth(2, ins), acc)
		return xaLeanPushAluimm(77, nth(1, ins), nth(3, ins), a1)
	case 108, 109, 110, 113, 123, 124, 125, 129, 130, 131, 161, 162:
		return xaLeanPushVex(op, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 112, 155, 157:
		return xaLeanPushVeximm(op, nth(1, ins), nth(2, ins), nth(3, ins), acc)
	case 164:
		return xaLeanPushVex(164, nth(1, ins), nth(2, ins), nth(2, ins), acc)
	case 140:
		return xaLeanPushRegreg(140, nth(2, ins), nth(2, ins), acc)
	case 141:
		return xaLeanPushRegreg(141, nth(1, ins), nth(1, ins), acc)
	case 150:
		return xaLeanPushMemimm(150, 0, nth(1, ins), nth(2, ins), acc)
	default:
		return xaLeanPushInvalid(op, acc)
	}
}

// Walk relaxed IR instructions tracking byte offsets to accumulate Lean 4 `RawEncCheck` items.
func xaLeanCollectIrRaw(insts any, pos any, vbase any, tbl any, acc any) any {
	if (insts == nil) {
		return acc
	} else {
		ins := alHead(insts)
		sz := xaInstSize(ins, pos)
		va := alWrap((vbase + pos))
		nacc := xaLeanInstChecks(ins, va, tbl, acc)
		return xaLeanCollectIrRaw(alTail(insts), alWrap((pos + sz)), vbase, tbl, nacc)
	}
}

// Collect Lean 4 `RawEncCheck` items for VEX/SIMD, SHA-NI, SIB, and extended runtime instructions emitted by the shared runtime.
func xaLeanCollectRtVexLoop(insts any, pos any, vbase any, tbl any, acc any) any {
	if (insts == nil) {
		return acc
	} else {
		ins := alHead(insts)
		sz := xaInstSize(ins, pos)
		op := alHead(ins)
		if (((op >= 106) && (op <= 135)) ||
			(op == 142) ||
			((op >= 151) && (op <= 163)) ||
			((op >= 40) && (op <= 45))) {
			va := alWrap((vbase + pos))
			nacc := xaLeanInstChecks(ins, va, tbl, acc)
			return xaLeanCollectRtVexLoop(alTail(insts), alWrap((pos + sz)), vbase, tbl, nacc)
		} else {
			return xaLeanCollectRtVexLoop(alTail(insts), alWrap((pos + sz)), vbase, tbl, acc)
		}
	}
}

// Format a non-empty list of Lean 4 check terms as an indented `[ ... ]` list literal.
func xaLeanFmtItemsLoop(items any, first any, acc any) any {
	if (items == nil) {
		return xaJoinRev(alCons("  ]\n", acc))
	} else {
		pfx := func() any { if alTruthy(first) { return "  [ " }; return "  , " }()
		return xaLeanFmtItemsLoop(alTail(items), nil, alCons(xaCat3(pfx, alHead(items), "\n"), acc))
	}
}

// Format a list of Lean 4 `RawEncCheck` terms (or `[]` when empty).
func xaLeanFmtChecks(items any) any {
	if (items == nil) {
		return "  []\n"
	} else {
		return xaLeanFmtItemsLoop(items, true, nil)
	}
}

// Wrap collected `RawEncCheck` items into a complete Lean 4 file proving `verifyRawIRStream` and `allRawEncBoundsOK`.
func xaLeanFormatLiveIr(items any) any {
	hdr := "import alien_compiler_proofs\nopen AlienCompilerProofs\n\nnamespace AlienLiveIR\n\nset_option maxRecDepth 65536\nset_option maxHeartbeats 4000000\n\ndef liveIRChecks : List RawEncCheck :=\n"
	body := xaLeanFmtChecks(items)
	ftr := "\ntheorem live_ir_encoding_valid :\n    verifyRawIRStream liveIRChecks = true /\\\n    allRawEncBoundsOK liveIRChecks := by\n  have h : verifyRawIRStream liveIRChecks = true := by decide\n  exact And.intro h (verifyRawIRStream_sound liveIRChecks h)\n\n#print axioms live_ir_encoding_valid\n\nend AlienLiveIR\n"
	return xaCat3(hdr, body, ftr)
}

// Escape backslashes, quotes, and control characters when serializing IR string operands to S-expressions.
func xaIrSexpEscLoop(s any, i any, start any, n any, acc any) any {
	if (i >= n) {
		if (acc == nil) {
			return xaCat3("\"", s, "\"")
		} else {
			tail := func() any { if (start < n) { return alCons(alSub(s, start, n), acc) }; return acc }()
			return xaJoinRev(alCons("\"", tail))
		}
	} else {
		c := alAt(s, i)
		esc := func() any {
			__xar_case_k := c
			switch __xar_case_k {
			case 92:
				return "\\\\"
			case 34:
				return "\\\""
			case 10:
				return "\\n"
			case 13:
				return "\\r"
			case 9:
				return "\\t"
			default:
				return nil
			}
		}()
		if (esc == nil) {
			return xaIrSexpEscLoop(s, alWrap((i + 1)), start, n, acc)
		} else {
			a1 := func() any { if (acc == nil) { return alCons("\"", acc) }; return acc }()
			a2 := func() any { if (start < i) { return alCons(alSub(s, start, i), a1) }; return a1 }()
			return xaIrSexpEscLoop(s, alWrap((i + 1)), alWrap((i + 1)), n, alCons(esc, a2))
		}
	}
}

// Serialize a string as a double-quoted escaped S-expression literal.
func xaIrSexpEsc(s any) any {
	return xaIrSexpEscLoop(s, 0, 0, alLen(s), nil)
}

// Format a single IR instruction argument (number, string, bool, or symbol) as S-expression text.
func xaIrSexpArg(v any) any {
	if numberp(v) {
		return alStr(v)
	} else if stringp(v) {
		return xaIrSexpEsc(v)
	} else if (v == nil) {
		return "nil"
	} else if alEq(v, true) {
		return "t"
	} else if symbolp(v) {
		return alStr(v)
	} else {
		return xaIrSexpEsc(alStr(v))
	}
}

// Format remaining operands of an instruction with 4+ arguments into an S-expression line.
func xaIrSexpArgsLoop(args any, acc any) any {
	if (args == nil) {
		return xaJoinRev(alCons(")\n", acc))
	} else {
		return xaIrSexpArgsLoop(alTail(args), alCons(xaIrSexpArg(alHead(args)), alCons(" ", acc)))
	}
}

// Format one IR instruction tuple as a single-line S-expression (summarizing opcode 48 ASCII blobs by byte length).
func xaIrSexpInst(ins any) any {
	op := alHead(ins)
	if (op == 48) {
		arg := nth(1, ins)
		n := func() any {
			if stringp(arg) {
				return alLen(arg)
			} else if numberp(arg) {
				return arg
			} else {
				return 0
			}
		}()
		return xaCat3("(48 ", alStr(n), ")\n")
	} else {
		args := alTail(ins)
		if (args == nil) {
			return xaCat3("(", alStr(op), ")\n")
		} else {
			a0 := xaIrSexpArg(alHead(args))
			r1 := alTail(args)
			if (r1 == nil) {
				return xaCat5("(", alStr(op), " ", a0, ")\n")
			} else {
				a1 := xaIrSexpArg(alHead(r1))
				r2 := alTail(r1)
				if (r2 == nil) {
					return xaCat4(xaCat4("(", alStr(op), " ", a0), " ", a1, ")\n")
				} else {
					a2 := xaIrSexpArg(alHead(r2))
					r3 := alTail(r2)
					if (r3 == nil) {
						return xaCat4(xaCat4("(", alStr(op), " ", a0), xaCat3(" ", a1, " "), a2, ")\n")
					} else {
						return xaIrSexpArgsLoop(args, alCons(alStr(op), alCons("(", nil)))
					}
				}
			}
		}
	}
}

// Serialize a list of IR instructions into an S-expression list body.
func xaIrSexpListLoop(insts any, acc any) any {
	if (insts == nil) {
		return xaJoinRev(alCons(")", acc))
	} else {
		return xaIrSexpListLoop(alTail(insts), alCons(xaIrSexpInst(alHead(insts)), acc))
	}
}

// Serialize an IR instruction sequence as a parenthesized S-expression list.
func xaIrSexpList(insts any) any {
	if (insts == nil) {
		return "()"
	} else {
		return xaIrSexpListLoop(insts, alCons("(\n", nil))
	}
}

// Assemble a raw code-IR instruction list directly into a minimal packed ELF64 binary (used by encoder/oracle tests).
func xaAssembleRawIrElf(codeinsts any) any {
	return xaEmitElfPacked(codeinsts, nil, 0)
}

// Emit GNU assembler (`.s`) text for a raw code-IR instruction list to `out-path`.
// !caps: !fs-rw
func xaEmitRawIrGasTo(codeinsts any, outPath any) any {
	txt := xaEmitGas(codeinsts, nil, 0)
	_ = writeFile(outPath, txt)
	return "OK"
}

// Return the byte length represented by one encoded assembler chunk (string, negative zero-fill, or packed word).
func xaEncChunkLen(ch any) any {
	if stringp(ch) {
		return alLen(ch)
	} else if (ch < 0) {
		return (0 - ch)
	} else {
		return alShr(ch, 56)
	}
}

// Sum the encoded byte lengths of all chunks produced for a single IR instruction.
func xaEncChunksLen(chs any, acc any) any {
	if (chs == nil) {
		return acc
	} else {
		return xaEncChunksLen(alTail(chs), (acc + xaEncChunkLen(alHead(chs))))
	}
}

// Verify every instruction's `xa-inst-size` prediction matches its actual `xa-enc-inst-raw` byte length and final `codeend`.
func xaCheckEncSizesLoop(insts any, pos any, codeend any, tbl any, idx any) any {
	if (insts == nil) {
		if (!(alEqual(pos, codeend))) {
			panic(xaCat4("enc-size total mismatch: pos=", alStr(pos), " codeend=", alStr(codeend)))
		} else {
			return alCat("OK:", alStr(idx))
		}
	} else {
		ins := alHead(insts)
		sz := xaInstSize(ins, pos)
		va := (4194304 + pos)
		chs := xaEncInstRaw(ins, va, tbl, nil)
		actual := xaEncChunksLen(chs, 0)
		if (!(alEqual(actual, sz))) {
			panic(xaCat5(
	xaCat4("enc-size mismatch at idx=", alStr(idx), " op=", alStr(alHead(ins))),
	" expected=",
	alStr(sz),
	" actual=",
	alStr(actual),
))
		} else {
			return xaCheckEncSizesLoop(alTail(insts), (pos + sz), codeend, tbl, (idx + 1))
		}
	}
}

// Self-check that relaxation size predictions match exact emitted machine-code sizes for an IR sequence.
func xaCheckEncSizes(codeinsts any) any {
	ninsts := xaNormInsts(codeinsts)
	rel := xaRelaxCodeChunk(ninsts, 176, 4194304, nil)
	codeend := alHead(rel)
	tbl1 := nth(1, rel)
	rcode := nth(2, rel)
	return xaCheckEncSizesLoop(rcode, 176, codeend, tbl1, 0)
}

// Check whether an S-expression form is a `(defmacro ...)` definition.
func xaUmacFormIsDefmacroP(f any) any {
	return (pairp(f) && symbolp(alHead(f)) && alEqual(stringDowncase(alStr(alHead(f))), "defmacro"))
}

// Iteratively scan top-level forms and nested `(module ...)` blocks to detect any `defmacro` definition.
func xaUmacHasDefmacroLoop(stk any) any {
	if (pairp(stk) == nil) {
		return nil
	} else {
		f := alHead(stk)
		rem := alTail(stk)
		if alTruthy(xaUmacFormIsDefmacroP(f)) {
			return true
		} else if (pairp(f) &&
			symbolp(alHead(f)) &&
			alEqual(stringDowncase(alStr(alHead(f))), "module") &&
			pairp(alTail(f)) &&
			pairp(alTail(alTail(f)))) {
			return xaUmacHasDefmacroLoop(xaModPushAny(alTail(alTail(f)), rem))
		} else {
			return xaUmacHasDefmacroLoop(rem)
		}
	}
}

// Fast check determining whether a program contains any user `defmacro` requiring native sandbox expansion.
func xaUmacHasDefmacroP(forms any) any {
	return xaUmacHasDefmacroLoop(forms)
}

// Push all elements of a vector literal onto a symbol-scanning worklist.
func xaUmacPushVec(v any, i any, n any, stk any) any {
	if (i >= n) {
		return stk
	} else {
		return xaUmacPushVec(v, (i + 1), n, alCons(alAt(v, i), stk))
	}
}

// Check whether a symbol name begins with the expander's reserved `__xam_` prefix.
func xaUmacXamPfxP(s any) any {
	return ((alLen(s) >= 6) &&
		(alAt(s, 0) == 95) &&
		(alAt(s, 1) == 95) &&
		alEqual(alSub(stringDowncase(s), 0, 6), "__xam_"))
}

// Verify the digit-and-underscore suffix of a compiler-generated `__xam_p<digits>_<name>` hygienic macro parameter.
func xaUmacXamPreDigitsP(low any, i any, n any) any {
	if (i >= n) {
		return nil
	} else {
		c := alAt(low, i)
		if alEqual(c, 95) {
			return ((i > 7) && ((i + 1) < n))
		} else if ((c >= 48) && (c <= 57)) {
			return xaUmacXamPreDigitsP(low, (i + 1), n)
		} else {
			return nil
		}
	}
}

// Recognize a valid compiler-synthesized `__xam_p<N>_<name>` pre-pass hygienic symbol.
func xaUmacXamPreP(s any) any {
	low := stringDowncase(s)
	n := alLen(low)
	return alAnd(
		(n >= 10),
		func() any {
			return alAnd(
				alEqual(alSub(low, 0, 7), "__xam_p"),
				func() any {
					return xaUmacXamPreDigitsP(low, 7, n)
				},
			)
		},
	)
}

// Check whether a symbol violates the reserved `__xam_` namespace (optionally allowing `__xam_p*` placeholders).
func xaUmacXamBadP(s any, allowPre any) any {
	return alAnd(xaUmacXamPfxP(s), func() any { return ((allowPre == nil) || (xaUmacXamPreP(s) == nil)) })
}

// Walk user code (lists and vectors) rejecting any forbidden `__xam_*` symbol.
func xaUmacChkNoXamIn(stk any, allowPre any) any {
	if (stk == nil) {
		return true
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if symbolp(e) {
			if alTruthy(xaUmacXamBadP(alStr(e), allowPre)) {
				panic(alCat("Forbidden internal macro symbol in user code: ", alStr(e)))
			} else {
				return xaUmacChkNoXamIn(rem, allowPre)
			}
		} else if pairp(e) {
			return xaUmacChkNoXamIn(alCons(alHead(e), alCons(alTail(e), rem)), allowPre)
		} else if vecp(e) {
			return xaUmacChkNoXamIn(xaUmacPushVec(e, 0, alLen(e), rem), allowPre)
		} else {
			return xaUmacChkNoXamIn(rem, allowPre)
		}
	}
}

// Walk user code rejecting any `__xam_p*` placeholder symbol before hygienic rewriting.
func xaUmacChkNoXamPreOnly(stk any) any {
	if (stk == nil) {
		return true
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if symbolp(e) {
			if alTruthy(xaUmacXamPreP(alStr(e))) {
				panic(alCat("Forbidden internal macro symbol in user code: ", alStr(e)))
			} else {
				return xaUmacChkNoXamPreOnly(rem)
			}
		} else if pairp(e) {
			return xaUmacChkNoXamPreOnly(alCons(alHead(e), alCons(alTail(e), rem)))
		} else if vecp(e) {
			return xaUmacChkNoXamPreOnly(xaUmacPushVec(e, 0, alLen(e), rem))
		} else {
			return xaUmacChkNoXamPreOnly(rem)
		}
	}
}

// Recognize a capability annotation symbol starting with `!` (such as `!fs` or `!net`).
func xaUmacCapAtomP(x any) any {
	return (symbolp(x) && (alLen(alStr(x)) > 1) && alEqual(alAt(alStr(x), 0), 33))
}

// Recognize a single `!cap` symbol or parenthesized `(!cap ...)` capability list on a function header.
func xaUmacCapSpecP(x any) any {
	return alOr(
		xaUmacCapAtomP(x),
		func() any {
			return alAnd(pairp(x), func() any { return xaUmacCapAtomP(alHead(x)) })
		},
	)
}

// Predicate identifying core special forms, keywords, and internal prefixes that a user `defmacro` is forbidden to redefine.
func xaUmacReservedP(hn any) any {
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
		alEqual(hn, "trait") ||
		alEqual(hn, "impl") ||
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

// Parse and validate a `defmacro` parameter list (fixed params plus optional dotted or `&rest` tail), rejecting duplicates/reserved names.
func xaUmacParseParamsLoop(ps any, seen any, fixed any, mname any) any {
	if (ps == nil) {
		return alCons(reverse(fixed), nil)
	} else if symbolp(ps) {
		pn := stringDowncase(alStr(ps))
		if (alEqual(pn, "nil") ||
			alEqual(pn, "t") ||
			alEqual(pn, "&rest") ||
			alTruthy(xaUmacXamPfxP(pn)) ||
			alTruthy(xaChkBadBindP(pn, nil))) {
			panic(alCat("Invalid defmacro rest parameter in ", mname))
		} else if (!(xaAvlGet(pn, seen) == nil)) {
			panic(alCat("Duplicate defmacro parameter ", alCat(pn, alCat(" in ", mname))))
		} else {
			return alCons(reverse(fixed), ps)
		}
	} else if pairp(ps) {
		p := alHead(ps)
		tl := alTail(ps)
		if ((symbolp(p) == nil) || (p == nil) || alEq(p, true)) {
			panic(alCat("Invalid defmacro parameter in ", mname))
		} else {
			pn := stringDowncase(alStr(p))
			if alEqual(pn, "&rest") {
				if ((pairp(tl) == nil) ||
					(!(alTail(tl) == nil)) ||
					(symbolp(alHead(tl)) == nil) ||
					(alHead(tl) == nil) ||
					alEq(alHead(tl), true)) {
					panic(alCat("Malformed &rest parameter in defmacro ", mname))
				} else {
					rn := stringDowncase(alStr(alHead(tl)))
					if (alEqual(rn, "&rest") || alTruthy(xaUmacXamPfxP(rn)) || alTruthy(xaChkBadBindP(rn, nil))) {
						panic(alCat("Invalid &rest parameter name in defmacro ", mname))
					} else if (!(xaAvlGet(rn, seen) == nil)) {
						panic(alCat("Duplicate defmacro parameter ", alCat(rn, alCat(" in ", mname))))
					} else {
						return alCons(reverse(fixed), alHead(tl))
					}
				}
			} else if (alTruthy(xaUmacXamPfxP(pn)) || alTruthy(xaChkBadBindP(pn, nil))) {
				panic(alCat("Invalid defmacro parameter ", alCat(pn, alCat(" in ", mname))))
			} else if (!(xaAvlGet(pn, seen) == nil)) {
				panic(alCat("Duplicate defmacro parameter ", alCat(pn, alCat(" in ", mname))))
			} else {
				return xaUmacParseParamsLoop(tl, xaAvlPut(pn, true, seen), alCons(p, fixed), mname)
			}
		}
	} else {
		panic(alCat("Malformed parameter list in defmacro ", mname))
	}
}

// Detect an auto-gensym symbol ending with `#` (e.g., `tmp#`) inside a macro quasiquote and return its stem.
func xaUmacGsPrefix(s any) any {
	if (symbolp(s) == nil) {
		return nil
	} else {
		st := alStr(s)
		n := alLen(st)
		if ((n >= 2) && alEqual(alAt(st, (n - 1)), 35)) {
			return alSub(st, 0, (n - 1))
		} else {
			return nil
		}
	}
}

// Element-by-element auto-gensym/unquote rewriter for `__xa_vec_lit` inside quasiquote templates.
func xaUmacRwGsVec(xs any, depth any, kstk any) any {
	if (pairp(xs) == nil) {
		return xaUmacRwGsCont(xs, kstk)
	} else {
		return xaUmacRwGsEval(alHead(xs), true, depth, alCons([]any{4, alTail(xs), depth}, kstk))
	}
}

// CPS-style rewriter lowering `foo#` auto-gensyms in quasiquotes to `,(__xam_mg __xam_mid 'foo')` and wrapping splices in `__xam_spl`.
func xaUmacRwGsEval(expr any, qqmode any, depth any, kstk any) any {
	if (pairp(expr) == nil) {
		if (alTruthy(qqmode) && alEqual(depth, 0)) {
			pfx := xaUmacGsPrefix(expr)
			if (pfx == nil) {
				return xaUmacRwGsCont(expr, kstk)
			} else {
				return xaUmacRwGsCont([]any{alSym("unquote"), []any{alSym("__xam_mg"), alSym("__xam_mid"), pfx}}, kstk)
			}
		} else {
			return xaUmacRwGsCont(expr, kstk)
		}
	} else if alTruthy(qqmode) {
		hd := alHead(expr)
		tl := alTail(expr)
		if (symbolp(hd) && alEqual(stringDowncase(alStr(hd)), "__xa_vec_lit")) {
			return xaUmacRwGsVec(tl, depth, alCons([]any{1, hd}, kstk))
		} else if (symbolp(hd) &&
			(alEqual(stringDowncase(alStr(hd)), "unquote") ||
				alEqual(stringDowncase(alStr(hd)), "unquote-splicing")) &&
			pairp(tl) &&
			(alTail(tl) == nil)) {
			if alEqual(depth, 0) {
				return xaUmacRwGsEval(
					alHead(tl),
					nil,
					0,
					alCons([]any{
						func() any { if alEqual(stringDowncase(alStr(hd)), "unquote-splicing") { return 3 }; return 2 }(),
						hd,
					}, kstk),
				)
			} else {
				return xaUmacRwGsEval(alHead(tl), true, (depth - 1), alCons([]any{2, hd}, kstk))
			}
		} else if (symbolp(hd) &&
			alEqual(stringDowncase(alStr(hd)), "quasiquote") &&
			pairp(tl) &&
			(alTail(tl) == nil)) {
			return xaUmacRwGsEval(alHead(tl), true, (depth + 1), alCons([]any{2, hd}, kstk))
		} else {
			return xaUmacRwGsEval(hd, true, depth, alCons([]any{0, tl, true, depth}, kstk))
		}
	} else {
		hd := alHead(expr)
		tl := alTail(expr)
		if (symbolp(hd) &&
			(alEqual(stringDowncase(alStr(hd)), "quote") ||
				alEqual(stringDowncase(alStr(hd)), "__xa_vec_lit"))) {
			return xaUmacRwGsCont(expr, kstk)
		} else if (symbolp(hd) &&
			alEqual(stringDowncase(alStr(hd)), "quasiquote") &&
			pairp(tl) &&
			(alTail(tl) == nil)) {
			return xaUmacRwGsEval(alHead(tl), true, 0, alCons([]any{2, hd}, kstk))
		} else {
			return xaUmacRwGsEval(hd, nil, 0, alCons([]any{0, tl, nil, 0}, kstk))
		}
	}
}

// Continuation dispatcher for the CPS auto-gensym/unquote-splicing macro body rewriter.
func xaUmacRwGsCont(val any, kstk any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		kind := alHead(fr)
		if alEqual(kind, 0) {
			return xaUmacRwGsEval(nth(1, fr), nth(2, fr), nth(3, fr), alCons([]any{1, val}, rem))
		} else if alEqual(kind, 1) {
			return xaUmacRwGsCont(alCons(nth(1, fr), val), rem)
		} else if alEqual(kind, 3) {
			return xaUmacRwGsCont([]any{nth(1, fr), []any{alSym("__xam_spl"), val}}, rem)
		} else if alEqual(kind, 4) {
			return xaUmacRwGsVec(nth(1, fr), nth(2, fr), alCons([]any{1, val}, rem))
		} else {
			return xaUmacRwGsCont([]any{nth(1, fr), val}, rem)
		}
	}
}

// Parse the numeric expansion id out of a `__mg_<id>_<pfx>` gensym symbol name (returning `-1` on mismatch).
func xaUmacParseMgIdLoop(s any, i any, n any, acc any) any {
	if (i >= n) {
		return -1
	} else {
		c := alAt(s, i)
		if alEqual(c, 95) {
			if (i > 5) {
				return acc
			} else {
				return -1
			}
		} else if ((c >= 48) && (c <= 57)) {
			return xaUmacParseMgIdLoop(s, (i + 1), n, ((acc * 10) + (c - 48)))
		} else {
			return -1
		}
	}
}

// Find the highest numeric `__mg_<id>_*` gensym id already present in user source so fresh gensyms never collide.
func xaUmacMaxMgLoop(stk any, best any) any {
	if (stk == nil) {
		return best
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if symbolp(x) {
			raw := alStr(x)
			n := alLen(raw)
			if ((n > 6) && (alAt(raw, 0) == 95) && (alAt(raw, 1) == 95)) {
				s := stringDowncase(raw)
				if alEqual(alSub(s, 0, 5), "__mg_") {
					v := xaUmacParseMgIdLoop(s, 5, n, 0)
					return xaUmacMaxMgLoop(rem, func() any { if (v > best) { return v }; return best }())
				} else {
					return xaUmacMaxMgLoop(rem, best)
				}
			} else {
				return xaUmacMaxMgLoop(rem, best)
			}
		} else if pairp(x) {
			return xaUmacMaxMgLoop(alCons(alHead(x), alCons(alTail(x), rem)), best)
		} else if vecp(x) {
			return xaUmacMaxMgLoop(xaUmacPushVec(x, 0, alLen(x), rem), best)
		} else {
			return xaUmacMaxMgLoop(rem, best)
		}
	}
}

// Collect unique `__mg_<id>_*` symbol names across an AST so cross-wave/batch hygiene checks detect derived collisions.
func xaUmacMgUniqLoop(stk any, seen any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if symbolp(x) {
			raw := alStr(x)
			n := alLen(raw)
			if ((n > 6) && (alAt(raw, 0) == 95) && (alAt(raw, 1) == 95)) {
				s := stringDowncase(raw)
				v := func() any { if alEqual(alSub(s, 0, 5), "__mg_") { return xaUmacParseMgIdLoop(s, 5, n, 0) }; return -1 }()
				if ((v >= 0) && (xaSbHasP(s, seen) == nil)) {
					return xaUmacMgUniqLoop(rem, xaAvlPut(s, true, seen), alCons(s, acc))
				} else {
					return xaUmacMgUniqLoop(rem, seen, acc)
				}
			} else {
				return xaUmacMgUniqLoop(rem, seen, acc)
			}
		} else if pairp(x) {
			return xaUmacMgUniqLoop(alCons(alHead(x), alCons(alTail(x), rem)), seen, acc)
		} else if vecp(x) {
			return xaUmacMgUniqLoop(xaUmacPushVec(x, 0, alLen(x), rem), seen, acc)
		} else {
			return xaUmacMgUniqLoop(rem, seen, acc)
		}
	}
}

// Insert a list of string keys into an AVL set for deduplicating gensym seed lists across batches.
func xaUmacListToAvl(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaUmacListToAvl(alTail(xs), xaAvlPut(alHead(xs), true, acc))
	}
}

// Collect all literal `__mg_<id>_*` symbol names embedded inside a `defmacro` body so hygiene checks allow them.
func xaUmacMgIdsLoop(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if symbolp(x) {
			raw := alStr(x)
			n := alLen(raw)
			if ((n > 6) && (alAt(raw, 0) == 95) && (alAt(raw, 1) == 95)) {
				s := stringDowncase(raw)
				v := func() any { if alEqual(alSub(s, 0, 5), "__mg_") { return xaUmacParseMgIdLoop(s, 5, n, 0) }; return -1 }()
				return xaUmacMgIdsLoop(rem, func() any { if (v >= 0) { return alCons(s, acc) }; return acc }())
			} else {
				return xaUmacMgIdsLoop(rem, acc)
			}
		} else if pairp(x) {
			return xaUmacMgIdsLoop(alCons(alHead(x), alCons(alTail(x), rem)), acc)
		} else if vecp(x) {
			return xaUmacMgIdsLoop(xaUmacPushVec(x, 0, alLen(x), rem), acc)
		} else {
			return xaUmacMgIdsLoop(rem, acc)
		}
	}
}

// Index generated `<struct>-<field>` and `<struct>-with-<field>` helper names back to their defining `struct` form (a
// dotted field list stops the walk; `xa-mac-validate-fields` reports it after expansion).
func xaUmacAddStructOps(sname any, fields any, f any, hmap any) any {
	if (!pairp(fields)) {
		return hmap
	} else {
		fl := alHead(fields)
		fn := stringDowncase(alStr(func() any { if pairp(fl) { return alHead(fl) }; return fl }()))
		__th_1 := hmap
		__th_2 := xaAvlPut(alCat(sname, alCat("-", fn)), f, __th_1)
		__th_3 := xaAvlPut(alCat(sname, alCat("-with-", fn)), f, __th_2)
		return xaUmacAddStructOps(sname, alTail(fields), f, __th_3)
	}
}

// Index generated ADT constructor variant names back to their defining `data` form.
func xaUmacAddDataOps(vars any, f any, hmap any) any {
	if (vars == nil) {
		return hmap
	} else {
		v := alHead(vars)
		vn := stringDowncase(alStr(func() any { if pairp(v) { return alHead(v) }; return v }()))
		h1 := xaAvlPut(vn, f, hmap)
		return xaUmacAddDataOps(alTail(vars), f, h1)
	}
}

// Index pure top-level `def`/`struct`/`data` definitions into value and type maps so macro waves pull only needed helpers.
func xaUmacIndexHelpersIn(forms any, vmap any, tmap any, allowPre any) any {
	if (forms == nil) {
		return alCons(vmap, tmap)
	} else {
		f := alHead(forms)
		if (pairp(f) && alTruthy(xaProperListP(f)) && symbolp(alHead(f)) && pairp(alTail(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if ((alEqual(hn, "def") ||
					alEqual(hn, "defun") ||
					alEqual(hn, "def-") ||
					alEqual(hn, "defun-local")) &&
				(xaListLen(f) >= 4) &&
				(!(xaDefHdrName(nth(1, f)) == nil))) {
				sig := xaSplitDefunSig(alTail(alTail(alTail(f))))
				nm := stringDowncase(alStr(xaDefHdrName(nth(1, f))))
				if (alTruthy(nth(2, sig)) || alTruthy(xaUmacXamBadP(nm, allowPre))) {
					return xaUmacIndexHelpersIn(alTail(forms), vmap, tmap, allowPre)
				} else {
					return xaUmacIndexHelpersIn(alTail(forms), xaAvlPut(nm, f, vmap), tmap, allowPre)
				}
			} else if (alEqual(hn, "type") &&
				alEqual(xaListLen(f), 3) &&
				(symbolp(nth(1, f)) || (pairp(nth(1, f)) && symbolp(alHead(nth(1, f)))))) {
				hinfo := xaParseTypeHdr(nth(1, f), "Type error")
				tn := nth(0, hinfo)
				if alTruthy(xaUmacXamBadP(tn, allowPre)) {
					return xaUmacIndexHelpersIn(alTail(forms), vmap, tmap, allowPre)
				} else {
					return xaUmacIndexHelpersIn(alTail(forms), vmap, xaAvlPut(tn, f, tmap), allowPre)
				}
			} else if ((alEqual(hn, "struct") || alEqual(hn, "defstruct")) &&
				(symbolp(nth(1, f)) || (pairp(nth(1, f)) && symbolp(alHead(nth(1, f)))))) {
				hinfo := xaParseTypeHdr(nth(1, f), "Struct error")
				sn := nth(0, hinfo)
				if alTruthy(xaUmacXamBadP(sn, allowPre)) {
					return xaUmacIndexHelpersIn(alTail(forms), vmap, tmap, allowPre)
				} else {
					tpset := xaStrListToAvl(nth(2, hinfo), nil)
					fields := xaMacStructFieldsInWith(f, nil, tpset)
					v1 := xaAvlPut(alCat("make-", sn), f, xaAvlPut(alCat(sn, "-p"), f, vmap))
					v2 := xaUmacAddStructOps(sn, fields, f, v1)
					t1 := xaAvlPut(sn, f, tmap)
					return xaUmacIndexHelpersIn(alTail(forms), v2, t1, allowPre)
				}
			} else if (alEqual(hn, "data") &&
				(xaListLen(f) >= 3) &&
				(symbolp(nth(1, f)) || (pairp(nth(1, f)) && symbolp(alHead(nth(1, f)))))) {
				hinfo := xaParseTypeHdr(nth(1, f), "Data error")
				tn := nth(0, hinfo)
				if alTruthy(xaUmacXamBadP(tn, allowPre)) {
					return xaUmacIndexHelpersIn(alTail(forms), vmap, tmap, allowPre)
				} else {
					v1 := xaAvlPut(alCat(tn, "-p"), f, vmap)
					v2 := xaUmacAddDataOps(alTail(alTail(f)), f, v1)
					t1 := xaAvlPut(tn, f, tmap)
					return xaUmacIndexHelpersIn(alTail(forms), v2, t1, allowPre)
				}
			} else {
				return xaUmacIndexHelpersIn(alTail(forms), vmap, tmap, allowPre)
			}
		} else {
			return xaUmacIndexHelpersIn(alTail(forms), vmap, tmap, allowPre)
		}
	}
}

// Add one parameter or binding symbol (ignoring `&rest`) into a lexical-shadowing AVL set for macro dependency analysis.
func xaUmacBindOneAvl(p any, lex any) any {
	s := func() any { if pairp(p) { return alHead(p) }; return p }()
	if (symbolp(s) && (!(s == nil))) {
		sn := stringDowncase(alStr(s))
		if alEqual(sn, "&rest") {
			return lex
		} else {
			return xaAvlPut(sn, true, lex)
		}
	} else {
		return lex
	}
}

// Add all parameters from a proper or dotted parameter list into a lexical-shadowing AVL set.
func xaUmacBindPsAvl(ps any, lex any) any {
	if (ps == nil) {
		return lex
	} else if pairp(ps) {
		return xaUmacBindPsAvl(alTail(ps), xaUmacBindOneAvl(alHead(ps), lex))
	} else {
		return xaUmacBindOneAvl(ps, lex)
	}
}

// Extract pattern-bound variable names (excluding `_`) from `match`/`recv-match` patterns into a shadowing AVL set;
// a nested `else` binds like any name (a bare top-level `else` head is handled by `xa-umac-clause-pat-lex-avl`).
func xaUmacPatLexAvl(stk any, lex any) any {
	if (stk == nil) {
		return lex
	} else {
		p := alHead(stk)
		rem := alTail(stk)
		if ((p == nil) || alEq(p, true) || numberp(p) || stringp(p)) {
			return xaUmacPatLexAvl(rem, lex)
		} else if symbolp(p) {
			sn := stringDowncase(alStr(p))
			if alEqual(sn, "_") {
				return xaUmacPatLexAvl(rem, lex)
			} else {
				return xaUmacPatLexAvl(rem, xaAvlPut(sn, true, lex))
			}
		} else if pairp(p) {
			if (symbolp(alHead(p)) &&
				(alEqual(stringDowncase(alStr(alHead(p))), "quote") ||
					alEqual(stringDowncase(alStr(alHead(p))), "__xa_vec_lit"))) {
				return xaUmacPatLexAvl(rem, lex)
			} else {
				return xaUmacPatLexAvl(xaModPushAny(alTail(p), rem), lex)
			}
		} else {
			return xaUmacPatLexAvl(rem, lex)
		}
	}
}

// Shadowing set of one clause pattern: a bare top-level `else` catch-all binds nothing (matching
// `xa-mac-norm-top-else`); any other pattern contributes every variable it binds, nested `else` included.
func xaUmacClausePatLexAvl(pat any, lex any) any {
	if (symbolp(pat) && (!(pat == nil)) && alEqual(stringDowncase(alStr(pat)), "else")) {
		return lex
	} else {
		return xaUmacPatLexAvl([]any{pat}, lex)
	}
}

// Push a proper or dotted list of expressions paired with a lexical-shadowing set onto the symbol-scanner worklist.
func xaUmacPushLexList(xs any, lex any, stk any) any {
	if (xs == nil) {
		return stk
	} else if pairp(xs) {
		return xaUmacPushLexList(alTail(xs), lex, alCons(alCons(alHead(xs), lex), stk))
	} else {
		return alCons(alCons(xs, lex), stk)
	}
}

// Walk a `quasiquote` template tracking nesting depth and queue only evaluated `unquote`/`unquote-splicing` expressions.
func xaUmacPushQqUnq(stk any, lex any, out any) any {
	if (stk == nil) {
		return out
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		e := alHead(it)
		d := alTail(it)
		if (pairp(e) == nil) {
			return xaUmacPushQqUnq(rem, lex, out)
		} else {
			hd := alHead(e)
			tl := alTail(e)
			if (symbolp(hd) && alEqual(stringDowncase(alStr(hd)), "__xa_vec_lit")) {
				return xaUmacPushQqUnq(xaChkPushQqList(tl, d, rem), lex, out)
			} else if (symbolp(hd) &&
				(alEqual(stringDowncase(alStr(hd)), "unquote") ||
					alEqual(stringDowncase(alStr(hd)), "unquote-splicing")) &&
				pairp(tl) &&
				(alTail(tl) == nil)) {
				if alEqual(d, 0) {
					return xaUmacPushQqUnq(rem, lex, alCons(alCons(alHead(tl), lex), out))
				} else {
					return xaUmacPushQqUnq(alCons(alCons(alHead(tl), (d - 1)), rem), lex, out)
				}
			} else if (symbolp(hd) &&
				alEqual(stringDowncase(alStr(hd)), "quasiquote") &&
				pairp(tl) &&
				(alTail(tl) == nil)) {
				return xaUmacPushQqUnq(alCons(alCons(alHead(tl), (d + 1)), rem), lex, out)
			} else {
				return xaUmacPushQqUnq(alCons(alCons(hd, d), alCons(alCons(tl, d), rem)), lex, out)
			}
		}
	}
}

// Queue `let`/`let*`/`par-let` binding RHSs with appropriate shadowing and return the extended body lexical set.
func xaUmacScanLetBnds(bnds any, lex any, blex any, isSt any, stk any) any {
	if (pairp(bnds) == nil) {
		return alCons(stk, blex)
	} else {
		b := alHead(bnds)
		if (pairp(b) && pairp(alTail(b)) && (alTail(alTail(b)) == nil)) {
			s1 := alCons(alCons(nth(1, b), func() any { if alTruthy(isSt) { return blex }; return lex }()), stk)
			nb := xaUmacBindOneAvl(alHead(b), blex)
			return xaUmacScanLetBnds(alTail(bnds), lex, nb, isSt, s1)
		} else {
			nb := func() any { if pairp(b) { return xaUmacBindOneAvl(alHead(b), blex) }; return xaUmacBindOneAvl(b, blex) }()
			return xaUmacScanLetBnds(alTail(bnds), lex, nb, isSt, stk)
		}
	}
}

// Queue all `case` clause bodies (skipping datum heads) for macro-helper reachability scanning.
func xaUmacScanCaseCls(cls any, lex any, stk any) any {
	if (pairp(cls) == nil) {
		return stk
	} else {
		cl := alHead(cls)
		if pairp(cl) {
			return xaUmacScanCaseCls(alTail(cls), lex, xaUmacPushLexList(alTail(cl), lex, stk))
		} else {
			return xaUmacScanCaseCls(alTail(cls), lex, stk)
		}
	}
}

// Queue non-builtin constructor heads appearing inside `match` patterns so their defining `data`/`struct` forms are pulled in.
func xaUmacPushPatCtors(pstk any, lex any, stk any) any {
	if (pstk == nil) {
		return stk
	} else {
		p := alHead(pstk)
		rem := alTail(pstk)
		if (pairp(p) == nil) {
			return xaUmacPushPatCtors(rem, lex, stk)
		} else {
			hd := alHead(p)
			if (symbolp(hd) == nil) {
				return xaUmacPushPatCtors(rem, lex, stk)
			} else {
				hn := stringDowncase(alStr(hd))
				if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
					return xaUmacPushPatCtors(rem, lex, stk)
				} else if (alEqual(hn, "or") ||
					alEqual(hn, "cons") ||
					alEqual(hn, "list") ||
					alEqual(hn, "vec") ||
					alEqual(hn, "and") ||
					alEqual(hn, "as")) {
					return xaUmacPushPatCtors(xaModPushAny(alTail(p), rem), lex, stk)
				} else {
					return xaUmacPushPatCtors(xaModPushAny(alTail(p), rem), lex, alCons(alCons(hd, lex), stk))
				}
			}
		}
	}
}

// Queue `match`/`recv-match` clause patterns, `:after` timeouts, and bodies with pattern-bound variables shadowed.
func xaUmacScanMatchCls(cls any, isrecv any, lex any, stk any) any {
	if (pairp(cls) == nil) {
		return stk
	} else {
		cl := alHead(cls)
		if (pairp(cl) == nil) {
			return xaUmacScanMatchCls(alTail(cls), isrecv, lex, stk)
		} else {
			pat := alHead(cl)
			crem := alTail(cl)
			if (alTruthy(isrecv) &&
				pairp(pat) &&
				symbolp(alHead(pat)) &&
				alEqual(stringDowncase(alStr(alHead(pat))), ":after") &&
				pairp(alTail(pat))) {
				return xaUmacScanMatchCls(
					alTail(cls),
					isrecv,
					lex,
					alCons(alCons(nth(1, pat), lex), xaUmacPushLexList(crem, lex, stk)),
				)
			} else {
				nlex := xaUmacClausePatLexAvl(pat, lex)
				stk1 := xaUmacPushPatCtors([]any{pat}, lex, xaUmacPushLexList(crem, nlex, stk))
				return xaUmacScanMatchCls(alTail(cls), isrecv, lex, stk1)
			}
		}
	}
}

// Collect free symbols referenced in evaluated positions (respecting quotes, quasiquotes, `let`, `lambda`, `match`) for helper reachability.
func xaUmacScanEvalSyms(stk any, out any) any {
	if (stk == nil) {
		return out
	} else {
		it := alHead(stk)
		rem := alTail(stk)
		e := alHead(it)
		lex := alTail(it)
		if symbolp(e) {
			sn := stringDowncase(alStr(e))
			if (!(xaAvlGet(sn, lex) == nil)) {
				return xaUmacScanEvalSyms(rem, out)
			} else {
				return xaUmacScanEvalSyms(rem, alCons(sn, out))
			}
		} else if (pairp(e) == nil) {
			return xaUmacScanEvalSyms(rem, out)
		} else if (symbolp(alHead(e)) == nil) {
			return xaUmacScanEvalSyms(xaUmacPushLexList(e, lex, rem), out)
		} else {
			hd := alHead(e)
			args := alTail(e)
			hn := stringDowncase(alStr(alHead(e)))
			if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
				return xaUmacScanEvalSyms(rem, out)
			} else if (alEqual(hn, "quasiquote") && pairp(args) && (alTail(args) == nil)) {
				return xaUmacScanEvalSyms(xaUmacPushQqUnq([]any{alCons(alHead(args), 0)}, lex, rem), out)
			} else if ((alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) && pairp(args)) {
				pr := xaUmacScanLetBnds(alHead(args), lex, lex, alEqual(hn, "let*"), rem)
				return xaUmacScanEvalSyms(xaUmacPushLexList(alTail(args), alTail(pr), alHead(pr)), out)
			} else if ((alEqual(hn, "mv-let") || alEqual(hn, "bind")) && pairp(args) && pairp(alTail(args))) {
				nlex := xaUmacBindPsAvl(alHead(args), lex)
				return xaUmacScanEvalSyms(
					alCons(alCons(nth(1, args), lex), xaUmacPushLexList(alTail(alTail(args)), nlex, rem)),
					out,
				)
			} else if (alEqual(hn, "lambda") && pairp(args)) {
				nlex := xaUmacBindPsAvl(alHead(args), lex)
				return xaUmacScanEvalSyms(xaUmacPushLexList(alTail(args), nlex, rem), out)
			} else if (alEqual(hn, "case") && pairp(args)) {
				return xaUmacScanEvalSyms(
					alCons(alCons(alHead(args), lex), xaUmacScanCaseCls(alTail(args), lex, rem)),
					out,
				)
			} else if (alEqual(hn, "match") && pairp(args)) {
				return xaUmacScanEvalSyms(
					alCons(alCons(alHead(args), lex), xaUmacScanMatchCls(alTail(args), nil, lex, rem)),
					out,
				)
			} else if alEqual(hn, "recv-match") {
				return xaUmacScanEvalSyms(xaUmacScanMatchCls(args, true, lex, rem), out)
			} else {
				return xaUmacScanEvalSyms(alCons(alCons(hd, lex), xaUmacPushLexList(args, lex, rem)), out)
			}
		}
	}
}

// Collect all symbols appearing anywhere (including inside quotes/types/vectors) in an AST subtree.
func xaUmacAllSymsLoop(stk any, out any) any {
	if (stk == nil) {
		return out
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if symbolp(e) {
			return xaUmacAllSymsLoop(rem, alCons(stringDowncase(alStr(e)), out))
		} else if pairp(e) {
			return xaUmacAllSymsLoop(alCons(alHead(e), alCons(alTail(e), rem)), out)
		} else if vecp(e) {
			return xaUmacAllSymsLoop(xaUmacPushVec(e, 0, alLen(e), rem), out)
		} else {
			return xaUmacAllSymsLoop(rem, out)
		}
	}
}

// Tag symbol names with `t` (type-namespace lookup) for the macro helper reachability worklist.
func xaUmacTagTypeSyms(syms any, acc any) any {
	if (syms == nil) {
		return acc
	} else {
		return xaUmacTagTypeSyms(alTail(syms), alCons(alCons(true, alHead(syms)), acc))
	}
}

// Tag symbol names with `nil` (value-namespace lookup) for the macro helper reachability worklist.
func xaUmacTagValSyms(syms any, acc any) any {
	if (syms == nil) {
		return acc
	} else {
		return xaUmacTagValSyms(alTail(syms), alCons(alCons(nil, alHead(syms)), acc))
	}
}

// Collect type-namespace symbols referenced in a `struct` definition's field annotations.
func xaUmacStructFieldTypeSyms(fields any, acc any) any {
	if (pairp(fields) == nil) {
		return acc
	} else {
		fl := alHead(fields)
		if (pairp(fl) && pairp(alTail(fl))) {
			return xaUmacStructFieldTypeSyms(
				alTail(fields),
				xaUmacTagTypeSyms(xaUmacAllSymsLoop([]any{nth(1, fl)}, nil), acc),
			)
		} else {
			return xaUmacStructFieldTypeSyms(alTail(fields), acc)
		}
	}
}

// Collect type-namespace symbols referenced in a `data` ADT's variant field annotations.
func xaUmacDataVarTypeSyms(vars any, acc any) any {
	if (pairp(vars) == nil) {
		return acc
	} else {
		v := alHead(vars)
		if (pairp(v) && pairp(alTail(v))) {
			return xaUmacDataVarTypeSyms(alTail(vars), xaUmacStructFieldTypeSyms(alTail(v), acc))
		} else {
			return xaUmacDataVarTypeSyms(alTail(vars), acc)
		}
	}
}

// Collect type-namespace symbols referenced in a function's parameter type annotations.
func xaUmacParamTypeSyms(ps any, acc any) any {
	if (pairp(ps) == nil) {
		return acc
	} else {
		p := alHead(ps)
		if (pairp(p) && pairp(alTail(p))) {
			return xaUmacParamTypeSyms(
				alTail(ps),
				xaUmacTagTypeSyms(xaUmacAllSymsLoop([]any{nth(1, p)}, nil), acc),
			)
		} else {
			return xaUmacParamTypeSyms(alTail(ps), acc)
		}
	}
}

// Queue parameter refinement-predicate expressions so helpers they invoke are pulled into the macro sandbox.
func xaUmacParamRefEvals(ps any, lex any, stk any) any {
	if (pairp(ps) == nil) {
		return stk
	} else {
		p := alHead(ps)
		if (pairp(p) && pairp(alTail(p)) && pairp(alTail(alTail(p)))) {
			return xaUmacParamRefEvals(alTail(ps), lex, alCons(alCons(nth(2, p), lex), stk))
		} else {
			return xaUmacParamRefEvals(alTail(ps), lex, stk)
		}
	}
}

// Check whether a return type annotation carries a refinement predicate.
func xaUmacRetRefP(rt any) any {
	return (!(alTail(xaSplitRetRefinementIn(rt, nil, nil)) == nil))
}

// Collect type-namespace symbols referenced inside a return-type annotation.
func xaUmacRetTypeSyms(rt any, acc any) any {
	return xaUmacTagTypeSyms(xaUmacAllSymsLoop([]any{rt}, nil), acc)
}

// Queue a return-type refinement predicate (with `result` shadowed) for macro helper reachability.
func xaUmacRetRefEvals(rt any, lex any, stk any) any {
	if alTruthy(xaUmacRetRefP(rt)) {
		return alCons(alCons(nth(1, rt), xaAvlPut("result", true, lex)), stk)
	} else {
		return stk
	}
}

// Filter symbols down to ADT constructors so `data` definitions referenced in macro/helper bodies are pulled in.
func xaUmacFilterDataSyms(syms any, vmap any, acc any) any {
	if (syms == nil) {
		return acc
	} else {
		nm := alHead(syms)
		hit := xaAvlGet(nm, vmap)
		if ((!(hit == nil)) &&
			pairp(alTail(hit)) &&
			symbolp(alHead(alTail(hit))) &&
			alEqual(stringDowncase(alStr(alHead(alTail(hit)))), "data")) {
			return xaUmacFilterDataSyms(alTail(syms), vmap, alCons(alCons(nil, nm), acc))
		} else {
			return xaUmacFilterDataSyms(alTail(syms), vmap, acc)
		}
	}
}

// Gather type-annotation, refinement-predicate, and ADT-constructor dependencies of a reachable macro helper form.
func xaUmacHelperExtraSyms(hf any, vmap any) any {
	hhd := stringDowncase(alStr(alHead(hf)))
	if (alEqual(hhd, "struct") || alEqual(hhd, "defstruct")) {
		return xaUmacStructFieldTypeSyms(alTail(alTail(hf)), nil)
	} else if alEqual(hhd, "data") {
		return xaUmacDataVarTypeSyms(alTail(alTail(hf)), nil)
	} else if alEqual(hhd, "type") {
		return xaUmacTagTypeSyms(xaUmacAllSymsLoop([]any{nth(2, hf)}, nil), nil)
	} else if (alEqual(hhd, "def") ||
		alEqual(hhd, "defun") ||
		alEqual(hhd, "def-") ||
		alEqual(hhd, "defun-local")) {
		sig := xaSplitDefunSig(alTail(alTail(alTail(hf))))
		hlex := xaUmacBindPsAvl(nth(2, hf), nil)
		ts1 := xaUmacParamTypeSyms(nth(2, hf), nil)
		ts2 := func() any { if alTruthy(alHead(sig)) { return xaUmacRetTypeSyms(nth(1, sig), ts1) }; return ts1 }()
		rstk0 := xaUmacParamRefEvals(nth(2, hf), hlex, nil)
		rstk := func() any { if alTruthy(alHead(sig)) { return xaUmacRetRefEvals(nth(1, sig), hlex, rstk0) }; return rstk0 }()
		rsyms := xaUmacTagValSyms(xaUmacScanEvalSyms(rstk, nil), ts2)
		hbody := nth(4, sig)
		return xaUmacFilterDataSyms(xaUmacAllSymsLoop([]any{hbody}, nil), vmap, rsyms)
	} else {
		return nil
	}
}

// Transitive reachability closure finding all pure `def`/`struct`/`data` helpers needed by a macro (failing if it depends on an unexpanded macro).
func xaUmacReachLoop(todo any, vmap any, tmap any, allMset any, vseen any, tseen any, formsAcc any) any {
	if (todo == nil) {
		return alCons(true, formsAcc)
	} else {
		it := alHead(todo)
		isTreq := alHead(it)
		nm := alTail(it)
		rem := alTail(todo)
		if alTruthy(isTreq) {
			if (!(xaAvlGet(nm, tseen) == nil)) {
				return xaUmacReachLoop(rem, vmap, tmap, allMset, vseen, tseen, formsAcc)
			} else {
				hit := xaAvlGet(nm, tmap)
				if (hit == nil) {
					return xaUmacReachLoop(rem, vmap, tmap, allMset, vseen, xaAvlPut(nm, true, tseen), formsAcc)
				} else {
					hf := alTail(hit)
					hnm0 := stringDowncase(alStr(func() any { if pairp(nth(1, hf)) { return alHead(nth(1, hf)) }; return nth(1, hf) }()))
					already := (!(xaAvlGet(hnm0, tseen) == nil))
					tseen1 := xaAvlPut(nm, true, xaAvlPut(hnm0, true, tseen))
					facc1 := func() any { if alTruthy(already) { return formsAcc }; return alCons(hf, formsAcc) }()
					hsyms := func() any { if alTruthy(already) { return nil }; return xaUmacHelperExtraSyms(hf, vmap) }()
					return xaUmacReachLoop(xaRevPrepend(hsyms, rem), vmap, tmap, allMset, vseen, tseen1, facc1)
				}
			}
		} else if (!(xaAvlGet(nm, allMset) == nil)) {
			return alCons(nil, nil)
		} else if (!(xaAvlGet(nm, vseen) == nil)) {
			return xaUmacReachLoop(rem, vmap, tmap, allMset, vseen, tseen, formsAcc)
		} else {
			hit := xaAvlGet(nm, vmap)
			if (hit == nil) {
				return xaUmacReachLoop(rem, vmap, tmap, allMset, xaAvlPut(nm, true, vseen), tseen, formsAcc)
			} else {
				hf := alTail(hit)
				hhd := stringDowncase(alStr(alHead(hf)))
				isType := (alEqual(hhd, "struct") ||
					alEqual(hhd, "defstruct") ||
					alEqual(hhd, "data") ||
					alEqual(hhd, "type"))
				hnm0 := stringDowncase(alStr(func() any { if pairp(nth(1, hf)) { return alHead(nth(1, hf)) }; return nth(1, hf) }()))
				vseen1 := func() any { if alTruthy(isType) { return xaAvlPut(nm, true, vseen) }; return xaAvlPut(nm, true, xaAvlPut(hnm0, true, vseen)) }()
				tseen1 := func() any { if alTruthy(isType) { return xaAvlPut(hnm0, true, tseen) }; return tseen }()
				already := func() any { if alTruthy(isType) { return (!(xaAvlGet(hnm0, tseen) == nil)) }; return (!(xaAvlGet(hnm0, vseen) == nil)) }()
				facc1 := func() any { if alTruthy(already) { return formsAcc }; return alCons(hf, formsAcc) }()
				isDef := (alEqual(hhd, "def") ||
					alEqual(hhd, "defun") ||
					alEqual(hhd, "def-") ||
					alEqual(hhd, "defun-local"))
				hbody := func() any { if (alTruthy(isDef) && (already == nil)) { return nth(4, xaSplitDefunSig(alTail(alTail(alTail(hf))))) }; return nil }()
				hlex := func() any { if (alTruthy(isDef) && (already == nil)) { return xaUmacBindPsAvl(nth(2, hf), nil) }; return nil }()
				hsyms0 := func() any { if alTruthy(already) { return nil }; return xaUmacTagValSyms(xaUmacScanEvalSyms(xaUmacPushLexList(hbody, hlex, nil), nil), nil) }()
				hsyms1 := func() any { if (alTruthy(isDef) && (already == nil)) { return xaUmacFilterTypeSyms(xaUmacAllSymsLoop([]any{hbody}, nil), tmap, hsyms0) }; return hsyms0 }()
				hsyms := func() any { if alTruthy(already) { return nil }; return xaRevPrepend(xaUmacHelperExtraSyms(hf, vmap), hsyms1) }()
				return xaUmacReachLoop(xaRevPrepend(hsyms, rem), vmap, tmap, allMset, vseen1, tseen1, facc1)
			}
		}
	}
}

// Deduplicate reachable helper forms across multiple ready macros in the same expansion wave.
func xaUmacMergeHelpers(hfs any, hseen any, acc any) any {
	if (hfs == nil) {
		return alCons(hseen, acc)
	} else {
		hf := alHead(hfs)
		hhd := stringDowncase(alStr(alHead(hf)))
		isType := (alEqual(hhd, "struct") ||
			alEqual(hhd, "defstruct") ||
			alEqual(hhd, "data") ||
			alEqual(hhd, "type"))
		hnm0 := stringDowncase(alStr(func() any { if pairp(nth(1, hf)) { return alHead(nth(1, hf)) }; return nth(1, hf) }()))
		vs := alHead(hseen)
		ts := alTail(hseen)
		if alTruthy(isType) {
			if (!(xaAvlGet(hnm0, ts) == nil)) {
				return xaUmacMergeHelpers(alTail(hfs), hseen, acc)
			} else {
				return xaUmacMergeHelpers(alTail(hfs), alCons(vs, xaAvlPut(hnm0, true, ts)), alCons(hf, acc))
			}
		} else if (!(xaAvlGet(hnm0, vs) == nil)) {
			return xaUmacMergeHelpers(alTail(hfs), hseen, acc)
		} else {
			return xaUmacMergeHelpers(alTail(hfs), alCons(xaAvlPut(hnm0, true, vs), ts), alCons(hf, acc))
		}
	}
}

// Validate and collect all top-level `defmacro` definitions, rejecting reserved names, duplicates, capability annotations, and bad params.
func xaUmacCollectMacros(forms any, mset any, macs any) any {
	if (forms == nil) {
		return alCons(mset, reverse(macs))
	} else {
		f := alHead(forms)
		if alTruthy(xaUmacFormIsDefmacroP(f)) {
			if ((xaProperListP(f) == nil) || (xaListLen(f) < 4) || (symbolp(nth(1, f)) == nil)) {
				panic("Malformed defmacro: expected (defmacro name (params...) body...)")
			} else {
				mnm := stringDowncase(alStr(nth(1, f)))
				body := alTail(alTail(alTail(f)))
				if alTruthy(xaUmacReservedP(mnm)) {
					panic(alCat("Cannot define defmacro with reserved name: ", mnm))
				} else if (!(xaAvlGet(mnm, mset) == nil)) {
					panic(alCat("Duplicate defmacro: ", mnm))
				} else if (pairp(alTail(body)) && alTruthy(xaUmacCapSpecP(alHead(body)))) {
					panic(alCat("defmacro must be pure; capability annotations are not allowed on ", mnm))
				} else {
					_pchk := xaUmacParseParamsLoop(nth(2, f), nil, nil, mnm)
					return xaUmacCollectMacros(alTail(forms), xaAvlPut(mnm, true, mset), alCons(f, macs))
				}
			}
		} else {
			return xaUmacCollectMacros(alTail(forms), mset, macs)
		}
	}
}

// Filter symbol names against `tmap` so type aliases and structs referenced in `defmacro`/helper `let` bindings are pulled into the sandbox.
func xaUmacFilterTypeSyms(syms any, tmap any, acc any) any {
	if (syms == nil) {
		return acc
	} else {
		nm := alHead(syms)
		if (!(xaAvlGet(nm, tmap) == nil)) {
			return xaUmacFilterTypeSyms(alTail(syms), tmap, alCons(alCons(true, nm), acc))
		} else {
			return xaUmacFilterTypeSyms(alTail(syms), tmap, acc)
		}
	}
}

// Partition active macros into those ready to compile now (no dependencies on unexpanded macros) and those deferred to later waves.
func xaUmacSplitReady(macs any, allMset any, vmap any, tmap any, ready any, defer_ any, hseen any, hacc any) any {
	if (macs == nil) {
		return []any{reverse(ready), reverse(defer_), reverse(hacc)}
	} else {
		mf := alHead(macs)
		body := alTail(alTail(alTail(mf)))
		mlex := xaUmacBindPsAvl(nth(2, mf), nil)
		allS := xaUmacAllSymsLoop([]any{body}, nil)
		bsyms0 := xaUmacTagValSyms(xaUmacScanEvalSyms(xaUmacPushLexList(body, mlex, nil), nil), nil)
		bsyms1 := xaUmacFilterDataSyms(allS, vmap, bsyms0)
		bsyms := xaUmacFilterTypeSyms(allS, tmap, bsyms1)
		rr := xaUmacReachLoop(bsyms, vmap, tmap, allMset, nil, nil, nil)
		if (alHead(rr) == nil) {
			return xaUmacSplitReady(alTail(macs), allMset, vmap, tmap, ready, alCons(mf, defer_), hseen, hacc)
		} else {
			mg := xaUmacMergeHelpers(alTail(rr), hseen, hacc)
			return xaUmacSplitReady(
				alTail(macs),
				allMset,
				vmap,
				tmap,
				alCons(mf, ready),
				defer_,
				alHead(mg),
				alTail(mg),
			)
		}
	}
}

// Generate `let` bindings extracting fixed and `&rest` macro arguments from `__xam_args` inside a compiled macro function.
func xaUmacBuildBnds(fixed any, restSym any, idx any, acc any) any {
	if (fixed == nil) {
		return reverse(func() any { if (restSym == nil) { return acc }; return alCons([]any{restSym, []any{alSym("__xam_drop"), idx, alSym("__xam_args")}}, acc) }())
	} else {
		return xaUmacBuildBnds(
			alTail(fixed),
			restSym,
			(idx + 1),
			alCons([]any{alHead(fixed), []any{alSym("nth"), idx, alSym("__xam_args")}}, acc),
		)
	}
}

// Lower one `defmacro` form into a sandbox-runnable `(def __xam_m<idx> (__xam_args __xam_mid) ...)` with arity check and gensym rewrite.
func xaUmacCompileOne(idx any, mf any) any {
	mname := stringDowncase(alStr(nth(1, mf)))
	ps := xaUmacParseParamsLoop(nth(2, mf), nil, nil, mname)
	fixed := alHead(ps)
	restSym := alTail(ps)
	nfix := xaListLen(fixed)
	rawBody := alTail(alTail(alTail(mf)))
	body0 := func() any { if (alTail(rawBody) == nil) { return alHead(rawBody) }; return alCons(alSym("progn"), rawBody) }()
	body1 := xaUmacRwGsEval(body0, nil, 0, nil)
	bnds := xaUmacBuildBnds(fixed, restSym, 0, nil)
	inner := func() any { if (bnds == nil) { return body1 }; return []any{alSym("let"), bnds, body1} }()
	chk := func() any {
		if (restSym == nil) {
			return []any{
				alSym("if"),
				[]any{
					alSym("not"),
					[]any{alSym("fx="), []any{alSym("__xam_len"), alSym("__xam_args"), 0}, nfix},
				},
				[]any{
					alSym("error"),
					alCat("Macro ", alCat(mname, alCat(" expects ", alCat(alStr(nfix), " arg(s)")))),
				},
				inner,
			}
		} else {
			return []any{
				alSym("if"),
				[]any{alSym("fx<"), []any{alSym("__xam_len"), alSym("__xam_args"), 0}, nfix},
				[]any{
					alSym("error"),
					alCat("Macro ", alCat(mname, alCat(" expects at least ", alCat(alStr(nfix), " arg(s)")))),
				},
				inner,
			}
		}
	}()
	fnSym := alSym(alCat("__xam_m", alStr(idx)))
	return []any{alSym("def"), fnSym, []any{alSym("__xam_args"), alSym("__xam_mid")}, chk}
}

// Pack every private module symbol in `privmap` into one `"\n<sym>\t<mod>\n..."` lookup string (O(1) sandbox AST size).
func xaUmacPrivPack(ks any, privmap any, acc any) any {
	if (ks == nil) {
		if (acc == nil) {
			return ""
		} else {
			return xaJoinRev(alCons("\n", acc))
		}
	} else {
		k := alHead(ks)
		vh := xaAvlGet(k, privmap)
		return xaUmacPrivPack(
			alTail(ks),
			privmap,
			func() any { if ((!(vh == nil)) && stringp(alTail(vh))) { return alCons(alTail(vh), alCons("\t", alCons(k, alCons("\n", acc)))) }; return acc }(),
		)
	}
}

// Collect lowercase names of `defmacro` forms appearing before `__xa_xao_unit_sep__` in an XAO prelude-prefixed wave.
func xaXaoBeforeSepMacs(forms any, acc any) any {
	if (forms == nil) {
		return nil
	} else {
		f := alHead(forms)
		if (pairp(f) && alEqual(alHead(f), alSym("__xa_xao_unit_sep__"))) {
			return acc
		} else if (alTruthy(xaUmacFormIsDefmacroP(f)) && pairp(alTail(f)) && symbolp(nth(1, f))) {
			return xaXaoBeforeSepMacs(alTail(forms), xaAvlPut(stringDowncase(alStr(nth(1, f))), true, acc))
		} else {
			return xaXaoBeforeSepMacs(alTail(forms), acc)
		}
	}
}

// Replace the `authcounts` slot of the first `__xa_mod_priv_meta` record in `forms` after ready macros consume their slots.
func xaModUpdatePrivmeta(forms any, authcounts any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			alEqual(stringDowncase(alStr(alHead(f))), "__xa_mod_priv_meta") &&
			pairp(alTail(f)) &&
			pairp(alTail(alTail(f)))) {
			return xaAppendFast(
				reverse(alCons([]any{alSym("__xa_mod_priv_meta"), nth(1, f), authcounts}, acc)),
				alTail(forms),
			)
		} else {
			return xaModUpdatePrivmeta(alTail(forms), authcounts, alCons(f, acc))
		}
	}
}

// Compile a wave of ready macros plus the generated `__xam_is`, `__xam_call`, `__xam_defids`, `__xam_priv_mod`, and
// `__xam_mac_mod` dispatchers, consuming `mac:` authcounts and returning `(compiled-fns . updated-authcounts)`.
func xaUmacCompileReady(ready any, idx any, fnsAcc any, dispAcc any, isAcc any, idsAcc any, privmap any, hasauth any, authcounts any, preMset any, mmodAcc any) any {
	if (ready == nil) {
		isFn := []any{alSym("def"), alSym("__xam_is"), []any{alSym("h")}, alCons(alSym("or"), reverse(isAcc))}
		dispFn := []any{
			alSym("def"),
			alSym("__xam_call"),
			[]any{alSym("h"), alSym("a"), alSym("m")},
			alCons(alSym("cond"), reverse(alCons([]any{true, []any{alSym("error"), []any{alSym("cat"), "Unknown macro: ", alSym("h")}}}, dispAcc))),
		}
		idsFn := []any{
			alSym("def"),
			alSym("__xam_defids"),
			[]any{alSym("h")},
			alCons(alSym("cond"), reverse(alCons([]any{true, nil}, idsAcc))),
		}
		pks := func() any { if (privmap == nil) { return nil }; return xaAvlKeysStk([]any{privmap}, nil) }()
		pstr := func() any { if (pks == nil) { return "" }; return xaUmacPrivPack(pks, privmap, nil) }()
		mstr := func() any { if (mmodAcc == nil) { return "" }; return xaJoinRev(alCons("\n", mmodAcc)) }()
		pmodFn := []any{
			alSym("def"),
			alSym("__xam_priv_mod"),
			[]any{alSym("s")},
			func() any { if alEqual(alLen(pstr), 0) { return nil }; return []any{alSym("__xam_tbl_get"), pstr, alSym("s")} }(),
		}
		mmodFn := []any{
			alSym("def"),
			alSym("__xam_mac_mod"),
			[]any{alSym("h")},
			func() any { if alEqual(alLen(mstr), 0) { return nil }; return []any{alSym("__xam_tbl_get"), mstr, alSym("h")} }(),
		}
		return alCons(xaAppendFast(reverse(fnsAcc), []any{isFn, dispFn, idsFn, pmodFn, mmodFn}), authcounts)
	} else {
		mf := alHead(ready)
		mname := stringDowncase(alStr(nth(1, mf)))
		fnSym := alSym(alCat("__xam_m", alStr(idx)))
		fdef := xaUmacCompileOne(idx, mf)
		dcl := []any{[]any{alSym("equal"), alSym("h"), mname}, []any{fnSym, alSym("a"), alSym("m")}}
		icl := []any{alSym("equal"), alSym("h"), mname}
		mids := xaUmacMgIdsLoop([]any{alTail(alTail(alTail(mf)))}, nil)
		idcl := []any{[]any{alSym("equal"), alSym("h"), mname}, []any{alSym("quote"), mids}}
		isPre := ((!(preMset == nil)) && (!(xaAvlGet(mname, preMset) == nil)))
		isXamp := xaModXamMangledP(mname)
		ownm0 := func() any { if (alTruthy(isPre) || alTruthy(isXamp)) { return nil }; return xaModPrivOfFn(mname) }()
		mkey := func() any { if ((!(ownm0 == nil)) && alTruthy(hasauth)) { return alCat("mac:", mname) }; return nil }()
		mhit := func() any { if (mkey == nil) { return nil }; return xaAvlGet(mkey, authcounts) }()
		_redef := func() any { if ((!(mhit == nil)) && (alTail(mhit) <= 0)) { return func() any { panic(alCat("Module error: identifier cannot contain '/': ", alStr(nth(1, mf)))) }() }; return true }()
		ownm := func() any { if ((!(mhit == nil)) && (alTail(mhit) > 0)) { return ownm0 }; return nil }()
		ac2 := func() any { if (ownm == nil) { return authcounts }; return xaAvlPut(mkey, (alTail(mhit) - 1), authcounts) }()
		nmmod := func() any { if (ownm == nil) { return mmodAcc }; return alCons(ownm, alCons("\t", alCons(mname, alCons("\n", mmodAcc)))) }()
		return xaUmacCompileReady(
			alTail(ready),
			(idx + 1),
			alCons(fdef, fnsAcc),
			alCons(dcl, dispAcc),
			alCons(icl, isAcc),
			alCons(idcl, idsAcc),
			privmap,
			hasauth,
			ac2,
			preMset,
			nmmod,
		)
	}
}

// Return the embedded Stage-0 source string of the sandboxed CPS macro-expansion walker (`__xam_ev`, `__xam_co`, hygiene checks).
func xaUmacWalkerSrc() any {
	return xaJoinRev(
		func() any {
			__th_1 := nil
			__th_2 := alCons("(def __xam_mg (mid pfx) (sym (cat \"__mg_\" (str mid) \"_\" pfx)))\n", __th_1)
			__th_3 := alCons("(def __xam_len (xs acc) (if (null xs) acc (if (pairp xs) (__xam_len (cdr xs) (fx+ acc 1)) -1)))\n", __th_2)
			__th_4 := alCons("(def __xam_spl (x) (if (fx< (__xam_len x 0) 0) (error (cat \"unquote-splicing: expected proper list, got \" (format-sexp x))) x))\n", __th_3)
			__th_5 := alCons("(def __xam_drop (n xs) (if (or (fx<= n 0) (null xs)) xs (__xam_drop (fx- n 1) (cdr xs))))\n", __th_4)
			__th_6 := alCons("(def __xam_push_vec (v i n stk) (if (fx>= i n) stk (__xam_push_vec v (fx+ i 1) n (cons (at v i) stk))))\n", __th_5)
			__th_7 := alCons("(def __xam_mgid_l (s i n acc) (if (fx>= i n) -1 (let ((c (at s i))) (cond ((fx= c 95) (if (fx> i 5) acc -1)) ((and (fx>= c 48) (fx<= c 57)) (__xam_mgid_l s (fx+ i 1) n (+ (* acc 10) (fx- c 48)))) (t -1)))))\n", __th_6)
			__th_8 := alCons("(def __xam_mg_collect (stk am) (if (null stk) am (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (let ((s (string-downcase (str x)))) (if (and (fx>= (len s) 7) (equal (sub s 0 5) \"__mg_\") (>= (__xam_mgid_l s 5 (len s) 0) 0)) (__xam_mg_collect rem (map-put am s t)) (__xam_mg_collect rem am)))) ((pairp x) (__xam_mg_collect (cons (car x) (cons (cdr x) rem)) am)) ((vecp x) (__xam_mg_collect (__xam_push_vec x 0 (len x) rem) am)) (t (__xam_mg_collect rem am))))))\n", __th_7)
			__th_9 := alCons("(def __xam_ids_put (ids am) (if (null ids) am (__xam_ids_put (cdr ids) (map-put am (car ids) t))))\n", __th_8)
			__th_10 := alCons("(def __xam_derived (s am i n) (cond ((fx>= i n) nil) ((let ((c (at s i))) (not (or (and (fx>= c 48) (fx<= c 57)) (and (fx>= c 97) (fx<= c 122)) (and (fx>= c 65) (fx<= c 90))))) (if (map-has am (sub s 0 i)) t (__xam_derived s am (fx+ i 1) n))) (t (__xam_derived s am (fx+ i 1) n))))\n", __th_9)
			__th_11 := alCons("(def __xam_ok_bi (sh) (and (fx> (len sh) 7) (equal (sub sh 0 7) \"__xa_b_\") (let ((bn (sub sh 7 (len sh)))) (and (fx< (string-find bn \"|\" 0) 0) (fx>= (string-find \"|error|xa-try|read-file|mmap-file|write-file|append-file|bytes-write-file|sys-exec|proc-spawn|proc-write|proc-read-line|proc-wait|print|print-err|write-stdout|read-line|cli-args|sys-argv|sys-time-ns|sys-stat|sys-readdir|sys-lstat|sys-readlink|sys-getcwd|sys-mkdir|sys-rename|sys-unlink|make-pid|node-listen|node-connect|unix-listen|unix-accept|unix-connect|unix-read-line|unix-read-line-bounded|unix-write|unix-write-bounded|unix-close|shm-ring-attach|shm-ring-call|shm-ring-close|spawn|self|send|recv|recv-timeout|monitor|pmap|xa-write-elf-raw|xa-jit-call|xa-jit-sandbox|xa-jit-sandbox-stats|xa-jit-sandbox-isolated|\" (cat \"|\" (cat bn \"|\")) 0) 0)))))\n", __th_10)
			__th_12 := alCons("(def __xam_tbl_get (tbl k) (let* ((pat (cat \"\\n\" (cat k \"\\t\"))) (pos (string-find tbl pat 0))) (if (fx< pos 0) nil (let* ((vs (fx+ pos (len pat))) (ve (string-find tbl \"\\n\" vs))) (if (fx< ve 0) nil (sub tbl vs ve))))))\n", __th_11)
			__th_13 := alCons("(def __xam_sym_in_l (stk target) (if (null stk) nil (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (if (equal (string-downcase (str x)) target) t (__xam_sym_in_l rem target))) ((pairp x) (__xam_sym_in_l (cons (car x) (cons (cdr x) rem)) target)) ((vecp x) (__xam_sym_in_l (__xam_push_vec x 0 (len x) rem) target)) (t (__xam_sym_in_l rem target))))))\n", __th_12)
			__th_14 := alCons("(def __xam_chk_out_l (stk args mid am hn gm) (if (null stk) gm (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (let ((s (string-downcase (str x)))) (cond ((or (and (fx>= (len s) 5) (equal (sub s 0 5) \"__xa_\")) (and (fx>= (len s) 6) (equal (sub s 0 6) \"__xam_\"))) (error (cat \"Macro output cannot emit internal symbol \" (str x)))) ((let ((pm (__xam_priv_mod s))) (and (not (null pm)) (not (equal pm (__xam_mac_mod hn))) (null (__xam_sym_in_l (list args) s)))) (let ((pm (__xam_priv_mod s))) (error (cat \"Module error: symbol \" (cat (sub s (fx+ (len pm) 1) (len s)) (cat \" is not exported by module \" pm)))))) ((and (fx>= (len s) 7) (equal (sub s 0 5) \"__mg_\")) (let ((id (__xam_mgid_l s 5 (len s) 0))) (cond ((< id 0) (__xam_chk_out_l rem args mid am hn gm)) ((= id mid) (__xam_chk_out_l rem args mid am hn (map-put gm s mid))) (t (let ((am2 (if (numberp am) (__xam_ids_put (__xam_defids hn) (__xam_mg_collect (list args) (make-map))) am))) (cond ((map-has am2 s) (__xam_chk_out_l rem args mid am2 hn gm)) ((and (__xam_derived s am2 7 (len s)) (let ((ow (map-get gm s))) (or (null ow) (equal ow mid)))) (__xam_chk_out_l rem args mid am2 hn (map-put gm s mid))) (t (error (cat \"Macro output cannot emit reserved gensym symbol \" (str x)))))))))) (t (__xam_chk_out_l rem args mid am hn gm))))) ((pairp x) (if (and (symbolp (car x)) (let ((sh (string-downcase (str (car x))))) (or (equal sh \"__xa_vec_lit\") (__xam_ok_bi sh)))) (__xam_chk_out_l (cons (cdr x) rem) args mid am hn gm) (__xam_chk_out_l (cons (car x) (cons (cdr x) rem)) args mid am hn gm))) ((vecp x) (__xam_chk_out_l (__xam_push_vec x 0 (len x) rem) args mid am hn gm)) ((or (null x) (numberp x) (f64p x) (stringp x)) (__xam_chk_out_l rem args mid am hn gm)) (t (error (cat \"Macro output cannot contain a value with no source syntax: \" (format-sexp x))))))))\n", __th_13)
			__th_15 := alCons("(def __xam_chk_out (ex args mid hn gm) (cons ex (__xam_chk_out_l (list ex) args mid 0 hn gm)))\n", __th_14)
			__th_16 := alCons("(def __xam_has_loop (stk) (if (null stk) nil (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (if (__xam_is (string-downcase (str x))) t (__xam_has_loop rem))) ((pairp x) (__xam_has_loop (cons (car x) (cons (cdr x) rem)))) (t (__xam_has_loop rem))))))\n", __th_15)
			__th_17 := alCons("(def __xam_has_mac (x) (__xam_has_loop (list x)))\n", __th_16)
			__th_18 := alCons("(def __xam_bind_one (p lex) (let ((s (if (pairp p) (car p) p))) (if (and (symbolp s) (not (null s))) (let ((sn (string-downcase (str s)))) (if (equal sn \"&rest\") lex (map-put lex sn t))) lex)))\n", __th_17)
			__th_19 := alCons("(def __xam_bind_ps (ps lex) (if (null ps) lex (if (pairp ps) (__xam_bind_ps (cdr ps) (__xam_bind_one (car ps) lex)) (__xam_bind_one ps lex))))\n", __th_18)
			__th_20 := alCons("(def __xam_push_all (xs stk) (cond ((null xs) stk) ((pairp xs) (__xam_push_all (cdr xs) (cons (car xs) stk))) (t (cons xs stk))))\n", __th_19)
			__th_21 := alCons("(def __xam_pat_lex_l (stk lex) (if (null stk) lex (let ((p (car stk)) (rem (cdr stk))) (cond ((or (null p) (eq p t) (numberp p) (stringp p)) (__xam_pat_lex_l rem lex)) ((symbolp p) (let ((s (string-downcase (str p)))) (if (equal s \"_\") (__xam_pat_lex_l rem lex) (__xam_pat_lex_l rem (map-put lex s t))))) ((pairp p) (let ((hd (car p))) (if (and (symbolp hd) (or (equal (string-downcase (str hd)) \"quote\") (equal (string-downcase (str hd)) \"__xa_vec_lit\"))) (__xam_pat_lex_l rem lex) (__xam_pat_lex_l (__xam_push_all (cdr p) rem) lex)))) (t (__xam_pat_lex_l rem lex))))))\n", __th_20)
			__th_22 := alCons("(def __xam_pat_lex (pat lex) (if (and (symbolp pat) (equal (string-downcase (str pat)) \"else\")) lex (__xam_pat_lex_l (list pat) lex)))\n", __th_21)
			__th_23 := alCons("(def __xam_cap_p (x) (or (and (symbolp x) (fx> (len (str x)) 1) (fx= (at (str x) 0) 33)) (and (pairp x) (symbolp (car x)) (fx> (len (str (car x))) 1) (fx= (at (str (car x)) 0) 33))))\n", __th_22)
			__th_24 := alCons("(def __xam_qq_vec (xs depth lex mid tot kstk) (if (null (pairp xs)) (__xam_co xs mid tot kstk) (__xam_qq_ev (car xs) depth lex mid tot (cons (list 17 (cdr xs) depth lex) kstk))))\n", __th_23)
			__th_25 := alCons("(def __xam_qq_ev (form depth lex mid tot kstk) (if (null (pairp form)) (__xam_co form mid tot kstk) (let ((hd (car form)) (tl (cdr form))) (cond ((and (symbolp hd) (equal (string-downcase (str hd)) \"__xa_vec_lit\")) (__xam_qq_vec tl depth lex mid tot (cons (list 14 hd) kstk))) ((and (symbolp hd) (or (equal (string-downcase (str hd)) \"unquote\") (equal (string-downcase (str hd)) \"unquote-splicing\")) (pairp tl) (null (cdr tl))) (if (fx= depth 0) (__xam_ev (car tl) lex 0 mid tot (cons (list 15 hd) kstk)) (__xam_qq_ev (car tl) (fx- depth 1) lex mid tot (cons (list 15 hd) kstk)))) ((and (symbolp hd) (equal (string-downcase (str hd)) \"quasiquote\") (pairp tl) (null (cdr tl))) (__xam_qq_ev (car tl) (fx+ depth 1) lex mid tot (cons (list 15 hd) kstk))) (t (__xam_qq_ev hd depth lex mid tot (cons (list 13 tl depth lex) kstk)))))))\n", __th_24)
			__th_26 := alCons("(def __xam_ev_list (xs lex mid tot kstk) (if (null xs) (__xam_co nil mid tot kstk) (__xam_ev (car xs) lex 0 mid tot (cons (list 0 nil (cdr xs) lex) kstk))))\n", __th_25)
			__th_27 := alCons("(def __xam_ev_let_step (hd nd td body blex is-st olex mid tot kstk) (if (null td) (__xam_ev_list body blex mid tot (cons (list 1 (list hd (reverse nd))) kstk)) (let ((b0 (car td)) (nlex (if is-st blex olex))) (cond ((and (pairp b0) (fx= (__xam_len b0 0) 2)) (__xam_ev (nth 1 b0) nlex 0 mid tot (cons (list 2 hd nd (cdr td) body (car b0) (__xam_bind_one (car b0) blex) is-st olex) kstk))) ((and (pairp b0) (fx= (__xam_len b0 0) 1)) (__xam_ev_let_step hd (cons b0 nd) (cdr td) body (__xam_bind_one (car b0) blex) is-st olex mid tot kstk)) ((symbolp b0) (__xam_ev_let_step hd (cons b0 nd) (cdr td) body (__xam_bind_one b0 blex) is-st olex mid tot kstk)) (t (__xam_ev_list body blex mid tot (cons (list 1 (list hd (append (reverse nd) td))) kstk)))))))\n", __th_26)
			__th_28 := alCons("(def __xam_ev_let (hd bnds body lex is-star mid tot kstk) (if (or (null bnds) (null (pairp bnds))) (__xam_ev_list body lex mid tot (cons (list 1 (list hd bnds)) kstk)) (__xam_ev_let_step hd nil bnds body lex is-star lex mid tot kstk)))\n", __th_27)
			__th_29 := alCons("(def __xam_ev_cond (cls lex mid tot kstk) (if (null cls) (__xam_co nil mid tot kstk) (let ((cl (car cls))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list cl lex mid tot (cons (list 5 nil (cdr cls) lex) kstk)) (__xam_co cls mid tot kstk)))))\n", __th_28)
			__th_30 := alCons("(def __xam_ev_case (cls lex mid tot kstk) (if (null cls) (__xam_co nil mid tot kstk) (let ((cl (car cls))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list (cdr cl) lex mid tot (cons (list 6 nil (cdr cls) (car cl) lex) kstk)) (__xam_co cls mid tot kstk)))))\n", __th_29)
			__th_31 := alCons("(def __xam_ev_match_cl (cl done rest isrecv lex mid tot kstk) (if (or (null (pairp cl)) (fx< (__xam_len cl 0) 2)) (__xam_co cl mid tot (cons (list 16 done rest isrecv lex) kstk)) (let ((pat (car cl)) (crem (cdr cl))) (cond ((and isrecv (pairp pat) (symbolp (car pat)) (equal (string-downcase (str (car pat))) \":after\") (pairp (cdr pat))) (__xam_ev (nth 1 pat) lex 0 mid tot (cons (list 10 done rest (car pat) crem isrecv lex) kstk))) (t (let ((nlex (__xam_pat_lex pat lex))) (if (and (symbolp (car crem)) (equal (string-downcase (str (car crem))) \":when\") (pairp (cdr crem)) (pairp (cdr (cdr crem)))) (__xam_ev (nth 1 crem) nlex 0 mid tot (cons (list 8 done rest pat (car crem) (cdr (cdr crem)) isrecv lex nlex) kstk)) (__xam_ev_list crem nlex mid tot (cons (list 9 done rest pat nil isrecv lex) kstk)))))))))\n", __th_30)
			__th_32 := alCons("(def __xam_ev_match (cls isrecv lex mid tot kstk) (if (null cls) (__xam_co nil mid tot kstk) (__xam_ev_match_cl (car cls) nil (cdr cls) isrecv lex mid tot kstk)))\n", __th_31)
			__th_33 := alCons("(def __xam_ev_tstep (st done rest lex mid tot kstk) (if (and (pairp st) (fx>= (__xam_len st 0) 1)) (if (symbolp (car st)) (__xam_ev_list (cdr st) lex mid tot (cons (list 12 done rest (car st) t lex) kstk)) (__xam_ev_list st lex mid tot (cons (list 12 done rest nil nil lex) kstk))) (__xam_co st mid tot (cons (list 12 done rest nil nil lex) kstk))))\n", __th_32)
			__th_34 := alCons("(def __xam_ev (expr lex step mid tot kstk) (cond ((null (pairp expr)) (__xam_co expr mid tot kstk)) ((and (fx= step 0) (null (__xam_has_mac expr))) (__xam_co expr mid tot kstk)) ((fx< (__xam_len expr 0) 0) (if (and (symbolp (car expr)) (__xam_is (string-downcase (str (car expr)))) (null (map-has lex (string-downcase (str (car expr)))))) (error (cat \"Malformed macro call: improper argument list in \" (str (car expr)))) (__xam_co expr mid tot kstk))) (t (let ((hd (car expr)) (args (cdr expr))) (if (null (symbolp hd)) (__xam_ev_list expr lex mid tot kstk) (let ((hn (string-downcase (str hd)))) (cond ((or (equal hn \"quote\") (equal hn \"__xa_vec_lit\")) (__xam_co expr mid tot kstk)) ((and (equal hn \"quasiquote\") (pairp args) (null (cdr args))) (__xam_qq_ev (car args) 0 lex mid tot (cons (list 15 hd) kstk))) ((and (__xam_is hn) (null (map-has lex hn))) (cond ((fx>= step 256) (error (cat \"Macro expansion depth limit exceeded in \" hn))) ((fx>= (car tot) 200000) (error \"Macro expansion count limit exceeded\")) (t (let ((cr (__xam_chk_out (__xam_call hn args mid) args mid hn (cdr tot)))) (__xam_ev (car cr) lex (fx+ step 1) (+ mid 1) (cons (fx+ (car tot) 1) (cdr cr)) kstk))))) ((or (equal hn \"let\") (equal hn \"par-let\")) (if (pairp args) (__xam_ev_let hd (car args) (cdr args) lex nil mid tot kstk) (__xam_co expr mid tot kstk))) ((equal hn \"let*\") (if (pairp args) (__xam_ev_let hd (car args) (cdr args) lex t mid tot kstk) (__xam_co expr mid tot kstk))) ((or (equal hn \"bind\") (equal hn \"mv-let\")) (if (and (pairp args) (pairp (cdr args))) (__xam_ev (nth 1 args) lex 0 mid tot (cons (list 3 hd (car args) (cdr (cdr args)) (__xam_bind_ps (car args) lex)) kstk)) (__xam_co expr mid tot kstk))) ((equal hn \"lambda\") (if (pairp args) (let ((aft (cdr args)) (blex (__xam_bind_ps (car args) lex))) (if (and (pairp aft) (symbolp (car aft)) (equal (str (car aft)) \"->\") (pairp (cdr aft))) (__xam_ev_list (cdr (cdr aft)) blex mid tot (cons (list 1 (list hd (car args) (car aft) (nth 1 aft))) kstk)) (__xam_ev_list aft blex mid tot (cons (list 1 (list hd (car args))) kstk)))) (__xam_co expr mid tot kstk))) ((equal hn \"cond\") (__xam_ev_cond args lex mid tot (cons (list 1 (list hd)) kstk))) ((equal hn \"case\") (if (pairp args) (__xam_ev (car args) lex 0 mid tot (cons (list 4 hd (cdr args) lex) kstk)) (__xam_co expr mid tot kstk))) ((equal hn \"match\") (if (pairp args) (__xam_ev (car args) lex 0 mid tot (cons (list 7 hd (cdr args) lex) kstk)) (__xam_co expr mid tot kstk))) ((equal hn \"recv-match\") (__xam_ev_match args t lex mid tot (cons (list 1 (list hd)) kstk))) ((equal hn \"->>\") (if (pairp args) (__xam_ev (car args) lex 0 mid tot (cons (list 11 hd (cdr args) lex) kstk)) (__xam_co expr mid tot kstk))) (t (__xam_ev_list args lex mid tot (cons (list 1 (list hd)) kstk))))))))))\n", __th_33)
			__th_35 := alCons("(def __xam_co (val mid tot kstk) (if (null kstk) (list val mid tot) (let* ((fr (car kstk)) (rem (cdr kstk)) (k (car fr))) (cond ((fx= k 0) (let ((nd (cons val (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev (car td) (nth 3 fr) 0 mid tot (cons (list 0 nd (cdr td) (nth 3 fr)) rem))))) ((fx= k 1) (__xam_co (append (nth 1 fr) val) mid tot rem)) ((fx= k 2) (__xam_ev_let_step (nth 1 fr) (cons (list (nth 5 fr) val) (nth 2 fr)) (nth 3 fr) (nth 4 fr) (nth 6 fr) (nth 7 fr) (nth 8 fr) mid tot rem)) ((fx= k 3) (__xam_ev_list (nth 3 fr) (nth 4 fr) mid tot (cons (list 1 (list (nth 1 fr) (nth 2 fr) val)) rem))) ((fx= k 4) (__xam_ev_case (nth 2 fr) (nth 3 fr) mid tot (cons (list 1 (list (nth 1 fr) val)) rem))) ((fx= k 5) (let ((nd (cons val (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (let ((cl (car td))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list cl (nth 3 fr) mid tot (cons (list 5 nd (cdr td) (nth 3 fr)) rem)) (__xam_co (append (reverse nd) td) mid tot rem)))))) ((fx= k 6) (let ((nd (cons (cons (nth 3 fr) val) (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (let ((cl (car td))) (if (and (pairp cl) (fx>= (__xam_len cl 0) 1)) (__xam_ev_list (cdr cl) (nth 4 fr) mid tot (cons (list 6 nd (cdr td) (car cl) (nth 4 fr)) rem)) (__xam_co (append (reverse nd) td) mid tot rem)))))) ((fx= k 7) (__xam_ev_match (nth 2 fr) nil (nth 3 fr) mid tot (cons (list 1 (list (nth 1 fr) val)) rem))) ((fx= k 8) (__xam_ev_list (nth 5 fr) (nth 8 fr) mid tot (cons (list 9 (nth 1 fr) (nth 2 fr) (nth 3 fr) (list (nth 4 fr) val) (nth 6 fr) (nth 7 fr)) rem))) ((fx= k 9) (let* ((cl (cons (nth 3 fr) (append (nth 4 fr) val))) (nd (cons cl (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev_match_cl (car td) nd (cdr td) (nth 5 fr) (nth 6 fr) mid tot rem)))) ((fx= k 10) (__xam_ev_list (nth 4 fr) (nth 6 fr) mid tot (cons (list 9 (nth 1 fr) (nth 2 fr) (list (nth 3 fr) val) nil (nth 5 fr) (nth 6 fr)) rem))) ((fx= k 11) (let ((td (nth 2 fr))) (if (null td) (__xam_co (list (nth 1 fr) val) mid tot rem) (__xam_ev_tstep (car td) nil (cdr td) (nth 3 fr) mid tot (cons (list 1 (list (nth 1 fr) val)) rem))))) ((fx= k 12) (let* ((st (if (nth 4 fr) (cons (nth 3 fr) val) val)) (nd (cons st (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev_tstep (car td) nd (cdr td) (nth 5 fr) mid tot rem)))) ((fx= k 13) (__xam_qq_ev (nth 1 fr) (nth 2 fr) (nth 3 fr) mid tot (cons (list 14 val) rem))) ((fx= k 14) (__xam_co (cons (nth 1 fr) val) mid tot rem)) ((fx= k 15) (__xam_co (list (nth 1 fr) val) mid tot rem)) ((fx= k 17) (__xam_qq_vec (nth 1 fr) (nth 2 fr) (nth 3 fr) mid tot (cons (list 14 val) rem))) (t (let ((nd (cons val (nth 1 fr))) (td (nth 2 fr))) (if (null td) (__xam_co (reverse nd) mid tot rem) (__xam_ev_match_cl (car td) nd (cdr td) (nth 3 fr) (nth 4 fr) mid tot rem))))))))\n", __th_34)
			__th_36 := alCons("(def __xam_exp_top_mac (f step mid tot) (if (and (pairp f) (symbolp (car f)) (__xam_is (string-downcase (str (car f))))) (cond ((fx< (__xam_len f 0) 0) (error (cat \"Malformed macro call: improper argument list in \" (str (car f))))) ((fx>= step 256) (error (cat \"Macro expansion depth limit exceeded in \" (str (car f))))) ((fx>= (car tot) 200000) (error \"Macro expansion count limit exceeded\")) (t (let ((cr (__xam_chk_out (__xam_call (string-downcase (str (car f))) (cdr f) mid) (cdr f) mid (string-downcase (str (car f))) (cdr tot)))) (__xam_exp_top_mac (car cr) (fx+ step 1) (+ mid 1) (cons (fx+ (car tot) 1) (cdr cr)))))) (list f mid tot)))\n", __th_35)
			__th_37 := alCons("(def __xam_wrap_mtop_onto (own xs acc) (if (null xs) acc (__xam_wrap_mtop_onto own (cdr xs) (cons (list '__xa_mod_top own (car xs)) acc))))\n", __th_36)
			__th_38 := alCons("(def __xam_exp_ps (ps lex mid tot acc) (if (null ps) (list (reverse acc) mid tot) (let ((p (car ps))) (if (and (pairp p) (fx= (__xam_len p 0) 3)) (let ((r (__xam_ev (nth 2 p) lex 0 mid tot nil))) (__xam_exp_ps (cdr ps) lex (nth 1 r) (nth 2 r) (cons (list (car p) (nth 1 p) (car r)) acc))) (__xam_exp_ps (cdr ps) lex mid tot (cons p acc))))))\n", __th_37)
			__th_39 := alCons("(def __xam_has_res_l (stk) (if (null stk) nil (let ((x (car stk)) (rem (cdr stk))) (cond ((symbolp x) (if (equal (string-downcase (str x)) \"result\") t (__xam_has_res_l rem))) ((pairp x) (let ((hd (car x))) (if (and (symbolp hd) (or (equal (string-downcase (str hd)) \"quote\") (equal (string-downcase (str hd)) \"__xa_vec_lit\"))) (__xam_has_res_l rem) (__xam_has_res_l (cons (car x) (cons (cdr x) rem)))))) (t (__xam_has_res_l rem))))))\n", __th_38)
			__th_40 := alCons("(def __xam_pred_head_p (p0) (and (pairp p0) (symbolp (car p0)) (let ((s (string-downcase (str (car p0))))) (or (equal s \"=\") (equal s \"<\") (equal s \">\") (equal s \"<=\") (equal s \">=\") (equal s \"fx=\") (equal s \"fx<\") (equal s \"fx>\") (equal s \"fx<=\") (equal s \"fx>=\") (equal s \"f64=\") (equal s \"f64<\") (equal s \"f64>\") (equal s \"f64<=\") (equal s \"f64>=\") (equal s \"and\") (equal s \"or\") (equal s \"not\") (equal s \"eq\") (equal s \"equal\") (equal s \"null\") (equal s \"pairp\") (equal s \"vecp\") (equal s \"pvecp\") (equal s \"mapp\") (equal s \"numberp\") (equal s \"stringp\") (equal s \"symbolp\") (equal s \"futurep\")))))\n", __th_39)
			__th_41 := alCons("(def __xam_ret_ref_p (rt) (if (and (pairp rt) (fx= (__xam_len rt 0) 2) (pairp (nth 1 rt))) (let ((t0 (car rt)) (p0 (nth 1 rt))) (if (and (symbolp t0) (not (null t0))) (let ((ts (string-downcase (str t0)))) (cond ((or (equal ts \"values\") (equal ts \"fn\") (equal ts \"function\") (equal ts \"struct\") (equal ts \"?\") (equal ts \"tuple\")) nil) ((or (equal ts \"list\") (equal ts \"vec\") (equal ts \"pvec\") (equal ts \"!vec\") (equal ts \"map\") (equal ts \"!map\") (equal ts \"pair\") (equal ts \"future\")) (or (__xam_has_res_l (list p0)) (__xam_pred_head_p p0))) (t t))) t)) nil))\n", __th_40)
			__th_42 := alCons("(def __xam_exp_rest (rest lex mid tot) (cond ((and (pairp rest) (symbolp (car rest)) (equal (str (car rest)) \"->\") (pairp (cdr rest)) (pairp (cdr (cdr rest)))) (let* ((rt (nth 1 rest)) (aft (cdr (cdr rest))) (rt2 (if (__xam_ret_ref_p rt) (let ((r0 (__xam_ev (nth 1 rt) (map-put lex \"result\" t) 0 mid tot nil))) (list (list (car rt) (car r0)) (nth 1 r0) (nth 2 r0))) (list rt mid tot))) (rtv (car rt2)) (m1 (nth 1 rt2)) (t1 (nth 2 rt2))) (if (and (pairp aft) (__xam_cap_p (car aft)) (pairp (cdr aft))) (let ((r1 (__xam_ev_list (cdr aft) lex m1 t1 nil))) (list (cons (car rest) (cons rtv (cons (car aft) (car r1)))) (nth 1 r1) (nth 2 r1))) (let ((r1 (__xam_ev_list aft lex m1 t1 nil))) (list (cons (car rest) (cons rtv (car r1))) (nth 1 r1) (nth 2 r1)))))) ((and (pairp rest) (__xam_cap_p (car rest)) (pairp (cdr rest))) (let ((r1 (__xam_ev_list (cdr rest) lex mid tot nil))) (list (cons (car rest) (car r1)) (nth 1 r1) (nth 2 r1)))) (t (__xam_ev_list rest lex mid tot nil))))\n", __th_41)
			__th_43 := alCons("(def __xam_top_loop (todo mid tot acc) (if (null todo) (list (reverse acc) mid tot) (let ((f (car todo)) (rem (cdr todo))) (if (and (pairp f) (symbolp (car f))) (let ((hn (string-downcase (str (car f))))) (cond ((equal hn \"module\") (error \"Macro expansion cannot emit (module ...) declarations\")) ((equal hn \"import\") (error \"Macro expansion cannot emit (import ...) declarations\")) ((equal hn \"defmacro\") (if (and (pairp (cdr f)) (symbolp (nth 1 f)) (__xam_is (string-downcase (str (nth 1 f))))) (__xam_top_loop rem mid tot acc) (if (and (__xam_has_mac f) (fx>= (__xam_len f 0) 4)) (let* ((lex (__xam_bind_ps (nth 2 f) (make-map))) (r (__xam_ev_list (cdr (cdr (cdr f))) lex mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (cons (cons (car f) (cons (nth 1 f) (cons (nth 2 f) (car r)))) acc))) (__xam_top_loop rem mid tot (cons f acc))))) ((__xam_is hn) (let* ((r (__xam_exp_top_mac f 0 mid tot)) (ef (car r)) (m1 (nth 1 r)) (t1 (nth 2 r))) (if (and (pairp ef) (symbolp (car ef)) (equal (string-downcase (str (car ef))) \"progn\") (fx>= (__xam_len ef 0) 1)) (__xam_top_loop (append (cdr ef) rem) m1 t1 acc) (__xam_top_loop (cons ef rem) m1 t1 acc)))) ((and (equal hn \"progn\") (fx>= (__xam_len f 0) 1)) (__xam_top_loop (append (cdr f) rem) mid tot acc)) ((or (equal hn \"struct\") (equal hn \"defstruct\") (equal hn \"data\") (equal hn \"type\") (equal hn \"trait\") (equal hn \"export\") (equal hn \"extern-c\") (equal hn \"export-c\") (equal hn \"__xa_struct_meta\") (equal hn \"__xa_data_meta\") (equal hn \"__xa_mod_priv_meta\")) (__xam_top_loop rem mid tot (cons f acc))) ((null (__xam_has_mac f)) (__xam_top_loop rem mid tot (cons f acc))) ((and (equal hn \"impl\") (fx>= (__xam_len f 0) 2)) (let* ((r (__xam_top_loop (cdr (cdr f)) mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (cons (cons (car f) (cons (nth 1 f) (car r))) acc)))) ((and (or (equal hn \"def\") (equal hn \"defun\") (equal hn \"def-\") (equal hn \"defun-local\")) (fx>= (__xam_len f 0) 4)) (let* ((ps (nth 2 f)) (lex (__xam_bind_ps ps (make-map))) (pr (__xam_exp_ps ps lex mid tot nil)) (rr (__xam_exp_rest (cdr (cdr (cdr f))) lex (nth 1 pr) (nth 2 pr)))) (__xam_top_loop rem (nth 1 rr) (nth 2 rr) (cons (cons (car f) (cons (nth 1 f) (cons (car pr) (car rr)))) acc)))) ((and (or (equal hn \"law\") (equal hn \"bidi-law\") (equal hn \"verify-theorem\")) (fx= (__xam_len f 0) 5)) (let* ((lex (__xam_bind_ps (nth 2 f) (make-map))) (r1 (__xam_ev (nth 3 f) lex 0 mid tot nil)) (r2 (__xam_ev (nth 4 f) lex 0 (nth 1 r1) (nth 2 r1) nil))) (__xam_top_loop rem (nth 1 r2) (nth 2 r2) (cons (list (car f) (nth 1 f) (nth 2 f) (car r1) (car r2)) acc)))) ((and (equal hn \"__xa_mod_top\") (fx= (__xam_len f 0) 3)) (let* ((own (nth 1 f)) (inn (nth 2 f)) (r (__xam_top_loop (list inn) mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (__xam_wrap_mtop_onto own (car r) acc)))) (t (let ((r (__xam_ev f (make-map) 0 mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (cons (car r) acc)))))) (if (null (__xam_has_mac f)) (__xam_top_loop rem mid tot (cons f acc)) (let ((r (__xam_ev f (make-map) 0 mid tot nil))) (__xam_top_loop rem (nth 1 r) (nth 2 r) (cons (car r) acc))))))))\n", __th_42)
			__th_44 := alCons("(def __xam_expand_batch_l (pairs mid tot acc) (if (null pairs) (list (reverse acc) mid (car tot)) (let* ((p (car pairs)) (r (__xam_top_loop (list (cdr p)) mid tot nil))) (__xam_expand_batch_l (cdr pairs) (nth 1 r) (nth 2 r) (cons (cons (car p) (car r)) acc)))))\n", __th_43)
			__th_45 := alCons("(def __xam_expand_batch (pairs start-id start-tot seed-mgs) (__xam_expand_batch_l pairs start-id (cons start-tot (__xam_ids_put seed-mgs (__xam_mg_collect (list pairs) (make-map)))) nil))\n", __th_44)
			__th_46 := alCons("(def __xam_flat_l (stk out) (if (null stk) out (let ((x (car stk)) (rem (cdr stk))) (cond ((pairp x) (__xam_flat_l (cons (cdr x) (cons (car x) rem)) (cons 0 out))) ((vecp x) (__xam_flat_l (__xam_push_vec x 0 (len x) rem) (cons (fx+ (len x) 1) out))) (t (__xam_flat_l rem (cons (list x) out)))))))\n", __th_45)
			return alCons("(def __xam_expand_batch_flat (pairs start-id start-tot seed-mgs) (let ((r (__xam_expand_batch pairs start-id start-tot seed-mgs))) (list (__xam_flat_l (list (car r)) nil) (nth 1 r) (nth 2 r))))\n", __th_46)
		}(),
	)
}

// Build an AVL set of lowercase macro names ready to expand in the current wave.
func xaUmacReadySet(ready any, acc any) any {
	if (ready == nil) {
		return acc
	} else {
		mn := stringDowncase(alStr(nth(1, alHead(ready))))
		return xaUmacReadySet(alTail(ready), xaAvlPut(mn, true, acc))
	}
}

// Scan one cdr spine for macro name mentions, queuing only nested pairs.
func xaUmacMentionsSpine(x any, rem any, rset any) any {
	if pairp(x) {
		hd := alHead(x)
		if pairp(hd) {
			return xaUmacMentionsSpine(hd, alCons(alTail(x), rem), rset)
		} else if (symbolp(hd) && alTruthy(xaSbHasP(stringDowncase(alStr(hd)), rset))) {
			return true
		} else {
			return xaUmacMentionsSpine(alTail(x), rem, rset)
		}
	} else if (symbolp(x) && alTruthy(xaSbHasP(stringDowncase(alStr(x)), rset))) {
		return true
	} else {
		return xaUmacMentionsAny(rem, rset)
	}
}

// Fast pre-filter checking whether a top-level form mentions any macro name in `rset` before shipping it to the sandbox.
func xaUmacMentionsAny(stk any, rset any) any {
	if (stk == nil) {
		return nil
	} else {
		return xaUmacMentionsSpine(alHead(stk), alTail(stk), rset)
	}
}

// Partition program forms into untouched `(keep . form)` entries, dropped ready `defmacro`s, and `(idx . form)` sandbox work items.
func xaUmacPartition(forms any, rset any, idx any, skel any, work any) any {
	if (forms == nil) {
		return alCons(reverse(skel), reverse(work))
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			alEqual(stringDowncase(alStr(alHead(f))), "defmacro") &&
			pairp(alTail(f)) &&
			symbolp(nth(1, f)) &&
			(!(xaAvlGet(stringDowncase(alStr(nth(1, f))), rset) == nil))) {
			return xaUmacPartition(alTail(forms), rset, idx, skel, work)
		} else if alTruthy(xaUmacMentionsAny([]any{f}, rset)) {
			return xaUmacPartition(
				alTail(forms),
				rset,
				(idx + 1),
				alCons(alCons(alSym("slot"), idx), skel),
				alCons(alCons(idx, f), work),
			)
		} else {
			return xaUmacPartition(alTail(forms), rset, idx, alCons(alCons(alSym("keep"), f), skel), work)
		}
	}
}

// Take up to `n` work items from the front of the macro-expansion queue for one sandbox batch.
func xaUmacTakeN(xs any, n any, acc any) any {
	if ((xs == nil) || (n <= 0)) {
		return alCons(reverse(acc), xs)
	} else {
		return xaUmacTakeN(alTail(xs), (n - 1), alCons(alHead(xs), acc))
	}
}

// Record expanded `(idx . forms)` results returned by one sandbox batch into the splice lookup AVL map.
func xaUmacPutBatch(pairs any, amap any) any {
	if (pairs == nil) {
		return amap
	} else {
		p := alHead(pairs)
		return xaUmacPutBatch(alTail(pairs), xaAvlPut(alStr(alHead(p)), alTail(p), amap))
	}
}

// Reconstruct the full program form list by splicing expanded sandbox results back into the skeleton order.
func xaUmacSpliceSkel(skel any, amap any, acc any) any {
	if (skel == nil) {
		return reverse(acc)
	} else {
		it := alHead(skel)
		if alEq(alHead(it), alSym("keep")) {
			return xaUmacSpliceSkel(alTail(skel), amap, alCons(alTail(it), acc))
		} else {
			hit := xaAvlGet(alStr(alTail(it)), amap)
			return xaUmacSpliceSkel(
				alTail(skel),
				amap,
				xaRevPrepend(func() any { if (hit == nil) { return nil }; return alTail(hit) }(), acc),
			)
		}
	}
}

// Detect sandbox OOM errors so `xa-umac-exec-batches` can halve the batch size and retry.
func xaUmacIsOomErrP(msg any) any {
	return (stringp(msg) && alEqual(msg, "Sandbox memory limit exceeded"))
}

// Compile-time CPU budget for macro expansion. Every sandbox batch (at most 512 top-level forms) gets
// xa-umac-batch-fuel (5e7, the runaway-expansion guard) plus xa-umac-site-fuel (1e6) per macro CALL (macro name in
// head position outside quoted data) in the batch, at most xa-umac-pair-fuel (3e4) per code pair of the batch (so the
// bonus is also bounded by the source size); each batch also credits that same allowance to the per-compilation pool, which starts at
// xa-umac-total-fuel (2e8) and is capped at xa-umac-fuel-cap (1e9). So the total scales with the number of macro
// call sites. Compiling src/xa_compiler_all.aln needs 2.4e6 steps in total (5.5e5 in the largest batch).
func xaUmacBatchFuel() any {
	return 50000000
}

// Return the initial per-compilation macro-expansion CPU step pool (2e8 steps).
func xaUmacTotalFuel() any {
	return 200000000
}

// Return the per-macro-call-site fuel allowance (1e6 steps) added to each batch and the total pool.
func xaUmacSiteFuel() any {
	return 1000000
}

// Return the hard upper cap (1e9 steps) on the per-compilation macro-expansion fuel pool.
func xaUmacFuelCap() any {
	return 1000000000
}

// Return the per-code-pair fuel cap (3e4 steps) bounding the macro-site bonus by batch source size.
func xaUmacPairFuel() any {
	return 30000
}

// Detect sandbox fuel exhaustion errors to report a clear macro step-budget message when the total pool runs dry.
func xaUmacFuelErrP(msg any) any {
	return (stringp(msg) && alEqual(msg, "Sandbox fuel limit exceeded"))
}

// Strip lexical environments from `(expr . lex)` quasiquote-unquote pairs for macro call-site counting.
func xaUmacUnqForms(ents any, acc any) any {
	if (ents == nil) {
		return acc
	} else {
		return xaUmacUnqForms(alTail(ents), alCons(alHead(alHead(ents)), acc))
	}
}

// (calls . pairs) of a batch: macro-name occurrences in CALL position outside quote/quasiquote data (the unquote
// operands of a quasiquote are code), and the number of code pairs (the source size the per-call bonus is bounded by)
func xaUmacCountSites(stk any, rset any, n any, p any) any {
	if (stk == nil) {
		return alCons(n, p)
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if (pairp(x) == nil) {
			return xaUmacCountSites(rem, rset, n, p)
		} else {
			hd := alHead(x)
			if (symbolp(hd) &&
				(alEqual(stringDowncase(alStr(hd)), "quote") ||
					alEqual(stringDowncase(alStr(hd)), "__xa_vec_lit"))) {
				return xaUmacCountSites(rem, rset, n, (p + 1))
			} else if (symbolp(hd) &&
				alEqual(stringDowncase(alStr(hd)), "quasiquote") &&
				pairp(alTail(x)) &&
				(alTail(alTail(x)) == nil)) {
				return xaUmacCountSites(
					xaUmacUnqForms(xaUmacPushQqUnq([]any{alCons(nth(1, x), 0)}, nil, nil), rem),
					rset,
					n,
					(p + 1),
				)
			} else {
				return xaUmacCountSites(
					xaModPushAny(x, rem),
					rset,
					func() any { if (symbolp(hd) && (!(xaAvlGet(stringDowncase(alStr(hd)), rset) == nil))) { return (n + 1) }; return n }(),
					(p + 1),
				)
			}
		}
	}
}

// Compute a batch's dynamic fuel bonus as `min(calls * site_fuel, pairs * pair_fuel)`.
func xaUmacAllow(stk any, rset any) any {
	cp := xaUmacCountSites(stk, rset, 0, 0)
	a := (xaUmacSiteFuel() * alHead(cp))
	b := (xaUmacPairFuel() * alTail(cp))
	if (a < b) {
		return a
	} else {
		return b
	}
}

// Cold-bootstrap host probe: the Stage-0 VM's `xa-jit-sandbox-stats` is plain `xa-jit-sandbox` (2-slot `#(tag val)`),
// while every native result carries stats, even the `#(err msg 0 0 ns)` a NUL in the name returns before any compile.
// !caps: !jit
func xaUmacStage0HostP() any {
	return (alLen(xaJitSandboxStats(nil, alCat("__xam_probe", bytesByte(0)), nil, "none", 1, 1)) == 2)
}

// Caps of the expander's scratch sandbox: the non-forgeable `xa-macro-scratch-caps` marker on native hosts, else "none"
// on the Stage-0 VM, whose interpreted sandbox takes only caps strings and never type-checks (the marker is moot).
// !caps: !jit
func xaUmacScratchCaps() any {
	if alTruthy(xaUmacStage0HostP()) {
		return "none"
	} else {
		return xaMacroScratchCaps()
	}
}

// One expansion attempt of walker entry `fn` within `min(avail, blim)` steps (a step-budget error when none are left).
// !caps: !jit
func xaUmacRunBatch(bundle any, fn any, args any, avail any, blim any) any {
	cap_2 := func() any { if (avail < blim) { return avail }; return blim }()
	if (cap_2 <= 0) {
		return []any{alSym("err"), "Macro expansion step budget exceeded", 0, 0}
	} else {
		return xaJitSandboxStats(bundle, fn, args, xaUmacScratchCaps(), 67108864, cap_2)
	}
}

// Steps a sandbox result reports in its stats slot 2 (0 for the Stage-0 VM's plain `#(tag val)` results).
func xaUmacResUsed(res any) any {
	if (vecp(res) && (alLen(res) > 2) && numberp(alAt(res, 2))) {
		return alAt(res, 2)
	} else {
		return 0
	}
}

// The sandbox result copy refuses values nested deeper than 256 levels; the batch is then rerun flat.
func xaUmacDepthErrP(msg any) any {
	return (stringp(msg) &&
		(alEqual(msg, "Maximum recursion depth exceeded") ||
			alEqual(msg, "Maximum recursion depth exceeded\n")))
}

// Pop `n` decoder stack values: `(values-in-push-order . rest-of-stack)`.
func xaUmacUnflatPop(n any, vs any, acc any) any {
	if (n <= 0) {
		return alCons(acc, vs)
	} else {
		return xaUmacUnflatPop((n - 1), alTail(vs), alCons(alHead(vs), acc))
	}
}

// Decode the postfix tokens of `__xam_flat_l` (`(x)` pushes atom x, 0 conses the top two values, n >= 1 packs the
// top n - 1 into a vector) on an explicit stack, so any nesting depth rebuilds without native recursion.
func xaUmacUnflatLoop(toks any, vs any) any {
	if (toks == nil) {
		return alHead(vs)
	} else if pairp(alHead(toks)) {
		return xaUmacUnflatLoop(alTail(toks), alCons(alHead(alHead(toks)), vs))
	} else if alEqual(alHead(toks), 0) {
		return xaUmacUnflatLoop(
			alTail(toks),
			alCons(alCons(alHead(alTail(vs)), alHead(vs)), alTail(alTail(vs))),
		)
	} else {
		pk := xaUmacUnflatPop((alHead(toks) - 1), vs, nil)
		return xaUmacUnflatLoop(alTail(toks), alCons(alApply(vec, alHead(pk)), alTail(pk)))
	}
}

// Run macro-expansion batches inside capability-free (`xa-umac-scratch-caps`) `xa-jit-sandbox-stats`, halving batch
// size on OOM, rerunning too deeply nested results flat (`__xam_expand_batch_flat`), and accounting fuel.
// !caps: !jit
func xaUmacExecBatches(bundle any, work any, curId any, curTot any, amap any, firstP any, bsize any, left any, rset any, seedMgs any) any {
	if ((work == nil) && (firstP == nil)) {
		return alCons(true, []any{amap, curId, curTot, left})
	} else {
		tk := xaUmacTakeN(work, bsize, nil)
		chunk := alHead(tk)
		rem := alTail(tk)
		allow := xaUmacAllow([]any{chunk}, rset)
		avail := func() any {
			a := (left + allow)
			if (a < xaUmacFuelCap()) {
				return a
			} else {
				return xaUmacFuelCap()
			}
		}()
		blim := (xaUmacBatchFuel() + allow)
		args := []any{chunk, curId, curTot, seedMgs}
		res0 := xaUmacRunBatch(bundle, "__xam_expand_batch", args, avail, blim)
		used0 := xaUmacResUsed(res0)
		flatP := alAnd(
			(!(alEqual(alAt(res0, 0), alSym("ok")))),
			func() any {
				return xaUmacDepthErrP(alAt(res0, 1))
			},
		)
		avail1 := func() any { if alTruthy(flatP) { return (avail - used0) }; return avail }()
		res1 := func() any { if alTruthy(flatP) { return xaUmacRunBatch(bundle, "__xam_expand_batch_flat", args, avail1, blim) }; return res0 }()
		res := func() any { if (alTruthy(flatP) && alEqual(alAt(res1, 0), alSym("ok"))) { return []any{alSym("ok"), alCons(xaUmacUnflatLoop(alHead(alAt(res1, 1)), nil), alTail(alAt(res1, 1)))} }; return res1 }()
		used := func() any { if alTruthy(flatP) { return (used0 + xaUmacResUsed(res1)) }; return used0 }()
		left2 := (avail - used)
		if (!(alEqual(alAt(res, 0), alSym("ok")))) {
			emsg0 := func() any { if stringp(alAt(res, 1)) { return alAt(res, 1) }; return formatSexp(alAt(res, 1)) }()
			emsg := func() any { if (alTruthy(xaUmacFuelErrP(emsg0)) && (avail1 < blim)) { return "Macro expansion step budget exceeded" }; return emsg0 }()
			clen := xaListLen(chunk)
			if ((clen > 1) && alTruthy(xaUmacIsOomErrP(emsg))) {
				return xaUmacExecBatches(
					bundle,
					work,
					curId,
					curTot,
					amap,
					firstP,
					alDiv(clen, 2),
					left2,
					rset,
					seedMgs,
				)
			} else {
				return alCons(nil, emsg)
			}
		} else {
			out := alAt(res, 1)
			pairs := nth(0, out)
			nid := nth(1, out)
			ntot := nth(2, out)
			amap2 := xaUmacPutBatch(pairs, amap)
			seed2 := func() any { if (rem == nil) { return seedMgs }; return xaUmacMgUniqLoop([]any{pairs}, xaUmacListToAvl(seedMgs, nil), seedMgs) }()
			return xaUmacExecBatches(bundle, rem, nid, ntot, amap2, nil, bsize, left2, rset, seed2)
		}
	}
}

// Tail-recursive worklist loop checking top-level, `module`, and `progn` forms for forbidden `__xam_*` definitions.
func xaUmacChkNoXamDefsLoop(stk any) any {
	if (pairp(stk) == nil) {
		return true
	} else {
		f := alHead(stk)
		rem := alTail(stk)
		if (pairp(f) && symbolp(alHead(f)) && pairp(alTail(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if (alEqual(hn, "def") ||
				alEqual(hn, "defun") ||
				alEqual(hn, "def-") ||
				alEqual(hn, "defun-local")) {
				fn := xaDefHdrName(nth(1, f))
				if ((!(fn == nil)) && alTruthy(xaUmacXamPfxP(alStr(fn)))) {
					panic(alCat("Forbidden internal macro symbol in user code: ", alStr(fn)))
				} else {
					return xaUmacChkNoXamDefsLoop(rem)
				}
			} else if (alEqual(hn, "module") && pairp(alTail(alTail(f)))) {
				return xaUmacChkNoXamDefsLoop(xaModPushAny(alTail(alTail(f)), rem))
			} else if alEqual(hn, "progn") {
				return xaUmacChkNoXamDefsLoop(xaModPushAny(alTail(f), rem))
			} else if (alEqual(hn, "__xa_mod_top") && pairp(alTail(alTail(f)))) {
				return xaUmacChkNoXamDefsLoop(alCons(nth(2, f), rem))
			} else {
				return xaUmacChkNoXamDefsLoop(rem)
			}
		} else {
			return xaUmacChkNoXamDefsLoop(rem)
		}
	}
}

// A user program may not define names in the expander's reserved __xam_ namespace (they would shadow the sandbox
// walker's helpers) nor hide a `defmacro` in a (progn ...); matches alien-eval's checks and messages.
func xaUmacChkNoXamDefs(forms any) any {
	_pg := xaUmacChkPrognDefmacroLoop(xaUmacTagForms(forms, nil, nil))
	return xaUmacChkNoXamDefsLoop(forms)
}

// Push each form of a proper or dotted list onto `stk` as `(in-progn . form)` for `xa-umac-chk-progn-defmacro-loop`.
func xaUmacTagForms(xs any, inPg any, stk any) any {
	if pairp(xs) {
		return xaUmacTagForms(alTail(xs), inPg, alCons(alCons(inPg, alHead(xs)), stk))
	} else if (xs == nil) {
		return stk
	} else {
		return alCons(alCons(inPg, xs), stk)
	}
}

// `defmacro`, `trait`, and `impl` are collected only at top level (or, for `defmacro`, directly in a module body), so
// one inside a user-written `(progn ...)` would silently be dropped or diverge from `alien-eval`: reject it up front
// (macro-emitted progns are spliced and collected later).
func xaUmacChkPrognDefmacroLoop(stk any) any {
	if (pairp(stk) == nil) {
		return true
	} else {
		it := alHead(stk)
		f := alTail(it)
		rem := alTail(stk)
		if (pairp(f) && symbolp(alHead(f)) && pairp(alTail(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if (alTruthy(alHead(it)) && alEqual(hn, "defmacro")) {
				panic(alCat("defmacro must be a top-level form, not inside (progn ...): ", formatSexp(nth(1, f))))
			} else if (alTruthy(alHead(it)) && (alEqual(hn, "trait") || alEqual(hn, "impl"))) {
				panic(alCat("Trait error: ", alCat(hn, " must be a top-level form, not inside (progn ...)")))
			} else if (alEqual(hn, "module") && pairp(alTail(alTail(f)))) {
				return xaUmacChkPrognDefmacroLoop(xaUmacTagForms(alTail(alTail(f)), alHead(it), rem))
			} else if alEqual(hn, "progn") {
				return xaUmacChkPrognDefmacroLoop(xaUmacTagForms(alTail(f), true, rem))
			} else {
				return xaUmacChkPrognDefmacroLoop(rem)
			}
		} else {
			return xaUmacChkPrognDefmacroLoop(rem)
		}
	}
}

// Pre-validate user forms before macro expansion (normalize vec lits, check reserved symbols, expand modules,
// check fn/macro clashes and trait-method/macro clashes), optionally allowing host stash ops in trusted evaluator
// builds; returns `(hasm mforms start-id imp-unqual)`.
func xaUmacPrepOpts(forms0 any, allowStash any, ifm any) any {
	forms := xaNormVecLits(forms0)
	_chk := xaCheckNoInternalSymsOnlyOpts(forms, allowStash)
	_chkx := xaUmacChkNoXamDefs(forms)
	_nchk := xaModChkNestedModimp(forms)
	hasm := xaModHasFormsP(forms)
	mres := func() any { if alTruthy(hasm) { return xaExpandModulesIfExt(forms, ifm) }; return alCons(forms, nil) }()
	mforms := alHead(mres)
	impUnqual := alTail(mres)
	_pchk := func() any { if alTruthy(hasm) { return xaModEnforcePrivs(mforms) }; return nil }()
	_clash := xaUmacChkFnMacroClash(mforms, xaUmacTopMacroNames(mforms, nil))
	_tmc := xaTrChkMacroCollide(mforms, ifm)
	startId := (xaUmacMaxMgLoop([]any{mforms}, 0) + 1)
	scope := func() any { if alTruthy(hasm) { return xaModScopeBindMap(forms, ifm) }; return nil }()
	return []any{hasm, mforms, startId, impUnqual, scope}
}

// Pre-validate user forms before macro expansion (normalize vec lits, check reserved symbols, expand modules, check fn/macro clashes).
func xaUmacPrep(forms0 any) any {
	return xaUmacPrepOpts(forms0, nil, nil)
}

// Collect all top-level `defmacro` names into an AVL set for function/macro name-clash checking.
func xaUmacTopMacroNames(forms any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		f := alHead(forms)
		if (alTruthy(xaUmacFormIsDefmacroP(f)) && pairp(alTail(f)) && symbolp(nth(1, f))) {
			return xaUmacTopMacroNames(alTail(forms), xaAvlPut(stringDowncase(alStr(nth(1, f))), true, acc))
		} else {
			return xaUmacTopMacroNames(alTail(forms), acc)
		}
	}
}

// Reject programs that define the same name as both a function and a macro.
func xaUmacChkFnMacroClash(forms any, mset any) any {
	if (forms == nil) {
		return true
	} else {
		f := alHead(forms)
		fn := func() any { if (pairp(f) && symbolp(alHead(f)) && pairp(alTail(f))) { return xaDefHdrName(nth(1, f)) }; return nil }()
		if (!(fn == nil)) {
			hn := stringDowncase(alStr(alHead(f)))
			nm := stringDowncase(alStr(fn))
			if ((alEqual(hn, "def") ||
					alEqual(hn, "defun") ||
					alEqual(hn, "def-") ||
					alEqual(hn, "defun-local")) &&
				(!(xaAvlGet(nm, mset) == nil))) {
				panic(alCat("Name defined as both a function and a macro: ", nm))
			} else {
				return xaUmacChkFnMacroClash(alTail(forms), mset)
			}
		} else {
			return xaUmacChkFnMacroClash(alTail(forms), mset)
		}
	}
}

// Prune compile-time-only private macro helpers (`def-` / `defun-local`) that were
// pulled into a macro expansion wave and are unreferenced by surviving runtime code.
func xaUmacPrivDefName(f any) any {
	if (pairp(f) &&
		symbolp(alHead(f)) &&
		pairp(alTail(f)) &&
		pairp(alTail(alTail(f))) &&
		pairp(alTail(alTail(alTail(f))))) {
		hd := stringDowncase(alStr(alHead(f)))
		fn := xaDefHdrName(nth(1, f))
		if ((!(fn == nil)) && (alEqual(hd, "def-") || alEqual(hd, "defun-local"))) {
			return stringDowncase(alStr(fn))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Extract the lowercase defined name from any top-level `def`/`defun`/`def-`/`defun-local` form.
func xaUmacAnyDefName(f any) any {
	if (pairp(f) && symbolp(alHead(f)) && pairp(alTail(f))) {
		hd := stringDowncase(alStr(alHead(f)))
		fn := xaDefHdrName(nth(1, f))
		if ((!(fn == nil)) &&
			(alEqual(hd, "def") ||
				alEqual(hd, "defun") ||
				alEqual(hd, "def-") ||
				alEqual(hd, "defun-local"))) {
			return stringDowncase(alStr(fn))
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// a macro-time helper copy `<mod>/__xa_mh_<name>` stands for the module helper `<mod>/<name>`: when the macro program only reaches
// the copy, the original may be dead at run time too, so it is a pruning candidate (liveness is still decided by the run-time code)
func xaUmacMhOrigName(nm any) any {
	i := stringFind(nm, "/__xa_mh_", 0)
	if (i < 0) {
		return nil
	} else {
		return alCat(alSub(nm, 0, (i + 1)), alSub(nm, (i + 9), alLen(nm)))
	}
}

// Record private macro helpers (and their un-mangled `<mod>/<name>` originals) as dead-helper pruning candidates.
func xaUmacRecordPrivHelpers(helpers any, hset any) any {
	if (helpers == nil) {
		return hset
	} else {
		nm := xaUmacPrivDefName(alHead(helpers))
		if (nm == nil) {
			return xaUmacRecordPrivHelpers(alTail(helpers), hset)
		} else {
			orig := xaUmacMhOrigName(nm)
			return xaUmacRecordPrivHelpers(
				alTail(helpers),
				xaAvlPut(
					nm,
					true,
					func() any { if (orig == nil) { return hset }; return xaAvlPut(orig, true, hset) }(),
				),
			)
		}
	}
}

// Check whether any parameter in a definition carries a refinement predicate.
func xaUmacParamsHaveRefP(ps any) any {
	if (pairp(ps) == nil) {
		return nil
	} else {
		p := alHead(ps)
		if (pairp(p) && pairp(alTail(p)) && pairp(alTail(alTail(p)))) {
			return true
		} else {
			return xaUmacParamsHaveRefP(alTail(ps))
		}
	}
}

// Check whether a function carries refinement types or `requires`/`ensures`/`decreases` contracts (disqualifying silent pruning).
func xaUmacDefHasSpecP(f any) any {
	if ((pairp(f) == nil) ||
		(pairp(alTail(f)) == nil) ||
		(pairp(alTail(alTail(f))) == nil) ||
		(pairp(alTail(alTail(alTail(f)))) == nil)) {
		return nil
	} else {
		sig := xaSplitDefunSig(alTail(alTail(alTail(f))))
		cs := xaSplitDefunContracts(nth(4, sig), nil, nil, nil)
		return alOr(
			xaUmacParamsHaveRefP(nth(2, f)),
			func() any {
				return alOr(
					alAnd(alHead(sig), func() any { return xaUmacRetRefP(nth(1, sig)) }),
					func() any {
						return ((!(nth(0, cs) == nil)) || (!(nth(1, cs) == nil)) || (!(nth(2, cs) == nil)))
					},
				)
			},
		)
	}
}

// Index uniquely defined, spec-free private macro helpers as pruning candidates while marking duplicates unprunable.
func xaUmacIndexPruneCands(forms any, hset any, cmap any, dups any) any {
	if (forms == nil) {
		return alCons(cmap, dups)
	} else {
		f := alHead(forms)
		anm := xaUmacAnyDefName(f)
		if ((anm == nil) || (xaAvlGet(anm, hset) == nil)) {
			return xaUmacIndexPruneCands(alTail(forms), hset, cmap, dups)
		} else {
			pnm := xaUmacPrivDefName(f)
			if ((pnm == nil) ||
				alTruthy(xaUmacDefHasSpecP(f)) ||
				(!(xaAvlGet(anm, cmap) == nil)) ||
				(!(xaAvlGet(anm, dups) == nil))) {
				return xaUmacIndexPruneCands(alTail(forms), hset, cmap, xaAvlPut(anm, true, dups))
			} else {
				return xaUmacIndexPruneCands(alTail(forms), hset, xaAvlPut(pnm, f, cmap), dups)
			}
		}
	}
}

// Check whether a top-level form is a non-duplicate prunable private macro helper.
func xaUmacIsPrunableCandP(f any, cmap any, dups any) any {
	nm := xaUmacPrivDefName(f)
	return ((!(nm == nil)) && (!(xaAvlGet(nm, cmap) == nil)) && (xaAvlGet(nm, dups) == nil))
}

// Collect only symbols present in `cmap` from an AST worklist without allocating a full-program symbol list.
func xaUmacAllSymsInLoop(stk any, cmap any, out any) any {
	if (stk == nil) {
		return out
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if symbolp(e) {
			s := stringDowncase(alStr(e))
			if alTruthy(xaSbHasP(s, cmap)) {
				return xaUmacAllSymsInLoop(rem, cmap, alCons(s, out))
			} else {
				return xaUmacAllSymsInLoop(rem, cmap, out)
			}
		} else if pairp(e) {
			return xaUmacAllSymsInLoop(alCons(alHead(e), alCons(alTail(e), rem)), cmap, out)
		} else if vecp(e) {
			return xaUmacAllSymsInLoop(xaUmacPushVec(e, 0, alLen(e), rem), cmap, out)
		} else {
			return xaUmacAllSymsInLoop(rem, cmap, out)
		}
	}
}

// Seed liveness pruning with candidate symbols referenced anywhere outside prunable private macro helpers.
func xaUmacCollectNoncandSyms(forms any, cmap any, dups any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		f := alHead(forms)
		if alTruthy(xaUmacIsPrunableCandP(f, cmap, dups)) {
			return xaUmacCollectNoncandSyms(alTail(forms), cmap, dups, acc)
		} else {
			return xaUmacCollectNoncandSyms(alTail(forms), cmap, dups, xaUmacAllSymsInLoop([]any{f}, cmap, acc))
		}
	}
}

// Compute the transitive set of private macro helpers still referenced by surviving runtime code.
func xaUmacLivePrivLoop(todo any, cmap any, dups any, live any) any {
	if (todo == nil) {
		return live
	} else {
		nm := alHead(todo)
		rem := alTail(todo)
		hit := xaAvlGet(nm, cmap)
		if ((!(hit == nil)) && (xaAvlGet(nm, dups) == nil) && (xaAvlGet(nm, live) == nil)) {
			f := alTail(hit)
			return xaUmacLivePrivLoop(
				xaUmacAllSymsLoop([]any{alTail(alTail(f))}, rem),
				cmap,
				dups,
				xaAvlPut(nm, true, live),
			)
		} else {
			return xaUmacLivePrivLoop(rem, cmap, dups, live)
		}
	}
}

// Drop unreferenced compile-time-only private macro helpers from the post-expansion form list.
func xaUmacFilterLivePrivs(forms any, cmap any, dups any, live any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		if (alTruthy(xaUmacIsPrunableCandP(f, cmap, dups)) &&
			(xaAvlGet(xaUmacPrivDefName(f), live) == nil)) {
			return xaUmacFilterLivePrivs(alTail(forms), cmap, dups, live, acc)
		} else {
			return xaUmacFilterLivePrivs(alTail(forms), cmap, dups, live, alCons(f, acc))
		}
	}
}

// Prune compile-time-only private macro helpers that have no surviving runtime references after all macro waves complete.
func xaUmacPruneDeadHelpers(forms any, hset any) any {
	if (hset == nil) {
		return forms
	} else {
		idx := xaUmacIndexPruneCands(forms, hset, nil, nil)
		cmap := alHead(idx)
		dups := alTail(idx)
		if (cmap == nil) {
			return forms
		} else {
			seeds := xaUmacCollectNoncandSyms(forms, cmap, dups, nil)
			live := xaUmacLivePrivLoop(seeds, cmap, dups, nil)
			return xaUmacFilterLivePrivs(forms, cmap, dups, live, nil)
		}
	}
}

// Plan one macro-expansion wave: reject any trait-method/macro collision (catching wave-generated macros), split ready
// macros, compile dispatchers+walker bundle, and partition forms into work batches.
func xaUmacPlanPassIf(forms any, allowPre any, ifm any) any {
	_tmc := func() any { if alTruthy(allowPre) { return true }; return xaTrChkMacroCollide(forms, ifm) }()
	col := xaUmacCollectMacros(forms, nil, nil)
	allMset := alHead(col)
	macs := alTail(col)
	hm := xaUmacIndexHelpersIn(forms, nil, nil, allowPre)
	sp := xaUmacSplitReady(macs, allMset, alHead(hm), alTail(hm), nil, nil, alCons(nil, nil), nil)
	ready := nth(0, sp)
	helpers := nth(2, sp)
	if (ready == nil) {
		return alCons(nil, "Macro dependency cycle: no defmacro can compile without expanding another active defmacro")
	} else {
		_xchk1 := xaUmacChkNoXamIn(ready, allowPre)
		_xchk2 := xaUmacChkNoXamIn(helpers, allowPre)
		pmInfo := xaModFindPrivmeta(forms, nil, nil, nil, nil)
		privmap := nth(1, pmInfo)
		hasauth := nth(2, pmInfo)
		authcounts := func() any { if alTruthy(hasauth) { return nth(3, pmInfo) }; return nil }()
		preMset := func() any { if alTruthy(allowPre) { return xaXaoBeforeSepMacs(forms, nil) }; return nil }()
		crMacs := xaUmacCompileReady(ready, 0, nil, nil, nil, nil, privmap, hasauth, authcounts, preMset, nil)
		macFns := alHead(crMacs)
		forms2 := func() any { if alTruthy(hasauth) { return xaModUpdatePrivmeta(forms, alTail(crMacs), nil) }; return forms }()
		walker := xaStdParseLisp(xaUmacWalkerSrc())
		bundle := xaAppendFast(helpers, xaAppendFast(macFns, walker))
		rset := xaUmacReadySet(ready, nil)
		part := xaUmacPartition(forms2, rset, 0, nil, nil)
		return alCons(true, []any{bundle, alHead(part), alTail(part), rset, helpers})
	}
}

// Plan one macro-expansion wave with no sibling interface metadata.
func xaUmacPlanPassIn(forms any, allowPre any) any {
	return xaUmacPlanPassIf(forms, allowPre, nil)
}

// Plan a standard macro-expansion wave with `__xam_p*` placeholder names disallowed.
func xaUmacPlanPass(forms any) any {
	return xaUmacPlanPassIf(forms, nil, nil)
}

// Execute iterative macro-expansion waves (up to 16 passes) in sandbox batches, tracking every macro name defined
// in the unit across all waves (`seen-unit`, scanning forms after `__xa_xao_unit_sep__` when `allow-pre`) and
// rejecting every wave's and final post-expansion traits colliding with cumulative unit macros or unqualified imports
// (`imp-unqual`); cross-unit prelude macro collisions are reported with exact owner paths by `alien-link`.
// Returns `(t final-forms hset seen-unit)` or `(nil . err-msg)`.
// !caps: !jit
func xaUmacRunPassCore(forms any, startId any, passNum any, allowPre any, hset any, left any, ifm any, seenUnit any, impUnqual any) any {
	uforms := func() any { if alTruthy(allowPre) { return xaXaoAfterSep(forms) }; return forms }()
	seenUnit2 := xaTrMacroNames(uforms, seenUnit)
	_tmc := xaTrChkMacroSet(uforms, ifm, seenUnit2)
	_tic := xaTrChkUnqualImports(uforms, ifm, impUnqual)
	_tnc := xaUmacChkTraitNames(uforms, impUnqual)
	if (xaUmacHasDefmacroP(forms) == nil) {
		return alCons(true, []any{forms, hset, seenUnit2})
	} else if (passNum >= 16) {
		return alCons(nil, "Macro expansion meta-pass limit exceeded (max 16)")
	} else {
		_pchk := func() any { if alEqual(passNum, 0) { return xaModChkPrivsPre(uforms) }; return true }()
		plan := xaUmacPlanPassIf(forms, allowPre, ifm)
		if (alHead(plan) == nil) {
			return plan
		} else {
			pinfo := alTail(plan)
			bundle := nth(0, pinfo)
			skel := nth(1, pinfo)
			work := nth(2, pinfo)
			hset2 := xaUmacRecordPrivHelpers(nth(4, pinfo), hset)
			smgs := xaUmacMgUniqLoop([]any{forms}, nil, nil)
			bres := xaUmacExecBatches(bundle, work, startId, 0, nil, true, 512, left, nth(3, pinfo), smgs)
			if (alHead(bres) == nil) {
				return bres
			} else {
				bo := alTail(bres)
				nforms := xaUmacSpliceSkel(skel, nth(0, bo), nil)
				nid := nth(1, bo)
				return xaUmacRunPassCore(
					nforms,
					nid,
					(passNum + 1),
					allowPre,
					hset2,
					nth(3, bo),
					ifm,
					seenUnit2,
					impUnqual,
				)
			}
		}
	}
}

// Execute iterative macro-expansion waves (up to 16 passes) in sandbox batches, checking trait/macro collisions
// against both `forms` and sibling metadata `ifm` on every wave and accumulating private macro helper candidates.
// !caps: !jit
func xaUmacRunPassIf(forms any, startId any, passNum any, allowPre any, hset any, left any, ifm any) any {
	res := xaUmacRunPassCore(forms, startId, passNum, allowPre, hset, left, ifm, nil, nil)
	if (alHead(res) == nil) {
		return res
	} else {
		return alCons(true, alCons(nth(0, alTail(res)), nth(1, alTail(res))))
	}
}

// Execute iterative macro-expansion waves with no sibling interface metadata.
// !caps: !jit
func xaUmacRunPassH(forms any, startId any, passNum any, allowPre any, hset any, left any) any {
	return xaUmacRunPassIf(forms, startId, passNum, allowPre, hset, left, nil)
}

// Exception-safe (`xa-try`) iterative wave loop tracking cumulative macros `seen-all` and top-level unqualified
// imports `imp-unqual` across every wave and on the final post-expansion forms for daemon/JIT builds. When
// `mpm-allowed` is non-nil (Tier-1 private-module expansion), any Wave >= 1 macro input introducing a new
// unqualified non-gensym symbol absent from the original source fails closed so dynamic multi-wave synthesis cannot
// bypass caller ambient-shadow checks.
// !caps: (!try !jit)
func xaUmacRunPassTryMpm(forms any, startId any, passNum any, hset any, left any, seenAll any, impUnqual any, mpmAllowed any) any {
	htry := xaTry(
		func() any {
			seen2 := xaTrMacroNames(forms, seenAll)
			_tmc := xaTrChkMacroSet(forms, nil, seen2)
			_tic := xaTrChkUnqualImports(forms, nil, impUnqual)
			_tnc := xaUmacChkTraitNames(forms, impUnqual)
			hasm := xaUmacHasDefmacroP(forms)
			_symc := func() any { if (alTruthy(hasm) && (passNum > 0) && (!(mpmAllowed == nil))) { return xaMpmChkWaveSymsLoop([]any{forms}, mpmAllowed) }; return true }()
			return alCons(hasm, seen2)
		},
	)
	if (!(alEqual(alAt(htry, 0), alSym("ok")))) {
		return alCons(nil, func() any { if stringp(alAt(htry, 1)) { return alAt(htry, 1) }; return formatSexp(alAt(htry, 1)) }())
	} else if (alHead(alAt(htry, 1)) == nil) {
		return alCons(true, alCons(forms, hset))
	} else if (passNum >= 16) {
		return alCons(nil, "Macro expansion meta-pass limit exceeded (max 16)")
	} else {
		seen2 := alTail(alAt(htry, 1))
		ptry := xaTry(
			func() any {
				_pchk := func() any { if alEqual(passNum, 0) { return xaModChkPrivsPre(forms) }; return true }()
				return xaUmacPlanPass(forms)
			},
		)
		if (!(alEqual(alAt(ptry, 0), alSym("ok")))) {
			return alCons(nil, func() any { if stringp(alAt(ptry, 1)) { return alAt(ptry, 1) }; return formatSexp(alAt(ptry, 1)) }())
		} else {
			plan := alAt(ptry, 1)
			if (alHead(plan) == nil) {
				return plan
			} else {
				pinfo := alTail(plan)
				bundle := nth(0, pinfo)
				skel := nth(1, pinfo)
				work := nth(2, pinfo)
				hset2 := xaUmacRecordPrivHelpers(nth(4, pinfo), hset)
				smgs := xaUmacMgUniqLoop([]any{forms}, nil, nil)
				bres := xaUmacExecBatches(bundle, work, startId, 0, nil, true, 512, left, nth(3, pinfo), smgs)
				if (alHead(bres) == nil) {
					return bres
				} else {
					bo := alTail(bres)
					stry := xaTry(
						func() any {
							return xaUmacSpliceSkel(skel, nth(0, bo), nil)
						},
					)
					if (!(alEqual(alAt(stry, 0), alSym("ok")))) {
						return alCons(nil, func() any { if stringp(alAt(stry, 1)) { return alAt(stry, 1) }; return formatSexp(alAt(stry, 1)) }())
					} else {
						nforms := alAt(stry, 1)
						nid := nth(1, bo)
						return xaUmacRunPassTryMpm(nforms, nid, (passNum + 1), hset2, nth(3, bo), seen2, impUnqual, mpmAllowed)
					}
				}
			}
		}
	}
}

// Exception-safe (`xa-try`) iterative wave loop tracking cumulative macros `seen-all` and top-level unqualified
// imports `imp-unqual` across every wave and on the final post-expansion forms for daemon/JIT builds.
// !caps: (!try !jit)
func xaUmacRunPassTryCore(forms any, startId any, passNum any, hset any, left any, seenAll any, impUnqual any) any {
	return xaUmacRunPassTryMpm(forms, startId, passNum, hset, left, seenAll, impUnqual, nil)
}

// Exception-safe (`xa-try`) variant of `xa-umac-run-pass-h` used by the compiler daemon so bad macros never crash the server.
// !caps: (!try !jit)
func xaUmacRunPassTryH(forms any, startId any, passNum any, hset any, left any) any {
	return xaUmacRunPassTryCore(forms, startId, passNum, hset, left, nil, nil)
}

// macro-time helper copies (`<mod>/__xa_mh_<name>`, see xa-mod-rw-def-copy) only serve the macro program: drop them
// from the expanded program so the run-time code is exactly the module's own definitions
func xaMhCopyFormP(f any) any {
	fn := func() any { if (pairp(f) && symbolp(alHead(f)) && pairp(alTail(f))) { return xaDefHdrName(nth(1, f)) }; return nil }()
	return alAnd(
		(!(fn == nil)),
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
					return (stringFind(stringDowncase(alStr(fn)), "/__xa_mh_", 0) >= 0)
				},
			)
		},
	)
}

// Filter out `<mod>/__xa_mh_*` macro-time helper copies from an expanded form list.
func xaMhStripLoop(forms any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else if alTruthy(xaMhCopyFormP(alHead(forms))) {
		return xaMhStripLoop(alTail(forms), acc)
	} else {
		return xaMhStripLoop(alTail(forms), alCons(alHead(forms), acc))
	}
}

// Entry point removing module-internal macro-time helper copies after macro expansion finishes.
func xaMhStrip(forms any) any {
	return xaMhStripLoop(forms, nil)
}

// Privacy map of the `__xa_mod_priv_meta` record that module flattening put in macro-expanded `forms` (nil without
// modules): enforcement strips the record before struct/data/trait expansion runs, so callers keep the map.
func xaUmacOutPrivmap(hasm any, forms any) any {
	if alTruthy(hasm) {
		return nth(1, xaModFindPrivmeta(forms, nil, nil, nil, nil))
	} else {
		return nil
	}
}

// Give the helpers struct/data/trait expansion generated after a user-macro expansion stripped `__xa_mod_priv_meta`
// (`make-*`, predicates, accessors, updaters, impl helpers, specializations of a private generic) the module privacy
// the final enforcement of a macro-free build gives them, so `--no-macro-cache` matches a warm Tier-1 build byte for
// byte.
func xaModLocalizeGenPrivs(forms any, pm any) any {
	return xaModLocalizePrivDefs(forms, pm, nil)
}

// Expand all user `defmacro` definitions safely in `--caps none` sandboxes, enforce module privacy, and prune
// dead private helpers (optionally allowing host stash ops in trusted evaluator builds); returns
// `(t forms . privmap)` (see `xa-umac-out-privmap`) or `(nil . err-msg)`.
// !caps: !jit
func xaExpandUserMacrosSafeOpts(forms0 any, allowStash any, ifm any) any {
	if (xaUmacHasDefmacroP(forms0) == nil) {
		_chkx := xaUmacChkNoXamDefs(forms0)
		return alCons(true, alCons(forms0, nil))
	} else {
		pr := xaUmacPrepOpts(forms0, allowStash, ifm)
		hasm := nth(0, pr)
		mforms := nth(1, pr)
		startId := nth(2, pr)
		impUnqual := nth(3, pr)
		scope := nth(4, pr)
		res := xaUmacRunPassCore(mforms, startId, 0, nil, nil, xaUmacTotalFuel(), ifm, nil, impUnqual)
		if (alHead(res) == nil) {
			return res
		} else {
			out0 := nth(0, alTail(res))
			hset := nth(1, alTail(res))
			out1 := func() any { if alTruthy(hasm) { return xaModEnforcePrivs(xaMhStrip(out0)) }; return out0 }()
			_chk := xaCheckNoInternalOpsOpts(out1, allowStash)
			_msc := xaUmacChkScopeTraits(out1, scope)
			out := xaUmacPruneDeadHelpers(out1, hset)
			return alCons(true, alCons(out, xaUmacOutPrivmap(hasm, out0)))
		}
	}
}

// Daemon-safe (`xa-try`) entrypoint expanding user macros and returning `(t forms . privmap)` or `(nil . err-msg)`.
// !caps: (!try !jit)
func xaExpandUserMacrosTry(forms0 any) any {
	htry := xaTry(
		func() any {
			return xaUmacHasDefmacroP(forms0)
		},
	)
	if (!(alEqual(alAt(htry, 0), alSym("ok")))) {
		return alCons(nil, func() any { if stringp(alAt(htry, 1)) { return alAt(htry, 1) }; return formatSexp(alAt(htry, 1)) }())
	} else if (alAt(htry, 1) == nil) {
		xtry := xaTry(
			func() any {
				return xaUmacChkNoXamDefs(forms0)
			},
		)
		if alEqual(alAt(xtry, 0), alSym("ok")) {
			return alCons(true, alCons(forms0, nil))
		} else {
			return alCons(nil, func() any { if stringp(alAt(xtry, 1)) { return alAt(xtry, 1) }; return formatSexp(alAt(xtry, 1)) }())
		}
	} else {
		ptry := xaTry(
			func() any {
				return xaUmacPrep(forms0)
			},
		)
		if (!(alEqual(alAt(ptry, 0), alSym("ok")))) {
			return alCons(nil, func() any { if stringp(alAt(ptry, 1)) { return alAt(ptry, 1) }; return formatSexp(alAt(ptry, 1)) }())
		} else {
			pr := alAt(ptry, 1)
			hasm := nth(0, pr)
			mforms := nth(1, pr)
			startId := nth(2, pr)
			impUnqual := nth(3, pr)
			scope := nth(4, pr)
			res := xaUmacRunPassTryCore(mforms, startId, 0, nil, xaUmacTotalFuel(), nil, impUnqual)
			if (alHead(res) == nil) {
				return res
			} else {
				etry := xaTry(
					func() any {
						out0 := alHead(alTail(res))
						hset := alTail(alTail(res))
						out1 := func() any { if alTruthy(hasm) { return xaModEnforcePrivs(xaMhStrip(out0)) }; return out0 }()
						_chk := xaCheckNoInternalOps(out1)
						_msc := xaUmacChkScopeTraits(out1, scope)
						return alCons(xaUmacPruneDeadHelpers(out1, hset), xaUmacOutPrivmap(hasm, out0))
					},
				)
				if alEqual(alAt(etry, 0), alSym("ok")) {
					return alCons(true, alAt(etry, 1))
				} else {
					return alCons(nil, func() any { if stringp(alAt(etry, 1)) { return alAt(etry, 1) }; return formatSexp(alAt(etry, 1)) }())
				}
			}
		}
	}
}

// Top-level user macro expander raising a compile error on expansion failure (optionally allowing host stash ops).
// !caps: !jit
func xaExpandUserMacrosOpts(forms0 any, allowStash any) any {
	return xaExpandUserMacrosIf(forms0, allowStash, nil)
}

// Expand user macros (field type names of sibling XIF metadata `ifm` recognized), raising a compile error on failure;
// returns `(forms . privmap)` for `xa-mod-localize-gen-privs`.
// !caps: !jit
func xaExpandUserMacrosPm(forms0 any, allowStash any, ifm any) any {
	forms1 := forms0
	spm := nil
	if (xaUmacHasDefmacroP(forms1) == nil) {
		_chkx := xaUmacChkNoXamDefs(forms1)
		return alCons(forms1, spm)
	} else {
		r := xaExpandUserMacrosSafeOpts(forms1, allowStash, ifm)
		if alTruthy(alHead(r)) {
			return alCons(alHead(alTail(r)), func() any { if (alTail(alTail(r)) == nil) { return spm }; return alTail(alTail(r)) }())
		} else {
			panic(alCat("Macro expansion error: ", alTail(r)))
		}
	}
}

// Expand user macros after recognizing field type names supplied by sibling XIF metadata.
// !caps: !jit
func xaExpandUserMacrosIf(forms0 any, allowStash any, ifm any) any {
	return alHead(xaExpandUserMacrosPm(forms0, allowStash, ifm))
}

// Top-level user macro expander raising a compile error on expansion failure (fast no-op when no `defmacro` exists).
// !caps: !jit
func xaExpandUserMacros(forms0 any) any {
	return xaExpandUserMacrosOpts(forms0, nil)
}

// Unified program frontend expansion: runs user macro expansion if `defmacro` is present, else normalizes vec literals and expands modules.
// !caps: !jit
func xaExpandProgram(forms0 any) any {
	return xaExpandProgramIf(forms0, nil)
}

// Check whether a formatted `f64` string already contains `.`, `e`, or `E` so integer-valued floats get a `.0` suffix.
func xaFmtF64HasDotExpP(s any, i any, n any) any {
	if (i >= n) {
		return nil
	} else {
		cc := alAt(s, i)
		if (alEqual(cc, 46) || alEqual(cc, 101) || alEqual(cc, 69)) {
			return true
		} else {
			return xaFmtF64HasDotExpP(s, (i + 1), n)
		}
	}
}

// Format an `f64` value as valid readable Alien source (`1e999`, `-1e999`, or decimal with `.0`), failing closed on
// `NaN` because Alien's reader has no `NaN` literal (emitting `(f64 "nan")` corrupts quoted data and invites capture).
func xaFmtSrcF64(x any) any {
	if (!(x == x)) {
		panic("Cannot serialize f64 NaN as Alien source (no NaN reader literal)")
	} else {
		s := f64ToStr(x)
		if alEqual(s, "inf") {
			return "1e999"
		} else if alEqual(s, "-inf") {
			return "-1e999"
		} else if alTruthy(xaFmtF64HasDotExpP(s, 0, alLen(s))) {
			return s
		} else {
			return alCat(s, ".0")
		}
	}
}

// Recognize a proper `(__xa_vec_lit ...)` list form so the source printer renders it back as `#(...)`.
func xaFmtSrcIsVeclitP(v any) any {
	if (pairp(v) == nil) {
		return nil
	} else {
		hd := alHead(v)
		return alAnd(
			symbolp(hd),
			func() any {
				return alAnd(alEqual(alStr(hd), "__xa_vec_lit"), func() any { return xaStdProperListP(alTail(v)) })
			},
		)
	}
}

// Recognize a proper 2-element `(unquote x)`, `(unquote-splicing x)`, or `(quasiquote x)` form for quasiquote depth tracking.
func xaFmtSrcIsQqFormP(v any) any {
	if (pairp(v) && symbolp(alHead(v)) && pairp(alTail(v)) && (alTail(alTail(v)) == nil)) {
		hn := stringDowncase(alStr(alHead(v)))
		return (alEqual(hn, "unquote") || alEqual(hn, "unquote-splicing") || alEqual(hn, "quasiquote"))
	} else {
		return nil
	}
}

// Return the element printer mode for vectors (`mode` inside `case` keys or quasiquote templates, else `4`).
func xaFmtSrcVecMode(mode any) any {
	if (alEqual(mode, 6) || (mode >= 10)) {
		return mode
	} else {
		return 4
	}
}

// Push reversed list elements onto the worklist using `(m0 m1 m2)` for indices `0`, `1`, and `>= 2`.
func xaFmtSrcPushRevModes(relems any, idx any, m0 any, m1 any, m2 any, stk any) any {
	if (relems == nil) {
		return stk
	} else {
		itm := alHead(relems)
		nxt := alTail(relems)
		em := func() any {
			if alEqual(idx, 0) {
				return m0
			} else if alEqual(idx, 1) {
				return m1
			} else {
				return m2
			}
		}()
		s1 := alCons(alCons(1, alCons(em, itm)), stk)
		if (nxt == nil) {
			return s1
		} else {
			s2 := alCons(alCons(0, " "), s1)
			return xaFmtSrcPushRevModes(nxt, (idx - 1), m0, m1, m2, s2)
		}
	}
}

// Push reversed list elements separated by spaces onto the iterative S-expression source-printer worklist.
func xaFmtSrcPushRevElems(relems any, mode any, stk any) any {
	if (relems == nil) {
		return stk
	} else {
		itm := alHead(relems)
		nxt := alTail(relems)
		s1 := alCons(alCons(1, alCons(mode, itm)), stk)
		if (nxt == nil) {
			return s1
		} else {
			s2 := alCons(alCons(0, " "), s1)
			return xaFmtSrcPushRevElems(nxt, mode, s2)
		}
	}
}

// Push vector elements separated by spaces onto the iterative source-printer worklist using `vmode`.
func xaFmtSrcPushVecElems(v any, i any, vmode any, stk any) any {
	if (i < 0) {
		return stk
	} else {
		s1 := alCons(alCons(1, alCons(vmode, alVecRef(v, i))), stk)
		s2 := func() any { if (i > 0) { return alCons(alCons(0, " "), s1) }; return s1 }()
		return xaFmtSrcPushVecElems(v, (i - 1), vmode, s2)
	}
}

// Push an improper dotted-pair tail (` . <tail>`) onto the iterative source-printer worklist.
func xaFmtSrcPairTail(tail any, mode any, stk any) any {
	if (tail == nil) {
		return stk
	} else {
		s1 := alCons(alCons(1, alCons(mode, tail)), stk)
		return alCons(alCons(0, " . "), s1)
	}
}

// Collect a list spine in reverse order with element count and terminating tail, stopping before embedded
// `__xa_vec_lit` forms (and before dotted `unquote`/`unquote-splicing`/`quasiquote` tails inside quasiquote).
func xaFmtSrcCollectList(cur any, mode any, acc any, cnt any) any {
	if (pairp(cur) == nil) {
		return []any{acc, cur, cnt}
	} else if alTruthy(xaFmtSrcIsVeclitP(cur)) {
		return []any{acc, cur, cnt}
	} else if ((mode >= 10) && (cnt > 0) && alTruthy(xaFmtSrcIsQqFormP(cur))) {
		return []any{acc, cur, cnt}
	} else {
		return xaFmtSrcCollectList(alTail(cur), mode, alCons(alHead(cur), acc), (cnt + 1))
	}
}

// Compute `(m0 m1 m2)` child modes for a list pair, mirroring `xa-nvl-modes` / `xa-nvl-visit-qq-pair` so
// code-position `(quote <f64>)` unquotes only in true code mode (never inside quotes, quasiquotes, or `case` keys).
func xaFmtSrcListModes(mode any, item any) any {
	hd := alHead(item)
	tl := alTail(item)
	hn := func() any { if symbolp(hd) { return stringDowncase(alStr(hd)) }; return "" }()
	if (mode >= 10) {
		if ((alEqual(hn, "unquote") || alEqual(hn, "unquote-splicing")) &&
			pairp(tl) &&
			(alTail(tl) == nil)) {
			nk := func() any { if alEqual(mode, 10) { return 1 }; return (mode - 1) }()
			return []any{1, nk, nk}
		} else if (alEqual(hn, "quasiquote") && pairp(tl) && (alTail(tl) == nil)) {
			return []any{1, (mode + 1), (mode + 1)}
		} else {
			return []any{mode, mode, mode}
		}
	} else if alEqual(mode, 4) {
		return []any{4, 4, 4}
	} else if alEqual(mode, 6) {
		return []any{6, 6, 6}
	} else if alEqual(mode, 5) {
		return []any{6, 1, 1}
	} else if alEqual(hn, "quote") {
		return []any{1, 4, 4}
	} else if alEqual(hn, "quasiquote") {
		return []any{1, 10, 10}
	} else if alEqual(hn, "case") {
		return []any{1, 1, 5}
	} else {
		return []any{1, 1, 1}
	}
}

// Render a pair form as `#(...)`, `'datum` (unquoting f64 only in true code mode), or a proper/dotted list.
func xaFmtSrcPair(item any, mode any, stk any, out any, lp any, rp any) any {
	if alTruthy(xaFmtSrcIsVeclitP(item)) {
		elems := alTail(item)
		if (elems == nil) {
			return xaFmtSrcLoop(stk, alCons("#()", out), lp, rp)
		} else {
			s1 := alCons(alCons(0, rp), stk)
			s2 := xaFmtSrcPushRevElems(reverse(elems), xaFmtSrcVecMode(mode), s1)
			return xaFmtSrcLoop(s2, alCons(alCat("#", lp), out), lp, rp)
		}
	} else if alTruthy(xaStdIsQuoteForm(item)) {
		qval := nth(1, item)
		if (alEqual(mode, 1) && f64p(qval)) {
			return xaFmtSrcLoop(stk, alCons(xaFmtSrcF64(qval), out), lp, rp)
		} else {
			return xaFmtSrcLoop(alCons(alCons(1, alCons(4, qval)), stk), alCons("'", out), lp, rp)
		}
	} else {
		col := xaFmtSrcCollectList(item, mode, nil, 0)
		relems := nth(0, col)
		tail := nth(1, col)
		cnt := nth(2, col)
		ms := xaFmtSrcListModes(mode, item)
		m0 := nth(0, ms)
		m1 := nth(1, ms)
		m2 := nth(2, ms)
		s1 := alCons(alCons(0, rp), stk)
		s2 := xaFmtSrcPairTail(tail, m2, s1)
		s3 := xaFmtSrcPushRevModes(relems, (cnt - 1), m0, m1, m2, s2)
		return xaFmtSrcLoop(s3, alCons(lp, out), lp, rp)
	}
}

// Iterative stack-based S-expression printer turning expanded AST values back into valid Alien source text.
func xaFmtSrcLoop(stk any, out any, lp any, rp any) any {
	if (stk == nil) {
		return xaStdJoinRev(out)
	} else {
		top := alHead(stk)
		rem := alTail(stk)
		tag := alHead(top)
		if alEqual(tag, 0) {
			return xaFmtSrcLoop(rem, alCons(alTail(top), out), lp, rp)
		} else {
			payload := alTail(top)
			mode := alHead(payload)
			item := alTail(payload)
			if (item == nil) {
				return xaFmtSrcLoop(rem, alCons("nil", out), lp, rp)
			} else if symbolp(item) {
				return xaFmtSrcLoop(rem, alCons(xaStdSymRepr(alStr(item)), out), lp, rp)
			} else if f64p(item) {
				return xaFmtSrcLoop(rem, alCons(xaFmtSrcF64(item), out), lp, rp)
			} else if numberp(item) {
				return xaFmtSrcLoop(rem, alCons(alStr(item), out), lp, rp)
			} else if stringp(item) {
				return xaFmtSrcLoop(rem, alCons(xaStdEscapeStr(item), out), lp, rp)
			} else if vecp(item) {
				n := alLen(item)
				if alEqual(n, 0) {
					return xaFmtSrcLoop(rem, alCons("#()", out), lp, rp)
				} else {
					s1 := alCons(alCons(0, rp), rem)
					s2 := xaFmtSrcPushVecElems(item, (n - 1), xaFmtSrcVecMode(mode), s1)
					return xaFmtSrcLoop(s2, alCons(alCat("#", lp), out), lp, rp)
				}
			} else if pairp(item) {
				return xaFmtSrcPair(item, mode, rem, out, lp, rp)
			} else {
				return xaFmtSrcLoop(rem, alCons(formatSexp(item), out), lp, rp)
			}
		}
	}
}

// Format a sequence of top-level expanded forms separated by blank lines into a source program string.
func xaFmtSrcProgLoop(forms any, acc any, lp any, rp any) any {
	if (forms == nil) {
		return xaStdJoinRev(alCons("\n", acc))
	} else {
		job := alCons(1, alCons(1, alHead(forms)))
		fstr := xaFmtSrcLoop([]any{job}, nil, lp, rp)
		nxt := alTail(forms)
		if (nxt == nil) {
			return xaFmtSrcProgLoop(nxt, alCons(fstr, acc), lp, rp)
		} else {
			return xaFmtSrcProgLoop(nxt, alCons("\n\n", alCons(fstr, acc)), lp, rp)
		}
	}
}

// Record `<mod>/<sym>` entries from a module `(export ...)` clause into the unit's exported-symbol AVL set.
func xaXaoAddModExps(mname any, syms any, acc any) any {
	if (pairp(syms) == nil) {
		return acc
	} else {
		s := alHead(syms)
		if symbolp(s) {
			return xaXaoAddModExps(
				mname,
				alTail(syms),
				xaAvlPut(alCat(mname, alCat("/", stringDowncase(alStr(s)))), true, acc),
			)
		} else {
			return xaXaoAddModExps(mname, alTail(syms), acc)
		}
	}
}

// Scan a `(module <name> ...)` body for `(export ...)` clauses to determine which macros are exported.
func xaXaoScanModExps(mname any, body any, acc any) any {
	if (pairp(body) == nil) {
		return acc
	} else {
		f := alHead(body)
		if (pairp(f) && symbolp(alHead(f)) && alEqual(stringDowncase(alStr(alHead(f))), "export")) {
			return xaXaoScanModExps(mname, alTail(body), xaXaoAddModExps(mname, alTail(f), acc))
		} else {
			return xaXaoScanModExps(mname, alTail(body), acc)
		}
	}
}

// Collect all exported `<mod>/<sym>` names across every `(module ...)` block in a compilation unit.
func xaXaoUnitModExports(forms any, acc any) any {
	if (pairp(forms) == nil) {
		return acc
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			alEqual(stringDowncase(alStr(alHead(f))), "module") &&
			pairp(alTail(f)) &&
			symbolp(nth(1, f))) {
			return xaXaoUnitModExports(
				alTail(forms),
				xaXaoScanModExps(stringDowncase(alStr(nth(1, f))), alTail(alTail(f)), acc),
			)
		} else {
			return xaXaoUnitModExports(alTail(forms), acc)
		}
	}
}

// Build the per-unit mangling map (`name -> __xam_p<uid>_<name>`) for pure private helpers (`def-`/`defun-local`).
func xaXaoCollectPrivRmap(forms any, uid any, rmap any) any {
	if (pairp(forms) == nil) {
		return rmap
	} else {
		f := alHead(forms)
		fn := func() any { if (pairp(f) && alTruthy(xaProperListP(f)) && symbolp(alHead(f)) && (xaListLen(f) >= 4)) { return xaDefHdrName(nth(1, f)) }; return nil }()
		if (!(fn == nil)) {
			hn := stringDowncase(alStr(alHead(f)))
			if (alEqual(hn, "def-") || alEqual(hn, "defun-local")) {
				sig := xaSplitDefunSig(alTail(alTail(alTail(f))))
				nm := stringDowncase(alStr(fn))
				if alTruthy(nth(2, sig)) {
					return xaXaoCollectPrivRmap(alTail(forms), uid, rmap)
				} else {
					mangled := alSym(alCat("__xam_p", alCat(alStr(uid), alCat("_", nm))))
					return xaXaoCollectPrivRmap(alTail(forms), uid, xaAvlPut(nm, mangled, rmap))
				}
			} else {
				return xaXaoCollectPrivRmap(alTail(forms), uid, rmap)
			}
		} else {
			return xaXaoCollectPrivRmap(alTail(forms), uid, rmap)
		}
	}
}

// CPS helper alpha-renaming elements of a proper or dotted list during cross-unit XAO macro prelude mangling.
func xaXaoArwList(xs any, rmap any, lex any, kstk any) any {
	if (xs == nil) {
		return xaXaoArwCo(nil, kstk)
	} else if pairp(xs) {
		return xaXaoArwEv(alHead(xs), rmap, lex, alCons([]any{0, nil, alTail(xs), rmap, lex}, kstk))
	} else {
		return xaXaoArwEv(xs, rmap, lex, kstk)
	}
}

// Element-by-element XAO alpha-renamer for `__xa_vec_lit` inside quasiquote templates.
func xaXaoArwQqVec(xs any, depth any, rmap any, lex any, kstk any) any {
	if (pairp(xs) == nil) {
		return xaXaoArwCo(xs, kstk)
	} else {
		return xaXaoArwQq(alHead(xs), depth, rmap, lex, alCons([]any{14, alTail(xs), depth, rmap, lex}, kstk))
	}
}

// CPS helper alpha-renaming only unquoted expressions inside `quasiquote` templates for XAO macro preludes.
func xaXaoArwQq(form any, depth any, rmap any, lex any, kstk any) any {
	if (pairp(form) == nil) {
		return xaXaoArwCo(form, kstk)
	} else {
		hd := alHead(form)
		tl := alTail(form)
		if (symbolp(hd) && alEqual(stringDowncase(alStr(hd)), "__xa_vec_lit")) {
			return xaXaoArwQqVec(tl, depth, rmap, lex, alCons([]any{4, hd}, kstk))
		} else if (symbolp(hd) &&
			(alEqual(stringDowncase(alStr(hd)), "unquote") ||
				alEqual(stringDowncase(alStr(hd)), "unquote-splicing")) &&
			pairp(tl) &&
			(alTail(tl) == nil)) {
			if alEqual(depth, 0) {
				return xaXaoArwEv(alHead(tl), rmap, lex, alCons([]any{5, hd}, kstk))
			} else {
				return xaXaoArwQq(alHead(tl), (depth - 1), rmap, lex, alCons([]any{5, hd}, kstk))
			}
		} else if (symbolp(hd) &&
			alEqual(stringDowncase(alStr(hd)), "quasiquote") &&
			pairp(tl) &&
			(alTail(tl) == nil)) {
			return xaXaoArwQq(alHead(tl), (depth + 1), rmap, lex, alCons([]any{5, hd}, kstk))
		} else {
			return xaXaoArwQq(hd, depth, rmap, lex, alCons([]any{3, tl, depth, rmap, lex}, kstk))
		}
	}
}

// CPS helper alpha-renaming `let`/`let*`/`par-let` binding RHSs and bodies while respecting lexical shadowing.
func xaXaoArwLetStep(hd any, nd any, td any, body any, blex any, isSt any, olex any, rmap any, kstk any) any {
	if (td == nil) {
		return xaXaoArwList(body, rmap, blex, alCons([]any{1, []any{hd, reverse(nd)}}, kstk))
	} else {
		b0 := alHead(td)
		nlex := func() any { if alTruthy(isSt) { return blex }; return olex }()
		if (pairp(b0) && pairp(alTail(b0)) && (alTail(alTail(b0)) == nil)) {
			return xaXaoArwEv(
				nth(1, b0),
				rmap,
				nlex,
				alCons([]any{
					2,
					hd,
					nd,
					alTail(td),
					body,
					alHead(b0),
					xaUmacBindOneAvl(alHead(b0), blex),
					isSt,
					olex,
					rmap,
				}, kstk),
			)
		} else if (pairp(b0) && (alTail(b0) == nil)) {
			return xaXaoArwLetStep(
				hd,
				alCons(b0, nd),
				alTail(td),
				body,
				xaUmacBindOneAvl(alHead(b0), blex),
				isSt,
				olex,
				rmap,
				kstk,
			)
		} else if symbolp(b0) {
			return xaXaoArwLetStep(
				hd,
				alCons(b0, nd),
				alTail(td),
				body,
				xaUmacBindOneAvl(b0, blex),
				isSt,
				olex,
				rmap,
				kstk,
			)
		} else {
			return xaXaoArwList(body, rmap, blex, alCons([]any{1, []any{hd, xaAppendFast(reverse(nd), td)}}, kstk))
		}
	}
}

// CPS helper alpha-renaming `case` clause bodies while leaving datum heads untouched.
func xaXaoArwCase(cls any, rmap any, lex any, kstk any) any {
	if (pairp(cls) == nil) {
		return xaXaoArwCo(cls, kstk)
	} else {
		cl := alHead(cls)
		if pairp(cl) {
			return xaXaoArwList(
				alTail(cl),
				rmap,
				lex,
				alCons([]any{6, nil, alTail(cls), alHead(cl), rmap, lex}, kstk),
			)
		} else {
			return xaXaoArwCo(cls, kstk)
		}
	}
}

// CPS helper alpha-renaming `match`/`recv-match` clauses while shadowing pattern-bound variables.
func xaXaoArwMatchCl(cl any, done any, rest any, isrecv any, rmap any, lex any, kstk any) any {
	if ((pairp(cl) == nil) || (pairp(alTail(cl)) == nil)) {
		return xaXaoArwCo(cl, alCons([]any{8, done, rest, isrecv, rmap, lex}, kstk))
	} else {
		pat := alHead(cl)
		crem := alTail(cl)
		if (alTruthy(isrecv) &&
			pairp(pat) &&
			symbolp(alHead(pat)) &&
			alEqual(stringDowncase(alStr(alHead(pat))), ":after") &&
			pairp(alTail(pat))) {
			return xaXaoArwEv(
				nth(1, pat),
				rmap,
				lex,
				alCons([]any{9, done, rest, alHead(pat), crem, isrecv, rmap, lex}, kstk),
			)
		} else {
			nlex := xaUmacClausePatLexAvl(pat, lex)
			return xaXaoArwList(crem, rmap, nlex, alCons([]any{7, done, rest, pat, isrecv, rmap, lex}, kstk))
		}
	}
}

// CPS-style AST alpha-renamer substituting unit-mangled `__xam_p<uid>_<name>` helper names across macro/helper bodies.
func xaXaoArwEv(expr any, rmap any, lex any, kstk any) any {
	if symbolp(expr) {
		sn := stringDowncase(alStr(expr))
		if (xaAvlGet(sn, lex) == nil) {
			hit := xaAvlGet(sn, rmap)
			return xaXaoArwCo(func() any { if (hit == nil) { return expr }; return alTail(hit) }(), kstk)
		} else {
			return xaXaoArwCo(expr, kstk)
		}
	} else if (pairp(expr) == nil) {
		return xaXaoArwCo(expr, kstk)
	} else if (symbolp(alHead(expr)) == nil) {
		return xaXaoArwList(expr, rmap, lex, kstk)
	} else {
		hd := alHead(expr)
		args := alTail(expr)
		hn := stringDowncase(alStr(alHead(expr)))
		if (alEqual(hn, "quote") || alEqual(hn, "__xa_vec_lit")) {
			return xaXaoArwCo(expr, kstk)
		} else if (alEqual(hn, "quasiquote") && pairp(args) && (alTail(args) == nil)) {
			return xaXaoArwQq(alHead(args), 0, rmap, lex, alCons([]any{5, hd}, kstk))
		} else if ((alEqual(hn, "let") || alEqual(hn, "par-let") || alEqual(hn, "let*")) && pairp(args)) {
			if pairp(alHead(args)) {
				return xaXaoArwLetStep(hd, nil, alHead(args), alTail(args), lex, alEqual(hn, "let*"), lex, rmap, kstk)
			} else {
				return xaXaoArwList(alTail(args), rmap, lex, alCons([]any{1, []any{hd, alHead(args)}}, kstk))
			}
		} else if ((alEqual(hn, "bind") || alEqual(hn, "mv-let")) && pairp(args) && pairp(alTail(args))) {
			nlex := xaUmacBindPsAvl(alHead(args), lex)
			return xaXaoArwEv(
				nth(1, args),
				rmap,
				lex,
				alCons([]any{10, hd, alHead(args), alTail(alTail(args)), rmap, nlex}, kstk),
			)
		} else if (alEqual(hn, "lambda") && pairp(args)) {
			nlex := xaUmacBindPsAvl(alHead(args), lex)
			return xaXaoArwList(alTail(args), rmap, nlex, alCons([]any{1, []any{hd, alHead(args)}}, kstk))
		} else if (alEqual(hn, "case") && pairp(args)) {
			return xaXaoArwEv(alHead(args), rmap, lex, alCons([]any{11, hd, alTail(args), rmap, lex}, kstk))
		} else if (alEqual(hn, "match") && pairp(args)) {
			return xaXaoArwEv(alHead(args), rmap, lex, alCons([]any{12, hd, alTail(args), rmap, lex}, kstk))
		} else if alEqual(hn, "recv-match") {
			if pairp(args) {
				return xaXaoArwMatchCl(
					alHead(args),
					nil,
					alTail(args),
					true,
					rmap,
					lex,
					alCons([]any{1, []any{hd}}, kstk),
				)
			} else {
				return xaXaoArwCo(expr, kstk)
			}
		} else {
			hit := func() any { if (xaAvlGet(hn, lex) == nil) { return xaAvlGet(hn, rmap) }; return nil }()
			nhd := func() any { if (hit == nil) { return hd }; return alTail(hit) }()
			return xaXaoArwList(args, rmap, lex, alCons([]any{1, []any{nhd}}, kstk))
		}
	}
}

// Continuation dispatcher for the CPS XAO macro-prelude alpha-renamer.
func xaXaoArwCo(val any, kstk any) any {
	if (kstk == nil) {
		return val
	} else {
		fr := alHead(kstk)
		rem := alTail(kstk)
		k := alHead(fr)
		if alEqual(k, 0) {
			nd := alCons(val, nth(1, fr))
			td := nth(2, fr)
			if (td == nil) {
				return xaXaoArwCo(reverse(nd), rem)
			} else if pairp(td) {
				return xaXaoArwEv(
					alHead(td),
					nth(3, fr),
					nth(4, fr),
					alCons([]any{0, nd, alTail(td), nth(3, fr), nth(4, fr)}, rem),
				)
			} else {
				return xaXaoArwEv(td, nth(3, fr), nth(4, fr), alCons([]any{13, reverse(nd)}, rem))
			}
		} else if alEqual(k, 1) {
			return xaXaoArwCo(xaAppendFast(nth(1, fr), val), rem)
		} else if alEqual(k, 2) {
			return xaXaoArwLetStep(
				nth(1, fr),
				alCons([]any{nth(5, fr), val}, nth(2, fr)),
				nth(3, fr),
				nth(4, fr),
				nth(6, fr),
				nth(7, fr),
				nth(8, fr),
				nth(9, fr),
				rem,
			)
		} else if alEqual(k, 3) {
			return xaXaoArwQq(nth(1, fr), nth(2, fr), nth(3, fr), nth(4, fr), alCons([]any{4, val}, rem))
		} else if alEqual(k, 4) {
			return xaXaoArwCo(alCons(nth(1, fr), val), rem)
		} else if alEqual(k, 5) {
			return xaXaoArwCo([]any{nth(1, fr), val}, rem)
		} else if alEqual(k, 6) {
			nd := alCons(alCons(nth(3, fr), val), nth(1, fr))
			td := nth(2, fr)
			if (pairp(td) == nil) {
				return xaXaoArwCo(reverse(nd), rem)
			} else {
				cl := alHead(td)
				if pairp(cl) {
					return xaXaoArwList(
						alTail(cl),
						nth(4, fr),
						nth(5, fr),
						alCons([]any{6, nd, alTail(td), alHead(cl), nth(4, fr), nth(5, fr)}, rem),
					)
				} else {
					return xaXaoArwCo(xaAppendFast(reverse(nd), td), rem)
				}
			}
		} else if alEqual(k, 7) {
			nd := alCons(alCons(nth(3, fr), val), nth(1, fr))
			td := nth(2, fr)
			if (pairp(td) == nil) {
				return xaXaoArwCo(reverse(nd), rem)
			} else {
				return xaXaoArwMatchCl(alHead(td), nd, alTail(td), nth(4, fr), nth(5, fr), nth(6, fr), rem)
			}
		} else if alEqual(k, 8) {
			nd := alCons(val, nth(1, fr))
			td := nth(2, fr)
			if (pairp(td) == nil) {
				return xaXaoArwCo(reverse(nd), rem)
			} else {
				return xaXaoArwMatchCl(alHead(td), nd, alTail(td), nth(3, fr), nth(4, fr), nth(5, fr), rem)
			}
		} else if alEqual(k, 9) {
			return xaXaoArwList(
				nth(4, fr),
				nth(6, fr),
				nth(7, fr),
				alCons([]any{7, nth(1, fr), nth(2, fr), []any{nth(3, fr), val}, nth(5, fr), nth(6, fr), nth(7, fr)}, rem),
			)
		} else if alEqual(k, 10) {
			return xaXaoArwList(
				nth(3, fr),
				nth(4, fr),
				nth(5, fr),
				alCons([]any{1, []any{nth(1, fr), nth(2, fr), val}}, rem),
			)
		} else if alEqual(k, 11) {
			return xaXaoArwCase(nth(2, fr), nth(3, fr), nth(4, fr), alCons([]any{1, []any{nth(1, fr), val}}, rem))
		} else if alEqual(k, 12) {
			cls := nth(2, fr)
			if pairp(cls) {
				return xaXaoArwMatchCl(
					alHead(cls),
					nil,
					alTail(cls),
					nil,
					nth(3, fr),
					nth(4, fr),
					alCons([]any{1, []any{nth(1, fr), val}}, rem),
				)
			} else {
				return xaXaoArwCo([]any{nth(1, fr), val}, rem)
			}
		} else if alEqual(k, 14) {
			return xaXaoArwQqVec(nth(1, fr), nth(2, fr), nth(3, fr), nth(4, fr), alCons([]any{4, val}, rem))
		} else {
			return xaXaoArwCo(xaXaoAppendDotted(nth(1, fr), val), rem)
		}
	}
}

// Prepend a proper list prefix onto an arbitrary (possibly dotted) tail.
func xaXaoAppendDotted(xs any, tl any) any {
	return xaXaoRevDotted(reverse(xs), tl)
}

// Tail-recursive helper reversing a prefix onto a possibly improper tail.
func xaXaoRevDotted(rxs any, acc any) any {
	if (rxs == nil) {
		return acc
	} else {
		return xaXaoRevDotted(alTail(rxs), alCons(alHead(rxs), acc))
	}
}

// Alpha-rename a sequence of expressions under a unit's mangling map and lexical scope.
func xaXaoArwExprs(exprs any, rmap any, lex any, acc any) any {
	if (exprs == nil) {
		return reverse(acc)
	} else {
		return xaXaoArwExprs(alTail(exprs), rmap, lex, alCons(xaXaoArwEv(alHead(exprs), rmap, lex, nil), acc))
	}
}

// Alpha-rename refinement-predicate expressions inside a parameter list while preserving dotted tails.
func xaXaoArwParamsLoop(ps any, rmap any, lex any, acc any) any {
	if (pairp(ps) == nil) {
		if (ps == nil) {
			return reverse(acc)
		} else {
			return xaXaoAppendDotted(reverse(acc), ps)
		}
	} else {
		p := alHead(ps)
		if (pairp(p) && pairp(alTail(p)) && pairp(alTail(alTail(p)))) {
			np := []any{alHead(p), nth(1, p), xaXaoArwEv(nth(2, p), rmap, lex, nil)}
			return xaXaoArwParamsLoop(alTail(ps), rmap, lex, alCons(np, acc))
		} else {
			return xaXaoArwParamsLoop(alTail(ps), rmap, lex, alCons(p, acc))
		}
	}
}

// Alpha-rename a return-type refinement predicate (with `result` shadowed).
func xaXaoArwRet(rt any, rmap any, lex any) any {
	if alTruthy(xaUmacRetRefP(rt)) {
		return []any{alHead(rt), xaXaoArwEv(nth(1, rt), rmap, xaAvlPut("result", true, lex), nil)}
	} else {
		return rt
	}
}

// Rewrite a unit helper function definition to its mangled `__xam_p<uid>_<name>` symbol and alpha-rename its body.
func xaXaoArwDefForm(f any, rmap any) any {
	if (rmap == nil) {
		return f
	} else {
		hdr := nth(1, f)
		fn := xaDefHdrName(hdr)
		nm := stringDowncase(alStr(fn))
		hit := xaAvlGet(nm, rmap)
		outHd := func() any { if (hit == nil) { return alHead(f) }; return alSym("def") }()
		outHdr := func() any {
			if (hit == nil) {
				return hdr
			} else if pairp(hdr) {
				return alCons(alTail(hit), alTail(hdr))
			} else {
				return alTail(hit)
			}
		}()
		ps := nth(2, f)
		lex := xaUmacBindPsAvl(ps, nil)
		nps := xaXaoArwParamsLoop(ps, rmap, lex, nil)
		sig := xaSplitDefunSig(alTail(alTail(alTail(f))))
		nret := func() any { if alTruthy(alHead(sig)) { return xaXaoArwRet(nth(1, sig), rmap, lex) }; return nil }()
		nbody := xaXaoArwExprs(nth(4, sig), rmap, lex, nil)
		withcap := func() any { if alTruthy(nth(2, sig)) { return alCons(nth(3, sig), nbody) }; return nbody }()
		nrest := func() any { if alTruthy(alHead(sig)) { return alCons(alSym("->"), alCons(nret, withcap)) }; return withcap }()
		return alCons(outHd, alCons(outHdr, alCons(nps, nrest)))
	}
}

// Alpha-rename a `defmacro` body so references to unit helpers target their mangled prelude copies.
func xaXaoArwMacForm(mf any, rmap any) any {
	if (rmap == nil) {
		return mf
	} else {
		ps := nth(2, mf)
		lex := xaUmacBindPsAvl(ps, nil)
		nbody := xaXaoArwExprs(alTail(alTail(alTail(mf))), rmap, lex, nil)
		return alCons(alSym("defmacro"), alCons(nth(1, mf), alCons(ps, nbody)))
	}
}

// Check whether a `defmacro` is globally visible (top-level or explicitly exported from its `module`).
func xaXaoMacExportedP(mf any, modExps any) any {
	mnm := stringDowncase(alStr(nth(1, mf)))
	sl := stringFind(mnm, "/", 0)
	if (sl < 0) {
		return true
	} else {
		return (!(xaAvlGet(mnm, modExps) == nil))
	}
}

// Build the mangling map (`name -> __xam_p<uid>_<name>`) for pure public functions across XAO units.
func xaXaoCollectPubRmap(forms any, uid any, rmap any) any {
	if (pairp(forms) == nil) {
		return rmap
	} else {
		f := alHead(forms)
		fn := func() any { if (pairp(f) && alTruthy(xaProperListP(f)) && symbolp(alHead(f)) && (xaListLen(f) >= 4)) { return xaDefHdrName(nth(1, f)) }; return nil }()
		if (!(fn == nil)) {
			hn := stringDowncase(alStr(alHead(f)))
			if (alEqual(hn, "def") || alEqual(hn, "defun")) {
				sig := xaSplitDefunSig(alTail(alTail(alTail(f))))
				nm := stringDowncase(alStr(fn))
				if alTruthy(nth(2, sig)) {
					return xaXaoCollectPubRmap(alTail(forms), uid, rmap)
				} else {
					mangled := alSym(alCat("__xam_p", alCat(alStr(uid), alCat("_", nm))))
					return xaXaoCollectPubRmap(alTail(forms), uid, xaAvlPut(nm, mangled, rmap))
				}
			} else {
				return xaXaoCollectPubRmap(alTail(forms), uid, rmap)
			}
		} else {
			return xaXaoCollectPubRmap(alTail(forms), uid, rmap)
		}
	}
}

// Copy entries for `ks` from one AVL map into another.
func xaXaoMergeAvlKeys(ks any, src any, dst any) any {
	if (ks == nil) {
		return dst
	} else {
		k := alHead(ks)
		hit := xaAvlGet(k, src)
		return xaXaoMergeAvlKeys(
			alTail(ks),
			src,
			func() any { if (hit == nil) { return dst }; return xaAvlPut(k, alTail(hit), dst) }(),
		)
	}
}

// Overlay a unit's private mangling map on top of the shared public mangling map.
func xaXaoMergeAvl(over any, base any) any {
	if (over == nil) {
		return base
	} else {
		return xaXaoMergeAvlKeys(xaAvlKeysStk([]any{over}, nil), over, base)
	}
}

// Partition a unit's forms into module-private macros, exported macros, and non-macro forms.
func xaXaoSplitUnitMacs(forms any, modExps any, privMacs any, expMacs any, otherForms any) any {
	if (forms == nil) {
		return []any{reverse(privMacs), reverse(expMacs), reverse(otherForms)}
	} else {
		f := alHead(forms)
		if (alTruthy(xaUmacFormIsDefmacroP(f)) &&
			alTruthy(xaProperListP(f)) &&
			(xaListLen(f) >= 4) &&
			symbolp(nth(1, f))) {
			if alTruthy(xaXaoMacExportedP(f, modExps)) {
				return xaXaoSplitUnitMacs(alTail(forms), modExps, privMacs, alCons(f, expMacs), otherForms)
			} else {
				return xaXaoSplitUnitMacs(alTail(forms), modExps, alCons(f, privMacs), expMacs, otherForms)
			}
		} else {
			return xaXaoSplitUnitMacs(alTail(forms), modExps, privMacs, expMacs, alCons(f, otherForms))
		}
	}
}

// Filter a form list down to `defmacro` forms whose names appear in `mset`.
func xaXaoPickMsetMacs(forms any, mset any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		if (alTruthy(xaUmacFormIsDefmacroP(f)) &&
			pairp(alTail(f)) &&
			symbolp(nth(1, f)) &&
			(!(xaAvlGet(stringDowncase(alStr(nth(1, f))), mset) == nil))) {
			return xaXaoPickMsetMacs(alTail(forms), mset, alCons(f, acc))
		} else {
			return xaXaoPickMsetMacs(alTail(forms), mset, acc)
		}
	}
}

// Iteratively expand a fixed subset (`base-mset`) of macros in sandbox waves until none of them remain active.
// !caps: !jit
func xaXaoRunBaseWaves(forms any, baseMset any, startId any, passNum any, allowPre any, left any) any {
	actMacs := xaXaoPickMsetMacs(forms, baseMset, nil)
	if (actMacs == nil) {
		return alCons(true, forms)
	} else if (passNum >= 16) {
		return alCons(nil, "Macro expansion meta-pass limit exceeded (max 16)")
	} else {
		col := xaUmacCollectMacros(actMacs, nil, nil)
		allMset := alHead(col)
		macs := alTail(col)
		hm := xaUmacIndexHelpersIn(forms, nil, nil, allowPre)
		sp := xaUmacSplitReady(macs, allMset, alHead(hm), alTail(hm), nil, nil, alCons(nil, nil), nil)
		ready := nth(0, sp)
		helpers := nth(2, sp)
		if (ready == nil) {
			return alCons(nil, "Macro dependency cycle: no defmacro can compile without expanding another active defmacro")
		} else {
			_xchk1 := xaUmacChkNoXamIn(ready, allowPre)
			_xchk2 := xaUmacChkNoXamIn(helpers, allowPre)
			pmInfo := xaModFindPrivmeta(forms, nil, nil, nil, nil)
			privmap := nth(1, pmInfo)
			hasauth := nth(2, pmInfo)
			authcounts := func() any { if alTruthy(hasauth) { return nth(3, pmInfo) }; return nil }()
			preMset := func() any { if alTruthy(allowPre) { return xaXaoBeforeSepMacs(forms, nil) }; return nil }()
			crMacs := xaUmacCompileReady(ready, 0, nil, nil, nil, nil, privmap, hasauth, authcounts, preMset, nil)
			macFns := alHead(crMacs)
			forms2 := func() any { if alTruthy(hasauth) { return xaModUpdatePrivmeta(forms, alTail(crMacs), nil) }; return forms }()
			walker := xaStdParseLisp(xaUmacWalkerSrc())
			bundle := xaAppendFast(helpers, xaAppendFast(macFns, walker))
			rset := xaUmacReadySet(ready, nil)
			part := xaUmacPartition(forms2, rset, 0, nil, nil)
			smgs := xaUmacMgUniqLoop([]any{forms}, nil, nil)
			bres := xaUmacExecBatches(bundle, alTail(part), startId, 0, nil, true, 512, left, rset, smgs)
			if (alHead(bres) == nil) {
				return bres
			} else {
				bo := alTail(bres)
				nforms := xaUmacSpliceSkel(alHead(part), nth(0, bo), nil)
				nid := nth(1, bo)
				return xaXaoRunBaseWaves(nforms, baseMset, nid, (passNum + 1), allowPre, nth(3, bo))
			}
		}
	}
}

// Expand module-private macros inside their defining XAO unit before exporting the unit's macros to sibling units.
// !caps: !jit
func xaXaoExpandPrivModMacs(um any, modExps any) any {
	sp := xaXaoSplitUnitMacs(um, modExps, nil, nil, nil)
	pmacs := nth(0, sp)
	emacs := nth(1, sp)
	others := nth(2, sp)
	if (pmacs == nil) {
		return um
	} else {
		pmset := alHead(xaUmacCollectMacros(pmacs, nil, nil))
		if (alOr(xaUmacMentionsAny(emacs, pmset), func() any { return xaUmacMentionsAny(others, pmset) }) == nil) {
			return um
		} else {
			startId := (xaUmacMaxMgLoop([]any{um}, 0) + 1)
			comb := xaAppendFast(pmacs, alCons([]any{alSym("__xa_xao_unit_sep__")}, xaAppendFast(others, emacs)))
			res := xaXaoRunBaseWaves(comb, pmset, startId, 0, nil, xaUmacTotalFuel())
			if (alHead(res) == nil) {
				panic(alCat("Macro expansion error: ", alTail(res)))
			} else {
				newAfter := xaXaoAfterSep(alTail(res))
				return xaAppendFast(pmacs, newAfter)
			}
		}
	}
}

// Index one XAO unit's mangled `def`/`struct`/`data` helpers and raw alias metadata for cross-unit macro prelude construction.
func xaXaoIndexUnitHelpers(forms any, uid any, rmap any, hmap any, tmap any, privRaw any, pubRaw any) any {
	if (forms == nil) {
		return []any{hmap, tmap, alCons(privRaw, pubRaw)}
	} else {
		f := alHead(forms)
		if (pairp(f) && alTruthy(xaProperListP(f)) && symbolp(alHead(f)) && pairp(alTail(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if ((alEqual(hn, "def") ||
					alEqual(hn, "defun") ||
					alEqual(hn, "def-") ||
					alEqual(hn, "defun-local")) &&
				(xaListLen(f) >= 4) &&
				(!(xaDefHdrName(nth(1, f)) == nil))) {
				sig := xaSplitDefunSig(alTail(alTail(alTail(f))))
				if alTruthy(nth(2, sig)) {
					return xaXaoIndexUnitHelpers(alTail(forms), uid, rmap, hmap, tmap, privRaw, pubRaw)
				} else {
					origNm := stringDowncase(alStr(xaDefHdrName(nth(1, f))))
					isPub := (alEqual(hn, "def") || alEqual(hn, "defun"))
					isModPriv := ((isPub == nil) && (stringFind(origNm, "/", 0) >= 0))
					nf := xaXaoArwDefForm(f, rmap)
					nfn := xaDefHdrName(nth(1, nf))
					nm := stringDowncase(alStr(nfn))
					entry := []any{uid, origNm, nth(2, f), nfn}
					pr1 := func() any { if (alTruthy(isPub) || alTruthy(isModPriv)) { return privRaw }; return xaAvlPut(alCat(alStr(uid), alCat(":", origNm)), entry, privRaw) }()
					pu1 := func() any { if alTruthy(isPub) { return xaAvlPut(origNm, entry, pubRaw) }; return pubRaw }()
					return xaXaoIndexUnitHelpers(
						alTail(forms),
						uid,
						rmap,
						xaAvlPut(nm, alCons(uid, nf), hmap),
						tmap,
						pr1,
						pu1,
					)
				}
			} else if ((alEqual(hn, "struct") || alEqual(hn, "defstruct")) &&
				(symbolp(nth(1, f)) || (pairp(nth(1, f)) && symbolp(alHead(nth(1, f)))))) {
				hinfo := xaParseTypeHdr(nth(1, f), "Struct error")
				sn := nth(0, hinfo)
				tpset := xaStrListToAvl(nth(2, hinfo), nil)
				fields := xaMacStructFieldsInWith(f, nil, tpset)
				tagf := alCons(uid, f)
				h1 := xaAvlPut(alCat("make-", sn), tagf, xaAvlPut(alCat(sn, "-p"), tagf, hmap))
				h2 := xaUmacAddStructOps(sn, fields, tagf, h1)
				t1 := xaAvlPut(sn, tagf, tmap)
				return xaXaoIndexUnitHelpers(alTail(forms), uid, rmap, h2, t1, privRaw, pubRaw)
			} else if (alEqual(hn, "data") &&
				(xaListLen(f) >= 3) &&
				(symbolp(nth(1, f)) || (pairp(nth(1, f)) && symbolp(alHead(nth(1, f)))))) {
				hinfo := xaParseTypeHdr(nth(1, f), "Data error")
				tn := nth(0, hinfo)
				tagf := alCons(uid, f)
				h1 := xaAvlPut(alCat(tn, "-p"), tagf, hmap)
				h2 := xaUmacAddDataOps(alTail(alTail(f)), tagf, h1)
				t1 := xaAvlPut(tn, tagf, tmap)
				return xaXaoIndexUnitHelpers(alTail(forms), uid, rmap, h2, t1, privRaw, pubRaw)
			} else if (alEqual(hn, "type") &&
				alEqual(xaListLen(f), 3) &&
				(symbolp(nth(1, f)) || (pairp(nth(1, f)) && symbolp(alHead(nth(1, f)))))) {
				hinfo := xaParseTypeHdr(nth(1, f), "Type error")
				tn := nth(0, hinfo)
				tagf := alCons(uid, f)
				t1 := xaAvlPut(tn, tagf, tmap)
				return xaXaoIndexUnitHelpers(alTail(forms), uid, rmap, hmap, t1, privRaw, pubRaw)
			} else {
				return xaXaoIndexUnitHelpers(alTail(forms), uid, rmap, hmap, tmap, privRaw, pubRaw)
			}
		} else {
			return xaXaoIndexUnitHelpers(alTail(forms), uid, rmap, hmap, tmap, privRaw, pubRaw)
		}
	}
}

// Validate and collect exported `defmacro` definitions from one XAO unit with their bodies alpha-renamed.
func xaXaoCollectUnitMacs(forms any, uid any, modExps any, rmap any, mset any, macsAcc any) any {
	if (forms == nil) {
		return alCons(mset, macsAcc)
	} else {
		f := alHead(forms)
		if alTruthy(xaUmacFormIsDefmacroP(f)) {
			if ((xaProperListP(f) == nil) || (xaListLen(f) < 4) || (symbolp(nth(1, f)) == nil)) {
				panic("Malformed defmacro: expected (defmacro name (params...) body...)")
			} else {
				mnm := stringDowncase(alStr(nth(1, f)))
				body := alTail(alTail(alTail(f)))
				if alTruthy(xaUmacReservedP(mnm)) {
					panic(alCat("Cannot define defmacro with reserved name: ", mnm))
				} else if (!(xaAvlGet(mnm, mset) == nil)) {
					panic(alCat("Duplicate defmacro: ", mnm))
				} else if (pairp(alTail(body)) && alTruthy(xaUmacCapSpecP(alHead(body)))) {
					panic(alCat("defmacro must be pure; capability annotations are not allowed on ", mnm))
				} else {
					_pchk := xaUmacParseParamsLoop(nth(2, f), nil, nil, mnm)
					if alTruthy(xaXaoMacExportedP(f, modExps)) {
						nf := xaXaoArwMacForm(f, rmap)
						return xaXaoCollectUnitMacs(
							alTail(forms),
							uid,
							modExps,
							rmap,
							xaAvlPut(mnm, true, mset),
							alCons(alCons(uid, nf), macsAcc),
						)
					} else {
						return xaXaoCollectUnitMacs(alTail(forms), uid, modExps, rmap, mset, macsAcc)
					}
				}
			}
		} else {
			return xaXaoCollectUnitMacs(alTail(forms), uid, modExps, rmap, mset, macsAcc)
		}
	}
}

// Collect global type headers before the macro pass flattens any unit's modules.
func xaXaoPrescanTypes(units any, acc any) any {
	if (units == nil) {
		return acc
	} else {
		return xaXaoPrescanTypes(alTail(units), xaModPrescanTypes(alHead(units), acc))
	}
}

// Convert a list of `(__xa_mod_meta mname exps typs nullaries macs)` records into prelude-safe tuples without internal symbols.
func xaXaoModMetasToEntries(ms any, acc any) any {
	if (ms == nil) {
		return reverse(acc)
	} else {
		m := alHead(ms)
		return xaXaoModMetasToEntries(alTail(ms), alCons(alTail(m), acc))
	}
}

// Merge one unit's extracted module interfaces into the manifest-wide `seed-mods` AVL map, rejecting duplicate module names.
func xaXaoMergeUnitMods(ms any, seen any, acc any) any {
	if (ms == nil) {
		return alCons(seen, acc)
	} else {
		m := alHead(ms)
		mnm := stringDowncase(nth(1, m))
		if (!(xaSbHasP(mnm, seen) == nil)) {
			panic(alCat("Module error: duplicate module ", mnm))
		} else {
			return xaXaoMergeUnitMods(alTail(ms), xaAvlPut(mnm, true, seen), alCons(m, acc))
		}
	}
}

// Prescan every unit in a macro-prelude manifest to collect all `(module ...)` interfaces for cross-unit `(import ...)`.
func xaXaoPrescanMods(units any, seen any, acc any) any {
	if (units == nil) {
		return reverse(acc)
	} else {
		u := alHead(units)
		if alTruthy(xaModHasFormsP(u)) {
			uif := xaModUnitIface(u, nil)
			mr := xaXaoMergeUnitMods(alHead(uif), seen, acc)
			return xaXaoPrescanMods(alTail(units), alHead(mr), alTail(mr))
		} else {
			return xaXaoPrescanMods(alTail(units), seen, acc)
		}
	}
}

// Build a `seed-mods` AVL map containing every sibling module interface except those defined locally in `forms`.
func xaXaoOtherModsForUnit(forms any, allMods any, acc any) any {
	if (allMods == nil) {
		return xaModIfmMods(reverse(acc), nil)
	} else {
		m := alHead(allMods)
		mnm := stringDowncase(nth(1, m))
		if alTruthy(xaXaoUnitDefinesModP(forms, mnm)) {
			return xaXaoOtherModsForUnit(forms, alTail(allMods), acc)
		} else {
			return xaXaoOtherModsForUnit(forms, alTail(allMods), alCons(m, acc))
		}
	}
}

// Check whether `forms` directly declares a top-level `(module <mnm> ...)`.
func xaXaoUnitDefinesModP(forms any, mnm any) any {
	if (forms == nil) {
		return nil
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			alEqual(stringDowncase(alStr(alHead(f))), "module") &&
			pairp(alTail(f)) &&
			symbolp(nth(1, f)) &&
			alEqual(stringDowncase(alStr(nth(1, f))), mnm)) {
			return true
		} else {
			return xaXaoUnitDefinesModP(alTail(forms), mnm)
		}
	}
}

// Pass 1 of XAO macro-prelude extraction: normalize, expand modules and private macros, and collect per-unit/public mangling maps.
// !caps: !jit
func xaXaoPass1Units(units any, uid any, pubRmap any, uinfoAcc any, outerTypes any, outerMods any) any {
	if (units == nil) {
		return alCons(pubRmap, reverse(uinfoAcc))
	} else {
		u0 := xaNormVecLits(alHead(units))
		_chk1 := xaCheckNoInternalSymsOnly(u0)
		_chk2 := xaModChkNestedModimp(u0)
		_chk3 := xaUmacChkNoXamPreOnly(u0)
		hasm := xaModHasFormsP(u0)
		modExps := func() any { if alTruthy(hasm) { return xaXaoUnitModExports(u0, nil) }; return nil }()
		seedMods := func() any { if (alTruthy(hasm) && (!(outerMods == nil))) { return xaXaoOtherModsForUnit(u0, outerMods, nil) }; return nil }()
		um0 := func() any { if alTruthy(hasm) { return xaModEnforcePrivs(xaExpandModulesWithModsOpt(u0, outerTypes, seedMods, nil)) }; return u0 }()
		um := func() any { if alTruthy(hasm) { return xaXaoExpandPrivModMacs(um0, modExps) }; return um0 }()
		privRmap := xaXaoCollectPrivRmap(um, uid, nil)
		pubRmap1 := xaXaoCollectPubRmap(um, uid, pubRmap)
		return xaXaoPass1Units(
			alTail(units),
			(uid + 1),
			pubRmap1,
			alCons([]any{uid, modExps, um, privRmap}, uinfoAcc),
			outerTypes,
			outerMods,
		)
	}
}

// Pass 2 of XAO macro-prelude extraction: index all unit helpers and collect all alpha-renamed exported macros.
func xaXaoPass2Units(uinfos any, pubRmap any, mset any, macsAcc any, hmap any, tmap any, rawPair any, rmapsAcc any) any {
	if (uinfos == nil) {
		return []any{reverse(macsAcc), hmap, tmap, rawPair, rmapsAcc}
	} else {
		ui := alHead(uinfos)
		uid := nth(0, ui)
		modExps := nth(1, ui)
		um := nth(2, ui)
		privRmap := nth(3, ui)
		rmap := xaXaoMergeAvl(privRmap, pubRmap)
		hr := xaXaoIndexUnitHelpers(um, uid, rmap, hmap, tmap, alHead(rawPair), alTail(rawPair))
		mr := xaXaoCollectUnitMacs(um, uid, modExps, rmap, mset, macsAcc)
		return xaXaoPass2Units(
			alTail(uinfos),
			pubRmap,
			alHead(mr),
			alTail(mr),
			nth(0, hr),
			nth(1, hr),
			nth(2, hr),
			xaAvlPut(alStr(uid), rmap, rmapsAcc),
		)
	}
}

// Index tagged `(uid . defmacro)` entries by lowercase macro name into an AVL map.
func xaXaoIndexMacMap(tmacs any, acc any) any {
	if (tmacs == nil) {
		return acc
	} else {
		mf := alTail(alHead(tmacs))
		mnm := stringDowncase(alStr(nth(1, mf)))
		return xaXaoIndexMacMap(alTail(tmacs), xaAvlPut(mnm, mf, acc))
	}
}

// Linear membership test checking whether `target` occurs in a list of lowercase symbol strings.
func xaXaoSymInListP(target string, xs XaCompStrList) bool {
	if (xs == nil) {
		return nil
	} else if alEqual(alHead(xs), target) {
		return true
	} else {
		return xaXaoSymInListP(target, alTail(xs))
	}
}

// Filter symbols down to ADT constructors registered in the unit-tagged helper map.
func xaXaoFilterTaggedDataSyms(syms any, hmap any, acc any) any {
	if (syms == nil) {
		return acc
	} else {
		nm := alHead(syms)
		hit := xaAvlGet(nm, hmap)
		if ((!(hit == nil)) &&
			pairp(alTail(hit)) &&
			pairp(alTail(alTail(hit))) &&
			symbolp(alHead(alTail(alTail(hit)))) &&
			alEqual(stringDowncase(alStr(alHead(alTail(alTail(hit))))), "data")) {
			return xaXaoFilterTaggedDataSyms(alTail(syms), hmap, alCons(alCons(nil, nm), acc))
		} else {
			return xaXaoFilterTaggedDataSyms(alTail(syms), hmap, acc)
		}
	}
}

// Gather initial helper and type-alias dependency symbols from all exported macros (pulling all symbols if a macro generates `defmacro`).
func xaXaoSeedMacSyms(tmacs any, hmap any, tmap any, acc any) any {
	if (tmacs == nil) {
		return acc
	} else {
		mf := alTail(alHead(tmacs))
		body := alTail(alTail(alTail(mf)))
		mlex := xaUmacBindPsAvl(nth(2, mf), nil)
		bsyms := xaUmacScanEvalSyms(xaUmacPushLexList(body, mlex, nil), nil)
		allS := xaUmacAllSymsLoop([]any{body}, nil)
		acc0 := xaUmacTagValSyms(bsyms, acc)
		acc1 := xaXaoFilterTaggedDataSyms(allS, hmap, acc0)
		acc1b := xaUmacFilterTypeSyms(allS, tmap, acc1)
		acc2 := func() any { if alTruthy(xaXaoSymInListP("defmacro", allS)) { return xaUmacTagValSyms(allS, acc1b) }; return acc1b }()
		return xaXaoSeedMacSyms(alTail(tmacs), hmap, tmap, acc2)
	}
}

// Collect type, refinement, and ADT-constructor dependencies for a unit-tagged helper form.
func xaXaoTaggedExtraSyms(hf any, hmap any) any {
	hhd := stringDowncase(alStr(alHead(hf)))
	if (alEqual(hhd, "struct") || alEqual(hhd, "defstruct")) {
		return xaUmacStructFieldTypeSyms(alTail(alTail(hf)), nil)
	} else if alEqual(hhd, "data") {
		return xaUmacDataVarTypeSyms(alTail(alTail(hf)), nil)
	} else if alEqual(hhd, "type") {
		return xaUmacTagTypeSyms(xaUmacAllSymsLoop([]any{nth(2, hf)}, nil), nil)
	} else if (alEqual(hhd, "def") ||
		alEqual(hhd, "defun") ||
		alEqual(hhd, "def-") ||
		alEqual(hhd, "defun-local")) {
		sig := xaSplitDefunSig(alTail(alTail(alTail(hf))))
		hlex := xaUmacBindPsAvl(nth(2, hf), nil)
		ts1 := xaUmacParamTypeSyms(nth(2, hf), nil)
		ts2 := func() any { if alTruthy(alHead(sig)) { return xaUmacRetTypeSyms(nth(1, sig), ts1) }; return ts1 }()
		rstk0 := xaUmacParamRefEvals(nth(2, hf), hlex, nil)
		rstk := func() any { if alTruthy(alHead(sig)) { return xaUmacRetRefEvals(nth(1, sig), hlex, rstk0) }; return rstk0 }()
		rsyms := xaUmacTagValSyms(xaUmacScanEvalSyms(rstk, nil), ts2)
		hbody := nth(4, sig)
		return xaXaoFilterTaggedDataSyms(xaUmacAllSymsLoop([]any{hbody}, nil), hmap, rsyms)
	} else {
		return nil
	}
}

// Transitive reachability closure across all XAO units collecting every helper and type needed by exported macros.
func xaXaoReachAll(todo any, hmap any, tmap any, mmap any, vseen any, tseen any, mseen any, facc any) any {
	if (todo == nil) {
		return reverse(facc)
	} else {
		it := alHead(todo)
		isTreq := alHead(it)
		nm := alTail(it)
		rem := alTail(todo)
		if alTruthy(isTreq) {
			tvis := alHead(tseen)
			temit := alTail(tseen)
			if (!(xaAvlGet(nm, tvis) == nil)) {
				return xaXaoReachAll(rem, hmap, tmap, mmap, vseen, tseen, mseen, facc)
			} else {
				hit := xaAvlGet(nm, tmap)
				if (hit == nil) {
					return xaXaoReachAll(
						rem,
						hmap,
						tmap,
						mmap,
						vseen,
						alCons(xaAvlPut(nm, true, tvis), temit),
						mseen,
						facc,
					)
				} else {
					tagf := alTail(hit)
					uid := alHead(tagf)
					hf := alTail(tagf)
					hnm0 := stringDowncase(alStr(func() any { if pairp(nth(1, hf)) { return alHead(nth(1, hf)) }; return nth(1, hf) }()))
					tkey := alCat(alStr(uid), alCat(":", hnm0))
					already := (!(xaAvlGet(tkey, temit) == nil))
					tseen1 := alCons(xaAvlPut(nm, true, tvis), xaAvlPut(tkey, true, temit))
					facc1 := func() any { if alTruthy(already) { return facc }; return alCons(tagf, facc) }()
					hsyms := func() any { if alTruthy(already) { return nil }; return xaXaoTaggedExtraSyms(hf, hmap) }()
					return xaXaoReachAll(xaRevPrepend(hsyms, rem), hmap, tmap, mmap, vseen, tseen1, mseen, facc1)
				}
			}
		} else {
			vvis := alHead(vseen)
			vemit := alTail(vseen)
			if (!(xaAvlGet(nm, vvis) == nil)) {
				return xaXaoReachAll(rem, hmap, tmap, mmap, vseen, tseen, mseen, facc)
			} else {
				mhit := xaAvlGet(nm, mmap)
				if ((!(mhit == nil)) && (xaAvlGet(nm, mseen) == nil)) {
					mf := alTail(mhit)
					msyms := xaUmacTagValSyms(xaUmacAllSymsLoop([]any{alTail(alTail(alTail(mf)))}, nil), nil)
					return xaXaoReachAll(
						xaRevPrepend(msyms, rem),
						hmap,
						tmap,
						mmap,
						alCons(xaAvlPut(nm, true, vvis), vemit),
						tseen,
						xaAvlPut(nm, true, mseen),
						facc,
					)
				} else {
					hit := xaAvlGet(nm, hmap)
					if (hit == nil) {
						return xaXaoReachAll(
							rem,
							hmap,
							tmap,
							mmap,
							alCons(xaAvlPut(nm, true, vvis), vemit),
							tseen,
							mseen,
							facc,
						)
					} else {
						tagf := alTail(hit)
						uid := alHead(tagf)
						hf := alTail(tagf)
						hhd := stringDowncase(alStr(alHead(hf)))
						isType := (alEqual(hhd, "struct") ||
							alEqual(hhd, "defstruct") ||
							alEqual(hhd, "data") ||
							alEqual(hhd, "type"))
						hnm0 := stringDowncase(alStr(func() any { if pairp(nth(1, hf)) { return alHead(nth(1, hf)) }; return nth(1, hf) }()))
						fkey := alCat(alStr(uid), alCat(":", hnm0))
						if alTruthy(isType) {
							tvis := alHead(tseen)
							temit := alTail(tseen)
							already := (!(xaAvlGet(fkey, temit) == nil))
							vseen1 := alCons(xaAvlPut(nm, true, vvis), vemit)
							tseen1 := alCons(tvis, xaAvlPut(fkey, true, temit))
							facc1 := func() any { if alTruthy(already) { return facc }; return alCons(tagf, facc) }()
							hsyms := func() any { if alTruthy(already) { return nil }; return xaXaoTaggedExtraSyms(hf, hmap) }()
							return xaXaoReachAll(xaRevPrepend(hsyms, rem), hmap, tmap, mmap, vseen1, tseen1, mseen, facc1)
						} else {
							already := (!(xaAvlGet(fkey, vemit) == nil))
							vseen1 := alCons(xaAvlPut(nm, true, vvis), xaAvlPut(fkey, true, vemit))
							facc1 := func() any { if alTruthy(already) { return facc }; return alCons(tagf, facc) }()
							isDef := (alEqual(hhd, "def") ||
								alEqual(hhd, "defun") ||
								alEqual(hhd, "def-") ||
								alEqual(hhd, "defun-local"))
							hbody := func() any { if (alTruthy(isDef) && (already == nil)) { return nth(4, xaSplitDefunSig(alTail(alTail(alTail(hf))))) }; return nil }()
							hlex := func() any { if (alTruthy(isDef) && (already == nil)) { return xaUmacBindPsAvl(nth(2, hf), nil) }; return nil }()
							hsyms0 := func() any { if alTruthy(already) { return nil }; return xaUmacTagValSyms(xaUmacScanEvalSyms(xaUmacPushLexList(hbody, hlex, nil), nil), nil) }()
							hsyms := func() any { if alTruthy(already) { return nil }; return xaRevPrepend(xaXaoTaggedExtraSyms(hf, hmap), hsyms0) }()
							return xaXaoReachAll(xaRevPrepend(hsyms, rem), hmap, tmap, mmap, vseen1, tseen, mseen, facc1)
						}
					}
				}
			}
		}
	}
}

// Identify macro-generating macros (macros whose bodies mention `defmacro`) requiring pre-harvesting across units.
func xaXaoMacgenSet(tmacs any, acc any) any {
	if (tmacs == nil) {
		return acc
	} else {
		mf := alTail(alHead(tmacs))
		mnm := stringDowncase(alStr(nth(1, mf)))
		allS := xaUmacAllSymsLoop([]any{alTail(alTail(alTail(mf)))}, nil)
		if alTruthy(xaXaoSymInListP("defmacro", allS)) {
			return xaXaoMacgenSet(alTail(tmacs), xaAvlPut(mnm, true, acc))
		} else {
			return xaXaoMacgenSet(alTail(tmacs), acc)
		}
	}
}

// Find top-level calls to macro-generating macros in a unit so their generated `defmacro`s can be harvested.
func xaXaoPickTopCalls(forms any, mgset any, acc any) any {
	if (forms == nil) {
		return reverse(acc)
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			(!(xaAvlGet(stringDowncase(alStr(alHead(f))), mgset) == nil))) {
			return xaXaoPickTopCalls(alTail(forms), mgset, alCons(f, acc))
		} else {
			return xaXaoPickTopCalls(alTail(forms), mgset, acc)
		}
	}
}

// Strip leading unit-id tags from `(uid . form)` pairs.
func xaXaoStripTags(tforms any, acc any) any {
	if (tforms == nil) {
		return reverse(acc)
	} else {
		return xaXaoStripTags(alTail(tforms), alCons(alTail(alHead(tforms)), acc))
	}
}

// Validate and collect exported `defmacro` forms produced by expanding macro-generating calls in a unit.
func xaXaoPickGenMacs(forms any, uid any, modExps any, rmap any, mset any, acc any) any {
	if (forms == nil) {
		return alCons(mset, acc)
	} else {
		f := alHead(forms)
		if alTruthy(xaUmacFormIsDefmacroP(f)) {
			if ((xaProperListP(f) == nil) || (xaListLen(f) < 4) || (symbolp(nth(1, f)) == nil)) {
				panic("Malformed defmacro: expected (defmacro name (params...) body...)")
			} else {
				mnm := stringDowncase(alStr(nth(1, f)))
				body := alTail(alTail(alTail(f)))
				if alTruthy(xaUmacReservedP(mnm)) {
					panic(alCat("Cannot define defmacro with reserved name: ", mnm))
				} else if (!(xaAvlGet(mnm, mset) == nil)) {
					panic(alCat("Duplicate defmacro: ", mnm))
				} else if (pairp(alTail(body)) && alTruthy(xaUmacCapSpecP(alHead(body)))) {
					panic(alCat("defmacro must be pure; capability annotations are not allowed on ", mnm))
				} else {
					_pchk := xaUmacParseParamsLoop(nth(2, f), nil, nil, mnm)
					if alTruthy(xaXaoMacExportedP(f, modExps)) {
						nf := xaXaoArwMacForm(f, rmap)
						return xaXaoPickGenMacs(
							alTail(forms),
							uid,
							modExps,
							rmap,
							xaAvlPut(mnm, true, mset),
							alCons(alCons(uid, nf), acc),
						)
					} else {
						return xaXaoPickGenMacs(alTail(forms), uid, modExps, rmap, mset, acc)
					}
				}
			}
		} else {
			return xaXaoPickGenMacs(alTail(forms), uid, modExps, rmap, mset, acc)
		}
	}
}

// Expand top-level macro-generating calls across all XAO units to harvest dynamically generated cross-unit `defmacro`s.
// !caps: !jit
func xaXaoHarvestMacgenUnits(uinfos any, mgset any, baseForms any, baseMset any, rmaps any, mset any, acc any) any {
	if (uinfos == nil) {
		return acc
	} else {
		ui := alHead(uinfos)
		uid := nth(0, ui)
		modExps := nth(1, ui)
		uforms := nth(2, ui)
		calls := xaXaoPickTopCalls(uforms, mgset, nil)
		if (calls == nil) {
			return xaXaoHarvestMacgenUnits(alTail(uinfos), mgset, baseForms, baseMset, rmaps, mset, acc)
		} else {
			startId := (xaUmacMaxMgLoop([]any{baseForms, calls}, 0) + 1)
			combined := xaAppendFast(baseForms, alCons([]any{alSym("__xa_xao_unit_sep__")}, calls))
			res := xaXaoRunBaseWaves(combined, baseMset, startId, 0, true, xaUmacTotalFuel())
			if (alHead(res) == nil) {
				panic(alCat("Macro expansion error: ", alTail(res)))
			} else {
				out := xaXaoAfterSep(alTail(res))
				rhit := xaAvlGet(alStr(uid), rmaps)
				urmap := func() any { if (rhit == nil) { return nil }; return alTail(rhit) }()
				pk := xaXaoPickGenMacs(out, uid, modExps, urmap, mset, acc)
				return xaXaoHarvestMacgenUnits(
					alTail(uinfos),
					mgset,
					baseForms,
					baseMset,
					rmaps,
					alHead(pk),
					alTail(pk),
				)
			}
		}
	}
}

// Strip type/refinement wrappers from a parameter list to build forwarding alias definitions.
func xaXaoParamNamesOnly(ps any, acc any) any {
	if (pairp(ps) == nil) {
		return reverse(acc)
	} else {
		p := alHead(ps)
		return xaXaoParamNamesOnly(
			alTail(ps),
			alCons(func() any { if pairp(p) { return alHead(p) }; return p }(), acc),
		)
	}
}

// Argument list a forwarding alias passes on: the bound parameter names only. The `&rest` marker names no
// value, so it is dropped here while the alias keeps it in its own parameter list, and the rest parameter
// (`&rest (xs (list T))` -> `xs`) forwards as the one positional slot that holds its list.
func xaXaoParamArgsOnly(ps any, acc any) any {
	if (pairp(ps) == nil) {
		return reverse(acc)
	} else if alTruthy(xaXifRestMarkerP(alHead(ps))) {
		return xaXaoParamArgsOnly(alTail(ps), acc)
	} else {
		p := alHead(ps)
		return xaXaoParamArgsOnly(
			alTail(ps),
			alCons(func() any { if pairp(p) { return alHead(p) }; return p }(), acc),
		)
	}
}

// Body a forwarding alias calls its target with. A variadic alias forwards through `apply` so the rest
// list it received is spread back into the target's rest slot; a plain call would hand that list on as
// one more extra argument and the variadic lowering would pack it a second time.
func xaXaoAliasCall(msym any, ps any, pargs any) any {
	if (xaRestMarkerIdx(ps, 0) < 0) {
		return alCons(msym, pargs)
	} else {
		return alCons(alSym("apply"), alCons(msym, pargs))
	}
}

// Generate `xao-pre-alias` forwarding stubs for public helpers referenced by macro-generating macros.
func xaXaoCollectMgPubSyms(syms any, pubRaw any, seen any, extraTodo any, aliases any) any {
	if (syms == nil) {
		return []any{seen, extraTodo, aliases}
	} else {
		nm := alHead(syms)
		if (!(xaAvlGet(nm, seen) == nil)) {
			return xaXaoCollectMgPubSyms(alTail(syms), pubRaw, seen, extraTodo, aliases)
		} else {
			hit := xaAvlGet(nm, pubRaw)
			if (hit == nil) {
				return xaXaoCollectMgPubSyms(alTail(syms), pubRaw, seen, extraTodo, aliases)
			} else {
				info := alTail(hit)
				huid := nth(0, info)
				onm := nth(1, info)
				ps := xaXaoParamNamesOnly(nth(2, info), nil)
				pargs := xaXaoParamArgsOnly(nth(2, info), nil)
				msym := nth(3, info)
				fdef := []any{alSym("def"), alSym(onm), ps, xaXaoAliasCall(msym, ps, pargs)}
				aitem := []any{alSym("xao-pre-alias"), huid, onm, fdef}
				return xaXaoCollectMgPubSyms(
					alTail(syms),
					pubRaw,
					xaAvlPut(nm, true, seen),
					alCons(alCons(nil, stringDowncase(alStr(msym))), extraTodo),
					alCons(aitem, aliases),
				)
			}
		}
	}
}

// Collect public helper forwarding aliases across all macro-generating macros.
func xaXaoCollectMgPub(tmacs any, mgset any, pubRaw any, seen any, extraTodo any, aliases any) any {
	if (tmacs == nil) {
		return []any{seen, extraTodo, aliases}
	} else {
		tm := alHead(tmacs)
		mf := alTail(tm)
		mnm := stringDowncase(alStr(nth(1, mf)))
		if (xaAvlGet(mnm, mgset) == nil) {
			return xaXaoCollectMgPub(alTail(tmacs), mgset, pubRaw, seen, extraTodo, aliases)
		} else {
			allS := xaUmacAllSymsLoop([]any{alTail(alTail(alTail(mf)))}, nil)
			r := xaXaoCollectMgPubSyms(allS, pubRaw, seen, extraTodo, aliases)
			return xaXaoCollectMgPub(alTail(tmacs), mgset, pubRaw, nth(0, r), nth(1, r), nth(2, r))
		}
	}
}

// Generate `xao-pre-alias` forwarding stubs for unambiguous unit-private helpers referenced by macro-generating macros.
func xaXaoCollectMgPrivSyms(syms any, muid any, privRaw any, pubRaw any, seen any, privOwners any, extraTodo any, aliases any) any {
	if (syms == nil) {
		return []any{seen, privOwners, extraTodo, aliases}
	} else {
		nm := alHead(syms)
		phit := xaAvlGet(alCat(alStr(muid), alCat(":", nm)), privRaw)
		if ((phit == nil) || (!(xaAvlGet(nm, pubRaw) == nil))) {
			return xaXaoCollectMgPrivSyms(
				alTail(syms),
				muid,
				privRaw,
				pubRaw,
				seen,
				privOwners,
				extraTodo,
				aliases,
			)
		} else {
			info := alTail(phit)
			huid := nth(0, info)
			ohit := xaAvlGet(nm, privOwners)
			if ((!(ohit == nil)) && (!(alEqual(alTail(ohit), huid)))) {
				panic(alCat("Ambiguous cross-unit private macro-generator helper: ", nm))
			} else if (!(xaAvlGet(nm, seen) == nil)) {
				return xaXaoCollectMgPrivSyms(
					alTail(syms),
					muid,
					privRaw,
					pubRaw,
					seen,
					privOwners,
					extraTodo,
					aliases,
				)
			} else {
				onm := nth(1, info)
				ps := xaXaoParamNamesOnly(nth(2, info), nil)
				pargs := xaXaoParamArgsOnly(nth(2, info), nil)
				msym := nth(3, info)
				fdef := []any{alSym("def"), alSym(onm), ps, xaXaoAliasCall(msym, ps, pargs)}
				aitem := []any{alSym("xao-pre-alias"), huid, onm, fdef}
				return xaXaoCollectMgPrivSyms(
					alTail(syms),
					muid,
					privRaw,
					pubRaw,
					xaAvlPut(nm, true, seen),
					xaAvlPut(nm, huid, privOwners),
					alCons(alCons(nil, stringDowncase(alStr(msym))), extraTodo),
					alCons(aitem, aliases),
				)
			}
		}
	}
}

// Collect private helper forwarding aliases across all macro-generating macros.
func xaXaoCollectMgPriv(tmacs any, mgset any, privRaw any, pubRaw any, seen any, privOwners any, extraTodo any, aliases any) any {
	if (tmacs == nil) {
		return alCons(extraTodo, reverse(aliases))
	} else {
		tm := alHead(tmacs)
		muid := alHead(tm)
		mf := alTail(tm)
		mnm := stringDowncase(alStr(nth(1, mf)))
		if (xaAvlGet(mnm, mgset) == nil) {
			return xaXaoCollectMgPriv(alTail(tmacs), mgset, privRaw, pubRaw, seen, privOwners, extraTodo, aliases)
		} else {
			allS := xaUmacAllSymsLoop([]any{alTail(alTail(alTail(mf)))}, nil)
			r := xaXaoCollectMgPrivSyms(allS, muid, privRaw, pubRaw, seen, privOwners, extraTodo, aliases)
			return xaXaoCollectMgPriv(
				alTail(tmacs),
				mgset,
				privRaw,
				pubRaw,
				nth(0, r),
				nth(1, r),
				nth(2, r),
				nth(3, r),
			)
		}
	}
}

// Collect both public and private forwarding aliases needed by macro-generating macros.
func xaXaoCollectMgAliases(tmacs any, mgset any, privRaw any, pubRaw any) any {
	pr := xaXaoCollectMgPub(tmacs, mgset, pubRaw, nil, nil, nil)
	return xaXaoCollectMgPriv(tmacs, mgset, privRaw, pubRaw, nth(0, pr), nil, nth(1, pr), nth(2, pr))
}

// Wrap unit-tagged prelude forms as `(xao-pre-item uid form)` records for per-unit filtering.
func xaXaoWrapPreItems(tforms any, acc any) any {
	if (tforms == nil) {
		return reverse(acc)
	} else {
		it := alHead(tforms)
		return xaXaoWrapPreItems(
			alTail(tforms),
			alCons([]any{alSym("xao-pre-item"), alHead(it), alTail(it)}, acc),
		)
	}
}

// Build an AVL set of lowercase macro names from unit-tagged macro records.
func xaXaoMacNamesSet(tmacs any, acc any) any {
	if (tmacs == nil) {
		return acc
	} else {
		mnm := stringDowncase(alStr(nth(1, alTail(alHead(tmacs)))))
		return xaXaoMacNamesSet(alTail(tmacs), xaAvlPut(mnm, true, acc))
	}
}

// Recover the original unmangled function name from a `__xam_p<uid>_<name>` prelude helper symbol.
func xaXaoMangledOrigName(s any) any {
	low := stringDowncase(s)
	n := alLen(low)
	if alTruthy(xaUmacXamPreP(low)) {
		us := stringFind(low, "_", 7)
		if ((us > 7) && ((us + 1) < n)) {
			return alSub(low, (us + 1), n)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Build `xao-pre-alias` stubs so unmangled public helper names remain callable in macro-expanded code across units.
func xaXaoCollectPubAliases(helpers any, pubRaw any, seen any, acc any) any {
	if (helpers == nil) {
		return alCons(seen, reverse(acc))
	} else {
		it := alHead(helpers)
		hf := alTail(it)
		if alTruthy(xaXaoIsMangledHelperP(hf)) {
			onm := xaXaoMangledOrigName(alStr(xaDefHdrName(nth(1, hf))))
			if ((onm == nil) || (!(xaAvlGet(onm, seen) == nil))) {
				return xaXaoCollectPubAliases(alTail(helpers), pubRaw, seen, acc)
			} else {
				hit := xaAvlGet(onm, pubRaw)
				if ((hit == nil) || (!(alEqual(nth(0, alTail(hit)), alHead(it))))) {
					return xaXaoCollectPubAliases(alTail(helpers), pubRaw, seen, acc)
				} else {
					info := alTail(hit)
					huid := nth(0, info)
					ps := xaXaoParamNamesOnly(nth(2, info), nil)
					pargs := xaXaoParamArgsOnly(nth(2, info), nil)
					msym := nth(3, info)
					fdef := []any{alSym("def"), alSym(onm), ps, xaXaoAliasCall(msym, ps, pargs)}
					aitem := []any{alSym("xao-pre-alias"), huid, onm, fdef}
					return xaXaoCollectPubAliases(alTail(helpers), pubRaw, xaAvlPut(onm, true, seen), alCons(aitem, acc))
				}
			}
		} else {
			return xaXaoCollectPubAliases(alTail(helpers), pubRaw, seen, acc)
		}
	}
}

// Encode the outer namespace as plain reader data: module flattening needs names/arities, not an AVL object.
func xaXaoPreTypeEntries(keys any, types any, acc any) any {
	if (keys == nil) {
		return reverse(acc)
	} else {
		key := alHead(keys)
		return xaXaoPreTypeEntries(alTail(keys), types, alCons([]any{key, alTail(xaAvlGet(key, types))}, acc))
	}
}

// Include the outer type and module headers in the prelude so consumers use the same struct field syntax and cross-unit imports as prelude extraction.
// !caps: !jit
func xaXaoMacroPrelude(units any) any {
	outerTypes := xaXaoPrescanTypes(units, nil)
	outerMods := xaXaoPrescanMods(units, nil, nil)
	items0 := xaXaoMacroPreludeWithTypes(units, outerTypes, outerMods)
	items1 := func() any { if (alTruthy(items0) && alTruthy(outerMods)) { return alCons([]any{alSym("xao-pre-mods"), xaXaoModMetasToEntries(outerMods, nil)}, items0) }; return items0 }()
	if (alTruthy(items1) && alTruthy(outerTypes)) {
		return alCons([]any{
			alSym("xao-pre-types"),
			xaXaoPreTypeEntries(xaAvlKeysStk([]any{outerTypes}, nil), outerTypes, nil),
		}, items1)
	} else {
		return items1
	}
}

// Build the shared cross-unit macro prelude (`xao-pre-item`/`xao-pre-alias` records) for incremental multi-file XAO builds.
// !caps: !jit
func xaXaoMacroPreludeWithTypes(units any, outerTypes any, outerMods any) any {
	p1 := xaXaoPass1Units(units, 0, nil, nil, outerTypes, outerMods)
	pubRmap := alHead(p1)
	uinfos := alTail(p1)
	p2 := xaXaoPass2Units(uinfos, pubRmap, nil, nil, nil, nil, alCons(nil, nil), nil)
	tmacs0 := nth(0, p2)
	hmap := nth(1, p2)
	tmap := nth(2, p2)
	rawPair := nth(3, p2)
	privRaw := alHead(rawPair)
	pubRaw := alTail(rawPair)
	rmaps := nth(4, p2)
	if (tmacs0 == nil) {
		return nil
	} else {
		mmap0 := xaXaoIndexMacMap(tmacs0, nil)
		todo0 := xaXaoSeedMacSyms(tmacs0, hmap, tmap, nil)
		helpers0 := xaXaoReachAll(todo0, hmap, tmap, mmap0, alCons(nil, nil), alCons(nil, nil), nil, nil)
		mgset := xaXaoMacgenSet(tmacs0, nil)
		if (mgset == nil) {
			pal := xaXaoCollectPubAliases(helpers0, pubRaw, nil, nil)
			items := xaXaoWrapPreItems(xaAppendFast(helpers0, tmacs0), nil)
			return xaAppendFast(items, alTail(pal))
		} else {
			alr := xaXaoCollectMgAliases(tmacs0, mgset, privRaw, pubRaw)
			alTodo := alHead(alr)
			mgAliases := alTail(alr)
			baseForms := xaAppendFast(xaXaoStripTags(helpers0, nil), xaXaoStripTags(tmacs0, nil))
			mset0 := xaXaoMacNamesSet(tmacs0, nil)
			extraTmacs := xaXaoHarvestMacgenUnits(uinfos, mgset, baseForms, mset0, rmaps, mset0, nil)
			tmacs1 := func() any { if (extraTmacs == nil) { return tmacs0 }; return xaAppendFast(tmacs0, reverse(extraTmacs)) }()
			mmap1 := xaXaoIndexMacMap(tmacs1, nil)
			todo1 := xaRevPrepend(alTodo, xaXaoSeedMacSyms(tmacs1, hmap, tmap, nil))
			helpers1 := xaXaoReachAll(todo1, hmap, tmap, mmap1, alCons(nil, nil), alCons(nil, nil), nil, nil)
			mgSeen := xaXaoAliasNamesSet(mgAliases, nil)
			pal := xaXaoCollectPubAliases(helpers1, pubRaw, mgSeen, nil)
			items := xaXaoWrapPreItems(xaAppendFast(helpers1, tmacs1), nil)
			return xaAppendFast(items, xaAppendFast(mgAliases, alTail(pal)))
		}
	}
}

// Validate that every entry in `srcs` is a string and count the list length before parallel parsing.
func xaXaoCheckUnitSrcs(srcs any, n any) any {
	if (srcs == nil) {
		return n
	} else if (pairp(srcs) == nil) {
		panic("Malformed XAO unit source entry")
	} else if (stringp(alHead(srcs)) == nil) {
		panic("Malformed XAO unit source entry")
	} else {
		return xaXaoCheckUnitSrcs(alTail(srcs), alWrap((n + 1)))
	}
}

// Worker parsing one XAO unit source string, returning sentinel `'__xa_deep_unit` when AST nesting exceeds safe IPC depth 200.
func xaXaoParseUnitWorker(s any) any {
	parsed := xaStdParseLisp(s)
	if alTruthy(xaAstExceedsDepthP(parsed, 200)) {
		return alSym("__xa_deep_unit")
	} else {
		return parsed
	}
}

// Reconstruct parsed unit list from worker results, sequentially re-parsing any unit flagged `'__xa_deep_unit` on the main thread.
func xaXaoVecToListRev(v any, srcv any, i any, acc any) any {
	if (i < 0) {
		return acc
	} else {
		it := alAt(v, i)
		val := func() any { if alEq(it, alSym("__xa_deep_unit")) { return xaStdParseLisp(alAt(srcv, i)) }; return it }()
		return xaXaoVecToListRev(v, srcv, alWrap((i - 1)), alCons(val, acc))
	}
}

// Parse a list of unit source strings into S-expression lists for `xa-xao-macro-prelude-srcs`, using `pmap-vec` for >=4 units.
func xaXaoParseUnitSrcs(srcs any, acc any) any {
	if ((acc == nil) && pairp(srcs)) {
		n := xaXaoCheckUnitSrcs(srcs, 0)
		if (n >= 4) {
			srcv := xaAirListToVec(srcs)
			pv := pmapVec(xaXaoParseUnitWorker, srcv)
			return xaXaoVecToListRev(pv, srcv, alWrap((alLen(pv) - 1)), nil)
		} else {
			return xaXaoParseUnitSrcsSeq(srcs, nil)
		}
	} else {
		return xaXaoParseUnitSrcsSeq(srcs, acc)
	}
}

// Sequential fallback parsing unit source strings into S-expression lists.
func xaXaoParseUnitSrcsSeq(srcs any, acc any) any {
	if (srcs == nil) {
		return reverse(acc)
	} else if (pairp(srcs) == nil) {
		panic("Malformed XAO unit source entry")
	} else {
		s := alHead(srcs)
		if (stringp(s) == nil) {
			panic("Malformed XAO unit source entry")
		} else {
			return xaXaoParseUnitSrcsSeq(alTail(srcs), alCons(xaStdParseLisp(s), acc))
		}
	}
}

// Convenience entrypoint building the cross-unit XAO macro prelude directly from raw source strings.
// !caps: !jit
func xaXaoMacroPreludeSrcs(unitSrcs any) any {
	return xaXaoMacroPrelude(xaXaoParseUnitSrcs(unitSrcs, nil))
}

// Build an AVL set of original function names covered by a list of `xao-pre-alias` items.
func xaXaoAliasNamesSet(aliases any, acc any) any {
	if (aliases == nil) {
		return acc
	} else {
		return xaXaoAliasNamesSet(alTail(aliases), xaAvlPut(nth(2, alHead(aliases)), true, acc))
	}
}

// Slice a combined prelude+unit form list to return only the expanded forms following `__xa_xao_unit_sep__`.
func xaXaoAfterSep(forms any) any {
	if (forms == nil) {
		panic("Internal error: XAO macro unit separator missing")
	} else {
		f := alHead(forms)
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			alEqual(stringDowncase(alStr(alHead(f))), "__xa_xao_unit_sep__")) {
			return alTail(forms)
		} else {
			return xaXaoAfterSep(alTail(forms))
		}
	}
}

// Collect all function, struct-op, and data-op names locally defined in a unit to avoid colliding with prelude aliases.
func xaXaoUnitFnNames(forms any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		f := alHead(forms)
		if (pairp(f) && alTruthy(xaProperListP(f)) && symbolp(alHead(f)) && pairp(alTail(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if ((alEqual(hn, "def") ||
					alEqual(hn, "defun") ||
					alEqual(hn, "def-") ||
					alEqual(hn, "defun-local")) &&
				(!(xaDefHdrName(nth(1, f)) == nil))) {
				return xaXaoUnitFnNames(
					alTail(forms),
					xaAvlPut(stringDowncase(alStr(xaDefHdrName(nth(1, f)))), true, acc),
				)
			} else if ((alEqual(hn, "struct") || alEqual(hn, "defstruct")) &&
				(symbolp(nth(1, f)) || (pairp(nth(1, f)) && symbolp(alHead(nth(1, f)))))) {
				hinfo := xaParseTypeHdr(nth(1, f), "Struct error")
				sn := nth(0, hinfo)
				tpset := xaStrListToAvl(nth(2, hinfo), nil)
				fields := xaMacStructFieldsInWith(f, nil, tpset)
				__th_1 := xaAvlPut(alCat("make-", sn), true, xaAvlPut(alCat(sn, "-p"), true, acc))
				__th_2 := xaUmacAddStructOps(sn, fields, true, __th_1)
				return xaXaoUnitFnNames(alTail(forms), __th_2)
			} else if (alEqual(hn, "data") &&
				(xaListLen(f) >= 3) &&
				(symbolp(nth(1, f)) || (pairp(nth(1, f)) && symbolp(alHead(nth(1, f)))))) {
				hinfo := xaParseTypeHdr(nth(1, f), "Data error")
				tn := nth(0, hinfo)
				__th_1 := acc
				__th_2 := xaAvlPut(alCat(tn, "-p"), true, __th_1)
				__th_3 := xaUmacAddDataOps(alTail(alTail(f)), true, __th_2)
				return xaXaoUnitFnNames(alTail(forms), __th_3)
			} else {
				return xaXaoUnitFnNames(alTail(forms), acc)
			}
		} else {
			return xaXaoUnitFnNames(alTail(forms), acc)
		}
	}
}

// Check whether a form is a mangled `(def __xam_p<uid>_<name> ...)` prelude helper definition.
func xaXaoIsMangledHelperP(f any) any {
	fn := func() any {
		if (pairp(f) &&
			symbolp(alHead(f)) &&
			pairp(alTail(f)) &&
			alEqual(stringDowncase(alStr(alHead(f))), "def")) {
			return xaDefHdrName(nth(1, f))
		} else {
			return nil
		}
	}()
	return alAnd((!(fn == nil)), func() any { return xaUmacXamPreP(alStr(fn)) })
}

// Filter cross-unit prelude items for a specific unit, dropping its own non-mangled items and any shadowed aliases.
func xaXaoExtractOtherPrelude(pitems any, uidStr any, ufnNames any, acc any) any {
	if (pitems == nil) {
		return reverse(acc)
	} else {
		it := alHead(pitems)
		if (pairp(it) && alTruthy(xaProperListP(it)) && symbolp(alHead(it))) {
			tag := stringDowncase(alStr(alHead(it)))
			if (alEqual(tag, "xao-pre-item") && alEqual(xaListLen(it), 3)) {
				form := nth(2, it)
				if (alEqual(alStr(nth(1, it)), uidStr) && (xaXaoIsMangledHelperP(form) == nil)) {
					return xaXaoExtractOtherPrelude(alTail(pitems), uidStr, ufnNames, acc)
				} else {
					return xaXaoExtractOtherPrelude(alTail(pitems), uidStr, ufnNames, alCons(form, acc))
				}
			} else if (alEqual(tag, "xao-pre-alias") && alEqual(xaListLen(it), 4)) {
				if (alEqual(alStr(nth(1, it)), uidStr) ||
					(!(xaAvlGet(stringDowncase(alStr(nth(2, it))), ufnNames) == nil))) {
					return xaXaoExtractOtherPrelude(alTail(pitems), uidStr, ufnNames, acc)
				} else {
					return xaXaoExtractOtherPrelude(alTail(pitems), uidStr, ufnNames, alCons(nth(3, it), acc))
				}
			} else {
				panic("Malformed XAO macro prelude item")
			}
		} else {
			panic("Malformed XAO macro prelude item")
		}
	}
}

// Decode only well-formed (name arity) headers before the macro pass uses them for field disambiguation.
func xaXaoReadPreTypes(entries any, acc any) any {
	if (entries == nil) {
		return acc
	} else if (!pairp(entries)) {
		panic("Malformed XAO macro prelude type headers")
	} else {
		e := alHead(entries)
		if (pairp(e) &&
			stringp(alHead(e)) &&
			pairp(alTail(e)) &&
			(alTail(alTail(e)) == nil) &&
			numberp(nth(1, e)) &&
			alTruthy(xaFixnumFits(nth(1, e))) &&
			(nth(1, e) >= 0)) {
			return xaXaoReadPreTypes(alTail(entries), xaAvlPut(stringDowncase(alHead(e)), nth(1, e), acc))
		} else {
			panic("Malformed XAO macro prelude type header")
		}
	}
}

// Decode validated `(mname exps typs nullaries macs)` entries from `xao-pre-mods` back into `__xa_mod_meta` records.
func xaXaoReadPreMods(entries any, acc any) any {
	if (entries == nil) {
		return reverse(acc)
	} else if (!pairp(entries)) {
		panic("Malformed XAO macro prelude module headers")
	} else {
		m := alCons(alSym("__xa_mod_meta"), alHead(entries))
		if alTruthy(xaModValidMetaP(m)) {
			return xaXaoReadPreMods(alTail(entries), alCons(m, acc))
		} else {
			panic("Malformed XAO macro prelude module header")
		}
	}
}

// Expand all macros in one XAO compilation unit against the shared cross-unit macro prelude, checking per-wave and
// post-wave trait collisions against all active macros and unqualified imports; returns `(forms mac-names imp-names)`.
// !caps: !jit
func xaXaoExpandUnitCore(unitForms any, preludeItems any, unitIdxStr any) any {
	uforms := xaNormVecLits(unitForms)
	prelude := xaNormVecLits(preludeItems)
	_chk1 := xaCheckNoInternalSymsOnly(uforms)
	_chk2 := xaCheckNoInternalSymsOnly(prelude)
	hasTypes := (pairp(prelude) &&
		pairp(alHead(prelude)) &&
		alEqual(alHead(alHead(prelude)), alSym("xao-pre-types")))
	_thdr := func() any {
		if (alTruthy(hasTypes) &&
			(!(pairp(alTail(alHead(prelude))) && (alTail(alTail(alHead(prelude))) == nil)))) {
			panic("Malformed XAO macro prelude type headers")
		} else {
			return true
		}
	}()
	outerTypes := func() any { if alTruthy(hasTypes) { return xaXaoReadPreTypes(nth(1, alHead(prelude)), nil) }; return nil }()
	pitems0 := func() any { if alTruthy(hasTypes) { return alTail(prelude) }; return prelude }()
	hasMods := (pairp(pitems0) &&
		pairp(alHead(pitems0)) &&
		alEqual(alHead(alHead(pitems0)), alSym("xao-pre-mods")))
	_mhdr := func() any {
		if (alTruthy(hasMods) &&
			(!(pairp(alTail(alHead(pitems0))) && (alTail(alTail(alHead(pitems0))) == nil)))) {
			panic("Malformed XAO macro prelude module headers")
		} else {
			return true
		}
	}()
	outerMods := func() any { if alTruthy(hasMods) { return xaXaoReadPreMods(nth(1, alHead(pitems0)), nil) }; return nil }()
	pitems := func() any { if alTruthy(hasMods) { return alTail(pitems0) }; return pitems0 }()
	_chk3 := xaUmacChkNoXamPreOnly(uforms)
	_chk3b := xaUmacChkNoXamDefs(uforms)
	_chk3p := xaUmacChkNoXamIn(pitems, true)
	_nchk := xaModChkNestedModimp(uforms)
	hasm := xaModHasFormsP(uforms)
	seedMods := func() any { if (alTruthy(hasm) && (!(outerMods == nil))) { return xaXaoOtherModsForUnit(uforms, outerMods, nil) }; return nil }()
	mres := func() any { if alTruthy(hasm) { return xaExpandModulesWithModsExt(uforms, outerTypes, seedMods, nil, nil) }; return alCons(uforms, nil) }()
	umforms := alHead(mres)
	topUnqual := alTail(mres)
	impNames := func() any { if (topUnqual == nil) { return nil }; return xaAvlKeysStk([]any{topUnqual}, nil) }()
	umchk := func() any { if alTruthy(hasm) { return xaModEnforcePrivs(umforms) }; return umforms }()
	ufnNames := xaXaoUnitFnNames(umchk, nil)
	otherP := xaXaoExtractOtherPrelude(pitems, unitIdxStr, ufnNames, nil)
	pcol := xaUmacCollectMacros(otherP, nil, nil)
	pmset := alHead(pcol)
	if ((xaUmacHasDefmacroP(uforms) == nil) &&
		(hasm == nil) &&
		(xaUmacMentionsAny(uforms, pmset) == nil)) {
		return []any{
			uforms,
			nil,
			nil,
			func() any { if alTruthy(hasm) { return alTail(xaModUnitIface(uforms, nil)) }; return nil }(),
		}
	} else {
		_clash0 := xaUmacChkFnMacroClash(umforms, xaUmacTopMacroNames(umforms, nil))
		startId := (xaUmacMaxMgLoop([]any{otherP, umforms}, 0) + 1)
		combined := xaAppendFast(otherP, alCons([]any{alSym("__xa_xao_unit_sep__")}, umforms))
		res := xaUmacRunPassCore(combined, startId, 0, true, nil, xaUmacTotalFuel(), nil, nil, topUnqual)
		if (alHead(res) == nil) {
			panic(alCat("Macro expansion error: ", alTail(res)))
		} else {
			uout0 := xaXaoAfterSep(nth(0, alTail(res)))
			hset := nth(1, alTail(res))
			seenUnit := nth(2, alTail(res))
			macNames := func() any { if (seenUnit == nil) { return nil }; return xaAvlKeysStk([]any{seenUnit}, nil) }()
			uout1 := func() any { if alTruthy(hasm) { return xaModEnforcePrivs(xaMhStrip(uout0)) }; return uout0 }()
			_chk4 := xaCheckNoInternalOps(uout1)
			return []any{xaUmacPruneDeadHelpers(uout1, hset), macNames, impNames, xaUmacOutPrivmap(hasm, uout0)}
		}
	}
}

// Expand all macros in one XAO compilation unit against the shared cross-unit macro prelude and prune dead helpers.
// !caps: !jit
func xaXaoExpandUnit(unitForms any, preludeItems any, unitIdxStr any) any {
	return nth(0, xaXaoExpandUnitCore(unitForms, preludeItems, unitIdxStr))
}

// Concatenate a list or single AIR verification/lowering error into a semicolon-separated diagnostic string.
func xaAirDrvJoinErrs(errs any, acc any) any {
	if (errs == nil) {
		return acc
	} else if pairp(errs) {
		hd := alHead(errs)
		s := func() any { if stringp(hd) { return hd }; return alStr(hd) }()
		nxt := func() any { if alEqual(acc, "") { return s }; return xaCat3(acc, "; ", s) }()
		return xaAirDrvJoinErrs(alTail(errs), nxt)
	} else {
		s := func() any { if stringp(errs) { return errs }; return alStr(errs) }()
		if alEqual(acc, "") {
			return s
		} else {
			return xaCat3(acc, "; ", s)
		}
	}
}

// Pick a collision-free synthetic top-level init function name (`__air_top_init[_N]`) not present in `funs`.
func xaAirPickTopFn(funs any, idx any) any {
	cand := func() any { if (idx == 0) { return "__air_top_init" }; return alCat("__air_top_init_", alStr(idx)) }()
	if (xaSbGet(cand, funs) == nil) {
		return cand
	} else {
		return xaAirPickTopFn(funs, alWrap((idx + 1)))
	}
}

// Pick a collision-free XAO top-level init name (`pfx`, then `pfx_N`) absent from both the module's own `funs`
// and the external-label map, so a user def or import named like the synthetic `xa_top_<obj>` never aliases it.
func xaAirPickTopFnPfx(funs any, extMap any, pfx any, idx any) any {
	cand := func() any { if (idx == 0) { return pfx }; return alCat(pfx, alCat("_", alStr(idx))) }()
	if ((xaSbGet(cand, funs) == nil) && ((extMap == nil) || (xaSbGet(cand, extMap) == nil))) {
		return cand
	} else {
		return xaAirPickTopFnPfx(funs, extMap, pfx, alWrap((idx + 1)))
	}
}

// Build a map from function name to `(fn-label clo-label arity)` for AIR code generation.
func xaAirBuildFnLblMapLoop(names any, cmod any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		fname := alHead(names)
		fhit := xaSbGet(fname, xaCmodXcmfuns(cmod))
		if (fhit == nil) {
			return xaAirBuildFnLblMapLoop(alTail(names), cmod, acc)
		} else {
			frec := alTail(fhit)
			fid := alHead(frec)
			arity := nth(1, frec)
			flbl := xaFnLblOf(fid, fname, cmod)
			clbl := xaCloLblOf(fid, fname, cmod)
			return xaAirBuildFnLblMapLoop(alTail(names), cmod, xaSbPut(fname, []any{flbl, clbl, arity, fid}, acc))
		}
	}
}

// Build the complete AIR function-label map, adding the synthetic top-level init function when top-level forms exist.
func xaAirBuildFnLblMap(cmod any, topFn any) any {
	m0 := xaAirBuildFnLblMapLoop(xaCmodXcmfunord(cmod), cmod, map[any]any{})
	if (xaCmodXcmtops(cmod) == nil) {
		return m0
	} else {
		return xaSbPut(topFn, []any{alCat("xfn_", topFn), alCat("xclo_", topFn), 0, nil}, m0)
	}
}

// Index AIR module data items by label into `(kind payload)` entries for backend data lowering.
func xaAirBuildDataMapLoop(items any, acc any) any {
	if (items == nil) {
		return acc
	} else {
		it := alHead(items)
		lbl := nth(0, it)
		kind := nth(1, it)
		payload := nth(2, it)
		return xaAirBuildDataMapLoop(alTail(items), xaSbPut(lbl, []any{kind, payload}, acc))
	}
}

// Identify the six additional public stdlib result/lookup helpers retained when referenced in AIR builds.
func xaAirExtraPubStdP(nm any) any {
	return (alEqual(nm, "map-get-or") ||
		alEqual(nm, "get-or") ||
		alEqual(nm, "vec-get-or") ||
		alEqual(nm, "pvec-get-or") ||
		alEqual(nm, "list-head-or") ||
		alEqual(nm, "try-parse-lisp"))
}

// Identify embedded stdlib (`xa-std-*`, private `xa-pvec-*` locals or library entry points, or public stdlib)
// functions vs user-defined roots.
func xaAirEmbeddedStdFnP(nm any, locals any) any {
	n := alLen(nm)
	return alOr(
		((n >= 7) && alEqual(alSub(nm, 0, 7), "xa-std-")),
		func() any {
			return alOr(
				alAnd(
					(n >= 8),
					func() any {
						return alAnd(alEqual(alSub(nm, 0, 8), "xa-pvec-"), func() any { return xaSbGetVal(nm, locals) })
					},
				),
				func() any {
					return alOr(
						xaStdTwinNameP(nm),
						func() any {
							return alOr(xaPubStdNameP(nm), func() any { return xaAirExtraPubStdP(nm) })
						},
					)
				},
			)
		},
	)
}

// Collect non-stdlib user function names as reachability roots for AIR dead-function shaking.
func xaAirCollectUserRoots(names any, locals any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		nm := alHead(names)
		return xaAirCollectUserRoots(
			alTail(names),
			locals,
			func() any { if alTruthy(xaAirEmbeddedStdFnP(nm, locals)) { return acc }; return alCons(nm, acc) }(),
		)
	}
}

// Set bit flags indicating which runtime-to-stdlib hooks (`parse-lisp`, `format-program`, `map-keys`, `eval`/`xa-jit-*`, `pvec`) a
// symbol needs; 64 marks a direct reference to an embedded stdlib function (`xa-std-*`), which needs the stdlib embedded.
func xaAirHookMaskSym(sn0 any, mask any) any {
	sn := xaBiName(sn0)
	if alEqual(sn, "parse-lisp") {
		return (mask | 1)
	} else if alEqual(sn, "format-program") {
		return (mask | 2)
	} else if alEqual(sn, "map-keys") {
		return (mask | 4)
	} else if (alEqual(sn, "eval") || ((alLen(sn) >= 7) && alEqual(alSub(sn, 0, 7), "xa-jit-"))) {
		return (mask | 16)
	} else if (alEqual(sn, "try-parse-lisp") || alEqual(sn, "xa-std-parse-lisp-try")) {
		return (mask | 33)
	} else if alTruthy(xaStdTwinNameP(sn)) {
		return (mask | 32)
	} else if (alTruthy(xaPubStdNameP(sn)) ||
		alTruthy(xaAirExtraPubStdP(sn)) ||
		alEqual(sn, "unquote-splicing")) {
		return (mask | 32)
	} else if ((alLen(sn) >= 7) && alEqual(alSub(sn, 0, 7), "xa-std-")) {
		return (mask | 64)
	} else {
		return mask
	}
}

// Walk expanded forms until all requested hooks are found, caching each symbol's name-only bits in `memo`.
func xaAirHookMaskWalk(x any, stk any, mask any, want any, memo any) any {
	if ((mask & want) == want) {
		return mask
	} else if pairp(x) {
		return xaAirHookMaskWalk(alHead(x), alCons(alTail(x), stk), mask, want, memo)
	} else {
		hit := func() any { if (symbolp(x) && (!(x == nil))) { return alGet(memo, x) }; return 0 }()
		bits := func() any { if (hit == nil) { return xaAirHookMaskSym(alStr(x), 0) }; return hit }()
		if (stk == nil) {
			return (mask | bits)
		} else {
			return xaAirHookMaskWalk(
				alHead(stk),
				alTail(stk),
				(mask | bits),
				want,
				func() any { if (hit == nil) { return alPut(memo, x, bits) }; return memo }(),
			)
		}
	}
}

// Scan just the hooks this backend can use; explicit stdlib definitions make the scan unnecessary.
func xaAirNeededHookMask(forms any, noStdHooksP any, hasUserStd any) any {
	if alTruthy(hasUserStd) {
		return 0
	} else {
		return xaAirHookMaskWalk(
			forms,
			nil,
			0,
			func() any { if alTruthy(noStdHooksP) { return 96 }; return 117 }(),
			map[any]any{},
		)
	}
}

// Walks forms for a reference to `apply`, the only head whose variadic lowering can emit a runtime
// proper-list guard. Raw `#(...)` vectors are searched too: forms built as data (such as `xa-jit-call`
// input) reach this pre-check before vector literal normalization, and a quasiquoted vector template
// evaluates its unquoted elements.
func xaAirHasApplyLoop(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		e := alHead(stk)
		rem := alTail(stk)
		if alEq(e, alSym("apply")) {
			return true
		} else if pairp(e) {
			return xaAirHasApplyLoop(alCons(alHead(e), alCons(alTail(e), rem)))
		} else if vecp(e) {
			return xaAirHasApplyLoop(alCons(xaQqVecToList(e, (alLen(e) - 1), nil), rem))
		} else {
			return xaAirHasApplyLoop(rem)
		}
	}
}

// True when a program can make the variadic lowering emit its runtime proper-list guard, which calls the
// embedded `xa-std-proper-list-p`: that happens only for an `apply` whose callee is a `&rest` function or
// lambda, so a program carrying both a `&rest` marker and an `apply` has to keep the prelude alive.
func xaAirRestApplyPlpP(forms any) any {
	return alAnd(xaRstlHasRestLoop([]any{forms}), func() any { return xaAirHasApplyLoop([]any{forms}) })
}

// Derive the minimal list of embedded stdlib root functions to keep alive during AIR tree-shaking.
func xaAirStdRoots(noStdHooksP any, mask any, tfn any) any {
	r0 := func() any { if ((!(tfn == nil)) && (alLen(tfn) > 0)) { return []any{"xa-std-json-str"} }; return nil }()
	r1 := func() any { if ((noStdHooksP == nil) && ((!((mask & 4) == 0)) || (!((mask & 16) == 0)))) { return alCons("xa-std-sort-keys", r0) }; return r0 }()
	r2 := func() any { if (noStdHooksP == nil) { return alCons("xa-std-format-program", r1) }; return r1 }()
	r3 := func() any { if ((noStdHooksP == nil) && ((!((mask & 1) == 0)) || (!((mask & 16) == 0)))) { return alCons("xa-std-parse-lisp", r2) }; return r2 }()
	r4 := func() any { if (noStdHooksP == nil) { return alCons("xa-std-f64-parse", alCons("xa-std-format-sexp", r3)) }; return r3 }()
	if (!((mask & 32) == 0)) {
		return alCons("pvec-empty", alCons("pvecp", alCons("pvec-len", alCons("pvec-ref", alCons("pvec-set", alCons("pvec-push", alCons("map-get-or", alCons("get-or", alCons("vec-get-or", alCons("pvec-get-or", alCons("list-head-or", alCons("try-parse-lisp", r4))))))))))))
	} else {
		return r4
	}
}

// Seed and visit public roots, stopping when every definition is already proven reachable.
func xaAirShakeAllLoop(work any, funs any, vis any, remaining any) any {
	if (alLen(vis) == remaining) {
		return nil
	} else if (work == nil) {
		return vis
	} else {
		frec := xaSbGetVal(alHead(work), funs)
		res := xaRefScanLoop(nth(3, frec), funs, vis, alTail(work))
		return xaAirShakeAllLoop(alTail(res), funs, alHead(res), remaining)
	}
}

// Use a saturated reachable set to retain the original function order without walking every public body.
func xaAirShakeAllStd(mod any) any {
	names := xaCmodXcmfunord(mod)
	funs := xaCmodXcmfuns(mod)
	pubs := xaAppendFast(xaShakeCollectPub(names, xaCmodXcmlocals(mod), nil), xaTrmImplRoots(names, nil))
	stds := []any{
		"xa-std-parse-lisp",
		"xa-std-format-sexp",
		"xa-std-format-program",
		"xa-std-sort-keys",
		"xa-std-f64-parse",
	}
	tfn := xaCmodTraceFn(mod)
	roots := func() any { if ((!(tfn == nil)) && (alLen(tfn) > 0)) { return alCons("xa-std-json-str", stds) }; return stds }()
	seeds := xaShakeSeedNames(roots, funs, map[any]any{}, nil)
	r1 := xaShakeSeedNames(pubs, funs, alHead(seeds), alTail(seeds))
	r2 := xaRefScanLoop(xaCmodXcmtops(mod), funs, alHead(r1), alTail(r1))
	vis := xaAirShakeAllLoop(alTail(r2), funs, alHead(r2), alLen(funs))
	if (vis == nil) {
		return mod
	} else {
		kept := xaShakeFilterOrd(names, vis, nil)
		v := alTail(alTail(alTail(mod)))
		return xaCmodWithV(mod, alPut(v, 1, kept))
	}
}

// Root user exports and implicit trait dispatch, but not compiler-injected stdlib helpers merely because
// their definitions are public. A user override of a public stdlib name remains a normal export.
func xaAirShakePubRoots(names any, locals any, st any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		nm := alHead(names)
		localP := xaSbGetVal(nm, locals)
		keep := alOr(
			xaTrmImplFnP(nm),
			func() any {
				return alAnd(
					(localP == nil),
					func() any {
						return alOr(
							(!(alTruthy(xaAirEmbeddedStdFnP(nm, locals)))),
							func() any {
								return alAnd(xaPubStdNameP(nm), func() any { return xaSbGetVal(alCat(" ?user_std:", nm), st) })
							},
						)
					},
				)
			},
		)
		return xaAirShakePubRoots(
			alTail(names),
			locals,
			st,
			func() any { if alTruthy(keep) { return alCons(nm, acc) }; return acc }(),
		)
	}
}

// Tree-shake a scanned module for AIR compilation, retaining user roots (or explicit exports) plus required
// stdlib hook roots, and every lowered Wave-T9C impl method the unit defines.
func xaAirShakeMod(mod any, force any, stdRoots any, keepAllStdP any) any {
	mod1 := xaTrmKeepImpls(mod)
	if alTruthy(keepAllStdP) {
		if (alTruthy(force) && (xaCmodXcmexports(mod1) == nil) && (!(xaCmodXcmfuns(mod1) == nil))) {
			return xaAirShakeAllStd(mod1)
		} else {
			return xaShakeModOpts(mod1, force, true)
		}
	} else {
		exps := xaCmodXcmexports(mod1)
		funs := xaCmodXcmfuns(mod1)
		r0 := xaShakeSeedNames(stdRoots, funs, nil, nil)
		if ((exps == nil) && (force == nil)) {
			return xaShakeModFinish(
				mod1,
				xaAirCollectUserRoots(xaCmodXcmfunord(mod1), xaCmodXcmlocals(mod1), nil),
				r0,
			)
		} else if (exps == nil) {
			tt := xaCmodTyptbl(mod1)
			st := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
			pubs := xaAirShakePubRoots(xaCmodXcmfunord(mod1), xaCmodXcmlocals(mod1), st, nil)
			return xaShakeModFinish(mod1, pubs, r0)
		} else {
			return xaShakeModFinish(mod1, exps, r0)
		}
	}
}

// Collect, in source order, user functions missing from the retained subsequence. A user override of a
// prelude name is still user code and must go through the same dead-definition checking.
func xaAirDroppedUserFns(names any, kept any, locals any, st any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else if (pairp(kept) && alEqual(alHead(names), alHead(kept))) {
		return xaAirDroppedUserFns(alTail(names), alTail(kept), locals, st, acc)
	} else if (alTruthy(xaAirEmbeddedStdFnP(alHead(names), locals)) &&
		(!(alTruthy(xaSbGetVal(alCat(" ?user_std:", alHead(names)), st))))) {
		return xaAirDroppedUserFns(alTail(names), kept, locals, st, acc)
	} else {
		return xaAirDroppedUserFns(alTail(names), kept, locals, st, alCons(alHead(names), acc))
	}
}

// Check user defs the reachability shake dropped (`-O1` name/arity checks, static types, `--strict-types`) like
// `--no-shake` and `--jit-aln`; an explicit `(export ...)` list drops unexported defs in every mode, so it is skipped.
func xaAirCheckDroppedUserFns(mod1u any, mod1s any) any {
	names := xaCmodXcmfunord(mod1u)
	kept := xaCmodXcmfunord(mod1s)
	if (alEq(names, kept) || (!(xaCmodXcmexports(mod1u) == nil))) {
		return true
	} else {
		tt := xaCmodTyptbl(mod1u)
		st := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
		dead := xaAirDroppedUserFns(names, kept, xaCmodXcmlocals(mod1u), st, nil)
		if (dead == nil) {
			return true
		} else {
			_pre := xaO2PreCheckDefunsWith(dead, xaCmodXcmfuns(mod1u), xaCmodXcmglobs(mod1u), nil, map[any]any{})
			v := alTail(alTail(alTail(mod1u)))
			_ty := xaInferTypesModOpts(xaCmodWithV(mod1u, alPut(alPut(v, 1, dead), 4, nil)), true, nil)
			return true
		}
	}
}

// Typecheck mode from process argv: `nil`, `t` (`--no-typecheck`) or `'strict` (`--strict-types`), rejecting both.
// !caps: (!io !try)
func xaAirCliTcMode() any {
	noTc := xaCliNoTypecheckP()
	strictTc := xaCliStrictTypesP()
	if (alTruthy(noTc) && alTruthy(strictTc)) {
		panic("CLI error: --strict-types cannot be combined with --no-typecheck")
	} else if alTruthy(noTc) {
		return true
	} else if alTruthy(strictTc) {
		return alSym("strict")
	} else {
		return nil
	}
}

// Run the shared frontend (macro expand, conditional stdlib embed, scan, uniqueness/caps, shake, `-O2` precheck/transforms, types) for AIR.
// !caps: (!jit !io !try)
func xaAirPrepCmodOpts(forms any, capsStr any, shk any, prof any, pure any, o2 any, contracts any, traceFn any, noStdHooksP any) any {
	return xaAirPrepCmodTc(
		forms,
		capsStr,
		shk,
		prof,
		pure,
		o2,
		contracts,
		traceFn,
		noStdHooksP,
		xaAirCliTcMode(),
		nil,
	)
}

// `xa-air-prep-cmod-opts` with an explicit typecheck mode (`nil`, `t` for `--no-typecheck`, or `'strict` for `--strict-types`)
// instead of reading process argv (so it needs no `!io`), and a non-nil `pre-p` for pre-macro-expanded forms: `t`, or
// the module privacy map their expansion enforced (`xa-expand-user-macros-try`).
// !caps: (!jit !try)
func xaAirPrepCmodTc(forms any, capsStr any, shk any, prof any, pure any, o2 any, contracts any, traceFn any, noStdHooksP any, tcMode any, preP any) any {
	return xaAirPrepCmodCore(
		forms,
		capsStr,
		shk,
		prof,
		pure,
		o2,
		contracts,
		traceFn,
		noStdHooksP,
		tcMode,
		preP,
		nil,
		nil,
	)
}

// AIR frontend preparation shared by every x86-64 / AArch64 build; `allow-stash` admits the host actor stash ops
// (`__xa_recv_stash_take` / `__xa_recv_stash_put`) for the trusted `tools/xa_eval_ext.aln` evaluator build only;
// `mt-opts` (xa-mt-opts-mk, or nil for a stock static ELF64) selects a multi-target object build.
// !caps: (!jit !try)
func xaAirPrepCmodCore(forms any, capsStr any, shk any, prof any, pure any, o2 any, contracts any, traceFn any, noStdHooksP any, tcMode any, preP any, allowStash any, mtOpts any) any {
	hd := xaAirPrepCmodHead(
		forms,
		capsStr,
		shk,
		prof,
		pure,
		o2,
		contracts,
		traceFn,
		noStdHooksP,
		tcMode,
		preP,
		allowStash,
		mtOpts,
	)
	return xaAirPrepCmodCanonTail(alAt(hd, 0), alAt(hd, 1), o2)
}

// Canonical frontend after `xa-air-prep-cmod-head`: the `-O2` declared-type precheck, then `-O2` precheck/transforms and
// the final type pass with every check inline, in sequential order. Besides `xa-air-prep-cmod-core`, it is the fallback
// that gives `xa-compile-air-m4b-elf-full-prof` its canonical errors.
// !caps: (!jit !try)
func xaAirPrepCmodCanonTail(mod1c any, mres0 any, o2 any) any {
	prety := func() any { if alTruthy(o2) { return xaO2PrecheckTypesWith(mod1c, mres0) }; return nil }()
	return alHead(xaAirPrepCmodTail(mod1c, mres0, o2, (!(prety == nil)), nil))
}

// Frontend through the caps check (plus the `-O2` `mres` table), returning `#(mod1c mres0)` for `xa-air-prep-cmod-tail`;
// the declared-type `-O2` precheck sits between the two halves so a caller may run it later. A non-nil `mt-opts` records
// the object target (FFI validation, target capability denials) and roots export-c / ffi-callback functions like
// `xa-air-prep-cmod-mt`.
// !caps: (!jit !try)
func xaAirPrepCmodHead(forms any, capsStr any, shk any, prof any, pure any, o2 any, contracts any, traceFn any, noStdHooksP any, tcMode any, preP any, allowStash any, mtOpts any) any {
	cspec := xaParseCapsSpec(capsStr)
	tfn := func() any { if (stringp(traceFn) && (alLen(traceFn) > 0)) { return traceFn }; return nil }()
	cflags0 := func() any { if (alTruthy(contracts) || (!(cspec == nil)) || (!(tfn == nil))) { return []any{contracts, cspec, nil, tfn} }; return nil }()
	strictTc := alEq(tcMode, alSym("strict"))
	noTc := ((!alTruthy(strictTc)) && (!(tcMode == nil)))
	cflags := xaCflagsWithMt(xaCflagsWithTc(cflags0, noTc, strictTc), mtOpts)
	upm := func() any { if alTruthy(preP) { return alCons(forms, func() any { if alEq(preP, true) { return nil }; return preP }()) }; return xaExpandUserMacrosPm(forms, allowStash, nil) }()
	uforms := alHead(upm)
	hasUserStd := (!(xaPrepUserStdDefs(uforms, nil) == nil))
	hmask := xaAirNeededHookMask(uforms, noStdHooksP, hasUserStd)
	needsPlp := xaAirRestApplyPlpP(uforms)
	needEmbed := alOr(
		(noStdHooksP == nil),
		func() any {
			return alOr(
				hasUserStd,
				func() any {
					return alOr(needsPlp, func() any { return ((!(tfn == nil)) || (!((hmask & 96) == 0))) })
				},
			)
		},
	)
	pforms := xaModLocalizeGenPrivs(xaPrepFormsOpts(uforms, needEmbed, allowStash), alTail(upm))
	stdRoots0 := xaAirStdRoots(
		noStdHooksP,
		func() any { if (alTruthy(shk) && alTruthy(noStdHooksP)) { return 0 }; return hmask }(),
		tfn,
	)
	stdRoots := func() any { if alTruthy(needsPlp) { return alCons("xa-std-proper-list-p", stdRoots0) }; return stdRoots0 }()
	mod0a := xaCmodNew()
	xcmo2 := func() any { if (alTruthy(o2) || (!(cflags == nil))) { return []any{o2, nil, nil, cflags} }; return nil }()
	mod0 := xaCmodUpd(
		mod0a,
		_prof,
		prof,
		_pure,
		func() any { if alTruthy(pure) { return true }; return true }(),
		_o2,
		xcmo2,
	)
	mod1r := xaScanTopLoopPre(pforms, mod0)
	mod1 := xaRstlLowerCmod(mod1r)
	mod1u := xaCheckUniqueMod(xaCheckFnCapsMod(mod1, (shk == nil)))
	mod1s := xaAirShakeMod(mod1u, shk, xaAirMtStdRoots(mtOpts, mod1, stdRoots), hasUserStd)
	_dead := xaAirCheckDroppedUserFns(mod1u, mod1s)
	mod1c := xaCheckCapsMod(func() any { if ((shk == nil) || (xaCmodCaps(mod1s) == nil)) { return mod1s }; return xaCheckFnCapsMod(mod1s, true) }())
	mres0 := func() any { if alTruthy(o2) { return xaO2MresBuild(xaCmodXcmfunord(mod1c), xaCmodXcmfuns(mod1c), nil) }; return nil }()
	return []any{mod1c, mres0}
}

// Shake roots for a multi-target object frontend: export-c and ffi-callback functions (plus the CLI entry points for
// non-library objects), as in `xa-air-prep-cmod-mt`; a stock build (nil mt-opts) keeps std-roots.
func xaAirMtStdRoots(mtOpts any, mod any, stdRoots any) any {
	if (mtOpts == nil) {
		return stdRoots
	} else {
		ffi := xaCmodFfi(mod)
		exps := func() any { if pairp(ffi) { return alTail(ffi) }; return nil }()
		expRoots := xaObjExportFnNames(exps, nil)
		cbRoots := xaObjCbFnNames(xaFfiCollectCallbacks(mod), nil)
		entRoots := func() any { if (nth(2, mtOpts) == nil) { return []any{"xa-cli-main", "main"} }; return nil }()
		return xaAppendFast(entRoots, xaAppendFast(cbRoots, xaAppendFast(expRoots, stdRoots)))
	}
}

// Frontend after the `-O2` declared-type precheck (`pre-done` tells whether it ran or is deferred): `-O2` precheck and
// transforms, then the final type pass; returns `(module . deferred-check)`, where `defer-gtyp` hands back the
// final pass's generic checker (see `xa-infer-types-mod-core`). A deferred check has not run yet when the annotation
// strip and later steps here raise, so only a caller that falls back to the canonical order may defer.
// !caps: (!jit !try)
func xaAirPrepCmodTail(mod1c any, mres0 any, o2 any, preDone any, deferGtyp any) any {
	mod1pre := func() any { if alTruthy(o2) { return xaO2PrecheckModWith(mod1c, mres0) }; return mod1c }()
	mod1t := func() any { if alTruthy(o2) { return nth(0, xaO2TransformModMresOpts(mod1pre, mres0, preDone)) }; return mod1pre }()
	tr := xaInferTypesModCore(mod1t, (!alTruthy(preDone)), true, deferGtyp)
	return alCons(xaTraceCacheRetcounts(alHead(tr)), alTail(tr))
}

// Standard AIR frontend preparation wrapper with stdlib hooks enabled.
// !caps: (!jit !io !try)
func xaAirPrepCmod(forms any, capsStr any, shk any, prof any, pure any, o2 any, contracts any, traceFn any) any {
	return xaAirPrepCmodOpts(forms, capsStr, shk, prof, pure, o2, contracts, traceFn, nil)
}

// Fused per-function AIR-H opt -> H-to-L -> AIR-L opt over a module's functions (module order), so only one
// function's intermediate forms are live at a time (no materialized H-opt or H2L module).
func xaAirOptHlFnsLoop(fns any, dataKinds any, acc any) any {
	if (fns == nil) {
		return reverse(acc)
	} else {
		return xaAirOptHlFnsLoop(
			alTail(fns),
			dataKinds,
			alCons(xaAirOptLFn(xaAirH2lFnWithData(xaAirOptHFn(alHead(fns)), dataKinds)), acc),
		)
	}
}

// Parallel worker running fused AIR-H opt -> H-to-L -> AIR-L opt over one contiguous slice of functions.
func xaAirOptHlParChunk(task any) any {
	return xaAirOptHlFnsLoop(alHead(task), alTail(task), nil)
}

// Build contiguous order-preserving chunks of functions paired with shared `data-kinds` for `pmap-vec`.
func xaAirOptHlSplitLoop(fns any, k any, nworkers any, q any, r any, dataKinds any, acc any) any {
	if (k >= nworkers) {
		return xaAirListToVec(reverse(acc))
	} else {
		ck := alWrap((q + func() any { if (k < r) { return 1 }; return 0 }()))
		pr := xaTakeDrop(fns, ck, nil)
		return xaAirOptHlSplitLoop(
			alTail(pr),
			alWrap((k + 1)),
			nworkers,
			q,
			r,
			dataKinds,
			alCons(alCons(alHead(pr), dataKinds), acc),
		)
	}
}

// Flatten ordered chunk result lists back into module function order.
func xaAirOptHlMergeLoop(resVec any, idx any, n any, accRev any) any {
	if (idx >= n) {
		return reverse(accRev)
	} else {
		return xaAirOptHlMergeLoop(resVec, alWrap((idx + 1)), n, xaRevPrepend(alAt(resVec, idx), accRev))
	}
}

// Run fused AIR-H opt -> H-to-L -> AIR-L opt across functions, using 8-way `pmap-vec` for >=24 functions.
func xaAirOptHlFns(fns any, dataKinds any) any {
	n := xaListLen(fns)
	if (n >= 24) {
		nw := 8
		tasks := xaAirOptHlSplitLoop(fns, 0, nw, alWrap(alDiv(n, nw)), alMod(n, nw), dataKinds, nil)
		resVec := pmapVec(xaAirOptHlParChunk, tasks)
		return xaAirOptHlMergeLoop(resVec, 0, alLen(resVec), nil)
	} else {
		return xaAirOptHlFnsLoop(fns, dataKinds, nil)
	}
}

// Run AIR-H optimization, H-to-L lowering, and AIR-L optimization (skipping opt passes when `fast-p` is set).
// The optimizing path fuses the per-function passes and runs the interprocedural effect fixpoint once on the
// final AIR-L functions: the intermediate H/H2L fixpoints only rewrite function effect masks, which no pass
// before the final fixpoint reads and which the fixpoint recomputes from instructions alone.
func xaAirOptCompileHmodOpts(fastP any, hmod any, noInlineP any) any {
	if alTruthy(fastP) {
		hlr := xaAirH2lMod(hmod)
		if alTruthy(xaAirErrP(hlr)) {
			panic(alTail(hlr))
		} else {
			return alTail(hlr)
		}
	} else if (!(pairp(hmod) && alEq(alHead(hmod), alSym("air-mod")))) {
		panic("xa-air-opt-h-mod: expected air-mod record")
	} else {
		hmod1 := func() any { if alTruthy(noInlineP) { return hmod }; return xaAirOptHInlineMod(hmod) }()
		dataKinds := xaAirH2lBuildDataKinds(xaAirModData(hmod1), map[any]any{})
		privP := xaAirVHasAttrP(xaAirModAttrs(hmod1), "privileged")
		lfns := xaAirLFixEffectsOpts(xaAirOptHlFns(xaAirModFuncs(hmod1), dataKinds), privP)
		return xaAirMkMod(xaAirModName(hmod1), xaAirModData(hmod1), lfns, xaAirModAttrs(hmod1))
	}
}

// Optimize and lower an AIR-H module to AIR-L with inlining enabled.
func xaAirOptCompileHmod(fastP any, hmod any) any {
	return xaAirOptCompileHmodOpts(fastP, hmod, nil)
}

// Optimize, verify AIR-H, lower H-to-L, optimize AIR-L, and verify AIR-L (enforcing verifier checks for sandbox/caps builds).
func xaAirOptVerifyHmodOpts(sb any, hmod any, noInlineP any) any {
	hor := func() any { if alTruthy(sb) { return xaAirOk(hmod) }; return xaAirOptHModOpts(hmod, noInlineP) }()
	if alTruthy(xaAirErrP(hor)) {
		panic(alTail(hor))
	} else {
		hmod1 := alTail(hor)
		vr1 := xaAirVerifyMod(hmod1)
		if (alHead(vr1) == nil) {
			panic(xaAirDrvJoinErrs(nth(1, vr1), ""))
		} else {
			hlr := xaAirH2lMod(hmod1)
			if alTruthy(xaAirErrP(hlr)) {
				panic(alTail(hlr))
			} else {
				lor := func() any { if alTruthy(sb) { return hlr }; return xaAirOptLMod(alTail(hlr)) }()
				if alTruthy(xaAirErrP(lor)) {
					panic(alTail(lor))
				} else {
					lmod := alTail(lor)
					vr2 := xaAirVerifyMod(lmod)
					if (alHead(vr2) == nil) {
						panic(xaAirDrvJoinErrs(nth(1, vr2), ""))
					} else {
						return lmod
					}
				}
			}
		}
	}
}

// Optimize, lower, and verify an AIR-H module with inlining enabled.
func xaAirOptVerifyHmod(sb any, hmod any) any {
	return xaAirOptVerifyHmodOpts(sb, hmod, nil)
}

// Find the last index `<= i` in `s` whose byte equals `ch`, returning `-1` if absent.
func xaStrLastByte(s any, ch any, i any) any {
	if (i < 0) {
		return -1
	} else if alEqual(alAt(s, i), ch) {
		return i
	} else {
		return xaStrLastByte(s, ch, (i - 1))
	}
}

// Extract the enclosing owner function name from a lifted-lambda symbol `__air_lam_<owner>_<id>`, or `nil`.
func xaAirLamOwner(fname any) any {
	n := alLen(fname)
	if ((n > 10) && alEqual(alSub(fname, 0, 10), "__air_lam_")) {
		us := xaStrLastByte(fname, 95, alWrap((n - 1)))
		if (us > 10) {
			return alSub(fname, 10, us)
		} else {
			return nil
		}
	} else {
		return nil
	}
}

// Assign `(xfn_lam_*, xclo_lam_*, arity)` entries in `fn-lbl-map` for lambda functions lifted by AIR lowering.
func xaAirRegLiftedLamsPfxLoop(funcs any, fnLblMap any, objpfx any, idx any) any {
	if (funcs == nil) {
		return fnLblMap
	} else {
		afn := alHead(funcs)
		fname := xaAirFnName(afn)
		if (xaSbGet(fname, fnLblMap) == nil) {
			owner := xaAirLamOwner(fname)
			ohit := func() any { if (owner == nil) { return nil }; return xaSbGet(owner, fnLblMap) }()
			ofid := func() any { if ((!(ohit == nil)) && pairp(alTail(alTail(alTail(alTail(ohit)))))) { return nth(3, alTail(ohit)) }; return nil }()
			flbl := xaCat3(objpfx, "xfn_lam_", alStr(idx))
			clbl := func() any { if (ofid == nil) { return xaCat3(objpfx, "xclo_lam_t_", alStr(idx)) }; return xaCat4(objpfx, "xclo_lam_f", alStr(ofid), alCat("_", alStr(idx))) }()
			arity := xaListLen(xaAirFnParams(afn))
			return xaAirRegLiftedLamsPfxLoop(
				alTail(funcs),
				xaSbPut(fname, []any{flbl, clbl, arity}, fnLblMap),
				objpfx,
				(idx + 1),
			)
		} else {
			return xaAirRegLiftedLamsPfxLoop(alTail(funcs), fnLblMap, objpfx, idx)
		}
	}
}

// Register lifted AIR lambda labels with an empty object prefix.
func xaAirRegLiftedLamsLoop(funcs any, fnLblMap any, idx any) any {
	return xaAirRegLiftedLamsPfxLoop(funcs, fnLblMap, "", idx)
}

// Emit static closure records (`xclo_lam_*`) in `.data` for lifted AIR lambda functions.
func xaAirEmitLamClosLoop(funcs any, fnLblMap any, topFn any, funs any, dacc any) any {
	if (funcs == nil) {
		return dacc
	} else {
		afn := alHead(funcs)
		fname := xaAirFnName(afn)
		if ((xaSbGet(fname, funs) == nil) && (!(alEqual(fname, topFn)))) {
			hit := xaSbGet(fname, fnLblMap)
			if (hit == nil) {
				return xaAirEmitLamClosLoop(alTail(funcs), fnLblMap, topFn, funs, dacc)
			} else {
				spec := alTail(hit)
				flbl := nth(0, spec)
				clbl := nth(1, spec)
				arity := nth(2, spec)
				return xaAirEmitLamClosLoop(
					alTail(funcs),
					fnLblMap,
					topFn,
					funs,
					xaRtDataBclo(clbl, flbl, arity, dacc),
				)
			}
		} else {
			return xaAirEmitLamClosLoop(alTail(funcs), fnLblMap, topFn, funs, dacc)
		}
	}
}

// Append static closure records for all lifted AIR lambdas onto `cmod`'s data section.
func xaAirEmitLamClos(funcs any, fnLblMap any, topFn any, cmod any) any {
	dacc := xaAirEmitLamClosLoop(funcs, fnLblMap, topFn, xaCmodXcmfuns(cmod), xaCmodXcmdata(cmod))
	return xaCmodUpd(cmod, _data, dacc)
}

// Attach a `("prof-fid" fid)` attribute to an AIR function so the x86-64 AIR backend emits `--profile` counters.
func xaAirAttachProfFidOne(afn any, funs any, topFn any) any {
	fname := xaAirFnName(afn)
	fhit := func() any { if alEqual(fname, topFn) { return nil }; return xaSbGet(fname, funs) }()
	if (fhit == nil) {
		return afn
	} else {
		return xaAirMkFn(
			xaAirFnName(afn),
			xaAirFnParams(afn),
			xaAirFnRets(afn),
			xaAirFnEffects(afn),
			xaAirFnCaps(afn),
			xaAirFnBlocks(afn),
			xaAirFnValtbl(afn),
			xaAirFnValord(afn),
			xaAirFnBlkidx(afn),
			alCons([]any{"prof-fid", alHead(alTail(fhit))}, xaAirFnAttrs(afn)),
		)
	}
}

// Attach profiling function IDs across a list of AIR functions.
func xaAirAttachProfFidsLoop(funcs any, funs any, topFn any, acc any) any {
	if (funcs == nil) {
		return reverse(acc)
	} else {
		return xaAirAttachProfFidsLoop(
			alTail(funcs),
			funs,
			topFn,
			alCons(xaAirAttachProfFidOne(alHead(funcs), funs, topFn), acc),
		)
	}
}

// Pre-intern AIR module strings, symbols, bignums and quoted vectors (one quote per `vec` label) before workers fork.
func xaAirPreinternDataLoop(items any, mod any) any {
	if (items == nil) {
		return mod
	} else {
		it := alHead(items)
		kind := nth(1, it)
		payload := nth(2, it)
		if (alEqual(kind, "string") || (alEqual(kind, "bytes") && stringp(payload))) {
			if (alLen(payload) > 0) {
				return xaAirPreinternDataLoop(alTail(items), alTail(xaCmodInternStr(payload, mod)))
			} else {
				return xaAirPreinternDataLoop(alTail(items), mod)
			}
		} else if alEqual(kind, "symbol") {
			low := stringDowncase(alStr(payload))
			if alEqual(low, "t") {
				return xaAirPreinternDataLoop(alTail(items), mod)
			} else {
				return xaAirPreinternDataLoop(alTail(items), alTail(xaCmodInternSym(low, mod)))
			}
		} else if alEqual(kind, "bigint") {
			dec := func() any { if stringp(payload) { return payload }; return numberToString(payload) }()
			return xaAirPreinternDataLoop(alTail(items), alTail(xaCmodInternBig(dec, mod)))
		} else {
			return xaAirPreinternDataLoop(alTail(items), xaCmodPreregQuoteItem(it, mod))
		}
	}
}

// Compile forms through the AIR frontend, verify AIR-H, and print the textual AIR-H module (`--emit-air`).
// !caps: (!jit !io !try)
func xaEmitAirText(forms any, capsStr any, shk any, o2 any) any {
	cmod := xaAirPrepCmod(forms, capsStr, shk, nil, true, o2, nil, nil)
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod), 0)
	lr := xaAirLLowerModCmodOpts(cmod, topFn, []any{"module", true, nil})
	if alTruthy(xaAirErrP(lr)) {
		panic(alTail(lr))
	} else {
		hmod := alTail(lr)
		vr := xaAirVerifyMod(hmod)
		if (alHead(vr) == nil) {
			panic(xaAirDrvJoinErrs(nth(1, vr), ""))
		} else {
			return xaAirPrintMod(hmod)
		}
	}
}

// Compile forms through AIR-H, H-to-L lowering, optimization, and verification, printing textual AIR-L (`--emit-air-l`).
// !caps: (!jit !io !try)
func xaEmitAirLText(forms any, capsStr any, shk any, o2 any) any {
	cmod := xaAirPrepCmod(forms, capsStr, shk, nil, true, o2, nil, nil)
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod), 0)
	lr := xaAirLLowerModCmodOpts(cmod, topFn, []any{"module", true, nil})
	if alTruthy(xaAirErrP(lr)) {
		panic(alTail(lr))
	} else {
		lmod := xaAirOptVerifyHmod(xaCmodSandboxP(cmod), alTail(lr))
		return xaAirPrintMod(lmod)
	}
}

// Parse textual AIR-H, verify it, lower to AIR-L, verify AIR-L, and print the resulting AIR-L text.
func xaAirH2lText(src any) any {
	pr := xaAirParseStr(src)
	if (alHead(pr) == nil) {
		panic(alTail(pr))
	} else {
		hmod := alTail(pr)
		vr1 := xaAirVerifyMod(hmod)
		if (alHead(vr1) == nil) {
			panic(xaAirDrvJoinErrs(nth(1, vr1), ""))
		} else {
			lr := xaAirH2lMod(hmod)
			if alTruthy(xaAirErrP(lr)) {
				panic(alTail(lr))
			} else {
				lmod := alTail(lr)
				vr2 := xaAirVerifyMod(lmod)
				if (alHead(vr2) == nil) {
					panic(xaAirDrvJoinErrs(nth(1, vr2), ""))
				} else {
					return xaAirPrintMod(lmod)
				}
			}
		}
	}
}

// Convenience wrapper lowering raw Alien source text directly to textual AIR-H.
func xaAirLowerSrcHText(src any) any {
	r := xaAirLowerToText("src_mod", src)
	if alTruthy(xaAirErrP(r)) {
		panic(alTail(r))
	} else {
		return alTail(r)
	}
}

// Convenience wrapper lowering raw Alien source text directly to textual AIR-L.
func xaAirLowerSrcLText(src any) any {
	r := xaAirLowerToLText("src_mod", src)
	if alTruthy(xaAirErrP(r)) {
		panic(alTail(r))
	} else {
		return alTail(r)
	}
}

// Walk newly prepended cmod .data entries (from cur down to stop-tail) and extract each emitted `xjtbl_*`
// jump table as `(jtbl-lbl tgt1 tgt2 ...)` with deduplicated target labels in emission order.
func xaDumpAirMirExtractJtbls(cur any, stopTail any, tgts any, tseen any, acc any) any {
	if ((cur == nil) || alEq(cur, stopTail)) {
		return acc
	} else {
		it := alHead(cur)
		op := func() any { if (pairp(it) && numberp(alHead(it))) { return alHead(it) }; return -1 }()
		if ((op == 47) && pairp(alTail(it)) && stringp(nth(1, it))) {
			tgt := nth(1, it)
			if alHas(tseen, tgt) {
				return xaDumpAirMirExtractJtbls(alTail(cur), stopTail, tgts, tseen, acc)
			} else {
				return xaDumpAirMirExtractJtbls(alTail(cur), stopTail, alCons(tgt, tgts), alPut(tseen, tgt, true), acc)
			}
		} else if ((op == 0) &&
			pairp(alTail(it)) &&
			stringp(nth(1, it)) &&
			alTruthy(func() any {
				s := nth(1, it)
				return ((alLen(s) >= 6) && alEqual(alSub(s, 0, 6), "xjtbl_"))
			}())) {
			return xaDumpAirMirExtractJtbls(
				alTail(cur),
				stopTail,
				nil,
				map[any]any{},
				alCons(alCons(nth(1, it), tgts), acc),
			)
		} else {
			return xaDumpAirMirExtractJtbls(alTail(cur), stopTail, nil, map[any]any{}, acc)
		}
	}
}

// Serialize a list of escaped string labels as space-separated S-expression elements, closing with `)`.
func xaDumpAirMirJtblStrs(xs any, acc any) any {
	if (xs == nil) {
		return xaJoinRev(alCons(")", acc))
	} else {
		return xaDumpAirMirJtblStrs(alTail(xs), alCons(xaIrSexpEsc(alHead(xs)), alCons(" ", acc)))
	}
}

// Serialize extracted jump-table entries `((jtbl-lbl tgt ...) ...)` for one MIR function entry.
func xaDumpAirMirJtblsSexpLoop(jtbls any, acc any) any {
	if (jtbls == nil) {
		return xaJoinRev(alCons(")", acc))
	} else {
		jt := alHead(jtbls)
		item := xaCat3("(", xaIrSexpEsc(alHead(jt)), xaDumpAirMirJtblStrs(alTail(jt), nil))
		return xaDumpAirMirJtblsSexpLoop(
			alTail(jtbls),
			alCons(item, func() any { if (alTail(acc) == nil) { return acc }; return alCons(" ", acc) }()),
		)
	}
}

// Serialize a function's emitted jump-table target lists (`nil` when none) for `(xa-air-mir-dump ...)`.
func xaDumpAirMirJtblsSexp(jtbls any) any {
	if (jtbls == nil) {
		return "nil"
	} else {
		return xaDumpAirMirJtblsSexpLoop(jtbls, []any{"("})
	}
}

// Dump AIR-H, AIR-L, and AIR-lowered x86-64 MIR for external machine verification (alien-ir-verify --file).
// Format:
//   (xa-air-mir-dump <mode-str> <air-h-mod> <air-l-mod> ((<fn-lbl> <n-gc-slots> <tot-bytes> <noguard-p> <insts> <jtbls>) ...))
func xaDumpAirMirFnsLoop(funcs any, fnLblMap any, dataMap any, cmod any, acc any) any {
	if (funcs == nil) {
		return xaJoinRev(alCons(")", acc))
	} else {
		afn := alHead(funcs)
		oldData := xaCmodXcmdata(cmod)
		res := xaBeX64CompileFnOpts(afn, fnLblMap, dataMap, cmod, nil, true)
		if alTruthy(xaAirErrP(res)) {
			panic(alTail(res))
		} else {
			payload := alTail(res)
			irList := nth(0, payload)
			newCmod := nth(1, payload)
			meta := nth(2, payload)
			nGcSlots := nth(1, meta)
			totBytes := nth(2, meta)
			noguardP := xaAirVHasAttrP(xaAirFnAttrs(afn), "noguard")
			opt := xaPeepholeForMod(irList, newCmod)
			ninsts := xaNormInsts(opt)
			flbl := xaBeX64FnLbl(xaAirFnName(afn), fnLblMap)
			jtbls := xaDumpAirMirExtractJtbls(xaCmodXcmdata(newCmod), oldData, nil, map[any]any{}, nil)
			entry := xaCat5(
				xaCat5("(", xaIrSexpEsc(flbl), " ", alStr(nGcSlots), " "),
				alStr(totBytes),
				func() any { if alTruthy(noguardP) { return " t\n" }; return " nil\n" }(),
				xaIrSexpList(ninsts),
				xaCat3(" ", xaDumpAirMirJtblsSexp(jtbls), ")\n"),
			)
			return xaDumpAirMirFnsLoop(alTail(funcs), fnLblMap, dataMap, newCmod, alCons(entry, acc))
		}
	}
}

// Lower and optimize a module through AIR-H, AIR-L, and x86-64 MIR, serializing all three
// stages into one `(xa-air-mir-dump ...)` S-expression for the IR verifier.
// !caps: (!jit !io !try)
func xaDumpAirMirSexpCore(forms any, m4bP any, o2 any) any {
	cmod0 := func() any { if alTruthy(m4bP) { return xaAirPrepCmodOpts(forms, "all", true, nil, true, o2, nil, nil, true) }; return xaAirPrepCmod(forms, "all", nil, nil, true, o2, nil, nil) }()
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0)
	fnLblMap0 := xaAirBuildFnLblMap(cmod0, topFn)
	lr := xaAirLLowerModCmodOpts(cmod0, topFn, []any{"module", true, nil})
	hmod := func() any { if alTruthy(xaAirErrP(lr)) { return func() any { panic(alTail(lr)) }() }; return alTail(lr) }()
	hfuncs0 := xaAirModFuncs(hmod)
	modData := xaAirModData(hmod)
	fnLblMap := xaAirRegLiftedLamsLoop(hfuncs0, fnLblMap0, 0)
	cmod0b := xaAirEmitLamClos(hfuncs0, fnLblMap, topFn, cmod0)
	dataMap := xaAirBuildDataMapLoop(modData, map[any]any{})
	lmod := xaAirOptCompileHmod(nil, hmod)
	sh := xaAirPrintMod(hmod)
	sl := xaAirPrintMod(lmod)
	smir := xaDumpAirMirFnsLoop(xaAirModFuncs(lmod), fnLblMap, dataMap, cmod0b, alCons("(\n", nil))
	modeStr := func() any {
		if alTruthy(m4bP) {
			if alTruthy(o2) {
				return "\"air-m4b-o2\""
			} else {
				return "\"air-m4b\""
			}
		} else if alTruthy(o2) {
			return "\"air-o2\""
		} else {
			return "\"air\""
		}
	}()
	return xaCat5(xaCat4("(xa-air-mir-dump ", modeStr, "\n", sh), "\n", sl, "\n", alCat(smir, ")\n"))
}

// Dump default `-O1` AIR-H/AIR-L/MIR verification S-expressions to `out-path` (used by `alien-ir-verify`).
// !caps: (!fs-rw !jit !io !try)
func xaDumpAirMirTo(forms any, outPath any) any {
	src := xaDumpAirMirSexpCore(forms, nil, nil)
	_ = writeFile(outPath, src)
	return "OK"
}

// Dump `-O2` AIR-H/AIR-L/MIR verification S-expressions to `out-path` for independent `-O2` auditing.
// !caps: (!fs-rw !jit !io !try)
func xaDumpAirMirO2To(forms any, outPath any) any {
	src := xaDumpAirMirSexpCore(forms, nil, true)
	_ = writeFile(outPath, src)
	return "OK"
}

// Dump M4b-enabled AIR-H/AIR-L/MIR verification S-expressions to `out-path` for M4b backend checks.
// !caps: (!fs-rw !jit !io !try)
func xaDumpAirM4bMirTo(forms any, outPath any) any {
	src := xaDumpAirMirSexpCore(forms, true, nil)
	_ = writeFile(outPath, src)
	return "OK"
}

// Compile each AIR-L function through the x86-64 backend as the shipped build does (peephole, normalize), returning
// the reversed list of per-function instruction chunks.
func xaAirLeanCodeLoop(funcs any, fnLblMap any, dataMap any, cmod any, acc any) any {
	if (funcs == nil) {
		return acc
	} else {
		afn := alHead(funcs)
		res := xaBeX64CompileFnOpts(afn, fnLblMap, dataMap, cmod, nil, true)
		if alTruthy(xaAirErrP(res)) {
			panic(alTail(res))
		} else {
			payload := alTail(res)
			newCmod := nth(1, payload)
			opt := xaPeepholeForMod(nth(0, payload), newCmod)
			return xaAirLeanCodeLoop(alTail(funcs), fnLblMap, dataMap, newCmod, alCons(xaNormInsts(opt), acc))
		}
	}
}

// Concatenate reversed per-function chunks into one forward instruction stream.
func xaAirLeanConcatRev(chunks any, acc any) any {
	if (chunks == nil) {
		return acc
	} else {
		return xaAirLeanConcatRev(alTail(chunks), xaAppendFast(alHead(chunks), acc))
	}
}

// Record every string operand of insts as a referenced name and every `(0 lbl)` as a defined label, returning
// `(refs . defs)` sets (non-label strings such as condition codes are harmless extra references).
func xaAirLeanLabelSets(insts any, refs any, defs any) any {
	if (insts == nil) {
		return alCons(refs, defs)
	} else {
		ins := alHead(insts)
		if ((alHead(ins) == 0) && stringp(nth(1, ins))) {
			return xaAirLeanLabelSets(alTail(insts), refs, xaSbPut(nth(1, ins), true, defs))
		} else {
			return xaAirLeanLabelSets(alTail(insts), xaAirLeanStrOps(alTail(ins), refs), defs)
		}
	}
}

// Add the string operands of one instruction to the reference set.
func xaAirLeanStrOps(ops any, refs any) any {
	if (ops == nil) {
		return refs
	} else if stringp(alHead(ops)) {
		return xaAirLeanStrOps(alTail(ops), xaSbPut(alHead(ops), true, refs))
	} else {
		return xaAirLeanStrOps(alTail(ops), refs)
	}
}

// Seed the label table with a distinct 16-byte-spaced address past the code region for every referenced name the
// stream does not define (runtime routines, data and runtime-template labels), so external branches stay rel32.
func xaAirLeanSeedExt(names any, defs any, va any, tbl any) any {
	if (names == nil) {
		return tbl
	} else if alTruthy(xaSbHasP(alHead(names), defs)) {
		return xaAirLeanSeedExt(alTail(names), defs, va, tbl)
	} else {
		return xaAirLeanSeedExt(alTail(names), defs, alWrap((va + 16)), xaLblPut(alHead(names), va, tbl))
	}
}

// Lower forms through the shaken `air-m4b` x86-64 pipeline (`-O1` or `-O2`), relax the user code exactly like the
// ELF writer, and render every MIR instruction as a Lean 4 `RawEncCheck` obligation (`.invalidOp` fails closed for
// any opcode the model does not cover).
// !caps: (!jit !io !try)
func xaDumpAirLeanCore(forms any, o2 any) any {
	cmod0 := xaAirPrepCmodOpts(forms, "all", true, nil, true, o2, nil, nil, true)
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0)
	fnLblMap0 := xaAirBuildFnLblMap(cmod0, topFn)
	lr := xaAirLLowerModCmodOpts(cmod0, topFn, []any{"module", true, nil})
	hmod := func() any { if alTruthy(xaAirErrP(lr)) { return func() any { panic(alTail(lr)) }() }; return alTail(lr) }()
	hfuncs0 := xaAirModFuncs(hmod)
	fnLblMap := xaAirRegLiftedLamsLoop(hfuncs0, fnLblMap0, 0)
	cmod0b := xaAirEmitLamClos(hfuncs0, fnLblMap, topFn, cmod0)
	dataMap := xaAirBuildDataMapLoop(xaAirModData(hmod), map[any]any{})
	lmod := xaAirOptCompileHmod(nil, hmod)
	code := xaAirLeanConcatRev(xaAirLeanCodeLoop(xaAirModFuncs(lmod), fnLblMap, dataMap, cmod0b, nil), nil)
	sets := xaAirLeanLabelSets(code, map[any]any{}, map[any]any{})
	seed := xaAirLeanSeedExt(mapKeys(alHead(sets)), alTail(sets), 71303168, nil)
	rel := xaRelaxCodeChunk(code, 176, 4194304, seed)
	tbl := nth(1, rel)
	__th_1 := nil
	__th_2 := xaLeanCollectIrRaw(nth(2, rel), 176, 4194304, tbl, __th_1)
	__th_3 := reverse(__th_2)
	return xaLeanFormatLiveIr(__th_3)
}

// Compile forms through AIR at `-O1` and write the generated Lean 4 live-IR verification module to `out-path`.
// !caps: (!fs-rw !jit !io !try)
func xaDumpAirLeanTo(forms any, outPath any) any {
	src := xaDumpAirLeanCore(forms, nil)
	_ = writeFile(outPath, src)
	return "OK"
}

// Compile forms through AIR at `-O2` and write the generated Lean 4 live-IR verification module to `out-path`.
// !caps: (!fs-rw !jit !io !try)
func xaDumpAirLeanO2To(forms any, outPath any) any {
	src := xaDumpAirLeanCore(forms, true)
	_ = writeFile(outPath, src)
	return "OK"
}

// Sequentially compile AIR-L functions through the x86-64 AIR backend, peephole-optimize, and stream into `sst`.
func xaAirCompileFnsTgtLoop(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, sst any, target any) any {
	if (funcs == nil) {
		return alCons(cmod, sst)
	} else {
		afn := alHead(funcs)
		res := xaBeX64CompileFnWithTgt(
			afn,
			fnLblMap,
			dataMap,
			cmod,
			fastRaP,
			(!(xaCmodSandboxP(cmod) == nil)),
			target,
		)
		if alTruthy(xaAirErrP(res)) {
			panic(alTail(res))
		} else {
			payload := alTail(res)
			irList := nth(0, payload)
			newCmod := nth(1, payload)
			opt := xaPeepholeForMod(irList, newCmod)
			nsst := xaStreamAddFnIr(opt, 4194304, sst)
			return xaAirCompileFnsTgtLoop(alTail(funcs), fnLblMap, dataMap, newCmod, fastRaP, nsst, target)
		}
	}
}

// Sequentially compile AIR-L functions using the default x86-64 RA target.
func xaAirCompileFnsLoop(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, sst any) any {
	return xaAirCompileFnsTgtLoop(funcs, fnLblMap, dataMap, cmod, fastRaP, sst, xaAirRaTargetX64())
}

// Worker inner loop compiling one slice of AIR-L functions into a chunk-relative x86-64 byte stream and label list.
func xaAirParCompileChunkLoop(funcs any, fnLblMap any, dataMap any, mod any, fastRaP any, sst any, sdefs any, target any) any {
	if (funcs == nil) {
		return []any{mod, sst, sdefs}
	} else {
		afn := alHead(funcs)
		res := xaBeX64CompileFnWithTgt(
			afn,
			fnLblMap,
			dataMap,
			mod,
			fastRaP,
			(!(xaCmodSandboxP(mod) == nil)),
			target,
		)
		if alTruthy(xaAirErrP(res)) {
			panic(alTail(res))
		} else {
			payload := alTail(res)
			irList := nth(0, payload)
			newMod := nth(1, payload)
			opt := func() any { if alTruthy(xaCmodSandboxP(newMod)) { return xaPeepholeForMod(irList, newMod) }; return xaPeepholeO2(irList) }()
			streamed := xaParStreamFn(opt, sst, sdefs)
			nsst := alHead(streamed)
			nsdefs := alTail(streamed)
			return xaAirParCompileChunkLoop(
				alTail(funcs),
				fnLblMap,
				dataMap,
				xaParResetCode(newMod),
				fastRaP,
				nsst,
				nsdefs,
				target,
			)
		}
	}
}

// Parallel x86-64 AIR codegen worker producing a 16-byte-aligned packed `i64-vec` chunk, relocations, and interned literals.
func xaAirParCompileChunk(task any) any {
	baseId := nth(0, task)
	chunkFuncs := nth(1, task)
	mod1b := nth(2, task)
	fnLblMap := nth(3, task)
	dataMap := nth(4, task)
	fastRaP := nth(5, task)
	m0 := xaCmodUpd(
		mod1b,
		_code,
		nil,
		_cold,
		nil,
		_id,
		baseId,
		_lams,
		nil,
		_symord,
		nil,
		_strord,
		nil,
		_bigord,
		nil,
		_quos,
		nil,
		_data,
		nil,
	)
	target := xaAirRaTargetX64()
	res := xaAirParCompileChunkLoop(
		chunkFuncs,
		fnLblMap,
		dataMap,
		m0,
		fastRaP,
		xaStreamNew(0, nil),
		nil,
		target,
	)
	mf := alHead(res)
	csst := nth(1, res)
	sdefs := nth(2, res)
	cpos0 := alHead(csst)
	cpad := xaAlign16Pad(cpos0)
	cpos := alWrap((cpos0 + cpad))
	cacc := xaPushNops(cpad, nth(2, csst))
	packed := xaParPackCacc(cacc, 0, nil, nil)
	return []any{
		cpos,
		nth(0, packed),
		nth(1, packed),
		nth(2, packed),
		sdefs,
		xaCmodXcmcold(mf),
		xaCmodXcmsymord(mf),
		xaCmodXcmstrord(mf),
		xaCmodXcmbigord(mf),
		xaCmodXcmquos(mf),
		xaCmodXcmdata(mf),
	}
}

// Deterministic round-robin bucket distributor for balanced parallel compilation chunks
func xaAirRrDealLoop(items any, k any, nworkers any, bmap any) any {
	if (items == nil) {
		return bmap
	} else {
		cur := xaSbGetVal(k, bmap)
		nbmap := xaSbPut(k, alCons(alHead(items), cur), bmap)
		nk := alWrap((k + 1))
		nk2 := func() any { if (nk >= nworkers) { return 0 }; return nk }()
		return xaAirRrDealLoop(alTail(items), nk2, nworkers, nbmap)
	}
}

// Pack round-robin dealt worker buckets into a vector of parallel compile tasks with disjoint label-ID ranges.
func xaAirRrBuildChunksLoop(bmap any, k any, nworkers any, id0 any, idStep any, a1 any, a2 any, a3 any, a4 any, a5 any, acc any) any {
	if (k >= nworkers) {
		return xaAirListToVec(reverse(acc))
	} else {
		task := []any{(id0 + ((k + 1) * idStep)), reverse(xaSbGetVal(k, bmap)), a1, a2, a3, a4, a5}
		return xaAirRrBuildChunksLoop(
			bmap,
			alWrap((k + 1)),
			nworkers,
			id0,
			idStep,
			a1,
			a2,
			a3,
			a4,
			a5,
			alCons(task, acc),
		)
	}
}

// Split a worklist round-robin across `nworkers` parallel compile tasks with non-overlapping label-ID blocks.
func xaAirSplitChunksRr(items any, nworkers any, id0 any, idStep any, a1 any, a2 any, a3 any, a4 any, a5 any) any {
	bmap := xaAirRrDealLoop(items, 0, nworkers, map[any]any{})
	return xaAirRrBuildChunksLoop(bmap, 0, nworkers, id0, idStep, a1, a2, a3, a4, a5, nil)
}

// Drop bulky `funs`, `tops`, and `typtbl` payloads from `cmod` before cloning it to parallel workers (when profiling is off).
func xaAirStripCmodWorker(cmodp any, prof any) any {
	if (prof == nil) {
		m1 := xaCmodUpd(cmodp, _funs, nil, _tops, nil)
		if (xaCmodTyptbl(m1) == nil) {
			return m1
		} else {
			return xaCmodSetTyptbl(m1, nil)
		}
	} else {
		return cmodp
	}
}

// Compile AIR-L functions via 8-way `pmap-vec` parallelism when `>= 48` non-sandbox functions exist, else sequentially.
func xaAirParCompileFns(funcs any, modData any, fnLblMap any, dataMap any, cmod any, fastRaP any, sst0 any) any {
	nAirFns := xaListLen(funcs)
	if ((nAirFns >= 48) && (xaCmodSandboxP(cmod) == nil)) {
		cmodp := xaCmodPreregQuoteDm(dataMap, xaAirPreinternDataLoop(modData, cmod))
		cmodw := xaAirStripCmodWorker(cmodp, xaCmodXcmprof(cmodp))
		nworkers := 8
		id0 := xaCmodXcmid(cmodp)
		tasks := xaAirSplitChunksRr(funcs, nworkers, id0, 10000000, cmodw, fnLblMap, dataMap, fastRaP, nil)
		resVec := pmapVec(xaAirParCompileChunk, tasks)
		pos0 := alHead(sst0)
		pad0 := xaAlign16Pad(pos0)
		pos0a := alWrap((pos0 + pad0))
		acc0a := xaPushNops(pad0, nth(2, sst0))
		return xaParMergeChunksOpts(
			resVec,
			0,
			cmodp,
			4194304,
			pos0a,
			nth(1, sst0),
			acc0a,
			xaCmodXcmcold(cmodp),
			xaCmodXcmsyms(cmodp),
			xaCmodXcmsymord(cmodp),
			xaCmodXcmstrs(cmodp),
			xaCmodXcmstrord(cmodp),
			xaCmodXcmbigs(cmodp),
			xaCmodXcmbigord(cmodp),
			xaCmodXcmquos(cmodp),
			xaCmodXcmdata(cmodp),
			true,
		)
	} else {
		return xaAirCompileFnsLoop(funcs, fnLblMap, dataMap, cmod, fastRaP, sst0)
	}
}

// Compile one native runtime routine on the live path, retaining any module data it emits.
func xaAirParRtCompileOne(form any, targetS any, sigs any, fnLblMap any, dataMap any, mod any, target any) any {
	afn := xaAirRtLowerRoutineSigs(form, targetS, sigs)
	res := xaBeX64CompileFnWithTgt(
		afn,
		fnLblMap,
		dataMap,
		mod,
		nil,
		(!(xaCmodSandboxP(mod) == nil)),
		target,
	)
	if alTruthy(xaAirErrP(res)) {
		panic(alTail(res))
	} else {
		payload := alTail(res)
		newMod := nth(1, payload)
		ir := alHead(payload)
		opt := func() any { if alTruthy(xaCmodSandboxP(newMod)) { return xaPeepholeForMod(ir, newMod) }; return xaPeepholeO2(ir) }()
		return []any{opt, xaParResetCode(newMod), afn}
	}
}

// Emit one runtime chunk in the original round-robin order, linking the preassembled template of each routine that
// has one (index from `xa-air-m4b-tmpl-index`). Both paths start routines with alignment directives on a 16-byte
// boundary, so a single template layout reproduces the live bytes at any chunk position.
func xaAirParRtLowerCompileLoop(rforms any, targetS any, sigs any, bcloTbl any, fnLblMap any, dataMap any, mod any, sst any, sdefs any, target any, bacc any, tmpl any) any {
	if (rforms == nil) {
		return []any{mod, sst, sdefs, reverse(bacc)}
	} else {
		form := alHead(rforms)
		start := xaAirM4bTmplFind(tmpl, xaAirRtRoutineName(form), mod)
		if (start == nil) {
			res := xaAirParRtCompileOne(form, targetS, sigs, fnLblMap, dataMap, mod, target)
			opt := alHead(res)
			sst1 := func() any { if alTruthy(xaAirM4bTmplAlignP(opt)) { return xaAirM4bTmplAlign(sst) }; return sst }()
			nsst := xaStreamAddFnIr(opt, 0, sst1)
			nsdefs := xaParCollectStrDefs(opt, nth(1, nsst), sdefs)
			nbacc := func() any { if (bcloTbl == nil) { return bacc }; return alCons(xaAirRtFnBcloList(nth(2, res), bcloTbl), bacc) }()
			return xaAirParRtLowerCompileLoop(
				alTail(rforms),
				targetS,
				sigs,
				bcloTbl,
				fnLblMap,
				dataMap,
				nth(1, res),
				nsst,
				nsdefs,
				target,
				nbacc,
				tmpl,
			)
		} else {
			res := xaAirM4bTmplLink(tmpl, start, mod, sst, sdefs)
			return xaAirParRtLowerCompileLoop(
				alTail(rforms),
				targetS,
				sigs,
				bcloTbl,
				fnLblMap,
				dataMap,
				alHead(res),
				nth(1, res),
				nth(2, res),
				target,
				func() any { if (bcloTbl == nil) { return bacc }; return alCons(nth(3, res), bacc) }(),
				tmpl,
			)
		}
	}
}

// Parallel worker fusing runtime routine lowering with x86-64 codegen; returns the `xa-air-par-compile-chunk`
// record plus a 12th element: the chunk's per-routine builtin-closure label lists (nil when not collected).
func xaAirParRtLowerCompileChunk(task any) any {
	baseId := nth(0, task)
	chunkRforms := nth(1, task)
	mod1b := nth(2, task)
	fnLblMap := nth(3, task)
	dataMap := nth(4, task)
	sigs := nth(5, task)
	opts := nth(6, task)
	m0 := xaCmodUpd(
		mod1b,
		_code,
		nil,
		_cold,
		nil,
		_id,
		baseId,
		_lams,
		nil,
		_symord,
		nil,
		_strord,
		nil,
		_bigord,
		nil,
		_quos,
		nil,
		_data,
		nil,
	)
	target := xaAirRaTargetX64()
	res := xaAirParRtLowerCompileLoop(
		chunkRforms,
		nth(0, opts),
		sigs,
		nth(1, opts),
		fnLblMap,
		dataMap,
		m0,
		xaStreamNew(0, nil),
		nil,
		target,
		nil,
		nth(2, opts),
	)
	mf := nth(0, res)
	csst := nth(1, res)
	cpos0 := alHead(csst)
	cpad := xaAlign16Pad(cpos0)
	cpos := alWrap((cpos0 + cpad))
	cacc := xaPushNops(cpad, nth(2, csst))
	packed := xaParPackCacc(cacc, 0, nil, nil)
	return []any{
		cpos,
		nth(0, packed),
		nth(1, packed),
		nth(2, packed),
		nth(2, res),
		xaCmodXcmcold(mf),
		xaCmodXcmsymord(mf),
		xaCmodXcmstrord(mf),
		xaCmodXcmbigord(mf),
		xaCmodXcmquos(mf),
		xaCmodXcmdata(mf),
		nth(3, res),
	}
}

// Re-interleaves the per-chunk lists (element 11 of each round-robin worker result) back into module order.
func xaAirRrUnchunkLoop(cvecs any, j any, n any, nworkers any, acc any) any {
	if (j >= n) {
		return reverse(acc)
	} else {
		return xaAirRrUnchunkLoop(
			cvecs,
			alWrap((j + 1)),
			n,
			nworkers,
			alCons(alAt(alAt(cvecs, alMod(j, nworkers)), alDiv(j, nworkers)), acc),
		)
	}
}

// Collects element 11 of every worker result as a vector per chunk (index = round-robin position).
func xaAirRrChunkVecsLoop(resVec any, idx any, acc any) any {
	if (idx >= alLen(resVec)) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaAirRrChunkVecsLoop(
			resVec,
			alWrap((idx + 1)),
			alCons(xaAirListToVec(nth(11, alAt(resVec, idx))), acc),
		)
	}
}

// Scan forward to the next space delimiter (byte 32) or `end` without calling `string-find`.
func xaCompTmplSkipToSp(s any, i any, end any) any {
	if ((i >= end) || (alAt(s, i) == 32)) {
		return i
	} else {
		return xaCompTmplSkipToSp(s, alWrap((i + 1)), end)
	}
}

// Split line 0 of the template table into a label dictionary vector using inline byte scanning.
func xaCompTmplWords(s any, i any, end any, acc any) any {
	if (i >= end) {
		return xaAirListToVec(reverse(acc))
	} else {
		j := xaCompTmplSkipToSp(s, i, end)
		return xaCompTmplWords(s, alWrap((j + 1)), end, alCons(alSub(s, i, j), acc))
	}
}

// Decode the final 0..7 bytes `[i, j)` of a template base64 code run, enforcing identical corruption checks.
func xaCompTmplRunTail(lut any, s any, i any, j any, acc any) any {
	nc := alWrap((j - i))
	if (nc == 0) {
		return alCons(0, acc)
	} else {
		nb := alShr(alWrap((nc * 3)), 2)
		w := xaAirM4bTmplWpart(lut, s, i, j, 0, 0)
		if ((nb == alShr(alWrap((alWrap((nc - 1)) * 3)), 2)) || (w >= alWrap(alShl(1, alWrap((nb * 8)))))) {
			return xaAirM4bTmplCorrupt()
		} else {
			return alCons(nb, alCons((alWrap(alShl(nb, 56)) | w), acc))
		}
	}
}

// Single-pass base64 code-run decoder consuming 8 chars per step directly from `s` without pre-scanning for space.
func xaCompTmplRunDirect(lut any, s any, i any, end any, pos any, acc any) any {
	if (alWrap((i + 8)) <= end) {
		v0 := alAt(lut, alAt(s, i))
		v1 := alAt(lut, alAt(s, alWrap((i + 1))))
		v2 := alAt(lut, alAt(s, alWrap((i + 2))))
		v3 := alAt(lut, alAt(s, alWrap((i + 3))))
		v4 := alAt(lut, alAt(s, alWrap((i + 4))))
		v5 := alAt(lut, alAt(s, alWrap((i + 5))))
		v6 := alAt(lut, alAt(s, alWrap((i + 6))))
		v7 := alAt(lut, alAt(s, alWrap((i + 7))))
		if ((v0 | (v1 | (v2 | (v3 | (v4 | (v5 | (v6 | v7))))))) <= 63) {
			w := (432345564227567616 | (v0 | (alWrap(alShl(v1, 6)) | (alWrap(alShl(v2, 12)) | (alWrap(alShl(v3, 18)) | (alWrap(alShl(v4, 24)) | (alWrap(alShl(v5, 30)) | (alWrap(alShl(v6, 36)) | alWrap(alShl(v7, 42))))))))))
			return xaCompTmplRunDirect(lut, s, alWrap((i + 8)), end, alWrap((pos + 6)), alCons(w, acc))
		} else {
			j := xaCompTmplSkipToSp(s, i, alWrap((i + 8)))
			rt := xaCompTmplRunTail(lut, s, i, j, acc)
			return []any{alWrap((j + 1)), alWrap((pos + alHead(rt))), alTail(rt)}
		}
	} else {
		j := xaCompTmplSkipToSp(s, i, end)
		rt := xaCompTmplRunTail(lut, s, i, j, acc)
		return []any{alWrap((j + 1)), alWrap((pos + alHead(rt))), alTail(rt)}
	}
}

// Decode line 1 reusable pool pieces in a single pass per piece into `(byte-len . fwd-words-list)` entries.
func xaCompTmplPieces(lut any, s any, i any, end any, acc any) any {
	if (i >= end) {
		return xaAirListToVec(reverse(acc))
	} else {
		r := xaCompTmplRunDirect(lut, s, i, end, 0, nil)
		return xaCompTmplPieces(lut, s, nth(0, r), end, alCons(alCons(nth(1, r), reverse(nth(2, r))), acc))
	}
}

// Fast drop-in replacement for `xa-air-m4b-tmpl-shard` returning the identical 4-element shard sub-index.
func xaCompTmplShard(lut any, text any, shard any, o1 any, o2 any) any {
	n := alLen(text)
	if (n == 0) {
		return []any{[]any{text, []any{}, []any{}, -1}, o1, o2}
	} else {
		e1 := stringFind(text, "\n", 0)
		e2 := func() any { if (e1 < 0) { return -1 }; return stringFind(text, "\n", alWrap((e1 + 1))) }()
		if ((e2 < 0) || (!(alAt(text, alWrap((n - 1))) == 10))) {
			return xaAirM4bTmplCorrupt()
		} else {
			lk := xaAirM4bTmplLinkAt(text, alWrap((e2 + 1)), n)
			r0 := func() any { if (lk < 0) { return alWrap((e2 + 1)) }; return alWrap((stringFind(text, "\n", lk) + 1)) }()
			dict := xaCompTmplWords(text, 0, e1, nil)
			recs := xaAirM4bTmplRecords(lut, text, r0, n, dict, shard, o1, o2)
			return []any{
				[]any{text, dict, xaCompTmplPieces(lut, text, alWrap((e1 + 1)), e2, nil), lk},
				alHead(recs),
				alTail(recs),
			}
		}
	}
}

// Parse the shard tables in order with the single-pass decoders, numbering them as the record starts encode them.
func xaCompTmplIndexLoop(lut any, texts any, shard any, subs any, o1 any, o2 any) any {
	if (texts == nil) {
		return []any{xaAirListToVec(reverse(subs)), nil, nil, o1, lut, o2}
	} else if (shard >= xaAirM4bTmplMaxShards()) {
		return xaAirM4bTmplCorrupt()
	} else {
		r := xaCompTmplShard(lut, alHead(texts), shard, o1, o2)
		return xaCompTmplIndexLoop(
			lut,
			alTail(texts),
			alWrap((shard + 1)),
			alCons(alHead(r), subs),
			nth(1, r),
			nth(2, r),
		)
	}
}

// Fast drop-in replacement for `xa-air-m4b-tmpl-index` returning the identical 6-element template index vector.
func xaCompTmplIndex(texts any) any {
	return xaCompTmplIndexLoop(xaAirM4bTmplLut(255, nil), texts, 0, nil, map[any]any{}, map[any]any{})
}

// Fast template string-label definition decoder appending `(label . addr)` directly to `sdefs` (workers do not use `gtbl`).
func xaCompTmplDefs(lut any, s any, i any, end any, dict any, labels any, pos any, sdefs any) any {
	if ((i >= end) || (!(alAt(s, i) == 33))) {
		return alCons(i, sdefs)
	} else if (alWrap((i + 3)) > end) {
		return xaAirM4bTmplCorrupt()
	} else {
		j := xaCompTmplSkipToSp(s, alWrap((i + 3)), end)
		g := alAt(dict, xaAirM4bTmplIdx(lut, s, alWrap((i + 1))))
		label := func() any {
			if (labels == nil) {
				return g
			} else {
				h := xaSbGetVal(g, labels)
				if (h == nil) {
					return g
				} else {
					return h
				}
			}
		}()
		addr := alWrap((pos + xaAirM4bTmplNum(s, alWrap((i + 3)), j)))
		return xaCompTmplDefs(
			lut,
			s,
			alWrap((j + 1)),
			end,
			dict,
			labels,
			pos,
			alCons(alCons(label, addr), sdefs),
		)
	}
}

// Fast template code decoder handling fixed-width `@XX`/`#XX` tokens and single-pass base64 runs with zero `string-find` calls.
func xaCompTmplCode(lut any, s any, i any, end any, sdict any, pieces any, pos any, labels any, acc any) any {
	if (i >= end) {
		return alCons(pos, acc)
	} else {
		c := alAt(s, i)
		if (c == 64) {
			j := alWrap((i + 3))
			if ((j <= end) && ((j == end) || (alAt(s, j) == 32))) {
				g := alAt(sdict, xaAirM4bTmplIdx(lut, s, alWrap((i + 1))))
				label := func() any {
					if (labels == nil) {
						return g
					} else {
						h := xaSbGetVal(g, labels)
						if (h == nil) {
							return g
						} else {
							return h
						}
					}
				}()
				next := alWrap((pos + 4))
				return xaCompTmplCode(
					lut,
					s,
					alWrap((j + 1)),
					end,
					sdict,
					pieces,
					next,
					labels,
					alCons(alCons(label, next), acc),
				)
			} else {
				return xaAirM4bTmplCorrupt()
			}
		} else if (c == 35) {
			j := alWrap((i + 3))
			if ((j <= end) && ((j == end) || (alAt(s, j) == 32))) {
				piece := alAt(pieces, xaAirM4bTmplIdx(lut, s, alWrap((i + 1))))
				return xaCompTmplCode(
					lut,
					s,
					alWrap((j + 1)),
					end,
					sdict,
					pieces,
					alWrap((pos + alHead(piece))),
					labels,
					xaRevPrepend(alTail(piece), acc),
				)
			} else {
				return xaAirM4bTmplCorrupt()
			}
		} else {
			r := xaCompTmplRunDirect(lut, s, i, end, pos, acc)
			return xaCompTmplCode(lut, s, nth(0, r), end, sdict, pieces, nth(1, r), labels, nth(2, r))
		}
	}
}

// Fast bit-identical template linker for RT chunks, threading `cur-id`, `pos`, and `acc` directly without dead `gtbl` updates.
func xaCompTmplLinkFast(index any, start any, curId any, mod any, pos any, acc any, sdefs any) any {
	sub := alAt(alAt(index, 0), (start & 15))
	s := alAt(sub, 0)
	dict := alAt(sub, 1)
	pieces := alAt(sub, 2)
	lut := alAt(index, 4)
	off := alShr(start, 4)
	end := stringFind(s, "\n", off)
	h := alWrap((off + 3))
	hend := xaCompTmplSkipToSp(s, h, end)
	kind := alAt(s, h)
	i0 := xaAirM4bTmplSkipDeps(s, alWrap((hend + 1)), end)
	c0 := func() any { if (i0 < end) { return alAt(s, i0) }; return 0 }()
	hasEv := ((c0 == 36) || (c0 == 39) || (c0 == 38))
	ev := func() any { if alTruthy(hasEv) { return xaAirM4bTmplEvents(lut, s, i0, end, dict, 1, xaAirM4bCmodSetId(mod, curId), nil) }; return nil }()
	i1 := func() any { if alTruthy(hasEv) { return alHead(ev) }; return i0 }()
	m0 := func() any { if alTruthy(hasEv) { return nth(1, ev) }; return mod }()
	id1 := func() any { if alTruthy(hasEv) { return xaCmodXcmid(m0) }; return curId }()
	labels := func() any { if alTruthy(hasEv) { return nth(2, ev) }; return nil }()
	nextId := func() any { if alTruthy(hasEv) { return nth(3, ev) }; return 1 }()
	hasBc := ((i1 < end) && (alAt(s, i1) == 37))
	bc := func() any { if alTruthy(hasBc) { return xaAirM4bTmplBclos(lut, s, i1, end, dict, nil) }; return nil }()
	i2 := func() any { if alTruthy(hasBc) { return alHead(bc) }; return i1 }()
	bclos := func() any { if alTruthy(hasBc) { return alTail(bc) }; return nil }()
	pad := func() any {
		if (kind == 65) {
			return xaAlign16Pad(pos)
		} else if (kind == 85) {
			return 0
		} else {
			return xaAirM4bTmplCorrupt()
		}
	}()
	pos1 := alWrap((pos + pad))
	acc1 := func() any { if (pad == 0) { return acc }; return xaPushNopsRaw(pad, acc) }()
	df := xaCompTmplDefs(lut, s, i2, end, dict, labels, pos1, sdefs)
	i3 := alHead(df)
	hasDt := ((i3 < end) && (alAt(s, i3) == 46))
	dt := func() any { if alTruthy(hasDt) { return xaAirM4bTmplData(lut, s, i3, end, dict, labels, m0) }; return nil }()
	i4 := func() any { if alTruthy(hasDt) { return alHead(dt) }; return i3 }()
	m1 := func() any { if alTruthy(hasDt) { return alTail(dt) }; return m0 }()
	code := xaCompTmplCode(lut, s, i4, end, dict, pieces, pos1, labels, acc1)
	gap := alWrap((xaAirM4bTmplNum(s, alWrap((h + 1)), hend) - nextId))
	if (gap < 0) {
		return xaAirM4bTmplCorrupt()
	} else {
		return []any{alWrap((id1 + gap)), m1, alHead(code), alTail(code), alTail(df), bclos}
	}
}

// Insert every alternate entry-point symbol from an `(entry name ...)` attribute into `acc`.
func xaCompRtRegEntryKeyNames(names any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		return xaCompRtRegEntryKeyNames(alTail(names), xaSbPut(alStr(alHead(names)), true, acc))
	}
}

// Record alternate `(entry name ...)` labels from routine attributes as `name -> t` keys without allocating descriptor tuples.
func xaCompRtRegAliasKeys(attrs any, acc any) any {
	if (attrs == nil) {
		return acc
	} else {
		it := alHead(attrs)
		if (pairp(it) && alEqual(alStr(alHead(it)), "entry")) {
			return xaCompRtRegAliasKeys(alTail(attrs), xaCompRtRegEntryKeyNames(alTail(it), acc))
		} else {
			return xaCompRtRegAliasKeys(alTail(attrs), acc)
		}
	}
}

// Single-pass walk over `xa-air-rt-full-merged-forms` extracting `(data rforms key-map)` without scanning `sigs` or arities.
func xaCompRtFullFastLoop(forms any, dataRev any, rformsRev any, keyM any) any {
	if (forms == nil) {
		return []any{reverse(dataRev), reverse(rformsRev), xaAirRtAddTrampLbls(keyM)}
	} else {
		f := alHead(forms)
		if (pairp(f) && alEqual(xaAirRtKwStr(alHead(f)), "data")) {
			dr := xaAirParseData(f)
			if alTruthy(xaAirErrP(dr)) {
				panic(alTail(dr))
			} else {
				return xaCompRtFullFastLoop(alTail(forms), alCons(alTail(dr), dataRev), rformsRev, keyM)
			}
		} else if (pairp(f) && alEqual(xaAirRtKwStr(alHead(f)), "routine")) {
			hdr := xaAirRtParseRoutineHdr(f)
			nm := nth(0, hdr)
			km1 := xaCompRtRegAliasKeys(nth(3, hdr), xaSbPut(nm, true, keyM))
			return xaCompRtFullFastLoop(alTail(forms), dataRev, alCons(f, rformsRev), km1)
		} else {
			panic("xa-air-rt: unknown module form")
		}
	}
}

// Fast replacement for `xa-air-rt-full-raw-and-lbl-map` returning `(data rforms nil key-map)` in one pass (sigs lazy).
func xaCompRtFullFast() any {
	r := xaCompRtFullFastLoop(xaAirRtFullMergedForms(), nil, nil, map[any]any{})
	return []any{nth(0, r), nth(1, r), nil, nth(2, r)}
}

// Resolve every routine (a raw form, or the name a template-selected runtime carries) to its template byte offset;
// returns nil if any routine lacks a template.
func xaCompRtTmplStarts(rforms any, tmpl any, mod any, acc any) any {
	if (rforms == nil) {
		return reverse(acc)
	} else {
		f := alHead(rforms)
		st := xaAirM4bTmplFind(
			tmpl,
			func() any { if stringp(f) { return f }; return xaAirRtRoutineName(f) }(),
			mod,
		)
		if (st == nil) {
			return nil
		} else {
			return xaCompRtTmplStarts(alTail(rforms), tmpl, mod, alCons(st, acc))
		}
	}
}

// Link one slice of pre-resolved template start offsets into `(mod (pos nil acc) sdefs bclos)` without dead `gtbl` work.
func xaCompRtTmplChunkLoop(starts any, curId any, mod any, pos any, acc any, sdefs any, collectBcP any, bacc any, tmpl any) any {
	if (starts == nil) {
		return []any{
			xaAirM4bCmodSetId(mod, curId),
			[]any{pos, nil, acc},
			sdefs,
			func() any { if alTruthy(collectBcP) { return reverse(bacc) }; return nil }(),
		}
	} else {
		res := xaCompTmplLinkFast(tmpl, alHead(starts), curId, mod, pos, acc, sdefs)
		return xaCompRtTmplChunkLoop(
			alTail(starts),
			nth(0, res),
			nth(1, res),
			nth(2, res),
			nth(3, res),
			nth(4, res),
			collectBcP,
			func() any { if alTruthy(collectBcP) { return alCons(nth(5, res), bacc) }; return bacc }(),
			tmpl,
		)
	}
}

// Lean parallel worker linking a chunk of pre-resolved runtime template offsets into a packed 12-element chunk record.
func xaCompRtParTmplChunk(task any) any {
	baseId := nth(0, task)
	chunkStarts := nth(1, task)
	mod1b := nth(2, task)
	tmpl := nth(3, task)
	collectBcP := nth(4, task)
	m0 := xaCmodUpd(
		mod1b,
		_code,
		nil,
		_cold,
		nil,
		_id,
		baseId,
		_lams,
		nil,
		_symord,
		nil,
		_strord,
		nil,
		_bigord,
		nil,
		_quos,
		nil,
		_data,
		nil,
	)
	res := xaCompRtTmplChunkLoop(chunkStarts, baseId, m0, 0, nil, nil, collectBcP, nil, tmpl)
	mf := nth(0, res)
	csst := nth(1, res)
	cpos0 := alHead(csst)
	cpad := xaAlign16Pad(cpos0)
	cpos := alWrap((cpos0 + cpad))
	cacc := xaPushNops(cpad, nth(2, csst))
	packed := xaParPackCacc(cacc, 0, nil, nil)
	return []any{
		cpos,
		nth(0, packed),
		nth(1, packed),
		nth(2, packed),
		nth(2, res),
		xaCmodXcmcold(mf),
		xaCmodXcmsymord(mf),
		xaCmodXcmstrord(mf),
		xaCmodXcmbigord(mf),
		xaCmodXcmquos(mf),
		xaCmodXcmdata(mf),
		nth(3, res),
	}
}

// Build a vector of lean template-only RT worker tasks from round-robin buckets of start offsets.
func xaCompRtBuildTmplTasks(bmap any, k any, nworkers any, id0 any, idStep any, cmodw any, tmpl any, collectBcP any, acc any) any {
	if (k >= nworkers) {
		return xaAirListToVec(reverse(acc))
	} else {
		task := []any{(id0 + ((k + 1) * idStep)), reverse(xaSbGetVal(k, bmap)), cmodw, tmpl, collectBcP}
		return xaCompRtBuildTmplTasks(
			bmap,
			alWrap((k + 1)),
			nworkers,
			id0,
			idStep,
			cmodw,
			tmpl,
			collectBcP,
			alCons(task, acc),
		)
	}
}

// Lower raw runtime routines and compile them like `xa-air-par-compile-fns` (identical code, IDs and chunking),
// preferring fast template-only workers when every routine hits the template table and falling back lazily otherwise.
// `rforms` holds raw forms or, from the template-only selection, routine names (mapped back to forms before lowering).
// Returns (cmod sst per-routine-bclo-lists-in-module-order); the lists are nil when `bclo-tbl` is nil.
func xaAirParLowerCompileRt(rforms any, targetS any, sigs any, bcloTbl any, modData any, fnLblMap any, dataMap any, cmod any, sst0 any, tmpl any) any {
	n := xaListLen(rforms)
	if ((n >= 48) && (xaCmodSandboxP(cmod) == nil)) {
		cmodp := xaAirPreinternDataLoop(modData, cmod)
		cmodw := xaAirStripCmodWorker(cmodp, xaCmodXcmprof(cmodp))
		nworkers := 8
		id0 := xaCmodXcmid(cmodp)
		starts := xaCompRtTmplStarts(rforms, tmpl, cmodp, nil)
		resVec := func() any {
			if (!(starts == nil)) {
				bmap := xaAirRrDealLoop(starts, 0, nworkers, map[any]any{})
				tasks := xaCompRtBuildTmplTasks(bmap, 0, nworkers, id0, 10000000, cmodw, tmpl, (!(bcloTbl == nil)), nil)
				return pmapVec(xaCompRtParTmplChunk, tasks)
			} else {
				fullForms := xaAirRtFullMergedForms()
				sigs1 := func() any { if (sigs == nil) { return xaAirRtScanModSigs(fullForms, xaAirRtDefaultSigs()) }; return sigs }()
				flm1 := func() any { if (sigs == nil) { return xaAirRtAddTrampLbls(xaAirRtHdrLblLoop(fullForms, map[any]any{})) }; return fnLblMap }()
				dm1 := func() any { if (dataMap == nil) { return xaBeX64BuildDataMapLoop(modData, map[any]any{}) }; return dataMap }()
				tasks := xaAirSplitChunksRr(
					xaAirRtNamedForms(rforms),
					nworkers,
					id0,
					10000000,
					cmodw,
					flm1,
					dm1,
					sigs1,
					[]any{targetS, bcloTbl, tmpl},
				)
				return pmapVec(xaAirParRtLowerCompileChunk, tasks)
			}
		}()
		pos0 := alHead(sst0)
		pad0 := xaAlign16Pad(pos0)
		pos0a := alWrap((pos0 + pad0))
		acc0a := xaPushNops(pad0, nth(2, sst0))
		mpr := xaParMergeChunksOpts(
			resVec,
			0,
			cmodp,
			4194304,
			pos0a,
			nth(1, sst0),
			acc0a,
			xaCmodXcmcold(cmodp),
			xaCmodXcmsyms(cmodp),
			xaCmodXcmsymord(cmodp),
			xaCmodXcmstrs(cmodp),
			xaCmodXcmstrord(cmodp),
			xaCmodXcmbigs(cmodp),
			xaCmodXcmbigord(cmodp),
			xaCmodXcmquos(cmodp),
			xaCmodXcmdata(cmodp),
			true,
		)
		return []any{
			alHead(mpr),
			alTail(mpr),
			func() any { if (bcloTbl == nil) { return nil }; return xaAirRrUnchunkLoop(xaAirRrChunkVecsLoop(resVec, 0, nil), 0, n, nworkers, nil) }(),
		}
	} else {
		fullForms := func() any { if (sigs == nil) { return xaAirRtFullMergedForms() }; return nil }()
		sigs1 := func() any { if (sigs == nil) { return xaAirRtScanModSigs(fullForms, xaAirRtDefaultSigs()) }; return sigs }()
		flm1 := func() any { if (sigs == nil) { return xaAirRtAddTrampLbls(xaAirRtHdrLblLoop(fullForms, map[any]any{})) }; return fnLblMap }()
		dm1 := func() any { if (dataMap == nil) { return xaBeX64BuildDataMapLoop(modData, map[any]any{}) }; return dataMap }()
		fns := xaAirRtLowerRoutines(xaAirRtNamedForms(rforms), targetS, sigs1)
		cpr := xaAirCompileFnsLoop(fns, flm1, dm1, cmod, nil, sst0)
		return []any{
			alHead(cpr),
			alTail(cpr),
			func() any { if (bcloTbl == nil) { return nil }; return xaAirRtFnsBcloLists(fns, bcloTbl, nil) }(),
		}
	}
}

// Run AIR-H opt, optional AIR-H verification, H-to-L lowering, and AIR-L opt over one chunk of functions.
func xaAirParVhlList(fns any, dataKinds any, vctx any, acc any) any {
	if (fns == nil) {
		return reverse(acc)
	} else {
		afn1 := xaAirOptHFn(alHead(fns))
		_vr1 := func() any {
			if (vctx == nil) {
				return nil
			} else {
				vr := xaAirVVerifyFnOpts(afn1, nth(0, vctx), nth(1, vctx), nth(2, vctx), nil)
				if (alHead(vr) == nil) {
					panic(xaAirDrvJoinErrs(nth(1, vr), ""))
				} else {
					return nil
				}
			}
		}()
		afn2 := xaAirH2lFnWithData(afn1, dataKinds)
		afn3 := xaAirOptLFn(afn2)
		return xaAirParVhlList(alTail(fns), dataKinds, vctx, alCons(afn3, acc))
	}
}

// Partition `items` evenly across `nworkers` tasks with disjoint base IDs for `pmap-vec` execution.
func xaAirSplitChunksLoop(items any, k any, nworkers any, q any, r any, id0 any, idStep any, a1 any, a2 any, a3 any, a4 any, a5 any, acc any) any {
	if (k >= nworkers) {
		return xaAirListToVec(reverse(acc))
	} else {
		ck := (q + func() any { if (k < r) { return 1 }; return 0 }())
		pr := xaTakeDrop(items, ck, nil)
		task := []any{(id0 + ((k + 1) * idStep)), alHead(pr), a1, a2, a3, a4, a5}
		return xaAirSplitChunksLoop(
			alTail(pr),
			(k + 1),
			nworkers,
			q,
			r,
			id0,
			idStep,
			a1,
			a2,
			a3,
			a4,
			a5,
			alCons(task, acc),
		)
	}
}

// Parallel worker lowering one slice of scanned top-level definitions into AIR-H functions and module data.
func xaAirParLowerChunk(task any) any {
	baseDid := nth(0, task)
	chunkDefs := nth(1, task)
	fnSigs := nth(2, task)
	topFn := nth(3, task)
	pureCloP := nth(4, task)
	st0 := xaAirLMkSt(fnSigs, map[any]any{}, nil, baseDid)
	st0a := xaAirLStSetOpts(st0, pureCloP, nil, nil, topFn)
	return xaAirLLowerDefsLoop(chunkDefs, st0a, nil)
}

// Merge parallel lowering worker results into flat `(funcs . data)` lists, propagating any worker error.
func xaAirMergeLowerChunks(resVec any, idx any, faccRev any, daccRev any) any {
	if (idx >= alLen(resVec)) {
		return alCons(reverse(faccRev), reverse(daccRev))
	} else {
		cr := alAt(resVec, idx)
		if alTruthy(xaAirErrP(cr)) {
			panic(alTail(cr))
		} else {
			payload := alTail(cr)
			return xaAirMergeLowerChunks(
				resVec,
				alWrap((idx + 1)),
				xaRevPrepend(alHead(payload), faccRev),
				xaRevPrepend(alTail(payload), daccRev),
			)
		}
	}
}

// Predicate recognizing the synthetic `top-fn` or its non-user-defined lifted lambdas so they emit after `xa_init_program`.
func xaAirTopFnP(fname any, topFn any, funs any) any {
	return alOr(
		alEqual(fname, topFn),
		func() any {
			return alAnd(
				(xaSbGet(fname, funs) == nil),
				func() any {
					return func() any {
						pfx := alCat("__air_lam_", alCat(topFn, "_"))
						pl := alLen(pfx)
						return ((alLen(fname) >= pl) && alEqual(alSub(fname, 0, pl), pfx))
					}()
				},
			)
		},
	)
}

// Partition lowered AIR functions into `(non-top . top)` lists so top-level init code sits past `xa_init_program`.
func xaAirSplitTopFn(funcs any, topFn any, funs any, nonAcc any, topAcc any) any {
	if (funcs == nil) {
		return alCons(reverse(nonAcc), reverse(topAcc))
	} else {
		afn := alHead(funcs)
		if alTruthy(xaAirTopFnP(xaAirFnName(afn), topFn, funs)) {
			return xaAirSplitTopFn(alTail(funcs), topFn, funs, nonAcc, alCons(afn, topAcc))
		} else {
			return xaAirSplitTopFn(alTail(funcs), topFn, funs, alCons(afn, nonAcc), topAcc)
		}
	}
}

// Partition scanned user def records into `(non-top . top)` for fused parallel AIR compilation.
func xaAirSplitTopDefs(defs any, topFn any, nonAcc any, topAcc any) any {
	if (defs == nil) {
		return alCons(reverse(nonAcc), reverse(topAcc))
	} else {
		d := alHead(defs)
		if alEqual(nth(0, d), topFn) {
			return xaAirSplitTopDefs(alTail(defs), topFn, nonAcc, alCons(d, topAcc))
		} else {
			return xaAirSplitTopDefs(alTail(defs), topFn, alCons(d, nonAcc), topAcc)
		}
	}
}

// Compile separated top-init AIR functions to peepholed x86-64 IR while accumulating their interned constants in `cmod`.
func xaAirCompileTopIrs(funcs any, fnLblMap any, dataMap any, cmod any, fastRaP any, acc any) any {
	if (funcs == nil) {
		return alCons(cmod, reverse(acc))
	} else {
		res := xaBeX64CompileFnOpts(
			alHead(funcs),
			fnLblMap,
			dataMap,
			cmod,
			fastRaP,
			(!(xaCmodSandboxP(cmod) == nil)),
		)
		if alTruthy(xaAirErrP(res)) {
			panic(alTail(res))
		} else {
			payload := alTail(res)
			irList := nth(0, payload)
			newCmod := nth(1, payload)
			return xaAirCompileTopIrs(
				alTail(funcs),
				fnLblMap,
				dataMap,
				xaCmodUpd(newCmod, _code, nil),
				fastRaP,
				alCons(xaPeepholeForMod(irList, newCmod), acc),
			)
		}
	}
}

// Stream a list of compiled x86-64 IR functions into the ELF stream state `sst`.
func xaAirStreamIrs(irs any, sst any) any {
	if (irs == nil) {
		return sst
	} else {
		return xaAirStreamIrs(alTail(irs), xaStreamAddFnIr(alHead(irs), 4194304, sst))
	}
}

// Merge a fused worker chunk's interned symbols, strings, bigints, quotes, and cold/data items into `mod`.
func xaAirMergeChunkCmod(cres any, mod any) any {
	csyms := nth(6, cres)
	cstrs := nth(7, cres)
	cbigs := nth(8, cres)
	return xaCmodUpd(
		mod,
		_code,
		nil,
		_cold,
		xaAppendFast(nth(5, cres), xaCmodXcmcold(mod)),
		_id,
		(xaCmodXcmid(mod) + 10000000),
		_syms,
		xaParMergeInternMap(csyms, xaCmodXcmsyms(mod)),
		_symord,
		xaAppendFast(csyms, xaCmodXcmsymord(mod)),
		_strs,
		xaParMergeInternMap(cstrs, xaCmodXcmstrs(mod)),
		_strord,
		xaAppendFast(cstrs, xaCmodXcmstrord(mod)),
		_bigs,
		xaParMergeInternMap(cbigs, xaCmodXcmbigs(mod)),
		_bigord,
		xaAppendFast(cbigs, xaCmodXcmbigord(mod)),
		_quos,
		xaAppendFast(nth(9, cres), xaCmodXcmquos(mod)),
		_data,
		xaAppendFast(nth(10, cres), xaCmodXcmdata(mod)),
	)
}

// Append a compiled worker chunk's aligned machine bytes and shifted symbol definitions onto `sst`.
func xaAirAppendChunkCode(cres any, vbase any, sst any) any {
	pos0 := alHead(sst)
	pad0 := xaAlign16Pad(pos0)
	pos0a := alWrap((pos0 + pad0))
	acc0a := xaPushNops(pad0, nth(2, sst))
	cpos := nth(0, cres)
	plen := nth(1, cres)
	pvec := nth(2, cres)
	rels := nth(3, cres)
	sdefs := nth(4, cres)
	cvbase := alWrap((vbase + pos0a))
	gtbl1 := xaParShiftDefs(sdefs, cvbase, nth(1, sst))
	acc1 := func() any { if (plen == 0) { return acc0a }; return alCons([]any{pvec, plen, rels, cvbase}, acc0a) }()
	return []any{alWrap((pos0a + cpos)), gtbl1, acc1}
}

// Compile forms through the AIR AArch64 backend with full flags plus `--profile`, `--check-contracts`, and `--trace`.
// !caps: (!jit !io !try)
func xaCompileAirA64ToElfFullProf(forms any, capsStr any, shk any, prof any, pure any, o2 any, contracts any, traceFn any) any {
	return xaBeA64BuildElfFromAirOpts(forms, capsStr, shk, prof, pure, o2, contracts, traceFn)
}

// Compile forms through the AIR AArch64 backend into an AArch64 ELF64 binary with full option flags.
// !caps: (!jit !io !try)
func xaCompileAirA64ToElfFull(forms any, capsStr any, shk any, pure any, o2 any) any {
	return xaBeA64BuildElfFromAir(forms, capsStr, shk, pure, o2)
}

// Compile forms through the AIR AArch64 backend into a packed AArch64 ELF64 binary.
// !caps: (!jit !io !try)
func xaCompileAirA64ToElfPacked(forms any) any {
	return xaBeA64CompileElfPacked(forms)
}

// Compile forms at `-O2` through the AIR AArch64 backend into a packed shaken AArch64 ELF64 binary.
// !caps: (!jit !io !try)
func xaCompileAirA64ToElfO2(forms any) any {
	return xaCompileAirA64ToElfFull(forms, "all", true, true, true)
}

// Compile forms through the AIR AArch64 backend and serialize the ELF64 binary to hex.
// !caps: (!jit !io !try)
func xaCompileAirA64ToElf(forms any) any {
	packed := xaCompileAirA64ToElfPacked(forms)
	return xaChunksToHexLoop(alTail(packed), nil)
}

// Emit an 8-byte-aligned tagged static heap string object (header tag 16) for M4b runtime diagnostic messages.
func xaAirM4bDataTstr(lbl any, sval any, acc any) any {
	slen := alLen(sval)
	rawlen := (17 + slen)
	pad8 := xaAlign8Pad(rawlen)
	aligned := (rawlen + pad8)
	hdr := ((aligned * 256) + 16)
	zpad := (1 + pad8)
	return xaAsm(acc, align8(), label(lbl), quadData(hdr), quadData(slen), ascii(sval), zeroBytes(zpad))
}

// Emit static builtin closure objects (`rt_clo_*`) referenced by the program or runtime in M4b `.data`.
func xaAirM4bDataBclos(refs any, tbl any, acc any) any {
	if (refs == nil) {
		return acc
	} else {
		clbl := alHead(refs)
		hit := xaSbGet(clbl, tbl)
		if (hit == nil) {
			return xaAirM4bDataBclos(alTail(refs), tbl, acc)
		} else {
			spec := alTail(hit)
			flbl := nth(0, spec)
			arity := nth(1, spec)
			return xaAirM4bDataBclos(alTail(refs), tbl, xaRtDataBclo(clbl, flbl, arity, acc))
		}
	}
}

// Emit a labeled zero-initialized byte block of size `n` in M4b `.data`.
func xaAirM4bDataZ(lbl any, n any, acc any) any {
	return xaAsm(acc, label(lbl), zeroBytes(n))
}

// Emit all mutable runtime global scalars, spinlocks, actor/pool/networking state, and CLI option slots for M4b.
func xaAirM4bRtDataScalars(acc any) any {
	__th_1 := acc
	__th_2 := xaRtDataQ("rt_cli_argc", 0, __th_1)
	__th_3 := xaRtDataQ("rt_cli_argv", 0, __th_2)
	__th_4 := xaRtDataQ("rt_cli_envp", 0, __th_3)
	__th_5 := xaRtDataQ("rt_main_stk_limit", 0, __th_4)
	__th_6 := xaRtDataQ("rt_const_frozen", 0, __th_5)
	__th_7 := xaRtDataQ("rt_perm_lock", 0, __th_6)
	__th_8 := xaRtDataQ("rt_perm_ptr", 0, __th_7)
	__th_9 := xaRtDataQ("rt_perm_end", 0, __th_8)
	__th_10 := xaRtDataQ("rt_sym_lock", 0, __th_9)
	__th_11 := xaRtDataQ("rt_hash_seed", 0, __th_10)
	__th_12 := xaRtDataQ("rt_semi_size", 33554432, __th_11)
	__th_13 := xaRtDataQ("rt_multicore_active", 0, __th_12)
	__th_14 := xaRtDataQ("rt_weak_swept", 0, __th_13)
	__th_15 := xaRtDataQ("rt_node_id", 0, __th_14)
	__th_16 := xaRtDataQ("rt_next_local_id", 2, __th_15)
	__th_17 := xaRtDataQ("rt_actor_lock", 0, __th_16)
	__th_18 := xaRtDataQ("rt_mon_fl_lock", 0, __th_17)
	__th_19 := xaRtDataQ("rt_mon_freelist", 0, __th_18)
	__th_20 := xaRtDataQ("rt_msg_slab_lock", 0, __th_19)
	__th_21 := xaRtDataQ("rt_msg_slab_head", 0, __th_20)
	__th_22 := xaRtDataQ("rt_msg_slab_cnt", 0, __th_21)
	__th_23 := xaRtDataQ("rt_xf_blk_lock", 0, __th_22)
	__th_24 := xaAirM4bDataZ("rt_xf_blk_head", 40, __th_23)
	__th_25 := xaAirM4bDataZ("rt_xf_blk_cnt", 40, __th_24)
	__th_26 := xaRtDataQ("rt_dead_thr_lock", 0, __th_25)
	__th_27 := xaRtDataQ("rt_dead_thr_head", 0, __th_26)
	__th_28 := xaRtDataQ("rt_pool_lock", 0, __th_27)
	__th_29 := xaRtDataQ("rt_pool_inited", 0, __th_28)
	__th_30 := xaRtDataQ("rt_pool_nworkers", 0, __th_29)
	__th_31 := xaRtDataQ("rt_pool_wake_seq", 0, __th_30)
	__th_32 := xaRtDataQ("rt_pool_l0_lock", 0, __th_31)
	__th_33 := xaRtDataQ("rt_pool_l0_job", 0, __th_32)
	__th_34 := xaRtDataQ("rt_pool_l0_gen", 0, __th_33)
	__th_35 := xaRtDataQ("rt_pool_l0_done", 0, __th_34)
	__th_36 := xaRtDataQ("rt_pool_l0_scratch", 0, __th_35)
	__th_37 := xaRtDataQ("rt_pool_l1_lock", 0, __th_36)
	__th_38 := xaRtDataQ("rt_pool_l1_job", 0, __th_37)
	__th_39 := xaRtDataQ("rt_pool_l1_done", 0, __th_38)
	__th_40 := xaRtDataQ("rt_pool_l1_helpers", 0, __th_39)
	__th_41 := xaRtDataQ("rt_pool_fut_lock", 0, __th_40)
	__th_42 := xaRtDataQ("rt_pool_fut_ring", 0, __th_41)
	__th_43 := xaRtDataQ("rt_pool_fut_head", 0, __th_42)
	__th_44 := xaRtDataQ("rt_pool_fut_tail", 0, __th_43)
	__th_45 := xaRtDataQ("rt_peer_lock", 0, __th_44)
	__th_46 := xaRtDataQ("rt_listen_fd", -1, __th_45)
	__th_47 := xaRtDataQ("rt_listen_port", 0, __th_46)
	__th_48 := xaRtDataQ("rt_tcp_conn_cnt", 0, __th_47)
	__th_49 := xaRtDataQ("rt_remote_pend", 0, __th_48)
	__th_50 := xaRtDataQ("rt_cpend_next", 0, __th_49)
	__th_51 := xaRtDataQ("rt_hs_next", 0, __th_50)
	__th_52 := xaRtDataQ("rt_ux_fd_lock", 0, __th_51)
	__th_53 := xaRtDataQ("rt_ux_fd_generation", 0, __th_52)
	__th_54 := xaRtDataQ("rt_shm_generation", 0, __th_53)
	__th_55 := xaRtDataQ("rt_proc_lock", 0, __th_54)
	__th_56 := xaRtDataQ("rt_proc_generation", 0, __th_55)
	__th_57 := xaRtDataQ("rt_rl_stdin_poison", 0, __th_56)
	__th_58 := xaRtDataQ("rt_opt_sbworker", 0, __th_57)
	__th_59 := xaRtDataQ("m4b_opt_call_cstr", 0, __th_58)
	__th_60 := xaRtDataQ("m4b_opt_out_cstr", 0, __th_59)
	__th_61 := xaRtDataQ("m4b_opt_outelf_cstr", 0, __th_60)
	__th_62 := xaRtDataQ("m4b_opt_outelfhex_cstr", 0, __th_61)
	__th_63 := xaRtDataQ("m4b_opt_jit_cstr", 0, __th_62)
	__th_64 := xaRtDataQ("m4b_opt_bench", 0, __th_63)
	__th_65 := xaRtDataQ("m4b_opt_gcstats", 0, __th_64)
	__th_66 := xaRtDataQ("m4b_opt_raw", 0, __th_65)
	__th_67 := xaRtDataQ("m4b_opt_fmtprog", 0, __th_66)
	__th_68 := xaRtDataQ("m4b_opt_profile", 0, __th_67)
	__th_69 := xaRtDataQ("m4b_opt_profjson", 0, __th_68)
	__th_70 := xaRtDataQ("m4b_opt_compd", 0, __th_69)
	__th_71 := xaRtDataQ("m4b_opt_rinit", 0, __th_70)
	__th_72 := xaRtDataQ("m4b_opt_rstep", 0, __th_71)
	__th_73 := xaRtDataQ("m4b_opt_rreply", 0, __th_72)
	__th_74 := xaRtDataQ("m4b_opt_tsep", 0, __th_73)
	__th_75 := xaRtDataQ("m4b_opt_sfile", 0, __th_74)
	__th_76 := xaRtDataQ("rt_has_avx2_fma", 0, __th_75)
	__th_77 := xaRtDataQ("rt_has_sha_ni", 0, __th_76)
	__th_78 := xaRtDataQ("rt_nur_rsv_base", 0, __th_77)
	return xaRtDataQ("rt_nur_rsv_end", 0, __th_78)
}

// Pack byte-addressed CLI C strings without inter-string padding; tagged diagnostics still self-align.
func xaAirM4bRtDataCstrs(acc any) any {
	__th_1 := acc
	__th_2 := xaRtDataPackedCstr("m4b_str_t_raw", "t", __th_1)
	__th_3 := xaRtDataPackedCstr("m4b_str_ok_raw", "ok", __th_2)
	__th_4 := xaRtDataPackedCstr("m4b_str_err_raw", "err", __th_3)
	__th_5 := xaRtDataPackedCstr("m4b_cstr_xa_cli_main", "xa-cli-main", __th_4)
	__th_6 := xaRtDataPackedCstr(
		"m4b_msg_init_oom",
		"Out of memory: cannot map the GC heap (try a smaller --gc-size)\n",
		__th_5,
	)
	__th_7 := xaRtDataPackedCstr("m4b_fl_dashdash", "--", __th_6)
	__th_8 := xaRtDataPackedCstr("m4b_fl_gcsize", "--gc-size", __th_7)
	__th_9 := xaRtDataPackedCstr("m4b_fl_gcthresh", "--gc-thresh", __th_8)
	__th_10 := xaRtDataPackedCstr("m4b_fl_gcs", "-s", __th_9)
	__th_11 := xaRtDataPackedCstr("m4b_fl_sbworker", "--sandbox-worker", __th_10)
	__th_12 := xaRtDataPackedCstr("m4b_fl_call", "--call", __th_11)
	__th_13 := xaRtDataPackedCstr("m4b_fl_arg", "--arg", __th_12)
	__th_14 := xaRtDataPackedCstr("m4b_fl_intarg", "--int-arg", __th_13)
	__th_15 := xaRtDataPackedCstr("m4b_fl_args", "--args", __th_14)
	__th_16 := xaRtDataPackedCstr("m4b_fl_filearg", "--file-arg", __th_15)
	__th_17 := xaRtDataPackedCstr("m4b_fl_filearg2", "--file-arg2", __th_16)
	__th_18 := xaRtDataPackedCstr("m4b_fl_alnfilearg", "--aln-file-arg", __th_17)
	__th_19 := xaRtDataPackedCstr("m4b_fl_alnmanifest", "--aln-manifest", __th_18)
	__th_20 := xaRtDataPackedCstr("m4b_fl_out", "--out", __th_19)
	__th_21 := xaRtDataPackedCstr("m4b_fl_outelf", "--out-elf", __th_20)
	__th_22 := xaRtDataPackedCstr("m4b_fl_outelfhex", "--out-elf-hex", __th_21)
	__th_23 := xaRtDataPackedCstr("m4b_fl_jitaln", "--jit-aln", __th_22)
	__th_24 := xaRtDataPackedCstr("m4b_fl_bench", "--bench", __th_23)
	__th_25 := xaRtDataPackedCstr("m4b_fl_gcstats", "--gc-stats", __th_24)
	__th_26 := xaRtDataPackedCstr("m4b_fl_raw", "--raw", __th_25)
	__th_27 := xaRtDataPackedCstr("m4b_fl_fmtprog", "--format-program", __th_26)
	__th_28 := xaRtDataPackedCstr("m4b_fl_profile", "--profile", __th_27)
	__th_29 := xaRtDataPackedCstr("m4b_fl_profjson", "--profile-json", __th_28)
	__th_30 := xaRtDataPackedCstr("m4b_fl_compd", "--compile-daemon", __th_29)
	__th_31 := xaRtDataPackedCstr("m4b_fl_rinit", "--repl-init", __th_30)
	__th_32 := xaRtDataPackedCstr("m4b_fl_rstep", "--repl-step", __th_31)
	__th_33 := xaRtDataPackedCstr("m4b_fl_rreply", "--repl-reply", __th_32)
	__th_34 := xaRtDataPackedCstr("m4b_fl_tsep", "--turn-sep", __th_33)
	__th_35 := xaRtDataPackedCstr("m4b_fl_sfile", "--script-file", __th_34)
	__th_36 := xaRtDataPackedCstr("m4b_env_no_shani", "ALIEN_NO_SHA_NI=", __th_35)
	__th_37 := xaAirM4bDataTstr("m4b_msg_bad_try", "xa-try expects a 0-arg function\n", __th_36)
	__th_38 := xaAirM4bDataTstr("m4b_msg_sb_try", "xa-try is not available inside a sandbox", __th_37)
	__th_39 := xaAirM4bDataTstr("m4b_msg_bad_ret", "return-val outside catch-return\n", __th_38)
	__th_40 := xaAirM4bDataTstr("m4b_msg_bad_call", "Unknown exported function\n", __th_39)
	__th_41 := xaAirM4bDataTstr("m4b_msg_bad_cli", "Invalid CLI option\n", __th_40)
	__th_42 := xaAirM4bDataTstr("m4b_msg_nl", "\n", __th_41)
	__th_43 := xaAirM4bDataTstr("m4b_msg_dot", ".", __th_42)
	__th_44 := xaAirM4bDataTstr("m4b_msg_bench_pfx", "BENCH_MS=", __th_43)
	__th_45 := xaAirM4bDataTstr("m4b_msg_gc_pfx", "GC_COLLECTIONS=", __th_44)
	__th_46 := xaAirM4bDataTstr("m4b_msg_gc_peak", " PEAK_LIVE=", __th_45)
	__th_47 := xaAirM4bDataTstr("m4b_msg_gc_alloc", " ALLOC_BYTES=", __th_46)
	__th_48 := xaAirM4bDataTstr("m4b_msg_gc_minor", " MINOR=", __th_47)
	__th_49 := xaAirM4bDataTstr("m4b_msg_gc_major", " MAJOR=", __th_48)
	return xaAirM4bDataTstr("m4b_msg_gc_wswept", " WEAK_SWEPT=", __th_49)
}

// Emit NUL-terminated symbol-name C-strings (`rt_js_<idx>`) for the M4b W^X JIT symbol table.
func xaAirM4bRtJsymStrs(syms any, idx any, acc any) any {
	if (syms == nil) {
		return acc
	} else {
		return xaAirM4bRtJsymStrs(
			alTail(syms),
			(idx + 1),
			xaRtDataCstr(alCat("rt_js_", alStr(idx)), alHead(syms), acc),
		)
	}
}

// Emit `(name-ptr, symbol-addr)` entries terminated by `(0, 0)` for `rt_jit_symtab`.
func xaAirM4bRtJsymEnts(syms any, idx any, acc any) any {
	if (syms == nil) {
		return xaAsm(acc, quadData(0), quadData(0))
	} else {
		lbl := alCat("rt_js_", alStr(idx))
		return xaAsm(acc, quadLabel(lbl), quadLabel(alHead(syms)), xaAirM4bRtJsymEnts(alTail(syms), (idx + 1)))
	}
}

// Emit the `rt_jit_symtab` lookup table: an `__xa_arch_x64_air` sentinel entry (routing `xa-jit-compile` to the
// AIR x86-64 JIT) then `(name-ptr, addr)` entries for every linkable M4b runtime symbol.
func xaAirM4bRtSymtabOnto(jitSyms any, acc any) any {
	if (jitSyms == nil) {
		return xaAsm(acc, label("rt_jit_symtab"), quadData(0), quadData(0))
	} else {
		acc1 := xaAsm(acc, label("rt_js_arch"), ascii("__xa_arch_x64_air"), zeroBytes(1), align8())
		__th_1 := acc1
		__th_2 := xaAirM4bRtJsymStrs(jitSyms, 0, __th_1)
		__th_3 := xaAsmLbl("rt_jit_symtab", __th_2)
		__th_4 := xaOp1("quad-label", "rt_js_arch", __th_3)
		__th_5 := xaOp1("quad-data", 1, __th_4)
		return xaAirM4bRtJsymEnts(jitSyms, 0, __th_5)
	}
}

// Emit a bare label pseudo-instruction `(0 nm)` onto an IR accumulator (pipeline helper).
func xaAsmLbl(nm any, acc any) any {
	return alCons([]any{0, nm}, acc)
}

// Record all string-named label definitions from an IR data list into an assembler label table.
func xaAirM4bCollectDataLbls(xs any, tbl any) any {
	if (xs == nil) {
		return tbl
	} else {
		f := alHead(xs)
		if (pairp(f) && alEqual(alHead(f), 0) && stringp(nth(1, f))) {
			return xaAirM4bCollectDataLbls(alTail(xs), xaLblPut(nth(1, f), true, tbl))
		} else {
			return xaAirM4bCollectDataLbls(alTail(xs), tbl)
		}
	}
}

// Assemble the complete M4b runtime `.data` section: GC root ranges, hash buckets, scalars, strings, builtin closures, and JIT symtab.
func xaAirM4bRtDataOpts(bcloRefs any, jitSyms any) any {
	__th_1 := xaAsm(
		nil,
		align8(),
		label("rt_static_roots_start"),
		label("rt_val_t"),
		quadData(7),
		label("rt_val_empty_str"),
		quadData(7),
		label("rt_user_cli_list"),
		quadData(7),
		label("rt_cli_call_args"),
		quadData(7),
		label("rt_static_roots_end"),
		label("rt_str_empty"),
		quadData(6160),
		quadData(0),
		quadData(0),
		label("m4b_bench_ts0"),
		zeroBytes(16),
		label("m4b_bench_ts1"),
		zeroBytes(16),
		label("rt_sym_buckets"),
		zeroBytes(8),
		label("rt_actor_buckets"),
		zeroBytes(8192),
		label("rt_pool_l0_inline_job"),
		zeroBytes(2112),
		label("rt_pool_l1_inline_job"),
		zeroBytes(320),
		label("rt_peer_buckets"),
		zeroBytes(2048),
		label("rt_conn_pend"),
		zeroBytes(2048),
		label("rt_hs_slots"),
		zeroBytes(256),
		label("rt_unix_fd_tab"),
		zeroBytes(32768),
		label("rt_shm_tab"),
		zeroBytes(2048),
		label("rt_proc_tab"),
		zeroBytes(2048),
		label("rt_mmap_tab"),
		zeroBytes(8208),
		label("rt_uring_tab"),
		zeroBytes(8208),
		align8(),
		label("m4b_shani_shuf"),
		xaRtActEmitU32sOnto([]any{66051, 67438087, 134810123, 202182159}),
		label("m4b_shani_k32"),
		xaRtActEmitU32sOnto(xaRtActShaKList()),
		align8(),
	)
	__th_2 := xaAirM4bRtDataScalars(__th_1)
	__th_3 := xaAirM4bRtDataCstrs(__th_2)
	__th_4 := xaAirM4bDataBclos(bcloRefs, xaAirRtBcloTable(), __th_3)
	__th_5 := xaAirM4bRtSymtabOnto(jitSyms, __th_4)
	return reverse(__th_5)
}

// Emit the PAL-only `.data` globals (tracked perm slabs, --lib lifecycle and library-thread state, pool worker
// handle table, init error buffer) appended only to relocatable x86-64-linux objects: static zero-libc ELF binaries
// never reference them, and the 8 KiB Darwin futex table is never needed on Linux.
func xaAirM4bRtDataPal() any {
	return reverse(
		func() any {
			__th_1 := xaAsm(nil, align8())
			__th_2 := xaRtDataQ("rt_perm_chunk_head", 0, __th_1)
			__th_3 := xaRtDataQ("rt_lib_lifecycle_lock", 0, __th_2)
			__th_4 := xaRtDataQ("rt_lib_init_state", 0, __th_3)
			__th_5 := xaRtDataQ("rt_lib_err_active", 0, __th_4)
			__th_6 := xaRtDataQ("rt_lib_init_owner", 0, __th_5)
			__th_7 := xaRtDataQ("rt_lib_tc_count", 0, __th_6)
			__th_8 := xaRtDataQ("rt_lib_tc_key", 0, __th_7)
			__th_9 := xaRtDataQ("rt_lib_thr_live", 0, __th_8)
			__th_10 := xaRtDataQ("rt_lib_stopping", 0, __th_9)
			__th_11 := xaRtDataQ("rt_pool_stop", 0, __th_10)
			__th_12 := xaRtDataQ("rt_lib_orphan_msgs", 0, __th_11)
			__th_13 := xaRtDataQ("rt_has_fsgsbase", 0, __th_12)
			__th_14 := xaAirM4bDataZ("rt_lib_pool_thr", 128, __th_13)
			return xaAirM4bDataZ("rt_lib_init_errbuf", 256, __th_14)
		}(),
	)
}

// PAL-only `.data` globals of a relocatable x86-64 object for target descriptor td: xa-air-m4b-rt-data-pal plus, on
// Windows, the 8 KiB rt_pal_futex_table that holds all Win32 PAL state (SRW locks, condition variables, fd table).
func xaAirM4bRtDataPalFor(td any) any {
	if ((!(td == nil)) && alTruthy(xaAirRtTargetWindowsP(td))) {
		return xaAppendFast(
			xaAirM4bRtDataPal(),
			reverse(xaAirM4bDataZ("rt_pal_futex_table", 8192, xaAsm(nil, align8()))),
		)
	} else {
		return xaAirM4bRtDataPal()
	}
}

// Set up the native thread/heap and find xa-cli-main in the finished export table.
func xaAirM4bTrampStartPrefixIr(acc any) any {
	return xaAsm(
		acc,
		label("_start"),
		movRm(7, 4, 0),
		leaRm(6, 4, 8),
		movRipr("rt_cli_argc", 7),
		movRipr("rt_cli_argv", 6),
		movRr(2, 7),
		addRi(2, 1),
		shlRi(2, 3),
		addRr(2, 6),
		movRipr("rt_cli_envp", 2),
		andRi(4, -16),
		movRi(15, 1),
		label(".Lm4b_pre_lp"),
		movRrip(8, "rt_cli_argc"),
		cmpRr(15, 8),
		jcc("ge", ".Lm4b_pre_dn"),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 15),
		cmpRi(7, 0),
		jcc("e", ".Lm4b_pre_dn"),
		leaRip(6, "m4b_fl_dashdash"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("ne", ".Lm4b_pre_dn"),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 15),
		leaRip(6, "m4b_fl_sbworker"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_pre_gc"),
		movRi(0, 1),
		movRipr("rt_opt_sbworker", 0),
		jmp(".Lm4b_pre_nx"),
		label(".Lm4b_pre_gc"),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 15),
		leaRip(6, "m4b_fl_gcsize"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("ne", ".Lm4b_pre_gcsz"),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 15),
		leaRip(6, "m4b_fl_gcthresh"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("ne", ".Lm4b_pre_gcsz"),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 15),
		leaRip(6, "m4b_fl_gcs"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_pre_nx"),
		label(".Lm4b_pre_gcsz"),
		addRi(15, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(15, 8),
		jcc("ge", ".Lm4b_pre_dn"),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 15),
		cmpRi(7, 0),
		jcc("e", ".Lm4b_pre_dn"),
		movRi(0, 0),
		movRi(1, 0),
		label(".Lm4b_num_lp"),
		movzxRx8(2, 7, 1),
		cmpRi(2, 0),
		jcc("e", ".Lm4b_num_dn"),
		subRi(2, 48),
		cmpRi(2, 0),
		jcc("l", ".Lm4b_pre_nx"),
		cmpRi(2, 9),
		jcc("g", ".Lm4b_pre_nx"),
		imulRri(0, 0, 10),
		addRr(0, 2),
		cmpRi(0, 1073741824),
		jcc("le", ".Lm4b_num_nx"),
		movRi(0, 1073741824),
		label(".Lm4b_num_nx"),
		addRi(1, 1),
		jmp(".Lm4b_num_lp"),
		label(".Lm4b_num_dn"),
		cmpRi(1, 0),
		jcc("e", ".Lm4b_pre_nx"),
		cmpRi(0, 65536),
		jcc("ae", ".Lm4b_num_ok"),
		movRi(0, 65536),
		label(".Lm4b_num_ok"),
		addRi(0, 4095),
		andRi(0, -4096),
		movRipr("rt_semi_size", 0),
		label(".Lm4b_pre_nx"),
		addRi(15, 1),
		jmp(".Lm4b_pre_lp"),
		label(".Lm4b_pre_dn"),
		movRi(7, 0),
		movRi(6, 131072),
		movRi(2, 3),
		movRi(10, 34),
		movRi(8, -1),
		movRi(9, 0),
		movRi(0, 9),
		syscall(),
		cmpRi(0, 0),
		jcc("le", ".Lm4b_oom"),
		movRr(14, 0),
		movRi(7, 4097),
		movRr(6, 14),
		movRi(0, 158),
		syscall(),
		cmpRi(0, 0),
		jcc("l", ".Lm4b_oom"),
		movGsr(0, 14),
		movRi(11, 7),
		movGsr(65480, 11),
		movRrip(3, "rt_semi_size"),
		movRr(7, 3),
		call("rt_w1s_init_heap"),
		cmpRi(0, 0),
		jcc("le", ".Lm4b_oom"),
		movRr(2, 0),
		addRr(2, 3),
		movGsr(16, 0),
		movGsr(24, 2),
		movGsr(32, 3),
		movRr(12, 0),
		movRr(13, 2),
		movRr(0, 4),
		subRi(0, 6291456),
		movGsr(504, 0),
		leaRip(0, "rt_str_empty"),
		addRi(0, 2),
		movRipr("rt_val_empty_str", 0),
		movRi(5, 0),
		movRi(3, 7),
		movRi(14, 7),
		movRi(15, 7),
		call("rt_sigaction_ign_pipe"),
		call("rt_init_main_stk"),
		call("m4b_detect_cpu_features"),
		call("rt_cli_env_telemetry"),
		testRi(0, 1),
		jcc("e", ".Lm4b_env_nogc"),
		movRi(1, 1),
		movRipr("m4b_opt_gcstats", 1),
		label(".Lm4b_env_nogc"),
		testRi(0, 2),
		jcc("e", ".Lm4b_env_noprof"),
		movRi(1, 1),
		movRipr("m4b_opt_profile", 1),
		movRipr("m4b_opt_profjson", 1),
		label(".Lm4b_env_noprof"),
		leaRip(7, "m4b_str_t_raw"),
		movRi(6, 1),
		call("rt_intern_buf"),
		movRipr("rt_val_t", 0),
		call("m4b_parse_cli_dashdash"),
		call("xa_init_program"),
		call("rt_freeze_const_globals"),
		movRrip(0, "rt_opt_sbworker"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_chk_climain"),
		jmp("rt_sandbox_worker_main"),
		label(".Lm4b_chk_climain"),
		leaRip(7, "xa_exports_table"),
		leaRip(6, "m4b_cstr_xa_cli_main"),
		call("rt_find_export"),
		cmpRi(0, 0),
	)
}

// Call the custom CLI and preserve its exit status, profiling and GC-stat epilogue.
func xaAirM4bTrampStartCustomIr(acc any) any {
	return xaAsm(
		acc,
		movRr(7, 0),
		movRi(6, 0),
		movRr(2, 4),
		call("rt_call_clo"),
		movRr(14, 0),
		movRrip(0, "m4b_opt_profile"),
		movRrip(1, "m4b_opt_profjson"),
		orRr(0, 1),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_climain_gc"),
		movRr(7, 1),
		call("rt_print_profile"),
		label(".Lm4b_climain_gc"),
		movRrip(0, "m4b_opt_gcstats"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_climain_exit"),
		call("m4b_print_gc_stats"),
		label(".Lm4b_climain_exit"),
		movRi(7, 0),
		testRi(14, 7),
		jcc("ne", ".Lm4b_do_exit"),
		movRr(7, 14),
		sarRi(7, 3),
		jmp(".Lm4b_do_exit"),
	)
}

// Validate generic runtime flags and dispatch --call, --jit-aln, the REPL or compile daemon.
func xaAirM4bTrampStartGenericIr(acc any) any {
	return xaAsm(
		acc,
		label(".Lm4b_nocli"),
		call("rt_cli_validate_flags"),
		call("m4b_run_cli_call"),
		movRrip(0, "m4b_opt_profile"),
		movRrip(1, "m4b_opt_profjson"),
		orRr(0, 1),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_nocli_gc"),
		movRr(7, 1),
		call("rt_print_profile"),
		label(".Lm4b_nocli_gc"),
		movRrip(0, "m4b_opt_gcstats"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_exit0"),
		call("m4b_print_gc_stats"),
	)
}

// Terminate with the selected status, or report startup heap mapping failure.
func xaAirM4bTrampStartExitIr(acc any) any {
	return xaAsm(
		acc,
		label(".Lm4b_exit0"),
		movRi(7, 0),
		label(".Lm4b_do_exit"),
		movRi(0, 231),
		syscall(),
		label(".Lm4b_oom"),
		movRi(7, 2),
		leaRip(6, "m4b_msg_init_oom"),
		movRi(2, 64),
		movRi(0, 1),
		syscall(),
		movRi(7, 1),
		movRi(0, 231),
		syscall(),
	)
}

// Emit M4b low-level startup/CLI helpers (`m4b_detect_cpu_features`, `m4b_cstr_eq/len`, `m4b_write_u64`, `m4b_print_gc_stats`, `--` parser).
func xaAirM4bTrampCliHelpersIr(acc any) any {
	return xaAsm(
		acc,
		label("m4b_detect_cpu_features"),
		push(3),
		movRi(0, 0),
		movRipr("rt_has_avx2_fma", 0),
		movRipr("rt_has_sha_ni", 0),
		cpuid(),
		movRr(8, 0),
		cmpRi(8, 7),
		jcc("b", ".Lm4b_cpu_done"),
		movRi(0, 1),
		cpuid(),
		movRr(9, 1),
		movRr(10, 9),
		andRi(10, 402657280),
		cmpRi(10, 402657280),
		jcc("ne", ".Lm4b_cpu_chk_shani"),
		xorRr(1, 1),
		xgetbv(),
		andRi(0, 6),
		cmpRi(0, 6),
		jcc("ne", ".Lm4b_cpu_chk_shani"),
		movRi(0, 7),
		xorRr(1, 1),
		cpuid(),
		testRi(3, 32),
		jcc("e", ".Lm4b_cpu_chk_shani"),
		movRi(0, 1),
		movRipr("rt_has_avx2_fma", 0),
		label(".Lm4b_cpu_chk_shani"),
		movRr(10, 9),
		andRi(10, 524800),
		cmpRi(10, 524800),
		jcc("ne", ".Lm4b_cpu_done"),
		movRi(0, 7),
		xorRr(1, 1),
		cpuid(),
		testRi(3, 536870912),
		jcc("e", ".Lm4b_cpu_done"),
		movRrip(8, "rt_cli_envp"),
		cmpRi(8, 0),
		jcc("e", ".Lm4b_cpu_set_shani"),
		label(".Lm4b_shani_env_lp"),
		movRm(9, 8, 0),
		cmpRi(9, 0),
		jcc("e", ".Lm4b_cpu_set_shani"),
		addRi(8, 8),
		leaRip(10, "m4b_env_no_shani"),
		movRi(11, 16),
		label(".Lm4b_shani_env_cmp"),
		cmpRi(11, 0),
		jcc("e", ".Lm4b_shani_env_hit"),
		movzxRm8(0, 9, 0),
		movzxRm8(2, 10, 0),
		cmpRr(0, 2),
		jcc("ne", ".Lm4b_shani_env_lp"),
		addRi(9, 1),
		addRi(10, 1),
		subRi(11, 1),
		jmp(".Lm4b_shani_env_cmp"),
		label(".Lm4b_shani_env_hit"),
		movzxRm8(0, 9, 0),
		cmpRi(0, 49),
		jcc("ne", ".Lm4b_cpu_set_shani"),
		movzxRm8(0, 9, 1),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cpu_done"),
		label(".Lm4b_cpu_set_shani"),
		movRi(0, 1),
		movRipr("rt_has_sha_ni", 0),
		label(".Lm4b_cpu_done"),
		pop(3),
		ret(),
		label("m4b_cstr_eq"),
		movRi(2, 0),
		label(".Lm4b_ce_lp"),
		movzxRx8(0, 7, 2),
		movzxRx8(1, 6, 2),
		cmpRr(0, 1),
		jcc("ne", ".Lm4b_ce_no"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_ce_yes"),
		addRi(2, 1),
		jmp(".Lm4b_ce_lp"),
		label(".Lm4b_ce_yes"),
		movRi(0, 1),
		ret(),
		label(".Lm4b_ce_no"),
		movRi(0, 0),
		ret(),
		label("m4b_cstr_len"),
		movRi(0, 0),
		label(".Lm4b_cl_lp"),
		movzxRx8(1, 7, 0),
		cmpRi(1, 0),
		jcc("e", ".Lm4b_cl_dn"),
		addRi(0, 1),
		jmp(".Lm4b_cl_lp"),
		label(".Lm4b_cl_dn"),
		ret(),
		label("m4b_write_u64"),
		push(5),
		movRr(5, 4),
		subRi(4, 32),
		movMr(5, -32, 7),
		movRr(0, 6),
		movRr(8, 5),
		cmpRi(0, 0),
		jcc("ne", ".Lm4b_wu_lp"),
		subRi(8, 1),
		movRi(2, 48),
		movMr8(8, 0, 2),
		jmp(".Lm4b_wu_wr"),
		label(".Lm4b_wu_lp"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_wu_wr"),
		movRi(2, 0),
		movRi(1, 10),
		divR(1),
		addRi(2, 48),
		subRi(8, 1),
		movMr8(8, 0, 2),
		jmp(".Lm4b_wu_lp"),
		label(".Lm4b_wu_wr"),
		movRm(7, 5, -32),
		movRr(6, 8),
		movRr(2, 5),
		subRr(2, 8),
		call("rt_write_all"),
		movRr(4, 5),
		pop(5),
		ret(),
		label("m4b_print_gc_stats"),
		push(5),
		movRr(5, 4),
		movRi(7, 2),
		leaRip(6, "m4b_msg_gc_pfx"),
		addRi(6, 2),
		call("rt_write_cstr"),
		movRi(7, 2),
		movRgs(6, 144),
		movRgs(0, 152),
		addRr(6, 0),
		call("m4b_write_u64"),
		movRi(7, 2),
		leaRip(6, "m4b_msg_gc_peak"),
		addRi(6, 2),
		call("rt_write_cstr"),
		movRi(7, 2),
		movRgs(6, 168),
		call("m4b_write_u64"),
		movRi(7, 2),
		leaRip(6, "m4b_msg_gc_alloc"),
		addRi(6, 2),
		call("rt_write_cstr"),
		movRi(7, 2),
		movRgs(6, 160),
		movRr(0, 12),
		movRgs(1, 16),
		subRr(0, 1),
		addRr(6, 0),
		call("m4b_write_u64"),
		movRi(7, 2),
		leaRip(6, "m4b_msg_gc_minor"),
		addRi(6, 2),
		call("rt_write_cstr"),
		movRi(7, 2),
		movRgs(6, 144),
		call("m4b_write_u64"),
		movRi(7, 2),
		leaRip(6, "m4b_msg_gc_major"),
		addRi(6, 2),
		call("rt_write_cstr"),
		movRi(7, 2),
		movRgs(6, 152),
		call("m4b_write_u64"),
		movRi(7, 2),
		leaRip(6, "m4b_msg_gc_wswept"),
		addRi(6, 2),
		call("rt_write_cstr"),
		movRi(7, 2),
		movRrip(6, "rt_weak_swept"),
		call("m4b_write_u64"),
		movRi(7, 2),
		leaRip(6, "m4b_msg_nl"),
		addRi(6, 2),
		call("rt_write_cstr"),
		pop(5),
		ret(),
		label("m4b_parse_cli_dashdash"),
		push(5),
		movRr(5, 4),
		pushI(1),
		pushI(7),
		subRi(4, 16),
		movRrip(8, "rt_cli_argc"),
		movRrip(9, "rt_cli_argv"),
		movRi(10, 1),
		label(".Lm4b_dd_find"),
		cmpRr(10, 8),
		jcc("ge", ".Lm4b_dd_dn"),
		movMr(5, -24, 10),
		movRx64(7, 9, 10),
		leaRip(6, "m4b_fl_dashdash"),
		call("m4b_cstr_eq"),
		movRm(10, 5, -24),
		movRrip(8, "rt_cli_argc"),
		movRrip(9, "rt_cli_argv"),
		cmpRi(0, 0),
		jcc("ne", ".Lm4b_dd_build"),
		addRi(10, 1),
		jmp(".Lm4b_dd_find"),
		label(".Lm4b_dd_build"),
		addRi(10, 1),
		movMr(5, -24, 10),
		subRi(8, 1),
		movMr(5, -32, 8),
		movRi(0, 7),
		movMr(5, -16, 0),
		label(".Lm4b_dd_lp"),
		movRm(1, 5, -32),
		movRm(2, 5, -24),
		cmpRr(1, 2),
		jcc("l", ".Lm4b_dd_st"),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		call("rt_w1s_str_from_cstr"),
		movRr(7, 0),
		movRm(6, 5, -16),
		call("rt_b_cons"),
		movMr(5, -16, 0),
		movRm(1, 5, -32),
		subRi(1, 1),
		movMr(5, -32, 1),
		jmp(".Lm4b_dd_lp"),
		label(".Lm4b_dd_st"),
		movRm(0, 5, -16),
		movRipr("rt_user_cli_list", 0),
		label(".Lm4b_dd_dn"),
		movRr(4, 5),
		pop(5),
		ret(),
	)
}

// Emit `m4b_run_cli_call` parsing `--call`, `--arg`, `--int-arg`, `--args`, `--file-arg`, `--jit-aln`, `--bench`, `--out*`, and invoking exports.
func xaAirM4bTrampCliCallIr(acc any) any {
	return xaAsm(
		acc,
		label("m4b_run_cli_call"),
		push(5),
		movRr(5, 4),
		pushI(3),
		pushI(7),
		pushI(7),
		pushI(7),
		subRi(4, 48),
		movRi(0, 1),
		movMr(5, -40, 0),
		label(".Lm4b_cf_lp"),
		movRm(1, 5, -40),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_dn"),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_dashdash"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("ne", ".Lm4b_cf_dn"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_call"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_arg"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(0, 9, 1),
		movRipr("m4b_opt_call_cstr", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_arg"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_arg"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_intarg"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		call("rt_w1s_str_from_cstr"),
		movRr(7, 0),
		movRm(6, 5, -16),
		call("rt_b_cons"),
		movMr(5, -16, 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_intarg"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_intarg"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_args"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		movMr(5, -48, 7),
		call("m4b_cstr_len"),
		movRm(7, 5, -48),
		movRr(6, 0),
		call("rt_cstr_to_num"),
		movRr(7, 0),
		movRm(6, 5, -16),
		call("rt_b_cons"),
		movMr(5, -16, 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_args"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_args"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_bench"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		call("rt_w1s_str_from_cstr"),
		movRr(7, 0),
		call("rt_b_parse_lisp"),
		movRr(7, 0),
		call("rt_cli_args_list"),
		movMr(5, -24, 0),
		label(".Lm4b_cfa_lp"),
		movRm(0, 5, -24),
		movRr(1, 0),
		andRi(1, 7),
		cmpRi(1, 1),
		jcc("ne", ".Lm4b_cf_nx"),
		movRm(7, 0, 7),
		movRm(2, 0, 15),
		movMr(5, -24, 2),
		movRm(6, 5, -16),
		call("rt_b_cons"),
		movMr(5, -16, 0),
		jmp(".Lm4b_cfa_lp"),
		label(".Lm4b_cf_bench"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_bench"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_gcs"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		movRi(0, 0),
		movRi(1, 0),
		label(".Lm4b_bn_lp"),
		movzxRx8(2, 7, 1),
		cmpRi(2, 0),
		jcc("e", ".Lm4b_bn_dn"),
		subRi(2, 48),
		cmpRi(2, 0),
		jcc("l", ".Lm4b_cf_bad"),
		cmpRi(2, 9),
		jcc("g", ".Lm4b_cf_bad"),
		imulRri(0, 0, 10),
		addRr(0, 2),
		addRi(1, 1),
		cmpRi(1, 18),
		jcc("g", ".Lm4b_cf_bad"),
		jmp(".Lm4b_bn_lp"),
		label(".Lm4b_bn_dn"),
		cmpRi(1, 0),
		jcc("e", ".Lm4b_cf_bad"),
		movRipr("m4b_opt_bench", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_gcs"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_gcstats"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_raw"),
		movRi(0, 1),
		movRipr("m4b_opt_gcstats", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_raw"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_raw"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_skipgc"),
		movRi(0, 1),
		movRipr("m4b_opt_raw", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_skipgc"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_filearg"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("ne", ".Lm4b_cf_do_filearg"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_filearg2"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_alnfilearg"),
		label(".Lm4b_cf_do_filearg"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		call("rt_cli_file_arg"),
		movRr(7, 0),
		movRm(6, 5, -16),
		call("rt_b_cons"),
		movMr(5, -16, 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_alnfilearg"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_alnfilearg"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_alnmanifest"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		call("rt_cli_aln_file_arg"),
		movRr(7, 0),
		movRm(6, 5, -16),
		call("rt_b_cons"),
		movMr(5, -16, 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_alnmanifest"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_alnmanifest"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_out"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		call("rt_cli_aln_manifest"),
		movRr(7, 0),
		movRm(6, 5, -16),
		call("rt_b_cons"),
		movMr(5, -16, 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_out"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_out"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_outelf"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(0, 9, 1),
		movRipr("m4b_opt_out_cstr", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_outelf"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_outelf"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_outelfhex"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(0, 9, 1),
		movRipr("m4b_opt_outelf_cstr", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_outelfhex"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_outelfhex"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_jitaln"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(0, 9, 1),
		movRipr("m4b_opt_outelfhex_cstr", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_jitaln"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_jitaln"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_prof"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(0, 9, 1),
		movRipr("m4b_opt_jit_cstr", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_prof"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_profile"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_profj"),
		movRi(0, 1),
		movRipr("m4b_opt_profile", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_profj"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_profjson"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_fmtp"),
		movRi(0, 1),
		movRipr("m4b_opt_profile", 0),
		movRipr("m4b_opt_profjson", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_fmtp"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_fmtprog"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_compd"),
		movRi(0, 1),
		movRipr("m4b_opt_fmtprog", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_compd"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_compd"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_rinit"),
		movRi(0, 1),
		movRipr("m4b_opt_compd", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_rinit"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_rinit"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_rstep"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(0, 9, 1),
		movRipr("m4b_opt_rinit", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_rstep"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_rstep"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_rreply"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(0, 9, 1),
		movRipr("m4b_opt_rstep", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_rreply"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_rreply"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_tsep"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(0, 9, 1),
		movRipr("m4b_opt_rreply", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_tsep"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_tsep"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_sfile"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(0, 9, 1),
		movRipr("m4b_opt_tsep", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_sfile"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_sfile"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_skgc2"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		movRrip(9, "rt_cli_argv"),
		movRx64(0, 9, 1),
		movRipr("m4b_opt_sfile", 0),
		jmp(".Lm4b_cf_nx"),
		label(".Lm4b_cf_skgc2"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_gcsize"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("ne", ".Lm4b_cf_sk1"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_gcthresh"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("ne", ".Lm4b_cf_sk1"),
		movRm(1, 5, -40),
		movRrip(9, "rt_cli_argv"),
		movRx64(7, 9, 1),
		leaRip(6, "m4b_fl_gcs"),
		call("m4b_cstr_eq"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_cf_nx"),
		label(".Lm4b_cf_sk1"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movRrip(8, "rt_cli_argc"),
		cmpRr(1, 8),
		jcc("ge", ".Lm4b_cf_bad"),
		movMr(5, -40, 1),
		label(".Lm4b_cf_nx"),
		movRm(1, 5, -40),
		addRi(1, 1),
		movMr(5, -40, 1),
		jmp(".Lm4b_cf_lp"),
		label(".Lm4b_cf_dn"),
		movRm(7, 5, -16),
		call("rt_b_reverse"),
		movRipr("rt_cli_call_args", 0),
		movRrip(0, "m4b_opt_compd"),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_rc_chkrepl"),
		call("rt_cli_run_comp_daemon"),
		jmp(".Lm4b_rc_ret"),
		label(".Lm4b_rc_chkrepl"),
		movRrip(7, "m4b_opt_rinit"),
		cmpRi(7, 0),
		jcc("e", ".Lm4b_rc_chkjit"),
		movRrip(6, "m4b_opt_rstep"),
		movRrip(2, "m4b_opt_rreply"),
		movRrip(1, "m4b_opt_tsep"),
		movRrip(8, "m4b_opt_sfile"),
		movRrip(9, "m4b_opt_raw"),
		call("rt_cli_run_repl"),
		jmp(".Lm4b_rc_ret"),
		label(".Lm4b_rc_chkjit"),
		movRrip(7, "m4b_opt_jit_cstr"),
		cmpRi(7, 0),
		jcc("e", ".Lm4b_rc_nojit"),
		call("rt_cli_aln_file_arg"),
		movRr(7, 0),
		movRrip(6, "m4b_opt_call_cstr"),
		movRrip(2, "rt_cli_call_args"),
		call("rt_w2s_jit_cli_exec"),
		movMr(5, -32, 0),
		movRrip(6, "m4b_opt_call_cstr"),
		cmpRi(6, 0),
		jcc("e", ".Lm4b_rc_ret"),
		jmp(".Lm4b_rc_out"),
		label(".Lm4b_rc_nojit"),
		movRrip(6, "m4b_opt_call_cstr"),
		cmpRi(6, 0),
		jcc("e", ".Lm4b_rc_ret"),
		leaRip(7, "xa_exports_table"),
		call("rt_find_export"),
		cmpRi(0, 0),
		jcc("ne", ".Lm4b_rc_found"),
		leaRip(7, "m4b_msg_bad_call"),
		addRi(7, 2),
		call("rt_fatal_str"),
		label(".Lm4b_rc_found"),
		movMr(5, -64, 0),
		movRrip(1, "m4b_opt_bench"),
		cmpRi(1, 0),
		jcc("g", ".Lm4b_rc_hi"),
		movRi(1, 1),
		label(".Lm4b_rc_hi"),
		movMr(5, -48, 1),
		movMr(5, -56, 1),
		movRrip(0, "m4b_opt_bench"),
		cmpRi(0, 0),
		jcc("le", ".Lm4b_rc_blp"),
		movRi(0, 228),
		movRi(7, 1),
		leaRip(6, "m4b_bench_ts0"),
		syscall(),
		label(".Lm4b_rc_blp"),
		movRm(7, 5, -64),
		movRrip(6, "rt_cli_call_args"),
		call("rt_apply_list"),
		movMr(5, -32, 0),
		movRm(1, 5, -56),
		subRi(1, 1),
		movMr(5, -56, 1),
		cmpRi(1, 0),
		jcc("g", ".Lm4b_rc_blp"),
		movRrip(0, "m4b_opt_bench"),
		cmpRi(0, 0),
		jcc("le", ".Lm4b_rc_out"),
		movRi(0, 228),
		movRi(7, 1),
		leaRip(6, "m4b_bench_ts1"),
		syscall(),
		movRrip(0, "m4b_bench_ts1"),
		movRrip(1, "m4b_bench_ts0"),
		subRr(0, 1),
		movRi(2, 1000000000),
		imulRr(0, 2),
		leaRip(8, "m4b_bench_ts1"),
		movRm(1, 8, 8),
		addRr(0, 1),
		leaRip(8, "m4b_bench_ts0"),
		movRm(1, 8, 8),
		subRr(0, 1),
		movRm(1, 5, -48),
		movRi(2, 1000),
		imulRr(1, 2),
		movRi(2, 0),
		divR(1),
		movRi(1, 1000),
		movRi(2, 0),
		divR(1),
		movMr(5, -72, 0),
		movMr(5, -80, 2),
		movRi(7, 2),
		leaRip(6, "m4b_msg_bench_pfx"),
		addRi(6, 2),
		call("rt_write_cstr"),
		movRm(6, 5, -72),
		movRi(7, 2),
		call("m4b_write_u64"),
		movRi(7, 2),
		leaRip(6, "m4b_msg_dot"),
		addRi(6, 2),
		call("rt_write_cstr"),
		movRm(6, 5, -80),
		movRi(7, 2),
		call("m4b_write_u64"),
		movRi(7, 2),
		leaRip(6, "m4b_msg_nl"),
		addRi(6, 2),
		call("rt_write_cstr"),
		label(".Lm4b_rc_out"),
		movRm(7, 5, -32),
		movRrip(6, "m4b_opt_fmtprog"),
		cmpRi(6, 0),
		jcc("e", ".Lm4b_rc_raw"),
		movRi(6, 2),
		jmp(".Lm4b_rc_emit"),
		label(".Lm4b_rc_raw"),
		movRrip(6, "m4b_opt_raw"),
		label(".Lm4b_rc_emit"),
		movRrip(2, "m4b_opt_out_cstr"),
		movRrip(1, "m4b_opt_outelf_cstr"),
		movRrip(8, "m4b_opt_outelfhex_cstr"),
		call("rt_cli_emit_result"),
		call("rt_w2s_jit_cli_cleanup"),
		label(".Lm4b_rc_ret"),
		movRr(4, 5),
		pop(5),
		ret(),
		label(".Lm4b_cf_bad"),
		movRi(7, 2),
		leaRip(6, "m4b_msg_bad_cli"),
		addRi(6, 2),
		call("rt_write_cstr"),
		movRi(7, 2),
		movRi(0, 231),
		syscall(),
	)
}

// Emit M4b `rt_gc_entry`, `rt_call_clo`, and `rt_call_clo_vec` with optional tc-r15 2-root GC mode.
func xaAirM4bTrampCloIrOpts(acc any, tcR15P any) any {
	acc1 := func() any {
		if alTruthy(tcR15P) {
			return xaAsm(
				acc,
				label("rt_gc_entry"),
				push(5),
				movRr(5, 4),
				pushI(2),
				push(3),
				push(14),
				call("rt_gc_run"),
				pop(14),
				pop(3),
				movRr(4, 5),
				pop(5),
				ret(),
			)
		} else {
			return xaAsm(
				acc,
				label("rt_gc_entry"),
				push(5),
				movRr(5, 4),
				pushI(3),
				push(3),
				push(14),
				push(15),
				call("rt_gc_run"),
				pop(15),
				pop(14),
				pop(3),
				movRr(4, 5),
				pop(5),
				ret(),
			)
		}
	}()
	return xaAsm(
		acc1,
		label("rt_call_clo"),
		movRr(0, 7),
		andRi(0, 7),
		cmpRi(0, 4),
		jcc("ne", "rt_err_notfn"),
		movRr(10, 7),
		movRm(11, 10, 4),
		movRm(0, 10, 12),
		cmpRi(0, -1),
		jcc("ne", ".Lm4b_cclo_chk"),
		movRr(7, 6),
		movRr(6, 2),
		jmpR(11),
		label(".Lm4b_cclo_chk"),
		cmpRr(0, 6),
		jcc("ne", "rt_err_arity_clo"),
		label(".Lm4b_cclo_unpack"),
		cmpRi(6, 6),
		jcc("le", ".Lm4b_cclo_regs"),
		movRgs(8, 0),
		addRi(8, 512),
		movRr(1, 6),
		subRi(1, 6),
		cmpRi(1, 1024),
		jcc("a", "rt_err_arity"),
		movGsr(200, 1),
		movRi(9, 0),
		label(".Lm4b_cclo_xlp"),
		cmpRr(9, 1),
		jcc("ae", ".Lm4b_cclo_regs"),
		movRr(0, 9),
		addRi(0, 6),
		movRx64(7, 2, 0),
		movXr64(8, 9, 7),
		addRi(9, 1),
		jmp(".Lm4b_cclo_xlp"),
		label(".Lm4b_cclo_regs"),
		movRr(0, 2),
		cmpRi(6, 1),
		jcc("l", ".Lm4b_cclo_go"),
		movRm(7, 0, 0),
		cmpRi(6, 2),
		jcc("l", ".Lm4b_cclo_go"),
		movRr(1, 6),
		movRm(6, 0, 8),
		cmpRi(1, 3),
		jcc("l", ".Lm4b_cclo_go"),
		movRm(2, 0, 16),
		cmpRi(1, 4),
		jcc("l", ".Lm4b_cclo_go"),
		cmpRi(1, 5),
		jcc("l", ".Lm4b_cclo_4"),
		movRm(8, 0, 32),
		cmpRi(1, 6),
		jcc("l", ".Lm4b_cclo_4"),
		movRm(9, 0, 40),
		label(".Lm4b_cclo_4"),
		movRm(1, 0, 24),
		label(".Lm4b_cclo_go"),
		jmpR(11),
		xaAirRtEmitTailGuardX64Onto,
		label("rt_call_clo_vec"),
		movRr(0, 7),
		andRi(0, 7),
		cmpRi(0, 4),
		jcc("ne", "rt_err_notfn"),
		movRr(0, 6),
		andRi(0, 7),
		cmpRi(0, 5),
		jcc("ne", "rt_err_type"),
		movRm(0, 6, -5),
		andRi(0, 248),
		cmpRi(0, 104),
		jcc("ne", "rt_err_type"),
		movRr(10, 7),
		movRm(11, 10, 4),
		movRm(0, 10, 12),
		movRm(2, 6, 3),
		leaRm(6, 6, 11),
		cmpRi(0, -1),
		jcc("e", ".Lm4b_ccv_var"),
		cmpRr(0, 2),
		jcc("ne", ".Lm4b_ccv_arerr"),
		movRr(0, 6),
		movRr(6, 2),
		movRr(2, 0),
		jmp(".Lm4b_cclo_unpack"),
		label(".Lm4b_ccv_arerr"),
		movRr(6, 2),
		jmp("rt_err_arity_clo"),
		label(".Lm4b_ccv_var"),
		cmpRi(2, 1030),
		jcc("a", "rt_prim_oob"),
		movRr(0, 2),
		shlRi(0, 3),
		addRi(0, 32),
		movRgs(8, 504),
		cmpRi(8, 0),
		jcc("e", ".Lm4b_ccv_stk"),
		addRr(8, 0),
		cmpRr(4, 8),
		jcc("be", "rt_sb_stack_err"),
		label(".Lm4b_ccv_stk"),
		push(5),
		movRr(5, 4),
		movRr(1, 2),
		orRi(1, 1),
		push(1),
		movRr(0, 1),
		shlRi(0, 3),
		subRr(4, 0),
		movRi(0, 7),
		movMr(5, -16, 0),
		movRi(8, 0),
		label(".Lm4b_ccv_cp"),
		cmpRr(8, 2),
		jcc("ae", ".Lm4b_ccv_call"),
		movRx64(0, 6, 8),
		movXr64(4, 8, 0),
		addRi(8, 1),
		jmp(".Lm4b_ccv_cp"),
		label(".Lm4b_ccv_call"),
		movRr(7, 2),
		movRr(6, 4),
		callR(11),
		movRgs(11, 224),
		cmpRr(11, 4),
		jcc("ne", ".Lm4b_ccv_nomv"),
		leaRm(11, 5, 16),
		movGsr(224, 11),
		label(".Lm4b_ccv_nomv"),
		movRr(4, 5),
		pop(5),
		ret(),
	)
}

// Emit default SysV M4b `rt_gc_entry`, `rt_call_clo`, and `rt_call_clo_vec` trampolines.
func xaAirM4bTrampCloIr(acc any) any {
	return xaAirM4bTrampCloIrOpts(acc, nil)
}

// Emit M4b structured unwind and error-trapping trampolines: `rt_catch_barrier`, `rt_unwind_return`, and `rt_b_xa_try`.
func xaAirM4bTrampTryUnwindIr(acc any) any {
	return xaAirM4bTrampTryUnwindIrOpts(acc, nil)
}

// Argument-order adapter of xa-air-m4b-tramp-try-unwind-ir-opts for `->>` pipelines.
func xaAirM4bTrampTryUnwindIrOptsAcc(ffiP any, acc any) any {
	return xaAirM4bTrampTryUnwindIrOpts(acc, ffiP)
}

// Emit the M4b unwind and try trampolines. ffi-p (relocatable objects with C FFI or --lib) also saves TC[70064]
// (ffi-cleanup-top) at try entry and, when the try catches a trap, unwinds the c-str buffers marshaled inside the
// thunk back to that saved top (static builds never marshal C strings and keep the plain trampoline).
func xaAirM4bTrampTryUnwindIrOpts(acc any, ffiP any) any {
	__th_1 := acc
	__th_2 := xaAirM4bTrampTryIrA(__th_1)
	__th_3 := xaAirM4bTrampTryFfiSave(ffiP, __th_2)
	__th_4 := xaAirM4bTrampTryIrB(__th_3)
	__th_5 := xaAirM4bTrampTryFfiUnwind(ffiP, __th_4)
	return xaAirM4bTrampTryIrC(__th_5)
}

// Try trampoline segment A: rt_catch_barrier, rt_bad_ret, rt_unwind_return, and rt_b_xa_try entry through the
// TC state saves into its frame.
func xaAirM4bTrampTryIrA(acc any) any {
	return xaAsm(
		acc,
		label("rt_catch_barrier"),
		push(0),
		push(1),
		push(2),
		movRgs(1, 208),
		cmpRi(1, 0),
		jcc("e", ".Lm4b_cb_zero"),
		leaRm(2, 1, 32),
		movRgs(0, 0),
		addRi(0, 63392),
		cmpRr(2, 0),
		jcc("ne", ".Lm4b_cb_nj"),
		movRgs(2, 0),
		addRi(2, 66624),
		jmp(".Lm4b_cb_push"),
		label(".Lm4b_cb_nj"),
		cmpRr(2, 0),
		jcc("b", ".Lm4b_cb_push"),
		movRgs(0, 0),
		addRi(0, 69632),
		cmpRr(2, 0),
		jcc("ae", "rt_err_catch_depth"),
		jmp(".Lm4b_cb_push"),
		label(".Lm4b_cb_zero"),
		movRgs(2, 0),
		addRi(2, 8704),
		label(".Lm4b_cb_push"),
		movMr(2, 0, 1),
		movMr(2, 8, 5),
		leaRm(0, 4, 32),
		movMr(2, 16, 0),
		leaRip(0, "rt_bad_ret"),
		movMr(2, 24, 0),
		movGsr(208, 2),
		pop(2),
		pop(1),
		pop(0),
		ret(),
		label("rt_bad_ret"),
		leaRip(7, "m4b_msg_bad_ret"),
		addRi(7, 2),
		jmp("rt_fatal_str"),
		label("rt_unwind_return"),
		movRgs(9, 208),
		cmpRi(9, 0),
		jcc("e", "rt_bad_ret"),
		movRgs(0, 65496),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_ur_noar"),
		push(7),
		push(9),
		movRr(10, 4),
		andRi(4, -16),
		push(10),
		subRi(4, 8),
		movRm(7, 9, 8),
		movRr(6, 9),
		call("rt_arena_unwind_to"),
		addRi(4, 8),
		pop(10),
		movRr(4, 10),
		pop(9),
		pop(7),
		label(".Lm4b_ur_noar"),
		movRm(10, 9, 0),
		movGsr(208, 10),
		movRm(5, 9, 8),
		movRm(4, 9, 16),
		movRi(11, 0),
		movGsr(224, 11),
		movRm(11, 9, 24),
		movRr(0, 7),
		jmpR(11),
		label("rt_b_xa_try"),
		movRgs(0, 320),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_try_mok"),
		cmpRi(0, 3),
		jcc("ne", ".Lm4b_try_nested"),
		label(".Lm4b_try_mok"),
		movRr(0, 7),
		andRi(0, 7),
		cmpRi(0, 4),
		jcc("ne", ".Lm4b_try_notfn"),
		movRgs(0, 504),
		cmpRr(4, 0),
		jcc("be", "rt_sb_stack_err"),
		push(5),
		movRr(5, 4),
		pushI(5),
		push(3),
		push(14),
		push(15),
		push(7),
		pushI(7),
		subRi(4, 176),
		movRgs(8, 320),
		movMr(5, -56, 8),
		movRgs(8, 344),
		movMr(5, -64, 8),
		movRgs(8, 352),
		movMr(5, -72, 8),
		movRgs(8, 360),
		movMr(5, -80, 8),
		movRgs(8, 376),
		movMr(5, -88, 8),
		movRgs(8, 384),
		movMr(5, -96, 8),
		movRgs(8, 392),
		movMr(5, -104, 8),
		movRgs(8, 208),
		movMr(5, -112, 8),
		movRgs(8, 224),
		movMr(5, -120, 8),
		movRgs(8, 504),
		movMr(5, -128, 8),
		movRgs(8, 65496),
		movMr(5, -136, 8),
		movRgs(8, 496),
		movMr(5, -144, 8),
		movRgs(8, 63400),
		movMr(5, -152, 8),
		movRgs(8, 65528),
		movMr(5, -160, 8),
		movRgs(8, 69696),
		movMr(5, -168, 8),
		movRgs(8, 63408),
		movMr(5, -176, 8),
		movRgs(8, 69656),
		movMr(5, -184, 8),
		movRgs(8, 69664),
		movMr(5, -192, 8),
		movRgs(8, 69672),
		movMr(5, -200, 8),
		movRgs(8, 69680),
		movMr(5, -208, 8),
		movRgs(8, 69688),
		movMr(5, -216, 8),
	)
}

// Save TC[70064] (ffi-cleanup-top) into the free try-frame slot [rbp-224] when ffi-p.
func xaAirM4bTrampTryFfiSave(ffiP any, acc any) any {
	if alTruthy(ffiP) {
		return xaAsm(acc, movRgs(8, 70064), movMr(5, -224, 8))
	} else {
		return acc
	}
}

// Try trampoline segment B: catch barrier and handler install, thunk call, normal-return restore, and the
// rt_try_catch TC restore.
func xaAirM4bTrampTryIrB(acc any) any {
	return xaAsm(
		acc,
		call("rt_catch_barrier"),
		movGsr(344, 5),
		movGsr(352, 4),
		leaRip(0, "rt_try_catch"),
		movGsr(360, 0),
		movGsr(376, 3),
		movGsr(384, 14),
		movGsr(392, 15),
		movRi(0, 0),
		movGsr(69656, 0),
		movGsr(69664, 0),
		movGsr(69672, 0),
		movGsr(69680, 0),
		movGsr(69688, 0),
		movGsr(69696, 0),
		movRgs(0, 400),
		movGsr(63408, 0),
		movRr(0, 4),
		subRi(0, 1048576),
		cmpRr(0, 4),
		jcc("b", ".Lm4b_try_nw"),
		movRi(0, 0),
		label(".Lm4b_try_nw"),
		movRgs(1, 504),
		cmpRi(1, 0),
		jcc("e", ".Lm4b_try_fok"),
		cmpRr(0, 1),
		jcc("ae", ".Lm4b_try_fok"),
		movRr(0, 1),
		label(".Lm4b_try_fok"),
		movGsr(504, 0),
		movRi(0, 3),
		movGsr(320, 0),
		movRm(7, 5, -40),
		movRi(6, 0),
		movRr(2, 4),
		call("rt_call_clo"),
		movMr(5, -40, 0),
		movRm(8, 5, -56),
		movGsr(320, 8),
		movRm(8, 5, -64),
		movGsr(344, 8),
		movRm(8, 5, -72),
		movGsr(352, 8),
		movRm(8, 5, -80),
		movGsr(360, 8),
		movRm(8, 5, -88),
		movGsr(376, 8),
		movRm(8, 5, -96),
		movGsr(384, 8),
		movRm(8, 5, -104),
		movGsr(392, 8),
		movRm(8, 5, -112),
		movGsr(208, 8),
		movRm(8, 5, -120),
		movGsr(224, 8),
		movRm(8, 5, -128),
		movGsr(504, 8),
		movRm(8, 5, -144),
		movGsr(496, 8),
		movRm(8, 5, -152),
		movGsr(63400, 8),
		movRm(8, 5, -160),
		movGsr(65528, 8),
		movRm(8, 5, -168),
		movGsr(69696, 8),
		movRm(8, 5, -176),
		movGsr(63408, 8),
		movRm(8, 5, -184),
		movGsr(69656, 8),
		movRm(8, 5, -192),
		movGsr(69664, 8),
		movRm(8, 5, -200),
		movGsr(69672, 8),
		movRm(8, 5, -208),
		movGsr(69680, 8),
		movRm(8, 5, -216),
		movGsr(69688, 8),
		movRi(8, 0),
		movGsr(200, 8),
		leaRip(7, "m4b_str_ok_raw"),
		movRi(6, 2),
		call("rt_intern_buf"),
		movMr(5, -48, 0),
		jmp(".Lm4b_try_mkvec"),
		label("rt_try_catch"),
		movRm(3, 5, -16),
		movRm(14, 5, -24),
		movRm(15, 5, -32),
		movMr(5, -40, 0),
		movRm(8, 5, -56),
		movGsr(320, 8),
		movRm(8, 5, -64),
		movGsr(344, 8),
		movRm(8, 5, -72),
		movGsr(352, 8),
		movRm(8, 5, -80),
		movGsr(360, 8),
		movRm(8, 5, -88),
		movGsr(376, 8),
		movRm(8, 5, -96),
		movGsr(384, 8),
		movRm(8, 5, -104),
		movGsr(392, 8),
		movRm(8, 5, -112),
		movGsr(208, 8),
		movRm(8, 5, -120),
		movGsr(224, 8),
		movRm(8, 5, -128),
		movGsr(504, 8),
		movRm(8, 5, -144),
		movGsr(496, 8),
		movRm(8, 5, -152),
		movGsr(63400, 8),
		movRm(8, 5, -160),
		movGsr(65528, 8),
		movRm(8, 5, -168),
		movGsr(69696, 8),
		movRm(8, 5, -176),
		movGsr(63408, 8),
		movRm(8, 5, -184),
		movGsr(69656, 8),
		movRm(8, 5, -192),
		movGsr(69664, 8),
		movRm(8, 5, -200),
		movGsr(69672, 8),
		movRm(8, 5, -208),
		movGsr(69680, 8),
		movRm(8, 5, -216),
		movGsr(69688, 8),
		movRi(8, 0),
		movGsr(200, 8),
	)
}

// On a caught trap, unwind the c-str cleanup list back to the top saved at try entry when ffi-p.
func xaAirM4bTrampTryFfiUnwind(ffiP any, acc any) any {
	if alTruthy(ffiP) {
		return xaAsm(
			acc,
			movRgs(0, 70064),
			movRm(7, 5, -224),
			cmpRr(0, 7),
			jcc("e", ".Lm4b_try_noffi"),
			call("rt_ffi_cleanup_unwind"),
			label(".Lm4b_try_noffi"),
		)
	} else {
		return acc
	}
}

// Try trampoline segment C: arena unwind, result vector build, epilogue, and the error entry stubs.
func xaAirM4bTrampTryIrC(acc any) any {
	return xaAsm(
		acc,
		movRgs(0, 65496),
		movRm(1, 5, -136),
		cmpRr(0, 1),
		jcc("be", ".Lm4b_try_noar"),
		movRr(7, 5),
		movRi(6, 0),
		call("rt_arena_unwind_to"),
		label(".Lm4b_try_noar"),
		leaRip(7, "m4b_str_err_raw"),
		movRi(6, 3),
		call("rt_intern_buf"),
		movMr(5, -48, 0),
		label(".Lm4b_try_mkvec"),
		movRi(7, 2),
		leaRm(6, 5, -48),
		call("rt_b_vec"),
		movRm(3, 5, -16),
		movRm(14, 5, -24),
		movRm(15, 5, -32),
		movRr(4, 5),
		pop(5),
		ret(),
		label(".Lm4b_try_notfn"),
		leaRip(7, "m4b_msg_bad_try"),
		addRi(7, 2),
		jmp("rt_fatal_str"),
		label(".Lm4b_try_nested"),
		leaRip(7, "m4b_msg_sb_try"),
		addRi(7, 2),
		jmp("rt_fatal_str"),
	)
}

// Drop the first n elements of list xs (tail-recursive).
func xaAirM4bDropN(n any, xs any) any {
	if ((n <= 0) || (xs == nil)) {
		return xs
	} else {
		return xaAirM4bDropN((n - 1), alTail(xs))
	}
}

// Patch forward numeric M4b try/unwind IR for tc-r15: push 15 (18 15) becomes push-i 7 (20 7); r15 save/reload is dropped.
// The 14-instruction realigned arena-unwind call of rt_unwind_return (push rdi; push r9; ...; pop rdi) becomes a call
// to rt_m4b_ur_arena_r15, an rbp-framed helper whose Win64 SEH record can describe its dynamic stack alignment.
func xaAirM4bPatchR15TryLoop(ir any, acc any) any {
	if (ir == nil) {
		return reverse(acc)
	} else {
		ins := alHead(ir)
		if alEqual(ins, []any{18, 15}) {
			return xaAirM4bPatchR15TryLoop(alTail(ir), alCons([]any{20, 7}, acc))
		} else if (alEqual(ins, []any{18, 7}) &&
			pairp(alTail(ir)) &&
			alEqual(alHead(alTail(ir)), []any{18, 9}) &&
			alEqual(nth(8, ir), []any{9, "rt_arena_unwind_to"}) &&
			alEqual(nth(13, ir), []any{19, 7})) {
			return xaAirM4bPatchR15TryLoop(xaAirM4bDropN(14, ir), alCons([]any{9, "rt_m4b_ur_arena_r15"}, acc))
		} else if (alEqual(ins, []any{71, 392, 15}) || alEqual(ins, []any{2, 15, 5, -32})) {
			return xaAirM4bPatchR15TryLoop(alTail(ir), acc)
		} else {
			return xaAirM4bPatchR15TryLoop(alTail(ir), alCons(ins, acc))
		}
	}
}

// Emit M4b try/unwind trampolines with optional tc-r15 2-root mode (preserving exact stack frame offsets); ffi-p
// selects the try trampoline that also unwinds c-str FFI buffers (see xa-air-m4b-tramp-try-unwind-ir-opts).
func xaAirM4bTrampTryUnwindIrTd(acc any, tcR15P any, ffiP any) any {
	if alTruthy(tcR15P) {
		return xaAsm(
			xaRevPrepend(
				xaAirM4bPatchR15TryLoop(reverse(xaAirM4bTrampTryUnwindIrOpts(nil, ffiP)), nil),
				acc,
			),
			label("rt_m4b_ur_arena_r15"),
			push(5),
			movRr(5, 4),
			push(7),
			push(9),
			andRi(4, -16),
			movRm(7, 9, 8),
			movRr(6, 9),
			call("rt_arena_unwind_to"),
			leaRm(4, 5, -16),
			pop(9),
			pop(7),
			pop(5),
			ret(),
		)
	} else {
		return xaAirM4bTrampTryUnwindIrOpts(acc, ffiP)
	}
}

// Emit M4b concurrency and sandbox trampolines for target flags: x86-64 Android (android-p, tc-r15) gets a raw-mode
// `rt_jit_invoke_tramp` that tail-jumps to the entry with its arguments unpacked (the actor error hook runs through
// it, so a trapping actor unwinds to its catch point instead of exiting the process) and returns nil for every
// sandboxed (!jit) mode; Win64 and SysV keep xa-air-m4b-tramp-par-sb-ir-opts.
func xaAirM4bTrampParSbIrTd(acc any, tcR15P any, androidP any) any {
	if (alTruthy(tcR15P) && alTruthy(androidP)) {
		return xaAsm(
			acc,
			label("rt_clone_thread"),
			movRi(0, -38),
			ret(),
			label("rt_sb_longjmp"),
			movRr(0, 7),
			movRgs(5, 344),
			movRgs(4, 352),
			movRgs(3, 376),
			movRgs(14, 384),
			movRgs(11, 360),
			jmpR(11),
			label("rt_jit_invoke_tramp"),
			cmpRi(1, 0),
			jcc("ne", ".Lm4b_jit_r15_deny"),
			movRi(0, 0),
			movGsr(200, 0),
			movRr(11, 7),
			jmp(".Lm4b_cclo_unpack"),
			label(".Lm4b_jit_r15_deny"),
			movRi(0, 7),
			ret(),
		)
	} else {
		return xaAirM4bTrampParSbIrOpts(acc, tcR15P)
	}
}

// Emit M4b concurrency and sandbox trampolines with optional tc-r15 mode (no Linux syscall/arch_prctl or r15 clobber).
func xaAirM4bTrampParSbIrOpts(acc any, tcR15P any) any {
	if alTruthy(tcR15P) {
		return xaAsm(
			acc,
			label("rt_clone_thread"),
			movRi(0, -38),
			ret(),
			label("rt_sb_longjmp"),
			movRr(0, 7),
			movRgs(5, 344),
			movRgs(4, 352),
			movRgs(3, 376),
			movRgs(14, 384),
			movRgs(11, 360),
			jmpR(11),
			label("rt_jit_invoke_tramp"),
			movRi(0, 7),
			ret(),
		)
	} else {
		return xaAirM4bTrampParSbIr(acc)
	}
}

// Emit M4b concurrency and sandbox trampolines: `rt_clone_thread` (Linux `clone`), `rt_sb_longjmp`, and `rt_jit_invoke_tramp`.
func xaAirM4bTrampParSbIr(acc any) any {
	return xaAsm(
		acc,
		label("rt_clone_thread"),
		andRi(2, -16),
		subRi(2, 32),
		movMr(2, 0, 7),
		movMr(2, 8, 6),
		movMr(2, 16, 1),
		movRi(0, 0),
		movMr(2, 24, 0),
		movRi(7, 331520),
		movRr(6, 2),
		movRi(2, 0),
		movRi(10, 0),
		movRi(8, 0),
		movRi(0, 56),
		syscall(),
		cmpRi(0, 0),
		jcc("ne", ".Lm4b_ct_parent"),
		movRm(14, 4, 0),
		movRm(15, 4, 8),
		movRm(3, 4, 16),
		addRi(4, 32),
		movRi(7, 4097),
		movRr(6, 3),
		movRi(0, 158),
		syscall(),
		cmpRi(0, 0),
		jcc("l", ".Lm4b_ct_fail"),
		movGsr(0, 3),
		movRi(5, 0),
		movRgs(12, 16),
		movRgs(13, 24),
		movRgs(0, 504),
		cmpRi(0, 0),
		jcc("ne", ".Lm4b_ct_slok"),
		movRr(0, 4),
		subRi(0, 262144),
		movGsr(504, 0),
		label(".Lm4b_ct_slok"),
		movRr(0, 14),
		movRr(7, 15),
		movRi(3, 7),
		movRi(14, 7),
		movRi(15, 7),
		callR(0),
		xorRr(7, 7),
		movRi(0, 60),
		syscall(),
		label(".Lm4b_ct_fail"),
		movRi(7, 1),
		movRi(0, 60),
		syscall(),
		label(".Lm4b_ct_parent"),
		ret(),
		label("rt_sb_longjmp"),
		movRr(0, 7),
		movRgs(5, 344),
		movRgs(4, 352),
		movRgs(3, 376),
		movRgs(14, 384),
		movRgs(15, 392),
		movRgs(11, 360),
		jmpR(11),
		label("rt_jit_invoke_tramp"),
		movRgs(10, 512),
		movRi(0, 0),
		movGsr(200, 0),
		cmpRi(1, 0),
		jcc("ne", ".Lm4b_jit_sb"),
		movRr(11, 7),
		jmp(".Lm4b_cclo_unpack"),
		label(".Lm4b_jit_sb"),
		movRgs(0, 504),
		cmpRr(4, 0),
		jcc("be", "rt_sb_stack_err"),
		push(5),
		movRr(5, 4),
		pushI(5),
		push(3),
		push(14),
		push(15),
		pushI(7),
		pushI(7),
		subRi(4, 192),
		movMr(5, -56, 7),
		movMr(5, -64, 6),
		movMr(5, -72, 2),
		movMr(5, -80, 1),
		movMr(5, -88, 8),
		movMr(5, -96, 9),
		movMr(5, -104, 10),
		movRgs(11, 320),
		movMr(5, -112, 11),
		movRgs(11, 344),
		movMr(5, -120, 11),
		movRgs(11, 352),
		movMr(5, -128, 11),
		movRgs(11, 360),
		movMr(5, -136, 11),
		movRgs(11, 376),
		movMr(5, -144, 11),
		movRgs(11, 384),
		movMr(5, -152, 11),
		movRgs(11, 392),
		movMr(5, -160, 11),
		movRgs(11, 208),
		movMr(5, -168, 11),
		movRgs(11, 224),
		movMr(5, -176, 11),
		movRgs(11, 496),
		movMr(5, -184, 11),
		movRgs(11, 504),
		movMr(5, -192, 11),
		movRgs(11, 65496),
		movMr(5, -200, 11),
		movRgs(11, 408),
		movMr(5, -208, 11),
		movRgs(11, 416),
		movMr(5, -216, 11),
		movRgs(11, 424),
		movMr(5, -224, 11),
		movRgs(11, 368),
		movMr(5, -232, 11),
		call("rt_catch_barrier"),
		movGsr(344, 5),
		movGsr(352, 4),
		leaRip(0, "rt_sb_catch"),
		movGsr(360, 0),
		movGsr(376, 3),
		movGsr(384, 14),
		movGsr(392, 15),
		movRm(0, 5, -88),
		movGsr(328, 0),
		movRm(0, 5, -96),
		movGsr(336, 0),
		movRm(0, 5, -104),
		movGsr(496, 0),
		movRm(0, 5, -80),
		movGsr(320, 0),
		cmpRi(0, 2),
		jcc("ne", ".Lm4b_jit_stk"),
		movGsr(408, 12),
		movGsr(368, 13),
		movRi(0, 0),
		movGsr(416, 0),
		movGsr(424, 0),
		movRr(0, 12),
		movRm(1, 5, -96),
		addRr(0, 1),
		jcc("b", ".Lm4b_jit_stk"),
		cmpRr(0, 13),
		jcc("ae", ".Lm4b_jit_stk"),
		movRr(13, 0),
		label(".Lm4b_jit_stk"),
		movRgs(0, 65472),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_jit_hstk"),
		movGsr(504, 0),
		addRi(0, 16646128),
		movRr(4, 0),
		jmp(".Lm4b_jit_invoke"),
		label(".Lm4b_jit_hstk"),
		movRr(0, 4),
		movRi(1, 1048576),
		cmpRr(0, 1),
		jcc("ae", ".Lm4b_jit_sub"),
		movRi(0, 0),
		jmp(".Lm4b_jit_max"),
		label(".Lm4b_jit_sub"),
		subRr(0, 1),
		label(".Lm4b_jit_max"),
		movRgs(1, 504),
		cmpRr(1, 0),
		jcc("ae", ".Lm4b_jit_invoke"),
		movGsr(504, 0),
		label(".Lm4b_jit_invoke"),
		movRm(11, 5, -56),
		movRm(6, 5, -64),
		movRm(2, 5, -72),
		call(".Lm4b_cclo_unpack"),
		movRgs(4, 352),
		movMr(5, -40, 0),
		movRm(0, 5, -80),
		cmpRi(0, 2),
		jcc("ne", ".Lm4b_jit_rst"),
		movRgs(0, 368),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_jit_rst"),
		movRr(13, 0),
		label(".Lm4b_jit_rst"),
		movRm(8, 5, -112),
		movGsr(320, 8),
		movRm(8, 5, -120),
		movGsr(344, 8),
		movRm(8, 5, -128),
		movGsr(352, 8),
		movRm(8, 5, -136),
		movGsr(360, 8),
		movRm(8, 5, -144),
		movGsr(376, 8),
		movRm(8, 5, -152),
		movGsr(384, 8),
		movRm(8, 5, -160),
		movGsr(392, 8),
		movRm(8, 5, -168),
		movGsr(208, 8),
		movRm(8, 5, -176),
		movGsr(224, 8),
		movRm(8, 5, -184),
		movGsr(496, 8),
		movRm(8, 5, -192),
		movGsr(504, 8),
		movRm(8, 5, -232),
		movGsr(368, 8),
		movRi(8, 0),
		movGsr(200, 8),
		movRgs(0, 65496),
		movRm(1, 5, -200),
		cmpRr(0, 1),
		jcc("be", ".Lm4b_jit_noar"),
		movRm(7, 5, -200),
		movRi(6, 0),
		call("rt_arena_unwind_to_depth"),
		label(".Lm4b_jit_noar"),
		leaRip(7, "m4b_str_ok_raw"),
		movRi(6, 2),
		call("rt_intern_buf"),
		movMr(5, -48, 0),
		jmp(".Lm4b_jit_mkvec"),
		label("rt_sb_catch"),
		movRm(3, 5, -16),
		movRm(14, 5, -24),
		movRm(15, 5, -32),
		movMr(5, -40, 0),
		movRm(0, 5, -80),
		cmpRi(0, 2),
		jcc("ne", ".Lm4b_jcat_rst"),
		movRgs(0, 368),
		cmpRi(0, 0),
		jcc("e", ".Lm4b_jcat_rst"),
		movRr(13, 0),
		label(".Lm4b_jcat_rst"),
		movRm(8, 5, -112),
		movGsr(320, 8),
		movRm(8, 5, -120),
		movGsr(344, 8),
		movRm(8, 5, -128),
		movGsr(352, 8),
		movRm(8, 5, -136),
		movGsr(360, 8),
		movRm(8, 5, -144),
		movGsr(376, 8),
		movRm(8, 5, -152),
		movGsr(384, 8),
		movRm(8, 5, -160),
		movGsr(392, 8),
		movRm(8, 5, -168),
		movGsr(208, 8),
		movRm(8, 5, -176),
		movGsr(224, 8),
		movRm(8, 5, -184),
		movGsr(496, 8),
		movRm(8, 5, -192),
		movGsr(504, 8),
		movRm(8, 5, -232),
		movGsr(368, 8),
		movRi(8, 0),
		movGsr(200, 8),
		movRgs(0, 65496),
		movRm(1, 5, -200),
		cmpRr(0, 1),
		jcc("be", ".Lm4b_jcat_noar"),
		movRm(7, 5, -200),
		movRi(6, 0),
		call("rt_arena_unwind_to_depth"),
		label(".Lm4b_jcat_noar"),
		leaRip(7, "m4b_str_err_raw"),
		movRi(6, 3),
		call("rt_intern_buf"),
		movMr(5, -48, 0),
		label(".Lm4b_jit_mkvec"),
		movRi(7, 2),
		leaRm(6, 5, -48),
		call("rt_b_vec"),
		movRm(3, 5, -16),
		movRm(14, 5, -24),
		movRm(15, 5, -32),
		movRr(4, 5),
		pop(5),
		ret(),
	)
}

// Emit M4b x86-64 SHA-NI multi-block SHA-256 compressor trampoline `rt_sha256_blocks_shani(rdi=st_u32x8, rsi=blk, rdx=nblocks)`.
// Frameless leaf: preserves all callee-saved registers and clobbers only rsi, rdx, r8, xmm0..xmm10.
func xaAirM4bTrampShaniIr(acc any) any {
	return xaAsm(
		acc,
		label("rt_sha256_blocks_shani"),
		cmpRi(2, 0),
		jcc("le", ".Lm4b_shani_ret"),
		movdquXm(4, 7, 0),
		movdquXm(5, 7, 16),
		pshufdXxi(4, 4, 27),
		pshufdXxi(5, 5, 27),
		movdqaXx(1, 5),
		punpckhqdqXx(1, 4),
		movdqaXx(2, 5),
		punpcklqdqXx(2, 4),
		leaRip(8, "m4b_shani_shuf"),
		movdquXm(8, 8, 0),
		leaRip(8, "m4b_shani_k32"),
		label(".Lm4b_shani_blk_lp"),
		xaRtActEmitShani64roundsOnto,
		addRi(6, 64),
		subRi(2, 1),
		jcc("ne", ".Lm4b_shani_blk_lp"),
		movdqaXx(4, 2),
		punpckhqdqXx(4, 1),
		movdqaXx(5, 2),
		punpcklqdqXx(5, 1),
		pshufdXxi(4, 4, 27),
		pshufdXxi(5, 5, 27),
		movdquMx(7, 0, 4),
		movdquMx(7, 16, 5),
		label(".Lm4b_shani_ret"),
		ret(),
	)
}

// Assemble the startup path, leaving out the generic dispatcher only for a proven custom CLI export.
func xaAirM4bTrampolineIrOpts(cliMainP any) any {
	a0 := xaAirM4bTrampStartPrefixIr(nil)
	a1 := xaAsm(
		a0,
		jcc("e", func() any { if alTruthy(cliMainP) { return ".Lm4b_exit0" }; return ".Lm4b_nocli" }()),
	)
	a2 := xaAirM4bTrampStartCustomIr(a1)
	a3 := func() any { if alTruthy(cliMainP) { return a2 }; return xaAirM4bTrampStartGenericIr(a2) }()
	a4 := xaAirM4bTrampCliHelpersIr(xaAirM4bTrampStartExitIr(a3))
	a5 := func() any { if alTruthy(cliMainP) { return a4 }; return xaAirM4bTrampCliCallIr(a4) }()
	return reverse(
		func() any {
			__th_1 := a5
			__th_2 := xaAirM4bTrampCloIr(__th_1)
			__th_3 := xaAirM4bTrampTryUnwindIr(__th_2)
			__th_4 := xaAirM4bTrampParSbIr(__th_3)
			return xaAirM4bTrampShaniIr(__th_4)
		}(),
	)
}

// General-purpose trampoline layout used by JIT hosts and by template/self-test tooling.
func xaAirM4bTrampolineIr() any {
	return xaAirM4bTrampolineIrOpts(nil)
}

// Smallest cons-cell count shipped as a static image, below the 250..1,000-cell AST parts of 150-line functions.
func xaQsMinCells() any {
	return 128
}

// Whether images `imgs` (`(qid bytes ncells)`) total 64Ki+ cells, the compiler-sized case `xa-qs-prefault-ir` serves.
func xaQsPrefaultP(imgs any, n any) any {
	if (imgs == nil) {
		return (n >= 65536)
	} else {
		return xaQsPrefaultP(alTail(imgs), alWrap((n + nth(2, alHead(imgs)))))
	}
}

// True for the `__xa_vec_lit` / `__xa_map_lit` heads that make a quoted pair a vector or map literal.
func xaQsMarkerP(hd any) any {
	return alAnd(
		symbolp(hd),
		func() any {
			return alAnd(
				(!(hd == nil)),
				func() any {
					return func() any {
						s := alStr(hd)
						return (alEqual(s, "__xa_vec_lit") || alEqual(s, "__xa_map_lit"))
					}()
				},
			)
		},
	)
}

// Count the cons cells of the quoted data on the work stack `stk` while every atom has a static encoding (nil,
// numbers, strings, symbols); -1 at the first vector or map literal or other value.
func xaQsCellsLoop(stk any, n any) any {
	if (stk == nil) {
		return n
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if (x == nil) {
			return xaQsCellsLoop(rem, n)
		} else if pairp(x) {
			if alTruthy(xaQsMarkerP(alHead(x))) {
				return -1
			} else {
				return xaQsCellsLoop(alCons(alHead(x), alCons(alTail(x), rem)), alWrap((n + 1)))
			}
		} else if (numberp(x) || f64p(x) || stringp(x) || symbolp(x)) {
			return xaQsCellsLoop(rem, n)
		} else {
			return -1
		}
	}
}

// True when quoted datum `qv` ships as a lazily fixed static image: an encodable pair of at least
// `xa-qs-min-cells` cells.
func xaQsStaticP(qv any) any {
	return (pairp(qv) && (xaQsCellsLoop([]any{qv}, 0) >= xaQsMinCells()))
}

// `(slot-label . descriptor-label)` pairs for the static quotes one function compile added to the quote list `qs`
// (its entries in front of the pre-compile list `old`).
func xaQsNewLbls(qs any, old any, mod any, acc any) any {
	if ((qs == nil) || alEq(qs, old)) {
		return acc
	} else {
		ent := alHead(qs)
		return xaQsNewLbls(
			alTail(qs),
			old,
			mod,
			func() any { if alTruthy(xaQsStaticP(alTail(ent))) { return alCons(alCons(xaObjSym("xq_", alHead(ent), mod), xaObjSym("xqd_", alHead(ent), mod)), acc) }; return acc }(),
		)
	}
}

// Descriptor label paired with static quote slot label `s` in `lbls`, else nil.
func xaQsLblDesc(s any, lbls any) any {
	if (lbls == nil) {
		return nil
	} else if alEqual(s, alHead(alHead(lbls))) {
		return alTail(alHead(lbls))
	} else {
		return xaQsLblDesc(s, alTail(lbls))
	}
}

// Descriptor label of the first static quote slot among an instruction's operands `ops`, else nil.
func xaQsInsDesc(ops any, lbls any) any {
	if (!pairp(ops)) {
		return nil
	} else if stringp(alHead(ops)) {
		d := xaQsLblDesc(alHead(ops), lbls)
		if (d == nil) {
			return xaQsInsDesc(alTail(ops), lbls)
		} else {
			return d
		}
	} else {
		return xaQsInsDesc(alTail(ops), lbls)
	}
}

// Rewrite one function's final IR so every instruction touching a static quote slot first runs
// `push rdi; lea rdi, [descriptor]; call xa_qs_chk; pop rdi`, which leaves the flags and all registers intact.
func xaQsRewriteIr(ir any, lbls any, acc any) any {
	if (ir == nil) {
		return reverse(acc)
	} else {
		ins := alHead(ir)
		d := func() any { if pairp(ins) { return xaQsInsDesc(alTail(ins), lbls) }; return nil }()
		return xaQsRewriteIr(
			alTail(ir),
			lbls,
			alCons(ins, func() any { if (d == nil) { return acc }; return alCons([]any{19, 7}, alCons([]any{9, "xa_qs_chk"}, alCons([]any{15, 7, d}, alCons([]any{18, 7}, acc)))) }()),
		)
	}
}

// Shared source-table index for `lbl`, returning #(word nidx back st) with the field word `(index << 3) | tag`;
// `st` is #(mod src-map src-rev nsrc header-word).
func xaQsSrcWord(lbl any, tag any, nidx any, back any, st any) any {
	hit := xaSbGetVal(lbl, alAt(st, 1))
	if (hit == nil) {
		idx := alAt(st, 3)
		return []any{
			(alWrap(alShl(idx, 3)) | tag),
			nidx,
			back,
			[]any{
				alAt(st, 0),
				xaSbPut(lbl, idx, alAt(st, 1)),
				alCons(lbl, alAt(st, 2)),
				alWrap((idx + 1)),
				alAt(st, 4),
			},
		}
	} else {
		return []any{(alWrap(alShl(hit, 3)) | tag), nidx, back, st}
	}
}

// Encode one image field: a pair takes the next cell index (queued on `back`), nil and fixnums are literal words,
// and other atoms become source placeholders (interning symbols, strings and bignums exactly like
// `xa-init-preintern-qval`, and adding one eager quote per f64 atom). Returns #(word nidx back st).
func xaQsEnc(x any, nidx any, back any, st any) any {
	if (x == nil) {
		return []any{7, nidx, back, st}
	} else if pairp(x) {
		return []any{alWrap((alWrap((nidx * 24)) + 1)), alWrap((nidx + 1)), alCons(x, back), st}
	} else if f64p(x) {
		pr := xaCmodAddQuote(x, alAt(st, 0))
		return xaQsSrcWord(xaObjSym("xq_", alHead(pr), alTail(pr)), 2, nidx, back, alPut(st, 0, alTail(pr)))
	} else if numberp(x) {
		if alTruthy(xaFixnumFits(x)) {
			return []any{(x * 8), nidx, back, st}
		} else {
			pr := xaCmodInternBig(alStr(x), alAt(st, 0))
			return xaQsSrcWord(xaObjSym("xbig_", alHead(pr), alTail(pr)), 2, nidx, back, alPut(st, 0, alTail(pr)))
		}
	} else if stringp(x) {
		if (alLen(x) == 0) {
			return xaQsSrcWord("rt_val_empty_str", 2, nidx, back, st)
		} else {
			pr := xaCmodInternStr(x, alAt(st, 0))
			return xaQsSrcWord(xaObjSym("xstr_", alHead(pr), alTail(pr)), 4, nidx, back, alPut(st, 0, alTail(pr)))
		}
	} else {
		low := stringDowncase(alStr(x))
		if alEqual(low, "t") {
			return xaQsSrcWord("rt_val_t", 2, nidx, back, st)
		} else {
			pr := xaCmodInternSym(low, alAt(st, 0))
			return xaQsSrcWord(xaObjSym("xsym_", alHead(pr), alTail(pr)), 2, nidx, back, alPut(st, 0, alTail(pr)))
		}
	}
}

// Little-endian 8-byte image word for `w`; a tagged fixnum word may leave the fixnum range, so wide values are
// split into two's-complement 32-bit halves exactly like `xa-push-u64-raw`.
func xaQsWordBytes(w any) any {
	if ((w >= -1152921504606846976) && (w <= 1152921504606846975)) {
		return bytesU64(w)
	} else {
		lo := alMod(w, 4294967296)
		hi := alMod(alDiv((w - lo), 4294967296), 4294967296)
		return bytesConcat([]any{bytesU32(lo), bytesU32(hi)})
	}
}

// Emit image cells in index order from the FIFO `front` / `back` (back reversed) of queued pairs, returning
// #(reversed-8-byte-words next-cell-index st); each cell is the pair header word, its car and its cdr.
func xaQsImgLoop(front any, back any, nidx any, acc any, st any) any {
	if pairp(front) {
		p := alHead(front)
		rc := xaQsEnc(alHead(p), nidx, back, st)
		rd := xaQsEnc(alTail(p), alAt(rc, 1), alAt(rc, 2), alAt(rc, 3))
		st2 := alAt(rd, 3)
		return xaQsImgLoop(
			alTail(front),
			alAt(rd, 2),
			alAt(rd, 1),
			alCons(xaQsWordBytes(alAt(rd, 0)), alCons(xaQsWordBytes(alAt(rc, 0)), alCons(alAt(st2, 4), acc))),
			st2,
		)
	} else if pairp(back) {
		return xaQsImgLoop(reverse(back), nil, nidx, acc, st)
	} else {
		return []any{acc, nidx, st}
	}
}

// Encode every static quote of `sq` (`(qid . datum)` entries in emission order, root pair at cell 0), returning
// #(image-records st) with forward `(qid bytes ncells)` records.
func xaQsImagesLoop(sq any, acc any, st any) any {
	if (sq == nil) {
		return []any{reverse(acc), st}
	} else {
		ent := alHead(sq)
		r := xaQsImgLoop([]any{alTail(ent)}, nil, 1, nil, st)
		return xaQsImagesLoop(
			alTail(sq),
			alCons([]any{alHead(ent), bytesConcat(reverse(alAt(r, 0))), alAt(r, 1)}, acc),
			alAt(r, 2),
		)
	}
}

// Static quote entries of the emission-ordered quote list `rquos`, kept in order.
func xaQsStaticQuos(rquos any, acc any) any {
	if (rquos == nil) {
		return reverse(acc)
	} else if alTruthy(xaQsStaticP(alTail(alHead(rquos)))) {
		return xaQsStaticQuos(alTail(rquos), alCons(alHead(rquos), acc))
	} else {
		return xaQsStaticQuos(alTail(rquos), acc)
	}
}

// True when quote id `qid` belongs to one of the static entries `sq`.
func xaQsQidInP(qid any, sq any) any {
	if (sq == nil) {
		return nil
	} else if alEqual(qid, alHead(alHead(sq))) {
		return true
	} else {
		return xaQsQidInP(qid, alTail(sq))
	}
}

// The emission-ordered quote list `rquos` without the static entries `sq`: the quotes `xa_init_program` builds.
func xaQsEagerQuos(rquos any, sq any, acc any) any {
	if (rquos == nil) {
		return reverse(acc)
	} else if alTruthy(xaQsQidInP(alHead(alHead(rquos)), sq)) {
		return xaQsEagerQuos(alTail(rquos), sq, acc)
	} else {
		return xaQsEagerQuos(alTail(rquos), sq, alCons(alHead(rquos), acc))
	}
}

// Prepend the 8-aligned image records of `imgs` onto the reversed data accumulator `acc`.
func xaQsImgItems(imgs any, mod any, acc any) any {
	if (imgs == nil) {
		return acc
	} else {
		im := alHead(imgs)
		return xaQsImgItems(
			alTail(imgs),
			mod,
			alCons([]any{48, nth(1, im)}, alCons([]any{0, xaObjSym("xqi_", alHead(im), mod)}, alCons([]any{50}, acc))),
		)
	}
}

// Prepend one 40-byte descriptor per image (flag, spin lock, image address, cell count, quote slot address).
func xaQsDescItems(imgs any, mod any, acc any) any {
	if (imgs == nil) {
		return acc
	} else {
		qid := alHead(alHead(imgs))
		return xaQsDescItems(
			alTail(imgs),
			mod,
			func() any {
				__th_1 := acc
				__th_2 := alCons([]any{0, xaObjSym("xqd_", qid, mod)}, __th_1)
				__th_3 := alCons([]any{46, 0}, __th_2)
				__th_4 := alCons([]any{46, 0}, __th_3)
				__th_5 := alCons([]any{47, xaObjSym("xqi_", qid, mod)}, __th_4)
				__th_6 := alCons([]any{46, nth(2, alHead(imgs))}, __th_5)
				return alCons([]any{47, xaObjSym("xq_", qid, mod)}, __th_6)
			}(),
		)
	}
}

// Prepend the source table entries (labels in index order) onto `acc`.
func xaQsSrcItems(lbls any, acc any) any {
	if (lbls == nil) {
		return acc
	} else {
		return xaQsSrcItems(alTail(lbls), alCons([]any{47, alHead(lbls)}, acc))
	}
}

// User-data records of the static images, appended after the ordinary user data: images, descriptors and the
// source table, bracketed by the `xa_qs_lo` / `xa_qs_hi` range that the startup pre-COW helper write-faults.
func xaQsData(imgs any, srcs any, mod any) any {
	return reverse(
		func() any {
			__th_1 := []any{[]any{0, "xa_qs_lo"}, []any{50}}
			__th_2 := xaQsImgItems(imgs, mod, __th_1)
			__th_3 := alCons([]any{50}, __th_2)
			__th_4 := xaQsDescItems(imgs, mod, __th_3)
			__th_5 := alCons([]any{0, "xa_qs_src"}, __th_4)
			__th_6 := xaQsSrcItems(srcs, __th_5)
			return alCons([]any{0, "xa_qs_hi"}, __th_6)
		}(),
	)
}

// Append one field fix of `xa_qs_fix` for the word at `[rdx+off]` (rsi = image base, r8 = source table): tag 1
// relocates a cell pointer, tag 2 loads the source slot, tag 4 tags the source string address; other words stay.
func xaQsFixFieldIr(off any, sfx any, acc any) any {
	la := alCat(".Lxa_qs_fa", sfx)
	lb := alCat(".Lxa_qs_fb", sfx)
	le := alCat(".Lxa_qs_fe", sfx)
	return xaAsm(
		acc,
		movRm(0, 2, off),
		movRr(9, 0),
		andRi(9, 7),
		cmpRi(9, 1),
		jcc("ne", la),
		addRr(0, 6),
		movMr(2, off, 0),
		jmp(le),
		label(la),
		cmpRi(9, 2),
		jcc("ne", lb),
		shrRi(0, 3),
		movRx64(0, 8, 0),
		movRm(0, 0, 0),
		movMr(2, off, 0),
		jmp(le),
		label(lb),
		cmpRi(9, 4),
		jcc("ne", le),
		shrRi(0, 3),
		movRx64(0, 8, 0),
		addRi(0, 2),
		movMr(2, off, 0),
		label(le),
	)
}

// Raw `xa_qs_chk` / `xa_qs_fix` routines (forward IR). `xa_qs_chk` (rdi = descriptor) returns at once when the
// descriptor flag is set; otherwise it takes the descriptor's spin lock, runs `xa_qs_fix` unless another thread
// already did, publishes the flag and unlocks, saving the flags and every register it touches. `xa_qs_fix` fixes
// every car and cdr of the image, then stores the tagged root (image + 1) into the quote slot.
func xaQsRoutinesIr() any {
	pushfq := bytesByte(156)
	popfq := bytesByte(157)
	a0 := xaAsm(
		nil,
		label("xa_qs_chk"),
		ascii(pushfq),
		push(0),
		movRm(0, 7, 0),
		testRr(0, 0),
		jcc("e", ".Lxa_qs_slow"),
		pop(0),
		ascii(popfq),
		ret(),
		label(".Lxa_qs_slow"),
		push(1),
		push(2),
		push(6),
		push(8),
		push(9),
		push(10),
		push(11),
		label(".Lxa_qs_retry"),
		movRm(0, 7, 0),
		testRr(0, 0),
		jcc("ne", ".Lxa_qs_out"),
		movRi(0, 0),
		movRi(1, 1),
		lockCmpxchgMr(7, 8, 1),
		jcc("ne", ".Lxa_qs_spin"),
		movRm(0, 7, 0),
		testRr(0, 0),
		jcc("ne", ".Lxa_qs_unlock"),
		call("xa_qs_fix"),
		movRi(0, 1),
		movMr(7, 0, 0),
		label(".Lxa_qs_unlock"),
		movRi(0, 0),
		movMr(7, 8, 0),
		jmp(".Lxa_qs_out"),
		label(".Lxa_qs_spin"),
		pause(),
		jmp(".Lxa_qs_retry"),
		label(".Lxa_qs_out"),
		pop(11),
		pop(10),
		pop(9),
		pop(8),
		pop(6),
		pop(2),
		pop(1),
		pop(0),
		ascii(popfq),
		ret(),
		label("xa_qs_fix"),
		movRm(6, 7, 16),
		movRm(1, 7, 24),
		leaRm(2, 6, 8),
		leaRip(8, "xa_qs_src"),
		label(".Lxa_qs_cell"),
		testRr(1, 1),
		jcc("e", ".Lxa_qs_done"),
	)
	a1 := xaQsFixFieldIr(8, "d", xaQsFixFieldIr(0, "a", a0))
	return reverse(
		xaAsm(
			a1,
			addRi(2, 24),
			subRi(1, 1),
			jmp(".Lxa_qs_cell"),
			label(".Lxa_qs_done"),
			movRm(0, 7, 32),
			leaRm(9, 6, 1),
			movMr(0, 0, 9),
			ret(),
		),
	)
}

// Startup IR run first in `xa_init_program` when static images exist (skipped for sandbox workers and under
// ALIEN_NO_PREFAULT=1): a kind-1 runtime helper write-faults the image range `[xa_qs_lo, xa_qs_hi)` with
// value-preserving CAS, and, because the small init program no longer trips the runtime's own init-time prefault
// (`rt_w1s_init_code_span` is 0), a second helper prefaults the fresh nursery the compile allocates into
// (`rt_nur_rsv_base` + 512 KiB up to nursery size + 1 MiB, capped at the reservation end and 64 MiB).
func xaQsPrefaultIr(envlbl any) any {
	return reverse(
		xaAsm(
			nil,
			movRrip(0, "rt_opt_sbworker"),
			cmpRi(0, 0),
			jcc("ne", ".Lxa_qs_pf_done"),
			leaRip(7, envlbl),
			addRi(7, 2),
			movRi(6, 18),
			call("rt_w1s_env_flag1"),
			cmpRi(0, 0),
			jcc("ne", ".Lxa_qs_pf_done"),
			call("rt_w1s_init_code_span"),
			cmpRi(0, 0),
			jcc("ne", ".Lxa_qs_pf_img"),
			movRrip(6, "rt_nur_rsv_base"),
			cmpRi(6, 0),
			jcc("e", ".Lxa_qs_pf_img"),
			movRgs(2, 32),
			addRr(2, 6),
			addRi(2, 1048576),
			addRi(6, 524288),
			movRrip(0, "rt_nur_rsv_end"),
			cmpRr(2, 0),
			jcc("be", ".Lxa_qs_pf_e1"),
			movRr(2, 0),
			label(".Lxa_qs_pf_e1"),
			movRr(0, 6),
			addRi(0, 67108864),
			cmpRr(2, 0),
			jcc("be", ".Lxa_qs_pf_e2"),
			movRr(2, 0),
			label(".Lxa_qs_pf_e2"),
			cmpRr(6, 2),
			jcc("ae", ".Lxa_qs_pf_img"),
			movRi(7, 1),
			call("rt_w1s_helper_spawn"),
			label(".Lxa_qs_pf_img"),
			movRi(7, 1),
			leaRip(6, "xa_qs_lo"),
			leaRip(2, "xa_qs_hi"),
			call("rt_w1s_helper_spawn"),
			label(".Lxa_qs_pf_done"),
		),
	)
}

// `xa-air-m4b-compile-init-program` for the par-fused M4b paths, whose workers rewrote every static quote slot load
// (`xa-qs-rewrite-ir`). Returns `((cmod . sst) . qs-data)`: static quotes are left out of `xa_init_program` (their
// atoms are interned and each f64 atom gets an eager quote), the startup prefault IR and the `xa_qs_*` routines are
// added, and `qs-data` holds the image records for `xa-air-m4b-user-data-qs`. Without static quotes the result is
// exactly the plain init program with nil data.
func xaAirM4bCompileInitProgramQs(cmod any, topFn any, sst any) any {
	qmod0 := xaCmodUpd(cmod, _code, nil, _cold, nil)
	sq := xaQsStaticQuos(reverse(xaCmodXcmquos(qmod0)), nil)
	if (sq == nil) {
		return alCons(xaAirM4bInitProgramCore(qmod0, reverse(xaCmodXcmquos(qmod0)), topFn, sst, nil), nil)
	} else {
		st0 := []any{qmod0, map[any]any{}, nil, 0, bytesU64(6152)}
		ir := xaQsImagesLoop(sq, nil, st0)
		st1 := alAt(ir, 1)
		epr := xaCmodInternStr("ALIEN_NO_PREFAULT=", alAt(st1, 0))
		qmod1 := alTail(epr)
		preIr := func() any { if alTruthy(xaQsPrefaultP(alAt(ir, 0), 0)) { return xaQsPrefaultIr(xaObjSym("xstr_", alHead(epr), qmod1)) }; return nil }()
		eager := xaQsEagerQuos(reverse(xaCmodXcmquos(qmod1)), sq, nil)
		ipr := xaAirM4bInitProgramCore(qmod1, eager, topFn, sst, preIr)
		sst2 := xaStreamAddIr(xaQsRoutinesIr(), 4194304, alTail(ipr))
		return alCons(alCons(alHead(ipr), sst2), xaQsData(alAt(ir, 0), reverse(alAt(st1, 2)), qmod1))
	}
}

// Build pooled AOT data, then append the separately laid-out static quote images when present.
func xaAirM4bUserDataQs(mod any, qsd any) any {
	data := xaBuildUserDataPooled(mod)
	if (qsd == nil) {
		return data
	} else {
		return xaAppendFast(data, qsd)
	}
}

// Compile `xa_init_program` for M4b ELF binaries, honoring `rt_opt_sbworker` skip and 16-byte stack alignment.
func xaAirM4bCompileInitProgram(cmod any, topFn any, sst any) any {
	qmod0 := xaCmodUpd(cmod, _code, nil, _cold, nil)
	return xaAirM4bInitProgramCore(qmod0, reverse(xaCmodXcmquos(qmod0)), topFn, sst, nil)
}

// Init program body over the code-reset module `qmod0`, building the emission-ordered quotes `rquos`; the forward
// IR `pre-ir` runs right after the prologue, before symbol interning.
func xaAirM4bInitProgramCore(qmod0 any, rquos any, topFn any, sst any, preIr any) any {
	initregs := []any{3, 14, 15}
	ctx0 := makeXaFnctx("", "", nil, nil, 0, 0, nil, nil, nil, nil, nil, initregs, 0, nil)
	if (xaListLen(rquos) >= 16) {
		pi := xaInitPreinternQuotes(rquos, 0, 0, 0, nil, qmod0)
		maxs := nth(0, pi)
		totw := nth(1, pi)
		wquos := nth(2, pi)
		smod2 := nth(3, pi)
		nslots0 := (3 + maxs)
		nslots := func() any { if ((nslots0 & 1) == 0) { return alWrap((nslots0 + 1)) }; return nslots0 }()
		objpfx := xaCmodXcmobjpfx(smod2)
		pbuf0 := xaAsm(nil, label("xa_init_program"))
		pbuf1 := xaRtProWith(nslots, 0, pbuf0)
		pbuf2 := xaInitSymsBuf(reverse(xaCmodXcmsymord(smod2)), objpfx, xaRevPrepend(preIr, pbuf1))
		pbuf3 := xaInitBigsBuf(reverse(xaCmodXcmbigord(smod2)), objpfx, pbuf2)
		sst1 := xaStreamAddIr(xaPeepholeForMod(reverse(pbuf3), smod2), 4194304, sst)
		sst2 := xaInitStreamParQuotes(wquos, rquos, totw, 0, xaCmodO2P(smod2), smod2, 4194304, sst1)
		fbuf := xaAsm(nil, call("rt_freeze_const_globals"))
		topcode := func() any { if (xaCmodXcmtops(smod2) == nil) { return nil }; return xaAsm(nil, call(alCat("xfn_", topFn))) }()
		tpr := xaEmitInitTopcode(topcode, true, smod2, fbuf)
		smod2b := alTail(tpr)
		tbuf := xaRtEpiOnto(alHead(tpr))
		sst3 := xaStreamAddIr(xaPeepholeForMod(reverse(tbuf), smod2b), 4194304, sst2)
		smod3 := xaCmodUpd(smod2b, _code, nil)
		return alCons(smod3, sst3)
	} else {
		rq := xaInitQuotesLoop(rquos, ctx0, qmod0)
		ctx2 := alHead(rq)
		qmod1 := alTail(rq)
		quocode := reverse(xaCmodXcmcode(qmod1))
		smod2 := xaCmodUpd(qmod1, _code, nil)
		objpfx := xaCmodXcmobjpfx(smod2)
		nslots0 := (3 + xaFnctxXfcmaxslot(ctx2))
		nslots := func() any { if ((nslots0 & 1) == 0) { return alWrap((nslots0 + 1)) }; return nslots0 }()
		buf := xaAsm(nil, label("xa_init_program"))
		buf_2 := xaRtProWith(nslots, 0, buf)
		buf_3 := xaInitSymsBuf(reverse(xaCmodXcmsymord(smod2)), objpfx, xaRevPrepend(preIr, buf_2))
		buf_4 := xaInitBigsBuf(reverse(xaCmodXcmbigord(smod2)), objpfx, buf_3)
		buf_5 := xaRevPrepend(quocode, buf_4)
		buf_6 := xaAsm(buf_5, call("rt_freeze_const_globals"))
		topcode := func() any { if (xaCmodXcmtops(smod2) == nil) { return nil }; return xaAsm(nil, call(alCat("xfn_", topFn))) }()
		tpr := xaEmitInitTopcode(topcode, true, smod2, buf_6)
		smod2b := alTail(tpr)
		buf_7 := xaRtEpiOnto(alHead(tpr))
		opt := xaPeepholeForMod(reverse(buf_7), smod2b)
		sst2 := xaStreamAddIr(opt, 4194304, sst)
		smod3 := xaCmodUpd(smod2b, _code, nil)
		return alCons(smod3, sst2)
	}
}

// Resolve referenced builtin closure labels (`rt_clo_*`) to their underlying runtime function names as tree-shaking roots.
func xaAirM4bBcloTargetFns(refs any, tbl any, acc any) any {
	if (refs == nil) {
		return acc
	} else {
		hit := xaSbGet(alHead(refs), tbl)
		if (hit == nil) {
			return xaAirM4bBcloTargetFns(alTail(refs), tbl, acc)
		} else {
			return xaAirM4bBcloTargetFns(alTail(refs), tbl, alCons(nth(0, alTail(hit)), acc))
		}
	}
}

// Deduplicate a concatenated list of builtin closure label names while preserving first-seen order.
func xaAirM4bMergeBclosLoop(xs any, seen any, acc any) any {
	if (xs == nil) {
		return reverse(acc)
	} else {
		x := alHead(xs)
		if (xaSbGet(x, seen) == nil) {
			return xaAirM4bMergeBclosLoop(alTail(xs), xaSbPut(x, true, seen), alCons(x, acc))
		} else {
			return xaAirM4bMergeBclosLoop(alTail(xs), seen, acc)
		}
	}
}

// Merge two builtin-closure reference lists without duplicates.
func xaAirM4bMergeBclos(a any, b any) any {
	return xaAirM4bMergeBclosLoop(xaAppendFast(a, b), map[any]any{}, nil)
}

// Runtime functions the fixed M4b trampolines, startup and CLI paths call in every static ELF, whatever the program
// (`rt_w2p_alloc_vec_nil` and `rt_rem_slot` build a quoted vector too wide for init-frame staging in place).
func xaAirM4bStaticRtRoots() any {
	return []any{
		"rt_gc_run",
		"rt_intern_buf",
		"rt_err_notfn",
		"rt_err_arity",
		"rt_err_arity_clo",
		"rt_err_type",
		"rt_err_i64_val",
		"rt_err_catch_depth",
		"rt_fatal_str",
		"rt_b_vec",
		"rt_arena_unwind_to",
		"rt_arena_unwind_to_depth",
		"rt_sigaction_ign_pipe",
		"rt_init_main_stk",
		"rt_w1s_init_heap",
		"rt_freeze_const_globals",
		"rt_find_export",
		"rt_write_cstr",
		"rt_write_all",
		"rt_w1s_str_from_cstr",
		"rt_b_cons",
		"rt_b_reverse",
		"rt_cstr_to_num",
		"rt_b_f64",
		"rt_prim_oob",
		"rt_sb_stack_err",
		"rt_alloc",
		"rt_alloc_slow",
		"rt_rem_slot",
		"rt_w2p_alloc_vec_nil",
		"rt_cli_env_telemetry",
		"rt_print_profile",
	}
}

// Runtime calls only the generic startup dispatcher emits; an exported xa-cli-main already owns argument handling.
func xaAirM4bGenericCliRoots() any {
	return []any{
		"rt_b_format_sexp",
		"rt_b_string_to_number",
		"rt_b_number_to_string",
		"rt_b_parse_lisp",
		"rt_cli_args_list",
		"rt_b_car",
		"rt_apply_list",
		"rt_w2s_cstr_len",
		"rt_cli_file_arg",
		"rt_cli_aln_file_arg",
		"rt_cli_aln_manifest",
		"rt_cli_validate_flags",
		"rt_cli_run_repl",
		"rt_cli_run_comp_daemon",
		"rt_cli_emit_result",
	}
}

// Prove the startup lookup succeeds using the same export rules as xa-build-user-data, not mere name presence.
func xaAirM4bMainExportP(cmod any) any {
	nm := "xa-cli-main"
	return alAnd(
		xaSbHasP(nm, xaCmodXcmfuns(cmod)),
		func() any {
			return alAnd(
				xaStrInListP(nm, xaCmodXcmfunord(cmod)),
				func() any {
					return func() any {
						exps := xaCmodXcmexports(cmod)
						if (exps == nil) {
							return (xaSbGetVal(nm, xaCmodXcmlocals(cmod)) == nil)
						} else {
							return xaStrInListP(nm, exps)
						}
					}()
				},
			)
		},
	)
}

// Build the set of runtime functions directly called by M4b trampolines, quote/bignum init, and builtin closures for RT tree-shaking.
func xaAirM4bExtraRootsOpts(cmod any, bcloRefs any, bcloTbl any, usesJitP any) any {
	base := xaAirM4bStaticRtRoots()
	r0a := func() any { if alTruthy(xaAirM4bMainExportP(cmod)) { return base }; return xaRevPrepend(xaAirM4bGenericCliRoots(), base) }()
	r0 := func() any { if alTruthy(usesJitP) { return alCons("rt_sandbox_worker_main", alCons("rt_w2s_jit_cli_exec", alCons("rt_w2s_jit_cli_cleanup", r0a))) }; return r0a }()
	r1 := func() any { if (xaCmodXcmbigord(cmod) == nil) { return r0 }; return alCons("rt_cstr_to_num", r0) }()
	r2 := func() any { if (xaCmodXcmquos(cmod) == nil) { return r1 }; return alCons("rt_b_cons", alCons("rt_b_map_from_pairs", alCons("rt_b_f64", alCons("rt_cstr_to_num", r1)))) }()
	return xaAirM4bBcloTargetFns(bcloRefs, bcloTbl, r2)
}

// Emit minimal fallback stubs for shaken-out JIT/sandbox CLI entrypoints (`rt_sandbox_worker_main`, `rt_w2s_jit_cli_*`) in non-JIT M4b builds.
// `rt-names` is the name -> t membership map of the kept runtime routines.
func xaAirM4bNonjitStubsIr(rtNames any) any {
	a0 := nil
	a1 := func() any { if (xaSbHasP("rt_sandbox_worker_main", rtNames) == nil) { return xaAsm(a0, label("rt_sandbox_worker_main"), movRi(7, 1), movRi(0, 231), syscall()) }; return a0 }()
	a2 := func() any {
		if (!(alTruthy(xaSbHasP("rt_w2s_jit_cli_exec", rtNames)) ||
			alTruthy(xaSbHasP("rt_aot_jit_cli_exec", rtNames)))) {
			return xaAsm(a1, label("rt_w2s_jit_cli_exec"), movRi(7, 1), movRi(0, 231), syscall())
		} else {
			return a1
		}
	}()
	a3 := func() any { if (xaSbHasP("rt_w2s_jit_cli_cleanup", rtNames) == nil) { return xaAsm(a2, label("rt_w2s_jit_cli_cleanup"), ret()) }; return a2 }()
	return reverse(xaAirM4bStandaloneJitStubs(xaAirRtStandaloneJitAlts(), rtNames, a3))
}

// Emit the 16 `rt_err_i64_r0..15` compatibility stubs jumping to `rt_err_not_num` for JIT-emitted code in M4b binaries.
func xaAirM4bJitErrI64Stubs(i any, acc any) any {
	if (i > 15) {
		return acc
	} else {
		return xaAirM4bJitErrI64Stubs(
			(i + 1),
			xaAsm(acc, label(alCat("rt_err_i64_r", alStr(i))), jmp("rt_err_not_num")),
		)
	}
}

// Emit JIT runtime compatibility bridges (`rt_bytes_notstr`, `rt_cons_slow`, `rt_f64_xmm0_to_int`, `rt_err_i64_r*`) for M4b.
func xaAirM4bJitCompatIr() any {
	return reverse(
		xaAirM4bJitErrI64Stubs(
			0,
			xaAsm(
				nil,
				label("rt_bytes_notstr"),
				jmp("rt_err_not_str"),
				label("rt_f64_xmm0_to_int"),
				movqRx(1, 0),
				shrRi(1, 52),
				andRi(1, 2047),
				cmpRi(1, 2047),
				jcc("e", "rt_err_type"),
				cvttsd2siRx(7, 0),
				movRi(1, 1),
				shlRi(1, 63),
				cmpRr(7, 1),
				jcc("ne", "rt_i64_to_val"),
				movqRx(1, 0),
				movRi(2, 50144),
				shlRi(2, 48),
				cmpRr(1, 2),
				jcc("ne", "rt_err_type"),
				jmp("rt_i64_to_val"),
			),
		),
	)
}

// Append unseen string references from `xs` into `acc` while updating the deduplication map `seen`.
func xaAirM4bDedupRefsLoop(xs any, seen any, acc any) any {
	if (xs == nil) {
		return alCons(seen, acc)
	} else {
		x := alHead(xs)
		if (stringp(x) && (xaSbGet(x, seen) == nil)) {
			return xaAirM4bDedupRefsLoop(alTail(xs), xaSbPut(x, true, seen), alCons(x, acc))
		} else {
			return xaAirM4bDedupRefsLoop(alTail(xs), seen, acc)
		}
	}
}

// Fused M4b worker inner loop: H-opt -> H2L -> L-opt -> optional `--profile` fid tag (`pctx` = `(funs . top-fn)`)
// -> x86-64 codegen -> peephole -> stream, collecting runtime-shaker refs, builtin-closure refs, and JIT use.
func xaAirM4bParFusedChunkLoop(hfuncs any, dataKinds any, fnLblMap any, dataMap any, bcloTbl any, mod any, sst any, sdefs any, target any, jitP any, bcloSeen any, bcloAcc any, rtSeen any, rtAcc any, pctx any) any {
	if (hfuncs == nil) {
		return []any{mod, sst, sdefs, jitP, bcloSeen, bcloAcc, rtAcc}
	} else {
		afn1 := xaAirOptHFn(alHead(hfuncs))
		afn2 := xaAirH2lFnWithData(afn1, dataKinds)
		afn3 := xaAirOptLFn(afn2)
		afn4 := func() any { if (pctx == nil) { return afn3 }; return xaAirAttachProfFidOne(afn3, alHead(pctx), alTail(pctx)) }()
		blks := xaAirFnBlocks(afn3)
		nb := xaAirVNblks(blks)
		fnRefs := func() any { if alTruthy(jitP) { return nil }; return xaAirRtShakeScanBlks(blks, 0, nb, nil) }()
		br := func() any { if alTruthy(jitP) { return alCons(bcloSeen, bcloAcc) }; return xaAirRtCollectBlksBclos(blks, 0, nb, bcloTbl, bcloSeen, bcloAcc) }()
		nbSeen := alHead(br)
		nbAcc := alTail(br)
		jit1 := alOr(
			jitP,
			func() any {
				return alOr(
					xaAirRtJitFnNameP(xaAirFnName(afn3)),
					func() any {
						return alOr(
							xaAirM4bAnyFullRuntimeRefP(fnRefs),
							func() any {
								return xaAirM4bAnyFullRuntimeRefP(nbAcc)
							},
						)
					},
				)
			},
		)
		rr := func() any { if alTruthy(jit1) { return alCons(rtSeen, rtAcc) }; return xaAirM4bDedupRefsLoop(fnRefs, rtSeen, rtAcc) }()
		res := xaBeX64CompileFnWithTgt(afn4, fnLblMap, dataMap, mod, nil, nil, target)
		if alTruthy(xaAirErrP(res)) {
			panic(alTail(res))
		} else {
			payload := alTail(res)
			irList := nth(0, payload)
			newMod := nth(1, payload)
			opt0 := xaPeepholeO2(irList)
			qsl := xaQsNewLbls(xaCmodXcmquos(newMod), xaCmodXcmquos(mod), newMod, nil)
			opt := func() any { if (qsl == nil) { return opt0 }; return xaQsRewriteIr(opt0, qsl, nil) }()
			streamed := xaParStreamFn(opt, sst, sdefs)
			nsst := alHead(streamed)
			nsdefs := alTail(streamed)
			return xaAirM4bParFusedChunkLoop(
				alTail(hfuncs),
				dataKinds,
				fnLblMap,
				dataMap,
				bcloTbl,
				xaParResetCode(newMod),
				nsst,
				nsdefs,
				target,
				jit1,
				nbSeen,
				nbAcc,
				alHead(rr),
				alTail(rr),
				pctx,
			)
		}
	}
}

// Whether source-level instrumentation requires preserving M4b calls as written.
func xaAirM4bNoInlineP(cmod any, prof any) any {
	return alOr(
		prof,
		func() any {
			return alOr(xaCmodTraceFn(cmod), func() any { return xaCmodContractsP(cmod) })
		},
	)
}

// Find private inlinees using the -O2 inliner's 95-node AST screen, without admitting a self-recursive peel.
func xaAirM4bInlineCandidates(names any, funs any, counts any, utbl any, acc any) any {
	if (names == nil) {
		return acc
	} else {
		name := alHead(names)
		count := xaO2CcGet(name, counts)
		rec := xaSbGetVal(name, funs)
		body := nth(3, rec)
		uniq := alTail(xaUqUtblGet(name, utbl))
		cost := func() any {
			if ((count > 0) &&
				(count <= 3) &&
				(nth(1, rec) <= 6) &&
				pairp(body) &&
				(alTail(body) == nil) &&
				(uniq == nil)) {
				return xaO2InlineAstLoop(body, name, funs, 0, 0, 0)
			} else {
				return nil
			}
		}()
		return xaAirM4bInlineCandidates(
			alTail(names),
			funs,
			counts,
			utbl,
			func() any { if (alTruthy(cost) && (nth(1, cost) == 0) && ((count == 1) || (alHead(cost) <= 35))) { return alPut(acc, name, count) }; return acc }(),
		)
	}
}

// Reuse the -O2 inliner's call-site cost estimate. Dead-definition removal separately proves there are no references.
func xaAirM4bInlinePlan(cmod any) any {
	locals := xaCmodXcmlocals(cmod)
	names := xaCmodXcmfunord(cmod)
	exports := xaBuildNameSet(xaCmodXcmexports(cmod), nil)
	private := xaAirM4bInlinePrivate(names, locals, exports, nil)
	if (private == nil) {
		return map[any]any{}
	} else {
		funs := xaCmodXcmfuns(cmod)
		counts := xaO2CcDefuns(names, funs, xaO2CcScan(xaCmodXcmtops(cmod), "", funs, map[any]any{}))
		return xaAirM4bInlineCandidates(private, funs, counts, xaCmodUtbl(cmod), map[any]any{})
	}
}

// Collect only private definitions which are not named in an explicit export list.
func xaAirM4bInlinePrivate(names any, locals any, exports any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		name := alHead(names)
		return xaAirM4bInlinePrivate(
			alTail(names),
			locals,
			exports,
			func() any { if (alTruthy(xaSbGetVal(name, locals)) && (!(alTruthy(xaSbHasP(name, exports))))) { return alCons(name, acc) }; return acc }(),
		)
	}
}

// Reject context-sensitive ops and ownership facts before reusing the AIR-H instruction cloner.
func xaAirM4bInlineSafeInsts(insts any, i any, n any, vt any, kinds any) any {
	if (i >= n) {
		return true
	} else {
		ins := alAt(insts, i)
		op := xaAirInstOp(ins)
		return alAnd(
			(!(alEqual(op, "h.catch.enter") ||
				alEqual(op, "h.catch.exit") ||
				alEqual(op, "h.arena.enter") ||
				alEqual(op, "h.arena.exit") ||
				alEqual(op, "h.clo.new") ||
				alEqual(op, "h.case") ||
				alEqual(op, "call.clo") ||
				alEqual(op, "h.mv.call") ||
				(alEqual(op, "call.rt") && alTruthy(xaAirVFbipRtP(xaAirVCalleeName(xaAirInstArgs(ins))))))),
			func() any {
				return alAnd(
					(!alTruthy(xaAirVIsConsumingP(ins))),
					func() any {
						return alAnd(
							(!(alTruthy(xaAirVHasFactP(xaAirInstFacts(ins), "unique")))),
							func() any {
								return alAnd(
									(!(alTruthy(xaAirOptHInlineDstsUniqueP(xaAirInstDsts(ins), vt)))),
									func() any {
										return alAnd(
											xaAirOptHInlineDataOkP(xaAirInstArgs(ins), kinds),
											func() any {
												return xaAirM4bInlineSafeInsts(insts, alWrap((i + 1)), n, vt, kinds)
											},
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

// Normalize a fixed-width forwarding tail call so each cloned exit can jump to the caller's continuation.
func xaAirM4bInlineReturningBlock(blk any, sigs any, nrets any, rets any, used any, next any) any {
	term := xaAirBlkTerm(blk)
	args := xaAirTermArgs(term)
	op := xaAirTermOp(term)
	sig := func() any { if alEqual(op, "tailcall") { return xaSbGetVal(xaAirVCalleeName(args), sigs) }; return nil }()
	tret := func() any { if (alTruthy(sig) && (xaListLen(sig) > 5) && pairp(nth(5, sig))) { return alTail(nth(5, sig)) }; return "val" }()
	if (!alTruthy(xaAirVTailcallOpP(op))) {
		return alCons(blk, next)
	} else if (alTruthy(sig) &&
		(xaAirTermAttrs(term) == nil) &&
		(nth(1, sig) == nrets) &&
		(((nrets == 1) && alEqual(tret, alHead(rets))) || ((nrets > 1) && alTruthy(nth(4, sig))))) {
		fr := xaAirM4bInlineResults(rets, used, next, nil)
		dsts := alHead(fr)
		c := xaAirMkInst(
			dsts,
			"call",
			args,
			nil,
			xaAirTermSrc(term),
			func() any { if (nrets > 1) { return []any{[]any{"mv-exact", true}} }; return nil }(),
		)
		insts := xaAirBlkInsts(blk)
		ni := xaAirListToVec(reverse(alCons(c, xaAirOptVecToRevList(insts, 0, alLen(insts), nil))))
		ret := xaAirMkTerm("ret", xaAirM4bInlineResultOps(dsts, nil), xaAirTermSrc(term), nil)
		return alCons(xaAirMkBlk(xaAirBlkId(blk), xaAirBlkName(blk), xaAirBlkParams(blk), ni, ret, xaAirBlkAttrs(blk)), alTail(fr))
	} else {
		return nil
	}
}

// Make collision-free AIR destinations preserving exact return types for a fixed-width tail call.
func xaAirM4bInlineResults(rets any, used any, next any, acc any) any {
	if (rets == nil) {
		return alCons(reverse(acc), next)
	} else {
		fr := xaAirOptFreshVar("inlret", next, used)
		return xaAirM4bInlineResults(
			alTail(rets),
			used,
			alTail(fr),
			alCons([]any{alHead(fr), alHead(rets)}, acc),
		)
	}
}

// Project SSA variables from a fixed-width result list.
func xaAirM4bInlineResultOps(dsts any, acc any) any {
	if (dsts == nil) {
		return reverse(acc)
	} else {
		return xaAirM4bInlineResultOps(alTail(dsts), alCons([]any{alSym("var"), alHead(alHead(dsts))}, acc))
	}
}

// Validate an acyclic lowered body and normalize its fixed-width exits for the existing AIR cloner.
func xaAirM4bInlineCalleeBlocks(blocks any, i any, n any, vt any, kinds any, sigs any, nrets any, rets any, next any, acc any) any {
	if (i >= n) {
		return reverse(acc)
	} else {
		blk := alAt(blocks, i)
		ins := xaAirBlkInsts(blk)
		term := xaAirBlkTerm(blk)
		op := xaAirTermOp(term)
		if ((!(alTruthy(xaAirVHasAttrP(xaAirBlkAttrs(blk), "handler")))) &&
			alTruthy(xaAirOptHInlineParamsOkP(xaAirBlkParams(blk), vt)) &&
			alTruthy(xaAirM4bInlineSafeInsts(ins, 0, alLen(ins), vt, kinds)) &&
			alTruthy(func() any {
				if alEqual(op, "ret") {
					return ((xaAirTermAttrs(term) == nil) && (xaListLen(xaAirTermArgs(term)) == nrets))
				} else {
					return alOr(
						alEqual(op, "jump"),
						func() any {
							return alOr(
								alEqual(op, "br"),
								func() any {
									return alOr(
										alEqual(op, "switch"),
										func() any {
											return alOr(alEqual(op, "trap"), func() any { return xaAirVTailcallOpP(op) })
										},
									)
								},
							)
						},
					)
				}
			}())) {
			r := xaAirM4bInlineReturningBlock(blk, sigs, nrets, rets, vt, next)
			if alTruthy(r) {
				return xaAirM4bInlineCalleeBlocks(
					blocks,
					alWrap((i + 1)),
					n,
					vt,
					kinds,
					sigs,
					nrets,
					rets,
					alTail(r),
					alCons(alHead(r), acc),
				)
			} else {
				return nil
			}
		} else {
			return nil
		}
	}
}

// Index private fixed-width callees with bounded, acyclic AIR bodies; keep all of their lowered type checks.
func xaAirM4bInlineAirCandidates(fns any, plan any, sigs any, kinds any, acc any) any {
	if (fns == nil) {
		return acc
	} else {
		fn := alHead(fns)
		name := xaAirFnName(fn)
		sig := func() any { if alHas(plan, name) { return xaSbGetVal(name, sigs) }; return nil }()
		blocks := xaAirFnBlocks(fn)
		nb := alLen(blocks)
		rets := xaAirFnRets(fn)
		nrets := func() any { if alTruthy(sig) { return nth(1, sig) }; return 0 }()
		new_2 := func() any {
			if (alTruthy(sig) &&
				(nrets > 0) &&
				(xaListLen(rets) == nrets) &&
				((nrets == 1) || alTruthy(nth(4, sig))) &&
				(nb <= 16) &&
				(xaAirFnCaps(fn) == 0) &&
				(!alTruthy(xaAirOptHInlineFnForbiddenAttrP(fn))) &&
				alTruthy(xaAirOptHInlineAcyclicP(blocks, xaAirFnBlkidx(fn)))) {
				return xaAirM4bInlineCalleeBlocks(blocks, 0, nb, xaAirFnValtbl(fn), kinds, sigs, nrets, rets, 0, nil)
			} else {
				return nil
			}
		}()
		return xaAirM4bInlineAirCandidates(
			alTail(fns),
			plan,
			sigs,
			kinds,
			func() any { if alTruthy(new_2) { return alPut(acc, name, xaAirOptRebuildFn(fn, xaAirListToVec(new_2))) }; return acc }(),
		)
	}
}

// Pick an ordinary direct call whose result ABI agrees exactly with the normalized inlinee.
func xaAirM4bInlineCallCandidate(ins any, caller any, candidates any) any {
	args := xaAirInstArgs(ins)
	name := func() any { if alEqual(xaAirInstOp(ins), "call") { return xaAirVCalleeName(args) }; return nil }()
	cand := func() any { if (alTruthy(name) && (!(alEqual(name, xaAirFnName(caller))))) { return alGet(candidates, name) }; return nil }()
	attrs := xaAirInstAttrs(ins)
	dsts := xaAirInstDsts(ins)
	vt := xaAirFnValtbl(caller)
	if (alTruthy(cand) &&
		((attrs == nil) || alEqual(attrs, []any{[]any{"mv-exact", true}})) &&
		(!(alTruthy(xaAirVHasFactP(xaAirInstFacts(ins), "unique")))) &&
		(!(alTruthy(xaAirOptHInlineDstsUniqueP(dsts, vt)))) &&
		alTruthy(xaAirOptHInlineDstsMatchP(dsts, xaAirFnRets(cand))) &&
		alTruthy(xaAirOptHInlineArgsMatchP(alTail(args), xaAirFnParams(cand), vt))) {
		return cand
	} else {
		return nil
	}
}

// Split the original block once per selected call. Never rescan a cloned body, including mutual recursion.
func xaAirM4bInlineBlock(ins any, i any, n any, curName any, params any, attrs any, term any, caller any, candidates any, acc any, ctx any) any {
	if (i >= n) {
		return []any{
			alCons(xaAirMkBlk(0, curName, params, xaAirListToVec(reverse(acc)), term, attrs), nth(4, ctx)),
			nth(0, ctx),
			nth(1, ctx),
			nth(2, ctx),
			nth(3, ctx),
			nth(5, ctx),
		}
	} else {
		site := alAt(ins, i)
		cand := func() any { if (nth(5, ctx) < 3) { return xaAirM4bInlineCallCandidate(site, caller, candidates) }; return nil }()
		if (cand == nil) {
			return xaAirM4bInlineBlock(
				ins,
				alWrap((i + 1)),
				n,
				curName,
				params,
				attrs,
				term,
				caller,
				candidates,
				alCons(site, acc),
				ctx,
			)
		} else {
			blocks := xaAirFnBlocks(cand)
			src := xaAirInstSrc(site)
			abn := xaAirOptHInlineAllocBnames(blocks, 0, alLen(blocks), nth(2, ctx), nth(3, ctx), map[any]any{})
			bmap := nth(2, abn)
			post := xaAirOptFreshVar("inljoin", nth(1, abn), nth(0, abn))
			entry := alGet(bmap, xaAirBlkName(alAt(blocks, 0)))
			args := alTail(xaAirInstArgs(site))
			bp := xaAirOptHInlineBindParams(
				xaAirFnParams(cand),
				args,
				src,
				nth(0, ctx),
				xaAirFnValtbl(caller),
				nth(1, ctx),
				map[any]any{},
				acc,
				0,
			)
			jmp := xaAirMkTerm("jump", []any{[]any{alSym("blk-ref"), entry, nil}}, src, nil)
			pre := xaAirMkBlk(0, curName, params, xaAirListToVec(reverse(nth(4, bp))), jmp, attrs)
			crpo := alHead(xaAirOptBlksRpo(blocks, xaAirFnBlkidx(cand)))
			cl := xaAirOptHInlineCloneBlksRpo(
				crpo,
				blocks,
				bmap,
				alHead(post),
				src,
				nth(0, bp),
				nth(1, bp),
				nth(2, bp),
				nth(3, bp),
				0,
				map[any]any{},
			)
			out := xaAirM4bInlineClones(nth(5, cl), 0, nth(4, cl), alCons(pre, nth(4, ctx)))
			postParams := xaAirM4bInlinePostParams(xaAirInstDsts(site), xaAirInstFacts(site), nil)
			next := []any{
				nth(0, cl),
				nth(2, cl),
				alPut(nth(0, abn), alHead(post), true),
				alTail(post),
				out,
				alWrap((nth(5, ctx) + 1)),
			}
			return xaAirM4bInlineBlock(
				ins,
				alWrap((i + 1)),
				n,
				alHead(post),
				postParams,
				nil,
				term,
				caller,
				candidates,
				nil,
				next,
			)
		}
	}
}

// Append cloned CFG blocks in RPO to the reversed output; rebuild assigns the final block IDs.
func xaAirM4bInlineClones(blks any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaAirM4bInlineClones(blks, alWrap((i + 1)), n, alCons(alGet(blks, i), acc))
	}
}

// Bind the original call result names, including all MV slots, on the continuation block.
func xaAirM4bInlinePostParams(dsts any, facts any, acc any) any {
	if (dsts == nil) {
		return reverse(acc)
	} else {
		d := alHead(dsts)
		return xaAirM4bInlinePostParams(
			alTail(dsts),
			facts,
			alCons([]any{xaAirVDstName(d), xaAirVDstType(d), facts}, acc),
		)
	}
}

// Walk only original blocks and preserve the original function when no call was changed.
func xaAirM4bInlineBlocks(blocks any, i any, n any, caller any, candidates any, ctx any) any {
	if (i >= n) {
		if (nth(5, ctx) == 0) {
			return caller
		} else {
			return xaAirOptRebuildFn(caller, xaAirListToVec(reverse(nth(4, ctx))))
		}
	} else {
		blk := alAt(blocks, i)
		ins := xaAirBlkInsts(blk)
		r := xaAirM4bInlineBlock(
			ins,
			0,
			alLen(ins),
			xaAirBlkName(blk),
			xaAirBlkParams(blk),
			xaAirBlkAttrs(blk),
			xaAirBlkTerm(blk),
			caller,
			candidates,
			nil,
			ctx,
		)
		return xaAirM4bInlineBlocks(
			blocks,
			alWrap((i + 1)),
			n,
			caller,
			candidates,
			[]any{nth(1, r), nth(2, r), nth(3, r), nth(4, r), nth(0, r), nth(5, r)},
		)
	}
}

// Rewrite callers with a small per-function expansion budget, retaining original exported definitions.
func xaAirM4bInlineAirFns(fns any, candidates any, acc any) any {
	if (fns == nil) {
		return reverse(acc)
	} else {
		fn := alHead(fns)
		blocks := xaAirFnBlocks(fn)
		nb := alLen(blocks)
		nf := xaAirM4bInlineBlocks(
			blocks,
			0,
			nb,
			fn,
			candidates,
			[]any{xaAirFnValtbl(fn), 0, xaAirOptHInlineSeedBnames(blocks, 0, nb, map[any]any{}), 0, nil, 0},
		)
		return xaAirM4bInlineAirFns(alTail(fns), candidates, alCons(nf, acc))
	}
}

// Estimate unquoted AST node weight of an expression, skipping inside `(quote ...)` and capping at `lim`.
func xaAirExprWeightLoop(stk any, w any, lim any) any {
	if ((stk == nil) || (w >= lim)) {
		return w
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if pairp(x) {
			hd := alHead(x)
			if alEq(hd, alSym("quote")) {
				return xaAirExprWeightLoop(rem, alWrap((w + 2)), lim)
			} else {
				return xaAirExprWeightLoop(alCons(hd, alCons(alTail(x), rem)), alWrap((w + 1)), lim)
			}
		} else {
			return xaAirExprWeightLoop(rem, w, lim)
		}
	}
}

// Compute unquoted AST compilation weight for a scanned definition record `(fname params retcnt caps body ...)`.
func xaAirDefWeight(d any) any {
	return xaAirExprWeightLoop([]any{nth(4, d)}, 1, 2500)
}

// Sum AIR block instruction counts across a function's block vector to weight parallel compilation chunks.
func xaAirHfnBlksWeight(blks any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		return xaAirHfnBlksWeight(
			blks,
			alWrap((i + 1)),
			n,
			alWrap((acc + alWrap((2 + alLen(xaAirBlkInsts(alAt(blks, i))))))),
		)
	}
}

// Compute total AIR instruction weight for an already-lowered AIR-H function.
func xaAirHfnWeight(afn any) any {
	blks := xaAirFnBlocks(afn)
	return xaAirHfnBlksWeight(blks, 0, alLen(blks), 1)
}

// Sum total AIR-H instruction counts across a list of lowered functions for O(n) inline size guarding.
func xaAirM4bCountFnsInsts(fns any, acc any) any {
	if (fns == nil) {
		return acc
	} else {
		return xaAirM4bCountFnsInsts(alTail(fns), alWrap((acc + xaAirHfnWeight(alHead(fns)))))
	}
}

// Stable descending merge of two `(weight . item)` lists sorted by non-increasing fixnum weight.
func xaAirWmergeDesc(a any, b any, acc any) any {
	if (a == nil) {
		return xaRevPrepend(acc, b)
	} else if (b == nil) {
		return xaRevPrepend(acc, a)
	} else if (alHead(alHead(a)) >= alHead(alHead(b))) {
		return xaAirWmergeDesc(alTail(a), b, alCons(alHead(a), acc))
	} else {
		return xaAirWmergeDesc(a, alTail(b), alCons(alHead(b), acc))
	}
}

// Merge adjacent pairs of descending sorted runs into a single pass of bottom-up merge sort.
func xaAirWmergePassDesc(runs any, acc any) any {
	if (runs == nil) {
		return reverse(acc)
	} else if (alTail(runs) == nil) {
		return reverse(alCons(alHead(runs), acc))
	} else {
		return xaAirWmergePassDesc(
			alTail(alTail(runs)),
			alCons(xaAirWmergeDesc(alHead(runs), nth(1, runs), nil), acc),
		)
	}
}

// Split `(weight . item)` pairs into maximal non-increasing runs for bottom-up natural merge sort.
func xaAirWrunsDesc(xs any, curRev any, runs any) any {
	if (xs == nil) {
		return reverse(func() any { if (curRev == nil) { return runs }; return alCons(reverse(curRev), runs) }())
	} else if ((curRev == nil) || (alHead(alHead(curRev)) >= alHead(alHead(xs)))) {
		return xaAirWrunsDesc(alTail(xs), alCons(alHead(xs), curRev), runs)
	} else {
		return xaAirWrunsDesc(alTail(xs), []any{alHead(xs)}, alCons(reverse(curRev), runs))
	}
}

// Repeatedly merge descending run lists until a single globally sorted list remains.
func xaAirWmsortRunsDesc(runs any) any {
	if (runs == nil) {
		return nil
	} else if (alTail(runs) == nil) {
		return alHead(runs)
	} else {
		return xaAirWmsortRunsDesc(xaAirWmergePassDesc(runs, nil))
	}
}

// Deterministically sort `(weight . item)` pairs by non-increasing fixnum weight (preserving input order on ties).
func xaAirWsortDesc(xs any) any {
	return xaAirWmsortRunsDesc(xaAirWrunsDesc(xs, nil, nil))
}

// Attach unquoted AST weights to scanned defs in module order.
func xaAirWeightDefsLoop(defs any, acc any) any {
	if (defs == nil) {
		return reverse(acc)
	} else {
		d := alHead(defs)
		return xaAirWeightDefsLoop(alTail(defs), alCons(alCons(xaAirDefWeight(d), d), acc))
	}
}

// Attach AIR instruction weights to lowered AIR-H functions in module order.
func xaAirWeightHfnsLoop(hfns any, acc any) any {
	if (hfns == nil) {
		return reverse(acc)
	} else {
		f := alHead(hfns)
		return xaAirWeightHfnsLoop(alTail(hfns), alCons(alCons(xaAirHfnWeight(f), f), acc))
	}
}

// Find the bucket index in `[0, k)` with minimum current load (breaking ties by smallest index).
func xaAirLptMinIdx(loads any, i any, k any, bestI any, bestV any) any {
	if (i >= k) {
		return bestI
	} else {
		v := alVecRef(loads, i)
		if (v < bestV) {
			return xaAirLptMinIdx(loads, alWrap((i + 1)), k, i, v)
		} else {
			return xaAirLptMinIdx(loads, alWrap((i + 1)), k, bestI, bestV)
		}
	}
}

// Greedily assign descending weighted items to the lightest of `k` buckets (deterministic LPT scheduling).
func xaAirLptAssign(witems any, loads any, bmap any, k any) any {
	if (witems == nil) {
		return alCons(loads, bmap)
	} else {
		wi := alHead(witems)
		w := alHead(wi)
		it := alTail(wi)
		bi := xaAirLptMinIdx(loads, 1, k, 0, alVecRef(loads, 0))
		nloads := i64VecSet(loads, bi, alWrap((alVecRef(loads, bi) + w)))
		cur := xaSbGetVal(bi, bmap)
		nbmap := xaSbPut(bi, alCons(it, cur), bmap)
		return xaAirLptAssign(alTail(witems), nloads, nbmap, k)
	}
}

// Collect non-empty LPT buckets as `(load . forward-items)` pairs for heaviest-first work-stealing ordering.
func xaAirLptCollect(loads any, bmap any, i any, k any, acc any) any {
	if (i >= k) {
		return reverse(acc)
	} else {
		rev := xaSbGetVal(i, bmap)
		if (rev == nil) {
			return xaAirLptCollect(loads, bmap, alWrap((i + 1)), k, acc)
		} else {
			return xaAirLptCollect(
				loads,
				bmap,
				alWrap((i + 1)),
				k,
				alCons(alCons(alVecRef(loads, i), reverse(rev)), acc),
			)
		}
	}
}

// Strip total-load keys from sorted LPT buckets to produce the final chunk list (heaviest chunk first).
func xaAirLptStripLoads(wbuckets any, acc any) any {
	if (wbuckets == nil) {
		return reverse(acc)
	} else {
		return xaAirLptStripLoads(alTail(wbuckets), alCons(alTail(alHead(wbuckets)), acc))
	}
}

// Partition weighted items into up to `nchunks` deterministic LPT buckets ordered heaviest-first for `pmap-vec`.
func xaAirLptPartition(witems any, nchunks any) any {
	if (witems == nil) {
		return nil
	} else {
		n := xaListLen(witems)
		k := func() any { if (n < nchunks) { return n }; return nchunks }()
		sorted := xaAirWsortDesc(witems)
		res := xaAirLptAssign(sorted, i64VecMake(k, 0), map[any]any{}, k)
		rawB := xaAirLptCollect(alHead(res), alTail(res), 0, k, nil)
		return xaAirLptStripLoads(xaAirWsortDesc(rawB), nil)
	}
}

// Choose deterministic user chunk count fitting per-chunk allocations inside the 16 MiB worker nursery.
func xaAirChooseNchunks(n any, unifiedJitP any) any {
	if (n >= 256) {
		return 16
	} else if (n >= 48) {
		if alTruthy(unifiedJitP) {
			return 11
		} else {
			return 12
		}
	} else if alTruthy(unifiedJitP) {
		return 7
	} else {
		return 8
	}
}

// Lower a list of scanned definitions to AIR-H, using LPT-balanced parallel chunks only when `>= 160` defs justify CFG marshaling.
func xaAirM4bLowerDefsPar(defs any, sigs any, topFn any, pureClo any) any {
	n := xaListLen(defs)
	if (n >= 160) {
		k := 16
		chunks := xaAirLptPartition(xaAirWeightDefsLoop(defs, nil), k)
		tasks := xaAirMkLowerTasks(chunks, 0, sigs, topFn, pureClo, nil)
		return xaAirMergeLowerChunks(pmapVec(xaAirParLowerChunk, tasks), 0, nil, nil)
	} else {
		r := xaAirParLowerChunk([]any{0, defs, sigs, topFn, pureClo})
		if alTruthy(xaAirErrP(r)) {
			panic(alTail(r))
		} else {
			return alTail(r)
		}
	}
}

// Pack LPT def chunks into a vector of `xa-air-par-lower-chunk` tasks with disjoint data-label base IDs.
func xaAirMkLowerTasks(chunks any, idx any, sigs any, topFn any, pureClo any, acc any) any {
	if (chunks == nil) {
		return xaAirListToVec(reverse(acc))
	} else {
		return xaAirMkLowerTasks(
			alTail(chunks),
			alWrap((idx + 1)),
			sigs,
			topFn,
			pureClo,
			alCons([]any{(alWrap((idx + 1)) * 1000000), alHead(chunks), sigs, topFn, pureClo}, acc),
		)
	}
}

// Prove a private definition has no remaining direct call, tail call, or closure reference.
func xaAirM4bInlineLiveName(op any, args any, candidates any, live any) any {
	if (alTruthy(xaAirVCallOpP(op)) || alEqual(op, "h.clo.new")) {
		name := xaAirVCalleeName(args)
		if alHas(candidates, name) {
			return alPut(live, name, true)
		} else {
			return live
		}
	} else {
		return live
	}
}

// Accumulate candidate references in one lowered instruction vector.
func xaAirM4bInlineLiveInsts(ins any, i any, n any, candidates any, live any) any {
	if (i >= n) {
		return live
	} else {
		in := alAt(ins, i)
		return xaAirM4bInlineLiveInsts(
			ins,
			alWrap((i + 1)),
			n,
			candidates,
			xaAirM4bInlineLiveName(xaAirInstOp(in), xaAirInstArgs(in), candidates, live),
		)
	}
}

// Include terminators so a surviving tail call keeps its target and closure metadata.
func xaAirM4bInlineLiveBlocks(blocks any, i any, n any, candidates any, live any) any {
	if (i >= n) {
		return live
	} else {
		b := alAt(blocks, i)
		ins := xaAirBlkInsts(b)
		term := xaAirBlkTerm(b)
		next := xaAirM4bInlineLiveName(xaAirTermOp(term), xaAirTermArgs(term), candidates, live)
		return xaAirM4bInlineLiveBlocks(
			blocks,
			alWrap((i + 1)),
			n,
			candidates,
			xaAirM4bInlineLiveInsts(ins, 0, alLen(ins), candidates, next),
		)
	}
}

// Scan all rewritten functions, including top-level and lifted closures, before filtering any definitions.
func xaAirM4bInlineLiveFns(fns any, candidates any, live any) any {
	if (fns == nil) {
		return live
	} else {
		blocks := xaAirFnBlocks(alHead(fns))
		return xaAirM4bInlineLiveFns(
			alTail(fns),
			candidates,
			xaAirM4bInlineLiveBlocks(blocks, 0, alLen(blocks), candidates, live),
		)
	}
}

// Keep emitted code in order; retain runtime hooks even when they have no source-level callers.
func xaAirM4bInlineShakeFns(fns any, candidates any, live any, dead any, kept any) any {
	if (fns == nil) {
		return alCons(reverse(kept), dead)
	} else {
		fn := alHead(fns)
		name := xaAirFnName(fn)
		if (alHas(candidates, name) &&
			(!(alHas(live, name))) &&
			(!alTruthy(xaFpStdHookP(name))) &&
			(!alTruthy(xaAirRtJitFnNameP(name)))) {
			return xaAirM4bInlineShakeFns(alTail(fns), candidates, live, alPut(dead, name, true), kept)
		} else {
			return xaAirM4bInlineShakeFns(alTail(fns), candidates, live, dead, alCons(fn, kept))
		}
	}
}

// Drop closure and backtrace data for the private definitions removed from codegen.
func xaAirM4bInlineKeepOrd(names any, dead any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		return xaAirM4bInlineKeepOrd(
			alTail(names),
			dead,
			func() any { if alHas(dead, alHead(names)) { return acc }; return alCons(alHead(names), acc) }(),
		)
	}
}

// Keep just the codegen flags and literal IDs that M4b fused workers consume; the parent retains analysis state.
func xaAirM4bWorkerCmod(mod any, prof any) any {
	return makeXaCmod(
		nil,
		nil,
		xaCmodXcmid(mod),
		func() any { if alTruthy(prof) { return xaCmodXcmfuns(mod) }; return nil }(),
		nil,
		nil,
		nil,
		nil,
		nil,
		xaCmodXcmsyms(mod),
		nil,
		xaCmodXcmstrs(mod),
		nil,
		xaCmodXcmbigs(mod),
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
		nil,
		xaCmodXcmprof(mod),
		xaCmodXcmobjpfx(mod),
		xaCmodXcmpure(mod),
		xaCmodO2P(mod),
		xaCmodXcmqlbls(mod),
		xaCmodXcmdbg(mod),
	)
}

// Fused M4b parallel worker: lowers a slice of defs to AIR, specializes known local closures when inline-p is set,
// registers lifted lambdas, and compiles each function into a packed x86-64 chunk.
func xaAirM4bParFusedChunk(task any) any {
	k := nth(0, task)
	baseId := nth(1, task)
	baseDid := nth(2, task)
	chunkDefs := nth(3, task)
	cmodp := nth(4, task)
	fnSigs := nth(5, task)
	fnLblMap0 := nth(6, task)
	topFn := nth(7, task)
	wopts := nth(8, task)
	initJitP := nth(0, wopts)
	prof := nth(1, wopts)
	inlineP := nth(2, wopts)
	pureClo := nth(3, wopts)
	st0 := xaAirLMkSt(fnSigs, map[any]any{}, nil, baseDid)
	st0a := xaAirLStSetOpts(st0, pureClo, nil, nil, topFn)
	lr := xaAirLLowerDefsLoop(chunkDefs, st0a, nil)
	if alTruthy(xaAirErrP(lr)) {
		panic(alTail(lr))
	} else {
		hfuncs := alHead(alTail(lr))
		chunkData := alTail(alTail(lr))
		dataMap := xaAirBuildDataMapLoop(chunkData, map[any]any{})
		dataKinds := xaAirH2lBuildDataKinds(chunkData, map[any]any{})
		hfuncs1 := func() any { if alTruthy(inlineP) { return xaAirOptHKnownCloLocal(hfuncs) }; return hfuncs }()
		objpfx := xaCat3("_c", alStr(k), "_")
		fnLblMap := xaAirRegLiftedLamsPfxLoop(hfuncs1, fnLblMap0, objpfx, 0)
		m0a := xaCmodUpd(
			cmodp,
			_code,
			nil,
			_cold,
			nil,
			_id,
			baseId,
			_lams,
			nil,
			_symord,
			nil,
			_strord,
			nil,
			_bigord,
			nil,
			_quos,
			nil,
			_data,
			nil,
		)
		m0 := xaCmodUpd(
			m0a,
			_data,
			xaAirEmitLamClosLoop(hfuncs1, fnLblMap, topFn, fnLblMap0, xaCmodXcmdata(m0a)),
		)
		bcloTbl := func() any { if alTruthy(initJitP) { return map[any]any{} }; return xaAirRtBcloTable() }()
		target := xaAirRaTargetX64()
		pctx := func() any { if (prof == nil) { return nil }; return alCons(xaCmodXcmfuns(m0), topFn) }()
		res := xaAirM4bParFusedChunkLoop(
			hfuncs1,
			dataKinds,
			fnLblMap,
			dataMap,
			bcloTbl,
			m0,
			xaStreamNew(0, nil),
			nil,
			target,
			initJitP,
			map[any]any{},
			nil,
			map[any]any{},
			nil,
			pctx,
		)
		mf := nth(0, res)
		csst := nth(1, res)
		sdefs := nth(2, res)
		jit0 := nth(3, res)
		bseen0 := nth(4, res)
		bacc0 := nth(5, res)
		rtRefs := nth(6, res)
		b1 := func() any { if alTruthy(jit0) { return alCons(bseen0, bacc0) }; return xaAirRtScanSexpBclos(chunkData, bcloTbl, bseen0, bacc0) }()
		b2 := func() any { if alTruthy(jit0) { return b1 }; return xaAirRtScanSexpBclos(xaCmodXcmdata(mf), bcloTbl, alHead(b1), alTail(b1)) }()
		b3 := func() any { if alTruthy(jit0) { return b2 }; return xaAirRtScanSexpBclos(xaCmodXcmquos(mf), bcloTbl, alHead(b2), alTail(b2)) }()
		bclos := func() any { if alTruthy(jit0) { return nil }; return reverse(alTail(b3)) }()
		jitF := alOr(jit0, func() any { return xaAirM4bAnyFullRuntimeRefP(bclos) })
		cpos0 := alHead(csst)
		cpad := xaAlign16Pad(cpos0)
		cpos := alWrap((cpos0 + cpad))
		cacc := xaPushNops(cpad, nth(2, csst))
		packed := xaParPackCacc(cacc, 0, nil, nil)
		pchunk := []any{
			cpos,
			nth(0, packed),
			nth(1, packed),
			nth(2, packed),
			sdefs,
			xaCmodXcmcold(mf),
			xaCmodXcmsymord(mf),
			xaCmodXcmstrord(mf),
			xaCmodXcmbigord(mf),
			xaCmodXcmquos(mf),
			xaCmodXcmdata(mf),
		}
		return []any{pchunk, jitF, bclos, func() any { if alTruthy(jitF) { return nil }; return rtRefs }()}
	}
}

// Unpack parallel fused M4b worker results into chunks while merging JIT flags, quoted-data flags, and deduplicated refs.
func xaAirM4bUnpackFusedLoop(rawVec any, idx any, n any, chunksRev any, jitP any, bseen any, bacc any, rseen any, racc any, hasQuosP any) any {
	if (idx >= n) {
		return []any{xaAirListToVec(reverse(chunksRev)), jitP, reverse(bacc), racc, hasQuosP}
	} else {
		it := alAt(rawVec, idx)
		pch := nth(0, it)
		cjit := nth(1, it)
		cbclos := nth(2, it)
		crefs := nth(3, it)
		njit := alOr(jitP, func() any { return cjit })
		nhq := alOr(hasQuosP, func() any { return (!(nth(9, pch) == nil)) })
		br := func() any { if alTruthy(njit) { return alCons(bseen, bacc) }; return xaAirM4bDedupRefsLoop(cbclos, bseen, bacc) }()
		rr := func() any { if alTruthy(njit) { return alCons(rseen, racc) }; return xaAirM4bDedupRefsLoop(crefs, rseen, racc) }()
		return xaAirM4bUnpackFusedLoop(
			rawVec,
			alWrap((idx + 1)),
			n,
			alCons(pch, chunksRev),
			njit,
			alHead(br),
			alTail(br),
			alHead(rr),
			alTail(rr),
			nhq,
		)
	}
}

// Select the raw (unlowered) portable runtime for an air-m4b x86-64 compile: (data rforms sigs lbl-map), the full
// runtime when the program can JIT (using single-pass fast loading when templates exist), else shaken routines plus kept-name set.
func xaAirM4bSelectRtRaw(uRefs any, cmod0b any, usesJitP any, bcloRefs0 any, hasQuosP any, bcloTbl any) any {
	return xaAirM4bSelectRtRawIndexed(uRefs, cmod0b, usesJitP, bcloRefs0, hasQuosP, bcloTbl, nil)
}

// Use dependency prefixes from the same index used by the linker, falling back to the raw graph for missing records.
// With a complete index (every shard has its link line and every reached routine a record) a non-sandbox compile
// selects, orders and filters the runtime from the tables alone (`xa-air-m4b-select-rt-tmpl`).
func xaAirM4bSelectRtRawIndexed(uRefs any, cmod0b any, usesJitP any, bcloRefs0 any, hasQuosP any, bcloTbl any, index any) any {
	return xaAirM4bSelectRtRawPrep(
		uRefs,
		cmod0b,
		usesJitP,
		bcloRefs0,
		hasQuosP,
		bcloTbl,
		index,
		nil,
		(!alTruthy(xaCmodO2P(cmod0b))),
	)
}

// Select the runtime using the fused wave's preparation `prep` when available.
func xaAirM4bSelectRtRawPrep(uRefs any, cmod0b any, usesJitP any, bcloRefs0 any, hasQuosP any, bcloTbl any, index any, prep any, compactP any) any {
	if alTruthy(usesJitP) {
		if alTruthy(xaAirM4bTmplHaveP()) {
			return xaCompRtFullFast()
		} else {
			return xaAirRtFullRawAndLblMap()
		}
	} else {
		linkMode := func() any { if alTruthy(compactP) { return alSym("compact") }; return true }()
		er0 := xaAirM4bExtraRootsOpts(cmod0b, bcloRefs0, bcloTbl, nil)
		extraRoots := func() any { if alTruthy(hasQuosP) { return alCons("rt_b_cons", alCons("rt_b_map_from_pairs", alCons("rt_b_f64", alCons("rt_cstr_to_num", er0)))) }; return er0 }()
		roots := func() any { if alTruthy(xaAirM4bMainExportP(cmod0b)) { return extraRoots }; return xaAirM4bUnbackedJitRoots(uRefs, bcloRefs0, extraRoots, compactP) }()
		fast := func() any { if ((index == nil) || alTruthy(xaCmodSandboxP(cmod0b))) { return nil }; return xaAirM4bSelectRtTmpl(index, uRefs, roots, bcloTbl, prep, compactP) }()
		if (!(fast == nil)) {
			return fast
		} else {
			r1 := xaAirRtShakenRawFromRefsOpts("x86-64", uRefs, roots, linkMode, index)
			nm1 := xaAirRtRformNamesMap(nth(1, r1), map[any]any{})
			if (alTruthy(xaSbHasP("rt_b_xa_jit_sandbox_isolated", nm1)) &&
				(!(alTruthy(xaSbHasP("rt_sandbox_worker_main", nm1))))) {
				r2 := xaAirRtShakenRawFromRefsOpts(
					"x86-64",
					uRefs,
					alCons("rt_sandbox_worker_main", roots),
					linkMode,
					index,
				)
				return xaAppendFast(r2, []any{xaAirRtRformNamesMap(nth(1, r2), map[any]any{})})
			} else {
				return xaAppendFast(r1, []any{nm1})
			}
		}
	}
}

// Template-only runtime selection for a static x86-64 compile: walk the dependency prefixes, order the reached routines
// by the shards' link lines and keep only the portable data they reference, never loading the raw routine forms (their
// lazily fixed quote images, merge and per-routine maps cost the critical path milliseconds and megabytes). Returns
// (data routine-names nil nil visited), the shape of `xa-air-m4b-select-rt-raw-indexed` with names in place of forms
// and the visited set (a superset that agrees on every routine name) as the kept-name set, or nil when a shard lacks
// its link line, a reached routine lacks a record, or the template workers would not link the whole runtime. With the
// wave's preparation `prep` the walk starts from its closed set, the data records come pre-parsed and a sixth element
// holds (per-record-closure-lists) for the closure merge.
func xaAirM4bSelectRtTmpl(index any, uRefs any, roots any, bcloTbl any, prep any, compactP any) any {
	li := xaAirM4bTmplStandaloneLinkInfo(index, compactP)
	if (li == nil) {
		return nil
	} else {
		rnames := alHead(li)
		recs := nth(2, li)
		wl0 := xaAirM4bTmplErrRoots(rnames, xaRevPrepend(xaAirRtShakeCoreRoots(), xaRevPrepend(roots, uRefs)))
		v0 := xaAirM4bTmplReach(
			wl0,
			func() any { if ((prep == nil) || (alAt(prep, 4) == nil) || (!(alEq(compactP, alAt(prep, 7))))) { return map[any]any{} }; return alAt(prep, 4) }(),
			recs,
			alHead(alTail(li)),
			bcloTbl,
			index,
		)
		v1 := func() any {
			if ((!(v0 == nil)) &&
				alTruthy(xaSbHasP("rt_b_xa_jit_sandbox_isolated", v0)) &&
				(!(alTruthy(xaSbHasP("rt_sandbox_worker_main", v0))))) {
				return xaAirM4bTmplReach([]any{"rt_sandbox_worker_main"}, v0, recs, alHead(alTail(li)), bcloTbl, index)
			} else {
				return v0
			}
		}()
		kept := func() any { if (v1 == nil) { return nil }; return xaAirM4bTmplKept(rnames, v1, recs, nil) }()
		if (xaListLen(kept) < 48) {
			return nil
		} else if (prep == nil) {
			pal := xaAirRtPalData()
			return []any{
				xaAirRtLiveDataForms(xaAirRtFullDataFormsPal(pal), xaAirM4bStaticPalLabels(pal), v1, nil),
				kept,
				nil,
				nil,
				v1,
			}
		} else {
			live := xaAirRtLiveDataItems(alAt(prep, 1), v1, nil, nil)
			return []any{alHead(live), kept, nil, nil, v1, []any{alTail(live)}}
		}
	}
}

// M4b Stage 2 from pre-scanned user runtime refs: shake (or keep whole for JIT hosts) and lower-compile the runtime,
// stream trampolines + compat/stubs from offset 176 (or 272 when `jit-note-p` reserves the AIR JIT ELF note), and
// collect `rt_jit_symtab` entries; returns (cmod sst bclo-refs jit-syms).
func xaAirM4bStage2RtFromRefs(uRefs any, cmod0b any, usesJitP any, bcloRefs0 any, hasQuosP any, jitNoteP any, compactP any) any {
	return xaAirM4bStage2RtPrep(uRefs, cmod0b, usesJitP, bcloRefs0, hasQuosP, jitNoteP, nil, compactP)
}

// Link the selected runtime, reusing the fused wave's prepared index, trampolines, roots and data when available.
// A JIT ELF note moves the code offset, so its link must rebuild the trampoline stream.
func xaAirM4bStage2RtPrep(uRefs any, cmod0b any, usesJitP any, bcloRefs0 any, hasQuosP any, jitNoteP any, prep any, compactP any) any {
	bcloTbl := xaAirRtBcloTable()
	index := func() any { if (prep == nil) { return xaCompTmplIndex(xaAirM4bTmplTexts()) }; return alAt(prep, 5) }()
	raw := xaAirM4bSelectRtRawPrep(
		uRefs,
		cmod0b,
		usesJitP,
		bcloRefs0,
		hasQuosP,
		bcloTbl,
		index,
		prep,
		compactP,
	)
	rtData := nth(0, raw)
	rtRforms := nth(1, raw)
	rtFnLblMap := nth(3, raw)
	cliMainP := alAnd((!alTruthy(usesJitP)), func() any { return xaAirM4bMainExportP(cmod0b) })
	sst1a := func() any {
		if ((!(prep == nil)) && (!alTruthy(jitNoteP)) && alEqual(cliMainP, alAt(prep, 6))) {
			return alAt(prep, 0)
		} else {
			return xaStreamAddIr(
				xaAirM4bTrampolineIrOpts(cliMainP),
				4194304,
				xaStreamNew(
					func() any { if alTruthy(jitNoteP) { return xaElfAirJitCodeOff() }; return 176 }(),
					nil,
				),
			)
		}
	}()
	sst1 := func() any {
		if alTruthy(usesJitP) {
			return xaStreamAddIr(xaAirM4bJitCompatIr(), 4194304, sst1a)
		} else {
			stubs := xaAirM4bNonjitStubsIr(nth(4, raw))
			if (stubs == nil) {
				return sst1a
			} else {
				return xaStreamAddIr(stubs, 4194304, sst1a)
			}
		}
	}()
	rpr := xaAirParLowerCompileRt(
		rtRforms,
		"x86-64",
		nth(2, raw),
		func() any { if alTruthy(usesJitP) { return nil }; return bcloTbl }(),
		rtData,
		rtFnLblMap,
		nil,
		cmod0b,
		sst1,
		index,
	)
	cmod0d := nth(0, rpr)
	sst2 := nth(1, rpr)
	bcloRefs := func() any {
		if alTruthy(usesJitP) {
			return mapKeys(bcloTbl)
		} else if pairp(nth(5, raw)) {
			return xaAirM4bMergeBclos(bcloRefs0, xaAirRtBcloRefsFromLists(nth(2, rpr), alHead(nth(5, raw))))
		} else {
			return xaAirM4bMergeBclos(bcloRefs0, xaAirRtBcloRefsFromFnLists(nth(2, rpr), rtData, nil, bcloTbl))
		}
	}()
	jitSyms := func() any {
		if alTruthy(usesJitP) {
			rtData0 := xaAirM4bRtDataOpts(bcloRefs, nil)
			defLbls := xaAirM4bCollectDataLbls(rtData0, xaLblPut("xa_bss_base", true, nth(1, sst2)))
			return xaAirRtFilterDefinedSyms(xaAirRtJitSymsFrom(rtFnLblMap), defLbls, nil)
		} else {
			return nil
		}
	}()
	return []any{cmod0d, sst2, bcloRefs, jitSyms}
}

// Parallel worker lowering one slice of user defs to AIR-H and running H-opt -> H2L -> L-opt for M4b Stage 1.
func xaAirM4bParVhlChunk(task any) any {
	baseDid := nth(0, task)
	chunkDefs := nth(1, task)
	fnSigs := nth(2, task)
	topFn := nth(3, task)
	pureClo := nth(4, task)
	st0 := xaAirLMkSt(fnSigs, map[any]any{}, nil, baseDid)
	st0a := xaAirLStSetOpts(st0, pureClo, nil, nil, topFn)
	lr := xaAirLLowerDefsLoop(chunkDefs, st0a, nil)
	if alTruthy(xaAirErrP(lr)) {
		return lr
	} else {
		hfuncs := alHead(alTail(lr))
		chunkData := alTail(alTail(lr))
		dataKinds := xaAirH2lBuildDataKinds(chunkData, map[any]any{})
		lfuncs := xaAirParVhlList(hfuncs, dataKinds, nil, nil)
		return xaAirOk(alCons(lfuncs, chunkData))
	}
}

// M4b Stage 1: prepare user module, lower & optimize user functions to AIR-L (parallel when large), and detect JIT/bclo usage.
// !caps: (!jit !io !try)
func xaAirM4bStage1User(forms any, capsStr any, shk any, pure any, o2 any) any {
	return xaAirM4bStage1UserMt(forms, capsStr, shk, pure, o2, nil)
}

// `xa-air-m4b-stage1-user` for a multi-target object build (`mt-opts` from xa-mt-opts-mk; nil = stock ELF64).
// !caps: (!jit !io !try)
func xaAirM4bStage1UserMt(forms any, capsStr any, shk any, pure any, o2 any, mtOpts any) any {
	cmod0 := func() any {
		if (mtOpts == nil) {
			return xaAirPrepCmodOpts(forms, capsStr, shk, nil, pure, o2, nil, nil, true)
		} else {
			return xaAirPrepCmodCore(
				forms,
				capsStr,
				shk,
				nil,
				pure,
				o2,
				nil,
				nil,
				true,
				xaAirCliTcMode(),
				nil,
				nil,
				mtOpts,
			)
		}
	}()
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0)
	nF0 := alWrap((xaListLen(xaCmodXcmfunord(cmod0)) + xaListLen(xaCmodXcmtops(cmod0))))
	fnLblMap0 := xaAirBuildFnLblMap(cmod0, topFn)
	sb := xaCmodSandboxP(cmod0)
	verifyP := alOr(sb, func() any { return (!(xaCmodCaps(cmod0) == nil)) })
	parP := ((sb == nil) && (verifyP == nil) && (nF0 >= 160))
	resPr := func() any {
		if alTruthy(parP) {
			sr := xaAirLScanCmod(cmod0, topFn, nil)
			if alTruthy(xaAirErrP(sr)) {
				panic(alTail(sr))
			} else {
				fnSigs := nth(0, alTail(sr))
				defs := nth(1, alTail(sr))
				pureClo := xaAirLCmodPureCloP(cmod0, true)
				nDefs := xaListLen(defs)
				nworkers := 8
				qd := alDiv(nDefs, nworkers)
				rd := alMod(nDefs, nworkers)
				tasks := xaAirSplitChunksLoop(
					defs,
					0,
					nworkers,
					qd,
					rd,
					0,
					1000000,
					fnSigs,
					topFn,
					pureClo,
					nil,
					nil,
					nil,
				)
				resVec := pmapVec(xaAirM4bParVhlChunk, tasks)
				mpr := xaAirMergeLowerChunks(resVec, 0, nil, nil)
				lfuncs := alHead(mpr)
				modData := alTail(mpr)
				fnLblMap := xaAirRegLiftedLamsLoop(lfuncs, fnLblMap0, 0)
				cmod0b := xaAirEmitLamClos(lfuncs, fnLblMap, topFn, cmod0)
				dataMap := xaAirBuildDataMapLoop(modData, map[any]any{})
				lmod := xaAirMkMod("module", modData, lfuncs, []any{"target-independent"})
				return []any{fnLblMap, cmod0b, dataMap, lmod}
			}
		} else {
			lr := xaAirLLowerModCmodOpts(cmod0, topFn, []any{"module", true, nil})
			hmod := func() any { if alTruthy(xaAirErrP(lr)) { return func() any { panic(alTail(lr)) }() }; return alTail(lr) }()
			hfuncs0 := xaAirModFuncs(hmod)
			modData := xaAirModData(hmod)
			fnLblMap := xaAirRegLiftedLamsLoop(hfuncs0, fnLblMap0, 0)
			cmod0b := xaAirEmitLamClos(hfuncs0, fnLblMap, topFn, cmod0)
			dataMap := xaAirBuildDataMapLoop(modData, map[any]any{})
			lmod := xaAirOptCompileHmod(nil, hmod)
			return []any{fnLblMap, cmod0b, dataMap, lmod}
		}
	}()
	fnLblMap := nth(0, resPr)
	cmod0b := nth(1, resPr)
	dataMap := nth(2, resPr)
	lmod := nth(3, resPr)
	bcloRefs0 := xaAirRtCollectBcloRefs(lmod, cmod0b)
	usesJitP := xaAirM4bModUsesJitP(lmod, bcloRefs0)
	return []any{topFn, fnLblMap, cmod0b, dataMap, lmod, usesJitP, bcloRefs0}
}

// M4b Stage 2 (`jit-note-p` reserves the AIR JIT ELF note): select full or shaken AIR runtime, emit trampolines +
// compat/stubs, compile RT functions, and collect `rt_jit_symtab`.
func xaAirM4bStage2RtOpts(lmod any, cmod0b any, usesJitP any, bcloRefs0 any, jitNoteP any) any {
	uRefs := func() any { if (alTruthy(usesJitP) || (lmod == nil)) { return nil }; return xaAirRtShakeScanModFns(xaAirModFuncs(lmod), nil) }()
	return xaAirM4bStage2RtFromRefs(
		uRefs,
		cmod0b,
		usesJitP,
		bcloRefs0,
		nil,
		jitNoteP,
		(!alTruthy(xaCmodO2P(cmod0b))),
	)
}

// True iff an M4b x86-64 binary is a JIT-capable compiler host (it links the JIT runtime and exports `xa-jit-compile`),
// so it carries the `M4B_X64_JIT_V01` ELF note that `alien --jit-aln` requires.
// Get the named export's membership without rebuilding the full ordered exports list.
func xaAirM4bJitNoteP(usesJitP any, cmod any) any {
	return alAnd(
		usesJitP,
		func() any {
			return alAnd(
				xaSbHasP("xa-jit-compile", xaCmodXcmfuns(cmod)),
				func() any {
					return alAnd(
						xaStrInListP("xa-jit-compile", xaCmodXcmfunord(cmod)),
						func() any {
							return func() any {
								exports := xaCmodXcmexports(cmod)
								if (exports == nil) {
									return (xaSbGetVal("xa-jit-compile", xaCmodXcmlocals(cmod)) == nil)
								} else {
									return xaStrInListP("xa-jit-compile", exports)
								}
							}()
						},
					)
				},
			)
		},
	)
}

// M4b Stage 3: compile user AIR-L functions in parallel and append `xa_init_program`.
func xaAirM4bStage3Compile(lfuncs any, fnLblMap any, dataMap any, cmod0d any, topFn any, sst2 any) any {
	fSp := xaAirSplitTopFn(lfuncs, topFn, xaCmodXcmfuns(cmod0d), nil, nil)
	fpr := xaAirParCompileFns(alHead(fSp), nil, fnLblMap, dataMap, cmod0d, nil, sst2)
	cmod1 := xaCmodUpd(alHead(fpr), _code, nil)
	sst3 := alTail(fpr)
	tpr := xaAirCompileTopIrs(alTail(fSp), fnLblMap, dataMap, cmod1, nil, nil)
	ipr := xaAirM4bCompileInitProgram(alHead(tpr), topFn, sst3)
	modf := alHead(ipr)
	sstf := xaAirStreamIrs(alTail(tpr), alTail(ipr))
	return alCons(modf, sstf)
}

// Compile forms into a full-featured M4b x86-64 ELF64 binary backed completely by the AIR-compiled runtime, honoring
// `--profile` (per-function fids; the sequential path also disables inlining), `--check-contracts`, and `--trace`.
// It first tries the overlapped pipeline (`xa-air-m4b-overlap-elf`). If that raises anything, the canonical sequential
// pipeline runs instead, outside the trap, so every error (and which error wins) is exactly the canonical one.
// !caps: (!jit !io !try)
func xaCompileAirM4bElfFullProf(forms any, capsStr any, shk any, prof any, pure any, o2 any, contracts any, traceFn any) any {
	hd := xaAirPrepCmodHead(
		forms,
		capsStr,
		shk,
		prof,
		pure,
		o2,
		contracts,
		traceFn,
		true,
		xaAirCliTcMode(),
		nil,
		nil,
		nil,
	)
	mod1c := alAt(hd, 0)
	mres0 := alAt(hd, 1)
	r := xaTry(
		func() any {
			return xaAirM4bOverlapElf(mod1c, mres0, o2, prof)
		},
	)
	if alEqual(alAt(r, 0), alSym("ok")) {
		return alAt(r, 1)
	} else {
		return xaCompileAirM4bCmodElf(xaAirPrepCmodCanonTail(mod1c, mres0, o2), prof)
	}
}

// Overlapped back half of `xa-compile-air-m4b-elf-full-prof`: the pure validating type check (the `-O2` declared-type
// precheck when it applies, else the final pass's generic checker) is deferred into the parallel codegen wave as one
// more task. Every path runs a pending check before returning, and deferring changes no module, so a returned ELF is
// byte-identical to the canonical one; on any raise the caller falls back to the canonical pipeline.
// !caps: (!jit !try)
func xaAirM4bOverlapElf(mod1c any, mres0 any, o2 any, prof any) any {
	chk0 := func() any { if (alTruthy(o2) && alTruthy(xaO2PrecheckAppliesP(mod1c))) { return []any{alSym("o2pre"), mod1c, mres0} }; return nil }()
	tl := xaAirPrepCmodTail(mod1c, mres0, o2, (!(chk0 == nil)), (chk0 == nil))
	chk := func() any { if (chk0 == nil) { return alTail(tl) }; return chk0 }()
	return xaCompileAirM4bCmodElfChk(alHead(tl), prof, chk)
}

// Test whether a lowercased symbol name is one of the four JIT/sandbox builtins requiring the full runtime.
func xaAirM4bJitBiNameP(nm any) any {
	return (alEqual(nm, "xa-jit-call") ||
		alEqual(nm, "xa-jit-sandbox") ||
		alEqual(nm, "xa-jit-sandbox-stats") ||
		alEqual(nm, "xa-jit-sandbox-isolated"))
}

// Check whether any symbol inside an S-expression binder/pattern tree matches a JIT builtin name.
func xaAirM4bSexpHasJitBiP(stk any) any {
	if (stk == nil) {
		return nil
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if symbolp(x) {
			if alTruthy(xaAirM4bJitBiNameP(alStr(x))) {
				return true
			} else {
				return xaAirM4bSexpHasJitBiP(rem)
			}
		} else if pairp(x) {
			return xaAirM4bSexpHasJitBiP(alCons(alHead(x), alCons(alTail(x), rem)))
		} else {
			return xaAirM4bSexpHasJitBiP(rem)
		}
	}
}

// Push each element of a proper or dotted expression list onto the scan worklist `stk`.
func xaAirM4bPushElems(xs any, stk any) any {
	if pairp(xs) {
		return xaAirM4bPushElems(alTail(xs), alCons(alHead(xs), stk))
	} else {
		return stk
	}
}

// Check whether any binder LHS in a `let`/`let*`/`par-let` binding list shadows a JIT builtin name, pushing RHS expressions onto `stk`.
func xaAirM4bScanLetBnds(bnds any, stk any) any {
	if (pairp(bnds) == nil) {
		return alCons(nil, stk)
	} else if pairp(alHead(bnds)) {
		b := alHead(bnds)
		if alTruthy(xaAirM4bSexpHasJitBiP([]any{alHead(b)})) {
			return alCons(true, nil)
		} else {
			return xaAirM4bScanLetBnds(alTail(bnds), xaAirM4bPushElems(alTail(b), stk))
		}
	} else {
		return xaAirM4bScanLetBnds(alTail(bnds), stk)
	}
}

// Check whether any `match` arm pattern shadows a JIT builtin name, pushing arm body expressions onto `stk`.
func xaAirM4bScanMatchArms(arms any, stk any) any {
	if (pairp(arms) == nil) {
		return alCons(nil, stk)
	} else if pairp(alHead(arms)) {
		arm := alHead(arms)
		if alTruthy(xaAirM4bSexpHasJitBiP([]any{alHead(arm)})) {
			return alCons(true, nil)
		} else {
			return xaAirM4bScanMatchArms(alTail(arms), xaAirM4bPushElems(alTail(arm), stk))
		}
	} else {
		return xaAirM4bScanMatchArms(alTail(arms), stk)
	}
}

// Push test and body expressions of every `cond` clause onto `stk` without treating clauses as call forms.
func xaAirM4bPushCondCls(cls any, stk any) any {
	if (pairp(cls) == nil) {
		return stk
	} else if pairp(alHead(cls)) {
		return xaAirM4bPushCondCls(alTail(cls), xaAirM4bPushElems(alHead(cls), stk))
	} else {
		return xaAirM4bPushCondCls(alTail(cls), stk)
	}
}

// Push body expressions of every `case` clause onto `stk`, skipping quoted datum key heads.
func xaAirM4bPushCaseCls(cls any, stk any) any {
	if (pairp(cls) == nil) {
		return stk
	} else if pairp(alHead(cls)) {
		return xaAirM4bPushCaseCls(alTail(cls), xaAirM4bPushElems(alTail(alHead(cls)), stk))
	} else {
		return xaAirM4bPushCaseCls(alTail(cls), stk)
	}
}

// Scan an unquoted expression worklist for unshadowed `(xa-jit-call ...)` / `(xa-jit-sandbox* ...)` calls.
func xaAirM4bExprJitScan(stk any, found any) any {
	if (stk == nil) {
		return found
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if (!pairp(x)) {
			return xaAirM4bExprJitScan(rem, found)
		} else {
			hd := alHead(x)
			tl := alTail(x)
			if (!symbolp(hd)) {
				return xaAirM4bExprJitScan(alCons(hd, xaAirM4bPushElems(tl, rem)), found)
			} else if alEq(hd, alSym("quote")) {
				return xaAirM4bExprJitScan(rem, found)
			} else if ((alEq(hd, alSym("let")) || alEq(hd, alSym("let*")) || alEq(hd, alSym("par-let"))) && pairp(tl)) {
				br := xaAirM4bScanLetBnds(alHead(tl), xaAirM4bPushElems(alTail(tl), rem))
				if alTruthy(alHead(br)) {
					return nil
				} else {
					return xaAirM4bExprJitScan(alTail(br), found)
				}
			} else if ((alEq(hd, alSym("lambda")) || alEq(hd, alSym("mv-let")) || alEq(hd, alSym("bind"))) &&
				pairp(tl)) {
				if alTruthy(xaAirM4bSexpHasJitBiP([]any{alHead(tl)})) {
					return nil
				} else {
					return xaAirM4bExprJitScan(xaAirM4bPushElems(alTail(tl), rem), found)
				}
			} else if (alEq(hd, alSym("match")) && pairp(tl)) {
				mr := xaAirM4bScanMatchArms(alTail(tl), alCons(alHead(tl), rem))
				if alTruthy(alHead(mr)) {
					return nil
				} else {
					return xaAirM4bExprJitScan(alTail(mr), found)
				}
			} else if alEq(hd, alSym("cond")) {
				return xaAirM4bExprJitScan(xaAirM4bPushCondCls(tl, rem), found)
			} else if (alEq(hd, alSym("case")) && pairp(tl)) {
				return xaAirM4bExprJitScan(xaAirM4bPushCaseCls(alTail(tl), alCons(alHead(tl), rem)), found)
			} else {
				hn := alStr(hd)
				if alEqual(hn, "__xa_vec_lit") {
					return xaAirM4bExprJitScan(rem, found)
				} else if ((!(alEqual(hn, "xa-jit-call"))) && alTruthy(xaAirM4bJitBiNameP(hn))) {
					return xaAirM4bExprJitScan(xaAirM4bPushElems(tl, rem), true)
				} else {
					return xaAirM4bExprJitScan(xaAirM4bPushElems(tl, rem), found)
				}
			}
		}
	}
}

// Scan reachable module functions for any unshadowed call to a JIT builtin so full RT linking can overlap user codegen.
func xaAirM4bDefunsJitCallP(names any, funs any) any {
	if (names == nil) {
		return nil
	} else {
		frec := alTail(xaSbGet(alHead(names), funs))
		pnames := xaParamNamesList(nth(2, frec), nil)
		if ((!alTruthy(xaAirM4bSexpHasJitBiP(pnames))) && alTruthy(xaAirM4bExprJitScan(nth(3, frec), nil))) {
			return true
		} else {
			return xaAirM4bDefunsJitCallP(alTail(names), funs)
		}
	}
}

// Conservative zero-false-positive pre-JIT check on `cmod0`: true if a JIT host entrypoint is defined or an unshadowed JIT builtin call exists.
func xaAirM4bPreJitP(cmod0 any) any {
	funs0 := xaCmodXcmfuns(cmod0)
	if ((!(xaSbGet("xa-jit-compile", funs0) == nil)) ||
		(!(xaSbGet("xa-jit-compile-sandbox", funs0) == nil)) ||
		(!(xaSbGet("xa_jit_compile", funs0) == nil)) ||
		(!(xaSbGet("xa_jit_compile_sandbox", funs0) == nil))) {
		return true
	} else if ((!(xaSbGet("xa-jit-call", funs0) == nil)) ||
		(!(xaSbGet("xa-jit-sandbox", funs0) == nil)) ||
		(!(xaSbGet("xa-jit-sandbox-stats", funs0) == nil)) ||
		(!(xaSbGet("xa-jit-sandbox-isolated", funs0) == nil))) {
		return nil
	} else if alTruthy(xaAirM4bExprJitScan(xaCmodXcmtops(cmod0), nil)) {
		return true
	} else {
		return xaAirM4bDefunsJitCallP(xaCmodXcmfunord(cmod0), funs0)
	}
}

// Check whether an AIR operand list contains an `imm-sym` referencing any JIT/sandbox runtime routine or closure.
func xaAirM4bOpsJitP(ops any) any {
	if (ops == nil) {
		return nil
	} else {
		o := alHead(ops)
		if (pairp(o) &&
			alEq(alHead(o), alSym("imm-sym")) &&
			alTruthy(xaAirM4bFullRuntimeRefP(alStr(nth(1, o))))) {
			return true
		} else {
			return xaAirM4bOpsJitP(alTail(ops))
		}
	}
}

// Check whether any instruction in a block instruction vector references a JIT runtime symbol.
func xaAirM4bInstsJitP(insts any, i any, n any) any {
	if (i >= n) {
		return nil
	} else if alTruthy(xaAirM4bOpsJitP(xaAirInstArgs(alAt(insts, i)))) {
		return true
	} else {
		return xaAirM4bInstsJitP(insts, alWrap((i + 1)), n)
	}
}

// Check whether any block of a lowered AIR function references a JIT runtime symbol.
func xaAirM4bBlksJitP(blks any, i any, n any) any {
	if (i >= n) {
		return nil
	} else {
		b := alAt(blks, i)
		ins := xaAirBlkInsts(b)
		if (alTruthy(xaAirM4bInstsJitP(ins, 0, alLen(ins))) ||
			alTruthy(xaAirM4bOpsJitP(xaAirTermArgs(xaAirBlkTerm(b))))) {
			return true
		} else {
			return xaAirM4bBlksJitP(blks, alWrap((i + 1)), n)
		}
	}
}

// Exact JIT-requirement check over already-lowered AIR-H functions (exits on first JIT reference).
func xaAirM4bHfuncsJitP(fns any) any {
	if (fns == nil) {
		return nil
	} else {
		fn := alHead(fns)
		blks := xaAirFnBlocks(fn)
		if (alTruthy(xaAirRtJitFnNameP(xaAirFnName(fn))) ||
			alTruthy(xaAirM4bBlksJitP(blks, 0, alLen(blks)))) {
			return true
		} else {
			return xaAirM4bHfuncsJitP(alTail(fns))
		}
	}
}

// Parallel fused worker compiling a slice of already-lowered AIR-H functions (H-opt -> H2L -> L-opt -> BE -> stream).
func xaAirM4bParFusedHfuncChunk(task any) any {
	baseId := nth(0, task)
	chunkHfuncs := nth(1, task)
	cmodw := nth(2, task)
	dataKinds := nth(3, task)
	fnLblMap := nth(4, task)
	dataMap := nth(5, task)
	topFn := nth(6, task)
	wopts := nth(7, task)
	initJitP := nth(0, wopts)
	prof := nth(1, wopts)
	m0 := xaCmodUpd(
		cmodw,
		_code,
		nil,
		_cold,
		nil,
		_id,
		baseId,
		_lams,
		nil,
		_symord,
		nil,
		_strord,
		nil,
		_bigord,
		nil,
		_quos,
		nil,
		_data,
		nil,
	)
	bcloTbl := func() any { if alTruthy(initJitP) { return map[any]any{} }; return xaAirRtBcloTable() }()
	target := xaAirRaTargetX64()
	pctx := func() any { if (prof == nil) { return nil }; return alCons(xaCmodXcmfuns(m0), topFn) }()
	res := xaAirM4bParFusedChunkLoop(
		chunkHfuncs,
		dataKinds,
		fnLblMap,
		dataMap,
		bcloTbl,
		m0,
		xaStreamNew(0, nil),
		nil,
		target,
		initJitP,
		map[any]any{},
		nil,
		map[any]any{},
		nil,
		pctx,
	)
	mf := nth(0, res)
	csst := nth(1, res)
	sdefs := nth(2, res)
	jit0 := nth(3, res)
	bseen0 := nth(4, res)
	bacc0 := nth(5, res)
	rtRefs := nth(6, res)
	b2 := func() any { if alTruthy(jit0) { return alCons(bseen0, bacc0) }; return xaAirRtScanSexpBclos(xaCmodXcmdata(mf), bcloTbl, bseen0, bacc0) }()
	b3 := func() any { if alTruthy(jit0) { return b2 }; return xaAirRtScanSexpBclos(xaCmodXcmquos(mf), bcloTbl, alHead(b2), alTail(b2)) }()
	bclos := func() any { if alTruthy(jit0) { return nil }; return reverse(alTail(b3)) }()
	jitF := alOr(jit0, func() any { return xaAirM4bAnyFullRuntimeRefP(bclos) })
	cpos0 := alHead(csst)
	cpad := xaAlign16Pad(cpos0)
	cpos := alWrap((cpos0 + cpad))
	cacc := xaPushNops(cpad, nth(2, csst))
	packed := xaParPackCacc(cacc, 0, nil, nil)
	pchunk := []any{
		cpos,
		nth(0, packed),
		nth(1, packed),
		nth(2, packed),
		sdefs,
		xaCmodXcmcold(mf),
		xaCmodXcmsymord(mf),
		xaCmodXcmstrord(mf),
		xaCmodXcmbigord(mf),
		xaCmodXcmquos(mf),
		xaCmodXcmdata(mf),
	}
	return []any{pchunk, jitF, bclos, func() any { if alTruthy(jitF) { return nil }; return rtRefs }()}
}

// Single-worker full-JIT RT compiler running inside the unified `pmap-vec` wave: loads raw RT forms, pre-interns
// RT data, parses the template table, links all routines (with live fallback), packs bytes, and builds JIT sym candidates.
func xaCompRtParFullWorker(task any) any {
	baseId := nth(0, task)
	mod1b := nth(1, task)
	rtFast := xaCompRtFullFast()
	rtData := nth(0, rtFast)
	rtRforms := nth(1, rtFast)
	rtFnLblMap := nth(3, rtFast)
	m0a := xaCmodUpd(
		mod1b,
		_code,
		nil,
		_cold,
		nil,
		_id,
		baseId,
		_lams,
		nil,
		_symord,
		nil,
		_strord,
		nil,
		_bigord,
		nil,
		_quos,
		nil,
		_data,
		nil,
	)
	m0 := xaAirPreinternDataLoop(rtData, m0a)
	tmpl := xaCompTmplIndex(xaAirM4bTmplTexts())
	starts := xaCompRtTmplStarts(rtRforms, tmpl, m0, nil)
	res := func() any {
		if (!(starts == nil)) {
			return xaCompRtTmplChunkLoop(starts, xaCmodXcmid(m0), m0, 0, nil, nil, nil, nil, tmpl)
		} else {
			fullForms := xaAirRtFullMergedForms()
			sigs := xaAirRtScanModSigs(fullForms, xaAirRtDefaultSigs())
			fullLblMap := xaAirRtAddTrampLbls(xaAirRtHdrLblLoop(fullForms, map[any]any{}))
			rtDm := xaBeX64BuildDataMapLoop(rtData, map[any]any{})
			target := xaAirRaTargetX64()
			return xaAirParRtLowerCompileLoop(
				rtRforms,
				"x86-64",
				sigs,
				nil,
				fullLblMap,
				rtDm,
				m0,
				xaStreamNew(0, nil),
				nil,
				target,
				nil,
				tmpl,
			)
		}
	}()
	mf := nth(0, res)
	csst := nth(1, res)
	cpos0 := alHead(csst)
	cpad := xaAlign16Pad(cpos0)
	cpos := alWrap((cpos0 + cpad))
	cacc := xaPushNops(cpad, nth(2, csst))
	packed := xaParPackCacc(cacc, 0, nil, nil)
	return []any{
		cpos,
		nth(0, packed),
		nth(1, packed),
		nth(2, packed),
		nth(2, res),
		xaCmodXcmcold(mf),
		xaCmodXcmsymord(mf),
		xaCmodXcmstrord(mf),
		xaCmodXcmbigord(mf),
		xaCmodXcmquos(mf),
		xaCmodXcmdata(mf),
		xaAirRtJitSymsFrom(rtFnLblMap),
	}
}

// Unified single-wave worker dispatching user def chunks, user AIR-H chunks, the full RT worker, and a deferred
// frontend type check (`tychk`, see `xa-air-run-deferred-chk`) in one `pmap-vec`.
func xaAirM4bUnifiedWorker(task any) any {
	tag := alHead(task)
	if alEq(tag, alSym("tychk")) {
		return xaAirRunDeferredChk(alTail(task))
	} else if alEq(tag, alSym("rt-full")) {
		return xaCompRtParFullWorker(alTail(task))
	} else if alEq(tag, alSym("rt")) {
		return xaCompRtParTmplChunk(alTail(task))
	} else if alEq(tag, alSym("hfn")) {
		return alHead(xaAirM4bParFusedHfuncChunk(alTail(task)))
	} else {
		return alHead(xaAirM4bParFusedChunk(alTail(task)))
	}
}

// Pack LPT def chunks into a list of `xa-air-m4b-par-fused-chunk` tasks (tagged with `tag` when non-nil).
func xaAirM4bMkDefTasks(chunks any, k any, id0 any, cmodw any, fnSigs any, fnLblMap0 any, topFn any, wopts any, tag any, acc any) any {
	if (chunks == nil) {
		return reverse(acc)
	} else {
		raw := []any{
			k,
			(id0 + ((k + 1) * 10000000)),
			((k + 1) * 1000000),
			alHead(chunks),
			cmodw,
			fnSigs,
			fnLblMap0,
			topFn,
			wopts,
		}
		item := func() any { if (tag == nil) { return raw }; return alCons(tag, raw) }()
		return xaAirM4bMkDefTasks(
			alTail(chunks),
			alWrap((k + 1)),
			id0,
			cmodw,
			fnSigs,
			fnLblMap0,
			topFn,
			wopts,
			tag,
			alCons(item, acc),
		)
	}
}

// Pack LPT AIR-H function chunks into a list of `xa-air-m4b-par-fused-hfunc-chunk` tasks (tagged with `tag` when non-nil).
func xaAirM4bMkHfnTasks(chunks any, k any, id0 any, cmodw any, dataKinds any, fnLblMap any, dataMap any, topFn any, wopts any, tag any, acc any) any {
	if (chunks == nil) {
		return reverse(acc)
	} else {
		raw := []any{
			(id0 + ((k + 1) * 10000000)),
			alHead(chunks),
			cmodw,
			dataKinds,
			fnLblMap,
			dataMap,
			topFn,
			wopts,
		}
		item := func() any { if (tag == nil) { return raw }; return alCons(tag, raw) }()
		return xaAirM4bMkHfnTasks(
			alTail(chunks),
			alWrap((k + 1)),
			id0,
			cmodw,
			dataKinds,
			fnLblMap,
			dataMap,
			topFn,
			wopts,
			tag,
			alCons(item, acc),
		)
	}
}

// `pmap-vec` worker for a non-JIT fused wave: `(tychk . chk)` runs a deferred type check, `(rtprep . task)` the runtime
// preparation (`xa-air-m4b-rt-prep`), and `(hfn . task)` and `(def . task)` return the complete fused AIR-H / def chunk
// results.
func xaAirM4bChkWaveWorker(task any) any {
	tag := alHead(task)
	if alEq(tag, alSym("tychk")) {
		return xaAirRunDeferredChk(alTail(task))
	} else if alEq(tag, alSym("rtprep")) {
		return xaAirM4bRtPrep(alTail(task))
	} else if alEq(tag, alSym("hfn")) {
		return xaAirM4bParFusedHfuncChunk(alTail(task))
	} else {
		return xaAirM4bParFusedChunk(alTail(task))
	}
}

// Runtime work a shaken static M4b compile needs from no user runtime reference, run as one more task of the fused user
// wave (a worker that finished its chunks takes it while the slowest chunk finishes) instead of on the critical path
// after the wave: the trampoline stream at the static code offset, the parsed non-PAL portable data records with their
// builtin closures, the builtin closures of a module's data and quotes and of AIR data, the template index and the
// template reachability closure of the roots every static ELF keeps (nil without complete templates). Transferring
// them back costs the main thread far less than building them. `task` is (cmodp-or-nil ir-data-or-nil cli-main-p o2-p).
// Returns #(trampoline-sst data-items cmod-bclos data-bclos visited index cli-main-p compact-p).
func xaAirM4bRtPrep(task any) any {
	return xaAirM4bRtPrepIndex(task, xaCompTmplIndex(xaAirM4bTmplTexts()))
}

// `xa-air-m4b-rt-prep` over a given template index (the template generator checks freshly built tables with it).
func xaAirM4bRtPrepIndex(task any, index any) any {
	cmodp := nth(0, task)
	md := nth(1, task)
	cliMainP := nth(2, task)
	bcloTbl := xaAirRtBcloTable()
	pal := xaAirRtPalData()
	compactP := (!(alTruthy(nth(3, task))))
	li := xaAirM4bTmplStandaloneLinkInfo(index, compactP)
	return []any{
		xaStreamAddIr(xaAirM4bTrampolineIrOpts(cliMainP), 4194304, xaStreamNew(176, nil)),
		xaAirRtStaticDataItems(xaAirRtFullDataFormsPal(pal), xaAirM4bStaticPalLabels(pal), bcloTbl, nil),
		func() any { if (cmodp == nil) { return nil }; return xaAirRtCollectBcloRefs(nil, cmodp) }(),
		func() any { if (md == nil) { return nil }; return reverse(alTail(xaAirRtScanSexpBclos(md, bcloTbl, map[any]any{}, nil))) }(),
		func() any {
			if (li == nil) {
				return nil
			} else {
				return xaAirM4bTmplReach(
					xaAirM4bTmplErrRoots(alHead(li), xaRevPrepend(xaAirRtShakeCoreRoots(), xaAirM4bStaticRtRoots())),
					map[any]any{},
					nth(2, li),
					alHead(alTail(li)),
					bcloTbl,
					index,
				)
			}
		}(),
		index,
		cliMainP,
		compactP,
	}
}

// The PAL-only data labels a static x86-64 ELF drops unconditionally (keeping `rt_d_ffi_*` gated by `rt_ffi_trap_msg`).
func xaAirM4bStaticPalLabels(pal any) any {
	if alTruthy(xaAirRtStaticTargetP("x86-64")) {
		return xaAirRtPalNonffiLabelSet(pal, map[any]any{})
	} else {
		return map[any]any{}
	}
}

// Collect `v[i..k)` into a fresh vector, walking `k` down (used to drop the deferred-check slot from wave results).
func xaAirVecFromLoop(v any, i any, k any, acc any) any {
	if (k <= i) {
		return xaAirListToVec(acc)
	} else {
		return xaAirVecFromLoop(v, i, alWrap((k - 1)), alCons(alAt(v, alWrap((k - 1))), acc))
	}
}

// Results of a fused wave `tasks` (`hfn` or `def` chunk tasks) plus the runtime preparation task `prep`
// ((cmodp ir-data), see `xa-air-m4b-rt-prep`) queued after the chunks. A pending deferred type check `chk` runs as the
// last task, so the heaviest (first) chunk still starts at once on the calling thread; any wave error sends
// `xa-compile-air-m4b-elf-full-prof` to its canonical fallback, so a type error still outranks every codegen trap.
// Returns (chunk-results . preparation).
func xaAirM4bPmapFused(tasks any, tag any, chk any, prep any) any {
	n := alLen(tasks)
	tail := alCons(alCons(alSym("rtprep"), prep), func() any { if (chk == nil) { return nil }; return []any{alCons(alSym("tychk"), chk)} }())
	rv := pmapVec(
		xaAirM4bChkWaveWorker,
		xaAirListToVec(xaAirM4bTagTasksLoop(tasks, tag, alWrap((n - 1)), tail)),
	)
	return alCons(xaAirVecFromLoop(rv, 0, n, nil), alAt(rv, n))
}

// Tag every task of `tasks[0..i]` with `tag`, preserving order.
func xaAirM4bTagTasksLoop(tasks any, tag any, i any, acc any) any {
	if (i < 0) {
		return acc
	} else {
		return xaAirM4bTagTasksLoop(tasks, tag, alWrap((i - 1)), alCons(alCons(tag, alAt(tasks, i)), acc))
	}
}

// Execute User chunks, optional Top chunk, and the single full RT worker in ONE `pmap-vec` wave for full-JIT builds,
// hiding all RT loading, template indexing, and linking completely behind user codegen, then emit the deterministic ELF64.
// A pending deferred type check `chk` rides the same wave as its last task (see `xa-air-m4b-pmap-fused`).
func xaAirM4bFinishUnifiedJit(cmodp any, topFn any, userTasks any, topTask any, kUser any, idBase any, chk any) any {
	hasTop := (!(topTask == nil))
	rtOff := func() any { if alTruthy(hasTop) { return alWrap((kUser + 1)) }; return kUser }()
	cmodwRt := xaAirStripCmodWorker(cmodp, xaCmodXcmprof(cmodp))
	idRt := (idBase + ((rtOff + 3) * 10000000))
	rtTask := alCons(alSym("rt-full"), []any{idRt, cmodwRt})
	tailTasks := func() any { if alTruthy(hasTop) { return []any{topTask, rtTask} }; return []any{rtTask} }()
	allList := xaAppendFast(userTasks, tailTasks)
	resVec := func() any {
		if (chk == nil) {
			return pmapVec(xaAirM4bUnifiedWorker, xaAirListToVec(allList))
		} else {
			rv := pmapVec(
				xaAirM4bUnifiedWorker,
				xaAirListToVec(xaAppendFast(allList, []any{alCons(alSym("tychk"), chk)})),
			)
			return xaAirVecFromLoop(rv, 0, alWrap((alLen(rv) - 1)), nil)
		}
	}()
	jitNoteP := xaAirM4bJitNoteP(true, cmodp)
	sst0 := xaStreamNew(
		func() any { if alTruthy(jitNoteP) { return xaElfAirJitCodeOff() }; return 176 }(),
		nil,
	)
	sst1a := xaStreamAddIr(xaAirM4bTrampolineIr(), 4194304, sst0)
	sst1 := xaStreamAddIr(xaAirM4bJitCompatIr(), 4194304, sst1a)
	rpos0 := alHead(sst1)
	rpad0 := xaAlign16Pad(rpos0)
	rpr := xaParMergeChunksRange(
		resVec,
		rtOff,
		alWrap((rtOff + 1)),
		cmodp,
		4194304,
		alWrap((rpos0 + rpad0)),
		nth(1, sst1),
		xaPushNops(rpad0, nth(2, sst1)),
		xaCmodXcmcold(cmodp),
		xaCmodXcmsyms(cmodp),
		xaCmodXcmsymord(cmodp),
		xaCmodXcmstrs(cmodp),
		xaCmodXcmstrord(cmodp),
		xaCmodXcmbigs(cmodp),
		xaCmodXcmbigord(cmodp),
		xaCmodXcmquos(cmodp),
		xaCmodXcmdata(cmodp),
		true,
	)
	cmod0d := alHead(rpr)
	sst2 := alTail(rpr)
	rtJitCands := nth(11, alAt(resVec, rtOff))
	bcloRefs := mapKeys(xaAirRtBcloTable())
	rtData0 := xaAirM4bRtDataOpts(bcloRefs, nil)
	defLbls := xaAirM4bCollectDataLbls(rtData0, xaLblPut("xa_bss_base", true, nth(1, sst2)))
	jitSyms := xaAirRtFilterDefinedSyms(rtJitCands, defLbls, nil)
	upos0 := alHead(sst2)
	upad0 := xaAlign16Pad(upos0)
	fpr := xaParMergeChunksRange(
		resVec,
		0,
		kUser,
		cmod0d,
		4194304,
		alWrap((upos0 + upad0)),
		nth(1, sst2),
		xaPushNops(upad0, nth(2, sst2)),
		xaCmodXcmcold(cmod0d),
		xaCmodXcmsyms(cmod0d),
		xaCmodXcmsymord(cmod0d),
		xaCmodXcmstrs(cmod0d),
		xaCmodXcmstrord(cmod0d),
		xaCmodXcmbigs(cmod0d),
		xaCmodXcmbigord(cmod0d),
		xaCmodXcmquos(cmod0d),
		xaCmodXcmdata(cmod0d),
		true,
	)
	topCres := func() any { if alTruthy(hasTop) { return alAt(resVec, kUser) }; return nil }()
	cmod1a := xaCmodUpd(alHead(fpr), _code, nil)
	cmod1b := func() any { if (topCres == nil) { return cmod1a }; return xaAirMergeChunkCmod(topCres, cmod1a) }()
	cmod1 := xaCmodUpd(cmod1b, _id, (idBase + ((rtOff + 5) * 10000000)))
	sst3 := alTail(fpr)
	iq := xaAirM4bCompileInitProgramQs(cmod1, topFn, sst3)
	ipr := alHead(iq)
	modf := alHead(ipr)
	sstf0 := alTail(ipr)
	sstf := func() any { if (topCres == nil) { return sstf0 }; return xaAirAppendChunkCode(topCres, 4194304, sstf0) }()
	rtdata := xaAirM4bRtDataOpts(bcloRefs, jitSyms)
	udata := xaAirM4bUserDataQs(modf, alTail(iq))
	return xaDwarfFinishElf(
		modf,
		sstf,
		rtdata,
		udata,
		func() any { if alTruthy(jitNoteP) { return alCat("M4B_X64_", "JIT_V01") }; return nil }(),
	)
}

// Compile already-lowered AIR-H functions in a parallel fused pipeline (LPT chunks + single-wave RT overlap when JIT),
// running a pending deferred type check `chk` inside the codegen wave.
func xaAirM4bFinishHmodPar(cmod0 any, topFn any, prof any, hfuncs any, modData any, chk any) any {
	fnLblMap0 := xaAirBuildFnLblMap(cmod0, topFn)
	fnLblMap := xaAirRegLiftedLamsLoop(hfuncs, fnLblMap0, 0)
	cmod0b := xaAirEmitLamClos(hfuncs, fnLblMap, topFn, cmod0)
	dataMap := xaAirBuildDataMapLoop(modData, map[any]any{})
	dataKinds := xaAirH2lBuildDataKinds(modData, map[any]any{})
	cmodp := xaAirPreinternDataLoop(modData, cmod0b)
	fSp := xaAirSplitTopFn(hfuncs, topFn, xaCmodXcmfuns(cmodp), nil, nil)
	uHfns := alHead(fSp)
	topHfns := alTail(fSp)
	hjit := xaAirM4bHfuncsJitP(hfuncs)
	cmodBclos0 := func() any { if alTruthy(hjit) { return nil }; return xaAirRtCollectBcloRefs(nil, cmodp) }()
	preJitP := alOr(hjit, func() any { return xaAirM4bAnyFullRuntimeRefP(cmodBclos0) })
	cmodw := xaAirM4bWorkerCmod(cmodp, prof)
	id0 := xaCmodXcmid(cmodp)
	nU := xaListLen(uHfns)
	nchunks := xaAirChooseNchunks(nU, preJitP)
	uChunks := xaAirLptPartition(xaAirWeightHfnsLoop(uHfns, nil), nchunks)
	kUser := xaListLen(uChunks)
	wopts := []any{preJitP, prof}
	if alTruthy(preJitP) {
		uTasks := xaAirM4bMkHfnTasks(
			uChunks,
			0,
			id0,
			cmodw,
			dataKinds,
			fnLblMap,
			dataMap,
			topFn,
			wopts,
			alSym("hfn"),
			nil,
		)
		topTask := func() any {
			if (topHfns == nil) {
				return nil
			} else {
				return alCons(alSym("hfn"), []any{
					(id0 + ((kUser + 1) * 10000000)),
					topHfns,
					cmodw,
					dataKinds,
					fnLblMap,
					dataMap,
					topFn,
					wopts,
				})
			}
		}()
		return xaAirM4bFinishUnifiedJit(cmodp, topFn, uTasks, topTask, kUser, id0, chk)
	} else {
		uTasks := xaAirM4bMkHfnTasks(uChunks, 0, id0, cmodw, dataKinds, fnLblMap, dataMap, topFn, wopts, nil, nil)
		hasTop := (!(topHfns == nil))
		allTasks := xaAirListToVec(
			func() any {
				if alTruthy(hasTop) {
					return xaAppendFast(
						uTasks,
						[]any{
							[]any{
								(id0 + ((kUser + 1) * 10000000)),
								topHfns,
								cmodw,
								dataKinds,
								fnLblMap,
								dataMap,
								topFn,
								wopts,
							},
						},
					)
				} else {
					return uTasks
				}
			}(),
		)
		wave := xaAirM4bPmapFused(
			allTasks,
			alSym("hfn"),
			chk,
			[]any{nil, modData, xaAirM4bMainExportP(cmodp), xaCmodO2P(cmodp)},
		)
		rawVec := alHead(wave)
		prep := alTail(wave)
		topRaw := func() any { if alTruthy(hasTop) { return alAt(rawVec, kUser) }; return nil }()
		unp0 := xaAirM4bUnpackFusedLoop(
			rawVec,
			0,
			kUser,
			nil,
			preJitP,
			map[any]any{},
			nil,
			map[any]any{},
			nil,
			nil,
		)
		unp := func() any {
			if (topRaw == nil) {
				return unp0
			} else {
				tUnp := xaAirM4bUnpackFusedLoop(
					[]any{topRaw},
					0,
					1,
					nil,
					nth(1, unp0),
					map[any]any{},
					nil,
					map[any]any{},
					nil,
					nth(4, unp0),
				)
				tj := nth(1, tUnp)
				tb := func() any { if alTruthy(tj) { return nil }; return xaAirM4bMergeBclos(nth(2, tUnp), nth(2, unp0)) }()
				tr := func() any { if alTruthy(tj) { return nil }; return xaAppendFast(nth(3, tUnp), nth(3, unp0)) }()
				return []any{nth(0, unp0), tj, tb, tr, nth(4, tUnp)}
			}
		}()
		userResVec := nth(0, unp)
		topCres := func() any { if (topRaw == nil) { return nil }; return nth(0, topRaw) }()
		jitChunks := nth(1, unp)
		chunkBclos := nth(2, unp)
		uRefs := nth(3, unp)
		hasQuosP := nth(4, unp)
		mdBclos := func() any { if alTruthy(jitChunks) { return nil }; return alAt(prep, 3) }()
		cmodBclos := func() any { if alTruthy(jitChunks) { return nil }; return cmodBclos0 }()
		bcloRefs0 := func() any { if alTruthy(jitChunks) { return nil }; return xaAirM4bMergeBclos(chunkBclos, xaAirM4bMergeBclos(mdBclos, cmodBclos)) }()
		usesJitP := alOr(jitChunks, func() any { return xaAirM4bAnyFullRuntimeRefP(bcloRefs0) })
		jitNoteP := xaAirM4bJitNoteP(usesJitP, cmodp)
		cmodRt0 := xaCmodUpd(cmodp, _id, (id0 + ((kUser + 3) * 10000000)))
		s2 := xaAirM4bStage2RtPrep(
			uRefs,
			cmodRt0,
			usesJitP,
			bcloRefs0,
			hasQuosP,
			jitNoteP,
			prep,
			(!alTruthy(xaCmodO2P(cmodRt0))),
		)
		cmod0d := nth(0, s2)
		sst2 := nth(1, s2)
		bcloRefs := nth(2, s2)
		jitSyms := nth(3, s2)
		pos0 := alHead(sst2)
		pad0 := xaAlign16Pad(pos0)
		pos0a := alWrap((pos0 + pad0))
		acc0a := xaPushNops(pad0, nth(2, sst2))
		fpr := xaParMergeChunksOpts(
			userResVec,
			0,
			cmod0d,
			4194304,
			pos0a,
			nth(1, sst2),
			acc0a,
			xaCmodXcmcold(cmod0d),
			xaCmodXcmsyms(cmod0d),
			xaCmodXcmsymord(cmod0d),
			xaCmodXcmstrs(cmod0d),
			xaCmodXcmstrord(cmod0d),
			xaCmodXcmbigs(cmod0d),
			xaCmodXcmbigord(cmod0d),
			xaCmodXcmquos(cmod0d),
			xaCmodXcmdata(cmod0d),
			true,
		)
		cmod1a := xaCmodUpd(alHead(fpr), _code, nil)
		cmod1 := func() any { if (topCres == nil) { return cmod1a }; return xaAirMergeChunkCmod(topCres, cmod1a) }()
		sst3 := alTail(fpr)
		iq := xaAirM4bCompileInitProgramQs(cmod1, topFn, sst3)
		ipr := alHead(iq)
		modf := alHead(ipr)
		sstf0 := alTail(ipr)
		sstf := func() any { if (topCres == nil) { return sstf0 }; return xaAirAppendChunkCode(topCres, 4194304, sstf0) }()
		bcloRefsF := func() any { if alTruthy(usesJitP) { return bcloRefs }; return xaAirM4bMergeBclos(bcloRefs, xaAirRtCollectBcloRefs(nil, modf)) }()
		rtdata := xaAirM4bRtDataOpts(bcloRefsF, jitSyms)
		udata := xaAirM4bUserDataQs(modf, alTail(iq))
		return xaDwarfFinishElf(
			modf,
			sstf,
			rtdata,
			udata,
			func() any { if alTruthy(jitNoteP) { return alCat("M4B_X64_", "JIT_V01") }; return nil }(),
		)
	}
}

// Single-pass `-O2` inlining driver: lowers once, applies AIR-H private inlining + 1% AIR-H size guard, and compiles once
// (a pending deferred type check `chk` rides the parallel codegen wave, else runs before sequential codegen).
func xaAirM4bO2InlineSinglePass(cmod any, plan any, chk any) any {
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod), 0)
	sr := xaAirLScanCmod(cmod, topFn, nil)
	sigs := func() any { if alTruthy(xaAirErrP(sr)) { return func() any { panic(alTail(sr)) }() }; return nth(0, alTail(sr)) }()
	defs := nth(1, alTail(sr))
	pureClo := xaAirLCmodPureCloP(cmod, true)
	hd := xaAirM4bLowerDefsPar(defs, sigs, topFn, pureClo)
	fns := alHead(hd)
	data := alTail(hd)
	kinds := xaAirOptHInlineBuildDataKinds(data, map[any]any{})
	cands := xaAirM4bInlineAirCandidates(fns, plan, sigs, kinds, map[any]any{})
	picked := func() any {
		if (alLen(cands) == 0) {
			return alCons(cmod, xaAirOptHInlineM4bFns(fns, kinds))
		} else {
			origInsts := xaAirM4bCountFnsInsts(fns, 0)
			rw := xaAirM4bInlineAirFns(fns, cands, nil)
			live := xaAirM4bInlineLiveFns(rw, cands, map[any]any{})
			shaken := xaAirM4bInlineShakeFns(rw, cands, live, map[any]any{}, nil)
			hfuncsInl := xaAirOptHInlineM4bFns(alHead(shaken), kinds)
			inlInsts := xaAirM4bCountFnsInsts(hfuncsInl, 0)
			delta := alWrap((inlInsts - origInsts))
			rtEst := func() any { if alTruthy(xaAirM4bHfuncsJitP(fns)) { return 18000 }; return 6000 }()
			if ((delta <= 0) || ((delta * 100) <= alWrap((origInsts + rtEst)))) {
				ord := xaAirM4bInlineKeepOrd(xaCmodXcmfunord(cmod), alTail(shaken), nil)
				return alCons(xaCmodUpd(cmod, _funord, ord), hfuncsInl)
			} else {
				return alCons(cmod, xaAirOptHInlineM4bFns(fns, kinds))
			}
		}
	}()
	finalCmod := alHead(picked)
	finalFns := alTail(picked)
	if (xaListLen(finalFns) >= 16) {
		return xaAirM4bFinishHmodPar(finalCmod, topFn, nil, finalFns, data, chk)
	} else {
		_c := xaAirRunDeferredChk(chk)
		return xaAirM4bFinishHmod(
			finalCmod,
			topFn,
			nil,
			nil,
			true,
			xaAirMkMod("module", data, finalFns, []any{"target-independent"}),
		)
	}
}

// Back end of `xa-compile-air-m4b-elf-full-prof` on an already prepared module `cmod0` (the warm compile daemon prepares
// it with a per-request `--no-typecheck`), returning the packed ELF64; `prof` enables per-function profiler fids.
// Uses single-pass AIR-H inlining + parallel fused codegen at `-O2` when private inline candidates exist.
// !caps: (!jit !try)
func xaCompileAirM4bCmodElf(cmod any, prof any) any {
	return xaCompileAirM4bCmodElfChk(cmod, prof, nil)
}

// `xa-compile-air-m4b-cmod-elf` with a pending deferred frontend type check `chk` (or `nil`), which runs as a task of
// the parallel codegen wave, or before codegen on the sequential paths.
// !caps: (!jit !try)
func xaCompileAirM4bCmodElfChk(cmod any, prof any, chk any) any {
	verifyP := alOr(xaCmodSandboxP(cmod), func() any { return (!(xaCmodCaps(cmod) == nil)) })
	enabled := alAnd(
		xaCmodO2P(cmod),
		func() any {
			return ((!alTruthy(verifyP)) && (!(alTruthy(xaAirM4bNoInlineP(cmod, prof)))))
		},
	)
	plan := func() any { if alTruthy(enabled) { return xaAirM4bInlinePlan(cmod) }; return map[any]any{} }()
	if (alLen(plan) > 0) {
		return xaAirM4bO2InlineSinglePass(cmod, plan, chk)
	} else {
		return xaCompileAirM4bCmodElfPlan(cmod, prof, chk)
	}
}

// Emit the M4b pipeline using LPT-balanced parallel fused chunks and single-wave RT overlap when JIT is detected; a
// pending deferred type check `chk` rides the codegen wave, else runs before sequential codegen.
// !caps: (!jit !try)
func xaCompileAirM4bCmodElfPlan(cmod0 any, prof any, chk any) any {
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0)
	nF0 := alWrap((xaListLen(xaCmodXcmfunord(cmod0)) + xaListLen(xaCmodXcmtops(cmod0))))
	sb := xaCmodSandboxP(cmod0)
	verifyP := alOr(sb, func() any { return (!(xaCmodCaps(cmod0) == nil)) })
	noInl := xaAirM4bNoInlineP(cmod0, prof)
	inlineP := alAnd(xaCmodO2P(cmod0), func() any { return ((noInl == nil) && (verifyP == nil)) })
	parFusedP := ((sb == nil) && (verifyP == nil) && (nF0 >= 64))
	if alTruthy(parFusedP) {
		fnLblMap0 := xaAirBuildFnLblMap(cmod0, topFn)
		sr := xaAirLScanCmod(cmod0, topFn, nil)
		if alTruthy(xaAirErrP(sr)) {
			panic(alTail(sr))
		} else {
			fnSigs := nth(0, alTail(sr))
			dSp := xaAirSplitTopDefs(nth(1, alTail(sr)), topFn, nil, nil)
			defs := alHead(dSp)
			topDefs := alTail(dSp)
			preJitP := xaAirM4bPreJitP(cmod0)
			cmodp := xaParPreinternLoop(xaCmodXcmtops(cmod0), xaParPreinternDefuns(xaCmodXcmfunord(cmod0), cmod0))
			cmodw := xaAirM4bWorkerCmod(cmodp, prof)
			id0 := xaCmodXcmid(cmodp)
			wopts := []any{preJitP, prof, inlineP, xaAirLCmodPureCloP(cmod0, true)}
			nchunks := xaAirChooseNchunks(xaListLen(defs), preJitP)
			uChunks := xaAirLptPartition(xaAirWeightDefsLoop(defs, nil), nchunks)
			kUser := xaListLen(uChunks)
			if alTruthy(preJitP) {
				uTasks := xaAirM4bMkDefTasks(uChunks, 0, id0, cmodw, fnSigs, fnLblMap0, topFn, wopts, alSym("def"), nil)
				topTask := func() any {
					if (topDefs == nil) {
						return nil
					} else {
						return alCons(alSym("def"), []any{
							kUser,
							(id0 + ((kUser + 1) * 10000000)),
							((kUser + 1) * 1000000),
							topDefs,
							cmodw,
							fnSigs,
							fnLblMap0,
							topFn,
							wopts,
						})
					}
				}()
				return xaAirM4bFinishUnifiedJit(cmodp, topFn, uTasks, topTask, kUser, id0, chk)
			} else {
				uTasks := xaAirM4bMkDefTasks(uChunks, 0, id0, cmodw, fnSigs, fnLblMap0, topFn, wopts, nil, nil)
				hasTop := (!(topDefs == nil))
				allTasks := xaAirListToVec(
					func() any {
						if alTruthy(hasTop) {
							return xaAppendFast(
								uTasks,
								[]any{
									[]any{
										kUser,
										(id0 + ((kUser + 1) * 10000000)),
										((kUser + 1) * 1000000),
										topDefs,
										cmodw,
										fnSigs,
										fnLblMap0,
										topFn,
										wopts,
									},
								},
							)
						} else {
							return uTasks
						}
					}(),
				)
				wave := xaAirM4bPmapFused(
					allTasks,
					alSym("def"),
					chk,
					[]any{cmodp, nil, xaAirM4bMainExportP(cmodp), xaCmodO2P(cmodp)},
				)
				rawVec := alHead(wave)
				prep := alTail(wave)
				topRaw := func() any { if alTruthy(hasTop) { return alAt(rawVec, kUser) }; return nil }()
				unp0 := xaAirM4bUnpackFusedLoop(
					rawVec,
					0,
					kUser,
					nil,
					preJitP,
					map[any]any{},
					nil,
					map[any]any{},
					nil,
					nil,
				)
				unp := func() any {
					if (topRaw == nil) {
						return unp0
					} else {
						tUnp := xaAirM4bUnpackFusedLoop(
							[]any{topRaw},
							0,
							1,
							nil,
							nth(1, unp0),
							map[any]any{},
							nil,
							map[any]any{},
							nil,
							nth(4, unp0),
						)
						tj := nth(1, tUnp)
						tb := func() any { if alTruthy(tj) { return nil }; return xaAirM4bMergeBclos(nth(2, tUnp), nth(2, unp0)) }()
						tr := func() any { if alTruthy(tj) { return nil }; return xaAppendFast(nth(3, tUnp), nth(3, unp0)) }()
						return []any{nth(0, unp0), tj, tb, tr, nth(4, tUnp)}
					}
				}()
				userResVec := nth(0, unp)
				topCres := func() any { if (topRaw == nil) { return nil }; return nth(0, topRaw) }()
				jitChunks := nth(1, unp)
				chunkBclos := nth(2, unp)
				uRefs := nth(3, unp)
				hasQuosP := nth(4, unp)
				cmodBclos := func() any { if alTruthy(jitChunks) { return nil }; return alAt(prep, 2) }()
				bcloRefs0 := func() any { if alTruthy(jitChunks) { return nil }; return xaAirM4bMergeBclos(chunkBclos, cmodBclos) }()
				usesJitP := alOr(jitChunks, func() any { return xaAirM4bAnyFullRuntimeRefP(bcloRefs0) })
				jitNoteP := xaAirM4bJitNoteP(usesJitP, cmodp)
				cmodRt0 := xaCmodUpd(cmodp, _id, (id0 + ((kUser + 3) * 10000000)))
				s2 := xaAirM4bStage2RtPrep(
					uRefs,
					cmodRt0,
					usesJitP,
					bcloRefs0,
					hasQuosP,
					jitNoteP,
					prep,
					(!alTruthy(xaCmodO2P(cmodRt0))),
				)
				cmod0d := nth(0, s2)
				sst2 := nth(1, s2)
				bcloRefs := nth(2, s2)
				jitSyms := nth(3, s2)
				pos0 := alHead(sst2)
				pad0 := xaAlign16Pad(pos0)
				pos0a := alWrap((pos0 + pad0))
				acc0a := xaPushNops(pad0, nth(2, sst2))
				fpr := xaParMergeChunksOpts(
					userResVec,
					0,
					cmod0d,
					4194304,
					pos0a,
					nth(1, sst2),
					acc0a,
					xaCmodXcmcold(cmod0d),
					xaCmodXcmsyms(cmod0d),
					xaCmodXcmsymord(cmod0d),
					xaCmodXcmstrs(cmod0d),
					xaCmodXcmstrord(cmod0d),
					xaCmodXcmbigs(cmod0d),
					xaCmodXcmbigord(cmod0d),
					xaCmodXcmquos(cmod0d),
					xaCmodXcmdata(cmod0d),
					true,
				)
				cmod1a := xaCmodUpd(alHead(fpr), _code, nil)
				cmod1 := func() any { if (topCres == nil) { return cmod1a }; return xaAirMergeChunkCmod(topCres, cmod1a) }()
				sst3 := alTail(fpr)
				iq := xaAirM4bCompileInitProgramQs(cmod1, topFn, sst3)
				ipr := alHead(iq)
				modf := alHead(ipr)
				sstf0 := alTail(ipr)
				sstf := func() any { if (topCres == nil) { return sstf0 }; return xaAirAppendChunkCode(topCres, 4194304, sstf0) }()
				bcloRefsF := func() any { if alTruthy(usesJitP) { return bcloRefs }; return xaAirM4bMergeBclos(bcloRefs, xaAirRtCollectBcloRefs(nil, modf)) }()
				rtdata := xaAirM4bRtDataOpts(bcloRefsF, jitSyms)
				udata := xaAirM4bUserDataQs(modf, alTail(iq))
				return xaDwarfFinishElf(
					modf,
					sstf,
					rtdata,
					udata,
					func() any { if alTruthy(jitNoteP) { return alCat("M4B_X64_", "JIT_V01") }; return nil }(),
				)
			}
		}
	} else {
		_c := xaAirRunDeferredChk(chk)
		lr := xaAirLLowerModCmodOpts(cmod0, topFn, []any{"module", true, nil})
		hmod := func() any { if alTruthy(xaAirErrP(lr)) { return func() any { panic(alTail(lr)) }() }; return alTail(lr) }()
		return xaAirM4bFinishHmod(cmod0, topFn, prof, inlineP, noInl, hmod)
	}
}

// Optimize the shared AIR-H module, then generate its runtime, user code, and ELF data.
func xaAirM4bFinishHmod(cmod0 any, topFn any, prof any, inlineP any, noInl any, hmod any) any {
	fnLblMap0 := xaAirBuildFnLblMap(cmod0, topFn)
	hfuncs0 := xaAirModFuncs(hmod)
	modData := xaAirModData(hmod)
	fnLblMap := xaAirRegLiftedLamsLoop(hfuncs0, fnLblMap0, 0)
	cmod0b := xaAirEmitLamClos(hfuncs0, fnLblMap, topFn, cmod0)
	dataMap := xaAirBuildDataMapLoop(modData, map[any]any{})
	hfuncs1 := func() any { if alTruthy(inlineP) { return xaAirOptHInlineM4bFns(hfuncs0, xaAirOptHInlineBuildDataKinds(modData, map[any]any{})) }; return hfuncs0 }()
	hmod1 := func() any { if alTruthy(inlineP) { return xaAirMkMod(xaAirModName(hmod), modData, hfuncs1, xaAirModAttrs(hmod)) }; return hmod }()
	lmod0 := xaAirOptCompileHmodOpts(nil, hmod1, alOr(inlineP, func() any { return noInl }))
	lmod := func() any {
		if (prof == nil) {
			return lmod0
		} else {
			return xaAirMkMod(
				xaAirModName(lmod0),
				xaAirModData(lmod0),
				xaAirAttachProfFidsLoop(xaAirModFuncs(lmod0), xaCmodXcmfuns(cmod0b), topFn, nil),
				xaAirModAttrs(lmod0),
			)
		}
	}()
	bcloRefs0 := xaAirRtCollectBcloRefs(lmod, cmod0b)
	usesJitP := xaAirM4bModUsesJitP(lmod, bcloRefs0)
	jitNoteP := xaAirM4bJitNoteP(usesJitP, cmod0b)
	s2 := xaAirM4bStage2RtOpts(lmod, cmod0b, usesJitP, bcloRefs0, jitNoteP)
	cmod0d := nth(0, s2)
	sst2 := nth(1, s2)
	bcloRefs := nth(2, s2)
	jitSyms := nth(3, s2)
	ipr := xaAirM4bStage3Compile(xaAirModFuncs(lmod), fnLblMap, dataMap, cmod0d, topFn, sst2)
	modf := alHead(ipr)
	sstf := alTail(ipr)
	bcloRefsF := func() any { if alTruthy(usesJitP) { return bcloRefs }; return xaAirM4bMergeBclos(bcloRefs, xaAirRtCollectBcloRefs(nil, modf)) }()
	rtdata := xaAirM4bRtDataOpts(bcloRefsF, jitSyms)
	udata := xaBuildUserDataPooled(modf)
	return xaDwarfFinishElf(
		modf,
		sstf,
		rtdata,
		udata,
		func() any { if alTruthy(jitNoteP) { return alCat("M4B_X64_", "JIT_V01") }; return nil }(),
	)
}

// Default-option M4b build (no profiling, contracts, or tracing).
// !caps: (!jit !io !try)
func xaCompileAirM4bElfFull(forms any, capsStr any, shk any, pure any, o2 any) any {
	return xaCompileAirM4bElfFullProf(forms, capsStr, shk, nil, pure, o2, nil, nil)
}

// Compile forms into a packed shaken M4b AIR-runtime ELF64 binary.
// !caps: (!jit !io !try)
func xaCompileAirM4bElfPacked(forms any) any {
	return xaCompileAirM4bElfFull(forms, "all", true, true, nil)
}

// Compile forms at `-O2` into a packed shaken M4b AIR-runtime ELF64 binary (the `alien -O2` build).
// !caps: (!jit !io !try)
func xaCompileAirM4bElfO2(forms any) any {
	return xaCompileAirM4bElfFull(forms, "all", true, true, true)
}

// Compile forms into a packed shaken M4b AIR-runtime ELF64 binary with runtime `requires`/`ensures` checks enabled.
// !caps: (!jit !io !try)
func xaCompileAirM4bElfContracts(forms any) any {
	return xaCompileAirM4bElfFullProf(forms, "all", true, nil, true, nil, true, nil)
}

// `-O2` twin of `xa-compile-air-m4b-elf-contracts` (runtime contract checks on the `-O2` build).
// !caps: (!jit !io !try)
func xaCompileAirM4bElfContractsO2(forms any) any {
	return xaCompileAirM4bElfFullProf(forms, "all", true, nil, true, true, true, nil)
}

// Compile the trusted `tools/xa_eval_ext.aln` evaluator into a packed M4b ELF64 binary with the host actor stash ops
// (`__xa_recv_stash_take` / `__xa_recv_stash_put`) admitted; every other source keeps rejecting them.
// !caps: (!jit !io !try)
func xaCompileAirM4bElfEval(forms any) any {
	tcMode := func() any {
		if alTruthy(xaCliNoTypecheckP()) {
			return true
		} else if alTruthy(xaCliStrictTypesP()) {
			return alSym("strict")
		} else {
			return nil
		}
	}()
	return xaCompileAirM4bCmodElf(
		xaAirPrepCmodCore(forms, "all", true, nil, true, nil, nil, nil, true, tcMode, nil, true, nil),
		nil,
	)
}

// Compile forms into a hex-encoded M4b AIR-runtime ELF64 binary.
// !caps: (!jit !io !try)
func xaCompileAirM4bElf(forms any) any {
	packed := xaCompileAirM4bElfPacked(forms)
	return xaChunksToHexLoop(alTail(packed), nil)
}

// Portable `--compile-daemon` prefix hook (looked up by name by `rt_cli_run_comp_daemon`): M4b builds need
// no prebuilt runtime prefix, so the cached per-daemon prefix is nil.
func xaDaemonPrefix() any {
	return nil
}

// Portable `--compile-daemon` compile hook: build one packed, shaken M4b x86-64 ELF64 per request (the
// prefix is unused).
// !caps: (!jit !io !try)
func xaDaemonCompile(forms any, _pfx any) any {
	return xaCompileAirM4bElfPacked(forms)
}

// Parse a dotted major.minor[.patch] Apple version string into packed Mach-O LC_BUILD_VERSION u32 (0 if nil/empty).
func xaObjParseVerParts(s any, i any, n any, cur any, parts any) any {
	if (i >= n) {
		return reverse(alCons(cur, parts))
	} else {
		c := alAt(s, i)
		if (c == 46) {
			return xaObjParseVerParts(s, alWrap((i + 1)), n, 0, alCons(cur, parts))
		} else {
			return xaObjParseVerParts(
				s,
				alWrap((i + 1)),
				n,
				alWrap((alWrap((cur * 10)) + alWrap((c - 48)))),
				parts,
			)
		}
	}
}

// Convert an optional version string ("14.0" / "17.2.1") or integer into Mach-O packed u32 version.
func xaObjParseVer(v any) any {
	if (v == nil) {
		return 0
	} else if numberp(v) {
		return v
	} else if ((!stringp(v)) || (alLen(v) == 0)) {
		return 0
	} else {
		ps := xaObjParseVerParts(v, 0, alLen(v), 0, nil)
		maj := func() any { if pairp(ps) { return alHead(ps) }; return 0 }()
		min_2 := func() any { if (pairp(ps) && pairp(alTail(ps))) { return alHead(alTail(ps)) }; return 0 }()
		pat := func() any { if (pairp(ps) && pairp(alTail(ps)) && pairp(alTail(alTail(ps)))) { return alHead(alTail(alTail(ps))) }; return 0 }()
		return xaMachoPackVer(maj, min_2, pat)
	}
}

// Extract lowercased alien-fn names from export-c declarations so tree-shaking retains all C-exported roots.
func xaObjExportFnNames(exps any, acc any) any {
	if (exps == nil) {
		return reverse(acc)
	} else {
		afn := stringDowncase(alStr(xaFfiExpAlienFn(alHead(exps))))
		return xaObjExportFnNames(alTail(exps), alCons(afn, acc))
	}
}

// Extract C symbol names from export-c declarations for object-file global symbol table export.
func xaObjExportCSyms(exps any, acc any) any {
	if (exps == nil) {
		return reverse(acc)
	} else {
		return xaObjExportCSyms(alTail(exps), alCons(xaFfiExpCSym(alHead(exps)), acc))
	}
}

// Extract lowercased Alien function names from static ffi-callback descriptors for tree-shaker rooting.
func xaObjCbFnNames(cbs any, acc any) any {
	if (cbs == nil) {
		return reverse(acc)
	} else {
		afn := stringDowncase(alStr(nth(1, alHead(cbs))))
		return xaObjCbFnNames(alTail(cbs), alCons(afn, acc))
	}
}

// Prepare a cmod for multi-target --out-obj compilation with mt-opts attached and export-c, callback, and
// standalone C-main entry (`xa-cli-main`/`main` outside --lib) roots preserved; `&rest` calls are normalized before the
// `-O2` arity precheck and the `apply` proper-list guard prelude is kept, exactly as in `xa-air-prep-cmod-head`.
// !caps: (!jit !try)
func xaAirPrepCmodMt(forms any, capsStr any, shk any, o2 any, contracts any, tcMode any, mtOpts any) any {
	return xaAirPrepCmodMtStash(forms, capsStr, shk, o2, contracts, tcMode, mtOpts, nil)
}

// `xa-air-prep-cmod-mt` with `allow-stash` admitting the host actor stash ops (`__xa_recv_stash_take` /
// `__xa_recv_stash_put`) like `xa-compile-air-m4b-elf-eval`, for the trusted `tools/xa_eval_ext.aln` evaluator object.
// !caps: (!jit !try)
func xaAirPrepCmodMtStash(forms any, capsStr any, shk any, o2 any, contracts any, tcMode any, mtOpts any, allowStash any) any {
	cspec := xaParseCapsSpec(capsStr)
	cflags0 := func() any { if (alTruthy(contracts) || (!(cspec == nil))) { return []any{contracts, cspec, nil, nil} }; return nil }()
	strictTc := alEq(tcMode, alSym("strict"))
	noTc := ((!alTruthy(strictTc)) && (!(tcMode == nil)))
	cflags1 := xaCflagsWithTc(cflags0, noTc, strictTc)
	cflags := xaCflagsWithMt(cflags1, mtOpts)
	upm := xaExpandUserMacrosPm(forms, allowStash, nil)
	uforms := alHead(upm)
	hasUserStd := (!(xaPrepUserStdDefs(uforms, nil) == nil))
	hmask := xaAirNeededHookMask(uforms, true, hasUserStd)
	needsPlp := xaAirRestApplyPlpP(uforms)
	needEmbed := alOr(
		hasUserStd,
		func() any {
			return alOr(needsPlp, func() any { return (!((hmask & 96) == 0)) })
		},
	)
	pforms := xaModLocalizeGenPrivs(xaPrepFormsOpts(uforms, needEmbed, allowStash), alTail(upm))
	stdRoots0a := xaAirStdRoots(true, func() any { if alTruthy(shk) { return 0 }; return hmask }(), nil)
	stdRoots0 := func() any { if alTruthy(needsPlp) { return alCons("xa-std-proper-list-p", stdRoots0a) }; return stdRoots0a }()
	mod0a := xaCmodNew()
	xcmo2 := []any{o2, nil, nil, cflags}
	mod0 := xaCmodUpd(mod0a, _prof, nil, _pure, true, _o2, xcmo2)
	mod1 := xaRstlLowerCmod(xaScanTopLoopPre(pforms, mod0))
	ffi := xaCmodFfi(mod1)
	exps := func() any { if pairp(ffi) { return alTail(ffi) }; return nil }()
	cbs := xaFfiCollectCallbacks(mod1)
	expRoots := xaObjExportFnNames(exps, nil)
	cbRoots := xaObjCbFnNames(cbs, nil)
	entRoots := func() any { if (pairp(mtOpts) && (nth(2, mtOpts) == nil)) { return []any{"xa-cli-main", "main"} }; return nil }()
	stdRoots := xaAppendFast(entRoots, xaAppendFast(cbRoots, xaAppendFast(expRoots, stdRoots0)))
	mod1u := xaCheckUniqueMod(xaCheckFnCapsMod(mod1, (shk == nil)))
	mod1s := xaAirShakeMod(mod1u, shk, stdRoots, hasUserStd)
	_dead := xaAirCheckDroppedUserFns(mod1u, mod1s)
	mod1c := xaCheckCapsMod(func() any { if ((shk == nil) || (xaCmodCaps(mod1s) == nil)) { return mod1s }; return xaCheckFnCapsMod(mod1s, true) }())
	mres0 := func() any { if alTruthy(o2) { return xaO2MresBuild(xaCmodXcmfunord(mod1c), xaCmodXcmfuns(mod1c), nil) }; return nil }()
	prety := func() any { if alTruthy(o2) { return xaO2PrecheckTypesWith(mod1c, mres0) }; return nil }()
	mod1pre := func() any { if alTruthy(o2) { return xaO2PrecheckModWith(mod1c, mres0) }; return mod1c }()
	mod1t := func() any { if alTruthy(o2) { return nth(0, xaO2TransformModMresOpts(mod1pre, mres0, (!(prety == nil)))) }; return mod1pre }()
	return xaTraceCacheRetcounts(xaInferTypesModOpts(mod1t, (prety == nil), true))
}

// Build the extra runtime root list required by --out-obj (--lib lifecycle, FFI marshalers, PAL, and main init).
// BigInt literals and quoted constants (xa_init_program decodes them with rt_cstr_to_num) add that root in
// xa-obj-rt-roots-for; `rt_w2p_alloc_vec_nil` and `rt_rem_slot` build a quoted vector too wide for init-frame staging.
func xaObjRtExtraRoots(libP any, hasFfiP any, bcloFlbls any) any {
	base := []any{
		"rt_gc_run",
		"rt_alloc_slow",
		"rt_cons_slow",
		"rt_err_arity",
		"rt_err_notfn",
		"rt_sb_stack_err",
		"rt_err_catch_depth",
		"rt_bad_ret",
		"rt_arena_unwind_to_depth",
		"rt_freeze_const_globals",
		"rt_intern_buf",
		"rt_b_vec",
		"rt_b_f64",
		"rt_rem_slot",
		"rt_w2p_alloc_vec_nil",
		"rt_pal_init_fsgsbase",
		"rt_pal_mmap_anon_raw",
		"rt_pal_munmap_raw",
		"rt_pal_stack_limit_raw",
		"rt_pal_futex_table_init",
		"rt_pal_futex_table_destroy",
		"rt_pal_exit",
	}
	ffiRoots := func() any {
		if alTruthy(hasFfiP) {
			return []any{
				"rt_ffi_i64_to_val",
				"rt_ffi_u64_to_val",
				"rt_ffi_val_to_i64",
				"rt_ffi_val_to_u64",
				"rt_ffi_val_to_i32",
				"rt_ffi_val_to_u32",
				"rt_ffi_box_f64",
				"rt_ffi_val_to_f64",
				"rt_ffi_val_to_f32",
				"rt_ffi_val_to_bool",
				"rt_ffi_bool_to_val",
				"rt_ffi_cstr_to_val",
				"rt_ffi_val_to_cstr_buf",
				"rt_ffi_cleanup_unwind",
				"rt_ffi_cleanup_pop_one",
				"rt_ffi_set_last_err",
				"rt_ffi_clear_last_err",
				"rt_ffi_set_last_err_val",
			}
		} else {
			return nil
		}
	}()
	modeRoots := func() any {
		if alTruthy(libP) {
			return []any{
				"rt_lib_init",
				"rt_lib_attach_tc",
				"rt_lib_thread_detach",
				"rt_lib_shutdown",
				"rt_lib_last_error",
				"rt_lib_init_globals_on_tc",
				"rt_lib_tc_destroy",
				"rt_ffi_cleanup_unwind",
				"rt_ffi_set_last_err_val",
			}
		} else {
			return []any{"rt_init_main_tc"}
		}
	}()
	return xaAppendFast(bcloFlbls, xaAppendFast(modeRoots, xaAppendFast(ffiRoots, base)))
}

// Extend the --out-obj runtime roots with the xa_init_program roots of xa-obj-init-rt-roots (rt_cstr_to_num whenever
// cmod interned BigInt literals or quoted constants).
func xaObjRtRootsFor(cmod any, libP any, hasFfiP any, bcloFlbls any) any {
	return xaAppendFast(xaObjInitRtRoots(cmod), xaObjRtExtraRoots(libP, hasFfiP, bcloFlbls))
}

// Build the set of legitimate external symbols of a relocatable object: every libc/libSystem symbol the runtime
// imports (PAL call-ext targets) plus the user's extern-c C symbols.
func xaObjAllowedExts(exts any) any {
	m0 := xaObjStrSetLoop(xaAirRtPalImportNames(), map[any]any{})
	return xaObjStrSetLoop(xaObjExternCSyms(exts, nil), m0)
}

// Target-aware xa-obj-allowed-exts: Windows objects also import the Win32 PAL symbols (kernel32 and friends) and the
// GetLastError/SetLastError pair the Win64 entry wrappers call to preserve the caller's last-error value.
func xaObjAllowedExtsTd(exts any, td any) any {
	m := xaObjAllowedExts(exts)
	if ((!(td == nil)) && alTruthy(xaAirRtTargetWindowsP(td))) {
		return xaObjStrSetLoop(alCons("GetLastError", alCons("SetLastError", xaAirRtPalWinImportNames())), m)
	} else {
		return m
	}
}

// Insert every string of xs into map m as a key mapped to t.
func xaObjStrSetLoop(xs any, m any) any {
	if (xs == nil) {
		return m
	} else {
		return xaObjStrSetLoop(alTail(xs), alPut(m, alHead(xs), true))
	}
}

// Collect the C symbols of extern-c declarations.
func xaObjExternCSyms(exts any, acc any) any {
	if (exts == nil) {
		return reverse(acc)
	} else {
		return xaObjExternCSyms(alTail(exts), alCons(xaFfiExtCSym(alHead(exts)), acc))
	}
}

// Fail closed at compile time when an undefined reference is not a runtime import or user extern-c symbol: a
// missing internal rt_*/xa_* routine or label must never become an undefined import resolved by the host link.
func xaObjCheckExts(extSyms any, allowed any) any {
	if (extSyms == nil) {
		return true
	} else if alHas(allowed, alHead(extSyms)) {
		return xaObjCheckExts(alTail(extSyms), allowed)
	} else {
		panic(alCat("xa-compile-air-obj: unresolved internal symbol ", alCat(alStr(alHead(extSyms)), " (not a runtime libc import or extern-c symbol)")))
	}
}

// Reject extern-c C symbols that name a label defined inside the object: the call would bind to the internal
// routine with the C ABI instead of the foreign function.
func xaObjCheckExternCollisions(exts any, defM any) any {
	if (exts == nil) {
		return true
	} else if alHas(defM, xaFfiExtCSym(alHead(exts))) {
		panic(alCat("FFI error: extern-c symbol ", alCat(xaFfiExtCSym(alHead(exts)), " collides with an internal symbol of the compiled object")))
	} else {
		return xaObjCheckExternCollisions(alTail(exts), defM)
	}
}

// Fail closed when an exported global name (export-c or lifecycle/main symbol, the keys of watch) is defined twice
// in a normalized x86-64 IR stream: an export colliding with an internal label would otherwise silently resolve to
// whichever definition the assembler saw last. Returns the updated seen map.
func xaObjX64CheckDupLabels(insts any, watch any, seen any) any {
	if (insts == nil) {
		return seen
	} else {
		ins := alHead(insts)
		if (pairp(ins) && (alHead(ins) == 0) && alHas(watch, nth(1, ins))) {
			lbl := nth(1, ins)
			if alHas(seen, lbl) {
				panic(alCat("FFI error: exported symbol ", alCat(alStr(lbl), " collides with an internal symbol")))
			} else {
				return xaObjX64CheckDupLabels(alTail(insts), watch, alPut(seen, lbl, true))
			}
		} else {
			return xaObjX64CheckDupLabels(alTail(insts), watch, seen)
		}
	}
}

// AArch64 twin of xa-obj-x64-check-dup-labels over `(lbl NAME)` code/data forms.
func xaObjA64CheckDupLabels(forms any, watch any, seen any) any {
	if (forms == nil) {
		return seen
	} else {
		f := alHead(forms)
		if (pairp(f) && alEq(alHead(f), alSym("lbl")) && alHas(watch, nth(1, f))) {
			lbl := nth(1, f)
			if alHas(seen, lbl) {
				panic(alCat("FFI error: exported symbol ", alCat(alStr(lbl), " collides with an internal symbol")))
			} else {
				return xaObjA64CheckDupLabels(alTail(forms), watch, alPut(seen, lbl, true))
			}
		} else {
			return xaObjA64CheckDupLabels(alTail(forms), watch, seen)
		}
	}
}

// Insert the car of every (label . offset) pair (relocated .bss buffers) into map m as a key mapped to t.
func xaObjPairKeySet(pairs any, m any) any {
	if (pairs == nil) {
		return m
	} else {
		return xaObjPairKeySet(alTail(pairs), alPut(m, alHead(alHead(pairs)), true))
	}
}

// Index every `(lbl NAME)` of an AArch64 code/data form list into map m.
func xaObjA64LabelSet(forms any, m any) any {
	if (forms == nil) {
		return m
	} else {
		f := alHead(forms)
		return xaObjA64LabelSet(
			alTail(forms),
			func() any { if (pairp(f) && alEq(alHead(f), alSym("lbl"))) { return alPut(m, nth(1, f), true) }; return m }(),
		)
	}
}

// Runtime roots the generated `xa_init_program` needs beyond the user module: `rt_cstr_to_num` parses BigInt literals
// (standalone or inside quoted constants), matching the `--out-elf` root rule.
func xaObjInitRtRoots(cmod any) any {
	if ((xaCmodXcmbigord(cmod) == nil) && (xaCmodXcmquos(cmod) == nil)) {
		return nil
	} else {
		return []any{"rt_cstr_to_num"}
	}
}

// Resolve an export-c alien-fn symbol to its mangled AIR function label from fn-lbl-map.
func xaObjResolveFnLbl(fname any, fnLblMap any) any {
	k := stringDowncase(alStr(fname))
	hit := xaSbGet(k, fnLblMap)
	if (hit == nil) {
		panic(alCat("xa-compile-air-obj: export-c function label not found: ", k))
	} else {
		return alHead(alTail(hit))
	}
}

// Pick standalone C main entry label ("xa-cli-main" or "main") from fn-lbl-map, or nil if none defined.
func xaObjPickEntryLbl(fnLblMap any) any {
	h1 := xaSbGet("xa-cli-main", fnLblMap)
	if (!(h1 == nil)) {
		return alHead(alTail(h1))
	} else {
		h2 := xaSbGet("main", fnLblMap)
		if (!(h2 == nil)) {
			return alHead(alTail(h2))
		} else {
			return nil
		}
	}
}

// Compile a list of AIR-L functions to x86-64 peepholed IR lists for target descriptor td, threading cmod.
// local
func xaObjX64CompileFnsTdLoop(funcs any, fnLblMap any, dataMap any, cmod any, raTgt any, td any, nogc any, acc any) any {
	if (funcs == nil) {
		return alCons(cmod, reverse(acc))
	} else {
		res := xaBeX64CompileFnTdNogc(alHead(funcs), fnLblMap, dataMap, cmod, nil, nil, raTgt, td, nogc)
		if alTruthy(xaAirErrP(res)) {
			panic(alTail(res))
		} else {
			pl := alTail(res)
			return xaObjX64CompileFnsTdLoop(
				alTail(funcs),
				fnLblMap,
				dataMap,
				xaCmodUpd(nth(1, pl), _code, nil),
				raTgt,
				td,
				nogc,
				alCons(xaPeepholeForMod(nth(0, pl), nth(1, pl)), acc),
			)
		}
	}
}

// Compile a list of AIR-L functions to x86-64 IR for td, threading module-wide nogc facts.
func xaObjX64CompileFnsTd(funcs any, fnLblMap any, dataMap any, cmod any, raTgt any, td any, acc any) any {
	return xaObjX64CompileFnsTdLoop(
		funcs,
		fnLblMap,
		dataMap,
		cmod,
		raTgt,
		td,
		xaBeX64ComputeNogcFns(funcs),
		acc,
	)
}

// Compile a list of AIR-L functions to x86-64 peepholed IR lists, threading cmod.
func xaObjX64CompileFns(funcs any, fnLblMap any, dataMap any, cmod any, acc any) any {
	return xaObjX64CompileFnsTd(funcs, fnLblMap, dataMap, cmod, xaAirRaTargetX64(), nil, acc)
}

// Flatten a list of IR instruction lists into one forward IR list tail-recursively.
func xaObjFlattenIrsRev(irs any, acc any) any {
	if (irs == nil) {
		return reverse(acc)
	} else {
		return xaObjFlattenIrsRev(alTail(irs), xaRevPrepend(alHead(irs), acc))
	}
}

// Emit x86-64 export-c trampolines for all exports using resolved AIR function labels from fn-lbl-map and target td.
func xaObjX64EmitTrampsTd(exps any, libPfx any, td any, fnLblMap any, acc any) any {
	if (exps == nil) {
		return xaObjFlattenIrsRev(reverse(acc), nil)
	} else {
		d := alHead(exps)
		flbl := xaObjResolveFnLbl(xaFfiExpAlienFn(d), fnLblMap)
		tir := xaBeX64EmitExportCTrampLblTd(d, libPfx, flbl, td)
		return xaObjX64EmitTrampsTd(alTail(exps), libPfx, td, fnLblMap, alCons(tir, acc))
	}
}

// Emit x86-64 export-c trampolines for all exports using resolved AIR function labels from fn-lbl-map.
func xaObjX64EmitTramps(exps any, libPfx any, fnLblMap any, acc any) any {
	return xaObjX64EmitTrampsTd(exps, libPfx, nil, fnLblMap, acc)
}

// Emit a GC-scannable 2-root prologue for tc-r15 mode (pushing tagged nil in slot -32 to preserve -40-slot*8 offsets).
// A frame needing more GC slots than the walkers scan fails the compile (`xa-frame-slots-check`).
func xaObjX64ProR15(nslots any, acc any) any {
	_n := xaFrameSlotsCheck(nslots)
	buf := xaAsm(acc, push(5))
	buf_2 := xaAsm(buf, movRr(5, 4))
	buf_3 := xaAsm(buf_2, pushI(nslots))
	buf_4 := xaAsm(buf_3, push(3))
	buf_5 := xaAsm(buf_4, push(14))
	buf_6 := xaAsm(buf_5, pushI(7))
	return xaRtProSlots((nslots - 3), buf_6)
}

// Emit a 2-root epilogue for tc-r15 mode restoring r14/rbx/rsp/rbp without touching r15.
func xaObjX64EpiR15(acc any) any {
	return xaAsm(acc, movRm(14, 5, -24), movRm(3, 5, -16), movRr(4, 5), pop(5), ret())
}

// Emit x86-64 xa_init_program IR list for relocatable object builds with optional tc-r15 2-root mode.
func xaObjX64InitProgramIrOpts(cmod any, topFn any, tcR15P any) any {
	initregs := func() any { if alTruthy(tcR15P) { return []any{3, 14} }; return []any{3, 14, 15} }()
	ctx0 := makeXaFnctx("", "", nil, nil, 0, 0, nil, nil, nil, nil, nil, initregs, 0, nil)
	qmod0 := xaCmodUpd(cmod, _code, nil, _cold, nil)
	rquos := reverse(xaCmodXcmquos(qmod0))
	rq := xaInitQuotesLoop(rquos, ctx0, qmod0)
	ctx2 := alHead(rq)
	qmod1 := alTail(rq)
	quocode := reverse(xaCmodXcmcode(qmod1))
	smod2 := xaCmodUpd(qmod1, _code, nil)
	objpfx := xaCmodXcmobjpfx(smod2)
	nslots0 := (3 + xaFnctxXfcmaxslot(ctx2))
	nslots := func() any { if ((nslots0 & 1) == 0) { return alWrap((nslots0 + 1)) }; return nslots0 }()
	buf := xaAsm(nil, label("xa_init_program"))
	buf_2 := func() any { if alTruthy(tcR15P) { return xaObjX64ProR15(nslots, buf) }; return xaRtProWith(nslots, 0, buf) }()
	buf_3 := xaInitSymsBuf(reverse(xaCmodXcmsymord(smod2)), objpfx, buf_2)
	buf_4 := xaInitBigsBuf(reverse(xaCmodXcmbigord(smod2)), objpfx, buf_3)
	buf_5 := xaRevPrepend(quocode, buf_4)
	buf_6 := xaAsm(buf_5, call("rt_freeze_const_globals"))
	topcode := func() any { if (xaCmodXcmtops(smod2) == nil) { return nil }; return xaAsm(nil, call(alCat("xfn_", topFn))) }()
	tpr := xaEmitInitTopcode(topcode, true, smod2, buf_6)
	smod2b := alTail(tpr)
	buf_7 := func() any { if alTruthy(tcR15P) { return xaObjX64EpiR15(alHead(tpr)) }; return xaRtEpiOnto(alHead(tpr)) }()
	opt := xaPeepholeForMod(reverse(buf_7), smod2b)
	return alCons(xaCmodUpd(smod2b, _code, nil), opt)
}

// Emit x86-64 xa_init_program IR list for relocatable object builds, returning (cmod . ir-list).
func xaObjX64InitProgramIr(cmod any, topFn any) any {
	return xaObjX64InitProgramIrOpts(cmod, topFn, nil)
}

// Index all defined labels in normalized x86-64 IR into a map.
func xaObjX64CollectDefs(insts any, m any) any {
	if (insts == nil) {
		return m
	} else {
		ins := alHead(insts)
		if (pairp(ins) && (alHead(ins) == 0)) {
			return xaObjX64CollectDefs(alTail(insts), alPut(m, nth(1, ins), true))
		} else {
			return xaObjX64CollectDefs(alTail(insts), m)
		}
	}
}

// Scan normalized x86-64 code IR for external undefined symbol references not in def-m.
func xaObjX64CollectExts(insts any, defM any, seen any, acc any) any {
	if (insts == nil) {
		return reverse(acc)
	} else {
		ins := alHead(insts)
		op := func() any { if pairp(ins) { return alHead(ins) }; return -1 }()
		lbl := func() any {
			if ((op == 7) || (op == 9)) {
				return nth(1, ins)
			} else if ((op == 15) || (op == 16)) {
				return nth(2, ins)
			} else if (op == 17) {
				return nth(1, ins)
			} else {
				return nil
			}
		}()
		if (stringp(lbl) && (alGet(defM, lbl) == nil) && (alGet(seen, lbl) == nil)) {
			return xaObjX64CollectExts(alTail(insts), defM, alPut(seen, lbl, true), alCons(lbl, acc))
		} else {
			return xaObjX64CollectExts(alTail(insts), defM, seen, acc)
		}
	}
}

// Compile a list of AIR-L functions to AArch64 IR lists for tgt-desc, threading cmod.
func xaObjA64CompileFns(funcs any, fnLblMap any, dataMap any, cmod any, raTgt any, acc any) any {
	if (funcs == nil) {
		return alCons(cmod, reverse(acc))
	} else {
		res := xaBeA64CompileFnWithTgt(alHead(funcs), fnLblMap, dataMap, cmod, nil, nil, raTgt)
		if alTruthy(xaAirErrP(res)) {
			panic(alTail(res))
		} else {
			pl := alTail(res)
			ir := nth(0, pl)
			ncmod := xaBeA64CmodResetCode(nth(1, pl))
			return xaObjA64CompileFns(alTail(funcs), fnLblMap, dataMap, ncmod, raTgt, alCons(ir, acc))
		}
	}
}

// Emit AArch64 export-c trampolines, optionally replacing the entry with a verified leaf.
func xaObjA64EmitTrampsIndexed(exps any, libPfx any, tgtDesc any, fnLblMap any, libP any, idx any, lseP any, acc any) any {
	if (exps == nil) {
		return xaObjFlattenIrsRev(reverse(acc), nil)
	} else {
		d := alHead(exps)
		flbl := xaObjResolveFnLbl(xaFfiExpAlienFn(d), fnLblMap)
		tir := xaBeA64EmitExportCTrampLblOptsLse(d, libPfx, tgtDesc, flbl, libP, lseP)
		return xaObjA64EmitTrampsIndexed(
			alTail(exps),
			libPfx,
			tgtDesc,
			fnLblMap,
			libP,
			idx,
			lseP,
			alCons(xaBeA64LeafTramp(d, flbl, idx, tir), acc),
		)
	}
}

// Preserve the general entry at call sites without matched AIR and MIR bodies.
func xaObjA64EmitTrampsOpts(exps any, libPfx any, tgtDesc any, fnLblMap any, libP any, acc any) any {
	return xaObjA64EmitTrampsIndexed(
		exps,
		libPfx,
		tgtDesc,
		fnLblMap,
		libP,
		nil,
		((!(tgtDesc == nil)) &&
			(alEqual(xaTgtOs(tgtDesc), "darwin") || alEqual(xaTgtOs(tgtDesc), "ios-sim"))),
		acc,
	)
}

// Emit AArch64 export-c trampolines for all exports using resolved AIR function labels from fn-lbl-map.
func xaObjA64EmitTramps(exps any, libPfx any, tgtDesc any, fnLblMap any, acc any) any {
	return xaObjA64EmitTrampsOpts(exps, libPfx, tgtDesc, fnLblMap, true, acc)
}

// Report whether an AIR function list defines the routine named nm (used to detect the Apple pthread trampoline
// placeholder that the runtime shaker kept because rt_pal_thread_spawn_tc is reachable).
func xaObjA64HasFnP(fns any, nm any) any {
	if (fns == nil) {
		return nil
	} else if alEqual(xaAirFnName(alHead(fns)), nm) {
		return true
	} else {
		return xaObjA64HasFnP(alTail(fns), nm)
	}
}

// Apple and Android objects (pthread-p): replace the fail-closed AIR rt_pal_pthread_trampoline placeholder with the
// machine-level trampoline (x28/x27/x26 setup, terminated frame chain, [tc+192] release store, zero TPIDR_EL0 writes).
// Returns (rt-fns . extra-tramp-ir); objects that never start a thread keep their runtime list and get no extra IR.
func xaObjA64ApplePthreadSwap(pthreadP any, fns any) any {
	if (alTruthy(pthreadP) && alTruthy(xaObjA64HasFnP(fns, "rt_pal_pthread_trampoline"))) {
		return alCons(xaAirRtPalDropFallbackTramp(fns, nil), xaAirRtPalA64PthreadTrampIr())
	} else {
		return alCons(fns, nil)
	}
}

// x86-64 Android (tc-r15) objects: replace the fail-closed AIR rt_pal_pthread_trampoline placeholder with the
// machine-level tc-r15 trampoline (r15/r12/r13 setup, terminated frame, [tc+192] store, zero %gs/arch_prctl).
// Returns (rt-fns . extra-tramp-ir); other x86-64 objects keep their runtime list unchanged and get no extra IR.
func xaObjX64AndroidPthreadSwap(androidP any, fns any) any {
	if (alTruthy(androidP) && alTruthy(xaObjA64HasFnP(fns, "rt_pal_pthread_trampoline"))) {
		return alCons(xaAirRtPalDropFallbackTramp(fns, nil), xaAirRtPalX64PthreadTrampIr())
	} else {
		return alCons(fns, nil)
	}
}

// Add the runtime routines the Darwin C main (xa-be-a64-emit-darwin-main) calls beyond the stock --out-obj roots
// (rt_sigaction_ign_pipe) to roots for Apple executables; libraries and non-Apple objects keep roots unchanged.
func xaObjA64DarwinMainRoots(appleP any, libP any, roots any) any {
	if (alTruthy(appleP) && (!alTruthy(libP))) {
		return alCons("rt_sigaction_ign_pipe", roots)
	} else {
		return roots
	}
}

// Strip Linux-only rt_clone_thread (containing svc 0 and msr-tpidr) from xa-be-a64-tramp-core-ir on Apple targets.
func xaObjA64StripCloneLoop(ir any, acc any) any {
	if (ir == nil) {
		return reverse(acc)
	} else if alEqual(alHead(ir), []any{alSym("lbl"), "rt_clone_thread"}) {
		return reverse(alCons([]any{alSym("ret")}, alCons([]any{alSym("movn"), 0, 0, 0}, alCons([]any{alSym("lbl"), "rt_clone_thread"}, acc))))
	} else {
		return xaObjA64StripCloneLoop(alTail(ir), alCons(alHead(ir), acc))
	}
}

// Return AArch64 runtime trampolines without Linux _start; strip-clone-p (Apple, Android) replaces rt_clone_thread with
// a -1 stub (zero svc on Apple, no TPIDR_EL0 write on Android). ffi-p selects the try trampoline that also unwinds
// c-str FFI buffers when a try catches a trap.
func xaObjA64RtTramps(stripCloneP any, ffiP any) any {
	core := func() any { if alTruthy(stripCloneP) { return xaObjA64StripCloneLoop(xaBeA64TrampCoreIr(), nil) }; return xaBeA64TrampCoreIr() }()
	return xaAppendFast(core, xaAppendFast(xaBeA64TrampTryIrOpts(ffiP), xaBeA64TrampSbIr()))
}

// Convert frozen callback param descriptors `(name ty)` to dotted `(name . ty)` pairs for x86-64 trampolines.
func xaObjNormCbParamsLoop(ps any, acc any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		p := alHead(ps)
		pair := func() any {
			if (!pairp(p)) {
				return alCons("a", p)
			} else if (pairp(alTail(p)) && (alTail(alTail(p)) == nil)) {
				return alCons(alHead(p), alHead(alTail(p)))
			} else {
				return p
			}
		}()
		return xaObjNormCbParamsLoop(alTail(ps), alCons(pair, acc))
	}
}

// Normalize frozen `xa-ffi-collect-callbacks` descriptors so `xa-be-x64-emit-callback-tramps` receives `(name . ty)` params.
func xaObjNormCbsForX64Loop(cbs any, acc any) any {
	if (cbs == nil) {
		return reverse(acc)
	} else {
		cb := alHead(cbs)
		return xaObjNormCbsForX64Loop(
			alTail(cbs),
			alCons([]any{nth(0, cb), nth(1, cb), xaObjNormCbParamsLoop(nth(2, cb), nil), nth(3, cb)}, acc),
		)
	}
}

// Return t when a standalone (non --lib) object defines export-c or ffi-callback entries needing the main-TC anchor.
func xaObjSaAnchorP(libP any, exps any, cbs any) any {
	return ((!alTruthy(libP)) && (pairp(exps) || pairp(cbs)))
}

// Return ir with the instruction list ins spliced right after the first instruction equal to pat (error if absent).
func xaObjIrInsertAfter(ir any, pat any, ins any, acc any) any {
	if (ir == nil) {
		panic("xa-obj-ir-insert-after: anchor instruction not found")
	} else if alEqual(alHead(ir), pat) {
		return xaRevPrepend(alCons(alHead(ir), acc), xaAppendFast(ins, alTail(ir)))
	} else {
		return xaObjIrInsertAfter(alTail(ir), pat, ins, alCons(alHead(ir), acc))
	}
}

// Emit minimal standalone `rt_lib_enter` stub for x86-64 non-`--lib` objects that define export-c or callback entries.
// SysV reads the runtime-owned gs:[0]; tc-r15/Win64 return rt_sa_main_tc only when rsp lies inside the registered
// main-thread stack [TC[504] - 64 KiB, rt_sa_main_sp_hi) and 0 otherwise (never trusts the caller's callee-saved r15).
func xaObjX64StandaloneCbEnterIr(tcR15P any) any {
	if alTruthy(tcR15P) {
		return []any{
			[]any{0, "rt_lib_enter"},
			[]any{16, 0, "rt_sa_main_tc"},
			[]any{10, 0, 0},
			[]any{5, "e", ".Lrt_sa_enter_fail"},
			[]any{16, 1, "rt_sa_main_sp_hi"},
			[]any{22, 4, 1},
			[]any{5, "ae", ".Lrt_sa_enter_fail"},
			[]any{2, 1, 0, 504},
			[]any{12, 1, 65536},
			[]any{5, "b", ".Lrt_sa_enter_ok"},
			[]any{22, 4, 1},
			[]any{5, "b", ".Lrt_sa_enter_fail"},
			[]any{0, ".Lrt_sa_enter_ok"},
			[]any{21},
			[]any{0, ".Lrt_sa_enter_fail"},
			[]any{4, 0, 0},
			[]any{21},
		}
	} else {
		return []any{[]any{0, "rt_lib_enter"}, []any{70, 0, 0}, []any{1, 2, 0}, []any{21}}
	}
}

// Zero-initialized 8-byte-aligned standalone main-TC anchor slots (x86-64 IR data forms).
func xaObjX64SaAnchorData() any {
	return []any{
		[]any{50},
		[]any{0, "rt_sa_main_tc"},
		[]any{46, 0},
		[]any{0, "rt_sa_main_sp_hi"},
		[]any{46, 0},
	}
}

// Zero-initialized 8-byte-aligned standalone main-TC anchor slots (AArch64 data forms).
func xaObjA64SaAnchorData() any {
	return []any{
		[]any{alSym("align8")},
		[]any{alSym("lbl"), "rt_sa_main_tc"},
		[]any{alSym("u64"), 0},
		[]any{alSym("lbl"), "rt_sa_main_sp_hi"},
		[]any{alSym("u64"), 0},
	}
}

// Register the main TC (r15) and the C main frame rsp as the standalone anchor right after rt_init_main_tc (tc-r15/Win64).
func xaObjX64SaAnchorMain(mainIr any) any {
	return xaObjIrInsertAfter(
		mainIr,
		[]any{9, "rt_init_main_tc"},
		[]any{[]any{17, "rt_sa_main_tc", 15}, []any{17, "rt_sa_main_sp_hi", 4}},
		nil,
	)
}

// Register the main TC (x28) and the C main frame sp as the standalone anchor right after rt_init_main_tc (AArch64).
func xaObjA64SaAnchorMain(mainIr any) any {
	return xaObjIrInsertAfter(
		mainIr,
		[]any{alSym("bl"), "rt_init_main_tc"},
		[]any{
			[]any{alSym("adr-str-x"), 28, 16, "rt_sa_main_tc"},
			[]any{alSym("add-i"), 17, 31, 0},
			[]any{alSym("adr-str-x"), 17, 16, "rt_sa_main_sp_hi"},
		},
		nil,
	)
}

// Emit x86-64 relocatable ELF64 or PE/COFF .obj bytes from prepared cmod, user lmod, and target options.
func xaObjFinishX64(cmod0 any, lmod any, topFn any, fnLblMap any, dataMap any, libP any, libPfx any, exps any, exts any, tgtDesc any, nurseryBytes any) any {
	tcR15P := alAnd((!(tgtDesc == nil)), func() any { return xaTgtTcR15P(tgtDesc) })
	win64P := alAnd((!(tgtDesc == nil)), func() any { return xaTgtWin64AbiP(tgtDesc) })
	raTgt := xaAirRaTargetForX64Td(tgtDesc)
	bcloTbl := xaAirRtBcloTable()
	bcloRefs0 := xaAirRtCollectBcloRefs(lmod, cmod0)
	bcloFlbls := xaBeA64CollectBcloFlbls(bcloRefs0, bcloTbl, nil)
	cbs := xaFfiCollectCallbacks(cmod0)
	hasFfi := ((!(exps == nil)) || (!(exts == nil)) || (!(cbs == nil)))
	extraRoots := xaObjRtRootsFor(cmod0, libP, hasFfi, bcloFlbls)
	rtPr := xaAirRtShakenModAndLblMapOpts(tgtDesc, lmod, extraRoots, nil)
	rtMod := alHead(rtPr)
	rtLblMap := alTail(rtPr)
	bcloRefs1 := xaAirM4bMergeBclos(bcloRefs0, xaAirRtCollectBcloRefs(rtMod, cmod0))
	rtModData := xaAirModData(rtMod)
	rtDm := xaAirBuildDataMapLoop(rtModData, map[any]any{})
	cmod1 := cmod0
	ur := xaObjX64CompileFnsTd(xaAirModFuncs(lmod), fnLblMap, dataMap, cmod1, raTgt, tgtDesc, nil)
	cmod2 := alHead(ur)
	uIrs := alTail(ur)
	pswap := xaObjX64AndroidPthreadSwap(
		alAnd((!(tgtDesc == nil)), func() any { return xaTgtAndroidP(tgtDesc) }),
		xaAirModFuncs(rtMod),
	)
	rr := xaObjX64CompileFnsTd(alHead(pswap), rtLblMap, rtDm, cmod2, raTgt, tgtDesc, nil)
	cmod3 := alHead(rr)
	rtIrs := alTail(rr)
	ipr := xaObjX64InitProgramIrOpts(cmod3, topFn, tcR15P)
	modf := alHead(ipr)
	initIr := alTail(ipr)
	bcloRefs := xaAirM4bMergeBclos(bcloRefs1, xaAirRtCollectBcloRefs(nil, modf))
	t0 := xaAirM4bTrampCloIrOpts(nil, tcR15P)
	t1 := xaAirM4bTrampTryUnwindIrTd(t0, tcR15P, alOr(libP, func() any { return hasFfi }))
	t2 := xaAirM4bTrampParSbIrTd(
		t1,
		tcR15P,
		alAnd((!(tgtDesc == nil)), func() any { return xaTgtAndroidP(tgtDesc) }),
	)
	trampIr := xaAppendFast(reverse(xaAirM4bTrampShaniIr(t2)), alTail(pswap))
	expIr := xaBeX64EmitExportCTrampsTd(exps, libPfx, tgtDesc, fnLblMap, libP, xaAirModFuncs(lmod), uIrs)
	cbIr := xaBeX64EmitCallbackTramps(xaObjNormCbsForX64Loop(cbs, nil), tgtDesc, fnLblMap)
	saP := xaObjSaAnchorP(libP, exps, cbs)
	saSlotsP := alAnd(saP, func() any { return alOr(tcR15P, func() any { return win64P }) })
	cbEnterIr := func() any { if alTruthy(saP) { return xaObjX64StandaloneCbEnterIr(alOr(tcR15P, func() any { return win64P })) }; return nil }()
	mainIr0 := func() any { if alTruthy(libP) { return nil }; return xaBeX64EmitX64CMainTd(xaObjPickEntryLbl(fnLblMap), tgtDesc, nurseryBytes) }()
	entryIr := func() any {
		if alTruthy(libP) {
			return xaBeX64EmitLibLifecycleWrappersTd(libPfx, tgtDesc)
		} else if alTruthy(saSlotsP) {
			return xaObjX64SaAnchorMain(mainIr0)
		} else {
			return mainIr0
		}
	}()
	codeAll := xaObjFlattenIrsRev(
		[]any{
			entryIr,
			cbEnterIr,
			expIr,
			cbIr,
			trampIr,
			func() any { if (alTruthy(tcR15P) || alTruthy(win64P)) { return nil }; return xaBeX64EmitPthreadStartTramp() }(),
			xaObjFlattenIrsRev(rtIrs, nil),
			xaObjFlattenIrsRev(uIrs, nil),
			initIr,
		},
		nil,
	)
	rtSplit := xaRtBssSplit(
		xaAppendFast(xaAirM4bRtDataOpts(bcloRefs, nil), xaAirM4bRtDataPalFor(tgtDesc)),
		0,
		49,
	)
	rtBssLabels := alTail(alTail(rtSplit))
	udata0 := xaBuildUserDataPooled(modf)
	udata := func() any { if alTruthy(saSlotsP) { return xaAppendFast(udata0, xaObjX64SaAnchorData()) }; return udata0 }()
	ncode := xaNormInsts(codeAll)
	ndata := xaNormInsts(xaAppendFast(alHead(rtSplit), udata))
	watch := xaObjStrSetLoop(
		func() any { if alTruthy(libP) { return xaFfiLifecycleNames(libPfx) }; return []any{"main"} }(),
		xaObjStrSetLoop(xaObjExportCSyms(exps, nil), map[any]any{}),
	)
	_dup := xaObjX64CheckDupLabels(ndata, watch, xaObjX64CheckDupLabels(ncode, watch, map[any]any{}))
	defM := func() any {
		__th_1 := alPut(map[any]any{}, "xa_bss_base", true)
		__th_2 := xaRtBssBindLabels(rtBssLabels, 0, __th_1)
		__th_3 := xaObjX64CollectDefs(ncode, __th_2)
		return xaObjX64CollectDefs(ndata, __th_3)
	}()
	_xcol := xaObjCheckExternCollisions(exts, defM)
	extSyms := xaObjX64CollectExts(ncode, defM, map[any]any{}, nil)
	_xchk := xaObjCheckExts(extSyms, xaObjAllowedExtsTd(exts, tgtDesc))
	expCsyms := xaObjExportCSyms(exps, nil)
	gdefs := func() any { if alTruthy(libP) { return xaAppendFast(xaFfiLifecycleNames(libPfx), expCsyms) }; return alCons("main", expCsyms) }()
	bopts := []any{
		alCons(alSym("lib-p"), libP),
		alCons(alSym("lib-pfx"), func() any { if stringp(libPfx) { return libPfx }; return "" }()),
		alCons(alSym("rt-bss-labels"), rtBssLabels),
		alCons(alSym("tc-r15"), tcR15P),
		alCons(alSym("win64"), win64P),
		alCons(alSym("target"), tgtDesc),
	}
	bundle := xaEmitX64ObjBundleOpts(ncode, ndata, alHead(alTail(rtSplit)), gdefs, extSyms, bopts)
	if ((!(tgtDesc == nil)) && alTruthy(xaTgtCoffP(tgtDesc))) {
		return xaObjCoffEmit(bundle)
	} else {
		return xaObjElfEmit(bundle)
	}
}

// Shaker roots for a JIT host object: the JIT CLI entry points, every `rt_jit_symtab` candidate and the target of
// every builtin closure (all `rt_clo_*` are emitted), so JIT-compiled units, which link against the host runtime by
// name, find the full runtime, matching the `--out-elf` JIT build.
func xaObjA64JitRoots(usesJitP any, roots any) any {
	if alTruthy(usesJitP) {
		bcloTbl := xaAirRtBcloTable()
		return alCons("rt_sandbox_worker_main", alCons("rt_w2s_jit_cli_exec", alCons("rt_w2s_jit_cli_cleanup", xaBeA64CollectBcloFlbls(mapKeys(bcloTbl), bcloTbl, xaRevPrepend(xaAirRtJitSyms(), roots)))))
	} else {
		return roots
	}
}

// Add the labels of every IR list in `irs` to a membership map.
func xaObjA64IrsLabelSet(irs any, m any) any {
	if (irs == nil) {
		return m
	} else {
		return xaObjA64IrsLabelSet(alTail(irs), xaObjA64LabelSet(alHead(irs), m))
	}
}

// `rt_jit_symtab` entries for a JIT host object: every JIT candidate symbol defined by the runtime trampolines, runtime
// code, runtime data or .bss (the `--out-elf` rule), or nil for non-JIT objects, which keep the empty `(0, 0)` table.
func xaObjA64JitSyms(usesJitP any, rtLblMap any, trampIr any, rtIrs any, rtData0 any) any {
	if alTruthy(usesJitP) {
		defLbls := func() any {
			__th_1 := alPut(map[any]any{}, "xa_bss_base", true)
			__th_2 := xaObjA64LabelSet(trampIr, __th_1)
			__th_3 := xaObjA64IrsLabelSet(rtIrs, __th_2)
			return xaObjA64LabelSet(rtData0, __th_3)
		}()
		return xaAirRtFilterDefinedSyms(xaAirRtJitSymsFrom(rtLblMap), defLbls, nil)
	} else {
		return nil
	}
}

// Emit AArch64 relocatable ELF64 or Apple Mach-O .o bytes from prepared cmod, user lmod, and target options.
func xaObjFinishA64(cmod0 any, lmod any, topFn any, fnLblMap any, dataMap any, libP any, libPfx any, minos any, sdk any, exps any, exts any, tgtDesc any, nurseryBytes any) any {
	appleP := xaTgtAppleP(tgtDesc)
	bcloTbl := xaAirRtBcloTable()
	bcloRefs0 := xaAirRtCollectBcloRefs(lmod, cmod0)
	bcloFlbls := xaBeA64CollectBcloFlbls(bcloRefs0, bcloTbl, nil)
	cbs := xaFfiCollectCallbacks(cmod0)
	hasFfi := ((!(exps == nil)) || (!(exts == nil)) || (!(cbs == nil)))
	usesJitP := xaAirM4bModUsesJitP(lmod, bcloRefs0)
	extraRoots := xaObjA64JitRoots(
		usesJitP,
		xaObjA64DarwinMainRoots(appleP, libP, xaObjRtRootsFor(cmod0, libP, hasFfi, bcloFlbls)),
	)
	rtPr := xaAirRtShakenModAndLblMapOpts(tgtDesc, lmod, extraRoots, nil)
	rtMod := alHead(rtPr)
	rtLblMap := alTail(rtPr)
	bcloRefs1 := xaBeA64MergeBclos(bcloRefs0, xaAirRtCollectBcloRefs(rtMod, cmod0))
	rtModData := xaAirModData(rtMod)
	rtDm := xaBeA64BuildDataMapLoop(rtModData, map[any]any{})
	cmod1 := cmod0
	raTgt := xaAirRaTargetA64()
	ur := xaObjA64CompileFns(xaAirModFuncs(lmod), fnLblMap, dataMap, cmod1, raTgt, nil)
	cmod2 := alHead(ur)
	uIrs := alTail(ur)
	pswap := xaObjA64ApplePthreadSwap(
		alOr(appleP, func() any { return xaTgtAndroidP(tgtDesc) }),
		xaAirModFuncs(rtMod),
	)
	rr := xaObjA64CompileFns(alHead(pswap), rtLblMap, rtDm, cmod2, raTgt, nil)
	cmod3 := alHead(rr)
	rtIrs := alTail(rr)
	ipr := xaBeA64InitProgramIr(cmod3, topFn, fnLblMap)
	modf := alHead(ipr)
	initIr := alTail(ipr)
	bcloRefs := func() any { if alTruthy(usesJitP) { return mapKeys(bcloTbl) }; return xaBeA64MergeBclos(bcloRefs1, xaAirRtCollectBcloRefs(nil, modf)) }()
	trampIr := xaAppendFast(
		xaObjA64RtTramps(
			alOr(appleP, func() any { return xaTgtAndroidP(tgtDesc) }),
			alOr(libP, func() any { return hasFfi }),
		),
		alTail(pswap),
	)
	expIdx := func() any { if (alTruthy(libP) && pairp(exps)) { return xaBeA64LeafIndex(xaAirModFuncs(lmod), uIrs, map[any]any{}) }; return nil }()
	expIr := xaObjA64EmitTrampsIndexed(
		exps,
		libPfx,
		tgtDesc,
		fnLblMap,
		libP,
		expIdx,
		xaBeA64UseLseP(cmod0),
		nil,
	)
	cbIr := xaBeA64EmitCallbackTrampsLse(cbs, libP, tgtDesc, fnLblMap, xaBeA64UseLseP(cmod0))
	saP := xaObjSaAnchorP(libP, exps, cbs)
	mainIr0 := func() any {
		if alTruthy(libP) {
			return nil
		} else if alTruthy(appleP) {
			return xaBeA64EmitDarwinMainSized(xaObjPickEntryLbl(fnLblMap), tgtDesc, nurseryBytes)
		} else {
			return xaBeA64EmitLinuxCMain(xaObjPickEntryLbl(fnLblMap), nurseryBytes)
		}
	}()
	entryIr := func() any {
		if alTruthy(libP) {
			return xaBeA64EmitLibLifecycleWrappers(libPfx)
		} else if alTruthy(saP) {
			return xaObjA64SaAnchorMain(mainIr0)
		} else {
			return mainIr0
		}
	}()
	codeAll := xaObjFlattenIrsRev(
		[]any{
			entryIr,
			expIr,
			cbIr,
			trampIr,
			func() any { if alTruthy(appleP) { return nil }; return xaBeA64EmitPthreadStartTramp() }(),
			xaObjFlattenIrsRev(rtIrs, nil),
			xaObjFlattenIrsRev(uIrs, nil),
			initIr,
		},
		nil,
	)
	udata0 := xaBeA64X86dataToA64Loop(xaBuildUserDataPooled(modf), nil)
	udata := func() any { if alTruthy(saP) { return xaAppendFast(udata0, xaObjA64SaAnchorData()) }; return udata0 }()
	rtDataPal := xaBeA64RtDataPal(appleP)
	jitSyms := xaObjA64JitSyms(
		usesJitP,
		rtLblMap,
		trampIr,
		rtIrs,
		xaAppendFast(xaBeA64RtDataForOpts(bcloRefs, nil), rtDataPal),
	)
	rtSplit := xaRtBssSplit(
		xaAppendFast(xaBeA64RtDataForOpts(bcloRefs, jitSyms), rtDataPal),
		alSym("lbl"),
		alSym("zeros"),
	)
	dataAll := xaAppendFast(alHead(rtSplit), udata)
	expCsyms := xaObjExportCSyms(exps, nil)
	gdefs := func() any { if alTruthy(libP) { return xaAppendFast(xaFfiLifecycleNames(libPfx), expCsyms) }; return alCons("main", expCsyms) }()
	watch := xaObjStrSetLoop(gdefs, map[any]any{})
	_dup := xaObjA64CheckDupLabels(dataAll, watch, xaObjA64CheckDupLabels(codeAll, watch, map[any]any{}))
	_xcol := xaObjCheckExternCollisions(
		exts,
		xaObjA64LabelSet(
			dataAll,
			xaObjA64LabelSet(codeAll, xaObjPairKeySet(alTail(alTail(rtSplit)), map[any]any{})),
		),
	)
	opts := []any{
		alCons(alSym("lib-p"), libP),
		alCons(alSym("lib-pfx"), func() any { if stringp(libPfx) { return libPfx }; return "" }()),
		alCons(alSym("minos"), xaObjParseVer(minos)),
		alCons(alSym("sdk"), xaObjParseVer(sdk)),
		alCons(alSym("bss-lbls"), alTail(alTail(rtSplit))),
	}
	bundle := xaBeA64EmitObjBundle(codeAll, dataAll, alHead(alTail(rtSplit)), gdefs, nil, tgtDesc, opts)
	_xchk := xaObjCheckExts(xaObjBExts(bundle), xaObjAllowedExtsTd(exts, tgtDesc))
	if alTruthy(appleP) {
		return xaObjMachoEmit(bundle)
	} else {
		return xaObjElfEmit(bundle)
	}
}

// Find the last '/' index in path string s, or -1 if none.
func xaObjLastSlashLoop(s any, i any, last any) any {
	if (i >= alLen(s)) {
		return last
	} else {
		return xaObjLastSlashLoop(
			s,
			alWrap((i + 1)),
			func() any { if (alAt(s, i) == 47) { return i }; return last }(),
		)
	}
}

// Return the filename basename component of a POSIX path.
func xaObjPathBasename(p any) any {
	idx := xaObjLastSlashLoop(p, 0, -1)
	if (idx < 0) {
		return p
	} else {
		return alSub(p, alWrap((idx + 1)), alLen(p))
	}
}

// Strip trailing underscores from an identifier string for Clang module naming.
func xaObjStripTrailUs(s any) any {
	n := alLen(s)
	if ((n > 0) && (alAt(s, alWrap((n - 1))) == 95)) {
		return xaObjStripTrailUs(alSub(s, 0, alWrap((n - 1))))
	} else {
		return s
	}
}

// Sanitize a filename stem into a valid Clang/Swift module identifier.
func xaObjSanitizeModnameLoop(s any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		c := alAt(s, i)
		if (c == 46) {
			return acc
		} else if (((c >= 65) && (c <= 90)) || ((c >= 97) && (c <= 122)) || ((c >= 48) && (c <= 57)) || (c == 95)) {
			return xaObjSanitizeModnameLoop(s, alWrap((i + 1)), n, alCat(acc, alSub(s, i, alWrap((i + 1)))))
		} else {
			return xaObjSanitizeModnameLoop(s, alWrap((i + 1)), n, alCat(acc, "_"))
		}
	}
}

// Split a POSIX path into its non-empty, non-"." components (acc is the reversed component list so far).
func xaObjPathCompsLoop(p any, i any, seg any, acc any) any {
	if (i >= alLen(p)) {
		c := alSub(p, seg, i)
		return reverse(func() any { if ((alLen(c) == 0) || alEqual(c, ".")) { return acc }; return alCons(c, acc) }())
	} else if (alAt(p, i) == 47) {
		c := alSub(p, seg, i)
		return xaObjPathCompsLoop(
			p,
			alWrap((i + 1)),
			alWrap((i + 1)),
			func() any { if ((alLen(c) == 0) || alEqual(c, ".")) { return acc }; return alCons(c, acc) }(),
		)
	} else {
		return xaObjPathCompsLoop(p, alWrap((i + 1)), seg, acc)
	}
}

// Drop the common leading components of two component lists, returning (rest-a . rest-b).
func xaObjDropCommon(a any, b any) any {
	if (pairp(a) && pairp(b) && alEqual(alHead(a), alHead(b))) {
		return xaObjDropCommon(alTail(a), alTail(b))
	} else {
		return alCons(a, b)
	}
}

// Prepend one "../" per remaining modulemap-directory component onto the header suffix.
func xaObjDotdotLoop(n any, acc any) any {
	if (n <= 0) {
		return acc
	} else {
		return xaObjDotdotLoop(alWrap((n - 1)), alCat("../", acc))
	}
}

// Join path components with "/".
func xaObjJoinComps(cs any, acc any) any {
	if (cs == nil) {
		return acc
	} else if (alLen(acc) == 0) {
		return xaObjJoinComps(alTail(cs), alHead(cs))
	} else {
		return xaObjJoinComps(alTail(cs), alCat(acc, alCat("/", alHead(cs))))
	}
}

// Return t when string s starts with "/".
func xaObjAbsPathP(s any) any {
	return ((alLen(s) > 0) && (alAt(s, 0) == 47))
}

// Resolve "." and ".." components lexically (".." above the root stays at the root); returns the normalized list.
func xaObjNormDotsLoop(cs any, acc any) any {
	if (cs == nil) {
		return reverse(acc)
	} else if alEqual(alHead(cs), "..") {
		return xaObjNormDotsLoop(alTail(cs), func() any { if pairp(acc) { return alTail(acc) }; return acc }())
	} else {
		return xaObjNormDotsLoop(alTail(cs), alCons(alHead(cs), acc))
	}
}

// Absolute normalized component list of path p, joining a relative p onto the absolute cwd first.
func xaObjAbsComps(p any, cwd any) any {
	return xaObjNormDotsLoop(
		func() any { if alTruthy(xaObjAbsPathP(p)) { return xaObjPathCompsLoop(p, 0, 0, nil) }; return xaAppendFast(xaObjPathCompsLoop(cwd, 0, 0, nil), xaObjPathCompsLoop(p, 0, 0, nil)) }(),
		nil,
	)
}

// Path of the header as written inside module.modulemap (clang resolves it against the modulemap's directory):
// both paths are made absolute against cwd and normalized, then the header is referenced relative to the
// modulemap directory, or by its absolute path when cwd is unknown for a relative input.
func xaObjModmapHdrRef(modmapPath any, hdrPath any, cwd any) any {
	cwdOk := alAnd(stringp(cwd), func() any { return xaObjAbsPathP(cwd) })
	if ((!alTruthy(cwdOk)) &&
		(!(alTruthy(xaObjAbsPathP(modmapPath)) && alTruthy(xaObjAbsPathP(hdrPath))))) {
		return hdrPath
	} else {
		mm := xaObjAbsComps(modmapPath, cwd)
		mmDir := func() any { if pairp(mm) { return reverse(alTail(reverse(mm))) }; return nil }()
		hc := xaObjAbsComps(hdrPath, cwd)
		pr := xaObjDropCommon(mmDir, hc)
		if pairp(alTail(pr)) {
			return xaObjDotdotLoop(xaListLen(alHead(pr)), xaObjJoinComps(alTail(pr), ""))
		} else {
			return alCat("/", xaObjJoinComps(hc, ""))
		}
	}
}

// Current working directory for modulemap header references, or nil when getcwd fails (or under the Stage-0 VM).
// !caps: (!fs-ro !try)
func xaObjSafeCwd() any {
	r := xaTry(
		func() any {
			return sysGetcwd()
		},
	)
	if (alEq(alVecRef(r, 0), alSym("ok")) && stringp(alVecRef(r, 1))) {
		return alVecRef(r, 1)
	} else {
		return nil
	}
}

// Return t when s is a non-empty identifier not starting with a digit (valid Clang/Swift module name).
func xaObjModnameOkP(s any) any {
	return ((alLen(s) > 0) && (!((alAt(s, 0) >= 48) && (alAt(s, 0) <= 57))))
}

// Derive the modulemap module name from the header file stem (Foo.h -> Foo), else lib-pfx, else AlienModule.
func xaObjModmapName(libPfx any, hdrPath any) any {
	b := xaObjPathBasename(hdrPath)
	s0 := xaObjSanitizeModnameLoop(b, 0, alLen(b), "")
	p0 := func() any { if stringp(libPfx) { return xaObjStripTrailUs(libPfx) }; return "" }()
	if alTruthy(xaObjModnameOkP(s0)) {
		return s0
	} else if alTruthy(xaObjModnameOkP(p0)) {
		return p0
	} else {
		return "AlienModule"
	}
}

// End-to-end multi-target object compiler with optional C99 header and Clang/Swift modulemap emission.
// !caps: (!io !fs !try !jit)
func xaCompileAirObjOpts(forms any, tgtDesc any, outObjPath any, libP any, libPfx any, hdrPath any, modmapPath any, minos any, sdk any, capsStr any, shk any, o2 any, contracts any, tcMode any, nurseryBytes any) any {
	return xaCompileAirObjOptsStash(
		forms,
		tgtDesc,
		outObjPath,
		libP,
		libPfx,
		hdrPath,
		modmapPath,
		minos,
		sdk,
		capsStr,
		shk,
		o2,
		contracts,
		tcMode,
		nurseryBytes,
		nil,
	)
}

// `xa-compile-air-obj-opts` with `allow-stash` (`--eval-host`): admits the host actor stash ops for the trusted
// evaluator, the object-build twin of `xa-compile-air-m4b-elf-eval` (native macOS `build/alien-eval`).
// !caps: (!io !fs !try !jit)
func xaCompileAirObjOptsStash(forms any, tgtDesc any, outObjPath any, libP any, libPfx any, hdrPath any, modmapPath any, minos any, sdk any, capsStr any, shk any, o2 any, contracts any, tcMode any, nurseryBytes any, allowStash any) any {
	td := func() any { if stringp(tgtDesc) { return xaTgtLookup(tgtDesc) }; return tgtDesc }()
	_tchk := func() any { if (td == nil) { return func() any { panic(alCat("Target error: unknown target: ", alStr(tgtDesc))) }() }; return true }()
	_ichk := func() any { if (alTruthy(xaTgtIosP(td)) && (!alTruthy(libP))) { return func() any { panic(alCat("Target error: ", alCat(xaTgtName(td), " requires --lib (iOS targets are library-only)"))) }() }; return true }()
	hasHdr := (stringp(hdrPath) && (alLen(hdrPath) > 0))
	hasMm := (stringp(modmapPath) && (alLen(modmapPath) > 0))
	_mchk := func() any { if (alTruthy(hasMm) && (!alTruthy(hasHdr))) { return func() any { panic("Target error: --emit-modulemap requires --emit-header <path>") }() }; return true }()
	pfx := func() any { if stringp(libPfx) { return libPfx }; return "" }()
	mtOpts := xaBeA64MtOptsWithLse(xaMtOptsMk(td, true, libP, pfx, minos, sdk), xaBeA64CliLseP())
	cmod0 := xaAirPrepCmodMtStash(forms, capsStr, shk, o2, contracts, tcMode, mtOpts, allowStash)
	ffi := xaCmodFfi(cmod0)
	exts := func() any { if pairp(ffi) { return alHead(ffi) }; return nil }()
	exps := func() any { if pairp(ffi) { return alTail(ffi) }; return nil }()
	_hdr := func() any { if alTruthy(hasHdr) { return writeFile(hdrPath, xaFfiEmitHeaderExt(exps, exts, pfx)) }; return nil }()
	_mm := func() any {
		if alTruthy(hasMm) {
			return writeFile(
				modmapPath,
				xaFfiEmitModulemap(
					xaObjModmapName(pfx, hdrPath),
					xaObjModmapHdrRef(modmapPath, hdrPath, xaObjSafeCwd()),
				),
			)
		} else {
			return nil
		}
	}()
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0)
	fnLblMap0 := xaAirBuildFnLblMap(cmod0, topFn)
	lr := xaAirLLowerModCmodOpts(cmod0, topFn, []any{"module", true, nil})
	hmod := func() any { if alTruthy(xaAirErrP(lr)) { return func() any { panic(alTail(lr)) }() }; return alTail(lr) }()
	hfuncs0 := xaAirModFuncs(hmod)
	modData := xaAirModData(hmod)
	fnLblMap := xaAirRegLiftedLamsLoop(hfuncs0, fnLblMap0, 0)
	lamDacc := xaAirEmitLamClosLoop(hfuncs0, fnLblMap, topFn, xaCmodXcmfuns(cmod0), xaCmodXcmdata(cmod0))
	cmod0b := xaCmodUpd(cmod0, _data, lamDacc)
	cmod0p := xaAirPreinternDataLoop(modData, cmod0b)
	dataMap := xaAirBuildDataMapLoop(modData, map[any]any{})
	lmod := xaAirOptCompileHmodOpts(nil, hmod, nil)
	isa := xaTgtIsa(td)
	objBytes := func() any {
		if alEqual(isa, "x86-64") {
			return xaObjFinishX64(cmod0p, lmod, topFn, fnLblMap, dataMap, libP, pfx, exps, exts, td, nurseryBytes)
		} else if alEqual(isa, "aarch64") {
			return xaObjFinishA64(
				cmod0p,
				lmod,
				topFn,
				fnLblMap,
				dataMap,
				libP,
				pfx,
				minos,
				sdk,
				exps,
				exts,
				td,
				nurseryBytes,
			)
		} else if alEqual(isa, "wasm32") {
			return xaBeWasmCompileMod(
				cmod0p,
				lmod,
				topFn,
				fnLblMap,
				dataMap,
				libP,
				pfx,
				exps,
				exts,
				td,
				nurseryBytes,
			)
		} else {
			panic(alCat("xa-compile-air-obj: unsupported target ISA: ", alStr(isa)))
		}
	}()
	xaObjWriteFile(outObjPath, objBytes)
	return outObjPath
}

// End-to-end multi-target object compiler: frontend -> FFI validation -> optional C99 header -> AIR-L -> live RT -> .o/.obj/.wasm.
// !caps: (!io !fs !try !jit)
func xaCompileAirObj(forms any, tgtDesc any, outObjPath any, libP any, libPfx any, hdrPath any, minos any, sdk any, capsStr any, shk any, o2 any, contracts any, tcMode any) any {
	return xaCompileAirObjOpts(
		forms,
		tgtDesc,
		outObjPath,
		libP,
		libPfx,
		hdrPath,
		nil,
		minos,
		sdk,
		capsStr,
		shk,
		o2,
		contracts,
		tcMode,
		4194304,
	)
}

// Skip argv tokens up to and including the first "--" delimiter.
func xaObjCliAfterDd(av any) any {
	if (av == nil) {
		return nil
	} else if alEqual(alHead(av), "--") {
		return alTail(av)
	} else {
		return xaObjCliAfterDd(alTail(av))
	}
}

// Split a newline-delimited manifest string into trimmed non-empty file path lines.
func xaObjSplitLinesLoop(s any, i any, n any, cur any, acc any) any {
	if (i >= n) {
		return reverse(func() any { if (alLen(cur) > 0) { return alCons(cur, acc) }; return acc }())
	} else {
		c := alAt(s, i)
		if ((c == 10) || (c == 13)) {
			return xaObjSplitLinesLoop(
				s,
				alWrap((i + 1)),
				n,
				"",
				func() any { if (alLen(cur) > 0) { return alCons(cur, acc) }; return acc }(),
			)
		} else {
			return xaObjSplitLinesLoop(s, alWrap((i + 1)), n, alCat(cur, alSub(s, i, alWrap((i + 1)))), acc)
		}
	}
}

// Parse all .aln source files listed in paths and concatenate their S-expression forms in order.
// !caps: !fs-ro
func xaObjReadFormsLoop(paths any, acc any) any {
	if (paths == nil) {
		return reverse(acc)
	} else {
		src := readFile(alHead(paths))
		fs := xaStdParseLisp(src)
		return xaObjReadFormsLoop(alTail(paths), xaRevPrepend(fs, acc))
	}
}

// Parse --call xa-compile-air-obj-cli -- ... argv into an options map.
func xaObjCliParse(av any, opts any) any {
	if (av == nil) {
		return opts
	} else {
		a := alHead(av)
		rest := alTail(av)
		if alEqual(a, "--target") {
			return xaObjCliParse(alTail(rest), alPut(opts, "target", alHead(rest)))
		} else if alEqual(a, "--out-obj") {
			return xaObjCliParse(alTail(rest), alPut(opts, "out-obj", alHead(rest)))
		} else if alEqual(a, "--gc-size") {
			if (rest == nil) {
				panic("xa-compile-air-obj-cli: missing --gc-size value")
			} else {
				return xaObjCliParse(alTail(rest), alPut(opts, "gc-size", alHead(rest)))
			}
		} else if alEqual(a, "--lib") {
			return xaObjCliParse(rest, alPut(opts, "lib", true))
		} else if alEqual(a, "--lib-prefix") {
			return xaObjCliParse(alTail(rest), alPut(opts, "lib-prefix", alHead(rest)))
		} else if alEqual(a, "--emit-header") {
			return xaObjCliParse(alTail(rest), alPut(opts, "emit-header", alHead(rest)))
		} else if alEqual(a, "--emit-modulemap") {
			return xaObjCliParse(alTail(rest), alPut(opts, "emit-modulemap", alHead(rest)))
		} else if alEqual(a, "--minos") {
			return xaObjCliParse(alTail(rest), alPut(opts, "minos", alHead(rest)))
		} else if alEqual(a, "--sdk-version") {
			return xaObjCliParse(alTail(rest), alPut(opts, "sdk-version", alHead(rest)))
		} else if alEqual(a, "-O1") {
			return xaObjCliParse(rest, alPut(opts, "o2", nil))
		} else if alEqual(a, "-O2") {
			return xaObjCliParse(rest, alPut(opts, "o2", true))
		} else if alEqual(a, "--caps") {
			return xaObjCliParse(alTail(rest), alPut(opts, "caps", alHead(rest)))
		} else if alEqual(a, "--no-typecheck") {
			return xaObjCliParse(rest, alPut(opts, "tc", true))
		} else if alEqual(a, "--strict-types") {
			return xaObjCliParse(rest, alPut(opts, "tc", alSym("strict")))
		} else if alEqual(a, "--shake") {
			return xaObjCliParse(rest, alPut(opts, "shake", true))
		} else if alEqual(a, "--no-shake") {
			return xaObjCliParse(rest, alPut(opts, "shake", nil))
		} else if alEqual(a, "--check-contracts") {
			return xaObjCliParse(rest, alPut(opts, "contracts", true))
		} else if alEqual(a, "--eval-host") {
			return xaObjCliParse(rest, alPut(opts, "eval-host", true))
		} else if (alEqual(a, "--a64-lse") || alEqual(a, "--no-a64-lse")) {
			return xaObjCliParse(rest, alPut(opts, "a64-lse", alEqual(a, "--a64-lse")))
		} else if alEqual(a, "--file") {
			return xaObjCliParse(alTail(rest), alPut(opts, "file", alHead(rest)))
		} else if alEqual(a, "--aln-manifest") {
			return xaObjCliParse(alTail(rest), alPut(opts, "manifest", alHead(rest)))
		} else {
			return xaDwarfObjCliOpt(a, rest, opts)
		}
	}
}

// Validate the decimal size and apply the native startup minimum and page rounding.
func xaObjMainNurseryBytes(raw any) any {
	if (raw == nil) {
		return 4194304
	} else {
		n := alLen(raw)
		s := func() any { if (n <= 18) { return alCat(raw, ":") }; return ":" }()
		v := xaParseUintUntil(s, 0, alLen(s), 58, 0, nil)
		if ((v == nil) || (v > 4294967296) || (!(alEqual(stringFind(raw, ":", 0), -1)))) {
			panic("--gc-size expects a decimal integer from 0 to 4294967296")
		} else {
			bounded := func() any {
				if (v < 65536) {
					return 65536
				} else if (v > 1073741824) {
					return 1073741824
				} else {
					return v
				}
			}()
			return (alWrap((bounded + 4095)) & -4096)
		}
	}
}

// Target-aware --gc-size nursery for an object's process entry point: xa-obj-main-nursery-bytes, rounded up to the
// 16 KiB page of Apple Silicon (Darwin / iOS arm64) so the nursery ends on a page boundary there (the 1 GiB cap and
// the 4 MiB default are already 16 KiB multiples).
func xaObjMainNurseryBytesTd(raw any, td any) any {
	nb := xaObjMainNurseryBytes(raw)
	if (pairp(td) && alTruthy(xaTgtAppleP(td))) {
		return (alWrap((nb + 16383)) & -16384)
	} else {
		return nb
	}
}

// 0-arg CLI entrypoint invoked via `alien-compiler --call xa-compile-air-obj-cli -- ...`.
// !caps: (!io !fs !try !jit)
func xaCompileAirObjCli() any {
	av := xaObjCliAfterDd(sysArgv())
	defaults := alPut(alPut(alPut(alPut(map[any]any{}, "target", "x86-64-linux"), "caps", "all"), "shake", true), "lib-prefix", "")
	opts := xaObjCliParse(av, defaults)
	outObj := alGet(opts, "out-obj")
	_ochk := func() any { if (stringp(outObj) && (alLen(outObj) > 0)) { return true }; return func() any { panic("xa-compile-air-obj-cli: missing --out-obj <path.o>") }() }()
	man := alGet(opts, "manifest")
	fpath := alGet(opts, "file")
	paths := func() any {
		if (stringp(man) && (alLen(man) > 0)) {
			return xaObjSplitLinesLoop(readFile(man), 0, alLen(readFile(man)), "", nil)
		} else if (stringp(fpath) && (alLen(fpath) > 0)) {
			return []any{fpath}
		} else {
			panic("xa-compile-air-obj-cli: missing --file or --aln-manifest")
		}
	}()
	forms := xaObjReadFormsLoop(paths, nil)
	td := xaTgtLookup(alGet(opts, "target"))
	libP := (!(alGet(opts, "lib") == nil))
	libPfx := alGet(opts, "lib-prefix")
	hdr := alGet(opts, "emit-header")
	modmap := alGet(opts, "emit-modulemap")
	minos := alGet(opts, "minos")
	sdk := alGet(opts, "sdk-version")
	caps := alGet(opts, "caps")
	shk := (!(alGet(opts, "shake") == nil))
	o2 := (!(alGet(opts, "o2") == nil))
	contracts := (!(alGet(opts, "contracts") == nil))
	tcMode := alGet(opts, "tc")
	nurseryBytes := xaObjMainNurseryBytesTd(alGet(opts, "gc-size"), td)
	xaCompileAirObjOptsStash(
		forms,
		td,
		outObj,
		libP,
		libPfx,
		hdr,
		modmap,
		minos,
		sdk,
		caps,
		shk,
		o2,
		contracts,
		tcMode,
		nurseryBytes,
		(!(alGet(opts, "eval-host") == nil)),
	)
	return xaDwarfObjCliPost(opts, outObj)
}

// The first cell of `symalist` (or nil) whose entry name is a string with length bit set in `lmask` (lengths of 60
// and more always pass), see `xa-jit-sym-len-mask`. A call-free loop (one tag and one length test per entry, no string
// comparison or hashing) that walks the ~1,170-entry runtime alist in registers; it takes `(car (car cell))` of every
// cell it passes, so a malformed alist raises exactly where a name-comparing walk would.
// local
func xaJitSymSkip(symalist any, lmask any) any {
	if (symalist == nil) {
		return nil
	} else {
		nm := alHead(alHead(symalist))
		if (stringp(nm) &&
			alTruthy(func() any {
				n := alLen(nm)
				return ((n >= 60) || (!((lmask & alWrap(alShl(1, n))) == 0)))
			}())) {
			return symalist
		} else {
			return xaJitSymSkip(alTail(symalist), lmask)
		}
	}
}

// Bit `n` of the result is set for every name length `n` < 60 in `names`; -1 (every bit) once a name is 60 bytes or
// longer, so `xa-jit-sym-skip` can rule out an alist entry by its length alone without missing a needed name.
// local
func xaJitSymLenMask(names any, mask any) any {
	if (names == nil) {
		return mask
	} else if (mask < 0) {
		return mask
	} else {
		n := alLen(alHead(names))
		return xaJitSymLenMask(
			alTail(names),
			func() any { if (n < 60) { return (mask | alWrap(alShl(1, n))) }; return -1 }(),
		)
	}
}

// Bind the host symbols in `need` to their `rt_jit_symtab` addresses in one walk over `symalist`, inserting exactly
// what `xa-be-x64-jit-ext-need` inserts in the same order (only names in `need`; a later duplicate wins), so the
// external table and the linked bytes are identical. `xa-jit-sym-skip` passes over every entry whose name length bit
// is clear in `lmask` (`xa-jit-sym-len-mask` of the needed names) without hashing its name: a unit typically needs a
// handful of the ~1,170 host symbols, so only the few same-length names reach the string-keyed `need` probe.
// local
func xaJitExtBind(symalist any, need any, lmask any, tbl any) any {
	c := xaJitSymSkip(symalist, lmask)
	if (c == nil) {
		return tbl
	} else {
		ent := alHead(c)
		nm := alHead(ent)
		return xaJitExtBind(
			alTail(c),
			need,
			lmask,
			func() any { if alHas(need, nm) { return alPut(tbl, nm, alTail(ent)) }; return tbl }(),
		)
	}
}

// The external table of a unit needing the host symbols in `need` (empty when it needs none).
func xaJitExtTable(symalist any, need any) any {
	if (alLen(need) == 0) {
		return map[any]any{}
	} else {
		return xaJitExtBind(symalist, need, xaJitSymLenMask(mapKeys(need), 0), map[any]any{})
	}
}

// `xa-be-x64-emit-jit` (keep the two in step) with the host-symbol table bound by `xa-jit-ext-table`: links user, init
// and top-level IR plus data into a W^X JIT package at `jitvbase` (user functions precede `xa_init_program`, top-level
// code and far veneers follow it). The table holds only the externals the unit references (per call, nothing shared
// or stale across threads or units) and doubles as the assembler seed, so the package is byte-identical to the
// backend entry's (`xa-compile-air-x64-to-jit`).
func xaJitX64Emit(uIrs any, initIr any, topIrs any, udata any, symalist any, jitvbase any) any {
	uN := xaBeX64JitNormIrs(uIrs, nil)
	initN := xaNormInsts(initIr)
	topN := xaBeX64JitNormIrs(topIrs, nil)
	udataN := xaNormInsts(udata)
	localLbls := func() any {
		__th_1 := map[any]any{}
		__th_2 := xaBeX64JitCollectIrsLbls(uN, __th_1)
		__th_3 := xaBeX64JitCollectLbls(initN, __th_2)
		__th_4 := xaBeX64JitCollectIrsLbls(topN, __th_3)
		return xaBeX64JitCollectLbls(udataN, __th_4)
	}()
	need := func() any {
		__th_1 := map[any]any{}
		__th_2 := xaBeX64JitNeedIrs(uN, localLbls, __th_1)
		__th_3 := xaBeX64JitNeedLbls(initN, localLbls, __th_2)
		__th_4 := xaBeX64JitNeedIrs(topN, localLbls, __th_3)
		return xaBeX64JitNeedLbls(udataN, localLbls, __th_4)
	}()
	extTbl := xaJitExtTable(symalist, need)
	jc := []any{localLbls, extTbl, jitvbase}
	sst0 := xaStreamNew(0, extTbl)
	r1 := xaBeX64JitStreamIrs(uN, jc, 0, map[any]any{}, nil, sst0)
	r2 := xaBeX64JitStreamIrs([]any{initN}, jc, nth(1, r1), nth(2, r1), nth(3, r1), nth(0, r1))
	r3 := xaBeX64JitStreamIrs(topN, jc, nth(1, r2), nth(2, r2), nth(3, r2), nth(0, r2))
	venRev := nth(3, r3)
	sst4 := func() any { if (venRev == nil) { return nth(0, r3) }; return xaStreamAddIr(reverse(venRev), jitvbase, nth(0, r3)) }()
	return xaStreamFinishJit(sst4, xaBeX64JitRewriteData(udataN, localLbls, extTbl, nil), jitvbase)
}

// `xa-be-x64-compile-jit-from-cmod` (keep the two in step) linked by `xa-jit-x64-emit`: lowers a prepared cmod through
// AIR (full H/L optimization, or verify-only with fast RA and post-RA checks for sandboxes) to x86-64 and links a W^X
// JIT package; the top-level function and its lifted lambdas are split past `xa_init_program` like the AOT layout.
func xaJitX64FromCmod(cmod0 any, symalist any, jitvbase any) any {
	topFn := xaAirPickTopFn(xaCmodXcmfuns(cmod0), 0)
	fnLblMap0 := xaAirBuildFnLblMap(cmod0, topFn)
	lr := xaAirLLowerModCmodOpts(cmod0, topFn, []any{"jit", true, nil})
	hmod := func() any { if alTruthy(xaAirErrP(lr)) { return func() any { panic(alTail(lr)) }() }; return alTail(lr) }()
	hfuncs0 := xaAirModFuncs(hmod)
	fnLblMap := xaAirRegLiftedLamsLoop(hfuncs0, fnLblMap0, 0)
	cmod0b := xaAirEmitLamClos(hfuncs0, fnLblMap, topFn, cmod0)
	dataMap := xaAirBuildDataMapLoop(xaAirModData(hmod), map[any]any{})
	sb := (!(xaCmodSandboxP(cmod0b) == nil))
	lmod := func() any { if alTruthy(sb) { return xaAirOptVerifyHmod(true, hmod) }; return xaAirOptCompileHmod(nil, hmod) }()
	target := xaAirRaTargetX64()
	fSp := xaAirSplitTopFn(xaAirModFuncs(lmod), topFn, xaCmodXcmfuns(cmod0b), nil, nil)
	upr := xaBeX64JitCompileIrs(
		alHead(fSp),
		fnLblMap,
		dataMap,
		cmod0b,
		sb,
		sb,
		(!alTruthy(sb)),
		target,
		nil,
	)
	tpr := xaBeX64JitCompileIrs(alTail(fSp), fnLblMap, dataMap, alTail(upr), sb, sb, nil, target, nil)
	ipr := xaBeX64JitInitProgramIr(alTail(tpr), topFn, fnLblMap)
	return xaJitX64Emit(
		alHead(upr),
		alTail(ipr),
		alHead(tpr),
		xaBuildUserData(alHead(ipr)),
		symalist,
		jitvbase,
	)
}

// x86-64 W^X JIT compile of raw forms (the backend's whole-program JIT front end, then `xa-jit-x64-from-cmod`).
// !caps: (!jit !io !try)
func xaJitX64Compile(forms any, symalist any, jitvbase any) any {
	return xaJitX64FromCmod(alHead(xaBeX64JitFrontend(forms)), symalist, jitvbase)
}

// Front end of the overlapped demand compile from the prepared forms `mforms` through the function-caps check: scan,
// `&rest` lowering, export uniqueness and function caps, the steps `xa-be-x64-jit-frontend` runs between its stdlib
// prelude and its uniqueness check (keep the two in step; the canonical fallback calls that front end itself).
// !caps: (!jit !io !try)
func xaJitAlnFeMod(mforms any) any {
	noTc := xaCliNoTypecheckP()
	strictTc := xaCliStrictTypesP()
	mod0a := xaCmodNew()
	mod0 := func() any { if (alTruthy(noTc) || alTruthy(strictTc)) { return xaCmodSetO2(mod0a, []any{nil, nil, nil, xaCflagsWithTc(nil, noTc, strictTc)}) }; return mod0a }()
	mod1 := xaRstlLowerCmod(xaScanTopLoopPre(mforms, mod0))
	return xaCheckFnCapsMod(xaCheckJitExportUniq(mod1), nil)
}

// `xa-prep-forms-with` of the user-macro-expanded forms for the overlapped compile, returning `(forms . rchk)`. With
// the stdlib embedded it runs unchanged (`rchk` nil). Otherwise the passes of `xa-prep-forms-opts` run (keep the two
// in step) without its final reserved-name check, which parses the embedded stdlib; `rchk` (`(uforms . forms)`)
// hands that check to the overlapped wave, where `xa-jit-aln-chk-prep` reruns the canonical prelude.
func xaJitAlnPrepFast(uforms any, embed any, pm any) any {
	if alTruthy(embed) {
		return alCons(xaModLocalizeGenPrivs(xaPrepFormsWith(uforms, true), pm), nil)
	} else {
		flags := xaFeScanFormsOpts(uforms, nil)
		forms := func() any { if (!(alEqual((flags & 1), 0))) { return xaNvlForms(uforms) }; return uforms }()
		hasmod := (!(alEqual((flags & 2), 0)))
		modded := func() any { if alTruthy(hasmod) { return xaExpandModules(forms) }; return forms }()
		expanded0 := func() any {
			if alTruthy(hasmod) {
				return xaExpandMacros(modded)
			} else if (!(alEqual((flags & 4), 0))) {
				return xaExpandMacrosBody(modded, 0)
			} else if alTruthy(xaTrNeedsP(modded)) {
				return xaExpandMacrosBody(modded, 0)
			} else {
				return modded
			}
		}()
		expanded := xaModLocalizeGenPrivs(expanded0, pm)
		return alCons(expanded, []any{uforms, expanded, pm})
	}
}

// Deferred half of `xa-jit-aln-prep-fast` (nil: nothing pending): the canonical `xa-prep-forms-with`, reserved-name
// check included, must reproduce the fast prelude's forms. A reserved name, or any drift between the two preludes,
// raises and sends the compile down the canonical order; returns t.
func xaJitAlnChkPrep(rchk any) any {
	if (rchk == nil) {
		return true
	} else if alEqual(xaModLocalizeGenPrivs(xaPrepFormsWith(nth(0, rchk), nil), nth(2, rchk)), nth(1, rchk)) {
		return true
	} else {
		panic("xa-jit-aln: the fast stdlib prelude differs from xa-prep-forms-with")
	}
}

// Canonical demand compile of a checked module: the whole program `full` goes through the same AIR lowering call the
// whole-program compile makes when the shake drops anything, so every lowering diagnostic fires in code that never
// runs. A unit with FFI declarations, or whose lowered module `xa-jit-aln-whole-p` flags (codegen, link or init
// failures the shaken compile would skip), takes the whole-program compile; otherwise only the functions that `entry`
// and the top-level forms reach are lowered for codegen, optimized, register-allocated and JIT-compiled.
func xaJitAlnCanon(full any, uforms any, symalist any, jitvbase any, entry any) any {
	kept := xaJitAlnDemandShake(full, uforms, entry)
	if (xaListLen(xaCmodXcmfunord(kept)) == xaListLen(xaCmodXcmfunord(full))) {
		return xaJitX64FromCmod(kept, symalist, jitvbase)
	} else if alTruthy(xaJitAlnFfiP(full)) {
		return xaJitX64FromCmod(full, symalist, jitvbase)
	} else if alEq(xaJitAlnDiag(full, symalist), alSym("whole")) {
		return xaJitX64FromCmod(full, symalist, jitvbase)
	} else {
		return xaJitX64FromCmod(kept, symalist, jitvbase)
	}
}

// Diagnostics half of a demand compile: lower the whole checked module with the whole-program compile's AIR lowering
// call (raising the same lowering diagnostics) and report `whole` when `xa-jit-aln-whole-p` finds a codegen, link or
// init failure the shaken compile would skip, else `kept`.
func xaJitAlnDiag(full any, symalist any) any {
	lr := xaAirLLowerModCmodOpts(full, xaAirPickTopFn(xaCmodXcmfuns(full), 0), []any{"jit", true, nil})
	hmod := func() any { if alTruthy(xaAirErrP(lr)) { return func() any { panic(alTail(lr)) }() }; return alTail(lr) }()
	if alTruthy(xaJitAlnWholeP(hmod, symalist)) {
		return alSym("whole")
	} else {
		return alSym("kept")
	}
}

// `xa-jit-aln-whole-p` evidence of one slice of a module's scanned definitions, lowered exactly as
// `xa-air-l-lower-mod-cmod-opts` lowers them (the module's resolved signatures `fn-sigs`, FFI callback table `cbt`
// and options, fresh lowering state) and raising its first lowering error: the slice's `call.rt` target set (nil on
// an FFI call) consed with whether every data item it produced builds at JIT init.
func xaJitAlnDiagChunk(defs any, fnSigs any, cbt any, pureClo any, topFn any) any {
	if (defs == nil) {
		return alCons(map[any]any{}, true)
	} else {
		st0 := xaAirLMkSt(fnSigs, cbt, nil, 0)
		st0a := xaAirLStSetOpts(st0, pureClo, nil, nil, topFn)
		lr := xaAirLLowerDefsLoop(defs, st0a, nil)
		if alTruthy(xaAirErrP(lr)) {
			panic(alTail(lr))
		} else {
			return alCons(xaJitAlnScanFns(alHead(alTail(lr)), map[any]any{}), xaJitAlnDataOkP(alTail(alTail(lr))))
		}
	}
}

// Add every key of the `call.rt` target set `m` to `acc`.
func xaJitAlnNeedUnion(ks any, m any, acc any) any {
	if (ks == nil) {
		return acc
	} else {
		return xaJitAlnNeedUnion(alTail(ks), m, alPut(acc, alHead(ks), true))
	}
}

// `xa-jit-aln-whole-p` over the per-slice evidence `rs` of `xa-jit-aln-diag-chunk`: t on an FFI call, on data the init
// could reject, or when the slices' `call.rt` targets are not all bound in `symalist`.
func xaJitAlnDiagWholeP(rs any, symalist any, need any) any {
	if (rs == nil) {
		if (alLen(need) == 0) {
			return nil
		} else {
			return (!(alLen(xaJitExtTable(symalist, need)) == alLen(need)))
		}
	} else if (alHead(alHead(rs)) == nil) {
		return true
	} else if (!alTruthy(alTail(alHead(rs)))) {
		return true
	} else {
		return xaJitAlnDiagWholeP(
			alTail(rs),
			symalist,
			xaJitAlnNeedUnion(mapKeys(alHead(alHead(rs))), alHead(alHead(rs)), need),
		)
	}
}

// Parallel `xa-jit-aln-diag` of the overlapped demand compile: the whole-program AIR scan of `full` (closed-world
// analysis and resolved signatures, raising its diagnostics), then its definitions lowered as four LPT-balanced slices
// in one nested `par-let`, each returning only the small `xa-jit-aln-whole-p` evidence (no lowered CFG crosses
// threads). Lowering a definition depends only on the scan result, so a slice raises exactly the errors the
// sequential lowering raises for its definitions (the AOT build lowers whole programs the same way); the effect
// fixpoint that follows lowering only rewrites effect masks, which no part of the verdict reads.
func xaJitAlnDiagPar(full any, symalist any) any {
	op := xaAirLCmodParseOpts([]any{"jit", true, nil})
	pureClo := xaAirLCmodPureCloP(full, nth(1, op))
	topFn := xaAirPickTopFn(xaCmodXcmfuns(full), 0)
	sr := xaAirLScanCmod(full, topFn, nth(2, op))
	if alTruthy(xaAirErrP(sr)) {
		panic(alTail(sr))
	} else {
		fnSigs := nth(0, alTail(sr))
		cbt := xaAirLCbDataTbl(xaFfiCollectCallbackMap(full))
		ch := xaAirLptPartition(xaAirWeightDefsLoop(nth(1, alTail(sr)), nil), 4)
		rs := func() any {
			// par-let
			r0 := xaJitAlnDiagChunk(nth(0, ch), fnSigs, cbt, pureClo, topFn)
			r1 := xaJitAlnDiagChunk(nth(1, ch), fnSigs, cbt, pureClo, topFn)
			r2 := xaJitAlnDiagChunk(nth(2, ch), fnSigs, cbt, pureClo, topFn)
			r3 := xaJitAlnDiagChunk(nth(3, ch), fnSigs, cbt, pureClo, topFn)
			return []any{r0, r1, r2, r3}
		}()
		if alTruthy(xaJitAlnDiagWholeP(rs, symalist, map[any]any{})) {
			return alSym("whole")
		} else {
			return alSym("kept")
		}
	}
}

// Deferred uniqueness check of the overlapped demand compile: `xa-check-unique-mod` validates and hands back its
// module unchanged, which this re-verifies (a check that rewrote its module raises here, so the compile falls back
// to the canonical order); returns t.
func xaJitAlnChkUnique(mod any) any {
	if alEq(xaCheckUniqueMod(mod), mod) {
		return true
	} else {
		panic("xa-jit-aln: the uniqueness check changed its module")
	}
}

// `xa-jit-x64-from-cmod` of `mod` overlapped with the deferred prelude, uniqueness and generic type checks:
// inside one `par-let` when `mod` compiles sequentially anyway, else after them on the calling thread (see
// `xa-jit-aln-par-min`).
func xaJitAlnCheckedCompile(rchk any, mod1c any, gchk any, mod any, symalist any, jitvbase any) any {
	if (xaListLen(xaCmodXcmfunord(mod)) >= xaJitAlnParMin()) {
		_c := func() any {
			// par-let
			cr := xaJitAlnChkPrep(rchk)
			cu := xaJitAlnChkUnique(mod1c)
			cg := xaAirRunDeferredChk(gchk)
			return alAnd(cr, func() any { return alAnd(cu, func() any { return cg }) })
		}()
		return xaJitX64FromCmod(mod, symalist, jitvbase)
	} else {
		// par-let
		cr := xaJitAlnChkPrep(rchk)
		cu := xaJitAlnChkUnique(mod1c)
		cg := xaAirRunDeferredChk(gchk)
		p := xaJitX64FromCmod(mod, symalist, jitvbase)
		return p
	}
}

// Unquoted AST weight of the functions `names` of a module (`funs` records, see `xa-air-expr-weight-loop`), added to
// `acc` and capped near `lim`.
func xaJitAlnModWeight(names any, funs any, acc any, lim any) any {
	if ((names == nil) || (acc >= lim)) {
		return acc
	} else {
		hit := xaSbGet(alHead(names), funs)
		return xaJitAlnModWeight(
			alTail(names),
			funs,
			func() any { if (hit == nil) { return acc }; return xaAirExprWeightLoop([]any{nth(3, alTail(hit))}, acc, lim) }(),
			lim,
		)
	}
}

// True when a checked demand module is large enough for the overlapped wave to pay for entering the worker pool
// (thread start-up, the shared-heap publication GC): 8192 weight units of whole-program diagnostics lowering, or 2048
// when the generic type checker (`gchk`, typically the embedded stdlib's typed helpers) rides along. Smaller units
// stay single-threaded.
func xaJitAlnOverlapWorthP(full any, gchk any) any {
	w := xaJitAlnModWeight(xaCmodXcmfunord(full), xaCmodXcmfuns(full), 0, 8192)
	return ((w >= 8192) || ((!(gchk == nil)) && (w >= 2048)))
}

// Overlapped demand compile from the user-macro-expanded forms: the same front end and decisions as the canonical
// order (`xa-be-x64-jit-frontend`, `xa-jit-aln-canon`) on the same module, with the validation-only checks (the
// prelude's reserved-name check, uniqueness, and the generic type checker handed back by
// `xa-infer-types-mod-core`) deferred into one `par-let` wave together with the parallel whole-program diagnostics
// lowering and the speculative compile of the kept functions; a compile that turns out to need the whole program
// recompiles it afterwards. Every check runs before a package is returned and deferring changes no module, so the
// package equals the canonical one; any raise sends `xa-jit-aln-compile-x64` down the canonical order instead.
// !caps: (!jit !io !try)
func xaJitAlnOverlap(uforms any, embed any, symalist any, jitvbase any, entry any, pm any) any {
	pr := xaJitAlnPrepFast(uforms, embed, pm)
	rchk := alTail(pr)
	mod1c := xaJitAlnFeMod(alHead(pr))
	tr := xaInferTypesModCore(xaInferFixparams(xaShakeMod(mod1c, nil)), true, true, true)
	full := alHead(tr)
	gchk := alTail(tr)
	kept := xaJitAlnDemandShake(full, uforms, entry)
	nk := xaListLen(xaCmodXcmfunord(kept))
	if (!(alTruthy(xaJitAlnOverlapWorthP(full, gchk)))) {
		_r := xaJitAlnChkPrep(rchk)
		_u := xaJitAlnChkUnique(mod1c)
		_g := xaAirRunDeferredChk(gchk)
		return xaJitAlnCanon(full, uforms, symalist, jitvbase, entry)
	} else if (nk == xaListLen(xaCmodXcmfunord(full))) {
		return xaJitAlnCheckedCompile(rchk, mod1c, gchk, kept, symalist, jitvbase)
	} else if alTruthy(xaJitAlnFfiP(full)) {
		return xaJitAlnCheckedCompile(rchk, mod1c, gchk, full, symalist, jitvbase)
	} else if (nk >= xaJitAlnParMin()) {
		d := func() any {
			// par-let
			cr := xaJitAlnChkPrep(rchk)
			cu := xaJitAlnChkUnique(mod1c)
			cg := xaAirRunDeferredChk(gchk)
			w := xaJitAlnDiagPar(full, symalist)
			return w
		}()
		return xaJitX64FromCmod(
			func() any { if alEq(d, alSym("whole")) { return full }; return kept }(),
			symalist,
			jitvbase,
		)
	} else {
		r := func() any {
			// par-let
			cr := xaJitAlnChkPrep(rchk)
			cu := xaJitAlnChkUnique(mod1c)
			cg := xaAirRunDeferredChk(gchk)
			w := xaJitAlnDiagPar(full, symalist)
			p := xaJitX64FromCmod(kept, symalist, jitvbase)
			return alCons(w, p)
		}()
		if alEq(alHead(r), alSym("whole")) {
			return xaJitX64FromCmod(full, symalist, jitvbase)
		} else {
			return alTail(r)
		}
	}
}

// Lowercase names of the functions an embedded-stdlib form list defines (the `(__xa_std_begin)` region that
// `xa-prep-std-forms` prepends), so the macro scratch shake can tell stdlib definitions from user roots.
func xaUmacStdDefNames(forms any, acc any) any {
	if (pairp(forms) == nil) {
		return acc
	} else {
		f := alHead(forms)
		nm := func() any {
			if (pairp(f) &&
				symbolp(alHead(f)) &&
				pairp(alTail(f)) &&
				alTruthy(func() any {
					hn := stringDowncase(alStr(alHead(f)))
					return (alEqual(hn, "def") ||
						alEqual(hn, "defun") ||
						alEqual(hn, "def-") ||
						alEqual(hn, "defun-local"))
				}())) {
				return xaDefHdrName(nth(1, f))
			} else {
				return nil
			}
		}()
		return xaUmacStdDefNames(
			alTail(forms),
			func() any { if ((!(nm == nil)) && symbolp(nm)) { return xaSbPut(alStr(nm), true, acc) }; return acc }(),
		)
	}
}

// Reachability roots of a macro scratch module: every function not defined by the embedded stdlib, in order.
func xaUmacScratchRoots(names any, stdset any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		return xaUmacScratchRoots(
			alTail(names),
			stdset,
			func() any { if alTruthy(xaSbHasP(alHead(names), stdset)) { return acc }; return alCons(alHead(names), acc) }(),
		)
	}
}

// The defmacro expander's one-shot scratch sandbox (`xa-macro-scratch-caps`) compiles only what the walker and the
// user macros reach: every non-stdlib function stays a root, plus the variadic `apply` guard and the AIR hook-mask
// roots. The host runtime serves the runtime-to-stdlib hooks (`format-sexp`, `parse-lisp`, ...) from its own copies,
// so unreferenced embedded-stdlib functions skip lowering, verification and codegen.
func xaUmacScratchShake(mod any, uforms any, stdforms any) any {
	stdset := xaUmacStdDefNames(stdforms, nil)
	hooks := alCons("xa-std-proper-list-p", xaAirStdRoots(true, xaAirNeededHookMask(uforms, nil, nil), xaCmodTraceFn(mod)))
	r0 := xaShakeSeedNames(hooks, xaCmodXcmfuns(mod), nil, nil)
	return xaShakeModFinish(mod, xaUmacScratchRoots(xaCmodXcmfunord(mod), stdset, nil), r0)
}

// Fail-closed rejection for `xa-expand-module-private-macros-source`: callers treat any error (a non-zero exit) as
// "fall back to whole-bundle expansion", so every unsupported or unprovable shape raises this one prefixed error.
func xaMpmReject(why any) any {
	panic(alCat("NOT_PRIVATE_MODULE: ", why))
}

// Lowercase head name of a list form, or "" for anything that is not a pair headed by a non-nil symbol.
func xaMpmHead(f any) any {
	if (pairp(f) && symbolp(alHead(f)) && (!(alHead(f) == nil))) {
		return stringDowncase(alStr(alHead(f)))
	} else {
		return ""
	}
}

// Split a module body into `(headers . rest)`: `(import ...)` / `(export ...)` clauses and every other form, both in
// source order; a nested `(module ...)` is rejected.
func xaMpmSplitBody(body any, hdrs any, rest any) any {
	if (body == nil) {
		return alCons(reverse(hdrs), reverse(rest))
	} else if (pairp(body) == nil) {
		return xaMpmReject("module body is not a proper list")
	} else {
		f := alHead(body)
		hn := xaMpmHead(f)
		if alEqual(hn, "module") {
			return xaMpmReject("nested (module ...) form")
		} else if (alEqual(hn, "import") || alEqual(hn, "export")) {
			return xaMpmSplitBody(alTail(body), alCons(f, hdrs), rest)
		} else {
			return xaMpmSplitBody(alTail(body), hdrs, alCons(f, rest))
		}
	}
}

// AVL set of the lowercase names of the top-level `(defmacro name ...)` forms of a module body.
func xaMpmMacroNames(forms any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		f := alHead(forms)
		if (alEqual(xaMpmHead(f), "defmacro") &&
			pairp(alTail(f)) &&
			symbolp(nth(1, f)) &&
			(!(nth(1, f) == nil))) {
			return xaMpmMacroNames(alTail(forms), xaAvlPut(stringDowncase(alStr(nth(1, f))), true, acc))
		} else {
			return xaMpmMacroNames(alTail(forms), acc)
		}
	}
}

// Check the symbols of one `(export ...)` clause: `*` or a defined macro name would export a macro (rejected).
func xaMpmChkExportSyms(syms any, mset any) any {
	if (syms == nil) {
		return true
	} else if (pairp(syms) == nil) {
		return xaMpmReject("malformed (export ...) clause")
	} else {
		s := alHead(syms)
		if (symbolp(s) && (!(s == nil)) && alEqual(alStr(s), "*")) {
			return xaMpmReject("(export *) may export a macro")
		} else if (symbolp(s) && (!(s == nil)) && (!(xaAvlGet(stringDowncase(alStr(s)), mset) == nil))) {
			return xaMpmReject(alCat("exported defmacro ", stringDowncase(alStr(s))))
		} else {
			return xaMpmChkExportSyms(alTail(syms), mset)
		}
	}
}

// Validate the header clauses: no export may name a macro and every clause is a proper list naming its target;
// imports are resolved (non-partially) against the supplied macro-free dependency modules.
func xaMpmChkHeaders(hdrs any, mset any) any {
	if (hdrs == nil) {
		return true
	} else {
		f := alHead(hdrs)
		hn := xaMpmHead(f)
		if (xaProperListP(f) == nil) {
			return xaMpmReject(alCat("malformed (", alCat(hn, " ...) clause")))
		} else if alEqual(hn, "export") {
			_c := xaMpmChkExportSyms(alTail(f), mset)
			return xaMpmChkHeaders(alTail(hdrs), mset)
		} else if (pairp(alTail(f)) == nil) {
			return xaMpmReject("malformed (import ...) clause")
		} else {
			return xaMpmChkHeaders(alTail(hdrs), mset)
		}
	}
}

// Exported names of the header `(export ...)` clauses, as an AVL set of lowercase strings.
func xaMpmExportSet(hdrs any, acc any) any {
	if (hdrs == nil) {
		return acc
	} else {
		f := alHead(hdrs)
		if alEqual(xaMpmHead(f), "export") {
			return xaMpmExportSet(alTail(hdrs), xaMpmPutSyms(alTail(f), acc))
		} else {
			return xaMpmExportSet(alTail(hdrs), acc)
		}
	}
}

// Add every non-nil symbol of a proper list to an AVL set of lowercase names.
func xaMpmPutSyms(syms any, acc any) any {
	if (pairp(syms) == nil) {
		return acc
	} else {
		return xaMpmPutSyms(
			alTail(syms),
			func() any { if (symbolp(alHead(syms)) && (!(alHead(syms) == nil))) { return xaAvlPut(stringDowncase(alStr(alHead(syms))), true, acc) }; return acc }(),
		)
	}
}

// AVL set of the lowercase names every top-level def form of `forms` defines.
func xaMpmDefNames(forms any, acc any) any {
	if (forms == nil) {
		return acc
	} else {
		nm := xaUmacAnyDefName(alHead(forms))
		return xaMpmDefNames(
			alTail(forms),
			func() any { if (nm == nil) { return acc }; return xaAvlPut(nm, true, acc) }(),
		)
	}
}

// Exported names defined before expansion that are missing afterwards (an exported helper must never be pruned).
func xaMpmChkExportsKept(names any, before any, after any) any {
	if (names == nil) {
		return true
	} else if ((!(xaAvlGet(alHead(names), before) == nil)) && (xaAvlGet(alHead(names), after) == nil)) {
		return xaMpmReject(alCat("expansion dropped exported definition ", alHead(names)))
	} else {
		return xaMpmChkExportsKept(alTail(names), before, after)
	}
}

// Reject any `(module ...)`, `(import ...)` or `(export ...)` form a macro expansion spliced into the module body.
func xaMpmChkNoDecls(forms any) any {
	if (forms == nil) {
		return true
	} else {
		hn := xaMpmHead(alHead(forms))
		if (alEqual(hn, "module") || alEqual(hn, "import") || alEqual(hn, "export")) {
			return xaMpmReject(alCat("macro expansion emitted (", alCat(hn, " ...)")))
		} else {
			return xaMpmChkNoDecls(alTail(forms))
		}
	}
}

// Pre-expansion checks of an unflattened module body (the `xa-umac-prep-opts` checks minus flattening); returns
// the first free gensym id.
func xaMpmBodyPrep(body any) any {
	_chk := xaCheckNoInternalSymsOnlyOpts(body, nil)
	_chkx := xaUmacChkNoXamDefs(body)
	_clash := xaUmacChkFnMacroClash(body, xaUmacTopMacroNames(body, nil))
	_tmc := xaTrChkMacroCollide(body, nil)
	return (xaUmacMaxMgLoop([]any{body}, 0) + 1)
}

// Post-expansion checks of the expanded module body (no spliced declarations, no internal ops), then dead private
// macro-helper pruning.
func xaMpmBodyPost(out0 any, hset any) any {
	_dchk := xaMpmChkNoDecls(out0)
	_ichk := xaCheckNoInternalOpsOpts(out0, nil)
	return xaUmacPruneDeadHelpers(out0, hset)
}

// Reference prep: the standard frontend's checks and full (non-partial) module flattening, so every import must
// resolve to a supplied module; returns `(start-id . flattened-forms)`.
func xaMpmFlatPrep(forms any) any {
	_chk := xaCheckNoInternalSymsOnlyOpts(forms, nil)
	_chkx := xaUmacChkNoXamDefs(forms)
	_nchk := xaModChkNestedModimp(forms)
	mforms := xaExpandModulesIfOpt(forms, nil, nil)
	_pchk := xaModEnforcePrivs(mforms)
	_clash := xaUmacChkFnMacroClash(mforms, xaUmacTopMacroNames(mforms, nil))
	_tmc := xaTrChkMacroCollide(mforms, nil)
	return alCons((xaUmacMaxMgLoop([]any{mforms}, 0) + 1), mforms)
}

// Reference post: strip macro-time helper copies, enforce module privacy, check internal ops, prune dead helpers.
func xaMpmFlatPost(out0 any, hset any) any {
	out1 := xaModEnforcePrivs(xaMhStrip(out0))
	_ichk := xaCheckNoInternalOpsOpts(out1, nil)
	return xaUmacPruneDeadHelpers(out1, hset)
}

// Collect every lowercased symbol name appearing anywhere in `stk` into an AVL set.
func xaMpmSymSetLoop(stk any, acc any) any {
	if (stk == nil) {
		return acc
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if symbolp(x) {
			return xaMpmSymSetLoop(rem, xaAvlPut(stringDowncase(alStr(x)), true, acc))
		} else if pairp(x) {
			return xaMpmSymSetLoop(alCons(alHead(x), alCons(alTail(x), rem)), acc)
		} else if vecp(x) {
			return xaMpmSymSetLoop(xaUmacPushVec(x, 0, alLen(x), rem), acc)
		} else {
			return xaMpmSymSetLoop(rem, acc)
		}
	}
}

// Verify every symbol in a Wave >= 1 form list already appeared in `allowed`, is a gensym, is module-qualified, or
// names an unshadowable syntax keyword; reject dynamically synthesized unqualified symbols before Wave >= 1 runs.
func xaMpmChkWaveSymsLoop(stk any, allowed any) any {
	if (stk == nil) {
		return true
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if symbolp(x) {
			low := stringDowncase(alStr(x))
			if ((!(xaAvlGet(low, allowed) == nil)) ||
				(!(xaMpmMgSpan(low) == nil)) ||
				(stringFind(low, "/", 0) >= 0) ||
				alEqual(low, "__xa_vec_lit") ||
				alEqual(low, "__xa_mod_top") ||
				alEqual(low, "progn") ||
				alEqual(low, "quote") ||
				alEqual(low, "quasiquote") ||
				alEqual(low, "unquote") ||
				alEqual(low, "unquote-splicing")) {
				return xaMpmChkWaveSymsLoop(rem, allowed)
			} else {
				panic(alCat("multi-wave macro synthesized new symbol ", low))
			}
		} else if pairp(x) {
			return xaMpmChkWaveSymsLoop(alCons(alHead(x), alCons(alTail(x), rem)), allowed)
		} else if vecp(x) {
			return xaMpmChkWaveSymsLoop(xaUmacPushVec(x, 0, alLen(x), rem), allowed)
		} else {
			return xaMpmChkWaveSymsLoop(rem, allowed)
		}
	}
}

// Run the sandboxed macro waves over `forms` (sandbox batches cannot nest in `xa-try`, so the daemon-safe
// `xa-umac-run-pass-try-mpm` guards only the host-side steps and rejects multi-wave dynamic symbol synthesis);
// returns `(forms . hset)` or rejects.
// !caps: (!try !jit)
func xaMpmRunWaves(what any, forms any, startId any) any {
	allowed := xaMpmSymSetLoop([]any{forms}, nil)
	res := xaUmacRunPassTryMpm(forms, startId, 0, nil, xaUmacTotalFuel(), nil, nil, allowed)
	if alTruthy(alHead(res)) {
		return alTail(res)
	} else {
		return xaMpmReject(alCat(what, alCat(": ", func() any { if stringp(alTail(res)) { return alTail(res) }; return formatSexp(alTail(res)) }())))
	}
}

// Flatten an already macro-free program exactly as a downstream build would (full non-partial flattening).
func xaMpmFlatten(forms any) any {
	_chk := xaCheckNoInternalOps(forms)
	_nchk := xaModChkNestedModimp(forms)
	return xaModEnforcePrivs(xaExpandModulesIfOpt(forms, nil, nil))
}

// Gensym id span of a (lowercased) symbol name: `(start . end)` of `__mg_<digits>` (end at the `_` after the digits),
// or nil when the name carries no gensym.
func xaMpmMgSpan(s any) any {
	i := stringFind(s, "__mg_", 0)
	if (i < 0) {
		return nil
	} else {
		j := xaMpmDigitsEnd(s, (i + 5), alLen(s))
		if ((j > (i + 5)) && (j < alLen(s)) && alEqual(alAt(s, j), 95)) {
			return alCons(i, j)
		} else {
			return nil
		}
	}
}

// Index of the first non-digit byte of `s` at or after `i`.
func xaMpmDigitsEnd(s any, i any, n any) any {
	if ((i < n) && (alAt(s, i) >= 48) && (alAt(s, i) <= 57)) {
		return xaMpmDigitsEnd(s, (i + 1), n)
	} else {
		return i
	}
}

// Flatten an S-expression into canonical tokens (reversed), renumbering gensym ids by first occurrence so two
// expansions that differ only in gensym numbering compare equal; `nid` counts the ids seen so far. Plain symbols
// keep their exact case (tag "s") and renumbered gensyms use their own tag "g" so they never alias a literal name.
func xaMpmCanonLoop(stk any, acc any, idmap any, nid any) any {
	if (stk == nil) {
		return acc
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if (x == nil) {
			return xaMpmCanonLoop(rem, alCons(alCons("n", nil), acc), idmap, nid)
		} else if symbolp(x) {
			s := alStr(x)
			sp := xaMpmMgSpan(stringDowncase(s))
			if (sp == nil) {
				return xaMpmCanonLoop(rem, alCons(alCons("s", s), acc), idmap, nid)
			} else {
				id := alSub(s, (alHead(sp) + 5), alTail(sp))
				hit := xaAvlGet(id, idmap)
				k := func() any { if (hit == nil) { return nid }; return alTail(hit) }()
				cs := alCat(alSub(s, 0, alHead(sp)), alCat("__mg_c", alCat(alStr(k), alSub(s, alTail(sp), alLen(s)))))
				return xaMpmCanonLoop(
					rem,
					alCons(alCons("g", cs), acc),
					func() any { if (hit == nil) { return xaAvlPut(id, k, idmap) }; return idmap }(),
					func() any { if (hit == nil) { return (nid + 1) }; return nid }(),
				)
			}
		} else if pairp(x) {
			return xaMpmCanonLoop(
				alCons(alHead(x), alCons(alTail(x), rem)),
				alCons(alCons("p", nil), acc),
				idmap,
				nid,
			)
		} else if vecp(x) {
			return xaMpmCanonLoop(
				xaUmacPushVec(x, 0, alLen(x), rem),
				alCons(alCons("v", alLen(x)), acc),
				idmap,
				nid,
			)
		} else {
			return xaMpmCanonLoop(rem, alCons(alCons("a", x), acc), idmap, nid)
		}
	}
}

// Compare two canonical token lists element by element (tag and payload `equal`).
func xaMpmTokensEq(as any, bs any) any {
	if ((as == nil) && (bs == nil)) {
		return true
	} else if ((as == nil) || (bs == nil)) {
		return nil
	} else if (alEqual(alHead(alHead(as)), alHead(alHead(bs))) &&
		alEqual(alTail(alHead(as)), alTail(alHead(bs)))) {
		return xaMpmTokensEq(alTail(as), alTail(bs))
	} else {
		return nil
	}
}

// True when two form lists are identical up to a consistent renumbering of gensym ids.
func xaMpmAlphaEq(a any, b any) any {
	return xaMpmTokensEq(xaMpmCanonLoop([]any{a}, nil, nil, 0), xaMpmCanonLoop([]any{b}, nil, nil, 0))
}

// Unwrap an `xa-try` result vector, turning any failure into a fail-closed `NOT_PRIVATE_MODULE:` rejection.
func xaMpmUnwrap(what any, r any) any {
	if alEqual(alAt(r, 0), alSym("ok")) {
		return alAt(r, 1)
	} else {
		return xaMpmReject(alCat(what, alCat(": ", func() any { if stringp(alAt(r, 1)) { return alAt(r, 1) }; return formatSexp(alAt(r, 1)) }())))
	}
}

// Validate one module form's shape (proper list, valid module name); `what` names it in the rejection.
func xaMpmChkModShape(f any, what any) any {
	if ((!(alEqual(xaMpmHead(f), "module"))) || (xaProperListP(f) == nil)) {
		return xaMpmReject(alCat(what, " must be a (module ...) form"))
	} else if ((pairp(alTail(f)) == nil) ||
		(symbolp(nth(1, f)) == nil) ||
		(nth(1, f) == nil) ||
		(xaModValidNameP(stringDowncase(alStr(nth(1, f)))) == nil)) {
		return xaMpmReject(alCat("invalid module name in ", what))
	} else {
		return true
	}
}

// Validate the dependency modules preceding the target: each is a well-formed `(module ...)` with no `defmacro`
// and no nested module, so it expands identically in the reference and the module-preserving pipelines.
func xaMpmChkDeps(deps any) any {
	if (alTail(deps) == nil) {
		return true
	} else {
		d := alHead(deps)
		_s := xaMpmChkModShape(d, "dependency")
		_m := func() any { if alTruthy(xaUmacHasDefmacroP([]any{d})) { return xaMpmReject(alCat("dependency module ", alCat(stringDowncase(alStr(nth(1, d))), " defines a defmacro"))) }; return true }()
		_n := xaMpmSplitBody(alTail(alTail(d)), nil, nil)
		return xaMpmChkDeps(alTail(deps))
	}
}

// All but the last element of a non-empty proper list, in order.
func xaMpmButlast(xs any, acc any) any {
	if (alTail(xs) == nil) {
		return reverse(acc)
	} else {
		return xaMpmButlast(alTail(xs), alCons(alHead(xs), acc))
	}
}

// Last element of a non-empty proper list.
func xaMpmLast(xs any) any {
	if (alTail(xs) == nil) {
		return alHead(xs)
	} else {
		return xaMpmLast(alTail(xs))
	}
}

// Expand only the private `defmacro`s of the last module of `(dep_1 ... dep_k target)` while keeping its
// `(module M (import ...) (export ...) ...)` wrapper, so a library module can be pre-expanded and cached
// independently of its importers. The `dep_i` are macro-free modules the target may import; every import must
// resolve against them (full non-partial flattening). Fails closed with `NOT_PRIVATE_MODULE: <reason>` unless the
// target exports no macro and the printed target, read back, prefixed with the deps and flattened, matches the
// standard flatten-then-expand frontend over the whole program up to gensym numbering. Returns only the target text.
// !caps: (!try !jit)
func xaExpandModulePrivateMacrosSource(forms0 any) any {
	if ((pairp(forms0) == nil) || (xaProperListP(forms0) == nil)) {
		return xaMpmReject("input must be a non-empty list of (module ...) forms ending in exactly one target module")
	} else {
		_d := xaMpmChkDeps(forms0)
		_t := xaMpmChkModShape(xaMpmLast(forms0), "target")
		forms := xaMpmUnwrap(
			"reader",
			xaTry(
				func() any {
					return xaNormVecLits(forms0)
				},
			),
		)
		deps := xaMpmButlast(forms, nil)
		mf := xaMpmLast(forms)
		mname := nth(1, mf)
		sp := xaMpmSplitBody(alTail(alTail(mf)), nil, nil)
		hdrs := alHead(sp)
		body := alTail(sp)
		mset := xaMpmMacroNames(body, nil)
		if (mset == nil) {
			return xaMpmReject("module defines no defmacro")
		} else {
			_h := xaMpmChkHeaders(hdrs, mset)
			rprep := xaMpmUnwrap(
				"reference expansion",
				xaTry(
					func() any {
						return xaMpmFlatPrep(forms)
					},
				),
			)
			rres := xaMpmRunWaves("reference expansion", alTail(rprep), alHead(rprep))
			ref := xaMpmUnwrap(
				"reference expansion",
				xaTry(
					func() any {
						return xaMpmFlatPost(alHead(rres), alTail(rres))
					},
				),
			)
			bstart := xaMpmUnwrap(
				"private expansion",
				xaTry(
					func() any {
						return xaMpmBodyPrep(body)
					},
				),
			)
			bres := xaMpmRunWaves("private expansion", body, bstart)
			ebody := xaMpmUnwrap(
				"private expansion",
				xaTry(
					func() any {
						return xaMpmBodyPost(alHead(bres), alTail(bres))
					},
				),
			)
			exps := xaMpmExportSet(hdrs, nil)
			_k := xaMpmChkExportsKept(
				xaAvlKeysStk([]any{exps}, nil),
				xaMpmDefNames(body, nil),
				xaMpmDefNames(ebody, nil),
			)
			_sv := func() any { if (alTruthy(xaEsqLoop(ebody, map[any]any{})) || alTruthy(xaEsqLoop(ref, map[any]any{}))) { return xaMpmReject("macro expansion shares a vector literal") }; return true }()
			out := alCons(alSym("module"), alCons(mname, xaAppendFast(hdrs, ebody)))
			txt := xaMpmUnwrap(
				"format",
				xaTry(
					func() any {
						return xaFmtSrcProgLoop([]any{out}, nil, xaStdLparen(), xaStdRparen())
					},
				),
			)
			back := xaMpmUnwrap(
				"re-read",
				xaTry(
					func() any {
						return xaNormVecLits(xaStdParseLisp(txt))
					},
				),
			)
			_one := func() any { if (pairp(back) && (alTail(back) == nil)) { return true }; return xaMpmReject("re-read yielded more than one form") }()
			chk := xaMpmUnwrap(
				"re-flatten",
				xaTry(
					func() any {
						return xaMpmFlatten(xaAppendFast(deps, back))
					},
				),
			)
			if alTruthy(xaMpmAlphaEq(xaNormVecLits(ref), xaNormVecLits(chk))) {
				return txt
			} else {
				return xaMpmReject("module-preserving expansion differs from the flattened reference expansion")
			}
		}
	}
}

