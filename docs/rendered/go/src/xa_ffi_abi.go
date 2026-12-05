// [Alien pure view (go) | 60 fns, 0 structs | 0 effectful]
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

// Construct a normalized extern-c declaration record: (extern-c alien-name c-sym params-typed ret-type).
func xaFfiMkExtern(alienName any, cSym any, paramsTyped any, retType any) any {
	return []any{alSym("extern-c"), alienName, cSym, paramsTyped, retType}
}

// Construct a normalized export-c declaration record: (export-c c-sym alien-fn params-typed ret-type).
func xaFfiMkExport(cSym any, alienFn any, paramsTyped any, retType any) any {
	return []any{alSym("export-c"), cSym, alienFn, paramsTyped, retType}
}

// Return the Alien-side binding name of an extern-c declaration.
func xaFfiExtAlienName(d any) any {
	return nth(1, d)
}

// Return the logical C linker symbol name of an extern-c declaration.
func xaFfiExtCSym(d any) any {
	return nth(2, d)
}

// Return the typed parameter list ((name . ffi-ty) ...) of an extern-c declaration.
func xaFfiExtParams(d any) any {
	return nth(3, d)
}

// Return the FFI return type string of an extern-c declaration.
func xaFfiExtRet(d any) any {
	return nth(4, d)
}

// Return the logical C linker symbol name of an export-c declaration.
func xaFfiExpCSym(d any) any {
	return nth(1, d)
}

// Return the target Alien function name of an export-c declaration.
func xaFfiExpAlienFn(d any) any {
	return nth(2, d)
}

// Return the typed parameter list ((name . ffi-ty) ...) of an export-c declaration.
func xaFfiExpParams(d any) any {
	return nth(3, d)
}

// Return the FFI return type string of an export-c declaration.
func xaFfiExpRet(d any) any {
	return nth(4, d)
}

// Check whether an ASCII byte code is a valid C identifier leading character (`A-Z`, `a-z`, `_`).
func xaFfiCIdentStartP(c any) any {
	return (((c >= 65) && (c <= 90)) || ((c >= 97) && (c <= 122)) || (c == 95))
}

// Check whether an ASCII byte code is a valid C identifier continuation character (`A-Z`, `a-z`, `0-9`, `_`).
func xaFfiCIdentContP(c any) any {
	return alOr(xaFfiCIdentStartP(c), func() any { return ((c >= 48) && (c <= 57)) })
}

// Tail-recursively verify every character in `s` from index `i` to `n` is a valid C identifier continuation.
func xaFfiCIdentLoop(s any, i any, n any) any {
	if (i >= n) {
		return true
	} else if alTruthy(xaFfiCIdentContP(alAt(s, i))) {
		return xaFfiCIdentLoop(s, alWrap((i + 1)), n)
	} else {
		return nil
	}
}

// Return true when `s` is a non-empty string matching `^[A-Za-z_][A-Za-z0-9_]*$`.
func xaFfiCIdentP(s any) any {
	if ((stringp(s) == nil) || (alLen(s) == 0)) {
		return nil
	} else if alTruthy(xaFfiCIdentStartP(alAt(s, 0))) {
		return xaFfiCIdentLoop(s, 1, alLen(s))
	} else {
		return nil
	}
}

// Return true when `--lib-prefix` is empty or a valid C identifier.
func xaFfiLibPrefixValidP(pfx any) any {
	return alAnd(
		stringp(pfx),
		func() any {
			return alOr((alLen(pfx) == 0), func() any { return xaFfiCIdentP(pfx) })
		},
	)
}

// Tail-recursively compute the length of a proper list, returning -1 for improper lists.
func xaFfiListLenLoop(xs any, n any) any {
	if (xs == nil) {
		return n
	} else if pairp(xs) {
		return xaFfiListLenLoop(alTail(xs), alWrap((n + 1)))
	} else {
		return -1
	}
}

// Return the length of proper list `xs`, or -1 if `xs` is improper.
func xaFfiListLen(xs any) any {
	return xaFfiListLenLoop(xs, 0)
}

// Test whether string `s` appears in string list `xs`.
func xaFfiStrInP(s any, xs any) any {
	if (xs == nil) {
		return nil
	} else if alEqual(s, alHead(xs)) {
		return true
	} else {
		return xaFfiStrInP(s, alTail(xs))
	}
}

// Normalize an FFI type token (symbol or string) to a lowercase string, or nil if invalid.
func xaFfiTypeTok(x any) any {
	if symbolp(x) {
		return stringDowncase(alStr(x))
	} else if stringp(x) {
		return stringDowncase(x)
	} else {
		return nil
	}
}

// Return true when `ty` is in the v1 closed FFI parameter type subset (excludes `void`).
func xaFfiParamTypeValidP(ty any) any {
	return (stringp(ty) &&
		(alEqual(ty, "i64") ||
			alEqual(ty, "u64") ||
			alEqual(ty, "i32") ||
			alEqual(ty, "u32") ||
			alEqual(ty, "f64") ||
			alEqual(ty, "f32") ||
			alEqual(ty, "bool") ||
			alEqual(ty, "c-ptr") ||
			alEqual(ty, "c-str")))
}

// Return true when `ty` is in the v1 closed FFI return type subset (excludes `c-str`).
func xaFfiRetTypeValidP(ty any) any {
	return (stringp(ty) &&
		(alEqual(ty, "i64") ||
			alEqual(ty, "u64") ||
			alEqual(ty, "i32") ||
			alEqual(ty, "u32") ||
			alEqual(ty, "f64") ||
			alEqual(ty, "f32") ||
			alEqual(ty, "bool") ||
			alEqual(ty, "c-ptr") ||
			alEqual(ty, "void")))
}

// Return true when FFI type `ty` is passed/returned in a floating-point register (`f64` or `f32`).
func xaFfiTypeIsFprP(ty any) any {
	return (alEqual(ty, "f64") || alEqual(ty, "f32"))
}

// Map an FFI boundary type string to its gradual-type normal form (`1`=int/i64, `"f64"`, `"bool"`, `"str"`, `0`=any).
func xaFfiTypeToAlienNorm(ty any) any {
	if (alEqual(ty, "i64") ||
		alEqual(ty, "u64") ||
		alEqual(ty, "i32") ||
		alEqual(ty, "u32") ||
		alEqual(ty, "c-ptr")) {
		return 1
	} else if (alEqual(ty, "f64") || alEqual(ty, "f32")) {
		return "f64"
	} else if alEqual(ty, "bool") {
		return "bool"
	} else if alEqual(ty, "c-str") {
		return "str"
	} else {
		return 0
	}
}

// Extract the lowercased atomic raw type symbol string from `raw-ty`, or nil if absent/compound.
func xaFfiRawTypeAtom(rawTy any) any {
	if (rawTy == nil) {
		return nil
	} else if symbolp(rawTy) {
		return stringDowncase(alStr(rawTy))
	} else if stringp(rawTy) {
		return stringDowncase(rawTy)
	} else {
		return nil
	}
}

// Check exact §3.2 Alien type compatibility between an FFI boundary type and an Alien param/return annotation.
func xaFfiAlienTypeCompatP(ffiTy any, normTy any, rawTy any, isRetP any) any {
	ratom := xaFfiRawTypeAtom(rawTy)
	if (alTruthy(isRetP) && alEqual(ffiTy, "void")) {
		return true
	} else if (alEqual(normTy, 0) && ((ratom == nil) || alEqual(ratom, "any"))) {
		return true
	} else if alEqual(ffiTy, "i64") {
		return (alEqual(normTy, 1) &&
			((ratom == nil) || alEqual(ratom, "int") || alEqual(ratom, "i64") || alEqual(ratom, "fixnum")))
	} else if (alEqual(ffiTy, "u64") || alEqual(ffiTy, "c-ptr")) {
		return (alEqual(normTy, 1) && ((ratom == nil) || alEqual(ratom, "int")))
	} else if (alEqual(ffiTy, "i32") || alEqual(ffiTy, "u32")) {
		return (alEqual(normTy, 1) &&
			((ratom == nil) || alEqual(ratom, "i64") || alEqual(ratom, "int") || alEqual(ratom, "fixnum")))
	} else if (alEqual(ffiTy, "f64") || alEqual(ffiTy, "f32")) {
		return alEqual(normTy, "f64")
	} else if alEqual(ffiTy, "bool") {
		return alEqual(normTy, "bool")
	} else if alEqual(ffiTy, "c-str") {
		return alEqual(normTy, "str")
	} else {
		return nil
	}
}

// Parse and validate a typed FFI parameter list `((p0 ty0) ...)` into `((name . ffi-ty) ...)`.
func xaFfiParseParamsLoop(ps any, seen any, acc any, ctx any) any {
	if (ps == nil) {
		return reverse(acc)
	} else {
		p := alHead(ps)
		if ((pairp(p) == nil) || (!(xaFfiListLen(p) == 2)) || (symbolp(alHead(p)) == nil)) {
			panic(alCat("FFI error in ", alCat(ctx, ": parameter must be (name type)")))
		} else {
			pnm := alStr(alHead(p))
			ty := xaFfiTypeTok(nth(1, p))
			if alTruthy(xaFfiStrInP(pnm, seen)) {
				panic(alCat("FFI error in ", alCat(ctx, alCat(": duplicate parameter name ", pnm))))
			} else if alEqual(ty, "void") {
				panic(alCat("FFI error in ", alCat(ctx, ": void is only allowed as a return type")))
			} else if (xaFfiParamTypeValidP(ty) == nil) {
				panic(alCat("FFI error in ", alCat(ctx, alCat(": invalid FFI parameter type ", alStr(nth(1, p))))))
			} else {
				return xaFfiParseParamsLoop(alTail(ps), alCons(pnm, seen), alCons(alCons(pnm, ty), acc), ctx)
			}
		}
	}
}

// Parse and validate a top-level `(extern-c alien-name "c_sym" ((p0 ty0) ...) -> ret-ty)` form.
func xaFfiParseExtern(form any) any {
	if ((pairp(form) == nil) || (!(xaFfiListLen(form) == 6))) {
		panic("FFI error: extern-c requires (extern-c alien-name \"c_sym\" ((p0 ty0) ...) -> ret-ty)")
	} else {
		anameSym := nth(1, form)
		cSym := nth(2, form)
		rawPs := nth(3, form)
		arrow := nth(4, form)
		rawRet := nth(5, form)
		if ((symbolp(anameSym) == nil) || (anameSym == nil) || alEq(anameSym, true)) {
			panic("FFI error: extern-c alien-name must be a non-reserved symbol")
		} else if alTruthy(func() any {
			low := stringDowncase(alStr(anameSym))
			return ((alLen(low) >= 5) && alEqual(alSub(low, 0, 5), "__xa_"))
		}()) {
			panic(alCat("FFI error: extern-c alien-name cannot start with __xa_: ", alStr(anameSym)))
		} else if (xaFfiCIdentP(cSym) == nil) {
			panic(alCat("FFI error: extern-c C symbol must be a valid C identifier: ", alStr(cSym)))
		} else if (xaFfiListLen(rawPs) < 0) {
			panic(alCat("FFI error in extern-c ", alCat(alStr(anameSym), ": parameter list must be a proper list")))
		} else if ((symbolp(arrow) == nil) || (!(alEqual(alStr(arrow), "->")))) {
			panic(alCat("FFI error in extern-c ", alCat(alStr(anameSym), ": expected -> before return type")))
		} else {
			ctx := alCat("extern-c ", alStr(anameSym))
			params := xaFfiParseParamsLoop(rawPs, nil, nil, ctx)
			rty := xaFfiTypeTok(rawRet)
			if alEqual(rty, "c-str") {
				panic(alCat("FFI error in ", alCat(ctx, ": c-str is param-only and disallowed as return type in v1")))
			} else if (xaFfiRetTypeValidP(rty) == nil) {
				panic(alCat("FFI error in ", alCat(ctx, alCat(": invalid FFI return type ", alStr(rawRet)))))
			} else {
				return xaFfiMkExtern(alStr(anameSym), cSym, params, rty)
			}
		}
	}
}

// Parse and validate a top-level `(export-c "c_sym" alien-fn ((p0 ty0) ...) -> ret-ty)` form.
func xaFfiParseExport(form any) any {
	if ((pairp(form) == nil) || (!(xaFfiListLen(form) == 6))) {
		panic("FFI error: export-c requires (export-c \"c_sym\" alien-fn ((p0 ty0) ...) -> ret-ty)")
	} else {
		cSym := nth(1, form)
		afnSym := nth(2, form)
		rawPs := nth(3, form)
		arrow := nth(4, form)
		rawRet := nth(5, form)
		if (xaFfiCIdentP(cSym) == nil) {
			panic(alCat("FFI error: export-c C symbol must be a valid C identifier: ", alStr(cSym)))
		} else if ((symbolp(afnSym) == nil) || (afnSym == nil) || alEq(afnSym, true)) {
			panic("FFI error: export-c target function must be a non-reserved symbol")
		} else if (xaFfiListLen(rawPs) < 0) {
			panic(alCat("FFI error in export-c ", alCat(cSym, ": parameter list must be a proper list")))
		} else if ((symbolp(arrow) == nil) || (!(alEqual(alStr(arrow), "->")))) {
			panic(alCat("FFI error in export-c ", alCat(cSym, ": expected -> before return type")))
		} else {
			ctx := alCat("export-c ", cSym)
			params := xaFfiParseParamsLoop(rawPs, nil, nil, ctx)
			rty := xaFfiTypeTok(rawRet)
			if alEqual(rty, "c-str") {
				panic(alCat("FFI error in ", alCat(ctx, ": c-str is param-only and disallowed as return type in v1")))
			} else if (xaFfiRetTypeValidP(rty) == nil) {
				panic(alCat("FFI error in ", alCat(ctx, alCat(": invalid FFI return type ", alStr(rawRet)))))
			} else {
				return xaFfiMkExport(cSym, alStr(afnSym), params, rty)
			}
		}
	}
}

// Tail-recursively count GPR and FPR arguments in a typed FFI parameter list.
func xaFfiCountRegsLoop(params any, gpr any, fpr any) any {
	if (params == nil) {
		return alCons(gpr, fpr)
	} else {
		ty := alTail(alHead(params))
		if alTruthy(xaFfiTypeIsFprP(ty)) {
			return xaFfiCountRegsLoop(alTail(params), gpr, alWrap((fpr + 1)))
		} else {
			return xaFfiCountRegsLoop(alTail(params), alWrap((gpr + 1)), fpr)
		}
	}
}

// Enforce v1 register-only C ABI parameter limits (6 GPR + 8 FPR on x86-64; 8 GPR + 8 FPR on AArch64).
func xaFfiCheckAbiRegs(params any, isa any, ctx any) any {
	rc := xaFfiCountRegsLoop(params, 0, 0)
	gpr := alHead(rc)
	fpr := alTail(rc)
	maxGpr := func() any { if alEqual(isa, "aarch64") { return 8 }; return 6 }()
	if (gpr > maxGpr) {
		panic(alCat("FFI error in ", alCat(ctx, alCat(": too many integer/pointer params (", alCat(alStr(gpr), alCat(", max ", alCat(alStr(maxGpr), alCat(" on ", alCat(isa, ")")))))))))
	} else if (fpr > 8) {
		panic(alCat("FFI error in ", alCat(ctx, alCat(": too many floating-point params (", alCat(alStr(fpr), ", max 8)")))))
	} else {
		return true
	}
}

// Return the 5 logical C lifecycle export names with `--lib-prefix` applied.
func xaFfiLifecycleNames(libPfx any) any {
	return []any{
		alCat(libPfx, "alien_abi_version"),
		alCat(libPfx, "alien_lib_init"),
		alCat(libPfx, "alien_lib_thread_detach"),
		alCat(libPfx, "alien_lib_shutdown"),
		alCat(libPfx, "alien_last_error"),
	}
}

// Normalize a logical C symbol name to its target linker symbol name by prepending `sym-pfx`.
func xaFfiNormSym(symPfx any, cName any) any {
	return alCat(symPfx, cName)
}

// Compare two FFI parameter lists for identical boundary type sequences.
func xaFfiParamTypesEqP(p1 any, p2 any) any {
	if ((p1 == nil) && (p2 == nil)) {
		return true
	} else if ((p1 == nil) || (p2 == nil)) {
		return nil
	} else if alEqual(alTail(alHead(p1)), alTail(alHead(p2))) {
		return xaFfiParamTypesEqP(alTail(p1), alTail(p2))
	} else {
		return nil
	}
}

// Return true when two FFI declarations have identical C parameter types and return type.
func xaFfiSigsEqualP(p1 any, r1 any, p2 any, r2 any) any {
	return alAnd(alEqual(r1, r2), func() any { return xaFfiParamTypesEqP(p1, p2) })
}

// Return the internal runtime namespace prefix ("rt_", "xa_" or "acr_") that C symbol s starts with, or nil:
// the compiled object defines its runtime routines, trampolines and globals under these prefixes.
func xaFfiInternalPrefix(s any) any {
	if ((alLen(s) >= 3) && alEqual(alSub(s, 0, 3), "rt_")) {
		return "rt_"
	} else if ((alLen(s) >= 3) && alEqual(alSub(s, 0, 3), "xa_")) {
		return "xa_"
	} else if ((alLen(s) >= 4) && alEqual(alSub(s, 0, 4), "acr_")) {
		return "acr_"
	} else {
		return nil
	}
}

// Test whether s is a core libc/libm/loader symbol that a library export must never interpose process-wide.
func xaFfiLibcReservedP(s any) any {
	return xaFfiStrInP(
		s,
		[]any{
			"malloc",
			"free",
			"calloc",
			"realloc",
			"reallocarray",
			"posix_memalign",
			"aligned_alloc",
			"memalign",
			"valloc",
			"pvalloc",
			"malloc_usable_size",
			"memcpy",
			"memmove",
			"memset",
			"memcmp",
			"memchr",
			"strlen",
			"strnlen",
			"strcmp",
			"strncmp",
			"strcpy",
			"strncpy",
			"strcat",
			"strdup",
			"strndup",
			"strchr",
			"strrchr",
			"strstr",
			"abort",
			"exit",
			"_exit",
			"_Exit",
			"atexit",
			"at_quick_exit",
			"quick_exit",
			"errno",
			"environ",
			"getauxval",
			"dlopen",
			"dlsym",
			"dlclose",
			"dlerror",
			"dladdr",
			"signal",
			"sigaction",
			"sigprocmask",
			"raise",
			"fork",
			"vfork",
			"execve",
			"execvp",
			"system",
			"getpid",
			"gettid",
			"syscall",
			"setjmp",
			"longjmp",
			"sigsetjmp",
			"siglongjmp",
			"printf",
			"fprintf",
			"sprintf",
			"snprintf",
			"puts",
			"fputs",
			"fwrite",
			"fread",
			"fflush",
			"fopen",
			"fclose",
			"stdin",
			"stdout",
			"stderr",
			"_init",
			"_fini",
		},
	)
}

// Explain why an export-c C symbol is reserved (internal runtime namespace, C-reserved identifier, the pthread or
// runtime-import namespace, or a core libc name whose global definition would interpose the host process), or nil.
func xaFfiExportReservedWhy(s any, palImports any) any {
	ip := xaFfiInternalPrefix(s)
	if (!(ip == nil)) {
		return alCat("the internal runtime namespace ", ip)
	} else if ((alLen(s) >= 2) && alEqual(alSub(s, 0, 2), "__")) {
		return "a reserved C identifier (leading __)"
	} else if ((alLen(s) >= 2) && (alAt(s, 0) == 95) && (alAt(s, 1) >= 65) && (alAt(s, 1) <= 90)) {
		return "a reserved C identifier (leading _ and an uppercase letter)"
	} else if ((alLen(s) >= 8) && alEqual(alSub(s, 0, 8), "pthread_")) {
		return "the pthread namespace the runtime imports"
	} else if alTruthy(xaFfiStrInP(s, palImports)) {
		return "a libc/libSystem symbol the Alien runtime imports"
	} else if alTruthy(xaFfiLibcReservedP(s)) {
		return "a core libc/loader symbol (a global definition would interpose it)"
	} else {
		return nil
	}
}

// Return the first reserved-name explanation (`<symbol> is reserved: <why>`) among the generated lifecycle symbol
// names, or nil.
func xaFfiLifecycleReservedLoop(names any) any {
	if (names == nil) {
		return nil
	} else {
		why := xaFfiExportReservedWhy(alHead(names), nil)
		if (why == nil) {
			return xaFfiLifecycleReservedLoop(alTail(names))
		} else {
			return alCat(alHead(names), alCat(" is reserved: ", why))
		}
	}
}

// Explain why `--lib-prefix` pfx is reserved, or nil: a leading underscore is reserved for C file-scope identifiers
// (and turns into a double underscore in Apple Mach-O names), and every generated lifecycle symbol (pfx +
// alien_lib_init, ...) must pass the export-c reserved-name rules (runtime rt_/xa_/acr_ namespaces, __, _[A-Z],
// pthread_).
func xaFfiLibPrefixReservedWhy(pfx any) any {
	if ((!stringp(pfx)) || (alLen(pfx) == 0)) {
		return nil
	} else if (alAt(pfx, 0) == 95) {
		return "a leading underscore is reserved for C file-scope identifiers"
	} else {
		return xaFfiLifecycleReservedLoop(xaFfiLifecycleNames(pfx))
	}
}

// Seed a symbol collision map with a list of normalized reserved/lifecycle symbol names.
func xaFfiSeedSymMap(names any, symPfx any, tag any, tbl any) any {
	if (names == nil) {
		return tbl
	} else {
		nsym := xaFfiNormSym(symPfx, alHead(names))
		hit := xaSbGetVal(nsym, tbl)
		if (!(hit == nil)) {
			panic(alCat("FFI error: linker symbol collision on ", nsym))
		} else {
			return xaFfiSeedSymMap(alTail(names), symPfx, tag, xaSbPut(nsym, alCons(tag, alHead(names)), tbl))
		}
	}
}

// Validate all `(extern-c ...)` declarations for ABI limits, internal runtime namespaces (an rt_/xa_/acr_ import
// would bind to the object's own routine with the C ABI), duplicate or function-shadowing Alien bindings, and linker
// symbol collisions.
func xaFfiValidateExternsLoop(exts any, isa any, symPfx any, funs any, tbl any) any {
	if (exts == nil) {
		return tbl
	} else {
		d := alHead(exts)
		anm := xaFfiExtAlienName(d)
		csym := xaFfiExtCSym(d)
		ps := xaFfiExtParams(d)
		rty := xaFfiExtRet(d)
		nsym := xaFfiNormSym(symPfx, csym)
		akey := alCat(" ?extern-c-binding:", stringDowncase(anm))
		ahit := xaSbGetVal(akey, tbl)
		ip := xaFfiInternalPrefix(csym)
		_rok := xaFfiCheckAbiRegs(ps, isa, alCat("extern-c ", anm))
		hit := xaSbGetVal(nsym, tbl)
		if (!(ip == nil)) {
			panic(alCat("FFI error: extern-c symbol ", alCat(csym, alCat(" uses the internal runtime namespace ", ip))))
		} else if ((!(ahit == nil)) &&
			(!(alEqual(alHead(ahit), csym) && alTruthy(xaFfiSigsEqualP(ps, rty, nth(1, ahit), nth(2, ahit)))))) {
			panic(alCat("FFI error: duplicate extern-c binding ", alCat(anm, " with a different C symbol or signature")))
		} else if ((!(funs == nil)) && (!(xaSbGetVal(stringDowncase(anm), funs) == nil))) {
			panic(alCat("FFI error: extern-c binding ", alCat(anm, " collides with a defined function")))
		} else if (hit == nil) {
			return xaFfiValidateExternsLoop(
				alTail(exts),
				isa,
				symPfx,
				funs,
				xaSbPut(akey, []any{csym, ps, rty}, xaSbPut(nsym, []any{alSym("extern-c"), ps, rty, anm}, tbl)),
			)
		} else if alEq(alHead(hit), alSym("extern-c")) {
			if alTruthy(xaFfiSigsEqualP(ps, rty, nth(1, hit), nth(2, hit))) {
				return xaFfiValidateExternsLoop(
					alTail(exts),
					isa,
					symPfx,
					funs,
					xaSbPut(akey, []any{csym, ps, rty}, tbl),
				)
			} else {
				panic(alCat("FFI error: conflicting extern-c signatures for C symbol ", csym))
			}
		} else {
			panic(alCat("FFI error: extern-c symbol collides with ", alCat(alStr(alHead(hit)), alCat(" symbol ", nsym))))
		}
	}
}

// Check every `(export-c ...)` parameter type against the target Alien function's normalized and raw types.
func xaFfiCheckExpParamsLoop(ffiPs any, normPs any, rawPs any, idx any, csym any, afn any) any {
	if (ffiPs == nil) {
		return true
	} else {
		fty := alTail(alHead(ffiPs))
		nty := func() any { if pairp(normPs) { return alHead(normPs) }; return 0 }()
		rty := func() any { if pairp(rawPs) { return alHead(rawPs) }; return nil }()
		if alTruthy(xaFfiAlienTypeCompatP(fty, nty, rty, nil)) {
			return xaFfiCheckExpParamsLoop(
				alTail(ffiPs),
				func() any { if pairp(normPs) { return alTail(normPs) }; return nil }(),
				func() any { if pairp(rawPs) { return alTail(rawPs) }; return nil }(),
				alWrap((idx + 1)),
				csym,
				afn,
			)
		} else {
			panic(alCat("FFI error in export-c ", alCat(csym, alCat(": parameter ", alCat(alStr(idx), alCat(" of ", alCat(afn, alCat(" is incompatible with FFI type ", fty))))))))
		}
	}
}

// Validate all `(export-c ...)` declarations against target functions, ABI limits, reserved names (internal runtime
// namespaces, C-reserved identifiers, pthread/runtime imports and core libc symbols), and linker symbol uniqueness.
func xaFfiValidateExportsLoop(exps any, mod any, isa any, symPfx any, funs any, ftypes any, stypes any, utbl any, palImports any, tbl any) any {
	if (exps == nil) {
		return tbl
	} else {
		d := alHead(exps)
		csym := xaFfiExpCSym(d)
		afn := xaFfiExpAlienFn(d)
		ps := xaFfiExpParams(d)
		rty := xaFfiExpRet(d)
		nsym := xaFfiNormSym(symPfx, csym)
		why := xaFfiExportReservedWhy(csym, palImports)
		_why := func() any { if (why == nil) { return true }; return func() any { panic(alCat("FFI error: export-c symbol ", alCat(csym, alCat(" is reserved: ", why)))) }() }()
		_rok := xaFfiCheckAbiRegs(ps, isa, alCat("export-c ", csym))
		hit := xaSbGetVal(nsym, tbl)
		if (!(hit == nil)) {
			panic(alCat("FFI error: export-c symbol collides with ", alCat(alStr(alHead(hit)), alCat(" symbol ", nsym))))
		} else {
			frec := xaSbGetVal(afn, funs)
			if (frec == nil) {
				panic(alCat("FFI error in export-c ", alCat(csym, alCat(": undefined target function ", afn))))
			} else if ((!(xaSbGetVal(alCat(" ?gfntp:", afn), stypes) == nil)) ||
				(!(xaSbGetVal(alCat(" ?gfneff:", afn), stypes) == nil))) {
				panic(alCat("FFI error in export-c ", alCat(csym, alCat(": target function ", alCat(afn, " cannot be generic")))))
			} else if alTruthy(func() any {
				rc := xaCmodDeclaredRetcnt(afn, mod)
				return (numberp(rc) && (!(rc == 1)))
			}()) {
				panic(alCat("FFI error in export-c ", alCat(csym, alCat(": target function ", alCat(afn, " cannot return multiple values")))))
			} else if (!(nth(1, frec) == xaFfiListLen(ps))) {
				panic(alCat("FFI error in export-c ", alCat(csym, alCat(": arity mismatch for ", alCat(afn, alCat(" (expected ", alCat(alStr(nth(1, frec)), alCat(", got ", alCat(alStr(xaFfiListLen(ps)), ")")))))))))
			} else if (!(xaSbGetVal(afn, utbl) == nil)) {
				panic(alCat("FFI error in export-c ", alCat(csym, alCat(": target function ", alCat(afn, " cannot use affine !T types")))))
			} else {
				ft := func() any { if (ftypes == nil) { return nil }; return xaSbGetVal(afn, ftypes) }()
				normPs := func() any { if pairp(ft) { return alHead(ft) }; return nil }()
				normRet := func() any { if pairp(ft) { return alTail(ft) }; return 0 }()
				rawRec := func() any { if (stypes == nil) { return nil }; return xaSbGetVal(alCat(" ?ffi_raw:", afn), stypes) }()
				rawPs := func() any { if pairp(rawRec) { return alHead(rawRec) }; return nil }()
				rawRet := func() any { if pairp(rawRec) { return alTail(rawRec) }; return nil }()
				_pok := xaFfiCheckExpParamsLoop(ps, normPs, rawPs, 0, csym, afn)
				if (xaFfiAlienTypeCompatP(rty, normRet, rawRet, true) == nil) {
					panic(alCat("FFI error in export-c ", alCat(csym, alCat(": return type of ", alCat(afn, alCat(" is incompatible with FFI type ", rty))))))
				} else {
					return xaFfiValidateExportsLoop(
						alTail(exps),
						mod,
						isa,
						symPfx,
						funs,
						ftypes,
						stypes,
						utbl,
						palImports,
						xaSbPut(nsym, []any{alSym("export-c"), ps, rty, afn}, tbl),
					)
				}
			}
		}
	}
}

// Reject any function whose declared capabilities intersect deny-mask (the target's denied set, plus ffi on builds
// that are not --out-obj); sound because functions are pure by default (declared caps cover every inferred use).
func xaFfiCheckDeniedCapsLoop(names any, fncaps any, denyMask any) any {
	if (names == nil) {
		return true
	} else {
		fn := alHead(names)
		cs := xaSbGetVal(fn, fncaps)
		caps := func() any { if pairp(cs) { return alHead(cs) }; return nil }()
		cmask := xaCapsToMask(caps)
		bad := (cmask & denyMask)
		if (!(bad == 0)) {
			panic(alCat("Target error in ", alCat(fn, alCat(": capability not supported on target: ", alHead(xaMaskToCaps(bad))))))
		} else {
			return xaFfiCheckDeniedCapsLoop(alTail(names), fncaps, denyMask)
		}
	}
}

// Run full §2.1 and §3.3 static validation for FFI declarations, `--lib-prefix`, target-denied caps, and `--out-elf` gates.
func xaFfiValidateMod(mod any) any {
	td := xaCmodTargetDesc(mod)
	isa := xaTgtIsa(td)
	symPfx := xaTgtSymPfx(td)
	outObjP := xaCmodOutObjP(mod)
	libP := xaCmodLibModeP(mod)
	libPfx := xaCmodLibPrefix(mod)
	ffi := xaCmodFfi(mod)
	exts := func() any { if pairp(ffi) { return alHead(ffi) }; return nil }()
	exps := func() any { if pairp(ffi) { return alTail(ffi) }; return nil }()
	if (xaFfiLibPrefixValidP(libPfx) == nil) {
		panic(alCat("FFI error: invalid --lib-prefix identifier: ", alStr(libPfx)))
	} else if (alTruthy(libP) && (!(xaFfiLibPrefixReservedWhy(libPfx) == nil))) {
		panic(alCat("FFI error: --lib-prefix ", alCat(libPfx, alCat(" is reserved: ", xaFfiLibPrefixReservedWhy(libPfx)))))
	} else if (alTruthy(libP) && (!alTruthy(outObjP))) {
		panic("Target error: --lib requires --out-obj <path.o>")
	} else if (alTruthy(libP) && (!(xaCmodXcmglobord(mod) == nil))) {
		panic("FFI error: --lib mode forbids mutable defvar globals")
	} else if ((!alTruthy(outObjP)) && (!(exts == nil))) {
		panic("FFI error: extern-c requires --out-obj <path.o> (not supported in static --out-elf mode)")
	} else if ((!alTruthy(libP)) && (!(exps == nil))) {
		panic("FFI error: export-c requires --lib (C-callable exports run on the library lifecycle; use --out-obj <path.o> --lib)")
	} else {
		effDeny := xaCapsEffDenyMask(mod)
		_dok := func() any { if (effDeny == 0) { return true }; return xaFfiCheckDeniedCapsLoop(xaCmodXcmfunord(mod), xaCmodFncaps(mod), effDeny) }()
		hasFfi := alOr((!(exts == nil)), func() any { return alOr((!(exps == nil)), func() any { return libP }) })
		if (hasFfi == nil) {
			return mod
		} else {
			t0 := xaFfiSeedSymMap([]any{"main", "_start"}, symPfx, alSym("reserved"), map[any]any{})
			t1 := xaFfiSeedSymMap(xaFfiLifecycleNames(libPfx), symPfx, alSym("lifecycle"), t0)
			t2 := xaFfiValidateExternsLoop(exts, isa, symPfx, xaCmodXcmfuns(mod), t1)
			tt := xaCmodTyptbl(mod)
			ftypes := func() any { if (tt == nil) { return nil }; return alHead(tt) }()
			stypes := func() any { if (tt == nil) { return nil }; return alHead(alTail(tt)) }()
			palImports := func() any { if (exps == nil) { return nil }; return xaAirRtPalImportNames() }()
			_t3 := xaFfiValidateExportsLoop(
				exps,
				mod,
				isa,
				symPfx,
				xaCmodXcmfuns(mod),
				ftypes,
				stypes,
				xaCmodUtbl(mod),
				palImports,
				t2,
			)
			return mod
		}
	}
}

// Tail-recursively collect and parse `(extern-c ...)` and `(export-c ...)` forms from a top-level form list.
func xaFfiCollectDeclsLoop(forms any, exts any, exps any) any {
	if (forms == nil) {
		return alCons(reverse(exts), reverse(exps))
	} else {
		f := alHead(forms)
		rem := alTail(forms)
		if (pairp(f) && symbolp(alHead(f))) {
			hn := stringDowncase(alStr(alHead(f)))
			if alEqual(hn, "extern-c") {
				return xaFfiCollectDeclsLoop(rem, alCons(xaFfiParseExtern(f), exts), exps)
			} else if alEqual(hn, "export-c") {
				return xaFfiCollectDeclsLoop(rem, exts, alCons(xaFfiParseExport(f), exps))
			} else {
				return xaFfiCollectDeclsLoop(rem, exts, exps)
			}
		} else {
			return xaFfiCollectDeclsLoop(rem, exts, exps)
		}
	}
}

// Collect and parse all `(extern-c ...)` and `(export-c ...)` declarations from `forms`, returning `(externs . exports)`.
func xaFfiCollectDecls(forms any) any {
	return xaFfiCollectDeclsLoop(forms, nil, nil)
}

// Convert an ASCII string to uppercase for deterministic C header include guards.
func xaFfiUpperAsciiLoop(s any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		c := alAt(s, i)
		ch := func() any { if ((c >= 97) && (c <= 122)) { return alSub("ABCDEFGHIJKLMNOPQRSTUVWXYZ", alWrap((c - 97)), alWrap((c - 96))) }; return alSub(s, i, alWrap((i + 1))) }()
		return xaFfiUpperAsciiLoop(s, alWrap((i + 1)), n, alCat(acc, ch))
	}
}

// Return the uppercase ASCII version of string `s`.
func xaFfiUpperAscii(s any) any {
	return xaFfiUpperAsciiLoop(s, 0, alLen(s), "")
}

// Map an FFI boundary type string to its C99 type spelling for `--emit-header`.
func xaFfiTypeToC99(ty any) any {
	if alEqual(ty, "i64") {
		return "int64_t"
	} else if alEqual(ty, "u64") {
		return "uint64_t"
	} else if alEqual(ty, "i32") {
		return "int32_t"
	} else if alEqual(ty, "u32") {
		return "uint32_t"
	} else if alEqual(ty, "f64") {
		return "double"
	} else if alEqual(ty, "f32") {
		return "float"
	} else if alEqual(ty, "bool") {
		return "bool"
	} else if alEqual(ty, "c-ptr") {
		return "void *"
	} else if alEqual(ty, "c-str") {
		return "const char *"
	} else if alEqual(ty, "void") {
		return "void"
	} else {
		panic(alCat("FFI error: unknown FFI type for C99 header: ", alStr(ty)))
	}
}

// Test whether `s` is a C99 or C++ keyword that cannot be used bare as a parameter name in a header.
func xaFfiCKeywordP(s any) any {
	return xaFfiStrInP(
		s,
		[]any{
			"auto",
			"break",
			"case",
			"char",
			"const",
			"continue",
			"default",
			"do",
			"double",
			"else",
			"enum",
			"extern",
			"float",
			"for",
			"goto",
			"if",
			"inline",
			"int",
			"long",
			"register",
			"restrict",
			"return",
			"short",
			"signed",
			"sizeof",
			"static",
			"struct",
			"switch",
			"typedef",
			"union",
			"unsigned",
			"void",
			"volatile",
			"while",
			"bool",
			"true",
			"false",
			"class",
			"namespace",
			"template",
			"typename",
			"new",
			"delete",
			"operator",
			"private",
			"protected",
			"public",
			"virtual",
			"this",
			"try",
			"catch",
			"throw",
			"using",
			"nullptr",
		},
	)
}

// Replace non-C-identifier characters in parameter name `s` with `_` for clean C99/C++ prototypes.
func xaFfiSanitizeParamLoop(s any, i any, n any, acc any) any {
	if (i >= n) {
		return acc
	} else {
		c := alAt(s, i)
		ch := func() any { if alTruthy(xaFfiCIdentContP(c)) { return alSub(s, i, alWrap((i + 1))) }; return "_" }()
		return xaFfiSanitizeParamLoop(s, alWrap((i + 1)), n, alCat(acc, ch))
	}
}

// Produce a valid, non-keyword C99/C++ parameter identifier from an Alien parameter name and index.
func xaFfiCParamName(raw any, idx any) any {
	s0 := func() any { if (stringp(raw) && (alLen(raw) > 0)) { return xaFfiSanitizeParamLoop(raw, 0, alLen(raw), "") }; return alCat("arg", alStr(idx)) }()
	s1 := func() any { if alTruthy(xaFfiCIdentStartP(alAt(s0, 0))) { return s0 }; return alCat("p_", s0) }()
	if alTruthy(xaFfiCKeywordP(s1)) {
		return alCat("p_", s1)
	} else {
		return s1
	}
}

// Format a C99 declaration pair (`type` + `name`) without a redundant space after `*`.
func xaFfiC99Decl(cty any, name any) any {
	n := alLen(cty)
	if ((n > 0) && (alAt(cty, alWrap((n - 1))) == 42)) {
		return alCat(cty, name)
	} else {
		return alCat(cty, alCat(" ", name))
	}
}

// Suffix a colliding C99 parameter candidate with _<k> until unique in seen.
func xaFfiC99DedupParamK(cand any, k any, seen any) any {
	nm := alCat(cand, alCat("_", alStr(k)))
	if (!(alHas(seen, nm))) {
		return nm
	} else {
		return xaFfiC99DedupParamK(cand, alWrap((k + 1)), seen)
	}
}

// Resolve a sanitized C99 parameter name against seen names, appending _<idx> on collision.
func xaFfiC99DedupParam(base any, idx any, seen any) any {
	if (!(alHas(seen, base))) {
		return base
	} else {
		cand := alCat(base, alCat("_", alStr(idx)))
		if (!(alHas(seen, cand))) {
			return cand
		} else {
			return xaFfiC99DedupParamK(cand, 1, seen)
		}
	}
}

// Format a typed FFI parameter list into a C99 parameter list string (emitting `"void"` when empty).
func xaFfiC99ParamsLoop(ps any, idx any, seen any, acc any) any {
	if (ps == nil) {
		if (idx == 0) {
			return "void"
		} else {
			return acc
		}
	} else {
		p := alHead(ps)
		pnm0 := xaFfiCParamName(alHead(p), idx)
		pnm := xaFfiC99DedupParam(pnm0, idx, seen)
		nseen := alPut(seen, pnm, true)
		cty := xaFfiTypeToC99(alTail(p))
		decl := xaFfiC99Decl(cty, pnm)
		nacc := func() any { if (idx == 0) { return decl }; return alCat(acc, alCat(", ", decl)) }()
		return xaFfiC99ParamsLoop(alTail(ps), alWrap((idx + 1)), nseen, nacc)
	}
}

// Format all `(export-c ...)` entries into C99 function prototype lines.
func xaFfiEmitExportsLoop(exps any, acc any) any {
	if (exps == nil) {
		return acc
	} else {
		d := alHead(exps)
		csym := xaFfiExpCSym(d)
		ps := xaFfiExpParams(d)
		rty := xaFfiExpRet(d)
		retC := xaFfiTypeToC99(rty)
		psC := xaFfiC99ParamsLoop(ps, 0, map[any]any{}, "")
		line := alCat(xaFfiC99Decl(retC, csym), alCat("(", alCat(psC, ");\n")))
		return xaFfiEmitExportsLoop(alTail(exps), alCat(acc, line))
	}
}

// Concatenate a list of strings in order into a single string.
func xaFfiJoinStrs(xs any, acc any) any {
	if (xs == nil) {
		return acc
	} else {
		return xaFfiJoinStrs(alTail(xs), alCat(acc, alHead(xs)))
	}
}

// Emit a deterministic, C99/C++-compatible header declaring the 5 lifecycle exports and every `(export-c ...)` entry.
func xaFfiEmitHeader(exports any, libPfx any) any {
	pfx := func() any { if (libPfx == nil) { return "" }; return libPfx }()
	if (xaFfiLibPrefixValidP(pfx) == nil) {
		panic(alCat("FFI error: invalid --lib-prefix identifier: ", alStr(pfx)))
	} else {
		guard := func() any { if (alLen(pfx) > 0) { return alCat("ALIEN_FFI_", alCat(xaFfiUpperAscii(pfx), "_EXPORTS_H")) }; return "ALIEN_FFI_EXPORTS_H" }()
		hdr := xaFfiJoinStrs(
			[]any{
				"/* Auto-generated by Alien (--emit-header). Do not edit by hand.\n",
				" *\n",
				" * Safety and ABI Contract (v1):\n",
				" * - c-str is param-only in v1 (disallowed as return values).\n",
				" * - ",
				pfx,
				"alien_last_error() returns a thread-local NUL-terminated UTF-8\n",
				" *   error string (or NULL) valid until the next Alien call or thread\n",
				" *   detach on the same thread.\n",
				" * - Throwing C++ exceptions, calling longjmp(), or POSIX thread\n",
				" *   cancellation across active Alien frames is Undefined Behavior.\n",
				" * - The host must quiesce all concurrent calls into this library and\n",
				" *   detach or join all worker threads before calling\n",
				" *   ",
				pfx,
				"alien_lib_shutdown() or dlclose().\n",
				" */\n#ifndef ",
				guard,
				"\n#define ",
				guard,
				"\n\n",
			},
			"",
		)
		incs := alCat("#include <stdint.h>\n#include <stddef.h>\n#include <stdbool.h>\n\n", "#ifdef __cplusplus\nextern \"C\" {\n#endif\n\n")
		life := xaFfiJoinStrs(
			[]any{
				"/* Alien library lifecycle and error-reporting exports */\n",
				"uint32_t ",
				pfx,
				"alien_abi_version(void);\n",
				"int32_t ",
				pfx,
				"alien_lib_init(void);\n",
				"int32_t ",
				pfx,
				"alien_lib_thread_detach(void);\n",
				"int32_t ",
				pfx,
				"alien_lib_shutdown(void);\n",
				"const char *",
				pfx,
				"alien_last_error(void);\n\n",
			},
			"",
		)
		body := func() any { if (exports == nil) { return "" }; return alCat("/* User-exported Alien functions (export-c) */\n", alCat(xaFfiEmitExportsLoop(exports, ""), "\n")) }()
		ftr := alCat("#ifdef __cplusplus\n}\n#endif\n\n#endif /* ", alCat(guard, " */\n"))
		return xaFfiJoinStrs([]any{hdr, incs, life, body, ftr}, "")
	}
}

