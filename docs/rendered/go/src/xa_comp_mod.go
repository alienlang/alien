// [Alien pure view (go) | 248 fns, 0 structs | 16 effectful]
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
	case AlPair:
		y, ok := b.(AlPair)
		return ok && alEqual(x.Head, y.Head) && alEqual(x.Tail, y.Tail)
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

// Return `cflags` with slot 6 (`no-tc`) and slot 8 (`strict-tc`) set, preserving slots 0..5, slot 7 (`pend`), slot 9 (`mt-opts`), slot 10 (`acr-preempt`), and slot 11.
func xaCflagsWithTc(cflags any, noTc any, strictTc any) any {
	pend := xaNthSafe(7, cflags)
	mt := xaNthSafe(9, cflags)
	acr := xaNthSafe(10, cflags)
	if ((noTc == nil) && (strictTc == nil)) {
		return cflags
	} else {
		return xaCflagsKeep11(xaCflagsTcCore(cflags, noTc, strictTc, pend, mt, acr), cflags)
	}
}

// Slots 0..10 of `cflags` with `no-tc`/`strict-tc` applied (xa-cflags-with-tc re-attaches slot 11 afterwards).
func xaCflagsTcCore(cflags any, noTc any, strictTc any, pend any, mt any, acr any) any {
	if (!(acr == nil)) {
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
			acr,
		}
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

// `ncf` with slot 11 (the `fp-contract=fast` key) of the original `cf` re-attached, padding with nil; `ncf` itself when
// `cf` has no slot 11, so every rebuilder keeps the default flag list (and every object) byte-identical.
func xaCflagsKeep11(ncf any, cf any) any {
	k := xaNthSafe(11, cf)
	if (k == nil) {
		return ncf
	} else {
		return xaXaoCflagsPut11(ncf, 0, k, nil)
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

// Return `mt-opts` with slot 7 (`strict-c-abi`) set when `strict-p` is non-nil, preserving slots 0..6; else `mo` unchanged.
func xaMtOptsWithStrictCAbi(mo any, strictP any) any {
	if (strictP == nil) {
		return mo
	} else {
		return []any{
			func() any { if pairp(mo) { return xaNthSafe(0, mo) }; return nil }(),
			func() any { if pairp(mo) { return xaNthSafe(1, mo) }; return nil }(),
			func() any { if pairp(mo) { return xaNthSafe(2, mo) }; return nil }(),
			func() any { if pairp(mo) { return xaNthSafe(3, mo) }; return "" }(),
			func() any { if pairp(mo) { return xaNthSafe(4, mo) }; return 0 }(),
			func() any { if pairp(mo) { return xaNthSafe(5, mo) }; return 0 }(),
			func() any { if pairp(mo) { return xaNthSafe(6, mo) }; return nil }(),
			true,
		}
	}
}

// Construct `mt-opts` with optional AArch64 LSE/dotprod overrides and CLI `--strict-c-abi` flag attached.
// !caps: (!io !try)
func xaMtOptsMkCli(tgtDesc any, outObjP any, libModeP any, libPrefix any, minos any, sdkVer any, lseMode any) any {
	return xaBeA64MtOptsWithDotprod(
		xaMtOptsWithStrictCAbi(
			xaBeA64MtOptsWithLse(xaMtOptsMk(tgtDesc, outObjP, libModeP, libPrefix, minos, sdkVer), lseMode),
			xaFfiCliStrictCAbiP(),
		),
		xaBeA64CliDotprodP(),
	)
}

// Return non-nil when `--strict-c-abi` is active on `mod` (`mt-opts` slot 7).
func xaCmodStrictCAbiP(mod any) any {
	mo := xaCmodMtOpts(mod)
	return (pairp(mo) && (!(xaNthSafe(7, mo) == nil)))
}

// Return `cflags` with slot 9 (`mt-opts`) attached while preserving slots 0..8, slot 10 (`acr-preempt`) and slot 11.
func xaCflagsWithMt(cflags any, mtOpts any) any {
	if (mtOpts == nil) {
		return cflags
	} else {
		acr := xaNthSafe(10, cflags)
		return xaCflagsKeep11(
			func() any {
				if (!(acr == nil)) {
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
						acr,
					}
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
			}(),
			cflags,
		)
	}
}

// Report whether ACR preemption is active on `mod` (`cflags` slot 10).
func xaCmodAcrPreemptP(mod any) any {
	return (!(xaNthSafe(10, xaCmodCflags(mod)) == nil))
}

// Return `mod` with `cflags` slot 10 (`acr-preempt`) set while preserving slots 0..9 and slot 11.
func xaCmodWithAcrPreempt(mod any) any {
	cf := xaCmodCflags(mod)
	return xaCmodSetCflags(
		mod,
		xaCflagsKeep11(
			[]any{
				xaNthSafe(0, cf),
				xaNthSafe(1, cf),
				xaNthSafe(2, cf),
				xaNthSafe(3, cf),
				xaNthSafe(4, cf),
				xaNthSafe(5, cf),
				xaNthSafe(6, cf),
				xaNthSafe(7, cf),
				xaNthSafe(8, cf),
				xaNthSafe(9, cf),
				true,
			},
			cf,
		),
	)
}

// Compute and cache per-function return-value counts in `cflags` once when `--trace` is active.
func xaTraceCacheRetcounts(mod any) any {
	if (xaCmodTraceFn(mod) == nil) {
		return mod
	} else {
		cf := xaCmodCflags(mod)
		return xaCmodSetCflags(
			mod,
			xaCflagsKeep11(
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
				cf,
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
		return []any{maxs, alWrap((w + 2)), mod}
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
		a1 := alCons([]any{9, "rt_f64_box"}, alCons([]any{79, 0, 0}, alCons([]any{4, 0, xaBeA64F64ToBits(qv)}, acc)))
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
// An f64 is boxed directly from its exact IEEE-754 bits via `rt_f64_box` (avoids pulling the decimal parser/BigInt stack).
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
		return alCons(ctx, xaEmit(mod, movRi(0, xaBeA64F64ToBits(qv)), movqXr(0, 0), call("rt_f64_box")))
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

// Determine the list of externally visible exported function names (explicit exports, or all non-private functions),
// leaving out the Wave-T14 linked private functions (`xa-tgx-marked`): they are linkable symbols for a sibling's
// template instances, never names a host or sandbox may resolve.
func xaExportNamesFor(mod any) any {
	exps := xaCmodXcmexports(mod)
	names := func() any { if ((exps == nil) == nil) { return xaFilterExportNames(xaCmodXcmfunord(mod), xaBuildNameSet(exps, nil), nil) }; return xaShakeCollectPub(xaCmodXcmfunord(mod), xaCmodXcmlocals(mod), nil) }()
	tgx := xaTgxMarked(mod)
	if (tgx == nil) {
		return names
	} else {
		return xaTgxDropNames(names, xaTgxUnion(tgx, nil), nil)
	}
}

// True when exported function `nm` declares a unique (`!`) parameter in the module's uniqueness table `utbl`.
func xaExportUniqP(nm any, utbl any) any {
	uhit := xaUqUtblGet(nm, utbl)
	return alAnd(
		(!(uhit == nil)),
		func() any {
			return alAnd((!(alTail(uhit) == nil)), func() any { return xaUqAnyNonnullP(alHead(alTail(uhit))) })
		},
	)
}

// Drop imported-module functions (qualified `mod/name`) that take unique parameters: they are library kit
// internals (for example `crypto_mlkem_ntt/ntt-at`) that other modules call, never host entry points, so the
// host-resolvable export table leaves them out instead of rejecting the whole program.
func xaHostExportFilter(names any, utbl any, acc any) any {
	if (names == nil) {
		return reverse(acc)
	} else {
		nm := alHead(names)
		if ((xaModLastSlash(nm, 0, -1) >= 0) && alTruthy(xaExportUniqP(nm, utbl))) {
			return xaHostExportFilter(alTail(names), utbl, acc)
		} else {
			return xaHostExportFilter(alTail(names), utbl, alCons(nm, acc))
		}
	}
}

// Names a host (`xa_exports_table`, JIT and sandbox calls by name) may resolve: xa-export-names-for without the
// unique-parameter functions of imported modules.
func xaHostExportNamesFor(mod any) any {
	return xaHostExportFilter(xaExportNamesFor(mod), xaCmodUtbl(mod), nil)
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
// xa-host-export-names-for (the (export ...) set, else every non-def- function, minus imported-module functions with
// unique params, which the host cannot resolve), so reject unique params on the remaining names.
func xaCheckJitExportUniq(mod any) any {
	_ok := xaJitExportUniqLoop(xaHostExportNamesFor(mod), xaCmodUtbl(mod))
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

// Advance `i` past contiguous ASCII decimal digits in `s` up to `n`.
func xaSkipDigits(s any, i any, n any) any {
	if ((i < n) &&
		alTruthy(func() any {
			c := alAt(s, i)
			return ((c >= 48) && (c <= 57))
		}())) {
		return xaSkipDigits(s, alWrap((i + 1)), n)
	} else {
		return i
	}
}

// Skip an optional parallel-chunk prefix `_c<digits>_` starting at `pos` in `lbl`, returning the index after it.
func xaSkipChunkPfx(lbl any, pos any, n any) any {
	if ((alWrap((n - pos)) >= 4) && alTruthy(stringEqAt(lbl, pos, "_c"))) {
		p := xaSkipDigits(lbl, alWrap((pos + 2)), n)
		if ((p > alWrap((pos + 2))) && (p < n) && (alAt(lbl, p) == 95)) {
			return alWrap((p + 1))
		} else {
			return pos
		}
	} else {
		return pos
	}
}

// Extract the owning function id encoded in a lifted-lambda closure label (`<objpfx>[_c<k>_]xclo_lam_f<fid>_*`), or `nil`.
func xaParseLamBtblFid(lbl any, objpfx any) any {
	pl := alLen(objpfx)
	n := alLen(lbl)
	if ((n >= alWrap((pl + 12))) && ((pl == 0) || alTruthy(stringEqAt(lbl, 0, objpfx)))) {
		p := xaSkipChunkPfx(lbl, pl, n)
		if ((alWrap((n - p)) >= 12) && alTruthy(stringEqAt(lbl, p, "xclo_lam_f"))) {
			return xaParseUintUntil(lbl, alWrap((p + 10)), n, 95, 0, nil)
		} else {
			return nil
		}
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
	fwd := reverse(xs)
	r := xaAirPoolRawDataLoop(fwd, map[any]any{}, map[any]any{}, nil)
	aliases := alHead(r)
	if (alLen(aliases) == 0) {
		return fwd
	} else {
		return xaAirPoolRawDataAliases(alTail(r), aliases, nil)
	}
}

// Assemble user data, optionally pooling native constants and appending the native backtrace extension.
func xaBuildUserDataOpts(mod any, poolP any, btblP any) any {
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
	d11 := xaEmitDataExportsBody(xaHostExportNamesFor(mod), mod, d10)
	d12 := func() any { if alTruthy(btblP) { return xaEmitDataBtbl(mod, d11) }; return d11 }()
	__th_1 := d12
	__th_2 := xaEmitExportsTermOnto(__th_1)
	__th_3 := xaEmitDataProfTable(mod, __th_2)
	return reverse(__th_3)
}

// Append the metadata used to symbolize native return addresses, after the public export entries.
func xaEmitDataBtbl(mod any, acc any) any {
	__th_1 := acc
	__th_2 := xaEmitExportsBtblTermOnto(__th_1)
	__th_3 := xaEmitDataExportsBody(xaCmodXcmfunord(mod), mod, __th_2)
	return xaEmitDataLamBtblLoop(xaCmodXcmdata(mod), mod, __th_3)
}

// Preserve the original data layout for JIT and other emitters not using the portable AOT constant pool.
func xaBuildUserData(mod any) any {
	return xaBuildUserDataOpts(mod, nil, true)
}

// Emit static function name C-strings (`xen_*`) and closures (`xclo_*`) only for labels present in `live-m`.
// local
func xaEmitDataFnclosLive(names any, mod any, liveM any, acc any) any {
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
		a1 := func() any { if alTruthy(xaSbHasP(elbl, liveM)) { return xaRtDataCstr(elbl, fname, acc) }; return acc }()
		a2 := func() any { if alTruthy(xaSbHasP(clbl, liveM)) { return xaRtDataBclo(clbl, flbl, arity, a1) }; return a1 }()
		return xaEmitDataFnclosLive(alTail(names), mod, liveM, a2)
	}
}

// Select pooling only for native AOT finalization; code and labels have all been collected at this point.
func xaBuildUserDataPooled(mod any) any {
	return xaBuildUserDataOpts(mod, true, true)
}

// Pooled user data shaking dead `xa_exports_table`, `btbl`, `xen_*`, `xclo_*`, and `xa_prof_table` when unreferenced.
func xaBuildUserDataShaken(mod any, liveM any) any {
	if ((liveM == nil) || alTruthy(xaSbHasP("xa_exports_table", liveM))) {
		return xaBuildUserDataOpts(mod, true, true)
	} else {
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
		d8b := xaRevPrepend(xaAirPoolRawData(xaCmodXcmdata(mod)), d8)
		d9 := xaEmitDataFnclosLive(xaCmodXcmfunord(mod), mod, liveM, d8b)
		d10 := func() any { if alTruthy(xaSbHasP("xa_prof_table", liveM)) { return xaEmitDataProfTable(mod, d9) }; return d9 }()
		return reverse(d10)
	}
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

// Pack bytes `[lo, hi)` (`1 <= hi - lo <= 6`) of `s` little-endian into a fixnum code chunk (`len` in bits 56..63).
// local
func xaParPackStrWord(s any, lo any, hi any, shift any, acc any) any {
	if (lo >= hi) {
		return acc
	} else {
		return xaParPackStrWord(
			s,
			alWrap((lo + 1)),
			hi,
			alWrap((shift + 8)),
			(acc | alWrap(alShl(alAt(s, lo), shift))),
		)
	}
}

// Count total packed `i64-vec` words in reversed code accumulator `cacc` with zero allocations.
// local
func xaParCountCacc(cacc any, acc int64) int64 {
	if (cacc == nil) {
		return acc
	} else {
		el := alHead(cacc)
		return xaParCountCacc(
			alTail(cacc),
			alWrap((acc + func() any { if stringp(el) { return alWrap(alDiv(alWrap((alLen(el) + 5)), 6)) }; return 1 }())),
		)
	}
}

// Fill `!i64-vec` `out` in reverse from `dst` downward for string bytes `[0, pos)` of `s`, then resume `xa-par-fill-cacc`.
// local
// !unique: out: !i64-vec
func xaParFillStr(s any, pos int64, cacc any, revIdx int64, dst int64, out []int64, relsFwd any) any {
	if (pos <= 0) {
		return xaParFillCacc(cacc, revIdx, dst, out, relsFwd)
	} else {
		k := func() any { if (pos >= 6) { return 6 }; return pos }()
		lo := alWrap((pos - k))
		w := xaParPackStrWord(s, lo, pos, 0, alWrap(alShl(k, 56)))
		return xaParFillStr(
			s,
			lo,
			cacc,
			alWrap((revIdx + 1)),
			alWrap((dst - 1)),
			i64VecSet(out, dst, w),
			relsFwd,
		)
	}
}

// Fill `!i64-vec` `out` in place from `dst` downward while collecting indexed relocations in `rels-fwd`.
// local
// !unique: out: !i64-vec
func xaParFillCacc(cacc any, revIdx int64, dst int64, out []int64, relsFwd any) any {
	if (cacc == nil) {
		return []any{revIdx, out, relsFwd}
	} else {
		el := alHead(cacc)
		if pairp(el) {
			return xaParFillCacc(
				alTail(cacc),
				alWrap((revIdx + 1)),
				alWrap((dst - 1)),
				out,
				alCons(alCons(revIdx, el), relsFwd),
			)
		} else if stringp(el) {
			return xaParFillStr(el, alLen(el), alTail(cacc), revIdx, dst, out, relsFwd)
		} else {
			return xaParFillCacc(
				alTail(cacc),
				alWrap((revIdx + 1)),
				alWrap((dst - 1)),
				i64VecSet(out, dst, el),
				relsFwd,
			)
		}
	}
}

// Split a raw byte-string chunk in reverse code accumulator `cacc` into 1..6 byte packed fixnum chunks for `i64-vec`.
// local
func xaParPackStr(s any, pos any, cacc any, revIdx any, pkFwd any, relsFwd any) any {
	if (pos <= 0) {
		return xaParPackCacc(cacc, revIdx, pkFwd, relsFwd)
	} else {
		k := func() any { if (pos >= 6) { return 6 }; return pos }()
		lo := alWrap((pos - k))
		w := xaParPackStrWord(s, lo, pos, 0, alWrap(alShl(k, 56)))
		return xaParPackStr(s, lo, cacc, alWrap((revIdx + 1)), alCons(w, pkFwd), relsFwd)
	}
}

// Pack a chunk's mixed byte-word/relocation accumulator into a compact `i64-vec` plus an indexed relocation list for fast worker transfer.
func xaParPackCacc(cacc any, revIdx any, pkFwd any, relsFwd any) any {
	if ((revIdx == 0) && (pkFwd == nil) && (relsFwd == nil)) {
		total := xaParCountCacc(cacc, 0)
		if (total == 0) {
			return []any{0, i64VecMake(0, 0), nil}
		} else {
			return xaParFillCacc(cacc, 0, alWrap((total - 1)), i64VecMake(total, 0), nil)
		}
	} else if (cacc == nil) {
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
		} else if stringp(el) {
			return xaParPackStr(el, alLen(el), alTail(cacc), revIdx, pkFwd, relsFwd)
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

// Pre-intern one node directly along list spines, skipping symbol/fixnum heads with zero stack consing while
// preserving exact left-to-right literal intern order.
func xaParPreinternNode(cur any, rem any, mod any) any {
	if pairp(cur) {
		hd := alHead(cur)
		tl := alTail(cur)
		if alEq(hd, alSym("quote")) {
			m1 := func() any {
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
			}()
			if (rem == nil) {
				return m1
			} else {
				return xaParPreinternNode(alHead(rem), alTail(rem), m1)
			}
		} else if (alEq(hd, alSym("case")) && pairp(tl)) {
			pr := xaParPreinternCaseCls(alTail(tl), mod, alCons(alHead(tl), rem))
			return xaParPreinternLoop(alTail(pr), alHead(pr))
		} else if pairp(hd) {
			return xaParPreinternNode(
				hd,
				func() any { if (tl == nil) { return rem }; return alCons(tl, rem) }(),
				mod,
			)
		} else if (symbolp(hd) || (hd == nil)) {
			if (!(tl == nil)) {
				return xaParPreinternNode(tl, rem, mod)
			} else if (rem == nil) {
				return mod
			} else {
				return xaParPreinternNode(alHead(rem), alTail(rem), mod)
			}
		} else if stringp(hd) {
			m1 := alTail(xaCmodInternStr(hd, mod))
			if (!(tl == nil)) {
				return xaParPreinternNode(tl, rem, m1)
			} else if (rem == nil) {
				return m1
			} else {
				return xaParPreinternNode(alHead(rem), alTail(rem), m1)
			}
		} else if numberp(hd) {
			m1 := func() any { if alTruthy(xaFixnumFits(hd)) { return mod }; return alTail(xaCmodInternBig(alStr(hd), mod)) }()
			if (!(tl == nil)) {
				return xaParPreinternNode(tl, rem, m1)
			} else if (rem == nil) {
				return m1
			} else {
				return xaParPreinternNode(alHead(rem), alTail(rem), m1)
			}
		} else if vecp(hd) {
			return xaParPreinternLoop(
				xaParPushVec(
					hd,
					(alLen(hd) - 1),
					func() any { if (tl == nil) { return rem }; return alCons(tl, rem) }(),
				),
				mod,
			)
		} else if (!(tl == nil)) {
			return xaParPreinternNode(tl, rem, mod)
		} else if (rem == nil) {
			return mod
		} else {
			return xaParPreinternNode(alHead(rem), alTail(rem), mod)
		}
	} else if stringp(cur) {
		m1 := alTail(xaCmodInternStr(cur, mod))
		if (rem == nil) {
			return m1
		} else {
			return xaParPreinternNode(alHead(rem), alTail(rem), m1)
		}
	} else if numberp(cur) {
		m1 := func() any { if alTruthy(xaFixnumFits(cur)) { return mod }; return alTail(xaCmodInternBig(alStr(cur), mod)) }()
		if (rem == nil) {
			return m1
		} else {
			return xaParPreinternNode(alHead(rem), alTail(rem), m1)
		}
	} else if vecp(cur) {
		return xaParPreinternLoop(xaParPushVec(cur, (alLen(cur) - 1), rem), mod)
	} else if (rem == nil) {
		return mod
	} else {
		return xaParPreinternNode(alHead(rem), alTail(rem), mod)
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
			xaDwsMergeDbgCmod(mod1b, cres, 11),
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
	dataMap := xaAirBuildDataMapLoop(xaAirModData(hmod), map[any]any{})
	sb := (!(xaCmodSandboxP(cmod0) == nil))
	lmod := func() any { if alTruthy(sb) { return xaAirOptVerifyHmod(true, hmod) }; return xaAirOptCompileHmod(nil, hmod) }()
	lfuncs := xaAirModFuncs(lmod)
	fnLblMap := xaAirRegLiftedLamsLoop(lfuncs, fnLblMap0, 0)
	cmod0b := xaAirEmitLamClos(lfuncs, fnLblMap, topFn, cmod0)
	target := xaAirRaTargetX64()
	fSp := xaAirSplitTopFn(lfuncs, topFn, xaCmodXcmfuns(cmod0b), nil, nil)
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
			} else if alTruthy(xaRefNeedsP(modded)) {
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

// Proper-list length >= 0, or -1 if improper (shared by direct host macro walker and module resolver).
func xaUmacFwLen(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else if pairp(xs) {
		return xaUmacFwLen(alTail(xs), alWrap((acc + 1)))
	} else {
		return -1
	}
}

// Bind one parameter spec `p` into lexical map `lex` (mirror of `__xam_bind_one`).
func xaUmacFwBindOne(p any, lex any) any {
	s := func() any { if pairp(p) { return alHead(p) }; return p }()
	if (symbolp(s) && (!(s == nil))) {
		sn := stringDowncase(alStr(s))
		if alEqual(sn, "&rest") {
			return lex
		} else {
			return alPut(lex, sn, true)
		}
	} else {
		return lex
	}
}

// Bind all parameter specs `ps` into lexical map `lex`.
func xaUmacFwBindPs(ps any, lex any) any {
	if (ps == nil) {
		return lex
	} else if pairp(ps) {
		return xaUmacFwBindPs(alTail(ps), xaUmacFwBindOne(alHead(ps), lex))
	} else {
		return xaUmacFwBindOne(ps, lex)
	}
}

// Collect pattern-bound variable names into `lex` (returns `nil` on `record` pattern to fall back to sandbox JIT).
// local
func xaUmacFwPatLexL(stk any, lex any) any {
	if (stk == nil) {
		return lex
	} else {
		p := alHead(stk)
		rem := alTail(stk)
		if ((p == nil) || alEq(p, true) || numberp(p) || stringp(p)) {
			return xaUmacFwPatLexL(rem, lex)
		} else if symbolp(p) {
			s := stringDowncase(alStr(p))
			return xaUmacFwPatLexL(
				rem,
				func() any { if alEqual(s, "_") { return lex }; return alPut(lex, s, true) }(),
			)
		} else if pairp(p) {
			hd := alHead(p)
			if (symbolp(hd) &&
				(alEqual(stringDowncase(alStr(hd)), "quote") ||
					alEqual(stringDowncase(alStr(hd)), "__xa_vec_lit"))) {
				return xaUmacFwPatLexL(rem, lex)
			} else if (symbolp(hd) && alEqual(stringDowncase(alStr(hd)), "record")) {
				return nil
			} else if (symbolp(hd) && alEqual(alStr(hd), ":") && (xaUmacFwLen(p, 0) == 3)) {
				return xaUmacFwPatLexL(alCons(nth(1, p), rem), lex)
			} else {
				return xaUmacFwPatLexL(xaModPushAny(alTail(p), rem), lex)
			}
		} else {
			return xaUmacFwPatLexL(rem, lex)
		}
	}
}

// Pattern lexical binder honoring `else` wildcard arm.
func xaUmacFwPatLex(pat any, lex any) any {
	if (symbolp(pat) && alEqual(stringDowncase(alStr(pat)), "else")) {
		return lex
	} else {
		return xaUmacFwPatLexL([]any{pat}, lex)
	}
}

// Fast zero-alloc scan checking whether `x` contains any symbol in module resolution map `mm`.
// local
func xaUmacFmrq(x any, stk any, mm any) any {
	if pairp(x) {
		a := alHead(x)
		if pairp(a) {
			return xaUmacFmrq(a, alCons(alTail(x), stk), mm)
		} else if (symbolp(a) && (!(a == nil)) && alHas(mm, stringDowncase(alStr(a)))) {
			return true
		} else {
			return xaUmacFmrq(alTail(x), stk, mm)
		}
	} else if (symbolp(x) && (!(x == nil)) && alHas(mm, stringDowncase(alStr(x)))) {
		return true
	} else if (stk == nil) {
		return nil
	} else {
		return xaUmacFmrq(alHead(stk), alTail(stk), mm)
	}
}

// Pop `n` values from `vs` onto `acc` and push the resulting list onto the remaining stack (mirror of `__xam_mr_pop`).
// local
func xaUmacFmrPop(n any, vs any, acc any) any {
	if (n <= 0) {
		return alCons(acc, vs)
	} else {
		return xaUmacFmrPop(alWrap((n - 1)), alTail(vs), alCons(alHead(vs), acc))
	}
}

// Queue reversed expressions `rxs` under scope `sc` onto module-resolution worklist `wk`.
// local
func xaUmacFmrXr(rxs any, sc any, wk any) any {
	if (rxs == nil) {
		return wk
	} else {
		return xaUmacFmrXr(alTail(rxs), sc, alCons([]any{0, alHead(rxs), sc}, wk))
	}
}

// Queue forward expressions `xs` under scope `sc` onto `wk`.
// local
func xaUmacFmrXs(xs any, sc any, wk any) any {
	return xaUmacFmrXr(reverse(xs), sc, wk)
}

// Queue reversed parameter specs `rps` (resolving 3-element refinement predicates) onto `wk`.
// local
func xaUmacFmrPr(rps any, psc any, wk any) any {
	if (rps == nil) {
		return wk
	} else {
		p := alHead(rps)
		return xaUmacFmrPr(
			alTail(rps),
			psc,
			func() any { if (pairp(p) && pairp(alTail(p)) && pairp(alTail(alTail(p)))) { return alCons([]any{1, alHead(p)}, alCons([]any{1, nth(1, p)}, alCons([]any{0, nth(2, p), psc}, alCons([]any{1, alTail(alTail(alTail(p)))}, alCons([]any{4}, alCons([]any{4}, alCons([]any{4}, wk))))))) }; return alCons([]any{1, p}, wk) }(),
		)
	}
}

// Queue `let`/`let*`/`par-let` bindings and body for module-output resolution.
// local
func xaUmacFmrBn(bs any, osc any, isstar any, nsc any, racc any, nb any, x any, wk any) any {
	if (bs == nil) {
		return xaRevPrepend(
			racc,
			alCons([]any{2, nb, nil}, xaUmacFmrXs(alTail(alTail(x)), nsc, alCons([]any{2, xaUmacFwLen(x, 0), nil}, wk))),
		)
	} else {
		b := alHead(bs)
		if (pairp(b) && (xaUmacFwLen(b, 0) == 2)) {
			return xaUmacFmrBn(
				alTail(bs),
				osc,
				isstar,
				xaUmacFwBindOne(alHead(b), nsc),
				alCons([]any{2, 2, nil}, alCons([]any{0, nth(1, b), func() any { if alTruthy(isstar) { return nsc }; return osc }()}, alCons([]any{1, alHead(b)}, racc))),
				alWrap((nb + 1)),
				x,
				wk,
			)
		} else {
			return xaUmacFmrBn(
				alTail(bs),
				osc,
				isstar,
				xaUmacFwBindOne(b, nsc),
				alCons([]any{1, b}, racc),
				alWrap((nb + 1)),
				x,
				wk,
			)
		}
	}
}

// Queue reversed `cond`/`case`/`match`/`recv-match` clauses for module-output resolution; returns `nil` on `record` pat.
// local
func xaUmacFmrClr(rcls any, sc any, mode any, wk any) any {
	if (rcls == nil) {
		return wk
	} else {
		cl := alHead(rcls)
		if (xaUmacFwLen(cl, 0) < 1) {
			return xaUmacFmrClr(alTail(rcls), sc, mode, alCons([]any{1, cl}, wk))
		} else if (mode == 0) {
			return xaUmacFmrClr(alTail(rcls), sc, mode, alCons([]any{5, cl, sc}, wk))
		} else if (mode == 1) {
			return xaUmacFmrClr(
				alTail(rcls),
				sc,
				mode,
				alCons([]any{1, alHead(cl)}, xaUmacFmrXs(alTail(cl), sc, alCons([]any{2, xaUmacFwLen(cl, 0), nil}, wk))),
			)
		} else if ((mode == 3) &&
			pairp(alHead(cl)) &&
			symbolp(alHead(alHead(cl))) &&
			(!(alHead(alHead(cl)) == nil)) &&
			alEqual(stringDowncase(alStr(alHead(alHead(cl)))), ":after") &&
			pairp(alTail(alHead(cl)))) {
			return xaUmacFmrClr(
				alTail(rcls),
				sc,
				mode,
				alCons([]any{1, alHead(alHead(cl))}, alCons([]any{0, nth(1, alHead(cl)), sc}, alCons([]any{1, alTail(alTail(alHead(cl)))}, alCons([]any{4}, alCons([]any{4}, xaUmacFmrXs(alTail(cl), sc, alCons([]any{2, xaUmacFwLen(cl, 0), nil}, wk))))))),
			)
		} else {
			nsc := xaUmacFwPatLex(alHead(cl), sc)
			if (nsc == nil) {
				return nil
			} else {
				return xaUmacFmrClr(
					alTail(rcls),
					sc,
					mode,
					alCons([]any{1, alHead(cl)}, xaUmacFmrXs(alTail(cl), nsc, alCons([]any{2, xaUmacFwLen(cl, 0), nil}, wk))),
				)
			}
		}
	}
}

// Queue one form `x` with head `hn` onto module-output resolution stack `wk`; returns `nil` on unsupported construct.
// local
func xaUmacFmrForm(x any, hn any, sc any, wk any) any {
	if (alTruthy(xaStrIn(
			hn,
			"quote",
			"__xa_vec_lit",
			"unquote",
			"unquote-splicing",
			"struct",
			"defstruct",
			"data",
			"type",
			"trait",
			"impl",
			"defmacro",
			"module",
			"import",
			"export",
			"export-c",
			"extern-c",
			"law",
			"bidi-law",
			"verify-theorem",
		)) ||
		((stringFind(hn, "__xa_", 0) == 0) && (stringFind(hn, "meta", 0) >= 0))) {
		return alCons([]any{1, x}, wk)
	} else if alEqual(hn, "quasiquote") {
		if (xaUmacFwLen(x, 0) == 2) {
			return alCons([]any{1, alHead(x)}, alCons([]any{3, nth(1, x), 0, sc}, alCons([]any{2, 2, nil}, wk)))
		} else {
			return alCons([]any{1, x}, wk)
		}
	} else if (alEqual(hn, "let") || alEqual(hn, "let*") || alEqual(hn, "par-let")) {
		if ((xaUmacFwLen(x, 0) < 2) || (xaUmacFwLen(nth(1, x), 0) < 0)) {
			return alCons([]any{1, x}, wk)
		} else {
			return xaUmacFmrBn(nth(1, x), sc, alEqual(hn, "let*"), sc, []any{[]any{1, alHead(x)}}, 0, x, wk)
		}
	} else if alEqual(hn, "lambda") {
		if (xaUmacFwLen(x, 0) < 2) {
			return alCons([]any{1, x}, wk)
		} else {
			ps := nth(1, x)
			psc := xaUmacFwBindPs(ps, sc)
			aft := alTail(alTail(x))
			hasr := (pairp(aft) && symbolp(alHead(aft)) && alEqual(alStr(alHead(aft)), "->") && pairp(alTail(aft)))
			tl := xaUmacFmrXs(
				func() any { if alTruthy(hasr) { return alTail(alTail(aft)) }; return aft }(),
				psc,
				alCons([]any{2, xaUmacFwLen(x, 0), nil}, wk),
			)
			tl2 := func() any { if alTruthy(hasr) { return alCons([]any{1, alHead(aft)}, alCons([]any{1, nth(1, aft)}, tl)) }; return tl }()
			return alCons([]any{1, alHead(x)}, func() any { if (xaUmacFwLen(ps, 0) < 0) { return alCons([]any{1, ps}, tl2) }; return xaUmacFmrPr(reverse(ps), psc, alCons([]any{2, xaUmacFwLen(ps, 0), nil}, tl2)) }())
		}
	} else if (alEqual(hn, "bind") || alEqual(hn, "mv-let")) {
		if (xaUmacFwLen(x, 0) >= 3) {
			return alCons([]any{1, alHead(x)}, alCons([]any{1, nth(1, x)}, alCons([]any{0, nth(2, x), sc}, xaUmacFmrXs(
				alTail(alTail(alTail(x))),
				xaUmacFwBindPs(nth(1, x), sc),
				alCons([]any{2, xaUmacFwLen(x, 0), nil}, wk),
			))))
		} else {
			return alCons([]any{1, x}, wk)
		}
	} else if (alEqual(hn, "def") ||
		alEqual(hn, "defun") ||
		alEqual(hn, "def-") ||
		alEqual(hn, "defun-local")) {
		return nil
	} else if alEqual(hn, "cond") {
		w1 := xaUmacFmrClr(reverse(alTail(x)), sc, 0, alCons([]any{2, xaUmacFwLen(x, 0), nil}, wk))
		if (w1 == nil) {
			return nil
		} else {
			return alCons([]any{1, alHead(x)}, w1)
		}
	} else if (alEqual(hn, "case") || alEqual(hn, "match")) {
		if (xaUmacFwLen(x, 0) >= 2) {
			w1 := xaUmacFmrClr(
				reverse(alTail(alTail(x))),
				sc,
				func() any { if alEqual(hn, "case") { return 1 }; return 2 }(),
				alCons([]any{2, xaUmacFwLen(x, 0), nil}, wk),
			)
			if (w1 == nil) {
				return nil
			} else {
				return alCons([]any{1, alHead(x)}, alCons([]any{0, nth(1, x), sc}, w1))
			}
		} else {
			return alCons([]any{1, x}, wk)
		}
	} else if alEqual(hn, "recv-match") {
		w1 := xaUmacFmrClr(reverse(alTail(x)), sc, 3, alCons([]any{2, xaUmacFwLen(x, 0), nil}, wk))
		if (w1 == nil) {
			return nil
		} else {
			return alCons([]any{1, alHead(x)}, w1)
		}
	} else if alTruthy(xaStrIn(
		hn,
		"if",
		"and",
		"or",
		"progn",
		"values",
		"with-arena",
		"catch-return",
		"return-val",
		"future",
		"->>",
		"__xa_while",
		"__xa_setq",
	)) {
		return alCons([]any{6, x, sc}, wk)
	} else {
		return alCons([]any{5, x, sc}, wk)
	}
}

// Explicit-stack module-output resolver (mirror of `__xam_mr_run`); returns `(t . resolved)` or `nil` on fallback.
// local
func xaUmacFmrRun(wk any, vs any, mm any) any {
	if (wk == nil) {
		return alCons(true, alHead(vs))
	} else {
		it := alHead(wk)
		rem := alTail(wk)
		k := alHead(it)
		if (k == 0) {
			x := nth(1, it)
			sc := nth(2, it)
			if symbolp(x) {
				res := func() any {
					if (x == nil) {
						return x
					} else {
						nm := stringDowncase(alStr(x))
						if alHas(sc, nm) {
							return x
						} else {
							q := alGet(mm, nm)
							if (q == nil) {
								return x
							} else {
								return q
							}
						}
					}
				}()
				return xaUmacFmrRun(rem, alCons(res, vs), mm)
			} else if ((pairp(x) == nil) || (xaUmacFwLen(x, 0) < 0)) {
				return xaUmacFmrRun(rem, alCons(x, vs), mm)
			} else if ((alHead(x) == nil) || (symbolp(alHead(x)) == nil)) {
				return xaUmacFmrRun(alCons([]any{5, x, sc}, rem), vs, mm)
			} else {
				nw := xaUmacFmrForm(x, stringDowncase(alStr(alHead(x))), sc, rem)
				if (nw == nil) {
					return nil
				} else {
					return xaUmacFmrRun(nw, vs, mm)
				}
			}
		} else if (k == 1) {
			return xaUmacFmrRun(rem, alCons(nth(1, it), vs), mm)
		} else if (k == 2) {
			return xaUmacFmrRun(rem, xaUmacFmrPop(nth(1, it), vs, nth(2, it)), mm)
		} else if (k == 3) {
			q := nth(1, it)
			d := nth(2, it)
			sc := nth(3, it)
			if (pairp(q) == nil) {
				return xaUmacFmrRun(rem, alCons(q, vs), mm)
			} else {
				hd := alHead(q)
				hn := func() any { if (symbolp(hd) && (!(hd == nil))) { return stringDowncase(alStr(hd)) }; return "" }()
				one := (pairp(alTail(q)) && (alTail(alTail(q)) == nil))
				if (alTruthy(one) && (alEqual(hn, "unquote") || alEqual(hn, "unquote-splicing"))) {
					return xaUmacFmrRun(
						alCons([]any{1, hd}, alCons(func() any { if (d == 0) { return []any{0, nth(1, q), sc} }; return []any{3, nth(1, q), alWrap((d - 1)), sc} }(), alCons([]any{2, 2, nil}, rem))),
						vs,
						mm,
					)
				} else if (alTruthy(one) && alEqual(hn, "quasiquote")) {
					return xaUmacFmrRun(
						alCons([]any{1, hd}, alCons([]any{3, nth(1, q), alWrap((d + 1)), sc}, alCons([]any{2, 2, nil}, rem))),
						vs,
						mm,
					)
				} else {
					return xaUmacFmrRun(
						alCons([]any{3, hd, d, sc}, alCons([]any{3, alTail(q), d, sc}, alCons([]any{4}, rem))),
						vs,
						mm,
					)
				}
			}
		} else if (k == 4) {
			return xaUmacFmrRun(rem, alCons(alCons(alHead(alTail(vs)), alHead(vs)), alTail(alTail(vs))), mm)
		} else if (k == 5) {
			return xaUmacFmrRun(
				xaUmacFmrXs(nth(1, it), nth(2, it), alCons([]any{2, xaUmacFwLen(nth(1, it), 0), nil}, rem)),
				vs,
				mm,
			)
		} else {
			return xaUmacFmrRun(
				alCons([]any{1, alHead(nth(1, it))}, xaUmacFmrXs(
					alTail(nth(1, it)),
					nth(2, it),
					alCons([]any{2, xaUmacFwLen(nth(1, it), 0), nil}, rem),
				)),
				vs,
				mm,
			)
		}
	}
}

// Resolve free module-local names in macro output `ex` when a module macro expands inside its own module;
// returns `(t . ex2)` or `nil` on fallback.
func xaUmacFmrOut(ex any, hn any, lex any, ctx any) any {
	m := alGet(lex, 0)
	if ((!(m == nil)) && alEqual(m, alGet(alAt(ctx, 3), hn))) {
		mm := alGet(alAt(ctx, 5), m)
		if ((!(mm == nil)) && alTruthy(xaUmacFmrq(ex, nil, mm))) {
			return xaUmacFmrRun([]any{[]any{0, ex, lex}}, nil, mm)
		} else {
			return alCons(true, ex)
		}
	} else {
		return alCons(true, ex)
	}
}

// Return proper-list length of `xs` (>= 0), -1 if improper, or -2 if exceeding step budget `lim`.
func xaFevPlenLim(xs any, acc any, lim any) any {
	if (xs == nil) {
		return acc
	} else if (lim <= 0) {
		return -2
	} else if (!pairp(xs)) {
		return -1
	} else {
		return xaFevPlenLim(alTail(xs), alWrap((acc + 1)), alWrap((lim - 1)))
	}
}

// Return proper-list length of `xs` (>= 0), or -1 if improper.
func xaFevPlen(xs any, acc any) any {
	return xaFevPlenLim(xs, acc, 200000)
}

// Safe `nth` charging fuel per step; returns `(list t val rem-fuel rem-mem)` or `nil`.
// local
func xaFevSafeNth(i any, xs any, fuel any, mem any) any {
	if ((fuel <= 0) || (i < 0) || (!pairp(xs))) {
		return nil
	} else if (i == 0) {
		return []any{true, alHead(xs), alWrap((fuel - 1)), mem}
	} else {
		return xaFevSafeNth(alWrap((i - 1)), alTail(xs), alWrap((fuel - 1)), mem)
	}
}

// Prepend reversed proper lists `rev-lists` onto `tail` in order.
// local
func xaFevAppendRev(revLists any, tail any) any {
	if (revLists == nil) {
		return tail
	} else {
		return xaFevAppendRev(alTail(revLists), xaAppendFast(alHead(revLists), tail))
	}
}

// Tail-recursive safe `append` charging fuel and allocation bytes per copied element and requiring EVERY argument
// (including the last) to be a proper list; returns `(list t val rem-fuel rem-mem)` or `nil`.
// local
func xaFevSafeAppendLoop(args any, revLists any, fuel any, mem any) any {
	if (args == nil) {
		return []any{true, xaFevAppendRev(revLists, nil), fuel, mem}
	} else {
		pl := xaFevPlenLim(alHead(args), 0, fuel)
		if (pl < 0) {
			return nil
		} else {
			f1 := alWrap((fuel - alWrap((pl + 1))))
			if (alTail(args) == nil) {
				if (f1 <= 0) {
					return nil
				} else {
					return []any{true, xaFevAppendRev(revLists, alHead(args)), f1, mem}
				}
			} else {
				m1 := alWrap((mem - alWrap((pl * 32))))
				if ((f1 <= 0) || (m1 <= 0)) {
					return nil
				} else {
					return xaFevSafeAppendLoop(alTail(args), alCons(alHead(args), revLists), f1, m1)
				}
			}
		}
	}
}

// Safe `cat`/`string-append` over string arguments capped at 65,536 bytes and charged against both `fuel` and `mem`.
// local
func xaFevSafeCat(args any, tot any, revAcc any, fuel any, mem any) any {
	if (args == nil) {
		f1 := alWrap((fuel - alWrap((1 + alShr(tot, 4)))))
		m1 := alWrap((mem - alWrap((tot + 32))))
		if ((f1 <= 0) || (m1 <= 0)) {
			return nil
		} else {
			return []any{true, xaJoinRev(revAcc), f1, m1}
		}
	} else if (!stringp(alHead(args))) {
		return nil
	} else {
		nt := alWrap((tot + alLen(alHead(args))))
		if (nt > 65536) {
			return nil
		} else {
			return xaFevSafeCat(alTail(args), nt, alCons(alHead(args), revAcc), fuel, mem)
		}
	}
}

// Fuel-bounded structural equality over `(a . b)` pairs on `stk` (short-circuiting on `eq`), returning `(list t bool rem-fuel)` or `nil`.
func xaFevSafeEqual(stk any, fuel any) any {
	if (fuel <= 0) {
		return nil
	} else if (stk == nil) {
		return []any{true, true, fuel}
	} else {
		a := alHead(alHead(stk))
		b := alTail(alHead(stk))
		rem := alTail(stk)
		f1 := alWrap((fuel - 1))
		if alEq(a, b) {
			return xaFevSafeEqual(rem, f1)
		} else if (pairp(a) && pairp(b)) {
			return xaFevSafeEqual(
				alCons(alCons(alHead(a), alHead(b)), alCons(alCons(alTail(a), alTail(b)), rem)),
				f1,
			)
		} else if (pairp(a) || pairp(b) || vecp(a) || vecp(b)) {
			if (vecp(a) && vecp(b)) {
				return nil
			} else {
				return []any{true, nil, f1}
			}
		} else if alEqual(a, b) {
			return xaFevSafeEqual(rem, f1)
		} else {
			return []any{true, nil, f1}
		}
	}
}

// Verify an AST value fits within `lim` tree nodes before calling host `format-sexp`, returning remaining budget or -1.
// local
func xaFevTreeOk(stk any, lim any) any {
	if (lim <= 0) {
		return -1
	} else if (stk == nil) {
		return lim
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if pairp(x) {
			return xaFevTreeOk(alCons(alHead(x), alCons(alTail(x), rem)), alWrap((lim - 1)))
		} else if vecp(x) {
			return -1
		} else {
			return xaFevTreeOk(rem, alWrap((lim - 1)))
		}
	}
}

// Safe `member` using fuel-bounded equality over a proper list; returns `(list t sublist-or-nil rem-fuel)` or `nil`.
func xaFevSafeMember(x any, xs any, fuel any) any {
	if (fuel <= 0) {
		return nil
	} else if (xs == nil) {
		return []any{true, nil, fuel}
	} else if (!pairp(xs)) {
		return nil
	} else {
		eqr := xaFevSafeEqual([]any{alCons(x, alHead(xs))}, fuel)
		if (eqr == nil) {
			return nil
		} else if alTruthy(nth(1, eqr)) {
			return []any{true, xs, nth(2, eqr)}
		} else {
			return xaFevSafeMember(x, alTail(xs), nth(2, eqr))
		}
	}
}

// Safe `assoc` using fuel-bounded equality over an alist of pairs; returns `(list t pair-or-nil rem-fuel rem-mem)` or `nil`.
// local
func xaFevSafeAssoc(k any, xs any, fuel any, mem any) any {
	if (fuel <= 0) {
		return nil
	} else if (xs == nil) {
		return []any{true, nil, fuel, mem}
	} else if ((!pairp(xs)) || (!pairp(alHead(xs)))) {
		return nil
	} else {
		eqr := xaFevSafeEqual([]any{alCons(k, alHead(alHead(xs)))}, fuel)
		if (eqr == nil) {
			return nil
		} else if alTruthy(nth(1, eqr)) {
			return []any{true, alHead(xs), nth(2, eqr), mem}
		} else {
			return xaFevSafeAssoc(k, alTail(xs), nth(2, eqr), mem)
		}
	}
}

// Drop `n` leading pairs from `xs` for `__xam_drop`.
// local
func xaFevDrop(n any, xs any) any {
	if ((n <= 0) || (xs == nil) || (!pairp(xs))) {
		return xs
	} else {
		return xaFevDrop(alWrap((n - 1)), alTail(xs))
	}
}

// True when `x` is a host fixnum (non-f64 number fitting in signed 61-bit fixnum range).
// local
func xaFevFixp(x any) any {
	return alAnd(
		numberp(x),
		func() any {
			return alAnd((!f64p(x)), func() any { return xaFixnumFits(x) })
		},
	)
}

// Safe fixnum arithmetic & comparisons; returns `(list t val fuel mem)` or `nil` on overflow/bignum/div0.
// local
func xaFevBiNum(hn any, args any, fuel any, mem any) any {
	if (pairp(args) && pairp(alTail(args)) && (alTail(alTail(args)) == nil)) {
		a := alHead(args)
		b := nth(1, args)
		if (alTruthy(xaFevFixp(a)) && alTruthy(xaFevFixp(b))) {
			if (alEqual(hn, "fx+") || alEqual(hn, "+")) {
				r := (a + b)
				if alTruthy(xaFixnumFits(r)) {
					return []any{true, r, fuel, mem}
				} else {
					return nil
				}
			} else if (alEqual(hn, "fx-") || alEqual(hn, "-")) {
				r := (a - b)
				if alTruthy(xaFixnumFits(r)) {
					return []any{true, r, fuel, mem}
				} else {
					return nil
				}
			} else if (alEqual(hn, "fx*") || alEqual(hn, "*")) {
				if ((a >= -100000000) && (a <= 100000000) && (b >= -100000000) && (b <= 100000000)) {
					return []any{true, alWrap((a * b)), fuel, mem}
				} else {
					return nil
				}
			} else if alEqual(hn, "fx/") {
				if (b == 0) {
					return nil
				} else {
					return []any{true, alWrap(alDiv(a, b)), fuel, mem}
				}
			} else if alEqual(hn, "/") {
				if (b == 0) {
					return nil
				} else {
					r := alDiv(a, b)
					if alTruthy(xaFixnumFits(r)) {
						return []any{true, r, fuel, mem}
					} else {
						return nil
					}
				}
			} else if (alEqual(hn, "fxmod") || alEqual(hn, "mod")) {
				if (b == 0) {
					return nil
				} else {
					return []any{true, alMod(a, b), fuel, mem}
				}
			} else if (alEqual(hn, "fx=") || alEqual(hn, "=")) {
				return []any{true, (a == b), fuel, mem}
			} else if (alEqual(hn, "fx<") || alEqual(hn, "<")) {
				return []any{true, (a < b), fuel, mem}
			} else if (alEqual(hn, "fx>") || alEqual(hn, ">")) {
				return []any{true, (a > b), fuel, mem}
			} else if (alEqual(hn, "fx<=") || alEqual(hn, "<=")) {
				return []any{true, (a <= b), fuel, mem}
			} else if (alEqual(hn, "fx>=") || alEqual(hn, ">=")) {
				return []any{true, (a >= b), fuel, mem}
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

// Safe string/symbol/index builtins charging fuel & allocation bytes and rejecting bignum indices cleanly.
// local
func xaFevBiStr(hn any, args any, n any, fuel any, mem any) any {
	if alEqual(hn, "str") {
		if ((n == 1) &&
			alTruthy(func() any {
				a := alHead(args)
				return ((a == nil) || alEq(a, true) || symbolp(a) || stringp(a) || numberp(a))
			}())) {
			s := alStr(alHead(args))
			m1 := alWrap((mem - alWrap((alLen(s) + 32))))
			if (m1 <= 0) {
				return nil
			} else {
				return []any{true, s, fuel, m1}
			}
		} else {
			return nil
		}
	} else if (alEqual(hn, "sym") || alEqual(hn, "string-to-symbol")) {
		if ((n == 1) &&
			stringp(alHead(args)) &&
			(alLen(alHead(args)) > 0) &&
			(alLen(alHead(args)) <= 4096)) {
			m1 := alWrap((mem - alWrap((alLen(alHead(args)) + 32))))
			if (m1 <= 0) {
				return nil
			} else {
				return []any{true, alSym(alHead(args)), fuel, m1}
			}
		} else if (alEqual(hn, "sym") && (n == 1) && symbolp(alHead(args))) {
			return []any{true, alHead(args), fuel, mem}
		} else {
			return nil
		}
	} else if alEqual(hn, "string-downcase") {
		if ((n == 1) && stringp(alHead(args))) {
			ln := alLen(alHead(args))
			f1 := alWrap((fuel - alWrap((1 + alShr(ln, 4)))))
			m1 := alWrap((mem - alWrap((ln + 32))))
			if ((f1 <= 0) || (m1 <= 0)) {
				return nil
			} else {
				return []any{true, stringDowncase(alHead(args)), f1, m1}
			}
		} else {
			return nil
		}
	} else if (alEqual(hn, "cat") || alEqual(hn, "string-append")) {
		return xaFevSafeCat(args, 0, nil, fuel, mem)
	} else if (alEqual(hn, "len") || alEqual(hn, "length") || alEqual(hn, "string-length")) {
		if (n == 1) {
			a := alHead(args)
			if stringp(a) {
				return []any{true, alLen(a), fuel, mem}
			} else if ((!(alEqual(hn, "string-length"))) && vecp(a)) {
				return []any{true, alLen(a), fuel, mem}
			} else if ((!(alEqual(hn, "string-length"))) && ((a == nil) || pairp(a))) {
				pl := xaFevPlenLim(a, 0, fuel)
				if (pl >= 0) {
					return []any{true, pl, alWrap((fuel - alWrap((pl + 1)))), mem}
				} else {
					return nil
				}
			} else {
				return nil
			}
		} else {
			return nil
		}
	} else if (alEqual(hn, "sub") || alEqual(hn, "substring")) {
		if ((n == 3) &&
			stringp(alHead(args)) &&
			alTruthy(xaFevFixp(nth(1, args))) &&
			alTruthy(xaFevFixp(nth(2, args)))) {
			s := alHead(args)
			i := nth(1, args)
			j := nth(2, args)
			if ((i >= 0) && (i <= j) && (j <= alLen(s))) {
				m1 := alWrap((mem - alWrap((alWrap((j - i)) + 32))))
				if (m1 <= 0) {
					return nil
				} else {
					return []any{true, alSub(s, i, j), fuel, m1}
				}
			} else {
				return nil
			}
		} else {
			return nil
		}
	} else if alEqual(hn, "string-find") {
		if ((n == 3) &&
			stringp(alHead(args)) &&
			stringp(nth(1, args)) &&
			alTruthy(xaFevFixp(nth(2, args)))) {
			s := alHead(args)
			i := nth(2, args)
			if ((i >= 0) && (i <= alLen(s))) {
				return []any{true, stringFind(s, nth(1, args), i), fuel, mem}
			} else {
				return nil
			}
		} else {
			return nil
		}
	} else if alEqual(hn, "string-eq-at") {
		if ((n == 3) &&
			stringp(alHead(args)) &&
			alTruthy(xaFevFixp(nth(1, args))) &&
			stringp(nth(2, args)) &&
			(nth(1, args) >= 0)) {
			return []any{true, stringEqAt(alHead(args), nth(1, args), nth(2, args)), fuel, mem}
		} else {
			return nil
		}
	} else if (alEqual(hn, "char-code-at") || alEqual(hn, "byte") || alEqual(hn, "at")) {
		if ((n == 2) && alTruthy(xaFevFixp(nth(1, args)))) {
			a := alHead(args)
			i := nth(1, args)
			if (stringp(a) && (i >= 0) && (i < alLen(a))) {
				return []any{true, alAt(a, i), fuel, mem}
			} else if (alEqual(hn, "at") && vecp(a) && (i >= 0) && (i < alLen(a))) {
				return []any{true, alVecRef(a, i), fuel, mem}
			} else if (alEqual(hn, "at") && pairp(a)) {
				return xaFevSafeNth(i, a, fuel, mem)
			} else {
				return nil
			}
		} else {
			return nil
		}
	} else if alEqual(hn, "format-sexp") {
		if (n == 1) {
			cap_2 := func() any { if (fuel < 8192) { return fuel }; return 8192 }()
			rem := xaFevTreeOk([]any{alHead(args)}, cap_2)
			if (rem < 0) {
				return nil
			} else {
				fs := formatSexp(alHead(args))
				m1 := alWrap((mem - alWrap((alLen(fs) + 32))))
				if (m1 <= 0) {
					return nil
				} else {
					return []any{true, fs, alWrap((fuel - alWrap((cap_2 - rem)))), m1}
				}
			}
		} else {
			return nil
		}
	} else {
		return xaFevBiNum(hn, args, fuel, mem)
	}
}

// Apply a pure builtin `hn` to evaluated argument list `args` charging fuel & allocation bytes; returns
// `(list t val rem-fuel rem-mem)` or `nil` to fall back cleanly to the sandbox JIT.
func xaFevApplyBi(hn any, args any, fuel any, mem any) any {
	n := xaFevPlenLim(args, 0, fuel)
	if (n < 0) {
		return nil
	} else {
		f1 := alWrap((fuel - alWrap((n + 1))))
		if ((f1 <= 0) || (mem <= 0)) {
			return nil
		} else if alEqual(hn, "cons") {
			if ((n == 2) && (mem > 32)) {
				return []any{true, alCons(alHead(args), nth(1, args)), f1, alWrap((mem - 32))}
			} else {
				return nil
			}
		} else if alEqual(hn, "car") {
			if ((n == 1) && pairp(alHead(args))) {
				return []any{true, alHead(alHead(args)), f1, mem}
			} else {
				return nil
			}
		} else if alEqual(hn, "cdr") {
			if ((n == 1) && pairp(alHead(args))) {
				return []any{true, alTail(alHead(args)), f1, mem}
			} else {
				return nil
			}
		} else if alEqual(hn, "caar") {
			if ((n == 1) && pairp(alHead(args)) && pairp(alHead(alHead(args)))) {
				return []any{true, alHead(alHead(alHead(args))), f1, mem}
			} else {
				return nil
			}
		} else if alEqual(hn, "cadr") {
			if ((n == 1) && pairp(alHead(args)) && pairp(alTail(alHead(args)))) {
				return []any{true, alHead(alTail(alHead(args))), f1, mem}
			} else {
				return nil
			}
		} else if alEqual(hn, "cdar") {
			if ((n == 1) && pairp(alHead(args)) && pairp(alHead(alHead(args)))) {
				return []any{true, alTail(alHead(alHead(args))), f1, mem}
			} else {
				return nil
			}
		} else if alEqual(hn, "cddr") {
			if ((n == 1) && pairp(alHead(args)) && pairp(alTail(alHead(args)))) {
				return []any{true, alTail(alTail(alHead(args))), f1, mem}
			} else {
				return nil
			}
		} else if alEqual(hn, "list") {
			m1 := alWrap((mem - alWrap((n * 32))))
			if (m1 <= 0) {
				return nil
			} else {
				return []any{true, args, f1, m1}
			}
		} else if alEqual(hn, "append") {
			return xaFevSafeAppendLoop(args, nil, f1, mem)
		} else if alEqual(hn, "reverse") {
			if (n == 1) {
				pl := xaFevPlenLim(alHead(args), 0, f1)
				if (pl < 0) {
					return nil
				} else {
					m1 := alWrap((mem - alWrap((pl * 32))))
					if (m1 <= 0) {
						return nil
					} else {
						return []any{true, reverse(alHead(args)), alWrap((f1 - alWrap((pl + 1)))), m1}
					}
				}
			} else {
				return nil
			}
		} else if alEqual(hn, "nth") {
			if ((n == 2) && alTruthy(xaFevFixp(alHead(args)))) {
				return xaFevSafeNth(alHead(args), nth(1, args), f1, mem)
			} else {
				return nil
			}
		} else if (alEqual(hn, "null") || alEqual(hn, "not")) {
			if (n == 1) {
				return []any{true, (alHead(args) == nil), f1, mem}
			} else {
				return nil
			}
		} else if alEqual(hn, "pairp") {
			if (n == 1) {
				return []any{true, pairp(alHead(args)), f1, mem}
			} else {
				return nil
			}
		} else if alEqual(hn, "symbolp") {
			if (n == 1) {
				return []any{true, symbolp(alHead(args)), f1, mem}
			} else {
				return nil
			}
		} else if alEqual(hn, "stringp") {
			if (n == 1) {
				return []any{true, stringp(alHead(args)), f1, mem}
			} else {
				return nil
			}
		} else if alEqual(hn, "numberp") {
			if (n == 1) {
				return []any{true, numberp(alHead(args)), f1, mem}
			} else {
				return nil
			}
		} else if alEqual(hn, "f64p") {
			if (n == 1) {
				return []any{true, f64p(alHead(args)), f1, mem}
			} else {
				return nil
			}
		} else if alEqual(hn, "vecp") {
			if (n == 1) {
				return []any{true, vecp(alHead(args)), f1, mem}
			} else {
				return nil
			}
		} else if alEqual(hn, "eq") {
			if (n == 2) {
				a := alHead(args)
				b := nth(1, args)
				if alEq(a, b) {
					return []any{true, true, f1, mem}
				} else if ((stringp(a) && stringp(b)) ||
					(f64p(a) && f64p(b)) ||
					(numberp(a) && numberp(b) && (!alTruthy(xaFevFixp(a))) && (!alTruthy(xaFevFixp(b))))) {
					return nil
				} else {
					return []any{true, nil, f1, mem}
				}
			} else {
				return nil
			}
		} else if alEqual(hn, "equal") {
			if (n == 2) {
				r := xaFevSafeEqual([]any{alCons(alHead(args), nth(1, args))}, f1)
				if (r == nil) {
					return nil
				} else {
					return []any{true, nth(1, r), nth(2, r), mem}
				}
			} else {
				return nil
			}
		} else if alEqual(hn, "member") {
			if (n == 2) {
				r := xaFevSafeMember(alHead(args), nth(1, args), f1)
				if (r == nil) {
					return nil
				} else {
					return []any{true, nth(1, r), nth(2, r), mem}
				}
			} else {
				return nil
			}
		} else if alEqual(hn, "assoc") {
			if (n == 2) {
				return xaFevSafeAssoc(alHead(args), nth(1, args), f1, mem)
			} else {
				return nil
			}
		} else if alEqual(hn, "__xam_mg") {
			if ((n == 2) &&
				numberp(alHead(args)) &&
				(!f64p(alHead(args))) &&
				stringp(nth(1, args)) &&
				(alLen(nth(1, args)) <= 1024)) {
				res := alSym(alCat("__mg_", alCat(alStr(alHead(args)), alCat("_", nth(1, args)))))
				m1 := alWrap((mem - 64))
				if (m1 <= 0) {
					return nil
				} else {
					return []any{true, res, f1, m1}
				}
			} else {
				return nil
			}
		} else if alEqual(hn, "__xam_spl") {
			if (n == 1) {
				pl := xaFevPlenLim(alHead(args), 0, f1)
				if (pl >= 0) {
					return []any{true, alHead(args), alWrap((f1 - alWrap((pl + 1)))), mem}
				} else {
					return nil
				}
			} else {
				return nil
			}
		} else if alEqual(hn, "xa-std-proper-list-p") {
			if (n == 1) {
				pl := xaFevPlenLim(alHead(args), 0, f1)
				if (pl >= 0) {
					return []any{true, true, alWrap((f1 - alWrap((pl + 1)))), mem}
				} else if (pl == -1) {
					return []any{true, nil, f1, mem}
				} else {
					return nil
				}
			} else {
				return nil
			}
		} else if alEqual(hn, "__xam_len") {
			if ((n == 2) && alTruthy(xaFevFixp(nth(1, args)))) {
				pl := xaFevPlenLim(alHead(args), 0, f1)
				if (pl >= 0) {
					return []any{true, alWrap((nth(1, args) + pl)), alWrap((f1 - alWrap((pl + 1)))), mem}
				} else if (pl == -1) {
					return []any{true, -1, f1, mem}
				} else {
					return nil
				}
			} else {
				return nil
			}
		} else if alEqual(hn, "__xam_drop") {
			if ((n == 2) && alTruthy(xaFevFixp(alHead(args))) && (alHead(args) >= 0) && (alHead(args) < f1)) {
				return []any{true, xaFevDrop(alHead(args), nth(1, args)), alWrap((f1 - alHead(args))), mem}
			} else {
				return nil
			}
		} else if alEqual(hn, "error") {
			return nil
		} else {
			return xaFevBiStr(hn, args, n, f1, mem)
		}
	}
}

// Insert a list of gensym name strings into map `am`.
func xaUmacFwIdsPut(ids any, am any) any {
	if (ids == nil) {
		return am
	} else {
		return xaUmacFwIdsPut(alTail(ids), alPut(am, alHead(ids), true))
	}
}

// Add `__mg_<id>_*` symbol `x` to `am` when valid (generic `>=` handles bignum ids safely).
// local
func xaUmacFwMgAdd(x any, am any) any {
	if symbolp(x) {
		s := stringDowncase(alStr(x))
		if ((alLen(s) >= 7) &&
			alTruthy(stringEqAt(s, 0, "__mg_")) &&
			(xaUmacParseMgIdLoop(s, 5, alLen(s), 0) >= 0)) {
			return alPut(am, s, true)
		} else {
			return am
		}
	} else {
		return am
	}
}

// Collect all `__mg_<id>_*` symbols across AST worklist into map `am`.
func xaUmacFwMgc(x any, rem any, am any) any {
	if pairp(x) {
		a := alHead(x)
		if (pairp(a) || vecp(a)) {
			return xaUmacFwMgc(a, alCons(alTail(x), rem), am)
		} else {
			return xaUmacFwMgc(alTail(x), rem, xaUmacFwMgAdd(a, am))
		}
	} else if vecp(x) {
		r2 := xaUmacPushVec(x, 0, alLen(x), rem)
		if (r2 == nil) {
			return am
		} else {
			return xaUmacFwMgc(alHead(r2), alTail(r2), am)
		}
	} else if (rem == nil) {
		return xaUmacFwMgAdd(x, am)
	} else {
		return xaUmacFwMgc(alHead(rem), alTail(rem), xaUmacFwMgAdd(x, am))
	}
}

// Budget-charged check whether `s` is derived from a gensym prefix in `am` (`__mg_<id>_<pfx><non-alnum>...`);
// returns `(cons matched-bool rem-bud)` or `nil` when `bud` is exhausted (sealing O(N^2) long-symbol CPU DoS).
// local
func xaUmacFwDerivedBud(s any, am any, i any, n any, bud any) any {
	if (bud <= 0) {
		return nil
	} else if (i >= n) {
		return alCons(nil, bud)
	} else if alTruthy(func() any {
		c := alAt(s, i)
		return (!(((c >= 48) && (c <= 57)) || ((c >= 97) && (c <= 122)) || ((c >= 65) && (c <= 90))))
	}()) {
		b1 := alWrap((bud - alWrap((i + 1))))
		if (b1 <= 0) {
			return nil
		} else if alHas(am, alSub(s, 0, i)) {
			return alCons(true, b1)
		} else {
			return xaUmacFwDerivedBud(s, am, alWrap((i + 1)), n, b1)
		}
	} else {
		return xaUmacFwDerivedBud(s, am, alWrap((i + 1)), n, alWrap((bud - 1)))
	}
}

// True when `sh` is one of the allowed `__xa_b_<builtin>` alias heads in macro output.
// local
func xaUmacFwOkBiP(sh any) any {
	return alAnd(
		(alLen(sh) > 7),
		func() any {
			return alAnd(
				stringEqAt(sh, 0, "__xa_b_"),
				func() any {
					return func() any {
						bn := alSub(sh, 7, alLen(sh))
						return ((stringFind(bn, "|", 0) < 0) &&
							(stringFind(
								"|error|xa-try|read-file|mmap-file|write-file|append-file|bytes-write-file|sys-exec|proc-spawn|proc-write|proc-read-line|proc-wait|print|print-err|write-stdout|read-line|cli-args|sys-argv|sys-time-ns|sys-wall-seconds|sys-stat|sys-readdir|sys-lstat|sys-readlink|sys-getcwd|sys-mkdir|sys-rename|sys-unlink|make-pid|node-listen|node-connect|unix-listen|unix-accept|unix-connect|unix-read-line|unix-read-line-bounded|unix-write|unix-write-bounded|unix-close|shm-ring-attach|shm-ring-call|shm-ring-close|spawn|self|send|recv|recv-timeout|monitor|pmap|xa-write-elf-raw|xa-jit-call|xa-jit-sandbox|xa-jit-sandbox-stats|xa-jit-sandbox-isolated|",
								alCat("|", alCat(bn, "|")),
								0,
							) >= 0))
					}()
				},
			)
		},
	)
}

// Check whether lowercase symbol `target` appears anywhere in bounded AST worklist `stk`.
// local
func xaUmacFwSymInP(stk any, target any) any {
	if (stk == nil) {
		return nil
	} else {
		x := alHead(stk)
		rem := alTail(stk)
		if symbolp(x) {
			if alEqual(stringDowncase(alStr(x)), target) {
				return true
			} else {
				return xaUmacFwSymInP(rem, target)
			}
		} else if pairp(x) {
			return xaUmacFwSymInP(alCons(alHead(x), alCons(alTail(x), rem)), target)
		} else if vecp(x) {
			return xaUmacFwSymInP(xaUmacPushVec(x, 0, alLen(x), rem), target)
		} else {
			return xaUmacFwSymInP(rem, target)
		}
	}
}

// Bounded check that macro input `args` stays within `rem-nodes` (16,384) and nesting `max-d` (256), matching
// sandbox pre-checks so oversized inputs fall back immediately to the real OS sandbox.
func xaUmacFwArgOkP(stk any, remN any, maxD any) any {
	if (remN <= 0) {
		return nil
	} else if (stk == nil) {
		return true
	} else {
		it := alHead(stk)
		x := alHead(it)
		d := alTail(it)
		rem := alTail(stk)
		if (d > maxD) {
			return nil
		} else if pairp(x) {
			return xaUmacFwArgOkP(
				alCons(alCons(alHead(x), alWrap((d + 1))), alCons(alCons(alTail(x), d), rem)),
				alWrap((remN - 1)),
				maxD,
			)
		} else if vecp(x) {
			return nil
		} else if (symbolp(x) && (alLen(alStr(x)) > 4096)) {
			return nil
		} else if (stringp(x) && (alLen(x) > 4096)) {
			return nil
		} else {
			return xaUmacFwArgOkP(rem, alWrap((remN - 1)), maxD)
		}
	}
}

// Compiled host mirror of `__xam_chk_out_l`: validates hygiene, privacy, gensyms (bignum-safe and budget-charged),
// serializability, tree node budget `bud`, and nesting depth `<= 256`; returns `(cons gm rem-bud)` or `nil` on fallback.
func xaUmacFchkOutL(stk any, args any, mid any, am any, hn any, ctx any, gm any, bud any) any {
	if (bud <= 0) {
		return nil
	} else if (stk == nil) {
		return alCons(gm, bud)
	} else {
		it := alHead(stk)
		x := alHead(it)
		d := alTail(it)
		rem := alTail(stk)
		b1 := alWrap((bud - 1))
		if (d > 256) {
			return nil
		} else if symbolp(x) {
			s := stringDowncase(alStr(x))
			sn := alLen(s)
			if (sn > 4096) {
				return nil
			} else if ((sn >= 5) &&
				(alTruthy(stringEqAt(s, 0, "__xa_")) || ((sn >= 6) && alTruthy(stringEqAt(s, 0, "__xam_"))))) {
				return nil
			} else if alTruthy(func() any {
				pm := alGet(alAt(ctx, 2), s)
				return ((!(pm == nil)) &&
					(!(alEqual(pm, alGet(alAt(ctx, 3), hn)))) &&
					(xaUmacFwSymInP([]any{args}, s) == nil))
			}()) {
				return nil
			} else if ((sn >= 7) && alTruthy(stringEqAt(s, 0, "__mg_"))) {
				id := xaUmacParseMgIdLoop(s, 5, sn, 0)
				if (id < 0) {
					return xaUmacFchkOutL(rem, args, mid, am, hn, ctx, gm, b1)
				} else if alEqual(id, mid) {
					return xaUmacFchkOutL(rem, args, mid, am, hn, ctx, alPut(gm, s, mid), b1)
				} else {
					am2 := func() any { if numberp(am) { return xaUmacFwIdsPut(alGet(alAt(ctx, 4), hn), xaUmacFwMgc(args, nil, map[any]any{})) }; return am }()
					if alHas(am2, s) {
						return xaUmacFchkOutL(rem, args, mid, am2, hn, ctx, gm, b1)
					} else {
						dr := xaUmacFwDerivedBud(s, am2, 7, sn, alWrap((b1 - sn)))
						if ((!(dr == nil)) &&
							alTruthy(alHead(dr)) &&
							alTruthy(func() any {
								ow := alGet(gm, s)
								return ((ow == nil) || alEqual(ow, mid))
							}())) {
							return xaUmacFchkOutL(rem, args, mid, am2, hn, ctx, alPut(gm, s, mid), alTail(dr))
						} else {
							return nil
						}
					}
				}
			} else {
				return xaUmacFchkOutL(rem, args, mid, am, hn, ctx, gm, b1)
			}
		} else if pairp(x) {
			if (symbolp(alHead(x)) &&
				alTruthy(func() any {
					sh := stringDowncase(alStr(alHead(x)))
					return alOr(alEqual(sh, "__xa_vec_lit"), func() any { return xaUmacFwOkBiP(sh) })
				}())) {
				return xaUmacFchkOutL(alCons(alCons(alTail(x), alWrap((d + 1))), rem), args, mid, am, hn, ctx, gm, b1)
			} else {
				return xaUmacFchkOutL(
					alCons(alCons(alHead(x), alWrap((d + 1))), alCons(alCons(alTail(x), d), rem)),
					args,
					mid,
					am,
					hn,
					ctx,
					gm,
					b1,
				)
			}
		} else if vecp(x) {
			return nil
		} else if ((x == nil) || numberp(x) || f64p(x) || stringp(x)) {
			return xaUmacFchkOutL(rem, args, mid, am, hn, ctx, gm, b1)
		} else {
			return nil
		}
	}
}

// Build symbol-keyed `!map` `csym` from candidate map key list `ks` (lowercase symbol -> lowercase name string).
// !unique: acc: !map, -> !map
func xaUmacCmapSyms(ks any, acc map[any]any) map[any]any {
	if (ks == nil) {
		return acc
	} else {
		return xaUmacCmapSyms(alTail(ks), alPut(acc, alSym(alHead(ks)), alHead(ks)))
	}
}

// Direct-spine candidate symbol collector caching lowercase non-candidate symbols as `0` in `!map` `csym`.
// local
// !unique: csym: !map
func xaUmacSymsInWalk(forms any, cmap any, dups any, x any, stk any, csym map[any]any, out any) any {
	if pairp(x) {
		hd := alHead(x)
		tl := alTail(x)
		if pairp(hd) {
			return xaUmacSymsInWalk(
				forms,
				cmap,
				dups,
				hd,
				func() any { if (tl == nil) { return stk }; return alCons(tl, stk) }(),
				csym,
				out,
			)
		} else if (symbolp(hd) && (!(hd == nil))) {
			r0 := alGet(csym, hd)
			if alEq(r0, 0) {
				if (!(tl == nil)) {
					return xaUmacSymsInWalk(forms, cmap, dups, tl, stk, csym, out)
				} else if pairp(stk) {
					return xaUmacSymsInWalk(forms, cmap, dups, alHead(stk), alTail(stk), csym, out)
				} else {
					return xaUmacSymsInNext(forms, cmap, dups, csym, out)
				}
			} else if (!(r0 == nil)) {
				o1 := alCons(r0, out)
				if (!(tl == nil)) {
					return xaUmacSymsInWalk(forms, cmap, dups, tl, stk, csym, o1)
				} else if pairp(stk) {
					return xaUmacSymsInWalk(forms, cmap, dups, alHead(stk), alTail(stk), csym, o1)
				} else {
					return xaUmacSymsInNext(forms, cmap, dups, csym, o1)
				}
			} else {
				s := alStr(hd)
				up := xaStrHasUpperP(s, 0, alLen(s))
				low := func() any { if alTruthy(up) { return stringDowncase(s) }; return s }()
				hit := func() any { if alTruthy(up) { return xaSbHasP(low, cmap) }; return nil }()
				o1 := func() any { if alTruthy(hit) { return alCons(low, out) }; return out }()
				var c1 map[any]any = alPut(csym, hd, func() any { if alTruthy(hit) { return low }; return 0 }()) // !unique
				if (!(tl == nil)) {
					return xaUmacSymsInWalk(forms, cmap, dups, tl, stk, c1, o1)
				} else if pairp(stk) {
					return xaUmacSymsInWalk(forms, cmap, dups, alHead(stk), alTail(stk), c1, o1)
				} else {
					return xaUmacSymsInNext(forms, cmap, dups, c1, o1)
				}
			}
		} else if vecp(hd) {
			return xaUmacSymsInWalk(
				forms,
				cmap,
				dups,
				func() any { if (tl == nil) { return nil }; return tl }(),
				xaUmacPushVec(hd, 0, alLen(hd), stk),
				csym,
				out,
			)
		} else if (!(tl == nil)) {
			return xaUmacSymsInWalk(forms, cmap, dups, tl, stk, csym, out)
		} else if pairp(stk) {
			return xaUmacSymsInWalk(forms, cmap, dups, alHead(stk), alTail(stk), csym, out)
		} else {
			return xaUmacSymsInNext(forms, cmap, dups, csym, out)
		}
	} else if (symbolp(x) && (!(x == nil))) {
		r0 := alGet(csym, x)
		if alEq(r0, 0) {
			if pairp(stk) {
				return xaUmacSymsInWalk(forms, cmap, dups, alHead(stk), alTail(stk), csym, out)
			} else {
				return xaUmacSymsInNext(forms, cmap, dups, csym, out)
			}
		} else if (!(r0 == nil)) {
			if pairp(stk) {
				return xaUmacSymsInWalk(forms, cmap, dups, alHead(stk), alTail(stk), csym, alCons(r0, out))
			} else {
				return xaUmacSymsInNext(forms, cmap, dups, csym, alCons(r0, out))
			}
		} else {
			s := alStr(x)
			up := xaStrHasUpperP(s, 0, alLen(s))
			low := func() any { if alTruthy(up) { return stringDowncase(s) }; return s }()
			hit := func() any { if alTruthy(up) { return xaSbHasP(low, cmap) }; return nil }()
			o1 := func() any { if alTruthy(hit) { return alCons(low, out) }; return out }()
			var c1 map[any]any = alPut(csym, x, func() any { if alTruthy(hit) { return low }; return 0 }()) // !unique
			if pairp(stk) {
				return xaUmacSymsInWalk(forms, cmap, dups, alHead(stk), alTail(stk), c1, o1)
			} else {
				return xaUmacSymsInNext(forms, cmap, dups, c1, o1)
			}
		}
	} else if vecp(x) {
		s1 := xaUmacPushVec(x, 0, alLen(x), stk)
		if pairp(s1) {
			return xaUmacSymsInWalk(forms, cmap, dups, alHead(s1), alTail(s1), csym, out)
		} else {
			return xaUmacSymsInNext(forms, cmap, dups, csym, out)
		}
	} else if pairp(stk) {
		return xaUmacSymsInWalk(forms, cmap, dups, alHead(stk), alTail(stk), csym, out)
	} else {
		return xaUmacSymsInNext(forms, cmap, dups, csym, out)
	}
}

// Advance fused non-candidate symbol scan to the next non-prunable top-level form.
// !unique: csym: !map
func xaUmacSymsInNext(forms any, cmap any, dups any, csym map[any]any, out any) any {
	if (forms == nil) {
		return out
	} else {
		f := alHead(forms)
		if alTruthy(xaUmacIsPrunableCandP(f, cmap, dups)) {
			return xaUmacSymsInNext(alTail(forms), cmap, dups, csym, out)
		} else {
			return xaUmacSymsInWalk(alTail(forms), cmap, dups, f, nil, csym, out)
		}
	}
}

